#!/bin/bash
# Film of a puzzle room as its swimmer sees it: tests/film_puzzle.sh PLACE WHO OUTDIR FROM TO [every nth step] [w h]     (cloud: lavapipe. The game still steps 60 times a second; only FPS (15) pictures a second are drawn, so nothing is drawn that isn't kept)
set -u
cd "$(dirname "$0")/.."; G=${GODOT:?set GODOT}; P=$1 W=$2 O=$3 A=$4 B=$5 N=${6:-1} X=${7:-960} Y=${8:-540}; mkdir -p "$O"
export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-/opt/lavapipe/lvp_icd.json} GALLIVM_PERF=no_aos_sampling
xvfb-run -a -s "-screen 0 1280x720x24" "$G" --path . --rendering-driver vulkan --fixed-fps ${FPS:-15} --script res://tests/test_puzzle.gd -- --place "$P" --who "$W" --film "$O" --every "$N" --size "$X" "$Y" --cut "$A" "$B" --secs ${SECS:-60} --out "$O/run.json" ${MORE:-} > "$O/log.txt" 2>&1
