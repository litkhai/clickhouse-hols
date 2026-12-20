#!/bin/sh
# Index TARGET_REPO. On 1.4.2 adding a repository from the API needs the repository-job sandbox
# (bubblewrap), which Docker Desktop's VM refuses, so the repository is an operator entry in .env.
set -eu
. "$(dirname "$0")/_env.sh"
if ! grep -q '^LOOM_CODE_REPOS_JSON=' "$STACK/.env"; then
  printf 'LOOM_CODE_REPOS_JSON=[{"org":"%s","namespace":"%s","repo":"%s","git_branch":"main","public":true,"org_readable":true}]\n' \
    "$LOOM_ORG" "$TARGET_NS" "$TARGET_REPO" >> "$STACK/.env"
fi
compose up -d loom >/dev/null 2>&1; wait_healthy
# The ingest pass clones the mirror but builds no first index: run the backfill.
start=$(date +%s)
compose exec -T loom loom code backfill --namespace "$TARGET_NS" --org "$LOOM_ORG" --embed 2>&1 \
  | grep -E '^backfill|^\s+\[|complete|exit 0' || true
echo "backfill wall time: $(( $(date +%s) - start )) s"
# 1.4.2 leaves an operator entry's stage at `cloning` after a full backfill (main settles it,
# server/cli/code_backfill.py enter_embedding); the plugin then tells the agent the index is
# incomplete. Move it to `embedding` and let Loom settle it from the vector coverage.
compose exec -T loom python - "$LOOM_ORG" "$TARGET_NS" <<'PY'
import asyncio, sys
from server.core.ch import get_client
from server.code.app.index.bootstrap import set_stage, _write_embed_stage
from server.code.store.index import CodeRepo
async def main(org, ns):
    c = get_client()
    if not c.connected:
        await c.connect()
    repo = CodeRepo()
    await set_stage(repo, org, ns, "embedding")
    print("stage:", await _write_embed_stage(repo, org, ns))
asyncio.run(main(*sys.argv[1:]))
PY
compose restart loom >/dev/null 2>&1; wait_healthy; sleep 15
api code.repos "{\"org\":\"$LOOM_ORG\"}" | python3 -c '
import json,sys
for r in json.load(sys.stdin)["repos"]:
    c=r["counts"]; print(r["namespace"], r["stage"], r["git_head"][:12], "files", c["code_files"], "symbols", c["code_symbols"], "edges", c["code_edges"], "chunks", c["code_chunks"], "embedded", c["code_chunks_embedded"])'
api code.coverage "{\"org\":\"$LOOM_ORG\",\"namespace\":\"$TARGET_NS\"}" | python3 -c '
import json,sys
for r in json.load(sys.stdin)["languages"]: print(" ", r["lang"], "files", r["files"], "symbols", r["symbols_treesitter"])'
