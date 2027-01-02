#!/bin/bash
# Animals in a jointed shell (fish/shell_animal.gd): how they step, and the ones that live in a level (blockout/blockout_shells.gd). Planted faults must FAIL. About five minutes. Usage: GODOT=... tests/run_shells.sh
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; OUT=${OUT:-/tmp}; rc=0
for t in test_shell_animals test_shells_place; do
  "$G" --headless --path . --script res://tests/$t.gd > "$OUT/$t.txt" 2>&1 || rc=1; grep -E "FAIL|failed|(SCRIPT|SHADER) ERROR" "$OUT/$t.txt"
done
# (the ones in the calm garden too, after the timed ones above, so that no one is timed beside another)
"$G" --headless --path . --script res://tests/test_shells_place.gd -- res://world_dress/calm_garden_shells.json > "$OUT/test_shells_garden.txt" 2>&1 || rc=1; grep -E "FAIL|failed|(SCRIPT|SHADER) ERROR" "$OUT/test_shells_garden.txt"
"$G" --headless --path . --script res://tests/test_shell_animals.gd -- --fault slide > /dev/null 2>&1 && { echo "SHELL SLIDING FEET PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Shell sliding feet planted fault caught"
"$G" --headless --path . --script res://tests/test_shells_place.gd -- --fault > /dev/null 2>&1 && { echo "SHELL HANGING FEET PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Shell hanging feet planted fault caught"
# their own movement (fish/SHELL_WAYS.md): named by movement alone, and sound; about a minute, all at once
"$G" --headless --path . --script res://tests/test_shell_ways.gd -- name > "$OUT/ways_name.txt" 2>&1 & A=$!
"$G" --headless --path . --script res://tests/test_shell_ways.gd -- cleaner_shrimp glass_shrimp banded_shrimp harlequin_shrimp boxer_crab porcelain_crab anemone_shrimp cleaner_shrimp_eggs > "$OUT/ways_sound.txt" 2>&1 & B=$!
"$G" --headless --path . --script res://tests/test_shell_ways.gd -- name same > /dev/null 2>&1 & C=$!
wait $A || rc=1; wait $B || rc=1; grep -hE "FAIL|failed|(SCRIPT|SHADER) ERROR|W1" "$OUT/ways_name.txt" "$OUT/ways_sound.txt"
wait $C && { echo "SHELL ONE MOVEMENT FOR ALL PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Shell one movement for all planted fault caught"
# no part cuts into another (W7): one process a kind, all at once; with nothing keeping the parts apart it must FAIL
P=(); for k in cleaner_shrimp glass_shrimp banded_shrimp harlequin_shrimp boxer_crab porcelain_crab anemone_shrimp cleaner_shrimp_eggs; do "$G" --headless --path . --script res://tests/test_shell_ways.gd -- cut $k > "$OUT/ways_cut_$k.txt" 2>&1 & P+=($!); done
"$G" --headless --path . --script res://tests/test_shell_ways.gd -- cut harlequin_shrimp loose > /dev/null 2>&1 & D=$!
for p in "${P[@]}"; do wait $p || rc=1; done; grep -hE "FAIL|(SCRIPT|SHADER) ERROR" "$OUT"/ways_cut_*.txt
wait $D && { echo "SHELL PARTS CUT PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Shell parts cut planted fault caught"
cat "$OUT"/test_shell_animals.txt "$OUT"/test_shells_place.txt "$OUT"/test_shells_garden.txt "$OUT"/ways_*.txt | grep -qE "^(SCRIPT|SHADER) ERROR" && { echo "AN ERROR IN A SCRIPT OR SHADER"; rc=1; }      # (a test can pass over one)
exit $rc
