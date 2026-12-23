#!/bin/bash
# The night walk in the First Cave (sandboxes/grey_heap/PASS.md), about two minutes. GODOT=... tests/run_grey_heap.sh ; GAME=1 adds the visits through the real game (H11, H12).
set -u
cd "$(dirname "$0")/.."
export G=${GODOT:?set GODOT to the Godot binary}; export O=$(mktemp -d /tmp/grey_heap.XXXXXX); PY=${PYTHON:-python3}; echo "runs in $O"
T=res://tests/test_grey_heap_alone.gd
timeout 30 "$G" --headless --path . --script "$T" -- --secs 5 > "$O/load.log" 2>&1; if grep -A2 "SCRIPT ERROR" "$O/load.log"; then exit 1; fi      # does it load at all
{ for s in 1 2 3 4 5 6 7 8 9 10 11 12; do echo "none_$s --from $s"; done
  for s in 1 2 3 4 5 6; do echo "notouch_$s --from $s --touch 0 --secs 260"; echo "nonose_$s --from $s --nose 0"; echo "rest_$s --from $s --who rest"; echo "follow_$s --from $s --who follow --secs 300"; done
  for s in 1 2 3; do echo "rush_$s --from $s --who rush --secs 140"; done
  for h in 60 120; do echo "hz${h}_1 --from 1 --hz $h --secs 60"; done; } \
| xargs -P "$(nproc)" -I{} bash -c 'set -- {}; n=$1; shift; timeout 170 "$G" --headless --path . --script '$T' -- "$@" > "$O/$n.txt" 2>&1'
if [ "${GAME:-0}" = 1 ]; then
  for w in calm rushed; do "$G" --headless --fixed-fps 10 --path . --script res://tests/test_grey_heap.gd -- --who $w --secs 240 --out "$O/game_$w.json" > "$O/game_$w.log" 2>&1; done      # one after the other: the cost is measured too
fi
if grep -h -A2 "SCRIPT ERROR" "$O"/*.txt "$O"/*.log 2>/dev/null | head -6 | grep .; then exit 1; fi
"$PY" tests/heap_check.py "$O"
