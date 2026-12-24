#!/bin/bash
# Perf runner 0.1.0: plays the test level by itself and measures every station, full screen at native resolution by default (Gary 28 Nov: every run full screen).
# Usage: tools/perf_runner/run_perf.sh [extra perf_runner args, e.g. --only floor_look_down --no-toggles]
#   DRIVER=vulkan: run on Vulkan (MoltenVK on a Mac) with Godot's per-pass GPU timestamps (--gpu-profile): the native Metal
#   driver has no GPU timestamps, so only Vulkan gives gpu_ms and the per-pass table (gpu_passes). Default: the project's driver.
#   PROFILES="fullscreen" (default) | "window" | "WxH"     GODOT=/path/to/Godot (default: ../Godot_4.7 beside the repo, then /Applications)
# Output: <repo>/playtest_reports/perf/<UTC stamp>/ (results.json per profile, PNGs, summary.md, report.html). Prints the folder.
#   Launch: through godot_open.sh (open -W -n -a Godot.app on the Mac), so the window opens full screen at once, never small.
set -u
cd "$(dirname "$0")/../.."                       # engine/godot
. tools/perf_runner/godot_open.sh
REPO="$(cd ../.. && pwd)"
G=${GODOT:-}
[ -z "$G" ] && [ -x "$REPO/../Godot_4.7/Godot.app/Contents/MacOS/Godot" ] && G="$REPO/../Godot_4.7/Godot.app/Contents/MacOS/Godot"
[ -z "$G" ] && [ -x /Applications/Godot.app/Contents/MacOS/Godot ] && G=/Applications/Godot.app/Contents/MacOS/Godot
[ -z "$G" ] && { echo "Godot not found: set GODOT"; exit 2; }
STAMP=$(date -u +%Y-%m-%dT%H-%M-%SZ)
OUT=${OUT:-$REPO/playtest_reports/perf/$STAMP}
mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"   # absolute: the launched Godot starts in /
dirs=(); bad=0
for p in ${PROFILES:-fullscreen}; do
  case $p in
    window) flags=(--windowed --resolution 960x540) ;;
    fullscreen) flags=(--fullscreen) ;;
    *) flags=(--windowed --resolution "$p") ;;
  esac
  envs=(); [ -n "${DRIVER:-}" ] && { flags+=(--rendering-driver "$DRIVER" --gpu-profile); envs+=(AO_GPU_MARKS=1); }
  for v in BENCH AO_SEA_PROF AO_DEPTH_ONLY MTL_SHADER_VALIDATION MTL_DEBUG_LAYER AO_RENDER_SIZE AO_SCALE AO_PRESET AO_SHADOW_SIZE AO_SHADOW_Q AO_SHADOW_SPLITS; do [ -n "${!v:-}" ] && envs+=("$v=${!v}"); done   # open passes no env by itself
  mkdir -p "$OUT/$p"
  GODOT="$G" ao_godot_open "$OUT/$p/godot.log" ${envs[@]+"${envs[@]}"} -- --path "$PWD" ${flags[@]+"${flags[@]}"} --script ${PERF_SCRIPT:-res://tools/perf_runner/perf_runner.gd} -- --out "$OUT/$p" --label "$p" $([ "$p" != fullscreen ] && echo --windowed) "$@"
  echo "== $p: exit $?"; grep -E "^(PERF|TOGGLE)" "$OUT/$p/godot.log" | cut -c1-150
  if grep -q "SCRIPT ERROR" "$OUT/$p/godot.log"; then echo "SCRIPT ERRORS in $OUT/$p/godot.log"; grep -A3 "SCRIPT ERROR" "$OUT/$p/godot.log" | head -20; fi
  # a Metal GPU hang ("timeout waiting for fence") makes every later frame a flat ~7 ms: the whole profile is invalid
  if grep -q "timeout waiting for fence" "$OUT/$p/godot.log"; then
    echo "INVALID $p: GPU hang (timeout waiting for fence) in godot.log; numbers not kept"; touch "$OUT/$p/INVALID_gpu_hang"; bad=1; continue
  fi
  # a GPU that stops drawing without a fence line leaves stations or toggle sides at ~7 ms (the CPU loop alone): invalid too
  if [ -f "$OUT/$p/results.json" ] && ! python3 tools/perf_runner/frozen_check.py "$OUT/$p/results.json" > "$OUT/$p/frozen_check.txt"; then
    echo "INVALID $p: frozen GPU frames; numbers not kept"; head -5 "$OUT/$p/frozen_check.txt"; touch "$OUT/$p/INVALID_frozen"; bad=1; continue
  fi
  if [ -f "$OUT/$p/results.json" ]; then dirs+=("$OUT/$p"); else bad=1; fi
done
[ ${#dirs[@]} -gt 0 ] && python3 tools/perf_runner/summarize.py "${dirs[@]}" --out "$OUT" > /dev/null && echo "summary: $OUT/summary.md  page: $OUT/report.html"
echo "$OUT"
exit $bad
