"""Grown coat marks: Paint round 11's grown coat, ported, not rebuilt.

The record's paint.marks entries of kind "grown" (spots, maze, lines, bars, honeycomb; express "soft") grow on the body skin by
Gray-Scott reaction-diffusion while the body grows. The solver is Paint's grow_rd.js, ported from
tools/creature_sculpt/paint/proposals/grown_v1/round11/ (md5 63bee735029ff3b165dce46ea84047d7) with its maths unchanged; grow_bridge.js
hands it the maker's skin mesh and texel points through node. 5 Dec (CT5/CT6): the draw around the maths is local: the point sample,
the seeds and the noise come from the record's seed and each triangle's or point's own place, the area per point and the sub-step count
from constants and record bounds, and seeds fall only on skin the layer can grow on, so a head round no longer re-rolls the flank's
sample (a pattern still feels changed skin that borders its own zone: the reaction is one field). No mark is placed: the record gives measured biology (class, spacing_SL,
cover, zone, cells, prepattern seeds) and the pattern grows from it.

Prior work: Paint round 11 (plans/handover/paint.md NOW, critique 9 PASS WITH CONDITIONS); Turing prototype paint/proposals/turing_v1.
Ported 4 Dec: fin membranes (the fin cards join the solve as part 2, so a layer with fins true grows one pattern across body and fins,
where the record says so), budget-neutral expression (r11b, in linear-light luminance: the gaps pay for the marks so a region's
mean value is its own, not its marks'). Not ported: plan masses (r11b turned them off), scale-seated marks (seat "scale").
"""
import json
import os
import shutil
import hashlib
from concurrent.futures import ThreadPoolExecutor
import subprocess
import tempfile
import numpy as np

SLU = 100.0     # model units per SL handed to the solver: grow_rd.js hashes space in cells of its point spacing with integer keys and
                # rounds the eye's place, written for the old cage's millimetre-scale units; SL = 1 would round every eye to 0
HERE = os.path.dirname(os.path.abspath(__file__))


def grown_layers(paint_marks):
    return [m for m in (paint_marks or []) if isinstance(m, dict) and m.get('kind') == 'grown']


LAYERS_AT_ONCE = 3      # DEFAULT: solver processes side by side (half a gigabyte each)


PAINT = ('lab', 'ring_lab', 'heart', 'living', 'melt')      # a mark's own colours, and how its pigment lies (coat/pigment.py)


def grow(layers, V, F, P, form, chart, rec, cache=None, log=None, fin=None):
    """layers: record grown entries; V (n,3), F (m,3) skin triangles; P (ns,3) skin texel points, all in SL.
    fin: optional (Vf, Ff, Pf): fin card vertices, triangles and atlas texel points (SL), solved as part 2 (grow_rd's fin region) on
    layers whose record says fins true; their results follow the body's in core/ring (ns + len(Pf)).
    Returns a list per layer of dict(core, ring, cells, ringCells) with core/ring (ns,) in 0..1."""
    if not layers: return []
    laid = [bool(L.get('flecks') or L.get('plates') or L.get('horn') or L.get('stack') or L.get('rows')) for L in layers]      # (a stripe laid scale by scale, or in the rows of scales, coat/stack.py, single scales, laid by skin.flecks once the rest has grown, what hangs on bony plates, coat/plates.py, and a horn's own colour: no reaction)
    if any(laid):
        rest = iter(grow([L for L, q in zip(layers, laid) if not q], V, F, P, form, chart, rec, cache, log, fin)); n = len(P) + (len(fin[2]) if fin is not None else 0)
        return [dict(core=np.zeros(n), ring=None, cells=L.get('cells') or {}, ringCells=L.get('ring_cells') if L.get('stack') else None, cls=L.get('class', 'spots'), ms=None) if q else next(rest) for L, q in zip(layers, laid)]
    node = shutil.which('node')
    if node is None:
        if log is not None: log.append(dict(input='paint.marks (grown)', source='SKIPPED', value='node not found: grown coat needs node'))
        return []
    xs = np.linspace(0.0, float(form.XEND), 257)
    c_, a_, _ = form.sec(xs)
    # paint.js arcAt: at each station, the length along the skin round the section from its widest point to section height h
    # (signed, model units), so grown zones and the girth spacing cap measure on the skin, not in vertical shares
    HG = np.linspace(-1, 1, 65); TH = np.linspace(1e-3, np.pi - 1e-3, 721); arcH = []
    for x_ in xs:
        Q = form.loft_point(np.full(TH.shape, x_), TH); c0, a0, _ = form.sec(x_)
        hq = (Q[:, 1] - c0) / max(a0, 1e-9); al = np.r_[0, np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1))]
        iw = int(np.argmax(np.abs(Q[:, 2]))); al = al - al[iw]       # 0 at the widest point; + toward the back
        o = np.argsort(hq); arcH.append((-np.interp(HG, hq[o], al[o]) * SLU).round(5).tolist())
    E = rec['eye']
    # the skin's own vertices only: the solve is on the skin, and the cache is keyed by the mesh it gets, so work inside the mouth or the gills
    # (the cage's lining) does not grow the coat again
    V = np.asarray(V, float); F = np.asarray(F, int); used, F = np.unique(F, return_inverse=True); F = F.reshape(-1, 3); V = V[used]
    P = np.asarray(P, float); lab, plab = [1] * len(F), [1] * len(P)
    if fin is not None and len(fin[2]):
        # fin cards join the solve as part 2 (grow_rd.js: a fin triangle grows marks only on a layer with fins true, record paint.marks[].fins;
        # absent = false: bluefin trevally specks stop at the fin bases, the grouper's spots run onto its fins, both record data)
        Vf, Ff, Pf = (np.asarray(a, float) for a in fin)
        F = np.r_[F, np.asarray(Ff, int) + len(V)]; V = np.r_[V, Vf]; lab += [2] * len(Ff); plab += [2] * len(Pf); P = np.r_[P, Pf]
    job = dict(SL=SLU, V=(V * SLU).ravel().round(5).tolist(), F=F.ravel().tolist(), lab=lab,
               PV=(P * SLU).ravel().round(5).tolist(), plab=plab,
               ext=dict(x=(xs * SLU).tolist(), yc=(c_ * SLU).tolist(), up=(a_ * SLU).tolist(), lo=(a_ * SLU).tolist()),
               arc=dict(x=(xs * SLU).tolist(), h=HG.tolist(), a=arcH),
               eye=dict(u=E['x'] * SLU, y=E['y'] * SLU, z=float(E.get('z', 0.0)) * SLU, R=E['d'] / 2 * SLU),
               lm=dict(snout=0.0, eye=float(E['x']), gill=float(rec['gill_u'])), ll=None,
               layers=[{k: v for k, v in L.items() if not k.startswith('_')} for L in layers], cache=cache)
    if cache: os.makedirs(cache, exist_ok=True)
    # the same skin with the same mark grows the same pattern: each layer's answer is kept by what went into it. Its colours (PAINT) are none of the solver's business and are not told: a snapper with
    # nothing new but its paint grew every mark again, five minutes a build (26 Dec)
    for L in job['layers']:
        for k in PAINT: L.pop(k, None)
    code = b''.join(open(os.path.join(HERE, f), 'rb').read() for f in ('grow_bridge.js', 'grow_rd.js')); skin = hashlib.sha1(json.dumps({k: v for k, v in job.items() if k not in ('cache', 'layers')}).encode() + code).hexdigest()
    n_ = len(job['layers']); td = tempfile.mkdtemp(prefix='grown_'); fresh = lambda i: os.path.join(td, f'out{i}.bin')
    kept = [os.path.join(cache, 'layer_' + hashlib.sha1((skin + json.dumps(L)).encode()).hexdigest()[:20]) + '.bin' if cache else fresh(i) for i, L in enumerate(job['layers'])]
    todo = [i for i in range(n_) if not os.path.exists(kept[i] + '.json')]
    if todo:
        jf = os.path.join(td, 'job.json')
        with open(jf, 'w') as f: json.dump(job, f)
        def one(i):      # (kept as soon as it is done, so a build that is stopped half way loses only what was growing; the words last: a file with its .json is whole)
            r = subprocess.run([node, '--max-old-space-size=8192', os.path.join(HERE, 'grow_bridge.js'), jf, fresh(i), str(i)], capture_output=True, text=True)
            if r.returncode == 0 and kept[i] != fresh(i): shutil.move(fresh(i), kept[i]); shutil.move(fresh(i) + '.json', kept[i] + '.json')
            return r
        with ThreadPoolExecutor(min(LAYERS_AT_ONCE, len(todo))) as ex: R = list(ex.map(one, todo))
        for r in R:
            if r.returncode != 0: raise RuntimeError('grown coat solver failed: ' + r.stderr[-2000:])
    out = []; ns = len(P); notes = []
    for f in kept:
        q = json.load(open(f + '.json')); m = q['layers'][0]; raw = np.fromfile(f, np.float32); notes += q['notes']
        out.append(dict(core=raw[:ns].astype(float), ring=raw[ns:2 * ns].astype(float) if m['ring'] else None, cells=m['cells'], ringCells=m['ringCells'], cls=m['cls'], ms=m['ms']))
    if log is not None:
        for n_ in notes: log.append(dict(input='paint.marks (grown)', source='NOTE', value=n_))
    shutil.rmtree(td, ignore_errors=True)
    return out


LUM = np.array([0.2126, 0.7152, 0.0722])     # linear-light luminance (Rec. 709)


LOWPASS_POINTS, LOWPASS_CELLS = 1 << 21, 1 << 22      # at a time: a trevally's 16 million skin points all at once took 5 GB beside the build's own, and one grid fine enough for a thin line over the whole
                                                    # fish 5 GB again (three builds stopped for lack of memory, 25 Dec)


BLOCK = 40           # NUM: cells a side of the blocks a mark's blur is worked in
FLAT = 1e-6          # NUM: a field that changes less than this over a block and its neighbours is itself after the blur


def lowpass_borders(P, val, lo, cs, reach=7):
    """lowpass() of a field that is flat over most of the skin, as a mark's cover is: only the blocks where it changes are blurred, each as the whole grid would have it.
    (Every mark was blurred over the whole fish at the size of a scale: seven minutes of a moorish idol's build, 25 Dec.) None = it changes nearly everywhere, or the grid is small."""
    from scipy.ndimage import gaussian_filter, map_coordinates, maximum_filter, minimum_filter
    b = np.floor((P.astype(float) - lo) / (cs * BLOCK)).astype(np.int64); n = b.max(0) + 1
    if n.prod() < 64 or n.prod() > 4e7: return None
    k = (b[:, 0] * n[1] + b[:, 1]) * n[2] + b[:, 2]; order = np.argsort(k, kind='stable'); ks = k[order]; at = np.flatnonzero(np.r_[True, ks[1:] != ks[:-1]]); held = ks[at]; ends = np.r_[at[1:], len(ks)]; v = val[order]
    hi, low = np.full(n.prod(), -np.inf), np.full(n.prod(), np.inf); hi[held] = np.maximum.reduceat(v, at); low[held] = np.minimum.reduceat(v, at)
    live = (maximum_filter(hi.reshape(n), 3, mode='constant', cval=-np.inf) - minimum_filter(low.reshape(n), 3, mode='constant', cval=np.inf)).ravel()[held] > FLAT
    if live.mean() > 0.5: return None
    run = dict(zip(held.tolist(), zip(at.tolist(), ends.tolist()))); out = np.array(val, float); c = np.array([[i, j, l] for i in (-1, 0, 1) for j in (-1, 0, 1) for l in (-1, 0, 1)]); shp = (BLOCK + 2 * reach + 2,) * 3; step = np.array([shp[1] * shp[2], shp[2], 1])
    for h in held[live]:
        q = np.array(np.unravel_index(h, n)); m = q + c; m = m[((m >= 0) & (m < n)).all(1)]; o = q * BLOCK - reach
        near = np.concatenate([order[slice(*run[i])] for i in np.ravel_multi_index(m.T, n).tolist() if i in run]); g = (P[near].astype(float) - lo) / cs - o; i0 = np.floor(g).astype(int); keep = ((i0 >= 0) & (i0 < BLOCK + 2 * reach + 1)).all(1); g, i0, w0 = g[keep], i0[keep], val[near[keep]]
        t = g - i0; base = i0 @ step; A = np.zeros(int(np.prod(shp))); W = np.zeros(len(A))
        for e in np.ndindex(2, 2, 2): w = np.prod(np.where(e, t, 1 - t), 1); i = base + step @ e; A += np.bincount(i, w * w0, len(A)); W += np.bincount(i, w, len(W))
        A = gaussian_filter(A.reshape(shp), 2, truncate=3); W = gaussian_filter(W.reshape(shp), 2, truncate=3); mine = order[slice(*run[int(h)])]; r = ((P[mine].astype(float) - lo) / cs - o).T
        out[mine] = map_coordinates(A, r, order=1) / np.maximum(map_coordinates(W, r, order=1), 1e-9)
    return out


def lowpass(P, val, sig):
    """Gaussian low-pass of per-point values over the skin points (paint.js r11 lowpassPts): splat to a 3D grid of sig/2 cells, blur
    sigma 2 cells, read back trilinear, normalised by the splatted weight so only skin points count. P (n,3) SL, sig in SL.
    Worked from snout to tail in slices of one and the same grid, each with the blur's reach on both sides, so a slice reads what the whole grid would give."""
    from scipy.ndimage import gaussian_filter, map_coordinates
    P = np.asarray(P); val = np.broadcast_to(np.asarray(val, float), len(P)); lo = P.min(0).astype(float); cs = sig / 2
    few = lowpass_borders(P, val, lo, cs)
    if few is not None: return few
    reach = 7      # (cells: the blur is cut at 3 sigma = 6, a point feeds its cell's two sides)
    n = np.floor((P.max(0) - lo) / cs).astype(int) + 1; wide = max(4 * reach, LOWPASS_CELLS // int((n[1] + 2 * reach) * (n[2] + 2 * reach))); X = np.floor((P[:, 0].astype(float) - lo[0]) / cs).astype(np.int32)
    place = lambda q: (P[q].astype(float) - lo) / cs; parts = lambda i: [i[k:k + LOWPASS_POINTS] for k in range(0, len(i), LOWPASS_POINTS)]; out = np.empty(len(P))
    for x0 in range(0, n[0], wide):
        mine = np.where((X >= x0) & (X < x0 + wide))[0]
        if not len(mine): continue
        near = np.where((X >= x0 - reach) & (X < x0 + wide + reach))[0]; ends = [(np.floor(g.min(0)), np.floor(g.max(0))) for g in map(place, parts(near))]
        o = np.min([e[0] for e in ends], 0) - reach; shp = tuple((np.max([e[1] for e in ends], 0) - o).astype(int) + reach + 2); step = np.array([shp[1] * shp[2], shp[2], 1]); A = np.zeros(int(np.prod(shp))); W = np.zeros(len(A))
        for q in parts(near):
            g = place(q) - o; i0 = np.floor(g).astype(int); t = g - i0; at = i0 @ step
            for a in (0, 1):
                for b in (0, 1):
                    for c in (0, 1):
                        w = (t[:, 0] if a else 1 - t[:, 0]) * (t[:, 1] if b else 1 - t[:, 1]) * (t[:, 2] if c else 1 - t[:, 2]); k = at + step @ (a, b, c)
                        A += np.bincount(k, w * val[q], len(A)); W += np.bincount(k, w, len(W))
        A = gaussian_filter(A.reshape(shp), 2, truncate=3); W = gaussian_filter(W.reshape(shp), 2, truncate=3)
        for q in parts(mine): g = (place(q) - o).T; out[q] = map_coordinates(A, g, order=1) / np.maximum(map_coordinates(W, g, order=1), 1e-9)
    return out


def budget(col, a, cm, P, local_SL=0.03, region_SL=0.12):
    """r11b budget-neutral expression (Paint 21 Nov, advisor HP-PAINT-3 2.4; critique 9): real chromatophores leave the gaps to form the
    marks, so a region's mean value is the region's, not its marks'. With local cover c (marks low-passed at the squint scale) and the
    region's expected cover ce (at the region scale), the gap luminance is (Y(target) - c Ym) / (1 - c), Y(target) = (1 - ce) Yg + ce Ym:
    clumps at the squint scale are paid for by the gaps, a finer tier cannot change the squint, a region's own cover keeps its tone.
    Luminance only: the gap keeps its hue (forcing hue put yellow in the angelfish's blue gaps, r11b). Linear RGB in and out."""
    c = np.minimum(0.97, lowpass(P, a, local_SL)); ce = np.minimum(0.97, lowpass(P, a, region_SL))
    Yg = col @ LUM; Ym = float(np.asarray(cm) @ LUM)
    Yt = np.clip(((1 - ce) * Yg + ce * Ym - c * Ym) / (1 - c), 0.003, 0.95)
    k = np.where((c > 0.005) | (ce > 0.005), Yt / np.maximum(Yg, 1e-6), 1.0)
    out = col * k[:, None]
    over = out.max(1) > 1                     # a gap lifted past white: keep the hue's value by mixing toward white instead of clipping
    if over.any():
        o = out[over]; m = o.max(1, keepdims=True); y = Yt[over][:, None]; base = o / m; yb = base @ LUM
        f = np.clip((y[:, 0] - yb) / np.maximum(1 - yb, 1e-6), 0, 1)[:, None]; out[over] = base + (1 - base) * f
    return out


def mark_rgb(L, g, cells_rgb):
    """the marks' colour: the record's measured Lab (paint.marks[].lab, a pooled white-balanced photo read) beats the cell stand-in, as the
    ground does (#228); else the layer's cells."""
    if L.get('lab'):
        from ..record import lab_to_lin
        return np.asarray(lab_to_lin(L['lab']), float)
    return np.asarray(cells_rgb(g['cells']), float)


def paint(col, grown, cells_rgb, P=None, layers=None):
    """lay each grown layer over the ground: ring cells first, then the core cells, by their coverage (soft pigment). With the skin points
    P, soft layers are budget-neutral first (record budget false = the old add-over)."""
    col = np.array(col, float, copy=True)
    for li, g in enumerate(grown):
        L = (layers or [{}] * len(grown))[li]
        # budget default on for unoriented classes only: a bar or line is itself the big value shape, and paying for it locally lit a pale
        # halo beside every damsel bar (critique 4 Dec); record budget true/false overrides
        bud = L.get('budget', g.get('cls') not in ('bars', 'lines'))
        if P is not None and L.get('express') == 'soft' and bud is not False and (g['cells'] or L.get('lab')):
            a = np.maximum(g['core'], g['ring'] if g['ring'] is not None else 0)
            col = budget(col, a, mark_rgb(L, g, cells_rgb), P, float(L.get('budget_SL', 0.03)), float(L.get('budget_region_SL', 0.12)))
        if g['ring'] is not None and g['ringCells']:
            from ..record import lab_to_lin
            a = np.clip(g['ring'], 0, 1)[:, None]; col = col * (1 - a) + np.asarray(lab_to_lin(L['ring_lab']) if L.get('ring_lab') else cells_rgb(g['ringCells']), float)[None, :] * a      # (ring_lab: the line's colour as read on a living fish)
        if g['cells'] or L.get('lab'):
            a = np.clip(g['core'], 0, 1)[:, None]
            if g.get('own_rgb') is not None: col = col * (1 - a) + (hearted(L, g, mark_rgb(L, g, cells_rgb), P, g['own_rgb']) if L.get('heart') and P is not None else g['own_rgb']) * a      # (record living: a colour at every point, coat/pigment.lay)
            elif L.get('_pigment'):      # (style marks, creature_maker/ao_style.py) a pigment filter over the coat it lies on
                col = col * (1 - a + a * pigment_filter(L['_pigment'], mark_rgb(L, g, cells_rgb))[None, :])
            else:
                col = col * (1 - a) + (hearted(L, g, mark_rgb(L, g, cells_rgb), P) if L.get('heart') and P is not None else np.asarray(mark_rgb(L, g, cells_rgb))[None, :]) * a
    return col


PATCH_TOSS = 0.4      # ESTIMATE from three photos of living sergeant majors: how far one scale strays from the scales round it, against the drift of the patches
PATCH_EDGE = 1.0       # ESTIMATE from the same: over this much of the drift a scale is in between, neither the mark's colour nor the heart's


def scale_patches(P, ids, wide, up=0.0, seed=0):
    """how much of the heart's colour each point of a mark takes, 0..1, where large scales carry the mark (record layer heart: patch, how wide a patch is, SL; up: how much more of it lies towards the back).
    A sergeant major's bar is blue plates that go black in ragged patches, scale by scale, and more so up its back; black in the middle and blue along its rim it was an airbrushed glow (blind judge 28,
    27 Dec). ids: the scale at each of a point's sub-points: a whole scale takes one value; None (a fin has none): the slow drift alone."""
    from scipy.special import ndtri
    from .skin import _toss, field, smooth
    v = field(P, 401 + seed, wide / np.pi); v = (v - v.mean()) / max(float(v.std()), 1e-9); lo, hi = np.percentile(P[:, 1], [2, 98]); v = v + up * np.clip(2 * (P[:, 1] - lo) / max(hi - lo, 1e-9) - 1, -1, 1)
    if ids is None: return smooth(-PATCH_EDGE, PATCH_EDGE, v)
    u, k = np.unique(np.concatenate(ids), return_inverse=True); k = k.reshape(len(ids), -1); n = np.bincount(k.ravel(), minlength=len(u)); mean = np.bincount(k.ravel(), np.tile(v, len(ids)), len(u)) / n
    one = smooth(-PATCH_EDGE, PATCH_EDGE, mean + PATCH_TOSS * ndtri(np.clip(_toss(u, 401 + seed), 0.03, 0.97)))
    return one[k].mean(0)      # (at a scale's edge a point lies in two: their mean, so the edge is soft by one texel)


MELT_STRAY = 0.10, 0.09      # ESTIMATE from two photos of living sergeant majors: how far the drift along the skin and one scale by itself stray from the even way down


def melted(P, hs, ids, down, seed=0):
    """how much of the heart's colour each point of a mark takes, 0..1, where it gives way on the way down the flank (record layer heart: down [height with none of it, height with all of it], in half
    depths). A sergeant major's bar is black at the back and turns to deep blue over the flank, one scale hardly darker than the next: blue and black plates side by side were a chequered patchwork
    (three blind judges, 26 and 27 Dec). hs: each point's height; None (a fin has none): half way."""
    from scipy.special import ndtri
    from .skin import _toss, field, smooth
    if hs is None: return np.full(len(P), 0.5)
    v = field(P, 431 + seed, 0.02); v = (np.asarray(hs) - down[0]) / (down[1] - down[0]) + MELT_STRAY[0] * (v - v.mean()) / max(float(v.std()), 1e-9)
    if ids is not None: v = v + MELT_STRAY[1] * np.mean([ndtri(np.clip(_toss(np.asarray(S), 433 + seed), 0.03, 0.97)) for S in ids], axis=0)
    return smooth(0, 1, v)


def hearted(L, g, m, P, own=None):
    """the colour of a mark at each point where its middle is of another colour than its edge (record layer heart: lab, rim_SL: how far in from the edge it takes over): a moon wrasse's
    magenta patches are violet and duller inside, with a coral line round them. One flat colour in a hard outline was camouflage (both blind judges, 25 Dec)."""
    from scipy.spatial import cKDTree
    from ..record import lab_to_lin
    patch, down = L['heart'].get('patch'), L['heart'].get('down'); patch = patch or down; on = np.asarray(g['core']) > (0.02 if patch else 0.5); out = np.repeat(np.asarray(m, float)[None, :], len(P), 0)
    if not on.any() or (on.all() and not patch): return out if own is None else own
    ids = None if g.get('ids') is None else [np.asarray(S)[on] for S in g['ids']]
    if down: w = melted(P[on], None if g.get('hs') is None else np.asarray(g['hs'])[on], ids, down)
    elif patch: w = scale_patches(P[on], ids, float(patch), float(L['heart'].get('up', 0.0)))
    else: d = cKDTree(P[~on]).query(P[on], workers=-1)[0]; rim = float(L['heart'].get('rim_SL', 0.008)); w = np.clip(d / rim - 0.4, 0, 1); w = w * w * (3 - 2 * w)
    if L['heart'].get('run'):      # it holds along the fish up to here and has given way to the mark's own colour there (SL: a moon wrasse's bands are violet pink round the eye and coral where they end on the gill cover)
        s0, s1 = L['heart']['run']; q = np.clip((P[on][:, 0] - s0) / (s1 - s0), 0, 1); w = w * (1 - q * q * (3 - 2 * q))
    if L['heart'].get('streak'):      # its cells stand in streaks across the run of a stripe (a bluestripe snapper's close up: pale and deep blue side by side), this wide (SL)
        from .skin import grid_noise
        q = P[on]; k = float(L['heart']['streak']); w = w * np.clip(0.55 + 0.75 * grid_noise(23)(q[:, 0] / k + np.where(q[:, 2] >= 0, 0.0, 53.0), q[:, 1] / (3 * k)), 0, 1)
    w = w[:, None]
    heart = np.asarray(lab_to_lin(L['heart']['lab']), float)[None, :]
    if own is not None:      # (record living: each cell keeps the tone it has beside its neighbours, in the heart's colour as in the mark's own: `own`, a colour at every point)
        from .skin import to_lab, to_rgb
        t = to_lab(own[on]) - to_lab(np.asarray(m, float).reshape(1, 3)) + to_lab(heart); t[:, 0] = np.clip(t[:, 0], 2, 100); heart = to_rgb(t); out = own.copy()
    out[on] = out[on] * (1 - w) + heart * w; return out


def pigment_filter(pg, m):
    """a mark drawn as pigment in the skin (melanophores over the coat, style marks): the coat under it x this RGB filter, of
    luminance T and its hue leaning `tint` to the mark's measured colour m (linear RGB)."""
    m = np.asarray(m, float); h = m / max(float(m @ LUM), 1e-6)
    f = 1 - float(pg.get('tint', 0.0)) + float(pg.get('tint', 0.0)) * h
    f = f / max(float(f @ LUM), 1e-6) * float(pg['T'])
    return np.clip(f, 0, 1)
