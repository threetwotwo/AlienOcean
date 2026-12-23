#!/usr/bin/env python3
"""Writes the grey "coral trees" level: in from the canyons over bare sand, under crowns that close over her, to the old stump beside the one gap in the
roof; up through the gap, over the crowns, down the Long Wall into the low cave at its foot, and out along a long quiet glide (sandboxes/grey_trees), as a
kit-level/1 record. The ground is the open world map's (plans/open_world_map/src/world.py, 3.13); the trees are Gary's own pink coral trees, unchanged in
shape (assets/world/island_r14/coral_heads.bin, the far mesh), placed and sized for this level; wall, cave and stump are grown here (grey_rock.py).
Usage: trees_level.py <world.npz> <coral_heads.bin> [out dir]      needs numpy, scipy, scikit-image"""
import base64, json, math, os, struct, sys
import numpy as np
from scipy.ndimage import distance_transform_edt, gaussian_filter, label, map_coordinates, median_filter
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from grey_rock import CELL, SAND, mesh, noise, normals, smax, stone, write_rock
MID = (-5.0, -132.0)
X, Y = (-112, 106), (-60, 66)                     # ground cut out, from the middle
# x, y, which tree, size, turn. Six stand round the gap and their crowns nearly touch; the others grow smaller and further apart on both ways out, so the roof closes and opens slowly
TREES = [(-28, -124, 0, 1.35, .4), (-4, -108, 3, 1.25, 1.9), (-54, -110, 1, 1.35, 3.1), (-23, -149, 7, 1.15, .2), (-51, -141, 4, 1.35, 2.0), (4, -136, 8, 1.3, 4.0),
         (25, -117, 14, 1.0, 1.2), (35, -142.5, 17, .95, 5.9), (-80, -127, 2, .9, 5.1), (-106, -111, 10, .75, 2.6), (54, -124, 19, .8, .7)]
STUMP = dict(at=(-15.5, -127.0), r=2.7, h=2.7)    # a tree that died long ago, worn down to a table: the perch. Its back is to the biggest trunk, before it lies the light
CAVE = dict(at=(48.0, -167.5), half=(10.5, 7.0), floor=-19.6, roof=-13.4)      # low and wide, under the Long Wall
WINDOW = dict(x=47.0, half=7.5, high=-15.6)       # its north side is one low wide mouth: from inside the trees stand in it
BACK = dict(a=(41.0, -167.0, -17.4), b=(26.0, -165.5, -16.6), r=2.5)      # and a way out at the wall's west end
BLOCK = dict(at=(52.5, -147.0), r=4.4, h=4.4)     # fell off the wall: it hides the cave from the way in, and she comes down between the two
SUN = (.155, .189)                                # how far its light moves east and north per metre down, at 11 (sky_clock.gd, refracted)

def trees(path):                                  # the far meshes, whole trees, foot at 0, biggest first (the order of plans/open_world_map/src/lib.py)
    b = open(path, "rb").read(); n = struct.unpack_from("<I", b, 4)[0]; o = 8; V, F, k = [], [], 0
    for _ in range(n):
        lod, _, _, nv, nt = struct.unpack_from("<iiiII", b, o); o += 20; v = np.frombuffer(b, "<f4", nv * 3, o).reshape(-1, 3); o += nv * 24; f = np.frombuffer(b, "<u4", nt * 3, o).reshape(-1, 3); o += nt * 12 + nv * 4 + nv + (4 - nv % 4) % 4
        if lod == 1: V.append(v); F.append(f + k); k += nv
    V, F = np.concatenate(V), np.concatenate(F); q, inv = np.unique(np.round(V * 500).astype(np.int64), axis=0, return_inverse=True); f = inv.ravel()[F]; q = q / 500.0
    lab = connected_components(coo_matrix((np.ones(len(f) * 2), (np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]])), shape=(len(q),) * 2), directed=False)[1]; cnt = np.bincount(lab[inv.ravel()]); f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]; out = []
    for L in np.argsort(-cnt)[:60]:
        if cnt[L] < 800: break
        m = lab == L; w = q[m]
        if np.ptp(w[:, 2]) < 4: continue
        low = w[w[:, 2] < w[:, 2].min() + 1.2].mean(0); mp = np.full(len(q), -1); mp[m] = np.arange(m.sum()); out.append((w - [low[0], low[1], w[:, 2].min()], mp[f[m[f[:, 0]]]]))
    return out

def main():
    W = np.load(sys.argv[1]); Z = W["Z"].astype(float); lib = trees(sys.argv[2]); out = sys.argv[3] if len(sys.argv) > 3 else os.path.join(os.path.dirname(__file__), "..", "..", "sandboxes", "grey_trees"); os.makedirs(out, exist_ok=True)
    at = lambda A, x, y: map_coordinates(A, [np.asarray(y) + 460.0, np.asarray(x) + 640.0], order=1); G = Z.copy(); yy, xx = np.mgrid[-460:Z.shape[0] - 460, -640:Z.shape[1] - 640].astype(float)
    # ---- 1 the sand: the map's small lumps and single posts go inside the hall; what is over her is trees, what is under her is calm -----------
    k = np.clip((1.12 - np.hypot((xx + 18) / 100, (yy + 131) / 24)) / .22, 0, 1); calm = gaussian_filter(median_filter(G, 13), 2.0); G = (1 - k) * G + k * np.minimum(calm, -17.5)
    foot = lambda x, y: float(at(G, [x], [y])[0])
    # ---- 2 the trees ---------------------------------------------------------------------------------------------------------------------------
    wood, cover = [], np.zeros((256, 256), bool)                                                      # cover: seen from above, half a metre a cell, from (-78, -186)
    for x, y, i, s, a in TREES:
        v, t = lib[i]; c_, s_ = math.cos(a), math.sin(a); v = v @ np.array([[c_, s_, 0], [-s_, c_, 0], [0, 0, 1]]) * s + [x, y, foot(x, y) - .5]; wood.append((v, normals(v, t), t)); hi = v[t].mean(1); hi = hi[hi[:, 2] > foot(x, y) + 3]
        ij = ((hi[:, :2] - [-78, -186]) / .5).astype(int); m = ((ij >= 0) & (ij < 256)).all(1); cover[ij[m, 1], ij[m, 0]] = True
        print("tree", i, "at", (x, y), "sand %.1f" % foot(x, y), "top %.1f" % v[:, 2].max(), "reach %.1f" % np.hypot(v[:, 0] - x, v[:, 1] - y).max())
    free = distance_transform_edt(~cover) * .5; gy, gx = np.mgrid[0:256, 0:256] * .5; near = np.hypot(gx - 78 + 13, gy - 186 + 133) < 14; q = np.unravel_index(np.where(near, free, 0).argmax(), free.shape); gap = (float(gx[q]) - 78, float(gy[q]) - 186); gap_r = float(free[q])
    hall = np.hypot((gx - 78 + 24) / 38, (gy - 186 + 129) / 26) < 1; print("the gap in the roof", gap, "radius %.1f" % gap_r, "roof over the hall %.0f %%" % (100 * (free[hall] < 1.2).mean()))
    top = -10.0; d_ = top - foot(*gap); lit = (gap[0] + SUN[0] * d_, gap[1] + SUN[1] * d_)                # where the sun through it falls on the sand
    # ---- 3 the stump ---------------------------------------------------------------------------------------------------------------------------
    sx, sy = STUMP["at"]; z0 = foot(sx, sy); ax, ay, az = np.arange(sx - 6, sx + 6, CELL), np.arange(sy - 6, sy + 6, CELL), np.arange(z0 - 1.5, z0 + 5, CELL); PX, PY, PZ = np.meshgrid(ax, ay, az, indexing="ij"); n1 = noise(PX.shape, 6, 70)
    ang = np.arctan2(PY - sy, PX - sx); d = np.hypot(PX - sx, PY - sy); h = PZ - z0; root = .9 * np.clip(1 - h / 1.8, 0, 1) ** 1.6 * (1 + .55 * np.sin(5 * ang + .7)); st = np.minimum(STUMP["r"] * (1 - .05 * h) + root + .25 * n1 - d, STUMP["h"] + .10 * n1 - .05 * np.clip(d - 1.2, 0, 9) ** 2 - h)
    snag = np.minimum(.95 - np.hypot(PX - sx + 1.7 + .12 * h, PY - sy - 1.0), STUMP["h"] + 1.3 - h + .3 * n1); stump = [mesh(smax(st, snag, .5), (ax[0], ay[0], az[0]))]      # one broken shoulder left at its back, to lean on
    bx, by = BLOCK["at"]; zb = min(foot(bx, by), -19.0); ax, ay, az = np.arange(bx - 10, bx + 10, CELL), np.arange(by - 7, by + 7, CELL), np.arange(zb - 2, zb + 7, CELL); PX, PY, PZ = np.meshgrid(ax, ay, az, indexing="ij"); n1 = noise(PX.shape, 7, 71); u, v = PX - bx, (PY - by) * 1.7
    h = PZ - zb; block = np.minimum(BLOCK["r"] + .5 * n1 - .25 * h - (np.abs(u) ** 3 + np.abs(v) ** 3) ** (1 / 3), BLOCK["h"] + .4 * n1 + .16 * u - h); stump.append(mesh(block, (ax[0], ay[0], az[0])))      # tilted, as it landed
    # ---- 4 the end of the Long Wall and the low cave in it --------------------------------------------------------------------------------------
    ax, ay, az = np.arange(18, 72, CELL), np.arange(-184, -146, CELL), np.arange(-26, 1, CELL); PX, PY, PZ = np.meshgrid(ax, ay, az, indexing="ij"); sh = PX.shape; n1, n2, n3 = noise(sh, 12, 80), noise(sh, 5, 81), noise(sh, 24, 82); beds = .5 * np.sin(PZ * .85 + n3) + .25 * np.sin(PZ * 2.0 + 1.3 * n3)
    wall = np.where(Z > -15.5, Z, -30.0); wall = gaussian_filter(wall, 1.1); body = at(wall, PX + .7 * n1, PY + .5 * n1 + beds * .9) - PZ; body = np.where(PZ < -15, np.maximum(body, at(wall, PX + .7 * n1, PY + .5 * n1 + beds * .9) + 16.0), body)
    (cx, cy), (ha, hb) = CAVE["at"], CAVE["half"]; zc, hz = (CAVE["floor"] + CAVE["roof"]) / 2, (CAVE["roof"] - CAVE["floor"]) / 2; e = 2.6
    room = (1 - (np.abs((PX - cx) / ha) ** e + np.abs((PY - cy) / hb) ** e + np.abs((PZ - zc) / (hz + .5)) ** e) ** (1 / e)) * 6 + n1 * .45 + beds * .4
    mouth = np.minimum(np.minimum(WINDOW["half"] + n1 * .7 - np.abs(PX - WINDOW["x"]), WINDOW["high"] + .35 * n2 - .02 * (PX - WINDOW["x"]) ** 2 - PZ), PY - cy); a, b = np.array(BACK["a"]), np.array(BACK["b"]); u = np.clip(((np.stack([PX, PY, PZ], -1) - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1.6)
    lane = BACK["r"] + .25 * n2 + .25 * beds - np.sqrt((PX - a[0] - u * (b - a)[0]) ** 2 + (PY - a[1] - u * (b - a)[1]) ** 2 + ((PZ - a[2] - u * (b - a)[2]) * .95) ** 2); void = smax(smax(room, mouth, 1.0), lane, .8)
    pillar = 1.1 + .8 * np.minimum(np.abs(PZ - zc) / hz, 1.4) ** 3 + .2 * n1 - np.hypot(PX - 43.6, PY + 161.5); void = np.minimum(void, -pillar)      # one pillar stands in the window
    void = np.minimum(void, PZ - CAVE["floor"] - .12 * n1 * 0); solid = np.minimum(body, -void); solid = np.minimum(solid, np.minimum(np.minimum(PX - ax[0] - 1, ax[-1] - 1 - PX), np.minimum(PY - ay[0] - 1, ay[-1] - 1 - PY)))
    lab, _ = label(solid > 0); solid = np.where((lab == np.bincount(lab[lab > 0]).argmax()) | (solid <= 0), solid, -.3); rv, rn, rt = mesh(solid, (ax[0], ay[0], az[0]))
    wet = (void > 0) & (body > 0); fp = wet.any(2); near = distance_transform_edt(~fp) * CELL
    for i in range(int(ax[0]) + 1, int(ax[-1])):
        for j in range(int(ay[0]) + 1, int(ay[-1])):
            ii, jj = int((i - ax[0]) / CELL), int((j - ay[0]) / CELL); col = solid[ii, jj] > 0; g_ = G[j + 460, i + 640]; rim = min(ax[-1] - i, j - ay[0])
            if near[ii, jj] < 1.6: G[j + 460, i + 640] = CAVE["floor"] + SAND + .06 * max(0, 40 - i) + .5 * (near[ii, jj] > 0) * 0
            elif col.any():
                t0 = az[np.nonzero(col)[0].max()]; k_ = np.clip((7 - rim) / 5, 0, 1); low = CAVE["floor"] - 1.0 if near[ii, jj] < 7 or t0 < -14 else t0 - .8; G[j + 460, i + 640] = (1 - k_) * low + k_ * max(g_, t0 + .3)      # its rim dives under the wall's own ground
            elif near[ii, jj] < 9: k_ = np.clip((near[ii, jj] - 1.6) / 7.4, 0, 1); G[j + 460, i + 640] = (1 - k_) * (CAVE["floor"] + SAND + .06 * max(0, 40 - i)) + k_ * min(g_, -16.4 if i < 30 else -18.8)      # the sand runs in at both doors without a step
    # ---- write ---------------------------------------------------------------------------------------------------------------------------------
    nx, ny = X[1] - X[0] + 1, Y[1] - Y[0] + 1; x0, y0 = int(MID[0] + X[0]), int(MID[1] + Y[0]); g = G[y0 + 460:y0 + 460 + ny, x0 + 640:x0 + 640 + nx]; open(os.path.join(out, "ground.b64"), "w").write(base64.b64encode(np.round(g * 100).astype("<i2").tobytes()).decode())
    print("trees", write_rock(wood[:6], os.path.join(out, "trees_a.b64"), MID), write_rock(wood[6:], os.path.join(out, "trees_b.b64"), MID), "stump", write_rock(stump, os.path.join(out, "stump.b64"), MID), "wall", write_rock([(rv, rn, rt)], os.path.join(out, "wall.b64"), MID))
    l = lambda x, y, z: [round(float(x) - MID[0], 2), round(float(y) - MID[1], 2), round(float(z), 2)]; r = np.random.default_rng(12); C = []; SH = [["rock", {"file": f_}, [0, 0, 0], 0] for f_ in ("trees_a.b64", "trees_b.b64", "stump.b64", "wall.b64")]; soft = {"fid_m": 1.6, "wait_lo": .4, "wait_hi": 1.6, "rise_hl": .8}
    def cloud(c, sd, n, sp, lab_, doing, seed): C.append({"kind": "roof", "species": sp, "label": lab_, "doing": doing, "size": .5, "flow_deg": 0, "seed": seed, "params": soft, "at": [l(c[0] + r.normal(0, sd[0]), c[1] + r.normal(0, sd[1]), c[2] + r.normal(0, sd[2])) for _ in range(n)]})
    crown = lambda k_: wood[k_][0][:, 2].max(); cloud((-20.5, -121.0, foot(-28, -124) + 6.0), (1.8, 1.6, .5), 44, "soldierfish", "Soldierfish", "waiting in the big tree's shade for the evening", 51)
    cloud((-4, -108, crown(1) + 1.0), (3.6, 3.2, .5), 50, "chromis", "Blue-green chromis", "feeding over their tree", 52); cloud((gap[0] + 5, gap[1] - 3, -5.4), (4.0, 2.4, .6), 56, "fusilier", "Fusiliers", "feeding in the current over the crowns", 53)
    cloud((cx + 4.0, cy + 1.0, -15.6), (1.9, 1.6, .7), 80, "glassy_sweeper", "Glassy sweepers", "hanging in the low cave", 54)
    gr = l(cx + 5.4, cy - 2.6, CAVE["floor"] + .5); C.append({"kind": "rest", "species": "peacock_grouper", "label": "Peacock grouper", "doing": "lying under the wall", "second": "it lifts its fins and settles again", "size": .9, "flow_deg": 90, "seed": 6, "away": [6, -2, 1], "params": {"fid_m": 2.6, "still_k": .35, "hide_hl": 1.4, "rise_hl": 2.6, "wait_lo": 8, "wait_hi": 12, "notice_m": 10, "trust_s": 16}, "at": [gr]})
    tip = l(cx - 2.0, cy - 3.6, CAVE["floor"] + .4); trail = [[round(x_ - MID[0], 1), round(y_ - MID[1], 1), w_] for x_, y_, w_ in [(94, -112, 3), (70, -116, 3), (44, -122, 3.2), (20, -127, 3.4), (0, -122.5, 3.4), (-14, -119.5, 3.2), (-30, -135, 3.2), (-48, -126, 3.4), (-70, -118, 3.2), (-92, -122, 3)]]
    prof = {"schema": "sandbox-profile/1", "level": "kit-level/1", "id": "grey_trees", "hour": 11.0, "roofed": True, "cave": {"dark": .50, "clear": .3, "pools": [{"at": l(*lit, foot(*lit) + .6), "r": gap_r, "k": .5, "reach": 22}, {"at": l(cx, cy + 9, -18.4), "r": 4.0, "k": .35, "reach": 20, "fill": -.07, "fill_m": 13}]},
            "note": "The coral trees from the open world map in plain grey: hall under the crowns, stump, gap, Long Wall, low cave. Built by tools/blockout/trees_level.py; edit that, not this.", "map_middle": list(MID),
            "ground": {"file": "ground.b64", "nx": nx, "ny": ny, "x0": X[0], "y0": Y[0], "cell": 1.0, "trail": trail}, "spawn": {"at": l(72, -117, foot(72, -117) + 3.4), "yaw": 275}, "shapes": SH, "colonies": C, "visitors": [], "schools": [],
            "items": [{"species": "peacock_grouper", "label": "Pink coral tree", "what": "broken tip", "at": tip}],
            "perch": {"at": l(sx + .4, sy - .3, z0 + STUMP["h"]), "r": 2.0, "faces": l(*lit, foot(*lit) + .4), "note": "level, 2.7 m over the sand; free of rock and animals for the night cast"}, "gap": l(*gap, -9.0), "gap_r": round(gap_r, 1), "lit": l(*lit, foot(*lit) + .4),
            "trunks": [l(x_, y_, foot(x_, y_) + 3) for x_, y_, *_ in TREES], "wall_top": l(47, -160, -3.0), "window": l(WINDOW["x"] + 2, -159.0, -17.4), "low_cave": l(cx, cy, -16.8), "back": l(*BACK["b"]), "tip": tip}
    json.dump(prof, open(os.path.join(out, "profile.json"), "w"), separators=(",", ":")); print({k_: prof[k_] for k_ in ("perch", "gap", "gap_r", "lit", "window", "low_cave", "back", "spawn")}, "kB", {f_: os.path.getsize(os.path.join(out, f_)) // 1000 for f_ in sorted(os.listdir(out))})

main()
