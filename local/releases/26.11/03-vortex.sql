-- ClickHouse 26.11 — the Vortex file format
--
--   INSERT INTO FUNCTION file('x.vortex', 'Vortex') SELECT ...
--   SELECT ... FROM file('x.vortex', 'Vortex')
--
-- Vortex (github.com/vortex-data/vortex) is a columnar file format. ClickHouse
-- 26.11 reads and writes it as the `Vortex` input and output format, like
-- Parquet; String columns are written as the Vortex Utf8 type by default.
--
-- This file writes the same 2 million web-log rows to Vortex and to Parquet and
-- compares them: file size, schema after a round trip, and query results.
--
-- What to look at:
--   1. sizes — Vortex is larger than zstd Parquet on this data (about 36 MB vs
--      25 MB) and far larger when strings are written as Binary (about 128 MB);
--   2. the round-tripped types: DateTime comes back as DateTime64(0) from Vortex
--      and DateTime64(3) from Parquet;
--   3. sums and distinct counts equal the source table;
--   4. filters and string functions work on the file.
-- The string-encoding setting and the refusal of non-UTF-8 text are in 03-vortex.sh.

DROP DATABASE IF EXISTS lab03;
CREATE DATABASE lab03;

CREATE TABLE lab03.logs
(
    ts DateTime, method String, url String, status UInt16, latency_ms UInt32
) ENGINE = MergeTree ORDER BY ts;

INSERT INTO lab03.logs
SELECT
    toDateTime('2026-11-01 00:00:00') + number AS ts,
    ['GET','POST','PUT','DELETE'][1 + number % 4] AS method,
    concat('https://shop.example.com/', ['cart','item','search','checkout','account'][1 + intHash32(number) % 5], '/', toString(intHash32(number) % 50000), '?ref=', ['mail','ad','direct'][1 + number % 3]) AS url,
    200 + (intHash32(number) % 7 = 0) * 300 AS status,
    intHash32(number) % 5000 AS latency_ms
FROM numbers(2000000);

SELECT '════════ 1. Write the same rows as Vortex and as Parquet ════════' AS section;

-- Files go to user_files_path. Re-running overwrites them.
INSERT INTO FUNCTION file('lab03_logs.vortex', 'Vortex') SELECT * FROM lab03.logs SETTINGS engine_file_truncate_on_insert = 1;
INSERT INTO FUNCTION file('lab03_logs.parquet', 'Parquet') SELECT * FROM lab03.logs SETTINGS engine_file_truncate_on_insert = 1;
-- Strings as the Vortex Binary type instead of Utf8 (the default is Utf8):
INSERT INTO FUNCTION file('lab03_logs_binary.vortex', 'Vortex') SELECT * FROM lab03.logs
SETTINGS engine_file_truncate_on_insert = 1, output_format_vortex_string_as_string = 0;

-- File sizes from SQL: the _size virtual column of file() is the size in bytes.
SELECT _file AS file, any(_size) AS bytes, formatReadableSize(any(_size)) AS size
FROM file('lab03_logs*', 'One')
GROUP BY _file ORDER BY _file;

SELECT '════════ 2. Schema after the round trip ════════' AS section;

-- Source table: ts is DateTime. Vortex: DateTime64(0, 'UTC'). Parquet: DateTime64(3, 'UTC').
DESCRIBE TABLE lab03.logs;
DESCRIBE file('lab03_logs.vortex', 'Vortex');
DESCRIBE file('lab03_logs.parquet', 'Parquet');

SELECT '════════ 3. The data is the same ════════' AS section;

-- Three rows with identical numbers: the table, the Vortex file and the Parquet file.
SELECT 'table' AS src, count() AS rows, sum(latency_ms) AS sum_latency, uniqExact(url) AS urls FROM lab03.logs
UNION ALL
SELECT 'vortex', count(), sum(latency_ms), uniqExact(url) FROM file('lab03_logs.vortex', 'Vortex')
UNION ALL
SELECT 'parquet', count(), sum(latency_ms), uniqExact(url) FROM file('lab03_logs.parquet', 'Parquet');

SELECT '════════ 4. Filters and string functions on the file ════════' AS section;

SELECT count() AS status_500 FROM file('lab03_logs.vortex', 'Vortex') WHERE status = 500;
SELECT count() AS status_500_table FROM lab03.logs WHERE status = 500;

-- Strings come back as String, so string functions work: no empty URLs, all methods non-empty.
SELECT countIf(notEmpty(url)) AS url_not_empty, countIf(empty(method)) AS method_empty
FROM file('lab03_logs.vortex', 'Vortex');
