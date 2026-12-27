#!/bin/bash
# Does a Mac survive a place's first pictures? (27 Dec 2026, speed thread; layer.c says what is counted and why.) Loads the place, counts its first pictures as Godot's Metal driver would, and stops.
# Usage: GODOT=... tools/perf_runner/handover_count/run.sh [profile, default the calm garden] [views]    MOST=48 (KB a picture; the Mac's buffer holds 64)    AO_FIRST_PICTURE=0: the way it was, must fail
# PASS = no picture takes more than MOST and none overruns. Needs libvulkan-dev and gcc; about 3 minutes and 9 GB in the cloud.
set -u
H="$(cd "$(dirname "$0")" && pwd)"; cd "$H/../../.."; : "${GODOT:?set GODOT to the Godot binary}"
P=${1:-res://sandboxes/calm_garden/profile.json}; V=${2:-res://tools/perf_runner/views_calm_garden.json}; O=${OUT:-$(mktemp -d)}; mkdir -p "$O"; N=${PICTURES:-26}
[ -f /usr/include/vulkan/vk_layer.h ] || { echo "FAIL HC0 libvulkan-dev is missing"; exit 1; }
gcc -O2 -shared -fPIC -o "$O/libhandover.so" "$H/layer.c" || exit 1
echo '{"file_format_version":"1.0.0","layer":{"name":"VK_LAYER_AO_handover","type":"GLOBAL","library_path":"'"$O"'/libhandover.so","api_version":"1.3.275","implementation_version":"1","description":"counts uniform sets","functions":{"vkGetInstanceProcAddr":"handover_instance","vkGetDeviceProcAddr":"handover_device"}}}' > "$O/layer.json"
export VK_LAYER_PATH="$O" VK_INSTANCE_LAYERS=VK_LAYER_AO_handover AO_HANDOVER_OUT="$O/pictures.txt" AO_FRAME_MARK=1 AO_WINDOWED=1 AO_UNCAPPED=1; rm -f "$O/pictures.txt"
X=""; [ -z "${DISPLAY:-}" ] && X="xvfb-run -a -s '-screen 0 1280x800x24'"
setsid bash -c "exec $X '$GODOT' --path . --rendering-driver vulkan --windowed --resolution 640x360 --script res://tools/perf_runner/place_time.gd -- --record '$P' --views '$V' --out '$O' --secs 0.1 --questions none --windowed --count" > "$O/godot.log" 2>&1 & G=$!
for i in $(seq 280); do sleep 2; [ "$(grep -c '^picture' "$O/pictures.txt" 2>/dev/null)" -ge "$N" ] 2>/dev/null && break; kill -0 $G 2>/dev/null || break; done
kill -- -$G 2>/dev/null; wait $G 2>/dev/null
grep -m3 "SCRIPT ERROR\|Parse Error" "$O/godot.log"
awk -v most="${MOST:-48}" -v n="$N" '/^OVERRUN/ {over++; print} /^picture/ {c++; k = $8 / 1024; if (k > top) {top = k; at = $2; ones = $10}}
	END { ok = c >= n; printf "%s  HC1 the first pictures were drawn  (%d of %d)\n", ok ? "PASS" : "FAIL", c, n; b = over == 0; printf "%s  HC2 none writes past the Mac'"'"'s buffer  (%d do)\n", b ? "PASS" : "FAIL", over
	d = top <= most; printf "%s  HC3 the fullest leaves room  (picture %d takes %.1f of 64 KB, at most %d; %d sets of 8 bytes)\n", d ? "PASS" : "FAIL", at, top, most, ones; exit !(ok && b && d) }' "$O/pictures.txt"
