#!/bin/bash
# The coral trees (sandboxes/coral_trees): two scripted visitors swim the forest through the game's own input, slowly and in a rush, and the runs are measured
# against PASS.md. About 2 minutes. Needs assets/world/coral_trees (tools/fetch_assets.py). Usage: GODOT=/path/to/godot-4.7 tests/run_coral_trees.sh
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; OUT=${OUT:-/tmp}; PY=${PYTHON:-python3}; mkdir -p "$OUT"
[ -f assets/world/coral_trees/grandmother.res ] || { echo "FAIL the trees are missing: run tools/fetch_assets.py"; exit 1; }
for w in calm rushed; do
  "$G" --headless --fixed-fps 10 --path . --script res://tests/test_coral_trees.gd -- --who $w --out "$OUT/coral_$w.json" > "$OUT/coral_$w.log" 2>&1 &
done
wait
if grep -h "SCRIPT ERROR" "$OUT"/coral_calm.log "$OUT"/coral_rushed.log; then exit 1; fi
"$PY" tests/coral_trees_check.py "$OUT/coral_calm.json" "$OUT/coral_rushed.json"
