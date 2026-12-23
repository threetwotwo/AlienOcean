#!/bin/bash
# The sleeper in the quiet chamber (sandboxes/grey_sleeper/PASS.md), under a minute. GODOT=... tests/run_grey_sleeper.sh ; GAME=1 adds the visits through the real game (Q7 b, Q8, Q10; 2 minutes).
set -u
cd "$(dirname "$0")/.."
export G=${GODOT:?set GODOT to the Godot binary}; export O=$(mktemp -d /tmp/grey_sleeper.XXXXXX); PY=${PYTHON:-python3}; echo "runs in $O"
T=res://tests/test_grey_sleeper_alone.gd
{ for s in 1 2 3 4 5 6; do echo "none_$s --from $s --secs 250"; echo "calm_$s --from $s --who calm"; done
  for s in 1 2; do echo "early_$s --from $s --who early --secs 60"; echo "late_$s --from $s --who late --secs 80"; echo "follow_$s --from $s --who follow --secs 260"; echo "rush_$s --from $s --who rush --secs 40"; done
  for h in 60 120; do echo "hz${h}_1 --who calm --hz $h --secs 120"; done; } \
| xargs -P "$(nproc)" -I{} bash -c 'set -- {}; n=$1; shift; timeout 170 "$G" --headless --path . --script '$T' -- "$@" > "$O/$n.txt" 2>&1'
if [ "${GAME:-0}" = 1 ]; then
  for w in calm rushed; do "$G" --headless --fixed-fps 10 --path . --script res://tests/test_grey_sleeper.gd -- --who $w --secs 220 --out "$O/game_$w.json" > "$O/game_$w.log" 2>&1; done      # one after the other: the cost is measured too
fi
if grep -h -A2 "SCRIPT ERROR" "$O"/*.txt "$O"/*.log 2>/dev/null | head -6 | grep .; then exit 1; fi
"$PY" tests/sleeper_check.py "$O"
