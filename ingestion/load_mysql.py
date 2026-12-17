"""将 Olist 原始 CSV 装载到 MySQL ODS 层（olist_ods 库）。

做法：
1. 执行 ingestion/sql/mysql_ods_ddl.sql 建库建表（幂等）；
2. 每张表 TRUNCATE 后按显式列顺序批量 INSERT（批大小 2000）；
3. 生成日期维表 dim_date（2016-01-01 ~ 2018-12-31）；
4. 把每张表的装载行数写入 etl_load_audit。

用法:
    python -m ingestion.load_mysql

环境变量:
    MYSQL_HOST / MYSQL_PORT / MYSQL_USER / MYSQL_PASSWORD / MYSQL_DATABASE
    OLIST_RAW_DIR（默认 <repo>/data/raw）
"""
from __future__ import annotations

import csv
import os
import sys
from datetime import date, timedelta
from pathlib import Path

import pymysql

from ingestion.download_olist import raw_dir, repo_root

# 源文件 -> (MySQL 表名, 列顺序)。列顺序必须与 mysql_ods_ddl.sql 完全一致。
TABLES: dict[str, tuple[str, tuple[str, ...]]] = {
    "olist_orders_dataset.csv": (
        "olist_orders",
        (
            "order_id", "customer_id", "order_status", "order_purchase_timestamp", "order_approved_at",
            "order_delivered_carrier_date", "order_delivered_customer_date", "order_estimated_delivery_date",
        ),
    ),
    "olist_order_items_dataset.csv": (
        "olist_order_items",
        ("order_id", "order_item_id", "product_id", "seller_id", "shipping_limit_date", "price", "freight_value"),
    ),
    "olist_order_payments_dataset.csv": (
        "olist_order_payments",
        ("order_id", "payment_sequential", "payment_type", "payment_installments", "payment_value"),
    ),
    "olist_order_reviews_dataset.csv": (
        "olist_order_reviews",
        ("review_id", "order_id", "review_score", "review_comment_title", "review_comment_message",
         "review_creation_date", "review_answer_timestamp"),
    ),
    "olist_customers_dataset.csv": (
        "olist_customers",
        ("customer_id", "customer_unique_id", "customer_zip_code_prefix", "customer_city", "customer_state"),
    ),
    "olist_products_dataset.csv": (
        "olist_products",
        ("product_id", "product_category_name", "product_name_lenght", "product_description_lenght",
         "product_photos_qty", "product_weight_g", "product_length_cm", "product_height_cm", "product_width_cm"),
    ),
    "olist_sellers_dataset.csv": (
        "olist_sellers",
        ("seller_id", "seller_zip_code_prefix", "seller_city", "seller_state"),
    ),
    "product_category_name_translation.csv": (
        "product_category_name_translation",
        ("product_category_name", "product_category_name_english"),
    ),
}

BATCH_SIZE = 2000
DIM_DATE_START = date(2016, 1, 1)
DIM_DATE_END = date(2018, 12, 31)


def db_config() -> dict:
    return {
        "host": os.getenv("MYSQL_HOST", "localhost"),
        "port": int(os.getenv("MYSQL_PORT", "3306")),
        "user": os.getenv("MYSQL_USER", "root"),
        "password": os.getenv("MYSQL_PASSWORD", os.getenv("MYSQL_ROOT_PASSWORD", "")),
        "charset": "utf8mb4",
        "autocommit": False,
    }


def init_schema(conn: pymysql.connections.Connection, database: str) -> None:
    ddl = (repo_root() / "ingestion" / "sql" / "mysql_ods_ddl.sql").read_text(encoding="utf-8")
    with conn.cursor() as cur:
        cur.execute(f"CREATE DATABASE IF NOT EXISTS `{database}` DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci")
        cur.execute(f"USE `{database}`")
        for stmt in (s.strip() for s in ddl.split(";")):
            if stmt and not stmt.startswith("--"):
                cur.execute(stmt)
            elif stmt.startswith("--") and "\n" in stmt:
                # 去掉注释行后可能还有正文语句（文件末尾无注释的语句不受影响）
                body = "\n".join(line for line in stmt.splitlines() if not line.strip().startswith("--")).strip()
                if body:
                    cur.execute(body)
    conn.commit()


def iter_csv_rows(path: Path, expected_cols: tuple[str, ...], limit: int | None = None):
    with path.open("r", encoding="utf-8-sig", newline="") as fh:
        reader = csv.reader(fh)
        header = next(reader)
        if tuple(header) != expected_cols:
            raise ValueError(f"{path.name} 表头与预期不一致:\n  实际={header}\n  预期={list(expected_cols)}")
        n = 0
        batch: list[tuple] = []
        for row in reader:
            if not row:
                continue
            batch.append(tuple(v if v != "" else None for v in row))
            n += 1
            if len(batch) >= BATCH_SIZE:
                yield batch
                batch = []
            if limit is not None and n >= limit:
                break
        if batch:
            yield batch


def load_csv(conn: pymysql.connections.Connection, database: str, csv_name: str, path: Path) -> int:
    table, cols = TABLES[csv_name]
    col_sql = ", ".join(f"`{c}`" for c in cols)
    placeholders = ", ".join(["%s"] * len(cols))
    insert_sql = f"INSERT INTO `{database}`.`{table}` ({col_sql}) VALUES ({placeholders})"

    total = 0
    with conn.cursor() as cur:
        cur.execute(f"TRUNCATE TABLE `{database}`.`{table}`")
        conn.commit()
        for batch in iter_csv_rows(path, cols):
            cur.executemany(insert_sql, batch)
            total += len(batch)
        cur.execute(
            f"INSERT INTO `{database}`.etl_load_audit (table_name, row_count, loaded_at) VALUES (%s, %s, NOW()) "
            "ON DUPLICATE KEY UPDATE row_count=VALUES(row_count), loaded_at=VALUES(loaded_at)",
            (table, total),
        )
    conn.commit()
    print(f"[load] {table:<40} {total:>8} 行")
    return total


def load_dim_date(conn: pymysql.connections.Connection, database: str) -> int:
    rows = []
    d = DIM_DATE_START
    while d <= DIM_DATE_END:
        rows.append((d, d.year, (d.month - 1) // 3 + 1, d.month, d.day, d.strftime("%Y-%m")))
        d += timedelta(days=1)
    with conn.cursor() as cur:
        cur.execute(f"TRUNCATE TABLE `{database}`.dim_date")
        cur.executemany(
            f"INSERT INTO `{database}`.dim_date (dt, cal_year, cal_quarter, cal_month, cal_day, ym) "
            "VALUES (%s, %s, %s, %s, %s, %s)",
            rows,
        )
        cur.execute(
            f"INSERT INTO `{database}`.etl_load_audit (table_name, row_count, loaded_at) VALUES ('dim_date', %s, NOW()) "
            "ON DUPLICATE KEY UPDATE row_count=VALUES(row_count), loaded_at=VALUES(loaded_at)",
            (len(rows),),
        )
    conn.commit()
    print(f"[load] {'dim_date':<40} {len(rows):>8} 行")
    return len(rows)


def load_all() -> dict[str, int]:
    cfg = db_config()
    database = os.getenv("MYSQL_DATABASE", "olist_ods")
    source_dir = raw_dir()
    missing = [name for name in TABLES if not (source_dir / name).exists()]
    if missing:
        raise FileNotFoundError(f"原始数据缺失: {missing}，请先执行 python -m ingestion.download_olist")

    conn = pymysql.connect(**cfg)
    try:
        init_schema(conn, database)
        counts: dict[str, int] = {}
        for csv_name, (table, _cols) in TABLES.items():
            counts[table] = load_csv(conn, database, csv_name, source_dir / csv_name)
        counts["dim_date"] = load_dim_date(conn, database)
    finally:
        conn.close()
    return counts


def main() -> None:
    try:
        counts = load_all()
    except Exception as exc:
        print(f"[fail] {exc}", file=sys.stderr)
        raise
    print(f"[ok  ] ODS 装载完成，共 {sum(counts.values())} 行 / {len(counts)} 张表")


if __name__ == "__main__":
    main()
