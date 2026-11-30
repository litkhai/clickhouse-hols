#!/bin/bash
cd "$(dirname "$0")" || exit 1

# Nothing in this lab raises an exception: all of it is in the .sql file (the negatives are EXPLAINs). The
# script exists so that every lab is started the same way. Run it on its own:
# the timings in the last result are only meaningful when nothing else is busy.

CH="docker exec -i clickhouse-26-11 clickhouse-client"

echo "================================"
echo "ClickHouse 26.11: sort-aware joins Test"
echo "================================"
echo ""

cat 05-sort-aware-joins.sql | $CH --multiline --multiquery

echo ""
echo "================================"
echo "Test complete!"
echo "================================"
