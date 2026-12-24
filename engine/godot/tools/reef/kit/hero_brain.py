#!/usr/bin/env python3
"""hero_brain.py 0.1.0 (hero corals thread, 24 Dec 2026): the big brain coral as a colony that lived. Its ridges grow on its own skin by the kit's recipe (coral_kit.meander, the lagoon's green dome
kf_brain_2_v113 that every judge praised); its body is one clear round form that grew more on its light side. Old ridges at the foot are lower, fish scraped its crown, and a patch died low on one side.
Every number after the dot is another colony (coral_wear.py). Asked by the garden's lead: a dome of round heads read as "a formless pile of balls" where the approved picture has a brain coral.
usage: hero_brain.py <out dir> [a.1_salmon ...]"""
import os, sys
import numpy as np
import coral_kit as K, coral_wear as CW, hero_staghorn as H
SHAPES = {"a": dict(R=.31, H=.36, wave=.094, seed=21, rel=.0095)}      # wave = from one ridge to the next (m); rel = half the way from groove to crest
WAYS = {"salmon": ("#984f40", "#e2946a", "#f2b886"), "lilac": ("#614290", "#9779cb", "#baa2e2"), "moss": ("#6c8276", "#aebf90", "#e4ebc6")}      # groove, the ridge's side, its crest

def build(shape, way="salmon", seat="t0"):
    shape, life = CW.life(shape); o = SHAPES[shape]; g = CW.rng(o, life); R, T, h = o["R"] * g.uniform(.94, 1.06), o["H"] * g.uniform(.92, 1.08), .0056; up = np.array([0, 1.0, 0])
    S = K.Skin([-R * 1.6, -.4 * R, -R * 1.6], [R * 1.6, T * 1.4, R * 1.6], h); X, Y, Z = S.axes([0, 0, 0], S.D.shape); a = g.uniform(0, 6.28); lean = np.array([np.cos(a), 0, np.sin(a)]); th = np.arctan2(Z, X); w = 1 + g.uniform(.03, .06) * np.cos(2 * th + g.uniform(0, 6)) + g.uniform(.02, .04) * np.cos(3 * th + g.uniform(0, 6)); y0 = T * .36
    x, z = X - lean[0] * R * .10 * np.clip(Y / T, 0, 1), Z - lean[2] * R * .10 * np.clip(Y / T, 0, 1); q = np.sqrt((x / (R * w)) ** 2 + (z / (R * w)) ** 2 + np.where(Y > y0, (Y - y0) / (T - y0), (y0 - Y) / (y0 * 2.8)) ** 2); S.D = ((q - 1) * min(R, T) * .8).astype(np.float32)      # widest a third of the way up; the rim hardly tucks under, and the ridges run down to the foot: a bare smooth skirt read as a neck
    K.root(S, up, R * .84, .03, .03, .42); V, F = S.mesh(); V, F = K.biggest(V, F); V, W = K.relax(V, F, 6)
    if (V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0: F = F[:, ::-1]
    N = K.normals(V, F); V = V + N * (.022 * R / .29 * CW.noise(V, .22, g, 2))[:, None]; N = K.normals(V, F)      # good years and bad: no turned bowl
    m = K.meander(V, F, W, o["wave"] * g.uniform(.94, 1.06), int(g.integers(1e6))); b = np.clip(m * 1.2 + .28, -1, 1)
    for _ in range(6): b = .5 * b + .5 * (W @ b)      # the flank is a slope, not the skin's own grid steps
    f = np.clip((V[:, 1] + .07) / .07, 0, 1); f = f * f * (3 - 2 * f); V = V + N * (o["rel"] * b * f)[:, None]; V, W = K.relax(V, F, 4); N = K.normals(V, F)
    side = np.flatnonzero((V[:, 1] > .10 * T) & (V[:, 1] < .30 * T) & (V @ lean < -.5 * R)); spots = [(V[g.choice(side)], R * g.uniform(.28, .42))]; gone = CW.patches(V, N, spots, g, .09, .35); scr = np.zeros(len(V)); top = np.flatnonzero((V[:, 1] > .45 * T) & (b > .3))      # it dies where the light is least: low, on the side it leans away from
    for _ in range(int(g.integers(2, 5))):      # scrapes across a crest: short, shallow, in pairs, healing pale
        p = V[g.choice(top)]; i = np.argmin(((V - p) ** 2).sum(1)); t = K.unit(np.cross(N[i], g.normal(size=3)))
        for s in (-.006, .006): u = V - p - np.cross(N[i], t) * s; l = np.clip(u @ t, -.018, .018); scr = np.maximum(scr, np.exp(-(np.linalg.norm(u - l[:, None] * t, axis=1) / .0045) ** 2))
    V = V - N * (.0025 * scr)[:, None]; V, N, gone = CW.erode(V, F, N, gone, .0085, .0035, W, g); sky = H.open_water(S, V, N)
    for _ in range(6): sky = .5 * sky + .5 * (W @ sky)
    r = np.clip(.5 + .5 * b * f - .12 * (1 - f), 0, 1); low = .72 + .28 * np.clip(V[:, 1] / T * 1.6, 0, 1); heart, live, tip = map(K.srgb, WAYS[way]); q = np.clip(r * 1.7, 0, 1)[:, None]; w = np.clip(r * 1.6 - .75, 0, 1)[:, None] * .75 + .2 * scr[:, None]
    C = heart * (1 - q) + live * q; C = C * (1 - w) + tip * w; C = np.clip(C * (low * (1 + .06 * CW.noise(V, .12, g)))[:, None], 0, 1); C = CW.paint(C, gone, V, N, g)
    build.seat = up; build.info = dict(heads=round(float(np.ptp(V[:, 0]) / o["wave"]), 1), size=np.ptp(V, axis=0).round(2).tolist()); return dict(V=V, F=F, C=C, ramp=.5 * r, N=N, new=np.ones(len(V)), sky=np.clip(.75 + .25 * sky, 0, 1) * (1 - gone))

if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    for q in sys.argv[2:] or ["a.1_salmon"]: z = build(*q.split("_")); np.savez_compressed(os.path.join(out, "hero_brain_%s.npz" % q), **{k: v.astype("i4" if k == "F" else "f4") for k, v in z.items()}); print("HERO", q, len(z["F"]), build.info)
