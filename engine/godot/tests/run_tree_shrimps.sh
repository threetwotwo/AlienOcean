#!/bin/bash
# The harlequin pair under the leaning trees (sandboxes/grey_tree_homes/PASS.md): by itself (S1 to S5), then a calm and a rushing visitor in the level (T1 to T4), side by side, about 3 minutes. GODOT=... tests/run_tree_shrimps.sh
set -u
cd "$(dirname "$0")/.."
G="${GODOT:?set GODOT to the Godot binary}"; O=$(mktemp -d /tmp/tree_homes_game.XXXXXX); bad=0
timeout 200 "$G" --headless --path . --script res://tests/test_tree_duo_alone.gd > "$O/alone.log" 2>&1      # (by itself first: T4 times the two visits, and a third beside them made it .05 ms slower)
for w in calm rushed; do timeout 540 "$G" --headless --fixed-fps 10 --path . --script res://tests/test_tree_homes.gd -- --who $w --secs 140 --out "$O/$w.json" > "$O/$w.log" 2>&1 & done; wait
for w in alone calm rushed; do grep -E "^PASS|^FAIL|^ms|in the wood at" "$O/$w.log"; grep -q "^ALL PASS" "$O/$w.log" || bad=1; done
[ $bad = 0 ] && echo "ALL PASS" || { echo "FAILED ($O)"; exit 1; }
