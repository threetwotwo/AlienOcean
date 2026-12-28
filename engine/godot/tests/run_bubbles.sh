#!/bin/bash
# M34 bubbles (bubbles thread): the motion maths, no-jitter sampling, and the bubble sources in the blockout gym, at
# 30/60/120 fps and with the simulation tick itself at 30/120 Hz; the planted 1 cm hop must FAIL.
# Usage: GODOT=/path/to/godot-4.7 tests/run_bubbles.sh
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}
rc=0
for r in 30 60 120; do
  "$G" --headless --fixed-fps $r --path . --script res://tests/test_bubbles.gd 2>&1 | grep -E "^(FAIL|PASS|B[0-9])" || rc=1
  "$G" --headless --fixed-fps $r --path . --script res://tests/test_bubbles.gd >/dev/null 2>&1 || rc=1
done
for t in 30 120; do
  "$G" --headless --fixed-fps 60 --path . --script res://tests/test_bubbles.gd -- --tick $t 2>&1 | grep -E "^(FAIL|PASS)" ; "$G" --headless --fixed-fps 60 --path . --script res://tests/test_bubbles.gd -- --tick $t >/dev/null 2>&1 || rc=1
done
if "$G" --headless --fixed-fps 60 --path . --script res://tests/test_bubbles.gd -- --fault jump >/dev/null 2>&1; then echo "BUBBLES PLANTED FAULT jump NOT CAUGHT"; rc=1; else echo "bubbles planted fault jump caught"; fi
if "$G" --headless --fixed-fps 60 --path . --script res://tests/test_bubbles.gd -- --fault nose >/dev/null 2>&1; then echo "BUBBLES PLANTED FAULT nose NOT CAUGHT"; rc=1; else echo "bubbles planted fault nose caught"; fi
"$G" --headless --fixed-fps 60 --path . --script res://tests/test_craft_air.gd > /tmp/craft_air.txt 2>&1 || rc=1; grep -E "^(FAIL|PASS)" /tmp/craft_air.txt
if "$G" --headless --fixed-fps 60 --path . --script res://tests/test_craft_air.gd -- always >/dev/null 2>&1; then echo "CRAFT AIR PLANTED FAULT NOT CAUGHT"; rc=1; else echo "craft air planted fault caught"; fi
"$G" --headless --path . --script res://tests/test_roof_air.gd > /tmp/roof_air.txt 2>&1 || rc=1; grep -E "^(FAIL|PASS)" /tmp/roof_air.txt
if "$G" --headless --path . --script res://tests/test_roof_air.gd -- walls >/dev/null 2>&1; then echo "ROOF AIR PLANTED FAULT NOT CAUGHT"; rc=1; else echo "roof air planted fault caught"; fi
AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_held_air.gd > /tmp/held_air.txt 2>&1 || rc=1; grep -E "^(FAIL|PASS)" /tmp/held_air.txt
for f in lag glue script; do if AO_GIRL_BODY=girl "$G" --headless --fixed-fps 60 --path . --script res://tests/test_held_air.gd -- --fault $f >/dev/null 2>&1; then echo "HELD AIR PLANTED FAULT $f NOT CAUGHT"; rc=1; else echo "held air planted fault $f caught"; fi; done
air() { GALLIVM_PERF=no_aos_sampling xvfb-run -a "$G" --path . --rendering-driver vulkan --fixed-fps 60 --script res://tests/test_bubbles_air.gd -- "$@"; }      # seen from over the water: needs a picture
air > /tmp/bubbles_air.txt 2>&1 || rc=1; grep -E "^(FAIL|PASS)" /tmp/bubbles_air.txt
for f in straight bare; do if air --fault $f >/dev/null 2>&1; then echo "BUBBLES AIR PLANTED FAULT $f NOT CAUGHT"; rc=1; else echo "bubbles air planted fault $f caught"; fi; done
exit $rc
