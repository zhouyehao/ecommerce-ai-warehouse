"""SeaTunnel 同步：MySQL olist_ods -> Doris olist_dw.ods_*。

流程：
  1. 等待 Doris FE 可连接（pymysql）；
  2. TRUNCATE 全部目标 ODS 表（全量重刷，避免重复数据）；
  3. 按 seatunnel/tables.json 逐个渲染 job_template.conf 并调用 `seatunnel.sh -m local -c`。

用法:
    python seatunnel/sync.py [--tables olist_orders,olist_order_items]

环境变量:
    MYSQL_HOST / MYSQL_PORT / MYSQL_DATABASE / MYSQL_USER / MYSQL_PASSWORD
    DORIS_FE_HOST / DORIS_QUERY_PORT(默认 9030) / DORIS_DB / DORIS_USER / DORIS_PASSWORD
    SEATUNNEL_HOME（默认 /opt/seatunnel）
"""
from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

import pymysql

ROOT = Path(__file__).resolve().parents[1]
TABLE_SPECS = ROOT / "seatunnel" / "tables.json"
TEMPLATE = ROOT / "seatunnel" / "job_template.conf"


def config() -> dict[str, str]:
    return {
        "MYSQL_HOST": os.getenv("MYSQL_HOST", "mysql"),
        "MYSQL_PORT": os.getenv("MYSQL_PORT", "3306"),
        "MYSQL_DATABASE": os.getenv("MYSQL_DATABASE", "olist_ods"),
        "MYSQL_USER": os.getenv("MYSQL_USER", "root"),
        "MYSQL_PASSWORD": os.getenv("MYSQL_PASSWORD", os.getenv("MYSQL_ROOT_PASSWORD", "")),
        "DORIS_FE_HOST": os.getenv("DORIS_FE_HOST", "doris-fe"),
        "DORIS_FE_HTTP_PORT": os.getenv("DORIS_FE_HTTP_PORT", "8030"),
        "DORIS_QUERY_PORT": os.getenv("DORIS_QUERY_PORT", "9030"),
        "DORIS_DB": os.getenv("DORIS_DB", "olist_dw"),
        "DORIS_USER": os.getenv("DORIS_USER", "root"),
        "DORIS_PASSWORD": os.getenv("DORIS_PASSWORD", ""),
    }


def doris_conn(cfg: dict[str, str]):
    return pymysql.connect(
        host=cfg["DORIS_FE_HOST"],
        port=int(cfg["DORIS_QUERY_PORT"]),
        user=cfg["DORIS_USER"],
        password=cfg["DORIS_PASSWORD"],
        database=cfg["DORIS_DB"],
        charset="utf8mb4",
        autocommit=True,
        connect_timeout=5,
    )


def wait_for_doris(cfg: dict[str, str], attempts: int = 40, interval: int = 5) -> None:
    last_err: Exception | None = None
    for i in range(1, attempts + 1):
        try:
            conn = doris_conn(cfg)
            with conn.cursor() as cur:
                cur.execute("SELECT 1")
            conn.close()
            print(f"[ok  ] Doris FE 已就绪 ({cfg['DORIS_FE_HOST']}:{cfg['DORIS_QUERY_PORT']})")
            return
        except Exception as exc:  # Doris FE 启动需要 20~60 秒
            last_err = exc
            print(f"[wait] Doris FE 尚未就绪 ({i}/{attempts}): {exc}")
            time.sleep(interval)
    raise RuntimeError(f"Doris FE 连接失败: {last_err}")


def truncate_ods(cfg: dict[str, str], tables: list[dict]) -> None:
    conn = doris_conn(cfg)
    try:
        with conn.cursor() as cur:
            cur.execute(f"USE `{cfg['DORIS_DB']}`")
            for t in tables:
                cur.execute(f"TRUNCATE TABLE `{t['doris_table']}`")
    finally:
        conn.close()


def render_job(cfg: dict[str, str], job: dict, out_dir: Path) -> Path:
    cols = ", ".join(f"`{c}`" for c in job["columns"])
    query = f"SELECT {cols} FROM `{job['mysql_table']}`"
    values = {
        **cfg,
        "QUERY": query,
        "DORIS_TABLE": job["doris_table"],
    }
    text = TEMPLATE.read_text(encoding="utf-8")
    for key, val in values.items():
        text = text.replace("{{" + key + "}}", str(val))
    conf_path = out_dir / f"sync_{job['mysql_table']}.conf"
    conf_path.write_text(text, encoding="utf-8")
    return conf_path


def seatunnel_bin() -> Path:
    home = Path(os.getenv("SEATUNNEL_HOME", "/opt/seatunnel"))
    candidates = [home / "bin" / "seatunnel.sh", home / "bin" / "seatunnel.cmd"]
    for cand in candidates:
        if cand.exists():
            return cand
    raise FileNotFoundError(
        f"未找到 SeaTunnel 可执行文件（查找目录 {home}/bin）。"
        "请确认 SEATUNNEL_HOME 指向安装目录，或使用 docker compose 中的 airflow 镜像（已内置）。"
    )


def run_job(binary: Path, conf: Path) -> None:
    cmd = [str(binary), "-m", "local", "-c", str(conf)]
    print(f"[run ] {' '.join(cmd)}")
    proc = subprocess.run(cmd, capture_output=True, text=True, timeout=1800)
    tail = "\n".join((proc.stdout + "\n" + proc.stderr).splitlines()[-25:])
    print(tail)
    if proc.returncode != 0:
        raise RuntimeError(f"SeaTunnel 作业失败: {conf.name} (exit={proc.returncode})")


def sync(tables_filter: list[str] | None = None) -> list[str]:
    cfg = config()
    jobs = json.loads(TABLE_SPECS.read_text(encoding="utf-8"))["tables"]
    if tables_filter:
        jobs = [j for j in jobs if j["mysql_table"] in tables_filter or j["doris_table"] in tables_filter]
        if not jobs:
            raise ValueError(f"未找到指定表: {tables_filter}")

    wait_for_doris(cfg)
    print(f"[info] 清空 Doris ODS 表: {[j['doris_table'] for j in jobs]}")
    truncate_ods(cfg, jobs)

    binary = seatunnel_bin()
    done: list[str] = []
    with tempfile.TemporaryDirectory(prefix="seatunnel_jobs_") as tmp:
        out_dir = Path(tmp)
        for job in jobs:
            conf = render_job(cfg, job, out_dir)
            started = time.time()
            run_job(binary, conf)
            done.append(job["doris_table"])
            print(f"[ok  ] {job['mysql_table']} -> {job['doris_table']}  ({time.time() - started:.1f}s)")
    return done


def main() -> int:
    parser = argparse.ArgumentParser(description="SeaTunnel 同步 MySQL ODS 到 Doris ODS")
    parser.add_argument("--tables", default="", help="仅同步指定表，逗号分隔（默认全部）")
    args = parser.parse_args()
    tables = [t.strip() for t in args.tables.split(",") if t.strip()] or None
    done = sync(tables)
    print(f"[done] 共同步 {len(done)} 张表")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:
        print(f"[fail] {exc}", file=sys.stderr)
        raise
