#!/bin/sh
# Dev helper: alternate constify_params.py and rebuild, N times.
T=$(cd "$(dirname "$0")/.." && pwd)
start=$1; n=$2
SKIP=return,if,while,switch,for,sizeof,error,Print
i=$start
while [ $i -lt $((start+n)) ]; do
  python3 "$T/tools/constify_params.py" "$T/logs/it$((i-1)).log" "$T/berkeley_upc_translator-2.28.4/open64/osprey1.0" --skip $SKIP --apply | tail -1
  "$T/tools/iter.sh" it$i | head -1
  grep -E 'error:' "$T/logs/it$i.log" | sort -u | head -6
  i=$((i+1))
done
