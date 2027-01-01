"""species_tracer.box: a bony box from a few read lines."""
import os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.dirname(HERE))
from species_tracer.box import Box, profile, step

X = np.linspace(0, .985, 1001); EDGE = dict(x=X, top=.03 + .22 * np.sqrt(np.clip(1 - ((X - .5) / .5) ** 4, 0, 1)), bot=-.03 - .12 * np.sqrt(np.clip(1 - ((X - .5) / .5) ** 4, 0, 1)))
ROWS = [[-1, 0], [-.97, .8], [-.88, 1], [0, .88], [.8, .9], [.95, .7], [1, 0]]; ON = [(-.88, 1.0), (0, .88), (.8, .9)]


def box(**k):
    return Box(EDGE, (.15, .86), (.15, .86), [[.10, .06], [.09, 0], [.10, -.04]], [[.89, .08], [.90, 0], [.89, -.06]], [(0, ROWS)], [[0, .15], [.5, .18], [1, .15]], lambda P: (.12, .03),
               lambda x, q, h: .04 * np.sqrt(1 - q ** 2) * (1 - float(step(.06, .16, x))), lambda x, q, h: .03 * np.sqrt(1 - q ** 2) * float(step(.8, .9, x)), **k)


def test_a_profile_is_the_read_one_and_closes_upright():
    s, b = profile(ROWS); assert b.max() == 1 and b[0] < .12 and b[-1] < .12 and all(abs(np.interp(h, s, b) - w) < .03 for h, w in ON) and np.abs(np.diff(b[20:-20])).max() < .02


def test_the_middle_is_a_box_and_not_a_barrel():
    """in the middle the section is the read one, as wide as read from above, flat sides and all. Planted: an ellipse of that height and width is far off it."""
    B = box(); lo, hi = float(B.yB(.5)), float(B.yT(.5)); s = np.linspace(-.8, .7, 31); w = B.field(.5, .5 * (lo + hi) + .5 * (hi - lo) * s) / .18; r = np.interp(s, *profile(ROWS))
    assert np.abs(w - r).max() < .03 and np.abs(np.sqrt(1 - s ** 2) - r).max() > .25


def test_no_station_jumps_from_the_next():
    """face, box and stalk are one body: along the fish, at any height, the width changes by no more than the shape's own slopes. Planted: the box without its turn stops as a wall."""
    B = box(); S, above = B.cut(100.0); assert above[0][0] == 0 and above[-1][0] == 1 and all(a[0] < b[0] for a, b in zip(above, above[1:])) and all(abs(q['w'][0][1]) + abs(q['w'][-1][1]) == 0 and .9 < max(p[1] for p in q['w']) <= 1 for q in S)
    y = np.linspace(-.02, .02, 5); f = lambda B: np.array([B.field(x, y) for x in np.arange(.05, .95, .004)]); jump = lambda q: np.abs(np.diff(q, axis=0)).max(); assert jump(f(B)) < .02
    C = box(); C.rx, C.ry = C.rx * .05, C.ry * .05; C.ds = C.ds / .05; assert jump(f(C)) > 2 * jump(f(B))


def test_the_widths_from_above_are_given_as_closely_as_they_turn():
    """a section is laid as its share of the width at its place, so the line between two given widths must run where the sections' own do. Beside the tube of a mouth, whose face is four times as wide .02 on, it
    did not: each section slid by another bit, a sharp crest stood up round the tube's foot (cowfish, 1 Jan 2027). Planted: the even steps alone are off by seven times as much."""
    from species_tracer.box import ROOM, WIDTH_OFF
    B = box(); B.pout = lambda x, q, h: .04 * np.sqrt(1 - q ** 2) * (1 - float(step(.10, .13, x))); S, above = B.cut(1.0, stations=((.010, .2, .001), (.2, .985, .01))); a = np.array(above)
    X = np.array([q['u'] for q in S]); q = np.cos(np.linspace(np.pi, 0, 241))
    w = np.array([B.field(x, .5 * (B.yB(x) + B.yT(x)) + .5 * (B.yT(x) - B.yB(x)) * q) for x in X]); own = ((w ** 4 + (ROOM * np.sqrt(1 - q ** 2) * w.max(1, keepdims=True)) ** 4) ** .25).max(1); on = (X > .0101) & (X < .96); off = lambda a: np.abs(np.interp(X, a[:, 0], a[:, 1]) - own)[on].max()
    k = np.unique(np.round(np.r_[np.arange(.010, .10, .008), np.arange(.10, .34, .015), np.arange(.34, .70, .05), np.arange(.70, .97, .0125)], 4)); plain = np.c_[k, np.interp(k, X, own)]; print(off(a), off(plain))
    assert off(a) < 1.5 * WIDTH_OFF and off(plain) > 5 * WIDTH_OFF
