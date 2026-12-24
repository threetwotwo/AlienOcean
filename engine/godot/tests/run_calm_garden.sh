#!/bin/bash
# The calm garden (sandboxes/calm_garden): two scripted visitors swim in, meet its animals and leave through the game's own input, slowly and in a rush, and the runs are
# measured against PASS.md. About 2 minutes. Needs assets/world/calm_garden (tools/fetch_assets.py). Usage: GODOT=/path/to/godot-4.7 tests/run_calm_garden.sh
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; OUT=${OUT:-/tmp}; PY=${PYTHON:-python3}; mkdir -p "$OUT"
[ -f assets/world/calm_garden/ground_near.glb ] || { echo "FAIL the ground is missing: run tools/fetch_assets.py"; exit 1; }
for w in calm rushed; do
  "$G" --headless --fixed-fps 10 --path . --script res://tests/test_calm_garden.gd -- --who $w --out "$OUT/calm_garden_$w.json" > "$OUT/calm_garden_$w.log" 2>&1 &
done
wait
if grep -h "SCRIPT ERROR" "$OUT"/calm_garden_calm.log "$OUT"/calm_garden_rushed.log; then exit 1; fi
"$PY" tests/calm_garden_check.py "$OUT/calm_garden_calm.json" "$OUT/calm_garden_rushed.json"
