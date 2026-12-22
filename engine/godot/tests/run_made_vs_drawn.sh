#!/bin/bash
# Made against drawn (thread "Catch assets the game degrades", 22 Dec 2026): every asset photographed as its file has it and as the
# running game draws it, from one camera; red when shape, texture or colour went missing on the way (tests/made_vs_drawn.py says how).
# Second, a short run with losses made on purpose (a rock hidden, a coral shrunk, a coral in one flat colour, the meadow as the straps the
# game drew before 22 Dec): each must be caught, or the check itself is broken. ~12 min on a 4-core cloud machine. exit 0 = green.
set -u
export GALLIVM_PERF=${GALLIVM_PERF:-no_aos_sampling}   # cloud renderer: without it Godot loses most of the bounce light (CHANGELOG 22 Dec); no effect on a real GPU
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}
export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-/opt/lavapipe/lvp_icd.json}
XVFB=${XVFB:-"xvfb-run -a"}
OUT=${OUT:-/tmp}/made_vs_drawn
mkdir -p "$OUT/all" "$OUT/fault"; rc=0
rm -f "$OUT/all/booth.json" "$OUT/fault/booth.json"      # an old run must not be judged as this one
booth() { local d=$1; shift; $XVFB "$G" --path . --rendering-driver vulkan --script res://tools/made_vs_drawn/booth.gd -- "$d" "$@" > "$d/log.txt" 2>&1; }
booth "$OUT/all" --light
if [ ! -f "$OUT/all/booth.json" ]; then echo "FAIL made vs drawn: the booth did not finish ($(tail -1 "$OUT/all/log.txt" | cut -c1-200))"; rc=1
else python3 tests/made_vs_drawn.py "$OUT/all" --json "$OUT/all.json" --sheet "$OUT/lost.jpg" || rc=1; fi
AO_GRASS_STYLE=nemo booth "$OUT/fault" --fault
if [ -f "$OUT/fault/booth.json" ]; then python3 tests/made_vs_drawn.py "$OUT/fault" --planted || rc=1
else echo "NOT CAUGHT: the run with planted losses did not finish"; rc=1; fi
echo "MADE VS DRAWN CHECK $([ $rc = 0 ] && echo PASS || echo FAIL)  photos: $OUT"
exit $rc
