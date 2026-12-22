#!/bin/bash
# Grey lives (sandboxes/grey_lives): the animals of core/m35_lives on their own, with a calm and with a rushing visitor, many seeds,
# measured against PASS.md. About 3 min on 4 cores. Usage: GODOT=/path/to/godot-4.7 tests/run_grey_lives.sh   (GAME=1: also the two
# visits through the real game, about 4 min more). The runs go to a new folder every time (printed), or to OUT if set (an empty one).
set -u
cd "$(dirname "$0")/.."
export G=${GODOT:?set GODOT to the Godot binary}; export O=${OUT:-$(mktemp -d /tmp/grey_lives.XXXXXX)}; PY=${PYTHON:-python3}; J=${JOBS:-4}
echo "runs in $O"
{ for s in 1 2 3 4 5 6; do echo "calm_$s --who calm --from $s --secs 300"; echo "off_$s --who calm --from $s --secs 300 --stage 0"; echo "none_$s --who none --from $s --secs 420"; done
  for s in $(seq 101 124); do echo "ask_$s --who none --from $s --secs 420"; done      # one seed each, for L1: the runs above share seeds, so their answers are partly the same answer
  for s in 1 2 3 4 5 6 7 8; do echo "table_$s --who calm --star ray --from $s --secs 300"; done      # the ray's table: the visitor stays with the ray
  for s in 1 2; do echo "trush_$s --who rush --star ray --from $s --secs 60"; done; for s in 1 2 3 4; do echo "stir_$s --who stir --from $s --secs 60"; done
  for s in 1 2; do echo "rush_$s --who rush --from $s --secs 60"; done
  for s in 7 8 9; do echo "hz60_$s --who none --from $s --secs 300 --hz 60"; done; for s in 7 8; do echo "hz120_$s --who none --from $s --secs 300 --hz 120"; done
} | xargs -P "$J" -I{} bash -c 'set -- {}; n=$1; shift; timeout 170 "$G" --headless --path . --script res://tests/test_grey_lives_alone.gd -- --seeds 1 "$@" > "$O/$n.txt" 2>&1'
timeout 60 "$G" --headless --path . --script res://tests/test_lives_senses.gd > "$O/senses.txt" 2>&1
timeout 60 "$G" --headless --path . --script res://tests/test_grey_lives_alone.gd -- --seeds 1 --secs 120 > "$O/cost.txt" 2>&1
if grep -h -A2 "SCRIPT ERROR" "$O"/*.txt | head -6 | grep .; then exit 1; fi
"$PY" tests/lives_check.py "$O"; rc=$?
if [ "${GAME:-0}" = 1 ]; then
  for w in "calm 240" "rushed 60"; do set -- $w
    timeout 400 "$G" --headless --fixed-fps 10 --path . --script res://tests/test_grey_lives.gd -- --who $1 --secs $2 --out "$O/game_$1.json" > "$O/game_$1.log" 2>&1 &
  done; wait
  if grep -h "SCRIPT ERROR" "$O"/game_*.log; then rc=1; fi
  grep -h "GREY GARDEN" "$O"/game_*.log
fi
exit $rc
