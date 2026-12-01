-- 08_scorecards.sql : one row per account (seller with >=1 valid sale)
-- Tier (Pareto on lifetime GMV):  A = sellers making the first 80% of GMV, B = next 15%, C = last 5%.
-- Health (first rule that matches wins, data ends 2018-08-31):
--   Churned  : no sale since 2018-06-01 (silent for the last 3 months)
--   New      : first sale on/after 2018-03-01
--   At risk  : avg review < 3.5, or late > 20% (>=10 orders), or recent 3m GMV down > 30% vs prior 3m
--   Growing  : recent 3m GMV up > 10% vs prior 3m
--   Stable   : everything else
-- Recent 3m = Jun-Aug 2018, prior 3m = Mar-May 2018 (rolling windows avoid the partial 2018Q3).
-- Caveat: in multi-seller orders (1.3%) the order's review/late flag counts for each seller.
\set ON_ERROR_STOP on

CREATE OR REPLACE VIEW core.v_account_scorecard AS
WITH g AS (
  SELECT seller_id, SUM(price) AS gmv, COUNT(DISTINCT order_id) AS orders,
         COALESCE(SUM(price) FILTER (WHERE purchase_date >= '2018-06-01'), 0) AS gmv_recent_3m,
         COALESCE(SUM(price) FILTER (WHERE purchase_date >= '2018-03-01' AND purchase_date < '2018-06-01'), 0) AS gmv_prior_3m,
         COALESCE(SUM(price) FILTER (WHERE purchase_date >= '2018-04-01' AND purchase_date < '2018-07-01'), 0) AS gmv_2018q2
  FROM core.fact_order_items GROUP BY seller_id),
svc AS (
  SELECT so.seller_id, ROUND(AVG(o.review_score), 2) AS avg_review,
         ROUND(100 * AVG(o.is_late::int), 1) AS late_pct,
         ROUND(AVG(o.delivery_days), 1) AS avg_delivery_days
  FROM (SELECT DISTINCT seller_id, order_id FROM core.fact_order_items) so
  JOIN core.fact_orders o USING (order_id) GROUP BY so.seller_id),
canc AS (
  SELECT i.seller_id, COUNT(DISTINCT i.order_id) AS canceled_orders
  FROM staging.order_items i JOIN staging.orders o USING (order_id)
  WHERE o.exclusion_rule = 'R02' GROUP BY i.seller_id),
cat AS (
  SELECT DISTINCT ON (f.seller_id) f.seller_id, p.category AS top_category
  FROM core.fact_order_items f JOIN core.dim_product p USING (product_id)
  GROUP BY f.seller_id, p.category ORDER BY f.seller_id, SUM(f.price) DESC),
ranked AS (
  SELECT g.*, SUM(gmv) OVER (ORDER BY gmv DESC, seller_id) - gmv AS gmv_before,
         SUM(gmv) OVER () AS gmv_total
  FROM g)
SELECT s.seller_id, s.am_id, a.am_name, s.territory, s.state, s.city, c.top_category,
       s.first_sale_date, s.last_sale_date,
       r.gmv, r.orders, ROUND(r.gmv / r.orders, 2) AS aov,
       ROUND(100 * r.gmv / r.gmv_total, 3) AS gmv_share_pct,
       r.gmv_2018q2, r.gmv_prior_3m, r.gmv_recent_3m,
       ROUND(100.0 * (r.gmv_recent_3m / NULLIF(r.gmv_prior_3m, 0) - 1), 1) AS recent_vs_prior_pct,
       v.avg_review, v.late_pct, v.avg_delivery_days,
       COALESCE(k.canceled_orders, 0) AS canceled_orders,
       ROUND(100.0 * COALESCE(k.canceled_orders, 0) / (r.orders + COALESCE(k.canceled_orders, 0)), 1) AS cancel_pct,
       CASE WHEN r.gmv_before < 0.80 * r.gmv_total THEN 'A'
            WHEN r.gmv_before < 0.95 * r.gmv_total THEN 'B' ELSE 'C' END AS tier,
       CASE WHEN s.last_sale_date < '2018-06-01' THEN 'Churned'
            WHEN s.first_sale_date >= '2018-03-01' THEN 'New'
            WHEN v.avg_review < 3.5
              OR (v.late_pct > 20 AND r.orders >= 10)
              OR (r.gmv_prior_3m > 0 AND r.gmv_recent_3m < 0.7 * r.gmv_prior_3m) THEN 'At risk'
            WHEN r.gmv_recent_3m > 1.1 * r.gmv_prior_3m THEN 'Growing'
            ELSE 'Stable' END AS health
FROM ranked r
JOIN core.dim_seller s USING (seller_id)
JOIN core.dim_am a USING (am_id)
LEFT JOIN svc v USING (seller_id)
LEFT JOIN canc k USING (seller_id)
LEFT JOIN cat c USING (seller_id);

-- ---------- Results to paste back ----------
-- 1) Tiers
SELECT tier, COUNT(*) AS accounts, ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_accounts,
       SUM(gmv) AS gmv, ROUND(SUM(gmv_share_pct), 1) AS pct_gmv
FROM core.v_account_scorecard GROUP BY tier ORDER BY tier;

-- 2) Health status (and how much tier-A revenue sits in each)
SELECT health, COUNT(*) AS accounts, SUM(gmv) AS lifetime_gmv,
       COUNT(*) FILTER (WHERE tier = 'A') AS tier_a_accounts,
       SUM(gmv_recent_3m) AS gmv_recent_3m
FROM core.v_account_scorecard GROUP BY health ORDER BY accounts DESC;

-- 3) AM books (SYNTHETIC assignment)
SELECT am_id, am_name, territory, COUNT(*) AS accounts, SUM(gmv) AS gmv,
       ROUND(SUM(gmv_share_pct), 1) AS pct_gmv, COUNT(*) FILTER (WHERE tier = 'A') AS tier_a,
       COUNT(*) FILTER (WHERE health IN ('At risk', 'Churned')) AS at_risk_or_churned
FROM core.v_account_scorecard GROUP BY am_id, am_name, territory ORDER BY am_id;

-- 4) Top 10 accounts
SELECT LEFT(seller_id, 8) AS seller, am_id, state, top_category, gmv, orders, aov,
       recent_vs_prior_pct AS recent_pct, avg_review, late_pct, tier, health
FROM core.v_account_scorecard ORDER BY gmv DESC LIMIT 10;
