-- 目标表: ads_payment_mix
-- grain: 订单主支付方式（金额最大的一笔流水）
-- 口径: 窗口内 delivered 订单；order_share = 订单数占比，amount_share = 支付金额占比，
--       avg_installments = 该支付方式订单的平均最大分期数。
INSERT INTO ads_payment_mix
WITH base AS (
    SELECT
        p.primary_payment_type AS primary_payment_type,
        p.payment_total AS payment_total,
        p.max_installments AS max_installments
    FROM dwd_orders o
    JOIN dwd_order_payment_summary p ON o.order_id = p.order_id
    WHERE o.is_delivered = 1
      AND o.purchase_date BETWEEN CAST('2017-01-01' AS DATE) AND CAST('2018-08-31' AS DATE)
),
agg AS (
    SELECT
        primary_payment_type,
        COUNT(*) AS order_count,
        SUM(payment_total) AS payment_amount,
        AVG(max_installments) AS avg_installments
    FROM base
    GROUP BY primary_payment_type
),
t AS (
    SELECT SUM(order_count) AS total_orders, SUM(payment_amount) AS total_amount
    FROM agg
)
SELECT
    a.primary_payment_type,
    a.order_count,
    ROUND(a.order_count * 1.0 / NULLIF(t.total_orders, 0), 4) AS order_share,
    ROUND(a.payment_amount, 2) AS payment_amount,
    ROUND(a.payment_amount / NULLIF(t.total_amount, 0), 4) AS amount_share,
    ROUND(a.avg_installments, 2) AS avg_installments
FROM agg a
CROSS JOIN t;
