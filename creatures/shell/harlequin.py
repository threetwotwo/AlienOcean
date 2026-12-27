#!/usr/bin/env python3
"""harlequin.py 0.1.0: the harlequin shrimp, Hymenocera picta, on creatures/shell/kit.py.
usage: harlequin.py OUT [--seed N] [--draft]  -> OUT/{body,body_LOD1,body_LOD2}.glb, rig.json
Outline, stations of the back and tail and the places of the spots were read off side photographs (iNaturalist, CC BY: 44194805 Dan Schofield, 481023626 Thomas Irvine) and off one from
above (348227276 portioid); claws and front from 741800222, 776265963 Gregor Bailar. ESTIMATES (no scan of one was found): thickness of plates, depth of the hidden under side, limb lengths.
"""
import argparse, json, os
import numpy as np
from kit import A, Surface, build, cells, curve, glb, grown_spots, hull, leaf, lerp, lin, maze, mix, noise, open_sky, paint_all, png, sheet, solids, ss, to_game, tube, unit, _fn
from scipy.interpolate import CubicSpline, PchipInterpolator

SIZE = .028                     # m: the back shell of one that measures 9 cm from claw to tail; about 1.8 times a living one, so that a swimmer can see it (our choice)
rng = None
L = lambda p: A(p) * [1, 1, 1]
def side(p, sd): return A(p, float) * [1, sd, 1]

# ---- the back: stations of (top, middle, hem) in the plane of the body and half the width, read off the photographs
class Back:
    def __init__(s, T, C, B, w, dome=2.25):
        k = np.arange(len(T)); g = lambda q: CubicSpline(k, A(q, float), axis=0); s.T, s.C, s.B, s.w, s.n, s.dome = g(T), g(C), g(B), PchipInterpolator(k, w), len(T) - 1, dome
    def at(s, x, b, grow=1., drop=1., flare=0.):
        """x = station, b = -1 (left hem) .. 0 (top) .. 1 (right hem): a dome over the middle, then straight down to the hem"""
        x = np.clip(x, -.3, s.n + .3); T, C, B, w = s.T(x), s.C(x), s.B(x), s.w(x) * grow; T = C + (T - C) * np.asarray(grow)[..., None]; a = np.clip(np.abs(b) / .56, 0, 1) * np.pi / 2; q = np.clip((np.abs(b) - .56) / .44, 0, 1); e = 2 / s.dome
        up, out = np.cos(a) ** e, np.sin(a) ** e; low = C + (B - C) * (q * drop)[..., None]; P = np.where((q > 0)[..., None], low, C + (T - C) * up[..., None]); y = w * np.where(q > 0, 1 + flare * np.sin(q * np.pi * .62) - .10 * q ** 2, out); return np.stack([P[..., 0], -np.sign(b) * y, P[..., 1]], -1)
SHELL = Back(T=[(-.12, 2.03), (.20, 2.10), (.50, 2.17), (.76, 2.13), (.98, 2.02)], C=[(-.08, 1.48), (.24, 1.53), (.56, 1.60), (.82, 1.66), (1.02, 1.74)], B=[(.02, 1.02), (.30, .96), (.60, .99), (.86, 1.14), (1.03, 1.46)], w=[.435, .47, .455, .345, .19])
TAIL = Back(T=[(.10, 1.98), (-.20, 2.05), (-.58, 2.19), (-.98, 2.25), (-1.32, 2.08), (-1.56, 1.82), (-1.71, 1.54)], C=[(.08, 1.46), (-.14, 1.49), (-.46, 1.62), (-.84, 1.72), (-1.11, 1.68), (-1.33, 1.56), (-1.48, 1.40)],
            B=[(.04, 1.04), (-.20, .92), (-.62, .85), (-1.02, 1.02), (-1.25, 1.20), (-1.38, 1.33), (-1.49, 1.34)], w=[.40, .445, .475, .44, .345, .255, .20])
#        first and last station, size against its neighbours, how far the flap drops, how much it widens downward, its waves
RINGS = [(-.12, 1.10, .955, .80, .0, 0.), (.88, 2.12, 1.045, 1.06, .62, .02), (1.94, 3.10, 1.0, 1.10, .50, .02), (2.96, 4.10, .985, 1.10, .45, .025), (3.97, 5.08, .97, 1.05, .30, .02), (4.95, 6.10, .95, .85, .10, .03)]
def ring(i):
    a, b_, grow, drop, fan, wave = RINGS[i]
    def mid(u, b):
        q = np.clip((np.abs(b) - .5) / .5, 0, 1); m = (a + b_) / 2; x = m + (lerp(a, b_, u) - m) * (1 + fan * q); lobe = 1 - .34 * (1 - np.sqrt(np.clip(1 - np.abs(2 * u - 1) ** 4.5, 0, 1))) * q; k = np.sign(b) * .7 + i * 2.1; lobe = lobe + wave * np.sin(u * 8 + k) * q ** 2
        P = TAIL.at(x, b, grow * (1 + .035 * (u - .3)), drop * lobe, .10 if i < 4 else .02); P[..., 1] += np.sign(P[..., 1]) * .050 * np.sin(u * 7 + k) * q ** 2; return P      # hem: a loose, waved cloth
    return mid
def carapace(u, b):
    x = u * 4.; q = np.clip((np.abs(b) - .56) / .44, 0, 1); keel = np.exp(-(b / .045) ** 2) * ss(u, .15, .75) * .055; P = SHELL.at(x, b, 1.02 + .02 * np.exp(-(u / .06) ** 2), 1 - .10 * np.abs(2 * u - 1) ** 3 * q, .05); P[..., 2] += keel; lip = np.exp(-((u - 1) / .05) ** 2); P[..., 1] *= 1 + .05 * lip; return P

# ---- the coat
IVORY, WARM, PEACH, HALO, BLUE, INK, VIOLET, MAUVE, ROSE = (lin(h) for h in ('#e4dfe0', '#e8d4c4', '#dd9c8a', '#e6c06e', '#1c40a2', '#0c1658', '#2c237c', '#6f6db4', '#d3b7c4'))
COOL = lin('#b9c6e6')
NET, FLESH, PLUM = lin('#a8583a'), lin('#c98f80'), lin('#4a2348')
def coat(P, seeds, gap, seed, glow=.20):
    """ivory; peach where no spot is near; a pale yellow line, a rim of blue, sharp outside, melting inward to a violet heart"""
    f, R, who = grown_spots(P, seeds, gap, .045, 2.3, seed); own = np.random.default_rng(seed + 90).random((len(seeds), 3))[who]; n = noise(P * 7, seed + 20); fine = noise(P * 38, seed + 21); f = f + .0012 * fine; k = np.clip(f / (R * .75), 0, 1)
    C = mix(IVORY, WARM, .7 * ss(noise(P * 2.1, seed + 23), -.4, .7)); C = mix(C, PEACH, .60 * ss(-f, .040, .105) * (.75 + .25 * n)); C = mix(C, MAUVE, .16 * ss(-f, .085, .16)); ed = .5 + .5 * noise(P * 3.3, seed + 25); C = mix(C, HALO, (.35 + .55 * ed) * np.exp(-((f + .010 + .006 * ed) / (.007 + .009 * ed)) ** 2))
    C = mix(C, IVORY, .5 * np.exp(-((f + .045) / .018) ** 2))      # a clean white border between the yellow line and the peach
    C = C * (1 - .05 * ss(fine, .2, .9) * (f < 0))[..., None]
    # the spot in four layers, each melting into the next: ink line, blue rim, violet, and a heart that is deep on the back and glows rose on the claws
    r = np.maximum(f, 0) / np.maximum(R, .05); wob = .16 * n + .30 * (own[..., 0] - .5); dark = mix(BLUE, VIOLET, .75 * ss(r + wob, .15, .70)); pearl = mix(BLUE, MAUVE, ss(r + wob, .08, .34)); pearl = mix(pearl, ROSE, ss(r + wob, .26, .60)); pearl = mix(pearl, IVORY, (.45 + .4 * own[..., 1]) * ss(r + wob, .45, .95)); S = mix(dark, pearl, glow); S = mix(S, INK, (.55 + .4 * ed) * np.exp(-((f - .006) / (.008 + .010 * ed)) ** 2)); S = mix(S, INK, .30 * ss(noise(P * 5.5, seed + 27), -.1, .8) * (1 - glow) * ss(r, .1, .4)); S = S * (1 + .03 * fine[..., None])
    C = mix(C, S, ss(f, -.0035, .0035)); return C, -.0030 * ss(f, -.02, .01) + .0006 * fine * (f < 0) + .0010 * n, f
def _flat(P, q): return P[..., 0] * q + P[..., 1] * q * .7, P[..., 2] * q + P[..., 1] * q * .7

def body_seeds():
    J = lambda s=.018: rng.normal(0, s); out = []
    def on(fn, u, b, r, ax=(1, 0, 0), st=1., both=True):
        for sd in ((-1, 1) if both else (1,)): p = fn(A(np.clip(u + J(.03), 0, 1)), A(b * sd + J(.012))); out.append((p, 1.16 * r * (1 + J(.05)), A(ax, float) * [1, -sd, 1], st))
    c = carapace; on(c, .22, .17, .165, (1, .9, .1), 1.75); on(c, .28, .63, .215, (.3, .1, 1), 1.35); on(c, .66, .33, .150, (.3, .4, -1), 1.35); on(c, .97, .50, .13, (.3, 0, -1), 1.7); on(c, .93, 0, .10, (0, 1, 0), 1.6, False); on(c, .66, .86, .085)
    r = [ring(i) for i in range(6)]; on(r[0], .62, 0, .22, (0, 1, 0), 1.75, False); on(r[1], .42, .36, .190, (-1, .75, .3), 1.55); on(r[1], .42, .76, .185, (1, 0, .5), 1.55); on(r[2], .30, 0, .165, (0, 1, 0), 1.45, False); on(r[2], .56, .36, .165, (-1, .2, .1), 1.3); on(r[2], .80, .74, .150, (.2, 0, 1), 1.75); on(r[2], .22, .80, .08)
    on(r[1], .85, .56, .082); on(r[3], .30, .66, .085); on(c, .46, .50, .072); on(r[3], .42, 0, .125, (-1, 0, .2), 1.35, False); on(r[3], .72, .42, .125, (-1, 0, -.6), 1.4); on(r[4], .35, .80, .10); on(r[4], .55, .22, .105, (0, 1, 0), 1.3); on(r[5], .45, 0, .13, (0, 1, 0), 1.7, False); on(r[5], .55, .55, .08); return out
def painter(kind, **o):
    def body(P, u, v):
        C, h, f = coat(P, o['seeds'], .070, o['seed']); inner = v > .5; C = np.where(inner[..., None], mix(C, lin('#d9b6a4'), .6) * .62, C); b = np.where(inner, 3 - 4 * v, 4 * v - 1)
        out_ = (f < -.02) * ~inner; C = mix(C, PEACH, .26 * ss(np.abs(b), .75, .25) * out_ * ss(f, -.03, -.08)); C = mix(C, COOL, .50 * ss(np.abs(b), .62, 1.) * out_); rim = np.exp(-((1 - np.abs(b)) / .05) ** 2); C = mix(C, IVORY, .8 * rim * (f < 0)); lip = np.exp(-(np.minimum(u, 1 - u) / .035) ** 2) * (~inner); C = mix(C, HALO, .30 * lip * (f < 0)); thr = noise(np.stack([u * 13, b * 1.6, 0 * u], -1), 73); C = mix(C, mix(PEACH, MAUVE, .35), .22 * ss(thr, .1, .7) * ss(np.abs(b), .35, .8) * (f < -.02) * ~inner); lap = o.get('lap', (-1., 2.)); lines = o.get('lines', 0.); under = np.where(u > lap[0], np.exp(-(u - lap[0]) / .050), 1.) + np.where(u < lap[1], np.exp(-(lap[1] - u) / .050), 1.); C = np.where(inner[..., None], C, C * mix(np.ones(3), A([.42, .30, .34]), np.clip(under, 0, 1) * .8)); C = mix(C, IVORY * 1.08, .55 * np.exp(-((1 - u) / .028) ** 2) * ~inner * (o.get('i', 9) > 0)); h = h + lines * .0010 * np.sin(u * 30 + 2 * noise(P * 5, 3)) * ss(np.abs(u - .75), .25, .1); return C, h * ~inner
    def claw(P, u, v):
        inner = v > .5; C, h, f = coat(o['flat'](u, np.where(inner, 3 - 4 * v, 4 * v - 1)) if 'flat' in o else P, o['seeds'], .070, o['seed'], .42); C = np.where(inner[..., None], mix(C, IVORY, .35) * .86, C); b = np.where(inner, 3 - 4 * v, 4 * v - 1); C = mix(C, PEACH, .34 * ss(noise(P * 3.1, 61), 0, .8) * (f < -.02) * ~inner)
        thr = noise(np.stack([u * 2.2, b * 19, 0 * u], -1), 71); C = mix(C, mix(PEACH, MAUVE, .35), .20 * ss(thr, .15, .7) * ss(u, .1, .3) * (f < -.02) * ~inner); h = h + .0012 * thr * ~inner
        ro = np.maximum(np.abs(b), np.abs(2 * u - 1)); C = mix(C, PEACH, .24 * ss(ro, .75, .3) * (f < -.02) * ~inner); C = mix(C, COOL, .45 * ss(ro, .72, .98) * (f < -.02) * ~inner)
        w = ss(u, .20, .06); net = cells(u * 13, b * 7); C = mix(C, mix(IVORY, NET, .35 * ss(net, .3, .7)), .8 * w); rim = np.exp(-((1 - np.abs(b)) / .045) ** 2); C = mix(C, IVORY, .75 * rim * (f < 0)); return C, h + .004 * w * net
    def petal(P, u, v):      # the small claws and mouth palps: pale, tan cells in a white net, a ringed eye mark on the outer face
        v = v + o.get('turn', 0.); x, y = _flat(P, 11 * o.get('q', 1.)); net = cells(x, y); d = np.hypot((u - .5) * 1.0, (np.mod(v, .5) - .25) * 2.2); mark = np.exp(-((d - .22) / .07) ** 2); m = o.get('mark', .6); C = mix(IVORY, PEACH, np.clip(.30 * ss(net, .15, .6) + .50 * mark * m, 0, 1)); C = mix(C, NET, np.clip(.6 * o.get('net', .3) * ss(net, .10, .7) * (.45 + .35 * np.exp(-(d / .30) ** 2)) +   .10 * mark * m, 0, 1)); rm = np.minimum(np.abs(np.mod(v, .5) - 0), np.abs(.5 - np.mod(v, .5))) * 4; C = mix(C, mix(IVORY, lin('#ffffff'), .5), .8 * ss(rm, .45, .10)); return C, 0 * net
    def lace(P, u, v):       # feeler scales, keel, flaps: winding brown lines on clear skin
        n = maze(np.where(v > .5, 1 - v, v) * 4 * o['across'], u * o['along'] + (v > .5) * 7); b = np.where(v > .5, 3 - 4 * v, 4 * v - 1); k = (o['fade'](u) if 'fade' in o else 1.) * (1 - .75 * ss(np.abs(b), .55, .98)); C = mix(lin('#ead9c6'), NET * .8, np.clip(.56 * ss(n, .25, .75) * k, 0, 1)); C = mix(C, lin(o.get('tip', '#e4f1f2')), 1 - k); return C, .0016 * n * k
    def bands(P, u, v):      # legs: blue and white by turns along the whole leg
        a, b = o['span']; x = lerp(a, b, u) + .006 * noise(P * 16, 9); d = np.min(np.stack([np.maximum(p - x, x - q) for p, q in BANDS]), 0); C = mix(IVORY, lin('#dfe6f0'), .4 * ss(noise(P * 9, 4), -.2, .8)); C = mix(C, HALO, .35 * np.exp(-((d - .012) / .010) ** 2)); S = mix(BLUE, INK, .45 + .4 * ss(-d, .0, .05)); S = mix(S, VIOLET, .35 * o.get('root', 0.) * (1 - u)); return mix(C, S, ss(-d, -.004, .004)), .002 * noise(P * 40, 8)
    def flesh(P, u, v): n = noise(P * 12, 31); C = mix(PLUM, FLESH, np.clip(.22 + .3 * n + .35 * ss(u, .55, .95), 0, 1)); m = maze(P[..., 1] * 17, P[..., 2] * 17); C = mix(C, mix(lin('#e9cdb6'), NET * .7, .62 * ss(m, .25, .75)), ss(u, .22, .13)); return C, .006 * np.sin(u * 150) * ss(u, .02, .1) * ss(.6, u, .5)
    def eye(P, u, v):       # a pale ball on a stalk; the pupil sits where it looks, ahead and out, with a gold ring and a glint
        q = unit((P - side([.925, .57, 2.19], o['sd'])) * [1, o['sd'], 1]); g = q @ unit(A([.84, .54, .08])); C = mix(IVORY, PEACH, .22 * ss(cells(v * 6, u * 6), .3, .7)); ball = ss(u, .70, .73); band = .5 + .5 * np.cos(np.arccos(np.clip(g, -1, 1)) * 26)
        W_ = mix(lin('#aeb4e6'), lin('#e2e9fa'), .75 + .25 * band); W_ = mix(W_, lin('#2b3c9c'), .8 * ss(u, .765, .735)); W_ = mix(W_, lin('#33489f'), .8 * ss(g, .30, .36)); W_ = mix(W_, lin('#e0a83c'), ss(g, .37, .43)); W_ = mix(W_, lin('#0d0a20'), ss(g, .52, .56))
        W_ = mix(W_, lin('#ffffff'), ss(q @ unit(A([.76, .46, .46])), .955, .97)); W_ = mix(W_, lin('#8fb4ff'), .55 * ss(q @ unit(A([.84, .50, -.24])), .968, .985)); return mix(C, W_, ball), .001 * noise(P * 30, 3) * (1 - ball)
    def plain(P, u, v): C = mix(o['c0'], o['c1'], ss(u, *o.get('at', (.3, 1.)))); return C * (1 + .06 * noise(P * 25, 3))[..., None], .003 * np.sin(v * 2 * np.pi * o.get('rib', 0)) + .002 * noise(P * 25, 6)
    def fan(P, u, v): n = noise(P * 9, 12); C = mix(IVORY, PEACH, .35 * ss(u, .25, .6) * ss(u, .85, .6)); C = mix(C, HALO, .5 * np.exp(-((u - .70 - .03 * n) / .03) ** 2)); d = u - .74 - .03 * n; C = mix(C, mix(BLUE, MAUVE, ss(d, .05, .16)), ss(d, -.01, .01) * (1 - ss(u, .93, .955))); return C, .005 * np.sin(v * 2 * np.pi * 9) * ss(u, .1, .3)
    return locals()[kind]
BANDS = [(-.1, .22), (.34, .50), (.655, .775), (.825, .97)]

SOLIDS = {'thorax': ['thorax'], 'a2': ['a1', 'a2'], 'a4': ['a3', 'a4'], 'a6': ['a5', 'a6', 'tail'], 'clawc_l': ['clawc_l', 'clawd_l'], 'clawc_r': ['clawc_r', 'clawd_r']}

def make(seed):
    global rng
    rng = np.random.default_rng(seed); S = []; B = {}; bone = lambda n, par, p: B.__setitem__(n, (par, tuple(np.round(A(p, float), 5))))
    bone('root', None, (0, 0, 0)); bone('thorax', 'root', (.25, 0, 1.45)); seeds = body_seeds(); add = lambda *a, **k: S.append(Surface(*a, **k))
    # the soft body under the shell, one skin from mouth to tail: seen dark between the plates
    for i in range(6): p = TAIL.C(i); bone('a%d' % (i + 1), 'a%d' % i if i else 'thorax', (p[0], 0, p[1]))
    p = TAIL.C(6); bone('tail', 'a6', (p[0], 0, p[1])); core = [(1.05, 0, 2.24), (1.06, 0, 1.98), (.94, 0, 1.70), (.5, 0, 1.46), (.1, 0, 1.44)] + [(TAIL.C(i)[0], 0, TAIL.C(i)[1] + .02) for i in range(1, 7)] + [(-1.55, 0, 1.36)]; cc = curve(core); rad = _fn(A([(0, .10), (.03, .125), (.06, .14), (.10, .17), (.15, .24), (.22, .34), (.35, .36), (.45, .37), (.6, .37), (.75, .32), (.88, .20), (1, .10)])); names = ['thorax'] + ['a%d' % i for i in range(1, 7)] + ['tail']
    knots = A([np.argmin(np.linalg.norm(cc(np.linspace(0, 1, 400)) - A(B[n][1]), axis=1)) / 399. if n != 'thorax' else 0. for n in names])
    def soft(u, v):
        i = np.clip(np.searchsorted(knots, u, 'right') - 1, 0, len(names) - 1); w = []      # each joint bends over a short stretch
        W = np.zeros(u.shape + (len(names),)); np.put_along_axis(W, i[..., None], 1., -1)
        for j in range(1, len(names)): k = ss(u, knots[j] - .03, knots[j] + .03); near = np.abs(u - knots[j]) < .03; W[near] = 0; W[near, j] = k[near]; W[near, j - 1] = 1 - k[near]
        return [(n, W[..., j]) for j, n in enumerate(names)][:0] or _top4(W, names)
    add('core', tube(cc, lambda t: rad(t) * 1.06, lambda t: rad(t) * lerp(.78, 1., ss(t, .05, .2)), (0, 1, 0), 2.1, (.03, .08)), 40, 24, 'thorax', painter('flesh'), dens=.9); S[-1].soft = (cc, knots, names)
    add('carapace', sheet(carapace, lambda u, b: .020 - .006 * np.abs(b), 14, 14, away=(.5, 0, 1.6)), 22, 60, 'thorax', painter('body', seeds=seeds, seed=seed), thin=lambda u, v, P: .12 + .3 * ss(np.abs(np.where(v > .5, 3 - 4 * v, 4 * v - 1)), .7, 1.), dens=1.25, inner=.15)
    for i in range(6): add('ring%d' % (i + 1), sheet(ring(i), lambda u, b: .030 - .006 * np.abs(b), 14, 8, away=(TAIL.C(i + .5)[0], 0, TAIL.C(i + .5)[1])), 25 if i < 4 else 10, (34, 36, 36, 34, 30, 26)[i], 'a%d' % (i + 1), painter('body', seeds=seeds, seed=seed, lines=1., i=i, lap=((RINGS[i - 1][1] - RINGS[i][0]) / (RINGS[i][1] - RINGS[i][0]) if i > 1 else -1. if i else .10, .82 if i == 0 else 2.)), thin=lambda u, v, P: .10 + .55 * ss(np.abs(np.where(v > .5, 3 - 4 * v, 4 * v - 1)), .60, .95), dens=1.2, inner=.18)
    # keel over the brow
    top = curve([(.55, 0, 2.20), (.76, 0, 2.27), (.93, 0, 2.44), (1.03, 0, 2.62)]); saw = lambda t: _fn([.05, .085, .08, .05, .004])(t) * (1 + .55 * np.abs(((t * 6.5) % 1.)) * ss(t, .1, .2) * (1 - t)); add('keel', sheet(leaf(top, (-.5, 0, 1), [.07, .06, .045, .03, .004], saw), lambda u, b: .014 * (1 - .5 * u), 10, 6), 26, 8, 'thorax', painter('lace', across=1.2, along=12, fade=lambda u: .75 * ss(u, 1.0, .5) * ss(u, .1, .3)), thin=.5, dens=.9, least=(6, 4))
    for sd, q in ((1, '_l'), (-1, '_r')):
        s_ = lambda p: side(p, sd); twin = None if sd > 0 else (lambda n: n + '_l'); sh = (lambda n: None) if sd > 0 else (lambda n: n + '_l')
        # eyes on stalks
        e0, e1 = s_((.86, .16, 2.02)), s_((.93, .63, 2.21)); bone('eye' + q, 'thorax', e0); add('eye' + q, tube([e0, lerp(e0, e1, .5) + [0, 0, .015], e1], [.074, .076, .078, .096, .150, .172, .158]), 40, 30, 'eye' + q, painter('eye', sd=sd), thin=.15, eye=lambda u, v: ss(u, .735, .76), dens=2.6, least=(6, 6))
        # feeler scales: tall laced blades with a thorn at the outer corner
        a0 = s_((1.00, .125, 1.84)); bone('scale' + q, 'thorax', a0); w = _fn(A([(0, .07), (.12, .125), (.4, .165), (.75, .190), (.92, .150), (1, .02)])); wo = _fn(A([(0, .09), (.12, .125), (.4, .150), (.75, .165), (.92, .13), (1, .02)]))
        add('scale' + q, sheet(leaf([a0, s_((1.10, .17, 2.22)), s_((1.12, .25, 2.60)), s_((1.08, .31, 2.80))], (0, 1, .05), w if sd > 0 else wo, wo if sd > 0 else w, camber=[.02, .05, .06, .03], curl=lambda t, sd=sd: -sd * .35 * t), lambda u, b: .026 * (1 - .5 * u), 6, 6), 18, 16, 'scale' + q, painter('lace', across=4.2, along=24, fade=lambda u: ss(u, 1.02, .82)), thin=.45, share=sh('scale'), dens=1.1)
        # the inner feeler: a jointed stalk, then the painted flap and a thread
        n0 = s_((.92, .07, 1.98)); n1 = s_((.99, .13, 2.62)); n2 = s_((1.06, .27, 2.98)); bone('feeler' + q, 'thorax', n0); bone('flap' + q, 'feeler' + q, n1); add('feeler' + q, tube([n0, lerp(n0, n1, .5) + [.015, 0, 0], n1], [.055, .050, .042, .040, .046], ends=(.1, .06), shape=lambda u, a: 1 - .22 * np.exp(-((u - .42) / .02) ** 2) - .22 * np.exp(-((u - .74) / .02) ** 2)), 14, 8, 'feeler' + q, painter('lace', across=1., along=12), thin=.2, share=sh('feeler'), dens=.8, least=(4, 4))
        tip = s_((.98, .62, 3.26)); add('flap' + q, sheet(leaf([n1, n2, s_((1.05, .40, 3.18)), tip], (.9, .1 * sd, .25), A([(0, .026), (.24, .034), (.5, .150), (.75, .190), (.93, .13), (1, .03)]), A([(0, .026), (.24, .036), (.5, .135), (.75, .175), (.93, .12), (1, .03)]), camber=[0, .01, .05, .06, .02], curl=lambda t, sd=sd: sd * (.9 - 1.1 * t)), lambda u, b: lerp(.022, .008, ss(u, .2, .5)), 12, 8), 24, 20, 'flap' + q, painter('lace', across=3.8, along=25, fade=lambda u: ss(u, .92, .55), tip='#dcecf2'), thin=lambda u, v, P: .3 + .5 * ss(u, .3, .6), share=sh('flap'), dens=1.2, least=(6, 6))
        add('thread' + q, tube([n1, s_((1.10, .14, 2.80)), s_((1.22, .24, 2.92)), s_((1.30, .38, 2.94))], [.016, .012, .008, .003]), 10, 5, 'flap' + q, painter('plain', c0=IVORY, c1=IVORY), thin=.6, share=sh('thread'), dens=.4, least=(4, 3), far=False)
        # the long feelers, thin as hairs
        f0 = s_((1.0, .22, 1.84)); f = [f0, s_((1.35, .55, 2.05)), s_((1.75, 1.05, 2.30)), s_((2.05, 1.65, 2.38)), s_((2.2, 2.3, 2.25))]; fc = curve(f); bone('hair1' + q, 'thorax', f0)
        for j in (2, 3): bone('hair%d%s' % (j, q), 'hair%d%s' % (j - 1, q), fc((j - 1) / 3))
        def hair_w(u, v, q=q): x = u * 3 - .5; i = np.clip(np.floor(x), 0, 1); k = np.clip(x - i, 0, 1); k = k * k * (3 - 2 * k); W = np.stack([np.where(i == 0, 1 - k, 0), np.where(i == 0, k, 1 - k), np.where(i == 1, k, 0)], -1); return [('hair%d%s' % (j + 1, q), W[..., j]) for j in range(3)]
        add('hair' + q, tube(fc, [.020, .012, .009, .007, .003]), 24, 4, hair_w, painter('plain', c0=IVORY, c1=lin('#c9b7b0')), thin=.6, share=sh('hair'), dens=.3, least=(8, 3), far=False)
        # mouth palps: broad petals folded before the face
        m0 = s_((.92, .10, 1.36)); bone('palp' + q, 'thorax', m0); add('palp' + q, tube([m0 + s_([0, 0, .14]), s_((1.14, .13, 1.44)), s_((1.20, .10, 1.16))], [.06, .125, .14, .07], [.045, .07, .065, .035], (.35, 0, 1), 2.0, (.4, .45)), 16, 18, 'palp' + q, painter('petal', net=1., mark=.5, q=1.2, turn=.25), thin=.25, share=sh('palp'), dens=.8)
        # first claws: arm, wrist petal, hand petal, finger petal
        c = [s_(p) for p in ((.84, .22, 1.34), (1.16, .43, 1.66), (1.42, .47, 1.88), (1.75, .38, 1.65))]; nm = ['pick%s%s' % (x, q) for x in 'abcd']
        for j, par in enumerate(['thorax'] + nm[:3]): bone(nm[j], par, c[j])
        add('picka' + q, tube([c[0], lerp(c[0], c[1], .5) + [0, 0, .03], c[1] + [.02, 0, 0]], [.045, .048, .055, .07]), 10, 8, nm[0], painter('petal', net=.35, mark=0., q=1.6), thin=.2, share=sh('picka'), dens=.6)
        up = (-.25, .55 * sd, 1.)
        def pad(n, a, m, z, wide, flat, up=(-.25, .55, 1.), **k): add(n + q, tube([a, m, z], flat, wide, unit(s_(up)), 2.0, (.42, .46)), 20, 24, n + q, painter('petal', turn=.25, q=.95, **k), thin=.3, share=sh(n), dens=1.)
        pad('pickb', c[1] - s_([.05, 0, .03]), lerp(c[1], c[2], .5), c[2] + s_([.05, 0, .03]), [.09, .165, .155, .10], [.05, .068, .062, .05], (.3, 1, .25), net=1.1, mark=0.)
        pad('pickc', c[2] - s_([.06, -.01, -.03]), lerp(c[2], c[3], .5) + [.05, 0, .03], c[3] + s_([.08, -.01, -.06]), [.12, .215, .225, .15], [.05, .078, .076, .05], (.25, 1, .15), net=1.0, mark=1.)
        pad('pickd', c[3] - s_([.02, 0, -.03]), c[3] + s_([.09, -.05, -.16]), c[3] + s_([.13, -.11, -.36]), [.10, .155, .150, .08], [.045, .06, .055, .03], (.1, 1, -.2), net=.9, mark=.6)
        # the great claws: banded arm, then a plate as large as the back shell, thorned at the wrist, toothed below, with a small finger
        g = [s_(p) for p in ((.60, .30, 1.12), (.44, .72, 1.16), (.56, .97, 1.25), (.72, 1.03, 1.28))]; gm = ['claw%s%s' % (x, q) for x in 'abc']
        for j, par in enumerate(['thorax'] + gm[:2]): bone(gm[j], par, g[j] if j < 2 else g[3])
        add('clawa' + q, tube([g[0], lerp(g[0], g[1], .55) + [-.03, 0, .02], g[1]], [.07, .075, .08, .085]), 10, 10, gm[0], painter('bands', span=(.0, .5), root=1.), share=sh('clawa'), dens=.7)
        add('clawb' + q, sheet(leaf([g[1] - s_([0, .03, 0]), g[2], g[3] + [.05, 0, 0]], (0, 0, 1), [.07, .10, .11, .06], [.07, .10, .12, .06]), lambda u, b: .07 * (1 - .4 * b ** 2), 5, 5), 8, 12, gm[1], painter('petal', net=.15, mark=0.), thin=.2, share=sh('clawb'), dens=.7)
        w0 = g[3]; w1 = s_((1.86, .17, .42)); d = unit(w1 - w0); nrm = unit(s_((.68, .60, .42))); hi_dir = np.cross(nrm, d) * sd; hi_dir = hi_dir if hi_dir[2] > 0 else -hi_dir; ln = np.linalg.norm(w1 - w0)
        teeth = lambda t, at: sum(a * (.5 + .5 * np.cos(np.pi * np.clip((t - c0) / w_, -1, 1))) for c0, w_, a in at)
        hi = _fn(A([(0, .07), (.07, .30), (.20, .58), (.36, .80), (.50, .82), (.70, .70), (.86, .47), (.96, .23), (1, .05)])); lo0 = _fn(A([(0, .07), (.08, .26), (.24, .47), (.44, .56), (.62, .52), (.71, .37), (.86, .24), (.96, .13), (1, .04)])); lo = lambda t: lo0(t)
        bow = lambda t: sd * (.05 + .13 * np.sin(np.pi * np.clip(t, 0, 1) ** .8)); ax = curve([w0, lerp(w0, w1, .5) + nrm * .05, w1]); pm = leaf(ax, hi_dir, lo, hi, teeth_lo=lambda t: teeth(t, [(.13, .15, .09), (.42, .17, .06)]), teeth_hi=lambda t: teeth(t, [(.12, .11, .09)]))
        def palm(u, b, pm=pm, nrm=nrm, sd=sd):
            P = pm(u, b); o = .075 * (1 - b ** 2) * np.sin(np.pi * np.clip(u, .02, .98) ** .8) + .022 * noise(np.stack([u * 3.4, b * 2.2, 0 * u + sd * .3], -1), 55) * (1 - b ** 6) + .06 * np.exp(-((u - .16) / .09) ** 2 - ((b - .25) / .35) ** 2) + .016 * np.sin(u * 9 + 1.) * np.abs(b) ** 5 * ss(u, .1, .3); return P + nrm * o[..., None]
        pt = lambda t, b: pm(A(t + rng.normal(0, .012)), A(b + rng.normal(0, .03))); cs = [(pt(.50, .72), .30, d, .8), (pt(.27, .10), .10, d, 1.), (pt(.44, -.55), .19, hi_dir, 1.25), (pt(.63, -.70), .105, hi_dir, 1.2), (pt(.90, .15), .23, hi_dir, 1.35), (pt(.80, -.72), .12, d, 1.3), (pt(.12, -.55), .085, d, 1.), (pt(.22, .80), .08, d, 1.3)]
        cs = [(p_, r_ * 1.34, a_, s_t) for p_, r_, a_, s_t in cs]; add('clawc' + q, sheet(palm, lambda u, b: .052 * (1 - .28 * b ** 2) * (1 - .3 * u), 12, 6, face=nrm), 66, 32, gm[2], painter('claw', seeds=cs, seed=seed + (5 if sd > 0 else 9), flat=pm), thin=lambda u, v, P: .12 + .5 * ss(np.abs(np.where(v > .5, 3 - 4 * v, 4 * v - 1)), .55, 1.), dens=1.3, least=(12, 10), inner=.4)
        h0 = palm(A(.655), A(-.72)); bone('clawd' + q, gm[2], h0); fi = curve([h0 - d * .12 - nrm * .04, palm(A(.80), A(-.94)) - nrm * .040, palm(A(.955), A(-.96)) - nrm * .030 + d * .02]); add('clawd' + q, sheet(leaf(fi, hi_dir, lambda t: .12 * (1 - t ** 2.2) * (.55 + .45 * np.sqrt(np.clip(t / .25, 0, 1))), lambda t: .085 * (1 - t ** 2.5), teeth_lo=lambda t: teeth(t, [(.42, .3, .04)])), lambda u, b: .040 * (1 - .6 * b ** 2) * (1 - .5 * u), 8, 8), 16, 14, 'clawd' + q, painter('claw', seeds=cs + [(h0 + d * .10, .10, d, 1.)], seed=seed + 5), thin=.35, share=sh('clawd'))
        # three pairs of walking legs, knees high, one tune of bands from hip to toe
        for i, (hx, foot, knee) in enumerate((((.55), (.86, 1.18), .55), ((.36), (.02, 1.30), .5), ((.17), (-.78, 1.12), .5))):
            hip = s_((hx, .27, 1.10)); jt = rng.normal(0, .055, 3); toe = s_((foot[0] + jt[0], foot[1] + jt[1], 0.)); out = unit((toe - hip) * [1, 1, 0]); kn = hip + out * (.50 + .4 * jt[2]) + A([0, 0, .17 + .6 * jt[2]]); an = kn + out * .24 + A([0, 0, -.16]); wr = lerp(an, toe, .70) + out * .035; pts = [hip, kn, an, wr, toe]; g_ = A([0] + list(np.cumsum([np.linalg.norm(b - a) for a, b in zip(pts, pts[1:])]))); gl = g_[-1]; g_ = g_ / gl
            rr = [(.084, .080), (.078, .062), (.062, .046), (.046, .012)]
            for j, x in enumerate('abcd'):
                n = 'leg%d%s%s' % (i + 1, x, q); bone(n, 'thorax' if j == 0 else 'leg%d%s%s' % (i + 1, 'abcd'[j - 1], q), pts[j]); a, b = pts[j], pts[j + 1]; r0, r1 = rr[j]; ov = unit(b - a) * (0, .052, .052, .10)[j] if j else unit(b - a) * .06
                add(n, tube([a - ov, lerp(a, b, .5) + A([0, 0, .012]), b + (unit(b - a) * (.028, .028, .055)[j] if j < 3 else 0)], [r0 * .97, r0 * (.93 if j == 3 else 1), lerp(r0, r1, .5) * .93, r1, r1 * (1.05 if j < 3 else .6)], ends=(.05, .05 if j < 3 else .04)), (9, 7, 9, 9)[j], 17, n, painter('bands', span=(g_[j] - np.linalg.norm(ov) / gl, g_[j + 1] + (.028, .028, .055, 0)[j] / gl), root=1. if j == 0 else 0.), thin=.1, share=('leg%d%s_l' % (i + 1, x)) if sd < 0 else None, dens=.75, least=(2, 4))
        # paddles under the tail
        for i in range(4):
            c0 = TAIL.C(i + .55); b0 = TAIL.B(i + .55); p0 = s_((c0[0] + .04, .20, lerp(c0[1], b0[1], .45))); n = 'swim%d%s' % (i + 1, q); bone(n, 'a%d' % (i + 1), p0); k = (1., 1.05, .95, .75)[i]; add(n, sheet(leaf([p0, p0 + s_([-.04, .06, -.20]) * k, p0 + s_([-.13, .09, -.46]) * k], (1, .15 * sd, -.2), A([.05, .13, .15, .10, .01]) * k, A([.05, .12, .14, .10, .01]) * k, camber=.03 * sd), .014, 6, 6), 9, 10, n, painter('plain', c0=PEACH, c1=lin('#f4dfd6'), rib=8), thin=.55, share=('swim%d_l' % (i + 1)) if sd < 0 else None, dens=.5)
        # tail fan: two blades a side
        t0 = B['tail'][1]
        for x, y, wv, lnn, yaw in (('u', .07, .19, .84, .30), ('w', .12, .215, .90, .70)):
            p0 = s_((t0[0] - .05, y, t0[2] - .02)); n = 'fan%s%s' % (x, q); bone(n, 'tail', p0); add(n, sheet(leaf([p0, p0 + s_([-.17, .30 * yaw, -.34]), p0 + s_([-.16, 1.0 * yaw, -lnn])], (.75, sd * .8, .15), _fn([.075, wv * .8, wv, wv * .85, .05]), _fn([.075, wv * .8, wv * 1.1, wv * .9, .05]), camber=.03 * sd), .013, 8, 6), 14, 12, n, painter('fan'), thin=.45, share=('fan%s_l' % x) if sd < 0 else None)
    t0 = A(B['tail'][1]); add('telson', sheet(leaf([t0 + [-.02, 0, .10], t0 + [-.22, 0, -.24], t0 + [-.24, 0, -.74]], (0, 1, 0), [.15, .14, .115, .08, .03], [.15, .14, .115, .08, .03], camber=-.05), .022, 8, 6), 14, 14, 'tail', painter('fan'), thin=.2)
    return S, B
def _top4(W, names):
    i = np.argsort(-W.reshape(-1, W.shape[-1]).max(0)); return [(names[j], W[..., j]) for j in range(len(names))]

def main():
    ap = argparse.ArgumentParser(); ap.add_argument('out'); ap.add_argument('--seed', type=int, default=3); ap.add_argument('--draft', action='store_true'); ap.add_argument('--shape', action='store_true', help='no pictures: form only'); a = ap.parse_args(); os.makedirs(a.out, exist_ok=True)
    S, B = make(a.seed); W = H = 1024 if a.draft or a.shape else 2048; from kit import pack
    core = next(s for s in S if s.name == 'core'); cc, knots, names = core.soft
    if a.shape: R, q = pack(S, W, H); pics = []
    else:
        C, N, R, q = paint_all(S, W, H, 1.); png(a.out + '/albedo.png', C, True); png(a.out + '/normal.png', N * .5 + .5, False); pics = [a.out + '/albedo.png', a.out + '/normal.png']
    # the soft body follows its joints: four bones a point at most
    def soft(u, v):
        k = np.zeros(u.shape + (len(names),)); i = np.clip(np.searchsorted(knots, u, 'right') - 1, 0, len(names) - 1); np.put_along_axis(k, i[..., None], 1., -1); return k
    sizes = []
    for l, k in enumerate((1.36, 2.7, 5.2)):
        core.bone = 'thorax'; m = build(S, B, R, W, H, k, far=l > 0); nm = list(B); V, F, UV, Co, No, J, Wt, tris = m; pp = tris['core']      # core is the first surface: give its points their joints
        u = core.rows(k); mm = max(int(round(core.m / k)), core.least[1]) + 1; uu = np.repeat(u, mm)
        for r, x in enumerate(uu):
            i = int(np.clip(np.searchsorted(knots, x, 'right') - 1, 0, len(names) - 1)); J[r] = 0; Wt[r] = 0; j = min(range(1, len(knots)), key=lambda z: abs(knots[z] - x)); w = float(ss(x, knots[j] - .035, knots[j] + .035)); J[r, 0], J[r, 1] = nm.index(names[j - 1]), nm.index(names[j]); Wt[r, 0], Wt[r, 1] = 1 - w, w
            if not (knots[j] - .035 < x < knots[j] + .035): J[r, 0], Wt[r, 0], J[r, 1], Wt[r, 1] = nm.index(names[i]), 1, 0, 0
        if l == 0: solid = V, F
        Co[:, 1] = .16 + .90 * open_sky(V, F, No, *solid, near=.03) ** 1.2      # shade from its own plates and limbs
        glb('%s/body%s.glb' % (a.out, '_LOD%d' % l if l else ''), 'harlequin', m, B, SIZE, {'alien_ocean': {'animal': 'harlequin_shrimp', 'unit_m': SIZE, **({'solids': solids(m, B, SOLIDS, SIZE)} if l == 0 else {})}}, pics if l == 0 else ()); sizes.append(len(F))
        if l == 0: V0, J0, Wt0 = V, J, Wt; big = sorted(tris.items(), key=lambda z: -z[1])[:8]
    print('triangles', sizes, 'bones', len(B), 'texels a unit', round(q), big)
    return S, B
if __name__ == '__main__': main()
