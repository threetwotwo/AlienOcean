#!/bin/bash
# Those that keep to one place (sandboxes/grey_dwell/PASS.md), about 3 minutes: by themselves (D1 to D8), and in the calm garden as she swims by at three speeds (D10). GODOT=... tests/run_grey_dwell.sh
# D9, that the garden's own checks stay green: tests/run_calm_garden.sh and tests/run_grey_graze.sh.
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; O=$(mktemp -d /tmp/grey_dwell.XXXXXX); echo "runs in $O"
timeout 300 "$G" --headless --path . --script res://tests/test_grey_dwell_alone.gd > "$O/alone.log" 2>&1 &
visit() { timeout 300 "$G" --headless --fixed-fps 10 --path . --script res://tests/test_dwell_garden.gd -- --who $1 --out "$O/$1.json" > "$O/garden_$1.log" 2>&1; local e=$?; grep -q "^PASS\|^FAIL" "$O/garden_$1.log" || echo "FAIL D10 $1: the run broke off (exit $e; 137: no memory left)" >> "$O/garden_$1.log"; }
visit slow & visit calm & wait; visit rushed      # two gardens at once and no more: each takes some 5 GB
grep -h -A2 "SCRIPT ERROR" "$O"/*.log | head; grep -h "^PASS\|^FAIL\|^both" "$O"/*.log
[ "$(grep -h "^PASS" "$O"/*.log | wc -l)" = 28 ] && echo "ALL PASS" || { echo FAILED; exit 1; }
