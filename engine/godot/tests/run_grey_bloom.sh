#!/bin/bash
# The night the coral trees let go of their eggs (sandboxes/grey_bloom/PASS.md), about two minutes. GODOT=... tests/run_grey_bloom.sh ; GAME=1 adds the visits through the real game (B10 to B12).
set -u
cd "$(dirname "$0")/.."
export G=${GODOT:?set GODOT to the Godot binary}; export O=$(mktemp -d /tmp/grey_bloom.XXXXXX); PY=${PYTHON:-python3}; echo "runs in $O"
T=res://tests/test_grey_bloom_alone.gd
timeout 30 "$G" --headless --path . --script "$T" -- --secs 5 > "$O/load.log" 2>&1; if grep -A2 "SCRIPT ERROR" "$O/load.log"; then exit 1; fi      # does it load at all
{ for s in 1 2 3 4 5 6; do echo "rest_$s --from $s --who rest"; echo "none_$s --from $s --secs 600"; echo "notaste_$s --from $s --taste 0 --secs 600"; echo "nonose_$s --from $s --who rest --nose 0"; echo "full_$s --from $s --hour 359.3 --secs 420"; done
  for s in 1 2 3; do echo "wait_$s --from $s --who wait"; echo "rush_$s --from $s --who rush --secs 460"; echo "rushfish_$s --from $s --who rushfish --secs 420"; echo "long_$s --from $s --who rest --secs 800"; done
  for h in 60 120; do echo "hz${h}_1 --from 1 --who rest --hz $h --secs 100"; done; } \
| xargs -P "$(nproc)" -I{} bash -c 'set -- {}; n=$1; shift; timeout 170 "$G" --headless --path . --script '$T' -- "$@" > "$O/$n.txt" 2>&1'
if [ "${GAME:-0}" = 1 ]; then
  for w in calm rushed; do "$G" --headless --fixed-fps 10 --path . --script res://tests/test_grey_bloom.gd -- --who $w --secs 420 --out "$O/game_$w.json" > "$O/game_$w.log" 2>&1; done      # one after the other: the cost is measured too
fi
timeout 170 "$G" --headless --fixed-fps 30 --path . --script res://tests/test_young_tree.gd -- --family "$O/family.json" > "$O/young.log" 2>&1; grep -E "^(PASS|FAIL) Y" "$O/young.log"; grep -q "^ALL PASS" "$O/young.log" || { echo "the young tree FAILED"; exit 1; }
if grep -h -A2 "SCRIPT ERROR" "$O"/*.txt "$O"/*.log 2>/dev/null | head -6 | grep .; then exit 1; fi
"$PY" tests/bloom_check.py "$O"
