#!/bin/bash
set -euo pipefail

# Paths can be overridden with environment variables: COV_DIR, JAR, RUN_SH, RES_DIR.

COV_DIR="${COV_DIR:-$HOME/duckdb-cov/duckdb-java/build/cov}"
JAR="${JAR:-$COV_DIR/duckdb_jdbc.jar}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RUN_SH="${RUN_SH:-$SCRIPT_DIR/../../linux/run.sh}"
RES_DIR="${RES_DIR:-$HOME/duckdb-cov/results}"
mkdir -p "$RES_DIR"

WINDOW_CHECKS="${WINDOW_CHECKS:-600}"
WINDOW_SECS="${WINDOW_SECS:-600}"
BASELINE_SECS="${BASELINE_SECS:-600}"
SEED="${SEED:-1}"

LCOV_IGN="negative,inconsistent,corrupt,mismatch,usage,unsupported,empty"
WINDOW_ORACLES=(WINDOW_FOLD WINDOW_EQUIV WINDOW_PEER WINDOW_FENCE WINDOW_SELFJOIN)
BASELINES=(QUERY_PARTITIONING NOREC)

run_one() {
  local oracle="$1" checks="$2" secs="$3"
  echo ""
  echo "============================================================"
  echo "[$(date '+%H:%M:%S')] Starting DuckDB $oracle (checks=$checks, timeout=${secs}s, seed=$SEED)"
  echo "============================================================"

  lcov --zerocounters --directory "$COV_DIR" > /dev/null

  local extra_args=(--dbms duckdb --oracle "$oracle" --driver "$JAR" --queries 100 --seed "$SEED" --seconds "$secs" --label "cov_duckdb_${oracle}")
  if [ "$checks" -gt 0 ]; then
    extra_args+=(--checks "$checks")
  fi

  bash "$RUN_SH" "${extra_args[@]}" || echo "Note: run.sh exited non-zero for $oracle (continuing to capture coverage)"

  local gcda_cnt
  gcda_cnt=$(find "$COV_DIR" -name '*.gcda' | wc -l)
  echo "[$(date '+%H:%M:%S')] $oracle finished; flushed $gcda_cnt .gcda files. Capturing lcov..."

  lcov --capture \
    --directory "$COV_DIR" \
    --output-file "$RES_DIR/full_${oracle}.info" \
    --ignore-errors "$LCOV_IGN" --quiet

  lcov --extract "$RES_DIR/full_${oracle}.info" '*/src/duckdb/*window*' \
    --output-file "$RES_DIR/window_${oracle}.info" \
    --ignore-errors "${LCOV_IGN},unused" --quiet

  lcov --list "$RES_DIR/window_${oracle}.info" --ignore-errors inconsistent,corrupt | grep -E "physical_window\.cpp|physical_streaming_window\.cpp|Total:" || true
}

for o in "${WINDOW_ORACLES[@]}"; do
  run_one "$o" "$WINDOW_CHECKS" "$WINDOW_SECS"
done
echo ""
echo "============================================================"
echo "[$(date '+%H:%M:%S')] Merging combined 5-oracle union..."
echo "============================================================"
lcov \
  -a "$RES_DIR/full_WINDOW_FOLD.info" \
  -a "$RES_DIR/full_WINDOW_EQUIV.info" \
  -a "$RES_DIR/full_WINDOW_PEER.info" \
  -a "$RES_DIR/full_WINDOW_FENCE.info" \
  -a "$RES_DIR/full_WINDOW_SELFJOIN.info" \
  -o "$RES_DIR/full_WINDOW_ALL5.info" \
  --ignore-errors "$LCOV_IGN" --quiet

lcov --extract "$RES_DIR/full_WINDOW_ALL5.info" '*/src/duckdb/*window*' \
  --output-file "$RES_DIR/window_WINDOW_ALL5.info" \
  --ignore-errors "${LCOV_IGN},unused" --quiet

genhtml "$RES_DIR/window_WINDOW_ALL5.info" \
  --output-directory "$RES_DIR/html_duckdb_window_all5" \
  --ignore-errors "$LCOV_IGN" --quiet

for b in "${BASELINES[@]}"; do
  run_one "$b" 0 "$BASELINE_SECS"
done

RESULTS_DIR="$RES_DIR" python3 "$SCRIPT_DIR/summarize_duckdb_cov.py" | tee "$RES_DIR/summary_duckdb_rq3.md"
echo ""
echo "HTML report saved to: $RES_DIR/html_duckdb_window_all5/index.html"
