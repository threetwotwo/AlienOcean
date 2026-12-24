#!/bin/bash
# The clownfish family's evening and the night their eggs hatch (sandboxes/grey_hatch/PASS.md), about a minute. GODOT=... tests/run_grey_hatch.sh ; GAME=1 adds the visits through the real game (E6, E7). E8 = tests/run_grey_family.sh.
set -u
cd "$(dirname "$0")/.."
export G=${GODOT:?set GODOT to the Godot binary}; export O=$(mktemp -d /tmp/grey_hatch.XXXXXX); PY=${PYTHON:-python3}; echo "runs in $O"
T=res://tests/test_grey_hatch_alone.gd
{ for s in 1 2 3 4 5 6; do echo "none_$s --from $s"; echo "still_$s --from $s --who still"; echo "rush_$s --from $s --who rush"; echo "one_$s --from $s --age 1"; echo "seven_$s --from $s --age 7"; done
  for h in 60 120; do echo "hz${h}_1 --from 1 --hz $h"; done; } \
| xargs -P "$(nproc)" -I{} bash -c 'set -- {}; n=$1; shift; timeout 170 "$G" --headless --path . --script '$T' -- "$@" > "$O/$n.txt" 2>&1'
if [ "${GAME:-0}" = 1 ]; then
  for w in calm rushed; do "$G" --headless --fixed-fps 30 --path . --script res://tests/test_grey_hatch.gd -- --who $w --secs 330 --out "$O/game_$w.json" > "$O/game_$w.log" 2>&1; done      # one after the other: the cost is measured too
fi
if grep -h -A2 "SCRIPT ERROR" "$O"/*.txt "$O"/*.log 2>/dev/null | head -6 | grep .; then exit 1; fi
"$PY" tests/hatch_check.py "$O"
