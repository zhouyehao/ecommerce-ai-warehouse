# 指标字典

> 所有指标以 ADS 层字段为准；比率类字段统一以**小数**存储（如 0.1314 = 13.14%）。
> 默认统计窗口：购买日期 2017-01-01 ~ 2018-08-31。

## 1. 口径前提

| 术语 | 定义 |
|---|---|
| 下单量 | 窗口内所有订单数（`dwd_orders` 一行一订单，不限状态） |
| 有效订单 | `order_status = 'delivered'` 的订单 |
| 取消订单 | `order_status = 'canceled'` 的订单 |
| 签收时间有效订单 | 有效订单且 `order_delivered_customer_date` 非空（96,203 单；8 单缺失签收时间） |
| 自然人客户 | `customer_unique_id`（Olist 中 `customer_id` 是"一次下单"编号，会重复） |
| 复购客户 | 窗口内有效订单数 ≥ 2 的自然人客户 |

## 2. 核心指标

| 指标 | 字段 | 计算公式 | 所在表 | 备注 |
|---|---|---|---|---|
| GMV（成交总额） | `gmv` | `Σ(price + freight_value)`，仅有效订单 | `ads_ops_overview`、`ads_kpi_monthly`、`ads_category_perf`、`ads_seller_abc`、`ads_delivery_sla_state`、`ads_customer_rfm`、`ads_customer_rfm_segment` | 含运费；币种 BRL |
| 商品成交额 | `product_revenue` | `Σ(price)` | 同上（部分表） | 不含运费 |
| 运费收入 | `freight_revenue` | `Σ(freight_value)` | 同上（部分表） | 不含商品金额 |
| 有效订单数 | `delivered_orders` / `order_count` | `COUNT(DISTINCT order_id)`，条件 `is_delivered = 1` | `ads_ops_overview`、`ads_kpi_monthly`、`ads_category_perf` 等 | 品类表的 `order_count` 为"含该品类的订单数"，跨品类订单重复计数，**不可加总当平台订单数** |
| 下单量 | `placed_orders` | `COUNT(*)` 全部订单 | `ads_ops_overview`、`ads_kpi_monthly` | — |
| 取消订单数 | `canceled_orders` | `SUM(order_status = 'canceled')` | `ads_ops_overview`、`ads_kpi_monthly` | — |
| 取消率 | `cancel_rate` | 取消订单数 / 下单量 | `ads_ops_overview`、`ads_kpi_monthly` | 分母是全部下单 |
| 客单价 AOV | `aov` | GMV / 有效订单数 | `ads_ops_overview`、`ads_kpi_monthly` | — |
| 支付金额 | `payment_amount` | 有效订单的支付流水之和 | `ads_ops_overview`、`ads_kpi_monthly` | 对账口径；与 GMV 尾差约 +0.018% |
| 商品件数 | `item_count` | 有效订单的商品行数 | `ads_ops_overview` | — |
| 活跃客户数 | `active_customers` | 有效订单去重 `customer_unique_id` 数 | `ads_ops_overview` | — |
| 复购客户数 | `repeat_customers` | 有效订单数 ≥ 2 的客户数 | `ads_ops_overview` | — |
| 复购率 | `repeat_rate` | 复购客户数 / 活跃客户数 | `ads_ops_overview` | 仅总览表提供 |
| 活跃卖家数 | `active_sellers` | 有效订单去重 `seller_id` 数 | `ads_ops_overview` | — |
| 履约天数 | `delivery_days` / `avg_delivery_days` | `DATEDIFF(delivered_customer_ts, purchase_ts)`（按日期部分） | `dwd_orders`、`ads_delivery_sla_state`、`ads_category_perf` | 缺失签收时间不参与均值 |
| 承诺时效 | `avg_promised_days` | `DATEDIFF(estimated_delivery_date, purchase_date)` | `ads_delivery_sla_state` | 平台承诺天数 |
| 超时订单 | `is_late = 1` | 签收日期 > 承诺送达日期 | `dwd_orders` | 以日期比较，非时间戳 |
| 超时率 | `late_rate` | 超时订单数 / 签收时间有效订单数 | `ads_ops_overview`、`ads_kpi_monthly`、`ads_category_perf`、`ads_delivery_sla_state` | — |
| 评价分 | `review_score` / `avg_review_score` | 1~5 整数，取订单最新一条评价 | `dwd_order_reviews`、各 ADS 表 | 555 个多评价订单取最新一条 |
| 差评 | `is_bad_review = 1` | `review_score <= 2` | `dwd_order_reviews` | — |
| 差评率 | `bad_review_rate` | 差评订单数 / 有评价的有效订单数 | `ads_ops_overview`、`ads_kpi_monthly`、`ads_category_perf`、`ads_delivery_sla_state` | 分母不是全部有效订单 |
| 运费占比 | `freight_ratio` | 运费收入 / GMV | `ads_category_perf` | 品类视角 |
| 卖家 GMV 占比 | `gmv_share` | 卖家 GMV / 全部卖家 GMV | `ads_seller_abc` | — |
| 卖家 GMV 累计占比 | `gmv_cum_share` | 按 GMV 降序累计 GMV / 全部 GMV | `ads_seller_abc` | 用于 ABC 分层 |
| ABC 分层 | `abc_class` | 累计占比 ≤70% → A；≤90% → B；其余 → C | `ads_seller_abc` | 帕累托分层 |
| R / F / M 得分 | `r_score` / `f_score` / `m_score` | 各维度 `NTILE(5)` 分位，1 最低 5 最高 | `ads_customer_rfm` | R 以 2018-09-01 为快照日；F/M 窗口内 |
| RFM 分层 | `rfm_segment` | 核心客户：R≥4 且 F≥4 且 M≥4；潜力客户：R≥4（未达核心）；流失预警：R≤2 且 M≥4；沉睡客户：R≤2；其余：一般客户 | `ads_customer_rfm`、`ads_customer_rfm_segment` | 按优先级依次判断 |
| 支付方式占比 | `order_share` / `amount_share` | 该方式订单数（或支付金额）/ 全部有效订单（或总支付金额） | `ads_payment_mix` | 主支付方式 = 金额最大的一笔流水 |
| 平均最大分期数 | `avg_installments` | `AVG(max_installments)` | `ads_payment_mix` | 订单内最大分期数 |

## 3. 口径易错点

1. **品类订单数不可加总**：一个订单含多个品类商品时，会在每个品类各计 1 单。
2. **月度比率不可 SUM**：`ads_kpi_monthly` 的 `late_rate`、`bad_review_rate`、`cancel_rate` 是月度比率，跨月汇总应取平均或直接列示，不可相加。
3. **不要在 ADS 上再套一层时间过滤做全期指标**：ADS 已按窗口过滤；只有 `ads_kpi_monthly` 需要按 `stat_month` 选月份。
4. **复购率只在 `ads_ops_overview`**：其他表没有 `repeat_rate`，但可用 `ads_customer_rfm.order_count >= 2` 计算复购客户数。
5. **统计窗口**：2016 年 9-12 月仅约 330 单冷启动订单，2018-09 后仅 20 单且多为未完成状态，均不纳入 ADS。
