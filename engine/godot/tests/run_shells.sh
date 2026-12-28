#!/bin/bash
# Animals in a jointed shell (fish/shell_animal.gd): how they step, and the ones that live in a level (blockout/blockout_shells.gd). Planted faults must FAIL. About half a minute. Usage: GODOT=... tests/run_shells.sh
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; OUT=${OUT:-/tmp}; rc=0
for t in test_shell_animals test_shells_place; do
  "$G" --headless --path . --script res://tests/$t.gd > "$OUT/$t.txt" 2>&1 || rc=1; grep -E "FAIL|failed|SCRIPT ERROR" "$OUT/$t.txt"
done
"$G" --headless --path . --script res://tests/test_shell_animals.gd -- --fault slide > /dev/null 2>&1 && { echo "SHELL SLIDING FEET PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Shell sliding feet planted fault caught"
"$G" --headless --path . --script res://tests/test_shells_place.gd -- --fault > /dev/null 2>&1 && { echo "SHELL HANGING FEET PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Shell hanging feet planted fault caught"
exit $rc
