-- 05_core.sql : star-schema business model (valid orders only) + SYNTHETIC sales org
-- Run from project root:  psql -U postgres -d olist_perf -f sql/05_core.sql
\set ON_ERROR_STOP on

-- ---------- SYNTHETIC inputs (from python/make_synthetic.py) ----------
CREATE SCHEMA IF NOT EXISTS synthetic;
DROP TABLE IF EXISTS synthetic.account_managers, synthetic.seller_assignment, synthetic.am_quarter_uplift CASCADE;
CREATE TABLE synthetic.account_managers (am_id TEXT PRIMARY KEY, am_name TEXT, territory TEXT, is_synthetic BOOLEAN);
CREATE TABLE synthetic.seller_assignment (seller_id TEXT PRIMARY KEY, seller_state TEXT, territory TEXT, am_id TEXT REFERENCES synthetic.account_managers, is_synthetic BOOLEAN);
CREATE TABLE synthetic.am_quarter_uplift (am_id TEXT REFERENCES synthetic.account_managers, quarter TEXT, uplift_pct NUMERIC(5,3), is_synthetic BOOLEAN, PRIMARY KEY (am_id, quarter));
\copy synthetic.account_managers  FROM 'data/synthetic/account_managers.csv'  CSV HEADER
\copy synthetic.seller_assignment FROM 'data/synthetic/seller_assignment.csv' CSV HEADER
\copy synthetic.am_quarter_uplift FROM 'data/synthetic/am_quarter_uplift.csv' CSV HEADER

BEGIN;
DROP TABLE IF EXISTS core.dim_date, core.dim_product, core.dim_seller, core.dim_am,
  core.fact_order_items, core.fact_orders, core.am_quarter_target CASCADE;

-- ---------- Dimensions ----------
CREATE TABLE core.dim_date AS
SELECT d::date AS date_key,
       EXTRACT(YEAR FROM d)::int                    AS year,
       TO_CHAR(d, 'YYYY"Q"Q')                       AS quarter,
       DATE_TRUNC('quarter', d)::date               AS quarter_start,
       DATE_TRUNC('month', d)::date                 AS month_start,
       TO_CHAR(d, 'YYYY-MM')                        AS month_label,
       EXTRACT(ISODOW FROM d)::int                  AS iso_weekday
FROM GENERATE_SERIES('2017-01-01'::date, '2018-08-31'::date, '1 day') d;
ALTER TABLE core.dim_date ADD PRIMARY KEY (date_key);

CREATE TABLE core.dim_product AS SELECT product_id, category FROM staging.products;
ALTER TABLE core.dim_product ADD PRIMARY KEY (product_id);

CREATE TABLE core.dim_am AS SELECT am_id, am_name, territory, is_synthetic FROM synthetic.account_managers;
ALTER TABLE core.dim_am ADD PRIMARY KEY (am_id);

-- ---------- Facts ----------
-- Grain: one row per item on a valid order
CREATE TABLE core.fact_order_items AS
SELECT i.order_id, i.order_item_id, i.seller_id, i.product_id,
       o.customer_id, c.customer_unique_id,
       o.purchase_ts, o.purchase_ts::date AS purchase_date,
       i.price, i.freight_value, o.order_status
FROM staging.order_items i
JOIN staging.orders o    USING (order_id)
JOIN staging.customers c USING (customer_id)
WHERE o.exclusion_rule IS NULL;
ALTER TABLE core.fact_order_items ADD PRIMARY KEY (order_id, order_item_id);

-- Grain: one row per valid order
CREATE TABLE core.fact_orders AS
SELECT o.order_id, c.customer_unique_id, c.state AS customer_state,
       o.purchase_ts::date AS purchase_date, o.order_status,
       it.n_items, it.n_sellers, it.gmv, it.freight,
       o.delivered_ts, o.estimated_ts,
       CASE WHEN o.delivered_ts IS NOT NULL
            THEN o.delivered_ts::date > o.estimated_ts::date END              AS is_late,
       CASE WHEN o.delivered_ts IS NOT NULL
            THEN o.delivered_ts::date - o.purchase_ts::date END               AS delivery_days,
       r.review_score
FROM staging.orders o
JOIN staging.customers c USING (customer_id)
JOIN (SELECT order_id, COUNT(*) n_items, COUNT(DISTINCT seller_id) n_sellers,
             SUM(price) gmv, SUM(freight_value) freight
      FROM staging.order_items GROUP BY order_id) it USING (order_id)
LEFT JOIN staging.reviews r USING (order_id)
WHERE o.exclusion_rule IS NULL;
ALTER TABLE core.fact_orders ADD PRIMARY KEY (order_id);

-- Seller (= account) dimension: real attributes + SYNTHETIC AM/territory
CREATE TABLE core.dim_seller AS
SELECT s.seller_id, s.city, s.state, a.territory, a.am_id,
       f.first_sale_date, f.last_sale_date
FROM staging.sellers s
JOIN synthetic.seller_assignment a USING (seller_id)
LEFT JOIN (SELECT seller_id, MIN(purchase_date) first_sale_date, MAX(purchase_date) last_sale_date
           FROM core.fact_order_items GROUP BY seller_id) f USING (seller_id);
ALTER TABLE core.dim_seller ADD PRIMARY KEY (seller_id);

-- ---------- SYNTHETIC targets ----------
-- target(AM, Q) = actual GMV(AM, Q-1) * (1 + uplift(AM, Q))
CREATE TABLE core.am_quarter_target AS
WITH actual AS (
  SELECT s.am_id, DATE_TRUNC('quarter', f.purchase_date)::date AS q_start, SUM(f.price) AS gmv
  FROM core.fact_order_items f JOIN core.dim_seller s USING (seller_id)
  GROUP BY 1, 2)
SELECT u.am_id, u.quarter, cur.q_start,
       prev.gmv                                        AS prior_q_gmv,
       u.uplift_pct,
       ROUND(prev.gmv * (1 + u.uplift_pct), 2)         AS target_gmv,
       TRUE                                            AS is_synthetic
FROM synthetic.am_quarter_uplift u
JOIN (SELECT DISTINCT quarter, quarter_start AS q_start FROM core.dim_date) cur USING (quarter)
JOIN actual prev ON prev.am_id = u.am_id AND prev.q_start = (cur.q_start - INTERVAL '3 months')::date;
ALTER TABLE core.am_quarter_target ADD PRIMARY KEY (am_id, quarter);
COMMIT;

-- ---------- Checks to paste back ----------
SELECT 'items GMV'  chk, SUM(price)::text val FROM core.fact_order_items
UNION ALL SELECT 'orders GMV', SUM(gmv)::text FROM core.fact_orders
UNION ALL SELECT 'valid orders', COUNT(*)::text FROM core.fact_orders
UNION ALL SELECT 'item rows', COUNT(*)::text FROM core.fact_order_items
UNION ALL SELECT 'sellers with sales', COUNT(*)::text FROM core.dim_seller WHERE first_sale_date IS NOT NULL
UNION ALL SELECT 'items w/o AM (must be 0)', COUNT(*)::text FROM core.fact_order_items f
          LEFT JOIN core.dim_seller s USING (seller_id) WHERE s.am_id IS NULL
UNION ALL SELECT 'multi-seller orders', COUNT(*)::text FROM core.fact_orders WHERE n_sellers > 1
UNION ALL SELECT 'target rows (expect 50)', COUNT(*)::text FROM core.am_quarter_target;
