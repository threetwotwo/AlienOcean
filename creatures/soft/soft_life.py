#!/usr/bin/env python3
"""soft_life.py 0.5.0: the reef's soft bodies: anemones, leather coral, pulsing coral. One builder, one record a species, used by the key frame pictures
(Blender, fine) and by the game (three light levels), so both show the same animal.
A soft body here = a fixed body (foot, stalk, disc) + many ARMS. An arm is a round tube along a curve that keeps its length: it leaves the body at the lean
`foot`, ends at the lean `tip` (each a turn from upright, radians toward x and z), and its lean grows evenly between them. Everything that moves an arm (water,
a swimmer, folding in when touched) only turns those two leans, so an arm bends and never stretches. The game does that on the GPU (fish-free, nothing stored:
engine/godot/look/soft_life.gdshader) from the numbers this file writes beside each vertex; the picture bakes one moment of it.
usage: soft_life.py OUT [species ...]   -> OUT/<species>/{soft,soft_LOD1,soft_LOD2}.glb, and soft_close.glb for the kinds an eye comes near to (record: close)
Frame: metres, y up, standing on y = 0 (sunk 3 cm), real size. Vertex layout: see write().
"""
import json, os, struct, sys
import numpy as np
A = np.array

def rgb(h): return A([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)])
def ss(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, t): return a * (1 - t) + b * t

# Sizes are of grown animals. disc: radius (m); height: how high the disc stands; stalk: the body's width at its narrowest, as a share of the disc;
# close: the level for an eye that is near (metres: SoftLife KINDS close): (share of the arms, rings up to .6 of the arm, sides there, disc sides, disc rings, sides of the round end).
# fold: how much the margin waves, and in how many waves; ruffle: smaller folds of the outer edge alone: how high (share of the radius), how many; lip: how thick the fleshy edge is (m), it closes round, not sharp as a dish; drop: how far the margin hangs down (share of the radius); arms: length, thickness (radius), how
# thick the end is against the middle; folds: how many the soft wall of the body lies in, and how deep (share of the radius): it holds water, not bone, so it never stands smooth; splay: lean of the outermost arms (rad); comb: how far the water's last push still leans neighbouring arms one way.
SPECIES = {
    # blue carpet anemone (Stichodactyla): one thick sheet, far wider than the rock it holds, lies in plump folds set all over with short fingers; cobalt ends, grey violet below, dark hollows where the clownfish hide. carpet: carpet.py
    "anemone_carpet": dict(disc=.36, arms=dict(n=6800, len=.036, r=.0040, end=1.20, taper=.16), comb=.85, wild=.13, carpet=dict(seed=24, size=.30, wide=.1227, high=.098, swell=.034, dome=.032, lobes=10, uneven=1.1, fall=.06, lean=.060, rough=.16, bays=.19, locks=.45, patchy=.20, seat="calm_garden_cream_mound", long=(1.18, 1.0), off=(-.03, .06), hang=(0., .035), hollows=((.12, .34, .26), (-.42, -.25, .20))),
        paint=dict(body=("#3b2a4a", "#5a4470"), disc="#5b4a86", arm=("#4a2e58", "#2f3f9e", "#2f5fe4", "#8ab4ff"), worn="#7a62b4", mottle=.75, deep=.75), close=(1., (0., .50, .87, .955), 5, .016), lod=[(1., (0., .58, .94), 4, .022), (.34, (0., .90), 3, .034), (.096, (0., .86), 3, .030)]),
    # magnificent anemone (Radianthus magnifica), as the film draws it and as it lives: a tall crown of many slim arms that lean together in locks, each lit through, on a bold smooth body with a flared lip.
    # crown: how the arms stand (crown_arms): foot, tip = how far those at the margin lean out where they begin and where they end; lock = how many arms lean their ends together, and how far; hook = how much an arm's last third curls; curl = the share
    # that curls right over; hang = the share of the margin's arms that hang over the lip. bulb: how much wider the end is, waves: how unevenly thick an arm is. purse: how it folds in: the lip's radius (share of the disc's), its height (m), how deep the disc sinks (m), the belly
    "anemone_magnifica": dict(disc=.205, height=.155, stalk=.78, fold=(.20, 2, 5), lip=.009, drop=.02, bare=.05, arms=dict(n=400, len=.205, r=.0078, end=1.10, taper=.14, waves=.05), crown=dict(foot=1.45, tip=.10, lock=(9, .35), hook=1.05, curl=.01, hang=1.0, uneven=.16, part=.30, grip=.08, seat=.30, rim=.90), comb=.60, wild=.035, folds=(7, .075), splay=0., droop=0.,
        purse=(.46, .20, .075, 1.04), paint=dict(body=("#431a3b", "#7e2f5c"), disc="#7d4a6c", arm=("#70467c", "#a474ae", "#d09fb4", "#efcdbb")), close=(1., 7, 7, 112, 28, 12), lod=[(1., 8, 6, 56, 20), (.42, 5, 4, 22, 8), (.16, 3, 3, 12, 5)]),
    # long-armed anemone (Macrodactyla doreensis): few long soft arms that trail with the water, on a low body in the sand
    "anemone_long": dict(disc=.13, height=.05, stalk=.85, fold=(.10, 3, 5), drop=.10, bare=.16, arms=dict(n=190, len=.17, r=.0050, end=.80, taper=.25), splay=1.0, droop=1.15, comb=1.05, wild=.20, folds=(13, .035),
        paint=dict(body=("#6a3a2c", "#9b5a3e"), disc="#8d7466", arm=("#6f5f58", "#bfa98f", "#f3e6cc")), close=(.70, 6, 6, 78, 16, 9), lod=[(.70, 10, 5, 52, 12), (.35, 6, 4, 14, 6), (.22, 4, 3, 8, 3)]),
    # toadstool leather coral (Sarcophyton): a fleshy folded cap on a thick stalk, furred with short fine polyps
    "leather_toadstool": dict(disc=.20, height=.17, stalk=.42, fold=(.18, 3, 5), ruffle=(.050, 8), lip=.010, drop=.26, bare=.0, arms=dict(n=2600, len=.015, r=.0012, end=1.6, taper=.0), splay=1.25, droop=.10, comb=.25, wild=.22,
        paint=dict(body=("#a67d63", "#dcba9a"), disc="#d9b877", arm=("#cfa862", "#ecd08c", "#fbeec6")), lod=[(.76, 3, 4, 56, 22), (.185, 3, 3, 36, 13), (0., 0, 0, 20, 8)]),
    # pulsing coral (Xenia): a clump of soft stalks, each ends in a hand of eight feathery fingers that open and close
    "pulse_xenia": dict(hands=34, spread=.13, height=(.06, .13), stalk_r=.0055, arms=dict(n=8, len=.030, r=.0017, end=.8, taper=.25), splay=1.25, droop=.35, comb=.2, wild=.08,
        paint=dict(body=("#8f5f7e", "#dba0bd"), disc="#dba0bd", arm=("#c9789f", "#f0b3cb", "#fff0f2")), lod=[(1., 7, 5, 8, 5), (.6, 4, 4, 6, 4), (.25, 3, 3, 4, 3)]),
    # sun coral (Tubastraea): a tight clump of short orange cups, each with a ring of yellow fingers. It needs no sun: it eats drifting food, so it lives in
    # caves and under ledges where the reef's other corals cannot (Gary 22 Dec: "corals do not grow in places where there aren't enough sun")
    "sun_coral": dict(hands=44, spread=.15, height=(.018, .055), stalk_r=.0095, arms=dict(n=13, len=.017, r=.0017, end=.7, taper=.30), splay=1.15, droop=.30, comb=.0, wild=.10,
        paint=dict(body=("#b8431a", "#f07a2a"), disc="#f07a2a", arm=("#f08a2c", "#ffb63c", "#ffe08a")), lod=[(1., 6, 4, 8, 5), (.6, 3, 3, 6, 4), (.25, 2, 3, 4, 3)]),
}

def noise(p, seed, f):      # smooth noise in about -1 .. 1 from summed sines
    r = np.random.default_rng(seed); o = 0.
    for _ in range(7): o = o + np.sin(p @ (r.normal(size=p.shape[-1]) * f) + r.uniform(0, 6.3))
    return o / 2.6

def margin(S, seed):      # the disc's shape: height and reach at (share of the radius, bearing)
    r = np.random.default_rng(seed); a, k1, k2 = S["fold"]; ph = r.uniform(0, 6.3, 4); R, H, d = S["disc"], S["height"], S["drop"]; (b, k3), lip = S.get("ruffle", (0., 1)), S.get("lip", 0.); p3 = np.random.default_rng(seed + 31).uniform(0, 6.3, 3)
    def f(q, an):
        lobe = 1 + .13 * np.sin(k1 * an + ph[0]) * q + .06 * np.sin(k2 * an + ph[1]) * q
        z = H + R * (.10 * q ** 2 - d * q ** 4 + a * q ** 3 * (np.sin(k1 * an + ph[2]) + .55 * np.sin(k2 * an + ph[3])))
        if b: u = k3 * an + 1.1 * np.sin(2 * an + p3[0]) + p3[1]; z = z + R * b * q ** 5 * np.sin(u) * (.75 + .35 * np.sin(an + p3[2])); lobe = lobe + .45 * b * q ** 5 * np.cos(u)      # no two folds alike
        if lip: z = z + lip * np.sqrt(np.clip(1 - np.clip((q - 1 + lip / R) * R / lip, 0, 1) ** 2, 0, 1))
        return np.stack(np.broadcast_arrays(R * lobe * q * np.cos(an), np.maximum(z, .03), R * lobe * q * np.sin(an)), -1)
    return f

def folds(S, seed, s, an):      # the body's wall lies in soft folds from the foot up to the lip: round backs, tight valleys, no two alike. -> how far it stands out, how deep in a valley (0..1)
    n, d = S["folds"]; r = np.random.default_rng(seed + 21); w = np.stack([np.cos(an), np.sin(an)], -1); u = n * an + 1.5 * noise(w, seed + 22, 1.6) + .5 * np.sin(3.1 * s + r.uniform(0, 6)); back = np.abs(np.cos(u / 2)) ** .55
    big = .75 + .35 * noise(w, seed + 23, 2.4); k = ss(s, -.05, .18) * (1 - ss(s, .80, .99)); return S["disc"] * d * big * k * (back - .62), (1 - back) * k

def openness(P, N, arms, a, body, tri, n=40, seed=5):
    """the share of the water's light that comes to a place on the body (0..1), after its own folds and the crown of arms over it have taken theirs: n rays over the
    open half, more of them where the light falls straight; an arm lets a third of the light on (thin living tissue), the body lets none through"""
    r = np.random.default_rng(seed); u1, u2 = (np.arange(n) + .5) / n, np.mod(np.arange(n) * .6180339, 1); z = np.sqrt(1 - u1); q = np.sqrt(u1); h = np.linspace(0, 1, 5); seg = []
    for p0, f, t, l, sz, *_, hk in arms: X = p0 + curve(np.repeat(f[None], 5, 0), np.repeat(t[None], 5, 0), l * np.ones(5), h, hk); seg.append(np.stack([X[:-1], X[1:]], 1))
    seg = np.concatenate(seg); rad = np.repeat([a["r"] * x[4] for x in arms], 4); sa, sd = seg[:, 0], seg[:, 1] - seg[:, 0]; dd = (sd ** 2).sum(1); ta, e1, e2 = body[tri[:, 0]], body[tri[:, 1]] - body[tri[:, 0]], body[tri[:, 2]] - body[tri[:, 0]]; E = np.zeros(len(P))
    for i, (p, nn) in enumerate(zip(P, N)):
        x = np.cross(nn, (0, 1., 0) if abs(nn[1]) < .9 else (1., 0, 0)); x /= np.linalg.norm(x); y = np.cross(nn, x); ph = 6.2832 * (u2 + r.random()); D = (q * np.cos(ph))[:, None] * x + (q * np.sin(ph))[:, None] * y + z[:, None] * nn; o = p + nn * .004
        light = np.where(D[:, 1] > 0, .08 + .92 * D[:, 1], .08 * (1 + D[:, 1]))      # under water nearly all of it comes from overhead; level and below only what water and sand throw back
        w0 = o - sa; b = D @ sd.T; dw = D @ w0.T; ew = (sd * w0).sum(1); den = np.maximum(dd - b * b, 1e-12); sc = np.clip((ew - b * dw) / den, 0, 1); tc = np.maximum(b * sc - dw, 0); C = w0[None] + tc[..., None] * D[:, None] - sc[..., None] * sd[None]; hit = ((C ** 2).sum(-1) < rad ** 2) & (tc > .001); T = .36 ** np.minimum(hit.sum(1), 6)
        pv = np.cross(D[:, None], e2[None]); det = (pv * e1).sum(-1); inv = 1 / np.where(np.abs(det) < 1e-12, 1e-12, det); tv = o - ta; uu = (pv * tv).sum(-1) * inv; qv = np.cross(tv, e1); vv = (D @ qv.T) * inv; tt = (qv * e2).sum(-1) * inv; T = T * ~((uu >= 0) & (vv >= 0) & (uu + vv <= 1) & (tt > .006)).any(1)
        E[i] = (light * T).sum() / light.sum() if light.sum() > 0 else 0
    return E

def grid(n, m, wrap=True):
    i = np.arange(n * m).reshape(n, m); j = np.roll(i, -1, 1); a, b, c, d = i[:-1], i[1:], j[1:], j[:-1]
    if not wrap: a, b, c, d = (q[:, :-1] for q in (a, b, c, d))
    return np.concatenate([np.stack([a, b, c], -1).reshape(-1, 3), np.stack([a, c, d], -1).reshape(-1, 3)])      # counter-clockwise from outside: a game does not draw a skin from behind

def facing(V):      # the share of the skin whose triangles turn the same way as its normals, by area
    P, T = V["p"], V["tri"]; f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); a = np.linalg.norm(f, axis=1); return float(a[(f * V["n"][T].sum(1)).sum(1) > 0].sum() / a.sum())

def dirs(b):
    m = np.linalg.norm(b, axis=-1, keepdims=True); k = np.sinc(m / np.pi); return np.stack([b[..., 0] * k[..., 0], np.cos(m[..., 0]), b[..., 1] * k[..., 0]], -1)
GP = ((.069432, .173927), (.330009, .326073), (.669991, .326073), (.930568, .173927))
def lean(foot, tip, h, hook=0.): return foot + (tip - foot) * h[..., None] + hook * (h * h * h)[..., None]      # an arm's lean grows evenly from its foot to its tip, and its last third may curl on by `hook`
def curve(foot, tip, L, h, hook=0.):      # where the arm is at the share h of its length (4-point Gauss over its directions): the shader's own sum
    return (h * L)[..., None] * sum(w * dirs(lean(foot, tip, h * g, hook)) for g, w in GP)
def turn_to(t, x, z):      # an offset (x, 0, z) carried from upright to the direction t by the shortest turn
    k = 1 / (1 + np.maximum(t[..., 1], -.98)); return np.stack([x * (1 - t[..., 0] ** 2 * k) - z * t[..., 0] * t[..., 2] * k, -(x * t[..., 0] + z * t[..., 2]), z * (1 - t[..., 2] ** 2 * k) - x * t[..., 0] * t[..., 2] * k], -1)

def cap(a): return float(np.clip(a["r"] * a["end"] / a["len"], .045, .12))      # the share of its length over which an arm's end closes: as long as it is thick, so the end is a round bead
def profile(a, h):      # an arm's thickness along it, metres: thick foot, even middle, a swollen or a thin end that closes round
    k = cap(a); r = a["r"] * (1 + a["taper"] * 1.6 * (1 - h) ** 2 - a["taper"] * h); r = r * (mix(1., a["end"], ss(h, .55, 1 - k)) if "waves" not in a else 1 + (a["end"] / (1 - a["taper"]) - 1) * ss(h, .78, 1 - k)); return r * np.sqrt(np.clip(1 - np.clip((h - 1 + k) / k, 0, 1) ** 2, .0, 1)) + 1e-5
def ring_faces(b, ns):
    """triangles between rings of points that may differ in their number of sides: an arm is slim at the foot and round where its end is looked at"""
    F = []; at = b + np.r_[0, np.cumsum(ns)]
    for n1, n2, a0, b0 in zip(ns[:-1], ns[1:], at[:-2], at[1:-1]):
        i = j = 0
        while i < n1 or j < n2:
            if i < n1 and (j == n2 or (i + 1) * n2 < (j + 1) * n1 - 1e-9): F.append((a0 + i, b0 + j % n2, a0 + (i + 1) % n1)); i += 1
            else:
                if n2 > 1: F.append((a0 + i % n1, b0 + j, b0 + (j + 1) % n2))
                j += 1
    return np.array(F)

def arms_of(S, seed, share):
    """-> root, foot lean, tip lean, length, size, phase, tone, rank, the lean of the hand it belongs to; one row an arm.
    rank 0..1 = the order in which arms stay when there are fewer of them: a coarser level holds the first ones of the finer level, so one turns into the other"""
    r = np.random.default_rng(seed + 7); a = S["arms"]
    if "hands" in S:
        n = S["hands"]; keep = max(int(round(n * share)), 3); i = np.arange(n); an = i * 2.39996; q = np.sqrt((i + .5) / n); base = np.stack([np.cos(an) * q * S["spread"] * .55, 0 * q - .03, np.sin(an) * q * S["spread"] * .55], -1); H = mix(S["height"][1], S["height"][0], q ** 1.5) * r.uniform(.8, 1.1, n)
        lean = np.stack([np.cos(an), np.sin(an)], -1) * (q * .75)[:, None] + r.normal(size=(n, 2)) * .10; order = np.argsort(r.random(n)); st = [(base[k], lean[k] * .5, lean[k] * 1.2, H[k] + .03, 6.2832 * np.mod(k * .381966, 1), (j + .5) / n) for j, k in enumerate(order[:keep])]; O = []
        for h, (p, f, t, l, ph, rank) in enumerate(st):
            top = p + curve(f[None], t[None], A([l]), A([1.]))[0]; d = dirs(t[None])[0]; m0 = np.arccos(np.clip(d[1], -1, 1)); up = A([d[0], d[2]]); up = up / (np.linalg.norm(up) + 1e-6) * m0
            for k in range(a["n"]):
                b = k / a["n"] * 6.2832 + ph; e = A([np.cos(b), np.sin(b)]); O.append((top - d * .002, up + e * S["splay"] * .75, up + e * (S["splay"] + S["droop"]), a["len"] * r.uniform(.92, 1.06) / share ** .15, 1. / share ** .3, ph, .5 + .35 * np.sin(h * 2.4), rank, up))
        return st, O
    if "crown" in S:
        P, N, foot, tip, hook, L, ph, tone, an = crown_arms(S, seed); n = len(P); i = np.arange(n); keep = np.argsort(np.mod(i * .7548777, 1))[:int(round(n * share))]; s = 1 / max(share, .05) ** .42; return None, [(P[k], foot[k], tip[k], L[k], s, ph[k], tone[k], (j + .5) / n, hook[k]) for j, k in enumerate(keep)]
    n = int(a["n"]); i = np.arange(n); an = i * 2.39996 + r.normal(size=n) * .10; q = np.sqrt((i + .5) / n) * (1 - S["bare"]) + S["bare"]; q = np.minimum(q + r.normal(size=n) * .008, 1.); f = margin(S, seed); e = 1e-3; P = f(q, an); du = f(np.minimum(q + e, 1.02), an) - f(q - e, an); dv = f(q, an + e) - f(q, an - e); N = np.cross(dv, du); N /= np.linalg.norm(N, axis=1)[:, None]; N *= np.sign(N[:, 1:2] + .35)
    m = np.arccos(np.clip(N[:, 1], -1, 1)); w = N[:, [0, 2]]; w = w / (np.linalg.norm(w, axis=1)[:, None] + 1e-6) * m[:, None]; out = np.stack([np.cos(an), np.sin(an)], -1); comb = np.stack([noise(P / S["disc"], seed + 1, 1.7), noise(P / S["disc"], seed + 2, 1.7)], -1) * S["comb"]
    if S["bare"] > 0:      # at the margin no arm leans in over the disc, however the edge curls: they hang out and down over it, so the wall under them is never bare
        rim = ss(q, .62, .92)[:, None]; inn = (w * out).sum(1, keepdims=True); w = w + out * (np.maximum(inn, .25) - inn) * rim; over = S.get("over", 0.) * ss(q, .80, .97)[:, None] * out
    else: over = 0.
    foot = w * .65 + out * (S["splay"] * .40 * q ** 2)[:, None] + comb * .35 + r.normal(size=(n, 2)) * S["wild"] * .5; tip = w * .55 + over + out * ((S["splay"] * .62 + S["droop"]) * q ** 1.6)[:, None] + comb + r.normal(size=(n, 2)) * S["wild"]
    L = a["len"] * r.uniform(.80, 1.12, n) * (.78 + .30 * q); ph = 6.2832 * np.mod(noise(P / S["disc"], seed + 3, 1.2) * .5 + r.random(n) * .15, 1); tone = np.clip(.5 + .5 * noise(P / S["disc"], seed + 4, 2.2) * .7 + r.normal(size=n) * .15, 0, 1); keep = np.argsort(np.mod(i * .7548777, 1))[:int(round(n * share))]; s = 1 / max(share, .05) ** .42
    # the order must not follow the spiral's own step (.618 of a turn, as it did at first), or fewer arms means a bald side
    if len(keep) > 40: c = np.histogram(np.mod(an[keep], 6.28318), 8, (0, 6.28318))[0]; assert c.min() > .5 * c.mean(), f"arms on one side only: {c}"
    return None, [(P[k] - N[k] * .003, foot[k], tip[k], L[k], s, ph[k], tone[k], (j + .5) / n, 0.) for j, k in enumerate(keep)]

def crown_arms(S, seed):
    """the arms of an anemone's crown: -> root, skin's normal, foot lean, tip lean, hook, length, phase, tone, one row an arm.
    They leave the flesh leaning outward, the more the nearer to the margin, and rise again, so the crown stands as one full bunch; the water combs them one way in wide sweeps; and arms that touch lean on each other, so their ends come together in
    locks with dark clefts between (each end goes part of the way to the middle of its lock). A few curl over, and round the margin whole stretches sink down and lie over the lip as a soft fringe (never single arms: those look like drips of wax)."""
    r = np.random.default_rng(seed + 7); a, c, R = S["arms"], S["crown"], S["disc"]; n = a["n"]; i = np.arange(n); an = i * 2.39996 + r.normal(size=n) * .10; q = np.minimum(np.sqrt((i + .5) / n) * (1 - S["bare"]) + S["bare"] + r.normal(size=n) * .012, .995) * c.get("rim", 1.)
    f = margin(S, seed); e = 1e-3; P = f(q, an); N = np.cross(f(q, an + e) - f(q, an - e), f(np.minimum(q + e, 1.02), an) - f(q - e, an)); N /= np.linalg.norm(N, axis=1)[:, None]; N *= np.sign(N[:, 1:2] + .35)
    m = np.arccos(np.clip(N[:, 1], -1, 1)); w = N[:, [0, 2]]; w = w / (np.linalg.norm(w, axis=1)[:, None] + 1e-6) * m[:, None]; out = np.stack([np.cos(an), np.sin(an)], -1); x = P / R
    sweep = np.stack([noise(x, seed + 1, .9), noise(x, seed + 2, .9)], -1); comb = sweep * S["comb"]; hill = noise(x, seed + 21, 1.0)      # wide and slow: neighbours bend alike, so the crown stays one calm shape
    g = seed * 2.4; pw = A([np.cos(g), np.sin(g)]); d_ = x[:, [0, 2]] @ pw - .10 - .16 * np.sin(2.2 * (x[:, [0, 2]] @ A([-pw[1], pw[0]])) + seed); part = np.tanh(d_ / .16) * np.exp(-(d_ / .50) ** 2)      # one parting runs across it: the arms lean away to both sides
    foot = w * .45 + out * (c["foot"] * q ** 1.6)[:, None] + comb * .3 + pw * (c["part"] * part)[:, None] + r.normal(size=(n, 2)) * S["wild"] * .6; tip = w * .25 + out * (c["tip"] * q ** 1.3)[:, None] + comb + pw * (.5 * c["part"] * part)[:, None] + r.normal(size=(n, 2)) * S["wild"]
    L = a["len"] * (1.10 - .27 * q ** 2) * (1 + c["uneven"] * hill) * (1 - .25 * np.exp(-(d_ / .14) ** 2)) * r.uniform(.95, 1.04, n); hook = (out * (.35 + .65 * q)[:, None] + sweep * 1.2) * c["hook"] + r.normal(size=(n, 2)) * c["hook"] * .15; one = np.ones(n)      # an S: out from the flesh, up, and over at its end, all neighbours the same way
    low = ss(q, .74, .98) * np.clip(.5 + 1.1 * noise(out * 1.1, seed + 9, 1.), 0, 1); tip += out * (c["hang"] * low)[:, None]; L *= 1 - .18 * low; over = r.random(n) < c["curl"]; g = r.uniform(0, 6.28, n); hook[over] += (np.stack([np.cos(g), np.sin(g)], -1) * r.uniform(.8, 1.5, (n, 1)))[over]
    k, pull = c["lock"]; free = ~over      # locks: seeds spread evenly over the crown, each arm goes to the nearest by where it ends
    for _ in range(2):
        E = P + curve(foot, tip, L, one, hook); rng = np.random.default_rng(seed + 11); mid = E[rng.choice(np.flatnonzero(free), max(int(n / k), 3), replace=False)]
        for _ in range(6): d = ((E[:, None] - mid[None]) ** 2).sum(-1); who = d.argmin(1); mid = np.stack([E[(who == j) & free].mean(0) if ((who == j) & free).any() else mid[j] for j in range(len(mid))])
        go = (mid[who] - E)[:, [0, 2]] * pull * .5 / (L * .5)[:, None]; go *= np.minimum(1, .6 / (np.linalg.norm(go, axis=1) + 1e-6))[:, None]; tip[free] += go[free]
    ph = 6.2832 * np.mod(noise(x, seed + 3, 1.2) * .5 + r.random(n) * .15, 1); tone = np.clip(.5 + .35 * noise(x, seed + 4, 2.2) + r.normal(size=n) * .12 + .15 * noise(mid[who] * 40, seed + 5, 1.), 0, 1); return P - N * .003, N, foot, tip, hook, L, ph, tone, an

def crown_light(arms, a, n=18, at=(.0, .3, .6, 1.)):
    """how open to the water's light each arm is at four places along it: rays over the upper half, an arm lets a third on"""
    r = np.random.default_rng(3); h = np.linspace(0, 1, 6); seg = []; own = []
    for j, (p0, f, t, l, sz, *_, hk) in enumerate(arms): o = np.ones(6); X = p0 + curve(f * o[:, None], t * o[:, None], l * o, h, hk); seg.append(np.stack([X[:-1], X[1:]], 1)); own += [j] * 5
    seg = np.concatenate(seg); own = A(own); rad = a["r"] * 1.05; sa, sd = seg[:, 0], seg[:, 1] - seg[:, 0]; dd = (sd ** 2).sum(1); z = np.sqrt((np.arange(n) + .5) / n); s = np.sqrt(1 - z * z); O = np.zeros((len(arms), len(at)))
    for j, (p0, f, t, l, sz, *_, hk) in enumerate(arms):
        o = np.ones(len(at)); X = p0 + curve(f * o[:, None], t * o[:, None], l * o, A(at), hk); g = np.arange(n) * 2.39996 + r.random() * 6.28; D = np.stack([s * np.cos(g), z, s * np.sin(g)], -1)
        for m, x in enumerate(X):
            w0 = x - sa; b = D @ sd.T; dw = D @ w0.T; ew = (sd * w0).sum(1); sc = np.clip((ew - b * dw) / np.maximum(dd - b * b, 1e-12), 0, 1); tc = np.maximum(b * sc - dw, 0); C = w0[None] + tc[..., None] * D[:, None] - sc[..., None] * sd[None]; hit = ((C ** 2).sum(-1) < rad ** 2) & (tc > .001) & (own != j)
            O[j, m] = (z * .5 ** np.minimum(hit.sum(1), 9)).sum() / z.sum()
    return O

def body_of(S, seed, m=24, k=10):      # the body without its folds, coarse: what stands between a place on it and the light
    f = margin(S, seed); an = np.arange(m) / m * 6.2832; top = f(np.ones(m), an); w, R = S["stalk"], S["disc"]; ring = lambda x, y: np.stack([np.cos(an) * R * w * x, 0 * an + y, np.sin(an) * R * w * x], -1)
    return np.concatenate([[(1 - q) ** 2 * ring(.98, -.03) + 2 * q * (1 - q) * ring(.86, S["height"] * .45) + q ** 2 * top for q in np.linspace(0, 1, k)], [f(np.full(m, q), an) for q in np.linspace(1, 0, 7)[1:]]]).reshape(-1, 3)

LIGHT = {}; n_rays = int(os.environ.get("RAYS", 32))
def build(name, lod=0, seed=1, fine=None):
    """-> dict of arrays, one row a vertex, and the triangles. fine = (share of the arms, rings, sides, disc sides, disc rings) for a picture"""
    S = SPECIES[name]; a = S["arms"]
    if "carpet" in S: return carpet_build(S, seed, S["close"] if lod == "close" else S["lod"][lod])
    close = 0 if fine or lod != "close" else S["close"][-1]; share, nr, ns, m, k = fine or (S["close"][:-1] if close else S["lod"][lod]); pt = S["paint"]; V = dict(p=[], n=[], root=[], h=[], foot=[], tip=[], L=[], ph=[], ox=[], oz=[], slope=[], col=[], open=[], rank=[], axis=[]); F = []; nv = 0
    def put(P, N, C, root=0., h=0., foot=0., tip=0., L=0., ph=0., ox=0., oz=0., slope=0., open_=1., rank=0., axis=0.):
        nonlocal nv; c = len(P)
        for q, v, w in (("p", P, 3), ("n", N, 3), ("root", root, 3), ("h", h, 0), ("foot", foot, 2), ("tip", tip, 2), ("L", L, 0), ("ph", ph, 0), ("ox", ox, 0), ("oz", oz, 0), ("slope", slope, 0), ("col", C, 3), ("open", open_, 0), ("rank", rank, 0), ("axis", axis, 2)): V[q].append(np.broadcast_to(np.asarray(v, float), (c, w) if w else (c,)))
        nv += c; return nv - c
    def tube(P0, foot, tip, L, size, ph, rad, C, nr_, ns_, open_, rank=0., axis=0.):
        k = cap(a); e_ = tuple(1 - k * np.array((.71, .21, 0.) if nr_ > 8 else (.55, 0.) if nr_ > 3 else (0.,))); rows = [(q, ns_) for q in np.r_[np.linspace(0, .86 if nr_ > 3 else .80, nr_ - len(e_)), e_]]
        if ("lip" in S and "crown" not in S) or ("crown" in S and ns_ < 4): rows[-1] = (rows[-1][0], 1)      # a polyp of the fur ends in one point: half its triangles were flat, and twice as many polyps can stand for them
        if close and "crown" in S: rows = [(q, ns_) for q in np.linspace(0, .86, nr_)] + [(q, close) for q in 1 - k * np.array((1.1, .72, .42, .20, .06, 0.))]
        elif close: rows = [(q, ns_) for q in np.linspace(0, .60, nr_)] + [(q, close) for q in (.74, *(1 - k * np.array((1., .62, .30, .08, 0.))))]
        h = np.concatenate([np.full(c, q) for q, c in rows]); th = np.concatenate([np.arange(c) / c * 6.2832 for _, c in rows]); r_ = rad(h) * size; hi, lo = np.minimum(h + .004, 1.), np.maximum(h - .004, 0.); dr = (rad(hi) - rad(lo)) * size / ((hi - lo) * L); ox, oz = r_ * np.cos(th), r_ * np.sin(th); one = np.ones(len(h))
        fo, ti, hk = foot[None] * one[:, None], tip[None] * one[:, None], axis if "crown" in S else 0.; t = dirs(lean(fo, ti, h, hk)); X = P0 + curve(fo, ti, L * one, h, hk) + turn_to(t, ox, oz); N = turn_to(t, np.cos(th), np.sin(th)) - t * dr[:, None]; N /= np.linalg.norm(N, axis=1)[:, None]
        b = put(X, N, C(h), P0, h, fo, ti, L, ph, ox, oz, dr, open_(h), rank, axis); F.append(ring_faces(b, [c for _, c in rows]))
    st, arms = arms_of(S, seed, share)
    c0, c1, c2 = (rgb(q) for q in pt["arm"][:3]); c3 = rgb(pt["arm"][-1]); b0, b1 = (rgb(q) for q in pt["body"]); dk = rgb(pt["disc"])
    if st is None:      # the body: from the foot up the outside to the margin, then the disc's upper face to its middle
        f = margin(S, seed); an = np.arange(m) / m * 6.2832; top = f(np.ones(m), an); ks = k; s = np.linspace(0, 1, ks); w = S["stalk"]; R = S["disc"]
        foot_ = np.stack([np.cos(an) * R * w * .98, 0 * an - (.09 if "crown" in S else .03), np.sin(an) * R * w * .98], -1); spread = 1 + S["crown"]["grip"] * (1 + .6 * noise(np.stack([np.cos(an), np.sin(an)], -1), seed + 41, 3.2)) if "crown" in S else None; waist = np.stack([np.cos(an) * R * w * .86, 0 * an + S["height"] * .45, np.sin(an) * R * w * .86], -1)
        B = np.concatenate([[(1 - q) ** 2 * foot_ + 2 * q * (1 - q) * (waist * 1.0) + q ** 2 * top] for q in s]); lip = ss(s, .75, 1.)[:, None, None]; B = B - A([0, .012, 0]) * lip * (1 - lip) * 4
        if spread is not None: g = (1 - ss(s, .15, .50)[:, None]) ** 1.6; B = B * np.stack([1 + (spread - 1) * g, np.ones_like(g * an), 1 + (spread - 1) * g], -1)      # where it holds the rock its foot spreads in soft lobes, and it goes deep enough to meet rock that slopes away under it
        qs = np.linspace(1, 0., max(k * 3 // 4, 3)); lr = S.get("lip", 0.) / R
        if lr: qs = np.r_[1 - lr * (1 - np.cos(np.linspace(0, np.pi / 2, 4 if k > 10 else 3))), np.linspace(1 - lr, 0, max(k * 3 // 4 - 2, 3))[1:]]      # rings close together where the edge turns over
        T = np.stack([f(np.full(m, q), an) for q in qs]); G = np.concatenate([B, T[1:]]); n1 = len(G); du = np.gradient(G, axis=0)
        if lr: d_ = np.diff(G, axis=0); d_ /= np.linalg.norm(d_, axis=2, keepdims=True) + 1e-9; du = np.concatenate([d_[:1], d_[1:] + d_[:-1], d_[-1:]])      # rings unevenly far apart: a turn is halved, not weighed by length
        dv = np.roll(G, -1, 1) - np.roll(G, 1, 1); N = np.cross(du, dv); N[-1] = (0, 1, 0); N /= np.linalg.norm(N, axis=2, keepdims=True) + 1e-12
        if np.mean(np.sum(N[1:len(B) - 1] * (G[1:len(B) - 1] * A([1, 0, 1])), 2)) < 0: N = -N; N[-1] = (0, 1, 0)
        deep = np.zeros((ks, m)); wall = None
        if "folds" in S:      # its own soft folds, and the shade of its crown
            big = G.reshape(-1, 3).copy(), grid(n1, m); out_, deep = folds(S, seed, s[:, None], an[None]); fine_ = m >= 4 * S["folds"][0]
            if fine_: G[:ks] += N[:ks] * out_[..., None]; du = np.gradient(G, axis=0); dv = np.roll(G, -1, 1) - np.roll(G, 1, 1); M_ = np.cross(du, dv); M_ /= np.linalg.norm(M_, axis=2, keepdims=True) + 1e-12; N[:ks] = M_[:ks] * np.sign((M_[:ks] * N[:ks]).sum(2, keepdims=True) + 1e-9)
            else: deep = deep * 0 + deep.mean()
            wall = openness(G[:ks].reshape(-1, 3), N[:ks].reshape(-1, 3), arms_of(S, seed, 1.)[1], a, big[0] if m < 30 else body_of(S, seed), big[1] if m < 30 else grid(16, 24)).reshape(ks, m) * (1 - .45 * deep)
            if "crown" in S: wall *= 1 - S["crown"]["seat"] * (1 - ss(s, .2, .55))[:, None]      # (it grips the rock in a dip: the stone round its foot takes the light there)
        q = np.r_[s, 1 + (1 - qs[1:] if lr else np.linspace(0, 1, n1 - ks))][:, None, None]; C = np.where(q <= 1, mix(b0, b1, np.clip(q, 0, 1) ** (1.1 if "crown" in S else 1.5 if "folds" in S else .7)), mix(b1, dk, ss(q, 1., 1.25))) * np.ones((1, m, 1)); C[:ks] *= 1 - .30 * deep[..., None]; op = np.where(q[..., 0] <= 1, .30 + .5 * np.clip(q[..., 0], 0, 1), np.where(a["len"] > .04, .30, .9)) * np.ones((1, m))
        if wall is not None: op[:ks] = mix(wall, op[ks], ss(s, .94, 1.)[:, None])
        fur = ((ss(q, .99, 1.012) if lr else ss(q, .90, 1.02)) if a["len"] < .04 else 0 * q) * np.ones((1, m, 1)); fur = np.concatenate([np.broadcast_to(mix(c1, c2, .4) if lr else c2, C.shape), fur], 2).reshape(-1, 4)      # polyps too fine to model one by one: the shader sets them on the skin
        put(G.reshape(-1, 3), N.reshape(-1, 3), C.reshape(-1, 3), foot=fur[:, :2], tip=fur[:, 2:], open_=op.ravel(), axis=np.stack([np.minimum(q[..., 0], 1.) * np.ones((1, m)), (q[..., 0] <= 1) * np.ones((1, m))], -1).reshape(-1, 2) if "crown" in S else 0.); F.append(grid(n1, m))      # (a crown's body tells how far up its wall a place is, and that it is the wall)
    else:
        for p, f, t, l, ph, rank in st: tube(p, f, t, l, 1. / share ** .3, ph, lambda q: S["stalk_r"] * (1.25 - .35 * q + .35 * ss(q, .8, 1.)), lambda q: mix(b0, b1, ss(q, 0., .9)[:, None]), max(nr - 2, 3), ns, lambda q: .25 + .6 * q, rank)
    if "crown" in S:
        key = name, seed, n_rays
        if key not in LIGHT: LIGHT[key] = crown_light(arms_of(S, seed, 1.)[1], a, n_rays)
        for (p, f, t, l, sz, ph, tone, rank, axis), o in zip(arms, LIGHT[key]): tube(p, f, t, l, sz, ph, lambda h: profile(a, h) * (1 + a["waves"] * np.sin(h * 11 + ph * 3) * ss(h, .05, .3) * (1 - ss(h, .7, .9))), lambda h: mix(mix(c0, c1, ss(h, .0, .60)[:, None]), mix(c2, c3, ss(h, .88, .97)[:, None]), (ss(h, .45, .95))[:, None]) * (1 + (tone - .5) * A([.16, .22, .10])), nr, ns, lambda h: np.interp(h, (0., .3, .6, 1.), o), rank, axis)
    elif nr:
        for p, f, t, l, sz, ph, tone, rank, axis in arms: tube(p, f, t, l, sz, ph, lambda h: profile(a, h), lambda h: mix(mix(c0, c1, ss(h, .0, .55)[:, None]), c2, ss(h, .62, .97)[:, None]) * (1 + (tone - .5) * A([.10, .16, .06])), nr, ns, (lambda h: .20 + .80 * ss(h, .0, .75)) if a["len"] > .04 else (lambda h: .75 + .25 * h), rank, axis)
    V = {q: np.concatenate(v) for q, v in V.items()}; V["tri"] = np.concatenate(F); V["col"] = np.clip(V["col"], 0, 1)
    out = facing(V); assert out > .97, f"{name} level {lod}: only {out:.2f} of the skin faces outward"; return V

def carpet_build(S, seed, level):
    """a carpet anemone at one level (share of the fingers, places along one where it has a ring, sides, how fine the skin is). Beside a finger's corners stand how much of the sky and of every other direction is open there:
    UV2 = mean of all directions, how strongly it leans to one; NORMAL = that one (a finger's own normal the game works out from its lean)"""
    import carpet
    seed = S["carpet"].get("seed", seed); G = carpet.grown(S, seed); a = S["arms"]; share, at, ns, step = level; pt = S["paint"]; c0, c1, c2, c3 = (rgb(q) for q in pt["arm"]); dk = rgb(pt["disc"]); b0, b1 = (rgb(q) for q in pt["body"]); n = int(((np.arange(G["n"]) + .5) / G["n"] < share - 1e-4).sum()); size = 1 / share ** .42; k = np.arange(n); far = 1 - share; c2 = mix(c2, rgb(pt.get("worn", pt["arm"][2])), .45 * far); c3 = mix(c3, c2, .75 * far); dk = mix(dk, c1, far)      # (from afar single ends are not seen, only their mean colour)
    h = np.r_[np.repeat(at, ns), 1.]; th = np.r_[np.tile(np.arange(ns) / ns * 6.2832, len(at)), 0.]; m = len(h); rad = lambda h: profile(a, h); hi, lo = np.minimum(h + .004, 1.), np.maximum(h - .004, 0.); r_ = rad(h if ns > 4 else np.minimum(h, .93)); r_[-1] = 1e-6; ox, oz = r_ * np.cos(th) * size, r_ * np.sin(th) * size
    one = np.ones((n, m)); H = h * one; foot, tip = (np.repeat(G[q][:n, None], m, 1) for q in ("foot", "tip")); L = G["L"][:n, None] * one; dr = np.clip((rad(hi) - rad(lo)) * size / (hi - lo) / G["L"][:n, None], -3., 1.); dr[:, -1] = -4.
    t = dirs(lean(foot, tip, H)); P = G["R"][:n, None] + curve(foot, tip, L, H) + turn_to(t, ox * one, oz * one)
    w = np.stack([np.interp(h, G["hs"], np.eye(4)[j]) for j in range(4)], -1); O, V0 = G["O"][:n] @ w.T, G["V0"][:n] @ w.T; V1 = np.einsum("nkd,mk->nmd", G["V1"][:n], w); v = np.linalg.norm(V1, axis=-1)
    C = mix(mix(c0, c1, ss(h, .10, .60)[:, None]), mix(c2, c3, ss(h, .86, .98)[:, None]), ss(h, .45, .95)[:, None])[None] * (1 + (G["tone"][:n, None, None] - .5) * A([.34, .26, .12])); C = mix(C, mix(mix(c0, c1, .25), rgb(pt.get("worn", pt["arm"][1])), ss(h, .2, .9)[:, None])[None], (pt.get("mottle", 0.) * (1 - ss(G["tone"][:n], .10, .62)))[:, None, None])      # some parts of it are a duller violet brown, as on living ones
    deep = G["low"](G["R"][:n])[:, None, None] * pt.get("deep", 0.); C = mix(C, rgb(pt.get("worn", pt["arm"][1]))[None, None] * C.mean(-1, keepdims=True) * 2.1, .45 * deep) * (1 - .55 * deep) * mix(1., .50 + .50 * ss(G["O"][:n, 2], *np.quantile(G["O"][:, 2], [.08, .55])), far)[:, None, None]; C = mix(C, C.mean(-1, keepdims=True) * A([1.02, .92, 1.25]), .38 * far)      # (from afar fewer, thicker fingers fill the hollows: there the dark between them is in the paint)
    f = []
    for i in range(len(at) - 1):
        for j in range(ns): p, q = i * ns + j, i * ns + (j + 1) % ns; f += [(p, p + ns, q + ns), (p, q + ns, q)]
    e = (len(at) - 1) * ns; f += [(e + j, m - 1, e + (j + 1) % ns) for j in range(ns)]; F = (A(f)[None] + (k * m)[:, None, None]).reshape(-1, 3)
    flat = lambda q, w=1: np.broadcast_to(q, (n, m) + ((w,) if w > 1 else ())).reshape((-1, w) if w > 1 else -1)
    # its skin: the upper face, and the same sheet's under side a finger's thickness below, closed at the rim
    X, T, rim = carpet.disc(step / S["carpet"]["size"]); B, up = G["f"](X); B = carpet.eased(B, T, rim, .6 * (far > .8)); N = carpet.normals(B, T); q = np.linalg.norm(X, axis=1); low = B - N * (.010 * (1 - ss(q, .93, 1.) * .5))[:, None] - A([0, .012, 0]) * ss(q, .9, 1.)[:, None]; nb = len(B)
    o = G["ask"](B + N * (.004 + .030 * far))[0]; skin = mix(mix(b0, dk, .5), mix(c1, c2, .35), (far * .85 * ss(up, .1, .8))[:, None]); ring = np.stack([rim, np.roll(rim, -1)], -1); edge = np.concatenate([np.stack([ring[:, 0], ring[:, 1] + nb, ring[:, 1]], -1), np.stack([ring[:, 0], ring[:, 0] + nb, ring[:, 1] + nb], -1)])
    T2 = np.concatenate([T, T[:, ::-1] + nb, edge]); BP = np.concatenate([B, low]); BN = np.concatenate([N, -N]); wall = np.r_[np.zeros(nb), np.ones(nb)]; BO = np.r_[o, o * .5]; BC = np.concatenate([skin, np.repeat(b1[None], nb, 0)])
    z = lambda *s_: np.zeros((len(BP),) + s_); cat = lambda a_, b_: np.concatenate([a_, b_])
    V = dict(p=cat(P.reshape(-1, 3), BP), n=cat((V1 / (v[..., None] + 1e-9)).reshape(-1, 3), BN), root=cat(flat(G["R"][:n, None], 3), z(3)), h=cat(flat(H), z()), foot=cat(foot.reshape(-1, 2), z(2)), tip=cat(tip.reshape(-1, 2), z(2)), L=cat(flat(L), z()), ph=cat(flat(G["ph"][:n, None]), z()), ox=cat(flat(ox), z()), oz=cat(flat(oz), z()),
        slope=cat(flat(dr), z()), col=np.clip(cat(C.reshape(-1, 3), BC), 0, 1), open=cat(flat(O), BO), rank=cat(flat((k[:, None] + .5) / G["n"]), z()), axis=cat(np.stack([V0, v], -1).reshape(-1, 2), np.stack([np.r_[up, up], wall], -1)), tri=np.concatenate([F, T2 + n * m]))
    g = np.cross(P.reshape(-1, 3)[F[:, 1]] - P.reshape(-1, 3)[F[:, 0]], P.reshape(-1, 3)[F[:, 2]] - P.reshape(-1, 3)[F[:, 0]]); axis_ = np.repeat(P.mean(1), len(f), 0); mid = P.reshape(-1, 3)[F].mean(1)
    out = float((((mid - axis_) * g).sum(1) > 0).mean()); assert out > .9, f"only {out:.2f} of the fingers' skin faces outward"; return V

def write(path, V, name):
    """GLB: NORMAL, COLOR_0 = paint (sRGB) + how open to the light; TEXCOORD_0 = rank (arms_of), slope of the arm's skin; _2.._7 = CUSTOM0..2 of Godot:
    CUSTOM0 = the arm's root xyz, h; CUSTOM1 = foot lean xz, tip lean xz (on the body: the colour of its polyps' heads rgb, how furred it is); CUSTOM2 = length (0 = body, does not bend), phase, skin offset x z round the arm; TEXCOORD_1 = the lean of the hand an arm belongs to (0 = none)"""
    f4 = lambda *q: np.stack(q, -1).astype("<f4"); p, r = V["p"], V["root"]
    at = [("POSITION", p.astype("<f4"), 5126, "VEC3"), ("NORMAL", V["n"].astype("<f4"), 5126, "VEC3"), ("COLOR_0", (np.c_[V["col"], V["open"]] * 255 + .5).astype("u1"), 5121, "VEC4"), ("TEXCOORD_0", f4(V["rank"], V["slope"]), 5126, "VEC2"), ("TEXCOORD_1", f4(V["axis"][:, 0], V["axis"][:, 1]), 5126, "VEC2"),
          ("TEXCOORD_2", f4(r[:, 0], r[:, 1]), 5126, "VEC2"), ("TEXCOORD_3", f4(r[:, 2], V["h"]), 5126, "VEC2"), ("TEXCOORD_4", f4(V["foot"][:, 0], V["foot"][:, 1]), 5126, "VEC2"), ("TEXCOORD_5", f4(V["tip"][:, 0], V["tip"][:, 1]), 5126, "VEC2"), ("TEXCOORD_6", f4(V["L"], V["ph"]), 5126, "VEC2"), ("TEXCOORD_7", f4(V["ox"], V["oz"]), 5126, "VEC2")]
    buf = b""; views = []; acc = []; pr = {}
    for q, v, ct, ty in at:
        views.append(dict(buffer=0, byteOffset=len(buf), byteLength=v.nbytes, target=34962)); e = dict(bufferView=len(views) - 1, componentType=ct, count=len(v), type=ty)
        if q == "POSITION": e.update(min=[float(x) for x in v.min(0)], max=[float(x) for x in v.max(0)])
        if ct == 5121: e["normalized"] = True
        acc.append(e); pr[q] = len(acc) - 1; buf += v.tobytes(); buf += b"\0" * (-len(buf) % 4)
    t = V["tri"].astype("<u4").ravel(); views.append(dict(buffer=0, byteOffset=len(buf), byteLength=t.nbytes, target=34963)); acc.append(dict(bufferView=len(views) - 1, componentType=5125, count=len(t), type="SCALAR")); buf += t.tobytes()
    g = dict(asset=dict(version="2.0", generator="soft_life.py 0.5.0"), scene=0, scenes=[dict(nodes=[0])], nodes=[dict(name=name, mesh=0)], meshes=[dict(name=name, primitives=[dict(attributes=pr, indices=len(acc) - 1)])], accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(buf))])
    j = json.dumps(g, separators=(",", ":")).encode(); j += b" " * (-len(j) % 4)
    with open(path, "wb") as o: o.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(j) + 8 + len(buf)) + struct.pack("<II", len(j), 0x4E4F534A) + j + struct.pack("<II", len(buf), 0x004E4942) + buf)

if __name__ == "__main__":
    out = sys.argv[1]; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    for sp in sys.argv[2:] or SPECIES:
        os.makedirs(os.path.join(out, sp), exist_ok=True)
        for i in [*range(3)] + ["close"] * ("close" in SPECIES[sp]): V = build(sp, i); write(os.path.join(out, sp, "soft%s.glb" % ("_close" if i == "close" else "" if i == 0 else "_LOD%d" % i)), V, sp); print(sp, i, len(V["tri"]), "triangles", len(V["p"]), "vertices", "size", np.ptp(V["p"], 0).round(3))
