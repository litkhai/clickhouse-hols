-- ClickHouse 26.11 — join algorithm chosen from the sort order (dpsub + interesting orders)
--
--   query_plan_optimize_join_order_algorithm   = 'dpsub,greedy'   (default)
--   query_plan_join_order_use_interesting_orders = 1               (default)
--
-- When both sides of an equi-join are MergeTree tables sorted by the join key, the
-- planner can read them already in order and use a full sorting merge join, with
-- no hash table. 26.11 chooses that on its own: the join-order search (dpsub) now
-- tracks "interesting orders", so a sorted read counts as a cheaper plan.
--
-- The plans are shown with EXPLAIN, filtered to the lines that matter: Join,
-- Algorithm, ReadFromMergeTree. Read the Algorithm line.
--
--   2. the default plan is FullSortingMergeJoin; turning the new setting off or
--      choosing greedy gives a hash join. The same query is timed in each plan.
--   3. where the new plan does NOT apply: the join key is not the sorting key of
--      the left table, or the two key types differ (UInt32 against UInt64).
--   4. a three-table join: merge join for the sorted pair, hash join for the rest.

DROP DATABASE IF EXISTS lab05;
CREATE DATABASE lab05;
USE lab05;

CREATE TABLE orders (order_id UInt64, customer_id UInt64, amount UInt32) ENGINE = MergeTree ORDER BY order_id;
CREATE TABLE payments (order_id UInt64, paid UInt32) ENGINE = MergeTree ORDER BY order_id;
CREATE TABLE customers (customer_id UInt64, country String) ENGINE = MergeTree ORDER BY customer_id;
CREATE TABLE payments32 (order_id UInt32, paid UInt32) ENGINE = MergeTree ORDER BY order_id;

INSERT INTO orders SELECT number, number % 1000000, intHash32(number) % 1000 FROM numbers(20000000);
INSERT INTO payments SELECT number, intHash32(number) % 1000 FROM numbers(20000000);
INSERT INTO customers SELECT number, ['DE','FR','KR','US','JP'][1 + number % 5] FROM numbers(1000000);
INSERT INTO payments32 SELECT toUInt32(order_id), paid FROM payments;

SELECT '════════ 1. The settings ════════' AS section;

SELECT name, value FROM system.settings
WHERE name IN ('query_plan_optimize_join_order_algorithm', 'query_plan_join_order_use_interesting_orders')
ORDER BY name;

SELECT '════════ 2. The same join, three plans ════════' AS section;

-- 2a. Default: both tables are read in order, no hash table.
SELECT '2a default' AS plan;
SELECT explain FROM (EXPLAIN SELECT count(), sum(o.amount) FROM orders AS o JOIN payments AS p ON p.order_id = o.order_id)
WHERE explain LIKE '%Join%' OR explain LIKE '%Algorithm%' OR explain LIKE '%ReadFromMergeTree%';

-- 2b. Interesting orders off: a hash join that may spill.
SELECT '2b interesting orders off' AS plan;
SELECT explain FROM (EXPLAIN SELECT count(), sum(o.amount) FROM orders AS o JOIN payments AS p ON p.order_id = o.order_id SETTINGS query_plan_join_order_use_interesting_orders = 0)
WHERE explain LIKE '%Join%' OR explain LIKE '%Algorithm%' OR explain LIKE '%ReadFromMergeTree%';

-- 2c. Greedy only: a hash join.
SELECT '2c greedy only' AS plan;
SELECT explain FROM (EXPLAIN SELECT count(), sum(o.amount) FROM orders AS o JOIN payments AS p ON p.order_id = o.order_id SETTINGS query_plan_optimize_join_order_algorithm = 'greedy')
WHERE explain LIKE '%Join%' OR explain LIKE '%Algorithm%' OR explain LIKE '%ReadFromMergeTree%';

-- 2d. Run each three times. The count and the sum are the same in all three.
SELECT count(), sum(o.amount) FROM orders AS o JOIN payments AS p ON p.order_id = o.order_id SETTINGS log_comment = '05-merge' FORMAT Null;
SELECT count(), sum(o.amount) FROM orders AS o JOIN payments AS p ON p.order_id = o.order_id SETTINGS log_comment = '05-merge' FORMAT Null;
SELECT count(), sum(o.amount) FROM orders AS o JOIN payments AS p ON p.order_id = o.order_id SETTINGS log_comment = '05-merge' FORMAT Null;
SELECT count(), sum(o.amount) FROM orders AS o JOIN payments AS p ON p.order_id = o.order_id SETTINGS query_plan_join_order_use_interesting_orders = 0, log_comment = '05-hash-no-orders' FORMAT Null;
SELECT count(), sum(o.amount) FROM orders AS o JOIN payments AS p ON p.order_id = o.order_id SETTINGS query_plan_join_order_use_interesting_orders = 0, log_comment = '05-hash-no-orders' FORMAT Null;
SELECT count(), sum(o.amount) FROM orders AS o JOIN payments AS p ON p.order_id = o.order_id SETTINGS query_plan_join_order_use_interesting_orders = 0, log_comment = '05-hash-no-orders' FORMAT Null;
SELECT count(), sum(o.amount) FROM orders AS o JOIN payments AS p ON p.order_id = o.order_id SETTINGS query_plan_optimize_join_order_algorithm = 'greedy', log_comment = '05-hash-greedy' FORMAT Null;
SELECT count(), sum(o.amount) FROM orders AS o JOIN payments AS p ON p.order_id = o.order_id SETTINGS query_plan_optimize_join_order_algorithm = 'greedy', log_comment = '05-hash-greedy' FORMAT Null;
SELECT count(), sum(o.amount) FROM orders AS o JOIN payments AS p ON p.order_id = o.order_id SETTINGS query_plan_optimize_join_order_algorithm = 'greedy', log_comment = '05-hash-greedy' FORMAT Null;

SELECT '════════ 3. Where the merge join is not chosen ════════' AS section;

-- 3a. Join key (customer_id) is not the sorting key of orders: hash join.
SELECT '3a key is not the sorting key' AS plan;
SELECT explain FROM (EXPLAIN SELECT count() FROM orders AS o JOIN customers AS c ON c.customer_id = o.customer_id)
WHERE explain LIKE '%Join%' OR explain LIKE '%Algorithm%' OR explain LIKE '%ReadFromMergeTree%';

-- 3b. Key types differ (payments32.order_id is UInt32, orders.order_id is UInt64): hash join.
SELECT '3b key types differ' AS plan;
SELECT explain FROM (EXPLAIN SELECT count() FROM orders AS o JOIN payments32 AS p ON p.order_id = o.order_id)
WHERE explain LIKE '%Join%' OR explain LIKE '%Algorithm%' OR explain LIKE '%ReadFromMergeTree%';

SELECT '════════ 4. Three tables ════════' AS section;

-- orders-payments is a merge join; customers joins with a hash join on top.
SELECT explain FROM
(
    EXPLAIN SELECT c.country, count(), sum(o.amount)
    FROM orders AS o
    JOIN payments AS p ON p.order_id = o.order_id
    JOIN customers AS c ON c.customer_id = o.customer_id
    GROUP BY c.country
)
WHERE explain LIKE '%Join%' OR explain LIKE '%Algorithm%' OR explain LIKE '%ReadFromMergeTree%';

SELECT '════════ 5. Time and memory from system.query_log ════════' AS section;

SYSTEM FLUSH LOGS;

-- Fastest of three runs and the most memory any used. Only runs since orders was created.
SELECT
    log_comment,
    count() AS runs,
    min(query_duration_ms) AS min_ms,
    formatReadableSize(max(memory_usage)) AS max_memory
FROM system.query_log
WHERE type = 'QueryFinish' AND log_comment LIKE '05-%'
  AND event_time >= (SELECT metadata_modification_time FROM system.tables WHERE database = 'lab05' AND name = 'orders')
GROUP BY log_comment
ORDER BY log_comment;
