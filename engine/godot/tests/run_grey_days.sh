#!/bin/bash
# Grey days (sandboxes/grey_days, core/m37_days): four lives through a month, then the grouper and the moray through whole days in the grey garden,
# measured against both PASS.md files. About 4 min on 4 cores. Usage: GODOT=/path/to/godot-4.7 tests/run_grey_days.sh   (GAME=1: also a visit through the real game)
set -u
cd "$(dirname "$0")/.."
export G=${GODOT:?set GODOT to the Godot binary}; export O=${OUT:-$(mktemp -d /tmp/grey_days.XXXXXX)}; PY=${PYTHON:-python3}; J=${JOBS:-4}
echo "runs in $O"
timeout 170 "$G" --headless --path . --script res://tests/test_days.gd > "$O/life.txt" 2>&1; rc=$?; grep -h "PASS\|FAIL" "$O/life.txt"
{ for s in 1 2 3 4 5 6; do echo "day_$s --from $s --day $((6 + s * 2)) --hour 5 --secs 2500"; done
  for s in 1 2 3 4 5 6 7 8; do echo "trust_$s --from $s --her 0.85 --who come --hour 7.5 --secs 260"; echo "scared_$s --from $s --her 0.0 --who come --hour 7.5 --secs 120"; done
  for s in 1 2 3 4; do echo "move_$s --from $s --hour 4.5 --secs 1900 --unsafe 1"; done; for s in 1 2; do echo "back_$s --from $s --her 0.85 --who come --hour 7.5 --secs 200 --keep 1"; done
} | xargs -P "$J" -I{} bash -c 'set -- {}; n=$1; shift; timeout 280 "$G" --headless --path . --script res://tests/test_grey_days_alone.gd -- "$@" > "$O/$n.txt" 2>&1'
if grep -h -A2 "SCRIPT ERROR" "$O"/*.txt | head -6 | grep .; then exit 1; fi
"$PY" tests/days_check.py "$O" || rc=1
if [ "${GAME:-0}" = 1 ]; then
  timeout 500 "$G" --headless --fixed-fps 10 --path . --script res://tests/test_grey_days.gd -- --who calm --secs 240 --out "$O/game.json" > "$O/game.log" 2>&1
  if grep -h -m 3 -A2 "SCRIPT ERROR" "$O/game.log"; then rc=1; fi
  grep -h "GREY GARDEN" "$O/game.log"
fi
exit $rc
