-- ClickHouse 26.11 — INSERT ... RETURNING (SELECT ...)
--
--   INSERT INTO t [(cols)] RETURNING (SELECT ... FROM t ...) VALUES ... | SELECT ...
--
-- The statement inserts the rows and sends back a result set computed from them,
-- so the client sees the values the server generated (UUID, timestamps,
-- MATERIALIZED columns) without a second SELECT.
--
-- What to look at below:
--   1-3  generated values come back; the table name inside RETURNING means the
--        rows of THIS insert only, not the whole table.
--   4    JOIN and IN (subquery) inside RETURNING work.
--   5    a VIEW over the same table does NOT get that treatment: it reads the table.
--   6    INSERT ... SELECT: one result for the whole insert, not per block.
--   7    a materialized view on the target still fires.
--   8    async_insert is ignored when RETURNING is present.
-- The refusals and the non-atomic behaviour (exceptions) are in 01-insert-returning.sh.

DROP DATABASE IF EXISTS lab01;
CREATE DATABASE lab01;
USE lab01;

CREATE TABLE ev
(
    id       UUID DEFAULT generateUUIDv7(),
    created  DateTime64(3) DEFAULT now64(3),
    name     String,
    name_len UInt32 MATERIALIZED length(name),
    slug     String ALIAS lower(name)
)
ENGINE = MergeTree ORDER BY id;

CREATE TABLE dim (name String, kind String) ENGINE = MergeTree ORDER BY name;
INSERT INTO dim VALUES ('Alice', 'person'), ('Bob', 'person'), ('Cy', 'bot');

SELECT '════════ 1. Generated values come back ════════' AS section;

-- id, created and name_len were never in the INSERT. They are in the result.
INSERT INTO ev (name) RETURNING (SELECT id, created, name, name_len FROM ev)
VALUES ('Alice'), ('Bob');

SELECT '════════ 2. "FROM ev" means the inserted rows only ════════' AS section;

-- ev already holds 2 rows. This insert adds 3 and the result counts 3, not 5.
INSERT INTO ev (name) RETURNING (SELECT count() AS rows_in_this_insert, sum(name_len) AS sum_name_len FROM ev)
VALUES ('Cy'), ('Dora'), ('Eve');

-- The FROM clause can be left out.
INSERT INTO ev (name) RETURNING (SELECT name, name_len)
VALUES ('Fay');

-- For contrast: the table really holds all 6.
SELECT count() AS rows_in_table FROM ev;

SELECT '════════ 3. ALIAS columns and WHERE ════════' AS section;

INSERT INTO ev (name) RETURNING (SELECT name, slug, name_len FROM ev WHERE name_len > 2)
VALUES ('Gus'), ('Hi'), ('Ivy');   -- 'Hi' is filtered out of the result, but inserted

SELECT '════════ 4. JOIN and IN (subquery) ════════' AS section;

INSERT INTO ev (name) RETURNING (SELECT e.name, d.kind FROM ev AS e LEFT JOIN dim AS d ON d.name = e.name)
VALUES ('Alice'), ('Zed');       -- Zed has no match: kind is empty

INSERT INTO ev (name) RETURNING (SELECT name FROM ev WHERE name IN (SELECT name FROM dim))
VALUES ('Bob'), ('Nobody');

SELECT '════════ 5. A view over the same table reads the table, not the inserted rows ════════' AS section;

CREATE VIEW v AS SELECT * FROM ev;
SELECT count() AS rows_in_table_before FROM ev;

-- One row inserted; the view's count is the table's row count from before this
-- insert (the same number as above), not 1 and not +1.
INSERT INTO ev (name) RETURNING (SELECT count() AS rows_seen_through_view FROM v)
VALUES ('Jo');

SELECT '════════ 6. INSERT ... SELECT: one result for the whole insert ════════' AS section;

CREATE TABLE blocks (k UInt64) ENGINE = MergeTree ORDER BY k;

-- 10 rows with max_insert_block_size = 3. On 26.11.5.8 the result is ONE row,
-- 10: the RETURNING query runs once over everything the insert produced, not
-- once per block.
INSERT INTO blocks RETURNING (SELECT count() AS rows_in_insert FROM blocks)
SELECT number FROM numbers(10)
SETTINGS max_block_size = 3, max_insert_block_size = 3, min_insert_block_size_rows = 3, min_insert_block_size_bytes = 0;

SELECT '════════ 7. A materialized view on the target still fires ════════' AS section;

CREATE TABLE src (k UInt64) ENGINE = MergeTree ORDER BY k;
CREATE TABLE agg (k UInt64) ENGINE = MergeTree ORDER BY k;
CREATE MATERIALIZED VIEW mv TO agg AS SELECT k * 10 AS k FROM src;

INSERT INTO src RETURNING (SELECT k FROM src) VALUES (1), (2), (3);   -- the target rows
SELECT k FROM agg ORDER BY k;                                          -- 10, 20, 30

SELECT '════════ 8. Async insert: RETURNING bypasses the async queue ════════' AS section;

CREATE TABLE async_t (k UInt64) ENGINE = MergeTree ORDER BY k;

-- Note where SETTINGS goes: after RETURNING (...) and before VALUES.
-- "INSERT INTO t SETTINGS ... RETURNING" is a syntax error.
-- Control: a plain async insert (no RETURNING) goes through the async queue.
INSERT INTO async_t SETTINGS async_insert = 1, wait_for_async_insert = 1, log_comment = '01-async-plain' VALUES (1);

-- With RETURNING the rows come back, and the table has the row at once:
-- the 7 is returned and rows_now is 2 without any flush.
INSERT INTO async_t RETURNING (SELECT k FROM async_t)
SETTINGS async_insert = 1, wait_for_async_insert = 0, async_insert_busy_timeout_ms = 60000, log_comment = '01-async-returning'
VALUES (7);
SELECT count() AS rows_now FROM async_t;

-- The reason: the query log counts AsyncInsertQuery for the plain insert and
-- 0 for the RETURNING one. With RETURNING the insert runs synchronously and
-- async_insert is silently ignored.
SYSTEM FLUSH LOGS;
SELECT log_comment, ProfileEvents['AsyncInsertQuery'] AS async_insert_queries
FROM system.query_log
WHERE current_database = 'lab01' AND type = 'QueryFinish' AND log_comment LIKE '01-async-%'
  AND event_time > now() - 600
ORDER BY event_time_microseconds DESC LIMIT 2;
