#!/usr/bin/env python3
"""crab.py 0.2.0: every crab from one maker, on kit.py and the limbs of shrimp.py. A species is a record (records/<id>.json) read off a photograph from the front and one from above.
The maker knows what every crab has: ONE broad shell (hull) whose middle section runs hind edge, back, brow, face, mouth field, breast; eyes on stalks in the brow's corners, two pairs of small feelers between them,
two plates that close the mouth like doors, a pair of claws and the walking pairs that knee up beside the body and stand out sideways.
What only some have is a word in the record: fields (a shell drawn in panes), lip (the shell's hem stands over the flanks), tufts (bristles on the shell), clear_limbs (glass legs), a limb's hairs, a limb's flat (claws like shields),
nets (mouth limbs that carry a fan of long hairs and sweep the water), polyp (what a boxer crab holds).
usage: crab.py RECORD OUT [--seed N] [--shape]      frame, files and bones as shrimp.py; one unit = the width of the shell. Extra bones: polyp_<l|r>, polyp1..6 (its fingers in bunches), net1..5 (a mouth limb with a fan)
"""
import json
import numpy as np
import coats
from kit import A, curve, leaf, lerp, noise, outward, sheet, ss, tube, unit, _fn
from shrimp import Shrimp, THORNS, main, side

def curve_all(H, t):
    """many hairs at once, each read at the places t along it"""
    z = np.asarray(t) * (H.shape[1] - 1); i = np.clip(z.astype(int), 0, H.shape[1] - 2); k = (z - i)[None, :, None]; return H[:, i] * (1 - k) + H[:, i + 1] * k

class Crab(Shrimp):
    @property
    def SOLIDS(s): return {'thorax': ['thorax'], **({'eggsa': ['eggsa']} if 'eggs' in s.r else {}), **({'polyp' + q: ['polyp' + q] + ['polyp%d%s' % (i, q) for i in range(1, 7)] for q in ('_l', '_r')} if 'polyp' in s.r else {'clawc' + q: ['clawc' + q, 'clawe' + q] for q in ('_l', '_r')} if s.r['limbs']['claw'].get('flat') else {})}
    def hull(s):
        """sections from left to right, each the middle one drawn in: front, back, top, low = how far it reaches at each distance from the middle"""
        from scipy.interpolate import CubicSpline
        h = s.r['hull']; mid = A(h['middle'] + h['middle'][:1], float); t = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(mid, axis=0), axis=1))]); t /= t[-1]; M = CubicSpline(t, mid, bc_type='periodic'); zc = h['belt']; F, B, T, L = (_fn(h[k]) for k in ('front', 'back', 'top', 'low')); f0, b0, t0, l0 = mid[:, 0].max(), -mid[:, 0].min(), mid[:, 1].max() - zc, zc - mid[:, 1].min(); half = h['half']
        g = np.linspace(0, 1, 721); a = np.arctan2((M(g)[:, 1] - zc) / .3, M(g)[:, 0] / .45); O = CubicSpline(g, np.stack([np.where(np.cos(a) > 0, f0, b0) * np.cos(a), np.where(np.sin(a) > 0, t0, l0) * np.sin(a)], -1))      # toward the sides the face's hollows fill to a plain egg
        def bare(u, v):
            y = np.sin(np.pi * (u - .5)); q = np.abs(y); m = M(v % 1.); m = np.stack([m[..., 0], m[..., 1] - zc], -1); o = O(v % 1.); m = m + (o - m) * ss(q, .30, .85)[..., None]; x, z = m[..., 0], m[..., 1]; edge = np.sqrt(np.clip(1 - np.clip((q - .9) / .1, 0, 1) ** 2, 0, 1))
            X = x * np.where(x > 0, F(q) / f0, B(q) / b0) * edge + h.get('shift', 0) * q ** 2; r = h.get('round'); y = y * half
            Z = z * np.where(z > 0, T(q) / t0, L(q) / l0) * edge
            if r: Z = Z * (1 - q ** 2 * np.where(z > 0, r.get('dome', 0.) * ss(X, r['x'][0] + .06, r['x'][1]), r.get('edge', 0.) * ss(X, r['x'][0] - .06, r['x'][1] - .04)))      # the back falls to either side as a dome, and under the side edge the shell ends: the flank below belongs to the legs' roots
            if r: y = y * (1 - np.where(z > 0, r['top'] * np.clip(Z / t0, 0, 1) ** 2, r['low'] * np.clip(-Z / l0, 0, 1) ** 2) * ss(X, r['x'][0], r['x'][1]))      # a cushion: behind the face the walls draw in above and below the side edge
            return np.stack([X, y, zc + h.get('sag', 0) * q ** 2 + Z], -1)
        e = A(s.r['eye']['root'])
        def f(u, v):      # every field of the shell stands up a little as a cushion, the lanes between them lie deep
            P = bare(u, v); d = s.fields(P, cut='margin' not in h)[0]; C = A([0, 0, zc]); out = unit((P - C) * [1 / .45, 2., 1 / .25]); q = np.exp(-((np.abs(P[..., 1]) - e[1]) / .075) ** 2 - ((P[..., 0] - e[0] - .03) / .10) ** 2 - ((P[..., 2] - e[2]) / .05) ** 2); up = h.get('cushion', .020) * (1 - np.exp(-np.clip(d, 0, 1) / .022)) * (1 - np.exp(-((P[..., 0] - h.get('fore', .06)) / .055) ** 2) * ss(np.abs(P[..., 1]), .26, .36) * ss(P[..., 2], .95, .86)) - (.045 if 'egg' not in s.r['eye'] else 0) * q      # and the eye's stalk rises from a hollow
            if 'margin' in h:      # the shell's side edge: from the eye's corner down the shoulder to the belt and round behind, sharp enough to catch the light, hollow under it; margin = how far it stands out, how high, how wide; rim = how far behind; tooth = [x, how far] where the shell is widest
                w_ = h['margin']; y_ = np.abs(P[..., 1]) / half; ez = h['edge'][0] - h['edge'][1] * (P[..., 1] / .5) ** 2 + w_[1]; back_ = ss(P[..., 0], .26, .10) * ('rim' in h); ez = lerp(ez, zc + h.get('sag', 0) * y_ ** 2 + .012, back_); dz = P[..., 2] - ez; on = np.maximum(ss(y_, .55, .85), ss(-P[..., 0], .22, .33) * ('rim' in h)); sharp = np.where(dz > 0, lerp(w_[2], .036, back_), lerp(w_[2], .013, back_)); up = up + lerp(w_[0], h.get('rim', 0.), back_) * np.exp(-(dz / sharp) ** 2) * on
                if 'tooth' in h: up = up + h['tooth'][1] * np.exp(-((P[..., 0] - h['tooth'][0]) / .034) ** 2 - (dz / .020) ** 2) * ss(y_, .7, .9)
            if 'lip' in h: up = up - h['lip'][1] * ss(zc + h['lip'][0] + h['lip'][2] * np.abs(P[..., 1] / half) ** 2 - P[..., 2], 0., .022) + .35 * h['lip'][1] * np.exp(-((P[..., 2] - zc - h['lip'][0] - h['lip'][2] * np.abs(P[..., 1] / half) ** 2 - .012) / .010) ** 2)
            if 'orbit' in h:      # the eye lies in a notch of the shell's front: how deep, and how far the brow over it stands out; beak = how far the front runs out to a point between the eyes, and how broad it is
                o_ = h['orbit']; y_ = np.abs(P[..., 1]); near = ss(P[..., 0], .24, .36); up = up + near * (o_[1] * np.exp(-((y_ - e[1] - .01) / .085) ** 2 - ((P[..., 2] - e[2] - .085) / .030) ** 2) - o_[0] * np.exp(-((y_ - e[1] - .015) / .062) ** 2 - ((P[..., 2] - e[2] - .012) / .052) ** 2)) + h['beak'][0] * np.exp(-(y_ / h['beak'][1]) ** 2 - ((P[..., 2] - h['beak'][2]) / .040) ** 2) * near
            if 'lobes' in h: y_ = np.abs(P[..., 1]); up = up + h['lobes'] * (.45 * np.exp(-((y_ - .095) / .055) ** 2) - np.exp(-(y_ / .030) ** 2) - .55 * ss(y_, .15, .20)) * ss(P[..., 2], .82, .92) * ss(P[..., 0], .26, .40)      # the brow: two soft lobes with a notch between them
            if 'brow' in h: b = h['brow']; y_ = np.abs(P[..., 1]); up = up - b[0] * ss(P[..., 2], b[1] + .008, b[1] - .014) * ss(P[..., 2], b[1] - b[2], b[1] - .4 * b[2]) * ss(y_, .200, .150) * ss(P[..., 0], .2, .3)      # the brow stands over the face: a step, and the hollow of the small feelers under it
            R = s.lift(P + out * up[..., None])
            if hasattr(s, 'egg_'):      # a real orbit: the shell gives way round the eye that lies in it, a hollow of the eye's own form with a hem
                c, E, eg = s.egg_; w = np.where(R[..., 1:2] < 0, -1., 1.); q = (R * np.concatenate([1 + 0 * w, w, 1 + 0 * w], -1) - c) @ E / (eg + .007); k = np.linalg.norm(q, axis=-1, keepdims=True); q = q * ((k ** 5 + 1) ** .2 / np.maximum(k, 1e-3)); near = ss(k, 2.2, 1.6); X = (q * (eg + .007)) @ E.T + c; R = R + (X * np.concatenate([1 + 0 * w, w, 1 + 0 * w], -1) - R) * near
            return R
        s.bare = bare; s.names = [n.strip('_') for c in ('top', 'face') for n, _ in s.r['fields'][c]] if 'fields' in s.r else []; return f
    def fields(s, P, warp=.007, cut=True):
        """the shell's fields and how deep a point lies in one (0 = on the lane between two), and which: a shell's marks follow the organs under it, so they are the animal's own map (record: fields), from above (x, y) and on the face (y, z)"""
        if 'fields' not in s.r: h = s.r['hull']; no = np.zeros(P.shape[:-1], bool); return np.ones(P.shape[:-1]), np.full(P.shape[:-1], -1), no, P[..., 2] < h['belt'] + (h['lip'][0] + h['lip'][2] * (P[..., 1] / h['half']) ** 2 if 'lip' in h else -.05)
        F = s.r['fields']; w = [warp * noise(P * 6, 60 + i) for i in range(3)]; x, y, z = P[..., 0] + w[0], np.abs(P[..., 1]) + w[1], P[..., 2] + w[2]; e0, e1 = s.r['hull'].get('edge', (.888, .05)); edge = e0 - e1 * (y / .5) ** 2; fx = s.r['hull'].get('fore', .06); front = (z < edge) & (x > fx + .1 * (y < .3)); front = front | ('brow' in s.r['hull']) & (x > .318) & (y < .214); low = (z < s.r['hull'].get('low_z', .70)) & ~front; best = np.full(x.shape, -1.); who = np.full(x.shape, -1); k = 0; kin = F.get('kin', [])
        for c, a, b, on in (('top', x, y + .6 * np.clip(edge - .06 - z, 0, None) * ss(y, .26, .34), ~front & ~low), ('face', y, z, front)):
            if c == 'top' and 'sway' in F: a, b = a + F['sway'] * noise(P * 2.7, 70), b + F['sway'] * noise(P * 2.7, 71)      # (on the living shell the lanes wander)
            one, two, own = np.full(x.shape, -9.), np.full(x.shape, -9.), np.full(x.shape, -1); tribe = np.full(x.shape, -1)      # the deepest field here and the deepest of any other: the lane runs where they are even, so it is one line of one width however the outlines were drawn
            for name, q in F[c]:
                q = A(q, float); m = q.mean(0); d = None; free = name[-1] == '_'
                for p0, p1 in zip(q, np.roll(q, -1, 0)):
                    if free and c == 'top' and p0[1] <= 1e-9 and p1[1] <= 1e-9 or free and c == 'face' and p0[0] <= 1e-9 and p1[0] <= 1e-9: continue      # open to its mirror twin
                    n = A([-(p1 - p0)[1], (p1 - p0)[0]]); n /= np.linalg.norm(n) + 1e-9; n = n if (m - p0) @ n > 0 else -n; e = (a - p0[0]) * n[0] + (b - p0[1]) * n[1]; rd = .024 if c == 'top' else .009; d = e if d is None else -rd * np.logaddexp(-d / rd, -e / rd)
                g_ = 99 if name.strip('_') in kin else k; new = d > one; two = np.where(new, np.where(tribe == g_, two, one), np.where(tribe == g_, two, np.maximum(two, d))); one = np.where(new, d, one); own = np.where(new, k, own); tribe = np.where(new, g_, tribe); k += 1
            best = np.where(on, np.clip((one - two) / 2, 0, 1), best); who = np.where(on, own, who)
        brim = np.where(y > .2, np.abs(z - edge) - .003 + .8 * np.clip(fx - .01 - x, 0, None), 1.); brim = np.where(y > .3, np.minimum(brim, np.abs(x - fx) - .004 + 3. * np.clip(z - edge, 0, None)), brim) if 'edge' in s.r['hull'] else brim; brim = np.where(~front & ~low, np.minimum(brim, z - s.r['hull'].get('low_z', .70)), brim); best = np.where(brim < 1., -.010 * np.logaddexp(-np.clip(best, -1, 1) / .010, -brim / .010), best) if cut else best; return best, np.where(best > -.02, who, -1), front, low      # (a field keeps its name to the middle of its lane, so its hem is drawn by depth alone)
    def lift(s, P, way=False, back=False):
        """rear: a crab that shows its face stands with the front of its shell raised (degrees). Shell, eyes, feelers and mouth are measured on the shell itself and turned here together; limbs are measured as they stand. hull.slant: the face runs back as it goes down, so that a flat crab that raises its front shows its mouth upright"""
        a = np.deg2rad(s.r.get('rear', 0.)) * (-1 if back else 1); P = A(P, float); z0 = 0. if way else s.r['hull']['belt']; k = 0. if way else s.r['hull'].get('slant', 0.); sit = s.r['hull'].get('sit', 0.); fall = lambda z: k * .5 * (np.sqrt((z + .02) ** 2 + .0036) - (z + .02)); x, z = P[..., 0], P[..., 2] - z0 - (sit if back else 0.); x = x if back else x - fall(z); x, z = x * np.cos(a) - z * np.sin(a), x * np.sin(a) + z * np.cos(a); return np.stack([x + fall(z) if back else x, P[..., 1], z0 + z + (0. if back or way else sit)], -1)
    def plate(s, w, sd):
        """a stiff plate that lies on the shell's face, its outline as a photograph shows it (y, z of the shell): thin at the hem, a little domed, tucked in behind. The rim is u = .62"""
        from scipy.interpolate import LinearNDInterpolator, NearestNDInterpolator
        from scipy.ndimage import gaussian_filter, gaussian_filter1d, map_coordinates
        if not hasattr(s, 'face_'):
            U, V = np.meshgrid(np.linspace(.28, .72, 121), np.linspace(0, 1, 361), indexing='ij'); P = s.lift(s.hull_(U, V), back=True); k = P[..., 0] > .24; q = P[k]; q = q[np.argsort(q[:, 0])]; key = np.round(q[:, 1:] / .008).astype(int); _, i = np.unique(key[::-1], axis=0, return_index=True); q = q[::-1][i]; Y, Z = np.meshgrid(np.arange(-.02, .42, .004), np.arange(.28, 1.02, .004), indexing='ij'); X = LinearNDInterpolator(q[:, 1:], q[:, 0])(Y, Z); X = gaussian_filter(np.where(np.isnan(X), NearestNDInterpolator(q[:, 1:], q[:, 0])(Y, Z), X), 2.5); s.face_ = lambda y, z: map_coordinates(X, [(y + .02) / .004, (z - .28) / .004], order=1, mode='nearest')
        q = A(w['plate'], float); e = np.linalg.norm(np.roll(q, -1, 0) - q, axis=1); t = np.concatenate([[0], np.cumsum(e)]); k = np.linspace(0, t[-1], 720, endpoint=False); O = np.stack([gaussian_filter1d(np.interp(k, t, np.append(q[:, i], q[0, i])), w.get('round', .012) / t[-1] * 720, mode='wrap') for i in (0, 1)], -1); mid = A(w.get('middle', O.mean(0))); th, dome = w.get('thick', .010), w.get('dome', .012)
        def f(u, v):
            a = (np.asarray(v) % 1.) * 720; i = a.astype(int) % 720; o = lerp(O[i], O[(i + 1) % 720], (a - np.floor(a))[..., None]); h = np.clip(u / .62, 0, 1); b = np.clip((u - .62) / .38, 0, 1); rad = (1 - (1 - h) ** 1.7) * (1 - .10 * b); y, z = np.moveaxis(mid + (o - mid) * rad[..., None], -1, 0); x = s.face_(y, z); up = np.where(b > 0, th * .55 * (1 - b) - .014 * b, th * (.55 + .45 * np.sqrt(np.clip(1 - h ** 6, 0, 1))) + dome * (1 - rad ** w.get('swell', 2.)) - w.get('lip', 0.) * np.exp(-((h - .80) / .07) ** 2)); return s.lift(np.stack([x + up, y * sd, z], -1))
        return f
    def make(s):
        s.hull_ = s.hull(); s.r = r = json.loads(json.dumps(s.r))      # (from here on a record of its own, its head turned)
        for q, k in ((r['eye'], 'root'), (r['eye'], 'at'), (r['antennule'], 'line'), (r['antenna'], 'foot'), (r['antenna']['whip'], 'line'), *((w, 'line') for w in r['mouth'] + [r[k] for k in ('jaw',) if k in r])): q[k] = s.lift(q[k]).tolist()
        for w in r['mouth']: w['up'] = s.lift(w.get('up', [1, 0, 0]), True).tolist()
        if 'way' in r['eye']: r['eye']['way'] = s.lift(r['eye']['way'], True).tolist()
        if 'nets' in r: r['nets']['line'] = s.lift(r['nets']['line']).tolist(); r['nets']['up'] = s.lift(r['nets']['up'], True).tolist()
        add, bone = s.add, s.bone; bone('root', None, (0, 0, 0)); bone('thorax', 'root', (0, 0, r['hull']['belt'])); H = s.hull_; s.shell = H
        add('hull', H, 72, 96, 'thorax', 'hull', thin=.05, dens=1.25, least=(16, 20))
        if 'breast' in r: w = r['breast']; add('breast', tube(w['line'], w['wide'], w['deep'], (0, 0, 1), w.get('square', 2.3), w.get('ends', (.30, .30))), 30, 40, 'thorax', 'breast', thin=.12, dens=.9, least=(8, 12))      # the underside between the legs, as it stands
        for i, (x, y, n, long, wide, *fine) in enumerate(r.get('tufts', [])):      # bristles in bunches, on whatever stands highest there
            g = np.random.default_rng(s.seed + i); U, V_ = np.meshgrid(np.linspace(.01, .99, 141), np.linspace(0, 1, 241), indexing='ij'); P, N = outward(H, U, V_); N = N * (-1 if (N * (P - P.mean((0, 1)))).sum() < 0 else 1)
            for sd in (1, -1):
                at = A([x, y * sd]) + wide * np.clip(g.normal(size=(n, 2)), -1.6, 1.6); D = np.linalg.norm(P[None, ..., :2] - at[:, None, None], axis=-1) + 9. * (N[None, ..., 2] < (.45 if fine else .15)) + .5 * np.maximum(P[..., 2].max() - .05 - P[..., 2], 0)[None]; k = D.reshape(n, -1).argmin(1); s.hairs('tuft%d%d' % (i, sd), 'thorax', P.reshape(-1, 3)[k] - .004 * N.reshape(-1, 3)[k], N.reshape(-1, 3)[k] * (.3 if fine else 1.) + ([.02, .14 * sd, .95] if fine else [.25, .1 * sd, .9]), long, (.12, .10 * sd, 0), .16, *(fine or [.0034]))
        if 'flap' in r: s.flap(r['flap'])
        if 'eggs' in r: s.bowl(r['eggs'])
        for sd, q in ((1, '_l'), (-1, '_r')):
            sh = (lambda n: None) if sd > 0 else (lambda n: n + '_l')
            e = r['eye']; e0, e1 = side(e['root'], sd), side(e['at'], sd); rr = e['r']; d = unit(side(e['way'], sd)) if 'way' in e else unit(e1 - e0); bone('eye' + q, 'thorax', e0); two = e.get('joint', .45); bone('eyeb' + q, 'eye' + q, lerp(e0, e1, two)); full = np.linalg.norm(e1 - e0) + rr; h = 1 - 2 * rr / full
            def ball(t, rr=rr, full=full, h=h): x = np.clip((t - h) * full, 0, 2 * rr); return np.where(t < h + .10 * rr / full, 0, np.sqrt(np.clip(rr ** 2 - (x - rr) ** 2, 1e-9, None)))
            if 'egg' in e:      # a short capsule that lies across its hollow, the pupil in the middle of its long side: half its length, height and depth; along = its long way
                eg = A(e['egg'], float); al = side(s.lift(e['along'], True), sd); al = unit(al - d * (al @ d)); hi = np.cross(d, al) * sd; hi = hi * np.sign(hi[2]); M3 = np.stack([al, hi, d], -1); s.egg_ = (e1, M3, eg) if sd > 0 else s.egg_
                def egg(u, v, e0=e0, c=e1, eg=eg, al=al, hi=hi, d=d):
                    t = np.pi * (1 - A(u, float)); w = A(v, float) * 2 * np.pi; k = ss(t, .55 * np.pi, np.pi)[..., None]; st = np.sin(t)[..., None]; sq = (1 + .10 * np.cos(2 * w))[..., None]; return c + (e0 - c) * .75 * k ** 2 + (al * eg[0] * np.cos(w)[..., None] + hi * eg[1] * np.sin(w)[..., None]) * st * sq + d * eg[2] * np.cos(t)[..., None] * (1 - .4 * k)
                add('eye' + q, egg, 40, 40, (['eye' + q, 'eyeb' + q], [0., .16]), 'eye', eye=lambda u, v: ss(u, .34, .46), dens=2.2, least=(8, 8), ball=(e1, d, lambda p, M3=M3, eg=eg, c=e1: unit(((p - c) @ M3) / eg ** 2)[:, 2]), info=dict(sd=sd, c=e1, egg=eg, M=M3))
            stalk = lambda t, rr=rr, h=h: rr * lerp(*e['stalk'], ss(t, .2 * h, h + .1))
            if 'egg' not in e: add('eye' + q, tube([e0, lerp(e0, e1, .5) + [0, 0, .01], e1 + d * rr], lambda t, b=ball, k=stalk, h=h, rr=rr, full=full: np.where(t < h + .55 * rr / full, np.maximum(k(t), b(t)), b(t)), None, (0, 0, 1), 2., (.05, 1e-4)), 44, 28, (['eye' + q, 'eyeb' + q], [0., two * np.linalg.norm(e1 - e0) / full]), 'eye', eye=lambda u, v, h=h, rr=rr, full=full: ss(u, h + .50 * rr / full, h + .62 * rr / full), dens=2.6, least=(8, 7), ball=(e1, d), info=dict(sd=sd, c=e1, r=rr, ax=d, edge=h + .55 * rr / full))
            if 'cup' in e: s.eyecup(q, sd, e, e1, d, 'eyeb' + q, dict(sd=sd, c=e1, r=rr, ax=d, edge=h + .55 * rr / full), sh('eyecup'))
            # small feelers: the inner pair folded and flicking, the outer a hair
            f = r['antennule']; rad = f['r']; nm = ['feeler', 'feelerb', 'feelerc']
            if f.get('whole'):      # one blade over its three joints
                P_ = [side(p, sd) for p in f['line']]; c = curve(P_); D = np.concatenate([[0], np.cumsum([np.linalg.norm(b - a) for a, b in zip(P_, P_[1:])])]); D /= D[-1]
                for j in range(3): bone(nm[j] + q, 'thorax' if j == 0 else nm[j - 1] + q, P_[j])
                add('feeler' + q, tube(c, lambda t: _fn(rad)(t) * .42, lambda t: _fn(rad)(t), (0, 1, 0), 2., (.05, .10)), 26, 12, ([n_ + q for n_ in nm], list(D[:3])), 'feeler', share=sh('feeler'), thin=.6, dens=.9, least=(4, 5), info=dict(span=A([0., 1.])))
            for j, n, fn, span, L, _ in [] if f.get('whole') else s.limb('feeler', sd, nm, f['line'], [(rad[j], rad[j + 1]) for j in range(3)], 'feeler', **({'high': f['high'], 'stout': True} if 'high' in f else {})): add(n, fn, 8, 10, n, 'feeler', share=sh(nm[j]), thin=.4, dens=.8, info=dict(span=A(span) / L))
            f = r['antenna']; a, b = (side(p, sd) for p in f['foot']); bone('horn' + q, 'thorax', a); add('hornfoot' + q, tube([a, lerp(a, b, .5), b], f['r'], ends=(.3, .3)), 8, 12, 'horn' + q, 'horn', share=sh('hornfoot'), dens=.8); s.whip('whipd', sd, f['whip']['line'], f['whip']['r'], 'whip', 'horn' + q, 3, sh('whipd'), 24)
            # the mouth's doors: a broad plate, and the palp that hangs from its corner
            for j, w in enumerate(r['mouth']): n = 'palp%d' % (j + 1); bone(n + q, 'thorax' if j == 0 or w.get('free') else 'palp%d%s' % (j, q), side(w['line'][0], sd)); add(n + q, s.plate(w, sd) if 'plate' in w else tube([side(p, sd) for p in w['line']], w['r'], lambda t, w=w: _fn(w['r'])(t) * w['flat'], unit(side(w['up'], sd)), w.get('square', 2.4), (.22, .25)), 20, 36 if 'plate' in w else 20, n + q, 'palp', thin=.25, share=sh(n), dens=1.1, info=dict(j=j, n=w.get('is', 'door'), plate='plate' in w, flat=lambda P: s.lift(P, back=True)))
            if 'fringe' in w: m, long = w['fringe']; c = curve([side(p, sd) for p in w['line']]); t = np.linspace(.12, .95, m); s.hairs('hair' + n + q, n + q, c(t) + A([.4, -sd, 0]) * (_fn(w['r'])(t) * .85)[:, None] * [.1, 1, 1], A([.45, -.8 * sd, -.35]), long, (.1, 0, -.3), .25, .0030)
            if 'jaw' in r:      # the outer mouth limb's end: three small pieces that hang folded between the doors; it wipes the eyes and feelers and hands food in
                w = r['jaw']
                for j, n, fn, span, L, _ in s.limb('jaw', sd, ['jawa', 'jawb', 'jawc'], w['line'], w['r'], 'jaw', first='palp2' + q, high=w.get('high', 1.2), stout=True): add(n, fn, 9, 12, n, 'palp', share=sh('jaw' + 'abc'[j]), thin=.3, dens=1., info=dict(j=j, n='palp', span=A(span) / L))
            for key, l in r['limbs'].items():
                nm = [key + x for x in 'abcd'[:len(l['r'])]]; pts = [A(p, float) for p in l['line']]; fat = l.get('high', 1.3); clear = 'rod' if l.get('clear', r.get('clear_limbs')) else False; flat = l.get('flat', [None] * 4); info = lambda j, span, L, **k: dict(key=key, even=not l.get('plain'), j=j, span=A(span) / L, long=L, beads=False, sd=sd, **k)
                if key[:3] == 'leg': j_ = s.rng.normal(0, .035, 2); pts[3] = pts[3] + [*j_, 0]; pts[4] = pts[4] + [*j_, 0]
                for j, n, fn, span, L, (a, b, d) in s.limb(key, sd, nm, pts, l['r'], key, high=fat, stout=True, square=l.get('square', 1.8), knee=True, plain=l.get('plain', False), form=l.get('form')):
                    if j and not flat[j]: r0 = min(l['r'][j - 1][1], l['r'][j][0]); w = unit(d + unit(a - side(pts[j - 1], sd))); tall = fat[j] if isinstance(fat, list) else fat; k_ = l.get('joint', .90) if l.get('plain') else .74; add('knee' + n, tube([a - w * r0 * .80, a, a + w * r0 * .80], r0 * k_, lambda t, r0=r0, k_=k_, tall=tall: 0 * t + r0 * k_ * tall, s.plane([side(p, sd) for p in pts], d) if l.get('plain') else (0, 0, 1) if abs(d[2]) < .8 else (1, 0, 0), 2., (.45, .45)), 7, 12, n, 'knee', share=sh('knee' + nm[j]), thin=.5, dens=.7, least=(3, 5), clear=clear, info=info(j, span, L))      # the soft skin of the joint, in the gap between two stiff pieces
                    if flat[j]: s.shield(n, nm[j] + q, sd, sh, a, b, d, flat[j], info(j, span, L), key + 'e' + q if j == len(l['r']) - 1 else None); continue
                    add(n, fn, (16, 11, 14, 12)[j] if not l.get('form') else (18, 12, 18, 16)[j], 21 if not l.get('form') else 25, n, 'limb', share=sh(nm[j]), thin=(.2, .2, .25, .35)[j], dens=.9, least=(3, 4), clear=clear, info=info(j, span, L))
                    if l.get('hairs') and j < 4 and l.get('hair_on', (1,) * 4)[j]:      # long soft bristles, out of the edges of a leg, before and behind
                        m, long, *fine = l['hairs']; m = int(m * l.get('hair_on', (1., .5, 1.2, .7))[j]); g = np.random.default_rng(s.seed * 7 + len(s.S)); t = g.uniform(.12, .92 if j < 3 else .55, m); w = np.where(g.random(m) < .5, 0., .5) + g.normal(0, .07, m) + (.25 if l.get('form') else 0.); P, N = outward(fn, t, np.mod(w, 1.)); N = N * np.sign(((P - lerp(a, b, t[:, None])) * N).sum(-1).mean()); s.hairs('hair' + n, n, P - N * .003, N + .55 * d, long * np.exp(g.normal(0, .35, m)) * (1. if j < 3 else 1 - t), d * .25 + [0, 0, -.10], .22, *(fine or [.0030]))
                    if l.get('pincer') and j == len(l['r']) - 1:
                        r0 = l['r'][j][0]; out = s.parting(l, d, sd) * r0; g_ = l.get('gape', 0.); n2 = key + 'e' + q; bone(n2, nm[j - 1] + q, a + out * .9); add(n2, tube([a + out * 1.0 - d * r0 * .5, lerp(a, b, .5) + out * 2.1, b + out * .9] if not g_ else [a + out * .8 - d * r0 * .8, lerp(a, b, .30) + out * g_ * 1.05, lerp(a, b, .70) + out * g_ * 1.02, b + out * g_ * .62], [r0 * .72, r0 * .70, r0 * .45, r0 * .15] if not g_ else [r0 * .80, r0 * .72, r0 * .56, r0 * .22], ends=(.12, .08)), 9, 9, n2, 'limb', share=sh(key + 'e'), thin=.35, dens=.8, least=(3, 4), clear=clear, info=info(j, span, L))
                h0, r0, k2 = side(pts[0], sd), l['r'][0][0], unit(side(pts[1] - pts[0], sd)); inn = side([pts[0][0] * (.8 if key != 'claw' or 'slant' not in r['hull'] else .45), pts[0][1] - .16, pts[0][2] + (.07 if r.get('rear') else -.05)], sd); add(key + 'hip' + q, tube([inn, lerp(inn, h0, .62) - [0, 0, .015], h0 + k2 * r0 * .9], [r0 * k for k in l.get('hip', (1.7, 1.55, 1.1))], ends=(.1, .10)), *((10, 14) if 'hip' not in l else (12, 22)), 'thorax', 'limb', share=sh(key + 'hip'), thin=.15, dens=.7, least=(3, 5), clear=clear, info=info(-1, (0., 0.), 1.))
            if 'nets' in r: s.net(r['nets'], sd, q, sh)
            if 'polyp' in r: s.polyp(r['polyp'], sd, q, sh)
        return s
    def parting(s, l, d, sd): return unit(np.cross(d, side(l['grip'], sd))) * sd if 'grip' in l else unit(np.cross(d, [0, 1., 0]))      # which way a pincer's moving finger opens
    def flap(s, w):
        """the tail a crab carries folded under itself: line = from behind the shell, down and forward under the breast; wide, thick along it; joints = where on it each of its bones begins (flapa, flapb, .. as in a limb; not a1 and tail, by which the game knows a shrimp); rings = how many plates; cup = how much its sides bend in;
        fan = [[line, half widths], ..]: the blades at its end, the first the middle one, the others once a side. Unfolded and clapped shut it is how such a crab swims backward"""
        c = curve([A(p, float) for p in w['line']]); at = w.get('joints', [0., .28, .52, .78]); nm = ['flap' + 'abcd'[i] for i in range(len(at))]; n = w.get('rings', 6)
        for i, (k, t) in enumerate(zip(nm, at)): s.bone(k, 'thorax' if i == 0 else nm[i - 1], c(A(t, float)))
        seam = lambda u: np.exp(-((((u * n) % 1.) - .5) / .09) ** 2) * (u > .5 / n) * (u < 1 - .3 / n)
        t0 = tube(c, w['thick'], w['wide'], (0, 1, 0), w.get('square', 2.8), (.10, .16), shape=lambda u, a: 1 - (.16 - .04 * np.abs(np.sin(a))) * seam(u)); cup = _fn(w.get('cup', 0.))
        def f(u, v):      # its sides bend in round the body (cup: how far), so that nobody looks in between them
            P = t0(u, v); d = c.d(u); o = np.stack([d[..., 2], 0 * u, -d[..., 0]], -1) / (np.hypot(d[..., 0], d[..., 2])[..., None] + 1e-9); return P - o * (cup(u) * P[..., 1] ** 2)[..., None]
        s.add('flap', f, 40, 30, (nm, list(at)), 'flap', thin=.25, dens=.9, least=(8, 8), info=dict(rings=n))
        for i, (line, r) in enumerate(w.get('fan', [])):
            for sd, q in ((1, '_l'), (-1, '_r')) if i else ((1, ''),): m = 'flapfan%d' % i; s.add(m + q, tube([side(p, sd) for p in line], w.get('blade', .012), r, (0, 1, 0), 2., (.12, .22)), 10, 12, nm[-1], 'flap', share=None if sd > 0 else m + '_l', thin=.6, dens=.8, least=(4, 5), info=dict(rings=0))
    def bowl(s, w):
        """a mother crab's eggs, one round mass between her breast and the tail that holds it from below: at = its middle (x, z), half = half its length, width and height, top = how much narrower it is up where the legs leave the body, tip = how much its front hangs lower; r, colour, bead as a shrimp's eggs (coats.clutch).
        Every egg stands out of it as a ball (stand: how far, of its half width), so that the outline is a row of pearls; the rest of its roundness is in the skin. Bone eggsa"""
        (cx, cz), (a, b, h), r = w['at'], w['half'], w['r']; s.bone('eggsa', 'thorax', [cx, 0, cz + h]); n_ = lambda c: np.sign(c) * np.abs(c) ** .88
        def g(u, v):      # u = from her right to her left, v 0 = behind, .25 = under her, .5 = in front, .75 = its top
            y = -np.cos(np.pi * A(u, float)); k = np.sqrt(np.clip(1 - np.abs(y) ** 2.3, 0, 1)); q = A(v, float) * 2 * np.pi; c, d = -n_(np.cos(q)), -n_(np.sin(q)); Z = cz + h * d * k - w.get('tip', 0.) * c * k; X = cx + a * c * k; up = ss(d * k, -.1, 1.); P = np.stack([X, b * y * (1 - w.get('top', .3) * up), Z], -1); return P + unit(P - A([cx, 0, cz])) * (w.get('rough', .02) * noise(P * 4.5, s.seed + 76))[..., None]      # (never an even bowl: hundreds of eggs in bunches)
        from scipy.spatial import cKDTree
        R_ = np.random.default_rng(s.seed + 77); Q = g(np.arccos(1 - 2 * R_.random(60000)) / np.pi, R_.random(60000)); near = cKDTree(Q); free = np.ones(len(Q), bool); big = noise(Q * 9., s.seed + 78); at = []
        for i in range(len(Q)):
            if free[i]: at.append(i); free[near.query_ball_point(Q[i], r * 1.80 * np.exp(.16 * big[i]))] = False
        E = Q[at]; tree = cKDTree(E); ball = lambda P: np.sqrt(np.clip(1 - (tree.query(P.reshape(-1, 3))[0].reshape(P.shape[:-1]) / (1.02 * r)) ** 2, 0, 1)) * r; mid = A([cx, 0, cz])
        def f(u, v): P = g(u, v); return P + unit((P - mid) / A([a, b, h]) ** 2) * (w.get('stand', .5) * ball(P))[..., None]
        o_ = dict(seed=s.seed, r=r, at=E, rise=0., ball=True, bead=w.get('bead', 2.), colour=w['colour'])
        def paint(P, u, v, g_=None): B_ = g(u, v); C, _ = coats.clutch(B_, u, v, o_); return C, (1.15 - w.get('stand', .5)) * ball(B_)
        s.add('eggs', f, 78, 72, 'eggsa', 'egg', thin=.28, dens=2.4, least=(14, 14), info=dict()); s.S[-1].paint = paint if s.coat else (lambda P, u, v, *q: (np.full(P.shape, .5), 0 * u))
    def shield(s, n, own, sd, sh, a, b, d, w, info, finger):
        """one piece of a limb that is a broad plate: hi, lo = how far it reaches out from its line, away from the body and toward it; thick; face = the way its upper side looks; notch = [from, to, depth], where the finger lies in the lower edge"""
        nrm = unit(side(w['face'], sd)); nrm = unit(nrm - d * (nrm @ d)); out = np.cross(nrm, d) * sd; L = np.linalg.norm(b - a); hi, lo, th, bend = _fn(w['hi']), _fn(w['lo']), _fn(w['thick']), w.get('bow', .0); ax = curve([a - d * w.get('tuck', .05), lerp(a, b, .5) + out * bend * L + nrm * w.get('arch', .02) * L, b])
        mid = leaf(ax, out, lo, hi, camber=lambda t: sd * w.get('camber', .02) * np.sin(np.pi * np.clip(t, 0, 1)), teeth_lo=(lambda t: THORNS(t, w['teeth_lo'])) if 'teeth_lo' in w else None, teeth_hi=(lambda t: THORNS(t, w['teeth_hi'])) if 'teeth_hi' in w else None)
        ke = w.get('keel', [0, 1, 0]); skin = sheet(mid, lambda u, b: th(u) * (1 - w.get('edge', .72) * np.abs(b) ** w.get('flank', 3.4)) * (1 + ke[2] * np.exp(-((b - ke[0]) / ke[1]) ** 2)), 9, 6, face=nrm); s.add(n, skin, 34, 30, own, 'shield', thin=lambda u, v, P: .08 + .35 * ss(np.abs(np.where(v > .5, 3 - 4 * v, 4 * v - 1)), .75, 1.), share=sh(n[:-2]), dens=1.25, least=(8, 8), inner=.4, info=dict(info, skin=skin, name=n[:-2]))
        if finger and 'finger' in w:
            f = w['finger']; h0, h1 = (mid(A(p[0]), A(p[1])) for p in f['line']); c = curve([h0, lerp(h0, h1, .5) + out * f.get('bow', -.03) * L + nrm * .012, h1]); s.bone(finger, own, h0); m2 = leaf(c, out, f['lo'], f['hi'], camber=lambda t: sd * .012 * np.sin(np.pi * np.clip(t, 0, 1))); t2 = _fn(f['thick']); s.add(finger, sheet(m2, lambda u, b: t2(u) * (1 - .6 * np.abs(b) ** 2.2), 9, 6, face=nrm), 20, 18, finger, 'shield', thin=.2, share=sh(finger[:-2]), dens=1.1, least=(6, 6), inner=.4, info=dict(info, name=finger[:-2]))
    def net(s, w, sd, q, sh):
        """a mouth limb of five pieces that carries baskets of long hairs. pieces: each with its half widths from root to end, flat (how thick against its width), lobe = [where, how long, how far] of the round flap on its outer edge, arch = how far it bows out.
        fans: each stands on one piece (piece, span = where on it, root by root) and opens from .. parting .. to (degrees: 0 = out from the body, 90 = up, 180 = over the head). The hairs leave the edge they stand on side by side, bow away from the parting,
        lean back a little first and then come forward, and curl at their ends (curl: degrees), so that each fan is a basket, not a disc"""
        P = [side(p, sd) for p in w['line']]; way = unit(side(w['way'], sd)); up = A([0, 0, 1.]); up = unit(up - way * (up @ way)); hollow = np.cross(way, up) * sd; C = []
        for j, p in enumerate(w['pieces']):
            a, b = P[j], P[j + 1]; d = unit(b - a); n = 'net%d' % (j + 1); s.bone(n + q, 'net%d%s' % (j, q) if j else 'thorax', a); face = side(w['up'], sd); r = _fn(p['r']); r0 = p['r'][0]; out = way - d * (way @ d); path = [a - d * r0 * .4, lerp(a, b, .5) + unit(out) * p.get('arch', -.03), b + d * p.get('over', .02)]; sg = np.sign(np.cross(unit(face), d) @ way); lb = p.get('lobe', [.4, .2, 0.])
            f = tube(path, r, lambda t, r=r, p=p: r(t) * p['flat'], face, 2., p.get('ends', (.2, .25)), shape=lambda u, a, lb=lb, sg=sg: 1 + lb[2] * np.exp(-((u - lb[0]) / lb[1]) ** 2) * np.clip(np.cos(a) * sg, 0, 1) ** 1.5)
            s.add(n + q, f, 18, 18, n + q, 'net', share=sh(n), thin=.35, dens=.9, least=(3, 5), info=dict(j=j, sd=sd, sg=sg)); C.append((f.curve, r, p))
        g = np.random.default_rng(s.seed + 70 + (sd < 0)); H, B = [], []; K = w.get('points', 9); z = np.linspace(0, 1, K); zm = (z[1:] + z[:-1]) / 2
        for fan in w['fans']:
            m = fan['hairs']; k = np.linspace(0, 1, m); from_, part, to = fan['open']; deg = lerp(from_, to, k); c, r, p = C[fan['piece'] - 1]; t = np.interp(k, np.linspace(0, 1, len(fan['span'])), fan['span']); an = np.deg2rad(deg + g.normal(0, .5, m)); sign = np.where(deg < part, -1., 1.); away = np.clip(np.abs(deg - part) / 60, 0, 1)
            straight = way * np.cos(an)[:, None] + up * np.sin(an)[:, None]; an = an - sign * away * np.deg2rad(fan.get('comb', 20)); hair = way * np.cos(an)[:, None] + up * np.sin(an)[:, None]; turn = (up * np.cos(an)[:, None] - way * np.sin(an)[:, None]) * sign[:, None]; ax = c.d(t); off = unit(straight - ax * (straight * ax).sum(-1, keepdims=True)); long = fan['long'] * np.interp(k, np.linspace(0, 1, len(fan['reach'])), fan['reach']) * np.exp(g.normal(0, .035, m)); cup = fan.get('hollow', w.get('hollow', .3))
            lean = turn * (fan.get('bow', .5) * (.12 + .88 * away))[:, None] + hollow * cup; much = np.linalg.norm(lean, axis=1)[:, None, None]; ph = np.deg2rad(fan.get('curl', 95)) * np.clip(much / .6, 0, 1.25) * (zm ** 1.35)[None, :, None] - .16 * (cup > 0); D = hair[:, None] * np.cos(ph) + (lean[:, None] / (much + 1e-9)) * np.sin(ph)
            H.append(c(t)[:, None] + off[:, None] * (r(t) * .72)[:, None, None] + np.concatenate([np.zeros((m, 1, 3)), np.cumsum(D, 1) / (K - 1)], 1) * long[:, None, None]); B += ['net%d%s' % (fan['piece'], q)] * m
        H = np.concatenate(H)
        if 'sight' in w:      # no hair grows across what the eyes look at: sight = how wide the free way is at the eye, how fast it widens
            eye = A(s.r['eye']['at']); fine = np.linspace(0, 1, 60); Q = curve_all(H, fine); hit = np.zeros(Q.shape[:2], bool)
            def turned(X, about, deg): c_, s_ = np.cos(np.deg2rad(deg)), np.sin(np.deg2rad(deg)); y, z_ = (X[..., 1] - about[1]) * sd, X[..., 2] - about[2]; return np.stack([X[..., 0], (y * c_ - z_ * s_) * sd + about[1], z_ * c_ + y * s_ + about[2]], -1)
            outer = np.array([b[3] in '45' for b in B])[:, None, None]
            for down, fold in w.get('swing', [[0, 0]]):      # (and none does while it feeds: the arm swings out and down, its hand folds in; degrees)
                T = turned(np.where(outer, turned(Q, P[3], fold), Q), P[0], -down)
                for e in (1, -1): v = T - eye * [1, e, 1]; x = v[..., 0]; hit |= (x > -.03) & (np.hypot(v[..., 1] - e * .22 * x, v[..., 2] - .12 * x) < w['sight'][0] + w['sight'][1] * np.clip(x, 0, 2))
            end = np.where(hit.any(1), fine[np.argmax(hit, 1)] * .97, 1.); keep = end > .22; H = np.stack([curve_all(h[None], z * k)[0] for h, k in zip(H[keep], end[keep])]); B = [b for b, k in zip(B, keep) if k]
        s.hairs_at('netfan' + q, H, w.get('hair_r', .0032), B)
    def polyp(s, a, sd, q, sh):
        """the small anemone a boxer crab holds in each claw: a plump clear column that the claw pinches at its foot, a disc, and thick blunt fingers in rings round the disc's rim that lean out and curl up a little at their ends"""
        o, ax = side(a['at'], sd), unit(side(a['way'], sd)); l = s.r['limbs']['claw']; g_ = l.get('gape', 0.)
        if g_: p0, p1 = (side(p, sd) for p in l['line'][-2:]); d = unit(p1 - p0); o = lerp(p0, p1, .62) + s.parting(l, d, sd) * l['r'][-1][0] * g_ * .5      # its waist lies between the two fingers
        waist = a.get('waist', [(0, .62), (.09, .86), (.17, .80), (.27, .50), (.36, .62), (.52, 1.02), (.74, .94), (.90, 1.08), (1, 1.)]) if g_ else [(0, .55), (.16, .72), (.42, 1.05), (.72, .92), (.90, 1.08), (1, 1.)]; foot = a.get('foot', .42) if g_ else .12
        e1 = unit(np.cross(ax, [0, 0, 1.])); e2 = np.cross(ax, e1); bone, add = s.bone, s.add; bone('polyp' + q, a['held'] + q, o); cr = a['column']; rng = np.random.default_rng(s.seed + 40 + (sd < 0)); up = a['tall']
        top = o + ax * up * .90; k = 0; petal = a.get('petals'); steady = .4 if petal else 1.
        for i in range(6): bone('polyp%d%s' % (i + 1, q), 'polyp' + q, top)
        def column():
            add('polyp' + q, tube([o - ax * up * foot, o + ax * up * .45 - A([0, 0, 1.]) * up * .05, o + ax * up], [(p, cr * k_) for p, k_ in waist], ends=(.2, .10) if not a.get('petals') else (.2, .55)), 24, 24, 'polyp' + q, 'polyp', clear=True, soft='gel', thin=.6, share=sh('polyp'), dens=1.1, least=(5, 8), info=dict(k=0))
        if not petal: column()
        for ring, (n, lean, long, r0) in list(enumerate(a['rings']))[::-1 if petal else 1]:      # (clear flesh is laid on in this order: the hindmost ring first, or the far petals lie over the near ones)
            if petal and ring == 0: column()
            for i in range(n):
                w = (i + .5 * (ring % 2) + rng.normal(0, .10 * steady)) / n * 2 * np.pi; out = e1 * np.cos(w) + e2 * np.sin(w); le = np.deg2rad(lean + rng.normal(0, 6 * steady)); d = ax * np.cos(le) + out * np.sin(le); L = long * (1 + rng.normal(0, .12 * steady)); p0 = top + out * cr * lerp(.35, 1.0, ss(lean, 15, 75)) - ax * .012 * ring; bend = rng.normal(size=3) * L * a.get('wild', .06) + (ax * np.sin(le) - out * np.cos(le)) * L * a.get('curl', .16) - A([0, 0, 1.]) * L * a['hang'] + np.cross(ax, out) * L * a.get('swirl', 0.) * np.sin(2 * w + ring)
                own = 'finger%d' % (k % 3); name = own if sd > 0 and k < 3 else 'f%d_%d%s' % (ring, i, q); b = 'polyp%d%s' % (int(w / (2 * np.pi) * 6) % 6 + 1, q)
                add(name, tube([p0 - d * .03, p0 + d * L * .4 - bend * .30, p0 + d * L * .75 + bend * .10, p0 + d * L + bend], [(0, r0 * .80), (.25, r0 * .95), (.70, r0 * 1.04), (.90, r0 * .92), (1, r0 * .70)] if not petal else [(0, r0 * .80), (.20, r0 * .94), (.50, r0), (.76, r0 * .96), (.91, r0 * .82), (1, r0 * .62)], ends=(.05, .12) if not petal else (.05, .17)), 12 if not petal else 15, 10 if not petal else 12, b, 'finger', clear=True, soft='gel', thin=lambda u, v, P: .55 + .4 * u, share=None if name == own else own, dens=1.3, least=(3, 3) if petal else (3, 4), info=dict(long=L)); k += 1


if __name__ == '__main__': main(Crab)
