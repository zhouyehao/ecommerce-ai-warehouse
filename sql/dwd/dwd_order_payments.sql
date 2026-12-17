-- 目标表: dwd_order_payments
-- grain: 一行一支付流水（order_id + payment_sequential 唯一）
-- 规则: 一个订单可能拆成多笔支付（信用卡 + 代金券等），明细层保留全部流水。
INSERT INTO dwd_order_payments
SELECT
    order_id,
    CAST(payment_sequential AS INT) AS payment_sequential,
    COALESCE(NULLIF(payment_type, ''), 'not_defined') AS payment_type,
    CAST(NULLIF(payment_installments, '') AS INT) AS payment_installments,
    CAST(NULLIF(payment_value, '') AS DECIMAL(12, 2)) AS payment_value
FROM ods_olist_order_payments;
