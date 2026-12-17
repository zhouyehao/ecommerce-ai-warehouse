# Olist 电商数据仓库与 AI 问数 —— 常用命令
# Windows 未安装 make 时，可直接执行对应 python 命令（见 README）

.PHONY: help local local-build local-export eval-sql up down ps logs ingest sync dw trigger bootstrap-superset shell-mysql shell-doris

help:
	@echo "local             本地 DuckDB 全链路（下载->ODS->DWD->DWS->ADS->DQ->导出 KPI）"
	@echo "eval-sql          执行 AI 问数黄金评测集（需要先跑 local）"
	@echo "up / down         启动 / 停止 Docker 全栈（MySQL + Doris + Airflow + Superset）"
	@echo "ingest            在 Airflow 容器内执行下载 + MySQL 装载"
	@echo "sync              SeaTunnel 同步 MySQL ODS -> Doris ODS"
	@echo "dw                执行 Doris DDL + DWD/DWS/ADS 构建 + 数据质量检查"
	@echo "trigger           手动触发 Airflow DAG olist_dwh_dag"
	@echo "bootstrap-superset 初始化 Superset 数据源、数据集、看板"
	@echo "ps / logs         查看容器状态 / 日志"

local:
	python local/run_local.py

eval-sql:
	python ai/eval/run_golden_eval.py

up:
	docker compose up -d --build

down:
	docker compose down

ps:
	docker compose ps

logs:
	docker compose logs -f --tail=100 airflow-scheduler doris-fe

ingest:
	docker compose exec airflow-scheduler python -m ingestion.run_ingest

sync:
	docker compose exec airflow-scheduler python seatunnel/sync.py

dw:
	docker compose exec airflow-scheduler python pipeline/run_sql.py --all

trigger:
	docker compose exec airflow-scheduler airflow dags trigger olist_dwh_dag

bootstrap-superset:
	docker compose exec superset python /app/project/superset/bootstrap_superset.py

shell-mysql:
	docker compose exec mysql mysql -uroot -p$$MYSQL_ROOT_PASSWORD olist_ods

shell-doris:
	docker compose exec doris-fe mysql -h127.0.0.1 -P9030 -uroot olist_dw
