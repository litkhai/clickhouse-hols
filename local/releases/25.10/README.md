# ClickHouse 25.10 New Features Lab

[English](#english) | [한국어](#한국어)

---

## English

> **Related notes** (Korean): [ClickHouse에서의 JOIN 기능 발전 연대기](https://clickhouse.litkhai.dev/articles/core-architecture/clickhouse-join/) · [ClickHouse 26.2 QBit: 쿼리 시점에 정밀도를 고르는 벡터 데이터 타입](https://clickhouse.litkhai.dev/articles/feature/clickhouse-26-2-qbit/)

A hands-on laboratory for learning and testing ClickHouse 25.10 new features. This directory focuses on verified and working features newly added in ClickHouse 25.10 (released 2025-10-31).

### 📋 Overview

ClickHouse 25.10 includes JOIN performance improvements, new data types for vector search, and several query convenience enhancements.

### 🎯 Key Features

1. **Vector Distance Search** - L2/cosine distance search on `Array(Float32)` (the `QBit` type itself is not exercised by this lab)
2. **Negative LIMIT/OFFSET** - Reverse lookup using negative values
3. **JOIN Improvements** - Lazy materialization, filter push-down, automatic condition derivation
4. **LIMIT BY ALL** - New syntax for per-group record limiting
5. **Auto Statistics** - Automatic statistics collection and JOIN optimization

### 🚀 Quick Start

#### Prerequisites

- macOS (with Docker Desktop)
- [oss-docker](../../oss-docker/) environment setup

#### Setup and Run

```bash
# 1. Install and start ClickHouse 25.10
cd local/releases/25.10
./00-setup.sh

# 2. Run tests for each feature
./01-qbit-vector-search.sh
./02-negative-limit-offset.sh
./03-join-improvements.sh
./04-limit-by-all.sh
./05-auto-statistics.sh
```

#### Manual Execution (SQL only)

To execute SQL files directly:

```bash
# Connect to ClickHouse client
cd ../../oss-docker
./client.sh 8123

# Execute SQL file
cd ../releases/25.10
source 01-qbit-vector-search.sql
```

### 📚 Feature Details

#### 1. Vector Distance Search (01-qbit-vector-search)

**What it runs:** Vector distance search on an `Array(Float32)` column. The file name says `qbit`, but the SQL has no `QBit` column; the `QBit` type itself is not exercised by this lab.

**Test Content:**
- Table with an `Array(Float32)` embedding column (no `QBit` type)
- L2 Distance (Euclidean distance) calculation
- Cosine Distance calculation
- Similarity search and vector operations

**Execute:**
```bash
./01-qbit-vector-search.sh
# Or
cat 01-qbit-vector-search.sql | docker exec -i clickhouse-25-10 clickhouse-client --multiline --multiquery
```

**Key Learning Points:**
- Vector embedding storage and search with `Array(Float32)`
- Similarity calculation using `L2Distance` / `cosineDistance`
- `QBit` (quantised vector storage) is not covered here

---

#### 2. Negative LIMIT/OFFSET (02-negative-limit-offset)

**New Feature:** Support for negative values in LIMIT and OFFSET

**Test Content:**
- Retrieve last N records with negative LIMIT
- Skip from end with negative OFFSET
- Combined positive/negative usage
- Pagination applications

**Execute:**
```bash
./02-negative-limit-offset.sh
```

**Key Learning Points:**
- `LIMIT -3`: Last 3 records
- `OFFSET -2`: Skip 2 from end
- Implement reverse pagination
- Write tail queries without subqueries

---

#### 3. JOIN Improvements (03-join-improvements)

**New Feature:** JOIN performance optimization - Lazy materialization, Filter push-down, Automatic condition derivation

**Test Content:**
- Memory/CPU optimization through lazy materialization
- Filter push-down (PREWHERE-like optimization)
- Automatic condition derivation for complex WHERE clauses
- Multi-table JOIN optimization

**Execute:**
```bash
./03-join-improvements.sh
```

**Key Learning Points:**
- Delayed block replication during JOIN (lazy)
- Utilize small filters for other table reads
- Automatic condition propagation for query optimization
- Verify execution plan with EXPLAIN

---

#### 4. LIMIT BY ALL (04-limit-by-all)

**New Feature:** New syntax for per-group record limiting

**Test Content:**
- `LIMIT BY ALL` syntax usage
- Grouping with multi-column combinations
- Data sampling and deduplication
- Session analysis applications

**Execute:**
```bash
./04-limit-by-all.sh
```

**Key Learning Points:**
- `LIMIT 2 BY ALL`: 2 records per distinct combination of the selected columns
- Simple syntax instead of window functions
- Data quality checks and sampling
- Retrieve first/last records per group

---

#### 5. Auto Statistics (05-auto-statistics)

**New Feature:** Table-level automatic statistics collection settings

**Test Content:**
- `auto_statistics_types` configuration
- minmax, uniq, countmin statistics types
- Statistics-based automatic JOIN order optimization
- Query system.statistics table

**Execute:**
```bash
./05-auto-statistics.sh
```

**Key Learning Points:**
- Enable automatic statistics at table creation
- Query optimization using statistics
- Automatic JOIN order rearrangement
- Check statistics metadata

### 🔧 Management

#### ClickHouse Connection Info

- **Web UI**: http://localhost:8123/play
- **HTTP API**: http://localhost:8123
- **TCP**: localhost:9000
- **User**: default (no password)

#### Useful Commands

```bash
# Check ClickHouse status
cd ../../oss-docker
./status.sh

# Connect to CLI
./client.sh 8123

# View logs
docker logs clickhouse-25-10

# Stop
./stop.sh

# Complete removal
./stop.sh --cleanup
```

### 📂 File Structure

```
25.10/
├── README.md                      # This document
├── 00-setup.sh                    # ClickHouse 25.10 installation script
├── 01-qbit-vector-search.sh       # Vector distance search test execution (Array(Float32), no QBit)
├── 01-qbit-vector-search.sql      # Vector distance search SQL (Array(Float32), no QBit)
├── 02-negative-limit-offset.sh    # Negative LIMIT/OFFSET test execution
├── 02-negative-limit-offset.sql   # Negative LIMIT/OFFSET SQL
├── 03-join-improvements.sh        # JOIN improvements test execution
├── 03-join-improvements.sql       # JOIN improvements SQL
├── 04-limit-by-all.sh             # LIMIT BY ALL test execution
├── 04-limit-by-all.sql            # LIMIT BY ALL SQL
├── 05-auto-statistics.sh          # Auto Statistics test execution
└── 05-auto-statistics.sql         # Auto Statistics SQL
```

### 🎓 Learning Path

#### For Beginners
1. **00-setup.sh** - Understand environment setup
2. **02-negative-limit-offset** - Start with simple syntax
3. **04-limit-by-all** - Understand data grouping

#### For Intermediate Users
1. **01-qbit-vector-search** - Learn vector search concepts
2. **03-join-improvements** - Understand JOIN optimization
3. **05-auto-statistics** - Statistics-based optimization

#### For Advanced Users
- Combine all features for real production scenarios
- Analyze query execution plans with EXPLAIN
- Performance benchmarking and comparison

### 🆕 What's New in 25.10

- **`QBit` data type** — quantised vectors for vector search
- **Negative `LIMIT` / `OFFSET`** — count from the end of the result ([#88411](https://github.com/ClickHouse/ClickHouse/pull/88411))
- **`LIMIT BY ALL`** — expand the BY list to the selected expressions ([#84079](https://github.com/ClickHouse/ClickHouse/pull/84079))
- **Automatic statistics** — build statistics on all suitable columns ([#87241](https://github.com/ClickHouse/ClickHouse/pull/87241))
- **`naiveBayesClassifier`** — n-gram text classification ([#78700](https://github.com/ClickHouse/ClickHouse/pull/78700))
- **`sparse_gram` bloom filter index** — new skip index type ([#79985](https://github.com/ClickHouse/ClickHouse/pull/79985))
- **Apache Paimon support** — query Paimon tables ([#84423](https://github.com/ClickHouse/ClickHouse/pull/84423))
- **`conv`** — convert numbers between bases 2-36 ([#83058](https://github.com/ClickHouse/ClickHouse/pull/83058))
- **`quantilePrometheusHistogram`** — histogram quantile aggregate ([#86294](https://github.com/ClickHouse/ClickHouse/pull/86294))
- **`studentTTestOneSample`** — one-sample t-test aggregate ([#85436](https://github.com/ClickHouse/ClickHouse/pull/85436))
- **`Alias` table engine** — proxy to another table ([#87965](https://github.com/ClickHouse/ClickHouse/pull/87965))
- **Case-insensitive `startsWith` / `endsWith`** — optimised variants ([#87374](https://github.com/ClickHouse/ClickHouse/pull/87374))
- **Cloud login from the client** — `--login` with Cloud credentials ([#82753](https://github.com/ClickHouse/ClickHouse/pull/82753))
- **`SYSTEM RECONNECT ZOOKEEPER`** — force a Keeper reconnect ([#87318](https://github.com/ClickHouse/ClickHouse/pull/87318))
- **Delta Lake metadata system table** — inspect Delta metadata files ([#87263](https://github.com/ClickHouse/ClickHouse/pull/87263))

### 🔍 Additional Resources

- **Official Release Blog**: [ClickHouse 25.10 Release](https://clickhouse.com/blog/clickhouse-release-25-10)
- **Release Presentation**: [25.10 Feature Deck](https://presentations.clickhouse.com/2025-release-25.10/)
- **ClickHouse Documentation**: [docs.clickhouse.com](https://clickhouse.com/docs)
- **Release Notes**: [Changelog 2025](https://clickhouse.com/docs/whats-new/changelog)

### 📝 Notes

- All features verified on ClickHouse 25.10.7.6
- Each script can be executed independently
- Read and modify SQL files directly to experiment
- Test data is generated within each SQL file
- Cleanup is commented out by default

### 🤝 Contributing

If you have improvements or additional examples for this lab:
1. Register an issue
2. Submit a Pull Request
3. Share feedback

### 📄 License

[MIT](../../../LICENSE) — free to learn from and modify.

---

**Happy Learning! 🚀**

For questions or issues, please refer to the main [clickhouse-hols README](../../../README.md).

---

## 한국어

> **관련 글**: [ClickHouse에서의 JOIN 기능 발전 연대기](https://clickhouse.litkhai.dev/articles/core-architecture/clickhouse-join/) · [ClickHouse 26.2 QBit: 쿼리 시점에 정밀도를 고르는 벡터 데이터 타입](https://clickhouse.litkhai.dev/articles/feature/clickhouse-26-2-qbit/)

ClickHouse 25.10 신기능 테스트 및 학습 환경입니다. 이 디렉토리는 2025년 10월 31일 출시된 ClickHouse 25.10에서 새롭게 추가된 기능들을 실습하고 반복 학습할 수 있도록 구성되어 있습니다.

### 📋 개요

ClickHouse 25.10은 JOIN 성능 개선, 벡터 검색을 위한 새로운 데이터 타입, 그리고 쿼리 편의성을 높이는 여러 기능들을 포함합니다.

### 🎯 주요 기능

1. **Vector Distance Search** - `Array(Float32)` 위의 L2/cosine 거리 검색 (`QBit` 타입 자체는 이 랩에서 사용하지 않음)
2. **Negative LIMIT/OFFSET** - 음수 값을 사용한 역방향 조회
3. **JOIN Improvements** - Lazy materialization, filter push-down, 자동 조건 유도
4. **LIMIT BY ALL** - 그룹별 레코드 제한을 위한 새로운 문법
5. **Auto Statistics** - 자동 통계 수집 및 JOIN 최적화

### 🚀 빠른 시작

#### 사전 요구사항

- macOS (with Docker Desktop)
- [oss-docker](../../oss-docker/) 환경 구성

#### 설정 및 실행

```bash
# 1. ClickHouse 25.10 설치 및 시작
cd local/releases/25.10
./00-setup.sh

# 2. 각 기능별 테스트 실행
./01-qbit-vector-search.sh
./02-negative-limit-offset.sh
./03-join-improvements.sh
./04-limit-by-all.sh
./05-auto-statistics.sh
```

#### 수동 실행 (SQL만)

SQL 파일을 직접 실행하려면:

```bash
# ClickHouse 클라이언트 접속
cd ../../oss-docker
./client.sh 8123

# SQL 파일 실행
cd ../releases/25.10
source 01-qbit-vector-search.sql
```

### 📚 기능 상세

#### 1. Vector Distance Search (01-qbit-vector-search)

**실행 내용:** `Array(Float32)` 컬럼에 대한 벡터 거리 검색. 파일 이름에는 `qbit`가 있지만 SQL에 `QBit` 컬럼은 없으며, `QBit` 타입 자체는 이 랩에서 사용하지 않습니다.

**테스트 내용:**
- `Array(Float32)` 임베딩 컬럼이 있는 테이블 (`QBit` 타입 아님)
- L2 Distance (유클리드 거리) 계산
- Cosine Distance 계산
- 유사도 검색 및 벡터 연산

**실행:**
```bash
./01-qbit-vector-search.sh
# 또는
cat 01-qbit-vector-search.sql | docker exec -i clickhouse-25-10 clickhouse-client --multiline --multiquery
```

**주요 학습 포인트:**
- `Array(Float32)`를 이용한 벡터 임베딩 저장 및 검색
- `L2Distance` / `cosineDistance`를 이용한 유사도 계산
- `QBit`(양자화 벡터 저장)는 여기서 다루지 않음

---

#### 2. Negative LIMIT/OFFSET (02-negative-limit-offset)

**새로운 기능:** LIMIT과 OFFSET에 음수 값 사용 지원

**테스트 내용:**
- 음수 LIMIT으로 마지막 N개 레코드 조회
- 음수 OFFSET으로 끝에서부터 건너뛰기
- 양수/음수 조합 사용
- 페이지네이션 응용

**실행:**
```bash
./02-negative-limit-offset.sh
```

**주요 학습 포인트:**
- `LIMIT -3`: 마지막 3개 레코드
- `OFFSET -2`: 끝에서 2개 건너뛰기
- 역방향 페이지네이션 구현
- 서브쿼리 없이 tail 쿼리 작성

---

#### 3. JOIN Improvements (03-join-improvements)

**새로운 기능:** JOIN 성능 최적화 - Lazy materialization, Filter push-down, 자동 조건 유도

**테스트 내용:**
- Lazy materialization을 통한 메모리/CPU 최적화
- Filter push-down (PREWHERE-like optimization)
- 복잡한 WHERE 절의 자동 조건 유도
- 다중 테이블 JOIN 최적화

**실행:**
```bash
./03-join-improvements.sh
```

**주요 학습 포인트:**
- JOIN 시 블록 복제의 지연 수행 (lazy)
- 작은 필터를 다른 테이블 읽기에 활용
- 자동 조건 전파로 쿼리 최적화
- EXPLAIN으로 실행 계획 확인

---

#### 4. LIMIT BY ALL (04-limit-by-all)

**새로운 기능:** 그룹별 레코드 제한을 위한 새로운 문법

**테스트 내용:**
- `LIMIT BY ALL` 문법 사용
- 다중 컬럼 조합으로 그룹핑
- 데이터 샘플링 및 중복 제거
- 세션 분석 응용

**실행:**
```bash
./04-limit-by-all.sh
```

**주요 학습 포인트:**
- `LIMIT 2 BY ALL`: SELECT 목록의 고유 조합마다 2개씩
- 윈도우 함수 대신 간단한 문법 사용
- 데이터 품질 체크 및 샘플링
- 그룹별 첫/마지막 레코드 조회

---

#### 5. Auto Statistics (05-auto-statistics)

**새로운 기능:** 테이블 수준 자동 통계 수집 설정

**테스트 내용:**
- `auto_statistics_types` 설정
- minmax, uniq, countmin 통계 타입
- 통계 기반 JOIN 순서 자동 최적화
- system.statistics 테이블 조회

**실행:**
```bash
./05-auto-statistics.sh
```

**주요 학습 포인트:**
- 테이블 생성 시 자동 통계 활성화
- 통계를 활용한 쿼리 최적화
- JOIN 순서 자동 재배치
- 통계 메타데이터 확인

### 🔧 관리

#### ClickHouse 접속 정보

- **Web UI**: http://localhost:8123/play
- **HTTP API**: http://localhost:8123
- **TCP**: localhost:9000
- **User**: default (no password)

#### 유용한 명령어

```bash
# ClickHouse 상태 확인
cd ../../oss-docker
./status.sh

# CLI 접속
./client.sh 8123

# 로그 확인
docker logs clickhouse-25-10

# 중지
./stop.sh

# 완전 삭제
./stop.sh --cleanup
```

### 📂 파일 구조

```
25.10/
├── README.md                      # 이 문서
├── 00-setup.sh                    # ClickHouse 25.10 설치 스크립트
├── 01-qbit-vector-search.sh       # 벡터 거리 검색 테스트 실행 (Array(Float32), QBit 아님)
├── 01-qbit-vector-search.sql      # 벡터 거리 검색 SQL (Array(Float32), QBit 아님)
├── 02-negative-limit-offset.sh    # Negative LIMIT/OFFSET 테스트 실행
├── 02-negative-limit-offset.sql   # Negative LIMIT/OFFSET SQL
├── 03-join-improvements.sh        # JOIN 개선 테스트 실행
├── 03-join-improvements.sql       # JOIN 개선 SQL
├── 04-limit-by-all.sh             # LIMIT BY ALL 테스트 실행
├── 04-limit-by-all.sql            # LIMIT BY ALL SQL
├── 05-auto-statistics.sh          # Auto Statistics 테스트 실행
└── 05-auto-statistics.sql         # Auto Statistics SQL
```

### 🎓 학습 경로

#### 초급 사용자
1. **00-setup.sh** - 환경 구성 이해
2. **02-negative-limit-offset** - 간단한 문법부터 시작
3. **04-limit-by-all** - 데이터 그룹핑 이해

#### 중급 사용자
1. **01-qbit-vector-search** - 벡터 검색 개념 학습
2. **03-join-improvements** - JOIN 최적화 이해
3. **05-auto-statistics** - 통계 기반 최적화

#### 고급 사용자
- 모든 기능을 조합하여 실제 프로덕션 시나리오 구현
- EXPLAIN 명령으로 쿼리 실행 계획 분석
- 성능 벤치마킹 및 비교

### 🆕 25.10의 새로운 기능

- **`QBit` data type** — quantised vectors for vector search
- **Negative `LIMIT` / `OFFSET`** — count from the end of the result ([#88411](https://github.com/ClickHouse/ClickHouse/pull/88411))
- **`LIMIT BY ALL`** — expand the BY list to the selected expressions ([#84079](https://github.com/ClickHouse/ClickHouse/pull/84079))
- **Automatic statistics** — build statistics on all suitable columns ([#87241](https://github.com/ClickHouse/ClickHouse/pull/87241))
- **`naiveBayesClassifier`** — n-gram text classification ([#78700](https://github.com/ClickHouse/ClickHouse/pull/78700))
- **`sparse_gram` bloom filter index** — new skip index type ([#79985](https://github.com/ClickHouse/ClickHouse/pull/79985))
- **Apache Paimon support** — query Paimon tables ([#84423](https://github.com/ClickHouse/ClickHouse/pull/84423))
- **`conv`** — convert numbers between bases 2-36 ([#83058](https://github.com/ClickHouse/ClickHouse/pull/83058))
- **`quantilePrometheusHistogram`** — histogram quantile aggregate ([#86294](https://github.com/ClickHouse/ClickHouse/pull/86294))
- **`studentTTestOneSample`** — one-sample t-test aggregate ([#85436](https://github.com/ClickHouse/ClickHouse/pull/85436))
- **`Alias` table engine** — proxy to another table ([#87965](https://github.com/ClickHouse/ClickHouse/pull/87965))
- **Case-insensitive `startsWith` / `endsWith`** — optimised variants ([#87374](https://github.com/ClickHouse/ClickHouse/pull/87374))
- **Cloud login from the client** — `--login` with Cloud credentials ([#82753](https://github.com/ClickHouse/ClickHouse/pull/82753))
- **`SYSTEM RECONNECT ZOOKEEPER`** — force a Keeper reconnect ([#87318](https://github.com/ClickHouse/ClickHouse/pull/87318))
- **Delta Lake metadata system table** — inspect Delta metadata files ([#87263](https://github.com/ClickHouse/ClickHouse/pull/87263))

### 🔍 추가 자료

- **Official Release Blog**: [ClickHouse 25.10 Release](https://clickhouse.com/blog/clickhouse-release-25-10)
- **Release Presentation**: [25.10 Feature Deck](https://presentations.clickhouse.com/2025-release-25.10/)
- **ClickHouse Documentation**: [docs.clickhouse.com](https://clickhouse.com/docs)
- **Release Notes**: [Changelog 2025](https://clickhouse.com/docs/whats-new/changelog)

### 📝 참고사항

- 각 스크립트는 독립적으로 실행 가능합니다
- SQL 파일을 직접 읽고 수정하여 실험해보세요
- 테스트 데이터는 각 SQL 파일 내에서 생성됩니다
- 정리(cleanup)는 기본적으로 주석 처리되어 있습니다

### 🤝 기여

이 랩에 대한 개선 사항이나 추가 예제가 있다면:
1. 이슈 등록
2. Pull Request 제출
3. 피드백 공유

### 📄 라이선스

[MIT](../../../LICENSE) — 자유롭게 학습하고 수정하세요.

---

**Happy Learning! 🚀**

질문이나 이슈가 있으면 메인 [clickhouse-hols README](../../../README.md)를 참조하세요.
