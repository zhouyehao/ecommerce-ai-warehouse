-- 数据质量检查：每条 SQL 返回 (check_name, violations)，violations 必须为 0。
-- 本地由 local/run_local.py 执行；Doris 由 pipeline/run_sql.py --dq 执行。

-- 1. 主键唯一性
SELECT 'dwd_orders.order_id_unique' AS check_name, COUNT(*) - COUNT(DISTINCT order_id) AS violations FROM dwd_orders
UNION ALL
SELECT 'dim_customers.customer_id_unique', COUNT(*) - COUNT(DISTINCT customer_id) FROM dim_customers
UNION ALL
SELECT 'dim_products.product_id_unique', COUNT(*) - COUNT(DISTINCT product_id) FROM dim_products
UNION ALL
SELECT 'dim_sellers.seller_id_unique', COUNT(*) - COUNT(DISTINCT seller_id) FROM dim_sellers
UNION ALL
SELECT 'dwd_order_items.pk_unique', COUNT(*) - COUNT(DISTINCT CONCAT(order_id, '#', CAST(order_item_id AS VARCHAR))) FROM dwd_order_items
UNION ALL
SELECT 'dwd_order_reviews.order_id_unique', COUNT(*) - COUNT(DISTINCT order_id) FROM dwd_order_reviews
UNION ALL
SELECT 'dwd_order_payment_summary.order_id_unique', COUNT(*) - COUNT(DISTINCT order_id) FROM dwd_order_payment_summary
UNION ALL
SELECT 'ads_kpi_monthly.stat_month_unique', COUNT(*) - COUNT(DISTINCT stat_month) FROM ads_kpi_monthly
UNION ALL
SELECT 'ads_customer_rfm.customer_unique_id_unique', COUNT(*) - COUNT(DISTINCT customer_unique_id) FROM ads_customer_rfm
UNION ALL
SELECT 'ads_seller_abc.seller_id_unique', COUNT(*) - COUNT(DISTINCT seller_id) FROM ads_seller_abc
UNION ALL
SELECT 'ads_category_perf.category_en_unique', COUNT(*) - COUNT(DISTINCT category_en) FROM ads_category_perf
UNION ALL
SELECT 'ads_delivery_sla_state.customer_state_unique', COUNT(*) - COUNT(DISTINCT customer_state) FROM ads_delivery_sla_state
UNION ALL
SELECT 'ads_customer_rfm_segment.rfm_segment_unique', COUNT(*) - COUNT(DISTINCT rfm_segment) FROM ads_customer_rfm_segment
UNION ALL
SELECT 'ads_payment_mix.payment_type_unique', COUNT(*) - COUNT(DISTINCT primary_payment_type) FROM ads_payment_mix
UNION ALL

-- 2. 行数守恒（ODS -> DWD）
SELECT 'rowcount.dwd_orders_eq_ods', ABS((SELECT COUNT(*) FROM dwd_orders) - (SELECT COUNT(*) FROM ods_olist_orders))
UNION ALL
SELECT 'rowcount.dwd_order_items_eq_ods', ABS((SELECT COUNT(*) FROM dwd_order_items) - (SELECT COUNT(*) FROM ods_olist_order_items))
UNION ALL
SELECT 'rowcount.dwd_order_payments_eq_ods', ABS((SELECT COUNT(*) FROM dwd_order_payments) - (SELECT COUNT(*) FROM ods_olist_order_payments))
UNION ALL
SELECT 'rowcount.dwd_order_reviews_eq_distinct_order', ABS((SELECT COUNT(*) FROM dwd_order_reviews) - (SELECT COUNT(DISTINCT order_id) FROM ods_olist_order_reviews))
UNION ALL
SELECT 'rowcount.dim_products_eq_ods', ABS((SELECT COUNT(*) FROM dim_products) - (SELECT COUNT(*) FROM ods_olist_products))
UNION ALL
SELECT 'rowcount.dim_sellers_eq_ods', ABS((SELECT COUNT(*) FROM dim_sellers) - (SELECT COUNT(*) FROM ods_olist_sellers))
UNION ALL

-- 3. 非空与取值合法性
SELECT 'dwd_orders.purchase_ts_not_null', COUNT(*) FROM dwd_orders WHERE purchase_ts IS NULL OR purchase_date IS NULL OR purchase_month IS NULL
UNION ALL
SELECT 'dwd_orders.is_delivered_flag_valid', COUNT(*) FROM dwd_orders WHERE is_delivered NOT IN (0, 1)
UNION ALL
SELECT 'dwd_orders.delivery_days_non_negative', COUNT(*) FROM dwd_orders WHERE delivery_days < 0
UNION ALL
SELECT 'dwd_orders.is_late_flag_valid', COUNT(*) FROM dwd_orders WHERE is_late IS NOT NULL AND is_late NOT IN (0, 1)
UNION ALL
SELECT 'dwd_orders.late_requires_delivery_days', COUNT(*) FROM dwd_orders WHERE is_late IS NOT NULL AND delivery_days IS NULL
UNION ALL
SELECT 'dwd_order_items.price_positive', COUNT(*) FROM dwd_order_items WHERE price <= 0 OR freight_value < 0 OR item_total <> price + freight_value
UNION ALL
SELECT 'dwd_order_reviews.score_range', COUNT(*) FROM dwd_order_reviews WHERE review_score NOT BETWEEN 1 AND 5
UNION ALL
SELECT 'dwd_order_reviews.bad_flag_consistent', COUNT(*) FROM dwd_order_reviews WHERE is_bad_review <> CASE WHEN review_score <= 2 THEN 1 ELSE 0 END
UNION ALL
SELECT 'dim_products.category_en_not_null', COUNT(*) FROM dim_products WHERE category_en IS NULL OR category_en = ''
UNION ALL

-- 4. 参照完整性（事实表外键都能在维度表找到）
SELECT 'ref_integrity.dwd_orders_customer', COUNT(*) FROM dwd_orders o LEFT JOIN dim_customers c ON o.customer_id = c.customer_id WHERE c.customer_id IS NULL
UNION ALL
SELECT 'ref_integrity.dwd_items_order', COUNT(*) FROM dwd_order_items i LEFT JOIN dwd_orders o ON i.order_id = o.order_id WHERE o.order_id IS NULL
UNION ALL
SELECT 'ref_integrity.dwd_items_product', COUNT(*) FROM dwd_order_items i LEFT JOIN dim_products p ON i.product_id = p.product_id WHERE p.product_id IS NULL
UNION ALL
SELECT 'ref_integrity.dwd_items_seller', COUNT(*) FROM dwd_order_items i LEFT JOIN dim_sellers s ON i.seller_id = s.seller_id WHERE s.seller_id IS NULL
UNION ALL
SELECT 'ref_integrity.dwd_reviews_order', COUNT(*) FROM dwd_order_reviews r LEFT JOIN dwd_orders o ON r.order_id = o.order_id WHERE o.order_id IS NULL
UNION ALL
SELECT 'ref_integrity.dwd_payment_summary_order', COUNT(*) FROM dwd_order_payment_summary p LEFT JOIN dwd_orders o ON p.order_id = o.order_id WHERE o.order_id IS NULL
UNION ALL
SELECT 'ref_integrity.ads_category_matches_dws', ABS((SELECT COUNT(*) FROM ads_category_perf) - (SELECT COUNT(DISTINCT category_en) FROM dws_trade_monthly_category))
UNION ALL
SELECT 'ref_integrity.ads_seller_eq_dws_window', ABS((SELECT COUNT(*) FROM ads_seller_abc) - (SELECT COUNT(DISTINCT seller_id) FROM dws_seller_monthly WHERE stat_month BETWEEN CAST('2017-01-01' AS DATE) AND CAST('2018-08-31' AS DATE)))
UNION ALL
SELECT 'ref_integrity.dws_trade_monthly_eq_daily', ABS((SELECT ROUND(SUM(gmv), 2) FROM dws_trade_monthly) - (SELECT ROUND(SUM(gmv), 2) FROM dws_trade_daily))
UNION ALL
SELECT 'ref_integrity.dws_experience_monthly_eq_daily', ABS((SELECT SUM(order_count) FROM dws_experience_monthly) - (SELECT SUM(order_count) FROM dws_experience_daily))
UNION ALL

-- 5. 指标一致性 / 对账
SELECT 'metric.overview_gmv_eq_product_plus_freight', COUNT(*) FROM ads_ops_overview WHERE ABS(gmv - (product_revenue + freight_revenue)) > 0.01
UNION ALL
SELECT 'metric.kpi_monthly_gmv_sum_eq_overview', ABS((SELECT ROUND(SUM(gmv), 2) FROM ads_kpi_monthly) - (SELECT ROUND(gmv, 2) FROM ads_ops_overview))
UNION ALL
SELECT 'metric.kpi_monthly_delivered_sum_eq_overview', ABS((SELECT SUM(delivered_orders) FROM ads_kpi_monthly) - (SELECT delivered_orders FROM ads_ops_overview))
UNION ALL
SELECT 'metric.dws_trade_daily_gmv_eq_ads_window', ABS((SELECT ROUND(SUM(gmv), 2) FROM dws_trade_daily WHERE dt BETWEEN CAST('2017-01-01' AS DATE) AND CAST('2018-08-31' AS DATE)) - (SELECT ROUND(gmv, 2) FROM ads_ops_overview))
UNION ALL
SELECT 'metric.ads_category_gmv_eq_dws_window', ABS((SELECT ROUND(SUM(gmv), 2) FROM ads_category_perf) - (SELECT ROUND(SUM(gmv), 2) FROM dws_trade_monthly_category WHERE stat_month BETWEEN CAST('2017-01-01' AS DATE) AND CAST('2018-08-31' AS DATE)))
UNION ALL
SELECT 'metric.ads_seller_gmv_eq_dws_window', ABS((SELECT ROUND(SUM(gmv), 2) FROM ads_seller_abc) - (SELECT ROUND(SUM(gmv), 2) FROM dws_seller_monthly WHERE stat_month BETWEEN CAST('2017-01-01' AS DATE) AND CAST('2018-08-31' AS DATE)))
UNION ALL
SELECT 'metric.ads_state_gmv_sum_eq_overview', ABS((SELECT ROUND(SUM(gmv), 2) FROM ads_delivery_sla_state) - (SELECT ROUND(gmv, 2) FROM ads_ops_overview))
UNION ALL
SELECT 'metric.ads_state_order_sum_eq_overview', ABS((SELECT SUM(order_count) FROM ads_delivery_sla_state) - (SELECT delivered_orders FROM ads_ops_overview))
UNION ALL
SELECT 'metric.seller_abc_last_cum_share_is_1', COUNT(*) FROM ads_seller_abc WHERE gmv_rank = (SELECT MAX(gmv_rank) FROM ads_seller_abc) AND ABS(gmv_cum_share - 1) > 0.0001
UNION ALL
SELECT 'metric.seller_abc_no_negative_share', COUNT(*) FROM ads_seller_abc WHERE gmv_share <= 0 OR gmv_share > 1
UNION ALL
SELECT 'metric.rfm_count_eq_dws_customers', ABS((SELECT COUNT(*) FROM ads_customer_rfm) - (SELECT COUNT(*) FROM dws_customer_order))
UNION ALL
SELECT 'metric.rfm_segment_count_eq_detail', ABS((SELECT SUM(customer_count) FROM ads_customer_rfm_segment) - (SELECT COUNT(*) FROM ads_customer_rfm))
UNION ALL
SELECT 'metric.rfm_segment_share_sum_is_1', COUNT(*) FROM (SELECT ABS(SUM(customer_share) - 1) AS d FROM ads_customer_rfm_segment) x WHERE d > 0.001
UNION ALL
SELECT 'metric.rfm_scores_range', COUNT(*) FROM ads_customer_rfm WHERE r_score NOT BETWEEN 1 AND 5 OR f_score NOT BETWEEN 1 AND 5 OR m_score NOT BETWEEN 1 AND 5
UNION ALL
SELECT 'metric.rfm_recency_non_negative', COUNT(*) FROM ads_customer_rfm WHERE recency_days < 0
UNION ALL
SELECT 'metric.rate_in_range', COUNT(*) FROM ads_category_perf WHERE late_rate NOT BETWEEN 0 AND 1 OR bad_review_rate NOT BETWEEN 0 AND 1 OR freight_ratio NOT BETWEEN 0 AND 1
UNION ALL
SELECT 'metric.overview_rate_in_range', COUNT(*) FROM ads_ops_overview WHERE cancel_rate NOT BETWEEN 0 AND 1 OR late_rate NOT BETWEEN 0 AND 1 OR bad_review_rate NOT BETWEEN 0 AND 1 OR repeat_rate NOT BETWEEN 0 AND 1
UNION ALL
SELECT 'metric.payment_mix_order_sum_eq_overview', ABS((SELECT SUM(order_count) FROM ads_payment_mix) - (SELECT delivered_orders FROM ads_ops_overview))
UNION ALL
SELECT 'metric.payment_mix_share_sum_is_1', COUNT(*) FROM (SELECT ABS(SUM(order_share) - 1) AS d1, ABS(SUM(amount_share) - 1) AS d2 FROM ads_payment_mix) x WHERE d1 > 0.001 OR d2 > 0.001;
