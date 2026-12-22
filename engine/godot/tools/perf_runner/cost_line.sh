#!/bin/bash
# Cost line 0.2.0 (60 fps thread, 13 Dec 2026; fixed school clock 14 Dec): a cloud cost line for the build checked out here, compared with a baseline.
# Runs the perf runner on 4 stations (Vulkan, per-pass GPU timestamps, 480x270, no toggles) and tools/ws_cost.gd (ground
# shader reads/hashes per floor pixel), then tools/perf_runner/cost_line.py. About 30-40 min on a 4-core cloud machine.
# Usage: GODOT=... tools/perf_runner/cost_line.sh <out dir> [base cost_line.json]
#   cloud: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json and xvfb (XVFB="xvfb-run -a"). Baseline = the last Mac-timed build:
#   project files plans/perf/cost_line/6e84fa7/cost_line.json (6 Dec: Quality 35.7 ms, Performance 17.5 ms).
# Exit: 0 = no bar crossed (or no base), 1 = a bar crossed (see cost_line.md), 2 = a run failed.
set -u
export GALLIVM_PERF=${GALLIVM_PERF:-no_aos_sampling}   # cloud renderer: without it Godot loses most of the bounce light (CHANGELOG 22 Dec); no effect on a real GPU
cd "$(dirname "$0")/../.."
OUT=${1:?out dir}; BASE=${2:-}
mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"
G=${GODOT:?set GODOT}; X=${XVFB:-}
SHA=$(git rev-parse --short HEAD)
STATIONS=${COSTLINE_STATIONS:-keyframe_view,floor_look_down,openwater_look_down,open_ocean_level}
export AO_SAND_BAKE=${AO_SAND_BAKE:-1}
# 0.2.0 (14 Dec): fixed school clock: every station sees the schools SCHOOL_T s after their start (perf_runner --school-t), so two
# runs of one tree draw the same fish; COSTLINE_SCHOOL_T=off for the old frame-time clock (to compare with a pre-0.2.0 base)
SCHOOL_T=${COSTLINE_SCHOOL_T:-20}
ST=(); [ "$SCHOOL_T" != off ] && ST=(--school-t "$SCHOOL_T")
DRIVER=vulkan PROFILES=480x270 OUT="$OUT/perf" AO_TIMEOUT=${AO_TIMEOUT:-3000} GODOT="$G" $X bash tools/perf_runner/run_perf.sh --no-toggles --only "$STATIONS" ${ST[@]+"${ST[@]}"} > "$OUT/perf.log" 2>&1
R=$(ls "$OUT"/perf/480x270/results.json 2>/dev/null) || { echo "COSTLINE FAIL: no perf results (see $OUT/perf.log)"; exit 2; }
$X "$G" --path . --resolution 960x540 --script res://tools/ws_cost.gd -- "$OUT/ws_cost" > "$OUT/ws_cost.log" 2>&1
grep -q "^WSCOST tp" "$OUT/ws_cost.log" || { echo "COSTLINE FAIL: no ws_cost lines (see $OUT/ws_cost.log)"; exit 2; }
python3 tools/perf_runner/cost_line.py make "$R" "$OUT/ws_cost.log" --label "$(git rev-parse --abbrev-ref HEAD)" --sha "$SHA" --out "$OUT/cost_line.json" || exit 2
[ -z "$BASE" ] && { echo "COSTLINE made $OUT/cost_line.json (no base)"; exit 0; }
python3 tools/perf_runner/cost_line.py diff "$BASE" "$OUT/cost_line.json" --md "$OUT/cost_line.md" | tail -1
