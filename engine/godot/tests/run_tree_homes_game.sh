#!/bin/bash
# The homes of the leaning trees in the game itself (sandboxes/grey_tree_homes/PASS.md, T1 to T4): a calm and a rushing visitor, side by side, about a minute and a half. GODOT=... tests/run_tree_homes_game.sh
set -u
cd "$(dirname "$0")/.."
G="${GODOT:?set GODOT to the Godot binary}"; O=$(mktemp -d /tmp/tree_homes_game.XXXXXX); bad=0
for w in calm rushed; do timeout 540 "$G" --headless --fixed-fps 10 --path . --script res://tests/test_tree_homes.gd -- --who $w --secs 200 --out "$O/$w.json" > "$O/$w.log" 2>&1 & done; wait
for w in calm rushed; do grep -E "^PASS|^FAIL|^ms|in the wood at" "$O/$w.log"; grep -q "^ALL PASS" "$O/$w.log" || bad=1; done
[ $bad = 0 ] && echo "ALL PASS" || { echo "FAILED ($O)"; exit 1; }
