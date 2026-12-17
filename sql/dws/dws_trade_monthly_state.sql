-- 目标表: dws_trade_monthly_state
-- grain: 购买月 × 客户所在州（delivered 订单）
-- 口径: GMV / AOV 与交易主题一致（GMV = Σ price + freight）。
INSERT INTO dws_trade_monthly_state
WITH order_item AS (
    SELECT order_id, SUM(item_total) AS gmv, SUM(price) AS product_revenue, SUM(freight_value) AS freight_revenue
    FROM dwd_order_items
    GROUP BY order_id
)
SELECT
    o.purchase_month AS stat_month,
    o.customer_state AS customer_state,
    COUNT(DISTINCT o.order_id) AS order_count,
    ROUND(SUM(oi.gmv), 2) AS gmv,
    ROUND(SUM(oi.product_revenue), 2) AS product_revenue,
    ROUND(SUM(oi.freight_revenue), 2) AS freight_revenue,
    ROUND(SUM(oi.gmv) / NULLIF(COUNT(DISTINCT o.order_id), 0), 2) AS aov
FROM dwd_orders o
LEFT JOIN order_item oi ON o.order_id = oi.order_id
WHERE o.is_delivered = 1
GROUP BY o.purchase_month, o.customer_state;
