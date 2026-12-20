-- ClickHouse 26.12 — intersectAggregations
--
--   intersectAggregations(state1, state2[, ...]) → the state of the values present in every input
--
-- For uniqExact, uniq, uniqTheta, groupUniqArray and groupBitmap states (and their -If,
-- -Array and Nullable variants). It generalizes bitmapAnd and uniqThetaIntersect.
-- The use case: retention from pre-aggregated daily user states, without the raw events.
--
-- What to look at below:
--   1  8 days of 1M users each; consecutive days share 950,000 users
--   2  day 1 ∩ day 8 from each state type against the exact INTERSECT: 650,000
--   3  a retention row for the day-1 cohort, from the states alone
--   4  three states at once
-- Mixing two different aggregate functions is refused (04-intersect-aggregations.sh).

DROP DATABASE IF EXISTS lab04;
CREATE DATABASE lab04;
USE lab04;

CREATE TABLE visits (day Date, user_id UInt64) ENGINE = MergeTree ORDER BY (day, user_id);
INSERT INTO visits SELECT toDate('2026-12-01') + d, d * 50000 + number FROM numbers(1000000) ARRAY JOIN range(8) AS d;

CREATE TABLE daily_users
(
    day Date,
    ue  AggregateFunction(uniqExact, UInt64),
    u   AggregateFunction(uniq, UInt64),
    th  AggregateFunction(uniqTheta, UInt64),
    bm  AggregateFunction(groupBitmap, UInt64)
)
ENGINE = AggregatingMergeTree ORDER BY day;
INSERT INTO daily_users
SELECT day, uniqExactState(user_id), uniqState(user_id), uniqThetaState(user_id), groupBitmapState(user_id)
FROM visits GROUP BY day;

SELECT '2. day 1 ∩ day 8';
SELECT
    (SELECT count() FROM (SELECT user_id FROM visits WHERE day = '2026-12-01'
                          INTERSECT SELECT user_id FROM visits WHERE day = '2026-12-08')) AS exact_intersect,
    finalizeAggregation(intersectAggregations(a.ue, b.ue)) AS uniqExact,
    finalizeAggregation(intersectAggregations(a.u,  b.u))  AS uniq,
    finalizeAggregation(intersectAggregations(a.th, b.th)) AS uniqTheta,
    finalizeAggregation(intersectAggregations(a.bm, b.bm)) AS groupBitmap,
    toTypeName(intersectAggregations(a.ue, b.ue)) AS result_type
FROM daily_users AS a, daily_users AS b
WHERE a.day = '2026-12-01' AND b.day = '2026-12-08'
FORMAT Vertical;

SELECT '3. retention of the 2026-12-01 cohort (uniqExact states)';
SELECT b.day,
       finalizeAggregation(intersectAggregations(a.ue, b.ue)) AS retained,
       round(100 * retained / finalizeAggregation(a.ue), 1) AS pct
FROM daily_users AS a, daily_users AS b
WHERE a.day = '2026-12-01'
ORDER BY b.day;

SELECT '4. users present on day 1, day 4 and day 8';
SELECT finalizeAggregation(intersectAggregations(a.ue, b.ue, c.ue)) AS in_all_three
FROM daily_users AS a, daily_users AS b, daily_users AS c
WHERE a.day = '2026-12-01' AND b.day = '2026-12-04' AND c.day = '2026-12-08';
