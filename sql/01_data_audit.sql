-- 01_data_audit.sql
-- Purpose: Inspect row counts, NULL rates, date-logic anomalies, boundary months, and grain duplicates.

-- 1. Table row counts
SELECT 'orders' AS table_name, COUNT(*) AS row_count FROM olist_orders_dataset
UNION ALL SELECT 'order_items', COUNT(*) FROM olist_order_items_dataset
UNION ALL SELECT 'order_payments', COUNT(*) FROM olist_order_payments_dataset
UNION ALL SELECT 'order_reviews', COUNT(*) FROM olist_order_reviews_dataset
UNION ALL SELECT 'customers', COUNT(*) FROM olist_customers_dataset
UNION ALL SELECT 'sellers', COUNT(*) FROM olist_sellers_dataset
UNION ALL SELECT 'products', COUNT(*) FROM olist_products_dataset
UNION ALL SELECT 'geolocation', COUNT(*) FROM olist_geolocation_dataset
UNION ALL SELECT 'category_translation', COUNT(*) FROM product_category_name_translation;

-- 2. Order status distribution
SELECT
    order_status,
    COUNT(*) AS orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct
FROM olist_orders_dataset
GROUP BY order_status
ORDER BY orders DESC;

-- 3. NULL checks on critical order timestamps (for delivered orders)
SELECT
    COUNT(*) AS total_delivered,
    SUM(CASE WHEN order_approved_at IS NULL THEN 1 ELSE 0 END) AS null_approved,
    SUM(CASE WHEN order_delivered_carrier_date IS NULL THEN 1 ELSE 0 END) AS null_carrier_date,
    SUM(CASE WHEN order_delivered_customer_date IS NULL THEN 1 ELSE 0 END) AS null_customer_date
FROM olist_orders_dataset
WHERE order_status = 'delivered';

-- 4. Date-logic anomalies
SELECT
    SUM(CASE WHEN order_delivered_customer_date < order_purchase_timestamp THEN 1 ELSE 0 END) AS delivered_before_purchase,
    SUM(CASE WHEN order_delivered_customer_date < order_delivered_carrier_date THEN 1 ELSE 0 END) AS delivered_before_carrier,
    SUM(CASE WHEN order_delivered_carrier_date < order_purchase_timestamp THEN 1 ELSE 0 END) AS carrier_before_purchase
FROM olist_orders_dataset
WHERE order_status = 'delivered';

-- 5. Grain check: orders with multiple items, payments, or reviews
SELECT
    (SELECT COUNT(*) FROM (SELECT order_id FROM olist_order_items_dataset GROUP BY order_id HAVING COUNT(*) > 1) t) AS multi_item_orders,
    (SELECT COUNT(*) FROM (SELECT order_id FROM olist_order_payments_dataset GROUP BY order_id HAVING COUNT(*) > 1) t) AS multi_payment_orders,
    (SELECT COUNT(*) FROM (SELECT order_id FROM olist_order_reviews_dataset GROUP BY order_id HAVING COUNT(*) > 1) t) AS multi_review_orders;

-- 6. Monthly order volume (spot incomplete boundary months)
SELECT
    DATE_TRUNC('month', order_purchase_timestamp) AS purchase_month,
    COUNT(*) AS orders
FROM olist_orders_dataset
GROUP BY 1
ORDER BY 1;
