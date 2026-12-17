-- 目标表: dws_trade_monthly_category
-- grain: 购买月 × 品类（英文品类名，未翻译品类保留葡语原名，缺失归 unknown）
-- 口径: order_count 为该月购买该品类商品的去重订单数；跨品类订单会在多个品类各计一次。
INSERT INTO dws_trade_monthly_category
SELECT
    o.purchase_month AS stat_month,
    p.category_en AS category_en,
    COUNT(DISTINCT o.order_id) AS order_count,
    COUNT(*) AS item_count,
    COUNT(DISTINCT i.seller_id) AS seller_count,
    ROUND(SUM(i.item_total), 2) AS gmv,
    ROUND(SUM(i.price), 2) AS product_revenue,
    ROUND(SUM(i.freight_value), 2) AS freight_revenue,
    ROUND(AVG(i.price), 2) AS avg_item_price
FROM dwd_order_items i
JOIN dwd_orders o ON i.order_id = o.order_id AND o.is_delivered = 1
JOIN dim_products p ON i.product_id = p.product_id
GROUP BY o.purchase_month, p.category_en;
