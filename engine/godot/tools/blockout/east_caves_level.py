#!/usr/bin/env python3
"""Writes the grey "east caves" level (sandboxes/grey_east_caves): the seven rooms of Gary's locked cave (12 Nov) that no grey level had: East Hall,
Lobster Gallery, Heads Skylight, Sleeping Chamber, Curtain Hall, Lower Loop and, by the south arm, the Drowned Pillars, round the great hall.
The rock is thinned, never re-shaped. What stands in each room follows the chamber plan (world/caves/rift/plan/layout/plan_B.json "content").
Busy and empty rooms take turns (Gary 22 Dec 22:33Z "white spaces are important too, for contemplation and rest between more complex areas"):
busy gallery, bright skylight, EMPTY sleeping chamber, full curtain hall, EMPTY black loop, great hall, EMPTY climb, bright pillars.
Usage: east_caves_level.py <world.npz> <hall.npz> <east.npz> <south.npz> [out dir]     p, i = thinned rock in map metres"""
import base64, json, math, os, sys
import numpy as np
from scipy.ndimage import binary_opening, gaussian_filter, maximum_filter, distance_transform_edt, label, minimum_filter
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from grey_rock import CELL, Column, mesh, noise, normals, points_on, write_rock
MID = (90.0, 10.0)
X, Y = (-150, 185), (-140, 145)                   # ground cut out, from the middle
SUN = (.155, .189)                                # m the sun's light moves east and north for each metre down, at 11 (as edge_level.py)
HEADS, CURTAIN, HOLE = (120.0, 80.0, -12.0), (98.5, 72.0, -13.0), (20.0, 35.0, -6.0)      # the openings: middle, and the depth it was measured at
SLEEPER = (88.8, 112.4, -26.9)                     # Sleeping Chamber: the middle of the free flat bed, map metres
PILLARS = [(-17, -98, 1.5, -5.0), (-12.5, -91, 1.1, -7.6), (-13.5, -103.5, 1.3, -3.6), (-6, -101, 1.8, -2.6), (-3.2, -93.5, 1.2, -4.4), (1.2, -98.5, 1.0, -6.8), (-19.5, -93, .9, -8.4)]      # x, y, waist, top: columns of a hall whose roof is gone

def surface(p, t, x0, y0, nx, ny):                # every wall each cell's vertical line crosses, low to high (one pass over the triangles)
    H = {}; v = p[t]; lo = np.ceil(v[:, :, :2].min(1) - .013).astype(int); hi = np.floor(v[:, :, :2].max(1) - .007).astype(int)
    for k in np.nonzero((hi >= lo).all(1))[0]:
        a, b, c = v[k]; D = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(D) < 1e-9: continue
        for x in range(lo[k, 0], hi[k, 0] + 1):
            for y in range(lo[k, 1], hi[k, 1] + 1):
                X_, Y_ = x + .013, y + .007; u = ((b[1] - c[1]) * (X_ - c[0]) + (c[0] - b[0]) * (Y_ - c[1])) / D; w = ((c[1] - a[1]) * (X_ - c[0]) + (a[0] - c[0]) * (Y_ - c[1])) / D
                if u >= 0 and w >= 0 and u + w <= 1: H.setdefault((y - y0, x - x0), []).append(u * a[2] + w * b[2] + (1 - u - w) * c[2])
    return {k: sorted(h) for k, h in H.items() if 0 <= k[0] < ny and 0 <= k[1] < nx}

def ground(Z, p, t, x0, y0, nx, ny, lane=None):
    """The map's ground over the caves. A roof carries at least 1.5 m of reef, and where the map lies lower than that a mound falls away from it at the slope
    of a reef's flank; an opening is open; a floor with no roof (a mouth, the Pillars' basin) keeps the ground just under it."""
    G = Z[y0 + 460:y0 + 460 + ny, x0 + 640:x0 + 640 + nx].astype(float); S = surface(p, t, x0, y0, nx, ny); K = np.zeros(G.shape, int); T = np.full(G.shape, -99.0)      # K: 0 no rock, 1 roof, 2 open floor, 3 lip
    for q, h in S.items():
        if len(h) % 2 == 0 or (len(h) > 1 and h[-1] < -8): K[q] = 1; T[q] = h[-1] + 1.5           # a roof (an odd wall more = the locked rock's own top, buried on this map)
        else: K[q] = 3 if h[-1] > -8 else 2; T[q] = h[-1] - .5
    # the mound: from the nearest rock that has a top, 35 degrees down
    top = (K == 1) | (K == 3); d, ix = distance_transform_edt(~top, return_indices=True); out = K == 0; G = np.where(out, np.maximum(G, T[ix[0], ix[1]] - .7 * d), G)
    way = np.full(G.shape, 99.0)
    for a, b in zip(lane or [], (lane or [])[1:]):                                                 # the way in, cut down to the mouth's own floor
        ax, ay = np.meshgrid(np.arange(nx) + x0, np.arange(ny) + y0); vx, vy = b[0] - a[0], b[1] - a[1]; u = np.clip(((ax - a[0]) * vx + (ay - a[1]) * vy) / (vx * vx + vy * vy), 0, 1); r = np.hypot(ax - a[0] - u * vx, ay - a[1] - u * vy); w, z = a[3] + u * (b[3] - a[3]), a[2] + u * (b[2] - a[2])
        way = np.minimum(way, z + np.maximum(r - w, 0) ** 1.3 * .75)
    near = lambda m, r: distance_transform_edt(~m) < r
    G = np.where(K == 1, np.maximum(G, T), np.where(K > 1, T, G))
    rim = maximum_filter(np.where(K > 1, T, -99.0), 5); d, ix = distance_transform_edt(K == 0, return_indices=True); m = (K == 0) & (d < 18); G = np.where(m, np.maximum(G, rim[ix[0], ix[1]] - .3 - .9 * np.maximum(d - 2, 0)), G)      # the reef leans against the rock's outer face up to its rim: no free-standing wall
    G = np.where(K == 0, np.minimum(G, way), G)                                                # and nothing leans into the way in (it had filled the trench 4 m high before the door)
    if lane: G = np.where((K == 0) & (way < G + 12) & ~near(K > 0, 4), gaussian_filter(G, 1.8), G)       # its banks are worn by the water, not cut
    H = (K > 1) & ~near(K == 0, 1.8)      # where the rock itself is the floor, the ground ends just inside its rim
    G = np.where((K == 1) & near(H & (K == 2), 2.5) & ~near(H & (K == 3), 2.5), T - 1.2, G)                                              # over an opening it rests on the rock: no sheet of ground hangs in the water
    porch = binary_opening(H, iterations=3); thin = (K == 1) & ~binary_opening(K == 1, iterations=2) & near(porch, 7); H |= thin; lab, n = label(~H)      # at a mouth open to the sky, narrow strips of leaning rock carry no ground
    for k in range(1, n + 1):
        if (lab == k).sum() < 80: H |= lab == k
    w = (~H).astype(float); soft = gaussian_filter(np.where(H, 0, G), 1.6) / np.maximum(gaussian_filter(w, 1.6), 1e-6); a = np.clip(1.5 - distance_transform_edt(~porch) / 8, 0, 1) if porch.any() else 0; G = np.where((K == 0) & ~H, G + a * (soft - G), G)      # and the slopes beside it are worn, not cut
    lab, n = label(K == 2)
    for k in range(1, n + 1):
        m = lab == k; r_ = K[(distance_transform_edt(~m) < 1.6) & ~m]
        if len(r_) and (r_ != 0).all() and np.median(T[m]) < -15: H |= m                           # a skylight, the Blue Hole: rock all round
        if m.sum() < 12: H &= ~m; G[m] = np.max(G[(distance_transform_edt(~m) < 1.6) & ~m])         # pinholes of the thinned rock are closed by the reef
    lab, n = label(H)
    for k in range(1, n + 1):
        if (lab == k).sum() < 6: m = lab == k; H &= ~m; G[m] = np.max(G[(distance_transform_edt(~m) < 1.6) & ~m])
    return G, H, K

def main():
    W = np.load(sys.argv[1]); R = [np.load(a) for a in sys.argv[2:5]]; P = [q["p"].astype(float) for q in R]; I = [q["i"] for q in R]
    _, one, inv = np.unique(np.round(np.vstack(P) * 1000).astype(np.int64), axis=0, return_index=True, return_inverse=True); inv = inv.reshape(-1); cut = np.cumsum([0] + [len(q) for q in P])      # pieces cut along shared lines (cave_thin.py): they shade as one rock where they meet
    nn = normals(np.vstack(P)[one], inv[np.vstack([a + o for a, o in zip(I, cut)])])[inv]; NN = [nn[a:b] for a, b in zip(cut, cut[1:])]; assert cut[-1] - len(one) > 1000, "the pieces do not meet"
    out = sys.argv[5] if len(sys.argv) > 5 else os.path.join(os.path.dirname(__file__), "..", "..", "sandboxes", "grey_east_caves"); os.makedirs(out, exist_ok=True)
    F = [("hall.b64", P[0], I[0]), ("east.b64", P[1], I[1]), ("south.b64", P[2], I[2])]
    for (f, p_, t_), n_ in zip(F, NN): print(f, write_rock([(p_, n_, t_)], os.path.join(out, f), MID))
    p = np.vstack(P); off = np.cumsum([0] + [len(q) for q in P]); t = np.vstack([a + o for a, o in zip(I, off)]); col = Column(p, t)
    l = lambda x, y, z: [round(float(x) - MID[0], 2), round(float(y) - MID[1], 2), round(float(z), 2)]
    def fr(x, y, at): f, r = col.span(x + .013, y + .007, at); return (-28.0 if f is None else f), (-5.0 if r is None else r)
    lit = lambda h, z: (h[0] + SUN[0] * (h[2] - z), h[1] + SUN[1] * (h[2] - z))                    # where an opening's light lands at depth z

    nx, ny = X[1] - X[0] + 1, Y[1] - Y[0] + 1; x0, y0 = int(MID[0] + X[0]), int(MID[1] + Y[0])
    G, H, K = ground(W["Zin"], p, t, x0, y0, nx, ny, LANE)
    G16 = np.round(np.clip(G, -300, 2) * 100).astype("<i2"); G16[H] = -32768; open(os.path.join(out, "ground.b64"), "w").write(base64.b64encode(G16.tobytes()).decode())
    lab, n = label(H); print("openings", [(int(x0 + np.nonzero(lab == k)[1].mean()), int(y0 + np.nonzero(lab == k)[0].mean()), int((lab == k).sum())) for k in range(1, n + 1)])

    # ---- what stands in the rooms ----------------------------------------------------------------------------------------------------------
    def grid(c, r, z0, z1): ax = np.arange(c[0] - r, c[0] + r, CELL); ay = np.arange(c[1] - r, c[1] + r, CELL); az = np.arange(z0, z1, CELL); return np.meshgrid(ax, ay, az, indexing="ij"), (ax[0], ay[0], az[0])
    parts = []
    def block(c, size, yaw, tilt, seed, rough=.22):                                                # a piece of fallen roof: flat beds, broken sides (as home_caves_level.py)
        (PX, PY, PZ), o = grid(c, max(size) * .75 + 1, c[2] - size[2] * .5 - 3.5, c[2] + size[2] * .5 + 3.5); n1 = noise(PX.shape, 5, seed); a, b = math.radians(yaw), math.radians(tilt)
        u, v, w = (PX - c[0]) * math.cos(a) + (PY - c[1]) * math.sin(a), -(PX - c[0]) * math.sin(a) + (PY - c[1]) * math.cos(a), PZ - c[2]; u, w = u * math.cos(b) + w * math.sin(b), -u * math.sin(b) + w * math.cos(b)
        parts.append(mesh(np.minimum(np.minimum(size[0] * .5 - np.abs(u) - .12 * v, size[1] * .5 - np.abs(v) + .15 * u), size[2] * .5 - np.abs(w)) + n1 * rough, o))
    # East Hall: three great blocks on its south side, the sand left bare to the north, so the hall is wide and the mouth is seen across it
    f = fr(184, 113, -22)[0]; block((184.5, 112.5, f + 1.9), (9, 6, 4.2), 20, 7, 11); block((176.5, 114.5, f + 1.1), (5, 4.5, 2.8), 75, -6, 12); block((192, 114.0, fr(192, 114, -22)[0] + .9), (4, 3.4, 2.4), 40, 9, 13)
    # Lobster Gallery: beds of rock standing out of both walls over each other, dark gaps between them, at three heights
    LED = [((139, 113.0), (-1.0, .62), -25.4), ((147, 117.2), (-.45, 1), -25.8), ((155, 119.4), (-.2, 1), -26.4), ((152, 97.4), (.3, -1), -25.0), ((161, 101.6), (.6, -1), -25.8), ((143, 95.6), (0, -1), -26.0)]
    holes = []
    for k, ((x, y), (dx, dy), z) in enumerate(LED):
        n_ = math.hypot(dx, dy); dx, dy = dx / n_, dy / n_; yaw = math.degrees(math.atan2(dy, dx)) + 90
        for j in range(3):
            zz = z - 2.3 + j * 2.1; block((x - dx * (.5 - .5 * j) , y - dy * (.5 - .5 * j), zz), (7.4 - j * 1.1, 4.6, .9), yaw + 7 * (j - 1), 2 * (-1) ** j, 20 + k * 3 + j, .14)
            if k in (0, 5): continue                                                               # the two ledges by the way out are empty: a rest before the skylight
            for e in np.linspace(-2.2 + .3 * j, 2.2 - .3 * j, 5 - j): holes.append((x - dx * (2.5 - .5 * j) - dy * e, y - dy * (2.5 - .5 * j) + dx * e, zz + .5))
    # Heads Skylight: the roof came down in one piece and lies as a table in its own light, propped at one end: over it, or under it
    hf = -28.0; hx, hy = lit(HEADS, hf + 3.6); block((hx, hy, hf + 3.4), (13, 9, 1.9), 35, 9, 41, .2); block((hx + 4.6, hy + 2.8, hf + 1.2), (4.2, 5.0, 3.0), 120, 3, 42); block((hx - 7.6, hy + 4.4, hf + .7), (3, 2.4, 2.0), 15, -8, 43)
    # Sleeping Chamber: nothing but the floor, worn into beds by those who sleep here at night
    BEDS = [(91.2, 116.6, 1.2), (94.6, 115.6, 1.2), (97.6, 112.4, 1.4), (92.4, 107.4, 1.3)]
    (PX, PY, PZ), o = grid((94, 111), 8.5, -31, -25); n1 = noise(PX.shape, 9, 51); d = np.hypot((PX - 93.5) / 1.25, PY - 111.5); bench = -26.7 - np.maximum(d - 5.6, 0) * .55 + n1 * .10
    for x, y, r in BEDS: bench = bench - .75 * np.exp(-(np.hypot(PX - x, PY - y) / r) ** 4)
    # a flat bed 3 x 4 m along the west wall, 3 m from where she rests, kept free for the one that sleeps here (ecosystem thread); ledges on the wall behind it for small lights that draw its back
    f = np.clip(1.6 - np.maximum(np.abs(PX - SLEEPER[0]) - 1.5, np.abs(PY - SLEEPER[1]) - 2.0) * 1.6, 0, 1); bench = bench * (1 - f) + SLEEPER[2] * f
    parts.append(mesh(np.minimum((bench - PZ) * .9, PZ + 30.2), o))
    for k, (x, y, z, yaw) in enumerate([(84.5, 109.6, -24.7, 92), (84.5, 112.6, -23.9, 84), (86.4, 115.2, -24.6, 52)]): block((x, y, z), (2.6, 1.9, .55), yaw, 0, 46 + k, .1)
    # Drowned Pillars: the columns of a hall that lost its roof, all broken at another height, two of them lying where they fell
    for k, (x, y, r, top) in enumerate(PILLARS):
        fz = fr(x, y, -7.5)[0]; (PX, PY, PZ), o = grid((x, y), r * 2.4 + 2, fz - 1.5, top + 1.5); n1 = noise(PX.shape, 4, 60 + k); s = np.clip((PZ - fz) / 14.0, 0, 1); q = np.abs(2 * s - 1); dd = np.hypot(PX - x - .5 * math.cos(k * 2.4) * s, PY - y - .5 * math.sin(k * 2.4) * s)
        parts.append(mesh(np.minimum(r * (.85 + .9 * q ** 3.5) + n1 * .14 * r - dd, (top - PZ + .35 * (PX - x) * math.cos(k) + n1 * .3) * .8), o))
    block((-9.8, -96.6, fr(-9.8, -96.6, -7)[0] + .9), (7, 2.1, 2.0), 62, 3, 71); block((-15.6, -88.6, fr(-15.6, -88.6, -7)[0] + .8), (5, 1.8, 1.7), 10, -4, 72)
    print("stands", write_rock(parts, os.path.join(out, "stands.b64"), MID))

    # ---- who is there (stand-ins; plans/cave_life/CAVE_LIFE.md has the real list) ----------------------------------------------------------
    r = np.random.default_rng(8); C = []; soft = {"fid_m": 1.6, "wait_lo": .4, "wait_hi": 1.6, "rise_hl": .8}; calm = {"fid_m": 6.0, "calm_v": .8, "still_k": .1, "hide_hl": .5, "rise_hl": 1.4, "wait_lo": 2, "wait_hi": 6, "notice_m": 14, "trust_s": 14, "trust_loss": .8}
    def cloud(c, sd, n, sp, lab_, doing, seed): C.append({"kind": "roof", "species": sp, "label": lab_, "doing": doing, "size": .5, "flow_deg": 0, "seed": seed, "params": soft, "at": [l(c[0] + r.normal(0, sd[0]), c[1] + r.normal(0, sd[1]), c[2] + r.normal(0, sd[2])) for _ in range(n)]})
    C.append({"kind": "eel", "species": "lobster", "label": "Painted lobsters", "doing": "feeling the water from their holes", "second": "walking out to look at her", "size": .42, "seed": 3, "flow_deg": 60, "params": {"fid_m": 1.8, "wait_lo": 1, "wait_hi": 4, "notice_m": 8}, "at": [l(*q) for q in holes]})
    C.append({"kind": "rest", "species": "peacock_grouper", "label": "Peacock groupers", "doing": "waiting in the light for the cleaners", "second": "opening its mouth wide", "size": .8, "flow_deg": 200, "seed": 5, "away": [-9, 5, -2], "params": {"fid_m": 2.4, "still_k": .35, "hide_hl": 1.0, "rise_hl": 2.2, "wait_lo": 6, "wait_hi": 11, "notice_m": 9, "trust_s": 16}, "at": [l(hx - 1.5, hy + .6, hf + 5.3), l(hx + 1.2, hy - 1.2, hf + 5.9), l(hx + 2.2, hy + 1.6, hf + 5.7)]})
    cloud((230, 126, -16), (4, 5, 1.2), 40, "chromis", "Chromis", "drifting in toward the dark door", 15); cloud((94.5, 73.5, -25), (3.0, 1.2, 2.6), 60, "cardinalfish", "Cardinalfish", "standing along the great curtain", 16); cloud((86, 66.5, -30), (1.8, 1.6, 1.6), 34, "cardinalfish", "Cardinalfish", "standing in the curtain's shade", 17)
    cloud((24.9, 28.4, -39.3), (2.3, 2.3, 1.1), 90, "glassy_sweeper", "Glassy sweepers", "hanging in the light", 18)
    cloud((-5, -99, -6.2), (4.5, 4.0, 1.2), 60, "bluestripe_snapper", "Bluestripe snappers", "drifting among the pillars", 19)
    lights = lambda c, rad, n, seed, up=None, inner=0.0: [l(*v) for v in points_on(p, t, c, rad, n, seed, up, inner)]
    # every arch she should find is set with living lights, thickest at its rim (as in the picture of 12 November)
    DOORS = {"curtain": ((106, 76, -20), (7, 9, 9)), "gate": ((70, 63, -25), (8, 11, 12)), "ramp": ((99, 65, -36), (5, 5, 6))}
    for k, (c_, rad) in enumerate(DOORS.values()): C.append({"kind": "glow", "species": "ostracod", "label": "Living lights", "doing": "glowing round the arch", "size": .13, "seed": 21 + k, "params": {**calm, "fid_m": 2.0, "trust_s": 5}, "at": lights(c_, rad, (420, 560, 160)[k], 80 + k)})
    # Sleeping Chamber: still nobody there, but a few lights on the arch she came by, so that the way out is seen from the beds
    C.append({"kind": "glow", "species": "ostracod", "label": "Living lights", "doing": "glowing round the arch", "size": .10, "seed": 25, "params": {**calm, "fid_m": 2.0, "trust_s": 5}, "at": lights((104.5, 99, -21), (5, 4.5, 6), 36, 85)})
    way = []                                                                                       # the loop is left empty: a thin trail of lights and nothing else
    for k, (x, y) in enumerate(((104, 61), (106.5, 57), (107, 52.5), (106, 48), (103, 44), (99, 40.5), (94, 38), (89, 38), (84.5, 38.3), (80, 38))):
        for _ in range(3 if k % 3 else 6):
            a, b = x + r.normal(0, .9), y + r.normal(0, .9); f_, rf = col.span(a, b, -44.6 if k else -42)
            if rf is not None: way.append(l(a, b, rf - .05))
    C.append({"kind": "glow", "species": "flashlight_fish", "label": "Living lights", "doing": "glowing along the way", "size": .10, "seed": 31, "params": {**calm, "fid_m": 2.0, "trust_s": 5}, "at": way})
    ro = [l(*q) for q in ((228, 126.5, -19), (214, 127, -20.5), (204, 124.5, -18.5), (195, 121, -19), (184, 123, -20), (176, 119, -19), (178, 111.5, -18.5), (188, 112.5, -18.5), (193, 119, -19.5), (185, 123.5, -20.5), (176.5, 119.5, -20), (178, 112.5, -18), (189, 113.5, -18.5), (199, 121, -19), (212, 126.5, -19), (228, 126.5, -17), (237, 106, -13))]      # in over her head, twice round the hall, out
    V = [{"species": "manta", "label": "Eagle ray", "on_way": "coming in out of the blue", "doing": "turning in the hall", "second": "rolling to show its belly", "rolls": True, "scale": .36, "route": ro, "station": 11, "start_m": 0.0, "params": {"call_m": 34, "notice_m": 16, "trust_s": 20, "stay_s": .2, "away_s": 6, "cruise": 1.7}}]
    foot = lambda h, x=None: round(float(x if x is not None else fr(*lit(h, -28), -20)[0]), 1)
    prof = {"schema": "sandbox-profile/1", "level": "kit-level/1", "id": "grey_east_caves", "hour": 11.0, "roofed": True,
            "cave": {"dark": .08, "clear": .3, "pools": [
                {"at": l(209, 126, -22), "r": 5, "k": 1.6, "reach": 50, "fill": .50, "fill_m": 40}, {"at": l(*lit(HEADS, -23), -22.5), "r": 4.2, "k": 1.0, "reach": 36, "fill": .55, "fill_m": 36},
                {"at": l(*lit(CURTAIN, -34), -33), "r": 3.0, "k": 1.0, "reach": 30, "fill": .30, "fill_m": 20}, {"at": l(22, 35, -34), "r": 16, "k": 1.0, "reach": 85, "fill": .10, "fill_m": 60}, {"at": l(93.5, 111.5, -26.2), "r": 1.6, "k": .22, "reach": 7, "fill": .03, "fill_m": 8}, {"at": l(151, 108, -22), "r": 1.0, "k": .2, "reach": 20, "fill": .11, "fill_m": 24}, {"at": l(-9, -94, -9), "r": 8, "k": .6, "reach": 34, "fill": .55, "fill_m": 26}],
                "shafts": [{"at": l(*HEADS), "r": 4.0, "foot": -24.4, "n": 9, "w": [.6, 1.7]}, {"at": l(*CURTAIN), "r": 2.3, "foot": -35, "n": 8, "w": [.5, 1.5]}, {"at": l(*HOLE), "r": 14, "foot": -46, "n": 20, "w": [1.2, 3.4]}]},
            "note": "The seven rooms of Gary's locked cave that no grey level had. Built by tools/blockout/east_caves_level.py; edit that, not this.", "map_middle": list(MID),
            "ground": {"file": "ground.b64", "nx": nx, "ny": ny, "x0": X[0], "y0": Y[0], "cell": 1.0}, "spawn": {"at": l(246, 121, -18), "yaw": 279},
            "shapes": [["rock", {"file": f_}, [0, 0, 0], 0] for f_ in ("hall.b64", "east.b64", "south.b64", "stands.b64")], "colonies": C, "items": [{"species": "lobster", "label": "Painted lobster", "what": "shed shell", "at": l(150, 104.5, fr(150, 104.5, -24)[0] + .15)}], "visitors": V, "schools": [],
            "sleeper": l(*SLEEPER), "rooms": {"east": l(183, 120, -22), "lobster": l(150, 108, -24), "heads": l(120, 82, -21), "sleeping": l(94, 111, -23), "curtain": l(90, 70, -26), "loop": l(105, 50, -45), "hall": l(40, 36, -36), "pillars": l(-9, -95, -7)}, "table": l(hx, hy, hf + 4.6), "beds": [l(x, y, -27) for x, y, _ in BEDS]}
    json.dump(prof, open(os.path.join(out, "profile.json"), "w"), separators=(",", ":"))
    print("table", (round(hx, 1), round(hy, 1)), "lights", [len(c_["at"]) for c_ in C if c_["kind"] == "glow"], "lobsters", len(holes), "file kB", {q: os.path.getsize(os.path.join(out, q)) // 1000 for q in sorted(os.listdir(out))})

LANE = [(240, 94, -19.5, 3.4), (245, 109, -20.5, 3.8), (246, 121, -21.5, 4.5), (232, 126, -24, 4.5), (219.5, 127.5, -26, 3.8)]      # x, y, floor, half width of its flat bed: up the canyon, round one bend, and from the bend the dark door is straight ahead (critic round 5: "hides its goal for too long")
if __name__ == "__main__": main()
