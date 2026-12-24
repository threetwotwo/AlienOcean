#!/usr/bin/env python3
"""kit_library.py 0.2.0: coral_kit.py -> a reef library (format reef-library/2) that tools/reef/build_cells.gd grows a reef with, in place of the colony maker's.
Per kit coral: 3 seat bands (0, 45, 90 degrees) x 2 ages (a young small one, a grown one) x seeds, each with its OWN four detail levels, every level measured against its
fine skin with the gaps (kit_export.overlap) at the nearest distance it is drawn from. A level under its pass number stops the bake.
Reef kinds keep their growth records (light, faces, weights); only what they look like changes: KIND.
usage: kit_library.py <out dir> [jobs] [kinds, comma list: build only these again, keep the rest of <out>]
"""
import json, os, sys
from multiprocessing import Pool
import numpy as np, fast_simplification
from scipy.spatial import cKDTree
import coral_kit as K, kit_export as X, worn
KIND = {"table": "table", "wall_plates": "tiers", "staghorn": "thicket", "leather": "bush", "finger": "fingers", "brain": "brain", "boulder": "moon", "fan": "fan", "cathedral_spire": "pillar", "tubes": "tubes", "soft_tree": "soft"}
SEEDS = {True: 2, False: 3}; MORE = {"leather": (3, 6), "staghorn": (2, 5), "finger": (2, 4), "wall_plates": (2, 4)}; AGED = {"leather": 2}; AGED_FROM = .78      # colonies per seat and age (AGED = a third, wider class of old ones); the kinds that carpet the reef need more, or they read as copies (Gary, 24 Dec)
CHAIN = [(12000, 0.0, .95), (4000, 1.6, .94), (1200, 4.0, .90), (300, 10.0, .82), (80, 14.0, .62)]; FORM = 1.1; YOUNG = .5; REF = .65; CULL = 40.0      # triangles, from (m, for a colony REF wide), silhouette; a young one gets half the triangles, but for the last level: a colony there is under 30 pixels wide in a 1080 frame and only its patch of colour and its rough outline count (no form check)

SPARE = {"soft_tree": .64}      # a young soft coral keeps more triangles than other young ones: its florets are no smaller, only fewer
ROUGH = {"soft_tree": 1.8}      # a cloud of florets is all bumps, so the faces of its second level may lie further off
HOLD = {"soft_tree": 1.6, "tubes": 1.5}      # florets and round tubes keep their second level this much further: at 3 to 6 m their third read as lumps and as square posts (garden round 8, 23 Dec)
# A maker may give a colony simpler skins for its far levels (finish.far = {from level: (V, F)}): thinned, measured for roundness and lit from that skin; its outline is still measured against the fine one, its paint is the mean of the fine skin round each vertex

def one(job):
    kind, tilt, small, v, out = job; V, F, C = worn.build(KIND[kind], None, tilt, v, small, 1 + v); FT = K.finish.foot; V = V.astype(float); new = np.ones(len(V)) if KIND[kind] in ("moon", "brain", "tubes", "soft") else K.finish.new; N = K.normals(V, F); fine = (V, F, N, cKDTree(V)); far = {l: (*s, K.normals(*s), cKDTree(s[0])) for l, s in (K.finish.far or {}).items()}; a = np.radians(tilt); d = V[:, 0] * np.sin(a) + V[:, 1] * np.cos(a); u = V[:, 0] * np.cos(a) - V[:, 1] * np.sin(a); w = -V[:, 2]
    r = np.hypot(u, w); D = 2 * r.max(); H = d.max(); b = np.clip((d / H * 6).astype(int), 0, 5); q = np.minimum(((np.arctan2(w, u) / (2 * np.pi)) % 1 * 12).astype(int), 11); ol = np.zeros(72); np.maximum.at(ol, b * 12 + q, r)
    name = "%s_t%d_c%d_v%d" % (kind, tilt, (c := 2 if small == "old" else 0 if small else 1), v); T = cKDTree(V); chain = []; ok = True; o = 1
    for l, (tris, frm, want) in enumerate(CHAIN):
        last = l == len(CHAIN) - 1; tris = int(tris * (SPARE.get(kind, YOUNG) if small and small != "old" and not last else 1)); frm = frm * D / REF * (HOLD.get(kind, 1) if l > 1 else 1)
        on = [s for f, s in far.items() if l >= f]; A, B, M, U = on[-1] if on else fine; form = FORM * (1 if on else ROUGH.get(kind, 1))
        for _ in range(6):      # an open colony (fan, antler) needs more triangles than a dome to keep its gaps: it gets them, up to 5.4 x
            vv, ff = fast_simplification.simplify(A.astype("f4"), B, target_count=tris, agg=5)[:2]
            if l: o = X.overlap(X.shape(V, F, frm), X.shape(vv.astype(float), ff, frm))
            e = X.form(A, M, vv.astype(float), ff, frm) if l else 0
            if o >= want and (last or e <= form): break
            if chain and tris * 1.4 > .75 * chain[-1]["tris"]: break      # never as heavy as the level before it: a level is there to be lighter (soft trees' second had grown past the first, 22 Dec)
            tris = int(tris * 1.4)
        i = T.query(vv, k=60 if on else 3)[1]; nn = M[U.query(vv, k=3)[1]].mean(1); nn /= np.linalg.norm(nn, axis=1)[:, None] + 1e-9
        ok &= o >= want and (last or e <= form * 1.15); f = "%s_c%d.glb" % (name, l); uv, near = X.cups(KIND[kind], new[i[:, 0]]) if l < 2 else (None, None); X.glb(os.path.join(out, f), name, vv, ff, nn, C[i].mean(1), None, uv, K.moon.uv2[i[:, 0]] if l < 2 and KIND[kind] == "moon" else near); chain.append({"file": f, "tris": len(ff), "budget": tris, "from_m": round(frm, 3), "silhouette": round(o, 3), "form_px": round(e, 2)})
    return name, {"kind": kind, "maker_kind": "kit_" + KIND[kind], "seed_id": "kit_%s_%d" % (KIND[kind], v), "tilt": tilt, "cls": c, "D": round(D, 4), "H": round(H, 4), "foot": [round(float(q), 4) for q in FT], "outline": np.round(ol / D, 3).tolist(), "chain": chain, "ref_w": round(D, 4), "cull_m": round(CULL * (D / REF) ** .5, 2)}, ok

if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True); only = sys.argv[3].split(',') if len(sys.argv) > 3 else list(KIND)      # kinds to build again; the others stay as the library in <out> has them
    jobs = [(k, t, s, v, out) for k in only for t in (0, 45, 90) for s in (True, False) for v in range(MORE.get(k, (SEEDS[True], SEEDS[False]))[0 if s else 1])] + [(k, t, "old", v, out) for k in only for t in (0, 45, 90) for v in range(AGED.get(k, 0))]
    with Pool(int(sys.argv[2]) if len(sys.argv) > 2 else 3) as p: R = p.map(one, jobs, chunksize=1)
    if len(only) < len(KIND): R = [(n, e, True) for n, e in json.load(open(os.path.join(out, 'library.json')))['meshes'].items() if e['kind'] not in only] + R
    M = {n: e for n, e, _ in R}; bad = [(n, [(c["silhouette"], c["form_px"]) for c in e["chain"]]) for n, e, ok in R if not ok]; cl = {}
    for n, e, _ in R: cl.setdefault("%s_t%d" % (e["kind"], e["tilt"]), {}).setdefault(e["cls"], []).append(e["D"])
    W = {k: [float(np.mean(c[j])) for j in sorted(c)] for k, c in cl.items()}
    for k, w in W.items():      # the build takes the class nearest in log width: from AGED_FROM (m) on it is the old one
        if len(w) == 3: h = (w[0] * w[1]) ** .5; w[1] = (h * AGED_FROM) ** .5; w[0] = h * h / w[1]; w[2] = AGED_FROM ** 2 / w[1]
    for e in M.values(): e["W_cls"] = round(W["%s_t%d" % (e["kind"], e["tilt"])][e["cls"]], 4)
    feet = {}      # per kind: foot radius and depth as shares of the drawn width; the grower and the build both refuse a seat without rock under all of it
    for e in M.values(): q = feet.setdefault(e["kind"], [0, 9]); q[0] = round(max(q[0], e["foot"][0] / e["D"]), 4); q[1] = round(min(q[1], e["foot"][1] / e["D"]), 4)
    json.dump({"format": "reef-library/2", "maker": "coral_kit", "stone_feet": True, "tilts": [0, 45, 90], "draw": 1.17, "feet": feet, "classes": {k: [{"W": round(W[k][i], 4), "n": 0, "seeds": len(c[j])} for i, j in enumerate(sorted(c))] for k, c in cl.items()}, "meshes": M,
        "switch_rule": {"by": "kit_library.py CHAIN: distance x drawn width / %.2f, silhouette with gaps against the fine skin" % REF}}, open(os.path.join(out, "library.json"), "w"), indent=1)
    print("%s kit library: %d colonies, %d meshes, %d under their pass number %s" % ("FAIL" if bad else "PASS", len(M), sum(len(e["chain"]) for e in M.values()), len(bad), bad[:8])); sys.exit(bool(bad))
