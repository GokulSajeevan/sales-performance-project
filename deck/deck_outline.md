# Business review deck: slide outline (Day 10)

Audience: sales leadership. File: `deck/olist_business_review.pptx`, built in PowerPoint by Gokul.
Rules for every slide:
- The title is the finding (an "action title"), not the topic.
- One picture per slide.
- A footer with the source. Put "SYNTHETIC" on every slide that shows AM, target or commission figures.

Images: `deck/img/`, taken from Power BI (Win+Shift+S) or copied from `docs/img/`.

---

### 1. Title
**Olist marketplace: sales & account performance review, Jan 2017 – Aug 2018**
Subtitle: Portfolio project by Gokul Sajeevan · Sales data: Olist (CC BY-NC-SA 4.0) · Account managers, targets and commission are SYNTHETIC

### 2. Executive summary
**Growth has stalled, revenue is concentrated in fading accounts, and targets are set the wrong way**
- **Growth plateaued.** Jan–Aug GMV is +138.3% vs 2017, but quarter-on-quarter growth slowed from 75.5% to 3.1%. Monthly GMV has been ~R$0.85–1.0M since Jan 2018.
- **Concentration risk.** 211 at-risk Tier-A accounts hold R$5.21M of lifetime GMV. They are losing share to other sellers.
- **Targets misfire.** "Last quarter + X%" overshot Q3 by 19%. A backtested forecast matched Jul–Aug at 100.0%.
- **Asks:** (1) AMs call the at-risk list, (2) on-time delivery becomes a sales KPI, (3) targets come from the forecast.

### 3. Growth
**Growth came from more sellers, not bigger orders, and it has levelled off**
Image: Power BI page 1, the monthly GMV + active sellers chart.
- Active sellers: 226 → 1,266 (Jan–Aug 2017 vs 2018). AOV flat at ~R$136.
- QoQ GMV growth: 75.5% → 30.7% → 43.1% → 14.9% → 3.1%.
- Nov 2017 was +52.1% MoM (Black Friday).
Footer: valid orders only (97,905; canceled/unavailable and out-of-window excluded).

### 4. Account concentration
**18% of accounts make 80% of GMV, and 450 at-risk accounts hold 43% of it**
Image: Power BI page 2, filtered to At risk (or the health table).
- Tier A: 537 accounts = 80% of GMV.
- At risk: 450 accounts, R$5.77M lifetime GMV, 7 of the top 10 accounts.
- They are flagged because sales fell 33–92%, not because of reviews or delivery.

### 5. Root cause 1
**The big accounts lost share to other sellers; demand didn't disappear**
Image: a simple table or bar chart.
- At-risk Tier A: GMV −57.4% (Mar–May → Jun–Aug 2018), orders −53.9%.
- All other accounts: +28.5%.
- Example: watches_gifts. At-risk share fell from 64.7% to 38.5%, while other sellers grew +41.3%.
- Caveat: the group is selected for decline. The *why* needs AM conversations.

### 6. Root cause 2
**8+ days late turns most customers into 1–2-star reviewers**
Image: Power BI page 5, the review-by-delivery-bucket chart.
- On time: 4.29 stars (9.2% give 1–2 stars). 8+ days late: 1.70 stars (79.3%).
- Service crises: Nov 2017 12.4% late; Feb–Mar 2018 14.1% and 19.0% late (normal is 3–6%).

### 7. Retention
**4 in 10 new sellers don't sell again in their second month**
Image: Power BI page 4, the retention curve or the heatmap.
- Pooled retention: M1 58.8%, M3 53.6%, M6 45.3%, M12 37.0%.
- Black Friday joiners leave faster: the Nov-2017 cohort is at 36.8% at M6, vs ~45%.
- Only 3.03% of customers ordered twice.

### 8. Targets & commission (SYNTHETIC)
**"Last quarter + X%" paid windfalls in 2017 and squeezed the team in 2018**
Image: Power BI page 3, the attainment-by-quarter line with the 100% line.
- Team attainment: 151.1% → 116.3% → 127.5% → 105.3% → 94.5% (2018Q2: 3 of 10 AMs hit).
- Payout as % of GMV fell from 15.9% to 5.2%. Total paid R$888,853.00 (commission 772,553.00 + bonus 116,300).
- Excel model rebuilt from 111,752 item rows: 0 of 50 rows differ from SQL.

### 9. Forecast & Q3 targets
**A simple, backtested forecast would have set fair Q3 targets**
Image: `docs/img/forecast.png`.
- Backtest, average error (MAPE): naive 8.8% (best), old rule 11.3%, ETS 13.5%, trend 14.4%, seasonal naive 57.7%.
- Q3-2018 team target: base R$2,589,796.59, stretch R$2,817,698.69. The old rule gave R$3,077,708.68.
- Jul–Aug actual = 100.0% of base vs 84.2% of the old rule. That gap is a target error, not a performance problem.
- Caveat: 20 months of data. Q4 needs a Black Friday adjustment.

### 10. Recommendations & how it runs
**Four actions, already wired into the tools AMs use**
1. Call the at-risk Tier-A list. It's a HubSpot saved view of 211 accounts.
2. Make on-time delivery a sales KPI, and plan peak logistics and onboarding before Q4.
3. Fix month-1 seller onboarding, and keep the R$100 activation bonus (SYNTHETIC).
4. Set targets from the forecast (base = 100% payout, stretch = accelerator) and re-forecast monthly.
- How it runs: a Power Automate weekly KPI pack; a Python fact sheet with an AI-written summary and a number check; a 5-page Power BI dashboard.

### Appendix A. Data & methods
- Data: Olist public dataset, 9 tables. Window Jan 2017 – Aug 2018; 97,905 valid orders; GMV R$13,449,529.68.
- 24 data-quality checks. Every exclusion is logged in `audit.excluded_rows`, and raw = valid + excluded (diff 0.00).
- Reconciliation: Power BI 21/21 figures match SQL; the Excel commission model has 0/50 rows different.
- Tools: PostgreSQL, Python (pandas, statsmodels), Excel, Power BI, Power Automate Desktop, HubSpot free CRM, Claude.

---
## Speaker-note tips
- Open each slide by reading the title aloud: it is the point.
- Say "synthetic" out loud whenever you show AM or commission numbers.
- Have the caveats ready, but don't lead with them.
