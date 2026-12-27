#!/bin/bash
# The grazers (sandboxes/grey_graze/PASS.md), about 5 minutes: alone (G1 to G9), in the lagoon and the calm garden through the real game (G10 twice), and as she swims into the garden at three speeds (G11). GODOT=... tests/run_grey_graze.sh
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; O=$(mktemp -d /tmp/grey_graze.XXXXXX); echo "runs in $O"
timeout 60 "$G" --headless --path . --check-only --script res://blockout/blockout_graze.gd > "$O/load.log" 2>&1; if grep -A2 "SCRIPT ERROR" "$O/load.log"; then exit 1; fi      # does it load at all
timeout 300 "$G" --headless --path . --script res://tests/test_grey_graze_alone.gd > "$O/alone.log" 2>&1 &
timeout 300 "$G" --headless --fixed-fps 60 --path . --script res://tests/test_lagoon_graze.gd -- --secs 60 > "$O/lagoon.log" 2>&1 &
timeout 300 "$G" --headless --fixed-fps 60 --path . --script res://tests/test_lagoon_graze.gd -- --secs 60 --record res://sandboxes/grey_graze/profile.json > "$O/garden.log" 2>&1 &
wait
cross() { timeout 300 "$G" --headless --fixed-fps 10 --path . --script res://tests/test_graze_cross.gd -- --who $1 --out "$O/$1.json" > "$O/cross_$1.log" 2>&1; local e=$?; grep -q "^PASS\|^FAIL" "$O/cross_$1.log" || echo "FAIL G11 $1: the run broke off (exit $e; 137: no memory left)" >> "$O/cross_$1.log"; }
cross calm & cross slow & wait; cross rushed      # two gardens at once and no more: each takes some 5 GB, and of three one was killed on a machine of 15 GB
grep -h -A2 "SCRIPT ERROR" "$O"/*.log | head; grep -h "^PASS\|^FAIL" "$O"/*.log
[ "$(grep -h "^PASS" "$O"/*.log | wc -l)" = 14 ] && echo "ALL PASS" || { echo FAILED; exit 1; }
