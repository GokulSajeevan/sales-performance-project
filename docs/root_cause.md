# Root-cause findings (Day 5)

Source: `sql/10_root_cause.sql`. Windows: prior = Mar–May 2018, recent = Jun–Aug 2018.

## 1. The big accounts lost share to other sellers. Their categories didn't collapse.
| Group | Prior GMV | Recent GMV | Change | Orders prior → recent | AOV prior → recent |
|---|---|---|---|---|---|
| At-risk Tier A (211 accounts) | 1,423,947.50 | 607,084.93 | −57.4% | 9,314 → 4,295 (−53.9%) | 152.88 → 141.35 (−7.5%) |
| All other accounts | 1,543,568.29 | 1,983,084.97 | +28.5% | 11,757 → 14,605 (+24.2%) | 131.29 → 135.78 |

- The drop is mostly **volume** (orders halved), with a smaller price effect.
- Inside the same categories, other sellers grew. Examples:

| Category | At-risk sellers' share (prior → recent) | Other sellers' GMV change |
|---|---|---|
| watches_gifts | 64.7% → 38.5% | +41.3% |
| bed_bath_table | 60.7% → 38.3% | +37.9% |
| baby | 63.2% → 18.7% | +31.4% |

  Demand **moved** to other sellers. The exception is sports_leisure, where other sellers also fell (−7.0%), so that category also weakened overall.
- Service doesn't explain the recent drop. The at-risk group's late % improved from 10.4% to 2.7% and its reviews from 3.97 to 4.25.
- **Caveats:**
  - The "At risk" group is selected *because* it declined, so a drop is guaranteed by definition. The real finding is how large the shift was and where the volume went.
  - The data can't tell us *why* sellers lost share (pricing, stock-outs, leaving the platform). That needs AM conversations or CRM notes.
- **Business implication:** concentration risk. 43% of lifetime GMV sits in accounts that are fading, while growth now comes from many smaller sellers.

## 2. Late delivery destroys reviews
| Delivery | Orders | Avg review | % 1–2 star |
|---|---|---|---|
| On time | 89,182 | 4.29 | 9.2% |
| 1–3 days late | 1,851 | 3.29 | 32.1% |
| 4–7 days late | 1,748 | 2.10 | 67.7% |
| 8+ days late | 2,779 | 1.70 | 79.3% |

- The effect is steep: one week late turns most customers into 1–2 star reviewers. This is a correlation, but a very strong one, and it plausibly works in that direction.
- There were **two service crises**: Nov 2017 (12.4% late) and **Feb–Mar 2018 (14.1%, 19.0% late, average review 3.86 and 3.76)**. Normal months run at about 3–6%.
- **Caveat (right-censoring):** orders still in transit when the data ends have no delivery date, so they're left out of the late %. The June–August 2018 figures (1.2–6.2% late, 7.7–9.2 days) are probably too optimistic.

## 3. Black Friday strains operations
- 24 Nov 2017 (Fri): 1,166 orders and R$152,653.74 GMV, about 8× an average October day (147 orders).
- That month's late % jumped to 12.4% and reviews dipped to 3.95. The Nov-2017 seller cohort also had weaker retention (36.8% at month 6, against about 45% on average).
- **Implication:** plan logistics capacity for peaks, and give extra onboarding support to sellers who join for the peak.

## Recommendations (for the deck)
1. Give AMs a list of declining Tier-A accounts and contact them first. Find out why they lost share.
2. Treat on-time delivery as a sales KPI: lateness directly drives bad reviews.
3. Make peak-season logistics and seller onboarding part of the Q4 plan.
4. Set targets from a forecast, not "last quarter + X%" (Day 6).
