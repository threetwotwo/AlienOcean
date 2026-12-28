#!/bin/bash
# The cleaner shrimp and its guests (sandboxes/grey_cleaner/PASS.md): by itself (K1 to K8, K10), then in the test copy of the calm garden with a calm and a rushing visitor (K9). About 4 minutes. GODOT=... tests/run_grey_cleaner.sh
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; O=$(mktemp -d /tmp/grey_cleaner.XXXXXX); echo "runs in $O"
for w in day alone calm rushed; do timeout 300 "$G" --headless --path . --script res://tests/test_cleaner.gd -- --who $w > "$O/k_$w.log" 2>&1 & done; wait
for w in slow rushed; do timeout 500 "$G" --headless --fixed-fps 10 --path . --script res://tests/test_dwell_garden.gd -- --record res://sandboxes/grey_cleaner/garden.json --stop clean --who $w --out "$O/$w.json" > "$O/g_$w.log" 2>&1 & done; wait
grep -h -A2 "SCRIPT ERROR" "$O"/*.log | head; grep -q "SCRIPT ERROR" "$O"/*.log && { echo FAILED; exit 1; }; grep -h "^PASS\|^FAIL" "$O"/*.log
[ "$(cat "$O"/k_*.log | grep -c '^ALL PASS')" = 4 ] && grep -q "^PASS D10 slow clean" "$O/g_slow.log" && grep -q "^PASS D10 rushed clean" "$O/g_rushed.log" && echo "ALL PASS" || { echo FAILED; exit 1; }
