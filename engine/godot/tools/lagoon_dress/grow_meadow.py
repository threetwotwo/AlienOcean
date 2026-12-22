"""grow_meadow.py 0.3.0 (thread "Rebuild the seagrass", 22 Dec 2026): grows the lagoon's seagrass meadows as tape seagrass grows, as a
table of leaves for adapters/godot/grass_field.gd (style "ribbon") and look/ribbon_grass.gdshader.

Why: every earlier meadow was one leaf per point of an even field, so it read as combed wire: no sheaves, bare stalks at its edge, one
height. Tape seagrass (Enhalus acoroides) is built the other way round: a runner under the sand puts up a small sheaf of 3 to 5 flat ribbons
every hand's breadth, the oldest outside. What the eye reads (sheaves, soft shoulders at the edge, a high middle, leaves lying over each
other the way the water runs) comes from that.

  habitat   where a meadow may grow: the footprint the layout already has (the roots in world_dress/grass_blades.json) and the sand round it; its
            front wanders from 0.9 m out to 0.2 m in, so it has tongues and bays, and the deepest hollows stay bare
  swell     one slow field, about 2 m from swell to swell: height, spacing and droop follow it together, so the top rolls. Two more turn the lean
            and shift the green a little from place to place
  runners   start in its densest places, step forward, wander, branch at 50 to 70 degrees, turn away from crowded sand, stop at the rim
  sheaves   one per runner step, a hand apart in the middle and two at the rim; its size is its distance from the rim, so the bed starts ankle high and is full a metre in
  leaves    3 to 5 ribbons a sheaf, near together at the sand; all bow the way the current runs: the young stand, the grown arch, the oldest roll over
  canopy    how high the leaves stand round each tuft: what a leaf has above it decides how dark its foot is (the shader)

Rules ported from life/colony_maker/meadow.js (13 Nov, tape_hero: runners, shoots in one plane, young rim, a slow height field).
Not carried over: its one-leaf-at-a-time collision test and its frozen flutter (the leaf's curve is now the shader's, and moves).
Usage: python grow_meadow.py <grass_blades.json> <out.json> [seed]        (numpy + scipy; deterministic)
Out: {"tiles": {tile: [[x, y, z, sx, sz, rx, rz, along, cross, droop, length, width, age, canopy, tone, phase], ...]}} metres and radians, tile
frame, y up. s = the lean of the leaf's foot (a turn from upright toward s). The leaf bows over by `droop` toward its own side r plus
along * (the way the current runs) + cross * (across it), so the whole bed shares one sweep and none stands stiff."""
import json, re, sys
import numpy as np
from scipy.ndimage import gaussian_filter, distance_transform_edt, map_coordinates

CELL = 0.05
RIBBON = {"len": 1.75, "width": 0.030, "step": 0.10, "spacing": (0.080, 0.16), "rim": 1.00, "size": 0.96}      # rim: m over which the young front grows up
FOOT = 0.18      # look/ribbon_leaf.gdshaderinc foot_share: how much of its lean a leaf has at the sand; the rest comes as h2 (2 - h2)


class Field:
    def __init__(s, pts, rng):
        lo = pts.min(0) - 1.6; n = np.ceil((pts.max(0) + 1.6 - lo) / CELL).astype(int); s.lo = lo
        h = np.zeros(n); ij = ((pts - lo) / CELL).astype(int); np.add.at(h, (ij[:, 0], ij[:, 1]), 1)
        d = gaussian_filter(h, 0.16 / CELL) / CELL ** 2; s.h = np.clip(d / max(np.percentile(d[d > 5], 60), 1e-6), 0, 1)
        def slow(sig): f = gaussian_filter(rng.standard_normal(n), sig / CELL); return f / f.std()
        s.mound = slow(0.55)                                    # THE slow field (~1.5 m from swell to swell): height, tuft size, spacing and droop all follow it
        s.turn = slow(0.60)                                     # and which way the meadow lies, a little left or right of the current
        s.hue = slow(0.60)                                      # and its colour: a bluer, deeper green here, a yellower, lighter one there
        w = np.clip(0.5 + 0.42 * slow(0.34), 0, 1); foot = np.pad(s.h > 0.22, 1)
        sd = (distance_transform_edt(foot) - distance_transform_edt(~foot))[1:-1, 1:-1] * CELL
        s.inside = (sd > 1.10 * w - 0.88) & (s.mound > -1.75)       # the front comes and goes: bays and tongues, no straight side; the deepest hollows stay bare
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
    pts = np.argwhere(F.inside) * CELL + F.lo + CELL * rng.random((int(F.inside.sum()), 2))
    order = sorted(range(len(pts)), key=lambda i: -F.rim(pts[i]) + 0.02 * rng.random())
    for i in order:                                             # founders: the deepest free sand first, then what the runners missed
        p = pts[i]
        if F.rim(p) < 0.03 or near(p, gap(p) * (1.6 if len(tufts) < 3 else 1.15)): continue
        tips = [(p, rng.random() * 2 * np.pi, 0)]; put(p, tips[0][1], 0)
        while tips:
            q, th, k = tips.pop(0)
            for turn in (0.0, 0.5, -0.5, 1.0, -1.0):            # a crowded tip turns away before it stops
                t2 = th + turn + rng.normal(0, 0.22); s = q + RIBBON["step"] * rng.uniform(0.9, 1.35) * np.array([np.cos(t2), np.sin(t2)])
                if F.rim(s) > 0.0 and not near(s, gap(s)): break
            else: continue
            put(s, t2, k + 1); tips.append((s, t2, k + 1))
            if rng.random() < 0.35: tips.append((s, t2 + rng.choice([-1, 1]) * np.radians(rng.uniform(50, 70)), k + 1))
    for x, z, _, k in list(tufts):                              # the front: here and there a runner that has met bare sand goes on over it, a young shoot every hand or two
        p = np.array([x, z])
        if F.rim(p) > 0.12 or rng.random() > 0.12: continue
        v = F.outward(p); th = np.arctan2(v[1], v[0]) + rng.normal(0, 0.4)
        for i in range(rng.integers(1, 3)):
            th += rng.normal(0, 0.3); p = p + rng.uniform(0.13, 0.22) * np.array([np.cos(th), np.sin(th)])
            if F.rim(p) > 0.0 or near(p, 0.13): break
            put(p, th, -1)
    P = np.array([t[:2] for t in tufts])                        # a sheaf far from every other reads as a tick on the sand, not as a meadow
    return [t for t, p in zip(tufts, P) if (np.hypot(*(P - p).T) < 0.35).sum() > 5]


def stands(L, droop, h=(np.arange(12) + 0.5) / 12):
    """How high a leaf's bend stands (m): its length upright until it turns over."""
    return L * float(np.maximum(np.cos(droop * (FOOT + (1.0 - FOOT) * h ** 2 * (2.0 - h ** 2))), 0.0).mean())


def grow(pts, ys, rng):
    F = Field(pts, rng); out = []; of = []
    T = runners(F, pts, rng); hi = RIBBON["len"]; size = []; bend = []
    for x, z, th, k in T:
        rim = min(F.rim((x, z)) / RIBBON["rim"], 1.0); m = float(np.clip(F.at(F.mound, (x, z)) / 1.2, -1.2, 1.2))
        s = (0.08 + 0.92 * rim ** 0.8) * RIBBON["size"] * (1.0 + 0.40 * m) * rng.choice([1.0, 0.88, 0.75], p=[0.6, 0.25, 0.15])
        size.append(float(np.clip(s if k >= 0 else rng.uniform(0.02, 0.12), 0.0, 1.0))); bend.append(1.0 - 0.12 * m)
    P = np.array([[t[0], t[1]] for t in T]); S = np.array(size)
    top = np.array([stands(hi * (0.08 + 0.92 * s) * 0.86, (0.95 + 0.80 * s) * b) for s, b in zip(S, bend)])
    for i, (x, z, th, k) in enumerate(T):
        s = S[i]; edge = 1.0 - min(F.rim((x, z)) / RIBBON["rim"], 1.0); d = np.hypot(*(P - P[i]).T); w = np.exp(-(d / 0.25) ** 2); canopy = float((w * top ** 4).sum() / w.sum()) ** 0.25     # the tops that shade it, so the tallest count most
        full = float(np.clip((w.sum() - 1.0) / 4.0, 0.0, 1.0))  # its neighbours: a lone sheaf has light from every side, the middle of a meadow has not
        tone = 1.1 * float(np.clip(F.at(F.hue, (x, z)), -1.6, 1.6)) + 0.35 * rng.normal(); turn = 0.50 * float(np.clip(F.at(F.turn, (x, z)), -1.6, 1.6))
        y = ys[np.argmin(((pts - [x, z]) ** 2).sum(1))]; plane = th + rng.normal(0, 0.8); c = np.array([x, z])
        m = 3 if k < 0 or edge > 0.75 else (rng.integers(3, 6) if s > 0.45 else rng.integers(3, 5))
        for q in range(m):                                      # one sheaf: its leaves leave the sand together, near upright, and all go over the way the water runs
            old = q / (m - 1.0)                                    # 0 = the youngest, inside; 1 = the oldest, outside
            fan = np.array([np.cos(plane), np.sin(plane)]) * (1.0 if q % 2 else -1.0)
            L = hi * (0.08 + 0.92 * s) * (0.62 + 0.62 * old - 0.36 * old ** 3) * rng.uniform(0.90, 1.08); L = min(L, 1.58)
            W = min(RIBBON["width"] * (0.90 + 0.10 * s) * (0.90 + 0.12 * min(1.4 * old, 1.0)) * rng.uniform(0.94, 1.06), 0.031)     # a short leaf is the same leaf, only shorter
            foot = fan * (0.05 + 0.15 * old + 0.15 * edge) + rng.normal(0, 0.07 + 0.08 * edge, 2)
            side_ = fan * (0.10 + 0.16 * old) + rng.normal(0, 0.10, 2)
            along = rng.uniform(1.0, 1.3) if rng.random() > 0.04 else rng.uniform(0.3, 0.6)     # the shared sweep; one in 25 lies its own way
            cross = turn + rng.normal(0, 0.16)
            droop = min(0.75 + 0.70 * L / 1.1 + 0.35 * old + 0.85 * edge * min(L / 0.45, 1.0), 2.0) * bend[i] * rng.uniform(0.88, 1.12)     # the young stand, the grown arch, the oldest roll over; at the edge, where the water runs freely, all lie over and hide their feet
            o = c + fan * 0.004 * q + (0.03 * min(s + 0.3, 1.0) + 0.05 * (1.0 - min(F.rim((x, z)) / 0.4, 1.0))) * np.sqrt(rng.random()) * np.array([np.cos(q * 2.4), np.sin(q * 2.4)])     # feet close in the bed, spread over the sand at its edge
            out.append([o[0], y, o[1], *foot, *side_, along, cross, droop, L, W, old, canopy * (0.15 + 0.85 * full) * (1.0 - 0.5 * edge), float(np.clip(tone + 0.35 * rng.normal(), -2, 2)), 0.0]); of.append(i)
    A = np.array(out); A[:, 15] = np.random.default_rng(len(A)).uniform(0, 2 * np.pi, len(A))
    return A, T, np.array(of)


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
        for i, n in enumerate(names): T[n] = [[round(float(v), {11: 4, 15: 5}.get(c, 3)) for c, v in enumerate(r)] for r in L[near == i]]
        area = len(set(map(tuple, np.floor(pts / 0.25).astype(int)))) / 16.0
        print('%-26s %4d tufts %5d leaves  %.1f m2  %.0f leaves/m2  length %.2f (p90 %.2f) width %.0f mm  canopy %.2f' % (k, len(tufts), len(L), area, len(L) / area, np.median(L[:, 10]), np.percentile(L[:, 10], 90), 1e3 * np.median(L[:, 11]), np.median(L[:, 13])))
    json.dump({"version": "0.3.0", "seed": seed, "tiles": T}, open(sys.argv[2], "w"), separators=(",", ":"))
    print('leaves', sum(map(len, T.values())))
