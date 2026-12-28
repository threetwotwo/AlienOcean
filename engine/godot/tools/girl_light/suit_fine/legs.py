"""Trousers and gaiters. Each leg has its own flat chart: u = mm round it (0 = straight ahead, + = outer side), y = height in m."""
import numpy as np
from scipy.ndimage import gaussian_filter, gaussian_filter1d, map_coordinates
from sheet import *
from grow import grow, soft
R = 90.; W = int(round(2 * np.pi * R)); Y0, Y1 = .098, .74; H = int((Y1 - Y0) * 1000)      # 1 mm; row 0 = top
U, YG = np.meshgrid(np.arange(W) - W / 2, Y1 - (np.arange(H) + .5) / 1000); ROW = YG[:, 0]; COL = U[0]
LINES = (.672, .535, .38); GAITER = (.158, .126)      # where the padding is sewn through
YS = np.arange(-.02, .741, .01)
SMALL, BIG, FOLD, DYE = 1.15, 4.6, .62, .6      # mm: gathers, big folds; how much deeper their colour gets
SEEDS = {-1: 17, 1: 19}

def chart(sd):
    m = (pid == SUIT) & ((p[:, 0] * sd > .012) | ((p[:, 0] * sd > -.004) & (p[:, 1] < .665) & (g[:, 2 + (sd > 0)] > .5))) & (p[:, 1] < .745) & (p[:, 1] > -.03) & (g[:, 2:].max(1) > .12); P = p[m]; c = []
    for y in YS: q = P[np.abs(P[:, 1] - y) < .008]; c.append([(q[:, 0].min() + q[:, 0].max()) / 2, (q[:, 2].min() + q[:, 2].max()) / 2])
    return m, gaussian_filter1d(np.array(c), 1.5, axis=0)
def round_(P, sd, c): return np.arctan2((P[:, 0] - np.interp(P[:, 1], YS, c[:, 0])) * sd, -(P[:, 2] - np.interp(P[:, 1], YS, c[:, 1]))) * R
def read(F, u, y): return map_coordinates(wrap(F), [np.clip((Y1 - y) * 1000 - .5, 0, H - 1), np.mod(u + W / 2, W) + 2], order=1, mode="nearest")
def knee(u, y):      # mm outside the knee pad's edge (inside: negative)
    v = (y - .388) * 1000; hw = 58 - 5 * np.clip(-v / 50, 0, 1); return ((np.abs(u / hw) ** 3.2 + np.abs(v / 52) ** 3.2) ** (1 / 3.2) - 1) * 54
def roll(y, lo):      # how far each roll of the gaiter stands out, mm
    k = [.084, GAITER[1], GAITER[0]]; o = np.zeros(np.broadcast(y, lo).shape)
    for a, b in zip(k, k[1:] + [None]): b = lo + .004 if b is None else b; f = np.clip((y - a) / (b - a), 0, 1); o = np.maximum(o, 4.2 * np.power(np.clip(4 * f * (1 - f), 0, 1), .62))
    return o

def folds(seed, stripe, cuff):      # stripe: its two edges by row; cuff: height of the band's upper edge by column
    z = soft((H, W), (40, 9), seed) + .6 * soft((H, W), (40, 26), seed + 2); long = np.clip(17 + 13 * z, 6, 58); much = np.clip(.62 + .45 * soft((H, W), (30, 15), seed + 3), .05, 1.3); wn = 1 + .22 * soft((H, W), (8, 11), seed + 4)
    e = np.full((H, W), -.45); wl = np.full((H, W), 15.); kd = knee(U, YG)
    for i, l in enumerate(LINES + ("cuff",)):
        r = (YG - (cuff[None] if l == "cuff" else l)) * 1000; d = np.abs(r); m = np.roll(long, i * 97, 1); m = np.where(r > 0, m, np.roll(m, 31, 1)) * (1.5 if l == "cuff" else 1)
        e = np.maximum(e, 1.7 * np.roll(much, i * 61, 1) * np.exp(-(d / m) ** 2) - .45); wl = np.minimum(wl, 9. + .30 * np.minimum(d, 40))
    e = np.maximum(e, 1.15 * much * np.exp(-((kd - 6) / 8.) ** 2) - .45); wl = np.clip(wl * wn, 8, 26); e = np.where(kd < 4, -.8, e); e = np.where(YG < cuff[None] + .002, -1, e)
    d = np.minimum(np.abs(YG - GAITER[0]), np.abs(YG - GAITER[1])) * 1000; e = np.where(YG < cuff[None] - .024, 1.7 * np.roll(much, 40, 1) * np.exp(-(d / (.8 * np.roll(long, 55, 1))) ** 2) - .45, e)
    for k in (0, 1): e -= 1.2 * np.exp(-((U - stripe[:, k][:, None]) / 6.) ** 2)      # the piping holds the cloth flat
    small = grow(e, wl, np.full((H, W), 1.2), np.zeros((H, W)), seed + 1)
    # the big soft folds: trousers longer than the leg stack up over the boot, and fold behind the knee
    back = np.exp(-((np.abs(U) - W / 2) / 95.) ** 2); q = soft((H, W), (26, 50), seed + 5); up = YG - cuff[None]
    e = -.5 + 1.35 * np.exp(-((up - .050) / .046) ** 2) * np.clip(1.1 + .35 * q, .3, 1.6) + 1.25 * np.exp(-((YG - .42) / .055) ** 2) * back * np.clip(1 + .4 * q, .2, 1.6) + 1.2 * np.exp(-((YG - .605) / .055) ** 2) * np.clip(.3 + .7 * q, 0, 1.4)
    e = np.where(kd < 10, -1, e); e = np.where(up < -.004, -1, e)
    big = grow(e, np.clip(52 + 8 * soft((H, W), (30, 45), seed + 7), 38, 72), np.zeros((H, W)), np.full((H, W), .22), seed + 9, T=26)
    return np.where(small > 0, small * .85, small) - .18 * small ** 2 * np.exp(-small ** 2), big - .22 * big ** 2, kd      # crests are round, valleys sharp

def edge(y, u, pick, how):      # the band's edge by column, read from the paint she wears and made clean
    bu = np.linspace(-W / 2, W / 2, 73); e = np.array([how(y[pick & (np.abs(u - x) < 5)]) if (pick & (np.abs(u - x) < 5)).any() else np.nan for x in bu]); e[np.isnan(e)] = np.nanmedian(e)
    e = gaussian_filter1d(e[:-1], 3, mode="wrap"); return np.interp(COL, bu, np.r_[e, e[:1]])

def leg(sd):
    """returns what the body itself takes over (body.py): big folds and knee pad, the leg's middle line, how far they count at the top, the gaiter's rolls; mm"""
    seed = SEEDS[sd]; m, c = chart(sd); m &= p[:, 1] > Y0 + .002; P = p[m]; u = round_(P, sd, c); y = P[:, 1]; cc = c0[m]; v, s = hsv(cc); teal = cc[:, 2] > cc[:, 0] * 1.15
    cuff, low = edge(y, u, teal & (y < .235), np.max), edge(y, u, teal & (y < .235), np.min); ys = np.arange(.24, .735, .01); st = []
    for x0, x1 in ((95, 140), (150, 215)):
        q = np.array([np.median(u[k]) if (k := teal & (np.abs(y - t) < .006) & (u > x0) & (u < x1)).sum() > 3 else np.nan for t in ys]); k = ~np.isnan(q); st.append(np.interp(ROW, ys[k], gaussian_filter1d(q[k], 6)))
    st = np.stack(st, 1); small, big, kd = folds(seed, st, cuff); blur = lambda F, k: gaussian_filter(F, k, mode=("nearest", "wrap"))
    # heights, mm
    up, dn = (YG - cuff[None]) * 1000, (YG - low[None]) * 1000; under = up < 1.5; shaft = ss(-1, -3, dn); rl = roll(YG, low[None]); d = np.minimum(np.abs(YG - GAITER[0]), np.abs(YG - GAITER[1])) * 1000; gaiter = (dip(d, 2.6, 1.2) + SMALL * small * 1.1 + rl) * shaft
    seam = sum(dip((YG - l) * 1000, 2.6, 1.5) * (kd > 0) for l in LINES) + dip(up - 1.5, 2.6, 1.6); d1, d2 = U - st[:, :1], U - st[:, 1:]
    pipe = (np.maximum(cord(d1, 2.6), cord(d2, 2.6)) * .8 + dip(np.abs(d1) - 3.8, 1.7, 1.3) + dip(np.abs(d2) - 3.8, 1.7, 1.3)) * (up > 1)
    pad = ss(3, -14, kd) * 4.6 + cord(kd, 2.) * .8 + dip(kd - 4.6, 2., 1.3) + sum(dip((YG - l) * 1000, 3., 1.7) * ss(-3, -9, kd) for l in (.4015, .3725))
    band = ss(0, -4, up) * 1.2 + dip(up - 1.5, 2.6, 1.6) + dip(dn + 1.5, 2.4, 1.5) + .25 * np.sin(U / 4.5 * 2 * np.pi) * ss(-1, -3, up) * ss(0, 2, dn)
    h = (SMALL * small + BIG * big + seam + pipe + pad) * (1 - under) + under * band * (1 - shaft) + gaiter; h *= ss(Y0 * 1000, Y0 * 1000 + 6, YG * 1000); hd = h - .6 * BIG * big * (1 - under); valley = blur(hd, 5) - hd; top = ss(.735, .70, YG)
    G3[m] += slope(lambda Q: read(h * top, round_(Q, sd, c), Q[:, 1]) * 1e-3, m); keep[m] *= .25 + .75 * ss(.70, .735, y)
    # the shade under the jacket's hem stays as it was painted
    lum = np.where(s > .6, cc[:, 0] / YEL[0], cc[:, 1] / CRM[1]); k = ~teal & (cc[:, 0] / np.maximum(cc[:, 2], 1e-4) > 1.05); rw, cw = np.clip(((Y1 - y) * 1000).astype(int), 0, H - 1), np.mod((u + W / 2).astype(int), W); A, B = np.zeros((H, W)), np.zeros((H, W)); np.add.at(A, (rw[k], cw[k]), lum[k]); np.add.at(B, (rw[k], cw[k]), 1)
    lum = 1 + (np.clip(read(blur(A, (5, 9)) / np.maximum(blur(B, (5, 9)), 1e-4), u, y), .35, 1.03) - 1) * np.clip(ss(.655, .70, y), 0, 1)
    # paint
    q = lambda F: read(F, u, y); D1, D2 = (u - np.interp(y, ROW[::-1], st[::-1, j]) for j in (0, 1)); KD = knee(u, y); ab, bl = ((y - np.interp(u, COL, e)) * 1000 for e in (cuff, low)); fine = 1 + .012 * np.clip(q(soft((H, W), (4, 5), seed + 21)), -2, 2)
    new = np.repeat(YEL[None], len(y), 0) * np.array([1, .97, .8]) ** np.clip(q(soft((H, W), (16, 22), seed + 20)), -2, 2)[:, None] * (1 + (fine - 1) * 11 / 6)[:, None]; white = aa(-D1) * aa(D2); new = mix(mix(new, CRM * fine[:, None], white), CRM * fine[:, None], aa(KD))
    for d in (np.abs(D1) - 2.5, np.abs(D2) - 2.5, np.abs(KD) - 1.9): new = mix(new, TEAL, aa(d))
    vb = np.clip(q(blur(BIG * big, 15) - BIG * big) / 4.2, -1, 1.2); va = np.clip(q(valley) / 1.6, -1, 1.4); new = deeper(new, np.clip(vb, 0, 1.2) * FOLD) * (1 + .05 * np.clip(-vb, 0, 1))[:, None]; new = deeper(new, np.clip(va, 0, 1.4) * DYE) * (1 + .05 * np.clip(-va, 0, 1))[:, None]
    wob = .5 * np.sin(u / 37.) + .3 * np.sin(u / 11. + 1)      # one row of thread down in the furrow, tone in tone; no machine holds it quite straight
    for l in LINES: new = mix(new, np.where((white > .5)[:, None], CRM * .62, THREAD), .75 * thread((y - l) * 1000, u + wob * 1.5, (KD > 6) & (np.abs(D1) > 6) & (np.abs(D2) > 6)))
    for d in (D1 + 6.2, D2 - 6.2): new = mix(new, THREAD, .75 * thread(d, y * 1000, ab > 4))
    new = mix(new, TEAL * 1.6, .7 * thread(KD + 7., np.arctan2((y - .387) * 1000, u) * 46)) * lum[:, None]
    new = np.where((ab < 0)[:, None], CRM * fine[:, None], new) * (1 - .13 * np.clip(va * (bl < -2), 0, 1.4))[:, None] * (1 - .22 * np.exp(-(np.maximum(-bl - 1, 0) / 3.) ** 2) * (bl < 0))[:, None]; new = mix(new, TEAL, aa(ab) * aa(-bl))
    new = mix(new, CRM * .58, .7 * sum(thread((y - l) * 1000, u) for l in GAITER))
    for d in (ab + 3.6, bl - 3.6): new = mix(new, TEAL * 2.6, .6 * thread(d, u))
    col[m] = mix(cc, new, ss(.735, .72, y)); return (BIG * big * (1 - under) * top + np.where(under, 0, ss(3, -10, kd) * 4.6)) * (1 - shaft), c, top, rl * shaft
