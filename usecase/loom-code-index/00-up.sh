#!/bin/sh
# Install the Loom Docker stack (server + bundled ClickHouse + document extractor) under .work/stack.
# Uses the installer of the release tag; no agent client is wired (LOOM_CONNECT=none), telemetry off.
set -eu
. "$(dirname "$0")/_env.sh"
mkdir -p "$WORK"
[ -d "$WORK/loom" ] || git clone -q --depth 1 --branch "v$LOOM_VERSION" https://github.com/ClickHouse/loom.git "$WORK/loom"
LOOM_INSTALL_DIR=$STACK LOOM_VERSION=$LOOM_VERSION LOOM_ADOPTION_TELEMETRY_ENABLED=false LOOM_CONNECT=none \
  sh "$WORK/loom/install.sh" --bundled </dev/null
wait_healthy
curl -fsS "$LOOM_URL/v1/health" | python3 -c 'import json,sys; d=json.load(sys.stdin); print("loom", d["version"], "status", d["status"], "llm", d["llm_provider"], "embedder", d["embedding_model"])'
grep -E '^LOOM_(AUTH_REQUIRED|ADOPTION_TELEMETRY_ENABLED)=' "$STACK/.env"
