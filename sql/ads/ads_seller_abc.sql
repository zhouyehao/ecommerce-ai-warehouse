-- 目标表: ads_seller_abc
-- grain: 卖家
-- 口径: 窗口内 delivered 订单商品行；按 GMV 从高到低累计占比做 ABC 分层：
--       累计占比 <= 70% 为 A，<= 90% 为 B，其余为 C。
INSERT INTO ads_seller_abc
WITH s AS (
    SELECT
        i.seller_id AS seller_id,
        sp.seller_state AS seller_state,
        COUNT(DISTINCT o.order_id) AS order_count,
        COUNT(*) AS item_count,
        ROUND(SUM(i.item_total), 2) AS gmv,
        ROUND(SUM(i.price), 2) AS product_revenue,
        ROUND(SUM(i.freight_value), 2) AS freight_revenue,
        MIN(o.purchase_month) AS first_sale_month,
        MAX(o.purchase_month) AS last_sale_month
    FROM dwd_order_items i
    JOIN dwd_orders o ON i.order_id = o.order_id
    JOIN dim_sellers sp ON i.seller_id = sp.seller_id
    WHERE o.is_delivered = 1
      AND o.purchase_date BETWEEN CAST('2017-01-01' AS DATE) AND CAST('2018-08-31' AS DATE)
    GROUP BY i.seller_id, sp.seller_state
),
ranked AS (
    SELECT
        seller_id,
        gmv,
        ROW_NUMBER() OVER (ORDER BY gmv DESC, seller_id) AS gmv_rank,
        SUM(gmv) OVER (ORDER BY gmv DESC, seller_id ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS gmv_cum,
        SUM(gmv) OVER () AS total_gmv
    FROM s
)
SELECT
    s.seller_id,
    s.seller_state,
    s.order_count,
    s.item_count,
    s.gmv,
    s.product_revenue,
    s.freight_revenue,
    s.first_sale_month,
    s.last_sale_month,
    ROUND(r.gmv / NULLIF(r.total_gmv, 0), 6) AS gmv_share,
    ROUND(r.gmv_cum / NULLIF(r.total_gmv, 0), 6) AS gmv_cum_share,
    CASE
        WHEN r.gmv_cum / r.total_gmv <= 0.70 THEN 'A'
        WHEN r.gmv_cum / r.total_gmv <= 0.90 THEN 'B'
        ELSE 'C'
    END AS abc_class,
    CAST(r.gmv_rank AS INT) AS gmv_rank
FROM s
JOIN ranked r ON s.seller_id = r.seller_id;
