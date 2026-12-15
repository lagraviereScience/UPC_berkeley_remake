#!/bin/sh
# Dev helper: clean + parallel rebuild of TUPC, summarize diagnostics.
# Usage: iter.sh <logname>
T=$(cd "$(dirname "$0")/.." && pwd)
SRC=$T/berkeley_upc_translator-2.28.4
LOG=$T/logs/$1.log
cd "$SRC" && make clean >/dev/null 2>&1
make -k -j"$(nproc)" all CC="gcc -std=gnu89" CXX="g++ -std=gnu++98" >"$LOG" 2>&1
echo "rc=$? warnings=$(grep -c 'warning:' "$LOG") uniq=$(grep 'warning:' "$LOG" | sort -u | wc -l) errors=$(grep -c 'error:' "$LOG")"
grep -o '\[-W[a-z0-9=+-]*\]' "$LOG" | sort | uniq -c | sort -rn | head -15
