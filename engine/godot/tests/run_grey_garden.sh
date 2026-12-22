#!/bin/bash
# Grey garden (sandboxes/grey_garden): two scripted visitors play it through the game's own input, slowly and in a rush, and the
# runs are measured against PASS.md. About 75 s. Usage: GODOT=/path/to/godot-4.7 tests/run_grey_garden.sh
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; OUT=${OUT:-/tmp}; PY=${PYTHON:-python3}
for w in calm rushed; do
  "$G" --headless --fixed-fps 10 --path . --script res://tests/test_grey_garden.gd -- --who $w --out "$OUT/grey_$w.json" > "$OUT/grey_$w.log" 2>&1 &
done
wait
if grep -h "SCRIPT ERROR" "$OUT"/grey_calm.log "$OUT"/grey_rushed.log; then exit 1; fi
"$PY" tests/grey_garden_check.py "$OUT/grey_calm.json" "$OUT/grey_rushed.json"
