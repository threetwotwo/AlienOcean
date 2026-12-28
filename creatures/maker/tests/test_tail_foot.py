"""the tail grows out of its stalk through a foot of flesh (cage/fin_foot.build_tail), and the feet of the other fins sit in the drawn skin and thin out onto the web (24 Dec);
each with a planted fault."""
import numpy as np
from creature_maker.cage import fin_foot, near_fins as NF
from creature_maker.form import grad
from test_fin_bases import Body, fish


class Stalk:
    """the end of a fish: a stalk 0.12 high that thins to a blade and rounds off at x = 0.98."""
    XEND = 0.98
    @staticmethod
    def half(x): x = np.asarray(x, float); return 0.06 * np.sqrt(np.clip(1 - np.clip((x - 0.94) / 0.0401, 0, 1) ** 2, 0, 1))
    def TOP(self, x): return self.half(x)
    def BOT(self, x): return -self.half(x)
    def stalk(self, top, x, half=False): h = 0.06 + 0 * np.asarray(x, float); return h if half else np.where(top, h, -h)      # without the rounded end (form.Form.stalk)
    def skin_z(self, x, y): x = np.asarray(x, float); w = 0.002 + 0.028 * np.clip((0.965 - x) / 0.085, 0, 1) ** 1.5; return w * np.sqrt(np.clip(1 - (np.asarray(y, float) / np.maximum(self.half(x), 1e-9)) ** 2, 0, 1))
    def sd_flank(self, P): return np.abs(P[..., 2]) - self.skin_z(P[..., 0], P[..., 1])


def tail(M=33, R=9, nr=17):
    u, t = np.meshgrid(np.linspace(-1, 1, M), np.linspace(0, 1, R)); V = np.stack([0.938 + 0.25 * t * (1 + 0.15 * u * u), 0.055 * u * (1 + 1.2 * t), 0 * u], -1).reshape(-1, 3)
    F = [[r * M + i, r * M + i + 1, (r + 1) * M + i + 1, (r + 1) * M + i] for r in range(R - 1) for i in range(M - 1)]; return dict(V=V, F=F, UV=np.stack([(u + 1) / 2, t], -1).reshape(-1, 2), T=t.ravel(), rays=nr, fan=dict(cols=M, rows=R))


def stalk():
    b = Stalk(); x, y = np.meshgrid(np.linspace(0.85, 0.979, 60), np.linspace(-0.999, 0.999, 41)); y = y * b.half(x); P = np.stack([x, y, b.skin_z(x, y)], -1).reshape(-1, 3); e = 1e-5
    g = np.stack([-(b.skin_z(P[:, 0] + e, P[:, 1]) - b.skin_z(P[:, 0] - e, P[:, 1])) / (2 * e), -(b.skin_z(P[:, 0], P[:, 1] + e) - b.skin_z(P[:, 0], P[:, 1] - e)) / (2 * e), np.ones(len(P))], -1); g /= np.linalg.norm(g, axis=1, keepdims=True); m = np.array([1, 1, -1])
    c = tail(); fine = NF.refine(c, 'caudal', body=(np.vstack([P, P * m]), np.vstack([g, g * m]))); return b, c, fine, fin_foot.build_tail(dict(caudal=c), dict(caudal=fine), b)['caudal']


def steep(b, G, flesh=True):
    """how steeply what one touches goes down on the way from the stalk out onto the tail, at the worst, along the rays of the fin's middle half: height over way."""
    G = G[len(G) // 4:-(len(G) // 4)]; w = np.linspace(0, 1, 241); x, y, z = (np.stack([np.interp(w, np.linspace(0, 1, G.shape[1]), r) for r in G[..., i]]) for i in range(3)); body = np.where(x < b.XEND, b.skin_z(np.minimum(x, b.XEND), y), 0.0)
    h = np.maximum(body, z) if flesh else body; return float((-np.diff(h, axis=1) / np.hypot(np.diff(x, axis=1), np.diff(y, axis=1))).max())


def test_no_edge_where_the_stalk_ends():
    b, c, fine, f = stalk(); V, k = f['V'][:f['one']], f['rows']; assert np.isfinite(f['V']).all() and np.isfinite(f['N']).all() and np.abs(np.asarray(f['S'].sum(1)).ravel() - 1).max() < 1e-9
    G = V.reshape(-1, k, 3); now, was = steep(b, G), steep(b, G, False); assert now < 0.4 and was > 1.5, (now, was)      # planted: no foot, the stalk stops with an edge over the fin
    q = G[len(fin_foot.SHUT):-len(fin_foot.SHUT)]; on = q[:, 3:, 0] < b.XEND; assert (q[:, 3:, 2] - b.skin_z(q[:, 3:, 0], q[:, 3:, 1]))[on].min() > 0      # ... and nothing of the stalk comes through it
    assert np.abs(q[:, -1, 2]).max() < 0.0012 and np.abs(G[[0, -1]] - f['V'][f['one']:].reshape(-1, k, 3)[[0, -1]]).max() < 1.5e-3      # it ends on the web and the rays, and its two sides meet in the outline
    a = np.array(f['F1']); n = np.cross(V[a[:, 2]] - V[a[:, 0]], V[a[:, 3]] - V[a[:, 1]]); assert ((n * f['N'][a[:, 0]]).sum(1) > 0).mean() > 0.97 and (f['N'][:f['one'], 2].reshape(-1, k)[len(fin_foot.SHUT):-len(fin_foot.SHUT)] > 0.1).all()


def test_the_outline_runs_from_the_stalk_onto_the_leading_ray():
    b, c, fine, f = stalk(); G = f['V'][:f['one']].reshape(-1, f['rows'], 3)
    for e, sg in ((-1, 1), (0, -1)):
        x, y = G[e, :, 0], sg * G[e, :, 1]; t = np.arctan2(np.diff(y), np.diff(x)); assert (y[2:] >= b.half(x[2:]) - 1e-4).all() and np.abs(np.diff(t)).max() < np.radians(25), np.degrees(np.diff(t))      # one soft curve, outside the stalk's own rounding


def test_its_skin_is_the_stalks_own_and_gives_way_to_the_fins_coat():
    b, c, fine, f = stalk(); k = f['rows']; L = f['look'].reshape(-1, k, 3); P = f['place'].reshape(-1, k, 3); B = f['bare'].reshape(-1, k); m = len(L) // 2
    assert np.linalg.norm((L - P)[:, 1:4, :2], axis=-1).max() < 0.006 and L[..., 0].max() < b.XEND and np.abs(np.diff(L[m, :, 0])).max() < 1.3 * np.abs(np.diff(P[m, :, 0])).max()      # the skin next to it, never stretched
    assert B[:, 0].max() == 0 and B[:, -1].min() == 1 and (np.diff(B, axis=1) >= 0).all()
    N = f['tone'].reshape(-1, k, 3); r = fin_foot.flesh(f)[:f['one']].reshape(-1, k); web = 1 - fin_foot.WEB_LESS * f['T'][:f['one']].reshape(-1, k)
    assert (np.diff(N[m, :, 0]) > -1e-4).all() and (np.diff(L[m, :, 0]) > -1e-4).all()      # neither its tone nor its scales run back up the stalk ...
    A, w = f['again'][0].reshape(-1, k, 3)[m, :, 0], f['again'][1].reshape(-1, k)[m]; on = (w == 1) & (B[m] < 0.5); far = A[on]; assert w[0] == 0 and w[-1] == 1 and on.sum() > 2 and (np.diff(far) > 0).all() and A.max() < b.XEND      # ... past the first stretch the same skin goes on once more
    assert L[m, on, 0].max() - far[0] > 0.6 * (L[m, :, 0].max() - L[m, 0, 0]) and np.ptp(L[m, on, 0]) < 1e-3      # planted: the first reading alone stands still there, one smear; read back from there (until 26 Dec) its scales stood back to back
    assert (r[:, 0] == 1).all() and np.abs(r[:, -1] - web[:, -1]).max() < 1e-9 and web[:, -1].max() < 0.88      # flesh at the stalk, and as thin as the web where it ends on it: 0.9, as thick as in the other feet, drew a line there


def test_a_foot_is_let_into_the_skin_as_it_is_drawn():
    b, C, fines, _ = fish(); x = np.linspace(0.2, 0.99, 14); a = np.linspace(-1, 1, 15); h = b.half(x)[:, None]; y = h * np.sin(a * np.pi / 2); X = np.repeat(x[:, None], len(a), 1)      # a coarse net on the round body: its faces lie under the round
    P = np.stack([X, y, b.skin_z(X, y)], -1); n = len(a); V = np.vstack([P.reshape(-1, 3), P.reshape(-1, 3) * [1, 1, -1]]); F = [[r * n + i + o, (r + 1) * n + i + o, (r + 1) * n + i + 1 + o, r * n + i + 1 + o] for o in (0, len(x) * n) for r in range(len(x) - 1) for i in range(n - 1)]
    def air(skin):      # how far the lower edge of the feet stands over the drawn skin, at the worst
        out = -1.0
        for k, f in fin_foot.build(C['fins'], fines, b, skin).items():
            i = np.arange(0, f['one'], len(fin_foot.Q))[8:-8]; out = max(out, float((-fin_foot.seat((V, F), f['V'][i], f['N'][i], reach=0.02)).max()))
        return out
    assert air((V, F)) < 0 and air(None) > 0.0005, (air((V, F)), air(None))      # planted: laid on the form, it begins in the air


def test_a_foot_comes_out_of_the_skin_and_never_lies_in_it():
    """its lower part runs out along the flank: it goes under the drawn skin there, and comes out once, at an angle. Two sheets in one another showed in patches (24 Dec: a light line under the
    back fins, a crumpled bit at the trevally's side fin)."""
    b, C, fines, _ = fish(); x = np.linspace(0.2, 0.99, 14); a = np.linspace(-1, 1, 15); h = b.half(x)[:, None]; y = h * np.sin(a * np.pi / 2); X = np.repeat(x[:, None], len(a), 1)
    P = np.stack([X, y, b.skin_z(X, y)], -1); n = len(a); V = np.vstack([P.reshape(-1, 3), P.reshape(-1, 3) * [1, 1, -1]]); F = [[r * n + i + o, (r + 1) * n + i + o, (r + 1) * n + i + 1 + o, r * n + i + 1 + o] for o in (0, len(x) * n) for r in range(len(x) - 1) for i in range(n - 1)]
    def lies():      # share of the feet's lower half that lies in the skin, a hair over or under it
        out = 0
        for f in fin_foot.build(C['fins'], fines, b, (V, F)).values():
            up = f['rise'] < 0.5; P = f['V'][:f['one']][up]; h = -fin_foot.seat((V, F), P, fin_foot.unit(grad(b.sd_body, P)), fin_foot.TUCK_DEEP); out = max(out, float((np.abs(h) < 1.5 * fin_foot.LIFT).mean()))
        return out
    now, was = lies(), fin_foot.tuck; fin_foot.tuck = lambda foot, skin, sd: foot
    try: old = lies()      # planted: laid out along the flank
    finally: fin_foot.tuck = was
    assert now < 0.2 and old > 0.5, (now, old)


def test_no_ray_comes_out_through_the_foot_of_its_fin():
    """inside the flesh a ray thins toward its root: at full thickness each one's foot came out on the line where the flesh leaves the back, a dark speck at every ray."""
    b, C, fines, _ = fish(); was = {k: np.array(f['V']) for k, f in fines.items()}; stood = []; fin_foot.sheathe(fines)
    for k, f in fines.items():
        n = f['cols'] * f['rows']; T = np.asarray(f['T'])[n:]
        if not len(T): continue      # (a fin of soft rays has no rods: near_fins.SOFT_RODS)
        c = np.clip(np.round(np.asarray(f['UV'])[n:, 0] * (f['cols'] - 1)).astype(int), 0, f['cols'] - 1); e = f['stand']['edge'][c]; z, o = np.abs(f['V'][n:, 2]), np.abs(was[k][n:, 2]); low, high = T < 0.35 * e, T > 1.3 * e
        assert np.allclose(f['V'][:n], was[k][:n]) and np.allclose(f['V'][n:][high], was[k][n:][high]) and np.allclose(f['V'][n:, :2], was[k][n:, :2])      # the web and the open rays are left alone
        assert z[low].max() < min(0.35 * o[low].max(), 0.5 * fin_foot.LIFT), (k, z[low].max(), o[low].max()); stood.append(o[low].max())
    assert max(stood) > 1.5 * fin_foot.LIFT, stood      # planted: the spines as they were stood out of the skin, 3 x LIFT (soft rays have no rod: near_fins.SOFT_RODS)


def test_the_tails_foot_covers_the_end_of_the_stalk():
    """it runs a hair over the stalk to its very end: tucked under the skin there, as the other feet are, it left the stalk's blunt end bare, a dark step in the middle of the tail."""
    b, c, fine, _ = stalk(); x = np.linspace(0.85, 0.9795, 40); a = np.sin(np.linspace(-1, 1, 21) * np.pi / 2); y = b.half(x)[:, None] * a; X = np.repeat(x[:, None], len(a), 1); P = np.stack([X, y, b.skin_z(X, y)], -1).reshape(-1, 3); n = len(a)
    skin = (np.vstack([P, P * [1, 1, -1]]), [[r * n + i + o, (r + 1) * n + i + o, (r + 1) * n + i + 1 + o, r * n + i + 1 + o] for o in (0, len(P)) for r in range(len(x) - 1) for i in range(n - 1)])
    def bare(f):      # how far the drawn stalk comes out of the foot, at the worst, past the foot's first rows
        V = f['V'][:f['one']]; far = (f['rise'][:f['one']] > 0.2) & (f['rise'][:f['one']] < 0.7); h = -fin_foot.seat(skin, V[far], np.tile([0.0, 0, 1], (far.sum(), 1)), 0.03); return float(-h[h != 0].min())
    now = fin_foot.build_tail(dict(caudal=c), dict(caudal=fine), b, skin)['caudal']; low = bare(fin_foot.tuck(dict(now), skin, b.sd_flank)); assert bare(now) < -0.0007 and low > -0.0002, (bare(now), low)      # planted: tucked, nothing is left to spare


def test_between_two_rays_the_flesh_ends_on_the_web():
    b, C, fines, _ = fish()
    def kerb():
        out = 0
        for k, f in fin_foot.build(C['fins'], fines, b).items():
            G = f['V'][:f['one']].reshape(-1, len(fin_foot.Q), 3); q = fines[k]['stand']['q']; nc = fines[k]['cols']; e = [i for i in range(len(G) - nc + 1) if np.allclose(G[i:i + nc, 0, 0], np.sort(G[i:i + nc, 0, 0]))][0]; c = np.arange(len(G)); c = c[(np.abs(((c - (len(fin_foot.ENDS) if k != 'dorsal2' else 0)) / q) % 1 - 0.5) < 0.1)][2:-2]; out = max(out, float(G[c, -2, 2].max()))
        return out
    now, was = kerb(), fin_foot.THIN; fin_foot.THIN = 3.0
    try: old = kerb()      # planted: it stands off the web there, a small shelf
    finally: fin_foot.THIN = was
    assert now < 0.0001 and old > 0.0006, (now, old)


def test_what_stands_on_the_stalk_does_not_round_off_with_its_end():
    """a back fin that comes down to the stalk (angelfish) stands on the line the tail's foot carries on, not on the stalk's rounded end: its foot ran down round that end and up into the tail."""
    import os
    from creature_maker import record
    from creature_maker.form import Form
    fo = Form(record.adapt(os.path.join(os.path.dirname(__file__), '..', 'records', 'beryx_splendens.json'), {})); x = np.linspace(fo.XEND - 0.05, fo.XEND - 0.002, 40); steep_ = lambda y: np.abs(np.diff(y)).max() / (x[1] - x[0])
    assert steep_(fin_foot.line(fo, True)(x)) < 0.6 < 1.5 < steep_(fo.TOP(x)) and np.allclose(fin_foot.line(fo, True)(x - 0.1), fo.TOP(x - 0.1))      # (planted: the stalk's own outline)


def test_a_low_back_fin_never_sinks_into_the_back():
    """the trace of a long low fin lies under the trace of the back for a stretch: its edge still stands off the skin there, comes down at both ends, and is left alone where it is high."""
    from creature_maker import fins
    back = lambda x: 0.2 - 0.3 * (np.asarray(x) - 0.5) ** 2; x = np.linspace(0.5, 0.95, 60); h = 0.06 * np.exp(-((x - 0.56) / 0.05) ** 2) + 0.03 * np.exp(-((x - 0.88) / 0.04) ** 2) - 0.003; h[0] = h[-1] = 0.0
    E = np.c_[x, back(x) + h]; new = fins.fringe(E, back, 1.0); off = new[:, 1] - back(x); mid = slice(8, -8); assert off[mid].min() > 0.95 * fins.FRINGE > 0 > h[mid].min()      # planted: the trace as it was read
    assert np.allclose(new[[0, -1]], E[[0, -1]]) and np.allclose(new[h > fins.FRINGE], E[h > fins.FRINGE]) and np.allclose(fins.fringe(E * [1, -1], lambda x: -back(x), -1.0)[:, 1], -new[:, 1])


def test_up_close_the_stalk_wears_its_own_coat(tmp_path):
    """the tail's colour runs forward into the stalk where a fin is one card on the skin (maps.join_coat); the close level has a foot of the stalk's own skin there and wears the coat
    without that run (maps.OWN_COAT): on the trevally the tail's blue stood on the stalk as a corner. Everywhere else the two coats are one."""
    import json, os
    from PIL import Image
    from creature_maker import maps
    from creature_maker.build import build
    raw = json.load(open(os.path.join(os.path.dirname(__file__), '..', 'records', 'beryx_splendens.json'))); p = str(tmp_path / 'r.json'); json.dump(raw, open(p, 'w')); out = str(tmp_path / 'o')
    build(p, out, res=256, dense_form=False, log=lambda *a: None, ao='nemo'); rd = lambda n: np.asarray(Image.open(os.path.join(out, n)).convert('RGB')).astype(float)
    C = json.load(open(os.path.join(out, 'cage.json'))); V = np.load(os.path.join(out, 'cage.npz'))['V']; own, tinted = rd(maps.OWN_COAT[0]), rd('body_base.png'); n = own.shape[0]
    Q = [(V[q].mean(0), np.mean(u, 0)) for q, u, t in zip(C['faces'], C['uv'], C['ftag']) if t == 'body']; X = np.array([q[0] for q in Q]); uv = np.array([q[1] for q in Q]); at = lambda im: im[(n - 1 - uv[:, 1] * n).astype(int).clip(0, n - 1), (uv[:, 0] * n).astype(int).clip(0, n - 1)]
    d = np.abs(at(own) - at(tinted)).max(1); end = X[:, 0] > X[:, 0].max() - 0.03; mid = (X[:, 0] > 0.55) & (X[:, 0] < 0.7)
    assert d[end].max() > 12 and d[mid].max() < 2, (d[end].max(), d[mid].max())      # planted: the coat the far levels wear


def test_its_light_runs_onto_the_web_and_its_edge_is_no_line():
    """both blind judges saw an upright seam across the clownfish's and the wrasse's tails (25 Dec): the flesh kept its own facing to its very edge, and that edge was one even line."""
    b, c, fine, f = stalk(); k, one = f['rows'], f['one']; sheet = np.tile([0.0, 0.6, 0.8], (len(fine['V']), 1)); N = fin_foot.facing(f, sheet); assert N.shape == f['N'].shape
    for q, s in ((slice(0, one), 1), (slice(one, None), -1)):      # both sides, each its own way out
        n, own = N[q].reshape(-1, k, 3), f['N'][q].reshape(-1, k, 3); e = len(fin_foot.SHUT); assert np.abs(n[:, 0] - own[:, 0]).max() < 1e-9 and np.abs(n[e:-e, -1] - s * sheet[0]).max() < 1e-6
    bare = fin_foot.facing({a: v for a, v in f.items() if a != 'top'}, sheet); assert np.abs(bare[:one].reshape(-1, k, 3)[10:-10, -1] - sheet[0]).max() > 0.05      # planted: a foot that does not know what it lies on
    over = (f['edge'] - gauss(fine)) ; rag = over / over.mean(); assert 0.08 < np.abs(rag - 1).max() < 0.45, np.abs(rag - 1).max()


def gauss(fine):
    from scipy.ndimage import gaussian_filter1d
    q = (fine['cols'] - 1) / 16; return gaussian_filter1d(np.asarray(fine['leave'], float), 0.5 * q, mode='nearest')
