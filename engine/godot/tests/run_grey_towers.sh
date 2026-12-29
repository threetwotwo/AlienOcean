#!/bin/bash
# Grey towers and the Chimney (sandboxes/grey_towers): the low way, the high way and the free lift, swum by script, against PASS.md. About a minute.
# Usage: GODOT=/path/to/godot-4.7 tests/run_grey_towers.sh
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; OUT=${OUT:-/tmp}; PY=${PYTHON:-python3}
for w in low high drift; do
  timeout 180 "$G" --headless --fixed-fps 20 --path . --script res://tests/test_grey_towers.gd -- --who $w --secs 100 --out "$OUT/tow_$w.json" > "$OUT/tow_$w.log" 2>&1 &
done
wait
if grep -h "SCRIPT ERROR" "$OUT"/tow_*.log; then exit 1; fi
"$PY" tests/grey_towers_check.py "$OUT"/tow_{low,high,drift}.json
