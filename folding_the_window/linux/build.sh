#!/bin/bash
# Builds SQLancer with the window oracles into $SQLANCER/target/sqlancer-2.0.0.jar
#
#   ./build.sh             set up $SQLANCER if needed, then compile and package (tests skipped)
#   ./build.sh --freeze    also copy the jar and its libraries to $DIST, which run.sh uses when present
#   ./build.sh --apply     copy sqlancer_changes/src over an existing $SQLANCER before building
#
# A missing $SQLANCER is cloned at sqlancer_changes/BASE_COMMIT.txt and the changes are copied over it; an
# existing one is built as it is. --freeze keeps an existing $DIST as $DIST_<date>. Needs git, JDK 21, Maven.
set -e
. "$(dirname "$0")/env.sh"
FREEZE=0; APPLY=0
for a in "$@"; do case "$a" in --freeze) FREEZE=1 ;; --apply) APPLY=1 ;; *) echo "unknown argument $a" >&2; exit 2 ;; esac; done
CHANGES="$PROJ/../sqlancer_changes"
BASE="$(tr -d '[:space:]' < "$CHANGES/BASE_COMMIT.txt")"
for t in git java mvn; do command -v "$t" > /dev/null || { echo "$t not found (see README.md, Requirements)" >&2; exit 1; }; done

if [ ! -d "$SQLANCER/.git" ]; then
  echo "cloning SQLancer $BASE into $SQLANCER"
  mkdir -p "$(dirname "$SQLANCER")"
  git clone -q https://github.com/sqlancer/sqlancer.git "$SQLANCER"
  git -C "$SQLANCER" checkout -q "$BASE"
  APPLY=1
fi
HEAD="$(git -C "$SQLANCER" rev-parse HEAD)"
[ "$HEAD" = "$BASE" ] || echo "warning: $SQLANCER is at $HEAD, not at the base commit $BASE" >&2
if [ "$APPLY" = 1 ]; then
  cp -r "$CHANGES/src/." "$SQLANCER/src/"
  echo "applied $(find "$CHANGES/src" -type f | wc -l) files of sqlancer_changes/ to $SQLANCER"
else
  DIFF="$(cd "$CHANGES" && find src -type f | while read -r f; do cmp -s "$f" "$SQLANCER/$f" || echo "$f"; done)"
  [ -z "$DIFF" ] || { echo "note: these files differ from sqlancer_changes/ (building $SQLANCER as it is; --apply copies them):"; echo "$DIFF" | sed 's/^/  /'; }
fi

cd "$SQLANCER"
rm -f target/sqlancer-2.0.0.jar
set +e
mvn -B -q package -DskipTests 2>&1 | grep -v -E '^WARNING: |RemoteException'
CODE=${PIPESTATUS[0]}
set -e
[ "$CODE" = 0 ] && [ -f target/sqlancer-2.0.0.jar ] || { echo "build failed (maven exit code $CODE)" >&2; exit 1; }
echo "built $SQLANCER/target/sqlancer-2.0.0.jar"

if [ "$FREEZE" = 1 ]; then
  if [ -e "$DIST" ]; then
    OLD="${DIST}_$(date +%Y%m%d_%H%M%S)"
    mv "$DIST" "$OLD"
    echo "kept the previous frozen build as $OLD"
  fi
  mkdir -p "$DIST"
  cp target/sqlancer-2.0.0.jar "$DIST/"
  cp -r target/lib "$DIST/lib"
  echo "frozen into $DIST"
fi
