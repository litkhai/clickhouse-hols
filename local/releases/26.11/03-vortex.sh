#!/bin/bash
cd "$(dirname "$0")" || exit 1

# 03-vortex.sql writes and reads the files. Text that is not valid UTF-8 is
# refused by the Vortex Utf8 type, which is an exception and would stop a .sql
# file, so it runs here.

CH="docker exec -i clickhouse-26-11 clickhouse-client"

echo "================================"
echo "ClickHouse 26.11: Vortex format Test"
echo "================================"
echo ""

cat 03-vortex.sql | $CH --multiline --multiquery

refused() {
    echo "-- $1"
    $CH -q "$2" 2>&1 < /dev/null | grep -o 'Code: [0-9]*\..*' | head -1
    echo ""
}

echo ""
echo "════════ 5. Bytes that are not UTF-8 ════════"
echo ""

refused "5a. a String holding the byte 0xFF, written as Vortex Utf8 (the default)" \
    "INSERT INTO FUNCTION file('lab03_bad.vortex', 'Vortex') SELECT unhex('FF') AS s SETTINGS engine_file_truncate_on_insert = 1"

echo "-- 5b. the same with output_format_vortex_string_as_string = 0 (Binary): written, and read back as String"
$CH -q "INSERT INTO FUNCTION file('lab03_bad.vortex', 'Vortex') SELECT unhex('FF') AS s SETTINGS engine_file_truncate_on_insert = 1, output_format_vortex_string_as_string = 0" < /dev/null
$CH -q "SELECT hex(s) AS hex_s, toTypeName(s) AS type FROM file('lab03_bad.vortex', 'Vortex')" < /dev/null
echo ""

echo "-- 5c. file sizes, from the shell for a cross-check of the _size column"
docker exec clickhouse-26-11 sh -c 'ls -l /var/lib/clickhouse/user_files/lab03_logs*' < /dev/null | awk '{print $5, $NF}'
echo ""

echo "================================"
echo "Test complete!"
echo "================================"
