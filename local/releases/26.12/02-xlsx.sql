-- ClickHouse 26.12 — XLSX input and output (and XLS input)
--
--   INSERT INTO FUNCTION file('report.xlsx', 'XLSX') SELECT ...
--   SELECT * FROM file('report.xlsx', 'XLSX') [SETTINGS input_format_excel_sheet / _range / _header]
--
-- What to look at below:
--   1  what each ClickHouse type becomes in the sheet (the .sh unzips the file to show the cells)
--   2  schema inference on the way back: everything Nullable, Decimal → Float64, Bool → Int64
--   3  a cell range without a header row, and with one
--   4  an explicit structure gets the original types back
--   5  more rows than a sheet holds: the next sheets are named 'Sheet1 (2)', ...
-- INTO OUTFILE over HTTP (a download with Content-Disposition) is in 02-xlsx.sh.

DROP DATABASE IF EXISTS lab02;
CREATE DATABASE lab02;
USE lab02;

SELECT '1. write a sheet';
INSERT INTO FUNCTION file('lab02.xlsx', 'XLSX')
SELECT number AS id,
       toUInt64(9007199254740993) + number AS big,          -- above 2^53
       toDecimal64(1234.5678 + number, 4) AS amount,
       toDate('2026-12-20') + number AS d,
       toDateTime64('2026-12-20 10:11:12.345', 3, 'UTC') AS ts,
       concat('00', toString(123 + number)) AS code,        -- leading zeros
       if(number = 1, NULL, 'x') AS maybe,
       number % 2 = 0 AS flag,
       [1, 2] AS arr
FROM numbers(3)
SETTINGS engine_file_truncate_on_insert = 1;

SELECT '2. read it back with schema inference';
DESCRIBE file('lab02.xlsx', 'XLSX');
SELECT * FROM file('lab02.xlsx', 'XLSX');

SELECT '3a. range B2:C3: no header row in the range → c1, c2';
SELECT * FROM file('lab02.xlsx', 'XLSX') SETTINGS input_format_excel_range = 'B2:C3';
SELECT '3b. range B1:C (open-ended) with the header';
SELECT * FROM file('lab02.xlsx', 'XLSX') SETTINGS input_format_excel_range = 'B1:C', input_format_excel_header = '1';

SELECT '4. explicit structure';
SELECT * FROM file('lab02.xlsx', 'XLSX',
    'id UInt64, big UInt64, amount Decimal64(4), d Date, ts DateTime64(3), code String, maybe Nullable(String), flag Bool, arr Array(UInt8)');

SELECT '5. 1,100,000 rows: one sheet holds 1,048,576 rows including the header';
INSERT INTO FUNCTION file('lab02_big.xlsx', 'XLSX') SELECT number AS n FROM numbers(1100000)
SETTINGS engine_file_truncate_on_insert = 1;
SELECT 'Sheet1' AS sheet, count(), min(n), max(n) FROM file('lab02_big.xlsx', 'XLSX', 'n UInt64');
SELECT 'Sheet1 (2)' AS sheet, count(), min(n), max(n) FROM file('lab02_big.xlsx', 'XLSX', 'n UInt64')
SETTINGS input_format_excel_sheet = 'Sheet1 (2)';
SELECT 'by index 2' AS sheet, count() FROM file('lab02_big.xlsx', 'XLSX', 'n UInt64') SETTINGS input_format_excel_sheet = '2';
