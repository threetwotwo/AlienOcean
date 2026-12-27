#!/bin/bash
# The Moorish idol pair (sandboxes/grey_idols/PASS.md): by itself (I1 to I8), then in a copy of the calm garden with a calm and a rushing visitor (I9). About 3 minutes. GODOT=... tests/run_grey_idols.sh
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; O=$(mktemp -d /tmp/grey_idols.XXXXXX); echo "runs in $O"
timeout 200 "$G" --headless --path . --script res://tests/test_couple.gd > "$O/alone.log" 2>&1 &
for w in slow rushed; do timeout 400 "$G" --headless --fixed-fps 10 --path . --script res://tests/test_dwell_garden.gd -- --record res://sandboxes/grey_idols/profile.json --stop couple --who $w --out "$O/$w.json" > "$O/$w.log" 2>&1 & done; wait
grep -h -A2 "SCRIPT ERROR" "$O"/*.log | head; grep -h "^PASS\|^FAIL\|^both" "$O"/*.log | grep -v "digger\|shade:"
grep -q "^ALL PASS" "$O/alone.log" && grep -q "^PASS D10 slow couple" "$O/slow.log" && grep -q "^PASS D10 rushed couple" "$O/rushed.log" && echo "ALL PASS" || { echo FAILED; exit 1; }
