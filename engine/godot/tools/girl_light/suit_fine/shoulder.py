"""Her shoulders and armpits (28 Dec 2026, Gary: "Check shoulder area seems a bit broken", "Shoulder armpit neck cheeks need to be cleaner").
  shoulder.py GIRL.glb OUT.glb                 before make.py; also writes OUT.npz: the points it moved and how far each belongs to the mended field
  shoulder.py poses DUMP.bin ... shoulder_poses.npz   ten arm positions from tools/girl_clip_dump.gd, as far from each other as can be (kept beside this file)
What was wrong: cloth went from "hangs on the trunk" to "hangs on the arm" within two centimetres that lay crumpled in the made pose, arm down. An arm that reached forward pulled those crumbs to five times their length and they stood up as spikes;
and sleeve and trunk hang on two nets of the moving cloth that know nothing of each other, right up to the seam.
Here the change is spread over the cloth round the whole armhole, as in a jacket cut with a gusset, the cloth is laid so that it is smooth in all ten positions at once, and near the seam the nets let go of it."""
import json, os, sys
import numpy as np
from scipy.sparse import coo_matrix, csr_matrix, diags, identity
from scipy.sparse.csgraph import connected_components, dijkstra
from scipy.sparse.linalg import splu
from scipy.spatial import cKDTree
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.dirname(HERE)]
ARM = ("upperarm", "lowerarm", "hand", "index", "middle", "ring", "pinky", "thumb", "palm")
WIDE_LOW, WIDE_TOP, KEEP = .085, .050, .015      # m of cloth on each side of the seam, in the armpit and on top; how strongly a point under the arm holds to where it was; on the shoulder and towards the edge of the field far more, or patch and stitched lines slide

def ramp(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def poses(files, out):
    A, names = [], None
    for f in files:
        b = open(f, "rb"); h = json.loads(b.read(int(np.frombuffer(b.read(4), "<u4")[0]))); names = h["bones"]; n = len(names)
        A.append(np.frombuffer(b.read(), "<f4").reshape(-1, 1 + 12 * (n + h["hair"]) + h.get("cloth", 0) + h.get("pack", 0))[:, 1:1 + 12 * n].reshape(-1, n, 4, 3))
    A = np.concatenate(A); k = [names.index(q) for q in ("spine_03", "upperarm_l", "upperarm_r")]; R = [A[:, i, :3] for i in k]; f = np.concatenate([np.einsum("nij,nkj->nik", R[i], R[0]).reshape(-1, 9) for i in (1, 2)], 1); pick = [int(np.abs(f - f.mean(0)).sum(1).argmin())]
    while len(pick) < 10: pick.append(int(np.min([np.linalg.norm(f - f[i], axis=1) for i in pick], 0).argmax()))
    np.savez_compressed(out, names=np.array(names), M=A[pick]); print(out, pick)

def mend(P, I, K, W, loose, names, pose):
    """P points, I triangles, K joints and W weights of four, loose = how far the moving cloth may carry a point. Gives them back mended, and how far each point belongs to the mended field"""
    key, first = np.unique((P * 2e5).round().astype(int), axis=0, return_index=True, return_inverse=True)[1:][::-1]; key = key.ravel(); n = len(first); V = P[first].astype(float); T = key[I]; T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 2] != T[:, 0])]
    E = np.unique(np.sort(np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), 1), axis=0); long_ = np.maximum(np.linalg.norm(V[E[:, 0]] - V[E[:, 1]], axis=1), 5e-4); G = csr_matrix((np.r_[long_, long_], (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), (n, n))
    D = np.zeros((n, len(names))); [np.add.at(D, (np.arange(n), K[first, a]), W[first, a]) for a in range(4)]; D /= D.sum(1)[:, None]; low = loose[first].astype(float); own = np.zeros(n); whole = connected_components(G, directed=False)[1]; new = V.copy(); D0 = D.copy()
    for side in "lr":
        arm = D0[:, [i for i, b in enumerate(names) if b.startswith(ARM) and b.endswith("_" + side)]].sum(1); cross = E[(arm[E[:, 0]] - .5) * (arm[E[:, 1]] - .5) < 0]; body = np.bincount(whole[cross[:, 0]]).argmax(); seam = np.unique(cross); seam = seam[whole[seam] == body]
        d = dijkstra(G, directed=False, indices=seam, min_only=True); lowest = V[seam, 1].min(); wide = WIDE_LOW + (WIDE_TOP - WIDE_LOW) * ramp(lowest + .03, lowest + .12, V[:, 1])
        on = whole == body; other = cKDTree(V[~on]).query(V, distance_upper_bound=.02)[0]; field = on & (d < wide) & ~((other < .010) & (d > .012)); F = np.nonzero(field)[0]; at = np.full(n, -1); at[F] = np.arange(len(F))
        # hanging: from trunk to sleeve in one even slope
        g = csr_matrix((np.r_[1 / long_, 1 / long_], (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), (n, n)); L = (diags(np.asarray(g.sum(1)).ravel()) - g).tocsr(); D[F] = splu(L[F][:, F].tocsc()).solve(-(L[F][:, ~field] @ D0[~field]))
        S = np.sort(D[F], 1)[:, -5]; D[F] = np.maximum(D[F] - S[:, None], 0); D[F] /= D[F].sum(1)[:, None]
        # laying: smooth in every one of the positions at once
        u = csr_matrix((np.ones(2 * len(E)), (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), (n, n)); u = (identity(n) - diags(1 / np.maximum(np.asarray(u.sum(1)).ravel(), 1)) @ u).tocsr(); near = np.unique(np.r_[F, E[field[E[:, 0]], 1], E[field[E[:, 1]], 0]]); near = near[on[near]]; U = u[near]
        hold = KEEP + .5 * ramp(lowest + .02, lowest + .09, V[F, 1]) + .15 * ramp(.35, 1., d[F] / wide[F]); hold = np.repeat(hold, 3); N = diags(hold, format="csc"); r = hold * V[F].ravel(); made = np.zeros((1, len(names), 4, 3)); made[:, :, :3] = np.eye(3)
        for q, M in enumerate(np.concatenate([made, pose])):
            B = np.einsum("nb,bij->nij", D, M); rest = np.einsum("ni,nij->nj", V, B[:, :3]) + B[:, 3]; rest[F] = B[F, 3]; c = np.arange(3 * len(F)).reshape(-1, 3); X = coo_matrix((B[F, :3].transpose(0, 2, 1).ravel(), (np.repeat(c, 3, 1).ravel(), np.tile(c, (1, 3)).ravel())), (3 * len(F),) * 2).tocsr()
            J = coo_matrix(U[:, F]); J = csr_matrix((np.repeat(J.data, 3), ((J.row[:, None] * 3 + np.arange(3)).ravel(), (J.col[:, None] * 3 + np.arange(3)).ravel())), (3 * len(near), 3 * len(F))) @ X; k = .3 if q == 0 else 1.; N = N + k * (J.T @ J); r = r - k * (J.T @ (U @ rest).ravel())
        new[F] = splu(N.tocsc()).solve(r).reshape(-1, 3); low[F] *= ramp(.006, .05, d[F]); own[F] = np.maximum(own[F], 1 - ramp(.75, 1., d[F] / wide[F]))
        print("shoulder", side, len(F), "points, moved", np.round(np.percentile(np.linalg.norm(new[F] - V[F], axis=1) * 1000, [50, 90, 100]), 1), "mm")
    k4 = np.argsort(-D, 1)[:, :4]; w4 = np.take_along_axis(D, k4, 1); w4 /= w4.sum(1)[:, None]; return new[key], k4[key], w4[key], low[key], own[key]
if __name__ == "__main__":
    if sys.argv[1] == "poses": poses(sys.argv[2:-1], sys.argv[-1]); sys.exit()
    from bodyfile import Body
    b = Body(sys.argv[1]); z = np.load(HERE + "/shoulder_poses.npz"); names = [str(q) for q in z["names"]]; pose = z["M"][:, [names.index(q) for q in b.names]].astype(float); get = lambda pr, k: b.get(pr, k).copy(); part = lambda q: q / np.iinfo(q.dtype).max if q.dtype.kind == "u" else q.astype(float)
    pr = b.prim("girl_suit_LOD0"); P0 = get(pr, "POSITION"); done = mend(P0, b.tris(pr), get(pr, "JOINTS_0").astype(int), part(get(pr, "WEIGHTS_0")), part(get(pr, "COLOR_0"))[:, 3], b.names, pose); tree = cKDTree(P0)
    for lod in range(3):      # the lighter bodies' points are points of the near one
        pr = b.prim("girl_suit_LOD%d" % lod); I = b.tris(pr); P = get(pr, "POSITION"); d, i = tree.query(P); V, K, W, low, own = (q[i] for q in done); own = np.where(d < 1e-5, own, 0); on = own > 0; assert (d[own > 0] < 1e-5).all(); print("LOD", lod, on.sum(), "points; farthest from the near body's %.4f mm" % (d.max() * 1000))
        for k, v in (("POSITION", V), ("JOINTS_0", K), ("WEIGHTS_0", W), ("COLOR_0", np.c_[part(get(pr, "COLOR_0"))[:, :3], low])): q = get(pr, k); q[on] = v[on] if k == "JOINTS_0" or q.dtype.kind == "f" else np.round(v[on] * np.iinfo(q.dtype).max); b.put(pr, k, q)
        V = get(pr, "POSITION").astype(float); key = np.unique((P * 2e5).round().astype(int), axis=0, return_inverse=True)[1].ravel(); f = np.cross(V[I[:, 1]] - V[I[:, 0]], V[I[:, 2]] - V[I[:, 0]]); N = np.zeros((key.max() + 1, 3)); [np.add.at(N, key[I[:, q]], f) for q in range(3)]
        N = N[key]; N /= np.maximum(np.linalg.norm(N, axis=1), 1e-12)[:, None]; n = get(pr, "NORMAL"); N = N[on] * own[on, None] + n[on] * (1 - own[on, None]); N /= np.maximum(np.linalg.norm(N, axis=1), 1e-6)[:, None]; n[on] = N; b.put(pr, "NORMAL", n)
        if "TANGENT" in pr["attributes"]: t = get(pr, "TANGENT"); q = t[on, :3] - N * (t[on, :3] * N).sum(1)[:, None]; t[on, :3] = q / np.maximum(np.linalg.norm(q, axis=1), 1e-6)[:, None]; b.put(pr, "TANGENT", t)
        if lod == 0: np.savez_compressed(os.path.splitext(sys.argv[2])[0] + ".npz", at=V[on].astype(np.float32), own=own[on].astype(np.float32))
    b.write(sys.argv[2])
