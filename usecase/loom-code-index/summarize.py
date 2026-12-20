#!/usr/bin/env python3
"""summarize.py <out dir> [--max-rep N] [--answers] — per-run rows and per-arm means from the stream-json transcripts.

A run is correct when its final answer holds every required item of answers.tsv (REQUIRED below).
Extra, wrong items are judged by reading the answers: grades.tsv (task, arm, rep, verdict, note)
overrides the automatic verdict where a reviewer wrote one."""
import collections, glob, json, os, statistics, sys

REQUIRED = {
    "t1": ["30-run.sh", "60", "20-push.sh", "120"],
    "t2": ["lab_keep", "01-schema.sql", "57"],
    "t3": [f"{d}/{f}" for d in ("terraform-chc-secures3-aws", "terraform-chc-secures3-aws-direct-attach",
                                 "terraform-confluent-aws", "terraform-confluent-aws-nlb-ssl")
           for f in ("deploy.sh", "destroy.sh")],
    "t4": ["main.py", "40", "kms_decrypt_row", "30-rmvs.sql"],
    "t5": ["10-ch-setup.sh", "35-server-stats.sh", "90-ch-cleanup.sh"],
    "t6": ["`f`", "main"],
}
here = os.path.dirname(os.path.abspath(__file__))
overrides = {}
gpath = os.path.join(here, "grades.tsv")
if os.path.exists(gpath):
    for line in open(gpath):
        if line.strip() and not line.startswith("#"):
            t, a, r, v, *note = line.rstrip("\n").split("\t")
            overrides[(t, a, r)] = v

max_rep = int(sys.argv[sys.argv.index("--max-rep") + 1]) if "--max-rep" in sys.argv else 99
rows = []
for f in sorted(glob.glob(os.path.join(sys.argv[1], "*.jsonl"))):
    arm, tid, rep = os.path.basename(f)[:-6].split("-")
    if not 1 <= int(rep) <= max_rep:
        continue
    events = [json.loads(l) for l in open(f) if l.strip()]
    res = [e for e in events if e.get("type") == "result"]
    if not res:
        continue
    r = res[-1]
    tools = collections.Counter()
    for e in events:
        if e.get("type") == "assistant":
            for c in e["message"]["content"]:
                if c.get("type") == "tool_use":
                    tools["loom" if "loom" in c["name"] else "native"] += 1
    u = r.get("usage", {})
    answer = r.get("result") or ""
    auto = all(k in answer for k in REQUIRED[tid])
    verdict = overrides.get((tid, arm, rep), "ok" if auto else "miss")
    rows.append(dict(arm=arm, task=tid, rep=rep, cost=r.get("total_cost_usd") or 0, turns=r.get("num_turns") or 0,
                     sec=(r.get("duration_ms") or 0) / 1000,
                     input=u.get("input_tokens", 0) + u.get("cache_read_input_tokens", 0) + u.get("cache_creation_input_tokens", 0),
                     native=tools["native"], loom=tools["loom"], verdict=verdict, answer=answer))

print("| arm | runs | correct | mean cost (USD) | mean turns | mean seconds | mean input tokens | native tool calls | Loom tool calls |")
print("|---|---|---|---|---|---|---|---|---|")
for arm in ("base", "loom", "loomblk"):
    a = [r for r in rows if r["arm"] == arm]
    if not a:
        continue
    m = lambda k: statistics.mean(r[k] for r in a)
    print(f"| {arm} | {len(a)} | {sum(r['verdict'] == 'ok' for r in a)} | {m('cost'):.4f} | {m('turns'):.1f} | {m('sec'):.1f} "
          f"| {m('input'):,.0f} | {sum(r['native'] for r in a)} | {sum(r['loom'] for r in a)} |")
print()
print("| task | arm | rep | verdict | cost | turns | s | native | Loom |")
print("|---|---|---|---|---|---|---|---|---|")
for r in sorted(rows, key=lambda r: (r["task"], r["arm"], r["rep"])):
    print(f"| {r['task']} | {r['arm']} | {r['rep']} | {r['verdict']} | {r['cost']:.4f} | {r['turns']} | {r['sec']:.1f} | {r['native']} | {r['loom']} |")
if "--answers" in sys.argv:
    for r in sorted(rows, key=lambda r: (r["task"], r["arm"], r["rep"])):
        print(f"\n### {r['task']} {r['arm']} {r['rep']} ({r['verdict']})\n\n{r['answer']}")
