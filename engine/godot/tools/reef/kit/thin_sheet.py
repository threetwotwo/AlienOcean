"""thin_sheet.py 0.2.0 (big corals, 27 Dec 2026): makes a leaf, shelf or plate coral coarser without tearing its rim, and tells such a coral which rock it stands on.
Cause it cures (Gary, on a zoom of the rose shelf: "Lots of artifacts going on"): the kits' quadric thinning (fast_simplification) keeps volume only, so on a sheet it lays triangles as long as a hand and as thin as a rib:
the paint and the light run over them in streaks and a rim with a rib every 3 cm ends in saw teeth. Here every triangle must stay near even-sided (qualitythr) and the flat places keep their share (planar weight), and
the detail goes where she looks: the upper side, the rim and the ribs first, the underside and what is buried last. Even patches (Voronoi on the skin) were tried first: they tear a rim 1.4 cm thick.
  seen(V, F, N, buried)        -> weight per point
  even(V, F, N, tris, weight)  -> points, triangles
  Ground(scene, file, n)       -> the rock under the n-th coral of that file, in the coral's own frame (y up): G(x, z) = height, G.low(x, z) = the lowest rock within a hand's width (a cliff's edge falls away there)
needs: pip install pymeshlab trimesh embreex; apt-get install libopengl0 libglu1-mesa"""
import json, os, sys
import numpy as np
from scipy import ndimage
HERE = os.path.dirname(os.path.abspath(__file__))


def bend(V, F, N):      # how sharply the skin turns at each point, radians a cm
    e = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]); k = np.linalg.norm(N[e[:, 0]] - N[e[:, 1]], axis=1) / (100 * np.linalg.norm(V[e[:, 0]] - V[e[:, 1]], axis=1) + 1e-7)
    return (np.bincount(e[:, 0], k, len(V)) + np.bincount(e[:, 1], k, len(V))) / np.maximum(np.bincount(e.ravel(), minlength=len(V)), 1)


def seen(V, F, N, buried=None):
    k = bend(V, F, N); w = (.06 + .94 * np.clip(N[:, 1] * 1.5 + .6, 0, 1)) * (.35 + .65 * np.clip(k / np.percentile(k, 97), 0, 1)); return w if buried is None else w * (1 - .97 * buried)


def even(V, F, N, tris, weight, flat=.002, thr=.45):
    import pymeshlab as ml
    m = ml.MeshSet(); m.add_mesh(ml.Mesh(V.astype(float), F, v_normals_matrix=N.astype(float), v_scalar_array=weight.astype(float)))
    m.meshing_decimation_quadric_edge_collapse(targetfacenum=tris, qualityweight=True, qualitythr=thr, preservenormal=True, optimalplacement=True, planarquadric=True, planarweight=flat); q = m.current_mesh(); return q.vertex_matrix(), q.face_matrix()


def carry(V, N, A, v, f, tree, most=48):
    """The fine skin's normals N and values A (n x k) brought onto the coarser points: each point takes the mean of the skin round it, as far as half way to its neighbours, from its own side of the sheet only. (The nearest three points,
    as before, picked a rib here and a groove there: ribs a finger apart under triangles of the same size came out as smears.) -> normals, values"""
    e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); l = np.linalg.norm(v[e[:, 0]] - v[e[:, 1]], axis=1); h = .36 * np.bincount(e[:, 0], l, len(v)) / np.maximum(np.bincount(e[:, 0], minlength=len(v)), 1) + 1e-4
    n = np.zeros_like(v); c = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); [np.add.at(n, f[:, j], c) for j in range(3)]; n /= np.linalg.norm(n, axis=1)[:, None] + 1e-12
    d, i = tree.query(v, k=most); w = np.exp(-(d / h[:, None]) ** 2) * (np.einsum("ijk,ik->ij", N[i], n) > .15) + 1e-9; w /= w.sum(1)[:, None]; m = np.einsum("ij,ijk->ik", w, N[i]); return m / (np.linalg.norm(m, axis=1)[:, None] + 1e-9), np.einsum("ij,ijk->ik", w, A[i])


class Ground:
    STEP, HALF = .02, 1.7

    def __init__(s, scene, file, n=0):
        import trimesh
        sys.path[:0] = [os.path.join(HERE, p) for p in ("../../blockout", "../../reef_rock", "..")]; import garden_step as g; from perch import points
        d = json.load(open(scene)); s.M = M = np.array([e for e in d["reef"] if file in e["file"]][0]["at"][n], float).reshape(3, 4); inv = np.linalg.inv(M[:, :3]); a = np.arange(-s.HALF, s.HALF + 1e-6, s.STEP); X, Z = np.meshgrid(a, a, indexing="ij"); G = np.full(X.shape, -9.0); s.stones = []
        for q in d["stones"]:
            p = os.path.join(g.PIECES, q["piece"] + ".glb")
            if not os.path.exists(p): continue
            m = np.array(q["at"]).reshape(3, 4); v, f = g.read_glb(p)[:2]; v = (v.astype(float) @ m[:, :3].T + m[:, 3] - M[:, 3]) @ inv.T; v = np.stack([v[:, 0], v[:, 2], -v[:, 1]], 1); f = np.array(f).reshape(-1, 3)
            if (np.abs(v).min(0) > 3).any() and ((v.min(0) > s.HALF).any() or (v.max(0) < -s.HALF).any()): continue
            t = trimesh.Trimesh(v, f, process=False); s.stones.append(t); o = np.c_[X.ravel(), np.full(X.size, .75), Z.ravel()]      # from just over the coral's foot: an overhang higher up is no ground
            hit, ray, _ = t.ray.intersects_location(o, np.tile([0, -1.0, 0], (len(o), 1)), multiple_hits=False); h = np.full(X.size, -9.0); h[ray] = hit[:, 1]; G = np.maximum(G, h.reshape(X.shape))
        me = [e for e in d["reef"] if file in e["file"]][0]; P = []      # its neighbours' own points: a leaf grows round them, not through them
        for e in d["reef"]:
            p = os.path.join(HERE, "../../..", e["file"].replace("res://", "")); far = p.replace(".glb", "_l1.glb"); at = [np.array(m, float).reshape(3, 4) for i, m in enumerate(e["at"]) if not (e is me and i == n)]; at = [m for m in at if np.linalg.norm(m[:, 3] - M[:, 3]) < 4]
            if not at or not os.path.exists(p): continue
            v = np.asarray(points(far if os.path.exists(far) else p), float)
            for m in at: q = (v @ m[:, :3].T + m[:, 3] - M[:, 3]) @ inv.T; q = np.stack([q[:, 0], q[:, 2], -q[:, 1]], 1); P.append(q[(np.abs(q[:, 0]) < s.HALF) & (np.abs(q[:, 2]) < s.HALF)])
        s.near = np.concatenate(P) if P else np.zeros((0, 3)); s.near = s.near[s.near[:, 1] > ndimage.map_coordinates(np.maximum(G, -2.0), [(s.near[:, 0] + s.HALF) / s.STEP, (s.near[:, 2] + s.HALF) / s.STEP], order=1, mode="nearest")]; s.near = s.near[np.unique((s.near / .03).round().astype(int), axis=0, return_index=True)[1]]
        s.G = np.maximum(G, -2.0); s.L = ndimage.minimum_filter(s.G, size=13)

    def _at(s, A, x, z): x, z = np.broadcast_arrays(np.asarray(x, float), z); return ndimage.map_coordinates(A, [(x.ravel() + s.HALF) / s.STEP, (z.ravel() + s.HALF) / s.STEP], order=1, mode="nearest").reshape(x.shape)
    def __call__(s, x, z): return s._at(s.G, x, z)
    def hits(s, c, r, u, rise, room=.05):      # how many of its neighbours' points a leaf (middle c, half width r, looking out along u) would run into
        q = s.near - c; k = np.hypot(q[:, 0], q[:, 2]) < r * 1.12; return int((k & (np.abs(q[:, 1] - rise * (q @ u) - .08 * r) < room + .10 * r)).sum())
    def low(s, x, z): return s._at(s.L, x, z)
