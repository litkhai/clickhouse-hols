# Loom code index on a shell/SQL lab repository: install, index, and an A/B with Claude Code

[English](#english) | [한국어](#한국어)

---

## English

[ClickHouse Loom](https://github.com/ClickHouse/loom) is an open-source, self-hosted memory layer and
code index for coding agents, stored in ClickHouse and served over MCP, HTTP and a Claude Code plugin.
Its README says it is not an officially supported ClickHouse product. This lab installs it locally,
indexes one public repository of these labs
([litkhai/clickhouse-cloud-aws-hols](https://github.com/litkhai/clickhouse-cloud-aws-hols), mostly shell,
SQL and Terraform), and asks one question: **does the Claude Code plugin change cost, turns or
accuracy on code-navigation questions whose answers are known?** It also checks the part that sets
Loom apart, a lesson linked to the code it names that reports when that code changes.

**Verified on Loom 1.4.2** (build `40732fbd`, the `v1.4.2` tag) with its bundled
`clickhouse/clickhouse-server:26.11.9.22`, 2026-12-20 between 14:44 and 15:12 UTC, steps 00–30.
Claude Code 2.1.330 in print mode, model alias `sonnet`. Machine: Docker Desktop on macOS (Apple
silicon), Docker VM 16 GiB, with other labs' containers running, so timings are indicative only.
Embeddings: Loom's local `bge-small` (384 dimensions). No hosted LLM key was set (`llm_provider: fake`),
so conversation extraction, reranking and `memory.ask` synthesis were not exercised.

### Steps

| Step | What it does |
|---|---|
| `00-up.sh` | Clones the `v1.4.2` tag and runs its `install.sh --bundled` into `.work/stack`, with `LOOM_ADOPTION_TELEMETRY_ENABLED=false` and `LOOM_CONNECT=none` (no agent client is changed) |
| `10-index.sh` | Lists the repository in `LOOM_CODE_REPOS_JSON`, runs `loom code backfill --embed`, settles the index stage (below), prints counts and language coverage |
| `20-ab.sh` | Clones the repository twice at the indexed commit, adds the `loom-setup --write` block to one copy's `CLAUDE.md`, runs `tasks.tsv` × 3 arms × `REPS` through `run_one.sh`, writes `results/ab-<date>.md` |
| `30-links.sh` | Saves two lessons that name indexed symbols, makes one commit inside the container's mirror (nothing is pushed) that renames one symbol and edits another, indexes it, reads the links again |
| `99-down.sh` | `docker compose down -v`: index, memories and mirrors are deleted |

```bash
./00-up.sh && ./10-index.sh && ./20-ab.sh && ./30-links.sh
./99-down.sh
```

The A/B spends Claude usage: the 42 runs recorded here cost 2.85 USD (`total_cost_usd` summed).

### Install: what the documented paths did on 2026-12-20

| Path | Result |
|---|---|
| `npx @clickhouse/loom-lite` | npm `E404`: the package is not published. Lite 1.4.1 pins `chdb-core==26.11.2`; PyPI has 26.11.1, and 26.11.2 is a release candidate on GitHub (rc.6, 2026-12-08). Lite's README says both packages are published once that engine is on PyPI |
| Docker stack (`install.sh --bundled`) | Works. Image pulls on arm64: `loom` 781 MB, `loom-extractor` 121 MB (compressed) |
| Add the repository with `code.repo.add` | `SANDBOX_UNAVAILABLE`: the repository-job sandbox (bubblewrap) needs unprivileged user namespaces, which the Docker Desktop VM does not allow. An operator entry in `LOOM_CODE_REPOS_JSON` works instead. Without the sandbox, Loom logs that repository jobs run unsandboxed |
| First index | The ingest pass clones the mirror (2 s) but builds no index. `loom code backfill --embed` does: 137 s, 425 files indexed (75 excluded), 4,585 chunks all embedded, 2,863 symbols, 1,493 edges |
| Stage after the backfill | Stays `cloning` on 1.4.2, and the plugin then tells the agent the index is incomplete. Loom's `main` settles an operator entry at the end of a full backfill; `10-index.sh` does the same with Loom's own functions (`set_stage`, `_write_embed_stage`), after which the stage is `ready` |
| Single-user org | With `LOOM_AUTH_REQUIRED=false` requests act in the self-signup org, `dev`. The entry needs `"org_readable": true`, or the plugin reports that the session is not a reader of the code namespace |

Memory after indexing: `loom` 810 MiB, `clickhouse` 1.15 GiB, `extractor` 28 MiB. Full log:
[`results/index-2026-12-20.txt`](results/index-2026-12-20.txt).

### A/B design

Six questions about the target repository, each with a known answer ([`tasks.tsv`](tasks.tsv),
[`answers.tsv`](answers.tsv)): callers of a shell function and their arguments (t1), the SQL function
a Python function mirrors and its definition line (t2), every script that defines one of two
functions (t3), a Python UDF and the SQL that calls it (t4), the scripts a shell-function change
affects, with an arm label named `ch` as a trap (t5), the Python callers of a helper (t6).

| Arm | Setup |
|---|---|
| `base` | No Loom |
| `loom` | The plugin from the tag's `integrations/claude-code-plugin` via `--plugin-dir`; its MCP tools allowed |
| `loomblk` | As `loom`, plus the four-line block `loom-setup --write` adds to `CLAUDE.md` |

Every run: `claude -p --model sonnet --setting-sources project`, read-only tools (Read, Grep, Glob,
read-only shell), edits and web disallowed, the clone at the indexed commit. Memory is isolated in the
Loom arms (own namespace per run, no recall, no capture), so only the code index is compared. A first
attempt without that isolation was discarded: with no LLM key, the plugin's session capture saved
"fake-extracted" text built from earlier runs' answers, and later runs recalled it.
Correct = the final answer holds every required item (`summarize.py`); extra items were checked by
reading every answer ([`results/ab-2026-12-20-answers.md`](results/ab-2026-12-20-answers.md)).

### A/B results

Core matrix, 6 tasks × 3 arms × 2 repeats ([`results/ab-2026-12-20.md`](results/ab-2026-12-20.md)):

| Arm | Correct | Mean cost (USD) | Mean turns | Mean seconds | Mean input tokens | Loom tool calls |
|---|---|---|---|---|---|---|
| `base` | 10 / 12 | 0.0620 | 2.8 | 7.7 | 105,429 | 0 |
| `loom` | 12 / 12 | 0.0694 (+12%) | 3.3 | 8.8 | 112,731 | 0 |
| `loomblk` | 12 / 12 | 0.0724 (+17%) | 3.5 | 9.5 | 121,409 | 0 |

- **The agent never called a Loom tool**, in 24 plugin runs, with or without the `CLAUDE.md` block
  (whose first line tells it to use its own search first). It answered with Grep and Read every time.
- **The plugin still acted through its hooks.** The Loom server logged 24 `code.search` calls in the
  window, one per plugin run: the prompt hook searches the index with each prompt and adds up to three
  pointers (path and line range) to the request.
- **The two misses were both t2 in `base`.** Repeated to five runs: `base` 2 / 5, `loom` 5 / 5. The
  `base` runs that missed grepped once, found the comment that names `lab_keep()`, and stopped without
  the definition line. Every `loom` run first read `keys.py` (the pointer the prompt search returns
  first is `keys.py:28-29`) and then grepped `lab_keep` in the schema file.
- **Cost and context went up** by 12% and 17%: the session-start text and the prompt pointers are
  input on every turn.

### Code index answers, queried directly

| Question | `code.callers` | Known answer |
|---|---|---|
| Callers of `num` (Python) | `f`, `main` | `f`, `main` |
| Callers of `ssm_run` (shell function in `_lib.sh`, called from the top level of scripts that source it) | none | `20-push.sh`, `30-run.sh` |

Language coverage after the backfill: shell 105 files, SQL 66, docs 57, HCL 51, Python 35, Go 9.
Shell gets tree-sitter symbols (184); SQL files are indexed as text unless
`LOOM_CODE_SQL_STATEMENT_RECORDS` is on; no compiler tier ran.

### Lessons linked to code ([`results/links-2026-12-20.txt`](results/links-2026-12-20.txt))

| Lesson text names | Link before | After a commit that renames `ssm_run` → `ssm_exec` (every occurrence) and edits `keep_for`'s rule |
|---|---|---|
| `` `ssm_run` `` and `20-push.sh` | `_lib::ssm_run` `_lib.sh` 30–52, `fresh`; file `20-push.sh`, `fresh` | `_lib::ssm_exec`, `changed` since `8cd6dac`, `was: ssm_run`; `20-push.sh`, `changed` |
| `` `keep_for()` `` and `lab_keep()` | `keys::keep_for` `keys.py` 28–29, `fresh`; no link for the SQL function | `keys::keep_for`, `changed` since `8cd6dac` |

The link followed the rename to the new name. It read `changed`, not `moved`, because the rename also
changed the function's own text. The commit was made only in the container's mirror: `code.refresh`
fetches GitHub first and put `main` back, so the commit was indexed with
`loom code backfill --commit 8cd6dac` (which does not fetch).

### Limits

One repository, mostly shell and SQL, at one commit; six questions that grep answers well; two
repeats (five for t2); one model. Questions that need a call graph across many files, a larger
repository, or a language with a compiler tier (TypeScript, Python, Go via SCIP) were not run, and the
plugin's memory features were turned off for the comparison.

---

## 한국어

[ClickHouse Loom](https://github.com/ClickHouse/loom)은 코딩 에이전트용 오픈소스 셀프 호스팅 메모리
계층이자 코드 인덱스다. 데이터는 ClickHouse에 저장하고 MCP, HTTP, Claude Code 플러그인으로 제공한다.
README에는 ClickHouse의 공식 지원 제품이 아니라고 적혀 있다. 이 실습은 Loom을 로컬에 설치하고, 이
실습 저장소 가운데 공개 저장소 하나([litkhai/clickhouse-cloud-aws-hols](https://github.com/litkhai/clickhouse-cloud-aws-hols),
대부분 셸·SQL·Terraform)를 색인한 뒤 한 가지를 묻는다. **정답을 아는 코드 탐색 질문에서 Claude Code
플러그인이 비용, 턴 수, 정확도를 바꾸는가?** Loom만의 기능인 "코드에 연결된 교훈이 그 코드가 바뀌면
알려 주는지"도 함께 확인한다.

**Loom 1.4.2에서 검증**(빌드 `40732fbd`, `v1.4.2` 태그), 번들 `clickhouse/clickhouse-server:26.11.9.22`,
2026-12-20 14:44–15:12 UTC, 00–30단계. Claude Code 2.1.330 print 모드, 모델 별칭 `sonnet`. 장비는
macOS(Apple silicon)의 Docker Desktop, Docker VM 16 GiB이고 다른 실습 컨테이너가 함께 돌았으므로
시간은 참고값이다. 임베딩은 Loom 내장 `bge-small`(384차원)이다. 호스팅 LLM 키는 넣지 않았으므로
(`llm_provider: fake`) 대화 추출, 재순위화, `memory.ask` 합성은 확인 범위가 아니다.

### 단계

| 단계 | 하는 일 |
|---|---|
| `00-up.sh` | `v1.4.2` 태그를 받아 `install.sh --bundled`로 `.work/stack`에 설치한다. `LOOM_ADOPTION_TELEMETRY_ENABLED=false`, `LOOM_CONNECT=none`(에이전트 클라이언트 설정은 건드리지 않음) |
| `10-index.sh` | 저장소를 `LOOM_CODE_REPOS_JSON`에 등록하고 `loom code backfill --embed`를 실행한 뒤 색인 단계를 정리하고(아래), 개수와 언어별 범위를 출력한다 |
| `20-ab.sh` | 색인된 커밋으로 저장소를 두 번 클론하고 한쪽 `CLAUDE.md`에 `loom-setup --write` 블록을 넣는다. `tasks.tsv` × 3개 조건 × `REPS`를 `run_one.sh`로 돌려 `results/ab-<날짜>.md`를 쓴다 |
| `30-links.sh` | 색인된 심볼을 언급하는 교훈 두 개를 저장하고, 컨테이너 안 미러에만(푸시 없음) 심볼 하나의 이름을 바꾸고 다른 하나를 고치는 커밋을 만들어 색인한 뒤 링크를 다시 읽는다 |
| `99-down.sh` | `docker compose down -v`: 인덱스, 메모리, 미러를 지운다 |

```bash
./00-up.sh && ./10-index.sh && ./20-ab.sh && ./30-links.sh
./99-down.sh
```

A/B는 Claude 사용량을 쓴다. 여기 기록한 42회 실행은 2.85 USD였다(`total_cost_usd` 합계).

### 설치: 2026-12-20에 문서대로 해 본 결과

| 경로 | 결과 |
|---|---|
| `npx @clickhouse/loom-lite` | npm `E404`: 패키지가 아직 공개되지 않았다. Lite 1.4.1은 `chdb-core==26.11.2`를 고정하는데 PyPI에는 26.11.1까지 있고 26.11.2는 GitHub의 릴리스 후보(rc.6, 2026-12-08)다. Lite README는 이 엔진이 PyPI에 올라오면 두 패키지를 공개한다고 적고 있다 |
| Docker 스택(`install.sh --bundled`) | 동작한다. arm64 이미지 압축 크기는 `loom` 781 MB, `loom-extractor` 121 MB |
| `code.repo.add`로 저장소 추가 | `SANDBOX_UNAVAILABLE`: 저장소 작업 샌드박스(bubblewrap)에는 비특권 user namespace가 필요한데 Docker Desktop VM이 허용하지 않는다. 대신 `LOOM_CODE_REPOS_JSON`의 운영자 항목으로 등록하면 된다. 샌드박스가 없으면 Loom은 저장소 작업을 샌드박스 없이 실행한다고 로그를 남긴다 |
| 첫 색인 | ingest 패스는 미러만 클론하고(2초) 인덱스는 만들지 않는다. `loom code backfill --embed`가 만든다: 137초, 파일 425개 색인(75개 제외), 청크 4,585개 전부 임베딩, 심볼 2,863개, 엣지 1,493개 |
| backfill 뒤 단계 | 1.4.2에서는 `cloning`에 머물고, 플러그인은 에이전트에게 색인이 덜 됐다고 알린다. Loom `main`은 전체 backfill 끝에 운영자 항목의 단계를 정리한다. `10-index.sh`는 Loom 자신의 함수(`set_stage`, `_write_embed_stage`)로 같은 일을 하고, 그러면 단계가 `ready`가 된다 |
| 단일 사용자 org | `LOOM_AUTH_REQUIRED=false`에서는 요청이 self-signup org인 `dev`로 처리된다. 항목에 `"org_readable": true`가 있어야 하며, 없으면 플러그인이 이 세션은 코드 네임스페이스를 읽을 수 없다고 알린다 |

색인 후 메모리는 `loom` 810 MiB, `clickhouse` 1.15 GiB, `extractor` 28 MiB였다. 전체 기록:
[`results/index-2026-12-20.txt`](results/index-2026-12-20.txt).

### A/B 설계

대상 저장소에 대해 정답을 아는 질문 여섯 개([`tasks.tsv`](tasks.tsv), [`answers.tsv`](answers.tsv)):
셸 함수의 호출 위치와 인자(t1), Python 함수가 따라 하는 SQL 함수와 그 정의 줄(t2), 두 함수 중
하나를 정의하는 모든 스크립트(t3), Python UDF와 그것을 호출하는 SQL(t4), 셸 함수를 바꿀 때 영향받는
스크립트(t5, `ch`라는 이름의 실험 조건 라벨이 함정), 보조 함수의 Python 호출자(t6).

| 조건 | 구성 |
|---|---|
| `base` | Loom 없음 |
| `loom` | 태그의 `integrations/claude-code-plugin`을 `--plugin-dir`로 불러오고 MCP 도구를 허용 |
| `loomblk` | `loom`과 같고, `loom-setup --write`가 `CLAUDE.md`에 넣는 네 줄 블록을 추가 |

모든 실행은 `claude -p --model sonnet --setting-sources project`, 읽기 전용 도구(Read, Grep, Glob,
읽기 전용 셸), 편집·웹 금지, 클론은 색인된 커밋이다. Loom 조건은 메모리를 격리했다(실행마다 별도
네임스페이스, 회상 없음, 수집 없음). 따라서 코드 인덱스만 비교한다. 격리 없이 돌린 첫 시도는
버렸다. LLM 키가 없으니 플러그인의 세션 수집이 앞선 실행의 답에서 만든 "fake-extracted" 텍스트를
저장했고, 뒤 실행이 그것을 회상했기 때문이다.
정답 판정은 최종 답에 필수 항목이 모두 있는지로 했고(`summarize.py`), 틀린 항목이 섞였는지는 모든
답을 읽어 확인했다([`results/ab-2026-12-20-answers.md`](results/ab-2026-12-20-answers.md)).

### A/B 결과

기본 행렬, 질문 6개 × 조건 3개 × 반복 2회([`results/ab-2026-12-20.md`](results/ab-2026-12-20.md)):

| 조건 | 정답 | 평균 비용(USD) | 평균 턴 | 평균 초 | 평균 입력 토큰 | Loom 도구 호출 |
|---|---|---|---|---|---|---|
| `base` | 10 / 12 | 0.0620 | 2.8 | 7.7 | 105,429 | 0 |
| `loom` | 12 / 12 | 0.0694 (+12%) | 3.3 | 8.8 | 112,731 | 0 |
| `loomblk` | 12 / 12 | 0.0724 (+17%) | 3.5 | 9.5 | 121,409 | 0 |

- **에이전트는 Loom 도구를 한 번도 호출하지 않았다.** 플러그인 실행 24회 모두, `CLAUDE.md` 블록이
  있어도 마찬가지였다(블록 첫 줄이 자기 검색을 먼저 하라고 한다). 답은 매번 Grep과 Read로 냈다.
- **플러그인은 훅으로는 일을 했다.** 같은 시간대 Loom 서버에는 `code.search`가 24번, 플러그인 실행마다
  한 번씩 기록됐다. 프롬프트 훅이 프롬프트마다 인덱스를 검색해 요청에 포인터(경로와 줄 범위)를 최대
  세 개 붙인다.
- **틀린 두 번은 모두 `base`의 t2였다.** 다섯 번으로 늘리니 `base` 2 / 5, `loom` 5 / 5였다. 틀린
  `base` 실행은 grep을 한 번 하고 `lab_keep()`을 언급한 주석을 찾은 뒤 정의 줄 없이 멈췄다. `loom`
  실행은 모두 먼저 `keys.py`를 읽고(프롬프트 검색이 첫 번째로 돌려주는 포인터가 `keys.py:28-29`) 스키마
  파일에서 `lab_keep`을 grep했다.
- **비용과 컨텍스트는 12%, 17% 늘었다.** 세션 시작 문구와 프롬프트 포인터가 매 턴 입력에 들어간다.

### 코드 인덱스에 직접 질의한 결과

| 질문 | `code.callers` | 정답 |
|---|---|---|
| `num`(Python)의 호출자 | `f`, `main` | `f`, `main` |
| `ssm_run`(`_lib.sh`의 셸 함수, 이 파일을 source하는 스크립트의 최상위에서 호출)의 호출자 | 없음 | `20-push.sh`, `30-run.sh` |

backfill 후 언어별 범위: 셸 105개 파일, SQL 66, 문서 57, HCL 51, Python 35, Go 9. 셸은 tree-sitter
심볼(184개)을 얻고, SQL 파일은 `LOOM_CODE_SQL_STATEMENT_RECORDS`를 켜지 않으면 텍스트로 색인된다.
컴파일러 계층은 돌지 않았다.

### 코드에 연결된 교훈([`results/links-2026-12-20.txt`](results/links-2026-12-20.txt))

| 교훈이 언급한 것 | 변경 전 링크 | `ssm_run` → `ssm_exec`(모든 위치) 이름 변경과 `keep_for` 규칙 수정 커밋 후 |
|---|---|---|
| `` `ssm_run` ``과 `20-push.sh` | `_lib::ssm_run` `_lib.sh` 30–52, `fresh`; 파일 `20-push.sh`, `fresh` | `_lib::ssm_exec`, `8cd6dac`부터 `changed`, `was: ssm_run`; `20-push.sh`, `changed` |
| `` `keep_for()` ``와 `lab_keep()` | `keys::keep_for` `keys.py` 28–29, `fresh`; SQL 함수는 링크 없음 | `keys::keep_for`, `8cd6dac`부터 `changed` |

링크는 이름이 바뀐 함수를 따라갔다. 함수 본문 안의 이름도 함께 바뀌었으므로 `moved`가 아니라
`changed`로 읽혔다. 커밋은 컨테이너 안 미러에서만 만들었다. `code.refresh`는 먼저 GitHub에서 가져와
`main`을 되돌렸으므로, 가져오기를 하지 않는 `loom code backfill --commit 8cd6dac`로 그 커밋을 색인했다.

### 한계

저장소 하나(대부분 셸과 SQL), 커밋 하나, grep으로 잘 풀리는 질문 여섯 개, 반복 2회(t2는 5회),
모델 하나다. 여러 파일에 걸친 호출 그래프가 필요한 질문, 더 큰 저장소, 컴파일러 계층이 있는
언어(SCIP로 TypeScript, Python, Go)는 돌리지 않았고, 비교를 위해 플러그인의 메모리 기능은 껐다.
