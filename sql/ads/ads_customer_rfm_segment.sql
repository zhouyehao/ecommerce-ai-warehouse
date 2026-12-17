-- 目标表: ads_customer_rfm_segment
-- grain: RFM 客户分层
-- 口径: 基于 ads_customer_rfm 按分层汇总人数、GMV、占比与均值指标。
INSERT INTO ads_customer_rfm_segment
WITH g AS (
    SELECT
        rfm_segment,
        COUNT(*) AS customer_count,
        SUM(total_gmv) AS gmv,
        AVG(recency_days) AS avg_recency_days,
        AVG(order_count) AS avg_order_count,
        AVG(total_gmv) AS avg_total_gmv
    FROM ads_customer_rfm
    GROUP BY rfm_segment
),
t AS (
    SELECT SUM(customer_count) AS total_customers, SUM(gmv) AS total_gmv
    FROM g
)
SELECT
    g.rfm_segment,
    g.customer_count,
    ROUND(g.customer_count * 1.0 / NULLIF(t.total_customers, 0), 4) AS customer_share,
    ROUND(g.gmv, 2) AS gmv,
    ROUND(g.gmv / NULLIF(t.total_gmv, 0), 4) AS gmv_share,
    ROUND(g.avg_recency_days, 1) AS avg_recency_days,
    ROUND(g.avg_order_count, 2) AS avg_order_count,
    ROUND(g.avg_total_gmv, 2) AS avg_total_gmv
FROM g
CROSS JOIN t;
