#!/bin/bash
# Grey days, the old turtle and the shark (sandboxes/grey_days, core/m35_lives/comer.gd), against sandboxes/grey_days/PASS.md round 2. About 2 min on 4 cores.
# Usage: GODOT=/path/to/godot-4.7 tests/run_grey_comers.sh
set -u
cd "$(dirname "$0")/.."
export G=${GODOT:?set GODOT to the Godot binary}; export O=${OUT:-$(mktemp -d /tmp/grey_comers.XXXXXX)}; PY=${PYTHON:-python3}; J=${JOBS:-4}
echo "runs in $O"
timeout 60 "$G" --headless --path . --script res://tests/test_grey_comers.gd -- --secs 1 > "$O/load.txt" 2>&1; if grep -A2 "SCRIPT ERROR" "$O/load.txt" | head -6 | grep .; then exit 1; fi
# the nights are ones when the shark's own luck takes it to this reef
{ for s in 1 2 3 4 5 6 7 8 9 10 11 12; do printf "morn_%02d --from $s --day $((6 + s)) --hour 7 --secs 450\n" $s; done
  while read -r s d; do echo "night_$s --from $s --day $d --hour 18.5 --secs 1000"; echo "move_$s --from $s --day $d --hour 18.5 --secs 1200 --house 0.5"; echo "still_$s --from $s --day $d --hour 18.5 --secs 500 --who still"; echo "rush_$s --from $s --day $d --hour 18.5 --secs 500 --who rush"; echo "room_$s --from $s --day $d --hour 7.3 --secs 260 --room 1"; done <<< "${NIGHTS:-$(printf '1 10\n2 14\n4 11\n6 15')}"
} | xargs -P "$J" -I{} bash -c 'set -- {}; n=$1; shift; timeout 200 "$G" --headless --path . --script res://tests/test_grey_comers.gd -- "$@" > "$O/$n.txt" 2>&1'
if grep -h -A2 "SCRIPT ERROR" "$O"/*.txt | head -6 | grep .; then exit 1; fi
"$PY" tests/comers_check.py "$O"
