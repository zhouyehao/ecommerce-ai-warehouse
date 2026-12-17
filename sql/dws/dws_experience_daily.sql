-- 目标表: dws_experience_daily
-- grain: 购买日（delivered 订单）
-- 口径:
--   avg_delivery_days = 有签收时间订单的 delivery_days 均值；
--   late_rate = 超时订单数 / 有签收时间订单数（is_late 非空）；
--   bad_review_rate = 差评（<=2 星）订单数 / 有评价订单数。
INSERT INTO dws_experience_daily
SELECT
    o.purchase_date AS dt,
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
GROUP BY o.purchase_date;
