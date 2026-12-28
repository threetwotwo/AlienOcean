"""python lids.py GIRL.glb OUT.glb      her face's shapes carry their own surface (28 Dec 2026); after folds.py
What was wrong: blink, smile, open mouth and the rest moved her skin, but not the way it looks (glTF: targets with POSITION and no NORMAL). So a closed lid was lit as if it stood open: the fold over the open eye stayed as a ridge across the closed one.
Her lashes were torn as well: childface.py lets them roll with the lid, but its before() then took the bridge of her nose and her cheek for lid and threw single points up to 45 mm. roll() lays the whole line anew: every cut across it turns round the eyeball's middle as far as the lid's edge does there, and nothing else.
For each shape the skin's directions are found from its triangles before and after, and the made ones turned by the difference; places a shape does not move keep theirs to the last digit."""
import os, sys
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bodyfile import Body
NAME = "girl_skin_LOD0"; CURL = float(os.environ.get("CURL", .22))

def looks(P, I, g, n):      # the direction of the skin at each welded point, large triangles counting more
    f = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]]); v = np.stack([sum(np.bincount(g[I[:, c]], f[:, k], n) for c in range(3)) for k in range(3)], 1)
    return (v / np.maximum(np.linalg.norm(v, axis=1), 1e-20)[:, None])[g]

def turn(v, a, b):      # v turned as a turns into b
    c = np.cross(a, b); d = np.maximum((a * b).sum(1), -.95)[:, None]; return v + np.cross(c, v) + np.cross(c, np.cross(c, v)) / (1 + d)

def parts(P, I):      # what hangs together
    w = np.unique((P * 2e5).round().astype(np.int64), axis=0, return_inverse=True)[1].ravel(); e = np.r_[w[I[:, :2]], w[I[:, 1:]]]; return connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(w.max() + 1,) * 2), directed=False)[1][w]

def ball(b, name):      # the eyeball's middle and radius
    Q = b.get(b.prim(name), "POSITION").astype(float); x = np.linalg.lstsq(np.c_[2 * Q, np.ones(len(Q))], (Q * Q).sum(1), rcond=None)[0]; return x[:3], np.sqrt(x[3] + x[:3] @ x[:3])

def roll(b, pr, names, P, I, side):      # her lash line for blink and squint
    T = {k: t["POSITION"] for k, t in zip(names, pr["targets"])}; c = parts(P, I); big = np.bincount(c).argmax(); skin = c == big; o, r = ball(b, "girl_eye_" + side); s = np.sign(o[0]); ang = lambda q: np.arctan2(q[:, 1] - o[1], o[2] - q[:, 2]); rad = lambda q: np.hypot(q[:, 1] - o[1], q[:, 2] - o[2])
    close = b.data[T["eye_close_" + side]].astype(float); blue = b.get(pr, "COLOR_0")[:, 2] > 127; k = [q for q in np.unique(c[blue & (P[:, 0] * s > 0)]) if q != big and (c == q).sum() > 300 and np.linalg.norm(close[c == q], axis=1).max() > .01]; assert len(k) == 1, k; L = np.where(c == k[0])[0]
    near = np.where(skin & (np.linalg.norm(P - o, axis=1) < 1.12 * r) & (P[:, 2] < o[2]) & (ang(P) > 0) & (np.abs(P[:, 0]) > np.abs(P[L, 0]).min() - .002) & (np.abs(P[:, 0]) < np.abs(P[L, 0]).max() + .002))[0]; fall = ang(P[near]) - ang((P + close)[near]); x = P[near, 0]      # the lid's edge: at each place along the eye what travels farthest round the ball
    edge = near[[fall[j] >= fall[np.abs(x - x[j]) < .0025].max() - .05 for j in range(len(near))]]; at = np.linspace(P[L, 0].min(), P[L, 0].max(), 60); w = np.exp(-((at[:, None] - P[edge, 0]) / .0035) ** 2) + 1e-30; w /= w.sum(1)[:, None]
    tip = np.abs(P[L, 0]).min(); m = np.where(skin & (np.linalg.norm(P - o, axis=1) < 1.12 * r) & (P[:, 2] < o[2]) & (np.abs(np.abs(P[:, 0]) - tip) < .0015))[0]; f = np.linalg.norm(close[m], axis=1); m = m[f > .6 * f.max()]; e = np.clip((np.abs(P[L, 0]) - tip) / .006, 0, 1); e = e * e * (3 - 2 * e)      # in the inner corner the lid turns less: there the lash line goes with the skin beside its own end
    def go(d, share=1.):      # the root of each cut goes round with the lid's edge, the lashes themselves turn CURL of that: else they lie in the lower lid when her eye is shut
        q = P[edge] + d[edge]; A = np.interp(P[L, 0], at, w @ (ang(q) - ang(P[edge]))) * share; own = np.median(ang((P + d)[m]) - ang(P[m])) * share; A = np.where(np.abs(own) < np.abs(A), own + (A - own) * e, A); K = 1 + (np.interp(P[L, 0], at, w @ (rad(q) / rad(P[edge]))) - 1) * share; y, z = [np.interp(P[L, 0], at, w @ v) for v in (P[edge, 1] - o[1], o[2] - P[edge, 2])]; dy, dz = P[L, 1] - o[1] - y, o[2] - P[L, 2] - z; B = A * CURL
        return np.c_[P[L, 0], o[1] + K * (y * np.cos(A) + z * np.sin(A)) + dy * np.cos(B) + dz * np.sin(B), o[2] - K * (z * np.cos(A) - y * np.sin(A)) - (dz * np.cos(B) - dy * np.sin(B))] - P[L], A
    c1, A = go(close); half, _ = go(close, .5); sq, S = go(b.data[T["squint"]].astype(float)); print("lashes", side, "edge points", len(edge), "ball", (o * 1e3).round(1), "r %.1f mm" % (r * 1e3), "blink rolls them %.0f degrees, squint %.0f" % (np.degrees(-A.min()), np.degrees(-S.min())))
    for n, d in (("eye_close_" + side, c1), ("eye_half_" + side, half - .5 * c1), ("squint", sq)): v = b.data[T[n]].copy(); v[L] = d; b.data[T[n]] = v      # half way down the straight line runs through the eyeball; `half` (weight 4 w (1 - w)) brings it back on the round one

if __name__ == "__main__":
    b = Body(sys.argv[1]); pr = b.prim(NAME); P, N, I = b.get(pr, "POSITION").astype(float), b.get(pr, "NORMAL").astype(float), b.tris(pr); N /= np.maximum(np.linalg.norm(N, axis=1), 1e-9)[:, None]
    g = np.unique(np.c_[(P * 2e5).round(), (N * 50).round()].astype(np.int64), axis=0, return_inverse=True)[1].ravel(); n = g.max() + 1; was = looks(P, I, g, n)      # two halves of a paint seam are one point, the two sides of a hard edge are not
    names = next(m for m in b.j["meshes"] if m["name"] == NAME)["extras"]["targetNames"]
    for side in "lr": roll(b, pr, names, P, I, side)
    for k, t in enumerate(pr["targets"]):
        d = b.data[t["POSITION"]].astype(float); near = np.zeros(n, bool); m = np.linalg.norm(d, axis=1) > 1e-6; on = m[I].any(1); near[g[I[on]]] = True; v = turn(N, was, looks(P + d, I, g, n)); v /= np.maximum(np.linalg.norm(v, axis=1), 1e-9)[:, None]
        q = np.where(near[g][:, None], v - N, 0).astype("<f4"); i = t.get("NORMAL")
        if i is None: i = t["NORMAL"] = len(b.j["accessors"]); a = b.j["accessors"][t["POSITION"]]; b.j["accessors"].append(dict(bufferView=a["bufferView"], componentType=5126, count=len(q), type="VEC3"))
        b.data[i] = q; print("%-12s points %5d, turned most %3.0f degrees" % (names[k], near[g].sum(), np.degrees(2 * np.arcsin(np.minimum(np.linalg.norm(q, axis=1).max() / 2, 1)))))
    b.write(sys.argv[2])
