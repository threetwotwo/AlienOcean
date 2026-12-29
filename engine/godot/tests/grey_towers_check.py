"""The runs of tests/test_grey_towers.gd against sandboxes/grey_towers/PASS.md.   python3 tests/grey_towers_check.py low.json high.json drift.json"""
import json, sys
R = {json.load(open(p))["who"]: json.load(open(p)) for p in sys.argv[1:]}; bad = 0
def say(n, ok, text):
    global bad; bad += not ok; print(("PASS " if ok else "MISS ") + n, text)
at = lambda w, m: next((t for t, k in R[w]["marks"] if k == m), None); z = lambda w, a=0, b=1e9: [r[3] for r in R[w]["rows"] if a <= r[0] <= b]
for w in ("low", "high"): t = at(w, "top"); say("T1", t is not None and 20 <= t <= 60, "%s way: start to the Chimney's top in %s s (20 to 60)" % (w, t))
say("T2", min(z("high")) - min(z("low")) >= 5, "the low way goes %.1f m deeper than the high way (5 or more)" % (min(z("high")) - min(z("low"))))
say("T3", max(z("low")) - min(z("low")) >= 12, "heights on the low way: %.1f m (12 or more)" % (max(z("low")) - min(z("low"))))
a = at("drift", "lets go"); say("T4", a is not None and max(z("drift", a)) - z("drift", a)[0] >= 10, "hands off, the water lifts her %.1f m (10 or more)" % (max(z("drift", a or 0)) - z("drift", a or 0)[0]))
for w, r in R.items(): say("T5", r["stuck_s"] <= 2 and r["cam_in_rock_s"] <= .5, "%s: stuck %.1f s, camera in rock %.1f s" % (w, r["stuck_s"], r["cam_in_rock_s"]))
sys.exit(bad > 0)
