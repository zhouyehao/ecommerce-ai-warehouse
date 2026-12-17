## 数据陷阱与注意事项

- **不要加总品类订单数**：`ads_category_perf.order_count` 对跨品类订单在各品类各计一次，SUM 会大于全平台有效订单数。平台订单数请用 `ads_ops_overview.delivered_orders` 或 `ads_kpi_monthly.delivered_orders`。
- **不要对月度比率直接 SUM**：`ads_kpi_monthly` 的 `late_rate`、`bad_review_rate`、`cancel_rate` 是月度比率，跨月汇总请用平均值（或只列出各月值），不要相加，也不要将其当作订单数加权。
- **RFM 快照日**：`ads_customer_rfm.recency_days` 以 2018-09-01 为快照日计算；分层字段 `rfm_segment` 的取值为：核心客户、潜力客户、流失预警、沉睡客户、一般客户。
- **RFM 分层规则**：R/F/M 用 NTILE(5) 打分（1 最低、5 最高）；核心客户 R>=4 且 F>=4 且 M>=4；潜力客户 R>=4；流失预警 R<=2 且 M>=4；沉睡客户 R<=2；其余为一般客户。
- **复购口径**：Olist 客户复购率很低（整体约 3.0%），`ads_customer_rfm.order_count >= 2` 即为复购客户。
- **支付对账差**：`ads_ops_overview.payment_amount` 与 `gmv` 有约 0.02% 的差额（支付流水与商品金额统计时点/代金券导致），属于正常现象。
- **品类缺失**：610 个商品品类缺失归为 `unknown`；`pc_gamer`、`portateis_cozinha_e_preparadores_de_alimentos` 两个品类没有英文翻译，保留葡语原名。
- **只读**：禁止生成 INSERT/UPDATE/DELETE/DDL 等多语句；只允许单条 SELECT 查询，并在需要时使用 LIMIT（默认不超过 1000 行）。
