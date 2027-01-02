#!/usr/bin/env python3
"""Measures two runs of the Canyons against sandboxes/canyons/PASS.md. Usage: canyons_check.py calm.json rushed.json"""
import json, math, os, struct, sys
C, R = (json.load(open(a)) for a in sys.argv[1:3]); D = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."); P = json.load(open(os.path.join(D, "sandboxes", "canyons", "profile.json"))); LV = os.path.join(D, "sandboxes", "canyons"); fails = []
def say(k, ok, text): fails.append(k) if not ok else None; print(k, "PASS" if ok else "FAIL", text)
MC, MR = ({k: t for t, k in q["marks"]} for q in (C, R)); ev = lambda q, k: [e for e in q["events"] if e[1] == k]; late = [k for q in (C, R) for _, k in q["marks"] if k.startswith("late")]
say("C1", not late and "top" in MC and "top" in MR, f"both visitors get from the canyon to the Chimney's top; late: {late}")
say("C2", max(C["stuck_s"], R["stuck_s"]) <= 2 and C["cam_in_rock_s"] + R["cam_in_rock_s"] <= .5, f"stuck {max(C['stuck_s'], R['stuck_s']):.1f} s, rock before the camera {C['cam_in_rock_s'] + R['cam_in_rock_s']:.1f} s")
a, b = MR["cave door"] - MR["crack"], MR["top"] - MR["cave door"]; say("C3", 15 <= a <= 40 and 40 <= b <= 90, f"without stops: crack to the cave's door {a:.0f} s, door to the Chimney's top {b:.0f} s")
kinds = {e[2].split("/")[0] for e in ev(C, "clip")}; say("C4", len(kinds) >= 4 and len(ev(C, "sample")) >= 1, f"calm: films of {sorted(kinds)}, {len(ev(C, 'sample'))} taken")
sky = [r[10] for r in C["rows"] if MC["in"] + 2 < r[0] < MC["out"]]; sky.sort(); say("C5", sky[len(sky) // 2] < .35, f"sky over what she looks at in the cave {sky[len(sky) // 2]:.2f}")
have = lambda f: os.path.exists(os.path.join(D, "assets", "world", "canyons", f)); gone = [f for q in P["ledges"]["parts"] for f in (q + ".res", q + "_col.res", q + "_shade.res") if not have(f)]; say("C6", not gone and have("life.res"), f"{len(P['ledges']['parts'])} pieces of rock; missing files: {gone}")
L = P["forest"]["life"]; dark = [q for q in L if math.hypot(q[1][0] - 18, q[1][1] + 19) < 9]; sun = [q[0] for q in dark if q[0].split("_t")[0] in ("staghorn", "table", "finger", "brain", "boulder")]; soft = sum(int(struct.unpack("<f", open(os.path.join(LV, f), "rb").read(4))[0]) for b in P.get("beside", []) for f in json.load(open(os.path.join(LV, b))).get("tufts", []))      # (cup corals and red tufts on the cave's own rocks: they stand in the rocks' record, their count first)
say("C7", 3000 <= len(L) <= 14000 and (dark or soft) and not sun, f"{len(L)} corals; {len(dark)} in the cave, of them {len(sun)} that need the sun; {soft} cup corals and tufts on its rocks")
A = max(C["atlas_ms"], R["atlas_ms"]); own = C["plug_ms"] - C["atlas_ms"]; say("C8", own < 1, f"new parts {own:.2f} ms a tick"); say("C11", 0 < A < .5, f"Atlas beside her {A:.2f} ms a tick more"); print(f"visit {C['secs'] / 60:.1f} min; fails:", fails); sys.exit(bool(fails))
