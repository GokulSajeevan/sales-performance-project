-- 04_staging_audit.sql : typed staging tables + audit of excluded/flagged rows
-- Rules decided on Day 2 from 03_dq_checks.sql results (see CLAUDE.md).
-- Order-level exclusions use ONE reason per order, precedence R01 > R02 > R03.
\set ON_ERROR_STOP on
BEGIN;

-- ---------- Staging (typed) ----------
DROP TABLE IF EXISTS staging.orders, staging.order_items, staging.products, staging.sellers,
  staging.customers, staging.payments_by_order, staging.reviews CASCADE;

CREATE TABLE staging.order_items AS
SELECT order_id, order_item_id::int AS order_item_id, product_id, seller_id,
       shipping_limit_date::timestamp AS shipping_limit_ts,
       price::numeric(10,2) AS price, freight_value::numeric(10,2) AS freight_value
FROM raw.order_items;

CREATE TABLE staging.orders AS
SELECT o.order_id, o.customer_id, o.order_status,
       o.order_purchase_timestamp::timestamp       AS purchase_ts,
       o.order_approved_at::timestamp              AS approved_ts,
       o.order_delivered_carrier_date::timestamp   AS carrier_ts,
       o.order_delivered_customer_date::timestamp  AS delivered_ts,
       o.order_estimated_delivery_date::timestamp  AS estimated_ts,
       CASE
         WHEN o.order_purchase_timestamp::timestamp <  '2017-01-01'
           OR o.order_purchase_timestamp::timestamp >= '2018-09-01'         THEN 'R01'
         WHEN o.order_status IN ('canceled','unavailable')                  THEN 'R02'
         WHEN NOT EXISTS (SELECT 1 FROM raw.order_items i WHERE i.order_id = o.order_id) THEN 'R03'
       END AS exclusion_rule              -- NULL = valid order
FROM raw.orders o;

CREATE TABLE staging.products AS
SELECT p.product_id,
       p.product_category_name AS category_pt,
       COALESCE(t.product_category_name_english, p.product_category_name, 'unknown') AS category,
       p.product_photos_qty::int AS photos_qty,
       p.product_weight_g::numeric AS weight_g
FROM raw.products p
LEFT JOIN raw.category_translation t USING (product_category_name);

CREATE TABLE staging.sellers   AS SELECT seller_id, seller_zip_code_prefix AS zip_prefix, seller_city AS city, seller_state AS state FROM raw.sellers;
CREATE TABLE staging.customers AS SELECT customer_id, customer_unique_id, customer_zip_code_prefix AS zip_prefix, customer_city AS city, customer_state AS state FROM raw.customers;

CREATE TABLE staging.payments_by_order AS
SELECT order_id, SUM(payment_value::numeric)::numeric(10,2) AS paid,
       MAX(payment_installments::int) AS max_installments,
       STRING_AGG(DISTINCT payment_type, ',') AS payment_types
FROM raw.order_payments GROUP BY order_id;

-- One review per order: keep the latest answered
CREATE TABLE staging.reviews AS
SELECT review_id, order_id, review_score, creation_ts, answer_ts FROM (
  SELECT review_id, order_id, review_score::int AS review_score,
         review_creation_date::timestamp AS creation_ts,
         review_answer_timestamp::timestamp AS answer_ts,
         ROW_NUMBER() OVER (PARTITION BY order_id
                            ORDER BY review_answer_timestamp DESC, review_creation_date DESC, review_id) AS rn
  FROM raw.order_reviews) r
WHERE rn = 1;

-- ---------- Audit ----------
DROP TABLE IF EXISTS audit.excluded_rows;
CREATE TABLE audit.excluded_rows (
  audit_id     SERIAL PRIMARY KEY,
  run_ts       TIMESTAMPTZ DEFAULT now(),
  source_table TEXT NOT NULL,
  source_key   TEXT NOT NULL,
  rule_code    TEXT NOT NULL,
  rule_desc    TEXT NOT NULL,
  action       TEXT NOT NULL CHECK (action IN ('EXCLUDED','FLAGGED')),
  item_count   INT,
  gmv_impact   NUMERIC(12,2)
);

-- Order exclusions (with the GMV they remove, for reconciliation)
INSERT INTO audit.excluded_rows (source_table, source_key, rule_code, rule_desc, action, item_count, gmv_impact)
SELECT 'orders', o.order_id, o.exclusion_rule,
       CASE o.exclusion_rule WHEN 'R01' THEN 'Outside analysis window 2017-01..2018-08'
                             WHEN 'R02' THEN 'Status canceled/unavailable'
                             WHEN 'R03' THEN 'Order has no items' END,
       'EXCLUDED', COUNT(i.order_item_id), COALESCE(SUM(i.price), 0)
FROM staging.orders o LEFT JOIN staging.order_items i USING (order_id)
WHERE o.exclusion_rule IS NOT NULL
GROUP BY o.order_id, o.exclusion_rule;

-- Duplicate reviews dropped
INSERT INTO audit.excluded_rows (source_table, source_key, rule_code, rule_desc, action)
SELECT 'order_reviews', r.review_id || '|' || r.order_id, 'R04', 'Extra review for same order (kept latest)', 'EXCLUDED'
FROM raw.order_reviews r
WHERE NOT EXISTS (SELECT 1 FROM staging.reviews s WHERE s.review_id = r.review_id AND s.order_id = r.order_id);

-- Flags: kept in analysis, but recorded
INSERT INTO audit.excluded_rows (source_table, source_key, rule_code, rule_desc, action)
SELECT 'orders', order_id, 'F01', 'Delivered but no delivery date (excluded from delivery-time KPIs)', 'FLAGGED'
FROM staging.orders WHERE order_status = 'delivered' AND delivered_ts IS NULL AND exclusion_rule IS NULL
UNION ALL
SELECT 'orders', o.order_id, 'F02', 'No payment record', 'FLAGGED'
FROM staging.orders o WHERE o.exclusion_rule IS NULL
  AND NOT EXISTS (SELECT 1 FROM staging.payments_by_order p WHERE p.order_id = o.order_id)
UNION ALL
SELECT 'orders', o.order_id, 'F03', 'Paid vs items+freight differs > 1 BRL', 'FLAGGED'
FROM staging.orders o
JOIN staging.payments_by_order p USING (order_id)
JOIN (SELECT order_id, SUM(price + freight_value) billed FROM staging.order_items GROUP BY 1) b USING (order_id)
WHERE o.exclusion_rule IS NULL AND ABS(p.paid - b.billed) > 1
UNION ALL
SELECT 'products', product_id, 'F04', 'Null category (labelled unknown)', 'FLAGGED'
FROM staging.products WHERE category_pt IS NULL;

COMMIT;

-- ---------- Results to paste back ----------
SELECT rule_code, action, rule_desc, COUNT(*) rows_, SUM(item_count) items, SUM(gmv_impact) gmv_removed
FROM audit.excluded_rows GROUP BY 1,2,3 ORDER BY 1;

-- Reconciliation: raw GMV = valid GMV + excluded GMV  (diff must be 0)
SELECT (SELECT SUM(price) FROM staging.order_items) AS raw_gmv,
       (SELECT SUM(i.price) FROM staging.order_items i JOIN staging.orders o USING (order_id) WHERE o.exclusion_rule IS NULL) AS valid_gmv,
       (SELECT SUM(gmv_impact) FROM audit.excluded_rows WHERE action = 'EXCLUDED') AS excluded_gmv,
       (SELECT SUM(price) FROM staging.order_items)
     - (SELECT SUM(i.price) FROM staging.order_items i JOIN staging.orders o USING (order_id) WHERE o.exclusion_rule IS NULL)
     - (SELECT SUM(gmv_impact) FROM audit.excluded_rows WHERE action = 'EXCLUDED') AS diff,
       (SELECT COUNT(*) FROM staging.orders WHERE exclusion_rule IS NULL) AS valid_orders;
