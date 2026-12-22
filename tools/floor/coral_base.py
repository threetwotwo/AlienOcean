#!/usr/bin/env python3
"""Coral base 0.2.0 (lagoon floor thread, 22 Dec 2026): the hard ground under a colony that stands out on the sand.

Nine rounds laid limestone sheets there; every one read as a decal, a puddle or a pillow, because its outline was drawn at one height. What stands
there on a real lagoon floor is a low knob of old reef: broad and rounded, worn into a few soft lumps, its flanks going under the sand, sand banked on
them most in the lee. No outline is drawn: the stone ends where it passes under the sand. (0.1.0 heaped the colony's broken pieces there: a clutter.)
A stand-in until the rock kit grows these knobs (project files plans/rock/small_heads.json).

bases(...) -> dict(V, F, C (layout metres, linear), top = its height on the floor grid, -9 elsewhere, drift = sand it gains, feet, list = a record each).
Called by game_floor.py. Needs numpy, scipy, trimesh."""
import math, os, random
import numpy as np
from scipy import ndimage
import shed_rubble as SH

VERSION = '0.2.0'
RES = 0.0125                 # m: the knob's own grid
RISE = (0.10, 0.16)          # m: over the sand under a small / a wide (0.5 m) footprint
SKIRT = (0.09, 0.17)         # m: from the footprint to where the stone goes under the sand, shortest and longest (uneven along the rim)
LUMP, LUMP_M = 0.018, 0.13   # m: the worn lumps, how high and how wide
PIT, PIT_M = 0.022, 0.028      # m: hollows left by borers and dissolved coral heads, how deep and how wide; none right under a coral
BANK, BANK_L = 0.07, 0.14    # m: sand banked on the flanks in the lee (a third of it up-current), and how far it reaches
JOIN = 0.35                  # m: footprints nearer than this are built together: their knobs melt where they touch
SHOULDER = 3.0               # how round the shoulder is: 2 = a shallow dish, 3 = a stub that is flat on top and drops at its rim
RAG, RAG_M = 0.03, 0.12       # m: how far the rim wanders in and out, and over what length
ROUND = 0.25                 # m: hollows of the outline narrower than twice this are filled: a knob is a rounded lump, not the coral's own star
LEVEL_M = 0.07               # m: the levelled seat eases into the knob over this
EMBED = 0.015                # m: the heap's lumps close round a colony stand at most this high
SHOW = 0.05                  # m: the mesh runs this far under the sand
TRIS_M2 = 7000               # triangles per square metre


TURF = np.array([0.24, 0.20, 0.11])   # linear: brown algal turf, on the rises (kf_paint PAL turf warmed as its colonised rubble)
CRUST = np.array([0.50, 0.36, 0.38])   # linear: coralline crust, pale rose
SAND = np.array([0.43, 0.41, 0.37])    # the film where the heap goes under: the pack's sand paint, wet (the game wets its sand, not the rock's paint)


def sstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def noise(shape, sig, rng):
    n = ndimage.gaussian_filter(rng.standard_normal(shape), sig, mode='reflect'); return n / (n.std() + 1e-9)


def bases(G, LF, man, pieces_dir, sand, rock_top, rock_col, knoll, seed=47, log=print):
    import trimesh
    feet = []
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
    stone = np.mean([rock_col(f['x'], f['y']) for f in feet], 0)      # one reef, one stone
    Vs, Fs, Cs, rec = [], [], [], []; o = 0; top = np.full(sand.shape, -9.0)
    for g in sorted(set(group)):
        fs = [f for f, q in zip(feet, group) if q == g]; P = np.vstack([f['b'] for f in fs]); pad = SKIRT[1] + ROUND + 0.15
        rs = random.Random(f'{seed} {fs[0]["item"]} {fs[0]["x"]:.2f} {fs[0]["y"]:.2f}'); rn = np.random.default_rng(rs.randrange(2 ** 31))     # a base depends on its own colony only
        g1 = LF.Grid((P[:, 0].min() - pad, P[:, 1].min() - pad, P[:, 0].max() + pad, P[:, 1].max() + pad), RES); S = G.sample(sand, g1.X.ravel(), g1.Y.ravel()).reshape(g1.X.shape)
        i, j = (np.rint(v).astype(int) for v in g1.ij(P[:, 0], P[:, 1])); m = np.zeros(S.shape, bool); m[i, j] = True
        m = ndimage.binary_fill_holes(ndimage.distance_transform_edt(ndimage.distance_transform_edt(~m) * RES < ROUND) * RES > ROUND); d = ndimage.distance_transform_edt(~m) * RES
        d = (ndimage.gaussian_filter(d, 0.05 / RES) + RAG * noise(S.shape, RAG_M / RES, rn).clip(-1.5, 1.5)).clip(0)
        r = math.sqrt(m.sum() / math.pi) * RES; q = min(1.0, r / 0.5); rise = RISE[0] + (RISE[1] - RISE[0]) * q
        w = (SKIRT[0] + (SKIRT[1] - SKIRT[0]) * q); lump = noise(S.shape, LUMP_M / 2 / RES, rn)
        T = S + rise * (1 - (d / w) ** SHOULDER).clip(-2, 1) + LUMP * lump; T = ndimage.gaussian_filter(T, 0.02 / RES)
        pit = sstep(0.7, 1.7, noise(S.shape, PIT_M / RES, rn)) * sstep(-0.6, 0.6, noise(S.shape, 0.15 / RES, rn)); T = T - PIT * pit      # in patches, not all over
        for f in fs:          # under a colony the heap is nearly level: it stands on it, not in it
            i, j = (np.rint(v).astype(int) for v in g1.ij(f['b'][:, 0], f['b'][:, 1])); on = np.zeros(S.shape, bool); on[i, j] = True; on = ndimage.binary_fill_holes(ndimage.binary_closing(on, iterations=6))
            z0 = float(g1.sample(T, f['x'], f['y'])[0]); k = sstep(LEVEL_M, 0.0, ndimage.distance_transform_edt(~on) * RES); T = T * (1 - k) + np.clip(T, z0, z0 + EMBED) * k
        K = np.tile(stone, S.shape + (1,)) * ((0.92 + 0.08 * lump.clip(-1.5, 1.5)) * (1 - 0.35 * pit))[..., None]
        turf = (sstep(-0.2, 0.9, lump) * sstep(0.1, 0.9, noise(S.shape, 0.12 / RES, rn)))[..., None] * 0.45; K = K * (1 - turf) + TURF * turf      # turf on the lumps, in patches
        crust = sstep(0.9, 1.5, noise(S.shape, 0.05 / RES, rn))[..., None] * 0.4; K = K * (1 - crust) + CRUST * crust
        film = sstep(0.05, 0.0, T - S)[..., None] * 0.75; K = K * (1 - film) + SAND * film
        lb, _ = ndimage.label(T > S - SHOW); keep = np.isin(lb, np.unique(lb[m & (lb > 0)])); quad = keep[:-1, :-1] & keep[1:, :-1] & keep[:-1, 1:] & keep[1:, 1:]
        use = np.zeros(T.shape, bool)
        for i_, j_ in ((0, 0), (1, 0), (0, 1), (1, 1)): use[i_:T.shape[0] - 1 + i_, j_:T.shape[1] - 1 + j_] |= quad
        T = np.where(use & ~ndimage.binary_erosion(use), np.minimum(T, S - SHOW), T)      # its rim lies under the sand
        id_ = np.arange(T.size).reshape(T.shape); a, b, c, e_ = id_[:-1, :-1][quad], id_[:-1, 1:][quad], id_[1:, 1:][quad], id_[1:, :-1][quad]
        F = np.vstack([np.c_[a, b, c], np.c_[a, c, e_]]); u, inv = np.unique(F, return_inverse=True); V = np.c_[g1.X.ravel(), g1.Y.ravel(), T.ravel()][u]; mesh = trimesh.Trimesh(V, inv.reshape(-1, 3), process=False)
        q = mesh.simplify_quadric_decimation(face_count=int(TRIS_M2 * mesh.area)) if len(mesh.faces) > TRIS_M2 * mesh.area else mesh; V = np.asarray(q.vertices); C = np.stack([g1.sample(K[..., k], V[:, 0], V[:, 1]) for k in range(3)], 1)
        Vs.append(V); Fs.append(np.asarray(q.faces) + o); Cs.append(np.c_[np.clip(C, 0, 1), np.ones(len(C))]); o += len(V)
        vis = keep & (T > S); i0 = g1.ij(G.X.ravel(), G.Y.ravel()); at = ndimage.map_coordinates(np.where(keep, T, -9.0), i0, order=0, cval=-9.0).reshape(G.X.shape); top = np.maximum(top, at)
        rec.append(dict(items=[f['item'] for f in fs], x=fs[0]['x'], y=fs[0]['y'], foot_r=round(r, 2), area_m2=round(float(vis.sum()) * RES ** 2, 2), top_m=round(float((T - S)[m].mean()), 3),
                        footprint_bare=round(float((T > S)[m].mean()), 3), tris=len(q.faces)))
    log(f'coral bases: {len(rec)} under {len(feet)} colonies on open sand')
    rim = top > sand; dist = np.where(rim, -ndimage.distance_transform_edt(rim), ndimage.distance_transform_edt(~rim)) * G.r; b = ndimage.gaussian_filter(rim.astype(float), 0.12 / G.r)
    gy, gx = np.gradient(b); u = np.array(SH.CUR) / math.hypot(*SH.CUR); lee = -(gx * u[0] + gy * u[1]) / (np.hypot(gx, gy) + 1e-9)
    drift = ndimage.gaussian_filter(BANK * (0.65 + 0.35 * lee) * np.exp(-(dist / BANK_L) ** 2), 0.06 / G.r)
    on = np.zeros(sand.shape, bool)                   # where the colonies themselves stand
    for f in feet: i, j = (np.rint(v).astype(int) for v in G.ij(f['b'][:, 0], f['b'][:, 1])); on[i, j] = True
    return dict(drift=drift, feet=ndimage.binary_fill_holes(ndimage.binary_closing(on, iterations=2)), V=np.vstack(Vs), F=np.vstack(Fs), C=np.vstack(Cs), top=top, list=rec)
