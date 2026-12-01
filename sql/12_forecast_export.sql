-- 12_forecast_export.sql : monthly GMV series for python/forecast.py (run from project root)
\set ON_ERROR_STOP on

-- Company monthly GMV, Jan 2017 - Aug 2018 (20 months)
\copy (SELECT month_start, gmv, orders FROM core.v_kpi_monthly ORDER BY month_start) TO 'data/forecast/monthly_gmv.csv' CSV HEADER

-- Monthly GMV per SYNTHETIC account manager (used to split the team target)
\copy (SELECT s.am_id, DATE_TRUNC('month', f.purchase_date)::date AS month_start, SUM(f.price) AS gmv FROM core.fact_order_items f JOIN core.dim_seller s USING (seller_id) GROUP BY 1, 2 ORDER BY 1, 2) TO 'data/forecast/am_monthly_gmv.csv' CSV HEADER
