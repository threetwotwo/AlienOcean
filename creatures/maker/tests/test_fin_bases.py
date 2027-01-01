"""back and belly fins stand in a foot of flesh (cage/fin_foot.py), every ray turns on its own hinge (cage/fin_fold.py), and the loop round the eye never crosses the patch
border (cage/eye.untangled); each with a planted fault."""
import numpy as np
from creature_maker.cage import eye, fin_fold, fin_foot, near_fins as NF


class Body:
    """a plain fish: snout at x = 0, 0.2 deep on each side in the middle, a third as wide as deep, a stalk 0.04 high at its end."""
    XEND = 1.0
    @staticmethod
    def half(x): return 0.04 + 0.16 * np.sin(np.pi * np.clip(x, 0, 1)) ** 0.8
    def TOP(self, x): return self.half(np.asarray(x, float))
    def BOT(self, x): return -self.half(np.asarray(x, float))
    def skin_z(self, x, y): h = self.half(np.asarray(x, float)); return h / 3 * np.sqrt(np.clip(1 - (np.asarray(y, float) / h) ** 2, 0, 1))

    def sd_body(self, P): h = self.half(P[..., 0]); return (np.hypot(P[..., 1] / h, 3 * P[..., 2] / h) - 1) * h / 3

def card(x0, x1, nr, spines, high, form, M=21, R=9, sg=1):
    u, t = np.meshgrid(np.linspace(0, 1, M), np.linspace(0, 1, R)); x = x0 + (x1 - x0) * u; root = sg * (form.half(x) - 0.006); f = 0.7 + 0.3 * np.sin(np.pi * np.clip(u * 0.8 + 0.1, 0, 1))
    V = np.stack([x + 0.5 * high * f * t, root + sg * high * f * t, 0 * u], -1).reshape(-1, 3); F = [[r * M + i, r * M + i + 1, (r + 1) * M + i + 1, (r + 1) * M + i] for r in range(R - 1) for i in range(M - 1)]
    return dict(V=V, F=F, UV=np.stack([u, t], -1).reshape(-1, 2), T=t.ravel(), rays=nr, median=dict(cols=M, rows=R, spines=spines))


def fish():
    b = Body(); C = dict(fins=dict(dorsal1=card(0.35, 0.6, 11, 11, 0.11, b), dorsal2=card(0.6, 0.85, 11, 0, 0.09, b), anal=card(0.6, 0.82, 9, 0, 0.09, b, sg=-1)))
    fines = {k: NF.refine(f, k, form=b) for k, f in C['fins'].items()}; return b, C, fines, fin_foot.build(C['fins'], fines, b)


def over(foot, fine, form, sg):
    """how far the web and its rays stand out through the flesh, at the worst, over the lower fifth of its height (above it the rays come out little by little)."""
    from scipy.interpolate import LinearNDInterpolator
    one = foot['one']; V = foot['V'][:one].reshape(-1, len(fin_foot.Q), 3)[:, :-1].reshape(-1, 3); W = np.asarray(fine['V']); q = np.array([f for f in fine['F'] if len(f) == 4]); w = np.linspace(0, 1, 9)[:, None, None]; P = np.concatenate([W[q[:, i]] * (1 - w) + W[q[:, i - 1]] * w for i in range(4)], 1).reshape(-1, 3)      # (all along the edges of its faces)
    z = LinearNDInterpolator(V[:, :2], V[:, 2])(P[:, :2]); h = sg * P[:, 1] - form.half(P[:, 0]); st = fine['stand']; low = h < 0.2 * np.interp(P[:, 0], st['x'], st['H']); m = np.isfinite(z) & low & (h > 0.0005); return float((np.abs(P[m, 2]) - z[m]).max()), int(m.sum())


def test_the_foot_covers_what_stands_in_it_and_lies_on_the_flank():
    b, C, fines, feet = fish(); assert set(feet) == {'dorsal1', 'dorsal2', 'anal'}
    for k, f in feet.items():
        assert np.isfinite(f['V']).all() and np.isfinite(f['N']).all() and np.abs(np.linalg.norm(f['N'], axis=1) - 1).max() < 1e-6 and np.abs(np.asarray(f['S'].sum(1)).ravel() - 1).max() < 1e-9
        G = f['V'][:f['one']].reshape(-1, len(fin_foot.Q), 3); off = np.abs(G[1:-1, 0, 2] - b.skin_z(G[1:-1, 0, 0], G[1:-1, 0, 1])); assert off.max() < 0.0015, (k, off.max())      # its lower edge is on the skin
        d, n = over(f, fines[k], b, -1 if k == 'anal' else 1); assert n > 30 and d < 0.0004, (k, d, n)
        V, F = f['V'], [q for q in f['F1']]; q = np.array(F); a = np.cross(V[q[:, 2]] - V[q[:, 0]], V[q[:, 3]] - V[q[:, 1]]); assert ((a * f['N'][q[:, 0]]).sum(1) > 0).mean() > 0.98      # faces look out of the fish
    stout = {k: dict(f, V=np.asarray(f['V']) * [1, 1, 0] + [0, 0, 0.004]) for k, f in fines.items()}; own = fin_foot.build(C['fins'], stout, b)['dorsal1']; thin = dict(own, V=own['V'] * [1, 1, 0.3])
    assert over(own, stout['dorsal1'], b, 1)[0] < 0.0004 and over(thin, stout['dorsal1'], b, 1)[0] > 0.0008      # thick spines too; planted: a foot too thin for them


def test_a_foot_says_where_its_points_stand_so_a_slanting_band_runs_on_over_it():
    b, C, fines, feet = fish()      # (a moorish idol, 26 Dec: the foot wore the skin it was lifted from, a slanting stripe went straight up it and stood beside its own way on in the fin)
    for k, f in feet.items():
        P, L = np.asarray(f['place'], float), np.asarray(f['look'], float); assert P.shape == L.shape == (f['one'], 3) and np.abs(P - np.asarray(f['V'])[:f['one']]).max() < 0.004
        sg = -1 if k == 'anal' else 1; top = np.asarray(f['rise']) > 0.95; x, y = P[top, 0].mean(), P[top, 1].mean(); band = [(np.array([[x - 0.03, y - sg * 0.02], [x + 0.03, y - sg * 0.02], [x + 0.03, y + sg * 0.1], [x - 0.03, y + sg * 0.1]]), 0.0)]
        inside = top & (np.abs(P[:, 0] - x) < 0.02); low = np.c_[L[:, 0] - 0.05, L[:, 1:]]      # the skin it wears lies outside the band
        assert NF._place_in(band, P[inside], low[inside]).max() < 0.05 and NF._place_in(band, low[inside], low[inside]).min() > 0.95      # planted: asked where the skin lies, no border is ever between


def test_two_back_fins_on_one_line_share_one_foot():
    b, C, fines, feet = fish(); k = len(fin_foot.Q); A, D = feet['dorsal1'], feet['dorsal2']
    a, d = A['V'][A['one'] - k:A['one']], D['V'][:k]; assert np.abs(a - d).max() < 1e-9 and np.abs(A['N'][A['one'] - k:A['one']] - D['N'][:k]).max() < 1e-9
    C['fins']['dorsal2']['V'] = C['fins']['dorsal2']['V'] + [0.03, 0, 0]; fines = {q: NF.refine(f, q, form=b) for q, f in C['fins'].items()}; far = fin_foot.build(C['fins'], fines, b)
    assert np.abs(far['dorsal1']['V'][A['one'] - k:A['one'], 0].max() - far['dorsal2']['V'][:k, 0].min()) > 1e-3      # planted: two fins apart each run out on their own


def test_every_ray_lies_down_on_its_own_hinge_and_none_goes_through_the_back():
    b, C, fines, feet = fish(); fo = fin_fold.folds(C, b); assert set(fo) == {'dorsal1', 'dorsal2', 'anal'}
    for k, f in fo.items():
        V, T, sg = C['fins'][k]['V'], C['fins'][k]['T'], -1 if k == 'anal' else 1; h = lambda P: sg * P[:, 1] - b.half(P[:, 0]); L = fin_fold.laid(V, f['hinge'], f['turn'], f['way'], 1.0); out = T > 0.6
        assert h(L)[out].min() > 0.003 and h(L)[out].max() < 0.75 * h(V)[out].max() and np.abs(f['turn'][T == 0]).max() == 0 and np.isfinite(L).all()
        r = np.linalg.norm(V[:, :2] - f['hinge'], axis=1); assert np.abs(np.linalg.norm(L[:, :2] - f['hinge'], axis=1) - r).max() < 1e-9      # rigid: a ray is no longer or shorter lying down
        one = np.tile(f['hinge'].mean(0), (len(V), 1)); assert h(fin_fold.laid(V, one, f['turn'], f['way'], 1.0))[out].min() < -0.02      # planted: one hinge for the whole fin drives its rear into the back
    a, d = fo['dorsal1'], fo['dorsal2']; M = 21; La, Ld = (fin_fold.laid(C['fins'][k]['V'], fo[k]['hinge'], fo[k]['turn'], fo[k]['way'], 1.0).reshape(-1, M, 3) for k in ('dorsal1', 'dorsal2'))
    apart = lambda A, D: np.linalg.norm(A[:, -1] - D[:, 0], axis=-1).max(); up = apart(*(np.reshape(C['fins'][k]['V'], (-1, M, 3)) for k in ('dorsal1', 'dorsal2'))); assert apart(La, Ld) < 1.05 * up and abs(a['seam'][0] - d['hinge'].reshape(-1, M, 2)[0, 0, 0]) < 1e-9 and 'seam' not in d      # the two stay one fin, folded


def test_a_back_fin_in_two_parts_keeps_one_edge_at_a_cruise(monkeypatch):
    """the spiny part lies down further than the soft one as a fish cruises (head_motion.gd FOLD_CRUISE): the edge they share must not jump where they meet (a moon wrasse, 25 Dec)."""
    b, C, _, _ = fish(); M = 21; edge = lambda V: np.asarray(V).reshape(-1, M, 3)[-1, :, :2]
    def step(seam):
        monkeypatch.setattr(fin_fold, 'SEAM', seam); fo = fin_fold.folds(C, b); a, d = fo['dorsal1'], fo['dorsal2']; t = np.clip(1 - (a['seam'][0] - a['hinge'][:, 0]) / a['seam'][1], 0, 1); w = t * t * (3 - 2 * t)      # (creature_school_mesh.gd _fold_weights)
        A, D = (edge(fin_fold.laid(C['fins'][k]['V'], f['hinge'], f['turn'], f['way'], u)) for k, f, u in (('dorsal1', a, 0.6 * (1 - w) + 0.22 * w), ('dorsal2', d, 0.22))); assert np.linalg.norm(A[-1] - D[0]) < 1.05 * np.linalg.norm(edge(C['fins']['dorsal1']['V'])[-1] - edge(C['fins']['dorsal2']['V'])[0])
        s_ = np.diff(A, axis=0); return np.degrees(np.abs(np.arctan2(s_[-6:, 1], s_[-6:, 0]))).max()      # how steep the edge gets on its way to the seam
    now, before = step(fin_fold.SEAM), step(0.0); assert now < 30 and before > now + 20, (now, before)      # planted: the change over the last web alone


def crossed(outer, ring, inner):
    """quads between the loops with a triangle the wrong way round, whichever way they are cut."""
    n = 0
    for a, b in ((outer, ring), (ring, inner)):
        a1, b1 = np.roll(a, -1, 0), np.roll(b, -1, 0); ar = lambda p, q, r: np.cross(np.c_[q - p, 0 * p[:, 0]], np.c_[r - p, 0 * p[:, 0]])[:, 2]
        n += int(sum((ar(*t) >= 0) for t in ((a, b, b1), (a, b1, a1), (a1, a, b), (a1, b, b1))).astype(bool).sum())
    return n


def test_the_loop_round_the_eye_never_crosses_the_patch_border():
    """a border that doubles back as seen from the eye (two border vertices one below the other in front of a trevally's eye)."""
    a = np.linspace(0, 2 * np.pi, 20, endpoint=False); c = np.stack([np.cos(a), np.sin(a)], -1); outer = 2.0 * c; outer[5] = [0.25, 1.35]; outer[4] = [0.35, 1.95]; ring, inner = 1.45 * c, 1.15 * c
    turn = -1 if crossed(outer * [1, -1], ring * [1, -1], inner * [1, -1]) < crossed(outer, ring, inner) else 1; flip = np.array([1, turn]); assert crossed(outer * flip, ring * flip, inner * flip) > 0      # planted: the loop as it was laid
    new = eye.untangled(outer * flip, ring * flip, inner * flip, turn); assert crossed(outer * flip, new, inner * flip) == 0
    assert (np.linalg.norm(new - ring * flip, axis=1) > 1e-9).sum() < 8      # only the loop's vertices at the fault move


def test_a_closing_tail_does_not_stir_inside_the_stalk():
    b = Body(); M, R = 17, 7; u, t = np.meshgrid(np.linspace(-1, 1, M), np.linspace(0, 1, R)); V = np.stack([0.96 + 0.3 * t, 0.036 * u + 0.12 * u * t, 0 * u], -1).reshape(-1, 3)
    f = dict(V=V, F=[], UV=np.stack([(u + 1) / 2, t], -1).reshape(-1, 2), T=t.ravel(), rays=17); C = dict(fins=dict(caudal=f)); d = fin_fold.folds(C, b)['caudal']
    S = NF._shares(np.repeat(np.arange(M), 60), np.tile(np.linspace(0, R - 1, 60), M), R, M); P, T = S @ V, S @ f['T']; h, a = fin_fold.at_points(d, S, T); L = fin_fold.laid(P, h, a, d['way'], 1.0); move = np.linalg.norm(L - P, axis=1); inside = P[:, 0] < 0.995
    assert move[inside].max() < 0.0015 and np.abs(L[T == 1, 1]).max() < 0.8 * np.abs(P[T == 1, 1]).max()      # it closes, and the stalk's end stays shut
    root = np.repeat(V[:M, :2], 60, 0); assert np.linalg.norm(fin_fold.laid(P, root, S @ np.tile(d['full'], R), 1.0, 1.0) - P, axis=1)[inside].max() > 0.003      # planted: each ray turned about its buried end


def test_folded_rays_lie_one_on_the_other_in_their_order():
    """front rays with room to lie down before rear ones that have none, as in a clownfish's belly fin: laid down each on its own they crossed, and the web lay over itself."""
    M, R = 11, 9; x = np.linspace(0, 0.2, M); t = np.linspace(0, 1, R); G = np.stack(np.broadcast_arrays(x[None], 0.1 * t[:, None]), -1); T = np.repeat(t[:, None], M, 1); at = G[0]; asked = np.radians(np.linspace(75, 5, M))
    lie = lambda turn: [fin_fold._turned(G[:, c], at[c], -turn[c]) for c in range(M)]; least = lambda P: min(fin_fold.behind(P[c][1:], P[c + 1], 1) for c in range(M - 1)); new = fin_fold._stacked(G, T, at, np.full(M, 0.01), asked, 1)
    assert least(lie(asked)) < -0.001 and least(lie(new)) > 0 and (new <= asked + 1e-9).all() and new[-1] == asked[-1] and new[0] > np.radians(15)      # planted: as far as each one's own room goes


class Trunk:
    """a side fin's flank: a round trunk along x, 0.1 half high, 0.05 half wide (its distance to first order)."""
    R = np.array([0.1, 0.05])
    @classmethod
    def sd_body(cls, P):
        P = np.asarray(P, float); q = np.linalg.norm(P[..., 1:] / cls.R, axis=-1) + 1e-12; return (q - 1) * q / (np.linalg.norm(P[..., 1:] / cls.R ** 2, axis=-1) + 1e-12)
    sd_flank = sd_body


class Fleshy(Trunk):
    """... with the fleshy base of its fin on it, 0.006 high."""
    @classmethod
    def sd_flank(cls, P): P = np.asarray(P, float); return cls.sd_body(P) - 0.006 * np.exp(-((P[..., 0] - 0.42) / 0.06) ** 2 - (P[..., 1] / 0.05) ** 2)


def side_fin(lean, nr=9, M=17, R=9, long=0.16, hollow=0.0, swept=0.0, inside=0.0):
    """a paddle of rays rooted in a line up the flank just under its skin, swept back and `lean` (sine) off it. hollow: how far the middle of that line is set back, swept: how far its lower end is, inside: how much further in its rays have their heads."""
    u, t = np.meshgrid(np.linspace(0, 1, M), np.linspace(0, 1, R)); y = 0.02 - 0.05 * u; z = Trunk.R[1] * np.sqrt(1 - (y / Trunk.R[0]) ** 2) - 0.004; fan = 0.5 - 1.1 * u; c = np.sqrt(1 - lean ** 2); d = np.stack([c * np.cos(fan), c * np.sin(fan), lean + 0 * u], -1)
    V = np.stack([0.4 + hollow * np.sin(np.pi * u) + swept * u, y, z], -1) + d * ((long + inside) * t - inside)[..., None]; F = [[r * M + i, r * M + i + 1, (r + 1) * M + i + 1, (r + 1) * M + i] for r in range(R - 1) for i in range(M - 1)]
    return dict(V=V.reshape(-1, 3), F=F, UV=np.stack([u, t], -1).reshape(-1, 2), T=t.ravel(), rays=nr, fan=dict(cols=M, rows=R))


def test_a_side_fin_grows_out_of_a_muscle_closed_all_round():
    a = np.linspace(0, 2 * np.pi, 400, endpoint=False); x = np.linspace(0.2, 0.7, 120); g = np.array([[p, Trunk.R[0] * np.cos(q), Trunk.R[1] * np.sin(q)] for p in x for q in a]); n = g * [0, 1, 1] / [1, *Trunk.R ** 2]; skin = (g, n / np.linalg.norm(n, axis=1, keepdims=True))
    for lean in (0.35, 0.8):      # a pectoral along the flank, a pelvic that stands off it
        c = side_fin(lean); fine = NF.refine(c, 'pectoral_L', body=skin); f = fin_foot.build_pairs(dict(pectoral_L=c), dict(pectoral_L=fine), Trunk)['pectoral_L']; k = len(fin_foot.Q2); V = f['V'].reshape(-1, k, 3); N = f['N'].reshape(-1, k, 3)
        assert np.isfinite(V).all() and np.isfinite(N).all() and np.abs(np.asarray(f['S'].sum(1)).ravel() - 1).max() < 1e-9 and np.abs(V[0] - V[-1]).max() < 1e-9      # one collar, closed
        assert np.abs(Trunk.sd_body(V[:, 0])).max() < 0.001 and np.abs(np.linalg.norm(np.diff(V[:, -1], axis=0), axis=-1)).max() < 0.02      # its lower edge on the skin all the way round
        e = len(fin_foot.TURN); own = np.arange(e, e + fine['cols']); lit = (N[own, 0] * N[own, 2]).sum(-1); assert lit.min() > 0.8, lit.min()      # it leaves the skin facing as the skin does: no line
        up = fin_foot.facing(f, np.tile([0, 0, 1.0], (len(fine['V']), 1))).reshape(-1, k, 3); assert np.abs(up[own, -1] - [0, 0, 1]).max() < 1e-6 and np.abs(up[own, 1] - N[own, 1]).max() < 1e-6      # ... and meets the rays facing as they do
        sheet = fin_foot.root_facing(f, np.tile([0.0, 0.6, 0.8], (len(fine['V']), 1))); far = f['past'] > fin_foot.RAY_SHOWS; assert np.abs(sheet[f['past'] <= 0] - f['root'][f['past'] <= 0]).max() < 1e-9 and np.abs(sheet[far] - [0, 0.6, 0.8]).max() < 1e-9      # a ray comes up out of the flesh little by little
        turned = fin_foot.root_facing(f, -f['root']); assert (turned * -f['root']).sum(1).min() > 0.999      # a sheet wound the other way keeps its own face all the way to the flesh
        area = lambda U: np.array([np.cross(np.r_[U[q[1]] - U[q[0]], 0], np.r_[U[q[2]] - U[q[0]], 0])[2] + np.cross(np.r_[U[q[2]] - U[q[0]], 0], np.r_[U[q[3]] - U[q[0]], 0])[2] for q in f['F1']])
        got = area(f['UV']); line = area(np.c_[np.repeat(f['UV'].reshape(-1, k, 2)[:, -1, 0], k), f['UV'][:, 1]]); assert (got * np.sign(np.median(got)) > 0).all() and (np.abs(line) < 1e-12).sum() > 50      # the ends have paint of their own; planted: every column straight down its ray's line
        # what is painted along the rays (straight on the map) comes in to the foot's edge straight along them and runs no more than a little askew below it: a zigzag stood in a sergeant major's rays (29 Dec)
        U = f['UV'].reshape(-1, k, 2)[own, :, 0]; bend = lambda A: np.abs(np.diff(A, axis=1)[:, -1]).max() / np.ptp(fin_foot.Q2[-2:]) * 0.1; wide_ = np.ptp(U[:, -1])
        assert bend(U) < 0.006 * wide_ and np.abs(U[:, 0] - U[:, -1]).max() < 1.05 * fin_foot.TURN_MAP * wide_, (bend(U) / wide_, np.abs(U[:, 0] - U[:, -1]).max() / wide_)
        q_ = fin_foot.Q2; far_ = U[:, :1] + 2 * (U[:, :1] - U[:, -1:]); assert bend(far_ * (1 - q_) + U[:, -1:] * q_) > 0.012 * wide_      # planted: as it was, spread by its length on the skin and evenly on the way
        w, t = np.asarray(fine['V']), np.asarray(fine['T']); body = w[(Trunk.sd_body(w) > 0.0005) & (t < 0.85 * (t - f['past']))]
        def bare(foot):      # how far the web and its rays stand out through the muscle
            from scipy.spatial import cKDTree
            m = foot['rise'] > 0.05; i = cKDTree(foot['V'][m]).query(body)[1]; return float(((body - foot['V'][m][i]) * foot['N'][m][i]).sum(1).max())
        was = fin_foot.PAIR_PLUMP, fin_foot.PAIR_FILLET, fin_foot.BARE; fin_foot.PAIR_PLUMP, fin_foot.PAIR_FILLET, fin_foot.BARE = 0.0, 0.05, 0.0
        try: thin = fin_foot.build_pairs(dict(pectoral_L=c), dict(pectoral_L=fine), Trunk)['pectoral_L']
        finally: fin_foot.PAIR_PLUMP, fin_foot.PAIR_FILLET, fin_foot.BARE = was
        assert len(body) > 20 and bare(f) < 0.0004 and bare(thin) > bare(f) + 0.0004, (len(body), bare(f), bare(thin))      # planted: a skin with no muscle under it, the rays stand through it


def flank(form):
    """points of a form's skin (sd_flank) with their normals."""
    from creature_maker.form import grad
    a = np.linspace(0, 2 * np.pi, 400, endpoint=False); g = np.array([[p, Trunk.R[0] * np.cos(q), Trunk.R[1] * np.sin(q)] for p in np.linspace(0.2, 0.7, 120) for q in a])
    for _ in range(4): g = g - form.sd_flank(g)[:, None] * grad(form.sd_flank, g)
    return g, grad(form.sd_flank, g)


def test_the_muscle_stands_on_the_skin_the_fish_wears_and_does_not_fold():
    """23 Dec: laid on the loft, not on the fleshy base the loft carries there, the lower half of a snapper's and a trevally's muscle sank under the skin; and where the row of roots is hollow
    its columns crossed at its front edge."""
    from creature_maker.form import grad
    c = side_fin(0.35, hollow=0.02); c['V'][:, 2] += 0.006; fine = NF.refine(c, 'pectoral_L', body=flank(Fleshy)); k = len(fin_foot.Q2); e = len(fin_foot.TURN); own = np.arange(e, e + fine['cols'] - 1)
    class Loft(Fleshy): sd_flank = Trunk.sd_body      # planted: the loft alone
    def deep(form): V = fin_foot.build_pairs(dict(pectoral_L=c), dict(pectoral_L=fine), form)['pectoral_L']['V'].reshape(-1, k, 3)[own]; return float((Fleshy.sd_flank(V[:, 1:]) < -0.0005).mean())
    assert deep(Fleshy) == 0 and deep(Loft) > 0.1, (deep(Fleshy), deep(Loft))
    def folded():
        f = fin_foot.build_pairs(dict(pectoral_L=c), dict(pectoral_L=fine), Fleshy)['pectoral_L']; V, N = f['V'], f['N']; q = np.array([x for x in f['F'] if x[0] // k in own]); n = lambda i, j: np.cross(V[q[:, i]] - V[q[:, 0]], V[q[:, j]] - V[q[:, 0]]); m = N[q].mean(1)
        return int((((n(1, 2) * m).sum(1) < 0) | ((n(2, 3) * m).sum(1) < 0)).sum())
    assert folded() == 0, folded()


def test_the_flank_a_fin_stands_on_is_the_near_level_s_own_skin():
    """form.sd_flank is what cage/near.py lays the skin on behind the gill cover (face.sd)."""
    from creature_maker.face import Face
    import os; from creature_maker import record; from creature_maker.form import Form, grad
    form = Form(record.adapt(os.path.join(os.path.dirname(__file__), '..', '..', 'tracer', 'tests', 'data', 'trevally_record.json'))); face = Face(form); x0 = face.rear[:, 0].max() + 0.012; x, y = (a.ravel() for a in np.meshgrid(np.linspace(x0, x0 + 0.08, 30), np.linspace(-0.06, 0.02, 12)))
    P = np.stack([x, y, form.skin_z(x, y)], -1)
    for _ in range(6): P = P - face.sd(P)[:, None] * grad(face.sd, P)
    assert len(P) > 60 and np.abs(form.sd_flank(P)).max() < 2e-4 and np.abs(form.sd_body(P)).max() > 1e-3, (np.abs(form.sd_flank(P)).max(), np.abs(form.sd_body(P)).max())      # planted: the loft alone lies under it


def test_a_side_fin_held_wide_open_shows_no_root_through_its_flesh():
    """a hanging fish holds its side fins 26 degrees off (head_motion OAR_REST + OAR_PULL strokes): what stands in the flesh stays in it. Planted: the rays whole, from their heads out."""
    from creature_maker import rig
    from scipy.spatial.transform import Rotation as Rt
    a = np.linspace(0, 2 * np.pi, 400, endpoint=False); x = np.linspace(0.2, 0.7, 120); g = np.array([[p, Trunk.R[0] * np.cos(q), Trunk.R[1] * np.sin(q)] for p in x for q in a]); n = g * [0, 1, 1] / [1, *Trunk.R ** 2]; skin = (g, n / np.linalg.norm(n, axis=1, keepdims=True))
    c = side_fin(0.35, long=0.25, inside=0.09); fine = NF.refine(c, 'pectoral_L', body=skin); f = fin_foot.build_pairs(dict(pectoral_L=c), dict(pectoral_L=fine), Trunk)['pectoral_L']; heads = c['V'][:17]; up = heads[0] - heads[-1]; hold = rig.ray_hold(c['T'])
    def stroke(P, S):
        h = (S @ hold)[:, None]; r = Rt.from_rotvec(up / np.linalg.norm(up) * np.radians(26)); r = r if r.apply([[1.0, 0, 0]])[0, 2] > 0 else r.inv(); return P * (1 - h) + h * (r.apply(P - heads.mean(0)) + heads.mean(0))
    def bare(s):      # how far a ray below the flesh's edge stands out of it, x the flesh's height
        from scipy.spatial import cKDTree
        used = np.unique(np.concatenate([np.asarray(q) for q in s['F']])); used = used[(np.asarray(f['past'])[used] < 0)]; P = stroke(np.asarray(s['V'], float), s['S'])[used]; Q = stroke(f['V'], f['S']); k = len(fin_foot.Q2); Q = Q.reshape(-1, k, 3)
        N = np.cross(np.gradient(Q, axis=0), np.gradient(Q, axis=1)).reshape(-1, 3); N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-15; N = N * np.where((N * f['N']).sum(1, keepdims=True) < 0, -1, 1); Q = Q.reshape(-1, 3); m = np.flatnonzero(f['N'][:, 2] > 0.3); i = m[cKDTree(Q[m]).query(P)[1]]; return float(((P - Q[i]) * N[i]).sum(1).max() / f['high'])
    s = fin_foot.begin(fine, f); print(bare(s), bare(fine)); assert bare(s) < 0.08 < 0.25 < bare(fine)
    assert np.abs(np.asarray(s['S'].sum(1)).ravel() - 1).max() < 1e-9 and np.isfinite(s['V']).all() and len(s['F']) < len(fine['F'])


def test_a_foot_says_it_is_flesh_and_the_web_that_it_is_not():
    """the export's thickness (COLOR_0 R): the engine lights 1 as skin, 0.9 and under as a thin sheet. The foot is flesh where it leaves the flank and web at its upper edge, on every fin."""
    b, C, fines, feet = fish()
    for k, f in feet.items():
        r = fin_foot.flesh(f); up = np.resize(f['rise'], len(r)); assert len(r) == len(f['V'])
        assert (r[up < 0.15] == 1).all() and np.allclose(r[up == 1], np.minimum(0.9, 1 - fin_foot.WEB_LESS * f['T'][up == 1])) and (np.diff(r.reshape(-1, len(fin_foot.Q)), axis=1) < 1e-12).all(), k      # (as thick there as the web it ends on)
        assert np.allclose(r[:f['one']], r[f['one']:])      # both sides of the fish alike
        assert not ((1 - 0.85 * f['T'])[up < 0.15] > 0.98).all()      # planted: the thickness as it was, by the way along the ray alone, lets the sun through the muscle's belly


def test_the_muscle_rises_with_the_rays_it_covers():
    """23 Dec: over a fin that lies along the flank the muscle stood at its full height a third of the way up, and its front caught the light as a drawn line. It leaves the skin gently now."""
    from creature_maker.form import grad
    k = len(fin_foot.Q2); e = len(fin_foot.TURN); c = side_fin(0.12); fine = NF.refine(c, 'pectoral_L', body=flank(Trunk)); own = np.arange(e + fine['cols'] // 5, e + fine['cols'] * 4 // 5)
    def steep():      # degrees between the muscle's facing and the skin's under it, the worst of each column's lower two thirds
        f = fin_foot.build_pairs(dict(pectoral_L=c), dict(pectoral_L=fine), Trunk)['pectoral_L']; V, N = (f[q].reshape(-1, k, 3)[own, 1:7] for q in 'VN'); return float(np.median(np.degrees(np.arccos(np.clip((N * grad(Trunk.sd_flank, V)).sum(-1), -1, 1))).max(1)))
    now, was = steep(), fin_foot.CLIMB; fin_foot.CLIMB = 1e-6
    try: plate = steep()      # planted: the plate about the roots, at its full height at once
    finally: fin_foot.CLIMB = was
    assert now < 16 and plate > now + 5, (now, plate)



def test_no_shelf_stands_over_a_swept_fin():
    """24 Dec: over the trevally's side fin stood a small shiny knob. The muscle climbed the first ray as high as the middle ones, and where the rays run off the square of their row the first ones' inner
    columns began above the fin, climbed over its rim and came down again behind it. It is a lens now, whose ends lie down on the flank, its inner side starts under the fin and only climbs."""
    k = len(fin_foot.Q2); e = len(fin_foot.TURN); c = side_fin(0.2, swept=0.05, long=0.3); fine = NF.refine(c, 'pectoral_L', body=flank(Trunk)); nc = fine['cols']; m = nc + 2 * e; inner = np.arange(m, m + nc); W = np.asarray(fine['V'])[:nc * fine['rows']].reshape(fine['rows'], nc, 3); a = (W[-1, 0] - W[0, 0])[:2]; a /= np.linalg.norm(a)
    def shelf():      # how high the muscle stands at the first ray, x its height in the middle; share of the inner side that starts above the fin, seen from the side; how far one of its columns comes down again
        V = fin_foot.build_pairs(dict(pectoral_L=c), dict(pectoral_L=fine), Trunk)['pectoral_L']['V'].reshape(-1, k, 3); h = Trunk.sd_flank(V); d = V[inner, 0, :2] - W[0, 0, :2]
        return float(h[e, -1] / h[e:e + nc, -1].max()), float((a[0] * d[:, 1] - a[1] * d[:, 0] > 0.002).mean()), float((np.maximum.accumulate(h[inner], 1) - h[inner]).max())
    now, was = shelf(), (fin_foot.PAIR_LENS, fin_foot.SWEPT)
    try: fin_foot.PAIR_LENS, fin_foot.SWEPT = 1.0, 1e-6; old = shelf()      # planted: as high at its ends as in its middle, its columns square to the row of roots
    finally: fin_foot.PAIR_LENS, fin_foot.SWEPT = was
    assert now[0] < 0.65 and old[0] > 0.8 and now[1] < 0.05 and old[1] > 0.1 and now[2] < 1e-4, (now, old)


def test_the_inner_side_wears_what_is_painted_as_high_up_the_flank():
    """23 Dec: over a side fin one looks down behind it, on the inner side of its muscle. That read the outer side's paint ray by ray, and there the same ray starts lower: the trevally's pale belly stood
    as a shiny knob on its blue flank. Both sides of the muscle's lower edge read the map at the same height now."""
    k = len(fin_foot.Q2); c = side_fin(0.35); fine = NF.refine(c, 'pectoral_L', body=flank(Trunk)); m = fine['cols'] + 2 * len(fin_foot.TURN)
    def off():      # body lengths between a point of the inner side's lower edge and the height its paint was made for
        f = fin_foot.build_pairs(dict(pectoral_L=c), dict(pectoral_L=fine), Trunk)['pectoral_L']; y = f['V'].reshape(-1, k, 3)[:, 0, 1]; u = f['UV'].reshape(-1, k, 2)[:, 0, 0]; return float(np.percentile(np.abs(np.interp(u[m:], u[:m], y[:m]) - np.clip(y[m:], y[:m].min(), y[:m].max())), 90))
    now, was = off(), fin_foot.INNER; fin_foot.INNER = np.array([1.0, 0.0, 0.0])
    try: blind = off()      # planted: the paint of whatever lies nearest along the fish
    finally: fin_foot.INNER = was
    assert now < 0.006 and blind > 2 * now + 0.004, (now, blind)


def test_the_skin_climbs_the_rays_in_streaks_and_the_pigment_comes_down_between():
    """a living bluefin trevally's side fin: pale skin runs up its rays into the yellow. Turned at one height all along the root (SKIN_CLIMB 1, 1), the yellow began in one drawn arc"""
    from creature_maker import maps
    ph = np.linspace(0, 12, 12 * 40 + 1); k = np.arange(1, 12) * 40
    def streaks(): h = maps.skin_climb(ph); return h, h[k].mean() / h[k - 20].mean(), np.ptp(h[k]) / h[k].mean()      # (how much further on a ray than between two; how unlike the rays are)
    h, up, own = streaks(); assert up > 1.5 and own > 0.2 and 0.8 < h.mean() < 1.25, (up, own, h.mean())      # (the same way out on the whole: wider, it was a pale stump)
    was, maps.SKIN_CLIMB = maps.SKIN_CLIMB, (1.2, 1.0)
    try: _, up, own = streaks(); assert up < 1.2, (up, own)      # planted: no higher on a ray than beside it
    finally: maps.SKIN_CLIMB = was


def test_a_side_fins_foot_is_lit_as_the_skin_where_it_comes_out_of_it_however_high_up_that_is():
    """29 Dec: at its two ends a side fin's foot comes out of the drawn skin only half way up. Counted from its own start it had turned to the sky by then: a crest of bright crumbs at the top of the root
    (sergeant major, snapper, moon wrasse). A flat flank, a foot that runs under it as far as half way and rises out of it from there, facing up from the first."""
    x, y = np.meshgrid(np.linspace(-0.1, 0.1, 21), np.linspace(-0.1, 0.1, 21)); V = np.c_[x.ravel(), y.ravel(), 0 * x.ravel()]; F = [[21 * a + b, 21 * a + b + 1, 21 * a + b + 22, 21 * a + b + 21] for a in range(20) for b in range(20)]; k = len(fin_foot.Q2); r = np.tile(fin_foot.Q2, 40); a = np.repeat(np.linspace(0, 2 * np.pi, 40), k)
    way = 0.05 - 0.03 * r; P = np.c_[way * np.cos(a), way * np.sin(a), 0.02 * (r - 0.5)]; up = np.tile([0.0, 0.9, 0.436], (len(P), 1)); sd = lambda P: np.asarray(P, float)[..., 2]
    f = fin_foot.tuck(dict(V=P.copy(), N=up.copy(), rise=r.copy()), (V, F), sd, k); last = (f['seen'].reshape(-1, k) <= 0).sum(1) - 1; line = fin_foot.comes_out(f); turned = lambda f: np.degrees(np.arccos(np.clip(f['N'].reshape(-1, k, 3)[np.arange(40), last, 2], -1, 1)))
    assert (last > 2).all() and turned(f).max() < 8 and (np.linalg.norm(line[:, :2], axis=1) < 0.045).all() and np.abs(line[:, 2]).max() < 0.002, (last, turned(f).max())      # (and the line it comes out on lies nearly half way up, on the skin)
    assert turned(fin_foot.tuck(dict(V=P.copy(), N=up.copy(), rise=r.copy()), (V, F), sd)).min() > 50      # planted: counted from its own start


def test_a_low_foot_stands_up_out_of_the_ridge_in_the_light_too():
    """a low back fin's foot is hardly higher than the band in which a foot keeps the skin's own shading, and all of it was lit as the ridge of the back, flat to the sky: a pale thread along the back (26 Dec)."""
    b = Body(); C = dict(dorsal2=card(0.6, 0.85, 11, 0, 0.03, b)); fines = {'dorsal2': NF.refine(C['dorsal2'], 'dorsal2', form=b)}; k = len(fin_foot.Q)
    x, a = np.meshgrid(np.linspace(0.5, 0.95, 90), np.linspace(-np.pi, np.pi, 72), indexing='ij'); h = b.half(x); V = np.stack([x, h * np.cos(a), h / 3 * np.sin(a)], -1).reshape(-1, 3); F = [[i * 72 + j, i * 72 + j + 1, (i + 1) * 72 + j + 1, (i + 1) * 72 + j] for i in range(89) for j in range(71)]

    def up_there():      # how far its middle part (half to three quarters up) faces the sky
        f = fin_foot.tuck(fin_foot.build(C, fines, b)['dorsal2'], (V, F), b.sd_body); n = len(f['V']); up = np.resize(f['rise'], n); m = (up > 0.45) & (up < 0.8); return float(np.median(f['N'][m, 1]))
    now, was = up_there(), fin_foot.TUCK_LIT_UP; fin_foot.TUCK_LIT_UP = 1e6
    try: then = up_there()
    finally: fin_foot.TUCK_LIT_UP = was
    print(now, then); assert now < 0.35 < 0.6 < then      # planted: by the height alone
