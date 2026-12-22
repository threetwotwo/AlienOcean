#!/usr/bin/env python3
"""Writes the grey cave level: the Blue Hole and the Cathedral of Light under it (sandboxes/grey_cathedral), as a kit-level/1 record.
The rock is Gary's locked cave rock (world/caves/rift build_r16/standin_v18b), thinned, never re-shaped; the ground is the open world
map's (plans/open_world_map/src/world.py, version 3.4 or later: a shallow cay carries the mouth). What stands and lives in it is laid out
here, from the chamber plan (world/caves/rift/plan/layout/plan_B.json: beam mound, shark shelf, night sky, cold spring, three ways on).
Usage: cave_level.py <world.npz> <hall_thin.npz: p, i = the thinned rock, map metres> [out dir]
  hall_thin.npz: weld + collapse to about 60,000 triangles of the tiles inside BOX (Blender's decimate; see README of the sandbox)."""
import base64, gzip, json, math, os, sys
import numpy as np
MID = (20.0, 35.0)                                # the record's middle = the Blue Hole's
X, Y = (-82, 80), (-69, 100)                      # ground cut out, from the middle
BOX = (-61.5, 99.5, -33.5, 105.5)                 # rock kept, map metres (x0, x1, y0, y1)

def main():
    W = np.load(sys.argv[1]); Z = W["Z"]; R = np.load(sys.argv[2]); p, tri = R["p"].astype(float), R["i"]
    out = sys.argv[3] if len(sys.argv) > 3 else os.path.join(os.path.dirname(__file__), "..", "..", "sandboxes", "grey_cathedral"); os.makedirs(out, exist_ok=True)
    mouth = json.load(open("/mnt/project-files/plans/open_world_map/src/blue_hole_mouth.json"))
    nx, ny = X[1] - X[0] + 1, Y[1] - Y[0] + 1; x0, y0 = int(MID[0] + X[0]), int(MID[1] + Y[0])
    G = Z[y0 + 460:y0 + 460 + ny, x0 + 640:x0 + 640 + nx].astype(float).copy()
    gx, gy = np.meshgrid(np.arange(nx) + X[0], np.arange(ny) + Y[0]); hr = np.hypot(gx, gy); th = np.degrees(np.arctan2(gy, gx)) % 360
    foot = np.array(mouth["foot_r_z"] + mouth["foot_r_z"][:1]); hx = np.arange(0, 361, mouth["step_deg"])
    HF = np.interp(th, hx, foot[:, 0])
    G16 = np.round(G * 100).astype("<i2"); G16[hr < HF - 1.2] = -32768          # the mouth: no ground inside the rock's lip
    open(os.path.join(out, "ground.b64"), "w").write(base64.b64encode(G16.tobytes()).decode())
    z = lambda x, y: float(G[int(round(y)) - Y[0], int(round(x)) - X[0]])
    # the rock, from the middle; normals weighted by area
    q = p - np.array([MID[0], MID[1], 0]); n = np.zeros_like(q); f = np.cross(q[tri[:, 1]] - q[tri[:, 0]], q[tri[:, 2]] - q[tri[:, 0]])
    for k in range(3): np.add.at(n, tri[:, k], f)
    n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
    # the ways on (west to the Glow Grotto, east to the Curtain Hall, south to the Drowned Pillars) end at a flat door here
    b = np.array(BOX) - np.array([MID[0], MID[0], MID[1], MID[1]]); quads = []
    for (ax, at, lo, hi, z0, z1, s) in ((0, b[0] + .6, -25, 12, -40, -8, 1), (0, b[1] - .6, -12, 71, -47, -6, -1), (1, b[2] + .6, -36, 4, -46, -10, 1), (1, b[3] - .6, 30, 80, -40, -4, -1)):
        c = [(lo, z0), (hi, z0), (hi, z1), (lo, z1)]; v = np.array([(at, u, w) if ax == 0 else (u, at, w) for u, w in c]); nn = np.array([s, 0, 0] if ax == 0 else [0, s, 0], float)
        t = [[0, 1, 2], [0, 2, 3]] if np.dot(np.cross(v[1] - v[0], v[2] - v[0]), nn) > 0 else [[0, 2, 1], [0, 3, 2]]; quads.append((v, np.tile(nn, (4, 1)), np.array(t)))
    for v, m, t in quads: tri = np.vstack([tri, t + len(q)]); q = np.vstack([q, v]); n = np.vstack([n, m])
    assert len(q) < 65536 and np.abs(q).max() < 327
    raw = np.array([len(q), len(tri)], "<i4").tobytes() + np.round(q * 100).astype("<i2").tobytes() + np.round(n * 127).astype("i1").tobytes() + tri.astype("<u2").tobytes()
    open(os.path.join(out, "rock.b64"), "w").write(base64.b64encode(gzip.compress(raw, 9)).decode())
    # roof and floor of the hall by vertical rays, for what sits on them
    tv = q[tri]; lo2, hi2 = tv[:, :, :2].min(1), tv[:, :, :2].max(1)
    def ray(x, y):
        k = np.where((lo2[:, 0] <= x) & (hi2[:, 0] >= x) & (lo2[:, 1] <= y) & (hi2[:, 1] >= y))[0]; a, b_, c = tv[k, 0], tv[k, 1], tv[k, 2]
        D = (b_[:, 1] - c[:, 1]) * (a[:, 0] - c[:, 0]) + (c[:, 0] - b_[:, 0]) * (a[:, 1] - c[:, 1]); D = np.where(abs(D) < 1e-9, 1e-9, D)
        u = ((b_[:, 1] - c[:, 1]) * (x - c[:, 0]) + (c[:, 0] - b_[:, 0]) * (y - c[:, 1])) / D; v = ((c[:, 1] - a[:, 1]) * (x - c[:, 0]) + (a[:, 0] - c[:, 0]) * (y - c[:, 1])) / D
        m = (u >= 0) & (v >= 0) & (u + v <= 1); return np.sort(u[m] * a[m, 2] + v[m] * b_[m, 2] + (1 - u[m] - v[m]) * c[m, 2])
    def hall(x, y, at=-32.0):                                   # the open span that holds height `at`: (floor, roof)
        h = ray(x, y); lo_, hi_ = h[h < at], h[h > at]; return (float(lo_[-1]) if len(lo_) else None, float(hi_[0]) if len(hi_) else None)
    r = np.random.default_rng(3); C = []
    # 1 the ring: fish stream over the lip, so the mouth is seen before the hole is
    S = [{"species": "lagoon_baitfish", "at": [2, 16, -5.5], "count": 160, "seed": 4}, {"species": "lagoon_baitfish", "at": [-6, -4, -20], "count": 120, "seed": 9}]
    # 2 the beam: a cloud of glassy sweepers in the light over the mound
    B = (4.9, -6.6); at = [[round(B[0] + r.normal(0, 2.3), 2), round(B[1] + r.normal(0, 2.3), 2), round(-39.3 + r.normal(0, 1.1), 2)] for _ in range(150)]
    C.append({"kind": "roof", "species": "glassy_sweeper", "label": "Glassy sweepers", "doing": "hanging in the light", "size": .5, "flow_deg": 0, "seed": 11, "params": {"fid_m": 1.6, "wait_lo": .4, "wait_hi": 1.6, "rise_hl": .8}, "at": at})
    # 3 the dim west edge: whitetips asleep on the sand; one lost tooth among them
    sh = []
    for dx, dy in ((-40, -12), (-43.5, -9), (-38, -8), (-41.5, -16), (-36.5, -14.5)):
        fl = hall(dx, dy)[0]; sh.append([dx, dy, round(fl + .05, 2)])
    C.append({"kind": "rest", "species": "whitetip", "label": "Whitetip reef sharks", "doing": "asleep on the sand", "second": "watching her with one eye", "size": 1.6, "flow_deg": 90, "seed": 5, "away": [6, 34, 6], "params": {"fid_m": 5.0, "still_k": .35, "hide_hl": 1.1, "rise_hl": 2.6, "wait_lo": 9, "wait_hi": 14, "notice_m": 16, "trust_s": 26}, "at": sh})
    ty = hall(-39.5, -11)[0]; I = [{"species": "whitetip", "label": "Whitetip reef shark", "what": "lost tooth", "at": [-39.4, -10.6, round(ty + .05, 2)]}]
    # 4 the night sky: points of light on the roof, far from the hole
    gl = []
    while len(gl) < 520:
        a, d = r.uniform(0, 2 * math.pi), r.uniform(26, 62); x, y = d * math.cos(a), d * math.sin(a)
        if not (b[0] + 4 < x < b[1] - 4 and b[2] + 4 < y < b[3] - 4): continue
        fl, rf = hall(x, y)
        if fl is None or rf is None or rf - fl < 8 or rf > -9: continue
        gl.append([round(x, 2), round(y, 2), round(rf - .06, 2)])
    C.append({"kind": "glow", "species": "ostracod", "label": "Living lights", "doing": "glowing on the roof", "size": .10, "seed": 21, "params": {"fid_m": 7.0, "calm_v": .8, "still_k": .1, "hide_hl": .5, "rise_hl": 1.6, "wait_lo": 2, "wait_hi": 6, "notice_m": 15, "trust_s": 15, "trust_loss": .8}, "at": gl})
    # 5 the cold spring: one old fish in the pit
    fl = hall(16, -35, -45)[0]; C.append({"kind": "rest", "species": "coelacanth", "label": "Coelacanth", "doing": "standing on its head in the cold water", "size": 1.8, "flow_deg": 180, "seed": 31, "away": [-14, 6, 3], "params": {"fid_m": 6.0, "still_k": .3, "hide_hl": 1.4, "rise_hl": 3, "wait_lo": 14, "wait_hi": 20, "notice_m": 14, "trust_s": 24}, "at": [[16, -35, round(fl + 1.2, 2)]]})
    # the way down is shown, and the way up is given: a ray comes over the lip, winds down into the hall, feeds in the light, and climbs out again
    ro = [[14, 62, -4], [10, 44, -2.6 + 0.2], [6, 26, -3.2]]
    ro = [[14, 66, -5.0], [11, 48, -3.2], [6, 30, 0.0], [2, 15, -5.0]]; ro[2][2] = round(z(6, 30) + 1.6, 1)
    N1 = 2; r1 = 10.5
    for k in range(N1 * 8 + 1): a = math.radians(95) - 2 * math.pi * k / 8; ro.append([round(r1 * math.cos(a), 1), round(r1 * math.sin(a), 1), round(-7.0 - 21.0 * k / (N1 * 8), 1)])
    loop = len(ro)
    for k in range(5 * 8): a = math.radians(95) - 2 * math.pi * (k + 1) / 8; ro.append([round(2 + 10 * math.cos(a), 1), round(10 * math.sin(a), 1), round(-28 + 1.5 * math.sin(a * .5), 1)])
    for k in range(12): a = math.radians(95) - 2 * math.pi * (k + 1) / 8; ro.append([round(r1 * math.cos(a), 1), round(r1 * math.sin(a), 1), round(-28.0 + 23.0 * k / 11, 1)])
    ro += [[-14.7, -20.2, -1.8], [-20.5, -28.3, -2.6], [-31, -44, -5.0]]                 # out by the low gate in the ring, south-west: 11 m wide, 3 m deep in the locked rock
    V = [{"species": "manta", "label": "Manta ray", "on_way": "winding through the hole", "doing": "winding through the hole", "second": "rolling to show its belly", "rolls": True, "station": len(ro) - 2, "start_m": 4.0,
          "params": {"notice_m": 24, "trust_s": 26, "stay_s": .2, "away_s": 8, "cruise": 2.2, "slow": .9, "ride_v": 3.4, "fid_m": 2.6, "hold_trust": .45, "linger_m": 5, "wait_m": 7, "calm_s": 9, "brake": .5}, "route": ro}]
    prof = {"schema": "sandbox-profile/1", "level": "kit-level/1", "id": "grey_cathedral", "hour": 11.0, "roofed": True, "cave": {"dark": 0.10, "clear": 0.3, "pool": {"at": [2, 0, -34], "r": 16, "k": 0.5, "reach": 85}},
            "note": "The Blue Hole and the great hall under it in plain grey, in Gary's locked cave rock. Built by tools/blockout/cave_level.py; edit that, not this.",
            "map_middle": list(MID), "ground": {"file": "ground.b64", "nx": nx, "ny": ny, "x0": X[0], "y0": Y[0], "cell": 1.0}, "spawn": {"at": [6, 78, -6.0], "yaw": 184},
            "shapes": [["rock", {"file": "rock.b64"}, [0, 0, 0], 0]], "colonies": C, "items": I, "visitors": V, "schools": S,
            "ways": {"west": [-58, -11, -21], "east": [64, 29, -26], "south": [-13.5, -55, -31]}}
    json.dump(prof, open(os.path.join(out, "profile.json"), "w"), separators=(",", ":"))
    print("rock", len(q), len(tri), "file", os.path.getsize(os.path.join(out, "rock.b64")) // 1000, "kB; ground at start", round(z(6, 78), 1), "sharks", sh, "tooth", I[0]["at"], "spring", fl, "lights", len(gl), "ray over the lip", ro[2], ro[-2], "loops start", loop)

main()
