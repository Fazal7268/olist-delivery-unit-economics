-- 04_freight_unit_economics.sql
-- Purpose: Analyze freight cost burden by state & category, MoM growth, and repeat-buyer drivers.

-- Q4. Freight burden (freight / GMV) and AOV by customer state
SELECT
    customer_state,
    COUNT(*) AS orders,
    ROUND(SUM(items_gmv), 2) AS total_gmv,
    ROUND(AVG(items_gmv), 2) AS aov,
    ROUND(100.0 * SUM(total_freight) / NULLIF(SUM(items_gmv), 0), 2) AS freight_pct_of_gmv,
    ROUND(AVG(review_score), 2) AS avg_review_score
FROM vw_orders_enriched
GROUP BY customer_state
ORDER BY total_gmv DESC;

-- Q5. Top 15 categories by GMV with freight burden and review score
SELECT
    category_english,
    COUNT(DISTINCT order_id) AS orders,
    ROUND(SUM(price), 2) AS gmv,
    ROUND(AVG(price), 2) AS avg_item_price,
    ROUND(100.0 * SUM(freight_value) / NULLIF(SUM(price), 0), 2) AS freight_pct_of_price,
    ROUND(AVG(review_score), 2) AS avg_review_score
FROM vw_order_items_enriched
GROUP BY category_english
HAVING COUNT(DISTINCT order_id) >= 100
ORDER BY gmv DESC
LIMIT 15;

-- Q6. Month-over-month GMV growth (excluding incomplete 2016 and Sept-Oct 2018 edge months)
WITH monthly AS (
    SELECT
        DATE_TRUNC('month', order_purchase_timestamp) AS order_month,
        COUNT(*) AS orders,
        ROUND(SUM(items_gmv), 2) AS gmv
    FROM vw_orders_enriched
    WHERE order_purchase_timestamp >= '2017-01-01'
      AND order_purchase_timestamp < '2018-09-01'
    GROUP BY 1
)
SELECT
    order_month,
    orders,
    gmv,
    LAG(gmv) OVER (ORDER BY order_month) AS prev_month_gmv,
    ROUND(100.0 * (gmv - LAG(gmv) OVER (ORDER BY order_month)) / NULLIF(LAG(gmv) OVER (ORDER BY order_month), 0), 2) AS mom_gmv_growth_pct
FROM monthly
ORDER BY order_month;

-- Q7. Repeat-buyer rate & driver comparison (1-time vs. repeat customers using customer_unique_id)
WITH customer_orders AS (
    SELECT
        customer_unique_id,
        COUNT(DISTINCT order_id) AS order_count,
        MIN(order_purchase_timestamp) AS first_order_ts
    FROM vw_orders_enriched
    GROUP BY customer_unique_id
),
first_orders AS (
    SELECT
        o.customer_unique_id,
        CASE WHEN co.order_count > 1 THEN 'Repeat Buyer' ELSE 'One-Time Buyer' END AS buyer_segment,
        o.items_gmv,
        o.freight_ratio,
        o.review_score,
        o.total_delivery_delay_days
    FROM vw_orders_enriched o
    JOIN customer_orders co
      ON o.customer_unique_id = co.customer_unique_id
     AND o.order_purchase_timestamp = co.first_order_ts
)
SELECT
    buyer_segment,
    COUNT(*) AS customers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_customers,
    ROUND(AVG(items_gmv), 2) AS avg_first_gmv,
    ROUND(100.0 * AVG(freight_ratio), 2) AS avg_first_freight_pct,
    ROUND(AVG(review_score), 3) AS avg_first_review,
    ROUND(AVG(total_delivery_delay_days), 2) AS avg_first_delay_days
FROM first_orders
GROUP BY buyer_segment;
