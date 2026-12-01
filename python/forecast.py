"""forecast.py : next-quarter GMV forecast + target scenarios (Day 6).

Input : data/forecast/*.csv (from sql/12_forecast_export.sql)
Output: data/forecast/backtest_*.csv, data/forecast/q3_2018_targets_by_am.csv, docs/img/forecast.png

Idea: compare 4 simple, explainable methods against the old target rule, pick the one with the
lowest error on months it never saw (backtest), then set Q3-2018 targets from it.
AM data and targets are SYNTHETIC.
"""
import warnings
from pathlib import Path

import numpy as np
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from statsmodels.tsa.holtwinters import ExponentialSmoothing

warnings.filterwarnings("ignore")
ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "data" / "forecast"
RULE_UPLIFT = 0.08          # latest company plan uplift (2018Q2) used by the old "last quarter + X%" rule
NOV17 = pd.Timestamp("2017-11-01")

gmv = (pd.read_csv(OUT / "monthly_gmv.csv", parse_dates=["month_start"])
         .set_index("month_start")["gmv"].asfreq("MS"))


def adjust_black_friday(s):
    """Replace Nov-2017 (one-off Black Friday spike) by the Oct/Dec average so it doesn't bend the trend."""
    s = s.copy()
    if NOV17 in s.index and NOV17 + pd.offsets.MonthBegin(1) in s.index:
        s[NOV17] = (s[NOV17 - pd.offsets.MonthBegin(1)] + s[NOV17 + pd.offsets.MonthBegin(1)]) / 2
    return s


# ---- the methods: each takes the training months and returns the next h months ----
def naive(train, h):                 # next month = last month
    return np.repeat(train.iloc[-1], h)

def seasonal_naive(train, h):        # next month = same month last year
    return train.iloc[len(train) - 12: len(train) - 12 + h].to_numpy()

def linear_trend(train, h):          # straight line through history (Black Friday adjusted)
    s = adjust_black_friday(train)
    x = np.arange(len(s))
    slope, intercept = np.polyfit(x, s.to_numpy(), 1)
    return intercept + slope * np.arange(len(s), len(s) + h)

def ets_damped(train, h):            # exponential smoothing: recent months weigh more, trend flattens out
    s = adjust_black_friday(train).asfreq("MS")
    fit = ExponentialSmoothing(s, trend="add", damped_trend=True, initialization_method="estimated").fit()
    return fit.forecast(h).to_numpy()

def old_rule(train, h):              # what the targets did: last quarter's monthly average x (1 + 8%)
    return np.repeat(train.iloc[-3:].mean() * (1 + RULE_UPLIFT), h)

MODELS = {"naive": naive, "seasonal_naive": seasonal_naive, "linear_trend": linear_trend,
          "ets_damped": ets_damped, "old_rule_+8%": old_rule}


def mape(actual, fc):
    actual, fc = np.asarray(actual), np.asarray(fc)
    return float(np.mean(np.abs(actual - fc) / actual) * 100)


# ---- Backtest 1: rolling one-month-ahead, Jan-Aug 2018 (8 forecasts per method) ----
rows = []
for t in gmv.loc["2018-01-01":].index:
    train = gmv.loc[: t - pd.offsets.MonthBegin(1)]
    for name, f in MODELS.items():
        rows.append({"model": name, "month": t.date(), "actual": gmv[t], "forecast": f(train, 1)[0]})
roll = pd.DataFrame(rows)
roll["abs_pct_err"] = (roll.forecast - roll.actual).abs() / roll.actual * 100
roll.to_csv(OUT / "backtest_rolling.csv", index=False)

# ---- Backtest 2: the planned holdout. Train to Jun-2018 (end of Q2), forecast Jul + Aug ----
train_q2 = gmv.loc[:"2018-06-01"]
hold = gmv.loc["2018-07-01":"2018-08-01"]
hold_rows = [{"model": n, "month": m.date(), "actual": a, "forecast": f}
             for n, fn in MODELS.items() for m, a, f in zip(hold.index, hold, fn(train_q2, 2))]
holdout = pd.DataFrame(hold_rows)
holdout.to_csv(OUT / "backtest_holdout.csv", index=False)

score = pd.DataFrame({
    "rolling_mape_pct": roll.groupby("model").abs_pct_err.mean(),
    "holdout_mape_pct": holdout.groupby("model").apply(lambda d: mape(d.actual, d.forecast)),
    "holdout_bias_pct": holdout.groupby("model").apply(lambda d: (d.forecast.sum() / d.actual.sum() - 1) * 100),
}).round(1).sort_values("rolling_mape_pct")
best = score.index[0]

# ---- Q3-2018 target scenarios, set "at the start of Q3" (training data to Jun-2018) ----
base_months = MODELS[best](train_q2, 3)                       # Jul, Aug, Sep
base_q3 = float(base_months.sum())
stretch_q3 = base_q3 * (1 + score.loc[best, "rolling_mape_pct"] / 100)
q2_actual = float(gmv.loc["2018-04-01":"2018-06-01"].sum())
rule_q3 = q2_actual * (1 + RULE_UPLIFT)
jul_aug_actual = float(hold.sum())
base_jul_aug = float(base_months[:2].sum())

# Landing estimate for Q3 now that Jul-Aug are known: actuals + best model's Sep (refit on all 20 months)
sep_fc = float(MODELS[best](gmv, 1)[0])
landing_q3 = jul_aug_actual + sep_fc

# ---- Split the team target across SYNTHETIC AMs by their Q2-2018 share ----
am = pd.read_csv(OUT / "am_monthly_gmv.csv", parse_dates=["month_start"])
q2_am = am[am.month_start.between("2018-04-01", "2018-06-01")].groupby("am_id").gmv.sum()
ja_am = am[am.month_start.between("2018-07-01", "2018-08-01")].groupby("am_id").gmv.sum()
share = q2_am / q2_am.sum()
tgt = pd.DataFrame({
    "q2_2018_gmv": q2_am.round(2),
    "share_pct": (share * 100).round(1),
    "old_rule_target": (q2_am * (1 + RULE_UPLIFT)).round(2),
    "base_target": (share * base_q3).round(2),
    "stretch_target": (share * stretch_q3).round(2),
    "jul_aug_actual": ja_am.reindex(q2_am.index).fillna(0).round(2),
})
tgt["jul_aug_pace_vs_base_pct"] = (tgt.jul_aug_actual / (share * base_jul_aug) * 100).round(1)
tgt["is_synthetic"] = True
tgt.to_csv(OUT / "q3_2018_targets_by_am.csv")

# ---- Chart ----
fig, ax = plt.subplots(figsize=(10, 4.8))
ax.plot(gmv.index, gmv / 1e3, marker="o", color="black", label="Actual GMV")
q3_idx = pd.date_range("2018-07-01", periods=3, freq="MS")
for name, style in [(best, "-"), ("old_rule_+8%", "--"), ("seasonal_naive", ":")]:
    if name in MODELS:
        ax.plot(q3_idx, MODELS[name](train_q2, 3) / 1e3, style, marker=".", label=f"{name} (trained to Jun-18)")
ax.axvspan(pd.Timestamp("2018-06-16"), pd.Timestamp("2018-09-15"), color="grey", alpha=0.1)
ax.set_title("Monthly GMV and Q3-2018 forecasts (R$ thousands)")
ax.set_ylabel("R$ thousands"); ax.legend(fontsize=8); ax.grid(alpha=0.3)
fig.tight_layout()
(ROOT / "docs" / "img").mkdir(parents=True, exist_ok=True)
fig.savefig(ROOT / "docs" / "img" / "forecast.png", dpi=150)

# ---- Results to paste back ----
pd.set_option("display.width", 140)
print("== Backtest scores (lower = better) ==")
print(score.to_string())
print(f"\nBest model: {best}")
print("\n== Holdout Jul-Aug 2018 (trained to Jun) ==")
print(holdout.pivot(index="model", columns="month", values="forecast").round(0).assign(
      actual=" / ".join(f"{v:,.0f}" for v in hold)).to_string())
print("\n== Q3-2018 team scenarios ==")
print(f"Q2-2018 actual            {q2_actual:>14,.2f}")
print(f"Old rule (Q2 x 1.08)      {rule_q3:>14,.2f}")
print(f"Base  ({best})  {base_q3:>14,.2f}   months: " + ", ".join(f"{v:,.0f}" for v in base_months))
print(f"Stretch (base + MAPE)     {stretch_q3:>14,.2f}")
print(f"Jul-Aug actual {jul_aug_actual:,.2f} vs base Jul-Aug {base_jul_aug:,.2f} "
      f"({(jul_aug_actual / base_jul_aug - 1) * 100:+.1f}%)")
print(f"Q3 landing estimate (Jul-Aug actual + Sep fc {sep_fc:,.0f}) = {landing_q3:,.2f}")
print("\n== Targets by AM (SYNTHETIC) ==")
print(tgt.drop(columns="is_synthetic").to_string())
print(f"\nCheck: AM base targets sum {tgt.base_target.sum():,.2f} = team base {base_q3:,.2f}")
