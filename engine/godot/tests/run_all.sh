#!/bin/bash
# Gameplay modules: every headless test, at 30/60/120 fps where it applies, planted faults must fail, rates must agree.
# Usage: GODOT=/path/to/godot-4.7 tests/run_all.sh [monkey_runs] [monkey_secs]     exit 0 = all green
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}
OUT=${OUT:-/tmp}
# one stuck test must cost minutes, not the whole run (23 Dec night: test_reef_fine_pick lacked its reef library, errored every
# frame and never quit; run_all sat 3 h until nightly.sh's suite limit). Every Godot run here gets AO_TEST_TIMEOUT s (default
# 1500; the longest test, the bubbles module, takes ~13 min on the cloud), then prints "FAIL <script> TIMED OUT" and exits 124.
# The hung tests are listed again at the end. AO_TEST_TIMEOUT=0 turns it off.
if [ "${AO_TEST_TIMEOUT:-1500}" != 0 ]; then
  mkdir -p "$OUT"; HUNG="$OUT/hung_tests.txt"; : > "$HUNG"
  GW="$OUT/godot_with_limit.sh"
  cat > "$GW" <<WRAP
#!/bin/bash
timeout -k 30 ${AO_TEST_TIMEOUT:-1500} "$G" "\$@"; st=\$?
if [ \$st = 124 ] || [ \$st = 137 ]; then
  s=\$(printf '%s\\n' "\$@" | grep -m1 'res://' || echo "\$*")
  echo "FAIL \$s TIMED OUT after ${AO_TEST_TIMEOUT:-1500} s (hung)"; echo "\$s \$*" >> "$HUNG"; exit 124
fi
exit \$st
WRAP
  chmod +x "$GW"; G="$GW"; export GODOT="$GW"
fi
rc=0
echo "== M01 input"
"$G" --headless --fixed-fps 60 --path . --script res://tests/test_input.gd 2>&1 | grep -E "FAIL|M01" || true
"$G" --headless --fixed-fps 60 --path . --script res://tests/test_input.gd >/dev/null 2>&1 || rc=1
echo "== Thalassa port checks (golden traces from the v20.19 JS)"
"$G" --headless --path . --script res://tests/test_golden_input.gd 2>&1 | grep -E "PASS|FAIL"; "$G" --headless --path . --script res://tests/test_golden_input.gd >/dev/null 2>&1 || rc=1
"$G" --headless --path . --script res://tests/test_golden_swimmer.gd 2>&1 | grep -E "PASS|FAIL|M02"; "$G" --headless --path . --script res://tests/test_golden_swimmer.gd >/dev/null 2>&1 || rc=1
"$G" --headless --path . --script res://tests/test_golden_camera.gd 2>&1 | grep -E "PASS|FAIL"; "$G" --headless --path . --script res://tests/test_golden_camera.gd >/dev/null 2>&1 || rc=1
"$G" --headless --path . --script res://tests/test_golden_body.gd 2>&1 | grep -E "PASS|FAIL"; "$G" --headless --path . --script res://tests/test_golden_body.gd >/dev/null 2>&1 || rc=1
"$G" --headless --path . --script res://tests/test_golden_brain.gd 2>&1 | grep -E "FAIL|M04 brain"; "$G" --headless --path . --script res://tests/test_golden_brain.gd >/dev/null 2>&1 || rc=1
"$G" --headless --path . --script res://tests/test_golden_brain.gd -- --fault >/dev/null 2>&1 && { echo "BRAIN PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Brain planted fault caught"
echo "== M09 small sub: steering against Thalassa's own trace, then a child boards, drives and leaves it"
"$G" --headless --path . --script res://tests/test_golden_sub.gd > "$OUT/golden_sub.txt" 2>&1 || rc=1; grep -E "PASS|FAIL" "$OUT/golden_sub.txt"
"$G" --headless --path . --script res://tests/test_golden_sub.gd -- --fault >/dev/null 2>&1 && { echo "SUB STEERING PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Sub steering planted fault caught"
"$G" --headless --fixed-fps 60 --path . --script res://tests/test_sub_play.gd > "$OUT/sub_play.txt" 2>&1 || rc=1; grep -E "FAIL|SUB PLAY|SCRIPT ERROR" "$OUT/sub_play.txt"
"$G" --headless --fixed-fps 60 --path . --script res://tests/test_sub_play.gd -- --only "at 9" --fault ghost >/dev/null 2>&1 && { echo "SUB GHOST PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Sub ghost planted fault caught"
"$G" --headless --fixed-fps 60 --path . --script res://tests/test_sub_play.gd -- --only "below, drifting 0.0" --fault jump >/dev/null 2>&1 && { echo "SUB JUMP PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Sub jump planted fault caught"
"$G" --headless --fixed-fps 60 --path . --script res://tests/test_ship_thrift.gd > "$OUT/ship_thrift.txt" 2>&1 || rc=1; grep -E "PASS|FAIL|SCRIPT ERROR" "$OUT/ship_thrift.txt"
"$G" --headless --fixed-fps 60 --path . --script res://tests/test_ship_thrift.gd -- --fault deaf >/dev/null 2>&1 && { echo "SHIP THRIFT PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Ship thrift planted fault caught"
"$G" --headless --fixed-fps 60 --path . --script res://tests/test_ship_scars.gd > "$OUT/ship_scars.txt" 2>&1 || rc=1; grep -E "PASS|FAIL|SCRIPT ERROR" "$OUT/ship_scars.txt"
for f in beside forgets; do "$G" --headless --fixed-fps 60 --path . --script res://tests/test_ship_scars.gd -- --fault $f >/dev/null 2>&1 && { echo "SHIP SCARS PLANTED FAULT $f NOT CAUGHT"; rc=1; } || echo "Ship scars planted fault $f caught"; done
"$G" --headless --path . --script res://tests/test_sub_model.gd > "$OUT/sub_model.txt" 2>&1 || rc=1; grep -E "PASS|FAIL|SKIP" "$OUT/sub_model.txt"
if [ -f assets/vessel/small_sub_0.glb ]; then for f in door hands sofa; do "$G" --headless --path . --script res://tests/test_sub_model.gd -- --fault $f >/dev/null 2>&1 && { echo "SUB MODEL PLANTED FAULT $f NOT CAUGHT"; rc=1; } || echo "Sub model planted fault $f caught"; done; fi
"$G" --headless --path . --script res://tests/test_ship_body.gd > "$OUT/ship_body.txt" 2>&1 || rc=1; grep -E "PASS|FAIL|SKIP" "$OUT/ship_body.txt"
for f in "late lamps" "stiff engines" "wrong rudder"; do "$G" --headless --path . --script res://tests/test_ship_body.gd -- --fault "$f" >/dev/null 2>&1 && { echo "SHIP BODY PLANTED FAULT $f NOT CAUGHT"; rc=1; } || echo "Ship body planted fault $f caught"; done
echo "== M38 mechanisms (hinges, slides, pistons; ported from Thalassa)"
"$G" --headless --path . --script res://tests/test_mechanism.gd 2>&1 | grep -E "FAIL|MECHANISM"; "$G" --headless --path . --script res://tests/test_mechanism.gd >/dev/null 2>&1 || rc=1
for f in rod snap; do "$G" --headless --path . --script res://tests/test_mechanism.gd -- --fault $f >/dev/null 2>&1 && { echo "MECHANISM PLANTED FAULT $f NOT CAUGHT"; rc=1; } || echo "Mechanism planted fault $f caught"; done
echo "== M39 companion flight (Atlas beside her; ported from Thalassa)"
"$G" --headless --path . --script res://tests/test_companion_flight.gd 2>&1 | grep -E "FAIL"; "$G" --headless --path . --script res://tests/test_companion_flight.gd >/dev/null 2>&1 || rc=1
for f in through jump asleep ship forgets straight front; do "$G" --headless --path . --script res://tests/test_companion_flight.gd -- --fault $f >/dev/null 2>&1 && { echo "COMPANION PLANTED FAULT $f NOT CAUGHT"; rc=1; } || echo "Companion planted fault $f caught"; done
"$G" --headless --path . --script res://tests/test_atlas_perch.gd > "$OUT/atlas_perch.txt" 2>&1 || rc=1; grep -E "FAIL|ATLAS PERCH|SCRIPT ERROR" "$OUT/atlas_perch.txt"
for f in drops hangs blind stiff loose; do "$G" --headless --path . --script res://tests/test_atlas_perch.gd -- --fault $f >/dev/null 2>&1 && { echo "ATLAS PERCH PLANTED FAULT $f NOT CAUGHT"; rc=1; } || echo "Atlas perch planted fault $f caught"; done
echo "== Atlas's moving parts (blades and folding arms, against the poses he was designed in)"
"$G" --headless --path . --script res://tests/test_atlas_rig.gd 2>&1 | grep -E "FAIL"; "$G" --headless --path . --script res://tests/test_atlas_rig.gd >/dev/null 2>&1 || rc=1
for f in swing order mood tuck; do "$G" --headless --path . --script res://tests/test_atlas_rig.gd -- --fault $f >/dev/null 2>&1 && { echo "ATLAS RIG PLANTED FAULT $f NOT CAUGHT"; rc=1; } || echo "Atlas rig planted fault $f caught"; done
"$G" --headless --path . --script res://tests/test_atlas_mind.gd 2>&1 | grep -E "FAIL"; "$G" --headless --path . --script res://tests/test_atlas_mind.gd >/dev/null 2>&1 || rc=1
for f in stays greedy deaf mute; do "$G" --headless --path . --script res://tests/test_atlas_mind.gd -- --fault $f >/dev/null 2>&1 && { echo "ATLAS MIND PLANTED FAULT $f NOT CAUGHT"; rc=1; } || echo "Atlas mind planted fault $f caught"; done
echo "== Random swimmer views (tests/roam_check.py on planted frames)"
python3 tests/test_roam_check.py || rc=1
echo "== GI light field (look)"
"$G" --headless --path . --script res://tests/test_gi_light_field.gd 2>&1 | grep -E "PASS|FAIL"; "$G" --headless --path . --script res://tests/test_gi_light_field.gd >/dev/null 2>&1 || rc=1
"$G" --headless --path . --script res://tests/test_gi_light_field.gd -- --fault >/dev/null 2>&1 && { echo "GI PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "GI planted fault caught"
echo "== Bathymetry (the reef drop-off's stress-test world)"
"$G" --headless --path . --script res://tests/test_bathymetry.gd 2>&1 | grep -E "FAIL|BATHYMETRY"; "$G" --headless --path . --script res://tests/test_bathymetry.gd >/dev/null 2>&1 || rc=1
"$G" --headless --path . --script res://tests/test_bathymetry.gd -- --fault >/dev/null 2>&1 && { echo "BATHYMETRY PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Bathymetry planted fault caught"
"$G" --headless --path . --script res://tests/test_eye_water.gd 2>&1 | grep -E "FAIL|EYE WATER"; "$G" --headless --path . --script res://tests/test_eye_water.gd >/dev/null 2>&1 || rc=1
"$G" --headless --path . --script res://tests/test_eye_water.gd -- --fault >/dev/null 2>&1 && { echo "EYE WATER PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Eye water planted fault caught"
echo "== Overcast (look)"
"$G" --headless --path . --script res://tests/test_sky_derivatives.gd 2>&1 | grep -E "PASS|FAIL"; "$G" --headless --path . --script res://tests/test_sky_derivatives.gd >/dev/null 2>&1 || rc=1
for f in branch early; do "$G" --headless --path . --script res://tests/test_sky_derivatives.gd -- --fault $f >/dev/null 2>&1 && { echo "SKY DERIVATIVES PLANTED FAULT $f NOT CAUGHT"; rc=1; } || echo "Sky derivatives planted fault $f caught"; done
"$G" --headless --path . --script res://tests/test_overcast.gd 2>&1 | grep -E "PASS|FAIL"; "$G" --headless --path . --script res://tests/test_overcast.gd >/dev/null 2>&1 || rc=1
"$G" --headless --path . --script res://tests/test_overcast.gd -- --fault >/dev/null 2>&1 && { echo "OVERCAST PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Overcast planted fault caught"
"$G" --headless --path . --script res://tests/test_storm_overcast.gd 2>&1 | grep -E "PASS|FAIL"; "$G" --headless --path . --script res://tests/test_storm_overcast.gd >/dev/null 2>&1 || rc=1
"$G" --headless --path . --script res://tests/test_foam_life.gd 2>&1 | grep -E "PASS|FAIL"; "$G" --headless --path . --script res://tests/test_foam_life.gd >/dev/null 2>&1 || rc=1
"$G" --headless --path . --script res://tests/test_storm_waves.gd 2>&1 | grep -E "PASS|FAIL"; "$G" --headless --path . --script res://tests/test_storm_waves.gd >/dev/null 2>&1 || rc=1
echo "== The sunny lagoon's finish (key frame lead)"
"$G" --headless --path . --script res://tests/test_lagoon_finish.gd 2>&1 | grep -E "PASS|FAIL"; "$G" --headless --path . --script res://tests/test_lagoon_finish.gd >/dev/null 2>&1 || rc=1
"$G" --headless --path . --script res://tests/test_lagoon_finish.gd -- --fault >/dev/null 2>&1 && { echo "LAGOON FINISH PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Lagoon finish planted fault caught"
echo "== Image quality (look: soft shadows, temporal upscaler)"
"$G" --headless --path . --script res://tests/test_image_quality.gd 2>&1 | grep -E "PASS|FAIL"; "$G" --headless --path . --script res://tests/test_image_quality.gd >/dev/null 2>&1 || rc=1
"$G" --headless --path . --script res://tests/test_image_quality.gd -- --fault >/dev/null 2>&1 && { echo "IMAGE QUALITY PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Image quality planted fault caught"
echo "== v8 default (18 Dec: lagoon_v8 + reef cells unless AO_DRESS / AO_REEF_DIR=off)"
"$G" --headless --path . --script res://tests/test_v8_default.gd 2>&1 | grep -E "PASS|FAIL"; "$G" --headless --path . --script res://tests/test_v8_default.gd >/dev/null 2>&1 || rc=1
"$G" --headless --path . --script res://tests/test_v8_default.gd -- --fault >/dev/null 2>&1 && { echo "V8 DEFAULT PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "V8 default planted fault caught"
echo "== Style default (Gary 18 Dec: style A unless AO_STYLE=off)"
env -u AO_STYLE "$G" --headless --path . --script res://tests/test_ao_style_default.gd 2>&1 | grep -E "PASS|FAIL"; env -u AO_STYLE "$G" --headless --path . --script res://tests/test_ao_style_default.gd >/dev/null 2>&1 || rc=1
"$G" --headless --path . --script res://tests/test_ao_style_default.gd -- --fault >/dev/null 2>&1 && { echo "STYLE DEFAULT PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Style default planted fault caught"
"$G" --headless --path . --script res://tests/test_ao_style_default.gd -- --fault2 >/dev/null 2>&1 && { echo "SECOND AO_STYLE READER NOT CAUGHT"; rc=1; } || echo "Second AO_STYLE reader planted fault caught"
echo "== Marine snow drift"
"$G" --headless --path . --script res://tests/test_marine_snow.gd 2>&1 | grep -E "PASS|FAIL"; "$G" --headless --path . --script res://tests/test_marine_snow.gd >/dev/null 2>&1 || rc=1
"$G" --headless --path . --script res://tests/test_marine_snow.gd -- --fault >/dev/null 2>&1 && { echo "MARINE SNOW PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Marine snow planted fault caught"
echo "== M29 buoyancy"
for r in 30 60 120; do
  "$G" --headless --fixed-fps $r --path . --script res://tests/test_buoyancy.gd -- --rate $r --out "$OUT/m29_$r.json" 2>&1 | grep -E "FAIL|M29" || true
  python3 -c "import json,sys; d=json.load(open('$OUT/m29_$r.json')); sys.exit(0 if all(x['ok'] for x in d['results']) else 1)" || rc=1
done
"$G" --headless --fixed-fps 60 --path . --script res://tests/test_buoyancy.gd -- --rate 60 --fault --out "$OUT/m29_fault.json" >/dev/null 2>&1
python3 -c "import json,sys; d=json.load(open('$OUT/m29_fault.json')); sys.exit(0 if not all(x['ok'] for x in d['results']) else 1)" && echo "M29 planted fault caught" || { echo "M29 PLANTED FAULT NOT CAUGHT"; rc=1; }
python3 tests/compare_rates.py "$OUT" m29 || rc=1
echo "== M02 motor + M23 harness"
OUT="$OUT" bash tests/run_motor.sh "${1:-4}" "${2:-300}" | grep -vE "^PASS" || rc=1
[ "${PIPESTATUS[0]}" = "0" ] || rc=1
echo "== M03 camera in narrow places (hallways, sea fans: it comes close behind her, softly; planted fault: the camera before)"
reef=$("$G" --headless --fixed-fps 60 --path . --script res://tests/test_camera_reef.gd 2>&1 | grep -E "FAIL|M03"); echo "$reef"; echo "$reef" | grep -q "13/13 PASS" || rc=1
"$G" --headless --fixed-fps 60 --path . --script res://tests/test_camera_reef.gd -- --fault 2>&1 | grep -E "M03" | grep -q "13/13 PASS" && { echo "FAIL  planted fault not caught"; rc=1; }
echo "== M03 camera"
for r in 30 60 120; do
  "$G" --headless --fixed-fps $r --path . --script res://tests/test_camera.gd -- --rate $r --monkey "${1:-4}" --monkey-secs "${2:-300}" --out "$OUT/m03_$r.json" 2>&1 | grep -E "FAIL|M03" || true
  python3 -c "import json,sys; d=json.load(open('$OUT/m03_$r.json')); sys.exit(0 if all(x['ok'] for x in d['results']) else 1)" || rc=1
done
"$G" --headless --fixed-fps 60 --path . --script res://tests/test_camera.gd -- --rate 60 --fault --only C2 --out "$OUT/m03_fault.json" >/dev/null 2>&1
python3 -c "import json,sys; d=json.load(open('$OUT/m03_fault.json')); sys.exit(0 if not all(x['ok'] for x in d['results']) else 1)" && echo "M03 planted fault caught" || { echo "M03 PLANTED FAULT NOT CAUGHT"; rc=1; }
python3 tests/compare_rates.py "$OUT" m03 || rc=1
echo "== M04 body stress (every limb, every frame; KNOWN open cases listed in the test)"
rm -rf "$OUT/m04_skel_60"
BS_SKEL_DUMP="$OUT/m04_skel_60" "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 > "$OUT/m04_60.txt" 2>&1 || rc=1
grep -E "^(FAIL|XPASS)|^ +J[0-9]|M04 body stress tick" "$OUT/m04_60.txt"
# D1-D4 (Gary 13 Dec: the checks missed stair limb snaps, the dolphin head teleport, jitter, backward elbows): the same run's
# DRAWN frames, judged as a viewer sees them (tests/check_drawn.py); open faults are a ratchet baseline (no case may get
# worse or grow a new kind). Planted: a knee step, a head teleport, an arm frame flip, a jittering hand, a hand rolled
# 180 deg (in a dump), and the rig's forearm stop switched off (--fault forearm, in the game) must each FAIL
python3 tests/check_drawn.py "$OUT/m04_skel_60" --baseline tests/check_drawn_baseline.json --tag standin60 | grep -E "^FAIL|^    D" | head -20
python3 tests/check_drawn.py "$OUT/m04_skel_60" --baseline tests/check_drawn_baseline.json --tag standin60 > /dev/null || { echo "M04 DRAWN FRAMES FAILED"; rc=1; }
for f in snap head flip jitter twist; do
  if python3 tests/check_drawn.py "$OUT/m04_skel_60/B24_60.skel.json" --fault $f > /dev/null; then echo "M04 DRAWN PLANTED FAULT $f NOT CAUGHT"; rc=1; else echo "M04 drawn planted fault $f caught"; fi
done
rm -rf "$OUT/m04_skel_fault"
BS_SKEL_DUMP="$OUT/m04_skel_fault" "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 --fault forearm --only B26 > /dev/null 2>&1
if python3 tests/check_drawn.py "$OUT/m04_skel_fault" --baseline tests/check_drawn_baseline.json --tag standin60 > /dev/null; then echo "M04 DRAWN PLANTED FAULT forearm NOT CAUGHT"; rc=1; else echo "M04 drawn planted fault forearm caught"; fi
# (motion 10 r2 drawn) the roots of the rows round 2's land work left in the drawn frames, each planted in the game on the
# case it showed in, must FAIL the same judgement (a new kind, or past the case's recorded worst): the level walk faded
# by the clock with a foot in the air (lvlfade), a lifting foot's roll stopped at the level's take (rollstop), the
# pre-swing roll's stalled first tick (prestall), a swing's speed dropped leaving the ground (airstop), the vault plan's
# hole (vaulthole), the arm's rest read from this tick's speed (armstop), the wading blend's feet on one plane
# (blendplane), the leg's hold reading the knee's share of the hip's limit from the spot asked for (holdlead, drawn
# nightly 2: B6 0.83 s, the swinging ankle still for a tick). (A reflex arm cut off at 2 % weight, tailcut, was proven here on B93's hand-back at 9.25 s: with the
# roll begun in terminal stance (20 Dec) her walk on from under the ceiling starts on another phase, her head stays
# near it and the hand stays on it, so there is no hand-back in that case to cut. Its proof is the gate's, J155 on B94,
# in the loop below)
# (drawn nightly 2, 21 Dec) lvlfade and vaulthole are planted beside reachdrop here: with her hips let down ahead of a
# swinging leg's reach (swing_fall) neither reaches the drawn frames alone any more; reachdrop alone passes both cases
# (26 Dec 2026) the faults marked +lvlglobal are planted beside the one level every planted foot rolled by before
# (foot_placer.gd own_level): with each foot rolling by its own step's level her steps fall elsewhere, and no case came to
# the moment that shows them alone. lvlglobal by itself passes in every one of these cases
for fc in "lvlfade+reachdrop:B14 ramp 30" "rollstop:B49c bench" "prestall:B92 reflex" "airstop+lvlglobal:B94 reflex" "vaulthole+reachdrop+lvlglobal:B12 step 30" "armstop+noweight+lvlglobal:B15 ramp" "blendplane+lvlglobal:B18 shore" "holdlead:B6 zigzag"; do
  rm -rf "$OUT/m04_skel_fault"
  BS_SKEL_DUMP="$OUT/m04_skel_fault" "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 --fault "${fc%%:*}" --only "${fc#*:}" > /dev/null 2>&1
  if python3 tests/check_drawn.py "$OUT/m04_skel_fault" --baseline tests/check_drawn_baseline.json --tag standin60 > /dev/null; then echo "M04 DRAWN PLANTED FAULT ${fc%%:*} NOT CAUGHT"; rc=1; else echo "M04 drawn planted fault ${fc%%:*} caught"; fi
done
# (drawn nightly, 20 Dec) the trailing foot's roll onto its ball begun from rest at the other foot's contact (latroll):
# B46's drawn frames are clean with no debt at all (judged without a baseline), and with it planted the knee snaps
# 25 mm in a tick as the roll sets in (12.57 s)
for f in "" latroll; do
  rm -rf "$OUT/m04_skel_fault"
  BS_SKEL_DUMP="$OUT/m04_skel_fault" "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 ${f:+--fault $f} --only "B46 brain" > /dev/null 2>&1
  python3 tests/check_drawn.py "$OUT/m04_skel_fault" > /dev/null; d=$?
  if [ -z "$f" ]; then [ $d = 0 ] && echo "M04 drawn B46 clean with no debt" || { echo "M04 DRAWN B46 NOT CLEAN"; rc=1; }
  else [ $d = 0 ] && { echo "M04 DRAWN PLANTED FAULT $f NOT CAUGHT"; rc=1; } || echo "M04 drawn planted fault $f caught"; fi
done
rm -rf "$OUT/m04_skel_60" "$OUT/m04_skel_fault"
# (drawn nightly 2, 21 Dec) the walk pose's pitch moving the swinging ankle while the change of mode still draws her legs
# (pitchmode): at 20 Hz, coming out of the swim, a knee bends 616 deg/s through the change of mode (J138 on B17)
if "$G" --headless --fixed-fps 20 --path . --script res://tests/test_body_stress.gd -- --tick 20 --fault pitchmode+lvlglobal --only "B17 shore" >/dev/null 2>&1; then echo "M04 PLANTED FAULT pitchmode NOT CAUGHT"; rc=1; else echo "M04 planted fault pitchmode caught"; fi
# (drawn nightly 2, 21 Dec) a swing whose time is up waiting over a landing its leg is carrying it away from (waitaway):
# turning round on the crest of the 15 deg ramp at 120 Hz the foot hangs 2-3 cm beside its landing for 0.30 s (J76)
if "$G" --headless --fixed-fps 120 --path . --script res://tests/test_body_stress.gd -- --tick 120 --fault waitaway+lvlglobal --only "B14 ramp 15" >/dev/null 2>&1; then echo "M04 PLANTED FAULT waitaway NOT CAUGHT"; rc=1; else echo "M04 planted fault waitaway caught"; fi
# (clip: limbs no longer pushed clear of rock. Walls and caves, B2x, no longer press a limb into rock at all: the leg fold
# and the foothold rays keep them clear, and B2x passed with it planted. The push is what holds her head off the low
# upper bunk, B50b: J6 there)
for fc in "len B2" "clip B50b" "flip B2"; do
  read -r f fcase <<< "$fc"
  if "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --fault $f --only $fcase >/dev/null 2>&1; then echo "M04 PLANTED FAULT $f NOT CAUGHT"; rc=1; else echo "M04 planted fault $f caught"; fi
done
# J11 jitter fault: +-2 mm alternating offset on a still hover (B2 walks, where stepping noise would mask the check)
if "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --fault jitter --only B24 >/dev/null 2>&1; then echo "M04 PLANTED FAULT jitter NOT CAUGHT"; rc=1; else echo "M04 planted fault jitter caught"; fi
# J20 swim wave fault: the torso wave switched off (B70: hover, cruise, sprint, rest, turn)
if "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --fault plank --only B70 >/dev/null 2>&1; then echo "M04 PLANTED FAULT plank NOT CAUGHT"; rc=1; else echo "M04 planted fault plank caught"; fi
# J62..J64 swim mix fault: ankles and toes frozen in the water (B101: hover, cruise, sprint, turn); B101 must pass at 20 Hz
"$G" --headless --fixed-fps 20 --path . --script res://tests/test_body_stress.gd -- --tick 20 --only B101 >/dev/null 2>&1 || { echo "M04 B101 at 20 Hz FAILED"; rc=1; }
if "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --fault stiffoot --only B101 >/dev/null 2>&1; then echo "M04 PLANTED FAULT stiffoot NOT CAUGHT"; rc=1; else echo "M04 planted fault stiffoot caught"; fi
# J94 elbow side (r6 elbows, Gary 12 Dec "arms are bent the wrong way"): every case, every tick (in the runs above);
# planted fault elbowflip (every drawn elbow mirrored across its shoulder-to-wrist line: the pole flipped) must fail it
if "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --fault elbowflip --only B101 >/dev/null 2>&1; then echo "M04 PLANTED FAULT elbowflip NOT CAUGHT"; rc=1; else echo "M04 planted fault elbowflip caught"; fi
# (fingers 0.1) J99: planted paddle (the mitt: fingers straight) and fingerclip (no surface stop: pads in the sand) must fail it
for f in paddle fingerclip; do
  if "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --fault $f --only B91c >/dev/null 2>&1; then echo "M04 PLANTED FAULT $f NOT CAUGHT"; rc=1; else echo "M04 planted fault $f caught"; fi
done
# J13 breath fault: the breath phase skips a third of a cycle once (B60, long idle stand)
if "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --fault breathjump --only B60 >/dev/null 2>&1; then echo "M04 PLANTED FAULT breathjump NOT CAUGHT"; rc=1; else echo "M04 planted fault breathjump caught"; fi
# J30..J34 posture fault: the rig's posture switched off, the carriage before it (B80, idle stand)
if "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --fault slouch --only B80 >/dev/null 2>&1; then echo "M04 PLANTED FAULT slouch NOT CAUGHT"; rc=1; else echo "M04 planted fault slouch caught"; fi
# J36 elbows at a low frame rate (Gary's Mac, ~20 fps: the forearms whipped): B81 must pass at 20 Hz
"$G" --headless --fixed-fps 20 --path . --script res://tests/test_body_stress.gd -- --tick 20 --only B81 >/dev/null 2>&1 || { echo "M04 B81 at 20 Hz FAILED"; rc=1; }
# The skeleton springs back on one sub-step's time (--fault noodle) must fail at 20 Hz. (motion10 r2 reds) On B91c, the
# hands coming down on the sand and pushing off: J57 a palm lands at 0.65 m/s (0.30), J78 a wrist drops 37 mm in a frame
# (7), the elbow turns 321 deg/s (150). It was planted on B81's run, where it left the arm lagging open (elbow mean 70-79,
# J36 asks 95): since the arm's own swing is fed forward the starved springs only show what the BODY does to the arm (the
# shoulder's jolts, read n^2 too hard), and round 2's land work took the jolt out of the run's landings (4268d53, the
# swing's fall onto the ground): on B81 the fault now reads elbow mean 109.3 (clean 108.9), max 128.5 (130), no harm drawn
"$G" --headless --fixed-fps 20 --path . --script res://tests/test_body_stress.gd -- --tick 20 --only B91c >/dev/null 2>&1 || { echo "M04 B91c at 20 Hz FAILED"; rc=1; }
if "$G" --headless --fixed-fps 20 --path . --script res://tests/test_body_stress.gd -- --tick 20 --fault noodle --only B91c >/dev/null 2>&1; then echo "M04 PLANTED FAULT noodle NOT CAUGHT"; rc=1; else echo "M04 planted fault noodle caught"; fi
# J70 gait calibration (motion hybrid): B81's walk and run measured like CMU mocap (tools/mocap) against people's bands,
# at 20 and 120 Hz; planted fault armlag (the arm springs chase the swing as if it stood still) must fail it
for r in 20 120; do
  rm -rf "$OUT/m04_stick_$r"
  BS_STICK_DUMP="$OUT/m04_stick_$r" "$G" --headless --fixed-fps $r --path . --script res://tests/test_body_stress.gd -- --tick $r --only B81 >/dev/null 2>&1
  python3 tests/check_gait_calib.py "$OUT/m04_stick_$r" $r | grep -E "^FAIL|J70 gait" || true
  python3 tests/check_gait_calib.py "$OUT/m04_stick_$r" $r >/dev/null || rc=1
done
rm -rf "$OUT/m04_stick_fault"
BS_STICK_DUMP="$OUT/m04_stick_fault" "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 --fault armlag --only B81 >/dev/null 2>&1
if python3 tests/check_gait_calib.py "$OUT/m04_stick_fault" 60 >/dev/null; then echo "M04 PLANTED FAULT armlag NOT CAUGHT"; rc=1; else echo "M04 planted fault armlag caught"; fi
# J140-J143 land locomotion (motion 10 r2: momentum, a run with flight, arm swing, carriage): main's behaviour planted
# must fail each (landmain = nobrake + runmain + armstroll on B4 and B2; leanback on B1; the run's flight in J70)
for fc in "landmain:B4 sprint" "nobrake:B4 sprint" "runmain:B4 sprint" "armstroll:B2 walk" "leanback:B1 stand" "ttlflat:B81" "landlurch:B81" "groundstop:B17" "stoplurch:B81" "novault:B2 walk" "vaultsteep:B40" "leanlag:B2 walk" "gaitsnap:B2 walk" "arrivelayout:B17" "lvlfade:B37 stairs" "airstop+lvlglobal:B94 reflex" "tailcut+noweight:B94 reflex" "vaulthole+reachdrop+lvlglobal:B12 step 30" "armstop+noweight+lvlglobal:B15 ramp" "blendplane+lvlglobal:B18 shore"; do
  if "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 --fault "${fc%%:*}" --only "${fc#*:}" >/dev/null 2>&1; then echo "M04 PLANTED FAULT ${fc%%:*} NOT CAUGHT"; rc=1; else echo "M04 planted fault ${fc%%:*} caught"; fi
done
# (motion10 r2 reds) J148, her feet come down with her grounding out of a swim: main's behaviour planted is BOTH of round 2's
# structures off (--fault groundmain: the placer steps from the tick she grounds, groundstep, and the legs are drawn to it
# on the blend's weight, modeentry): an ankle 10.1 m/s against her pelvis at 60 Hz (6.5 at most). Since the merge either
# alone keeps her feet under her (groundstep alone 1.4-2.3 m/s at 20-120 Hz, the legs' one state brings them down;
# modeentry alone 3.9), so groundstep by itself no longer fails anything. The J148 line itself must be there
if "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 --fault groundmain --only B17 2>/dev/null | grep -q "^      J148 "; then echo "M04 planted fault groundmain caught"; else echo "M04 PLANTED FAULT groundmain NOT CAUGHT"; rc=1; fi
# (motion10 r2 reds) J159, a planted foot's sole is on the ground: the planted hold moving the ankle level (--fault holdlevel)
# leaves the sole 14 mm over B14's 30 deg ramp as she turns round on its ball
if "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 --fault holdlevel --only "B14 ramp 30" 2>/dev/null | grep -q "^      J159 "; then echo "M04 planted fault holdlevel caught"; else echo "M04 PLANTED FAULT holdlevel NOT CAUGHT"; rc=1; fi
# (motion10 r2 b12) J160, stepping down a riser her hips are lowered on the leg she stands on through the whole swing: brought
# down by the swinging foot's sole plan alone (--fault steplunge) the knee she stands on snaps 65 mm in a tick off B12's
# 30 cm step (40 at most). J161, over its landing the sole plan lets go of the leg's clearance as a carried change:
# stepped down in one tick (--fault legsnap) the knee snaps 25 mm on B37's stairs at 120 Hz (15 at most)
if "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 --fault steplunge --only "B12 step 30" 2>/dev/null | grep -q "^      J160 "; then echo "M04 planted fault steplunge caught"; else echo "M04 PLANTED FAULT steplunge NOT CAUGHT"; rc=1; fi
if "$G" --headless --fixed-fps 120 --path . --script res://tests/test_body_stress.gd -- --tick 120 --fault legsnap --only "B37 stairs" 2>/dev/null | grep -q "^      J161 "; then echo "M04 planted fault legsnap caught"; else echo "M04 PLANTED FAULT legsnap NOT CAUGHT"; rc=1; fi
# (motion10 r2 merge) a leg leaving the ground keeps its swing's speed in the water as in air: J138
# (drawn nightly 3: it was proven on B17 wading in at 120 Hz, a thigh 436 deg/s; that leg was chasing the swim pose's leg as it
# let go of a fold kept from an earlier swim, foldstale below, and with the fold's choice the walk's again the fault is 385
# there. On B18 at 20 Hz, thrown into the shallows by a wave: a thigh 446 deg/s against 400, 352 without the fault)
if "$G" --headless --fixed-fps 20 --path . --script res://tests/test_body_stress.gd -- --tick 20 --fault legdrag+lvlglobal --only "B18 shore" >/dev/null 2>&1; then echo "M04 PLANTED FAULT legdrag NOT CAUGHT"; rc=1; else echo "M04 planted fault legdrag caught"; fi
# (drawn nightly 3) a swimming leg's fold keeps the hang chosen in an earlier swim all through the walk: J138 on B17 at 120 Hz,
# floating off the sand her right thigh turns just over 400 deg/s in the hip (it prints 400; at most 400), about 315 at that
# lift-off without the fault (the case's most is then a wading step's 385). Thin: the limit is passed by under 1 deg/s
if "$G" --headless --fixed-fps 120 --path . --script res://tests/test_body_stress.gd -- --tick 120 --fault foldstale+lvlglobal --only B17 2>/dev/null | grep -q "^      J138 a thigh"; then echo "M04 planted fault foldstale caught"; else echo "M04 PLANTED FAULT foldstale NOT CAUGHT"; rc=1; fi
# (drawn nightly 3) fallgive (a foreseen fall given back in the tick it is no longer asked) has NO proof here: scanned over
# every stand-in case at 20, 30, 60 and 120 Hz it fails none (the reach safety has taken the fall over by the time it is
# given back, and the give-back shows 4-14 mm). See plans/girl_body/motion10/r2/drawn_nightly/progress.md, Part 3
# (motion 10 r2 drawn: hipclock, the hips standing her up on their own clock, was caught on B17 at 60 Hz by a knee at 615 deg/s against 600; with the level taken as she arrives it is 557 there, and a hip at 415 against 400 at 120 Hz)
# (drawn nightly 3: at 120 Hz that 415 stood on B17's own 400 at its lift-off, the fold kept from an earlier swim; without it
# the fault is 385 there. At 20 Hz: a knee 610 deg/s against 600 as she stands up, 446 without the fault)
if "$G" --headless --fixed-fps 20 --path . --script res://tests/test_body_stress.gd -- --tick 20 --fault hipclock+lvlglobal --only B17 2>/dev/null | grep -q "^      J138 a knee"; then echo "M04 planted fault hipclock caught"; else echo "M04 PLANTED FAULT hipclock NOT CAUGHT"; rc=1; fi
# (26 Dec 2026) a foot landing across a slope's crease settles (landflat: flat in a tick, the knee 25 mm); a leg folded
# behind her keeps its room off an edge (airfold: the knee 23 mm of 20)
for fc in "landflat:B14 ramp 15:J160" "airfold:B39 sprint:J154"; do
  IFS=: read -r ff fcase fj <<< "$fc"
  if "$G" --headless --fixed-fps 120 --path . --script res://tests/test_body_stress.gd -- --tick 120 --fault $ff --only "$fcase" 2>/dev/null | grep -q "^      $fj "; then echo "M04 planted fault $ff caught"; else echo "M04 PLANTED FAULT $ff NOT CAUGHT"; rc=1; fi
done
# (26 Dec 2026) J162, the girl's recorded walk: she turns to where the stick goes; going to the side and back by the old rule-made steps (sideways) must fail
if AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 --only "B5s to" >/dev/null 2>&1; then echo "M04 girl walks every way PASS"; else echo "M04 girl walks every way FAIL"; rc=1; fi
if AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 --fault sideways --only "B5s to" 2>/dev/null | grep -q "^      J162 "; then echo "M04 planted fault sideways caught"; else echo "M04 PLANTED FAULT sideways NOT CAUGHT"; rc=1; fi
# (26 Dec 2026) J164, her strokes are a whole swimmer's: legs that kick while the hands reach; one held pose must fail
if AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 --only "B20 " >/dev/null 2>&1; then echo "M04 girl strokes PASS"; else echo "M04 GIRL STROKES FAIL"; rc=1; fi
if AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 --fault stiffswim --only "B20 " 2>/dev/null | grep -q "^      J164 "; then echo "M04 planted fault stiffswim caught"; else echo "M04 PLANTED FAULT stiffswim NOT CAUGHT"; rc=1; fi
# (26 Dec 2026) J163, her recorded jumps and her sprint: a crouch before a jump, a wide leap out of a run, a real sprint; the old stiff jump and the jog alone must fail
for fc in "B7 standing:stiffjump" "B8 running:stiffjump" "B4 sprint:jogonly"; do IFS=: read -r row ff <<< "$fc"
  if AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 --only "$row" >/dev/null 2>&1; then echo "M04 girl $row PASS"; else echo "M04 GIRL $row FAIL"; rc=1; fi
  if AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 --fault $ff --only "$row" 2>/dev/null | grep -q "^      J163 "; then echo "M04 planted fault $ff caught on $row"; else echo "M04 PLANTED FAULT $ff NOT CAUGHT on $row"; rc=1; fi
done
# (motion 10 r2 drawn) a stretched leg's sole is lifted off the beach from where its ankle is: J7 on B18 grounding at 3 m/s with a leg trailing, at 120 Hz (the rate whose kick phase leaves it stretched)
if "$G" --headless --fixed-fps 120 --path . --script res://tests/test_body_stress.gd -- --tick 120 --fault liftfar+lvlglobal --only "B18 shore" >/dev/null 2>&1; then echo "M04 PLANTED FAULT liftfar NOT CAUGHT"; rc=1; else echo "M04 planted fault liftfar caught"; fi
rm -rf "$OUT/m04_stick_fault"
BS_STICK_DUMP="$OUT/m04_stick_fault" "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 --fault runmain --only B81 >/dev/null 2>&1
if python3 tests/check_gait_calib.py "$OUT/m04_stick_fault" 60 >/dev/null; then echo "M04 PLANTED FAULT runmain (J70 flight) NOT CAUGHT"; rc=1; else echo "M04 planted fault runmain (J70 flight) caught"; fi
# J71 swim (motion hybrid lever 4b): B101's hover, cruise, boost and turn measured against the art direction, Abzu's diver
# (tools/mocap/swim.py), at 20 and 120 Hz; planted fault swimcalib (no recoil, no tip, arms not held back) must fail it
for r in 20 120; do
  rm -rf "$OUT/m04_swim_$r"
  BS_STICK_DUMP="$OUT/m04_swim_$r" "$G" --headless --fixed-fps $r --path . --script res://tests/test_body_stress.gd -- --tick $r --only B101 >/dev/null 2>&1
  python3 tests/check_swim_calib.py "$OUT/m04_swim_$r" $r | grep -E "^FAIL|J71 swim" || true
  python3 tests/check_swim_calib.py "$OUT/m04_swim_$r" $r >/dev/null || rc=1
done
# (swim r10) the same swim at 20 and 120 Hz: her centre of mass's speed within 0.5 %, the kick's phase within 0.01 cycle
python3 tests/check_swim_calib.py --rates "$OUT/m04_swim_20" 20 "$OUT/m04_swim_120" 120 | grep -E "^FAIL|J71 swim rates" || true
python3 tests/check_swim_calib.py --rates "$OUT/m04_swim_20" 20 "$OUT/m04_swim_120" 120 >/dev/null || rc=1
rm -rf "$OUT/m04_swim_fault"
BS_STICK_DUMP="$OUT/m04_swim_fault" "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 --fault swimcalib --only B101 >/dev/null 2>&1
if python3 tests/check_swim_calib.py "$OUT/m04_swim_fault" 60 >/dev/null; then echo "M04 PLANTED FAULT swimcalib NOT CAUGHT"; rc=1; else echo "M04 planted fault swimcalib caught"; fi
# (motion10 r2 elbow) J71's arms as she lets go in the turn, planted at 20 Hz: takefold (the take-up's forearm blends straight
# from the trail's fold to the float's on a shoulder that does not give: arm_elbow_min 25.2, 30 or more) and takestale (the
# take-up starts from the arm's last place in the world against this tick's chest: st_el_rate_max 69.7, 60 at most)
for ff in takefold takestale; do
  rm -rf "$OUT/m04_swim_fault"
  BS_STICK_DUMP="$OUT/m04_swim_fault" "$G" --headless --fixed-fps 20 --path . --script res://tests/test_body_stress.gd -- --tick 20 --fault $ff --only B101 >/dev/null 2>&1
  if python3 tests/check_swim_calib.py "$OUT/m04_swim_fault" 20 >/dev/null; then echo "M04 PLANTED FAULT $ff NOT CAUGHT"; rc=1; else echo "M04 planted fault $ff caught"; fi
done
# J71 descent (lever 5): B91, the dive onto the sand (glides down, levels off clear of it, hovers in trim), at 20, 30, 60
# and 120 Hz; planted fault floorblind (the motor does not see the floor: round 8's drop) must fail it
for r in 20 30 60 120; do
  rm -rf "$OUT/m04_desc_$r"
  BS_STICK_DUMP="$OUT/m04_desc_$r" "$G" --headless --fixed-fps $r --path . --script res://tests/test_body_stress.gd -- --tick $r --only B91 >/dev/null 2>&1
  python3 tests/check_swim_calib.py --descent "$OUT/m04_desc_$r" $r | grep -E "^FAIL|J71 swim descent" || true
  python3 tests/check_swim_calib.py --descent "$OUT/m04_desc_$r" $r >/dev/null || rc=1
done
rm -rf "$OUT/m04_desc_fault"
BS_STICK_DUMP="$OUT/m04_desc_fault" "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --tick 60 --fault floorblind --only B91 >/dev/null 2>&1
if python3 tests/check_swim_calib.py --descent "$OUT/m04_desc_fault" 60 >/dev/null; then echo "M04 PLANTED FAULT floorblind NOT CAUGHT"; rc=1; else echo "M04 planted fault floorblind caught"; fi
# (rethink L3) J75: the swimming leg's sand contact on its own at 20/30/60/120 Hz (J74 in the stress run reports the legs
# against the sand in B44/B91b/B91c/B91d); planted: the contact left out (the legs go into the sand)
"$G" --headless --path . --script res://tests/test_sand_contact.gd 2>&1 | grep -E "^FAIL|SAND CONTACT"; "$G" --headless --path . --script res://tests/test_sand_contact.gd >/dev/null 2>&1 || rc=1
if SC_FAULT=1 "$G" --headless --path . --script res://tests/test_sand_contact.gd >/dev/null 2>&1; then echo "M04 PLANTED FAULT nosand NOT CAUGHT"; rc=1; else echo "M04 planted fault nosand caught"; fi
# J40 head fault: the eyes lose their limits (B63, fast look-around)
if "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --fault eyelimit --only B63 >/dev/null 2>&1; then echo "M04 PLANTED FAULT eyelimit NOT CAUGHT"; rc=1; else echo "M04 planted fault eyelimit caught"; fi
if "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --fault eyelag --only B63 >/dev/null 2>&1; then echo "M04 PLANTED FAULT eyelag NOT CAUGHT"; rc=1; else echo "M04 planted fault eyelag caught"; fi
# J50..J56 limb reflexes (B90-B98): every case passes at 20 Hz and at 120 Hz, the two agree (compare_reflex.py), and the
# planted faults fail: reflexpop (weights skip their spring, B92), palm (palm aimed into the wall, B92), leak (the
# brain's suppression ignored while seated and lying, B97), strut (the seabed touch planted under her chest, J57 B91b)
# robotouch (the tactile touch's hands on one clock with flat palms, J78 B91c)
for r in 20 120; do
  "$G" --headless --fixed-fps $r --path . --script res://tests/test_body_stress.gd -- --tick $r --only B9 --out "$OUT/m04_reflex_$r.json" > "$OUT/m04_reflex_$r.txt" 2>&1 || { echo "M04 reflex cases at $r Hz FAILED"; grep -E "^FAIL|^ +J[0-9]" "$OUT/m04_reflex_$r.txt"; rc=1; }
done
python3 tests/compare_reflex.py "$OUT/m04_reflex_20.json" "$OUT/m04_reflex_120.json" || rc=1
# (motion10 r2) planted lvlsparse: the level walk read at four points 0.45 m apart; a kerb flickers the level with her
# position and her feet swap lead at it between 20 and 120 Hz (J56 B95 650 ms)
for r in 20 120; do "$G" --headless --fixed-fps $r --path . --script res://tests/test_body_stress.gd -- --tick $r --fault lvlsparse --only B95 --out "$OUT/m04_lvlsparse_$r.json" >/dev/null 2>&1; done
if python3 tests/compare_reflex.py "$OUT/m04_lvlsparse_20.json" "$OUT/m04_lvlsparse_120.json" >/dev/null; then echo "M04 PLANTED FAULT lvlsparse NOT CAUGHT"; rc=1; else echo "M04 planted fault lvlsparse caught"; fi
for fc in "reflexpop B92" "palm B92" "leak B97" "strut B91b" "robotouch B91c"; do
  read -r ff fcase <<< "$fc"
  if "$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --fault $ff --only $fcase >/dev/null 2>&1; then echo "M04 PLANTED FAULT $ff NOT CAUGHT"; rc=1; else echo "M04 planted fault $ff caught"; fi
done
# other tick rates and random monkey runs: gating since 28 Nov (101/101 at 30 and 120 Hz; M04_STRICT=0 reports only).
# The summary line is grepped: Godot's exit-time leak warnings come after it, so tail -1 showed those instead.
for r in 30 120; do
  "$G" --headless --fixed-fps $r --path . --script res://tests/test_body_stress.gd -- --tick $r > "$OUT/m04_$r.txt" 2>&1 || { [ "${M04_STRICT:-1}" = 1 ] && rc=1; }
  grep -E "^(FAIL|XPASS)|M04 body stress tick" "$OUT/m04_$r.txt" || { echo "M04 tick $r: no summary line (crash?)"; rc=1; }
done
"$G" --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- --monkey "${1:-4}" --monkey-secs 60 --only BM > "$OUT/m04_monkey.txt" 2>&1 || { [ "${M04_STRICT:-1}" = 1 ] && rc=1; }
echo "monkey: $(grep -E "^FAIL|M04 body stress tick" "$OUT/m04_monkey.txt" | tr '\n' ' ')"
echo "== Test level T1 (stand-in floor when the lagoon assets are absent)"
OUT="$OUT" bash tests/run_test_level.sh 600 | grep -vE "^PASS" || rc=1
[ "${PIPESTATUS[0]}" = "0" ] || rc=1
echo "== Player UI (pause, interact, rumble, remap)"
OUT="$OUT" bash tests/run_player_ui.sh | grep -vE "^PASS" || rc=1
[ "${PIPESTATUS[0]}" = "0" ] || rc=1
echo "== Grass no-jitter (30/60/120/144 Hz against a continuous reference; planted fault: tick stepping)"
"$G" --headless --path . --script res://tests/test_grass_jitter.gd > "$OUT/grass_jitter.txt" 2>&1 || rc=1
tail -1 "$OUT/grass_jitter.txt"
"$G" --headless --path . --script res://tests/test_grass_jitter.gd -- stepped > "$OUT/grass_jitter_fault.txt" 2>&1 || rc=1
tail -1 "$OUT/grass_jitter_fault.txt" | cut -c1-60
echo "== Grass never clips: rock, coral, the bank, and whatever swims through (planted faults: no room, no skin, still)"
for f in "" noroom noskin still; do
  "$G" --headless --path . --script res://tests/test_grass_clip.gd -- $f > "$OUT/grass_clip_$f.txt" 2>&1 || { echo "FAIL grass clip $f (see $OUT/grass_clip_$f.txt)"; rc=1; }
  echo "${f:-meadow}: $(grep -cE "^PASS" "$OUT/grass_clip_$f.txt") PASS lines"
done
echo "== The lagoon's own beds, and the outer meadows, as the game loads them: no blade through rock or the grown reef (planted faults: early, post, small)"
for f in "" early post small; do
  "$G" --headless --path . --script res://tests/test_grass_in_level.gd -- $f > "$OUT/grass_in_level_$f.txt" 2>&1 || { echo "FAIL grass in level $f (see $OUT/grass_in_level_$f.txt)"; rc=1; }
  echo "${f:-lagoon}: $(grep -cE "^PASS" "$OUT/grass_in_level_$f.txt") PASS lines"
done
echo "== The big outer beds: as grown, clear of rock and coral, no leaf left out that is seen (planted faults: blind, late, behind)"
for f in "" blind late behind; do
  "$G" --headless --path . --script res://tests/test_meadow_beds.gd -- $f > "$OUT/meadow_beds_$f.txt" 2>&1 || { echo "FAIL meadow beds $f (see $OUT/meadow_beds_$f.txt)"; rc=1; }
  echo "${f:-beds}: $(grep -cE "^PASS" "$OUT/meadow_beds_$f.txt") PASS lines"
done
echo "== Blockout kit + blockout stress scene (30/60/120 Hz)"
OUT="$OUT" bash tests/run_blockout.sh || rc=1
echo "== Giants: light whale and manta over the stand-ins (limits, touched where seen)"
"$G" --headless --path . --script res://tests/test_giant.gd 2>&1 | grep -E "FAIL|GIANT"; "$G" --headless --path . --script res://tests/test_giant.gd >/dev/null 2>&1 || rc=1
"$G" --headless --path . --script res://tests/test_giant.gd -- --fault hull >/dev/null 2>&1 && { echo "GIANT PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Giant planted fault caught"
"$G" --headless --path . --script res://tests/test_giant.gd -- --fault winding >/dev/null 2>&1 && { echo "GIANT WINDING PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Giant winding planted fault caught"
"$G" --headless --path . --script res://tests/test_soft_life.gd 2>&1 | grep -E "FAIL|SOFT LIFE"; "$G" --headless --path . --script res://tests/test_soft_life.gd >/dev/null 2>&1 || rc=1
for f in rest inside; do "$G" --headless --path . --script res://tests/test_soft_life.gd -- --fault $f >/dev/null 2>&1 && { echo "SOFT LIFE PLANTED FAULT $f NOT CAUGHT"; rc=1; } || echo "Soft life planted fault $f caught"; done
"$G" --headless --path . --script res://tests/test_stirred_light.gd 2>&1 | grep -E "FAIL|STIRRED"; [ "${PIPESTATUS[0]}" = 0 ] || rc=1; "$G" --headless --path . --script res://tests/test_stirred_light.gd -- --fault >/dev/null 2>&1 && { echo "STIRRED LIGHT PLANTED FAULT NOT CAUGHT"; rc=1; }
echo "== The girl's hair in the water (stays behind on a turn, streams back, never through her)"
"$G" --headless --path . --script res://tests/test_girl_hair.gd 2>&1 | grep -E "FAIL|girl hair"; "$G" --headless --path . --script res://tests/test_girl_hair.gd >/dev/null 2>&1 || rc=1
"$G" --headless --path . --script res://tests/test_girl_hair.gd -- --fault >/dev/null 2>&1 && { echo "GIRL HAIR PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Girl hair planted fault caught"
echo "== The girl's face and sleeves close up (her blink, her lids and lashes, how far her eyes turn, her lips, her shoulders)"
for t in test_blink test_eye_life test_brow_trail test_girl_lids test_girl_mouth test_girl_arms; do AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/$t.gd > "$OUT/$t.txt" 2>&1 || rc=1; grep -E "FAIL|PASS|SCRIPT ERROR" "$OUT/$t.txt"; done
for f in "test_blink AO_BLINK=0" "test_girl_lids NOHOP=1" "test_eye_life AO_EYE_LIFE=0" "test_brow_trail AO_BROWS=0" "test_girl_lids AO_GIRL_EYE_SIDE=0" "test_girl_lids FLAT=1" "test_girl_lids TORN=1" "test_girl_lids LOOSE=1" "test_girl_mouth STUCK=1" "test_girl_arms SHARE=0"; do t=${f% *}; v=${f#* }
  env "$v" AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/$t.gd >/dev/null 2>&1 && { echo "$t PLANTED FAULT $v NOT CAUGHT"; rc=1; } || echo "$t planted fault $v caught"; done
echo "== The girl's hands on things (her fingers touch what she holds, the hand stays on it while it moves)"
"$G" --headless --path . --script res://tests/test_girl_hands.gd > "$OUT/girl_hands.txt" 2>&1 || rc=1; grep -E "FAIL|girl hands" "$OUT/girl_hands.txt"
for f in open late level stiff hollow; do "$G" --headless --path . --script res://tests/test_girl_hands.gd -- --fault=$f >/dev/null 2>&1 && { echo "GIRL HANDS PLANTED FAULT $f NOT CAUGHT"; rc=1; } || echo "Girl hands planted fault $f caught"; done
echo "== Room for the girl's suit (arms, hands and legs keep out of jacket, pack, head and each other; feet that stand stay)"
AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_girl_weight.gd > "$OUT/girl_weight.txt" 2>&1 || rc=1; grep -E "FAIL|PASS" "$OUT/girl_weight.txt"
AO_GIRL_WEIGHT=0 AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_girl_weight.gd >/dev/null 2>&1 && { echo "GIRL WEIGHT PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "GIRL WEIGHT planted fault caught"
AO_GIRL_HEFT=0 AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_girl_weight.gd >/dev/null 2>&1 && { echo "GIRL TURN FROM REST PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "GIRL TURN FROM REST planted fault caught"
AO_GIRL_SCULL=0 AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_girl_weight.gd >/dev/null 2>&1 && { echo "GIRL ARMS IN THE TURN PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "GIRL ARMS IN THE TURN planted fault caught"
AO_GIRL_HANDS_WORK=0 AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_girl_weight.gd >/dev/null 2>&1 && { echo "GIRL HANDS AT WORK PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "GIRL HANDS AT WORK planted fault caught"
AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_girl_gentle.gd > "$OUT/girl_gentle.txt" 2>&1 || rc=1; grep -E "FAIL|PASS" "$OUT/girl_gentle.txt"
AO_GIRL_GENTLE=0 AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_girl_gentle.gd >/dev/null 2>&1 && { echo "GIRL GENTLE STROKES PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "GIRL GENTLE STROKES planted fault caught"
AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_girl_touch.gd > "$OUT/girl_touch.txt" 2>&1 || rc=1; grep -E "FAIL|PASS" "$OUT/girl_touch.txt"
AO_GIRL_TOUCH=0 AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_girl_touch.gd >/dev/null 2>&1 && { echo "GIRL TOUCH PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "GIRL TOUCH planted fault caught"
"$G" --headless --path . --script res://tests/test_girl_ledge.gd > "$OUT/girl_ledge.txt" 2>&1 || rc=1; grep -E "FAIL|PASS" "$OUT/girl_ledge.txt"
AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_girl_ways.gd > "$OUT/girl_ways.txt" 2>&1 || rc=1; grep -E "FAIL|PASS" "$OUT/girl_ways.txt"
AO_GIRL_WAYS=0 AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_girl_ways.gd >/dev/null 2>&1 && { echo "GIRL WAYS PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "GIRL WAYS planted fault caught"
AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_girl_feet.gd > "$OUT/girl_feet.txt" 2>&1 || rc=1; grep -E "FAIL|PASS" "$OUT/girl_feet.txt"
AO_GIRL_FEET_WORK=0 AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_girl_feet.gd >/dev/null 2>&1 && { echo "GIRL FEET PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "GIRL FEET planted fault caught"
AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_girl_hips.gd > "$OUT/girl_hips.txt" 2>&1 || rc=1; grep -E "FAIL|PASS" "$OUT/girl_hips.txt"
AO_GIRL_HIPS=0 AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_girl_hips.gd >/dev/null 2>&1 && { echo "GIRL HIPS PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "GIRL HIPS planted fault caught"
# her breath, senses and small life (28 Dec 2026): breath in step with every stroke, calm at rest, deep after work; head and eyes with what lives; small moments at rest. Four parts at once. Planted faults: the breath before, no moments
for i in 1 2 3 4; do SHARD=$i AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_girl_life.gd > "$OUT/girl_life_$i.txt" 2>&1 & done; wait; cat "$OUT"/girl_life_[1-4].txt | grep -E "FAIL|PASS|SCRIPT ERROR"; [ "$(grep -l "girl life: all green" "$OUT"/girl_life_[1-4].txt | wc -l)" = 4 ] || { echo "FAIL girl life"; rc=1; }
SHARD=1 AO_GIRL_BREATH=0 AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_girl_life.gd >/dev/null 2>&1 && { echo "GIRL BREATH PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "GIRL BREATH planted fault caught"
SHARD=3 AO_GIRL_MOMENTS=0 AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_girl_life.gd >/dev/null 2>&1 && { echo "GIRL SMALL LIFE PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "GIRL SMALL LIFE planted fault caught"
SHARD=3 AO_GIRL_SINKS=0 AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_girl_life.gd >/dev/null 2>&1 && { echo "GIRL SINKS PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "GIRL SINKS planted fault caught"
SHARD=3 AO_GIRL_CALM=0 AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_girl_life.gd >/dev/null 2>&1 && { echo "GIRL CALM HANDS PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "GIRL CALM HANDS planted fault caught"
# the jets on her backpack in her swimming (27 Dec 2026): strokes into jets and back, the button half down, from a hover; planted fault: the way before, a bigger kick
AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_girl_jets.gd > "$OUT/girl_jets.txt" 2>&1 || rc=1; grep -E "FAIL|PASS" "$OUT/girl_jets.txt"
AO_GIRL_JETS=0 AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_girl_jets.gd >/dev/null 2>&1 && { echo "GIRL JETS PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "GIRL JETS planted fault caught"
# at uneven pictures of 16 to 38 ms, in real time (no --fixed-fps): her and Atlas
AO_GIRL_BODY=girl "$G" --headless --path . --script res://tests/test_mac_frames.gd > "$OUT/mac_frames.txt" 2>&1 || rc=1; grep -E "FAIL|PASS|SCRIPT ERROR" "$OUT/mac_frames.txt"
AO_GIRL_BODY=girl "$G" --headless --path . --script res://tests/test_mac_frames.gd -- --fault >/dev/null 2>&1 && { echo "MAC FRAMES PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "MAC FRAMES planted fault caught"
"$G" --headless --path . --script res://tests/test_atlas_drawn.gd > "$OUT/atlas_drawn.txt" 2>&1 || rc=1; grep -E "FAIL|PASS|SCRIPT ERROR" "$OUT/atlas_drawn.txt"
"$G" --headless --path . --script res://tests/test_atlas_drawn.gd -- --fault steps >/dev/null 2>&1 && { echo "ATLAS DRAWN PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "ATLAS DRAWN planted fault caught"
AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_suit_room.gd > "$OUT/suit_room.txt" 2>&1 || rc=1; grep -E "FAIL|PASS" "$OUT/suit_room.txt"
AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_suit_room.gd -- --fault >/dev/null 2>&1 && { echo "SUIT ROOM PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Suit room planted fault caught"
AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_suit_room.gd -- --shake >/dev/null 2>&1 && { echo "SUIT ROOM PLANTED JITTER NOT CAUGHT"; rc=1; } || echo "Suit room planted jitter caught"
AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_suit_room.gd -- --sink >/dev/null 2>&1 && { echo "SUIT ROOM PLANTED SINKING NOT CAUGHT"; rc=1; } || echo "Suit room planted sinking caught"
echo "== The girl's baggy suit moves by itself (never farther than its slack, no hop, flat in the stream)"
AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_suit_cloth.gd > "$OUT/suit_cloth.txt" 2>&1 || rc=1; grep -E "FAIL|suit cloth" "$OUT/suit_cloth.txt"
AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_suit_cloth.gd -- --fault >/dev/null 2>&1 && { echo "SUIT CLOTH PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Suit cloth planted fault caught"
echo "== The girl's backpack (breathes with her, hangs on her straps, belt ends stay out of her jacket)"
AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_girl_pack.gd > "$OUT/girl_pack.txt" 2>&1 || rc=1; grep -E "FAIL|girl pack" "$OUT/girl_pack.txt"
AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_girl_pack.gd -- --fault >/dev/null 2>&1 && { echo "GIRL PACK PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Girl pack planted fault caught"
echo "== Work on several cores: no line that two of them can trip over at its very first run (a school crashed so, 1 Jan 2027)"
GODOT="$G" python3 tools/core_ops.py > "$OUT/core_ops.txt" 2>&1 || { echo "FAIL core ops (see $OUT/core_ops.txt)"; rc=1; }; tail -9 "$OUT/core_ops.txt"
GODOT="$G" python3 tools/core_ops.py --fault "fish poses" > "$OUT/core_ops_fault.txt" 2>&1 && { echo "CORE OPS PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Core ops planted fault caught"
echo "== World clock, tide, surfacing, cell streaming, lagoon dressing (headless; were outside this script until 28 Nov)"
for t in test_world_clock test_tide test_cell_streamer test_dress_cell test_sand_grain test_layered_floor test_reef_rim test_sand_pieces test_reef_fine_pick test_shadow_copy test_sea_cull test_grass_blades test_grass_planting test_plant_sway; do
  "$G" --headless --path . --script res://tests/$t.gd > "$OUT/$t.txt" 2>&1 || { echo "FAIL $t (see $OUT/$t.txt)"; rc=1; }
  grep -E "^FAIL" "$OUT/$t.txt"; echo "$t: $(grep -cE "PASS" "$OUT/$t.txt") PASS lines"
done
"$G" --headless --path . --script res://tests/test_shadow_copy.gd -- --fault noerr > "$OUT/shadow_copy_fault.txt" 2>&1 && { echo "SHADOW COPY PLANTED FAULT NOT CAUGHT"; rc=1; }
"$G" --headless --path . --script res://tests/test_sea_cull.gd -- --fault narrow > "$OUT/sea_cull_fault.txt" 2>&1 && { echo "SEA CULL PLANTED FAULT NOT CAUGHT"; rc=1; }
"$G" --headless --fixed-fps 60 --path . --script res://tests/test_surfacing.gd -- --rate 60 > "$OUT/surfacing.txt" 2>&1 || { echo "FAIL surfacing (see $OUT/surfacing.txt)"; rc=1; }
grep -E "^FAIL" "$OUT/surfacing.txt"; echo "surfacing: $(grep -cE "^PASS" "$OUT/surfacing.txt") PASS"
# the module suites with their own scripts (~25 min; RUN_ALL_MODULES=0 skips them). Their cloud-CPU timing checks (schools S10,
# game root G10) report only unless AO_TIMING_GATE=1.
if [ "${RUN_ALL_MODULES:-1}" = 1 ]; then
  echo "== M34 bubbles"; bash tests/run_bubbles.sh > "$OUT/bubbles.txt" 2>&1 || rc=1; grep -E "FAIL|NOT CAUGHT|caught" "$OUT/bubbles.txt"
  echo "== M41 sound"; bash tests/run_sound.sh > "$OUT/sound.txt" 2>&1 || rc=1; grep -E "FAIL|NOT CAUGHT|caught|SOUND|CREDITS" "$OUT/sound.txt"
  echo "== M40 splash and wake"; bash tests/run_splash.sh > "$OUT/splash.txt" 2>&1 || rc=1; grep -E "FAIL|NOT CAUGHT|caught" "$OUT/splash.txt"
  echo "== M31 fish schools"; OUT="$OUT" bash tests/run_school.sh 2 40 > "$OUT/school.txt" 2>&1 || rc=1; grep -E "FAIL|NOT CAUGHT|caught|result" "$OUT/school.txt"
  echo "== M12 open world streaming"; OUT="$OUT" bash tests/run_streaming.sh > "$OUT/streaming.txt" 2>&1 || rc=1; grep -E "FAIL|NOT CAUGHT|caught|result" "$OUT/streaming.txt"
  echo "== M32 game root"; OUT="$OUT" bash tests/run_game_root.sh 1 60 > "$OUT/game_root.txt" 2>&1 || rc=1; grep -E "FAIL|NOT CAUGHT|caught|result" "$OUT/game_root.txt"
fi
echo "== Crab and shrimps: their steps, and those that live in a level (half a minute)"
OUT="$OUT" bash tests/run_shells.sh || rc=1
echo "== The porcelain crab on its anemone in the calm garden: its seat, a calm and a rushing visitor (eight minutes)"
OUT="$OUT/perch" bash tests/run_perch.sh || rc=1
echo "== The harlequin pair under the leaning trees: its day, a calm and a rushing visitor (a minute)"
bash tests/run_tree_shrimps.sh > "$OUT/tree_shrimps.txt" 2>&1 || rc=1; grep -E "FAIL|ALL PASS" "$OUT/tree_shrimps.txt"
echo "== The Moorish idol pair in the calm garden: its day, a calm and a rushing visitor (two minutes)"
bash tests/run_grey_idols.sh > "$OUT/grey_idols.txt" 2>&1 || rc=1; grep -E "FAIL|ALL PASS" "$OUT/grey_idols.txt"
echo "== The cleaner shrimp and its guests: a day, a calm and a rushing visitor, by itself and in the garden (three minutes)"
GODOT="$GODOT" bash tests/run_grey_cleaner.sh > "$OUT/grey_cleaner.txt" 2>&1 || rc=1; grep -E "FAIL|ALL PASS" "$OUT/grey_cleaner.txt"
echo "== Quit without crashing (lambda lint here; the real quit needs a window: GODOT=... tests/run_quit.sh)"
GODOT= bash tests/run_quit.sh || rc=1
if [ -n "${HUNG:-}" ] && [ -s "$HUNG" ]; then echo "FAIL hung tests (each stopped after ${AO_TEST_TIMEOUT:-1500} s):"; sed 's/^/  /' "$HUNG" | sort -u; rc=1; fi
echo "== result: $([ $rc = 0 ] && echo ALL GREEN || echo FAILURES)"
exit $rc
