-- 05_seller_pareto_sla.sql
-- Purpose: Pareto revenue concentration and seller-level dispatch SLA scorecard.

-- Q8. Seller Pareto concentration (what % of sellers drive 80% of GMV?)
WITH seller_gmv AS (
    SELECT
        seller_id,
        seller_state,
        COUNT(DISTINCT order_id) AS orders,
        SUM(price) AS gmv
    FROM vw_order_items_enriched
    GROUP BY seller_id, seller_state
),
pareto AS (
    SELECT
        seller_id,
        seller_state,
        orders,
        gmv,
        ROW_NUMBER() OVER (ORDER BY gmv DESC) AS seller_rank,
        COUNT(*) OVER () AS total_sellers,
        SUM(gmv) OVER (ORDER BY gmv DESC) / SUM(gmv) OVER () AS cum_gmv_share
    FROM seller_gmv
)
SELECT
    COUNT(*) AS sellers_for_80pct_gmv,
    MAX(total_sellers) AS total_sellers,
    ROUND(100.0 * COUNT(*) / MAX(total_sellers), 2) AS pct_of_sellers_for_80pct_gmv,
    ROUND(SUM(gmv), 2) AS top_sellers_gmv
FROM pareto
WHERE cum_gmv_share <= 0.80;

-- Q9. Top 20 worst SLA-breach sellers among high-volume sellers (>= 30 orders)
WITH seller_perf AS (
    SELECT
        oi.seller_id,
        oi.seller_state,
        COUNT(DISTINCT oi.order_id) AS orders,
        ROUND(SUM(oi.price), 2) AS gmv,
        ROUND(100.0 * AVG(CASE WHEN o.seller_dispatch_delay_days > 0 THEN 1 ELSE 0 END), 2) AS pct_seller_late,
        ROUND(AVG(o.review_score), 2) AS avg_review_score,
        SUM(CASE WHEN o.review_score <= 2.0 AND o.seller_dispatch_delay_days > 0 THEN 1 ELSE 0 END) AS low_reviews_with_late_dispatch
    FROM vw_order_items_enriched oi
    JOIN vw_orders_enriched o ON oi.order_id = o.order_id
    GROUP BY oi.seller_id, oi.seller_state
    HAVING COUNT(DISTINCT oi.order_id) >= 30
)
SELECT *
FROM seller_perf
ORDER BY pct_seller_late DESC, gmv DESC
LIMIT 20;
