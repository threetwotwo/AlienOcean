"""finish.py 0.1.0 (giant tree thread, 27 Dec 2026): a grown giant (<name>.npz of grandmother.py ...) painted, thinned and written for the game.
usage: finish.py <in.npz> <out folder> [near triangles, 480000] [--look out.npz]      needs meshoptimizer, embreex, trimesh
Paint: every strand has its own lean of the giant's colour; hollows are deep in the coral's own hue (traced), backs and growing ends pale; `new` = how much an end still grows: the night glow lives there (alpha).
Out: <name>.partNN.raw (near, in blocks), <name>_shade.raw, <name>_col.raw: the form tools/blockout/coral_trees_bake.gd reads."""
import sys, os, struct, time, json
import numpy as np
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix, diags
from scipy.sparse.csgraph import connected_components
srgb = lambda s: ((np.array([int(s[i:i + 2], 16) for i in (1, 3, 5)]) / 255 + .055) / 1.055) ** 2.4
step = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
PAINT = dict(deep="#5a1638", live="#d2566c", tip="#ffc3a4", lean=["#cf4f6b", "#dd6a5c", "#e58d62", "#b23d63", "#a4587c", "#e08488"])      # rose, coral, apricot, raspberry, mauve, pale rose: old wood as many strands of one family of colours. (One pink all over read as flesh in the game, 27 Dec)

def links(F, n):
    e = np.vstack([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]); A = coo_matrix((np.ones(2 * len(e), "f4"), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (n, n)).tocsr(); A.data[:] = 1; return A
def normals(V, F): n = np.zeros((len(V), 3)); q = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); [np.add.at(n, F[:, k], q) for k in range(3)]; return (n / (np.linalg.norm(n, axis=1)[:, None] + 1e-12)).astype("f4")
def whole(V, F, keep=.002):      # only what hangs together: crumbs go
    c = connected_components(links(F, len(V)), directed=False)[1]; n = np.bincount(c[F[:, 0]]); big = n > keep * len(F); print("pieces", (n > 0).sum(), "kept", big.sum(), "largest", n.max(), "crumbs", n[~big].sum()); return F[big[c[F[:, 0]]]]
def tight(V, F, *more): u, f = np.unique(F, return_inverse=True); return (V[u], f.reshape(-1, 3), *[m[u] for m in more])
def thin(V, F, N, n, normal=.35, extra=None, extra_w=.25, lock=None, err=1.):      # meshoptimizer's own library, called with its types spelled out (its Python wrapper hands the error over as an int); lock: 1 = this point stays where it is. -> triangles, how far off (m)
    import ctypes as ct; from meshoptimizer._loader import lib; f = lib.meshopt_simplifyWithAttributes; f.restype = ct.c_size_t; z, p = ct.c_size_t, ct.c_void_p; f.argtypes = [p, p, z, p, z, z, p, z, p, z, p, z, ct.c_float, ct.c_uint, p]
    V, I = np.ascontiguousarray(V, "f4"), np.ascontiguousarray(F, "u4").ravel(); A = np.ascontiguousarray(N if extra is None else np.c_[N, extra], "f4"); W = np.r_[np.full(3, normal), np.full(A.shape[1] - 3, extra_w)].astype("f4"); out = np.zeros_like(I); e = np.zeros(1, "f4"); L = None if lock is None else np.ascontiguousarray(lock, "u1")
    k = f(out.ctypes.data, I.ctypes.data, len(I), V.ctypes.data, len(V), 12, A.ctypes.data, 4 * A.shape[1], W.ctypes.data, A.shape[1], None if L is None else L.ctypes.data, int(n) * 3, err, 0, e.ctypes.data); return out[:k].reshape(-1, 3).astype("i8"), float(e[0]) * np.ptp(V, 0).max()
def hollow(V, N, F, rays=40, far=2.5, seed=1):      # how much of the open water a point does not see within `far` m: 0 open .. 1 buried
    from embreex import rtcore_scene; from embreex.mesh_construction import TriangleMesh
    s = rtcore_scene.EmbreeScene(); TriangleMesh(s, V.astype("f4")[F]); g = np.random.default_rng(seed); out = np.zeros(len(V), "f4"); o = (V + N * .012).astype("f4")
    for k in range(rays): d = g.normal(size=(len(V), 3)); d = N + d / np.linalg.norm(d, axis=1)[:, None] * .98; d /= np.linalg.norm(d, axis=1)[:, None] + 1e-9; l = s.run(o, d.astype("f4"), query="DISTANCE"); out += np.where((l >= 0) & (l < far), 1 - l / far, 0)
    return out / rays

def paint(z, V, N, F, W, S, P=PAINT, seed=3):
    """-> colour (linear), how much still grows, how deep it lies, how many polyps stand open"""
    tag, kin = z["tag_of"][W], z["kin_of"]; tips = z["tips"]; d, i = cKDTree(tips[:, :3]).query(V, workers=-1); new = np.where(tag == 2, step(2.0, .7, d / tips[i, 3]), 0) + .30 * step(1.1, .1, d); new = np.clip(new, 0, 1)
    ao = hollow(V, N, F); g = np.random.default_rng(seed); n = len(kin); lean = np.array([srgb(c) for c in P["lean"]]); tone = lambda m, a: g.dirichlet(np.full(len(lean), a), m) @ lean; family = tone(kin.max() + 2, .18); w = .62 * family[kin] + .26 * tone(n, .25) + .12 * srgb(P["live"]); light = g.uniform(.80, 1.18, n) * g.uniform(.86, 1.12, kin.max() + 2)[kin]
    A = links(F, len(V)); A = diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)).astype("f4") @ A; C = w[W] * light[W][:, None]
    for _ in range(6): C = .4 * C + .6 * (A @ C)
    bow = ((A @ V - V) * N).sum(1)
    for _ in range(3): bow = A @ bow
    back = np.clip(-bow / (np.std(bow) + 1e-9), -1.5, 1.5) / 1.5      # + on the backs of the folds, - in their valleys
    m = (np.clip(ao * 1.5 - .12, 0, 1) ** .9 * .88)[:, None]; C = C * (1 - m) + srgb(P["deep"]) * (.55 + .45 * C / (C.mean(1)[:, None] + .02) * .7) * m; C *= (1 + .20 * back)[:, None]; t = (step(.15, 1., new) * .85)[:, None]; own = family[kin[W]]; own = own / own.max(1)[:, None]; C = C * (1 - t) + (srgb(P["tip"]) * (.62 + .38 * own)) * t * (1 - .45 * ao)[:, None]      # (each crown pales toward its own tone)
    for _ in range(2): C = .5 * C + .5 * (A @ C)
    cover = np.clip(.30 + .40 * back + .22 * N[:, 1] + .55 * np.exp(-d / .5) - 1.1 * np.clip(ao - .25, 0, 1), 0, 1)
    for _ in range(3): cover = A @ cover
    return np.clip(C, 0, 1), new, ao, cover
def raw(f, V, N, C, a, F, uv=None): open(f, "wb").write(struct.pack("<ii", len(V), F.size) + V.astype("<f4").tobytes() + N.astype("<f4").tobytes() + np.c_[np.sqrt(np.clip(C, 0, 1)), a].astype("<f4").tobytes() + F.astype("<i4")[:, ::-1].tobytes() + (b"" if uv is None else uv.astype("<f4").tobytes()))

if __name__ == "__main__":
    f, out = sys.argv[1:3]; near = int(sys.argv[3]) if len(sys.argv) > 3 and sys.argv[3].isdigit() else 480000; os.makedirs(out, exist_ok=True); name = os.path.basename(f)[:-4]; t0 = time.time(); z = dict(np.load(f)); say = lambda *a: print(round(time.time() - t0, 1), *a, flush=True)
    V, F, N, W, S = z["V"], z["F"], z["N"], z["W"], z["S"]; F = whole(V, F); V, F, N, W, S = tight(V, F, N, W, S); N = normals(V, F); say("skin", len(V), len(F)); f1, e = thin(V, F, N, near); V1, F1, N1, W1, S1 = tight(V, f1, N, W, S); say("near", len(V1), len(F1), "off by %.3f m" % e); C, new, ao, cover = paint(z, V1, N1, F1, W1, S1); say("paint", C.mean(0).round(3), "hollow", ao.mean().round(3))
    for old in os.listdir(out): os.remove(os.path.join(out, old)) if old.startswith(name + ".part") else None
    cell = 9.; mid = V1[F1].mean(1); k = np.floor((mid - V1.min(0)) / [cell, 99, cell]).astype(int); k = k[:, 0] * 100 + k[:, 2]; sizes = []      # in blocks 9 m wide: what is far off or behind her costs little; their edges stay put when Godot thins them (it locks open borders), so no gap opens
    for j, q in enumerate(sorted(set(k))): v, f_, n_, c_, a_, u_ = tight(V1, F1[k == q], N1, C, new, np.c_[cover, ao]); raw(os.path.join(out, "%s.part%02d.raw" % (name, j)), v, n_, c_, a_, f_, u_); sizes.append(len(f_))
    say("blocks", len(sizes), "largest", max(sizes)); f2, e = thin(V1, F1, N1, 60000, .05); V2, F2, N2 = tight(V1, f2, N1); say("shade", len(F2), "off by %.3f m" % e)
    raw(os.path.join(out, name + "_shade.raw"), V2, N2, np.ones((len(V2), 3)), np.zeros(len(V2)), F2); f3, e = thin(V2, F2, N2, 26000, .05); V3, F3, N3 = tight(V2, f3, N2); say("solid", len(F3), "off by %.3f m" % e); raw(os.path.join(out, name + "_col.raw"), V3, N3, np.ones((len(V3), 3)), np.zeros(len(V3)), F3)
    if "--look" in sys.argv: np.savez(sys.argv[sys.argv.index("--look") + 1], V=V1, F=F1, N=N1, C=C, W=W1, new=new, ao=ao, cover=cover)
