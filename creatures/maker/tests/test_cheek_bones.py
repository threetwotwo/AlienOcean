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


def test_a_notched_edge_keeps_its_two_sides():
    """the inside of a bone is its inside all along, also where a deep notch runs toward the eye: told point by point, the sides swapped there and the coat drew a cross."""
    y = np.linspace(0.08, -0.08, 400); x = 0.4 - 0.03 * np.exp(-(y / 0.008) ** 2); M = np.c_[x, y, 0.05 + 0 * y]
    g = np.stack(np.meshgrid(np.linspace(0.36, 0.41, 80), np.linspace(-0.03, 0.03, 80)), -1).reshape(-1, 2); P = np.c_[g, np.full(len(g), 0.05)]
    for free in (M, M[::-1]):
        (_, on, o, r, _), = skin._edges(P, [dict(name='preopercle', free=[free])], (0.3, 0.06), 0.01)
        out = P[on, 0] - np.interp(-P[on, 1], -y, x); far = np.abs(out) > 0.002; assert far.sum() > 500 and (np.sign(o[far]) == np.sign(out[far])).mean() > 0.995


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


def test_a_lips_rows_stand_evenly_round_the_corner():
    """the ways out from a lip with a bend: inside it they meet and cross, and the ways past the meeting are left out, so a row never runs back on itself
    (planted: all of them kept, it does). ease() evens the loops behind a band that stands out into their patch and turns no face over
    (planted: the unguarded mean of mesh.relax_rings and mouth.harmonic_patch, which slides across the band)."""
    from creature_maker.cage import mouth
    u = np.linspace(-1, 1, 61); q = np.linspace(0, np.pi / 2, 9)[1:-1]; h = u[u <= -0.3]      # a lip that turns a corner of radius 0.3, its rows 0.5 inside it
    foot = np.r_[np.c_[h, 0 * h], np.c_[-0.3 + 0.3 * np.sin(q), 0.3 - 0.3 * np.cos(q)], np.c_[0 * h, -h[::-1]]]; foot = np.c_[foot, np.zeros(len(foot))]; n = len(foot); run = np.gradient(foot, axis=0); run /= np.linalg.norm(run, axis=1)[:, None]
    P = foot + 0.5 * np.c_[-run[:, 1], run[:, 0], np.zeros(n)]; back = lambda k: int(((np.diff(P[k], axis=0) * (run[k][1:] + run[k][:-1])).sum(1) <= 0).sum())
    keep = mouth.along(P, foot, np.full(n, 0.5), run); assert back(np.arange(n)) > 3 and back(keep) == 0 and keep[0] == 0 and keep[-1] == n - 1, (back(np.arange(n)), back(keep))
    N = 48; a = 2 * np.pi * np.arange(N) / N; ray = np.c_[np.sin(a), np.cos(a)]; r = 1 + 1.6 * np.exp(-((a - np.pi / 2) / 0.12) ** 2); inner, outer = r[:, None] * ray, 3.2 * ray
    stack = lambda: [(1 - k / 5) * inner + k / 5 * outer for k in range(6)]; assert mouth.turned_over(stack()) == 0
    out, bad = mouth.ease(stack()); assert bad == 0 and mouth.turned_over(out) == 0
    assert mouth.turned_over(mouth.harmonic_patch(stack(), list(range(N)))) > 0


def test_the_covers_own_edge_wears_no_shade_and_the_flanks_scales_run_up_to_it():
    """the mesh carries the cover's skin past the bone's end: that lip is the cover's, pale, and the shade and the scales begin behind it. Below, the body's lip lies up inside the
    cover's outline and is the body's all the same. Planted: the edge where the form's bone ends (a flat grey ribbon on the trevally's opening cover, 26 Dec)."""
    y = np.linspace(0.08, -0.08, 17); col = lambda x: np.c_[x + 0 * y, y, 0.05 + 0 * y]; xs = [0.44, 0.47, 0.49, 0.5, 0.506, 0.504, 0.52, 0.55, 0.6]; V = np.concatenate([col(x) for x in xs]); n = len(y)      # (the lip, column 5, tucked in under the edge, column 4)
    F = [[c * n + i, c * n + i + 1, (c + 1) * n + i + 1, (c + 1) * n + i] for c in range(len(xs) - 1) if c != 4 for i in range(n - 1)]; cuts = [(list(range(4 * n, 5 * n)), list(range(5 * n, 6 * n)))]
    t = np.linspace(0.02, 0.98, 12); a, b = [q.ravel() for q in np.meshgrid(t, t)]; P = np.concatenate([V[f[0]] * ((1 - a) * (1 - b))[:, None] + V[f[1]] * (a * (1 - b))[:, None] + V[f[2]] * (a * b)[:, None] + V[f[3]] * ((1 - a) * b)[:, None] for f in F]); at = np.repeat(np.arange(len(F)), len(a))
    bone = [dict(name='gill cover', free=[col(0.5)])]; eye = (0.3, 0.03); real = skin.real_edges(bone, V, F, cuts, at); grey = np.full((len(P), 3), 0.5); mid = np.abs(P[:, 1]) < 0.03; cover = np.array([f[0] < 4 * n for f in F])[at]
    def seen(plates): return (skin.to_lab(skin.margins(grey, P, plates, eye, {})) - skin.to_lab(grey))[:, 0], skin.bare_rim(P, plates, eye)
    d, k = seen(real); lip = mid & cover & (P[:, 0] > 0.5005) & (P[:, 0] < 0.5045); behind = mid & ~cover & (P[:, 0] > 0.509) & (P[:, 0] < 0.511); meet = mid & ~cover & (np.abs(P[:, 0] - 0.506) < 0.0008)
    assert d[lip].min() > -2 and d[behind].max() < -8 and k[behind].min() > 0.95 and k[lip].max() < 0.05, (d[lip].min(), d[behind].max(), k[behind].min())
    assert meet.sum() > 20 and d[meet].min() > -1      # (where the two sides touch on the map there is no jump)
    d, k = seen(bone); assert d[lip].max() < -8 and d[meet].max() < -8      # planted
    assert skin.real_edges(bone, V, F, [], at) is bone      # a fish without a slit keeps its bone's edge
