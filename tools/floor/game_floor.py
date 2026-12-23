#!/usr/bin/env python3
"""Game floor 0.6.2 (lagoon floor thread, 22 Dec 2026): a layered_floor.py build -> the floor pack the game draws (world_dress/layered_floor.gd).

The ceiling frame (plans/look/keyframe_parity_dec22) stands on floor 0.8.0; the game drew its own smooth sand tiles (LG_floor_*). This lays
the built floor over the level's ground, so the plates, the rubble and the sand they sit in keep the heights they were built at:

  height in game = level ground + (1 inside, 0 at the edge) x (built height + rock fit)
  rock fit       = the level ground at a rock's own origin minus the ground here, inside that rock's footprint, easing out over FIT_M:
                   a rock is one rigid piece seated at its origin, so its foot must meet the sand as it did where the floor was built.

Out (--out DIR), all in world metres (Godot frame), split into tiles for culling:
  sand_<i>_<j>.glb    the drawn sand, replacing the level tiles it covers whole (floor.json "replaces"): error-driven grid, 0.4 m where the
                      ground is smooth down to 5 cm at a joint or lip, one Delaunay mesh (no cracks); equal to the level's own vertices at its edge
  coral_base.glb, coral_rubble.glb   hard pieces (COLOR_0 linear paint): what the corals on open sand stand on (coral_base.py), and the broken pieces round
                      them and in the lee of every rock (shed_rubble.py). A floor built with sheets=1 (0.8.1) has plates.glb and rubble.glb instead
  floor.json          stamp (manifest version, anchor, yaw, builder), tiles it replaces, dress items it replaces, counts and the measured checks
The yaw comes from the dress manifest's match_sun_hour through SkyClock; print it with tools/floor/print_yaw.gd. The game refuses a pack
whose manifest version or anchor differs from the dress it builds.

Usage: python3 tools/floor/game_floor.py --floor DIR --manifest engine/godot/world_dress/lagoon_v8.json --level engine/godot/assets/world/lagoon_base
       --pieces <style piece dir> --yaw DEG --out DIR --shed <coral rubble kit> [--generator layered_floor.py's folder]
Needs numpy, scipy, trimesh.
"""
import argparse, glob, json, math, os, re, sys, time
import numpy as np
from scipy import ndimage
from scipy.spatial import Delaunay
import split_sand

VERSION = '0.6.3'
CELL = 0.4            # m: the level tiles' own vertex spacing
LEVELS = 4            # 0.4, 0.2, 0.1, 0.05 m
EDGE_M = 3.0          # m: the built relief eases out over this inside the built bounds and inside the level's own rim
FIT_M = 1.0           # m: rock fit eases out over this from a rock's foot
TOL = (0.001, 0.012)  # m: height error allowed near a camera of the manifest / from TOL_R[1] on
TOL_FOOT, FOOT_R = 0.003, (0.25, 0.8)   # sand error (m) within the first distance of any plate or rock, easing to TOL's far value at the second
REPOSE = 0.62             # tan(32 deg), wet carbonate sand
TOL_FAR, FAR_R = 0.009, (16.0, 26.0)     # the same at the rocks out beyond the garden (30 islands): a swimmer sees them, no fixed camera does
TOL_OPEN, OPEN_R = 0.025, (3.0, 8.0)     # open sand away from any rock: its swells are metres long, a 2.5 cm error does not show
HARD_CELL_M = 6.0          # hard pieces are drawn in squares this wide (write_groups)
SCOUR_M, SCOUR_L = 0.04, 0.18   # m: --lip, the step a down-current rim gets, over this length
DRIFT_M, LAP_M, BANK_L, SEAT_M = 0.012, 0.15, 0.4, 0.25
TOL_RIPPLE, RIPPLE_R = (0.007, 0.016), (3.0, 7.0)      # m: height error on rippled sand near a camera or a rock / on wide open sand
FLAT = 0.87             # a rock face whose normal stands steeper than this (about 30 degrees off level) is flat enough for sand to lie on
DRAPE_M, SHOW_M, DRAPE_FALL = 0.035, 0.08, 0.3      # m of sand over flat rock near the surface / flat rock this far out of the sand is a ledge and shows / slope at which the drape runs out
GRAZE_M = 0.02          # m: flat rock this close to the sand's surface breaks through it in slivers
LAG_TOL = 0.08, 0.3     # share of plain sand, near and far from the cameras
TOL_R = (6.0, 16.0)   # m
LOOSE = ('kf_coral_rubble',)   # dress items made of loose pieces that were laid on the old sand banks: each piece is laid again on this floor
BED = 0.45            # share of a loose piece's height bedded in what it lies on
KNOLL = 'dead-coral outcrop'   # the manifest's stand-in knolls (layered_floor --knolls drop: the plates carry those colonies)


def sstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


class World:
    """layout metres (x right, y forward, z up) <-> world metres (Godot)."""
    def __init__(self, man, yaw_deg):
        a = man['anchor']; self.o = np.array([a.get('x', 0.0), a.get('y', 0.0), a.get('z', 0.0)], float)
        self.c, self.s = math.cos(math.radians(yaw_deg)), math.sin(math.radians(yaw_deg))
    def to_world(self, x, y):
        return self.c * x - self.s * y + self.o[0], -self.s * x - self.c * y + self.o[2]
    def to_layout(self, X, Z):
        u, w = X - self.o[0], Z - self.o[2]; return self.c * u - self.s * w, -(self.s * u + self.c * w)


class Level:
    """The level's own ground: every LG_floor tile's vertices on one lattice."""
    def __init__(self, folder):
        import trimesh
        self.tiles = {}; P = []
        for f in sorted(glob.glob(os.path.join(folder, 'LG_floor_*_L0.glb'))):
            s = trimesh.load(f, process=False); v = np.vstack([s.geometry[g].vertices @ T[:3, :3].T + T[:3, 3] for T, g in (s.graph[n] for n in s.graph.nodes_geometry)])
            self.tiles[re.sub(r'_L0$', '', os.path.basename(f)[:-4])] = (v[:, 0].min(), v[:, 2].min(), v[:, 0].max(), v[:, 2].max()); P.append(v)
        P = np.vstack(P); self.x0, self.z0 = P[:, 0].min(), P[:, 2].min()
        i = np.rint((P[:, 0] - self.x0) / CELL).astype(int); j = np.rint((P[:, 2] - self.z0) / CELL).astype(int)
        self.H = np.full((j.max() + 1, i.max() + 1), np.nan); self.H[j, i] = P[:, 1]
        assert not np.isnan(self.H).any(), 'level tiles leave gaps'
    def at(self, X, Z):
        return ndimage.map_coordinates(self.H, [(np.asarray(Z, float) - self.z0) / CELL, (np.asarray(X, float) - self.x0) / CELL], order=1, mode='nearest')


def rock_fit(G, W, lev, LF, man, pieces):
    """Layout grid: what to add to the level ground so each rock's foot keeps the height relation it was built with; also the rocks as laid out."""
    kinds = tuple(man.get('rock_kinds', LF.P['rock_kinds'])); X, Z = W.to_world(G.X, G.Y); lg = lev.at(X, Z)
    num = np.zeros_like(lg); den = np.zeros_like(lg); cache = {}; laid = []
    for it in man['items']:
        p = it['p']
        if not p.startswith(kinds) or 'skirt' in p.lower() or KNOLL in it.get('role', ''): continue
        if p not in cache: cache[p] = LF.load_glb(os.path.join(pieces, p + '.glb')) + (LF.load_glb.colours,)
        V, F, C = cache[p]; ox, oz = W.to_world(*it['at'][:2]); up = float(lev.at([ox], [oz])[0]); laid.append((LF.place(V, it), F, C, up)); top, base = LF.raster_rock(G, [laid[-1][:2]])
        foot = (top > 0.02) & (base < 0.25)
        if not foot.any(): continue
        w = sstep(FIT_M, 0.0, ndimage.distance_transform_edt(~foot) * G.r)
        num += w * (up - lg); den += w
    return num / np.maximum(den, 1.0), laid


def rock_colour(laid, lo=-9.0, hi=0.8):
    """(x, y) -> the paint of the rock nearest to it, between two heights (m): the foot, or the clean stone over its sand film."""
    from scipy.spatial import cKDTree
    P = np.vstack([v for v, *_ in laid]); C = np.vstack([q[2] for q in laid]); m = (P[:, 2] > lo) & (P[:, 2] < hi); T = cKDTree(P[m][:, :2]); C = C[m]
    return lambda x, y: np.median(C[T.query([x, y], k=12)[1]], 0)


def lay_loose(G, LF, man, pieces, bed, rock):
    """The LOOSE items' pieces, each moved straight down (or up) onto the bed (sand or plate top, layout grid), BED of its height in it. A piece that
    lies on a rock stays; one that lies whole under the built floor in the layout (the Blender frame shows none of those) is left out. -> V (layout), F, colours, how far each moved."""
    import trimesh
    Vs, Fs, Cs, dz = [], [], [], []; o = 0; under = 0
    for it in man['items']:
        if it['p'] not in LOOSE: continue
        V, F = LF.load_glb(os.path.join(pieces, it['p'] + '.glb')); C = LF.load_glb.colours; V = LF.place(V, it)
        _, one = np.unique(V.round(5), axis=0, return_inverse=True); one = one.ravel()          # a piece's hard edges split its vertices: weld to find pieces
        lab = trimesh.graph.connected_component_labels(one[F][:, [0, 1, 1, 2]].reshape(-1, 2), node_count=one.max() + 1)[one]; gone = np.zeros(len(V), bool)
        for k in range(lab.max() + 1):
            m = lab == k; v = V[m]
            if (v[:, 2] < G.sample(bed, v[:, 0], v[:, 1])).all(): gone |= m; under += 1; continue
            low = v[v[:, 2] < v[:, 2].min() + 0.3 * np.ptp(v[:, 2])]
            b = G.sample(bed, low[:, 0], low[:, 1]); r = G.sample(rock, v[:, 0], v[:, 1])
            on_rock = np.median(r) > np.median(b) and np.median(v[:, 2] - r) > -0.02 and np.median(low[:, 2] - G.sample(rock, low[:, 0], low[:, 1])) < 0.03
            d = 0.0 if on_rock else float(np.median(b)) - BED * float(np.ptp(v[:, 2])) - float(v[:, 2].min()); V[m, 2] += d; dz.append(d)
        F = F[~gone[F[:, 0]]]; u, inv = np.unique(F, return_inverse=True)
        Vs.append(V[u]); Fs.append(inv.reshape(-1, 3) + o); Cs.append(C[u]); o += len(u)
    return (np.vstack(Vs), np.vstack(Fs), np.c_[np.vstack(Cs), np.ones(o)], np.array(dz), under) if Vs else None


def sand_points(H, X0, Z0, tol):
    """H on the 5 cm world lattice -> kept lattice points: a cell is split while the height inside differs from the plane of its corners by > tol."""
    keep = np.zeros(H.shape, bool); n0 = 2 ** (LEVELS - 1); keep[::n0, ::n0] = True; split = None
    for lv in range(LEVELS - 1):
        n = n0 >> lv; C = H[::n, ::n]; A, B, D, E = C[:-1, :-1], C[:-1, 1:], C[1:, :-1], C[1:, 1:]; err = np.zeros(A.shape)
        for a in range(n + 1):
            for b in range(n + 1):
                u, v = b / n, a / n; pred = (1 - v) * ((1 - u) * A + u * B) + v * ((1 - u) * D + u * E)
                err = np.maximum(err, np.abs(H[a:H.shape[0] - n + a:n, b:H.shape[1] - n + b:n] - pred))
        s = err > tol[n // 2::n, n // 2::n]
        if split is not None: s &= np.repeat(np.repeat(split, 2, 0), 2, 1)
        s_ = ndimage.binary_dilation(s) if lv < LEVELS - 2 else s     # graded: neighbours one level apart at most, roughly
        if split is not None: s_ &= np.repeat(np.repeat(split, 2, 0), 2, 1)
        j, i = np.nonzero(s_); h = n // 2
        for a in (0, h, n):
            for b in (0, h, n): keep[j * n + a, i * n + b] = True
        split = s_
    return keep


def srgb(c): return np.array([x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c])


def lag_paint(fz):
    """The coarse lag the current leaves (broken shell, coarser than the sand), as the Blender frame paints it (rig_floor.py floor_material: hashc,
    rubc; the pale shell flecks, 4 % of the area, left out). Every step there mixes a paint into the plain sand, so the whole is
    k x sand + c: returned as c / (1 - k) (linear, dry paint) and k (share of plain sand), both on the layout grid."""
    w = np.stack([fz[k].astype(float) for k in ('pav', 'rub', 'hash', 'fine')]); t = w.sum(0); w = np.where(t > 1e-3, w / np.maximum(t, 1e-3), np.array([1.0, 0, 0, 0])[:, None, None])
    lag = w[0] + w[2]; warm = 0.6 * fz['warm'].astype(float)      # bare rock lies under plates of its own; round them the floor is lag
    k = w[3] + 0.55 * w[1] + lag * (1 - warm) * 0.5
    c = (0.45 * w[1])[..., None] * srgb((0.62, 0.60, 0.54)) + (lag * (1 - warm) * 0.5)[..., None] * srgb((0.74, 0.71, 0.63)) + (lag * warm)[..., None] * srgb((0.80, 0.70, 0.55))
    return c / np.maximum(1 - k, 1e-3)[..., None], k


def rim_sand(G, sand, plate, fz, seats):
    """What the current does at a plate's edge. The built sand meets most rims flush (median step 1 cm), so the edge reads as painted on. Where the
    flow meets a step it scours the sand at its foot (SCOUR_M, over SCOUR_L), most in the lee; where it runs up against the plate some of the sand
    banks on it and laps over the rim in patches (DRIFT_M above the plate, reaching LAP_M in). Faces the outline to the floor's own flow field; nothing moves within
    SEAT_M of a colony's seat. -> the change in sand height (m), layout grid"""
    on = plate > sand; din = ndimage.distance_transform_edt(on) * G.r; dout, (ni, nj) = ndimage.distance_transform_edt(~on, return_indices=True); dout = dout * G.r
    b = ndimage.gaussian_filter(on.astype(float), 0.15 / G.r); gy, gx = np.gradient(b); gl = np.hypot(gx, gy) + 1e-6           # outward = down the blurred mask
    ux, uy = (ndimage.gaussian_filter(fz[k].astype(float), 0.3 / G.r) for k in ('flowx', 'flowy')); ul = np.hypot(ux, uy) + 1e-6
    face = -(gx * ux + gy * uy) / (gl * ul); face = np.where(gl > 0.05, face, 0.0)                                                    # +1: the flow leaves the plate here
    top = np.where(on, plate, plate[ni, nj]); patch = 0.5 + 0.25 * np.sin(G.X * 3.1 + 1.7 * np.sin(G.Y * 2.3)) + 0.25 * np.sin(G.Y * 4.3 + 1.3 * np.sin(G.X * 3.7))
    free = np.ones(on.shape)
    for x, y, r in seats: free = np.minimum(free, sstep(r, r + 0.2, np.hypot(G.X - x, G.Y - y)))
    step = np.maximum(top - sand, 0.0); lap = sstep(0.1, 0.6, -face) * sstep(0.6, 0.8, patch)
    want = np.clip(SCOUR_M - step, 0.0, SCOUR_M) * (0.75 + 0.25 * sstep(-0.3, 0.5, face)) * (1 - lap) * np.exp(-(dout / SCOUR_L) ** 2) * ~on   # only what the step lacks
    level = top + DRIFT_M
    reach = np.where(on, 1 - sstep(0.4 * LAP_M, LAP_M, din), 1 - sstep(0.05, BANK_L, dout))
    d = np.where(step < 0.08, np.maximum(level - sand, 0.0) * lap * reach, 0.0) - want
    return ndimage.gaussian_filter(d, 0.03 / G.r) * free


def slump(sand, plate, r):
    """Loose sand cannot stand steeper than its angle of repose (REPOSE): what does, slides off (the builder left 14-25 cm sand teeth at plate rims).
    Lowers only; a plate holds the sand that leans on it."""
    s = np.maximum(sand, plate); d = REPOSE * r
    for _ in range(40):
        q = np.pad(s, 1, mode='edge'); n = s.copy()
        for i, j, k in ((0, 1, 1), (2, 1, 1), (1, 0, 1), (1, 2, 1), (0, 0, 2 ** .5), (0, 2, 2 ** .5), (2, 0, 2 ** .5), (2, 2, 2 ** .5)):
            n = np.minimum(n, q[i:i + s.shape[0], j:j + s.shape[1]] + d * k)
        n = np.where(plate >= sand, s, n)
        if np.abs(n - s).max() < 1e-4: break
        s = n
    return np.minimum(sand, np.where(plate >= sand, sand, s))


def flat_rock(G, W, lev, LF, laid, sand):
    """Height over the level ground of rock near the surface of the sand that is flat enough to hold sand, -9 elsewhere. Each rock stands as the game seats
    it, one rigid piece on the ground at its own origin (the rock fit holds where a rock stands out of the sand, not over its buried foot), and its faces
    are picked by their own height: the toe of a foot runs out right under the wall, where the rock's top says nothing about it."""
    fl = []; ceil = getattr(G, 'ceil', None)
    for V, F, _, up in laid:
        V = V.copy(); X, Z = W.to_world(V[:, 0], V[:, 1]); V[:, 2] += up - lev.at(X, Z); h = V[:, 2] - G.sample(sand, V[:, 0], V[:, 1])
        n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
        f = F[(n[:, 2] > FLAT * np.linalg.norm(n, axis=1)) & (h[F].max(1) > -DRAPE_M) & (h[F].min(1) < 2 * SHOW_M)]
        if len(f): fl.append((V[f].reshape(-1, 3), np.arange(3 * len(f)).reshape(-1, 3)))
    flat = LF.raster_rock(G, fl)[0] if fl else np.full(sand.shape, -9.0); G.ceil = ceil
    return flat


def in_surface(G, W, lev, laid, sand, per_m2=4000, off=0.025, turn=15.0):
    """m2 of rock lying in the surface of the sand: within `off` of it and turned less than `turn` degrees from it, on the rocks as the game seats them."""
    rng = np.random.default_rng(1); gy, gx = np.gradient(sand, G.r); m2 = 0.0
    for V, F, _, up in laid:
        T = V[F]; n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); a = np.linalg.norm(n, axis=1) / 2; k = (T[..., 2].min(1) < 0.6) & (n[:, 2] > 0)
        if not k.any(): continue
        T, n, a = T[k], n[k] / (2 * a[k][:, None]), a[k]; i = rng.choice(len(T), int(a.sum() * per_m2), p=a / a.sum()); u = rng.random((len(i), 2)); u = np.where(u.sum(1)[:, None] > 1, 1 - u, u)
        p = T[i, 0] + u[:, :1] * (T[i, 1] - T[i, 0]) + u[:, 1:] * (T[i, 2] - T[i, 0]); h = p[:, 2] + up - lev.at(*W.to_world(p[:, 0], p[:, 1])) - G.sample(sand, p[:, 0], p[:, 1])
        s = np.c_[-G.sample(gx, p[:, 0], p[:, 1]), -G.sample(gy, p[:, 0], p[:, 1]), np.ones(len(p))]
        m2 += ((np.abs(h) < off) & ((s * n[i]).sum(1) > np.cos(np.radians(turn)) * np.linalg.norm(s, axis=1))).sum() / per_m2
    return round(float(m2), 3)


def drape(sand, flat, r):
    """Sand settles on flat rock that lies just under or just over its surface; only what stands clear of it stays bare. Without this a foot that runs
    out nearly level crosses the sand in slivers and pale see-through patches. Raises only, and runs out round the place at DRAPE_FALL."""
    top = sand + SHOW_M + DRAPE_M; s = sand; d = DRAPE_FALL * r
    for lift in (SHOW_M, GRAZE_M + 0.01, GRAZE_M + 0.01):          # the raised sand can come level with the next flat step of the rock: that one is covered too, up to `top`
        c = np.where((flat > s - DRAPE_M) & (flat < s + lift), np.minimum(flat + DRAPE_M, top), -99.0)      # from these places only: the sand's own hollows stay
        for _ in range(60):
            q = np.pad(c, 1, mode='edge'); n = c.copy()
            for i, j, k in ((0, 1, 1), (2, 1, 1), (1, 0, 1), (1, 2, 1), (0, 0, 2 ** .5), (0, 2, 2 ** .5), (2, 0, 2 ** .5), (2, 2, 2 ** .5)):
                n = np.maximum(n, q[i:i + s.shape[0], j:j + s.shape[1]] - d * k)
            n = np.minimum(n, top); n = np.where(n > s, n, np.where(c > -99, c, -99.0))         # stops where it has run out
            if np.abs(n - c).max() < 1e-4: break
            c = n
        s = np.maximum(s, c)
    return s


def boundary_loops(F):
    """Edges used by one face only, chained into loops of vertex indices (direction arbitrary: plates.py turns side faces one by one)."""
    e, n = np.unique(np.sort(F[:, [0, 1, 1, 2, 2, 0]].reshape(-1, 2), 1), axis=0, return_counts=True); nb = {}; loops = []
    for a, b in e[n == 1]: nb.setdefault(int(a), []).append(int(b)); nb.setdefault(int(b), []).append(int(a))
    while nb:
        L = [next(iter(nb))]
        while True:
            q = [k for k in nb.pop(L[-1]) if k in nb]
            if not q: break
            L.append(q[0])
        loops.append(L)
    return loops


def close_pinholes(V, F, max_n=12):
    """plates.py lays a plate's top by a free Delaunay of its rim: at a sharp corner a sliver is dropped (2-6 cm hole). Close those, facing up;
    the open ring of the buried foot (hundreds of vertices) stays open."""
    small = [L for L in boundary_loops(F) if 3 <= len(L) <= max_n]
    T = np.array([[L[0], L[k], L[k + 1]] for L in small for k in range(1, len(L) - 1)], int).reshape(-1, 3)
    down = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])[:, 1] < 0; T[down] = T[down][:, ::-1]
    return np.vstack([F, T]), len(small)


def write(path, V, F, col, N=None, name='floor'):
    import trimesh
    m = trimesh.Trimesh(V, F, process=False, vertex_normals=N)
    m.visual = trimesh.visual.ColorVisuals(m, vertex_colors=(np.clip(col, 0, 1) * 255).astype(np.uint8))
    s = trimesh.Scene(); s.add_geometry(m, node_name=name, geom_name=name); s.export(path, include_normals=True)


def write_groups(path, V, F, col, lab, name):
    """One mesh node per HARD_CELL_M square of whole stones (lab = the stone each vertex belongs to), all in one file. The engine culls, shadows and
    coarsens per mesh by its box: one mesh round the whole lagoon always stood "near" and was drawn in full from anywhere."""
    import trimesh
    n = lab.max() + 1; c = np.stack([ndimage.mean(V[:, k], lab, np.arange(n)) for k in (0, 2)], 1); cell = np.unique(np.floor(c / HARD_CELL_M).astype(int), axis=0, return_inverse=True)[1].ravel()[lab]
    s = trimesh.Scene(); C = (np.clip(col, 0, 1) * 255).astype(np.uint8)
    for k in np.unique(cell[F[:, 0]]):
        u, inv = np.unique(F[cell[F[:, 0]] == k], return_inverse=True); m = trimesh.Trimesh(V[u], inv.reshape(-1, 3), process=False); m.visual = trimesh.visual.ColorVisuals(m, vertex_colors=C[u])
        s.add_geometry(m, node_name=f'{name}_{k}', geom_name=f'{name}_{k}')
    s.export(path, include_normals=True)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--floor', required=True); ap.add_argument('--manifest', required=True); ap.add_argument('--level', required=True)
    ap.add_argument('--pieces', required=True); ap.add_argument('--yaw', type=float, required=True); ap.add_argument('--out', required=True)
    ap.add_argument('--shed', default='', help="coral rubble kit folder: rubble grown from the corals above it (shed_rubble.py) in place of the LOOSE items; none = no loose pieces at all (the lagoon since 22 Dec: STYLE.md, the sand's edge is a clean, quiet line)")
    ap.add_argument('--heads', default='', help='low_heads.py output: the grown stones under the corals on open sand (goes with --shed)')
    ap.add_argument('--lag', action='store_true', help='the sand carries the coarse lag: COLOR_0 = the lag\'s dry paint, alpha = share of plain sand (ground_surface lag_vertex)')
    ap.add_argument('--ripples', action='store_true', help='wave ripples and the coarse shell sand in their hollows on open sand (lagoon_ripples.py); COLOR_0 = the shell sand\'s paint, alpha = share of plain sand')
    ap.add_argument('--generator', default=os.path.join(os.path.dirname(os.path.abspath(__file__)), 'v08'))
    a = ap.parse_args(); t0 = time.time(); sys.path[:0] = [a.generator, os.path.dirname(os.path.abspath(__file__))]
    import trimesh, layered_floor as LF
    man = json.load(open(a.manifest)); rep = json.load(open(os.path.join(a.floor, 'report.json'))); fz = np.load(os.path.join(a.floor, 'fields.npz'))
    if rep['manifest'] != man['version']: sys.exit(f"floor was built on layout {rep['manifest']}, the manifest is {man['version']}: rebuild it")
    os.makedirs(a.out, exist_ok=True)
    G = LF.Grid(tuple(float(v) for v in fz['bounds']), float(fz['res'])); W = World(man, a.yaw); lev = Level(a.level)
    fit, laid = rock_fit(G, W, lev, LF, man, a.pieces)
    sand = fz['z'].astype(float); hard = {}
    for nm in ('plates', 'rubble') if rep['params'].get('sheets', True) else ():
        m = list(trimesh.load(os.path.join(a.floor, nm + '.glb'), process=False).geometry.values())[0]; v = np.asarray(m.vertices)
        hard[nm] = (np.c_[v[:, 0], -v[:, 2], v[:, 1]], np.asarray(m.faces), np.asarray(m.visual.vertex_colors) / 255.0)
    rock, under = LF.raster_rock(G, [r[:2] for r in laid]); extra = {}
    taken = None
    if hard: plate = LF.raster_rock(G, [hard['plates'][:2]])[0]
    elif not (a.shed and a.heads): sys.exit('a floor without sheets needs --shed (a kit or none) and --heads: the corals on open sand stand on grown stones')
    else:                                                    # no sheets: hard ground on open sand = what the corals there left behind
        import coral_base as CB
        base = CB.bases(G, LF, man, a.pieces, sand, rock, KNOLL, a.heads); plate, taken = base['top'], base['feet']; sand = sand + base['drift']; hard['coral_base'] = (base['V'], base['F'], base['C']); extra = dict(coral_bases=base['list'])
    cams = [c for c in list(man.get('cams', {}).values()) + list(man.get('cams_v8', {}).values()) if isinstance(c, dict) and 'at' in c]
    if a.shed and a.shed != 'none':
        import shed_rubble as SH
        shed = SH.aprons(G, LF, man, a.shed, sand, plate, rock, np.where(rock > -5, under, 9.0), rock_colour(laid), [c['at'] for c in cams], KNOLL, taken)
        sand = sand + shed['swell']; shed_bed = np.maximum(sand, plate); hard['coral_rubble'] = (shed['V'], shed['F'], shed['C']); extra |= dict(shed_version=SH.VERSION, shed_piles=len(shed['piles']), shed_pieces=len(shed['pieces']), shed_checks=SH.checks(shed))
        json.dump(shed['pieces'], open(os.path.join(a.out, 'coral_rubble_pieces.json'), 'w'))
    if 'plates' in hard: sand = sand + rim_sand(G, sand, plate, fz, [(*it['at'][:2], SEAT_M) for it in man['items'] if it.get('seat') == 'hard'])
    sand = slump(sand, plate, G.r); bed = np.maximum(sand, plate)
    if not a.shed:
        loose = lay_loose(G, LF, man, a.pieces, bed, rock)
        if loose: hard['coral_rubble'] = loose[:3]; extra = dict(loose_buried=loose[4], loose_moved_m=[round(float(v), 3) for v in (loose[3].min(), np.median(loose[3]), loose[3].max())])
    edge = sstep(0, EDGE_M, np.minimum(np.minimum(G.X - G.x0, G.x1 - G.X), np.minimum(G.Y - G.y0, G.y1 - G.Y)))
    gX, gZ = W.to_world(G.X, G.Y); lx1, lz1 = lev.x0 + CELL * (lev.H.shape[1] - 1), lev.z0 + CELL * (lev.H.shape[0] - 1)   # built past the level's own rim: ease out there too, or its last sand stands as a step
    edge = edge * sstep(0, EDGE_M, np.minimum(np.minimum(gX - lev.x0, lx1 - gX), np.minimum(gZ - lev.z0, lz1 - gZ)))
    if a.ripples:
        import lagoon_ripples as LR
        rip, shell, waves = LR.lay(G, W, man, sand, (rock > -5) | (plate > sand - 0.02), edge, os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../engine/godot')); sand = sand + rip; bed = np.maximum(sand, plate)
    D = edge * (sand + fit)                                 # what the floor adds to the level ground, layout grid
    up = drape(D, flat_rock(G, W, lev, LF, laid, D), G.r) - D
    rested = dict(rock_in_surface_m2=[in_surface(G, W, lev, laid, D), in_surface(G, W, lev, laid, D + up)], drape_max_m=round(float(up.max()), 3), drape_m2=round(float((up > 0.005).sum()) * G.r ** 2, 1))
    print('rock lying in the surface of the sand, before and after the sand settled on it: %s' % rested)
    D = D + up; sand = sand + up; bed = np.maximum(sand, plate)
    def ground(X, Z):
        x, y = W.to_layout(np.asarray(X, float), np.asarray(Z, float)); i, j = G.ij(x, y)
        return lev.at(X, Z) + ndimage.map_coordinates(D, [i, j], order=1, mode='constant', cval=0.0)
    # the level tiles the built floor touches, replaced whole
    cx, cz = W.to_world(G.X[::8, ::8].ravel(), G.Y[::8, ::8].ravel())
    rep_t = [t for t, (x0, z0, x1, z1) in lev.tiles.items() if ((cx > x0) & (cx < x1) & (cz > z0) & (cz < z1)).any()]
    B = np.array([lev.tiles[t] for t in rep_t]); X0, Z0, X1, Z1 = B[:, 0].min(), B[:, 1].min(), B[:, 2].max(), B[:, 3].max()
    h = CELL / 2 ** (LEVELS - 1); xs = np.arange(int(round((X1 - X0) / h)) + 1) * h + X0; zs = np.arange(int(round((Z1 - Z0) / h)) + 1) * h + Z0
    XX, ZZ = np.meshgrid(xs, zs); H = ground(XX, ZZ)
    eyes = [c['at'] for c in cams]
    lx, ly = W.to_layout(XX, ZZ); de = np.min([np.hypot(lx - e[0], ly - e[1] - 2.0) for e in eyes], 0)   # 2 m in front: what a camera at 1 m sees
    tol = TOL[0] + (TOL[1] - TOL[0]) * sstep(*TOL_R, de)
    foot = ndimage.distance_transform_edt(~((plate > sand - 0.02) | (rock > -5))) * G.r       # wherever a swimmer can stop: the sand meets hard ground as finely as in front of a camera
    far = ndimage.map_coordinates(foot, G.ij(lx, ly), order=1, mode='constant', cval=99.0); tol = np.maximum(tol, np.where(de > TOL_R[1], TOL_OPEN * sstep(*OPEN_R, far), 0))
    tf = TOL_FOOT + (TOL_FAR - TOL_FOOT) * sstep(*FAR_R, de)
    err = np.minimum(tol, tf + (TOL[1] - tf) * sstep(*FOOT_R, far) + TOL_OPEN * sstep(*OPEN_R, far))
    if a.ripples:                                           # fine enough to hold a ripple's round back where a swimmer comes near one; its own bar where the camera stands close
        wv = ndimage.map_coordinates(waves, G.ij(lx, ly), order=1, mode='constant', cval=0.0); bar = TOL_RIPPLE[0] + (TOL_RIPPLE[1] - TOL_RIPPLE[0]) * sstep(*RIPPLE_R, np.minimum(de, far + 2)); err = np.where(wv > 0.05, bar, err)
    keep = sand_points(H, X0, Z0, err)
    if a.lag:
        paint, k = lag_paint(fz); k = 1 - edge * (1 - k); gi = G.ij(lx, ly); at = lambda A: ndimage.map_coordinates(A, gi, order=1, mode='nearest')
        inside = (lx > G.x0) & (lx < G.x1) & (ly > G.y0) & (ly < G.y1); K = np.where(inside, at(k), 1.0); PC = np.stack([at(paint[..., q] * (1 - k)) for q in range(3)], -1) / np.maximum(1 - K, 1e-3)[..., None]
        keep |= sand_points(K, X0, Z0, LAG_TOL[0] + (LAG_TOL[1] - LAG_TOL[0]) * sstep(*TOL_R, de))    # points where the paint bends, too
    if a.ripples:
        K = 1 - ndimage.map_coordinates(shell, G.ij(lx, ly), order=1, mode='constant', cval=0.0); PC = np.broadcast_to(LR.PAINT, K.shape + (3,))
    J, I = np.nonzero(keep); P2 = np.c_[xs[I], zs[J]]; T = Delaunay(np.c_[I, J].astype(float)).simplices
    q = np.c_[I, J][T].astype(float); ar = (q[:, 1, 0] - q[:, 0, 0]) * (q[:, 2, 1] - q[:, 0, 1]) - (q[:, 1, 1] - q[:, 0, 1]) * (q[:, 2, 0] - q[:, 0, 0])
    T = T[np.abs(ar) > 1e-6]; ar = ar[np.abs(ar) > 1e-6]; T[ar > 0] = T[ar > 0][:, ::-1]        # glTF: counter-clockwise seen from above (y up, x right, z toward us)
    V = np.c_[P2[:, 0], H[J, I], P2[:, 1]]
    fn = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); N = np.zeros_like(V)          # normals of the mesh as drawn, over the whole sheet (no seam between tiles)
    for k in range(3): np.add.at(N, T[:, k], fn)
    N /= np.linalg.norm(N, axis=1)[:, None]
    cen = V[T].mean(1); owner = np.full(len(T), -1)
    for k, t in enumerate(rep_t):
        x0, z0, x1, z1 = lev.tiles[t]; owner[(cen[:, 0] > x0) & (cen[:, 0] < x1) & (cen[:, 2] > z0) & (cen[:, 2] < z1)] = k
    n_sand = 0; files = []
    for k, t in enumerate(rep_t):
        f = T[owner == k]; u, inv = np.unique(f, return_inverse=True); nm = 'sand_' + t.replace('LG_floor_', '')
        write(os.path.join(a.out, nm + '.glb'), V[u], inv.reshape(-1, 3), np.c_[PC[J[u], I[u]], K[J[u], I[u]]] if a.lag or a.ripples else np.full((len(u), 4), (0.61, 0.59, 0.55, 1.0)), N[u], 'LG_floor_' + nm)
        split_sand.split(os.path.join(a.out, nm + '.glb'), os.path.join(a.out, nm + '.glb'))      # smaller pieces, each at its own level of detail in the game
        files.append(nm + '.glb'); n_sand += len(f)
    # sand as drawn, for the checks: the mesh surface at any point
    from scipy.interpolate import LinearNDInterpolator
    drawn = np.full(H.shape, np.nan)
    tri = Delaunay(P2); lin = LinearNDInterpolator(tri, V[:, 1])
    # hard pieces: the same lift as the sand they were built in
    out = dict(version=VERSION, builder=rep['version'], layout=man['name'], manifest=man['version'], anchor=[*W.o.tolist()], yaw_deg=round(a.yaw, 4), replaces=rep_t, sand=files,
               drop_kinds=['skirt'], drop_role=KNOLL, drop_pieces=list(LOOSE), hard=[nm + '.glb' for nm in hard], **extra, lag=bool(a.lag or a.ripples), ripples=bool(a.ripples), **(dict(lag_grain_m=LR.GRAIN_M, sand_slope=LR.SLOPE) if a.ripples else {}), sand_tris=int(n_sand), replaced_tris=7938 * len(rep_t), checks=rested)
    for nm, (Vl, F, C) in hard.items():
        # which stone (or plate) each vertex belongs to
        _, one = np.unique(Vl.round(5), axis=0, return_inverse=True); one = one.ravel(); lab = trimesh.graph.connected_component_labels(one[F][:, [0, 1, 1, 2]].reshape(-1, 2), node_count=one.max() + 1)[one]
        settle = sand - fz['z'] if nm == 'rubble' else bed - shed_bed if nm == 'coral_rubble' and a.shed else None
        if settle is not None:                  # a stone goes down with the sand it was bedded in
            k = np.arange(lab.max() + 1); foot_v = Vl[:, 2] < ndimage.minimum(Vl[:, 2], lab, k)[lab] + 0.01      # by what the ground lost under its lowest centimetre
            Vl = Vl.copy(); Vl[:, 2] += np.minimum(ndimage.mean(G.sample(settle, Vl[foot_v, 0], Vl[foot_v, 1]), lab[foot_v], k), 0.0)[lab]
            if nm == 'coral_rubble':                # and rolls on until some of it touches
                air = ndimage.minimum(Vl[:, 2] - np.maximum(G.sample(bed, Vl[:, 0], Vl[:, 1]), G.sample(rock, Vl[:, 0], Vl[:, 1])), lab, k); Vl[:, 2] -= np.maximum(air + 0.005, 0.0)[lab]
        x, y, zb = Vl.T; wx, wz = W.to_world(x, y)
        fi = G.sample(D - sand, x, y)          # fit (edge weight 1 here)
        Vw = np.c_[wx, zb + lev.at(wx, wz) + fi, wz]
        if nm == 'plates': F, out['pinholes_closed'] = close_pinholes(Vw, F)
        out[nm + '_tris'] = int(len(F))
        # floating edge: each stone's lowest point, each plate's whole foot ring, over the drawn sand (positive = air under it)
        write_groups(os.path.join(a.out, nm + '.glb'), Vw, F, C, lab, 'rock_' + nm)
        gap = Vw[:, 1] - lin(Vw[:, 0], Vw[:, 2])
        if nm == 'coral_rubble': gap = np.minimum(gap, zb - np.maximum(G.sample(bed, x, y), G.sample(rock, x, y)))   # it may lie on a plate or a rock
        lo = ndimage.minimum(gap, lab, np.arange(lab.max() + 1))
        if nm == 'plates': lo = gap[np.unique(np.concatenate(boundary_loops(F)))]     # the open ring of a plate is its buried foot
        out['checks'][nm + '_float_max_m'] = round(float(np.nanmax(lo)), 4); out['checks'][nm + '_float_over_1cm'] = int((lo > 0.01).sum()); out['checks'][nm + '_edges'] = int(len(lo))
    # drawn sand against the heights it stands for
    rng = np.random.default_rng(1); k = rng.integers(0, H.size, 200000); e = np.abs(lin(XX.ravel()[k], ZZ.ravel()[k]) - H.ravel()[k]); near = de.ravel()[k] < TOL_R[0]
    out['checks'].update(sand_err_near_p99_m=round(float(np.nanpercentile(e[near], 99)), 4), sand_err_p99_m=round(float(np.nanpercentile(e, 99)), 4), fit_max_m=round(float(np.abs(fit).max()), 3),
                         edge_step_max_m=round(float(max(np.abs(H[0] - lev.at(xs, zs[0] + 0 * xs)).max(), np.abs(H[-1] - lev.at(xs, zs[-1] + 0 * xs)).max(), np.abs(H[:, 0] - lev.at(xs[0] + 0 * zs, zs)).max(), np.abs(H[:, -1] - lev.at(xs[-1] + 0 * zs, zs)).max())), 5))
    # the dress's kf_coral_rubble (80,000 triangles) was drawn before and is not now
    out['views'] = rep['checks']['views']; out['added_tris'] = sum(v for k, v in out.items() if k.endswith('_tris') and k != 'replaced_tris') - out['replaced_tris'] - 80000; out['secs'] = round(time.time() - t0)
    json.dump(out, open(os.path.join(a.out, 'floor.json'), 'w'), indent=1); print(json.dumps(out, indent=1))


if __name__ == '__main__': main()
