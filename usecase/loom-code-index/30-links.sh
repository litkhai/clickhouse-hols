#!/bin/sh
# Lessons linked to code, then the code changes. Saves two lessons that name indexed symbols,
# reads their links, then makes one commit INSIDE the container's mirror (nothing is pushed):
#   ssm_run -> ssm_exec (rename, every occurrence)   and   keep_for's rule edited (body change)
# and indexes that commit with a pinned backfill. Run after 20-ab.sh: the index moves to the new tree.
set -eu
. "$(dirname "$0")/_env.sh"
# The repository tag the plugin prints at session start: sha256 of "github.com/<owner>/<name>", 10 hex.
TAG="repo:$(printf '%s' "github.com/$TARGET_REPO" | shasum -a 256 | cut -c1-10)"
show() {
  for k in lesson-ssm-run lesson-keep-for; do
    api memory.get "{\"namespace\":\"local\",\"memory_key\":\"$k\"}" | python3 -c '
import json,sys; d=json.load(sys.stdin)
for l in d["code"]: print(" ", sys.argv[1], "->", l["symbol"] or l["path"], l["start_line"], l["end_line"], l["state"], l["changed_since"][:8], "was:", l["was_symbol"] or "-")' "$k"
  done
}
api memory.set "{\"namespace\":\"local\",\"memory_key\":\"lesson-ssm-run\",\"tags\":[\"$TAG\"],\"value\":\"In the direct-vs-cache lab, \`ssm_run\` takes the timeout in seconds as its first argument; 20-push.sh uses 120 because the build step is slow.\"}" >/dev/null
api memory.set "{\"namespace\":\"local\",\"memory_key\":\"lesson-keep-for\",\"tags\":[\"$TAG\"],\"value\":\"\`keep_for()\` in keys.py must stay in step with lab_keep() in pg/01-schema.sql, or the fingerprint check fails.\"}" >/dev/null
echo "lessons saved with $TAG; waiting for the memory_code_links worker"; sleep 60
echo "before:"; show
M=/app/var/code_repos/$(basename "$TARGET_REPO").git
compose exec -T loom sh -c "
set -e; T=\$(mktemp -d); git clone -q $M \$T/w; cd \$T/w; git checkout -q main
sed -i 's/\bssm_run\b/ssm_exec/g' labs/serving/direct-vs-cache/_lib.sh labs/serving/direct-vs-cache/20-push.sh labs/serving/direct-vs-cache/30-run.sh
sed -i '29s/\"birthday\"/\"phone\"/' labs/postgres/clickpipes-decrypt-api-refresh/keys.py
git -c user.name=lab -c user.email=lab@example.invalid commit -qam 'lab: rename ssm_run, edit keep_for (local mirror only)'
git push -q origin main; git rev-parse --short HEAD > /tmp/lab-commit"
c=$(compose exec -T loom cat /tmp/lab-commit | tr -d '\r\n')
echo "local commit $c"
# code.refresh would fetch GitHub first and put main back; a pinned backfill implies --no-fetch.
compose exec -T loom loom code backfill --namespace "$TARGET_NS" --org "$LOOM_ORG" --embed --commit "$c" >/dev/null 2>&1
sleep 60
echo "after:"; show
