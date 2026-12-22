#!/bin/bash
# Grey home caves (sandboxes/grey_home_caves): two scripted visitors play it through the game's own input, slowly and in a rush, and the
# runs are measured against PASS.md. About 3 minutes. Usage: GODOT=/path/to/godot-4.7 tests/run_grey_home_caves.sh
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; OUT=${OUT:-/tmp}; PY=${PYTHON:-python3}
for w in calm rushed; do
  "$G" --headless --fixed-fps 10 --path . --script res://tests/test_grey_home_caves.gd -- --who $w --out "$OUT/home_$w.json" > "$OUT/home_$w.log" 2>&1 &
done
wait
if grep -h "SCRIPT ERROR" "$OUT"/home_calm.log "$OUT"/home_rushed.log; then exit 1; fi
"$PY" tests/grey_home_caves_check.py "$OUT/home_calm.json" "$OUT/home_rushed.json"
