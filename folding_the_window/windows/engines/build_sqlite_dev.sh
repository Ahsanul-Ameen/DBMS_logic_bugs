#!/bin/sh
# Windows: builds SQLite trunk as the native library of the SQLite JDBC driver (sqlitejdbc.dll), optimized
# and with gcov instrumentation. Glue code and flags are those of driver release 3.53.4.0.
#
#   sh build_sqlite_dev.sh        (in Git Bash; needs a portable MinGW GCC in ~/db_research_tools/mingw64)
set -e
T="$HOME/db_research_tools"
HERE="$(cd "$(dirname "$0")" && pwd)"
PROJ="$(dirname "$(dirname "$HERE")")"
JDBC_TAG=3.53.4.0
JAR="$PROJ/replay/engines/sqlite_jdbc/sqlite-jdbc-$JDBC_TAG.jar"
export PATH="$T/mingw64/bin:$PATH"
JAVA_HOME_DIR="$(dirname "$(dirname "$(readlink -f "$(command -v javac)" 2>/dev/null || command -v javac)")")"
[ -f "$JAVA_HOME_DIR/include/jni.h" ] || JAVA_HOME_DIR="/c/Program Files/Java/jdk-25"

# ---- 1. SQLite trunk -> amalgamation
mkdir -p "$T/sqlite-trunk" && cd "$T/sqlite-trunk"
if [ ! -f build/sqlite3.c ] || [ "$1" = "--refresh" ]; then
  rm -rf sqlite build
  curl -sSL -o sqlite.tar.gz "https://www.sqlite.org/src/tarball/trunk/sqlite.tar.gz"
  tar -xzf sqlite.tar.gz
  mkdir -p build && cd build
  ../sqlite/configure --disable-tcl > configure.log 2>&1
  mingw32-make sqlite3.c > make.log 2>&1
fi
cd "$T/sqlite-trunk"
VERSION="$(cat sqlite/VERSION) trunk $(cut -c1-16 sqlite/manifest.uuid) ($(grep -m1 '^D ' sqlite/manifest | cut -c3-21) UTC)"

# ---- 2. the driver's glue code
S="$T/sqlite-jdbc-src"
mkdir -p "$S/ext" "$S/gen" && cd "$S"
RAW="https://raw.githubusercontent.com/xerial/sqlite-jdbc/$JDBC_TAG"
for f in src/main/java/org/sqlite/core/NativeDB.c src/main/java/org/sqlite/core/NativeDB.java; do
  [ -f "$(basename $f)" ] || curl -sSL -o "$(basename $f)" "$RAW/$f"
done
[ -f ext/extension-functions.c ] || curl -sSL -o ext/extension-functions.c "$RAW/src/main/ext/extension-functions.c"
SLF4J="$(ls "$PROJ"/dist/lib/slf4j-api-*.jar | head -1)"
javac -h gen -d gen/classes -cp "$(cygpath -w "$JAR");$(cygpath -w "$SLF4J")" NativeDB.java 2> gen/javac.log || true
[ -f gen/org_sqlite_core_NativeDB.h ] && cp gen/org_sqlite_core_NativeDB.h gen/NativeDB.h
[ -f gen/NativeDB.h ] || { echo "NativeDB.h was not generated"; cat gen/javac.log; exit 1; }

# ---- 3. patch the amalgamation exactly as the driver's Makefile does
W="$S/work"; rm -rf "$W"; mkdir -p "$W"
A="$T/sqlite-trunk/build"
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
# the JDK lives under "Program Files"; copy its JNI headers to a path without a space
mkdir -p "$S/jni" && cp "$JAVA_HOME_DIR"/include/*.h "$JAVA_HOME_DIR"/include/win32/*.h "$S/jni/"
INC="-D_JNI_IMPLEMENTATION_ -I$W -I$S/gen -I$S/jni"

build() {  # $1 = output dir, $2 = extra compiler flags, $3 = extra linker flags
  OUT="$1"; mkdir -p "$OUT"
  ( cd "$OUT"
    gcc $INC $2 $FLAGS -c -o sqlite3.o "$W/sqlite3.c"
    gcc $INC $2 -c -o NativeDB.o "$S/NativeDB.c"
    gcc $2 -o sqlitejdbc.dll NativeDB.o sqlite3.o -Wl,--kill-at -shared -static-libgcc $3 )
  echo "$VERSION" > "$OUT/VERSION.txt"
  ls -la "$OUT/sqlitejdbc.dll" | awk '{print $5" bytes  "$9}'
}
build "$HERE/sqlite" "-Os" ""
# coverage build: -O0, so that line counts map to the source
build "$T/sqlite-cov" "-O0 --coverage" "--coverage"
echo "built SQLite $VERSION"
