#!/bin/bash
cd "$(dirname "$0")" || exit 1

CH="docker exec -i clickhouse-26-12 clickhouse-client"

echo "================================"
echo "ClickHouse 26.12: intersectAggregations"
echo "================================"
echo ""

cat 04-intersect-aggregations.sql | $CH --multiline --multiquery

echo ""
echo "════════ 5. What it refuses ════════"
echo ""
echo "-- 5a. states of two different functions (uniqExact and uniq)"
$CH -q "SELECT intersectAggregations(ue, u) FROM lab04.daily_users LIMIT 1" 2>&1 < /dev/null | grep -o 'Code: [0-9]*\..*' | cut -c1-300
echo ""
echo "-- 5b. a function it does not support (sum)"
$CH -q "SELECT intersectAggregations(sumState(1), sumState(2))" 2>&1 < /dev/null | grep -o 'Code: [0-9]*\..*' | cut -c1-300
echo ""

echo "================================"
echo "Test complete!"
echo "================================"
