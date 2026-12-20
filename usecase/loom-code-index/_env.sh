# Shared settings for every step. Override any of them in the environment.
LAB=$(cd "$(dirname "$0")" && pwd)
WORK=$LAB/.work
LOOM_VERSION=${LOOM_VERSION:-1.4.2}
LOOM_URL=${LOOM_URL:-http://127.0.0.1:7777}
# The repository Loom indexes: public, so no token is stored in Loom.
TARGET_REPO=${TARGET_REPO:-litkhai/clickhouse-cloud-aws-hols}
TARGET_NS=${TARGET_NS:-code-aws-hols}
# Single-user mode (auth off on a loopback bind) acts in the self-signup org, `dev` by default.
LOOM_ORG=${LOOM_ORG:-dev}
STACK=$WORK/stack
compose() { docker compose --project-directory "$STACK" "$@"; }
api() { curl -fsS -X POST "$LOOM_URL/v1/$1" -H 'content-type: application/json' -d "$2"; }
wait_healthy() {
  i=0; until curl -fsS "$LOOM_URL/v1/health" >/dev/null 2>&1; do
    i=$((i + 1)); [ $i -lt 100 ] || { echo "Loom did not answer at $LOOM_URL" >&2; exit 1; }; sleep 3
  done
}
