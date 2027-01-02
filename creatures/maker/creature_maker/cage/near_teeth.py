"""The teeth of the near level, grown on its own gum.

Until 28 Dec they were the plain level's teeth carried over: four- and five-sided pegs made for a mouth a few pixels wide, sunk to half their length and pressed
narrower to fit the smaller arch they were moved to. From near they were needles with holes between them, and a jaw whose teeth were small (the bluefin trevally's
upper one) lost its whole row. Here every tooth is grown where it stands: the record's rows and canines (cage/teeth.py slots) spaced along this gum's own arch, a
crown of its kind (a stout cone, a hooked canine, a flat incisor with or without a notch in its edge: FAO guide, Western Central Pacific, Pomacentridae Fig. 4), and round its neck a
cuff of the gum, which climbs a living tooth and dips between two. Tooth and cuff ride rigidly with the gum under them.
"""
import numpy as np
from . import teeth as TE

SEEN = 0.0011           # DEFAULT (SL): the least tooth that is drawn: from near one tells apart what is a rough patch at arm's length
# a crown's outline: (height, share of what stands out of the gum; half width, share of the widest), up to its rounded end
OUTLINE = dict(cone=((0.0, 0.90), (0.24, 1.0), (0.56, 0.87), (0.84, 0.54), (0.96, 0.25)),       # DEFAULT, ESTIMATE: a biting tooth: fullest just over the gum, blunt
               fang=((0.0, 0.94), (0.20, 1.0), (0.46, 0.74), (0.72, 0.45), (0.92, 0.19)),       # DEFAULT, ESTIMATE: a canine: slender from there on
               incisor=((0.0, 0.76), (0.42, 0.95), (0.74, 1.0), (0.97, 0.90)))                  # DEFAULT, ESTIMATE: ... a cutting tooth: widest near its edge
DEEP = dict(cone=(0.92, 0.92), fang=(1.0, 1.0), incisor=(0.72, 0.30))      # DEFAULT, ESTIMATE: thickness front to back over width, at the gum and at the end
SIDES = dict(cone=6, fang=8, incisor=8)
SHOULDER = 0.16         # DEFAULT: an incisor's corners lie so much lower than the middle of its edge (share of its height)
NOTCH = 0.16            # DEFAULT, ESTIMATE: ... and a notched one's middle so much lower than its two points (Allen, Abudefduf: 'bicuspid or entire margins')
SPAN = np.linspace(-0.6, 0.6, 13)      # the gum across its crest is read from here to there, x the lip's radius
CUFF = ((1.75, -0.10), (1.28, 0.13), (0.92, 0.40))      # DEFAULT: the gum's cuff: (radius, height over the gum's own face there) over the tooth's half width, from the gum up to where it lies against the tooth.
#                         (Laid flat it stood off the round of the gum as a flange, with a black shadow under it)
CUFF_SIDES = 10
CUFF_SHARE = 0.54       # DEFAULT: ... and along the jaw it takes at most this share of the way to the next tooth
OUT_MAX, TURN, SHORT = 0.0, (0, 6, 12, 18, 24), (1.0, 0.85, 0.7, 0.55)      # DEFAULT: a tooth that would stand out of the shut mouth leans in by these (deg), then is shorter by these
PEGS = False            # planted fault: the cuffs left off, the teeth sunk to half their length: needles standing in a tube


def arch(V, gum, jaw, sg):
    """one side of one jaw's gum, tip to corner: dict(P points, N out of the gum, B in toward the throat, A along it, s length so far, ids the crest's vertices, X the gum's own rise and fall across it: at
    SPAN places from the lip's side to the throat's, how high it lies there). V = the near level's vertices"""
    z = V[gum['at']][:, 2]; c = np.where((gum['jaw'] == jaw) & (z * sg > -1e-7))[0]
    c = c[np.argsort(gum['u'][c])]; P = V[np.asarray(gum['at'])[c]]; N = gum['way'][c]
    keep = np.r_[True, np.linalg.norm(np.diff(P, axis=0), axis=1) > 1e-7]; c, P, N = c[keep], P[keep], N[keep]
    if abs(P[0, 2]) > 1e-5: c, P, N = np.r_[c[:1], c], np.r_[[P[0] * [1, 1, 0]], P], np.r_[[N[0] * [1, 1, 0]], N]      # the arch begins at the midline, also where the gum's first column stands beside it (each jaw had a gap in its middle, triggerfish 2 Jan)
    for _ in range(2): N[1:-1] = 0.5 * N[1:-1] + 0.25 * (N[2:] + N[:-2])
    A = np.gradient(P, axis=0); A[0] = [0, 0, sg * np.linalg.norm(A[0])] if abs(P[0, 2]) < 1e-5 else A[0]      # (across the midline the arch runs straight)
    A /= np.maximum(np.linalg.norm(A, axis=1, keepdims=True), 1e-12); N = N - (N * A).sum(1, keepdims=True) * A; N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)
    B = np.cross(A, N); mid = P.mean(0) * [1, 1, 0]; B *= np.where(((mid + [0.02, 0, 0] - P) * B).sum(1) < 0, -1.0, 1.0)[:, None]
    D = V[np.asarray(gum['over'])[:, c]] - P; x, h = (D * B).sum(2), (D * N).sum(2); X = []; w = SPAN * float(np.median(gum['r'][c]))
    for i in range(len(c)): o = np.argsort(x[:, i]); X.append(np.interp(w, x[o, i], h[o, i]))
    return dict(P=P, N=N, B=B, A=A, X=np.array(X), w=w, s=np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))], ids=np.asarray(gum['at'])[c])


def at(a, s):
    """-> point, out, in, along, [(crest vertex, share)], the gum's height across it at the length s along an arch"""
    i = int(np.clip(np.searchsorted(a['s'], s) - 1, 0, len(a['s']) - 2)); t = float(np.clip((s - a['s'][i]) / max(a['s'][i + 1] - a['s'][i], 1e-12), 0, 1))
    P, N, B, A = ((1 - t) * a[k][i] + t * a[k][i + 1] for k in 'PNBA')
    return (P,) + tuple(q / max(np.linalg.norm(q), 1e-12) for q in (N, B, A)) + ([(int(a['ids'][i]), 1 - t), (int(a['ids'][i + 1]), t)], (1 - t) * a['X'][i] + t * a['X'][i + 1])


def crown(p, n, b, a, length, half, curve, kind, notched=False):
    """a tooth's crown from the gum up: (V, normals, faces, height share a vertex). n out of the gum, b toward the throat, a along the jaw; curve: degrees, + hooked back"""
    q = 2 * np.pi * np.arange(SIDES[kind]) / SIDES[kind]; x, y = np.sin(q), np.cos(q); k = np.radians(curve); O = np.array(OUTLINE[kind]); V, NN, H, F = [], [], [], []
    slope = np.gradient(O[:, 1], O[:, 0]) * half / length; m = len(q)
    for j, (h, w) in enumerate(O):
        hs = np.full(m, h); d = DEEP[kind][0] + (DEEP[kind][1] - DEEP[kind][0]) * h
        if kind == 'incisor' and j == len(O) - 1: hs = 1 - SHOULDER * np.abs(x) ** 3 - (NOTCH * np.exp(-(x / 0.35) ** 2) if notched else 0)
        t = k * hs[:, None]; ax = p + length * hs[:, None] * (n * np.cos(0.5 * t) + b * np.sin(0.5 * t)); n_, b_ = n * np.cos(t) + b * np.sin(t), b * np.cos(t) - n * np.sin(t)
        V.append(ax + half * w * (x[:, None] * a + d * y[:, None] * b_)); r = x[:, None] * a + (y / max(d, 0.05))[:, None] * b_; r /= np.linalg.norm(r, axis=1, keepdims=True)
        r = r - np.clip(slope[j], -1.5, 1.0) * n_; NN.append(r / np.linalg.norm(r, axis=1, keepdims=True)); H.append(hs)
        if j: F += [[(j - 1) * m + i, (j - 1) * m + (i + 1) % m, j * m + (i + 1) % m, j * m + i] for i in range(m)]
    e = (len(O) - 1) * m
    if kind == 'incisor':      # its edge: a narrow face, rounded over
        F += [[e + 1, e + 2, e + 3], [e, e + 1, e + 3, e + 4], [e + 4, e + 5, e + 7, e], [e + 5, e + 6, e + 7]]; NN[-1] = NN[-1] + 0.9 * n; NN[-1] /= np.linalg.norm(NN[-1], axis=1, keepdims=True)
    else:
        V.append((p + length * (n * np.cos(0.5 * k) + b * np.sin(0.5 * k)))[None]); NN.append((n * np.cos(k) + b * np.sin(k))[None]); H.append(np.ones(1)); F += [[e + i, e + (i + 1) % m, e + m] for i in range(m)]
    return np.concatenate(V), np.concatenate(NN), F, np.concatenate(H)


def cuff(p, n, b, a, half, room, kind, x, h):
    """the gum round a tooth's neck: (V, normals, faces). room: how far it may reach along the jaw; x, h: the gum's own height across the jaw there"""
    m = CUFF_SIDES; q = 2 * np.pi * np.arange(m) / m; d = DEEP[kind][0]; w0 = OUTLINE[kind][0][1]; V, NN, F = [], [], []
    go = np.concatenate([[0], np.cumsum(np.hypot(np.diff(x), np.diff(h)))]); go -= np.interp(0, x, go)      # (how far a place on the gum is from the tooth along the gum itself: it falls away steeply to the lip, and a cuff laid out flat ran down it in a long point)
    for j, (r, up) in enumerate(CUFF):
        ra = min(r * half, room) if j == 0 else min(r * half, 0.5 * (room + half)) if j == 1 else r * w0 * half; rb = (r * d + (0.2 if j == 0 else 0)) * half if j < 2 else r * w0 * d * half
        y = np.interp(np.cos(q) * rb, go, x); lie = np.interp(y, x, h) * (1.0, 0.7, 0.0)[j]; fall = (np.interp(y + 0.2 * half, x, h) - np.interp(y - 0.2 * half, x, h)) / (0.4 * half)
        V.append(p + (up * half + lie)[:, None] * n + np.sin(q)[:, None] * a * ra + y[:, None] * b); o = np.sin(q)[:, None] * a + np.cos(q)[:, None] * b
        t = o * (0.0, 0.55, 0.75)[j] + (n - fall[:, None] * b) * (1.0, 0.8, 0.66)[j]; NN.append(t / np.linalg.norm(t, axis=1, keepdims=True))
        if j: F += [[(j - 1) * m + i, (j - 1) * m + (i + 1) % m, j * m + (i + 1) % m, j * m + i] for i in range(m)]
    return np.concatenate(V), np.concatenate(NN), F


def _outward(V, F, c):
    a, b, d = (V[F[0][i]] for i in range(3)); return F if np.cross(b - a, d - a) @ (a + b + d - 3 * c) > 0 else [q[::-1] for q in F]


def grow(V, dent, gum, f, depth=None, uv=None):
    """every tooth of the fish on the near level's gum. V = the near level's vertices, gum = near_mouth.lay's; dent = the record's dentition (record.py), f = record units to SL; depth(points) -> how far each stands out of the shut mouth (> 0: out);
    uv(crest vertex) -> its place on the lining's map (a cuff wears the gum it grows from).
    -> dict(V, N, F, H (height share, -1 on a cuff), UV (a cuff's place on the map, nan on a tooth), of, root [[(near vertex, share)] a tooth], stats)"""
    V0 = np.asarray(V); out = dict(V=[], N=[], F=[], H=[], UV=[], of=[], root=[]); st = dict(record=0, built=0, too_small=0, no_room=0, leaned=0, shortened=0); n0 = 0
    for jaw in (1, -1):
        for sg in (1, -1):
            a = arch(V0, gum, jaw, sg); edge = float(a['s'][-1]); S = TE.slots(dent, jaw > 0, edge / f, side=sg); st['record'] += len(S); S = sorted(TE.socketed(S, edge, f, st, SEEN), key=lambda q: q[0])
            for i, (t, inset, ln, wid, lean, curve, kind) in enumerate(S):
                L, half = ln * f, 0.5 * wid * ln * f; p, n, b, along, w, h_ = at(a, t * edge); kind = kind if kind in OUTLINE else 'cone'; notched = kind == 'incisor' and TE.notched(dent, jaw > 0, i)
                gap = min([abs(S[j][0] - t) * edge for j in (i - 1, i + 1) if 0 <= j < len(S)] + ([2 * t * edge] if i == 0 else []) + [9.0]); p = p + b * inset * f; r0 = np.radians(lean)
                n1, b1 = n * np.cos(r0) - b * np.sin(r0), b * np.cos(r0) + n * np.sin(r0)
                for k, turn in [(1.0, t_) for t_ in TURN] + [(s_, TURN[-1]) for s_ in SHORT[1:]]:
                    c, s = np.cos(np.radians(turn)), np.sin(np.radians(turn)); n2, b2 = n1 * c + b1 * s, b1 * c - n1 * s; V, NN, F, H = crown(p, n2, b2, along, L * k, half, curve, kind, notched)
                    if depth is None or depth(V).max() <= OUT_MAX: break
                st['leaned'] += turn > 0; st['shortened'] += k < 1
                parts = [(V, NN, F, H, None)]
                if PEGS: parts = [(V - n2 * 0.5 * L * k, NN, F, H, None)]
                else: q = cuff(p, n, b, along, half, CUFF_SHARE * gap, kind, a['w'], h_); parts.append(q + (np.full(len(q[0]), -1.0), None if uv is None else uv(w)))
                for V, NN, F, H, U in parts:
                    F = _outward(V, F, p - n * 0.0 if H[0] < 0 else V.mean(0)); out['V'].append(V); out['N'].append(NN); out['F'] += [[v + n0 for v in q] for q in F]; out['H'].append(H); out['of'].append(np.full(len(V), len(out['root'])))
                    out['UV'].append(np.full((len(V), 2), np.nan) if U is None else np.tile(U, (len(V), 1))); n0 += len(V)
                out['root'].append(w); st['built'] += 1
    for k, e in (('V', (0, 3)), ('N', (0, 3)), ('H', (0,)), ('UV', (0, 2)), ('of', (0,))): out[k] = np.concatenate(out[k]) if out[k] else np.zeros(e)
    out['of'] = out['of'].astype(int); st['tris'] = sum(len(q) - 2 for q in out['F']); out['stats'] = st
    return out
