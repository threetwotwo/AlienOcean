#!/usr/bin/env python3
"""A far fish is the same fish (tests/run_far_belong.sh; Gary 30 Dec 2026: "Fish looks pasted/fake, it's an old problem"). The pass numbers, with why: sandboxes/grey_far/PASS.md L10 to L13.
  far_belong_check.py looks FILE        writes the list for tools/far_fish_lab.gd (studio)
  far_belong_check.py check DIR         reads its pictures; exit 1 when one fails
  far_belong_check.py lights [FILE...]  no shader of a fish with a light of its own"""
import glob, json, os, re, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, "..", "tools"))
KINDS = ["lutjanus_kasmira", "abudefduf_vaigiensis", "caranx_melampygus", "acanthurus_triostegus"]; SHADE = KINDS[:2]
LIKE = 10.0         # CIE Lab: the small body's back, flank and belly against the same places of the school's fish that stands where it stands
FROM_ABOVE = 0.6    # of what the school's fish has, from belly to back
bad = 0
def say(i, ok, what):
    global bad; print(f"[{'PASS' if ok else 'FAIL'}] {i} {what}"); bad += not ok

def looks(f, small={}):
    L = []
    for s in ("", "_slab"):      # (all in the sun, then all under the stone: the kept sun shade needs some forty pictures after the stone has come)
        L += [{"name": "none" + s, "none": True, "slab": bool(s), "wait": 48 if s else 12}]
        for k in SHADE if s else KINDS:
            b = {"species": k, "slab": bool(s)}
            L += [{"name": f"{k}_own{s}", "set": {"OWN": True}, **b}, {"name": f"{k}_small{s}", **{"set": {"OWN": False}}, **small, **b}]
            if not s: L += [{"name": f"{k}_mask", "set": {"OWN": True}, "paint": "ff00ff", "species": k}]
    json.dump({"eye": 10.0, "looks": L}, open(f, "w"))

def check(d):
    from far_fish_measure import measure
    for k in KINDS:
        for s, w in (("", "in the sun"), ("_slab", "in a stone's shade")) if k in SHADE else (("", "in the sun"),):
            o, m = (measure(d, f"{k}_{n}{s}", f"{k}_mask", "none", 8, bg="none" + s) for n in ("own", "small"))
            e = [float(np.linalg.norm(np.array(o[z]) - np.array(m[z]))) for z in ("back", "flank", "belly")]
            say("L10" if not s else "L11", max(e) <= LIKE, f"{k} {w}: back, flank, belly {e[0]:.1f} {e[1]:.1f} {e[2]:.1f} from the school's own fish (at most {LIKE:.0f}); {m['fish']} fish of {m['px'][1]:.0f} px; small {m['back']} {m['flank']} {m['belly']}, school's {o['back']} {o['flank']} {o['belly']}")

def lights(files):
    own = re.compile(r"\bwater_es0\b|\bw_Td\s*\(|\bwater_ek0\b"); f = files or sorted(glob.glob(os.path.join(HERE, "..", "fish", "*.gdshader*"))); f = [p for p in f if not p.endswith(".uid")]
    over = [os.path.basename(p) for p in f if own.search(re.sub(r"//.*", "", open(p).read())) and os.path.basename(p) != "creature_school.gdshader"]      # (that one asks for the light overhead that its wet film and its eyes mirror)
    say("L12", not over, f"{len(f)} shaders of fish, with a light of their own: {', '.join(over) or 'none'}")

if __name__ == "__main__":
    c = sys.argv[1]
    if c == "looks": looks(sys.argv[2], json.loads(sys.argv[3]) if len(sys.argv) > 3 else {})
    elif c == "check": check(sys.argv[2])
    else: lights(sys.argv[2:])
    sys.exit(bad > 0)
