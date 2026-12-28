"""Jacket, chest and sleeves: their sewn lines in the same hand as the trousers', and clean piping round the white patches."""
import json
import numpy as np
from scipy.ndimage import binary_fill_holes, binary_opening, distance_transform_edt as edt, gaussian_filter, label, map_coordinates
from scipy.spatial import cKDTree
from sheet import *
from grow import grow, soft
from legs import SMALL, BIG, DYE
BONES = json.load(open(GIRL + "girl_bind.json"))["bones"]; ARM_LINES = (.044, .100, .156, .212, .268, .324, .372)
_straps = cKDTree(p[np.isin(pid, (BELT,) + STRAPS)][::3])
def off_strap(P): return ss(.004, .012, _straps.query(P, workers=-1)[0])      # under a strap the cloth lies pressed
def trunk(Q): return np.arctan2(Q[:, 0] / .17, -(Q[:, 2] + .01) / .14)
def along(P, L):      # (metres down the arm, way round it); goes along with it round the elbow
    A, B, C = L; l1, l2 = np.linalg.norm(B - A), np.linalg.norm(C - B); u, v = (B - A) / l1, (C - B) / l2; t1, t2 = (P - A) @ u, (P - B) @ v; w = ss(-.05, .05, (P - B) @ ((u + v) / np.linalg.norm(u + v))); o = (P - A - t1[:, None] * u) * (1 - w[:, None]) + (P - B - t2[:, None] * v) * w[:, None]
    e = np.array([0, 0, -1.]); e = e - u * (e @ u); e /= np.linalg.norm(e); x = np.cross(u, v); s = np.linalg.norm(x); k = u @ v; X = np.array([[0, -x[2], x[1]], [x[2], 0, -x[0]], [-x[1], x[0], 0]]); T = np.eye(3) + X + X @ X * ((1 - k) / max(s * s, 1e-12)); f = np.cross(u, e)
    return t1 * (1 - w) + (l1 + t2) * w, np.arctan2(o @ f * (1 - w) + o @ (T @ f) * w, o @ e * (1 - w) + o @ (T @ e) * w)

def cloth(m, where, mm_round, long, lines, seed, calm=None, big=None, amp=1.0, gathers=(17, 13)):      # where(P) -> way round (-pi..pi), way down in m
    W, H = mm_round, int(long * 1000); V = (np.arange(H)[:, None] + .5) / 1000 * np.ones((1, W)); U = np.arange(W) - W / 2; blur = lambda F, k: gaussian_filter(F, k, mode=("nearest", "wrap"))
    z = soft((H, W), (40, 9), seed) + .6 * soft((H, W), (40, 26), seed + 2); far = np.clip(gathers[0] + gathers[1] * z, 6, 46); much = np.clip(.62 + .45 * soft((H, W), (30, 15), seed + 3), .05, 1.3); wn = 1 + .22 * soft((H, W), (8, 11), seed + 4); e = np.full((H, W), -.45); wl = np.full((H, W), 15.); h = np.zeros((H, W))
    for i, l in enumerate(lines): r = (V - l) * 1000; d = np.abs(r); q = np.roll(far, i * 97, 1); q = np.where(r > 0, q, np.roll(q, 31, 1)); e = np.maximum(e, 1.7 * np.roll(much, i * 61, 1) * np.exp(-(d / q) ** 2) - .45); wl = np.minimum(wl, 9 + .30 * np.minimum(d, 40)); h += dip(d, 2.6, 1.5)
    e[[0, 1, -1, -2]] = -1; q = grow(e, np.clip(wl * wn, 8, 26), np.full((H, W), 1.2), np.zeros((H, W)), seed + 1); h += SMALL * amp * (.92 * q - .18 * q * q * np.exp(-q * q))
    if big is not None: q = grow(big(U[None] * 2 * np.pi / W, V), np.clip(36 + 7 * soft((H, W), (30, 45), seed + 7), 24, 55), np.zeros((H, W)), np.full((H, W), .22), seed + 9, T=26); h += .8 * BIG * (q - .22 * q * q)
    read = lambda F, a, v: map_coordinates(wrap(F), [np.clip(v * 1000 - .5, 0, H - 1), np.mod(a / (2 * np.pi) * W + W / 2, W) + 2], order=1, mode="nearest"); a, v = where(p[m]); on = (v > .002) & (v < long - .002); mm = np.zeros(len(p), bool); mm[np.nonzero(m)[0][on]] = True; a, v = a[on], v[on]; k = np.ones(on.sum()) if calm is None else calm(p[mm])
    G3[mm] += slope(lambda Q: read(h, *where(Q)) * 1e-3, mm) * k[:, None]; keep[mm] *= 1 - .55 * k; cc = col[mm]; full = hsv(cc)[1]; teal = cc[:, 2] > cc[:, 0] * 1.15; va = np.clip(read(blur(h, 5) - h, a, v) / 1.6, -1, 1.4) * k; new = deeper(cc, np.clip(va, 0, 1.4) * DYE) * (1 + .05 * np.clip(-va, 0, 1))[:, None]
    near = np.min([np.abs((v - l) * 1000) for l in lines], 0); new = np.where(((full > .6) & ~teal)[:, None], new * np.power(np.clip(YEL / np.maximum(cc, 1e-4), .5, 4.), (.65 * np.exp(-(near / 7.) ** 2) * k)[:, None]), new)      # the old line's dark red ink goes, the furrow makes its own shade
    u = a / (2 * np.pi) * W; run = u + .8 * np.sin(u / 37.)
    for l in lines: new = mix(new, np.where((full < .5)[:, None], CRM * .62, THREAD), .7 * k * ~teal * thread((v - l) * 1000, run))
    col[mm] = new

def patch(cen, way, rad, need, depth, calm=None):      # its edge is read from the paint and smoothed; way: straight out of it
    w = np.array(way, float); w /= np.linalg.norm(w); e1 = np.cross([0, 1., 0], w); e1 /= np.linalg.norm(e1); e2 = np.cross(w, e1); cen = np.array(cen, float); S_ = int(rad * 2000) + 40; xy = lambda Q: np.stack([(Q - cen) @ e1, (Q - cen) @ e2], 1) * 1000
    m = (pid == SUIT) & (np.linalg.norm(p - cen, axis=1) < rad) & (n @ w > need) & (np.abs((p - cen) @ w) < depth); v, s = hsv(c0[m]); x, y = np.meshgrid(np.arange(S_) - S_ / 2 + .5, np.arange(S_) - S_ / 2 + .5); d, i = cKDTree(xy(p[m])).query(np.c_[x.ravel(), y.ravel()], workers=-1)
    A = binary_opening(binary_fill_holes((((s < .5) & (v > .45))[i] & (d < 3)).reshape(S_, S_)), iterations=3); lb = label(A)[0]; c = lb[S_ // 2 - 25:S_ // 2 + 25, S_ // 2 - 25:S_ // 2 + 25]; A = gaussian_filter((lb == np.bincount(c[c > 0]).argmax()).astype(float), 4.) > .5; D = gaussian_filter(edt(~A) - edt(A), 1.2) - 2.
    f = lambda Q: map_coordinates(D, [np.clip(xy(Q)[:, 1] + S_ / 2 - .5, 0, S_ - 1), np.clip(xy(Q)[:, 0] + S_ / 2 - .5, 0, S_ - 1)], order=1); near = np.abs(f(p[m])) < 16; mm = np.zeros(len(p), bool); mm[np.nonzero(m)[0][near]] = True; k = np.ones(near.sum()) if calm is None else calm(p[mm])
    G3[mm] += slope(lambda Q: (lambda a: cord(a, 2.5) * .8 + dip(np.abs(a) - 4., 1.8, 1.3) + ss(2, -6, a) * 1.2)(f(Q)) * 1e-3, mm) * k[:, None]; keep[mm] *= .6
    a = f(p[mm]); cc = col[mm]; v, s = hsv(cc); teal = cc[:, 2] > cc[:, 0] * 1.02; ins = a < 0; bad = np.where(ins, (s > .4) | (v < .6) | teal, (s < .6) | (v < .3) | teal) & (np.abs(a) < 11); cc = np.where(bad[:, None], np.where(ins[:, None], CRM, YEL), cc)
    cc = mix(cc * (1 - .16 * np.exp(-(np.maximum(np.abs(a) - 2., 0) / 3.) ** 2))[:, None], TEAL, aa(np.abs(a) - 2.)); q = xy(p[mm]); cc = mix(cc, TEAL * 1.6, .5 * thread(a + 6.8, np.arctan2(q[:, 1], q[:, 0]) * np.median(np.hypot(q[:, 0], q[:, 1])))); col[mm] = mix(col[mm], cc, k)

KNIT = np.median(c0[np.isin(pid, (7, 8))], 0)
def evened(P, N, f, reach=.010, grid=.0025):      # a value the body holds at its few corners, without the kinks where its triangles meet: a plane laid through it round every point of the cloth. Gives the value and which way it rises
    pick = lambda q: np.unique(np.floor(P / q).astype(int), axis=0, return_index=True)[1]; a, k = pick(grid / 2), pick(grid); tree = cKDTree(P[a]); C = np.zeros((len(k), 4))
    for j, near in enumerate(tree.query_ball_point(P[k], 2.4 * reach, workers=-1)):
        q = a[near]; q = q[N[q] @ N[k[j]] > .2]; d = P[q] - P[k[j]]; w = np.exp(-(d * d).sum(1) / (2 * reach ** 2)); X = np.c_[np.ones(len(q)), d]; C[j] = np.linalg.solve((X * w[:, None]).T @ X + np.diag([1e-9, *[1e-7] * 3]), (X * w[:, None]).T @ f[q])
    d, i = cKDTree(P[k]).query(P, k=8, workers=-1); w = np.exp(-(d / grid) ** 2 / 1.5) * (np.einsum("nij,nj->ni", N[k][i], N) > .2) + 1e-12; w /= w.sum(1)[:, None]; c = C[i]; return (w * (c[:, :, 0] + np.einsum("nij,nij->ni", c[:, :, 1:], P[:, None] - P[k][i]))).sum(1), (w[:, :, None] * c[:, :, 1:]).sum(1)

def gusset(i, side, ribs=5):
    """A knitted ring round her armhole that opens and closes like a bellows (Gary, 28 Dec 2026: "Perhaps the suit armpit area needs an extra thing like a buffer for deformations", "Shoulder area too"). Its ribs run along
    the armhole, where shoulder.py lets the cloth go over from the trunk (0) to the sleeve (1): reaching pulls them apart, letting go closes them. Under the arm it is broad and lies on the seam; over the shoulder it is
    narrower and lies nearer to the neck, between the strap and the white patch. w: across it, -1 .. 1"""
    t = g[:, i]; ring = (pid == SUIT) & (np.abs(t - .5) < .06); low, top = np.percentile(p[ring][:, 1], [1, 99]); mid = np.median(p[ring & (p[:, 1] < low + .03)][:, 2]); m = (pid == SUIT) & (t > .001) & (t < .995); t, D = evened(p[m], n[m], t[m]); y, z = (low + top) / 2 - p[m][:, 1], p[m][:, 2] - mid
    round_ = np.arctan2(z, y); r2 = np.maximum(y * y + z * z, 1e-4); far = np.abs(round_); R = np.stack([0 * y, z / r2, y / r2], 1) * np.sign(round_)[:, None]; mean = lambda f: RING[0][0] + (RING[1][0] - RING[0][0]) * ss(*RING[2], f); half = lambda f: RING[0][1] + (RING[1][1] - RING[0][1]) * ss(*RING[2], f); h = 1e-3
    w = (t - mean(far)) / half(far); D = D / half(far)[:, None] - R * ((mean(far + h) - mean(far - h)) / (2 * h) / half(far) + w * (half(far + h) - half(far - h)) / (2 * h) / half(far))[:, None]; D -= n[m] * (D * n[m]).sum(1)[:, None]; fast = np.maximum(np.linalg.norm(D, axis=1), 12.)
    out = (np.abs(w) - 1) / fast * 1000; on = aa(out - .3); turn = w * np.pi * ribs; rib = np.cos(turn); lie = ss(0, -4, out)
    G3[m] = G3[m] * (1 - on * ss(-0., -1., out))[:, None] + D * (-.0009 * np.sin(turn) * np.pi * ribs * lie * on)[:, None] + D / fast[:, None] * (np.sign(w) * 1.1 * out / 1.7 ** 2 * 2 * np.exp(-(out / 1.7) ** 2))[:, None]      # and the sewn furrow round it
    keep[m] *= 1 - on; cc = col[m]; cc = mix(cc, KNIT * 1.12 * (1 - .22 * (1 - rib) / 2)[:, None], on); cc = cc * (1 - .20 * np.exp(-(out / 1.6) ** 2))[:, None]; col[m] = mix(cc, THREAD, .7 * thread(out - 3.2, round_ * 62.))
RING = (.5, .16), (.185, .098), (.9, 2.1)      # where on that way its middle lies and its half breadth: under the arm, over the shoulder; and from where to where, in radians from the lowest point, the one becomes the other

def all_():
    bend = lambda a, v: -.5 + np.exp(-((v - .055) / .03) ** 2) * np.clip(.2 + np.sin(a * 3 + 1.) * np.sin(a * 2), 0, 1.2) + np.exp(-((v - .145) / .03) ** 2) * np.clip(.2 + np.sin(a * 3 - 1.) * np.sin(a * 2 + .6), 0, 1.2)
    cloth(pid == JACKET, lambda Q: (trunk(Q), .92 - Q[:, 1]), 980, .195, (.015, .105, .185), 211, big=bend, amp=.95, gathers=(13, 9))
    cloth((pid == SUIT) & (g.sum(1) < .45) & (p[:, 1] > .925), lambda Q: (trunk(Q), 1.24 - Q[:, 1]), 940, .32, (.09, .21, .30), 223, calm=off_strap, amp=.9)
    for i, sd in enumerate("lr"):
        L = [np.array(BONES[b + "_" + sd]["o"], float) for b in ARM]; f = lambda Q, L=L, s=(-1 if sd == "l" else 1): (lambda t: (t[1] * s, t[0]))(along(Q, L)); cloth((pid == SUIT) & (g[:, i] > .55), f, 350, .392, ARM_LINES, 231 + i * 10, calm=lambda P, f=f: ss(.02, .05, f(P)[1]), amp=.95, gathers=(15, 10))
    v, s = hsv(c0); white = (pid == SUIT) & (s < .5) & (v > .45)
    for sd in (-1, 1): k = white & (p[:, 0] * sd > .12) & (p[:, 0] * sd < .25) & (p[:, 1] > 1.09) & (p[:, 1] < 1.21); patch(p[k].mean(0), n[k].mean(0), .10, .2, .04)
    k = white & (np.abs(p[:, 0]) < .05) & (p[:, 1] > .94) & (p[:, 1] < 1.16) & (p[:, 2] < -.03); patch((0, (p[k][:, 1].min() + p[k][:, 1].max()) / 2, p[k][:, 2].mean()), (0, 0, -1), .17, .1, .08, calm=off_strap)
    for i, side in enumerate(("_l", "_r")): gusset(i, side)
