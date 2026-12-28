#!/bin/bash
# Animals in a jointed shell (fish/shell_animal.gd): how they step, and the ones that live in a level (blockout/blockout_shells.gd). Planted faults must FAIL. About two minutes. Usage: GODOT=... tests/run_shells.sh
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; OUT=${OUT:-/tmp}; rc=0
for t in test_shell_animals test_shells_place; do
  "$G" --headless --path . --script res://tests/$t.gd > "$OUT/$t.txt" 2>&1 || rc=1; grep -E "FAIL|failed|SCRIPT ERROR" "$OUT/$t.txt"
done
"$G" --headless --path . --script res://tests/test_shell_animals.gd -- --fault slide > /dev/null 2>&1 && { echo "SHELL SLIDING FEET PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Shell sliding feet planted fault caught"
"$G" --headless --path . --script res://tests/test_shells_place.gd -- --fault > /dev/null 2>&1 && { echo "SHELL HANGING FEET PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Shell hanging feet planted fault caught"
# their own movement (fish/SHELL_WAYS.md): named by movement alone, and sound; about a minute, all at once
"$G" --headless --path . --script res://tests/test_shell_ways.gd -- name > "$OUT/ways_name.txt" 2>&1 & A=$!
"$G" --headless --path . --script res://tests/test_shell_ways.gd -- cleaner_shrimp glass_shrimp banded_shrimp harlequin_shrimp boxer_crab porcelain_crab > "$OUT/ways_sound.txt" 2>&1 & B=$!
"$G" --headless --path . --script res://tests/test_shell_ways.gd -- name same > /dev/null 2>&1 & C=$!
wait $A || rc=1; wait $B || rc=1; grep -hE "FAIL|failed|SCRIPT ERROR|W1" "$OUT/ways_name.txt" "$OUT/ways_sound.txt"
wait $C && { echo "SHELL ONE MOVEMENT FOR ALL PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Shell one movement for all planted fault caught"
exit $rc
