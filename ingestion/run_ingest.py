"""一键执行：下载数据 -> 装载 MySQL ODS。供 Airflow 任务与 Makefile 调用。"""
from __future__ import annotations

from ingestion.download_olist import download_all
from ingestion.load_mysql import load_all


def run() -> dict[str, int]:
    download_all()
    return load_all()


if __name__ == "__main__":
    counts = run()
    print(f"[done] {counts}")
