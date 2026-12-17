"""Doris 数仓构建入口：建表 DDL -> DWD -> DWS -> ADS -> 数据质量检查。

用法:
    python pipeline/run_sql.py --all          # 建表 + 构建 DWD/DWS/ADS + DQ
    python pipeline/run_sql.py --ddl          # 仅建表（9 张 ODS + 8 张 DWD/维度 + 9 张 DWS + 8 张 ADS）
    python pipeline/run_sql.py --layer dwd    # 仅重建某一层（自动 TRUNCATE 目标表）
    python pipeline/run_sql.py --dq           # 仅执行数据质量检查

环境变量:
    DORIS_FE_HOST / DORIS_QUERY_PORT(默认 9030) / DORIS_DB(默认 olist_dw) / DORIS_USER / DORIS_PASSWORD
"""
from __future__ import annotations

import argparse
import os
import sys
import time
from pathlib import Path

import pymysql

ROOT = Path(__file__).resolve().parents[1]
DDL_DIR = ROOT / "sql" / "doris" / "ddl"
LAYERS = ("dwd", "dws", "ads")


def connect() -> pymysql.connections.Connection:
    return pymysql.connect(
        host=os.getenv("DORIS_FE_HOST", "localhost"),
        port=int(os.getenv("DORIS_QUERY_PORT", "9030")),
        user=os.getenv("DORIS_USER", "root"),
        password=os.getenv("DORIS_PASSWORD", ""),
        charset="utf8mb4",
        autocommit=True,
        connect_timeout=10,
    )


def strip_comments(stmt: str) -> str:
    return "\n".join(line for line in stmt.splitlines() if not line.strip().startswith("--")).strip()


def split_statements(sql_text: str) -> list[str]:
    return [s for s in (strip_comments(chunk) for chunk in sql_text.split(";")) if s]


def init_schema(conn: pymysql.connections.Connection) -> None:
    """执行 sql/doris/ddl 下的全部建表语句（幂等）。数据库需已存在（Doris 启动后默认有 olist_dw 时跳过建库）。"""
    database = os.getenv("DORIS_DB", "olist_dw")
    with conn.cursor() as cur:
        cur.execute(
            f"CREATE DATABASE IF NOT EXISTS `{database}` "
            "DISTRIBUTED BY HASH(1) BUCKETS 1 PROPERTIES ('replication_allocation' = 'tag.location.default: 1')"
        )
        cur.execute(f"USE `{database}`")
        total = 0
        for ddl_file in sorted(DDL_DIR.glob("*.sql")):
            for stmt in split_statements(ddl_file.read_text(encoding="utf-8")):
                cur.execute(stmt)
                total += 1
            print(f"[ddl ] {ddl_file.name:<14} ok")
    print(f"[ok  ] 建表完成，共执行 {total} 条 DDL")


def _truncate_execute(conn: pymysql.connections.Connection, table: str, sql_text: str) -> None:
    with conn.cursor() as cur:
        cur.execute(f"TRUNCATE TABLE `{table}`")
        cur.execute(strip_comments(sql_text))


def build_layer(conn: pymysql.connections.Connection, layer: str) -> int:
    if layer not in LAYERS:
        raise ValueError(f"未知分层: {layer}，可选 {LAYERS}")
    files = sorted((ROOT / "sql" / layer).glob("*.sql"))
    if not files:
        raise FileNotFoundError(f"sql/{layer} 下没有 SQL 文件")
    for sql_file in files:
        table = sql_file.stem
        started = time.time()
        _truncate_execute(conn, table, sql_file.read_text(encoding="utf-8"))
        with conn.cursor() as cur:
            cur.execute(f"SELECT COUNT(*) FROM `{table}`")
            cnt = cur.fetchone()[0]
        print(f"[{layer:<3} ] {table:<32} {cnt:>8} 行  ({time.time() - started:.2f}s)")
    return len(files)


def run_dq_checks(conn: pymysql.connections.Connection) -> None:
    sql_text = (ROOT / "sql" / "quality" / "dq_checks.sql").read_text(encoding="utf-8")
    statement = ";\n".join(split_statements(sql_text))
    with conn.cursor() as cur:
        cur.execute(statement)
        rows = cur.fetchall()
    failed = []
    for name, violations in rows:
        v = int(violations)
        flag = "PASS" if v == 0 else "FAIL"
        print(f"[dq  ] [{flag}] {name:<48} violations={v}")
        if v != 0:
            failed.append((name, v))
    print(f"[dq  ] 通过 {len(rows) - len(failed)}/{len(rows)} 项数据质量检查")
    if failed:
        raise RuntimeError(f"数据质量检查未通过: {failed}")


def main() -> int:
    parser = argparse.ArgumentParser(description="构建 Doris 数仓各层并执行数据质量检查")
    parser.add_argument("--ddl", action="store_true", help="执行建表 DDL")
    parser.add_argument("--layer", choices=LAYERS, help="仅构建指定分层")
    parser.add_argument("--dq", action="store_true", help="执行数据质量检查")
    parser.add_argument("--all", action="store_true", help="DDL + DWD + DWS + ADS + DQ")
    args = parser.parse_args()
    if not any([args.ddl, args.layer, args.dq, args.all]):
        parser.print_help()
        return 1

    conn = connect()
    try:
        database = os.getenv("DORIS_DB", "olist_dw")
        with conn.cursor() as cur:
            if args.all or args.ddl:
                cur.execute(
                    f"CREATE DATABASE IF NOT EXISTS `{database}` "
                    "DISTRIBUTED BY HASH(1) BUCKETS 1 PROPERTIES ('replication_allocation' = 'tag.location.default: 1')"
                )
            cur.execute(f"USE `{database}`")
        if args.all or args.ddl:
            init_schema(conn)
        if args.all:
            for layer in LAYERS:
                build_layer(conn, layer)
        elif args.layer:
            build_layer(conn, args.layer)
        if args.all or args.dq:
            run_dq_checks(conn)
    finally:
        conn.close()
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:
        print(f"[fail] {exc}", file=sys.stderr)
        raise
