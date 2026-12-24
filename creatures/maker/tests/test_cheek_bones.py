"""The edges of the cheek's bones, as a fish in the hand shows them: the preopercle's own step, a species' notch in it, and no scales on the bare
rim along a free edge."""
import numpy as np
from creature_maker import form
from creature_maker.coat import skin


def cheek():
    x, y = np.meshgrid(np.linspace(0.2, 0.6, 401), np.linspace(-0.1, 0.1, 81)); P = np.c_[x.ravel(), y.ravel(), np.full(x.size, 0.05)]
    v = np.linspace(0.08, -0.08, 40); edge = lambda at: np.c_[at + 0 * v, v, 0.05 + 0 * v]
    return P, [dict(name='gill cover', free=[edge(0.5)]), dict(name='preopercle', free=[edge(0.4)]), dict(name='mandible', free=[edge(0.3)])]


def test_no_scales_on_the_bare_rim_of_a_bone():
    """planted: the preopercle left out of the list (its scales ran straight over the edge and hid it)."""
    P, plates = cheek(); k = skin.bare_rim(P, plates, (0.25, 0.03)); on = np.abs(P[:, 1]) < 0.03; at = lambda a, b: k[on & (P[:, 0] >= a) & (P[:, 0] <= b)]
    assert at(0.394, 0.3995).max() < 0.05 and at(0.487, 0.4995).max() < 0.05          # bare inside both edges
    assert at(0.41, 0.47).min() > 0.95 and at(0.2, 0.38).min() > 0.95 and at(0.52, 0.6).min() > 0.95      # scaled between them, before, behind, and at the jaw's edge
    was = dict(skin.GAP_OF); skin.GAP_OF.pop('preopercle')
    try: assert skin.bare_rim(P, plates, (0.25, 0.03))[on & (np.abs(P[:, 0] - 0.397) < 0.002)].min() > 0.95
    finally: skin.GAP_OF.clear(); skin.GAP_OF.update(was)


def test_a_notch_is_cut_into_the_bones_edge_and_nowhere_else():
    """a snapper's preopercle: the record's place, depth and width, cut toward the eye. Planted: none given, the edge stays as traced."""
    y = np.linspace(0.08, -0.08, 30); curve = np.c_[0.4 + 0 * y, y].tolist(); n = dict(at=[0.4, -0.02], depth=0.012, width=0.02)
    c = np.array(form.notched(curve, n, (0.3, 0.0))); far = np.abs(c[:, 1] + 0.02) > 0.03
    assert abs((0.4 - c[:, 0]).max() - 0.012) < 0.001 and np.abs(c[far, 0] - 0.4).max() < 1e-6 and (c[:, 0] <= 0.4 + 1e-6).all()
    up = np.array(form.notched(curve[::-1], n, (0.3, 0.0))); v = np.linspace(-0.07, 0.07, 200)
    assert np.abs(np.interp(v, up[:, 1], up[:, 0]) - np.interp(v, c[::-1, 1], c[::-1, 0])).max() < 0.004      # whichever way the curve runs
    assert form.notched(curve, None, (0.3, 0.0)) is curve


def test_the_cheek_bone_ends_where_the_throat_begins(monkeypatch):
    """a preopercle traced on along the belly's outline (the living clownfish, 24 Dec) ends where the cheek turns under the throat, and the coat draws no shade down
    the middle of it. Planted: the line as traced, both bones on the midline and a dark crack between them. A bone that stays on the cheek is left as it is."""
    import json, os
    from creature_maker.record import adapt
    rec = adapt(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'records', 'beryx_splendens.json')); F = form.Form(rec)
    assert np.allclose(F._on_cheek(F.preop), F.preop)
    steep = [[0.185, 0.05], [0.20, 0.0], [0.20, -0.05], [0.192, -0.088]]; assert form.low_end(steep) == 3 and form.low_end(steep[::-1]) == 0      # (the grouper's: its top lies farther forward than its lower end)
    x0, y0 = F.preop[int(np.argmin([p[1] for p in F.preop]))]; jx = rec['jaw_joint'][0]; xs = np.linspace(x0 - 0.01, max(jx, 0.4 * x0), 8); low = [[float(x), float(sum(F.sec(np.array([x]))[0] - F.sec(np.array([x]))[1]))] for x in xs]
    top = sorted((p for p in np.asarray(F.preop).tolist() if p[1] > y0 + 0.02), key=lambda p: -p[1]); rec['cover'] = dict(rec['cover'], preop=top + low); E = rec['eye']; eye = (E['x'], E['y'], E['d'] / 2)
    def throat():
        G = form.Form(rec); p = next(q for q in G.PLATES if q['name'] == 'preopercle'); M = np.concatenate(p['free']); P = G.loft_point(np.linspace(0.03, x0, 60), np.full(60, np.pi)); c = np.tile([0.9, 0.3, 0.05], (60, 1))
        return np.min(np.abs(M[:, 2]) / G.HW(M[:, 0])), skin.to_lab(c)[0, 0] - skin.to_lab(skin.margins(c, P, G.PLATES, eye, {}))[:, 0].min()
    near, dark = throat(); assert near > 0.9 * np.sin(np.radians(form.PREOP_CLEAR)) and dark < 1.0, (near, dark)
    monkeypatch.setattr(form.Form, '_on_cheek', lambda self, line: line); near, dark = throat(); assert near < 0.05 and dark > 5, (near, dark)


def test_lip_rows_crowded_at_the_corner_are_drawn_in(monkeypatch):
    """the columns beside a mouth corner that lean together out along the lip come in until the rows run evenly, both sides alike; the others keep their reach.
    Planted: no drawing in (the rows crowd and the lips are dropped, the clownfish of 24 Dec), and a crowd far from the corner (nothing is drawn, it is reported)."""
    from creature_maker.cage import mouth
    def columns(at, NT=16):
        C = []
        for j in range(NT):
            i = min(j, NT - j); lean = 0.75 * ((i == at + 1) - (i == at)); d = np.array([0.5 * lean, 1.0, 0.0]); d /= np.linalg.norm(d); t = np.linspace(0, 1.2, 13)
            C.append(dict(P=np.array([i, 0, np.sign(j - NT / 2)]) * [1, 1, 0.0] + t[:, None] * d * [-1, 1, 1], arc=t, a=[0.4, 0.8, 1.1]))
        return C
    C = columns(4); q, drawn = mouth.draw_in(C, 4); assert q >= mouth.LIP_SPACE and 0 < drawn <= mouth.LIP_DRAW
    a = np.array([c['a'] for c in C]); assert np.allclose(a[1:8], a[:8:-1]) and np.allclose(a[[0, 1, 2, 7, 8]], [0.4, 0.8, 1.1]) and a[5, 0] < 0.4
    q, drawn = mouth.draw_in(columns(0), 7); assert q < mouth.LIP_SPACE and drawn == 0
    monkeypatch.setattr(mouth, 'LIP_NEAR', -1); q, drawn = mouth.draw_in(columns(4), 4); assert q < mouth.LIP_SPACE and drawn == 0
