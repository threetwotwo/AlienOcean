"""worn.py 0.1.0 (reef thread, 24 Dec 2026): the small kit's corals after a life, no two alike. Gary 24 Dec: "They look copy. Need an imperfection / erosion pass".
build(kind, tone, tilt, v, small, life) = coral_kit.build of another colony of the same kind: its own seed, its own proportions, then storm, death and bites from coral_wear.py, in the shape before the skin is made.
The holdfast of every coral, life 0 too, wears old overgrown skeleton (stone) and never the living colour: a pink foot over a rock's edge read as a mushroom (garden, 24 Dec). In the tone ramp that is alpha 0:
there look/coral_tones.gdshaderinc shows the file's own paint."""
import numpy as np
from scipy import sparse
import coral_kit as K, coral_wear as W
ST = .012      # metres between the points of an arm
ARMS = {"bush": dict(stems=10, height=.36, spread=1.7, r0=.029), "thicket": dict(stems=8, height=.56, spread=.95, r0=.041)}; OLD = {"bush": dict(stems=15, height=.48, spread=1.75, r0=.033, forks=5, L0=.15, taper=.85, foot=.15)}      # an old, wide one has more and longer branches of the same thickness, thin ends, and a foot that has spread over the stone; a middle one drawn larger got clubbed ends like bones on a flat pad (blind judges, 24 Dec)
DOMES = {"brain": (.30, .30), "valley": (.45, .42), "moon": (.27, .35)}; SHELF = ("tiers", "table")

def shoots(seg):      # segments -> shoots of evenly spaced points, parents before children; the thicker child carries its parent on
    key = lambda p: tuple(np.round(p, 7)); kids = {}
    for s in seg: kids.setdefault(key(s[0]), []).append(s)
    ends = {key(s[1]) for s in seg}; S, A, R = [], [], []; q = [(k, s, -1, 0, 0) for k, l in kids.items() if k not in ends for s in l]
    while q:
        k, s, par, i, order = q.pop(0); P = [s[0]]; r = [s[2]]; br = []
        while s is not None: P.append(s[1]); r.append(s[3]); c = sorted(kids.get(key(s[1]), []), key=lambda c: -c[2]); br += [(key(s[1]), x) for x in c[1:]]; s = c[0] if c else None
        P = np.array(P); x = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; t = np.linspace(0, x[-1], max(int(x[-1] / ST), 4) + 1); X = np.stack([np.interp(t, x, P[:, a]) for a in range(3)], 1); me = len(S)
        S.append(dict(P=X, par=par, i=i, order=order)); A.append(t[-1] - t); R.append(np.interp(t, x, r))
        for k2, c in br: q.append((k2, c, me, int(np.argmin(np.linalg.norm(X - c[0], axis=1))), order + 1))
    return S, A, R

def spread(V, F):      # each vertex -> mean of its neighbours
    E = np.unique(np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1), axis=0); A = sparse.coo_matrix((np.ones(2 * len(E)), (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), (len(V),) * 2).tocsr(); return sparse.diags(1 / np.asarray(A.sum(1)).ravel()) @ A

def stone(C, V, n, g, up=.036, foot=9.):      # the holdfast: old bare skeleton, long overgrown like the stone round it; no wider than foot (m), or arms that lie along a wall turn to stone
    h = V @ n; h = h + .7 * np.maximum(np.linalg.norm(V - np.outer(h, n), axis=1) - foot, 0); k = np.clip((up + .020 * W.noise(V, .07, g) - h) / .022, 0, 1); k = (k * k * (3 - 2 * k))[:, None]; t = np.clip(.5 + .6 * W.noise(V, .10, g), 0, 1)[:, None]; X = (W.BARE * (1 - t) + W.CRUST * t) * (.78 + .12 * W.noise(V, .03, g, 2))[:, None]
    return np.c_[C[:, :3] * (1 - k) + X * k, np.maximum(C[:, 3], K.OWN_PAINT) * (1 - k[:, 0])]

class swapped:      # coral_kit's makers call each other by name: for one colony some of them are the worn ones
    def __init__(s, **kw): s.kw = kw
    def __enter__(s): s.old = {k: getattr(K, k) for k in s.kw}; [setattr(K, k, f) for k, f in s.kw.items()]
    def __exit__(s, *_):
        now = K.finish; [setattr(K, k, f) for k, f in s.old.items()]
        if now is not K.finish: K.finish.foot = getattr(now, "foot", None); K.finish.new = now.new

def finisher(g, spots, deep, lip, size):
    real = K.finish
    def finish(S, new_fn, tones, cleft=.05, sm=6, at=None):
        V, F = S.mesh(); V, F = K.biggest(V, F); V, Wm = K.relax(V, F, sm); N = K.normals(V, F); o = spots(); D = W.patches(V, N, o, g, size=size, rag=.5) if o else np.zeros(len(V)); V, N, D = W.erode(V, F, N, D, deep, lip, Wm, g); new = np.clip(new_fn(V), 0, 1) * (1 - D); p = K.place(V, S, new, cleft)
        for _ in range(4): p = .5 * p + .5 * (Wm @ p)
        real.new = finish.new = new; return V, F, K.ramp(p * (1 - D) + D * (.14 + .05 * W.noise(V, .03, g, 2)) + K.MOTTLE * K.mottle(V), tones)
    finish.far = None; return finish

def arms(f, kind, tone, tilt, rs, g, kn, old=False):
    if kind in ARMS: d = {**ARMS[kind], **{q: x for q, x in kn.items() if q in ARMS[kind]}}; u = g.uniform(-1, 1, 4); kn.update(stems=max(4, int(round(d["stems"] * (1 + .18 * u[0])))), height=d["height"] * (1 + .16 * u[1]), spread=d["spread"] * (1 - .16 * u[1] + .08 * u[2]), r0=d["r0"] * (1 + .07 * u[3]))
    else: d = {**dict(n=17, R=.27, H=.42), **kn}; u = g.uniform(-1, 1, 3); kn.update(n=max(6, int(round(d["n"] * (1 + .2 * u[0])))), R=d["R"] * (1 + .10 * u[1]), H=d["H"] * (1 - .16 * u[1] + .10 * u[2]))
    mark = []; keep = K.skin_branches; slim = kind == "bush"      # a bush's ends grow thin: clubbed ones read as bones
    def lived(seg, tips, h, k, foot, tones, glow, tilt=0, lean=.5, swell=1.13, collar=0):
        S, A, R = shoots(seg); R = [r * (.74 + .26 * np.clip(a / .11, 0, 1)) if slim else r for r, a in zip(R, A)]; r0 = np.median([r[0] for r in R]); S, A, R, dead = W.storm(S, A, R, ST, max(np.linalg.norm(s["P"][-1] * [1, 0, 1]) for s in S), g, hit=.42, dent=1, finger=max(r0 * .45, .0115)); R = [W.lumpy(s["P"], r, g, .10) for s, r in zip(S, R)]
        sg = [(p, q, a, b) for s, r in zip(S, R) for p, q, a, b in zip(s["P"][:-1:2], np.r_[s["P"][2::2], s["P"][-1:]], r[:-1:2], np.r_[r[2::2], r[-1:]])]; M = K.tip(tilt * lean); low = [s for s in S if s["par"] < 0]; a = low[g.integers(len(low))]["P"]
        mark.extend([(M @ s["P"][-1], r[-1] * (1.1 + .9 * d)) for s, r, d in zip(S, R, dead) if d > 0] + [(M @ a[len(a) // 3], r0 * g.uniform(1.6, 2.4))])
        return keep(sg, [(s["P"][-1], r[-1]) for s, r, d in zip(S, R, dead) if d == 0], h, k, foot, tones, glow, tilt, lean, 1. if slim else swell, collar)
    with swapped(skin_branches=lived, finish=finisher(g, lambda: mark, .003, .0013, .05)): return f(rs, tone, tilt, **kn)

def shelves(f, kind, tone, tilt, rs, g, kn, old=False):
    if kind == "tiers": kn["n"] = int(np.clip(kn.get("n", 4) + g.integers(-1, 2), 2, 5))
    P = []; plate = K.plate
    def cut(S, c, R, rng, **q):      # each plate is cut in its own field before it joins the others
        q["lobes"] = int(rng.integers(3, 8)); q["ruffle"] = q.get("ruffle", .04) * rng.uniform(.7, 1.6); T = object.__new__(K.Skin); T.h, T.lo = S.h, S.lo; T.D = np.full_like(S.D, K.BIG); T.T = np.full_like(S.T, 1.); u = plate(T, c, R, rng, **q); c = np.array(c, float)
        if g.random() < .45: a = g.uniform(-1.2, 1.2) if tilt else g.uniform(0, 6.28); P.extend(W.slab(T, c, np.array([np.cos(a), 0, np.sin(a)]), R, g))
        P.extend(W.bites(T, c, R, g, int(g.integers(1, 4)))); W.heal(T, R, .10); S.join(np.s_[:, :, :], T.D, q.get("k", .03) * .6); return u
    with swapped(plate=cut, finish=finisher(g, lambda: [(p, r * .8) for p, r in P if g.random() < .5], .002, .001, .05)): return f(rs, tone, tilt, **kn)

def domes(f, kind, tone, tilt, rs, g, kn, old=False):
    R, H = (kn.get(q, d) for q, d in zip("RH", DOMES[kind])); kn.update(R=R * (1 + .10 * g.uniform(-1, 1)), H=H * (1 + .16 * g.uniform(-1, 1))); made = K.dome
    def dome(R, H, h=.0056):      # not turned on a wheel: it leans to the light, one side fell behind
        V, F, Wm, N = made(R, H, h); a, b = g.uniform(0, 6.28, 2); w = np.array([np.cos(a), 0, np.sin(a)]); c = K.unit(np.array([np.cos(b), .25, np.sin(b)])); U = V / np.linalg.norm(V, axis=1)[:, None]
        V = V * [1 + .12 * g.uniform(-1, 1), 1, 1] + np.outer(np.clip(V[:, 1] / H, 0, 1) ** 1.5, w) * R * g.uniform(.06, .20) - U * (R * g.uniform(.12, .26) * np.exp(-(1 - U @ c) / .16))[:, None] + N * (R * .045 * W.noise(V, R * .9, g, 2))[:, None]; return V, F, Wm, K.normals(V, F)
    with swapped(dome=dome): V, F, C = f(rs, tone, tilt, **kn)
    Wm = spread(V, F); N = K.normals(V, F); h = V @ K.tip(tilt * .9)[:, 1]; at = lambda m: V[g.choice(np.flatnonzero(m))]; o = [(at((h > H * .12) & (h < H * .55)), R * g.uniform(.28, .42))] + ([(at(h > H * .4), R * g.uniform(.10, .16))] if g.random() < .6 else [])
    D = W.patches(V, N, o, g, size=R * .35, rag=.5); V, N, D = W.erode(V, F, N, D, .008, .003, Wm, g); return V, F, K.ramp(C[:, 3] * (1 - D) + D * (.15 + .05 * W.noise(V, .05, g, 2)), tone_of(tone))

tone_of = lambda t: K.TONES[t]
def build(kind, tone=None, tilt=0, v=0, small=False, life=0):
    f, t, s, k = K.KIT[kind]; tone = tone or t; old = small == "old"; age = 2 if old else int(small); g = np.random.default_rng([life, s, v, age, tilt]); how = arms if kind in ("bush", "thicket", "fingers") else shelves if kind in SHELF else domes if kind in DOMES else None
    if life and how: K.finish.far = None; V, F, C = how(f, kind, tone, tilt, np.random.default_rng(s + 100 * v + 50 * age + 1000 * life), g, dict(OLD[kind]) if old else dict(k) if small else {}, old)
    else: V, F, C = K.build(kind, tone, tilt, v, small)
    return V, F, stone(C, V, K.tip(tilt)[:, 1], g, .075 if old else .036, K.finish.foot[0] * 1.15 if how is arms else 9.)
