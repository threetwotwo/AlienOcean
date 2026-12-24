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
"$G" --headless --path . --script res://tests/test_far_place.gd -- --record res://sandboxes/coral_trees/profile.json --rest "1.5,7.5,-14,10;20,-30,-16.2,8;1,-20,-16.6,8;-10,-8,-17.6,8;-33,1,-18.6,8" \
  --way "77,15,-15.5;58,13,-16.4;36,10,-18;20,7,-18.4;8,8.5,-18.4;1.5,7.5,-5;25,-5,-6;43,-16,-6;51,-20.5,-12;54.5,-21.5,-17.2" > "$OUT/coral_far.log" 2>&1      # the far groups of fish
grep -h "^PASS\|^FAIL\|SCRIPT ERROR" "$OUT/coral_far.log"; grep -q "^ALL PASS" "$OUT/coral_far.log" || exit 1
"$PY" tests/coral_trees_check.py "$OUT/coral_calm.json" "$OUT/coral_rushed.json"
