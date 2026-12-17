-- 目标表: ads_delivery_sla_state
-- grain: 客户所在州（27 个州 + 联邦区）
-- 口径: 窗口内 delivered 订单；avg_promised_days = 平台承诺时效（下单日至承诺送达日）；
--       late_rate = 实际签收日期晚于承诺日期的订单 / 有签收时间订单。
INSERT INTO ads_delivery_sla_state
WITH base AS (
    SELECT
        o.order_id AS order_id,
        o.customer_state AS customer_state,
        o.delivery_days AS delivery_days,
        DATEDIFF(o.estimated_delivery_date, o.purchase_date) AS promised_days,
        o.is_late AS is_late,
        r.review_score AS review_score,
        r.is_bad_review AS is_bad_review
    FROM dwd_orders o
    LEFT JOIN dwd_order_reviews r ON o.order_id = r.order_id
    WHERE o.is_delivered = 1
      AND o.purchase_date BETWEEN CAST('2017-01-01' AS DATE) AND CAST('2018-08-31' AS DATE)
),
state_gmv AS (
    SELECT
        o.customer_state AS customer_state,
        ROUND(SUM(i.item_total), 2) AS gmv
    FROM dwd_orders o
    JOIN dwd_order_items i ON o.order_id = i.order_id
    WHERE o.is_delivered = 1
      AND o.purchase_date BETWEEN CAST('2017-01-01' AS DATE) AND CAST('2018-08-31' AS DATE)
    GROUP BY o.customer_state
)
SELECT
    b.customer_state,
    COUNT(*) AS order_count,
    ROUND(AVG(b.delivery_days), 2) AS avg_delivery_days,
    ROUND(AVG(b.promised_days), 2) AS avg_promised_days,
    ROUND(AVG(CASE WHEN b.delivery_days IS NOT NULL THEN b.is_late END), 4) AS late_rate,
    ROUND(AVG(b.review_score), 2) AS avg_review_score,
    ROUND(AVG(b.is_bad_review), 4) AS bad_review_rate,
    g.gmv
FROM base b
JOIN state_gmv g ON b.customer_state = g.customer_state
GROUP BY b.customer_state, g.gmv;
