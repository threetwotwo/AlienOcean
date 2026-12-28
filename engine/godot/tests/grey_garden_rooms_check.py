"""Grey garden rooms: the runs of tests/test_grey_garden_rooms.gd against sandboxes/grey_garden_rooms/PASS.md.
  python3 tests/grey_garden_rooms_check.py high.json low.json ... [today.json]"""
import json, os, sys
import numpy as np
from scipy.ndimage import map_coordinates as mc
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "tools", "blockout"))
import garden_rooms_level as L
bad = 0; d = dict(np.load(L.CACHE)) if os.path.exists(L.CACHE) else L.read(); s, Zn, v, _ = L.new_ground(d); XY = np.c_[L.XX.ravel(), L.YY.ravel()]
def say(ok, t): global bad; bad += not ok; print("PASS" if ok else "FAIL", t)
at = lambda V, P: mc(V, ((P - [L.X[0], L.Y[0], L.Zs[0]]) / L.C).T, order=1, mode="nearest"); times = {}
for f in sys.argv[1:]:
    r = json.load(open(f)); who = r["who"]; R = np.array([[q[1], q[2], q[3]] for q in r["rows"]]); c = np.array([q[-4:-1] for q in r["rows"]], float); today = who == "today"; F = d["Z0"][..., None] - L.Zs if today else s; Z = d["Z0"] if today else Zn; t = np.array([q[0] for q in r["rows"]])
    relief = [np.ptp(Z.ravel()[np.hypot(*(XY - p[:2]).T) < 8]) for p in R[::10]]; roof = np.array([(at(F, np.c_[np.full(40, p[0]), np.full(40, p[1]), np.linspace(p[2] + .5, 0, 40)]) > 0).any() for p in R[::3]]); inrock = (at(F, c) > .1).sum() * .1; m = {q[1]: q[0] for q in r["marks"]}; times[who] = m; run = longest = 0
    for k, u in enumerate(roof): run = run + np.linalg.norm(R[min(k * 3 + 3, len(R) - 1)] - R[k * 3]) if u else 0; longest = max(longest, run)
    print(who, "relief within 8 m: middle %.1f, least %.1f m; heights swum %.1f to %.1f; longest under a roof %.0f m; fastest stream met %.1f m/s" % (np.median(relief), min(relief), R[:, 2].min(), R[:, 2].max(), longest, max(q[-5] for q in r["rows"])))
    if today: continue
    if who == "drift": a, b = [R[np.searchsorted(t, m[q])] if m[q] <= t[-1] else R[-1] for q in ("lets go", "carried")]; say(b[2] - a[2] >= 3, "the stream alone lifts her %.1f m in %.0f s" % (b[2] - a[2], m["carried"] - m["lets go"])); continue
    say(np.median(relief) >= 9, "P1 %s: ground within 8 m of her way, middle value 9 m or more" % who); say(r["stuck_s"] <= 2, "P6 %s: never stuck over 2 s (%.1f)" % (who, r["stuck_s"])); say(inrock <= .5, "P6 %s: camera in the ground %.1f s" % (who, inrock)); say(longest <= 24, "P8 %s: 12 m or less to open water" % who); say("end" in m or "grotto" in m, "%s: gets there" % who); say(not any("late" in str(q[1]) for q in r["marks"]), "%s: no point it could not reach" % who)
for w in ("high", "low"):
    if w in times: say(20 <= times[w].get("wave", 0) <= 60, "P7 %s: start to the wave %.0f s" % (w, times[w].get("wave", 0)))
sys.exit(bad > 0)
