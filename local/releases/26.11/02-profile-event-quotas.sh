#!/bin/bash
cd "$(dirname "$0")" || exit 1

# 02-profile-event-quotas.sql builds the data, the users and the quotas. Spending
# a quota until it refuses is an exception, which would stop a .sql file, so the
# runs are here: each one is a separate connection as the quota's user, and the
# usage is read back as default after each.

CH="docker exec -i clickhouse-26-11 clickhouse-client"

echo "================================"
echo "ClickHouse 26.11: quotas over profile events Test"
echo "================================"
echo ""

cat 02-profile-event-quotas.sql | $CH --multiline --multiquery

# run <user> <label> <query>: run as the user; print the first error line, or "ok"
run() {
    local out
    out=$($CH --user "$1" -q "$3" 2>&1 < /dev/null | grep -o 'Code: [0-9]*\..*' | head -1)
    echo "-- $2"
    if [ -n "$out" ]; then echo "$out" | cut -c1-230; else echo "ok"; fi
}

usage() {
    $CH -q "SELECT quota_name, $2 FROM system.quotas_usage WHERE quota_name = '$1'" < /dev/null
    echo ""
}

SCAN="SELECT count() FROM lab02.big WHERE s LIKE '%77%'"

echo ""
echo "════════ 2. SelectedRows = 25M: the run that crosses it finishes ════════"
echo ""
for i in 1 2 3 4; do
    run quota_rows "2.$i scan of 10M rows" "$SCAN"
    usage q_rows "profile_events['SelectedRows'] AS SelectedRows_used"
done

echo "-- 2.5 once over the limit, even a 10-row read is refused ..."
run quota_rows "reads 10 rows from numbers()" "SELECT count() FROM numbers(10)"
echo ""
echo "-- 2.6 ... but a query that reads no table still runs"
run quota_rows "SELECT 1" "SELECT 1"
run quota_rows "FROM system.one" "SELECT count() FROM system.one"
echo ""

echo "════════ 3. The classic read_rows = 25M: aborted while running ════════"
echo ""
for i in 1 2 3 4; do
    run quota_classic "3.$i scan of 10M rows" "$SCAN"
    usage q_classic "read_rows AS read_rows_used"
done
echo "(run 3 stops part-way: read_rows is checked during the query, so it ends"
echo " just over 25M, not at 30M. Run 4 is refused and the usage still grows.)"
echo ""

echo "════════ 4. Network and CPU events ════════"
echo ""
# Result goes to /dev/null: only what the server sent matters.
for i in 1 2 3; do
    echo "-- 4.$i send 4M rows"
    out=$($CH --user quota_net -q "SELECT n, s FROM lab02.big LIMIT 4000000 FORMAT TSV" 2>&1 < /dev/null | grep -a -o 'Code: [0-9]*\..*' | head -1)
    if [ -n "$out" ]; then echo "$out" | cut -c1-230; else echo "ok"; fi
    usage q_net "profile_events['NetworkSendBytes'] AS NetworkSendBytes, profile_events['OSCPUVirtualTimeMicroseconds'] AS OSCPUVirtualTimeMicroseconds"
done

echo "════════ 5. An event name that does not exist ════════"
echo ""
$CH -q "CREATE QUOTA q_bad FOR INTERVAL 1 day MAX NoSuchEvent = 1" 2>&1 < /dev/null | grep -o 'Code: [0-9]*\..*' | head -1
echo ""

echo "================================"
echo "Test complete!"
echo "================================"
