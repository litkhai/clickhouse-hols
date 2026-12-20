-- ClickHouse 26.12 — ATTACH / MOVE PARTITION between tables with different partition keys
--
--   ALTER TABLE monthly ATTACH PARTITION '2026-11-30' FROM daily
--   ALTER TABLE daily MOVE PARTITION '2026-12-01' TO TABLE archive
--
-- Allowed when the source key is more granular, so every row of the source partition
-- lands in one destination partition. The parts are hard-linked, not rewritten.
--
-- What to look at below:
--   1  a daily table with three days of 1M rows each
--   2  a day attached to a monthly table: partition 202611, one part
--   3  a day moved to a table without a partition key: partition 'all'; the source keeps
--      an empty part (0 rows) covering the moved one until it is cleaned up
--   4  query_log: duration and bytes written by each ALTER, against the size of the part
--   5  the attached part merges with later inserts into the same month
-- The refusals (finer destination key, different ORDER BY) are in 03-partition-keys.sh.
-- Tables are written out in full: CREATE TABLE x AS y ENGINE = ... ORDER BY ... keeps
-- y's PARTITION BY unless you give one.

DROP DATABASE IF EXISTS lab03;
CREATE DATABASE lab03;
USE lab03;

CREATE TABLE daily   (t DateTime, k UInt32, v String) ENGINE = MergeTree PARTITION BY toDate(t)   ORDER BY (k, t);
CREATE TABLE monthly (t DateTime, k UInt32, v String) ENGINE = MergeTree PARTITION BY toYYYYMM(t) ORDER BY (k, t);
CREATE TABLE archive (t DateTime, k UInt32, v String) ENGINE = MergeTree                         ORDER BY (k, t);

SELECT '1. daily';
INSERT INTO daily SELECT toDateTime('2026-11-30 00:00:00') + intDiv(number, 12), number % 1000, randomPrintableASCII(64)
FROM numbers(3000000);
OPTIMIZE TABLE daily FINAL;
SELECT partition, count() AS parts, sum(rows) AS rows, formatReadableSize(sum(bytes_on_disk)) AS size
FROM system.parts WHERE database = 'lab03' AND table = 'daily' AND active GROUP BY partition ORDER BY partition;

SELECT '2. ATTACH 2026-11-30 FROM daily into monthly';
ALTER TABLE monthly ATTACH PARTITION '2026-11-30' FROM daily SETTINGS log_comment = 'lab03-attach';
SELECT '3. MOVE 2026-12-01 from daily TO archive (no partition key)';
ALTER TABLE daily MOVE PARTITION '2026-12-01' TO TABLE archive SETTINGS log_comment = 'lab03-move';
SELECT table, partition, name, rows, formatReadableSize(bytes_on_disk) AS size
FROM system.parts WHERE database = 'lab03' AND active ORDER BY table, name;

SELECT '4. what the ALTERs wrote';
SYSTEM FLUSH LOGS query_log;
SELECT log_comment,
       argMax(query_duration_ms, event_time_microseconds) AS duration_ms,
       formatReadableSize(argMax(ProfileEvents['WriteBufferFromFileDescriptorWriteBytes'], event_time_microseconds)) AS written
FROM system.query_log
WHERE log_comment LIKE 'lab03-%' AND type = 'QueryFinish'
GROUP BY log_comment ORDER BY log_comment;   -- the latest run of each

SELECT '5. a later insert into November, then a merge';
INSERT INTO monthly SELECT toDateTime('2026-11-15 00:00:00') + number, 1, 'later' FROM numbers(1000);
OPTIMIZE TABLE monthly FINAL;
SELECT partition, name, rows FROM system.parts WHERE database = 'lab03' AND table = 'monthly' AND active ORDER BY name;
SELECT count(), min(t), max(t) FROM monthly;
