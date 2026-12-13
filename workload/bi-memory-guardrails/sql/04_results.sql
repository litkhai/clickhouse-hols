-- workload/bi-memory-guardrails — results per phase and actor from query_log (log_comment = 'bimem:<phase>:<actor>').
-- 241 = MEMORY_LIMIT_EXCEEDED (server total or per query), 202 = TOO_MANY_SIMULTANEOUS_QUERIES.
SELECT
    splitByChar(':', log_comment)[2] AS phase,
    splitByChar(':', log_comment)[3] AS actor,
    countIf(type = 'QueryFinish') AS ok,
    countIf(type != 'QueryFinish' AND exception_code = 241) AS mem_errors,
    countIf(exception_code = 241 AND exception LIKE '%(total) memory limit exceeded%') AS mem_server_total,
    countIf(exception_code = 241 AND exception LIKE '%User memory limit%') AS mem_user_cap,
    countIf(exception_code = 241 AND exception NOT LIKE '%(total)%' AND exception NOT LIKE '%User memory limit%') AS mem_query_cap,
    countIf(type != 'QueryFinish' AND exception_code NOT IN (0, 241)) AS other_errors,
    round(quantileIf(0.5)(query_duration_ms, type = 'QueryFinish')) AS p50_ms,
    round(quantileIf(0.95)(query_duration_ms, type = 'QueryFinish')) AS p95_ms,
    formatReadableSize(maxIf(memory_usage, type = 'QueryFinish')) AS max_query_mem,
    groupUniqArrayIf(exception_code, exception_code != 0) AS codes
FROM system.query_log
WHERE log_comment LIKE 'bimem:%' AND type IN ('QueryFinish', 'ExceptionWhileProcessing', 'ExceptionBeforeStart')
  AND event_date >= today() - 1
GROUP BY phase, actor
ORDER BY min(event_time), actor;
