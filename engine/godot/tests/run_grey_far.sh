#!/bin/bash
# Life everywhere in groups (sandboxes/grey_far/PASS.md), about a minute. GODOT=... tests/run_grey_far.sh ; GAME=1 adds a swim along the lane through the real game.
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; O=$(mktemp -d /tmp/grey_far.XXXXXX); echo "runs in $O"
timeout 60 "$G" --headless --path . --check-only --script res://adapters/godot/far_life.gd > "$O/load.log" 2>&1; if grep -A2 "SCRIPT ERROR" "$O/load.log"; then exit 1; fi      # does it load at all
timeout 170 "$G" --headless --fixed-fps 60 --path . --script res://tests/test_grey_far_alone.gd > "$O/alone.txt" 2>&1; grep -h "^PASS\|^FAIL\|SCRIPT ERROR\|FAILED\|^ALL" "$O/alone.txt"
grep -q "^ALL PASS" "$O/alone.txt" || exit 1
if [ "${GAME:-0}" = 1 ]; then
  "$G" --headless --fixed-fps 30 --path . --script res://tests/test_grey_far.gd -- --who calm --secs 90 --out "$O/game.json" > "$O/game.log" 2>&1
  if grep -A2 "SCRIPT ERROR" "$O/game.log"; then exit 1; fi; python3 -c "import json,sys; d=json.load(open('$O/game.json')); print('game:', d.get('marks'), d.get('tick_ms'))"
fi
