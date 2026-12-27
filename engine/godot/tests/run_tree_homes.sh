#!/bin/bash
# Homes in the skin of the leaning trees (sandboxes/grey_tree_homes/PASS.md), by themselves, a few seconds. GODOT=... tests/run_tree_homes.sh
set -u
cd "$(dirname "$0")/.."
O=$(mktemp /tmp/tree_homes.XXXXXX); timeout 120 "${GODOT:?set GODOT to the Godot binary}" --headless --path . --script res://tests/test_tree_homes_alone.gd > "$O" 2>&1
grep -h -A2 "SCRIPT ERROR" "$O" | head; grep "^PASS\|^FAIL" "$O"
grep -q "^ALL PASS" "$O" && ! grep -q "SCRIPT ERROR" "$O" && echo "ALL PASS" || { echo FAILED; exit 1; }
