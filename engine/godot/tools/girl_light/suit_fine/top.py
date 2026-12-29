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

def cloth(m, where, mm_round, long, lines, seed, calm=None, big=None, amp=1.0, gathers=(17, 13), lift=None):      # where(P) -> way round (-pi..pi), way down in m; lift: how much further down each texel counts, so that its lines run calmly under the arm
    W, H = mm_round, int(long * 1000); V = (np.arange(H)[:, None] + .5) / 1000 * np.ones((1, W)); U = np.arange(W) - W / 2; blur = lambda F, k: gaussian_filter(F, k, mode=("nearest", "wrap"))
    z = soft((H, W), (40, 9), seed) + .6 * soft((H, W), (40, 26), seed + 2); far = np.clip(gathers[0] + gathers[1] * z, 6, 46); much = np.clip(.62 + .45 * soft((H, W), (30, 15), seed + 3), .05, 1.3); wn = 1 + .22 * soft((H, W), (8, 11), seed + 4); e = np.full((H, W), -.45); wl = np.full((H, W), 15.); h = np.zeros((H, W))
    for i, l in enumerate(lines): r = (V - l) * 1000; d = np.abs(r); q = np.roll(far, i * 97, 1); q = np.where(r > 0, q, np.roll(q, 31, 1)); e = np.maximum(e, 1.7 * np.roll(much, i * 61, 1) * np.exp(-(d / q) ** 2) - .45); wl = np.minimum(wl, 9 + .30 * np.minimum(d, 40)); h += dip(d, 2.6, 1.5)
    e[[0, 1, -1, -2]] = -1; q = grow(e, np.clip(wl * wn, 8, 26), np.full((H, W), 1.2), np.zeros((H, W)), seed + 1); h += SMALL * amp * (.92 * q - .18 * q * q * np.exp(-q * q))
    if big is not None: q = grow(big(U[None] * 2 * np.pi / W, V), np.clip(36 + 7 * soft((H, W), (30, 45), seed + 7), 24, 55), np.zeros((H, W)), np.full((H, W), .22), seed + 9, T=26); h += .8 * BIG * (q - .22 * q * q)
    read = lambda F, a, v: map_coordinates(wrap(F), [np.clip(v * 1000 - .5, 0, H - 1), np.mod(a / (2 * np.pi) * W + W / 2, W) + 2], order=1, mode="nearest"); lift = np.zeros(len(p)) if lift is None else lift; a, v = where(p[m]); v = v + lift[m]; on = (v > .002) & (v < long - .002); mm = np.zeros(len(p), bool); mm[np.nonzero(m)[0][on]] = True; a, v = a[on], v[on]; k = np.ones(on.sum()) if calm is None else calm(p[mm])
    G3[mm] += slope(lambda Q: (lambda t: read(h, t[0], t[1] + lift[mm]))(where(Q)) * 1e-3, mm) * k[:, None]; keep[mm] *= 1 - .55 * k; cc = col[mm]; full = hsv(cc)[1]; teal = cc[:, 2] > cc[:, 0] * 1.15; va = np.clip(read(blur(h, 5) - h, a, v) / 1.6, -1, 1.4) * k; new = deeper(cc, np.clip(va, 0, 1.4) * DYE) * (1 + .05 * np.clip(-va, 0, 1))[:, None]
    near = np.min([np.abs((q - l) * 1000) for l in lines for q in (v, v - lift[mm])], 0); new = np.where(((full > .6) & ~teal)[:, None], new * np.power(np.clip(YEL / np.maximum(cc, 1e-4), .5, 4.), (.65 * np.exp(-(near / 7.) ** 2) * k)[:, None]), new)      # the old line's dark red ink goes, the furrow makes its own shade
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

KNIT = np.median(c0[pid == 9], 0) * 1.06      # her collar's colour
DEEP, RIM, ROLL, FADE = 5., .9, 10., 28.      # mm: how deep the panel's seam lies, how far the padding beside it stands up, how far from the seam it has risen, where it is level again
def lies(o):      # how high the cloth lies, mm, at o mm outside the panel's seam (inside: negative): the padding rolls down into the seam, the knitted cloth comes up out of it a little and stays lower
    return np.where(o < 0, -DEEP + 2.4 * (1 - np.exp(np.minimum(o, 0) / 3.)), -DEEP + (DEEP + RIM) * np.sin(np.pi / 2 * np.clip(o / ROLL, 0, 1)) - RIM * ss(ROLL, FADE, o))
def seam(k, w, x):      # the panel k laid flat is an almond, w its breadth, x its length, both 1 at the seam. mm outside the seam; mm along it, and once round; how these two grow with w and x; 1 at the almond's two ends
    b, l = PANEL[k]["size"]; q = np.linspace(-np.pi, np.pi, 20001); B, L_ = b * np.sin(q), l * np.cos(q); s = np.r_[0, np.cumsum(np.hypot(np.diff(B), np.diff(L_)))]; d, i = cKDTree(np.c_[B, L_]).query(np.c_[w * b, x * l], workers=-1); y = np.c_[np.sin(q) / b, np.cos(q) / l][i]; y /= np.linalg.norm(y, axis=1)[:, None]
    return ((w * b - B[i]) * y[:, 0] + (x * l - L_[i]) * y[:, 1], s[i], s[-1], np.c_[y[:, 0] * b, y[:, 1] * l], np.c_[y[:, 1] * b, -y[:, 0] * l], lambda a: np.abs(np.cos(np.interp(a, s, q))))
def gusset(i, side, ribs=7):
    """A knitted panel under the arm that opens and closes like a bellows (Gary, 28 Dec 2026: "Perhaps the suit armpit area needs an extra thing like a buffer for deformations"; of a ring all round the armhole: "Yes, but without the ring").
    Its ribs run along the armhole, where shoulder.py lets the cloth go over from the trunk to the sleeve: reaching pulls them apart, letting go closes them. It is a piece of cloth of its own (panel.py), an almond with the seam as its long axis. w: across it, -1 .. 1; r: along it, 0 at the lowest point
    It was only drawn on the cloth and read as a sticker (29 Dec 2026): sewn in, it lies lower than the padding, which rolls down to it all round and puckers where the thread holds it (lies(); sunk.py moves the cloth itself by the same)."""
    K = at(M["KNIT%d" % i].astype(float)); m = (pid == SUIT) & (K[:, 4] > .999) & (np.abs(K[:, 0]) < 2.6) & (np.abs(K[:, 1]) < panel.FAR * 1.28); w, r, fast, slow = K[m, :4].T; fast = np.maximum(fast, 12.); run = at(M["RUN%d" % i].astype(float))[m].astype(float); run -= n[m] * (run * n[m]).sum(1)[:, None]; run /= np.maximum(np.linalg.norm(run, axis=1), 1e-6)[:, None]; D = np.cross(n[m], run) * fast[:, None]
    by = lambda F, k: F * k[:, None]; x = r / panel.FAR; X = by(run, slow / panel.FAR); o, a, once, do, da, tip = seam(i, w, x); on = aa(o - .3); out = o > 0; E, A = ((by(D, q[:, 0]) + by(X, q[:, 1])) / 1000 for q in (do, da)); E, A = (by(q, 1 / np.maximum(np.linalg.norm(q, axis=1), .5)) for q in (E, A))
    # the padding is longer than the thread that holds it: puckers grown on a flat chart of the cloth round the seam, one row for each mm away from it
    W, H = int(once), 60; a = a * W / once; O = np.arange(H)[:, None] + .5; z = soft((H, W), (40, 9), 301 + i) + .6 * soft((H, W), (40, 26), 303 + i); far = np.clip(17 + 12 * z, 7, 42) * (1 - .55 * tip(np.arange(W) + .5)[None] ** 6); much = np.clip(.75 + .45 * soft((H, W), (30, 15), 305 + i), .15, 1.4); h = grow(1.7 * much * np.exp(-(O / far) ** 2) - .45, np.clip((10 + .34 * np.minimum(O, 40)) * (1 + .2 * soft((H, W), (8, 11), 307 + i)), 8, 28), np.full((H, W), 1.2), np.zeros((H, W)), 309 + i); h = 1.35 * SMALL * (h - .2 * h * h * np.exp(-h * h)) * ss(.5, 6, O)
    read = lambda F, a, o: map_coordinates(wrap(F), [np.clip(o - .5, 0, H - 1), np.mod(a, W) + 2], order=1, mode="nearest"); aw, ao = (read(h, a + .5, o) - read(h, a - .5, o)), (read(h, a, o + .5) - read(h, a, o - .5))
    # the knitted ribs: round, with a narrow valley between them, and they go under at the seam; in the valleys the same small stitches as on her collar
    turn = w * np.pi * ribs; f = lambda t: (np.sin(t / 2) ** 2 + .015) ** .5; rib = f(turn); lie = ss(-.5, -5, o); RIB = 2.4; row = np.floor(turn / (2 * np.pi) + .5); knit = .5 + .5 * np.cos(2 * np.pi * (r / np.maximum(np.abs(slow), 1.) * 1000 / 6.5 + .5 * np.mod(row, 2)))
    calm = ss(4, 16, o)      # near the seam the cloth's other folds give way to these
    G3[m] = by(G3[m], calm) + by(E, (lies(o + .1) - lies(o - .1)) / .2) + by(D, 1e-3 * RIB * (f(turn + .02) - f(turn - .02)) / .04 * np.pi * ribs * lie * on) + by(A, aw * out) + by(E, ao * out)
    keep[m] *= calm; cc = col[m]; cc = mix(cc, KNIT * (1.34 - .50 * np.clip(1 - rib, 0, 1) ** 1.4 - .22 * knit * ss(.55, .10, rib))[:, None], on); fold = np.clip(read(gaussian_filter(h, 5, mode=("nearest", "wrap")) - h, a, o) / 1.5, -1, 1.4) * out
    cc = deeper(cc, np.clip(fold, 0, 1.4) * .6 * DYE + .35 * np.exp(-(o / 4.) ** 2) * out) * (1 + .05 * np.clip(-fold, 0, 1))[:, None] * (1 - .50 * np.exp(-(o / 2.6) ** 2) - .20 * np.exp(-np.maximum(-o, 0) / 6.) * on)[:, None]      # the shade down in the seam: brown, not red, or it looks like a cut
    col[m] = mix(cc, THREAD, .8 * thread(o - 7.6, a) * out)

def all_():
    P0 = M["POSITION"][:M["FIRST"].max() + 1].astype(float)
    bend = lambda a, v: -.5 + np.exp(-((v - .055) / .03) ** 2) * np.clip(.2 + np.sin(a * 3 + 1.) * np.sin(a * 2), 0, 1.2) + np.exp(-((v - .145) / .03) ** 2) * np.clip(.2 + np.sin(a * 3 - 1.) * np.sin(a * 2 + .6), 0, 1.2)
    cloth(pid == JACKET, lambda Q: (trunk(Q), .92 - Q[:, 1]), 980, .195, (.015, .105, .185), 211, big=bend, amp=.95, gathers=(13, 9))
    cloth((pid == SUIT) & (g.sum(1) < .45) & (p[:, 1] > .925), lambda Q: (trunk(Q), 1.24 - Q[:, 1]), 940, .32, (.09, .21, .30), 223, calm=off_strap, amp=.9, lift=-evened(0, P0[:, 1]) - evened(1, P0[:, 1]))
    for i, sd in enumerate("lr"):
        L = [np.array(BONES[b + "_" + sd]["o"], float) for b in ARM]; f = lambda Q, L=L, s=(-1 if sd == "l" else 1): (lambda t: (t[1] * s, t[0]))(along(Q, L)); cloth((pid == SUIT) & (g[:, i] > .55), f, 350, .392, ARM_LINES, 231 + i * 10, calm=lambda P, f=f: ss(.02, .05, f(P)[1]), amp=.95, gathers=(15, 10), lift=evened(i, f(P0)[1]))
    v, s = hsv(c0); white = (pid == SUIT) & (s < .5) & (v > .45)
    for sd in (-1, 1): k = white & (p[:, 0] * sd > .12) & (p[:, 0] * sd < .25) & (p[:, 1] > 1.09) & (p[:, 1] < 1.21); patch(p[k].mean(0), n[k].mean(0), .10, .2, .04)
    k = white & (np.abs(p[:, 0]) < .05) & (p[:, 1] > .94) & (p[:, 1] < 1.16) & (p[:, 2] < -.03); patch((0, (p[k][:, 1].min() + p[k][:, 1].max()) / 2, p[k][:, 2].mean()), (0, 0, -1), .17, .1, .08, calm=off_strap)
    for i, side in enumerate(("_l", "_r")): gusset(i, side)
