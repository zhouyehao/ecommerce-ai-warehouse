-- 目标表: dwd_order_items
-- grain: 一行一订单商品行（order_id + order_item_id 唯一）
-- 规则: price / freight_value 统一 DECIMAL(12,2)；item_total = 商品金额 + 运费。
INSERT INTO dwd_order_items
SELECT
    order_id,
    CAST(order_item_id AS INT) AS order_item_id,
    product_id,
    seller_id,
    CAST(NULLIF(shipping_limit_date, '') AS TIMESTAMP) AS shipping_limit_ts,
    CAST(NULLIF(price, '') AS DECIMAL(12, 2)) AS price,
    CAST(NULLIF(freight_value, '') AS DECIMAL(12, 2)) AS freight_value,
    CAST(NULLIF(price, '') AS DECIMAL(12, 2)) + CAST(NULLIF(freight_value, '') AS DECIMAL(12, 2)) AS item_total
FROM ods_olist_order_items;
