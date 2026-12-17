-- 目标表: ads_kpi_monthly
-- grain: 购买月
-- 口径: 下单/取消来自 dwd_orders（窗口内）；成交指标来自 dws_trade_monthly；
--       时效与评价来自 dws_experience_monthly。cancel_rate = 取消单 / 下单量。
INSERT INTO ads_kpi_monthly
WITH base AS (
    SELECT
        purchase_month AS stat_month,
        COUNT(*) AS placed_orders,
        SUM(CASE WHEN order_status = 'canceled' THEN 1 ELSE 0 END) AS canceled_orders,
        SUM(CASE WHEN order_status = 'delivered' THEN 1 ELSE 0 END) AS delivered_orders
    FROM dwd_orders
    WHERE purchase_date BETWEEN CAST('2017-01-01' AS DATE) AND CAST('2018-08-31' AS DATE)
    GROUP BY purchase_month
)
SELECT
    b.stat_month,
    YEAR(b.stat_month) AS stat_year,
    QUARTER(b.stat_month) AS stat_quarter,
    b.placed_orders,
    b.delivered_orders,
    b.canceled_orders,
    ROUND(b.canceled_orders * 1.0 / NULLIF(b.placed_orders, 0), 4) AS cancel_rate,
    t.gmv,
    t.product_revenue,
    t.freight_revenue,
    t.aov,
    t.payment_amount,
    e.avg_delivery_days,
    e.late_rate,
    e.avg_review_score,
    e.bad_review_rate
FROM base b
JOIN dws_trade_monthly t ON b.stat_month = t.stat_month
JOIN dws_experience_monthly e ON b.stat_month = e.stat_month;
