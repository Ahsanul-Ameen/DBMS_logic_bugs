#!/bin/bash
# Builds the EET baseline (github.com/JZuming/EET, OSDI 2024) without Docker and without administrator
# rights: $ENGINES/eet/eet
#
#   bash build_eet.sh [jobs] [commit]     default: 1 compile job, commit d19f0ce
#
# Commit d19f0ce, not the head: the head's foreign-key patch makes EET abort within seconds on PostgreSQL.
# Instead of EET's Ubuntu container, its dependencies are built here: Boost.Regex (header-only), libpqxx 6.4.8,
# libpq from $ENGINES/pg-dev, and the sqlite3 shell from the campaign's SQLite trunk (EET calls the shell at a
# fixed path, which is replaced in a copy of sqlite.cc). MySQL, TiDB and OceanBase are left out.
set -e
. "$(dirname "$0")/../env.sh"
J="${1:-1}"; COMMIT="${2:-d19f0ce}"
E="$ENGINES/eet"; SRC="$ENGINES/src"
CXX=/usr/bin/c++; CC=/usr/bin/gcc
mkdir -p "$E" "$SRC"

cd "$SRC"
[ -d EET ] || git clone -q https://github.com/JZuming/EET.git
cd "$E"
[ -d boost-regex ] || git clone -q --depth 1 https://github.com/boostorg/regex.git boost-regex
if [ ! -f "$E/pqxx/lib/libpqxx.a" ]; then
  [ -d libpqxx-6.4.8 ] || { curl -sSLf -o libpqxx-6.4.8.tar.gz https://github.com/jtv/libpqxx/archive/refs/tags/6.4.8.tar.gz; tar -xzf libpqxx-6.4.8.tar.gz; }
  ( cd libpqxx-6.4.8
    export LD_LIBRARY_PATH="$ENGINES/pg-dev/lib:$ENGINES/icu/lib"
    CXX="$CXX" CXXFLAGS="-O2 -std=c++17" PG_CONFIG="$ENGINES/pg-dev/bin/pg_config" PYTHON=python3 \
      ./configure --prefix="$E/pqxx" --disable-shared --disable-documentation > "$E/pqxx_configure.log" 2>&1
    $NICE make -j"$J" -C include > "$E/pqxx_make.log" 2>&1
    $NICE make -j"$J" -C src >> "$E/pqxx_make.log" 2>&1
    make -C include install >> "$E/pqxx_make.log" 2>&1
    make -C src install >> "$E/pqxx_make.log" 2>&1 )
fi

# ---- SQLite trunk, plain amalgamation (the options of SQLite's own configure build)
A="$SRC/sqlite-trunk/build"
[ -f "$E/sqlite3.o" ] || $NICE $CC -O2 -DSQLITE_THREADSAFE=1 -DSQLITE_ENABLE_MATH_FUNCTIONS -DHAVE_USLEEP=1 -c -o "$E/sqlite3.o" "$A/sqlite3.c"

( cd "$SRC/sqlite-trunk/build" && $NICE make sqlite3 > "$E/sqlite_cli_make.log" 2>&1 && cp sqlite3 "$E/sqlite3" )

# ---- EET
B="$E/build"; rm -rf "$B"; mkdir -p "$B"
cd "$SRC/EET"
git checkout -q "$COMMIT"
REV="$(git describe --dirty --tags --always)"
cat > "$B/config.h" <<EOF
/* written by build_eet.sh in place of autoconf's config.h */
#define HAVE_LIBSQLITE3 1
#define PACKAGE "sqlsmith"
#define PACKAGE_NAME "SQLsmith"
#define PACKAGE_VERSION "1.2.1"
#define VERSION "1.2.1"
EOF
SOURCES="relmodel.cc schema.cc dut.cc postgres.cc yugabyte.cc cockroach.cc clickhouse.cc sqlite.cc random.cc prod.cc"
SOURCES="$SOURCES $(ls value_expr/*.cc value_expr/bool_expr/*.cc value_expr/bool_expr/bool_binop/*.cc | tr '\n' ' ')"
SOURCES="$SOURCES grammar.cc log.cc dump.cc impedance.cc dbms_info.cc general_process.cc $(ls qcn_tester/*.cc | tr '\n' ' ') qcn.cc"
# -include unistd.h: postgres.cc calls access() without including it (on Ubuntu another header brings it in)
FLAGS="-std=c++17 -O2 -g -fPIC -Dfuzz_test -DHAVE_CONFIG_H -DBOOST_REGEX_STANDALONE -Wno-sign-compare -include unistd.h"
FLAGS="$FLAGS -I$B -I. -I$E/boost-regex/include -I$E/pqxx/include -I$ENGINES/pg-dev/include -I$A"
: > "$E/eet_build.log"
printf '%s\n' $SOURCES | xargs -P "$J" -I{} sh -c \
  "mkdir -p '$B'/\$(dirname {}) && $NICE $CXX $FLAGS -c -o '$B'/{}.o {} >> '$E/eet_build.log' 2>&1 || echo 'FAILED {}'"
grep -q '/root/sqlite_source/build/sqlite3' sqlite.cc || { echo "sqlite.cc no longer has the shell path"; exit 1; }
sed "s|/root/sqlite_source/build/sqlite3|$E/sqlite3|" sqlite.cc > "$B/sqlite_local_shell.cc"
$NICE $CXX $FLAGS -c -o "$B/sqlite.cc.o" "$B/sqlite_local_shell.cc" >> "$E/eet_build.log" 2>&1
$CXX -o "$E/eet" $(printf "$B/%s.o " $SOURCES) "$E/sqlite3.o" "$E/pqxx/lib/libpqxx.a" \
  -L"$ENGINES/pg-dev/lib" -lpq -Wl,-rpath,"$ENGINES/pg-dev/lib" -lpthread -ldl -lm >> "$E/eet_build.log" 2>&1
echo "EET $REV ($(git log -1 --format=%cd --date=short)); libpqxx 6.4.8; SQLite $(cat "$ENGINES/sqlite/VERSION.txt")" > "$E/VERSION.txt"
echo "built $E/eet: $(cat "$E/VERSION.txt")"
