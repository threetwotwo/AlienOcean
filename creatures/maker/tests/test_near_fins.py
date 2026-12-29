"""close-up fins (fins.margin, fins.spiny_edge, cage/near_fins.py), with planted faults."""
import numpy as np
import pytest
from creature_maker import fins
from creature_maker.cage import near_fins as N


def card(nr=9, M=17, R=6, spines=0):
    u, t = np.meshgrid(np.linspace(0, 1, M), np.linspace(0, 1, R)); V = np.stack([u * 0.4, 0.15 * t * (1 - 0.4 * u), 0 * u], -1).reshape(-1, 3)
    F = [[r * M + i, r * M + i + 1, (r + 1) * M + i + 1, (r + 1) * M + i] for r in range(R - 1) for i in range(M - 1)]
    return dict(V=V, F=F, UV=np.stack([u, t], -1).reshape(-1, 2), T=t.ravel(), rays=nr, median=dict(cols=M, rows=R, spines=spines))


def test_web_hangs_between_rods_and_the_weights_follow_the_card():
    f = card(); a = N.refine(f, 'anal'); assert 0.003 < N.slack(a, 9) < 0.012 and 0.035 < N.slack(N.refine(card(spines=9), 'dorsal1'), 9) < 0.08      # (a thin skin with a little give: at 0.11 every gap stood as a pillow, a quilt beside a living fin, 24 Dec; at 0.045 still folds, between soft rays, 25 Dec; at 0.018 a clownfish's side fin was still pleated, 26 Dec)
    assert N.slack(N.refine(f, 'anal', flat=True), 9) < 0.001                     # planted: a flat sheet
    assert abs(a['S'].sum(1) - 1).max() < 1e-9 and np.abs(a['S'] @ f['V'] - a['V']).max() < 0.5 * 0.4 / 8      # each point within half a gap of where the card's own points put it
    a = N.refine(card(spines=9), 'dorsal1'); n = a['cols'] * a['rows']; assert len(a['V']) > n and len(a['F']) and max(max(q) for q in a['F']) < len(a['V'])      # sheet and rods


def test_a_spines_point_stands_clear_and_a_soft_ray_forks_twice():
    f = card(spines=9); st = fins.ray_strands(dict(f, lens=np.ones(17)), 9, 9, near=True); assert len(st) == 9 and all(s['a'][-1] < 0.25 * s['a'][0] for s in st)
    fine = N.refine(card(), 'anal'); nc = fine['cols']; G = fine['V'][:nc * fine['rows']]; fd = dict(V=G, T=fine['T'][:len(G)], lens=np.ones(nc))
    assert len(fins.ray_strands(fd, 9, 0, near=True)) == 2 + 7 * 7 and len(fins.ray_strands(fd, 9, 0)) == 2 + 7 * 3      # stem, 2 branches, 4 twigs; the far fish's fork once


def test_web_drops_behind_each_spine_to_the_front_of_the_next():
    ph = np.linspace(2, 3, 101)[:-1]; e = fins.spiny_edge(ph, 0.3); assert e[1] > 0.93 and e[85] < 0.74 and np.all(np.diff(e[10:88]) <= 1e-9) and fins.spiny_edge(np.array([3.0]), 0.3)[0] > 0.96


def test_the_last_web_runs_on_into_the_soft_part():
    """a back fin's spiny part that goes over into a soft one: its last web hangs a little between spine and ray; cut like the others it ends in a step there."""
    ph = np.linspace(5, 7, 201)[:-1]; e, was = fins.spiny_edge(ph, 0.3, 6), fins.spiny_edge(ph, 0.3); last = ph >= 6
    assert np.allclose(e[~last], was[~last]) and e[last].min() > 0.88 and e[-1] > 0.98 and was[last][:-6].min() < 0.72      # planted: the saw's edge to the end


def test_margin_rests_on_the_spines_tips():
    x = np.linspace(0, 0.5, 201); tip = 0.1 + 0.05 * np.sin(np.pi * x / 0.5); saw = tip - 0.03 * np.abs(np.sin(np.pi * x / 0.05)) * (x > 0.02) * (x < 0.48)
    m = fins.margin(np.c_[x, saw], lambda q: 0 * q, 1, (0, 0.5), 11, 11); d = np.abs(np.interp(x, m[:, 0], m[:, 1]) - np.maximum(tip - 0.0, saw))[30:-30]; assert d.max() < 0.012
    soft = fins.margin(np.c_[x, saw], lambda q: 0 * q, 1, (0, 0.5), 11, 0); assert np.abs(np.interp(x, soft[:, 0], soft[:, 1]) - tip)[30:-30].max() > 0.012      # planted: read as a soft fin it sags into the webs


def test_a_round_lobe_keeps_what_leans_over_its_last_ray():
    # (24 Dec: the clownfish's anal fin, round behind on living fish, ended in a straight cut)
    a = np.linspace(np.pi, -0.7, 60); E = np.c_[0.1 + 0.1 * np.cos(a), 0.05 + 0.06 * np.sin(a)]; E = np.r_[[[0.0, 0.0]], E, [[0.19, 0.0]]]; skin = lambda q: 0 * np.asarray(q)
    m = fins.margin(E, skin, 1, (0, 0.19), 12, 2); assert m[:, 0].max() > 0.196 and abs(m[-1, 0] - 0.19) < 1e-6
    hook = np.r_[np.c_[np.linspace(0, 0.194, 50), 0.05 * np.sin(np.linspace(0, np.pi * 0.97, 50))], [[0.19, 0.001]]]; assert fins.margin(hook, skin, 1, (0, 0.19), 12, 2)[:, 0].max() < 0.1905      # a hook low at its foot, where the next fin begins, still goes
    tail = np.c_[0.2 * np.sin(np.linspace(0, np.pi, 40)), np.linspace(-.1, .1, 40)]; assert fins.margin(tail, None, 1, (0, 0), 17).shape == tail.shape      # a tail stands on no skin line


def test_only_a_spiny_fin_has_the_saws_edge():
    # (24 Dec: a web a fifth of the ray deep was cut out beside the two bound spines of a clownfish's anal fin: a slit at the lobe's tip)
    assert fins.spiny(10, 10) and fins.spiny(11, 13) and not fins.spiny(2, 14) and not fins.spiny(3, 11) and not fins.spiny(2, 2)
    assert not fins.spiny(13, 37) and fins.spiny(13, 37, True) and not fins.spiny(2, 14, True)      # one fin, its spines free in front of a longer soft part (threadfin butterflyfish, 26 Dec): only where the record says so



def test_a_pad_wears_the_colour_most_of_its_skin_has():
    """near_fins.ground: green skin with red lines over a good third of it lends a side fin's root its green; the median of the two was an olive brown (moon wrasse, 26 Dec)."""
    x, y = np.meshgrid(np.linspace(0, 1, 160), np.linspace(0, 1, 160)); P = np.stack([x, y, 0 * x], -1).reshape(-1, 3); red = (np.sin(2 * np.pi * x * 22) > 0.35).ravel(); assert 0.35 < red.mean() < 0.42
    C = np.where(red[:, None], [208.0, 66, 74], [88.0, 158, 92]) + np.random.default_rng(1).normal(0, 6, (len(P), 3)); g = N.ground(P, C, P[::97], 0.2)
    assert np.abs(np.median(g, 0) - [88, 158, 92]).max() < 8 and np.abs(C.mean(0) - [88, 158, 92]).max() > 30      # planted: the mean of both

def side_card(nr=9, R=9):
    """a side fin's card: a fan of rays whose web lies drawn in toward the body from its base on (fins.PLEAT), its root on z = 0."""
    M = 2 * nr - 1; f = card(nr, M, R); V = f['V'].copy(); col = np.tile(np.arange(M), R); V[:, 2] = 0.3 * V[:, 1] - 0.003 * (col % 2) * np.clip(f['T'] / 0.1, 0, 1); f = dict(f, V=V, fan=dict(cols=M, rows=R)); f.pop('median'); return f


def test_a_pad_on_a_small_dark_spot_wears_the_flank():
    """a bluefin trevally has a dark spot where its side fin leaves the flank: the pad's corner over it came out black on a silver flank (28 Dec)."""
    reach = 0.03; P = np.stack(np.meshgrid(np.linspace(-0.08, 0.08, 161), np.linspace(-0.08, 0.08, 161)), -1).reshape(-1, 2); P = np.c_[P, np.zeros(len(P))]
    r = np.linalg.norm(P, axis=1); C = np.where((r < 0.019)[:, None], [40.0, 48, 60], [150.0, 176, 196]); pad = P[r < 0.012]
    assert N.ground(P, C, pad, N.LOBE_GROUND * reach).max(1).min() > 150 and N.ground(P, C, pad, 0.8 * reach).max(1).min() < 100
    bar = np.where((P[:, 0] < 0)[:, None], [40.0, 48, 60], [150.0, 176, 196]); g = N.ground(P, bar, P[(np.abs(P[:, 1]) < 0.01) & (np.abs(P[:, 0]) > 0.02) & (np.abs(P[:, 0]) < 0.03)], N.LOBE_GROUND * reach); assert g.max(1).min() < 80 and g.max(1).max() > 180      # (a broad bar stays a bar)


def test_a_side_fins_edge_runs_over_its_ray_tips_in_one_curve():
    """the card's web ends in a notch, one point between two ray tips; the fine sheet drew that as a saw blade (moon wrasse and clownfish, 26 Dec)."""
    f = side_card(); V = f['V'].copy(); M = f['fan']['cols']; V[-M:][1::2, 1] -= 0.12 * 0.05; f = dict(f, V=V)
    def notch(d): nc = d['cols']; q = (nc - 1) // 8; e = d['V'][nc * (d['rows'] - 1):nc * d['rows'], :2]; a, b, m = e[:-1:q], e[q::q], e[q // 2::q]; return np.median(np.linalg.norm(m - 0.5 * (a + b), axis=1) / np.linalg.norm(b - a, axis=1))
    assert notch(N.refine(f, 'pectoral_L')) < 0.07 < 0.12 < notch(N.refine(dict(f, fan=None), 'pectoral_L'))      # planted: the card's own notch


def comb(fine, h):
    """how ragged the line is where a skin at height h over the root cuts the web: the farthest the cut strays from a straight line, share of the gap between rays."""
    nc, nr = fine['cols'], fine['rows']; P = np.asarray(fine['V'])[:nc * nr].reshape(nr, nc, 3); cut = np.array([np.interp(h, P[:, i, 2], P[:, i, 1]) for i in range(nc)])[8:-8]
    x = np.arange(len(cut)); return np.abs(cut - np.polyval(np.polyfit(x, cut, 2), x)).max() / 0.05


def test_a_side_fin_comes_out_of_the_flesh_in_one_line(monkeypatch):
    monkeypatch.setattr(N, 'SOFT_FLAT', 1.0)      # (webs as slack as a spiny fin's show it best)
    f = side_card(); fine = N.refine(f, 'pectoral_L'); assert comb(fine, 0.004) < 0.06, comb(fine, 0.004)
    assert comb(N.refine(f, 'caudal'), 0.004) < 0.06      # the tail's too, out of its stalk
    old = N.refine(f, 'anal'); assert comb(old, 0.004) > 2 * comb(fine, 0.004), comb(old, 0.004)      # planted: the web pleated at its very root, the teeth of a comb
    st = fins.ray_strands(dict(f, lens=np.ones(17)), 9, near=True, foot=True); bare = fins.ray_strands(dict(f, lens=np.ones(17)), 9, near=True)
    assert all(s['h'][0] < 0.05 * s['h'].max() for s in st if s['tv'][0] == 0) and all(s['h'][0] > 0.9 * s['h'].max() for s in bare if s['tv'][0] == 0)      # the heads lie under the skin; planted: they stand on it


def test_no_rod_is_seen_from_inside_or_edge_on_to_the_web():
    fine = N.refine(card(), 'anal'); nc = fine['cols']; G = fine['V'][:nc * fine['rows']]; st = fins.ray_strands(dict(V=G, T=fine['T'][:len(G)], lens=np.ones(nc)), 9, near=True)
    stem = [s for s in st if s['tv'][0] == 0 and s['tv'][-1] < 0.99]; twig = [s for s in st if s['tv'][0] > 0]; assert len(stem) == 7 and all(s['a'][-1] == 0 for s in stem) and all(s['a'][0] == 0 for s in twig)
    for s in st: s['keep'] = list(range(len(s['P'])))
    def foot(**kw):      # how far apart the facings of the two faces that meet at a corner in the web's plane lie: over 90 deg they have none to share
        t = fins.tube_mesh(st[:1], **kw); V, F = np.asarray(t['V']), np.asarray(t['F']); m = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 3]] - V[F[:, 0]]); ok = np.linalg.norm(m, axis=1) > 1e-15; m = m / np.maximum(np.linalg.norm(m, axis=1, keepdims=True), 1e-15)
        n = st[0]['n'][1]; return min((m[a] @ n) * (m[b] @ n) for i in range(len(V)) for a in np.flatnonzero((F == i).any(1) & ok) for b in np.flatnonzero((F == i).any(1) & ok) if abs((V[i] - st[0]['P'][min(i // (len(V) // len(st[0]['P'])), len(st[0]['P']) - 1)]) @ n) < 0.1 * st[0]['h'][1])
    assert foot(skin=True) > 0 > foot(sides=4)      # planted: one corner for both faces of the web


def test_a_side_fins_foot_is_where_it_leaves_the_body():
    f = side_card(); h = 0.012; x, z = np.meshgrid(np.linspace(-0.1, 0.5, 61), np.linspace(-0.05, 0.3, 36)); ang = 0.09      # a flank that slopes: the fin's last rays come out of it later than its first
    SV = np.stack([x, z, h * 0.3 + ang * (x - 0.2) * 0.1], -1).reshape(-1, 3); SN = np.tile([-ang * 0.1, 0, 1.0], (len(SV), 1)); SN /= np.linalg.norm(SN, axis=1, keepdims=True)
    fine = N.refine(f, 'pectoral_L', body=(SV, SN)); nc = fine['cols']; t = np.asarray(fine['T'])[:nc * fine['rows']].reshape(-1, nc); lv = (t - np.asarray(fine['free'])[:t.size].reshape(t.shape)).max(0)
    P = np.asarray(fine['V'])[:t.size].reshape(*t.shape, 3); z_ = np.array([np.interp(lv[c], t[:, c], P[:, c, 2]) - (h * 0.3 + ang * (np.interp(lv[c], t[:, c], P[:, c, 0]) - 0.2) * 0.1) for c in range(6, nc - 6)])
    assert np.abs(z_).max() < 0.001 and lv[-8] > 1.5 * lv[8]; assert np.asarray(N.refine(f, 'pectoral_L')['free'])[:nc].max() == 0      # planted: no body, every ray's foot at the card's own root


def round_fin():
    """a round fin over a flat root: its front edge a slow rise, its outline half a disc."""
    a = np.linspace(np.pi, 0, 200); O = np.c_[0.5 + 0.5 * np.cos(a), 0.5 * np.sin(a)]; base = np.c_[np.linspace(0, 1, 15), np.zeros(15)]; return base, O


def test_a_round_fins_ray_tips_go_all_round_its_edge():
    # (24 Dec, a clownfish's anal and belly fin: the front edge up to the lowest point was read as the first ray, all other tips stood bunched behind it, and the black rim drew the rear corner only)
    base, O = round_fin(); t = np.linspace(0, 1, 9); near = lambda G: float(np.min(G[-1][:, 0]))
    for made in (lambda **k: fins.edge_grid(base, O, t, **k)[0], lambda **k: fins.fan_grid(base, O, 8, t, **k)[0], lambda **k: fins.ray_grid(base, O, t, **k)[0]):
        G = made(first=0.1); assert abs(G[-1][0] - O[20]).max() < 0.03 and not fins.folded(G).any()
        assert np.ptp(G[-1][:, 0]) > np.ptp(made()[-1][:, 0]) + 0.1
    G = fins.fan_grid(base, O, 8, t, first=0.1, last=0.9)[0]; assert abs(G[-1][-1] - O[179]).max() < 0.03
    # two spines or more grow one after the other, whether the record says where the first ends or not
    assert np.linalg.norm(fins.edge_grid(base, O, t, spines=2)[0][-1][0]) < 0.6 * np.linalg.norm(fins.edge_grid(base, O, t)[0][-1][0])


def test_a_corner_read_on_living_fish_stays_a_corner():
    # (25 Dec, a bluestripe snapper's anal and soft back fin end in a corner at their longest rays; faired as the trace's jitter it became "a rounded paddle", a blind judge)
    a, b = np.linspace(0, 1, 30)[:, None], np.linspace(0, 1, 14)[1:, None]; front, corner, end = (np.array(q) for q in ([.665, 0], [.868, .0985], [.875, 0]))
    E = np.vstack([front + a * (corner - front) + np.sin(np.pi * a) * [-.02, .035], corner + b * (end - corner) + np.sin(np.pi * b) * [.014, 0]])
    flat = lambda x: np.zeros(np.shape(x)); off = lambda P: float(np.linalg.norm(P - corner, axis=1).min())
    cut = lambda at: fins.margin(fins.between(E, at, fins.fair_edge), flat, 1, (.665, .875), 9, 3, corners=at)
    P = cut((29,)); turn = lambda P: np.degrees(np.arccos(np.clip((lambda a, b: a @ b / np.linalg.norm(a) / np.linalg.norm(b))(P[29] - P[27], P[31] - P[29]), -1, 1)))
    assert len(P) == len(E) and off(P) < 1e-6 and off(cut(())) > 0.0015 and turn(P) > turn(E) - 8 and turn(cut(())) < 0.7 * turn(E), (off(cut(())), turn(P), turn(E), turn(cut(())))


def test_pale_skin_lends_a_coloured_fin_no_paleness():
    # (24 Dec, a snapper's yellow belly fin with a white kerb at its root)
    from creature_maker.maps import pale_beside
    P = lambda s, f: float(pale_beside(np.array([s], float), np.array([f], float))[0]); assert P([88, 0, 2], [66, -8, 64]) > 0.9
    assert P([85, 0, -8], [85, -21, 57]) > 0.9 and P([20, 6, -24], [85, -21, 57]) == 0 and P([82, -12, 58], [84, -14, 77]) < 0.3      # (silver as light as the fin gives way too; a dark bar and a yellow flank do not)
    assert P([60, 5, 60], [66, -8, 64]) == 0 and P([88, 0, 2], [85, 0, 4]) == 0 and P([30, 0, 2], [66, -8, 64]) == 0      # as strong a skin, a pale fin, a dark skin: all as they were


def test_a_round_tails_outer_rays_are_short_ones():
    # (24 Dec: a clownfish's black rim stopped at the tail's two corners, a square of paint; on a living one it runs round the whole fan)
    a = np.linspace(-2.2, 2.2, 300); O = np.c_[0.6 + 0.5 * np.cos(a), 0.5 * np.sin(a)]; base = np.c_[np.zeros(15), np.linspace(-0.15, 0.15, 15)]; O = np.vstack([base[:1], O, base[-1:]]); t = np.linspace(0, 1, 9)
    G = fins.edge_grid(base, O, t, True, first=0.25, last=0.75)[0]; H = fins.edge_grid(base, O, t, True, first=0.4, last=0.6)[0]
    assert not fins.folded(G).any() and G[-1][0][0] < H[-1][0][0] - 0.05 and abs(G[-1][0][0] - G[-1][-1][0]) < 0.02


def test_only_the_first_rays_run_out_into_a_trailing_thread():
    """A moorish idol's banner: a fin whose front end is drawn out into a thread as long as the fish. Every ray stays inside the living outline (spread evenly along it they cut the corner under
    the thread, and it came out as a triangle), none crosses its neighbour, and a fin without a thread is laid out as before."""
    front = np.array([[0.5, 0.45], [0.6, 0.53], [0.75, 0.58], [1.0, 0.6], [1.3, 0.61], [1.7, 0.56]]); under = np.array([[1.3, 0.595], [1.0, 0.575], [0.85, 0.55], [0.78, 0.5], [0.79, 0.42], [0.85, 0.3], [0.95, 0.1]])
    E = np.vstack([front, under]); O = fins.resample(E, fins.EDGE_FINE); xs = np.linspace(0.5, 0.95, 25); base = np.c_[xs, 0.44 - 0.78 * (xs - 0.5) - 0.8 * np.clip(xs - 0.5, 0, 1) * (0.45 - (xs - 0.5)) * -1]
    assert fins.thread(O, base.mean(0)); assert fins.rows_of(E) == fins.THREAD_ROWS
    G, _ = fins.edge_grid(base, E, np.linspace(0, 1, fins.THREAD_ROWS + 1), spines=3)
    a, b, c, d = G[:-1, :-1], G[:-1, 1:], G[1:, 1:], G[1:, :-1]; tri = lambda p, q, r: 0.5 * ((q[..., 0] - p[..., 0]) * (r[..., 1] - p[..., 1]) - (q[..., 1] - p[..., 1]) * (r[..., 0] - p[..., 0]))
    A = tri(a, b, c) + tri(a, c, d); A = A * np.sign(A.sum()); ring = np.vstack([base[::-1], E]); x, y = ring.T; whole = 0.5 * abs(np.dot(x, np.roll(y, 1)) - np.dot(y, np.roll(x, 1)))
    assert A[A < 0].sum() > -0.004 * whole and abs(A.sum() / whole - 1) < 0.03          # it covers the living outline once: nothing turned over, nothing in the water
    far = G[-1, :, 0] > 0.95; assert 1 <= far.sum() <= 13 and far[0] and not far[13:].any() and abs(G[-1, 0, 0] - 1.7) < 0.01
    lobe = np.array([[0.5, 0.2], [0.6, 0.35], [0.7, 0.42], [0.72, 0.35], [0.75, 0.27], [0.9, 0.2]]); assert fins.thread(fins.resample(lobe, 400), np.array([0.7, 0.2])) is None and fins.rows_of(lobe) == fins.EDGE_ROWS


def test_short_rays_do_not_wave_by_the_threads_length():
    # (25 Dec, the moorish idol: the web's easy wave was a share of the fin's LONGEST ray, and behind a thread as long as the fish the short rays stood out sideways as a comb)
    f = card(nr=13, M=25, R=8); G = f['V'].reshape(8, 25, 3); long_ = 0.15 + 1.05 * np.clip(1 - np.arange(25) / 8, 0, 1); G[..., 1] = np.linspace(0, 1, 8)[:, None] * long_; f['V'] = G.reshape(-1, 3)
    V = N.refine(f, 'dorsal2')['V']; z = np.abs(V[V[:, 0] > 0.2, 2]); assert z.max() < 0.013          # (0.031 by the thread's length; the rods' own thickness and the web's slack are in it)
    assert np.abs(N.refine(card(), 'dorsal2')['V'][:, 2]).max() > 0.002          # an ordinary fin waves as before


def test_a_fins_sheet_has_one_way_out():
    # (26 Dec, the moorish idol: behind the thread the crowded short rays' columns ran back over each other, the way out flipped there and the margin's wave threw those points to the other side)
    g = np.zeros((3, 6, 3)); g[..., 0] = [0, 1, 2, 1, 0.5, 3]; g[..., 1] = np.arange(3)[:, None]
    n = np.cross(np.gradient(g, axis=1), np.gradient(g, axis=0)); assert (n[..., 2] < 0).any() and (n[..., 2] > 0).any(); one = N.one_side(n)[..., 2]; assert (one >= 0).all() or (one <= 0).all()


def test_a_sickles_edge_runs_in_one_line():
    # (27 Dec, the bluefin trevally: at a graze a column and the row it meets are one line, the way out of the sheet pointed along the fin there, and web and wave threw the ray tips up and down the margin, "torn")
    nr, R = 16, 9; M = 2 * nr - 1; u = np.linspace(0, 1, M); t = np.linspace(0, 1, R)[:, None]; tip = np.stack([1.0 - 0.8 * u, -0.30 - 0.02 * u + 0.28 * u ** 0.9, 0 * u], -1); head = np.stack([0.02 * u, -0.12 * u, 0 * u], -1)
    bow = np.stack([0 * u, 0.22 * (1 - u), 0.02 * (1 - u)], -1); V = head + t[..., None] * (tip - head) + (4 * t * (1 - t))[..., None] * bow
    f = dict(V=V.reshape(-1, 3), F=[[0, 1, M + 1, M]], UV=np.stack([np.tile(u, R), np.repeat(t.ravel(), M)], -1), T=np.repeat(t.ravel(), M), rays=nr, fan=dict(cols=M, rows=R, rays=nr))
    r, flat = (N.refine(f, 'pectoral_L', flat=k) for k in (False, True)); e, e0 = (q['V'][(q['rows'] - 1) * q['cols']:q['rows'] * q['cols']] for q in (r, flat)); step = np.abs(np.diff(e[:, 1] - e0[:, 1])).max(); assert step < 0.0015, step
    assert r['rows'] > N.ROWS and N.refine(card(), 'pectoral_L')['rows'] == N.ROWS          # bent rays take more rows, straight ones do not


def test_a_solid_black_fin_stays_black():
    from creature_maker import ao_style as A
    P = dict(A.PROFILES['nemo']); dark = np.array([0.019, 0.017, 0.017]); assert A.lum(A.fin_colour(dark, dict(P, silver=None))) > 0.1 and A.lum(A.fin_colour(dark, dict(P, silver=None), True)) < 0.03


def test_a_marks_blur_near_its_border_is_the_whole_grids():
    # (25 Dec: every mark was blurred over the whole fish at the size of a scale, minutes of each build; now only where it changes)
    from creature_maker.coat import grown as W
    r = np.random.default_rng(1); n = 60000; x, u = r.uniform(0, 1, n), r.uniform(0, 2 * np.pi, n); P = np.c_[x, 0.3 * np.sin(u), 0.08 * np.cos(u)]; v = np.clip((x - 0.5 + 0.03 * np.sin(20 * P[:, 1])) / 0.002, 0, 1)
    few = W.lowpass_borders(P, v, P.min(0), 0.002); assert few is not None; keep = W.lowpass_borders
    try: W.lowpass_borders = lambda *a, **k: None; whole = W.lowpass(P, v, 0.004)
    finally: W.lowpass_borders = keep
    assert np.abs(few - whole).max() < 1e-9 and np.abs(few - v).max() > 0.05


def test_a_finishers_stroke_pulls_a_horn_on_both_sides():
    """cage/sculpt.py: a horn before each eye, the same on both sides, nothing moved past its reach, and a stroke that would make another fish is refused"""
    from creature_maker.cage import sculpt
    a, b = np.meshgrid(np.linspace(0, np.pi, 90), np.linspace(-np.pi, np.pi, 181)[:-1]); V = np.stack([0.5 - 0.5 * np.cos(a), 0.2 * np.sin(a) * np.cos(b), 0.08 * np.sin(a) * np.sin(b)], -1).reshape(-1, 3)
    q = dict(at=[0.3, 0.12], r=0.04, pull=[-0.03, 0.01, 0.005], sharp=2); W = sculpt.press(V, [q]); d = np.linalg.norm(W - V, axis=1); m = d > 1e-9
    assert np.array_equal(sculpt.press(V, None), V) and m.any() and 0.02 < d.max() <= np.linalg.norm(q['pull']) + 1e-9
    for s in (1, -1): k = m & (s * V[:, 2] > 0); assert abs(d[k].max() - d.max()) < 1e-9 and np.linalg.norm(V[k] - sculpt.grip(V, q['at'], s), axis=1).max() < 0.04 and (s * (W - V)[k, 2]).min() >= 0
    for bad in (dict(q, pull=[0.2, 0, 0]), dict(q, lift=1), dict(q, at=[2.0, 0.0])):
        with pytest.raises(ValueError): sculpt.press(V, [bad])


def test_a_pointed_belly_fins_last_ray_runs_to_its_inner_corner():
    """a belly fin laid back: its inner edge runs on along the root's own line to a corner, and a short straight margin goes from there
    to the tip. The last ray is that inner edge, so the sheet fills the whole outline; ended past the corner, it cut the corner off and
    bent every ray toward it (snapper, 25 Dec)."""
    root = np.array([[0.36, -0.13], [0.39, -0.136]]); corner, tip = np.array([0.55, -0.156]), np.array([0.577, -0.22])
    front = root[0] + np.linspace(0, 1, 40)[:, None] * (tip - root[0]) + 0.012 * np.sin(np.linspace(0, np.pi, 40))[:, None] * np.array([-0.4, -0.9])
    outline = np.vstack([front, np.linspace(tip, corner, 20)[1:], np.linspace(corner, root[1], 40)[1:]])
    G = fins.ray_grid(fins.resample(root, fins.EDGE_RAYS), outline, fins.pair_rows(fins.PAIR_BASE))[0]
    area = lambda P: 0.5 * abs(np.dot(P[:, 0], np.roll(P[:, 1], 1)) - np.dot(P[:, 1], np.roll(P[:, 0], 1)))
    border = np.vstack([G[:, 0], G[-1, 1:], G[::-1][1:, -1]])
    length = np.linalg.norm(tip - root[0])
    assert np.linalg.norm(G[-1, -1] - corner) < 0.05 * length
    assert np.linalg.norm(G[-1, 0] - tip) < 0.02 * length
    assert area(border) > 0.97 * area(outline)


def test_a_long_low_fins_thread_grows_from_its_rear_corner():
    """25 Dec, the threadfin butterflyfish: its back fin stands a tenth as high as it is long and a soft ray at its rear corner trails. Laid out as a banner, its first five spines ran the length of the back."""
    a = np.linspace(0, np.pi, 40); base = np.c_[np.linspace(0, 0.7, 25), 0.05 * np.sin(np.linspace(0, np.pi, 25))]
    E = np.r_[[[0, 0], [0.1, 0.12], [0.3, 0.15], [0.55, 0.13], [0.8, 0.1], [0.95, 0.06], [1.1, 0.01], [0.95, 0.05], [0.8, 0.088], [0.78, 0.05]], [[0.7, 0.0]]]; t = np.linspace(0, 1, fins.rows_of(E)); O = fins.resample(E, 400); th = fins.thread(O, base.mean(0)); assert th and fins.rear_thread(base, O, th)
    G, _ = fins.edge_grid(base, E, t, spines=13); far = G[-1, :, 0] > 0.9; assert far.sum() == 3 and np.flatnonzero(far).min() >= 13      # three soft rays, no spine
    assert np.abs(G[0] - base).max() < 1e-9 and np.isfinite(G).all() and (np.diff(G[8, :, 0] - 0.3 * G[8, :, 1]) > 0).all()                     # its roots stay, and no ray crosses its neighbour
    idol = np.array([[0.5, 0.45], [0.6, 0.53], [1.0, 0.6], [1.7, 0.56], [1.0, 0.575], [0.78, 0.5], [0.79, 0.42], [0.95, 0.1]]); O = fins.resample(idol, 400); th = fins.thread(O, np.array([0.72, 0.28])); assert th and not fins.rear_thread(np.array([[0.5, 0.45], [0.95, 0.1]]), O, th)      # a banner stays a banner


def test_a_back_fin_whose_tips_hang_low_is_no_belly_fin():
    from types import SimpleNamespace as S
    from creature_maker.cage import fin_foot
    form = S(TOP=lambda x: 0.1 + 0 * np.asarray(x), BOT=lambda x: -0.1 + 0 * np.asarray(x), XEND=1.0); r = np.linspace(0, 1, 13)[:, None]; x = np.linspace(0.3, 0.7, 33)[None]
    g = np.stack([x + 0.3 * r, 0.095 + 0.12 * np.sin(np.pi * r) - 0.04 * r + 0 * x, 0 * x * r], -1); b = fin_foot.stand(g, np.repeat(r, 33, 1), 9, 0, form); assert b and b['top'] and b['H'].min() > 0


def test_a_plain_fin_hides_its_rays():
    """record skeleton.median.<fin>.rays_show: a thick plain sheet (moorish idol) hangs less between its rays and buries their ridges"""
    from creature_maker.cage import near_fins as N
    st = [dict(a=1.0, h=1.0)]; N._wide(st, 0.35, 1); assert st[0]['h'] == 0.35 * N.RAY_HIGH and st[0]['a'] == N.RAY_WIDE
    st = [dict(a=1.0, h=1.0) for _ in range(2)]; N._wide(st, 1.0, 1); assert st[1]['h'] == N.SOFT_FLAT * st[0]['h']      # a soft ray is a flat band beside a spine


def test_a_foots_ends_wear_what_lies_next_to_them_and_the_rest_is_left_alone():
    from creature_maker.cage import near_fins as N
    col = np.full((400, 1600, 3), 240.0); on = np.zeros((400, 1600), bool); on[100:120, 600:1000] = True; col[100:120, 600:603] = 40.0; col[100:120, 700:720] = 90.0
    out = N.foot_ends(col, on)
    assert (out[100:120, 600:604] == 240).all() and (out[100:120, 700:720] == 90).all() and (out[:100] == col[:100]).all()
    small = np.zeros_like(on); small[100:120, 600:606] = True; assert (N.foot_ends(col, small) == col).all()


def test_a_side_fin_lies_on_the_flank_and_never_in_it():
    # (25 Dec: the snapper's last rays ran inside its belly's round side, the very last one to its tip, and the foot of flesh stood beside the cut fin as a spur)
    class Flank:      # a round body along x, 0.2 thick
        @staticmethod
        def sd_flank(P): P = np.asarray(P, float); return np.hypot(P[..., 1], P[..., 2]) - 0.1
    u, t = np.meshgrid(np.linspace(0, 1, 17), np.linspace(0, 1, 6)); V = np.stack([0.3 * t, 0.06 - 0.07 * u - 0.06 * u * t, 0.096 - 0.02 * u + 0.02 * t * (1 - u)], -1).reshape(-1, 3); M = 17
    f = dict(V=V, F=[[r * M + i, r * M + i + 1, (r + 1) * M + i + 1, (r + 1) * M + i] for r in range(5) for i in range(16)], UV=np.stack([u, t], -1).reshape(-1, 2), T=t.ravel(), rays=9, fan=dict(cols=17, rows=6))
    n = lambda a: a['cols'] * a['rows']; off = lambda a, k: Flank.sd_flank(a['V'][:n(a)])[a['T'][:n(a)] > k]; a = N.refine(f, 'pectoral_L', form=Flank); assert off(a, 0.4).min() > 0.6 * N.LIES_OFF and off(a, 0.4).max() < 0.04
    assert off(N.refine(f, 'pectoral_L'), 0.4).min() < -0.003      # planted: the card as it comes, its last rays in the flank


def test_a_side_fins_colour_starts_at_its_root(tmp_path, monkeypatch):
    """the skin runs up a fin only as far as the fin lies in the body: a side fin lies on the flank from its root on, so its flat card's way through the round flank does not count (a trevally's yellow fin began a third of the way up, 25 Dec)"""
    from creature_maker import maps
    R = 0.1
    class Flank:
        sd_flank = staticmethod(lambda P: np.hypot(P[..., 1], P[..., 2]) - R)
        sd_full = staticmethod(lambda P, cleft=False: np.hypot(P[..., 1], P[..., 2]) - R)
    T = np.tile((np.arange(64) + 0.5) / 64, 8); c = np.repeat(np.arange(8), 64); r = np.tile(np.arange(64), 8); Q = np.stack([0.2 + 0.2 * T, -0.02 - 0.1 * T, np.full(len(T), 0.09)], -1)      # a flat card, going into the round side and out again
    monkeypatch.setattr(maps, 'fin_points', lambda f, out, FR=None: (None, None, Q, (r, c))); f = dict(UV=[[0, 0], [1, 1]]); t = maps.fin_exit({'pectoral_L': f}, 'pectoral_L', str(tmp_path), Flank, 64)[3]
    flat = maps.fin_exit({'dorsal': f}, 'dorsal', str(tmp_path), Flank, 64)[3]; assert t.max() < 0.12 and flat.min() > 0.15, (t.max(), flat.min())      # planted: the same card as another fin's


def test_a_soft_fin_is_broad_rays_with_hairlines_of_skin_between():
    ph = np.linspace(3, 9, 6 * 60 + 1); low, high = fins.hairlines(ph, np.full(len(ph), 0.25), 60.0), fins.hairlines(ph, np.full(len(ph), 0.9), 60.0); at = lambda h, x: h[int(round((x - 3) * 60))]
    assert (low > 0.5).mean() < 0.2 and (high > 0.5).mean() < 0.3      # the rays fill the fin, not the lines (planted until 25 Dec: a thin dark ray on a broad pale web)
    assert at(low, 5) < 0.02 and at(low, 5.5) > 0.95                    # a ray is clear on its crown, the line lies midway to the next
    assert at(high, 5) > 0.6 and at(high, 5.25) > 0.4                   # farther out the ray has forked, and its branches again
    thin = fins.hairlines(ph, np.full(len(ph), 0.25), 6.0); assert thin.max() < 0.6      # a line finer than a texel pales, it never grows heavy


def test_a_belly_fins_rays_run_straight_from_a_short_root():
    e = np.array([[.436, -.29], [.431, -.37], [.45, -.48], [.5, -.55], [.58, -.577], [.66, -.55], [.7, -.48], [.69, -.43], [.65, -.37], [.582, -.313]]); base = fins.resample(np.array([[.436, -.29], [.502, -.306], [.582, -.313]]), 25)
    t = fins.pair_rows(0.12); G, _ = fins.ray_grid(base, fins.resample(e, 200), t, None, 0.262, 0.802); W, s = fins.insertion(G, t); assert 0.4 < s < 0.8 and np.allclose(W[-1], G[-1]) and np.allclose(W[:, 0], G[:, 0])      # tips and the leading ray stay as traced
    def bend(P): d = np.diff(P, axis=0); a = np.unwrap(np.arctan2(d[:, 1], d[:, 0])); return np.degrees(np.abs(np.diff(a))).max()
    assert bend(W[:, -1]) < 20      # planted until 25 Dec: 26 deg in one step, the rear ray shot out sideways a third of the way up, a shoulder behind a short stalk


def test_a_fin_hangs_in_the_shade_of_its_fish():
    """a pale belly fin lit as if nothing hung above it shone brighter than the belly: a scrap of paper (26 Dec)"""
    from creature_maker.cage.near_fins import body_shade
    slab = lambda o, d: (d[:, 1] > 0) & (np.abs(o[:, 0] - o[:, 1] / np.where(d[:, 1] == 0, 1, d[:, 1]) * d[:, 0]) < .3) & (np.abs(o[:, 2] - o[:, 1] / np.where(d[:, 1] == 0, 1, d[:, 1]) * d[:, 2]) < .1)      # a belly: 0.6 long, 0.2 wide, at y 0
    V = np.array([[0, -.01, 0], [0, -.08, 0], [0, -.4, 0]]); N = np.tile([0, 0, 1.], (3, 1)); s = body_shade(V, N, slab); assert .4 < s[0] < .7 and s[0] < s[1] < s[2] <= 1 and s[2] > .9          # darkest at the root, open far below
    assert np.allclose(body_shade(V, N, lambda o, d: np.zeros(len(o), bool)), 1) and body_shade(V, N, slab, rho=.8)[0] > s[0] + .05          # nothing in the way: all of it; a white belly gives more back
    flank = lambda o, d: d[:, 2] < -.02; q = body_shade(np.zeros((1, 3)), N[:1], flank)[0]; assert .55 < q < .75          # a side fin before a flank keeps its outer half of the sky, and the flank's own light
    deep = lambda o, d: slab(o, d) | (o[:, 1] > 0); w = body_shade(np.vstack([[[0, .02, 0]], V]), np.tile([0, 0, 1.], (4, 1)), deep); assert np.isclose(w[0], w[1]) and np.allclose(w[1:], s)          # a root sunk in the flesh wears what the fin has where it comes out: no dark ring


def test_a_fins_foot_of_flesh_is_lit_as_the_skin_it_comes_out_of():
    """a tail's root runs on inside the stalk, and the light asked for in there was the stalk's inside: the root of a snapper's tail was a dark block with a hard corner (26 Dec)."""
    from creature_maker.cage.near_fins import shade_map
    x, y = np.meshgrid(np.linspace(0, 1, 9), np.linspace(-.2, .2, 5)); f = lambda n, m: [[r * m + i, r * m + i + 1, (r + 1) * m + i + 1, (r + 1) * m + i] for r in range(n - 1) for i in range(m - 1)]; F = f(5, 9); uv = np.stack([(y + .2) / .4, x], -1).reshape(-1, 2)
    fin = dict(V=np.stack([x, y, 0 * x], -1).reshape(-1, 3), F=F, UV=uv); half = lambda o, d: np.where(o[:, 0] < .3, np.abs(o[:, 2]) < .1, (d[:, 0] < 0) & (np.abs(o[:, 2] + (.3 - o[:, 0]) / np.where(d[:, 0] == 0, -1, d[:, 0]) * d[:, 2]) < .1))      # a stalk 0.2 thick that ends at x = 0.3
    z = np.where(x < .3, .12, np.clip(.12 - .3 * (x - .3), .001, 1)); foot = dict(V=np.stack([.5 * x, y, z], -1).reshape(-1, 3), N=np.tile([0, 0, 1.], (45, 1)), F1=F, UV=uv * [1, .5], one=45, rise=x.ravel()); orm = np.full((64, 64, 3), 255.0)
    red = lambda feet: shade_map(dict(caudal=fin), orm, half, feet=feet)[::-1, 32, 0]; was, now = red(None), red(dict(caudal=foot)); assert was[2:16].max() < 225 and now[2:16].min() > 240, (was, now)      # planted: without its foot the root is dark
    assert np.abs(now[34:] - was[34:]).max() < 1 and np.abs(np.diff(now)).max() < 40, np.diff(now)      # past the foot the sheet's own light, and no edge between the two


def test_a_foot_wears_the_paint_of_the_place_it_stands_at():
    # (26 Dec, a threadfin butterflyfish: its back fin's foot showed what is painted on the sheet inside the body, at the same place of the map, and every slanting stripe made a zigzag there)
    nc, rows, n = 41, 21, 256; x, y = np.meshgrid(np.linspace(0, 0.4, nc), np.linspace(0, 0.2, rows)); V = np.stack([x, y, 0 * x], -1).reshape(-1, 3); UV = np.stack([x / 0.4, y / 0.2], -1).reshape(-1, 2) * 0.9 + 0.05
    F = [[r * nc + i, r * nc + i + 1, (r + 1) * nc + i + 1, (r + 1) * nc + i] for r in range(rows - 1) for i in range(nc - 1)]; ink = np.zeros((n, n, 3)); ink[..., 0] = np.linspace(0, 200, n)[None]      # (its red says how far along the fin)
    P = np.array([[0.1, 0.05, 0.02], [0.3, 0.1, 0.02], [0.2, 0.5, 0.0]]); base = np.full((3, 3), 7.0); c = N.painted_where_it_stands(dict(V=V, F=F, UV=UV, cols=nc, rows=rows), P, ink, base)
    assert np.allclose(c[:2, 0], (P[:2, 0] / 0.4 * 0.9 + 0.05) * 200, atol=2) and (c[2] == 7).all()          # its own place's, whatever height it has off the sheet; far from it a point keeps what it had


def test_soft_rays_are_drawn_and_only_a_spine_stands_on_its_sheet(monkeypatch):
    # (a ridge a hair high, a millionth of a body length off the web: a triggerfish's tail close from the side showed white slivers, 27 Dec; a squirrelfish's clear side fin contour lines and a clownfish's
    # dense one flat darker flakes, 28 Dec: the picture took now the ridge, now the web)
    sheet = lambda d: d['cols'] * d['rows']; f = dict(pectoral_L=side_card(), pelvic_R=side_card(), anal=card(spines=3), caudal=side_card()); now = N.build(dict(fins=f))
    assert all(len(d['V']) == d['S'].shape[0] == len(d['UV']) == len(d['T']) and max(map(max, d['F'])) < len(d['V']) for d in now.values())
    assert all(len(now[k]['V']) == sheet(now[k]) for k in ('pectoral_L', 'pelvic_R', 'caudal')) and sheet(now['anal']) < len(now['anal']['V'])
    monkeypatch.setattr(N, 'SOFT_RODS', True); was = N.build(dict(fins=f)); assert all(len(was[k]['V']) > len(now[k]['V']) for k in f)      # planted: the ridges it had
    k = sheet(now['anal']); a, b = now['anal']['V'], was['anal']['V']; assert np.array_equal(a, b[:len(a)]) and len(a) > k      # its spines as they were, number for number
