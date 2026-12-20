#!/bin/bash
cd "$(dirname "$0")" || exit 1

# 03-partition-keys.sql covers what works; the refusals are exceptions and run here.

CH="docker exec -i clickhouse-26-12 clickhouse-client"

echo "================================"
echo "ClickHouse 26.12: ATTACH / MOVE PARTITION across partition keys"
echo "================================"
echo ""

cat 03-partition-keys.sql | $CH --multiline --multiquery

refused() {
    echo "-- $1"
    $CH -q "$2" 2>&1 < /dev/null | grep -o 'Code: [0-9]*\..*' | cut -c1-330
    echo ""
}

echo ""
echo "════════ 6. What it refuses ════════"
echo ""
$CH --multiquery -q "
CREATE TABLE lab03.hourly    (t DateTime, k UInt32, v String) ENGINE = MergeTree PARTITION BY toStartOfHour(t) ORDER BY (k, t);
CREATE TABLE lab03.by_t_only (t DateTime, k UInt32, v String) ENGINE = MergeTree PARTITION BY toYYYYMM(t)      ORDER BY t;" < /dev/null
refused "6a. a destination key finer than the source (day → hour): rows of one day span 24 partitions" \
    "ALTER TABLE lab03.hourly ATTACH PARTITION '2026-12-02' FROM lab03.daily"
refused "6b. a different ORDER BY: still not allowed" \
    "ALTER TABLE lab03.by_t_only ATTACH PARTITION '2026-12-02' FROM lab03.daily"

echo "================================"
echo "Test complete!"
echo "================================"
