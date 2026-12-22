#!/bin/bash
# Lit pictures of the lagoon from random swimmer places NOBODY has tuned on (22 Dec 2026, thread "Make the reef look good from anywhere").
#   tools/roam_shots.sh <out dir> [n = 5] [zone = garden] [seed]
# Without a seed it takes the next one that is not in the seed log, and writes it there with your reason (WHY="reef v102 round"): once a
# round has been judged on a seed, its places are known and later rounds need others. With a seed it films those same places again (the
# "before" of a pair, or the practice list: seed 1).
# SAME=<out dir of an earlier run> films exactly the places of that run: the "after" of a pair when the layout itself changed.
# Other settings pass through the environment: AO_REEF_DIR, AO_DRESS, AO_DRESS_OPT, AO_COH_ROAM_KEEP=key (fixed cameras too)...
# The game runs 6 s before it is held (AO_COH_SWIM; with 0.2 s the shade came out black, 22 Dec). Wait 48 frames a view (rock and sand are settled there, not at 24), TAA on, noon, style A. About 10-20 min to load in the cloud, then
# 2-4 min a view; one run at a time (14 GB). Godot: GODOT=<binary>.
set -eu
export GALLIVM_PERF=${GALLIVM_PERF:-no_aos_sampling}   # cloud renderer: without it Godot loses most of the bounce light (CHANGELOG 22 Dec); no effect on a real GPU
OUT=$(realpath -m "$1"); N=${2:-5}; ZONE=${3:-garden}; SEED=${4:-}
LOG=${SEED_LOG:-/mnt/project-files/plans/look/roam/SEEDS.tsv}; G=${GODOT:-/home/user/gd/godot}
SAME=${SAME:-}; [ -n "$SAME" ] && SAME=$(realpath "$SAME/views.json")
if [ -z "$SEED" ] && [ -z "$SAME" ]; then
  [ -f "$LOG" ] || { echo "no seed log at $LOG: give a seed" >&2; exit 1; }
  SEED=$(( $(cut -f1 "$LOG" | grep -E '^[0-9]+$' | sort -n | tail -1) + 1 ))
  printf '%s\t%s\t%s\t%s\n' "$SEED" "$(date -u +%F)" "$ZONE:$N" "${WHY:-not said}" >> "$LOG"
fi
if [ -n "$SAME" ]; then echo "the places of $SAME -> $OUT"; else echo "seed $SEED, $N views in the $ZONE zone -> $OUT"; fi
[ "${DRY:-0}" = 1 ] && exit 0
cd "$(dirname "$0")/.."; mkdir -p "$OUT"
[ -f /opt/lavapipe/lvp_icd.json ] && export VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json
export AO_STYLE=${AO_STYLE:-nemo} AO_TAA=${AO_TAA:-1} AO_HOUR=${AO_HOUR:-12} AO_COH_SWIM=${AO_COH_SWIM:-6} AO_COH_SETTLE=${AO_COH_SETTLE:-48} AO_COH_SS=${AO_COH_SS:-1.5} AO_COH_ROAM="${SAME:+@$SAME}"; [ -n "$SAME" ] || AO_COH_ROAM="$SEED:$ZONE:$N"
xvfb-run -a "$G" --path . --rendering-driver vulkan --fixed-fps 5 --script res://tools/coherence_shots.gd -- assets/world/lagoon_base assets/world/worldtex assets/world/lagoon_keyframe "$OUT" ${SIZE:-960 540} > "$OUT/run.log" 2>&1
python3 tests/roam_check.py "$OUT" --json "$OUT/measures.json"
