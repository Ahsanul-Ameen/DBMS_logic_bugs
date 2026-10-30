#!/bin/bash
# Coverage of the engine code that differs between Q and Q', measured with gcov (SQLite and PostgreSQL).
#
#   ./coverage.sh sqlite              all five oracles, 2,000 comparisons each -> results/coverage_sqlite_linux.md
#   ./coverage.sh postgres            the same on PostgreSQL master           -> results/coverage_postgres.md
#   ./coverage.sh postgres 4 1000     4 runs at a time (default 4), 1,000 comparisons each
#
# Every oracle runs four times with the same seed (same databases and queries) on the instrumented engine:
#   NONE    database generation and helper queries only
#   Q       plus the original query of every comparison
#   QPRIME  plus the transformed query of every comparison
#   NONE_B  NONE again: what differs from NONE is measurement noise
# Executed lines go to lines_linux/<engine>_<oracle>_<side>.txt. On PostgreSQL every run gets a server of its own.
. "$(dirname "$0")/env.sh"
HERE="$PROJ/coverage"
LINES="$HERE/lines_linux"
ORACLES="WINDOW_FOLD WINDOW_EQUIV WINDOW_PEER WINDOW_FENCE WINDOW_SELFJOIN"
SEED=42

strip_of() { echo "$1" | tr -cd / | wc -c; }       # number of directory levels of an absolute path

if [ "$1" = one ]; then   # internal: one measured run
  ENGINE="$2"; O="$3"; SIDE="$4"; CHECKS="$5"; N="$6"
  D="$FTW/cov/$ENGINE/${O}_$SIDE"; rm -rf "$D"; mkdir -p "$D" "$LINES"
  LABEL="coverage_${ENGINE}_${O}_$SIDE"
  ARGS=(--oracle "$O" --side "${SIDE%_B}" --checks "$CHECKS" --queries 100 --seed "$SEED" --label "$LABEL" --quiet)
  if [ "$ENGINE" = sqlite ]; then
    "$SCRIPTS/run.sh" --dbms sqlite3 "${ARGS[@]}" --seconds 900 --sqlite-lib "$ENGINES/sqlite-cov" \
      --env "GCOV_PREFIX=$D" --env "GCOV_PREFIX_STRIP=$(strip_of "$ENGINES/sqlite-cov")"
  else
    C="cov$N"; PORT=$((PGPORT_COV + N))
    export GCOV_PREFIX="$D" GCOV_PREFIX_STRIP="$(strip_of "$ENGINES/src/build-pg-cov")"
    "$SCRIPTS/pg.sh" destroy "$C" > /dev/null 2>&1
    "$SCRIPTS/pg.sh" start "$C" "$PORT" cov > /dev/null || { echo "$LABEL: server did not start"; exit 1; }
    "$SCRIPTS/pg.sh" sql "$C" "ALTER SYSTEM SET autovacuum = off" postgres
    "$SCRIPTS/pg.sh" stop "$C" > /dev/null
    rm -rf "$D"; mkdir -p "$D"                          # reset the counters
    "$SCRIPTS/pg.sh" start "$C" > /dev/null
    ( unset GCOV_PREFIX GCOV_PREFIX_STRIP               # the JVM is not instrumented; keep it out of this
      "$SCRIPTS/run.sh" --dbms postgres "${ARGS[@]}" --seconds 5400 --port "$PORT" --db-prefix cov )
    "$SCRIPTS/pg.sh" stop "$C" > /dev/null
    "$SCRIPTS/pg.sh" destroy "$C" > /dev/null 2>&1
  fi
  python3 "$HERE/collect_lines.py" "$ENGINE" "$D" "$LINES/${ENGINE}_${O}_$SIDE.txt"
  grep -E '\| compared$|^exit code' "$RUNS/$LABEL.txt" | tr '\n' ' '; echo
  rm -rf "$D"
  exit 0
fi

ENGINE="$1"; PAR="${2:-4}"; CHECKS="${3:-2000}"
case "$ENGINE" in sqlite|postgres) ;; *) sed -n '2,6p' "$0"; exit 2 ;; esac
N=0
for O in $ORACLES; do for SIDE in NONE Q QPRIME NONE_B; do N=$((N + 1)); echo "one $ENGINE $O $SIDE $CHECKS $N"; done; done |
  xargs -P "$PAR" -L 1 "$SCRIPTS/coverage.sh"
python3 "$HERE/coverage_diff_linux.py" "$ENGINE"
