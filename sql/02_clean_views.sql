-- 02_clean_views.sql
-- Purpose: Build canonical, grain-safe views to prevent fan-out double counting in downstream SQL and Power BI.

-- 1. Deduplicated geolocation (1 row per zip prefix)
CREATE OR REPLACE VIEW vw_geo_clean AS
SELECT
    geolocation_zip_code_prefix AS zip_prefix,
    AVG(geolocation_lat) AS lat,
    AVG(geolocation_lng) AS lng
FROM olist_geolocation_dataset
GROUP BY geolocation_zip_code_prefix;

-- 2. Payments aggregated to order_id grain
CREATE OR REPLACE VIEW vw_order_payments_agg AS
SELECT
    order_id,
    SUM(payment_value) AS total_payment_value,
    MAX(payment_installments) AS max_installments,
    COUNT(*) AS payment_count
FROM olist_order_payments_dataset
GROUP BY order_id;

-- 3. Reviews aggregated to order_id grain (prevents join fan-out)
CREATE OR REPLACE VIEW vw_order_reviews_agg AS
SELECT
    order_id,
    AVG(review_score) AS review_score,
    COUNT(*) AS review_count,
    MAX(review_creation_date) AS latest_review_date
FROM olist_order_reviews_dataset
GROUP BY order_id;

-- 4. Item totals aggregated to order_id grain
CREATE OR REPLACE VIEW vw_order_items_agg AS
SELECT
    order_id,
    COUNT(*) AS item_count,
    SUM(price) AS items_gmv,
    SUM(freight_value) AS total_freight,
    MAX(shipping_limit_date) AS max_shipping_limit_date
FROM olist_order_items_dataset
GROUP BY order_id;

-- 5. Canonical order-level analytical view (delivered orders with valid delivery timestamps)
CREATE OR REPLACE VIEW vw_orders_enriched AS
SELECT
    o.order_id,
    o.customer_id,
    c.customer_unique_id,
    c.customer_city,
    c.customer_state,
    c.customer_zip_code_prefix,
    o.order_status,
    o.order_purchase_timestamp,
    o.order_approved_at,
    o.order_delivered_carrier_date,
    o.order_delivered_customer_date,
    o.order_estimated_delivery_date,
    i.item_count,
    i.items_gmv,
    i.total_freight,
    (i.items_gmv + i.total_freight) AS total_order_value,
    CASE WHEN i.items_gmv > 0 THEN i.total_freight / i.items_gmv ELSE NULL END AS freight_ratio,
    p.total_payment_value,
    p.max_installments,
    r.review_score,
    EXTRACT(EPOCH FROM (o.order_delivered_carrier_date - i.max_shipping_limit_date)) / 86400.0 AS seller_dispatch_delay_days,
    EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_estimated_delivery_date)) / 86400.0 AS total_delivery_delay_days,
    CASE
        WHEN o.order_delivered_customer_date <= o.order_estimated_delivery_date
         AND o.order_delivered_carrier_date <= i.max_shipping_limit_date THEN 'On Time'
        WHEN o.order_delivered_customer_date <= o.order_estimated_delivery_date
         AND o.order_delivered_carrier_date > i.max_shipping_limit_date THEN 'Seller Late Only'
        WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date
         AND o.order_delivered_carrier_date <= i.max_shipping_limit_date THEN 'Carrier Late Only'
        ELSE 'Both Late'
    END AS delay_bucket
FROM olist_orders_dataset o
JOIN olist_customers_dataset c ON o.customer_id = c.customer_id
LEFT JOIN vw_order_items_agg i ON o.order_id = i.order_id
LEFT JOIN vw_order_payments_agg p ON o.order_id = p.order_id
LEFT JOIN vw_order_reviews_agg r ON o.order_id = r.order_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_carrier_date IS NOT NULL
  AND o.order_delivered_customer_date IS NOT NULL
  AND o.order_delivered_customer_date >= o.order_purchase_timestamp;

-- 6. Canonical item-level analytical view with English category names
CREATE OR REPLACE VIEW vw_order_items_enriched AS
SELECT
    oi.order_id,
    oi.order_item_id,
    oi.product_id,
    oi.seller_id,
    s.seller_state,
    s.seller_city,
    COALESCE(t.product_category_name_english, p.product_category_name, 'unknown') AS category_english,
    oi.shipping_limit_date,
    oi.price,
    oi.freight_value,
    CASE WHEN oi.price > 0 THEN oi.freight_value / oi.price ELSE NULL END AS item_freight_ratio,
    o.order_purchase_timestamp,
    o.order_delivered_carrier_date,
    o.order_delivered_customer_date,
    o.order_estimated_delivery_date,
    o.customer_state,
    o.review_score,
    o.delay_bucket
FROM olist_order_items_dataset oi
JOIN vw_orders_enriched o ON oi.order_id = o.order_id
LEFT JOIN olist_sellers_dataset s ON oi.seller_id = s.seller_id
LEFT JOIN olist_products_dataset p ON oi.product_id = p.product_id
LEFT JOIN product_category_name_translation t ON p.product_category_name = t.product_category_name;
