#!/bin/bash
# The three ways of sampling (sandboxes/grey_kit/SAMPLING.md), the visitors side by side (five, or named; "loops" swims the whole loop from the start), about two minutes: GODOT=... tests/run_sample.sh [WHO...]
set -u
cd "$(dirname "$0")/.."; G=${GODOT:?set GODOT to the Godot binary}; export OUT=${OUT:-$(mktemp -d /tmp/sample.XXXXXX)}; echo "runs in $OUT"
E=$(timeout 60 "$G" --headless --path . --check-only --script res://tests/test_sample.gd 2>&1 | grep -A1 "SCRIPT ERROR"); if [ -n "$E" ]; then echo "$E"; exit 1; fi
way() { case $1 in patient|hasty|loops) echo gentle;; cuts) echo quick;; *) echo capture;; esac; }
W="${*:-patient hasty cuts keeps frees}"
for w in $W; do ( rm -f "$OUT/$w"*.json; AO_SAMPLE=$(way $w) timeout "${WALL:-280}" "$G" --headless --fixed-fps 20 --path . --script res://tests/test_sample.gd -- --place loop_one --who $w --secs "${SECS:-170}" --out "$OUT/$w.json" $([ $w = loops ] && echo start) > "$OUT/$w.log" 2>&1 & k=$!
  while kill -0 $k 2>/dev/null; do sleep 1; grep -q "SCRIPT ERROR" "$OUT/$w.log" && kill $k; done ) & done; wait
grep -h -m2 -A2 "SCRIPT ERROR" "$OUT"/*.log; python3 tests/sample_check.py "$OUT" $W
