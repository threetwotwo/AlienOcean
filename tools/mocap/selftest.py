"""Self-test with planted faults: a real CMU walk must measure as a walk; the same walk with frozen arms, or with
the arms delayed a third of a cycle, must be caught. python3 selftest.py <walk.bvh>   exit 0 = ok"""
import sys, os
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bvh, gait

b = bvh.read(sys.argv[1])
s = gait.stick_from_bvh(b)
m = gait.metrics(s, b.frame_time, "clean")
ok = True
def chk(cond, msg):
    global ok
    print(("ok   " if cond else "FAIL ") + msg)
    ok &= bool(cond)
chk(m["cycles"] >= 2, "cycles found: %d" % m["cycles"])
chk(0.5 <= m["stanceL"] <= 0.68, "walk stance share %.2f in 0.50..0.68" % m["stanceL"])
chk(m["double"] >= 0.12, "walk double support %.2f >= 0.12" % m["double"])
chk(abs(m["arm_lag"]) <= 0.10, "arm in phase with the opposite leg: lag %.3f" % m["arm_lag"])
chk(m.get("facing_ok", 0) > 0.95, "facing along travel %.2f" % m.get("facing_ok", 0))
# planted 1: arms frozen at the shoulder (elbow and wrist carried rigidly with the chest)
f = {k: v.copy() for k, v in s.items()}
for sd in "LR":
    for j in ("elbow", "wrist"):
        off = np.median(s[j + sd] - s["shoulder" + sd], axis=0)
        f[j + sd] = s["shoulder" + sd] + off
mf = gait.metrics(f, b.frame_time, "frozen")
chk(mf["arm_amp"] < 1.0, "planted frozen arms caught: arm amplitude %.1f deg" % mf["arm_amp"])
# planted 2: arms a third of a cycle late
d = {k: v.copy() for k, v in s.items()}
n = int(round(0.33 * 2.0 / m["cadence"] / b.frame_time))
for sd in "LR":
    for j in ("elbow", "wrist"):
        rel = s[j + sd] - s["shoulder" + sd]
        d[j + sd] = s["shoulder" + sd] + np.roll(rel, n, axis=0)
md = gait.metrics(d, b.frame_time, "late")
chk(abs(md["arm_lag"] - 0.33) < 0.08, "planted late arms measured: lag %.3f (planted 0.33)" % md["arm_lag"])
sys.exit(0 if ok else 1)
