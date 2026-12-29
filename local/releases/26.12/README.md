# ClickHouse 26.12

[English](#english) | [한국어](#한국어)

---

## English

**Released 2026-12-19 (v26.12.1.2964-stable) · verified here against 26.12.1.2964**

The 26.12 section of the changelog was still marked *in progress* when this lab
was written. It then listed 51 backward incompatible changes, 31 new features,
103 experimental features, 372 performance improvements, 168 improvements and
772 bug fixes (entries counted in the
[changelog](https://github.com/ClickHouse/ClickHouse/blob/master/CHANGELOG.md#2612),
read 2026-12-20). Among the new features: the `Iceberg`, `Unity` and `Glue`
catalogs of `DataLakeCatalog` are GA and on by default, the AI assistant of
`clickhouse-client` became an agent, and there are new formats (`Chart`,
`XLSX`, `PCAP`, `LaTeX`), `Int512` types and a queryable `system.changelog`.

This lab takes five that you can see working in a single container, and asks
of each what it actually does, not just whether it parses.

| Lab | Feature | Why it is here |
|-----|---------|----------------|
| [01](01-chart.sql) | `FORMAT Chart` | A query result drawn as a chart: text in a terminal, SVG over HTTP, and what it refuses to draw |
| [02](02-xlsx.sql) | `XLSX` in and out | What each type becomes in a sheet, what schema inference gives back, ranges and sheets, `INTO OUTFILE` over HTTP |
| [03](03-partition-keys.sql) | `ATTACH` / `MOVE PARTITION` across partition keys | Daily partitions into a monthly table or one without a key, by hard link |
| [04](04-intersect-aggregations.sql) | `intersectAggregations` | Retention from stored daily user states, exact and approximate |
| [05](05-limit-by-spill.sql) | `LIMIT BY` spilling to disk | 20 million keys under a 1 GB limit: fails before, finishes now |

### Quick start

```bash
./00-setup.sh                    # brings up ClickHouse 26.12 via local/oss-docker
./01-chart.sh                    # HTTP parts use $CH_HTTP, default http://localhost:8123
./02-xlsx.sh
./03-partition-keys.sh
./04-intersect-aggregations.sh
./05-limit-by-spill.sh           # 60 million rows, about 15 s
```

Each `NN-*.sh` pipes the matching `.sql` into `clickhouse-client`, then runs
the statements that are *supposed* to fail, one connection each, and the HTTP
calls. Read the SQL — the comments are the lab. Files the scripts produce go to
`out/` (ignored by git).

None of the five needs an experimental setting.

**This run** (2026-12-20): the official image `clickhouse/clickhouse-server:26.12`
(26.12.1.2964) as a standalone container named `clickhouse-26-12` with HTTP on
port 2612, because 8123 was taken by another stack on the same machine; so
`CH_HTTP=http://localhost:2612`. `00-setup.sh` itself was not run. Docker VM
16 GiB. Full log: [results/2026-12-20-26.12.1.2964.txt](results/2026-12-20-26.12.1.2964.txt).

---

### 01 · `FORMAT Chart`

```sql
SELECT toStartOfInterval(t, INTERVAL 30 MINUTE) AS time, service, round(quantile(0.95)(ms)) AS p95_ms
FROM lab01.requests GROUP BY time, service ORDER BY time
FORMAT Chart
```

The format picks the chart from the result: a time or number first column gives
a line chart, a String first column a bar chart, two numeric columns a scatter
plot, and `chart_type = 'heatmap'` draws tiles. A String column next to the
numbers splits the series. `chart_x`, `chart_y`, `chart_series`, `chart_value`
and `chart_title` override the choices.

What it draws depends on where the output goes. `chart_output = 'auto'` means
Unicode text **only when the output is a terminal**: the same query piped into
`clickhouse-client`, as these scripts do, gives SVG markup. So the `.sql` sets
`chart_output = 'unicode'`. Over HTTP the query above came back as
`Content-Type: image/svg+xml` and `X-ClickHouse-Format: Chart`: a 19,616-byte
SVG with three polylines and 144 hover tooltips, light and dark styles built in.

<img src="images/01-latency.svg" width="800" height="400" alt="Line chart titled p95 latency per 30 minutes in ms for 2026-12-19: payment flat near 62, cart and checkout near 47, and checkout jumping to about 228 between 14:00 and 16:00">

The same release makes `Content-Type` follow the format settings:
`JSONEachRow` is `application/x-ndjson`, and with
`output_format_json_array_of_rows = 1` it is `application/json`.

Two refusals, both on purpose:

| Query | Result |
|-------|--------|
| 2,000,000 rows | `Code: 158`: more than `chart_max_rows` (1,000,000). The message says why: a chart of part of the data would mislead; aggregate in the query |
| only a String column | `Code: 36`: needs at least one numeric column for the Y axis |

---

### 02 · `XLSX`

`INSERT INTO FUNCTION file('lab02.xlsx', 'XLSX') SELECT …` wrote one sheet with
a bold, frozen header row. Unzipping the file shows what each type became:

| Column | ClickHouse type | Cell |
|--------|-----------------|------|
| `id`, `big`, `amount` | `UInt64`, `UInt64` above 2^53, `Decimal64(4)` | number: `9007199254740993`, `1234.5678` |
| `d` | `Date` | number `46376` with format `yyyy-mm-dd` |
| `ts` | `DateTime64(3, 'UTC')` | number `46376.4244484375` with format `yyyy-mm-dd hh:mm:ss.000`: wall-clock time, no time zone |
| `code` | `String` `'00123'` | string: the leading zeros stay |
| `maybe` | `Nullable(String)` | NULL is no cell at all |
| `flag` | `Bool` | number `1` / `0` |
| `arr` | `Array(UInt8)` | string `[1,2]` |

Reading it back with schema inference, every column is `Nullable`; `Decimal`
came back as `Float64`, `Bool` as `Int64`, `Date` as `Date32` and the array as
a `String`. ClickHouse read `9007199254740993` back exactly, digit for digit.
Excel itself keeps 15 significant digits
([Excel specifications and limits](https://support.microsoft.com/en-us/office/excel-specifications-and-limits-1672b34d-7043-467e-8e27-269d656771c3);
not tested here), so a file meant for people should carry such IDs as strings.
An explicit structure in `file(…, 'XLSX', 'id UInt64, … flag Bool, arr Array(UInt8)')`
gave every original type back.

`input_format_excel_range = 'B2:C3'` read two cells wide and two rows down,
with columns `c1`, `c2` (the range has no header). `'B1:C'` with
`input_format_excel_header = '1'` read to the end with the names. 1,100,000 rows
went to two sheets: `Sheet1` with 1,048,575 data rows (the limit of a sheet is
1,048,576 rows, header included) and `Sheet1 (2)` with 51,425;
`input_format_excel_sheet` takes the name or the index `'2'`.

Over HTTP, `… INTO OUTFILE 'report.xlsx'` is now a download:
`Content-Type: application/vnd.openxmlformats-officedocument.spreadsheetml.sheet`
and `Content-Disposition: attachment; filename="report.xlsx"`, format taken from
the file name.

---

### 03 · `ATTACH` / `MOVE PARTITION` across partition keys

```sql
ALTER TABLE monthly ATTACH PARTITION '2026-11-30' FROM daily;   -- PARTITION BY toDate(t) → toYYYYMM(t)
ALTER TABLE daily MOVE PARTITION '2026-12-01' TO TABLE archive; -- → no partition key
```

Until 26.12 both needed the same partition key. Now the destination key may be
coarser, as long as every row of the source partition falls in one destination
partition (found from the part's min-max index):

| Step | Result |
|------|--------|
| `daily`, three days | one part per day: 1,036,800 rows and 63.7 MiB on the first two days, 926,400 rows and 57.0 MiB on the third (2026-12-02) |
| `ATTACH` one day into `monthly` | partition `202611`, part `202611_1_1_1`, 1,036,800 rows. **1 ms, 1.29 KiB written** |
| `MOVE` one day into `archive` | partition `tuple()`, part `all_1_1_1`. 1 ms, 1.79 KiB written. `daily` keeps an empty part (0 rows, 135 B) covering the moved one |
| insert 1,000 rows for 2026-11-15 into `monthly`, `OPTIMIZE FINAL` | one part, 1,037,800 rows: the attached part merges like any other |

The bytes written are the new part's metadata; the 63.7 MiB of column data is
hard-linked. Refused:

| Destination | Result |
|-------------|--------|
| `PARTITION BY toStartOfHour(t)` (finer) | `Code: 36`: cannot prove that all rows belong to one part |
| same keys but `ORDER BY t` | `Code: 36`: tables have different ordering |

One trap the lab ran into: `CREATE TABLE monthly AS daily ENGINE = MergeTree ORDER BY …`
keeps `daily`'s `PARTITION BY` unless you write one, so the tables here are
written out in full.

---

### 04 · `intersectAggregations`

Eight days of 1,000,000 users each, consecutive days sharing 950,000; one row
per day of `uniqExact`, `uniq`, `uniqTheta` and `groupBitmap` states.

| Day 1 ∩ day 8 | Users |
|---------------|-------|
| exact (`INTERSECT` over the raw rows) | 650,000 |
| `uniqExact` states | **650,000** |
| `groupBitmap` states | **650,000** |
| `uniq` states | 651,006 (+0.15 %) |
| `uniqTheta` states | 652,388 (+0.37 %) |

The result is a state of the same type (`AggregateFunction(uniqExact, UInt64)`),
so it can be finalized, merged or intersected again. A retention row for the
day-1 cohort came from the stored states alone: 100, 95, 90 … 65 %. Three states
at once (days 1, 4, 8) gave 650,000. Refused: states of two different functions
(`Code: 43`, must be the same aggregate function) and a function without set
semantics such as `sum` (`Code: 43`).

---

### 05 · `LIMIT BY` spilling to disk

`LIMIT 2 BY k` over 60 million rows and 20 million keys, the checksum of the
result the same in every run:

| Run | Time | Peak memory | Spill files | Spilled (compressed) |
|-----|------|-------------|-------------|----------------------|
| in memory (`max_bytes_ratio_before_external_limit_by = 0`) | 2.1 s | **1.63 GiB** | 0 | — |
| `max_bytes_before_external_limit_by = 50000000` | 3.1 s | **76.3 MiB** | 17 | 458.6 MiB |
| `max_memory_usage = 1 GB`, defaults | 3.5 s | 476.9 MiB | 4 | 261.4 MiB |
| `max_memory_usage = 1 GB`, spilling off | — | — | — | **`Code: 241` MEMORY_LIMIT_EXCEEDED**, would use 1.63 GiB |

The default ratio (0.5 of the memory available to the query) is what turns the
last row into the one above it: with no setting changed, a query that used to
fail at its memory limit now spills and finishes, about 1.7× slower than in
memory. With `ORDER BY k DESC, v LIMIT 1 BY k`, spilling and in-memory runs
returned the same first five rows in the same order. The spill shows in
`ProfileEvents` as `ExternalLimitByWritePart`, `ExternalLimitByMerge` and
`ExternalLimitByCompressedBytes`.

---

### Side note: `system.changelog`

26.12 adds a `system.changelog` table with one row per changelog entry. In
26.12.1.2964 it ends at 26.11 (1,702 rows for 26.11, the same counts per
category as the published changelog): the build does not include its own
release, whose changelog was still in progress.

---

## 한국어

**2026-12-19 릴리스(v26.12.1.2964-stable) · 26.12.1.2964에서 검증**

이 실습을 쓸 때 changelog의 26.12 항목은 아직 *in progress* 상태였습니다. 그 시점에
하위 호환이 깨지는 변경 51개, 새 기능 31개, 실험 기능 103개, 성능 개선 372개, 개선 168개,
버그 수정 772개가 있었습니다(2026-12-20에
[changelog](https://github.com/ClickHouse/ClickHouse/blob/master/CHANGELOG.md#2612)
항목 수를 셈). 새 기능으로는 `DataLakeCatalog`의 `Iceberg`, `Unity`, `Glue` 카탈로그가
GA가 되어 기본으로 켜졌고, `clickhouse-client`의 AI 도우미가 에이전트가 됐으며, 새 포맷
(`Chart`, `XLSX`, `PCAP`, `LaTeX`)과 `Int512` 타입, 조회할 수 있는 `system.changelog`가
추가됐습니다.

이 실습은 컨테이너 하나에서 눈으로 확인할 수 있는 다섯 가지를 골라, 문법이 통하는지가
아니라 실제로 무엇을 하는지를 봅니다.

| 랩 | 기능 | 고른 이유 |
|----|------|-----------|
| [01](01-chart.sql) | `FORMAT Chart` | 쿼리 결과를 차트로 그림: 터미널에서는 텍스트, HTTP로는 SVG, 그리고 그리기를 거부하는 경우 |
| [02](02-xlsx.sql) | `XLSX` 입출력 | 타입별로 시트에 무엇이 들어가는지, 스키마 추론이 무엇을 돌려주는지, 범위와 시트, HTTP의 `INTO OUTFILE` |
| [03](03-partition-keys.sql) | 파티션 키가 다른 테이블 사이의 `ATTACH` / `MOVE PARTITION` | 일별 파티션을 월별 테이블이나 키 없는 테이블로, 하드 링크로 |
| [04](04-intersect-aggregations.sql) | `intersectAggregations` | 저장해 둔 일별 사용자 상태로 리텐션 계산, 정확값과 근사값 |
| [05](05-limit-by-spill.sql) | `LIMIT BY` 디스크 스필 | 1 GB 제한에서 키 2천만 개: 예전에는 실패, 이제는 끝까지 실행 |

### 빠른 시작

```bash
./00-setup.sh                    # local/oss-docker로 ClickHouse 26.12 기동
./01-chart.sh                    # HTTP 부분은 $CH_HTTP 사용, 기본값 http://localhost:8123
./02-xlsx.sh
./03-partition-keys.sh
./04-intersect-aggregations.sh
./05-limit-by-spill.sh           # 6천만 행, 약 15초
```

각 `NN-*.sh`는 같은 이름의 `.sql`을 `clickhouse-client`에 넣은 뒤, *실패해야 하는*
구문을 연결 하나씩 따로 실행하고 HTTP 호출도 합니다. SQL의 주석이 실습 내용입니다.
스크립트가 만드는 파일은 `out/`(git 제외)에 남습니다.

다섯 가지 모두 실험 설정이 필요 없습니다.

**이번 실행**(2026-12-20): 공식 이미지 `clickhouse/clickhouse-server:26.12`(26.12.1.2964)를
`clickhouse-26-12`라는 단독 컨테이너로 띄우고 HTTP를 2612 포트에 열었습니다. 같은 머신의
다른 스택이 8123을 쓰고 있었기 때문이며, 그래서 `CH_HTTP=http://localhost:2612`로
실행했습니다. `00-setup.sh` 자체는 실행하지 않았습니다. Docker VM 16 GiB. 전체 기록:
[results/2026-12-20-26.12.1.2964.txt](results/2026-12-20-26.12.1.2964.txt).

---

### 01 · `FORMAT Chart`

```sql
SELECT toStartOfInterval(t, INTERVAL 30 MINUTE) AS time, service, round(quantile(0.95)(ms)) AS p95_ms
FROM lab01.requests GROUP BY time, service ORDER BY time
FORMAT Chart
```

차트 종류는 결과를 보고 정합니다. 첫 열이 시간이나 숫자면 선 그래프, String이면 막대
그래프, 숫자 열 두 개면 산점도이고, `chart_type = 'heatmap'`이면 타일을 그립니다. 숫자 옆의
String 열은 계열을 나눕니다. `chart_x`, `chart_y`, `chart_series`, `chart_value`,
`chart_title`로 선택을 바꿀 수 있습니다.

무엇을 그리는지는 출력이 어디로 가는지에 달려 있습니다. `chart_output = 'auto'`는 **출력이
터미널일 때만** Unicode 텍스트입니다. 이 스크립트처럼 같은 쿼리를 `clickhouse-client`에
파이프로 넣으면 SVG 마크업이 나옵니다. 그래서 `.sql`에는 `chart_output = 'unicode'`를
넣었습니다. HTTP로 보낸 위 쿼리는 `Content-Type: image/svg+xml`,
`X-ClickHouse-Format: Chart`로 돌아왔습니다. 19,616바이트 SVG에 선 세 개, 마우스를 올리면
보이는 툴팁 144개가 있고, 밝은 테마와 어두운 테마 스타일이 들어 있습니다.

<img src="images/01-latency.svg" width="800" height="400" alt="2026-12-19의 30분 단위 p95 지연(ms) 선 그래프. payment는 62 근처에서 평평하고 cart와 checkout은 47 근처이며, checkout만 14:00부터 16:00 사이에 약 228로 뛴다">

같은 릴리스에서 `Content-Type`이 포맷 설정을 따르게 됐습니다. `JSONEachRow`는
`application/x-ndjson`이고, `output_format_json_array_of_rows = 1`이면
`application/json`입니다.

일부러 거부하는 경우 두 가지:

| 쿼리 | 결과 |
|------|------|
| 2,000,000행 | `Code: 158`: `chart_max_rows`(1,000,000) 초과. 이유도 메시지에 있습니다. 데이터 일부만 그린 차트는 오해를 부르니 쿼리에서 집계하라는 것 |
| String 열만 있음 | `Code: 36`: Y축에 쓸 숫자 열이 하나 이상 필요 |

---

### 02 · `XLSX`

`INSERT INTO FUNCTION file('lab02.xlsx', 'XLSX') SELECT …`는 굵게 표시되고 고정된 헤더 행이
있는 시트 하나를 썼습니다. 파일 압축을 풀어 보면 타입별로 다음과 같이 들어갔습니다.

| 열 | ClickHouse 타입 | 셀 |
|----|-----------------|-----|
| `id`, `big`, `amount` | `UInt64`, 2^53보다 큰 `UInt64`, `Decimal64(4)` | 숫자: `9007199254740993`, `1234.5678` |
| `d` | `Date` | 숫자 `46376`, 서식 `yyyy-mm-dd` |
| `ts` | `DateTime64(3, 'UTC')` | 숫자 `46376.4244484375`, 서식 `yyyy-mm-dd hh:mm:ss.000`: 시간대 없는 벽시계 시각 |
| `code` | `String` `'00123'` | 문자열: 앞자리 0이 유지됨 |
| `maybe` | `Nullable(String)` | NULL은 셀 자체가 없음 |
| `flag` | `Bool` | 숫자 `1` / `0` |
| `arr` | `Array(UInt8)` | 문자열 `[1,2]` |

스키마 추론으로 다시 읽으면 모든 열이 `Nullable`이고, `Decimal`은 `Float64`, `Bool`은
`Int64`, `Date`는 `Date32`, 배열은 `String`으로 돌아왔습니다. ClickHouse는
`9007199254740993`을 한 자리도 틀리지 않고 그대로 읽었습니다. Excel은 유효 숫자 15자리만
유지하므로([Excel specifications and limits](https://support.microsoft.com/en-us/office/excel-specifications-and-limits-1672b34d-7043-467e-8e27-269d656771c3),
여기서 확인하지는 않음), 사람이 열어 볼 파일이라면 이런 ID는 문자열로 넣는 편이 안전합니다.
`file(…, 'XLSX', 'id UInt64, … flag Bool, arr Array(UInt8)')`처럼 구조를 지정하면 원래 타입이
모두 돌아왔습니다.

`input_format_excel_range = 'B2:C3'`은 두 칸 너비, 두 행을 읽었고 열 이름은 `c1`, `c2`였습니다
(범위에 헤더가 없음). `'B1:C'`에 `input_format_excel_header = '1'`을 주면 끝까지 이름과 함께
읽습니다. 1,100,000행은 시트 두 개로 나뉘었습니다. `Sheet1`에 데이터 1,048,575행(시트 한 장의
한도는 헤더 포함 1,048,576행), `Sheet1 (2)`에 51,425행입니다. `input_format_excel_sheet`에는
이름이나 인덱스 `'2'`를 줄 수 있습니다.

HTTP에서 `… INTO OUTFILE 'report.xlsx'`는 이제 다운로드입니다.
`Content-Type: application/vnd.openxmlformats-officedocument.spreadsheetml.sheet`,
`Content-Disposition: attachment; filename="report.xlsx"`이고, 포맷은 파일 이름에서 정합니다.

---

### 03 · 파티션 키가 다른 테이블 사이의 `ATTACH` / `MOVE PARTITION`

```sql
ALTER TABLE monthly ATTACH PARTITION '2026-11-30' FROM daily;   -- PARTITION BY toDate(t) → toYYYYMM(t)
ALTER TABLE daily MOVE PARTITION '2026-12-01' TO TABLE archive; -- → 파티션 키 없음
```

26.12 전에는 둘 다 파티션 키가 같아야 했습니다. 이제는 원본 파티션의 모든 행이 대상의 한
파티션에 들어가기만 하면(파트의 min-max 인덱스로 판단) 대상 키가 더 굵어도 됩니다.

| 단계 | 결과 |
|------|------|
| `daily`, 사흘치 | 하루에 파트 하나: 앞의 이틀은 1,036,800행·63.7 MiB, 셋째 날(2026-12-02)은 926,400행·57.0 MiB |
| 하루를 `monthly`로 `ATTACH` | 파티션 `202611`, 파트 `202611_1_1_1`, 1,036,800행. **1 ms, 1.29 KiB 기록** |
| 하루를 `archive`로 `MOVE` | 파티션 `tuple()`, 파트 `all_1_1_1`. 1 ms, 1.79 KiB 기록. `daily`에는 옮겨 간 파트를 덮는 빈 파트(0행, 135 B)가 남음 |
| `monthly`에 2026-11-15 1,000행을 넣고 `OPTIMIZE FINAL` | 파트 하나, 1,037,800행: 붙인 파트도 다른 파트처럼 병합됨 |

기록된 바이트는 새 파트의 메타데이터이고, 63.7 MiB의 열 데이터는 하드 링크입니다.
거부되는 경우:

| 대상 | 결과 |
|------|------|
| `PARTITION BY toStartOfHour(t)`(더 잘게) | `Code: 36`: 모든 행이 한 파트에 속한다고 증명할 수 없음 |
| 키는 같고 `ORDER BY t` | `Code: 36`: 정렬 순서가 다름 |

실습 중에 걸린 함정 하나: `CREATE TABLE monthly AS daily ENGINE = MergeTree ORDER BY …`는
`PARTITION BY`를 따로 쓰지 않으면 `daily`의 것을 그대로 가져옵니다. 그래서 여기서는 테이블을
모두 풀어서 정의했습니다.

---

### 04 · `intersectAggregations`

하루 1,000,000명씩 8일, 이웃한 날은 950,000명이 겹칩니다. 하루에 한 행씩 `uniqExact`,
`uniq`, `uniqTheta`, `groupBitmap` 상태를 저장했습니다.

| 1일 ∩ 8일 | 사용자 수 |
|-----------|-----------|
| 정확값(원본 행에 `INTERSECT`) | 650,000 |
| `uniqExact` 상태 | **650,000** |
| `groupBitmap` 상태 | **650,000** |
| `uniq` 상태 | 651,006(+0.15 %) |
| `uniqTheta` 상태 | 652,388(+0.37 %) |

결과는 같은 타입의 상태(`AggregateFunction(uniqExact, UInt64)`)이므로 마무리하거나, 병합하거나,
다시 교집합을 낼 수 있습니다. 1일 코호트의 리텐션 행은 저장된 상태만으로 나왔습니다: 100, 95,
90 … 65 %. 상태 세 개(1일, 4일, 8일)를 한 번에 넣으면 650,000이었습니다. 거부되는 경우: 서로 다른
함수의 상태(`Code: 43`, 같은 집계 함수여야 함), `sum`처럼 집합 의미가 없는 함수(`Code: 43`).

---

### 05 · `LIMIT BY` 디스크 스필

6천만 행, 키 2천만 개에 `LIMIT 2 BY k`. 결과 체크섬은 모든 실행에서 같았습니다.

| 실행 | 시간 | 최대 메모리 | 스필 파일 | 스필(압축) |
|------|------|-------------|-----------|------------|
| 메모리에서(`max_bytes_ratio_before_external_limit_by = 0`) | 2.1초 | **1.63 GiB** | 0 | — |
| `max_bytes_before_external_limit_by = 50000000` | 3.1초 | **76.3 MiB** | 17 | 458.6 MiB |
| `max_memory_usage = 1 GB`, 기본값 | 3.5초 | 476.9 MiB | 4 | 261.4 MiB |
| `max_memory_usage = 1 GB`, 스필 끔 | — | — | — | **`Code: 241` MEMORY_LIMIT_EXCEEDED**, 1.63 GiB가 필요했음 |

마지막 행을 바로 위 행으로 바꾸는 것이 기본 비율(쿼리가 쓸 수 있는 메모리의 0.5)입니다. 설정을
하나도 바꾸지 않아도, 메모리 한도에서 실패하던 쿼리가 이제는 스필하고 끝까지 실행됩니다.
메모리에서 할 때보다 1.7배쯤 느립니다. `ORDER BY k DESC, v LIMIT 1 BY k`에서도 스필한 실행과
메모리 실행이 같은 첫 다섯 행을 같은 순서로 돌려주었습니다. 스필은 `ProfileEvents`의
`ExternalLimitByWritePart`, `ExternalLimitByMerge`, `ExternalLimitByCompressedBytes`에 남습니다.

---

### 덧붙임: `system.changelog`

26.12에는 changelog 항목마다 한 행인 `system.changelog` 테이블이 생겼습니다. 26.12.1.2964에서는
26.11까지만 들어 있습니다(26.11은 1,702행, 범주별 개수는 공개된 changelog와 같음). 빌드에는
아직 작성 중이던 자기 릴리스의 changelog가 들어 있지 않습니다.
