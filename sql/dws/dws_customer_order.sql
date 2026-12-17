-- 目标表: dws_customer_order
-- grain: 自然人客户（customer_unique_id）
-- 口径: 统计窗口 2017-01-01 ~ 2018-08-31 内的 delivered 订单；total_gmv 与 GMV 口径一致。
INSERT INTO dws_customer_order
WITH order_item AS (
    SELECT order_id, SUM(item_total) AS gmv
    FROM dwd_order_items
    GROUP BY order_id
)
SELECT
    c.customer_unique_id AS customer_unique_id,
    MIN(o.purchase_date) AS first_order_date,
    MAX(o.purchase_date) AS last_order_date,
    COUNT(DISTINCT o.order_id) AS order_count,
    ROUND(SUM(oi.gmv), 2) AS total_gmv,
    ROUND(SUM(oi.gmv) / NULLIF(COUNT(DISTINCT o.order_id), 0), 2) AS avg_order_value
FROM dwd_orders o
JOIN dim_customers c ON o.customer_id = c.customer_id
JOIN order_item oi ON o.order_id = oi.order_id
WHERE o.is_delivered = 1
  AND o.purchase_date BETWEEN CAST('2017-01-01' AS DATE) AND CAST('2018-08-31' AS DATE)
GROUP BY c.customer_unique_id;
