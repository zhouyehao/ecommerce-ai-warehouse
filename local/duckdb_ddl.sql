-- ============================================================
-- DuckDB 本地校验用 DW 表结构（仅本地开发/CI 使用，生产环境以 sql/doris/ddl 为准）
-- 表名、列名、类型与 Doris DDL 保持一致，便于同一份 DWD/DWS/ADS SQL 两端执行。
-- ============================================================

CREATE TABLE dim_customers (
    customer_id        VARCHAR,
    customer_unique_id VARCHAR,
    zip_code_prefix    VARCHAR,
    customer_city      VARCHAR,
    customer_state     VARCHAR
);

CREATE TABLE dim_products (
    product_id   VARCHAR,
    category_pt  VARCHAR,
    category_en  VARCHAR,
    weight_g     INTEGER,
    length_cm    INTEGER,
    height_cm    INTEGER,
    width_cm     INTEGER,
    volume_cm3   INTEGER,
    photos_qty   INTEGER
);

CREATE TABLE dim_sellers (
    seller_id       VARCHAR,
    zip_code_prefix VARCHAR,
    seller_city     VARCHAR,
    seller_state    VARCHAR
);

CREATE TABLE dwd_orders (
    order_id                 VARCHAR,
    customer_id              VARCHAR,
    customer_unique_id       VARCHAR,
    order_status             VARCHAR,
    purchase_ts              TIMESTAMP,
    approved_ts              TIMESTAMP,
    delivered_carrier_ts     TIMESTAMP,
    delivered_customer_ts    TIMESTAMP,
    estimated_delivery_date  DATE,
    purchase_date            DATE,
    purchase_month           DATE,
    customer_state           VARCHAR,
    customer_city            VARCHAR,
    is_delivered             TINYINT,
    delivery_days            INTEGER,
    is_late                  TINYINT
);

CREATE TABLE dwd_order_items (
    order_id          VARCHAR,
    order_item_id     INTEGER,
    product_id        VARCHAR,
    seller_id         VARCHAR,
    shipping_limit_ts TIMESTAMP,
    price             DECIMAL(12, 2),
    freight_value     DECIMAL(12, 2),
    item_total        DECIMAL(12, 2)
);

CREATE TABLE dwd_order_payments (
    order_id             VARCHAR,
    payment_sequential   INTEGER,
    payment_type         VARCHAR,
    payment_installments INTEGER,
    payment_value        DECIMAL(12, 2)
);

CREATE TABLE dwd_order_payment_summary (
    order_id             VARCHAR,
    payment_total        DECIMAL(14, 2),
    payment_count        INTEGER,
    max_installments     INTEGER,
    primary_payment_type VARCHAR
);

CREATE TABLE dwd_order_reviews (
    order_id           VARCHAR,
    review_id          VARCHAR,
    review_score       TINYINT,
    has_comment        TINYINT,
    review_creation_ts TIMESTAMP,
    review_answer_ts   TIMESTAMP,
    is_bad_review      TINYINT
);

CREATE TABLE dws_trade_daily (
    dt              DATE,
    order_count     BIGINT,
    item_count      BIGINT,
    gmv             DECIMAL(18, 2),
    product_revenue DECIMAL(18, 2),
    freight_revenue DECIMAL(18, 2),
    aov             DECIMAL(14, 2),
    payment_amount  DECIMAL(18, 2)
);

CREATE TABLE dws_experience_daily (
    dt                   DATE,
    order_count          BIGINT,
    avg_delivery_days    DECIMAL(10, 2),
    late_order_count     BIGINT,
    late_rate            DECIMAL(8, 4),
    reviewed_order_count BIGINT,
    avg_review_score     DECIMAL(4, 2),
    bad_review_count     BIGINT,
    bad_review_rate      DECIMAL(8, 4)
);

CREATE TABLE dws_trade_monthly_category (
    stat_month      DATE,
    category_en     VARCHAR,
    order_count     BIGINT,
    item_count      BIGINT,
    seller_count    BIGINT,
    gmv             DECIMAL(18, 2),
    product_revenue DECIMAL(18, 2),
    freight_revenue DECIMAL(18, 2),
    avg_item_price  DECIMAL(12, 2)
);

CREATE TABLE dws_trade_monthly_state (
    stat_month      DATE,
    customer_state  VARCHAR,
    order_count     BIGINT,
    gmv             DECIMAL(18, 2),
    product_revenue DECIMAL(18, 2),
    freight_revenue DECIMAL(18, 2),
    aov             DECIMAL(14, 2)
);

CREATE TABLE dws_ops_monthly_state (
    stat_month        DATE,
    customer_state    VARCHAR,
    order_count       BIGINT,
    avg_delivery_days DECIMAL(10, 2),
    avg_promised_days DECIMAL(10, 2),
    late_rate         DECIMAL(8, 4),
    avg_review_score  DECIMAL(4, 2),
    bad_review_rate   DECIMAL(8, 4)
);

CREATE TABLE dws_seller_monthly (
    stat_month      DATE,
    seller_id       VARCHAR,
    seller_state    VARCHAR,
    order_count     BIGINT,
    item_count      BIGINT,
    gmv             DECIMAL(18, 2),
    product_revenue DECIMAL(18, 2),
    freight_revenue DECIMAL(18, 2),
    avg_item_price  DECIMAL(12, 2)
);

CREATE TABLE dws_customer_order (
    customer_unique_id VARCHAR,
    first_order_date   DATE,
    last_order_date    DATE,
    order_count        BIGINT,
    total_gmv          DECIMAL(18, 2),
    avg_order_value    DECIMAL(14, 2)
);

CREATE TABLE ads_ops_overview (
    window_start      DATE,
    window_end        DATE,
    placed_orders     BIGINT,
    delivered_orders  BIGINT,
    canceled_orders   BIGINT,
    cancel_rate       DECIMAL(8, 4),
    gmv               DECIMAL(18, 2),
    product_revenue   DECIMAL(18, 2),
    freight_revenue   DECIMAL(18, 2),
    aov               DECIMAL(14, 2),
    payment_amount    DECIMAL(18, 2),
    item_count        BIGINT,
    active_customers  BIGINT,
    repeat_customers  BIGINT,
    repeat_rate       DECIMAL(8, 4),
    active_sellers    BIGINT,
    avg_delivery_days DECIMAL(10, 2),
    late_rate         DECIMAL(8, 4),
    avg_review_score  DECIMAL(4, 2),
    bad_review_rate   DECIMAL(8, 4)
);

CREATE TABLE ads_kpi_monthly (
    stat_month        DATE,
    stat_year         INTEGER,
    stat_quarter      INTEGER,
    placed_orders     BIGINT,
    delivered_orders  BIGINT,
    canceled_orders   BIGINT,
    cancel_rate       DECIMAL(8, 4),
    gmv               DECIMAL(18, 2),
    product_revenue   DECIMAL(18, 2),
    freight_revenue   DECIMAL(18, 2),
    aov               DECIMAL(14, 2),
    payment_amount    DECIMAL(18, 2),
    avg_delivery_days DECIMAL(10, 2),
    late_rate         DECIMAL(8, 4),
    avg_review_score  DECIMAL(4, 2),
    bad_review_rate   DECIMAL(8, 4)
);

CREATE TABLE ads_category_perf (
    category_en       VARCHAR,
    order_count       BIGINT,
    item_count        BIGINT,
    seller_count      BIGINT,
    gmv               DECIMAL(18, 2),
    product_revenue   DECIMAL(18, 2),
    freight_revenue   DECIMAL(18, 2),
    freight_ratio     DECIMAL(8, 4),
    avg_item_price    DECIMAL(12, 2),
    avg_delivery_days DECIMAL(10, 2),
    late_rate         DECIMAL(8, 4),
    avg_review_score  DECIMAL(4, 2),
    bad_review_rate   DECIMAL(8, 4),
    gmv_rank          INTEGER
);

CREATE TABLE ads_seller_abc (
    seller_id        VARCHAR,
    seller_state     VARCHAR,
    order_count      BIGINT,
    item_count       BIGINT,
    gmv              DECIMAL(18, 2),
    product_revenue  DECIMAL(18, 2),
    freight_revenue  DECIMAL(18, 2),
    first_sale_month DATE,
    last_sale_month  DATE,
    gmv_share        DECIMAL(10, 6),
    gmv_cum_share    DECIMAL(10, 6),
    abc_class        VARCHAR,
    gmv_rank         INTEGER
);

CREATE TABLE ads_delivery_sla_state (
    customer_state    VARCHAR,
    order_count       BIGINT,
    avg_delivery_days DECIMAL(10, 2),
    avg_promised_days DECIMAL(10, 2),
    late_rate         DECIMAL(8, 4),
    avg_review_score  DECIMAL(4, 2),
    bad_review_rate   DECIMAL(8, 4),
    gmv               DECIMAL(18, 2)
);

CREATE TABLE ads_customer_rfm (
    customer_unique_id VARCHAR,
    first_order_date   DATE,
    last_order_date    DATE,
    recency_days       INTEGER,
    order_count        BIGINT,
    total_gmv          DECIMAL(18, 2),
    avg_order_value    DECIMAL(14, 2),
    r_score            TINYINT,
    f_score            TINYINT,
    m_score            TINYINT,
    rfm_segment        VARCHAR
);

CREATE TABLE ads_customer_rfm_segment (
    rfm_segment      VARCHAR,
    customer_count   BIGINT,
    customer_share   DECIMAL(8, 4),
    gmv              DECIMAL(18, 2),
    gmv_share        DECIMAL(8, 4),
    avg_recency_days DECIMAL(10, 1),
    avg_order_count  DECIMAL(10, 2),
    avg_total_gmv    DECIMAL(14, 2)
);

CREATE TABLE dws_trade_monthly (
    stat_month      DATE,
    order_count     BIGINT,
    item_count      BIGINT,
    gmv             DECIMAL(18, 2),
    product_revenue DECIMAL(18, 2),
    freight_revenue DECIMAL(18, 2),
    aov             DECIMAL(14, 2),
    payment_amount  DECIMAL(18, 2)
);

CREATE TABLE dws_experience_monthly (
    stat_month           DATE,
    order_count          BIGINT,
    avg_delivery_days    DECIMAL(10, 2),
    late_order_count     BIGINT,
    late_rate            DECIMAL(8, 4),
    reviewed_order_count BIGINT,
    avg_review_score     DECIMAL(4, 2),
    bad_review_count     BIGINT,
    bad_review_rate      DECIMAL(8, 4)
);

CREATE TABLE ads_payment_mix (
    primary_payment_type VARCHAR,
    order_count          BIGINT,
    order_share          DECIMAL(8, 4),
    payment_amount       DECIMAL(18, 2),
    amount_share         DECIMAL(8, 4),
    avg_installments     DECIMAL(8, 2)
);
