# Commission & Bonus Plan (SYNTHETIC)

> Simulated plan for portfolio practice. Olist has no account managers or commission plan.
> Parameters live in `synthetic.comp_plan` so SQL and Excel use the same numbers.

## Who and when
- 10 account managers (AMs), paid quarterly, for 2017Q2–2018Q2 (5 quarters).
- 2017Q1 has no prior quarter for a target. 2018Q3 has only 2 months of data, so its target is set by the Day 6 forecast and no commission is paid on it.

## Target
`target(AM, Q) = actual GMV(AM, Q-1) × (1 + uplift%(AM, Q))`, where the uplift is the company plan plus a small AM adjustment (`data/synthetic/am_quarter_uplift.csv`).

## 1. Commission (on attainment)
`attainment = actual GMV ÷ target GMV`

Each AM has a **target incentive of R$12,000 per quarter**: the pay for hitting exactly 100%.

| Attainment | Payout % of target incentive |
|---|---|
| below 70% | 0% (threshold) |
| 70% to 100% | rises linearly from 50% to 100% |
| above 100% | 100% + 2 × (attainment − 100%) (accelerator) |
| cap | 200% (reached at 150% attainment) |

`commission = ROUND(12,000 × payout%, 2)`

Why this shape:
- **Paying on attainment instead of raw GMV** makes it fair across unequal books (Joao's book is R$0.66M, Carla's R$1.93M).
- **The 70% threshold** means no pay for a quarter that is far below plan.
- **The accelerator** rewards overperformance, and the **cap** limits cost if a target turns out to be set too low.

## 2. Activation bonus
**R$100 per new account** (first sale in the quarter) that sells again in the following calendar month.

Why: retention analysis shows that 41% of new sellers don't sell in month 1, so onboarding is where an AM adds the most value.

## Worked example
Target R$300,000, actual R$270,000 → attainment 90% → payout = 50% + (90−70)/30 × 50% = 83.33% → commission R$10,000.00.
