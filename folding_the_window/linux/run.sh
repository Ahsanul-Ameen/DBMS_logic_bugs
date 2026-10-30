#!/bin/bash
# Runs one SQLancer oracle; output in <out-dir>/<label>.txt, findings in <label>.findings.log, counters in
# <label>.stats.txt.
#
#   ./run.sh --dbms sqlite3  --oracle WINDOW_FOLD --checks 3000 --seed 2026 --queries 60 --label gate_sqlite
#   ./run.sh --dbms postgres --oracle WINDOW_FOLD --checks 3000 --seed 2026 --queries 60 --label gate_postgres
#   ./run.sh --dbms sqlite3  --oracle WINDOW_FOLD --checks 3000 --break R1 --label R1_off      (rule validation)
#   ./run.sh --dbms duckdb   --oracle WINDOW_FENCE --seconds 3600 --seed 1 --label x           (time-boxed)
#
# --checks N     stop after this many completed comparisons (0 = no limit, stop on --seconds)
# --seconds S    time limit (default 600)
# --queries N    comparisons attempted per generated database before a new database is generated (default 100)
# --seed N       random seed
# --break R1,R2  soundness rules to switch off (rule validation only)
# --stop         stop at the first mismatch, the SQLancer default behaviour (otherwise mismatches are logged)
# --control      run the same queries without comparing results (generator-only baseline)
# --side S       Q | QPRIME | NONE: run only one side of every comparison (coverage measurement)
# --dev          use the latest build in $SQLANCER/target instead of the frozen copy in $DIST
# --driver JAR   a JDBC driver jar that replaces the default one (another engine release, e.g. for bug replay)
# --bundled      use the driver that SQLancer bundles (a released engine) instead of the development build
# --sqlite-lib D folder with a self-built libsqlitejdbc.so (default: $ENGINES/sqlite; coverage: $ENGINES/sqlite-cov)
# --port N       PostgreSQL port (default: $PGPORT_DEV, the development server started by pg.sh)
# --db-prefix P  database name prefix (two runs on the same PostgreSQL server need different ones)
# --work-dir D   working directory of the run (default: $FTW/work/<label>); SQLancer writes databases/ and
#                logs/ there, so runs that are active at the same time need different ones
# --out-dir D    where the three output files go (default: $RUNS)
# --jvm "…"      extra JVM arguments;  --extra "…"  extra SQLancer arguments after the oracle
# --env K=V      environment variable for the JVM (repeatable), e.g. GCOV_PREFIX
# --quiet        do not print the tail of the output
#
# Default engines: the development builds (engines/); PostgreSQL on port $PGPORT_DEV with user postgres,
# password $PGPASSWORD (default "postgres") and an empty database "test" (./pg.sh start dev).

. "$(dirname "$0")/env.sh"
# one block, so that editing this file does not affect runs in progress
{
DBMS=""; ORACLE=""; LABEL=""; CHECKS=0; SECONDS_LIMIT=600; QUERIES=100; SEED=-1; BREAK=""; DRIVER=""
DBPREFIX=""; SQLITELIB=""; SIDE=""; WORKDIR=""; OUTDIR=""; QUIET=0; JVMARGS=""; EXTRA=""; STOP=0; CONTROL=0
DEV=0; BUNDLED=0; PORT="$PGPORT_DEV"; ENVS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --dbms) DBMS="$2"; shift 2 ;;           --oracle) ORACLE="$2"; shift 2 ;;
    --label) LABEL="$2"; shift 2 ;;         --checks) CHECKS="$2"; shift 2 ;;
    --seconds) SECONDS_LIMIT="$2"; shift 2 ;; --queries) QUERIES="$2"; shift 2 ;;
    --seed) SEED="$2"; shift 2 ;;           --break) BREAK="$2"; shift 2 ;;
    --driver) DRIVER="$2"; shift 2 ;;       --db-prefix) DBPREFIX="$2"; shift 2 ;;
    --sqlite-lib) SQLITELIB="$2"; shift 2 ;; --side) SIDE="$2"; shift 2 ;;
    --work-dir) WORKDIR="$2"; shift 2 ;;    --out-dir) OUTDIR="$2"; shift 2 ;;
    --jvm) JVMARGS="$2"; shift 2 ;;         --extra) EXTRA="$2"; shift 2 ;;
    --port) PORT="$2"; shift 2 ;;           --env) ENVS+=("$2"); shift 2 ;;
    --quiet) QUIET=1; shift ;;              --stop) STOP=1; shift ;;
    --control) CONTROL=1; shift ;;          --dev) DEV=1; shift ;;
    --bundled) BUNDLED=1; shift ;;
    *) echo "unknown argument $1" >&2; exit 2 ;;
  esac
done
case "$DBMS" in sqlite3|postgres|duckdb) ;; *) echo "--dbms sqlite3|postgres|duckdb" >&2; exit 2 ;; esac
[ -n "$ORACLE" ] && [ -n "$LABEL" ] || { echo "--oracle and --label are required" >&2; exit 2; }

# the frozen build in $DIST (build.sh --freeze), so that a rebuild does not affect long runs
if [ "$DEV" = 0 ] && [ -f "$DIST/sqlancer-2.0.0.jar" ]; then TARGET="$DIST"; else TARGET="$SQLANCER/target"; fi
[ -n "$OUTDIR" ] || OUTDIR="$RUNS"
[ -n "$WORKDIR" ] || WORKDIR="$FTW/work/$LABEL"
mkdir -p "$OUTDIR" "$WORKDIR"
OUT="$OUTDIR/$LABEL.txt"; FINDINGS="$OUTDIR/$LABEL.findings.log"; STATS="$OUTDIR/$LABEL.stats.txt"
rm -f "$OUT" "$FINDINGS" "$STATS"

# ActiveProcessorCount=2 caps the JVM's own helper threads (not DuckDB's thread pool)
JVM=(-Xmx1g -XX:ActiveProcessorCount=2 "-Dwindow.log=$FINDINGS" "-Dwindow.stats=$STATS" -Dwindow.logLimit=50)
[ -n "$JVMARGS" ] && JVM+=($JVMARGS)
if [ "$BUNDLED" = 0 ] && [ -z "$DRIVER" ]; then
  case "$DBMS" in
    sqlite3) DRIVER="$(ls "$ENGINES"/jdbc/sqlite-jdbc-*.jar | tail -1)"; [ -n "$SQLITELIB" ] || SQLITELIB="$ENGINES/sqlite" ;;
    duckdb)  DRIVER="$ENGINES/jdbc/duckdb_jdbc-dev.jar" ;;
  esac
fi
if [ -n "$SQLITELIB" ]; then
  # a self-built SQLite instead of the one in the driver
  JVM+=("-Dorg.sqlite.lib.path=$(readlink -f "$SQLITELIB")" -Dorg.sqlite.lib.name=libsqlitejdbc.so)
fi
[ -n "$SIDE" ] && JVM+=("-Dwindow.side=$SIDE")
[ "$STOP" = 0 ] && JVM+=(-Dwindow.onMismatch=log)
[ "$CHECKS" -gt 0 ] && JVM+=("-Dwindow.maxChecks=$CHECKS")
[ -n "$BREAK" ] && JVM+=("-Dwindow.break=$BREAK")
[ "$CONTROL" = 1 ] && JVM+=(-Dwindow.control=true)

MAIN=(--num-threads 1 --timeout-seconds "$SECONDS_LIMIT" --num-queries "$QUERIES" --print-progress-information false)
[ "$SEED" -ge 0 ] && MAIN+=(--random-seed "$SEED")
[ -n "$DBPREFIX" ] && MAIN+=(--database-prefix "$DBPREFIX")
TAIL=()
if [ "$DBMS" = postgres ]; then
  MAIN+=(--username postgres --password "${PGPASSWORD:-postgres}")
  TAIL+=(--connection-url "postgresql://localhost:$PORT/test")
fi
if [ -n "$DRIVER" ]; then
  [ -f "$DRIVER" ] || { echo "no driver $DRIVER" >&2; exit 2; }
  # the chosen driver first on the class path, so it wins over the bundled one
  CP=(-cp "$(readlink -f "$DRIVER"):$TARGET/sqlancer-2.0.0.jar" sqlancer.Main)
else
  CP=(-jar "$TARGET/sqlancer-2.0.0.jar")
fi

cd "$WORKDIR" || exit 1
START=$(date +%s)
env "${ENVS[@]}" $NICE java "${JVM[@]}" "${CP[@]}" "${MAIN[@]}" "$DBMS" --oracle "$ORACLE" "${TAIL[@]}" $EXTRA 2>&1 |
  grep -v -E '^WARNING: |^SLF4J|RemoteException|^\[INFO\]' > "$OUT"
CODE=${PIPESTATUS[0]}
echo "exit code $CODE, $(( $(date +%s) - START )) s" >> "$OUT"
[ "$QUIET" = 1 ] || tail -45 "$OUT"
exit 0
}
