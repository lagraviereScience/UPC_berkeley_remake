#!/bin/sh
# Build the Berkeley UPC-to-C translator (TUPC 2.28.4) on x86_64 Linux with a
# modern GCC, warning-free, and install it under translator/install.
#
# Usage:
#   translator/build.sh [all]      extract (if needed), patch, build, install
#   translator/build.sh clean      remove build products only (make clean)
#   translator/build.sh distclean  remove the extracted source tree and prefix
#
# Environment:
#   JOBS=N        parallel make jobs (default: number of CPUs)
#   TUPC_PREFIX   install prefix (default: <repo>/translator/install)
#   CC, CXX       compilers (default: "gcc -std=gnu89", "g++ -std=gnu++98")
set -eu

HERE=$(cd "$(dirname "$0")" && pwd)
VERSION=2.28.4
TARBALL="$HERE/berkeley_upc_translator-$VERSION.tar.gz"
SRC="$HERE/berkeley_upc_translator-$VERSION"
PREFIX=${TUPC_PREFIX:-"$HERE/install"}
LOGDIR="$HERE/logs"
JOBS=${JOBS:-$(nproc 2>/dev/null || echo 4)}
CC=${CC:-"gcc -std=gnu89"}
CXX=${CXX:-"g++ -std=gnu++98"}
STAMP="$SRC/.upc_remake_patched"

extract_and_patch() {
  if [ -f "$STAMP" ]; then
    return 0
  fi
  if [ -e "$SRC" ]; then
    echo "error: $SRC exists but was not prepared by this script;" >&2
    echo "       move it away or run '$0 distclean' first." >&2
    exit 1
  fi
  echo "==> extracting $(basename "$TARBALL")"
  tar -xzf "$TARBALL" -C "$HERE"
  for p in "$HERE"/patches/*.patch; do
    echo "==> applying $(basename "$p")"
    patch -d "$SRC" -p1 --forward --quiet < "$p"
  done
  # c-parse.c is generated from c-parse.y and shipped pre-generated; the
  # patches touch both, so make the generated file newer again to avoid
  # requiring bison/byacc.
  touch "$SRC/open64/osprey1.0/gccfe/gnu/c-parse.c"
  chmod +x "$SRC"/open64/osprey1.0/common/util/gen_x_list.sh \
           "$SRC"/open64/osprey1.0/be/com/gen_preg_list.sh \
           "$SRC"/open64/osprey1.0/driver/sort_options.linux.sh
  touch "$STAMP"
}

check_log() {
  # Any compiler/linker/make diagnostic counts as a failure.
  n=$(grep -c -E '(warning|error):' "$1" || true)
  if [ "$n" -ne 0 ]; then
    grep -E '(warning|error):' "$1" | sort -u | head -50 >&2
    echo "error: $n diagnostics in $1" >&2
    exit 1
  fi
}

case "${1:-all}" in
  all)
    mkdir -p "$LOGDIR"
    extract_and_patch
    echo "==> building TUPC with: $CC / $CXX (-j$JOBS)"
    echo "    $(gcc --version | head -1)"
    make -C "$SRC" -j"$JOBS" all CC="$CC" CXX="$CXX" > "$LOGDIR/tupc-build.log" 2>&1 \
      || { tail -40 "$LOGDIR/tupc-build.log" >&2; exit 1; }
    check_log "$LOGDIR/tupc-build.log"
    echo "==> installing into $PREFIX"
    make -C "$SRC" install PREFIX="$PREFIX" CC="$CC" CXX="$CXX" > "$LOGDIR/tupc-install.log" 2>&1 \
      || { tail -40 "$LOGDIR/tupc-install.log" >&2; exit 1; }
    check_log "$LOGDIR/tupc-install.log"
    echo "==> TUPC ready: translator = $PREFIX/targ  (0 warnings, see $LOGDIR/tupc-build.log)"
    ;;
  clean)
    if [ -f "$STAMP" ]; then
      make -C "$SRC" clean CC="$CC" CXX="$CXX" > /dev/null
    fi
    rm -rf "$PREFIX"
    ;;
  distclean)
    rm -rf "$SRC" "$PREFIX"
    ;;
  *)
    echo "usage: $0 [all|clean|distclean]" >&2
    exit 2
    ;;
esac
