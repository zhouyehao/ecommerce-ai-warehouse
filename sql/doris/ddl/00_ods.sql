-- ============================================================
-- Doris ODS 层 DDL（库 olist_dw）
-- 由 SeaTunnel 从 MySQL olist_ods 同步而来，字段类型与 MySQL 保持一一对应：
-- 原始字段全部 VARCHAR（原样贴源），日期维表 ods_dim_date 为结构化维表。
-- 所有表 DUPLICATE KEY + 单副本（开发/单机环境），Airflow 每次全量重刷 ODS 前先 TRUNCATE。
-- ============================================================

CREATE TABLE IF NOT EXISTS ods_olist_orders (
    order_id                      VARCHAR(64),
    customer_id                   VARCHAR(64),
    order_status                  VARCHAR(32),
    order_purchase_timestamp      VARCHAR(32),
    order_approved_at             VARCHAR(32),
    order_delivered_carrier_date  VARCHAR(32),
    order_delivered_customer_date VARCHAR(32),
    order_estimated_delivery_date VARCHAR(32)
) DUPLICATE KEY(order_id)
DISTRIBUTED BY HASH(order_id) BUCKETS 4
PROPERTIES ("replication_num" = "1");

CREATE TABLE IF NOT EXISTS ods_olist_order_items (
    order_id            VARCHAR(64),
    order_item_id       VARCHAR(16),
    product_id          VARCHAR(64),
    seller_id           VARCHAR(64),
    shipping_limit_date VARCHAR(32),
    price               VARCHAR(32),
    freight_value       VARCHAR(32)
) DUPLICATE KEY(order_id, order_item_id)
DISTRIBUTED BY HASH(order_id) BUCKETS 4
PROPERTIES ("replication_num" = "1");

CREATE TABLE IF NOT EXISTS ods_olist_order_payments (
    order_id             VARCHAR(64),
    payment_sequential   VARCHAR(16),
    payment_type         VARCHAR(32),
    payment_installments VARCHAR(16),
    payment_value        VARCHAR(32)
) DUPLICATE KEY(order_id, payment_sequential)
DISTRIBUTED BY HASH(order_id) BUCKETS 4
PROPERTIES ("replication_num" = "1");

CREATE TABLE IF NOT EXISTS ods_olist_order_reviews (
    review_id               VARCHAR(64),
    order_id                VARCHAR(64),
    review_score            VARCHAR(16),
    review_comment_title    VARCHAR(255),
    review_comment_message  STRING,
    review_creation_date    VARCHAR(32),
    review_answer_timestamp VARCHAR(32)
) DUPLICATE KEY(order_id)
DISTRIBUTED BY HASH(order_id) BUCKETS 4
PROPERTIES ("replication_num" = "1");

CREATE TABLE IF NOT EXISTS ods_olist_customers (
    customer_id              VARCHAR(64),
    customer_unique_id       VARCHAR(64),
    customer_zip_code_prefix VARCHAR(16),
    customer_city            VARCHAR(64),
    customer_state           VARCHAR(16)
) DUPLICATE KEY(customer_id)
DISTRIBUTED BY HASH(customer_id) BUCKETS 4
PROPERTIES ("replication_num" = "1");

CREATE TABLE IF NOT EXISTS ods_olist_products (
    product_id                 VARCHAR(64),
    product_category_name      VARCHAR(64),
    product_name_lenght        VARCHAR(16),
    product_description_lenght VARCHAR(16),
    product_photos_qty         VARCHAR(16),
    product_weight_g           VARCHAR(16),
    product_length_cm          VARCHAR(16),
    product_height_cm          VARCHAR(16),
    product_width_cm           VARCHAR(16)
) DUPLICATE KEY(product_id)
DISTRIBUTED BY HASH(product_id) BUCKETS 2
PROPERTIES ("replication_num" = "1");

CREATE TABLE IF NOT EXISTS ods_olist_sellers (
    seller_id              VARCHAR(64),
    seller_zip_code_prefix VARCHAR(16),
    seller_city            VARCHAR(64),
    seller_state           VARCHAR(16)
) DUPLICATE KEY(seller_id)
DISTRIBUTED BY HASH(seller_id) BUCKETS 2
PROPERTIES ("replication_num" = "1");

CREATE TABLE IF NOT EXISTS ods_product_category_name_translation (
    product_category_name         VARCHAR(64),
    product_category_name_english VARCHAR(64)
) DUPLICATE KEY(product_category_name)
DISTRIBUTED BY HASH(product_category_name) BUCKETS 1
PROPERTIES ("replication_num" = "1");

CREATE TABLE IF NOT EXISTS ods_dim_date (
    dt          DATE         NOT NULL,
    cal_year    INT          NOT NULL,
    cal_quarter INT          NOT NULL,
    cal_month   INT          NOT NULL,
    cal_day     INT          NOT NULL,
    ym          VARCHAR(7)   NOT NULL
) DUPLICATE KEY(dt)
DISTRIBUTED BY HASH(dt) BUCKETS 1
PROPERTIES ("replication_num" = "1");
