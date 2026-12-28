"""the mouth as one piece (28 Dec): the lips' line without a corner, lips blended against the true distance to a blunt snout, the lip's skin running on into the mouth, light that falls with depth, the gill cover's edge over the body. Each with a planted fault."""
import os
import numpy as np
import pytest
from creature_maker import face, form as F, record
from creature_maker.blender import interior
from creature_maker.cage import near, near_mouth as NM

TREV = os.path.join(os.path.dirname(__file__), '..', '..', 'tracer', 'tests', 'data', 'trevally_record.json')


@pytest.fixture(scope='module')
def head(): f = F.Form(record.adapt(TREV)); return f, face.Face(f)


def test_the_lips_line_has_no_corner(head):
    turn = lambda P: np.degrees(np.arccos(np.clip([(a @ b) / (np.linalg.norm(a) * np.linalg.norm(b)) for a, b in zip(np.diff(P, axis=0), np.diff(P, axis=0)[1:])], -1, 1))).max()
    f = head[1]; assert turn(f._fine['M']) < 0.5 * turn(f.M) and len(f._fine['M']) == face.ARCH_FINE, (turn(f._fine['M']), turn(f.M))


def test_before_a_snout_the_distance_is_the_true_one(head):
    """steps under a sergeant major's lips: the body's own number is a first guess out there"""
    form, f = head; x = np.array([0.006, 0.010, 0.016]); P = form.loft_point(np.repeat(x, 3), np.tile([1.0, 1.35, 1.7], 3)); P[:, 2] = np.abs(P[:, 2]); e = 1e-4
    N = np.stack([form.sd_body(P + e * d) - form.sd_body(P - e * d) for d in np.eye(3)], -1); N /= np.linalg.norm(N, axis=1, keepdims=True); raw, own = [], []
    for t in (0.003, 0.005): q = P + t * N; d = form.sd_body(q); raw.append(np.abs(d - t).max() / t); own.append(np.abs(f.off(q, d.copy()) - t).max() / t)
    assert max(own) < 0.2 and max(own) <= max(raw) + 1e-6, (own, raw)
    q = P - 0.002 * N; d = form.sd_body(q); assert np.array_equal(f.off(q, d.copy()), d)      # (inside the skin nothing changes)


def ring(m=12, rows=6):
    """a toy mouth: a closed seam, rows of skin outside it and of lining inside it -> V, faces, uv, tags, grid"""
    a = 2 * np.pi * np.arange(m) / m; seam = np.c_[0.5 - 0.5 * np.cos(a), 0.2 * np.sin(a), np.zeros(m)]; V, G = [], {}
    for name, s in (('skin', 1), ('inside', -1)):
        g = [list(range(m))] if name == 'inside' else None; g = g or [list(range(m))]
        if not V: V += seam.tolist()
        for r in range(1, rows): g.append(list(range(len(V), len(V) + m))); V += (seam * [1, 1 + 0.1 * s * r, 1] + [0, 0, 0.1 * r]).tolist()
        G[name] = np.array(g)
    faces, uv, tags = [], [], []
    for name, tag in (('skin', 'mouth'), ('inside', 'cavity')):
        for r in range(rows - 1):
            for j in range(m): k = (j + 1) % m; faces.append([int(G[name][r][j]), int(G[name][r][k]), int(G[name][r + 1][k]), int(G[name][r + 1][j])]); uv.append(np.array([[j, r], [j + 1, r], [j + 1, r + 1], [j, r + 1]], float) * (1 if tag == 'mouth' else 50)); tags.append(tag)
    return np.array(V), faces, uv, tags, G


def test_a_lips_skin_runs_on_into_the_mouth_and_out_at_its_corner():
    """a hard white band round an open lower lip (snapper): the skin ended on the seam; run on all the way it stood at the corner as a white thorn"""
    V, faces, uv, tags, G = ring(); u, t = NM.turn_in(V, faces, uv, tags, G); lip = [k for k, x in enumerate(t) if x == 'lip']; own = {v: (r, j) for r, g in enumerate(G['inside']) for j, v in enumerate(g)}; m = G['inside'].shape[1]
    row = lambda k: min(own[v][0] for v in faces[k]); at = lambda k: V[faces[k]][:, 0].mean()
    assert {row(k) for k in lip} == set(range(NM.TURN_IN)) and not [k for k in lip if V[faces[k]][:, 0].min() > NM.TURN_LESS[1]]
    assert max(row(k) for k in lip if at(k) > 0.8) < max(row(k) for k in lip if at(k) < 0.4)
    for k in lip: assert np.array_equal(u[k], uv[k - len(faces) // 2])      # the coat of the face across the seam, as in a mirror
    assert all(x == y for x, y in zip(tags, t) if x != 'cavity') and all(np.array_equal(a, b) for a, b, x in zip(u, uv, t) if x != 'lip')


def test_light_falls_with_depth_in_an_open_mouth():
    """one flat grey brown from the gum to the gullet, a paper bag (snapper): no lining may be brighter than one nearer the lips, and the throat is near black"""
    a = 2 * np.pi * np.arange(16) / 16; rows, V = [], []
    for k in range(12): rows.append(list(range(len(V), len(V) + 16))); V += np.c_[np.full(16, 0.012 * k), 0.03 * np.sin(a), 0.04 * np.cos(a)].tolist()
    q = interior.mouth_light(dict(openings=dict(cavity_rows=rows)), np.array(V + [[0, 0, 0]])); l = np.array([q[r].mean() for r in rows]); assert l[0] == 1 and (np.diff(l) <= 0).all() and l[1] > 0.6 and interior.MOUTH_DARK <= l[-1] < 0.08 and q[-1] == 0, l


def test_the_body_lies_under_a_gill_covers_edge_and_just_before_it():
    """short brown dashes along a snapper's gill cover: the body stood prouder than the edge just before it, and its skin cut through the edge on its way in"""
    z = np.linspace(-0.03, 0.03, 13); X = np.c_[np.zeros(13), np.zeros(13), z]; G = np.tile([1.0, 0, 0], (13, 1)); much = np.r_[0, np.ones(11), 0]; q = np.array([[x, 0, w] for x in (0.002, 0.006, 0.010) for w in z]); m = np.tile([0, 1.0, 0], (len(q), 1))
    V = np.array([[-0.0005, 0.0006, 0], [0.0005, 0.0006, 0], [0.006, 0.001, 0], [-0.004, 0.0006, 0], [-0.01, 0.004, 0], [0.0005, 0.0006, 0.03]]); i = np.arange(len(V)); D = np.zeros_like(V)
    for _ in range(3): D = near._under(V, D, i, X, G, q, m, much)
    y = (V + D)[:, 1]; assert (y[:3] < -0.0005).all() and np.allclose(y[3:], V[3:, 1]), y      # (well before the edge, and at the slit's end where the two are one skin, it stays)
    old = (V + near._under(V, np.zeros_like(V), i, X, G, q, m))[:, 1]; assert old[0] > 0 and old[1] > -0.0005      # planted: as an edge without a thickness
