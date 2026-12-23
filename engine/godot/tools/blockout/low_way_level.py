#!/usr/bin/env python3
"""Writes the grey "low way" level: from the floor of the great canyon by a crack in the reef into the First Cave and up the Chimney
(sandboxes/grey_low_way), as a kit-level/1 record. The ground is the open world map's (plans/open_world_map/src/world.py, 3.10 or later: `Zin` =
the floor she swims over, `Z` = the same with the roofs on). The two rooms with a roof are grown here as one solid minus one void, from
the cut-open picture of the First Cave (plans/open_world_map/INSIDE.md) and the real line of the crack (low.json).
Usage: low_way_level.py <world.npz> <low.json> [out dir]      needs numpy, scipy, scikit-image"""
import base64, json, math, os, sys
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates, median_filter, percentile_filter, minimum_filter, distance_transform_edt, label
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import grey_rock
from grey_rock import CELL, SAND, bed, mesh, noise, smax, stone, write_rock
MID = (240.0, -112.0)
X, Y = (-140, 138), (-62, 66)                     # ground cut out, from the middle
CAVE = dict(at=(258.0, -131.0), half=(14.0, 9.6), floor=-19.6, roof=-4.8, seat=-11.2)
NARROW = {"from": 90, "to": 168, "wide": [[78, 4.5], [90, 3.6], [100, 1.75], [120, 1.55], [128, 1.5], [137, 1.3], [145, 1.5], [158, 3.1], [170, 3.1]], "pockets": [[97, 2.7], [153, 3.4]], "jammed": [[121, 2.0, 1.7], [136, 2.6, 1.3]]}      # numbers = points on the crack's line, 0.5 m apart
BOWL = dict(at=330, half=(11.5, 8.0), floor=-10.6, rock=(332, 4.0))      # the sunny hollow on the crest (points on the crack's line): its half lengths, floor, and the lone rock in it: point, metres to the left
THROAT = dict(at=404, half=17, wide=[[380, 2.9], [390, 2.0], [404, 1.75], [416, 2.0], [426, 3.0]], high=4.7, top=-2.6, hole=(405, .9))      # two reef heads that grew together over the crack: a short dark door before the Chimney
CHIM = dict(at=(117.0, -90.0), top=-3.4, r=(5.6, 8.8), shaft=2.6, door=(125.0, -97.0, -13.9))

def main():
    W = np.load(sys.argv[1]); Z, Zin = W["Z"].astype(float), W["Zin"].astype(float); low = np.array(json.load(open(sys.argv[2])))
    out = sys.argv[3] if len(sys.argv) > 3 else os.path.join(os.path.dirname(__file__), "..", "..", "sandboxes", "grey_low_way"); os.makedirs(out, exist_ok=True)
    at = lambda A, x, y: map_coordinates(A, [np.asarray(y) + 460.0, np.asarray(x) + 640.0], order=1)
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(low[:, :2], axis=0).T))]; q = np.arange(0, s[-1], .5); L = np.c_[[np.interp(q, s, low[:, k]) for k in range(3)]].T; L[:, :2] = gaussian_filter(L[:, :2], (4, 0), mode="nearest")
    G = Zin.copy(); parts = []; yy, xx = np.mgrid[-460:Z.shape[0] - 460, -640:Z.shape[1] - 640].astype(float)

    k0 = int(np.argmin(np.hypot(L[:, 0] - CAVE["at"][0], L[:, 1] - CAVE["at"][1]))); reef = gaussian_filter(percentile_filter(Zin, 75, size=15), 1.5)      # reef = how high the reef stands beside the crack
    def slot(PX, PY, PZ, a, b, wide, n):          # the crack as open water with upright walls, from point a to b of its line; wide = [[point, half width]]
        dl = np.full(PX.shape[:2], 1e9); lf = np.zeros(PX.shape[:2]); hw = np.zeros(PX.shape[:2]); kk, ww = np.array(wide, float).T
        for k in range(a, b): m = np.hypot(PX[:, :, 0] - L[k, 0], PY[:, :, 0] - L[k, 1]); w = m < dl; dl = np.where(w, m, dl); lf = np.where(w, L[k, 2], lf); hw = np.where(w, np.interp(k, kk, ww), hw)
        h_ = np.maximum(PZ - lf[..., None], 0); return np.minimum(hw[..., None] + .035 * h_ + .22 * np.sin(h_ * 1.1 + PX * .35) + n * .28 - dl[..., None], PZ - lf[..., None] + .4), lf
    # ---- 0 the gate in the canyon and the narrows before the cave ------------------------------------------------------------------------
    kg = 39; g_ = L[kg]; dg = L[kg + 6, :2] - L[kg - 6, :2]; dg /= np.linalg.norm(dg); ng = np.array([-dg[1], dg[0]]); ax, ay, az = np.arange(g_[0] - 11, g_[0] + 11, CELL), np.arange(g_[1] - 11, g_[1] + 11, CELL), np.arange(-21, -1.5, CELL); PX, PY, PZ = np.meshgrid(ax, ay, az, indexing="ij"); n1 = noise(PX.shape, 6, 21)
    parts.append(mesh(np.maximum(stone(PX, PY, PZ, *(g_[:2] - ng * 5.2 - dg * 1.5), -17, -3.0, 2.9, 1.7, ng * .6, n1), stone(PX, PY, PZ, *(g_[:2] + ng * 4.9 - dg * 1.5), -15, -4.4, 2.6, 1.8, -ng * .5, n1)), (ax[0], ay[0], az[0])))
    for j in range(int(L[:46, 1].min()) - 8, int(L[:46, 1].max()) + 9):      # the sand the crack spills into the canyon: one even tongue from the gate down to the floor
        for i in range(int(L[:46, 0].min()) - 8, int(L[:46, 0].max()) + 9):
            m = np.hypot(L[:46, 0] - i, L[:46, 1] - j); k = int(m.argmin()); q_ = G[j + 460, i + 640]; f_ = -19.0 + 6.3 * (3 * (k / 42) ** 2 - 2 * (k / 42) ** 3 if k < 42 else 1); w = np.clip((5.2 - m[k]) / 2.6, 0, 1)
            if 0 < k < 45 and w > 0: G[j + 460, i + 640] = q_ * (1 - w) + f_ * w if q_ > f_ else max(q_, f_ - np.clip(m[k] - 2.6, 0, 9) * .6)
    a, b = NARROW["from"], NARROW["to"]; q_ = L[a - 8:b + 8]; ax, ay, az = np.arange(q_[:, 0].min() - 7, q_[:, 0].max() + 7, CELL), np.arange(q_[:, 1].min() - 7, q_[:, 1].max() + 7, CELL), np.arange(-20, -.5, CELL); PX, PY, PZ = np.meshgrid(ax, ay, az, indexing="ij"); n1 = noise(PX.shape, 7, 22)
    void, lf = slot(PX, PY, PZ, a - 12, b + 14, NARROW["wide"], n1)
    for k, side in NARROW["pockets"]: d_ = L[k + 4, :2] - L[k - 4, :2]; d_ /= np.linalg.norm(d_); c_ = L[k, :2] + np.array([-d_[1], d_[0]]) * side; void = smax(void, 2.3 - np.sqrt((PX - c_[0]) ** 2 + (PY - c_[1]) ** 2 + ((PZ - L[k, 2] - 1.9) * .95) ** 2), .5)      # homes in the wall
    foot = (void > 0).any(2); dfoot = distance_transform_edt(~foot) * CELL; tp = at(reef, PX[:, :, 0], PY[:, :, 0]); map_ = at(Zin, PX[:, :, 0], PY[:, :, 0]); w = np.clip((dfoot - 2.5) / 2.5, 0, 1); top = tp * (1 - w) + (np.minimum(map_, tp) - .4) * w
    along = np.zeros(PX.shape[:2]); dl = np.full(PX.shape[:2], 1e9)
    for k in range(a - 12, b + 14): m = np.hypot(PX[:, :, 0] - L[k, 0], PY[:, :, 0] - L[k, 1]); w = m < dl; dl = np.where(w, m, dl); along = np.where(w, k, along)
    solid = np.minimum(np.minimum(top[..., None] + n1 * .35 - PZ, -void), np.minimum(5 - dfoot[..., None], np.minimum(np.minimum((along - a) * .5, (b - along) * .5)[..., None] + n1 * .5, PZ - lf[..., None] + 2.4)))
    for k, up, rx in NARROW["jammed"]: z1 = float(at(reef, [L[k, 0]], [L[k, 1]])[0]); d_ = L[k + 4, :2] - L[k - 4, :2]; d_ /= np.linalg.norm(d_); u, v = (PX - L[k, 0]) * d_[0] + (PY - L[k, 1]) * d_[1], -(PX - L[k, 0]) * d_[1] + (PY - L[k, 1]) * d_[0]; solid = np.maximum(solid, 1.25 - (np.abs(u / rx) ** 3 + np.abs(v / 1.9) ** 3 + np.abs((PZ - z1 + up + .25 * v)) ** 3) ** (1 / 3) + n1 * .2)
    parts.append(mesh(solid, (ax[0], ay[0], az[0]))); bed(G, void, top, np.where((along > a) & (along < b), dfoot, 99), ax, ay, az[0])
    # ---- 1 the First Cave -------------------------------------------------------------------------------------------------------------
    cx, cy = CAVE["at"]; k0 = int(np.argmin(np.hypot(L[:, 0] - cx, L[:, 1] - cy))); d_ = L[k0 + 14, :2] - L[k0 - 14, :2]; d_ /= np.linalg.norm(d_); nrm = np.array([-d_[1], d_[0]])      # d_ = the way on (west), nrm = left of it (south)
    ax, ay, az = np.arange(cx - 27, cx + 27, CELL), np.arange(cy - 23, cy + 23, CELL), np.arange(-24, -.5, CELL); PX, PY, PZ = np.meshgrid(ax, ay, az, indexing="ij"); sh = PX.shape
    n1, n2 = noise(sh, 11, 3), noise(sh, 4.4, 4); u = (PX - cx) * d_[0] + (PY - cy) * d_[1]; v = (PX - cx) * nrm[0] + (PY - cy) * nrm[1]; bump = n1 * .55 + n2 * .16
    a, b = CAVE["half"]; zc, hh = (CAVE["floor"] + CAVE["roof"]) / 2, (CAVE["roof"] - CAVE["floor"]) / 2; e = 2.5
    room = (1 - (np.abs(u / a) ** e + np.abs(v / b) ** e + np.abs((PZ - zc) / hh) ** e) ** (1 / e)) * b * .95 + bump                       # > 0 = open water
    dl = np.full(sh[:2], 1e9); lf = np.zeros(sh[:2])
    for p in L[max(0, k0 - 70):k0 + 70]: m = np.hypot(PX[:, :, 0] - p[0], PY[:, :, 0] - p[1]); w = m < dl; dl = np.where(w, m, dl); lf = np.where(w, p[2], lf)
    fl = np.maximum(lf, CAVE["floor"])[..., None]; tun = np.minimum(np.minimum(2.7 - dl[..., None], fl + 5.4 - PZ), PZ - fl + .4) + bump * .35     # the low doors: 5.4 wide, 5.4 high
    void = smax(room, tun, 1.6)
    ca = math.radians(28); cu, cv = u * math.cos(ca) + v * math.sin(ca), -u * math.sin(ca) + v * math.cos(ca); crack = np.minimum(np.minimum(8.5 - np.abs(cu), .75 + np.clip(-3 - PZ, 0, 4) * .16 - np.abs(cv + .5 * np.sin(cu / 2.3))), PZ + 9)      # one crack of light, 17 m long
    seat = np.minimum(np.minimum(np.minimum(CAVE["seat"] - PZ, PZ - (CAVE["seat"] - 2.6) + .5 * (v - 5)), v - 4.4 - .02 * (u + 1) ** 2), 6.2 - np.abs(u + 1)) + bump * .3        # a shelf half way up the south wall, facing the light
    niche = 1 - np.sqrt(((u + 1) / 5.4) ** 2 + ((v - 5.2) / 3.4) ** 2 + ((PZ - CAVE["seat"] - 1.7) / 2.4) ** 2); void = smax(void, niche * 2.4, .8)      # room for her head over the shelf
    mound = 5.5 - np.sqrt((u / 1.25) ** 2 + (v + 1) ** 2 + ((PZ - (CAVE["floor"] - 2.2)) * 1.25) ** 2) + n1 * .2
    court = np.minimum(slot(PX, PY, PZ, k0 - 74, k0 + 74, [[0, 3.1]], n1)[0], np.abs(u) - a - .5); void = smax(void, court, .6)        # outside the doors the crack stands open to the sky, with upright walls
    void = np.minimum(smax(void, crack, .5), -smax(seat, mound, .3)); top = at(median_filter(Z, 5), PX[:, :, 0], PY[:, :, 0]); inroof = np.hypot(PX[:, :, 0] - cx, PY[:, :, 0] - cy) < 17
    w = np.clip((np.hypot(PX[:, :, 0] - cx, PY[:, :, 0] - cy) - 15) / 3, 0, 1); top = top * (1 - w) + at(reef, PX[:, :, 0], PY[:, :, 0]) * w                 # past the hill: as high as the reef beside the crack
    solid = np.minimum(np.minimum(top[..., None] + .05 - PZ, -void), PZ - fl + 2.6); foot = (void > 0).any(2); dfoot = distance_transform_edt(~foot) * CELL
    solid = np.minimum(solid, 4.5 - dfoot[..., None]); parts.append(mesh(solid, (ax[0], ay[0], az[0])))
    col = np.where(foot, np.where(void > 0, PZ, 99).min(2) + SAND, 99.0); col = minimum_filter(col, 7); near = distance_transform_edt(~foot, return_indices=True); col = col[near[1][0], near[1][1]]      # sand on its floor
    gx, gy = np.arange(int(cx - 26), int(cx + 26)), np.arange(int(cy - 22), int(cy + 22))
    for i in gx:
        for j in gy:
            ii, jj = int((i - ax[0]) / CELL), int((j - ay[0]) / CELL); G[j + 460, i + 640] = min(col[ii, jj], G[j + 460, i + 640]) if dfoot[ii, jj] < grey_rock.WALL else top[ii, jj] - .05 if dfoot[ii, jj] < 5 or inroof[ii, jj] else G[j + 460, i + 640]
    # ---- 1b the way on: a sunny hollow on the crest, then a short dark door (22 Dec, 21:50Z: the 120 m from the cave to the Chimney were one plain ditch) ----
    more = []; bk = BOWL["at"]; d_b = L[bk + 8, :2] - L[bk - 8, :2]; d_b /= np.linalg.norm(d_b); nb = np.array([-d_b[1], d_b[0]]); bx, by_ = L[bk, :2]
    for i in range(int(bx) - 22, int(bx) + 23):
        for j in range(int(by_) - 22, int(by_) + 23):
            u_, v_ = (i - bx) * d_b[0] + (j - by_) * d_b[1], (i - bx) * nb[0] + (j - by_) * nb[1]; q_ = math.hypot(u_ / BOWL["half"][0], v_ / BOWL["half"][1]) + .07 * math.sin(3 * math.atan2(v_, u_) + 1); t_ = np.clip((q_ - .72) / .5, 0, 1); G[j + 460, i + 640] = min(G[j + 460, i + 640], BOWL["floor"] + 5.2 * t_ * t_ * (3 - 2 * t_) + 9 * max(q_ - 1.22, 0))
    kr, side = BOWL["rock"]; c_ = L[kr, :2] + nb * side; ax, ay, az = np.arange(c_[0] - 6, c_[0] + 6, CELL), np.arange(c_[1] - 6, c_[1] + 6, CELL), np.arange(BOWL["floor"] - 1.5, -3.5, CELL); PX, PY, PZ = np.meshgrid(ax, ay, az, indexing="ij"); n1 = noise(PX.shape, 6, 41); t_ = np.clip((PZ - BOWL["floor"]) / 5.4, 0, 1)
    more.append(mesh(np.minimum(np.minimum(1.35 + 2.0 * np.clip((t_ - .38) / .3, 0, 1) ** 1.5 - .5 * t_ ** 4 - np.hypot(PX - c_[0] - .8 * t_, (PY - c_[1]) * 1.12), BOWL["floor"] + 5.2 - PZ + .12 * (PX - c_[0])) + n1 * .32, PZ - BOWL["floor"] + 1.2), (ax[0], ay[0], az[0]))); lone = c_      # worn thin at its foot, wide on top
    k1 = THROAT["at"]; a, b = k1 - THROAT["half"], k1 + THROAT["half"]; q_ = L[a - 8:b + 8]; ax, ay, az = np.arange(q_[:, 0].min() - 9, q_[:, 0].max() + 9, CELL), np.arange(q_[:, 1].min() - 9, q_[:, 1].max() + 9, CELL), np.arange(-20, -.5, CELL); PX, PY, PZ = np.meshgrid(ax, ay, az, indexing="ij"); n1, n2 = noise(PX.shape, 7, 42), noise(PX.shape, 14, 43)
    void, lf = slot(PX, PY, PZ, a - 12, b + 12, THROAT["wide"], n1); along = np.zeros(PX.shape[:2]); dl = np.full(PX.shape[:2], 1e9)
    for k in range(a - 12, b + 12): m = np.hypot(PX[:, :, 0] - L[k, 0], PY[:, :, 0] - L[k, 1]); w = m < dl; dl = np.where(w, m, dl); along = np.where(w, k, along)
    m = (along - k1) * .5; tunnel = np.minimum(void, lf[..., None] + THROAT["high"] + .9 * np.sin(m * .45)[..., None] + n1 * .3 - PZ)      # its roof goes up and down
    hk, hr = THROAT["hole"]; hz = L[hk, 2]; hole = np.minimum(hr + .2 * n1 - np.hypot(PX - L[hk, 0] + .16 * (PZ - hz), PY - L[hk, 1] + .19 * (PZ - hz)), PZ - hz - 2)      # one hole, slanted as the sun stands at 11: a coin of light on the sand
    foot = (void > 0).any(2); dfoot = distance_transform_edt(~foot) * CELL; top = THROAT["top"] - .045 * m ** 2 - .035 * dl ** 2 + n2[:, :, 0] * .5
    solid = np.minimum(np.minimum(top[..., None] + n1 * .4 - PZ, -np.maximum(tunnel, hole)), np.minimum(7.2 - dl[..., None] + n1 * .6, np.minimum(THROAT["half"] * .5 - np.abs(m)[..., None] - .16 * np.maximum(PZ + 9, 0) + n1 * .9, PZ - lf[..., None] + 2.4)))
    lab, _ = label(solid > 0); solid = np.where((lab == np.bincount(lab[lab > 0]).argmax()) | (solid <= 0), solid, -.3)      # one rock: the crumbs the noise leaves at its ends go
    more.append(mesh(solid, (ax[0], ay[0], az[0]))); bed(G, void, top, np.where((along > a) & (along < b), dfoot, 99), ax, ay, az[0])
    # ---- 2 the Chimney: a free pillar with a shaft inside --------------------------------------------------------------------------------
    hx, hy = CHIM["at"]; ax, ay, az = np.arange(hx - 13, hx + 13, CELL), np.arange(hy - 13, hy + 13, CELL), np.arange(-20.5, -1.5, CELL); PX, PY, PZ = np.meshgrid(ax, ay, az, indexing="ij"); sh = PX.shape; n1, n2 = noise(sh, 10, 13), noise(sh, 4, 14); bump = n1 * .5 + n2 * .15
    h = np.clip((CHIM["top"] - PZ) / 13.0, 0, 1.3); R = CHIM["r"][0] + (CHIM["r"][1] - CHIM["r"][0]) * h ** 1.3 + .5 * np.sin(PZ * 1.15 + n1); th = np.arctan2(PY - hy, PX - hx); rr = np.hypot(PX - hx, PY - hy)
    body = np.minimum(R * (1 + .10 * np.sin(2 * th + 1) + .06 * np.sin(3 * th)) - rr, (CHIM["top"] + n1 * .4 + .9 * np.cos(th - 2.4)) - PZ) + bump * .5
    wx_, wy_ = hx + .8 * np.sin(PZ * .33), hy + .8 * np.cos(PZ * .29); shaft = np.minimum(CHIM["shaft"] + .35 * np.sin(PZ * .7) - np.hypot(PX - wx_, PY - wy_), PZ + 17.2)
    dx, dy, dz = CHIM["door"]; t_ = np.clip(((PX - hx) * (dx - hx) + (PY - hy) * (dy - hy)) / ((dx - hx) ** 2 + (dy - hy) ** 2), 0, 1.6); door = 2.5 - np.sqrt((PX - hx - t_ * (dx - hx)) ** 2 + (PY - hy - t_ * (dy - hy)) ** 2 + ((PZ - dz) * .95) ** 2)
    wn = np.array([-.75, .66]); t_ = np.clip((PX - hx) * wn[0] + (PY - hy) * wn[1], 0, 12); win = 1.1 - np.sqrt((PX - hx - t_ * wn[0]) ** 2 + (PY - hy - t_ * wn[1]) ** 2 + ((PZ + 8.5) * .8) ** 2)      # a window on the river side
    sd = np.minimum(np.minimum(body, -smax(smax(shaft, door, .9), win, .4)), PZ + 20); parts.append(mesh(sd, (ax[0], ay[0], az[0])))
    r2 = np.hypot(xx - hx, yy - hy); low_ = float(np.percentile(Zin[(r2 > 11) & (r2 < 15)], 30)); G = np.where(r2 < 13, np.minimum(G, np.minimum(low_, -16.4) - .1 + np.clip(r2 - 11, 0, 9) * .4), G)
    # ---- write ---------------------------------------------------------------------------------------------------------------------------
    nx, ny = X[1] - X[0] + 1, Y[1] - Y[0] + 1; x0, y0 = int(MID[0] + X[0]), int(MID[1] + Y[0]); g = G[y0 + 460:y0 + 460 + ny, x0 + 640:x0 + 640 + nx]
    open(os.path.join(out, "ground.b64"), "w").write(base64.b64encode(np.round(g * 100).astype("<i2").tobytes()).decode())
    nv, nt = write_rock(parts, os.path.join(out, "rock.b64"), MID); print("way on", write_rock(more, os.path.join(out, "way_on.b64"), MID))
    l = lambda x, y, z: [round(x - MID[0], 1), round(y - MID[1], 1), round(z, 1)]; z = lambda x, y: float(at(G, [x], [y])[0]); r = np.random.default_rng(4)
    c = lambda u_, v_, z_: l(cx + u_ * d_[0] + v_ * nrm[0], cy + u_ * d_[1] + v_ * nrm[1], z_)                     # a place in the cave: along, left, height
    C, S = [], []
    def coral(sp, label, x, y, n, sd_, rad=.9, h_=.9, hang=1.2, **pr):
        hz = [[round(x - MID[0] + r.normal(0, .55), 2), round(y - MID[1] + r.normal(0, .55), 2), round(h_ + r.uniform(.2, hang), 2)] for _ in range(n)]; SH.append(["coral", {"form": "branch", "r": rad, "h": h_, "seed": sd_}, [round(x - MID[0], 2), round(y - MID[1], 2), None], 0])
        C.append({"kind": "fish", "species": sp, "label": label, "doing": "feeding", "size": .5, "seed": sd_, "flow_deg": 90, "coral": [round(x - MID[0], 2), round(y - MID[1], 2), rad, h_], "params": pr or {"fid_m": 2.2, "wait_lo": .6, "wait_hi": 2.4, "rise_hl": .5}, "at": hz})
    SH = [["rock", {"file": f_}, [0, 0, 0], 0] for f_ in ("rock.b64", "way_on.b64")]
    K = lambda f: L[int(np.clip(f, 0, 1) * (len(L) - 1))]
    by = lambda k, side: L[k, :2] + np.array([-(L[k + 4] - L[k - 4])[1], (L[k + 4] - L[k - 4])[0]]) / np.hypot(*(L[k + 4] - L[k - 4])[:2]) * side      # beside the crack's line, + = left
    p = by(kg - 7, 2.7); coral("chromis", "Blue-green chromis", p[0], p[1], 16, 21)                                  # at the foot of the gate
    for (k, side), sd_ in zip(NARROW["pockets"], (26, 22)): p = by(k, side - .3); coral("chromis", "Blue-green chromis", p[0], p[1], 12, sd_, .8, .8)      # at home in the pockets of the narrows
    p = L[k0 + 62]; coral("chromis", "Blue-green chromis", p[0] - .2, p[1] + 1.5, 14, 25)                             # the first sun after it: seen from the way out
    p = lone - nb * 3.1 - d_b * 1.0; coral("damselfish", "Damselfish", p[0], p[1], 18, 23, 1.1, 1.0, 1.3, fid_m=2.6, wait_lo=.8, wait_hi=3, rise_hl=.6, trust_s=22)      # the ledge in the sun
    p = L[int(np.argmin(np.hypot(L[:, 0] - 158, L[:, 1] + 105)))]; coral("chromis", "Blue-green chromis", p[0], p[1] + 1.4, 14, 24)
    p = CHIM["door"]; coral("chromis", "Blue-green chromis", p[0] - .6, p[1] - 1.9, 12, 27)                          # beside the Chimney's door
    sw = [c(r.normal(0, 2.6), r.normal(-.6, 1.8), r.normal(-9.8, 1.3)) for _ in range(110)]
    C.append({"kind": "roof", "species": "glassy_sweeper", "label": "Glassy sweepers", "doing": "hanging in the light", "size": .5, "flow_deg": 0, "seed": 11, "params": {"fid_m": 1.6, "wait_lo": .4, "wait_hi": 1.6, "rise_hl": .8}, "at": sw})
    C.append({"kind": "roof", "species": "glassy_sweeper", "label": "Glassy sweepers", "doing": "hanging in the light", "size": .5, "flow_deg": 0, "seed": 12, "params": {"fid_m": 1.6, "wait_lo": .4, "wait_hi": 1.6, "rise_hl": .8}, "at": [l(hx + r.normal(0, .55), hy + r.normal(0, .55), r.uniform(-7.4, -4.6)) for _ in range(26)]})      # in the shaft
    p = L[THROAT["at"] - 5]; C.append({"kind": "roof", "species": "glassy_sweeper", "label": "Glassy sweepers", "doing": "hanging in the light", "size": .5, "flow_deg": 0, "seed": 13, "params": {"fid_m": 1.6, "wait_lo": .4, "wait_hi": 1.6, "rise_hl": .8}, "at": [l(p[0] + r.normal(0, 1.3), p[1] + r.normal(0, .6), p[2] + r.uniform(2.9, 4.0)) for _ in range(44)]})      # under the roof of the dark door
    ns = [c(-8.2, -4.2, 0), c(-6.4, -6.0, 0), c(-9.6, -2.0, 0)]
    for q_ in ns: q_[2] = round(z(q_[0] + MID[0], q_[1] + MID[1]) + .45, 2)
    C.append({"kind": "rest", "species": "nurse_shark", "label": "Tawny nurse sharks", "doing": "asleep in a heap", "second": "one yawns and settles again", "size": 1.7, "flow_deg": 90, "seed": 5, "away": [round(-d_[0] * 12, 1), round(-d_[1] * 12, 1), 3], "params": {"fid_m": 3.2, "still_k": .35, "hide_hl": 1.4, "rise_hl": 2.6, "wait_lo": 9, "wait_hi": 14, "notice_m": 12, "trust_s": 20}, "at": ns})
    it = c(-6.9, .8, 0); it[2] = round(z(it[0] + MID[0], it[1] + MID[1]) + .5, 2)
    ro = [l(377, -97, -14), l(366, -95, -12), l(357, -94.5, -10.5), l(349, -95, -9.5), l(340, -93, -9), l(331, -90, -8), l(322, -85.5, -7.5), l(313, -80, -7.6)]
    V = [{"species": "manta", "label": "Manta ray", "on_way": "coming in from the deep", "doing": "hanging in the current", "second": "rolling to show its belly", "rolls": True, "station": 3, "start_m": 0.0, "params": {"notice_m": 22, "trust_s": 22, "stay_s": 26, "away_s": 8, "cruise": 1.6, "brake": .5, "fid_m": 3, "hold_trust": 2.0}, "route": ro}]
    S = [{"species": "lagoon_baitfish", "at": l(hx + 2, hy + 1, -2.2), "count": 90, "seed": 4}]
    way = np.vstack([[[378, -94.5], [366, -95.5], [357, -96.5]], L[::6, :2]]); trail = [[round(float(x - MID[0]), 1), round(float(y - MID[1]), 1), 2.6] for x, y in way]      # the moving sand: white, the thread she follows (map 3.10)
    prof = {"schema": "sandbox-profile/1", "level": "kit-level/1", "id": "grey_low_way", "hour": 11.0, "roofed": True, "cave": {"dark": .10, "clear": .3, "pools": [{"at": c(0, -.5, -16), "r": 4.0, "k": .5, "reach": 34}, {"at": l(*L[THROAT["hole"][0], :2], L[THROAT["hole"][0], 2] + .6), "r": 1.2, "k": 1.5, "reach": 18, "fill": .12, "fill_m": 12}]},
            "note": "The low way of the open world map in plain grey: canyon, crack, First Cave, Chimney. Built by tools/blockout/low_way_level.py; edit that, not this.", "map_middle": list(MID),
            "ground": {"file": "ground.b64", "nx": nx, "ny": ny, "x0": X[0], "y0": Y[0], "cell": 1.0, "trail": trail}, "spawn": {"at": l(368, -95.5, -17.2), "yaw": 268}, "shapes": SH, "colonies": C, "visitors": V, "schools": S, "items": [{"species": "nurse_shark", "label": "Tawny nurse shark", "what": "lost tooth", "at": it}],
            "line": [l(*p) for p in L[::8]], "cave_at": c(0, 0, zc), "beam": c(0, -.5, -15.5), "seat": c(-1, 5.2, CAVE["seat"] + 1.5), "door_in": c(-12.6, 0, -16.5), "door_out": c(12.6, 0, -16.5), "gate": l(L[kg, 0], L[kg, 1], L[kg, 2] + 2), "narrows": [l(*L[k]) for k in range(107, 138, 5)], "chimney": l(hx, hy, -10), "chimney_door": l(*CHIM["door"]), "bowl": l(*L[BOWL["at"], :2], BOWL["floor"] + 2.5), "throat": [l(*L[k]) for k in range(THROAT["at"] - 12, THROAT["at"] + 13, 4)], "along": [round(float(d_[0]), 3), round(float(d_[1]), 3)]}
    json.dump(prof, open(os.path.join(out, "profile.json"), "w"), separators=(",", ":"))
    print("rock", nv, nt, os.path.getsize(os.path.join(out, "rock.b64")) // 1000, "kB; cave: way on", d_.round(2), "left", nrm.round(2), "floor under the seat", round(z(*(np.array(CAVE["at"]) + nrm * 7)), 1), {k_: prof[k_] for k_ in ("cave_at", "beam", "seat", "door_in", "door_out")}, "sharks", ns, "tooth", it)

if __name__ == "__main__": main()
