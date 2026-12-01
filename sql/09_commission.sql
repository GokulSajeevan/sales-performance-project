-- 09_commission.sql : target attainment, commission and activation bonus per AM per quarter (SYNTHETIC plan)
-- Plan described in docs/commission_plan.md
\set ON_ERROR_STOP on

DROP TABLE IF EXISTS synthetic.comp_plan CASCADE;
CREATE TABLE synthetic.comp_plan (
  target_incentive     NUMERIC NOT NULL,  -- BRL per AM per quarter at 100% attainment
  threshold_att        NUMERIC NOT NULL,  -- below this attainment: 0 payout
  payout_at_threshold  NUMERIC NOT NULL,  -- payout % at the threshold
  accel_slope          NUMERIC NOT NULL,  -- payout % gained per 1% attainment above 100%
  payout_cap           NUMERIC NOT NULL,  -- max payout %
  activation_bonus     NUMERIC NOT NULL,  -- BRL per new account active in the following month
  is_synthetic         BOOLEAN DEFAULT TRUE);
INSERT INTO synthetic.comp_plan VALUES (12000, 0.70, 0.50, 2.0, 2.00, 100);

CREATE OR REPLACE VIEW core.v_am_commission AS
WITH actual AS (
  SELECT s.am_id, TO_CHAR(f.purchase_date, 'YYYY"Q"Q') AS quarter, SUM(f.price) AS actual_gmv
  FROM core.fact_order_items f JOIN core.dim_seller s USING (seller_id) GROUP BY 1, 2),
newacc AS (   -- new accounts per quarter, and how many sold again in the month after their first-sale month
  SELECT s.am_id, TO_CHAR(s.first_sale_date, 'YYYY"Q"Q') AS quarter,
         COUNT(*) AS new_accounts,
         COUNT(*) FILTER (WHERE EXISTS (
           SELECT 1 FROM core.fact_order_items f
           WHERE f.seller_id = s.seller_id
             AND DATE_TRUNC('month', f.purchase_date) = DATE_TRUNC('month', s.first_sale_date) + INTERVAL '1 month'
         )) AS activated_accounts
  FROM core.dim_seller s WHERE s.first_sale_date IS NOT NULL GROUP BY 1, 2),
calc AS (
  SELECT t.am_id, t.quarter, t.prior_q_gmv, t.uplift_pct, t.target_gmv, a.actual_gmv,
         a.actual_gmv / t.target_gmv AS attainment,
         COALESCE(n.new_accounts, 0) AS new_accounts, COALESCE(n.activated_accounts, 0) AS activated_accounts,
         p.*
  FROM core.am_quarter_target t
  JOIN actual a USING (am_id, quarter)
  LEFT JOIN newacc n USING (am_id, quarter)
  CROSS JOIN synthetic.comp_plan p)
SELECT c.am_id, m.am_name, m.territory, c.quarter, c.prior_q_gmv, c.uplift_pct, c.target_gmv, c.actual_gmv,
       ROUND(100 * c.attainment, 2) AS attainment_pct,
       ROUND(100 * x.payout_pct, 2) AS payout_pct,
       ROUND(c.target_incentive * x.payout_pct, 2) AS commission,
       c.new_accounts, c.activated_accounts,
       c.activated_accounts * c.activation_bonus AS activation_bonus,
       ROUND(c.target_incentive * x.payout_pct, 2) + c.activated_accounts * c.activation_bonus AS total_payout,
       TRUE AS is_synthetic
FROM calc c
JOIN core.dim_am m USING (am_id)
CROSS JOIN LATERAL (SELECT CASE
    WHEN c.attainment < c.threshold_att THEN 0
    WHEN c.attainment < 1 THEN c.payout_at_threshold
         + (c.attainment - c.threshold_att) / (1 - c.threshold_att) * (1 - c.payout_at_threshold)
    ELSE LEAST(1 + c.accel_slope * (c.attainment - 1), c.payout_cap) END AS payout_pct) x;

-- ---------- Results to paste back ----------
-- 1) By quarter
SELECT quarter, SUM(target_gmv) AS target, SUM(actual_gmv) AS actual,
       ROUND(100 * SUM(actual_gmv) / SUM(target_gmv), 1) AS team_att_pct,
       COUNT(*) FILTER (WHERE attainment_pct >= 100) AS ams_hit,
       COUNT(*) FILTER (WHERE attainment_pct < 70) AS ams_below_threshold,
       SUM(commission) AS commission, SUM(activation_bonus) AS bonus, SUM(total_payout) AS total_payout
FROM core.v_am_commission GROUP BY quarter ORDER BY quarter;

-- 2) By AM (all 5 quarters)
SELECT am_id, am_name, ROUND(AVG(attainment_pct), 1) AS avg_att_pct,
       COUNT(*) FILTER (WHERE attainment_pct >= 100) AS quarters_hit,
       SUM(commission) AS commission, SUM(activation_bonus) AS bonus, SUM(total_payout) AS total_payout
FROM core.v_am_commission GROUP BY am_id, am_name ORDER BY am_id;

-- 3) Grand total + check: commission must never exceed 2 x 12,000 per row
SELECT COUNT(*) AS rows_, SUM(commission) AS commission, SUM(activation_bonus) AS bonus,
       SUM(total_payout) AS total_payout, MAX(commission) AS max_row_commission
FROM core.v_am_commission;
