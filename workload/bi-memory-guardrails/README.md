# BI memory guardrails on one replica

[English](#english) | [한국어](#한국어)

## English

A single 12 GiB replica serves three kinds of work at once: CDC inserts, a refreshable pipeline that
rebuilds KPI rows from `FINAL` + `JOIN`, and a BI tool whose every tile reads a view built from
`FINAL` + `JOIN` + `uniqExact`. At peak the server runs near its memory limit, and the failures land
on whichever query asks for memory next, often the pipeline. This lab reproduces that pattern on a
local server sized like the replica, then measures three ways out:

| Phase | What changes |
|---|---|
| A | Defaults (Cloud-like spill at half the memory, `join_algorithm = direct,parallel_hash,hash`); pipeline keeps its own 4 GB per-query cap |
| B1 | Per-user guardrails in settings profiles: BI gets 2 GiB per query, 5 GiB per user, spill at 0.5 GiB, `grace_hash` JOIN; the pipeline gets spill at 1 GiB and `grace_hash` |
| B2 | B1 plus a workload (`CREATE WORKLOAD bi_wl ... max_concurrent_queries = 4`) set on the BI profile |
| C | Defaults again, but the dashboard reads a result table that a refreshable MV rebuilds every 10 minutes |

### Conditions

- 2026-12-13, ClickHouse `26.8.39.19` (OSS) in Docker on a laptop VM (12 CPUs, 16 GB): container
  `--memory 12g --cpus 3`.
- `config/memory.xml`: `max_server_memory_usage` 11,381,663,334 (0.9 × the 12 GiB replica). The server reported an
  effective total limit of 9.1–10 GiB in its errors, because the container cgroup applies first.
- `config/users.xml` written by `bin/set_phase.sh` per phase; default profile `max_threads 3`, spill at 6 GiB.
- Data (`sql/01_schema_load.sql`): `ReplacingMergeTree(_peerdb_version)` tables shaped like a ClickPipes Postgres
  target. orders 20M + 2M updated versions, order_items 60M, stock 12M (50k products × 4 warehouses × 60 days),
  products 50k. The BI view `mart.dm_master_stock_gmv` joins 30 days of stock to GMV per product per day.
- Load (`bin/run_phase.sh <phase> <bi-workers> [secs]`, 300 s per phase):
  - BI: N workers loop three tile queries (a category filter, then group by day, brand or product).
  - Pipeline: every 60 s, `INSERT INTO mart.fact_kpi` from `order_items FINAL JOIN orders FINAL` over 7 days.
  - CDC: every 2 s, 5,000 orders, 15,000 items and up to 5,000 new order versions.

### Results (2026-12-13, conditions above)

| Phase | BI workers | BI ok | BI memory errors | Pipeline | CDC | Notes |
|---|---|---|---|---|---|---|
| A | 12 | 16 | 0 | 1 run ok, 366 s | 0 errors, p50 313 ms | No memory errors, but tiles queue on 3 vCPUs: BI p50 295 s |
| A | 24 | 17 | 12 (server total) | 1 server-total memory error | 0 errors, p50 593 ms | The pattern to reproduce: the server limit is hit and other users' queries fail too. BI p50 817 s |
| B1 | 24 | 12 | 173 (user cap 5 GiB) | 1 run ok, 0 errors | 0 errors | Failures stay with BI; the server total is never reached. BI gets fewer tiles through than in A (12 vs 17) |
| B2 | 24 | 14 | 117 (user cap) | 1 run ok, 0 errors | 0 errors | Peak BI concurrency still 24: the workload did not queue queries (finding 3) |
| C | 24 | 25,331 | 0 | 5 runs ok, 0 errors, p50 11 s | 0 errors, p50 31 ms | BI p50 20 ms, p95 121 ms, 3.9 MiB per query. One rebuild of the result table: 4.6 s, 2.34 GiB, 1.55M rows |

Raw output: `results/2026-12-13.txt`. Single-query JOIN and spill variants: `bin/join_bench.sh` (below).

### One tile alone: JOIN algorithm and spill (2026-12-13, idle server, same container)

`bin/join_bench.sh` runs the brand tile once per variant with nothing else on the server.

| Variant | ms | Peak memory | Spilled |
|---|---|---|---|
| default (`direct,parallel_hash,hash`) | 1,375 | 404 MiB | 0 |
| `hash` | 1,489 | 425 MiB | 0 |
| `parallel_hash` | 1,402 | 404 MiB | 0 |
| `grace_hash`, `max_bytes_in_join` 256 MiB | 1,655 | 406 MiB | 25 MiB |
| `partial_merge` | 1,219 | 464 MiB | 0 |
| `full_sorting_merge` | 1,948 | 425 MiB | 0 |
| GROUP BY / sort spill at 256 MiB | 1,531 | 410 MiB | 2 MiB |
| `grace_hash` + spill at 256 MiB | 1,550 | 405 MiB | 25 MiB |
| `max_memory_usage` 1 GiB | 1,282 | 403 MiB | 0 |

### Findings

1. **The server-wide limit is what hurts the pipeline.** With 24 BI workers on defaults, the total limit is reached and
   the error lands on whichever query allocates next, including the pipeline. That matches a pipeline that fails on a
   replica whose memory is mostly taken by dashboards.
2. **A per-user cap on the BI user moves the failures to BI.** `max_memory_usage_for_user` (5 GiB) plus per-query caps
   and earlier spill kept the server below its total limit for the whole run: the pipeline and CDC had no errors, and
   all memory errors were the BI user's own (`User memory limit exceeded`).
3. **On 26.8 OSS, `max_concurrent_queries` on a workload did not queue queries.** With `workload = bi_wl` in the BI
   profile, 24 BI queries still ran at once, also after `CREATE RESOURCE cpu (MASTER THREAD, WORKER THREAD)`.
   `max_concurrent_queries_for_user = 4` does limit them, but rejects the extra ones at once (code 202) instead of
   queueing, even with `queue_max_wait_ms` set. A BI tool that retries will see errors either way.
4. **Reading a result table removes the per-tile cost.** With the same 24 workers on defaults, the dashboard read
   `mart.dm_master_stock_gmv_t` instead of the view: 25,331 tiles in 300 s with no errors (p50 20 ms), against 17 in
   phase A. The pipeline also ran every minute again (p50 11 s instead of 366 s), because the BI queries no longer
   held the CPUs. The cost moves to one rebuild per refresh (4.6 s, 2.34 GiB here), and the data is as old as the last
   refresh. Guardrails (B1) keep the server alive; the result table is what makes the dashboards usable.

5. **The JOIN algorithm is not where the memory goes.** Alone, the tile reads 98M rows in about 1.4 s at ~400 MiB under
   every algorithm; `grace_hash` spills only 25 MiB, because the right side of each JOIN is already aggregated. The
   memory is in `FINAL` and the `uniqExact` aggregation, and the trouble is concurrency: under load the same tile took
   186–286 s (phase A, A24) and the day tile ~820 MiB, so 24 at once need more than the server has. Changing
   `join_algorithm` alone would not have prevented the errors. The slowdown under load is larger than CPU sharing
   alone explains; unmerged CDC parts read with `FINAL` are the likely reason, not measured here.

### What this does not show

- Not run on ClickHouse Cloud: Cloud sets its own limits and the 12 GiB replica has more headroom per vCPU than this
  container. The memory numbers are local, the pattern is what carries over.
- One BI tool with three fixed tile queries; real dashboards vary more.
- The workload queue finding is for 26.8 OSS with the settings above; it was not checked on a later build.

### Run

```bash
docker run -d --name bimem --memory 12g --cpus 3 -p 19000:9000 \
  -v "$PWD/config/memory.xml:/etc/clickhouse-server/config.d/memory.xml:ro" \
  -v "$PWD/config/users.xml:/etc/clickhouse-server/users.d/zz-lab-users.xml" \
  clickhouse/clickhouse-server:26.8.39.19
clickhouse client --port 19000 --multiquery < sql/01_schema_load.sql
bin/set_phase.sh A && bin/run_phase.sh A 24 300
bin/set_phase.sh B1 && bin/run_phase.sh B1 24 300
clickhouse client --port 19000 -q "CREATE WORKLOAD all; CREATE WORKLOAD bi_wl IN all SETTINGS max_concurrent_queries = 4"
bin/set_phase.sh B2 && bin/run_phase.sh B2 24 300
bin/set_phase.sh C && clickhouse client --port 19000 --multiquery < sql/03_result_table.sql
BI_SOURCE=table bin/run_phase.sh C 24 300
clickhouse client --port 19000 < sql/04_results.sql
bin/join_bench.sh
docker rm -f bimem
```

## 한국어

12 GiB 레플리카 하나가 세 가지 일을 동시에 처리합니다. CDC 적재, `FINAL` + `JOIN`으로 KPI를 다시 만드는
refreshable 파이프라인, 그리고 타일마다 `FINAL` + `JOIN` + `uniqExact` 뷰를 읽는 BI 도구입니다. 피크에는 서버가
메모리 한도 가까이에서 돌고, 실패는 다음에 메모리를 요청한 쿼리에 떨어집니다. 파이프라인인 경우가 많습니다. 이
실습은 그 레플리카 크기로 맞춘 로컬 서버에서 이 패턴을 재현한 뒤, 세 가지 해결 방법을 측정합니다.

| 단계 | 바뀌는 것 |
|---|---|
| A | 기본값(Cloud처럼 메모리 절반에서 spill, `join_algorithm = direct,parallel_hash,hash`). 파이프라인은 자체 쿼리당 4 GB 제한 유지 |
| B1 | settings profile로 사용자별 가드레일: BI는 쿼리당 2 GiB, 사용자당 5 GiB, 0.5 GiB에서 spill, `grace_hash` JOIN. 파이프라인은 1 GiB에서 spill, `grace_hash` |
| B2 | B1에 BI profile의 workload(`CREATE WORKLOAD bi_wl ... max_concurrent_queries = 4`)를 더함 |
| C | 다시 기본값. 대신 대시보드가 10분마다 refreshable MV가 다시 만드는 결과 테이블을 읽음 |

### 조건

- 2026-12-13, ClickHouse `26.8.39.19`(OSS), 12 CPU 노트북 VM(16 GB)의 Docker, 컨테이너 `--memory 12g --cpus 3`.
- `config/memory.xml`: `max_server_memory_usage` 11,381,663,334(12 GiB 레플리카의 0.9배). 컨테이너 cgroup이 먼저
  적용되어 오류에 찍힌 실효 한도는 9.1–10 GiB였습니다.
- `config/users.xml`은 단계마다 `bin/set_phase.sh`가 씁니다. default profile은 `max_threads 3`, 6 GiB에서 spill.
- 데이터(`sql/01_schema_load.sql`): ClickPipes Postgres 대상 형태의 `ReplacingMergeTree(_peerdb_version)` 테이블.
  orders 2,000만 + 수정 버전 200만, order_items 6,000만, stock 1,200만(상품 5만 × 창고 4 × 60일), products 5만.
  BI 뷰 `mart.dm_master_stock_gmv`는 30일 재고를 상품·일별 GMV와 조인합니다.
- 부하(`bin/run_phase.sh <phase> <bi-workers> [secs]`, 단계당 300초):
  - BI: 워커 N개가 타일 쿼리 3개를 반복(카테고리 필터 후 일·브랜드·상품별 집계).
  - 파이프라인: 60초마다 7일치 `order_items FINAL JOIN orders FINAL`을 `mart.fact_kpi`에 INSERT.
  - CDC: 2초마다 주문 5,000건, 품목 15,000건, 기존 주문의 새 버전 최대 5,000건.

### 결과 (2026-12-13, 위 조건)

| 단계 | BI 워커 | BI 성공 | BI 메모리 오류 | 파이프라인 | CDC | 비고 |
|---|---|---|---|---|---|---|
| A | 12 | 16 | 0 | 1회 성공, 366초 | 오류 0, p50 313 ms | 메모리 오류는 없지만 3 vCPU에서 타일이 줄을 섬: BI p50 295초 |
| A | 24 | 17 | 12(서버 전체) | 서버 전체 메모리 오류 1 | 오류 0, p50 593 ms | 재현하려던 패턴: 서버 한도에 닿아 다른 사용자 쿼리도 실패. BI p50 817초 |
| B1 | 24 | 12 | 173(사용자 한도 5 GiB) | 1회 성공, 오류 0 | 오류 0 | 실패가 BI에 머묾. 서버 전체 한도는 한 번도 닿지 않음. BI 성공 타일은 A보다 적음(12 대 17) |
| B2 | 24 | 14 | 117(사용자 한도) | 1회 성공, 오류 0 | 오류 0 | BI 최대 동시 실행이 여전히 24: workload가 쿼리를 대기시키지 않음(발견 3) |
| C | 24 | 25,331 | 0 | 5회 성공, 오류 0, p50 11초 | 오류 0, p50 31 ms | BI p50 20 ms, p95 121 ms, 쿼리당 3.9 MiB. 결과 테이블 한 번 재생성: 4.6초, 2.34 GiB, 155만 행 |

원본 출력: `results/2026-12-13.txt`. 단일 쿼리 JOIN·spill 비교: `bin/join_bench.sh`(아래).

### 타일 하나만: JOIN 알고리즘과 spill (2026-12-13, 유휴 서버, 같은 컨테이너)

`bin/join_bench.sh`는 서버에 다른 쿼리가 없을 때 브랜드 타일을 변형마다 한 번씩 실행합니다. 수치는 위 English 표와 같습니다.

### 발견

1. **파이프라인을 아프게 하는 것은 서버 전체 한도입니다.** 기본값에 BI 워커 24개면 전체 한도에 닿고, 오류는 다음에
   메모리를 할당한 쿼리, 파이프라인에도 떨어집니다. 대시보드가 메모리를 대부분 쓰는 레플리카에서 파이프라인이 실패하는
   모습과 같습니다.
2. **BI 사용자에 사용자별 한도를 걸면 실패가 BI로 옮겨갑니다.** `max_memory_usage_for_user`(5 GiB)와 쿼리별 한도,
   이른 spill로 실행 내내 서버가 전체 한도 아래에 머물렀습니다. 파이프라인과 CDC는 오류가 없었고, 메모리 오류는 모두
   BI 사용자 자신의 것(`User memory limit exceeded`)이었습니다.
3. **26.8 OSS에서 workload의 `max_concurrent_queries`는 쿼리를 대기시키지 않았습니다.** BI profile에
   `workload = bi_wl`을 두어도 BI 쿼리 24개가 동시에 돌았고, `CREATE RESOURCE cpu (MASTER THREAD, WORKER THREAD)`
   뒤에도 같았습니다. `max_concurrent_queries_for_user = 4`는 수를 제한하지만, 넘는 쿼리를 대기시키지 않고 바로 거부합니다
   (code 202). `queue_max_wait_ms`를 줘도 같았습니다. 재시도하는 BI 도구는 어느 쪽이든 오류를 봅니다.
4. **결과 테이블을 읽으면 타일마다 드는 비용이 사라집니다.** 같은 기본값과 워커 24개에서 대시보드가 뷰 대신
   `mart.dm_master_stock_gmv_t`를 읽자, 300초 동안 타일 25,331개가 오류 없이 끝났습니다(p50 20 ms). A 단계는 17개였습니다.
   BI 쿼리가 CPU를 붙잡지 않으니 파이프라인도 다시 매분 돌았습니다(p50 366초 → 11초). 비용은 refresh마다 한 번의
   재생성(여기서 4.6초, 2.34 GiB)으로 옮겨가고, 데이터는 마지막 refresh 시점의 것입니다. 가드레일(B1)은 서버를 살리고,
   대시보드를 쓸 만하게 만드는 것은 결과 테이블입니다.

5. **메모리는 JOIN 알고리즘에서 쓰이지 않습니다.** 타일 하나만 돌리면 어느 알고리즘이든 9,800만 행을 약 1.4초, 약 400 MiB로
   읽습니다. 각 JOIN의 오른쪽이 이미 집계되어 있어 `grace_hash`도 25 MiB만 spill합니다. 메모리는 `FINAL`과 `uniqExact`
   집계에서 쓰이고, 문제는 동시성입니다. 부하 중에는 같은 타일이 186–286초(A, A24) 걸렸고 일별 타일은 약 820 MiB를 써서,
   24개가 동시에 돌면 서버 메모리를 넘습니다. `join_algorithm`만 바꿔서는 오류를 막지 못했을 것입니다. 부하 중 느려진 정도는
   CPU 나눠 쓰기만으로 설명되는 것보다 큽니다. `FINAL`로 읽는 병합 전 CDC 파트가 이유로 보이지만 여기서 재지는 않았습니다.

### 보여주지 않는 것

- ClickHouse Cloud에서 돌리지 않았습니다. Cloud는 자체 한도를 두고, 12 GiB 레플리카는 이 컨테이너보다 vCPU당 여유가
  큽니다. 메모리 수치는 로컬 값이고, 옮겨지는 것은 패턴입니다.
- 고정된 타일 쿼리 3개짜리 BI 도구 하나입니다. 실제 대시보드는 더 다양합니다.
- workload 대기 발견은 위 설정의 26.8 OSS 기준입니다. 이후 빌드에서는 확인하지 않았습니다.

### 실행

위 English 절의 명령과 같습니다.
