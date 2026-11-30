# ClickHouse 26.11

[English](#english) | [한국어](#한국어)

---

## English

**Released 2026-11-24 · verified here against 26.11.5.8**

The 26.11 changelog lists 48 backward incompatible changes, 40 new features,
54 experimental features, 364 performance improvements and 932 bug fixes
(entries counted in the
[changelog](https://github.com/ClickHouse/ClickHouse/blob/master/CHANGELOG.md#2611),
read 2026-11-29). The release webinar leads with `INSERT … RETURNING`,
high-cardinality `GROUP BY` and parallel `DISTINCT`, cost-based join planning,
faster window functions, the Vortex format and quotas over profile events.

This lab takes five that you can see working in a single container, and asks
of each what it actually does, not just whether it parses.

| Lab | Feature | Why it is here |
|-----|---------|----------------|
| [01](01-insert-returning.sql) | `INSERT … RETURNING (SELECT …)` | Generated values back from the insert itself — and three places where it does not behave the way you would guess |
| [02](02-profile-event-quotas.sql) | Quotas over any profile event | Budgets on `SelectedRows`, `NetworkSendBytes`, CPU time, and when they refuse a query compared with the old `read_rows` |
| [03](03-vortex.sql) | `Vortex` input/output format | A round trip next to Parquet: size, types, results, and the UTF-8 rule |
| [04](04-high-cardinality-aggregation.sql) | Adaptive aggregator, parallel `DISTINCT`, radix `uniqExact` | 17 million groups, each new setting on and off |
| [05](05-sort-aware-joins.sql) | `dpsub` join ordering with interesting orders | A join on the sorting key becomes a merge join with no hash table |

### Quick start

```bash
./00-setup.sh                 # brings up ClickHouse 26.11 via local/oss-docker
./01-insert-returning.sh
./02-profile-event-quotas.sh
./03-vortex.sh
./04-high-cardinality-aggregation.sh   # 40 million rows, 18 timed queries
./05-sort-aware-joins.sh               # two 20-million-row tables
```

Each `NN-*.sh` pipes the matching `.sql` into `clickhouse-client`, then runs
the statements that are *supposed* to fail, one connection each. An error stops
a `.sql` file at that line, so every `.sql` here is exception-free and every
refusal lives in its `.sh`. Read the SQL — the comments are the lab.

None of the five needs an experimental setting: everything here is on by default
in 26.11.

---

### 01 · `INSERT … RETURNING`

```sql
CREATE TABLE ev (
    id       UUID DEFAULT generateUUIDv7(),
    created  DateTime64(3) DEFAULT now64(3),
    name     String,
    name_len UInt32 MATERIALIZED length(name),
    slug     String ALIAS lower(name)
) ENGINE = MergeTree ORDER BY id;

INSERT INTO ev (name) RETURNING (SELECT id, created, name, name_len FROM ev)
VALUES ('Alice'), ('Bob');
```

The insert streams back a result set computed from the rows it wrote, so the
client gets the server-generated `UUID`, timestamp and `MATERIALIZED` value
without a second query. Inside the `RETURNING` query, the target table's name
means **this insert's rows only**: with 2 rows already in `ev`, an insert of 3
with `RETURNING (SELECT count() FROM ev)` returns `3`, not `5`. `FROM` can be
left out. `ALIAS` columns, `WHERE`, a `JOIN` to another table and
`IN (SELECT … FROM other)` all work, and a materialized view on the target
still fires.

What the run on 26.11.5.8 showed beyond that:

| Case | Result |
|------|--------|
| `INSERT … SELECT` of 10 rows in blocks of 3, `RETURNING (SELECT count() …)` | One row, `10` — one result for the whole insert, not one per block |
| `RETURNING (SELECT count() FROM v)` where `v` is a view over the target | The table's count **before** the insert (`13`, same as the `SELECT count()` just before). A view reads the table, not the inserted rows |
| The target named twice (`FROM ev AS a, ev AS b`) | `Code: 48 NOT_IMPLEMENTED` — the data *can be read only once in a query* |
| `async_insert = 1` with `RETURNING` | The rows come back and are in the table at once, even with `wait_for_async_insert = 0` and a 60 s busy timeout. `ProfileEvents['AsyncInsertQuery']` is `0` for it and `1` for the same insert without `RETURNING`: **`async_insert` is silently ignored** |
| `SETTINGS` placement | After `RETURNING (…)`, before `VALUES`. `INSERT INTO t SETTINGS … RETURNING` is a syntax error |

**It is not atomic.** Ten rows in blocks of 3 with
`RETURNING (SELECT k, throwIf(k = 8) FROM t2)` fail with `Code: 395` — and
`SELECT count() FROM t2` afterwards is `6`: the two blocks before the failing
one were committed (`max_threads = 1`; with several threads a run kept `0`, so
how much is kept depends on scheduling). When the failure is in the only block,
nothing is kept. An exception in `RETURNING` does not roll the insert back; a
client that retries on error must expect partial data.

---

### 02 · Quotas over profile events

```sql
CREATE QUOTA q_rows FOR INTERVAL 1 hour MAX SelectedRows = 25000000 TO quota_rows;
CREATE QUOTA q_net  FOR INTERVAL 1 day
    MAX NetworkSendBytes = '100M', OSCPUVirtualTimeMicroseconds = 600000000 TO quota_net;
```

The name after `MAX` can now be any event in `system.events`. `'100M'` is
stored as `100000000` (`SHOW CREATE QUOTA`). Limits are in the new
`max_profile_events` Map of `system.quota_limits`, usage in `profile_events`
of `system.quotas_usage`. An unknown name is `Code: 62`, *Quota limit cannot be
set for `NoSuchEvent`*.

The lab spends each budget with a query that reads all 10 million rows of
`lab02.big`, a separate connection per run, and prints the usage after each:

| Run | `SelectedRows = 25M` (new) | `read_rows = 25M` (classic) |
|-----|----------------------------|-----------------------------|
| 1 | ok · 10,000,000 | ok · 10,000,000 |
| 2 | ok · 20,000,000 | ok · 20,000,000 |
| 3 | **ok** · 30,000,000 | **`Code: 201`** part-way · 25,701,632 |
| 4 | `Code: 201` · 30,000,000 | `Code: 201` · 26,291,456 |

The two behave differently at the limit. The profile-event quota let the query
that crossed it **finish** — usage ended at 30M against a 25M limit — and
refused the next. The classic `read_rows` quota aborted the crossing query
while it ran, and a refused query still read a little (usage kept growing).
Plan budgets accordingly: with a profile-event quota, the overshoot can be one
whole query.

Once over, a 10-row read from `numbers(10)` was refused too, but `SELECT 1` and
`SELECT count() FROM system.one` still ran. The network quota behaved the same
way: 4 million rows sent twice (91.2M, then 182.6M bytes against 100M), the
third refused.

---

### 03 · The Vortex format

```sql
INSERT INTO FUNCTION file('lab03_logs.vortex', 'Vortex') SELECT * FROM lab03.logs;
SELECT count(), sum(latency_ms), uniqExact(url) FROM file('lab03_logs.vortex', 'Vortex');
```

The same 2 million web-log rows written three ways (sizes from the `_size`
virtual column, cross-checked with `ls -l`):

| File | Bytes |
|------|-------|
| Parquet (default `zstd`) | 24,920,780 |
| Vortex (default: `String` as `Utf8`) | 35,853,020 |
| Vortex with `output_format_vortex_string_as_string = 0` (`Binary`) | 128,174,252 |

On this data Vortex is about 1.4 times the size of zstd Parquet. The changelog's
claim is about `Utf8` against `Binary` inside Vortex, and that holds here by a
factor of 3.5–3.6. The sizes are not byte-stable between runs of the same SQL: the
run through `00-setup.sh` wrote 36,075,812 (Vortex), 125,684,548 (Binary) and
24,923,593 (Parquet) bytes. Vortex moved by up to a few percent (34.2 MB in
the first probe), Parquet by a few kilobytes.

The round trip keeps the data — count, sum and distinct count equal the source
table — and the types, except that `DateTime` comes back as
`DateTime64(0, 'UTC')` (Parquet gives `DateTime64(3, 'UTC')`). Filters and
`empty`/`notEmpty` work on the file.

The `Utf8` default has a rule: a `String` that is not valid UTF-8 (the byte
`0xFF` here) fails with `Code: 117`, and the message names the fix. With the
setting at `0` it is written as `Binary` and reads back as `String` `FF`.

---

### 04 · High-cardinality `GROUP BY`, `DISTINCT`, `count(DISTINCT)`

Three settings, all on by default in 26.11, over 40 million rows with
17,291,572 distinct `user_id` values. Each query ran three times on and three
times off; peak memory and minimum duration from `system.query_log`, for
the two full runs in **Verified** (the hol container, then `00-setup.sh`):

| Query | Setting | Peak memory on → off | Min time on → off, run 1 · run 2 |
|-------|---------|----------------------|----------------------------------|
| `SELECT DISTINCT user_id` | `allow_parallel_distinct` | 424–481 MiB → 768–775 MiB | 585 → 1,947 ms · 380 → 1,174 ms |
| `SELECT user_id, count() … GROUP BY user_id` | `enable_adaptive_aggregator` | 458–460 MiB → 2.75 GiB | 174 → 1,822 ms · 173 → 312 ms |
| `SELECT count(DISTINCT user_id)` | `optimize_uniq_exact_radix_partitioning` | 371–380 MiB → 1.52–1.65 GiB | 194 → 811 ms · 83 → 370 ms |

Measured in Docker Desktop on an Apple M4 Pro (12 CPUs, 16 GB given to the VM).
The memory was the same in both runs; the times were not — the `GROUP BY` with
the setting off took 1,822 ms in one run and 312 ms in the other. Every pair
was faster with the setting on, but by how much depends on the run, so the
memory is the reliable number here. The results are identical either way: the
same 17,291,572 groups, 40,000,000 rows and checksum on and off.

The `GROUP BY` memory is the number to note: 2.75 GiB down to under 0.5 GiB
for the same answer. `count_distinct_optimization`, the old rewrite of
`count(DISTINCT)` into a `GROUP BY`, is obsolete in 26.11 for this reason.

---

### 05 · The join algorithm chosen from the sort order

```sql
-- orders and payments: 20 million rows each, both ORDER BY order_id
SELECT count(), sum(o.amount) FROM orders o JOIN payments p ON p.order_id = o.order_id;
```

`dpsub` is now the default join-order algorithm
(`query_plan_optimize_join_order_algorithm = 'dpsub,greedy'`), and with
`query_plan_join_order_use_interesting_orders = 1` it weighs the tables' sort
order: two `MergeTree` tables joined on their sorting key are read in order and
merged.

| Plan | `Algorithm` in `EXPLAIN` | Min time · peak memory |
|------|--------------------------|------------------------|
| Default | `FullSortingMergeJoin` (`JOIN YShaped`) | 115 ms · 56.6 MiB |
| `query_plan_join_order_use_interesting_orders = 0` | `SpillingHashJoin(HashJoin)` | 242 ms · 1.20 GiB |
| `query_plan_optimize_join_order_algorithm = 'greedy'` | `SpillingHashJoin(HashJoin)` | 335 ms · 1.19 GiB |

Run 1 is in the table. The run through `00-setup.sh` gave 128 ms · 51.6 MiB
for the merge join and 740 / 495 ms · 1.19–1.20 GiB for the two hash plans.
Same machine and caveat as lab 04: the times moved, the memory gap — about
55 MiB against 1.2 GiB — did not.

Where it does not apply, the plan stays a hash join: a key that is not the left
table's sorting key (`orders.customer_id = customers.customer_id`), and keys of
different types (`UInt64` against a `UInt32` copy of `payments`, which the plan
shows as `CAST(order_id AS UInt64)`). In a three-table join the sorted pair is
merged and the dimension is hash-joined on top.

---

### Also in 26.11, not covered by these labs

Where a row says *checked*, it was run on 26.11.5.8 in a separate container.
Everything else is from the changelog.

**Breaking changes worth reading before an upgrade**

| | |
|---|---|
| **Outbound TLS verifies the host name** | `clickhouse-client --secure`, `remoteSecure`, secure `Distributed`, secure Keeper and HTTPS clients (`s3`, `url`, HTTP dictionaries, JWT endpoints) now check that the certificate names the host. An endpoint reached by IP or by a name the certificate does not list starts failing |
| **`KILL QUERY` / `KILL MUTATION` that match nothing throw** | `kill_throw_if_noop` defaults to `true`. *Checked*: `KILL QUERY WHERE query_id = 'nope'` → `Code: 785`. Scripts that kill "if running" need the setting off or a `compatibility` below `26.11` |
| `toStartOfInterval` keeps the argument's type | Also `time_bucket` and `date_bin`. *Checked*: a `DateTime` with `INTERVAL 1 month` is `DateTime`, no longer `Date` |
| `parallel_hash` is an alias of `hash` | *Checked*: `join_algorithm = 'parallel_hash'` reads back as `hash`; the default is `direct,hash,ie_join` |
| `count_distinct_optimization` is obsolete | *Checked*: `is_obsolete = 1`. Lab 04 measures what replaced it |
| `LOCAL` before `JOIN` is a join qualifier | *Checked*: `t local JOIN u` is parsed as `LOCAL INNER JOIN`, so an implicit alias named `local` no longer works |
| Virtual column names are reserved in `MergeTree` | *Checked*: a column named `_part` → `Code: 44` |
| Negative `Seconds` settings are rejected | *Checked*: `SET max_execution_time = -1` → `Code: 36` |
| `system.tables` schema columns need `SHOW COLUMNS` | `create_table_query`, `engine_full`, `sorting_key` and others, like `DESCRIBE` |
| Privilege groups split out | `AI FUNCTIONS`, `HANDLER ADMIN`, and `CREATE`/`DROP` `WORKLOAD`/`RESOURCE` now need their own grants |
| `REVOKE … ON <source>('<regexp>')` | Revokes only the grant with that exact filter |
| Aliases in key, `TTL`, skip-index and constraint expressions | Rejected with `BAD_ARGUMENTS` in `CREATE` and `ALTER` |
| `clickhouse-local` keeps its data | In the user's data directory when `--path` is not given |
| `ZXC` codec format v9 | Beta now; format-v8 data must be rewritten before the upgrade |
| Legacy `DeltaLake` reader removed | Always `delta-kernel-rs` |

**New features**

| | |
|---|---|
| HTTP `PUT` uploads into tables | `PUT /database/table.CSV` |
| `filesystem_isolation` | The server moves into a mount namespace that shows only the paths its configuration needs — no shell |
| `Parquet` `GEOMETRY` / `GEOGRAPHY` | Read as geo types, with spatial pruning from `GeospatialStatistics` |
| `JSON(SHARED a UInt32, …)` | Typed paths stored together in a fixed set of files |
| `CODEC(FirstApplicable(PCO, ZSTD(3)))` | The first listed codec that applies to the column's type |
| Array combinatorics | *Checked*: `arrayCombinations([1,2,3], 2)` = `[[1,2],[1,3],[2,3]]`; also `arrayPermutations`, `arrayPartialPermutations` |
| String similarity | *Checked*: `stringSimilarityRatio('ClickHouse', 'ClickHose')` = 0.947, `editDistanceRatio('kitten', 'sitting')` = 0.571 |
| `JSONRemove` / `JSON_REMOVE` | *Checked*: `JSONRemove('{"a":1,"b":2}', '$.b')` = `{"a":1}`; the path is JSONPath — a bare `'b'` is `Code: 36` |
| `getQueryProfileEvent` | The current query's value of a profile event, per block |
| `system.connections`, `INFORMATION_SCHEMA` privilege views | For MySQL-compatible tools |
| `clickhouse-benchmark --arrival-rate` | Open-loop load at a fixed average rate |
| `used_data_skipping_indices` in `query_log` | Plus `GranulesDroppedBy*` and `PREWHERE` profile events |
| `Puffin` output, Iceberg `variant` writes | Iceberg v3 deletion vectors |

**Experimental**

| | |
|---|---|
| Distributed Cascades optimizer | Window functions with `PARTITION BY`, and `DISTINCT`, run on every node |

### Verified

Every query in the five `.sql` files was run against **26.11.5.8**
(`clickhouse/clickhouse-server:26.11`, pulled 2026-11-29) with
`.github/scripts/verify_release_lab.sh 26.11` (five OK) and
`tools/hol run local/releases/26.11` (five PASS), and every `NN-*.sh` was run
end to end against the `clickhouse-26-11` container. The numbers, plans and
error codes above are from that run. `00-setup.sh` was then run as a reader
would, through `local/oss-docker`, and the five `NN-*.sh` were run against it
again: all five exited 0 with no exception, and the quota, Vortex, plan and
memory results matched. Its last check prints *Could not verify version* while
the server is up, as in 26.10 — it looks for a version string in the reply to
`/`, which is `Ok.`.

Four things the first probe got wrong, corrected by the runs and noted in the
SQL: `RETURNING` over `INSERT … SELECT` is one result, not one per block; an
async insert with `RETURNING` is a synchronous insert, not an empty result
(the probe had put `SETTINGS` before `RETURNING`, a syntax error its output
hid); the view in lab 01 shows the count from before the insert; and the
partial commit in lab 01 needs `max_threads = 1` to be reproducible.

`generateSerialID` was the first choice of generated column for lab 01. It
needs Keeper (`Code: 139 NO_ELEMENTS_IN_CONFIG` on a single server), so the
lab uses `generateUUIDv7`.

---

## 한국어

**2026-11-24 릴리스 · 26.11.5.8에서 검증**

26.11 changelog에는 하위 호환이 깨지는 변경 48개, 새 기능 40개, 실험 기능 54개,
성능 개선 364개, 버그 수정 932개가 있습니다(2026-11-29에
[changelog](https://github.com/ClickHouse/ClickHouse/blob/master/CHANGELOG.md#2611)
항목 수를 셈). 릴리스 웨비나는 `INSERT … RETURNING`, 카디널리티가 높은 `GROUP BY`와
병렬 `DISTINCT`, 비용 기반 조인 계획, 빨라진 윈도우 함수, Vortex 포맷, profile event
기반 쿼터를 앞세웠습니다.

이 실습은 컨테이너 하나에서 눈으로 확인할 수 있는 다섯 가지를 골라, 문법이 통하는지가
아니라 실제로 무엇을 하는지를 봅니다.

| 실습 | 기능 | 다루는 이유 |
|-----|------|------------|
| [01](01-insert-returning.sql) | `INSERT … RETURNING (SELECT …)` | INSERT가 생성된 값을 바로 돌려줌 — 그리고 짐작과 다르게 동작하는 세 곳 |
| [02](02-profile-event-quotas.sql) | 임의의 profile event 쿼터 | `SelectedRows`, `NetworkSendBytes`, CPU 시간 예산이 언제 쿼리를 거부하는지, 기존 `read_rows`와 비교 |
| [03](03-vortex.sql) | `Vortex` 입출력 포맷 | Parquet 옆에서 왕복: 크기, 타입, 결과, UTF-8 규칙 |
| [04](04-high-cardinality-aggregation.sql) | adaptive aggregator, 병렬 `DISTINCT`, radix `uniqExact` | 그룹 1,700만 개, 새 설정을 켜고 끄며 비교 |
| [05](05-sort-aware-joins.sql) | interesting orders를 쓰는 `dpsub` 조인 순서 | 정렬 키로 하는 조인이 해시 테이블 없는 merge join이 됨 |

### 빠른 시작

```bash
./00-setup.sh                 # local/oss-docker로 ClickHouse 26.11 실행
./01-insert-returning.sh
./02-profile-event-quotas.sh
./03-vortex.sh
./04-high-cardinality-aggregation.sh   # 4천만 행, 측정 쿼리 18개
./05-sort-aware-joins.sh               # 2천만 행 테이블 두 개
```

각 `NN-*.sh`는 같은 이름의 `.sql`을 `clickhouse-client`에 넣은 뒤, *실패해야 하는*
문장을 연결 하나씩 따로 실행합니다. `.sql` 파일은 오류가 난 줄에서 멈추므로 여기 있는
`.sql`은 모두 예외 없이 끝나고, 거부되는 경우는 모두 `.sh`에 있습니다. SQL 주석이 곧
실습 내용이니 SQL을 읽어 보세요.

다섯 실습 모두 실험 설정이 필요 없습니다. 여기서 다루는 기능은 26.11에서 기본으로 켜져
있습니다.

---

### 01 · `INSERT … RETURNING`

```sql
CREATE TABLE ev (
    id       UUID DEFAULT generateUUIDv7(),
    created  DateTime64(3) DEFAULT now64(3),
    name     String,
    name_len UInt32 MATERIALIZED length(name),
    slug     String ALIAS lower(name)
) ENGINE = MergeTree ORDER BY id;

INSERT INTO ev (name) RETURNING (SELECT id, created, name, name_len FROM ev)
VALUES ('Alice'), ('Bob');
```

INSERT가 쓴 행으로 계산한 결과를 바로 돌려주므로, 서버가 만든 `UUID`, 타임스탬프,
`MATERIALIZED` 값을 두 번째 쿼리 없이 받습니다. `RETURNING` 쿼리 안에서 대상 테이블
이름은 **이번 INSERT의 행만** 가리킵니다. `ev`에 이미 2행이 있을 때 3행을 넣으며
`RETURNING (SELECT count() FROM ev)`를 쓰면 `5`가 아니라 `3`이 나옵니다. `FROM`은
생략할 수 있습니다. `ALIAS` 컬럼, `WHERE`, 다른 테이블과의 `JOIN`,
`IN (SELECT … FROM other)`가 모두 되고, 대상 테이블의 materialized view도 그대로
동작합니다.

26.11.5.8에서 실행해 보니 이런 점도 있었습니다.

| 경우 | 결과 |
|------|------|
| 10행을 3행 블록으로 `INSERT … SELECT`, `RETURNING (SELECT count() …)` | 한 행, `10` — 블록마다가 아니라 INSERT 전체에 결과 하나 |
| 대상 테이블 위의 뷰 `v`로 `RETURNING (SELECT count() FROM v)` | INSERT **이전**의 테이블 행 수(`13`, 바로 앞 `SELECT count()`와 같음). 뷰는 넣은 행이 아니라 테이블을 읽음 |
| 대상 테이블을 두 번 참조(`FROM ev AS a, ev AS b`) | `Code: 48 NOT_IMPLEMENTED` — *can be read only once in a query* |
| `RETURNING`과 함께 `async_insert = 1` | `wait_for_async_insert = 0`, busy timeout 60초에서도 행이 돌아오고 테이블에 바로 들어감. `ProfileEvents['AsyncInsertQuery']`가 이 INSERT는 `0`, `RETURNING` 없는 같은 INSERT는 `1`: **`async_insert`가 조용히 무시됨** |
| `SETTINGS` 위치 | `RETURNING (…)` 뒤, `VALUES` 앞. `INSERT INTO t SETTINGS … RETURNING`은 문법 오류 |

**원자적이지 않습니다.** 10행을 3행 블록으로 넣으며
`RETURNING (SELECT k, throwIf(k = 8) FROM t2)`를 쓰면 `Code: 395`로 실패하는데,
그 뒤 `SELECT count() FROM t2`는 `6`입니다. 실패한 블록 앞의 두 블록이 이미
커밋됐습니다(`max_threads = 1`. 스레드가 여럿일 때는 `0`이 남은 실행도 있어서, 얼마나
남는지는 스케줄링에 달려 있습니다). 실패가 유일한 블록에서 나면 아무것도 남지 않습니다.
`RETURNING`의 예외는 INSERT를 되돌리지 않으므로, 오류 시 재시도하는 클라이언트는 일부만
들어간 데이터를 예상해야 합니다.

---

### 02 · profile event 쿼터

```sql
CREATE QUOTA q_rows FOR INTERVAL 1 hour MAX SelectedRows = 25000000 TO quota_rows;
CREATE QUOTA q_net  FOR INTERVAL 1 day
    MAX NetworkSendBytes = '100M', OSCPUVirtualTimeMicroseconds = 600000000 TO quota_net;
```

이제 `MAX` 뒤에 `system.events`의 어떤 이벤트 이름이든 쓸 수 있습니다. `'100M'`은
`100000000`으로 저장됩니다(`SHOW CREATE QUOTA`). 한도는 `system.quota_limits`의 새
`max_profile_events` Map에, 사용량은 `system.quotas_usage`의 `profile_events`에
있습니다. 없는 이름은 `Code: 62`, *Quota limit cannot be set for `NoSuchEvent`*
입니다.

실습은 `lab02.big`의 1천만 행을 모두 읽는 쿼리로 예산을 씁니다. 실행마다 연결을 새로
열고, 실행 뒤마다 사용량을 출력합니다.

| 실행 | `SelectedRows = 25M` (신규) | `read_rows = 25M` (기존) |
|-----|----------------------------|-----------------------------|
| 1 | ok · 10,000,000 | ok · 10,000,000 |
| 2 | ok · 20,000,000 | ok · 20,000,000 |
| 3 | **ok** · 30,000,000 | 실행 중 **`Code: 201`** · 25,701,632 |
| 4 | `Code: 201` · 30,000,000 | `Code: 201` · 26,291,456 |

두 쿼터는 한도에서 다르게 동작합니다. profile event 쿼터는 한도를 넘기는 쿼리를
**끝까지 실행**하고(25M 한도에 사용량 30M) 그다음 쿼리를 거부했습니다. 기존 `read_rows`
쿼터는 넘기는 쿼리를 실행 도중에 끊었고, 거부된 쿼리도 조금은 읽어서 사용량이 계속
늘었습니다. profile event 쿼터에서는 쿼리 하나만큼 넘칠 수 있다는 점을 예산에 넣어야
합니다.

한도를 넘긴 뒤에는 `numbers(10)`에서 10행을 읽는 쿼리도 거부됐지만, `SELECT 1`과
`SELECT count() FROM system.one`은 실행됐습니다. 네트워크 쿼터도 같았습니다. 4백만 행을
두 번 보내고(100M 한도에 91.2M, 이어서 182.6M 바이트) 세 번째가 거부됐습니다.

---

### 03 · Vortex 포맷

```sql
INSERT INTO FUNCTION file('lab03_logs.vortex', 'Vortex') SELECT * FROM lab03.logs;
SELECT count(), sum(latency_ms), uniqExact(url) FROM file('lab03_logs.vortex', 'Vortex');
```

같은 웹 로그 2백만 행을 세 가지로 썼습니다(크기는 `_size` 가상 컬럼, `ls -l`로 교차
확인).

| 파일 | 바이트 |
|------|-------|
| Parquet (기본 `zstd`) | 24,920,780 |
| Vortex (기본: `String`을 `Utf8`로) | 35,853,020 |
| `output_format_vortex_string_as_string = 0`인 Vortex (`Binary`) | 128,174,252 |

이 데이터에서 Vortex는 zstd Parquet의 약 1.4배입니다. changelog가 말하는 압축 이득은
Vortex 안에서 `Utf8`과 `Binary`를 비교한 것이고, 여기서도 3.5–3.6배로 확인됩니다. 같은
SQL을 다시 실행해도 크기가 바이트 단위로 같지는 않았습니다. `00-setup.sh`로 한 실행은
36,075,812(Vortex), 125,684,548(Binary), 24,923,593(Parquet) 바이트를 썼습니다.
Vortex는 최대 몇 퍼센트(처음 probe 34.2 MB), Parquet은 몇 킬로바이트 차이가 났습니다.

왕복해도 데이터는 그대로입니다. 행 수, 합계, 고유값 수가 원본 테이블과 같습니다. 타입도
유지되는데, `DateTime`만 `DateTime64(0, 'UTC')`로 돌아옵니다(Parquet은
`DateTime64(3, 'UTC')`). 파일에 대한 필터와 `empty`/`notEmpty`도 동작합니다.

`Utf8` 기본값에는 규칙이 하나 있습니다. 올바른 UTF-8이 아닌 `String`(여기서는 바이트
`0xFF`)은 `Code: 117`로 실패하고, 오류 메시지가 해결 방법을 알려 줍니다. 설정을 `0`으로
하면 `Binary`로 쓰이고 `String` `FF`로 읽힙니다.

---

### 04 · 카디널리티가 높은 `GROUP BY`, `DISTINCT`, `count(DISTINCT)`

26.11에서 기본으로 켜진 설정 세 가지를, `user_id` 고유값이 17,291,572개인 4천만 행에서
비교합니다. 각 쿼리를 설정을 켜고 세 번, 끄고 세 번 실행했습니다. 최대 메모리와 최소 실행 시간은
`system.query_log`에서 가져왔고, **검증** 절의 전체 실행 두 번(hol 컨테이너, 이어서
`00-setup.sh`)의 값입니다.

| 쿼리 | 설정 | 최대 메모리 켬 → 끔 | 최소 시간 켬 → 끔, 1회 · 2회 |
|-------|---------|----------------------|----------------------------------|
| `SELECT DISTINCT user_id` | `allow_parallel_distinct` | 424–481 MiB → 768–775 MiB | 585 → 1,947 ms · 380 → 1,174 ms |
| `SELECT user_id, count() … GROUP BY user_id` | `enable_adaptive_aggregator` | 458–460 MiB → 2.75 GiB | 174 → 1,822 ms · 173 → 312 ms |
| `SELECT count(DISTINCT user_id)` | `optimize_uniq_exact_radix_partitioning` | 371–380 MiB → 1.52–1.65 GiB | 194 → 811 ms · 83 → 370 ms |

Apple M4 Pro의 Docker Desktop(VM에 CPU 12개, 16 GB)에서 잰 값입니다. 메모리는 두 번
모두 같았지만 시간은 달랐습니다. 설정을 끈 `GROUP BY`가 한 번은 1,822 ms, 다른 한 번은
312 ms였습니다. 모든 쌍에서 설정을 켠 쪽이 빨랐지만 차이는 실행마다 다르므로, 여기서
믿을 만한 숫자는 메모리입니다. 결과는 켜고 끄는 것과 상관없이
같습니다. 그룹 17,291,572개, 40,000,000행, 체크섬이 모두 일치합니다.

눈여겨볼 숫자는 `GROUP BY`의 메모리입니다. 같은 답을 내면서 2.75 GiB에서 0.5 GiB
아래로 줄었습니다. `count(DISTINCT)`를 `GROUP BY`로 바꿔 쓰던 기존
`count_distinct_optimization`이 26.11에서 obsolete가 된 이유입니다.

---

### 05 · 정렬 순서로 고르는 조인 알고리즘

```sql
-- orders, payments: 각각 2천만 행, 둘 다 ORDER BY order_id
SELECT count(), sum(o.amount) FROM orders o JOIN payments p ON p.order_id = o.order_id;
```

이제 기본 조인 순서 알고리즘은 `dpsub`입니다
(`query_plan_optimize_join_order_algorithm = 'dpsub,greedy'`).
`query_plan_join_order_use_interesting_orders = 1`이면 테이블의 정렬 순서도
고려하므로, 정렬 키로 조인하는 `MergeTree` 테이블 두 개는 순서대로 읽어서 병합합니다.

| 계획 | `EXPLAIN`의 `Algorithm` | 최소 시간 · 최대 메모리 |
|------|--------------------------|------------------------|
| 기본 | `FullSortingMergeJoin` (`JOIN YShaped`) | 115 ms · 56.6 MiB |
| `query_plan_join_order_use_interesting_orders = 0` | `SpillingHashJoin(HashJoin)` | 242 ms · 1.20 GiB |
| `query_plan_optimize_join_order_algorithm = 'greedy'` | `SpillingHashJoin(HashJoin)` | 335 ms · 1.19 GiB |

표는 1회 실행 값입니다. `00-setup.sh`로 한 실행에서는 merge join이 128 ms · 51.6 MiB,
두 해시 계획이 740 / 495 ms · 1.19–1.20 GiB였습니다. 실습 04와 같은 머신, 같은 주의
사항입니다. 시간은 달라졌지만 메모리 차이(약 55 MiB 대 1.2 GiB)는 그대로였습니다.

적용되지 않는 경우에는 해시 조인이 그대로 쓰입니다. 왼쪽 테이블의 정렬 키가 아닌 키로
조인할 때(`orders.customer_id = customers.customer_id`), 그리고 키 타입이 다를 때
(`UInt64`와 `payments`의 `UInt32` 사본, 계획에 `CAST(order_id AS UInt64)`로 보임)입니다.
세 테이블 조인에서는 정렬된 두 테이블을 병합하고, 그 위에 차원 테이블을 해시 조인합니다.

---

### 26.11의 다른 변경 (이 실습에서 다루지 않음)

*확인*이라고 적힌 행은 26.11.5.8 별도 컨테이너에서 실행해 본 것이고, 나머지는
changelog 내용입니다.

**업그레이드 전에 읽어 둘 호환성 변경**

| | |
|---|---|
| **외부 TLS 연결이 호스트 이름을 검증** | `clickhouse-client --secure`, `remoteSecure`, secure `Distributed`, secure Keeper, HTTPS 클라이언트(`s3`, `url`, HTTP 딕셔너리, JWT 엔드포인트)가 인증서에 호스트 이름이 있는지 확인합니다. IP나 인증서에 없는 이름으로 접속하던 엔드포인트는 실패하기 시작합니다 |
| **아무것도 못 찾은 `KILL QUERY` / `KILL MUTATION`이 예외** | `kill_throw_if_noop` 기본값이 `true`. *확인*: `KILL QUERY WHERE query_id = 'nope'` → `Code: 785`. "실행 중이면 끊기" 스크립트는 설정을 끄거나 `compatibility`를 `26.11` 미만으로 |
| `toStartOfInterval`이 인자 타입을 유지 | `time_bucket`, `date_bin`도. *확인*: `DateTime`에 `INTERVAL 1 month`가 `Date`가 아니라 `DateTime` |
| `parallel_hash`는 `hash`의 별칭 | *확인*: `join_algorithm = 'parallel_hash'`가 `hash`로 읽힘. 기본값은 `direct,hash,ie_join` |
| `count_distinct_optimization` obsolete | *확인*: `is_obsolete = 1`. 대신 들어온 것은 실습 04에서 측정 |
| `JOIN` 앞의 `LOCAL`은 조인 한정어 | *확인*: `t local JOIN u`가 `LOCAL INNER JOIN`으로 파싱되므로 `local`이라는 암묵적 별칭은 더 이상 안 됨 |
| `MergeTree`에서 가상 컬럼 이름 예약 | *확인*: `_part`라는 컬럼 → `Code: 44` |
| 음수 `Seconds` 설정 거부 | *확인*: `SET max_execution_time = -1` → `Code: 36` |
| `system.tables`의 스키마 컬럼에 `SHOW COLUMNS` 필요 | `create_table_query`, `engine_full`, `sorting_key` 등, `DESCRIBE`와 같은 권한 |
| 권한 그룹 분리 | `AI FUNCTIONS`, `HANDLER ADMIN`, `CREATE`/`DROP` `WORKLOAD`/`RESOURCE`를 따로 부여해야 함 |
| `REVOKE … ON <source>('<regexp>')` | 그 필터와 정확히 같은 grant만 회수 |
| 키, `TTL`, skip index, 제약식의 별칭 | `CREATE`, `ALTER`에서 `BAD_ARGUMENTS`로 거부 |
| `clickhouse-local`이 데이터를 보존 | `--path`가 없으면 사용자 데이터 디렉터리에 |
| `ZXC` 코덱 포맷 v9 | 이제 베타. 포맷 v8 데이터는 업그레이드 전에 다시 써야 함 |
| 기존 `DeltaLake` 리더 제거 | 항상 `delta-kernel-rs` |

**새 기능**

| | |
|---|---|
| HTTP `PUT`으로 테이블에 업로드 | `PUT /database/table.CSV` |
| `filesystem_isolation` | 서버가 설정에 필요한 경로만 보이는 mount namespace로 들어감 — 셸 없음 |
| `Parquet` `GEOMETRY` / `GEOGRAPHY` | geo 타입으로 읽고, `GeospatialStatistics`로 공간 pruning |
| `JSON(SHARED a UInt32, …)` | 타입이 지정된 경로를 고정된 파일 묶음에 함께 저장 |
| `CODEC(FirstApplicable(PCO, ZSTD(3)))` | 컬럼 타입에 적용되는 첫 코덱 사용 |
| 배열 조합 함수 | *확인*: `arrayCombinations([1,2,3], 2)` = `[[1,2],[1,3],[2,3]]`. `arrayPermutations`, `arrayPartialPermutations`도 |
| 문자열 유사도 | *확인*: `stringSimilarityRatio('ClickHouse', 'ClickHose')` = 0.947, `editDistanceRatio('kitten', 'sitting')` = 0.571 |
| `JSONRemove` / `JSON_REMOVE` | *확인*: `JSONRemove('{"a":1,"b":2}', '$.b')` = `{"a":1}`. 경로는 JSONPath — `'b'`만 쓰면 `Code: 36` |
| `getQueryProfileEvent` | 현재 쿼리의 profile event 값을 블록마다 |
| `system.connections`, `INFORMATION_SCHEMA` 권한 뷰 | MySQL 호환 도구용 |
| `clickhouse-benchmark --arrival-rate` | 평균 도착률을 고정한 open-loop 부하 |
| `query_log`의 `used_data_skipping_indices` | `GranulesDroppedBy*`, `PREWHERE` profile event도 |
| `Puffin` 출력, Iceberg `variant` 쓰기 | Iceberg v3 삭제 벡터 |

**실험 기능**

| | |
|---|---|
| 분산 Cascades 옵티마이저 | `PARTITION BY` 윈도우 함수와 `DISTINCT`를 모든 노드에서 실행 |

### 검증

다섯 `.sql` 파일의 모든 쿼리를 **26.11.5.8**(`clickhouse/clickhouse-server:26.11`,
2026-11-29 pull)에서 `.github/scripts/verify_release_lab.sh 26.11`(다섯 개 OK)과
`tools/hol run local/releases/26.11`(다섯 개 PASS)로 실행했고, 모든 `NN-*.sh`를
`clickhouse-26-11` 컨테이너에서 처음부터 끝까지 실행했습니다. 위의 숫자, 계획, 오류 코드는
그 실행에서 나온 것입니다. 그다음 독자처럼 `local/oss-docker`를 통해 `00-setup.sh`를
실행하고, 다섯 `NN-*.sh`를 다시 실행했습니다. 다섯 개 모두 예외 없이 0으로 끝났고, 쿼터,
Vortex, 실행 계획, 메모리 결과가 같았습니다. 서버가 떠 있는데도 마지막 확인은
*Could not verify version*을 출력합니다. 26.10과 같은 현상으로, `/` 응답(`Ok.`)에서
버전 문자열을 찾기 때문입니다.

처음 probe가 틀렸다가 실행으로 바로잡힌 네 가지는 SQL에도 적어 두었습니다.
`INSERT … SELECT`의 `RETURNING`은 블록마다가 아니라 결과 하나입니다. `RETURNING`이 있는
비동기 INSERT는 빈 결과가 아니라 동기 INSERT가 됩니다(probe는 `SETTINGS`를 `RETURNING`
앞에 둬서 문법 오류였는데, 출력이 그 오류를 가렸습니다). 실습 01의 뷰는 INSERT 이전의
행 수를 보여 줍니다. 실습 01의 부분 커밋은 `max_threads = 1`이어야 재현됩니다.

실습 01의 생성 컬럼으로 처음에는 `generateSerialID`를 쓰려 했습니다. 이 함수는 Keeper가
필요해서(단일 서버에서 `Code: 139 NO_ELEMENTS_IN_CONFIG`) `generateUUIDv7`을 썼습니다.
