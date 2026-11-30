-- ClickHouse 26.11 — high-cardinality GROUP BY, DISTINCT and count(DISTINCT)
--
-- Three settings that speed up aggregation when the number of distinct keys is
-- in the millions. In each pair below the same query runs three times with the
-- setting on and three times off, and the numbers come from system.query_log.
--
--   allow_parallel_distinct              SELECT DISTINCT user_id
--   enable_adaptive_aggregator           SELECT user_id, count() ... GROUP BY user_id
--   optimize_uniq_exact_radix_partitioning   SELECT count(DISTINCT user_id)
--
-- The table has 40 million rows and 17.3 million distinct user_id values, so each
-- aggregation holds a very large hash table. What to look at in the last result:
-- min duration and max memory per log_comment, "on" against "off", and that the
-- result rows (and the checksums in section 5) are the same either way.
--
-- Timings depend on the machine; the probe numbers in the README are from a
-- Docker Desktop VM with 12 CPUs and 16 GB. Compare on against off, not to them.

DROP DATABASE IF EXISTS lab04;
CREATE DATABASE lab04;
USE lab04;

CREATE TABLE hits (id UInt64, user_id UInt64, page UInt32) ENGINE = MergeTree ORDER BY tuple();
INSERT INTO hits
SELECT number, intHash64(number) % 20000000, intHash32(number) % 1000 FROM numbers(40000000);

SELECT count() AS rows, uniqExact(user_id) AS distinct_user_id FROM hits;

SELECT name, value FROM system.settings
WHERE name IN ('allow_parallel_distinct', 'enable_adaptive_aggregator', 'optimize_uniq_exact_radix_partitioning')
ORDER BY name;

SELECT '════════ 2. SELECT DISTINCT: allow_parallel_distinct ════════' AS section;

-- on, three runs (FORMAT Null: the result is computed and thrown away)
SELECT DISTINCT user_id FROM hits SETTINGS allow_parallel_distinct = 1, log_comment = '04-distinct-on' FORMAT Null;
SELECT DISTINCT user_id FROM hits SETTINGS allow_parallel_distinct = 1, log_comment = '04-distinct-on' FORMAT Null;
SELECT DISTINCT user_id FROM hits SETTINGS allow_parallel_distinct = 1, log_comment = '04-distinct-on' FORMAT Null;

-- off, three runs (FORMAT Null: the result is computed and thrown away)
SELECT DISTINCT user_id FROM hits SETTINGS allow_parallel_distinct = 0, log_comment = '04-distinct-off' FORMAT Null;
SELECT DISTINCT user_id FROM hits SETTINGS allow_parallel_distinct = 0, log_comment = '04-distinct-off' FORMAT Null;
SELECT DISTINCT user_id FROM hits SETTINGS allow_parallel_distinct = 0, log_comment = '04-distinct-off' FORMAT Null;


SELECT '════════ 3. GROUP BY: enable_adaptive_aggregator ════════' AS section;

-- on, three runs (FORMAT Null: the result is computed and thrown away)
SELECT user_id, count() FROM hits GROUP BY user_id SETTINGS enable_adaptive_aggregator = 1, log_comment = '04-groupby-on' FORMAT Null;
SELECT user_id, count() FROM hits GROUP BY user_id SETTINGS enable_adaptive_aggregator = 1, log_comment = '04-groupby-on' FORMAT Null;
SELECT user_id, count() FROM hits GROUP BY user_id SETTINGS enable_adaptive_aggregator = 1, log_comment = '04-groupby-on' FORMAT Null;

-- off, three runs (FORMAT Null: the result is computed and thrown away)
SELECT user_id, count() FROM hits GROUP BY user_id SETTINGS enable_adaptive_aggregator = 0, log_comment = '04-groupby-off' FORMAT Null;
SELECT user_id, count() FROM hits GROUP BY user_id SETTINGS enable_adaptive_aggregator = 0, log_comment = '04-groupby-off' FORMAT Null;
SELECT user_id, count() FROM hits GROUP BY user_id SETTINGS enable_adaptive_aggregator = 0, log_comment = '04-groupby-off' FORMAT Null;


SELECT '════════ 4. count(DISTINCT): optimize_uniq_exact_radix_partitioning ════════' AS section;

-- on, three runs (FORMAT Null: the result is computed and thrown away)
SELECT count(DISTINCT user_id) FROM hits SETTINGS optimize_uniq_exact_radix_partitioning = 1, log_comment = '04-uniq-on' FORMAT Null;
SELECT count(DISTINCT user_id) FROM hits SETTINGS optimize_uniq_exact_radix_partitioning = 1, log_comment = '04-uniq-on' FORMAT Null;
SELECT count(DISTINCT user_id) FROM hits SETTINGS optimize_uniq_exact_radix_partitioning = 1, log_comment = '04-uniq-on' FORMAT Null;

-- off, three runs (FORMAT Null: the result is computed and thrown away)
SELECT count(DISTINCT user_id) FROM hits SETTINGS optimize_uniq_exact_radix_partitioning = 0, log_comment = '04-uniq-off' FORMAT Null;
SELECT count(DISTINCT user_id) FROM hits SETTINGS optimize_uniq_exact_radix_partitioning = 0, log_comment = '04-uniq-off' FORMAT Null;
SELECT count(DISTINCT user_id) FROM hits SETTINGS optimize_uniq_exact_radix_partitioning = 0, log_comment = '04-uniq-off' FORMAT Null;

SELECT '════════ 5. The results are the same on and off ════════' AS section;

-- Same checksum and row count both ways.
SELECT * FROM
(
    SELECT 'on' AS setting, count() AS groups, sum(c) AS total_rows, sum(cityHash64(user_id, c)) AS checksum
    FROM (SELECT user_id, count() AS c FROM hits GROUP BY user_id SETTINGS enable_adaptive_aggregator = 1)
    UNION ALL
    SELECT 'off', count(), sum(c), sum(cityHash64(user_id, c))
    FROM (SELECT user_id, count() AS c FROM hits GROUP BY user_id SETTINGS enable_adaptive_aggregator = 0)
) ORDER BY setting DESC;

SELECT * FROM
(
    SELECT 'on' AS setting, count() AS distinct_user_id
    FROM (SELECT DISTINCT user_id FROM hits SETTINGS allow_parallel_distinct = 1)
    UNION ALL
    SELECT 'off', count() FROM (SELECT DISTINCT user_id FROM hits SETTINGS allow_parallel_distinct = 0)
) ORDER BY setting DESC;

SELECT
    (SELECT count(DISTINCT user_id) FROM hits SETTINGS optimize_uniq_exact_radix_partitioning = 1) AS uniq_on,
    (SELECT count(DISTINCT user_id) FROM hits SETTINGS optimize_uniq_exact_radix_partitioning = 0) AS uniq_off,
    uniq_on = uniq_off AS same;

SELECT '════════ 6. Time and memory from system.query_log ════════' AS section;

SYSTEM FLUSH LOGS;

-- One row per log_comment: the fastest of the three runs, the most memory any of
-- them used, and how many rows the result had. Only runs since hits was created.
SELECT
    log_comment,
    count() AS runs,
    min(query_duration_ms) AS min_ms,
    formatReadableSize(max(memory_usage)) AS max_memory,
    max(result_rows) AS result_rows
FROM system.query_log
WHERE type = 'QueryFinish' AND log_comment LIKE '04-%'
  AND event_time >= (SELECT metadata_modification_time FROM system.tables WHERE database = 'lab04' AND name = 'hits')
GROUP BY log_comment
ORDER BY log_comment;
