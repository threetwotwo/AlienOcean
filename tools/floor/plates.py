"""plates 0.1.0: limestone pavement as its own geometry (floor round 7, Fable method answer 14 Dec: the pavement must be a real riser with a
contact shadow, not a tint on the sand heightfield), plus flattened angular-soft rubble pieces.

plan_plates(G, mask, rng, keep_out) -> list of shapely Polygons: the hard-thresholded plan, its outline bitten (4-8 cm at 0.3 m), corners
    rounded (8 cm morphological open), split by jittered Voronoi into plates of 0.7-2 m with cracks 5-9 cm wide (no crack through keep_out).
plate_mesh(poly, ztop, rng, col_fn) -> V, F, C: a plate's section: buried foot ring, a 1.8 cm undercut at the sand line, a riser, a 2-segment
    bevel (~2 cm), and a Delaunay top at 2.5 cm carrying its tilt, shallow pits (rock) and dishes (sand pools).
poly_block(r, L, thick) -> V, F: a soft-min polyhedron (two tilted faces + 4-6 sides), the boulders' soft radius at ~10 % of L.
"""
import math
import numpy as np


def _noise1(s, rng, lam):
    """1-D noise along arc length s (m), ~unit amplitude, wavelengths around lam"""
    out = np.zeros_like(s)
    for k, w in enumerate((1.0, 0.57, 0.33)):
        out += w * np.sin(2 * math.pi * s / (lam * w) + rng.uniform(0, 6.3))
    return out / 1.9


def _resample(ring, step):
    ring = np.asarray(ring)
    seg = np.r_[0, np.cumsum(np.hypot(*np.diff(ring, axis=0).T))]
    n = max(8, int(seg[-1] / step))
    t = np.linspace(0, seg[-1], n, endpoint=False)
    return np.c_[np.interp(t, seg, ring[:, 0]), np.interp(t, seg, ring[:, 1])], t


def _normals(P):
    d = np.roll(P, -1, 0) - np.roll(P, 1, 0); d /= np.linalg.norm(d, axis=1, keepdims=True) + 1e-9
    return np.c_[d[:, 1], -d[:, 0]]          # outward for a CCW ring


def plan_plates(G, mask, rng, keep_out=None, bite=(0.04, 0.08), lam=0.3, open_r=0.08, plate=(1.4, 2.2), crack=(0.03, 0.06), min_area=0.15):
    from shapely.geometry import Polygon, MultiPoint, LineString
    from shapely.ops import voronoi_diagram, unary_union
    from shapely.geometry.polygon import orient
    from skimage import measure
    polys = []
    for c in measure.find_contours(np.pad(mask.astype(float), 1), 0.5):
        xy = np.c_[G.x0 + (c[:, 1] - 1) * G.r, G.y0 + (c[:, 0] - 1) * G.r]
        if len(xy) < 8: continue
        p = Polygon(xy).buffer(0)
        if p.area < 0.3: continue
        polys.append(p)
    plan = unary_union(polys)
    plan = plan.buffer(0.25).buffer(-0.25)   # r11b: outlines within 0.5 m close into one plate (no near-touching slab clusters)
    out_plan = []
    geoms = getattr(plan, 'geoms', [plan])
    for p in geoms:
        if p.area < 0.3: continue
        # holes inside the plan are the mask's own (eg a rock foot): keep them
        ring, s = _resample(np.asarray(orient(p, 1.0).exterior.coords)[:-1], 0.025)
        amp = rng.uniform(*bite)   # r8: multi-scale broken edge (r7's single 0.3 m wave repeated as a scallop): 0.9 m swing + 0.17 m + chips
        lam_ = rng.uniform(0.6, 1.4)   # r12 (critic r11: one scallop rhythm): per-plate wavelengths, three scales
        ring = ring + _normals(ring) * (1.6 * amp * _noise1(s, rng, 2.3 * lam_) + 1.0 * amp * _noise1(s, rng, 0.9 * lam_) + 0.35 * amp * _noise1(s, rng, 0.21 * lam_))[:, None]
        q = Polygon(ring).buffer(0)   # r9 (critic r8: tan sand holes with a crisp lip): no holes; a plate runs on under a rock foot
        q = q.buffer(-open_r).buffer(open_r)       # round the corners (soft broken edges, no spikes)
        from shapely.geometry import Point
        bd = q.exterior if q.geom_type == 'Polygon' else None
        if bd is not None:
            for _ in range(0):   # r12 (critic r11: crenellated cut-outs): no edge chips
                pt = bd.interpolate(rng.uniform(0, bd.length)); q = q.difference(Point(pt.x, pt.y).buffer(rng.uniform(0.05, 0.14), 6))
            q = q.buffer(0)
        for g in getattr(q, 'geoms', [q]):
            if g.area >= 0.3: out_plan.append(g)
    if keep_out is not None and not keep_out.is_empty:   # every colony footprint (+ margin) lies inside a plate, whatever the bite took
        u_ = unary_union(out_plan + [keep_out]).buffer(0)
        out_plan = [Polygon(g.exterior) for g in getattr(u_, 'geoms', [u_]) if g.area >= 0.05]
    plates = []
    for p in out_plan:
        # Voronoi split: seeds ~1.2 m apart, jittered
        x0, y0, x1, y1 = p.bounds; sp = rng.uniform(*plate) * 0.85
        seeds = [(x, y) for x in np.arange(x0 + sp / 2, x1, sp) for y in np.arange(y0 + sp / 2, y1, sp)]
        seeds = [(x + rng.uniform(-.35, .35) * sp, y + rng.uniform(-.35, .35) * sp) for x, y in seeds]
        seeds = [s_ for s_ in seeds if p.buffer(0.2).contains(MultiPoint([s_]).geoms[0])]
        if len(seeds) < 2:
            plates.append(p); continue
        vd = voronoi_diagram(MultiPoint(seeds), envelope=p.buffer(1.0))
        edges = unary_union([LineString(np.asarray(c.exterior.coords)) for c in vd.geoms]).intersection(p)
        # natural joints wander: each crack line resampled at 3 cm and pushed +-4 cm by 1-D noise (straight Voronoi edges read as paving)
        wav = []
        for ln in getattr(edges, 'geoms', [edges]):
            if ln.geom_type != 'LineString' or ln.length < 0.05: continue
            q, t_ = _resample(np.asarray(ln.coords), 0.03) if len(ln.coords) > 1 else (None, None)
            if q is None: continue
            seg = np.asarray(ln.coords); d_ = seg[-1] - seg[0]; d_ = d_ / (np.linalg.norm(d_) + 1e-9)
            q = np.vstack([seg[0], q[1:], seg[-1]]); tt = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]
            off = 0.04 * _noise1(tt, rng, 0.35) * np.sin(np.pi * np.clip(tt / max(tt[-1], 1e-6), 0, 1))
            wav.append(LineString(q + np.c_[-d_[1], d_[0]] * off[:, None]))
        if wav: edges = unary_union(wav)
        if keep_out is not None and not keep_out.is_empty: edges = edges.difference(keep_out)
        cracks = edges.buffer(rng.uniform(*crack) / 2, cap_style=1)
        cut = p.difference(cracks).buffer(-0.01).buffer(0.01)
        for g in getattr(cut, 'geoms', [cut]):
            if g.area >= min_area: plates.append(g)
    return out_plan, plates


def plate_mesh(poly, ztop, rng, col_fn, step=0.025, foot=0.15, flow=(0.7, -0.7), lip=1.0, stepped=0.0):
    """ztop(x, y) -> top height (array). Returns V (n,3), F (m,3), C (n,3) linear colour, from col_fn(x, y, z, kind) kind 0 top 1 side"""
    from shapely.geometry.polygon import orient
    from shapely.geometry import Point
    from scipy.spatial import Delaunay
    import shapely
    from shapely.geometry import Polygon
    p = orient(poly, 1.0)
    outer, _ = _resample(np.asarray(p.exterior.coords)[:-1], step)
    nrm = _normals(outer)
    # section from the buried foot to the top edge: (inward offset m, height relative to local top m)
    # r9 (critic r8: no thickness, cut-paper outline): a SOFT ERODED LIP = a quarter-round of radius rl 2-3.6 cm (varying along the rim at
    # ~0.4 m) from the riser into the top, so the edge catches light above and shades below; undercut only on the down-current edge
    s_ = np.r_[0, np.cumsum(np.hypot(*np.diff(outer, axis=0).T))]   # arc length
    rl = lip * (0.012 + 0.012 * np.clip(0.5 + _noise1(s_, rng, 0.4) / 2, 0, 1))   # r12: lip scales with the plate's thickness (1-3x)
    th = np.linspace(0, np.pi / 2, 5)[1:]
    prof = [(0.03, -foot), (0.018, -0.045), (0.0, -0.02)] + [(None, k) for k in range(len(th))]
    fu = np.asarray(flow, float) / (np.linalg.norm(flow) + 1e-9); lee = np.clip(nrm @ fu, 0, 1)   # r14 (critic r13): undercut down-current
    under = [0.01 + 0.03 * lee, 0.004 + 0.022 * lee, 0.0] + [rl * (1 - np.cos(t_)) for t_ in th]
    dzs = [-foot, np.minimum(-0.045, -rl - 0.02), -rl - 0.004] + [-rl * (1 - np.sin(t_)) for t_ in th]
    if stepped:   # r16 (critic r15: 0.8's body): riser, one inner terrace (4-10 cm wide at half height), a second riser, hard top edge
        p_ = stepped; tw_ = 0.04 + 0.06 * np.clip(0.5 + _noise1(s_, rng, 0.6) / 2, 0, 1); h1 = p_ * (0.4 + 0.2 * np.clip(0.5 + _noise1(s_, rng, 0.9) / 2, 0, 1))
        under = [0.01 + 0.03 * lee, 0.004 + 0.02 * lee, 0.0 * lee, 0.004 + 0 * lee, tw_, tw_ + 0.003, tw_ + 0.006]
        dzs = [-foot - p_, -p_ - 0.012 + 0 * lee, -p_ + 0 * lee, -p_ + h1 - 0.002, -p_ + h1, -0.003 + 0 * lee, 0 * lee]
        prof = [None] * len(under)
    rings = [outer - nrm * np.asarray(o_)[..., None] if np.ndim(o_) else outer - nrm * o_ for o_ in under]
    zt = ztop(outer[:, 0], outer[:, 1])
    V = []; F = []; C = []
    for k in range(len(prof)):
        R = rings[k]; dz = dzs[k]; V.append(np.c_[R, zt + dz]); C.append(col_fn(R[:, 0], R[:, 1], zt + dz, 1 if k < len(prof) - 1 else 0))
    n = len(outer)
    for k in range(len(prof) - 1):
        a0, b0 = k * n, (k + 1) * n
        for i in range(n):
            j = (i + 1) % n
            F.append([a0 + i, a0 + j, b0 + j]); F.append([a0 + i, b0 + j, b0 + i])
    # top: the top-edge ring + a 2.5 cm grid inside it, Delaunay, triangles inside the ring only
    top = rings[-1]; inner = p.buffer(-(0.11 if stepped else 0.05) - step)
    x0, y0, x1, y1 = p.bounds
    gx, gy = np.meshgrid(np.arange(x0, x1, step) + rng.uniform(0, step), np.arange(y0, y1, step) + rng.uniform(0, step))
    gp = np.c_[gx.ravel(), gy.ravel()]
    if not inner.is_empty:
        gp = gp[shapely.contains_xy(inner, gp[:, 0], gp[:, 1])]
    else:
        gp = np.zeros((0, 2))
    pts = np.vstack([top, gp]); tri = Delaunay(pts)
    cen = pts[tri.simplices].mean(1)
    tp = Polygon(top, [h.coords for h in p.interiors]).buffer(0)
    keep = shapely.contains_xy(tp, cen[:, 0], cen[:, 1])
    base = len(prof) * n - n          # the top ring's vertices are already in V (last ring)
    zg = ztop(gp[:, 0], gp[:, 1]) if len(gp) else np.zeros(0)
    V.append(np.c_[gp, zg]); C.append(col_fn(gp[:, 0], gp[:, 1], zg, 0) if len(gp) else np.zeros((0, 3)))
    idx = np.r_[np.arange(base, base + n), len(prof) * n + np.arange(len(gp))]
    for s in tri.simplices[keep]:
        F.append(list(idx[s]))
    V = np.vstack(V); F = np.asarray(F); C = np.vstack(C)
    # winding: walls face out, top faces up
    a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]; nn = np.cross(b - a, c - a)
    cc = (a + b + c) / 3
    up = nn[:, 2]
    side = np.abs(nn[:, 2]) < 0.5 * np.linalg.norm(nn, axis=1)
    # outward test for side faces: away from the polygon's interior (nearest outer ring point's normal)
    from scipy.spatial import cKDTree
    kk = cKDTree(outer).query(cc[:, :2])[1]
    outward = np.einsum('ij,ij->i', nn[:, :2], nrm[kk])
    flip = np.where(side, outward < 0, up < 0)
    F[flip] = F[flip][:, ::-1]
    return V, F, C


def poly_block(r, L, thick=0.3, pexp=None):
    """soft-min polyhedron: r(n) = (sum_k max(n.p_k, 0)^p / d_k^p)^(-1/p); top/bottom tilted 5-10 deg at d = thick/2 L, 4-6 sides at
    0.35-0.5 L >= 50 deg apart, tilted +-15 deg; p by size (10 at 30 cm .. 6 at 4 cm); 3 % low-frequency noise. Returns V (z up, centred), F."""
    import trimesh
    m = trimesh.creation.icosphere(subdivisions=3 if L > 0.2 else 2); N = np.asarray(m.vertices).copy(); F = np.asarray(m.faces).copy()
    pexp = pexp or 6 + 4 * min(1.0, max(0.0, (L - 0.04) / 0.26))
    planes = []
    for sgn in (1, -1):
        t = math.radians(r.uniform(5, 10)); a = r.uniform(0, 2 * math.pi)
        planes.append((np.array([math.sin(t) * math.cos(a), math.sin(t) * math.sin(a), sgn * math.cos(t)]), thick / 2 * L))
    az = []
    while len(az) < r.randint(4, 6):
        a = r.uniform(0, 2 * math.pi)
        if all(abs((a - b + math.pi) % (2 * math.pi) - math.pi) > math.radians(50) for b in az) or len(az) > 30: az.append(a)
        if len(az) >= 6: break
    for a in az:
        t = math.radians(r.uniform(-15, 15))
        planes.append((np.array([math.cos(a) * math.cos(t), math.sin(a) * math.cos(t), math.sin(t)]), r.uniform(0.35, 0.5) * L))
    acc = np.zeros(len(N))
    for pn, d in planes:
        acc += np.maximum(N @ pn, 0) ** pexp / d ** pexp
    rad = acc ** (-1 / pexp)
    k = np.array([r.gauss(0, 1) for _ in range(3)]); k /= np.linalg.norm(k)
    rad *= 1 + 0.03 * np.cos(2.2 * (N @ k) + r.uniform(0, 6.3))
    k2 = np.array([r.gauss(0, 1) for _ in range(3)]); k2 /= np.linalg.norm(k2)
    rad *= 1 + 0.025 * np.cos(5.5 * (N @ k2) + r.uniform(0, 6.3))   # r9: weathered, not a river egg
    return N * rad[:, None], F
