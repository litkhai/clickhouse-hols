#!/bin/bash
cd "$(dirname "$0")" || exit 1

# 02-xlsx.sql writes and reads sheets. Here: the cells inside the written file, and
# INTO OUTFILE over HTTP, which 26.12 sends as a download. HTTP goes to $CH_HTTP.

CH="docker exec -i clickhouse-26-12 clickhouse-client"
HTTP="${CH_HTTP:-http://localhost:8123}"

echo "================================"
echo "ClickHouse 26.12: XLSX"
echo "================================"
echo ""

cat 02-xlsx.sql | $CH --multiline --multiquery

echo ""
echo "════════ 6. Inside the file ════════"
mkdir -p out
docker cp clickhouse-26-12:/var/lib/clickhouse/user_files/lab02.xlsx out/lab02.xlsx >/dev/null
python3 - out/lab02.xlsx <<'PY'
import re, sys, zipfile
z = zipfile.ZipFile(sys.argv[1])
sheet = z.read("xl/worksheets/sheet1.xml").decode()
styles = z.read("xl/styles.xml").decode()
print("frozen header row:", 'state="frozen"' in sheet, "· number formats:", re.findall(r'formatCode="([^"]+)"', styles))
row2 = re.search(r'<row r="2">(.*?)</row>', sheet).group(1)
for c in re.findall(r'<c [^>]*>.*?</c>', row2):
    ref = re.search(r'r="([A-Z]+)\d+"', c).group(1)
    kind = "string" if 'inlineStr' in c else ("number, style " + re.search(r's="(\d+)"', c).group(1) if ' s="' in c else "number")
    val = (re.search(r'<t>(.*?)</t>', c) or re.search(r'<v>(.*?)</v>', c)).group(1)
    print(f"  {ref}2  {kind:16s} {val}")
print("  G3 (NULL):", "absent" if 'r="G3"' not in sheet else "present")
PY
echo ""

echo "════════ 7. INTO OUTFILE over HTTP ════════"
SQL="SELECT number AS n, toDate('2026-12-20') + number AS d FROM numbers(3) INTO OUTFILE 'report.xlsx'"
curl -s -D - -o out/report.xlsx "$HTTP/?query=$(python3 -c 'import sys,urllib.parse;print(urllib.parse.quote(sys.argv[1]))' "$SQL")" | grep -i '^content-type\|^content-disposition'
file out/report.xlsx | sed 's/^.*: /out\/report.xlsx: /'
echo ""

echo "================================"
echo "Test complete!"
echo "================================"
