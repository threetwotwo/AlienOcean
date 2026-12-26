"""The push: what makes this species' shape its own, made stronger in long clean lines (record.style.shape).

A record holds the living fish's measured shape. Finding Nemo's fish keep that anatomy and then lean on it: the snapper's high shoulder, a trevally's sickles, a clownfish's
round head. record.style.shape says how far, in shares of what is there (0 = the living fish), and this one rule bends the whole record before anything is built from it, so the
form, the coat, the checks and the export all see one fish:

  top, bot, width   [[s, gain], ...]   the back's, the belly's and the half-width's height off the body's axis grows by gain at station s (share of SL from the mouth);
                                       a smooth curve runs through the points, so a push can only be a long swell or a long taper, never a lump
  eye               x                  the eye's and the orbit's size, times this; the style's own bigger eye comes on top, both together within the limit (ao_style.record_style)
  fins              {fin: {len, fan, sweep}}   d1, d2, an, d: heights over the body's edge times len, leaning back by sweep of their height; caudal, pectoral, pelvic: length from
                                       the root times len, spread across it times fan. A fin's root stays where it is on the skin.

The mouth, jaws, gill cover, girdle and nostrils ride along at the same share of the section they sat at (reseat.py); the coat's marks are laid in those shares already.
The body's axis runs from the mouth's front to the middle of the tail's root.

A push stays inside its species (LIMIT). Pushed by a quarter, a clownfish had lost its face and a trevally had borrowed another jack's forehead (Gary, 24 Dec 2026: "Fish should not be
pushed to a point that they look like an entirely different species"). So the living fish of one species set how far: seven bluestripe snappers of one reef stand within 2 % SL of each other,
a twentieth of their depth, and their fins, raised or half folded, within about a seventh. More is refused, not trimmed: what is too far is a question for the picture, not for the maker.
Prior work: the caricature study of 15 Nov pushed single bones and swellings and was turned down ("lumpier"); this pushes only the outline's own long curves."""
import copy, json
import numpy as np

KEYS = ('top', 'bot', 'width', 'eye', 'fins')
FIN_KEYS = ('len', 'fan', 'sweep')
LIMIT = dict(top=0.06, bot=0.06, width=0.08, eye=0.10, len=0.15, fan=0.15, sweep=0.15)      # how far a push may go from the living fish (share)
FINS_MEET, MEET_EASE = 0.012, 0.4      # DEFAULTS: back fins whose traced edges come this near (SL) are two parts of one; each goes over to the push they share over this much of its length
STATIONS = 160        # DEFAULT: outline points a pushed edge is written at
ROOT_EASE = 0.9       # DEFAULT: a side fin's or a tail's spread reaches its full push this share of the fin's length from the root, so the root keeps the body's height
r2 = lambda v: round(float(v), 2)


def curve(points):
    """gains between the stated stations: a natural cubic through them, held level past the ends"""
    from scipy.interpolate import CubicSpline
    P = np.asarray(points, float); c = CubicSpline(P[:, 0], P[:, 1], bc_type='natural'); return lambda s: 1.0 + c(np.clip(s, P[0, 0], P[-1, 0]))


def edge_of(P):
    a = np.array(sorted([float(u), float(y)] for u, y in P)); return lambda u: np.interp(u, a[:, 0], a[:, 1])


def axis(R):
    """the body's own axis as y(u): from the mouth's front to the middle of the tail's root. A mouth whose line was set off the axis (living file, mouth.front) says by how much: the axis stays where it was"""
    O = R['outline']; SL = float(O['end']); m = R['mouth']['seam'][0][1] - float(R['mouth'].get('_off_axis') or 0); e = 0.5 * float(edge_of(O['top'])(SL) + edge_of(O['bot'])(SL)); return lambda u: m + (e - m) * np.asarray(u, float) / SL


def fin_heights(m, skin, sgn):
    """an unpaired fin's traced edge as (u, height over the skin)"""
    E = np.asarray(m['edge'], float); return np.c_[E[:, 0], sgn * (E[:, 1] - skin(E[:, 0]))]


def grown(E, root, length=1.0, fan=1.0):
    """a fan of rays drawn out from its root: length along the line from the root's middle to the farthest tip, fan across it (eased in from the root)"""
    E = np.asarray(E, float); o = np.mean(np.asarray(root, float)[[0, -1]], 0); d = E - o; far = d[np.argmax(np.linalg.norm(d, axis=1))]; L = np.linalg.norm(far); a = far / L; b = np.array([-a[1], a[0]])
    p, q = d @ a, d @ b; t = np.clip(p / (ROOT_EASE * L), 0, 1); t = t * t * (3 - 2 * t); return o + np.outer(p * (1 + (length - 1) * t), a) + np.outer(q * (1 + (fan - 1) * t), b)



def of(path):
    """the push a record file states (record.style.shape), or None"""
    D = json.load(open(path)); return ((D.get('record', D).get('style') or {}).get('shape')) or None


def push(R, S):
    """bends record R (native units, edited in place) by S = record.style.shape"""
    from . import reseat as RS
    bad = {k for k in S if k[0] != '_'} - set(KEYS)
    if bad: raise ValueError(f'unknown push {sorted(bad)} in record.style.shape; known: {KEYS}')
    F = {k: v for k, v in (S.get('fins') or {}).items() if k[0] != '_'}; was = dict(outline=copy.deepcopy(R['outline']), skeleton=dict(median=copy.deepcopy(R['skeleton']['median'])))
    for k, v in F.items():
        if set(v) - set(FIN_KEYS): raise ValueError(f'unknown push {sorted(set(v) - set(FIN_KEYS))} for fin {k}; known: {FIN_KEYS}')
    far = [(k, max(np.abs(curve(S[k])(np.linspace(0, 1, 201)) - 1))) for k in ('top', 'bot', 'width') if S.get(k)] + [('eye', abs(float(S.get('eye', 1)) - 1))] + \
          [(f'{k} {q}', abs(float(v[q]) - (q != 'sweep'))) for k, v in F.items() for q in v]
    far = [f'{k} {v:.2f}' for k, v in far if v > LIMIT[k.split()[-1]] + 1e-3]
    if far: raise ValueError(f'pushed out of its species: {", ".join(far)} (record.style.shape; at most {LIMIT})')
    O = R['outline']; SL = float(O['end']); ax = axis(R); old = {k: copy.deepcopy(O[k]) for k in ('top', 'bot')}; skin0 = {k: edge_of(O[k]) for k in old}; sk = R['skeleton']; M = sk['median']
    for k in ('top', 'bot'):
        if S.get(k):
            g = curve(S[k]); u = np.unique(np.r_[np.linspace(0, SL, STATIONS), [p[0] for p in O[k]]]); O[k] = [[r2(a), round(float(ax(a) + (skin0[k](a) - ax(a)) * g(a / SL)), 3)] for a in u]
    E = sk['eye']; grow = float(S.get('eye', 1)); big = dict(E, **{k: round(E[k] * grow, 3) for k in ('R', 'orbitR') if k in E}); slide = RS.round_eye(R, big) if grow != 1 else None
    RS.reseat(R, old['top'], old['bot'], slide=slide); E.update({k: big[k] for k in ('R', 'orbitR') if k in big})
    if S.get('width'): g = curve(S['width']); RS.widen(R, lambda u: g(u / SL))
    ride(R, old, F); carry_marks(R, was)


def ride(R, old, F={}, skip=()):
    """every fin (but skip) goes with the skin it stands on, from the outline `old` to the record's own, and grows by F = {fin: {len, fan, sweep}}"""
    from . import reseat as RS
    O = R['outline']; SL = float(O['end']); sk = R['skeleton']; M = sk['median']; skin0, skin = ({k: edge_of(q[k]) for k in ('top', 'bot')} for q in (old, O))
    push = lambda k: np.array([float(F.get(k, {}).get('len', 1)), float(F.get(k, {}).get('sweep', 0))]); E1, E2 = (np.asarray((M.get(k) or {}).get('edge') or [[np.inf] * 2], float) for k in ('d1', 'd2'))
    meet = {'d1': (E1[-1, 0], 0.5 * (push('d1') + push('d2'))), 'd2': (E2[0, 0], 0.5 * (push('d1') + push('d2')))} if np.isfinite(E1[-1, 0] + E2[0, 0]) and np.linalg.norm(E1[-1] - E2[0]) < FINS_MEET * SL else {}
    for k, side, sgn in (('d1', 'top', 1), ('d2', 'top', 1), ('d', 'top', 1), ('an', 'bot', -1)):
        if k not in M or k in skip: continue
        l, sw = push(k)
        if M[k].get('edge'):
            H = fin_heights(M[k], skin0[side], sgn); lu, su = np.full(len(H), l), np.full(len(H), sw)
            if k in meet:      # (two parts of one fin are pushed alike where they meet, each by its own share from there on: apart, a sergeant major's soft part stood a step over its spines)
                w = np.clip(1 - np.abs(H[:, 0] - meet[k][0]) / (MEET_EASE * np.ptp(H[:, 0])), 0, 1); w = w * w * (3 - 2 * w); lu, su = lu + (meet[k][1][0] - l) * w, su + (meet[k][1][1] - sw) * w
            u, h = H[:, 0] + np.maximum(H[:, 1], 0) * su, H[:, 1] * np.where(H[:, 1] > 0, lu, 1); M[k]['edge'] = [[r2(a), r2(skin[side](a) + sgn * b)] for a, b in zip(u, h)]
        M[k]['h'] = [round(v * l, 2) for v in M[k]['h']]
    C = M['caudal']; q = F.get('caudal', {})
    if C.get('edge') and 'caudal' not in skip:
        E = np.asarray(C['edge'], float); u0 = E[[0, -1], 0].mean(); root = np.array([[u0, skin0['top'](u0)], [u0, skin0['bot'](u0)]]); st = float((skin['top'](u0) - skin['bot'](u0)) / (skin0['top'](u0) - skin0['bot'](u0)))
        o = root.mean(0); dy = np.array([0, 0.5 * float(skin['top'](u0) + skin['bot'](u0)) - o[1]]); L = np.abs(E[:, 0] - u0).max(); t = np.clip((E[:, 0] - u0) / (ROOT_EASE * L), 0, 1); t = t * t * (3 - 2 * t)
        C['edge'] = [[r2(a), r2(b)] for a, b in np.c_[u0 + (E[:, 0] - u0) * (1 + (float(q.get('len', 1)) - 1) * t), o[1] + (E[:, 1] - o[1]) * (st + (float(q.get('fan', 1)) - st) * t)] + dy]
    C['len'] = round(C['len'] * float(q.get('len', 1)), 2)
    if 'spread' in C: C['spread'] = round(C['spread'] * float(q.get('fan', 1)), 1)
    SM = RS.SectionMap(old['top'], old['bot'], O['top'], O['bot'])
    for k in ('pectoral', 'pelvic'):
        p = sk.get(k); q = F.get(k, {})
        if not p or k in skip: continue
        if p.get('edge') and p.get('base_line'):       # (its base moved with the skin it stands on: the whole fin goes with it, then grows from there)
            B = np.asarray(p['base_line'], float); dy = np.mean([SM.Y(u, y) - y for u, y in B]); B[:, 1] += dy; E = np.asarray(p['edge'], float) + [0, dy]
            p['edge'] = [[r2(a), r2(b)] for a, b in grown(E, B, float(q.get('len', 1)), float(q.get('fan', 1)))]; p['base_line'] = [[r2(a), r2(b)] for a, b in B]
        p['length'] = round(p['length'] * float(q.get('len', 1)), 4)


def reach(E, u):
    """how high a fin's edge E [[u, height], ...] stands at u: its highest point there, 0 where it has none"""
    E = np.asarray(E, float); a, b = E[:-1], E[1:]; k = (np.minimum(a[:, 0], b[:, 0]) <= u) & (np.maximum(a[:, 0], b[:, 0]) >= u); d = b[k, 0] - a[k, 0]
    return max(0.0, float(np.max(a[k, 1] + np.where(np.abs(d) > 1e-9, (u - a[k, 0]) / np.where(np.abs(d) > 1e-9, d, 1), 1) * (b[k, 1] - a[k, 1]), initial=0)))


def carry_marks(R, was):
    """a band of the coat that runs on over a fin (paint.marks run_on, drawn by fins._run_on) goes as far up the new fin as it went up the old one: its heights are shares of the body's half depth,
    and on a taller fin a clownfish's white band stopped half way with a straight cut (24 Dec). was: the record before its shape changed"""
    SL = float(R['outline']['end']); half = lambda Q, u: 0.5 * float(edge_of(Q['outline']['top'])(u) - edge_of(Q['outline']['bot'])(u))

    def high(Q, u, up):      # the tallest fin over the back (up) or under the belly there; behind the tail's root the tail's own half height over the stalk's
        M = Q['skeleton']['median']
        if u > SL: E = np.asarray(M['caudal'].get('edge') or [[u, 0]], float); a = 0.5 * float(edge_of(Q['outline']['top'])(SL) + edge_of(Q['outline']['bot'])(SL)); return max(reach(np.c_[E[:, 0], (1 if up else -1) * (E[:, 1] - a)], u) - half(Q, SL), 0)
        return max([reach(fin_heights(M[k], edge_of(Q['outline'][s]), g), u) for k, s, g in (('d1', 'top', 1), ('d2', 'top', 1), ('d', 'top', 1), ('an', 'bot', -1)) if (g > 0) == up and (M.get(k) or {}).get('edge')] or [0])
    for m in (R.get('paint') or {}).get('marks') or []:
        if not (isinstance(m, dict) and m.get('run_on')): continue
        (m.get('prepattern') or {}).pop('places', None)          # (seen on the fish as it was: the heights go with its new shape)
        for o in (m.get('prepattern') or {}).get('outlines') or []:
            for p in o:
                over = abs(p[1]) - 1
                if over <= 0: continue
                u = p[0] * SL; h0, h1 = high(was, u, p[1] > 0), high(R, u, p[1] > 0); d0, d1 = half(was, min(u, SL)), half(R, min(u, SL))
                if h0 > 0 and h1 > 0: p[1] = round(float(np.sign(p[1]) * (1 + over * h1 / h0 * d0 / d1)), 3)


def reference(ref, path):
    """the silhouettes this record is to be held against (silhouette.py). The traced ones (ref) are the museum specimen's; where the record took the living fish's shape (species_tracer.living) or a
    push, they are bent by the same amounts: side = the drawn body and unpaired fins, top and front = the traced ones at the new width and depth. ref as it is for any other record."""
    R0 = json.load(open(path))['record']; R = load(path)['record']; O = R['outline']; was = {**{k: R0['outline'][k] for k in ('top', 'bot', 'hw')}, **(R0['outline'].get('_before_living') or {})}
    if '_before_living' not in O and not (R0.get('style') or {}).get('shape'): return ref
    SL = float(O['end']); M = R['skeleton']['median']; ax = axis(R); e = {k: edge_of(O[k]) for k in ('top', 'bot', 'hw')}; b = {k: edge_of(was[k]) for k in ('top', 'bot', 'hw')}; u = np.linspace(0, SL, 200)
    body = np.r_[np.c_[u, e['top'](u)], np.c_[u, e['bot'](u)][::-1]] / SL; parts = [body.tolist()]
    for k in ('d1', 'd2', 'd', 'an', 'caudal'):
        if M.get(k, {}).get('edge'): E = np.asarray(M[k]['edge'], float); back = np.c_[E[[-1, 0], 0], ax(E[[-1, 0], 0])]; parts.append((np.r_[E, back] / SL).tolist())
    new = dict(ref, side=parts[0], side_parts=parts, side_body=parts[0], source='the record\'s own living shape' + (', pushed (record.style.shape)' if (R0.get('style') or {}).get('shape') else ''))
    wide = lambda x: e['hw'](x) / np.maximum(b['hw'](x), 1e-6)
    if ref.get('top'): new['top'] = [[x, z * float(wide(np.clip(x, 0.01, 1) * SL))] for x, z in ref['top']]
    if ref.get('front'):
        # a head-on photo shows the whole fish, so its edges are the widest, highest and lowest the body gets anywhere; a slice shows one station
        at = u if ref.get('front_kind') != 'section' else np.array([float(ref.get('front_u', ref.get('u'))) * SL]); (t0, b0, w0), (t1, b1, w1) = [(f['top'](at).max(), f['bot'](at).min(), f['hw'](at).max()) for f in (b, e)]
        new['front'] = [[z * float(w1 / w0), float((b1 + (y * SL - b0) / (t0 - b0) * (t1 - b1)) / SL)] for z, y in ref['front']]
    return new


def load(path):
    """a record file as the maker builds it: the living fish, pushed by its own record.style.shape (none: as it stands)"""
    D = json.load(open(path)); R = D['record']; S = (R.get('style') or {}).get('shape')
    if S: push(R, S)
    return D
