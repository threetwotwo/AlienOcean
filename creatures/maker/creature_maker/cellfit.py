"""Fit chromatophore cells {M, X, E, I, ic, Lc} to a measured CIE Lab colour by inverting record.cells_rgb.

cells_rgb is the maker's forward model (dermis -> melanin -> leucophores -> iridophores -> filters, linear light, ported from
Paint's paint.js v26). This module runs it backwards: bounded least squares in Lab (CIE76 dE) over the cell densities, first
without iridophores (pigment cells only), then with iridophores of a free hue (ic) when pigment alone misses. A small penalty on
the densities keeps the answer the simplest mix that reaches the colour (the model has many near-equal solutions).

The result says how far the model lands from the target (dE76); a colour outside the model's gamut (for example darker than
full melanin, L* ~8) comes back with its residual, never silently.

CLI:  python -m creature_maker.cellfit L a b [L a b ...]      prints one JSON line per colour
"""
import json
import sys

import numpy as np
from scipy.optimize import least_squares

from .record import cells_rgb

PIG = ('M', 'X', 'E', 'Lc')
IRID_DE = 2.0      # pigment-only fit good enough below this dE76; above it the iridophore fit is tried
REG = 0.6          # dE-equivalent penalty per unit cell density (parsimony; under 1 dE at typical mixes)
IRID_GAIN = 1.0    # minimum dE improvement for iridophores to be used
IC_MIN = 0.5       # brightest linear channel of the plate hue must reach this (guanine plates reflect)
IC_DARK_W = 60.0   # dE-equivalent penalty per unit the plate hue falls short of IC_MIN


def lin_to_lab(rgb):
    """linear sRGB (D65) -> CIE Lab."""
    rgb = np.clip(np.asarray(rgb, float), 0, 1)
    M = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
    X, Y, Z = M @ rgb
    f = lambda t: np.cbrt(t) if t > (6 / 29) ** 3 else t / (3 * (6 / 29) ** 2) + 4 / 29
    fx, fy, fz = f(X / 0.95047), f(Y), f(Z / 1.08883)
    return np.array([116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz)])


def lin_to_hex(rgb):
    c = np.clip(np.asarray(rgb, float), 0, 1)
    s = np.where(c <= 0.0031308, 12.92 * c, 1.055 * c ** (1 / 2.4) - 0.055)
    return '#' + ''.join('%02x' % int(round(255 * v)) for v in s)


def cells_lab(c):
    return lin_to_lab(cells_rgb(c))


def _fit(lab, irid, starts):
    lab = np.asarray(lab, float)

    def unpack(p):
        c = dict(zip(PIG, p[:4]))
        if irid:
            c['I'] = p[4]; c['ic'] = lin_to_hex(p[5:8])
        return c

    def res(p):
        c = unpack(p)
        r = [cells_lab(c) - lab, REG * np.asarray(p[:5 if irid else 4])]
        if irid:   # iridophores are reflectors: a dark plate hue (used as an absorber) is not a solution
            r.append([IC_DARK_W * max(0.0, IC_MIN - float(np.max(p[5:8])))])
        return np.concatenate(r)

    n = 8 if irid else 4
    best = None
    for p0 in starts:
        p0 = np.asarray(p0[:n], float)
        r = least_squares(res, p0, bounds=(np.zeros(n), np.ones(n)), diff_step=0.02)
        if best is None or r.cost < best.cost:
            best = r
    c = unpack(best.x)
    out = {k: round(float(c[k]), 3) for k in PIG}
    if irid:
        out['I'] = round(float(c['I']), 3); out['ic'] = c['ic']
    got = cells_lab(out)
    return out, float(np.linalg.norm(got - lab)), got


def fit_cells(lab, irid='auto'):
    """cells for one Lab target. irid: 'auto' (pigment first, iridophores if they help), True, False.
    Returns {cells, dE, lab_model, lab_target, irid, reachable}."""
    rng = np.random.default_rng(0)
    starts = [[0.5] * 8, [0.1, 0.1, 0.0, 0.9, 0.0, .5, .5, .5], [0.9, 0.1, 0.1, 0.0, 0.0, .5, .5, .5]] + \
        [list(rng.uniform(0, 1, 8)) for _ in range(10)]
    pig = _fit(lab, False, starts)
    use = pig
    if irid is True or (irid == 'auto' and pig[1] > IRID_DE):
        ir_starts = [s[:4] + [0.8] + s[5:] for s in starts]
        ir = _fit(lab, True, ir_starts)
        if irid is True or ir[1] < pig[1] - IRID_GAIN:
            use = ir
    cells, dE, got = use
    return dict(cells=cells, dE=round(dE, 2), lab_model=[round(float(v), 1) for v in got],
                lab_target=[float(v) for v in lab], irid='I' in cells, reachable=dE <= IRID_DE)


def main(argv):
    v = [float(x) for x in argv]
    if not v or len(v) % 3:
        print(__doc__); return 2
    for i in range(0, len(v), 3):
        print(json.dumps(fit_cells(v[i:i + 3])))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
