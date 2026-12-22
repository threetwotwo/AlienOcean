#!/usr/bin/env python3
"""Layered floor 0.1.0 (thread "Build the lagoon floor in layers", 13 Dec 2026; Gary 13 Dec 21:21Z "V8 key frame is also a floor/terrain
study. With layers." and 21:17Z "Are corals like fan coral supposed to be growing straight from the sand/floor?").

A lagoon floor built the way a real one is: a carbonate platform (limestone pavement) under a sand veneer whose thickness the near-bed
current decides, with coral talus shed from every rock and carried by the same current. One dress manifest in, one floor out. No project
or species names: the record says which pieces are rock (kinds), which items are colonies (seat 'hard'), the current (flow) and the frame.

Process, each layer from its cause (plans/look/v8/V8_BRIEF.md "FLOOR in layers"; FLOOR.md in this folder for the pass numbers):
  1. Rock: every rock piece of the manifest rasterised (top height, foot outline). Rock taller than OVERTOP stands in the current.
  2. Current: 2-D potential flow round the standing rock (Laplace, Neumann at rock, uniform far field = manifest flow), plus a lee wake
     carried downstream from each rock (semi-Lagrangian), plus the horseshoe vortex at each upstream foot. Bed stress tau = u^2 (1 - wake)
     + horseshoe. Fast water past flanks and through gaps, still water in the lee: the real reason sand lies where it does.
  3. L0 pavement: the old reef flat, z = -PAVE_D + gentle platform relief + solution pits (limestone). Old hard highs rise where the layout
     roots colonies on the open floor (patch reefs settle on old hard highs; the record's colony list is the authored intent).
  4. Sand veneer: thickness from tau (deposits where slow, stripped where fast), filling pavement hollows first; lee tails; swales;
     ghost-shrimp mounds (floor_v4 / burrow_rule shapes) on the open flats. Exposed pavement = where the veneer runs out.
  5. L1 rubble: pieces break off rock edges (more from taller rock and from colonies) and settle along the same current and the floor's
     slope (rubble_rule v11 settle, generalised from a round head to any rock field): heaps in the lee and downslope, swept upstream.
     Geometry and age shading from rubble_rule v11 fracture()/shade_age() unchanged.
  6. L2 shell hash: the coarse lag the current leaves where it winnows but cannot strip (tau between the ripple and the strip limits),
     and the ring just outside the rubble. L3 fine sand: the rest, ripples along the flow fading near forms. L4 seagrass_ok: calm,
     deep sand clear of the 1.5 m halo (a mask for the layout; this tool places no grass).
Outputs (--out DIR): fields.npz (all grids), floor_soft.glb + floor_hard.glb (the floor split by substrate: the hard part is what a
colony's seat ray may root on), rubble.glb (pieces, hard), maps (PNG previews), report.json (measured checks), provenance.json.

Prior work (R1), ported not rebuilt: seabed/tools/rubble_rule.py v11 (fracture, shade_age, settle law: copied here unchanged as
rubble_rule.py), seat_field.py (horseshoe scour, lee tail, swim-gate trough: re-derived from the flow instead of per-head circles),
floor_v4.py (swales, ghost-shrimp mounds + pits), burrow_rule.py (mound shape), sand_lab/seabed_sand (ripples follow the flow),
Godot ground_surface GroundBlend share/hard/G.rub fields (the game output writes exactly those).
Usage: python3 layered_floor.py <manifest.json> <piece_dir> --out DIR [--res 0.05] [--bounds x0,y0,x1,y1] [--seed 1] [--knolls drop]
"""
import argparse, json, math, os, random, sys, time, hashlib
import numpy as np
from scipy import ndimage, sparse
from scipy.sparse.linalg import spsolve

HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import rubble_rule as RR

VERSION = '0.17.0'
P = dict(
    rock_kinds=['SB_', 'v8_head_', 'v8_bommie_', 'v8_pinnacle_'],   # overridden by manifest 'rock_kinds' if present
    knoll_role='dead-coral outcrop',   # manifest stand-in knolls the floor replaces with pavement highs (--knolls drop)
    overtop=0.15,        # m: rock lower than this lets the current over it (not an obstacle)
    pave_d=0.16,         # m: pavement level under the open flats (sand veneer thickness there)
    pave_relief=0.05,    # m: platform relief amplitude (+-), 3-8 m
    pit_d=0.025,         # m: solution pit depth
    tau_dep=0.9,         # bed stress (far field = 1, the open rippled flat) under which the veneer is full
    tau_strip=1.6,       # over which the veneer is stripped to pavement
    tau_hash=(1.1, 1.35), # winnowed to a coarse lag (shell hash) between these
    fill_scale=2.5,      # m: the sand levels the platform at this scale (sand fills hollows, crests break through)
    plat_swale=0.16,     # m: platform swells 6-12 m (the reef flat is not flat), faded to 0 within 2 m of rock
    horseshoe=1.1,       # horseshoe vortex stress at an upstream foot (x rock height factor)
    wake_len=3.0,        # m: lee wake length per metre of rock height
    tail_h=0.06,         # m: extra sand in the lee tail
    swale=0.09,          # m: sand swale amplitude (5-10 m)
    mounds=70, pits=50,  # ghost-shrimp mounds and burrow pits on calm open sand
    travel=0.25,         # m: mean storm travel of a loose piece (rubble_rule v9 0.5 m = a 0.3 m rim at these feet; aprons are 1-2 m)    # pieces shed per colony (dead branches, broken plates)
    # r3 (critic r2: colony seats were small tan nubs flush with the sand; no readable pavement): pavement = 3-4 BROAD low slabs of the
    # platform, 2-4 m across, < 15 cm proud, where the current strips the veneer (gate lane) and round the hero rock; every colony that
    # roots on the open floor stands on one. A metaball field over those seeds: neighbours within ~2.5 m merge into one slab.
    plates=True,         # r7 (Fable method answer): pavement = its own plate meshes (plates.py) in the rock material, not a heightfield tint
    plate_proud=(0.03, 0.06),   # m: plate top over the local sand (r9 critic: 3-6 cm)
    plate_down=(0.3, 0.75),      # m: a free colony's plate runs down-current of it (seeds at these offsets): never concentric (r6 gate tyre)
    plate_link=3.0,      # m: colonies this close share one plate (union-find; r11b)
    v13=True,            # 0.13: bedrock + transported veneer (veneer.py); False = the 0.12 plate path
    v13_exposed=0.15,    # exposed share of the floor within 6 m of the cameras (Fable check 7: 10-20 % of floor pixels)
    knuckles=False,      # r9 limestone bosses under open-floor colonies (r10 critics: pillow pads)
    mega_l=2.2, mega_h=0.09,   # r11: megaripple wavelength and crest height (m), steep lee faces
    open_swell=0.075,    # m: r11 long-wave sand swells (6 m; +-1 std = 15 cm crest to trough); r10 had 2.8 m
    dune_h=0.11,         # r9 (critic r8: 60 % = 6.6 cm did not read): round 3's full height. r8: round 3's foreground dune (its 11 cm slab raise, as SAND) at 60 % height, lobed edge (critic r7: the only real relief)
    slab_sigma=0.45,     # m: metaball radius of a free colony's seed (alone: a slab ~2.3 m across)
    hero_sigma=1.4,      # m: of the hero rock's seed (a slab ring ~1 m round its foot)
    hero_roles=('focal bommie', 'player centre-left'),   # manifest roles whose rock gets the pavement ring (r4: hero foot in key/wide, player centre)
    hero_front=('key', (1.5,), 0.85),   # r5: the focal plate runs on 2-3 m in front of the main stack toward this camera (seeds at these m, sigma)
    apron_roles=('focal bommie', 'key foreground frame', 'player foreground anchor', 'school sand coral head'),   # r5: built aprons at these feet
    apron_n=(5, 9), apron_L=0.40, apron_ratio=5.0, apron_reach=1.0,   # fragments per foot, largest m, largest:smallest, max m from the foot
    hero_calm=2.5,       # m: no platform swell within this of a hero rock (r7m: a lit crest replaced the hero's dark shadow pool)
    slab_thr=(0.55, 0.72),# metaball level of the slab edge (outer, inner): a ~0.3 m rounded edge
    slab_gate=1.0,       # weight of the gate lane (chan) in the slab field
    slab_h=0.08,         # m: slab top over the surrounding sand (+-30 % undulation; bar < 0.15)
    slab_lap=0.035,      # m: sand laps the slab edges up to this (+- noise at 0.35 m): a ragged waterline, not a ring
    bury=0.12,           # r9 (critic r8: rocks sunk 10-15 %); was .07. rock bases buried by this share of the rock's height in a sand skirt (critic r2: 5-10 %)
    bury_r=0.5,          # m: the skirt's fall-off
    cracks=3,            # r4: Voronoi seeds per slab: its cracks are their borders (2-3 soft-bevelled cracks), 4 cm deep, holding pale sand
    potholes=(1, 2),     # solution basins per slab, r 0.15-0.3 m, 6 cm deep, sand-filled
    feather=0.035,       # m: sand feathered over a slab's lee edge, in streaks along the current
    aprons=3,            # r4: rubble only in this many massed aprons (critic r3: delete ~80 % of the loose pebbles)
    apron_breaks=70,     # breaks per apron
    apron_spread=0.9,    # m: along the rock foot
    scour_warp=0.3,      # the stress that strips the veneer is warped by this (+-) at 0.9 m: irregular hollows, not discs (critic r2)
    gate_tau=0.45,       # bed stress added in an arch's gate lane (the current funnels through it)
    gate_len=2.0,        # m: lane length each side of the roof
    clusters_per_m=7.0,  # rubble clusters per metre of rock outline per metre of rock height
    colony_clusters=0,   # clusters of a colony's own broken pieces (r3: 0, the colonies stand on slabs; r2's read as sprinkled pebbles)
    apron_max=1.5,       # m: no rubble cluster rests farther than this from rock (critic r1) ...
    apron_rock_r=1.0,    # ... nor farther than this share of the nearest rock's radius (critic r2: graded aprons within one rock radius)
)

# ---------------- rock ----------------
def load_glb(path):
    """-> (V (n,3) in the layout frame z up, F) of the visual mesh only (no _COL_ hulls, no _TRI)."""
    import trimesh
    s = trimesh.load(path, process=False)
    geoms = []
    if hasattr(s, 'graph'):
        for name in s.graph.nodes_geometry:
            T, g = s.graph[name]
            if '_COL_' in g or g.endswith('_TRI') or '_COL_' in name: continue
            m = s.geometry[g].copy(); m.apply_transform(T); geoms.append(m)
    else:
        geoms = [s]
    V = []; F = []; C = []; o = 0
    for m in geoms:
        v = np.asarray(m.vertices); V.append(np.c_[v[:, 0], -v[:, 2], v[:, 1]]); F.append(np.asarray(m.faces) + o); o += len(v)
        try: c = np.asarray(m.visual.vertex_colors)[:, :3] / 255.0
        except Exception: c = np.full((len(v), 3), 0.5)
        C.append(c if len(c) == len(v) else np.full((len(v), 3), 0.5))
    load_glb.colours = np.vstack(C)
    return np.vstack(V), np.vstack(F)

def place(V, it):
    a = float(it.get('rot', 0)); s = float(it.get('s', 1)); c, sn = math.cos(a), math.sin(a)
    x = V[:, 0] * s; y = V[:, 1] * s; z = V[:, 2] * s
    at = it['at']
    return np.c_[c * x - sn * y + at[0], sn * x + c * y + at[1], z + (at[2] if len(at) > 2 else 0.0)]

class Grid:
    def __init__(self, b, res):
        self.x0, self.y0, self.x1, self.y1 = b; self.r = res
        self.nx = int(round((self.x1 - self.x0) / res)) + 1; self.ny = int(round((self.y1 - self.y0) / res)) + 1
        self.xs = self.x0 + np.arange(self.nx) * res; self.ys = self.y0 + np.arange(self.ny) * res
        self.X, self.Y = np.meshgrid(self.xs, self.ys)
    def ij(self, x, y):
        return (y - self.y0) / self.r, (x - self.x0) / self.r
    def sample(self, A, x, y, order=1):
        i, j = self.ij(np.asarray(x, float), np.asarray(y, float))
        return ndimage.map_coordinates(A, [np.atleast_1d(i), np.atleast_1d(j)], order=order, mode='nearest')

def raster_rock(G, rocks):
    """top height and lowest base per cell from the placed rock meshes (vertices + face centroids + edge midpoints splatted, holes closed)."""
    top = np.full((G.ny, G.nx), -np.inf); base = np.full((G.ny, G.nx), np.inf)
    for V, F in rocks:
        pts = np.vstack([V, V[F].mean(1), 0.5 * (V[F[:, 0]] + V[F[:, 1]]), 0.5 * (V[F[:, 1]] + V[F[:, 2]]), 0.5 * (V[F[:, 2]] + V[F[:, 0]])])
        i, j = G.ij(pts[:, 0], pts[:, 1]); i = np.round(i).astype(int); j = np.round(j).astype(int)
        ok = (i >= 0) & (i < G.ny) & (j >= 0) & (j < G.nx); i, j, z = i[ok], j[ok], pts[ok, 2]
        np.maximum.at(top, (i, j), z); np.minimum.at(base, (i, j), z)
    have = np.isfinite(top)
    closed = ndimage.binary_closing(have, iterations=2) & ~have
    if closed.any():
        t2 = ndimage.grey_dilation(np.where(have, top, -9), size=5); b2 = -ndimage.grey_dilation(np.where(have, -base, -9), size=5)
        top[closed] = t2[closed]; base[closed] = b2[closed]
    top[~np.isfinite(top)] = -9; base[~np.isfinite(base)] = 9
    return top, base

# ---------------- current ----------------
def potential_flow(G, solid, U, step):
    """|u| / |U| on a coarse grid (step cells) round 'solid' cells: Laplace phi, zero normal flux at solid, phi = U.x on the frame edge."""
    s = solid[::step, ::step].copy(); ny, nx = s.shape; h = G.r * step
    lab, nl = ndimage.label(~s); edge_l = set(np.unique(np.r_[lab[0], lab[-1], lab[:, 0], lab[:, -1]])) - {0}
    s |= ~np.isin(lab, list(edge_l))          # pockets of water shut in by rock: still water, part of the obstacle
    X = G.X[::step, ::step]; Y = G.Y[::step, ::step]
    fl = ~s; idx = -np.ones(s.shape, int); idx[fl] = np.arange(fl.sum()); n = int(fl.sum())
    rows = []; cols = []; vals = []; rhs = np.zeros(n); diag = np.zeros(n)
    I, J = np.nonzero(fl); k = idx[I, J]
    for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        I2, J2 = I + di, J + dj
        out = (I2 < 0) | (I2 >= ny) | (J2 < 0) | (J2 >= nx)
        I2c = np.clip(I2, 0, ny - 1); J2c = np.clip(J2, 0, nx - 1)
        sol = ~out & s[I2c, J2c]
        inn = ~out & ~sol
        diag[k[~sol]] += 1.0
        rows.append(k[inn]); cols.append(idx[I2c[inn], J2c[inn]]); vals.append(-np.ones(inn.sum()))
        gx = X[I, J] + dj * h; gy = Y[I, J] + di * h
        rhs[k[out]] += (U[0] * gx + U[1] * gy)[out]
    A = sparse.csr_matrix((np.concatenate([diag] + vals), (np.concatenate([np.arange(n)] + rows), np.concatenate([np.arange(n)] + cols))), shape=(n, n))
    phi = np.zeros(s.shape); phi[fl] = spsolve(A.tocsc(), rhs)
    _, (fi, fj) = ndimage.distance_transform_edt(s, return_indices=True)
    phx = phi[fi, fj]                          # rock cells take the nearest water's phi: no false gradient across the foot (zero normal flux)
    gy_, gx_ = np.gradient(phx, h)
    # one-sided at solid neighbours: zero the component into the rock
    sp = np.hypot(gx_, gy_) / max(np.hypot(*U), 1e-9)
    sp[s] = 0.0
    sp = ndimage.zoom(sp, (G.ny / ny, G.nx / nx), order=1)[:G.ny, :G.nx]
    vx = ndimage.zoom(np.where(s, 0, gx_), (G.ny / ny, G.nx / nx), order=1)[:G.ny, :G.nx]
    vy = ndimage.zoom(np.where(s, 0, gy_), (G.ny / ny, G.nx / nx), order=1)[:G.ny, :G.nx]
    return sp, vx, vy

def wake(G, block, U, length, step=4):
    """lee shelter 0..1: the blockage carried downstream, decaying over 'length' (m, per cell from block's height factor)."""
    b = block[::step, ::step]; h = G.r * step; u = np.array(U, float) / np.hypot(*U)
    W = b.copy(); ny, nx = b.shape; I, J = np.mgrid[0:ny, 0:nx].astype(float)
    ds = h; L = max(length, 0.5)
    for _ in range(int(2.5 * L / ds)):
        up = ndimage.map_coordinates(W, [I - u[1] * ds / h, J - u[0] * ds / h], order=1, mode='constant')
        W = np.maximum(b, ndimage.gaussian_filter(up, 0.35) * math.exp(-ds / L))
    return np.clip(ndimage.zoom(W, (G.ny / ny, G.nx / nx), order=1)[:G.ny, :G.nx], 0, 1)

# ---------------- fields ----------------
def smooth_noise(G, rng, scale, oct=3):
    out = np.zeros((G.ny, G.nx)); a = 1.0; tot = 0
    for o in range(oct):
        c = max(2, int((G.x1 - G.x0) / (scale / 2 ** o)) + 3); r = max(2, int((G.y1 - G.y0) / (scale / 2 ** o)) + 3)
        n = rng.standard_normal((r, c)); z = ndimage.zoom(n, ((G.ny + 2) / r, (G.nx + 2) / c), order=3)[:G.ny, :G.nx]
        out += a * z; tot += a; a *= 0.5
    return out / tot

def plate_top(d, x, y):
    """a plate's top height: local sand + proud, tilted, minus its pits and dishes"""
    zt = d['base'] + d['proud'] + d['gx'] * (x - d['cx']) + d['gy'] * (y - d['cy'])
    for (px, py, r, dep) in d['pits']:
        q = np.clip(1 - ((x - px) ** 2 + (y - py) ** 2) / r ** 2, 0, 1); zt = zt - dep * q ** 1.5
    return zt

def flat_piece(r, L, dip, axis, bury):
    """plates.poly_block, turned at random about z, then dipped by dip deg so its end toward -axis (up-current) goes down, buried"""
    import plates as PL
    V, F = PL.poly_block(r, L, thick=r.uniform(0.45, 0.6), pexp=r.uniform(5.0, 6.0))   # r9 (critic r8: wedge shards): rounded bevelled cobbles
    a = r.uniform(0, 2 * math.pi); c, s = math.cos(a), math.sin(a); V = V @ np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]]).T
    ax = np.array([-axis[1], axis[0], 0.0]); ax /= np.linalg.norm(ax) + 1e-9; th = math.radians(dip)
    K = np.array([[0, -ax[2], ax[1]], [ax[2], 0, -ax[0]], [-ax[1], ax[0], 0]]); R = np.eye(3) + math.sin(th) * K + (1 - math.cos(th)) * K @ K
    V = V @ R.T
    V[:, 2] -= V[:, 2].min() + bury * np.ptp(V[:, 2])
    return V, F

def piece_colours(V, F, base_c, rc_med, r):
    """rock hue at half saturation, value within ~10 % of the rock median (= the plates); up-facing near the sand line dusted 35 % sand;
    sides 8 % darker (linear)"""
    import trimesh
    n = trimesh.Trimesh(V, F, process=False).vertex_normals
    c = np.asarray(base_c, float); l = float(np.dot(c, (0.2126, 0.7152, 0.0722))); c = l + 0.5 * (c - l)
    lm = float(np.dot(rc_med, (0.2126, 0.7152, 0.0722))); c = c * (lm * r.uniform(1.0, 1.1) / max(l, 1e-4))   # r8: never darker than the rock
    C = np.tile(c, (len(V), 1))
    side = np.abs(n[:, 2]) < 0.5; C[side] *= 0.97
    dust = (n[:, 2] > 0.5) & (V[:, 2] < 0.03); C[dust] = 0.65 * C[dust] + 0.35 * np.array(SAND0) ** 2.2
    return np.clip(C, 0, 1)

def frag_piece(r, L, base_c, rc_med, lean=False, axis=(1, 0), u=(0.7, -0.7), soft=False):
    """a broken limestone plate fragment L across: angular outline (4-7 fracture edges, aspect 1-1.6, 1-2 cm jag), thickness 0.18-0.3 L,
    flat top with a 6 mm bevel, flat base; dipped up-current (or leaning on the rock), 25-45 % buried (sand banks the rest). -> V, F, C (linear)"""
    n = r.randint(4, 7); ang = np.sort(np.array([r.uniform(0, 2 * math.pi) for _ in range(n)]))
    ang = np.sort(np.r_[ang, ang[:-1] + np.diff(ang) * 0.5 + np.array([r.gauss(0, 0.05) for _ in range(n - 1)])])   # a mid vertex per edge
    rad = np.array([r.uniform(0.75, 1.0) for _ in ang]) * L / 2
    rad[1::2] = 0.5 * (rad[:-1:2] + np.r_[rad[2::2], rad[0]][:len(rad[1::2])]) + np.array([r.gauss(0, 0.012) for _ in rad[1::2]])  # jag
    asp = r.uniform(1.0, 1.6); P2 = np.c_[np.cos(ang) * rad * asp ** 0.5, np.sin(ang) * rad / asp ** 0.5]
    th = r.uniform(0.32, 0.45) * L * (1.25 if soft else 1.0);   # r11 (critic r10: tiles/blades)
    bv = (min(0.02, 0.3 * th) if soft else min(0.006, 0.25 * th)); m = len(P2)
    c_ = P2.mean(0); inset = c_ + (P2 - c_) * (1 - bv / (L / 2))
    V = np.vstack([np.c_[P2, np.zeros(m)], np.c_[P2, np.full(m, th - bv)], np.c_[inset, np.full(m, th)], [[c_[0], c_[1], th], [c_[0], c_[1], 0]]])
    F = []
    for i in range(m):
        j = (i + 1) % m
        F += [[i, j, m + j], [i, m + j, m + i], [m + i, m + j, 2 * m + j], [m + i, 2 * m + j, 2 * m + i], [2 * m + i, 2 * m + j, 3 * m], [j, i, 3 * m + 1]]
    F = np.asarray(F)
    skin = (np.asarray(base_c, float) * 0.92 if soft else np.asarray(rc_med, float) * np.array((1.04, 1.0, 0.94))) * r.uniform(0.95, 1.08)   # r16: the rock's own purple-grey
    C = np.tile(skin, (len(V), 1)); C[:2 * m] = skin * 1.06                    # fracture sides a touch paler (fresh break)
    C[2 * m:] = 0.75 * C[2 * m:] + 0.25 * np.array(SAND0) ** 2.2               # sand-dusted top
    V[:, 2] -= th / 2
    if lean: dip, ax = r.uniform(20, 30), np.asarray(axis, float)
    else: dip, ax = r.uniform(8, 22), np.asarray(u, float)
    ax = np.array([-ax[1], ax[0], 0.0]); ax /= np.linalg.norm(ax) + 1e-9; t_ = math.radians(dip)
    K = np.array([[0, -ax[2], ax[1]], [ax[2], 0, -ax[0]], [-ax[1], ax[0], 0]]); R = np.eye(3) + math.sin(t_) * K + (1 - math.cos(t_)) * K @ K
    a = r.uniform(0, 2 * math.pi); Rz = np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]])
    V = V @ Rz.T @ R.T
    V[:, 2] -= V[:, 2].min() + r.uniform(0.4, 0.55) * np.ptp(V[:, 2])
    return V, F, np.clip(C, 0, 1)

def branch_piece(r, base_c, L=None):
    """a dead staghorn fragment lying on the bed: a tapered tube 8-20 cm, 1.2-2 cm thick (or L long, L/7 thick), one short fork, bone-grey, half buried"""
    import trimesh
    Ls = L or r.uniform(0.08, 0.2); d0 = (Ls / 7 if L else r.uniform(0.012, 0.02)); parts = []
    for k, (L_, a_, off) in enumerate([(Ls, 0.0, 0.0), (Ls * r.uniform(0.3, 0.5), r.choice((-1, 1)) * r.uniform(0.5, 0.9), r.uniform(0.3, 0.6))]):
        cyl = trimesh.creation.cone(radius=d0 / 2 * (1 if k == 0 else 0.7), height=L_ * 1.25, sections=7)
        V = np.asarray(cyl.vertices).copy(); V[:, 2] = np.minimum(V[:, 2], L_)          # truncated cone = broken tip
        V = V[:, [2, 1, 0]]; c, s = math.cos(a_), math.sin(a_); V = V @ np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]]).T
        V[:, 0] += off * Ls; parts.append((V, np.asarray(cyl.faces)))
    V = np.vstack([p[0] for p in parts]); F = np.vstack([parts[0][1], parts[1][1] + len(parts[0][0])])
    a = r.uniform(0, 2 * math.pi); V = V @ np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]]).T
    V[:, 2] -= 0.45 * d0
    col = np.clip((0.6 * np.asarray(base_c, float) + 0.4 * np.array((0.80, 0.77, 0.70)) ** 2.2) * r.uniform(0.75, 0.9), 0, 1)   # r12: aprons a step darker
    return V, F, np.tile(col, (len(V), 1))

def plate_lin(rcm):
    return np.clip(np.asarray(rcm, float) * 1.0 * np.array((0.95, 0.99, 1.03)), 0, 1)   # r16 (critic r15): 12-15 % darker and cooler than the sand

def desat(c, k):
    l = float(np.dot(c, (0.2126, 0.7152, 0.0722))); return l + k * (np.asarray(c) - l)

def soft_block(r, L, bury):
    """a rubble block in the boulders' own form: a rounded, lumpy ellipsoid L long (L, .8L, .55L), the share bury of its height below z 0"""
    import trimesh
    m = trimesh.creation.icosphere(subdivisions=2); V = np.asarray(m.vertices).copy(); F = np.asarray(m.faces).copy()
    disp = np.ones(len(V))
    for _ in range(3):
        k = np.array([r.gauss(0, 1) for _ in range(3)]); k /= np.linalg.norm(k); disp += 0.11 * np.cos(r.uniform(1.5, 3.0) * (V @ k) + r.uniform(0, 6.3))
    V = V * disp[:, None] * np.array([L / 2, 0.38 * L, 0.24 * L])
    V[:, 2] -= V[:, 2].min() + bury * np.ptp(V[:, 2])
    return V, F

def aniso_noise(G, rng, along, across, u):
    """noise streaked along u (along/across length scales, m), ~unit std"""
    a = G.X * u[0] + G.Y * u[1]; b = -G.X * u[1] + G.Y * u[0]; A0, B0 = a.min(), b.min()
    n = rng.standard_normal((int((a.max() - A0) / along) + 5, int((b.max() - B0) / across) + 5))
    return ndimage.map_coordinates(n, [(a - A0) / along + 1, (b - B0) / across + 1], order=3)

def sstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def build(man, pdir, out, res=0.05, bounds=None, seed=1, knolls='drop', log=print):
    t0 = time.time(); os.makedirs(out, exist_ok=True)
    kinds = man.get('rock_kinds', P['rock_kinds']); U = man.get('flow', [0.7, -0.7])
    items = man['items']
    is_knoll = lambda it: P['knoll_role'] in it.get('role', '')
    rock_items = [it for it in items if it['p'].startswith(tuple(kinds)) and 'skirt' not in it['p'].lower() and not (knolls == 'drop' and is_knoll(it))]
    colonies = [it for it in items if it.get('seat') == 'hard']
    if bounds is None:
        xs = [it['at'][0] for it in items]; ys = [it['at'][1] for it in items]
        bounds = (math.floor(min(xs)) - 6, math.floor(min(ys)) - 6, math.ceil(max(xs)) + 6, math.ceil(max(ys)) + 6)
    G = Grid(bounds, res); log(f'grid {G.nx}x{G.ny} at {res} m, bounds {bounds}')
    cache = {}; rocks = []; rock_cols = []
    for it in rock_items:
        if it['p'] not in cache: cache[it['p']] = load_glb(os.path.join(pdir, it['p'] + '.glb')) + (load_glb.colours,)
        V, F, Cc = cache[it['p']]; rocks.append((place(V, it), F)); rock_cols.append(Cc)
    top, base = raster_rock(G, rocks)
    roof = (top > 0.02) & (base >= 0.25)          # rock overhead only (an arch roof): the floor and the current run under it
    rock = foot = (top > 0.02) & (base < 0.25)    # rock that stands on the bed
    log(f'roof cells (floor runs under): {int(roof.sum())}')
    log(f'rock: {len(rocks)} pieces, footprint {rock.mean()*100:.1f} % ({time.time()-t0:.0f} s)')
    stand = (top > P['overtop']) & foot; stand = ndimage.binary_opening(stand, iterations=1)
    # rock height of the nearest rock (scales moats, aprons, wakes)
    d_rock, (ni, nj) = ndimage.distance_transform_edt(~rock, return_indices=True); d_rock = d_rock * res
    h_near = np.clip(top[ni, nj], 0, 3)
    vx_out = (G.X - G.X[ni, nj]); vy_out = (G.Y - G.Y[ni, nj]); vl = np.hypot(vx_out, vy_out) + 1e-6
    u = np.array(U, float) / np.hypot(*U)
    face_up = np.clip(-(vx_out * u[0] + vy_out * u[1]) / vl, 0, 1)        # 1 = this cell lies upstream of its nearest rock
    # current
    sp, vx, vy = potential_flow(G, stand, U, step=max(1, int(round(0.15 / res))))
    block = np.clip(top / 0.6, 0, 1) * stand
    W = wake(G, block.astype(float), U, P['wake_len'] * 1.0)
    # the gate: water funnels through an arch's opening (under its roof) and scours a lane through it and out both sides
    chan = np.zeros_like(top)
    lab, nlab = ndimage.label(roof)
    for k in range(1, nlab + 1):
        I, J = np.nonzero(lab == k)
        if len(I) < 40: continue
        pts = np.c_[G.xs[J], G.ys[I]]; c = pts.mean(0); w_, e_ = np.linalg.eigh(np.cov((pts - c).T))
        span = e_[:, 1]; thru = e_[:, 0]                                          # the roof runs along its span; water passes across it
        half = 0.5 * float(np.ptp((pts - c) @ span)) * 0.8
        a_ = (G.X - c[0]) * span[0] + (G.Y - c[1]) * span[1]; b_ = (G.X - c[0]) * thru[0] + (G.Y - c[1]) * thru[1]
        chan = np.maximum(chan, sstep(half, half * 0.6, np.abs(a_)) * sstep(P['gate_len'], P['gate_len'] * 0.4, np.abs(b_)))
    chan = ndimage.gaussian_filter(chan, 0.3 / res) * (~foot)
    hs = P['horseshoe'] * np.clip(h_near / 0.8, 0.3, 1.5) * face_up * np.exp(-d_rock / (0.25 + 0.35 * np.clip(h_near, 0, 2)))
    tau = sp ** 2 * (1 - 0.85 * W) + hs + P['gate_tau'] * chan
    tau = ndimage.gaussian_filter(tau, 0.15 / res)
    log(f'current: speed p5/p50/p95 {np.percentile(sp[~stand],[5,50,95]).round(2)}, tau p95 {np.percentile(tau[~rock],95):.2f} ({time.time()-t0:.0f} s)')
    rng = np.random.default_rng(seed)
    # L0 pavement
    envr = sstep(0.5, 2.5, d_rock)
    for it in rock_items:
        if any(r_ in it.get('role', '') for r_ in P['hero_roles']):
            envr = envr * sstep(P['hero_calm'] * 0.6, P['hero_calm'], np.hypot(G.X - it['at'][0], G.Y - it['at'][1]))
    zp = -P['pave_d'] + P['pave_relief'] * smooth_noise(G, rng, 4.0, 3) / 0.6 + P['plat_swale'] * smooth_noise(G, rng, 9.0, 2) / 0.6 * envr
    pits = smooth_noise(G, rng, 0.5, 2); zp -= P['pit_d'] * np.clip((pits - 0.55) / 0.4, 0, 1)
    # old hard ground under colonies that root on the open floor (no rock under the root): a limestone slab of the platform, 1.2-2 m
    # across, its top a few cm proud of the sand, rounded edges, sand drifted over its lee side (critic r1: colonies must read rooted)
    hills = []
    for it in colonies:
        x, y = it['at'][:2]
        if G.sample(top, x, y)[0] > 0.05: continue
        hills.append((x, y))
    warp = smooth_noise(G, rng, 1.6, 2)   # r2b: broad outline (0.8 m warp read as jagged facets)
    if P['plates']:
        # r8 (critic r7: plates all one size): colonies within 2.5 m share one plate, larger with their number; one big sheet runs from the
        # focal stack's foot to the nearest group (the key foreground)
        # r11b (lead, layout v0.4.20 pair: a 0.5 m colony move split one plate into 4-6 = 'crazy paving'): single-linkage groups by
        # union-find (the old first-match loop never merged two groups a later colony bridged), link 3.0 m
        par = list(range(len(hills)))
        def fnd(i):
            while par[i] != i: par[i] = par[par[i]]; i = par[i]
            return i
        for i_ in range(len(hills)):
            for j_ in range(i_):
                if math.hypot(hills[i_][0] - hills[j_][0], hills[i_][1] - hills[j_][1]) < P['plate_link']: par[fnd(i_)] = fnd(j_)
        gd = {}
        for i_, h_ in enumerate(hills): gd.setdefault(fnd(i_), []).append(h_)
        grp = list(gd.values())
        seeds = []
        for g_ in grp:
            sg = P['slab_sigma'] * (1 + 0.25 * (len(g_) - 1) ** 0.5)
            seeds += [(x + u[0] * d_, y + u[1] * d_, sg * (1.0 if k == 0 else 0.8)) for (x, y) in g_ for k, d_ in enumerate(P['plate_down'])]
        for it in rock_items:
            if 'focal bommie' not in it.get('role', '') or not grp: continue
            gc_ = min((np.mean(g_, 0) for g_ in grp), key=lambda c: math.hypot(c[0] - it['at'][0], c[1] - it['at'][1]))
            dx_, dy_ = gc_[0] - it['at'][0], gc_[1] - it['at'][1]; dl_ = math.hypot(dx_, dy_)
            if dl_ < 6: seeds += [(it['at'][0] + dx_ * f_, it['at'][1] + dy_ * f_, 0.6) for f_ in np.linspace(1.0 / max(dl_, 1), 1.0, max(2, int(dl_ / 0.7)))]
    else:
        seeds = [(x, y, P['slab_sigma']) for (x, y) in hills]
    seeds += [(it['at'][0], it['at'][1], P['hero_sigma']) for it in rock_items if any(r_ in it.get('role', '') for r_ in P['hero_roles'])]
    cams = dict(man.get('cams', {})); cams.update(man.get('cams_v8', {}))
    hc, hd, hsg = P['hero_front']
    if hc in cams:
        for it in rock_items:
            if 'focal bommie' not in it.get('role', ''): continue
            dx_, dy_ = cams[hc]['at'][0] - it['at'][0], cams[hc]['at'][1] - it['at'][1]; dl_ = math.hypot(dx_, dy_) or 1
            seeds += [(it['at'][0] + dx_ / dl_ * d_, it['at'][1] + dy_ / dl_ * d_, hsg) for d_ in hd]
    gmb = P['slab_gate'] * chan
    for (x, y, sg) in seeds: gmb = gmb + np.exp(-((G.X - x) ** 2 + (G.Y - y) ** 2) / sg ** 2)
    gw = gmb * (1 + 0.25 * warp / 0.6) + 0.07 * smooth_noise(G, rng, 0.4, 2) / 0.6      # r4: a broken outline
    gy_m, gx_m = np.gradient(ndimage.gaussian_filter(gw, 0.1 / res), res); gl_ = np.hypot(gx_m, gy_m) + 1e-6
    upf = np.clip((gx_m * u[0] + gy_m * u[1]) / gl_, 0, 1); leef = np.clip(-(gx_m * u[0] + gy_m * u[1]) / gl_, 0, 1)
    th0, th1 = P['slab_thr']
    slab = sstep(th0, th0 + (th1 - th0) * (1 - 0.5 * upf), gw)   # r5: softer step (critic r4)   # the up-current edge a scoured step (lip), the lee a ramp
    sl_lab, nslab = ndimage.label(slab > 0.05); sl_area = np.bincount(sl_lab.ravel()) * res * res
    small = np.isin(sl_lab, np.nonzero(sl_area < 1.5)[0]) & (sl_lab > 0); slab = np.where(small, 0, slab)   # no slivers (other roofs' lanes)
    nslab = int((sl_area[1:] >= 1.5).sum())
    # r4 (reef life: on 0.3.0 three seat-hard items stood partly on soft sand; the check tested only the item centre): every seat-hard
    # item's FOOTPRINT (its lowest 12 cm, rasterised) that is not on rock gets slab under it plus 0.25 m, bare (no lap, feather, cracks)
    feet = []; need = np.zeros(zp.shape, bool)
    for it in colonies:
        f_ = os.path.join(pdir, it['p'] + '.glb')
        if not os.path.exists(f_): f_ = os.path.join(os.path.dirname(os.path.normpath(pdir)), it['p'] + '.glb')
        try: Vc, _ = load_glb(f_)
        except Exception: log(f'footprint: no mesh for {it["p"]}'); continue
        Vc = place(Vc, it); Bv = Vc[Vc[:, 2] < Vc[:, 2].min() + 0.12]
        ci, cj = G.ij(Bv[:, 0], Bv[:, 1]); ci = np.round(ci).astype(int); cj = np.round(cj).astype(int)
        okc = (ci >= 0) & (ci < G.ny) & (cj >= 0) & (cj < G.nx); m_ = np.zeros(zp.shape, bool); m_[ci[okc], cj[okc]] = True
        m_ = ndimage.binary_fill_holes(ndimage.binary_closing(m_, iterations=2)); feet.append((it['p'], it['at'][:2], np.nonzero(m_)))
        need |= m_ & ~rock
    need_core = ndimage.binary_dilation(need, iterations=max(1, int(0.12 / res)))
    need_d = ndimage.binary_dilation(need, iterations=int(0.25 / res))
    slab = np.maximum(slab, np.clip(ndimage.gaussian_filter(need_d.astype(float), 0.08 / res) * 2, 0, 1))
    # pavement can't sit under a rock's own base (the rock rests on it): keep it at least 3 cm over the base near feet
    near = d_rock < 0.6
    floor_min = np.where(foot, base + 0.03, -9); floor_min = ndimage.grey_dilation(floor_min, size=int(0.3 / res) | 1)
    zp = np.maximum(zp, np.where(near, floor_min - 0.05, -9))
    # sand veneer
    keep = 1 - sstep(P['tau_dep'], P['tau_strip'], tau * (1 + P['scour_warp'] * smooth_noise(G, rng, 0.9, 2) / 0.6))   # 1 deposit .. 0 stripped; warped: irregular hollows (r3)
    zps = ndimage.gaussian_filter(zp, P['fill_scale'] / res)
    t = np.clip(P['pave_d'] * keep + (zps - zp), 0, None)  # the veneer levels toward a smooth bed: hollows fill first, platform crests break through
    t *= 1 + P['swale'] / P['pave_d'] * smooth_noise(G, rng, 7.0, 2) * keep
    t += P['tail_h'] * W * (1 - sstep(0.4, 1.0, tau)) * (~rock)
    bury = np.clip(P['bury'] * h_near, 0.06, 0.22)   # r11: a 5-10 cm fillet up every rock    # r3: rock bases sit 5-10 % deep in a sand skirt (the up-current foot half that: scoured)
    d_lob = d_rock * np.clip(1 + 0.35 * smooth_noise(G, rng, 0.5, 2) / 0.6, 0.4, 1.8)   # r7: the foot bank's edge in 0.5 m lobes (r3's was knife-straight)
    t += ndimage.gaussian_filter(bury * np.exp(-d_lob / P['bury_r']) * (1 - 0.5 * face_up) * (~rock), 0.3 / res)   # blurred: face_up jumps where the nearest rock changes (r2 creases)
    # r8: round 3's dune: its slab metaball (seeds at the colonies, sigma .95; hero 1.3; thresholds .55-.72) as a sand swell at 60 % height,
    # its edge in 0.5 m lobes, softened 0.3 m
    g3 = np.zeros_like(t)
    for (x, y) in hills: g3 += np.exp(-((G.X - x) ** 2 + (G.Y - y) ** 2) / 0.95 ** 2)
    for it in rock_items:
        if any(r_ in it.get('role', '') for r_ in P['hero_roles']): g3 += np.exp(-((G.X - it['at'][0]) ** 2 + (G.Y - it['at'][1]) ** 2) / 1.3 ** 2)
    g3 = g3 + chan
    dune = sstep(0.4, 0.8, g3 * (1 + 0.25 * warp / 0.6) + 0.12 * smooth_noise(G, rng, 0.5, 2) / 0.6)
    dune = ndimage.gaussian_filter(dune * (~rock), 0.3 / res)
    t = np.clip(t + P['dune_h'] * dune, 0, None)
    t = np.clip(t + P['open_swell'] * smooth_noise(G, rng, 6.0, 2) / 0.6 * sstep(0.5, 1.5, d_rock) * (1 - 0.5 * dune), 0, None)   # r10 (critic r9: flat table): 10-30 cm swells in open sand
    # r11 (measured: 33-40 cm of long-wave relief p5-p95 reads as flat, slopes ~2 deg = ~3 % shading under the high sun): relief reads by
    # SLOPE, so open sand gets megaripples (real lagoon bedforms): crests across the current every ~2.2 m, sinuous, 8-10 cm high, a gentle
    # stoss side and a steep lee slip face (~20 deg over ~25 cm), fading near rock, on the dune and under grass
    ph = (G.X * u[0] + G.Y * u[1]) / P['mega_l'] + 0.35 * smooth_noise(G, rng, 3.0, 2) / 0.6 + 0.15 * smooth_noise(G, rng, 1.2, 2) / 0.6
    fr_ = ph - np.floor(ph); prof_ = np.where(fr_ < 0.88, fr_ / 0.88, (1 - fr_) / 0.12)          # stoss 88 %, lee 12 % of the wavelength
    prof_ = ndimage.gaussian_filter(prof_, 0.06 / res)
    amp_ = P['mega_h'] * (0.7 + 0.3 * smooth_noise(G, rng, 4.0, 2) / 0.6) * sstep(0.8, 2.0, d_rock) * (1 - dune) * sstep(0.03, 0.08, t)
    t = np.clip(t + amp_ * (prof_ - 0.5), 0, None)
    z0 = ndimage.gaussian_filter(zp + t, 0.6 / res)
    slab_keep = slab; slab = np.zeros_like(slab) if P['plates'] else slab   # r7: plates are geometry, the heightfield slab is off
    sh = P['slab_h'] * (1 + 0.3 * smooth_noise(G, rng, 1.2, 2) / 0.6)
    zp = np.where(slab > 0, np.maximum(zp, z0 - 0.06 + (sh + 0.06) * slab), zp)   # the slab: platform rock up through the veneer
    lap = np.clip(z0 + P['slab_lap'] * (smooth_noise(G, rng, 0.35, 2) / 0.6) - zp, 0, None)   # sand laps its rising edge up to the surrounding level
    sw = sstep(0.0, 0.3, slab); t = t * (1 - sw) + np.minimum(t, lap) * sw
    # r4 (critic r3: pavement read as a tinted dune): cracks (Voronoi borders) and pothole basins in each slab, holding pale sand, and sand
    # feathered over the lee edge in streaks; nothing within 0.35 m of a colony root (it must stay on rock)
    lab2, n2 = ndimage.label((slab > 0.5) & ~rock); crk = np.zeros_like(zp); pot = np.zeros_like(zp); crr = random.Random(seed + 31)
    for k in range(1, n2 + 1):
        I, J = np.nonzero(lab2 == k)
        if len(I) * res * res < 1.5: continue
        sel = [crr.randrange(len(I)) for _ in range(P['cracks'])]
        S = np.c_[G.xs[J[sel]], G.ys[I[sel]]]
        i0, i1, j0, j1 = I.min(), I.max() + 1, J.min(), J.max() + 1
        Xs, Ys = G.X[i0:i1, j0:j1], G.Y[i0:i1, j0:j1]
        D = np.sort(np.stack([np.hypot(Xs - a, Ys - b) for a, b in S]), 0)
        if len(S) > 1: crk[i0:i1, j0:j1] = np.maximum(crk[i0:i1, j0:j1], (1 - sstep(0.06, 0.3, D[1] - D[0])) * (lab2[i0:i1, j0:j1] == k))
        for _ in range(crr.randint(*P['potholes'])):
            q = crr.randrange(len(I)); r0 = crr.uniform(0.2, 0.35)
            pot[i0:i1, j0:j1] = np.maximum(pot[i0:i1, j0:j1], sstep(r0, r0 * 0.4, np.hypot(Xs - G.xs[J[q]], Ys - G.ys[I[q]])) * (lab2[i0:i1, j0:j1] == k))
    keep_root = np.ones_like(zp)
    for (x, y) in hills: keep_root *= sstep(0.25, 0.4, np.hypot(G.X - x, G.Y - y))
    crk *= keep_root * sstep(0.6, 0.9, slab) * ~need_d; pot *= keep_root * sstep(0.6, 0.9, slab) * ~need_d
    dep = np.maximum(0.04 * crk, 0.06 * pot); zp = zp - dep
    t = np.maximum(t, np.clip(dep - 0.012, 0, None))                                    # pale sand fills them to 1 cm under the slab top
    fth = P['feather'] * leef * (1 - sstep(th0, th0 + 0.35, gw)) * np.clip(0.5 + 0.6 * aniso_noise(G, rng, 0.8, 0.12, u), 0, 1.2)
    t = t + fth * sstep(0.0, 0.2, slab)
    t = np.where(need_core, 0.0, t)                                                    # bare rock under every seat-hard footprint
    slab = slab_keep; hill = slab
    # outside the slabs a stripped hollow keeps a thin coarse lag (r2: bluish pavement discs in the player hollows): pavement = slabs only
    lag = (1 - sstep(0.01, 0.03, t)) * (slab < 0.05)
    t = np.where(slab < 0.05, np.maximum(t, 0.03), t)
    z = ndimage.gaussian_filter(zp + t, 0.08 / res)   # no grid-scale creases (slab rims, veneer edges); 8 cm, under the rubble's size
    zone = ndimage.gaussian_filter((slab > 0.02).astype(float), 0.1 / res)                 # r4: the slab keeps its lip and cracks (2.5 cm)
    z = z * (1 - zone) + ndimage.gaussian_filter(zp + t, 0.025 / res) * zone
    plate_m = np.zeros(z.shape, bool); plan_m = plate_m.copy(); zt_field = np.full(z.shape, np.nan); zt_flat = zt_field.copy(); plates_meta = []
    if P['plates']:
        import shapely
        from shapely.geometry import Polygon
        from shapely.ops import unary_union
        from skimage import measure
        import plates as PL
        prr_ = random.Random(seed + 61)
        cam_xy = [c['at'][:2] for c in cams.values() if 'at' in c]
        nd = ndimage.binary_dilation(need, iterations=2)
        ko = []
        for c_ in measure.find_contours(np.pad(nd.astype(float), 1), 0.5):
            if len(c_) >= 4: ko.append(Polygon(np.c_[G.x0 + (c_[:, 1] - 1) * res, G.y0 + (c_[:, 0] - 1) * res]).buffer(0))
        keep_out = unary_union(ko).buffer(0.08) if ko else None
        cd_ = np.min([np.hypot(G.X - c[0], G.Y - c[1]) for c in cam_xy], 0) if cam_xy else np.full(z.shape, 99.0)
        scour_ = ndimage.binary_closing(tau > np.percentile(tau[~rock], 65), iterations=6)
        plan_polys, plist = PL.plan_plates(G, (((slab > 0.35) & (scour_ | (chan > 0.3))) | need_d | ((d_rock < 0.6) & scour_ & ((slab > 0.05) | (cd_ < 6)))) & ~rock, prr_, keep_out, plate=(99, 99))   # r12 (critic r11): half the area, exposed only where the current scours   # r11: one continuous plate per outline (no crack lines), run under the stacks/boulders the cameras see
        def raster(geom):
            m_ = np.zeros(z.shape, bool)
            for g in getattr(geom, 'geoms', [geom]):
                x0_, y0_, x1_, y1_ = g.bounds; i0, j0 = [max(0, int(v)) for v in G.ij(x0_, y0_)]; i1, j1 = [int(v) + 2 for v in G.ij(x1_, y1_)]
                m_[i0:i1, j0:j1] |= shapely.contains_xy(g, G.X[i0:i1, j0:j1], G.Y[i0:i1, j0:j1])
            return m_
        plan_m = raster(unary_union(plan_polys)) if plan_polys else plan_m
        for pg in plist:
            pm_ = raster(pg)
            if not pm_.any(): continue
            c_ = pg.centroid; a_ = prr_.uniform(0, 2 * math.pi); tl = math.tan(math.radians(prr_.uniform(0, 2)))
            d = dict(cx=c_.x, cy=c_.y, base=float(np.median(z0[pm_])), proud=prr_.choice((0.02, 0.03, 0.045, 0.06)), gx=tl * math.cos(a_), gy=tl * math.sin(a_), pits=[])
            inner = pg.buffer(-0.12)
            if not inner.is_empty:
                x0_, y0_, x1_, y1_ = inner.bounds
                def spot():
                    for _ in range(30):
                        x_, y_ = prr_.uniform(x0_, x1_), prr_.uniform(y0_, y1_)
                        if inner.contains(shapely.Point(x_, y_)) and not (keep_out is not None and keep_out.contains(shapely.Point(x_, y_))): return x_, y_
                    return None
                for _ in range(int(pg.area * 4)):          # bioerosion pits 8-20 cm, 1.2 cm (rock), ~10 % of the top
                    sp_ = spot()
                    if sp_: d['pits'].append((sp_[0], sp_[1], prr_.uniform(0.04, 0.10), 0.012))
                for _ in range(prr_.randint(1, 3) if pg.area > 1.0 else 0):   # r12: a few solution pits 10-18 cm, 2.5 cm, rock floor (not sand)
                    sp_ = spot()
                    if sp_: d['pits'].append((sp_[0], sp_[1], prr_.uniform(0.10, 0.18), 0.025))
                for _ in range(0):   # r8: no dishes (critic r7: the pale round discs were the worst item)   # dishes 15-40 cm, 3 cm: sand pools show through
                    sp_ = spot()
                    if sp_: d['pits'].append((sp_[0], sp_[1], prr_.uniform(0.075, 0.2), 0.03))
            plates_meta.append((pg, d)); plate_m |= pm_; zt_field[pm_] = plate_top(d, G.X[pm_], G.Y[pm_]); zt_flat[pm_] = plate_top(dict(d, pits=[]), G.X[pm_], G.Y[pm_])
        if plate_m.any():
            _, (pi_, pj_) = ndimage.distance_transform_edt(~plate_m, return_indices=True); ztn = zt_flat[pi_, pj_]
            d_out = ndimage.distance_transform_edt(~plan_m) * res; d_in = ndimage.distance_transform_edt(plan_m) * res
            pg_ = ndimage.gaussian_filter(plan_m.astype(float), 0.15 / res); gyp, gxp = np.gradient(pg_, res); glp = np.hypot(gxp, gyp) + 1e-6
            upf_p = np.clip((gxp * u[0] + gyp * u[1]) / glp, 0, 1); lee_p = np.clip(-(gxp * u[0] + gyp * u[1]) / glp, 0, 1)
            tw = (1 - sstep(0.25, 0.55, upf_p + 0.35 * smooth_noise(G, rng, 0.6, 2) / 0.6)) * ~need_d   # r12 (critic r11): ~2/3 of each rim under drift, the up-current third bare     # r9 (critic r8): sand feathered over the UP-current rim (it banks against the step)
            reach_t = 0.15 + 0.25 * np.clip(0.5 + smooth_noise(G, rng, 0.3, 2) / 0.6, 0, 1)   # r8: sand feathers 15-40 cm over the rim
            z_in = np.maximum(np.where(plate_m, ztn - 0.015, ztn - 0.012),   # r10 (critic r9: dark gaps): joints filled to 1.2 cm
                               ztn + 0.012 - 0.07 * np.clip(d_in / reach_t, 0, 1) - (1 - tw) * 0.3)
            z_out = np.maximum(z, ztn + 0.005 - 0.045 * sstep(0.0, 0.35, d_out) - (1 - tw) * 0.3)
            near = d_out < 0.5
            z = np.where(plan_m, z_in, np.where(near, z_out, z))
            zz = ndimage.gaussian_filter(z, 0.02 / res); z = np.where(d_out < 0.6, zz, z)
        log(f'plates: {len(plates_meta)} from {len(plan_polys)} outlines, {plate_m.mean()*100:.1f} % of the grid')
    R13 = np.zeros_like(z)
    if P['v13']:
        # 0.13 (Fable method r13, R4 after three splits): bedrock B + current-driven sand veneer; exposure = where the veneer runs out
        import veneer as VN
        rl_, _ = ndimage.label(rock); req_ = np.sqrt(np.bincount(rl_.ravel()) * res * res / math.pi); req_[0] = 0
        cam_xy13 = [c['at'][:2] for c in cams.values() if 'at' in c]
        near13 = np.min([np.hypot(G.X - c[0], G.Y - c[1]) for c in cam_xy13], 0) < 6.0
        vrng = np.random.default_rng(seed + 91)
        r_eqn13 = req_[rl_[ni, nj]]
        # r16 (critic r15): a SCOURED LANE from the gate past the free corals (the pavement's place): sand level lowered 15 cm along a
        # chain gate -> nearest free colony -> next ..., 0.7-1.1 m half-width, lazy edges
        lane16 = np.zeros_like(z)
        if (chan > 0.5).any() and hills:
            lc16, nc16 = ndimage.label(chan > 0.5); hm16 = np.mean(hills, 0)
            cs16 = [np.array([G.X[lc16 == k].mean(), G.Y[lc16 == k].mean()]) for k in range(1, nc16 + 1)]
            gc16 = min(cs16, key=lambda c: np.hypot(*(c - hm16)))   # the gate the free corals lie beside
            pts16 = [gc16]; left = [np.array(h_) for h_ in hills]
            while left:
                k_ = int(np.argmin([np.hypot(*(h_ - pts16[-1])) for h_ in left]))
                if np.hypot(*(left[k_] - pts16[-1])) > 6.0: break
                pts16.append(left.pop(k_))
            dl16 = np.full(z.shape, 99.0)
            for a16, b16 in zip(pts16[:-1], pts16[1:]):
                ab = b16 - a16; L16 = np.hypot(*ab) + 1e-9; tt = np.clip(((G.X - a16[0]) * ab[0] + (G.Y - a16[1]) * ab[1]) / L16 ** 2, 0, 1)
                dl16 = np.minimum(dl16, np.hypot(G.X - (a16[0] + tt * ab[0]), G.Y - (a16[1] + tt * ab[1])))
            hw16 = 0.9 + 0.2 * smooth_noise(G, rng, 2.5, 2) / 0.6
            lane16 = -0.15 * (1 - sstep(hw16 * 0.7, hw16 * 1.3, dl16)) * (~rock)
            log(f'v16 lane: {len(pts16) - 1} legs from the gate at {gc16.round(2)}; hills {[tuple(np.round(h_, 1)) for h_ in hills]}')
        B13, R13, D13, env13 = VN.bedrock(G, rock, d_rock, r_eqn13, W, hills, U, vrng, cam_xy13)
        # r15 (critic r14: drifts ring every rock evenly; faceted crests): the drift is shaped in the SAND LEVEL, smoothly and in one
        # direction: an up-current scour bowl (to -12 cm, ~.4 m) and a lee tail 1-2 rock lengths long rising ~12 cm up the rock.
        # ROOT of the facets (r14): the hard cap min(t, cap) made the sand surface B + cap = a copy of the bedrock's bench risers
        # (zigzag steps) with a seam at the cap line -> no cap; the sand surface is smoothed (8 cm) wherever it is sand.
        lee13 = np.clip(((G.X - G.X[ni, nj]) * u[0] + (G.Y - G.Y[ni, nj]) * u[1]) / (d_rock + 1e-6), 0, 1)   # 1 = down-current of its rock
        Lr = np.clip(2.0 * r_eqn13, 0.6, 2.5)
        moat13 = lane16 + (-0.12 * face_up * np.exp(-d_rock / 0.4) + 0.12 * lee13 * np.clip(1 - d_rock / Lr, 0, 1) ** 1.5 - 0.06 * np.exp(-d_rock / 2.0) * (1 - lee13)) * (~rock)
        t13, L0_, sh_ = VN.solve(B13, tau, W, vx, vy, res, near13, rock, target=P['v13_exposed'], extra=ndimage.gaussian_filter(moat13, 0.1 / res), b=0.0, log=log)
        zs13 = ndimage.gaussian_filter(B13 + t13, 0.08 / res); t13 = np.where(t13 > 0.02, np.clip(zs13 - B13, 0, None), t13)
        # bare under every seat-hard footprint (R16): the film is swept off over 0.3 m (a feathered scour round the colony, not a pit)
        t13 = t13 * (1 - np.clip(ndimage.gaussian_filter(need_core.astype(float), 0.12 / res) * 2, 0, 1))
        t13 = np.where(need_core, 0.0, t13)
        ring_ = (d_rock > 0.3) & (d_rock < 1.5) & near13
        sh13 = float(np.median((B13 + t13)[ring_]) - np.median(z[ring_]))               # the rocks were seated on the old floor: keep its level
        B13 = B13 - sh13; R13 = R13
        zp = B13; t = t13; z = B13 + t13
        log(f'v13 veneer t p50/p90/p99 near cams: {np.percentile(t13[near13 & ~rock], [50, 90, 99]).round(3)}, level shift {sh13:.3f}')
        slab = np.zeros_like(z); hill = slab; lag = np.zeros_like(z); plate_m[:] = False; plan_m[:] = False; plates_meta = []
        # r14 (critic r13: the pavement was buried -> one material): the exposure the process left becomes raised limestone PLATES with
        # body (3-8 cm, undercut down-current, sand feathered over the up-current edge), fewer larger lobes, every free colony on one
        import plates as PL, shapely
        from shapely.geometry import Polygon
        from shapely.ops import unary_union
        from skimage import measure
        near8 = np.min([np.hypot(G.X - c[0], G.Y - c[1]) for c in cam_xy13], 0) < 9.0
        ex13 = ((t13 < 0.012) & ~rock & (R13 < 0.03) & near8) | need_d   # plates only where a camera sees them (rest stays bedrock)
        ex13 = ndimage.binary_opening(ndimage.binary_closing(ex13, iterations=int(0.25 / res)), iterations=int(0.12 / res)) | need_d
        lab13, n13 = ndimage.label(ex13); ar13 = np.bincount(lab13.ravel()) * res * res
        ex13 = np.isin(lab13, np.nonzero(ar13 >= 0.5)[0]) & (lab13 > 0) | need_d
        prr_ = random.Random(seed + 61)
        nd = ndimage.binary_dilation(need, iterations=2); ko = []
        for c_ in measure.find_contours(np.pad(nd.astype(float), 1), 0.5):
            if len(c_) >= 4: ko.append(Polygon(np.c_[G.x0 + (c_[:, 1] - 1) * res, G.y0 + (c_[:, 0] - 1) * res]).buffer(0))
        keep_out = unary_union(ko).buffer(0.15) if ko else None
        plan_polys, plist = PL.plan_plates(G, ex13, prr_, keep_out, plate=(1.8, 2.6), crack=(0.03, 0.05))   # r15: 2-3 sand-filled cracks per big sheet
        def raster13(g):
            m_ = np.zeros(z.shape, bool)
            for g_ in getattr(g, 'geoms', [g]):
                x0_, y0_, x1_, y1_ = g_.bounds; i0, j0 = [max(0, int(v)) for v in G.ij(x0_, y0_)]; i1, j1 = [int(v) + 2 for v in G.ij(x1_, y1_)]
                m_[i0:i1, j0:j1] |= shapely.contains_xy(g_, G.X[i0:i1, j0:j1], G.Y[i0:i1, j0:j1])
            return m_
        for pg in plist:
            pm_ = raster13(pg)
            if not pm_.any(): continue
            c_ = pg.centroid; a_ = prr_.uniform(0, 2 * math.pi); tl = math.tan(math.radians(prr_.uniform(0, 1.5)))
            # r15 (critic r14: raised plates = pads with their own shadow): SUNK stone, its top flush with the surrounding sand or 0-2.5 cm
            # below it, a thin broken lip that the sand laps over
            ring13 = ndimage.binary_dilation(pm_, iterations=int(0.25 / res)) & ~pm_ & ~rock
            sand_lv = float(np.median((B13 + t13)[ring13])) if ring13.any() else float(np.median(B13[pm_]))
            d = dict(cx=c_.x, cy=c_.y, base=sand_lv, proud=prr_.uniform(0.03, 0.06), gx=tl * math.cos(a_), gy=tl * math.sin(a_), pits=[], lip=0.25)   # r16 (critic r15: 0.15's sunk stone = a stain): 3-6 cm body with a stepped lip
            plates_meta.append((pg, d)); plate_m |= pm_; zt_field[pm_] = plate_top(d, G.X[pm_], G.Y[pm_]); zt_flat[pm_] = zt_field[pm_]
        plan_m = plate_m.copy()
        if plate_m.any():
            _, (pi_, pj_) = ndimage.distance_transform_edt(~plate_m, return_indices=True); ztn = zt_flat[pi_, pj_]
            d_out = ndimage.distance_transform_edt(~plate_m) * res
            pg_ = ndimage.gaussian_filter(plate_m.astype(float), 0.15 / res); gyp, gxp = np.gradient(pg_, res); glp = np.hypot(gxp, gyp) + 1e-6
            upf_p = np.clip((gxp * u[0] + gyp * u[1]) / glp, 0, 1)
            d_in = ndimage.distance_transform_edt(plate_m) * res
            plan13 = raster13(unary_union(plan_polys)) if plan_polys else plate_m
            lee_p16 = np.clip(-(gxp * u[0] + gyp * u[1]) / glp, 0, 1)
            lapm = (lee_p16 > 0.35) & (np.clip(0.5 + smooth_noise(G, rng, 0.35, 2) / 0.6, 0, 1) > 0.3) & ~need_d   # r16: sand laps on the LEE side only
            reach13 = 0.2 + 0.25 * np.clip(0.5 + smooth_noise(G, rng, 0.5, 2) / 0.6, 0, 1)
            sand_out = np.where(lee_p16 > 0.35, np.maximum(z, ztn + 0.004 - 0.07 * np.clip(d_out / reach13, 0, 1)),
                                np.minimum(z, ztn - 0.035 - 0.02 * (1 - np.clip(d_out / 0.25, 0, 1))))       # lee: drift up to the lip; up-current: scoured, the riser shows
            sand_in = ztn + 0.006 - 0.05 * np.clip(d_in / 0.15, 0, 1)                                       # and laps over it inside (5-15 cm)
            crack13 = plan13 & ~plate_m
            z = np.where(plate_m, np.where(lapm, np.maximum(ztn - 0.015, sand_in), ztn - 0.015),
                         np.where(crack13, ztn - 0.008, np.where((d_out < 0.5) & ~need_core, sand_out, z)))  # cracks filled with sand
            t = np.clip(z - B13, 0, None)
            z = np.where(need_core & ~plate_m, B13, z); t = np.where(need_core, 0.0, t)   # footprints stay bare (R16)
        log(f'v13 plates: {len(plates_meta)} from {len(plan_polys)} outlines, {plate_m.mean()*100:.2f} % of the grid')
        v13_checks = VN.checks(G, t13, B13, R13, rock, d_rock, U, near13, hills)
        log(f'v13 checks: {v13_checks}')
    # ghost-shrimp mounds + pits on calm deep open sand
    gzy, gzx = np.gradient(ndimage.gaussian_filter(z, 0.2 / res), res)
    calm = (tau < 0.95) & (t > 0.08) & (d_rock > 1.5) & (np.hypot(gzx, gzy) < 0.05) & ((ndimage.distance_transform_edt(~plan_m) * res > 1.0) if plan_m.any() else True) & ((t > 0.12) if P['v13'] else True)   # r12b (critics r11: pale sand ovals + scalloped pits ON the plates = these mounds poking through)
    cand = np.argwhere(calm[::10, ::10]) * 10; rr = random.Random(seed)
    rr.shuffle(cand_l := cand.tolist()); M = []
    for (i, j) in cand_l:
        x, y = G.xs[j], G.ys[i]
        if any(math.hypot(x - a, y - b) < 2.2 for a, b, *_ in M): continue
        M.append((x, y, rr.uniform(0.35, 0.8), rr.uniform(0.05, 0.14), rr.uniform(0.25, 0.45)))
        if len(M) >= P['mounds']: break
    mound = np.zeros_like(z)
    for (mx, my, r0, hh, cr) in M:
        sl = (slice(max(0, int((my - r0 - G.y0) / res) - 1), int((my + r0 - G.y0) / res) + 2), slice(max(0, int((mx - r0 - G.x0) / res) - 1), int((mx + r0 - G.x0) / res) + 2))
        d = np.hypot(G.X[sl] - mx, G.Y[sl] - my) / r0
        mound[sl] += hh * np.clip(1 - d, 0, 1) ** 1.6 - hh * cr * np.exp(-(d / 0.16) ** 2)
    z = z + mound * sstep(0.05, 0.1, t) * ((ndimage.distance_transform_edt(~plan_m) * res > 0.6) if plan_m.any() else 1.0)
    t = t + mound * sstep(0.05, 0.1, t) if P['v13'] else t
    log(f'layers: pavement + veneer, {nslab} slabs from {len(hills)} free colonies, {len(M)} mounds ({time.time()-t0:.0f} s)')
    # L1 rubble as aprons (critic r1: no loose scatter): each break drops a CLUSTER of 5-9 pieces in three sizes (head, fist, knuckle),
    # the biggest against the rock, which settles as one along the current and slope (rubble_rule v11 settle law) and is kept only
    # within apron_max of rock (a colony's own cluster within 0.8 m of it). Breaks come mostly from the down-current feet.
    from scipy.spatial import cKDTree
    RV = np.vstack([v for v, f in rocks]); RC = np.vstack(rock_cols); sub = slice(None, None, max(1, len(RV) // 200000))
    tree = cKDTree(RV[sub][:, :2]); RCs = RC[sub]
    # rubble colour (critic r2: near-black slate chips = darkest value on the lightest mass): the rock vertex colours are glTF COLOR_0,
    # already LINEAR; r2 raised them to 2.2 again (0.5 -> 0.22). Now: the nearest rock's colour half-way to the rock median, 25 % less
    # chroma, and never below the rock's median value (nothing on the floor darker than the rock it broke from)
    lum_ = lambda c: float(np.dot(c, (0.2126, 0.7152, 0.0722)))
    rc_med = np.median(RC, 0); L_med = lum_(rc_med)
    def rubble_col(c, k, own=0.5):
        c = (own * np.asarray(c) + (1 - own) * rc_med) * np.array((1.06, 1.0, 0.9)); l = lum_(c)   # r4: reef-rock warm (pale grey read blue-grey)
        l2 = max(l, L_med) * k; return np.clip(c * (l2 / max(l, 1e-4)), 0, 1)
    # one rock radius per rock body (critic r2: aprons within one rock radius); bodies that touch count as one, capped by apron_max
    rlab, nr_ = ndimage.label(rock); r_eq = np.sqrt(np.bincount(rlab.ravel()) * res * res / math.pi); r_eq[0] = 0
    lim_near = np.minimum(P['apron_max'], P['apron_rock_r'] * r_eq[rlab[ni, nj]])
    edge = rock & ~ndimage.binary_erosion(rock, iterations=1)
    zg = ndimage.gaussian_filter(z, 0.1 / res); gy_, gx_ = np.gradient(zg, res)
    pieces = []; prr = random.Random(seed + 11)
    E = np.argwhere(edge); hE = top[E[:, 0], E[:, 1]]
    nrm_x = ndimage.sobel(rock.astype(float), 1)[E[:, 0], E[:, 1]]; nrm_y = ndimage.sobel(rock.astype(float), 0)[E[:, 0], E[:, 1]]
    nl_ = np.hypot(nrm_x, nrm_y) + 1e-6; lee_e = np.clip(-(nrm_x * u[0] + nrm_y * u[1]) / nl_, 0, 1)   # outward normal = -grad(rock)
    w = np.clip(hE, 0.1, 2.5) * (0.25 + 0.75 * lee_e); w = w / w.sum()
    # r5 (critic r4: aprons must be BUILT, not scattered): at each named foot 5-9 chunky angular fragments, sizes falling 5:1, half-buried,
    # the largest against the rock at the foot the cameras face, none beyond apron_reach; the rock's own hue
    Ex, Ey = G.xs[E[:, 1]], G.ys[E[:, 0]]; lab_e = rlab[E[:, 0], E[:, 1]]; on_ = -nrm_x / nl_, -nrm_y / nl_
    cam_at = [np.array(c['at'][:2]) for c in cams.values() if 'at' in c]; arr = random.Random(seed + 41); built = []
    small_rocks = sorted({it['p'] for it in rock_items}, key=lambda p_: float(np.ptp(cache[p_][0][:, :2], 0).max()))[:3]
    for it in rock_items:
        if min(math.hypot(c[0] - it['at'][0], c[1] - it['at'][1]) for c in cam_at) > 12: continue   # r11: an apron at EVERY rock foot in view
        ci_, cj_ = [int(round(v)) for v in G.ij(it['at'][0], it['at'][1])]
        if not (0 <= ci_ < G.ny and 0 <= cj_ < G.nx): continue
        lb = rlab[ci_, cj_] if rock[ci_, cj_] else rlab[ni[ci_, cj_], nj[ci_, cj_]]
        ks = np.nonzero(lab_e == lb)[0]
        if not len(ks): continue
        cn = min(cam_at, key=lambda c: math.hypot(c[0] - it['at'][0], c[1] - it['at'][1]))
        tox, toy = cn[0] - Ex[ks], cn[1] - Ey[ks]; tl_ = np.hypot(tox, toy) + 1e-6
        face = np.clip((on_[0][ks] * tox + on_[1][ks] * toy) / tl_, 0, 1)
        # r6 (critic r5: faceted blocks = another game's rock kit): rounded blocks in the rocks' own form, three graded sizes, buried 30-50 %
        # with a small sand drift, tinted half-way between the rock and the sand, as a DOWN-CURRENT wedge from the lee foot fading out
        k0 = ks[np.argmax(0.35 * face + 0.65 * lee_e[ks] + 0.05 * np.array([arr.random() for _ in ks]))]
        fx, fy, ox, oy = Ex[k0], Ey[k0], on_[0][k0], on_[1][k0]
        dw = np.array([ox + 0.8 * u[0], oy + 0.8 * u[1]]); dw /= np.linalg.norm(dw) + 1e-9; pw = np.array([-dw[1], dw[0]])
        reach = float(min(P['apron_reach'], max(0.6, r_eq[lb])))
        _, kc = tree.query([fx, fy]); base_c = RCs[kc]; mine = []
        near_cam = min(math.hypot(c[0] - fx, c[1] - fy) for c in cam_at) < 4.0
        if P['v13']:   # r14 (critic r13: pawn/stub rock meshes, stacked pebbles): 3-5 large SOFT cobbles in the up-current moat, half buried
            kup = ks[(np.hypot(Ex[ks] - it['at'][0], Ey[ks] - it['at'][1]) < 3.0) & ((on_[0][ks] * u[0] + on_[1][ks] * u[1]) > 0.2)]   # r15 (critic r14): the apron at the DOWN-current feet
            kup = kup if len(kup) else ks
            # r16 (critic r15: capsule cobbles, off-green): ONE rubble family = broken soft-edged chunks in the rock's own colour,
            # half-buried, graded large -> small over 0.5-1 m from the down-current foot
            ra16 = float(np.clip(1.2 * r_eq[lb], 0.5, 1.0))
            for ti_, (n_lo, n_hi, L_lo, L_hi, d_lo, d_hi) in enumerate(((2, 3, 0.24, 0.32, 0.0, 0.12), (5, 8, 0.12, 0.18, 0.1, 0.5 * ra16), (6, 10, 0.06, 0.10, 0.3 * ra16, ra16))):
                for _ in range(arr.randint(n_lo, n_hi) if near_cam else max(1, n_lo // 2)):
                    for _try in range(20):
                        ke = kup[arr.randrange(len(kup))]; L_ = arr.uniform(L_lo, L_hi)
                        d_ = 0.3 * L_ + d_lo + (d_hi - d_lo) * arr.random(); px_, py_ = Ex[ke] + on_[0][ke] * d_, Ey[ke] + on_[1][ke] * d_
                        pi_, pj_ = [int(round(v)) for v in G.ij(px_, py_)]
                        if not (0 <= pi_ < G.ny and 0 <= pj_ < G.nx) or rock[pi_, pj_]: continue
                        if any(math.hypot(px_ - a2, py_ - b2) < 0.45 * (L_ + l2) for a2, b2, l2 in mine): continue
                        if ti_ > 0 and not any(math.hypot(px_ - a2, py_ - b2) < 0.9 * (L_ + l2) for a2, b2, l2 in mine): continue
                        break
                    else: continue
                    V0, F0, C0 = frag_piece(arr, L_, base_c, rc_med, lean=False, axis=np.array([ox, oy]), u=u, soft=True)
                    mine.append((px_, py_, L_))
                    pieces.append(dict(x=px_, y=py_, yaw=0.0, V=V0, F=F0, vcol=C0, size=L_, age=0, zf=float(G.sample(z, px_, py_)[0])))
            built.append((round(float(fx), 1), round(float(fy), 1), it.get('role', '')[:24])); continue
        # r8 (critic r7: too few, too even): dense at the contact, gone within ~0.5 m, spread along the foot +-0.9 m
        # r9 (critic r8): a graded cobble skirt 0.5-1 m (large at the rock, fining out), every piece touching the cluster (no lone pebbles)
        # r10 (R4: rubble failed five ways as generated primitives: pebbles, blocks, eggs, wedges, river cobbles -> the METHOD): rubble is
        # BROKEN REEF. The foot's own pavement is fractured: a Voronoi tessellation of the apron band (cells 0.30 m at the contact fining to
        # 0.07 m at 0.7 m), each cell a flat angular plate fragment (fracture faces, 1-2 cm jagged breaks, thin bevel), kept densely at the
        # foot and thinning out, imbricated (dip 8-22 deg up-current, 1 in 8 at the contact leaning 20-30 deg on the rock), 25-45 % buried
        # with sand banked round it; plus a few dead branch-coral fragments lying among them. Skin = the rock's own colour, breaks a touch paler.
        # r11 (critic r10: feet nearly bare): 3 large + 8-12 medium broken fragments at every foot, large at the contact, medium within
        # 0.5 m, every medium touching the cluster, half buried, spread along the foot facing the nearest camera
        kfoot = ks[np.hypot(Ex[ks] - fx, Ey[ks] - fy) < 0.9]
        ra_ = float(np.clip(1.5 * r_eq[lb], 0.5, 1.4))   # r12 (critic r11): graded large to small within ~1.5 rock radii
        for ti_, (n_lo, n_hi, L_lo, L_hi, d_hi) in enumerate(((3, 4, 0.22, 0.32, 0.08), (8, 12, 0.10, 0.17, 0.45 * ra_), (10, 16, 0.05, 0.09, ra_))):
            for _ in range(arr.randint(n_lo, n_hi)):
                for _try in range(20):
                    L_ = arr.uniform(L_lo, L_hi); d_ = d_hi * arr.random() ** 1.5 + 0.35 * L_
                    ke = kfoot[arr.randrange(len(kfoot))] if len(kfoot) else k0
                    px_, py_ = Ex[ke] + on_[0][ke] * d_, Ey[ke] + on_[1][ke] * d_
                    pi_, pj_ = [int(round(v)) for v in G.ij(px_, py_)]
                    if not (0 <= pi_ < G.ny and 0 <= pj_ < G.nx) or rock[pi_, pj_]: continue
                    if any(math.hypot(px_ - a_, py_ - b_) < 0.42 * (L_ + l_) for a_, b_, l_ in mine): continue
                    if ti_ > 0 and not any(math.hypot(px_ - a_, py_ - b_) < 0.8 * (L_ + l_) for a_, b_, l_ in mine): continue
                    break
                else: continue
                if ti_ > 0 and arr.random() < 0.4:      # r12: coral fragments (dead branch pieces) among the cobbles, like 0.8.0's key-ledge rubble
                    V, F_, C_ = branch_piece(arr, base_c, L=L_ * 1.4)
                else:                                   # rounded cobbles: faceted but soft (p 4-5), 30-50 % sunk
                    import plates as PL
                    V, F_ = PL.poly_block(arr, L_, thick=arr.uniform(0.45, 0.6), pexp=arr.uniform(4.0, 5.0))
                    a_ = arr.uniform(0, 2 * math.pi); V = V @ np.array([[math.cos(a_), -math.sin(a_), 0], [math.sin(a_), math.cos(a_), 0], [0, 0, 1]]).T
                    V[:, 2] -= V[:, 2].min() + arr.uniform(0.3, 0.5) * np.ptp(V[:, 2])
                    C_ = piece_colours(V, F_, base_c, rc_med, arr) * 0.82   # one step darker than the rock median (critic r11)
                mine.append((px_, py_, L_))
                pieces.append(dict(x=px_, y=py_, yaw=0.0, V=V, F=F_, vcol=C_, size=L_, age=0, zf=float(G.sample(z, px_, py_)[0])))
        for _ in range(arr.randint(3, 6) if near_cam else arr.randint(1, 2)):   # dead branch fragments among the plates
            if not mine: break
            a_, b_, l_ = mine[arr.randrange(len(mine))]
            V, F_, C_ = branch_piece(arr, base_c)
            pieces.append(dict(x=a_ + arr.gauss(0, 0.1), y=b_ + arr.gauss(0, 0.1), yaw=0.0, V=V, F=F_, vcol=C_, size=0.05, age=0,
                               zf=float(G.sample(z, a_, b_)[0]), nodrift=True))
        built.append((round(float(fx), 1), round(float(fy), 1), it.get('role', '')[:24]))
    log(f'built aprons: {built}')
    # r9 (critic r8: gate fan/whip foot, fg staghorn and blue coral read as on sand): a limestone KNUCKLE under every colony that roots
    # on the open floor: a rounded flat-topped boss a little wider than its footprint, 8-10 cm over the sand, the colony seats on it
    kn = []; krr = random.Random(seed + 43)
    for (pn_, at_, (fi_, fj_)) in (feet if P['knuckles'] else []):   # r11: off (critic r10: pillow pads)
        if G.sample(top, at_[0], at_[1])[0] > 0.05 or not len(fi_): continue
        fx_, fy_ = float(G.xs[fj_].mean()), float(G.ys[fi_].mean()); rf_ = math.sqrt(len(fi_) * res * res / math.pi)
        L_ = float(np.clip(2 * rf_ + 0.3, 0.4, 1.2)); th_ = 0.3; pr_ = krr.uniform(0.06, 0.08)
        import plates as PL
        V, F_ = PL.poly_block(krr, L_, thick=th_, pexp=4.0)
        V[:, 2] -= V[:, 2].max() - pr_
        _, kc = tree.query([fx_, fy_])
        kc_ = np.tile(plate_lin(rc_med), (len(V), 1)); kc_[V[:, 2] < pr_ - 0.03] *= 0.92                # the plates' limestone, not a loose stone
        pieces.append(dict(x=fx_, y=fy_, yaw=0.0, V=V, F=F_, vcol=kc_, size=L_, age=0,
                           zf=float(G.sample(z, fx_, fy_)[0]), nodrift=True, knuckle=True))
        kn.append((pn_, round(L_, 2)))
    log(f'knuckles: {kn}')
    src = []   # r4's massed aprons at camera-visible lee feet: tools/floor 0.4.0 in git history
    vmag = np.hypot(vx, vy) + 1e-6
    taken = np.zeros((G.ny // 2 + 1, G.nx // 2 + 1), bool)
    for kind, s_ in src:
        if kind == 'edge':
            i, j = s_; x, y = G.xs[j], G.ys[i]; x0c, y0c = x, y
        else:
            x0c, y0c = s_['at'][0], s_['at'][1]; x, y = x0c + prr.gauss(0, 0.2), y0c + prr.gauss(0, 0.2)
        size = 0.4; drift = min(1.0, max(RR.DRIFT_MIN, (0.022 / size) ** 1.5)); budget = prr.expovariate(1 / P['travel'])
        for _ in range(200):
            i, j = G.ij(x, y); ii, jj = int(round(i)), int(round(j))
            if not (0 <= ii < G.ny and 0 <= jj < G.nx): break
            if rock[ii, jj]:
                x += prr.gauss(0, 0.03); y += prr.gauss(0, 0.03); continue
            stir = (1 + 0.6 * hs[ii, jj]) * (1 - 0.92 * W[ii, jj])
            push = drift * stir * min(1.5, sp[ii, jj])
            g = math.hypot(gx_[ii, jj], gy_[ii, jj]); grav = 0.6 * min(1, g / 0.1) * stir
            mx = push * vx[ii, jj] / vmag[ii, jj] - (grav * gx_[ii, jj] / g if g > 1e-6 else 0)
            my = push * vy[ii, jj] / vmag[ii, jj] - (grav * gy_[ii, jj] / g if g > 1e-6 else 0)
            jt = prr.gauss(0, RR.TURB); mx, my = mx * math.cos(jt) - my * math.sin(jt), mx * math.sin(jt) + my * math.cos(jt)
            m = math.hypot(mx, my)
            if budget <= 0 or m < 0.12: break
            stp = 0.03 * min(1, max(m, 0.3)); nx_, ny_ = x + mx / max(m, 1e-6) * stp, y + my / max(m, 1e-6) * stp
            i2, j2 = G.ij(nx_, ny_)
            if 0 <= int(i2) < G.ny and 0 <= int(j2) < G.nx and rock[int(round(i2)), int(round(j2))]:
                tx, ty = -(G.Y[ii, jj] - G.Y[ni[ii, jj], nj[ii, jj]]), (G.X[ii, jj] - G.X[ni[ii, jj], nj[ii, jj]]); tl = math.hypot(tx, ty) or 1
                sg = 1 if (mx * tx + my * ty) >= 0 else -1; nx_, ny_ = x + sg * tx / tl * stp, y + sg * ty / tl * stp
            budget -= stp * (push + 0.5 * grav); x, y = nx_, ny_
        i, j = G.ij(x, y); ii, jj = int(round(i)), int(round(j))
        if not (0 <= ii < G.ny and 0 <= jj < G.nx): continue
        if kind == 'edge' and d_rock[ii, jj] > lim_near[ii, jj]: continue
        grade = 1 - 0.5 * min(1.0, d_rock[ii, jj] / max(lim_near[ii, jj], 0.2))   # graded: big pieces against the rock, smaller outward
        if kind == 'col' and math.hypot(x - x0c, y - y0c) > 0.8: continue
        ti, tj = int((y - G.y0) / 0.1), int((x - G.x0) / 0.1)
        if taken[ti, tj] and prr.random() < 0.15: continue                    # a spot already heaped: most breaks pile on (r4 massed aprons)
        # toward the nearest rock (the biggest piece lies against it)
        tx, ty = G.X[ni[ii, jj], nj[ii, jj]] - x, G.Y[ni[ii, jj], nj[ii, jj]] - y; tl = math.hypot(tx, ty) or 1; tx, ty = tx / tl, ty / tl
        n_c = prr.randint(4, 7); age = prr.expovariate(1 / 2.5)
        _, k_ = tree.query([x, y]); base_c = RCs[k_]
        for q in range(n_c):
            if q == 0: L_, off = prr.uniform(0.18, 0.28), 0.0
            elif q <= 2: L_, off = prr.uniform(0.09, 0.15), prr.uniform(0.10, 0.20)
            else: L_, off = prr.uniform(0.05, 0.08), prr.uniform(0.10, 0.22)   # r3: knuckles tight in the heap (r2's 0.35 m read as pebbles)
            if kind == 'edge': L_ *= grade
            a_ = prr.uniform(0, 2 * math.pi); px_ = x + off * math.cos(a_); py_ = y + off * math.sin(a_)
            if q == 0: px_, py_ = x + 0.1 * tx, y + 0.1 * ty
            pi_, pj_ = G.ij(px_, py_)
            if not (0 <= int(pi_) < G.ny and 0 <= int(pj_) < G.nx) or rock[int(round(pi_)), int(round(pj_))]: continue
            geo = RR.fracture(prr, age, L=L_, sink_share=prr.uniform(0.45, 0.65))
            if not geo: continue
            V, F_ = geo[0]
            col = rubble_col(base_c, prr.uniform(0.95, 1.08))                     # rock family, linear (see rubble_col)
            pieces.append(dict(x=px_, y=py_, yaw=prr.uniform(0, 2 * math.pi), V=V, F=F_, col=col, size=L_, age=age))
        taken[ti, tj] = True
    log(f'rubble: {len(pieces)} pieces settled from {len(src)} breaks ({time.time()-t0:.0f} s)')
    # r6: each block sits in a small sand drift (a third of its exposed height, a touch down-current); its own seat height was taken above
    for p in pieces:
        if 'zf' not in p or p.get('nodrift'): continue
        L_ = p['size']; hx = float(p['V'][:, 2].max()); cx, cy = p['x'] + 0.3 * L_ * u[0], p['y'] + 0.3 * L_ * u[1]; r0 = 0.6 * L_
        sl = (slice(max(0, int((cy - 3 * r0 - G.y0) / res)), int((cy + 3 * r0 - G.y0) / res) + 1), slice(max(0, int((cx - 3 * r0 - G.x0) / res)), int((cx + 3 * r0 - G.x0) / res) + 1))
        z[sl] += 0.33 * hx * np.exp(-((G.X[sl] - cx) ** 2 + (G.Y[sl] - cy) ** 2) / r0 ** 2)
    # rubble cover field from the pieces: the share of the bed their plans really cover (footprint area per 5 cm cell, 1 - exp(-density)),
    # then the apron = where cover passes ~0.25 (sand lies between the pieces there; brief L1 'sand-filled between')
    dens = np.zeros_like(z)
    for p in pieces:
        V = p['V']; above = V[V[:, 2] > 0]
        if len(above) < 3: continue
        area = float(np.ptp(above[:, 0]) * np.ptp(above[:, 1])) * 0.7
        i, j = G.ij(p['x'], p['y']); dens[int(round(i)), int(round(j))] += area / res ** 2
    cover = 1 - np.exp(-ndimage.gaussian_filter(dens, 0.08 / res))
    rub = np.clip((cover - 0.08) / 0.3, 0, 1)
    # sand film over rubble: the apron's sand sits a little higher (sand caught between pieces)
    z = z + 0.02 * rub * sstep(0.02, 0.06, t)
    # classes
    if P['v13'] and plate_m.any():
        pav = (plate_m & (z < np.nan_to_num(zt_field, nan=-9) - 0.003)).astype(float) * (~rock)
        rub = np.maximum(rub, (1 - sstep(0.003, 0.02, t)) * sstep(0.02, 0.05, R13) * (~plate_m))
        pav = np.maximum(pav, (1 - sstep(0.003, 0.02, t)) * (1 - sstep(0.02, 0.05, R13)) * (~rock))   # bare bedrock outside a plate is hard ground too
    elif P['plates'] and not P['v13']:
        pav = (plate_m & (z < np.nan_to_num(zt_field, nan=-9) - 0.003)).astype(float) * (~rock)   # bare plate top (not under a sand tongue)
    elif P['v13']:
        bare_ = 1 - sstep(0.003, 0.02, t); tal_ = sstep(0.02, 0.05, R13)
        rub = np.maximum(rub, bare_ * tal_)                                                 # talus clast crowns breaking the sand
        pav = bare_ * (1 - tal_) * (~rock)                                                   # the 2 cm film thins over the feather
    else:
        pav = (1 - sstep(0.004, 0.025, t)) * sstep(0.05, 0.3, slab) * (~rock)
    rubc = rub * (1 - pav * 0.5) * (~rock)
    band = sstep(0.15, 0.5, d_rock) * (1 - sstep(1.2, 2.8, d_rock)) * np.clip(h_near / 0.9, 0.3, 1.0)   # coarse shell sand 1-3 m round reef masses
    hash_ = (np.maximum(sstep(P['tau_hash'][0], P['tau_hash'][1], tau), np.maximum(band, chan)) * (1 - pav) + 0.8 * np.clip(ndimage.gaussian_filter(rub, 0.35 / res) * 2.2 - rub, 0, 1)) * (1 - rubc) * (1 - pav) * (~rock)
    hash_ = np.clip(np.maximum(hash_, ndimage.gaussian_filter(lag, 0.1 / res) * (1 - pav) * (1 - rubc) * (~rock)), 0, 1)   # lag in the hollows
    fine = np.clip(1 - pav - rubc - hash_, 0, 1) * (~rock)
    ripple = (0.3 + 0.55 * sstep(-0.2, 0.4, smooth_noise(G, rng, 1.5, 2) / 0.6) + 0.3 * sstep(0.3, 0.75, dune)).clip(0, 1) * (1 - pav) * sstep(0.3, 0.8, d_rock) * (1 - 0.6 * rubc)   # r10 (critic r9): fine ripples in open sand too, strongest on crests
    d_hb = ndimage.distance_transform_edt(~((slab > 0.5) | (rubc > 0.3))) * res    # r5: a warm coarse shell band ~1 m round pavement and aprons
    warm = (1 - sstep(0.2, 0.7, d_hb)) * (1 - pav) * (1 - rubc) * (~rock)
    trough = sstep(0.02, 0.15, dune) * (1 - sstep(0.25, 0.5, dune)) * (~rock)       # r8: warmer shell sand in the dune's troughs/foot
    warm = np.maximum(warm, trough); hash_ = np.maximum(hash_, 0.5 * trough)
    warm = np.maximum(warm, sstep(0.1, 0.3, d_rock) * (1 - sstep(0.8, 1.1, d_rock)) * (1 - pav) * (1 - rubc) * (~rock))   # r11: warm coarse shell band 0.3-1 m round every foot
    hash_ = np.maximum(hash_, 0.6 * warm)
    d_rb = ndimage.distance_transform_edt(rubc < 0.3) * res   # r12 (critic r11): a coarse shell band ~0.5 m round every apron
    if P['v13']:   # Fable r13: shell halo = thin sand (0-3 cm) over the talus or beside exposure
        d_ex = ndimage.distance_transform_edt(pav < 0.5) * res
        halo = (sstep(0.0, 0.01, t) * (1 - sstep(0.02, 0.04, t))) * (R13 > 0.02) * (1 - rubc) * (1 - pav) * (~rock)   # r16 (critic r15): no halo round the pavement
        hash_ = np.maximum(hash_, halo); warm = np.maximum(warm, 0.8 * halo)
        ripple = ripple * sstep(0.025, 0.05, t) * sstep(0.25, 0.4, d_ex)   # r15 (critic r14): 0.8's fine ripples back on the open flats                      # ripples only where the sand is thick and open
    hash_ = np.maximum(hash_, (1 - sstep(0.35, 0.6, d_rb)) * (1 - rubc) * (1 - pav) * (~rock)); warm = np.maximum(warm, 0.7 * (1 - sstep(0.35, 0.6, d_rb)) * (1 - rubc) * (1 - pav) * (~rock))
    fine = np.clip(1 - pav - rubc - hash_, 0, 1) * (~rock)
    bed = np.zeros_like(z); grass_col = []
    for it in items:
        if 'seagrass' not in it['p']: continue
        f = os.path.join(pdir, it['p'] + '.glb')
        if not os.path.exists(f): f = os.path.join(os.path.dirname(os.path.normpath(pdir)), it['p'] + '.glb')   # style dir first, then the store (as the rig)
        if not os.path.exists(f): log(f'seagrass piece missing: {it["p"]}'); continue
        try: Vg, Fg = load_glb(f)
        except ValueError: log(f'seagrass piece has no mesh: {it["p"]}'); continue
        grass_col.append(np.median(load_glb.colours, 0)); Vg = place(Vg, it); i_, j_ = G.ij(Vg[:, 0], Vg[:, 1]); i_ = np.round(i_).astype(int); j_ = np.round(j_).astype(int)
        ok = (i_ >= 0) & (i_ < G.ny) & (j_ >= 0) & (j_ < G.nx); bed[i_[ok], j_[ok]] = 1
    meadow = ndimage.binary_closing(bed > 0, iterations=4)
    # r3 (critic r2: the meadow ended in a hard edge on the same sand): a darker organic pocket under it, its edge ragged over ~1 m
    # (noise at 0.35 m on a 0.6 m blur), and stray shoots scattered through that fringe, thinning outward (shoots, written by outputs)
    braw = ndimage.gaussian_filter(meadow.astype(float), 0.9 / res)   # r4: the pocket ~1 m past the meadow
    bed = sstep(0.18, 0.45, braw * (1 + 0.8 * smooth_noise(G, rng, 0.35, 2) / 0.6)) * fine
    shoots = []; srr = random.Random(seed + 23)
    fr = np.argwhere((braw > 0.04) & (braw < 0.6) & ~meadow & ~rock)
    if len(fr):
        gc = np.median(grass_col, 0) if grass_col else np.array((0.30, 0.42, 0.18))
        # r5 (critic r4: even blade scatter): the fringe is 3-4 TUFTS per meadow within ~1.5 m of it, 20-35 blades each
        mlab, nm_ = ndimage.label(meadow); dm, (mi, mj) = ndimage.distance_transform_edt(~meadow, return_indices=True)
        cand = fr[(dm[fr[:, 0], fr[:, 1]] * res > 0.3) & (dm[fr[:, 0], fr[:, 1]] * res < 1.5)]
        tufts = []
        for lb in range(1, nm_ + 1):
            ck = cand[mlab[mi[cand[:, 0], cand[:, 1]], mj[cand[:, 0], cand[:, 1]]] == lb]
            if not len(ck): continue
            got = []
            for k in srr.sample(range(len(ck)), min(len(ck), 400)):
                x_, y_ = G.xs[ck[k][1]], G.ys[ck[k][0]]
                if all(math.hypot(x_ - a, y_ - b) > 1.0 for a, b in got): got.append((x_, y_))
                if len(got) >= srr.randint(2, 3): break
            tufts += got
        for ti_, (tx0, ty0) in enumerate(tufts):   # r6: irregular clumps (2-4 sub-clumps of 6-18 blades, 5-15 cm), 20 % less saturated
          ts_ = (1.5, 0.55, 0.9, 0.4, 1.2)[ti_ % 5] * srr.uniform(0.85, 1.15)   # r9 (critic r8: equal-size clones): one big, small, mid per pocket
          for _sc in range(max(1, int(round(srr.randint(2, 4) * ts_)))):
           sx0, sy0, sr = tx0 + srr.gauss(0, 0.18 * ts_), ty0 + srr.gauss(0, 0.18 * ts_), srr.uniform(0.05, 0.15) * ts_ ** 0.5
           for _ in range(max(3, int(srr.randint(6, 18) * ts_))):
            rr_ = sr * math.sqrt(srr.random()); aa_ = srr.uniform(0, 2 * math.pi)
            shoots.append(dict(x=sx0 + rr_ * math.cos(aa_), y=sy0 + rr_ * math.sin(aa_), h=srr.uniform(0.18, 0.42) * (1 - 0.5 * rr_ / sr) * ts_ ** 0.6,
                               yaw=math.atan2(u[1], u[0]) + srr.gauss(0, 0.5), lean=srr.uniform(0.15, 0.5), col=desat(np.clip(gc * srr.uniform(1.15, 1.4), 0, 1), 0.8)))   # r4: r3's thin dark sprigs read black
    log(f'seagrass fringe: {len(shoots)} stray shoots')
    grass_ok = (tau < 0.8) & (t > 0.1) & (d_rock > 1.5) & (pav < 0.1) & (rubc < 0.1)
    hard = np.clip(pav + rubc, 0, 1) * (~rock)
    if P['v13']: hard = np.maximum(hard, need.astype(float))   # footprints are swept bare (bedrock or talus crowns): both hard ground
    # r6 (critic r5: pavement had no edge): the sand lapping a slab's rim is paler (a lip of clean sand), the first band of rock inside it
    # darker (the lip's shade); and the fringe of the meadow carries the warm coarse band too
    rim = 0 * slab if P['plates'] else sstep(0.0, 0.1, slab) * (1 - sstep(0.35, 0.6, slab)) * sstep(0.005, 0.02, t) * (~rock)
    crev = 0 * slab if P['plates'] else sstep(0.2, 0.4, slab) * (1 - sstep(0.5, 0.8, slab)) * (1 - sstep(0.004, 0.015, t)) * (~rock)
    warm = np.maximum(warm, 2.8 * bed * (1 - bed) * (1 - pav))
    # r17 (critic r16: saw-tooth facets / dark faceted skirt at the key + wide left boulder feet). ROOT: `rock` is the PLAN silhouette
    # (any column with rock base < .25 m), so under a bulging boulder the floor stopped at the silhouette: inside it z stayed bedrock
    # (t = 0, hard) while the sand outside drifted up 5-15 cm -> a 5 cm-cell staircase wall in hard colour, visible below the bulge
    # from low cameras. The floor must run on under the rock as the same surface: every under-rock cell takes the nearest open cell's
    # surface and layers (smoothed inside), so sand meets the rock body where it really touches, and the soft/hard split follows layers.
    # r17 (critic r16, key left foot: flat sand bank with 10-12 cm vertical walls). ROOT: late hard masks (footprints swept to bedrock,
    # plate rims, drift-to-lip) cut the sand AFTER it was smoothed, so a 10-20 cm sand bed could end in one 5 cm cell. Real sand cannot
    # stand steeper than its angle of repose: it avalanches. Final pass: sand (t > 5 mm) is lowered, never below bedrock, until no
    # sand cell stands above any open neighbour by more than tan(32 deg) x distance. Rock cells are not anchors (the sand meets the rock).
    rep = 0.62; zz = z.astype(float).copy(); sandc = (t > 0.005) & ~rock
    anch = np.where(rock, np.inf, zz)
    for _ in range(30):
        lo = anch.copy()
        for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
            sh = np.roll(np.roll(anch, di, 0), dj, 1) + rep * res * math.hypot(di, dj); lo = np.minimum(lo, sh)
        new_ = np.where(sandc, np.maximum(np.minimum(zz, lo), zp), zz)
        if np.abs(new_ - zz).max() < 1e-4: break
        zz = new_; anch = np.where(rock, np.inf, zz)
    log(f'sand repose: lowered {int((z - zz > 0.005).sum())} cells (max {float((z - zz).max()):.3f} m)')
    dz_rep = z - zz
    for p_ in pieces:   # pieces seated before the slump sink with the sand they sat on
        if 'zf' in p_: p_['zf'] = float(p_['zf'] - G.sample(dz_rep, [p_['x']], [p_['y']])[0])
    z = zz; t = np.clip(z - zp, 0, None)
    _, (ri_, rj_) = ndimage.distance_transform_edt(rock, return_indices=True)
    def _under(f, smooth=True):
        g = np.where(rock, f[ri_, rj_], f)
        if smooth: g = np.where(rock, ndimage.gaussian_filter(g, 0.1 / res), g)
        return g
    z = _under(z); zp = np.minimum(_under(zp), z); t = np.clip(z - zp, 0, None)
    pav, rubc, hash_, fine, ripple, warm = (_under(f_) for f_ in (pav, rubc, hash_, fine, ripple, warm))
    hard = np.where(rock, np.maximum(_under(np.clip(pav + rubc, 0, 1)), need.astype(float)), hard)
    F = dict(z=z.astype(np.float32), zp=zp.astype(np.float32), t=t.astype(np.float32), tau=tau.astype(np.float32), speed=sp.astype(np.float32),
             wake=W.astype(np.float32), rock_top=top.astype(np.float32), pav=pav.astype(np.float32), rub=rubc.astype(np.float32),
             hash=hash_.astype(np.float32), fine=fine.astype(np.float32), ripple=ripple.astype(np.float32), grass_ok=grass_ok,
             hard=hard.astype(np.float32), flowx=vx.astype(np.float32), flowy=vy.astype(np.float32), hill=hill.astype(np.float32), bed=bed.astype(np.float32), chan=chan.astype(np.float32), warm=warm.astype(np.float32), rim=rim.astype(np.float32), crev=crev.astype(np.float32))
    np.savez_compressed(os.path.join(out, 'fields.npz'), bounds=np.array(bounds, float), res=res, **F)
    meta = dict(version=VERSION, manifest=man.get('version'), bounds=bounds, res=res, seed=seed, knolls=knolls, n_rock=len(rocks),
                n_pieces=len(pieces), hills=hills, slabs=nslab, mounds=len(M), params=P, flow=U, secs=round(time.time() - t0))
    meta['shoots'] = shoots; meta['_feet'] = feet; meta['_plates'] = plates_meta; meta['_rockcol'] = rc_med
    return G, F, pieces, meta, rock

# ---------------- outputs ----------------
SAND0, SAND1 = (0.890, 0.800, 0.635), (0.941, 0.882, 0.753)   # rig sand0/sand1 (#e3cca2, #f0e1c0) sRGB
PAVE = (0.66, 0.63, 0.55); PAVE_TURF = (0.47, 0.48, 0.38); HASH = (0.86, 0.80, 0.68)

def albedo(F, G, seed=3):
    rng = np.random.default_rng(seed)
    n1 = smooth_noise(G, rng, 3.0, 2); n2 = smooth_noise(G, rng, 0.8, 2)
    def mix(a, b, w): return np.asarray(a) * (1 - w[..., None]) + np.asarray(b) * w[..., None]
    sand = mix(SAND0, SAND1, np.clip(0.5 + 0.35 * n1, 0, 1))
    pave = mix(PAVE, PAVE_TURF, np.clip(0.45 + 0.5 * n2, 0, 1))
    c = sand * F['fine'][..., None] + np.asarray(HASH) * F['hash'][..., None] + pave * F['pav'][..., None] + np.asarray(PAVE_TURF) * 0.85 * F['rub'][..., None]
    wsum = (F['fine'] + F['hash'] + F['pav'] + F['rub'])[..., None]
    c = np.where(wsum > 1e-3, c / np.maximum(wsum, 1e-3), sand)
    return np.clip(c, 0, 1)

def grid_mesh(G, F, mask_fn, step=1):
    """triangles of the floor grid whose 4 corners pass mask (per quad): -> V, Fc, colours, weights"""
    z = F['z'][::step, ::step]; X = G.X[::step, ::step]; Y = G.Y[::step, ::step]; ny, nx = z.shape
    keepq = mask_fn(step)
    idx = np.arange(nx * ny).reshape(ny, nx)
    q = np.stack([idx[:-1, :-1], idx[:-1, 1:], idx[1:, 1:], idx[1:, :-1]], -1)[keepq]
    tris = np.vstack([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
    used = np.unique(tris); remap = -np.ones(nx * ny, int); remap[used] = np.arange(len(used))
    V = np.c_[X.ravel(), Y.ravel(), z.ravel()][used]
    return V, remap[tris], used

def write_glb(path, V, Fc, col=None, extra=None, name='floor'):
    """layout frame (z up) -> glTF (y up); COLOR_0 = linear albedo + alpha; extra (n,4) -> COLOR_1 (substrate weights)."""
    import trimesh
    Vg = np.c_[V[:, 0], V[:, 2], -V[:, 1]]
    m = trimesh.Trimesh(Vg, Fc, process=False)
    if col is not None:
        m.visual = trimesh.visual.ColorVisuals(m, vertex_colors=(np.clip(col, 0, 1) * 255).astype(np.uint8))
    sc = trimesh.Scene(); sc.add_geometry(m, node_name=name, geom_name=name)
    sc.export(path)
    if extra is not None:
        np.save(path.replace('.glb', '_w.npy'), extra.astype(np.float16))

def outputs(G, F, pieces, meta, rock, out, mesh_step=1):
    alb = albedo(F, G) ** 2.2   # glTF COLOR_0 is linear (FUNDAMENTALS)
    st = mesh_step
    hq = F['hard'][::st, ::st]; rq = rock[::st, ::st]
    hq4 = (hq[:-1, :-1] + hq[:-1, 1:] + hq[1:, 1:] + hq[1:, :-1]) / 4
    rq4 = rq[:-1, :-1] & rq[:-1, 1:] & rq[1:, 1:] & rq[1:, :-1]
    W = np.stack([F['pav'], F['rub'], F['hash'], F['fine']], -1)[::st, ::st].reshape(-1, 4)
    A = alb[::st, ::st].reshape(-1, 3)
    # the floor runs on under every rock (no holes; the rock rests on it): cells inside a foot count hard
    for nm, mfn in (('floor_soft', lambda s: hq4 < 0.5), ('floor_hard', lambda s: hq4 >= 0.5)):   # r17: under-rock cells carry layers
        V, Fc, used = grid_mesh(G, F, mfn, st)
        if len(Fc) == 0: continue
        write_glb(os.path.join(out, nm + '.glb'), V, Fc, col=np.c_[A[used], np.ones(len(used))], extra=W[used], name=nm)
        meta[nm + '_tris'] = int(len(Fc))
    # rubble pieces: one merged mesh, COLOR_0 = rubble_rule's reef_rock_rgb (linear)
    Vs = []; Fs = []; Cs = []; o = 0
    for p in pieces:
        c, s = math.cos(p['yaw']), math.sin(p['yaw']); V = p['V']
        zf = p['zf'] if 'zf' in p else float(G.sample(F['z'], p['x'], p['y'])[0])
        Vw = np.c_[c * V[:, 0] - s * V[:, 1] + p['x'], s * V[:, 0] + c * V[:, 1] + p['y'], V[:, 2] + zf]
        Vs.append(Vw); Fs.append(p['F'] + o); o += len(V)
        if 'vcol' in p: Cs.append(np.c_[p['vcol'], np.ones(len(V))]); continue
        rgb = np.asarray(p['col']) if 'col' in p else RR.reef_rock_rgb(p['R'], p['G']); Cs.append(np.tile(np.r_[rgb, 1.0], (len(V), 1)))
    if Vs:
        write_glb(os.path.join(out, 'rubble.glb'), np.vstack(Vs), np.vstack(Fs), col=np.vstack(Cs), name='floor_rubble')
        meta['rubble_tris'] = int(sum(len(f) for f in Fs))
    # r7: limestone plates (plates.py): one mesh, COLOR_0 = the rock's own colour with coralline crust patches and turf in the lows
    pl = meta.pop('_plates', []); rcm = np.asarray(meta.pop('_rockcol', (0.5, 0.5, 0.5)), float)
    if pl:
        import plates as PL
        prng = random.Random(meta['seed'] + 71); nrng = np.random.default_rng(meta['seed'] + 71)
        # r9 (critic r8: lilac-grey, cooler than the rock = reads as caustic shade): warm light limestone in the rocks' family, the rock
        # median lifted 40 % (+0.3 stop over r8), blue cut 8 %; the pink coralline crust (the lilac) becomes faint cream
        top_lin = plate_lin(rcm)   # (a third of the way to sand = invisible: the plates must stay their own material by hue + edge)
        crust_lin = np.array((0.86, 0.80, 0.66)) ** 2.2; turf_lin = np.array((0.44, 0.44, 0.34)) ** 2.2
        print('plates: rock median', rcm.round(3), '-> top', top_lin.round(3))
        cg = nrng.standard_normal((400, 400)); cg = ndimage.gaussian_filter(cg, 2.0); cg = (cg - cg.mean()) / cg.std()   # crust ~16 % of tops
        def crust(x, y):   # hard-edged patches 10-30 cm over ~25 % of tops (noise on a 5 cm lattice)
            return ndimage.map_coordinates(cg, [np.mod(y / 0.05, 399), np.mod(x / 0.05, 399)], order=1, mode='wrap') > 1.3
        Vs = []; Fs = []; Cs = []; o = 0
        for pg, d in pl:
            def col_fn(x, y, zz, kind, d=d):
                C = np.tile(top_lin, (len(x), 1))
                if kind == 1: return C * 0.92
                low = (plate_top(dict(d, pits=[]), x, y) - zz) > 0.004
                cm = crust(x, y) & ~low; C[cm] = 0.5 * C[cm] + 0.5 * crust_lin * (float(np.dot(top_lin, (0.2126, 0.7152, 0.0722))) / float(np.dot(crust_lin, (0.2126, 0.7152, 0.0722))))
                C[low] = 0.5 * C[low] + 0.5 * turf_lin
                return np.clip(C, 0, 1)
            try: V, Fp, Cp = PL.plate_mesh(pg, lambda x, y, d=d: plate_top(d, x, y), prng, col_fn, flow=meta.get('flow', (0.7, -0.7)), lip=d.get('lip', d['proud'] / 0.02), stepped=(d['proud'] if d['proud'] > 0.02 else 0.0))
            except Exception as e: print('plate skipped:', e); continue
            Vs.append(V); Fs.append(Fp + o); Cs.append(np.c_[Cp, np.ones(len(V))]); o += len(V)
        if Vs:
            write_glb(os.path.join(out, 'plates.glb'), np.vstack(Vs), np.vstack(Fs), col=np.vstack(Cs), name='floor_plates')
            meta['plates_tris'] = int(sum(len(f) for f in Fs)); meta['plates'] = len(Vs)
    # stray seagrass shoots in the meadow's fringe: a bent tapered blade each (4 segments), COLOR_0 = the meadow's own colour (linear)
    sh = meta.pop('shoots', [])
    if sh:
        Vs = []; Fs = []; Cs = []; o = 0; seg = 4
        for b_ in sh:
            zf = float(G.sample(F['z'], b_['x'], b_['y'])[0]) - 0.01
            dx, dy = math.cos(b_['yaw']), math.sin(b_['yaw']); px, py = -dy, dx; V = []
            for k in range(seg + 1):
                f_ = k / seg; w = 0.011 * (1 - 0.7 * f_); bend = b_['lean'] * b_['h'] * f_ ** 2
                cx, cy, cz = b_['x'] + dx * bend, b_['y'] + dy * bend, zf + b_['h'] * f_ * (1 - 0.3 * b_['lean'] * f_)
                V += [(cx - px * w, cy - py * w, cz), (cx + px * w, cy + py * w, cz)]
            for k in range(seg):
                a0 = o + 2 * k; Fs.append([a0, a0 + 1, a0 + 3]); Fs.append([a0, a0 + 3, a0 + 2])
            Vs += V; Cs += [np.r_[np.clip(b_['col'], 0, 1), 1.0]] * len(V); o += len(V)
        write_glb(os.path.join(out, 'shoots.glb'), np.array(Vs), np.array(Fs), col=np.array(Cs), name='floor_shoots')
        meta['shoots'] = len(sh)
    # r4: the far floor runs on past the bounds into the fog (r3: the floor's edge was a hard dark band in the school view): a ring 120 m
    # out, 2 m quads, at the edge's mean height easing 0.3 m down; the rig samples its weights at the nearest edge (fine sand mostly)
    b = meta['bounds']; ze = float(np.median(np.r_[F['z'][0], F['z'][-1], F['z'][:, 0], F['z'][:, -1]])) - 0.01
    xs_ = np.r_[np.arange(b[0] - 120, b[0], 4.0), np.linspace(b[0], b[2], int((b[2] - b[0]) / 2) + 1), np.arange(b[2] + 4, b[2] + 121, 4.0)]
    ys_ = np.r_[np.arange(b[1] - 120, b[1], 4.0), np.linspace(b[1], b[3], int((b[3] - b[1]) / 2) + 1), np.arange(b[3] + 4, b[3] + 121, 4.0)]
    XX, YY = np.meshgrid(xs_, ys_); dout = np.hypot(np.clip(np.maximum(b[0] - XX, XX - b[2]), 0, None), np.clip(np.maximum(b[1] - YY, YY - b[3]), 0, None))
    ZZ = ze - 0.3 * sstep(0, 60, dout); ny_, nx_ = XX.shape; idx = np.arange(nx_ * ny_).reshape(ny_, nx_)
    inside = (XX[:-1, :-1] >= b[0]) & (XX[1:, 1:] <= b[2]) & (YY[:-1, :-1] >= b[1]) & (YY[1:, 1:] <= b[3])
    q = np.stack([idx[:-1, :-1], idx[:-1, 1:], idx[1:, 1:], idx[1:, :-1]], -1)[~inside]
    write_glb(os.path.join(out, 'floor_far.glb'), np.c_[XX.ravel(), YY.ravel(), ZZ.ravel()], np.vstack([q[:, [0, 1, 2]], q[:, [0, 2, 3]]]), name='floor_far')
    # previews
    from PIL import Image
    def img(a, nm, lo=None, hi=None):
        lo = np.nanmin(a) if lo is None else lo; hi = np.nanmax(a) if hi is None else hi
        Image.fromarray((np.clip((a - lo) / (hi - lo + 1e-9), 0, 1)[::-1] * 255).astype(np.uint8)).save(os.path.join(out, nm))
    cls = np.zeros(F['z'].shape + (3,))
    for w, c in ((F['fine'], (0.94, 0.88, 0.75)), (F['hash'], (0.80, 0.70, 0.55)), (F['pav'], (0.45, 0.47, 0.50)), (F['rub'], (0.35, 0.30, 0.22))):
        cls += w[..., None] * np.array(c)
    cls[rock] = (0.15, 0.15, 0.18); cls[F['grass_ok'] & (F['fine'] > 0.8)] *= np.array((0.85, 1.0, 0.85))
    Image.fromarray((np.clip(cls, 0, 1)[::-1] * 255).astype(np.uint8)).save(os.path.join(out, 'map_classes.png'))
    Image.fromarray((alb[::-1] * 255).astype(np.uint8)).save(os.path.join(out, 'map_albedo.png'))
    img(F['z'], 'map_height.png', -0.3, 0.3); img(F['tau'], 'map_tau.png', 0, 2)

def checks(G, F, rock, man, meta, knolls):
    """the pass numbers of FLOOR.md, measured"""
    r = {}
    open_ = ~rock
    tot = open_.sum()
    for k in ('pav', 'rub', 'hash', 'fine'): r[f'share_{k}'] = round(float(F[k][open_].sum() / tot), 3)
    dr = ndimage.distance_transform_edt(open_) * G.r; nz = open_ & (dr < 4.0); nt = nz.sum()
    for k in ('pav', 'rub', 'hash', 'fine'): r[f'share4m_{k}'] = round(float(F[k][nz].sum() / nt), 3)
    # relief std in 5 m windows (open floor, rubble pieces excluded)
    w = int(5 / G.r); z = np.where(open_, F['z'], np.nan); stds = []
    for i in range(0, G.ny - w, w):
        for j in range(0, G.nx - w, w):
            b = z[i:i + w, j:j + w]
            if np.isfinite(b).mean() > 0.7: stds.append(float(np.nanstd(b)))
    r['relief_std_5m_p10_p50_p90'] = [round(float(np.percentile(stds, q)), 3) for q in (10, 50, 90)]
    # transition widths: distance over which the hard share goes 0.1 -> 0.9 along its gradient
    h = F['hard']; gy, gx = np.gradient(ndimage.gaussian_filter(h, 1), G.r); g = np.hypot(gx, gy)
    band = (h > 0.2) & (h < 0.8) & open_
    r['transition_width_m_p50'] = round(float(np.median(0.8 / np.maximum(g[band], 1e-3))), 2) if band.any() else None
    # R16: every seat-hard item's whole footprint on hard floor or rock (r4: was the centre only)
    bad = []; feet = meta.pop('_feet', [])
    for nm, at_, (I, J) in feet:
        okf = rock[I, J] | (F['hard'][I, J] >= 0.5)   # standing rock only (an arch roof overhead is no root)
        if okf.mean() < 0.98: bad.append([nm, round(at_[0], 2), round(at_[1], 2), f'footprint {okf.mean()*100:.0f} % hard'])
    if feet:
        n = len(feet); r['R16_floor'] = f'{n - len(bad)}/{n} (footprints)'; r['R16_bad'] = bad
        return r
    for it in man['items']:
        if it.get('seat') != 'hard': continue
        x, y = it['at'][:2]
        on_rock = G.sample(F['rock_top'], x, y)[0] > 0.05   # (roof cells included: a colony on an arch roof roots on rock)
        hv = float(G.sample(F['hard'], x, y)[0])
        if not (on_rock or hv >= 0.5): bad.append([it['p'], x, y, round(hv, 2)])
    n = sum(1 for it in man['items'] if it.get('seat') == 'hard')
    r['R16_floor'] = f'{n - len(bad)}/{n}'; r['R16_bad'] = bad
    return r

def view_shares(G, F, rock, cam, w=192, h=108, maxd=30.0):
    """floor class shares a camera sees (ray per pixel to the floor surface, rock footprints left out, no occlusion by rock bodies)"""
    at = np.array(cam['at'], float); lk = np.array(cam['look'], float); f = lk - at; f /= np.linalg.norm(f)
    r_ = np.cross(f, [0, 0, 1.0]); r_ /= np.linalg.norm(r_); u_ = np.cross(r_, f)
    th = math.tan(math.radians(cam.get('vfov', 50)) / 2); a = w / h
    py, px = np.mgrid[0:h, 0:w]; sx = (2 * (px + 0.5) / w - 1) * th * a; sy = (1 - 2 * (py + 0.5) / h) * th
    D = f[None, None] + sx[..., None] * r_ + sy[..., None] * u_; D /= np.linalg.norm(D, axis=-1, keepdims=True)
    down = D[..., 2] < -1e-3; tt = np.where(down, (0.0 - at[2]) / np.minimum(D[..., 2], -1e-3), np.inf)
    for _ in range(3):   # refine onto the drawn floor
        P = at + D * tt[..., None]; zf = G.sample(F['z'], P[..., 0].ravel(), P[..., 1].ravel()).reshape(h, w)
        tt = np.where(down, (zf - at[2]) / np.minimum(D[..., 2], -1e-3), np.inf)
    P = at + D * tt[..., None]; ok = down & (tt < maxd)
    x, y = P[..., 0][ok], P[..., 1][ok]
    inr = G.sample(rock.astype(np.float32), x, y) < 0.5
    out = {k: round(float(G.sample(F[k], x, y)[inr].mean()), 3) for k in ('pav', 'rub', 'hash', 'fine')}
    out['floor_px_share'] = round(float(inr.sum()) / (w * h), 3); return out

def game_fields(F, meta, man, out, step=2):
    """the ground material's inputs (look/ground_surface.gdshader floorFields, lever AO_FLOOR_FIELDS): RGBA8 over the floor, row 0 = y0.
    R = sand share (fine + hash + 0.8 rubble: rubble lies in sand), G = hard (pavement + half the rubble apron: the surfaces thread's
    G.rub reads hard 0.35-0.6 with share < 0.7-0.95 as rubble), B = shell hash, A = ripple strength. Box in the island frame of the
    shader (x east, y north): layout (x, y) -> godot (x, z_up, -y) turned by anchor yaw + anchor -> island (gx, -gz)."""
    from PIL import Image
    rub = F['rub']; share = np.clip(F['fine'] + F['hash'] + 0.8 * rub, 0, 1); hard = np.clip(F['pav'] + 0.5 * rub, 0, 1)
    A = np.stack([share, hard, F['hash'], F['ripple']], -1)[::step, ::step]
    Image.fromarray((np.clip(A, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA').save(os.path.join(out, 'game_fields.png'))
    an = man.get('anchor', {'x': 0.0, 'z': 0.0, 'yaw_deg': 0.0}); b = meta['bounds']; r = meta['res'] * step
    if abs(float(an.get('yaw_deg', 0))) > 1e-6: raise SystemExit('game_fields: anchor yaw != 0 not supported yet (box would turn)')
    ix0 = b[0] + float(an['x']); iy0 = b[1] - float(an['z'])     # island x = layout x + anchor.x; island y = -(anchor.z - layout y)
    ny, nx = A.shape[:2]
    json.dump({'box': [ix0, iy0, (nx - 1) * r, (ny - 1) * r], 'px': [nx, ny], 'channels': 'R share, G hard, B hash, A ripple',
               'manifest': man.get('version'), 'tool': VERSION}, open(os.path.join(out, 'game_fields.json'), 'w'), indent=1)

def main():
    ap = argparse.ArgumentParser(); ap.add_argument('manifest'); ap.add_argument('pieces'); ap.add_argument('--out', required=True)
    ap.add_argument('--res', type=float, default=0.05); ap.add_argument('--bounds'); ap.add_argument('--seed', type=int, default=1)
    ap.add_argument('--knolls', default='drop'); ap.add_argument('--mesh_step', type=int, default=1)
    ap.add_argument('--set', action='append', default=[], help='param=value override')
    a = ap.parse_args()
    for kv in a.set:
        k, v = kv.split('='); P[k] = type(P[k])(v) if not isinstance(P[k], list) else v.split(',')
    man = json.load(open(a.manifest))
    b = tuple(float(v) for v in a.bounds.split(',')) if a.bounds else None
    G, F, pieces, meta, rock = build(man, a.pieces, a.out, a.res, b, a.seed, a.knolls)
    outputs(G, F, pieces, meta, rock, a.out, a.mesh_step)
    meta['checks'] = checks(G, F, rock, man, meta, a.knolls)
    cams = dict(man.get('cams', {})); cams.update(man.get('cams_v8', {}))
    meta['checks']['views'] = {k: view_shares(G, F, rock, c) for k, c in cams.items() if 'at' in c and 'look' in c}
    if man.get('anchor'): game_fields(F, meta, man, a.out)
    meta['manifest_md5'] = hashlib.md5(open(a.manifest, 'rb').read()).hexdigest()
    json.dump(meta, open(os.path.join(a.out, 'report.json'), 'w'), indent=1, default=str)
    print(json.dumps(meta['checks'], indent=1))

if __name__ == '__main__':
    main()
