#!/bin/bash
# Grey dusk (sandboxes/grey_dusk): the animals alone, 17 runs, measured by tests/dusk_check.py against PASS.md. About a minute on 4 cores.
# GAME=1 also plays the level through the game with a calm and a rushed visitor (about 5 minutes more). Usage: GODOT=... tests/run_grey_dusk.sh
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; O=$(mktemp -d /tmp/grey_dusk.XXXXXX); PY=${PYTHON:-python3}; echo "runs in $O"
{ for s in 1 2 3 4 5; do echo "none_$s --seed $s --rays 1"; echo "solo_$s --seed $s --follow 0"; done
  for s in 1 2; do echo "still_$s --seed $s --who still"; echo "calmed_$s --seed $s --who calmed --rays 1"; echo "dawn_$s --seed $s --dawn 1 --rays 1"; done
  echo "half_1 --seed 1 --sky 0.5"; echo "hold_1 --seed 1 --hold 17 --mins 20"; echo "hz30_1 --seed 1 --hz 30"; echo "hz120_1 --seed 1 --hz 120"; } \
| xargs -P "$(nproc)" -I{} bash -c 'set -- {}; n=$1; shift; timeout 170 "'"$G"'" --headless --path . --script res://tests/test_grey_dusk_alone.gd -- "$@" > "'"$O"'/$n.txt" 2>&1'
timeout 60 "$G" --headless --path . --script res://tests/test_grey_dusk_alone.gd -- --seed 4 > "$O/cost.txt" 2>&1      # alone, for the time it takes
if [ "${GAME:-0}" = 1 ]; then
  for w in calm rushed; do "$G" --headless --fixed-fps 10 --path . --script res://tests/test_grey_dusk.gd -- --who $w --secs 330 --out "$O/game_$w.json" > "$O/game_$w.log" 2>&1 & done; wait
fi
if grep -h "SCRIPT ERROR" "$O"/*.txt "$O"/*.log 2>/dev/null; then exit 1; fi
"$PY" tests/dusk_check.py "$O"
