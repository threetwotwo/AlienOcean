"""python gear.py GIRL.glb OUT.glb      her headphones made round and even, and the lower edge of her collar (28 Dec 2026, Gary: "any more body parts that need clean up/refinement? Check close ups"); after make.py, before hands.py
What was wrong: the artist's cups and discs have about twenty flat sides, and the cushion of the chin strap follows her jaw in steps, with a gap beside the strap. Nothing is drawn anew: every piece keeps its cut (its outline as you look along it),
only the way that cut runs round the ear or from ear to ear becomes an even curve, and long flat sides get points between, on that curve. Normals, paint and joints of the new points lie between those of their neighbours."""
import os, sys
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bodyfile import Body
MID = np.array([0, 1.40, -.008]); SOFT = 8.      # between her ears; how many degrees of a band are evened together
FLAT = .00018      # m: how far the middle of a side may lie inside the curve it stands for
TUCK, UNDER = .0035, .0015      # the chin's cushion reaches so far under its strap, and stays so far below the strap's outer face

def weld(P): return np.unique((P * 2e5).round().astype(np.int64), axis=0, return_inverse=True)[1].ravel()
def parts(P, I, head):
    w = weld(P); t = w[I[head]]; n = w.max() + 1; c = connected_components(coo_matrix((np.ones(2 * len(t)), (np.r_[t[:, 0], t[:, 1]], np.r_[t[:, 1], t[:, 2]])), shape=(n, n)), directed=False)[1][t[:, 0]]; at = np.nonzero(head)[0]; return [at[c == x] for x in np.unique(c)]

class Ring:
    """a piece as angle + cut: (angle round the axis, how far out, how far along the axis), the last two as shares of the cut at that angle"""
    def __init__(s, P, T, o, ax, x, y, closed, even):
        s.o, s.ax, s.x, s.y, s.closed = o, ax, x, y, closed; f, r, b = s.polar(P); s.A = np.radians(np.arange(-8, 189, 1.) if not closed else np.arange(0, 360, 2.)); e = np.r_[T[:, :2], T[:, 1:], T[:, ::2]]; out = np.full((4, len(s.A)), np.nan)
        for i, a in enumerate(s.A):      # the cut: where the sides cross this angle
            d = (f[e] - a + np.pi) % (2 * np.pi) - np.pi; k = (d[:, 0] * d[:, 1] <= 0) & (np.abs(d[:, 0] - d[:, 1]) < 1.2) & (d[:, 0] != d[:, 1]); 
            if k.any(): h = d[k, 0] / (d[k, 0] - d[k, 1]); rr = r[e[k, 0]] * (1 - h) + r[e[k, 1]] * h; bb = b[e[k, 0]] * (1 - h) + b[e[k, 1]] * h; out[:, i] = rr.min(), rr.max(), bb.min(), bb.max()
        if closed and np.nanmin(out[0]) < .4 * np.nanmax(out[1]): out[0] = np.where(np.isfinite(out[0]), 0, np.nan)      # a lid, not a ring
        s.new = even(s.A, out); ok = np.isfinite(out[0]); s.raw = np.stack([np.interp(s.A, s.A[ok], c[ok], period=2 * np.pi if closed else None) for c in out])
    def polar(s, P): q = P - s.o; u, v = q @ s.x, q @ s.y; f = np.arctan2(v, u); f = np.where(f < -.6, f + 2 * np.pi, f) if not s.closed else f % (2 * np.pi); return f, np.hypot(u, v), q @ s.ax
    def cut(s, C, f): return np.stack([np.interp(f, s.A, c, period=2 * np.pi if s.closed else None) for c in C])
    def long(s, q, u):
        d = np.abs((q[u[:, 0], 0] - q[u[:, 1], 0] + np.pi) % (2 * np.pi) - np.pi); c = s.cut(s.new, q[u, 0].ravel()); r = (c[0] + q[u, 1].ravel() * (c[1] - c[0])).reshape(-1, 2).min(1)
        return (r * (1 - np.cos(d / 2)) > FLAT) & (d < 1.6)      # not the small flat one round the axis: its middle would always lie round the axis again
    def mid(s, q, a, b): turn = np.where(np.abs(q[a, 0] - q[b, 0]) > np.pi, 2 * np.pi, 0); f = (q[a, 0] + q[b, 0] + turn) / 2; return np.stack([f % (2 * np.pi) if s.closed else f, (q[a, 1] + q[b, 1]) / 2, (q[a, 2] + q[b, 2]) / 2], 1)
    def share(s, P): f, r, b = s.polar(P); c = s.cut(s.raw, f); return np.stack([f, (r - c[0]) / np.maximum(c[1] - c[0], 1e-6), (b - c[2]) / np.maximum(c[3] - c[2], 1e-6)], 1)
    def place(s, q): f = q[:, 0]; c = s.cut(s.new, f); r = c[0] + q[:, 1] * (c[1] - c[0]); b = c[2] + q[:, 2] * (c[3] - c[2]); return s.o + (np.cos(f) * r)[:, None] * s.x + (np.sin(f) * r)[:, None] * s.y + b[:, None] * s.ax

class Leaf:
    """a small open piece on the lid: every side halved once, its outline as a bowed line through its corners, sharp tips stay sharp"""
    def __init__(s, q, T):
        s.w = weld(q); e = np.sort(np.r_[s.w[T[:, :2]], s.w[T[:, 1:]], s.w[T[:, [2, 0]]]], 1); u, n = np.unique(e, axis=0, return_counts=True); s.rim = {}; s.done = False
        for a, b in u[n == 1]: s.rim.setdefault(a, []).append(b); s.rim.setdefault(b, []).append(a)
        s.at = np.zeros((s.w.max() + 1, 3)); s.at[s.w] = q
    def long(s, q, u): return np.full(len(u), not s.done)
    def mid(s, q, a, b):
        s.done = True; m = (q[a] + q[b]) / 2
        for k, (x, y) in enumerate(zip(s.w[a], s.w[b])):
            if y not in s.rim.get(x, []) or x not in s.rim.get(y, []): continue
            for p, o in ((x, y), (y, x)):
                z = [v for v in s.rim[p] if v != o]; d = s.at[o] - s.at[p]
                if len(z) == 1: h = s.at[p] - s.at[z[0]]; c = d @ h / max(np.linalg.norm(d) * np.linalg.norm(h), 1e-12); t = h / max(np.linalg.norm(h), 1e-12) + d / max(np.linalg.norm(d), 1e-12); m[k] += (t / max(np.linalg.norm(t), 1e-9) * np.linalg.norm(d) - d) / 8 * (1 if p == x else 1) * (c > .4)
        return m

def even_band(A, C):      # a bowed line laid through 8 degrees of neighbours, the same left and right; where the ends go into the cups they stay
    ok = np.isfinite(C[0]); a = np.degrees(A); out = C.copy()
    for k in range(4):
        y = np.interp(a, a[ok], C[k][ok]); w = np.exp(-((a[:, None] - a) / SOFT) ** 2 / 2) * ok; x = (a - a[:, None]) / SOFT; B = np.stack([np.ones_like(x), x, x * x], 2); M = np.einsum("nki,nk,nkj->nij", B, w, B) + 1e-9 * np.eye(3); v = np.linalg.solve(M, np.einsum("nki,nk->ni", B, w * y)[..., None])[:, 0, 0]
        v = (v + np.interp(180 - a, a, v)) / 2; h = np.clip((np.minimum(a, 180 - a) - 2) / 8, 0, 1); h = h * h * (3 - 2 * h); out[k] = y * (1 - h) + v * h
    return out
def even_cup(A, C):      # an oval: its size and its first two waves round the ear
    B = np.stack([np.ones_like(A), np.cos(A), np.sin(A), np.cos(2 * A), np.sin(2 * A)], 1); ok = np.isfinite(C[0]); return np.stack([B @ np.linalg.lstsq(B[ok], c[ok], rcond=None)[0] for c in C])

class Mesh:      # the corners of the suit, and what each of them carries
    def __init__(s, D, I): s.D, s.I, s.n = D, I, len(D["POSITION"])
    def split(s, tris, q, long, mid):      # sides that are too `long` get a point in the `mid`dle; q: where every corner of these triangles lies, as long and mid want to know it
        while True:
            T = s.I[tris]; e = np.sort(np.r_[T[:, :2], T[:, 1:], T[:, [2, 0]]], 1); u, back = np.unique(e, axis=0, return_inverse=True); back = back.ravel(); cut = long(q, u)
            if not cut.any(): return tris, q
            a, b = u[cut].T; new = np.full(len(u), -1); new[cut] = s.n + np.arange(cut.sum()); q = np.r_[q, mid(q, a, b)]
            for k, v in s.D.items(): s.D[k] = np.concatenate([v, s.mean(k, v, a, b)])
            s.n += cut.sum(); m0, m1, m2 = new[back].reshape(3, -1); keep, add = [], []
            for t, (x, y, z), p, r, w in zip(tris, T, m0, m1, m2):      # p between x y, r between y z, w between z x
                loop = [k for k in (x, p, y, r, z, w) if k >= 0]
                if len(loop) == 3: keep.append(t); continue
                if len(loop) == 6: f = [(x, p, w), (p, y, r), (w, r, z), (p, r, w)]
                else:
                    while loop[1] in (x, y, z): loop = loop[1:] + loop[:1]      # starts at a corner with a new point behind it
                    f = [(loop[1], loop[k], loop[k + 1]) for k in range(2, len(loop) - 1)] + [(loop[1], loop[-1], loop[0])]
                s.I[t] = f[0]; keep.append(t); add += f[1:]
            tris = np.r_[keep, np.arange(len(s.I), len(s.I) + len(add))].astype(int); s.I = np.r_[s.I, np.array(add, int).reshape(-1, 3)]
    def mean(s, k, v, a, b):
        if k == "WEIGHTS_0" or k == "JOINTS_0": return v[a]      # one hard piece on one joint
        m = (v[a].astype(float) + v[b]) / 2
        if k in ("NORMAL", "TANGENT"): m[:, :3] /= np.maximum(np.linalg.norm(m[:, :3], axis=1), 1e-9)[:, None]
        if k == "TEXCOORD_1": m = v[a]
        return m.astype(v.dtype)

    def shade(s, tris):      # the way out of the skin found anew: the old one still told of the steps that are gone. Where the artist's shade had an edge it keeps it
        T = s.I[tris]; P = s.D["POSITION"].astype(float); v = np.unique(T); N = s.D["NORMAL"][v].astype(float); w = weld(P[v]); no = np.full(s.n, -1); no[v] = np.arange(len(v)); t = no[T]; X = P[T]; f = np.cross(X[:, 1] - X[:, 0], X[:, 2] - X[:, 0]); f /= np.maximum(np.linalg.norm(f, axis=1), 1e-12)[:, None]
        if (f * N[t].sum(1)).sum() < 0: f = -f
        own = np.zeros_like(N)
        for k in range(3): a, b = X[:, (k + 1) % 3] - X[:, k], X[:, (k + 2) % 3] - X[:, k]; h = np.arccos(np.clip((a * b).sum(1) / np.maximum(np.linalg.norm(a, axis=1) * np.linalg.norm(b, axis=1), 1e-12), -1, 1)); np.add.at(own, t[:, k], f * h[:, None])
        out = np.zeros_like(N); o = np.argsort(w); cuts = np.split(o, np.nonzero(np.diff(w[o]))[0] + 1)
        for g in cuts: out[g] = ((N[g] @ N[g].T > .85)[..., None] * own[g][None]).sum(1)
        out /= np.maximum(np.linalg.norm(out, axis=1), 1e-12)[:, None]; s.D["NORMAL"][v] = out.astype(np.float32); t = s.D["TANGENT"][v, :3].astype(float); t -= out * (t * out).sum(1)[:, None]; s.D["TANGENT"][v, :3] = (t / np.maximum(np.linalg.norm(t, axis=1), 1e-9)[:, None]).astype(np.float32)

HEM, ROWS = (.008, .026), (.06, .25, .50, .745, .92)      # m over the line where her collar meets the cloth: below the first it has no ribs, from the second on the artist's; where its rows of corners lie, as shares of its height
def hem(M):      # the ribs of her collar ended in the air, each with a small tooth: they run out into an even edge now, as knitting does where it is sewn on
    P = M.D["POSITION"].astype(float); X = P[M.I]; ps = [t for t in parts(P, M.I, (X[:, :, 1].min(1) > 1.12) & (X[:, :, 1].max(1) < 1.28)) if .14 < np.ptp(P[M.I[t]][:, :, 0]) < .20 and np.ptp(P[M.I[t]][:, :, 2]) > .14]; tris = max(ps, key=len); v = np.unique(M.I[tris]); Q = P[v]; mid = (Q.min(0) + Q.max(0)) / 2; a = np.arctan2(Q[:, 0] - mid[0], mid[2] - Q[:, 2]); r = np.hypot(Q[:, 0] - mid[0], Q[:, 2] - mid[2])
    def even(at, a, y, soft):      # a bowed line round the neck through its neighbours
        d = ((a - at[:, None] + np.pi) % (2 * np.pi) - np.pi) / soft; w = np.exp(-d * d / 2); B = np.stack([np.ones_like(d), d, d * d], 2); G = np.einsum("nki,nk,nkj->nij", B, w, B) + 1e-9 * np.eye(3); return np.linalg.solve(G, np.einsum("nki,nk->ni", B, w * y)[..., None])[:, 0, 0]
    way = np.linspace(-np.pi, np.pi, 90, endpoint=False); near = np.abs((a - way[:, None] + np.pi) % (2 * np.pi) - np.pi) < .10; far = np.array([r[k].max() for k in near]); wall = r > np.interp(a, way, far, period=2 * np.pi) - .0065; low = np.array([Q[k & wall, 1].min() for k in near]); top = np.array([Q[k, 1].max() for k in near]); low, top = [np.interp(a, way, even(way, way, y, .15), period=2 * np.pi) for y in (low, top)]; h = (Q[:, 1] - low) / (top - low); new = Q.copy()
    S = X[(X[:, :, 1].min(1) > 1.10) & (X[:, :, 1].max(1) < 1.28)]; S = S[~np.isin(np.nonzero((X[:, :, 1].min(1) > 1.10) & (X[:, :, 1].max(1) < 1.28))[0], tris)]; g = np.array([(i, j, 6 - i - j) for i in range(7) for j in range(7 - i)]) / 6.; S = np.einsum("gk,tki->tgi", g, S).reshape(-1, 3); sa = np.arctan2(S[:, 0] - mid[0], mid[2] - S[:, 2]); sr = np.hypot(S[:, 0] - mid[0], S[:, 2] - mid[2])
    at = cKDTree(np.c_[a[wall] * .08, Q[wall, 1]]).query(np.c_[sa * .08, S[:, 1]])[1]; at = r[wall][at]; S = S[(sr > at - .002) & (sr < at + .004)]; sa = np.arctan2(S[:, 0] - mid[0], mid[2] - S[:, 2]); meet = np.array([np.quantile(S[k, 1], .98) if (k := np.abs((sa - w + np.pi) % (2 * np.pi) - np.pi) < .09).any() else -1 for w in way]); meet = np.maximum(np.interp(a, way, meet, period=2 * np.pi), low); t = np.clip((Q[:, 1] - meet - HEM[0]) / (HEM[1] - HEM[0]), 0, 1); k = 1 - t * t * (3 - 2 * t)
    out = np.stack([Q[:, 0] - mid[0], Q[:, 2] - mid[2]], 1) / r[:, None]; print("collar meets the cloth up to %.1f mm over its edge" % (1e3 * (meet - low).max()))
    row = [wall & (h > lo) & (h <= hi) for lo, hi in zip((-.1,) + ROWS, ROWS)]; line = lambda at, n, y: even(at, a[row[n]], y[row[n]], .16)
    for n, w in enumerate(row):
        e, y = line(a[w], n, r), line(a[w], n, Q[:, 1])
        if n == 3: lo, hi = line(a[w], 2, Q[:, 1]), line(a[w], 4, Q[:, 1]); e = line(a[w], 2, r) + (line(a[w], 4, r) - line(a[w], 2, r)) * (y - lo) / (hi - lo)      # only the ribs have corners in this row, the hollows between them run straight past it
        d = k[w] * (e - r[w]); new[w, 0] += out[w, 0] * d; new[w, 2] += out[w, 1] * d; new[w, 1] += k[w] * (y - Q[w, 1])
    M.D["POSITION"][v] = new.astype(np.float32); M.shade(tris); print("collar: %d corners moved, most %.1f mm" % ((np.abs(new - Q).max(1) > 1e-5).sum(), 1e3 * np.linalg.norm(new - Q, axis=1).max()))

def gear(B, name, fine, like=None):
    pr = B.prim(name); D = {k: B.get(pr, k) for k in pr["attributes"]}; I = B.tris(pr); P = D["POSITION"].astype(float); W = D["WEIGHTS_0"].astype(float); W /= W.sum(1)[:, None]; hw = (W * (D["JOINTS_0"] == B.names.index("head"))).sum(1); M = Mesh(D, I); was = len(I); moved = np.zeros(len(P)); book = []
    ps = parts(P, I, hw[I].min(1) > .5); box = [(P[I[t]].reshape(-1, 3).min(0), P[I[t]].reshape(-1, 3).max(0)) for t in ps]; wide = [k for k in range(len(ps)) if box[k][1][0] - box[k][0][0] > .3]; todo = []
    for up in (1, -1):      # two pairs: strap outside, cushion inside
        two = sorted([k for k in wide if (box[k][1][1] + box[k][0][1] > 2 * 1.40) == (up > 0)], key=lambda k: -box[k][1][0]); y = P[np.unique(I[ps[two[0]]])]; y = y[np.abs(y[:, 0]) < .03].mean(0) - MID; y[0] = 0; y /= np.linalg.norm(y); x = np.array([1., 0, 0]); strap, soft = [Ring(P, I[ps[k]], MID, np.cross(x, y), x, y, False, even_band) for k in two]
        if up < 0:      # the chin: the cushion slips under the strap's edge
            a = np.degrees(strap.A); h = np.clip((np.minimum(a, 180 - a) - 14) / 14, 0, 1); h = h * h * (3 - 2 * h); soft.new[2] = np.where(h > 0, np.minimum(soft.new[2], strap.new[3] - TUCK) * h + soft.new[2] * (1 - h), soft.new[2]); soft.new[1] -= h * np.maximum(0, soft.new[1] - (strap.new[1] - UNDER))
        todo += [(ps[two[0]], strap, "band"), (ps[two[1]], soft, "band")]
    for sd in (-1, 1):      # cup, line, disc: ovals round one axis
        own = sorted([k for k in range(len(ps)) if k not in wide and np.sign(box[k][0][0] + box[k][1][0]) == sd and box[k][1][1] - box[k][0][1] > .08], key=lambda k: np.abs(np.r_[box[k][0][0], box[k][1][0]]).max()); disc = own[-1]; v = P[np.unique(I[ps[disc]])]
        o = v.mean(0); ax = np.linalg.svd(v - o)[2][2]; ax *= np.sign(ax[0]) * sd; y = np.array([0, 1., 0]) - ax * ax[1]; y /= np.linalg.norm(y); x = np.cross(y, ax)
        for k in own + [k for k in range(len(ps)) if k not in wide and k not in own and np.sign(box[k][0][0] + box[k][1][0]) == sd]:      # the petals and the dot ride on the lid
            if k not in own: todo.append((ps[k], lid, "petal")); continue
            lid = Ring(P, I[ps[k]], (box[k][0] + box[k][1]) / 2 * [0, 1, 1] + [o[0], 0, 0], ax, x, y, True, even_cup); todo.append((ps[k], lid, "cup"))
    for tris, ring, kind in todo:
        q = np.zeros((M.n, 3)); v = np.unique(M.I[tris]); q[v] = ring.share(M.D["POSITION"][v].astype(float))
        if fine and kind != "petal": tris, q = M.split(tris, q, ring.long, ring.mid)
        v = np.unique(M.I[tris]); new = ring.place(q[v]); old = M.D["POSITION"][v].astype(float); d = np.linalg.norm(new - old, axis=1) * 1e3; print(name, kind, "corners", len(v), "triangles", len(tris), "moved mm: half of them %.1f, most %.1f" % (np.median(d), d.max())); M.D["POSITION"][v] = new.astype(np.float32)
        if kind == "band": M.shade(tris)
        if kind == "petal" and fine:
            v = np.unique(M.I[tris]); q = np.zeros((M.n, 3)); q[v] = M.D["POSITION"][v]; part = np.full(M.n, -1); part[v] = np.arange(len(v)); f = Leaf(q[v], part[M.I[tris]]); f.w = np.r_[f.w, -1][part]; n = M.n; _, q = M.split(tris, q, f.long, f.mid); M.D["POSITION"][n:] = q[n:].astype(np.float32)
    if fine: hem(M)
    for k in D: B.put(pr, k, M.D[k])
    i = pr["indices"]; t = B.data[i].dtype; t = np.uint32 if M.n > 65535 else t; B.data[i] = M.I.reshape(-1, 1).astype(t); B.j["accessors"][i]["count"] = M.I.size; B.j["accessors"][i]["componentType"] = {np.dtype(np.uint32): 5125, np.dtype(np.uint16): 5123}[np.dtype(t)]
    print(name, was, "->", len(M.I), "triangles")

if __name__ == "__main__":
    b = Body(sys.argv[1]); gear(b, "girl_suit_LOD0", True); gear(b, "girl_suit_LOD1", False); b.write(sys.argv[2])
