"""Teeth: the record's own rows and canines (record teeth.jaws) set on the jaws as solids of their own. A tooth is a bony cone fixed
to the jaw through the gum, not a fold of the skin, so the cage is never edited (the old cage's rule: blueprints parts/teeth.js v3,
ported: its record fields, its places along and across the gum, its lean and hook).

Record teeth.jaws.up / lo: rows [{n, tall, wid, lean, from, to, in}] (n teeth a side; tall = how far a grown tooth stands out of the gum, a share of the mouth's length from its tip to its corner,
which a photo shows; or len, a share of the jaw's depth there; wid the base's width as a share of that; lean in degrees, + forward; from / to the shares of the jaw from tip to rictus; in = how far in from
the lip, as a share of the jaw's depth; rise = [front, middle, back] sizes along the row; crown: 'incisor' = flat, square-ended teeth side by side (notch = the share of them with a notch in the edge);
fill = a close-set row: the n teeth share from .. to between them and each is this share of its place wide (.87 at most, ROOM), whatever gum they stand on, in place of wid;
'villiform' = a band of hundreds of minute teeth; not given: cones) and canines [{at, tall or len, wid, curve, lean}] (curve in degrees, + hooked back).
A record with no rows (a beak, a toothless jaw) gets none. Rigid: every vertex of a tooth takes the skin weights of its root.
"""
import numpy as np

SINK = 0.35        # DEFAULT: a tooth's root goes this share of its length into the gum (no gap under it at any gape)
FINE = 0.010       # DEFAULT (SL): a tooth shorter than this is four-sided with one ring (12 triangles: 5 mm on a 52 cm fish); a longer one is five-sided with two
SKIN_MG = 0.0012   # DEFAULT (SL): with the mouth shut a tooth's tip stays this far under the skin
LEN_MIN = 0.4      # DEFAULT: a tooth that would have to be shorter than this share of its record length is left out (and counted)
DOWN = 0.6         # DEFAULT: how far a tooth stands across the mouth (up or down) rather than square to the gum, which faces inward along the jaw's sides


AROUND = 1.45      # ESTIMATE: the gum's edge over the mouth line's length in the side view (1.62 clownfish, 1.25 sergeant major)
DEPTH = 0.12       # DEFAULT: a jaw's depth as a share of the mouth's length, where the record has no lips.upEdge / jaw.dentary to read it from

BAND = 0.5         # DEFAULT: a row whose teeth are shorter than this share of the jaw's longest row is a villiform band, a rough patch behind the biting teeth: it is left to the
                   # lining's own map, whatever size a style draws teeth at (as solids: a second broken row of specks behind the first)
# A villiform band's teeth are hundreds and each finer than anything the maker draws: the record's 20 to 40 slender cones stood along a flashlight fish's jaw as a deep-sea
# fish's needles (25 Dec). The band is painted on the lining (blender/interior.py tooth_band) and has no solids
GOLD = 0.6180339887      # (the golden ratio's fraction: a run of values that never repeats and never bunches)
YOUNG = 0.72       # DEFAULT, ESTIMATE: the youngest tooth in a row stands this share of a grown one (0.38 gave a broken row of specks and spikes, 23 Dec; 0.6 still read as one)
STAGGER = 0.42     # DEFAULT, ESTIMATE: a tooth stands up to this share of the ROOM beside it off its even place. (A share of the row's whole spacing threw stout teeth on top of each other
                   # and left holes as wide as three: a clownfish's lower lip with a cluster at each side and an empty middle, 24 Dec)
PITCH = 1.2        # DEFAULT, ESTIMATE: a row holds the record's number of teeth, or as many as stand this many of their widths apart. A style draws a tooth stouter; how many then
                   # fit is the row's to say. (Halved in the style by a number of its own they filled half their row and read as missing)
TILT = 10.0        # DEFAULT, ESTIMATE (deg): and leans up to this much its own way
RISE = (1.35, 1.05, 0.75)      # DEFAULT, ESTIMATE: a row's teeth at its front, its middle and its back, times the record's length (record: rise)
SEEN = 0.0022      # DEFAULT (SL): a shorter tooth (a villiform band's: half a millimetre on a hand-long fish) is a rough patch, not a tooth one can tell from
                   # the next. As solids they stood about the lining as grey specks; they are left to the lining's own map
ROOM = 1.15        # DEFAULT: neighbours in a row stand this many of their mean widths apart: each tooth has its own socket in the bone. The fangs of
                   # a snapper's upper jaw had grown through each other into one bundle (23 Dec)
BLUNT = ((0.45, 0.90), (0.80, 0.58))    # DEFAULT, ESTIMATE: a conical tooth's outline (height share, width share): stout to half its height and then drawn to a
                   # rounded end, as a biting fish's teeth are. A straight cone on three sides is a thorn
FANG = ((0.28, 0.86), (0.58, 0.58), (0.84, 0.28))    # DEFAULT, ESTIMATE: ... and a canine's: a slender cone that narrows from the gum on, slightly rounded. With the biting
                   # teeth's outline a snapper's front pairs stood in its open mouth as four flat pegs, seen head-on (24 Dec)
INCISOR = ((0.55, 1.0), (0.93, 0.86))    # a grazing or plankton picking damselfish's: as wide at the end as at the gum, the corners rounded (FAO guide, Western Central Pacific, Pomacentridae
                   # Fig. 4b). Drawn as cones a sergeant major's row read head-on as a shark's (24 Dec)
FLAT = 0.45        # DEFAULT, ESTIMATE: an incisor's thickness, front to back, over its width
EVEN = 0.5         # DEFAULT, ESTIMATE: incisors make one cutting edge: they differ in height by this share of what cones do
CLOSED = 1.04      # DEFAULT, ESTIMATE: ... and stand side by side, a hair apart (Allen, Abudefduf: 'uniserial, close-set'), none off its even place: spaced like cones they stood in clumps of two and three (judge 39, 28 Dec)
SHED = 0.05        # DEFAULT, ESTIMATE: ... and so many of its places are empty for now: a tooth shed, the next one still in the gum. Not where one cutting edge is made of them
UNIFORM = False    # planted fault: the comb
LOCAL = False      # planted fault: a tooth as tall as the jaw is deep under it
CROWDED = False    # planted fault: teeth where the record's shares put them, through each other or not


def _at(T, u): T = np.asarray(T, float); return float(np.interp(u, T[:, 0], T[:, 1]))


def jaw_depth(R, up, u):
    """the jaw's depth at u (record units): upper = the mouth's seam up to the lip's edge, lower = the seam down to the jaw bone's lower edge"""
    s = _at(R['mouth']['seam'], u); L = R.get('lips') or {}; J = R.get('jaw') or {}
    if not (L.get('upEdge') if up else J.get('dentary')): return DEPTH * float(np.linalg.norm(np.subtract(R['mouth']['seam'][-1], R['mouth']['seam'][0])[:2]))
    if up: return max(0.0, _at([p[:2] for p in L['upEdge']], u) - s)
    return max(0.0, s - _at([p[:2] for p in J['dentary']], u) + (_at(J['dentDepth'], u) if J.get('dentDepth') else 0.0))


def slots(R, up, edge=None, side=1):
    """[(place along the jaw 0..1, inset, length, width share, lean, curve, crown)] of one side of one jaw; lengths and insets in record units.
    edge: the gum's length from the tip to the corner (record units; None: read off the mouth line, which runs down the side and round the front). side: +1 / -1: each side's teeth stand at
    their own stages of growth (one side copied over the midline is a made part)"""
    T = R.get('teeth') or {}; J = (T.get('jaws') or {}).get('up' if up else 'lo') or {}; out = []
    if not (J.get('rows') or J.get('canines')): return out
    seam = np.asarray(R['mouth']['seam'], float); edge = edge or AROUND * float(np.linalg.norm(seam[-1, :2] - seam[0, :2])); u0, u1 = seam[0, 0], seam[-1, 0]
    ds = [jaw_depth(R, up, u0 + (u1 - u0) * t) for t in np.linspace(0.05, 0.95, 10)]
    mean = float(np.mean(ds)); long = float(np.linalg.norm(seam[-1, :2] - seam[0, :2])); dflt = DEPTH * long
    if mean < 0.5 * dflt:      # the record's two lines cross (snapper, damsel: a lip edge drawn before the mouth line was read again): no depth to read
        return _slots(J, lambda t: dflt, T, edge, long, side)
    return _slots(J, lambda t: max(0.6 * mean, jaw_depth(R, up, u0 + (u1 - u0) * t)), T, edge, long, side)      # the lips' lines cross at the tip: never under 0.6 of the mean there


def _slots(J, D, T, edge, long=None, side=1):
    out = []       # (as slots, and the row's crown)
    cK, lK, wK = (float(T.get(k, 1) or 1) for k in ('countK', 'lenK', 'widK'))
    tall = lambda c, d: c['tall'] * long if c.get('tall') else c['len'] * d      # (measured on the mouth, or a share of the jaw's depth)
    for c in J.get('canines') or []: out.append((c['at'], 0.0, tall(c, D(c['at'])) * lK, c.get('wid', 0.4) * wK, c.get('lean', 0.0), c.get('curve', 0.0), 'fang'))
    can = [o[0] for o in out]
    rows = [r for r in J.get('rows') or [] if r.get('crown') != 'villiform']; mean_ = lambda r: float(np.mean([D(t) for t in np.linspace(r['from'], r['to'], 9)])); most = max([tall(r, mean_(r)) for r in rows], default=0.0)
    for r in [r for r in rows if tall(r, mean_(r)) >= BAND * most]:
        # one size for the row: its jaw's mean depth. (By the depth at each tooth the lower jaw, thin at its tip, had its tallest teeth at the cheeks and stubs in front, 24 Dec)
        d = D(0.5 * (r['from'] + r['to'])) if LOCAL else mean_(r); size = tall(r, d); rise = r.get('rise') or RISE
        cut = EVEN if r.get('crown') == 'incisor' else 1.0; n = int(round(r.get('n', 0) * cK)); span = abs(r['to'] - r['from']); w = r.get('wid', 0.45) * wK * size * lK / edge      # a grown tooth's width, share of the gum
        if r.get('fill'): cell = span / max(n, 1); r = dict(r, **{'from': min(r['from'], r['to']) + 0.5 * cell, 'to': max(r['from'], r['to']) - 0.5 * cell}); w = r['fill'] * cell      # (close-set: each fills its place on THIS gum. By its own length the near level's wider gum had gaps, triggerfish 2 Jan)
        elif not UNIFORM: n = min(n, int(span / ((PITCH if cut == 1 else CLOSED) * w)) + 1)
        # a fish sheds and regrows its teeth all its life, each in its own turn: along a row the teeth stand at their own stages of growth
        # and never quite evenly, and the row runs down toward the corner. (All alike and evenly spaced they were a comb, 22 Dec)
        step = (r['to'] - r['from']) / max(n - 1, 1)
        for i, t0 in enumerate(np.linspace(r['from'], r['to'], n) if n > 1 else [0.5 * (r['from'] + r['to'])] * n):
            k = i + 1 + (0 if side > 0 else 0.37); stage, place_, tilt = (k * GOLD % 1, k * GOLD ** 2 * 1.7 % 1, k * GOLD * 2.3 % 1) if not UNIFORM else (1.0, 0.5, 0.5)
            if stage < SHED and cut == 1 and 0 < i < n - 1 and not UNIFORM: continue
            t = float(np.clip(t0 + np.sign(step) * STAGGER * (cut == 1) * max(abs(step) - w, 0) * (2 * place_ - 1), min(r['from'], r['to']), max(r['from'], r['to'])))
            if not r.get('in') and any(abs(t - c) < 0.02 for c in can): continue        # the canine stands there
            grown = 1.0 if UNIFORM else 1 + cut * ((YOUNG + (1 - YOUNG) * stage) * float(np.interp((t0 - r['from']) / max(r['to'] - r['from'], 1e-9), (0, 0.5, 1), rise)) - 1)
            out.append((t, r.get('in', 0.0) * D(t), tall(r, D(t) if LOCAL else d) * lK * grown, w * edge / (size * lK * grown) if r.get('fill') else r.get('wid', 0.45) * wK * grown ** -0.35, r.get('lean', 0.0) + cut * TILT * (2 * tilt - 1), 0.0, r.get('crown')))
    return out


def bands(R):
    """the jaws' villiform bands: {'up' / 'lo': [(from, to) shares of the jaw from tip to corner]}, for the lining's map"""
    J = ((R.get('teeth') or {}).get('jaws')) or {}
    return {k: [(float(r['from']), float(r['to'])) for r in (J.get(k) or {}).get('rows') or [] if r.get('crown') == 'villiform'] for k in ('up', 'lo')}


def place(V, O, up, sg, t, inset):
    """a point on the gum: share t along the lip's inner edge from the tip to the corner, inset in from it toward the throat. Returns
    (point, direction out of the gum across the mouth, direction in along the gum, [(vertex, share)])"""
    rows = O['cavity_rows']; n = len(rows[0]); jr = O['jr']
    cols = list(range(0, jr + 1)) if up else list(range(n // 2, jr - 1, -1))
    if sg < 0: cols = [(n - c) % n for c in cols]
    A = np.array([[V[rows[k][c]] for c in cols] for k in (1, 2, 3 if len(rows[3]) == n else 2)])
    L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(A[0], axis=0), axis=1))]; s = t * L[-1]; i = int(np.clip(np.searchsorted(L, s) - 1, 0, len(cols) - 2))
    a = (s - L[i]) / max(L[i + 1] - L[i], 1e-12); P = (1 - a) * A[:, i] + a * A[:, i + 1]
    d = P[1] - P[0]; ln = np.linalg.norm(d); b = float(np.clip(inset / max(ln, 1e-12), 0, 1)); p = P[0] + b * d
    along = A[0, i + 1] - A[0, i]; nrm = np.cross(along, d); nrm /= np.linalg.norm(nrm) + 1e-12
    y = -1.0 if up else 1.0
    if nrm[1] * y < 0: nrm = -nrm
    nrm = (1 - DOWN) * nrm + DOWN * np.array([0, y, 0]); nrm /= np.linalg.norm(nrm)
    w = [(rows[1][cols[i]], (1 - a) * (1 - b)), (rows[1][cols[i + 1]], a * (1 - b)), (rows[2][cols[i]], (1 - a) * b), (rows[2][cols[i + 1]], a * b)]
    return p, nrm, d / max(ln, 1e-12), w


def notched(R, up, i):
    """whether the i-th tooth of a jaw's cutting row has a notch in its edge: the record's share of them, scattered"""
    J = ((R.get('teeth') or {}).get('jaws') or {}).get('up' if up else 'lo') or {}; share = max([r.get('notch', 0.0) for r in J.get('rows') or []], default=0.0)
    return (i + 1) * GOLD % 1 < share


def cone(p, n, back, length, rad, curve, sides, fang=False, crown=None):
    """a tooth's solid: root ring under the gum, rings up a blunt outline (BLUNT; a small tooth has the one that carries it; a canine: FANG), bent, and the end.
    v = height share (0 gum, 1 end) for its colour"""
    n = n / np.linalg.norm(n); b = back - n * (back @ n); b /= np.linalg.norm(b) + 1e-12; c = np.cross(n, b); k = np.radians(curve)
    def ax(s): return p + n * length * s * np.cos(0.5 * k * s) + b * length * s * np.sin(0.5 * k * s)
    flat = FLAT if crown == 'incisor' else 1.0
    ring = lambda s, r: [ax(s) + r * (flat * b * np.cos(q) + c * np.sin(q)) for q in 2 * np.pi * np.arange(sides) / sides]
    lv = [(-SINK, 1.0)] + (list(FANG) if fang else list(INCISOR) if crown == 'incisor' else list(BLUNT) if sides > 4 else [tuple(np.mean(BLUNT, 0))]); V = [q for s, r in lv for q in ring(s, r * rad)] + [ax(1.0)]
    h = [max(s, 0.0) for s, _ in lv for _ in range(sides)] + [1.0]; F = []
    for m in range(len(lv) - 1): F += [[m * sides + i, m * sides + (i + 1) % sides, (m + 1) * sides + (i + 1) % sides, (m + 1) * sides + i] for i in range(sides)]
    m = (len(lv) - 1) * sides; F += [[m + i, m + (i + 1) % sides, len(V) - 1] for i in range(sides)]
    return np.array(V), F, h


def edge_length(V, O, up, sg):
    """length of the gum's edge from the tip to the corner (what a place's share t is a share of)"""
    row = O['cavity_rows'][1]; n = len(row); jr = O['jr']; cols = list(range(0, jr + 1)) if up else list(range(n // 2, jr - 1, -1))
    A = np.array([V[row[c if sg > 0 else (n - c) % n]] for c in cols]); return float(np.linalg.norm(np.diff(A, axis=0), axis=1).sum())


def socketed(S, edge, f, st, least=None):
    """the teeth of one side of one jaw, each with room for its root: the fangs first, from the tip out, moved along the gum until they clear
    their neighbour (and their twin over the midline); then the rows, where there is room. A tooth with none is left out, as in a real jaw,
    where the place beside a fang is empty."""
    least = SEEN if least is None else least; seen = [q if q[2] * f >= least else (*q[:2], least / f, *q[3:]) for q in S if q[2] * f >= YOUNG * least]; st['too_small'] += len(S) - len(seen)      # (a young tooth in a row that can be
    # seen is drawn at the least size: left out, it was a hole, and a small wrasse's row stood in threes, 28 Dec)
    if CROWDED: return seen
    out = []; stood = []       # stood: (inset, place, width) in SL
    fangs = lambda q: q[6] == 'fang'
    for q in sorted(seen, key=lambda q: (not fangs(q), q[1], q[0])):
        w = q[3] * q[2] * f; s = q[0] * edge; row = [(a, b) for i, a, b in stood if abs(i - q[1] * f) < 0.5 * (b + w)]
        s1 = max(s, 0.5 * ROOM * w)
        for a, b in sorted(row):
            if abs(s1 - a) < 0.5 * ROOM * (w + b) * 0.999: s1 = a + 0.5 * ROOM * (w + b)
        if s1 > edge or (not fangs(q) and s1 - s > w): st['no_room'] += 1; continue
        stood.append((q[1] * f, s1, w)); out.append((s1 / edge,) + tuple(q[1:]))
    return out


def grow(V, O, R, form, f):
    """every tooth of the fish. V, O = the cage's vertices and openings, R = the raw record, f = record units to SL.
    Returns dict(V, F, H (height share a vertex), root = [[(vertex, share)] a tooth], of = tooth of each vertex, stats)"""
    out = dict(V=[], F=[], H=[], root=[], of=[]); st = dict(record=0, built=0, shortened=0, left_out=0, too_small=0, no_room=0)
    out['bands'] = bands(R)
    out['edge'] = [edge_length(V, O, up, 1) / f for up in (True, False)]      # (upper, lower gum, record units: checks.teeth_check counts by it)
    for up in (True, False):
        for sg in (1, -1):
            S = slots(R, up, out['edge'][0 if up else 1], sg)
            st['record'] += len(S)
            for t, inset, ln, wid, lean, curve, crown in socketed(S, edge_length(V, O, up, sg), f, st):
                L = ln * f; r = 0.5 * wid * L; p, n, back, w = place(V, O, up, sg, t, inset * f + r)
                a = np.radians(lean); n = n * np.cos(a) - back * np.sin(a)
                q = np.linspace(0.05, 1, 20)[:, None]; sd = form.sd_body(p + n * L * q); bad = np.where(sd > -SKIN_MG)[0]
                k = 1.0 if not len(bad) else float(q[bad[0] - 1, 0]) if bad[0] else 0.0
                if k < LEN_MIN: st['left_out'] += 1; continue
                if k < 1: st['shortened'] += 1
                fang = crown == 'fang'; cv, cf, h = cone(p, n, back, L * k, r, curve, 6 if fang else 4 if L < FINE or crown else 5, fang, crown); n0 = len(out['V'])
                # wound outward whichever side it stands on
                c0 = cv.mean(0); a_, b_, c_ = (cv[i] for i in cf[-1]); flip = np.cross(b_ - a_, c_ - a_) @ (a_ + b_ + c_ - 3 * c0) < 0
                out['V'] += cv.tolist(); out['F'] += [[i + n0 for i in (q_[::-1] if flip else q_)] for q_ in cf]; out['H'] += h
                out['of'] += [len(out['root'])] * len(cv); out['root'].append([[int(v), float(s)] for v, s in w]); st['built'] += 1
    st['tris'] = sum(len(q) - 2 for q in out['F']); out['stats'] = st
    return out
