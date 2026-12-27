-- 03_delay_attribution.sql
-- Purpose: Isolate seller dispatch delays vs. carrier transit delays and measure review score impact.

-- Q1. Review score & 1-star rate by delay bucket
SELECT
    delay_bucket,
    COUNT(*) AS orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_orders,
    ROUND(AVG(review_score), 3) AS avg_review_score,
    ROUND(100.0 * AVG(CASE WHEN review_score <= 2.0 THEN 1 ELSE 0 END), 2) AS pct_low_reviews
FROM vw_orders_enriched
WHERE review_score IS NOT NULL
GROUP BY delay_bucket
ORDER BY avg_review_score DESC;

-- Q2. Review score decay by total delivery delay bin (days past estimated date)
SELECT
    CASE
        WHEN total_delivery_delay_days <= 0 THEN '0. On Time / Early'
        WHEN total_delivery_delay_days <= 3 THEN '1. 1-3 Days Late'
        WHEN total_delivery_delay_days <= 7 THEN '2. 4-7 Days Late'
        WHEN total_delivery_delay_days <= 14 THEN '3. 8-14 Days Late'
        ELSE '4. >14 Days Late'
    END AS delay_bin,
    COUNT(*) AS orders,
    ROUND(AVG(review_score), 3) AS avg_review_score,
    ROUND(100.0 * AVG(CASE WHEN review_score = 1.0 THEN 1 ELSE 0 END), 2) AS pct_1_star
FROM vw_orders_enriched
WHERE review_score IS NOT NULL
GROUP BY 1
ORDER BY 1;

-- Q3. Top 15 seller-state -> customer-state corridors with worst carrier transit delay rate
SELECT
    oi.seller_state,
    oi.customer_state,
    COUNT(DISTINCT oi.order_id) AS orders,
    ROUND(100.0 * AVG(CASE WHEN o.delay_bucket IN ('Carrier Late Only', 'Both Late') THEN 1 ELSE 0 END), 2) AS pct_carrier_late,
    ROUND(AVG(o.total_delivery_delay_days), 2) AS avg_delay_days,
    ROUND(AVG(o.review_score), 2) AS avg_review_score
FROM vw_order_items_enriched oi
JOIN vw_orders_enriched o ON oi.order_id = o.order_id
GROUP BY oi.seller_state, oi.customer_state
HAVING COUNT(DISTINCT oi.order_id) >= 200
ORDER BY pct_carrier_late DESC
LIMIT 15;
