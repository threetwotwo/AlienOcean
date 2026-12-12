#!/bin/bash
# Nightly run (test audit, 28 Nov 2026; the 1.0.0 soak added 4 Dec): every cloud suite on the current checkout, one summary line per suite and a final
# NIGHTLY GREEN / NIGHTLY RED line. Cloud only (lavapipe Vulkan + xvfb for the GPU checks). Fetches Godot 4.7 if GODOT is unset
# (GODOT_VERSION=4.8 fetches 4.8-stable instead: engine upgrade test, 12 Dec 2026; 4.8 game renders exceed the cloud memory, plans/godot48/).
# Usage: tests/nightly.sh [out_dir]        exit 0 = green.  Speed checks report only here (AO_TIMING_GATE unset).
set -u
cd "$(dirname "$0")/.."
OUT=${1:-/tmp/ao_nightly_$(date -u +%Y%m%dT%H%M%SZ)}
mkdir -p "$OUT"
if [ -z "${GODOT:-}" ]; then
  GD=${GODOT_DIR:-/tmp/ao_godot}
  GV=${GODOT_VERSION:-4.7}
  if [ ! -x "$GD/Godot_v$GV-stable_linux.x86_64" ]; then
    mkdir -p "$GD"
    curl -sSL -o "$GD/g.zip" https://github.com/godotengine/godot-builds/releases/download/$GV-stable/Godot_v$GV-stable_linux.x86_64.zip && (cd "$GD" && unzip -o -q g.zip)
  fi
  GODOT="$GD/Godot_v$GV-stable_linux.x86_64"
fi
export GODOT
[ -x "$GODOT" ] || { echo "NIGHTLY RED: no Godot binary"; exit 2; }
export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-/opt/lavapipe/lvp_icd.json}
export XVFB=${XVFB:-"xvfb-run -a"}
G="$GODOT"
python3 ../../tools/fetch_assets.py --root "${ASSET_ROOT:-/mnt/project-files}" > "$OUT/assets.txt" 2>&1 || echo "assets: $(tail -1 "$OUT/assets.txt")"
"$G" --headless --path . --import > "$OUT/import.log" 2>&1
rc=0; lines=()
suite() {   # suite NAME command...   (output to OUT/NAME.txt; records the time and result)
  local name=$1; shift; local t0=$SECONDS
  if "$@" > "$OUT/$name.txt" 2>&1; then lines+=("PASS $name ($((SECONDS - t0)) s)"); else lines+=("FAIL $name ($((SECONDS - t0)) s): $(grep -E "FAIL|NOT CAUGHT" "$OUT/$name.txt" | head -3 | tr '\n' ' ' | cut -c1-300)"); rc=1; fi
}
suite run_all env OUT="$OUT/run_all" bash -c 'mkdir -p "$OUT"; bash tests/run_all.sh 2 60'
suite fft_sea $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_fft_sea.gd
suite bloom env OUT="$OUT" bash tests/run_bloom.sh
suite cortao env OUT="$OUT" bash tests/run_cortao.sh
suite look_check env OUT="$OUT/look" bash tests/run_look_check.sh
suite soak env OUT="$OUT" bash tests/run_soak.sh
echo "== NIGHTLY $(git rev-parse --short HEAD) $(git log -1 --format=%s | cut -c1-70)"
for l in "${lines[@]}"; do echo "$l"; done
grep -h "^REPORT" "$OUT"/run_all/*.txt "$OUT"/run_all.txt 2>/dev/null | sort -u | head -5
echo "NIGHTLY $([ $rc = 0 ] && echo GREEN || echo RED)  logs: $OUT"
exit $rc
