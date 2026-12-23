#!/usr/bin/env python3
"""Measures two runs of the coral trees against sandboxes/coral_trees/PASS.md. Usage: coral_trees_check.py calm.json rushed.json"""
import json, os, sys
C, R = (json.load(open(a)) for a in sys.argv[1:3]); D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sandboxes"); P = json.load(open(os.path.join(D, "coral_trees", "profile.json"))); fails = []
def say(k, ok, text): fails.append(k) if not ok else None; print(k, "PASS" if ok else "FAIL", text)
late = [k for q in (C, R) for _, k in q["marks"] if k.startswith("late")]; MR = {k: t for t, k in R["marks"]}; ev = lambda q, k: [e for e in q["events"] if e[1] == k]
say("F1", not late, f"she reaches every place on her way; late: {late}")
say("F2", max(C["stuck_s"], R["stuck_s"]) <= 2 and C["cam_in_rock_s"] + R["cam_in_rock_s"] <= .5, f"stuck {max(C['stuck_s'], R['stuck_s']):.1f} s, something before the camera {C['cam_in_rock_s'] + R['cam_in_rock_s']:.1f} s")
a, b, c = MR["stump"] - MR["in"], MR["cave"] - MR["stump"], MR["out"] - MR["cave done"]; say("F3", 20 <= a <= 50 and 25 <= b <= 70 and 25 <= c <= 65, f"without stops: to the stump {a:.0f} s, on to the cave {b:.0f} s, out {c:.0f} s")
kinds = {q[2].split("/")[0] for q in ev(C, "clip")}; say("F4", len(kinds) >= 4 and len(ev(C, "sample")) >= 1, f"calm: films of {sorted(kinds)}, {len(ev(C, 'sample'))} taken")
F = P["forest"]["trees"]; names = {t[5] for t in F if t[5]}; say("F5", len(F) >= 60 and names == {"grandmother", "sisters", "fallen", "tiptoe"}, f"{len(F)} trees, the giants {sorted(names)}")
say("F6", C["plug_ms"] < 1, f"new parts {C['plug_ms']:.2f} ms a tick"); say("F7", 0 <= C["depth_off"] < .1, f"the water knows how deep the floor is: off by {C['depth_off']:.2f} m at most")
L = P["forest"]["life"]; here = os.path.exists(os.path.join(D, "..", "assets", "world", "coral_trees", "life.res")); bare = [t[5] or t[0] for t in F if min((q[1][0] - t[1][0]) ** 2 + (q[1][1] - t[1][1]) ** 2 for q in L) > 16 * max(t[2], .5) ** 2 and t[5] not in ("fallen",)]
say("F8", 2000 <= len(L) <= 6000 and here and len(bare) <= 4, f"{len(L)} small corals on the feet; their file is here: {here}; trees with bare feet: {len(bare)}")
print(f"visit {C['secs'] / 60:.1f} min; fails:", fails); sys.exit(bool(fails))
