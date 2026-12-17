-- 目标表: ads_category_perf
-- grain: 品类（英文品类名）
-- 口径: 窗口 2017-01-01 ~ 2018-08-31、delivered 订单；
--       履约/评价按"订单-品类"去重后计算，避免一单多品类重复计入；
--       gmv_rank 按 GMV 降序排名；freight_ratio = 运费 / GMV。
INSERT INTO ads_category_perf
WITH cat AS (
    SELECT
        p.category_en AS category_en,
        COUNT(DISTINCT i.order_id) AS order_count,
        COUNT(*) AS item_count,
        COUNT(DISTINCT i.seller_id) AS seller_count,
        ROUND(SUM(i.item_total), 2) AS gmv,
        ROUND(SUM(i.price), 2) AS product_revenue,
        ROUND(SUM(i.freight_value), 2) AS freight_revenue,
        ROUND(AVG(i.price), 2) AS avg_item_price
    FROM dwd_order_items i
    JOIN dwd_orders o ON i.order_id = o.order_id
    JOIN dim_products p ON i.product_id = p.product_id
    WHERE o.is_delivered = 1
      AND o.purchase_date BETWEEN CAST('2017-01-01' AS DATE) AND CAST('2018-08-31' AS DATE)
    GROUP BY p.category_en
),
cat_order AS (
    SELECT DISTINCT
        p.category_en AS category_en,
        o.order_id AS order_id,
        o.delivery_days AS delivery_days,
        o.is_late AS is_late,
        r.review_score AS review_score,
        r.is_bad_review AS is_bad_review
    FROM dwd_orders o
    JOIN dwd_order_items i ON o.order_id = i.order_id
    JOIN dim_products p ON i.product_id = p.product_id
    LEFT JOIN dwd_order_reviews r ON o.order_id = r.order_id
    WHERE o.is_delivered = 1
      AND o.purchase_date BETWEEN CAST('2017-01-01' AS DATE) AND CAST('2018-08-31' AS DATE)
),
exp AS (
    SELECT
        category_en,
        ROUND(AVG(delivery_days), 2) AS avg_delivery_days,
        ROUND(AVG(CASE WHEN delivery_days IS NOT NULL THEN is_late END), 4) AS late_rate,
        ROUND(AVG(review_score), 2) AS avg_review_score,
        ROUND(AVG(is_bad_review), 4) AS bad_review_rate
    FROM cat_order
    GROUP BY category_en
)
SELECT
    c.category_en,
    c.order_count,
    c.item_count,
    c.seller_count,
    c.gmv,
    c.product_revenue,
    c.freight_revenue,
    ROUND(c.freight_revenue / NULLIF(c.gmv, 0), 4) AS freight_ratio,
    c.avg_item_price,
    e.avg_delivery_days,
    e.late_rate,
    e.avg_review_score,
    e.bad_review_rate,
    CAST(RANK() OVER (ORDER BY c.gmv DESC) AS INT) AS gmv_rank
FROM cat c
JOIN exp e ON c.category_en = e.category_en;
