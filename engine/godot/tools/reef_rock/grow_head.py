"""grow_head.py 0.3.0 (thread "Rebuild the reef rock and arch", 22 Dec 2026): grows a lagoon rock head the way a patch reef makes one.

Rock here is dead coral. So nothing is cut from a block and nothing is a noise field; each step reads the rock the step before left.
  1. FOUND   colonies settle where the record says hard, open tops are wanted (the seats of today's corals) and where the footprint is bare.
             A colony is a dome of a few fused lobes; it grows up and out at its own rate until its top meets the low water of its day
             (a stand of the sea), then only sideways: a flat, slightly dished top with a round rim. Its shaded lower side hardly grows.
  2. MEET    all fronts run at once: a point belongs to the colony that reaches it first. Clones fuse; strangers stop at each other and
             leave a dead seam, which stays open as a groove.
  3. RECRUIT later, smaller colonies settle on dead shoulders and rims, never on a seat: the high points of the outline.
  4. UNDERCUT one stand of the sea lasted: waves and borers attack one level, deepest on the open side; dead undersides are attacked too,
             more the less light they get. Dead reef does not melt: it comes away block by block along its own joints (growth bands lying
             flat, cracks standing across them), so what is left is a few plain faces that meet in crisp steps, and a flat roof.
             The same way a few blocks have gone from the rims. Record key `whole` (m): no hole narrower than this is left in the middle of a wall.
  4c. GATE  a fin with a soft heart is opened from both sides (record key `gates`); stout pieces stay fused at its foot.
  5. BREAK   where a roof hangs too far past its support it snaps; the very same block lies at the foot, sunk in.
  6. WEAR    rock in the open rounds with time, broken faces are young and stay crisp, sheltered rock keeps its edges.
  6b. CRACK the joints gape under ledges (record key `cracks`: deep, wide in m).
  6c. PITS  the sea dissolves scoops along bare edges and walls, in runs (record key `pits`: deep = depth as a share of the scoop's radius, sizes in m).
  6d. MEND  a wall that looks back at you: named hollows grow shut (record key `mend`: x, y, z, r, reach in m). Walk round the piece on the sand first.
  7. SMALL   juveniles (6-14 cm) in a few families on shoulders, spalls along the worn rims, borer hollows under the ledges. Nowhere else.
Same record + seed = same bytes. Lengths are metres in the piece's own frame: x right, y forward, z up, floor z 0, the foot goes to -0.45.

Run: python3 grow_head.py <record.json> <out.npz> [--cell 0.02] [--seed n]
"""
import argparse, json, math, os, sys, time
import numpy as np
from numba import njit, prange
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import grid as G
from grid import vnoise, smax, smin, _h

MAXL = 7   # lobes per colony


@njit(parallel=True, cache=True, fastmath=True)
def fronts(lo, h, n, C, LB, nl, clone, seed, warp, uneven, knoll):
    """Steps 1-3 at the present day. C rows: x y z ku kd stand tiltx tilty rim dish R gen. LB: lobes (x y z r). Returns field, owner."""
    F = np.empty((n[0], n[1], n[2]), np.float32); O = np.empty((n[0], n[1], n[2]), np.int16)
    for i in prange(n[0]):
        for j in range(n[1]):
            for k in range(n[2]):
                x0, y0, z0 = lo[0] + i * h, lo[1] + j * h, lo[2] + k * h
                x = x0 + warp * vnoise(x0 * 1.5 + 3, y0 * 1.5, z0 * 1.5, seed) + 0.35 * warp * vnoise(x0 * 3.7, y0 * 3.7, z0 * 3.7, seed + 4)
                y = y0 + warp * vnoise(x0 * 1.5, y0 * 1.5 + 9, z0 * 1.5, seed + 1) + 0.35 * warp * vnoise(x0 * 3.7, y0 * 3.7, z0 * 3.7, seed + 5)
                z = z0 + 0.4 * warp * vnoise(x0 * 1.7, y0 * 1.7, z0 * 1.2 + 5, seed + 2)
                f1 = -9.0; f2 = -9.0; a = -1; b = -1
                for c in range(len(C)):
                    cx, cy, cz, ku, kd, st, tx, ty, rim, dish, R, gen = C[c]
                    if abs(x - cx) > R * 1.7 + 0.4 or abs(y - cy) > R * 1.7 + 0.4: continue
                    f = -9.0
                    for l in range(nl[c]):
                        qx, qy, qz = x - LB[c, l, 0], y - LB[c, l, 1], z - LB[c, l, 2]
                        qz = qz / (ku if qz > 0 else kd)
                        f = smax(f, LB[c, l, 3] - math.sqrt(qx * qx + qy * qy + qz * qz), 0.12 * R) if l else LB[c, l, 3] - math.sqrt(qx * qx + qy * qy + qz * qz)
                    qx, qy = x - cx, y - cy; rr = min(math.sqrt(qx * qx + qy * qy) / R, 1.3)
                    f = smin(f, st + tx * qx + ty * qy - dish * (1 - rr * rr) + uneven * vnoise(x0 * 1.7 + 7 * c, y0 * 1.7, 2.5, seed + 8) + knoll * vnoise(x0 * 4.1 + 5 * c, y0 * 4.1, 6.0, seed + 9) - z, rim)
                    if f > f1: f2 = f1; b = a; f1 = f; a = c
                    elif f > f2: f2 = f; b = c
                f = f1
                if b >= 0:
                    s = min(C[a, 10], C[b, 10])
                    if C[a, 11] < 0 or C[b, 11] < 0: f = smax(f1, f2, 0.22)   # the foot is rubble and dead framework, cemented to all it carries
                    elif clone[a] == clone[b]: f = smax(f1, f2, 0.34 * s)
                    elif C[a, 11] != C[b, 11]: f = smax(f1, f2, 0.05)   # a recruit is cemented to the dead rock it settled on
                    else:   # a dead seam: two fronts stopped here; borers keep it open
                        d = (f1 - f2) / (0.05 + 0.05 * s); f = smax(f1, f2, 0.03) - (0.035 + 0.07 * s) * math.exp(-d * d)
                F[i, j, k] = f; O[i, j, k] = a
    return F, O


@njit(parallel=True, cache=True, fastmath=True)
def gate(lo, h, n, at, az, w, z0, z1, lop, reach, B, seed):
    """A swim-through: how deep (m) a point lies in the soft tube the sea wore out of a fin (> 0 = open water). az: the way the fin runs; the hole
    crosses it. lop: how far the roof end leans out along the fin. B: pieces of the fin too stout to go (along, across, up, radius), still fused."""
    o = np.full((n[0], n[1], n[2]), np.float32(-9.0), np.float32); ca, sa = math.cos(az), math.sin(az); zm, hh = 0.5 * (z0 + z1), 0.5 * (z1 - z0)
    for i in prange(n[0]):
        for j in range(n[1]):
            x, y = lo[0] + i * h - at[0], lo[1] + j * h - at[1]; s, u = x * ca + y * sa, -x * sa + y * ca
            if abs(s) > 2.5 * w + 1 or abs(u) > reach: continue
            for k in range(n[2]):
                z = lo[2] + k * h; t = (z - zm) / hh
                if abs(t) > 1.8: continue
                a, b, c = x * 0.9, y * 0.9, z * 0.9; m = 0.16 * vnoise(a, b, c, seed) + 0.06 * vnoise(2.3 * a, 2.3 * b, 2.3 * c, seed + 1)
                half = 0.5 * w * (1 + 0.16 * (u / 1.5) ** 2) * (1 - 0.10 * t); q = (abs((s - lop * t) / half) ** 2.8 + abs(t) ** 2.8) ** (1 / 2.8); f = (1 - q) * min(half, hh) + m * min(1.0, 0.4 + abs(u))
                for e in range(len(B)): f = smin(f, math.sqrt((s - B[e, 0]) ** 2 + (u - B[e, 1]) ** 2 + ((z - B[e, 2]) * 1.15) ** 2) - B[e, 3] * (1 + 0.25 * m / 0.16), 0.08)
                o[i, j, k] = f
    return o


@njit(parallel=True, cache=True, fastmath=True)
def shade_under(f, h, reach):
    """0..1: how much rock hangs over an open or surface cell within reach (a cone, straight up counts most)."""
    nx, ny, nz = f.shape; o = np.zeros(f.shape, np.float32); m = int(reach / h)
    for i in prange(nx):
        for j in range(ny):
            for k in range(nz):
                if abs(f[i, j, k]) > 5 * h: continue
                s = 0.0
                for q in range(9):
                    a = q * 0.7854; r = 0.0 if q == 8 else 0.55
                    for t in range(4, m, 2):
                        p, u, w = int(i + r * t * math.cos(a)), int(j + r * t * math.sin(a)), k + t
                        if not (0 <= p < nx and 0 <= u < ny and w < nz): break
                        if f[p, u, w] > 0: s += (1 if q < 8 else 3) * (1 - 0.6 * t / m); break
                o[i, j, k] = s / 11
    return o


@njit(parallel=True, cache=True, fastmath=True)
def notch(f, big, body, lo, h, zn, depth, az, seed, roofh, sill, tx, ty, back):
    """Step 4a. Rock lost (m) by the stand of the sea at height zn: a level roof, a floor that slopes out; most on faces that look at the open
    side (az), little on the others. body = share of rock within a hand's reach: a neck too thin to lose more has kept what it has."""
    nx, ny, nz = f.shape; o = np.zeros(f.shape, np.float32)
    for i in prange(nx):
        for j in range(ny):
            x, y = lo[0] + i * h, lo[1] + j * h; a = math.atan2(y, x)
            e = 0.5 + 0.5 * math.cos(a - az); e = e * e
            e *= 0.75 + 0.45 * vnoise(math.cos(a) * 1.4 + 5, math.sin(a) * 1.4, 0.5, seed)
            zr = zn + tx * x + ty * y + roofh * vnoise(x * 0.8, y * 0.8, 3.3, seed + 1)
            for k in range(nz):
                if abs(f[i, j, k]) > 0.39: continue
                gx, gy, gz = G.grad(big, float(i), float(j), float(k), 2.0); q = 0.5 + 0.5 * (gx * math.cos(az) + gy * math.sin(az)); t = min(max((body[i, j, k] - 0.22) / 0.2, 0.0), 1.0)
                z = lo[2] + k * h - zr
                p = math.exp(-(z / 0.05) ** 2) if z > 0 else math.exp(-(z / sill) ** 2)
                o[i, j, k] = depth * (back + (1 - back) * max(e, 0.0)) * (0.12 + 0.88 * q * q) * t * p
    return o


@njit(cache=True, fastmath=True)
def _joint(x, y, z, c, size, tall, seed, bx, by):
    """The joint block a point lies in: its middle (m) and its number. Power cells: plain faces, unequal blocks. Each colony c has its own yaw and dip."""
    yaw = _h(c, 1, 0, seed) * 6.283; dip = (0.05 + 0.13 * _h(c, 2, 0, seed)) if bx > 8 else 0.0; az = _h(c, 3, 0, seed) * 6.283; dx, dy = (dip * math.cos(az), dip * math.sin(az)) if bx > 8 else (-bx, -by)
    cy, sy = math.cos(yaw), math.sin(yaw); u, v, w = (x * cy + y * sy) / size, (-x * sy + y * cy) / size, (z + dx * x + dy * y) / tall
    iu, iv, iw = int(math.floor(u)), int(math.floor(v)), int(math.floor(w)); best = 1e9; a0 = b0 = c0 = 0.0; p0 = q0 = r0 = 0; t = c * 131 + seed
    for p in range(iu - 1, iu + 2):
        for q in range(iv - 1, iv + 2):
            for r in range(iw - 1, iw + 2):
                su, sv, sw = p + 0.12 + 0.76 * _h(p, q, r, t), q + 0.12 + 0.76 * _h(p, q, r, t + 1), r + 0.2 + 0.6 * _h(p, q, r, t + 2)
                g = (u - su) ** 2 + (v - sv) ** 2 + (w - sw) ** 2 - 0.45 * _h(p, q, r, t + 3)
                if g < best: best = g; a0 = su; b0 = sv; c0 = sw; p0 = p; q0 = q; r0 = r
    X, Y = (a0 * cy - b0 * sy) * size, (a0 * sy + b0 * cy) * size
    return X, Y, c0 * tall - dx * X - dy * Y, p0, q0, r0


@njit(parallel=True, cache=True, fastmath=True)
def _label(d, lo, h, own, size, tall, near, seed, bx, by):
    """Which joint block every cell near the surface lies in (0 = none)."""
    o = np.zeros(d.shape, np.int64)
    for i in prange(d.shape[0]):
        for j in range(d.shape[1]):
            for k in range(d.shape[2]):
                if abs(d[i, j, k]) > near: continue
                X, Y, Z, p, q, r = _joint(lo[0] + i * h, lo[1] + j * h, lo[2] + k * h, own[i, j, k], size, tall, seed, bx, by); o[i, j, k] = 1 + (((own[i, j, k] + 1) * 128 + p + 64) * 128 + q + 64) * 128 + r + 64
    return o


@njit(parallel=True, cache=True, fastmath=True)
def _cut(d, big, lab, C, N, on, lo, h, keep, fill, seed):
    o = d.copy(); young = np.zeros(d.shape, np.float32)
    for i in prange(d.shape[0]):
        for j in range(d.shape[1]):
            for k in range(d.shape[2]):
                b = lab[i, j, k]
                if b < 0 or not on[b]: continue
                x, y, z = lo[0] + i * h, lo[1] + j * h, lo[2] + k * h; f = -((x - C[b, 0]) * N[b, 0] + (y - C[b, 1]) * N[b, 1] + (z - C[b, 2]) * N[b, 2]) + 0.003 * vnoise(x * 4, y * 4, z * 4, seed)
                gx, gy, gz = G.grad(big, float(i), float(j), float(k), 1.0); t = min(max((gx * N[b, 0] + gy * N[b, 1] + gz * N[b, 2] - 0.75) / 0.2, 0.0), 1.0)
                o[i, j, k] = max(min(d[i, j, k] + fill * t, f), d[i, j, k] - keep); young[i, j, k] = t
    return o, young


@njit(parallel=True, cache=True, fastmath=True)
def seams(d, lo, h, own, size, tall, seed, bx, by, near):
    """How far (m) every cell near the surface lies from the closest joint of its block (the same power cells as _joint; 9 = not near the surface),
    and how much that joint lies like a bed (1) or stands like a wall joint (0); run = where along it the crack is open (-1..1, stretches of half a metre)."""
    o = np.full(d.shape, np.float32(9.0), np.float32); flat = np.zeros(d.shape, np.float32); run = np.zeros(d.shape, np.float32)
    for i in prange(d.shape[0]):
        for j in range(d.shape[1]):
            for k in range(d.shape[2]):
                if abs(d[i, j, k]) > near: continue
                x, y, z, c = lo[0] + i * h, lo[1] + j * h, lo[2] + k * h, own[i, j, k]; run[i, j, k] = vnoise(x * 1.7, y * 1.7, z * 1.7, seed + 40)
                x += 0.05 * vnoise(x * 3.1, y * 3.1, z * 3.1, seed + 7); y += 0.05 * vnoise(x * 3.1, y * 3.1, z * 3.1, seed + 8); z += 0.03 * vnoise(x * 3.1, y * 3.1, z * 3.1, seed + 9)   # a crack wanders
                yaw = _h(c, 1, 0, seed) * 6.283; dip = (0.05 + 0.13 * _h(c, 2, 0, seed)) if bx > 8 else 0.0; az = _h(c, 3, 0, seed) * 6.283; dx, dy = (dip * math.cos(az), dip * math.sin(az)) if bx > 8 else (-bx, -by)
                cy, sy = math.cos(yaw), math.sin(yaw); u, v, w = (x * cy + y * sy) / size, (-x * sy + y * cy) / size, (z + dx * x + dy * y) / tall
                iu, iv, iw = int(math.floor(u)), int(math.floor(v)), int(math.floor(w)); t = c * 131 + seed; g1 = g2 = 1e9; a1 = b1 = c1 = a2 = b2 = c2 = 0.0
                for p in range(iu - 1, iu + 2):
                    for q in range(iv - 1, iv + 2):
                        for r in range(iw - 1, iw + 2):
                            su, sv, sw = p + 0.12 + 0.76 * _h(p, q, r, t), q + 0.12 + 0.76 * _h(p, q, r, t + 1), r + 0.2 + 0.6 * _h(p, q, r, t + 2)
                            g = (u - su) ** 2 + (v - sv) ** 2 + (w - sw) ** 2 - 0.45 * _h(p, q, r, t + 3)
                            if g < g1: g2 = g1; a2 = a1; b2 = b1; c2 = c1; g1 = g; a1 = su; b1 = sv; c1 = sw
                            elif g < g2: g2 = g; a2 = su; b2 = sv; c2 = sw
                nn = math.sqrt(((a1 - a2) / size) ** 2 + ((b1 - b2) / size) ** 2 + ((c1 - c2) / tall) ** 2) + 1e-6; o[i, j, k] = (g2 - g1) / (2 * nn); flat[i, j, k] = abs(c1 - c2) / tall / nn
    return o, flat, run


@njit(parallel=True, cache=True, fastmath=True)
def pits(d, lo, h, bare, edge, sizes, seed):
    """Step 6c. How deep (0..1 of its own width) the sea has dissolved a cell near the surface: one round scoop per cell of each size where the stone is
    bare (0..1), most along edges, in runs a hand to an arm long. Fewer and smaller scoops as it closes, never shallow ghosts; scoops that meet share a sharp rib. Returns metres."""
    o = np.zeros(d.shape, np.float32)
    for i in prange(d.shape[0]):
        for j in range(d.shape[1]):
            for k in range(d.shape[2]):
                if abs(d[i, j, k]) > 0.12 or bare[i, j, k] < 0.05: continue
                x, y, z = lo[0] + i * h, lo[1] + j * h, lo[2] + k * h; t = bare[i, j, k] * min(max(0.12 + 0.75 * edge[i, j, k] + 0.9 * vnoise(x * 2.1, y * 2.1, z * 2.1, seed), 0.0), 1.0)
                if t < 0.05: continue
                x += 0.03 * vnoise(x * 6, y * 6, z * 6, seed + 1); y += 0.03 * vnoise(x * 6, y * 6, z * 6, seed + 2); z = 1.3 * z + 0.02 * vnoise(x * 6, y * 6, z * 6, seed + 3); m = 0.0
                for n in range(len(sizes)):
                    a = sizes[n]; u, v, w = x / a, y / a, z / a; iu, iv, iw = int(math.floor(u)), int(math.floor(v)), int(math.floor(w)); q0 = seed + 40 * n
                    for p in range(iu - 1, iu + 2):
                        for q in range(iv - 1, iv + 2):
                            for r in range(iw - 1, iw + 2):
                                grown = min((0.85 * t - _h(p, q, r, q0 + 13)) / 0.25, 1.0)
                                if grown <= 0.15: continue
                                R = (0.30 + 0.32 * _h(p, q, r, q0 + 14)) * math.sqrt(grown); e = ((u - p - _h(p, q, r, q0 + 10)) ** 2 + (v - q - _h(p, q, r, q0 + 11)) ** 2 + (w - r - _h(p, q, r, q0 + 12)) ** 2) / (R * R)
                                if e < 1: m = max(m, a * R * (1 - e))
                o[i, j, k] = m
    return o


def closed(o, reach=4):
    """An outline (radii, 10 degrees apart) with its narrow bays closed: what a disc of `reach` steps cannot enter is filled, then eased."""
    o = np.asarray(o, float); W = np.array([np.roll(o, k) for k in range(-reach, reach + 1)]).max(0); W = np.array([np.roll(W, k) for k in range(-reach, reach + 1)]).min(0); return np.maximum(o, 0.25 * np.roll(W, 1) + 0.5 * W + 0.25 * np.roll(W, -1))


def windows(d, h, wide):
    """A single joint block gone from the middle of a wall leaves a round-cornered hole, and one hole in a rock is an eye. The sea opens stone from
    its edges and along its beds, so a bay that is shut on both sides and narrower than `wide` (m) is filled, layer by layer: level notches stay (in
    a layer they are a face further in), and a square corner between masses stays (a disc of radius r leaves 0.41 r of it)."""
    from scipy import ndimage as nd
    r = wide / 2; c = np.full(d.shape, -1.0, np.float32)
    for k in range(d.shape[2]):
        s = d[:, :, k] > 0
        if s.any(): c[:, :, k] = nd.distance_transform_edt(nd.distance_transform_edt(~s) * h < r) * h - r
    f = np.clip(c - d, 0, None) * (d < 0) * (c > 0); q = max(1, int(round(0.10 / h))); w = np.clip((nd.maximum_filter(f, (2 * q + 1,) * 3) - 0.42 * r) / 0.07, 0, 1).astype(np.float32); w = G.blur(w, q)
    return G.redistance(d + w * np.maximum(np.clip(c, -1, 0.4) - d, 0), h, 0.4)


def cups(d, h, z0, scale=0.075, least=0.8, rounds=40):
    """What still reads as an eye is a cup: hollow along the wall and up the wall at once, seen at the width of a hand. A bed, a crack or a corner between
    masses is hollow one way only. So stone comes back at the speed of the smaller of the two hollow curvatures (1/m, above `least`), until no cup is left; everything else, scoops smaller than a hand too, stays.
    Worked out on every second cell (a hand is 3 of those) and laid on the fine stone as thickness."""
    full, fine = d, h; m = 2 if h < 0.035 else 1; d = d[::m, ::m, ::m]; h = h * m
    b = max(1, int(round(scale / h))); k0 = max(2, int(z0 / h)); s = d[:, :, k0:].copy(); n = np.array(s.shape)
    for it in range(rounds):
        g = G.blur(s, b); I = np.argwhere(np.abs(s) < 2.5 * h); I = I[(I > 1).all(1) & (I < n - 2).all(1)]; i, j, k = I.T; v = lambda a, c, e: g[i + a, j + c, k + e].astype(np.float64)
        q = np.stack([v(1, 0, 0) - v(-1, 0, 0), v(0, 1, 0) - v(0, -1, 0), v(0, 0, 1) - v(0, 0, -1)], 1) / (2 * h); L = np.linalg.norm(q, axis=1) + 1e-6; q /= L[:, None]; c = v(0, 0, 0); M = np.zeros((len(I), 3, 3))
        for a, e in enumerate(((1, 0, 0), (0, 1, 0), (0, 0, 1))): M[:, a, a] = (v(*e) + v(*[-t for t in e]) - 2 * c) / h ** 2
        for a, e, t in ((0, 1, ((1, 1, 0), (1, -1, 0))), (0, 2, ((1, 0, 1), (1, 0, -1))), (1, 2, ((0, 1, 1), (0, 1, -1)))): M[:, a, e] = M[:, e, a] = (v(*t[0]) + v(*[-u for u in t[0]]) - v(*t[1]) - v(*[-u for u in t[1]])) / (4 * h * h)
        P = np.eye(3) - q[:, :, None] * q[:, None, :]; T = P @ M @ P; tr = np.trace(T, axis1=1, axis2=2); fro = (T * T).sum((1, 2)); low = tr / 2 - np.sqrt(np.maximum(fro / 2 - tr ** 2 / 4, 0)); w = np.clip(low / L - least, 0, 12)
        if (w > 0.4).mean() < 1e-4: break
        f = np.zeros(s.shape, np.float32); f[i, j, k] = 0.0016 * w; s = s + G.blur(f, 1)
        if it % 8 == 7: s = G.redistance(s, h, 0.4)
    r = np.clip((np.arange(s.shape[2]) - 2) / 4.0, 0, 1).astype(np.float32); t = np.zeros(d.shape, np.float32); t[:, :, k0:] = np.maximum(s - d[:, :, k0:], 0) * (np.abs(d[:, :, k0:]) < 0.35) * r
    for ax in range(3 if m == 2 else 0):   # back to the fine cells, linear between the coarse ones
        n = full.shape[ax]; i = np.arange(n) // 2; j = np.minimum(i + 1, t.shape[ax] - 1); odd = np.arange(n) % 2 == 1; c = np.take(t, i, ax); e = np.take(t, j, ax); sh = [1, 1, 1]; sh[ax] = n
        t = np.where(odd.reshape(sh), (c + e) * 0.5, c).astype(np.float32)
    return G.redistance(full + t, fine, 0.4)


def blocks_off(d, lo, h, own, A, j, seed, dip=None, tops=False):
    """Step 4b. Where rock has been lost (A, m) the face left behind is made of the joint blocks' own plain faces: inside one block the surface
    is one plane, the best plane through the worn face there, a little proud or short of its neighbours. A block takes at most `keep` from
    the worn form and adds next to nothing, so nothing is left standing as a rib or fin. Grown tops keep their grown face.
    bite: the share of steep, unattacked blocks that have come away too. Such a block needs room to fall: its foot lies open (an overhang, or a block
    already gone), and it breaks away wider toward that foot, so the scar is a scoop that runs out over an edge, never a stamp in the middle of a face.
    tops: the same on up-facing rock instead: swell planes the grown crown into a few broad, barely tilted faces."""
    keep = j.get('keep', 0.09); lab = _label(d, lo, h, own, j.get('size', 0.62), j.get('tall', 0.36), keep + 2.5 * h, seed, *(dip if dip is not None else (9.0, 9.0))); u, lab = np.unique(lab, return_inverse=True); lab = lab.reshape(d.shape).astype(np.int64) - (1 if u[0] == 0 else 0)
    big = G.blur(d, max(1, int(round(0.05 / h)))); I = np.argwhere((np.abs(big) < 0.6 * h) & (lab >= 0)); I = I[(I > 1).all(1) & (I < np.array(d.shape) - 2).all(1)]; b = lab[I[:, 0], I[:, 1], I[:, 2]]; m = len(u); P = I * h + lo
    g = np.stack([big[I[:, 0] - q, I[:, 1] - w, I[:, 2] - e] - big[I[:, 0] + q, I[:, 1] + w, I[:, 2] + e] for q, w, e in ((1, 0, 0), (0, 1, 0), (0, 0, 1))], 1); g /= np.linalg.norm(g, axis=1, keepdims=True) + 1e-9
    P = P + g * big[I[:, 0], I[:, 1], I[:, 2]][:, None]; a = A[I[:, 0], I[:, 1], I[:, 2]]; mine = g[:, 2] > 0.70 if tops else g[:, 2] < 0.75; w = mine.astype(float); tot = lambda v: np.stack([np.bincount(b, v[:, q] * w, m) for q in range(v.shape[1])], 1)
    for it in range(3):   # the face most of the block shows, then only the cells that belong to it
        k = np.maximum(np.bincount(b, w, m), 1e-9)[:, None]; N = tot(g) / k; N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9; C = tot(P) / k; w = ((g * N[b]).sum(1) > 0.72) * mine * 1.0
    k = np.maximum(np.bincount(b, w, m), 1e-9); C = tot(P) / k[:, None]; Q = P - C[b]; S = np.zeros((m, 3, 3))
    for q in range(3):
        for e in range(3): S[:, q, e] = np.bincount(b, Q[:, q] * Q[:, e] * w, m) / k
    M = np.linalg.eigh(S)[1][:, :, 0]; M *= np.sign((M * N).sum(1, keepdims=True)); ok = (M * N).sum(1) > 0.9; N = np.where(ok[:, None], M, N)
    rng = np.random.default_rng(seed); r = rng.uniform(-1, 1, (m, 5)); attack = np.bincount(b, a * w, m) / k; face = k * h * h; bitten = (attack < j.get('from', 0.05)) & (np.abs(N[:, 2]) < 0.55) & (r[:, 0] * 0.5 + 0.5 < j.get('bite', 0.1))
    st = j.get('step', 0.03); up = np.array([0, 0, 1.0]) - N * N[:, 2:3]; up /= np.linalg.norm(up, axis=1, keepdims=True) + 1e-9; rise = 1.6 * np.sqrt(np.bincount(b, (Q * up[b]).sum(1) ** 2 * w, m) / k)[:, None]   # uphill along the face, and half its length
    if tops: on = (face > j.get('least', 0.03)) & (N[:, 2] > 0.88) & (r[:, 0] * 0.5 + 0.5 < j['plane']); C = C + up * rise; N = N - np.clip(0.07 + 0.04 * r[:, 1:2], 0, 0.025 / np.maximum(rise, 0.05)) * up + 0.03 * r[:, 2:5]
    else:
        bitten &= np.bincount(b, (g[:, 2] < -0.3) | (a >= 2 * j.get('from', 0.05)), m) / np.maximum(np.bincount(b, minlength=m), 1) > 0.05; q = bitten[:, None]
        C = np.where(q, C + up * rise, C - N * st * r[:, 1:2]); N = np.where(q, N - np.clip(0.24 + 0.08 * r[:, 1:2], 0, 0.05 / np.maximum(rise, 0.05)) * up, N) + 0.08 * r[:, 2:5] * np.where(q, 0.4, 1)
        on = ((attack >= j.get('from', 0.05)) | bitten) & (face > j.get('least', 0.03))
    N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
    o, young = _cut(d, big, lab, C, N, on, lo, h, keep, j.get('fill', 0.02), seed + 40); return o, young, int(on.sum())


def lobes(rng, R, n, squat):
    """A colony's lobes: the founder polyp's dome and its daughters round it (none is a sphere on a grid: directions repel each other)."""
    L = [(0, 0, 0, R * 0.80)]; D = []
    for _ in range(n):
        best = max((rng.normal(size=3) for _ in range(14)), key=lambda v: min([np.linalg.norm(v / np.linalg.norm(v) - d) for d in D] or [1]) + (0.4 if v[2] > -0.2 * np.linalg.norm(v) else 0))
        d = best / np.linalg.norm(best); d[2] = abs(d[2]) * 0.8; d /= np.linalg.norm(d); D.append(d)
        r = R * rng.uniform(0.40, 0.60); q = d * (R * rng.uniform(0.96, 1.08) - r); L.append((q[0], q[1], q[2] * squat, r))
    return L


def scaled(rec, f):
    """The same record with every place and size of the rock times f (the lengths of the processes, joints, wear, warp, stay as they are)."""
    r = json.loads(json.dumps(rec)); r['outline'] = [q * f for q in r['outline']]; r['top'] *= f
    for e in r['seats'] + r['masses'] + r.get('notches', []) + r.get('breaks', []) + [r['undercut']]:
        for k in ('at', 'to', 'z', 'r', 'stand', 'rim', 'dish', 'depth', 'half', 'sink', 'sill'):
            if k in e: e[k] = [q * f for q in e[k]] if isinstance(e[k], list) else e[k] * f
    return r


def grow(rec, seed, h=0.02, log=print):
    f = rec.get('grown_at')   # a knee-high rock is a small bommie, not a piece of a big one: it is grown f times its size and set down at its own
    if f:
        g = grow(dict(scaled(rec, f), grown_at=None, times=f), seed, h * f, log); return dict(g, d=g['d'] / f, lo=g['lo'] / f, h=g['h'] / f, **{'cols': g['cols']})
    t0 = time.time(); rng = np.random.default_rng(seed); th = np.radians(np.arange(0, 360, 10)); foot = np.array(rec['outline'])
    def edge(x, y): return np.interp(math.atan2(y, x) % (2 * math.pi), np.r_[th, 2 * math.pi], np.r_[foot, foot[0]])
    seats = [dict(s) for s in rec['seats']]; H = rec['top']; cols = []; lob = []; clone = []; gen = []
    bed = rec.get('dip'); dip = [float(q) for q in (bed or (0, 0))]   # the head's beds (each a pause in growth) all lie at one gentle tilt: tops, shelves and joints follow them
    def add(x, y, z, R, stand, g, ku=1.0, kd=0.75, cl=None, n=4, rim=None, dish=None, tilt=0.05):
        a = rng.uniform(0, 2 * math.pi); t = rng.uniform(0.3, 1) * tilt
        tx, ty = (dip[0] + 0.3 * t * math.cos(a), dip[1] + 0.3 * t * math.sin(a)) if bed and g >= 0 else (t * math.cos(a), t * math.sin(a))
        cols.append([x, y, z, ku, kd, stand + (dip[0] * x + dip[1] * y if bed and g == 0 else 0), tx, ty, rim if rim is not None else min(0.26 * R, 0.17), dish if dish is not None else 0.05 * R, R, g])
        L = [(x + p, y + q, z + r, s) for p, q, r, s in lobes(rng, R, n, ku)][:MAXL]; lob.append(L + [(0, 0, 0, 0)] * (MAXL - len(L))); clone.append(len(cols) if cl is None else cl); gen.append(g)
        return len(cols) - 1
    # 1. founders. The record's masses (the authored layout: which mass stands where, how high) or, without them, one per group of seats
    later = []
    def found(m):
        x, y = m['at']; R = m['r']; e = edge(x, y); d = math.hypot(x, y)
        if d + R > e + 0.02:   # the footprint is the lane and the neighbours' ground: a colony that would cross it grew less that way
            k = max(0.0, (e - R) / max(d, 1e-6)); x, y = x * k, y * k
            if k == 0: R = e
        z = m.get('z', max(0.0, m['stand'] - 0.95 * R))
        if m.get('gen', 0) == 1:   # a recruit sits on the dead shoulder it settled on, wherever that is now
            later.append((m, x, y, R)); return
        add(x, y, z, R, m['stand'], m.get('gen', 0), ku=m.get('ku', 1.0), kd=m.get('kd', 0.8), cl=m.get('clone'), n=m.get('n', 4), rim=m.get('rim'), dish=m.get('dish'), tilt=m.get('tilt', 0.05))
    for m in rec['masses']:
        if not m.get('late'): found(m)
    # the foot: low dead framework, wider here, narrower there, gone under the sand at its edge
    sand = rec.get('sand', 0.0)   # where the sand really lies round this rock (m, 0 = the piece's own zero): the foot goes under there, not above it
    nb = rec.get('foot_n', 9); a0 = rng.uniform(0, 2 * math.pi)
    for i in range(nb):
        a = a0 + 2 * math.pi * (i + rng.uniform(-0.3, 0.3)) / nb; R = rng.uniform(0.42, 0.75) * min(1, foot.mean() / 1.6); e = edge(math.cos(a), math.sin(a)); r = max(e - R * rng.uniform(0.85, 1.15), 0.0)
        add(r * math.cos(a), r * math.sin(a), rng.uniform(-0.34, -0.12) + sand, R, rng.uniform(0.02, 0.24) + sand, -1, ku=0.8, kd=0.9, cl=-1, n=3, rim=0.12, tilt=0.12)
    add(0, 0, -0.35 + sand, foot.min() * 0.8, 0.2 + sand, -1, ku=0.8, kd=0.9, cl=-1, n=3, rim=0.15)
    times = rec.get('times', 1.0); lo = np.array([-foot.max() - 0.25, -foot.max() - 0.25, -0.5 if times == 1 else -0.4 * times]); n = np.ceil((np.array([foot.max() + 0.25, foot.max() + 0.25, H + 0.35]) - lo) / h).astype(np.int64)
    def field():
        return fronts(lo, h, n, np.array(cols, float), np.array(lob, float), np.array([sum(1 for l in L if l[3] > 0) for L in lob]), np.array(clone), seed, rec.get('warp', 0.07), rec.get('uneven', 0.05), rec.get('knoll', 0.0))
    F, O = field()
    def top_of(F, x, y):
        i, j = int(round((x - lo[0]) / h)), int(round((y - lo[1]) / h)); q = np.nonzero(F[i, j] > 0)[0]
        return lo[2] + q[-1] * h if len(q) else -9
    # 3. recruits: later, smaller, on dead shoulders; each takes the best free place (high light, near a rim, away from seats and each other)
    for m, x, y, R in later:
        zt = min(top_of(F, x + R * 0.5 * math.cos(a), y + R * 0.5 * math.sin(a)) for a in np.arange(6) * math.pi / 3); z = zt - 0.15 * R
        add(x, y, z, R, m['stand'], 1, ku=m.get('ku', max(0.5, (m['stand'] - z) / R)), kd=3.0, cl=m.get('clone'), n=m.get('n', 4), rim=m.get('rim'), tilt=m.get('tilt', 0.08))
    if later: F, O = field()
    # a coral stands where a colony's top was: a seat with no top under it had a colony of its own, a clone of its neighbour
    sit = 0
    for s in seats:
        x, y = s['at']; e = edge(x, y) - math.hypot(x, y); r = max(0.05, min(s.get('r', 0.2 * times), 0.2 * times, e - 0.04)); zt = np.array([top_of(F, x + r * math.cos(a), y + r * math.sin(a)) for a in np.arange(8) * math.pi / 4])
        if np.median(zt) > s['z'] + 0.08 or (abs(np.median(zt) - s['z']) < 0.08 and np.ptp(zt) < 0.14): continue
        c = min((q for q in range(len(cols)) if gen[q] == 0), key=lambda q: math.hypot(cols[q][0] - x, cols[q][1] - y) - cols[q][10]); Q = min(0.52, max(r + 0.22, 0.75 * s['z'] + 0.16))
        k = min(0.0, 0.5 * (e - Q)) / max(math.hypot(x, y), 1e-6)   # a broad low dome, not a post: it leans on the head, and the lane cuts its outer side
        zc = min(s['z'] - 0.62 * Q, 0.05); add(x * (1 + k), y * (1 + k), zc, Q / 0.8, s['z'] + 0.02, 0, ku=max(1.0, 1.15 * (s['z'] + 0.02 - zc) / (Q / 0.8)), kd=2.0, cl=clone[c], n=2, rim=0.10, dish=0.0, tilt=0.03); sit += 1
    late = [m for m in rec['masses'] if m.get('late')]   # masses added to a rock people already know: they come last, so every other part keeps its shape
    for m in late: found(m)
    if sit or late: F, O = field()
    # the footprint is the lane's: the current keeps it clear above the sand
    zz = lo[2] + np.arange(n[2]) * h; low = np.clip((zz - sand - 0.12) / 0.26, 0, 1); low = (low * low * (3 - 2 * low)).astype(np.float32)   # 0 in the reach of the moving sand, 1 above it
    gx, gy = np.meshgrid(lo[0] + np.arange(n[0]) * h, lo[1] + np.arange(n[1]) * h, indexing='ij'); E = np.interp(np.arctan2(gy, gx) % (2 * math.pi), np.r_[th, 2 * math.pi], np.r_[foot, foot[0]]) - np.hypot(gx, gy) + 0.015
    E = E[:, :, None]
    if rec.get('bay'):   # a narrow bay in the outline belongs to what stands on the sand there; higher up the rock closes over it, else the bay is a slot cut straight up the wall
        t = np.clip((zz - sand - 0.20) / 0.45, 0, 1); hi = np.interp(np.arctan2(gy, gx) % (2 * math.pi), np.r_[th, 2 * math.pi], np.r_[closed(foot), closed(foot)[0]]) - np.hypot(gx, gy) + 0.015; E = (E + (hi[:, :, None] - E) * (t * t * (3 - 2 * t))[None, None, :]).astype(np.float32)
    held = np.zeros(F.shape, np.float32)   # 1 where a coral's own foot covers the rock: nothing wears it there
    for s in seats: held = np.maximum(held, np.clip(2 - np.hypot(gx - s['at'][0], gy - s['at'][1]) / (s.get('r', 0.2 * times) + 0.04), 0, 1)[:, :, None] * np.clip((zz - s['z'] + 0.09) / 0.08, 0, 1)[None, None, :])
    kl = 0.10 + 0.16 * (1 - low)[None, None, :] * (1 - held)
    def lane(F, k=None): k = kl if k is None else k; m = np.maximum(k - np.abs(F - E), 0) / k; return np.where(zz[None, None, :] > -0.1 + sand, np.minimum(F, E) - m * m * k * 0.25, F).astype(np.float32)
    F = lane(F)
    d = G.redistance(F, h, 0.4); log('fronts %.1f s, %d colonies' % (time.time() - t0, len(cols)))
    # 4. the undercut and the shaded undersides, paid in blocks
    u = rec['undercut']; j = rec.get('joints', {})
    foot_close = G.redistance(d + 0.16, h, 0.4) - 0.16; zz = lo[2] + np.arange(n[2]) * h; d = np.maximum(d, foot_close - np.maximum(0, zz - 0.05 - sand)[None, None, :] * 1.6)   # sand and rubble bind the foot: no gaps between its parts
    full = (d > 0).astype(np.float32); body = np.minimum(G.blur(full, max(1, int(round(0.12 / h)))), 0.22 + 0.2 * np.clip((G.blur(full, max(1, int(round(0.30 / h)))) - 0.24) / 0.12, 0, 1)).astype(np.float32);   # a knob no wider than an arm is not hollowed on all sides at once: it would stand on a neck, and necks break
    soft = G.blur(d, max(1, int(round(0.06 / h))))
    # one stand of the sea cuts deep; a short stand ("notches") leaves a shallow line of shade under a low ledge
    loss = np.max([notch(d, soft, body, lo, h, v['z'], v['depth'], math.radians(v['az']), seed + 11 + 7 * q, 0.03, v.get('sill', 0.16), *dip, v.get('back', 0.25)) for q, v in enumerate([u] + rec.get('notches', []))], 0)
    # a living coral shields the rock it stands on: under each seat the bed itself is still there (the bed only: the sea still works below it, and over the coral it must, or a post is left standing on its shoulder)
    shield = np.zeros(d.shape, np.float32)
    for s in seats: shield = np.maximum(shield, np.clip(1.6 - np.hypot(gx - s['at'][0], gy - s['at'][1]) / (s.get('r', 0.2 * times) + 0.06), 0, 1)[:, :, None] * np.clip((zz - s['z'] + 0.17) / 0.06, 0, 1)[None, None, :] * np.clip((s['z'] + 0.06 - zz) / 0.04, 0, 1)[None, None, :])
    for v in rec.get('gates', []):   # the lintel is the bed that lasted: the stand of the sea did not cut through it, or there would be no arch
        x, y = gx - v['at'][0], gy - v['at'][1]; a = math.radians(v['az']); q = np.clip(1.6 - np.abs(x * math.cos(a) + y * math.sin(a)) / (0.8 * v['w']), 0, 1) * (np.abs(-x * math.sin(a) + y * math.cos(a)) < v.get('reach', 2.0))
        loss = loss * (1 - 0.9 * q[:, :, None] * np.clip((zz - v['z'][1] + 0.25) / 0.2, 0, 1)[None, None, :]).astype(np.float32)
    loss = loss * (1 - shield)
    ang = np.arctan2(*np.meshgrid(lo[1] + np.arange(n[1]) * h, lo[0] + np.arange(n[0]) * h)); open_ = 0.35 + 0.65 * (0.5 + 0.5 * np.cos(ang - math.radians(u['az']))) ** 2
    pack = np.clip((zz - 0.35) / 0.2, 0.12, 1)[None, None, :].astype(np.float32)   # near the sand scour packs the hollows again: undersides open only higher up
    d = G.redistance(d - loss, h, 0.4); lost = loss.astype(np.float32)
    for q, v in enumerate(rec.get('gates', [])):   # a fin with a soft heart: the sea opens it from both sides, and its joints finish the walls
        t = gate(lo, h, n, np.array(v['at'], float), math.radians(v['az']), v['w'], v['z'][0], v['z'][1], v.get('lop', 0.0), v.get('reach', 2.0), np.array(v.get('fused') or [[99, 99, 0, 0.1]], float), seed + 51 + q)
        lost = np.maximum(lost, np.clip(0.3 + t, 0, 0.3)); d = G.redistance(np.minimum(d, -t), h, 0.4)
    for q in range(3):
        l = (1 - shield) * rec.get('hollow', 0.05) * np.clip(shade_under(d, h, 0.7) - 0.15, 0, 1) * open_[:, :, None].astype(np.float32) * np.clip((body - 0.22) / 0.2, 0, 1) * pack; lost += 2 * l * (np.abs(d) < 0.1); d = G.redistance(d - l, h, 0.4)
    whole = d; d, fresh, nb = blocks_off(d, lo, h, (np.array(clone)[O] if bed else O).astype(np.int64), G.blur(lost, max(1, int(round(0.04 / h)))), j, seed + 21, dip if bed else None); keep = np.maximum(shield, 1 - low[None, None, :]); d = d * (1 - keep) + whole * keep; log('%d blocks gone' % nb)
    if j.get('plane', 0): t = blocks_off(d, lo, h, np.zeros(O.shape, np.int64), G.blur(lost, 1), dict(j, size=j.get('swell', 0.55), tall=0.5, keep=0.035, fill=0.02), seed + 27, None, True)[0]; d = d * keep + t * (1 - keep)
    for q in range(3): e = np.pad(d, [(1, 1) if q == w else (0, 0) for w in range(3)], 'edge'); d = (0.25 * np.take(e, range(0, d.shape[q]), q) + 0.5 * d + 0.25 * np.take(e, range(2, d.shape[q] + 2), q)).astype(np.float32)
    d = G.redistance(one_body(d, h), h, 0.4)   # a joint is a line, not a row of cells: under one cell of smoothing takes the stitches out of the steps
    if rec.get('whole'): d = np.where(shield > 0.2, d, windows(d, h, rec['whole'])).astype(np.float32); d = G.redistance(d, h, 0.4)
    log('undercut %.1f s' % (time.time() - t0))
    # 5. break
    young = np.zeros(F.shape, np.float32); blocks = []
    for b in rec.get('breaks', []):
        a = math.radians(b['az']); zt, zb = b['z']; nrm = np.array([math.cos(a + b.get('yaw', 0.2)), math.sin(a + b.get('yaw', 0.2)), b.get('lean', 0.15)]); nrm /= np.linalg.norm(nrm)
        # outermost rock of this rim along az
        r = np.arange(0, foot.max() + 0.2, h); mid = int(((zt + zb) / 2 - lo[2]) / h); prof = np.array([d[int((q * math.cos(a) - lo[0]) / h), int((q * math.sin(a) - lo[1]) / h), mid] for q in r]); q = np.nonzero(prof > 0)[0]
        if not len(q): continue
        p0 = np.array([math.cos(a), math.sin(a), 0]) * (r[q[-1]] - b['depth']) + np.array([0, 0, (zt + zb) / 2])
        wob = np.zeros((n[0], n[1], n[2]), np.float32); _plane(wob, lo, h, p0, nrm, b['half'], seed + 31, a)
        band = (zz > zb - 0.02) & (zz < zt + 0.25)
        cut = np.where(band[None, None, :], wob, -1.0).astype(np.float32)   # > 0 = the broken-off side
        chunk = np.minimum(d, cut); d2 = np.minimum(d, -cut)
        near = np.abs(cut) < 0.05; young = np.maximum(young, np.where(near & (d > -0.05), 1.0, 0.0)).astype(np.float32); d = d2
        blocks.append((chunk, p0, b))
    for chunk, p0, b in blocks:   # the same rock, turned and dropped at the foot, sunk in
        idx = np.argwhere(chunk > 0)
        if len(idx) < 200: continue
        c = idx.mean(0) * h + lo; R = _rot(np.array(b.get('turn', [0.5, 0.3, 0.8]))); s = np.array(b['to'] + [0.0]); V = (idx * h + lo - c) @ R.T; s[2] = -V[:, 2].min() - b.get('sink', 0.12)
        g = _place(chunk, lo, h, c, R, s); d = np.maximum(d, g); young = np.maximum(young, np.where(np.abs(g) < 0.05, 0.6, 0)).astype(np.float32)
        log('block %.2f m3 at %s' % (len(idx) * h ** 3, b['to']))
    d = G.redistance(lane(d, 0.03), h, 0.4)
    # 6. wear
    sh = shade_under(d, h, 0.7); young = G.blur(young, 2); rate = (h * h / 7) * np.clip(1.0 - 0.75 * sh, 0.1, 1) * np.clip(1 - 0.9 * young, 0.08, 1)
    # wear is a length: the radius an exposed edge has rounded to (m). Diffusion over t steps of h*h/7 reaches sqrt(2 t / 7) cells.
    st = lambda m: max(1, int(round(3.5 * (m / h) ** 2)))
    d = G.wear(d.astype(np.float32), rate.astype(np.float32), h, st(rec.get('wear_m', 0.045)), True); d = G.wear(d, rate.astype(np.float32), h, st(rec.get('fill_m', 0.008)), False)
    d = G.wear(d, (h * h / 7) * (1 - low)[None, None, :] * (1 - held), h, st(rec.get('scour_m', 0.07)), False)   # the moving sand: the foot swells out of it in broad worn forms
    d = G.redistance(lane(d, 0.03), h, 0.4); log('wear %.1f s' % (time.time() - t0))   # wear fills a narrow bay of the outline too: the lane keeps it open
    # 6b. joints open where the rock over them pulls and borers work: under ledges and low on the walls, each for half a metre or so, then shut again
    crack = np.zeros(d.shape, np.float32); v = rec.get('cracks')
    if v:
        e, flat, run = seams(d, lo, h, (np.array(clone)[O] if bed else O).astype(np.int64), j.get('size', 0.62), j.get('tall', 0.36), seed + 21, *(dip if bed else (9.0, 9.0)), 0.12)
        m = np.clip((shade_under(d, h, 0.7) - v.get('from', 0.28)) / 0.3, 0, 1) * np.clip(2.6 * run - 0.1, 0, 1) * np.clip((zz - sand - 0.04) / 0.1, 0, 1)[None, None, :] * (1 - np.clip(shield, 0, 1)); m = G.blur(m.astype(np.float32), max(1, int(round(0.04 / h)))) * np.clip((flat - 0.35) / 0.4, 0, 1)   # beds are the weak planes; an upright joint that gapes too closes a frame round each block
        crack = (m * np.exp(-(e / (v['wide'] * (0.5 + 0.5 * m) + 0.3 * h)) ** 2)).astype(np.float32); d = G.redistance(d - v['deep'] * crack, h, 0.4); log('cracks %.1f s' % (time.time() - t0))
    # 6c. the sea dissolves the stone where it is bare and lit from the side: along the ledges' edges and down the walls below them, in runs. Tops are grazed and grown over, deep hollows are still
    v = rec.get('pits')
    if v:
        soft = G.blur(G.blur(d, max(1, int(round(0.09 / h)))), max(1, int(round(0.05 / h)))); edge = np.clip(-soft / 0.035, 0, 1); gz = np.gradient(G.blur(d, 2), h, axis=2); up = np.clip(-gz, -1, 1)
        bare = np.clip((0.80 - up) / 0.25, 0, 1) * np.clip((shade_under(d, h, 0.7) - 0.75) / -0.25, 0, 1) * np.clip((0.75 - shield) / 0.3, 0, 1) * np.clip((zz - sand - 0.02) / 0.15, 0, 1)[None, None, :]
        H = pits(d, lo, h, bare.astype(np.float32), edge.astype(np.float32), np.array(v.get('sizes', [0.30, 0.17, 0.10])), seed + 300); d = G.redistance(d - v['deep'] * H, h, 0.4); log('pits %.1f s: %.0f %% of the skin' % (time.time() - t0, 100 * (H[np.abs(d) < h] > 0.01).mean()))
    # 7. small life and small loss, gathered where each of them really happens
    d, small = gather(d, lo, h, rec, rng, seed); log('small %.1f s: %s' % (time.time() - t0, small))
    d = G.wear(d, np.full(d.shape, h * h / 7, np.float32), h, st(0.012), True); d = G.redistance(d, h, 0.4)
    lip = 0.5 * rec.get('lip', 0.06); thin = G.redistance(d - lip, h, 0.4) + lip; d = G.redistance(one_body(np.minimum(d, thin + 0.012), h), h, 0.4); d[:, :, 0] = -h   # skins and splinters thinner than `lip` do not last a season
    # a wing too thin for its reach snaps off (Unreal-era arch rule, islets.js minThick): what a ball of half `snap` cannot enter goes, down to 4 cm from what it can; ordinary edges lose less than that and stay crisp
    ball = 0.5 * rec.get('snap', 0); stout = G.redistance(np.minimum(d, G.redistance(d - ball, h, 0.5) + ball + 0.04), h, 0.4); held3 = np.clip(shield * 2, 0, 1); d = np.where(held3 > 0.5, d, stout).astype(np.float32); d = G.redistance(one_body(d, h), h, 0.4); d[:, :, 0] = -h
    if rec.get('whole'): d = cups(d, h, sand + 0.1 - lo[2]); d[:, :, 0] = -h
    for x, y, z, r in rec.get('fills', []):   # a boulder grown fast in an alcove, flush with the wall round it: where one shaded corner alone would still look back at you
        g = [np.arange(d.shape[k]) * h + lo[k] - c for k, c in enumerate((x, y, z))]; w = [slice(*np.flatnonzero(np.abs(q) < r + 0.4)[[0, -1]] + [0, 1]) for q in g]; g = [q[t] for q, t in zip(g, w)]
        b = (r - np.sqrt(g[0][:, None, None] ** 2 + g[1][None, :, None] ** 2 + g[2][None, None, :] ** 2)).astype(np.float32); w = tuple(w); m = np.maximum(0.1 - np.abs(b - d[w]), 0) / 0.1; d[w] = np.maximum(d[w], b) + m * m * 0.025
        e = G.redistance(d[w], h, 0.4); t = tuple(slice(4, -4) for _ in w); d[w][t] = e[t]
    d, crack = mend(d, crack, lo, h, rec.get('mend', []))
    return dict(d=d, lo=lo, h=h, owner=O, young=young, crack=crack, cols=np.array(cols), clone=np.array(clone))


def mend(d, crack, lo, h, rows):
    """Where chance has put a face in a wall (a level crease under two hollows): in a ball (x, y, z, r) every hollow narrower than twice `reach` has
    grown shut, fading out over the ball's outer third. The wall keeps its line; nothing outside the ball moves."""
    for x, y, z, r, reach in rows:
        g = [np.arange(d.shape[k]) * h + lo[k] - c for k, c in enumerate((x, y, z))]; w = tuple(slice(*(np.flatnonzero(np.abs(q) < r + reach + 0.3)[[0, -1]] + [0, 1])) for q in g); g = [q[t] for q, t in zip(g, w)]; o = d[w]; far = reach + 0.3
        c = G.redistance(G.redistance(o, h, far) + reach, h, far) - reach; q = np.sqrt(g[0][:, None, None] ** 2 + g[1][None, :, None] ** 2 + g[2][None, None, :] ** 2) / r; f = np.clip((1 - q) / 0.35, 0, 1); f = (f * f * (3 - 2 * f)).astype(np.float32)
        d[w] = np.where(q < 1, G.redistance((o + f * np.clip(c - o, 0, 0.4)).astype(np.float32), h, 0.4), o); crack[w] *= 1 - f
    return d, crack


def one_body(d, h):
    """What is no longer joined to the head has fallen and gone."""
    from scipy import ndimage
    l, n = ndimage.label(d > 0)
    if n < 2: return d
    c = np.bincount(l.ravel()); c[0] = 0; return np.where((l > 0) & (l != c.argmax()), -h, d).astype(np.float32)


def surface(d, lo, h):
    """Cells the surface passes through: positions on the surface, outward normals, convexity (1/m, at 6 cm), rock overhead (0..1)."""
    s = (np.abs(d) < 0.5 * h); s[:2] = s[-2:] = False; s[:, :2] = s[:, -2:] = False; s[:, :, :2] = s[:, :, -2:] = False
    I = np.argwhere(s); b = G.blur(d, max(1, int(round(0.03 / h)))); g = np.stack([b[I[:, 0] + a, I[:, 1] + c, I[:, 2] + e] - b[I[:, 0] - a, I[:, 1] - c, I[:, 2] - e] for a, c, e in ((1, 0, 0), (0, 1, 0), (0, 0, 1))], 1)
    N = -g / (np.linalg.norm(g, axis=1, keepdims=True) + 1e-9); m = max(1, int(round(0.06 / h))); lap = sum(b[np.clip(I[:, 0] + a * m, 0, d.shape[0] - 1), np.clip(I[:, 1] + c * m, 0, d.shape[1] - 1), np.clip(I[:, 2] + e * m, 0, d.shape[2] - 1)] for a, c, e in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))) - 6 * b[I[:, 0], I[:, 1], I[:, 2]]
    P = I * h + lo + N * d[I[:, 0], I[:, 1], I[:, 2]][:, None]
    return P, N, -lap / (m * h) ** 2, shade_under(d, h, 0.7)[I[:, 0], I[:, 1], I[:, 2]]


def families(P, w, rng, n_fam, n_each, spread, apart):
    """Settlers come where it suits them (w) and close to where others already are: n_fam places, then n_each round each."""
    out = []; w = np.clip(w, 0, None)
    if w.sum() <= 0: return out
    for f in range(n_fam):
        q = w * (np.min([np.linalg.norm(P - P[o[0]], axis=1) for o in out], 0) > apart if out else 1)
        if q.sum() <= 0: break
        c = rng.choice(len(P), p=q / q.sum()); fam = [c]
        for k in range(n_each[0] + rng.integers(0, n_each[1] - n_each[0] + 1) - 1):
            r = np.linalg.norm(P - P[c], axis=1); near = np.min([np.linalg.norm(P - P[o], axis=1) for o in fam], 0); q = w * np.exp(-(r / spread) ** 2) * (near > 0.38 * spread)
            if q.sum() <= 0: break
            fam.append(rng.choice(len(P), p=q / q.sum()))
        out.append(fam)
    return out


def gather(d, lo, h, rec, rng, seed):
    S = rec.get('small', {}); P, N, cv, sh = surface(d, lo, h); up = N[:, 2]; low = P[:, 2] > 0.12
    clear = np.min([np.hypot(P[:, 0] - s['at'][0], P[:, 1] - s['at'][1]) - s.get('r', 0.22) for s in rec['seats']] or [np.ones(len(P))], 0)
    spall, bore, juv = [], [], []
    for fam in families(P, np.clip(cv - 6, 0, 12) * low * (up > -0.3) * (up < 0.85) * (sh < 0.35), rng, *S.get('spalls', [4, [3, 5]]), 0.22, 0.6):
        for k, i in enumerate(fam): spall.append([*P[i], *(N[i] + rng.normal(size=3) * 0.22), rng.uniform(0.018, 0.04) * (1 if k else 1.5)])
    for fam in families(P, np.clip(sh - 0.25, 0, 1) * low * (up < 0.35), rng, *S.get('bores', [4, [4, 7]]), 0.20, 0.5):
        for k, i in enumerate(fam): r = [0.065, 0.045, 0.045, 0.03][min(k, 3)] * rng.uniform(0.85, 1.15); bore.append([*(P[i] + N[i] * 0.45 * r), r])
    for fam in families(P, np.clip(cv - 1, 0, 6) * low * (up > 0.45) * (sh < 0.1) * (clear > 0.1), rng, *S.get('juveniles', [3, [3, 5]]), 0.20, 0.7):
        for k, i in enumerate(fam): r = [0.105, 0.065, 0.065, 0.035][min(k, 3)] * rng.uniform(0.9, 1.1); juv.append([*(P[i] - N[i] * 0.25 * r), r, rng.uniform(0.75, 1.1)])
    _small(d, lo, h, np.array(spall or np.zeros((0, 7))), np.array(bore or np.zeros((0, 4))), np.array(juv or np.zeros((0, 5))), seed)
    return d, {'spalls': len(spall), 'bores': len(bore), 'juveniles': len(juv)}


@njit(parallel=True, cache=True, fastmath=True)
def _small(d, lo, h, spall, bore, juv, seed):
    for i in prange(d.shape[0]):
        for j in range(d.shape[1]):
            for k in range(d.shape[2]):
                if abs(d[i, j, k]) > 0.2: continue
                x, y, z = lo[0] + i * h, lo[1] + j * h, lo[2] + k * h; f = d[i, j, k]
                for q in range(len(spall)):
                    a, b, c = x - spall[q, 0], y - spall[q, 1], z - spall[q, 2]; r2 = a * a + b * b + c * c
                    if r2 > 0.05: continue
                    l = math.sqrt(spall[q, 3] ** 2 + spall[q, 4] ** 2 + spall[q, 5] ** 2)
                    s = (a * spall[q, 3] + b * spall[q, 4] + c * spall[q, 5]) / l + spall[q, 6] + 0.012 * vnoise(x * 9, y * 9, z * 9, seed + 61 + q)
                    f = min(f, -s + max(0.0, math.sqrt(r2) - 0.15))
                for q in range(len(juv)):
                    a, b, c = x - juv[q, 0], y - juv[q, 1], (z - juv[q, 2]) / juv[q, 4]; r2 = a * a + b * b + c * c
                    if r2 < 0.06: f = smax(f, juv[q, 3] * (1 + 0.10 * vnoise(x * 14, y * 14, z * 14, seed + 80 + q)) - math.sqrt(r2), 0.025)
                for q in range(len(bore)):
                    a, b, c = x - bore[q, 0], y - bore[q, 1], z - bore[q, 2]; r2 = a * a + b * b + c * c
                    if r2 < 0.03: f = smin(f, math.sqrt(r2) - bore[q, 3] * (1 + 0.15 * vnoise(x * 16, y * 16, z * 16, seed + 90 + q)), 0.012)
                d[i, j, k] = f


@njit(parallel=True, cache=True, fastmath=True)
def _plane(o, lo, h, p0, nrm, half, seed, az):
    """Signed side of a fracture (m): a face that wanders 2 to 3 cm, dying out to both ends of the break."""
    for i in prange(o.shape[0]):
        for j in range(o.shape[1]):
            for k in range(o.shape[2]):
                x, y, z = lo[0] + i * h - p0[0], lo[1] + j * h - p0[1], lo[2] + k * h - p0[2]
                s = x * nrm[0] + y * nrm[1] + z * nrm[2]; t = -x * math.sin(az) + y * math.cos(az)
                s += 0.05 * vnoise(x * 2.3 + 7, y * 2.3, z * 2.3, seed) + 0.02 * vnoise(x * 6, y * 6, z * 6, seed + 1)
                o[i, j, k] = min(s, (half - abs(t + 0.06 * vnoise(x * 3, y * 3, z * 3, seed + 2))) * 0.8)


@njit(parallel=True, cache=True, fastmath=True)
def _place(f, lo, h, c, R, to):
    o = np.empty(f.shape, np.float32)
    for i in prange(f.shape[0]):
        for j in range(f.shape[1]):
            for k in range(f.shape[2]):
                x, y, z = lo[0] + i * h - to[0], lo[1] + j * h - to[1], lo[2] + k * h - to[2]
                px = R[0, 0] * x + R[1, 0] * y + R[2, 0] * z + c[0]; py = R[0, 1] * x + R[1, 1] * y + R[2, 1] * z + c[1]; pz = R[0, 2] * x + R[1, 2] * y + R[2, 2] * z + c[2]
                a, b, e = (px - lo[0]) / h, (py - lo[1]) / h, (pz - lo[2]) / h
                if a < 0 or b < 0 or e < 0 or a > f.shape[0] - 1 or b > f.shape[1] - 1 or e > f.shape[2] - 1: o[i, j, k] = -0.4
                else: o[i, j, k] = G.at(f, a, b, e)
    return o


def _rot(e):
    cx, cy, cz = np.cos(e); sx, sy, sz = np.sin(e)
    return np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]]) @ np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]) @ np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])


if __name__ == '__main__':
    ap = argparse.ArgumentParser(); ap.add_argument('rec'); ap.add_argument('out'); ap.add_argument('--cell', type=float, default=0.02); ap.add_argument('--seed', type=int); ap.add_argument('--mend', help='a kept field of the same record: only the key `mend` is done, on it')
    a = ap.parse_args(); rec = json.load(open(a.rec))
    if a.mend: r = dict(np.load(a.mend)); r['d'], r['crack'] = mend(r['d'], r['crack'], r['lo'], float(r['h']), rec['mend'])
    else: r = grow(rec, a.seed if a.seed is not None else rec['seed'], a.cell)
    np.savez_compressed(a.out, **r)
