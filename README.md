# Should Airbnb keep promoting the Superhost badge?

Airbnb created Superhost as a trust signal. If I were an analyst on the host team, the questions would be: **should Airbnb keep promoting the badge as a way for hosts to earn more, and should it worry that hosts with 6+ listings earn far less per listing?** There is no real stakeholder here. I framed it as if there were, using public data.

**Data**: [Inside Airbnb, San Francisco](https://insideairbnb.com/get-the-data/), snapshots Mar / Jun / Sep 2026  
**Tools**: SQL (DuckDB)

## Short answer

- **Don't sell the badge as a revenue tool yet.** Among comparable listings (active 1-bedroom entire homes), Superhost listings earn about twice as much ($49,103 vs. $25,307 a year, est.). But hosts who later gained the badge were already growing faster *before* they got it, so most of that gap is who gets the badge, not what the badge does.
- **To actually know, run a test.** A randomised experiment, or follow hosts who gain the badge for a full 12 months.
- **Host scale is the bigger gap.** In the same slice, single-listing hosts earn a median $48,940 per listing, 2–5 listings $32,640, 6+ listings $15,686. It comes from nights booked, not price. This shows a pattern, not a cause.

## Overview

I split "does the badge work" into three parts: price (do guests pay more?), nights booked (does it get booked more often?), and revenue (does the host actually earn more?).

## My read on this

A snapshot comparison alone cannot answer this. Superhost is not given out at random, a host needs a 4.8+ rating, a 90%+ response rate within 24 hours, under 1% cancellations, and at least 10 stays in the last 12 months. So the hosts who have the badge are already the active, highly rated ones. If I only compare Superhost vs. not, I am mostly comparing two different kinds of hosts.

That is why I did it in three steps: compare fairly in one snapshot, follow the same hosts over time, then match hosts who gained the badge against similar hosts who did not.

## What I did

- Cleaned the price formatting (stored as text like `$195.50`), and treated blank price as missing, never $0. 1714 listings have no price.
- Used medians, not means. The mean price is $462, the median is $267, the max is $99,999.
- Compared within room type first, then only active listings, then only active 1-bedroom entire homes, the strictest cut, so the two groups are actually comparable.
- Followed the same hosts across three snapshots (Mar 16, Jun 14, Sep 14, 2026) to see what changed when they gained the badge.
- Matched hosts who gained the badge Jun→Sep against similar hosts who stayed non-Superhost, on neighbourhood and Jun price within $50.

## Key findings

<p align="center">
  <img src="main_chart.png" width="780"/>
</p>

Active 1-bedroom entire homes only (Superhost 689, not Superhost 319):

| | Superhost | Not Superhost |
|---|---|---|
| Median price | $244 | $221 |
| Median nights booked, last 12 months (est.) | 240 | 120 |
| Median revenue, last 12 months (est.) | $49,103 | $25,307 |

- On price, the premium is small: about 11% higher once you compare like with like. Across all priced listings, Superhost even looks cheaper ($256 vs. $283), because the mix is different: 66% of Superhost listings are entire homes, vs. 54% of the others.
- On nights and revenue, Superhost listings are about twice as high. The gap is real, but it is not proof the badge caused it.

## The before-after check

This is the part that changed my mind.

I took hosts who were not Superhost in Mar and Jun, and became Superhost in Sep (51 listings), and matched them 1:1 with hosts who stayed non-Superhost in all three snapshots (181 listings), on neighbourhood and Jun price. 42 pairs.

The matched hosts who gained the badge were already rising faster *before* gaining it: in Mar→Jun, their revenue rose $5,429 (median change) vs. $318 for the controls, and their nights rose 11 vs. 0. After gaining the badge, in Jun→Sep, the gap did not get bigger in a clean way. 

The diff-in-diff — post gap minus pre gap — is -$8.67 on price, +$2,684 on revenue, +16.5 nights, with only about 40 pairs. I do not trust the revenue number as an effect size; it moves by thousands of dollars if I change the matching rule.

My read: the snapshot premium is mostly selection. The hosts about to gain the badge were already on an upward track. With three snapshots and a 3-month window, I cannot call it a null effect either — revenue and nights are 12-month rolling estimates, so three months can barely move them.

## Host scale

The bigger gap in the same data is not the badge, it is how many listings a host runs. Same strictest cut, active 1-bedroom entire homes:

| Listings per host | n | Median revenue | Median nights |
|---|---|---|---|
| 1 | 604 | $48,940 | 240 |
| 2–5 | 261 | $32,640 | 180 |
| 6+ | 143 | $15,686 | 60 |

The driver is occupancy, not price. 61% of entire homes from 6+ hosts had no reviews in the last 12 months, vs. 27% for single-listing hosts. Do not quote the 6+ price in this cut ($279) — n is 143 and one $5,868 listing pulls it around.

## Recommendations

- The snapshot gap cannot be proof to sell the badge as a revenue tool. Saying "promoting Superhost will double revenue" would be misleading.
- If Airbnb really wants to know whether the badge works, run a real test — a randomised experiment, or track gained hosts over a full 12 months so the rolling estimates can actually move.
- For hosts, staying active matters more than chasing the badge. The largest gap here is active vs. inactive, and single-listing vs. 6+ listings.

## What this does not prove

- Superhost is not randomly assigned, and hosts choose how many listings to run. Nothing here shows that adding listings *causes* a listing to earn less.
- Revenue and nights are Inside Airbnb estimates from reviews, not host bookkeeping. Listings with no reviews in the last 12 months are estimated at 0, which is why the all-listings comparison ($46,970 vs. $8,504 for entire homes) overstates the gap.
- No conversion data — I cannot see whether guests who view a Superhost listing are more likely to book it.

## How to run it

The three snapshots are in `data/`.

1. Open `analysis.sql` in VS Code with the DuckDB extension (DuckDB by Charlie Jonas). Put your cursor in a step and press Cmd+Enter. Run Step 0 first, every time you reopen VS Code, then Steps 1–6.
2. Open `before_after.sql` the same way, Steps 0–4.
3. `explore.ipynb` is just EDA notes. The numbers that count are in the SQL files.

## Files

- `analysis.sql` — main analysis: cleaning, fair comparison, strictest slice, host scale
- `before_after.sql` — matched before-after check for hosts who gained Superhost Jun→Sep
- `explore.ipynb` — EDA
- `main_chart.png` — main chart, active 1-bedroom entire homes
- `eda_chart.png` — EDA chart, shown in `explore.ipynb`
