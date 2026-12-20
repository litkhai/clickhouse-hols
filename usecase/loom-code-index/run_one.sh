#!/bin/sh
# run_one.sh <arm> <task> <rep> — one headless Claude Code run on a clean clone of TARGET_REPO.
#   base     no Loom
#   loom     the Loom Claude Code plugin (--plugin-dir, from the release tag)
#   loomblk  the plugin, and the instruction block `loom-setup --write` adds to CLAUDE.md
# Memory is isolated per run (own namespace, no recall, no capture): only the code index is compared.
set -u
. "$(dirname "$0")/_env.sh"
arm=$1; id=$2; rep=$3
prompt=$(awk -F'\t' -v id="$id" '$1==id{print $2}' "$LAB/tasks.tsv")
tools="Read,Grep,Glob,Bash(grep:*),Bash(ls:*),Bash(cat:*),Bash(find:*),Bash(sed:*),Bash(head:*),Bash(wc:*)"
extra=""
if [ "$arm" != base ]; then
  tools="$tools,mcp__plugin_clickhouse-loom_loom"
  extra="--plugin-dir $WORK/loom/integrations/claude-code-plugin"
  export LOOM_NAMESPACE="ab-$arm-$id-$rep" LOOM_PROMPT_RECALL=off LOOM_CAPTURE_CONVERSATIONS=false \
    LOOM_SESSION_BRIEF=off LOOM_WORKING_MEMORY=off LOOM_SESSION_MEMORY_EVERY_TURNS=0 LOOM_SETUP_LINE=off
fi
wd=$WORK/target; [ "$arm" = loomblk ] && wd=$WORK/target-block
mkdir -p "$WORK/out"; cd "$wd" || exit 1
# shellcheck disable=SC2086
claude -p "$prompt" --model "${MODEL:-sonnet}" --output-format stream-json --verbose --setting-sources project \
  --allowedTools "$tools" --disallowedTools "Edit,Write,NotebookEdit,WebFetch,WebSearch" \
  --max-budget-usd 1 $extra </dev/null >"$WORK/out/$arm-$id-$rep.jsonl" 2>"$WORK/out/$arm-$id-$rep.err"
