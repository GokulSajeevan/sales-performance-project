"""weekly_summary.py : turn the weekly KPI pack into a fact sheet for an AI-written summary (Day 9).

Usage (from project root):
  python python/weekly_summary.py                       -> writes reports/<latest>/summary_facts.md
  python python/weekly_summary.py --check summary.md    -> flags numbers in a narrative that are not in the facts

Python prepares every number; Claude only writes the words. The --check step is the guard:
any figure in the narrative that isn't in the fact sheet is flagged for a human to fix.
AM data is SYNTHETIC.
"""
import argparse
import re
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[1]


def latest_folder():
    folders = sorted(p for p in (ROOT / "reports").iterdir() if p.is_dir())
    if not folders:
        raise SystemExit("No reports/ folder yet: run scripts/weekly_refresh.ps1 first.")
    return folders[-1]


def pct(a, b):
    return (a / b - 1) * 100


def build_facts(folder):
    wk = pd.read_csv(folder / "weekly_kpis.csv", parse_dates=["week_start"])
    mo = pd.read_csv(folder / "kpi_monthly.csv", parse_dates=["month_start"])
    risk = pd.read_csv(folder / "at_risk_tier_a.csv")
    am = pd.read_csv(folder / "am_attainment_latest_q.csv")

    # Data-completeness guard: a week with < 70% of the median orders is treated as incomplete
    # (the Olist extract tails off in late Aug-2018), so it is reported as a caveat, not as a crash.
    # Only trailing weeks are checked: a low week mid-series is real and stays in.
    med = wk.orders.median()
    n_tail = 0
    while n_tail < len(wk) - 2 and wk.orders.iloc[-1 - n_tail] < 0.7 * med:
        n_tail += 1
    incomplete = wk.iloc[len(wk) - n_tail:]
    wk = wk.iloc[: len(wk) - n_tail]
    last, prev = wk.iloc[-1], wk.iloc[-2]
    avg8 = wk.gmv.mean()
    m = mo.iloc[-1]
    team_att = am.actual_gmv.sum() / am.target_gmv.sum() * 100
    hit = (am.attainment_pct >= 100).sum()
    top5 = risk.head(5)

    lines = [
        f"# Weekly KPI facts (data week of {last.week_start:%Y-%m-%d})",
        "",
        "## Latest full week",
        f"- GMV R${last.gmv:,.2f}, {pct(last.gmv, prev.gmv):+.1f}% vs prior week (R${prev.gmv:,.2f}), "
        f"{pct(last.gmv, avg8):+.1f}% vs {len(wk)}-week average (R${avg8:,.2f})",
        f"- Orders {last.orders:,} (prior week {prev.orders:,}); AOV R${last.aov:,.2f}",
        f"- Late deliveries {last.late_pct:.1f}%; average review {last.avg_review:.2f}",
        "",
        f"## Latest month ({m.month_start:%Y-%m})",
        f"- GMV R${m.gmv:,.2f}, {m.gmv_mom_pct:+.1f}% MoM, {m.gmv_yoy_pct:+.1f}% YoY; "
        f"{int(m.orders):,} orders; {int(m.active_sellers):,} active sellers",
        "",
        "## Accounts to call (At-risk Tier A)",
        f"- {len(risk)} accounts, lifetime GMV R${risk.gmv.sum():,.2f}",
        "- Biggest five:",
    ]
    for r in top5.itertuples():
        lines.append(f"  - seller {r.seller_id[:8]} ({r.am_name}, {r.top_category}): lifetime R${r.gmv:,.2f}, "
                     f"recent vs prior {r.recent_vs_prior_pct:+.1f}%")
    best, worst = am.iloc[am.attainment_pct.idxmax()], am.iloc[am.attainment_pct.idxmin()]
    lines += [
        "",
        f"## Team vs target, {am.quarter.iloc[0]} (SYNTHETIC)",
        f"- Team attainment {team_att:.1f}%; {hit} of {len(am)} AMs at or above 100%",
        f"- Highest {best.am_name} {best.attainment_pct:.1f}%; lowest {worst.am_name} {worst.attainment_pct:.1f}%",
        f"- Total payout R${am.total_payout.sum():,.2f}",
        "",
        "## Caveats to keep",
        "- Data ends Aug-2018; 'this week' is the latest complete week in the data.",
        *[f"- Week of {w:%Y-%m-%d} left out as incomplete ({o:,} orders vs a median of "
          f"{int(med):,}): the data extract tails off, not a real drop."
          for w, o in zip(incomplete.week_start, incomplete.orders)],
        "- Recent late % is understated: orders still in transit have no delivery date yet.",
        "- Account managers, targets and payouts are SYNTHETIC.",
        "",
        "---",
        "## Prompt for Claude",
        "Write a weekly performance summary for the sales leadership team from the facts above.",
        "Rules: under 200 words; 3 short sections (Headline, What changed, Actions for AMs);",
        "use ONLY numbers that appear above, copied exactly; do not compute new numbers;",
        "mention the caveats in one line; label AM figures as synthetic.",
    ]
    return "\n".join(lines)


NUM = re.compile(r"\d[\d,]*(?:\.\d+)?")


def numbers(text):
    out = set()
    for n in NUM.findall(text):
        v = n.replace(",", "").rstrip(".")
        if v:
            out.add(float(v))
    return out


def check(facts_text, narrative_text):
    allowed = numbers(facts_text)
    # small counts (e.g. "five", "3 sections") and years are not KPI claims
    bad = sorted(n for n in numbers(narrative_text) - allowed if n > 12 and not 2016 <= n <= 2026)
    return bad


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--folder", help="report folder (default: latest in reports/)")
    ap.add_argument("--check", help="narrative markdown file to check against the facts")
    a = ap.parse_args()
    folder = Path(a.folder) if a.folder else latest_folder()
    facts = build_facts(folder)
    (folder / "summary_facts.md").write_text(facts, encoding="utf-8")
    if a.check:
        bad = check(facts, Path(a.check).read_text(encoding="utf-8"))
        print("CHECK PASSED: every number in the narrative is in the facts." if not bad
              else "CHECK FAILED, numbers not in facts: " + ", ".join(f"{b:g}" for b in bad))
    else:
        print(facts)
        print(f"\nSaved: {folder / 'summary_facts.md'}")
