"""Olist 原始数据探查脚本（DuckDB，本地开发/分析用）。用法: python tools/profile_data.py"""
from pathlib import Path
import duckdb

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "data" / "raw"

TABLES = {
    "orders": ("olist_orders_dataset.csv", {"order_purchase_timestamp": "TIMESTAMP", "order_approved_at": "TIMESTAMP", "order_delivered_carrier_date": "TIMESTAMP", "order_delivered_customer_date": "TIMESTAMP", "order_estimated_delivery_date": "TIMESTAMP"}),
    "order_items": ("olist_order_items_dataset.csv", {"shipping_limit_date": "TIMESTAMP"}),
    "payments": ("olist_order_payments_dataset.csv", {}),
    "reviews": ("olist_order_reviews_dataset.csv", {"review_creation_date": "TIMESTAMP", "review_answer_timestamp": "TIMESTAMP"}),
    "customers": ("olist_customers_dataset.csv", {}),
    "products": ("olist_products_dataset.csv", {}),
    "sellers": ("olist_sellers_dataset.csv", {}),
    "category_translation": ("product_category_name_translation.csv", {}),
}


def main():
    con = duckdb.connect()
    for name, (fn, types) in TABLES.items():
        cols = ", ".join(f"'{k}': '{v}'" for k, v in types.items())
        kw = f"types={{{cols}}}," if cols else ""
        con.execute(f"CREATE VIEW {name} AS SELECT * FROM read_csv_auto('{RAW/fn}', header=true, {kw} all_varchar=false, sample_size=-1)")
        n = con.execute(f"SELECT count(*) FROM {name}").fetchone()[0]
        print(f"{name}: {n} rows")

    q = lambda sql: print("\n" + sql.strip().splitlines()[0][:90], "\n", con.execute(sql).fetchall())

    q("SELECT order_status, count(*) c FROM orders GROUP BY 1 ORDER BY c DESC")
    q("SELECT min(order_purchase_timestamp), max(order_purchase_timestamp), min(order_delivered_customer_date), max(order_delivered_customer_date) FROM orders")
    q("SELECT count(*) total, count(DISTINCT order_id) uniq FROM orders")
    q("SELECT count(*) total, count(DISTINCT order_id) uniq_order, count(DISTINCT review_id) uniq_review FROM reviews")
    q("SELECT count(*) FROM (SELECT order_id FROM reviews GROUP BY 1 HAVING count(*)>1)")
    q("SELECT count(*) FROM order_items")
    q("SELECT count(*) FROM payments")
    q("SELECT count(*) FROM (SELECT order_id FROM payments GROUP BY 1 HAVING count(*)>1)")
    q("SELECT payment_type, count(*) c FROM payments GROUP BY 1 ORDER BY c DESC")
    q("SELECT count(*) FROM products WHERE product_category_name IS NULL")
    q("SELECT count(DISTINCT product_category_name) FROM products")
    q("SELECT p.product_category_name, count(*) FROM products p LEFT JOIN category_translation t USING(product_category_name) WHERE t.product_category_name_english IS NULL GROUP BY 1")
    q("SELECT count(*) FROM orders o LEFT JOIN order_items i USING(order_id) WHERE i.order_id IS NULL")
    q("SELECT count(*) FROM order_items i LEFT JOIN orders o USING(order_id) WHERE o.order_id IS NULL")
    q("SELECT count(*) FROM orders o LEFT JOIN customers c USING(customer_id) WHERE c.customer_id IS NULL")
    q("SELECT count(*) FROM order_items i LEFT JOIN products p USING(product_id) WHERE p.product_id IS NULL")
    q("SELECT count(*) FROM order_items i LEFT JOIN sellers s USING(seller_id) WHERE s.seller_id IS NULL")
    q("SELECT count(*) FROM orders o LEFT JOIN payments p USING(order_id) WHERE p.order_id IS NULL")
    q("SELECT count(*) FROM orders WHERE order_status='delivered' AND order_delivered_customer_date IS NULL")
    q("SELECT count(*) FROM orders WHERE order_status='delivered' AND order_delivered_customer_date < order_purchase_timestamp")
    q("SELECT count(*) FROM orders WHERE order_approved_at < order_purchase_timestamp")
    q("SELECT count(*) FROM order_items WHERE price <= 0 OR freight_value < 0")
    q("SELECT count(*) FROM (SELECT customer_unique_id FROM customers GROUP BY 1 HAVING count(DISTINCT customer_id)>1)")
    q("SELECT count(DISTINCT customer_unique_id), count(*) FROM customers")
    q("SELECT count(*) FROM orders WHERE order_status='canceled' AND order_delivered_customer_date IS NOT NULL")
    q("SELECT review_score, count(*) FROM reviews GROUP BY 1 ORDER BY 1")
    q("SELECT order_status, count(*) FROM orders o JOIN reviews r USING(order_id) GROUP BY 1 ORDER BY 2 DESC")
    q("SELECT count(*) FROM order_items WHERE order_id NOT IN (SELECT order_id FROM orders WHERE order_status='delivered')")
    q("SELECT count(*) FROM payments WHERE payment_value <= 0")
    q("SELECT count(*) FROM order_items i JOIN orders o USING(order_id) WHERE o.order_status='delivered'")
    q("SELECT count(DISTINCT i.order_id) FROM order_items i JOIN orders o USING(order_id) WHERE o.order_status='delivered'")
    q("SELECT abs(sum(i.price+i.freight_value) - (SELECT sum(payment_value) FROM payments p JOIN orders o USING(order_id) WHERE o.order_status='delivered')) FROM order_items i JOIN orders o USING(order_id) WHERE o.order_status='delivered'")
    q("SELECT count(*) FROM (SELECT order_id, sum(price+freight_value) s FROM order_items GROUP BY 1) x")
    q("SELECT count(DISTINCT customer_unique_id) FROM customers c JOIN orders o USING(customer_id) WHERE o.order_status='delivered'")
    q("SELECT count(*) FROM orders WHERE order_purchase_timestamp >= '2018-09-01'")
    q("SELECT date_trunc('month', order_purchase_timestamp) m, count(*) FROM orders GROUP BY 1 ORDER BY 1")


if __name__ == "__main__":
    main()
