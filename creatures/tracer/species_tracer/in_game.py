"""The colours read off living fish, turned so that they arrive in the game as they were read.

The maker develops a paint (creature_maker.ao_style) and the garden's light and film take it once more: yellows turn 5 to 13 degrees toward orange, every colour pales by 10 to 25 %, greys go pink
(close fish thread, 25 Dec 2026: a card of 14 paints laid on a fish in the calm garden, FILM fitted on it). A lemon yellow read off a photo came out mustard. So the way is walked backward: a record's
colours are moved until what arrives is what was read.
  python -m species_tracer.in_game RECORD.json OUT.json
A record says it was turned (paint._in_game) and is not turned twice; what was read stays in the living file."""
import contextlib, copy, io, json, os, sys, tempfile
import numpy as np
from skimage.color import lab2rgb, rgb2lab

FILM = (0.28057, -0.04155, 0.00113, -19.8, -11.021, -19.8, 1.14362, 0.95883)      # MEASURED: log light in R, G, B, log light added, contrast, colour
DARK, GREY = 30.0, 12.0      # NUM: darker colours stay (nothing to see), greys are turned gently
STEPS = 12
SHARE = 0.5      # NUM: how much of the turn is taken: FILM is the sunlit side; in the bluish shade nothing turns, and a yellow turned the whole way read olive there (moorish idol, triggerfish's lips, 25 Dec 2026)
lin = lambda s: np.where(s <= .04045, s / 12.92, ((s + .055) / 1.055) ** 2.4)
srgb = lambda v: np.where(v <= .0031308, v * 12.92, 1.055 * np.maximum(v, 1e-9) ** (1 / 2.4) - .055)
_lab = lambda s: rgb2lab(np.clip(s, 0, 1)[None, None])[0, 0]
chroma = lambda v: float(np.hypot(v[1], v[2]))


def screen(A):
    """a paint (linear) as the garden's light and film show it (sRGB)"""
    p = np.array(FILM); x = A * np.exp(p[:3]) + np.exp(p[3:6]); g = x @ np.array([.2126, .7152, .0722]); x = np.maximum(g + (x - g) * p[7], 0) + np.array([.0035, .0042, .0077])
    y = x * (1 + x / 25) / (1 + x); y = .18 * (np.maximum(y, 1e-6) / .18) ** p[6]; S = .9
    return srgb(np.clip(np.minimum(y, S + (1 - S) * (1 - np.exp(-np.maximum(y - S, 0) / (1 - S)))), 0, 1))


WHITE = float(_lab(screen(np.full(3, .89)))[0]) / 95.5
def arrives(A): v = _lab(screen(np.asarray(A, float))); return np.r_[v[0] / WHITE, v[1:]]


def places(R):
    """the colours of a record that are read off a fish: {place: the dict that holds its lab}"""
    A = R['paint']; G = A['ground']; o = {('ground', k): G[k] for k in ('back', 'belly') if 'lab' in (G.get(k) or {})}
    o.update({('fin', k): v for k, v in (A.get('fins') or {}).items() if isinstance(v, dict) and 'lab' in v and k != 'all'})
    names = [m.get('name') for m in A.get('marks') or []]; o.update({('mark', m['name']): m for m in A.get('marks') or [] if m.get('name') and 'lab' in m and names.count(m['name']) == 1}); return o


def shown(D):
    """{place: Lab on the screen} of a record, developed as the maker does it"""
    from creature_maker import ao_style, shape
    from creature_maker.record import adapt
    LK = ao_style.profile('nemo'); f = tempfile.NamedTemporaryFile('w', suffix='.json', delete=False); json.dump(D, f); f.close()
    try:
        with contextlib.redirect_stdout(io.StringIO()): rec = adapt(f.name, ao_style.record_style(LK, {'eye': 1.0}, shape.of(f.name))); ao_style.apply_record(rec, LK)
    finally: os.unlink(f.name)
    P = rec['paint']; grown = {q.get('name'): q for q in P.get('grown') or [] if q.get('name')}; o = {}
    for a, b in places(D.get('record', D)):
        if a == 'ground': o[a, b] = arrives(P[b])
        elif a == 'fin' and ('dorsal2' if b == 'dorsal' else b) in P['fins']: o[a, b] = arrives(P['fins']['dorsal2' if b == 'dorsal' else b])
        elif a == 'mark' and b in grown: o[a, b] = arrives(lin(np.clip(lab2rgb(np.array(grown[b]['lab'], float)[None, None])[0, 0], 0, 1)))
    return o


def turn(D, steps=STEPS, look=shown, share=SHARE):
    """a copy of the record whose colours arrive as D's were read, and how far off they were before and after in full sun, had the whole turn been taken (mean distance in a, b)"""
    D = copy.deepcopy(D); R = D.get('record', D)
    if R['paint'].get('_in_game'): return D, None
    W = {k: np.array(v['lab'], float) for k, v in places(R).items()}; best = {}; w_ = np.array([.35, 1, 1])
    for n in range(steps + 1):
        o = look(D); P = places(R)
        for k, a in o.items():
            q = float(np.linalg.norm((W[k] - a) * w_)); b = best.setdefault(k, [q, list(P[k]['lab']), q])
            if q < b[0] - .3: b[:2] = [q, list(P[k]['lab'])]
        if n == steps: break
        for k, a in o.items():
            w = W[k]; grey = chroma(w) < GREY
            if w[0] < DARK or (grey and n): continue
            x = np.array(P[k]['lab'], float) + .6 * (w - a) * np.array([0 if grey else .35, 1, 1]) * (.4 if grey else 1); lim = 1.35 * max(chroma(w), 8); c = chroma(x)
            if c > lim: x[1:] *= lim / c
            x[0] = np.clip(x[0], w[0] - 8, min(w[0] + 8, 97)); P[k]['lab'] = [round(float(q), 1) for q in x]
    for k, (q, v, q0) in best.items():          # (a colour the maker ties to another one stays as read); a fin's tip and foot go with it
        h = places(R)[k]; new = W[k] + share * (np.array(v) - W[k]) if q < .93 * q0 else W[k]; d = np.array(new) - W[k]; h['lab'] = [round(float(x), 1) for x in new]
        if 'tip_lab' in h: h['tip_lab'] = [round(float(x), 1) for x in np.array(h['tip_lab'], float) + d]
    R['paint']['_in_game'] = "colours as read off living fish, turned so that they arrive as read in the game's light and film (species_tracer.in_game)"
    q = np.array([(b[2], min(b[0], b[2])) for b in best.values()]); return D, q.mean(0).round(1).tolist()


if __name__ == '__main__': D, off = turn(json.load(open(sys.argv[1]))); json.dump(D, open(sys.argv[2], 'w'), indent=1); print('colours off, as read and turned:', off)
