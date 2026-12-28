#!/usr/bin/env python3
"""room_grow.py 0.4.0 (rock cast, 28 Dec 2026): the rocks a room needs that no boulder can be: a FOOT (low, layered, hollow in front), a ROOF (broad, thin, bowed, with one worn hole) and a SHAFT (a crag with a well through it, ledges inside); and DRIPS (stalactites, stalagmites, a column).

Gary, 28 Dec 2026, on the First Cave: "I thought we were building a reusable Building block ... rock system", "Feel free to create more rocks if needed". An island rock is as thick as it is broad: over a hall it eats the water above, and at a wall's foot it stands on points and lets light through.
Both are built as beds: every bed has its own outline (hard ones stand out, soft ones step back), all dip a little one way, and the sea has worn the hollow and the hole bed by bed. Outline from slow noise, never a straight line or a square corner (Gary: "Avoid such shapes for rocks").
usage: room_grow.py <record.json> <out.npz> [--cell .08]      a record: {"kind": "foot"|"roof"|"shaft"|"drip", "size": [x, y, z], "seed": n, ...}; then rock_field.py <out.npz> for its .sdf, cast.py for its skin
OPENINGS (0.3.0; Gary, 28 Dec: "For any opening avoid making it too perfect/ mirrored. Openings need character:personality"): they are drawn, not computed from a middle and a radius. A foot takes "front" [[x, height of its lip as a share, how deep], ...] and "crest" [[x, share of its height], ...] ("taper" m a metre: a crag that draws in towards its top, for one that stands free; "calm_top" 0..1: its uppermost beds step in and out less, or the last one sits like a hat); a roof "hole" as a line [[x, y], ...] round it, and "hang" [[x, y, wide, down], ...]: a tongue of its rim that hangs lower; a shaft's mouth
[turn, [[sideways, up], ...]]. High point off to one side, the two sides broken in different ways, one lip further out. Without them the old regular shapes are made.
"""
import argparse, json, os, sys, time
import numpy as np
from scipy import ndimage as ND
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]


def noise(shape, wide, h, rng):      # smooth noise about +-1, "wide" metres from hill to hill, drawn coarse and enlarged; one value an axis may be given as its own width
    w = np.broadcast_to(np.asarray(wide, float), (len(shape),)); m = [max(4, int(np.ceil(n * h / q)) + 4) for n, q in zip(shape, w)]; g = rng.standard_normal(m)
    c = np.meshgrid(*[np.arange(n) * h / q + 1.3 for n, q in zip(shape, w)], indexing='ij', sparse=False); return ND.map_coordinates(g, c, order=3, mode='nearest').astype(np.float32) / 0.75


def beds(z, thick, rng, top):      # -> for every height its bed's number and how far up in it (0..1); thick and thin beds in turn
    e = [-3.0 * thick[1]]; k = 0
    while e[-1] < top + 3 * thick[1]: e.append(e[-1] + (rng.uniform(*thick) if k % 3 else rng.uniform(0.35, 0.6) * thick[0])); k += 1
    e = np.array(e); i = np.clip(np.searchsorted(e, z, side='right') - 1, 0, len(e) - 2); return i.astype(np.int32), ((z - e[i]) / (e[i + 1] - e[i])).astype(np.float32), len(e)


def drawn(u, v, line):      # metres outside (+) or inside (-) a line drawn round an opening
    q = np.array(line, float); q = np.vstack([q]); s = u.shape; u, v = u.ravel().astype(np.float32), v.ravel().astype(np.float32); inn = np.zeros(u.size, bool); far = np.full(u.size, 99.0, np.float32)
    for (a, b), (c, d) in zip(q, np.roll(q, -1, 0)):
        inn ^= ((b > v) != (d > v)) & (u < (c - a) * (v - b) / (d - b + 1e-9) + a); k = np.clip(((u - a) * (c - a) + (v - b) * (d - b)) / ((c - a) ** 2 + (d - b) ** 2 + 1e-9), 0, 1); far = np.minimum(far, np.hypot(u - a - k * (c - a), v - b - k * (d - b)))
    return np.where(inn, -far, far).reshape(s)


def line_(x, pts, k):      # a height or depth along x, through given points, its corners worn
    p = np.array(pts, float); y = np.interp(x, p[:, 0], p[:, k]); return ND.gaussian_filter(y, [3, 0], mode='nearest')


def signed(inn, h): return ((ND.distance_transform_edt(inn) - ND.distance_transform_edt(~inn)) * h).astype(np.float32)


def grow(r, h=0.08, log=print):
    t0 = time.time(); rng = np.random.default_rng(r['seed']); S = np.array(r['size'], float); pad = r.get('pad', 3.6); lo = np.array([-S[0] / 2 - pad, -S[1] / 2 - pad, -pad]); n = np.ceil((S + [2 * pad, 2 * pad, 2 * pad]) / h).astype(int)
    x, y, z = [lo[k] + h * np.arange(n[k], dtype=np.float32) for k in range(3)]; X, Y, Z = np.meshgrid(x, y, z, indexing='ij'); shape = tuple(n); flat = shape[:2]
    big, mid = noise(shape, [4.2, 4.2, 4.2], h, rng), noise(shape, [1.3, 1.3, 0.8], h, rng); dip = np.array(r.get('dip', [0.10, 0.06]))
    q = Z + dip[0] * X + dip[1] * Y + 0.28 * noise(flat, 4.5, h, rng)[..., None] + 0.05 * noise(flat, 1.2, h, rng)[..., None]; i, f, m = beds(q, r.get('thick', [0.55, 1.15]), rng, S[2] + 2)
    hard = rng.uniform(-1, 1, m).astype(np.float32); hard[::3] = -1.0      # every third bed is thin and soft: it steps back and makes the dark line
    step = r.get('step', 0.20); out = step * hard[i] - 0.16 * np.abs(2 * f - 1) ** 6      # a bed's own rim is worn round, never a sawn edge
    lobe = np.stack([noise(flat, 2.6, h, rng) for _ in range(m)], -1); out = out + r.get('lobes', 0.16) * np.take_along_axis(lobe, i, 2); out = out * (1 - r.get('calm_top', 0.0) * np.clip((Z / S[2] - 0.62) / 0.2, 0, 1)) + 0.30 * big + 0.09 * mid; del lobe
    x2, y2 = X[..., 0], Y[..., 0]
    if r['kind'] == 'foot':
        bow = r.get('bow', 1.5); yb = y2 + bow * ((x2 / (S[0] / 2)) ** 2) - 0.45 * bow      # both ends come forward, so that two of them close a round wall
        a = np.abs(x2) / (S[0] / 2); high = S[2] * np.clip(1 - np.clip(a, 0, 1.2) ** 2.6, 0, 1) ** 0.6 * (1 + 0.16 * noise(flat, 3.2, h, rng)); high = high * line_(x2, r['crest'], 1) if 'crest' in r else high; wide = S[1] / 2 * np.clip(1 - np.clip(a, 0, 1.2) ** 3.0, 0, 1) ** 0.5
        side = wide[..., None] - np.abs(yb)[..., None] - r.get('taper', 0.0) * np.clip(Z, 0, 99); back = np.clip((Z / S[2]), 0, 1) * 0.9 * (yb > 0)[..., None]      # the back leans away
        d = np.minimum(side - back + out, (high[..., None] - Z) + 0.35 * out); d = np.minimum(d, Z + 0.35 + 0.3 * big)
        along = np.clip(1 - (np.abs(x2 + 0.6) / (0.41 * S[0])) ** 3, 0, 1) * (1 + 0.30 * noise(flat, 2.4, h, rng)); deep = r.get('deep', 2.3) * along      # the hollow: how far in from the front rim, by height
        lip = r.get('lip', 0.58) * S[2] * (0.80 + 0.20 * along) + 0.28 * noise(flat, 2.2, h, rng)
        if 'front' in r: w_ = x2 + 0.25 * noise(flat, 1.5, h, rng); deep = line_(w_, r['front'], 2) * (1 + 0.12 * noise(flat, 1.8, h, rng)); along = np.clip(deep / 0.6, 0, 1); lip = S[2] * line_(w_, r['front'], 1) + 0.12 * noise(flat, 1.6, h, rng)
        u = np.clip(Z / np.maximum(lip, 0.3)[..., None], 0, 1.4); roof = np.where(u < 1, (1 - u ** 3.2), 0) ** 0.55
        cut = (yb + wide)[..., None] - (deep[..., None] * roof + 0.8 * out * (along > 0.05)[..., None]); d = np.where((Z < lip[..., None] + 0.4) & (along[..., None] > 0.02), np.minimum(d, np.maximum(cut, Z - lip[..., None])), d)
    elif r['kind'] == 'shaft':      # a crag with a worn well in it: in below, out above, ledges to rest on. Its outline comes first: one tall leaning side, one broken low one, never a tube
        up = np.clip(Z / S[2], -0.2, 1.2); ln = np.array(r.get('lean', [3.6, 1.0])); cx, cy = ln[0] * np.clip(up, 0, 2) ** 1.15, ln[1] * np.clip(up, 0, 2) ** 1.15; a = np.arctan2((Y - cy) / S[1], (X - cx) / S[0]); rad = np.hypot((X - cx) / (S[0] / 2), (Y - cy) / (S[1] / 2)); t0_ = r.get('tall', 0.5)
        sh = (0.5 + 0.5 * np.cos(a - t0_)); crown = S[2] * (r.get('low', 0.50) + (1 - r.get('low', 0.50)) * sh ** 0.9) * (1 + 0.10 * noise(flat, 3.4, h, rng))[..., None] + 0.5 * out
        soft = 0.5 - 0.5 * np.cos(a - t0_); edge = 1.0 + 0.10 * np.sin(2 * a + 0.7) + 0.08 * np.sin(3 * a + 2.0) - (0.10 + 0.30 * soft) * np.clip(up, 0, 1.2)      # steep to overhanging under the tall side, falling away on the low one
        for zs, ws in r.get('steps', [[0.24, 0.13], [0.52, 0.15]]): edge = edge - ws * (0.35 + 0.9 * soft) / (1 + np.exp(-(up - zs - 0.05 * np.sin(2 * a + zs * 9)) / 0.018)) + 0.07 * np.exp(-((up - zs + 0.05) / 0.05) ** 2)      # two broad shoulders, their brows a little out over what is below
        d = np.minimum((edge - rad) * S[:2].mean() / 2 + 0.75 * out + 0.35 * big, (crown - Z) * 0.8); d = np.minimum(d, Z + 0.5 + 0.3 * big)
        # the well leans as the sun does under water ("sun": metres sideways for each metre up, about .5), or its light never reaches the floor; the crag leans with it
        su = np.array(r.get('sun', [0.42, 0.12])); wa = r.get('well_at', [-2.4, -0.6]); wx, wy = wa[0] + su[0] * np.clip(Z, 0, 99) + 0.35 * np.sin(up * 4.0), wa[1] + su[1] * np.clip(Z, 0, 99) + 0.3 * np.cos(up * 3.1); b = np.arctan2(Y - wy, X - wx); wr = r.get('well', 2.3) * (1 + 0.25 * np.clip(1 - up / 0.35, 0, 1) + 0.12 * np.sin(2 * b + 1) + 0.08 * np.sin(3 * b))
        for zs, at, w_ in r.get('shelves', [[0.33, 2.4, 1.5], [0.60, -0.9, 1.4]]): wr = wr - w_ * np.clip(np.cos(b - at) + 0.25, 0, 1) * np.clip(1.6 - np.abs(Z - zs * S[2]) / 0.55, 0, 1)
        well = np.hypot(X - wx, Y - wy) - wr + 0.7 * out; well = np.where(Z < 0.2, np.maximum(well, 0.2 - Z), well)
        for ang, zc, *rr in r.get('mouths', [[-1.9, 2.3, 2.2], [1.3, 8.6, 1.5]]):
            u = (X - wx) * np.cos(ang) + (Y - wy) * np.sin(ang); v = -(X - wx) * np.sin(ang) + (Y - wy) * np.cos(ang); q_ = np.hypot(v, (Z - zc - 0.10 * u) * 0.9) - rr[0] * (1 + 0.05 * np.clip(u, 0, 9)) + 0.6 * out if rr else drawn(v / (1 + 0.03 * np.clip(u, 0, 9)) + 0.2 * mid, Z - 0.06 * u + 0.2 * big, zc) + 0.6 * out; well = np.minimum(well, np.maximum(q_, -u))
        for ang, far, long_, wide_, tall_ in r.get('rooms', []):      # a dark room off the well's foot: a beam shows only before dark rock
            u = (X - wa[0]) * np.cos(ang) + (Y - wa[1]) * np.sin(ang) - far; v = -(X - wa[0]) * np.sin(ang) + (Y - wa[1]) * np.cos(ang); q_ = (np.sqrt((u / long_) ** 2 + (v / wide_) ** 2 + (np.clip(Z - 0.2, 0, 99) / tall_) ** 2) - 1) * min(wide_, tall_) + 0.55 * out; q_ = np.where(Z < 0.2, np.maximum(q_, 0.2 - Z), q_); k_ = np.clip(0.5 + 0.5 * (well - q_) / 0.7, 0, 1); well = well * (1 - k_) + q_ * k_ - 0.7 * k_ * (1 - k_)
        d = np.minimum(d, well)
    elif r['kind'] == 'drip':      # grown in air, drip by drip, when the sea stood lower; under water since: blunt, worn, thick at the root. "parts": [x, y, length, root radius, tip radius, +1 stands | -1 hangs]; "join": a column, both ends rooted
        d = np.full(shape, -9.0, np.float32); up = r.get('up', 1)
        for k, (px, py, L, R0, R1, way) in enumerate(r['parts']):
            t = (Z / L) if way > 0 else ((S[2] - Z) / L); q0 = rng.uniform(0, 6.3, 6); bx = px + 0.10 * L * np.sin(1.7 * t + q0[0]) * np.clip(t, 0, 1) * r.get('sway', 0.55); by = py + 0.10 * L * np.sin(1.5 * t + q0[1]) * np.clip(t, 0, 1) * r.get('sway', 0.55); a = np.arctan2(Y - by, X - bx)
            tt = np.clip(t, 0, 1); body = R1 + (R0 - R1) * (1 - tt) ** r.get('taper', 1.25) + 0.45 * R0 * np.exp(-np.clip(t, 0, 9) * L / (0.55 * R0 + 0.05))      # its root spreads into the rock
            if r.get('join'):
                w0 = r.get('waist', 0.4); body = R1 + (R0 - R1) * np.where(tt > w0, (np.clip(tt - w0, 0, 1) / (1 - w0)) ** 1.35, 0.85 * np.clip(1 - tt / w0, 0, 1) ** 1.1) + r.get('flare', 0.10) * R0 * (np.exp(-np.clip(t, 0, 9) * L / (0.6 * R0)) + np.exp(-np.clip(1 - t, 0, 9) * L / (0.6 * R0)))
            ring = 0.09 * np.sin(2 * np.pi * (t * L / (0.42 * L ** 0.45) + 0.12 * np.sin(a + q0[2])) + q0[3]) + 0.05 * np.sin(5.3 * np.pi * t * L / L ** 0.45 + q0[4])      # years of much and little water: soft swellings, uneven
            flute = 0.06 * np.sin(3 * a + q0[5] + 1.2 * t) + 0.035 * np.sin(5 * a + q0[2]); body = body * (1 + ring + flute + 0.10 * big)
            e = body - np.hypot(X - bx, Y - by); e = np.where(t > 1, np.minimum(e, body - np.hypot(np.hypot(X - bx, Y - by), (t - 1) * L * 1.15)), e); e = np.where(t < -0.33 / L, -9.0, e) if not r.get('join') else np.where((t < -0.33 / L) | (t > 1 + 0.33 / L), -9.0, e)
            m_ = np.clip(1 - np.abs(d - e) / 0.10, 0, 1); d = np.maximum(d, e) + 0.025 * m_ ** 2
    else:
        a = np.arctan2(y2 / S[1], x2 / S[0]); rad = np.hypot(x2 / (S[0] / 2), y2 / (S[1] / 2)); edge = 1 + 0.10 * np.sin(2 * a + 1.0) + 0.08 * np.sin(3 * a + 4.0) + 0.07 * noise(flat, 3.0, h, rng)
        plan = (edge - rad) * S[:2].mean() / 2; t = np.clip(plan / (0.42 * S[:2].mean() / 2), 0, 1); own = r.get('hole', [1.2, -0.6, 2.75]); hx, hy, hr = own if np.isscalar(own[0]) else (*np.mean(own, 0), 1); b = np.arctan2(y2 - hy, x2 - hx)
        ring = np.hypot(x2 - hx, (y2 - hy) * 1.12) - hr * (1 + 0.13 * np.sin(2 * b + 0.6) + 0.10 * np.sin(3 * b + 2.2)); ring = ring if np.isscalar(own[0]) else drawn(x2 + 0.18 * noise(flat, 1.1, h, rng), y2 + 0.18 * noise(flat, 1.1, h, rng), own); bowed = r.get('bow', 1.5) * np.exp(-(np.clip(ring, 0, 99) / 3.8) ** 2)
        tk = 0.45 if not np.isscalar(own[0]) else 0.9; low = bowed * 1.0 + 0.30 * noise(flat, 3.4, h, rng) + 0.55 * (1 - t) ** 2; dn = sum((q[3] * np.exp(-(((x2 - q[0]) ** 2 + (y2 - q[1]) ** 2) / q[2] ** 2) ** 1.5) for q in r.get('hang', [])), 0.0); high = low + S[2] * (0.30 + 0.55 * t ** 0.7) * (1 + 0.18 * noise(flat, 4.0, h, rng)) - 0.35 * np.exp(-(np.clip(ring, 0, 99) / 1.2) ** 2)
        low = low - dn; mid_ = ((low + high) / 2)[..., None]; flare = 0.55 * np.clip((mid_ - Z) / 1.2, -1.0, 1.0)      # the hole is wider below than above: soft shoulders, no pipe
        d = np.minimum(np.minimum(plan[..., None] * 0.9 + 1.0 * out, ring[..., None] - flare + tk * out), np.minimum(Z - low[..., None] + 0.45 * out, high[..., None] - Z + 0.55 * out))
    d = signed(d > 0, h); core = signed(ND.gaussian_filter(d, r.get('soft', 0.05) / h) > 0, h)
    ball = r.get('worn', 0.16); w = signed(core > ball, h) + ball      # rolled round from inside: what is thinner than two balls goes, corners turn round
    gk = r.get('grain', 1.0); grain = gk * 0.03 * noise(shape, 0.42 * max(gk, 0.3), h, rng) + gk * 0.045 * np.clip(noise(shape, [0.9, 0.9, 0.30], h, rng), -1.5, 1.5); d = ND.gaussian_filter(np.maximum(w, core - 1.4 * ball), 0.7) + grain
    lab, k = ND.label(d > 0)
    if k > 1 and r['kind'] != 'drip': c = np.bincount(lab.ravel()); c[0] = 0; d = np.where((lab > 0) & (lab != c.argmax()), -h, d)
    air, k = ND.label(d <= 0); c = np.bincount(air.ravel()); c[0] = 0; d = np.where((air > 0) & (air != c.argmax()), h, d)      # no bubble shut inside
    d = np.where(np.abs(d) < 0.12, d, signed(d > 0, h)); g = np.argwhere(d > 0); log('%s: %s m, %.0f m3, %.0f s' % (r.get('name', r['kind']), np.round((g.max(0) - g.min(0)) * h, 1).tolist(), len(g) * h ** 3, time.time() - t0)); return dict(d=np.clip(d, -0.6, 0.6).astype(np.float32), lo=lo, h=h)


def main():
    ap = argparse.ArgumentParser(); ap.add_argument('record'); ap.add_argument('out'); ap.add_argument('--cell', type=float, default=0.08); a = ap.parse_args(); np.savez_compressed(a.out, **grow(json.load(open(a.record)), a.cell))


if __name__ == '__main__': main()
