"""Horns and spines (horns.py, cage/horn.py): the record's word skeleton.horns grows bony points out of any fish's own skin; a fish without the word is built as before."""
import copy, json, os
import numpy as np
import pytest
from creature_maker import horns, uv, rig
from creature_maker.cage import CageBuilder, horn
from creature_maker.chart import Chart
from creature_maker.checks import face_normal
from creature_maker.form import Form, smin
from creature_maker.record import adapt

TREV = os.path.join(os.path.dirname(__file__), '..', '..', 'tracer', 'tests', 'data', 'trevally_record.json')


@pytest.fixture(scope='module')
def horned(tmp_path_factory):
    """a trevally with a pair of horns on its flanks and one on the middle of its back, and the same trevally without, their cages without lips (the lips are not touched)."""
    D = json.load(open(TREV)); L = D['record']['outline']['end']; bare = Form(adapt(TREV)); q = lambda P: [[round(v * L, 3) for v in p] for p in P]; y = float(bare.TOP(0.45)); c = float(bare.sec(0.52)[0]) + .06; w = abs(float(bare.z_on(0.52, c)))
    D['record']['skeleton']['horns'] = dict(side=dict(line=q([[.53, c, .5 * w], [.51, c + .01, w + .05], [.47, c + .03, w + .20]]), r=[.022 * L, .014 * L, .006 * L]), back=dict(line=q([[.46, y - .04, 0], [.44, y + .16, 0]]), r=[.018 * L, .006 * L], blend=.02 * L))
    p = tmp_path_factory.mktemp('horns') / 'horned.json'; p.write_text(json.dumps(D)); out = []
    for rec in (adapt(str(p)), adapt(TREV)):
        F = Form(rec); B = CageBuilder(F, Chart(F), rec, None, lips=False).build(); was = (B.V.copy(), copy.deepcopy(B.mesh.faces)); horn.grow(B); out.append((B, was))
    return out


def edges(faces):
    E = {}
    for k, f in enumerate(faces):
        for a, b in zip(f, f[1:] + f[:1]): E.setdefault((int(a), int(b)), []).append(k)
    return E


def test_a_record_without_the_word_is_built_as_before(horned):
    _, (B, (V, faces)) = horned
    assert B.horns == [] and B.form.HORNS == [] and np.array_equal(B.V, V) and B.mesh.faces == faces and 'horn' not in B.mesh.ftag


def test_each_horn_is_the_bodys_own_closed_skin(horned):
    """no second shell through the skin, no hole at its foot, no fold: one surface that lies on the form, foot to tip."""
    B, (V0, faces0) = horned[0]; assert [(h['name'], h['side'], h['laid']) for h in B.horns] == [('side', 1, True), ('side', -1, True), ('back', 1, True)]
    E, E0 = edges(B.mesh.faces), edges(faces0); rim = lambda E: {frozenset(e) for e in E if e[::-1] not in E}
    assert max(map(len, E.values())) == 1 and rim(E) == rim(E0)      # the same rims as the fish had (eyes, slits), none at a horn; no cell twice
    T = B.mesh.ftag; N = [face_normal(B.V, f) for f in B.mesh.faces]; at = [k for k, t in enumerate(T) if t == 'horn']; hv = sorted({v for k in at for v in B.mesh.faces[k]})
    turn = max(np.degrees(np.arccos(np.clip(N[k] @ N[E[(b, a)][0]], -1, 1))) for (a, b), (k, *_) in E.items() if T[k] == 'horn' and (b, a) in E and not {a, b} & {h['tip'] for h in B.horns}); assert turn < 75, turn
    assert np.abs(B.form.sd_full(B.V[hv], cleft=False)).max() < 1.5e-3
    from creature_maker.form import grad; c = np.array([B.V[B.mesh.faces[k]].mean(0) for k in at]); assert ((np.array([N[k] for k in at]) * grad(lambda P: B.form.sd_full(P, cleft=False), c)).sum(1) > .5).all()      # and faces out


def test_its_tip_stands_where_the_record_puts_it(horned):
    B = horned[0][0]
    for h, H in zip(B.horns, B.form.HORNS): assert np.linalg.norm(B.V[h['tip']] - H.P[-1]) < 1.01 * H.R[-1]
    a, b = (B.V[h['tip']] for h in B.horns[:2]); assert np.abs(a - b * [1, 1, -1]).max() < 1e-9 and a[2] > 0      # the pair are twins


def test_it_goes_as_one_piece_with_the_skin_under_it(horned):
    """bone does not bend: every ring of a horn takes the joints of its foot, the mean of them. Planted: the skin's own weights, by place, differ from foot to tip."""
    B = horned[0][0]; n = len(B.V); W = {'spine': B.V[:, 0].copy()}; C = dict(horns=B.horns); rig.stiff_horns(C, W)
    for h in B.horns: v = [i for r in h['rows'] for i in r] + [h['tip']]; assert np.ptp(W['spine'][v]) == 0 and np.ptp(B.V[v, 0]) > .01 and len(W['spine']) == n


def test_it_has_its_own_place_in_the_coats_map(horned):
    """each horn a strip of its own under its side's island, nothing laid on anything else; without horns no texel of the map moves (HORN_H is only given away where one stands)."""
    B = horned[0][0]; box = {sg: (uv.U_LEFT, uv.V_TOP[sg] - uv.ISLAND_H, uv.U_LEFT + uv.ISLAND_W, uv.V_TOP[sg] - uv.ISLAND_H + uv.HORN_H - uv.HORN_GAP) for sg in (1, -1)}; S = horn.strips(B, box)
    foot = horn.slopes(B); assert foot and not set(S) & foot and set(S) | foot == {k for k, t in enumerate(B.mesh.ftag) if t == 'horn'}
    area = lambda q: 0.5 * (q[:, 0] * np.roll(q[:, 1], -1) - np.roll(q[:, 0], -1) * q[:, 1]).sum(); a = np.array([area(q) for q in S.values()]); assert (np.abs(a) > 1e-9).all()
    assert all(any((q >= [x0 - 1e-9, y0 - 1e-9]).all() and (q <= [x1 + 1e-9, y1 + 1e-9]).all() for x0, y0, x1, y1 in box.values()) for q in S.values()) and np.abs(a).sum() < sum((x1 - x0) * (y1 - y0) for x0, y0, x1, y1 in box.values())


def test_its_foot_is_painted_as_finely_as_the_skin_beside_it(horned):
    """a horn's broad foot lies in the body's own part of the map: two feet as wide as a cowfish's brow, laid in the horns' strips, had a fifth of the texels of the face round them, and the spots there came
    out in rags. Planted: the same faces in a strip."""
    B = horned[0][0]; V, f = B.V, B.mesh.faces; foot = horn.slopes(B); U = uv.unwrap(B)['face_uv']; assert all(v['flips_after'] == 0 for v in uv.unwrap(B)['uv_relax'].values())
    def least(k, q):      # texels along the way it has fewest of them
        p = V[f[k][:3]]; e = p[1:] - p[0]; x = e[0] / np.linalg.norm(e[0]); y = np.cross(np.cross(*e) / np.linalg.norm(np.cross(*e)), x); return np.linalg.svd(np.linalg.solve(np.c_[e @ x, e @ y], q[1:3] - q[0]), compute_uv=False)[1]
    body = np.median([least(k, U[k]) for k, t in enumerate(B.mesh.ftag) if t == 'body']); ours = np.median([least(k, U[k]) for k in foot]); print(body, ours); assert ours > .6 * body
    strip = [[h['foot']] + h['rows'] for h in B.horns if h['laid']]; round_ = max(np.linalg.norm(V[r[0]] - np.roll(V[r[0]], 1, 0), axis=1).sum() for r in strip); assert (uv.HORN_H - uv.HORN_GAP) / round_ < ours


def test_the_form_carries_it_and_only_near_it():
    """the solid grown into the body: further off than its foot reaches not one number changes."""
    h = horns.read(dict(horns=dict(a=dict(line=[[0, 0, 0], [0, .3, 0]], r=[.02, .01], blend=None))))[0]; assert h.blend == horns.FOOT * .02
    Q = np.random.default_rng(1).uniform(-.5, .5, (4000, 3)); d = np.linalg.norm(Q, axis=1) - .1; j = horns.join(d, Q, [h], smin); far = np.isinf(h.sd(Q)); assert 0 < (~far).sum() < 400 and np.array_equal(j[far], d[far]) and (j <= d + 1e-12).all()
    assert horns.join(np.array([.2]), np.array([[0, .3, 0.]]), [h], smin)[0] < 0      # its tip is solid


def test_a_foot_beside_a_bulging_eye_is_one_smooth_slope(horned):
    """a wide foot takes hold of the body from as far off as it is wide, and there it must grow on the true distance. Between a horn and an eye on a turret the body's own field jumps from ray to ray: on that
    a cowfish's brow grew a torn flap (28 Dec). At the skin the true distance is the field; off it a step changes it by no more than the step. Planted: the field leaps further."""
    F = horned[1][0].form; Q = np.random.default_rng(2).uniform([.02, -.1, 0], [.3, .15, .25], (3000, 3)); b, e = F.off_skin(Q); near = np.abs(b) < .002
    assert np.array_equal(b, F.sd_body(Q)) and (np.sign(b) == np.sign(e))[near].all() and np.abs(e[near] - b[near]).max() < .002      # at the skin the two are one
    P = np.random.default_rng(3).normal(0, 1, (3000, 3)); P *= .004 / np.linalg.norm(P, axis=1, keepdims=True); assert np.abs(F.off_skin(Q + P)[1] - e)[np.abs(e) > .01].max() < .00401      # a true distance changes by no more than the step taken
    assert np.abs(F.sd_body(Q + P) - b)[np.abs(e) > .01].max() > .006      # (planted: the field does)


def test_a_low_one_is_a_swelling_of_the_skin_that_is_there(horned):
    """two corners whose middle stays under the bare skin (a boxfish's, over its eyes): no cell is cut, no ring laid, and the skin round them lies on the form. Planted: left alone it lies well under it."""
    B = copy.deepcopy(horned[1][0]); F = B.form; x, c = .52, float(F.sec(.52)[0]) + .06; w = abs(float(F.z_on(x, c))); was, faces = B.V.copy(), copy.deepcopy(B.mesh.faces)
    F.HORNS = horns.read(dict(horns=dict(corner=dict(line=[[x, c, w - .05], [x, c, w - .012]], r=[.03, .03], blend=.03)))); horn.grow(B)
    assert [(h['name'], h['side'], h['laid'], h['low']) for h in B.horns] == [('corner', 1, False, True), ('corner', -1, False, True)] and B.mesh.faces == faces and 'horn' not in B.mesh.ftag
    S = np.array(sorted(set(v for f, t in zip(faces, B.mesh.ftag) if t == 'body' for v in f))); S = S[np.min([h.sd(was[S]) - .5 * h.blend for h in F.HORNS], 0) < 0]; off = lambda V: np.abs(F.sd_full(V[S], cleft=False))
    assert len(S) >= 8 and off(was).max() > .008 and off(B.V).max() < 2e-4 and np.array_equal(np.delete(B.V, np.flatnonzero((B.V != was).any(1)), 0), np.delete(was, np.flatnonzero((B.V != was).any(1)), 0))
    n0 = np.array([face_normal(was, f) for f in faces if len(f) == 4]); n1 = np.array([face_normal(B.V, f) for f in faces if len(f) == 4]); assert ((n0 * n1).sum(1) > 0).all()      # no cell turned over


def test_the_near_levels_face_has_its_horns(horned):
    """cage/near.py lays the skin of the head on the face's own field (face.py), not on the form: the horns stand in that too. Planted: a face without them, whose skin lies far under a horn's cells."""
    from creature_maker.face import Face
    (B, _), (P, _) = horned; F = B.form; face = Face(F); v = np.array(sorted(set(v for f, t in zip(B.mesh.faces, B.mesh.ftag) if t == 'horn' for v in f))); off = lambda: np.abs(face.sd(B.V[v]))
    assert np.percentile(off(), 95) < 1e-3 and off().max() < .004; had, F.HORNS = F.HORNS, []
    try: assert off().max() > .05
    finally: F.HORNS = had
    Q = P.V[::7]; bare = Face(P.form); assert P.form.horned(Q[:, 0], Q) is not None and np.array_equal(P.form.horned(Q[:, 0], Q), Q[:, 0]) and np.isfinite(bare.sd(Q)).all()


def test_an_eyes_skin_ring_gives_way_with_the_row_outside_it():
    """beside a horn's foot the eye's outer row was evened with it and the next row in, a hair further off, stayed: one point stood outside the row that had gone past it, a fold at the eye's corner (longhorn cowfish, 1 Jan)"""
    class Flat:
        def sd_full(self, P, cleft=False): return np.asarray(P, float)[:, 2]
    class Mesh: pass
    n = 24; q = 2 * np.pi * np.arange(n) / n; V = np.concatenate([np.stack([x * np.cos(q), x * np.sin(q), 0 * q], 1) for x in (.085, .07, .065, .05)]); row = [list(range(i * n, (i + 1) * n)) for i in range(4)]      # (the horn's loop, the two rows on the eye's skin, the eye's rim)
    for r, x in zip(row, (.11, .1, .08)): V[r[0]] = [x, 0, 0]
    M = Mesh(); M.faces = [[a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]] for a, b in zip(row, row[1:]) for i in range(n)]
    bare, W = ([float(np.linalg.norm(P[r[0]])) for r in row] for P in (horn._ease(Flat(), M, V.copy(), set(row[3]), set(row[1] + row[2]), [([row[0][0]], [])], s) for s in ((), list(zip(row[1], row[2])))))
    assert (np.diff(W) < -.003).all() and bare[2] > bare[1], (bare, W)
