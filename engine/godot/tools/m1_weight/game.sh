#!/bin/bash
# The whole lagoon on the stand-in M1 driver: no picture, but the processor's part of a frame in real ms (the fish's loop 5 to 7 here, 6.6 on the M1 Pro), and with FULL=1 the weight of every material.
# Usage: GODOT=... tools/m1_weight/game.sh OUT [stations: keyframe_view,garden_close]     S=other script (perf_runner's arguments), X="more arguments", SE / ME settle and measure (3 s), T timeout (900 s)
cd "$(dirname "$0")/../.."; . tools/m1_weight/env.sh; O=${1:?OUT}; mkdir -p "$O"; O="$(cd "$O" && pwd)"
[ "${FULL:-0}" = 1 ] && export AGX_MESA_DEBUG=shaderdb || export AGX_STUB_FS=1      # stub: the pixel programs are left empty, so nothing waits for the compiler
AO_PRESET=quality AO_WINDOWED=1 AO_STYLE=nemo timeout ${T:-900} xvfb-run -a -s "-screen 0 2800x1800x24" env LD_PRELOAD=$AGX_SHIM "$GODOT" --path . --rendering-driver vulkan --windowed --resolution ${RES:-1440x900} \
  --script ${S:-res://tools/perf_runner/perf_runner.gd} -- --out "$O" --windowed --stations res://tools/perf_runner/stations_mac_session.json --only ${2:-keyframe_view,garden_close} --settle ${SE:-3} --measure ${ME:-3} --no-toggles ${X:-} > "$O/log.txt" 2>&1
echo "exit $?"; grep "^PERF\|SCRIPT ERROR" "$O/log.txt" | sort | uniq -c | head
