#!/bin/sh
# Build the Berkeley UPC runtime + compiler driver (BUPC 2022.10.0) for the
# 'smp' network only, configured to use the locally built translator (TUPC)
# instead of the default public HTTP translator.
#
# Usage:
#   compiler/build.sh [all]      extract (if needed), configure, build, install
#   compiler/build.sh clean      remove the build directory and install prefix
#   compiler/build.sh distclean  also remove the extracted source tree
#
# Environment:
#   JOBS=N        parallel make jobs (default: number of CPUs)
#   BUPC_PREFIX   install prefix   (default: <repo>/compiler/install)
#   BUPC_TRANS    translator path  (default: <repo>/translator/install/targ)
#   CC, CXX       backend compilers embedded in upcc (default: gcc, g++)
set -eu

HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$HERE/.." && pwd)
VERSION=2022.10.0
TARBALL="$HERE/berkeley_upc-$VERSION.tar.gz"
SRC="$HERE/berkeley_upc-$VERSION"
BUILD="$HERE/build"
PREFIX=${BUPC_PREFIX:-"$HERE/install"}
TRANS=${BUPC_TRANS:-"$REPO/translator/install/targ"}
# Value recorded in upcc.conf.  With the default layout use the documented
# "$prefix/" relative form (see INSTALL.TXT, "RELATIVE PATHS TO
# TRANSLATOR/COMPILER") so the whole repository can be moved after building.
if [ -z "${BUPC_TRANS:-}" ] && [ -z "${BUPC_PREFIX:-}" ]; then
  TRANS_CFG='$prefix/../../translator/install/targ'
else
  TRANS_CFG=$TRANS
fi
LOGDIR="$HERE/logs"
JOBS=${JOBS:-$(nproc 2>/dev/null || echo 4)}
CC=${CC:-$(command -v gcc)}
CXX=${CXX:-$(command -v g++)}

check_log() {
  n=$(grep -c -E '(warning|error):' "$1" || true)
  if [ "$n" -ne 0 ]; then
    grep -E '(warning|error):' "$1" | sort -u | head -50 >&2
    echo "error: $n diagnostics in $1" >&2
    exit 1
  fi
}

case "${1:-all}" in
  all)
    if [ ! -x "$TRANS/driver.nue/sgiupc" ]; then
      echo "error: no translator at $TRANS; run translator/build.sh first" >&2
      exit 1
    fi
    mkdir -p "$LOGDIR"
    if [ ! -d "$SRC" ]; then
      echo "==> extracting $(basename "$TARBALL")"
      tar -xzf "$TARBALL" -C "$HERE"
    fi
    if [ ! -f "$BUILD/Makefile" ]; then
      mkdir -p "$BUILD" "$PREFIX"   # prefix must exist to resolve "$prefix/.."
      echo "==> configuring (smp only, BUPC_TRANS=$TRANS_CFG)"
      ( cd "$BUILD" && "$SRC/configure" \
          --prefix="$PREFIX" \
          CC="$CC" CXX="$CXX" \
          BUPC_TRANS="$TRANS_CFG" \
          --disable-auto-conduit-detect \
          --enable-smp --with-default-network=smp \
          --disable-udp --disable-mpi --disable-ibv --disable-ofi --disable-ucx \
          --without-mpi-cc \
      ) > "$LOGDIR/bupc-configure.log" 2>&1 \
        || { tail -40 "$LOGDIR/bupc-configure.log" >&2; exit 1; }
      if grep -q 'configure warning summary' "$LOGDIR/bupc-configure.log"; then
        sed -n '/configure warning summary/,/^-----*$/p' "$LOGDIR/bupc-configure.log" >&2
        echo "error: configure reported warnings" >&2
        exit 1
      fi
    fi
    echo "==> building BUPC (-j$JOBS)"
    make -C "$BUILD" -j"$JOBS" > "$LOGDIR/bupc-build.log" 2>&1 \
      || { tail -40 "$LOGDIR/bupc-build.log" >&2; exit 1; }
    check_log "$LOGDIR/bupc-build.log"
    echo "==> installing into $PREFIX"
    make -C "$BUILD" install > "$LOGDIR/bupc-install.log" 2>&1 \
      || { tail -40 "$LOGDIR/bupc-install.log" >&2; exit 1; }
    check_log "$LOGDIR/bupc-install.log"
    echo "==> BUPC ready: $PREFIX/bin/upcc  (translator = $TRANS)"
    ;;
  clean)
    rm -rf "$BUILD" "$PREFIX"
    ;;
  distclean)
    rm -rf "$BUILD" "$PREFIX" "$SRC"
    ;;
  *)
    echo "usage: $0 [all|clean|distclean]" >&2
    exit 2
    ;;
esac
