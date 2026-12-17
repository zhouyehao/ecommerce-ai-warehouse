-- 目标表: ads_customer_rfm
-- grain: 自然人客户（customer_unique_id）
-- 口径:
--   R（Recency）= 快照日 2018-09-01 距最近一次购买的天数，越小越好；
--   F（Frequency）= 窗口内 delivered 订单数；M（Monetary）= 窗口内 GMV；
--   三个维度各自 NTILE(5) 分位打分（1 最低、5 最高），并列时按 customer_unique_id 保证确定性；
--   分层规则：核心客户 R>=4 且 F>=4 且 M>=4；潜力客户 R>=4；流失预警 R<=2 且 M>=4；
--             沉睡客户 R<=2；其余为一般客户。
INSERT INTO ads_customer_rfm
WITH base AS (
    SELECT
        customer_unique_id,
        first_order_date,
        last_order_date,
        order_count,
        total_gmv,
        avg_order_value,
        DATEDIFF(CAST('2018-09-01' AS DATE), last_order_date) AS recency_days
    FROM dws_customer_order
),
scored AS (
    SELECT
        customer_unique_id,
        first_order_date,
        last_order_date,
        recency_days,
        order_count,
        total_gmv,
        avg_order_value,
        NTILE(5) OVER (ORDER BY recency_days DESC, customer_unique_id) AS r_score,
        NTILE(5) OVER (ORDER BY order_count ASC, total_gmv ASC, customer_unique_id) AS f_score,
        NTILE(5) OVER (ORDER BY total_gmv ASC, customer_unique_id) AS m_score
    FROM base
)
SELECT
    customer_unique_id,
    first_order_date,
    last_order_date,
    recency_days,
    order_count,
    total_gmv,
    avg_order_value,
    CAST(r_score AS TINYINT) AS r_score,
    CAST(f_score AS TINYINT) AS f_score,
    CAST(m_score AS TINYINT) AS m_score,
    CASE
        WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN '核心客户'
        WHEN r_score >= 4 THEN '潜力客户'
        WHEN r_score <= 2 AND m_score >= 4 THEN '流失预警'
        WHEN r_score <= 2 THEN '沉睡客户'
        ELSE '一般客户'
    END AS rfm_segment
FROM scored;
