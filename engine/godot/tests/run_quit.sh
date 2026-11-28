#!/bin/bash
# Quit check (perf thread, 28 Nov 2026): the game must quit without crashing (every Mac quit aborted, plans/perf/quit_crash).
# 1. No GDScript lambda handed to a GPU callback (RenderingServer.call_on_render_thread, RenderingDevice.*_get_data_async):
#    such a callback can run after the scene is freed (Godot answers in-flight read backs while it closes the window), and a
#    lambda runs on a freed node where a bound method is skipped. Planted fault: a file with one must be caught.
# 2. The game opened as a player would (main scene, full screen on the Mac), read backs started, quit: exit code 0.
#    Needs a GPU and a window (Mac, or xvfb + vulkan in the cloud).
# Usage: GODOT=/path/to/godot tests/run_quit.sh     exit 0 = pass
set -u
cd "$(dirname "$0")/.."
rc=0
lint() {   # prints offending lines; exit 1 if any
	grep -rnE "(call_on_render_thread|_get_data_async)\(.*func[ (]" --include=*.gd "$@" && return 1 || return 0
}
if lint adapters core look fish tools scenes 2>/dev/null; then echo "QUIT lambda lint: no lambda handed to a GPU callback"; else echo "QUIT lambda lint FAILED (lines above)"; rc=1; fi
T=$(mktemp -d); printf 'func f():\n\tRenderingServer.call_on_render_thread(func(): print(1))\n' > "$T/bad.gd"
if lint "$T" >/dev/null; then echo "QUIT lambda lint planted fault NOT CAUGHT"; rc=1; else echo "QUIT lambda lint planted fault caught"; fi
G=${GODOT:-}
if [ -n "$G" ]; then
	for fr in 30 90; do
		"$G" --path . --script res://tools/quit_check.gd -- --frames $fr > "$T/quit_$fr.txt" 2>&1
		q=$?
		if [ $q = 0 ] && grep -q "QUIT CHECK" "$T/quit_$fr.txt"; then echo "QUIT after $fr frames: clean (exit 0)"; else echo "QUIT after $fr frames: FAILED (exit $q, log $T/quit_$fr.txt)"; rc=1; fi
	done
fi
exit $rc
