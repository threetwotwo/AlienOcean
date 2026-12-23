#!/bin/bash
# The grotto with flashlight fish (sandboxes/grey_grotto/PASS.md), under a minute. GODOT=... tests/run_grey_grotto.sh ; GAME=1 adds the visits through the real game (L10 b, L11, L12; 3 minutes).
set -u
cd "$(dirname "$0")/.."
export G=${GODOT:?set GODOT to the Godot binary}; export O=$(mktemp -d /tmp/grey_grotto.XXXXXX); PY=${PYTHON:-python3}; echo "runs in $O"
T=res://tests/test_grey_grotto_alone.gd
{ for s in 1 2 3 4 5 6; do echo "none_$s --from $s"; echo "rush_$s --from $s --who rush --secs 80"; echo "still_$s --from $s --who still --secs 210"; echo "warn_$s --from $s --who warn --secs 40"; echo "nocall_$s --from $s --calls 0"; done
  for s in 1 2 3; do echo "blind_$s --from $s --see 0"; echo "again_$s --from $s --who again --secs 70"; for h in 60 120; do echo "hz${h}_$s --from $s --who rush --secs 80 --hz $h"; done; done; } \
| xargs -P "$(nproc)" -I{} bash -c 'set -- {}; n=$1; shift; timeout 170 "$G" --headless --path . --script '$T' -- "$@" > "$O/$n.txt" 2>&1'
timeout 60 "$G" --headless --path . --script $T -- --from 3 > "$O/cost_1.txt" 2>&1      # alone, for the time it takes
if [ "${GAME:-0}" = 1 ]; then
  for w in calm rushed; do "$G" --headless --fixed-fps 10 --path . --script res://tests/test_grey_grotto.gd -- --who $w --secs 200 --out "$O/game_$w.json" > "$O/game_$w.log" 2>&1; done      # one after the other: the cost is measured too
fi
if grep -h -A2 "SCRIPT ERROR" "$O"/*.txt "$O"/*.log 2>/dev/null | head -6 | grep .; then exit 1; fi
"$PY" tests/grotto_check.py "$O"
