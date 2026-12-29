#!/bin/bash
# One room, one swimmer, several moments of the river's breath, four at a time: tests/puzzle_matrix.sh PLACE WHO "PHASES" [more args]      prints who reached the goal, and when
set -u; cd "$(dirname "$0")/.."; G=${GODOT:?}; P=$1 W=$2 PH=$3; shift 3; O=$(mktemp -d)
printf '%s\n' $PH | xargs -P 4 -I{} sh -c 'timeout 110 "$0" --headless --fixed-fps 20 --path . --script res://tests/test_puzzle.gd -- --place "$1" --who "$2" --secs 40 --phase {} --out "$3/{}.json" '"$*"' > "$3/{}.log" 2>&1; echo "{} $(grep -h -m1 "SCRIPT ERROR\|PUZZLE" "$3/{}.log" | cut -c1-90)"' "$G" "$P" "$W" "$O" | sort -n
