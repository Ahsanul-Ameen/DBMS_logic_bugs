#!/bin/bash
# The EET baseline: EET instances against SQLite trunk and PostgreSQL master, time-boxed.
#
#   ./eet_baseline.sh run sqlite 1 3600       one instance: engine, instance number, seconds
#   ./eet_baseline.sh all [hours] [parallel]  5 instances per engine (default 1 h each, 4 at a time), then the table
#   ./eet_baseline.sh table                   results/eet_baseline.md from what has run
#
# EET takes its seed from the system, so instances are independent runs, not seeds. It stops at the first
# logic bug or unexpected error; an instance is restarted until its time is used, and every stop is counted.
# PostgreSQL instances use a server of their own (cluster "eet", port 54340). Output: $FTW/eet/<engine>_i<n>/.
. "$(dirname "$0")/env.sh"
OUT="$FTW/eet"
EET="$ENGINES/eet/eet"
PORT=54340

case "$1" in
run)
  ENGINE="$2"; I="$3"; TOTAL="$4"
  BASE="$OUT/${ENGINE}_i$I"; mkdir -p "$BASE"
  END=$(( $(date +%s) + TOTAL )); K=0
  while :; do
    LEFT=$(( END - $(date +%s) )); [ "$LEFT" -lt 30 ] && break
    K=$((K + 1)); D="$BASE/run$K"; mkdir -p "$D"; cd "$D" || exit 1
    T0=$(date +%s)
    if [ "$ENGINE" = sqlite ]; then
      timeout "$LEFT" $NICE "$EET" --sqlite="eet_i${I}_$K.db" > log 2>&1
    else
      cp "$ENGINES/src/EET/pgsqlerr.txt" .
      PGHOST=localhost PGUSER=postgres PGPASSWORD=postgres LD_LIBRARY_PATH="$ENGINES/icu/lib" \
        timeout "$LEFT" $NICE "$EET" --postgres-db="eet_i${I}" --postgres-port="$PORT" --postgres-path="$ENGINES/pg-dev" > log 2>&1
    fi
    echo "$K,$?,$(( $(date +%s) - T0 ))" >> "$BASE/state.csv"
    sleep 1
  done ;;
all)
  HOURS="${2:-1}"; PAR="${3:-4}"
  SECS="$(awk -v h="$HOURS" 'BEGIN { printf "%d", h * 3600 }')"
  "$SCRIPTS/pg.sh" start eet "$PORT" dev
  for E in postgres sqlite; do for I in 1 2 3 4 5; do echo "run $E $I $SECS"; done; done | xargs -P "$PAR" -L 1 "$SCRIPTS/eet_baseline.sh"
  "$SCRIPTS/pg.sh" stop eet
  python3 "$PROJ/eet_summary.py" ;;
table) python3 "$PROJ/eet_summary.py" ;;
*) sed -n '2,6p' "$0"; exit 2 ;;
esac
