-- 目标表: dws_experience_monthly
-- grain: 购买月（delivered 订单）
-- 口径: 与 dws_experience_daily 完全一致，仅粒度由日聚合为月。
INSERT INTO dws_experience_monthly
SELECT
    o.purchase_month AS stat_month,
    COUNT(*) AS order_count,
    ROUND(AVG(o.delivery_days), 2) AS avg_delivery_days,
    SUM(CASE WHEN o.is_late = 1 THEN 1 ELSE 0 END) AS late_order_count,
    ROUND(
        SUM(CASE WHEN o.is_late = 1 THEN 1 ELSE 0 END) / NULLIF(COUNT(o.delivery_days), 0),
        4
    ) AS late_rate,
    COUNT(r.order_id) AS reviewed_order_count,
    ROUND(AVG(r.review_score), 2) AS avg_review_score,
    SUM(CASE WHEN r.is_bad_review = 1 THEN 1 ELSE 0 END) AS bad_review_count,
    ROUND(
        SUM(CASE WHEN r.is_bad_review = 1 THEN 1 ELSE 0 END) / NULLIF(COUNT(r.order_id), 0),
        4
    ) AS bad_review_rate
FROM dwd_orders o
LEFT JOIN dwd_order_reviews r ON o.order_id = r.order_id
WHERE o.is_delivered = 1
GROUP BY o.purchase_month;
