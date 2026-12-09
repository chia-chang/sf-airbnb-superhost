-- Main analysis (DuckDB): do Superhost listings look better, and does host scale matter?
-- Uses only the Sep 14 snapshot (7,405 listings), so it shows how big the gap is,
-- not what caused it. For that, see before_after.sql (Mar / Jun / Sep snapshots).

-- Step 0: load the csv and turn price ("$195.50") into a number, blank = missing (run this first)
CREATE OR REPLACE VIEW listings AS
SELECT
    *,
    CAST(REPLACE(REPLACE(price, '$', ''), ',', '') AS DOUBLE) AS price_num
FROM read_csv('data/listings_2026-09-14.csv', header = true, ignore_errors = true);

-- Step 1: group sizes. Superhost 3,352 listings, not Superhost 4,053.
SELECT host_is_superhost,
    COUNT(*) AS n_listings,
    COUNT(DISTINCT host_id) AS n_hosts
FROM listings
GROUP BY host_is_superhost;

-- Step 2: how many listings have no price (blank price is missing, never $0)
SELECT host_is_superhost,
    COUNT(*) AS n_listings,
    COUNT(price_num) AS n_priced,
    COUNT(*) - COUNT(price_num) AS n_unpriced
FROM listings
GROUP BY host_is_superhost;

-- Step 3: fair comparison, median price within each room type
-- Entire home: $300 vs $296 (Superhost vs not). Private room: $170 vs $213.
SELECT host_is_superhost, room_type,
    COUNT(price_num) AS n_priced,
    MEDIAN(price_num) AS median_price
FROM listings
GROUP BY host_is_superhost, room_type
ORDER BY room_type, host_is_superhost;

-- Step 3b: same thing, but only 1-bedroom entire homes
SELECT host_is_superhost,
    COUNT(price_num) AS n_priced,
    MEDIAN(price_num) AS median_price
FROM listings
WHERE room_type = 'Entire home/apt' AND bedrooms = 1
GROUP BY host_is_superhost;

-- Step 4: active listings only (had a review in the last 12 months),
-- price + revenue + nights side by side
SELECT host_is_superhost, room_type,
    COUNT(*) AS n_active,
    MEDIAN(price_num) AS median_price,
    MEDIAN(estimated_revenue_l365d) AS median_revenue,
    MEDIAN(estimated_occupancy_l365d) AS median_nights
FROM listings
WHERE number_of_reviews_ltm > 0
GROUP BY host_is_superhost, room_type
ORDER BY room_type, host_is_superhost;

-- Step 5: robustness check — active 1-bedroom entire homes, priced only
-- Priced only so all three medians use the same listings. Unpriced ones
-- have occupancy estimated as 0, which drags the median nights down (240 -> 220).
SELECT host_is_superhost,
    COUNT(price_num) AS n_priced,
    MEDIAN(price_num) AS median_price,
    MEDIAN(estimated_revenue_l365d) AS median_revenue,
    MEDIAN(estimated_occupancy_l365d) AS median_nights
FROM listings
WHERE room_type = 'Entire home/apt'
  AND bedrooms = 1
  AND number_of_reviews_ltm > 0
  AND price_num IS NOT NULL
GROUP BY host_is_superhost;

-- Step 6: do hosts with more listings earn more per listing?
-- Scale = calculated_host_listings_count, bucketed into 1 / 2-5 / 6+.
-- Don't use host_listings_count, the values look broken (mean 261, max 5,712).
-- Same method as Steps 3-5: active + priced only, medians not means.
-- (Checked against pandas on 2026-12-09, numbers match.)

-- Step 6a: how big is each group
SELECT
  CASE
    WHEN calculated_host_listings_count = 1 THEN '1'
    WHEN calculated_host_listings_count BETWEEN 2 AND 5 THEN '2-5'
    ELSE '6+'
  END AS scale,
  COUNT(*) AS n_listings,
  COUNT(DISTINCT host_id) AS n_hosts
FROM listings
GROUP BY scale
ORDER BY scale;

-- Step 6b: active + priced, by room type
SELECT
  room_type,
  CASE
    WHEN calculated_host_listings_count = 1 THEN '1'
    WHEN calculated_host_listings_count BETWEEN 2 AND 5 THEN '2-5'
    ELSE '6+'
  END AS scale,
  COUNT(*) AS n,
  MEDIAN(price_num) AS median_price,
  MEDIAN(estimated_revenue_l365d) AS median_revenue,
  MEDIAN(estimated_occupancy_l365d) AS median_nights
FROM listings
WHERE number_of_reviews_ltm > 0
  AND price_num IS NOT NULL
GROUP BY room_type, scale
ORDER BY room_type, scale;

-- Step 6c: strictest cut — active, priced, 1-bedroom entire homes (same as Step 5)
-- Result (price / revenue / nights):
--   1 listing: $244 / $48,940 / 240 (n=604)
--   2-5:       $208 / $32,640 / 180 (n=261)
--   6+:        $279* / $15,686 / 60 (n=143)
-- *Don't quote the $279: small n, IQR $180-$350, and one $5,868 outlier.
-- The real finding is revenue and nights dropping as scale goes up, not price.
SELECT
  CASE
    WHEN calculated_host_listings_count = 1 THEN '1'
    WHEN calculated_host_listings_count BETWEEN 2 AND 5 THEN '2-5'
    ELSE '6+'
  END AS scale,
  COUNT(*) AS n,
  MEDIAN(price_num) AS median_price,
  MEDIAN(estimated_revenue_l365d) AS median_revenue,
  MEDIAN(estimated_occupancy_l365d) AS median_nights
FROM listings
WHERE number_of_reviews_ltm > 0
  AND price_num IS NOT NULL
  AND room_type = 'Entire home/apt'
  AND bedrooms = 1
GROUP BY scale
ORDER BY scale;
