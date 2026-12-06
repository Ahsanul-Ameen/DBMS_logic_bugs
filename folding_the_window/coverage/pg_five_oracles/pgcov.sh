#!/bin/bash
# Builds ICU and PostgreSQL 18.0 with --enable-coverage under $ENGINES (no root), as pg-cov.
set -e
cd ~/ftw_cost/folding_the_window/linux
. ./env.sh
export JAVA_HOME=/usr/lib/jvm/java-21-openjdk-amd64
SRC="$ENGINES/src"; mkdir -p "$SRC"; J=12; ICU_VER=78.3
if [ ! -f "$ENGINES/icu/lib/pkgconfig/icu-uc.pc" ]; then
  cd "$SRC"
  [ -f icu4c-$ICU_VER-sources.tgz ] || curl -sSLf -o icu4c-$ICU_VER-sources.tgz "https://github.com/unicode-org/icu/releases/download/release-$ICU_VER/icu4c-$ICU_VER-sources.tgz"
  rm -rf icu && tar -xzf icu4c-$ICU_VER-sources.tgz && cd icu/source
  CC=/usr/bin/gcc CXX=/usr/bin/c++ ./runConfigureICU Linux --prefix="$ENGINES/icu" --disable-samples --disable-tests > "$SRC/icu_configure.log" 2>&1
  nice -n 10 make -j$J > "$SRC/icu_make.log" 2>&1
  make install > "$SRC/icu_install.log" 2>&1
  echo "built ICU"
fi
export PKG_CONFIG_PATH="$ENGINES/icu/lib/pkgconfig" LD_LIBRARY_PATH="$ENGINES/icu/lib"
if ! perl -MFindBin -e1 2>/dev/null; then
  mkdir -p "$HOME/perl5"; curl -sSLf -o "$HOME/perl5/FindBin.pm" "https://raw.githubusercontent.com/Perl/perl5/v$(perl -e 'printf "%vd", $^V')/dist/FindBin/lib/FindBin.pm"; export PERL5LIB="$HOME/perl5"
fi
cd "$SRC"
[ -f postgresql-18.0.tar.bz2 ] || curl -sSLf -o postgresql-18.0.tar.bz2 https://ftp.postgresql.org/pub/source/v18.0/postgresql-18.0.tar.bz2
rm -rf postgresql-18.0 && tar -xjf postgresql-18.0.tar.bz2
B="$SRC/build-pg-cov"; rm -rf "$B" "$ENGINES/pg-cov"; mkdir -p "$B"; cd "$B"
"$SRC/postgresql-18.0/configure" --prefix="$ENGINES/pg-cov" --with-icu --without-readline --without-zlib --enable-coverage \
  CFLAGS="-O0" LDFLAGS="-Wl,-rpath,$ENGINES/icu/lib" GCOV="$(dirname "$(readlink -f "$(command -v gcc)")")/gcov" LCOV=true GENHTML=true > configure.log 2>&1
nice -n 10 make -j$J > make.log 2>&1
make install > install.log 2>&1
echo "PostgreSQL 18.0 coverage build" > "$ENGINES/pg-cov/VERSION.txt"
echo "built $ENGINES/pg-cov: $("$ENGINES/pg-cov/bin/postgres" --version)"
