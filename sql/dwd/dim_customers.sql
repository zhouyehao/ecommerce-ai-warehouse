-- 目标表: dim_customers
-- 规则: Olist 中 customer_id 是"一次下单的客户编号"，customer_unique_id 才是真实自然人（one_id）。
INSERT INTO dim_customers
SELECT
    customer_id,
    customer_unique_id,
    customer_zip_code_prefix AS zip_code_prefix,
    customer_city,
    customer_state
FROM ods_olist_customers;
