"""Jacket, chest and sleeves: their sewn lines in the same hand as the trousers', and clean piping round the white patches."""
import json
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components as components
from scipy.spatial import cKDTree
from scipy.special import ndtri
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

class Edge:
    """The edge of a patch, read from the paint and smoothed ON the cloth: f(places) = mm outside it, 14 at most. Measured flat, straight from the front, the piping got three times as broad and ragged wherever her shoulder turns away (2 Jan 2027)."""
    def __init__(s, m, ins, skip, seed, first=3., then=5.):      # mm: how much is smoothed, in two goes; skip: the old line's ink says nothing; seed: a place inside
        P = p[m]; s.lo = P.min(0) - .03; s.n = np.ceil((P.max(0) + .03 - s.lo) * 1000).astype(int) + 1; s.s = then; k, i = np.unique(np.ravel_multi_index(np.floor((P - s.lo) * 1000 + .5).astype(int).T, s.n), return_index=True); s.at = P[i]
        def fld(val, wt, sg): A, B = np.zeros((2, s.n.prod()), np.float32); A[k] = val * wt; B[k] = wt; return [gaussian_filter(q.reshape(s.n), sg, truncate=3.5) for q in (A, B)]
        A, B = fld(ins[i].astype(float), (~skip[i]).astype(float), first); b = s.read(B, s.at); w = np.where(b < 1e-7, ins[i], s.read(A, s.at) / np.maximum(b, 1e-9)) > .5; j = np.nonzero(w)[0]; t = cKDTree(s.at[j]).query_pairs(.0025, output_type="ndarray"); l = components(coo_matrix((np.ones(len(t)), (t[:, 0], t[:, 1])), (len(j),) * 2), False)[1]
        s.w = np.zeros(len(w), bool); s.w[j[l == np.bincount(l[np.linalg.norm(s.at[j] - seed, axis=1) < .025]).argmax()]] = True; s.A, s.B = fld(s.w.astype(float), 1., then)
    def read(s, F, Q): return map_coordinates(F, ((Q - s.lo) * 1000).T, order=1, mode="nearest")
    def __call__(s, Q): return -s.s * ndtri(np.clip(s.read(s.A, Q) / np.maximum(s.read(s.B, Q), 1e-9), 2e-4, 1 - 2e-4))
    def round(s, Q, B=240):      # mm once round it, for the stitches
        c = s.at[np.abs(s(s.at)) < .8]; o = s.at[s.w].mean(0); e = np.linalg.svd(c - c.mean(0), full_matrices=False)[2]; b = ((np.arctan2((c - o) @ e[1], (c - o) @ e[0]) / (2 * np.pi) + .5) * B).astype(int) % B; n_ = np.bincount(b, minlength=B); h = n_ > 0; q = np.arange(B)
        ring = gaussian_filter(np.stack([np.interp(q, q[h], np.bincount(b, c[:, j], B)[h] / n_[h], period=B) for j in range(3)], 1), (2, 0), mode="wrap"); ring = np.stack([np.interp(np.arange(8 * B) / 8, np.arange(B + 1), np.r_[r, r[:1]]) for r in ring.T], 1); return (np.r_[0, np.cumsum(np.linalg.norm(np.diff(ring, axis=0), axis=1))] * 1000)[cKDTree(ring).query(Q, workers=-1)[1]]

def patch(cen, rad, calm=None, W=2.):      # cen, rad: a ball with the patch in it; W: half the piping, mm
    m = (pid == SUIT) & (np.linalg.norm(p - cen, axis=1) < rad); cc = c0[m]; v, s = hsv(cc); white = (s < .5) & (v > .45); q = p[m][white]; f = Edge(m, white, cc[:, 2] > cc[:, 0] * 1.02, q[np.argmin(np.linalg.norm(q - cen, axis=1))]); mm = np.zeros(len(p), bool); mm[np.nonzero(m)[0][np.abs(f(p[m])) < 14]] = True; a = f(p[mm]); k = np.ones(len(a)) if calm is None else calm(p[mm])
    G3[mm] += slope(lambda Q: (lambda a: cord(a, W + .5) * .8 + dip(np.abs(a) - W - 2., 1.8, 1.3) + ss(2, -6, a) * 1.2)(f(Q)) * 1e-3, mm) * k[:, None]; keep[mm] *= .6
    cc = col[mm]; v, s = hsv(cc); teal = cc[:, 2] > cc[:, 0] * 1.02; ins = a < 0; green = cc[:, 1] / np.maximum(cc[:, 0], 1e-4); bad = np.where(ins, (s > .4) | (v < .6) | teal | (green > .98), (s < .6) | (v < .3) | teal | (green > .54) | (cc[:, 2] > .03 * cc[:, 0])) & (np.abs(a) < 13.5); cc = np.where(bad[:, None], np.where(ins[:, None], CRM, YEL), cc)
    cc = mix(cc * (1 - .16 * np.exp(-(np.maximum(np.abs(a) - W, 0) / 3.) ** 2))[:, None], TEAL, aa(np.abs(a) - W, .6)); cc = mix(cc, TEAL * 1.6, .5 * thread(a + 6.8, f.round(p[mm]))); col[mm] = mix(col[mm], cc, k)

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
    for sd in (-1, 1): k = white & (p[:, 0] * sd > .12) & (p[:, 0] * sd < .25) & (p[:, 1] > 1.09) & (p[:, 1] < 1.21); patch(p[k].mean(0), .13)
    k = white & (np.abs(p[:, 0]) < .05) & (p[:, 1] > .94) & (p[:, 1] < 1.16) & (p[:, 2] < -.03); patch((0, (p[k][:, 1].min() + p[k][:, 1].max()) / 2, p[k][:, 2].mean()), .17, calm=off_strap)
    for i, side in enumerate(("_l", "_r")): gusset(i, side)
