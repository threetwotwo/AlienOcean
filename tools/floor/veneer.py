"""veneer.py 0.1.0 - floor 0.13 method (Fable method answer r13, plans/look/v8/critic/fable_floor_method_r13.md).

Two surfaces; exposure is their difference, nothing is drawn:
  B  bedrock: one continuous surface, highest at the rock feet (ramps), flow-stretched benches with drawn riser heights, a swell under
     each colony group, and a TALUS field R at the feet whose surface is a graded clast bed (Worley domes 30 -> 14 -> 9 cm).
  S  sand: an equilibrium level from the current (low on scour lanes, high in the wake) -> veneer t = max(0, S - B), then supply-limited
     transport along the flow (q = c tau^1.5 min(1, t/3 cm)) + repose-limited slope diffusion: sand strips off up-current risers (moat),
     piles in their lee (drift); volume conserved.
  exposure = {t < 1 cm}; the sand budget L0 is bisected to a target exposed share near the cameras.
"""
import math
import numpy as np
from scipy import ndimage

VERSION = '0.2.0'


def _sst(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def _aniso(shape, res, rng, along, across, u):
    ny, nx = shape; Y, X = np.mgrid[0:ny, 0:nx] * res
    a = X * u[0] + Y * u[1]; b = -X * u[1] + Y * u[0]; A0, B0 = a.min(), b.min()
    n = rng.standard_normal((int((a.max() - A0) / along) + 5, int((b.max() - B0) / across) + 5))
    out = ndimage.map_coordinates(n, [(a - A0) / along + 1, (b - B0) / across + 1], order=3)
    return out / (out.std() + 1e-9)


def _worley_domes(shape, res, rng, cell, tilt_u, tilt=0.25):
    """dome heights 0..1 per Worley cell of size cell (m), each dome tilted toward -tilt_u (imbricated up-current)"""
    ny, nx = shape; c = max(1, int(round(cell / res)))
    gy, gx = ny // c + 3, nx // c + 3
    jit = rng.uniform(0, 1, (gy, gx, 2)); sc = np.exp(rng.normal(0, 0.25, (gy, gx)))   # lognormal size jitter
    I, J = np.mgrid[0:ny, 0:nx].astype(float); ci, cj = I / c, J / c
    best = np.full((ny, nx), 9.0); bsc = np.ones((ny, nx)); bdx = np.zeros((ny, nx)); bdy = np.zeros((ny, nx))
    for di in (-1, 0, 1):
        for dj in (-1, 0, 1):
            gi = np.clip(np.floor(ci).astype(int) + di, 0, gy - 1); gj = np.clip(np.floor(cj).astype(int) + dj, 0, gx - 1)
            py_ = gi + jit[gi, gj, 0]; px_ = gj + jit[gi, gj, 1]
            dx, dy = cj - px_, ci - py_; d = np.hypot(dx, dy) / sc[gi, gj]
            m = d < best; best[m] = d[m]; bsc[m] = sc[gi, gj][m]; bdx[m] = dx[m]; bdy[m] = dy[m]
    dome = np.sqrt(np.clip(1 - (best / 0.62) ** 2, 0, 1)) * bsc
    dome = dome * (1 + tilt * (bdx * tilt_u[0] + bdy * tilt_u[1]) / 0.62)          # higher on the down-current half: dips up-current
    return np.clip(dome, 0, None)


def bedrock(G, rock, d_rock, r_eq_near, W, hills, U, rng, cam_xy, base=0.0):
    """-> B (bedrock), R (talus thickness), D (clast size field, m) on G"""
    res = G.r; shp = (G.ny, G.nx); u = np.asarray(U, float) / np.hypot(*U)
    ramp = 0.06 - 0.024 * np.minimum(d_rock, 2.5)   # r15: gentler (a steep ramp lifted the sand evenly round every foot)                                  # highest at the feet, falling 5 cm/m
    n = ndimage.gaussian_filter(_aniso(shp, res, rng, 2.2, 0.7, u), 0.15 / res)    # benches stretched 3:1 along the flow
    n = n / (n.std() + 1e-9)
    ben = np.zeros(shp)
    for c_ in np.sort(rng.uniform(-1.4, 1.4, rng.integers(3, 6))):
        ben += rng.uniform(0.015, 0.06) * _sst(c_ - 0.06, c_ + 0.06, n)   # risers 1.5-6 cm (sum of 3-5: 2-12 cm benches)
    ben = ndimage.gaussian_filter(ben - ben.mean(), 0.06 / res)                  # risers soften over ~12 cm
    ben *= 0.6 * _sst(3.5, 1.0, d_rock) + 0.4                                     # strongest near the reef
    sw = np.zeros(shp)
    for (x, y) in hills:   # r16 (critic r15: round coaster pads): a LOW OUTCROP under each free colony, long along the flow (1.3 x 0.6 m), lumpy
        aa = (G.X - x) * u[0] + (G.Y - y) * u[1]; bb = -(G.X - x) * u[1] + (G.Y - y) * u[0]
        sw = np.maximum(sw, 0.12 * np.exp(-(aa / 1.3) ** 2 / 2 - (bb / 0.6) ** 2 / 2) * (1 + 0.35 * ndimage.gaussian_filter(rng.standard_normal(shp), 0.25 / res) / 0.05 * 0.05))
    # talus: 8-15 cm at the contact, lee-biased, gone by ~1.2 rock radii
    reach = np.clip(1.2 * r_eq_near, 0.5, 1.5)
    env = np.clip(1 - d_rock / reach, 0, 1) ** 1.3 * (0.75 + 0.5 * W) * (~rock)
    D = 0.09 + 0.21 * np.clip(1 - d_rock / reach, 0, 1) ** 1.5                    # clast size 30 cm at the foot -> 9 cm
    d30 = _worley_domes(shp, res, rng, 0.30, u); d14 = _worley_domes(shp, res, rng, 0.14, u); d9 = _worley_domes(shp, res, rng, 0.09, u)
    w30 = _sst(0.16, 0.26, D); w9 = _sst(0.14, 0.10, D); w14 = np.clip(1 - w30 - w9, 0, 1)
    clast = w30 * d30 * 0.30 + w14 * d14 * 0.14 + w9 * d9 * 0.09                  # dome height ~ its own size x 0.45
    # r17 (critic r16, wide 'zigzag cut-sand walls'): ROOT = Worley clast domes in a 5 cm HEIGHTFIELD: dome rims are vertical
    # 15-40 cm faces the mesh stretches into pale cliffs. A heightfield cannot hold clasts; the clasts are rubble GEOMETRY
    # (rubble.glb aprons). The bed keeps a smooth talus apron with gentle 2-4 cm lumps.
    R = ndimage.gaussian_filter(env * (0.08 + 0.15 * clast) * _sst(0.0, 0.05, d_rock + 0.05), 0.08 / res) * (~rock)
    B = base + ramp + ben + sw + R
    return B, R, D, env


def transport(B, S, vx, vy, tau, res, steps=70, c=0.0016, diff=0.04, repose=0.55):
    """supply-limited sand transport on the veneer t = max(0, S - B); returns t (volume conserved up to the clamp)"""
    t = np.clip(S - B, 0, None)
    v = np.hypot(vx, vy) + 1e-9; ux, uy = vx / v, vy / v
    tq = np.clip(tau, 0, 3) ** 1.5
    for _ in range(steps):
        q = c * tq * np.minimum(1.0, t / 0.03)
        qx, qy = q * ux, q * uy
        # upwind divergence
        dqx = np.where(ux > 0, qx - np.roll(qx, 1, 1), np.roll(qx, -1, 1) - qx) / res
        dqy = np.where(uy > 0, qy - np.roll(qy, 1, 0), np.roll(qy, -1, 0) - qy) / res
        dt_ = -(dqx + dqy) * res
        # slope diffusion of the sand surface, only where there is sand to move, steeper than repose slides faster
        z = B + t; gy, gx = np.gradient(z, res); sl = np.hypot(gx, gy)
        k = diff * res * np.minimum(1.0, t / 0.01) * (1 + 4 * (sl > repose))
        fx, fy = -k * gx, -k * gy
        dt_ += -(np.gradient(fx, res, axis=1) + np.gradient(fy, res, axis=0)) * res
        t = np.clip(t + dt_, 0, 0.8)   # explicit diffusion coefficient diff*(1+4) <= 0.2 (r15: diff .25 x5 blew up to 171 m under steep moats)
    return t


def solve(B, tau, W, vx, vy, res, near, rock, target=0.15, a=0.06, b=0.06, extra=0.0, log=print):
    """bisect the sand budget L0 so the exposed share (t < 1 cm) of the floor near the cameras hits target"""
    # sand fills the bedrock's lows: its level follows B smoothed over ~1.2 m (exposure at local highs: foot ramps, bench edges), lowered
    # along scour lanes, raised in the wake (veneers of a few cm, not a dune field)
    S0 = ndimage.gaussian_filter(B, 1.2 / res) - a * ndimage.gaussian_filter(tau, 0.5 / res) + b * W + extra
    m = near & ~rock
    lo, hi = -0.3, 0.3
    t = None
    for _ in range(11):
        L0 = 0.5 * (lo + hi)
        t = transport(B, L0 + S0, vx, vy, tau, res)
        sh = float(((t < 0.01) & m).sum() / m.sum())
        if sh > target: lo = L0
        else: hi = L0
    log(f'veneer: L0 {L0:.3f}, exposed near cams {sh*100:.1f} % (target {target*100:.0f} %)')
    return t, L0, sh


def checks(G, t, B, R, rock, d_rock, U, near, hills):
    """Fable r13 grid checks 1-3 (connectivity, elongation, edge character)"""
    res = G.r; exp_ = (t < 0.01) & ~rock & (R < 0.02) & near
    lab, n = ndimage.label(((t < 0.01) & ~rock & near) | ((R >= 0.02) & (t < 0.01))); lab = lab * exp_; n = lab.max(); out = {}   # talus-connected pavement counts as joined to its foot
    if n:
        sizes = np.bincount(lab.ravel())[1:] * res * res
        touch = np.zeros(n, bool); foot = d_rock < 0.2
        labA, _ = ndimage.label(((t < 0.01) & ~rock) | ((R >= 0.02) & (t < 0.01)))
        feetlabs = set(np.unique(labA[ndimage.binary_dilation(rock, iterations=4) & (labA > 0)]))
        for k in range(1, n + 1):
            if k in lab: touch[k - 1] = labA[lab == k][0] in feetlabs
        out['exposed_m2'] = round(float(sizes.sum()), 2); out['share_touching_feet'] = round(float(sizes[touch].sum() / sizes.sum()), 3)
        u = np.asarray(U, float) / np.hypot(*U); al = []
        for k in np.nonzero(sizes > 1.0)[0]:
            I, J = np.nonzero(lab == k + 1); P_ = np.c_[J, I] * res; P_ = P_ - P_.mean(0)
            w_, e_ = np.linalg.eigh(np.cov(P_.T)); asp = math.sqrt(w_[1] / max(w_[0], 1e-9)); ax = e_[:, 1]
            al.append((round(asp, 2), round(math.degrees(math.acos(min(1, abs(float(ax @ u))))), 0)))
        out['big_components_aspect_angle'] = al
        # boundary character: outward 30 cm feather vs crisp step
        bd = exp_ & ~ndimage.binary_erosion(exp_)
        z = B + t; gy, gx = np.gradient(ndimage.gaussian_filter(exp_.astype(float), 1.0), res)
        I, J = np.nonzero(bd); fe = cr = up = 0
        for i, j in zip(I, J):
            nx_, ny_ = -gx[i, j], -gy[i, j]; nl = math.hypot(nx_, ny_)
            if nl < 1e-6: continue
            nx_, ny_ = nx_ / nl, ny_ / nl
            i2, j2 = int(round(i + ny_ * 0.1 / res)), int(round(j + nx_ * 0.1 / res)); i6, j6 = int(round(i + ny_ * 0.3 / res)), int(round(j + nx_ * 0.3 / res))
            if not (0 <= i6 < G.ny and 0 <= j6 < G.nx): continue
            if abs(z[i2, j2] - z[i, j]) >= 0.03:
                cr += 1; up += (nx_ * u[0] + ny_ * u[1]) < -0.2
            elif t[i6, j6] < 0.03: fe += 1
        nb = max(1, len(I)); out['edge_feathered'] = round(fe / nb, 3); out['edge_crisp'] = round(cr / nb, 3)
        out['crisp_facing_upcurrent'] = round(up / max(cr, 1), 3)
    return out
