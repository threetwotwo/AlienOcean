#!/bin/bash
# Scene coherence rows LC4 (tests/look_check.py coherence; rubric plans/look/COHERENCE.md, Gary 12 Dec 2026: 10/10 = coherence).
# Renders the five scene cameras through the game (tools/coherence_shots.gd: frame + class mask + depth), measures C1/C2/C3/C4/C7
# against the key frame target, then renders the planted fault (AO_COH_FAULT=warmrock: rocks unshaded warm, outside the water)
# and requires LC4 to name the rock. Cloud: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json XVFB="xvfb-run -a"; about 40 min.
# Needs assets (python3 tools/fetch_assets.py) and the target frame (TARGET, default the project files v7c).
# Exit 0 = the planted fault is caught. The scene's own LC4 result is REPORTED, not gated, until the rubric is frozen after
# calibration (COHERENCE.md "Status").
set -u
export GALLIVM_PERF=${GALLIVM_PERF:-no_aos_sampling}   # cloud renderer: without it Godot loses most of the bounce light (CHANGELOG 22 Dec); no effect on a real GPU
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}
X=${XVFB:-}
OUT=${OUT:-/tmp}/coherence
TARGET=${TARGET:-/mnt/project-files/papers/process/art_bible/style_level/keyframe/key_frame_v7_1080.png}
A="assets/world/lagoon_base assets/world/worldtex assets/world/lagoon_keyframe"
mkdir -p "$OUT"; rc=0
$X "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tools/coherence_shots.gd -- $A "$OUT/scene" 960 540 > "$OUT/scene.log" 2>&1 || { echo "FAIL scene render"; exit 1; }
python3 tests/look_check.py coherence "$OUT/scene" "$TARGET" --json "$OUT/scene.json" | grep -E "^(PASS|FAIL)"
AO_COH_FAULT=warmrock AO_COH_VIEWS=key $X "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tools/coherence_shots.gd -- $A "$OUT/fault" 960 540 > "$OUT/fault.log" 2>&1 || { echo "FAIL fault render"; exit 1; }
if python3 tests/look_check.py coherence "$OUT/fault" "$TARGET" --views key | grep -E "^FAIL LC4 key:.*C1 rock" > /dev/null; then
  echo "LC4 planted fault warmrock caught"
else
  echo "LC4 PLANTED FAULT warmrock NOT CAUGHT"; rc=1
fi
echo "== COHERENCE result: $([ $rc = 0 ] && echo planted fault caught || echo FAILURES)"
exit $rc
