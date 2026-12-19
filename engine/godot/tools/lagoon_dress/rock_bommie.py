"""rock_bommie.py 0.1.0 (lagoon surfaces thread, 13 Dec 2026; gap plan v0.2 lever 2, plan plans/lagoon_surfaces/arch_form/PLAN.md).

Regrows a lagoon head's FORM by the World Maker rock builder's causes (tools/worldmaker/lib/rock_wall.js, PR #313: the islets
exposure loop, convex-first coral accretion "up and out", one smoothing, surface extraction), re-aimed at a free-standing head:
the start solid is the approved head (heads_v18c b0) voxelised, so its silhouette, gate and composition stay. Ported, not rebuilt:
same stage order and rules; numpy instead of JS loops. Blind A13: "vertical flutes", "cap a flat hard plane".

  1. start = the head voxelised (cell 8 cm), soft occupancy R in [0, 1];
  2. waterline planing (--plane 1, OFF by default: the v7c arch reaches the surface and planing took the gate's roof);
  3. accretion, rock_wall stage 4: air next to rock gains rock in proportion to light x the feeding rock's openness (convex grows
     fastest), fed from below most, sideways less, above little; the gate's swim lane stays open (keep mask);
  4. one smoothing (rock_wall o.smooth), then the 0.5 iso surface; decimate to the source's triangle count.

Run: bpyenv python3 rock_bommie.py <in.obj> <out.obj> [--cell 0.08] [--steps 14] [--water 2.4] [--seat 0.0]
"""
import sys, json, math, argparse, time
import numpy as np
import trimesh
from scipy import ndimage
from skimage import measure
import fast_simplification

def fmix(h):
    h = h ^ (h >> 16); h = (h * 0x85ebca6b) & 0xffffffff; h ^= h >> 13; h = (h * 0xc2b2ae35) & 0xffffffff; return h ^ (h >> 16)

def vn3(x, y, z, s):   # value noise, rock_wall.js vn3 (vectorised)
    i, j, k = np.floor(x).astype(np.int64), np.floor(y).astype(np.int64), np.floor(z).astype(np.int64)
    u, v, w = x - i, y - j, z - k; U, V, W = u * u * (3 - 2 * u), v * v * (3 - 2 * v), w * w * (3 - 2 * w)
    def h(a, b, c):
        q = ((i + a) * 73856093) ^ ((j + b) * 19349663) ^ ((k + c) * 83492791) ^ (s * 2654435761)
        return fmix(q & 0xffffffff) / 4294967296.0
    L = lambda a, b, t: a + (b - a) * t
    return L(L(L(h(0,0,0), h(1,0,0), U), L(h(0,1,0), h(1,1,0), U), V), L(L(h(0,0,1), h(1,0,1), U), L(h(0,1,1), h(1,1,1), U), V), W) * 2 - 1

def fbm3(x, y, z, sc, s, o):
    v = 0; a = 1; t = 0; f = 1 / sc
    for q in range(o): v = v + a * vn3(x * f, y * f, z * f, s + 17 * q); t += a; a *= 0.5; f *= 2
    return v / t

def sm(t): t = np.clip(t, 0, 1); return t * t * (3 - 2 * t)

def openness(R):
    """rock_wall exposure(): share of the 6 neighbours that are water."""
    P = np.pad(R, 1, mode='constant')
    a = sum(1 - P[1 + dx:P.shape[0] - 1 + dx, 1 + dy:P.shape[1] - 1 + dy, 1 + dz:P.shape[2] - 1 + dz]
            for dx, dy, dz in ((1,0,0), (-1,0,0), (0,1,0), (0,-1,0), (0,0,1), (0,0,-1)))
    return np.where(R > 0, a / 6.0, 0.0)

def main():
    ap = argparse.ArgumentParser(); ap.add_argument('inp'); ap.add_argument('out')
    ap.add_argument('--cell', type=float, default=0.08); ap.add_argument('--steps', type=int, default=14)
    ap.add_argument('--rate', type=float, default=0.45); ap.add_argument('--water', type=float, default=2.4)
    ap.add_argument('--seat', type=float, default=0.0); ap.add_argument('--smooth', type=float, default=1.6)
    ap.add_argument('--keep', default='', help='json list of keep boxes [x0,y0,z0,x1,y1,z1] in the obj frame (swim lanes)')
    ap.add_argument('--seed', type=int, default=11)
    ap.add_argument('--plane', type=int, default=0, help='1: plane the head back at the waterline (off: the v7c arch reaches the surface; planing removed the gate roof)')
    a = ap.parse_args(); t0 = time.time()
    m = trimesh.load(a.inp, force='mesh', process=False)
    cs = a.cell; lo = m.bounds[0] - 0.6; hi = m.bounds[1] + 0.6
    vg = m.voxelized(cs).fill()
    # occupancy on our grid (cell centres lo + (i+0.5) cs)
    n = np.ceil((hi - lo) / cs).astype(int); R = np.zeros(n, np.float32)
    pts = vg.points; idx = np.floor((pts - lo) / cs).astype(int); ok = np.all((idx >= 0) & (idx < n), 1); R[tuple(idx[ok].T)] = 1.0
    R = ndimage.gaussian_filter(R, 0.7)   # soft occupancy: the 0.5 iso sits on the old skin
    X, Y, Z = np.meshgrid(*[lo[d] + (np.arange(n[d]) + 0.5) * cs for d in range(3)], indexing='ij')
    z_rel = Z - a.seat
    keep = np.zeros(n, bool)
    # the gate and the undercuts stay open: air with the head's own rock above it in its column (an overhang's shadow) never fills
    # (r2 without this: accretion fed from below closed the swim-through gate and the arch read as one blob)
    O = R > 0.5; above = np.flip(np.maximum.accumulate(np.flip(O, 2), 2), 2)
    keep |= (~O) & above
    for b in (json.loads(a.keep) if a.keep else []):
        keep |= (X > b[0]) & (Y > b[1]) & (Z > b[2]) & (X < b[3]) & (Y < b[4]) & (Z < b[5])
    # 2. waterline: above the surface the head is planed back (wave and bioerosion notch, a microatoll top), soft over 0.35 m
    wl = a.water + 0.15 * fbm3(X, Y, Z * 0, 1.6, a.seed + 3, 2)
    if a.plane: R = R * (1 - sm((z_rel - (wl - 0.25)) / 0.35))
    # 3. accretion (rock_wall stage 4): gains in air next to rock, weighted by where the feeding rock is (below 1.0, side 0.3,
    #    above 0.1) and how open it is (convex first); light falls with depth; patchy recruitment (fbm) makes lobes, not a coat
    W = {(0,0,-1): 1.0, (0,0,1): 0.1, (1,0,0): 0.3, (-1,0,0): 0.3, (0,1,0): 0.3, (0,-1,0): 0.3}
    light = np.exp(-(a.water - np.clip(z_rel, 0, a.water)) / 6.0) * sm(z_rel / 0.4)   # above the surface: full light (the roof)
    recruit = sm(0.5 + 1.2 * fbm3(X, Y, Z, 1.4, a.seed + 81, 2))
    for st in range(a.steps):
        op = openness(R); P = np.pad(R, 1); Po = np.pad(op, 1); g = np.zeros_like(R)
        for (dx, dy, dz), w in W.items():   # neighbour holding the feeding rock: rock at -dz (below) feeds up, etc.
            sl = (slice(1 - dx, P.shape[0] - 1 - dx), slice(1 - dy, P.shape[1] - 1 - dy), slice(1 - dz, P.shape[2] - 1 - dz))
            fr = P[sl]; fo = Po[sl]; g += np.where(fr > 0.5, w * fo, 0.0)
        gain = np.where((R < 1) & ~keep, light * recruit * np.minimum(1, g / 0.45) ** 1.5, 0.0)
        R = np.minimum(1.0, R + a.rate * gain).astype(np.float32)
        if a.plane: R = R * (1 - sm((z_rel - (wl - 0.05)) / 0.3))   # nothing grows past the surface
    # 4. one smoothing (rock_wall o.smooth) -> rounded masses; the iso surface; same triangle budget as the source
    R = ndimage.gaussian_filter(R, a.smooth)
    # (no clamp of keep after smoothing: r3 clamped it to 0.3 and drew vertical curtains at the overhang-shadow edges)
    v, f, _, _ = measure.marching_cubes(R, 0.5, spacing=(cs, cs, cs))
    v = v + lo + 0.5 * cs
    target = len(m.faces); ratio = max(0.0, 1 - target / max(1, len(f)))
    v2, f2 = fast_simplification.simplify(v.astype(np.float32), f.astype(np.int32), ratio)
    out = trimesh.Trimesh(v2, f2[:, ::-1] if False else f2, process=True)
    trimesh.repair.fix_normals(out)
    out.export(a.out)
    print(json.dumps({'in_tris': len(m.faces), 'iso_tris': len(f), 'out_tris': len(out.faces), 'watertight': bool(out.is_watertight),
                      'bounds': out.bounds.round(2).tolist(), 'grid': n.tolist(), 's': round(time.time() - t0, 1)}))

if __name__ == '__main__':
    main()
