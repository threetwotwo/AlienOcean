"""Grown coat marks: Paint round 11's grown coat, ported, not rebuilt.

The record's paint.marks entries of kind "grown" (spots, maze, lines, bars, honeycomb; express "soft") grow on the body skin by
Gray-Scott reaction-diffusion while the body grows. The solver is Paint's grow_rd.js, copied unchanged from
tools/creature_sculpt/paint/proposals/grown_v1/round11/ (md5 63bee735029ff3b165dce46ea84047d7); grow_bridge.js hands it the
maker's skin mesh and texel points through node. No mark is placed: the record gives measured biology (class, spacing_SL,
cover, zone, cells, prepattern seeds) and the pattern grows from it.

Prior work: Paint round 11 (plans/handover/paint.md NOW, critique 9 PASS WITH CONDITIONS); Turing prototype paint/proposals/turing_v1.
Not ported yet: plan masses (r11b turned them off), budget-neutral expression in cell space (here the marks blend over the ground
in linear RGB by their core), fin membranes (the maker's fins are separate meshes), scale-seated marks (seat "scale").
"""
import json
import os
import shutil
import subprocess
import tempfile
import numpy as np

SLU = 100.0     # model units per SL handed to the solver: grow_rd.js hashes space in cells of its point spacing with integer keys and
                # rounds the eye's place, written for the old cage's millimetre-scale units; SL = 1 would round every eye to 0
HERE = os.path.dirname(os.path.abspath(__file__))


def grown_layers(paint_marks):
    return [m for m in (paint_marks or []) if isinstance(m, dict) and m.get('kind') == 'grown']


def grow(layers, V, F, P, form, chart, rec, cache=None, log=None):
    """layers: record grown entries; V (n,3), F (m,3) skin triangles; P (ns,3) skin texel points, all in SL.
    Returns a list per layer of dict(core, ring, cells, ringCells) with core/ring (ns,) in 0..1."""
    if not layers: return []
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
    job = dict(SL=SLU, V=(np.asarray(V) * SLU).ravel().round(5).tolist(), F=np.asarray(F, int).ravel().tolist(), lab=[1] * len(F),
               PV=(np.asarray(P) * SLU).ravel().round(5).tolist(), plab=[1] * len(P),
               ext=dict(x=(xs * SLU).tolist(), yc=(c_ * SLU).tolist(), up=(a_ * SLU).tolist(), lo=(a_ * SLU).tolist()),
               arc=dict(x=(xs * SLU).tolist(), h=HG.tolist(), a=arcH),
               eye=dict(u=E['x'] * SLU, y=E['y'] * SLU, z=float(E.get('z', 0.0)) * SLU, R=E['d'] / 2 * SLU),
               lm=dict(snout=0.0, eye=float(E['x']), gill=float(rec['gill_u'])), ll=None,
               layers=[{k: v for k, v in L.items() if not k.startswith('_')} for L in layers], cache=cache)
    if cache: os.makedirs(cache, exist_ok=True)
    td = tempfile.mkdtemp(prefix='grown_')
    jf, of = os.path.join(td, 'job.json'), os.path.join(td, 'out.bin')
    with open(jf, 'w') as f: json.dump(job, f)
    r = subprocess.run([node, '--max-old-space-size=8192', os.path.join(HERE, 'grow_bridge.js'), jf, of], capture_output=True, text=True)
    if r.returncode != 0: raise RuntimeError('grown coat solver failed: ' + r.stderr[-2000:])
    meta = json.load(open(of + '.json')); raw = np.fromfile(of, np.float32); ns = len(P)
    out = []
    for i, m in enumerate(meta['layers']):
        out.append(dict(core=raw[(2 * i) * ns:(2 * i + 1) * ns].astype(float), ring=raw[(2 * i + 1) * ns:(2 * i + 2) * ns].astype(float) if m['ring'] else None,
                        cells=m['cells'], ringCells=m['ringCells'], cls=m['cls'], ms=m['ms']))
    if log is not None:
        for n_ in meta['notes']: log.append(dict(input='paint.marks (grown)', source='NOTE', value=n_))
    shutil.rmtree(td, ignore_errors=True)
    return out


def paint(col, grown, cells_rgb):
    """lay each grown layer over the ground: ring cells first, then the core cells, by their coverage (soft pigment)."""
    col = np.array(col, float, copy=True)
    for g in grown:
        if g['ring'] is not None and g['ringCells']:
            a = np.clip(g['ring'], 0, 1)[:, None]; col = col * (1 - a) + np.asarray(cells_rgb(g['ringCells']))[None, :] * a
        if g['cells']:
            a = np.clip(g['core'], 0, 1)[:, None]; col = col * (1 - a) + np.asarray(cells_rgb(g['cells']))[None, :] * a
    return col
