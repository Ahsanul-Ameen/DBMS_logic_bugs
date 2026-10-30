#!/bin/bash
# Bug replay: runs one oracle against an old DuckDB release and reports when it first finds the expected bug.
#
#   ./replay.sh --version 1.5.5.0 --oracle WINDOW_EQUIV --label v155_WINDOW_EQUIV [--match "PARTITION BY a, a"]
#   ./replay.sh all        the whole replay matrix of the report, 4 runs at a time, then results/replay_linux.md
#
# --version  a release of org.duckdb:duckdb_jdbc on Maven Central (1.1.3, 1.2.0, 1.5.5.0, ...); the jar is
#            downloaded to $ENGINES/jdbc/replay/ on first use
# --match    text that the finding's category must contain to count as "this bug"
# --seeds    random seeds to try, e.g. "1 2 3" (time to detection is reported per seed)
# --seconds  time limit per seed (default 30)
# --control  run the same queries without comparing results
# Output: $RUNS/replay_<label>_seed<n>.{txt,findings.log,stats.txt}
. "$(dirname "$0")/env.sh"

if [ "$1" = all ]; then
  ME="$SCRIPTS/replay.sh"
  {
    for V in 1.1.3:v113 1.2.0:v120; do
      for O in WINDOW_EQUIV WINDOW_SELFJOIN; do echo "--version ${V%%:*} --oracle $O --label ${V##*:}_$O"; done
    done
    for O in WINDOW_FOLD WINDOW_EQUIV WINDOW_PEER WINDOW_FENCE WINDOW_SELFJOIN; do echo "--version 1.5.5.0 --oracle $O --label v155_$O"; done
    for O in NOREC QUERY_PARTITIONING WHERE; do echo "--version 1.5.5.0 --oracle $O --label v155_baseline_$O --seeds 1,2"; done
    for O in EQUIV FENCE; do echo "--version 1.5.5.0 --oracle WINDOW_$O --label v155_control_$O --seeds 1,2 --control"; done
  } | xargs -P 4 -L 1 "$ME"
  "$SCRIPTS/sync_results.sh" > /dev/null
  python3 "$PROJ/aggregate.py" replay_linux
  exit 0
fi

VERSION=""; ORACLE=""; LABEL=""; MATCH=""; SEEDS="1 2 3"; SECS=30; CONTROL=0
while [ $# -gt 0 ]; do
  case "$1" in
    --version) VERSION="$2"; shift 2 ;;  --oracle) ORACLE="$2"; shift 2 ;;
    --label) LABEL="$2"; shift 2 ;;      --match) MATCH="$2"; shift 2 ;;
    --seeds) SEEDS="${2//,/ }"; shift 2 ;; --seconds) SECS="$2"; shift 2 ;;
    --control) CONTROL=1; shift ;;
    *) echo "unknown argument $1" >&2; exit 2 ;;
  esac
done
mkdir -p "$ENGINES/jdbc/replay"
DRIVER="$ENGINES/jdbc/replay/duckdb_jdbc-$VERSION.jar"
[ -f "$DRIVER" ] || curl -sSLf -o "$DRIVER" "https://repo1.maven.org/maven2/org/duckdb/duckdb_jdbc/$VERSION/duckdb_jdbc-$VERSION.jar" ||
  { rm -f "$DRIVER"; echo "no driver for DuckDB $VERSION" >&2; exit 1; }

for SEED in $SEEDS; do
  NAME="replay_${LABEL}_seed$SEED"
  ARGS=(--dbms duckdb --oracle "$ORACLE" --label "$NAME" --seconds "$SECS" --queries 60 --seed "$SEED" --driver "$DRIVER" --quiet)
  case "$ORACLE" in WINDOW_*) ;; *) ARGS+=(--stop) ;; esac
  [ "$CONTROL" = 1 ] && ARGS+=(--control)
  "$SCRIPTS/run.sh" "${ARGS[@]}"
  LOG="$RUNS/$NAME.findings.log"; TXT="$RUNS/$NAME.txt"
  COMPARED="$(grep -E '\| compared$' "$TXT" | awk '{print $1}' | head -1)"
  COUNT=0; FIRST=""
  if [ -f "$LOG" ]; then
    COUNT="$(grep '^==== ' "$LOG" | grep -c -F -- "$MATCH")"
    FIRST="$(grep '^==== ' "$LOG" | grep -F -- "$MATCH" | head -1 | sed -E 's/.*\| \+([0-9]+)s$/\1/')"
  fi
  if [ "$COUNT" -gt 0 ]; then R="DETECTED, first after $FIRST s ($COUNT findings logged, ${COMPARED:-0} comparisons)"
  else R="not detected (${COMPARED:-0} comparisons; $(grep '^exit code' "$TXT"))"; fi
  printf '%-34s DuckDB %-8s seed %s: %s\n' "$LABEL" "$VERSION" "$SEED" "$R"
done
