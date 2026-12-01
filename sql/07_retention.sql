-- 07_retention.sql : seller (account) cohort retention + customer repeat rate
-- Cohort = month of a seller's first valid sale. "Retained in month n" = sold at least once in cohort month + n.
-- Only months we can actually observe (<= 2018-08) are included: later cohorts simply have fewer data points.
-- Caveat: sellers whose first sale was before 2017 (excluded window) are treated as starting in their first 2017 month.
\set ON_ERROR_STOP on

CREATE OR REPLACE VIEW core.v_seller_retention AS
WITH coh AS (
  SELECT seller_id, DATE_TRUNC('month', first_sale_date)::date AS cohort_month
  FROM core.dim_seller WHERE first_sale_date IS NOT NULL),
act AS (
  SELECT DISTINCT seller_id, DATE_TRUNC('month', purchase_date)::date AS active_month
  FROM core.fact_order_items),
sizes AS (SELECT cohort_month, COUNT(*) AS cohort_size FROM coh GROUP BY 1),
grid AS (   -- every cohort x every observable month offset (so zero-activity months still show)
  SELECT s.cohort_month, s.cohort_size, n AS months_since
  FROM sizes s CROSS JOIN GENERATE_SERIES(0, 19) n
  WHERE (s.cohort_month + n * INTERVAL '1 month') <= '2018-08-01'),
hits AS (
  SELECT c.cohort_month,
         ((EXTRACT(YEAR FROM a.active_month) - EXTRACT(YEAR FROM c.cohort_month)) * 12
          + EXTRACT(MONTH FROM a.active_month) - EXTRACT(MONTH FROM c.cohort_month))::int AS months_since,
         COUNT(*) AS active_sellers
  FROM coh c JOIN act a USING (seller_id) GROUP BY 1, 2)
SELECT g.cohort_month, g.cohort_size, g.months_since,
       COALESCE(h.active_sellers, 0) AS active_sellers,
       ROUND(100.0 * COALESCE(h.active_sellers, 0) / g.cohort_size, 1) AS retention_pct
FROM grid g LEFT JOIN hits h USING (cohort_month, months_since);

-- ---------- Results to paste back ----------
-- 1) Cohort table: retention % at month 1, 3, 6, 12 (blank = not observable yet)
SELECT TO_CHAR(cohort_month, 'YYYY-MM') AS cohort, MAX(cohort_size) AS sellers,
       MAX(retention_pct) FILTER (WHERE months_since = 1)  AS m1,
       MAX(retention_pct) FILTER (WHERE months_since = 3)  AS m3,
       MAX(retention_pct) FILTER (WHERE months_since = 6)  AS m6,
       MAX(retention_pct) FILTER (WHERE months_since = 12) AS m12
FROM core.v_seller_retention GROUP BY cohort_month ORDER BY cohort_month;

-- 2) Weighted average retention curve (all observable cohorts pooled)
SELECT months_since, SUM(cohort_size) AS sellers_observed,
       ROUND(100.0 * SUM(active_sellers) / SUM(cohort_size), 1) AS retention_pct
FROM core.v_seller_retention
WHERE months_since IN (1, 2, 3, 6, 9, 12)
GROUP BY months_since ORDER BY months_since;

-- 3) Customer repeat rate (customer_unique_id = real person across orders)
SELECT COUNT(*) AS customers,
       COUNT(*) FILTER (WHERE n > 1) AS repeat_customers,
       ROUND(100.0 * COUNT(*) FILTER (WHERE n > 1) / COUNT(*), 2) AS repeat_rate_pct
FROM (SELECT customer_unique_id, COUNT(*) n FROM core.fact_orders GROUP BY 1) x;
