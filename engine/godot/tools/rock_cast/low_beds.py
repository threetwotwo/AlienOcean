#!/usr/bin/env python3
"""low_beds.py 0.2.0 (rock cast, 1 Jan 2027): low layered rocks, half sunk in the sand, for a group of corals that stands already. The calm garden's start had thin flat slabs there (two judges: 47 and 43 of 100).
One set of beds comes out of the sand as several rocks, so they belong together; each higher bed stands back, which gives the corals storeys. All rocks of a record become one piece.
usage: low_beds.py record.json ground out.npz [--cell 0.022]     then stone_skin.py out.npz NAME DIR --tris 120000 --res 4096, rock_field.py, sand_bank.py, and the corals set on it anew
  ground: the level's folder (sandboxes/calm_garden), for the height of the sand
record: {"middle": [x, y, z] (the piece's own zero), "rocks": [...], "skin": {size, high, share, floor, grit, mottle}, "coat": ...}
  a rock: name, seed, at [x, y], yaw, half [a, b] m, beds [m, from the lowest up: thick, thin (soft), thick ...], back [m each bed stands back from the one below], lean (deg the beds rise toward yaw), sides [[deg, share], ...] (planes it broke along, and how much of the steps shows there), warp, round, knap
RULES it was made by
  - No edge of a bed at the height of the sand: there sand and stone cut each other into holes and thin toes. The first edge lies .14 to .19 m above it.
  - Beds of unequal thickness. The first is the thickest, its lower half is in the sand.
  - The toes that are left (narrower than .6 m at the sand) are broken off by no_toes().
  - No underside at the sand: from about .3 m over it downward the stone only grows wider, at a changing slope (sunk()). A lip that hung there with its shadow under it made a closed outline, the rock lay on the sand like a cake (two judges: "bury it"). Higher ledges keep their overhangs.
  - Near the sand plain stone of one bed (skin "calm"), and soft beds only half dark ("seam"): many thin equal lines down there read as stacked paper.
  - A small stone is worn round ("worn": m, in its rock): a pointed end reads as a beak or driftwood.
  - Broad planes in two sizes over it (broad_planes.py), then old crust in packed lumps (bed_cut.knobs): without the first it looked like bread, without the second like leather from a metre away.
"""
import argparse, json, os, sys, time
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from scipy import ndimage as nd
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
import rock_edges as RE
from broad_planes import planes
from bed_cut import knobs


def grow(r, h, zs):
    """one rock in its own frame; zs: the sand's height at its middle"""
    rng = np.random.default_rng(r['seed']); a, b = r['half']; lean = np.radians(r.get('lean', 12)); g = np.array([a + 0.35, b + 0.35]); G = [np.arange(-g[0], g[0], h, dtype=np.float32), np.arange(-g[1], g[1], h, dtype=np.float32), np.arange(-0.75, sum(r['beds']) + np.tan(lean) * a + 0.05, h, dtype=np.float32)]; U, V, Z = np.meshgrid(*G, indexing='ij'); wide = [2 * g[0], 2 * g[1], 3.0]
    def N(s, k): n = [int(np.ceil(e / s)) + 5 for e in wide]; L = np.random.default_rng(r['seed'] * 31 + k).standard_normal(n).astype(np.float32); return nd.map_coordinates(L, [(U + g[0]) / s + 1.5, (V + g[1]) / s + 1.5, (Z + 0.75) / s + 1.5], order=3, mode='nearest').astype(np.float32) / 0.55      # the same lumps whatever the cell
    w = (Z - np.tan(lean) * U - np.tan(np.radians(r.get('roll', 4))) * V) + 0.05 * N(1.6, 1) + 0.015 * N(0.5, 2); E = [-3.0]; hard = [True]; e = -0.35 - rng.uniform(0, 0.12)      # w: across the beds
    for t in r['beds']: E.append(e); hard.append(t > 0.11); e += t
    E = np.array(E + [e]); hard = np.array(hard + [True]); K = len(hard); k = np.minimum(np.clip(np.searchsorted(E, w, side='right') - 1, 0, K - 1), K - 2)
    m = r.get('m', 2.3); rho = (np.abs(U / a) ** m + np.abs(V / b) ** m) ** (1 / m); size = (a * b) ** 0.5; mid = N(0.45, 4); side = (1 - rho) * size * 0.95 + r.get('warp', 0.17) * size * N(1.3, 3) + 0.035 * mid      # a squarish rounded outline
    front = np.radians(r.get('front', -90)); cs = [(np.radians(q), s) for q, s in r['sides']] if 'sides' in r else [(front, 1.0), (front + np.radians(74), 0.45), (front - np.radians(100), 0.35), (front + np.pi, 0.15)]; own = rng.uniform(-0.09, 0.09, K) + np.where(hard, 0, r.get('groove', 0.17)); back = r.get('back', [0] * K); setb = np.array([sum(back[:q]) for q in range(K)]); D = np.full_like(side, 1e9)
    for ang, share in cs: nx, ny = np.cos(ang), np.sin(ang); q = np.hypot(a * nx, b * ny) * 0.93 - (U * nx + V * ny) + 0.11 * N(0.9, int(10 + abs(share) * 20)) - setb[k] * share - rng.uniform(-0.05, 0.05, K)[k]; D = np.minimum(D, q)      # broken along planes, each bed at its own place, the higher ones further back
    d = np.minimum(np.minimum(side - own[k], D), (E[-1] - w) + 0.02 * mid - r.get('dome', 0.2) * np.clip(rho - 0.35, 0, 1) ** 1.6); d = nd.gaussian_filter(RE.signed(d > 0, h), r.get('round', 0.045) / h); P = (U, V, Z)
    d, _ = RE.joints(d, h, w, k, U * np.cos(0.3) + V * np.sin(0.3), -U * np.sin(0.15) + V * np.cos(0.15), hard, seed=r['seed'], depth=0.13, width=0.035, open_=0.5, shift=0.03)
    if r.get('knap'): d = RE.chips(d, h, P, w, r['seed'] + 4, size=0.8, deep=r['knap'], share=0.75, calm=0.5, calm_deep=0.06)
    d = RE.chips(d, h, P, w, r['seed'] + 1, size=0.5, deep=0.12, share=0.8, calm=0.5, calm_deep=0.05); d = RE.chips(d, h, P, w, r['seed'] + 2, size=0.24, deep=0.06, share=0.65, calm=0.2, calm_deep=0.02)
    lab = nd.label(d > 0)[0]; u = np.bincount(lab.ravel()); u[0] = 0; d = np.where((lab > 0) & (lab != u.argmax()), -h, d); y = np.radians(r['yaw'])
    return dict(d=d.astype(np.float32), lo=np.array([q[0] for q in G]), h=h, R=np.array([[np.cos(y), -np.sin(y), 0], [np.sin(y), np.cos(y), 0], [0, 0, 1]]), p=np.array([*r['at'], zs]), w=w.astype(np.float32), k=k.astype(np.int8), E=E, hard=hard)


def one(a): return grow(*a)


def corners(z): I = np.argwhere(z['d'] > 0); return (I * z['h'] + z['lo']) @ z['R'].T + z['p']


def together(Z, h):
    """all rocks in one field in the level's frame, with what the skin asks for"""
    C = [corners(z) for z in Z]; lo = np.min([c.min(0) for c in C], 0) - 0.35; hi = np.max([c.max(0) for c in C], 0) + 0.35; n = np.ceil((hi - lo) / h).astype(int); d = np.full(n, -0.6, np.float32); w = np.zeros(n, np.float32); own = np.full(n, -1, np.int8)
    for i, (z, c) in enumerate(zip(Z, C)):
        a = np.maximum(((c.min(0) - 0.3 - lo) / h).astype(int), 0); b = np.minimum(((c.max(0) + 0.3 - lo) / h).astype(int) + 1, n); sl = tuple(slice(p, q) for p, q in zip(a, b)); X = np.meshgrid(*[lo[k] + h * np.arange(a[k], b[k]) for k in range(3)], indexing='ij'); P = (((np.stack([x.ravel() for x in X], 1) - z['p']) @ z['R'] - z['lo']) / z['h']).T; get = lambda f, **o: nd.map_coordinates(f, P, order=1, **o).reshape(X[0].shape)
        q = get(z['d'], mode='constant', cval=-0.6).astype(np.float32); on = q > d[sl]; d[sl] = np.where(on, q, d[sl]); w[sl] = np.where(on, get(z['w'], mode='nearest'), w[sl]); own[sl] = np.where(on, i, own[sl])
    return d, w, own, lo


def no_toes(d, h, lo, sand, own, r=0.30):
    """what sticks out of a foot narrower than twice r at the height of the sand is broken off, down into the sand"""
    z = lo[2] + h * np.arange(d.shape[2]); off = 0
    for i, g in enumerate(sand):
        m = ((d[:, :, int((g - 0.12 - lo[2]) / h):int((g + 0.10 - lo[2]) / h)] > 0) & (own[:, :, int((g - 0.12 - lo[2]) / h):int((g + 0.10 - lo[2]) / h)] == i)).any(2)
        if not m.any(): continue
        o = nd.distance_transform_edt(~(nd.distance_transform_edt(m) * h > r)) * h < r + 0.02; lab = nd.label(m & ~o)[0]; big = np.bincount(lab.ravel()) * h * h > 0.012; big[0] = False; toe = big[lab]
        if not toe.any(): continue
        near = np.clip(1 - nd.distance_transform_edt(~toe) * h / 0.10, 0, 1); sd = nd.gaussian_filter(np.where(o, nd.distance_transform_edt(o), -nd.distance_transform_edt(~o)) * h, 0.04 / h); I = np.nonzero(near > 0); q = (sd[I] + 0.04)[:, None] + (np.clip((z - g - 0.16) / 0.25, 0, 1) * 0.9)[None] + (1 - near[I])[:, None] * 0.6; d[I] = np.where((own[I] == i) | (own[I] < 0), np.minimum(d[I], q), d[I]); off += toe.sum() * h * h
    print('toes off: %.2f m2' % off, flush=True); return d.astype(np.float32)


def round_off(d, own, h, i, r):
    """a small stone without edges or points: what a ball of r cannot fill is gone"""
    b = own == i
    if not b.any(): return d
    bb = nd.find_objects(b.astype(np.uint8))[0]; q = np.pad(np.where(b[bb], d[bb], -0.6), 12, constant_values=-0.6); e = nd.distance_transform_edt(q > 0) * h > r; o = (r + 0.01 - nd.distance_transform_edt(~e) * h).astype(np.float32); o = np.minimum(nd.gaussian_filter(o, 0.035 / h), q + 0.02)[12:-12, 12:-12, 12:-12]; d[bb] = np.where(b[bb], o, d[bb]); return d


def sunk(d, h, lo, S, seed=91, top=0.30, slope=0.40):
    """no underside where a rock goes into the sand: from `top` over it downward the stone only grows wider. Gives the field, the height over the sand and the lumps both were varied by"""
    n = d.shape; X, Y = np.meshgrid(*[lo[k] + h * np.arange(n[k]) for k in (0, 1)], indexing='ij'); H = (lo[2] + h * np.arange(n[2]))[None, None] - S(X.ravel(), Y.ravel()).reshape(n[:2])[:, :, None]; H = H.astype(np.float32)
    q = nd.gaussian_filter(np.random.default_rng(seed).normal(size=(n[0] // 4 + 2, n[1] // 4 + 2)), 0.45 / h / 4); q = np.repeat(np.repeat(q, 4, 0), 4, 1)[:n[0], :n[1]]; q = nd.gaussian_filter(np.clip(q / q.std(), -1.6, 1.6), 0.1 / h)
    up = (top + 0.09 * q).astype(np.float32); sl = np.clip(slope + 0.22 * q[::-1], 0.12, 0.8).astype(np.float32); run = np.full(n[:2], -9.0, np.float32)
    for k in range(n[2] - 1, -1, -1): c = np.where(H[:, :, k] < up, np.maximum(d[:, :, k], run + sl * h), d[:, :, k]); run = np.where(H[:, :, k] < up + h, c, -9.0); d[:, :, k] = np.minimum(c, 0.6)
    return d, H, q


def crust(d, w, own, lo, h, Z, sand, sk, middle, S, worn):
    n = d.shape; E0 = Z[0]['E']; run = np.zeros(n, np.float32)
    for i, z in enumerate(Z): m = own == i; x = w[m]; k = np.clip(np.searchsorted(z['E'], x, side='right') - 1, 0, len(z['E']) - 2); run[m] = k + np.clip((x - z['E'][k]) / (z['E'][k + 1] - z['E'][k]), 0, 0.999)
    d = no_toes(d, h, lo, sand, own)
    for i, r in worn.items(): d = round_off(d, own, h, i, r)
    d, H, q = sunk(d, h, lo, S); calm = (np.clip((0.46 + 0.10 * q[:, :, None] - H) / 0.16, 0, 1) * sk.get('calm', 0.85)).astype(np.float32); half = nd.distance_transform_edt(d[::2, ::2, ::2] > 0).astype(np.float32) * 2 * h; half = np.kron(half, np.ones((2, 2, 2), np.float32))[:n[0], :n[1], :n[2]]; keep = np.clip((nd.maximum_filter(half, size=int(0.5 / h) | 1) - 0.08) / 0.14, 0.1, 1)
    d, _ = planes(d, h, lo, 0.95, 15, 0.11, 4, step=0.02, warp=0.10, soft=0.012, keep=keep); d, _ = planes(d, h, lo, 0.42, 9, 0.045, 8, step=0.01, warp=0.05, soft=0.010, keep=keep); base = d.copy(); XYZ = np.meshgrid(*[(lo[k] + h * np.arange(n[k])).astype(np.float32) for k in range(3)], indexing='ij')
    d, rough, cleft = knobs(d, list(XYZ), w, E0, dict(size=sk.get('size', [0.32, 0.13]), high=sk.get('high', 0.05), share=sk.get('share', 0.7), worn=0.45), h, np.random.default_rng(6)); fl = sk.get('floor', 0.6); I = np.nonzero(np.abs(d) < 0.3); f = np.zeros(n, np.float32); f[I] = np.clip(fl + 0.28 * RE.noise(n, h, 1.1, np.random.default_rng(77), I), fl - 0.25, fl + 0.3)
    cleft = np.maximum(cleft, 0.8 * np.clip((nd.gaussian_filter((base > 0).astype(np.float32), 0.10 / h) - 0.56) / 0.2, 0, 1) * (np.abs(base) < 0.1)); d = np.where(nd.binary_fill_holes(d > 0) & (d <= 0), h, d); lab = nd.label(d > 0)[0]; u = np.bincount(lab.ravel()); u[0] = 0; big = u > 0.02 / h ** 3; d = np.where((lab > 0) & ~big[lab], -h, d); beds = max(len(z['E']) for z in Z)
    return dict(calm=calm, calm_run=0.5, seam=sk.get('seam', 0.4), d=np.clip(d, -0.3, 0.3).astype(np.float32), lo=lo - middle, h=h, run=run, rough=np.maximum(rough, f), cleft=cleft.astype(np.float32), fresh=np.zeros(n, np.float32), soft=np.array([k in (2, 4) for k in range(beds)]), thick=np.full(beds, 0.3), joints=0.3, grit=sk.get('grit', 1.5), mottle=sk.get('mottle', 1.0), warm=0.6, foot=float(np.median(sand) - 1.15 - middle[2]), quiet=0.3)


def main():
    from stone_own import Sand
    ap = argparse.ArgumentParser(); [ap.add_argument(k) for k in ('record', 'ground', 'out')]; ap.add_argument('--cell', type=float, default=0.022); a = ap.parse_args(); t0 = time.time(); r = json.load(open(a.record)); S = Sand(a.ground); sand = [float(S(np.array([q['at'][0]]), np.array([q['at'][1]]))[0]) for q in r['rocks']]
    with ProcessPoolExecutor(3) as ex: Z = list(ex.map(one, [(q, a.cell, z) for q, z in zip(r['rocks'], sand)]))
    print('grown, %.0f s' % (time.time() - t0), flush=True); d, w, own, lo = together(Z, a.cell); np.savez(a.out, **crust(d, w, own, lo, a.cell, Z, sand, r.get('skin', {}), np.array(r['middle']), S, {i: q['worn'] for i, q in enumerate(r['rocks']) if q.get('worn')})); print('%.0f s' % (time.time() - t0))


if __name__ == '__main__': main()
