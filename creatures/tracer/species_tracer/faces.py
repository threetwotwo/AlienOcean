"""The face, read by eye from the species' own photo: lips, maxilla, cheek (preopercle) and gill cover edge.

Up to 22 Dec 2026 a traced record had its mouth's two ends from the photo and everything round them (lips, jaw bones, preopercle) from the
snapper, scaled: 25 of 29 species wore one face. Here the head is laid out in the record's own frame (% SL: u from the snout, y up) with a
grid, the lines are read off that sheet into a small JSON per species, and write() puts them into the record:

  python -m species_tracer.faces sheet MANIFEST SPECIES OUT.png [READS.json]     # the photo's head with its grid; the reads drawn over it
  python -m species_tracer.faces write RECORD READS.json OUT_RECORD
  python -m species_tracer.faces unread RECORD ...                               # which face parts are still not the species' own

READS (all % SL, [u, y] points): mouth = the lips' meeting line, tip to corner; lip_up, lip_lo = [height at the tip, at the corner] of the two
lips; maxilla = its lower free edge's line, front to its rounded end; maxilla_h = the end's height; preop, opercle = the two free edges, top to
bottom; back = the back's outline over a stretch where the trace followed something behind the fish; nostrils = [front, rear], each [u, y, r] or null where the photo does not show it; eye = [u, y, R] of the visible eyeball, where the trace's own landmark missed it (22 Dec: five of 28 were 0.3-0.9 radii off centre);
photo, by, notes.
"""
import json, sys
import numpy as np
from PIL import Image, ImageDraw
from .trace import Frame

U, Y, PX = (-4.0, 40.0), (-20.0, 24.0), 24       # the sheet: % SL shown and pixels per % SL
NOSTRIL_AT = (0.68, 0.87)                         # front and rear nostril, as shares of the way from the snout to the orbit: medians of the species read 22 Dec
KEYS = dict(mouth='#ff3030', maxilla='#ff9a00', preop='#00d060', opercle='#30a0ff')


def sheet(photo, trace, out, reads=None, grid=True, ends=None):
    """ends = (snout, tail base) in the photo's pixels, for a second photo of the species that has no trace: the head is laid out by those two"""
    im = Image.open(photo).convert('RGB'); w, h = int((U[1] - U[0]) * PX), int((Y[1] - Y[0]) * PX)
    if ends:
        s, t = np.asarray(ends, float); e = (t - s) / 100; n = np.array([e[1], -e[0]]) * np.sign(e[0]); at = lambda u, y: s + u * e + y * n
    else:
        T = json.load(open(trace)); T = T.get('trace', T); fr = Frame(T, 100.0); sx, sy = im.width / fr.W, im.height / fr.H; at = lambda u, y: fr.to_px([[u, y]])[0] * [sx, sy]
    o, a, b = at(U[0], Y[1]), at(U[0] + 1, Y[1]), at(U[0], Y[1] - 1); a, b = (a - o) / PX, (b - o) / PX
    S = im.transform((w, h), Image.AFFINE, (a[0], b[0], o[0], a[1], b[1], o[1]), Image.BICUBIC); d = ImageDraw.Draw(S, 'RGBA'); X = lambda u: (u - U[0]) * PX; V = lambda y: (Y[1] - y) * PX
    for g in range(int(U[0]), int(U[1]) + 1, 2) if grid else (): d.line([(X(g), 0), (X(g), h)], fill=(255, 255, 255, 120 if g % 10 == 0 else 45)); d.text((X(g) + 2, 2), str(g), fill='yellow')
    for g in range(int(Y[0]), int(Y[1]) + 1, 2) if grid else (): d.line([(0, V(g)), (w, V(g))], fill=(255, 255, 255, 120 if g % 10 == 0 else 45)); d.text((2, V(g) + 1), str(g), fill='yellow')
    for k, c in KEYS.items():
        if reads and reads.get(k): d.line([(X(u), V(y)) for u, y in reads[k]], fill=c, width=3)
    S.save(out)


def _along(P, k):
    """points at arc-length shares k of a polyline"""
    P = np.asarray(P, float); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P[:, :2], axis=0), axis=1))]
    return np.c_[tuple(np.interp(np.asarray(k) * s[-1], s, P[:, i]) for i in range(P.shape[1]))]


def _nostrils(R, N, src):
    """the two nostrils: the photo's where it shows them. The rest keep the record's place unless it is impossible (22 Dec: copied ones floated
    ahead of the forehead on the angelfish and the moorish idol and sat on the grouper's lip); those go where the read species wear them, by
    their own eye and snout, and say ESTIMATE."""
    if not (R.get('nostrilA') or R.get('nostrilP') or any(N)): return
    g = R['SL'] / 100; E, top = R['skeleton']['eye'], np.asarray(R['outline']['top'], float); seam = np.asarray(R['mouth']['seam'], float); front = E['u'] - E['orbitR']
    lip = max([1.0 * g] + [1.1 * v for v in ((R.get('lips') or {}).get('thick') or {}).get('up') or []]); T = lambda u: float(np.interp(u, top[:, 0], top[:, 1])) - 0.7 * g
    fits = lambda u, y: y < T(u) and np.hypot(*(_along(seam, np.linspace(0, 1, 40)) - [u, y]).T).min() > lip and np.hypot(u - E['u'], y - E['y']) > E['orbitR']
    for n, v in (('nostrilP', N[1]), ('nostrilA', N[0])):
        o = R.get(n) or {}; P = R.get('nostrilP') or {}
        if v: R[n] = dict(o, u=round(v[0] * g, 2), y=round(min(v[1] * g, T(v[0] * g)), 2), r=round(v[2] * g, 2), _origin=src)
        elif o.get('u') and (not fits(o['u'], o['y']) or (n == 'nostrilA' and P.get('u') and o['u'] > P['u'] - g)):
            # the rear one by the eye and the snout, the front one from the rear one, down the snout's own slope
            u = NOSTRIL_AT[1] * front if n == 'nostrilP' or not P.get('u') else P['u'] * NOSTRIL_AT[0] / NOSTRIL_AT[1]
            y = E['y'] - 0.3 * E['orbitR'] if n == 'nostrilP' or not P.get('u') else P['y'] - 0.5 * (T(P['u']) - T(u))
            R[n] = dict(o, u=round(u, 2), y=round(min(y, T(u)), 2), _origin='ESTIMATE: placed as the read species wear it, by eye and snout (the copied place lay off the skin or on the lip)')


def write(R, F):
    """the reads F into record R (the inner 'record' dict), in place. The jaw bones and lip edges are laid off the mouth line by the lips' own
    heights, the maxilla on its own read line; their z is what they had at that u."""
    g = R['SL'] / 100; r2 = lambda P: np.round(P, 2).tolist(); src = f"MEASURED, read by eye on {F.get('photo', 'the traced photo')} ({F.get('by', 'faces.py')})"
    J, L, M, G = R.get('jaw') or {}, R.get('lips') or {}, R['mouth'], R['skeleton']['gills']
    if F.get('back'):
        T, B = R['outline']['top'], np.asarray(F['back'], float) * g      # (an old station right beside a read one goes too: two at one u broke the maker's fairing)
        R['outline']['top'] = sorted([p for p in T if not B[0, 0] - 0.4 * g <= p[0] <= B[-1, 0] + 0.4 * g] + r2(B)); R['outline']['_origin_back'] = src + ': the stretch where the trace left the fish'
    if F.get('mouth'):
        old = np.asarray(M['seam'], float); new = np.asarray(F['mouth'], float) * g; seam = _along(new, np.linspace(0, 1, 8))
        a, b = old[0], np.asarray(J['maxilla'], float)[-1, :2] if J.get('maxilla') else old[-1]
        A, B = new[0], np.asarray(F['maxilla'], float)[-1] * g if F.get('maxilla') else new[-1] + (b - old[-1]) * np.linalg.norm(new[-1] - new[0]) / np.linalg.norm(old[-1] - old[0])
        k = np.linalg.norm(B - A) / np.linalg.norm(b - a); th = {n: [x * g for x in F['lip_' + n]] if F.get('lip_' + n) else ((L.get('thick') or {}).get(n) or [0.012 * R['SL']] * 2) for n in ('up', 'lo')}
        run = np.r_[seam[:, :2], [seam[-1, :2] + (seam[-1, :2] - seam[-3, :2]) / max(seam[-1, 0] - seam[-3, 0], 1e-6) * max(B[0] - seam[-1, 0], 1e-3)]]; tz = lambda P, u: np.interp(u, *np.asarray(P, float)[np.argsort(np.asarray(P, float)[:, 0])][:, [0, 2]].T)
        def along(P, side, h):
            # a bone or lip edge of the jaw: h lip heights off the mouth line, up (side 1) or down (-1), at the shares of its length it had
            P = np.asarray(P, float); t = np.clip(np.r_[0, np.cumsum(np.linalg.norm(np.diff(P[:, :2], axis=0), axis=1))], 0, None); t = t / t[-1] * (0.98 if h < 1 else 1.0); Q = _along(run, t); d = np.gradient(_along(run, np.linspace(0, 1, 41)), axis=0)
            n = np.c_[-np.interp(t, np.linspace(0, 1, 41), d[:, 1]), np.interp(t, np.linspace(0, 1, 41), d[:, 0])]; n /= np.linalg.norm(n, axis=1, keepdims=True); Q = Q + side * h * np.interp(t, [0, 1], th['up' if side > 0 else 'lo'])[:, None] * n
            Q[:, 0] = np.maximum(Q[:, 0], A[0] + 0.03 * g * np.arange(len(Q))); return r2(np.c_[Q, tz(P, Q[:, 0])])       # never ahead of the snout, and no two at one u (a steep small mouth laid two there: the maker's curve broke, triggerfish 29 Dec); z = what it had at that u
        # the bones follow from what the photo gives (mouth line, lip heights, plate). Carried over from the drafts they kept the snapper's arrangement on
        # every fish (probe RU3, one jaw on 24 of 38), and even there not about its own mouth: a parrotfish's lower jaw lay above its mouth line
        for D, n, side, h in ((J, 'premax', 1, 0.5), (J, 'dentary', -1, 1.0), (L, 'upEdge', 1, 1.0), (L, 'loEdge', -1, 1.0)):
            if D.get(n): D[n] = along(D[n], side, h)
        if J.get('dentary'):      # the jaw bone's lower and inner lines lie under its outer one: a mouth read lower than the draft's left them over the lips
            q = np.asarray(J['dentary'], float); low = lambda u: np.interp(u, q[:, 0], q[:, 1]); reach = q[-1, 0]
            for n, d in (('innerTop', 0.1), ('mandibleLow', 0.5)):
                if J.get(n): J[n] = [[p[0], round(float(min(p[1], low(p[0]) - d * th['lo'][0])), 3)] + list(p[2:]) if p[0] <= reach else p for p in J[n]]
        if J.get('maxilla'):
            m = np.asarray(J['maxilla'], float); o = np.asarray(F['maxilla'], float) * g if F.get('maxilla') else _along(run, [0.1, 1]); h = np.r_[0, np.cumsum(np.linalg.norm(np.diff(m[:, :2], axis=0), axis=1))]
            q = _along(o, h / h[-1]); J['maxilla'] = r2(np.c_[q, tz(m, q[:, 0])])
            if J.get('maxKnob'): J['maxKnob'] = r2(np.r_[q[0], J['maxKnob'][2]])
        for n, i in (('upFront', 1), ('chin', -1)):
            if L.get(n): c = np.asarray(L[n]['c'], float); L[n]['c'] = r2(np.r_[max(A[0], A[0] + (c[0] - a[0]) * k), A[1] + i * 0.5 * th['up' if i > 0 else 'lo'][0], c[2:]])
        z = M['corner'][2] if M.get('corner') else None; gap = (np.asarray(M['corner'][:2], float) - old[-1]) * k if z is not None else None
        M['seam'], M['rictus'] = r2(seam), round(float(seam[-1, 0]), 2)
        if z is not None: M['corner'] = r2(np.r_[seam[-1] + gap, z * (seam[-1, 0] / old[-1, 0]) ** 0.5])
        M['_origin'] = src + ': the lips\' meeting line, tip to corner; jaw bones and lip edges laid off it by the lips\' heights, the maxilla on its own line'
    if F.get('eye'):
        E = R['skeleton']['eye']; k = F['eye'][2] * g / E['R']; E['orbitR'] = round(E['orbitR'] * k, 2); E['u'], E['y'], E['R'] = (round(v * g, 2) for v in F['eye']); E['_origin_traced'] = src + ': centre and radius of the visible eyeball'
    _nostrils(R, F.get('nostrils') or [None, None], src)
    if F.get('maxilla_h'): M['maxilla_h'] = round(F['maxilla_h'] / 100, 4); M['_origin_maxilla_h'] = src
    for n, roll in (('up', 'upRoll'), ('lo', 'lowRoll')):
        if F.get('lip_' + n):
            o = (L.get('thick') or {}).get(n); v = [round(x * g, 2) for x in F['lip_' + n]]; L.setdefault('thick', {})[n] = v; L['_origin_thick'] = src
            if o and L.get(roll): L[roll].update({c: round(L[roll][c] * v[0] / o[0], 3) for c in ('out', 'ry', 'rz') if c in L[roll]})
    if F.get('preop'):
        P = np.asarray(F['preop'], float) * g; z = _along(G['preopercle'], np.linspace(0, 1, len(P)))[:, 2]; G['preopercle'] = r2(np.c_[P, z]); G['_origin_preopercle'] = src
    if F.get('opercle'):
        # the record keeps the edge's side part (opercle) and the part that runs forward under the head (subopercle) apart: the maker cuts the slit
        # down the first and along the throat for the second. They meet where the line turns more forward than down
        O = G['opercle']; P = np.asarray(F['opercle'], float) * g; d = np.diff(P, axis=0); low = [i for i in range(1, len(d)) if P[i, 1] < P[0, 1] - 0.5 * np.ptp(P[:, 1]) and d[i, 0] < d[i, 1]]
        k = low[0] if low else len(P) - 1; O['margin'] = r2(P[:k + 1]); G['subopercle'] = r2(np.c_[P[k:], np.full(len(P) - k, (O.get('z') or [0])[-1])]) if k < len(P) - 1 else []
        O['_origin_traced'] = src + ': the cover\'s free edge at rest, top to its lower corner; subopercle = its run forward from there'
        if O.get('tri'): O['tri'][1], O['tri'][2] = r2(P[0]), r2(P[k])
    return R


def unread(R):
    """the face parts of a record that do not come from this species' own picture: what a finished record may not have"""
    G = R['skeleton']['gills']; own = lambda t: str(t or '').startswith('MEASURED')
    return [n for n, t in (('mouth', R['mouth'].get('_origin')), ('lips', (R.get('lips') or {}).get('_origin_thick')), ('cheek', G.get('_origin_preopercle')), ('gill cover', G['opercle'].get('_origin_traced'))) if not own(t)]


if __name__ == '__main__':
    if sys.argv[1] == 'sheet':
        row = next(r for r in json.load(open(sys.argv[2]))['rows'] if r['species'] == sys.argv[3])
        sheet(row['photo'], row['trace'], sys.argv[4], json.load(open(sys.argv[5])).get(sys.argv[3]) if len(sys.argv) > 5 else None)
    if sys.argv[1] == 'write':
        D = json.load(open(sys.argv[2])); sp = sys.argv[5] if len(sys.argv) > 5 else sys.argv[2].split('/')[-1][:-5]; F = json.load(open(sys.argv[3]))
        write(D.get('record', D), F.get(sp, F)); json.dump(D, open(sys.argv[4], 'w'), indent=1)
    if sys.argv[1] == 'unread':
        for f in sys.argv[2:]: D = json.load(open(f)); print(f.split('/')[-1][:-5].ljust(24), ', '.join(unread(D.get('record', D))) or 'all read')
