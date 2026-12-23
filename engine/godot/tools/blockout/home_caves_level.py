#!/usr/bin/env python3
"""Writes the grey "home caves" level (sandboxes/grey_home_caves): the way home through Gary's locked cave rock, from the west mouth through the
Entrance Hall, Column Gallery, Skylight Garden, Sand Fall and Glow Grotto to the ledge over the great hall, as a kit-level/1 record.
The rock is thinned, never re-shaped. What the chamber plan (world/caves/rift/plan/layout/plan_B.json) says stands in each room is put in here:
fallen blocks, columns, the rubble cone under the opening, the slope of sand. Those and the rounds are what is being tested.
Usage: home_caves_level.py <world.npz> <home_thin.npz> <hall_far.npz> [out dir]     p, i = thinned rock in map metres (cave_thin.py: -250 -45 -10 140 76000 and -45 100 -34 106 26000)"""
import base64, json, math, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from grey_rock import CELL, Column, mesh, noise, normals, points_on, smax, smin, write_rock
MID = (-75.0, 50.0)
X, Y = (-178, 178), (-86, 92)                     # ground cut out, from the middle
YAW = math.radians(35)                            # the Column Gallery's long axis
# along the gallery, across it, radius at the waist; the third is the mother column, the last two never met (one hangs, one stands)
COLUMNS = [(-21, 3.0, .9), (-15, -5.5, 1.1), (-7, -1.0, 2.5), (-9, 7.5, .9), (0, 7.0, 1.2), (3, -6.5, 1.3), (9, 1.0, 1.4), (14, -6.5, .9), (17, 6.0, 1.1), (23, -1.5, 1.0)]
GAL, SKY, SAND, GLOW, ENT = (-174.0, 86.0), (-140.0, 104.0), (-110.0, 71.0), (-73.0, 30.0), (-202.0, 70.0)

def main():
    W = np.load(sys.argv[1]); Z = W["Zin"]; R, F = np.load(sys.argv[2]), np.load(sys.argv[3]); p, t = R["p"].astype(float), R["i"]; pf, tf = F["p"].astype(float), F["i"]
    out = sys.argv[4] if len(sys.argv) > 4 else os.path.join(os.path.dirname(__file__), "..", "..", "sandboxes", "grey_home_caves"); os.makedirs(out, exist_ok=True)
    _, one, inv = np.unique(np.round(np.vstack([p, pf]) * 1000).astype(np.int64), axis=0, return_index=True, return_inverse=True); inv = inv.reshape(-1)
    nn = normals(np.vstack([p, pf])[one], inv[np.vstack([t, tf + len(p)])])[inv]; shared = np.isin(inv[:len(p)], inv[len(p):]).sum()      # the two pieces shade as one rock where they meet
    if shared < 100: sys.exit("the two pieces of rock do not meet: cut them with cave_thin.py")
    print("rock", write_rock([(p, nn[:len(p)], t)], os.path.join(out, "rock.b64"), MID), "hall", write_rock([(pf, nn[len(p):], tf)], os.path.join(out, "hall.b64"), MID))
    col = Column(np.vstack([p, pf]), np.vstack([t, tf + len(p)])); l = lambda x, y, z: [round(float(x) - MID[0], 2), round(float(y) - MID[1], 2), round(float(z), 2)]
    def fr(x, y, at=-22.0): f, r = col.span(x, y, at); return (-28.0 if f is None else f), (-5.0 if r is None else r)

    # ---- the ground over the caves: open where a mouth, a skylight or the Blue Hole goes through it -------------------------------------
    nx, ny = X[1] - X[0] + 1, Y[1] - Y[0] + 1; x0, y0 = int(MID[0] + X[0]), int(MID[1] + Y[0]); G = Z[y0 + 460:y0 + 460 + ny, x0 + 640:x0 + 640 + nx].astype(float); H = np.zeros(G.shape, bool)
    lo, hi = np.vstack([p, pf]).min(0), np.vstack([p, pf]).max(0)
    for j in range(ny):
        for i in range(nx):
            x, y = x0 + i, y0 + j
            if not (lo[0] < x < hi[0] and lo[1] < y < hi[1]): continue
            h = col(x + .013, y + .007)
            if len(h) == 0: continue
            if len(h) % 2 and h[-1] < -15: H[j, i] = True                                            # no roof: open water from the cave's floor up
            elif len(h) % 2: G[j, i] = max(G[j, i], h[-1] - .5)                                     # the lip of an opening, a rock with a top of its own: the ground ends inside it (left at the map's
                                                                                                    # depth it hung in the room as a floor in mid water, and she got stuck on it)
            else: G[j, i] = max(G[j, i], h[-1] + 1.5)                                               # a roof: at least 1.5 m of reef over it (the map lies too low over the Glow Grotto)
    from scipy.ndimage import label, maximum_filter
    lab, n = label(H); keep = [k for k in range(1, n + 1) if (lab == k).sum() > 12 and x0 + np.nonzero(lab == k)[1].mean() < 45]; speck = H & ~np.isin(lab, keep); H = np.isin(lab, keep); G[speck] = np.maximum(G, maximum_filter(np.where(speck | H, -99, G), 3))[speck]      # pinholes of the thinned rock are closed by the reef
    print("openings", [(int(x0 + np.nonzero(lab == k)[1].mean()), int(y0 + np.nonzero(lab == k)[0].mean()), int((lab == k).sum())) for k in keep])
    G16 = np.round(G * 100).astype("<i2"); G16[H] = -32768; open(os.path.join(out, "ground.b64"), "w").write(base64.b64encode(G16.tobytes()).decode())

    # ---- what stands in the rooms ----------------------------------------------------------------------------------------------------------
    def grid(c, r, z0, z1): ax = np.arange(c[0] - r, c[0] + r, CELL); ay = np.arange(c[1] - r, c[1] + r, CELL); az = np.arange(z0, z1, CELL); return np.meshgrid(ax, ay, az, indexing="ij"), (ax[0], ay[0], az[0])
    parts, sand = [], []
    U = (math.cos(YAW), math.sin(YAW)); cols = []
    for k, (u, v, r) in enumerate(COLUMNS):                                                       # they grew from the drip: wide foot, waist, wide head, one lean each
        x, y = GAL[0] + u * U[0] - v * U[1], GAL[1] + u * U[1] + v * U[0]; f, rf = fr(x, y); (PX, PY, PZ), o = grid((x, y), r * 2.6 + 2, f - 1.5, rf + 1.5); n1 = noise(PX.shape, 4, 40 + k); s = np.clip((PZ - f) / (rf - f), 0, 1); q = np.abs(2 * s - 1)
        lx, ly = .7 * math.cos(k * 2.4), .7 * math.sin(k * 2.4); d = np.hypot(PX - x - lx * (s - .5), PY - y - ly * (s - .5)); rad = r * (.85 + .9 * q ** 3.5) + .16 * r * np.sin(PZ * 1.3 + k) + n1 * .14 * r
        sd = rad - d
        if k >= len(COLUMNS) - 1: sd = np.minimum(sd, np.abs(s - .55) * (rf - f) - 1.7)            # the pair that never met
        parts.append(mesh(sd, o)); cols.append([x, y, r])
    def block(c, size, yaw, tilt, seed):                                                          # a piece of fallen roof: flat beds, broken sides
        (PX, PY, PZ), o = grid(c, max(size) * .75 + 1, c[2] - size[2] * .5 - 3.5, c[2] + size[2] * .5 + 3.5); n1 = noise(PX.shape, 5, seed); a, b = math.radians(yaw), math.radians(tilt)
        u, v, w = (PX - c[0]) * math.cos(a) + (PY - c[1]) * math.sin(a), -(PX - c[0]) * math.sin(a) + (PY - c[1]) * math.cos(a), PZ - c[2]; u, w = u * math.cos(b) + w * math.sin(b), -u * math.sin(b) + w * math.cos(b)
        parts.append(mesh(np.minimum(np.minimum(size[0] * .5 - np.abs(u) - .12 * v, size[1] * .5 - np.abs(v) + .15 * u), size[2] * .5 - np.abs(w)) + n1 * .22, o))
    e = lambda dx, dy: (ENT[0] + dx, ENT[1] + dy); f0 = fr(*e(0, 4))[0]
    block((*e(1.5, 3.5), f0 + 4.1), (11, 7.5, 2.6), 25, 13, 61); block((*e(-4.2, 1.2), f0 + 1.3), (4.4, 4.6, 3.4), 60, 4, 62); block((*e(6.6, -3.6), f0 + 1.2), (4.4, 3.4, 3.0), 10, -9, 63); block((*e(7.4, 5.6), f0 + .9), (3.4, 5, 2.6), 100, 6, 64)      # the big slab lies on the small one: a gap to creep under
    f1 = fr(SKY[0] + 9, SKY[1])[0]; (PX, PY, PZ), o = grid(SKY, 19, f1 - 2, -12); n1 = noise(PX.shape, 7, 71); n2 = noise(PX.shape, 3.4, 72); d = np.hypot(PX - SKY[0] - 2.2, PY - SKY[1] - 4.4)      # the sun comes in from the south-west: at 11 its spot (5 m) falls on the slope she sees as she comes in
    parts.append(mesh(np.minimum((-16.8 - PZ) * .82 - np.maximum(d - 1.6, 0) * .57 + n1 * .45 + n2 * .3, PZ - f1 + 1.6), o))      # the roof that fell in: a cone at its own slope, the light on its top
    f2 = fr(*SAND)[0]; ap = (-100.0, 80.5, -17.5); (PX, PY, PZ), o = grid(SAND, 19, f2 - 2, -14); n1 = noise(PX.shape, 14, 81); d = np.hypot(PX - ap[0], PY - ap[1])
    jt = (-109.2, 74.5, -12.0); jz = -22.6      # the joint in the roof still runs: a thin stream falls free in the middle of the room and heaps up on the old slope (critic round 5: "called Sand Fall, nothing falls")
    sand.append(mesh(np.minimum(np.maximum((ap[2] - PZ) * .85 - d * .53, (jz - PZ) * .85 - np.hypot(PX - jt[0], PY - jt[1]) * .53) + n1 * .12, PZ - f2 + 1.4), o))        # lagoon sand that pours in by a joint: 32 degrees, as sand lies
    print("stands", write_rock(parts, os.path.join(out, "stands.b64"), MID), "sand", write_rock(sand, os.path.join(out, "sand.b64"), MID))
    allv = np.vstack([p] + [q[0] for q in parts + sand]); k = 0; ts = [t]; k = len(p)
    for v_, _, t_ in parts + sand: ts.append(t_ + k); k += len(v_)
    top = Column(allv, np.vstack(ts)); fl = lambda x, y, at: top.span(x, y, at)[0]

    # ---- who is there (stand-ins; plans/cave_life/CAVE_LIFE.md has the real list) ----------------------------------------------------------
    r = np.random.default_rng(6); C = []; soft = {"fid_m": 1.6, "wait_lo": .4, "wait_hi": 1.6, "rise_hl": .8}
    def cloud(c, sd, n, label, doing, seed): C.append({"kind": "roof", "species": {"Soldierfish": "soldierfish", "Cardinalfish": "cardinalfish", "Copper sweepers": "copper_sweeper"}.get(label, "glassy_sweeper"), "label": label, "doing": doing, "size": .5, "flow_deg": 0, "seed": seed, "params": soft, "at": [l(c[0] + r.normal(0, sd[0]), c[1] + r.normal(0, sd[1]), c[2] + r.normal(0, sd[2])) for _ in range(n)]})
    cloud((*e(-3.5, 6.5), f0 + 5.6), (2.2, 1.6, .8), 40, "Soldierfish", "waiting in the shade for the evening", 11)
    ns = e(2.6, 3.6); C.append({"kind": "rest", "species": "nurse_shark", "label": "Tawny nurse shark", "doing": "asleep under the great slab", "second": "it yawns and settles again", "size": 1.8, "flow_deg": 60, "seed": 5, "away": [14, 8, 3], "params": {"fid_m": 2.6, "still_k": .35, "hide_hl": 1.4, "rise_hl": 2.6, "wait_lo": 9, "wait_hi": 14, "notice_m": 9, "trust_s": 18}, "at": [l(*ns, f0 + .5)]})
    g = lambda u, v, z: (GAL[0] + u * U[0] - v * U[1], GAL[1] + u * U[1] + v * U[0], z)
    cloud(g(-14, 1.5, -21), (1.3, 1.3, 2.2), 34, "Cardinalfish", "standing in the gap between two columns", 12); cloud(g(4, .5, -19), (1.4, 1.4, 2.4), 38, "Cardinalfish", "standing in the gap between two columns", 13); cloud(g(20, 2.5, -20), (1.3, 1.3, 2.2), 30, "Cardinalfish", "standing in the gap between two columns", 14)
    cloud((SKY[0], SKY[1], -11.5), (1.9, 1.9, 1.6), 70, "Copper sweepers", "hanging in the light", 15)
    E_ = []
    while len(E_) < 46:
        a, d = r.uniform(math.radians(185), math.radians(268)), r.uniform(9, 17); x, y = ap[0] + d * math.cos(a), ap[1] + d * math.sin(a); z_ = fl(x, y, -21.0)
        if z_ is not None and z_ > f2 + .6 and all(math.hypot(x - q[0], y - q[1]) > .75 for q in E_): E_.append((x, y, z_))
    C.append({"kind": "eel", "species": "garden_eel", "label": "Garden eels", "second": "meeting a neighbour", "size": .7, "flow_deg": 40, "seed": 3, "at": [l(*q) for q in E_]})
    gl = []
    while len(gl) < 420:
        a, d = r.uniform(0, 2 * math.pi), 17 * math.sqrt(r.uniform(0, 1)); x, y = GLOW[0] + d * math.cos(a), GLOW[1] + d * .82 * math.sin(a); f, rf = col.span(x, y, -22.0)
        if f is not None and rf is not None and rf - f > 4: gl.append(l(x, y, rf - .06))
    for q in np.linspace(0, 1, 34):                                                               # and a thin trail of them over the squeeze: the way on
        x, y = GLOW[0] + 15 + 19 * q + r.normal(0, .5), GLOW[1] + 1 - 5.2 * q + r.normal(0, .3); f, rf = col.span(x, y, -22.8)
        if f is not None and rf is not None: gl.append(l(x, y, rf - .06))
    C.append({"kind": "glow", "species": "ostracod", "label": "Living lights", "doing": "glowing on the roof", "size": .10, "seed": 21, "params": {"fid_m": 6.0, "calm_v": .8, "still_k": .1, "hide_hl": .5, "rise_hl": 1.4, "wait_lo": 2, "wait_hi": 6, "notice_m": 14, "trust_s": 14, "trust_loss": .8}, "at": gl})
    # the great hall's west door, on the hall's side: green lights round it, where the east gate has blue ones, so that each door is told from the middle (critic round 5)
    C.append({"kind": "glow", "species": "ostracod", "label": "Living lights", "doing": "glowing round the arch", "tint": [.0005, .045, .004], "size": .24, "seed": 22, "params": {"fid_m": 2.0, "calm_v": .8, "still_k": .1, "hide_hl": .5, "rise_hl": 1.4, "wait_lo": 2, "wait_hi": 6, "notice_m": 14, "trust_s": 5, "trust_loss": .8}, "at": [l(*q) for q in points_on(pf, tf, (-23.5, 23, -21.5), (2.8, 9.5, 7), 260, 86, -23.6, .55)]})
    cloud((24.9, 28.4, -39.3), (2.3, 2.3, 1.1), 90, "Glassy sweepers", "hanging in the light", 16)
    ro = []                                                                                       # the turtle that sleeps down here comes in by the skylight: the way out is shown, never told
    for a_, d_, z_ in ((200, 1.0, -1.6), (215, 1.4, -6), (240, 4.5, -12), (285, 8, -17), (330, 10, -20), (15, 11, -20.5), (60, 10.5, -18), (75, 8, -15), (60, 4.5, -12), (50, 2, -7), (45, 1.2, -1.6), (45, 9, -1.4)): ro.append(l(SKY[0] + d_ * math.cos(math.radians(a_)), SKY[1] + d_ * math.sin(math.radians(a_)), z_))
    V = [{"species": "turtle", "label": "Green turtle", "on_way": "coming down through the skylight", "doing": "resting on the fallen roof", "second": "looking her over", "route": ro, "station": 4, "start_m": 0.0, "params": {"stay_s": 40.0, "notice_m": 16, "trust_s": 20, "away_s": 6}}]
    it = (ns[0] + 1.6, ns[1] - 2.4); I = [{"species": "nurse_shark", "label": "Tawny nurse shark", "what": "lost tooth", "at": l(*it, (fl(*it, f0 + 1.4) or f0) + .12)}]
    prof = {"schema": "sandbox-profile/1", "level": "kit-level/1", "id": "grey_home_caves", "hour": 11.0, "roofed": True,
            "cave": {"dark": .06, "clear": .3, "pools": [      # each opening lights its own room and fades with the way: dim, dim, bright, dim, black
                {"at": l(-233, 53, -24), "r": 5, "k": 2.0, "reach": 62, "fill": .35, "fill_m": 38}, {"at": l(-170, 92, -26), "r": 2.4, "k": 1.5, "reach": 26, "fill": .40, "fill_m": 20},
                {"at": l(SKY[0], SKY[1], -15.5), "r": 4.6, "k": 1.0, "reach": 34, "fill": .50, "fill_m": 26}, {"at": l(jt[0], jt[1], jz + .6), "r": 1.0, "k": 1.8, "reach": 20, "fill": .22, "fill_m": 17},
                {"at": l(22, 35, -34), "r": 16, "k": 1.0, "reach": 85, "fill": .08, "fill_m": 60}],
                "shafts": [{"at": l(*jt), "r": .7, "foot": jz, "n": 6, "w": [.25, .7]}, {"at": l(*SKY, -9), "r": 3.6, "foot": -17.5, "n": 9, "w": [.6, 1.7]}, {"at": l(-170, 92, -9), "r": 1.8, "foot": -28, "n": 6, "w": [.5, 1.2]}, {"at": l(19, 34, -9), "r": 14, "foot": -46, "n": 20, "w": [1.2, 3.4]}]},
            "note": "The way home through Gary's locked caves in plain grey. Built by tools/blockout/home_caves_level.py; edit that, not this.", "map_middle": list(MID), "ground": {"file": "ground.b64", "nx": nx, "ny": ny, "x0": X[0], "y0": Y[0], "cell": 1.0},
            "spawn": {"at": l(-250, 50, -25.5), "yaw": 80}, "shapes": [["rock", {"file": f_, **pale}, [0, 0, 0], 0] for f_, pale in (("rock.b64", {}), ("hall.b64", {}), ("stands.b64", {}), ("sand.b64", {"pale": True}))] + [["fall", {"wide": .9, "deep": .5, "drop": 10.8, "n": 170, "seed": 5}, l(jt[0], jt[1], jt[2] - .2), -45]], "colonies": C, "items": I, "visitors": V, "schools": [],
            "rooms": {"entrance": l(*ENT, -22), "gallery": l(*GAL, -20), "skylight": l(*SKY, -20), "sand": l(*SAND, -22), "glow": l(*GLOW, -22), "ledge": l(-31, 22, -24)}, "columns": [l(*q) for q in cols], "slab": l(*ns, f0 + 1.2), "cone_top": l(SKY[0], SKY[1], (fl(*SKY, -12.0) or -17) + 1.2), "beam": l(24.9, 28.4, -39)}
    json.dump(prof, open(os.path.join(out, "profile.json"), "w"), separators=(",", ":"))
    print("floors", round(f0, 1), round(f1, 1), round(f2, 1), "tooth", I[0]["at"], "cone top", prof["cone_top"], "file kB", [os.path.getsize(os.path.join(out, q)) // 1000 for q in ("rock.b64", "hall.b64", "stands.b64", "sand.b64", "ground.b64", "profile.json")])

main()
