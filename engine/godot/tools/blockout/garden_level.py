#!/usr/bin/env python3
"""Grey Coral Garden record (22 Dec 2026): sandboxes/grey_garden/{profile.json, ground.b64} from the open world map's ground.
Usage: garden_level.py <world.npz of plans/open_world_map/src/world.py> [out dir]
The layout is authored (lane, eel bed, station, gate, the turtle's way) and the corals between are grown: founders settle on the
edges of the terraces, their young stand around them and get smaller outwards, nothing on the lane, the eel bed, the turtle's way
or the way out. Metres, x east, y north, z up from the surface; the record's middle is the garden's middle (262, -22) on the map."""
import base64, json, math, os, sys
import numpy as np
MID = (262.0, -22.0); X, Y = (-88, 86), (-104, 70)            # what is cut out, from the middle
# sand lane with one bend, ends at the station. From (-24, -8) on it is the lane of the locked garden picture: the picture's own ground stands there (map 3.7)
LANE = [(-86, -1), (-70, -6), (-54, -10), (-44, -11.2), (-34, -11), (-23.8, -8.3), (-18.8, -5.0), (-14.1, -3.1), (-9.2, -1.7), (-4.0, -0.8), (1.4, -0.2), (5.9, 0.0), (13, 1.5)]
LANE_W = 3.0
EELS = (-63, -8, 8.0, 4.6)                                    # x, y, half length, half width: a bed on the lane itself, on the open sand before the reef wall (map 3.5: a bar with one low door at (-41, -11))
ROCK = (17, 2, 3.4, 4.2)                                      # the cleaning station: x, y, radius, height
THICKET = (-7, -47, 2.6, 1.5)                                 # staghorn with the damselfish, up on the bright top
# the gap: a slot into the bowl's south wall that keeps its floor low and then climbs like a chimney to the top (x, y, floor z, half width)
GAP = [(6, -20, -12.4, 2.6), (3, -26, -12.3, 1.8), (1, -32, -12.0, 1.6), (0, -37, -11.2, 1.7), (-0.5, -40.5, -8.4, 1.9), (-1.5, -43.5, -5.2, 2.6)]
WEDGED = [(2.2, -28.5, -9.4, 2.3), (0.6, -33.6, -8.6, 2.5)]     # blocks jammed across it: she passes under them, the light ahead (x, y, foot z, radius)
DOOR = ("fan", 10.2, -19.2, 1.2, 1.6)                          # a coral beside the gap's mouth with fish round it: life marks the door
# the reef wall she arrives at has one low door: a coral with fish at its foot marks it, and the Watchtower stands on the wall above it, the first thing she sees
WALL = [("fan", -55.5, -6.5, 1.1, 1.7), ("bommie", -49.5, -7.0, 2.2, 3.6)]
# where the locked garden picture's camera stands: an anemone on its stone with clownfish (a marker; the picture's own animals come from the key frame lead)
ANEM = (-22.8, -6.0, 0.55, 0.45)
# the turtle: in over the north-east terraces, round to the station, out south-east over the top step to the canyon's edge
ROUTE = [(74, 65, -3.2), (70, 34, -2.4), (52, 24, -1.5), (36, 15, -5.0), (24, 8, -7.2), (17, 2.2, -7.5), (12, -8, -7.6), (15, -22, -7.0), (24, -34, -3.0), (31, -46, -2.6), (34, -56, -3.0), (40, -63, -6.0), (52, -67, -9.0), (68, -70, -13.0), (83, -75, -15.0)]
STATION = 5                                                    # it stays 37 s: whoever stopped at the eels and the clownfish still meets it
# islands: where random swimmers saw nothing (tools/worldmaker/roam_level.js, 240 places in 8 directions: 26 % of views empty, most of them over the
# western basin). Each is one leader with its followers. The Watchtower is the tall one, seen from the arrival; the two low ones make a gate on the lane.
ISLANDS = [("table", -57, -21, 2.8, 3.2, 8), ("pillar", -35, 24, 1.8, 4.2, 7), ("table", -64, 17, 2.4, 2.6, 6), ("pillar", -53, 33, 1.6, 3.4, 5), ("bommie", 52, -37, 2.6, 4.6, 8),
           ("bommie", -64, -36, 2.8, 5.6, 8), ("dome", -76, -22, 1.8, 1.5, 5),
           # map 3.7: the outer terraces, bare since the reefs of the locked garden picture took the founders' edges
           ("bommie", 54, 51, 2.6, 4.2, 9), ("table", 66, 41, 2.4, 2.6, 8), ("pillar", 68, 60, 1.8, 4.0, 7), ("table", -80, 21, 2.4, 2.4, 7), ("bommie", -54, 60, 2.6, 5.0, 8), ("table", -30, 57, 2.4, 2.6, 7), ("pillar", -28, -70, 1.8, 4.6, 7), ("table", 20, -80, 2.4, 1.6, 9), ("pillar", 78, 14, 1.6, 2.6, 7), ("table", 26, 60, 2.4, 1.8, 7)]

def main():
    W = np.load(sys.argv[1]); Z = W["Z"]
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(__file__), "..", "..", "sandboxes", "grey_garden")
    x0, y0 = int(MID[0] + X[0]), int(MID[1] + Y[0]); nx, ny = X[1] - X[0] + 1, Y[1] - Y[0] + 1
    G = Z[y0 + 460:y0 + 460 + ny, x0 + 640:x0 + 640 + nx].astype(float).copy()
    gx, gy = np.meshgrid(np.arange(nx) + X[0], np.arange(ny) + Y[0])
    def dseg(P, pts):
        d = np.full(P[0].shape, 1e9)
        for a, b in zip(pts[:-1], pts[1:]):
            a, b = np.array(a[:2], float), np.array(b[:2], float); v = b - a
            t = np.clip(((P[0] - a[0]) * v[0] + (P[1] - a[1]) * v[1]) / (v @ v), 0, 1)
            d = np.minimum(d, np.hypot(P[0] - a[0] - t * v[0], P[1] - a[1] - t * v[1]))
        return d
    ln = dseg((gx, gy), LANE); G -= 0.45 * np.clip(1 - (ln / (LANE_W * 0.9)) ** 2, 0, 1)      # the lane lies a little lower than its banks
    P = np.array(GAP, float); s_ = np.r_[0, np.cumsum(np.hypot(*np.diff(P[:, :2], axis=0).T))]; q = np.linspace(0, s_[-1], 160)
    gap = np.stack([np.interp(q, s_, P[:, k]) for k in range(4)], 1)
    dg = np.hypot(gx[..., None] - gap[:, 0], gy[..., None] - gap[:, 1]); i = dg.argmin(-1); d = dg.min(-1); half = gap[i, 3]
    G = np.where(d < half + 1.0, np.minimum(G, gap[i, 2] + np.clip(d - half, 0, 1) * 9), G)
    rim = (d >= half + 1.0) & (d < half + 3.0) & (gy < -27); G = np.where(rim, np.maximum(G, np.minimum(-5.2, -8.5 - (gy + 27) * 0.35)), G)      # its lips stand up to the terrace
    z = lambda x, y: float(G[int(round(y)) - Y[0], int(round(x)) - X[0]])
    sy, sx = np.gradient(G); slope = np.hypot(sx, sy)
    r = np.random.default_rng(12); S = []; kept = []
    way_pts = [(p[0], p[1]) for p in ROUTE]
    def free(x, y, rad, h):
        if not (X[0] + 3 < x < X[1] - 3 and Y[0] + 3 < y < Y[1] - 3): return False
        p = (np.array([x]), np.array([y]))
        if dseg(p, LANE)[0] < LANE_W * 0.5 + 0.7 + rad: return False
        if dseg(p, GAP)[0] < 3.2 + rad: return False
        if ((x - EELS[0]) / (EELS[2] + rad + 1)) ** 2 + ((y - EELS[1]) / (EELS[3] + rad + 1)) ** 2 < 1: return False
        if math.hypot(x - ROCK[0], y - ROCK[1]) < ROCK[2] + 5.0 + rad: return False        # room to hang round the station
        if math.hypot(x - THICKET[0], y - THICKET[1]) < THICKET[2] + 1.5 + rad: return False
        d = [math.hypot(x - a, y - b) for a, b in way_pts]                                   # under the turtle's way: low ones only
        if dseg(p, way_pts)[0] < 1.6 + rad and z(x, y) + h > ROUTE[int(np.argmin(d))][2] - 1.6: return False
        return all(math.hypot(x - a, y - b) > (rad + c) * 0.92 for a, b, c in kept) and slope[int(round(y)) - Y[0], int(round(x)) - X[0]] < 1.0
    def put(form, x, y, rad, h):
        S.append(["coral", {"form": form, "r": round(rad, 2), "h": round(h, 2), "seed": len(S) + 1}, [round(x, 2), round(y, 2), None], int(r.integers(360))]); kept.append((x, y, rad))
    # leaders by hand: the station, the thicket, a gate of two tables where the lane enters the bowl, a high one on each terrace
    put("bommie", ROCK[0], ROCK[1], ROCK[2], ROCK[3]); put("thicket", THICKET[0], THICKET[1], THICKET[2], THICKET[3])
    for x, y, rad, h in ((-17, 2.5, 2.4, 2.4), (-14, -15.5, 2.0, 1.9), (30, -14, 2.6, 2.2), (6, 24, 2.3, 2.0), (-10, -33, 2.4, 1.8)): put("table", x, y, rad, h)
    for x, y, rad, h in ((38, 12, 1.4, 3.4), (22, -30, 1.3, 2.8), (-10, 14, 1.2, 2.6)): put("pillar", x, y, rad, h)
    put(*DOOR); put("thicket", *ANEM)
    for q in WALL: put(*q)
    for x, y, zf, rad in WEDGED: S.append(["coral", {"form": "bommie", "r": rad, "h": 1.7, "seed": len(S) + 1}, [x, y, zf], int(r.integers(360))])
    # families: founders on the terrace edges (steep ground within 3 m below, flat under the foot)
    edge = np.zeros_like(G, bool)
    for dy in range(-3, 4):
        for dx in range(-3, 4): edge |= np.roll(np.roll(slope > 0.55, dy, 0), dx, 1)
    ok = np.argwhere(edge & (slope < 0.35) & (G < -2.2) & (np.hypot(gx, gy) < 62)); r.shuffle(ok)
    forms = [("table", 1.5, .95), ("thicket", 1.5, .65), ("dome", 1.2, .75), ("fan", 1.0, 1.25), ("pillar", .9, 2.0)]; fam = 0
    F = []
    for iy, ix in ok:
        x, y = float(ix + X[0]), float(iy + Y[0])
        if any(math.hypot(x - a, y - b) < 7.5 for a, b in F): continue
        form, R, hk = forms[(fam * 2 + int(r.integers(2))) % 5]; R *= r.uniform(.85, 1.25)
        if not free(x, y, R, R * hk): continue
        put(form, x, y, R, R * hk); F.append((x, y)); fam += 1
        for i in range(int(r.integers(4, 9))):
            a, q = r.uniform(0, 2 * math.pi), R * (1.5 + 2.6 * r.random() ** .7); k = r.uniform(.35, .7) * (1.15 - q / (R * 6)); f2 = form if r.random() < .75 else forms[int(r.integers(5))][0]
            if free(x + q * math.cos(a), y + q * math.sin(a), R * k, R * k * hk): put(f2, x + q * math.cos(a), y + q * math.sin(a), R * k, R * k * hk)
        if fam >= 60: break
    # low boulders along the lane's banks: they show where it goes
    L = np.array(LANE, float)
    for i in range(len(L) - 1):
        v = L[i + 1] - L[i]; n = np.array([-v[1], v[0]]) / np.hypot(*v)
        for t in np.arange(0.05, 1, 3.4 / np.hypot(*v)):
            for s in (-1, 1):
                rad = r.uniform(.25, .6); p = L[i] + v * t + n * s * (LANE_W * .5 + .8 + rad + r.uniform(0, 1.2))
                if r.random() < .6 and free(p[0], p[1], rad, rad * .7): put("dome", p[0], p[1], rad, rad * .7)
    # the eel bed: more of them towards its middle, never closer than their reach
    E = []
    while len(E) < 90:
        a, q = r.uniform(0, 2 * math.pi), math.sqrt(r.random()) ** 1.25; p = (EELS[0] + EELS[2] * q * math.cos(a), EELS[1] + EELS[3] * q * math.sin(a))
        if all(math.hypot(p[0] - a, p[1] - b) > .42 for a, b in E): E.append(p)
    D = []
    while len(D) < 44:
        a, q = r.uniform(0, 2 * math.pi), math.sqrt(r.random()) * THICKET[2] * 1.05
        D.append((round(THICKET[0] + q * math.cos(a), 2), round(THICKET[1] + q * math.sin(a), 2), round(THICKET[3] + r.uniform(.25, 1.5), 2)))
    W_ = []                                                                       # sweepers in the shade of the two jammed blocks
    for (x, y, zf, rad), m in zip(WEDGED, (26, 34)):
        for _ in range(m): W_.append([round(x + r.normal(0, .55), 2), round(y + r.normal(0, 1.1), 2), round(zf - .35 - abs(r.normal(0, .55)), 2)])
    r = np.random.default_rng(31)                                                  # its own draws: the families above stay where they were
    for form, x, y, R, h, n in ISLANDS:
        if not free(x, y, R, h): print("  island has no room", form, x, y); continue
        put(form, x, y, R, h); near = ["table", "dome", "fan", "thicket", "dome"]; a0 = r.uniform(0, 2 * math.pi)
        for i in range(n):                                                         # followers on one side mostly, lee of the leader, smaller outwards
            a, q = a0 + r.normal(0, 1.1), R * (1.35 + 1.9 * (i / n) ** .8) + r.uniform(0, .8); k = r.uniform(.30, .62) * (1.1 - .5 * i / n) * min(R, 2.6); f2 = near[(i + int(r.integers(2))) % 5]
            hk = {"table": .95, "dome": .75, "fan": 1.25, "thicket": .65}[f2]; px, py = x + q * math.cos(a), y + q * math.sin(a)
            if free(px, py, k, k * hk): put(f2, px, py, k, k * hk)
    P = {"schema": "sandbox-profile/1", "level": "kit-level/1", "id": "grey_garden", "swimmer": "girl", "hour": 11.0,
         "note": "Coral Garden of the open world map in plain grey, to test what she does there. Built by tools/blockout/garden_level.py; edit that, not this.",
         "map_middle": list(MID), "ground": {"file": "ground.b64", "nx": nx, "ny": ny, "x0": X[0], "y0": Y[0], "cell": 1.0},
         "spawn": {"at": [-84, -2, -11.6], "yaw": 104}, "lane": LANE, "station": list(ROCK), "landmark": list(WALL[1][1:]), "thicket": list(THICKET), "gap": [list(p) for p in GAP], "eel_bed": list(EELS), "shapes": S,
         "colonies": [{"kind": "eel", "species": "garden_eel", "label": "Garden eels", "second": "meeting a neighbour", "size": .7, "flow_deg": 90, "seed": 3, "at": [[round(a, 2), round(b, 2)] for a, b in E]},
                      {"kind": "fish", "species": "damselfish", "label": "Damselfish", "second": "fanning their eggs", "size": 1.0, "flow_deg": 90, "seed": 5, "coral": list(THICKET), "params": {"fid_m": 2.8, "wait_lo": .8, "wait_hi": 3.2, "rise_hl": .6, "trust_s": 32.0}, "at": [list(d) for d in D]},
                      {"kind": "roof", "species": "sweeper", "label": "Sweepers", "doing": "hanging in the shade", "size": .4, "flow_deg": 0, "seed": 8, "params": {"fid_m": 1.5, "wait_lo": .6, "wait_hi": 2.2, "rise_hl": .7}, "at": W_}],
         "visitors": [{"species": "turtle", "label": "Green turtle", "second": "stretching for its cleaners", "route": [list(p) for p in ROUTE], "station": STATION, "start_m": 0.0, "params": {"stay_s": 37.0}}]}
    # every coral family has its own few fish: founders that stand far from any other life get a small group, farthest first
    life = [(EELS[0], EELS[1]), (THICKET[0], THICKET[1]), (ROCK[0], ROCK[1]), (WEDGED[1][0], WEDGED[1][1])]; own = [k for k in kept[8:] if k[2] > 0.8]; n_ = 0
    while own:
        d = [min(math.hypot(k[0] - a, k[1] - b) for a, b in life) for k in own]; j = int(np.argmax(d))
        if d[j] < 19: break
        x, y, rad = own.pop(j); life.append((x, y)); h = next(q[1]["h"] for q in S if q[2][0] == round(x, 2) and q[2][1] == round(y, 2)); at = []
        for _ in range(14): a, q = r.uniform(0, 2 * math.pi), math.sqrt(r.random()) * rad * 1.2; at.append([round(x + q * math.cos(a), 2), round(y + q * math.sin(a), 2), round(h + r.uniform(.2, .9), 2)])
        P["colonies"].append({"kind": "fish", "species": "chromis", "label": "Chromis", "size": 1.0, "flow_deg": 90, "seed": 20 + n_, "coral": [round(x, 2), round(y, 2), round(rad, 2), h], "params": {"fid_m": 2.2, "wait_lo": .6, "wait_hi": 2.4, "rise_hl": .5}, "at": at}); n_ += 1
    print("small groups on far corals", n_)
    # the cleaners: they live on the station's top and hang where their guests stop, so the place shows what it is for before anyone comes
    at = []
    for _ in range(18): a, q = r.uniform(0, 2 * math.pi), .55 + .55 * r.random(); at.append([round(ROCK[0] + 1.15 * q * math.cos(a), 2), round(ROCK[1] + q * math.sin(a), 2), round(ROUTE[STATION][2] - z(ROCK[0], ROCK[1]) + r.uniform(-.35, .55), 2)])
    P["colonies"].append({"kind": "fish", "species": "cleaner", "label": "Cleaner fish", "doing": "waiting for a guest", "size": 1.0, "flow_deg": 90, "seed": 71, "coral": [ROCK[0], ROCK[1], 1.2, ROCK[3]], "params": {"fid_m": 1.3, "wait_lo": .5, "wait_hi": 1.6, "rise_hl": .5}, "at": at})
    # and the gap's door has its own, spilling a little into the mouth
    x, y, rad, h = DOOR[1:]; at = []
    for _ in range(22): a, q = r.uniform(0, 2 * math.pi), math.sqrt(r.random()) * 2.2; at.append([round(x - 1.0 + q * math.cos(a), 2), round(y - .6 + q * math.sin(a), 2), round(h + r.uniform(-.2, 1.2), 2)])
    P["colonies"].append({"kind": "fish", "species": "chromis", "label": "Chromis", "size": 1.0, "flow_deg": 90, "seed": 60, "coral": [x, y, rad, h], "params": {"fid_m": 2.2, "wait_lo": .6, "wait_hi": 2.4, "rise_hl": .5}, "at": at})
    # the low door in the wall, and the clownfish in their anemone
    for (x, y, rad, h), sp, lb, m, sd in ((WALL[0][1:], "chromis", "Chromis", 26, 61), (ANEM, "clownfish", "Clownfish", 6, 62)):
        at = []
        for _ in range(m): a, q = r.uniform(0, 2 * math.pi), math.sqrt(r.random()) * rad * 1.5; at.append([round(x + q * math.cos(a), 2), round(y + q * math.sin(a), 2), round(h + r.uniform(.05, .3 if sp == "clownfish" else 1.2), 2)])
        c = {"kind": "fish", "species": sp, "label": lb, "size": 1.0, "flow_deg": 90, "seed": sd, "coral": [x, y, rad, h], "params": {"fid_m": 2.2, "wait_lo": .6, "wait_hi": 2.4, "rise_hl": .5}, "at": at}
        if sp == "clownfish": c.update(size=.6, second="tucking into the anemone", params={"fid_m": 1.2, "wait_lo": .5, "wait_hi": 1.8, "rise_hl": .5, "trust_s": 16.0})
        P["colonies"].append(c)
    # what the rim is for: a big ray feeding in slow loops in the canyon's mouth, as they do for hours; now and then it leaves and comes back
    ray, c_, ax_ = [[118, -90, -15], [94, -84, -14]], (66, -66), math.radians(-48)
    for i in range(12 * 6 + 1):
        a = math.pi * 2 * i / 6; u, v = 9.5 * math.cos(a), 5.5 * math.sin(a); ray.append([round(c_[0] + u * math.cos(ax_) - v * math.sin(ax_), 1), round(c_[1] + u * math.sin(ax_) + v * math.cos(ax_), 1), round(-10.2 + 2.4 * math.sin(a + 2.2), 1)])
    ray += [[92, -86, -13], [118, -96, -15]]; print("ray's least room under it", round(min(q[2] - z(q[0], q[1]) for q in ray if q[0] < 85), 1))
    P["visitors"].append({"species": "manta", "label": "Manta ray", "on_way": "looping through its food", "doing": "looping through its food", "second": "rolling to show its belly", "rolls": True, "station": len(ray) - 2, "start_m": 60.0, "params": {"notice_m": 26.0, "trust_s": 30.0, "stay_s": 0.2, "away_s": 6.0, "cruise": 1.7, "brake": .5, "fid_m": 3.0, "hold_trust": 2.0}, "route": ray})
    P["schools"] = [{"species": "lagoon_baitfish", "at": [8, 6, -5.2], "count": 120, "seed": 4}, {"species": "lagoon_baitfish", "at": [57, -67, -7.5], "count": 60, "seed": 7}]
    os.makedirs(out, exist_ok=True); json.dump(P, open(os.path.join(out, "profile.json"), "w"), separators=(",", ":"))
    open(os.path.join(out, "ground.b64"), "w").write(base64.b64encode(np.round(G * 100).astype("<i2").tobytes()).decode())
    print("shapes", len(S), "families", len(F), "floor at spawn", z(-84, -2), "bed", z(EELS[0], EELS[1]), "station", z(ROCK[0], ROCK[1]), "thicket", z(THICKET[0], THICKET[1]))
    for p in ROUTE: print("  way", p, "ground", round(z(p[0], p[1]), 1), "clear", round(p[2] - z(p[0], p[1]), 1))
if __name__ == "__main__": main()
