#!/bin/bash
# The snapper's meeting (sandboxes/grey_meeting/PASS.md), about a minute: alone (M1 to M8), and two visits through the real game (M9, M10), all at once. GODOT=... tests/run_grey_meeting.sh
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; O=$(mktemp -d /tmp/grey_meeting.XXXXXX); echo "runs in $O"
timeout 60 "$G" --headless --path . --check-only --script res://blockout/blockout_meeting.gd > "$O/load.log" 2>&1; if grep -A2 "SCRIPT ERROR" "$O/load.log"; then exit 1; fi      # does it load at all
timeout 170 "$G" --headless --path . --script res://tests/test_grey_meeting_alone.gd > "$O/alone.log" 2>&1 &
for w in calm rushed; do timeout 170 "$G" --headless --fixed-fps 30 --path . --script res://tests/test_grey_meeting.gd -- --who $w --secs 110 --out "$O/$w.json" > "$O/$w.log" 2>&1 & done
wait; grep -h -A2 "SCRIPT ERROR" "$O"/*.log | head; grep -h "^PASS\|^FAIL\|a tick$" "$O"/*.log
[ "$(grep -h "^PASS" "$O"/*.log | wc -l)" = 10 ] && echo "ALL PASS" || { echo FAILED; exit 1; }
