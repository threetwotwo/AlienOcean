#!/bin/bash
# The Canyons (sandboxes/canyons): two scripted visitors swim the canyon and the First Cave through the game's own input, slowly and in a rush, and the runs are measured
# against PASS.md. About 2 minutes. Needs assets/world/canyons (tools/fetch_assets.py). Usage: GODOT=/path/to/godot-4.7 tests/run_canyons.sh
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; OUT=${OUT:-/tmp}; PY=${PYTHON:-python3}; mkdir -p "$OUT"
[ -f assets/world/canyons/wall_00.res ] || { echo "FAIL the walls are missing: run tools/fetch_assets.py"; exit 1; }
for w in calm rushed; do
  "$G" --headless --fixed-fps 10 --path . --script res://tests/test_canyons.gd -- --who $w --out "$OUT/canyons_$w.json" > "$OUT/canyons_$w.log" 2>&1 &
done
wait
if grep -h "SCRIPT ERROR" "$OUT"/canyons_calm.log "$OUT"/canyons_rushed.log; then exit 1; fi
"$PY" tests/canyons_check.py "$OUT/canyons_calm.json" "$OUT/canyons_rushed.json"; bad=$?
"$G" --headless --path . --script res://tests/test_chimney.gd 2>&1 | grep -E "^C(9|10)" || bad=1; [ ${PIPESTATUS[0]} = 0 ] || bad=1; exit $bad
