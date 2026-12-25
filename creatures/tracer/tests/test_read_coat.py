"""read_coat on made fish: the same coat seen five times, each with its own light, water and place, must come back as it was."""
import functools, os, sys
os.environ.setdefault('OPENBLAS_NUM_THREADS', '1')
import numpy as np
from scipy import ndimage as ND
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'maker'))
from species_tracer import read_coat as RC

BARS = (0.25, 0.45, 0.65); BACK, BELLY, BLACK = np.array([70.0, -2, 30]), np.array([84.0, 0, 2]), np.array([12.0, 0, 0])


def coat():
    L = np.where(RC.H_[:, None, None] > 0, BACK, BELLY) * np.ones((1, RC.NX, 1)); L = ND.gaussian_filter1d(L, 20, axis=0)
    for b in BARS: L[(np.abs(RC.S_[None] - b) < 0.025) & (RC.H_[:, None] > -0.5)] = BLACK
    return RC.rgb(ND.gaussian_filter(L, (1, 1, 0)))


@functools.lru_cache
def seen(n=5):
    C = coat(); r = np.random.RandomState(3); y, x = np.mgrid[0:RC.NY, 0:RC.NX]; U = []
    for i in range(n):
        q = [y + 0 * x, x + RC.NX * r.uniform(-0.03, 0.03) * np.sin(np.pi * x / RC.NX)]; u = np.stack([ND.map_coordinates(C[..., k], q, order=1, mode='nearest') for k in range(3)], -1)
        U.append(u * r.uniform(0.5, 1.2, 3) * np.exp(r.uniform(-0.2, 0.2) * RC.H_)[:, None, None] + r.uniform(0.0, 0.04, 3))
    was, RC.flat = RC.flat, lambda T, v, LV: U[v]
    try: return RC.skin(None, list(range(n)), None)
    finally: RC.flat = was


def test_bars_come_back():
    R, W, _ = seen(); p, Q = RC.layers(R, None, W); dark = [q for q in Q if q['lab'][0] < 35]
    assert len(dark) == 1 and dark[0]['pieces'] == 3 and dark[0]['lab'][0] < 22
    M = [m for m in RC.paint(p, Q, 'test')['marks'] if m['lab'][0] < 35][0]; mid = M['prepattern']['bars_s']
    assert np.abs(np.array(mid) - BARS).max() < 0.02          # where they lie, shares of the length
    assert all(max(h for _, h in o) > 1 for o in M['prepattern']['outlines'])          # and they run on over the back


def test_ground_and_white():
    R, W, _ = seen(); p, _ = RC.layers(R, None, W)
    assert np.hypot(*(p[4:6] - BELLY[1:])) < 6 and p[2] > 15          # the belly white again, the back yellow, whatever the water


def test_under_the_eye():
    f = np.full((RC.NY, RC.NX), -5.0); c = int(0.3 * RC.NX); f[:, c - 12:c + 12] = 5; eye = (0.3, 0.2, 0.03, 0.2); g = f.copy(); y, x = np.mgrid[0:RC.NY, 0:RC.NX]
    g[np.hypot((RC.S_[x] - 0.3), (RC.H_[y] - 0.2) * 0.2) < 0.045] = -9; out = RC.under_eye(g, eye); assert (out[:, c] > 0).all()
