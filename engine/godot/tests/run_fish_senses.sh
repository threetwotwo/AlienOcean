#!/bin/bash
# M31 fish senses (D10): F1-F11 (core/m31_school/SENSES_PASS.md). Usage: GODOT=/path/to/godot-4.7 tests/run_fish_senses.sh
set -u
cd "$(dirname "$0")/.."
"${GODOT:?set GODOT to the Godot binary}" --headless --path . --script res://tests/test_fish_senses.gd -- --out "${OUT:-/tmp}/fish_senses.json"
