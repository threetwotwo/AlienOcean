"""Lagoon light check 0.1.0 (water and light thread, 22 Dec 2026): the game's haze against an exact light transport solve of an empty lagoon.

Exact: a flat sand floor, water that absorbs and scatters (delta-Eddington phase), a slightly wavy surface that mirrors past Snell's window;
all orders of scattering and all bounces between sand, water and surface (discrete ordinates, 48 angles, solved to 1e-6).
Game: look/water_physics w_glow + sand or mirror through the path, as underwater_view and sea_under draw it.
Both give the radiance along a vertical line of the picture, from an eye 1.2 m above the sand, per band.

PASS: within 10 % in green and blue at every angle, for a quarter of the game's scattering (clear ocean), its own and twice it (red is under 3 % of the light past 10 m and is only printed).
Result 22 Dec: the haze as it was (--old) is 6-9 % short at the horizon in today's water, 12-19 % at x4, and 60-70 % too red; with the two
missing steps (water_physics water_glow_exact) 1-9 %, red within 27 %. So the navy band was never the haze formula's: it came from the
colour repaint laid over it (w_nemo) and from water set as clear as open ocean (b(550) 0.04 /m; reef lagoons measure 0.09-0.27).
Run: python3 tools/lagoon_light_check.py [--old] [scat_k] [cdom]   (under 1 s)
"""
import sys
import numpy as np
from numpy.polynomial.legendre import legval

H, EYE = 2.4, 1.2                                # lagoon depth, eye's depth under the surface (m)
F, GP, MUS = .81, .9 / 1.9, .988                 # water_physics DE_F, DE_G; the refracted sun's cosine at noon
ES, EK = 106316 * .97, 16030 * .934 * .8         # sun and sky under the surface (lux)
SAND = np.array([.7032, .5249, .2901]) * np.array([.645, .403, .243]) / np.array([.72, .58, .35])   # the sand as drawn (w_bounce_src)
A0, B0, CDOM = np.array([.35, .06, .025]), np.array([.0433, .05, .06]), np.array([.05, .21, .76])   # core/world/water_optics.gd
LUM = np.array([.2126, .7152, .0722])

def water(scat_k, cdom): return A0 + cdom * CDOM, B0 * min(scat_k, 0.8) + B0[1] * max(scat_k - 0.8, 0.0)   # as WaterOptics.scatter: past clear water, silt that scatters every colour alike

# --- exact ---
x, w = np.polynomial.legendre.leggauss(48)
MU, W = ((x + 1) / 2) ** 2.2, w / 2 * 2.2 * ((x + 1) / 2) ** 1.2          # dense near the horizon

def phase(m1, m2, n=20):                         # azimuth mean, integral over the second cosine = 1
    P = lambda m: np.array([legval(m, [0] * l + [1]) for l in range(n)])
    return np.einsum('l,li,lj->ij', np.array([(2 * l + 1) * GP ** l / 2 for l in range(n)]), P(m1), P(m2))

def mirror(mu, rms=.09):                         # what the wavy surface sends back down, averaged over its facets
    s = np.linspace(-2.5, 2.5, 41) * rms; ws = np.exp(-s * s / (2 * rms * rms)); ws /= ws.sum()
    ci = np.clip(np.cos(np.arccos(np.clip(mu, 0, 1))[:, None] + np.arctan(s)[None]), 1e-3, 1)
    st2 = 1.7769 * (1 - ci * ci); ct = np.sqrt(np.clip(1 - st2, 0, 1))
    rs = (1.333 * ci - ct) / (1.333 * ci + ct); rp = (1.333 * ct - ci) / (1.333 * ct + ci)
    return (np.where(st2 >= 1, 1, .5 * (rs ** 2 + rp ** 2)) * ws).sum(1)

def exact(a, b, rho, kd, nz=49):                 # one band: radiance at the eye looking down / up, over MU
    bb = b * (1 - F); c = a + bb; ku = kd * MUS / .75
    z = np.linspace(0, H, nz); dz = z[1] - z[0]
    same, opp = phase(MU, MU), phase(MU, -MU); R = mirror(MU)
    sky = (1 - R) * EK / (2 * np.sum(MU * W * (1 - R))) / np.pi
    s1 = np.array([MUS]); pd, pu = phase(MU, s1)[:, 0] / (2 * np.pi), phase(-MU, s1)[:, 0] / (2 * np.pi)
    E = ES * np.exp(-kd * H) + EK * np.exp(-ku * H); sun = ES * np.exp(-kd * z)[:, None] / MUS
    T = np.exp(-c * dz / MU); Lu = np.zeros((nz, 48)); Ld = Lu * 0
    for _ in range(80):
        Su = bb * ((Lu * W) @ same.T + (Ld * W) @ opp.T + sun * pu); Sd = bb * ((Ld * W) @ same.T + (Lu * W) @ opp.T + sun * pd)
        n, m = np.zeros_like(Lu), np.zeros_like(Ld); n[-1] = E * rho / np.pi
        for i in range(nz - 2, -1, -1): n[i] = n[i + 1] * T + .5 * (Su[i] + Su[i + 1]) / c * (1 - T)
        m[0] = sky + R * n[0]
        for i in range(1, nz): m[i] = m[i - 1] * T + .5 * (Sd[i] + Sd[i - 1]) / c * (1 - T)
        d = max(abs(n - Lu).max(), abs(m - Ld).max()); Lu, Ld = n, m
        if d < 1e-3: break
    k = int(round(EYE / dz)); return Lu[k], Ld[k]

# --- the game's closed form ---
EXACT = '--old' not in sys.argv                  # water_physics water_glow_exact

def glow(dy, z, L, a, b, rho, kd):
    bb = b * (1 - F); c = a + bb; ku = kd * MUS / .75
    again, rise = (1 / (1 - .5 * bb / c), np.exp(-2 * c * (H - z))) if EXACT else (1., 1.)
    G = lambda k: (1 - np.exp(-np.clip(k * L, -60, 60))) / k
    Wd = np.clip(.5 + 1.04 * -dy / (abs(dy) + 2.13), 0, 1); ph = (1 - GP * GP) / (4 * np.pi * (1 + GP * GP - 2 * GP * dy * MUS) ** 1.5)
    E = ES * np.exp(-kd * H) + EK * np.exp(-ku * H)
    return again * bb * (ES * np.exp(-kd * z) / MUS * ph * G(c - kd * dy) + (EK * np.exp(-ku * z) * (1 - Wd) * G(c - ku * dy)
        + E * rho * rise * np.exp(-ku * (H - z)) * Wd * G(c + ku * dy)) / np.pi)

def game(dy, a, b, rho, kd):
    c = a + b * (1 - F); ku = kd * MUS / .75; sand = (ES * np.exp(-kd * H) + EK * np.exp(-ku * H)) * rho / np.pi
    if dy < 0: L = (H - EYE) / -dy; return sand * np.exp(-c * L) + glow(dy, EYE, L, a, b, rho, kd)
    L, Lm, R = EYE / dy, H / dy, mirror(np.array([dy]))[0]
    top = R * (glow(-dy, 0, Lm, a, b, rho, kd) + sand * np.exp(-c * Lm)) + (1 - R) * EK / np.pi * 1.7769
    return top * np.exp(-c * L) + glow(dy, EYE, L, a, b, rho, kd)

def main():
    v = [float(x) for x in sys.argv[1:] if x != '--old'] + [None, None]
    k0 = 1.6 if v[0] is None else v[0]; cdom = .015 if v[1] is None else v[1]
    bad = 0
    for m in (.25, 1., 2.):
        a, b = water(k0 * m, cdom); kd = float(((a + b * .019) / MUS) @ LUM)     # the light's way down is one neutral loss (light_neutral)
        ex = [exact(a[i], b[i], SAND[i], kd) for i in range(3)]; worst = np.zeros(3)
        print('b(550) %.3f /m' % b[1])
        for up in (0, 1):
            for j in range(4, 40, 5):            # 0.4 to 35 deg from level (steeper up is the window: the sky's own shape, not the haze)
                if up and MU[j] > .55: continue
                dy = MU[j] if up else -MU[j]
                e = np.array([ex[i][up][j] for i in range(3)]); g = np.array([game(dy, a[i], b[i], SAND[i], kd) for i in range(3)])
                r = g / e - 1; worst = np.maximum(worst, abs(r))
                print('  %+5.1f deg  exact %6.0f %6.0f %6.0f nits   game R %+4.0f %%  G %+4.0f %%  B %+4.0f %%' % (np.degrees(np.arcsin(dy)), *e, *(100 * r)))
        ok = worst[1] < .1 and worst[2] < .1; bad += not ok
        print('  worst G %.0f %% B %.0f %%: %s' % (100 * worst[1], 100 * worst[2], 'PASS' if ok else 'FAIL'))
    return bad

if __name__ == '__main__': sys.exit(main())
