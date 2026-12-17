-- ============================================================
-- Doris DWD 层 DDL（明细层 + 维度表）
-- grain 说明：
--   dwd_orders                  一行一订单（已关联客户维度属性与履约度量）
--   dwd_order_items             一行一订单商品行
--   dwd_order_payments          一行一支付流水
--   dwd_order_payment_summary   一行一订单的支付汇总（主支付方式取金额最大的一笔）
--   dwd_order_reviews           一行一订单的最新评价（源表 100,000 行 -> 去重后 99,441 行）
--   dim_customers / dim_products / dim_sellers  维度表
-- ============================================================

CREATE TABLE IF NOT EXISTS dim_customers (
    customer_id        VARCHAR(64),
    customer_unique_id VARCHAR(64),
    zip_code_prefix    VARCHAR(16),
    customer_city      VARCHAR(64),
    customer_state     VARCHAR(16)
) DUPLICATE KEY(customer_id)
DISTRIBUTED BY HASH(customer_id) BUCKETS 4
PROPERTIES ("replication_num" = "1");

CREATE TABLE IF NOT EXISTS dim_products (
    product_id   VARCHAR(64),
    category_pt  VARCHAR(64),
    category_en  VARCHAR(96),
    weight_g     INT,
    length_cm    INT,
    height_cm    INT,
    width_cm     INT,
    volume_cm3   INT,
    photos_qty   INT
) DUPLICATE KEY(product_id)
DISTRIBUTED BY HASH(product_id) BUCKETS 2
PROPERTIES ("replication_num" = "1");

CREATE TABLE IF NOT EXISTS dim_sellers (
    seller_id       VARCHAR(64),
    zip_code_prefix VARCHAR(16),
    seller_city     VARCHAR(64),
    seller_state    VARCHAR(16)
) DUPLICATE KEY(seller_id)
DISTRIBUTED BY HASH(seller_id) BUCKETS 2
PROPERTIES ("replication_num" = "1");

CREATE TABLE IF NOT EXISTS dwd_orders (
    order_id                 VARCHAR(64),
    customer_id              VARCHAR(64),
    customer_unique_id       VARCHAR(64),
    order_status             VARCHAR(32),
    purchase_ts              DATETIME,
    approved_ts              DATETIME,
    delivered_carrier_ts     DATETIME,
    delivered_customer_ts    DATETIME,
    estimated_delivery_date  DATE,
    purchase_date            DATE,
    purchase_month           DATE,
    customer_state           VARCHAR(16),
    customer_city            VARCHAR(64),
    is_delivered             TINYINT,
    delivery_days            INT,
    is_late                  TINYINT
) DUPLICATE KEY(order_id)
DISTRIBUTED BY HASH(order_id) BUCKETS 4
PROPERTIES ("replication_num" = "1");

CREATE TABLE IF NOT EXISTS dwd_order_items (
    order_id          VARCHAR(64),
    order_item_id     INT,
    product_id        VARCHAR(64),
    seller_id         VARCHAR(64),
    shipping_limit_ts DATETIME,
    price             DECIMAL(12, 2),
    freight_value     DECIMAL(12, 2),
    item_total        DECIMAL(12, 2)
) DUPLICATE KEY(order_id, order_item_id)
DISTRIBUTED BY HASH(order_id) BUCKETS 4
PROPERTIES ("replication_num" = "1");

CREATE TABLE IF NOT EXISTS dwd_order_payments (
    order_id             VARCHAR(64),
    payment_sequential   INT,
    payment_type         VARCHAR(32),
    payment_installments INT,
    payment_value        DECIMAL(12, 2)
) DUPLICATE KEY(order_id, payment_sequential)
DISTRIBUTED BY HASH(order_id) BUCKETS 4
PROPERTIES ("replication_num" = "1");

CREATE TABLE IF NOT EXISTS dwd_order_payment_summary (
    order_id              VARCHAR(64),
    payment_total         DECIMAL(14, 2),
    payment_count         INT,
    max_installments      INT,
    primary_payment_type  VARCHAR(32)
) DUPLICATE KEY(order_id)
DISTRIBUTED BY HASH(order_id) BUCKETS 2
PROPERTIES ("replication_num" = "1");

CREATE TABLE IF NOT EXISTS dwd_order_reviews (
    order_id            VARCHAR(64),
    review_id           VARCHAR(64),
    review_score        TINYINT,
    has_comment         TINYINT,
    review_creation_ts  DATETIME,
    review_answer_ts    DATETIME,
    is_bad_review       TINYINT
) DUPLICATE KEY(order_id)
DISTRIBUTED BY HASH(order_id) BUCKETS 4
PROPERTIES ("replication_num" = "1");
