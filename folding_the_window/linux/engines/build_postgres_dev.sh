#!/bin/bash
# Builds the PostgreSQL development version (branch master) twice, without administrator rights:
#
#   $ENGINES/pg-dev   optimized (-O2, configure defaults), for the campaign, gates and baselines
#   $ENGINES/pg-cov   --enable-coverage and -O0, for coverage/coverage_pg.sh
#
#   bash build_postgres_dev.sh [jobs]          default: 6 make jobs per build (both builds run side by side)
#
# ICU is built from source first ($ENGINES/icu): the fence oracle needs a case-insensitive collation. The
# programs need LD_LIBRARY_PATH=$ENGINES/icu/lib (pg.sh sets it). Perl's FindBin is fetched if it is missing
# (RHEL packages it separately); lcov and genhtml are not needed for --enable-coverage and are set to "true".
set -e
. "$(dirname "$0")/../env.sh"
J="${1:-6}"
SRC="$ENGINES/src"
ICU_VER=78.3
mkdir -p "$SRC"

# ---- 1. ICU
if [ ! -f "$ENGINES/icu/lib/pkgconfig/icu-uc.pc" ]; then
  cd "$SRC"
  [ -f icu4c-$ICU_VER-sources.tgz ] || curl -sSLf -o icu4c-$ICU_VER-sources.tgz \
    "https://github.com/unicode-org/icu/releases/download/release-$ICU_VER/icu4c-$ICU_VER-sources.tgz"
  rm -rf icu && tar -xzf icu4c-$ICU_VER-sources.tgz
  cd icu/source
  CC=/usr/bin/gcc CXX=/usr/bin/c++ ./runConfigureICU Linux --prefix="$ENGINES/icu" \
    --disable-samples --disable-tests > "$SRC/icu_configure.log" 2>&1
  $NICE make -j"$((J * 2))" > "$SRC/icu_make.log" 2>&1
  make install > "$SRC/icu_install.log" 2>&1
  echo "built ICU $ICU_VER"
fi
export PKG_CONFIG_PATH="$ENGINES/icu/lib/pkgconfig"
export LD_LIBRARY_PATH="$ENGINES/icu/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
if ! perl -MFindBin -e1 2>/dev/null; then
  mkdir -p "$TOOLS/perl5"
  [ -f "$TOOLS/perl5/FindBin.pm" ] || curl -sSLf -o "$TOOLS/perl5/FindBin.pm" \
    "https://raw.githubusercontent.com/Perl/perl5/v$(perl -e 'printf "%vd", $^V')/dist/FindBin/lib/FindBin.pm"
  export PERL5LIB="$TOOLS/perl5"
fi

# ---- 2. PostgreSQL master
cd "$SRC"
[ -d postgresql ] || git clone -q --depth 1 https://git.postgresql.org/git/postgresql.git
COMMIT="$(git -C postgresql log -1 --format='%H (%cd)' --date=iso-strict)"

build() {  # $1 = prefix, the rest = configure arguments
  local prefix="$1"; shift
  local b="$SRC/build-$(basename "$prefix")"
  rm -rf "$b" "$prefix"; mkdir -p "$b"; cd "$b"
  "$SRC/postgresql/configure" --prefix="$prefix" --with-icu --without-readline \
    LDFLAGS="-Wl,-rpath,$ENGINES/icu/lib" "$@" > configure.log 2>&1
  $NICE make -j"$J" > make.log 2>&1
  make install > install.log 2>&1
  echo "PostgreSQL $("$prefix/bin/postgres" --version | awk '{print $3}') master $COMMIT" > "$prefix/VERSION.txt"
  gcc --version | head -1 > "$prefix/COMPILER.txt"
  echo "built $prefix: $(cat "$prefix/VERSION.txt")"
}
build "$ENGINES/pg-dev" &
# the .gcno files stay in $SRC/build-pg-cov, where the coverage measurement reads them
build "$ENGINES/pg-cov" --enable-coverage CFLAGS="-O0" \
  GCOV="$(dirname "$(readlink -f "$(command -v gcc)")")/gcov" LCOV=true GENHTML=true &
wait
[ -x "$ENGINES/pg-dev/bin/postgres" ] && [ -x "$ENGINES/pg-cov/bin/postgres" ] || { echo "build failed"; exit 1; }
