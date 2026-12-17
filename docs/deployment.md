# 部署与运行手册

本项目提供两种运行方式：

| 方式 | 依赖 | 适用场景 | 验证状态 |
|---|---|---|---|
| **A. 本地 DuckDB 校验**（推荐先跑） | Python 3.10+、`pip install duckdb` | 10 分钟内看到全部数仓逻辑、KPI、业务洞察、AI 评测集结果 | 已在完整数据上全量验证（58/58 数据质量检查通过，30/30 黄金题通过） |
| **B. Docker 全栈** | Docker Desktop（建议 8GB+ 可用内存、20GB+ 磁盘） | 体验 MySQL → SeaTunnel → Doris → Airflow → Superset 完整链路 | 编排与脚本按各组件官方镜像/配置编写；开发机未安装 Docker，容器栈尚未实测，首次启动请按下方"排障"处理版本/就绪差异 |

---

## A. 本地 DuckDB 校验（无需 Docker）

```bash
# 1. 创建虚拟环境（可选）
python -m venv .venv && source .venv/bin/activate    # Windows: .venv\Scripts\activate

# 2. 安装依赖（仅 DuckDB）
pip install duckdb

# 3. 一键执行：下载数据（约 63MB，MD5 校验）→ ODS → DWD → DWS → ADS → 58 项数据质量检查 → 导出 KPI
python local/run_local.py

# 4. 执行 30 条 AI 问数黄金评测集，生成标准答案
python ai/eval/run_golden_eval.py
```

产出文件：

- `data/local/olist_local.duckdb`：本地数仓镜像（schema `olist_dw`，可用任意 DuckDB 客户端查询）
- `data/local/exports/*.csv`：8 张 ADS 表全量导出
- `data/local/kpi.json`：经营总览、月度 KPI、品类/卖家/州/RFM/支付汇总，供文档与复现使用
- `ai/eval/golden_results.json`：30 条问题的标准 SQL 结果

---

## B. Docker 全栈部署

### B1. 前置条件

- Docker Desktop（Windows 需开启 WSL2 后端）；`docker compose version` 可用
- 可用内存建议 ≥ 8GB（Doris BE 需要较多内存/虚拟内存空间），磁盘 ≥ 20GB（镜像 + 数据卷）
- 端口未被占用：`13306`（MySQL 宿主机映射，避免与本机 MySQL 冲突）、`8030/9030`（Doris FE）、`8040`（Doris BE）、`8080`（Airflow）、`8088`（Superset）
- Windows 下 Docker Desktop 需允许访问项目目录（用于挂载 `./data/raw`、DAG、SQL 等）

### B2. 启动

```bash
cp .env.example .env          # 可按需修改密码、镜像版本
docker compose up -d --build  # 首次会构建 Airflow（含 SeaTunnel）与 Superset 镜像，耗时较长
docker compose ps             # 等待 mysql healthy、doris-fe / doris-be / airflow / superset 均为 running
```

启动的服务：

| 服务 | 容器名 | 说明 | 访问 |
|---|---|---|---|
| MySQL 8.0 | `olist-mysql` | ODS 贴源库 `olist_ods`；自动执行 `docker/mysql/init/01_init.sql` | `localhost:13306`，root / `.env` 中 `MYSQL_ROOT_PASSWORD` |
| Doris FE | `olist-doris-fe` | 数仓 `olist_dw`（ODS 9 表 + DWD 8 表 + DWS 9 表 + ADS 8 表） | `localhost:9030`（MySQL 协议）、`http://localhost:8030`（Web UI） |
| Doris BE | `olist-doris-be` | 存储与计算节点；与 FE 通过 `doris-internal` 静态网络（172.20.80.0/24）通信 | `localhost:8040` |
| Airflow | `olist-airflow` | Airflow 2.10.5 单机（standalone：webserver + scheduler），内置 SeaTunnel 2.3.8 与 JRE | `http://localhost:8080`，账号 `.env` 的 `AIRFLOW_ADMIN_USER / AIRFLOW_ADMIN_PASSWORD`（默认 admin / admin） |
| Superset | `olist-superset` | Superset 4.1.1，连接 Doris（pymysql） | `http://localhost:8088`，账号 `SUPERSET_ADMIN_USER / SUPERSET_ADMIN_PASSWORD`（默认 admin / admin） |

### B3. 运行端到端管道

DAG `olist_dwh_dag` 默认不自动调度，触发一次即可：

```bash
# 方式 1：Airflow 容器内 CLI（make trigger）
docker compose exec airflow-scheduler airflow dags trigger olist_dwh_dag
```

> 变通：Web UI `http://localhost:8080` → DAGs → `olist_dwh_dag` → 点击 Trigger 按钮。
> 任务链：`download_olist -> load_mysql_ods -> init_doris_schema -> sync_mysql_to_doris -> build_dwd -> build_dws -> build_ads -> dq_checks`。
> 可以在 UI 中逐步查看每个任务日志；全链路约 3~8 分钟（取决于首次下载速度与机器性能）。

也可以按阶段手动执行（便于调试单个环节）：

```bash
docker compose exec airflow-scheduler python -m ingestion.download_olist   # 仅下载
docker compose exec airflow-scheduler python -m ingestion.load_mysql        # 仅装载 MySQL ODS
docker compose exec airflow-scheduler python pipeline/run_sql.py --ddl      # 仅建 Doris 表
docker compose exec airflow-scheduler python seatunnel/sync.py              # 仅 SeaTunnel 同步
docker compose exec airflow-scheduler python pipeline/run_sql.py --layer dwd
docker compose exec airflow-scheduler python pipeline/run_sql.py --all      # DDL + 全部层 + DQ
```

### B4. 初始化 Superset 看板

```bash
docker compose exec superset python /app/project/superset/bootstrap_superset.py
```

脚本会通过 Superset REST API 幂等创建：数据源 `Doris - olist_dw`、7 个数据集（含指标）、11 张图表、1 个看板「Olist 电商经营分析看板」。若个别图表因 Superset 版本 API 字段差异创建失败，脚本会打印响应体并继续，按 `docs/dashboard_design.md` 在 UI 中补齐即可。

### B5. 连接 AI 问数（WrenAI）

见 `docs/ai_ask.md`。核心：把 `ai/wren_project` 作为 Git 管理的 Wren 语义层项目，连接信息指向 `doris-fe:9030` / `olist_dw`。

### B6. 常用运维命令

```bash
make ps                    # 查看容器状态
make logs                  # 查看 Airflow 调度器与 Doris FE 日志
make down                  # 停止并移除容器（保留数据卷）
docker compose down -v     # 连同数据卷一起清理（谨慎：会删除 MySQL/Doris/Airflow/Superset 数据）
docker compose exec mysql mysql -uroot -p"$MYSQL_ROOT_PASSWORD" olist_ods -e "SELECT table_name, table_rows FROM information_schema.tables WHERE table_schema='olist_ods'"
docker compose exec airflow-scheduler python -m compileall -q /opt/airflow/project
```

### B7. 常见问题排查

| 现象 | 可能原因 | 处理 |
|---|---|---|
| `doris-be` 反复重启 | 宿主机内存不足或 `vm.max_map_count` 太小 | 关闭其他占内存程序，确保 Docker 可用内存 ≥ 8GB；Linux 宿主机执行 `sudo sysctl -w vm.max_map_count=2000000`；Windows 使用 Docker Desktop 默认已满足 |
| Airflow 连不上 Doris（`sync_mysql_to_doris` 超时） | Doris FE 首次启动 20~60 秒，BE 尚未注册 | 等 FE/BE 日志出现 ready 后重试任务；`sync.py` 已内置 40×5s 等待；必要时先 `airflow tasks test` 单步验证 |
| Fallback 到默认镜像版本失败 | 指定 tag 在镜像仓库不可用 | 修改 `.env` 中 `DORIS_VERSION / SUPERSET_VERSION / AIRFLOW_VERSION / SEATUNNEL_VERSION` 为可用版本，并同步修改 `docker/airflow/Dockerfile` 中 SeaTunnel 下载版本；Doris 镜像 tag 形如 `fe-2.1.7` / `be-2.1.7` |
| `docker compose up` 构建 Airflow 镜像慢 / 下载 SeaTunnel 超时 | 官方归档站网络慢 | 重试构建，或提前把 `apache-seatunnel-2.3.8-bin.tar.gz` 放到可达的内网镜像并修改 Dockerfile 下载地址 |
| Superset 登录后看不到 Doris 表 | 数据源 URI 或网络不通 | 在 Superset → Settings → Database Connections 测试连接；确认容器网络内 `doris-fe:9030` 可达：`docker compose exec superset python -c "import pymysql; pymysql.connect(host='doris-fe', port=9030, user='root', password='')"` |
| 本地已安装 MySQL 占用了 3306 | 宿主机 MySQL 正在运行（本项目已用 13306 映射避开） | 如 13306 也被占用，改 `.env` 中 `MYSQL_HOST_PORT` |
| `python local/run_local.py` 下载失败 | GitHub 网络不稳定 | 脚本自动重试 3 次；也可设置 `OLIST_MIRROR_BASE` 指向内网镜像；校验失败会明确报文件大小/MD5 不匹配 |

> **版本升级提示**：`.env` 中的版本按 2025 年稳定的官方镜像标签固定；各组件升级后接口可能变化（例如 Airflow 3.x 的 DAG API、Superset 6.x 的 REST API、Doris 4.x 的默认配置），升级前请对照官方文档调整 `docker-compose.yml`、`docker/airflow/Dockerfile` 与 `superset/bootstrap_superset.py`。

---

## C. 环境变量一览（`.env`）

| 变量 | 默认值 | 说明 |
|---|---|---|
| `MYSQL_ROOT_PASSWORD` | `olist_root_2026` | MySQL root 密码（Airflow 装载与 SeaTunnel 源使用） |
| `MYSQL_DATABASE` | `olist_ods` | ODS 库名 |
| `MYSQL_HOST_PORT` | `13306` | MySQL 映射到宿主机的端口 |
| `DORIS_VERSION` | `2.1.7` | Doris 镜像版本 |
| `DORIS_FE_HOST` / `DORIS_QUERY_PORT` | `doris-fe` / `9030` | 容器内 Doris FE 地址；本机运行脚本时改为 `localhost` / `9030` |
| `DORIS_DB` / `DORIS_USER` / `DORIS_PASSWORD` | `olist_dw` / `root` / 空 | Doris 库与账号 |
| `AIRFLOW_ADMIN_USER` / `AIRFLOW_ADMIN_PASSWORD` | `admin` / `admin` | Airflow 管理员（Superset 的独立配置见下） |
| `SUPERSET_ADMIN_USER` / `SUPERSET_ADMIN_PASSWORD` | `admin` / `admin` | Superset 管理员 |
| `SUPERSET_SECRET_KEY` | 示例值 | **生产必须改为随机长字符串** |
| `OLIST_RAW_DIR` | `<repo>/data/raw` | 原始 CSV 目录（Airflow 容器内为 `/opt/airflow/project/data/raw`） |
