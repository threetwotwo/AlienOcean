"""the head's form behind and over the eye, and the eye's round outline (form._crown_table, form._brow_table, near.round_rims, eye.dome_mesh), with planted faults."""
import copy, os
import numpy as np
import pytest
from creature_maker import form as F, record
from creature_maker.cage import eye, near

TREV = os.path.join(os.path.dirname(__file__), '..', '..', 'tracer', 'tests', 'data', 'trevally_record.json')


@pytest.fixture(scope='module')
def trev(): return record.adapt(TREV)


def width(f, x, d):
    """half the body's width at depth d under the back's edge."""
    c, a, b = f.sec(np.asarray(x, float)); u = 1 - d / a; return b * f._wnorm0(x, u) * f._tissue(x, u)


def trough(f):
    """how deep the skin over the eye dips under a sheet drawn from the swelling round the eye to the roof (eye radii, the worst section)."""
    worst = 0.0
    for x in f.ex + f.er * np.linspace(-1.2, 1.2, 13):
        c, a, _ = f.sec(np.array([x])); d = np.linspace(1e-4, float(c[0] + a[0] - f.eyy - 1.8 * f.er), 160)
        if d[-1] < 0.3 * f.er: continue
        z = width(f, np.full(len(d), x), d); h = []
        for j in range(len(d)):
            while len(h) > 1 and (z[h[-1]] - z[h[-2]]) * (d[j] - d[h[-2]]) <= (z[j] - z[h[-2]]) * (d[h[-1]] - d[h[-2]]): h.pop()
            h.append(j)
        worst = max(worst, float((np.interp(d, d[h], z[h]) - z).max()) / f.er)
    return worst


def test_the_skin_over_the_eye_is_one_sheet_to_the_roof(trev, monkeypatch):
    a = trough(F.Form(trev)); monkeypatch.setattr(F, 'BROW_FROM', 0.0); b = trough(F.Form(trev)); assert a < 0.004 and b > 0.008, (a, b)      # planted: the crown and the swelling with a groove between them


def test_the_neck_runs_on_from_the_skull_without_a_step(trev, monkeypatch):
    def steep(f): x = np.linspace(f.ex + 1.5 * f.er, 0.5, 200); return -np.gradient(width(f, x, 0.02), x).min()
    a = steep(F.Form(trev)); monkeypatch.setattr(F, 'CROWN_EYE', 9.0); b = steep(F.Form(trev)); assert a < 0.25 and b > 1.5 * a, (a, b)      # planted: the round head whole to the gill cover, then gone within a tenth of the body


def ring(r, uneven, h=0.0, n=20):
    t = np.linspace(0, 2 * np.pi, n, endpoint=False) + uneven * np.sin(5 * np.linspace(0, 2 * np.pi, n, endpoint=False)); return np.stack([r * np.cos(t), r * np.sin(t), np.full(n, h)], -1)


def corner(P):
    """the sharpest turn of a closed line over what an even oval of as many points turns."""
    e = np.roll(P, -1, 0) - P; u = e / np.linalg.norm(e, axis=1)[:, None]; L = np.linalg.norm(e, axis=1); k = np.arccos(np.clip((u * np.roll(u, 1, 0)).sum(1), -1, 1)) / (0.5 * (L + np.roll(L, 1))); return float(k.max() * np.linalg.norm(P - P.mean(0), axis=1).mean())


def test_the_eye_is_round_however_its_ring_is_cut():
    r = 0.02; R = [ring(r * q, 0.12, h) for q, h in ((2.0, -0.01), (1.4, -0.004), (1.2, -0.001), (1.0, 0.0), (1.0, -0.01))]; V0 = np.concatenate(R); ids = [list(range(20 * k, 20 * k + 20)) for k in range(5)]
    C = dict(openings=dict(eye_rings=[ids]), eyes=[dict(c=[0, 0, 0], n=[0, 0, 1], r=r)]); B = V0[ids[3]]
    for _ in range(2): B = np.stack([0.75 * B + 0.125 * (np.roll(B, 1, 0) + np.roll(B, -1, 0)), 0.5 * (B + np.roll(B, -1, 0))], 1).reshape(-1, 3)
    a, b = corner(near.round_rims(C, V0, B)), corner(B); assert a < 1.25 and b > 1.4, (a, b)      # planted: the line as the cuts alone draw it
    e = dict(c=np.zeros(3), n=np.array([0, 0, 1.0]), r=r, optics=dict(iris_seat=0.0)); loop = eye.rim_loop(V0, ids[3], ids[2], np.zeros(3), np.array([0, 0, 1.0]))
    D = np.array(eye.dome_mesh(e, loop, 0.6)['V'])[:eye.DOME_SEG]; dph, drho, _, _ = loop['dense']; q = np.arctan2(D[:, 1], D[:, 0]); o = np.argsort(q)
    assert corner(D) < 1.25 and (np.interp(dph, q[o], np.hypot(D[o, 0], D[o, 1]), period=2 * np.pi) >= drho).all()      # and it reaches under the skin's edge all round


def test_a_smile_turns_the_upper_jaw_bone_whole():
    from creature_maker.record import stylize
    ln = [[0.0, 0.0], [0.03, -0.012], [0.06, -0.024], [0.09, -0.036]]; mx = [[0.02, 0.004], [0.06, -0.01], [0.09, -0.025], [0.13, -0.06]]
    o = dict(eye=dict(d=0.06, orbit=0.07), mouth=dict(line=[list(p) for p in ln], maxilla_h=0.02), lips=dict(up=[0.01], lo=[0.01], out_up=0.003, out_lo=0.003), jaw_joint=[0.145, -0.06], maxilla=dict(knob=[0.02, 0.0], line=[list(p) for p in mx]),
             jaw=dict(dentary=[[0.0, -0.01, 0.0], [0.09, -0.045, 0.02], [0.14, -0.07, 0.03]], low=None), cover=dict(apex_x=None), outline=dict(hw=[[0, 0.01], [1, 0.01]]))
    stylize(o, dict(smile=0.65), lambda *a: None); new, mx = np.array(o['maxilla']['line']), np.array(mx); lift = new[:, 1] - mx[:, 1]; jaw = np.array(o['jaw']['dentary'])[:, 1] - np.array([-0.01, -0.045, -0.07])
    corner = o['mouth']['line'][-1][1] - ln[-1][1]; assert corner > 0.02 and abs(lift[2] - corner) < 0.15 * corner and lift[3] > lift[2] and jaw[2] < 0.1 * jaw[1]      # (the lower jaw stays on its joint)
    gaps = lambda v: np.linalg.norm(v[:, None] - v[None], axis=-1); assert np.abs(gaps(new) - gaps(mx)).max() < 1e-9      # one bone: it turned, it did not bend
    bent = mx + np.c_[0 * mx[:, 0], np.interp(mx[:, 0], [0.02, 0.09], [0.0, corner])]; assert np.abs(gaps(bent) - gaps(mx)).max() > 2e-3      # planted: each point lifted by itself, a frown over a clownfish's smile


def test_the_iris_is_made_of_strands_that_run_outward():
    from creature_maker.eye_look import maps as M
    x, y, s, _ = M.grid(512); k = np.clip((s - 0.5) / 0.45, 0, 1); fine, bun = M.strands(x, y, k)
    def along(a):      # how alike a strand is to itself a third of the iris further out (each stretch let slip a little), and to its neighbour 3 deg round
        th = np.linspace(0, 2 * np.pi, 720, endpoint=False); at = lambda r: a[np.clip(((1 - r * np.sin(th)) * 256).astype(int), 0, 511), np.clip(((1 + r * np.cos(th)) * 256).astype(int), 0, 511)]
        c = lambda p, q: float(np.corrcoef(p, q)[0, 1]); w = lambda p, q: float(np.mean([max(c(p[i:i + 40], np.roll(q, d)[i:i + 40]) for d in range(-5, 6)) for i in range(0, 720, 40)]))
        return w(at(0.63), at(0.77)), c(at(0.7), np.roll(at(0.7), 6))
    out, side = along(fine); rng = np.random.default_rng(0); from scipy.ndimage import gaussian_filter
    chance, _ = along(gaussian_filter(rng.standard_normal((512, 512)), 1.2)); assert out > chance + 0.2 and side < 0.2, (out, chance, side)      # planted: platelets alone, the same every way
    st = np.exp(0.22 * fine); assert 0.12 < np.std(np.log(st[(k > 0.2) & (k < 0.8)])) < 0.35


def test_a_pits_shade_runs_out_with_its_depth():
    """the pit at the mouth's corner is one sunk vertex among its faces: its shade is deepest there and gone at the faces' far edges, so the map shows
    no step along them. Planted: one share over the whole faces (a dark triangle at the corner of the snapper's mouth)."""
    from creature_maker import maps
    ring = np.linspace(0, 2 * np.pi, 9)[:-1]; UV = np.r_[[[0.5, 0.5]], 0.5 + 0.3 * np.c_[np.cos(ring), np.sin(ring)]]
    F = [[0, 1 + k, 1 + (k + 1) % 8] for k in range(8)]; k = maps.sunk_shade(F, [UV[f] for f in F], 9, {0}, 256, 0.55)
    step = lambda m: max(np.abs(np.diff(m, axis=0)).max(), np.abs(np.diff(m, axis=1)).max())
    assert abs(k[128, 128] - 0.55) < 0.02 and k[2, 2] == 1 and step(k) < 0.03, (k[128, 128], step(k))
    flat = np.where(k < 1, 0.55, 1.0); assert step(flat) > 0.4
    floor = maps.sunk_shade(F, [UV[f] for f in F], 9, set(range(9)), 256, 0.55); assert abs(floor[128, 100] - 0.55) < 1e-6      # a floor of its own (a nostril): dark all over


def test_a_snout_is_no_sharper_than_a_parabola(trev, monkeypatch):
    """a clownfish's top view as traced (one knot between the tip and 4 %): a wedge with a waist behind the nose's round."""
    r = copy.deepcopy(trev); r['outline']['hw'] = [[0, 0], [0.02, 0.0137], [0.04, 0.0375], [0.06, 0.0545]] + [p for p in r['outline']['hw'] if p[0] > 0.1]; m = np.array(r['mouth']['line'], float); m[:, 0] = m[:, 0].min() + (m[:, 0] - m[:, 0].min()) * 0.032 / np.ptp(m[:, 0]); r['mouth']['line'] = m.tolist()
    x = np.linspace(0.003, 0.05, 48); dent = lambda f: float(np.diff(f.HW(x) ** 2, 2).max()) / float(np.diff(f.HW(x) ** 2).mean())      # half-width squared bends the wrong way: a waist
    a = F.Form(r); assert dent(a) < 1e-6 and a.HW(0.01) > 0.018 and abs(float(a.HW(0.06)) - 0.0545) < 0.003, (dent(a), a.HW(0.01), a.HW(0.06))
    monkeypatch.setattr(F, 'SNOUT_FROM', 0.0); b = F.Form(r); assert dent(b) > 0.05 and b.HW(0.01) < 0.012, (dent(b), b.HW(0.01))      # planted: the trace as it stands


def test_a_shade_lies_in_the_folds_and_nowhere_else():
    """23 Dec: the near level's shade was read off how slowly the form's field rose over the skin, and that field is no true distance: a clownfish's bare throat wore dark drips, its lips' grooves none. It is
    read off the skin itself now: a round snout has none, a groove has, and a lip is not shaded by the one it meets."""
    from creature_maker.cage import near
    u, v = np.meshgrid(np.linspace(-1.2, 1.2, 121), np.linspace(-1.2, 1.2, 121), indexing='ij'); d = np.stack([np.sin(v) * np.cos(u), np.sin(u), np.cos(v) * np.cos(u)], -1); r = 0.08
    def lay(groove): R = r - groove * np.exp(-(v / 0.05) ** 2); return (d * [0.7, 1.2, 1.0] * R[..., None]).reshape(-1, 3)
    i = np.arange(121 * 121).reshape(121, 121); F = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4); m = i[20:-20, 20:-20].ravel(); flat = np.zeros(len(i.ravel()))
    def shade(V, side=flat): N = near.vnormals(V, [list(q) for q in F]); N = N * np.sign((N * V).sum(1))[:, None]; return near.shade(V, N, m, [list(q) for q in F], side)
    smooth, cut = shade(lay(0.0)), shade(lay(0.006)); mid = i[20:-20, 60]
    assert smooth.max() < 0.02 and cut[mid].min() > 0.2 and np.median(cut[i[20:-20, 30]]) < 0.02, (smooth.max(), cut[mid].min())
    jaws = np.sign(v).ravel() + 0.0; jaws[i[:, 60]] = 1.0; assert shade(lay(0.006), jaws)[mid].mean() < 0.8 * cut[mid].mean()      # planted: the groove's far wall counted as the other jaw's


def test_the_head_ring_goes_round_a_big_eye_on_a_curve(monkeypatch):
    """the ring the mouth's loops run out to is pulled forward by the columns that graze the eye, and the column beside follows (mouth.RING_TURN). Planted: without
    that rule the next column stands where it would without an eye, and the loops shear into a crease over the nose (bluestripe snapper with its living eye)."""
    from creature_maker.cage import CageBuilder, mouth
    from creature_maker.chart import Chart
    R = record.adapt(TREV); R['eye']['d'] *= 1.5; R['eye']['orbit'] *= 1.5
    f = F.Form(R); c = Chart(f)

    def steepest():
        B = CageBuilder(f, c, R); B.blk = eye.blocks(B); mouth.plan(B); X, TH = B.mouth.XK, B.T.TH; assert X.min() < X.max() - .01      # the eye does pull the ring
        way = lambda j, b: np.linalg.norm(np.subtract(*f.loft_point(np.array([X[b], X[b]]), np.array([TH[j], TH[b]]))))
        return max((X[j] - X[b]) / way(j, b) for j in range(len(X)) for b in (j - 1, (j + 1) % len(X)))
    assert steepest() <= mouth.RING_TURN + 1e-6
    monkeypatch.setattr(mouth, 'RING_TURN', 99.0); assert steepest() > 1.4


def test_a_cell_that_spans_a_swell_gets_a_row():
    """a strip of cells round a barrel, one column missing on some of its rings: the row is put in there, on the skin, and closes in triangles; a full strip is left
    alone, and so is an edge that carries a crease (cage/spans.py: the snapper's lower cheek, between a big eye's block and the gill's lower leg)."""
    from types import SimpleNamespace as NS
    from creature_maker.cage import spans
    from creature_maker.mesh import CageMesh
    loft = lambda x, t: np.stack([np.asarray(x) * np.ones_like(t), .1 * np.cos(t), .1 * np.sin(t)], -1); form = NS(loft_point=loft)

    def barrel(wide, sharp=(), at=0.):
        m = CageMesh(); th = np.array([.4, .9, 1.4, 1.9]) + at; g = []
        for i in range(6): t = th + (np.array([0, 0, .55, .55]) if i in wide else 0); g.append([m.add_v(loft(.05 * i, a), .05 * i, a % (2 * np.pi)) for a in t])
        for i in range(5):
            for j in range(3): m.add_face([g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]], 'body')
        B = NS(mesh=m, form=form, sharp=[(g[i][1], g[i][2]) for i in sharp], tail_ring=[]); spans.close(B); return B
    B = barrel((2, 3)); V = np.array(B.mesh.verts); F = B.mesh.faces
    assert len(B.spans) == 2 and np.allclose(np.hypot(V[:, 1], V[:, 2]), .1) and sorted(map(len, F)).count(3) == 2
    E = {}
    for f in F:
        for a, b in zip(f, f[1:] + f[:1]): E.setdefault(frozenset((a, b)), []).append((a, b))
    assert all(len(e) == 1 or (len(e) == 2 and e[0] == e[1][::-1]) for e in E.values()) and sum(len(e) == 1 for e in E.values()) == 16      # sewn, one way round, no new hole
    assert max(spans.bow(form, B.mesh.vuv[a], B.mesh.vuv[b])[0] for a, b in (tuple(e) for e in E)) <= spans.SAG
    assert len(barrel((2, 3), at=2 * np.pi - 1.95).spans) == 2      # a right-flank cell that ends on the back's midline, where the angle starts again at 0
    assert barrel(()).spans == [] and len(barrel((2, 3), sharp=(3,)).spans) == 1


def test_how_bright_an_iris_is_belongs_to_the_species(monkeypatch):
    """a record that says so has its own darker iris and a thin ring in its own colour (24 Dec: a clownfish with every fish's pale ring stopped reading as
    one); a record that says nothing keeps the style's. Planted: the pale ring."""
    from creature_maker.eye_look import maps as M
    from creature_maker import ao_style
    ST = dict(ao_style.PROFILES['nemo']['eye'], uneven=0.0); x, y, s, _ = M.grid(256); uv = dict(pupil=0.6, iris_edge=0.97); col = np.full((256, 256, 3), 0.3); L = np.array([0.2126, 0.7152, 0.0722])
    draw = lambda **lk: M.styled_iris(col, dict(iris=[0.66, 0.31, 0.06], look=dict(iris2='#d9a441', **lk)), uv, x, y, s, ST)
    old, own = draw(inner=0.06, bright=1.0, strands=1.0), draw(inner=0.06, ring=0.55, bright=0.55, strands=1.0); mid = (s > 0.75) & (s < 0.9); at = (s > 0.605) & (s < 0.615); out = (s > 0.65) & (s < 0.67)
    assert abs((own[mid] @ L).mean() / (old[mid] @ L).mean() - 0.55) < 0.09      # (the style's own is clipped at full red here and there)
    pale = lambda a: float(a[at].mean(0).min() / a[at].mean(0).max()); assert pale(own) < 0.2 and pale(old) > 0.3, (pale(own), pale(old))
    assert (own[at] @ L).mean() > 1.5 * (own[mid] @ L).mean() and (own[out] @ L).mean() < 0.6 * (own[at] @ L).mean()      # one thin ring, and dark right behind it
    # `edge` 1 and few strands: the ring's own orange runs evenly out to the rim, no dark circle round the eye (a living clownfish, 24 Dec). Planted: the style's dark edge
    rim = (s > 0.92) & (s < 0.96); even = lambda a: ((a[rim] @ L).mean() / (a[mid] @ L).mean(), (a[mid] @ L).std() / (a[mid] @ L).mean()); f0, r0 = even(own); f1, r1 = even(draw(inner=0.06, ring=0.55, bright=0.55, edge=1.0, strands=0.3))
    assert f0 < 0.75 < 0.9 < f1 and r1 < 0.85 * r0, (f0, f1, r0, r1)
    # an iris measured dark stays dark where its look says nothing, and grey-brown, not the silver's beige (snapper, 25 Dec). Planted: every iris at the style's light and lean
    snap = lambda k: (monkeypatch.setattr(M, 'IRIS_MID', k), M.styled_iris(col, dict(iris=[0.306, 0.278, 0.298], look=dict(iris2='#40313b', silverC='#c9a640')), uv, x, y, s, ST)[mid].mean(0))[1]
    dark, beige = snap(M.IRIS_MID), snap(1e-3); assert dark @ L < 0.6 * (beige @ L) and dark[2] / dark[0] > 1.5 * beige[2] / beige[0], (dark, beige)


def test_a_living_iris_is_not_one_even_ring():
    """the gold is widest and brightest under the pupil and thin over it, the iris glows beside it and is dark over the top (four living snappers, 25 Dec: one even ring read as a
    button); an iris the record draws whole, a clownfish's, stays as it is"""
    from creature_maker.eye_look import maps as M
    from creature_maker import ao_style
    ST = ao_style.PROFILES['nemo']['eye']; x, y, s, _ = M.grid(256); uv = dict(pupil=0.6, iris_edge=0.97); col = np.full((256, 256, 3), 0.3); L = np.array([0.2126, 0.7152, 0.0722])
    draw = lambda u, **lk: M.styled_iris(col, dict(iris=[0.36, 0.235, 0.165], look=dict(silverC='#c9a640', **lk)), uv, x, y, s, dict(ST, uneven=u)) @ L
    k = (s - 0.6) / 0.37; up = y / np.maximum(s, 1e-6); over, under = up > 0.7, up < -0.7; gold, mid = (k > 0.02) & (k < 0.12), (k > 0.5) & (k < 0.8)
    a, b = draw(1.0), draw(0.0); r = lambda P, m: P[m & over].mean() / P[m & under].mean()
    assert r(a, gold) < 0.6 * r(b, gold) and r(a, mid) < 0.75 * r(b, mid), (r(a, gold), r(b, gold), r(a, mid), r(b, mid))
    near, far = (k > 0.2) & (k < 0.35) & under, (k > 0.6) & (k < 0.75) & under; assert a[near].mean() / a[far].mean() > 1.3 * b[near].mean() / b[far].mean()
    own = dict(bright=0.62, ring=0.8, inner=0.06); assert np.allclose(draw(1.0, **own), draw(0.0, **own))


def test_a_jaw_bone_under_thick_skin_hardly_shows():
    """record mouth.maxilla_show 0.3 (a clownfish): the upper jaw bone's edge and the gum fold round the corner stand at under half of a bare bone's height, and the front of the lips stays; every fish's
    bar runs smooth, no corner sharper than 12 degrees between its steps (25 Dec: a hook at the mouth's corner that sulked, a kink in the glint)"""
    import os
    from creature_maker.face import Face, tube
    from creature_maker.form import Form
    from creature_maker.record import adapt
    F = Form(adapt(os.path.join(os.path.dirname(__file__), '..', '..', 'tracer', 'tests', 'data', 'trevally_record.json'))); mo = F.rec['mouth']
    def face(show): mo['maxilla_show'] = show; return Face(F)
    bare, thick = face(1.0), face(0.3); d = np.diff(bare.mx, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True); assert np.degrees(np.arccos(np.clip((d[1:] * d[:-1]).sum(1), -1, 1))).max() < 12
    c = bare.mx[-5:-1, :2]; x = np.r_[c[:, 0], c[:, 0]]; y = np.r_[c[:, 1], c[:, 1] + 0.03]; P = np.stack([x, y, F.z_on(x, y)], -1); rise = lambda f: (lambda h: h[:4] - h[4:])(-f.sd(P)); a, b = rise(bare), rise(thick)
    assert np.all(a > 0.0015) and np.all(b < 0.5 * a), (a, b)
    tip = bare.M[2:5]; assert np.abs(bare.sd(tip) - thick.sd(tip)).max() < 0.0012


def test_a_silver_iris_shows_the_sheet_under_its_stain():
    """the engine lights a sheet of silver under the iris (25 Dec): as much of it as the record's mirror share says, tinted by its silver but never dyed; an iris in the face's own colour (a clownfish) has none"""
    from creature_maker.eye_look import maps as M
    from creature_maker import ao_style
    ST = ao_style.PROFILES['nemo']['eye']; f = lambda **lk: M.foil(dict(silver=0.42, look=lk), ST); snap = f(silver=0.6, silverC='#c9a640')
    assert abs(snap[3] - 0.9) < 1e-6 and snap[0] > snap[1] > snap[2] > 0.1, snap
    assert f(silver=0.2)[3] < 0.35 and f(ring=0.8, silver=0.6)[3] == 0.0 and f(ring=0.8, foil=0.5)[3] == 0.5 and max(f(silver=2.0)) <= 0.9


def test_the_upper_jaw_ends_in_a_blunt_blade_over_a_thick_lower_lip():
    """record mouth.plate (a perch-like fish, 25 Dec: two lips that thinned to points read as tusks): the blade is a third of the eye's width tall at its end and stands out over the skin round it and
    over the lower lip, which stays thick to the corner; the lower jaw's own skin carries none of it, so it stays behind when the mouth opens"""
    import os
    from creature_maker.face import Face, PLATE_OUT
    from creature_maker.form import Form
    from creature_maker.record import adapt
    F = Form(adapt(os.path.join(os.path.dirname(__file__), '..', '..', 'tracer', 'tests', 'data', 'trevally_record.json'))); mo = F.rec['mouth']; bare = Face(F); mo['plate'] = 1.0; f = Face(F)
    bare.show = 0.0; c, r = f.blade[-1, :2], f.bladeR[-1]; assert 0.28 < r / F.er < 0.42 and f.rl[12] > 1.25 * bare.rl[12] and abs(f.rl[0] / bare.rl[0] - 1) < 0.05
    on = lambda x, y: np.stack([x, y, F.z_on(x, y)], -1); e = f.blade[-1, :2] - f.blade[-8, :2]; e /= np.linalg.norm(e); n = np.array([-e[1], e[0]]); mid = f.blade[-12, :2] - 0.6 * f.bladeR[-12] * n
    inside = on(np.array([mid[0]]), np.array([mid[1]])); round_ = np.array([mid + n * (r + 0.006), c + e * (r + 0.006)]); round_ = on(round_[:, 0], round_[:, 1])
    h = lambda G, P, **k: -G.sd(P, **k); rise = lambda P: h(f, P) - h(bare, P); assert rise(inside)[0] > 0.5 * PLATE_OUT and np.abs(rise(round_)).max() < 0.2 * PLATE_OUT, (rise(inside), rise(round_))      # (against the same face without it or the old thin bar: the cheek swells there too)
    under = f.M[13:16] + [0, 0.001, 0]; low = f.sd(under, jaw=-np.ones(3)) - f.sd(under, jaw=np.ones(3)); assert low.min() > 0.4 * PLATE_OUT, low


def test_soft_lips_are_full_in_the_middle_and_grow_into_the_cheek(tmp_path):
    """record mouth.soft (living clownfish head-on, 26 Dec): the lips stand further out over the slit than before, sink under the skin toward the corner, and the mouth's shade fades there; unsaid, nothing changes."""
    import copy
    import json
    import os
    from creature_maker.face import Face
    from creature_maker.form import Form
    from creature_maker.record import adapt
    D = json.load(open(os.path.join(os.path.dirname(__file__), '..', '..', 'tracer', 'tests', 'data', 'trevally_record.json'))); E = copy.deepcopy(D); E['record']['mouth']['soft'] = 0.8
    put = lambda n, R: (tmp_path / n).write_text(json.dumps(R)) and str(tmp_path / n); a, b = (Face(Form(adapt(put(n, R)))) for n, R in (('a.json', D), ('b.json', E)))
    ra, rb = a.ru, b.ru; proud = lambda f: np.einsum('ij,ij->i', f.Cu - f.M, f.N) + f.ru
    assert (proud(b) - proud(a))[1] > 0.08 * ra[1] and (proud(b) - proud(a))[20] < -0.2 * ra[20] and rb[20] < 0.75 * ra[20]
    q = b.quiet(b.M); assert q[1] > 0.99 and q[20] < 0.45 and b.quiet(b.M + [0.2, 0, 0]).min() > 0.99 and (a.quiet(a.M) == 1).all()


def test_pouting_lips_stand_off_in_the_middle_only_and_no_lip_wears_scales(tmp_path):
    """record mouth.pout (living sergeant majors, 26 Dec): both lips stand out over the slit and are where they were at the corner; planted: along the whole line (one heavy frown head-on). And scales stop short of every fish's lips."""
    import json
    from creature_maker.form import Form
    from creature_maker.face import Face
    from creature_maker.record import adapt
    D = json.load(open(os.path.join(os.path.dirname(__file__), '..', '..', 'tracer', 'tests', 'data', 'trevally_record.json'))); E = copy.deepcopy(D); E['record']['mouth']['pout'] = 0.5
    put = lambda n, R: (tmp_path / n).write_text(json.dumps(R)) and str(tmp_path / n); a, b = (Face(Form(adapt(put(n, R)))) for n, R in (('a.json', D), ('b.json', E)))
    for A, B, r in ((a.Cu, b.Cu, a.ru), (a.Cl, b.Cl, a.rl)):
        out = np.linalg.norm(B - A, axis=1) / r; assert out[1] > 0.4 and out[-1] < 0.02
    k = a.bare_lips(np.r_[a.M, a.Cu, a.Cl]); far = a.bare_lips(a.M + [0, 5 * a.rm, 0]); assert k.max() < 0.05 and far[-1] > 0.95 and a.bare_lips([[0.5, 0, 0.1]])[0] == 1


def test_a_lips_own_colour_ends_where_the_lip_ends(tmp_path):
    """record mark `on`: "lips" (26 Dec: a sergeant major's blue ran off its small mouth onto the chin, and grey lay over half a snapper's lips): whole on both rolls, gone two radii off them, none on the flank; planted: the mouth's line
    alone, whose reach at the corner, where a roll is thin, was wider than the lip."""
    from creature_maker.form import Form
    from creature_maker.face import Face
    from creature_maker.record import adapt
    F = Face(Form(adapt(os.path.join(os.path.dirname(__file__), '..', '..', 'tracer', 'tests', 'data', 'trevally_record.json'))))
    up = F.Cu + [0, 1, 0] * F.ru[:, None]; lo = F.Cl - [0, 1, 0] * F.rl[:, None]; n = int(0.6 * len(up))
    assert F.on_lips(up).min() > 0.9 and F.on_lips(lo).min() > 0.9 and F.on_lips([[0.5, 0, 0.1]])[0] == 0
    far = np.r_[(up + [0, 2 * F.rm, 0])[:n], (lo - [0, 2 * F.rm, 0])[:n]]; assert F.on_lips(far).max() < 0.05
    U, L, O = (lambda w: F.on_lips(up, w)), (lambda w: F.on_lips(lo, w)), (lambda q, w='over_lips': F.on_lips(q, w))      # (2 Jan: the upper lip alone, and the fold of the cheek over it: a bluefin trevally's olive lip and its blue line)
    assert U('upper_lip')[:n].min() > 0.9 and L('upper_lip')[:n].max() < 0.1; line = up[:n] + [0, 0.5 * F.rm, 0]; assert O(up[:n]).max() < 0.2 and O(line).max() > 0.6 and O(lo).max() < 0.05 and O(up + [0, 0.03, 0]).max() < 0.05 and O([[0.5, 0, 0.1]])[0] == 0
    from creature_maker.coat import skin      # (and no speck lies on them, though the layer would put one in every cell of the skin there)
    c = np.stack([np.interp(np.linspace(0, len(up) - 1, 400), np.arange(len(up)), up[:, i]) for i in range(3)], -1); roll = np.concatenate([c + 0.7 * F.rm * np.array([0, np.sin(w), np.cos(w)]) for w in np.linspace(-1, 1, 24)]); laid = lambda zone: skin.flecks(roll, roll[:, 0], roll[:, 1], zone, dict(size=0.006, group=[0.05, 0.99], fill=1.0, stray=1.0, bare=True), 0.0004)
    lip = F.on_lips(roll) > 0.9; assert lip.mean() > 0.3 and laid(np.ones(len(roll)))[lip].mean() > 0.1 and laid(F.off_lips(roll))[lip].max() < 0.01


def test_a_jacks_jaw_plate_widens_to_a_straight_cut_end(tmp_path):
    """record mouth.plate_end (three living bluefin trevallies, 25 Dec): the blade widens to the back and its end is cut straight: just behind it the skin is bare from edge to edge, and near both
    corners the blade still stands; the same blade unsaid is a round knob there, and the record's word reaches the form"""
    import copy
    import json
    import os
    from creature_maker.face import Face, PLATE_OUT
    from creature_maker.form import Form
    from creature_maker.record import adapt
    D = json.load(open(os.path.join(os.path.dirname(__file__), '..', '..', 'tracer', 'tests', 'data', 'trevally_record.json'))); D['record']['mouth']['plate'] = 1.0; E = copy.deepcopy(D); E['record']['mouth']['plate_end'] = 0.55
    put = lambda n, R: (tmp_path / n).write_text(json.dumps(R)) and str(tmp_path / n); F0, F1 = Form(adapt(put('a.json', D))), Form(adapt(put('b.json', E))); knob, f = Face(F0), Face(F1); assert knob.cut is None and f.bladeR[-1] > 1.4 * knob.bladeR[-1] and f.bladeR[-1] > 1.3 * f.bladeR[30]
    c, e, r = f.cut; n = np.array([-e[1], e[0]]); bare = copy.copy(f); bare.plate = 0.0
    at = lambda along, across: (lambda q: np.stack([q[:, 0], q[:, 1], F1.z_on(q[:, 0], q[:, 1])], -1))(c[:2] + along * r * e[:2] + np.asarray(across)[:, None] * r * n); far = lambda P: -(f.bar(P))
    assert far(at(-0.5, [-0.6, 0.0, 0.6])).min() > 0 and far(at(0.35, [-0.6, 0.0, 0.6])).max() < 0, (far(at(-0.5, [-0.6, 0.0, 0.6])), far(at(0.35, [-0.6, 0.0, 0.6])))
    assert -knob.bar(np.r_[[knob.blade[-1] + 0.5 * knob.bladeR[-1] * e]])[0] > 0      # (a round end reaches on)
    on = at(-0.5, [0.0]); behind = on + [float(-f.bar(on)[0]) + 0.0045, 0, 0]; assert f.on_lips(on)[0] > 0.9 * f.stands(1.0) and f.on_lips(behind)[0] < 0.05 < 0.5 * f.stands(1.0) < f.on_lips(behind, 'fold')[0] and f.on_lips(behind + [0.02, 0, 0], 'fold')[0] == 0      # (2 Jan: the fold of skin right behind the plate's end goes with it)
    assert f.on_lips(on, 'rolls')[0] < 0.05 and f.on_lips(f.Cl[:9], 'rolls').min() > 0.9      # (the two lips without the plate)


def test_an_iris_may_be_built_in_rings():
    """look.band = [where, half width, how dark]: a jack's iris has a brown band between two golds; look.line narrows the bright line at the pupil; unsaid, nothing changes"""
    from creature_maker.eye_look import maps as M
    from creature_maker import ao_style
    ST = ao_style.PROFILES['nemo']['eye']; x, y, s, _ = M.grid(256); uv = dict(pupil=0.45, iris_edge=0.92); col = np.full((256, 256, 3), 0.3); L = np.array([0.2126, 0.7152, 0.0722])
    draw = lambda **lk: M.styled_iris(col, dict(iris=[0.525, 0.396, 0.169], look=dict(strands=0.0, edge=1.0, **lk)), uv, x, y, s, dict(ST, uneven=0.0)) @ L
    k = (s - 0.45) / 0.47; at = lambda P, c: P[np.abs(k - c) < 0.03].mean(); a, b = draw(), draw(band=[0.48, 0.18, 0.75])
    assert at(b, 0.48) < 0.35 * at(a, 0.48) and at(b, 0.9) > 0.9 * at(a, 0.9) and at(b, 0.02) > 0.95 * at(a, 0.02), [at(b, c) / at(a, c) for c in (0.02, 0.48, 0.9)]
    assert at(draw(line=0.45), 0.12) < 0.9 * at(a, 0.12) and np.allclose(draw(line=1.0), a)



def test_the_coats_dark_bar_may_run_on_over_the_iris():
    """look.bar = [degrees over the snout, half width in eye radii, how dark]: a convict surgeonfish's iris shines before and behind its bar and is dark over and under the pupil; unsaid, nothing changes"""
    from creature_maker.eye_look import maps as M
    from creature_maker import ao_style
    ST = ao_style.PROFILES['nemo']['eye']; x, y, s, _ = M.grid(256); uv = dict(pupil=0.45, iris_edge=0.92); col = np.full((256, 256, 3), 0.3); L = np.array([0.2126, 0.7152, 0.0722])
    draw = lambda **lk: M.styled_iris(col, dict(iris=[0.525, 0.396, 0.169], look=dict(strands=0.0, edge=1.0, **lk)), uv, x, y, s, dict(ST, uneven=0.0)) @ L
    a, b = draw(), draw(bar=[90, 0.4, 0.8]); at = lambda P, u, v: P[np.hypot(x - u, y - v) < 0.05].mean()
    assert all(at(b, 0, v) < 0.3 * at(a, 0, v) for v in (-0.75, 0.75)) and all(at(b, u, 0) > 0.98 * at(a, u, 0) for u in (-0.75, 0.75))

def test_a_pupil_may_run_out_in_a_point():
    """look.point = [share, degrees over the snout]: the pupil's edge lies further out there and nowhere else; none given = the old round edge."""
    from creature_maker.eye_look import maps as M
    a = np.radians([15.0, 195.0, 105.0]); k = M.pointed(np.cos(a), np.sin(a), [0.12, 15])
    assert abs(k[0] - 1.12) < 1e-9 and np.abs(k[1:] - 1).max() < 0.002, k
    assert M.pointed(np.cos(a), np.sin(a), None) == 1.0


def test_a_nostril_with_no_room_for_a_hole_is_a_slit():
    """a cell too low for a round nostril takes a slit along it (NOSTRIL_SLIT), one too small for that still none."""
    from types import SimpleNamespace as NS
    from creature_maker.cage import small
    from creature_maker.mesh import SKIN_TAGS

    def lay(h):
        m = NS(verts=[[0, 0, 0.01], [0.012, 0, 0.01], [0.012, h, 0.01], [0, h, 0.01]], faces=[[0, 1, 2, 3]], ftag=[list(SKIN_TAGS)[0]], vuv=[[0, 0], [0.1, 0], [0.1, 0.1], [0, 0.1]])
        m.add_v = lambda p, u, v: (m.verts.append(list(p)), m.vuv.append([u, v]), len(m.verts) - 1)[2]
        m.add_face = lambda f, t: (m.faces.append(list(f)), m.ftag.append(t))
        B = NS(form=NS(z_on=lambda x, y: 0.01), mesh=m, rec=dict(nostrils=[dict(x=0.006, y=h / 2, r=0.0036, depth=0.0015)]), sharp=[], sink={}, rolls=lambda: [], junctions=lambda: [], commissures=[], eye=dict(rims=[], tucks=[]), mouth=NS(MROWS=[]))
        small.build_nostrils(B); return next(n for n in B.nostrils if n['side'] > 0)
    hole, slit, none = lay(0.0105), lay(0.0062), lay(0.003)
    assert hole['laid'] and abs(hole['r_slit'][0] - hole['r_slit'][1]) < 1e-9
    assert slit['laid'] and slit['r_slit'][0] < 0.75 * slit['r_slit'][1] and not none['laid'], (slit['r_slit'], none)


def test_a_record_quiets_its_gill_covers_line_as_well_as_its_cheek_bones(trev):
    """record skeleton.gills.show [cover, preopercle] reaches both plates the coat draws (coat/skin.margins); unsaid, both stand whole. Up to 26 Dec only the second did: a clownfish's cover cut a groove down its white band."""
    from creature_maker.coat import skin
    r = copy.deepcopy(trev); r['cover']['show'] = [0.4, 0.3]; one, two = ({p['name']: p for p in F.Form(q)._plates(q)} for q in (trev, r))
    assert [two[n]['show'] for n in ('gill cover', 'preopercle')] == [0.4, 0.3] and [one[n]['show'] for n in ('gill cover', 'preopercle')] == [1.0, 1.0]
    M = np.concatenate(two['gill cover']['free']); P = M[len(M) // 3] + np.array([[0.002, 0, 0]]); draw = lambda p: float(np.abs(skin.to_lab(skin.margins(np.full((1, 3), 0.6), P, [p], (0.2, 0.03), {'gap': 1.0})) - skin.to_lab(np.full((1, 3), 0.6))).max())
    assert 0.3 * draw(one['gill cover']) < draw(two['gill cover']) < 0.5 * draw(one['gill cover'])


def test_what_a_record_says_of_its_heads_scales_reaches_the_coat(tmp_path):
    """said and never read: for a day `front`, `show` and `net` stood in the sergeant major's record and changed nothing (26 Dec)"""
    import json
    D = json.load(open(TREV)); r = D['record']; f = tmp_path / 'r.json'
    def read(): f.write_text(json.dumps(D)); return record.adapt(str(f))['scales']
    r['scales'] = dict(r['scales'], net=0.8, head=dict(show=0.9, front=2.0, size=0.5, rim=[1.1, 1.4], _origin='x')); S = read()
    assert S['net'] == 0.8 and {k: S['head'][k] for k in ('show', 'front', 'size', 'rim')} == dict(show=0.9, front=2.0, size=0.5, rim=[1.1, 1.4])
    assert set(S['head']) >= {'cheek', 'opercle', 'nape'}                                      # ... beside where the head is scaled at all
    r['scales']['head'] = dict(fornt=1)
    with pytest.raises(ValueError, match='fornt'): read()


def test_a_record_says_how_high_the_ring_of_skin_round_its_eye_stands(tmp_path):
    """skeleton.eye.rim (x eye radius) and rim_low (its share under the eye): a clownfish's eyes stand in soft raised rings, most of all where it is seen head-on. Not stated: every fish's own as before."""
    import json
    D = json.load(open(TREV)); p = str(tmp_path / 'r.json')
    def ring(**k):
        r = copy.deepcopy(D); r['record']['skeleton']['eye'].update(k); json.dump(r, open(p, 'w')); f = F.Form(record.adapt(p)); m = f.orbit_margin() * f.er
        return [float(f.z_on(np.array([f.ex]), np.array([f.eyy + s * m]))[0]) for s in (1, -1)] + [f.er]
    a, b, c = ring(), ring(rim=F.ORBIT_TISSUE, rim_low=F.UNDER_EYE[1]), ring(rim=0.12, rim_low=0.8); assert np.allclose(a, b)
    over, under = (c[0] - a[0]) / a[2], (c[1] - a[1]) / a[2]; assert over > 0.03 and under > 0.03, (over, under)      # planted: the constants alone, 0.05 over the eye and a quarter of it under


def test_a_jaw_plates_hind_corner_lies_under_the_cheek(tmp_path):
    """26 Dec: the upper hind corner of a snapper's jaw plate stood out of the cheek, and its step, turned up to the light, was a white sliver behind the mouth (on a jack, a shiny knob). How far the plate stands
    out higher up its blunt end than past it, body lengths (planted: its upper edge left in the open there, BLADE_UNDER 1.02)."""
    import json
    from creature_maker import face
    raw = json.load(open(TREV)); R = raw.get('record', raw); R['mouth']['plate'] = 1.0; R['mouth'].pop('plate_end', None); (tmp_path / 'r.json').write_text(json.dumps(raw)); body = F.Form(record.adapt(str(tmp_path / 'r.json')))
    def step():
        f = face.Face(body); b, r = f.blade[-1], float(f.bladeR[-1]) * np.linspace(0.7, 1.3, 25); a = np.radians(np.linspace(20, 70, 11))[:, None]; x, y = b[0] + np.cos(a) * r, b[1] + np.sin(a) * r
        Q = np.c_[x.ravel(), y.ravel(), 0.8 * body.HW(x.ravel())]; d = (body.sd_body(Q) - f.sd(Q)).reshape(x.shape); return float((d[:, :5].mean(1) - d[:, -5:].mean(1)).max())
    now, was = step(), face.BLADE_UNDER; face.BLADE_UNDER = 1.02
    try: old = step()
    finally: face.BLADE_UNDER = was
    assert now < 0.0015 and old > 0.0025, (now, old)


def test_a_jaw_plate_under_thick_skin_runs_out_into_the_cheek(tmp_path):
    """26 Dec: a snapper's jaw plate hung under the corner of its mouth as a round pale lobe. With record mouth.maxilla_show low its rear end neither stands out nor wears the lips' colour, and its front is as it was
    (planted: shown whole)."""
    import json
    from creature_maker import face
    def end(show):
        raw = json.load(open(TREV)); M = raw.get('record', raw)['mouth']; M['plate'] = 1.0; M.pop('plate_end', None); M['maxilla_show'] = show; (tmp_path / 'r.json').write_text(json.dumps(raw)); body = F.Form(record.adapt(str(tmp_path / 'r.json')))
        f = face.Face(body); b, r = f.blade[-1], float(f.bladeR[-1]); Q = np.array([[b[0], b[1] - 0.6 * r, 0.8 * body.HW(np.array([b[0]]))[0]], [b[0], b[1] - 1.6 * r, 0.8 * body.HW(np.array([b[0]]))[0]]]); d = body.sd_body(Q) - f.sd(Q); return float(d[0] - d[1]), float(f.on_lips(Q[:1])[0])
    low, whole = end(0.2), end(1.0); assert low[0] < 0.4 * whole[0] and whole[0] > 0.002 and low[1] < 0.3 and whole[1] > 0.6, (low, whole)


def test_lips_grow_out_of_the_snout_and_thin_out_to_the_corner(tmp_path):
    """26 Dec: a sergeant major's lips were two pads set on its snout, a jack's upper lip a ledge. With record mouth.grown the skin sweeps onto the roll without a crease, and a small beak still stands out halfway to
    the corner (planted: unset)."""
    import json
    from creature_maker import face
    def lip(grown):
        raw = json.load(open(TREV)); M = raw.get('record', raw)['mouth']; M.pop('plate', None); M['pout'] = 0.8; M['grown'] = grown; (tmp_path / 'r.json').write_text(json.dumps(raw)); f = face.Face(F.Form(record.adapt(str(tmp_path / 'r.json'))))
        up = f.Cu[0] + np.array([[0.0, 1.35 * f.ru[0], 0.0]]) + f.N[0] * 0.4 * f.ru[0]; k = 14; proud = float(((f.Cu[k] - f.M[k]) * f.N[k]).sum() / f.ru[k]); return float(f.sd(up)[0] / f.ru[0]), proud      # (the crease over the lip: how much air stands in it; how far out the roll's middle lies)
    grown, pad = lip(1.0), lip(0.0); assert grown[0] < pad[0] - 0.05 and grown[1] > pad[1] + 0.1, (grown, pad)


def test_a_bony_faces_jaw_plate_slides_under_a_deeper_fold(tmp_path):
    """27 Dec: a jack's jaw plate hardly showed from the side (blind judge: "jaw less modelled"). Record mouth.plate_edge deepens the fold over it and nothing else: the plate itself stays where it was"""
    import json
    from creature_maker.face import Face
    def face(edge):
        raw = json.load(open(TREV)); M = raw.get('record', raw)['mouth']; M['plate'] = 1.0; M['plate_edge'] = edge; (tmp_path / 'r.json').write_text(json.dumps(raw)); return Face(F.Form(record.adapt(str(tmp_path / 'r.json'))))
    a, b = face(1.0), face(2.5); u = 0.6; c = np.array([np.interp(u, np.linspace(0, 1, len(a.blade)), a.blade[:, k]) for k in (0, 1)]); r = float(np.interp(c[0], a.blade[:, 0], a.bladeR))
    def rise(f, y):      # how far the skin lies over the unmarked head there
        z = np.linspace(0, 0.12, 2400); P = np.c_[np.full(len(z), c[0]), np.full(len(z), y), z]; return z[np.argmax(f.sd(P) > 0)]
    fold = rise(b, c[1] + r) - rise(a, c[1] + r); assert -0.002 < fold < -0.0003, fold; assert abs(rise(b, c[1]) - rise(a, c[1])) < 1e-4


def test_the_lips_fine_net_joins_the_chin_alike_on_both_sides():
    """Two columns of the lips to one of the chin's ring: one quad and one triangle each, and the triangle lay on the same side all round, so the net under the chin ran
    lopsided over the midline (a kink under the clownfish's chin, 2 Jan 2027)."""
    from creature_maker.cage.mouth import transition_band
    from creature_maker.mesh import CageMesh
    L = 16; colu = sorted([float(j) for j in range(L)] + [j + .5 for j in range(4)] + [j + .5 for j in range(12, 16)]); m = CageMesh()
    def ring(r, at): t = 2 * np.pi * np.array(at) / L; return [m.add_v((0 if r > 1 else -.3, -r * np.cos(a), r * np.sin(a)), 0, a) for a in t]
    b, a = ring(1.3, range(L)), ring(1.0, colu); transition_band(m, a, b, colu, 'mouth'); V = np.array(m.verts)
    mirror = [int(np.argmin(np.linalg.norm(V - v * [1, 1, -1], axis=1))) for v in V]; faces = {tuple(sorted(f)) for f in m.faces}
    assert any(len(f) == 3 for f in m.faces) and all(tuple(sorted(mirror[v] for v in f)) in faces for f in m.faces)


def test_a_record_says_how_much_of_the_chins_bone_shows(tmp_path):
    import json
    R = json.load(open(TREV)); R['record']['mouth']['chin'] = .2; p = tmp_path / 'r.json'; p.write_text(json.dumps(R))
    assert record.adapt(TREV)['mouth']['chin'] == 1.0 and record.adapt(str(p))['mouth']['chin'] == .2
