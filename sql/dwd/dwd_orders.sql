-- 目标表: dwd_orders
-- grain: 一行一订单
-- 清洗与派生规则:
--   1. 空字符串统一 NULLIF 后 CAST，避免空时间写入；
--   2. is_delivered = 1 仅当 order_status = 'delivered'；delivered 缺失签收时间的 8 单
--      仍计为 delivered（计入 GMV），但 delivery_days / is_late 置 NULL，不进入时效均值分母；
--   3. delivery_days = 签收时间与下单时间的天数差（DATEDIFF 按日期部分相减）；
--   4. is_late = 签收日期 > 承诺送达日期（estimated_delivery_date）记 1，否则 0；
--   5. purchase_month 统一为月初日期（2017-01-01 形式），便于按月分组与分区。
INSERT INTO dwd_orders
SELECT
    o.order_id,
    o.customer_id,
    c.customer_unique_id,
    o.order_status,
    CAST(NULLIF(o.order_purchase_timestamp, '') AS TIMESTAMP) AS purchase_ts,
    CAST(NULLIF(o.order_approved_at, '') AS TIMESTAMP) AS approved_ts,
    CAST(NULLIF(o.order_delivered_carrier_date, '') AS TIMESTAMP) AS delivered_carrier_ts,
    CAST(NULLIF(o.order_delivered_customer_date, '') AS TIMESTAMP) AS delivered_customer_ts,
    CAST(NULLIF(o.order_estimated_delivery_date, '') AS DATE) AS estimated_delivery_date,
    CAST(CAST(NULLIF(o.order_purchase_timestamp, '') AS TIMESTAMP) AS DATE) AS purchase_date,
    CAST(DATE_FORMAT(CAST(NULLIF(o.order_purchase_timestamp, '') AS TIMESTAMP), '%Y-%m-01') AS DATE) AS purchase_month,
    c.customer_state,
    c.customer_city,
    CASE WHEN o.order_status = 'delivered' THEN 1 ELSE 0 END AS is_delivered,
    CASE
        WHEN o.order_status = 'delivered' AND NULLIF(o.order_delivered_customer_date, '') IS NOT NULL
        THEN DATEDIFF(
                CAST(o.order_delivered_customer_date AS TIMESTAMP),
                CAST(o.order_purchase_timestamp AS TIMESTAMP)
             )
    END AS delivery_days,
    CASE
        WHEN o.order_status = 'delivered' AND NULLIF(o.order_delivered_customer_date, '') IS NOT NULL
        THEN CASE
                WHEN CAST(o.order_delivered_customer_date AS DATE) > CAST(o.order_estimated_delivery_date AS DATE)
                THEN 1 ELSE 0 END
    END AS is_late
FROM ods_olist_orders o
LEFT JOIN ods_olist_customers c
    ON o.customer_id = c.customer_id;
