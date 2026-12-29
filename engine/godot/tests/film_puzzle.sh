#!/bin/bash
# Film of a puzzle room as its swimmer sees it: tests/film_puzzle.sh PLACE WHO OUTDIR FROM TO [every nth step] [w h]     (cloud: lavapipe; one second of film = about 15 pictures at every 4)
set -u
cd "$(dirname "$0")/.."; G=${GODOT:?set GODOT}; P=$1 W=$2 O=$3 A=$4 B=$5 N=${6:-4} X=${7:-960} Y=${8:-540}; mkdir -p "$O"
export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-/opt/lavapipe/lvp_icd.json} GALLIVM_PERF=no_aos_sampling
xvfb-run -a -s "-screen 0 1280x720x24" "$G" --path . --rendering-driver vulkan --fixed-fps 60 --script res://tests/test_puzzle.gd -- --place "$P" --who "$W" --film "$O" --every "$N" --size "$X" "$Y" --cut "$A" "$B" --secs 60 --out "$O/run.json" > "$O/log.txt" 2>&1
