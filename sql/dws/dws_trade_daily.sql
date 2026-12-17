-- 目标表: dws_trade_daily
-- grain: 购买日（delivered 订单，按 purchase_date 归属）
-- 口径: GMV = Σ(price + freight_value)；payment_amount = Σ 订单支付总额（对账用）；
--       AOV = GMV / 订单数。无商品的订单在 LEFT JOIN 后金额按 0 处理（实测 delivered 订单均有商品行）。
INSERT INTO dws_trade_daily
WITH order_item AS (
    SELECT
        order_id,
        COUNT(*) AS item_count,
        SUM(price) AS product_revenue,
        SUM(freight_value) AS freight_revenue,
        SUM(item_total) AS gmv
    FROM dwd_order_items
    GROUP BY order_id
)
SELECT
    o.purchase_date AS dt,
    COUNT(DISTINCT o.order_id) AS order_count,
    COALESCE(SUM(oi.item_count), 0) AS item_count,
    ROUND(COALESCE(SUM(oi.gmv), 0), 2) AS gmv,
    ROUND(COALESCE(SUM(oi.product_revenue), 0), 2) AS product_revenue,
    ROUND(COALESCE(SUM(oi.freight_revenue), 0), 2) AS freight_revenue,
    ROUND(COALESCE(SUM(oi.gmv), 0) / NULLIF(COUNT(DISTINCT o.order_id), 0), 2) AS aov,
    ROUND(COALESCE(SUM(COALESCE(p.payment_total, 0)), 0), 2) AS payment_amount
FROM dwd_orders o
LEFT JOIN order_item oi ON o.order_id = oi.order_id
LEFT JOIN dwd_order_payment_summary p ON o.order_id = p.order_id
WHERE o.is_delivered = 1
GROUP BY o.purchase_date;
