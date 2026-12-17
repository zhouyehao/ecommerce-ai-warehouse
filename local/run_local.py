"""本地 DuckDB 全链路执行器（无需 Docker / MySQL / Doris）。

用途：
  1. 把 data/raw 下的 Olist CSV 模拟成 ODS（全 VARCHAR，与 MySQL ODS 字段一致）；
  2. 建 DWD/DWS/ADS 表（local/duckdb_ddl.sql）；
  3. 按顺序执行 sql/dwd、sql/dws、sql/ads 下的同一份业务 SQL（Doris 方言，通过 UDF 宏兼容 DuckDB）；
  4. 执行 sql/quality/dq_checks.sql 数据质量检查（违例数必须为 0）；
  5. 导出 data/local/exports/*.csv 与 data/local/kpi.json，供洞察文档与评测脚本使用。

用法：
  python local/run_local.py
"""
from __future__ import annotations

import csv
import json
import re
import sys
import time
from pathlib import Path

import duckdb

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "data" / "raw"
LOCAL_DIR = ROOT / "data" / "local"
DB_PATH = LOCAL_DIR / "olist_local.duckdb"
EXPORT_DIR = LOCAL_DIR / "exports"

# 与 ingestion/load_mysql.py 中的映射保持一致：源文件 -> (Doris/本地 ODS 表名, 列名声明)
ODS_TABLES: list[tuple[str, str]] = [
    ("olist_orders_dataset.csv", "ods_olist_orders"),
    ("olist_order_items_dataset.csv", "ods_olist_order_items"),
    ("olist_order_payments_dataset.csv", "ods_olist_order_payments"),
    ("olist_order_reviews_dataset.csv", "ods_olist_order_reviews"),
    ("olist_customers_dataset.csv", "ods_olist_customers"),
    ("olist_products_dataset.csv", "ods_olist_products"),
    ("olist_sellers_dataset.csv", "ods_olist_sellers"),
    ("product_category_name_translation.csv", "ods_product_category_name_translation"),
]

# Doris 函数 -> DuckDB 兼容宏（仅本地校验需要；生产 Doris 原生支持）
MACROS = [
    "CREATE OR REPLACE MACRO datediff(a, b) AS date_diff('day', CAST(b AS DATE), CAST(a AS DATE))",
    "CREATE OR REPLACE MACRO date_format(ts, fmt) AS strftime(ts, fmt)",
]


def log(msg: str) -> None:
    print(f"[{time.strftime('%H:%M:%S')}] {msg}", flush=True)


def split_statements(sql_text: str) -> list[str]:
    """按分号拆分 SQL，剔除纯注释片段（本项目 SQL 中无分号出现在字符串内）。"""
    stmts = []
    for chunk in sql_text.split(";"):
        body = "\n".join(line for line in chunk.splitlines() if not line.strip().startswith("--")).strip()
        if body:
            stmts.append(body)
    return stmts


def build_ods(con: duckdb.DuckDBPyConnection) -> None:
    for csv_name, table in ODS_TABLES:
        path = (RAW / csv_name).as_posix()
        if not (RAW / csv_name).exists():
            raise FileNotFoundError(f"缺少原始文件 {path}，请先运行 python -m ingestion.download_olist")
        con.execute(
            f"CREATE OR REPLACE TABLE {table} AS "
            f"SELECT * FROM read_csv_auto('{path}', header=true, all_varchar=true, sample_size=-1)"
        )
    con.execute(
        """
        CREATE OR REPLACE TABLE ods_dim_date AS
        SELECT CAST(gs AS DATE) AS dt,
               CAST(YEAR(gs) AS INT) AS cal_year,
               CAST(QUARTER(gs) AS INT) AS cal_quarter,
               CAST(MONTH(gs) AS INT) AS cal_month,
               CAST(DAY(gs) AS INT) AS cal_day,
               strftime(gs, '%Y-%m') AS ym
        FROM generate_series(DATE '2016-01-01', DATE '2018-12-31', INTERVAL 1 DAY) AS t(gs)
        """
    )


def create_dw_tables(con: duckdb.DuckDBPyConnection) -> None:
    ddl = (ROOT / "local" / "duckdb_ddl.sql").read_text(encoding="utf-8")
    for stmt in split_statements(ddl):
        con.execute(stmt)


def run_layer(con: duckdb.DuckDBPyConnection, layer: str) -> dict[str, int]:
    counts: dict[str, int] = {}
    for sql_file in sorted((ROOT / "sql" / layer).glob("*.sql")):
        table = sql_file.stem
        started = time.time()
        con.execute("BEGIN")
        try:
            con.execute(sql_file.read_text(encoding="utf-8"))
            cnt = con.execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0]
            con.execute("COMMIT")
        except Exception:
            con.execute("ROLLBACK")
            raise
        counts[table] = cnt
        log(f"{layer.upper():<3} {table:<32} {cnt:>8} 行  ({time.time() - started:.2f}s)")
    return counts


def run_dq(con: duckdb.DuckDBPyConnection) -> list[dict]:
    sql_text = (ROOT / "sql" / "quality" / "dq_checks.sql").read_text(encoding="utf-8")
    results = []
    for stmt in split_statements(sql_text):
        rows = con.execute(stmt).fetchall()
        for name, violations in rows:
            results.append({"check": name, "violations": int(violations)})
            flag = "PASS" if int(violations) == 0 else "FAIL"
            log(f"DQ  [{flag}] {name:<42} violations={int(violations)}")
    return results


def export_results(con: duckdb.DuckDBPyConnection) -> dict:
    EXPORT_DIR.mkdir(parents=True, exist_ok=True)
    ads_tables = [p.stem for p in sorted((ROOT / "sql" / "ads").glob("*.sql"))]
    for table in ads_tables:
        cur = con.execute(f"SELECT * FROM {table}")
        cols = [d[0] for d in cur.description]
        rows = cur.fetchall()
        with (EXPORT_DIR / f"{table}.csv").open("w", encoding="utf-8-sig", newline="") as fh:
            writer = csv.writer(fh)
            writer.writerow(cols)
            writer.writerows(rows)

    def rows_as_dicts(sql: str) -> list[dict]:
        cur = con.execute(sql)
        cols = [d[0] for d in cur.description]
        return [dict(zip(cols, r)) for r in cur.fetchall()]

    kpi = {
        "overview": rows_as_dicts("SELECT * FROM ads_ops_overview"),
        "kpi_monthly": rows_as_dicts("SELECT * FROM ads_kpi_monthly ORDER BY stat_month"),
        "category_top15": rows_as_dicts(
            "SELECT category_en, order_count, item_count, seller_count, gmv, freight_ratio, avg_item_price, "
            "avg_delivery_days, late_rate, avg_review_score, bad_review_rate, gmv_rank "
            "FROM ads_category_perf ORDER BY gmv_rank LIMIT 15"
        ),
        "category_by_bad_review": rows_as_dicts(
            "SELECT category_en, order_count, gmv, avg_review_score, bad_review_rate, late_rate "
            "FROM ads_category_perf WHERE order_count >= 100 ORDER BY bad_review_rate DESC LIMIT 10"
        ),
        "seller_abc_summary": rows_as_dicts(
            "SELECT abc_class, COUNT(*) AS sellers, SUM(gmv) AS gmv, SUM(order_count) AS order_count, "
            "MIN(gmv_share) AS min_share, MAX(gmv_share) AS max_share "
            "FROM ads_seller_abc GROUP BY abc_class ORDER BY abc_class"
        ),
        "seller_top10": rows_as_dicts(
            "SELECT seller_id, seller_state, order_count, gmv, gmv_share, gmv_cum_share, abc_class, gmv_rank "
            "FROM ads_seller_abc ORDER BY gmv_rank LIMIT 10"
        ),
        "seller_state_summary": rows_as_dicts(
            "SELECT seller_state, COUNT(*) AS sellers, SUM(gmv) AS gmv "
            "FROM ads_seller_abc GROUP BY seller_state ORDER BY gmv DESC LIMIT 10"
        ),
        "payment_mix": rows_as_dicts("SELECT * FROM ads_payment_mix ORDER BY order_count DESC"),
        "rfm_segment": rows_as_dicts(
            "SELECT * FROM ads_customer_rfm_segment ORDER BY gmv DESC"
        ),
        "state_sla_worst": rows_as_dicts(
            "SELECT * FROM ads_delivery_sla_state ORDER BY late_rate DESC LIMIT 10"
        ),
        "state_sla_best": rows_as_dicts(
            "SELECT * FROM ads_delivery_sla_state ORDER BY late_rate ASC LIMIT 5"
        ),
        "state_sla_by_gmv": rows_as_dicts(
            "SELECT * FROM ads_delivery_sla_state ORDER BY gmv DESC LIMIT 8"
        ),
        "monthly_late_vs_bad_review": rows_as_dicts(
            "SELECT stat_month, gmv, aov, late_rate, bad_review_rate, avg_review_score, avg_delivery_days, "
            "cancel_rate FROM ads_kpi_monthly ORDER BY stat_month"
        ),
        "category_growth": rows_as_dicts(
            """
            WITH y AS (
              SELECT category_en,
                     SUM(CASE WHEN stat_month BETWEEN DATE '2017-01-01' AND DATE '2017-12-01' THEN gmv ELSE 0 END) AS gmv_2017,
                     SUM(CASE WHEN stat_month BETWEEN DATE '2018-01-01' AND DATE '2018-08-01' THEN gmv ELSE 0 END) AS gmv_2018_ytd
              FROM dws_trade_monthly_category GROUP BY category_en
            )
            SELECT category_en, ROUND(gmv_2017, 2) AS gmv_2017, ROUND(gmv_2018_ytd, 2) AS gmv_2018_ytd
            FROM y WHERE gmv_2017 > 100000 ORDER BY gmv_2018_ytd DESC LIMIT 15
            """
        ),
        "order_status": rows_as_dicts(
            "SELECT order_status, COUNT(*) AS orders FROM dwd_orders GROUP BY order_status ORDER BY orders DESC"
        ),
        "table_row_counts": rows_as_dicts(
            """
            SELECT 'ods_olist_orders' AS tbl, COUNT(*) AS rows FROM ods_olist_orders
            UNION ALL SELECT 'ods_olist_order_items', COUNT(*) FROM ods_olist_order_items
            UNION ALL SELECT 'ods_olist_order_payments', COUNT(*) FROM ods_olist_order_payments
            UNION ALL SELECT 'ods_olist_order_reviews', COUNT(*) FROM ods_olist_order_reviews
            UNION ALL SELECT 'ods_olist_customers', COUNT(*) FROM ods_olist_customers
            UNION ALL SELECT 'ods_olist_products', COUNT(*) FROM ods_olist_products
            UNION ALL SELECT 'ods_olist_sellers', COUNT(*) FROM ods_olist_sellers
            UNION ALL SELECT 'ods_product_category_name_translation', COUNT(*) FROM ods_product_category_name_translation
            UNION ALL SELECT 'ods_dim_date', COUNT(*) FROM ods_dim_date
            UNION ALL SELECT 'dim_customers', COUNT(*) FROM dim_customers
            UNION ALL SELECT 'dim_products', COUNT(*) FROM dim_products
            UNION ALL SELECT 'dim_sellers', COUNT(*) FROM dim_sellers
            UNION ALL SELECT 'dwd_orders', COUNT(*) FROM dwd_orders
            UNION ALL SELECT 'dwd_order_items', COUNT(*) FROM dwd_order_items
            UNION ALL SELECT 'dwd_order_payments', COUNT(*) FROM dwd_order_payments
            UNION ALL SELECT 'dwd_order_payment_summary', COUNT(*) FROM dwd_order_payment_summary
            UNION ALL SELECT 'dwd_order_reviews', COUNT(*) FROM dwd_order_reviews
            UNION ALL SELECT 'dws_trade_daily', COUNT(*) FROM dws_trade_daily
            UNION ALL SELECT 'dws_experience_daily', COUNT(*) FROM dws_experience_daily
            UNION ALL SELECT 'dws_experience_monthly', COUNT(*) FROM dws_experience_monthly
            UNION ALL SELECT 'dws_trade_monthly', COUNT(*) FROM dws_trade_monthly
            UNION ALL SELECT 'dws_trade_monthly_category', COUNT(*) FROM dws_trade_monthly_category
            UNION ALL SELECT 'dws_trade_monthly_state', COUNT(*) FROM dws_trade_monthly_state
            UNION ALL SELECT 'dws_ops_monthly_state', COUNT(*) FROM dws_ops_monthly_state
            UNION ALL SELECT 'dws_seller_monthly', COUNT(*) FROM dws_seller_monthly
            UNION ALL SELECT 'dws_customer_order', COUNT(*) FROM dws_customer_order
            UNION ALL SELECT 'ads_ops_overview', COUNT(*) FROM ads_ops_overview
            UNION ALL SELECT 'ads_kpi_monthly', COUNT(*) FROM ads_kpi_monthly
            UNION ALL SELECT 'ads_category_perf', COUNT(*) FROM ads_category_perf
            UNION ALL SELECT 'ads_seller_abc', COUNT(*) FROM ads_seller_abc
            UNION ALL SELECT 'ads_delivery_sla_state', COUNT(*) FROM ads_delivery_sla_state
            UNION ALL SELECT 'ads_customer_rfm', COUNT(*) FROM ads_customer_rfm
            UNION ALL SELECT 'ads_customer_rfm_segment', COUNT(*) FROM ads_customer_rfm_segment
            UNION ALL SELECT 'ads_payment_mix', COUNT(*) FROM ads_payment_mix
            """
        ),
    }
    (LOCAL_DIR / "kpi.json").write_text(json.dumps(kpi, ensure_ascii=False, indent=2, default=str), encoding="utf-8")
    return kpi


def main() -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    LOCAL_DIR.mkdir(parents=True, exist_ok=True)
    if DB_PATH.exists():
        DB_PATH.unlink()
    con = duckdb.connect(DB_PATH.as_posix())
    try:
        con.execute("CREATE SCHEMA olist_dw")
        con.execute("USE olist_dw")
        for macro in MACROS:
            con.execute(macro)

        log(">> 构建 ODS（CSV -> VARCHAR 贴源表）")
        build_ods(con)
        log(">> 创建 DWD / DWS / ADS 空表")
        create_dw_tables(con)

        summary: dict[str, int] = {}
        for layer in ("dwd", "dws", "ads"):
            log(f">> 执行 {layer.upper()} 层 SQL")
            summary.update(run_layer(con, layer))

        log(">> 执行数据质量检查")
        dq_results = run_dq(con)

        log(">> 导出 ADS 结果与 KPI 摘要")
        kpi = export_results(con)
        kpi["dq_results"] = dq_results
        (LOCAL_DIR / "kpi.json").write_text(json.dumps(kpi, ensure_ascii=False, indent=2, default=str), encoding="utf-8")

        failed = [r for r in dq_results if r["violations"] != 0]
        print("\n===== 行数汇总 =====")
        for tbl, cnt in summary.items():
            print(f"  {tbl:<32} {cnt:>8}")
        print("\n===== 经营总览 (ads_ops_overview) =====")
        for k, v in kpi["overview"][0].items():
            print(f"  {k:<20} {v}")
        print("\n===== RFM 分层 =====")
        for row in kpi["rfm_segment"]:
            print(" ", row)
        print(f"\n数据质量: {len(dq_results) - len(failed)}/{len(dq_results)} 通过")
        if failed:
            print("存在未通过的数据质量检查:", failed)
            return 1
        log(f"全部完成，本地库: {DB_PATH}")
        return 0
    finally:
        con.close()


if __name__ == "__main__":
    raise SystemExit(main())
