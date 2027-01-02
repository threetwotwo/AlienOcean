#!/bin/bash
# The fish school that thinks and is drawn on the graphics chip (core/m31_school/school_step.glsl, fish/school_draw.glsl; 2 Jan 2027): fish by fish the same as school_sim.gd, as a school the same in its numbers,
# and a small wall of fish drawn: nobody on end, every list inside its limit, the picture full. It draws (xvfb, lavapipe). GODOT=... tests/run_school_gpu.sh ; FAULT=1: every pair must be told apart.
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; O=$(mktemp -d /tmp/school_gpu.XXXXXX); bad=0; export GALLIVM_PERF=${GALLIVM_PERF:-no_aos_sampling}
run() { timeout "$1" xvfb-run -a "$G" --audio-driver Dummy --path . --rendering-driver vulkan "${@:2}" 2>&1; }
if [ "${FAULT:-0}" = 1 ]; then run 300 --script res://tests/test_school_gpu.gd -- --pairs --fault > "$O/f.txt"; n=$(grep -c "^FAIL" "$O/f.txt"); m=$(grep -c "^PASS SG[123]" "$O/f.txt"); echo "planted fault: $n pairs told apart, $m not"; [ "$n" -gt 0 ] && [ "$m" = 0 ]; exit $?; fi
run 600 --script res://tests/test_school_gpu.gd > "$O/a.txt"; grep "^PASS\|^FAIL\|SCRIPT ERROR" "$O/a.txt"; grep -q "^FAIL\|SCRIPT ERROR" "$O/a.txt" && bad=1; grep -q "^PASS SG5" "$O/a.txt" || bad=1
run 120 --script res://tests/test_school_shade.gd > "$O/s.txt"; grep "^PASS\|^FAIL\|SCRIPT ERROR" "$O/s.txt"; grep -q "ALL GREEN" "$O/s.txt" || bad=1      # the light it leaves
run 200 --fixed-fps 15 --script res://tests/test_reef_light_above.gd > "$O/l.txt"; grep "^ok\|^FAIL\|SCRIPT ERROR" "$O/l.txt"; grep -q "above its grid: PASS" "$O/l.txt" || bad=1      # far above the seabed it gets open water's light
run 400 --fixed-fps 30 --script res://tools/school_wall.gd -- --out "$O" --n 2000 --r 4 --at 12 --floor 24 --down 9 --high 4 --size 640 360 --set '{"band_fit": false, "pitch_max_deg": 25, "curious": 0.15}' > "$O/w.txt"; r=$?; [ $r = 0 ] && echo "PASS SD4 the game closes while the school swims" || { echo "FAIL SD4 closing the game while the school swims: exit $r"; bad=1; }
python3 - "$O/w.txt" <<'P' || bad=1
import re,sys
t=open(sys.argv[1]).read(); ok=True
def say(good,what):
    global ok; ok&=good; print("PASS" if good else "FAIL",what)
m=re.search(r"levels \[([\d, ]+)\]",t); s=re.search(r"steep \[([\d, ]+)\]",t); say("SCRIPT ERROR" not in t and bool(m) and bool(s),"SD1 the wall is drawn without an error")
if m and s:
    l=[int(x) for x in m[1].split(",")]; p=[int(x) for x in s[1].split(",")]; most=[2,16,140,1500,4000]
    say(sum(l)>30,"SD2 fish are in the picture: %s"%l); say(sum(p[3:])==0 and sum(p)==2000,"SD3 nobody swims on end (15 degree steps): %s"%p)
sys.exit(0 if ok else 1)
P
[ $bad = 0 ] && echo "ALL PASS" || echo "FAILED ($O)"; exit $bad
