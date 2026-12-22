"""Bedforms 0.1.0 (sand thread, 18 Dec 2026): crescent sand waves added to the floor builder's sand surface.

Why (plans/sand/r2d/FABLE_METHOD.md): under water the sun stays near vertical, so sand relief painted into the shading tops out near 2-3 %
brightness and the caustic net hides it. Sand form that reads at 5-15 m must be geometry. Bedforms are FINITE crescents, not wave families
(sine families read as straight bands: look thread a47, sand r2d):
  - crest 2-6 m long, curved (barchanoid: horns down-current; linguoid: horns up-current), 5-12 cm high
  - stoss (up-current) face 6-8 deg, lee (slip) face 25-30 deg
  - Poisson-disc centres in a space stretched along the mean current: ~1.5 m apart along it (a stoss + lee length, so one form's toe
    meets the next one's crest) and ~3 m across; axis = local current +-25 deg, amplitude jitter
  - ~35 % bare flats (low-frequency mask); none on thin veneer (t), none at slack or scouring speeds (sp)
  - fade to 0 within 0.6 m of rock (the builder owns scour moats)
Overlapping crescents join by max, not sum (two forms never stack into a double-height ridge).

Interface (floor17.py calls it; the builder clips z = max(B, S + h) and runs the repose slump after):
  bedforms(s, N, sp, vx, vy, t, d_rock, res, rng) -> h   (same shape as the inputs, metres)
  s      distance along the current (m); used to break crest alignment between neighbours
  N      streamline streak noise (unit std on water, 0 on rock); wobbles each crest
  sp     speed / free stream;  vx, vy  flow components;  t  sand thickness before bedforms (m);  d_rock  distance to rock (m)
  res    cell size (m);  rng  numpy Generator
Arrays are indexed [row = y, col = x], cell (i, j) centre at (j*res, i*res).
"""
import numpy as np

P = dict(spacing_u=1.5, spacing_w=3.0, crest_len=(2.0, 6.0), height=(0.05, 0.12), stoss_deg=(6.0, 8.0), lee_deg=(25.0, 30.0),
         turn_deg=25.0, bare=0.35, bare_scale=9.0, rock_fade=0.6, t_lo=0.03, t_hi=0.15, sp_lo=0.30, sp_hi=0.60,
         sp_flat=1.8, linguoid=0.3, curve=0.35, crest_wobble=0.12)


def _poisson(w, h, r, rng, k=20):
    """Bridson Poisson-disc samples in [0,w)x[0,h), min distance r."""
    cs = r / np.sqrt(2.0); gw, gh = int(np.ceil(w / cs)), int(np.ceil(h / cs))
    grid = -np.ones((gh, gw), int); pts = []; act = []
    p0 = np.array([rng.uniform(0, w), rng.uniform(0, h)]); pts.append(p0); act.append(0)
    grid[int(p0[1] / cs), int(p0[0] / cs)] = 0
    while act:
        a = act[rng.integers(len(act))]; found = False
        for _ in range(k):
            ang = rng.uniform(0, 2 * np.pi); rad = rng.uniform(r, 2 * r)
            q = pts[a] + rad * np.array([np.cos(ang), np.sin(ang)])
            if not (0 <= q[0] < w and 0 <= q[1] < h): continue
            gx, gy = int(q[0] / cs), int(q[1] / cs); ok = True
            for yy in range(max(gy - 2, 0), min(gy + 3, gh)):
                for xx in range(max(gx - 2, 0), min(gx + 3, gw)):
                    m = grid[yy, xx]
                    if m >= 0 and np.sum((pts[m] - q) ** 2) < r * r: ok = False; break
                if not ok: break
            if ok:
                pts.append(q); act.append(len(pts) - 1); grid[gy, gx] = len(pts) - 1; found = True; break
        if not found: act.remove(a)
    return np.array(pts)


def _smooth_noise(shape, res, scale, rng):
    """Value noise of feature size `scale` metres, ~unit range 0..1 (bilinear on a coarse lattice)."""
    hgt, wid = shape; n = max(int(np.ceil(max(hgt, wid) * res / scale)) + 2, 3)
    lat = rng.random((n, n))
    y = np.arange(hgt) * res / scale; x = np.arange(wid) * res / scale
    y0 = np.floor(y).astype(int); x0 = np.floor(x).astype(int); fy = (y - y0)[:, None]; fx = (x - x0)[None, :]
    fy = fy * fy * (3 - 2 * fy); fx = fx * fx * (3 - 2 * fx)
    a = lat[y0][:, x0]; b = lat[y0][:, x0 + 1]; c = lat[y0 + 1][:, x0]; d = lat[y0 + 1][:, x0 + 1]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def _ss(e0, e1, x):
    u = np.clip((x - e0) / (e1 - e0), 0.0, 1.0); return u * u * (3 - 2 * u)


def bedforms(s, N, sp, vx, vy, t, d_rock, res, rng, params=None):
    p = dict(P); p.update(params or {})
    hgt, wid = sp.shape; W, H = wid * res, hgt * res
    out = np.zeros((hgt, wid), np.float32)
    # where bedforms may stand: mobile sand thick enough, moving water but not scouring, away from rock, outside the bare flats
    bare = _smooth_noise((hgt, wid), res, p['bare_scale'], rng)
    bare_k = _ss(np.quantile(bare, p['bare']) - 0.05, np.quantile(bare, p['bare']) + 0.05, bare)
    allow = (_ss(p['t_lo'], p['t_hi'], t) * _ss(p['sp_lo'], p['sp_hi'], sp) * (1.0 - _ss(p['sp_flat'], p['sp_flat'] * 1.25, sp))
             * _ss(0.0, p['rock_fade'], d_rock) * bare_k).astype(np.float32)
    # anisotropic Poisson: sample in (along, across) units of the MEAN current, then rotate back (one field, no seams; local turning comes later)
    m = sp > 0.05; ma = np.arctan2(vy[m].mean(), vx[m].mean()) if m.any() else 0.0
    ca, sa = np.cos(ma), np.sin(ma); R = np.hypot(W, H)
    q = _poisson(2 * R / p['spacing_u'], 2 * R / p['spacing_w'], 1.0, rng)
    uu = (q[:, 0] - R / p['spacing_u']) * p['spacing_u']; ww = (q[:, 1] - R / p['spacing_w']) * p['spacing_w']
    centres = np.stack([W / 2 + uu * ca - ww * sa, H / 2 + uu * sa + ww * ca], 1)
    centres = centres[(centres[:, 0] >= 0) & (centres[:, 0] < W) & (centres[:, 1] >= 0) & (centres[:, 1] < H)]
    for c in centres:
        ci, cj = int(c[1] / res), int(c[0] / res)
        if not (0 <= ci < hgt and 0 <= cj < wid) or allow[ci, cj] < 0.05: continue
        fx, fy = vx[ci, cj], vy[ci, cj]
        if fx * fx + fy * fy < 1e-12: continue
        ang = np.arctan2(fy, fx) + np.radians(rng.uniform(-p['turn_deg'], p['turn_deg']))
        L = rng.uniform(*p['crest_len']); Hc = rng.uniform(*p['height'])
        ts = np.tan(np.radians(rng.uniform(*p['stoss_deg']))); tl = np.tan(np.radians(rng.uniform(*p['lee_deg'])))
        sgn = -1.0 if rng.random() < p['linguoid'] else 1.0           # barchanoid horns down-current (+1), linguoid up-current (-1)
        ls, ll = Hc / ts, Hc / tl                                    # stoss and lee lengths
        half = 0.5 * L; rad = max(half, ls + ll) + 0.5
        i0, i1 = max(int((c[1] - rad) / res), 0), min(int((c[1] + rad) / res) + 1, hgt)
        j0, j1 = max(int((c[0] - rad) / res), 0), min(int((c[0] + rad) / res) + 1, wid)
        if i1 <= i0 or j1 <= j0: continue
        yy, xx = np.mgrid[i0:i1, j0:j1]; X = xx * res - c[0]; Y = yy * res - c[1]
        u = X * np.cos(ang) + Y * np.sin(ang); w = -X * np.sin(ang) + Y * np.cos(ang)   # u along the current, w across
        wn = np.clip(w / half, -1.0, 1.0)
        uc = sgn * p['curve'] * half * wn * wn + p['crest_wobble'] * N[i0:i1, j0:j1] + 0.05 * np.sin(s[i0:i1, j0:j1] * 0.9 + c[0])
        du = u - uc
        prof = np.where(du < 0, np.clip(1.0 + du / ls, 0.0, 1.0), np.clip(1.0 - du / ll, 0.0, 1.0))
        prof = prof * prof * (3 - 2 * prof)                          # rounded crest and toe, faces keep their mean slope
        env = np.where(np.abs(w) < half, np.cos(0.5 * np.pi * wn) ** 1.2, 0.0)   # crest height tapers to the horns
        hk = (Hc * prof * env * allow[i0:i1, j0:j1]).astype(np.float32)
        np.maximum(out[i0:i1, j0:j1], hk, out=out[i0:i1, j0:j1])
    return out


if __name__ == "__main__":   # self-check on a synthetic lagoon patch: coverage, slopes, no band peak in the autocorrelation
    rng = np.random.default_rng(7); res = 0.05; n = 600   # 30 m
    yy, xx = np.mgrid[0:n, 0:n] * res
    d_rock = np.hypot(xx - 15, yy - 15) - 2.0; rock = d_rock < 0
    vx = np.full((n, n), 0.7); vy = np.full((n, n), -0.7); sp = np.where(rock, 0.0, 1.0)
    s = (xx * 0.7 - yy * 0.7); N = rng.standard_normal((n, n)) * 0.0
    from numpy.fft import fft2, ifft2
    t = np.where(rock, 0.0, 0.3)
    h = bedforms(s, N, sp, vx, vy, t, np.maximum(d_rock, 0), res, rng)
    gy, gx = np.gradient(h, res); sl = np.degrees(np.arctan(np.hypot(gx, gy)))
    cov = float((h > 0.01).mean()); print(f"cover {cov:.2f}  h max {h.max():.3f} m  slope p50/p99 {np.percentile(sl[h > 0.01], 50):.1f}/{np.percentile(sl[h > 0.01], 99):.1f} deg  near rock (<0.6 m) max {h[(d_rock > 0) & (d_rock < 0.3)].max():.3f}")
    z = h - h.mean(); ac = np.real(ifft2(np.abs(fft2(z)) ** 2)); ac /= ac[0, 0]
    r = np.hypot(*np.meshgrid(np.fft.fftfreq(n) * n * res, np.fft.fftfreq(n) * n * res))
    sec = float(ac[(r > 1.5) & (r < 10)].max()); print(f"autocorr secondary peak {sec:.2f} (bar < 0.3)")
    assert sec < 0.3 and h.max() <= 0.121 and h[(d_rock > 0) & (d_rock < 0.05)].max() < 0.01
    print("ok")
