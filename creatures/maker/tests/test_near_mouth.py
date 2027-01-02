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
    q = P - 0.002 * N; d = form.sd_body(q); assert np.abs(f.off(q, d.copy()) + 0.002).max() <= np.abs(d + 0.002).max() + 1e-6      # (as deep under the skin as the fold behind the lips lays bare it is the true one too, 2 Jan)
    deep = 5 * face.FOLD * f.rm; q = P - deep * N; d = form.sd_body(q); assert np.array_equal(f.off(q, d.copy()), d)      # (and further in nothing changes)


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
    assert {row(k) for k in lip} == set(range(NM.TURN_IN)) and {row(k) for k in lip if V[faces[k]][:, 0].min() > NM.TURN_LESS[1]} == {0}      # (one row at the corner: with none the lining showed under a shut lip's edge as a black dash)
    assert max(row(k) for k in lip if at(k) > 0.8) < max(row(k) for k in lip if at(k) < 0.4)
    seam = {j: uv[j][0] for j in range(m)}; wide = np.median([1 / np.linalg.norm(V[j] - V[(j + 1) % m]) for j in range(m)])
    for k in lip:
        for v, q in zip(faces[k], u[k]):
            r, j = own[v]; way = np.linalg.norm(np.diff(V[G['inside'][:r + 1, j]], axis=0), axis=1).sum()
            assert abs(np.linalg.norm(q - [q[0], 0]) - way * wide) < 1e-6      # from the seam's own coat on, and as wide across the lip as along it
    assert all(x == y for x, y in zip(tags, t) if x != 'cavity') and all(np.array_equal(a, b) for a, b, x in zip(u, uv, t) if x != 'lip')


def test_light_falls_with_depth_in_an_open_mouth():
    """one flat grey brown from the gum to the gullet, a paper bag (snapper): no lining may be brighter than one nearer the lips, and the throat is near black"""
    a = 2 * np.pi * np.arange(16) / 16; rows, V = [], []
    for k in range(12): rows.append(list(range(len(V), len(V) + 16))); V += np.c_[np.full(16, 0.012 * k), 0.03 * np.sin(a), 0.04 * np.cos(a)].tolist()
    q = interior.mouth_light(dict(openings=dict(cavity_rows=rows)), np.array(V + [[0, 0, 0]])); l = np.array([q[r].mean() for r in rows]); assert l[0] == 1 and (np.diff(l) <= 0).all() and l[1] > 0.6 and interior.MOUTH_DARK <= l[-1] < 0.08 and q[-1] == 0, l


def test_a_wide_short_mouth_lets_in_less_light_than_a_long_one(monkeypatch):
    """a clownfish's throat stood in full light to its back wall: how much comes in was told by the mouth's width alone, and a jaw a quarter as long as the mouth is wide does not open far"""
    def throat(jaw):      # the lips' ring lies flat, `jaw` long and 0.14 wide; the throat runs back from it
        a = 2 * np.pi * np.arange(16) / 16; rows, V = [], []
        for k in range(12): rows.append(list(range(len(V), len(V) + 16))); V += np.c_[0.5 * jaw * (1 - np.cos(a) * (k == 0)) + 0.02 * k, 0.01 * np.cos(a), 0.07 * np.sin(a)].tolist()
        return np.array([interior.mouth_light(dict(openings=dict(cavity_rows=rows)), np.array(V))[r].mean() for r in rows])
    short, long_ = throat(0.035), throat(0.14); assert (short[1:6] < 0.8 * long_[1:6]).all() and (np.diff(short) <= 0).all(), (short, long_)
    monkeypatch.setattr(interior, 'MOUTH_HIGH', 99.0); assert np.allclose(throat(0.035)[2:], throat(0.14)[2:], rtol=0.12)      # planted: by the width alone


def test_the_throat_is_no_hole_in_a_flat_wall_behind_a_wide_mouth(monkeypatch):
    """a dark hole beside the clownfish's tongue: the head there is narrow, its share of it was half the mouth's width, and the lining turned square across behind the corner"""
    from types import SimpleNamespace as NS
    from creature_maker.cage import mouth as M
    head = lambda z: NS(z_on=lambda x, y: np.full(len(x), z)); w, corner = 0.036, 0.073
    assert M.behind_lips(head(0.1), 0.07, 0, w, corner) >= 0.65 * corner and M.behind_lips(head(0.045), 0.07, 0, w, corner) <= 0.045 - M.TUBE_MG and M.behind_lips(head(0.1), 0.07, 0, 0.06, corner) == 0.06      # (never outside the head, and a throat that is wide enough stays)
    monkeypatch.setattr(M, 'MOUTH_WIDE', 0.0); assert M.behind_lips(head(0.1), 0.07, 0, w, corner) < 0.5 * corner      # planted


def test_a_gill_covers_edge_turns_by_the_flank_not_by_a_splinter():
    """a dark patch just ahead of the lower edge of the squirrelfish's gill cover: the cover's margin is cut in splinters a hair wide there, their own direction is chance, and the edge that turned by it came up through the cover with the lining"""
    x, z = np.meshgrid(np.linspace(-0.03, 0, 13), np.linspace(-0.03, 0.03, 13)); V = np.c_[x.ravel(), z.ravel(), 0 * x.ravel()]; at = lambda i, j: i * 13 + j
    F = [[at(i, j), at(i, j + 1), at(i + 1, j + 1), at(i + 1, j)] for i in range(12) for j in range(12)]; rim = [at(i, 12) for i in range(13)]
    V = np.r_[V, V[rim] + [0.0002, 0, -0.0003]]; m = len(V) - 13; F += [[rim[i], m + i, m + i + 1, rim[i + 1]] for i in range(12)]; tip = np.arange(m, m + 13)      # (the splinters: 0.0002 across, and they fall 56 degrees)
    own = near.vnormals(V, F); n = near._flank(V, F, tip, own); assert (np.abs(own[tip, 2]) < 0.6).all() and (n[tip, 2] > 0.99).all() and np.array_equal(n[:m], own[:m])


def test_the_file_carries_the_light_the_maker_gives():
    """a dark chip at the top of the clownfish's shut gill: packed, the soft edge's points took their direction from its faces, a hair across and turned back under themselves, and not the one the maker gives them (lights.given). A mesh that
    answers as Blender's does stands in for it here"""
    from types import SimpleNamespace as NS
    from creature_maker.blender import lights
    class Me:
        polygons = [NS(loop_indices=range(0, 4), vertices=(0, 1, 2, 3), skin=True), NS(loop_indices=range(4, 8), vertices=(1, 4, 5, 2), skin=False)]; loops = range(8); keeps = True
        def __init__(s): s.N = np.tile(np.float32([0, 0, 1]), (8, 1)); s.corner_normals = NS(foreach_get=lambda k, out: out.__setitem__(slice(None), s.N.ravel()))
        def normals_split_custom_set(s, q): s.N = np.asarray(q, np.float32) if s.keeps else s.N
    way = np.tile([0.0, 0, 2.0], (6, 1)); way[1] = [3.0, 0, 0]; me = Me(); off = lights.given(me, way, [1, 4], lambda p: p.skin)
    assert off == 0 and np.allclose(me.N[1], [1, 0, 0]) and np.allclose(np.delete(me.N, 1, 0), [0, 0, 1])      # the skin's corner there, and no other: not the lining's at the same point
    deaf = Me(); deaf.keeps = False; assert lights.given(deaf, way, [1], lambda p: p.skin) == 90 and lights.given(Me(), way, []) == 0      # (and it says when the mesh did not take them)


def test_the_body_lies_under_a_gill_covers_edge_and_just_before_it():
    """short brown dashes along a snapper's gill cover: the body stood prouder than the edge just before it, and its skin cut through the edge on its way in"""
    z = np.linspace(-0.03, 0.03, 13); X = np.c_[np.zeros(13), np.zeros(13), z]; G = np.tile([1.0, 0, 0], (13, 1)); much = np.r_[0, np.ones(11), 0]; q = np.array([[x, 0, w] for x in (0.002, 0.006, 0.010) for w in z]); m = np.tile([0, 1.0, 0], (len(q), 1))
    V = np.array([[-0.0005, 0.0006, 0], [0.0005, 0.0006, 0], [0.006, 0.001, 0], [-0.004, 0.0006, 0], [-0.01, 0.004, 0], [0.0005, 0.0006, 0.03]]); i = np.arange(len(V)); D = np.zeros_like(V)
    for _ in range(3): D = near._under(V, D, i, X, G, q, m, much)
    y = (V + D)[:, 1]; assert (y[:3] < -0.0005).all() and np.allclose(y[3:], V[3:, 1]), y      # (well before the edge, and at the slit's end where the two are one skin, it stays)
    old = (V + near._under(V, np.zeros_like(V), i, X, G, q, m))[:, 1]; assert old[0] > 0 and old[1] > -0.0005      # planted: as an edge without a thickness


def test_a_gill_pockets_wall_lies_under_the_skin_as_it_is_now():
    """a thin red strip beside the trevally's slit when its cover lifts: the body's skin had gone in under the cover and the lining behind it stood out of it"""
    from scipy.sparse import eye
    y = np.linspace(0, 0.05, 7); h = len(y) - 1; sheet = lambda x, z: np.array([[a, b, z] for a in x for b in y]); xc, xb = np.linspace(-0.04, 0, 9), np.linspace(-0.01, 0.04, 11)      # the cover, a hair over the body, whose rim lies tucked in under it
    V = np.r_[sheet(xc, 0.003), sheet(xb, 0.0)]; at = lambda o, i: (o + i * len(y) + np.arange(len(y))).tolist(); nb = len(xc) * len(y); quads = [[o + i * len(y) + j, o + (i + 1) * len(y) + j, o + (i + 1) * len(y) + j + 1, o + i * len(y) + j + 1] for o, m in ((0, len(xc)), (nb, len(xb))) for i in range(m - 1) for j in range(h)]
    loop = lambda c, b: c[:h] + [c[h]] + b[1:h][::-1]; loop0 = loop(at(0, len(xc) - 1), at(nb, 0)); R0 = [loop0[0]] + loop0[1:h] + [loop0[h]] + loop0[h + 1:]; n = len(V)
    wall = np.array([[-0.005, a, 0.0009] for a in y] + [[0.002, a, 0.0005] for a in y[1:h]][::-1]); rows = [R0, list(range(n, n + 2 * h))]; V = np.r_[V, wall]; on = np.arange(len(V)) < n      # (its body side stands 0.0005 out of the body's skin: planted)
    W = near._beneath(V, quads, ['body'] * len(quads), eye(len(V), format='csr'), [rows], on); assert np.array_equal(W[:n], V[:n]) and np.allclose(W[n:n + h + 1], V[n:n + h + 1])      # the skin stays, and so does the wall that lies deep enough under its cover (and over the body, whose skin is not its own)
    assert (W[n + h + 1:, 2] < -0.9 * near.UNDER).all(), W[n + h + 1:, 2]


def test_a_covers_rolled_edge_does_not_push_the_lining_out():
    """a black speck at the lower end of the batfish's gill: the cover's rolled edge looks back in, and `under` that skin was out through the cover"""
    from scipy.sparse import eye
    y = np.linspace(0, 0.05, 7); h = len(y) - 1; k = len(y); at = lambda i: (i * k + np.arange(k)).tolist()
    V = np.array([[x, a, z] for x, z in ((-0.012, 0.003), (-0.006, 0.003), (0.0, 0.003), (-0.002, 0.0015), (-0.006, 0.0014), (0.02, 0.0), (0.03, 0.0)) for a in y]); cells = [(0, 1), (1, 2), (2, 3), (3, 4), (5, 6)]      # the cover, its edge rolled in under it (rows 2 to 4), and the body further off
    quads = [[i * k + j, m * k + j, m * k + j + 1, i * k + j + 1] for i, m in cells for j in range(h)]; c, b = at(4), at(5); R0 = c[:h] + [c[h]] + b[1:h][::-1]; n = len(V)
    wall = np.array([[-0.006, a, 0.0003] for a in y] + [[0.02, a, -0.004] for a in y[1:h]][::-1]); rows = [R0, list(range(n, n + 2 * h))]; V = np.r_[V, wall]; on = np.arange(len(V)) < n; out = np.tile([0, 0, 1.0], (len(V), 1)); ask = lambda *o: near._beneath(V, quads, ['body'] * len(quads), eye(len(V), format='csr'), [rows], on, *o)[n + 1:n + h, 2]
    assert (ask(out) <= 0.0003 + 1e-9).all(), ask(out)
    assert (ask() > 0.0008).any(), ask()      # planted: every skin asked, whichever way it looks


def test_a_grown_lip_wears_its_coat_evenly():
    """ribs like a hose round an open mouth (snapper, sergeant major): four rows of lip on four texels, and all the other rows as they were"""
    V, faces, uv, tags, G = ring(); S = G['skin']; V[S[1]] = V[S[0]] + 0.7 * (V[S[2]] - V[S[0]]); u = NM.lip_coat(V, faces, uv, tags, G); at = {v: (r, j) for r, g in enumerate(S) for j, v in enumerate(g)}; n = len(S) - 1
    for f, q, t in zip(faces, u, tags):
        if t != 'cavity':
            for v, w in zip(f, q): r, j = at[v]; L = np.linalg.norm(np.diff(V[S[:, j]], axis=0), axis=1); assert abs(w[1] - n * L[:r].sum() / L.sum()) < 1e-9
    assert all(np.array_equal(a, b) for a, b, t in zip(u, uv, tags) if t == 'cavity')


def test_a_square_cut_gill_cover_turns_in_onto_the_body():
    """a red crack beside the sergeant major's shut gill: where the cage cuts the cover off square its rim and the skin's row lie a hair apart, and which way is in was chance there"""
    y = np.linspace(0, 0.1, 21); n = len(y); back = np.where(y < 0.05, 0.0002, -0.006)      # (the cover lies at x < 0; its upper half is cut off square, the skin's row even a hair behind the rim)
    E = np.c_[0 * y, y, np.full(n, 0.0027)]; K = np.c_[back, y, np.full(n, 0.003)]; B = np.c_[0 * y + 0.004, y, 0 * y][::-1]; Kb = B + [0.004, 0, 0]
    rim, row = np.r_[E, B], np.r_[K, Kb]; m = len(rim); V = np.concatenate([rim + (row - rim) * t for t in (0, 1 / 3, 2 / 3, 1)]); G = np.arange(4 * m).reshape(4, m); under = G[0, n:]
    x_, y_ = np.meshgrid(np.linspace(-0.02, 0.03, 26), y); body = np.c_[x_.ravel(), y_.ravel(), 0 * x_.ravel()]; skin = list(range(4 * m, 4 * m + len(body))); V = np.r_[V, body]; VN = np.tile([0.0, 0, 1], (len(V), 1))
    V1, edge, turned, rolled = NM.roll_covers(V, VN, [G], under, skin); full = np.where(rolled[0] > 0.99)[0]; assert len(full) > 10
    assert (V1[G[0, full], 0] < -0.8 * NM.COVER_LEAST).all() and (V1[G[0, full], 2] < 0.0015).all(), (V1[G[0, full]])      # in under the cover, and down on the body
    assert (edge[1][edge[2] > 0.99][:, 0] < -0.99).all()
    D = np.zeros_like(V); D[G[0]] = [0.01, 0, 0]; D[G[-1]] = [0, 0, 0.002]; D = NM.with_skin(D, G); assert np.allclose(D[G], [0, 0, 0.002])      # (the rim goes the way its own skin goes)


def test_a_gill_slit_runs_out_like_a_zip():
    """a dent with a red thorn in it at the upper end of every shut gill: the cage ends its slit square and sunk in. The skin here is z = 0; cover and body meet at y = 0 and y = 0.1, the body's rim lies 0.003 under and beside the cover's"""
    y = np.linspace(0, 0.1, 41); n = len(y); dip = -0.002 * np.exp(-(np.minimum(y, 0.1 - y) / 0.004) ** 2); cover = np.c_[0 * y, y, dip]; body = np.c_[0 * y + 0.002, y, dip - 0.003][1:-1][::-1]
    rim = np.r_[cover, body]; m = len(rim); V = np.concatenate([rim, rim + [0.001, 0, 0.0], rim + [0.002, 0, 0.0]]); G = np.arange(3 * m).reshape(3, m); under = G[0, n:]; sd = lambda P: P[:, 2]
    V1 = NM.close_ends(V, [G], under, sd, lambda f, P: np.tile([0.0, 0, 1], (len(P), 1))); end = [0, n - 1]; assert np.abs(V1[G[0, end], 2]).max() < 1e-4 and np.abs(V[G[0, end], 2]).min() > 0.0015      # on the skin, no dent
    line = lambda W: np.concatenate([W[r[:-1]] + (W[r[1:]] - W[r[:-1]]) * q for r in [np.r_[under[-1], G[0, :n], under[0]]] for q in np.linspace(0, 1, 9)])      # (the body's first point at either end is the end: the cover's rim runs on to it)
    gap = lambda W: np.array([np.linalg.norm(line(W) - W[v], axis=1).min() for v in under]); far = np.minimum(V[under][:, 1], 0.1 - V[under][:, 1]); by = (far < 0.0055) & (far > 0.003)
    assert by.sum() == 2 and gap(V1)[by].max() < 0.65 * gap(V)[by].min() and np.allclose(V1[under][far > 1.05 * NM.SLIT_END], V[under][far > 1.05 * NM.SLIT_END])      # shut toward the end, untouched along the rest


def test_no_face_stands_on_its_head_where_a_gill_slit_ends():
    """a white fleck at the front end of the snapper's shut gill: the rim that moved over went over the rows beside it. The skin is z = 0; the slit runs along y = 0 from x = 0, the body's rows hidden 0.003 under the cover's edge"""
    x = np.linspace(0, 0.05, 26); m = len(x); out = np.array([0, 0.001, 0.002, 0.003, 0.006, 0.010, 0.015]); K = NM.COVER_ROWS
    body = np.array([[q, 0.003 * min(1, q / 0.002) - o, -0.002 * (o < 0.002)] for o in out for q in x]).reshape(-1, m, 3); cover = np.array([[q + 0.001, o, 0.0] for o in out for q in x]).reshape(-1, m, 3); w = 2 * m
    V = np.concatenate([np.concatenate([b, c[::-1]]) for b, c in zip(body, cover)]); A = np.arange(len(V)).reshape(-1, w); G = A[:K + 1]; under = G[0, :m]
    F = [[int(A[r, j]), int(A[r, j + 1]), int(A[r + 1, j + 1]), int(A[r + 1, j])] for r in range(len(A) - 1) for j in range(w - 1) if j != m - 1]; by = [f for f in F if V[f].mean(0)[0] < 0.4 * NM.SLIT_END and V[f].mean(0)[1] < 0.003]
    sd, grad = (lambda P: P[:, 2]), (lambda f, P: np.tile([0.0, 0, 1], (len(P), 1))); up = lambda W: np.array([np.cross(W[f[2]] - W[f[0]], W[f[3]] - W[f[1]])[2] for f in by]); s = np.sign(np.median(up(V)))
    W0 = V.copy(); W0[G[0, 1:4]] = [[0.002, -0.0015, 0], [0.004, -0.0010, 0], [0.006, 0.0005, 0]]; W0[G[0, 0], 1] = 0; W = NM.even_ends(W0, [G], under, F, sd, grad)      # (the body's rim, moved over to the cover's)
    assert (s * up(W0)).min() < -1e-7 and (s * up(W)).min() > -1e-9 and np.array_equal(W[G[0]], W0[G[0]])      # it stood over its own rows; evened out nothing does, and the rims are where they were


def test_the_coat_goes_with_a_rolled_gill_cover():
    """a pale rim that began with a step (snapper): the margin that was painted on the skin's edge is what is seen on the rolled one, and an edge that hasn't turned keeps its coat"""
    m, K = 6, NM.COVER_ROWS; g = np.arange(m * (K + 1)).reshape(K + 1, m); faces = [[int(g[r, j]), int(g[r, j + 1]), int(g[r + 1, j + 1]), int(g[r + 1, j])] for r in range(K) for j in range(m - 1)]
    uv = [np.array([[v % m, 2.0 * (v // m)] for v in f]) for f in faces]; u = NM.wear(faces, uv, [g], [np.r_[np.ones(3), np.zeros(3)]])
    for f, q in zip(faces, u):
        for v, w in zip(f, q): r, j = v // m, v % m; assert np.allclose(w, [j, 2.0 * (K * NM.WORN[r] if j < 3 and r < K else r)])


def test_a_tongue_has_no_slit_and_leaves_the_throat_open():
    """a slit down its tip where the gum's crest was read as the mouth's roof, and a ridge up into the throat (snapper wide open)"""
    x = np.linspace(0, 1, 41); a = 2 * np.pi * np.arange(48) / 48; V = np.array([[q, 0.2 * np.sin(t), 0.25 * np.cos(t)] for q in x for t in a]); V[np.abs(V[:, 2]) < 1e-9, 2] = 0.0; j = 36; V[[2 * 48 + j, 3 * 48 + j], 1] = 0.15      # (the gum's crest in the middle column)
    gum = dict(jaw=-np.ones(3), u=np.zeros(3), crest=np.array([[0.05, 0, 0]] * 3), r=np.full(3, 0.05), rows=[]); T, _ = NM.tongue(V, np.arange(len(V)), gum, 1.0); y = T.reshape(41, 48, 3)[:, :, 1]; up = y - V.reshape(41, 48, 3)[:, :, 1]
    assert up[:, j].max() > 0.05 and (np.abs(up[8:, j] - up[8:, j - 1]) < 0.03).all() and (up[:, :24] == 0).all() and up[36:].max() < 0.25 * up.max() and np.abs(np.diff(y[8:, j])).max() < 0.03


def test_the_inside_of_a_lip_takes_the_mouths_own_colour():
    """a grey rubber ring inside the snapper's upper lip: the snout's coat ran on to the last of the lip's own rows. a share of it at the seam, none past the lip's turn, 1 where the lining takes over, rising all the way"""
    V, faces, uv, tags, grid = ring(); w = NM.lip_in(V, grid); G = grid['inside']
    S = grid['skin']; assert w.min() >= 0 and w.max() <= 1 and np.allclose(w[G[0]], NM.LIP_BLUSH[0]) and (np.diff(w[S], axis=0) <= 1e-9).all() and np.allclose(w[S[min(NM.LIP_ROWS[0], len(S) - 1):]], 0)      # (it begins a little before the edge, or grey stands hard against pink)
    n = min(NM.TURN_IN, len(G) - 1); room = NM._room(V, G, n); full = room == n; assert full.sum() > 4      # (toward the corner there are fewer rows of it)
    m = w[G[:n + 1]][:, full]; assert (np.diff(m, axis=0) > 0).all() and np.allclose(m[-1], 1), m


def test_the_mouths_colour_reaches_no_further_out_where_the_rows_lie_apart():
    """toward the corner of a long mouth the lower lip's rows lie nearly twice as far apart, and the colour went out with them (bigeye trevally, 2 Jan 2027)"""
    V, faces, uv, tags, grid = ring(); S = grid['skin']; L = NM._length(V, S); reach = lambda V: np.where(NM.lip_in(V, grid)[S] > 0, NM._length(V, S), 0).max(0)
    far = V.copy(); far[S[1:, :3]] = V[S[0, :3]] + 3 * (V[S[1:, :3]] - V[S[0, :3]]); was, now = reach(V), reach(far); assert now[:3].max() <= 1.5 * np.median(was), (was, now)


def test_the_lining_behind_the_lip_is_no_skin_again():
    """a hard pale thread round the corner of a wide open mouth: the plain map's lining begins in the lip's skin, but this level's own lip has gone over into the mouth's tissue by then (snapper, 29 Dec)"""
    from creature_maker.blender import interior as IN
    n, per = 256, 8; ring_ = lambda r: [r * per + m for m in range(per)]; F, U = [], []; x = lambda r: 0.04 + 0.05 * r
    for r in range(9):
        for m in range(per): m1 = (m + 1) % per; F.append([ring_(r)[m], ring_(r)[m1], ring_(r + 1)[m1], ring_(r + 1)[m]]); U.append([(x(r), m / per), (x(r), (m + 1) / per), (x(r + 1), (m + 1) / per), (x(r + 1), m / per)])
    T = ['cavity'] * len(F); C = dict(faces=F, ftag=T, uv=U, openings=dict(cavity_rows=[ring_(r) for r in range(10)])); lo, hi = IN.island_box(C); own = [[tuple(0.02 + 0.96 * (np.array(q) - lo) / (hi - lo)) for q in f] for f in U]
    base = np.full((n, n, 3), (200, 90, 100), np.uint8); k = int(n * (0.02 + 0.96 * 0.5 * 0.05 / (hi[0] - lo[0]))); base[:, :k] = (190, 190, 210); NR = dict(V=np.zeros((80, 3)), VN=np.ones((80, 3)), faces=F, uv=own, tags=T, tongue=np.full((80, 2), np.nan)); mouth = (0.5, 0.35, 0.35)
    b, _, _ = IN.near_lining(base, base, NR, mouth, C); old, _, _ = IN.near_lining(base, base, NR, mouth); grey = lambda q: (q[:, n:, 0].astype(int) - q[:, n:, 1] < 40).mean(); assert grey(old) > 0.02 and grey(b) == 0, (grey(old), grey(b))
    assert np.array_equal(b[:, n + n // 8:], old[:, n + n // 8:])      # ... and only its first strip is touched


def test_the_mouths_floor_begins_behind_the_gum():
    """a red curtain right behind the trevally's teeth: a steep head's floor stood higher than its lower gum"""
    x = np.linspace(0, 1, 41); a = 2 * np.pi * np.arange(48) / 48; V = np.array([[q, 0.2 + 0.1 * np.sin(t), 0.25 * np.cos(t)] for q in x for t in a]); V[np.abs(V[:, 2]) < 1e-9, 2] = 0.0; j = 36; grid = lambda A: A.reshape(41, 48, 3)
    gum = dict(jaw=-np.ones(3), u=np.zeros(3), crest=np.array([[0.05, 0, 0]] * 3), r=np.full(3, 0.05), rows=np.arange(5 * 48, 6 * 48)); T = grid(NM.tongue(V, np.arange(len(V)), gum, 1.0)[0]); D = T[:, :, 1] - grid(V)[:, :, 1]
    assert T[7, j, 1] < 0 and D[6:20, j].max() < 0 and (np.diff(T[7:39, j, 1]) > -0.01).all()      # it starts under the gum's crest and rises to the throat
    assert (D[5] == 0).all() and (D[:, 12] == 0).all() and np.abs(D[:, [0, 24]]).max() == 0 and np.abs(D[39:, j]).max() < 0.02      # the gum, the roof, the sides and the throat stay


def test_the_snouts_tip_is_even_across_the_middle(head, monkeypatch):
    """a little beak on both lips of the clownfish's open mouth: right at the midline the body's own distance jumps where its rings run together"""
    form, f = head; P = np.array([[0.004, y, z] for y in (-0.01, 0.0, 0.01) for z in (0.0, 2e-4, face.TIP_MID[1])]); real = form.sd_body
    monkeypatch.setattr(form, 'sd_body', lambda Q: real(Q) + 3e-4 * (np.abs(Q[:, 2]) < 3e-4)); d = f.sd(P).reshape(3, 3); assert np.abs(d - d[:, 2:]).max() < 1e-6, d


def tube():
    """a mouth as a tube of 41 rings of 48 points, 0.25 half wide, its gum's crest at 0.05; -> (points, gum, the floor's middle column)"""
    x = np.linspace(0, 1, 41); a = 2 * np.pi * np.arange(48) / 48; V = np.array([[q, 0.2 * np.sin(t), 0.25 * np.cos(t)] for q in x for t in a]); V[np.abs(V[:, 2]) < 1e-9, 2] = 0.0
    return V, dict(jaw=-np.ones(3), u=np.zeros(3), crest=np.array([[0.05, 0, 0]] * 3), r=np.full(3, 0.05), rows=[]), 36


def test_a_tongue_is_seen_on_the_floor():
    """one red from gum to gullet read as a flat sheet across the open mouth: a paler tongue with a round tip lies on the floor, dark beside it, none of it on gum or roof"""
    V, gum, j = tube(); _, q = NM.tongue(V, np.arange(len(V)), gum, 0.4); T, G = (w.reshape(41, 48) for w in NM.tongue_seen(q)); assert np.isfinite(q).all()
    assert T[:4].max() < 0.02 and T[:, :25].max() < 0.02 and G[:, :25].max() < 0.02 and T[:, j].max() > 0.9 and T[-1].max() < 0.02      # (behind the gum; the floor's half; lost in the throat)
    wide = (T > 0.4).sum(1); k = int(np.argmax(T[:, j])); i = int(np.argmax(wide > 0)); assert 0 < wide[i] < wide[k] < 24      # round at the tip, narrower than the floor
    side = int(np.argmax(G[k, j:])); assert G[k, j] < 0.05 and G[k].max() > 0.6 and T[k, j + side] < 0.3      # the furrow beside it, not on it


def test_the_near_mouth_has_a_map_fine_enough_for_a_tongue():
    """60 texels from lip to gullet, 3 of them between the gum and the tongue's tip: whatever was painted there had a front like a torn brush (snapper wide open, 28 Dec)"""
    from creature_maker.blender import interior
    V, gum, j = tube(); V2, q = NM.tongue(V, np.arange(len(V)), gum, 0.4); n = 256; uv = lambda k, m: (0.04 + 0.11 * k / 40, 0.05 + 0.9 * m / 48); F, U, T = [], [], []
    for k in range(40):
        for m in range(48): F.append([k * 48 + m, k * 48 + (m + 1) % 48, (k + 1) * 48 + (m + 1) % 48, (k + 1) * 48 + m]); U.append([uv(k, m), uv(k, m + 1), uv(k + 1, m + 1), uv(k + 1, m)]); T.append('cavity')
    F.append([0, 1, 2]); U.append([(0.6, 0.2), (0.8, 0.2), (0.7, 0.4)]); T.append('gill'); base = np.full((n, n, 3), (120, 60, 66), np.uint8); base[:, n // 2:] = (150, 30, 30); orm = np.full((n, n, 3), 90, np.uint8)
    b, o, u = interior.near_lining(base, orm, dict(V=V2, VN=np.ones_like(V2), faces=F, uv=U, tags=T, tongue=q), (0.5, 0.35, 0.35)); assert b.shape == (n, 2 * n, 3) == o.shape and (o == 90).all(); m = round(interior.NEAR_TOOTH[0] * n)
    assert np.allclose(u[-1], [((m / n + a * (1 - m / n)) / 2, c) for a, c in U[-1]]) and all(np.abs(b[int((1 - c) * n), int(a * 2 * n)].astype(int) - base[int((1 - q[1]) * n), int(q[0] * n)]).max() <= 1 for (a, c), q in zip(u[-1], U[-1])) and min(a for f in u[:-1] for a, _ in f) > 0.5 and max(a for f in u[:-1] for a, _ in f) < 1.0 and all(np.allclose(np.asarray(f)[:, 1], np.asarray(g)[:, 1]) for f, g in zip(u, U))
    R = b[::-1, n:, 0].astype(float); mid = R[int(uv(0, j)[1] * n)]; assert mid.max() > 135 and np.abs(np.diff(mid)).max() < 12 and R.min() < 115 and abs(R[int(uv(0, 12)[1] * n)] - 120).max() <= 1      # paler on the floor, going over softly, shade beside it, the roof as it was


def test_a_near_tooth_keeps_its_ivory_at_any_size_on_the_screen():
    """the snapper's small teeth came out as thin pink thorns (28 Dec): their colour ran up a strip 5 texels wide and 490 high, so a tooth a few dots high was averaged over 30 texels each way, most of them gum"""
    from creature_maker.blender import interior
    n = 512; gum, ivory = np.array((150, 60, 66.0)), np.array((214, 200, 180.0)); base = np.tile(gum, (n, n, 1)); base[:, :interior.TOOTH_PX] = ivory * np.linspace(1, 0.7, n)[:, None, None]; F = [[0, 1, 2]]
    b, _, _ = interior.near_lining(base, base, dict(V=np.zeros((3, 3)), VN=np.ones((3, 3)), faces=F, uv=[[(0.6, 0.2), (0.8, 0.2), (0.7, 0.4)]], tags=['gill'], tongue=np.full((3, 2), np.nan)), (0.5, 0.35, 0.35)); f = b.astype(float)
    def dot(u, v, high, dots, f=f):      # the map as a tooth `dots` high on the screen sees it: averaged over as many texels as a dot covers, both ways
        q = max(high * n / dots, 1); x, y = u * f.shape[1] - 0.5, (1 - v) * n - 0.5; at = lambda c, m: np.unique(np.clip(np.arange(np.floor(c - q / 2), np.ceil(c + q / 2) + 1).astype(int), 0, m - 1)); return f[np.ix_(at(y, n), at(x, f.shape[1]))].mean((0, 1))
    tooth = lambda dots: [dot(*interior.near_tooth(h), interior.NEAR_TOOTH[2], dots) for h in (0.1, 0.5, 0.9)]; off = lambda c: np.abs(c / c[0] - ivory / ivory[0]).max()
    assert all(off(c) < 0.03 for d in (3, 6, 15, 40) for c in tooth(d)) and tooth(15)[2][0] > 1.2 * tooth(15)[0][0] and max(interior.near_tooth(h)[0] for h in (0, 1)) < 0.0185      # ivory at any size, denser at the gum, and told from the lining
    assert off(dot(0.5 * 2.5 / n, 0.5, 0.96, 15, np.concatenate([base, base], 1))) > 0.3      # planted: up the whole strip


def test_a_folds_shade_stays_on_its_own_faces():
    """dark stitches beside the clownfish's gill cover: a face with no fold was left out of the shade's map, and the margin of its dark neighbour ran out over it"""
    from creature_maker.cage import near
    V = np.array([[x, y, 0.0] for x in (0, 1, 1.01, 3) for y in (0, 1)]); F = [[2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1] for i in range(3)]; uv = [[(0.25 * v[0] + 0.1, 0.5 * v[1] + 0.2) for v in V[f]] for f in F]      # (dark, gone within a sixth of a texel, plain)
    R = dict(V=V, VN=np.tile([0.0, 0, 1], (8, 1)), faces=F, uv=uv, tags=['body', 'body', 'plain'], fold=np.array([1.0, 1, 1, 1, 0, 0, 0, 0])); D, was = near.fold_map(R, ('gill',), 64)[32], near.fold_map(R, ('gill', 'plain'), 64)[32]
    assert D[8:21].min() > 0.9 and D[24:52].max() < 1e-6 and D[2:6].min() > 0.9      # its own dark side; the plain face beside it bright up to its border; and a margin outside the map
    assert was[24:27].min() > 0.3      # planted: the plain face left out


def test_a_cut_face_knows_where_it_comes_from():
    """the export asks every face of the near level for the cage's face it came from; the faces cut at a gill slit's rim were added without one and stopped it (28 Dec)"""
    from creature_maker.cage import near
    F = [[0, 1, 2, 3], [0, 1, 2, 3, 4, 5], [4, 5, 6]]; f, u, t, k = near.off_the_rim(F, [[(v, 0) for v in q] for q in F], ['body', 'gill', 'gill'], {0, 1, 2}); assert len(f) == len(u) == len(t) == len(k) == 6 and k == [0, 1, 1, 1, 1, 2] and all(set(a) <= set(F[b]) for a, b in zip(f, k))


def test_the_two_lips_go_as_one_at_the_mouths_corner():
    """toward the corner each point of a lip's edge knows the one across from it: moved by the mean of the two, neither lip slides over the other (a pale splinter on the trevally, 28 Dec)."""
    x = np.linspace(0.07, 0.09, 9); up, lo = np.c_[x, 0 * x - 0.0003, 0 * x + 0.03], np.c_[x + 0.0002, 0 * x + 0.0003, 0 * x + 0.03]; V = np.concatenate([up, lo, up * [1, 1, -1], lo * [1, 1, -1]])
    side = np.tile(np.repeat([1.0, -1.0], 9), 2); fold = np.arange(36)[::-1]; m = near.mates(V, fold, side); assert (side[m] == -side[fold]).all() and (V[m][:, 2] * V[fold][:, 2] > 0).all() and np.abs(V[m][:, 0] - V[fold][:, 0]).max() < 0.0003
    D = np.zeros((36, 3)); D[:, 1] = -0.0010 * side; lap = lambda E: ((V + E)[9:18, 1] - (V + E)[:9, 1]).max(); E = D.copy(); E[fold] = 0.5 * (D[fold] + D[m])      # (each with its own skin: the upper's down, the lower's up)
    assert lap(D) > 0.0025 and lap(E) < 0.0007


def test_a_lower_lip_is_a_cushion_with_a_fold_under_it_where_the_record_says_so(head):
    """a wrasse's thick lower lip was a line drawn across its face (judge 39, 28 Dec). record mouth.lower_lip: the lip fuller, the skin turned in under it; and nothing else on the head has moved."""
    f, plain = head; m = f.rec['mouth']; was, pl = m.get('lower_lip'), m.get('plate')
    try:
        m['plate'] = 0.0; m['lower_lip'] = None; a = face.Face(f); m['lower_lip'] = 1.0; b = face.Face(f)
    finally: m['lower_lip'], m['plate'] = was, pl
    assert b.rl[12] > 1.1 * a.rl[12] and not a.cushion and b.cushion == 1
    G = b.groove[4:12]; assert (b.sd(G, np.full(len(G), -1.0)) - a.sd(G, np.full(len(G), -1.0))).min() > 0.4 * face.CHIN_GROOVE[0]
    up = b.M[4:12] + b.U[4:12] * 0.03; assert np.abs(b.sd(up) - a.sd(up)).max() < 1e-4


def test_the_distance_to_a_line_is_the_plain_one():
    """tube and edge_side work column by column for speed: they give what the plain formulas give, a round cone by itself and a line's nearest link"""
    r = np.random.default_rng(3); P = r.normal(size=(400, 3)) * 0.1
    for k in (2, 12, 60):
        C = np.cumsum(r.normal(size=(k, 3)) * 0.01, 0); R = r.random(k) * 0.01; e = np.diff(C, axis=0); q = P[:, None] - C[:-1]; t = np.clip((q * e).sum(2) / (e * e).sum(1), 0, 1); d = np.linalg.norm(q - t[..., None] * e, axis=2) - (R[:-1] + np.diff(R) * t)
        a, u = face.tube(P, C, R); i = d.argmin(1); j = np.arange(len(P)); far = a - d[j, i]; assert far.min() > -1e-12 and (k > 48 or (far.max() < 1e-12 and np.allclose(u, (i + t[j, i]) / (k - 1)))), k      # (a fine chain asks only the links by its two nearest ends)
    C = np.c_[0.01 * np.sin(np.linspace(0, 2, 12)), np.linspace(0.1, -0.1, 12)]; a, far, u = face.edge_side(P[:, :2], C); d = np.linalg.norm(P[:, None, :2] - C[None], axis=2)
    assert np.allclose(far, np.mean(np.maximum(d, 1e-6) ** -4.0, 1) ** -0.25) and (np.sign(a[np.abs(P[:, 0]) > 0.05]) == -np.sign(P[np.abs(P[:, 0]) > 0.05, 0])).all() and (np.abs(a) <= d.min(1) + 1e-12).all()


def test_a_gill_slit_with_a_corner_in_it_still_gets_its_rolled_edge():
    """a foxface's whole gill edge stayed flat, and its lining lay open, because one face of the skin has two of its sides on the slit (29 Dec)"""
    V, faces, uv, tags, G = ring(); nv = len(V); m = 7; at = lambda i, j: nv + i * (m + 1) + j; hole = {(2, 2), (3, 2), (2, 3)}      # (a slit with an elbow: the skin's cell 3, 3 lies in it)
    V = np.r_[V, [[5 + 0.1 * i, 0.1 * j, 0] for i in range(m + 1) for j in range(m + 1)]]
    for i in range(m):
        for j in range(m): f = [at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)]; faces.append(f); uv.append(V[f][:, :2] + 200.0); tags.append('gill' if (i, j) in hole else 'body')
    W, F2, uv2, tags2, up, grid = NM.rows(faces, uv, tags, len(V)); P = W @ V; assert grid['flat'] == 0 and len(grid['covers']) == 1 and len(grid['covers'][0]) == NM.COVER_ROWS + 1
    n = [np.cross(P[f], P[np.roll(f, -1)]).sum(0)[2] for f, t in zip(F2, tags2) if t == 'body']; assert min(n) > 0 and 0.5 * sum(n) == pytest.approx(0.01 * (m * m - 3))      # nothing torn, nothing folded, every bit of skin there once
    assert all(np.allclose(np.asarray(u), P[f][:, :2] + 200.0) for f, u, t in zip(F2, uv2, tags2) if t == 'body')      # ... each with its own place on the map
    odd = [list(f) for f in faces]; k = next(k for k, f in enumerate(odd) if f == [at(1, 2), at(2, 2), at(2, 3), at(1, 3)]); odd[k] = odd[k][:3]; u = list(uv); u[k] = u[k][:3]; assert NM.rows(odd, u, tags, len(V))[-1]['flat'] == 1      # planted: a slit it cannot roll is counted


def test_a_lifted_cover_shows_gills_and_the_covers_own_pale_inside():
    """behind the snapper's lifted cover stood 12 texels of blurred red, and the inside of the cover wore the coat's blue and gold stripes (29 Dec; the plain levels' map, stretched)"""
    from creature_maker.blender import interior
    rows, per = 6, 28; h = per // 2; F, U, T, R, base_v = [], [], [], [], 0
    for k in range(2):
        g = [[base_v + r * per + m for m in range(per)] for r in range(rows)]; R.append(g); base_v += rows * per; x = lambda r: 0.70 + 0.14 * k + 0.12 * r / (rows - 1)
        for r in range(rows - 1):
            for m in range(per): m1 = (m + 1) % per; F.append([g[r][m], g[r][m1], g[r + 1][m1], g[r + 1][m]]); U.append([(x(r), 0.05 + 0.9 * m / per), (x(r), 0.05 + 0.9 * (m + 1) / per), (x(r + 1), 0.05 + 0.9 * (m + 1) / per), (x(r + 1), 0.05 + 0.9 * m / per)]); T.append('gill')
    c0 = base_v; F.append([c0, c0 + 1, c0 + 2]); U.append([(0.04, 0.04), (0.5, 0.04), (0.04, 0.92)]); T.append('cavity'); n = 256; coat = (90, 120, 230); base = np.full((n, n, 3), coat, np.uint8); base[:, : n // 2] = (120, 60, 66); orm = np.full((n, n, 3), 90, np.uint8)
    C = dict(faces=F, ftag=T, uv=U, openings=dict(gill_rows=R), mouth_paint=dict(mouth=(0.5, 0.35, 0.35), gill=(0.55, 0.035, 0.028))); lo, hi = interior.island_box(C); own = [[tuple(0.02 + 0.96 * (np.array(q) - lo) / (hi - lo)) for q in f] for f in U]; NR = dict(V=np.zeros((c0 + 3, 3)), VN=np.ones((c0 + 3, 3)), faces=F, uv=own, tags=T, tongue=np.full((c0 + 3, 2), np.nan))
    b, o, u = interior.near_lining(base, orm, NR, (0.5, 0.35, 0.35), C); b0, _, u0 = interior.near_lining(base, orm, NR, (0.5, 0.35, 0.35)); assert b.shape == b0.shape == (n, 2 * n, 3) and np.array_equal(b[:, n:], b0[:, n:]) and np.allclose(u[-1], u0[-1])      # the mouth keeps its half
    f = b.astype(float); at = lambda k, r, m: f[int((1 - m) * n), int(r * 2 * n)]; mid = lambda i: np.mean(u[i], 0); m = round(interior.NEAR_TOOTH[0] * n); assert np.array_equal(b[:, :m], b0[:, :m]) and all(m / n / 2 <= x <= 0.5 for i, t in enumerate(T) if t == 'gill' for x, _ in u[i])
    for k in range(2):
        cell = lambda r, c: k * (rows - 1) * per + r * per + c; body, cover, room = mid(cell(3, h + 7)), mid(cell(1, 6)), mid(cell(3, 6)); p, q, g = at(0, *body), at(0, *cover), at(0, *room); assert p[0] > 2.5 * p[2] and q[0] / q[2] > 2 * coat[0] / coat[2] and q[0] > q[1] and g[0] > 2.5 * g[2], (p, q, g)      # blood red; behind the cover's edge a rose with the coat's tint in it, not the coat; and deeper in under the cover the gills again, that fill the room there (all of it rose was a plaster over the moon wrasse's slit)
        a, z = u[cell(3, h + 2)], u[cell(3, per - 3)]; x = int(np.mean(a, 0)[0] * 2 * n); y0, y1 = sorted(int((1 - np.mean(e, 0)[1]) * n) for e in (a, z)); line = f[y0:y1, x, 0]; assert (np.diff(np.sign(np.diff(line))) != 0).sum() > 30 and np.ptp(line) > 25      # single threads
        across = f[int((1 - body[1]) * n), int(u[cell(0, h + 7)][0][0] * 2 * n):int(u[cell(rows - 2, h + 7)][2][0] * 2 * n)].sum(-1); assert (np.diff(across) > 25).any()      # a tip's pale edge over the shade under it
    flat = interior.leaves(np.tile(np.linspace(0, 1, 64), (64, 1)), np.tile(np.linspace(0, 1, 64)[:, None], (1, 64)), (0.55, 0.035, 0.028))[0]; assert np.isfinite(flat).all() and flat.max() <= 1.0
