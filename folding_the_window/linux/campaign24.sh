#!/bin/bash
# Campaign scheduler: runs the plans in plans24.conf (oracles x seeds x engines), several runs in parallel.
#
#   ./campaign24.sh start            start (or resume) the scheduler in the background
#   ./campaign24.sh status [prefix]  what is done, running and waiting
#   ./campaign24.sh stop             stop everything now (progress is kept; start resumes)
#
# plans24.conf, one plan per line:  prefix  hours  cap  mode  engines  oracles  seeds
#   prefix  label; output files are <prefix>_<engine>_<oracle>_seed<n>_seg<k>.*
#   cap     runs of this line active at once;  mode  compare | control (same queries, nothing compared)
#
# At most $MAXPROC runs and $MAX_DUCKDB DuckDB runs at once (env.sh). A run that ends early is restarted with
# seed * 1000 + segment until its hours are used; after 20 immediate failures in a row it is marked failed.
# Output goes to $RUNS24; sync_results.sh copies the counters and rebuilds the tables every 30 minutes.

. "$(dirname "$0")/env.sh"
SELF="$SCRIPTS/campaign24.sh"
PLANS="$PLANS24"
OUT="$RUNS24"
STOPFILE="$OUT/STOP"
mkdir -p "$OUT/pids" "$OUT/work"

seconds_of() { awk -v h="$1" 'BEGIN { printf "%d", h * 3600 }'; }

# seconds used so far: finished segments, plus the stats file of an unfinished one
elapsed() {
  local job="$1" done=0 known=" " seg secs f
  if [ -f "$OUT/$job.state.csv" ]; then
    while IFS=, read -r seg _ secs; do
      [ -n "$secs" ] && { done=$((done + secs)); known="$known$seg "; }
    done < "$OUT/$job.state.csv"
  fi
  for f in "$OUT/${job}"_seg*.stats.txt; do
    [ -e "$f" ] || continue
    seg="${f##*_seg}"; seg="${seg%.stats.txt}"
    case "$known" in *" $seg "*) continue ;; esac
    secs="$(head -3 "$f" | sed -n 's/.*summary (\([0-9]*\) s).*/\1/p' | head -1)"
    [ -n "$secs" ] && done=$((done + secs))
  done
  echo "$done"
}
is_running() {  # a worker of this job is alive
  local pid; pid="$(cat "$OUT/pids/$1.pid" 2>/dev/null)" || return 1
  [ -n "$pid" ] && [ -r "/proc/$pid/cmdline" ] && tr '\0' ' ' < "/proc/$pid/cmdline" | grep -q "campaign24.sh job $1 "
}
running_jobs() { local f j; for f in "$OUT"/pids/*.pid; do [ -e "$f" ] || continue; j="$(basename "$f" .pid)"; is_running "$j" && echo "$j"; done; }
scheduler_pid() {
  local pid; pid="$(cat "$OUT/scheduler.pid" 2>/dev/null)" || return 1
  [ -n "$pid" ] && [ -r "/proc/$pid/cmdline" ] && tr '\0' ' ' < "/proc/$pid/cmdline" | grep -q "campaign24.sh scheduler" && echo "$pid"
}
plan_lines() { grep -v -E '^\s*(#|$)' "$PLANS"; }
jobs_of() {  # prefix engines oracles seeds
  local s o e
  for s in ${4//,/ }; do for o in ${3//,/ }; do for e in ${2//,/ }; do echo "${1}_${e}_${o}_seed$s"; done; done; done
}

case "$1" in
# ------------------------------------------------------------------ one run (worker)
job)
  JOB="$2"; HOURS="$3"; MODE="$4"
  [[ "$JOB" =~ ^([A-Za-z0-9]+)_(sqlite3|postgres|duckdb)_([A-Za-z_]+)_seed([0-9]+)$ ]] || { echo "bad job name $JOB"; exit 2; }
  DBMS="${BASH_REMATCH[2]}"; ORACLE="${BASH_REMATCH[3]}"; SEED="${BASH_REMATCH[4]}"
  TOTAL="$(seconds_of "$HOURS")"
  echo $$ > "$OUT/pids/$JOB.pid"
  SEG="$(ls "$OUT" | grep -c -E "^${JOB}_seg[0-9]+\.txt$")"
  DBPREFIX="w$(printf '%s' "$JOB" | cksum | cut -d' ' -f1)x"
  SHORT=0
  while [ ! -f "$STOPFILE" ]; do
    USED="$(elapsed "$JOB")"
    LEFT=$((TOTAL - USED))
    [ "$LEFT" -lt 60 ] && break
    SEG=$((SEG + 1))
    ARGS=(--dbms "$DBMS" --oracle "$ORACLE" --seconds "$LEFT" --queries 100 --seed $((SEED * 1000 + SEG))
          --label "${JOB}_seg$SEG" --out-dir "$OUT" --work-dir "$OUT/work/$JOB" --quiet)
    [ "$MODE" = control ] && ARGS+=(--control)
    [ "$DBMS" = postgres ] && ARGS+=(--db-prefix "$DBPREFIX")
    # RUN_EXTRA (local.env): extra run.sh arguments, e.g. --bundled for the released engines
    [ -n "$RUN_EXTRA" ] && ARGS+=($RUN_EXTRA)
    T0=$(date +%s)
    "$SCRIPTS/run.sh" "${ARGS[@]}"
    SECS=$(( $(date +%s) - T0 ))
    echo "$SEG,$USED,$SECS" >> "$OUT/$JOB.state.csv"
    if [ "$SECS" -lt 20 ]; then   # an engine that fails at once must not spin
      SHORT=$((SHORT + 1))
      [ "$SHORT" -ge 20 ] && { echo "20 segments in a row ended within 20 s" > "$OUT/$JOB.failed"; break; }
      sleep 20
    else
      SHORT=0
    fi
  done
  [ "$DBMS" = postgres ] && [ "$PG_EXTERNAL" != 1 ] && "$SCRIPTS/pg.sh" dropdbs dev "$DBPREFIX"
  rm -f "$OUT/pids/$JOB.pid"
  exit 0 ;;

# ------------------------------------------------------------------ scheduler (detached)
scheduler)
  echo $$ > "$OUT/scheduler.pid"
  # log a kill from outside
  trap 'echo "$(date +%FT%T)  scheduler received SIGTERM, cgroup $(cut -d: -f3 /proc/$$/cgroup)" >> "$OUT/scheduler.log"; exit 143' TERM
  echo "$(date +%FT%T)  scheduler starts, pid $$, cgroup $(cut -d: -f3 /proc/$$/cgroup)" >> "$OUT/scheduler.log"
  LASTSYNC=$(date +%s)
  while [ ! -f "$STOPFILE" ]; do
    # PG_EXTERNAL=1 (local.env): PostgreSQL is installed separately; pg.sh is not used
    [ "$PG_EXTERNAL" != 1 ] && plan_lines | grep -q postgres && "$SCRIPTS/pg.sh" ensure dev > /dev/null 2>&1
    RUNNING="$(running_jobs)"
    NRUN="$(printf '%s' "$RUNNING" | grep -c .)"
    NWAIT=0
    # lower the limit at run time: echo N > $RUNS24/MAXPROC (remove the file to undo)
    LIMIT="$(cat "$OUT/MAXPROC" 2>/dev/null)"
    [[ "$LIMIT" =~ ^[0-9]+$ ]] && [ "$LIMIT" -le "$MAXPROC" ] || LIMIT="$MAXPROC"
    # thread budget (env.sh): the measured count, plus what runs launched in this pass will add
    THREADS="$(count_threads)"; HELD=0; SHED=""
    NDUCK="$(printf '%s\n' "$RUNNING" | grep -c '_duckdb_')"
    # above the ceiling: stop the newest runs (they keep their progress)
    OVER=$((THREADS - THREADS_CEILING))
    while [ "$OVER" -gt 0 ] && [ "$NRUN" -gt 0 ]; do
      J="$(for X in $RUNNING; do echo "$(stat -c %Y "$OUT/pids/$X.pid" 2> /dev/null || echo 0) $X"; done | sort -n | tail -1 | cut -d' ' -f2)"
      JPID="$(cat "$OUT/pids/$J.pid" 2> /dev/null)"
      [ -n "$J" ] && [ -n "$JPID" ] || break
      kill -TERM -- "-$JPID" 2> /dev/null         # the worker and its JVM; the JVM writes its counters on the way out
      rm -f "$OUT/pids/$J.pid"
      E="${J#*_}"; OVER=$((OVER - $(jvm_threads "${E%%_*}")))
      RUNNING="$(printf '%s\n' "$RUNNING" | grep -v -x "$J")"; NRUN=$((NRUN - 1)); SHED="$SHED $J"
    done
    NDUCK="$(printf '%s\n' "$RUNNING" | grep -c '_duckdb_')"
    # what the active runs take when all their JVMs are up, plus everything that is not a JVM
    EXPECTED="$(count_threads_not_java)"
    for J in $RUNNING; do E="${J#*_}"; EXPECTED=$((EXPECTED + $(jvm_threads "${E%%_*}"))); done
    [ "$THREADS" -gt "$EXPECTED" ] && EXPECTED="$THREADS"
    BUDGET="$EXPECTED"
    while read -r PREFIX HOURS CAP MODE ENGINES ORACLES SEEDS; do
      TOTAL="$(seconds_of "$HOURS")"
      HERE=0; WAITING=()
      for J in $(jobs_of "$PREFIX" "$ENGINES" "$ORACLES" "$SEEDS"); do
        if printf '%s\n' "$RUNNING" | grep -q -x "$J"; then HERE=$((HERE + 1)); continue; fi
        [ -f "$OUT/$J.failed" ] && continue
        [ "$(elapsed "$J")" -lt $((TOTAL - 60)) ] && WAITING+=("$J")
      done
      for J in "${WAITING[@]}"; do
        if [ "$NRUN" -ge "$LIMIT" ] || [ "$HERE" -ge "$CAP" ] || [ -f "$STOPFILE" ]; then NWAIT=$((NWAIT + 1)); continue; fi
        ENGINE="${J#*_}"; ENGINE="${ENGINE%%_*}"
        if [ "$ENGINE" = duckdb ] && [ "$NDUCK" -ge "$MAX_DUCKDB" ]; then NWAIT=$((NWAIT + 1)); continue; fi
        COST="$(threads_per_run "$ENGINE")"
        if [ -n "$SHED" ] || [ "$EXPECTED" -gt "$THREADS_NO_LAUNCH" ] || [ $((EXPECTED + COST)) -gt "$THREADS_CEILING" ]; then
          NWAIT=$((NWAIT + 1)); HELD=$((HELD + 1)); continue      # held by the thread budget
        fi
        setsid nohup "$SELF" job "$J" "$HOURS" "$MODE" >> "$OUT/work/$J.worker.log" 2>&1 < /dev/null &
        for _ in 1 2 3 4 5 6 7 8 9 10; do is_running "$J" && break; sleep 0.5; done
        RUNNING="$RUNNING"$'\n'"$J"; NRUN=$((NRUN + 1)); HERE=$((HERE + 1))
        EXPECTED=$((EXPECTED + COST)); [ "$ENGINE" = duckdb ] && NDUCK=$((NDUCK + 1))
        sleep 2
      done
    done < <(plan_lines)
    # held: runs not launched because of the thread budget; stopped: runs shed above the ceiling
    echo "$(date +%FT%T)  running $NRUN  waiting $NWAIT  limit $LIMIT  duckdb $NDUCK  threads $THREADS  budget $BUDGET  held $HELD  load $(cut -d' ' -f1-3 /proc/loadavg)$([ "$THREADS" -gt "$THREADS_CEILING" ] && echo "  OVER THE CEILING OF $THREADS_CEILING")$([ -n "$SHED" ] && echo "  stopped$SHED")" >> "$OUT/scheduler.log"
    [ "$NWAIT" -eq 0 ] && [ "$NRUN" -eq 0 ] && break
    if [ $(( $(date +%s) - LASTSYNC )) -ge 1800 ]; then
      "$SCRIPTS/sync_results.sh" > "$OUT/sync.log" 2>&1; LASTSYNC=$(date +%s)
    fi
    sleep 30
  done
  "$SCRIPTS/sync_results.sh" > "$OUT/sync.log" 2>&1
  echo "$(date +%FT%T)  scheduler ends" >> "$OUT/scheduler.log"
  rm -f "$OUT/scheduler.pid"
  exit 0 ;;

# ------------------------------------------------------------------ commands
stop)
  echo "stopped $(date +%FT%T)" > "$STOPFILE"
  P="$(scheduler_pid)" && kill "$P" 2>/dev/null
  # stop the JVMs (they write their counters); each worker records its segment and ends
  for J in $(running_jobs); do pkill -TERM -g "$(cat "$OUT/pids/$J.pid")" -x java 2>/dev/null; done
  for _ in $(seq 1 60); do [ -z "$(running_jobs)" ] && break; sleep 1; done
  for J in $(running_jobs); do kill -KILL -- "-$(cat "$OUT/pids/$J.pid")" 2>/dev/null; done
  rm -f "$OUT/scheduler.pid"
  "$SCRIPTS/sync_results.sh" > "$OUT/sync.log" 2>&1
  echo "stopped. Progress is kept; start resumes." ;;

start)
  [ -f "$PLANS" ] || { echo "no $PLANS"; exit 2; }
  if P="$(scheduler_pid)"; then echo "a scheduler is already running (process $P); use stop first to change the plan"; exit 0; fi
  rm -f "$STOPFILE"
  # detached from the login session (see detach in env.sh)
  detach scheduler "$OUT/scheduler.out" "$SELF" scheduler
  N=0; H=0
  while read -r PREFIX HOURS CAP MODE ENGINES ORACLES SEEDS; do
    K="$(jobs_of "$PREFIX" "$ENGINES" "$ORACLES" "$SEEDS" | wc -l)"
    N=$((N + K)); H="$(awk -v h="$H" -v k="$K" -v x="$HOURS" 'BEGIN { print h + k * x }')"
  done < <(plan_lines)
  awk -v n="$N" -v h="$H" -v p="$MAXPROC" -v d="$MAX_DUCKDB" -v c="$THREADS_CEILING" -v o="$OUT" 'BEGIN { printf "started: %d runs, %.0f run-hours in the plan; at most %d at a time, at most %d of them DuckDB, and fewer while the account is near %d threads. Output: %s\n", n, h, p, d, c, o }' ;;

status|"")
  RUNNING="$(running_jobs)"
  while read -r PREFIX HOURS CAP MODE ENGINES ORACLES SEEDS; do
    [ -n "$2" ] && [ "$2" != "$PREFIX" ] && continue
    TOTAL="$(seconds_of "$HOURS")"
    for J in $(jobs_of "$PREFIX" "$ENGINES" "$ORACLES" "$SEEDS"); do
      E="$(elapsed "$J")"
      if printf '%s\n' "$RUNNING" | grep -q -x "$J"; then S=running
      elif [ -f "$OUT/$J.failed" ]; then S=failed
      elif [ "$E" -ge $((TOTAL - 60)) ]; then S=done
      else S=waiting; fi
      [ "$S" = waiting ] && [ "$E" -eq 0 ] && [ -z "$2" ] && continue      # not started yet: only in the totals
      SEGS="$(ls "$OUT" | grep -c -E "^${J}_seg[0-9]+\.txt$")"
      awk -v j="$J" -v e="$E" -v t="$TOTAL" -v s="$S" -v g="$SEGS" 'BEGIN { printf "%-46s %6.1f of %4.1f h   %-8s %d segment(s)\n", j, e / 3600, t / 3600, s, g }'
    done
  done < <(plan_lines)
  echo "threads of the account: $(count_threads) (no launch above $THREADS_NO_LAUNCH, ceiling $THREADS_CEILING); DuckDB runs: $(printf '%s\n' "$RUNNING" | grep -c '_duckdb_') of at most $MAX_DUCKDB"
  echo "running now: $(printf '%s' "$RUNNING" | grep -c .) of $MAXPROC; scheduler alive: $(scheduler_pid > /dev/null && echo yes || echo no); load $(cut -d' ' -f1-3 /proc/loadavg)"
  # a process inside a session-<n>.scope dies when that login session ends
  if P="$(scheduler_pid)"; then
    CG="$(cut -d: -f3 "/proc/$P/cgroup")"
    case "$CG" in *session-*) echo "WARNING: the scheduler is in a login session's control group: $CG" ;; *) echo "scheduler control group: $CG" ;; esac
  fi
  INSESSION=0
  for PID in $(pgrep -u "$USER" -x java; pgrep -u "$USER" -x postgres; pgrep -u "$USER" -x eet); do
    grep -q 'session-' "/proc/$PID/cgroup" 2>/dev/null && INSESSION=$((INSESSION + 1))
  done
  echo "engine processes inside a login session's control group: $INSESSION (must be 0); lingering: $(loginctl show-user "$USER" -p Linger --value 2>/dev/null)"
  tail -1 "$OUT/scheduler.log" 2>/dev/null ;;

*) sed -n '2,8p' "$0"; exit 2 ;;
esac
