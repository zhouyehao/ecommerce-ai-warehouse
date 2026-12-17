-- 目标表: dwd_order_reviews
-- grain: 一行一订单的最新评价
-- 规则: 源表 100,000 行、99,441 个订单，555 个订单有多条评价；
--       按 review_creation_date 降序、review_answer_timestamp 降序、review_id 降序取第一条。
--       is_bad_review = review_score <= 2 记 1（差评口径）。
INSERT INTO dwd_order_reviews
WITH ranked AS (
    SELECT
        order_id,
        review_id,
        CAST(review_score AS INT) AS review_score,
        CASE WHEN NULLIF(TRIM(review_comment_message), '') IS NOT NULL THEN 1 ELSE 0 END AS has_comment,
        CAST(NULLIF(review_creation_date, '') AS TIMESTAMP) AS review_creation_ts,
        CAST(NULLIF(review_answer_timestamp, '') AS TIMESTAMP) AS review_answer_ts,
        ROW_NUMBER() OVER (
            PARTITION BY order_id
            ORDER BY CAST(NULLIF(review_creation_date, '') AS TIMESTAMP) DESC,
                     CAST(NULLIF(review_answer_timestamp, '') AS TIMESTAMP) DESC,
                     review_id DESC
        ) AS rn
    FROM ods_olist_order_reviews
)
SELECT
    order_id,
    review_id,
    CAST(review_score AS TINYINT) AS review_score,
    CAST(has_comment AS TINYINT) AS has_comment,
    review_creation_ts,
    review_answer_ts,
    CASE WHEN review_score <= 2 THEN 1 ELSE 0 END AS is_bad_review
FROM ranked
WHERE rn = 1;
