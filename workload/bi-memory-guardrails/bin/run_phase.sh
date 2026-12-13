#!/usr/bin/env bash
# workload/bi-memory-guardrails — one phase: BI dashboard load + a once-a-minute pipeline + CDC inserts, all at once.
# Usage: bin/run_phase.sh <phase-name> <bi-workers> [seconds]
#   Settings per actor come from the user profiles in config/users.xml (bin/set_phase.sh switches them).
#   BI_SOURCE=table points the dashboard at mart.dm_master_stock_gmv_t (phase C) instead of the view.
# Every query is tagged log_comment = 'bimem:<phase>:<actor>'; sql/04_results.sql reads query_log.
set -uo pipefail
PHASE=$1; WORKERS=$2; SECS=${3:-180}
PORT=${CH_PORT:-19000}
cli() { clickhouse client --port "$PORT" "$@"; }
END=$((SECONDS + SECS))

SRC=mart.dm_master_stock_gmv
[ "${BI_SOURCE:-view}" = table ] && SRC=mart.dm_master_stock_gmv_t

# BI: each worker plays dashboard tiles back to back (a category filter on the mart), like a BI tool on refresh.
bi_worker() {
  local w=$1 k=0 cat q
  while [ $SECONDS -lt $END ]; do
    cat=$(( (w * 7 + k) % 40 ))
    case $((k % 3)) in
      0) q="SELECT d, sum(gmv), sum(orders), sum(stock_qty) FROM $SRC WHERE category = 'cat_$cat' GROUP BY d ORDER BY d" ;;
      1) q="SELECT brand, sum(gmv) AS g, sum(buyers) FROM $SRC WHERE category = 'cat_$cat' AND d >= today() - 7 GROUP BY brand ORDER BY g DESC LIMIT 50" ;;
      2) q="SELECT product_id, sum(gmv) AS g, avg(stock_qty) FROM $SRC WHERE d >= today() - 14 AND category = 'cat_$cat' GROUP BY product_id ORDER BY g DESC LIMIT 100" ;;
    esac
    cli --user bi_user --log_comment "bimem:$PHASE:bi" -q "$q FORMAT Null" >/dev/null 2>&1
    k=$((k + 1))
  done
}

# Pipeline: every 60 s rebuild seven days of KPI rows from the CDC tables (FINAL + JOIN + uniqExact), as the
# a typical refreshable KPI MV does. Runs as pipeline_user so that profile's limits apply.
pipeline() {
  cli -q "CREATE TABLE IF NOT EXISTS mart.fact_kpi (d Date, product_id UInt32, gmv Decimal(38, 2), orders UInt64, buyers UInt64, refreshed_at DateTime) ENGINE = MergeTree ORDER BY (d, product_id)"
  local t0 left
  while [ $SECONDS -lt $END ]; do
    t0=$SECONDS
    cli --user pipeline_user --log_comment "bimem:$PHASE:pipeline" -q "
      INSERT INTO mart.fact_kpi
      SELECT toDate(o.order_at) AS d, i.product_id, sum(i.qty * i.price), uniqExact(o.order_id), uniqExact(o.user_id), now()
      FROM raw.order_items AS i FINAL INNER JOIN raw.orders AS o FINAL ON i.order_id = o.order_id
      WHERE o.order_at >= now() - INTERVAL 7 DAY AND o._peerdb_is_deleted = 0
      GROUP BY d, i.product_id" >/dev/null 2>&1
    left=$((60 - (SECONDS - t0))); [ $left -gt 0 ] && sleep $left
  done
}

# CDC: every 2 s, 5,000 new orders with 15,000 items, and up to 5,000 new versions of older orders.
ingest() {
  local n=0 base
  while [ $SECONDS -lt $END ]; do
    base=$((30000000 + n * 5000))
    cli --user ingest_user --log_comment "bimem:$PHASE:ingest" --multiquery -q "
      INSERT INTO raw.orders (order_id, user_id, order_at, status, total_amount, _peerdb_version)
        SELECT $base + number, number % 2000000, now(), 'paid', 100, 1 FROM numbers(5000);
      INSERT INTO raw.order_items (order_id, line_no, product_id, qty, price, _peerdb_version)
        SELECT $base + intDiv(number, 3), number % 3, sipHash64(number) % 50000, 1, 50, 1 FROM numbers(15000);
      INSERT INTO raw.orders (order_id, user_id, order_at, status, total_amount, _peerdb_version)
        SELECT order_id, user_id, order_at, 'shipped', total_amount, 3 + $n FROM raw.orders
        WHERE order_id BETWEEN 1 + $n * 5000 AND 5000 + $n * 5000;" >/dev/null 2>&1
    n=$((n + 1)); sleep 2
  done
}

pipeline &
ingest &
for w in $(seq 1 "$WORKERS"); do bi_worker "$w" & done
wait
cli -q "SYSTEM FLUSH LOGS"
echo "phase $PHASE done (bi workers=$WORKERS, ${SECS}s)"
