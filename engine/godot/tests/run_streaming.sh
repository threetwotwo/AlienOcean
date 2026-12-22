#!/bin/bash
# M12 open world streaming, milestone 0.12.0 checks (core/m12_streaming/PLAN.md S1-S8). Cloud, headless.
# Needs the island world files (python3 tools/fetch_assets.py; assets.lock.json engine/godot/assets/world/island/).
# Usage: GODOT=/path/to/godot-4.7 tests/run_streaming.sh     RUN_SOAK=1 adds the 10-minute memory soak (S5) and its fault;
#        RENDER=1 adds the rendered seam check (S4R).
set -u
export GALLIVM_PERF=${GALLIVM_PERF:-no_aos_sampling}   # cloud renderer: without it Godot loses most of the bounce light (CHANGELOG 22 Dec); no effect on a real GPU
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}
OUT=${OUT:-/tmp}
rc=0
run() { local name=$1; shift; "$G" --headless ${FPS:-} --path . --script "$@" > "$OUT/$name.txt" 2>&1 || { echo "FAIL $name (see $OUT/$name.txt)"; rc=1; }
  grep -E "^(S[0-9]|W[0-9]|FLAT|RESULT|PASS|FAIL)" "$OUT/$name.txt"; }
fault() { local name=$1; shift; "$G" --headless ${FPS:-} --path . --script "$@" > "$OUT/$name.txt" 2>&1 && { echo "PLANTED FAULT $name NOT CAUGHT"; rc=1; } || echo "planted fault $name caught"; }
echo "== S1-S4, S7 streamed 4 x 4 km world, 4 routes at 25 m/s"
run open_world res://tests/test_open_world.gd -- --routes 4
for f in noparent nohold nomorph mainthread drop; do fault "open_world_$f" res://tests/test_open_world.gd -- --fault $f; done
echo "== S6 precision at 2 km and the 2.8 km corner"
FPS="--fixed-fps 60" run precision res://tests/test_precision.gd
FPS="--fixed-fps 60" fault precision_quantize res://tests/test_precision.gd -- --fault quantize
echo "== Island world in the real GameRoot (collider, ray, teleports, water depth map)"
run island_world res://tests/test_island_world.gd
if [ "${RENDER:-0}" = 1 ]; then   # needs a GPU or lavapipe + xvfb: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json RENDER=1
  echo "== S4R seams as the GPU draws them"
  run_r() { local name=$1; shift; xvfb-run -a "$G" --path . --rendering-driver vulkan --script "$@" > "$OUT/$name.txt" 2>&1; }
  run_r seams res://tests/test_seams_rendered.gd || { echo "FAIL seams (see $OUT/seams.txt)"; rc=1; }; grep -E "^(S4R|RESULT)" "$OUT/seams.txt"
  run_r seams_nomorph res://tests/test_seams_rendered.gd -- --fault nomorph && { echo "PLANTED FAULT seams_nomorph NOT CAUGHT"; rc=1; } || echo "planted fault seams_nomorph caught"
fi
if [ "${RUN_SOAK:-0}" = 1 ]; then
  echo "== S5 memory soak (10 min)"
  run memory_soak res://tests/test_memory_soak.gd
  fault memory_soak_leak res://tests/test_memory_soak.gd -- --fault leak
fi
echo "== streaming result: $([ $rc = 0 ] && echo ALL GREEN || echo FAILURES)"
exit $rc
