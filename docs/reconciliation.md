# Reconciliation: Power BI vs SQL (Day 8)

Every Power BI figure was checked against the SQL output it should equal. The Power BI side is `powerbi/olist_performance.pbix`, which imports the `core` tables and views. AM, target and commission figures are **SYNTHETIC**.

| Page | Figure (filter) | Power BI | SQL source | SQL value | Match |
|---|---|---|---|---|---|
| Check | GMV (all) | 13,449,529.68 | `core.fact_order_items` | 13,449,529.68 | ✓ |
| Check | Orders | 97,905 | `core.fact_orders` | 97,905 | ✓ |
| Check | AOV | 137.37 | GMV / orders | 137.37 | ✓ |
| Check | Active sellers | 3,029 | `core.dim_seller` (with sales) | 3,029 | ✓ |
| Check | Accounts | 3,029 | `core.v_account_scorecard` | 3,029 | ✓ |
| Check | Total payout | 888,853.00 | `core.v_am_commission` | 888,853.00 | ✓ |
| Check | Commission | 772,553.00 | `core.v_am_commission` | 772,553.00 | ✓ |
| 1 Executive overview | GMV (year 2018) | 7.34M | `06_kpis.sql` YTD | 7,341,037.41 | ✓ |
| 1 Executive overview | GMV MoM % (2017-11) | 52.1% | `core.v_kpi_monthly` | 52.1% | ✓ |
| 2 Account scorecard | Accounts / GMV (health = At risk) | 450 / 5.77M | `core.v_account_scorecard` | 450 / 5,769,727.91 | ✓ |
| 2 Account scorecard | Accounts (At risk, tier A) | 211 | `core.v_account_scorecard` | 211 | ✓ |
| 3 Targets & commission | Attainment / payout (2018Q2) | 94.5% / 148,009.71 | `core.v_am_commission` | 94.5% / 148,009.71 | ✓ |
| 3 Targets & commission | Commission / bonus (2018Q2) | 115,509.71 / 32,500 | `core.v_am_commission` | 115,509.71 / 32,500 | ✓ |
| 3 Targets & commission | Attainment by quarter | 151.1 / 116.3 / 127.5 / 105.3 / 94.5% | `core.v_am_commission` | same | ✓ |
| 3 Targets & commission | Commission / bonus (all) | 772,553.00 / 116,300.00 | `core.v_am_commission` | same | ✓ |
| 4 Retention | Pooled M1 / M3 / M6 / M12 | 58.8 / 53.6 / 45.3 / 37.0% | `core.v_seller_retention` | same | ✓ |
| 4 Retention | Nov-2017 cohort at M6 | 36.8% | `core.v_seller_retention` | 36.8% | ✓ |
| 4 Retention | Repeat customer % | 3.03% | `07_retention.sql` | 3.03% (2,874 / 94,703) | ✓ |
| 5 Root cause | Avg review / % 1–2 star (on time) | 4.29 / 9.2% | `10_root_cause.sql` q2 | 4.29 / 9.2% | ✓ |
| 5 Root cause | Avg review / % 1–2 star (8+ days late) | 1.70 / 79.3% | `10_root_cause.sql` q2 | 1.70 / 79.3% | ✓ |
| 5 Root cause | Late % Nov-17 / Feb-18 / Mar-18 | 12.4 / 14.1 / 19.0% | `10_root_cause.sql` q1 | same | ✓ |

**Result: 21 checks, 21 match.** The Excel model also reconciles to SQL (`docs/excel_reconciliation.md`).

## Notes
- **Different scope, not an error:** Comp Actual GMV on page 3 is 10.99M, not 13.45M. Targets exist only for 2017Q2–2018Q2, so 13.45M − 0.73M (2017Q1) − 1.73M (Jul–Aug 2018) = 10.99M.
- **Fixes made during the check:**
  - Deleted 3 auto-detected relationships that created a second filter path.
  - Changed conditional-format rules from Percent (of the range) to Number.
  - Replaced a summed % column with a ratio measure (Attainment %).
  - Replaced a month-name date hierarchy, which merged Jan-2017 with Jan-2018, with a `yyyy-mm` cohort column.
- `Late %` and `Delivery Bucket` leave out undelivered orders, as the SQL does.
- Page 5 forecast visual was cut (buffer rule). The forecast is in `docs/forecast.md`.
