#!/bin/bash
# A puzzle room swum by several swimmers at once: tests/run_puzzle.sh PLACE WHO...   (GODOT = the 4.7 binary; OUT; SECS = game seconds at most). Stops at the first script error.
set -u
cd "$(dirname "$0")/.."; G=${GODOT:?set GODOT to the Godot binary}; OUT=${OUT:-/tmp}; P=$1; shift
E=$(timeout 40 "$G" --headless --path . --check-only --script res://tests/test_puzzle.gd 2>&1 | grep -A1 "SCRIPT ERROR"); if [ -n "$E" ]; then echo "$E"; exit 1; fi
for w in "$@"; do ( rm -f "$OUT/pz_$w.json"; timeout "${WALL:-100}" "$G" --headless --fixed-fps 20 --path . --script res://tests/test_puzzle.gd -- --place "$P" --who "$w" --secs "${SECS:-45}" --out "$OUT/pz_$w.json" ${MORE:-} > "$OUT/pz_$w.log" 2>&1 & k=$!
  while kill -0 $k 2>/dev/null; do sleep 1; if grep -q "SCRIPT ERROR" "$OUT/pz_$w.log"; then pkill -P $k; break; fi; done ) & done; wait
for w in "$@"; do grep -h -m2 -A1 "SCRIPT ERROR" "$OUT/pz_$w.log"; [ -f "$OUT/pz_$w.json" ] || echo "no result: $w"; done
