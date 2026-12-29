"""What the body itself takes over, so that the outline moves and light finds real form: evened normals on suit and jacket, round soles that lie close to the boot, the big folds, sunk seams, knee pads and gaiter rolls.
LOD0 and LOD1 share the sheets, so both get the same normals; the far version (LOD2, 13 m on) stays as it is."""
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree
from sheet import *
from bodyfile import Body, pieces, split
from sheet import _f
import legs as L
NEAR, MID = "girl_suit_LOD0", "girl_suit_LOD1"

def even_normals():
    """few triangles left the body's own normals bent from corner to corner; the edge of the sun's shade goes by them and drew those corners on her chest. Evened over 15 mm (sleeves, narrow: 8.5 mm) from the true round form in the old relief"""
    T = tn[:, :3]; B = np.cross(n, T) * np.sign(tn[:, 3:]); o = T * r0[:, :1] + B * r0[:, 1:2] + n * r0[:, 2:]; o /= np.linalg.norm(o, axis=1)[:, None]; tree = cKDTree(p[::2]); q2, n2 = pid[::2], n[::2]; out = {}
    for lod in (NEAR, MID):
        m = M if lod == NEAR else glb.mesh(lod); P, N = m["POSITION"].astype(float), m["NORMAL"].astype(float); d, i = tree.query(P, k=8, workers=-1); s = (n2[i] * N[:, None]).sum(2) - d * 200; piece = q2[np.take_along_axis(i, s.argmax(1)[:, None], 1)[:, 0]]; E = N.copy()
        for pc in (SUIT, JACKET):
            k = np.nonzero(piece == pc)[0]; tx = np.nonzero(pid == pc)[0][::9]; tr = cKDTree(p[tx]); arm = g[tx][:, :2].max(1)[tr.query(P[k])[1]] > .6
            for a, near, ar in zip(k, tr.query_ball_point(P[k], .034, workers=-1), arm):
                if len(near) < 4: continue
                c = tx[np.array(near)]; w = np.exp(-((p[c] - P[a]) ** 2).sum(1) / (2 * (.0085 if ar else .015) ** 2)) * np.clip((n[c] @ N[a] - .15) / .5, 0, 1); v = (o[c] * w[:, None]).sum(0); l = np.linalg.norm(v)
                if l > 1e-3: E[a] = v / l
        none = np.nonzero(np.linalg.norm(E, axis=1) < .5)[0]; T_ = I if lod == NEAR else m["idx"].astype(int).reshape(-1, 3)      # a corner without any normal (one on a boot) takes that of its triangles
        for a in none: t = T_[(T_ == a).any(1)]; v = np.cross(P[t[:, 1]] - P[t[:, 0]], P[t[:, 2]] - P[t[:, 0]]).sum(0) if len(t) else np.array([0., 1., 0.]); E[a] = v / max(np.linalg.norm(v), 1e-12) if np.linalg.norm(v) > 1e-12 else (0, 1, 0)
        out[lod] = E.astype(np.float32)
    return out

def is_sole(P, c): top = np.full(c.max() + 1, -9.); np.maximum.at(top, c, P[:, 1]); return (top[c] < .03) & (P[:, 1] < .03)

def hug(b, pr):      # the sole's upper rim stood off the boot like a tray: it leans in until it touches
    P = b.get(pr, "POSITION").astype(float); I = b.tris(pr); _, c = pieces(P, I); so = is_sole(P, c); boot = ~so & (P[:, 1] < .09) & (P[:, 1] > -.045) & (np.abs(P[:, 0]) > .05); tr = P[I[boot[I].all(1)]]
    leather = cKDTree(np.einsum("kv,tvc->tkc", np.random.default_rng(1).dirichlet((1, 1, 1), 12), tr).reshape(-1, 3)); v = np.nonzero(so & (P[:, 1] > -.013))[0]; to = np.c_[np.sign(P[v, 0]) * .160, P[v, 1], np.clip(P[v, 2], -.13, 0)] - P[v]; to /= np.maximum(np.linalg.norm(to, axis=1), 1e-6)[:, None]
    s = np.linspace(0, .022, 45); d = leather.query(P[v][:, None] + to[:, None] * s[None, :, None], workers=-1)[0] < .0022; mv = np.where(d.any(1), s[d.argmax(1)], 0); mv = np.array([mv[q].mean() for q in cKDTree(P[v]).query_ball_point(P[v], .016)])
    P[v] += to * (np.minimum(mv, .016) * ss(-.013, .002, P[v, 1]))[:, None]; b.put(pr, "POSITION", P.astype("<f4"))

def stand_out(b, pr, forms, k):      # forms: legs.leg() of each side
    P, N = b.get(pr, "POSITION").astype(float), b.get(pr, "NORMAL").astype(float); w = b.get(pr, "WEIGHTS_0").astype(float); w /= np.maximum(w.sum(1), 1e-9)[:, None]; J = b.get(pr, "JOINTS_0").astype(int); c = b.get(pr, "COLOR_0"); loose = c[:, 3] / (1. if c.dtype.kind == "f" else np.iinfo(c.dtype).max); D = np.zeros(len(P))
    for sd, (F, mid, _, rolls) in forms.items():
        s = "l" if sd < 0 else "r"; on = np.array([q in ("thigh_" + s, "calf_" + s, "foot_" + s, "pelvis") for q in b.names]); m = (P[:, 0] * sd > .012) & (P[:, 1] > .215) & (P[:, 1] < .735) & ((w * on[J]).sum(1) > .6) & (loose > .03); Q = P[m]; u = L.round_(Q, sd, mid); y = Q[:, 1]
        sink = sum(dip((y - l) * 1000, 8., 2.6) * (L.knee(u, y) > 4) for l in L.LINES); D[m] = (L.read(F if k == 1 else gaussian_filter(F, 8), u, y) + sink) * k * ss(.735, .70, y) * np.clip(loose[m] / .2, 0, 1)
        m = (P[:, 0] * sd > .05) & (P[:, 1] > .0835) & (P[:, 1] < .200) & (D == 0); D[m] = k * L.read(rolls, L.round_(P[m], sd, mid), P[m, 1])
    b.put(pr, "POSITION", (P + N * D[:, None] * 1e-3).astype("<f4"))

def panels(b, pr):      # the knitted panels are pieces of cloth of their own (panel.py): their triangles go over to the new corners, whose place on the sheet is the strip
    T = b.tris(pr)
    for q in PANEL:
        base = len(b.get(pr, "POSITION"))
        for k in pr["attributes"]: D = b.get(pr, k); b.put(pr, k, np.concatenate([D, q[k].astype(D.dtype) if k in q else D[q["v"]]]))
        T[q["tri"]] = base + q["new"]
    big = len(b.get(pr, "POSITION")) > 65535; b.data[pr["indices"]] = T.reshape(-1, 1).astype(np.uint32 if big else np.uint16); b.j["accessors"][pr["indices"]]["componentType"] = 5125 if big else 5123

def crumbs(b, pr):      # sheet.py gave some of them a place of their own on the sheet; their corners are theirs alone now
    T = b.tris(pr); base = len(b.get(pr, "POSITION")); v = CRUMBS["v"]
    for q in pr["attributes"]: D = b.get(pr, q); b.put(pr, q, np.concatenate([D, CRUMBS[q].astype(D.dtype) if q in CRUMBS else D[v]]))
    T[CRUMBS["tri"]] = base + np.arange(len(v)).reshape(-1, 3); big = base + len(v) > 65535; b.data[pr["indices"]] = T.reshape(-1, 1).astype(np.uint32 if big else np.uint16); b.j["accessors"][pr["indices"]]["componentType"] = 5125 if big else 5123

def build(path, out, forms, normals):
    b = Body(path)
    for lod in (NEAR, MID): pr = b.prim(lod); b.put(pr, "TEXCOORD_0", (b.get(pr, "TEXCOORD_0").astype(float) * FIT).astype("<f4"))
    panels(b, b.prim(NEAR)); crumbs(b, b.prim(NEAR))
    for lod in (NEAR, MID):
        pr = b.prim(lod); N = normals[lod].astype(float); t = np.nan_to_num(b.get(pr, "TANGENT").astype(float)); q = t[:, :3] - N * (t[:, :3] * N).sum(1)[:, None]; b.put(pr, "NORMAL", N.astype("<f4")); b.put(pr, "TANGENT", np.c_[q / np.maximum(np.linalg.norm(q, axis=1), 1e-6)[:, None], t[:, 3]].astype("<f4"))
    pr = b.prim(NEAR); hug(b, pr); split(b, pr, lambda P, c: is_sole(P, c) | ((P[:, 1] < .105) & (np.abs(P[:, 0]) > .05)))
    for lod, k in ((NEAR, 1.), (MID, .7)): stand_out(b, b.prim(lod), forms, k)
    import sunk; sunk.both(b); pr = b.prim(NEAR)      # the panels under her arms lie lower than the padding
    b.write(out); print("suit now", len(b.get(pr, "POSITION")), "points,", len(b.tris(pr)), "triangles")
