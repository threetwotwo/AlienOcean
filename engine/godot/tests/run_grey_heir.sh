#!/bin/bash
# The clownfish family after its mother is gone (sandboxes/grey_heir/PASS.md), under a minute. GODOT=... tests/run_grey_heir.sh ; GAME=1 adds the visits through the real game on day 1 and day 75 (M7).
set -u
cd "$(dirname "$0")/.."
export G=${GODOT:?set GODOT to the Godot binary}; export O=$(mktemp -d /tmp/grey_heir.XXXXXX); PY=${PYTHON:-python3}; echo "runs in $O"
T=res://tests/test_grey_heir_alone.gd
{ echo "visits --visits 1"
  for s in 1 2 3 4; do for d in -1 1 4 12 30 75; do echo "none_${d}_$s --from $s --day $d"; echo "calm_${d}_$s --from $s --day $d --who calm --secs 260"; done; done
  for h in 60 120; do for d in 1 75; do echo "hz${h}_${d}_1 --from 1 --day $d --who calm --secs 120 --hz $h"; done; done; } \
| xargs -P "$(nproc)" -I{} bash -c 'set -- {}; n=$1; shift; timeout 170 "$G" --headless --path . --script '$T' -- "$@" > "$O/$n.txt" 2>&1'
if [ "${GAME:-0}" = 1 ]; then
  for d in 1 75; do "$G" --headless --fixed-fps 30 --path . --script res://tests/test_grey_family.gd -- --record res://sandboxes/grey_heir/profile.json --gone $d --who calm --secs 260 --out "$O/game_$d.json" > "$O/game_$d.log" 2>&1; done      # one after the other: the cost is measured too
fi
if grep -h -A2 "SCRIPT ERROR" "$O"/*.txt "$O"/*.log 2>/dev/null | head -6 | grep .; then exit 1; fi
"$PY" tests/heir_check.py "$O"
