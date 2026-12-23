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
