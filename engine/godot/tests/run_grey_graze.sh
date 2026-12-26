#!/bin/bash
# The grazers (sandboxes/grey_graze/PASS.md), about 4 minutes: alone (G1 to G9), in the lagoon and the calm garden through the real game (G10 twice), and as she swims into the garden at three speeds (G11). GODOT=... tests/run_grey_graze.sh
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; O=$(mktemp -d /tmp/grey_graze.XXXXXX); echo "runs in $O"
timeout 60 "$G" --headless --path . --check-only --script res://blockout/blockout_graze.gd > "$O/load.log" 2>&1; if grep -A2 "SCRIPT ERROR" "$O/load.log"; then exit 1; fi      # does it load at all
timeout 300 "$G" --headless --path . --script res://tests/test_grey_graze_alone.gd > "$O/alone.log" 2>&1 &
timeout 300 "$G" --headless --fixed-fps 60 --path . --script res://tests/test_lagoon_graze.gd -- --secs 60 > "$O/lagoon.log" 2>&1 &
timeout 300 "$G" --headless --fixed-fps 60 --path . --script res://tests/test_lagoon_graze.gd -- --secs 60 --record res://sandboxes/grey_graze/profile.json > "$O/garden.log" 2>&1 &
wait
for w in calm slow rushed; do timeout 300 "$G" --headless --fixed-fps 10 --path . --script res://tests/test_graze_cross.gd -- --who $w --out "$O/$w.json" > "$O/cross_$w.log" 2>&1 & done
wait; grep -h -A2 "SCRIPT ERROR" "$O"/*.log | head; grep -h "^PASS\|^FAIL" "$O"/*.log
[ "$(grep -h "^PASS" "$O"/*.log | wc -l)" = 14 ] && echo "ALL PASS" || { echo FAILED; exit 1; }
