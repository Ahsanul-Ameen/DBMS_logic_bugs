#!/bin/bash
# Copies the counters, findings and logs of the runs into runs24/ and runs/ beside this script, and rebuilds
# the tables in results/. The campaign scheduler calls it every 30 minutes and when it ends.
#
#   ./sync_results.sh
. "$(dirname "$0")/env.sh"

# read-only diagnostics of the account (runs24/diag.txt); every command may fail without stopping the sync
my_threads() { { timeout 5 ps -u "$USER" -L --no-headers | wc -l; } 2>/dev/null || true; }
diagnostics() {
  local t="timeout 5" slice="/sys/fs/cgroup/user.slice/user-$(id -u).slice" f
  echo "== date";   date 2>&1 || true
  echo "== host";   hostname 2>&1 || true
  echo "== uptime"; $t uptime 2>&1 || true
  echo "== who";    $t who 2>&1 || true
  echo "== my threads (ps -u \$USER -L --no-headers | wc -l)"
  my_threads
  echo "== my processes"
  { $t ps -u "$USER" --no-headers | wc -l; } 2>&1 || true
  echo "== the 8 processes with the most threads (threads, pid, elapsed seconds, command)"
  { $t ps -u "$USER" -o nlwp=,pid=,etimes=,args= --sort=-nlwp | head -8 | cut -c1-180; } 2>&1 || true
  echo "== threads by command name (threads, processes, command)"
  { $t ps -u "$USER" -o nlwp=,comm= | awk '{n[$2] += $1; c[$2]++} END {for (k in n) print n[k], c[k], k}' | sort -rn | head -12; } 2>&1 || true
  echo "== ulimit -a (the limits of the scheduler, which runs this script; a new login may get others)"
  ulimit -a 2>&1 || true
  echo "== pids of my user slice ($slice)"
  for f in pids.current pids.max pids.peak; do echo "$f $($t cat "$slice/$f" 2>&1 || true)"; done
  echo "== loginctl list-sessions"
  $t loginctl list-sessions --no-pager 2>&1 || true
  echo "== loginctl user-status \$USER (first 40 lines)"
  { $t loginctl user-status "$USER" --no-pager | head -40 | cut -c1-180; } 2>&1 || true
  echo "== systemctl --user list-units 'ftw-*'"
  $t systemctl --user list-units 'ftw-*' --no-pager 2>&1 || true
  echo "== free -g";            $t free -g 2>&1 || true
  echo "== df -h / /var/tmp";   $t df -h / /var/tmp 2>&1 || true
  echo "== limits a new login gets: /etc/security/limits.conf and limits.d (comments left out)"
  for f in /etc/security/limits.conf /etc/security/limits.d/*; do
    echo "-- $f"; $t grep -v -E '^[[:space:]]*(#|$)' "$f" 2>&1 || true
  done
  echo "== /run/nologin and /etc/nologin (non-root logins are refused while one exists)"
  $t ls -la /run/nologin /etc/nologin 2>&1 || true
  $t cat /run/nologin /etc/nologin 2> /dev/null || true
  echo "== pseudo-terminals: in use (kernel.pty.nr) against the maximum (kernel.pty.max)"
  echo "nr $($t cat /proc/sys/kernel/pty/nr 2>&1 || true)  max $($t cat /proc/sys/kernel/pty/max 2>&1 || true)  entries in /dev/pts $({ $t ls /dev/pts | wc -l; } 2>&1 || true)"
  echo "== systemctl status sshd (first 12 lines)"
  { $t systemctl status sshd --no-pager | head -12 | cut -c1-180; } 2>&1 || true
  echo "== last -n 15"
  $t last -n 15 2>&1 || true
  echo "== systemctl is-system-running"
  $t systemctl is-system-running 2>&1 || true
  echo "== systemctl list-jobs (first 15 lines)"
  { $t systemctl list-jobs --no-pager | head -15 | cut -c1-180; } 2>&1 || true
  echo "== systemctl --failed (first 15 lines)"
  { $t systemctl --failed --no-pager | head -15 | cut -c1-180; } 2>&1 || true
  echo "== systemctl status systemd-logind (first 8 lines)"
  { $t systemctl status systemd-logind --no-pager | head -8 | cut -c1-180; } 2>&1 || true
}

mkdir -p "$PROJ/runs24" "$PROJ/runs" "$PROJ/results"
FILTER=(--max-size=20m --include='*.stats.txt' --include='*.state.csv' --include='*.findings.log' --include='*.txt'
        --include='*.failed' --include='scheduler.log' --exclude='*')
[ -d "$RUNS24" ] && [ "$RUNS24" = "$FTW/runs24" ] && rsync -a "${FILTER[@]}" "$RUNS24/" "$PROJ/runs24/"
[ -d "$RUNS" ] && rsync -a "${FILTER[@]}" "$RUNS/" "$PROJ/runs/"
{ echo "SQLite $(cat "$ENGINES/sqlite/VERSION.txt" 2>/dev/null)"
  cat "$ENGINES/pg-dev/VERSION.txt" 2>/dev/null
  sed 's/;.*//' "$ENGINES/jdbc/duckdb_jdbc-dev.VERSION.txt" 2>/dev/null
  echo "measured on $(hostname -s) ($(nproc) hardware threads, at most $MAXPROC runs at a time, nice 10)"
} > "$PROJ/runs24/ENGINES.txt"
cd "$PROJ" || exit 1
for P in $(grep -v -E '^\s*(#|$)' "$PLANS24" 2>/dev/null | awk '{print $1}' | sort -u); do
  python3 aggregate24.py "$P" > /dev/null 2>&1 || echo "aggregate24.py $P failed"
done
# diagnostics, only where the runs are on this machine
if [ -d "$RUNS24" ] && [ "$RUNS24" = "$FTW/runs24" ]; then
  ( diagnostics ) > "$PROJ/runs24/diag.txt.tmp" 2>&1 < /dev/null || true
  mv -f "$PROJ/runs24/diag.txt.tmp" "$PROJ/runs24/diag.txt" 2> /dev/null || true
  echo "$(date +%FT%T) threads $(my_threads) pids.current $(timeout 5 cat "/sys/fs/cgroup/user.slice/user-$(id -u).slice/pids.current" 2> /dev/null || true) soft-nproc $(ulimit -Su)" >> "$PROJ/runs24/diag_history.txt" 2> /dev/null || true
fi
# STOP_REQUEST beside this script, holding a time YYYYMMDDHHMM: the first sync after that time stops the
# campaign and the PostgreSQL server, once (for when no shell can be opened on the server)
REQ="$PROJ/STOP_REQUEST"
if [ -f "$REQ" ] && [ -d "$RUNS24" ] && [ "$RUNS24" = "$FTW/runs24" ]; then
  NOTBEFORE="$(tr -cd '0-9' < "$REQ" 2> /dev/null | cut -c1-12)"
  if [ "${#NOTBEFORE}" -eq 12 ] && [ "$(date +%Y%m%d%H%M)" -ge "$NOTBEFORE" ]; then
    mv -f "$REQ" "$PROJ/runs24/STOP_REQUEST.honoured" 2> /dev/null || rm -f "$REQ"
    if [ ! -f "$REQ" ]; then
      {
        echo "== stop request (not before $NOTBEFORE) honoured at $(date +%FT%T) on $(hostname -s)"
        "$SCRIPTS/campaign24.sh" stop
        "$SCRIPTS/pg.sh" stop dev
        echo "== after the stop at $(date +%FT%T): threads $(my_threads), java $(pgrep -u "$USER" -x java -c), postgres $(pgrep -u "$USER" -x postgres -c)"
      } >> "$PROJ/runs24/stop_request.log" 2>&1 < /dev/null
      ( diagnostics ) > "$PROJ/runs24/diag.txt.tmp" 2>&1 < /dev/null || true
      mv -f "$PROJ/runs24/diag.txt.tmp" "$PROJ/runs24/diag.txt" 2> /dev/null || true
    fi
  fi
fi
echo "synced $(date +%FT%T)"
