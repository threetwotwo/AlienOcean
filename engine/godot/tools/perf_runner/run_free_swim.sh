#!/bin/bash
# Free swim gate run 0.1.0 (60 fps thread, 5 Dec 2026): tools/perf_runner/free_swim.gd through the Mac launcher (full screen,
# foreground), then the log check a script can't do from inside: a Metal "timeout waiting for fence" marks the run INVALID.
# Exit: 0 pass, 1 no result, 2 INVALID (GPU hang), 3 a gate bar missed.
# Usage: GODOT=... tools/perf_runner/run_free_swim.sh [performance|quality] [minutes] [extra free_swim args]
#   OUT (default /tmp/free_swim), AO_TIMEOUT (default minutes*60 + 900 s), SWIM_ENV="NAME=VALUE ..." for the game (macOS hands on only what is named)
set -u
cd "$(dirname "$0")/../.."
G=${GODOT:?set GODOT to the Godot binary}
PRESET=${1:-performance}; MIN=${2:-10}; shift $(( $# < 2 ? $# : 2 ))
OUT=${OUT:-/tmp/free_swim}/$PRESET
mkdir -p "$OUT"
export AO_TIMEOUT=${AO_TIMEOUT:-$(( ${MIN%.*} * 60 + 900 ))}
. tools/perf_runner/godot_open.sh
GODOT="$G" ao_godot_open "$OUT/godot.log" AO_UNCAPPED=1 ${SWIM_ENV:-} -- --path "$PWD" --script res://tools/perf_runner/free_swim.gd -- --out "$OUT" --preset "$PRESET" --minutes "$MIN" "$@"
rc=$?
grep -h "^FREE_SWIM" "$OUT/godot.log"
if grep -q "timeout waiting for fence" "$OUT/godot.log" "$OUT/godot.log.err" 2>/dev/null; then
  echo "FREE_SWIM INVALID: Metal fence timeout in the log (GPU hang)"; rc=2
fi
# the gate's own verdict (free_swim.gd prints FREE_SWIM FAIL when a bar is missed); the launcher's rc alone said PASS (6 Dec)
if [ $rc = 0 ] && grep -q "^FREE_SWIM FAIL" "$OUT/godot.log"; then rc=3; fi
[ -f "$OUT/free_swim.json" ] || { echo "FREE_SWIM FAIL: no free_swim.json (rc $rc)"; [ $rc = 0 ] && rc=1; }
echo "== free swim $PRESET: $([ $rc = 0 ] && echo PASS || echo "FAIL (rc $rc)")"
exit $rc
