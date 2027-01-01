"""check.py 0.1.0 (giant tree thread, 27 Dec 2026): the pass numbers of a giant coral tree, measured on its mesh.   usage: check.py <tree.npz (V, F)> [homes.json]
G1 crown: separate clouds, seen from 8 sides: >= 4 along its top line from >= 6 sides, and >= 7 % sky through it
G2 trunk: no smooth stump. Of all patches 1.2 m across between .4 and 6 m up, >= 90 % have >= 6 cm of relief
G3 her ways: >= .70 m free all round her (she is .45 m wide with her pack) through each door to the heart, out of the other door, and up the chimney
G4 the room: seen from its heart >= 5 openings of their own, 8 to 35 % of the view open, light from above
G5 one closed body, no crumbs; every root end lies in the sand
G6 the line where the skin goes under the stone or the sand (with --stand=east,north,foot,turn and GIANT_GROUND, GIANT_STONE): calm, no teeth: <= .05 a metre (a tooth: two straight pieces of 6 cm or more that meet at over 40 degrees), and <= 1 % of it sinks in flatter than 15 degrees"""
import sys, json, math
import numpy as np
from scipy.spatial import cKDTree
from scipy.ndimage import label, binary_opening, binary_closing, binary_fill_holes, distance_transform_edt as edt
ok = lambda n, good, *a: print(("PASS " if good else "FAIL ") + n, *a)

def rays(V, F, o, d):
    from embreex import rtcore_scene; from embreex.mesh_construction import TriangleMesh
    s = rtcore_scene.EmbreeScene(); TriangleMesh(s, V.astype("f4")[F]); return s.run(np.ascontiguousarray(o, "f4"), np.ascontiguousarray(d, "f4"), query="DISTANCE")
def outline(V, F, a, c=.08):      # the black shape from the side a (rad), c m a pixel
    x = V[:, 0] * -math.sin(a) + V[:, 2] * math.cos(a); y = V[:, 1]; T = np.c_[x, y][F]; m = np.zeros((int((y.max() + 1) / c) + 2, int(np.ptp(x) / c) + 4), bool); k = np.r_[T.reshape(-1, 2), T.mean(1), (T[:, 0] + T[:, 1]) / 2, (T[:, 1] + T[:, 2]) / 2, (T[:, 2] + T[:, 0]) / 2]; i = ((k[:, 1]) / c).astype(int); ok_ = i >= 0; m[i[ok_], ((k[:, 0] - x.min()) / c).astype(int)[ok_] + 1] = 1; return binary_closing(m, iterations=1), c

def crown(V, F):      # steps of the crown's top line: where it falls or climbs 1.2 m or more within half a metre, one cloud ends and another, nearer or farther, begins
    n = []; sky = []
    for k in range(8):
        m, c = outline(V, F, k * math.pi / 4); top = np.array([np.flatnonzero(q)[-1] if q.any() else 0 for q in m.T]) * c; w = int(.5 / c); wide = np.array([top[max(i - 2, 0):i + 3].max() for i in range(len(top))]); jump = np.abs(wide[w:] - wide[:-w]) > 1.2; jump &= np.minimum(wide[w:], wide[:-w]) > 1.; runs = int((np.diff(np.r_[0, jump.astype(int)]) == 1).sum()); n.append(runs + 1)
        hull = np.zeros_like(m); lo = int(5 / c)
        for r in range(lo, m.shape[0]):
            j = np.flatnonzero(m[r])
            if len(j): hull[r, j[0]:j[-1] + 1] = 1
        hull &= np.arange(m.shape[0])[:, None] * c <= wide[None]; sky.append(1 - m[hull].mean())
    ok("G1 clouds", sum(q >= 4 for q in n) >= 6 and np.median(sky) >= .07, "clouds along the top line from the 8 sides", n, "sky through the crown %.0f %%" % (100 * np.median(sky)))
def trunk(V, F, N, axis=lambda y: np.c_[0 * y, 0 * y], R=4.6):
    a = axis(V[:, 1]); q = V[:, [0, 2]] - a; r = np.linalg.norm(q, axis=1); out = (N[:, [0, 2]] * q).sum(1) / (r + 1e-9); m = (V[:, 1] > .4) & (V[:, 1] < 6) & (r < R) & (out > .3); P, NN = V[m], N[m]; t = cKDTree(P); g = np.random.default_rng(1); S = g.choice(len(P), min(2500, len(P)), False); rel = []
    for i in S:
        j = np.array(t.query_ball_point(P[i], .60)); j = j[(NN[j] @ NN[i]) > .2]
        if len(j) < 20: continue
        Q = P[j] - P[j].mean(0); w = np.linalg.svd(Q[g.choice(len(Q), min(300, len(Q)), False)], full_matrices=False)[2][2]; h = Q @ w; rel.append(np.percentile(h, 97) - np.percentile(h, 3))
    rel = np.array(rel); ok("G2 trunk relief", (rel > .06).mean() >= .9, "patches of 1.2 m with 6 cm or more: %.0f %%" % (100 * (rel > .06).mean()), "median %.0f cm" % (100 * np.median(rel)))
def ways(V, H):
    t = cKDTree(V); line = lambda *P: np.vstack([np.linspace(a, b, 40) for a, b in zip(P, P[1:])]); f = lambda p, k: np.array([p[0] * k, p[1], p[2] * k]); h, A, B, c = (np.array(H[k], float) for k in ("heart", "door_a", "door_b", "chimney")); up = np.array(H.get("above", c + [0, 2.5, 0]), float)
    for n, L in (("door A to the heart", line(f(A, 1.7), A, h)), ("the heart to door B", line(h, B, f(B, 1.7))), ("up the chimney", line(h, c, up))): d = t.query(L)[0]; i = d.argmin(); ok("G3 " + n, d.min() >= .70, "%.2f m free, tightest at" % d.min(), L[i].round(1).tolist())
def room(V, F, H, n=160):
    h = np.array(H["heart"], float); el = np.linspace(-.15, math.pi / 2, n); az = np.linspace(0, 2 * math.pi, 4 * n, endpoint=False); E, Z = np.meshgrid(el, az, indexing="ij"); d = np.c_[(np.cos(E) * np.cos(Z)).ravel(), np.sin(E).ravel(), (np.cos(E) * np.sin(Z)).ravel()]; L = rays(V, F, np.tile(h, (len(d), 1)), d).reshape(E.shape); open_ = (L < 0) | (L > 9.); w = np.cos(E); lab, k = label(np.hstack([open_, open_]))
    seen = set(); size = [];
    for q in range(1, k + 1):
        m = lab == q; m = m[:, :4 * n] | m[:, 4 * n:]; s = float((w * m).sum() / w.sum()); key = tuple(np.argwhere(m)[0])
        if s > .0015 and key not in seen: seen.add(key); size.append(round(100 * s, 1))
    up = float((w * open_)[el > 1.0].sum() / w[el > 1.0].sum()); share = float((w * open_).sum() / w.sum()); ok("G4 room", len(size) >= 5 and .08 <= share <= .35 and up > .1, "openings (% of the view)", sorted(size)[::-1], "all %.0f %%" % (100 * share), "of the view up %.0f %%" % (100 * up))
def body(V, F):
    e = np.sort(np.vstack([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1); k = e[:, 0].astype(np.int64) * (len(V) + 1) + e[:, 1]; _, n = np.unique(k, return_counts=True); u, c = np.unique(k, return_counts=True); u = u[c == 1]; b = np.unique(np.r_[u // (len(V) + 1), u % (len(V) + 1)]).astype(int); hole = b[V[b, 1] > -.6] if len(b) else b; from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    p = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (len(V), len(V))), directed=False)[0]; ok("G5 one closed body", len(hole) == 0 and p == 1, "open edges above the sand", len(hole), "pieces", p, "triangles", len(F), V[hole][:3].round(2).tolist())
def line(V, F, stand):
    from grow import over
    low = V[F][:, :, 1].min(1) < 1.6; u, f = np.unique(F[low], return_inverse=True); f = f.reshape(-1, 3); P = V[u]; d, n = over(P, stand); t = d[f]; m = (t.min(1) < 0) & (t.max(1) > 0) & (np.abs(t).max(1) < 1); f, t = f[m], t[m]; T = P[f]; E = np.full((len(f), 3, 3), np.nan)
    for k, (a, b) in enumerate(((0, 1), (1, 2), (2, 0))): c = (t[:, a] > 0) != (t[:, b] > 0); E[c, k] = (T[:, a] + (T[:, b] - T[:, a]) * (t[:, a] / (t[:, a] - t[:, b] + 1e-12))[:, None])[c]
    has = np.isfinite(E[..., 0]); g = has.sum(1) == 2; S = E[g][has[g]].reshape(-1, 2, 3); L = np.linalg.norm(S[:, 1] - S[:, 0], axis=1); D = (S[:, 1] - S[:, 0]) / (L[:, None] + 1e-9); w = np.cross(T[g][:, 1] - T[g][:, 0], T[g][:, 2] - T[g][:, 0]); w /= np.linalg.norm(w, axis=1)[:, None] + 1e-12; s = n[f[g]].mean(1); s /= np.linalg.norm(s, axis=1)[:, None]; flat = L[(w * s).sum(1) > math.cos(math.radians(15))].sum() / L.sum()
    i = np.unique(np.round(S.reshape(-1, 3) / .002).astype(int), axis=0, return_inverse=True)[1].reshape(-1, 2); e = np.r_[np.c_[i[:, 0], np.arange(len(i))], np.c_[i[:, 1], np.arange(len(i))]]; e = e[np.argsort(e[:, 0], kind="stable")]; q = np.flatnonzero(e[1:, 0] == e[:-1, 0]); a, b, v = e[q, 1], e[q + 1, 1], e[q, 0]; way = lambda j: np.where((i[j, 0] == v)[:, None], D[j], -D[j]); bend = 180 - np.degrees(np.arccos(np.clip((way(a) * way(b)).sum(1), -1, 1))); teeth = int(((bend > 40) & (np.minimum(L[a], L[b]) > .06)).sum())
    ok("G6 her line on the ground", teeth <= .05 * L.sum() and flat <= .01, "%.0f m long, %d teeth, %.1f %% of it flatter than 15 degrees" % (L.sum(), teeth, 100 * flat))
if __name__ == "__main__":
    stand = next((tuple(map(float, k[8:].split(","))) for k in sys.argv if k.startswith("--stand=")), None); sys.argv = [k for k in sys.argv if not k.startswith("--")]
    z = np.load(sys.argv[1]); V, F = z["V"].astype(float), z["F"]; N = z["N"]; H = json.load(open(sys.argv[2]))["homes"] if len(sys.argv) > 2 else dict(heart=(0, 1.4, 0), door_a=(3.45 * math.cos(4.85), 1.1, 3.45 * math.sin(4.85)), door_b=(3.45 * math.cos(2.77), 1.1, 3.45 * math.sin(2.77)), chimney=(-.6, 7.0, .3), above=(-1.2, 9.5, .3)); body(V, F); line(V, F, stand) if stand else None; crown(V, F); trunk(V, F, N)
    if "heart" in H: ways(V, H); room(V, F, H)
    for n, (P, r) in json.load(open(sys.argv[2])).get("ways", {}).items() if len(sys.argv) > 2 else (): L = np.vstack([np.linspace(a, b, 60) for a, b in zip(P, P[1:])]); d = cKDTree(V).query(L)[0]; ok("G3 " + n, d.min() >= max(.70, r - .15), "%.2f m free, tightest at" % d.min(), L[d.argmin()].round(1).tolist())      # a giant that says itself which ways it keeps open (the Sisters)
