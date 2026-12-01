# Excel commission model: reconciliation to SQL (Day 5)

All AM, target and commission data is **SYNTHETIC** (see `docs/commission_plan.md`).

## Method
- `sql/11_excel_export.sql` exports item-level sales (111,752 rows), activations (50) and the SQL results (50).
- `excel/commission_model.xlsx` recomputes everything from the item rows instead of copying SQL's figures, so the check is independent:
  - Prior-quarter actual, then target = ROUND(prior × (1 + uplift), 2), then actual, attainment, payout %, commission, activation bonus and total.
  - Plan parameters are named cells on the `Plan` sheet (`p_Incentive`, `p_Threshold`, `p_PayAtThreshold`, `p_Accel`, `p_Cap`, `p_Bonus`).
- Each of the 50 AM-quarter rows is compared to `core.v_am_commission` (`Diff = ROUND(Excel total − SQL total, 2)`).

## Result
| Check | Excel | SQL | Diff |
|---|---|---|---|
| Total payout | 888,853.00 | 888,853.00 | 0.00 |
| Commission | 772,553.00 | 772,553.00 | 0.00 |
| Rows with Diff ≠ 0 | 0 of 50 | | |

**Reconciled: every AM-quarter matches SQL to the cent.**

## Notes
- The activation counts are an input from SQL (logic in `core.v_am_commission`), not recomputed in Excel.
- `excel/inputs/sales_items.csv` is git-ignored because of its size; regenerate it with `sql/11_excel_export.sql`.
