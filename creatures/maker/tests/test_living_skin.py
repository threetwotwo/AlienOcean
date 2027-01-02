"""the living skin (creature_maker/coat/skin.py): no patch of a coat is one flat colour, and none of what makes it alive is noise."""
import os
import pytest
import numpy as np
from creature_maker import ao_style
from creature_maker.coat import skin

K = ao_style.PROFILES['nemo']['skin']


def flank(rgb, n=120):
    """a flat patch of one colour on a barrel one body length long -> (points, section height, colours, grid shape)"""
    x, t = np.meshgrid(np.linspace(0.2, 0.9, 3 * n), np.linspace(-1.4, 1.4, n)); P = np.stack([x.ravel(), 0.15 * np.sin(t).ravel(), 0.08 * np.cos(t).ravel()], -1)
    return P, np.sin(t).ravel(), np.tile(np.asarray(rgb, float), (len(P), 1)), x.shape


def alive(rgb, K=K):
    """(back-to-belly step in L*, spread of hue in degrees, steepest step between neighbours in dE) of a flat patch after the skin step"""
    P, hs, col, shp = flank(rgb); L = skin.to_lab(skin.living(col, P, hs, K)); G = L.reshape(shp + (3,))
    h = np.degrees(np.unwrap(np.arctan2(L[:, 2], L[:, 1]))); step = max(np.linalg.norm(np.diff(G, axis=a), axis=-1).max() for a in (0, 1))
    return L[hs < -0.6, 0].mean() - L[hs > 0.6, 0].mean(), np.percentile(h, 95) - np.percentile(h, 5), step


GOLD, BLUE = (0.72, 0.38, 0.03), (0.03, 0.22, 0.6)


def test_one_pigment_is_deeper_on_the_back_and_drifts_in_hue():
    for c in (GOLD, BLUE):
        dl, dh, step = alive(c); assert dl > 5 and dh > 5 and step < 1.5, (c, dl, dh, step)      # (smooth: under what the eye tells apart from texel to texel)
    flat = dict(K, back=0.0, drift=0.0, chroma=0.0, hue=0.0)      # planted: the coat as it was, one paint per patch
    dl, dh, _ = alive(GOLD, flat); assert abs(dl) < 0.5 and dh < 0.5


def test_black_stays_black_and_white_stays_clean():
    for c, L_, tol in (((0.003, 0.003, 0.004), 2.7, 1.5), ((0.9, 0.88, 0.84), 95.0, 3.5)):
        P, hs, col, _ = flank(c); L = skin.to_lab(skin.living(col, P, hs, K)); assert np.abs(L[:, 0] - L_).max() < tol + 1 and np.hypot(L[:, 1], L[:, 2]).max() < 8


def test_a_stripe_is_purest_along_its_middle_and_the_skin_beside_it_deeper():
    P, hs, col, _ = flank(GOLD); d = np.abs(P[:, 1]); cover = np.clip((0.02 - d) / 0.002 + 0.5, 0, 1); g = col.copy(); col = col * (1 - cover[:, None]) + np.array((0.25, 0.6, 0.95)) * cover[:, None]
    k = dict(K, back=0.0, drift=0.0, chroma=0.0, hue=0.0)
    def read(k): L = skin.to_lab(skin.living(col, P, hs, k, cover, g))[:, 0]; return L[d < 0.004].mean() - L[(d > 0.015) & (d < 0.018)].mean(), L[d > 0.06].mean() - L[(d > 0.022) & (d < 0.026)].mean()
    a, b = read(k); assert a > 2 and b > 1.5, (a, b)
    a, b = read(dict(k, core=0.0, halo=0.0)); assert abs(a) < 0.5 and abs(b) < 0.5      # planted: a strip of tape


def scaled(size=0.03, n=(420, 260), long=0.42):
    """a flat patch of scaled skin -> (points, how near each lies to its scale's middle, the scale's id, grid shape)"""
    from creature_maker.maps import scale_lattice
    x, y = np.meshgrid(np.linspace(0, long, n[0]), np.linspace(0, long * n[1] / n[0], n[1])); h, SID, mid = scale_lattice(x.ravel() / size, y.ravel() / (0.82 * size), mid=True)
    return np.c_[x.ravel(), y.ravel(), np.full(x.size, 0.05)], mid, SID, x.shape


def test_a_mark_ends_scale_by_scale():
    """a bar's border: where it runs through a scale, the scale's middle is bare and its edges still hold colour; far inside and far outside nothing changes, and the bar keeps its breadth.
    Planted: no lace (a border that knows no scale)."""
    P, mid, SID, shp = scaled(); d = 0.06 - np.abs(P[:, 0] - 0.21); c = np.clip(d / 0.004 + 0.5, 0, 1); one = np.ones(len(P))
    def read(k):
        a, _ = skin.lace(P, c, None, mid, one, 0.03, k); at = np.abs(d) < 0.004; return a[at & (mid < 0.1)].mean() - a[at & (mid > 0.6)].mean(), a
    k, a = read(K); assert k > 0.5 and a[d > 0.02].min() > 0.98 and a[d < -0.02].max() < 0.02 and abs(a.mean() / c.mean() - 1) < 0.04, (k, a.mean() / c.mean())
    assert abs(read(dict(K, lace=(0.0, 0.0)))[0]) < 0.15


def test_a_bar_with_step_is_toothed_by_whole_scales():
    """record `step`: at the bar's border a scale is taken whole or left whole far more often than cut through, no bare middles are left inside it, and the bar keeps its breadth. Planted: step 0."""
    P, mid, SID, shp = scaled(); d = 0.06 - np.abs(P[:, 0] - 0.21 + 0.05 * P[:, 1]); c = np.clip(d / 0.004 + 0.5, 0, 1); one = np.ones(len(P)); i = np.unique(SID, return_inverse=True)[1]; n = np.bincount(i)
    def cut(step):
        a, _ = skin.lace(P, c, None, mid, one, 0.03, K, step=step, SIDS=[SID]); m = np.bincount(i, a > 0.5) / n; near = (np.bincount(i, np.abs(d) < 0.006) > 0) & (n > 0.8 * np.median(n)); return ((m[near] > 0.08) & (m[near] < 0.92)).mean(), a
    k, a = cut(0.7); assert k < 0.3 and abs(a.mean() / c.mean() - 1) < 0.05 and a[(d > 0.02)].min() > 0.95, (k, a.mean() / c.mean())
    assert cut(0.0)[0] > k + 0.15


def test_a_bar_that_melts_runs_out_over_a_scale():
    """record `melt`: the scales that lie across the bar's side wear tones in between, inside and outside it nothing changes, and the bar keeps its breadth. Planted: melt 0 (the cut edge, "stamped on")."""
    P, mid, SID, shp = scaled(); d = 0.06 - np.abs(P[:, 0] - 0.21 + 0.05 * P[:, 1]); c = np.clip(d / 0.004 + 0.5, 0, 1); one = np.ones(len(P)); i = np.unique(SID, return_inverse=True)[1]; n = np.bincount(i)
    share = np.bincount(i, c) / n; across = (n > 0.8 * np.median(n)) & (share > 0.12) & (share < 0.88)
    def off(melt):
        a, _ = skin.lace(P, c, None, mid, one, 0.03, K, step=0.75, SIDS=[SID], melt=melt); return np.abs((np.bincount(i, a) / n - share)[across]).mean(), a
    e, a = off(0.9); assert e < 0.05 and abs(a.mean() / c.mean() - 1) < 0.06 and a[d > 0.03].min() > 0.95 and a[d < -0.03].max() < 0.05, e      # (a scale's tone is as dark as the bar covers it)
    assert off(0.0)[0] > 0.12


def test_a_mark_that_runs_out_is_a_net_all_the_way():
    P, mid, SID, shp = scaled(); c = np.clip((0.15 - P[:, 1]) / 0.12, 0, 1); a, _ = skin.lace(P, c, None, mid, np.ones(len(P)), 0.03, K, fade=0.04); half = (c > 0.35) & (c < 0.65)
    assert a[half & (mid > 0.7)].mean() < 0.1 and a[half & (mid < 0.05)].mean() > 0.9


def test_bare_skin_has_no_net_and_a_blurred_border_is_drawn_in():
    P, mid, SID, shp = scaled(); c = np.clip((0.06 - np.abs(P[:, 0] - 0.21)) / 0.02 + 0.5, 0, 1); a, _ = skin.lace(P, c, None, mid, np.zeros(len(P)), 0.03, K); A = a.reshape(shp); C = c.reshape(shp)
    w = lambda v: ((v > 0.1) & (v < 0.9)).sum(); assert np.ptp(A, axis=0).max() < 0.05 and w(A) < 0.8 * w(C)


def test_a_thin_line_between_two_marks_stays_open_on_bare_skin():
    """the fine green lines of a moon wrasse's pink face (25 Dec): the face has no scales, so nothing there may blur a mark. Planted: the same marks on scaled skin, where the gap is felt over a scale and closes."""
    P, mid, SID, shp = scaled(); x = np.abs(P[:, 0] - 0.21); c = np.clip((np.minimum(x - 0.003, 0.1 - x)) / 0.001 + 0.5, 0, 1); gap = x < 0.002
    open_ = lambda w: 1 - skin.lace(P, c, None, mid, np.full(len(P), w), 0.03, K)[0][gap].mean()
    assert open_(0.0) > 0.9 and open_(1.0) < 0.6


def plates(P, size=0.03):
    """0 on the free edges of scaled()'s scales .. 1 on their plates"""
    from creature_maker.maps import scale_lattice
    return skin.plate(scale_lattice(P[:, 0] / size, P[:, 1] / (0.82 * size), free=True)[2])


def test_inside_a_mark_a_scales_plate_holds_less_pigment_than_its_free_edge():
    P = scaled()[0]; q = plates(P); one = np.ones(len(P)); L = lambda rgb, on: skin.to_lab(skin.net(np.tile(np.asarray(rgb, float), (len(P), 1)), on, q, one, K))
    black, gold, bare = L((0.012, 0.012, 0.02), one), L((0.8, 0.62, 0.02), one), L((0.8, 0.62, 0.02), 0 * one); mean = lambda v: v[q > 0.9].mean(0) - v[q < 0.1].mean(0)
    assert mean(black)[0] > 5 and mean(gold)[2] < -6 and np.abs(mean(bare)).max() < 1e-6 and np.linalg.norm(gold.mean(0) - bare.mean(0)) < 3


def test_the_pale_part_inside_a_mark_is_a_plate_not_a_spot():
    """a sergeant major's bars had a pale dot in the middle of every scale: polka dots (blind judge, 26 Dec)"""
    P = scaled()[0]; one = np.ones(len(P)); l = skin.to_lab(skin.net(np.tile([.012, .012, .02], (len(P), 1)), one, plates(P), one, K))[:, 0]; pale = l > (l.min() + l.max()) / 2
    assert .7 < pale.mean() < .92 and l[pale].std() < .25 * np.ptp(l)


def test_a_running_out_mark_with_step_ends_in_whole_scales():
    """its last scales are taken whole, one here, one there; without step they were rings round white holes, lace (blind judge on the sergeant major, 26 Dec)"""
    P, mid, SID, shp = scaled(); c = np.clip((0.15 - P[:, 1]) / 0.12, 0, 1); i = np.unique(SID, return_inverse=True)[1]; n = np.bincount(i); r = np.random.default_rng(1).uniform(-.4, .4, len(n))[i]; big = n > .8 * np.median(n)
    def read(step):
        a = skin.lace(P, c, None, mid + r, np.ones(len(P)), 0.03, K, fade=0.04, step=step, SIDS=[SID])[0]; m = np.bincount(i, a) / n; half = big & (m > .15) & (m < .85); at = big & (np.bincount(i, c) / n > .3) & (np.bincount(i, c) / n < .7)
        return np.sqrt(np.bincount(i, (a - m[i]) ** 2) / n)[at].mean(), m[at]
    (ragged, _), (whole, m) = read(0.0), read(1.0); assert whole < .3 * ragged and np.ptp(m) > .7          # each scale of one tone, and neighbours differ


def test_the_skin_shows_more_than_one_pigment_up_close_and_keeps_its_mean():
    """layers under and in the pigment: patches of other hues and scales that differ, while the patch as a whole keeps the coat's colour."""
    P, hs, col, _ = flank((0.75, 0.55, 0.3)); T = np.full(len(P), 0.6); SID = np.floor(P[:, 0] * 60) + 97 * np.floor(P[:, 1] * 60); on = np.ones(len(P)); a0 = skin.to_lab(col)
    read = lambda k: skin.to_lab(skin.layers(col, P, hs, k, T, np.zeros(len(P)), None, SID, on)); L = read(K)
    ab = np.linalg.norm(L[:, 1:] - L[:, 1:].mean(0), axis=1); assert np.median(ab) > 3 and np.abs(L.mean(0) - a0.mean(0)).max() < 4, (np.median(ab), L.mean(0) - a0.mean(0))
    L = read(dict(K, blood=0.0, bruise=0.0, vein=0.0, plate=0.0)); assert np.linalg.norm(L - a0, axis=1).max() < 0.5      # planted: one flat paint


def test_vessels_branch_and_thicken_toward_their_root():
    n = 260; y, x = np.mgrid[0:n, 0:n]; P = np.stack([x.ravel() / n, y.ravel() / n, np.zeros(n * n)], -1) * 0.6; PX = np.c_[x.ravel(), y.ravel()] * 4
    V = skin.vessels(P, PX, np.array([[0.0, 0.3, 0.0]]), 4 * n, n=2500); near, far = V[:, 60:200], V[:, 700:900]
    assert 0.01 < (V > 0.3).mean() < 0.25 and near.max() >= far.max() and (near > 0.3).any(0).mean() > 0.9, (V > 0.3).mean()
    from scipy.ndimage import label
    lb, k = label(V > 0.12, np.ones((3, 3))); assert np.bincount(lb.ravel())[1:].max() > 0.5 * (V > 0.12).sum()      # one tree, not scattered hairs


def test_the_muscle_map_has_one_block_a_vertebra_and_its_cone_points_forward():
    x = np.linspace(0.0, 1.0, 4001); eye, gill = (0.12, 0.05, 0.03), 0.28
    def sheets(h):
        s = skin.flesh(np.c_[x, 0 * x + 0.2 * h, 0 * x], 0 * x + h, eye, gill, 0.95)[1] > 0.5; s &= x > gill + 0.03; return x[1:][s[1:] & ~s[:-1]]
    a, b, c = sheets(0.0), sheets(0.5), sheets(0.95); assert 19 <= len(a) <= 25
    step = np.median(np.diff(a)); lag = lambda q: np.median([(q[q > v + 0.55 * step][0] - v) / step for v in a[2:14]]); assert 1.0 < lag(b) < 1.9 and lag(b) - lag(c) > 0.3, (lag(b), lag(c))      # back at the arms, forward again at the edge
    red, sep = skin.flesh(np.c_[0 * x + 0.05, x * 0.1, 0 * x], 0 * x, eye, gill, 0.95); assert red.max() < 0.3      # none on the snout, which is bone and lip


def test_a_map_says_what_makes_each_fish_its_own():
    """own_range: the pair (ground, main mark) and the map's run over a body length, from which the engine gives every fish its own coat. A belly under the marks is
    not their ground; a coat without marks has no pair. Planted: the belly taken in would pull the ground pale."""
    r = np.random.default_rng(3); n = 20000; P = np.c_[r.uniform(0, 1.2, n), r.uniform(-0.2, 0.2, n), r.choice([-1, 1], n) * 0.08]; P[:, 2] *= 1 - (P[:, 1] / 0.25) ** 2
    uv = np.c_[0.03 + 0.6 * P[:, 0], 0.2 - 0.7 * P[:, 1] + 0.1 * (P[:, 2] < 0)]
    core = (np.abs(P[:, 1] - 0.08) < 0.02).astype(float); gold, blue, white = np.array([0.6, 0.35, 0.02]), np.array([0.05, 0.25, 0.7]), np.array([0.8, 0.8, 0.75])
    col = np.where((P[:, 1] < -0.05)[:, None], white, gold); col = np.where(core[:, None] > 0, blue, col)
    o = skin.own_range(col, P, uv, [dict(core=core, ring=None)], n, 1.2)
    assert np.allclose(o['uv_BL'], [0.72, -0.84], atol=0.01) and np.allclose(o['ground'], gold, atol=0.01) and np.allclose(o['mark'], blue, atol=0.01), o
    assert 0.6 * 0.02 / 1.2 < o['mark_half_BL'] < 1.1 * 0.02 / 1.2, o      # half the stripe's width: how far the engine may move its edges
    line = (np.abs(P[:, 1] + 0.01) < 0.004).astype(float); assert skin.own_range(col, P, uv, [dict(core=core, ring=None), dict(core=line, ring=None)], n, 1.2)['mark_half_BL'] < 0.5 * o['mark_half_BL']      # a thin line beside it holds every edge back
    y, x = np.mgrid[-0.03:0.03:0.0005, 0:0.2:0.002]; g = np.c_[x.ravel(), y.ravel(), 0 * x.ravel()]; assert skin.thinnest(g, [dict(core=(np.abs(g[:, 1]) < 0.0025).astype(float))], len(g)) == 0 < skin.thinnest(g, [dict(core=(np.abs(g[:, 1]) < 0.008).astype(float))], len(g))      # ... and a hairline stills them
    assert np.linalg.norm(col[core < 0.5].mean(0) - gold) > 0.2 and 'mark' not in skin.own_range(col, P, uv, None, n, 1.2)


def test_what_lies_under_the_skin_does_not_dye_a_coat():
    """an olive back stays olive with blood under it, a golden cheek may blush; and a blue mark stands over what is under it."""
    def shift(c, cover=None, k=K):
        P, hs, col, _ = flank(c); n = len(P); L = skin.to_lab(skin.layers(col, P, hs, k, np.full(n, 0.7), np.full(n, 0.8), cover=None if cover is None else np.full(n, cover))); return (L - skin.to_lab(col))[:, 1].mean()
    olive, gold, blue = (0.12, 0.11, 0.05), GOLD, BLUE; assert shift(olive) < 2.0 and shift(gold) > shift(olive), (shift(olive), shift(gold))
    keep, hold = skin.UNDYED, skin.HUE_HOLD
    try: skin.HUE_HOLD = 90.0; assert shift(blue, 1.0) < 0.5 * shift(blue, 0.0), (shift(blue, 1.0), shift(blue, 0.0))      # (the cover's own work, without the hue's hold)
    finally: skin.HUE_HOLD = hold
    try: skin.UNDYED = 0.0; assert shift(olive) > 2.0, shift(olive)      # planted: the reds left to add up
    finally: skin.UNDYED = keep


def test_green_swallows_the_red_under_it():
    """29 Dec: a moon wrasse's green flank had a brown smear round each side fin's root, where the skin is thin and the flesh shines through. Under green a red shows as a darker green."""
    green = (0.06, 0.16, 0.10); P, hs, col, _ = flank(green); n = len(P); meat = [np.full(n, 1.0), np.zeros(n)]
    def look(): L = skin.to_lab(skin.layers(col, P, hs, K, np.full(n, 0.9), np.full(n, 0.6), meat=meat)); return L - skin.to_lab(col)
    d, was = look(), skin.SWALLOW
    try: skin.SWALLOW = (0.0, *was[1:]); p = look()      # planted: added up as numbers
    finally: skin.SWALLOW = was
    assert np.percentile(d[:, 1], 95) < 3 < 6 < np.percentile(p[:, 1], 95) and d[:, 0].mean() < p[:, 0].mean(), (np.percentile(d[:, 1], 95), np.percentile(p[:, 1], 95), d[:, 0].mean(), p[:, 0].mean())


def test_a_species_says_how_far_blood_reddens_its_bare_skin():
    """a grey snout stays grey where the record says so (style.flush), and says nothing about its vessels."""
    P, hs, col, _ = flank((0.27, 0.26, 0.28)); n = len(P); T, blood = np.full(n, 0.8), np.full(n, 0.9)
    red = lambda k: (skin.to_lab(skin.layers(col, P, hs, k, T, blood)) - skin.to_lab(col))[:, 1].mean() - (skin.to_lab(skin.layers(col, P, hs, dict(k, blood=0.0), T, blood)) - skin.to_lab(col))[:, 1].mean()
    full, less = skin.of_species(K), skin.of_species(K, dict(flush=0.25)); assert red(full) > 0.7 and red(less) < 0.4 * red(full), (red(full), red(less))
    assert less['vein'] == K['vein'] and skin.of_species(K, dict(vessels=0.2))['blood'] == K['blood']


def test_a_species_says_how_far_its_broad_patches_stray():
    """one clean head on a silver fish where the record says so (style.clouds): the clouds of green and lilac shrink with the share, the coat's own mean stays."""
    P, hs, col, _ = flank((0.30, 0.42, 0.40)); n = len(P); T, blood = np.full(n, 0.8), np.zeros(n); lab = lambda k: skin.to_lab(skin.layers(col, P, hs, k, T, blood))[:, 1:]
    full, less = lab(skin.of_species(K, None, True)), lab(skin.of_species(K, dict(clouds=0.3), True)); spread = lambda q: float(np.sqrt(q.var(0).sum()))
    assert spread(less) < 0.6 * spread(full), (spread(full), spread(less))
    assert np.hypot(*(less.mean(0) - full.mean(0))) < 2.0, (less.mean(0), full.mean(0))


def test_a_dense_pigment_keeps_its_hue_over_blood():
    def turn(c):      # the most its hue is turned by what lies under it (deg)
        P, hs, col, _ = flank(c); n = len(P); a, b = skin.to_lab(col), skin.to_lab(skin.layers(col, P, hs, K, np.full(n, 0.8), np.full(n, 1.0))); q = lambda L: np.degrees(np.arctan2(L[:, 2], L[:, 1])); return float(np.percentile(np.abs(q(b) - q(a)), 98))
    orange = tuple(skin.to_rgb(np.array([[57.0, 50.0, 66.0]]))[0]); held = turn(orange), turn(GOLD); assert max(held) < 7.5, held
    keep = skin.HUE_HOLD, skin.orange      # (the line an orange does not cross is a hold of its own: off too)
    try: skin.HUE_HOLD = 90.0; skin.orange = lambda h, own, C: h; bare = turn(orange), turn(GOLD); assert bare[0] > 9 and bare[1] > 14, bare      # planted: the clownfish's crimson nose, the snapper's orange back
    finally: skin.HUE_HOLD, skin.orange = keep


def test_the_gill_cover_ends_in_a_dark_gap_and_a_pale_rim():
    P, hs, col, _ = flank(GOLD); y = np.linspace(0.08, -0.08, 40); M = np.c_[0.5 + 0 * y, y, 0.08 * np.cos(np.arcsin(y / 0.15))]; plates = [dict(name='gill cover', free=[M]), dict(name='mandible', free=[M - [0.2, 0, 0]])]
    d = (skin.to_lab(skin.margins(col, P, plates, (0.3, 0.03, 0.02), K)) - skin.to_lab(col))[:, 0]; on = (np.abs(P[:, 1]) < 0.03) & (P[:, 2] > 0); at = lambda a, b: d[on & (P[:, 0] > a) & (P[:, 0] < b)]
    assert at(0.5, 0.503).max() < -8 and at(0.4935, 0.4975).min() > 2 and np.abs(at(0.53, 0.9)).max() < 0.1 and np.abs(at(0.2, 0.47)).max() < 0.1      # (only where a bone ends in the open: the jaw's edge draws nothing)


def test_the_gill_cover_stands_off_and_the_cheek_bone_hardly_shows():
    """two equal hairlines on a cheek read as engraved: the cover throws a wide soft shade over the body behind it, the preopercle, under skin, a hint of one."""
    P, hs, col, _ = flank(GOLD); y = np.linspace(0.08, -0.08, 40); M = np.c_[0.5 + 0 * y, y, 0.08 * np.cos(np.arcsin(y / 0.15))]; on = (np.abs(P[:, 1]) < 0.03) & (P[:, 2] > 0)
    def step(name): d = (skin.to_lab(skin.margins(col, P, [dict(name=name, free=[M])], (0.3, 0.03, 0.02), K)) - skin.to_lab(col))[:, 0]; at = lambda a, b: d[on & (P[:, 0] > a) & (P[:, 0] < b)]; return at(0.5, 0.503).min(), at(0.508, 0.511).max(), at(0.4925, 0.4955).max()
    cover, bone = step('gill cover'), step('preopercle')
    assert cover[1] < -4 and cover[2] > 3, cover
    assert bone[0] > 0.4 * cover[0] and bone[2] < 0.5 * cover[2], (cover, bone)
    keep = skin.CAST
    try: skin.CAST = (0.013, 0.0); assert step('gill cover')[1] > -1      # planted: a hairline and nothing behind it
    finally: skin.CAST = keep


def test_the_shade_behind_a_gill_cover_is_no_red_line_on_an_orange():
    P, hs, _, _ = flank(GOLD); col = np.tile(skin.to_rgb(np.array([[61.0, 50.0, 62.0]])), (len(P), 1)); y = np.linspace(0.08, -0.08, 40); M = np.c_[0.5 + 0 * y, y, 0.08 * np.cos(np.arcsin(y / 0.15))]
    L = skin.to_lab(skin.margins(col, P, [dict(name='gill cover', free=[M])], (0.3, 0.03, 0.02), K)); near = (np.abs(P[:, 1]) < 0.03) & (P[:, 2] > 0) & (np.abs(P[:, 0] - 0.5015) < 0.0015)
    hue = np.degrees(np.arctan2(L[near, 2], L[near, 1])); assert L[near, 0].max() < 52 and np.abs(hue - np.degrees(np.arctan2(62, 50))).max() < 2.5      # darker, the same orange


def test_a_line_round_a_mark_stays_one_line_and_goes_with_its_border():
    """the clownfish's black line: the border gives way in the scales' middles, and the line round it goes the same way, unbroken and as wide as it was."""
    P, mid, SID, shp = scaled(); d = 0.05 - np.abs(P[:, 0] - 0.21); line = 0.008; c = np.clip(d / 0.002 + 0.5, 0, 1); u = np.clip((d + line) / 0.002 + 0.5, 0, 1)
    a, r = skin.lace(P, c, u - c, mid, np.ones(len(P)), 0.03, K, line=line); R = (r.reshape(shp) > 0.4)[:, :shp[1] // 2]; step = 0.42 / shp[1]; wide = R.sum(1) * step
    assert R.any(1).all() and abs(np.median(wide) / line - 1) < 0.35 and wide.min() > 0.3 * line and wide.max() < 2.2 * line, (np.median(wide), wide.min(), wide.max())


def test_an_orange_never_turns_red():
    """a clownfish's orange (hue 58) under the most the skin does to it: no point of it goes past the line to red; a coat that is red by itself keeps its
    red, a gold is not touched. Planted: no line (the nose and back at hue 42)."""
    o = lambda h, own, C=80.0: float(np.degrees(skin.orange(np.radians([float(h)]), np.radians([float(own)]), np.array([C])))[0])
    assert o(42, 58) >= skin.RED_LINE and abs(o(58, 58) - 58) < 0.5 and abs(o(36, 38) - 36) < 0.01 and abs(o(80, 82) - 80) < 0.1 and abs(o(42, 58, 10.0) - 42) < 0.01
    assert o(40, 58) > 51 and o(40, 82) > 62      # (and never more than half the way from its own hue to the line: at the line alone the nose was still drawn red in the game)
    P = np.random.default_rng(3).uniform(0, 1, (4000, 3)) * (1, 0.3, 0.1); hs = np.linspace(-1, 1, len(P))
    L = np.tile([55.0, 80 * np.cos(np.radians(56)), 80 * np.sin(np.radians(56))], (len(P), 1)); hue = lambda c: np.degrees(np.arctan2(*skin.to_lab(c)[:, :0:-1].T))
    keep = skin.orange; assert hue(skin.living(skin.to_rgb(L), P, hs, K)).min() > skin.RED_LINE - 0.5
    try: skin.orange = lambda h, own, C: h; assert hue(skin.living(skin.to_rgb(L), P, hs, K)).min() < skin.RED_LINE - 1
    finally: skin.orange = keep


def test_a_face_may_leave_the_backs_tone_at_the_nape():
    from creature_maker.maps import face_height, SCALE_FADE_SL
    x, hs = np.array([0.02, 0.05, 0.5, 0.05]), np.array([1.0, 0.6, 1.0, -0.7]); g = 0.2
    assert np.allclose(face_height(hs, x, g, 1.0), hs)      # a record that says nothing: the back's tone runs on to the snout
    assert np.allclose(face_height(hs, x, g, 0.2), [0.2, 0.12, 1.0, -0.7])      # the brow near the flank's tone; the body and the throat as they were
    r = np.linspace(g - 0.06, g + 0.06, 200); assert np.abs(np.diff(face_height(np.ones(200), r, g, 0.0))).max() < 1.6 * 0.12 / 199 / SCALE_FADE_SL      # it comes in over the whole band, no line
    lipx = np.array([0.0, 0.005, 0.03, 0.2]); up = np.ones(4)
    assert np.allclose(face_height(up, lipx, g, 1.0, 0.0), [0, 0, 1, 1])      # a pale upper lip under a dark brow
    assert np.allclose(face_height(up, lipx, g, 1.0, 0.0, (0.03, 0.1)), [0, 0, 0, 1])      # or a whole pale snout


def test_a_fine_settled_mark_stays_whole(tmp_path):
    """prepattern outlines as slim as a wrasse's scale lines (0.0045 SL): the grown field sways a band's edge by a share of its own breadth, so each blade is one
    whole mark along its course. Swayed by the broad bands' 0.0015 SL its middle broke into dots."""
    import json, os, shutil, subprocess, pytest
    if shutil.which('node') is None: pytest.skip('node not installed (grown coat solver)')
    from creature_maker.coat import grown as GC
    t = np.linspace(0, 1, 7); blade = lambda s, w: np.r_[np.c_[s - w / 2 * np.sin(np.pi * np.clip(t, .04, .96)) ** .6, t - .5], np.c_[s + w / 2 * np.sin(np.pi * np.clip(t, .04, .96)) ** .6, t - .5][::-1]].tolist()
    S = [0.4 + 0.0155 * i for i in range(8)]; W = [0.0046 if i % 2 == 0 else 0.0032 for i in range(8)]
    x, y = np.meshgrid(np.linspace(30, 60, 61), np.linspace(-12, 12, 49)); V = np.c_[x.ravel(), y.ravel(), np.zeros(x.size)]; q = lambda i, j: i * 61 + j
    F = [[q(i, j), q(i, j + 1), q(i + 1, j + 1), q(i + 1, j)] for i in range(48) for j in range(60)]; h = np.linspace(-.35, .35, 141)
    P = np.array([[100 * s, 12 * v, 0] for s in S for v in h])
    js = tmp_path / 'b.js'; js.write_text('''const GR = require(process.argv[2]), J = JSON.parse(require("fs").readFileSync(process.argv[3], "utf8"));
const L = { kind: "grown", express: "soft", class: "bars", spacing_SL: 0.06, soft: 0.25, areas: false, growth: { span: 1 }, zone: { s: [-0.05, 1.2], region: "body", h_bottom: -1.3, h_top: 1.3, soft_h: 0.05 },
  prepattern: { bars_s: J.S, bars_w: J.S.map(() => 0.01), strength: J.S.map(() => 1), outlines: J.O, lines_hold: 1, field_iters: 200, lines_edge: 0 } };
const r = GR.layer(L, { m: { V: J.V, F: J.F }, faceLab: () => 1, solveLab: lb => lb, PV: J.PV, sampleLab: () => 1, extAt: () => ({ yc: 0, up: 12, lo: 12 }),
  arcAt: null, SL: 100, llF: null, notes: [], lm: () => 0.2, eye: null, plan: null, planRegions: false });
require("fs").writeFileSync(process.argv[4], JSON.stringify(Array.from(r.core)));''')
    jf, of = tmp_path / 'j.json', tmp_path / 'o.json'; json.dump(dict(V=V.tolist(), F=F, PV=P.tolist(), S=S, O=[blade(s, w) for s, w in zip(S, W)]), open(jf, 'w'))
    subprocess.run(['node', str(js), os.path.join(os.path.dirname(GC.__file__), 'grow_rd.js'), str(jf), str(of)], check=True)
    c = np.array(json.load(open(of))).reshape(8, 141); assert c.min() > 0.9, c.min(1).round(2)


def test_a_coat_keeps_its_pigments_own_hue():
    """25 Dec, both blind judges: "mustard orange". Everything that plays in a coat leaned a little to red, and together it turned a yellow measured at 93 deg to 83."""
    rng = np.random.default_rng(3); n = 4000; L = np.zeros((n, 3)); L[:, 0] = 70 + 5 * rng.normal(size=n); h = np.radians(93 + 3 * rng.normal(size=n)); c = 60 + 5 * rng.normal(size=n); L[:, 1], L[:, 2] = c * np.cos(h), c * np.sin(h)
    L[:1000, 1:] = 0.03 * L[:1000, 1:]      # a pale belly beside it
    A = skin.to_rgb(L); L = skin.to_lab(A); hue = lambda M: np.degrees(np.arctan2(M[:, 2], M[:, 1])); q = np.radians(hue(L) - 10 + 6 * rng.normal(size=n)); c = np.hypot(L[:, 1], L[:, 2]); T = np.c_[L[:, 0] - 3, c * np.cos(q), c * np.sin(q)]
    B = skin.to_rgb(T); K = skin.to_lab(skin.keep_hue(A, B)); k = slice(1000, None); was = np.median(hue(skin.to_lab(B))[k] - hue(L)[k])
    assert was < -6 and abs(np.median(hue(K)[k] - hue(L)[k])) < 1, was      # the lean is gone
    assert np.std(hue(K)[k] - hue(L)[k]) > 4 and np.abs(K[k, 0] - T[k, 0]).max() < 6      # the play round it and the tone are not
    assert np.abs(skin.keep_hue(A, B)[:1000] - B[:1000]).max() < 0.02      # what has no hue of its own is left as it is


def test_two_pigments_meet_without_mud():
    """25 Dec: a moon wrasse's green stalk and pink tail met in a brown plate."""
    from creature_maker.cage.near_fins import pigments
    from creature_maker.maps import lab_rows
    lin = lambda q: np.where(q <= 10.3, q / 255 / 12.92, ((q / 255 + 0.055) / 1.055) ** 2.4); chroma = lambda q: np.hypot(*lab_rows(lin(q))[:, 1:].T)
    a, b = np.array([[70., 150, 80]]), np.array([[230., 110, 120]]); w = np.array([[0.5]]); m = pigments(a, b, w)
    assert np.abs(pigments(a, b, 0 * w) - a).max() < 1.5 and np.abs(pigments(a, b, 0 * w + 1) - b).max() < 1.5
    assert chroma(m)[0] > 1.5 * chroma(a * 0.5 + b * 0.5)[0], (chroma(m), chroma(a * 0.5 + b * 0.5))


def test_a_tail_leaves_its_stalk_along_the_skin():
    """25 Dec, both blind judges: "a tail plugged in": the traced fan began wider than the stalk, a step in the silhouette."""
    from types import SimpleNamespace as NS
    from creature_maker import fins, form
    X, tip = 1.0, form.TAIL_TIP; one = lambda x: np.ones_like(np.asarray(x, float)); f = NS(XEND=X, TOP=lambda x: 0.05 * one(x), BOT=lambda x: -0.05 * one(x), lobe=one, sec=lambda x: np.zeros(4)); f.stalk = lambda *a, **k: form.Form.stalk(f, *a, **k)
    x0 = X - tip - fins.TAIL_ROOT_DEPTH; t = np.linspace(0, 1, 60); up = np.c_[x0 + 0.25 * t, 0.062 + 0.1 * t]; E = np.r_[up * [1, -1], (up * [1, 1])[::-1]]; O = fins.off_stalk(E, f)
    assert np.abs(np.abs(O[[0, -1], 1]) - 0.05).max() < 1e-6 and np.abs(np.diff(np.abs(O[:60, 1]))).max() < 0.006      # begins on the stalk's own outline and swings out in one line
    far = E[:, 0] > x0 + fins.TAIL_FILLET * 0.05 + 1e-6; assert np.allclose(O[far], E[far])      # past the fillet the photo's outline stands


def test_a_bar_runs_part_of_the_way_up_a_fin():
    """25 Dec: a sergeant major's bars and yellow, painted to its back fin's edge, were a flag; run_on 0.38 = that share of a ray up."""
    from creature_maker import fins
    lay = lambda r: dict(kind='grown', express='soft', lab=[20., 0, -5], run_on=r, prepattern=dict(outlines=[[[0.3, -0.2], [0.4, -0.2], [0.4, 0.4], [0.3, 0.4]]]))
    got = fins._run_on(dict(paint=dict(grown=[lay(True), lay(0.38), lay(False)])))
    assert [g[5] for g in got] == [9.0, 0.38]
    # 27 Dec: a bar black at the back and blue below lay on the back fin's foot as a blue disc; there it runs on in the colour it has at the back (`heart` with `down`), any other bar in its own
    a, b, c = fins._run_on(dict(paint=dict(grown=[dict(lay(0.38), heart=dict(lab=[5., 0, 0], down=[-0.4, 0.8])), dict(lay(0.38), heart=dict(lab=[5., 0, 0])), lay(0.38)])))
    assert a[6].max() < 0.5 * a[1].max() and np.allclose(b[6], b[1]) and np.allclose(c[6], c[1])


def test_a_head_is_scaled_where_its_record_says():
    """a wrasse's head is bare skin, a jack's cheek is scaled only above, a snapper's all over (record scales.grow.regions). Planted: until 25 Dec the maker drew scales on every head."""
    from creature_maker import maps
    eye = dict(x=0.1, y=0.02, d=0.05); x = np.array([0.1, 0.1, 0.2, 0.2, 0.2]); y = np.array([-0.05, 0.015, -0.05, 0.015, 0.08])      # cheek low and high, cover low and high, nape
    of = lambda **k: maps.head_scaled(k, x, y, eye, 0.15)
    assert np.allclose(of(), 1) and np.allclose(of(cheek=0.0, opercle=0.0, nape=0.0), 0)
    a = of(cheek=0.5, opercle=0.5, nape=1.0); assert a[0] < 0.01 and a[2] < 0.01 and a[1] > 0.9 and a[3] > 0.9 and a[4] > 0.99
    a = of(cheek=0.0, opercle=1.0, nape=1.0); assert a[0] < 0.01 and a[2] > 0.99


def test_a_pale_mark_shares_the_light_of_the_coat_it_lies_on():
    # 25 Dec: a bluestripe snapper's stripes, 16 L* paler than its yellow in every photo, came out 11 L* darker, for the ground alone was exposed; and cut off channel by channel a pale sky blue turned cyan
    from creature_maker import ao_style as A
    from creature_maker.record import lab_to_lin
    lin = lambda v: np.asarray(lab_to_lin(np.array(v, float))).tolist(); back, belly = [58.0, -3.5, 45.0], [69.8, 1.1, 1.7]
    def drawn(mark): 
        rec = dict(paint=dict(back=lin(back), flank=lin(back), belly=lin(belly), fin=lin(back), grown=[dict(lab=mark, cells={}, size_SL=0.02, spacing_SL=0.08)]), SL_mm=250.0)
        A.own_colours(rec, A.profile('nemo')); return A.lab(np.array(rec['paint']['back'])), np.array(rec['paint']['grown'][0]['lab'])
    yellow, blue = drawn([74.0, -4.0, -20.0]); assert 3 < blue[0] - yellow[0] < 16, (blue, yellow)
    turn = np.degrees(np.arctan2(blue[2], blue[1]) - np.arctan2(-20.0, -4.0)); assert abs((turn + 180) % 360 - 180) < 4 and np.hypot(*blue[1:]) > 15, blue
    assert drawn([21.0, 3.0, -14.0])[1][0] < 22      # a black bar stays black


def test_no_broad_patch_leans_away_from_its_pigments_hue():
    # 25 Dec: over the whole flank the turns cancelled out, but its middle leaned 5 deg to red ("mustard") and its back to green; and the fins had no such rule at all
    n = 60; x, y = np.meshgrid(np.linspace(0, 1, 2 * n), np.linspace(-0.15, 0.15, n)); P = np.c_[x.ravel(), y.ravel(), 0.05 * np.ones(x.size)]
    yellow = skin.to_rgb(np.tile([[79.0, -6.0, 72.0]], (len(P), 1))); L = skin.to_lab(yellow); h = np.arctan2(L[:, 2], L[:, 1]); C = np.hypot(L[:, 1], L[:, 2])
    lean = np.radians(np.where(P[:, 1] < 0, -7.0, 7.0) + 5.0 * np.sin(2 * np.pi * P[:, 0] / 0.02)); after = skin.to_rgb(np.c_[L[:, 0], C * np.cos(h + lean), C * np.sin(h + lean)])
    turn = lambda q: np.degrees(np.arctan2(*skin.to_lab(q)[:, [2, 1]].T) - h); low = P[:, 1] < -0.09
    assert abs(turn(skin.keep_hue(yellow, after))[low].mean()) > 5 and abs(turn(skin.keep_hue(yellow, after, P))[low].mean()) < 2.6      # (planted: without the points the broad lean stays)
    assert turn(skin.keep_hue(yellow, after, P))[low].std() > 2.5      # small blotches play on


def test_a_stripes_edges_fray_scale_by_scale_and_its_line_goes_with_them():
    # 25 Dec, a bluestripe snapper close up (iNaturalist 25906811): its blue stripe swings and frays, and the thin dark line follows; ours was a ribbon with a ruled outline
    x, y = np.meshgrid(np.arange(0, 0.5, 0.0007), np.arange(-0.03, 0.03, 0.0007)); P = np.c_[x.ravel(), y.ravel(), np.full(x.size, 0.05)]; a = np.abs(P[:, 1])
    core = np.clip((0.0085 - a) / 0.0007 + 0.5, 0, 1); ring = np.clip(np.clip((0.0105 - a) / 0.0007 + 0.5, 0, 1) - core, 0, 1)
    edge = lambda c: (c.reshape(x.shape)[y[:, 0] > 0].sum(0) * 0.0007, c.reshape(x.shape)[y[:, 0] < 0].sum(0) * 0.0007)
    c, r = skin.waver(P, core, ring, 0.0019, 0.0141); up, dn = edge(c)
    assert 0.0004 < up.std() < 0.0020 and abs(np.corrcoef(up, dn)[0, 1]) < 0.9, (up.std(), dn.std())      # both edges move, not as one
    assert abs((up + dn).mean() / (2 * edge(core)[0].mean()) - 1) < 0.08, (up + dn).mean()      # as wide as it was
    line = edge(np.maximum(c, r))[0] - up; assert 0.45 < line.mean() / 0.0020 < 1.0 and line.std() / line.mean() > 0.08, (line.mean(), line.std())      # the line goes with it, here dense, there thin (whole and even it was an ink outline)
    assert (line > 0.7 * line.mean()).mean() > 0.97      # ... and never broken into dashes (0.3 and then 0.6 let them through: blind judges, 26 Dec)
    assert edge(core)[0].std() < 1e-6      # (planted: without it the edge is ruled)


def test_a_fading_mark_thins_out_on_naked_skin():
    """a snapper's rose snout runs out before its eye: where no scale stands, a mark that fades (record fade_SL) keeps its own slow run; on scales it opens into their net. Planted: the scales' cut on
    naked skin (up to 25 Dec) ends the same mark within a third of its run."""
    P, mid, SID, shp = scaled(); c = np.clip((0.15 - P[:, 1]) / 0.12, 0, 1); run = lambda w: float(np.ptp(P[(a := skin.lace(P, c, None, np.full(len(P), skin.MID_MEAN), np.full(len(P), w), 0.03, K, fade=0.05)[0]) * (1 - a) > 0.05, 1]))
    assert run(0.0) > 0.10 and run(1.0) < 0.4 * run(0.0)


def test_platelets_shine_scale_by_scale():
    """a yellow fish's skin holds platelets too (record paint.ground.shine): more on the belly than on the back, one share to a scale and another to the next, none through a mark's dark line, a blue
    mark's own. Planted: uneven 0, one even sheet."""
    P, mid, SID, shp = scaled(); back = (P[:, 1] > 0.15).astype(float); one = np.ones(len(P)); K_ = dict(back=0.2, belly=0.4, uneven=0.6, head=0.5)
    m = skin.shine(P, K_, back, SID, one, 0 * one, 0.03); per = np.array([m[(SID == k) & (back > 0)].std() for k in np.unique(SID[back > 0])[:40]]); assert per.max() < 1e-9 and m[back > 0].std() > 0.04
    assert 1.7 < m[back == 0].mean() / m[back > 0].mean() < 2.3 and skin.shine(P, dict(K_, uneven=0.0), back, SID, one, 0 * one, 0.03)[back > 0].std() < 1e-9
    g = dict(core=(P[:, 0] < 0.1) * 1.0, ring=((P[:, 0] >= 0.1) & (P[:, 0] < 0.13)) * 1.0); q = skin.shine(P, dict(K_, uneven=0.0), one, SID, one, 0 * one, 0.03, [(dict(shine=0.35), g)], len(P))
    assert abs(q[P[:, 0] < 0.1].mean() - 0.35) < 1e-9 and q[g['ring'] > 0].mean() < 0.04 and abs(q[P[:, 0] > 0.13].mean() - 0.2) < 1e-9


def test_an_airbrushed_mark_keeps_its_soft_run_out():
    """25 Dec: a triggerfish's black runs into its cream over many scales; laced into the scales it ended like a torn edge. A reader's fade_SL and airbrush reach the mark."""
    import os, sys
    sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', '..', 'tracer'))
    from species_tracer import read_coat as RC
    LV = dict(top=[[0, .1], [1, .1]], bot=[[0, -.1], [1, -.1]], marks_seen=[dict(name='a', lab=[9, 0, 0], fade_SL=.03, airbrush=True, outlines=[[[.2, 0], [.4, 0], [.3, .05]]], **{'from': 'x'}), dict(name='b', lab=[9, 0, 0], outlines=[[[.2, 0], [.4, 0], [.3, .05]]], **{'from': 'x'})])
    a, b = RC.by_eye(LV, []); assert a['fade_SL'] == .03 and a['airbrush'] and 'fade_SL' not in b and 'airbrush' not in b


def test_a_scale_of_two_tones_is_pale_along_its_own_free_edge():
    """a squirrelfish's scales are red in the pocket and silver at the free edge; drawn on rows of their own the pale rims missed the built scales and the coat came out blotched (25 Dec)"""
    from creature_maker.maps import scale_lattice
    a, b = (v.ravel() for v in np.meshgrid(np.linspace(0, 12, 720), np.linspace(0, 12, 720))); h, SID, free = scale_lattice(a, b, free=True)
    T = dict(rgb=[.6, .55, .5], reach=[.3, .8], soft=.12, share=1.0); red = np.tile([.3, .02, .02], (len(a), 1)); one = np.ones(len(a)); up, low = (skin.pale_edge(free, v * one, T) for v in (1, -1))
    assert up[free < .1].min() > .9 and up[free > .5].max() < .1 and low.mean() > up.mean() + .2          # a thin rim on the back, most of the scale on the belly
    ids = np.unique(SID[(a > 2) & (a < 10) & (b > 2) & (b < 10)]); s = [up[SID == i].mean() for i in ids if (SID == i).sum() > 500]; assert len(s) > 30 and np.std(s) < .1 * np.mean(s)          # every scale alike: neat rows
    col = skin.scale_tone(red, up, one, one, T); assert np.allclose(col[up > .999], T['rgb'], atol=.01) and np.allclose(col[up < .001], red[0], atol=.01)
    far = skin.scale_tone(red, up, one, np.r_[np.zeros(len(a) // 2), np.ones(len(a) - len(a) // 2)], T); n = len(a) // 2; assert np.ptp(far[:n], axis=0).max() < 1e-9 and np.allclose(far[:n].mean(0), col.mean(0), atol=.02)          # too fine to draw: its mean
    assert np.allclose(skin.scale_tone(red, up, 0 * one, one, T), red)          # bare skin keeps its ground
    two = dict(T, share=[.8, .1]); on = up > .999; back, belly = (np.abs(skin.scale_tone(red, up, one, one, two, v * one)[on] - red[on]).mean() for v in (1, -1)); assert abs(belly / back - .1 / .8) < .02          # (share [back, belly]: a snapper's yellow flank is a net of olive rims, its white belly hardly)


def test_a_running_out_mark_leaves_no_ring_on_scales_it_does_not_reach():
    """scales differ in how much pigment they hold, and the edges of the leanest read as pigment where the mark had none: dark rings all over a squirrelfish's pale flank (25 Dec)"""
    from creature_maker.maps import scale_lattice, SCALE_UNEVEN
    a, b = (v.ravel() for v in np.meshgrid(np.linspace(0, 14, 300), np.linspace(0, 14, 300))); h, SID, mid = scale_lattice(a, b, mid=True); P = np.stack([.4 + .023 * a, .019 * b, .05 + 0 * a], -1)
    mid = mid + SCALE_UNEVEN * (np.mod(np.sin(SID * 57.31 + 11.7) * 24634.63, 1.0) - 0.5); core = skin.smooth(6, 3, a)
    q = skin.lace(P, core, None, mid, np.ones(len(a)), .023, K, .02)[0]; assert q[core == 0].max() < 1e-6 and q[core == 1].min() > 1 - 1e-6 and np.ptp(q[(a > 4.4) & (a < 4.6)]) > .5          # (and where it runs out it still ends scale by scale)


def test_a_nape_wears_the_bodys_scales_where_the_record_says_so():
    from creature_maker.maps import scaled_from
    y = np.array([-.1, .04, .2]); e = dict(y=.04, d=.07); assert scaled_from(None, .36, y, e) == .36
    q = scaled_from(.25, .36, y, e); assert np.allclose(q[:2], .36) and np.isclose(q[2], .25)


def test_a_scale_is_a_scale_wherever_it_lies():
    """scales shrink toward the belly; divided by the size at the point itself, the count of scales from the snout slid each belly row far past the next, and a silver belly wore long
    slanted streaks instead of scales (26 Dec)"""
    from creature_maker.maps import scale_rows
    n = 900; x, fh = np.meshgrid(np.linspace(.05, .98, n), np.linspace(.01, .99, n)); cap, sp = .42, .0048; la, lb = (v.reshape(n, n) for v in scale_rows(x.ravel(), fh.ravel(), np.full(n * n, cap), sp))
    dx, da = (x[0, 1] - x[0, 0]) / sp, (fh[1, 0] - fh[0, 0]) * cap / sp; J = np.stack([np.stack([np.gradient(v, axis=1) / dx, np.gradient(v, axis=0) / da], -1) for v in (la, lb)], -2)
    s = np.linalg.svd(J[::9, ::9], compute_uv=False); assert (s[..., 0] / s[..., 1]).max() < 1.7          # nowhere drawn out (before: more than 10 to 1 on the belly)
    assert np.allclose(np.gradient(la[n // 2])[:600] / dx, 1, atol=.02) and np.gradient(lb[:, 100])[int(.9 * n)] > 1.15 * np.gradient(lb[:, 100])[n // 2] and np.gradient(la[n // 2])[-9] > 1.15 * dx          # a flank's own size, smaller on the belly and the tail's root


def test_a_species_may_say_how_much_its_scales_lean():
    """record.style.lean, a share: minute scales on a white belly leaning as far as a snapper's broke the edge of the light into crumbs (convict surgeonfish, 26 Dec)"""
    from creature_maker.record import STYLE_KNOBS
    m = np.array([0.0, 0.3, 1.0]); assert 'lean' in STYLE_KNOBS and np.allclose(skin.lean_share(m, 0.25), 0.25 * skin.lean_share(m)) and np.allclose(skin.lean_share(m, 1.0), skin.lean_share(m))


def test_every_scale_of_a_silver_side_leans_its_own_way():
    """a silver side that mirrors the water as one smooth sheet is grey plaster: each scale is a small mirror with a lean of its own (26 Dec)"""
    from creature_maker.maps import scale_lattice
    a, b = (v.ravel() for v in np.meshgrid(np.linspace(0, 40, 480), np.linspace(0, 40, 480))); S = scale_lattice(a, b)[1]; t = np.degrees(skin.lean([S, S], 4.0))
    ids, inv = np.unique(S, return_inverse=True); m = np.stack([np.bincount(inv, t[:, c]) / np.bincount(inv) for c in (0, 1)], -1); assert np.abs(t - m[inv]).max() < 1e-9          # one plate, one lean
    assert np.all(np.abs(m.std(0) - 4) < .7) and np.all(np.abs(m.mean(0)) < .4) and np.abs(t).max() < 8.1 and abs(np.corrcoef(m.T)[0, 1]) < .1
    a, b = (v.ravel() for v in np.meshgrid(np.linspace(0, 120, 600), np.linspace(0, 40, 200))); g = np.degrees(skin.lean_together(np.stack([a * .0048, b * .004, .05 + 0 * a], -1), .0048, 3.0))
    k = g[:, 0].reshape(200, 600); like = lambda n: np.corrcoef(k[:, :-5 * n].ravel(), k[:, 5 * n:].ravel())[0, 1]; assert np.allclose(g.std(0), 3, atol=.01) and like(1) > .95 and like(12) < .4          # neighbours together, a dozen on their own way


def test_scales_on_one_block_of_muscle_lean_alike():
    """light breaks over a living trevally's side in short streaks along the muscle, top forward (giant trevally, Gary's photo, 2 Jan); a drift of round patches read as dandruff"""
    b = 0.7 / 24; x, y = np.meshgrid(np.linspace(0.3, 1.0, 701), np.linspace(0.02, 0.15, 131)); P = np.stack([x.ravel(), y.ravel(), np.full(x.size, 0.05)], -1); g = np.degrees(skin.lean_together(P, 0.0067, 3.0, b)); assert np.allclose(g.std(0), 3, atol=.01)
    k = g[:, 1].reshape(x.shape); like = lambda dx, dy: np.corrcoef(k[dy:, max(-dx, 0):k.shape[1] - max(dx, 0)].ravel(), k[:k.shape[0] - dy, max(dx, 0):k.shape[1] - max(-dx, 0)].ravel())[0, 1]
    half = int(round(b / 2 * 1000)); assert like(0, half) > like(half, 0) + .2          # half a block up the side it still leans alike, half a block along the fish it does not
    assert like(int(.28 * 40), 40) > like(-int(.28 * 40), 40) + .1                        # and the streak's top lies forward


def test_only_silver_flashes_scale_by_scale():
    """a clownfish has no silver: leaning as far as a trevally's its scales glittered like sequins (26 Dec)"""
    s = skin.lean_share(np.array([0.0, 0.05, skin.LEAN_SILVER, 0.5, 1.0])); assert s[0] == skin.LEAN_SKIN < 0.3 and np.all(np.diff(s) >= 0) and np.allclose(s[2:], 1) and s[1] < 0.5


def test_a_bands_middle_gives_way_along_the_fish():
    """a moon wrasse's face bands are violet pink round the eye and coral where they end on the gill cover (26 Dec)"""
    from creature_maker.coat import grown
    x, y = (v.ravel() for v in np.meshgrid(np.linspace(0, .3, 301), np.linspace(-.05, .05, 101))); P = np.stack([x, y, 0 * x], -1); core = (np.abs(y) < .02).astype(float); red = np.array([.6, .1, .1])
    L = dict(heart=dict(lab=[53, 50, -29], rim_SL=.0016)); flat = grown.hearted(L, dict(core=core, ring=None), red, P); run = grown.hearted(dict(heart=dict(L['heart'], run=[.13, .2])), dict(core=core, ring=None), red, P)
    mid = np.abs(y) < .01; assert np.allclose(run[mid & (x < .13)], flat[mid & (x < .13)]) and np.allclose(run[mid & (x > .2)], red) and not np.allclose(flat[mid & (x > .2)], red) and (np.diff(run[(np.abs(y) < 1e-9), 2]) <= 1e-9).all()


def test_every_scale_wears_one_colour_and_none_takes_it_from_a_mark():
    """where two colours of a coat meet, whole scales change over: inside a scale the paint does not drift (coat/skin.own_paint), the patch keeps its mean, and a black speck stays the speck it was"""
    g = np.stack(np.meshgrid(np.linspace(0, 0.3, 400), np.linspace(0, 0.2, 260)), -1).reshape(-1, 2); P = np.c_[g, np.full(len(g), 0.05)]; size = 0.006
    S = skin.bare_cells(P, size); assert 0.6 < len(np.unique(S)) / (0.3 * 0.2 / size ** 2) < 1.9, 'fields of about the size asked for'
    w = skin.smooth(0.1, 0.2, P[:, 0])[:, None]; soft = (1 - w) * [0.05, 0.3, 0.3] + w * [0.6, 0.65, 0.6]; hard = (np.hypot(P[:, 0] - 0.15, P[:, 1] - 0.1) < 0.012).astype(float); col = np.where(hard[:, None] > 0, 0.01, soft)
    out = skin.own_paint(col, P, skin.cell_ids([S], P), size, hard=hard); u, k = np.unique(S, return_inverse=True); free = hard == 0; n = np.maximum(np.bincount(k[free], minlength=len(u)), 1)
    drift = lambda c: np.sqrt(np.maximum(np.bincount(k[free], c[free, 0] ** 2, len(u)) / n - (np.bincount(k[free], c[free, 0], len(u)) / n) ** 2, 0)).max()
    assert drift(out) < 1e-6 < 0.005 < drift(col), 'one colour to a scale; the soft ramp it is read from drifts within one'
    assert np.abs(out[free].mean(0) - soft[free].mean(0)).max() < 0.01 and np.array_equal(out[hard > 0], col[hard > 0]) and out[free].min() > 0.04, 'the mean stays, the mark stays, and its black is on no scale beside it'
    e = np.abs(out[free] - soft[free])[:, 0]; assert e.max() > 0.03, 'two neighbours in a ramp differ, or it is the airbrush again'


def test_a_silver_scale_glints_more_than_a_plain_one_and_nothing_gets_lighter_on_the_whole():
    r = np.random.default_rng(1); P = np.c_[r.uniform(0, 1, 60000), r.uniform(0, 0.3, 60000), np.full(60000, 0.04)]; S = skin.cell_ids([skin.bare_cells(P, 0.006)], P)
    a, b = skin.own_tone(P, S, 0.006, np.full(len(P), 0.6)), skin.own_tone(P, S, 0.006, np.zeros(len(P)))
    assert a.std() > 2 * b.std() > 0.01 and abs(a.mean()) < 0.02 and np.percentile(a, 99) > 2 * np.percentile(b, 99), (a.std(), b.std(), a.mean())


def test_bare_skin_is_one_hide_without_glints():
    """lips and snouts with a scale's own strays of light on them looked crusted with salt (two blind judges, 26 Dec)"""
    r = np.random.default_rng(1); P = np.c_[r.uniform(0, 1, 60000), r.uniform(0, 0.3, 60000), np.full(60000, 0.04)]; S = skin.cell_ids([skin.bare_cells(P, 0.006)], P); m = np.full(len(P), 0.6)
    a, b = skin.own_tone(P, S, 0.006, m), skin.own_tone(P, S, 0.006, m, bare=True)
    assert 0 < b.std() < 0.4 * a.std() and abs(b.mean()) < 0.01 and np.percentile(b, 99.5) < 0.3 * np.percentile(a, 99.5), (a.std(), b.std(), b.mean())


def _dome(n=360, long=0.3, deep=0.2):
    """half a blunt head: it grows deeper from the snout on. -> points, the way back along its skin, the area each point stands for"""
    u, v = np.meshgrid(np.linspace(0.05, 1, n), np.linspace(-1.3, 1.3, n)); r = deep * np.sqrt(u); P = np.stack([long * u, r * np.sin(v), r * np.cos(v)], -1)
    a, b = np.gradient(P, axis=1), np.gradient(P, axis=0); N = np.cross(a, b); area = np.linalg.norm(N, axis=-1); N = N / area[..., None]
    t = np.array([1.0, 0, 0]) - N[..., :1] * N; return P.reshape(-1, 3), (t / np.linalg.norm(t, axis=-1)[..., None]).reshape(-1, 3), area.ravel()


def test_a_heads_scales_are_one_size_and_as_long_as_wide_where_the_head_deepens():
    """read on in the body's rows they were tall thin shingles there (a sergeant major, 26 Dec)"""
    P, back, area = _dome(); s = 0.02; at = skin.head_places(P, s); h, i = skin.head_scales(P, at, back, s)
    assert 0.9 < area.sum() / len(at) / (0.82 * s * s) < 1.25                 # as dense as the body's rows
    front = P[:, 0] < 0.12; tall = []
    for k in np.unique(i[front]):
        q = i == k
        if q.sum() < 60: continue
        p = P[q] - P[q].mean(0); w = area[q] / area[q].sum(); c = (p * w[:, None]).T @ p; e = np.linalg.eigvalsh(c); tall.append(np.sqrt(e[2] / e[1]))
    assert len(tall) > 20 and np.median(tall) < 1.7


def test_a_heads_scale_lies_over_the_one_behind_it_and_leaves_no_gap():
    P, back, _ = _dome(); s = 0.02; at = skin.head_places(P, s); h, i = skin.head_scales(P, at, back, s); k = i.astype(int) - 1
    assert (np.linalg.norm(P - at[k], axis=1) < skin.HEAD_COVER * s).mean() > 0.995
    du = np.einsum('ij,ij->i', P - at[k], back) / s; assert np.corrcoef(du, h)[0, 1] > 0.9          # low at its front edge, high at its free one
    from scipy.spatial import cKDTree
    d, _ = cKDTree(at).query(at, k=2); assert d[:, 1].min() >= skin.HEAD_CLOSE * s * 0.999


def test_scales_of_two_tones_are_not_repainted_in_one():
    w = np.array([1., 1., .5]); assert np.allclose(skin.own_share(w), w) and np.allclose(skin.own_share(w, np.array([1., 0., .5])), [0, 1, .25])


def test_scaled_skin_begins_scale_by_scale():
    """coat/skin.whole_scales: where the scaled skin begins a scale is there or it is not, whole, and about as much skin is scaled as the soft share asks for; away from the edge nothing changes."""
    from creature_maker.coat import skin
    rng = np.random.default_rng(3); P = np.c_[rng.uniform(0, 0.2, 40000), rng.uniform(-0.05, 0.05, 40000), np.full(40000, 0.03)]; P[::2, 2] *= -1
    w = np.clip((P[:, 0] - 0.07) / 0.06, 0, 1); w = w * w * (3 - 2 * w); size = 0.01; ids = [np.floor((P[:, 0] + d) / size) * 100 + np.floor((P[:, 1] + 0.05) / size) for d in np.linspace(-0.0004, 0.0004, 16)]
    o = skin.whole_scales(w, ids, P); edge = (w > 0.01) & (w < 0.99)
    assert np.array_equal(o[~edge & ((w <= 0.004) | (w >= 0.996))], w[~edge & ((w <= 0.004) | (w >= 0.996))])
    assert ((o[edge] < 0.01) | (o[edge] > 0.99)).mean() > 0.85 and abs(o[edge].mean() - w[edge].mean()) < 0.06, (o[edge].mean(), w[edge].mean())
    core = skin.cell_ids(ids, P)[8]; same = [np.ptp(o[(core == c) & edge & (np.abs(np.mod(P[:, 0] / size, 1) - 0.5) < 0.4)]) for c in np.unique(core[edge]) if ((core == c) & edge).sum() > 20 and ((core == c) & ((w <= 0.004) | (w >= 0.996))).sum() == 0]
    assert len(same) > 40 and np.max(same) < 1e-9 and 0.2 < np.mean([(o[core == c].mean() > 0.5) for c in np.unique(core[edge])]) < 0.8
    assert np.array_equal(skin.whole_scales(np.ones(5), [np.zeros(5)], P[:5]), np.ones(5))


def test_no_speck_stands_on_the_gill_covers_free_edge():
    """maps.whole_off: a speck that reaches the rim is left out whole, soft edge and all; the others stay as they are."""
    from creature_maker.maps import whole_off
    n = 120; y, x = np.mgrid[:n, :n]; M = np.ones((n, n), bool); M[:3] = False; spot = lambda cx, cy, r: np.clip((r + 1.5 - np.hypot(x - cx, y - cy)) / 3, 0, 1)
    A, B = spot(60, 40, 6), spot(30, 80, 6); core = np.maximum(A, B)[M]; rim = (np.abs(x - 66) < 3)[M]
    o = np.zeros((n, n)); o[M] = whole_off(core, M, rim)
    assert (o * (A > 0)).max() == 0 and np.allclose(o * (B > 0), B * (B > 0)) and np.array_equal(whole_off(core, M, np.zeros(M.sum(), bool)), core)


def test_a_faces_scales_are_quieter_than_the_flanks_and_a_species_may_say_how_much():
    """Gary, 26 Dec, on the snapper: "tone the scales a little bit. More tasteful". Planted: up to then each scale of a head wore its own paint and lean at the flank's full strength."""
    N = ao_style.PROFILES['nemo']['near_skin']; f = skin.face_scales
    assert f({}, N)[1] < 0.6 and f({}, N)[0] < 0.8 and f({}, N)[0] > f({}, N)[1]
    assert f(dict(face=1.0), N) == (1.0, 1.0) and f(dict(face=0.0), N) == (0.0, 0.0) and f(None, {}) == (1.0, 1.0)      # (planted: no word on faces, full strength)


def test_a_fin_of_its_own_pigment_is_as_strong_under_the_belly_as_on_the_back():
    """a bluestripe snapper's belly fins are its strongest lemon; shaded like the belly they came out cream (26 Dec)"""
    from creature_maker.maps import on_fins
    box = lambda u, v: dict(UV=[[u, v], [u + .3, v], [u + .3, v + .3], [u, v + .3]]); fins = {'anal': box(.05, .05), 'pelvic_L': box(.5, .05), 'pelvic_R': box(.5, .05), 'caudal': box(.05, .5)}
    r, c = np.array([20, 20, 60, 90]), np.array([20, 65, 20, 90]); assert on_fins(fins, ('pelvic', 'caudal'), r, c, 100).tolist() == [False, True, True, False] and not on_fins(fins, (), r, c, 100).any()
    from creature_maker.ao_style import profile
    n = 4000; P = np.random.default_rng(0).uniform(-.05, .05, (n, 3)); K = dict(profile('nemo')['skin'], drift=0.0); c = skin.to_rgb(np.tile([84., -21., 82.], (n, 1))); below, whole = (np.median(skin.to_lab(skin.living(c, P, np.full(n, h), K)), 0) for h in (-1., 0.))
    assert np.hypot(*whole[1:]) > np.hypot(*below[1:]) + 4 and whole[0] < below[0] - 2          # (what the pale end takes from a strong yellow)


def test_skin_runs_on_past_the_edge_of_its_map():
    """the last texel of skin before the edge of its island leans as the skin beside it, not as the wall down to the bare texels (a hard line down every forehead)."""
    from creature_maker.maps import slopes
    y, x = np.mgrid[:40, :40].astype(float); ok = y < 25; H = np.where(ok, 0.5 + 0.01 * y + 0.002 * x, 0.0)
    gx, gy = slopes(H, ok, 10.0)
    assert np.allclose(gx[ok & (x > 0) & (x < 39)], 0.02, atol=1e-6) and np.allclose(gy[1:24], 0.1, atol=1e-6)
    assert np.abs(gy[24]).max() <= 0.1 + 1e-6 and np.abs(np.gradient(H, axis=0)[24] * 10).min() > 3      # (and the old way was a wall)


def test_the_line_round_a_stripe_is_one_line_at_two_texels_wide():
    # 26 Dec, a bluestripe snapper's cheek: a line laid by which texel of the stripe lies nearest jumped with the texels' own rows, dashes of ink along both sides
    t = 0.0006; y, x = np.mgrid[:70, :300]; P = np.stack([x.ravel() * t, y.ravel() * t + 0.1, np.full(x.size, 0.05)], -1); off = P[:, 1] - 0.121 - 0.0015 * np.sin(P[:, 0] * 30)
    core = 1 - skin.smooth(0.0039, 0.0051, np.abs(off)); a, r = skin.lace(P, core, np.zeros(len(P)), np.full(len(P), 0.5), np.zeros(len(P)), 0.02, {'lace': [0, 0]}, None, 0.003, 0.4, 0.3, (np.zeros(len(P)),))
    wide = r.reshape(x.shape)[y[:, 0] > 35].sum(0)[20:-20] * t; assert 0.0015 < wide.mean() < 0.004 and np.abs(np.diff(wide)).max() < 0.12 * wide.mean(), (wide.mean(), np.abs(np.diff(wide)).max())


def test_a_bare_silver_head_shimmers_scale_by_scale_and_not_as_a_woven_cloth():
    # 26 Dec, blind judges 22 and 23 on the sergeant major: "a faint woven grid" over cheek and brow: a few plane waves crossing, a quarter up and down on a mirror
    x, y = np.meshgrid(np.arange(0, 0.3, 0.0012), np.arange(0, 0.15, 0.0012)); P = np.c_[x.ravel(), y.ravel(), np.full(x.size, 0.05)]; n = len(P); one = np.ones(n)
    ids = (np.floor(P[:, 0] / 0.012) * 100 + np.floor(P[:, 1] / 0.012)); where = np.arange(n)[P[:, 0] < 0.2]
    b = skin.face_plates([(np.full(len(where), 0.6), where, [ids[where]], 0.012, False)], n); assert np.abs(b[P[:, 0] >= 0.2]).max() == 0 and np.abs(b).max() <= 0.6
    assert max(b[ids == k].std() for k in np.unique(ids[where])[:60]) < 1e-9 and np.unique(b[where].round(6)).size > 100      # one tone to a scale, no two alike
    K_ = dict(back=0.5, belly=0.5, uneven=0.5); m = skin.shine(P, K_, one, ids, 0 * one, one, 0.02, bare=b); old = skin.shine(P, K_, one, ids, 0 * one, one, 0.02)
    peak = lambda v: (lambda F: F.max() / F.sum())(np.abs(np.fft.rfft2((v - v.mean()).reshape(x.shape))) ** 2); assert peak(m) < 0.5 * peak(old), (peak(m), peak(old))      # (planted: the waves' few sharp lines)


def test_a_layers_marks_can_stand_in_clumps():
    """26 Dec, blind judge 24 on the bluefin trevally: blue specks spread as evenly as confetti; living ones wear them in ragged groups with bare skin between (record layer clump: [size, share])."""
    r = np.random.default_rng(3); P = np.c_[r.uniform(0.2, 0.9, 40000), r.uniform(-0.1, 0.1, 40000), np.where(r.random(40000) > 0.5, 0.05, -0.05)]
    w = skin.clumps(P, 0.032, 0.24, seed=11); assert abs(w.mean() - 0.24) < 0.03 and (w > 0.98).mean() > 0.15 and (w < 0.02).mean() > 0.6
    from scipy.spatial import cKDTree
    near = lambda d: np.mean([abs(w[i] - w[j]) for i, j in list(cKDTree(P).query_pairs(d))[:20000]]); far = np.abs(w - w[r.permutation(len(w))]).mean(); assert near(0.002) < 0.3 * far      # groups, not grains
    L, R = P[:, 2] > 0, P[:, 2] < 0; q = cKDTree(P[R][:, :2]).query(P[L][:, :2])[1]; assert abs(np.corrcoef(w[L], w[R][q])[0, 1]) < 0.3      # each side its own


def test_the_muscle_under_the_skin_shows_by_the_species_share():
    """26 Dec: pale zigzags ran up a trevally's dark back and a snapper's yellow flank, the sheets between blocks of muscle; living ones' pigment hides them (record.style.flesh)."""
    K = AO.profile('nemo')['skin'] if 'AO' in globals() else __import__('creature_maker.ao_style', fromlist=['x']).profile('nemo')['skin']
    assert skin.of_species(K, {})['flesh'] == K['flesh'] and skin.of_species(K, {'flesh': 0.2})['flesh'] == 0.2 * K['flesh'] and skin.of_species(K, {'flesh': 0.2})['vein'] == K['vein']


def test_a_shade_round_a_mark_keeps_its_strength_where_every_scale_wears_its_own_paint():
    """a line of 60 % ink came out at 36 % once each scale took one colour, and the line along a snapper's blue was a row of bristles (blind judge 25, 26 Dec)"""
    t = 0.0006; y, x = np.mgrid[:80, :200]; P = np.stack([x.ravel() * t, y.ravel() * t, np.full(x.size, 0.05)], -1); ink = np.where(np.abs(P[:, 1] - 0.024) < 0.002, 0.6, 0.0); gold, dark = np.array([0.6, 0.45, 0.05]), np.array([0.02, 0.01, 0.03])
    col = gold * (1 - ink)[:, None] + dark * ink[:, None]; ids = [np.floor(P[:, 0] / 0.01) * 100 + np.floor(P[:, 1] / 0.01)]; q = skin.own_paint(col, P, ids, 0.01, hard=ink)
    assert np.abs(q[ink > 0] - col[ink > 0]).max() < 0.02 and np.abs(q[ink == 0] - gold).max() < 0.02      # (planted: 0.36 of ink would be 0.14 off)


def test_flecks_are_whole_scales_in_ragged_groups():
    """record layer `flecks` (26 Dec, the bluefin trevally's blue: grown as spots of a scale's size it ran together to flat splashes): every scale wears it whole or not at all, they stand in groups with bare skin between,
    none where the zone is nought, and the two sides of the fish differ. Planted: the same number of scales strewn evenly has far less in groups."""
    from creature_maker.coat import skin
    n = 700; X, Y = np.meshgrid(np.linspace(0, 0.6, n), np.linspace(0, 0.2, n // 3)); z = np.where(X.ravel() < 0.5, 1.0, 0.0); rec = dict(size=0.006, group=[0.02, 0.3], fill=0.65, stray=0.02)
    P = np.c_[X.ravel(), Y.ravel(), np.full(X.size, 0.1)]; look = lambda P_, r, s=3: skin.flecks(P_, P_[:, 0], P_[:, 1], z, r, 0.6 / n, s).reshape(X.shape)
    k = look(P, rec); share = k.mean() / (z.mean()); assert 0.1 < share < 0.35 and k.reshape(-1)[z == 0].max() < 0.3
    assert np.mean((k > 0.05) & (k < 0.95)) < 0.35 * share, 'scales half worn'
    from scipy.ndimage import uniform_filter
    lumpy = lambda a: float(np.std(uniform_filter(a[:, :int(0.48 / 0.6 * n)], 25))); even = look(P, dict(rec, fill=share, stray=share)); assert lumpy(k) > 1.5 * lumpy(even)
    assert np.abs(look(P * [1, 1, -1], rec) - k).mean() > 0.5 * share


def test_bare_flecks_are_round_on_a_steep_forehead():
    """record layer `flecks` with `bare` (blind judge 28, 27 Dec: a trevally's specks were dashes on its forehead): the rows of scales are laid along and round the body, and on skin that climbs at 70 degrees
    a step along the body is three steps on the skin. Planted: the same specks without the word."""
    from creature_maker.coat import skin
    from scipy.ndimage import label, find_objects
    n = 420; T, W = np.meshgrid(np.linspace(0, 0.14, n), np.linspace(0.02, 0.16, n)); a = np.radians(70); P = np.c_[0.05 + T.ravel() * np.cos(a), T.ravel() * np.sin(a), W.ravel()]; z = np.ones(len(P))
    def drawn_out(rec):
        k = skin.flecks(P, P[:, 0], W.ravel(), z, rec, 0.14 / n).reshape(T.shape) > 0.5; o = [q for q in find_objects(label(k)[0]) if q[0].start > 0 and q[1].start > 0 and q[0].stop < n and q[1].stop < n]; assert len(o) > 8
        return float(np.median([(q[1].stop - q[1].start) / (q[0].stop - q[0].start) for q in o]))
    rec = dict(size=0.006, group=[0.05, 0.5], fill=0.16, stray=0.12); assert drawn_out(dict(rec, bare=True)) < 1.35 and drawn_out(rec) > 1.9
    k = skin.flecks(np.c_[T.ravel(), W.ravel(), 0 * T.ravel()], T.ravel(), W.ravel(), z, dict(rec, bare=True), 0.14 / n).reshape(T.shape) > 0.5; L = label(k)[0]; full = [float((L[q] == i + 1).mean()) for i, q in enumerate(find_objects(L)) if (L == i + 1).sum() > 40]
    assert np.median(full) > 0.7 and np.std([np.sqrt((L == i + 1).sum()) for i in range(L.max())]) > 1.5          # a disc fills 0.79 of its box, a cut cell of skin about 0.6; and no two alike in size
    P = np.c_[T.ravel(), W.ravel(), 0 * T.ravel()]      # (record flecks.vary: some black, some faint, not one stamp; blind judge, 27 Dec)
    def dark(**w): k = skin.flecks(P, T.ravel(), W.ravel(), z, dict(size=0.008, group=[0.05, 1.0], fill=0.12, stray=0.12, bare=True, **w), 0.14 / n).reshape(T.shape); L = label(k > 0.05)[0]; return np.array([k[L == i + 1].max() for i in range(L.max())])
    assert np.std(dark(vary=1.0)) > np.std(dark()) + 0.1 and np.percentile(dark(vary=1.0), 90) > 0.85 and dark(vary=1.0).min() > 0.1


def test_a_new_colour_grows_no_mark_again(tmp_path, monkeypatch):
    """coat/grown.grow keeps each layer's pattern by what the solver was told of it: a mark in another colour, or a neighbour that changed, is read back; only the changed layer grows"""
    import json, shutil, types
    from creature_maker.coat import grown
    from creature_maker.form import Form
    from creature_maker.record import adapt
    if shutil.which('node') is None: pytest.skip('node not installed (grown coat solver)')
    rec = adapt(os.path.join(os.path.dirname(__file__), '..', '..', 'tracer', 'tests', 'data', 'trevally_record.json')); form = Form(rec); P = np.random.default_rng(1).random((40, 3)); asked = []
    def solver(cmd, **_):
        i = int(cmd[-1]); L = json.load(open(cmd[-3]))['layers'][i]; asked.append(L['seed']); assert not {'lab', 'ring_lab', 'heart'} & set(L)
        np.full(2 * len(P), L['seed'] / 10, np.float32).tofile(cmd[-2]); json.dump(dict(layers=[dict(cls='bars', cells=None, ringCells=None, ring=True, ms=1, info=None)], notes=[f"n{L['seed']}"]), open(cmd[-2] + '.json', 'w'))
        return types.SimpleNamespace(returncode=0, stderr='')
    monkeypatch.setattr(grown.subprocess, 'run', solver); tri = (np.eye(3), np.array([[0, 1, 2]])); run = lambda *L: grown.grow([dict(seed=s, lab=c, ring_lab=c, heart=dict(lab=c), size_SL=w) for s, c, w in L], *tri, P, form, None, rec, cache=str(tmp_path))
    a = run((1, [50, 0, 0], .01), (2, [50, 0, 0], .01)); assert sorted(asked) == [1, 2] and [q['core'][0].round(3) for q in a] == [.1, .2]
    asked.clear(); b = run((1, [80, 9, 9], .01), (2, [20, 0, 0], .02)); assert asked == [2] and [q['core'][0].round(3) for q in b] == [.1, .2]
    asked.clear(); c = run((2, [20, 5, 0], .01)); assert asked == [] and c[0]['ring'][0].round(3) == .2


def test_a_band_runs_on_only_over_a_fin_that_is_rooted_in_it():
    """27 Dec: the last rays of a clownfish's back fin lean over the white band of its stalk, whose dark line lay scribbled over the fin's rim."""
    from creature_maker import fins as F
    root = np.c_[np.linspace(0.4, 0.86, 24), np.full(24, 0.2)]; box = lambda a, b: np.array([[a, -0.4], [b, -0.4], [b, 0.4], [a, 0.4]])
    assert F._stands_in(root, box(0.46, 0.62)) and not F._stands_in(root, box(0.90, 1.0)) and not F._stands_in(root, box(0.85, 1.0)) and F._stands_in(root, box(0.78, 0.9))
    # (a mark drawn on the fin alone, beside the body, is the fin's own wherever it lies: a threadfin butterflyfish's eye spot and rim at the free corner of its back fin were dropped with the leaning bands)
    body = type('B', (), dict(XEND=1.0, TOP=staticmethod(lambda x: 0 * x + 0.2), BOT=staticmethod(lambda x: 0 * x - 0.2))); at = lambda y: np.array([[0.9, y], [1.0, y], [1.0, y + 0.1], [0.9, y + 0.1]]); assert F._off_body(body, at(0.25)) and not F._off_body(body, at(0.05)) and not F._off_body(body, at(0.15))


def test_a_field_of_bare_skin_strays_little_from_the_coat_round_it():
    """27 Dec: a snapper's pale lips turn to slate within one field of its bare snout, and whole fields of lip stood in the slate as warts. Planted: the same skin as scales, which do meet scale by scale."""
    from creature_maker.coat import skin
    r = np.random.default_rng(3); P = np.c_[r.uniform(0, 0.1, 20000), r.uniform(0, 0.1, 20000), np.zeros(20000)]; w = np.clip((P[:, 0] - 0.045) / 0.01, 0, 1)[:, None]; col = np.array([[0.6, 0.45, 0.45]]) * (1 - w) + np.array([[0.05, 0.09, 0.2]]) * w
    ids = [np.floor(P[:, 0] / 0.01) * 100 + np.floor(P[:, 1] / 0.01)]; far = lambda b: float(np.percentile(np.linalg.norm(skin.own_paint(col, P, ids, 0.01, bare=b) - col, axis=1) / np.linalg.norm(col, axis=1), 99))
    assert far(True) < 0.101 and far(False) > 0.4, (far(True), far(False))


def test_a_dull_fin_keeps_to_its_one_colour():
    """what mottles a body's coat lies under scales: a fin has none (skin.fin_tone). Planted: the layers as they fall on a body."""
    n = 3000; r = np.random.default_rng(3); P = np.stack([r.uniform(0, 0.08, n), r.uniform(-0.06, 0.06, n), np.zeros(n)], -1); own = skin.to_rgb(np.tile([60.0, -4.0, -18.0], (n, 1)))
    T = np.full(n, 0.6)
    raw = skin.layers(own, P, np.zeros(n), K, T, np.zeros(n)); spread = lambda c: float(np.std(skin.to_lab(c)[:, 1:] @ np.array([18.0, -4.0]) / np.hypot(18.0, 4.0)))      # (across its own hue; 1 is about the least an eye tells apart)
    assert spread(raw) > 3.0 > 1.0 > spread(skin.fin_tone(own, raw)), (spread(raw), spread(skin.fin_tone(own, raw)))
    gold = skin.to_rgb(np.tile([75.0, 5.0, 70.0], (n, 1))); g2 = skin.layers(gold, P, np.zeros(n), K, T, np.zeros(n)); assert np.abs(skin.to_lab(skin.fin_tone(gold, g2)) - skin.to_lab(g2)).max() < 0.1      # (a strong pigment is held elsewhere: keep_hue)


def test_a_mark_on_the_brow_is_laid_from_above(tmp_path):
    """prepattern above (28 Dec, Gary: "Fish should have front view checks"): stripes up a squirrelfish's forehead, placed by their height from the side, swerved out over its eyes. Outlines drawn from
    above, [[s, z], ...], run as straight as they are drawn whatever the brow does under them, on both sides, and never on the belly."""
    import json, os, shutil, subprocess, pytest
    if shutil.which('node') is None: pytest.skip('node not installed (grown coat solver)')
    from creature_maker.coat import grown as GC
    a = np.linspace(-np.pi, np.pi, 65)[:-1]; X = np.linspace(20, 60, 61); wide = lambda x: 6 + 2.5 * np.exp(-((x - 40) / 5) ** 2)      # (a body that swells over the eye)
    at = lambda x, t: np.c_[x, 8 * np.sin(t), wide(x) * np.cos(t)]; x, t = np.meshgrid(X, a, indexing='ij'); V = at(x.ravel(), t.ravel()); n = len(a)
    F = [[i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j] for i in range(60) for j in range(n)]
    S = np.linspace(.27, .53, 27); Z = np.linspace(-.05, .05, 101); s, z = np.meshgrid(S, Z, indexing='ij'); up = np.c_[100 * s.ravel(), 8 * np.sqrt(1 - (100 * z.ravel() / wide(100 * s.ravel())) ** 2), 100 * z.ravel()]
    stripe = [[.25 + .02 * i, .022] for i in range(16)] + [[.55 - .02 * i, .012] for i in range(16)]; line = [[.25 + .02 * i, .003] for i in range(16)] + [[.55 - .02 * i, -.003] for i in range(16)]
    js = tmp_path / 'b.js'; js.write_text('''const GR = require(process.argv[2]), J = JSON.parse(require("fs").readFileSync(process.argv[3], "utf8"));
const L = { kind: "grown", express: "soft", class: "bars", spacing_SL: 0.06, soft: 0.12, areas: false, growth: { span: 1 }, zone: { s: [-0.05, 1.2], region: "body", h_bottom: -1.3, h_top: 1.3, soft_h: 0.05 },
  prepattern: { bars_s: [0.4, 0.41], bars_w: [0.3, 0.3], strength: [1, 1], outlines: J.O, above: true, lines_hold: 1, field_iters: 200, lines_edge: 0 } };
const r = GR.layer(L, { m: { V: J.V, F: J.F }, faceLab: () => 1, solveLab: lb => lb, PV: J.PV, sampleLab: () => 1, extAt: () => ({ yc: 0, up: 8, lo: 8 }),
  arcAt: null, SL: 100, llF: null, notes: [], lm: () => 0.2, eye: null, plan: null, planRegions: false });
require("fs").writeFileSync(process.argv[4], JSON.stringify(Array.from(r.core)));''')
    jf, of = tmp_path / 'j.json', tmp_path / 'o.json'; json.dump(dict(V=V.tolist(), F=F, PV=np.r_[up, up * [1, -1, 1]].tolist(), O=[stripe, line]), open(jf, 'w'))
    subprocess.run(['node', str(js), os.path.join(os.path.dirname(GC.__file__), 'grow_rd.js'), str(jf), str(of)], check=True)
    c = np.array(json.load(open(of))).reshape(2, 27, 101); d = abs(Z); on = ((d > .0145) & (d < .0195)) | (d < .001); off = ((d > .006) & (d < .009)) | (d > .025)
    assert c[0][:, on].min() > .9 and c[0][:, off].max() < .1, (c[0][:, on].min(), c[0][:, off].max())
    assert c[1].max() < 1e-6      # none on the belly


def test_a_reader_draws_a_brow_from_above():
    """living.json marks_seen `above`: kept as drawn, never run on over a fin, and left out of the flat side view"""
    import sys, os
    sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', '..', 'tracer')); from species_tracer import read_coat as RC
    LV = dict(top=[[0, .1], [1, .1]], bot=[[0, -.1], [1, -.1]], marks_seen=[dict(name='a', lab=[80, 0, 0], fins=True, above=[[[.05, .02], [.3, .02], [.3, .01], [.05, .01]]], **{'from': 'x'})])
    m, = RC.by_eye(LV, []); o = np.array(m['prepattern']['outlines'][0]); assert m['prepattern']['above'] is True and not m['run_on'] and o[:, 1].min() == .01 and o[:, 1].max() == .02 and [.3, .02] in o.tolist()


def test_the_brows_colour_runs_down_to_the_mouth():
    from creature_maker.maps import over_mouth, LIP_TOP, LIP_PAST
    line = [[0.0, 0.01], [0.15, -0.045]]; y = lambda x: 0.01 - 0.055 / 0.15 * x
    P = lambda x, d: np.array([[x, y(x) + d, 0.0]]); hd = np.array([-0.3])
    assert over_mouth(hd, P(0.03, 0.017), line, 1.0)[0] == LIP_TOP and over_mouth(hd, P(0.03, -0.001), line, 1.0)[0] == -0.3      # whole over the upper jaw, nothing under the lips' line
    assert over_mouth(hd, P(0.15 + LIP_PAST[1], 0.04), line, 1.0)[0] == -0.3 and over_mouth(np.array([0.9]), P(0.03, 0.04), line, 1.0)[0] == 0.9      # the cheek behind the corner and the brow as they were
    x = np.linspace(0.001, 0.3, 400); q = over_mouth(np.full(400, -0.3), np.stack([x, y(x) + 0.04, 0 * x], 1), line, 1.0); assert np.abs(np.diff(q)).max() < 0.01      # no upright line at the corner
    assert np.allclose(over_mouth(hd, P(0.08, 0.02), line, 0.0), hd)


def test_a_lateral_line_runs_where_the_record_says():
    """record scales.grow.lateral_line.path_SL: the line (and a jack's scutes on it) lie on the species' own course, on both sides of it the distance grows; without one the old course stays"""
    import numpy as np
    from creature_maker import maps
    x = np.array([0.3, 0.6, 0.6, 0.9]); SC = dict(ll_frac=0.35, ll_path=[[0.3, 0.4], [0.6, 0.0], [1.0, 0.0]])
    off = maps.line_off(SC, x, None, None, np.array([0.4, 0.0, -0.5, 0.25]), np.full(4, 0.2))
    assert np.allclose(off, [0.0, 0.0, 0.1, -0.05])
    assert np.allclose(maps.line_off(dict(ll_frac=0.35), np.array([0.5, 0.95]), np.array([0.35, 0.56]), np.array([0.5, 0.2])), 0.0)
