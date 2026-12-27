#!/usr/bin/env python3
"""Puts one regrown giant into the forest in place of the one that stood there (27 Dec 2026): its shape, and the small corals that live on it.
usage: giant_in_place.py <in profile.json> <out profile.json> <name> <tree.npz (V, F)> <homes.json> [shape = the name its baked files have, may hold ../folder/] [--beside=<other giant>:<its npz>]
The corals are seated by hand-made rules, not strewn: a few families at the places a swimmer looks at (both sides of each door, the elbow, the shoulders of the limb that lay down, the feet that run furthest),
each one large leader, its own kind round it, and one companion kind. Between them the wood and the sand stay bare. Nothing in a door or on her way, and nothing in the hollow: in its shade fans and tubes on the dark wall read as loose red strips; the open polyps are its life."""
import sys, json, math, base64, os
import numpy as np
from scipy.spatial import cKDTree
from scipy.ndimage import map_coordinates
HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."); src, dst, name, mesh, homes, *rest = [k for k in sys.argv[1:] if not k.startswith("--")]; p = json.load(open(src)); f = p["forest"]; z = np.load(mesh); V, F = z["V"].astype(float), z["F"]; H = json.load(open(homes))["homes"]; t = next(q for q in f["trees"] if len(q) > 5 and q[5] == name); x, y, h0 = t[1]; s_, a = t[2], math.radians(t[3]); c, s = math.cos(a), math.sin(a)
world = lambda P: np.c_[x + s_ * (c * P[:, 0] + s * P[:, 2]), y + s_ * (s * P[:, 0] - c * P[:, 2]), h0 + s_ * P[:, 1]]; turn = lambda N: np.c_[c * N[:, 0] + s * N[:, 2], s * N[:, 0] - c * N[:, 2], N[:, 1]]
g = json.load(open(HERE + "/sandboxes/grey_trees/profile.json"))["ground"]; Z = np.frombuffer(base64.b64decode(open(HERE + "/sandboxes/grey_trees/ground.b64").read()), "<i2").reshape(g["ny"], g["nx"]) / 100.; sand = lambda X, Y: map_coordinates(Z, [np.atleast_1d(Y) - g["y0"], np.atleast_1d(X) - g["x0"]], order=1, mode="nearest")
tr = np.array([q[:2] for q in g["trail"]]); trail = cKDTree(np.vstack([u + (v - u) * np.linspace(0, 1, 60)[:, None] for u, v in zip(tr, tr[1:])])); KIT = json.load(open(os.path.join(HERE, "tools", "blockout", "giant_kit.json"))) if os.path.exists(os.path.join(HERE, "tools", "blockout", "giant_kit.json")) else {}
D = lambda k: next((v for q, v in dict(htable=.9, hfan=.9, thicket=.9, staghorn=.9, tiers=.6, moon=.58, brain=.64, fingers=.61, softo=.38, soft=.35, tubes=.65, bush=.74).items() if k.startswith("pic_" + q)), .8) if not k.endswith("_big") else 1.9
# what stood on the old tree goes: every coral within 14 m of her foot, or along the limb, that does not sit on bare sand off her roots
P = np.array([q[1] for q in f["life"]], float); L = P - [x, y, h0]; E = np.c_[c * L[:, 0] + s * L[:, 1], L[:, 2], s * L[:, 0] - c * L[:, 1]] / s_; mine = (np.hypot(E[:, 0], E[:, 2]) < 11) | ((np.abs(E[:, 0] - 13) < 10) & (np.abs(E[:, 2] - 2.6) < 5) & ("elbow" in H)); near_, k_ = cKDTree(V).query(E, distance_upper_bound=1.2); hit = np.isfinite(near_); hit[hit] = ((E[hit] - V[k_[hit]]) * z["N"][k_[hit]]).sum(1) < .15; print("and of others, now under her longer roots:", int((hit & ~mine).sum())); mine |= hit; before = len(P)
for q in [k[9:] for k in sys.argv if k.startswith("--beside=")]:      # --beside=<name>:<look.npz>: another giant already in this level keeps the corals that sit on it
    who_, npz = q.split(":"); t_ = next(k for k in f["trees"] if len(k) > 5 and k[5] == who_); a_ = math.radians(t_[3]); d_ = P - t_[1]; X_ = np.c_[math.cos(a_) * d_[:, 0] + math.sin(a_) * d_[:, 1], d_[:, 2], math.sin(a_) * d_[:, 0] - math.cos(a_) * d_[:, 1]] / t_[2]; on_ = cKDTree(np.load(npz)["V"]).query(X_, distance_upper_bound=.45)[0] < .45; print(who_, "keeps", int((mine & on_).sum())); mine &= ~on_
f["life"] = [q for q, m in zip(f["life"], mine) if not m]
T = V[F]; C = T.mean(1); n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); ar = np.linalg.norm(n, axis=1) + 1e-12; n /= ar[:, None]; keep = (C[:, 1] > -.1) & (C[:, 1] < 11.5); C, n, ar = C[keep], n[keep], ar[keep]; W, N = world(C), turn(n); up = W[:, 2] - sand(W[:, 0], W[:, 1]); ok = up > .04; C, n, ar, W, N, up = C[ok], n[ok], ar[ok], W[ok], N[ok], up[ok]
took = []; rng = np.random.default_rng(8)      # every coral sits on her wood, none on the sand (Gary, 27 Dec: "Corals are growing on the sand bed again n they aren't supposed to")
tree = cKDTree(C); open_ = [(H[k], 0.) for k in ("heart", "door_a", "door_b", "chimney", "window", "curtain") if k in H] + ([([H["gate"][0], y_, z_], .55) for y_ in (1.2, 2.4) for z_ in np.arange(-6., 6.1, 1.)] if "gate" in H else []); free = np.min([np.linalg.norm(C - np.array(q), axis=1) - e for q, e in open_], axis=0);      # her ways, and how much wider than a door each is
life = []; put = []; HOME = [(np.array(v.get("mid", v.get("mouth", v.get("bed")))), {"broken_limb": 1.15, "cup": .95, "lawn": 1.5}.get(k, .75)) for k, v in json.load(open(homes)).get("place", {}).items()]      # where somebody lives (sisters.py): no coral stands in the door
def one(i, kind, size, tone=0, light=1., shelf=False):
    if any(np.linalg.norm(C[i] - q) < r + .45 * size for q, r in HOME): return False
    ball = "moon" in kind or "brain" in kind; flat = "table" in kind or "tiers" in kind      # a dome: low on a broad root and sunk into it; on a strand it hung like a ball stuck to the tree
    if "fingers" in kind and n[i, 1] < .72: return False      # (on a steep place its foot hung there as a plug)
    if "gate" in H and np.linalg.norm(np.average(n[near := tree.query_ball_point(C[i], .25)], axis=0, weights=ar[near])) < .45: return False      # (on a thin strand of the veil it hung there speared)
    if "gate" in H and flat and np.linalg.norm(np.average(n[near := tree.query_ball_point(C[i], .45)], axis=0, weights=ar[near])) < .62: return False      # (a table wider than the root it stood on was speared by it)
    if "gate" in H and up[i] < (.26 if "bare" in z and np.linalg.norm(C[i] - [-5.2, .5, 5.2]) < 2.6 else .50 if "staghorn" in kind or size > .7 else .30): return False      # (on a root that hardly shows it stood on the sand; the fallen limb is its own ground)
    if ball and (n[i, 1] < .72 or C[i, 1] > 1.5 or size < .3): return False
    if flat and n[i, 1] < .2 and not shelf: return False      # (a table grows level, out of the wood like a shelf; square to a steep root it was a plate stuck on)
    if free[i] < 1.35 + .35 * size or trail.query(W[i][:2])[0] < 1.1 + .5 * size: return False
    if ball and "gate" in H and np.average(n[near := tree.query_ball_point(C[i], .42 * size)], axis=0, weights=ar[near])[1] < .66: return False      # (over the edge of a root one saw its foot: a ball stuck on)
    if any(np.linalg.norm(C[i] - r) < .40 * (size + b) for r, b in put): return False
    put.append((C[i], size)); d = D(kind); life.append([kind, [round(float(v), 2) for v in W[i] - (.20 if ball else .24 if shelf and "table" in kind else .15 if shelf else .11) * size * N[i]], [round(float(v), 2) for v in unit(N[i] * ([.18, .18, .3] if shelf else [.30, .30, .3] if flat else [1, 1, .6]) + [0, 0, 1.3 if "fan" in kind or flat else .8])], round(size / d, 3), tone, round(light * (.72 if "teal" in kind else 1.) * float(rng.uniform(.88, 1.1)), 2)]); return True
unit = lambda v: np.asarray(v, float) / np.linalg.norm(v)
def family(at, lead, mates, other, big, wide=1.6, many=9, wall=False):
    j = np.array(tree.query_ball_point(at, wide + .8)); 
    if len(j) < 20: print("no wood at", np.round(at, 1)); return
    lvl = n[j, 1]; good = j[(lvl > .50) if not wall else (np.abs(lvl) < .75)]; good = good if len(good) > 10 else j[lvl > .1]
    if not len(good): return
    d = np.linalg.norm(C[good] - at, axis=1); got = 0
    for i in good[np.argsort(d + rng.uniform(0, .35, len(d)))][:400 if "gate" not in H else 6000:3]:
        if one(i, lead, big): got = 1; lead_at = C[i]; break
    if not got: return
    for i in rng.permutation(good)[:600]:
        if got >= many: break
        r = np.linalg.norm(C[i] - lead_at)
        if r > wide or r < .3 * big: continue
        kd = mates[rng.integers(len(mates))] if rng.random() < .68 else other[rng.integers(len(other))]; got += one(i, kd, big * rng.uniform(.28, .62) * (1.15 - .5 * r / wide))
def beside(door, side, out=1.0, y_=.9): v = np.array(H[door]); a_ = math.atan2(v[2], v[0]) + side * .60; r = math.hypot(v[0], v[2]) + out; return np.array([math.cos(a_) * r, y_, math.sin(a_) * r])
TEAL, LILAC, OCHRE, SAGE = ["pic_htable_teal_0", "pic_bush_teal_0", "pic_bush_teal_1"], ["pic_tiers_lilac_0", "pic_tiers_lilac_1", "pic_fingers_lilac_0"], ["pic_brain_ochre_0", "pic_brain_ochre_1", "pic_tiers_ochre_0"], ["pic_moon_sage_0", "pic_bush_teal_1", "pic_tiers_ochre_0"]; GOLD = ["pic_staghorn_gold_0_w0", "pic_staghorn_gold_0_w1", "pic_staghorn_gold_0_w2"]; ROSEF, ORANGEF, VIOLETF = ["pic_hfan_rose_0"], ["pic_hfan_orange_0"], ["pic_hfan_violet_0"]
if "heart" in H:      # the Grandmother
    family(beside("door_a", 1, 1.9, .3), "pic_staghorn_violet_0", ["pic_staghorn_violet_0", "pic_tiers_lilac_0"], TEAL, 1.0, 1.7, 11); family(beside("door_a", -1, .8, 1.6), "pic_hfan_orange_0_big", ORANGEF, OCHRE, 1.8, 1.7, 7, True)
    family(beside("door_b", 1, 1.4, .6), GOLD[0], GOLD, SAGE, 1.3, 1.7, 10); family(beside("door_b", -1, .8, 1.4), "pic_hfan_violet_0_big", VIOLETF, LILAC, 1.7, 1.6, 6, True)
    e = np.array(H["elbow"]); family(e + [-.6, -.3, 0], "pic_htable_lilac_0", LILAC, OCHRE, 1.5, 1.8, 10); family(e + [1.6, .2, -1.2], GOLD[1], GOLD, TEAL, 1.0, 1.4, 7); family(e + [-3.2, 2.2, 0], "pic_bush_teal_1", TEAL, LILAC, .9, 1.5, 7)
    for a_, r, lead, m, o, b in ((.35, 5.4, OCHRE[0], OCHRE, LILAC, 1.1), (1.35, 5.2, "pic_htable_lilac_0", LILAC, SAGE, 1.4), (3.65, 5.6, "pic_tiers_ochre_0", SAGE, ORANGEF, 1.1), (4.15, 7.2, "pic_htable_teal_0", TEAL, GOLD, 1.0), (5.75, 6.4, "pic_staghorn_violet_0", ["pic_staghorn_violet_0"], OCHRE, 1.2), (2.05, 7.4, OCHRE[1], OCHRE, GOLD, .9)): family(np.array([math.cos(a_) * r, .35, math.sin(a_) * r]), lead, m, o, b, 1.7, 9)
elif "gate" in H:      # the Sisters: fans on both cheeks of their gate, and gardens along their feet and knees
    family(np.array([-2.5, 2.7, 1.3] if not HOME else [-4.5, 3.3, -1.2]), "pic_hfan_violet_0_big", VIOLETF, LILAC, 1.6, 1.6, 6, True); family(np.array([2.6, 2.0, -1.6]), "pic_hfan_orange_0_big", ORANGEF, OCHRE, 1.7, 1.7, 7, True); family(np.array([1.2, 7.6, .8]), ROSEF[0], ROSEF, SAGE, .9, 1.2, 4, True)
    if "bare" in z:      # three gardens with a reason: the limb that fell has become a nursery, one kind only; and on the rock before the younger one's knees, where the eye rests after the gate, the old slow ones: brains, and a moon coral beside them
        for at, lead, m, o, b, w, k in (((-5.2, .55, 5.2), "pic_staghorn_violet_0", ["pic_staghorn_violet_0"], ["pic_staghorn_violet_0"], .95, 1.4, 8), ((6.1, 1.1, 2.3), OCHRE[0], OCHRE[:2], TEAL, .78, 1.7, 10), ((4.3, .8, 1.9), "pic_moon_sage_0", ["pic_moon_sage_0", "pic_bush_teal_1"], LILAC, .8, 1.1, 6)): family(np.array(at), lead, m, o, b, w, k); took.append(np.array(at))
    for i in rng.permutation(np.flatnonzero((n[:, 1] > .5) & (up > .2) & (up < 2.2) & (np.hypot(np.abs(C[:, 0]) - 4.5, C[:, 2]) < 7.)))[:4000]:
        if len(took) < 20 and all(np.linalg.norm(C[i] - q) > 2.1 for q in took): took.append(C[i]); lead, m, o, b = ((OCHRE[0], OCHRE, TEAL, 1.0), ("pic_htable_lilac_0", LILAC, SAGE, 1.2), (GOLD[0], GOLD, SAGE, 1.1), ("pic_staghorn_violet_0", ["pic_staghorn_violet_0"], OCHRE, 1.1), ("pic_htable_teal_0", TEAL, GOLD, 1.0))[len(took) % 5]; family(C[i], lead, m, o, b, 1.5, 9)
    if "bare" in z:      # and shelves out of the flank of the old trunks, a few under each other, as brackets stand on an old beech: most where the living wood borders on the dead
        bare = z["bare"][F].mean(1)[keep][ok]; wall = np.flatnonzero((np.abs(n[:, 1]) < .45) & (up > 1.2) & (up < 6.8) & (bare < .15) & (np.abs(C[:, 0]) < 6.5) & (np.abs(C[:, 2]) < 3.)); edge = cKDTree(C[bare > .6]) if (bare > .6).any() else None; near_ = edge.query(C[wall])[0] if edge else np.ones(len(wall)); order = wall[np.argsort(np.minimum(near_, 1.6) * .8 + rng.uniform(0, 1.3, len(wall)))]; took_ = []
        for i in order[:20000]:
            if len(took_) == 10: break
            if any(np.linalg.norm(C[i] - q) < 1.6 for q in took_): continue
            q = tree.query_ball_point(C[i], .5); flank = np.average(n[q], axis=0, weights=ar[q])
            if np.linalg.norm(flank) < .70 or flank[1] < -.10: continue      # (on a thin strand it was speared; under an overhang only its foot looked out)
            kinds = (["pic_tiers_ochre_0", "pic_htable_lilac_0"], ["pic_htable_teal_0", "pic_htable_lilac_0"], ["pic_tiers_lilac_0", "pic_htable_teal_0"])[len(took_) % 3]; big = rng.uniform(.62, .92)
            if not one(i, kinds[0], big, shelf=True): continue
            took_.append(C[i]); under = [j for j in tree.query_ball_point(C[i], 1.15) if .2 < abs(C[j, 1] - C[i, 1]) and -.10 < n[j, 1] < .5 and bare[j] < .15]; got = 0
            for j in rng.permutation(under)[:120]:
                if got == 3: break
                got += one(j, kinds[int(rng.random() < .3)], big * rng.uniform(.34, .66), shelf=True)
        print("shelves on the flanks", len(took_))
far_ = np.hypot(C[:, 0], C[:, 2]); crest = rng.permutation(np.flatnonzero((n[:, 1] > .55) & (up > .28) & (up < 1.5) & (far_ > 6.2) & (far_ < 11.) & ((C[:, 0] < 8) | (np.abs(C[:, 2] - 2.6) > 3.5))) if "heart" in H else []); took = []      # and along the backs of her great roots, where they run far out
for i in crest:
    if len(took) < 10 and all(np.linalg.norm(C[i] - q) > 3.2 for q in took): took.append(C[i]); k = len(took) - 1; lead, m, o, b = ((OCHRE[0], OCHRE, TEAL, .8), ("pic_staghorn_violet_0", ["pic_staghorn_violet_0"], LILAC, .9), (GOLD[0], GOLD, SAGE, .9), ("pic_htable_teal_0", TEAL, OCHRE, .8), ("pic_htable_lilac_0", LILAC, GOLD, .9))[k % 5]; family(C[i], lead, m, o, b, 1.2, 6)
for at in H.get("shoulders", () if "heart" not in H else ((-3.4, 6.6, 2.2), (2.7, 7.0, 3.0), (3.4, 6.6, -1.6), (-2.6, 7.2, -3.0))): family(np.array(at), ROSEF[0], ROSEF, SAGE, .95, 1.3, 4, True)      # fans on the shoulders, in the current
f["life"] += life; t[0] = rest[0] if rest else name; json.dump(p, open(dst, "w"), separators=(",", ":")); print("life", before, "- her old", int(mine.sum()), "+ new", len(life), "=", len(f["life"]))
