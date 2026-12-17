"""Olist 数仓端到端调度 DAG。

任务链：
  download_olist -> load_mysql_ods -> init_doris_schema -> sync_mysql_to_doris
                 -> build_dwd -> build_dws -> build_ads -> dq_checks

调度说明：
  - 数据为静态快照，DAG 不设自动调度（schedule=None），按需手动触发：
    Airflow UI 点击 Trigger DAG，或 `make trigger`；
  - 所有任务幂等：ODS / DWD / DWS / ADS 均为全量重刷（TRUNCATE + INSERT）。
"""
from __future__ import annotations

import os

import pendulum
from airflow import DAG
from airflow.operators.python import PythonOperator

PROJECT = "/opt/airflow/project"


def _download() -> None:
    from ingestion.download_olist import download_all

    download_all()


def _load_mysql() -> dict:
    from ingestion.load_mysql import load_all

    return load_all()


def _init_schema() -> None:
    from pipeline.run_sql import connect, init_schema

    conn = connect()
    try:
        init_schema(conn)
    finally:
        conn.close()


def _sync_ods() -> list:
    from seatunnel.sync import sync

    return sync()


def _build_layer(layer: str):
    def _run() -> None:
        from pipeline.run_sql import build_layer, connect

        conn = connect()
        try:
            with conn.cursor() as cur:
                cur.execute(f"USE `{os.getenv('DORIS_DB', 'olist_dw')}`")
            build_layer(conn, layer)
        finally:
            conn.close()

    return _run


def _dq() -> None:
    from pipeline.run_sql import connect, run_dq_checks

    conn = connect()
    try:
        with conn.cursor() as cur:
            cur.execute(f"USE `{os.getenv('DORIS_DB', 'olist_dw')}`")
        run_dq_checks(conn)
    finally:
        conn.close()


with DAG(
    dag_id="olist_dwh_dag",
    description="Olist 电商数仓：MySQL ODS -> SeaTunnel -> Doris DWD/DWS/ADS -> 数据质量检查",
    schedule=None,
    start_date=pendulum.datetime(2026, 1, 1, tz="Asia/Shanghai"),
    catchup=False,
    max_active_runs=1,
    tags=["olist", "data-warehouse", "doris", "seatunnel"],
    default_args={"owner": "zhouyehao", "retries": 1, "retry_delay": pendulum.duration(seconds=30)},
) as dag:
    download_olist = PythonOperator(task_id="download_olist", python_callable=_download)
    load_mysql_ods = PythonOperator(task_id="load_mysql_ods", python_callable=_load_mysql)
    init_doris_schema = PythonOperator(task_id="init_doris_schema", python_callable=_init_schema)
    sync_mysql_to_doris = PythonOperator(task_id="sync_mysql_to_doris", python_callable=_sync_ods)
    build_dwd = PythonOperator(task_id="build_dwd", python_callable=_build_layer("dwd"))
    build_dws = PythonOperator(task_id="build_dws", python_callable=_build_layer("dws"))
    build_ads = PythonOperator(task_id="build_ads", python_callable=_build_layer("ads"))
    dq_checks = PythonOperator(task_id="dq_checks", python_callable=_dq)

    (
        download_olist
        >> load_mysql_ods
        >> init_doris_schema
        >> sync_mysql_to_doris
        >> build_dwd
        >> build_dws
        >> build_ads
        >> dq_checks
    )
