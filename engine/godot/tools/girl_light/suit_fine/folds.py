"""python folds.py GIRL.glb OUT.glb      where her skin lies against skin (28 Dec 2026): between her lips, behind her ears, in the corners of her eyes; after gear.py
What was wrong: the water's edge light and the wet film know only how a place is turned to the eye, not what lies in front of it. So the inside of her lips shone as a white line across her closed mouth, and her ears had bright creases.
How shut in every point of her skin is (0 open, 1 closed all round within REACH) is found with rays, and kept in the blue of its colour, which said until now only `inside of the mouth`; look/girl_light.gdshader takes those lights away by it. A point that stands within another piece of skin counts as closed. Needs numba."""
import os, sys
import numpy as np, numba as nb
from scipy.sparse import csr_matrix
from scipy.ndimage import binary_dilation
from scipy.spatial import cKDTree
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bodyfile import Body
REACH, RAYS, LIFT = .010, 40, .0003      # m, how far a ray looks; how many; how far over the skin it starts

def fan(n):      # even over the half ball, more where light counts more
    k = np.arange(n) + .5; r = np.sqrt(k / n); a = np.pi * (1 + 5 ** .5) * k; return np.stack([r * np.cos(a), r * np.sin(a), np.sqrt(1 - r * r)], 1)

@nb.njit(parallel=True)
def shut_in(P, N, D, start, near, A, E1, E2, reach):
    out = np.zeros(len(P))
    for i in nb.prange(len(P)):
        n = N[i]; h = np.zeros(3); h[0 if abs(n[0]) < .8 else 1] = 1; x = np.cross(h, n); x /= np.sqrt((x * x).sum()); y = np.cross(n, x); s = 0.
        for d in range(len(D)):
            r = x * D[d, 0] + y * D[d, 1] + n * D[d, 2]; best = reach
            for q in range(start[i], start[i + 1]):
                t = near[q]; p = np.cross(r, E2[t]); det = (E1[t] * p).sum()
                if abs(det) < 1e-14: continue
                v = P[i] - A[t]; u = (v * p).sum() / det
                if u < 0 or u > 1: continue
                c = np.cross(v, E1[t]); w = (r * c).sum() / det
                if w < 0 or u + w > 1: continue
                z = (E2[t] * c).sum() / det
                if 0 < z < best: best = z
            s += 1 - best / reach if best < reach else 0.
        out[i] = s / len(D)
    return out

@nb.njit(parallel=True)
def inside(P, A, B, C):      # is a point within the flesh behind another piece of skin (her lower lip stands a little into the upper one: rays from there meet nothing near): turns of the skin round the point
    out = np.zeros(len(P))
    for i in nb.prange(len(P)):
        s = 0.
        for t in range(len(A)):
            ax, ay, az, bx, by, bz, cx, cy, cz = A[t, 0] - P[i, 0], A[t, 1] - P[i, 1], A[t, 2] - P[i, 2], B[t, 0] - P[i, 0], B[t, 1] - P[i, 1], B[t, 2] - P[i, 2], C[t, 0] - P[i, 0], C[t, 1] - P[i, 1], C[t, 2] - P[i, 2]
            a, b, c = np.sqrt(ax * ax + ay * ay + az * az), np.sqrt(bx * bx + by * by + bz * bz), np.sqrt(cx * cx + cy * cy + cz * cz)
            s += np.arctan2(ax * (by * cz - bz * cy) + ay * (bz * cx - bx * cz) + az * (bx * cy - by * cx), a * b * c + (ax * bx + ay * by + az * bz) * c + (bx * cx + by * cy + bz * cz) * a + (cx * ax + cy * ay + cz * az) * b)
        out[i] = s / (2 * np.pi)
    return out

def unfold(B, name):      # in front of her right ear lobe the sculpture's net lies folded over itself, seen from below as torn skin: those few points are drawn even between their neighbours until no triangle looks inward
    pr = B.prim(name); P, N, I = B.get(pr, "POSITION").astype(float), B.get(pr, "NORMAL").astype(float), B.tris(pr); w = np.unique((P * 2e5).round().astype(np.int64), axis=0, return_inverse=True)[1].ravel(); n = w.max() + 1; Q = np.zeros((n, 3)); Q[w] = P; T = w[I]; T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]
    ear = np.linalg.norm(Q - [.107, 1.379, -.033], axis=1) < .014; e = np.unique(np.sort(np.r_[T[:, :2], T[:, 1:], T[:, ::2]], 1), axis=0); A = csr_matrix((np.ones(2 * len(e)), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), shape=(n, n)); T = T[ear[T].all(1)]; deg = np.maximum(np.asarray(A.sum(1)).ravel(), 1)
    def out(Q): f = np.cross(Q[T[:, 1]] - Q[T[:, 0]], Q[T[:, 2]] - Q[T[:, 0]]); return f
    side = np.sign((out(Q) * np.stack([np.bincount(w, N[:, k]) for k in range(3)], 1)[T].sum(1)).sum()); big = Q.copy();
    for _ in range(12): big = big + .6 * ear[:, None] * (A @ big / deg[:, None] - big)      # the ear with its small folds gone: which way its skin looks there
    def bad(Q): f, g = out(Q), out(big); a = f / np.maximum(np.linalg.norm(f, axis=1), 1e-15)[:, None]; b = g / np.maximum(np.linalg.norm(g, axis=1), 1e-15)[:, None]; return (a * b).sum(1) < -.2
    was = bad(Q); m = np.zeros(n); m[T[was]] = 1; count = was.sum(); R = Q.copy()
    for _ in range(2): m = np.maximum(m, .7 * np.minimum(A @ m, 1))
    for _ in range(40): R = R + (.6 * m * ear)[:, None] * (A @ R / deg[:, None] - R)
    print(name, "triangles folded over", int(count), "->", int(bad(R).sum()), "points moved", int((m > 0).sum()), "most %.1f mm" % (np.linalg.norm(R - Q, axis=1).max() * 1e3)); f = out(R) * side; v = np.zeros((n, 3)); [np.add.at(v, T[:, k], f) for k in range(3)]; v /= np.maximum(np.linalg.norm(v, axis=1), 1e-15)[:, None]
    k = (m > 0)[w]; h = m[w][k][:, None]; P[k] = R[w[k]]; x = N[k] * (1 - h) + v[w[k]] * h; N[k] = x / np.maximum(np.linalg.norm(x, axis=1), 1e-9)[:, None]; B.put(pr, "POSITION", P.astype(np.float32)); B.put(pr, "NORMAL", N.astype(np.float32))
    U = B.get(pr, "TEXCOORD_0").copy(); f = lambda t: (U[t[:, 1], 0] - U[t[:, 0], 0]) * (U[t[:, 2], 1] - U[t[:, 0], 1]) - (U[t[:, 1], 1] - U[t[:, 0], 1]) * (U[t[:, 2], 0] - U[t[:, 0], 0]); bare = np.abs(f(I)) < 1e-9; good = np.zeros(len(P), bool); good[I[~bare]] = True      # a triangle that lay hidden in the fold has no room on the paint's sheet, one dark dot is all it shows: it takes the paint of the skin beside it
    for t in I[bare & ear[w[I]].all(1)]: n = np.nonzero(good & np.isin(w, w[t]))[0]; U[t] = U[n[0]] if len(n) else U[t]
    B.put(pr, "TEXCOORD_0", U); return U, I, m[w][I].max(1) > .15

def even(relief, U, I, moved):      # the relief's sheet was baked for the net as it lay folded: on skin that has been drawn even its slopes throw bright splinters, so it is flat there (a dot beside those triangles too, where no other skin has its paint)
    S = relief.shape[0]; own = np.zeros((S, S), np.int8)
    for want in (False, True):
        for t in U[I[moved == want]]:
            q = t * S - .5; lo = np.maximum(np.floor(q.min(0)).astype(int), 0); hi = np.minimum(np.ceil(q.max(0)).astype(int), S - 1); y, x = np.mgrid[lo[1]:hi[1] + 1, lo[0]:hi[0] + 1]; M = np.c_[q[1] - q[0], q[2] - q[0]]; d = np.linalg.det(M)
            if abs(d) < 1e-9 or not x.size: continue
            u, v = np.linalg.solve(M, np.stack([x.ravel() - q[0, 0], y.ravel() - q[0, 1]])); on = ((u > -.02) & (v > -.02) & (u + v < 1.02)).reshape(x.shape); own[lo[1]:hi[1] + 1, lo[0]:hi[0] + 1][on] = 2 if want else 1
    flat = own == 2; wide = binary_dilation(flat, iterations=4) & (own == 0); out = relief.copy(); out[flat | wide] = (128, 128, 255); print("relief laid flat on", int(flat.sum()), "dots of skin"); return out

def folds(B, name):
    pr = B.prim(name); P, N, C, I = B.get(pr, "POSITION").astype(float), B.get(pr, "NORMAL").astype(float), B.get(pr, "COLOR_0"), B.tris(pr); top = 255. if C.dtype == np.uint8 else 65535. if C.dtype == np.uint16 else 1.
    N /= np.maximum(np.linalg.norm(N, axis=1), 1e-9)[:, None]; T = P[I][C[I][:, :, 2].max(1) < .5 * top]; mid = T.mean(1);      # brows and lashes lie on her skin, they shut nothing in
    big = np.linalg.norm(T - mid[:, None], axis=2).max(1); Q = P + N * LIFT; near = cKDTree(mid).query_ball_point(Q, REACH + np.quantile(big, .98)); start = np.r_[0, np.cumsum([len(q) for q in near])]
    e = shut_in(Q, N, fan(RAYS), start, np.concatenate([np.array(q, int) for q in near]).astype(np.int64), T[:, 0], T[:, 1] - T[:, 0], T[:, 2] - T[:, 0], REACH); head = np.where(P[:, 1] > 1.28)[0]; turn = inside(Q[head], *T[mid[:, 1] > 1.2].transpose(1, 0, 2)); turn *= np.sign(np.median(inside(Q[head[::50]] - N[head[::50]] * .003, *T[mid[:, 1] > 1.2].transpose(1, 0, 2)))); e[head[turn > .6]] = 1; w = np.unique((P * 2e5).round().astype(np.int64), axis=0, return_inverse=True)[1].ravel(); s = np.bincount(w, e) / np.bincount(w); e = s[w]
    e = np.clip((e - .16) / .34, 0, 1); e = e * e * (3 - 2 * e);
    C = C.copy(); skin = C[:, 2] < .5 * top; lips = (np.abs(P[:, 0]) < .055) & (P[:, 1] > 1.29) & (P[:, 1] < 1.368) & (P[:, 2] < -.07); v = np.round(e * top) if top > 1 else e
    C[:, 1] = np.where(skin & lips, v, 0).astype(C.dtype); C[:, 2] = np.where(lips, C[:, 2], np.maximum(C[:, 2], v)).astype(C.dtype); B.put(pr, "COLOR_0", C)      # her mouth in the green, all else in the blue: what lips shut in lies open when they part (`parted` in the shader), an ear never does. Brows and lashes, blue from the start, stay as they are
    print(name, "points", len(P), "shut in more than half", int((e > .5).sum()), "of them her mouth", int((e[skin & lips] > .5).sum()), "within another piece", int((turn > .6).sum())); return e

if __name__ == "__main__":
    b = Body(sys.argv[1]); moved = unfold(b, "girl_skin_LOD0"); [folds(b, "girl_skin_LOD%d" % k) for k in (0, 1)]; b.write(sys.argv[2])
    if len(sys.argv) > 4: Image.fromarray(even(np.asarray(Image.open(sys.argv[3]).convert("RGB")), *moved)).save(sys.argv[4])
