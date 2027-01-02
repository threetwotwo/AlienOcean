#!/usr/bin/env python3
"""event_grow.py 0.3.0 (rock cast, 28 Dec 2026; 1 Jan 2027: a headland by its ground plan): not a rock, an EVENT: one great form grown whole, broken for real, its pieces moved to where they fell, then worn.

Gary, 28 Dec 2026: "Terrain like broken formation are getting low scores ... Any root fixes? Change in the approach or system?", "The terrain should be a character of is own. Take your breath away. Visual storytelling". Rocks made one at a time share no layer and no break, so nobody sees what happened. Here the
beds belong to the whole form: the same bands run at the same height through every piece that still stands, tilt with every piece that leans, and both faces of a break are the one surface it broke along.
Record: {"seed", "lo", "hi" (m, the place's own metres), "spine": [[y, z, half thickness, half depth, x], ...] (the form's middle line, across the way), "whole": [from, to] (the stretch of the spine no joint shaves: a bridge stays a bridge), "dip": [x, y], "thick": [thin, thick] (or "joints_at": [heights, m]), "breaks": [{"at": [x, y, z], "n": [x, y, z]}, ...] (in order along the spine), "splits" (deep tall cracks), "lobe" (how much a bed bulges, .16), "pieces": [{"move": [x, y, z],
"turn": [ax, ay, az] in degrees, "about": [x, y, z]} | null, ...] (one more than breaks; null = it is gone, crumbs now)}
Writes .npz: d (m, + inside), lo, h, and for the skin: run (its bed's number and how far up in it), fresh (1 = a break face), young (0).
usage: event_grow.py <record.json> <out.npz> [--cell .06]
"""
import argparse, json, os, sys, time
import numpy as np
from scipy import ndimage as ND
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE]
from room_grow import noise, signed


def turn(deg):
    a, b, c = np.radians(deg); X = np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]]); Y = np.array([[np.cos(b), 0, np.sin(b)], [0, 1, 0], [-np.sin(b), 0, np.cos(b)]]); Z = np.array([[np.cos(c), -np.sin(c), 0], [np.sin(c), np.cos(c), 0], [0, 0, 1]]); return Z @ Y @ X


def strata(q, thick, rng, least=0.0, base=None, at=None):      # hard beds of unlike thickness, a thin soft one between them now and then: a rhythm, never a stack of boards
    e, soft = [float(q.min()) - 1], []
    while e[-1] < q.max() + 1: s = len(soft) > 0 and not soft[-1] and rng.random() < 0.55; e.append(e[-1] + (rng.uniform(0.10, 0.22) if s else rng.uniform(*thick) * rng.choice([0.35, 0.8, 1.25, 1.9]))); soft.append(bool(s))
    if least > 0:      # two hard beds lie on each other with no soft one between: a thin one there is no bed but a fold, and three in a row hung like cloth round the foot of the door's rock (2 Jan 2027)
        k = 1
        while k < len(soft):
            if not soft[k] and not soft[k - 1] and min(e[k + 1] - e[k], e[k] - e[k - 1]) < least: del e[k], soft[k]
            else: k += 1
    if base is not None:      # one thick bed under everything, its top at this height: a big rock stands on its strongest bed, and thin ones just above the sand read as folds
        k = [j for j in range(1, len(e)) if e[j] >= base][0]; e[1:k], soft[:k] = [], [False]
    if at:      # the joints' heights said outright (m, in the middle of the form), a hand of soft stone in each: so none comes to lie just above the sand, and both sides of a gap have them where they are seen
        e, soft = [float(q.min()) - 1], []
        for a in sorted(at): w = rng.uniform(.10, .22); e += [a - w / 2, a + w / 2]; soft += [False, True]
        e.append(float(q.max()) + 1); soft.append(False)
    e = np.array(e); i = np.clip(np.searchsorted(e, q, side='right') - 1, 0, len(soft) - 1); return i.astype(np.int16), ((q - e[i]) / (e[i + 1] - e[i])).astype(np.float32), np.array(soft), np.diff(e)


def spine_body(r, h, rng, shape, X, Y, Z, y, z):      # a line across the way with a thickness, deep and high told apart
    S = np.array(r['spine'], float); s = np.linspace(0, 1, 160); k = np.linspace(0, 1, len(S)); from scipy.interpolate import PchipInterpolator as C; L = C(k, S)(s); yy, zz = np.meshgrid(y, z, indexing='ij'); g2 = ((yy[..., None] - L[:, 0]) ** 2 + (zz[..., None] - L[:, 1]) ** 2) / L[:, 2] ** 2; j = g2.argmin(-1); near = np.sqrt(g2.min(-1)).astype(np.float32); rn, rx, cx = (L[j, c].astype(np.float32) for c in (2, 3, 4)); del g2
    big, mid = noise(shape, [5.0, 5.0, 4.0], h, rng), noise(shape, [1.9, 1.9, 1.3], h, rng); p = r.get('square', 2.8)
    d = (1 - (near[None] ** p + (np.abs(X - cx[None] - 0.5 * big) / rx[None]) ** p) ** (1 / p)) * np.minimum(rn, rx)[None] * 1.05; d += r.get('big', 0.42) * big + 0.10 * mid
    # calm faces: joints that shave the bulges off. Two families, as in real cliffs, each face bowed a little; what they leave are broad planes with an edge
    az0 = r.get('joints', [0.35, 1.75]); cen = S[:, [4, 0, 1]].copy(); cen[:, 0] = S[:, 4]
    for q in range(r.get('faces', 34)):
        a = az0[q % 2] + rng.choice([0, np.pi]) + rng.normal(0, 0.16); up = rng.normal(0.0, 0.16); nn = np.array([np.cos(a), np.sin(a), up]); nn /= np.linalg.norm(nn); t = rng.uniform(0, len(S) - 1); a0_, a1_ = r.get('whole', [9, 9]); t = t if not a0_ < t < a1_ else rng.choice([rng.uniform(0, a0_), rng.uniform(a1_, len(S) - 1)]); i = int(t); c = S[i] + (S[min(i + 1, len(S) - 1)] - S[i]) * (t - i); m = np.array([c[4], c[0], c[1]]); out = (abs(nn[0]) * c[3] + np.hypot(nn[1], nn[2]) * c[2]) * rng.uniform(0.72, 0.98)
        w = np.sqrt((X - m[0]) ** 2 + (Y - m[1]) ** 2 + ((Z - m[2]) * 1.2) ** 2) - rng.uniform(1.6, 3.2) - out; cut = out - ((X - m[0]) * nn[0] + (Y - m[1]) * nn[1] + (Z - m[2]) * nn[2]) + 0.10 * mid; d = np.minimum(d, np.maximum(cut, w)).astype(np.float32)
    return d, S, big, mid


def plan_body(r, h, rng, shape, X, Y, Z, dip, m0):      # a headland: upright faces along old joints round a ground plan, and a top that is one of its own beds. A line with a thickness gives round bodies, which as a wall were mushrooms
    big, mid = noise(shape, [5.0, 5.0, 4.0], h, rng), noise(shape, [1.9, 1.9, 1.3], h, rng); w = r.get('big', 0.3); x, y = np.broadcast_arrays(X[..., 0], Y[..., 0]); d = np.full(shape, -99.0, np.float32)
    for b in r['plan']:      # {"p": [[x, y], ...] round it, "top": height at the middle of the place, "lean": m the faces fall back in each metre of height, "from": the height the plan is true at, "tilt": [x, y] of the top, its beds' own where not given, "under": its lowest bed, for a stack that will be tipped on end}
        P = np.array(b['p'], float); Q = np.roll(P, -1, 0); e = Q - P; area = (P[:, 0] * Q[:, 1] - Q[:, 0] * P[:, 1]).sum(); best = np.full(x.shape, 1e9); inn = np.zeros(x.shape, bool)
        for (ax, ay), (bx, by), (ex, ey) in zip(P, Q, e):
            t = np.clip(((x - ax) * ex + (y - ay) * ey) / (ex * ex + ey * ey), 0, 1); best = np.minimum(best, np.hypot(x - ax - t * ex, y - ay - t * ey)); c = (ay > y) != (by > y); inn ^= c & (x < ax + (y - ay) * ex / (ey if ey else 1e-9))
        side = np.where(inn, best, -best).astype(np.float32)[..., None] - b.get('lean', 0.12) * (Z - b.get('from', 0.0)) + w * big + 0.08 * mid; t = b.get('tilt', dip); top = b['top'] - t[0] * (X - m0[0]) - t[1] * (Y - m0[1]) + 0.35 * w * big - Z; d = np.maximum(d, np.minimum(side, np.minimum(top, Z - b['under'] + t[0] * (X - m0[0]) + t[1] * (Y - m0[1])) if 'under' in b else top))
    return d.astype(np.float32), np.array(r['spine'], float), big, mid


def grow(r, h=0.06, log=print):
    t0 = time.time();
    rng = np.random.default_rng(r['seed']); lo, hi = np.array(r['lo'], float), np.array(r['hi'], float); n = np.ceil((hi - lo) / h).astype(int); shape = tuple(n); x, y, z = [(lo[k] + h * np.arange(n[k])).astype(np.float32) for k in range(3)]; X, Y, Z = np.meshgrid(x, y, z, indexing='ij', sparse=True); flat = shape[:2]
    # the whole form: a line across the way with a thickness, deep and high told apart
    d, S, big, mid = plan_body(r, h, rng, shape, X, Y, Z, r.get('dip', [0.06, 0.10]), (lo + hi) / 2) if 'plan' in r else spine_body(r, h, rng, shape, X, Y, Z, y, z)
    az0 = r.get('joints', [0.35, 1.75])
    # its beds: one set for the whole form
    dip = r.get('dip', [0.06, 0.10]); m0 = (lo + hi) / 2; q = (Z + dip[0] * (X - m0[0]) + dip[1] * (Y - m0[1]) + 0.30 * noise(flat, 7.0, h, rng)[..., None] + 0.035 * noise(flat, 1.4, h, rng)[..., None]).astype(np.float32); bed, rise, soft, tk = strata(q, r.get('thick', [0.6, 1.3]), rng, r.get('least_bed', 0.0), r.get('base'), r.get('joints_at')); q = None
    st = r.get('step', 0.24); go = np.where(soft, -0.34, rng.uniform(-1, 1, len(soft)) * st).astype(np.float32); edge = -(0.05 + 0.14 * np.clip(tk, 0, 1)) * 1.0; prof = np.abs(2 * rise - 1) ** 8; vary = np.clip(0.75 + 0.5 * noise(shape, [3.2, 3.2, 1.6], h, rng), 0.15, 1.3); vary = np.where(soft[bed], np.clip(vary, 0.35, 1.2), vary); d += (go[bed] + edge[bed].astype(np.float32) * prof) * vary; ns = np.where(soft, 1, rng.choice([1, 2, 3, 4], len(soft), p=[0.15, 0.2, 0.35, 0.3])); wob = np.clip(0.5 + 0.7 * noise(shape, [2.2, 2.2, 1.0], h, rng), 0, 1); d -= (r.get('leaves', 0.12) * (ns[bed] > 1) * np.abs(2 * ((rise ** 1.15 * ns[bed]) % 1) - 1) ** 6 * wob).astype(np.float32); del vary, prof, wob      # some beds are packets of thinner ones: they tell how large the rest is
    lob = noise((shape[0], shape[1], len(soft)), [2.8, 2.8, h * 0.9], h, rng) * r.get('lobe', 0.16); d += np.take_along_axis(lob, np.broadcast_to(bed, shape).astype(np.int64), 2) * (~soft[bed]); del lob
    # joints cut each hard bed into blocks, another set in every bed; some stand back, a few are gone. Without them beds swell evenly, like cloth (two blind judges, 28 Dec)
    wd = rng.uniform(1.5, 4.4, (len(soft), 2)); ph = rng.uniform(0, 1, (len(soft), 2)); tab = r.get('blocks', 0.17) * rng.normal(size=(len(soft), 32, 32)) - r.get('gone', 0.95) * (rng.random((len(soft), 32, 32)) < r.get('lost', 0.10)); tab[soft] = 0; tab = tab.astype(np.float32); I2 = []
    for q in range(2): a = az0[q] ; c = (X - lo[0]) * np.cos(a) + (Y - lo[1]) * np.sin(a) + 0.45 * big + 0.14 * mid + 0.05 * (Z - lo[2]); I2.append(np.floor(c / wd[bed, q] + ph[bed, q]).astype(np.int16) % 32); del c
    t = tab[bed, I2[0], I2[1]]; del I2; far = np.full(shape, 9.0, np.float32)
    for b in r['breaks']: nn = np.array(b['n'], float); nn /= np.linalg.norm(nn); far = np.minimum(far, np.abs((X - b['at'][0]) * nn[0] + (Y - b['at'][1]) * nn[1] + (Z - b['at'][2]) * nn[2])).astype(np.float32)
    d += np.where(t < -0.5, t * np.clip((far - 1.5) / 2.0, 0, 1), t); del t, far      # a block gone right beside a break leaves a knob or a hook at its end
    d += (r.get('foot', 0.0) * np.clip((r.get('foot_z', -9.5) - Z) / 2.0, 0, 1.6)).astype(np.float32)      # broad below: a rock grows out of the ground, it does not stand on a keel
    # a few open joints: long, thin, stop at a soft bed
    for q in range(r.get('cracks', 9)):
        a = az0[q % 2] + rng.normal(0, 0.12); t = rng.uniform(0.3, len(S) - 1.3); i = int(t); c = S[i] + (S[i + 1] - S[i]) * (t - i); f = (X - c[4] - rng.normal(0, 0.8)) * np.cos(a) + (Y - c[0] - rng.normal(0, 0.5)) * np.sin(a) + (Z - c[1]) * rng.normal(0, 0.12) + 0.10 * mid + 0.22 * big; b0 = int(bed[tuple(np.clip(((np.array([c[4], c[0], c[1]]) - lo) / h).astype(int), 0, n - 1))]); lim = (bed >= b0 - 2) & (bed <= b0 + 2); d = np.where(lim, np.minimum(d, np.maximum(np.abs(f) - rng.uniform(0.035, 0.06), d - 0.55)), d)      # only half a metre in: the rock stays one
    # the few deep ones the record names: {"at", "n", "wide", "deep", "beds": [down, up] m from at}: a tall joint the sea has opened, it wanders and changes its width
    for b in r.get('splits', []): nn = np.array(b['n'], float); nn /= np.linalg.norm(nn); p = b['at']; f = (X - p[0]) * nn[0] + (Y - p[1]) * nn[1] + (Z - p[2]) * nn[2] + 0.16 * mid + 0.25 * big + 0.12 * np.sin(bed * 2.4); w = b.get('wide', 0.12) * np.clip(0.75 + 0.7 * noise(shape, [2.5, 2.5, 1.2], h, rng), 0.15, 1.6); e = b.get('beds', [2, 2]); d = np.minimum(d, np.maximum(np.maximum(np.abs(f) - w, d - b.get('deep', 1.0)), np.maximum(p[2] - e[0] - Z, Z - p[2] - e[1]))).astype(np.float32)
    d = signed(d > 0, h); wear = r.get('worn', 0.15); d = np.maximum(signed(signed(ND.gaussian_filter(d, 0.6) > 0, h) > wear, h) + wear, d - 0.10); d = ND.gaussian_filter(d, 1.1)      # old skin: every corner rolled by the sea
    # the breaks: rough, stepped where they cross a bed. One surface, two faces
    P = [np.full(shape, 9.0, np.float32)]; rough = (0.22 * mid + 0.22 * big + r.get('stair', 0.30) * (rng.uniform(-1, 1, len(soft))[bed]) + 0.05 * noise(shape, 0.5, h, rng)).astype(np.float32)
    F = []
    for b in r['breaks']: nn = np.array(b['n'], float); nn /= np.linalg.norm(nn); F.append((((X - b['at'][0]) * nn[0] + (Y - b['at'][1]) * nn[1] + (Z - b['at'][2]) * nn[2]) + rough).astype(np.float32))      # + on the side of the piece before it
    del rough, big, mid; out = np.full(shape, -9.0, np.float32); run = (bed + rise).astype(np.float32); OR = np.zeros(shape, np.float32); OF = np.zeros(shape, np.float32); who = np.zeros(shape, np.int8)
    for k, m in enumerate(r['pieces']):
        if m is None: continue
        a = d; fr = np.zeros(shape, np.float32)
        for sg, f in ((1, F[k]) if k < len(F) else (0, None), (-1, F[k - 1]) if k else (0, None)):
            if sg: a = np.minimum(a, sg * f); fr = np.maximum(fr, np.clip(1 - np.abs(f) / 0.16, 0, 1))
        a = signed(a > 0, h); w2 = r.get('worn_break', 0.09); a = ND.gaussian_filter(np.maximum(signed(a > w2, h) + w2, a - 0.07), 0.9)
        tn = r.get('thin', 0.45); core = signed(a > tn, h) + tn; a = np.minimum(a, core + 0.16); lab, c = ND.label(a > 0); u = np.bincount(lab.ravel()); u[0] = 0; a = np.where((lab > 0) & (lab != u.argmax()), -h, a); del lab
        if m.get('move') or m.get('turn'):      # each piece carries its beds and its break face with it
            R = turn(m.get('turn', [0, 0, 0])); ab, mv = np.array(m['about'], float), np.array(m.get('move', [0, 0, 0]), float); A = R.T; off = (A @ (lo - ab - mv) + ab - lo) / h; T = lambda q, o, cv: ND.affine_transform(q, A, off, order=o, cval=cv, mode='constant'); a2 = T(a, 1, -9.0); r2, f2 = T(run, 1, 0), T(fr, 1, 0)
        else: a2, r2, f2 = a, run, fr
        t = a2 > out; out = np.where(t, a2, out); OR = np.where(t, r2, OR); OF = np.where(t, f2, OF); who[t] = k; log('piece %d: %.0f m3' % (k, (a > 0).sum() * h ** 3))
    air, c = ND.label(out <= 0); u = np.bincount(air.ravel()); u[0] = 0; out = np.where((air > 0) & (air != u.argmax()), h, out)
    log('%.0f s, grid %s' % (time.time() - t0, shape)); return dict(d=np.clip(out, -0.6, 0.6).astype(np.float32), lo=lo, h=h, run=OR, fresh=OF, soft=soft, thick=tk, young=np.zeros(shape, np.uint8), owner=who)


def main():
    ap = argparse.ArgumentParser(); ap.add_argument('record'); ap.add_argument('out'); ap.add_argument('--cell', type=float, default=0.06); a = ap.parse_args(); np.savez(a.out, **grow(json.load(open(a.record)), a.cell))


if __name__ == '__main__': main()
