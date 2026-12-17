-- 目标表: dws_ops_monthly_state
-- grain: 购买月 × 客户所在州（delivered 订单）
-- 口径:
--   avg_promised_days = 下单日期到承诺送达日期的天数（平台承诺时效）；
--   late_rate / bad_review_rate 分母分别为有签收时间订单数 / 有评价订单数。
INSERT INTO dws_ops_monthly_state
SELECT
    o.purchase_month AS stat_month,
    o.customer_state AS customer_state,
    COUNT(*) AS order_count,
    ROUND(AVG(o.delivery_days), 2) AS avg_delivery_days,
    ROUND(AVG(DATEDIFF(o.estimated_delivery_date, o.purchase_date)), 2) AS avg_promised_days,
    ROUND(AVG(CASE WHEN o.delivery_days IS NOT NULL THEN o.is_late END), 4) AS late_rate,
    ROUND(AVG(r.review_score), 2) AS avg_review_score,
    ROUND(AVG(r.is_bad_review), 4) AS bad_review_rate
FROM dwd_orders o
LEFT JOIN dwd_order_reviews r ON o.order_id = r.order_id
WHERE o.is_delivered = 1
GROUP BY o.purchase_month, o.customer_state;
