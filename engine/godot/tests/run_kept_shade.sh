#!/bin/bash
# The sun's shadow of what stands still, drawn once and kept (adapters/godot/kept_shade.gd): tests/test_kept_shade.gd on a real or software Vulkan, and its eight planted faults, which must fail:
# "still" (a moved stone is not noticed), "turn" (the sun's turn is not), "deep" (depths 30 cm off), "coarse" (close fish without their fine picture), "hidden" (tiles asked for while nothing is drawn), "stranger" (it does not ask for what was never named to it), "bed" (a bed of small corals is taken for any node), "load" (what is asked for while a place loads is never drawn).
#   GODOT=... [VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json] tests/run_kept_shade.sh
set -u; cd "$(dirname "$0")/.."; G="${GODOT:?set GODOT to the Godot binary}"; bad=0
X=(); command -v xvfb-run > /dev/null && [ -z "${DISPLAY:-}" ] && X=(xvfb-run -a)
for f in "" still turn deep coarse hidden stranger bed load; do
  case "$f" in load) far=--load;; coarse) far=--small;; still|deep|hidden|stranger|bed) far=--short;; *) far=;; esac      # (a planted fault: only as far as the test that has to see it)
  out=$(${X[@]+"${X[@]}"} "$G" --path . --rendering-driver vulkan --script res://tests/test_kept_shade.gd -- ${f:+--fault $f} $far 2>&1); rc=$?
  echo "== ${f:-as it is}"; echo "$out" | grep "^PASS\|^FAIL\|^KEPT_SHADE\|switching to OpenGL" | cut -c1-240
  echo "$out" | grep -q "^KEPT_SHADE" || { echo "FAIL the test did not end"; bad=1; }
  if [ -z "$f" ]; then [ $rc = 0 ] || bad=1; elif [ $rc = 0 ]; then echo "FAIL the planted fault $f was not seen"; bad=1; fi
done
echo "RUN_KEPT_SHADE $([ $bad = 0 ] && echo ALL GREEN || echo FAILURES)"; exit $bad
