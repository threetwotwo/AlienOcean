#!/bin/bash
# The night in the grey garden (sandboxes/grey_night/PASS.md). GODOT=... tests/run_grey_night.sh ; GAME=1 adds the visits through the real game (N11).
set -u
cd "$(dirname "$0")/.."
export G=${GODOT:?set GODOT to the Godot binary}; export O=$(mktemp -d /tmp/grey_night.XXXXXX); PY=${PYTHON:-python3}; echo "runs in $O"
T=res://tests/test_grey_night_alone.gd
{ for s in 1 2 3 4 5 6; do echo "none_$s --from $s"; echo "rush_$s --from $s --who rush --rush_s 60 --secs 300"; done
  for s in 1 2; do echo "calm_$s --from $s --who calm --secs 160"; echo "nosmell_$s --from $s --smell 0"; done
  for h in 30 60 120; do echo "hz${h}_7 --from 7 --hz $h"; echo "hz${h}_8 --from 8 --hz $h"; done; } \
| xargs -P "$(nproc)" -I{} bash -c 'set -- {}; n=$1; shift; timeout 170 "$G" --headless --path . --script '$T' -- "$@" > "$O/$n.txt" 2>&1'
timeout 60 "$G" --headless --path . --script $T -- --from 3 --secs 200 > "$O/cost_1.txt" 2>&1      # alone, for the time it takes
if [ "${GAME:-0}" = 1 ]; then
  for w in calm rushed; do "$G" --headless --fixed-fps 10 --path . --script res://tests/test_grey_night.gd -- --who $w --secs 260 --out "$O/game_$w.json" > "$O/game_$w.log" 2>&1 & done; wait
fi
if grep -h -A2 "SCRIPT ERROR" "$O"/*.txt "$O"/*.log 2>/dev/null | head -6 | grep .; then exit 1; fi
"$PY" tests/night_check.py "$O"
