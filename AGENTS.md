# AGENTS.md

> Harness: khai-harness core@d5f6a9b · context public · bilingual yes

Instructions for coding agents working in this repository.

The root [`README.md`](README.md) documents lab conventions, credential handling and the CI jobs.
**Read [`MAINTAINING.md`](MAINTAINING.md) before adding, renaming, moving or linking a lab, and before
committing** — it holds the couplings that have already broken `main`. The short version:

- The published site is generated from the root README's area tables. A lab with no row there gets
  no page, silently — CI stays green.
- Adding or renaming a lab touches four places: the lab directory, the English table, the Korean
  table, and the regenerated, committed `docs/` (`python3 .github/scripts/build_site.py`).
- Never link to a lab that does not exist yet; the `links` job fails. Use a code span.
- Before committing: `check_links.py`, `check_syntax.sh`, `build_site.py --check`.
- `tools/hol run <lab>` runs a lab whose `lab.yaml` sets a `tier`. On 2026-12-06 `tools/hol list` shows 82 labs, 32 with a tier: 31 are T0 and run in `smoke` (`tools/hol list --tier T0`), `local/releases/25.8` is T1 — needs MinIO.
- A lab reaches the notes site only when its `lab.yaml` sets `web: true` with `title_ko`, `summary_ko`, `category` (`tools/lab.schema.md`). `build_site.py` writes `docs/labs.json`; the `site` job checks it. Never set `web` without the owner's choice for that lab.

## 한국어 요약

- 사이트는 루트 `README.md` 표에서 생성됩니다. 표에 행이 없는 실습은 조용히 빠집니다.
- 실습 추가·이름 변경은 네 곳: 실습 디렉터리, 영문 표, 한글 표, 재생성한 `docs/` 커밋.
- 아직 없는 실습으로 링크를 걸지 않습니다. 커밋 전 검사 세 가지를 돌립니다.
- 자세한 절차(실습 옮기기, `tools/hol`, 이중 언어)는 `MAINTAINING.md`.
- 노트 사이트에는 `lab.yaml`에 `web: true`와 `title_ko`·`summary_ko`·`category`가 있는 실습만 실립니다(`tools/lab.schema.md`). `build_site.py`가 `docs/labs.json`을 쓰고 `site` 잡이 검사합니다. 소유자가 실습별로 정하지 않은 `web`은 설정하지 않습니다.
- 공통 절차(검증 문구, 이슈·PR, 모델 역할, 시크릿)는 아래 생성 구간에 있습니다.

<!-- harness:core start — khai-harness core@d5f6a9b · context public · 손으로 고치지 마세요 -->
**Context: public.** Public sources only — nothing from company connectors, internal hosts, internal wikis or
private repositories, and no link to them. gitleaks must pass before every commit. Claims name what was run.

Cursor/Grok: read `../khai-harness/runtime/cursor/README.md`; if `~/.config/khai-harness/active` is missing, say so.

## core — procedure for every repository and agent

The repository's own `AGENTS.md` adds its norms; this file does not repeat them.
Details are read on demand from `reference/`, never loaded automatically.

### Principles
<!-- from: runpod-hols AGENTS.md "Never" (3 of 5; the other two stay there) -->
- **Never spend without asking.** Deploying, launching paid compute, `terraform apply`. Read-only queries need no permission.
- **Never state a version, API shape or limit from memory.** Read the installed source, the live API or the published spec, and record in the page how it was confirmed.
- **Never commit secrets** — see Secrets.

### Evidence
<!-- from: runpod-hols AGENTS.md "Mistakes already made" (6 rows) -->
| What happened | Lesson |
|---|---|
| A log limit was documented as 10 MB, copying the SDK's own comment; the constant was 4096 | Vendor comments are not evidence |
| An SDK pin was bumped and "read at 1.11.0" stayed in six files | Version claims have locations; grep for all of them |
| A section was inserted at an anchor a previous trim had removed — the edit silently no-op'd | Assert the anchor exists before replacing |
| "The index lacks the repo" was claimed; the control query also returned zero | A negative with no positive control is not a result |
| A docs checker passed on its first run | Passing proves nothing. Inject the fault and watch it fire |
| Paths were flip-flopped instead of reading the build documentation | Find the documentation first. When it does not exist, say so |

### Verification claims
<!-- from: clickhouse-hols AGENTS.md "Verification claims" + "Running labs" (same rule in the 4 split repos) -->
Docs state the version a thing was verified against (e.g. *"Verified on <product> <version>"*).
Only write or update that line when it was actually executed end to end against that version.
If you change something without running it, leave the existing claim alone and say what was not re-run.
A green run of a narrower check (a smoke run on a newer image, a plan or validate) is not a reason to change it.

### Tracking work
<!-- from: clickhouse-hols AGENTS.md "Tracking work" (same text in the 4 split repos) -->
Planned work, re-verification and follow-ups are **issues**; every change lands through a
**pull request** that references its issue (`Closes #N`), from a sibling `git worktree`: other sessions share the checkout. Bulk clean-up deletes only what the user saw listed (`reference/worktrees.md`). `STATUS.md` is a snapshot of the
current state and links to the open issues instead of keeping its own to-do list. When you find
something to do that you are not doing now, open an issue rather than writing it into a README
or `STATUS.md`. A closing keyword goes only next to an issue the change finishes, in the PR body and in
the commit messages (GitHub closes from both); a partial step says "part of #N". Without the `#` nothing closes. Several issues at once: one integration branch, one PR, merged when the user asks. Labels: `re-verify` (changed but not re-run), `enhancement`, `docs`, `ops`, `security`.

### Model roles
<!-- from: clickhouse-hols AGENTS.md "Model roles" (same text in the 4 split repos) + delegation economics (khai-harness #53, measured 2026-10-03) -->
| Role | Model | Does |
|---|---|---|
| Lead | **Opus** | Plans and designs, writes and updates docs (READMEs, `AGENTS.md`, `STATUS.md`, issues, PR descriptions), splits the work into tasks, reviews what comes back |
| Implementer | **Sonnet** | Writes the code, scripts and SQL for a task the lead hands over, runs the checks, opens the PR |
| Status checker | **Haiku** | Read-only: CI results (and `smoke`, where the repository has one), open issues and PRs, link and syntax checks, what changed since the last look |

The lead gives the implementer one task at a time with the design and the files to touch; the
implementer does not change the design or the docs' claims on its own. Only a real end-to-end
run updates a verification claim, whichever model ran it.
A repository whose `AGENTS.md` has its own model-roles table uses that table instead (models differ between personal and company work).
**Delegated work costs context, not output:** every call re-reads the conversation so far, so an agent's steps get dearer the longer it runs.
- One commit-sized task per fresh sub-agent; state passes through `spec.md` and the files, not a long conversation. Review fixes and small edits inside an existing design the lead does itself, and the lead starts a new session per split.
- No agent waits more than 5 minutes (its cache expires and the whole context is written again): run long jobs in the background, or replay recorded data.
- A demo is done when the audience sees each scenario work once: the simplest implementation, one positive and one negative check per scenario, realism at the minimum until asked for, and asked for with a cost estimate.
- A PR from delegated work states its cost: khai-harness `runtime/claude-code/cost.py <session>` (API list-price equivalent).

### Bilingual docs
<!-- from: clickhouse-hols AGENTS.md "Bilingual parity" -->
In a repository that declares `bilingual yes`: one README per lab, English first, `## English` / `## 한국어`.
When you edit substance in one language, edit the other. Details: `reference/bilingual.md`.

### Secrets
<!-- from: clickhouse-hols AGENTS.md "Before you commit" (gitleaks, core.hooksPath, hygiene) + runpod-hols "Never" (.env) -->
- Enable the guard once per clone: `git config core.hooksPath .githooks` (gitleaks).
- Never track a file that a `.gitignore` rule matches — ignore rules do not apply retroactively.
- No host paths (`/Users/…`, `/home/…`) in non-markdown files — derive paths from `BASH_SOURCE` or `__file__`.
- Never commit Terraform state or any zip-shaped file (a saved `tfplan` embeds the whole state).
- `.env` holds a live key, mode 600, gitignored.

### Customer identifiers
<!-- new: DESIGN v2 decision 6 -->
No customer names, hosts, accounts or alias maps in any repository. When text looks like one —
a name, a domain, a number with no source — do not write it; stop and ask.

### Roles (for runtimes that read only this file)
<!-- new: DESIGN v2 §4.1 — Claude Code reads the same roles from runtime/claude-code/agents/ -->
- `dev` implements one task from its `spec.md`; touches only `allowed`; runs every `verify` line and pastes the output; reports files changed, commands and output, what was not run, gaps in the spec.
- `sa` designs deliverables; every number carries its grade: measured (when, configuration) · vendor doc (link, date read) · unmeasured (marked as a hypothesis).
- `status` is read-only: CI (pick runs by `headSha`), open issues and PRs, drift, changes since the last check.
- If `AGENTS.md` and `spec.md` conflict, stop and ask.
<!-- harness:core end -->
