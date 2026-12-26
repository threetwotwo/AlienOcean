"""python3.13 lop_tuck.py atlas.blend wings.json [every] : his wings on their way down along his flanks and free again, as the game moved them (tests/test_atlas_perch.gd writes the file). Does anything cut through anything, and how much room does he need in the dish?
Rows: [state, left up, back, bend, right up, back, bend, laid]."""
import sys, os, json; import numpy as np; HERE = os.path.dirname(os.path.abspath(__file__)); ROWS, EVERY = json.load(open(sys.argv[2])), int(sys.argv[3]) if len(sys.argv) > 3 else 1; sys.argv = sys.argv[:2]
exec(open(os.path.join(HERE, "lop_moods.py")).read().split("still =")[0])      # the same parts, the same allowed neighbours
bpy.context.view_layer.update(); W = ("blade_l","ear_l","blade_r","ear_r"); whole = lambda o: (o, tree(o), box(o)); STILL = [whole(o) for g, L in G.items() if g not in W for o in L]; seen = set(); bad = n = 0; low = 9.; wide = 0.
def points(o): X = np.array([v.co for v in o.data.vertices]); M = np.array(o.matrix_world); return X @ M[:3,:3].T+M[:3,3]
for r in ROWS[::EVERY]:
    k = tuple(round(x) for x in r[1:7])+(round(r[7], 2),)
    if k in seen: continue
    seen.add(k); n += 1; LP.blade("l", *r[1:4], r[7]); LP.blade("r", *r[4:7], r[7]); bpy.context.view_layer.update(); T = {g: [whole(o) for o in G[g]] for g in W}; hit = {}
    for g, others in (("blade_l", STILL), ("ear_l", STILL+T["blade_l"]), ("blade_r", STILL+T["blade_l"]+T["ear_l"]), ("ear_r", STILL+T["blade_r"]+T["blade_l"]+T["ear_l"])):
        for o, t, (lo, hi) in T[g]:
            for q, s, (l2, h2) in others:
                if any(lo[c] > h2[c] or hi[c] < l2[c] for c in range(3)) or {base(o), base(q)} in JOINED: continue
                c = len(t.overlap(s))
                if c: hit[f"{g}:{base(o)} x {base(q)}"] = c
    low = min(low, min(b[0][2] for g in W for _, _, b in T[g]))
    if hit: bad += 1; print("TOUCHES", k, hit)
    if r[0] == "sits" and r[7] == 1: last = r
LP.blade("l", *last[1:4], 1); LP.blade("r", *last[4:7], 1); bpy.context.view_layer.update(); P = np.vstack([points(o) for g in G for o in G[g]]); w = np.vstack([points(o) for g in W for o in G[g]])
print("TUCK %d poses, %d with a touch; wings never lower than %.3f m from his middle (belly -.167)" % (n, bad, low)); print("DOCKED half width %.3f, behind %.3f, ahead %.3f, top %.3f, farthest from the middle of the dish as he turns %.3f; wings' lowest %.3f, widest %.3f" % (abs(P[:,0]).max(), -P[:,1].min(), P[:,1].max(), P[:,2].max(), np.hypot(P[:,0], P[:,1]).max(), w[:,2].min(), abs(w[:,0]).max())); sys.exit(bad > 0)
