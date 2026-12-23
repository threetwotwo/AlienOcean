#!/bin/bash
# Grey east caves (sandboxes/grey_east_caves): two scripted visitors play it through the game's own input, slowly and in a rush, and the
# runs are measured against PASS.md. About 4 minutes. Usage: GODOT=/path/to/godot-4.7 tests/run_grey_east_caves.sh
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; OUT=${OUT:-/tmp}; PY=${PYTHON:-python3}
for w in calm rushed; do
  "$G" --headless --fixed-fps 10 --path . --script res://tests/test_grey_east_caves.gd -- --who $w --out "$OUT/east_$w.json" --secs 700 > "$OUT/east_$w.log" 2>&1 &
done
wait
if grep -h "SCRIPT ERROR" "$OUT"/east_calm.log "$OUT"/east_rushed.log; then exit 1; fi
"$PY" tests/grey_east_caves_check.py "$OUT/east_calm.json" "$OUT/east_rushed.json"
