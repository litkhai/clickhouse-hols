#!/bin/bash
cd "$(dirname "$0")" || exit 1

# 01-chart.sql draws text charts. The SVG output over HTTP, the content types and the
# refusals run here. HTTP goes to $CH_HTTP (default http://localhost:8123, the port
# local/oss-docker gives a single version).

CH="docker exec -i clickhouse-26-12 clickhouse-client"
HTTP="${CH_HTTP:-http://localhost:8123}"

echo "================================"
echo "ClickHouse 26.12: Chart output format"
echo "================================"
echo ""

cat 01-chart.sql | $CH --multiline --multiquery

q() { python3 -c 'import sys, urllib.parse; print(urllib.parse.quote(sys.argv[1]))' "$1"; }

echo ""
echo "════════ 5. SVG over HTTP ════════"
mkdir -p out
SQL="SELECT toStartOfInterval(t, INTERVAL 30 MINUTE) AS time, service, round(quantile(0.95)(ms)) AS p95_ms FROM lab01.requests GROUP BY time, service ORDER BY time FORMAT Chart SETTINGS chart_title = 'p95 latency per 30 minutes (ms)'"
curl -s -D out/01-headers.txt -o out/01-latency.svg "$HTTP/?query=$(q "$SQL")"
grep -i '^content-type\|^x-clickhouse-format:' out/01-headers.txt
echo "out/01-latency.svg: $(wc -c < out/01-latency.svg) bytes, $(grep -c '<polyline' out/01-latency.svg) polylines, $(grep -c '<title>' out/01-latency.svg) tooltips"
echo ""

echo "-- the same query with chart_output = 'unicode' is text/plain:"
curl -s -D - -o /dev/null "$HTTP/?query=$(q "SELECT 1 AS x, 2 AS y FORMAT Chart SETTINGS chart_output = 'unicode'")" | grep -i '^content-type'
echo "-- Content-Type now follows the format settings too:"
curl -s -D - -o /dev/null "$HTTP/?query=$(q "SELECT 1 AS a FORMAT JSONEachRow")" | grep -i '^content-type'
curl -s -D - -o /dev/null "$HTTP/?query=$(q "SELECT 1 AS a FORMAT JSONEachRow SETTINGS output_format_json_array_of_rows = 1")" | grep -i '^content-type'
echo ""

refused() {
    echo "-- $1"
    $CH -q "$2" 2>&1 < /dev/null | grep -o 'Code: [0-9]*\..*' | cut -c1-260
    echo ""
}

echo "════════ 6. What Chart refuses ════════"
echo ""
refused "6a. more rows than chart_max_rows (1,000,000): it will not draw a part of the data" \
    "SELECT number FROM numbers(2000000) FORMAT Chart SETTINGS chart_output = 'unicode'"
refused "6b. no numeric column for the Y axis" \
    "SELECT 'a' AS s FORMAT Chart SETTINGS chart_output = 'unicode'"

echo "================================"
echo "Test complete!"
echo "================================"
