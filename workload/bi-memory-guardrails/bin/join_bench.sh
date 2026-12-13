#!/usr/bin/env bash
# workload/bi-memory-guardrails — one BI tile on the FINAL + JOIN view, alone on the server, under each JOIN algorithm
# and with GROUP BY / sort spill thresholds lowered. Prints duration, peak memory and bytes spilled to disk per variant.
set -uo pipefail
PORT=${CH_PORT:-19000}
Q="SELECT brand, sum(gmv) AS g, sum(buyers) FROM mart.dm_master_stock_gmv WHERE category = 'cat_3' AND d >= today() - 7 GROUP BY brand ORDER BY g DESC LIMIT 50 FORMAT Null"
MiB=1048576
run() {  # name, settings...
  local name=$1; shift
  clickhouse client --port "$PORT" --log_comment "bimem:J:$name" "$@" -q "$Q" 2>&1 | grep -o "Code: [0-9]*" | head -1
}
run default
run hash --join_algorithm=hash
run parallel_hash --join_algorithm=parallel_hash
run grace_hash_256M --join_algorithm=grace_hash --max_bytes_in_join=$((256 * MiB))
run partial_merge --join_algorithm=partial_merge
run full_sorting_merge --join_algorithm=full_sorting_merge
run spill_gb_256M --max_bytes_before_external_group_by=$((256 * MiB)) --max_bytes_before_external_sort=$((256 * MiB))
run grace_256M_spill_256M --join_algorithm=grace_hash --max_bytes_in_join=$((256 * MiB)) \
    --max_bytes_before_external_group_by=$((256 * MiB)) --max_bytes_before_external_sort=$((256 * MiB))
run cap_1G_default --max_memory_usage=$((1024 * MiB))
run cap_1G_grace_spill --max_memory_usage=$((1024 * MiB)) --join_algorithm=grace_hash --max_bytes_in_join=$((256 * MiB)) \
    --max_bytes_before_external_group_by=$((256 * MiB)) --max_bytes_before_external_sort=$((256 * MiB))
clickhouse client --port "$PORT" -q "SYSTEM FLUSH LOGS"
clickhouse client --port "$PORT" --format PrettyCompactMonoBlock -q "
SELECT splitByChar(':', log_comment)[3] AS variant, type = 'QueryFinish' AS ok, exception_code AS code,
       query_duration_ms AS ms, formatReadableSize(memory_usage) AS peak_memory,
       formatReadableSize(ProfileEvents['ExternalProcessingCompressedBytesTotal']) AS spilled,
       formatReadableSize(ProfileEvents['ExternalJoinCompressedBytes']) AS join_spilled
FROM system.query_log WHERE log_comment LIKE 'bimem:J:%' AND type != 'QueryStart' AND event_time > now() - 1800
ORDER BY event_time"
