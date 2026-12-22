#!/usr/bin/env python3
"""Coral base 0.1.0 (lagoon floor thread, 22 Dec 2026): the hard ground under a colony that stands out on the sand.

Nine rounds laid limestone sheets there; every one read as a decal, a puddle or a pillow, because its outline was drawn at one height. A coral on a
real lagoon floor stands on what died before it: its own broken branches and plates, fused by crust and half drowned in sand. So the base is made of
that. Pieces of the same coral (Debris Maker's kit, as shed_rubble.py) are dropped over the colony's footprint, the gaps between them fill
(FUSE), and the heap is highest under the colony. There is no outline: the base ends where it passes under the sand.

bases(...) -> dict(V, F, C (layout metres, linear), top = its height on the floor grid, -9 elsewhere, list = one record per base).
Called by game_floor.py. Needs numpy, scipy, trimesh."""
import math, os, random, sys
import numpy as np
from scipy import ndimage
import shed_rubble as SH

VERSION = '0.1.0'
RES = 0.0125                 # m: the heap's own grid
RISE = (0.03, 0.05)         # m: matrix over the sand under a small / a wide (0.8 m) footprint
SKIRT = (0.05, 0.24)         # m: from the footprint to where the matrix goes under the sand, shortest and longest (uneven along the rim)
FUSE = 0.05                  # m: gaps between pieces narrower than this are filled
PIECE = (0.10, 0.24)         # m: longest side of the pieces in the heap
SUNK = 0.62                  # share of a piece's height grown into the heap
COVER = 1.3                  # piece plan area laid per heap area
KIN = 0.70                   # the heap is old stone: this share of the nearest rock's own paint
JOIN = 0.35                  # m: footprints nearer than this share one base
EMBED = 0.015                # m: the heap's lumps close round a colony stand at most this high
STEEP = 1.1                  # steepest rise of the heap
SHOW = 0.03                  # m: the mesh runs this far under the sand
TRIS_M2 = 9000               # triangles per square metre


TURF = np.array([0.24, 0.20, 0.11])   # linear: brown algal turf, on the rises (kf_paint PAL turf warmed as its colonised rubble)
GAP = 0.55                             # what lies between the pieces is this much darker
SAND = np.array([0.43, 0.41, 0.37])    # the film where the heap goes under: the pack's sand paint, wet (the game wets its sand, not the rock's paint)
WET = 0.65                             # and so the heap: old stone is darker than the sand it lies in


def sstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def noise(shape, sig, rng):
    n = ndimage.gaussian_filter(rng.standard_normal(shape), sig, mode='reflect'); return n / (n.std() + 1e-9)


def bases(G, LF, man, pieces_dir, kit_dir, sand, rock_top, rock_col, knoll, seed=47, log=print):
    sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'engine', 'godot', 'tools', 'lagoon_dress')); os.environ.setdefault('AO_STYLE', 'nemo')
    import trimesh, kf_paint
    kit = [q for q in SH._kit(kit_dir) if q['stage'] in ('colonised', 'encrusted', 'broken')]; cache = {}; feet = []
    for it in man['items']:
        if it.get('seat') != 'hard' or knoll in it.get('role', ''): continue
        x, y = it['at'][:2]
        if G.sample(rock_top, x, y)[0] > 0.05: continue
        V = LF.place(LF.load_glb(os.path.join(pieces_dir, it['p'] + '.glb'))[0], it); b = V[V[:, 2] < V[:, 2].min() + 0.12][:, :2]
        k = next((k for k in SH.SHED if k in it['p']), 'finger')
        feet.append(dict(item=it['p'], x=x, y=y, b=b, kind=k))
    group = list(range(len(feet)))                    # footprints that nearly touch stand on one base
    for i, f in enumerate(feet):
        for j in range(i):
            g = np.linalg.norm(f['b'][::7, None] - feet[j]['b'][None, ::7], axis=2).min()
            if g < JOIN: o, n = group[i], group[j]; group = [n if q == o else q for q in group]
    Vs, Fs, Cs, rec = [], [], [], []; o = 0; top = np.full(sand.shape, -9.0)
    for g in sorted(set(group)):
        fs = [f for f, q in zip(feet, group) if q == g]; P = np.vstack([f['b'] for f in fs]); pad = SKIRT[1] + 0.25
        rs = random.Random(f'{seed} {fs[0]["item"]} {fs[0]["x"]:.2f} {fs[0]["y"]:.2f}'); rn = np.random.default_rng(rs.randrange(2 ** 31))     # a base depends on its own colony only
        g1 = LF.Grid((P[:, 0].min() - pad, P[:, 1].min() - pad, P[:, 0].max() + pad, P[:, 1].max() + pad), RES); S = G.sample(sand, g1.X.ravel(), g1.Y.ravel()).reshape(g1.X.shape)
        i, j = (np.rint(v).astype(int) for v in g1.ij(P[:, 0], P[:, 1])); m = np.zeros(S.shape, bool); m[i, j] = True
        m = ndimage.binary_fill_holes(ndimage.binary_closing(m, iterations=int(0.12 / RES))); d = ndimage.distance_transform_edt(~m) * RES
        r = math.sqrt(m.sum() / math.pi) * RES; rise = RISE[0] + (RISE[1] - RISE[0]) * min(1.0, r / 0.4)
        w = SKIRT[0] + (SKIRT[1] - SKIRT[0]) * min(1.0, 0.35 + r / 0.6) * np.clip(0.5 + 0.35 * noise(S.shape, 0.16 / RES, rn), 0, 1)
        H = S + rise * (1 - (d / w) ** 1.5).clip(-1.5, 1) + 0.010 * noise(S.shape, 0.05 / RES, rn)
        area = (H > S).sum() * RES ** 2; laid = 0.0; K = np.zeros(S.shape + (3,)); K[:] = np.nan; heap = H.copy(); q_ = np.argwhere(H > S - 0.02); own = {k for f in fs for k in SH.SHED[f['kind']]}; n = 0
        while laid < COVER * area and n < 400:
            n += 1; L = PIECE[0] * (PIECE[1] / PIECE[0]) ** rs.random(); c = sorted((q for q in kit if q['kind'] in own), key=lambda q: abs(math.log(L / max(q['size_m'][:2]))))[:8]; q = rs.choice(c)
            V, F, Ck = SH._lod(cache, q, 1500); V = V * min(1.8, L / float(np.ptp(V[:, :2], axis=0).max())); a = rs.uniform(0, 2 * math.pi); ca, sa = math.cos(a), math.sin(a)
            V = V @ np.array([[ca, -sa, 0], [sa, ca, 0], [0, 0, 1]]).T; ii, jj = q_[rs.randrange(len(q_))]; x, y = g1.X[ii, jj], g1.Y[ii, jj]; h = float(np.ptp(V[:, 2]))
            W = V + np.array([x, y, 0.0]); W[:, 2] += float(np.median(g1.sample(H, W[:, 0], W[:, 1]))) - SUNK * h; t, _ = LF.raster_rock(g1, [(W, F)]); up = t > heap
            C = np.clip(kf_paint.rubble('encrusted' if rs.random() < 0.6 else q['stage'], W, vc=Ck, z_sand=float(S[ii, jj]) - 0.08, N=SH._normals(W, F))[:, :3], 0, 1)
            from scipy.spatial import cKDTree
            C = (1 - KIN) * C + KIN * rock_col(x, y)
            if up.any(): K[up] = C[cKDTree(W[:, :2]).query(np.c_[g1.X[up], g1.Y[up]])[1]]
            heap = np.maximum(heap, t); laid += float(np.ptp(W[:, 0]) * np.ptp(W[:, 1])) * 0.5
        e = int(FUSE / RES) | 1; yy, xx = np.mgrid[-(e // 2):e // 2 + 1, -(e // 2):e // 2 + 1]; disc = xx ** 2 + yy ** 2 <= (e / 2) ** 2
        T = ndimage.gaussian_filter(0.5 * ndimage.grey_closing(heap, footprint=disc) + 0.5 * heap, 0.008 / RES)
        for _ in range(24):            # a grown crust has no cliffs of a piece's thickness: no steeper than STEEP
            q = np.pad(T, 1, mode='edge'); n_ = np.minimum.reduce([q[1:-1, :-2], q[1:-1, 2:], q[:-2, 1:-1], q[2:, 1:-1]]) + STEEP * RES
            if (T <= n_ + 1e-5).all(): break
            T = np.minimum(T, n_)
        T = ndimage.gaussian_filter(T, 0.006 / RES)
        for f in fs:          # under a colony the heap is nearly level: it stands on it, not in it
            rr = np.hypot(g1.X - f['x'], g1.Y - f['y']); z0 = float(g1.sample(S, f['x'], f['y'])[0]) + rise; near = m & (rr < np.linalg.norm(f['b'] - (f['x'], f['y']), axis=1).max())
            T = np.where(near, np.clip(T, z0, z0 + EMBED), T)
        bare = np.isnan(K[..., 0]); fill = rock_col(fs[0]['x'], fs[0]['y']); nn = ndimage.distance_transform_edt(bare, return_indices=True)[1] if not bare.all() else None
        K = np.where(bare[..., None], 0.8 * fill + 0.2 * (K[nn[0], nn[1]] if nn is not None else fill), K); K = np.stack([ndimage.gaussian_filter(K[..., k], 0.006 / RES) for k in range(3)], -1)
        rise_ = sstep(-0.004, 0.010, T - ndimage.gaussian_filter(T, 0.05 / RES)); K = K * (GAP + (1 - GAP) * rise_)[..., None]
        turf = (rise_ * sstep(-0.3, 0.6, noise(S.shape, 0.09 / RES, rn)))[..., None] * 0.35; K = K * (1 - turf) + TURF * turf
        K = K * WET; film = sstep(0.015, 0.0, T - S)[..., None] * 0.7; K = K * (1 - film) + SAND * film
        lb, _ = ndimage.label(T > S - SHOW); keep = np.isin(lb, np.unique(lb[m & (lb > 0)])); quad = keep[:-1, :-1] & keep[1:, :-1] & keep[:-1, 1:] & keep[1:, 1:]
        use = np.zeros(T.shape, bool)
        for i_, j_ in ((0, 0), (1, 0), (0, 1), (1, 1)): use[i_:T.shape[0] - 1 + i_, j_:T.shape[1] - 1 + j_] |= quad
        T = np.where(use & ~ndimage.binary_erosion(use), np.minimum(T, S - SHOW), T)      # its rim lies under the sand
        id_ = np.arange(T.size).reshape(T.shape); a, b, c, e_ = id_[:-1, :-1][quad], id_[:-1, 1:][quad], id_[1:, 1:][quad], id_[1:, :-1][quad]
        F = np.vstack([np.c_[a, b, c], np.c_[a, c, e_]]); u, inv = np.unique(F, return_inverse=True); V = np.c_[g1.X.ravel(), g1.Y.ravel(), T.ravel()][u]; mesh = trimesh.Trimesh(V, inv.reshape(-1, 3), process=False)
        q = mesh.simplify_quadric_decimation(face_count=int(TRIS_M2 * mesh.area)) if len(mesh.faces) > TRIS_M2 * mesh.area else mesh; V = np.asarray(q.vertices); C = np.stack([g1.sample(K[..., k], V[:, 0], V[:, 1]) for k in range(3)], 1)
        Vs.append(V); Fs.append(np.asarray(q.faces) + o); Cs.append(np.c_[np.clip(C, 0, 1), np.ones(len(C))]); o += len(V)
        vis = keep & (T > S); i0 = g1.ij(G.X.ravel(), G.Y.ravel()); at = ndimage.map_coordinates(np.where(keep, T, -9.0), i0, order=0, cval=-9.0).reshape(G.X.shape); top = np.maximum(top, at)
        rec.append(dict(items=[f['item'] for f in fs], x=fs[0]['x'], y=fs[0]['y'], foot_r=round(r, 2), area_m2=round(float(vis.sum()) * RES ** 2, 2), pieces=n, top_m=round(float((T - S)[m].mean()), 3),
                        footprint_bare=round(float((T > S)[m].mean()), 3), tris=len(q.faces)))
    log(f'coral bases: {len(rec)} under {len(feet)} colonies on open sand')
    on = np.zeros(sand.shape, bool)                   # where the colonies themselves stand
    for f in feet: i, j = (np.rint(v).astype(int) for v in G.ij(f['b'][:, 0], f['b'][:, 1])); on[i, j] = True
    return dict(feet=ndimage.binary_fill_holes(ndimage.binary_closing(on, iterations=2)), V=np.vstack(Vs), F=np.vstack(Fs), C=np.vstack(Cs), top=top, list=rec)
