-- 目标表: dim_products
-- 规则:
--   1. 610 个商品品类缺失 -> 统一归为 'unknown'；
--   2. 2 个品类在翻译表缺失（pc_gamer、portateis_cozinha_e_preparadores_de_alimentos）-> 保留葡语原名；
--   3. 体积 = 长 × 高 × 宽（cm³），用于后续运费/体积重分析。
INSERT INTO dim_products
SELECT
    p.product_id,
    COALESCE(NULLIF(p.product_category_name, ''), 'unknown') AS category_pt,
    COALESCE(NULLIF(t.product_category_name_english, ''), NULLIF(p.product_category_name, ''), 'unknown') AS category_en,
    CAST(NULLIF(p.product_weight_g, '') AS INT) AS weight_g,
    CAST(NULLIF(p.product_length_cm, '') AS INT) AS length_cm,
    CAST(NULLIF(p.product_height_cm, '') AS INT) AS height_cm,
    CAST(NULLIF(p.product_width_cm, '') AS INT) AS width_cm,
    CAST(NULLIF(p.product_length_cm, '') AS INT)
        * CAST(NULLIF(p.product_height_cm, '') AS INT)
        * CAST(NULLIF(p.product_width_cm, '') AS INT) AS volume_cm3,
    CAST(NULLIF(p.product_photos_qty, '') AS INT) AS photos_qty
FROM ods_olist_products p
LEFT JOIN ods_product_category_name_translation t
    ON p.product_category_name = t.product_category_name;
