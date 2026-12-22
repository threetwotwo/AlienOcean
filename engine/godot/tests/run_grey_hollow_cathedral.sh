#!/bin/bash
# Grey hollow Cathedral (sandboxes/grey_hollow_cathedral): two scripted visitors play it through the game's own input, slowly and in a rush, and the
# runs are measured against PASS.md. About 2 minutes. Usage: GODOT=/path/to/godot-4.7 tests/run_grey_hollow_cathedral.sh
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; OUT=${OUT:-/tmp}; PY=${PYTHON:-python3}
for w in calm rushed; do
  "$G" --headless --fixed-fps 10 --path . --script res://tests/test_grey_hollow_cathedral.gd -- --who $w --out "$OUT/hollow_$w.json" > "$OUT/hollow_$w.log" 2>&1 &
done
wait
if grep -h "SCRIPT ERROR" "$OUT"/hollow_calm.log "$OUT"/hollow_rushed.log; then exit 1; fi
"$PY" tests/grey_hollow_cathedral_check.py "$OUT/hollow_calm.json" "$OUT/hollow_rushed.json"
