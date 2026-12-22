"""grow_meadow.py 0.1.0 (thread "Rebuild the seagrass", 22 Dec 2026): grows the lagoon's seagrass meadows as tape seagrass grows, as a
table of leaves for adapters/godot/grass_field.gd (style "ribbon") and look/ribbon_grass.gdshader.

Why: every earlier meadow was one leaf per point of an even field, so it read as combed wire: no tufts, bare stalks at its edge, one
height. Tape seagrass (Enhalus acoroides) is built the other way round: a runner under the sand puts up a tuft every hand's breadth, a
tuft is a few shoots, a shoot is a fan of 3 to 5 flat ribbons in one plane, the oldest outside. What the eye reads (tufts, soft
shoulders at the edge, a high middle, leaves lying over each other) comes from that.

  habitat   where a meadow may grow: the footprint the layout already has (the roots in world_dress/grass_blades.json); its front wanders up to
            0.4 m out and 0.2 m in, and the deepest hollows stay bare
  swell     one slow field, about 1.5 m from swell to swell: height, tuft size, spacing and droop follow it together, so the top rolls
  runners   start in its densest places, step forward, wander, branch at 50 to 70 degrees, turn away from crowded sand, stop at the rim
  tufts     one per runner step; its size is its age and its distance from the rim (1 : 0.6 : 0.3), so the rim is young, low and leans out
  shoots    2 to 6 a tuft, 3 to 5 ribbons each in one plane: young inside, short and upright; full-grown long, arching; old outside, lying low
  canopy    how high the leaves stand round each tuft: what a leaf has above it decides how dark its foot is (the shader)

Rules ported from life/colony_maker/meadow.js (13 Nov, tape_hero: runners, shoots in one plane, young rim, a slow height field).
Not carried over: its one-leaf-at-a-time collision test and its frozen flutter (the leaf's curve is now the shader's, and moves).
Usage: python grow_meadow.py <grass_blades.json> <out.json> [seed]        (numpy + scipy; deterministic)
Out: {"tiles": {tile: [[x, y, z, sx, sz, rx, rz, along, cross, droop, length, width, age, canopy, tone], ...]}} metres and radians, tile
frame, y up. s = the lean of the leaf's foot (a turn from upright toward s). The leaf bows over by `droop` toward its own side r plus
along * (the way the current runs) + cross * (across it), so a leaf on the current's side of a tuft lies longer over, none stands stiff."""
import json, re, sys
import numpy as np
from scipy.ndimage import gaussian_filter, distance_transform_edt, map_coordinates

CELL = 0.05
RIBBON = {"len": 1.55, "width": 0.028, "step": 0.17, "spacing": (0.15, 0.24), "tuft_r": (0.02, 0.075), "rim": 0.6, "size": 0.80}      # rim: m over which the young front grows up


class Field:
    def __init__(s, pts, rng):
        lo = pts.min(0) - 0.8; n = np.ceil((pts.max(0) + 0.8 - lo) / CELL).astype(int); s.lo = lo
        h = np.zeros(n); ij = ((pts - lo) / CELL).astype(int); np.add.at(h, (ij[:, 0], ij[:, 1]), 1)
        d = gaussian_filter(h, 0.16 / CELL) / CELL ** 2; s.h = np.clip(d / max(np.percentile(d[d > 5], 60), 1e-6), 0, 1)
        def slow(sig): f = gaussian_filter(rng.standard_normal(n), sig / CELL); return f / f.std()
        s.mound = slow(0.42)                                    # THE slow field (~1.5 m from swell to swell): height, tuft size, spacing and droop all follow it
        s.turn = slow(0.42)                                     # and which way the meadow lies, a little left or right of the current
        w = np.clip(0.5 + 0.35 * slow(0.30), 0, 1); foot = np.pad(s.h > 0.22, 1)
        sd = (distance_transform_edt(foot) - distance_transform_edt(~foot))[1:-1, 1:-1] * CELL
        s.inside = (sd > 0.60 * w - 0.38) & (s.mound > -1.75)       # the front comes and goes: bays and tongues, no straight side; the deepest hollows stay bare
        s.d = distance_transform_edt(np.pad(s.inside, 1))[1:-1, 1:-1] * CELL; s.off = distance_transform_edt(~s.inside) * CELL
        g = np.gradient(gaussian_filter(s.d, 0.2 / CELL)); s.out = np.stack([-g[0], -g[1]], -1)
    def at(s, a, p): return float(map_coordinates(a, ((np.asarray(p) - s.lo) / CELL - 0.5)[:, None], order=1, mode='nearest')[0])
    def rim(s, p): return s.at(s.d, p)
    def outward(s, p):
        v = np.array([s.at(s.out[..., 0], p), s.at(s.out[..., 1], p)]); return v / max(np.hypot(*v), 1e-6)


def runners(F, pts, rng):
    """[x, z, heading, order]: a tuft's place on its runner."""
    tufts = []; grid = {}
    def near(p, r):
        i, j = int(p[0] // 0.3), int(p[1] // 0.3)
        return any(np.hypot(p[0] - q[0], p[1] - q[1]) < r for a in (-1, 0, 1) for b in (-1, 0, 1) for q in grid.get((i + a, j + b), ()))
    def put(p, th, order):
        tufts.append((p[0], p[1], th, order)); grid.setdefault((int(p[0] // 0.3), int(p[1] // 0.3)), []).append(p)
    def gap(p): lo, hi = RIBBON["spacing"]; k = min(F.rim(p) / 0.5, 1.0); m = lo * (1.0 - 0.22 * np.clip(F.at(F.mound, p), -1.5, 1.5)); return hi - (hi - m) * k
    order = sorted(range(len(pts)), key=lambda i: -F.rim(pts[i]) + 0.02 * rng.random())
    for i in order:                                             # founders: the deepest free sand first, then what the runners missed
        p = pts[i]
        if F.rim(p) < 0.03 or near(p, max(gap(p), 0.12) * (1.6 if len(tufts) < 3 else 1.15)): continue
        tips = [(p, rng.random() * 2 * np.pi, 0)]; put(p, tips[0][1], 0)
        while tips:
            q, th, k = tips.pop(0)
            for turn in (0.0, 0.5, -0.5, 1.0, -1.0):            # a crowded tip turns away before it stops
                t2 = th + turn + rng.normal(0, 0.22); s = q + RIBBON["step"] * rng.uniform(0.9, 1.35) * np.array([np.cos(t2), np.sin(t2)])
                if F.rim(s) > 0.0 and not near(s, max(gap(s), 0.12)): break
            else: continue
            put(s, t2, k + 1); tips.append((s, t2, k + 1))
            if rng.random() < 0.35: tips.append((s, t2 + rng.choice([-1, 1]) * np.radians(rng.uniform(50, 70)), k + 1))
    for x, z, _, k in list(tufts):                              # the front: a runner that has met bare sand goes on over it, a young shoot every hand or two
        p = np.array([x, z])
        if F.rim(p) > 0.22 or rng.random() > 0.75: continue
        v = F.outward(p); th = np.arctan2(v[1], v[0]) + rng.normal(0, 0.4)
        for i in range(rng.integers(1, 6)):
            th += rng.normal(0, 0.3); p = p + rng.uniform(0.2, 0.42) * np.array([np.cos(th), np.sin(th)])
            if F.rim(p) > 0.0 or near(p, 0.17): break
            put(p, th, k + 1 + i)
    return tufts


def grow(pts, ys, rng):
    F = Field(pts, rng); out = []; of = []
    T = runners(F, pts, rng); size = []
    for x, z, th, k in T:
        rim = min(F.rim((x, z)) / RIBBON["rim"], 1.0)
        s = (0.30 + 0.70 * rim) * RIBBON["size"] * (1.0 + 0.40 * np.clip(F.at(F.mound, (x, z)) / 1.2, -1.2, 1.2)) * rng.choice([1.0, 0.86, 0.7], p=[0.6, 0.25, 0.15])
        size.append(float(np.clip(s, 0.16, 1.0)))
    hi = RIBBON["len"]
    P = np.array([[t[0], t[1]] for t in T]); S = np.array(size)
    top = 0.86 * (0.14 + 0.86 * S)                                 # how high a tuft of this size stands (m)
    for i, (x, z, th, k) in enumerate(T):
        s = S[i]; d = np.hypot(*(P - P[i]).T); w = np.exp(-(d / 0.32) ** 2); canopy = float((w * top ** 4).sum() / w.sum()) ** 0.25     # the tops that shade it, so the tallest count most
        full = float(np.clip((w.sum() - 1.0) / 2.4, 0.0, 1.0))  # its neighbours: a lone tuft has light from every side, the middle of a meadow has not
        rim = min(F.rim((x, z)) / RIBBON["rim"], 1.0); outw = F.outward((x, z)); tone = rng.normal(0, 1)
        swell = float(np.clip(F.at(F.mound, (x, z)), -1.5, 1.5)); turn = 0.42 * float(np.clip(F.at(F.turn, (x, z)), -1.6, 1.6))
        y = ys[np.argmin(((pts - [x, z]) ** 2).sum(1))]
        n = int(round(0.9 + 4.6 * s + rng.uniform(-0.5, 0.5))); r0 = RIBBON["tuft_r"][0] + s * (RIBBON["tuft_r"][1] - RIBBON["tuft_r"][0])
        for j in range(max(n, 1)):
            a = th + j * 2.39996 + rng.normal(0, 0.25); r = r0 * np.sqrt((j + 0.5) / max(n, 1)); c = np.array([x, z]) + r * np.array([np.cos(a), np.sin(a)])
            rad = np.array([np.cos(a), np.sin(a)]); plane = a + rng.normal(0, 0.5)        # the shoot's fan opens outward from the tuft
            m = rng.integers(3, 6) if s > 0.5 else rng.integers(3, 5)
            for q in range(m):
                old = q / (m - 1.0)                                # 0 = the youngest, inside; 1 = the oldest, outside
                side = 1.0 if q % 2 else -1.0; fan = np.array([np.cos(plane), np.sin(plane)]) * side
                L = hi * (0.16 + 0.84 * s) * (0.55 + 0.75 * old - 0.42 * old ** 3) * rng.uniform(0.88, 1.08)
                W = min(RIBBON["width"] * (0.90 + 0.10 * s) * (0.84 + 0.20 * min(1.4 * old, 1.0)) * rng.uniform(0.92, 1.08), 0.030)     # a short leaf is the same leaf, only shorter
                foot = rad * (0.05 + 0.26 * r / 0.075) + fan * (0.04 + 0.20 * old) + outw * 0.25 * (1.0 - rim)
                side_ = rad * rng.uniform(0.45, 0.95) + fan * (0.20 + 0.25 * old) + outw * 0.3 * (1.0 - rim) + rng.normal(0, 0.12, 2)
                along = rng.uniform(0.9, 1.4) if rng.random() > 0.12 else rng.uniform(0.0, 0.4)     # most trail with the water, a few lie their own way
                cross = turn + rng.normal(0, 0.15)
                droop = min(0.85 + 0.95 * (L / 1.12) ** 1.3 + 0.25 * old, 2.0) * (1.0 - 0.18 * swell) * rng.uniform(0.88, 1.12)     # the longer, the further over; flatter in a hollow
                o = c + fan * 0.006 * q
                out.append([o[0], y, o[1], *foot, *side_, along, cross, droop, L, W, old, canopy * (0.15 + 0.85 * full), float(np.clip(0.6 * tone + 0.5 * rng.normal(), -2, 2))]); of.append(i)
    return np.array(out), T, np.array(of)


if __name__ == '__main__':
    src = json.load(open(sys.argv[1]))["tiles"]; seed = int(sys.argv[3]) if len(sys.argv) > 3 else 22
    groups = {}
    for n, b in src.items():
        if not len(b): continue
        k = n if n.endswith('_r') else re.sub(r'(_\d+){2}(_L\d)?$', '', n); groups.setdefault(k, []).append(n)
    T = {n: [] for n in src}
    for gi, (k, names) in enumerate(sorted(groups.items())):
        B = [np.array(src[n]) for n in names]; pts = np.concatenate([b[:, [0, 2]] for b in B]); ys = np.concatenate([b[:, 1] for b in B]); own = np.repeat(np.arange(len(B)), [len(b) for b in B])
        L, tufts, of = grow(pts, ys, np.random.default_rng(seed * 1000 + gi))
        near = np.array([own[np.argmin(((pts - np.array(t[:2])) ** 2).sum(1))] for t in tufts])[of]     # a tuft stays in one tile
        for i, n in enumerate(names): T[n] = [[round(float(v), 3 if c != 11 else 4) for c, v in enumerate(r)] for r in L[near == i]]
        area = len(set(map(tuple, np.floor(pts / 0.25).astype(int)))) / 16.0
        print('%-26s %4d tufts %5d leaves  %.1f m2  %.0f leaves/m2  length %.2f (p90 %.2f) width %.0f mm  canopy %.2f' % (k, len(tufts), len(L), area, len(L) / area, np.median(L[:, 10]), np.percentile(L[:, 10], 90), 1e3 * np.median(L[:, 11]), np.median(L[:, 13])))
    json.dump({"version": "0.1.0", "seed": seed, "tiles": T}, open(sys.argv[2], "w"), separators=(",", ":"))
    print('leaves', sum(map(len, T.values())))
