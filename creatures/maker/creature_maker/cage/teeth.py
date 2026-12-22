"""Teeth: the record's own rows and canines (record teeth.jaws) set on the jaws as solids of their own. A tooth is a bony cone fixed
to the jaw through the gum, not a fold of the skin, so the cage is never edited (the old cage's rule: blueprints parts/teeth.js v3,
ported: its record fields, its places along and across the gum, its lean and hook).

Record teeth.jaws.up / lo: rows [{n, len, wid, lean, from, to, in}] (n teeth a side; len a share of the jaw's depth there; wid the
base's width as a share of len; lean in degrees, + forward; from / to the shares of the jaw from tip to rictus; in = how far in from
the lip, as a share of the jaw's depth) and canines [{at, len, wid, curve}] (curve in degrees, + hooked back).
A record with no rows (a beak, a toothless jaw) gets none. Rigid: every vertex of a tooth takes the skin weights of its root.
"""
import numpy as np

SINK = 0.35        # DEFAULT: a tooth's root goes this share of its length into the gum (no gap under it at any gape)
FINE = 0.010       # DEFAULT (SL): a tooth shorter than this is a three-sided point (3 triangles: 5 mm on a 52 cm fish); a longer one is five-sided with a bend
SKIN_MG = 0.0012   # DEFAULT (SL): with the mouth shut a tooth's tip stays this far under the skin
LEN_MIN = 0.4      # DEFAULT: a tooth that would have to be shorter than this share of its record length is left out (and counted)
DOWN = 0.6         # DEFAULT: how far a tooth stands across the mouth (up or down) rather than square to the gum, which faces inward along the jaw's sides


DEPTH = 0.12       # DEFAULT: a jaw's depth as a share of the mouth's length, where the record has no lips.upEdge / jaw.dentary to read it from

GOLD = 0.6180339887      # (the golden ratio's fraction: a run of values that never repeats and never bunches)
YOUNG = 0.5        # DEFAULT, ESTIMATE: the youngest tooth in a row stands this share of a grown one
STAGGER = 0.3      # DEFAULT, ESTIMATE: a tooth stands up to this share of the row's spacing off its even place
TILT = 6.0         # DEFAULT, ESTIMATE (deg): and leans up to this much its own way
ROW_FRONT, ROW_BACK = 1.35, 0.75    # DEFAULT, ESTIMATE: a row's teeth at its front and at its back, times the record's length
UNIFORM = False    # planted fault: the comb


def _at(T, u): T = np.asarray(T, float); return float(np.interp(u, T[:, 0], T[:, 1]))


def jaw_depth(R, up, u):
    """the jaw's depth at u (record units): upper = the mouth's seam up to the lip's edge, lower = the seam down to the jaw bone's lower edge"""
    s = _at(R['mouth']['seam'], u); L = R.get('lips') or {}; J = R.get('jaw') or {}
    if not (L.get('upEdge') if up else J.get('dentary')): return DEPTH * float(np.linalg.norm(np.subtract(R['mouth']['seam'][-1], R['mouth']['seam'][0])[:2]))
    if up: return max(0.0, _at([p[:2] for p in L['upEdge']], u) - s)
    return max(0.0, s - _at([p[:2] for p in J['dentary']], u) + (_at(J['dentDepth'], u) if J.get('dentDepth') else 0.0))


def slots(R, up):
    """[(place along the jaw 0..1, inset, length, width share, lean, curve)] of one side of one jaw; lengths and insets in record units"""
    T = R.get('teeth') or {}; J = (T.get('jaws') or {}).get('up' if up else 'lo') or {}; out = []
    if not (J.get('rows') or J.get('canines')): return out
    seam = np.asarray(R['mouth']['seam'], float); u0, u1 = seam[0, 0], seam[-1, 0]
    ds = [jaw_depth(R, up, u0 + (u1 - u0) * t) for t in np.linspace(0.05, 0.95, 10)]
    mean = float(np.mean(ds)); dflt = DEPTH * float(np.linalg.norm(seam[-1, :2] - seam[0, :2]))
    if mean < 0.5 * dflt:      # the record's two lines cross (snapper, damsel: a lip edge drawn before the mouth line was read again): no depth to read
        return _slots(J, lambda t: dflt, T)
    return _slots(J, lambda t: max(0.6 * mean, jaw_depth(R, up, u0 + (u1 - u0) * t)), T)      # the lips' lines cross at the tip: never under 0.6 of the mean there


def _slots(J, D, T):
    out = []
    cK, lK, wK = (float(T.get(k, 1) or 1) for k in ('countK', 'lenK', 'widK'))
    for c in J.get('canines') or []: out.append((c['at'], 0.0, c['len'] * lK * D(c['at']), c.get('wid', 0.4) * wK, 0.0, c.get('curve', 0.0)))
    can = [o[0] for o in out]
    for r in J.get('rows') or []:
        n = int(round(r.get('n', 0) * cK))
        # a fish sheds and regrows its teeth all its life, each in its own turn: along a row the teeth stand at their own stages of growth
        # and never quite evenly, and the row runs down toward the corner. (All alike and evenly spaced they were a comb, 22 Dec)
        step = (r['to'] - r['from']) / max(n - 1, 1)
        for i, t0 in enumerate(np.linspace(r['from'], r['to'], n) if n > 1 else [0.5 * (r['from'] + r['to'])] * n):
            stage, place_, tilt = ((i + 1) * GOLD % 1, (i + 1) * GOLD ** 2 * 1.7 % 1, (i + 1) * GOLD * 2.3 % 1) if not UNIFORM else (1.0, 0.5, 0.5)
            t = float(np.clip(t0 + STAGGER * step * (2 * place_ - 1), min(r['from'], r['to']), max(r['from'], r['to'])))
            if not r.get('in') and any(abs(t - c) < 0.02 for c in can): continue        # the canine stands there
            grown = 1.0 if UNIFORM else (YOUNG + (1 - YOUNG) * stage) * (ROW_FRONT + (ROW_BACK - ROW_FRONT) * (t0 - r['from']) / max(r['to'] - r['from'], 1e-9))
            out.append((t, r.get('in', 0.0) * D(t), r['len'] * lK * D(t) * grown, r.get('wid', 0.45) * wK * grown ** -0.35, r.get('lean', 0.0) + TILT * (2 * tilt - 1), 0.0))
    return out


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


def cone(p, n, back, length, rad, curve, sides):
    """a tooth's solid: root ring under the gum, (a ring half-way, bent,) and the point. v = height share (0 gum, 1 point) for its colour"""
    n = n / np.linalg.norm(n); b = back - n * (back @ n); b /= np.linalg.norm(b) + 1e-12; c = np.cross(n, b); k = np.radians(curve)
    def ax(s): return p + n * length * s * np.cos(0.5 * k * s) + b * length * s * np.sin(0.5 * k * s)
    ring = lambda s, r: [ax(s) + r * (b * np.cos(q) + c * np.sin(q)) for q in 2 * np.pi * np.arange(sides) / sides]
    lv = [(-SINK, 1.0)] + ([(0.55, 0.62)] if sides > 3 else []); V = [q for s, r in lv for q in ring(s, r * rad)] + [ax(1.0)]
    h = [max(s, 0.0) for s, _ in lv for _ in range(sides)] + [1.0]; F = []
    for m in range(len(lv) - 1): F += [[m * sides + i, m * sides + (i + 1) % sides, (m + 1) * sides + (i + 1) % sides, (m + 1) * sides + i] for i in range(sides)]
    m = (len(lv) - 1) * sides; F += [[m + i, m + (i + 1) % sides, len(V) - 1] for i in range(sides)]
    return np.array(V), F, h


def grow(V, O, R, form, f):
    """every tooth of the fish. V, O = the cage's vertices and openings, R = the raw record, f = record units to SL.
    Returns dict(V, F, H (height share a vertex), root = [[(vertex, share)] a tooth], of = tooth of each vertex, stats)"""
    out = dict(V=[], F=[], H=[], root=[], of=[]); st = dict(record=0, built=0, shortened=0, left_out=0)
    for up in (True, False):
        S = slots(R, up); y = 1.0 if up else -1.0
        for sg in (1, -1):
            for t, inset, ln, wid, lean, curve in S:
                st['record'] += 1; L = ln * f; r = 0.5 * wid * L; p, n, back, w = place(V, O, up, sg, t, inset * f + r)
                a = np.radians(lean); n = n * np.cos(a) - back * np.sin(a)
                q = np.linspace(0.05, 1, 20)[:, None]; sd = form.sd_body(p + n * L * q); bad = np.where(sd > -SKIN_MG)[0]
                k = 1.0 if not len(bad) else float(q[bad[0] - 1, 0]) if bad[0] else 0.0
                if k < LEN_MIN: st['left_out'] += 1; continue
                if k < 1: st['shortened'] += 1
                cv, cf, h = cone(p, n, back, L * k, r, curve, 3 if L < FINE else 5); n0 = len(out['V'])
                # wound outward whichever side it stands on
                c0 = cv.mean(0); a_, b_, c_ = (cv[i] for i in cf[-1]); flip = np.cross(b_ - a_, c_ - a_) @ (a_ + b_ + c_ - 3 * c0) < 0
                out['V'] += cv.tolist(); out['F'] += [[i + n0 for i in (q_[::-1] if flip else q_)] for q_ in cf]; out['H'] += h
                out['of'] += [len(out['root'])] * len(cv); out['root'].append([[int(v), float(s)] for v, s in w]); st['built'] += 1
    st['tris'] = sum(len(q) - 2 for q in out['F']); out['stats'] = st
    return out
