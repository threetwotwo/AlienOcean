#!/usr/bin/env python3
"""crab.py 0.2.0: every crab from one maker, on kit.py and the limbs of shrimp.py. A species is a record (records/<id>.json) read off a photograph from the front and one from above.
The maker knows what every crab has: ONE broad shell (hull) whose middle section runs hind edge, back, brow, face, mouth field, breast; eyes on stalks in the brow's corners, two pairs of small feelers between them,
two plates that close the mouth like doors, a pair of claws and the walking pairs that knee up beside the body and stand out sideways.
What only some have is a word in the record: fields (a shell drawn in panes), lip (the shell's hem stands over the flanks), tufts (bristles on the shell), clear_limbs (glass legs), a limb's hairs, a limb's flat (claws like shields),
nets (mouth limbs that carry a fan of long hairs and sweep the water), polyp (what a boxer crab holds).
usage: crab.py RECORD OUT [--seed N] [--shape]      frame, files and bones as shrimp.py; one unit = the width of the shell. Extra bones: polyp_<l|r>, polyp1..6 (its fingers in bunches), net1..5 (a mouth limb with a fan)
"""
import numpy as np
from kit import A, curve, leaf, lerp, noise, outward, sheet, ss, tube, unit, _fn
from shrimp import Shrimp, THORNS, main, side

class Crab(Shrimp):
    @property
    def SOLIDS(s): return {'thorax': ['thorax'], **({'polyp' + q: ['polyp' + q] + ['polyp%d%s' % (i, q) for i in range(1, 7)] for q in ('_l', '_r')} if 'polyp' in s.r else {'clawc' + q: ['clawc' + q, 'clawe' + q] for q in ('_l', '_r')} if s.r['limbs']['claw'].get('flat') else {})}
    def hull(s):
        """sections from left to right, each the middle one drawn in: front, back, top, low = how far it reaches at each distance from the middle"""
        from scipy.interpolate import CubicSpline
        h = s.r['hull']; mid = A(h['middle'] + h['middle'][:1], float); t = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(mid, axis=0), axis=1))]); t /= t[-1]; M = CubicSpline(t, mid, bc_type='periodic'); zc = h['belt']; F, B, T, L = (_fn(h[k]) for k in ('front', 'back', 'top', 'low')); f0, b0, t0, l0 = mid[:, 0].max(), -mid[:, 0].min(), mid[:, 1].max() - zc, zc - mid[:, 1].min(); half = h['half']
        g = np.linspace(0, 1, 721); a = np.arctan2((M(g)[:, 1] - zc) / .3, M(g)[:, 0] / .45); O = CubicSpline(g, np.stack([np.where(np.cos(a) > 0, f0, b0) * np.cos(a), np.where(np.sin(a) > 0, t0, l0) * np.sin(a)], -1))      # toward the sides the face's hollows fill to a plain egg
        def bare(u, v):
            y = np.sin(np.pi * (u - .5)); q = np.abs(y); m = M(v % 1.); m = np.stack([m[..., 0], m[..., 1] - zc], -1); o = O(v % 1.); m = m + (o - m) * ss(q, .30, .85)[..., None]; x, z = m[..., 0], m[..., 1]; edge = np.sqrt(np.clip(1 - np.clip((q - .9) / .1, 0, 1) ** 2, 0, 1))
            return np.stack([x * np.where(x > 0, F(q) / f0, B(q) / b0) * edge + h.get('shift', 0) * q ** 2, y * half, zc + h.get('sag', 0) * q ** 2 + z * np.where(z > 0, T(q) / t0, L(q) / l0) * edge], -1)
        def f(u, v):      # every field of the shell stands up a little as a cushion, the lanes between them lie deep
            P = bare(u, v); d = s.fields(P)[0]; C = A([0, 0, zc]); out = unit((P - C) * [1 / .45, 2., 1 / .25]); e = A(s.r['eye']['root']); q = np.exp(-((np.abs(P[..., 1]) - e[1]) / .075) ** 2 - ((P[..., 0] - e[0] - .03) / .10) ** 2 - ((P[..., 2] - e[2]) / .05) ** 2); up = h.get('cushion', .020) * (1 - np.exp(-np.clip(d, 0, 1) / .022)) - .045 * q      # and the eye's stalk rises from a hollow
            if 'lip' in h: up = up - h['lip'][1] * ss(zc + h['lip'][0] + h['lip'][2] * np.abs(P[..., 1] / half) ** 2 - P[..., 2], 0., .022) + .35 * h['lip'][1] * np.exp(-((P[..., 2] - zc - h['lip'][0] - h['lip'][2] * np.abs(P[..., 1] / half) ** 2 - .012) / .010) ** 2)
            return P + out * up[..., None]
        s.bare = bare; s.names = [n.strip('_') for c in ('top', 'face') for n, _ in s.r['fields'][c]] if 'fields' in s.r else []; return f
    def fields(s, P, warp=.007):
        """the shell's fields and how deep a point lies in one (0 = on the lane between two), and which: a shell's marks follow the organs under it, so they are the animal's own map (record: fields), from above (x, y) and on the face (y, z)"""
        if 'fields' not in s.r: h = s.r['hull']; no = np.zeros(P.shape[:-1], bool); return np.ones(P.shape[:-1]), np.full(P.shape[:-1], -1), no, P[..., 2] < h['belt'] + (h['lip'][0] + h['lip'][2] * (P[..., 1] / h['half']) ** 2 if 'lip' in h else -.05)
        F = s.r['fields']; w = [warp * noise(P * 6, 60 + i) for i in range(3)]; x, y, z = P[..., 0] + w[0], np.abs(P[..., 1]) + w[1], P[..., 2] + w[2]; edge = .888 - .05 * (y / .5) ** 2; front = (z < edge) & (x > .06 + .1 * (y < .3)); low = (z < .70) & ~front; best = np.full(x.shape, -1.); who = np.full(x.shape, -1); k = 0
        for c, a, b, on in (('top', x, y, ~front & ~low), ('face', y, z, front)):
            for name, q in F[c]:
                q = A(q, float); m = q.mean(0); d = None; free = name[-1] == '_'
                for p0, p1 in zip(q, np.roll(q, -1, 0)):
                    if free and c == 'top' and p0[1] <= 1e-9 and p1[1] <= 1e-9 or free and c == 'face' and p0[0] <= 1e-9 and p1[0] <= 1e-9: continue      # open to its mirror twin
                    n = A([-(p1 - p0)[1], (p1 - p0)[0]]); n /= np.linalg.norm(n) + 1e-9; n = n if (m - p0) @ n > 0 else -n; e = (a - p0[0]) * n[0] + (b - p0[1]) * n[1]; d = e if d is None else -.012 * np.logaddexp(-d / .012, -e / .012)
                d = np.where(on, d, -1.); who = np.where(d > best, k, who); best = np.maximum(best, d); k += 1
        brim = np.where((x > .05) & (y > .2), np.abs(z - edge) - .004, 1.); return np.minimum(best, brim), np.where(best > 0, who, -1), front, low
    def make(s):
        r = s.r; add, bone = s.add, s.bone; bone('root', None, (0, 0, 0)); bone('thorax', 'root', (0, 0, r['hull']['belt'])); H = s.hull(); s.shell = H
        add('hull', H, 72, 96, 'thorax', 'hull', thin=.05, dens=1.25, least=(16, 20))
        for i, (x, y, n, long, wide) in enumerate(r.get('tufts', [])):      # bristles in bunches, on whatever stands highest there
            g = np.random.default_rng(s.seed + i); U, V_ = np.meshgrid(np.linspace(.01, .99, 141), np.linspace(0, 1, 241), indexing='ij'); P, N = outward(H, U, V_); N = N * (-1 if (N * (P - P.mean((0, 1)))).sum() < 0 else 1)
            for sd in (1, -1):
                at = A([x, y * sd]) + g.normal(0, wide, (n, 2)); D = np.linalg.norm(P[None, ..., :2] - at[:, None, None], axis=-1) + 9. * (N[None, ..., 2] < .15); k = D.reshape(n, -1).argmin(1); s.hairs('tuft%d%d' % (i, sd), 'thorax', P.reshape(-1, 3)[k] - .004 * N.reshape(-1, 3)[k], N.reshape(-1, 3)[k] + [.25, .1 * sd, .9], long, (.12, .10 * sd, 0), .16, .0034)
        for sd, q in ((1, '_l'), (-1, '_r')):
            sh = (lambda n: None) if sd > 0 else (lambda n: n + '_l')
            e = r['eye']; e0, e1 = side(e['root'], sd), side(e['at'], sd); rr = e['r']; d = unit(e1 - e0); bone('eye' + q, 'thorax', e0); full = np.linalg.norm(e1 - e0) + rr; h = 1 - 2 * rr / full
            def ball(t, rr=rr, full=full, h=h): x = np.clip((t - h) * full, 0, 2 * rr); return np.where(t < h + .10 * rr / full, 0, np.sqrt(np.clip(rr ** 2 - (x - rr) ** 2, 1e-9, None)))
            stalk = lambda t, rr=rr, h=h: rr * lerp(*e['stalk'], ss(t, .2 * h, h + .1)); add('eye' + q, tube([e0, lerp(e0, e1, .5) + [0, 0, .01], e1 + d * rr], lambda t, b=ball, k=stalk, h=h, rr=rr, full=full: np.where(t < h + .55 * rr / full, np.maximum(k(t), b(t)), b(t)), None, (0, 0, 1), 2., (.05, 1e-4)), 44, 28, 'eye' + q, 'eye', eye=lambda u, v, h=h, rr=rr, full=full: ss(u, h + .50 * rr / full, h + .62 * rr / full), dens=2.6, least=(8, 7), ball=(e1, d), info=dict(sd=sd, c=e1, r=rr, ax=d, edge=h + .55 * rr / full))
            # small feelers: the inner pair folded and flicking, the outer a hair
            f = r['antennule']; rad = f['r']; nm = ['feeler', 'feelerb', 'feelerc']
            for j, n, fn, span, L, _ in s.limb('feeler', sd, nm, f['line'], [(rad[j], rad[j + 1]) for j in range(3)], 'feeler'): add(n, fn, 8, 10, n, 'feeler', share=sh(nm[j]), thin=.4, dens=.8, info=dict(span=A(span) / L))
            f = r['antenna']; a, b = (side(p, sd) for p in f['foot']); bone('horn' + q, 'thorax', a); add('hornfoot' + q, tube([a, lerp(a, b, .5), b], f['r'], ends=(.3, .3)), 8, 12, 'horn' + q, 'horn', share=sh('hornfoot'), dens=.8); s.whip('whipd', sd, f['whip']['line'], f['whip']['r'], 'whip', 'horn' + q, 3, sh('whipd'), 24)
            # the mouth's doors: a broad plate, and the palp that hangs from its corner
            for j, w in enumerate(r['mouth']): n = 'palp%d' % (j + 1); bone(n + q, 'thorax' if j == 0 or w.get('free') else 'palp%d%s' % (j, q), side(w['line'][0], sd)); add(n + q, tube([side(p, sd) for p in w['line']], w['r'], lambda t, w=w: _fn(w['r'])(t) * w['flat'], unit(side(w['up'], sd)), w.get('square', 2.4), (.22, .25)), 20, 20, n + q, 'palp', thin=.25, share=sh(n), dens=1.1, info=dict(j=j, n=w.get('is', 'door')))
            if 'fringe' in w: m, long = w['fringe']; c = curve([side(p, sd) for p in w['line']]); t = np.linspace(.12, .95, m); s.hairs('hair' + n + q, n + q, c(t) + A([.4, -sd, 0]) * (_fn(w['r'])(t) * .85)[:, None] * [.1, 1, 1], A([.45, -.8 * sd, -.35]), long, (.1, 0, -.3), .25, .0030)
            for key, l in r['limbs'].items():
                nm = [key + x for x in 'abcd'[:len(l['r'])]]; pts = [A(p, float) for p in l['line']]; fat = l.get('high', 1.3); clear = 'rod' if l.get('clear', r.get('clear_limbs')) else False; flat = l.get('flat', [None] * 4); info = lambda j, span, L, **k: dict(key=key, j=j, span=A(span) / L, long=L, beads=False, sd=sd, **k)
                if key[:3] == 'leg': j_ = s.rng.normal(0, .035, 2); pts[3] = pts[3] + [*j_, 0]; pts[4] = pts[4] + [*j_, 0]
                for j, n, fn, span, L, (a, b, d) in s.limb(key, sd, nm, pts, l['r'], key, high=fat, stout=True, square=l.get('square', 1.8), knee=True):
                    if j and not flat[j]: r0 = min(l['r'][j - 1][1], l['r'][j][0]); w = unit(d + unit(a - side(pts[j - 1], sd))); add('knee' + n, tube([a - w * r0 * .80, a, a + w * r0 * .80], r0 * .74, lambda t, r0=r0: 0 * t + r0 * .74 * fat, (0, 0, 1) if abs(d[2]) < .8 else (1, 0, 0), 2., (.45, .45)), 7, 12, n, 'knee', share=sh('knee' + nm[j]), thin=.5, dens=.7, least=(3, 5), clear=clear, info=info(j, span, L))      # the soft skin of the joint, in the gap between two stiff pieces
                    if flat[j]: s.shield(n, nm[j] + q, sd, sh, a, b, d, flat[j], info(j, span, L), key + 'e' + q if j == len(l['r']) - 1 else None); continue
                    add(n, fn, (16, 11, 14, 12)[j], 21, n, 'limb', share=sh(nm[j]), thin=(.2, .2, .25, .35)[j], dens=.9, least=(3, 4), clear=clear, info=info(j, span, L))
                    if l.get('hairs') and j < 4:      # long soft bristles, out of the edges of a leg, before and behind
                        m, long = l['hairs']; m = int(m * (1., .5, 1.2, .7)[j]); g = np.random.default_rng(s.seed * 7 + len(s.S)); t = g.uniform(.12, .92, m); w = np.where(g.random(m) < .5, 0., .5) + g.normal(0, .07, m); P, N = outward(fn, t, np.mod(w, 1.)); N = N * np.sign(((P - lerp(a, b, t[:, None])) * N).sum(-1).mean()); s.hairs('hair' + n, n, P - N * .003, N + .55 * d, long * np.exp(g.normal(0, .35, m)), d * .25 + [0, 0, -.10], .22, .0030)
                    if l.get('pincer') and j == len(l['r']) - 1:
                        r0 = l['r'][j][0]; out = unit(np.cross(d, [0, 1., 0])) * r0; n2 = key + 'e' + q; bone(n2, nm[j - 1] + q, a + out * .9); add(n2, tube([a + out * 1.0 - d * r0 * .5, lerp(a, b, .5) + out * 2.1, b + out * .9], [r0 * .72, r0 * .70, r0 * .45, r0 * .15], ends=(.12, .08)), 9, 9, n2, 'limb', share=sh(key + 'e'), thin=.35, dens=.8, least=(3, 4), clear=clear, info=info(j, span, L))
                h0, r0, k2 = side(pts[0], sd), l['r'][0][0], unit(side(pts[1] - pts[0], sd)); inn = side([pts[0][0] * .8, pts[0][1] - .16, pts[0][2] - .05], sd); add(key + 'hip' + q, tube([inn, lerp(inn, h0, .62) - [0, 0, .015], h0 + k2 * r0 * .9], [r0 * 1.7, r0 * 1.55, r0 * 1.1], ends=(.1, .10)), 10, 14, 'thorax', 'limb', share=sh(key + 'hip'), thin=.15, dens=.7, least=(3, 5), clear=clear, info=info(-1, (0., 0.), 1.))
            if 'nets' in r: s.net(r['nets'], sd, q, sh)
            if 'polyp' in r: s.polyp(r['polyp'], sd, q, sh)
        return s
    def shield(s, n, own, sd, sh, a, b, d, w, info, finger):
        """one piece of a limb that is a broad plate: hi, lo = how far it reaches out from its line, away from the body and toward it; thick; face = the way its upper side looks; notch = [from, to, depth], where the finger lies in the lower edge"""
        nrm = unit(side(w['face'], sd)); nrm = unit(nrm - d * (nrm @ d)); out = np.cross(nrm, d) * sd; L = np.linalg.norm(b - a); hi, lo, th, bend = _fn(w['hi']), _fn(w['lo']), _fn(w['thick']), w.get('bow', .0); ax = curve([a - d * w.get('tuck', .05), lerp(a, b, .5) + out * bend * L + nrm * w.get('arch', .02) * L, b])
        mid = leaf(ax, out, lo, hi, camber=lambda t: sd * w.get('camber', .02) * np.sin(np.pi * np.clip(t, 0, 1)), teeth_lo=(lambda t: THORNS(t, w['teeth_lo'])) if 'teeth_lo' in w else None, teeth_hi=(lambda t: THORNS(t, w['teeth_hi'])) if 'teeth_hi' in w else None)
        skin = sheet(mid, lambda u, b: th(u) * (1 - w.get('edge', .72) * np.abs(b) ** 3.4), 9, 6, face=nrm); s.add(n, skin, 34, 30, own, 'shield', thin=lambda u, v, P: .08 + .35 * ss(np.abs(np.where(v > .5, 3 - 4 * v, 4 * v - 1)), .75, 1.), share=sh(n[:-2]), dens=1.25, least=(8, 8), inner=.4, info=dict(info, skin=skin, name=n[:-2]))
        if finger and 'finger' in w:
            f = w['finger']; h0, h1 = (mid(A(p[0]), A(p[1])) for p in f['line']); c = curve([h0, lerp(h0, h1, .5) + out * f.get('bow', -.03) * L + nrm * .012, h1]); s.bone(finger, own, h0); m2 = leaf(c, out, f['lo'], f['hi'], camber=lambda t: sd * .012 * np.sin(np.pi * np.clip(t, 0, 1))); t2 = _fn(f['thick']); s.add(finger, sheet(m2, lambda u, b: t2(u) * (1 - .6 * np.abs(b) ** 2.2), 9, 6, face=nrm), 20, 18, finger, 'shield', thin=.2, share=sh(finger[:-2]), dens=1.1, least=(6, 6), inner=.4, info=dict(info, name=finger[:-2]))
    def net(s, w, sd, q, sh):
        """a mouth limb of five pieces, the first two broad like doors, with a fan of long hairs along one side and round its tip"""
        P = [side(p, sd) for p in w['line']]; n_ = len(P) - 1
        for j in range(n_):
            a, b = P[j], P[j + 1]; d = unit(b - a); n = 'net%d' % (j + 1); s.bone(n + q, 'net%d%s' % (j, q) if j else 'thorax', a); r0, r1 = w['r'][j]; fl = w['flat'][j]; f = tube([a - d * r0 * .4, lerp(a, b, .5) + unit(side(w['way'], sd)) * -.03, b + d * r1 * .5], [r0 * .75, r0 * 1.02, lerp(r0, r1, .5) * 1.12, r1 * 1.10, r1 * .8], lambda t, p=_fn([r0 * .75, r0 * 1.02, lerp(r0, r1, .5) * 1.12, r1 * 1.10, r1 * .8]), fl=fl: p(t) * fl, side(w['up'], sd), 2., (.2, .25)); s.add(n + q, f, 16, 16, n + q, 'net', share=sh(n), thin=.35, dens=.9, least=(3, 5), info=dict(j=j, sd=sd))
        # the fan: its hairs stand as evenly as spokes, from below the side it opens to, over its tip, to behind it; each a bow that hollows the fan like a hand
        g = np.random.default_rng(s.seed + 70 + (sd < 0)); c = curve(P[1:]); m = w['hairs']; k = np.linspace(0, 1, m); t = ss(k, -.35, .80) * .985; t = (t - t[0]) / (t[-1] - t[0]) * .985; way = unit(side(w['way'], sd)); up = A([0, 0, 1.]); up = unit(up - way * (up @ way)); an = np.deg2rad(lerp(*w['open'], k) + g.normal(0, .9, m))[:, None]; hair = way * np.cos(an) + up * np.sin(an); turn = up * np.cos(an) - way * np.sin(an)
        hollow = np.cross(way, up) * sd; long = w['long'] * (.62 + .38 * np.sin(np.pi * np.clip(k * .9 + .12, 0, 1)) ** .7) * np.exp(g.normal(0, .025, m)); L = np.concatenate([[0], np.cumsum([np.linalg.norm(b - a) for a, b in zip(P[1:], P[2:])])]) / c.length; bones = ['net%d%s' % (min(int(np.searchsorted(L, x, 'right')), n_ - 1) + 1, q) for x in np.clip(t, 0, .994)]; z = np.linspace(0, 1, 4)[None, :, None]
        s.hairs_at('netfan' + q, c(t)[:, None] + (hair[:, None] * z + (turn * .42 + hollow * .34)[:, None] * z ** 2) * long[:, None, None], w.get('hair_r', .0032), bones)
    def polyp(s, a, sd, q, sh):
        """the small anemone a boxer crab holds in each claw: a plump clear column that the claw pinches at its foot, a disc, and thick blunt fingers in rings round the disc's rim that lean out and curl up a little at their ends"""
        o, ax = side(a['at'], sd), unit(side(a['way'], sd)); e1 = unit(np.cross(ax, [0, 0, 1.])); e2 = np.cross(ax, e1); bone, add = s.bone, s.add; bone('polyp' + q, a['held'] + q, o); cr = a['column']; rng = np.random.default_rng(s.seed + 40 + (sd < 0)); up = a['tall']
        add('polyp' + q, tube([o - ax * up * .12, o + ax * up * .45 - A([0, 0, 1.]) * up * .05, o + ax * up], [(0, cr * .55), (.16, cr * .72), (.42, cr * 1.05), (.72, cr * .92), (.90, cr * 1.08), (1, cr * 1.0)], ends=(.2, .10)), 24, 24, 'polyp' + q, 'polyp', clear=True, soft='gel', thin=.6, share=sh('polyp'), dens=1.1, least=(5, 8), info=dict(k=0))
        top = o + ax * up * .90; k = 0
        for i in range(6): bone('polyp%d%s' % (i + 1, q), 'polyp' + q, top)
        for ring, (n, lean, long, r0) in enumerate(a['rings']):
            for i in range(n):
                w = (i + .5 * (ring % 2) + rng.normal(0, .10)) / n * 2 * np.pi; out = e1 * np.cos(w) + e2 * np.sin(w); le = np.deg2rad(lean + rng.normal(0, 6)); d = ax * np.cos(le) + out * np.sin(le); L = long * (1 + rng.normal(0, .12)); p0 = top + out * cr * lerp(.35, 1.0, ss(lean, 15, 75)) - ax * .012 * ring; bend = rng.normal(size=3) * L * a.get('wild', .06) + (ax * np.sin(le) - out * np.cos(le)) * L * a.get('curl', .16) - A([0, 0, 1.]) * L * a['hang']
                own = 'finger%d' % (k % 3); name = own if sd > 0 and k < 3 else 'f%d_%d%s' % (ring, i, q); b = 'polyp%d%s' % (int(w / (2 * np.pi) * 6) % 6 + 1, q)
                add(name, tube([p0 - d * .03, p0 + d * L * .4 - bend * .30, p0 + d * L * .75 + bend * .10, p0 + d * L + bend], [(0, r0 * .92), (.18, r0), (.50, r0 * .80), (.80, r0 * .52), (.94, r0 * .42), (1, r0 * .34)], ends=(.05, .16)), 15, 12, b, 'finger', clear=True, soft='gel', thin=lambda u, v, P: .55 + .4 * u, share=None if name == own else own, dens=1.3, least=(3, 5), info=dict(long=L)); k += 1

if __name__ == '__main__': main(Crab)
