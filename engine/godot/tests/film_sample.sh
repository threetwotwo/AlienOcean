#!/bin/bash
# Film of one visitor of tests/test_sample.gd as she sees it: GODOT=... tests/film_sample.sh gentle|quick|capture WHO OUTDIR FROM TO [--cut FROM TO ...]     (cloud: lavapipe; 15 pictures a second)
set -u
cd "$(dirname "$0")/.."; export AO_SAMPLE=$1 VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-/opt/lavapipe/lvp_icd.json} GALLIVM_PERF=no_aos_sampling; W=$2 O=$3 A=$4 B=$5; shift 5; X=${X:-960} Y=${Y:-540}; mkdir -p "$O"
exec xvfb-run -a -s "-screen 0 1280x720x24" "${GODOT:?set GODOT}" --path . --rendering-driver vulkan --fixed-fps ${FPS:-15} --script res://tests/test_sample.gd -- --place loop_one --who "$W" --film "$O" --every ${EVERY:-1} --size "$X" "$Y" --cut "$A" "$B" "$@" --secs 170 --out "$O/run.json" > "$O/log.txt" 2>&1
