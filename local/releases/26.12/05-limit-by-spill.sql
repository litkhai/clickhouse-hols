-- ClickHouse 26.12 — LIMIT BY spills to disk
--
--   max_bytes_before_external_limit_by        (0 = use the ratio below)
--   max_bytes_ratio_before_external_limit_by  (default 0.5 of the memory available to the query)
--
-- LIMIT n BY k keeps every key it has seen. With many keys that state is what runs a
-- query out of memory. 26.12 writes it to temporary files instead, like external
-- GROUP BY, DISTINCT and ORDER BY.
--
-- What to look at below (60M rows, 20M keys, LIMIT 2 BY k):
--   1  in memory (ratio 0) against a 50 MB threshold: same result, memory and time
--   2  under max_memory_usage = 1 GB with the defaults: it spills and finishes
--   3  with ORDER BY, a spilling LIMIT BY returns the same rows in the same order
--   4  the ProfileEvents a spill leaves
-- The same 1 GB query with spilling off fails; that is in 05-limit-by-spill.sh.

SELECT '1a. in memory';
SELECT sum(cityHash64(k, v)) AS checksum
FROM (SELECT number % 20000000 AS k, number AS v FROM numbers(60000000) LIMIT 2 BY k)
SETTINGS max_bytes_ratio_before_external_limit_by = 0, log_comment = 'lab05-inmem';
SELECT '1b. spill above 50 MB';
SELECT sum(cityHash64(k, v)) AS checksum
FROM (SELECT number % 20000000 AS k, number AS v FROM numbers(60000000) LIMIT 2 BY k)
SETTINGS max_bytes_before_external_limit_by = 50000000, log_comment = 'lab05-spill';

SELECT '2. max_memory_usage = 1 GB, defaults';
SELECT sum(cityHash64(k, v)) AS checksum
FROM (SELECT number % 20000000 AS k, number AS v FROM numbers(60000000) LIMIT 2 BY k)
SETTINGS max_memory_usage = 1000000000, log_comment = 'lab05-default-1g';

SELECT '3. ORDER BY + LIMIT BY, in memory and spilling';
SELECT groupArray((k, v)) FROM (
    SELECT k, v FROM (SELECT number % 5000000 AS k, number AS v FROM numbers(20000000))
    ORDER BY k DESC, v LIMIT 1 BY k LIMIT 5
    SETTINGS max_bytes_ratio_before_external_limit_by = 0);
SELECT groupArray((k, v)) FROM (
    SELECT k, v FROM (SELECT number % 5000000 AS k, number AS v FROM numbers(20000000))
    ORDER BY k DESC, v LIMIT 1 BY k LIMIT 5
    SETTINGS max_bytes_before_external_limit_by = 10000000);

SELECT '4. query_log';
SYSTEM FLUSH LOGS query_log;
SELECT log_comment,
       argMax(query_duration_ms, event_time_microseconds) AS duration_ms,
       formatReadableSize(argMax(memory_usage, event_time_microseconds)) AS peak_memory,
       argMax(ProfileEvents['ExternalLimitByWritePart'], event_time_microseconds) AS spill_files,
       formatReadableSize(argMax(ProfileEvents['ExternalLimitByCompressedBytes'], event_time_microseconds)) AS spilled_compressed
FROM system.query_log
WHERE log_comment LIKE 'lab05-%' AND type = 'QueryFinish'
GROUP BY log_comment ORDER BY min(event_time_microseconds);   -- the latest run of each
