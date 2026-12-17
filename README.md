# 电商数据仓库与 AI 问数平台（Olist AI Warehouse）

基于巴西电商平台 Olist 公开数据集（约 10 万订单 / 11 万订单行）构建的一套**端到端数据仓库 + BI + AI 问数**项目：

- **数据接入**：Python 下载并做 MD5 校验 → MySQL 8.0 贴源（ODS，全字段 VARCHAR）→ SeaTunnel 跨库同步到 Doris
- **数仓建模**：Apache Doris 2.1.7 内完成 ODS → DWD → DWS → ADS 四层建模（34 张表），所有批次任务 TRUNCATE + INSERT 幂等重刷
- **调度与质量**：Airflow DAG 串起 8 个任务，58 条 SQL 断言覆盖唯一性、行数守恒、参照完整性与指标对账
- **BI 看板**：Apache Superset 4.1.1，7 个数据集、11 张图表、1 张经营分析看板
- **AI 问数**：WrenAI 语义层（MDL：8 个模型、3 个 Cube、3 份口径规则、10 条 NL→SQL 记忆示例）+ 30 条自然语言问题黄金评测集
- **本地 / CI 可验证**：同一份分层 SQL 同时在 DuckDB 2.0 上全量执行，**58/58 数据质量断言通过、30/30 黄金题通过**

> 统计窗口：2017-01-01 ~ 2018-08-31；金额单位：巴西雷亚尔（BRL）。

---

## 1. 结果速览

| 指标 | 数值 | 指标 | 数值 |
|---|---|---|---|
| 下单量 | 99,092 | 有效订单数 | 96,211 |
| 取消率 | 0.59% | GMV | 15,373,120.01 |
| 客单价 AOV | 159.79 | 支付流水总额 | 15,375,875.44 |
| 活跃客户数 | 93,104 | 复购率 | 3.00% |
| 活跃卖家数 | 2,945 | 平均履约天数 | 12.48 天 |
| 超时率 | 6.79% | 平均评分 / 差评率 | 4.14 / 13.14% |

| 验证项 | 结果 |
|---|---|
| 本地 DuckDB 全链路（58 条 DQ 断言） | ✅ 58/58 通过 |
| AI 问数黄金评测集（标准 SQL 可执行 + 非空） | ✅ 30/30 通过 |
| 真实数据行数 | 订单 99,441 / 订单行 112,650 / 支付 103,886 / 评价 100,000 |

---

## 2. 架构

```mermaid
flowchart LR
    subgraph SRC[数据源]
        CSV[Olist 公开数据集<br/>8 张 CSV · 约 63MB]
    end

    subgraph ING[接入层]
        DL[Python 下载 + MD5 校验]
        ODS_MYSQL[(MySQL 8.0<br/>olist_ods · ODS 贴源)]
    end

    subgraph SYNC[同步]
        ST[Apache SeaTunnel 2.3<br/>Jdbc → Doris]
    end

    subgraph DW[Apache Doris 数仓 olist_dw]
        ODS[ODS 贴源<br/>9 张表]
        DWD[DWD 明细 + 维度<br/>8 张表]
        DWS[DWS 主题汇总<br/>9 张表]
        ADS[ADS 应用集市<br/>8 张表]
    end

    subgraph CONSUME[消费层]
        BI[Apache Superset<br/>看板 / SQL Lab]
        AI[WrenAI 语义层<br/>MDL + 知识库 + NL2SQL]
        EVAL[黄金评测集<br/>30 题]
    end

    subgraph ORCH[调度]
        AF[Airflow DAG<br/>olist_dwh_dag]
    end

    CSV --> DL --> ODS_MYSQL --> ST --> ODS
    ODS --> DWD --> DWS --> ADS
    ADS --> BI
    ADS --> AI
    EVAL -. 结果对齐 .-> AI
    AF -.编排/重试/依赖.-> DL
    AF -.编排.-> ST
    AF -.编排.-> DW
```

### 分层模型

| 层 | 存储 | 职责 | 表数 | 代表表 |
|---|---|---|---|---|
| ODS | MySQL `olist_ods` → Doris `olist_dw.ods_*` | 原样贴源，全 VARCHAR，不做类型转换 | 9 | `ods_orders`、`ods_order_items`、`ods_dim_date` |
| DWD | Doris | 清洗、类型转换、去重、派生度量（履约天数/超时/差评）、维度表 | 8 | `dwd_orders`、`dwd_order_items`、`dim_products` |
| DWS | Doris | 按交易/体验/客户/卖家主题，以日/月/品类/州/卖家/客户粒度轻度汇总 | 9 | `dws_trade_monthly`、`dws_seller_monthly`、`dws_customer_order` |
| ADS | Doris | 面向看板与问数的数据集市，一表一主题，已按统计窗口过滤 | 8 | `ads_ops_overview`、`ads_customer_rfm`、`ads_seller_abc` |

设计要点详见 [docs/architecture.md](docs/architecture.md)：为什么用 Doris 做数仓、为什么保留 MySQL 做 ODS、为什么业务 SQL 在 Doris 与 DuckDB 两端共用、幂等重刷策略、AI 问数的可治理设计。

---

## 3. 快速开始

### 方式 A：本地 DuckDB 一键校验（无需 Docker，约 5~10 分钟）

前置：Python 3.10+、能访问 GitHub raw 下载数据。

```bash
pip install duckdb
python local/run_local.py        # 下载(约63MB,MD5校验) → ODS → DWD → DWS → ADS → 58 项 DQ → 导出
python ai/eval/run_golden_eval.py  # 执行 30 条 AI 问数标准 SQL，生成 golden_results.json
```

预期输出末尾：

```
DQ checks: 58/58 passed
[OK] exported data/local/kpi.json
...
Golden eval: 30/30 PASS
```

产出：

- `data/local/olist_local.duckdb`：本地数仓镜像（schema `olist_dw`，34 张表）
- `data/local/exports/*.csv`：8 张 ADS 表导出
- `data/local/kpi.json`：总览、月度、品类、卖家、州、RFM、支付汇总
- `ai/eval/golden_results.json`：30 条自然语言问题的标准答案

### 方式 B：Docker 全栈（MySQL + Doris + Airflow + Superset）

```bash
cp .env.example .env
docker compose up -d --build     # 首次构建 Airflow（含 SeaTunnel/JRE）与 Superset 镜像
docker compose ps                # 等待 mysql healthy，其余服务 running
```

一键跑通端到端管道与看板：

```bash
make ingest           # 或在 Airflow 容器内：python -m ingestion.run_ingest
make sync             # SeaTunnel 同步 MySQL ODS → Doris ODS
make dw               # Doris DDL + DWD/DWS/ADS + 58 项 DQ
make bootstrap-superset
# 或直接触发 Airflow DAG（8 个任务自动串联）
make trigger
```

| 服务 | 访问地址 | 默认账号 |
|---|---|---|
| Airflow | http://localhost:8080 | admin / admin（`.env` 可改） |
| Superset | http://localhost:8088 | admin / admin（`.env` 可改） |
| Doris FE (MySQL 协议) | `localhost:9030` | root，无密码 |
| Doris Web UI | http://localhost:8030 | root |
| MySQL ODS | `localhost:13306` | root / `.env` 中 `MYSQL_ROOT_PASSWORD` |

> ⚠️ 开发机未安装 Docker，容器栈的编排、DDL、脚本均按各组件官方镜像与文档编写，但尚未在本机实测；首次启动如遇镜像版本、Doris BE 内存/虚拟内存、Superset 初始化差异，请对照 [docs/deployment.md](docs/deployment.md) 的排障章节处理。

---

## 4. AI 问数：语义层 + 黄金评测集

问数不直接用大模型"猜表名"，而是把口径固化在语义层和知识库中：

```
ai/
├── wren_project/                 # WrenAI 项目（MDL schema_version 5）
│   ├── wren_project.yml          # 数据源 mysql → olist_dw
│   ├── models/*/metadata.yml     # 8 张 ADS 表的模型、主键、字段中文说明
│   ├── relationships.yml         # RFM 明细 → 分层标签 多对一关系
│   ├── cubes/*/metadata.yml      # 3 个业务 Cube：月度经营、品类表现、卖家分层
│   └── knowledge/
│       ├── rules/                # 01 指标口径 / 02 时间规则 / 03 数据陷阱
│       └── sql/                  # 10 条自然语言 → 标准 SQL 记忆示例
└── eval/
    ├── questions.json            # 30 条自然语言问题（7 个主题、3 档难度）
    ├── run_golden_eval.py        # 在 DuckDB 上执行标准 SQL
    └── golden_results.json       # 标准答案（30/30 PASS）
```

接入步骤、Wren 命令（`wren context build / dry-run / query / memory index`）与评测口径见 [docs/ai_ask.md](docs/ai_ask.md)。

问答示例：

| 自然语言问题 | 命中语义 |
|---|---|
| "2018 年 1-8 月 GMV 比 2017 年同期增长多少？" | `ads_kpi_monthly`，同比只比 1–8 月 |
| "哪个月超时率最高？当月差评率是多少？" | `ads_kpi_monthly`，`late_rate` 与 `bad_review_rate` |
| "复购客户有多少人？占活跃客户多少？" | `ads_ops_overview`，复购 = 有效订单 ≥ 2 的自然人 |
| "哪些州履约最差？" | `ads_delivery_sla_state`，按超时率降序 |
| "各支付方式的订单占比与平均分期数？" | `ads_payment_mix` |

---

## 5. 业务洞察摘要

完整报告见 [docs/insights.md](docs/insights.md)。

1. **高速增长 + 大促压力测试**：2018 年 1-8 月 GMV 同比 +143.4%；2017-11 黑五 GMV 环比 +53.6%，但平均时效从 11.73 天升到 15.07 天、超时率 4.18% → 12.40%、差评率 11.46% → 16.93%。
2. **超时是差评首要驱动**：超时订单差评率 62.85%（平均 2.26 分），按时订单仅 9.52%（4.28 分），差 6.6 倍；月度超时率与差评率相关系数 0.932。
3. **品类集中且风险分化**：Top 10 品类贡献 62.42% GMV；`office_furniture` 评分最低 3.65、差评率 21.88%、履约 20.50 天；`health_beauty`、`watches_gifts` 增长最快（同比 +211.9% / +248.7%）。
4. **卖家帕累托 + 地域集中**：A 类 349 家卖家（11.85%）贡献 69.94% GMV（门槛 GMV ≥ 9,779.46）；但 Top 10 卖家仅占 12.96%，长尾很厚；SP 州卖家贡献 64.6% GMV。
5. **RFM 分层可落地**：核心 + 流失预警客户占 31.75%、贡献 59.59% GMV；流失预警中 757 人历史购买 ≥ 2 单、累计贡献 27.08 万 GMV，是最优先召回人群。
6. **RJ 是最大风险敞口**：12,310 单（12.79%）、GMV 第 2，但超时率 12.14%、差评率 18.76%；11 个州超时率超过 10%（AL 最高 21.46%）。
7. **支付结构**：信用卡占 75.48% 订单 / 78.46% 金额，平均最大分期 3.55；支付流水与 GMV 差异 +0.018%，属正常尾差。

---

## 6. 项目结构

```
ecommerce-ai-warehouse/
├── ingestion/                  # 下载(校验MD5) + 装载 MySQL ODS（9 表 + 日期维表 + 审计表）
│   └── sql/mysql_ods_ddl.sql
├── seatunnel/                  # SeaTunnel 2.3 Jdbc(MySQL) → Doris 同步（9 表映射 + 模板 + 脚本）
├── sql/
│   ├── doris/ddl/              # Doris 建表：00_ods / 01_dwd / 02_dws / 03_ads
│   ├── dwd/ dws/ ads/          # 各层业务 SQL（Doris 与 DuckDB 共用）
│   └── quality/dq_checks.sql   # 58 条数据质量断言
├── pipeline/run_sql.py         # Doris 执行器：DDL / 分层构建（自动 TRUNCATE）/ DQ
├── airflow/dags/olist_dwh_dag.py  # DAG olist_dwh_dag：8 个任务串行 + 重试 + DQ 失败阻断
├── docker/                     # Airflow(含SeaTunnel/JRE)、Superset、MySQL 初始化
├── docker-compose.yml          # mysql / doris-fe / doris-be / airflow-scheduler / superset
├── superset/bootstrap_superset.py  # REST API 建数据源、7 数据集、11 图表、看板
├── local/                      # DuckDB 本地校验：duckdb_ddl.sql + run_local.py
├── ai/                         # WrenAI 语义层工程 + 30 题黄金评测集
├── docs/                       # 架构、部署、指标口径、数据字典、看板设计、AI 问数、洞察
├── tools/profile_data.py       # 数据探查脚本
├── Makefile / .env.example / LICENSE
```

---

## 7. 文档索引

| 文档 | 内容 |
|---|---|
| [docs/architecture.md](docs/architecture.md) | 架构图、分层职责、关键设计决策、调度依赖、与数据中台组件对照 |
| [docs/deployment.md](docs/deployment.md) | 方式 A/B 部署步骤、服务清单、环境变量、全链路验证与排障 |
| [docs/metric_dictionary.md](docs/metric_dictionary.md) | GMV / AOV / 取消率 / 复购率 / 履约天数 / 超时率 / RFM / 卖家 ABC / 支付口径与易错点 |
| [docs/data_dictionary.md](docs/data_dictionary.md) | 34 张表粒度、主键、行数、数据质量问题及处理方式 |
| [docs/dashboard_design.md](docs/dashboard_design.md) | Superset 数据源、7 个数据集指标、看板布局、手工建图步骤、分析路径 |
| [docs/ai_ask.md](docs/ai_ask.md) | WrenAI 语义层结构与接入、知识库规则、评测方法与指标 |
| [docs/insights.md](docs/insights.md) | 7 条业务洞察与建议、总览表、数据质量备注 |

---

## 8. 口径与已知取舍

- **统计窗口**：剔除 2016 年冷启动与 2018-09 之后的不完整数据；`2018-08` 为完整月。
- **GMV**：订单行 `price + freight_value` 之和（`purchase` 时间在窗口内、排除 canceled/unavailable）；支付流水另算，二者差异 0.018% 属正常尾差，DQ 中仅作参考。
- **评价去重**：原始 100,000 条评价对应 99,441 个订单，555 个订单有多条评价，DWD 取最新一条。
- **缺失值**：610 个商品品类缺失归为 `unknown`；775 个无商品行订单全部为非 delivered 状态；8 个 delivered 订单缺签收时间，计入 GMV 但不进时效分母。
- **RFM 快照日**：2018-09-01，`NTILE(5)` 打分后规则分层；金额等指标已按 [docs/metric_dictionary.md](docs/metric_dictionary.md) 固化。
- **全量重刷**：数据为静态快照，所有表采用 DUPLICATE KEY + TRUNCATE + INSERT；若接增量/实时，再切 UNIQUE KEY + 分区增量。
- **容器栈未实测**：本机无 Docker，方式 B 的产物以官方镜像/文档为依据；方式 A 的逻辑与结果已在真实数据上全量验证。
- **AI 问数的数据库账号**：WrenAI 与 Superset 均建议只读账号连接 Doris（部署文档给出授权语句），防止模型生成写操作。

## License

[MIT](LICENSE)
