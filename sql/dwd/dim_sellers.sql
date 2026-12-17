-- 目标表: dim_sellers
-- 规则: 原样清洗，zip_code_prefix 为巴西邮编前 5 位，仅作地理粒度标识。
INSERT INTO dim_sellers
SELECT
    seller_id,
    seller_zip_code_prefix AS zip_code_prefix,
    seller_city,
    seller_state
FROM ods_olist_sellers;
