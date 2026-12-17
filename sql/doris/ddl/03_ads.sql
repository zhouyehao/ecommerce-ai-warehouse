-- ============================================================
-- Doris ADS 层 DDL（应用数据层 / 数据集市）
-- 供 Superset 看板与 WrenAI 语义层直接查询，一表对应一个分析主题。
-- 统计窗口：购买日期 2017-01-01 ~ 2018-08-31（剔除 2016 年冷启动与 2018-09 后不完整数据）。
-- ============================================================

-- 1. 经营总览（单行 KPI 快照）
CREATE TABLE IF NOT EXISTS ads_ops_overview (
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
) DUPLICATE KEY(window_start)
DISTRIBUTED BY HASH(window_start) BUCKETS 1
PROPERTIES ("replication_num" = "1");

-- 2. 月度经营 KPI
CREATE TABLE IF NOT EXISTS ads_kpi_monthly (
    stat_month        DATE,
    stat_year         INT,
    stat_quarter      INT,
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
) DUPLICATE KEY(stat_month)
DISTRIBUTED BY HASH(stat_month) BUCKETS 1
PROPERTIES ("replication_num" = "1");

-- 3. 品类经营表现
CREATE TABLE IF NOT EXISTS ads_category_perf (
    category_en       VARCHAR(96),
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
    gmv_rank          INT
) DUPLICATE KEY(category_en)
DISTRIBUTED BY HASH(category_en) BUCKETS 2
PROPERTIES ("replication_num" = "1");

-- 4. 卖家 ABC 分层（按 GMV 帕累托累计占比分 A/B/C）
CREATE TABLE IF NOT EXISTS ads_seller_abc (
    seller_id       VARCHAR(64),
    seller_state    VARCHAR(16),
    order_count     BIGINT,
    item_count      BIGINT,
    gmv             DECIMAL(18, 2),
    product_revenue DECIMAL(18, 2),
    freight_revenue DECIMAL(18, 2),
    first_sale_month DATE,
    last_sale_month  DATE,
    gmv_share        DECIMAL(10, 6),
    gmv_cum_share    DECIMAL(10, 6),
    abc_class        VARCHAR(2),
    gmv_rank         INT
) DUPLICATE KEY(seller_id)
DISTRIBUTED BY HASH(seller_id) BUCKETS 4
PROPERTIES ("replication_num" = "1");

-- 5. 各州履约 SLA
CREATE TABLE IF NOT EXISTS ads_delivery_sla_state (
    customer_state    VARCHAR(16),
    order_count       BIGINT,
    avg_delivery_days DECIMAL(10, 2),
    avg_promised_days DECIMAL(10, 2),
    late_rate         DECIMAL(8, 4),
    avg_review_score  DECIMAL(4, 2),
    bad_review_rate   DECIMAL(8, 4),
    gmv               DECIMAL(18, 2)
) DUPLICATE KEY(customer_state)
DISTRIBUTED BY HASH(customer_state) BUCKETS 2
PROPERTIES ("replication_num" = "1");

-- 6. 客户 RFM 明细（快照日 2018-09-01）
CREATE TABLE IF NOT EXISTS ads_customer_rfm (
    customer_unique_id VARCHAR(64),
    first_order_date   DATE,
    last_order_date    DATE,
    recency_days       INT,
    order_count        BIGINT,
    total_gmv          DECIMAL(18, 2),
    avg_order_value    DECIMAL(14, 2),
    r_score            TINYINT,
    f_score            TINYINT,
    m_score            TINYINT,
    rfm_segment        VARCHAR(16)
) DUPLICATE KEY(customer_unique_id)
DISTRIBUTED BY HASH(customer_unique_id) BUCKETS 4
PROPERTIES ("replication_num" = "1");

-- 7. 客户 RFM 分层汇总
CREATE TABLE IF NOT EXISTS ads_customer_rfm_segment (
    rfm_segment      VARCHAR(16),
    customer_count   BIGINT,
    customer_share   DECIMAL(8, 4),
    gmv              DECIMAL(18, 2),
    gmv_share        DECIMAL(8, 4),
    avg_recency_days DECIMAL(10, 1),
    avg_order_count  DECIMAL(10, 2),
    avg_total_gmv    DECIMAL(14, 2)
) DUPLICATE KEY(rfm_segment)
DISTRIBUTED BY HASH(rfm_segment) BUCKETS 1
PROPERTIES ("replication_num" = "1");

-- 8. 支付方式结构（按订单主支付方式）
CREATE TABLE IF NOT EXISTS ads_payment_mix (
    primary_payment_type VARCHAR(32),
    order_count          BIGINT,
    order_share          DECIMAL(8, 4),
    payment_amount       DECIMAL(18, 2),
    amount_share         DECIMAL(8, 4),
    avg_installments     DECIMAL(8, 2)
) DUPLICATE KEY(primary_payment_type)
DISTRIBUTED BY HASH(primary_payment_type) BUCKETS 1
PROPERTIES ("replication_num" = "1");
