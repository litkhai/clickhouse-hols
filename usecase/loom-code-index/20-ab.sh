#!/bin/sh
# Same six questions, three arms, REPS repeats, PAR runs at a time. Needs Claude Code signed in.
set -eu
. "$(dirname "$0")/_env.sh"
REPS=${REPS:-2}; PAR=${PAR:-3}
for d in target target-block; do
  [ -d "$WORK/$d" ] || git clone -q "https://github.com/$TARGET_REPO.git" "$WORK/$d"
done
# The clone must sit at the indexed commit, or the plugin's code shunt stands down.
head=$(api code.repos "{\"org\":\"$LOOM_ORG\"}" | python3 -c 'import json,sys; print(json.load(sys.stdin)["repos"][0]["git_head"])')
for d in target target-block; do git -C "$WORK/$d" checkout -q "$head"; done
(cd "$WORK/target-block" && node "$WORK/loom/integrations/claude-code-plugin/bin/loom-setup.mjs" --write >/dev/null)
claude --version
for rep in $(seq 1 "$REPS"); do for t in $(cut -f1 "$LAB/tasks.tsv"); do for a in base loom loomblk; do
  echo "$a $t $rep"; done; done; done | xargs -P "$PAR" -L 1 "$LAB/run_one.sh"
python3 "$LAB/summarize.py" "$WORK/out" > "$LAB/results/ab-$(date -u +%Y-%m-%d).md"
cat "$LAB/results/ab-$(date -u +%Y-%m-%d).md"
