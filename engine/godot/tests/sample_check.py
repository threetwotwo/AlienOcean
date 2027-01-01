"""Reads the runs of tests/run_sample.sh against sandboxes/grey_kit/SAMPLING.md. Rows: t, step, m to fish 0, m to fish 1, state 0, state 1, film quality, fill, off, turn, hint, her speed, sees fish 0, sees fish 1, m between them, m to rock 0, 1."""
import json, os, sys
D = sys.argv[1]; bad = 0
def ck(n, ok, d):
    global bad; bad += not ok; print("PASS" if ok else "FAIL", n + ":", d)
for w in sys.argv[2:]:
    p = os.path.join(D, w + "_sample.json")
    if not os.path.exists(p): ck(w, False, "no result"); continue
    r = json.load(open(p)); R = r["rows"]; ev = r["events"]; M = {k: t for t, k in r["marks"]}; clips = [e[0] for e in ev if e[1] == "clip"]; took = [e[0] for e in ev if e[1] == "sample"]; shed = [e[0] for e in ev if e[1] == "shed"]; t0 = R[0][0]; end = R[-1][0]; frights = [e for e in r["fish"] if e[2] == "flee"]; gone = lambda q: q[4] in ("FLEE", "HIDE") and q[5] in ("FLEE", "HIDE")
    print("--", w, "marks", r["marks"], "\n   events", ev, "\n   atlas", r["atlas"], "tool", r["tool"])
    H = r.get("him", []); ups = [e[0] for e in ev if e[1] == "camera" and e[2]]
    if H:      # Atlas while she films: after the half second he needs to get out of it he never stands before the fish, and beside it while he scans
        cover = [h for h in H if h[2] > 0 and h[4] > 0 and h[3] < .38 and not any(0 <= h[0] - u < .5 for u in ups)]; lone = [h for h in H if h[1] == -1 and h[4] > 0 and not any(0 <= h[0] - u < .5 for u in ups)]; scan = [h[3] for h in H if h[1] in (3, 4)]
        ck("S10", not cover and len(lone) < .03 * len(H) and (not scan or min(scan) > .55), f"before the fish {len(cover)} of {len(H)} looks, in the picture without a task {len(lone)}, beside it in the scan at least {min(scan) if scan else None} m")
    V = [v for v in r.get("over", []) if v[2] < .36 and .05 < v[3] < .95]
    if r.get("over"): ck("S11", len(V) <= .005 * len(r["over"]), f"between the lens and her {len(V)} of {len(r['over'])} looks {V[:3]}, nearest to the lens {min(v[4] for v in r['over'] if v[5])} m")
    if w == "patient":
        ck("S1", bool(clips) and clips[0] - t0 < 60 and not frights and bool(took) and took[0] - t0 < 120, f"clip {clips[:1]}, crumb falls {shed}, taken {took}, frights {len(frights)}, start {t0}")
        ck("S2", any(e[0] == "shown" for e in r["atlas"]), r["atlas"])
    if w == "hasty":
        g = M.get("they are gone", 1e9); b = M.get("beside them", 1e9)
        ck("S3", not [c for c in clips if c < b] and bool(clips) and bool(took) and took[0] < 150 and any(gone(q) for q in R if q[0] < g + 4), f"gone {g}, clips {clips}, taken {took}")
    if w == "cuts":
        s = took[0] if took else 1e9; h = [q[0] for q in R if q[0] > s and gone(q) and not q[12] and not q[13]]; near = min([min(q[2], q[3]) for q in R if q[0] > s + 5] or [0])
        ck("S4", bool(took) and bool(h) and h[0] - s < 5 and not [c for c in clips if c > s] and near > 2.3, f"sample {took}, hidden {h[:1]}, clips after {[c for c in clips if c > s]}, nearest after {near} m")
    if w in ("keeps", "frees"):
        shut = [q for q in R if "HELD" in (q[4], q[5])]
        ck("S5", bool(shut) and "shut" in r["tool"] and (w == "frees" or "kept" in r["tool"]), f"shut from {shut[0][0] if shut else None} to {shut[-1][0] if shut else None}")
        o = [(q[14], q[15] if q[4] == "HELD" else q[16], q[0]) for q in shut if w == "frees" or q[0] < (took or [0])[0]]
        rock = min([q[15 if q[4] == "SEEK" else 16] for q in shut]); ck("S5b", (sum(a < .9 for a, _, _ in o) >= .5 * len(o) if w == "keeps" else o[-1][0] < .9) and min(a for a, _, _ in o[2:]) >= .34, f"mate near the ball {sum(a < .9 for a, _, _ in o)} of {len(o)}, {[a for a, _, _ in o]}"); ck("S8", rock >= .05, f"mate's middle to rock at least {rock}")
        if w == "keeps": ck("S6", bool(took) and R[-1][4 if R[-1][5] == "HELD" else 5] == "SEEK" and max(R[-1][2], R[-1][3]) > 3, f"at the end {R[-1][:6]}")
        else: ck("S7", "set free" in r["tool"] and not took and bool([c for c in clips if c > M.get("lets go", 1e9)]), f"clips {clips}, marks {M}")
    if w == "loops": ck("S9", bool(clips) and bool(took) and M.get("next place", 1e9) < 170, f"clip {clips}, taken {took}, marks {M}")
print("ALL PASS" if not bad else f"{bad} FAILED"); sys.exit(bad > 0)
