#!/usr/bin/env bash
# workload/bi-memory-guardrails — write config/users.xml for a phase. The server reloads users.d on its own (a few seconds).
#   A   defaults for everyone (Cloud-like: spill at half the memory, join_algorithm direct,parallel_hash,hash)
#   B1  per-actor guardrails: BI and pipeline get per-query and per-user memory caps, early spill, grace_hash JOIN
#   B2  B1 + the BI user runs in workload bi_wl (max_concurrent_queries 4): extra BI queries wait instead of starting
#   C   defaults again (phase C changes the data model, not the settings)
# Writes in place (cat >) so the single-file bind mount into the container keeps the same inode.
set -euo pipefail
PHASE=$1
F=$(cd "$(dirname "$0")/.." && pwd)/config/users.xml
GiB=1073741824

BI="<profile>default</profile>"; PIPE="<profile>default</profile>"
case $PHASE in
  A|C) ;;
  B1|B2)
    BI="<profile>default</profile>
            <max_memory_usage>$((2 * GiB))</max_memory_usage>
            <max_memory_usage_for_user>$((5 * GiB))</max_memory_usage_for_user>
            <max_bytes_before_external_group_by>$((GiB / 2))</max_bytes_before_external_group_by>
            <max_bytes_before_external_sort>$((GiB / 2))</max_bytes_before_external_sort>
            <join_algorithm>grace_hash</join_algorithm>
            <max_bytes_in_join>$((GiB / 2))</max_bytes_in_join>"
    PIPE="<profile>default</profile>
            <max_memory_usage>4000000000</max_memory_usage>
            <max_bytes_before_external_group_by>$((GiB))</max_bytes_before_external_group_by>
            <max_bytes_before_external_sort>$((GiB))</max_bytes_before_external_sort>
            <join_algorithm>grace_hash</join_algorithm>
            <max_bytes_in_join>$((GiB))</max_bytes_in_join>"
    [ "$PHASE" = B2 ] && BI="$BI
            <workload>bi_wl</workload>"
    ;;
  *) echo "unknown phase $PHASE" >&2; exit 1 ;;
esac
# The pipeline in phase A keeps a 4 GB per-query cap, as a refreshable MV often sets in its own SETTINGS.
[ "$PHASE" = A ] || [ "$PHASE" = C ] && PIPE="<profile>default</profile>
            <max_memory_usage>4000000000</max_memory_usage>"

cat > "$F" <<XML
<!-- Phase $PHASE — written by bin/set_phase.sh. -->
<clickhouse>
    <profiles>
        <default>
            <max_threads>3</max_threads>
            <max_bytes_before_external_group_by>6442450944</max_bytes_before_external_group_by>
            <max_bytes_before_external_sort>6442450944</max_bytes_before_external_sort>
            <join_algorithm>direct,parallel_hash,hash</join_algorithm>
            <log_queries>1</log_queries>
        </default>
        <bi>$BI</bi>
        <pipeline>$PIPE</pipeline>
        <ingest><profile>default</profile></ingest>
    </profiles>
    <users>
        <default>
            <password></password>
            <networks><ip>::/0</ip></networks>
            <profile>default</profile>
            <quota>default</quota>
            <access_management>1</access_management>
        </default>
        <bi_user><password></password><networks><ip>::/0</ip></networks><profile>bi</profile><quota>default</quota></bi_user>
        <pipeline_user><password></password><networks><ip>::/0</ip></networks><profile>pipeline</profile><quota>default</quota></pipeline_user>
        <ingest_user><password></password><networks><ip>::/0</ip></networks><profile>ingest</profile><quota>default</quota></ingest_user>
    </users>
    <quotas><default/></quotas>
</clickhouse>
XML
echo "users.xml set for phase $PHASE"
