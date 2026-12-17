## 指标口径（必须遵守）

- 统计窗口：2017-01-01 ~ 2018-08-31（ADS 表已按该窗口过滤，直接查 ADS 即可，不要再自行加时间过滤，除非用户指定月份/年份）。
- 金额单位：巴西雷亚尔 BRL，不要换算成美元或人民币；保留 2 位小数。
- 有效订单（delivered order）：`order_status = 'delivered'`。
- GMV：有效订单的商品金额 + 运费（`Σ(price + freight_value)`）。
- 客单价 AOV：GMV / 有效订单数。
- 取消率：取消订单数 / 下单量（分母是全部下单，含未完成状态）。
- 复购率：窗口内有效订单数 >= 2 的自然人客户数 / 有效客户数；仅 `ads_ops_overview` 有该字段。
- 超时率 late_rate：签收日期晚于承诺送达日期的订单 / 有签收时间的有效订单。
- 差评率 bad_review_rate：1~2 星评价订单 / 有评价的订单；平均评分 avg_review_score 取值 1~5。
- 所有 *_rate / *_share 字段以**小数**存储（0.1314 表示 13.14%）。回答时换算为百分比并保留 1~2 位小数。

## 表选择指南（优先使用 ADS 数据集市）

- 整体 KPI（GMV、客单价、复购率、超时率、差评率）：`ads_ops_overview`（只有 1 行）。
- 月度趋势、环比、峰值、某年/某季度：`ads_kpi_monthly`（`stat_month` 为月初日期，20 个月）。
- 品类维度：`ads_category_perf`（1 行 1 品类，含 GMV 排名 gmv_rank）。
- 卖家分层与卖家州分布：`ads_seller_abc`（A/B/C 分层、gmv_share、gmv_cum_share）。
- 客户州履约与评价：`ads_delivery_sla_state`（1 行 1 州）。
- 客户分层汇总：`ads_customer_rfm_segment`；客户明细：`ads_customer_rfm`（93,104 行）。
- 支付方式结构：`ads_payment_mix`。

## 常见问法到字段的映射

- 销售额 / 营收 / 成交额 → `gmv`
- 订单量 / 单量（成交口径）→ `delivered_orders` 或 `order_count`；下单量 → `placed_orders`
- 客单价 → `aov`
- 超时率 / 延迟率 / 晚到率 → `late_rate`
- 差评率 / 负评率 → `bad_review_rate`
- 平均评分 → `avg_review_score`
- 履约天数 / 配送时长 → `avg_delivery_days`
- 客户数 → `active_customers`（overview）或 `customer_count`（segment）
- 卖家数 → `active_sellers`（overview）/ `COUNT(DISTINCT seller_id)`（seller_abc）
