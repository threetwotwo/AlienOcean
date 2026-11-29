#!/bin/bash
# Bisect bench 0.1.0 (test level thread, 28 Nov 2026): runs the full-screen bench (run_benchmark.command's run) at each commit
# given, in this checkout, and prints each commit's BENCH rows side by side, to find which merge added frame time.
# Usage (repo root, clean tree): engine/godot/tools/perf_runner/bisect_bench.sh 133ea90 221182a 018278c c454dcb eb9b775 adb7c58
# Each commit: checkout (detached), import, bench x2 (the second run is kept: the first warms the shader cache). Ends back on
# the branch it started on. Output: playtest_reports/bisect_<utc>/<commit>.log and summary.txt.
set -u
# run from a copy: checking out an older commit removes or changes this file under a running bash
# (the launcher too: older commits don't have godot_open.sh, which opens the bench full screen through LaunchServices)
if [ -z "${BISECT_COPY:-}" ]; then cp "$0" /tmp/ao_bisect_bench.sh; cp "$(dirname "$0")/godot_open.sh" /tmp/ao_godot_open.sh; BISECT_COPY=1 exec bash /tmp/ao_bisect_bench.sh "$@"; fi
. /tmp/ao_godot_open.sh
cd "$(git rev-parse --show-toplevel)"
if [ -n "$(git status --porcelain --untracked-files=no)" ]; then echo "tree not clean: commit or stash first"; exit 1; fi
[ -n "${GODOT:-}" ] || GODOT="$(cd .. && pwd)/Godot_4.7/Godot.app/Contents/MacOS/Godot"
[ -x "$GODOT" ] || GODOT="/Applications/Godot.app/Contents/MacOS/Godot"
START=$(git rev-parse --abbrev-ref HEAD); [ "$START" = "HEAD" ] && START=$(git rev-parse HEAD)
OUT="$PWD/playtest_reports/bisect_$(date -u +%Y%m%dT%H%M%SZ)"; mkdir -p "$OUT"
for c in "$@"; do
  git checkout -q --detach "$c" || { echo "$c: checkout failed" | tee -a "$OUT/summary.txt"; continue; }
  "$GODOT" --headless --path engine/godot --import > "$OUT/$c.import.log" 2>&1
  for run in 1 2; do ao_godot_open "$OUT/$c.$run.log" AO_BENCH=1 -- --path "$PWD/engine/godot" res://scenes/test_level.tscn; done
  cp "$OUT/$c.2.log" "$OUT/$c.log"
  # the kept run is invalid on a Metal GPU hang (fence line) or when the bench flagged it (frozen 7.2 ms rows, flat rows)
  flag=""; grep -q "timeout waiting for fence" "$OUT/$c.log" && flag=" INVALID: GPU hang (timeout waiting for fence)"
  grep -qi "BENCH.*invalid" "$OUT/$c.log" && flag=" INVALID: $(grep -i "BENCH.*invalid" "$OUT/$c.log" | head -1 | cut -c1-100)"
  { echo "== $c $(git log -1 --format=%s "$c" | cut -c1-70)$flag"; grep "^BENCH" "$OUT/$c.log"; } | tee -a "$OUT/summary.txt"
done
git checkout -q "$START"
echo "summary: $OUT/summary.txt"
