#!/bin/bash
# Builds SQLite trunk as the native library of the SQLite JDBC driver (libsqlitejdbc.so), once optimized
# and once with gcov instrumentation.
#
#   bash build_sqlite_dev.sh [--refresh]             --refresh downloads the trunk again
#
# Output:  $ENGINES/sqlite/libsqlitejdbc.so        -Os            (campaign, gates, baselines)
#          $ENGINES/sqlite-cov/libsqlitejdbc.so    -O0 --coverage (coverage.sh)
#
# Glue code and flags are those of driver release 3.53.4.0, so only the SQLite source differs from it.
set -e
. "$(dirname "$0")/../env.sh"
JDBC_TAG=3.53.4.0
JAR="$ENGINES/jdbc/sqlite-jdbc-$JDBC_TAG.jar"
mkdir -p "$ENGINES/jdbc" "$ENGINES/src"
[ -f "$JAR" ] || curl -sSLf -o "$JAR" "https://repo1.maven.org/maven2/org/xerial/sqlite-jdbc/$JDBC_TAG/sqlite-jdbc-$JDBC_TAG.jar"

# ---- 1. SQLite trunk -> amalgamation
T="$ENGINES/src/sqlite-trunk"
mkdir -p "$T" && cd "$T"
if [ ! -f build/sqlite3.c ] || [ "$1" = "--refresh" ]; then
  rm -rf sqlite build
  curl -sSLf -o sqlite.tar.gz "https://www.sqlite.org/src/tarball/trunk/sqlite.tar.gz"
  tar -xzf sqlite.tar.gz
  mkdir -p build && cd build
  ../sqlite/configure --disable-tcl > configure.log 2>&1
  make sqlite3.c > make.log 2>&1
fi
cd "$T"
VERSION="$(cat sqlite/VERSION) trunk $(cut -c1-16 sqlite/manifest.uuid) ($(grep -m1 '^D ' sqlite/manifest | cut -c3-21) UTC)"

# ---- 2. the driver's glue code
S="$ENGINES/src/sqlite-jdbc-src"
mkdir -p "$S/ext" "$S/gen" && cd "$S"
RAW="https://raw.githubusercontent.com/xerial/sqlite-jdbc/$JDBC_TAG"
for f in src/main/java/org/sqlite/core/NativeDB.c src/main/java/org/sqlite/core/NativeDB.java; do
  [ -f "$(basename $f)" ] || curl -sSLf -o "$(basename $f)" "$RAW/$f"
done
[ -f ext/extension-functions.c ] || curl -sSLf -o ext/extension-functions.c "$RAW/src/main/ext/extension-functions.c"
SLF4J="$(ls "$SQLANCER"/target/lib/slf4j-api-*.jar | head -1)"
javac -h gen -d gen/classes -cp "$JAR:$SLF4J" NativeDB.java 2> gen/javac.log || true
[ -f gen/org_sqlite_core_NativeDB.h ] && cp gen/org_sqlite_core_NativeDB.h gen/NativeDB.h
[ -f gen/NativeDB.h ] || { echo "NativeDB.h was not generated"; cat gen/javac.log; exit 1; }

# ---- 3. patch the amalgamation exactly as the driver's Makefile does
W="$S/work"; rm -rf "$W"; mkdir -p "$W"
A="$T/build"
perl -p -e "s/sqlite3_api;/sqlite3_api = 0;/g" "$A/sqlite3ext.h" > "$W/sqlite3ext.h"
perl -p -e "s/^opendb_out:/  if(!db->mallocFailed && rc==SQLITE_OK){ rc = RegisterExtensionFunctions(db); }\nopendb_out:/;" "$A/sqlite3.c" > "$W/sqlite3.c.tmp"
perl -p -e 's/^(static const char \* const sqlite3azCompileOpt.+)$/$1\n\n  "JDBC_EXTENSIONS",/;' "$W/sqlite3.c.tmp" > "$W/sqlite3.c"
cat ext/*.c >> "$W/sqlite3.c"
cp "$A/sqlite3.h" "$W/"

FLAGS="-DSQLITE_ENABLE_LOAD_EXTENSION=1 -DSQLITE_HAVE_ISNAN -DHAVE_USLEEP=1 -DSQLITE_ENABLE_COLUMN_METADATA
 -DSQLITE_CORE -DSQLITE_ENABLE_FTS3 -DSQLITE_ENABLE_FTS3_PARENTHESIS -DSQLITE_ENABLE_FTS5 -DSQLITE_ENABLE_RTREE
 -DSQLITE_ENABLE_PERCENTILE -DSQLITE_ENABLE_STAT4 -DSQLITE_ENABLE_DBSTAT_VTAB -DSQLITE_ENABLE_MATH_FUNCTIONS
 -DSQLITE_THREADSAFE=1 -DSQLITE_DEFAULT_MEMSTATUS=0 -DSQLITE_DEFAULT_FILE_PERMISSIONS=0666
 -DSQLITE_MAX_VARIABLE_NUMBER=250000 -DSQLITE_MAX_MMAP_SIZE=1099511627776 -DSQLITE_MAX_LENGTH=2147483647
 -DSQLITE_MAX_COLUMN=32767 -DSQLITE_MAX_SQL_LENGTH=1073741824 -DSQLITE_MAX_FUNCTION_ARG=127
 -DSQLITE_MAX_ATTACHED=125 -DSQLITE_MAX_PAGE_COUNT=4294967294 -DSQLITE_DISABLE_PAGECACHE_OVERFLOW_STATS
 -DSQLITE_ENABLE_UPDATE_DELETE_LIMIT"
# GCC 14+ makes implicit declarations errors; the patched amalgamation has one
FLAGS="$FLAGS -Wno-error=implicit-function-declaration -Wno-error=incompatible-pointer-types -Wno-error=int-conversion -w"
INC="-I$W -I$S/gen -I$JAVA_HOME/include -I$JAVA_HOME/include/linux"
CC_LINUX="-fPIC -m64 -fvisibility=hidden"

build() {  # $1 = output dir, $2 = extra compiler flags, $3 = extra linker flags
  OUT="$1"; rm -rf "$OUT"; mkdir -p "$OUT"
  ( cd "$OUT"
    gcc $INC $2 $CC_LINUX $FLAGS -c -o sqlite3.o "$W/sqlite3.c"
    gcc $INC $2 $CC_LINUX -c -o NativeDB.o "$S/NativeDB.c"
    gcc $2 $CC_LINUX -o libsqlitejdbc.so NativeDB.o sqlite3.o -shared -static-libgcc -pthread -lm $3 )
  echo "$VERSION" > "$OUT/VERSION.txt"
  gcc --version | head -1 > "$OUT/COMPILER.txt"
  ls -la "$OUT/libsqlitejdbc.so" | awk '{print $5" bytes  "$9}'
}
build "$ENGINES/sqlite" "-Os" "" &
# coverage build: -O0, so that line counts map to the source
build "$ENGINES/sqlite-cov" "-O0 --coverage" "--coverage" &
wait
[ -f "$ENGINES/sqlite/libsqlitejdbc.so" ] && [ -f "$ENGINES/sqlite-cov/libsqlitejdbc.so" ] || { echo "build failed"; exit 1; }
echo "built SQLite $VERSION"
