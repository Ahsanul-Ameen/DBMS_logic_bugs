#!/bin/bash
# The PostgreSQL development servers of the evaluation (built by engines/build_postgres_dev.sh).
#
#   ./pg.sh start dev          create the cluster if it does not exist, start it, create the database "test"
#   ./pg.sh stop dev           fast shutdown
#   ./pg.sh status dev
#   ./pg.sh ensure dev         start it if it is not accepting connections (the campaign scheduler calls this)
#   ./pg.sh sql dev "SELECT version()"
#   ./pg.sh dropdbs dev PREFIX drop the databases whose name starts with PREFIX (what a SQLancer run leaves behind)
#   ./pg.sh destroy dev        stop and delete the cluster
#
# Names: dev = optimized build on port $PGPORT_DEV, cov = coverage build on port $PGPORT_COV; any other name N
# (./pg.sh start N PORT [dev|cov]) makes a further cluster in $FTW/pgdata-N.
# Cluster: superuser postgres / password postgres, localhost only; fsync off and little logging (a test
# server); planner and executor settings are the defaults.

. "$(dirname "$0")/env.sh"
export LD_LIBRARY_PATH="$ENGINES/icu/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
CMD="$1"; NAME="${2:-dev}"
case "$NAME" in
  dev) PORT=$PGPORT_DEV; BUILD=dev ;;
  cov) PORT=$PGPORT_COV; BUILD=cov ;;
  *)   if [ "$CMD" = start ] || [ "$CMD" = ensure ]; then PORT="$3"; BUILD="$4"; fi ;;
esac
DATA="$FTW/pgdata-$NAME"
[ -n "$PORT" ] || PORT="$(cat "$DATA/PORT" 2>/dev/null)"
[ -n "$BUILD" ] || BUILD="$(cat "$DATA/BUILD" 2>/dev/null)"
[ -n "$BUILD" ] || BUILD=dev
BIN="$ENGINES/pg-$BUILD/bin"
SOCK="$FTW/pgsock"
export PGPASSWORD=postgres
psql_() { "$BIN/psql" -X -q -h localhost -p "$PORT" -U postgres "$@"; }
ready() { "$BIN/pg_isready" -q -h localhost -p "$PORT"; }

start() {
  mkdir -p "$SOCK"
  if [ ! -f "$DATA/PG_VERSION" ]; then
    [ -n "$PORT" ] || { echo "no port for cluster $NAME" >&2; exit 2; }
    PW="$(mktemp)"; echo postgres > "$PW"
    "$BIN/initdb" -D "$DATA" -U postgres --pwfile="$PW" --auth-local=trust --auth-host=scram-sha-256 \
      --encoding=UTF8 --locale=C.UTF-8 > "$DATA.initdb.log" 2>&1 || { cat "$DATA.initdb.log"; rm -f "$PW"; exit 1; }
    rm -f "$PW"
    echo "$PORT" > "$DATA/PORT"; echo "$BUILD" > "$DATA/BUILD"
    cat >> "$DATA/postgresql.conf" <<EOF

# ---- folding_the_window (pg.sh)
port = $PORT
listen_addresses = 'localhost'
unix_socket_directories = '$SOCK'
max_connections = 100
fsync = off
synchronous_commit = off
full_page_writes = off
logging_collector = on
log_directory = 'log'
log_filename = 'postgresql-%Y-%m-%d.log'
log_rotation_size = 0
log_min_messages = log
log_min_error_statement = panic
log_checkpoints = off
log_line_prefix = '%m [%p] '
EOF
  fi
  ready && { echo "$NAME: already running on port $PORT"; return 0; }
  # outside the login session's control group (see detach in env.sh)
  SCOPE=""
  user_manager && SCOPE="systemd-run --user --scope --quiet --collect --unit ftw-pg-$NAME-$(date +%s)"
  $NICE $SCOPE "$BIN/pg_ctl" -D "$DATA" -w -t 120 -l "$DATA/startup.log" start > /dev/null 2>&1 < /dev/null || { tail -20 "$DATA/startup.log"; exit 1; }
  psql_ -d postgres -Atc "SELECT 1 FROM pg_database WHERE datname = 'test'" | grep -q 1 || psql_ -d postgres -c "CREATE DATABASE test"
  echo "$NAME: started on port $PORT ($(cat "$ENGINES/pg-$BUILD/VERSION.txt"))"
}

case "$CMD" in
  start)   start ;;
  ensure)  ready || start ;;
  stop)    PM="$(head -1 "$DATA/postmaster.pid" 2>/dev/null)"
           [ -n "$PM" ] && "$BIN/pg_ctl" -D "$DATA" -m fast -w -t 300 stop > /dev/null
           # wait for the postmaster to exit: the coverage build writes its counters then
           while [ -n "$PM" ] && kill -0 "$PM" 2>/dev/null; do sleep 0.2; done
           echo "$NAME: stopped" ;;
  status)  if ready; then echo "$NAME: running on port $PORT, $(psql_ -d postgres -Atc "SELECT count(*) FROM pg_database") databases, $(psql_ -d postgres -Atc "SELECT count(*) FROM pg_stat_activity WHERE backend_type = 'client backend'") client backends"; else echo "$NAME: not running"; fi ;;
  sql)     psql_ -d "${4:-test}" -Atc "$3" ;;
  dropdbs) [ -n "$3" ] || { echo "prefix needed" >&2; exit 2; }
           for d in $(psql_ -d postgres -Atc "SELECT datname FROM pg_database WHERE datname LIKE '$3%' AND datname <> 'test' AND NOT datistemplate"); do
             psql_ -d postgres -c "DROP DATABASE IF EXISTS \"$d\" WITH (FORCE)" > /dev/null 2>&1
           done ;;
  destroy) [ -f "$DATA/postmaster.pid" ] && "$BIN/pg_ctl" -D "$DATA" -m immediate -w stop > /dev/null 2>&1
           case "$DATA" in "$FTW"/pgdata-*) rm -rf "$DATA" "$DATA.initdb.log" ;; esac ;;
  *) sed -n '2,10p' "$0"; exit 2 ;;
esac
