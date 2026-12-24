#!/bin/bash
# The clean film on a Mac (or here): how the smoothing and the enlarging look in motion, setting by setting (tools/clean_film.gd says what is filmed).
# Usage: GODOT=.../Godot tools/clean_film.sh OUT     about 10 minutes and 1 GB on a Mac, full screen; WINDOWED=1 = a 960 x 540 window (rehearsal)
# CLEAN= other settings than the five below. CLEAN_STEPS, CLEAN_KEEP (not STEPS: the Mac session calls its own list that, and the first film came out without its swim). python3 tools/clean_measure.py OUT gives the numbers afterwards.
set -u
cd "$(dirname "$0")/.."; . tools/perf_runner/godot_open.sh
OUT=${1:?where the pictures go}; mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"; : "${GODOT:?set GODOT to the Godot binary}"; export GODOT
NOW=fsr1:0.42
CLEAN=${CLEAN:-now=$NOW,fsr2_42s=fsr2:0.42:smaa,mfx_42=metalfx:0.42,mfx_42s=metalfx:0.42:smaa,fsr2_50s=fsr2:0.5:smaa}
FULL=1; W=1440; H=900; [ "${WINDOWED:-0}" = 1 ] && { FULL=0; W=960; H=540; }
ao_godot_open "$OUT/godot.log" AO_CLEAN="$CLEAN" AO_CLEAN_FULL=$FULL AO_CLEAN_STEPS=${CLEAN_STEPS:-60} AO_CLEAN_KEEP=${CLEAN_KEEP:-6} AO_CLEAN_TRUTH=24 AO_STYLE=nemo AO_TAA=1 AO_HOUR=12 AO_COH_SWIM=3 \
  AO_COH_SETTLE=48 AO_COH_SS=1 AO_CLEAN_VIEW=key -- --path "$PWD" --fixed-fps 30 --script res://tools/clean_film.gd -- \
  assets/world/lagoon_base assets/world/worldtex assets/world/lagoon_keyframe "$OUT" $W $H
grep "^CLEAN" "$OUT/godot.log"; [ -f "$OUT/truth.png" ]
