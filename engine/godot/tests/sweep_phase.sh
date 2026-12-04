#!/bin/bash
# usage: tests/sweep_phase.sh <engine/godot dir> <outdir> cases...   (phase sweep: start shifted 0..0.63 m in 9 cm steps)
WT=$1; OUT=$2; shift 2
G=${GODOT:-/home/user/scratch/godot/Godot_v4.7-stable_linux.x86_64}
mkdir -p $OUT; rm -f $OUT/*.log
cd $WT
for c in "$@"; do for r in 20 30 60 120; do for z in 0.00 0.09 0.18 0.27 0.36 0.45 0.54 0.63; do echo "$c $r $z"; done; done; done | xargs -P 4 -L 1 bash -c '
BS_ZOFF=$3 $0 --headless --fixed-fps $2 --path . --script res://tests/test_body_stress.gd -- --tick $2 --only $1 > '$OUT'/$1_$2_$3.log 2>&1' $G
tot=0; bad=0
for c in "$@"; do for r in 20 30 60 120; do
  line="$c @$r:"
  for z in 0.00 0.09 0.18 0.27 0.36 0.45 0.54 0.63; do f=$OUT/${c}_${r}_$z.log
    n=$(grep -c "^FAIL" $f); tot=$((tot+1))
    # a run that compiled nothing or ran no case is not a pass (a parse error printed "0/0 PASS" and counted as clean)
    if grep -qE "M04 body stress tick [0-9]+: [0-9]+/[1-9]" $f && ! grep -q "SCRIPT ERROR" $f; then
      line="$line $n"; if [ "$n" != "0" ]; then bad=$((bad+1)); fi
    else line="$line X"; bad=$((bad+1)); fi
  done; echo "$line"
done; done
echo "runs with a failing case: $bad / $tot"
grep -hE "^\s+J[0-9]+" $OUT/*.log | sed -E 's/ at t=.*//; s/[0-9.]+ (mm|m\/s)/N \1/g; s/sole[LR]/sole/; s/(ankle|knee|foot|toe)[LR]/\1/' | cut -c1-60 | sort | uniq -c | sort -rn | head -12
