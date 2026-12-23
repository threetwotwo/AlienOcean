#!/bin/bash
# A clownfish family (sandboxes/grey_family/PASS.md), about a minute. GODOT=... tests/run_grey_family.sh ; GAME=1 adds the visits through the real game (F7, F8).
set -u
cd "$(dirname "$0")/.."
export G=${GODOT:?set GODOT to the Godot binary}; export O=$(mktemp -d /tmp/grey_family.XXXXXX); PY=${PYTHON:-python3}; echo "runs in $O"
T=res://tests/test_grey_family_alone.gd
timeout 60 "$G" --headless --path . --script "$T" -- --secs 5 > "$O/load.log" 2>&1; if grep -A2 "SCRIPT ERROR" "$O/load.log"; then exit 1; fi      # does it load at all
{ for s in 1 2 3 4 5 6; do echo "none_$s --from $s"; echo "calm_$s --from $s --who calm --secs 260"; echo "rush_$s --from $s --who rush --secs 160"; done
  for h in 60 120; do echo "hz${h}_1 --from 1 --hz $h --who calm --secs 120"; done; } \
| xargs -P "$(nproc)" -I{} bash -c 'set -- {}; n=$1; shift; timeout 170 "$G" --headless --path . --script '$T' -- "$@" > "$O/$n.txt" 2>&1'
if [ "${GAME:-0}" = 1 ]; then
  for w in calm rushed; do "$G" --headless --fixed-fps 30 --path . --script res://tests/test_grey_family.gd -- --who $w --secs 260 --out "$O/game_$w.json" > "$O/game_$w.log" 2>&1; done      # one after the other: the cost is measured too
fi
if grep -h -A2 "SCRIPT ERROR" "$O"/*.txt "$O"/*.log 2>/dev/null | head -6 | grep .; then exit 1; fi
"$PY" tests/family_check.py "$O"
