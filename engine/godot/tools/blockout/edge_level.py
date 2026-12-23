#!/usr/bin/env python3
"""Writes the grey "edge of the world" level: from the crest by the slide of sand past five standing stones to the Arch, over the drop, down along
the falling sand into the hollow under the place where she stood, and up its shaft (sandboxes/grey_edge), as a kit-level/1 record. The ground is the
open world map's (plans/open_world_map/src/world.py, 3.10 or later: `Zin` = the floor she swims over, `Z` = the same with the roofs on). The rock of
the shelf's edge, the Arch and the stones is grown here as solids minus water, from the cut-open pictures (plans/open_world_map/INSIDE.md) and the key
frame's sizes (KEYFRAME_SITES.md: gate, tongue, piers). Usage: edge_level.py <world.npz> [out dir]      needs numpy, scipy, scikit-image"""
import base64, json, math, os, sys
import numpy as np
from scipy.ndimage import distance_transform_edt, gaussian_filter, label, map_coordinates
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from grey_rock import CELL, SAND, Column, mesh, noise, smax, smin, stone, write_rock
MID = (-300.0, -55.0)
X, Y = (-125, 118), (-75, 66)                     # ground cut out, from the middle
ARCH = dict(at=(-342.5, -46.0), foot=-26.0, outer=(17.6, 20.4), inner=(10.2, 13.0), thick=3.3, window=(13.2, -16.2, 1.75))      # outer, inner: half width and height over the foot; window: metres north of the middle, height, half width
TONGUE = dict(to=-347.5, half=3.6, top=-25.4)     # the last ground: a tongue of rock under the gate
HOLLOW = dict(at=(-334.5, -46.5), half=(12.5, 11.0), floor=-52.0, roof=-41.2)      # right under the place where she stood
MOUTH = dict(y=-46.5, half=6.2, low=-52.2, high=-43.0)
SHAFT = dict(top=(-331.5, -52.6), r=3.3, slope=(.155, .189))      # it leans as the sun stands at 11 (sky_clock.gd, refracted), so its light falls to the hollow's floor
STONES = [(-222, -67, 5.2, 3.0), (-243, -48, 6.6, 3.2), (-264, -61, 8.4, 3.5), (-286, -43, 10.4, 3.8), (-307, -57, 13.0, 4.2)]      # x, y, height, thickness: each taller than the last, by turns left and right

def main():
    W = np.load(sys.argv[1]); Z, Zin = W["Z"].astype(float), W["Zin"].astype(float); out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(__file__), "..", "..", "sandboxes", "grey_edge"); os.makedirs(out, exist_ok=True)
    at = lambda A, x, y: map_coordinates(A, [np.asarray(y) + 460.0, np.asarray(x) + 640.0], order=1); G = Zin.copy(); parts, more = [], []
    # ---- 1 the slide: five stones that grow -------------------------------------------------------------------------------------------------
    yy, xx = np.mgrid[-460:Z.shape[0] - 460, -640:Z.shape[1] - 640].astype(float)
    base = np.interp(xx, [-338, -320, -298, -260, -230, -205], [-22.6, -20.6, -18.0, -14.4, -11.4, -9.2]); off = np.abs(yy + 53 - 2.6 * np.sin(xx / 17)) - 11 - 2.2 * np.sin(xx / 11 + 1); neck = np.exp(-((xx + 304) / 13) ** 2); off = off + 3.2 * neck      # its last stretch draws together between two banks
    off = np.maximum(off, np.maximum(xx + 211, -330 - xx) * 1.6)
    G = np.minimum(G, np.where(off < 26, base + .25 + .045 * np.maximum(off, 0) ** 1.7, 99))                                      # the old small bumps go: one even slide of sand between soft banks. Bare on purpose: a rest before the edge
    G = np.maximum(G, np.where(neck > .02, base + 9.0 * neck * np.exp(-((off - 12.5) / 5.5) ** 2), -99))      # high enough to hide the blue on both sides until she stands under the gate (critic round 6: "flat and evenly wide, so the void has less to contrast with")
    k_ = np.clip((xx + 216) / 8, 0, 1); G = (1 - k_) * G + k_ * gaussian_filter(G, 2.2)                                          # the crest she comes over: the map's one-metre steps smoothed
    for k, (x, y, h, r) in enumerate(STONES):
        z0 = float(at(G, [x], [y])[0]) - 1.2; ax, ay, az = np.arange(x - 9, x + 9, CELL), np.arange(y - 9, y + 9, CELL), np.arange(z0 - .5, z0 + h + 2.6, CELL); PX, PY, PZ = np.meshgrid(ax, ay, az, indexing="ij"); n1 = noise(PX.shape, 6, 50 + k)
        t_ = np.clip((PZ - z0) / (h + 1.2), 0, 1); waist = -.55 * np.exp(-((t_ - .28) / .16) ** 2) * r * .5; more.append(mesh(stone(PX, PY, PZ, x, y, z0, z0 + 1.2 + h, r * .82, r * .62, (-1.9 - .12 * h, .5 * (-1) ** k), n1 + waist * 2.2), (ax[0], ay[0], az[0])))      # worn thin near the foot, leaning the way the sand goes
    # ---- 2 the shelf's edge, the Arch on it, the hollow in it --------------------------------------------------------------------------------
    ax, ay, az = np.arange(-357, -316, CELL), np.arange(-76, -16, CELL), np.arange(-66, -4, CELL); PX, PY, PZ = np.meshgrid(ax, ay, az, indexing="ij"); sh = PX.shape; n1, n2, n3 = noise(sh, 12, 60), noise(sh, 5, 61), noise(sh, 24, 62)
    beds = .55 * np.sin(PZ * .8 + n3) + .3 * np.sin(PZ * 1.9 + 1.3 * n3)                                  # old reef in beds: hard ones stand out, soft ones wear back
    wx, wy = PX + .9 * n1 + beds, PY + .5 * n1; top = at(gaussian_filter(np.where(Z < -30, np.maximum(Z, -70), Z), .6), wx, wy); body = np.minimum(top - PZ, (PX - TONGUE["to"] - 5.4) * .8 + beds + n1 * .8)
    tongue = np.minimum(np.minimum(TONGUE["half"] - np.abs(PY - ARCH["at"][1]) + .5 * n1 + beds * .7 + np.clip(TONGUE["top"] - PZ, 0, 40) * .10, PX - TONGUE["to"] + .5 * n2 + beds - np.clip(TONGUE["top"] - PZ - 6, 0, 40) * .10), TONGUE["top"] - PZ + n2 * .12)
    v, h = PY - ARCH["at"][1], PZ - ARCH["foot"]; aw, ah = ARCH["outer"]; iw, ih = ARCH["inner"]; hh = np.maximum(h, 0)
    outer = (1 - ((np.abs(v - .6) / aw) ** 2.7 + (hh / ah) ** 2.7) ** (1 / 2.7)) * aw * .9 + n1 * .8 + beds * .6; inner = (1 - ((np.abs(v + .5) / iw) ** 2.3 + (hh / ih) ** 2.3) ** (1 / 2.3)) * iw + n1 * .5
    north = np.exp(-((v - 13.4) / 5.5) ** 2 - ((PZ + 15.5) / 7.0) ** 2); half = ARCH["thick"] + 2.1 * north + .05 * np.maximum(-h + 14, 0) + beds * .8 + n1 * .45
    lean = .10 * (PZ + 26) * 0 + .8 * np.sin(v * .16); thick = half - np.abs(PX - ARCH["at"][0] - lean)
    arch = np.minimum(np.minimum(outer, -inner), thick); arch = np.where(h < 0, np.minimum(np.minimum(4.0 - np.abs(np.abs(v) - 13.6), half + .4 - np.abs(PX - ARCH["at"][0] - lean)) + n1 * .4 + beds * .5, 99), arch)      # below the path: its piers, down the cliff
    wv, wz, wr = ARCH["window"]; t_ = np.clip(((v - 7.5) * 12.5 + (PZ + 18.2) * 5.0) / (12.5 ** 2 + 5.0 ** 2), 0, 1.15); window = wr + .18 * n2 - np.sqrt((PX - ARCH["at"][0] - lean) ** 2 + (v - 7.5 - 12.5 * t_) ** 2 + ((PZ + 18.2 - 5.0 * t_) * .95) ** 2)      # from the gate's side up and out to the north: a way up through its shoulder
    west = wr - .1 + .15 * n2 - np.sqrt((v - wv) ** 2 + ((PZ - wz - .3) * .95) ** 2); window = np.maximum(window, np.minimum(west, ARCH["at"][0] - PX))      # and a third opening to the west: from in here she watches the open blue
    arch = np.minimum(arch, -window)
    solid = np.maximum(smax(body, tongue, .8), arch)
    cx, cy = HOLLOW["at"]; ha, hb = HOLLOW["half"]; zc, hz = (HOLLOW["floor"] + HOLLOW["roof"]) / 2, (HOLLOW["roof"] - HOLLOW["floor"]) / 2; e = 2.4
    room = (1 - (np.abs((PX - cx) / ha) ** e + np.abs((PY - cy) / hb) ** e + np.abs((PZ - zc) / (hz + .6)) ** e) ** (1 / e)) * 9.5 + n1 * .7 + beds * .5
    mouth = np.minimum(np.minimum(MOUTH["half"] - np.abs(PY - MOUTH["y"]) + n1 * .6 - .18 * np.clip(PZ + 47, 0, 9), np.minimum(MOUTH["high"] - PZ + n2 * .3, PZ - MOUTH["low"])), cx - PX)
    sx = SHAFT["top"][0] + SHAFT["slope"][0] * (-22.0 - PZ); sy = SHAFT["top"][1] + SHAFT["slope"][1] * (-22.0 - PZ); shaft = np.minimum(SHAFT["r"] + .3 * n2 + .25 * beds - np.hypot(PX - sx, PY - sy), PZ + 47); lip = np.minimum(SHAFT["r"] + 1.5 * np.clip((PZ + 25.5) / 3, 0, 2.5) - np.hypot(PX - sx, PY - sy), PZ + 26)      # a funnel at its top
    void = np.maximum(smax(smax(room, mouth, 1.0), shaft, .9), lip)
    pillar = 1.25 + .9 * np.minimum(np.abs(PZ - zc) / hz, 1.3) ** 3 + n1 * .25 - np.hypot(PX - cx + 3.0, PY - cy - 5.5); void = np.minimum(void, -pillar)      # one pillar beside the way in: something to go round
    seat = np.minimum(np.minimum(-47.6 - PZ, PY - cy - 6.2 + .25 * (PX - cx)), 99) + n1 * .25; void = np.minimum(void, -seat)                          # a bench along the dark north side
    fl = HOLLOW["floor"]; solid = np.minimum(solid, -void); solid = np.minimum(solid, np.minimum(np.minimum(PX - ax[0] - 1.0, ax[-1] - 1.0 - PX), np.minimum(PY - ay[0] - 1.0, ay[-1] - 1.0 - PY)))
    lab, _ = label(solid > 0); keep = np.bincount(lab[lab > 0]).argmax(); solid = np.where((lab == keep) | (solid <= 0), solid, -.3); v_, n_, t2 = mesh(solid, (ax[0], ay[0], az[0]))
    hid = (v_[:, 0] > ax[-1] - 1.8) | (v_[:, 1] < ay[0] + 1.8) | (v_[:, 1] > ay[-1] - 1.8) | (v_[:, 2] < -62) | ((v_[:, 2] < np.minimum(at(G, v_[:, 0], v_[:, 1]), at(Z, v_[:, 0], v_[:, 1])) - 3) & (v_[:, 0] > -330) & (np.hypot(v_[:, 0] - SHAFT["top"][0] - 2, v_[:, 1] - SHAFT["top"][1] - 2) > 9) & (v_[:, 2] > -38))      # the block's own sides, buried in the reef: nobody sees them
    t2 = t2[~hid[t2].all(1)]; use = np.unique(t2); back = np.full(len(v_), -1); back[use] = np.arange(len(use)); parts.append((v_[use], n_[use], back[t2]))
    # the ground under that rock: the hollow's sand, the foot of the cliff outside, and inside the rock elsewhere
    wet = (void > 0) & (PZ < -40); foot = wet.any(2); dfoot = distance_transform_edt(~foot) * CELL; rock_here = (solid > 0).any(2)
    for i in range(int(ax[0]) + 1, int(ax[-1])):
        for j in range(int(ay[0]) + 1, int(ay[-1])):
            ii, jj = int((i - ax[0]) / CELL), int((j - ay[0]) / CELL); col = solid[ii, jj] > 0; z_ = at(Z, [i], [j])[0]
            if foot[ii, jj] or dfoot[ii, jj] < 2.5: G[j + 460, i + 640] = fl + SAND + .02 * max(-338 - i, 0) if i > -346.5 else min(fl - (-346.5 - i) * 1.1, -52)      # the hollow's floor; past its mouth it drops away
            elif i < -345.5: G[j + 460, i + 640] = min(Z[j + 460, i + 640], -56)
            elif col.any() and min(ax[-1] - i, j - ay[0], ay[-1] - j) < 9 and i > -330: t0 = az[np.nonzero(col)[0].max()]; k = np.clip((8 - min(ax[-1] - i, j - ay[0], ay[-1] - j)) / 5, 0, 1); G[j + 460, i + 640] = (1 - k) * (t0 - .7) + k * max(G[j + 460, i + 640], t0 + .35)      # the rock's rim dives under the sand: no crack where it ends
            elif col.any(): t0 = az[np.nonzero(col)[0].max()]; G[j + 460, i + 640] = min(t0 - .7, Zin[j + 460, i + 640] if Zin[j + 460, i + 640] < -30 else t0 - .7) if t0 > -40 else min(t0 - .7, z_)
    zs = float(at(G, [cx], [cy])[0])
    # ---- write ---------------------------------------------------------------------------------------------------------------------------
    nx, ny = X[1] - X[0] + 1, Y[1] - Y[0] + 1; x0, y0 = int(MID[0] + X[0]), int(MID[1] + Y[0]); g = G[y0 + 460:y0 + 460 + ny, x0 + 640:x0 + 640 + nx]
    open(os.path.join(out, "ground.b64"), "w").write(base64.b64encode(np.round(g * 100).astype("<i2").tobytes()).decode())
    print("edge", write_rock(parts, os.path.join(out, "edge.b64"), MID), "stones", write_rock(more, os.path.join(out, "stones.b64"), MID), "hollow floor", round(zs, 1))
    l = lambda x, y, z: [round(float(x) - MID[0], 2), round(float(y) - MID[1], 2), round(float(z), 2)]; z = lambda x, y: float(at(G, [x], [y])[0]); r = np.random.default_rng(9); C, SH = [], [["rock", {"file": f_}, [0, 0, 0], 0] for f_ in ("edge.b64", "stones.b64")]
    allv = np.vstack([q[0] for q in parts + more]); k, ts = 0, []
    for v_, _, t2 in parts + more: ts.append(t2 + k); k += len(v_)
    col = Column(allv, np.vstack(ts)); soft = {"fid_m": 1.6, "wait_lo": .4, "wait_hi": 1.6, "rise_hl": .8}
    def coral(sp, lab_, x, y, n, sd_, rad=.9, h_=.9, hang=1.2, **pr):
        hz_ = [[round(x - MID[0] + r.normal(0, .55), 2), round(y - MID[1] + r.normal(0, .55), 2), round(h_ + r.uniform(.2, hang), 2)] for _ in range(n)]; SH.append(["coral", {"form": "branch", "r": rad, "h": h_, "seed": sd_}, [round(x - MID[0], 2), round(y - MID[1], 2), None], 0])
        C.append({"kind": "fish", "species": sp, "label": lab_, "doing": "feeding", "size": .5, "seed": sd_, "flow_deg": 90, "coral": [round(x - MID[0], 2), round(y - MID[1], 2), rad, h_], "params": pr or {"fid_m": 2.2, "wait_lo": .6, "wait_hi": 2.4, "rise_hl": .5}, "at": hz_})
    for k, (x, y, h_, r_) in enumerate(STONES):
        if k in (1, 4): coral("chromis" if k == 1 else "damselfish", "Blue-green chromis" if k == 1 else "Damselfish", x - r_ - 1.0, y + (2.2 if y < -52 else -2.2), 14, 31 + k)      # at the sheltered foot of the second and the last stone; the others stand alone in bare sand
    def cloud(c, sd, n, sp, lab_, doing, seed): C.append({"kind": "roof", "species": sp, "label": lab_, "doing": doing, "size": .5, "flow_deg": 0, "seed": seed, "params": soft, "at": [l(c[0] + r.normal(0, sd[0]), c[1] + r.normal(0, sd[1]), c[2] + r.normal(0, sd[2])) for _ in range(n)]})
    axx, ayy = ARCH["at"]; cloud((axx, ayy, -15.0), (1.3, 3.6, .8), 60, "soldierfish", "Soldierfish", "waiting in the Arch's shade for the evening", 41)
    cloud((axx + 1, ayy - 2, -4.0), (2.4, 5.5, .6), 60, "fusilier", "Fusiliers", "feeding in the current over the top", 42)
    bx, by = SHAFT["top"][0] + SHAFT["slope"][0] * 24, SHAFT["top"][1] + SHAFT["slope"][1] * 24; cloud((bx, by, -44.5), (1.6, 1.6, 2.0), 90, "glassy_sweeper", "Glassy sweepers", "hanging in the light", 43); cloud((sx.flat[0] * 0 + SHAFT["top"][0] + 1.2, SHAFT["top"][1] + 1.5, -31), (.9, .9, 2.5), 26, "glassy_sweeper", "Glassy sweepers", "hanging in the light", 44)
    cloud((axx, ayy + 13.2, -14.9), (.7, 1.2, .35), 22, "cardinalfish", "Cardinalfish", "hanging in the window's shade", 45); cloud((axx + 1.5, ayy + 21.0, -10.0), (2.2, 1.4, 1.6), 44, "chromis", "Blue-green chromis", "feeding along the Arch's north side", 46)
    # nobody lives along the wall: 27 m down through blue water with only the sand falling beside her (white space, tests/rest_rule.py)
    ns = [[cx + 5.5, cy + 3.0], [cx + 7.0, cy + 1.2], [cx + 4.4, cy + 4.6]]; ns = [l(a_, b_, z(a_, b_) + .45) for a_, b_ in ns]; tooth = l(cx + 3.2, cy - .4, z(cx + 3.2, cy - .4) + .5)
    C.append({"kind": "rest", "species": "whitetip", "label": "Whitetip reef sharks", "doing": "asleep on the sand", "second": "one yawns and settles again", "size": 1.4, "flow_deg": 90, "seed": 5, "away": [-9, -6, 3], "params": {"fid_m": 3.0, "still_k": .35, "hide_hl": 1.4, "rise_hl": 2.6, "wait_lo": 9, "wait_hi": 14, "notice_m": 12, "trust_s": 20}, "at": ns})
    ro = [l(-399, 18, -38), l(-388, -4, -34), l(-381, -16, -31), l(-375, -30, -27), l(-370.5, -46, -25), l(-373, -66, -25), l(-382, -86, -28), l(-394, -104, -33)]
    V = [{"species": "humpback", "label": "Humpback whale", "on_way": "passing along the edge of the world", "doing": "hanging still in the blue", "second": "turning to look at her", "station": 4, "start_m": 0.0, "params": {"notice_m": 40, "trust_s": 14, "stay_s": 22, "away_s": 26, "call_m": 25, "cruise": 2.2, "slow": .8, "brake": .3, "fid_m": 7, "hold_trust": 2.0}, "route": ro}]
    trail = [[round(x_ - MID[0], 1), round(y_ - MID[1], 1), w_] for x_, y_, w_ in [(-192, -70, 2.0), (-206, -65, 2.6), (-222, -60, 3.0), (-243, -55, 3.2), (-264, -52, 3.4), (-286, -51, 3.4), (-304, -49, 3.4), (-320, -47, 3.4), (-336, -46, 3.2)]]
    fall = [l(TONGUE["to"] - .9, ayy, TONGUE["top"] + .2)]; SH.append(["fall", {"wide": 9.0, "deep": 1.6, "drop": 30.0, "n": 900, "seed": 3}, fall[0], 90]); SH.append(["fall", {"wide": 2.2, "deep": 1.4, "drop": 28.0, "n": 160, "seed": 4}, l(SHAFT["top"][0] + 1.0, SHAFT["top"][1] + 1.9, -23.0), 0])
    lit = l(SHAFT["top"][0] + SHAFT["slope"][0] * 30, SHAFT["top"][1] + SHAFT["slope"][1] * 30, fl + .6)
    prof = {"schema": "sandbox-profile/1", "level": "kit-level/1", "id": "grey_edge", "hour": 11.0, "roofed": True, "cave": {"dark": .12, "clear": .3, "pools": [
                {"at": lit, "r": 2.6, "k": .8, "reach": 26, "fill": .22, "fill_m": 16}, {"at": l(-348, cy, -46), "r": 3.5, "k": .3, "reach": 24, "fill": .25, "fill_m": 14}]},
            "note": "The edge of the world from the open world map in plain grey: slide, Arch, drop, hollow. Built by tools/blockout/edge_level.py; edit that, not this.", "map_middle": list(MID),
            "ground": {"file": "ground.b64", "nx": nx, "ny": ny, "x0": X[0], "y0": Y[0], "cell": 1.0, "trail": trail}, "spawn": {"at": l(-190, -72, -5.6), "yaw": 292}, "shapes": SH, "colonies": C, "visitors": V, "schools": [{"species": "lagoon_baitfish", "at": l(-300, -48, -8), "count": 90, "seed": 4}],
            "items": [{"species": "whitetip", "label": "Whitetip reef shark", "what": "lost tooth", "at": tooth}],
            "stones": [l(x, y, z(x, y) + h_ * .5) for x, y, h_, _ in STONES], "gap": l(-298, -48, -14), "gate": l(axx, ayy, -21), "tongue_end": l(TONGUE["to"] + 1.2, ayy, TONGUE["top"] + 2.2), "window": [l(axx, ayy + 7.5, -18.2), l(axx, ayy + 13.8, -15.7), l(axx, ayy + 20.5, -13.0)], "whale": ro[4], "over": l(axx, ayy, -3.4), "curtain": l(-352, cy, -47),
            "hollow": l(cx, cy, -47), "mouth": l(-345.5, cy, -47.5), "seat": l(cx + 1, cy + 7.6, -46.4), "shaft": [l(SHAFT["top"][0] + SHAFT["slope"][0] * d_, SHAFT["top"][1] + SHAFT["slope"][1] * d_, -22 - d_) for d_ in (0, 4, 8, 12, 16, 19)], "lit": lit}
    json.dump(prof, open(os.path.join(out, "profile.json"), "w"), separators=(",", ":")); print({k_: prof[k_] for k_ in ("gate", "tongue_end", "window", "hollow", "mouth", "seat", "shaft", "lit")}, "sharks", ns, "tooth", tooth, "file kB", [os.path.getsize(os.path.join(out, f_)) // 1000 for f_ in ("edge.b64", "stones.b64", "ground.b64", "profile.json")])

main()
