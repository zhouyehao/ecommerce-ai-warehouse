-- ============================================================
-- Doris DWS 层 DDL（主题汇总层）
-- 设计原则：按主题 + 常用分析粒度做轻度汇总，指标口径与 docs/metric_dictionary.md 一致。
-- ============================================================

-- 交易主题：按购买日汇总（已支付成交口径，仅 delivered 订单）
CREATE TABLE IF NOT EXISTS dws_trade_daily (
    dt              DATE,
    order_count     BIGINT,
    item_count      BIGINT,
    gmv             DECIMAL(18, 2),
    product_revenue DECIMAL(18, 2),
    freight_revenue DECIMAL(18, 2),
    aov             DECIMAL(14, 2),
    payment_amount  DECIMAL(18, 2)
) DUPLICATE KEY(dt)
DISTRIBUTED BY HASH(dt) BUCKETS 1
PROPERTIES ("replication_num" = "1");

-- 体验主题：按购买日汇总履约与评价
CREATE TABLE IF NOT EXISTS dws_experience_daily (
    dt                   DATE,
    order_count          BIGINT,
    avg_delivery_days    DECIMAL(10, 2),
    late_order_count     BIGINT,
    late_rate            DECIMAL(8, 4),
    reviewed_order_count BIGINT,
    avg_review_score     DECIMAL(4, 2),
    bad_review_count     BIGINT,
    bad_review_rate      DECIMAL(8, 4)
) DUPLICATE KEY(dt)
DISTRIBUTED BY HASH(dt) BUCKETS 1
PROPERTIES ("replication_num" = "1");

-- 交易主题：月 × 品类
CREATE TABLE IF NOT EXISTS dws_trade_monthly_category (
    stat_month      DATE,
    category_en     VARCHAR(96),
    order_count     BIGINT,
    item_count      BIGINT,
    seller_count    BIGINT,
    gmv             DECIMAL(18, 2),
    product_revenue DECIMAL(18, 2),
    freight_revenue DECIMAL(18, 2),
    avg_item_price  DECIMAL(12, 2)
) DUPLICATE KEY(stat_month, category_en)
DISTRIBUTED BY HASH(stat_month) BUCKETS 2
PROPERTIES ("replication_num" = "1");

-- 交易主题：月 × 客户州
CREATE TABLE IF NOT EXISTS dws_trade_monthly_state (
    stat_month      DATE,
    customer_state  VARCHAR(16),
    order_count     BIGINT,
    gmv             DECIMAL(18, 2),
    product_revenue DECIMAL(18, 2),
    freight_revenue DECIMAL(18, 2),
    aov             DECIMAL(14, 2)
) DUPLICATE KEY(stat_month, customer_state)
DISTRIBUTED BY HASH(stat_month) BUCKETS 2
PROPERTIES ("replication_num" = "1");

-- 运营主题：月 × 客户州（履约时效 + 评价）
CREATE TABLE IF NOT EXISTS dws_ops_monthly_state (
    stat_month       DATE,
    customer_state   VARCHAR(16),
    order_count      BIGINT,
    avg_delivery_days DECIMAL(10, 2),
    avg_promised_days DECIMAL(10, 2),
    late_rate        DECIMAL(8, 4),
    avg_review_score DECIMAL(4, 2),
    bad_review_rate  DECIMAL(8, 4)
) DUPLICATE KEY(stat_month, customer_state)
DISTRIBUTED BY HASH(stat_month) BUCKETS 2
PROPERTIES ("replication_num" = "1");

-- 交易主题：月 × 卖家
CREATE TABLE IF NOT EXISTS dws_seller_monthly (
    stat_month      DATE,
    seller_id       VARCHAR(64),
    seller_state    VARCHAR(16),
    order_count     BIGINT,
    item_count      BIGINT,
    gmv             DECIMAL(18, 2),
    product_revenue DECIMAL(18, 2),
    freight_revenue DECIMAL(18, 2),
    avg_item_price  DECIMAL(12, 2)
) DUPLICATE KEY(stat_month, seller_id)
DISTRIBUTED BY HASH(seller_id) BUCKETS 4
PROPERTIES ("replication_num" = "1");

-- 客户主题：one_id（customer_unique_id）粒度消费汇总（统计窗口内 delivered 订单）
CREATE TABLE IF NOT EXISTS dws_customer_order (
    customer_unique_id VARCHAR(64),
    first_order_date   DATE,
    last_order_date    DATE,
    order_count        BIGINT,
    total_gmv          DECIMAL(18, 2),
    avg_order_value    DECIMAL(14, 2)
) DUPLICATE KEY(customer_unique_id)
DISTRIBUTED BY HASH(customer_unique_id) BUCKETS 2
PROPERTIES ("replication_num" = "1");

-- 交易主题：按购买月汇总（供 ads_kpi_monthly 直接关联）
CREATE TABLE IF NOT EXISTS dws_trade_monthly (
    stat_month      DATE,
    order_count     BIGINT,
    item_count      BIGINT,
    gmv             DECIMAL(18, 2),
    product_revenue DECIMAL(18, 2),
    freight_revenue DECIMAL(18, 2),
    aov             DECIMAL(14, 2),
    payment_amount  DECIMAL(18, 2)
) DUPLICATE KEY(stat_month)
DISTRIBUTED BY HASH(stat_month) BUCKETS 1
PROPERTIES ("replication_num" = "1");

-- 体验主题：按购买月汇总履约与评价
CREATE TABLE IF NOT EXISTS dws_experience_monthly (
    stat_month           DATE,
    order_count          BIGINT,
    avg_delivery_days    DECIMAL(10, 2),
    late_order_count     BIGINT,
    late_rate            DECIMAL(8, 4),
    reviewed_order_count BIGINT,
    avg_review_score     DECIMAL(4, 2),
    bad_review_count     BIGINT,
    bad_review_rate      DECIMAL(8, 4)
) DUPLICATE KEY(stat_month)
DISTRIBUTED BY HASH(stat_month) BUCKETS 1
PROPERTIES ("replication_num" = "1");
