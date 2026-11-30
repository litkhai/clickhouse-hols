#!/bin/bash
cd "$(dirname "$0")" || exit 1

# 01-insert-returning.sql covers what works. What RETURNING refuses, and the fact
# that the insert is not atomic with it, are exceptions, which would stop a .sql
# file at that line, so they run here, one statement per connection.

CH="docker exec -i clickhouse-26-11 clickhouse-client"

echo "================================"
echo "ClickHouse 26.11: INSERT ... RETURNING Test"
echo "================================"
echo ""

cat 01-insert-returning.sql | $CH --multiline --multiquery

refused() {
    echo "-- $1"
    $CH -q "$2" 2>&1 < /dev/null | grep -o 'Code: [0-9]*\..*' | head -1
    echo ""
}

echo ""
echo "════════ 9. What RETURNING refuses ════════"
echo ""

refused "9a. the target table twice in the RETURNING query: it can be read only once" \
    "INSERT INTO lab01.ev (name) RETURNING (SELECT count() FROM lab01.ev AS a, lab01.ev AS b) VALUES ('x')"

echo "════════ 10. Not atomic ════════"
echo ""

$CH --multiquery -q "DROP TABLE IF EXISTS lab01.t2; CREATE TABLE lab01.t2 (k UInt64, v String) ENGINE = MergeTree ORDER BY k" < /dev/null

echo "-- 10a. ten rows in blocks of 3 on one thread, the RETURNING query throws at k = 8"
echo "   (with several threads how many blocks were already written depends on scheduling; 0 was seen too)"
$CH -q "INSERT INTO lab01.t2 RETURNING (SELECT k, throwIf(k = 8) FROM lab01.t2) SELECT number, 'x' FROM numbers(10) SETTINGS max_block_size = 3, max_insert_block_size = 3, min_insert_block_size_rows = 3, min_insert_block_size_bytes = 0, max_threads = 1" 2>&1 < /dev/null | grep -o 'Code: [0-9]*\..*' | head -1
echo "rows kept after the exception (blocks 1 and 2 = 6 rows were committed):"
$CH -q "SELECT count() FROM lab01.t2" < /dev/null
echo ""

echo "-- 10b. one block that fails: nothing is kept"
$CH -q "TRUNCATE TABLE lab01.t2" < /dev/null
$CH -q "INSERT INTO lab01.t2 RETURNING (SELECT k, throwIf(v = 'bad') FROM lab01.t2) VALUES (1, 'ok'), (2, 'bad')" 2>&1 < /dev/null | grep -o 'Code: [0-9]*\..*' | head -1
echo "rows kept after the exception:"
$CH -q "SELECT count() FROM lab01.t2" < /dev/null
echo ""

echo "================================"
echo "Test complete!"
echo "================================"
