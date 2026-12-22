#!/bin/bash
# One Mac run (22 Dec 2026, rule trial T7): does the Mac draw what the cloud draws, and how fast is the game now? About 15 minutes, full screen.
#   1. picture  the key view through tools/coherence_shots.gd at 1440 x 810, full scale: to lay beside the cloud's picture of the same build
#   2. speed    Quality, full screen, four still views (key, looking down, open water down, open sea), on the game's own driver
#   3. parts    the key view once more on Vulkan, for the GPU time of each drawing pass
#   4. swim     Quality, 3 minutes of free swimming
# Usage: GODOT=.../Godot.app/Contents/MacOS/Godot tools/perf_runner/mac_look_and_speed.sh [out dir]     DRY=1 = only say what would run
# A step that fails is named at the end; the others still run. Keep the display awake and the Mac on power; don't use it meanwhile.
set -u
cd "$(dirname "$0")/../.."
. tools/perf_runner/godot_open.sh
OUT=${1:-/tmp/mac_look_and_speed}; mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"
: "${GODOT:?set GODOT to the Godot binary}"
export GODOT
bad=""
step() { local n=$1; shift; echo "== $n: $*"; [ "${DRY:-0}" = 1 ] && return 0; "$@" || { echo "== $n FAILED ($?)"; bad="$bad $n"; }; }
command -v caffeinate > /dev/null && [ "${DRY:-0}" != 1 ] && { caffeinate -dims -w $$ & }
{ git rev-parse HEAD; date -u; uname -a; } > "$OUT/build.txt"
mkdir -p "$OUT/picture"
P="$PWD"
step picture ao_godot_open "$OUT/picture/run.log" AO_FULL_RES=1 AO_STYLE=nemo AO_TAA=1 AO_HOUR=12 AO_COH_SWIM=6 AO_COH_SETTLE=48 AO_COH_SS=1 AO_COH_VIEWS=key -- \
  --path "$P" --fixed-fps 5 --script res://tools/coherence_shots.gd -- assets/world/lagoon_base assets/world/worldtex assets/world/lagoon_keyframe "$OUT/picture" 1440 810
[ "${DRY:-0}" = 1 ] || [ -f "$OUT/picture/key.png" ] || bad="$bad picture-missing"
step speed env OUT="$OUT/speed" bash tools/perf_runner/run_perf.sh --no-toggles --only keyframe_view,floor_look_down,openwater_look_down,open_ocean_level
step parts env OUT="$OUT/parts" DRIVER=vulkan bash tools/perf_runner/run_perf.sh --no-toggles --only keyframe_view,floor_look_down
step swim env OUT="$OUT/swim" bash tools/perf_runner/run_free_swim.sh quality 3
echo "MAC RUN $([ -z "$bad" ] && echo complete || echo "INCOMPLETE:$bad") -> $OUT"
[ -z "$bad" ]
