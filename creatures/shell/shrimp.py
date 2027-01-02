#!/usr/bin/env python3
"""shrimp.py 0.2.0: every shrimp from one maker. A species is a record (records/<id>.json): its outline read off a side photograph, widths from above, the lines and thickness of its limbs.
The maker knows what every caridean shrimp has, and in which order it lies: back shell with rostrum, six tail plates of which the SECOND lies over the first and the third, tail fan of five blades, stalked eyes,
two pairs of feelers (the first with two whips, the second with one and a broad scale), mouth limbs, two clawed pairs, three walking pairs, swimmerets.
usage: shrimp.py RECORD OUT [--seed N] [--shape]  -> OUT/{body,body_LOD1,body_LOD2}.glb      --shape: form only, no pictures
Frame and files: see kit.py. Bones: leg1..3 a-d (walking), clawa-e, picka-e, jawa-c, eye, feeler, whip<n>_<j>, scale, a1..a6, tail, fan, swim. The body in the game: engine/godot/fish/shell_animal.gd
"""
import argparse, json, os
import numpy as np
from scipy.interpolate import CubicSpline, PchipInterpolator
from kit import A, HERE, Hairs, Surface, Thorns, bristle, build, curve, cushion, glb, leaf, lerp, marks, mix, noise, open_sky, outward, paint_all, pack, png, rim_of, sheet, solids, ss, tube, unit, _fn
import coats

def rim(n, a=.40, sides=(-1, 1)):
    """n places on a blade's rim (u, b): up one side, round the tip, down the other"""
    m = max(n // 5, 3); u = np.linspace(a, .975, (n - m) // max(len(sides), 1)); return np.concatenate([u] * len(sides) + [np.full(m, .985)]), np.concatenate([np.full(len(u), float(q)) for q in sides] + [np.linspace(-.85, .85, m)])
THORNS = lambda t, at: sum(a * (.5 + .5 * np.cos(np.pi * np.clip((t - c) / w, -1, 1))) for c, w, a in at)
def side(p, sd): return A(p, float) * [1, sd, 1]
def lean(P, by, back=False):
    """the whole body turned nose up over standing feet: by = (degrees, x, z of the point it turns about); back = from the world into the body's own frame"""
    a = np.deg2rad(by[0]) * (-1 if back else 1); o = A([by[1], 0, by[2]], float); P = A(P, float) - o; return np.stack([P[..., 0] * np.cos(a) - P[..., 2] * np.sin(a), P[..., 1], P[..., 0] * np.sin(a) + P[..., 2] * np.cos(a)], -1) + o

GLASS = lambda u, v, P: .10 + .55 * ss(np.abs(np.where(v > .5, 3 - 4 * v, 4 * v - 1)), .38, .62)      # the flanks let light through, the painted back does not

class Shrimp:
    def __init__(s, rec, seed=1):
        s.r, s.rng, s.S, s.B, s.seed = rec, np.random.default_rng(seed), [], {}, seed; t = rec['trace']; s.o, s.k = A(t['origin'], float), float(t['px']); s.coat = getattr(coats, rec['id'], None) if not rec.get('grey') else None
    def at(s, p): p = A(p, float); return np.stack([(s.o[0] - p[..., 0]) / s.k, (s.o[1] - p[..., 1]) / s.k], -1)      # a point of the photograph -> (x, z)
    def bone(s, n, par, p): s.B[n] = (par, tuple(np.round(A(p, float), 5)))
    def add(s, name, f, n, m, bone, part, **k):
        if (s.r.get('glass') or s.r.get('stem_limbs')) and part in ('limb', 'feeler', 'horn', 'palp'): k['clear'] = k.get('clear') or 'rod'; k['soft'] = 'stem'
        if s.r.get('stem_limbs') and part == 'swim': k['soft'] = True      # (a dense body may still have clear legs and clear swimmerets)
        info = k.pop('info', {}); paint = (lambda P, u, v, g=None: (np.full(P.shape, .5), 0 * u)) if s.coat is None else (lambda P, u, v, g=(0. if k.get('clear') else None): s.coat(part, P, u, v, dict(info, seed=s.seed, glass=g, shrimp=s))); s.S.append(Surface(name, f, n, m, bone, paint, **k))

    def eyecup(s, q, sd, e, c, d, bone, info, share):
        """the cup of shell an eye sits in: the skin of its stalk runs on round the ball and reaches farther over the top (record: eye.cup = [how high its edge hangs over the eye, degrees above level, so that it is a brow whichever way the stalk points; its edge below, degrees from the way it looks; how thick it is in eye radii; how far the brow leans to the outer side, degrees: gentle, the other way it scowls]). A ball without one is a bead somebody glued on"""
        high, low, th, soft = [*e['cup'], 0.][:4]; rr = e['r']; d = unit(A(d, float)); top = high - np.degrees(np.arcsin(d[2])); hi = unit(A([0, 0, 1.]) - d * d[2]); si = np.cross(hi, d) * sd; edge = info['edge']; fold = .74
        hem = lambda w: np.radians(lerp(low, top, np.clip(.5 + .5 * np.cos(w - np.radians(soft)), 0, 1) ** 1.3))
        def f(u, v):
            w = A(v, float) * 2 * np.pi; te = hem(w); out = np.clip(u / fold, 0, 1); back = np.clip((u - fold) / (1 - fold), 0, 1)
            th_ = lerp(np.radians(150.), te, out) - .10 * np.sin(np.pi * back) * (back > 0) + .10 * back; R = rr * (1.04 + th * ss(out, .0, .5) * np.cos(back * np.pi / 2) - .08 * back); return c + (d * np.cos(th_)[..., None] + (hi * np.cos(w)[..., None] + si * np.sin(w)[..., None]) * np.sin(th_)[..., None]) * R[..., None]
        s.add('eyecup' + q, f, 16, 26, bone, 'eye', share=share, dens=2., least=(4, 7), far=False, info=info); own = s.S[-1]; paint = own.paint; own.paint = lambda P, u, v, *g: paint(P, np.minimum(lerp(.45 * edge, edge - .012, u / fold), edge - .014), v, *g)
        own = next(x for x in s.S if x.name == 'eye' + q); bare = own.paint
        def shaded(P, u, v, *g):      # the shade its edge lays on the ball; what lies under the cup wears the cup's own skin, and no eye there (alpha 0): from .9 m away the cup is only this picture
            C, h = bare(P, u, v, *g); q3 = unit(P - c); far = hem(np.arctan2(q3 @ si, q3 @ hi)) - np.arccos(np.clip(q3 @ d, -1, 1)); k = .72 * np.exp(-np.clip(far, 0, 9) / .17) * (u > edge); C = C[..., :3] * (1 - k)[..., None]; under = ss(far, -.05, -.11) * (u > edge)
            skin = bare(P, np.minimum(u, edge - .014), v, *g)[0][..., :3]; return np.concatenate([lerp(C, skin, under[..., None]), (1 - under)[..., None]], -1), h
        own.paint = shaded

    def hairs(s, name, bone, root, way, long, bend=(0, 0, 0), jit=.15, r=.0030):
        """a fringe of bristles; all of them wear one small picture"""
        if len(root): s.hairs_at(name, bristle(root, way, long, bend, jit, s.seed * 100 + len(s.S)), r, bone)
    def hairs_at(s, name, pts, r, bone):
        own = not any(type(q) is Hairs for q in s.S); k = len(s.S); paint = (lambda P, u, v: (np.full(P.shape, .5), 0 * u)) if s.coat is None else (lambda P, u, v, g=0.: s.coat('hair', P, u, v, dict(seed=s.seed, glass=g, shrimp=s))); s.S.append(Hairs('hair' if own else name, pts, r, bone, paint, share=None if own else 'hair', seed=k))
    def fringe(s, name, bone, mid, us, bs, long, bend=(0, 0, 0), jit=.10, lean=None):
        """bristles along a blade's rim, combed a little toward its tip"""
        P, out = rim_of(mid, us, bs); s.hairs(name, bone, P - out * .006, out + (0 if lean is None else unit(A(lean, float)) * .6), long, bend, jit)

    def spines(s, name, n, long, lean, us=(.08, .92), vs=(.04, .46), r=.20, keep=None):
        """rows of stiff thorns over a piece that is there already, each a little off its row; lean = the way they all bend over; vs = the part of the way round that bears them"""
        q = next((q for q in s.S if q.name == name), None)
        if q is None or n < 1: return
        g = np.random.default_rng(s.seed + len(s.S)); wide = q.wide * (vs[1] - vs[0]) * 2 * q.inner / max(q.inner, .5); rows = max(int(round((n * q.high * (us[1] - us[0]) / max(wide, 1e-3)) ** .5)), 1); m = max(n // rows, 1); i, j = np.meshgrid(np.arange(rows), np.arange(m), indexing='ij'); u = us[0] + (us[1] - us[0]) * (i + .5 + g.normal(0, .07, i.shape)) / rows; v = vs[0] + (vs[1] - vs[0]) * (j + .5 + .5 * (i % 2) - .25 + g.normal(0, .06, i.shape)) / m; u, v = np.clip(u.ravel(), 0, 1), np.clip(v.ravel(), 0., .9999)
        if keep: k = keep(u, v); u, v = u[k], v[k]
        P, N = outward(q.f, u, v); N = N * (-1 if q.flip else 1); L = long * np.exp(g.normal(0, .22, len(u))); s.S.append(Thorns('thorn' + name, bristle(P - N * long * .08, N + unit(A(lean, float)) * .75, L, unit(A(lean, float)) * .28, .10, s.seed + len(s.S)), L * r * .5, (q, u, v), seed=len(s.S)))

    # ---- the armour: cross sections are eggs, open below where the limbs come out
    @staticmethod
    def egg(x, T, C, B, w, b, turn, grow=1., drop=1., wedge=1.):
        """T top, C widest, B hem (x, z); b -1..1 across; turn = how far round the plate reaches (deg, 90 = the side)"""
        a = np.abs(b) * np.deg2rad(turn); up = np.cos(a); full = np.cos(np.deg2rad(turn)); k = np.where(up < 0, up / min(full, -1e-3), 0.)[..., None]; P = np.where((up >= 0)[..., None], C + (T - C) * (np.abs(up) * (up * up + .01) ** -.04 * grow)[..., None], C + (B - C) * k * np.asarray(drop)[..., None]); y = w * np.sin(a) * (np.sin(a) ** 2 + .02) ** -.03 * grow * np.where(up >= 0, (np.sin(a) ** 2 + 1e-6) ** ((np.asarray(wedge) - 1) / 2), 1.)
        return np.stack([P[..., 0], -np.sign(b) * y, P[..., 1]], -1)
    def carapace(s):
        c = s.r['carapace']; x = s.at(np.stack([c['x'], c['top']], -1)); h = s.at(np.stack([c['x'], c['hem']], -1)); X = x[:, 0]; h = h - [0, 1] * (s.r['eggs'].get('chest', 0.) * ss(X, .62, .05))[:, None] if 'eggs' in s.r else h;      # (a mother's back shell hangs a little lower behind, so that chest and belly are one curve)
        T, H, W = CubicSpline(X, x[:, 1]), PchipInterpolator(X, h[:, 1]), PchipInterpolator(X, c['w']); f = A(c['front'], float); front = PchipInterpolator(f[:, 0], (s.o[0] - f[:, 1]) / s.k)
        def mid(u, b):
            q = np.abs(b); x = u * front(q) + (1 - u) * (-.03 * np.sin(np.pi * np.clip(q, 0, 1)) - .03 * q ** 3); t, h = T(x), H(x); m = lerp(t, h, c.get('widest', .52)); z = lambda v: np.stack([x, v], -1)
            groove = .018 * np.exp(-((x - lerp(.60, .86, q)) / .035) ** 2) * ss(q, .15, .3) * ss(q, .85, .65)      # the neck furrow, where head and chest shells grew together
            if 'fold' in c: d = q - (.60 - .10 * np.sin(np.pi * np.clip((x - .05) / .95, 0, 1))); groove = groove + c['fold'] * (np.exp(-(d / .028) ** 2) - .8 * np.exp(-((d + .060) / .040) ** 2)) * ss(x, .02, .15) * ss(u, .02, .12)      # the fold over the gills: a soft ledge from the feeler's root back along the flank, a furrow under it
            return s.egg(x, z(t), z(m), z(h), W(x), b, c['round'], 1 + .012 * np.exp(-(u / .035) ** 2) - groove, wedge=1 + (c.get('wedge', 1.) - 1) * ss(x, .12, .62))
        s.T, s.H, s.W, s.front = T, H, W, front; return mid
    @staticmethod
    def carried(T, B, arch=None):
        """a tail carried otherwise than on its photograph: arch = degrees it is bent up at each place where two plates meet (the first at the back shell)"""
        if not arch: return T, B
        C = (T + B) / 2; out = [C[0]]; a = np.deg2rad(arch[0]); R = lambda a: A([[np.cos(a), np.sin(a)], [-np.sin(a), np.cos(a)]]); t, h = [C[0] + R(a) @ (T[0] - C[0])], [C[0] + R(a) @ (B[0] - C[0])]
        for i in range(1, len(C)): out.append(out[-1] + R(a) @ (C[i] - C[i - 1])); a += np.deg2rad(arch[i] if i < len(arch) else 0.); t.append(out[-1] + R(a) @ (T[i] - C[i])); h.append(out[-1] + R(a) @ (B[i] - C[i]))
        return A(t), A(h)
    def ring(s, i):
        d = s.r['tail']; g = d['rings'][i]; k = np.arange(len(d['top'])); T, B = s.carried(s.at(d['top']), s.at(d['hem']), d.get('arch')); W = A(d['w'], float); s.tB0, s.tW0 = CubicSpline(k, B), PchipInterpolator(k, W)
        if 'eggs' in s.r: e_ = s.r['eggs']; B = B + unit(B - T) * A(e_['low'], float)[:, None]; W = W * (1 + A(e_['full'], float))      # (a mother's plates hang lower and stand wider over her eggs: they lie in them as in a cradle)
        T, B, W = CubicSpline(k, T), CubicSpline(k, B), PchipInterpolator(k, W); C = lambda x: lerp(T(x), B(x), .50); s.tT, s.tB, s.tC, s.tW = T, B, C, W; a, e = g['at']
        def mid(u, b):
            q = np.clip((np.abs(b) - .55) / .45, 0, 1); m = (a + e) / 2; x = np.clip(m + (lerp(a, e, u) - m) * (1 + g['fan'] * q ** 1.5) + g.get('back', 0) * q ** 2, -.4, 6.35); lobe = 1 - .66 * (1 - np.sqrt(np.clip(1 - np.abs(2 * u - 1) ** np.where(u > .5, g.get('corner', 2.6), 2.6), 0, 1))) * q ** 1.6 + g.get('point', 0.) * ss(u, .45, .97) * q ** 2 if i < 5 else 1.      # the flap ends in a round, of some with a drawn-out hind corner
            return s.egg(x, T(x), C(x), B(x), W(x), b, g['round'], g['grow'] * (1 + (g.get('step', .055) if i else -.02) * (u - .45)) * (1 - .22 * ss(u, .72, 1.) ** 2 * (i == 5) - .045 * ss(u, .84, 1.) * (i == 0)), g['drop'] * lobe)
        return mid

    def mass(s, w):
        """the soft body as one skin that fills the shell from a closed face to the tail: every cross section is the shell's own, a little smaller; in front it ends along the slope of the shell's front edge. -> f(u, v), where each tail plate begins (u)"""
        k = w['fill']; kw = k * w.get('wide', 1.); a = np.deg2rad(s.r['carapace']['round']); wid = s.r['carapace'].get('widest', .52); st = []
        for x, z, wide, roof in w['front']: t = float(s.T(min(x, 1.04))) - roof; st.append(((x, t), (x, z), wide if wide else float(s.W(x)) * kw, 0))
        for x in (.50, .34, .18, .04): t, h = float(s.T(x)), float(s.H(x)); st.append(((x, t - (t - h) * (1 - k) * .6), (x, h + (t - h) * (1 - k) * w.get('low', .6)), float(s.W(x)) * kw, 0))
        wall = lambda i: min([g['grow'] * (1 + (g.get('step', .055) if n else -.02) * ((i - g['at'][0]) / (g['at'][1] - g['at'][0]) - .45)) for n, g in enumerate(s.r['tail']['rings']) if g['at'][0] <= i <= g['at'][1]] or [1.]) - .025      # (never through its own plates: as wide as the narrowest one that lies over it there)
        for i in w.get('tail', (.35, 1, 1.6, 2.2, 3, 4, 5, 5.7)): t, h = s.tT(i), s.tB0(i); k_ = min(k, wall(i)); st.append((tuple(t + (h - t) * (1 - k_) * .6), tuple(h + (t - h) * (1 - k_) * w.get('low', .6) * (1 + .5 * (i > 4))), float(s.tW0(i)) * kw * k_ / k, i))
        T, B, W = (A([q[j] for q in st], float) for j in range(3)); g = np.concatenate([[0], np.cumsum(np.maximum(np.linalg.norm(np.diff((T + B) / 2, axis=0), axis=1), .06))]); g /= g[-1]; fT, fB, fW = PchipInterpolator(g, T), PchipInterpolator(g, B), PchipInterpolator(g, W)
        def f(u, v):
            e = lerp(w.get('blunt', 2.9), 2.15, ss(u, .10, .34)); q = v * 2 * np.pi; c, n = np.cos(q), np.sin(q); r_ = (np.abs(c) ** e + np.abs(n) ** e) ** (-1 / e); c, n = c * r_, n * r_; end = np.sqrt(np.clip(1 - (1 - np.clip(u / .05, 0, 1)) ** 2, 0, 1)) * np.sqrt(np.clip(1 - (1 - np.clip((1 - u) / .06, 0, 1)) ** 2, 0, 1)); T, B = fT(u), fB(u); C = lerp(T, B, .5)
            P = C + np.where((n >= 0)[..., None], (T - C) * n[..., None], (C - B) * n[..., None]) * end[..., None]; X, Y, Z = P[..., 0], fW(u) * c * end * np.where(n > 0, np.abs(c) ** ((s.r['carapace'].get('wedge', 1.) - 1) * ss(P[..., 0], .12, .62)), 1.), P[..., 1]
            if (X > 0).any():      # never through its own shell: at every height a little narrower than the wall there
                xx = np.clip(X, 0, 1.04); th, hh = s.T(xx), s.H(xx); mm = lerp(th, hh, wid); cs = np.where(Z > mm, (Z - mm) / (th - mm), (mm - Z) / (mm - hh) * np.cos(a)); sn = np.sqrt(np.clip(1 - np.clip(cs, -1, 1) ** 2, 1e-4, 1)); most = s.W(xx) * sn * np.where(Z > mm, sn ** ((s.r['carapace'].get('wedge', 1.) - 1) * ss(xx, .12, .62)), 1.) * kw; most = lerp(9., most, ss(X, .0, .06)); Y = Y * most / (np.abs(Y) ** 8 + most ** 8) ** .125
            if w.get('face'):      # what a face has: a ridge down its middle under the feelers, a full cheek (the jaw) on either side, a fold round each
                y_ = np.abs(Y); Z_, Z = Z, Z - w.get('lift', 0.); on = ss(u, .30, .16) * ss(X, .62, .74); X = X + w['face'] * on * (.55 * np.exp(-(Y / .020) ** 2) * ss(Z, 1.36, 1.44) * ss(Z, 1.70, 1.62) + np.exp(-((y_ - .088) / .042) ** 2 - ((Z - 1.36) / .11) ** 2) - .8 * np.exp(-((y_ - .040 - .16 * np.clip(1.58 - Z, 0, .3)) / .012) ** 2) * ss(Z, 1.18, 1.26) * ss(Z, 1.60, 1.54) - .7 * np.exp(-((y_ - .150 - .10 * np.clip(Z - 1.36, 0, .3)) / .016) ** 2) * ss(Z, 1.10, 1.2) * ss(Z, 1.66, 1.56)); Z = Z_      # (lift = how much higher this animal carries its face than the red cleaner)
            return np.stack([X, Y, Z], -1)
        return f, [0.] + [float(np.interp(i, [q[3] for q in st if q[3]] , [g[j] for j, q in enumerate(st) if q[3]])) for i in range(6)]

    def eggs(s, w):
        """a female's clutch (record: eggs = {from, to: along the plates; low, full: how far every plate's hem hangs lower and how much wider it stands for them, one number a knot of the tail; past: how far they bulge out between the hems; r: an egg's half width; colour: [where light gathers, yolk, deep between them]; rise: how much they take the colour of her flesh at their top (1; 0 in a body of glass); bead: how clearly one egg parts from the next (1: a calm mass, 2: one can count them from near by); taper: how much of its length each end takes to close; cloud: in a body of glass, how much of the light behind them they hold (1: none comes through), thinning out toward their rim; always: she is never without them}).
        One soft body that fills the cradle of her plates from wall to wall and up to the red of her back: seen through their clear flanks, bare between the hems. Single eggs are in its skin, not beads strung under her. Bones eggsa .. (one a plate) let it sway when she fans it"""
        a, b = w['from'], w['to']; past, fill, r = w.get('past', .05), w.get('fill', .93), w.get('r', .03)
        def f(u, v):      # v 0 = the left flank, .25 = under her, .75 = its top
            k = lerp(a, b, A(u, float)); q = A(v, float) * 2 * np.pi; T, B = s.tT(k), s.tB(k); B = B + unit(B - T) * past * np.sin(np.pi * u)[..., None]; C = lerp(T, B, w.get('mid', .56)); lo_, hi_ = w.get('taper', [.10, .34]); end = np.sqrt(np.clip(1 - np.clip(1 - u / lo_, 0, 1) ** 2, 0, 1)) * np.sqrt(np.clip(1 - np.clip((u - 1 + hi_) / hi_, 0, 1) ** 2.4, 0, 1)); dn = np.sin(q); z = C + np.where((dn > 0)[..., None], (B - C) * (dn * fill * end)[..., None], (T - C) * (-dn * w.get('high', .78) * end)[..., None]); c = np.cos(q); y = s.tW(k) * np.sign(c) * np.abs(c) ** .90 * fill * end; return np.stack([z[..., 0], y, z[..., 1]], -1)
        pl = list(range(int(a), int(np.ceil(b)))); nm = ['eggs' + 'abcdef'[i] for i in range(len(pl))]; kn = [0.] + [(i - a) / (b - a) for i in pl[1:]]
        for n_, i in zip(nm, pl): c = s.tC(max(i, a)); s.bone(n_, 'a%d' % (i + 1), [c[0], 0, c[1]])
        g = np.random.default_rng(s.seed + 77); Q = f(g.random(60000), g.random(60000)); from scipy.spatial import cKDTree; near = cKDTree(Q); free = np.ones(len(Q), bool); size_ = noise(Q * 9., s.seed + 78); at = []      # where each egg lies: side by side over the whole skin, none nearer to its neighbour than an egg is wide
        for i in range(len(Q)):
            if free[i]: at.append(i); free[near.query_ball_point(Q[i], r * 1.72 * np.exp(.20 * size_[i]))] = False
        cloud = w.get('cloud'); s.add('eggs', f, 30, 34, (nm, kn), 'egg', thin=.28, dens=2.2, info=dict(), **(dict(clear='rod', soft='cloud') if cloud else {})); o_ = dict(seed=s.seed, r=r, at=Q[at], colour=w['colour'], **{k: w[k] for k in ('flesh', 'rise', 'bead', 'ball') if k in w}); s.S[-1].paint = (lambda P, u, v, g_=0.: coats.clutch(P, u, v, o_) if not cloud else (lambda C, h: (lerp(np.full(P.shape, float(g_ or 0.)), C, cloud), h))(*coats.clutch(P, u, v, o_))) if s.coat else (lambda P, u, v: (np.full(P.shape, .5), 0 * u))
        if cloud: s.S.insert(next((i for i, q_ in enumerate(s.S) if q_.name.startswith('organ')), len(s.S) - 1), s.S.pop())      # what one sees through is drawn in this order: her eggs lie behind the marks on her plates, with the organs

    # ---- limbs: rows of stiff pieces, each slim at its root and widest just before the next joint, sliding into one another
    def limb(s, key, sd, names, pts, radii, part, first='thorax', seg=9, m=12, gap=None, high=1.12, stout=False, square=2., knee=False, bend=.045, knot=1.20, plain=False, form=None, **k):
        q = '_l' if sd > 0 else '_r'; pts = [side(p, sd) for p in pts]; L = np.concatenate([[0], np.cumsum([np.linalg.norm(b - a) for a, b in zip(pts, pts[1:])])]); n_ = len(radii)
        for j in range(n_):
            a, b = pts[j], pts[j + 1]; d = unit(b - a); n = names[j] + q; s.bone(n, first if j == 0 else names[j - 1] + q, a); r0, r1 = radii[j]; last = j == n_ - 1; ln = np.linalg.norm(b - a); lo, hi = a - d * r0 * (.9 if j else .3), b + d * (0 if last else r1 * .75)
            if knee: lo, hi = a - d * r0 * (.10 if j else .3), b + d * (0 if last else r1 * .16)
            bow = unit(np.cross(d, np.cross(d, [0, 0, 1.])) + 1e-9) * -ln * bend * (0 if last else 1); prof = _fn(A([(0, r0 * .92), (.12, r0 * .84), (.42, lerp(r0, r1, .25) * 1.06), (.86, r1 * 1.0), (.95, r1 * knot), (1, r1 * .80)])) if not last else _fn(A([(0, r0), (.3, r0 * .9), (1, r1)]))
            if stout: prof = _fn(A([(0, r0 * .74), (.06, r0 * .86), (.18, r0 * 1.03), (.45, lerp(r0, r1, .42) * 1.03), (.80, r1 * .98), (.93, r1 * 1.10), (1, r1 * .98)] if not last else [(0, r0 * .85), (.16, r0 * 1.0), (.50, r0 * .66), (.86, r0 * .25), (1, r1)])); bow = bow if not last else unit(A([a[0], a[1], 0.])) * ln * .07      # a crab's: full in the middle, joints tucked in; the last one a bent spike
            if plain: prof = _fn(A([(0, r0 * .90), (.05, r0 * .97), (.14, r0), (.50, lerp(r0, r1, .5) * 1.05), (.84, r1 * 1.0), (.95, r1 * .97), (1, r1 * .90)] if not last else [(0, r0 * .96), (.10, r0), (.45, r0 * .70), (.80, r0 * .34), (1, r1)])); bow = bow * (.0 if not last else .8)      # a walker's leg as it is: straight stiff pieces, flat like a board on edge, and all the bend in the knee
            shape = None
            if form:      # a walker's leg as an engineer would draw it: narrow where it leaves the body, widest before the knee, a lip over the joint, then a rod that thins and a long bent claw; a ridge along its back, a shallow furrow down each side
                prof = _fn(A(([(0, r0 * .80), (.10, r0 * .98), (.34, lerp(r0, r1, .82)), (.60, r1 * 1.15), (.80, r1 * 1.08), (.985, r1 * .96), (1, r1 * .92)], [(0, r0 * .88), (.30, r0 * 1.0), (.70, r1 * 1.05), (1, r1 * .97)], [(0, r0 * .90), (.10, r0 * 1.0), (.40, lerp(r0, r1, .34)), (.86, r1), (1, r1 * .97)], [(0, r0 * .96), (.08, r0 * .97), (.38, r0 * .66), (.72, r0 * .36), (.93, r0 * .14), (1, r1)])[j]))
                up_ = unit(A(s.plane(pts, d))); bow = (up_ * ln * form['bow'][j]) if not last else unit(A([a[0], a[1], 0.])) * ln * form['bow'][j]
                shape = lambda u, a, j=j: 1 + form.get('ridge', .12) * np.exp(-((np.mod(a, 2 * np.pi) - np.pi / 2) / .30) ** 2) * ss(u, .02, .2) * (1 - .7 * ss(u, .5, 1.) * (j == 3)) - form.get('furrow', .10) * (np.exp(-(np.cos(a) - 1) ** 2 / .03) + np.exp(-(np.cos(a) + 1) ** 2 / .03)) * ss(u, .06, .22) * ss(u, .94, .78) * (j != 1)
            yield j, n, tube([lo, lerp(lo, hi, .5) + bow, hi], prof, lambda t, p=prof, tall=high[j] if isinstance(high, list) else high: p(t) * tall, s.plane(pts, d) if plain else (0, 0, 1) if abs(d[2]) < .8 else (1, 0, 0), square, ((.06, .10) if not stout else (.12, .16)) if not last else (.05, .06), shape), (L[j] - r0 * .9 * bool(j), L[j] + ln), L[-1], (a, b, d)
    def plane(s, pts, d):
        """a leg bends in one plane and is a board that stands in it: which way its height runs where it heads along d"""
        n = np.cross(pts[1] - pts[0], pts[-2] - pts[1]); up = np.cross(unit(n), d); return tuple(unit(up) * (np.sign(up[2]) or 1.) if abs(up[2]) > .2 else unit(up))
    def whip(s, name, sd, line, r, part, par, n=5, share=None, rows=44):
        q = '_l' if sd > 0 else '_r'; c = curve([side(p, sd) for p in line])
        for j in range(n): s.bone('%s%d%s' % (name, j + 1, q), par if j == 0 else '%s%d%s' % (name, j, q), c((j / n) ** 1.25))
        kn = [(j / n) ** 1.25 for j in range(n)]; s.add(name + q, tube(c, lambda t: r * (.13 + .87 * (1 - t) ** s.r.get('thread', 1.0)) * (1 + .35 * np.exp(-(t / .012) ** 2)), None, (0, .3, 1), 2., (.004, .01)), rows, 6, (['%s%d%s' % (name, j + 1, q) for j in range(n)], kn), part, thin=.35, share=share, dens=.22, least=(10, 3), clear='rod', info=dict(long=c.length))

    def stalk(s, names, sd, pts, radii, part, first, joints, rows=24, share=None, **k):
        """a feeler's thick root as ONE skin over its joints (pieces pushed into one another show as a row of cups when one looks along them); a shallow groove at every joint"""
        q = '_l' if sd > 0 else '_r'; c = curve([side(p, sd) for p in pts]); g = np.linspace(0, 1, 400); at = [float(g[np.argmin(np.linalg.norm(c(g) - side(p, sd), axis=1))]) for p in joints]
        for j, n in enumerate(names): s.bone(n + q, first if j == 0 else names[j - 1] + q, side(joints[j], sd))
        s.add(names[0] + q, tube(c, radii, None, (0, 0, 1), 2., (.10, .06), lambda u, a: 1 - sum(.10 * np.exp(-((u - x) / .014) ** 2) - .05 * np.exp(-((u - x + .035) / .022) ** 2) for x in at[1:])), rows, 16, ([n + q for n in names], [0.] + at[1:]), part, share=share, thin=.25, clear='rod', info=dict(joints=at[1:], span=A([0., 1.])), **k)

    def make(s):
        r = s.r; hairy = r.get('hairy', 1.); add, bone = s.add, s.bone; bone('root', None, (0, 0, 0)); chest = r.get('chest', [.35, 1.30]); bone('thorax', 'root', (chest[0], 0, chest[1])); car = s.carapace(); rings = [s.ring(i) for i in range(6)]; P3 = lambda q: A([q[0], 0, q[1]]); clear = r.get('clear', True); s.plates = [car] + rings
        for i in range(6): p = lerp(s.tT(i), s.tC(i), .75); bone('a%d' % (i + 1), 'a%d' % i if i else 'thorax', P3(p))
        end = s.tC(6.); bone('tail', 'a6', P3(end)); hx = np.linspace(.97, .05, 7); fat = r.get('core', 1.); gl = 'glass' if r.get('glass') else False; face = lambda x: 1 - r.get('face', .42) * ss(x, .62, .97)      # the face lies back and is narrow: feeler roots and mouth limbs fill its place
        # soft body, one skin from the face to the tail
        stat = [(x, float(lerp(s.T(x), s.H(x), .52)), float(s.W(x) * face(x)) * .84, float((s.T(x) - s.H(x)) * face(x)) * (.45 if x > .3 else .39) * fat) for x in hx] + [(*s.tC(i), float(s.tW(i)) * .80, float(np.linalg.norm(s.tT(i) - s.tB(i))) * (.44 if i > 2 else .39) * fat) for i in range(1, 7)]; stat = A(stat); cc = curve(np.stack([stat[:, 0], 0 * stat[:, 0], stat[:, 1]], -1)); tt = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(stat[:, :2], axis=0), axis=1))]); tt /= tt[-1]
        names = ['thorax'] + ['a%d' % i for i in range(1, 7)]; g = np.linspace(0, 1, 600); kn = [0.] + [g[np.argmin(np.linalg.norm(cc(g) - A(s.B[n][1]), axis=1))] for n in names[1:]]; add('core', tube(cc, PchipInterpolator(tt, stat[:, 2]), PchipInterpolator(tt, stat[:, 3]), (0, 0, 1), 2., (.05, .02)), 48, 26, (names, kn), 'core', thin=.3, dens=.45, clear=clear) if not gl else None
        for w in r.get('organs', []):      # what one sees through a body of glass: true bodies in it, so that they shift behind the shell as one goes round
            if 'fill' in w: f_, kn_ = s.mass(w); add('organ' + w['name'], f_, int(w.get('rows', 60)), int(w.get('round', 30)), (names, kn_), 'organ', thin=.8, clear='rod', soft=w.get('soft', 'cloud'), dens=.75, info=dict(what=w['name'])); continue
            c = curve(w['line']); lo = w.get('bone', 'thorax'); add('organ' + w['name'], tube(c, w['r'], w.get('tall') or [q_ * w.get('high', 1.) for q_ in w['r']], (0, 0, 1), 2., (.2, .2)), int(w.get('rows', 16)), 14, (names, [0.] + [float(np.clip((A(s.B[n][1])[0] - w['line'][0][0]) / (w['line'][-1][0] - w['line'][0][0] + 1e-9), 0, 1)) for n in names[1:]]) if w.get('long') else lo, 'organ', thin=.8, clear='rod', soft='cloud', dens=.6, info=dict(what=w['name']))
        add('carapace', sheet(car, lambda u, b: .013 + 0 * u, 14, 14, away=(chest[0] + .05, 0, chest[1])), 34, 64, 'thorax', 'carapace', thin=GLASS, dens=1.25, inner=.12 if not gl else .3, clear=clear, soft=gl)
        for i in range(6): add('ring%d' % (i + 1), sheet(rings[i], lambda u, b: .016 + 0 * u, 12, 10, away=P3(s.tC(i + .5))), (16, 22, 24, 20, 18, 18)[i], (40, 46, 46, 42, 38, 34)[i], 'a%d' % (i + 1), 'ring', thin=GLASS, dens=1.2, inner=.14 if not gl else .3, clear=clear, soft=gl, info=dict(i=i, at=r['tail']['rings'][i]['at'], over=s.r.get('eggs'), lap=((r['tail']['rings'][i - 1]['at'][1] - r['tail']['rings'][i]['at'][0]) / (r['tail']['rings'][i]['at'][1] - r['tail']['rings'][i]['at'][0]) if i > (1 if r['tail'].get('second_over', True) else 0) else .115 if i == 0 else -1., .845 if i == 0 and r['tail'].get('second_over', True) else 2.)))
        q = r.get('spines', {}); s.spines('carapace', *q.get('carapace', (0, 0)), (.9, 0, .1), (.03, .93), (.05, .45)); s.spines('carapace', *q.get('crest', (0, 0)), (.75, 0, .5), (.60, .94), (.19, .31)); [s.spines('ring%d' % (i + 1), *q.get('ring', (0, 0)), (-.9, 0, .1), (.35, .93), (.06, .44)) for i in range(6)]
        z_ = float(s.T(.96)); add('brow', tube([[.86, 0, z_ - .10], [.98, 0, z_ - .115], [1.07, 0, z_ - .13]], [.13, .125, .06], [.085, .080, .045], (0, 0, 1), 2., (.1, .5)), 10, 18, 'thorax', 'brow', thin=.3, clear='rod' if gl else False, soft=gl)      # between the eyes, under the blade
        # the blade over the brow and its teeth
        o = r['rostrum']; ln = s.at(o['line']); saw = lambda t, at: sum(np.clip((t - c + .055) / .055, 0, 1) * (t <= c) + np.clip(1 - (t - c) / .012, 0, 1) * (t > c) for c in at) * o['tooth'] * (1.1 - .6 * t); up, low = _fn(o['high']), _fn(o['low'])
        add('rostrum', sheet(leaf(curve([P3(p) for p in ln]), (0, 0, 1), lambda t: low(t) + saw(t, o['teeth_low']), lambda t: up(t) + saw(t, o['teeth_up'])), lambda u, b: .020 * (1 - .55 * u) * (1 - .5 * np.abs(b)), 10, 5), 84, 8, 'thorax', 'rostrum', thin=.6, least=(14, 4), clear='plate', soft=gl)
        # tail fan: telson and two blades a side
        ax = unit(s.tC(6.) - s.tC(5.35)); dr = np.deg2rad(r['fan']['droop']); ax = A([ax[0] * np.cos(dr) + ax[1] * np.sin(dr), 0, ax[1] * np.cos(dr) - ax[0] * -np.sin(dr) * -1]); ax = unit(ax); e3 = P3(end); nrm = unit(A([-ax[2], 0, ax[0]])); nrm = nrm if nrm @ P3(s.tT(6.) - s.tC(6.)) > 0 else -nrm; L_, w_ = r['fan']['telson']; p0 = e3 - ax * .06 + nrm * .055
        add('telson', sheet(leaf([p0, p0 + ax * L_ * .5 + nrm * .02, p0 + ax * L_ - nrm * .012], (0, 1, 0), [w_ * 1.05, w_ * 1.1, w_ * .85, w_ * .62, w_ * .30], [w_ * 1.05, w_ * 1.1, w_ * .85, w_ * .62, w_ * .30], camber=.02), lambda u, b: .026 * (1 - .6 * u) * (1 - .4 * b * b), 8, 5), 26, 16, 'tail', 'telson', thin=.4, clear='plate', soft=gl)
        for sd, q in ((1, '_l'), (-1, '_r')):
            sh = (lambda n: None) if sd > 0 else (lambda n: n + '_l')
            for n, lift in (('inner', .012), ('outer', -.022)):
                L_, w_, yaw = r['fan'][n]; y = np.deg2rad(yaw); d = ax * np.cos(y) + A([0, sd, 0]) * np.sin(y); acr = -ax * np.sin(y) * 1. + A([0, sd, 0]) * np.cos(y) - nrm * r['fan'].get('tilt', {'inner': .16, 'outer': .50})[n]; p0 = e3 - ax * r['fan'].get('sink', 0.) + A([0, sd * r['fan'].get('out', {}).get(n, .075), 0]) + nrm * lift; bone('fan' + n + q, 'tail', p0); bs_ = r['fan'].get('base', .30); wo = _fn(A([(0, bs_), (.2, max(.72, .5 + .5 * bs_)), (.45, .98), (.70, 1.06), (.88, .90), (1, .45)]) * [1, w_]); wi = _fn(A([(0, bs_), (.2, max(.66, .5 + .5 * bs_)), (.45, .95), (.72, 1.12), (.90, .98), (1, .45)]) * [1, w_]); lo, hi = (wi, wo)
                if 'shut' in r['fan']: wo = wi = _fn(A([(0, bs_), (.18, .98), (.45, 1.), (.68, .84), (.86, .52), (1, .14)]) * [1, w_]); lo, hi = wi, wo      # (a fan carried shut: lancets that lie round one another like a bud)
                bl = leaf([p0, p0 + d * L_ * .5 + nrm * .025, p0 + d * L_ - nrm * .01], acr, lo, hi, camber=.018); s.fringe('hairfan' + n + q, 'fan' + n + q, bl, *rim(int(84 * hairy), .42), r['fan'].get('hair', .050), lean=d)
                add('fan' + n + q, sheet(bl, lambda u, b: .011 * (1 - .5 * u), 10, 8, face=nrm), 24, 16, 'fan' + n + q, 'fan', thin=lambda u, v, P: .35 + .5 * ss(u, .8, 1.), share=sh('fan' + n), dens=1.2, clear='plate', soft=gl, info=dict(outer=n == 'outer', sd=1))
            pr = e3 + A([0, sd * .085, 0]) - nrm * .03; add('fanroot' + q, tube([pr - ax * .10, pr + ax * .02, pr + ax * .12 + A([0, sd * .035, 0])], [.055, .068, .052], [.04, .05, .034], nrm, 2., (.3, .4)), 9, 12, 'tail', 'fan', share=sh('fanroot'), dens=.7, info=dict(root=True))
            # eyes: a short stalk, a ball
            e = r['eye']; e0, e1 = side(e['root'], sd), side(e['at'], sd); rr = e['r']; d = unit(e1 - e0); bone('eye' + q, 'thorax', e0); full = np.linalg.norm(e1 - e0) + rr; h = 1 - 2 * rr / full
            def ball(t, rr=rr, full=full, h=h): x = np.clip((t - h) * full, 0, 2 * rr); return np.where(t < h + .10 * rr / full, 0, np.sqrt(np.clip(rr ** 2 - (x - rr) ** 2, 1e-9, None)))
            stalk = lambda t, rr=rr, h=h: rr * lerp(*r['eye'].get('stalk', (.40, .66)), ss(t, .3 * h, h + .1)); add('eye' + q, tube([e0, lerp(e0, e1, .5), e1 + d * rr], lambda t, b=ball, k=stalk, h=h, rr=rr, full=full: np.where(t < h + .55 * rr / full, np.maximum(k(t), b(t)), b(t)), None, (0, 0, 1), 2., (.05, 1e-4)), 44, 28, 'eye' + q, 'eye', eye=lambda u, v, h=h, rr=rr, full=full: ss(u, h + .50 * rr / full, h + .62 * rr / full), dens=2.6, least=(8, 7), ball=(e1, d), info=dict(sd=sd, c=e1, r=rr, ax=d, edge=h + .55 * rr / full))
            if 'cup' in e: s.eyecup(q, sd, e, e1, d, 'eye' + q, dict(sd=sd, c=e1, r=rr, ax=d, edge=h + .55 * rr / full), sh('eyecup'))
            # first feelers: three pieces, two whips and a short third
            f = r['antennule']; rad = f['r']; nm = ['feeler', 'feelerb', 'feelerc']
            if f.get('smooth'): s.stalk(nm, sd, f['line'], rad, 'feeler', 'thorax', f['line'][:3], share=sh('feeler'))
            for j, n, fn, span, L, _ in () if f.get('smooth') else s.limb('feeler', sd, nm, f['line'], [(rad[j], rad[j + 1]) for j in range(3)], 'feeler', knot=f.get('knot', 1.20)): add(n, fn, (14, 8, 8)[j], 14, n, 'feeler', share=sh(nm[j]), thin=.25, clear='rod', info=dict(span=A(span) / L))
            for j, w in enumerate(f['whips']): s.whip('whip%s' % 'abc'[j], sd, w['line'], w['r'], 'whip', 'feelerc' + q, 5 if j < 2 else 2, sh('whip%s' % 'abc'[j]), 48 if j < 2 else 12)
            if 'flap' in f:      # the outer whip of some is a painted flag
                w = f['flap']; bone('flap' + q, 'feelerc' + q, side(w['line'][0], sd)); add('flap' + q, sheet(leaf([side(p, sd) for p in w['line']], side(w['across'], sd), w['lo'], w['hi'], camber=[0, .01, .05, .06, .02], curl=lambda t, sd=sd, w=w: sd * lerp(*w['curl'], t)), lambda u, b: lerp(.022, .009, ss(u, .2, .5)), 12, 8), 28, 20, 'flap' + q, 'flap', thin=lambda u, v, P: .3 + .5 * ss(u, .3, .6), share=sh('flap'), dens=1.1, least=(7, 6))
            # second feelers: foot, broad scale with its thorn, stem, the longest whip
            f = r['antenna']; a, b = (side(p, sd) for p in f['foot'][::len(f['foot']) - 1]); bone('horn' + q, 'thorax', a)
            if f.get('smooth'): s.stalk(['horn', 'hornb', 'hornc'], sd, f['foot'] + f['stem'][1:], f['foot_r'], 'horn', 'thorax', [f['foot'][0], *f['stem'][:2]], share=sh('horn'), dens=1.4)
            else: add('hornfoot' + q, tube([a, lerp(a, b, .5), b + unit(b - a) * .03], A(f.get('foot_r', [f.get('thick', 1.) * q_ for q_ in (.055, .064, .062, .054)])), ends=(.3, .3)), *((16, 28) if 'foot_r' in f else (12, 20)), 'horn' + q, 'horn', share=sh('hornfoot'), dens=1.5 if 'foot_r' in f else .8, clear='rod')
            c = f['scale']; w = _fn(c['w']); bone('scale' + q, 'horn' + q, side(c['line'][0], sd)); tk = c.get('thorn', [.86, .034, .80]); thorn = lambda t, w=w, tk=tk: w(t) * tk[2] + tk[1] * np.clip((t - tk[0] + .16) / .16, 0, 1) * (t < tk[0]) + tk[1] * np.clip(1 - (t - tk[0]) / .02, 0, 1) * (t >= tk[0]); bl = leaf([side(p, sd) for p in c['line']], (0, 1., .25 * sd), *((w, thorn) if sd > 0 else (thorn, w)), camber=.02); s.fringe('hairscale' + q, 'scale' + q, bl, *rim(int(44 * hairy), .30, (-sd,)), .048, lean=bl.curve.d(.8)); add('scale' + q, sheet(bl, lambda u, b, k_=c.get('thick', .013): k_ * (1 - .4 * u), 8, 8, face=(0, 0, 1) if 'thick' not in c else (1, 0, .2)), 40, 12, 'scale' + q, 'strap' if 'thick' in c else 'scale', thin=.65, share=None, least=(12, 5), clear='plate', soft=gl, info=dict(sd=sd))
            for j, n, fn, span, L, _ in () if f.get('smooth') else s.limb('hornb', sd, ['hornb', 'hornc'], f['stem'], [tuple(f.get('thick', 1.) * q_ for q_ in p_) for p_ in ((.044, .043), (.040, .030))], 'horn', first='horn' + q): add(n, fn, 9, 14, n, 'horn', share=sh(n[:-2]), dens=.8, clear='rod')
            s.whip('whipd', sd, f['whip']['line'], f['whip']['r'], 'whip', 'hornc' + q, 6, sh('whipd'), 64)
            # mouth: folded palps
            for j, w in enumerate(r['mouth']):
                n = 'palp%d' % (j + 1); c = curve([side(p, sd) for p in w['line']]); m = int(20 * hairy); t = np.linspace(*w.get('hair', (.35, .98)), m); own = [q_ + q for q_ in w.get('bones', [n])]; kn = [0.] + list(w.get('knees', [])); assert len(own) == len(kn), n      # (the outer pair of some is a limb with knees of its own: "bones", and "knees" = where along its line they bend)
                for i_, (b_, t_) in enumerate(zip(own, kn)): bone(b_, own[i_ - 1] if i_ else 'thorax', side(w['line'][0], sd) if not i_ else c(t_))
                for i_, b_ in enumerate(own):
                    k_ = (t >= kn[i_]) & (t < (kn[i_ + 1] if i_ + 1 < len(kn) else 9.)) if len(own) > 1 else slice(None); s.hairs('hair' + n + q + ('' if not i_ else str(i_)), b_, c(t[k_]) + A([0, sd, 0]) * (_fn(w['r'])(t[k_]) * .5)[:, None], A([.5, .3 * sd, -.7]), .05, jit=.3)
                add(n + q, tube(c, w['r'], lambda t, w=w: _fn(w['r'])(t) * w['flat'], (.3, 0, 1), 2.1, (.2, .25)), 16 if len(own) < 2 else 19, 16, own[0] if len(own) < 2 else (own, kn), 'palp', thin=.35, share=sh(n), dens=.7, clear='rod')
            if 'pads' in r:      # first claws of some are three broad pads on an arm
                w = r['pads']; a, b = side(w['root'], sd), side(w['elbow'], sd); bone('picka' + q, 'thorax', a); add('picka' + q, tube([a, lerp(a, b, .5) + [0, 0, .03], b], w['arm']), 10, 10, 'picka' + q, 'pad', thin=.2, share=sh('picka'), dens=.6, info=dict(j=0))
                for j, p in enumerate(w['list']): n = 'pick' + 'bcd'[j]; as_ = A(w.get('askew', [0, 0, 0]), float) * (j / 2 if sd < 0 else 0); bone(n + q, 'pick' + 'abc'[j] + q, side(p['line'][0], sd) + as_); add(n + q, cushion([side(x, sd) + as_ for x in p['line']], (p['lo'], p['hi']), p['dome'], side(p['up'], sd), side(p['out'], sd), p.get('hollow', .35), wave=p.get('wave', 0.), seed=s.seed + j), 30, 40, n + q, 'pad', thin=.3, share=sh(n), dens=1., info=dict(j=j + 1))
            if 'great' in r: s.great(r['great'], sd, q, sh)
            if 'arms' in r: s.arm(r['arms'], sd, q, sh)
            # limbs: walking pairs carry their names for the gait; pincers get a second finger
            for key, l in r['limbs'].items():
                nm = [key + x for x in 'abcd'[:len(l['r'])]]; pts = [A(p, float) for p in l['line']]
                if 'lean' in r and key[:3] == 'leg': pts = pts[:1] + [lean(p, r['lean'], True) for p in pts[1:]]      # (written where they stand in the world)
                if key[:3] == 'leg': j_ = s.rng.normal(0, .045, 2); pts[3] = pts[3] + [*j_, 0]; pts[4] = pts[4] + [*j_, 0]
                for j, n, fn, span, L, (a, b, d) in s.limb(key, sd, nm, pts, l['r'], key, stout=bool(l.get('stout')), bend=l.get('bend', .045), knot=l.get('knot', 1.20), square=l.get('square', 2.)):
                    own = None if key[:3] == 'leg' and False else sh(nm[j]); beads = j in l.get('beads', []); add(n, fn if not beads else (lambda u, v, f=fn: f(u, v)), (12, 10, 12, 10)[j], 12, n, 'limb', share=own, thin=(.5, .6, .65, .75)[j], dens=.8, least=(3, 4), clear='rod', info=dict(key=key, j=j, span=A(span) / L, beads=beads))
                    if l.get('pincer') and j == len(l['r']) - 1:      # the finger that moves
                        r0 = l['r'][j][0]; out = unit(np.cross(d, [0, 1., 0])) * r0; n2 = key + 'e' + q; bone(n2, nm[j - 1] + q, a + out * .9); add(n2, tube([a + out * 1.0 - d * r0 * .5, lerp(a, b, .5) + out * l.get('gape', [1.9, .5])[0], b + out * l.get('gape', [1.9, .5])[1]], [r0 * .72, r0 * .70, r0 * .45, r0 * .12], ends=(.12, .08)), 9, 9, n2, 'limb', share=sh(key + 'e'), thin=.35, dens=.8, least=(3, 4), clear='rod', info=dict(key=key, j=j, span=A(span) / L, beads=False))
                    if key in r.get('spines', {}): s.spines(n, *r['spines'][key], d, (.10, .97), (0., 1.))
                # hip: two stout pieces out of the breast, between the hems of the back shell
                h, r0, k2 = side(pts[0], sd), l['r'][0][0], unit(side(pts[1] - pts[0], sd)); up_ = r.get('hipup', .10); inn = side([pts[0][0] - .015, .10, pts[0][2] + up_], sd); add(key + 'hip' + q, tube([inn, lerp(inn, h, .62) - [0, 0, .35 * up_], h + k2 * r0 * .9], [r0 * q_ for q_ in r.get('hip', (1.9, 1.75, 1.15))], ends=(.1, .10), shape=lambda u, a: 1 - .16 * np.exp(-((u - .60) / .05) ** 2)), 11, 14, 'thorax', 'limb', share=sh(key + 'hip'), thin=.25, dens=.7, least=(3, 5), clear='rod', info=dict(key=key, j=-1, span=A([0., 0.]), beads=False))
                if l.get('brush'):      # rows of stiff hairs it cleans with, out of both edges of the last two pieces
                    for j, (x, y) in enumerate(zip([side(p, sd) for p in pts[1:-1]], [side(p, sd) for p in pts[2:]])): d = unit(y - x); dn = unit(np.cross(d, [0, sd * 1., 0])); m = int(46 * hairy * l['brush']); t = np.tile(np.linspace(.06, .97, m), 2); e = np.repeat([1., -1.], m); w = lerp(*l['r'][j + 1], t); s.hairs('hair%s%d%s' % (key, j, q), nm[j + 1] + q, x + d * (t * np.linalg.norm(y - x))[:, None] + dn * (e * w * .8)[:, None], dn * e[:, None] + d * .55 + A([0, sd * .25, 0]), (.030 + .032 * l['brush']) * (1 - .35 * t), jit=.22)
                x, y = side(pts[-2], sd), side(pts[-1], sd); d = unit(y - x); m = int(12 * hairy); t = np.linspace(.15, .8, m); w = A([[np.cos(k * 2.4), np.sin(k * 2.4), 0] for k in range(m)]).reshape(-1, 3); s.hairs('hairtip%s%s' % (key, q), nm[len(l['r']) - 1] + q, x + d * (t * np.linalg.norm(y - x))[:, None] + w * l['r'][-1][0] * .6, w + d * 1.4, l.get('tuft', .034))
            # swimmerets, folded back under the plates
            for i, L_ in enumerate(r['swim']['long']):
                if 'eggs' in r: L_ = L_ * (.50 if i < 4 else .75)      # (they hold the eggs: what shows of them past the plates is their tips)
                b0, c0 = s.tB(i + .55), s.tC(i + .55); p0 = side([lerp(c0[0], b0[0], r['swim'].get('at', .62)), float(s.tW(i + .55)) * .52, lerp(c0[1], b0[1], r['swim'].get('at', .62))], sd); ln = r['swim'].get('lean', [-.62, -.60]); lo_ = r['swim'].get('local'); ln = ln if not lo_ else unit(s.tC(i + .8) - s.tC(i + .3)) * lo_[0] + unit(b0 - c0) * lo_[1]; d = unit(A([ln[0], .02 * sd, ln[1]])); n = 'swim%d' % (i + 1); bone(n + q, 'a%d' % (i + 1), p0); w = r['swim']['w'] * (.58 if 'eggs' in r else 1.); bl = leaf([p0, p0 + d * L_ * .5 + [.02, 0, 0], p0 + d * L_], (.25, .85 * sd, -.4), [w * .5, w, w * .9, .01], [w * .5, w, w * .9, .01], camber=.012 * sd); s.fringe('hair' + n + q, n + q, bl, *rim(int(34 * hairy), .30), r['swim'].get('hair', .055), lean=d) if r['swim'].get('hair', .055) else None; add(n + q, sheet(bl, .008, 8, 6), 12, 8, n + q, 'swim', thin=.6, share=sh(n), dens=.6, clear='plate', soft=gl)
        if 'eggs' in r: s.eggs(r['eggs'])
        return s
    def comb(s, name, rows, step, way, us=(.06, .95), r=.16):
        """rows of hooked thorns that run along a piece like the teeth of a saw: rows = [(v, how long at its root end, at its far end)], step = from thorn to thorn, way = where they all point. The same row on every arm, and no two thorns of one height"""
        q = next(q for q in s.S if q.name == name); g = np.random.default_rng(s.seed + len(s.S)); m = max(int(q.high * (us[1] - us[0]) / step), 2); U, V, L = [], [], []
        for i, (v, a, b) in enumerate(rows): u = lerp(us[0], us[1], (np.arange(m) + .5 * (i % 2) + .25 + g.normal(0, .06, m)) / m); U.append(u); V.append(np.full(m, v) + g.normal(0, .006, m)); L.append(lerp(a, b, u) * np.exp(g.normal(0, .13, m)))
        u, v, L = np.clip(np.concatenate(U), 0, 1), np.mod(np.concatenate(V), .9999), np.concatenate(L); P, N = outward(q.f, u, v); N = N * (-1 if q.flip else 1); w = unit(A(way, float)); s.S.append(Thorns('thorn' + name, bristle(P - N * L[:, None] * .12, N + w * .35, L, w * .42, .05, s.seed + len(s.S)), L * r, (q, u, v), seed=len(s.S)))
    def arm(s, g, sd, q, sh):
        """great arms that end in a hand: a slim root, an upper arm that swells toward the elbow, a wrist like a cup, a flat palm, and two long fingers that cross at their hooked tips. line = hip, elbow, wrist, hinge, tip, where they stand in the world"""
        p = [A(x, float) for x in g['line']]; p = p[:1] + [lean(x, s.r['lean'], True) for x in p[1:]] if 'lean' in s.r else p; p = [side(x, sd) for x in p]; nm = ['claw' + x + q for x in 'abcde']; L = [np.linalg.norm(y - x) for x, y in zip(p, p[1:])]; D = [unit(y - x) for x, y in zip(p, p[1:])]; wide = side(g['open'], sd); info = lambda j: dict(key='claw', j=j, long=L[min(j, 3)], sd=sd)
        for j in range(4): s.bone(nm[j], 'thorax' if j == 0 else nm[j - 1], p[j])
        w = unit(wide - D[2] * (wide @ D[2])); n = np.cross(D[2], w); bow = unit(np.cross(D[0], np.cross(D[0], [0, 0, 1.]))) * -L[0] * g.get('bow', .05)
        s.add(nm[0], tube([p[0] - D[0] * .03, lerp(p[0], p[1], .5) + bow, p[1] + D[0] * .035], _fn(g['upper']), lambda t: _fn(g['upper'])(t) * 1.08, (0, 0, 1), 2.3, (.03, .10)), 28, 20, nm[0], 'arm', share=sh('clawa'), thin=.3, dens=1.2, clear='rod', soft='stem', info=info(0))
        s.add(nm[1], tube([p[1] - D[1] * .05, lerp(p[1], p[2], .5) + unit(p[1] - (p[0] + p[2]) / 2) * L[1] * .06, p[2] + D[1] * .03], _fn(g['wrist']), lambda t: _fn(g['wrist'])(t) * 1.05, (0, 0, 1), 2.3, (.12, .12)), 18, 20, nm[1], 'arm', share=sh('clawb'), thin=.2, dens=1.2, info=info(1))
        r0 = float(_fn(g['upper'])(0.)); up_ = s.r.get('hipup', .10); inn = side([g['line'][0][0] - .015, .10, g['line'][0][2] + up_], sd); s.add('clawhip' + q, tube([inn, lerp(inn, p[0], .62) - [0, 0, .35 * up_], p[0] + D[0] * r0 * .9], [r0 * x for x in (1.9, 1.75, 1.2)], ends=(.1, .10), shape=lambda u, a: 1 - .16 * np.exp(-((u - .60) / .05) ** 2)), 12, 16, 'thorax', 'arm', share=sh('clawhip'), thin=.25, dens=.8, info=info(-1))
        palm = tube([p[2] - D[2] * .045, lerp(p[2], p[3], .5) - n * 0, p[3] + D[2] * .05], lambda t: _fn(g['palm'])(t) * g.get('flat', .72), _fn(g['palm']), w, 2.5, (.10, .16)); s.add(nm[2], palm, 26, 26, nm[2], 'arm', share=sh('clawc'), thin=.2, dens=1.3, info=info(2))
        h, off = g['fingers'], g['gap']; a = p[3]; ln = L[3]; d = D[3]; w2 = unit(w - d * (w @ d))
        for k, (name, par, sg) in enumerate(((nm[3], None, -1), (nm[4], nm[2], 1))):
            if par: s.bone(name, par, a + w2 * off[0] * sg)
            c = [a - d * .07 + w2 * off[0] * sg * .9, a + d * ln * .30 + w2 * off[1] * sg, a + d * ln * .72 + w2 * off[2] * sg, a + d * ln * (1.0 + .02 * sg) + w2 * off[3] * sg]; s.add(name, tube(c, lambda t: _fn(h)(t) * .80, _fn(h), w2, 2.2, (.08, .02)), 22, 14, name, 'arm', share=sh('claw' + 'de'[k]), thin=.55, dens=1.2, info=info(3 + k))
        for j, key in enumerate(('upper', 'wrist', 'palm')):
            rows = g['thorns'].get(key)
            if rows: s.comb(nm[j], [(x if sd > 0 else (.5 - x) % 1, a_, b_) for x, a_, b_ in rows], g.get('step', .07), D[j], g['thorns'].get(key + '_at', (.06, .93)))
        if g.get('hair'):      # long clear bristles between the thorns
            r_ = np.random.default_rng(s.seed + 77)
            for j in (1, 2): m = int(g['hair'][0] * L[j] / L[2]); u, v = r_.uniform(.05, .97, m), r_.random(m); k_ = next(x for x in s.S if x.name == nm[j]); P, N = outward(k_.f, u, v); N = N * (-1 if k_.flip else 1); s.hairs('hair' + nm[j], nm[j], P, N + D[j] * .5, g['hair'][1], D[j] * .25, .2)
    def great(s, g, sd, q, sh):
        """claws that are shields: arm, wrist, then a plate as large as the back shell: its outline and its fields of colour are read off a living one that shows it broadside (t = 0 wrist .. 1 tip along its middle line, h = how far above or below that line, units).
        Every field swells a little out of the plate, the wrist end is ruffled and thorned, the far rim finely scalloped; a small finger lies along the lower edge"""
        a, b = (side(p, sd) for p in g['arm']); m, w0 = (side(p, sd) for p in g['wrist']); w1 = side(g['tip'], sd); s.bone('clawa' + q, 'thorax', a); s.bone('clawb' + q, 'clawa' + q, b); s.bone('clawc' + q, 'clawb' + q, w0); L = np.linalg.norm(w1 - w0)
        s.add('clawa' + q, tube([a, lerp(a, b, .55) + [-.03, 0, .02], b], g['arm_r']), 10, 12, 'clawa' + q, 'limb', share=sh('clawa'), dens=.7, info=dict(key='great', j=0, span=(0., .46)))
        d = unit(w1 - w0); nrm = unit(side(g['face'], sd)); nrm = unit(nrm - d * (nrm @ d)); hi_dir = np.cross(nrm, d) * sd; hi_dir = hi_dir if hi_dir[2] > 0 else -hi_dir; hi, lo = _fn(g['hi']), _fn(g['lo'])
        s.add('clawb' + q, tube([b - side([0, .04, 0], sd), m, w0 + d * .10], [.078, .095, .110, .100, .070], [.080, .115, .135, .120, .080], (0, 0, 1), 2.2, (.22, .25)), 14, 16, 'clawb' + q, 'limb', thin=.2, share=sh('clawb'), dens=.7, info=dict(key='great', j=1, span=(.16, .62)))
        fields = marks([[(x * L, y) for x, y in p] for p in g['fields']], (-.3, -1., L + .3, 1.2), soft=g.get('soft', .022)); r_ = np.random.default_rng(s.seed + (5 if sd > 0 else 9)); off = r_.normal(0, .012, 2); grow = r_.normal(0, .004) + g.get('grow', 0.)
        def deep(P):      # how deep inside a field of colour: the lines wander, on either side in their own way
            wv = np.stack([noise(P * 2.6, s.seed + 31 + sd), noise(P * 2.6, s.seed + 41 + sd)], -1) * g.get('wander', .045); x, y = (P - w0) @ d, (P - w0) @ hi_dir; return fields(x + off[0] + wv[..., 0], y + off[1] + wv[..., 1]) + grow
        run = lambda u: u + .05 * np.sin(2 * np.pi * u) * -1      # rows gather at the wrist and at the tip
        def flat(u, b, out=True):
            t = run(u); H, B = hi(t), -lo(t); k = np.sqrt(np.clip(1 - np.abs(2 * t - 1) ** 26, 0, 1)); y = lerp(B, H, (b + 1) / 2) * k
            if out: w = g.get('scallop', [.012, .05]); far = ss(t, .16, .34); saw = lambda x: np.abs(np.sin(np.pi * x / w[1])) - .6; y = y + np.where(b > 0, THORNS(t, g['thorns_hi']), -THORNS(t, g['thorns_lo'])) * np.abs(b) ** 7 + np.sign(b) * np.abs(b) ** 9 * w[0] * saw(t * L + .3 * y) * far; t = t + ss(t, .955, 1.) * w[0] / L * saw(y)
            return w0 + d * (t * L)[..., None] + hi_dir * y[..., None], t, y
        def palm(u, b):
            P, t, y = flat(u, b); f = deep(P); puff = ss(f, -.035, .13); e = np.abs(b); fr = ss(t, .24, .03)
            o = g.get('bulge', .085) * (1 - b ** 2) * np.sin(np.pi * np.clip(t, .02, .98) ** .8) + g.get('puff', .045) * puff * (1 - e ** 8) + .055 * np.exp(-((t - .175) / .075) ** 2 - ((y - .28) / .12) ** 2) + g.get('ruffle', .05) * fr * np.sin(y * 21 + 2. * np.sin(t * 40)) * (.35 + .65 * e) + .016 * np.sin(t * 9 + 1.) * e ** 5 * ss(t, .1, .3) + .05 * np.sin(np.pi * t)
            return P + nrm * o[..., None]
        info = dict(d=d, hi=hi_dir, sd=sd, deep=deep, at=lambda P: ((P - w0) @ d / L, (P - w0) @ hi_dir), hem=(lo, hi)); s.add('clawc' + q, sheet(palm, lambda u, b, k_=g.get('thick', .040): k_ * (1 - .42 * b ** 2 + .22 * np.exp(-((np.abs(b) - .93) / .05) ** 2)) * (1 - .25 * u), 24, 7, face=nrm), 120, 40, 'clawc' + q, 'shield', thin=lambda u, v, P: ss(u, .10, .30) * (.12 + .5 * ss(np.abs(np.where(v > .5, 3 - 4 * v, 4 * v - 1)), .55, 1.)) * (1 - .9 * ss(u, .56, .62) * (np.where(v > .5, 3 - 4 * v, 4 * v - 1) < -.6)), dens=1.2, least=(13, 10), inner=.4, info=info)      # (no light through the edge that lies over the finger)
        fg = g['finger']; pt = lambda t, h, o: w0 + d * t * L + hi_dir * h + nrm * o; h0 = pt(*fg['line'][0], .03); s.bone('clawd' + q, 'clawc' + q, h0); fi = curve([pt(*x, o) for x, o in zip(fg['line'], fg['off'])])
        s.add('clawd' + q, sheet(leaf(fi, hi_dir, fg['lo'], fg['hi']), lambda u, b, k_=g.get('thick', .040): k_ * (1 - .42 * b ** 2) * (1 - .30 * u), 8, 8, face=nrm), 22, 14, 'clawd' + q, 'shield', thin=.35, share=sh('clawd'), info=dict(info, finger=True))
    BOX = (-1.75, .70, 1.20, 2.05)      # x0, z0, x1, z1 of the picture of the inside
    def inside(s, W=640, H=320):
        """what lies in the clear body, seen from the side: upper half the organs' colour, lower half how far the skin (r) and the organs (g) reach to either side of the middle"""
        from scipy.ndimage import gaussian_filter, grey_closing
        x0, z0, x1, z1 = s.r.get('box', s.BOX); X, Z = np.meshgrid(lerp(x0, x1, (np.arange(W) + .5) / W), lerp(z1, z0, (np.arange(H) + .5) / H)); hull = np.zeros((H, W)); u, v = np.meshgrid(np.linspace(0, 1, 500), np.linspace(0, .25, 500), indexing='ij')
        for q in s.S:
            if q.clear: P = q.f(u, v).reshape(-1, 3); i = np.clip(((z1 - P[:, 2]) / (z1 - z0) * H).astype(int), 0, H - 1); j = np.clip(((P[:, 0] - x0) / (x1 - x0) * W).astype(int), 0, W - 1); np.maximum.at(hull, (i, j), np.abs(P[:, 1]))
        hull = gaussian_filter(grey_closing(hull, 7), 1.2); C, w = getattr(coats, 'inside_' + s.r['id'])(X, Z, s); w = np.minimum(w, hull - s.r.get('skin', .03)); return np.concatenate([C, np.stack([hull, np.clip(w, 0, 1), 0 * w], -1)])
    SOLIDS = {'thorax': ['thorax'], 'a2': ['a1', 'a2'], 'a4': ['a3', 'a4'], 'a6': ['a5', 'a6'], 'tail': ['tail', 'faninner_l', 'faninner_r', 'fanouter_l', 'fanouter_r']}

def other(rec, w):
    """a record with the words of another form laid over it: what the form does not name stays the kind's own (a number: {"*": .9} = nine tenths of it, in a list each of them)"""
    if isinstance(w, dict) and set(w) == {'*'}: return [other(q, w) for q in rec] if isinstance(rec, list) else rec * w['*']
    return {**rec, **{k: other(rec[k], v) if k in rec and isinstance(v, dict) and (isinstance(rec[k], dict) or set(v) == {'*'}) else v for k, v in w.items()}} if isinstance(w, dict) and isinstance(rec, dict) else w

def main(kind=None):
    ap = argparse.ArgumentParser(); ap.add_argument('record'); ap.add_argument('out'); ap.add_argument('--seed', type=int, default=3); ap.add_argument('--shape', action='store_true'); ap.add_argument('--eggs', action='store_true', help='a female with her clutch, where the record has the word'); ap.add_argument('--form', default='', help="another body of the same kind, by its name in the record's `forms`: male, female, .."); a = ap.parse_args(); os.makedirs(a.out, exist_ok=True); rec = json.load(open(os.path.join(HERE, 'records', a.record + '.json'))); forms = rec.pop('forms', {}); rec = other(rec, forms[a.form]) if a.form else rec
    if not a.eggs and not rec.get('eggs', {}).get('always'): rec.pop('eggs', None)
    s = (kind or Shrimp)(rec, a.seed).make(); W = H = 1024 if a.shape else 2048; pics = []
    if a.shape: R, q = pack(s.S, W, H)
    else: C, N, R, q = paint_all(s.S, W, H, 1.); png(a.out + '/albedo.png', C, True); png(a.out + '/normal.png', N * .5 + .5, False);  pics = [a.out + '/albedo.png', a.out + '/normal.png']
    if not a.shape and rec.get('clear', True): png(a.out + '/inside.png', s.inside(), True); pics.append(a.out + '/inside.png')
    tilt = (lambda P: lean(P, rec['lean'])) if 'lean' in rec else (lambda P: P); s.B = {n: (par, tuple(tilt(A(at)) if par is not None else A(at))) for n, (par, at) in s.B.items()}
    sizes = []; size = rec['unit_m']; down = A([0, 0, rec.get('ground', 0.)]); s.B = {n: (par, tuple(A(at) - down * (par is not None))) for n, (par, at) in s.B.items()}      # (ground: how high the photograph's animal has the ground under it here: a body that sits lower on its legs)
    for l, k in enumerate(rec.get('levels', (1.25, 2.6, 5.))):
        m = build(s.S, s.B, R, W, H, k, far=l > 0); V, F, No, Co = m[0], m[1], m[4], m[3]
        if l == 0: solid = V, F[~m[9][F[:, 0]]] if rec.get('glass') else F; big = sorted(m[7].items(), key=lambda z: -z[1])[:8]
        Co[:, 1] = 1. if a.shape else .16 + .90 * open_sky(V, F, No, *solid, near=.03) ** 1.2
        m = (tilt(V) - down, *m[1:4], tilt(No) - tilt(0 * No), *m[5:]); ex = {'animal': rec['animal'], 'unit_m': size, **({'solids': solids(m, s.B, dict(s.SOLIDS, **({'clawc_l': ['clawc_l', 'clawd_l'], 'clawc_r': ['clawc_r', 'clawd_r']} if 'great' in rec else {})), size)} if l == 0 else {})}; glb('%s/body%s.glb' % (a.out, '_LOD%d' % l if l else ''), rec['animal'], m, s.B, size, {'alien_ocean': dict(ex, **({'inside': rec.get('box', s.BOX)} if len(pics) > 2 else {}), **{k: rec[k] for k in ('flesh', 'flesh_k', 'stain', 'clearness', 'rough', 'dense', 'coat') if k in rec}, **({'eye': rec['eye']['look']} if 'look' in rec.get('eye', {}) else {}))}, pics if l == 0 else ()); sizes.append(len(F))
    print('triangles', sizes, 'bones', len(s.B), 'texels a unit', round(q), big)
if __name__ == '__main__': main()
