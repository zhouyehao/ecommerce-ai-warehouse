-- 目标表: ads_ops_overview
-- grain: 单行（统计窗口快照）
-- 口径: 窗口 2017-01-01 ~ 2018-08-31；placed_orders 为窗口内全部下单；
--       GMV / 客单价 / 复购率 / 时效 / 评价均按 docs/metric_dictionary.md 定义。
INSERT INTO ads_ops_overview
WITH win AS (
    SELECT CAST('2017-01-01' AS DATE) AS ws, CAST('2018-08-31' AS DATE) AS we
),
base AS (
    SELECT o.*
    FROM dwd_orders o
    CROSS JOIN win
    WHERE o.purchase_date BETWEEN win.ws AND win.we
),
order_base AS (
    SELECT
        COUNT(*) AS placed_orders,
        SUM(CASE WHEN order_status = 'canceled' THEN 1 ELSE 0 END) AS canceled_orders
    FROM base
),
trade AS (
    SELECT
        COUNT(DISTINCT b.order_id) AS delivered_orders,
        COUNT(*) AS item_count,
        ROUND(SUM(i.price), 2) AS product_revenue,
        ROUND(SUM(i.freight_value), 2) AS freight_revenue,
        ROUND(SUM(i.item_total), 2) AS gmv
    FROM base b
    JOIN dwd_order_items i ON b.order_id = i.order_id
    WHERE b.is_delivered = 1
),
pay AS (
    SELECT ROUND(SUM(COALESCE(p.payment_total, 0)), 2) AS payment_amount
    FROM base b
    LEFT JOIN dwd_order_payment_summary p ON b.order_id = p.order_id
    WHERE b.is_delivered = 1
),
cust AS (
    SELECT COUNT(DISTINCT c.customer_unique_id) AS active_customers
    FROM base b
    JOIN dim_customers c ON b.customer_id = c.customer_id
    WHERE b.is_delivered = 1
),
rep_base AS (
    SELECT c.customer_unique_id, COUNT(DISTINCT b.order_id) AS cnt
    FROM base b
    JOIN dim_customers c ON b.customer_id = c.customer_id
    WHERE b.is_delivered = 1
    GROUP BY c.customer_unique_id
),
rep AS (
    SELECT
        COUNT(*) AS total_customers,
        SUM(CASE WHEN cnt >= 2 THEN 1 ELSE 0 END) AS repeat_customers
    FROM rep_base
),
sell AS (
    SELECT COUNT(DISTINCT i.seller_id) AS active_sellers
    FROM base b
    JOIN dwd_order_items i ON b.order_id = i.order_id
    WHERE b.is_delivered = 1
),
exp AS (
    SELECT
        ROUND(AVG(b.delivery_days), 2) AS avg_delivery_days,
        ROUND(AVG(CASE WHEN b.delivery_days IS NOT NULL THEN b.is_late END), 4) AS late_rate,
        ROUND(AVG(r.review_score), 2) AS avg_review_score,
        ROUND(AVG(r.is_bad_review), 4) AS bad_review_rate
    FROM base b
    LEFT JOIN dwd_order_reviews r ON b.order_id = r.order_id
    WHERE b.is_delivered = 1
)
SELECT
    win.ws AS window_start,
    win.we AS window_end,
    ob.placed_orders,
    t.delivered_orders,
    ob.canceled_orders,
    ROUND(ob.canceled_orders * 1.0 / NULLIF(ob.placed_orders, 0), 4) AS cancel_rate,
    t.gmv,
    t.product_revenue,
    t.freight_revenue,
    ROUND(t.gmv / NULLIF(t.delivered_orders, 0), 2) AS aov,
    pay.payment_amount,
    t.item_count,
    c.active_customers,
    CAST(rp.repeat_customers AS BIGINT) AS repeat_customers,
    ROUND(rp.repeat_customers * 1.0 / NULLIF(rp.total_customers, 0), 4) AS repeat_rate,
    s.active_sellers,
    e.avg_delivery_days,
    e.late_rate,
    e.avg_review_score,
    e.bad_review_rate
FROM order_base ob
CROSS JOIN trade t
CROSS JOIN pay
CROSS JOIN cust c
CROSS JOIN rep rp
CROSS JOIN sell s
CROSS JOIN exp e
CROSS JOIN win;
