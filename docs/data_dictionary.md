# 数据字典

> 行数为 2026-12-18 在完整 Olist 数据集上执行 `python local/run_local.py` 的实测值。
> DWD/DWS/ADS 的字段全文见 `sql/doris/ddl/*.sql`，此处给出粒度与核心字段说明。

## 1. ODS 贴源层（MySQL `olist_ods` → Doris `olist_dw.ods_*`，全部 VARCHAR 原样落地）

| 表 | 行数 | 粒度 | 说明 |
|---|---|---|---|
| `ods_olist_orders` | 99,441 | 一行一订单 | 订单状态与 5 个业务时间戳（字符串） |
| `ods_olist_order_items` | 112,650 | 一行一订单商品行 | 商品、卖家、价格、运费 |
| `ods_olist_order_payments` | 103,886 | 一行一支付流水 | 一个订单可有多笔支付 |
| `ods_olist_order_reviews` | 100,000 | 一行一评价 | 555 个订单有多条评价 |
| `ods_olist_customers` | 99,441 | 一行一订单客户编号 | `customer_id` 对应一次下单；`customer_unique_id` 才是自然人 |
| `ods_olist_products` | 32,951 | 一行一商品 | 610 个商品品类为空 |
| `ods_olist_sellers` | 3,095 | 一行一卖家 | — |
| `ods_product_category_name_translation` | 71 | 一行一品类翻译 | 葡语 → 英语 |
| `ods_dim_date` | 1,096 | 一行一日 | 2016-01-01 ~ 2018-12-31，含年/季/月/日/年月字段 |

MySQL 侧另有 `etl_load_audit`（装载审计：表名、行数、装载时间），不进入 Doris。

## 2. DWD 明细与维度层

| 表 | 行数 | 粒度 | 核心字段与加工说明 |
|---|---|---|---|
| `dim_customers` | 99,441 | 一行一 `customer_id` | `customer_unique_id`、`zip_code_prefix`、`city`、`state` |
| `dim_products` | 32,951 | 一行一商品 | `category_pt`（缺失→`unknown`）、`category_en`（缺翻译保留葡语）、长宽高/重量/体积 `volume_cm3`、图片数 |
| `dim_sellers` | 3,095 | 一行一卖家 | 邮编前缀、城市、州 |
| `dwd_orders` | 99,441 | 一行一订单 | 清洗后的 5 个时间戳、`purchase_date`、`purchase_month`（月初）、客户州/城市、`is_delivered`、`delivery_days`、`is_late` |
| `dwd_order_items` | 112,650 | 一行一订单商品行 | `price`、`freight_value`、`item_total = price + freight_value`、`shipping_limit_ts` |
| `dwd_order_payments` | 103,886 | 一行一支付流水 | `payment_type`（空→`not_defined`）、分期数、金额 |
| `dwd_order_payment_summary` | 99,440 | 一行一订单 | `payment_total`、`payment_count`、`max_installments`、`primary_payment_type`（金额最大的一笔） |
| `dwd_order_reviews` | 99,441 | 一行一订单最新评价 | 按创建时间/回复时间/评价 ID 降序取第一条；`has_comment`、`is_bad_review`（≤2 星） |

## 3. DWS 主题汇总层

| 表 | 行数 | 粒度 | 说明 |
|---|---|---|---|
| `dws_trade_daily` | 612 | 购买日 | 有效订单数、件数、GMV、商品额、运费、AOV、支付金额（全期未截窗口） |
| `dws_experience_daily` | 612 | 购买日 | 平均履约天数、超时单数/率、评价数、平均分、差评数/率 |
| `dws_trade_monthly` | 20 | 购买月 | 同交易日表口径，月粒度（2017-01 ~ 2018-08） |
| `dws_experience_monthly` | 20 | 购买月 | 同体验日表口径，月粒度 |
| `dws_trade_monthly_category` | 1,273 | 购买月 × 品类 | 订单数、件数、卖家数、GMV、商品额、运费、均价 |
| `dws_trade_monthly_state` | 556 | 购买月 × 客户州 | 订单数、GMV、商品额、运费、AOV |
| `dws_ops_monthly_state` | 556 | 购买月 × 客户州 | 平均履约天数、平均承诺天数、超时率、平均评分、差评率 |
| `dws_seller_monthly` | 16,068 | 购买月 × 卖家 | 订单数、件数、GMV、商品额、运费、均价、卖家州 |
| `dws_customer_order` | 93,104 | 自然人客户（窗口内） | 首末购买日、订单数、累计 GMV、客单价 |

## 4. ADS 应用集市层

| 表 | 行数 | 粒度 | 主要字段 |
|---|---|---|---|
| `ads_ops_overview` | 1 | 统计窗口单行快照 | 下单/有效/取消单量、取消率、GMV、商品额、运费、AOV、支付金额、件数、活跃客户、复购客户/率、活跃卖家、平均履约天数、超时率、平均评分、差评率 |
| `ads_kpi_monthly` | 20 | 购买月 | 年、季度、下单/有效/取消、取消率、GMV、商品额、运费、AOV、支付金额、平均履约天数、超时率、平均评分、差评率 |
| `ads_category_perf` | 74 | 品类（英文名） | 订单数、件数、卖家数、GMV、商品额、运费、运费占比、均价、平均履约天数、超时率、平均评分、差评率、GMV 排名 |
| `ads_seller_abc` | 2,945 | 卖家 | 卖家州、订单数、件数、GMV、商品额、运费、首末成交月、GMV 占比、累计占比、ABC 分层、排名 |
| `ads_delivery_sla_state` | 27 | 客户州 | 订单数、平均履约天数、平均承诺天数、超时率、平均评分、差评率、GMV |
| `ads_customer_rfm` | 93,104 | 自然人客户 | 首末购买日、`recency_days`、订单数、累计 GMV、客单价、R/F/M 得分、RFM 分层 |
| `ads_customer_rfm_segment` | 5 | RFM 分层 | 客户数、客户占比、GMV、GMV 占比、平均最近购买间隔、人均订单数、人均 GMV |
| `ads_payment_mix` | 4 | 主支付方式 | 订单数、订单占比、支付金额、金额占比、平均最大分期数 |

## 5. 源数据已知质量问题与处理方式

| 问题 | 影响范围 | 处理 |
|---|---|---|
| 订单状态 8 种：delivered 96,478、shipped 1,107、canceled 625、unavailable 609、invoiced 314、processing 301、created 5、approved 2 | `olist_orders` | `is_delivered` 标记；取消率单列 |
| 555 个订单有多条评价（总评价 100,000） | `olist_order_reviews` | 取最新一条，DWD 评价表 99,441 行 |
| 2,961 个订单有多笔支付流水 | `olist_order_payments` | 明细保留；汇总表按订单聚合，主支付方式取金额最大一笔 |
| 610 个商品品类缺失 | `olist_products` | 归为 `unknown` |
| 2 个品类无英文翻译 | `product_category_name_translation` | 保留葡语原名 |
| 775 个订单无商品行（均为非 delivered：canceled 164、unavailable 603、shipped 1、invoiced 2、created 5） | `olist_orders` 与 `olist_order_items` | 不影响 GMV；分析有效订单时天然排除 |
| 8 个 delivered 订单无签收时间 | `olist_orders` | 计入 GMV/订单数，不参与时效与超时率 |
| 1 个订单无支付流水；9 条支付流水金额 ≤ 0 | `olist_order_payments` | `payment_amount` 按实际流水汇总，对账尾差已记录 |
| 2016 年订单极少（约 330 单）；2018-09 后仅 20 单且多未完成 | 全表 | ADS 统计窗口统一为 2017-01-01 ~ 2018-08-31 |
