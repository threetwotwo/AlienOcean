#!/bin/bash
# Grey garden rooms (sandboxes/grey_garden_rooms): every way through it swum by script through the game's own input, and the runs measured against
# PASS.md. About 2 minutes; the check needs the calm garden's fetched assets once (it keeps their numbers in /tmp). Usage: GODOT=/path/to/godot-4.7 tests/run_grey_garden_rooms.sh
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; OUT=${OUT:-/tmp}; PY=${PYTHON:-python3}
for w in high low crack grotto drift today; do
  "$G" --headless --fixed-fps 20 --path . --script res://tests/test_grey_garden_rooms.gd -- --who $w --secs 150 --out "$OUT/rooms_$w.json" > "$OUT/rooms_$w.log" 2>&1 &
done
wait
if grep -h "SCRIPT ERROR" "$OUT"/rooms_*.log; then exit 1; fi
"$PY" tests/grey_garden_rooms_check.py "$OUT"/rooms_{high,low,crack,grotto,drift,today}.json
