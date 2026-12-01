-- 11_excel_export.sql : inputs for the Excel commission model (run from project root)
-- Excel recomputes actuals, targets and payouts from item-level sales, so the check is independent.
\set ON_ERROR_STOP on

-- Item-level sales with the SYNTHETIC AM and the quarter (111,752 rows)
\copy (SELECT f.order_id, f.order_item_id, s.am_id, TO_CHAR(f.purchase_date, 'YYYY"Q"Q') AS quarter, f.price FROM core.fact_order_items f JOIN core.dim_seller s USING (seller_id) ORDER BY 1, 2) TO 'excel/inputs/sales_items.csv' CSV HEADER

-- Activated new accounts per AM per quarter (input to the bonus; logic is in SQL view core.v_am_commission)
\copy (SELECT am_id, quarter, new_accounts, activated_accounts FROM core.v_am_commission ORDER BY am_id, quarter) TO 'excel/inputs/activations.csv' CSV HEADER

-- SQL results to reconcile against
\copy (SELECT am_id, quarter, target_gmv, actual_gmv, attainment_pct, payout_pct, commission, activation_bonus, total_payout FROM core.v_am_commission ORDER BY am_id, quarter) TO 'excel/inputs/sql_commission_results.csv' CSV HEADER
