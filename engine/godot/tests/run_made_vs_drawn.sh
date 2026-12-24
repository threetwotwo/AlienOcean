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
# The booth can finish (booth.json written, "BOOTH DONE" printed) and then sit in Godot's shutdown on the cloud renderer: 24 Dec night 1.5 h
# at 0 % CPU. Its exit code is not used, so once BOOTH DONE has been printed for AO_BOOTH_QUIT_S s (default 60) its Godot is stopped.
booth() {
  local d=$1; shift
  setsid $XVFB "$G" --path . --rendering-driver vulkan --script res://tools/made_vs_drawn/booth.gd -- "$d" "$@" > "$d/log.txt" 2>&1 &
  local pid=$! done_at=0
  while kill -0 $pid 2>/dev/null; do
    if [ $done_at = 0 ] && grep -q "^BOOTH DONE" "$d/log.txt" 2>/dev/null; then done_at=$SECONDS; fi
    if [ $done_at != 0 ] && [ $((SECONDS - done_at)) -ge "${AO_BOOTH_QUIT_S:-60}" ]; then
      echo "made vs drawn: the booth in $d finished but did not quit in ${AO_BOOTH_QUIT_S:-60} s; stopped it"
      kill -- -$pid 2>/dev/null; sleep 5; kill -9 -- -$pid 2>/dev/null; break
    fi
    sleep 5
  done
  wait $pid 2>/dev/null; return 0
}
booth "$OUT/all" --light
if [ ! -f "$OUT/all/booth.json" ]; then echo "FAIL made vs drawn: the booth did not finish ($(tail -1 "$OUT/all/log.txt" | cut -c1-200))"; rc=1
else python3 tests/made_vs_drawn.py "$OUT/all" --json "$OUT/all.json" --sheet "$OUT/lost.jpg" || rc=1; fi
AO_GRASS_STYLE=nemo booth "$OUT/fault" --fault
if [ -f "$OUT/fault/booth.json" ]; then python3 tests/made_vs_drawn.py "$OUT/fault" --planted || rc=1
else echo "NOT CAUGHT: the run with planted losses did not finish"; rc=1; fi
echo "MADE VS DRAWN CHECK $([ $rc = 0 ] && echo PASS || echo FAIL)  photos: $OUT"
exit $rc
