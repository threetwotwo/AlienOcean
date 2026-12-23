#!/bin/bash
# Grows every tree of the coral forest and bakes it for the game: about 4 minutes on 4 cores. Usage: GODOT=... tools/reef/kit/grow_forest.sh <work folder>
# name:height:reach:seed of the eleven trees; the four giants are in coral_giants.py. The last number of a thin call spares the tips (1 near, .5 for the solid and shadow copy).
set -eu
W=$(realpath -m "${1:?work folder}"); export K=$(cd "$(dirname "$0")" && pwd); R=$K/../../..; G=${GODOT:?set GODOT}; mkdir -p "$W"/{raw,grown,wood,gi}; cd "$W"; export OMP_NUM_THREADS=1
grow() { IFS=: read n rest <<< "$1"; python3 "$K/coral_tree.py" grown "$1"; python3 "$K/coral_tree_game.py" "grown/coral_tree_$n.npz" "wood/$n.npz" 140000 1; python3 "$K/coral_tree_game.py" "grown/coral_tree_$n.npz" "wood/c${n#w}.npz" 9000 .5; }
giant() { IFS=: read n t <<< "$1"; python3 "$K/coral_tree.py" grown "$n@.075"; python3 "$K/coral_tree_game.py" "grown/coral_tree_${n}_.075.npz" "gi/n_$n.npz" "$t" 1; python3 "$K/coral_tree_game.py" "grown/coral_tree_${n}_.075.npz" "gi/c_$n.npz" 26000 .5; }
export -f grow giant
printf '%s\n' w0:14.6:11.2:3 w3:12.0:8.2:21 w1:11.6:10.4:33 w7:9.8:7.8:47 w8:11.8:9.3:68 w4:11.8:10.4:52 w14:8.0:7.0:71 w17:7.7:6.3:85 w2:8.6:6.8:94 w10:6.8:6.2:103 w19:5.8:4.7:117 | xargs -P 2 -I{} bash -c 'grow {}'
printf '%s\n' grandmother:240000 fallen:140000 sisters:170000 tiptoe:150000 | xargs -P 2 -I{} bash -c 'giant {}'
python3 "$K/coral_tree.py" grown sapling3:3.0:1.9:41@.07; python3 "$K/coral_tree_game.py" grown/coral_tree_sapling3_.07.npz gi/n_sapling.npz 24000 1      # the young one: drawn small, 0.15 to 1.2 m
python3 "$R/tools/blockout/coral_trees_level.py" "$W" "$W/raw"
"$G" --headless --path "$R" --script res://tools/blockout/coral_trees_bake.gd -- "$W/raw" "$(realpath "$R")/assets/world/coral_trees"
