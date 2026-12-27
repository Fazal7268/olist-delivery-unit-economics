-- 00_schema.sql
-- Purpose: PostgreSQL table definitions for the 9 Olist Kaggle CSV files.

DROP TABLE IF EXISTS olist_order_items_dataset CASCADE;
DROP TABLE IF EXISTS olist_order_payments_dataset CASCADE;
DROP TABLE IF EXISTS olist_order_reviews_dataset CASCADE;
DROP TABLE IF EXISTS olist_orders_dataset CASCADE;
DROP TABLE IF EXISTS olist_customers_dataset CASCADE;
DROP TABLE IF EXISTS olist_sellers_dataset CASCADE;
DROP TABLE IF EXISTS olist_products_dataset CASCADE;
DROP TABLE IF EXISTS olist_geolocation_dataset CASCADE;
DROP TABLE IF EXISTS product_category_name_translation CASCADE;

CREATE TABLE olist_customers_dataset (
    customer_id              TEXT PRIMARY KEY,
    customer_unique_id       TEXT NOT NULL,
    customer_zip_code_prefix TEXT,
    customer_city            TEXT,
    customer_state           CHAR(2)
);

CREATE TABLE olist_sellers_dataset (
    seller_id              TEXT PRIMARY KEY,
    seller_zip_code_prefix TEXT,
    seller_city            TEXT,
    seller_state           CHAR(2)
);

CREATE TABLE olist_products_dataset (
    product_id                 TEXT PRIMARY KEY,
    product_category_name      TEXT,
    product_name_lenght        INTEGER,
    product_description_lenght INTEGER,
    product_photos_qty         INTEGER,
    product_weight_g           INTEGER,
    product_length_cm          INTEGER,
    product_height_cm          INTEGER,
    product_width_cm           INTEGER
);

CREATE TABLE product_category_name_translation (
    product_category_name         TEXT PRIMARY KEY,
    product_category_name_english TEXT NOT NULL
);

CREATE TABLE olist_geolocation_dataset (
    geolocation_zip_code_prefix TEXT,
    geolocation_lat             DOUBLE PRECISION,
    geolocation_lng             DOUBLE PRECISION,
    geolocation_city            TEXT,
    geolocation_state           CHAR(2)
);

CREATE TABLE olist_orders_dataset (
    order_id                      TEXT PRIMARY KEY,
    customer_id                   TEXT NOT NULL REFERENCES olist_customers_dataset(customer_id),
    order_status                  TEXT,
    order_purchase_timestamp      TIMESTAMP,
    order_approved_at             TIMESTAMP,
    order_delivered_carrier_date  TIMESTAMP,
    order_delivered_customer_date TIMESTAMP,
    order_estimated_delivery_date TIMESTAMP
);

CREATE TABLE olist_order_items_dataset (
    order_id            TEXT NOT NULL REFERENCES olist_orders_dataset(order_id),
    order_item_id       INTEGER NOT NULL,
    product_id          TEXT NOT NULL REFERENCES olist_products_dataset(product_id),
    seller_id           TEXT NOT NULL REFERENCES olist_sellers_dataset(seller_id),
    shipping_limit_date TIMESTAMP,
    price               NUMERIC(10, 2),
    freight_value       NUMERIC(10, 2),
    PRIMARY KEY (order_id, order_item_id)
);

CREATE TABLE olist_order_payments_dataset (
    order_id             TEXT NOT NULL REFERENCES olist_orders_dataset(order_id),
    payment_sequential   INTEGER NOT NULL,
    payment_type         TEXT,
    payment_installments INTEGER,
    payment_value        NUMERIC(10, 2)
);

CREATE TABLE olist_order_reviews_dataset (
    review_id               TEXT,
    order_id                TEXT NOT NULL REFERENCES olist_orders_dataset(order_id),
    review_score            INTEGER,
    review_comment_title    TEXT,
    review_comment_message  TEXT,
    review_creation_date    TIMESTAMP,
    review_answer_timestamp TIMESTAMP
);

-- Helpful indexes for joins and time-series queries
CREATE INDEX idx_orders_purchase_ts ON olist_orders_dataset(order_purchase_timestamp);
CREATE INDEX idx_orders_status ON olist_orders_dataset(order_status);
CREATE INDEX idx_items_seller ON olist_order_items_dataset(seller_id);
CREATE INDEX idx_items_product ON olist_order_items_dataset(product_id);
CREATE INDEX idx_payments_order ON olist_order_payments_dataset(order_id);
CREATE INDEX idx_reviews_order ON olist_order_reviews_dataset(order_id);
CREATE INDEX idx_geo_zip ON olist_geolocation_dataset(geolocation_zip_code_prefix);
