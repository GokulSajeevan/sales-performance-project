"""
make_synthetic.py  --  SYNTHETIC sales-org data for the Olist project.

Everything this script creates is SIMULATED. Olist has no account managers,
territories, targets or commission plan; we invent them so we can practise
sales-performance reporting on real transactions.

Outputs (data/synthetic/):
  account_managers.csv   10 fictional AMs and their territory
  seller_assignment.csv  every seller -> one AM (static book of accounts)
  am_quarter_uplift.csv  target growth % per AM per quarter

Target rule (applied later in SQL):
  target_gmv(AM, Q) = actual_gmv(AM, Q-1) * (1 + uplift_pct(AM, Q))

Reproducible: fixed seed, sellers sorted before random assignment.
"""
from pathlib import Path

import numpy as np
import pandas as pd

SEED = 42
ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "data" / "raw" / "olist_sellers_dataset.csv"
OUT = ROOT / "data" / "synthetic"

# Territories by Brazilian seller state
TERRITORY = {"SP": "Sao Paulo"}
TERRITORY.update({s: "South" for s in ["PR", "SC", "RS"]})
TERRITORY.update({s: "Southeast (ex-SP)" for s in ["MG", "RJ", "ES"]})
# every other state -> "North/Northeast/Centre-West"

# 10 fictional AMs. Sao Paulo holds most sellers, so it gets 5 AMs.
AMS = [
    ("AM01", "Ana", "Sao Paulo"), ("AM02", "Bruno", "Sao Paulo"),
    ("AM03", "Carla", "Sao Paulo"), ("AM04", "Diego", "Sao Paulo"),
    ("AM05", "Elisa", "Sao Paulo"), ("AM06", "Felipe", "South"),
    ("AM07", "Gabriela", "South"), ("AM08", "Henrique", "Southeast (ex-SP)"),
    ("AM09", "Isabela", "Southeast (ex-SP)"), ("AM10", "Joao", "North/Northeast/Centre-West"),
]

# Company plan: target growth vs. prior quarter (assumption, documented).
# 2017Q1 has no prior quarter in the window; 2018Q3 is set by the Day 6 forecast.
COMPANY_PLAN = {"2017Q2": 0.15, "2017Q3": 0.12, "2017Q4": 0.12,
                "2018Q1": 0.10, "2018Q2": 0.08}


def main() -> None:
    rng = np.random.default_rng(SEED)
    OUT.mkdir(parents=True, exist_ok=True)

    ams = pd.DataFrame(AMS, columns=["am_id", "am_name", "territory"])
    ams["is_synthetic"] = True

    sellers = pd.read_csv(RAW, dtype=str).sort_values("seller_id").reset_index(drop=True)
    sellers["territory"] = sellers["seller_state"].map(TERRITORY).fillna("North/Northeast/Centre-West")

    # Random assignment within territory (uniform by seller count)
    parts = []
    for terr, grp in sellers.groupby("territory", sort=True):
        options = ams.loc[ams["territory"] == terr, "am_id"].to_numpy()
        grp = grp.copy()
        grp["am_id"] = rng.choice(options, size=len(grp))
        parts.append(grp)
    assign = pd.concat(parts)[["seller_id", "seller_state", "territory", "am_id"]].sort_values("seller_id")
    assign["is_synthetic"] = True

    # Uplift = company plan + AM-specific adjustment (normal, sd 3pp, clipped +/-5pp, rounded to 0.5pp)
    rows = []
    for q, base in COMPANY_PLAN.items():
        for am in ams["am_id"]:
            adj = float(np.clip(rng.normal(0, 0.03), -0.05, 0.05))
            rows.append((am, q, round((base + adj) * 200) / 200))
    uplift = pd.DataFrame(rows, columns=["am_id", "quarter", "uplift_pct"])
    uplift["is_synthetic"] = True

    ams.to_csv(OUT / "account_managers.csv", index=False)
    assign.to_csv(OUT / "seller_assignment.csv", index=False)
    uplift.to_csv(OUT / "am_quarter_uplift.csv", index=False)

    # Sanity output to paste back
    print(f"Sellers assigned: {len(assign)} (unique: {assign.seller_id.nunique()})")
    print("\nSellers per territory / AM:")
    print(assign.groupby(["territory", "am_id"]).size().to_string())
    print("\nUplift % by quarter (min / mean / max across AMs):")
    print(uplift.groupby("quarter")["uplift_pct"].agg(["min", "mean", "max"]).round(3).to_string())


if __name__ == "__main__":
    main()
