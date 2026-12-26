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


WHITE_, LEMON, SADDLE = np.array([86.0, 0, 4]), np.array([84.0, -12, 72]), np.array([66.0, 16, 62])


def banded():
    """a black fish with a white band, a lemon one hard beside it, and a small orange saddle; its black is a little blue, as water leaves it"""
    L = np.ones((RC.NY, RC.NX, 1)) * np.array([14.0, 6, -14])
    for (a, b), c in (((0.35, 0.5), WHITE_), ((0.5, 0.68), LEMON), ((0.1, 0.14), SADDLE)): L[:, (RC.S_ >= a) & (RC.S_ < b)] = c
    return RC.rgb(ND.gaussian_filter(L, (1, 1, 0)))


def test_a_banded_fish():
    R = banded(); p, Q = RC.layers(R); near = lambda c: min(np.linalg.norm(q['lab'] - c) for q in Q)
    assert p[0] < 22 and np.hypot(*p[1:3]) < 4          # its broadest band is the ground, and black is black
    assert max(near(c) for c in (WHITE_, LEMON, SADDLE)) < 8          # two yellows apart: a lemon band, an orange saddle
    D = RC.lab(RC.drawn(p, RC.paint(p, Q, 'test')['marks'])); i = np.abs(RC.S_ - 0.5) < 0.01; assert D[40:-40, i, 0].min() > 60          # no line of the black ground between white and lemon


def test_bands_run_on_up_the_fins():
    LV = dict(top=[[0, 0.02], [0.3, 0.2], [0.6, 0.2], [1, 0.05]], bot=[[0, -0.02], [0.3, -0.2], [0.6, -0.2], [1, -0.05]]); p, Q = RC.layers(banded()); M = RC.paint(p, Q, 'test', 1.0, LV)['marks']; assert all(m['run_on'] for m in M)
    P = np.array([[0.4, 0.3], [0.9, 0.5], [1.3, 0.6]]); h = RC.heights(LV, P); assert abs(h[2, 1] - 0.6 / 0.05) < 0.5          # over the thin stalk the same height is many half depths
    white = min(M, key=lambda m: np.linalg.norm(np.array(m['lab']) - WHITE_)); o = np.array(white['prepattern']['outlines'][0]); top = o[o[:, 1] > 1.3]; assert top[:, 0].max() > 0.5 + 0.9 * RC.FIN_TALL          # it leans back as told


def test_a_dark_eye_stays_dark():
    d = RC.dark_eye(dict(iris='#201d1a', iris_ring='#4a4640')); assert d['bright'] < 0.2 and d['ring'] < 0.2
    assert RC.dark_eye(dict(iris='#6e5526', iris_ring='#dcb548')) is None


def test_a_coat_read_by_hand_alone():
    """one sharp photo is enough: ground, marks and fins from the living file, no blend of many (the butterflyfish)"""
    import json, pathlib
    LV = json.loads((pathlib.Path(__file__).parents[1] / 'living' / 'butterflyfish.json').read_text()); P = RC.by_reader(LV)
    assert P['ground']['back']['lab'] == LV['ground_tone']['back'] and len(P['marks']) == len(LV['marks_seen']) and P['fins']['pectoral']['film'] == LV['fins_seen']['pectoral']['film']
    band = next(np.array(m['prepattern']['outlines'][0]) for m in P['marks'] if 'eye' in m['name']); assert band[:, 1].min() < -1 and abs(band[:, 0].mean() - next(np.array(m['outlines'][0])[:, 0].mean() for m in LV['marks_seen'] if 'eye' in m['name'])) < 0.005      # (where the living file has it)


def test_the_finisher_has_the_last_word():
    """what is finished by hand lies over the colours the photos gave, an eye's look too (the squirrelfish's red iris was lost, 25 Dec)"""
    D = dict(record=dict(paint=dict(ground={}, eye={}), _hand=dict(laid={'paint.eye.look': dict(ring=0.4)}, why='')))
    P = dict(ground=dict(back=dict(lab=[50, 40, 30]), belly=dict(lab=[60, 10, 10]), line=0, soft=1, _origin='x'), marks=[], fins={}, eye=dict(iris='#8e2a22'))
    assert RC.dress(D, P)['record']['paint']['eye']['look'] == dict(ring=0.4)


def test_a_mark_on_a_fin_lies_where_it_was_seen():
    """over a fin the reader's own places are kept beside the heights, and both say the same (a line in the lower fin near the tail's root jumped, 25 Dec)"""
    LV = dict(top=[[0, .01], [.5, .3], [.9, .1], [1, .05]], bot=[[0, -.01], [.5, -.25], [.9, -.1], [1, -.05]], marks_seen=[dict(name='line', fins=True, lab=[9, 0, 0], outlines=[[[.8, -.3], [1.05, -.2], [1.05, -.19], [.8, -.29]]], **{'from': 'x'})])
    P = dict(ground=dict(back=dict(lab=[50, 40, 30]), belly=dict(lab=[60, 10, 10]), line=0, soft=1, _origin='x'), marks=RC.by_eye(LV, []), fins={})
    m = RC.dress(dict(record=dict(paint=dict(ground={}), outline=dict(end=200.0, _living_axis=[2.0, 4.0]))), P)['record']['paint']['marks'][0]['prepattern']; p = np.array(m['places'][0])
    assert 'seen' not in m and np.abs(p[:, 1] - 0.01 - 0.01 * p[:, 0]).min() > 0.18 and np.isclose(p[0], [.8, -.3 + .018], atol=2e-3).all()
