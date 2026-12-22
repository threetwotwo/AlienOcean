#!/bin/bash
# Grey low way (sandboxes/grey_low_way): two scripted visitors play it through the game's own input, slowly and in a rush, and the
# runs are measured against PASS.md. About 2 minutes. Usage: GODOT=/path/to/godot-4.7 tests/run_grey_low_way.sh
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; OUT=${OUT:-/tmp}; PY=${PYTHON:-python3}
for w in calm rushed; do
  "$G" --headless --fixed-fps 10 --path . --script res://tests/test_grey_low_way.gd -- --who $w --out "$OUT/low_$w.json" > "$OUT/low_$w.log" 2>&1 &
done
wait
if grep -h "SCRIPT ERROR" "$OUT"/low_calm.log "$OUT"/low_rushed.log; then exit 1; fi
"$PY" tests/grey_low_way_check.py "$OUT/low_calm.json" "$OUT/low_rushed.json"
