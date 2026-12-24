"""reseat.py: the head and the fin roots ride the body when its outline changes. GENERATOR RULE (Species 20 Nov 2026; Creature Sculptor 15:46Z chose option (a): "make it the generator rule,
not a one-off pass, so any later outline change carries the head with it").

The builder reads the head's inner parts (jaw bones, lips, mouth seam and corner, gill cover and throat bones, pectoral girdle,
skull rows, nostrils, muscles) and the fin bases as ABSOLUTE (u, y) record positions; it does not re-fit them when outline.top /
outline.bot change. So whenever any tool changes the outline it must call reseat() with the old outline:

  every absolute position keeps its SECTION FRACTION  f = (y - bot(u)) / (top(u) - bot(u))  on the outline it was placed on and
  takes its y on the new one:  y' = bot'(u) + f (top'(u) - bot'(u)).  u never changes (so gape length in u is kept for the lips and
  seam), z never changes (outline.hw is not touched), and relative numbers (radii, depths, widths, spans, heights, fractions,
  teeth rows, fin heights) are never touched. u outside the outline uses the nearest end section. Eye-anchored muscles move with
  the eye (eye_dy). No species names: one rule for every outline record.

Which numbers are positions follows the Sculptor's own record walk (tools/creature_sculpt/cage/stress/warp.js: 3-number arrays
[u, y, z], ["s", u, y, z] surface points, y / y0 / y1 / endY keys, and the [u, y] pair lists named in Y2), plus three it leaves out:
opercle.margin, gills.opening, jaw.maxPlate, lips.groove, tail.fleshEnd ([u, y] pairs), cavity.endY (at cavity.end),
skull.braincase rows [u, half width, top, bottom] and single places named `at` (the preopercle's notch).

Used by the tracer (species_tracer.write: a new trace; species_tracer.living: the living fish's body) and by the maker's own push (shape.py). It lived in the tracer until 24 Dec 2026.

    from creature_maker import reseat; log = reseat.reseat(record, old_top, old_bot, eye_dy=0.0)     (record = R['record'], edited in place)
    log = {'moved': [(path, old_y, new_y)], 'kept': [(path, why)]}  -- 'kept' lists every array it chose NOT to move, for review.
"""
import numpy as np

BLOCKS = ('jaw', 'mouth', 'lips', 'cavity', 'nostrilA', 'nostrilP', 'gill', 'muscles', 'tail')
SKEL = ('skull', 'jawJoint', 'gills', 'pectoral', 'pelvic', 'scutes', 'eye')
SKIP = {'gaze', 'axis', 'r', 'span', 'sweep', 'lean', 'h', 'prof', 'z', 'teeth', 'rootHw', 'thick', 'flare', 'kinds', 'eye'}
Y2 = {'seam', 'floor', 'innerTop', 'tri', 'margin', 'fleshEnd', 'opening', 'maxPlate', 'groove'}
YKEYS = ('y', 'y0', 'y1', 'endY')
num = lambda x: isinstance(x, (int, float)) and not isinstance(x, bool)


def _edge(pts):
    a = np.array(sorted(([float(p[0]), float(p[1])] for p in pts), key=lambda p: p[0]))
    return a[:, 0], a[:, 1]


class SectionMap:
    def __init__(s, old_top, old_bot, new_top, new_bot):
        s.o = (_edge(old_top), _edge(old_bot)); s.n = (_edge(new_top), _edge(new_bot))

    @staticmethod
    def _sec(e, u):
        (tu, ty), (bu, by) = e
        return float(np.interp(u, bu, by)), float(np.interp(u, tu, ty))

    def frac(s, u, y):
        b0, t0 = s._sec(s.o, u); return (y - b0) / (t0 - b0) if t0 - b0 > 1e-6 else 0.5

    def Y(s, u, y, to=None):      # to: the place moved along the body too; it keeps its share of the section there
        b0, t0 = s._sec(s.o, u); b1, t1 = s._sec(s.n, u if to is None else to)
        if t0 - b0 < 1e-6: return y + 0.5 * (b1 + t1 - b0 - t0)
        return b1 + (y - b0) / (t0 - b0) * (t1 - b1)


def _r(v): return round(v, 2)


def reseat(rec, old_top, old_bot, eye_dy=0.0, slide=None):
    # slide (a function of u): the cheek's bones and the gill cover (skeleton.gills) also move along the body, where the eye in front of them did
    o = rec['outline']; M = SectionMap(old_top, old_bot, o['top'], o['bot']); log = {'moved': [], 'kept': []}

    go = [lambda u: u]

    def mv(path, u, y):
        y2 = _r(M.Y(u, y, go[0](u))); log['moved'].append((path, y, y2)); return y2

    def walk(x, path, key):
        if isinstance(x, dict):
            u_sib = x.get('u', x.get('u0', x.get('end')))
            if isinstance(u_sib, list) and len(u_sib) == 2 and all(num(v) for v in u_sib): u_sib = 0.5 * (u_sib[0] + u_sib[1])
            for k in list(x):
                if k.startswith('_'): continue
                if k in SKIP: continue
                if k in YKEYS and num(x[k]):
                    if num(u_sib): x[k] = mv(path + '.' + k, u_sib, x[k])
                    else: log['kept'].append((path + '.' + k, 'no u beside it'))
                elif k == 'arches' and isinstance(x[k], dict): arches(x[k], path + '.arches')
                elif k == 'braincase' and isinstance(x[k], list):
                    x[k] = [[r[0], r[1], mv(path + '.braincase.top', r[0], r[2]), mv(path + '.braincase.bot', r[0], r[3])] + list(r[4:]) for r in x[k]]
                elif k == 'box' and isinstance(x[k], list) and len(x[k]) == 2: x[k] = box(x[k], path + '.box')
                else: x[k] = walk(x[k], path + '.' + k, k)
            return x
        if isinstance(x, list):
            if len(x) == 3 and all(num(v) for v in x): return [_r(go[0](x[0])), mv(path, x[0], x[1]), x[2]]
            if len(x) == 4 and x[0] == 's' and all(num(v) for v in x[1:]): return ['s', x[1], mv(path, x[1], x[2]), x[3]]
            if x and all(isinstance(p, list) and len(p) == 2 and all(num(v) for v in p) for p in x):
                if key in Y2: return [[_r(go[0](p[0])), mv(path, p[0], p[1])] for p in x]
                log['kept'].append((path, '[u, value] pairs, not positions')); return x
            if key == 'at' and len(x) == 2 and all(num(v) for v in x): return [_r(go[0](x[0])), mv(path, x[0], x[1])]      # one place on the side (a preopercle's notch)
            if x and all(num(v) for v in x): log['kept'].append((path, 'plain number list')); return x
            return [walk(v, path, key) for v in x]
        return x

    def arches(a, path):
        n, u0, du = a.get('n', 1), a.get('u0', 0.0), a.get('du', 0.0); uc = u0 + du * (n - 1) / 2.0
        a['pts'] = [[[p[0], _r(M.Y(uc + p[0], p[1])), p[2]] for p in seg] for seg in a.get('pts', [])]
        log['moved'].append((path + '.pts', 'template', 'section at the arches\' middle u %.1f' % uc))

    def box(b, path):
        ua, ub = sorted([b[0][0], b[1][0]]); us = np.linspace(ua, ub, 25); lo, hi = (0, 1) if b[0][1] <= b[1][1] else (1, 0)
        ylo = _r(min(M.Y(u, b[lo][1]) for u in us)); yhi = _r(max(M.Y(u, b[hi][1]) for u in us))
        out = [list(b[0]), list(b[1])]; out[lo][1] = ylo; out[hi][1] = yhi
        log['moved'].append((path, (b[lo][1], b[hi][1]), (ylo, yhi))); return out

    for k in BLOCKS:
        if k not in rec: continue
        if k == 'muscles':
            for g in rec[k]:
                if g == 'eye' and isinstance(rec[k][g], dict):
                    for m, v in rec[k][g].items():
                        if isinstance(v, list) and len(v) == 3 and all(num(q) for q in v):
                            rec[k][g][m] = [v[0], _r(v[1] + eye_dy), v[2]]; log['moved'].append(('muscles.eye.' + m, v[1], rec[k][g][m][1]))
                elif not g.startswith('_'): rec[k][g] = walk(rec[k][g], 'muscles.' + g, g)
        elif k == 'tail': rec[k] = {kk: (walk(vv, 'tail.' + kk, kk) if kk == 'fleshEnd' else vv) for kk, vv in rec[k].items()}
        else: rec[k] = walk(rec[k], k, k)
    sk = rec.get('skeleton', {})
    for k in SKEL:
        if k not in sk: continue
        if k == 'eye':
            e = sk['eye']
            if num(e.get('y')) and num(e.get('u')): e['y'] = mv('skeleton.eye.y', e['u'], e['y'])
            continue
        go[0] = slide if slide and k == 'gills' else (lambda u: u); sk[k] = walk(sk[k], 'skeleton.' + k, k); go[0] = lambda u: u
    return log



LID_R = 1.52         # the skin a blink slides (the shader's soft lids, faces thread 24 Dec: out to 1.35 of the eye's radius) x the style's own 1.12: no nostril inside it


def round_eye(rec, new):
    """an eye that moves or grows (new: u, R, orbitR, record units) takes its neighbours with it: the nostrils keep their share of the way from the mouth to the orbit and
    stay clear of the skin that slides in a blink (LID_R), and the cheek's bones are pushed together between the orbit and the gill opening, from the jaw joint back (a clownfish's preopercle stood inside its new eye). Moves the nostrils
    now; -> the slide for reseat(), a function of u"""
    e = rec['skeleton']['eye']; orb = lambda q, R: float(q.get('orbitR') or R / 0.8); a0, a1 = orb(e, e['R']), orb(new, new['R']); f0, f1 = e['u'] - a0, new['u'] - max(a1, LID_R * float(new['R']))
    for k in ('nostrilA', 'nostrilP'):
        n = rec.get(k)
        if isinstance(n, dict) and num(n.get('u')): n['u'] = _r(n['u'] * f1 / f0 if n['u'] < f0 and f0 > 0 < f1 else n['u'] + new['u'] - e['u'])
    j, g, end = rec['skeleton'].get('jawJoint', [0])[0], rec['gill']['u'], rec['outline']['end']; a = [0.0, j, e['u'] + a0, g, end]; b = [0.0, j, new['u'] + a1, g, end]
    if a != sorted(a) or b != sorted(b): return None
    return lambda u: float(np.interp(u, a, b))


def widen(rec, gain):
    """a wider or narrower body: outline.hw times gain(u), and with it every z of the jaws and lips, which lie on it (gain: a function of u, 1 = as it was)."""
    O = rec['outline']; O['hw'] = [[u, round(w * float(gain(u)), 3)] for u, w in O['hw']]

    def walk(x):
        if isinstance(x, dict): return {k: (v if k[0] == '_' or k in SKIP else walk(v)) for k, v in x.items()}
        if isinstance(x, list):
            if len(x) == 3 and all(num(v) for v in x): return [x[0], x[1], round(x[2] * float(gain(x[0])), 3)]
            return [walk(v) for v in x]
        return x
    for k in ('jaw', 'lips'):
        if isinstance(rec.get(k), dict): rec[k] = walk(rec[k])
