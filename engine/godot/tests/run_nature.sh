#!/usr/bin/env bash
# One temperament an animal (core/m08_wary/NATURE_PASS.md). GODOT=path to the engine.
cd "$(dirname "$0")/.."; o=$("${GODOT:-godot}" --headless --path . --script res://tests/test_nature.gd 2>&1)
grep -E "^PASS|^FAIL|failed$|Parse Error|SCRIPT ERROR" <<< "$o"; grep -q "^0 failed$" <<< "$o"
