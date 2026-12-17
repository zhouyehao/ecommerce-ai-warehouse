# AI 问数（WrenAI 语义层）使用与评测

本项目把 AI 问数做成**可版本管理、可治理、可评测**的三层结构，而不是直接让大模型猜表名写 SQL：

```
ADS 数据集市（8 张表，唯一对外暴露的数据源）
        │
        ▼
WrenAI 语义层项目 ai/wren_project/
  ├── models/            8 个模型（字段类型 + 中文业务描述，屏蔽原始表）
  ├── relationships.yml  模型间关系（RFM 分层 -> RFM 明细）
  ├── cubes/             预定义指标立方体（monthly_business / category_performance / seller_tiers）
  ├── knowledge/rules/   指标口径、时间规则、数据陷阱（随检索注入 Agent 上下文）
  └── knowledge/sql/     10 组自然语言 -> 标准 SQL 示例（记忆库）
        │
        ▼
黄金评测集 ai/eval/
  ├── questions.json      30 条自然语言问题 + 标准 SQL
  ├── run_golden_eval.py  本地执行标准 SQL 生成 golden_results.json（已 30/30 通过）
  └── golden_results.json 标准答案（用于对比 WrenAI 生成 SQL 的结果一致率）
```

## 1. 为什么用 WrenAI 语义层 + ADS 集市

| 常见做法 | 问题 | 本项目做法 |
|---|---|---|
| 把 ODS/DWD 几十张原始表直接交给大模型 | 字段多、命名晦涩、口径不一，模型容易选错表/写错口径 | 只暴露 8 张 ADS 结果表，每个字段带中文业务描述 |
| 用提示词口头约定口径 | 提示词散落、改口径要改多处、无法回归 | 口径写进 `knowledge/rules/*.md` 与 `docs/metric_dictionary.md`，进 Git 版本管理 |
| 只在 UI 里调通几个问题 | 无法量化"问数准不准" | 30 条黄金评测集覆盖 7 大主题，可重复回归 |

## 2. 目录结构

```
ai/
├── wren_project/                  # WrenAI 项目（schema_version: 5，YAML 源文件）
│   ├── wren_project.yml           # 项目元数据：data_source: mysql, profile: olist-doris
│   ├── models/<model>/metadata.yml
│   ├── relationships.yml
│   ├── cubes/<cube>/metadata.yml
│   ├── knowledge/rules/*.md
│   ├── knowledge/sql/*.md
│   └── connection_info.example.json
└── eval/
    ├── questions.json
    ├── run_golden_eval.py
    └── golden_results.json
```

模型清单（对应 ADS 8 张表）：`ads_ops_overview`、`ads_kpi_monthly`、`ads_category_perf`、`ads_seller_abc`、`ads_delivery_sla_state`、`ads_customer_rfm`、`ads_customer_rfm_segment`、`ads_payment_mix`。

## 3. 接入 WrenAI（Doris 作为 MySQL 协议数据源）

WrenAI 提供开源 CLI（`wren`，安装方式见其官方 README / Quickstart：https://github.com/Canner/WrenAI ），核心工作流：

```bash
# 1) 安装 wren CLI 后，进入语义层项目目录
cd ai/wren_project

# 2) 复制连接配置，指向 Doris FE（MySQL 协议 9030）
cp connection_info.example.json ~/.wren/connection_info.json
#    在容器/远程环境使用时：host 改为 doris-fe 或服务器 IP，database 为 olist_dw，user=root，password 按 .env

# 3) 编译语义层（YAML -> target/mdl.json）
wren context build

# 4) 校验与查询
wren dry-run --sql 'SELECT stat_month, gmv FROM "ads_kpi_monthly" ORDER BY stat_month LIMIT 3'
wren query --sql 'SELECT gmv, delivered_orders, aov FROM "ads_ops_overview"'
wren query --read-only --sql 'SELECT abc_class, COUNT(*) AS sellers, SUM(gmv) AS gmv FROM "ads_seller_abc" GROUP BY abc_class'

# 5) 查看 Agent 规则与自然语言问数（需要配置 Agent/模型）
wren context instructions
wren ask "2018 年 3 月的 GMV 和超时率是多少？" --guided
wren ask "超时率超过 10% 的州有哪些？" --direct

# 6) 把知识库问题对写入记忆并建立索引（修改 knowledge/sql/ 后执行）
wren memory store
wren memory index
```

说明：
- `wren_project.yml` 中 `data_source: mysql`，`profile: olist-doris`；模型 `table_reference` 指向 `olist_dw.<ADS 表>`，Wren 通过 MySQL 驱动连接 Doris FE（Doris FE 兼容 MySQL 协议）。
- 若你的 Wren 版本对 `doris` 数据源有原生支持，可把 `data_source` 改为 `doris`，模型 `ref_sql`/视图方言也支持 `doris`（官方支持方言列表含 `doris`）。
- 具体 CLI 命令以所装版本 `wren --help` 为准；本项目 YAML 字段严格遵循 WrenAI 官方 MDL schema（schema_version 5，snake_case 字段、`table_reference`、`properties.description`、`join_type` 等）。

### 模型对外暴露的语义要点

- 每个模型的字段都带中文 `properties.description`，例如 `ads_ops_overview.gmv`：「GMV（成交总额，巴西雷亚尔 BRL）= 有效订单的商品金额 + 运费」。
- `knowledge/rules/01_metric_rules.md`：口径总则、表选择指南、问法到字段映射。
- `knowledge/rules/02_time_rules.md`：`stat_month` 月初日期语义、数据只到 2018-08、同比只比 1-8 月。
- `knowledge/rules/03_caveats.md`：品类订单数不可加总、月度比率不可 SUM、RFM 快照日 2018-09-01、只读约束等。

## 4. 评测：30 条黄金题 + 标准答案

### 4.1 本地验证标准 SQL（已通过）

```bash
python local/run_local.py            # 构建本地数仓镜像
python ai/eval/run_golden_eval.py    # 执行 30 条标准 SQL 并生成标准答案
```

实测结果：**30/30 通过**，覆盖：

| 主题 | 题号 | 题量 | 典型问题 |
|---|---|---|---|
| 整体总览 `overview` | Q01-Q04 | 4 | 整体 GMV / 客单价 / 复购率、超时率与差评率 |
| 月度趋势 `monthly` | Q05-Q10 | 6 | 2018-03 指标、2018 各季度 GMV、超时率最高 3 个月 |
| 品类 `category` | Q11-Q16 | 6 | GMV Top5 品类、差评率最高品类、运费占比、Top10 集中度 |
| 卖家 `seller` | Q17-Q20 | 4 | ABC 分层占比、A 类门槛、卖家州 Top5、Top10 卖家集中度 |
| 地域 `state` | Q21-Q24 | 4 | 超时率 >10% 的州、订单量 Top5 州、SP 指标、时效最差州 |
| 客户 RFM `rfm` | Q25-Q29 | 5 | 分层占比、核心+流失预警合计占比、复购客户数、高价值流失客户 |
| 支付 `payment` | Q30 | 1 | 各支付方式订单/金额占比与平均分期数 |

难度分布：easy 12 题、medium 15 题、hard 3 题（Q16 Top10 品类集中度、Q24 时效缓冲天数、Q29 多条件筛选）。

### 4.2 如何衡量 WrenAI 问数准确率

1. 对 `questions.json` 中每条 `question`，用 WrenAI 生成并执行 SQL（`wren ask ...` 或接 Agent），记录返回结果；
2. 与 `golden_results.json` 中对应 `id` 的 `rows` 对比（数值允许四舍五入误差，如 ±0.01；百分比允许小数/百分号表示差异）；
3. 指标：
   - **SQL 可执行率** = 生成的 SQL 能成功执行的题数 / 30
   - **结果一致率（Execution Accuracy）** = 返回结果与标准答案一致的题数 / 30
   - 按主题拆分，定位是"口径规则缺失"还是"字段描述不清"，再回头改 `models/*/metadata.yml` 或 `knowledge/rules/*.md`，形成闭环。

## 5. 扩展建议

- **新增问题**：先写进 `ai/eval/questions.json` 并在本地跑通标准 SQL，再补充 `knowledge/sql/` 示例，最后改语义层；
- **新增 ADS 表**：在 `sql/ads/` 增加 SQL 与 Doris DDL，同时在 `ai/wren_project/models/` 增加对应 `metadata.yml`，让 AI 与 BI 同步获得新主题；
- **权限**：生产环境给 WrenAI 配置只读账号（Doris 侧仅授予 `olist_dw` 的 SELECT 权限），并在查询入口使用 `--read-only` 限制单条分析查询。
