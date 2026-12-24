#!/bin/bash
# The sun's light worked out once per picture (look/sun_screen.glsl): tests/test_sun_screen.gd on a real or software Vulkan, and its two planted faults,
# which must fail: "late" (the light of the frame before) and "shift" (its neighbour's light).
#   GODOT=... [VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json] tests/run_sun_screen.sh
set -u; cd "$(dirname "$0")/.."; G="${GODOT:?set GODOT to the Godot binary}"; export GALLIVM_PERF="${GALLIVM_PERF:-no_aos_sampling}"; bad=0
X=(); command -v xvfb-run > /dev/null && [ -z "${DISPLAY:-}" ] && X=(xvfb-run -a)
for f in "" late shift; do
  out=$("${X[@]}" "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_sun_screen.gd -- ${f:+--fault $f} 2>&1); rc=$?
  echo "== ${f:-as it is}"; echo "$out" | grep "^PASS\|^FAIL\|^SUN_SCREEN\|switching to OpenGL" | cut -c1-240
  echo "$out" | grep -q "^SUN_SCREEN" || { echo "FAIL the test did not end"; bad=1; }
  if [ -z "$f" ]; then [ $rc = 0 ] || bad=1; elif [ $rc = 0 ]; then echo "FAIL the planted fault $f was not seen"; bad=1; fi
done
echo "RUN_SUN_SCREEN $([ $bad = 0 ] && echo ALL GREEN || echo FAILURES)"; exit $bad
