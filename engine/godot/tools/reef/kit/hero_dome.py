#!/usr/bin/env python3
"""hero_dome.py 0.2.0 (hero corals thread, 24 Dec 2026): the big dome of round heads as a colony that lived: beside the kit's even one (coral_kit.moon), never instead of it. Every number after the
dot is another colony (coral_wear.py). It grew more on its light side, a second lobe rose out of it, its heads are wide on top and small and crowded at the rim, and no two stand equally high;
fish scraped it, and a patch died. Up close its heads carry the cups the polyps sit in (look/coral_macro.gdshaderinc, by the UV hero_export.py writes).
usage: hero_dome.py <out dir> [a.1_violet ...]"""
import os, sys
import numpy as np
from scipy.spatial import cKDTree
import coral_kit as K, coral_wear as CW, hero_staghorn as H

SHAPES = {"a": dict(R=.27, H=.35, cell=.095, seed=3, rel=.32), "b": dict(R=.28, H=.37, cell=.085, seed=8, rel=.34), "c": dict(R=.28, H=.37, cell=.100, seed=12, rel=.42, plain=1, even=.5)}      # rel = how deep the valleys between the heads are (share of a head's width); plain = no dead patch on the crown; even = how much its heads differ in height. c is for a place seen from 5 m on, where shallow heads melt into one soft lump (blind round 17, 24 Dec)
# gold, bluebell, lilac and rose (and the dome's violet) set by the garden's lead against the approved picture in the game's light, 24 Dec (c14.png)
WAYS = {"violet": ("#6355a6", "#9b8cd8", "#bcb0eb"), "mint": ("#4f8f78", "#8fcaa6", "#bfe8c9"), "salmon": ("#a4664f", "#dda383", "#edd5b4"), "gold": ("#a8742f", "#e8b765", "#fbe3ac")}

def build(shape, way="violet", seat="t0"):
    shape, life = CW.life(shape); o = SHAPES[shape]; g = CW.rng(o, life); R, T, h = o["R"] * g.uniform(.90, 1.08), o["H"] * g.uniform(.84, 1.10), .0056; n = np.array([0, 1.0, 0])
    S = K.Skin([-R * 1.8, -.4 * R, -R * 1.8], [R * 1.8, T * 1.4, R * 1.8], h); X, Y, Z = S.axes([0, 0, 0], S.D.shape); a = g.uniform(0, 6.28); lean = np.array([np.cos(a), 0, np.sin(a)])
    def lump(c, r, t):      # widest a third of the way up: the rim tucks under
        x, y, z = X - c[0], Y - c[1], Z - c[2]; th = np.arctan2(z, x); w = 1 + g.uniform(.03, .08) * np.cos(2 * th + g.uniform(0, 6)) + g.uniform(.02, .06) * np.cos(3 * th + g.uniform(0, 6)); y0 = t * .34; q = np.sqrt((x / (r * w)) ** 2 + (z / (r * w)) ** 2 + np.where(y > y0, (y - y0) / (t - y0), (y0 - y) / (y0 * 1.75)) ** 2); return ((q - 1) * min(r, t) * .8).astype(np.float32)
    S.D = lump(lean * R * .06, R, T); al = np.s_[:, :, :]
    for k in range(int(g.integers(1, 3))): b = a + g.uniform(-1.2, 1.2) + 2.6 * k; s = g.uniform(.58, .80); S.join(al, lump(np.array([np.cos(b), 0, np.sin(b)]) * R * g.uniform(.58, .74), R * s, T * s * g.uniform(.9, 1.2)), .028)
    K.root(S, n, R * .8, .05, .03, .42); V, F = S.mesh(); V, F = K.biggest(V, F); V, Wm = K.relax(V, F, 6); N = K.normals(V, F)
    if (V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0: F = F[:, ::-1]; N = K.normals(V, F)
    cell = lambda v: o["cell"] * (.62 + .55 * np.clip(v[:, 1] / T, 0, 1)) * (1 + .22 * CW.noise(v, .30, np.random.default_rng(o["seed"] + life), 1)); g2 = np.random.default_rng(o["seed"] * 7 + life); Q = V[g2.choice(len(V), 9000)]; Q = Q[Q[:, 1] > -.03]; cq = cell(Q); P = []      # heads: each takes the room its size asks for
    for i in range(len(Q)):
        if not P or (np.linalg.norm(np.array([p[0] for p in P]) - Q[i], axis=1) > .88 * .5 * (np.array([p[1] for p in P]) + cq[i])).all(): P.append((Q[i], cq[i]))
    z = np.array([p[1] for p in P]); P = np.array([p[0] for p in P])
    for _ in range(8): i = cKDTree(P).query(Q)[1]; P = np.array([.5 * P[k] + .5 * Q[i == k].mean(0) if (i == k).any() else P[k] for k in range(len(P))]); P = V[cKDTree(V).query(P)[1]]
    U = V + .006 * np.c_[CW.noise(V, .07, g), CW.noise(V, .07, g), CW.noise(V, .07, g)]; d, m = cKDTree(P).query(U, k=6); tall = 1 + (g.uniform(.60, 1.25, len(P)) - 1) * o.get("even", 1)      # valleys wander, they are no ruled lines
    # a head is a round swelling about its own middle (0.2.0). Until 0.1.0 its height came from the way to the border with its neighbour: equal heights ran along that many-sided border, so every head was a cut stone with straight ridges
    q = (1 - (d / (.66 * z[m])) ** 2) * (.6 + .4 * tall[m]); w = np.exp((q - q.max(1, keepdims=True)) / .07); q = (q * w).sum(1) / w.sum(1); mix = lambda v: (v[m] * w).sum(1) / w.sum(1); b = np.sqrt(np.clip(q, 0, 1)); b = np.where(q < .04, .2 + (q - .04) * 2.5, b); b = np.clip(b, 0, 1); tall = mix(tall)
    f = np.clip((V[:, 1] - .01) / .05, 0, 1); f = f * f * (3 - 2 * f); V = V + N * ((mix(z) * o["rel"] * 1.25 * b - .014) * f)[:, None]; V, Wm = K.relax(V, F, 3); N = K.normals(V, F)
    top = np.flatnonzero((V[:, 1] > .35 * T) & (N[:, 1] > .1)); side = np.flatnonzero((V[:, 1] > .14 * T) & (V[:, 1] < .36 * T) & (V @ [np.cos(a), 0, np.sin(a)] > .5 * R)); far = lambda: V[g.choice(side)]; spots = ([] if "plain" in o else [(far(), R * g.uniform(.26, .42))]) + ([(far(), R * g.uniform(.12, .2))] if g.random() < .6 and "plain" not in o else []) + [(V[g.choice(np.flatnonzero(V[:, 1] < .15 * T))], R * g.uniform(.3, .5))]
    # dead patches lie low on one side with a clear edge: across the crown one read as "a dirty dark spot" (blind round 19, 24 Dec)
    gone = CW.patches(V, N, spots, g, .09, .35); scr = np.zeros(len(V))
    for _ in range(int(g.integers(3, 7))):      # scrapes: short, shallow, in pairs, healing pale
        p = V[g.choice(top)]; i = np.argmin(((V - p) ** 2).sum(1)); t = K.unit(np.cross(N[i], g.normal(size=3)))
        for s in (-.006, .006): q = V - p - np.cross(N[i], t) * s; u = np.clip(q @ t, -.018, .018); scr = np.maximum(scr, np.exp(-(np.linalg.norm(q - u[:, None] * t, axis=1) / .0045) ** 2))
    V = V - N * (.0025 * scr)[:, None]; V, N, gone = CW.erode(V, F, N, gone, .0085, .0035, Wm, g); sky = H.open_water(S, V, N)
    for _ in range(6): sky = .5 * sky + .5 * (Wm @ sky)
    dark = .30 - .75 * (o["rel"] - .24); v = np.clip((dark + (1.05 - dark) * b) * (.55 + .55 * np.clip(V[:, 1] / T * 1.5, 0, 1)) + .10 * CW.noise(V, .12, g), 0, 1); heart, live, tip = map(K.srgb, WAYS[way]); q = v[:, None]; C = heart * (1 - q) + live * q; w = np.clip(b * tall - .75, 0, 1)[:, None] * .8 + .25 * scr[:, None]; C = C * (1 - w) + tip * w; C = np.clip(C * 1.20, 0, 1); C = CW.paint(C, gone, V, N, g)      # 1.20: its valleys hold so much shade that at the even dome's paint it stood a fifth darker
    build.seat = n; build.info = dict(heads=len(P), size=np.ptp(V, axis=0).round(2).tolist()); return dict(V=V, F=F, C=C, ramp=.5 * q * (1 - w) + w, N=N, new=w[:, 0], sky=np.clip(.75 + .25 * sky, 0, 1) * (1 - gone))

if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    for q in sys.argv[2:] or ["a.1_violet"]: z = build(*q.split("_")); np.savez_compressed(os.path.join(out, "hero_dome_%s.npz" % q), **{k: v.astype("i4" if k == "F" else "f4") for k, v in z.items()}); print("HERO", q, len(z["F"]), build.info)
