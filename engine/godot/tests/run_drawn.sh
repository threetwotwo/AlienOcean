#!/bin/bash
# Drawn-frame checks on the other bodies (Gary 13 Dec: "fixes model agnostic, so nothing breaks when some newer model is
# used"): the body stress suite on the MPFB mesh (AO_GIRL_BODY=mpfb) and on an odd-proportioned body (AO_BODY_ODD=1),
# 60 Hz, each 119/119 and its drawn frames within tests/check_drawn_baseline.json. run_all.sh does the stand-in.
# (2 Jan 2027) and on the girl of the game (AO_GIRL_BODY=girl), who walks, runs and jumps by recordings and has her own
# strokes, hands and boots: until then none of her frames was ever judged (776 steps of a joint over 4 cm or 40 deg).
# 6 to 9 min per body on a 4-core cloud machine, in four parts side by side. exit 0 = green. KEEP=1 keeps the frames.
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}
OUT=${OUT:-/tmp}/drawn
mkdir -p "$OUT"; rc=0
# (19 Dec) AO_GIRL_BODY=mpfb without the GLB quietly skins the stand-in (mannequin.gd falls back): the mpfb60 row would judge
# the wrong body. The GLB is git-ignored and comes from the project files (assets.lock.json)
[ -f assets/girl/route_a/girl_body.glb ] || { echo "FAIL mpfb60: assets/girl/route_a/girl_body.glb missing (python3 tools/fetch_assets.py)"; rc=1; }
[ -f assets/girl/light/girl.glb ] || { echo "FAIL girl60: assets/girl/light/girl.glb missing (python3 tools/fetch_assets.py)"; rc=1; }
run() {   # tag env...
  local tag=$1 i; shift
  rm -rf "$OUT/$tag"; mkdir -p "$OUT/$tag"
  for i in 0 1 2 3; do env BS_SKEL_DUMP="$OUT/$tag" "$@" "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 --shard $i/4 > "$OUT/$tag.$i.txt" 2>&1 & done; wait
  cat "$OUT/$tag".[0-3].txt > "$OUT/$tag.txt"; rm -f "$OUT/$tag".[0-3].txt
}
for tag in ${BODIES:-girl60 mpfb60 odd60}; do
  case $tag in girl60) run $tag AO_GIRL_BODY=girl;; mpfb60) run $tag AO_GIRL_BODY=mpfb;; odd60) run $tag AO_BODY_ODD=1;; esac
  grep "M04 body stress tick" "$OUT/$tag.txt"
  # (the odd body's cases still open on 15 Dec, tests/odd_body_open.txt: grips, bunk elbows and ride releases tuned on
  # one body's lengths; a case not on the list must pass, and a listed one that passes is reported to come off it)
  python3 - "$OUT/$tag.txt" "$tag" <<'PY' || { echo "FAIL body stress $tag"; rc=1; }
import re, sys
txt = open(sys.argv[1]).read()
m = len(re.findall(r"M04 body stress tick \d+: (\d+)/(\d+) PASS", txt)) == 4     # (all four parts came to their end)
fails = set(re.findall(r"^FAIL  (\S+)", txt, re.M))
open_ = set(open("tests/odd_body_open.txt").read().split()) if sys.argv[2] == "odd60" else set()
for c in sorted(fails - open_): print("FAIL %s %s (not on the open list)" % (sys.argv[2], c))
for c in sorted(open_ - fails): print("XPASS %s %s: take it off tests/odd_body_open.txt" % (sys.argv[2], c))
sys.exit(0 if m and not (fails - open_) else 1)
PY
  python3 tests/check_drawn.py "$OUT/$tag" --baseline tests/check_drawn_baseline.json --tag $tag | grep -A5 "^FAIL" | head -40
  python3 tests/check_drawn.py "$OUT/$tag" --baseline tests/check_drawn_baseline.json --tag $tag > /dev/null || { echo "FAIL drawn frames $tag"; rc=1; }
  [ -n "${KEEP:-}" ] || rm -rf "$OUT/$tag"
done
# noweight (2 Jan 2027): what sets a hand or a boot anew does so in one tick, limb_weight.gd off, must FAIL the girl's B91c
# (10.77 s coming off the sand: a hand turned over, 137 deg)
if [ -f assets/girl/light/girl.glb ]; then
  rm -rf "$OUT/fault"
  env BS_SKEL_DUMP="$OUT/fault" AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 --fault noweight --only "B91c" > /dev/null 2>&1
  if python3 tests/check_drawn.py "$OUT/fault" --baseline tests/check_drawn_baseline.json --tag girl60 > /dev/null; then echo "DRAWN PLANTED FAULT noweight NOT CAUGHT"; rc=1; else echo "Drawn planted fault noweight caught"; fi
  rm -rf "$OUT/fault"
fi
# (21 Dec, drawn nightly 2: planted beside reachdrop. With her hips let down ahead of a swinging leg's reach, no harder
# than a fall, carrykick alone is 33 mm, inside the case's debt; reachdrop alone passes the case clean, 17 mm)
# (20 Dec) the vault's fall let go in one tick as she stops from a walk (carrykick: a change of its footholds or of the
# walk's weight eased out in 0.05 s whatever its size) must FAIL the odd body's B40 (6.72 s: the knees 67 mm)
rm -rf "$OUT/fault"
env BS_SKEL_DUMP="$OUT/fault" AO_BODY_ODD=1 "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 --fault carrykick+reachdrop --only B40 > /dev/null 2>&1
if python3 tests/check_drawn.py "$OUT/fault" --baseline tests/check_drawn_baseline.json --tag odd60 > /dev/null; then echo "DRAWN PLANTED FAULT carrykick NOT CAUGHT"; rc=1; else echo "Drawn planted fault carrykick caught"; fi
rm -rf "$OUT/fault"
# (21 Dec, drawn nightly 2) on the measured body. heelghost: a swinging foot's ankle set for the pitch the placer plans,
# whatever the ankle's range let the foot be drawn with, must FAIL B4 (5.32 s: a backward step lands, the knee 82 mm).
# reachdrop: the pelvis taken down the tick a swinging leg runs out of reach, where the walk has no vault, must FAIL
# B34 (3.50 s walking down the shore: the pelvis 46 mm in a tick, a knee 55)
if [ -f assets/girl/route_a/girl_body.glb ]; then
  # (heelghost is planted beside holdlead: the leg's hold solved where it holds the ankle takes 13 mm of its 82, to inside
  # B4's debt; holdlead alone is inside it too, 48 mm)
  # (drawn nightly 3) lvlglobal: a planted foot rolling by the level taken at the OTHER foot's lift-off must FAIL B15 (2.83 s
  # walking up to the 60 deg ramp: the foot she stands on loses its roll as the other leaves the ground for the first step
  # that is not a level one, the swings are cut to 0.15 s and the knee reverses 8 times in half a second, D3)
  for fc in "heelghost+holdlead:B4 sprint" "reachdrop+lvlglobal:B34 hits" "lvlglobal:B15 ramp"; do
    f=${fc%%:*}; c=${fc#*:}
    rm -rf "$OUT/fault"
    env BS_SKEL_DUMP="$OUT/fault" AO_GIRL_BODY=mpfb "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 --fault $f --only "$c" > /dev/null 2>&1
    if python3 tests/check_drawn.py "$OUT/fault" --baseline tests/check_drawn_baseline.json --tag mpfb60 > /dev/null; then echo "DRAWN PLANTED FAULT $f NOT CAUGHT"; rc=1; else echo "Drawn planted fault $f caught"; fi
    rm -rf "$OUT/fault"
  done
fi
# handkick: a reflex's hand at full speed from its first tick (the weight's rate capped, its gain of rate not) must FAIL
# the odd body's B29 (8.53 s in the cave mouth: fingers 27-36 mm)
# (2 Jan 2027: beside noweight; since a hand has weight, limb_weight.gd takes up such a start. noweight alone passes here)
rm -rf "$OUT/fault"
env BS_SKEL_DUMP="$OUT/fault" AO_BODY_ODD=1 "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 --fault handkick+noweight --only "B29 cave" > /dev/null 2>&1
if python3 tests/check_drawn.py "$OUT/fault" --baseline tests/check_drawn_baseline.json --tag odd60 > /dev/null; then echo "DRAWN PLANTED FAULT handkick NOT CAUGHT"; rc=1; else echo "Drawn planted fault handkick caught"; fi
rm -rf "$OUT/fault"
# standroll: the pre-swing roll's clock running while she stands on staggered feet must FAIL the odd body's B81 (12.07 s,
# setting off at a run: the first foot rolls 57 deg in two ticks, a knee 59 mm). hipstd: the run's stance look ahead
# bringing her hip up to 0.726 m at take-off, one body's standing hip, must FAIL it too (18.13 s: the stance knee 48 mm)
for f in standroll+lvlglobal hipstd+lvlglobal; do   # (beside lvlglobal: run_all.sh, 26 Dec)
  rm -rf "$OUT/fault"
  env BS_SKEL_DUMP="$OUT/fault" AO_BODY_ODD=1 "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 --fault $f --only "B81 posture" > /dev/null 2>&1
  if python3 tests/check_drawn.py "$OUT/fault" --baseline tests/check_drawn_baseline.json --tag odd60 > /dev/null; then echo "DRAWN PLANTED FAULT $f NOT CAUGHT"; rc=1; else echo "Drawn planted fault $f caught"; fi
  rm -rf "$OUT/fault"
done
# swingsnap: a held hand's upper-arm swing going after what is asked at full speed from the first tick, either way, must
# FAIL the odd body's B90 (5.77-5.98 s reaching for the rock wall: the elbow 9 reversals within half a second, D3)
rm -rf "$OUT/fault"
env BS_SKEL_DUMP="$OUT/fault" AO_BODY_ODD=1 "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 --fault swingsnap --only "B90 reflex" > /dev/null 2>&1
if python3 tests/check_drawn.py "$OUT/fault" --baseline tests/check_drawn_baseline.json --tag odd60 > /dev/null; then echo "DRAWN PLANTED FAULT swingsnap NOT CAUGHT"; rc=1; else echo "Drawn planted fault swingsnap caught"; fi
rm -rf "$OUT/fault"
# lvlglobal on the odd body: B37 at the foot of the stairs (1.83 s: the knee 7 reversals in half a second, D3)
rm -rf "$OUT/fault"
env BS_SKEL_DUMP="$OUT/fault" AO_BODY_ODD=1 "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 --fault lvlglobal --only "B37 stairs" > /dev/null 2>&1
if python3 tests/check_drawn.py "$OUT/fault" --baseline tests/check_drawn_baseline.json --tag odd60 > /dev/null; then echo "DRAWN PLANTED FAULT lvlglobal (odd) NOT CAUGHT"; rc=1; else echo "Drawn planted fault lvlglobal (odd) caught"; fi
rm -rf "$OUT/fault"
# airpivot on the odd body: a foot in the air held for its flat spot, what is left of the planted pivot on top, must FAIL
# B39 (1.48 s running off the 50 cm ledge: the calf 53 mm in the take-off tick, D1)
rm -rf "$OUT/fault"
env BS_SKEL_DUMP="$OUT/fault" AO_BODY_ODD=1 "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 --fault airpivot --only "B39 sprint" > /dev/null 2>&1
if python3 tests/check_drawn.py "$OUT/fault" --baseline tests/check_drawn_baseline.json --tag odd60 > /dev/null; then echo "DRAWN PLANTED FAULT airpivot NOT CAUGHT"; rc=1; else echo "Drawn planted fault airpivot caught"; fi
rm -rf "$OUT/fault"
echo "== DRAWN result: $([ $rc = 0 ] && echo ALL GREEN || echo FAILURES)"
exit $rc
