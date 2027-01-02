# ClickHouse Hands-On Labs (HOLs)

[English](#english) | [한국어](#한국어)

---

## English

A collection of practical, hands-on laboratory exercises for learning and exploring ClickHouse — the fast open-source column-oriented database management system.

**[Browse the labs →](https://litkhai.github.io/clickhouse-hols/)**

### 🎯 Purpose

These labs cover both **ClickHouse OSS** and **ClickHouse Cloud**, from a first local install to release-by-release feature testing, cloud integrations, end-to-end use cases and workload benchmarks. Each lab is self-contained: it brings up what it needs, generates its own data, and documents what to expect.

### 📁 Repository Structure

```
clickhouse-hols/
├── local/            # Local Docker environments and per-release feature labs
├── chc/              # ClickHouse Cloud integrations (API, ClickPipes, SharedMergeTree and system tables, cost tools)
├── usecase/          # End-to-end use cases (analytics, search, geo, Langfuse, AI tooling)
└── workload/         # Focused performance and behaviour experiments
```

Managed Postgres, ClickStack/observability, Langfuse and the AWS Terraform labs now
live in their own repositories — see [Related repositories](#-related-repositories)
and [MOVED.md](MOVED.md).

### 🏠 Local Environments (`local/`)

| Lab | What it covers |
|-----|----------------|
| [local/oss-docker](local/oss-docker/) | ClickHouse OSS on Docker (macOS, Linux); `set.sh <version>` switches versions and every release lab builds on it |
| [local/releases](local/releases/) | **24 per-release feature labs, 25.1 → 26.12** — one directory per release, each with runnable SQL for that version's new features. All 24 have been executed against their own server build; the [index](local/releases/) records which |
| [local/datalake-minio-catalog](local/datalake-minio-catalog/) | Local data lake: MinIO plus Iceberg / Nessie / Unity / Delta catalogs, with Jupyter notebooks |
| [local/iceberg-format-versions](local/iceberg-format-versions/) | Iceberg v1, v2 and v3 tables side by side: the same changes on each, the files each version writes (copy-on-write, position deletes, deletion vectors, row lineage, variant), then ClickHouse 26.10 reading them |
| [local/kafka-mysql-table-engines](local/kafka-mysql-table-engines/) | Kafka and MySQL table engines, including materialized-view block-size testing |
| [local/pg-analytics](local/pg-analytics/) | pg_lake + Polaris Iceberg ILM: can `pg_clickhouse` → ClickHouse read the Iceberg files pg_lake writes, and how it compares with `pg_duckdb` (TPC-H SF10) |
| [local/mcp-server-clickhouse](local/mcp-server-clickhouse/) | ClickHouse MCP server for LLM tool access |
| [local/llm-mac-librechat-with-clickhouse](local/llm-mac-librechat-with-clickhouse/) | LibreChat with a local LLM and the ClickHouse MCP server (macOS) |
| [local/llm-linux-librechat-sole](local/llm-linux-librechat-sole/) | LibreChat standalone (Linux) |

### ☁️ ClickHouse Cloud (`chc/`)

| Lab | What it covers |
|-----|----------------|
| [chc/api/chc-api-test](chc/api/chc-api-test/) | ClickHouse Cloud API tester |
| [chc/clickpipes-mysql](chc/clickpipes-mysql/) | ClickPipes CDC from a MySQL source |
| [chc/clickpipes-s3](chc/clickpipes-s3/) | ClickPipes S3 checkpoint test suite ([Terraform](chc/clickpipes-s3/terraform/)) |
| [chc/cloud-to-oss-peerdb](chc/cloud-to-oss-peerdb/) | PeerDB CDC from RDS MySQL and DocumentDB into ClickHouse OSS, plus a Cloud→self-managed security runbook |
| [chc/mysql-interface](chc/mysql-interface/) | Automated tests for the Cloud MySQL interface |
| [chc/open-source-consoles](chc/open-source-consoles/) | Open-source ClickHouse UIs (CH-UI, chmonitor, CH-Ops, CloudBeaver, LibreDB Studio) on SharedMergeTree: what works, running queries flipping between replicas, tool accounts |
| [chc/shared-catalog](chc/shared-catalog/) | Shared Catalog DDL on Cloud: lifecycle from the catalog's log, propagation between replicas, concurrent DDL, catalog size, idle warehouse services; OSS Keeper trees for comparison |
| [chc/sharedmergetree-internals](chc/sharedmergetree-internals/) | SharedMergeTree measured: what one INSERT writes to object storage and Keeper, merges run once, cross-replica visibility lag, small vs async INSERTs, porting OSS DDL |
| [chc/system-tables](chc/system-tables/) | Cloud system tables in depth: per-replica tables, log history of replaced replicas, `clusterAllReplicas` + `merge()`, `KILL QUERY ON CLUSTER` |
| [chc/tool/costkeeper](chc/tool/costkeeper/) | Service cost monitoring |
| [chc/tool/costkeeper-multi](chc/tool/costkeeper-multi/) | Cost monitoring across multiple services |

### 🧪 Use Cases (`usecase/`)

| Lab | What it covers |
|-----|----------------|
| [usecase/ads-analytics](usecase/ads-analytics/) | Ad performance analytics cube |
| [usecase/customer360](usecase/customer360/) | Customer 360 modelling |
| [usecase/device-360](usecase/device-360/) | Device360 PoC: Cloud performance validation at billions of rows |
| [usecase/fulltext-search](usecase/fulltext-search/) | Bilingual (ko/en) full-text search over support tickets |
| [usecase/file-index-mcp](usecase/file-index-mcp/) | A file tree indexed into ClickHouse and queried read-only by an AI through mcp-clickhouse: view SQL security, delete detection, `readonly` limits, MCP timeout and concurrency, prompts with and without query rules (OSS 26.10, synthetic tree) |
| [usecase/korean-rag-tokenizers](usecase/korean-rag-tokenizers/) | Korean keyword search for RAG: text-index tokenizers, a Kiwi morpheme column, hybrid retrieval (OSS 26.9) |
| [usecase/langfuse-decryption-audit](usecase/langfuse-decryption-audit/) | Who decrypted which Langfuse field, when and why: OpenBao Transit with per-user JWT login, a decryption service that requires a reason, an insert-only ClickHouse audit table reconciled with OpenBao's audit file (open-source stack; OSS 26.8) |
| [usecase/langfuse-prompt-encryption-perf](usecase/langfuse-prompt-encryption-perf/) | What encrypting Langfuse prompts in ClickHouse costs: SQL encrypt(), executable UDFs with an envelope key or a KMS call per batch/value, the AES_256_GCM_SIV codec and an encrypting ingestion callback, measured on writes, reads, storage and a real Langfuse (OSS 26.8, OpenBao) |
| [usecase/langfuse-on-clickhouse](usecase/langfuse-on-clickhouse/) | Langfuse's ClickHouse tables without Langfuse: a v4 snapshot and the langfuse-hols trace, analytics and score SQL (OSS 26.8) |
| [usecase/ch-geo-analytics](usecase/ch-geo-analytics/) | Geospatial analytics with H3 indexing |
| [usecase/korea-geo](usecase/korea-geo/) | Korean administrative boundaries with Superset |
| [usecase/gnome-variants](usecase/gnome-variants/) | Genome variant analysis |
| [usecase/security-traffic-analysis](usecase/security-traffic-analysis/) | Security traffic analysis platform |
| [usecase/json-explode-confluent-clickpipes](usecase/json-explode-confluent-clickpipes/) | Real-time JSON explode: Confluent → ClickPipes → ClickHouse |
| [usecase/mysql-prewhere](usecase/mysql-prewhere/) | `PREWHERE` behaviour over the MySQL protocol |
| [usecase/mysql-protocol-benchmark](usecase/mysql-protocol-benchmark/) | MySQL vs ClickHouse point-query performance |
| [usecase/timeseries-promql-oss](usecase/timeseries-promql-oss/) | `TimeSeries` table engine + querying it with PromQL (OSS 26.8; Cloud is Private Preview only — no Cloud lab yet) |
| [usecase/oss-network-quality-lake](usecase/oss-network-quality-lake/) | Case study: a telco OSS data lake — industry trend, reference architecture, use cases, features verified in a PoC and lessons, over a running ClickHouse lake (OSS 26.9; en/ko/ja/zh) |
| [usecase/loom-code-index](usecase/loom-code-index/) | ClickHouse Loom's code index and Claude Code plugin on a shell/SQL lab repository: Docker install on 1.4.2, first index, an A/B on six questions with known answers, and lessons linked to code through a rename and an edit (Loom 1.4.2, bundled ClickHouse 26.11) |

### 🔬 Workloads (`workload/`)

| Lab | What it covers |
|-----|----------------|
| [workload/replacingmergetree](workload/replacingmergetree/) | `FINAL`, merge timing and the `argMax` alternative |
| [workload/final-across-versions](workload/final-across-versions/) | The same `SELECT … FINAL` SQL on six ClickHouse versions: correctness per engine, partitions, `PREWHERE`, skip indexes, `JOIN`, read cost at 20M rows |
| [workload/dedup-engine](workload/dedup-engine/) | Deduplication engines compared |
| [workload/delete-benchmark](workload/delete-benchmark/) | DELETE mechanisms and their costs |
| [workload/upsert-across-versions](workload/upsert-across-versions/) | The same upsert, UPDATE and DELETE SQL on six ClickHouse versions: what each way of changing rows writes, how soon it shows, what it costs later reads |
| [workload/mv-vs-rmv](workload/mv-vs-rmv/) | Materialized vs refreshable materialized views |
| [workload/replacingmergetree-mv](workload/replacingmergetree-mv/) | Aggregating MVs over ReplacingMergeTree on 26.8 and 26.10: what the target double-counts (updates, late versions, regrouping, deletes, retries), seven designs that avoid it, their cost at 16M rows, and merge headroom |
| [workload/snapshot-diff](workload/snapshot-diff/) | New, changed and deleted records between hourly full snapshots on ClickHouse Cloud: `snapshot_id` boundary, tuple hash, JOIN diff, a refreshable MV with a completeness guard, `APPEND INCREMENTAL` and an insert-time MV compared, TTL, cost at 1M and 10M records |
| [workload/resharding](workload/resharding/) | Resharding a self-managed cluster from 2 to 3 shards on Keeper + 6 servers (26.8): new shard + weights, `INSERT … SELECT` from `remote()`, partition `FETCH` / `ATTACH` / `DROP`; rows per shard, timings, reads and writes during the move, per-partition checks, a source replica killed mid-copy |
| [workload/mv-uniq-state-size](workload/mv-uniq-state-size/) | Distinct-count state size in 1-minute and cascading 10-minute rollups: `uniq` · `uniqCombined` · `uniqHLL12` · `uniqExact` bytes, error and Top/Bottom-N time |
| [workload/projection](workload/projection/) | Projections for read patterns one sort key cannot serve |
| [workload/projection-customsettings](workload/projection-customsettings/) | Projection behaviour under custom settings |
| [workload/index-granularity-point-query](workload/index-granularity-point-query/) | Index granularity versus point-query latency |
| [workload/index-across-versions](workload/index-across-versions/) | The same index SQL on six ClickHouse versions: primary-key prefix pruning, each skip index type, the `text` index, automatic minmax indices, the query condition cache, granules read |
| [workload/async-insert-stress](workload/async-insert-stress/) | Async insert under stress |
| [workload/json-stress-test](workload/json-stress-test/) | `JSON` type path limits: dynamic vs shared path cost |
| [workload/kafka-partitioning-ingestion](workload/kafka-partitioning-ingestion/) | Kafka partitioning aligned to the ClickHouse sort key |
| [workload/rbac-workloadmanagement](workload/rbac-workloadmanagement/) | RBAC and workload management |
| [workload/bi-memory-guardrails](workload/bi-memory-guardrails/) | One replica shared by CDC, a FINAL + JOIN pipeline and BI: reproduce server-total memory errors, then per-user caps, spill and JOIN algorithm, a workload queue, and a result table refreshed by a refreshable MV, measured side by side |
| [workload/join-across-versions](workload/join-across-versions/) | The same JOIN SQL on six ClickHouse versions: algorithm, memory, syntax and errors per version |

### 📓 From the notes site

Walkthroughs moved here on 2026-10-06 from the author's notes site. They have **not been re-run in this repository**; each opens with a banner saying so. `chc/getting-started` only points to its rewritten article.

| Lab | What it covers |
|-----|----------------|
| [chc/getting-started](chc/getting-started/) | Moved to the notes site as a menu-by-menu console guide, checked on 2026-11-07. |
| [chc/clickpipes-kafka](chc/clickpipes-kafka/) | Ingesting a Confluent Kafka topic into ClickHouse Cloud with ClickPipes, plus a comparison of the three ways to ingest Kafka data into ClickHouse. |
| [chc/elasticity-idling](chc/elasticity-idling/) | Trying ClickHouse Cloud autoscaling, manual replica scaling and automatic idle mode under a clickhouse-benchmark workload. |
| [chc/mcp-claude-desktop](chc/mcp-claude-desktop/) | A walkthrough of setting up an MCP server for ClickHouse Cloud and analysing data in natural language from Claude Desktop. |
| [chc/metabase](chc/metabase/) | How to connect ClickHouse Cloud to Metabase Pro as a database and use queries, dashboards and permission management, with screenshots. |
| [chc/spark-streaming-conversion](chc/spark-streaming-conversion/) | Moving Spark Structured Streaming transformations to ClickPipes and Materialized Views: two architecture options, a benchmark, a function mapping and a checklist. |
| [local/oss-single-node-analytics](local/oss-single-node-analytics/) | When a single ClickHouse OSS node is enough for small-team analytics, typical use cases, and when to move to a cluster or ClickHouse Cloud. |
| [usecase/json-survey-consolidation](usecase/json-survey-consolidation/) | Migrating per-survey tables into one unified table with a JSON column on ClickHouse Cloud, with query patterns, MV/View use and migration steps. |
| [usecase/url-webhook-slack-alert](usecase/url-webhook-slack-alert/) | Send Slack alerts straight from ClickHouse with the url() table function and Refreshable Materialized Views, including limits such as no retry. |
| [workload/cascading-mv-ttl](workload/cascading-mv-ttl/) | How to manage hourly and daily aggregation and retention of log data automatically with Cascading Materialized Views and TTL. |
| [workload/mv-chain-failure](workload/mv-chain-failure/) | An experiment on where data survives when an error hits the middle of a Materialized View chain: partial success within and across chains. |

### 🔗 Related repositories

Labs that grew into their own repositories. Each kept its git history; the last
version here is at the `pre-split-2026-10` tag.

| Repository | What it covers |
|------------|----------------|
| [clickhouse-managed-postgres-hols](https://github.com/litkhai/clickhouse-managed-postgres-hols) | ClickHouse Managed Postgres: provisioning, PostGIS, vector search, the `pg_clickhouse` extension |
| [clickstack-hyperdx-hols](https://github.com/litkhai/clickstack-hyperdx-hols) | Observability on ClickHouse: ClickStack, HyperDX, OpenTelemetry, `ch2otel` and two workshops |
| [langfuse-hols](https://github.com/litkhai/langfuse-hols) | Self-hosting Langfuse on ClickHouse (OSS + Enterprise) and its evaluation loop |
| [clickhouse-cloud-aws-hols](https://github.com/litkhai/clickhouse-cloud-aws-hols) | Terraform on AWS for ClickHouse Cloud: Confluent Kafka, MinIO/Glue lakes, secure S3 |
| [tpcds-scripts](https://github.com/litkhai/tpcds-scripts) | Multi-engine TPC-DS scripts (successor to the old `tpcds/` lab) |
| [citi-bike-workshop](https://github.com/litkhai/citi-bike-workshop) | Self-service workshop: a live Citi Bike feed across Managed Postgres and ClickHouse |

Labs that started in a repository of their own:

| Repository | What it covers |
|------------|----------------|
| [runreveal-hols](https://github.com/litkhai/runreveal-hols) | ClickHouse Security (RunReveal) seen from the ClickHouse side: schema, ingest, query shapes, access |
| [xata-hols](https://github.com/litkhai/xata-hols) | Open-source Xata: Postgres branching on a local kind cluster, scale-to-zero, pgroll, agent fan-out |

### 🛠 Prerequisites

**General**: macOS or Linux (Windows is not tested) · Docker and Docker Compose · basic command-line familiarity.

| Lab type | Also needs |
|----------|-----------|
| Local labs | Docker Desktop, Python 3.8+ |
| Cloud labs with Terraform ([chc/clickpipes-s3](chc/clickpipes-s3/)) | Terraform, AWS CLI, an AWS account |
| ClickHouse Cloud labs | A ClickHouse Cloud account |
| Benchmarks | `clickhouse-client`, sufficient disk space |

### 🚀 Getting Started

```bash
git clone https://github.com/litkhai/clickhouse-hols.git
cd clickhouse-hols
```

Then pick a lab, read its `README.md`, and follow its Quick Start. Nothing is global: each lab documents its own setup and teardown.

### 📖 Learning Path

**Beginner** → [local/oss-docker](local/oss-docker/) → [local/releases](local/releases/) → [workload/replacingmergetree](workload/replacingmergetree/)

**Cloud** → [chc/api/chc-api-test](chc/api/chc-api-test/) → [chc/clickpipes-s3](chc/clickpipes-s3/) → [chc/mysql-interface](chc/mysql-interface/)

**Advanced** → [workload/kafka-partitioning-ingestion](workload/kafka-partitioning-ingestion/) → [workload/projection](workload/projection/) → [chc/tool/costkeeper](chc/tool/costkeeper/)

**Postgres** → [local/pg-analytics](local/pg-analytics/) → [clickhouse-managed-postgres-hols](https://github.com/litkhai/clickhouse-managed-postgres-hols)

**Observability** → [clickstack-hyperdx-hols](https://github.com/litkhai/clickstack-hyperdx-hols) → [usecase/timeseries-promql-oss](usecase/timeseries-promql-oss/)

### 🧱 Lab Conventions

The per-release labs under [local/releases](local/releases/) are the reference layout:

| File | Role |
|------|------|
| `README.md` | Bilingual guide: overview, per-feature detail, learning points, use cases |
| `00-setup.sh` | Brings up the environment the lab needs and verifies it |
| `NN-<feature>.sh` | Thin runner that pipes the matching `.sql` into `clickhouse-client` |
| `NN-<feature>.sql` | The lab: numbered sections with banner `SELECT`s, self-generated data, cleanup left commented for inspection |

Not every lab predates this convention, so older directories vary — the SQL-only labs are run with `clickhouse-client --queries-file <file>` in numbered order, as documented in each README.

### 🔐 Credentials

This repository is **public**. Never commit real endpoints, passwords or API keys.

- Copy `*.env.example` / `*.tfvars.example` to the real filename and edit locally; `.env` and `*.tfvars` are gitignored
- Scripts read connection details from the environment and fail with instructions when they are missing
- ClickHouse Cloud **API keys are organization-wide** — scope them to the smallest role that works, and rotate them if they are ever exposed

### ✅ Repository Checks

CI runs on pull requests ([`.github/workflows/checks.yml`](.github/workflows/checks.yml)):

| Job | What it enforces |
|-----|------------------|
| `links` | Every relative markdown link resolves |
| `syntax` | All tracked `.sh`, `.py`, `.yml` files parse |
| `secrets` | gitleaks with the ClickHouse rules in [`.gitleaks.toml`](.gitleaks.toml) |
| `hygiene` | No tracked file is shadowed by an ignore rule; no `/Users/...` paths in code |
| `smoke` (manual) | Every T0 lab run end to end by [`tools/hol`](tools/hol) in its own ClickHouse version |

Run the same checks locally, and enable the pre-commit guard once per clone:

```bash
python3 .github/scripts/check_links.py
./.github/scripts/check_syntax.sh
gitleaks detect --config .gitleaks.toml --no-banner --redact

# blocks staged secrets, host absolute paths and syntax errors
brew install gitleaks
git config core.hooksPath .githooks
```

GitHub secret scanning and **push protection** are enabled on this repository, so a secret is rejected at push time even when the hook is not installed.

### 🤝 Contributing

Issues and pull requests are welcome.

- [AGENTS.md](AGENTS.md) — conventions that are not obvious from the tree, most
  importantly that the published site is generated *from* the tables above, so
  a lab with no row here gets no page at all
- [STATUS.md](STATUS.md) — current CI state, lab inventory and known gaps

### 📝 License

[MIT](LICENSE), with one exception.

One directory holds material this repository did not write and cannot
relicense:

| Path | Licence | Origin |
| --- | --- | --- |
| [`usecase/korea-geo/data/`](usecase/korea-geo/data/) — one GeoJSON | **KOSTAT terms**, no SPDX licence ([details](usecase/korea-geo/data/README.md)) | [southkorea/southkorea-maps](https://github.com/southkorea/southkorea-maps), originally KOSTAT census boundaries |

The GPL-3.0 TPC-DS queries that used to sit in `tpcds/queries/` are no longer on
`main`; they remain at the `pre-split-2026-10` tag under their own licence.

Everything else is MIT, and each lab's README says so. Labs install ClickHouse
and other software at run time under its own licence — the MCP lab pip-installs
[mcp-clickhouse](https://github.com/ClickHouse/mcp-clickhouse) (Apache-2.0), for
instance — but apart from the row above, nothing third-party is committed
here.

### 🌐 Additional Resources

- [ClickHouse Documentation](https://clickhouse.com/docs)
- [ClickHouse Changelog](https://clickhouse.com/docs/whats-new/changelog)
- Korean notes: [Notes on ClickHouse](https://clickhouse.litkhai.dev) (the author's personal site; a lab README links the notes that use it)

---

## 한국어

ClickHouse를 학습하고 탐색하기 위한 실습(Hands-On Lab) 모음입니다.

**[실습 둘러보기 →](https://litkhai.github.io/clickhouse-hols/)**

### 🎯 목적

**ClickHouse OSS**와 **ClickHouse Cloud**를 모두 다룹니다. 첫 로컬 설치부터 릴리스별 신기능 테스트, 클라우드 통합, 엔드투엔드 활용 사례, 워크로드 벤치마크까지 포함합니다. 각 실습은 독립적입니다 — 필요한 환경을 스스로 띄우고, 테스트 데이터를 직접 생성하며, 기대 결과를 문서화합니다.

### 📁 저장소 구조

```
clickhouse-hols/
├── local/            # 로컬 Docker 환경 및 릴리스별 기능 랩
├── chc/              # ClickHouse Cloud 통합 (API, ClickPipes, SharedMergeTree·system 테이블, 비용 도구)
├── usecase/          # 엔드투엔드 활용 사례 (분석, 검색, 지리, Langfuse, AI 도구)
└── workload/         # 집중 성능·동작 실험
```

Managed Postgres, ClickStack/관측성, Langfuse, AWS Terraform 실습은 각자의 저장소로
옮겼습니다 — [관련 저장소](#-관련-저장소)와 [MOVED.md](MOVED.md)를 참고하세요.

### 🏠 로컬 환경 (`local/`)

| 실습 | 내용 |
|------|------|
| [local/oss-docker](local/oss-docker/) | Docker 기반 ClickHouse OSS (macOS·Linux). `set.sh <버전>`으로 버전을 전환하며, 모든 릴리스 랩이 이 환경을 사용 |
| [local/releases](local/releases/) | **릴리스별 기능 랩 24개, 25.1 → 26.12** — 릴리스마다 디렉토리 하나, 해당 버전 신기능의 실행 가능한 SQL 포함. 24개 모두 해당 서버 빌드에서 실제 실행 검증했으며, 빌드 번호는 [인덱스](local/releases/)에 표기 |
| [local/datalake-minio-catalog](local/datalake-minio-catalog/) | 로컬 데이터 레이크: MinIO + Iceberg / Nessie / Unity / Delta 카탈로그, Jupyter 노트북 |
| [local/iceberg-format-versions](local/iceberg-format-versions/) | Iceberg v1·v2·v3 테이블 비교: 같은 변경을 적용하고 버전마다 쓰는 파일(copy-on-write, position delete, 삭제 벡터, row lineage, variant)을 연 뒤 ClickHouse 26.10으로 읽기 |
| [local/kafka-mysql-table-engines](local/kafka-mysql-table-engines/) | Kafka·MySQL 테이블 엔진, 구체화 뷰 블록 크기 테스트 포함 |
| [local/pg-analytics](local/pg-analytics/) | pg_lake + Polaris Iceberg ILM: pg_lake가 쓴 Iceberg 파일을 `pg_clickhouse` → ClickHouse로 읽을 수 있는지, `pg_duckdb`와 성능 비교 (TPC-H SF10) |
| [local/mcp-server-clickhouse](local/mcp-server-clickhouse/) | LLM 도구 접근용 ClickHouse MCP 서버 |
| [local/llm-mac-librechat-with-clickhouse](local/llm-mac-librechat-with-clickhouse/) | 로컬 LLM + ClickHouse MCP 서버와 LibreChat (macOS) |
| [local/llm-linux-librechat-sole](local/llm-linux-librechat-sole/) | LibreChat 단독 구성 (Linux) |

### ☁️ ClickHouse Cloud (`chc/`)

| 실습 | 내용 |
|------|------|
| [chc/api/chc-api-test](chc/api/chc-api-test/) | ClickHouse Cloud API 테스터 |
| [chc/clickpipes-mysql](chc/clickpipes-mysql/) | MySQL 소스 ClickPipes CDC |
| [chc/clickpipes-s3](chc/clickpipes-s3/) | ClickPipes S3 체크포인트 테스트 ([Terraform](chc/clickpipes-s3/terraform/)) |
| [chc/cloud-to-oss-peerdb](chc/cloud-to-oss-peerdb/) | PeerDB로 RDS MySQL·DocumentDB를 ClickHouse OSS로 CDC 이관 + Cloud→자체 관리 보안 런북 |
| [chc/mysql-interface](chc/mysql-interface/) | Cloud MySQL 인터페이스 자동 테스트 |
| [chc/open-source-consoles](chc/open-source-consoles/) | 오픈소스 ClickHouse UI(CH-UI, chmonitor, CH-Ops, CloudBeaver, LibreDB Studio)를 SharedMergeTree에서: 되는 것, replica를 오가는 실행 중 쿼리, 도구용 계정 |
| [chc/shared-catalog](chc/shared-catalog/) | Cloud Shared Catalog DDL: 카탈로그 로그로 본 생명주기, 레플리카 간 전파, 동시 DDL, 카탈로그 크기, idle warehouse 서비스, 비교용 OSS Keeper 트리 |
| [chc/sharedmergetree-internals](chc/sharedmergetree-internals/) | SharedMergeTree 실측: INSERT 하나가 오브젝트 스토리지·Keeper에 쓰는 것, 한 번만 도는 병합, 레플리카 간 가시성 지연, 작은 INSERT vs async INSERT, OSS DDL 이전 |
| [chc/system-tables](chc/system-tables/) | Cloud system 테이블 깊이 보기: 레플리카별 테이블, 교체된 레플리카의 로그 이력, `clusterAllReplicas` + `merge()`, `KILL QUERY ON CLUSTER` |
| [chc/tool/costkeeper](chc/tool/costkeeper/) | 서비스 비용 모니터링 |
| [chc/tool/costkeeper-multi](chc/tool/costkeeper-multi/) | 다중 서비스 비용 모니터링 |

### 🧪 활용 사례 (`usecase/`)

| 실습 | 내용 |
|------|------|
| [usecase/ads-analytics](usecase/ads-analytics/) | 광고 성과 분석 큐브 |
| [usecase/customer360](usecase/customer360/) | Customer 360 모델링 |
| [usecase/device-360](usecase/device-360/) | Device360 PoC: 수십억 행 규모 Cloud 성능 검증 |
| [usecase/fulltext-search](usecase/fulltext-search/) | 한/영 이중 언어 지원 티켓 전문 검색 |
| [usecase/file-index-mcp](usecase/file-index-mcp/) | 파일 트리를 ClickHouse에 색인하고 AI가 mcp-clickhouse로 읽기 전용 조회: 뷰 SQL security, 삭제 감지, `readonly` 상한, MCP 시간 제한·동시 실행, 질의 규칙 유무에 따른 프롬프트 결과 (OSS 26.10, 합성 트리) |
| [usecase/korean-rag-tokenizers](usecase/korean-rag-tokenizers/) | 한국어 RAG 키워드 검색: text index 토크나이저, Kiwi 형태소 컬럼, 하이브리드 검색 (OSS 26.9) |
| [usecase/langfuse-decryption-audit](usecase/langfuse-decryption-audit/) | Langfuse 필드를 누가, 언제, 왜 복호화했는지: 사용자 JWT로 로그인하는 OpenBao Transit, 사유를 요구하는 복호화 서비스, OpenBao 감사 파일과 대조하는 추가 전용 ClickHouse 감사 테이블 (오픈소스 구성, OSS 26.8) |
| [usecase/langfuse-prompt-encryption-perf](usecase/langfuse-prompt-encryption-perf/) | Langfuse prompt를 ClickHouse에서 암호화하는 비용: SQL encrypt(), envelope 키 또는 묶음·값마다 KMS를 부르는 executable UDF, AES_256_GCM_SIV 코덱, 암호화하는 수집 callback을 쓰기·읽기·저장·실제 Langfuse에서 측정 (OSS 26.8, OpenBao) |
| [usecase/langfuse-on-clickhouse](usecase/langfuse-on-clickhouse/) | Langfuse 없이 보는 Langfuse의 ClickHouse 테이블: v4 스냅샷과 langfuse-hols의 trace, 분석, 점수 SQL (OSS 26.8) |
| [usecase/ch-geo-analytics](usecase/ch-geo-analytics/) | H3 인덱싱 기반 공간 분석 |
| [usecase/korea-geo](usecase/korea-geo/) | 한국 행정경계(시군구) + Superset |
| [usecase/gnome-variants](usecase/gnome-variants/) | 유전체 변이 분석 |
| [usecase/security-traffic-analysis](usecase/security-traffic-analysis/) | 보안 트래픽 분석 플랫폼 |
| [usecase/json-explode-confluent-clickpipes](usecase/json-explode-confluent-clickpipes/) | 실시간 JSON explode: Confluent → ClickPipes → ClickHouse |
| [usecase/mysql-prewhere](usecase/mysql-prewhere/) | MySQL 프로토콜에서의 `PREWHERE` 동작 |
| [usecase/mysql-protocol-benchmark](usecase/mysql-protocol-benchmark/) | MySQL vs ClickHouse 포인트 쿼리 성능 |
| [usecase/timeseries-promql-oss](usecase/timeseries-promql-oss/) | `TimeSeries` 테이블 엔진 + PromQL로 조회하기 (OSS 26.8; Cloud는 Private Preview 전용 — Cloud 실습은 아직 없음) |
| [usecase/oss-network-quality-lake](usecase/oss-network-quality-lake/) | 사례 연구: 통신사 OSS 데이터 레이크 — 업계 흐름, 참조 아키텍처, 유즈케이스, PoC에서 검증한 기능과 교훈, 실제로 도는 ClickHouse 레이크 (OSS 26.9; en/ko/ja/zh) |
| [usecase/loom-code-index](usecase/loom-code-index/) | 셸·SQL 실습 저장소에서 본 ClickHouse Loom 코드 인덱스와 Claude Code 플러그인: 1.4.2 Docker 설치, 첫 색인, 정답을 아는 질문 6개 A/B, 이름 변경·수정 뒤 코드에 연결된 교훈 (Loom 1.4.2, 번들 ClickHouse 26.11) |

### 🔬 워크로드 (`workload/`)

| 실습 | 내용 |
|------|------|
| [workload/replacingmergetree](workload/replacingmergetree/) | `FINAL`, 머지 시점, `argMax` 대안 |
| [workload/final-across-versions](workload/final-across-versions/) | 같은 `SELECT … FINAL` SQL을 ClickHouse 여섯 버전에서 실행: 엔진별 정확성, 파티션, `PREWHERE`, skip index, `JOIN`, 2,000만 행 읽기 비용 |
| [workload/dedup-engine](workload/dedup-engine/) | 중복 제거 엔진 비교 |
| [workload/delete-benchmark](workload/delete-benchmark/) | DELETE 메커니즘과 비용 |
| [workload/upsert-across-versions](workload/upsert-across-versions/) | 같은 upsert·UPDATE·DELETE SQL을 ClickHouse 여섯 버전에서 실행: 행을 바꾸는 방법별 쓰기량, 반영 시점, 이후 읽기 비용 |
| [workload/mv-vs-rmv](workload/mv-vs-rmv/) | MV vs RMV(갱신 구체화 뷰) |
| [workload/replacingmergetree-mv](workload/replacingmergetree-mv/) | 26.8 · 26.10에서 ReplacingMergeTree 위 집계 MV: 대상이 이중으로 세는 경우(정정, 늦은 버전, 그룹 변경, 삭제, 재시도), 이를 피하는 설계 일곱 가지, 1,600만 행 비용, 병합 여유 |
| [workload/snapshot-diff](workload/snapshot-diff/) | ClickHouse Cloud에서 매시간 오는 전체 스냅샷 사이의 신규 · 변경 · 삭제 레코드: `snapshot_id` 경계, tuple 해시, JOIN 비교, 완료 가드가 있는 refreshable MV, `APPEND INCREMENTAL` · INSERT 시점 MV 비교, TTL, 100만 · 1,000만 레코드 비용 |
| [workload/resharding](workload/resharding/) | Keeper + 서버 6대(26.8)에서 자체 운영 클러스터를 2샤드에서 3샤드로: 새 샤드 + 가중치, `remote()`로 `INSERT … SELECT`, 파티션 `FETCH` / `ATTACH` / `DROP`. 샤드별 행 수, 시간, 이동 중 읽기 · 쓰기, 파티션별 검증, 복사 중 원본 레플리카 종료 |
| [workload/mv-uniq-state-size](workload/mv-uniq-state-size/) | 1분 롤업과 cascading 10분 롤업에서 고유 수 상태의 크기: `uniq` · `uniqCombined` · `uniqHLL12` · `uniqExact`의 바이트, 오차, Top/Bottom N 시간 |
| [workload/projection](workload/projection/) | 단일 정렬 키로 커버되지 않는 읽기 패턴용 프로젝션 |
| [workload/projection-customsettings](workload/projection-customsettings/) | 커스텀 설정에서의 프로젝션 동작 |
| [workload/index-granularity-point-query](workload/index-granularity-point-query/) | 인덱스 granularity와 포인트 쿼리 지연 |
| [workload/index-across-versions](workload/index-across-versions/) | 같은 인덱스 SQL을 ClickHouse 여섯 버전에서 실행: 기본 키 접두사 가지치기, skip index 종류별 동작, `text` 인덱스, 자동 minmax 인덱스, query condition cache, 읽은 granule |
| [workload/async-insert-stress](workload/async-insert-stress/) | 비동기 삽입 스트레스 테스트 |
| [workload/json-stress-test](workload/json-stress-test/) | `JSON` 타입 경로 한계: dynamic vs shared path 비용 |
| [workload/kafka-partitioning-ingestion](workload/kafka-partitioning-ingestion/) | Kafka 파티셔닝과 ClickHouse 정렬 키 정합 |
| [workload/rbac-workloadmanagement](workload/rbac-workloadmanagement/) | RBAC 및 워크로드 관리 |
| [workload/bi-memory-guardrails](workload/bi-memory-guardrails/) | CDC · FINAL + JOIN 파이프라인 · BI가 레플리카 하나를 나눠 쓸 때: 서버 전체 메모리 오류 재현, 사용자별 한도 · spill · JOIN 알고리즘, workload 대기, refreshable MV 결과 테이블을 나란히 측정 |
| [workload/join-across-versions](workload/join-across-versions/) | 같은 JOIN SQL을 ClickHouse 여섯 버전에서 실행: 버전별 알고리즘, 메모리, 문법, 오류 |

### 📓 노트 사이트에서 옮긴 글

2026-10-06에 작성자의 노트 사이트에서 옮긴 따라하기 글입니다. **이 저장소에서 다시 실행해 검증하지는 않았으며**, 각 글 맨 위 배너에 적혀 있습니다. `chc/getting-started`는 새로 쓴 글로 가는 안내만 있습니다.

| 실습 | 내용 |
|------|------|
| [chc/getting-started](chc/getting-started/) | 가입부터 콘솔 메뉴 전체까지 다루는 노트 사이트 글로 옮겼습니다(2026-11-07 콘솔로 확인). |
| [chc/clickpipes-kafka](chc/clickpipes-kafka/) | ClickHouse Cloud의 ClickPipes로 Confluent Kafka 토픽을 입수하는 과정과 Kafka 입수 방식 세 가지 비교. |
| [chc/elasticity-idling](chc/elasticity-idling/) | ClickHouse Cloud의 자동 확장과 자동 유휴 모드를 click-benchmark 부하로 확인한 실습. |
| [chc/mcp-claude-desktop](chc/mcp-claude-desktop/) | ClickHouse Cloud에 MCP 서버를 설정하고 Claude Desktop에서 자연어로 데이터를 분석하는 실습 |
| [chc/metabase](chc/metabase/) | Metabase Pro에서 ClickHouse Cloud를 데이터베이스로 연결하고 질의, 대시보드, 권한 관리를 쓰는 과정을 화면과 함께 정리했습니다. |
| [chc/spark-streaming-conversion](chc/spark-streaming-conversion/) | Spark Structured Streaming 변환 코드를 ClickPipes 변환과 Materialized View로 옮기는 방법, 비교 결과, 함수 매핑, 체크리스트를 다룹니다. |
| [local/oss-single-node-analytics](local/oss-single-node-analytics/) | 소규모 팀이 ClickHouse OSS 싱글 노드로 분석을 시작하는 방법과 클러스터 및 Cloud로 넘어갈 시점을 정리한 글. |
| [usecase/json-survey-consolidation](usecase/json-survey-consolidation/) | 설문마다 테이블을 만들던 구조를 JSON 컬럼 하나의 통합 테이블로 옮기는 과정과 쿼리 패턴을 ClickHouse Cloud에서 검증한 사례. |
| [usecase/url-webhook-slack-alert](usecase/url-webhook-slack-alert/) | url() 테이블 함수와 Refreshable Materialized View로 ClickHouse에서 바로 Slack 알림을 보내는 방법과 한계를 정리했습니다. |
| [workload/cascading-mv-ttl](workload/cascading-mv-ttl/) | Cascading Materialized View와 TTL로 로그 데이터의 시간별·일별 집계와 보관 기간을 자동으로 관리하는 방법 |
| [workload/mv-chain-failure](workload/mv-chain-failure/) | Materialized View 체인 중간에서 에러가 나면 데이터가 어디까지 남는지, 체인 안과 체인 사이의 부분 성공을 확인한 실험 |

### 🔗 관련 저장소

독립 저장소로 옮긴 실습들입니다. 모두 git 히스토리를 그대로 가지고 갔고, 이 저장소의
마지막 버전은 `pre-split-2026-10` 태그에 있습니다.

| 저장소 | 내용 |
|--------|------|
| [clickhouse-managed-postgres-hols](https://github.com/litkhai/clickhouse-managed-postgres-hols) | ClickHouse Managed Postgres: 프로비저닝, PostGIS, 벡터 검색, `pg_clickhouse` 확장 |
| [clickstack-hyperdx-hols](https://github.com/litkhai/clickstack-hyperdx-hols) | ClickHouse 기반 관측성: ClickStack, HyperDX, OpenTelemetry, `ch2otel`, 워크숍 2개 |
| [langfuse-hols](https://github.com/litkhai/langfuse-hols) | ClickHouse 기반 Langfuse 자체 호스팅(OSS + Enterprise)과 평가 루프 |
| [clickhouse-cloud-aws-hols](https://github.com/litkhai/clickhouse-cloud-aws-hols) | ClickHouse Cloud를 위한 AWS Terraform: Confluent Kafka, MinIO/Glue 레이크, 보안 S3 |
| [tpcds-scripts](https://github.com/litkhai/tpcds-scripts) | 여러 엔진용 TPC-DS 스크립트 (옛 `tpcds/` 실습의 후속) |
| [citi-bike-workshop](https://github.com/litkhai/citi-bike-workshop) | 셀프 워크숍: Managed Postgres와 ClickHouse에 걸친 Citi Bike 실시간 피드 |

처음부터 별도 저장소로 시작한 실습:

| 저장소 | 내용 |
|--------|------|
| [runreveal-hols](https://github.com/litkhai/runreveal-hols) | ClickHouse 쪽에서 본 ClickHouse Security(RunReveal): 스키마, 수집, 쿼리 형태, 접근 권한 |
| [xata-hols](https://github.com/litkhai/xata-hols) | 오픈소스 Xata: 로컬 kind 클러스터의 Postgres 브랜칭, scale-to-zero, pgroll, 에이전트 병렬 실행 |

### 🛠 사전 요구사항

**공통**: macOS 또는 Linux (Windows는 검증하지 않음) · Docker 및 Docker Compose · 기본적인 커맨드라인 사용 경험

| 실습 유형 | 추가 요구사항 |
|-----------|---------------|
| 로컬 실습 | Docker Desktop, Python 3.8+ |
| Terraform을 쓰는 클라우드 실습 ([chc/clickpipes-s3](chc/clickpipes-s3/)) | Terraform, AWS CLI, AWS 계정 |
| ClickHouse Cloud 실습 | ClickHouse Cloud 계정 |
| 벤치마크 | `clickhouse-client`, 충분한 디스크 공간 |

### 🚀 시작하기

```bash
git clone https://github.com/litkhai/clickhouse-hols.git
cd clickhouse-hols
```

이후 실습을 하나 골라 해당 `README.md`를 읽고 빠른 시작을 따라가면 됩니다. 전역 설정은 없습니다 — 각 실습이 자체 설정과 정리 방법을 문서화합니다.

### 📖 학습 경로

**초급** → [local/oss-docker](local/oss-docker/) → [local/releases](local/releases/) → [workload/replacingmergetree](workload/replacingmergetree/)

**클라우드** → [chc/api/chc-api-test](chc/api/chc-api-test/) → [chc/clickpipes-s3](chc/clickpipes-s3/) → [chc/mysql-interface](chc/mysql-interface/)

**고급** → [workload/kafka-partitioning-ingestion](workload/kafka-partitioning-ingestion/) → [workload/projection](workload/projection/) → [chc/tool/costkeeper](chc/tool/costkeeper/)

**Postgres** → [local/pg-analytics](local/pg-analytics/) → [clickhouse-managed-postgres-hols](https://github.com/litkhai/clickhouse-managed-postgres-hols)

**관측성** → [clickstack-hyperdx-hols](https://github.com/litkhai/clickstack-hyperdx-hols) → [usecase/timeseries-promql-oss](usecase/timeseries-promql-oss/)

### 🧱 실습 구성 관례

[local/releases](local/releases/)의 릴리스별 랩이 기준 레이아웃입니다.

| 파일 | 역할 |
|------|------|
| `README.md` | 영/한 가이드: 개요, 기능별 상세, 학습 포인트, 활용 사례 |
| `00-setup.sh` | 실습에 필요한 환경을 띄우고 검증 |
| `NN-<기능>.sh` | 대응 `.sql`을 `clickhouse-client`로 전달하는 얇은 실행 스크립트 |
| `NN-<기능>.sql` | 랩 본문: 배너 `SELECT`로 구분된 번호 섹션, 자체 생성 데이터, 확인을 위해 주석 처리된 정리 구문 |

이 관례보다 앞서 만들어진 실습들도 있어 구버전 디렉토리는 형태가 다릅니다. SQL만 있는 실습은 각 README에 안내된 순서대로 `clickhouse-client --queries-file <파일>`로 실행합니다.

### 🔐 자격증명

이 저장소는 **공개**입니다. 실제 엔드포인트·비밀번호·API 키를 커밋하지 마세요.

- `*.env.example` / `*.tfvars.example`을 실제 파일명으로 복사해 로컬에서 수정하세요. `.env`와 `*.tfvars`는 gitignore 처리돼 있습니다
- 스크립트는 접속 정보를 환경변수에서 읽고, 없으면 안내와 함께 종료합니다
- ClickHouse Cloud **API 키는 조직 전체 범위**입니다 — 최소 권한으로 제한하고, 노출된 적이 있다면 반드시 교체하세요

### ✅ 저장소 검사

pull request마다 CI가 실행됩니다 ([`.github/workflows/checks.yml`](.github/workflows/checks.yml)).

| Job | 검사 내용 |
|-----|-----------|
| `links` | 모든 마크다운 상대 링크가 실제로 존재하는지 |
| `syntax` | 추적 중인 `.sh`, `.py`, `.yml` 전체 구문 |
| `secrets` | [`.gitleaks.toml`](.gitleaks.toml)의 ClickHouse 규칙으로 gitleaks 스캔 |
| `hygiene` | ignore 규칙에 가려진 추적 파일 없음, 코드에 `/Users/...` 경로 없음 |
| `smoke` (수동) | T0 실습 전체를 [`tools/hol`](tools/hol)로 각 버전 ClickHouse에서 끝까지 실행 |

동일한 검사를 로컬에서 실행하고, 클론마다 한 번 pre-commit 가드를 활성화하세요.

```bash
python3 .github/scripts/check_links.py
./.github/scripts/check_syntax.sh
gitleaks detect --config .gitleaks.toml --no-banner --redact

# 스테이징된 시크릿·호스트 절대경로·구문 오류를 차단
brew install gitleaks
git config core.hooksPath .githooks
```

이 저장소는 GitHub secret scanning과 **push protection**이 켜져 있어, 훅이 설치되지 않은 환경에서도 push 시점에 시크릿이 차단됩니다.

### 🤝 기여

이슈와 풀 리퀘스트를 환영합니다.

- [AGENTS.md](AGENTS.md) — 디렉터리만 봐서는 알 수 없는 규칙. 특히 공개 사이트는 위의 표에서
  *생성*되므로, 표에 행이 없는 실습은 페이지가 만들어지지 않습니다
- [STATUS.md](STATUS.md) — 현재 CI 상태, 실습 목록, 알려진 빈틈

### 📝 라이선스

[MIT](LICENSE), 단 한 가지 예외가 있습니다.

직접 작성하지 않았고 라이선스를 바꿀 권한도 없는 자료가 한 디렉토리에 있습니다.

| 경로 | 라이선스 | 출처 |
| --- | --- | --- |
| [`usecase/korea-geo/data/`](usecase/korea-geo/data/) — GeoJSON 1개 | **KOSTAT 조건**, SPDX 라이선스 없음 ([설명](usecase/korea-geo/data/README.md)) | [southkorea/southkorea-maps](https://github.com/southkorea/southkorea-maps), 원본은 통계청 센서스 경계 |

예전에 `tpcds/queries/`에 있던 GPL-3.0 TPC-DS 쿼리는 이제 `main`에 없고,
`pre-split-2026-10` 태그에 원래 라이선스 그대로 남아 있습니다.

그 외는 모두 MIT이고, 각 실습 README에 그렇게 적어두었습니다. 실습이 실행 시점에
내려받는 소프트웨어는 각자의 라이선스를 따릅니다 — 예를 들어 MCP 실습은
[mcp-clickhouse](https://github.com/ClickHouse/mcp-clickhouse)(Apache-2.0)를
pip으로 설치합니다. 위 한 줄을 빼면 서드파티 코드를 이 저장소에 커밋해 두지
않았습니다.

### 🌐 추가 자료

- [ClickHouse 공식 문서](https://clickhouse.com/docs)
- [ClickHouse Changelog](https://clickhouse.com/docs/whats-new/changelog)
- 한국어 글: [Notes on ClickHouse](https://clickhouse.litkhai.dev) (작성자의 개인 사이트, 실습 README가 그 실습을 쓰는 글을 링크)
