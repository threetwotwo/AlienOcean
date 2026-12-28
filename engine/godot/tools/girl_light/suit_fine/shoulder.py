"""Her shoulders and armpits (28 Dec 2026, Gary: "Check shoulder area seems a bit broken", "Shoulder armpit neck cheeks need to be cleaner").
  shoulder.py GIRL.glb OUT.glb                 before make.py; also writes OUT.npz: the points it moved and how far each belongs to the mended field, and girl_bind.json beside it (GIRL's, with the arm's new bones: arm_bones.py)
  shoulder.py poses DUMP.bin ... shoulder_poses.npz   fourteen arm positions from tools/girl_clip_dump.gd, as far from each other as can be (kept beside this file)
What was wrong: cloth went from "hangs on the trunk" to "hangs on the arm" within two centimetres that lay crumpled in the made pose, arm down. An arm that reached forward pulled those crumbs to five times their length and they stood up as spikes;
and sleeve and trunk hang on two nets of the moving cloth that know nothing of each other, right up to the seam.
Here the change is spread over the cloth round the whole armhole, as in a jacket cut with a gusset, the cloth is laid so that it is smooth in all fourteen positions at once, and near the seam the nets let go of it."""
import json, os, sys
import numpy as np
from scipy.sparse import coo_matrix, csr_matrix, diags, identity
from scipy.sparse.csgraph import connected_components, dijkstra
from scipy.sparse.linalg import splu
from scipy.spatial import cKDTree
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.dirname(HERE)]
from arm_bones import FORE, named, old, shared, turned
from sleeve import leaning, shaped
ARM = ("upperarm", "lowerarm", "hand", "index", "middle", "ring", "pinky", "thumb", "palm")
WIDE_LOW, WIDE_TOP, KEEP = .085, .050, .015      # m of cloth on each side of the seam, in the armpit and on top; how strongly a point under the arm holds to where it was; on the shoulder and towards the edge of the field far more, or patch and stitched lines slide

def ramp(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def poses(files, out):
    A, names = [], None
    for f in files:
        b = open(f, "rb"); h = json.loads(b.read(int(np.frombuffer(b.read(4), "<u4")[0]))); n = len(h["bones"]); names = old(names or h["bones"])
        A.append(np.frombuffer(b.read(), "<f4").reshape(-1, 1 + 12 * (n + h["hair"]) + h.get("cloth", 0) + h.get("pack", 0))[:, 1:1 + 12 * n].reshape(-1, n, 4, 3)[:, [h["bones"].index(q) for q in names]])
    A = np.concatenate(A); k = [names.index(q) for q in ("spine_03", "upperarm_l", "upperarm_r")]; R = [A[:, i, :3] for i in k]; f = np.concatenate([np.einsum("nij,nkj->nik", R[i], R[0]).reshape(-1, 9) for i in (1, 2)], 1); pick = [int(np.abs(f - f.mean(0)).sum(1).argmin())]
    while len(pick) < 14: pick.append(int(np.min([np.linalg.norm(f - f[i], axis=1) for i in pick], 0).argmax()))
    np.savez_compressed(out, names=np.array(names), M=A[pick]); print(out, pick)

def four(D):      # a point keeps four joints; the fifth fades out before it is dropped, so there is no step in the cloth
    D = np.maximum(D - np.sort(D, 1)[:, -5][:, None], 0); return D / D.sum(1)[:, None]

def mend(P, I, K, W, loose, names, pose, bones):
    """P points, I triangles, K joints and W weights of four, loose = how far the moving cloth may carry a point. Gives them back mended (what each hangs on without the arm's new bones), and how far each point belongs to the mended field"""
    key, first = np.unique((P * 2e5).round().astype(int), axis=0, return_index=True, return_inverse=True)[1:][::-1]; key = key.ravel(); n = len(first); V = P[first].astype(float); T = key[I]; T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 2] != T[:, 0])]
    E = np.unique(np.sort(np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), 1), axis=0); long_ = np.maximum(np.linalg.norm(V[E[:, 0]] - V[E[:, 1]], axis=1), 5e-4); G = csr_matrix((np.r_[long_, long_], (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), (n, n))
    D = np.zeros((n, len(names))); [np.add.at(D, (np.arange(n), K[first, a]), W[first, a]) for a in range(4)]; D /= D.sum(1)[:, None]; low = loose[first].astype(float); own = np.zeros(n); pose = np.concatenate([pose, turned(pose, names, bones)], 1); whole = connected_components(G, directed=False)[1]; new = V.copy(); D0 = D.copy()
    for side in "lr":
        arm = D0[:, [i for i, b in enumerate(names) if b.startswith(ARM) and b.endswith("_" + side)]].sum(1); cross = E[(arm[E[:, 0]] - .5) * (arm[E[:, 1]] - .5) < 0]; body = np.bincount(whole[cross[:, 0]]).argmax(); seam = np.unique(cross); seam = seam[whole[seam] == body]
        d = dijkstra(G, directed=False, indices=seam, min_only=True); lowest = V[seam, 1].min(); wide = WIDE_LOW + (WIDE_TOP - WIDE_LOW) * ramp(lowest + .03, lowest + .12, V[:, 1])
        on = whole == body; other = cKDTree(V[~on]).query(V, distance_upper_bound=.02)[0]; field = on & (d < wide) & ~((other < .010) & (d > .012)); F = np.nonzero(field)[0]; at = np.full(n, -1); at[F] = np.arange(len(F))
        # hanging: from trunk to sleeve in one even slope
        g = csr_matrix((np.r_[1 / long_, 1 / long_], (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), (n, n)); L = (diags(np.asarray(g.sum(1)).ravel()) - g).tocsr(); D[F] = splu(L[F][:, F].tocsc()).solve(-(L[F][:, ~field] @ D0[~field]))
        D[F] = four(D[F]); A = four(shared(D, V, names, bones))
        # laying: smooth in every one of the positions at once
        u = csr_matrix((np.ones(2 * len(E)), (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), (n, n)); u = (identity(n) - diags(1 / np.maximum(np.asarray(u.sum(1)).ravel(), 1)) @ u).tocsr(); near = np.unique(np.r_[F, E[field[E[:, 0]], 1], E[field[E[:, 1]], 0]]); near = near[on[near]]; U = u[near]
        hold = KEEP + .5 * ramp(lowest + .02, lowest + .09, V[F, 1]) + .15 * ramp(.35, 1., d[F] / wide[F]); hold = np.repeat(hold, 3); N = diags(hold, format="csc"); r = hold * V[F].ravel(); made = np.zeros((1, A.shape[1], 4, 3)); made[:, :, :3] = np.eye(3)
        for q, M in enumerate(np.concatenate([made, pose])):
            B = np.einsum("nb,bij->nij", A, M); rest = np.einsum("ni,nij->nj", V, B[:, :3]) + B[:, 3]; rest[F] = B[F, 3]; c = np.arange(3 * len(F)).reshape(-1, 3); X = coo_matrix((B[F, :3].transpose(0, 2, 1).ravel(), (np.repeat(c, 3, 1).ravel(), np.tile(c, (1, 3)).ravel())), (3 * len(F),) * 2).tocsr()
            J = coo_matrix(U[:, F]); J = csr_matrix((np.repeat(J.data, 3), ((J.row[:, None] * 3 + np.arange(3)).ravel(), (J.col[:, None] * 3 + np.arange(3)).ravel())), (3 * len(near), 3 * len(F))) @ X; k = .3 if q == 0 else 1.; N = N + k * (J.T @ J); r = r - k * (J.T @ (U @ rest).ravel())
        new[F] = splu(N.tocsc()).solve(r).reshape(-1, 3); low[F] *= ramp(.006, .05, d[F]); own[F] = np.maximum(own[F], 1 - ramp(.75, 1., d[F] / wide[F]))
        print("shoulder", side, len(F), "points, moved", np.round(np.percentile(np.linalg.norm(new[F] - V[F], axis=1) * 1000, [50, 90, 100]), 1), "mm")
    return new[key], D[key], low[key], own[key]
def parted(b):      # the near body's points, its triangles and which piece each is of (pieces.png), and a cloud of points all over some of them
    from PIL import Image
    Z = np.asarray(Image.open(HERE + "/pieces.png")).astype(int); grid = np.array([(i, j, 6 - i - j) for i in range(7) for j in range(7 - i)]) / 6.; pr = b.prim("girl_suit_LOD0"); P, I = b.get(pr, "POSITION").astype(float), b.tris(pr); c = np.clip((b.get(pr, "TEXCOORD_0")[I].mean(1) * len(Z)).astype(int), 0, len(Z) - 1)
    return P, I, Z[c[:, 1], c[:, 0]], lambda T: np.einsum("gk,tki->tgi", grid, P[T]).reshape(-1, 3)

def moved(b, was, new):      # the same places in all three bodies
    tree = cKDTree(was)
    for lod in range(3): pr = b.prim("girl_suit_LOD%d" % lod); V = b.get(pr, "POSITION"); d, i = tree.query(V); k = d < 1e-5; V[k] = new[i[k]]; b.put(pr, "POSITION", V)

def sits(b, reach=.055, into=.004, give=.014, far=.075):
    """The collar floated up to four centimetres over her back: from behind one looked under it, into the dark. Its lower edge comes down a little (give) and the cloth rises to it for the rest, in one slope from her back to her neck; the straps lie on that slope. (The collar alone, drawn down all the way, hung over her back like a tongue.)"""
    P, I, q, dense = parted(b); C = P[np.unique(I[q == 9])]; mid = (C.min(0) + C.max(0)) / 2; S = dense(I[q == 0]); S = S[(S[:, 1] > 1.10) & (S[:, 1] < 1.26)]; turn = lambda x: np.arctan2(x[:, 0] - mid[0], x[:, 2] - mid[2]); wide = lambda x: np.hypot(x[:, 0] - mid[0], x[:, 2] - mid[2])
    out = wide(C) > .070; low = np.percentile(C[out][:, 1], 3); rim = np.median(wide(C[out & (C[:, 1] < low + .003)])); S = S[np.abs(wide(S) - rim) < .004]; way = np.arange(72) * np.pi / 36; near = np.abs((turn(S)[:, None] - way + np.pi) % (2 * np.pi) - np.pi) < .07
    top = np.array([S[k, 1].max() if k.any() else np.nan for k in near.T]); top = np.interp(way, way[np.isfinite(top)], top[np.isfinite(top)], period=2 * np.pi); w = np.exp(-(((way[:, None] - way + np.pi) % (2 * np.pi) - np.pi) / .16) ** 2); top = w @ top / w.sum(1); gap = np.clip(low - top + into, 0, .05); down = np.minimum(gap, give)
    round_ = lambda x, v: np.interp(turn(x), way, v, period=2 * np.pi); new = C.copy(); new[:, 1] -= round_(C, down) * np.clip((low + reach - C[:, 1]) / reach, 0, 1); moved(b, C, new)
    X = P[np.unique(I[np.isin(q, (0, 5, 6))])]; X = X[(X[:, 1] > 1.0) & (wide(X) < rim + far)]; d = np.hypot(np.maximum(wide(X) - rim, 0), np.minimum(X[:, 1] - round_(X, top), 0)); new = X.copy(); new[:, 1] += round_(X, gap - down) * (1 - ramp(0, far, d)); moved(b, X, new); print("collar: its edge came down by up to %.1f mm, the cloth rose to it by up to %.1f" % (down.max() * 1000, (new - X)[:, 1].max() * 1000))

def aside(b, gap=.002):
    """Her two shoulder straps ran up to eighteen millimetres deep through the ribs of the collar, and their edge came out of it like a saw. They lie so much further out now, and as high above the shoulder as before"""
    P, I, q, dense = parted(b)
    C = dense(I[q == 9]); S = P[I[q == 0]]; S = dense(I[q == 0][(S[:, :, 1].min(1) > 1.12) & (S[:, :, 1].max(1) < 1.26)]); mid = (C.min(0) + C.max(0)) / 2; mid[1] = 0; flat = np.array([1., 0, 1.])
    turn = lambda x: np.arctan2(x[:, 2] - mid[2], x[:, 0] - mid[0]); wide = lambda x: np.linalg.norm((x - mid) * flat, axis=1); rim = cKDTree(np.c_[turn(C) * .08, C[:, 1]])      # how far out the collar goes, at each place round it and each height
    def inside(x): k = rim.query_ball_point(np.c_[turn(x) * .08, x[:, 1]], .006); return np.array([wide(C[j]).max() if len(j) else 0 for j in k]) + gap - wide(x)
    ground = cKDTree(S[:, [0, 2]]); high = lambda x: np.array([S[j, 1].max() if len(j) else np.nan for j in ground.query_ball_point(x[:, [0, 2]], .003)])      # the shoulder under a place: the highest cloth there
    s = np.unique(I[np.isin(q, (5, 6))]); s = s[P[s, 1] > 1.08]; X = P[s]; new = X.copy(); far = np.linalg.norm(X[:, None] - X[None], axis=2); near = 1 - ramp(.015, .070, far); w = np.exp(-(far / .010) ** 2); w /= w.sum(1)[:, None]; way = (X - mid) * flat; way /= np.linalg.norm(way, axis=1)[:, None]; go = np.zeros(len(X))
    for _ in range(6):
        go += w @ (np.clip(inside(new), 0, .03)[None] * near).max(1); new = X + way * go[:, None]; up = w @ np.clip(np.nan_to_num(high(new) - high(X)), -.015, .004); new[:, 1] = X[:, 1] + up * ramp(0, .002, go)
    print("straps: %d points moved, up to %.1f mm; still in the collar: %d, was %d" % ((go > 1e-4).sum(), np.linalg.norm(new - X, axis=1).max() * 1000, (inside(new) > gap).sum(), (inside(X) > gap).sum())); moved(b, X, new)

def finer(b, pr, arm, most=.009):
    """Round the armhole the cloth gets more corners before it is laid: it bends most there, and with a corner every two centimetres the knitted ribs broke into zigzags as soon as an arm reached forward (seen in the garden, 28 Dec 2026)"""
    from bodyfile import split
    n = len(b.get(pr, "POSITION"))
    for low in (.02, .08):
        a = arm(); P = b.get(pr, "POSITION").astype(float); I = b.tris(pr); e = np.maximum.reduce([np.linalg.norm(P[I[:, k]] - P[I[:, (k + 1) % 3]], axis=1) for k in range(3)]); on = (a > low) & (a < 1 - low); big = np.zeros(len(P), bool); big[I[(e > most) & on[I].all(1)]] = True; split(b, pr, lambda P, c: on & big, .002)
    print("round the armholes:", n, "points before,", len(b.get(pr, "POSITION")), "now;", len(b.tris(pr)), "triangles")

if __name__ == "__main__":
    if sys.argv[1] == "poses": poses(sys.argv[2:-1], sys.argv[-1]); sys.exit()
    from bodyfile import Body
    here, there = (os.path.join(os.path.dirname(os.path.abspath(q)), "girl_bind.json") for q in sys.argv[1:3]); bones = json.load(open(here))["bones"]; os.system('%s %s/arm_bones.py %s %s' % (sys.executable, HERE, here, there)); b = Body(sys.argv[1]); was = list(b.names); z = np.load(HERE + "/shoulder_poses.npz"); names = [str(q) for q in z["names"]]; pose = z["M"][:, [names.index(q) for q in b.names]].astype(float); get = lambda pr, k: b.get(pr, k).copy(); part = lambda q: q / np.iinfo(q.dtype).max if q.dtype.kind == "u" else q.astype(float)
    hang = lambda pr: (lambda J, W, d: ([np.add.at(d, (np.arange(len(d)), J[:, a]), W[:, a]) for a in range(4)], d / d.sum(1)[:, None])[1])(get(pr, "JOINTS_0").astype(int), part(get(pr, "WEIGHTS_0")), np.zeros((len(get(pr, "JOINTS_0")), len(was)))); both = lambda D: np.stack([D[:, [i for i, q in enumerate(was) if q.startswith(("upperarm",) + FORE) and q.endswith("_" + e)]].sum(1) for e in "lr"], 1)
    sits(b); aside(b); pr = b.prim("girl_suit_LOD0"); finer(b, pr, lambda: both(hang(pr)).max(1)); P0 = get(pr, "POSITION"); new = shaped(P0.astype(float), both(hang(pr)), bones).astype(np.float32); print("sleeves: up to %.1f mm fuller, %.1f slimmer" % ((lambda d: (d.max(), -d.min()))(((new - P0) * get(pr, "NORMAL")).sum(1) * 1000))); done = mend(new, b.tris(pr), get(pr, "JOINTS_0").astype(int), part(get(pr, "WEIGHTS_0")), part(get(pr, "COLOR_0"))[:, 3], was, pose, bones); tree = cKDTree(P0); b.joints(named("l") + named("r")); arm = [i for i, q in enumerate(was) if q.startswith(("upperarm",) + FORE)]
    for lod in range(3):      # the lighter bodies' points are points of the near one
        pr = b.prim("girl_suit_LOD%d" % lod); I = b.tris(pr); P = get(pr, "POSITION"); d, i = tree.query(P); V, D, low, own = (q[i] for q in done); own = np.where(d < 1e-5, own, 0); on = own > 0; assert (d[own > 0] < 1e-5).all(); print("LOD", lod, on.sum(), "points; farthest from the near body's %.4f mm" % (d.max() * 1000))
        d0 = hang(pr); shape = both(d0); D = np.where(on[:, None], D, d0); sleeve = D[:, arm].sum(1) > 0; D = four(shared(D, P.astype(float), was, bones)); K = np.argsort(-D, 1)[:, :4]; W = np.take_along_axis(D, K, 1); there_ = shaped(P.astype(float), shape, bones); n = get(pr, "NORMAL"); n[sleeve] = leaning(P[sleeve].astype(float), n[sleeve].astype(float), shape[sleeve], bones); b.put(pr, "NORMAL", n); V = np.where(on[:, None], V, there_)
        for k, v, w in (("POSITION", V, sleeve | on), ("JOINTS_0", K, sleeve), ("WEIGHTS_0", W, sleeve), ("COLOR_0", np.c_[part(get(pr, "COLOR_0"))[:, :3], low], on)): q = get(pr, k); q[w] = v[w] if k == "JOINTS_0" or q.dtype.kind == "f" else np.round(v[w] * np.iinfo(q.dtype).max); b.put(pr, k, q)
        V = get(pr, "POSITION").astype(float); key = np.unique((P * 2e5).round().astype(int), axis=0, return_inverse=True)[1].ravel(); f = np.cross(V[I[:, 1]] - V[I[:, 0]], V[I[:, 2]] - V[I[:, 0]]); N = np.zeros((key.max() + 1, 3)); [np.add.at(N, key[I[:, q]], f) for q in range(3)]
        N = N[key]; N /= np.maximum(np.linalg.norm(N, axis=1), 1e-12)[:, None]; n = get(pr, "NORMAL"); N = N[on] * own[on, None] + n[on] * (1 - own[on, None]); N /= np.maximum(np.linalg.norm(N, axis=1), 1e-6)[:, None]; n[on] = N; b.put(pr, "NORMAL", n)
        if "TANGENT" in pr["attributes"]: t = get(pr, "TANGENT"); q = t[:, :3] - n * (t[:, :3] * n).sum(1)[:, None]; t[:, :3] = q / np.maximum(np.linalg.norm(q, axis=1), 1e-6)[:, None]; b.put(pr, "TANGENT", t)
        if lod == 0: np.savez_compressed(os.path.splitext(sys.argv[2])[0] + ".npz", at=V[on].astype(np.float32), own=own[on].astype(np.float32))
    b.write(sys.argv[2])
