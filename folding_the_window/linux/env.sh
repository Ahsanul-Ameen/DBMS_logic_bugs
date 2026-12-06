# Paths and limits, sourced by every script here. Values written as ${NAME:-default} can be set in local.env
# (see local.env.example); the defaults are those of the server the campaign ran on.

SCRIPTS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"   # linux/: the scripts
PROJ="$(dirname "$SCRIPTS")"                              # folding_the_window/: shared results and data
[ -f "$SCRIPTS/local.env" ] && . "$SCRIPTS/local.env"
TOOLS="${FTW_TOOLS:-$HOME/db_research_tools}"              # JDK and Maven unpacked here (no root needed)
FTW="${FTW_ROOT:-/var/tmp/$USER/ftw}"                      # local disk
export FTW_ROOT="$FTW"                                     # for the Python scripts
# JDK and Maven from $TOOLS if they are there, otherwise from PATH
[ -x "$TOOLS/jdk-21.0.12.1+1/bin/java" ] && export JAVA_HOME="$TOOLS/jdk-21.0.12.1+1"
[ -x "$FTW/jdk/bin/java" ] && export JAVA_HOME="$FTW/jdk"
PATH="$HOME/.local/bin:$PATH"
[ -d "$TOOLS/apache-maven-3.9.9/bin" ] && PATH="$TOOLS/apache-maven-3.9.9/bin:$PATH"
[ -n "$JAVA_HOME" ] && PATH="$JAVA_HOME/bin:$PATH"
export PATH

SQLANCER="$FTW/sqlancer"                                   # upstream d8e6b158 + sqlancer_changes/
DIST="$FTW/dist"                                           # frozen copy of the build (build.sh --freeze)
ENGINES="$FTW/engines"                                     # self-built engines and downloaded drivers
RUNS="$FTW/runs"                                           # short runs (gates, replay, coverage)
RUNS24="${RUNS24:-$FTW/runs24}"                            # the 24-hour campaign (campaign24.sh)
PLANS24="${PLANS24:-$SCRIPTS/plans24.conf}"                   # what campaign24.sh runs

PGPORT_DEV="${PGPORT_DEV:-54320}"                          # PostgreSQL master, optimized build
PGPORT_COV="${PGPORT_COV:-54321}"                          # PostgreSQL master, --enable-coverage build
MAXPROC="${MAXPROC:-16}"                                   # runs at a time
NICE="nice -n 10"

# Thread budget, for servers that limit the threads per account (1,000 on the campaign's server): at most
# MAX_DUCKDB DuckDB runs, no launch above THREADS_NO_LAUNCH threads, and the newest runs are stopped above
# THREADS_CEILING. The per-run numbers were measured on a 48-thread machine.
MAX_DUCKDB="${MAX_DUCKDB:-3}"
THREADS_NO_LAUNCH="${THREADS_NO_LAUNCH:-850}"
THREADS_CEILING="${THREADS_CEILING:-900}"
threads_per_run() { case "$1" in duckdb) echo 270 ;; postgres) echo 30 ;; *) echo 27 ;; esac; }
count_threads() { ps -u "$USER" -L --no-headers 2> /dev/null | wc -l; }
# threads of a run with its JVM up (between two segments a run has none, so the measured count is too low)
jvm_threads() { case "$1" in duckdb) echo 266 ;; *) echo 24 ;; esac; }
count_threads_not_java() { ps -u "$USER" -o nlwp=,comm= 2> /dev/null | awk '$2 != "java" { n += $1 } END { print n + 0 }'; }

# detach NAME LOGFILE command...   runs a command that survives the end of the login session. setsid and
# nohup are not enough where systemd stops the session's control group, so the command goes into a scope of
# the user's systemd manager (needs lingering: loginctl enable-linger).
[ -n "$XDG_RUNTIME_DIR" ] || { [ -d "/run/user/$(id -u)" ] && export XDG_RUNTIME_DIR="/run/user/$(id -u)"; }
user_manager() { systemctl --user show-environment > /dev/null 2>&1; }
detach() {
  local name="$1" log="$2"; shift 2
  if user_manager; then
    setsid nohup systemd-run --user --scope --quiet --collect --unit "ftw-$name-$(date +%s)" "$@" >> "$log" 2>&1 < /dev/null &
  else
    echo "warning: no user systemd manager; $name stays in the control group of this login session" >&2
    setsid nohup "$@" >> "$log" 2>&1 < /dev/null &
  fi
}
