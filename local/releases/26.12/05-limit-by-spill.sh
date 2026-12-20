#!/bin/bash
cd "$(dirname "$0")" || exit 1

CH="docker exec -i clickhouse-26-12 clickhouse-client"

echo "================================"
echo "ClickHouse 26.12: LIMIT BY spilling"
echo "================================"
echo ""

cat 05-limit-by-spill.sql | $CH --multiline --multiquery

echo ""
echo "════════ 5. Spilling off under the same 1 GB limit ════════"
echo ""
$CH -q "SELECT sum(cityHash64(k, v)) FROM (SELECT number % 20000000 AS k, number AS v FROM numbers(60000000) LIMIT 2 BY k) SETTINGS max_memory_usage = 1000000000, max_bytes_ratio_before_external_limit_by = 0" 2>&1 < /dev/null | grep -o 'Code: [0-9]*\..*' | cut -c1-260
echo ""

echo "================================"
echo "Test complete!"
echo "================================"
