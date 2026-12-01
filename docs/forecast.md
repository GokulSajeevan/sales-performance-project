# Q3-2018 GMV forecast and target scenarios (Day 6)

Source: `sql/12_forecast_export.sql` → `python/forecast.py`. Outputs are in `data/forecast/`, and the chart is `docs/img/forecast.png`.
AM targets are **SYNTHETIC**.

![forecast](img/forecast.png)

## Methods compared
| Method | Rule |
|---|---|
| naive | Next month = last month |
| seasonal_naive | Next month = same month last year |
| linear_trend | Straight line through history (Nov-2017 Black Friday replaced by Oct/Dec average) |
| ets_damped | Holt exponential smoothing with a damped trend (same Black Friday adjustment) |
| old_rule_+8% | The current target rule: last quarter's monthly average × 1.08 |

## Backtest (lower error = better)
| Method | Rolling 1-month MAPE, Jan–Aug 2018 (8 forecasts) | Holdout MAPE, Jul–Aug 2018 (trained to Jun) | Holdout bias |
|---|---|---|---|
| **naive** | **8.8%** | **1.7%** | 0.0% |
| old_rule_+8% | 11.3% | 18.8% | +18.8% |
| ets_damped | 13.5% | 25.9% | +25.9% |
| linear_trend | 14.4% | 30.0% | +29.9% |
| seasonal_naive | 57.7% | 38.5% | −38.6% |

- **Naive wins** because GMV has plateaued at about R$0.85–1.0M a month since Jan 2018, so "last month" is the best guess.
- **Trend and ETS overshoot (+26–30%).** They learn 2017's steep growth and assume it continues. Damping didn't slow them down enough.
- **Seasonal naive undershoots (−39%).** The business doubled year on year, so "same month last year" is far too low. It also has only one year of history to learn seasonality from.
- **The old rule overshoots by 19%.** This is why only 3 of 10 AMs hit target in 2018Q2.

## Q3-2018 scenarios (set at the start of Q3, data to Jun-2018)
| Scenario | Q3 GMV | vs Q2 actual (2,849,730.26) |
|---|---|---|
| Old rule (Q2 × 1.08) | 3,077,708.68 | +8.0% |
| **Base** (naive: 863,266 per month) | **2,589,796.59** | −9.1% |
| **Stretch** (base + 8.8% typical error) | **2,817,698.69** | −1.1% |

**Check against what happened:** Jul–Aug actual was 1,726,904.37.
- Against the base forecast for Jul–Aug (1,726,531.06): **100.0%**.
- Against the old rule's Jul–Aug (2,051,806): **84.2%**. Under the commission plan that pays about 74% of target incentive for the whole team, caused by a target error rather than by performance.
- Q3 landing estimate = Jul–Aug actual + Sep forecast (848,860) = **2,575,764.47**.

Team targets are split across AMs by their Q2-2018 GMV share (`q3_2018_targets_by_am.csv`). On Jul–Aug pace against base, AM10 (136%) and AM07 (132%) are ahead, while AM02 (83%) and AM08 (88%) are behind.

## Caveats
- **Small sample.** There are only 20 months of data, and the holdout is 2 months. Naive's 1.7% holdout error is partly luck; the rolling 8.8% is the more honest error figure.
- **Naive assumes no change.** It would miss a return to growth, and it would badly miss Q4. Black Friday made Nov-2017 52% higher than October. A Q4 forecast needs a seasonal adjustment, and that rests on only one past November.
- **The base target is below last quarter.** That's uncomfortable for leadership, but it is what the data shows: June–August run about 10% under March–May. Stretch, at roughly flat on Q2, is the realistic "push" number.
- **Fixed AM shares.** Splitting by Q2 share assumes each AM's mix stays the same. Accounts at risk (Day 4) argue for adjusting shares by book health.

## Recommendation
Set the Q3 target (100% payout) at **base**, and communicate **stretch** (about 109% attainment, roughly flat on Q2) as the goal where the accelerator pays out. Re-forecast each month. Replace "last quarter + X%" with this backtested process, and revisit it when there is more than one year of seasonality.
