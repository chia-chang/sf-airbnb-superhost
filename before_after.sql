-- Causal check (DuckDB): did gaining the Superhost badge make listings do better?
-- Uses all 3 snapshots (Mar / Jun / Sep) to compare listings that gained the badge
-- vs similar ones that didn't, before and after. (analysis.sql only uses Sep.)
-- Short answer: no extra jump, and the comparison isn't clean anyway because
-- the two groups were already on different trends before the badge.

-- Step 0: stack the 3 snapshots (Mar / Jun / Sep) into one table (run this first)
-- Same listing, same row: price, revenue, nights and Superhost status for each month.
CREATE OR REPLACE VIEW mar AS
SELECT
    id,
    host_is_superhost AS superhost_mar,
    neighbourhood_cleansed AS nb,
    CAST(REPLACE(REPLACE(price, '$', ''), ',', '') AS DOUBLE) AS price_mar,
    estimated_revenue_l365d AS revenue_mar,
    estimated_occupancy_l365d AS nights_mar
FROM read_csv('data/listings_2026-03-16.csv', header = true, ignore_errors = true);

CREATE OR REPLACE VIEW jun AS
SELECT
    id,
    host_is_superhost AS superhost_jun,
    CAST(REPLACE(REPLACE(price, '$', ''), ',', '') AS DOUBLE) AS price_jun,
    estimated_revenue_l365d AS revenue_jun,
    estimated_occupancy_l365d AS nights_jun
FROM read_csv('data/listings_2026-06-14.csv', header = true, ignore_errors = true);

CREATE OR REPLACE VIEW sep AS
SELECT
    id,
    host_is_superhost AS superhost_sep,
    number_of_reviews_ltm AS reviews_ltm_sep,
    CAST(REPLACE(REPLACE(price, '$', ''), ',', '') AS DOUBLE) AS price_sep,
    estimated_revenue_l365d AS revenue_sep,
    estimated_occupancy_l365d AS nights_sep
FROM read_csv('data/listings_2026-09-14.csv', header = true, ignore_errors = true);

-- panel: 1-bedroom entire homes, priced in all 3 snapshots, active in Sep
-- (same cut as Step 5 in analysis.sql).
CREATE OR REPLACE VIEW panel AS
SELECT
    s.id,
    m.nb,
    m.superhost_mar, j.superhost_jun, s.superhost_sep,
    m.price_mar, j.price_jun, s.price_sep,
    m.revenue_mar, j.revenue_jun, s.revenue_sep,
    m.nights_mar, j.nights_jun, s.nights_sep,
    CASE
        WHEN m.superhost_mar = 'f' AND j.superhost_jun = 'f' AND s.superhost_sep = 't' THEN 'treated'
        WHEN m.superhost_mar = 'f' AND j.superhost_jun = 'f' AND s.superhost_sep = 'f' THEN 'control'
        ELSE 'other'
    END AS grp
FROM read_csv('data/listings_2026-09-14.csv', header = true, ignore_errors = true) AS raw
JOIN mar AS m USING (id)
JOIN jun AS j USING (id)
JOIN sep AS s USING (id)
WHERE raw.room_type = 'Entire home/apt'
  AND raw.bedrooms = 1
  AND m.price_mar IS NOT NULL
  AND j.price_jun IS NOT NULL
  AND s.price_sep IS NOT NULL
  AND s.reviews_ltm_sep > 0;

-- Step 1: groups
-- treated = gained the badge Jun -> Sep (51). control = never Superhost (181).
-- other = everyone else (634), ignored from here on.
SELECT grp, COUNT(*) AS n_listings
FROM panel
GROUP BY grp
ORDER BY grp;

-- Step 2: pre-trend check, no matching
-- pre = Mar -> Jun, post = Jun -> Sep (badge is gained in post).
-- Treated were already rising faster before the badge:
-- revenue +$6,650 vs +$2,948, nights +11 vs 0.
SELECT
    grp,
    COUNT(*) AS n,
    MEDIAN(price_jun - price_mar) AS pre_price_change,
    MEDIAN(price_sep - price_jun) AS post_price_change,
    MEDIAN(revenue_jun - revenue_mar) AS pre_revenue_change,
    MEDIAN(revenue_sep - revenue_jun) AS post_revenue_change,
    MEDIAN(nights_jun - nights_mar) AS pre_nights_change,
    MEDIAN(nights_sep - nights_jun) AS post_nights_change
FROM panel
WHERE grp IN ('treated', 'control')
GROUP BY grp
ORDER BY grp;

-- Step 3: matching: same neighbourhood, Jun price within $50, closest wins.
-- A control can be reused. 42 pairs; 9 treated listings had no match.
CREATE OR REPLACE VIEW matched_pairs AS
SELECT treated_id, control_id, price_diff
FROM (
    SELECT
        t.id AS treated_id,
        c.id AS control_id,
        ABS(c.price_jun - t.price_jun) AS price_diff,
        ROW_NUMBER() OVER (
            PARTITION BY t.id
            ORDER BY ABS(c.price_jun - t.price_jun), c.id
        ) AS rn
    FROM panel AS t
    JOIN panel AS c
      ON c.grp = 'control'
     AND c.nb = t.nb
     AND ABS(c.price_jun - t.price_jun) <= 50
    WHERE t.grp = 'treated'
)
WHERE rn = 1;

SELECT COUNT(*) AS n_pairs FROM matched_pairs;

-- Step 4: diff-in-diff on the matched pairs
-- DiD = post gap (treated - control) minus pre gap. A badge effect would make the post gap bigger.
-- Result: price -$8.67, revenue +$2,684, nights +16.5. No clean jump.
-- Pre gap is already big (revenue +$5,429 vs +$318), so the assumption fails
-- and these aren't a badge effect. Only ~40 pairs, so they swing with the matching rule.
SELECT
    'price' AS outcome,
    MEDIAN(CASE WHEN grp = 'treated' THEN price_jun - price_mar END) AS pre_treated,
    MEDIAN(CASE WHEN grp = 'control' THEN price_jun - price_mar END) AS pre_control,
    MEDIAN(CASE WHEN grp = 'treated' THEN price_sep - price_jun END) AS post_treated,
    MEDIAN(CASE WHEN grp = 'control' THEN price_sep - price_jun END) AS post_control
FROM (
    SELECT p.*, 'treated' AS grp FROM panel p JOIN matched_pairs mp ON mp.treated_id = p.id
    UNION ALL
    SELECT p.*, 'control' AS grp FROM panel p JOIN matched_pairs mp ON mp.control_id = p.id
)
UNION ALL
SELECT
    'revenue',
    MEDIAN(CASE WHEN grp = 'treated' THEN revenue_jun - revenue_mar END),
    MEDIAN(CASE WHEN grp = 'control' THEN revenue_jun - revenue_mar END),
    MEDIAN(CASE WHEN grp = 'treated' THEN revenue_sep - revenue_jun END),
    MEDIAN(CASE WHEN grp = 'control' THEN revenue_sep - revenue_jun END)
FROM (
    SELECT p.*, 'treated' AS grp FROM panel p JOIN matched_pairs mp ON mp.treated_id = p.id
    UNION ALL
    SELECT p.*, 'control' AS grp FROM panel p JOIN matched_pairs mp ON mp.control_id = p.id
)
UNION ALL
SELECT
    'nights',
    MEDIAN(CASE WHEN grp = 'treated' THEN nights_jun - nights_mar END),
    MEDIAN(CASE WHEN grp = 'control' THEN nights_jun - nights_mar END),
    MEDIAN(CASE WHEN grp = 'treated' THEN nights_sep - nights_jun END),
    MEDIAN(CASE WHEN grp = 'control' THEN nights_sep - nights_jun END)
FROM (
    SELECT p.*, 'treated' AS grp FROM panel p JOIN matched_pairs mp ON mp.treated_id = p.id
    UNION ALL
    SELECT p.*, 'control' AS grp FROM panel p JOIN matched_pairs mp ON mp.control_id = p.id
);
