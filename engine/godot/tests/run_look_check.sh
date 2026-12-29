#!/bin/bash
# Look checks that read the rendered image (tests/look_check.py LC1-LC3), with their planted faults. Needs a GPU renderer:
# cloud = VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json + XVFB="xvfb-run -a". Needs the lagoon and fish assets and the approved
# frames (python3 tools/fetch_assets.py). 5 renders, about 35-40 min on a 4-core cloud machine. exit 0 = all green.
#   LC1 approved look: the waterline views (tools/waterline_shots.gd, Gary's two 28 Nov views, 3 frames each) and the school
#       from above, against approved frames in assets/look_refs/ (assets.lock.json). Validated against the real fault: the
#       refraction before PR #186 (233692c) changes 18-24 blocks by 15-19 delta E; reruns of one build change none.
#       Planted fault here: a 30 % copy of each frame 40 px lower (the shape of the ghost) must FAIL.
#       A deliberate look change: LOOK_REFS_UPDATE=1 tests/run_look_check.sh re-approves; upload the new frames to the project
#       files (plans/look_refs/), update their md5 in assets.lock.json, and show the before/after in the PR.
#       Since 24 Dec also the lagoon's key view (lagoon_key.png: corals, rocks, sand and grass, without the girl and the fish, which move and are
#       redone more often): the views above show no coral, so they stayed green whatever happened to the reef.
#       Planted fault for the corals: the same view, same run, with the reef's colour ramp off must FAIL.
#   LC2 fish camouflage: tools/school_film.gd scene "above", fish shown / hidden / mask; planted fault: every fish
#       60 % dissolved into the water behind it must FAIL.
#   LC3 flashes: the waterline bursts; planted fault: a 0.3 spike in one block must FAIL.
set -u
export GALLIVM_PERF=${GALLIVM_PERF:-no_aos_sampling}   # cloud renderer: without it Godot loses most of the bounce light (CHANGELOG 22 Dec); no effect on a real GPU
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}
X=${XVFB:-}
OUT=${OUT:-/tmp}/look_check
rm -rf "$OUT"; mkdir -p "$OUT"   # a frame left by an earlier run would be judged in place of one that failed to render
rc=0
python3 ../../tools/fetch_assets.py --check > "$OUT/assets.txt" 2>&1 || { echo "FAIL assets missing: run tools/fetch_assets.py first"; tail -1 "$OUT/assets.txt"; exit 1; }
REFS=assets/look_refs
# The sun shadow's soft filter is pinned at medium (AO_SHADOW_Q=3) for the waterline render: on the cloud's CPU renderer
# (lavapipe) the Quality preset's high filter (#257) costs about 3 GB more (11.9 GB at the sand bake vs 8.8 GB, same build;
# Godot bakes the filter's sample counts into every scene shader, so llvmpipe's JIT keeps a far longer shadow loop for each
# pipeline), and the full render passed the 12.5 GB limit (nightly 29 Nov). The approved frames were made at medium (#240, #248).
# Cloud peaks: 5ccb6f3 (before #257) 11.9 GB; main c5e6abe with this pin 12.46 GB (completes, but little headroom).
render_wl() {
  AO_LC=1 AO_SHADOW_Q=3 $X "$G" --path . --rendering-driver vulkan --fixed-fps 30 --script res://tools/waterline_shots.gd -- --out "$OUT/wl" --burst 3 --w 960 --h 624 > "$OUT/wl.log" 2>&1 || { echo "FAIL waterline render"; rc=1; }
}
render_school() {   # name env...
  local n=$1; shift
  env AO_LC=1 "$@" $X "$G" --path . --rendering-driver vulkan --fixed-fps 30 --script res://tools/school_film.gd -- assets/world/lagoon_base "$OUT/sc_$n" above > "$OUT/sc_$n.log" 2>&1 || { echo "FAIL school render $n"; rc=1; }
}
render_key() {   # the reef: noon of day 0, sea at its mean level, the world held still
  env AO_HOUR=12 AO_DAY=0 AO_SCALE=0.5 AO_SHADOW_Q=3 AO_COH_SETTLE=60 AO_COH_BARE=1 AO_COH_VIEWS=key AO_COH_FAULT=coralpaint $X "$G" --path . --rendering-driver vulkan --fixed-fps 5 --script res://tools/coherence_shots.gd -- assets/world/lagoon_base assets/world/worldtex assets/world/lagoon_keyframe "$OUT/key" 960 540 > "$OUT/key.log" 2>&1 || { echo "FAIL lagoon key render"; rc=1; }
}
render_wl
mkdir -p "$OUT/new"; cp "$OUT"/wl/wl_*.png "$OUT/new/"
python3 tests/look_check.py flash "$OUT/wl" | grep -E "^(PASS|FAIL)"; [ "${PIPESTATUS[0]}" = 0 ] || rc=1
if python3 tests/look_check.py flash "$OUT/wl" --fault > /dev/null; then echo "LC3 PLANTED FAULT spike NOT CAUGHT"; rc=1; else echo "LC3 planted fault spike caught"; fi
render_school shown; render_school hidden SCHOOL_HIDE_FISH=1; render_school mask SCHOOL_MASK_FISH=1
cp "$OUT/sc_shown/f_0060.png" "$OUT/new/school_above_f0060.png" 2>/dev/null
render_key
if grep -a "KEPT SHADE: stays off" "$OUT/key.log"; then echo "FAIL the kept sun shade is not used in the lagoon: name what stands beside the place with KeptShade.take(root)"; rc=1; fi      # (29 Dec: its reef was not named and lost its shadows)
cp "$OUT/key/key.png" "$OUT/new/lagoon_key.png" 2>/dev/null
if [ "${LOOK_REFS_UPDATE:-0}" = 1 ]; then python3 tests/look_check.py ref "$OUT/new" "$REFS" --update; fi
python3 tests/look_check.py ref "$OUT/new" "$REFS" --save-map "$OUT" | grep -E "^(PASS|FAIL)"; [ "${PIPESTATUS[0]}" = 0 ] || rc=1
python3 - "$OUT" <<'EOF2'
import sys, os, glob
import numpy as np
from PIL import Image
o = sys.argv[1]; d = os.path.join(o, "new_fault"); os.makedirs(d, exist_ok=True)
for p in glob.glob(os.path.join(o, "new", "*.png")):
    s = np.asarray(Image.open(p).convert("RGB")).astype(np.float32)
    g = np.roll(s, 40, axis=0)
    Image.fromarray(np.clip(0.7 * s + 0.3 * g, 0, 255).astype(np.uint8)).save(os.path.join(d, os.path.basename(p)))
EOF2
if python3 tests/look_check.py ref "$OUT/new_fault" "$REFS" > /dev/null; then echo "LC1 PLANTED FAULT ghost NOT CAUGHT"; rc=1; else echo "LC1 planted fault ghost caught"; fi
mkdir -p "$OUT/coral_fault" "$OUT/coral_ref"; cp "$REFS/lagoon_key.png" "$OUT/coral_ref/"; cp "$OUT/key/key_fault.png" "$OUT/coral_fault/lagoon_key.png" 2>/dev/null
if python3 tests/look_check.py ref "$OUT/coral_fault" "$OUT/coral_ref" | grep -E "^FAIL LC1 approved look, lagoon_key" > /dev/null; then echo "LC1 planted fault coral paint caught"; else echo "LC1 PLANTED FAULT coral paint NOT CAUGHT"; rc=1; fi
python3 tests/look_check.py contrast "$OUT/sc_shown" "$OUT/sc_hidden" "$OUT/sc_mask" | grep -E "^(PASS|FAIL)"; [ "${PIPESTATUS[0]}" = 0 ] || rc=1
if python3 tests/look_check.py contrast "$OUT/sc_shown" "$OUT/sc_hidden" "$OUT/sc_mask" --fault > /dev/null; then echo "LC2 PLANTED FAULT dissolved fish NOT CAUGHT"; rc=1; else echo "LC2 planted fault dissolved fish caught"; fi
echo "== LOOK CHECK result: $([ $rc = 0 ] && echo ALL GREEN || echo FAILURES)"
exit $rc
