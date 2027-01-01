#!/usr/bin/env python3
"""giants.py 0.1.5: the sea's big swimmers for the game: a humpback whale and a giant manta ray, light versions for 8 m and further.
Each animal is one set of closed surfaces over (u, v) charts, so every detail level is the same shape read at a coarser step (no decimation, no pops), and the
colour and fine relief (throat pleats, knobs, gills, spots) are read from the same formulas into two textures.
usage: giants.py OUT [species ...]   -> OUT/<species>/{giant,giant_LOD1,giant_LOD2}.glb (colour, relief and collision hulls inside the finest)
Frame (as blockout/blockout_rider.gd): metres, head toward -z, y up, x = the animal's right; u = z / length + 0.5 (0 snout, 1 tail).
COLOR_0 = what the swim shader moves (fish/giant.gdshader): r = how far out along a side fin (humpback) or wing (manta), g = how far out along the flukes, b = 1 on a wing.
Shape sources: humpback proportions (flippers about a third of the body, flukes about a third) and manta (disc 2.2 x as wide as long) as in plans/look/dream_dec22; sizes in SPECIES.
"""
import json, os, struct, sys
import numpy as np
from scipy.interpolate import PchipInterpolator as Pc
from scipy.spatial import ConvexHull
A = np.array
SPECIES = {"humpback": {"length": 14.0, "lod": [(132, 56, 26, 10), (62, 26, 12, 6), (26, 12, 6, 4)]},
           "dolphin": {"length": 2.6, "lod": [(110, 40, 22, 10), (54, 20, 12, 6), (24, 10, 6, 4)]},
           "manta": {"length": 3.0, "span": 6.6, "lod": [(113, 39, 22, 14), (49, 17, 8, 6), (25, 9, 5, 4)]}}

def lin(h):
    c = A([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]); return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
def ss(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def gsm(h, w, f, seed):      # smooth noise in 0..1 by summed sines (seamless in v)
    r = np.random.default_rng(seed); u, v = np.meshgrid(np.linspace(0, 1, w), np.linspace(0, 1, h, endpoint=False)); o = 0
    for _ in range(24): o = o + np.sin(2 * np.pi * (u * r.normal() * f + v * r.integers(-int(f), int(f) + 1)) + r.uniform(0, 6.3))
    return .5 + .5 * o / 5.0

def even(X, Y, f, seed):      # soft round patches, f in a body length, as large across the wing as along it (gsm is stretched with the chart: on the ray's wide belly it drew streaks)
    r = np.random.default_rng(seed); an = r.uniform(0, 6.283, 28); k = f * r.uniform(.6, 1.3, 28); ph = r.uniform(0, 6.283, 28); return sum(np.sin(6.283 * k[i] * (X * np.cos(an[i]) + Y * np.sin(an[i])) + ph[i]) for i in range(28)) / 3.75

# ---- humpback: body chart (t along, a round), four blades
XS = [0, .012, .05, .12, .20, .30, .42, .55, .68, .80, .90, .95, .98, 1.]      # the tail stock ends flat and thin inside the flukes, never as a stub on top of them
TOP = Pc(XS, [-.004, .012, .024, .036, .052, .066, .074, .070, .057, .040, .026, .0135, .0045, .0002]); BOT = Pc(XS, [-.010, -.026, -.048, -.078, -.100, -.110, -.104, -.084, -.058, -.036, -.023, -.0125, -.0042, -.0002]); WID = Pc(XS, [.004, .026, .046, .062, .080, .092, .092, .078, .055, .033, .0185, .0175, .019, .004])
def hb_body(t, a, fine=True):
    """t, a broadcast arrays -> P (length 1, x forward), colour"""
    top, bot, wid = TOP(t), BOT(t), WID(t); ca, sa = np.cos(a), np.sin(a); cz = top * .35 + bot * .65; ex = 2 / 2.25
    y = wid * np.sign(ca) * np.abs(ca) ** ex; z = np.where(sa > 0, top - cz, bot - cz) * np.where(sa > 0, 1, 1) * np.abs(sa) ** ex + cz; x = .5 - t
    pl = np.cos(a * 46) * ss(-sa, .12, .45) * ss(t, .015, .06) * (1 - ss(t, .50, .60)); jaw = .004 - .030 * ss(t, .0, .20) - .045 * ss(t, .15, .24); g = np.exp(-((z - jaw) / .0036) ** 2) * (1 - ss(t, .20, .235)); kn = np.zeros(np.broadcast(t, a).shape); r = np.random.default_rng(3)
    for _ in range(34):
        tx, an = r.uniform(.01, .15), r.choice([r.normal(np.pi / 2, .45), r.normal(-.15, .12), r.normal(np.pi + .15, .12)]); d = np.hypot((t - tx) / .006, np.angle(np.exp(1j * (a - an))) / .075 / (1 + .6 / (wid / .05 + .2))); kn = np.maximum(kn, np.exp(-d ** 2))
    if fine: y = y + ca * (.0022 * pl + .003 * kn); z = z + sa * (.0022 * pl + .003 * kn); y = y * (1 - .05 * g)
    hump = np.exp(-((t - .645) / .030) ** 2) * np.exp(-((np.angle(np.exp(1j * (a - np.pi / 2)))) / .30) ** 2); z = z + .026 * hump; x = x - .02 * hump
    return np.stack(np.broadcast_arrays(x, y, z), -1), pl, kn, g, sa
def hb_colour(h, w):
    t, a = np.meshgrid((np.arange(w) + .5) / w, (np.arange(h) + .5) / h * 2 * np.pi); P, pl, kn, g, sa = hb_body(t, a); dk, bl, wh = lin('#26374f'), lin('#4a6482'), lin('#dfe6e6'); n1, n2 = gsm(h, w, 9, 1), gsm(h, w, 26, 2)
    k = ss(sa, -.1, .9)[..., None]; C = dk * (1 - .5 * k) + bl * .5 * k; q = (ss(-sa + .5 * (n1 - .5), .28, .62) * (1 - ss(t, .62, .85)))[..., None]; C = C * (1 - q) + wh * q; C = C * (1 - .55 * (ss(-pl, .1, .9) * ss(-sa, .12, .45) * (1 - ss(t, .5, .6)))[..., None]) * (1 - .6 * g[..., None]) * (.88 + .24 * n2[..., None]); b = np.clip(kn, 0, 1)[..., None]; C = C * (1 - .45 * b) + wh * .36 * b
    for sd in (0, np.pi):      # the eye, just above the mouth corner
        an = np.angle(np.exp(1j * (a - (sd + (-.33 if sd == 0 else .33))))); e = np.clip(1.4 - np.hypot((t - .220) / .0056, an / .076), 0, 1)[..., None]; C = C * (1 - e) + lin('#0b0d12') * e; e = np.clip(1.4 - np.hypot((t - .2178) / .0013, (an - (.030 if sd == 0 else -.030)) / .018), 0, 1)[..., None]; C = C * (1 - e) + lin('#dfeaf2') * e      # and its glint
    return np.clip(C, 0, 1), P
BLADES = {"pec": dict(root=(.235, .060, -.052), span=.30, cr=.100, ct=.050, sweep=(.24, 2.1), th=.16, up=-.14, wave=1., curve=.20, neck=.42), "fluke": dict(root=(-.482, .0, .0), span=.172, cr=.105, ct=.018, sweep=(.085, 1.4), th=.10, up=.012, wave=0., curve=.18, fil=.040)}
def blade(s, an, side, root, span, cr, ct, sweep, th, up, wave, curve, fil=0., neck=0.):      # neck: narrower where it leaves the body. A flipper is a third of a humpback's length, whichever way it hangs: keep span^2 + up^2 near .33^2
    ch = (cr + (ct - cr) * s ** 1.1) * np.sqrt(np.clip(1.005 - s ** 5, 0, 1)) * (1 + wave * np.sin(s * 28) * .10) * (1 - neck * np.exp(-(s / .16) ** 2)); q = .5 + .5 * np.cos(an); tt = np.sin(an) * (1 - .55 * (1 - q)) * np.sqrt(np.clip(q, 0, 1) + .02) * th
    x = root[0] - sweep[0] * s ** sweep[1] + ch * (q - .4) + fil * np.exp(-(s / .13) ** 2) * q ** 1.5 + fil * .55 * np.exp(-(s / .07) ** 2) * (1 - q); out = span * (s - .06 * curve * s ** 3); z = root[2] + up * s + curve * span * .35 * s ** 2 + tt * ch * (1.1 - .6 * s); return np.stack(np.broadcast_arrays(x, side * (root[1] + out), z), -1)

# ---- dolphin (29 Dec 2026, a stand-in with a true outline: beak, melon, back fin, flukes; bottlenose proportions): the humpback's chart and blades, smooth
DX = [0, .01, .05, .075, .10, .15, .22, .32, .45, .60, .75, .87, .94, .98, 1.]
DT = Pc(DX, [0, .008, .012, .016, .040, .062, .076, .085, .086, .070, .045, .026, .014, .005, .0002]); DB = Pc(DX, [-.004, -.012, -.017, -.021, -.033, -.052, -.072, -.088, -.086, -.064, -.038, -.022, -.012, -.004, -.0002]); DW = Pc(DX, [.003, .012, .016, .020, .037, .053, .068, .079, .077, .056, .030, .016, .012, .012, .003])
def dl_body(t, a): top, bot, wid = DT(t), DB(t), DW(t); m = (top + bot) / 2; return np.stack(np.broadcast_arrays(.5 - t, wid * np.cos(a), m + (top - bot) / 2 * np.sin(a)), -1)
DBLADES = {"pec": dict(root=(.215, .050, -.052), span=.135, cr=.070, ct=.018, sweep=(.095, 1.3), th=.14, up=-.075, wave=0., curve=.15), "fluke": dict(root=(-.470, .0, .0), span=.125, cr=.085, ct=.010, sweep=(.075, 1.3), th=.10, up=.004, wave=0., curve=.15, fil=.03), "back": dict(root=(.020, .066, .0), span=.100, cr=.125, ct=.016, sweep=(.105, 1.15), th=.10, up=0., wave=0., curve=0., fil=.03)}

# ---- manta: the disc's upper and lower sheet over (s across, q from front edge to back edge), horns, tail
def mt_sheet(s, c, low, fine=True):
    """-> positions, a (0 middle, 1 tip), q (0 front edge, 1 back edge), how deep in the mouth (0..1), way back from the front edge"""
    a = np.abs(s); q = .5 - .5 * np.cos(np.pi * c); LE = .40 - .06 * a - .62 * a ** 2.3 + .035 * np.exp(-((a - .17) / .05) ** 2); TE = np.minimum(-.47 + .17 * a + .22 * np.sin(np.pi * np.clip(a, 0, 1) ** .85) ** 1.3, LE - .002); TE = LE - (LE - TE) * np.sqrt(np.clip(1.0004 - a ** 16, 0, 1)); LE = LE - .05 * np.exp(-(a / .10) ** 4)
    x = LE + (TE - LE) * q; th = (.105 * np.exp(-(a / .23) ** 2) + .030 * (1 - a) ** 1.2 + .002) * np.sqrt(np.clip(q, 0, 1)) * 1.9 * (1 - q) ** .85; z = np.where(low, -th * (.42 + .30 * np.exp(-(a / .20) ** 2)), th * .62) + .02 * ss(a, .3, 1) * q * np.clip((LE - TE) / .14, 0, 1)
    fr = LE - x; cav = (1 - ss(a, .088, .128)) * ss(fr, -.001, .006) * (1 - ss(fr, .030, .058)) * low; lip = np.exp(-((fr - .064) / .013) ** 2) * (1 - ss(a, .10, .15)); z = z + np.where(low, .034 * cav - .0075 * lip, .010 * np.exp(-(a / .15) ** 4) * np.exp(-((fr - .05) / .07) ** 2)); return np.stack(np.broadcast_arrays(x, s * 1.0, z), -1), a, q, cav, fr
def mt_colour(h, w):
    """left half of the texture = upper side, right half = belly; returns colour and the two position maps"""
    C = np.zeros((h, w, 3)); w2 = w // 2; s, c = np.meshgrid((np.arange(w2) + .5) / w2 * 2 - 1, (np.arange(h) + .5) / h); dark, pale, grey = lin('#1d2740'), lin('#e9eef0'), lin('#6e7f92'); Pm = []; n = lambda f, sd: gsm(h, w2, f, sd) * 2 - 1
    P, a, q, _, _ = mt_sheet(s, c, False); X, Y = P[..., 0], P[..., 1]; rib = .5 + .5 * np.cos(180 * np.arctan2(Y, X + .9)); cu = dark * (1 + .35 * (rib * ss(a, .2, .6))[..., None]) * (1 + .30 * n(9, 11)[..., None] + .15 * n(26, 12)[..., None]); sh = np.exp(-(((X - .20) / .10) ** 2 + ((np.abs(Y) - .24 - .4 * (X - .2)) / .09) ** 2) ** 1.5); sh = (ss(sh + (.20 * n(9, 13) + .05 * n(30, 14)) * ss(sh, .05, .4), .30, .72) * .62)[..., None]; C[:, :w2] = cu * (1 - sh) + pale * sh; Pm.append(P)
    P, a, q, cav, fr = mt_sheet(s, c, True); X, Y = P[..., 0], P[..., 1]; e = np.maximum(ss(a, .16, .86) ** .9, .95 * ss(q, .66, .98) * ss(a, .10, .3))[..., None]; pale = lin('#b8c0be'); cd = pale * (1 - .88 * e) + lin('#46597a') * .88 * e      # a cool pale belly that darkens softly to its edges: near white it was a flat paper shape against bright water
    for i in range(5): gx = .205 - .058 * i; yy = np.abs(Y); k = (np.exp(-((X - gx - .9 * (yy - .13) ** 2 * 4 + .012) / .0095) ** 2) * ss(yy, .050, .075) * (1 - ss(yy, .185 - .012 * i, .210 - .012 * i)))[..., None]; lip = (np.exp(-((X - gx - .9 * (yy - .13) ** 2 * 4 - .010) / .012) ** 2) * ss(yy, .050, .085) * (1 - ss(yy, .180 - .012 * i, .205 - .012 * i)))[..., None]; cd = cd * (1 + .22 * lip); cd = cd * (1 - .8 * k) + lin('#39445a') * .8 * k      # the gills begin right behind the mouth; the flap before each slit stands up and catches light
    sm = np.clip(.05 * ss(even(X, Y, 3., 15) + .4 * even(X, Y, 9., 16), -.8, 1.6) * ss(a, .10, .5) + .35 * np.exp(-(fr / .05) ** 2) * ss(a, .13, .2), 0, .75)[..., None]; cd = cd * (1 - sm) + grey * .45 * sm; fk = (.20 * ss(even(X, Y, 24., 18) + .45 * even(X, Y, 5., 19), .75, 1.6) * (1 - ss(a, .60, .9)))[..., None]; cd = cd * (1 - fk) + lin('#5a6b80') * fk; k = (.95 * ss(cav, .05, 1.) ** 1.9)[..., None]; cd = cd * (1 - k) + (lin('#5b5f72') * (1 - k) + lin('#1d2333') * k) * k; b_ = (.30 * np.exp(-((fr - .068) / .012) ** 2) * (1 - ss(a, .10, .15)))[..., None]; cd = cd * (1 - b_) + pale * b_      # smoky edges, freckles, the dark of the open mouth
    r = np.random.default_rng(5)
    for _ in range(26): x, y = r.normal(-.12, .11), r.normal(0, .13); rr = r.uniform(.006, .020); k = ss(-(np.hypot((X - x) * 1.2, Y - y) / rr), -1.15, -.8)[..., None]; cd = cd * (1 - .8 * k) + lin('#46546c') * .8 * k
    C[:, w2:] = cd; Pm.append(P); return np.clip(C, 0, 1), Pm

# ---- mesh and file helpers
def grid(n, m, wrap): i = np.arange(n * m).reshape(n, m); f = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4); return np.vstack([f[:, [0, 1, 2]], f[:, [0, 2, 3]]])
def normals(V, F, weld=None):
    N = np.zeros_like(V); fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    for i in range(3): np.add.at(N, F[:, i], fn)
    if weld is not None: M = np.zeros((weld.max() + 1, 3)); np.add.at(M, weld, N); N = M[weld]
    return N / (np.linalg.norm(N, axis=1)[:, None] + 1e-12)
class Mesh:
    def __init__(s): s.V, s.F, s.U, s.C, s.k = [], [], [], [], 0
    def add(s, V, F, U, C): s.V.append(V); s.F.append(F + s.k); s.U.append(U); s.C.append(np.broadcast_to(C, (len(V), 4)) if np.ndim(C) < 2 else C); s.k += len(V)
    def done(s, length):
        V, F, U, C = np.vstack(s.V), np.vstack(s.F), np.vstack(s.U), np.vstack(s.C); V = np.stack([-V[:, 1], V[:, 2], -V[:, 0]], -1) * length      # x forward, y left, z up -> the game's frame
        ar = np.linalg.norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), axis=1); F = F[ar > 1e-9]; key = np.round(V / (length * 2e-5)).astype(np.int64); _, w = np.unique(key, axis=0, return_inverse=True); return V, F, U, C, normals(V, F, w.ravel())
def glb(path, name, V, F, U, C, N, extras, pics=()):
    """one mesh as a .glb; pics = [colour png, relief png] put inside (only the finest level carries them)"""
    B = [N.astype('<f4').tobytes(), V.astype('<f4').tobytes(), U.astype('<f4').tobytes(), np.round(np.clip(C, 0, 1) * 65535).astype('<u2').tobytes(), F.astype('<u4').tobytes()]; nb = len(B)
    for p in pics: b = open(p, 'rb').read(); B.append(b + b'\0' * (-len(b) % 4))
    mat = dict(name='skin', pbrMetallicRoughness=dict(metallicFactor=0, roughnessFactor=.5))
    if pics: mat['pbrMetallicRoughness']['baseColorTexture'] = dict(index=0)
    if len(pics) > 1: mat['normalTexture'] = dict(index=1)
    off = np.cumsum([0] + [len(b) for b in B]); n = len(V)
    acc = [dict(bufferView=0, componentType=5126, count=n, type='VEC3'), dict(bufferView=1, componentType=5126, count=n, type='VEC3', min=V.min(0).astype(float).tolist(), max=V.max(0).astype(float).tolist()), dict(bufferView=2, componentType=5126, count=n, type='VEC2'), dict(bufferView=3, componentType=5123, normalized=True, count=n, type='VEC4'), dict(bufferView=4, componentType=5125, count=int(F.size), type='SCALAR')]
    J = dict(asset=dict(version='2.0', generator='giants.py 0.1.5'), scene=0, scenes=[dict(nodes=[0], extras=extras)], nodes=[dict(mesh=0, name=name, extras=extras)], meshes=[dict(name=name, primitives=[dict(attributes=dict(NORMAL=0, POSITION=1, TEXCOORD_0=2, COLOR_0=3), indices=4, material=0)])], materials=[mat],
             accessors=acc, bufferViews=[dict(buffer=0, byteOffset=int(off[i]), byteLength=len(b), **(dict(target=34963 if i == 4 else 34962) if i < nb else {})) for i, b in enumerate(B)], buffers=[dict(byteLength=int(off[-1]))])
    if pics: J['images'] = [dict(name=os.path.basename(p)[:-4], mimeType='image/png', bufferView=nb + i) for i, p in enumerate(pics)]; J['textures'] = [dict(source=i) for i in range(len(pics))]
    j = json.dumps(J, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4); b = b''.join(B); b += b'\0' * (-len(b) % 4)
    open(path, 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(j) + len(b)) + struct.pack('<II', len(j), 0x4E4F534A) + j + struct.pack('<II', len(b), 0x004E4942) + b)
def tangent_normal(P, Pb, wrapv, flip=1.):
    """relief of the fine chart P over the smooth chart Pb as a tangent-space map (OpenGL y up, v down the picture as glTF)"""
    d = lambda Q, ax: (np.roll(Q, -1, ax) - np.roll(Q, 1, ax)) if ax == 0 and wrapv else np.gradient(Q, axis=ax); f = lambda Q: (d(Q, 1), d(Q, 0)); (tu, tv), (bu, bv) = f(P), f(Pb); u = lambda x: x / (np.linalg.norm(x, axis=-1, keepdims=True) + 1e-12)
    n, nb = u(np.cross(tu, tv)) * flip, u(np.cross(bu, bv)) * flip; T = u(bu - nb * (bu * nb).sum(-1, keepdims=True)); Bt = u(np.cross(nb, T)); Bt = Bt * np.sign((Bt * -bv).sum(-1, keepdims=True) + 1e-12); return np.stack([(n * T).sum(-1), (n * Bt).sum(-1), np.maximum((n * nb).sum(-1), .2)], -1)
def png(path, a, srgb):
    from PIL import Image
    a = np.where(a <= .0031308, a * 12.92, 1.055 * np.maximum(a, 1e-9) ** (1 / 2.4) - .055) if srgb else a; Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(path)
def hull(P, n=36):
    """closed hull of P, thinned to the points furthest out along n even directions"""
    i = np.arange(n) + .5; f = np.arccos(1 - 2 * i / n); g = np.pi * (1 + 5 ** .5) * i; D = np.stack([np.cos(g) * np.sin(f), np.sin(g) * np.sin(f), np.cos(f)], -1); c = P.mean(0); q = P[np.unique(((P - c) @ D.T).argmax(0))]; return np.round(q[ConvexHull(q).vertices], 3).tolist()

def humpback(out, sp):
    H, W = 1024, 2048; HB = 820; C = np.zeros((H, W, 3)); N = np.zeros((H, W, 3)); N[..., 2] = 1; cb, P = hb_colour(HB, W); C[:HB] = cb; t, a = np.meshgrid((np.arange(W) + .5) / W, (np.arange(HB) + .5) / HB * 2 * np.pi); Pb = hb_body(t, a, False)[0]; N[:HB] = tangent_normal(P, Pb, True, -1.)
    s, an = np.meshgrid((np.arange(W) + .5) / W, (np.arange(H - HB) + .5) / (H - HB) * 2 * np.pi); n2 = gsm(H - HB, W, 12, 7)[..., None]; n3 = gsm(H - HB, W, 7, 8) * 2 - 1; und = (ss(-np.sin(an), .0, .3) * ss(s + .06 * n3, .10, .34) * (1 - .8 * ss(.5 - .5 * np.cos(an) + .08 * n3, .74, .96)))[..., None];      # the pale underside starts away from the tail stock and stops before the back edge
    C[HB:] = (lin('#26374f') * .7 + lin('#4a6482') * .3) * (1 - und) * (.85 + .3 * n2) + lin('#dfe6e6') * .85 * und * (.8 + .3 * n2)
    os.makedirs(out, exist_ok=True); png(out + '/albedo.png', C, True); png(out + '/normal.png', N * .5 + .5, False); L = sp['length']; lods = []; vb = lambda v: (HB + v * (H - HB)) / H
    for l, (n, m, bn, bm) in enumerate(sp['lod']):
        M = Mesh(); t = np.linspace(0, 1, n); t = t - .035 * np.sin(2 * np.pi * t); a = np.linspace(0, 2 * np.pi, m + 1); T_, A_ = np.meshgrid(t, a, indexing='ij'); P = hb_body(T_, A_, False)[0]; M.add(P.reshape(-1, 3), grid(n, m + 1, False), np.stack([T_, A_ / (2 * np.pi) * HB / H], -1).reshape(-1, 2), A([0, 0, 0, 1.]))
        for k, ch in (('pec', 0), ('fluke', 1)):
            for sd in (-1, 1):
                s = np.linspace(0, 1, bn) ** .9; an = np.linspace(0, 2 * np.pi, bm * 2 + 1); S_, N_ = np.meshgrid(s, an, indexing='ij'); P = blade(S_, N_, sd, **BLADES[k]); f = grid(bn, bm * 2 + 1, False); c = np.zeros((P.size // 3, 4)); c[:, 3] = 1; c[:, ch] = S_.ravel(); M.add(P.reshape(-1, 3), f if sd > 0 else f[:, ::-1], np.stack([.02 + .96 * S_, vb(.02 + .96 * N_ / (2 * np.pi))], -1).reshape(-1, 2), c)
        lods.append(M.done(L))
    V0, C0 = lods[0][0], lods[0][3]
    hs = []; u = V0[:, 2] / L + .5; b = (C0[:, 0] < .02) & (C0[:, 1] < .02)      # collision: hulls that ride the swim wave, one per stretch of body, one per fin
    for lo, hi in ((0, .14), (.14, .30), (.30, .48), (.48, .64), (.64, .78), (.78, .90), (.90, 1.)): q = V0[b & (u >= lo - .01) & (u <= hi + .01)]; hs.append({"u": round((lo + hi) / 2, 3), "part": "body", "points": hull(q)})
    for sd in (-1, 1):
        side = np.sign(V0[:, 0]) == sd; q = V0[(C0[:, 0] > .02) & side]; hs.append({"u": .30, "part": "pec", "side": sd, "pivot": [round(float(q[np.abs(q[:, 0]).argmin(), 0]), 3), round(float(q[np.abs(q[:, 0]).argmax(), 1]), 3)], "points": hull(q)})
        for lo, hi in ((.02, .5), (.5, 1.)): q = V0[(C0[:, 1] >= max(lo - .04, .01)) & (C0[:, 1] <= hi + .04) & side]; hs.append({"u": round(float(q[:, 2].mean() / L + .5), 3), "part": "fluke", "side": sd, "out": round((lo + hi) / 2, 2), "points": hull(q)})
    return save(out, 'humpback', sp, lods, hs, ['albedo.png', 'normal.png'])

def dolphin(out, sp):
    H, W = 128, 256; os.makedirs(out, exist_ok=True); sa = np.sin((np.arange(H) + .5) / H * 2 * np.pi)[:, None, None]; C = np.broadcast_to(lin('#3d4a59') * ss(sa, -.45, .3) + lin('#c9d2d6') * (1 - ss(sa, -.45, .3)), (H, W, 3)).copy(); png(out + '/albedo.png', C, True); L = sp['length']; lods = []
    for l, (n, m, bn, bm) in enumerate(sp['lod']):
        M = Mesh(); t = np.linspace(0, 1, n) ** 1.15; a = np.linspace(0, 2 * np.pi, m + 1); T_, A_ = np.meshgrid(t, a, indexing='ij'); M.add(dl_body(T_, A_).reshape(-1, 3), grid(n, m + 1, False), np.stack([T_, A_ / (2 * np.pi)], -1).reshape(-1, 2), A([0, 0, 0, 1.]))
        for k, ch in (('pec', 0), ('fluke', 1), ('back', None)):
            for sd in ((-1, 1) if k != 'back' else (1,)):
                s = np.linspace(0, 1, bn) ** .9; an = np.linspace(0, 2 * np.pi, bm * 2 + 1); S_, N_ = np.meshgrid(s, an, indexing='ij'); P = blade(S_, N_, sd, **DBLADES[k]); f = grid(bn, bm * 2 + 1, False); c = np.zeros((P.size // 3, 4)); c[:, 3] = 1
                if k == 'back': P = P[..., [0, 2, 1]]; f = f[:, ::-1]      # the same blade, upright
                else: c[:, ch] = S_.ravel()
                M.add(P.reshape(-1, 3), f if sd > 0 else f[:, ::-1], np.stack([.02 + .96 * S_, .1 + .3 * S_], -1).reshape(-1, 2), c)
        lods.append(M.done(L))
    V0, C0 = lods[0][0], lods[0][3]; hs = []; u = V0[:, 2] / L + .5; b = (C0[:, 0] < .02) & (C0[:, 1] < .02) & (V0[:, 1] < .09 * L)
    for lo, hi in ((0, .12), (.12, .30), (.30, .50), (.50, .70), (.70, .86), (.86, 1.)): q = V0[b & (u >= lo - .01) & (u <= hi + .01)]; hs.append({"u": round((lo + hi) / 2, 3), "part": "body", "points": hull(q)})
    return save(out, 'dolphin', sp, lods, hs, ['albedo.png'])

def manta(out, sp):
    H, W = 1024, 2048; C, (Pu, Pd) = mt_colour(H, W); os.makedirs(out, exist_ok=True); L = sp['length']; hw = sp['span'] / 2 / L; C[-24:, :] = lin('#1d2740') * .9 + (lin('#aeaea2') * .85 - lin('#1d2740') * .9) * np.linspace(0, 1, W)[None, :, None]; png(out + '/albedo.png', C, True); lods = []; ylast = (H - 12) / H; cm = 1 - 30 / H
    for l, (n, m, bn, bm) in enumerate(sp['lod']):
        M = Mesh(); s = np.linspace(-1, 1, n); s = np.sign(s) * np.abs(s) ** .9; c = np.linspace(0, 1, m); S_, K_ = np.meshgrid(s, c, indexing='ij')
        for low in (False, True): P, aa = mt_sheet(S_, K_, low)[:2]; P = P * A([1, hw, 1]); f = grid(n, m, False); cc = np.stack([aa, 0 * aa, 0 * aa + 1, 0 * aa + 1], -1).reshape(-1, 4); M.add(P.reshape(-1, 3), f if not low else f[:, ::-1], np.stack([(S_ * .496 + .5) * .5 + (.5 if low else 0), np.clip(K_, .002, 1) * cm], -1).reshape(-1, 2), cc)
        def tube(P, R, k, flat=1.):
            T_ = np.gradient(P, axis=0); T_ /= np.linalg.norm(T_, axis=1)[:, None]; u = np.cross(T_, [0, 0, 1.]); u /= np.linalg.norm(u, axis=1)[:, None]; v = np.cross(u, T_); an = np.linspace(0, 2 * np.pi, k + 1); V = P[:, None] + u[:, None] * (np.cos(an)[None] * R[:, None])[..., None] + v[:, None] * (np.sin(an)[None] * R[:, None] * flat)[..., None]; return V.reshape(-1, 3), grid(len(P), k + 1, False)
        for sg in (-1, 1):      # horns: rolled paddles that grow out of the head, dark outside, pale inside at the root (colour strip at the foot of the texture)
            k = max(bm, 6); t = np.linspace(0, 1, bn) ** .9; P = np.stack([.275 + .260 * t - .03 * t ** 2, sg * (.158 + .024 * np.sin(t * 2.6) - .045 * t ** 2), .012 - .062 * np.sin(t * 1.9)], -1); V, f = tube(P, (.040 * (1 - .30 * t) + .012 * np.exp(-(t / .2) ** 2)) * np.sqrt(np.clip(1.004 - t ** 7, 0, 1)) * np.sqrt(np.clip(.02 + t / .16, 0, 1)), k, .42)      # (its root closes inside the head: an open end showed as a cut)
            an = np.tile(np.linspace(0, 2 * np.pi, k + 1), bn); pl = ss(-np.sin(an) - .45 * np.cos(an) * sg, -.75, .55) * (1 - .6 * ss(np.repeat(t, k + 1), .45, 1.)); M.add(V, f, np.stack([.03 + .94 * pl, np.full(len(V), ylast)], -1), A([0, 0, 0, 1.]))
        t = np.linspace(0, 1, bn * 2) ** 1.3; V, f = tube(np.stack([-.20 - 1.08 * t, .06 * np.sin(3 * t) * t, .016 + .05 * np.sin(2.4 * t) * t], -1), .0165 * np.sqrt(np.clip(t / .13, 0, 1)) * (1 - .55 * ss(t, .12, .30)) * (1 - .86 * ss(t, .3, 1.)) + .0008, max(bm // 2, 3));      # the tail rises out of the back as a ridge
        M.add(V, f, np.tile([.03, ylast], (len(V), 1)), A([0, 0, 0, 1.]))
        for sg in (-1, 1):      # the small fins at the root of the tail
            n1, n2 = max(bn // 2, 3), max(bm, 4) | 1; p, w = np.linspace(0, 1, n1), np.linspace(-1, 1, n2); o_, a_ = A([-.85, sg * .52, 0]), A([.52, sg * .85, 0]); Q = A([-.440, sg * .036, .004]) + o_ * (.088 * p)[:, None, None] + a_ * ((.030 * np.sqrt(np.clip(1 - p ** 4, 0, 1)) * (1 - .3 * p))[:, None] * w)[..., None]
            h = .0045 * np.sqrt(np.clip(1 - w ** 2, 0, 1)) * np.sqrt(np.clip(1 - p ** 6, 0, 1))[:, None]; f = grid(n1, n2, False); up = np.cross(o_, a_)[2] > 0
            for q in (1, -1): V = Q.copy(); V[..., 2] += q * h; M.add(V.reshape(-1, 3), f if (q > 0) == up else f[:, ::-1], np.tile([.03 if q > 0 else .45, ylast], (n1 * n2, 1)), A([0, 0, 0, 1.]))
        lods.append(M.done(L))
    V0, C0 = lods[0][0], lods[0][3]
    hs = []; ax = V0[:, 0] / (sp['span'] / 2); w = C0[:, 2] > .5
    for lo, hi in ((-1, -.86), (-.86, -.72), (-.72, -.46), (-.46, -.2), (-.2, .2), (.2, .46), (.46, .72), (.72, .86), (.86, 1.)): q = V0[w & (ax >= lo - .01) & (ax <= hi + .01)]; hs.append({"u": round(float(q[:, 2].mean() / L + .5), 3), "ax": round((lo + hi) / 2, 3), "part": "wing", "points": hull(q, 64)})
    return save(out, 'manta', sp, lods, hs, ['albedo.png'])

def save(out, name, sp, lods, hs, pics):
    """the three .glb files: the finest carries the pictures and the collision hulls (extras alien_ocean.hulls)"""
    for l, (V, F, U, C, N) in enumerate(lods):
        x = {"giant": name, "length_m": sp['length'], "span_m": sp.get('span', 0)}
        if not l: x['hulls'] = hs
        glb('%s/giant%s.glb' % (out, '_LOD%d' % l if l else ''), '%s_LOD%d' % (name, l), V, F, U, C, N, {"alien_ocean": x}, [os.path.join(out, p) for p in pics] if not l else ())
    for p in pics: os.remove(os.path.join(out, p))      # they are inside the .glb now
    print(name, 'triangles', [len(m[1]) for m in lods], 'hulls', len(hs), 'hull points', sum(len(h['points']) for h in hs))

if __name__ == '__main__':
    out = sys.argv[1]
    for n, fn in (('humpback', humpback), ('dolphin', dolphin), ('manta', manta)):
        if len(sys.argv) < 3 or n in sys.argv[2:]: fn(os.path.join(out, n), SPECIES[n])
