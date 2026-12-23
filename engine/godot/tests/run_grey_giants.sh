#!/bin/bash
# Who lives in the four giant coral trees (sandboxes/grey_giants/PASS.md), about a minute. GODOT=... tests/run_grey_giants.sh ; GAME=1 adds the visits through the real game (G7, G8).
set -u
cd "$(dirname "$0")/.."
export G=${GODOT:?set GODOT to the Godot binary}; export O=$(mktemp -d /tmp/grey_giants.XXXXXX); PY=${PYTHON:-python3}; echo "runs in $O"
T=res://tests/test_grey_giants_alone.gd
timeout 60 "$G" --headless --path . --script "$T" -- --secs 5 > "$O/load.log" 2>&1; if grep -A2 "SCRIPT ERROR" "$O/load.log"; then exit 1; fi      # does it load at all
{ for s in 1 2 3 4; do echo "none_$s --from $s"; echo "still_$s --from $s --who still --secs 500"; echo "along_$s --from $s --who along --secs 300"; echo "rush_$s --from $s --who rush --secs 160"; done
  for h in 60 120; do echo "hz${h}_1 --from 1 --hz $h --secs 60"; done; } \
| xargs -P "$(nproc)" -I{} bash -c 'set -- {}; n=$1; shift; timeout 170 "$G" --headless --path . --script '$T' -- "$@" > "$O/$n.txt" 2>&1'
if [ "${GAME:-0}" = 1 ]; then
  for w in calm rushed; do "$G" --headless --fixed-fps 10 --path . --script res://tests/test_grey_giants.gd -- --who $w --secs 460 --out "$O/game_$w.json" > "$O/game_$w.log" 2>&1; done      # one after the other: the cost is measured too
fi
if grep -h -A2 "SCRIPT ERROR" "$O"/*.txt "$O"/*.log 2>/dev/null | head -6 | grep .; then exit 1; fi
"$PY" tests/giants_check.py "$O"
