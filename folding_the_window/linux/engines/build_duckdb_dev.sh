#!/bin/bash
# Builds the DuckDB development version (branch main) as a JDBC driver jar: $ENGINES/jdbc/duckdb_jdbc-dev.jar
#
#   bash build_duckdb_dev.sh [jobs] [--vendored]      default: 8 compile jobs
#
# The driver (duckdb/duckdb-java) carries a copy of the DuckDB sources; this script refreshes it from the head
# of DuckDB's branch main with the driver's vendor.py. --vendored builds the driver's own copy instead (for
# when the driver does not compile against main, as after main merged the 2.0 branch in October 2026).
# libstdc++ and libgcc are linked statically, so the JVM does not load an older system C++ runtime.
set -e
. "$(dirname "$0")/../env.sh"
J=8; VENDORED=0
for a in "$@"; do case "$a" in --vendored) VENDORED=1 ;; *) J="$a" ;; esac; done
SRC="$ENGINES/src"
mkdir -p "$SRC" "$ENGINES/jdbc"
cd "$SRC"
[ -d duckdb-java ] || git clone -q https://github.com/duckdb/duckdb-java.git
cd duckdb-java
git checkout -q -- . && git clean -qfd -- src CMakeLists.txt
DRIVER="$(git log -1 --format='%h (%cd)' --date=short)"
if [ "$VENDORED" = 1 ]; then
  ENGINE="$(git log -1 --format=%s | sed 's/.* to //') as vendored in duckdb-java"
else
  [ -d "$SRC/duckdb" ] || git clone -q --filter=blob:none https://github.com/duckdb/duckdb.git "$SRC/duckdb"
  git -C "$SRC/duckdb" checkout -q --detach origin/main
  ENGINE="$(git -C "$SRC/duckdb" describe --tags --long) main $(git -C "$SRC/duckdb" log -1 --format='%H (%cd)' --date=iso-strict)"
  python3 vendor.py --duckdb "$SRC/duckdb" > "$SRC/duckdb_vendor.log" 2>&1
fi
rm -rf build/release && mkdir -p build/release && cd build/release
cmake -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_C_COMPILER=gcc -DCMAKE_CXX_COMPILER=g++ \
  -DCMAKE_SHARED_LINKER_FLAGS="-static-libstdc++ -static-libgcc" ../.. > "$SRC/duckdb_cmake.log" 2>&1
$NICE cmake --build . --config Release -j "$J" > "$SRC/duckdb_build.log" 2>&1
cp duckdb_jdbc.jar "$ENGINES/jdbc/duckdb_jdbc-dev.jar"
echo "DuckDB $ENGINE; driver duckdb-java $DRIVER" > "$ENGINES/jdbc/duckdb_jdbc-dev.VERSION.txt"
gcc --version | head -1 > "$ENGINES/jdbc/duckdb_jdbc-dev.COMPILER.txt"
echo "built $ENGINES/jdbc/duckdb_jdbc-dev.jar: $(cat "$ENGINES/jdbc/duckdb_jdbc-dev.VERSION.txt")"
