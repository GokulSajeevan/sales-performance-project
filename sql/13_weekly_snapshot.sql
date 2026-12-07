-- 13_weekly_snapshot.sql : weekly KPI pack, run by scripts/weekly_refresh.ps1 (inside the dated report folder)
-- Data ends Aug-2018, so "this week" = the latest weeks in the data. AM/commission data is SYNTHETIC.
\set ON_ERROR_STOP on

-- Last 8 full weeks: GMV, orders, AOV, late %, review
\copy (SELECT DATE_TRUNC('week', purchase_date)::date AS week_start, SUM(gmv) AS gmv, COUNT(*) AS orders, ROUND(SUM(gmv) / COUNT(*), 2) AS aov, ROUND(100 * AVG(is_late::int), 1) AS late_pct, ROUND(AVG(review_score), 2) AS avg_review FROM core.fact_orders WHERE purchase_date >= (SELECT DATE_TRUNC('week', MAX(purchase_date)) - INTERVAL '8 weeks' FROM core.fact_orders) AND purchase_date < (SELECT DATE_TRUNC('week', MAX(purchase_date)) FROM core.fact_orders) GROUP BY 1 ORDER BY 1) TO 'weekly_kpis.csv' CSV HEADER

-- Monthly KPIs with growth
\copy (SELECT * FROM core.v_kpi_monthly ORDER BY month_start) TO 'kpi_monthly.csv' CSV HEADER

-- Call list: at-risk Tier A accounts, biggest first
\copy (SELECT seller_id, am_name, territory, top_category, gmv, recent_vs_prior_pct, avg_review, late_pct FROM core.v_account_scorecard WHERE health = 'At risk' AND tier = 'A' ORDER BY gmv DESC) TO 'at_risk_tier_a.csv' CSV HEADER

-- Latest quarter attainment and payout per AM (SYNTHETIC)
\copy (SELECT am_name, quarter, target_gmv, actual_gmv, attainment_pct, total_payout, is_synthetic FROM core.v_am_commission WHERE quarter = (SELECT MAX(quarter) FROM core.v_am_commission) ORDER BY attainment_pct DESC) TO 'am_attainment_latest_q.csv' CSV HEADER
