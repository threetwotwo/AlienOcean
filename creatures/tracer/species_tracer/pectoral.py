"""Side-view pectoral fin outline from the photo: a by-eye seed outline snapped to the fin's own margin.

A pectoral that lies on the flank is inside the body silhouette, so the segmentation mask that gives the pelvic fin's outline
(autotrace cuts it from the mask edge) cannot see it. Here the fin's margin is found from the photo's colour instead:

 1. seed = a closed outline read by eye in photo % (upper root -> leading edge -> tip -> trailing margin -> lower root), plus
    the root points it starts and ends on. The root (upper root to lower root) is where the fin leaves the body: it is kept as
    read, sampled along the seed's own root line, never snapped (on most photos the root is under the gill cover's shadow).
 2. inside / outside colour: pixels of the seed shrunk by SHRINK of the fin's width vs a ring just outside it. A Fisher
    discriminant on smoothed Lab colour gives every pixel a fin-likeness (inside mean 1, outside mean 0).
 3. the free edge (root top round the tip to root bottom) is resampled to N stations; at each station the margin is searched
    along the outward normal within +-BAND of the fin's length. Edge strength = the drop of fin-likeness across the normal plus
    a share of the plain grey gradient. Dynamic programming picks one offset per station with a smoothness cost, root ends
    pinned (and the tip, when given, kept within TIP_HOLD).
 4. result: >= 20 points (default 40) from upper root round the tip to lower root, the base line root to root, and a report:
    root length, tip, mean edge strength along the result against the seed (a margin the colour does not show is reported as
    weak, never passed silently).

No per-photo settings and no species names: one rule for every fin. Coordinates in and out are photo % (as the trace).
"""
import json, os, sys
import numpy as np

N = 40          # stations on the free edge
BAND = 0.12     # search half-width, share of root-to-tip length
SMOOTH = 0.6    # DP cost per (pixel step between neighbour stations)^2, in units of edge strength
TIP_HOLD = 0.04 # the tip station may move at most this share of the fin length
SHRINK = 0.25
GREY_W = 0.35   # share of grey gradient in the edge strength
MIN_POINTS = 20
ROOT_MIN = 0.04  # share of SL: the shortest pectoral root written (the coarse by-eye straps had 3.5-3.9 %)


def _lab(img):
    import cv2
    return cv2.cvtColor(img.astype(np.uint8), cv2.COLOR_RGB2LAB).astype(np.float32)


def _resample(P, n):
    P = np.asarray(P, float); s = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]
    t = np.linspace(0, s[-1], n); return np.c_[np.interp(t, s, P[:, 0]), np.interp(t, s, P[:, 1])]


def _poly_mask(shape, P):
    import cv2
    m = np.zeros(shape, np.uint8); cv2.fillPoly(m, [np.round(P).astype(np.int32)], 1); return m.astype(bool)


def _sample(A, P):
    """bilinear sample of a 2-D array at pixel points (x, y)."""
    import cv2
    P = np.asarray(P, np.float32)
    return cv2.remap(A.astype(np.float32), P[..., 0], P[..., 1], cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)


def retrace(img, seed_pc, tip_pc=None, n=N, band=BAND, smooth=SMOOTH):
    """img = RGB array; seed_pc = closed by-eye outline in photo % from upper root round the tip to lower root (root ends are its
    first and last points). Returns dict(edge (photo %), base_line, report)."""
    import cv2
    H, W = img.shape[:2]; sc = np.array([W / 100, H / 100])
    S = np.asarray(seed_pc, float) * sc
    r0, r1 = S[0], S[-1]; rootmid = (r0 + r1) / 2
    tip = np.asarray(tip_pc, float) * sc if tip_pc is not None else S[np.argmax(np.hypot(*(S - rootmid).T))]
    L = float(np.hypot(*(tip - rootmid)))
    sig = max(0.8, 0.006 * L)
    lab = cv2.GaussianBlur(_lab(img), (0, 0), sig)
    # fin-likeness: Fisher discriminant inside the shrunk seed vs a ring outside it
    closed = np.vstack([S, S[:1]])
    m_in = _poly_mask((H, W), closed)
    wpx = max(2.0, np.sqrt(m_in.sum() / max(L, 1)))                      # mean width of the seed
    k_in = max(1, int(SHRINK * wpx)); k_out = max(2, int(0.6 * wpx))
    inner = cv2.erode(m_in.astype(np.uint8), np.ones((2 * k_in + 1,) * 2, np.uint8)).astype(bool)
    if inner.sum() < 20: inner = m_in
    ring = cv2.dilate(m_in.astype(np.uint8), np.ones((2 * k_out + 1,) * 2, np.uint8)).astype(bool) & ~cv2.dilate(
        m_in.astype(np.uint8), np.ones((3, 3), np.uint8)).astype(bool)
    # the ring across the root is body/gill cover, not "outside the fin's free edge": drop the part behind the root line
    yy, xx = np.mgrid[0:H, 0:W]; rd = r1 - r0; nr = np.array([rd[1], -rd[0]]) / (np.hypot(*rd) + 1e-9)
    if np.dot(tip - rootmid, nr) < 0: nr = -nr
    ring &= ((xx - rootmid[0]) * nr[0] + (yy - rootmid[1]) * nr[1]) > 0
    A, B = lab[inner], lab[ring]
    Sw = np.cov(A.T) + np.cov(B.T) + np.eye(3) * 1.0
    w = np.linalg.solve(Sw, A.mean(0) - B.mean(0))
    proj = lab @ w; a, b = A.mean(0) @ w, B.mean(0) @ w
    fin = (proj - b) / (a - b + 1e-9)
    grey = cv2.GaussianBlur(cv2.cvtColor(img.astype(np.uint8), cv2.COLOR_RGB2GRAY).astype(np.float32), (0, 0), sig)
    gx, gy = cv2.Sobel(grey, cv2.CV_32F, 1, 0) / 8, cv2.Sobel(grey, cv2.CV_32F, 0, 1) / 8
    gmag = np.hypot(gx, gy); gmag /= (np.percentile(gmag[ring | m_in], 95) + 1e-9)
    # stations on the free edge, outward normals
    P = _resample(S, n); itip = int(np.argmin(np.hypot(*(P - tip).T))); P[itip] = tip
    tg = np.gradient(P, axis=0); nv = np.c_[tg[:, 1], -tg[:, 0]]; nv /= np.hypot(*nv.T)[:, None] + 1e-9
    cen = S.mean(0)
    flip = ((P - cen) * nv).sum(1) < 0
    if flip.sum() > n / 2: nv = -nv
    Bpx = max(2.0, band * L); offs = np.arange(-Bpx, Bpx + 0.5, 0.5); h = max(1.0, 0.5 * sig)
    pts = P[:, None, :] + offs[None, :, None] * nv[:, None, :]
    f_in = _sample(fin, pts - h * nv[:, None, :]); f_out = _sample(fin, pts + h * nv[:, None, :])
    gm = _sample(gmag, pts)
    E = np.clip(f_in - f_out, -1, 2) + GREY_W * gm                       # (n, k) edge strength
    E[0, :] = -1e3; E[-1, :] = -1e3
    z = np.argmin(np.abs(offs)); E[0, z] = E[-1, z] = 0                  # root ends pinned
    hold = np.abs(offs) > TIP_HOLD * L; E[itip, hold] = -1e3
    cost = -E; k = len(offs); D2 = smooth * (offs[:, None] - offs[None, :]) ** 2
    acc = cost[0].copy(); back = np.zeros((n, k), int)
    for i in range(1, n):
        tot = acc[:, None] + D2; back[i] = np.argmin(tot, 0); acc = tot[back[i], np.arange(k)] + cost[i]
    j = int(np.argmin(acc)); path = [j]
    for i in range(n - 1, 0, -1): j = back[i, j]; path.append(j)
    path = path[::-1]; d = offs[path]
    Q = P + d[:, None] * nv
    strength = float(np.mean(E[np.arange(1, n - 1), np.array(path[1:-1])]))
    seed_strength = float(np.mean(E[1:-1, z]))
    Qpc = Q / sc
    report = dict(points=len(Qpc), root_len_pc=float(np.hypot(*(Qpc[0] - Qpc[-1]))), tip_pc=[round(float(v), 2) for v in Qpc[itip]],
                  strength=round(strength, 3), seed_strength=round(seed_strength, 3),
                  moved_px=dict(mean=round(float(np.abs(d).mean()), 2), max=round(float(np.abs(d).max()), 2)),
                  fisher_sep=round(float((a - b) / np.sqrt(np.var(A @ w) + np.var(B @ w) + 1e-9)), 2))
    r2 = lambda Pl: [[round(float(x), 2), round(float(y), 2)] for x, y in Pl]
    return dict(edge=r2(Qpc), base_line=r2([Qpc[0], (Qpc[0] + Qpc[-1]) / 2, Qpc[-1]]), tip=r2([Qpc[itip]])[0], report=report)


def shape_flags(edge, SL, min_points=MIN_POINTS):
    """why a pectoral side outline (record units, upper root round the tip to lower root) is not a fin outline worth writing:
    coarse (fewer than min_points), a short root (under ROOT_MIN of SL, or under a quarter of the fin's widest width) or a strap
    (a long blade of about even width: widths at 20..80 % of the length vary by under 20 %, no taper toward the tip, and the
    fin is over 4 times as long as it is wide; a rounded paddle fin of even width is not a strap). [] = fine.
    A tip in the wrong place cannot be seen from the outline alone: the check picture (overlay.pectoral_overlay) shows it."""
    e = np.asarray(edge, float); out = []
    if len(e) < min_points: out.append(f'coarse: {len(e)} points (< {min_points})')
    if len(e) < 4: return out
    r0, r1 = e[0], e[-1]; mid = (r0 + r1) / 2; root = float(np.hypot(*(r0 - r1)))
    i = int(np.argmax(np.hypot(*(e - mid).T))); tip = e[i]; ax = tip - mid; Lf = float(np.hypot(*ax))
    if Lf <= 0: return out + ['degenerate']
    ax /= Lf; nx = np.array([-ax[1], ax[0]])
    up, lo = e[:i + 1], e[i:]                                            # the two sides of the fin
    t = lambda S: (S - mid) @ ax; s = lambda S: (S - mid) @ nx
    def side(S, tt):
        a, b = t(S), s(S); o = np.argsort(a); return np.interp(tt, a[o], b[o])
    tt = np.linspace(0.2, 0.8, 7) * Lf
    wd = np.abs(side(up, tt) - side(lo, tt))
    wmax = float(np.abs(side(up, np.linspace(0.02, 0.98, 49) * Lf) - side(lo, np.linspace(0.02, 0.98, 49) * Lf)).max())
    if root < ROOT_MIN * SL: out.append(f'short root: {root:.1f} units ({root / SL:.1%} SL < {ROOT_MIN:.0%})')
    elif root < 0.25 * wmax: out.append(f'short root: {root:.1f} units, under a quarter of the widest width {wmax:.1f}')
    if wd.mean() > 0 and (wd.max() - wd.min()) / wd.mean() < 0.2 and wd[-1] > 0.8 * wd[0] and Lf > 4 * wd.mean():
        out.append(f'strap: width {wd.min():.1f}-{wd.max():.1f} units from 20 to 80 % of the length, no taper')
    return out


def main(argv=None):
    """python -m species_tracer.pectoral SEEDS.json OUT_DIR
    SEEDS.json = {"rows": [{"name", "photo", "seed": [[x %, y %]..], "tip"?: [x %, y %]}]}; writes OUT_DIR/<name>.json."""
    from PIL import Image
    a = sys.argv[1:] if argv is None else argv
    R = json.load(open(a[0])); os.makedirs(a[1], exist_ok=True)
    for r in R['rows']:
        img = np.asarray(Image.open(r['photo']).convert('RGB'))
        res = retrace(img, r['seed'], r.get('tip'))
        res.update(photo=r['photo'], seed=r['seed'], seed_note=r.get('note'))
        json.dump(res, open(os.path.join(a[1], r['name'] + '.json'), 'w'), indent=1)
        print(r['name'], res['report'], flush=True)


if __name__ == '__main__': main()
