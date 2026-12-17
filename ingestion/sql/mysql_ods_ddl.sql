-- ============================================================
-- ODS 贴源层（MySQL 8.0，库 olist_ods）
-- 设计原则：所有字段使用 VARCHAR 原样落地，不做类型转换与清洗，
--           保留源数据瑕疵（空字符串、缺失值），由 DWD 层统一治理。
-- 库名由环境变量 MYSQL_DATABASE 决定（默认 olist_ods），由装载脚本创建并切换。
-- ============================================================

CREATE TABLE IF NOT EXISTS olist_orders (
    order_id                      VARCHAR(64),
    customer_id                   VARCHAR(64),
    order_status                  VARCHAR(32),
    order_purchase_timestamp      VARCHAR(32),
    order_approved_at             VARCHAR(32),
    order_delivered_carrier_date  VARCHAR(32),
    order_delivered_customer_date VARCHAR(32),
    order_estimated_delivery_date VARCHAR(32)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS olist_order_items (
    order_id            VARCHAR(64),
    order_item_id       VARCHAR(16),
    product_id          VARCHAR(64),
    seller_id           VARCHAR(64),
    shipping_limit_date VARCHAR(32),
    price               VARCHAR(32),
    freight_value       VARCHAR(32)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS olist_order_payments (
    order_id             VARCHAR(64),
    payment_sequential   VARCHAR(16),
    payment_type         VARCHAR(32),
    payment_installments VARCHAR(16),
    payment_value        VARCHAR(32)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS olist_order_reviews (
    review_id               VARCHAR(64),
    order_id                VARCHAR(64),
    review_score            VARCHAR(16),
    review_comment_title    VARCHAR(255),
    review_comment_message  TEXT,
    review_creation_date    VARCHAR(32),
    review_answer_timestamp VARCHAR(32)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS olist_customers (
    customer_id              VARCHAR(64),
    customer_unique_id       VARCHAR(64),
    customer_zip_code_prefix VARCHAR(16),
    customer_city            VARCHAR(64),
    customer_state           VARCHAR(16)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS olist_products (
    product_id                 VARCHAR(64),
    product_category_name      VARCHAR(64),
    product_name_lenght        VARCHAR(16),
    product_description_lenght VARCHAR(16),
    product_photos_qty         VARCHAR(16),
    product_weight_g           VARCHAR(16),
    product_length_cm          VARCHAR(16),
    product_height_cm          VARCHAR(16),
    product_width_cm           VARCHAR(16)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS olist_sellers (
    seller_id              VARCHAR(64),
    seller_zip_code_prefix VARCHAR(16),
    seller_city            VARCHAR(64),
    seller_state           VARCHAR(16)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS product_category_name_translation (
    product_category_name         VARCHAR(64),
    product_category_name_english VARCHAR(64)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 日期维表：由 ingestion/load_mysql.py 生成（2016-01-01 ~ 2018-12-31）
CREATE TABLE IF NOT EXISTS dim_date (
    dt          DATE         NOT NULL,
    cal_year    INT          NOT NULL,
    cal_quarter INT          NOT NULL,
    cal_month   INT          NOT NULL,
    cal_day     INT          NOT NULL,
    ym          VARCHAR(7)   NOT NULL,
    PRIMARY KEY (dt)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 装载审计表：记录每次批量装载的行数与时间
CREATE TABLE IF NOT EXISTS etl_load_audit (
    table_name   VARCHAR(64)  NOT NULL,
    row_count    INT          NOT NULL,
    loaded_at    DATETIME     NOT NULL,
    PRIMARY KEY (table_name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
