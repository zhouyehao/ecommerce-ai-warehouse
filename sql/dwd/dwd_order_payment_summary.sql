-- 目标表: dwd_order_payment_summary
-- grain: 一行一订单
-- 规则:
--   1. payment_total = 该订单所有支付流水金额之和；
--   2. primary_payment_type = 金额最大的一笔流水的支付方式（金额相同取序号小的）；
--   3. max_installments = 该订单最大分期数。
INSERT INTO dwd_order_payment_summary
WITH agg AS (
    SELECT
        order_id,
        ROUND(SUM(CAST(NULLIF(payment_value, '') AS DECIMAL(12, 2))), 2) AS payment_total,
        COUNT(*) AS payment_count,
        MAX(CAST(NULLIF(payment_installments, '') AS INT)) AS max_installments
    FROM ods_olist_order_payments
    GROUP BY order_id
),
ranked AS (
    SELECT
        order_id,
        COALESCE(NULLIF(payment_type, ''), 'not_defined') AS primary_payment_type,
        ROW_NUMBER() OVER (
            PARTITION BY order_id
            ORDER BY CAST(NULLIF(payment_value, '') AS DECIMAL(12, 2)) DESC, CAST(payment_sequential AS INT) ASC
        ) AS rn
    FROM ods_olist_order_payments
)
SELECT
    a.order_id,
    CAST(a.payment_total AS DECIMAL(14, 2)) AS payment_total,
    CAST(a.payment_count AS INT) AS payment_count,
    CAST(a.max_installments AS INT) AS max_installments,
    r.primary_payment_type
FROM agg a
JOIN ranked r
    ON a.order_id = r.order_id AND r.rn = 1;
