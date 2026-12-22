#!/bin/bash
# The lagoon's grown reef (tests/test_lagoon_reef.gd): on the ground the game draws (R1g, floating corals), locked, inside its budget. About 1 min.
# Cloud: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json XVFB="xvfb-run -a". Needs assets (python3 tools/fetch_assets.py).
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}
${XVFB:-} "$G" --path . --rendering-driver vulkan --script res://tests/test_lagoon_reef.gd 2>&1 | grep -E "^(PASS|FAIL|LAGOON|SCRIPT ERROR|ERROR: R|ERROR: the|ERROR: no)"
exit ${PIPESTATUS[0]}
