-- 10_root_cause.sql : why did the big "At risk" accounts fall, and does service quality drive results?
-- Windows: prior = Mar-May 2018, recent = Jun-Aug 2018 (same as scorecards).
\set ON_ERROR_STOP on

-- 1) Service quality by month: did deliveries get worse?
SELECT TO_CHAR(DATE_TRUNC('month', purchase_date), 'YYYY-MM') AS month, COUNT(*) AS orders,
       ROUND(100 * AVG(is_late::int), 1) AS late_pct,
       ROUND(AVG(delivery_days), 1) AS avg_delivery_days,
       ROUND(AVG(review_score), 2) AS avg_review
FROM core.fact_orders GROUP BY 1 ORDER BY 1;

-- 2) Does lateness hurt reviews? (delivered orders only)
SELECT CASE WHEN delivered_ts::date <= estimated_ts::date THEN '0 on time'
            WHEN delivered_ts::date - estimated_ts::date <= 3 THEN '1 late 1-3 days'
            WHEN delivered_ts::date - estimated_ts::date <= 7 THEN '2 late 4-7 days'
            ELSE '3 late 8+ days' END AS delivery,
       COUNT(*) AS orders, ROUND(AVG(review_score), 2) AS avg_review,
       ROUND(100.0 * AVG((review_score <= 2)::int), 1) AS pct_1_2_star
FROM core.fact_orders WHERE delivered_ts IS NOT NULL AND review_score IS NOT NULL
GROUP BY 1 ORDER BY 1;

-- 3) At-risk Tier A accounts vs everyone else: volume or price? service?
WITH grp AS (SELECT seller_id, (health = 'At risk' AND tier = 'A') AS at_risk_a FROM core.v_account_scorecard),
so AS (SELECT DISTINCT f.seller_id, f.order_id, f.purchase_date FROM core.fact_order_items f),
w AS (
  SELECT g.at_risk_a,
         CASE WHEN f.purchase_date >= '2018-06-01' THEN 'recent' ELSE 'prior' END AS win,
         SUM(f.price) AS gmv, COUNT(DISTINCT f.order_id) AS orders
  FROM core.fact_order_items f JOIN grp g USING (seller_id)
  WHERE f.purchase_date >= '2018-03-01' GROUP BY 1, 2),
svc AS (
  SELECT g.at_risk_a,
         CASE WHEN so.purchase_date >= '2018-06-01' THEN 'recent' ELSE 'prior' END AS win,
         ROUND(100 * AVG(o.is_late::int), 1) AS late_pct, ROUND(AVG(o.review_score), 2) AS avg_review
  FROM so JOIN grp g USING (seller_id) JOIN core.fact_orders o USING (order_id)
  WHERE so.purchase_date >= '2018-03-01' GROUP BY 1, 2)
SELECT CASE WHEN at_risk_a THEN 'At-risk Tier A (211)' ELSE 'All other accounts' END AS grp, win,
       gmv, orders, ROUND(gmv / orders, 2) AS aov, late_pct, avg_review
FROM w JOIN svc USING (at_risk_a, win) ORDER BY grp, win DESC;

-- 4) Category lens: did the categories shrink, or did the at-risk sellers lose share inside them?
WITH grp AS (SELECT seller_id, (health = 'At risk' AND tier = 'A') AS at_risk_a FROM core.v_account_scorecard),
c AS (
  SELECT p.category,
         SUM(f.price) FILTER (WHERE f.purchase_date <  '2018-06-01') AS prior_all,
         SUM(f.price) FILTER (WHERE f.purchase_date >= '2018-06-01') AS recent_all,
         SUM(f.price) FILTER (WHERE f.purchase_date <  '2018-06-01' AND g.at_risk_a) AS prior_risk,
         SUM(f.price) FILTER (WHERE f.purchase_date >= '2018-06-01' AND g.at_risk_a) AS recent_risk
  FROM core.fact_order_items f JOIN core.dim_product p USING (product_id) JOIN grp g USING (seller_id)
  WHERE f.purchase_date >= '2018-03-01' GROUP BY 1)
SELECT category, ROUND(prior_all) AS prior_gmv, ROUND(recent_all) AS recent_gmv,
       ROUND(100 * (recent_all / prior_all - 1), 1) AS category_chg_pct,
       ROUND(100 * COALESCE(prior_risk, 0) / prior_all, 1) AS risk_share_prior_pct,
       ROUND(100 * COALESCE(recent_risk, 0) / NULLIF(recent_all, 0), 1) AS risk_share_recent_pct,
       ROUND(100 * (COALESCE(recent_all, 0) - COALESCE(recent_risk, 0)) / NULLIF(prior_all - COALESCE(prior_risk, 0), 0) - 100, 1) AS others_chg_pct
FROM c ORDER BY prior_all DESC NULLS LAST LIMIT 10;

-- 5) Black Friday: top 5 days of Nov 2017
SELECT purchase_date, TO_CHAR(purchase_date, 'Dy') AS dow, COUNT(*) AS orders, SUM(gmv) AS gmv
FROM core.fact_orders WHERE purchase_date BETWEEN '2017-11-01' AND '2017-11-30'
GROUP BY 1 ORDER BY gmv DESC LIMIT 5;
