-- 目标表: dws_seller_monthly
-- grain: 购买月 × 卖家（delivered 订单商品行）
-- 口径: 按商品行汇总，gmv = Σ(price + freight_value)，order_count 为该卖家当月去重订单数。
INSERT INTO dws_seller_monthly
SELECT
    o.purchase_month AS stat_month,
    i.seller_id AS seller_id,
    s.seller_state AS seller_state,
    COUNT(DISTINCT o.order_id) AS order_count,
    COUNT(*) AS item_count,
    ROUND(SUM(i.item_total), 2) AS gmv,
    ROUND(SUM(i.price), 2) AS product_revenue,
    ROUND(SUM(i.freight_value), 2) AS freight_revenue,
    ROUND(AVG(i.price), 2) AS avg_item_price
FROM dwd_order_items i
JOIN dwd_orders o ON i.order_id = o.order_id AND o.is_delivered = 1
JOIN dim_sellers s ON i.seller_id = s.seller_id
GROUP BY o.purchase_month, i.seller_id, s.seller_state;
