-- 06_kpis.sql : base KPI views (GMV, orders, AOV, growth)
-- Views = saved queries: Power BI reads these same views later, so logic lives in one place.
\set ON_ERROR_STOP on

CREATE OR REPLACE VIEW core.v_kpi_monthly AS
WITH o AS (
  SELECT DATE_TRUNC('month', purchase_date)::date AS month_start,
         SUM(gmv) gmv, COUNT(*) orders, COUNT(DISTINCT customer_unique_id) customers
  FROM core.fact_orders GROUP BY 1),
s AS (
  SELECT DATE_TRUNC('month', purchase_date)::date AS month_start, COUNT(DISTINCT seller_id) active_sellers
  FROM core.fact_order_items GROUP BY 1)
SELECT o.month_start, o.gmv, o.orders,
       ROUND(o.gmv / o.orders, 2)                                                   AS aov,
       o.customers, s.active_sellers,
       ROUND(100.0 * (o.gmv / LAG(o.gmv)     OVER w - 1), 1)                        AS gmv_mom_pct,
       ROUND(100.0 * (o.orders::numeric / LAG(o.orders) OVER w - 1), 1)             AS orders_mom_pct,
       ROUND(100.0 * (o.gmv / LAG(o.gmv, 12) OVER w - 1), 1)                        AS gmv_yoy_pct
FROM o JOIN s USING (month_start)
WINDOW w AS (ORDER BY o.month_start);

CREATE OR REPLACE VIEW core.v_kpi_quarterly AS
WITH q AS (
  SELECT DATE_TRUNC('quarter', purchase_date)::date AS q_start,
         SUM(gmv) gmv, COUNT(*) orders, COUNT(DISTINCT DATE_TRUNC('month', purchase_date)) months_of_data
  FROM core.fact_orders GROUP BY 1)
SELECT TO_CHAR(q_start, 'YYYY"Q"Q') AS quarter, gmv, orders,
       ROUND(gmv / orders, 2) AS aov, months_of_data,
       ROUND(100.0 * (gmv / LAG(gmv) OVER (ORDER BY q_start) - 1), 1) AS gmv_qoq_pct
FROM q;

-- ---------- Results to paste back ----------
SELECT TO_CHAR(month_start, 'YYYY-MM') AS month, gmv, orders, aov, active_sellers, gmv_mom_pct, gmv_yoy_pct
FROM core.v_kpi_monthly ORDER BY month_start;

SELECT * FROM core.v_kpi_quarterly ORDER BY quarter;

-- Like-for-like: Jan-Aug 2018 vs Jan-Aug 2017
WITH ytd AS (
  SELECT SUM(gmv) FILTER (WHERE EXTRACT(YEAR FROM month_start) = 2017) AS gmv_2017,
         SUM(gmv) FILTER (WHERE EXTRACT(YEAR FROM month_start) = 2018) AS gmv_2018,
         SUM(orders) FILTER (WHERE EXTRACT(YEAR FROM month_start) = 2017) AS orders_2017,
         SUM(orders) FILTER (WHERE EXTRACT(YEAR FROM month_start) = 2018) AS orders_2018
  FROM core.v_kpi_monthly WHERE EXTRACT(MONTH FROM month_start) <= 8)
SELECT gmv_2017 AS gmv_jan_aug_2017, gmv_2018 AS gmv_jan_aug_2018,
       ROUND(100.0 * (gmv_2018 / gmv_2017 - 1), 1) AS gmv_growth_pct,
       orders_2017, orders_2018,
       ROUND(100.0 * (orders_2018::numeric / orders_2017 - 1), 1) AS orders_growth_pct,
       (SELECT SUM(gmv) FROM core.v_kpi_monthly) AS total_gmv_check
FROM ytd;
