#!/usr/bin/env python3
"""stone_skin.py 0.1.0 (rock cast, 28 Dec 2026): bare layered stone for what event_grow.py made: a field -> the game's piece (mesh, collision, maps RC5, N5, ORM5), in the format of reef_rock/finish_head.py.

Why not finish_head's own skin: it lays the garden's old corals over every stone (cushions of 20 cm, pits and crusts everywhere, the same on every face). Good for a reef head; on a bare rock it is what every judge called melted, lumpy, clay (catalogue, 28 Dec 2026).
Here everything follows the beds: each has its own tone and its own kind of colour, the same in every piece of the form; fine lines run along it, joints cross it and stop at the next one; soft beds are dark and set back; a break is paler and rougher; between them calm stone.
A field with "foot" (m, the sand's height there) also gets low growth on its lowest metre and in its grooves; without it the stone is bare. "up" = the sea's up in the piece's own frame (bed_cut.py writes it), "foot" is measured along it.
usage: stone_skin.py <event.npz> <name> <out dir> [--tris 200000] [--res 4096] [--seed 1] [--solid 12000]
"""
import argparse, json, math, os, sys, time
import numpy as np
from numba import njit, prange
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [os.path.join(HERE, '..', 'reef_rock')]
import finish_head as FH, grid as G
from grid import vnoise
from grow_head import surface


def bodies(d, lo, h, tris, least=1500):      # every piece that fell is its own closed body
    import trimesh, fast_simplification
    from skimage import measure
    f = np.pad(d, 1, constant_values=-h); v, t = measure.marching_cubes(f, 0.0, spacing=(h, h, h), gradient_direction='ascent')[:2]; m = trimesh.Trimesh(v + lo - h, t, process=True); parts = [p for p in m.split(only_watertight=False) if len(p.faces) > least]; n = sum(len(p.faces) for p in parts)
    def thin(p, share, agg=5): v, t = fast_simplification.simplify(p.vertices.astype(np.float32), p.faces.astype(np.int32), max(0.0, 1 - share), agg=agg); q = trimesh.Trimesh(v, t, process=True); F = q.faces; q.update_faces((F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 2] != F[:, 0])); trimesh.repair.fix_normals(q); return q
    return [thin(p, tris / n) for p in parts], parts, n


@njit(cache=True, fastmath=True)
def ss(x, a, b): t = min(max((x - a) / (b - a), 0.0), 1.0); return t * t * (3 - 2 * t)


@njit(cache=True, fastmath=True)
def dome(x, y, z, seed):
    """closely packed domes about 1 wide, every one its own size: 0 in the clefts between, up to 1 on top. Not the zero line of a noise: that draws curls and squares"""
    a, b, c = math.floor(x), math.floor(y), math.floor(z); m = 0.0
    for u in range(-1, 2):
        for v in range(-1, 2):
            for w in range(-1, 2):
                h = (int(a + u) * 73856093) ^ (int(b + v) * 19349663) ^ (int(c + w) * 83492791) ^ (seed * 2654435761); h = (h ^ (h >> 13)) * 1274126177 & 0x7fffffff; r = 0.62 + 0.42 * ((h >> 5 & 255) / 255.0)
                e = ((x - a - u - (h & 1023) / 1023.0) ** 2 + (y - b - v - (h >> 10 & 1023) / 1023.0) ** 2 + (z - c - w - (h >> 20 & 1023) / 1023.0) ** 2) / (r * r); m = max(m, (1 - e) * r)
    return math.sqrt(m)


@njit(parallel=True, cache=True)
def domes(P, s, seed):      # the same for many points, s metres wide
    o = np.empty(len(P), np.float32)
    for i in prange(len(P)): o[i] = dome(P[i, 0] / s, P[i, 1] / s, P[i, 2] / s, seed)
    return o


@njit(parallel=True, cache=True, fastmath=True)
def stone(P, run, fresh, up, seed, soft, only_h, crust, joints=1.0, grit=0.0):
    """relief (m), how dark a line is here (0..1), mottling (-1..1); crust: 0..1, how much low growth sits here (a finer, knobbly relief); joints: 0 where the piece brings its own"""
    O = np.zeros((len(P), 1 if only_h else 4), np.float32)
    for i in prange(len(P)):
        x, y, z = P[i]; r = run[i]; b = int(math.floor(r)); f = r - b; b = min(max(b, 0), len(soft) - 1); fr = fresh[i]; wall = up[i]
        big = vnoise(x * 0.55, y * 0.55, z * 0.7, seed + 1); mid = vnoise(x * 2.1, y * 2.1, z * 2.6, seed + 2); busy = ss(big + 0.35 * mid, -0.05, 0.55)      # where the stone is lively and where it is calm: half and half, in fields of metres
        # lines along the bed: many thin leaves in some beds, none in others
        many = 0.72 + 0.45 * vnoise(b * 3.7 + 0.5, 0.5, 0.5, seed + 3); u = r + 0.05 * vnoise(x * 0.8, y * 0.8, z * 0.4, seed + 4) + 0.02 * vnoise(x * 0.31, y * 0.31, z * 0.2, seed + 20); calm = 0.35 if soft[b] else 1.0; leaf = vnoise(u * 5.5, x * 0.22, y * 0.22, seed + 5) + 0.5 * vnoise(u * 13.0, x * 0.5, y * 0.5, seed + 6)
        h = 0.034 * calm * leaf * wall * (0.35 + 0.65 * many) * (0.4 + 0.6 * busy) * (1 - 0.6 * fr); line = ss(-leaf, 0.45, 0.95) * wall * (0.25 + 0.75 * many) * (0.4 + 0.6 * busy) * 0.7
        # grain: a worn surface has little, a break more
        h += (0.0045 + 0.007 * fr + 0.003 * busy) * vnoise(x * 9, y * 9, z * 9, seed + 7) + (0.0016 + 0.0022 * fr) * vnoise(x * 27, y * 27, z * 27, seed + 8) + 0.012 * fr * vnoise(x * 3.4, y * 3.4, z * 4.4, seed + 9)
        # joints: thin, nearly upright, another set in every bed, so they stop where it ends; only where the stone is lively
        az = (0.35 if b % 2 else 1.75) + 0.25 * vnoise(b * 2.3, 0.5, 0.5, seed + 10); wd = 1.3 + 0.7 * vnoise(b * 4.1, 0.5, 0.5, seed + 11); q = (x * math.cos(az) + y * math.sin(az) + 0.16 * vnoise(x * 0.9, y * 0.9, z * 1.4, seed + 12) + 0.02 * vnoise(x * 5, y * 5, z * 5, seed + 13)) / wd; k = math.floor(q + 0.5); here = vnoise(k * 5.1 + 0.5, b * 3.3 + 0.5, 0.5, seed + 14)      # planes, as rock splits; the zero line of a noise gave curls and rings that looked drawn on (two judges, 28 Dec)
        wide = 0.5 + 1.6 * max(vnoise(k * 2.7 + 0.5, b * 6.1 + 0.5, 0.5, seed + 15), 0.0) + 0.8 * max(vnoise(x * 4.5, y * 4.5, z * 4.5, seed + 16), 0.0)      # from a hair to three fingers, its edges chipped
        w = (1 - ss(abs(q - k) * wd, 0.007 * wide, 0.036 * wide)) * ss(here, 0.0, 0.25) * ss(busy, 0.05, 0.4) * wall * (1 - ss(abs(2 * f - 1), 0.88, 1.0)) * joints; h -= 0.055 * w; line = max(line, 0.9 * w)
        if crust[i] > 0.0: h += crust[i] * (0.012 * vnoise(x * 3.1, y * 3.1, z * 3.8, seed + 17) + 0.005 * vnoise(x * 11, y * 11, z * 11, seed + 18) + 0.002 * vnoise(x * 37, y * 37, z * 37, seed + 19)); line *= 1 - 0.6 * crust[i]
        if grit > 0.0 and crust[i] > 0.0: wx = x + 0.02 * vnoise(x * 6, y * 6, z * 6, seed + 24); wy = y + 0.02 * vnoise(x * 6 + 9, y * 6, z * 6, seed + 24); n1 = dome(wx * 9.5, wy * 9.5, z * 9.5, seed + 21); n2 = dome(wx * 22, wy * 22, z * 22, seed + 22); h += grit * crust[i] * (0.020 * n1 + 0.009 * n2 + 0.003 * vnoise(x * 66, y * 66, z * 66, seed + 23)); line = max(line * (1 - 0.5 * crust[i]), min(0.75, 0.55 * grit) * crust[i] * (0.7 * (1 - ss(n1, 0.12, 0.62)) + 0.4 * (1 - ss(n2, 0.1, 0.6))))      # old reef crust: a skin of small lumps, bright on top, dark in the hollows between (Gary's dive picture, 29 Dec)
        O[i, 0] = h
        if not only_h: O[i, 1] = max(line, 0.85 * (0.15 + 0.85 * wall) * ss(0.5 - abs(f - 0.5), 0.10, 0.45) if soft[b] else 0.35 * ss(abs(2 * f - 1), 0.86, 1.0)); O[i, 2] = 0.6 * big + 0.4 * mid; O[i, 3] = leaf * wall * (0.3 + 0.7 * many)
    return O


@njit(parallel=True, cache=True)
def patches(P, s):
    o = np.empty(len(P), np.float32)
    for i in prange(len(P)): x, y, z = P[i]; o[i] = vnoise(x * 0.9, y * 0.9, z * 0.9, s) + 0.6 * vnoise(x * 2.6, y * 2.6, z * 2.6, s + 1) + 0.35 * vnoise(x * 8, y * 8, z * 8, s + 2)
    return o


@njit(parallel=True, cache=True)
def sight(C, N, d, lo, h, eyes, far):
    o = np.zeros(len(C), np.bool_); sh = d.shape
    for i in prange(len(C)):
        for k in range(len(eyes)):
            x, y, z = eyes[k] - C[i]; l = math.sqrt(x * x + y * y + z * z)
            if l > far or (x * N[i, 0] + y * N[i, 1] + z * N[i, 2]) < 0.03 * l: continue
            free = True; s = 0.3
            while s < l:
                a, b, c = int((C[i, 0] + x / l * s - lo[0]) / h), int((C[i, 1] + y / l * s - lo[1]) / h), int((C[i, 2] + z / l * s - lo[2]) / h); s += 0.2
                if a < 0 or b < 0 or c < 0 or a >= sh[0] or b >= sh[1] or c >= sh[2]: break
                if d[a, b, c] > 0.06: free = False; break
            if free: o[i] = True; break
    return o


def seen(V, F, d, lo, h, eyes, far):      # the faces she can see from her way ("eyes", in the piece's own metres): they get the map, the back of the rock a fifth of its share
    T = V[F].astype(np.float64); N = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-12; s = sight(T.mean(1), N, d, np.asarray(lo, float), h, eyes, float(far))
    for _ in range(4): v = np.zeros(len(V), bool); v[F[s].ravel()] = True; s = v[F].any(1)
    return s


def finish(z, name, out, tris, res, seed, solid, log=print):
    import xatlas
    t0 = time.time(); rough, cleft = [z[k].astype(np.float32) if k in z else None for k in ('rough', 'cleft')]; grit = float(z.get('grit', 0.0)); calm = z['calm'].astype(np.float32) if 'calm' in z else None; calm_run = float(z.get('calm_run', 0.5)); d, lo, h = z['d'].astype(np.float32), np.asarray(z['lo'], float), float(z['h']); run, fresh, soft = z['run'].astype(np.float32), z['fresh'].astype(np.float32), z['soft'].astype(np.uint8); thick = np.clip(z['thick'], 0.1, 2.0); M, full, n = bodies(d, lo, h, tris); log('%.0f s: %d bodies, %s triangles of %d' % (time.time() - t0, len(M), [len(m.faces) for m in M], n))
    V0 = np.concatenate([m.vertices for m in M]).astype(np.float32); F = np.concatenate([m.faces + k for m, k in zip(M, np.cumsum([0] + [len(m.vertices) for m in M]))]).astype(np.uint32)
    at = xatlas.Atlas(); vis = seen(V0, F, d, lo, h, np.asarray(z['eyes'], np.float64), z.get('sight', 14.0)) if 'eyes' in z else np.ones(len(F), bool); part = [(V0, F[vis])] + ([] if vis.all() else [(V0 * 0.2, F[~vis])]); [at.add_mesh(v, np.ascontiguousarray(f)) for v, f in part]; co = xatlas.ChartOptions(); co.max_cost = 4.0; co.normal_deviation_weight = 2.0; po = xatlas.PackOptions(); po.resolution = res; po.padding = 6; po.bilinear = True; at.generate(co, po); got = [at[k] for k in range(len(part))]; vm = np.concatenate([g[0] for g in got]); T = np.concatenate([g[1].astype(np.int64) + k for g, k in zip(got, np.cumsum([0] + [len(g[0]) for g in got]))]); uv = np.concatenate([g[2] for g in got]); V = V0[vm].astype(np.float64); uv = uv.astype(np.float64) * np.array([at.width, at.height]) / max(at.width, at.height); assert at.atlas_count == 1; log('%.0f s: %d charts, %.0f %% used' % (time.time() - t0, at.chart_count, 100 * at.utilization))
    bs = G.blur(d, 1); q = lambda P: ((P - lo) / h).astype(np.float32); N = np.stack(FH._grad(bs, q(V)), 1).astype(np.float64); l = np.linalg.norm(N, axis=1, keepdims=True); N = np.where((l > 1e-6) & np.isfinite(l), N / np.maximum(l, 1e-9), [[0, 0, -1.0]]); tan = FH.tangents(V, N, uv, T); tri, bc = FH.raster(uv, T, res); cov = tri >= 0; area = np.linalg.norm(np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]), axis=1).sum() / 2; px = math.sqrt(area / cov.sum()); log('%.0f s: %.0f m2, %.1f mm a texel' % (time.time() - t0, area, 1000 * px))
    Ps, Ns, cv, _ = surface(d, lo, h); I = np.clip(np.round((Ps - lo) / h).astype(int), 0, np.array(d.shape) - 1); D = G.dirs(96); L1 = G.light(d, h, q(Ps), Ns.astype(np.float32), D, 0.55, -1e9); L2 = G.light(d, h, q(Ps), Ns.astype(np.float32), D, 2.4, -1e9); ao, wide = FH.spread(d.shape, I, L1[:, 0]), FH.spread(d.shape, I, L2[:, 0]); cvf = FH.spread(d.shape, I, np.clip(cv, -8, 8).astype(np.float32)); log('%.0f s: light' % (time.time() - t0))
    rng = np.random.default_rng(seed + 40); nb = len(soft); tone = np.clip(0.5 + 0.34 * rng.normal(size=nb), 0.05, 0.98); kind = np.clip(np.convolve(rng.normal(size=nb + 2), [0.5, 1, 0.5], 'valid') * 0.7 + 0.45, 0, 1); kind = np.where(kind > 0.5, 0.62, 0.05); tone[soft > 0] = 0.25; kind[soft > 0] = 0.9
    if 'tone' in z: tone, kind = np.asarray(z['tone']), np.asarray(z['kind'])      # a piece that wears a whole place's beds (world_bands.py)
    fo, s0 = float(z.get('form', 0.0)), float(z.get('scale', 1.0)); from scipy.ndimage import gaussian_filter as blur_; big = blur_(np.clip(d, -0.4 / s0, 0.4 / s0), 0.40 / s0 / h, truncate=2.5) if fo > 0 else None      # form: how far a point stands out of the rock around it, over half a metre: a worn top or a hollow
    maps = {k: np.zeros((cov.sum(), 3), np.float32) for k in ('N', 'ORM', 'RC')}; t_, b_ = tri[cov], bc[cov]; e = max(0.004, 0.6 * px)
    for c0 in range(0, len(t_), 1500000):
        c = slice(c0, c0 + 1500000); t, b = t_[c], b_[c]; w3 = np.c_[b, 1 - b.sum(1)][:, :, None]; lerp = lambda A: (A[T[t]] * w3).sum(1); P = lerp(V); Nm = lerp(N); Nm /= np.maximum(np.linalg.norm(Nm, axis=1, keepdims=True), 1e-6); Tm = lerp(tan[:, :3]); Tm /= np.maximum(np.linalg.norm(Tm, axis=1, keepdims=True), 1e-6); Bm = np.cross(Nm, Tm) * tan[T[t, 0], 3][:, None]
        Q, Nh = FH.project(bs, h, q(P), Nm.astype(np.float32), 0.08); bad = ~(np.linalg.norm(Nh, axis=1) > 0.5) | ~np.isfinite(Q).all(1); Nh[bad] = Nm[bad]; Q[bad] = q(P)[bad]; Nh = Nh.astype(np.float64); Nh /= np.maximum(np.linalg.norm(Nh, axis=1, keepdims=True), 1e-9); Pw = Q * h + lo; r = G.sample(run, Q); fr = np.clip(G.sample(fresh, Q), 0, 1); u_ = np.asarray(z['up'], float) if 'up' in z else np.array([0, 0, 1.0]); up = (Nh @ u_).astype(np.float32); hz = Pw @ u_      # a rock laid on its side in the game: light tops, silt and growth follow the sea's up, not the piece's own (2 Jan 2027)
        across = lambda a: np.abs(G.sample(run, Q + (a * 0.06 / h).astype(np.float32)) - r); 
        U = np.cross(Nh, np.where(np.abs(Nh[:, 2:3]) < 0.9, [[0, 0, 1.0]], [[1.0, 0, 0]])); U /= np.linalg.norm(U, axis=1, keepdims=True); W = np.cross(Nh, U); H = []; g = np.hypot(across(U), across(W)) / 0.06 * np.asarray(thick)[np.clip(r.astype(int), 0, len(soft) - 1)]; g = np.clip((g - 0.25) / 0.4, 0, 1); wall = (g * g * (3 - 2 * g)).astype(np.float32); a1, a2, cu = G.sample(ao, Q), G.sample(wide, Q), G.sample(cvf, Q); cr = np.zeros(len(P), np.float32) if 'rough' not in z else np.clip(G.sample(rough, Q), 0, 1).astype(np.float32)
        if 'foot' in z: n1 = patches(Pw.astype(np.float32), seed + 21); low = np.clip((float(z['foot']) + 1.7 - hz) / 1.4, 0, 1); crl = np.clip((0.95 * low + 0.75 * np.clip((0.62 - a1) / 0.3, 0, 1) * (0.35 + 0.65 * np.clip((float(z['foot']) + 6 - hz) / 5, 0, 1)) + 0.55 * n1 - 0.45) / 0.22, 0, 1).astype(np.float32); cr = np.maximum(cr, crl)      # growth sits on the lowest metre and in the grooves, thinner the higher; most of the rock stays bare
        jo = float(z.get('joints', 1.0)); qm = np.clip(G.sample(calm, Q), 0, 1).astype(np.float32) if calm is not None else None      # calm: 0..1, where a face lies along its beds and the bed lines would draw rings (eyes): plain stone of one hard bed there
        def lay(P_, r_, only):
            a_ = stone(P_, r_, fr, wall, seed, soft, only, cr, jo, grit)
            if qm is None or not (qm > 0).any(): return a_
            k_ = qm > 0; b_ = stone(P_[k_], np.full(k_.sum(), calm_run, np.float32), fr[k_], wall[k_] * 0, seed, soft, only, cr[k_], jo, grit); a_[k_] = a_[k_] * (1 - qm[k_, None]) + b_ * qm[k_, None]; return a_
        S = lay(Pw, r, False); S[:, 1] *= np.where(soft[np.clip(r.astype(int), 0, nb - 1)] > 0, float(z.get('seam', 1.0)), 1.0)      # seam: how dark a soft bed is, where it is not cut deep. wall: how squarely this face cuts through the beds, in the piece's own lie: a leaning block shows its lines where it broke, not on its bed's back
        for a in (U, W): Q2 = Q + (a * e / h).astype(np.float32); H.append((lay(Pw + a * e, G.sample(run, Q2), True)[:, 0] - S[:, 0]) / e)
        mo = float(z.get('mottle', 0.0)); s_ = float(z.get('scale', 1.0)); pit = np.zeros(len(P), np.float32)
        if mo > 0:      # pits a fist wide, in fields: what still reads as rough stone at ten metres, where all finer grain is gone
            warp = lambda X: s_ * X + 0.05 * np.sin(17.0 * s_ * X[:, [1, 2, 0]]); hole = lambda X: np.maximum(np.clip((domes(warp(X), 0.26, seed + 61) - 0.68) / 0.3, 0, 1), 0.8 * np.clip((domes(warp(X), 0.12, seed + 63) - 0.66) / 0.3, 0, 1)); far = np.clip(1.2 * patches((0.9 * s_ * Pw).astype(np.float32), seed + 62) + 0.45, 0, 1) * cr; pit = hole(Pw) * far; H = [g_ - mo * 0.045 / s_ * (hole(Pw + a * 0.02 / s_) * far - pit) / (0.02 / s_) for g_, a in zip(H, (U, W))]
        Nd = Nh - U * H[0][:, None] - W * H[1][:, None]; Nd /= np.linalg.norm(Nd, axis=1, keepdims=True); tn = np.stack([(Nd * Tm).sum(1), (Nd * Bm).sum(1), np.maximum((Nd * Nm).sum(1), 0.08)], 1); maps['N'][c] = tn / np.linalg.norm(tn, axis=1, keepdims=True)
        bi = np.clip(r.astype(int), 0, nb - 1); f = r - bi; nx = np.clip(bi + 1, 0, nb - 1); k = np.clip((f - 0.93) / 0.07, 0, 1) * 0.5; plain = 0.0 if qm is None else qm; mix = lambda A: ((A[bi] * (1 - k) + A[nx] * k) * wall + A[soft == 0].mean() * (1 - wall)) * (1 - plain) + A[int(calm_run)] * plain      # where a face lies along the beds (a roof, a top) one thin bed would show as a lake of its own colour: there the hard beds' middle rules
        edge = np.clip(cu / 5, -1, 1); top = np.clip((up - 0.35) / 0.5, 0, 1); R = np.clip(0.34 + 0.20 * S[:, 2] * 0.6 + 0.34 * edge + 0.40 * top + 0.30 * fr - 0.62 * S[:, 1] + 0.22 * S[:, 3] + 0.10 * (a2 - 0.6), 0.0, 1)
        G_, B_ = mix(tone) + 0.14 * S[:, 2] + 0.30 * S[:, 3] + 0.22 * fr - 0.25 * S[:, 1], (mix(kind) * (1 - 0.8 * fr) + 0.12 * S[:, 2] + 0.18 * S[:, 3]) * (1 - float(z.get('warm', 0.0)) * np.clip((R - 0.45) / 0.35, 0, 1))      # warm: its light bands keep the warm colour, from afar they went to grey
        if 'foot' in z: n2 = patches(1.7 * Pw.astype(np.float32), seed + 31); R = np.clip(R * (1 - 0.55 * crl) + crl * (0.12 + 0.18 * n2), 0, 1); G_ = G_ * (1 - 0.7 * crl) + crl * (0.30 + 0.25 * n2); B_ = B_ * (1 - 0.8 * crl) + crl * np.clip(0.4 + 0.8 * n2, 0, 0.8)
        if 'foot' in z and float(z.get('silt', 0)) > 0: gr = np.clip((float(z['foot']) + 1.9 + 0.5 * n1 - hz) / 1.9, 0, 1); gr = gr * gr * (3 - 2 * gr); R = R * (1 - 0.40 * float(z['silt']) * gr); B_ = B_ * (1 - 0.5 * float(z['silt']) * gr)      # near the ground silt and slime keep it dark: pale and smooth down there it read as skin (four judges, 28 Dec)
        if mo > 0 and cleft is not None:
            cl = np.clip(G.sample(cleft, Q), 0, 1); n3 = patches((1.8 * s_ * Pw).astype(np.float32), seed + 41); R = np.clip(R + mo * cr * (0.28 - (0.85 - 0.45 * fo) * cl + 0.22 * n3) - 0.34 * mo * (1 - 0.65 * fo) * pit, 0, 1); G_ = G_ + mo * cr * (0.12 - 0.40 * cl) - 0.2 * mo * pit; st = np.tanh((G.sample(d, Q) - G.sample(big, Q)) * s0 / 0.06) if fo > 0 else 0.0; own = 0.36 + 0.9 * patches((0.55 * s_ * Pw).astype(np.float32), seed + 51) + 0.45 * n3 - 0.5 * np.clip(up - 0.2, 0, 1); own = (1 - fo) * own + fo * (0.42 - 0.62 * st - 0.45 * up + 0.12 * n3)
            B_ = np.clip((1 - 0.8 * fo) * B_ + mo * (0.35 + 0.65 * cr) * np.clip(own, 0, 1), 0, 1); R = np.maximum(np.clip(R + fo * (0.24 * np.maximum(st, 0.5 * st) + 0.10 * up), 0, 1), 0.16 * fo); G_ = (1 - 0.5 * fo) * G_ + 0.5 * fo * (0.45 + 0.25 * st) + 0.16 * mo * (1 - 0.6 * fo) * n3      # mottle: light crests, dark hollows and patches of the quiet kind, a hand to a head wide: relief alone is gone at ten metres, paint is not
        if 'moss' in z: q_ = np.asarray(z['moss'], float); n4 = patches((1.3 * Pw).astype(np.float32), seed + 51); n5 = patches((3.4 * Pw).astype(np.float32), seed + 52); hi = q_[3] + q_[4] * np.exp(-(((Pw[:, :2] - q_[:2]) ** 2).sum(1)) / q_[2] ** 2); ms = np.clip(((hi - hz) / 1.1 + 1.0 * n4 + 0.95 * n5 + 0.45 * top + 0.8 * np.clip((0.62 - a1) / 0.3, 0, 1) - 0.70) / 1.0, 0, 1) * np.clip(0.5 + 0.65 * np.clip(up + 0.6, 0, 1), 0, 1); ms = ms * ms * (3 - 2 * ms); R = R * (1 - ms) + ms * np.clip(0.26 + 0.50 * n5 + 0.20 * top + 0.35 * edge - 0.3 * S[:, 1], 0.02, 0.95); G_ = G_ * (1 - ms) + ms * np.clip(0.5 + 0.3 * n4, 0, 1); B_ = B_ * float(z.get('quiet', 1.0)) * (1 - ms) + ms      # moss: a thin mat of the quiet kind, thick where the reef beside it begins ([x, y, reach, height everywhere, height there]), first in the hollows and on the flats, ragged above
        maps['RC'][c] = np.stack([R, np.clip(G_, 0, 1), np.clip(B_, 0, 1)], 1); maps['ORM'][c] = np.stack([np.clip(a1, 0, 1) * (1 if cleft is None else 1 - 0.55 * np.clip(G.sample(cleft, Q), 0, 1)) * (0.78 + 0.22 * np.clip(a2 / 0.7, 0, 1)) * (1 - (0.35 + 0.45 * cr * min(grit, 1.0)) * S[:, 1]), np.full(len(P), 0.9), np.clip(a1, 0, 1)], 1)
    log('%d of %d triangles seen from her way' % (vis.sum(), len(F))) if not vis.all() else None
    log('%.0f s: skin' % (time.time() - t0)); os.makedirs(out, exist_ok=True)
    def page(x): p = np.zeros((res, res, 3), np.float32); p[cov] = np.nan_to_num(x); return FH.fill(p, cov)
    save = lambda tag, p: Image.fromarray((np.clip(p, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(out, 'T_%s_%s5.png' % (name, tag)), compress_level=3)
    p = page(maps.pop('N')); p /= np.maximum(np.linalg.norm(p, axis=2, keepdims=True), 1e-6); save('N', p * 0.5 + 0.5); save('ORM', page(maps.pop('ORM'))); save('RC', page(maps.pop('RC')))
    import fast_simplification, trimesh
    sv, sf, k = [], [], 0
    for m in full: v, t = fast_simplification.simplify(m.vertices.astype(np.float32), m.faces.astype(np.int32), max(0.0, 1 - solid / n)); sv.append(v); sf.append(t + k); k += len(v)
    yup = lambda x: np.stack([x[:, 0], x[:, 2], -x[:, 1]], 1).astype(np.float32); FH.write_glb(os.path.join(out, name + '.glb'), [dict(name=name, POSITION=yup(V), NORMAL=yup(N), TANGENT=np.c_[yup(tan[:, :3]), tan[:, 3]].astype(np.float32), TEXCOORD_0=uv.astype(np.float32), COLOR_0=np.full((len(V), 4), [0.32, 0.27, 0.25, 1], np.float32), F=T), dict(name=name + '_TRI', POSITION=yup(np.concatenate(sv)), F=np.concatenate(sf))])
    log('%.0f s: done, %d triangles, %d solid' % (time.time() - t0, len(T), sum(map(len, sf))))


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(k) for k in ('event', 'name', 'out')]; ap.add_argument('--tris', type=int, default=200000); ap.add_argument('--res', type=int, default=4096); ap.add_argument('--seed', type=int, default=1); ap.add_argument('--solid', type=int, default=12000); ap.add_argument('--middle', default='0,0,0', help='x,y,z of the place that becomes the origin of the piece'); a = ap.parse_args(); z = dict(np.load(a.event)); z['lo'] = z['lo'] - np.array([float(v) for v in a.middle.split(',')]); finish(z, a.name, a.out, a.tris, a.res, a.seed, a.solid)


if __name__ == '__main__': main()
