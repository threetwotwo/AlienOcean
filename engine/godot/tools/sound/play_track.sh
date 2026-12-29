#!/bin/bash
# Mixes a kept track to a wav: play_track.sh in.track out.wav   (env as tools/sound/play_track.gd: ONLY, WITHOUT, EVENTS, AO_SOUND_LEVEL=home: 6 dB softer; MUSIC=1). GODOT = the Godot binary.
# The same project with a picture of 64 x 36 (a movie is as large as the project says, and 960 x 540 of nothing took nine tenths of the time)
set -eu
R=$(cd "$(dirname "$0")/../.." && pwd); T=$(realpath "$1"); O=$(realpath -m "$2"); L=$(mktemp -d); trap 'rm -rf "$L"' EXIT
for f in "$R"/* "$R"/.godot; do case $(basename "$f") in project.godot) ;; *) ln -s "$f" "$L/";; esac; done
sed -e '/^window\/size/d' -e 's/^\[display\]/[display]\nwindow\/size\/viewport_width=64\nwindow\/size\/viewport_height=36/' "$R/project.godot" > "$L/project.godot"
grep -q '^\[display\]' "$L/project.godot" || printf '\n[display]\nwindow/size/viewport_width=64\nwindow/size/viewport_height=36\n' >> "$L/project.godot"
V=/opt/lavapipe/lvp_icd.json; [ -f $V ] && export VK_ICD_FILENAMES=$V
TRACK=$T xvfb-run -a "${GODOT:?set GODOT}" --path "$L" --rendering-driver vulkan --windowed --fixed-fps 60 --write-movie "$L/a.avi" --script res://tools/sound/play_track.gd 2>&1 | grep -E "PLAYED|SCRIPT ERROR|Parse Error|at: .*sound" | head -12 || true
ffmpeg -v error -y -i "$L/a.avi" -vn -ss 3.35 -c:a pcm_s16le "$O"
