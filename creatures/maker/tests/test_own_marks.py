"""Every fish its own marks (engine fish/creature_school.gdshader, who_*): a mark is made wider or thinner by drawing the map along, outline and all. A copy of
that step in numpy on a small coat, with the shader's own number; the shader itself is seen in the game (tools/fish_close.gd)."""
import os, re
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates

SHADER = os.path.join(os.path.dirname(__file__), '../../../engine/godot/fish/creature_school.gdshader')
GROUND, MARK, LINE = np.array([0.895, 0.187, 0.013]), np.array([0.80, 0.80, 0.78]), np.array([0.013, 0.008, 0.005])      # the clownfish's orange, white and black (linear)


def coat(half, line=6, n=240):
    """a band 2 x half wide with a dark line on each side."""
    x = np.abs(np.mgrid[0:n, 0:n][1] - n / 2 + 0.5); c = np.where((x < half)[..., None], MARK, np.where((x < half + line)[..., None], LINE, GROUND))
    return np.stack([gaussian_filter(c[..., k], 0.7) for k in range(3)], -1)


def slope(c, half):
    way = MARK - GROUND; lod = np.log2(2 * half); h = 0.5 * 2 ** lod; k = sum(gaussian_filter(c[..., i] - GROUND[i], 0.45 * 2 ** lod) * way[i] for i in range(3)) / (way @ way)
    yy, xx = np.mgrid[0:len(c), 0:len(c)].astype(float); at = lambda dx, dy: map_coordinates(k, [yy + dy, xx + dx], order=1, mode='nearest'); a, b, e, f = at(h, h), at(-h, -h), at(h, -h), at(-h, h)
    return xx, yy, 0.5 * (a + e - b - f), 0.5 * (a + f - b - e), k


def drawn(c, half, w, draw):
    xx, yy, gx, gy, _ = slope(c, half); X, Y = xx + gx * w * draw * half, yy + gy * w * draw * half
    return np.stack([map_coordinates(c[..., i], [Y, X], order=1, mode='nearest') for i in range(3)], -1), np.diff(X, axis=1).min()


def strange(c, own):
    """how far the coat's strangest colour lies from every colour the species has, or has between two neighbouring points."""
    r = own[len(own) // 2]; t = np.linspace(0, 1, 9)[:, None, None]; pal = (r[:-1] * (1 - t) + r[1:] * t).reshape(-1, 3)
    q = np.unique(c.reshape(-1, 3).round(3), axis=0); return max(float(np.linalg.norm(pal - v, axis=1).min()) for v in q)


def white(c): return float((c.min(-1) > 0.4)[len(c) // 2].sum())


def test_a_mark_grows_and_shrinks_with_its_outline():
    draw = float(re.search(r'const float WHO_DRAW = ([\d.]+)', open(SHADER).read()).group(1))
    for half in (15, 32):
        c = coat(half); wide, s1 = drawn(c, half, 0.22, draw); thin, s2 = drawn(c, half, -0.30, draw)
        assert white(wide) > white(c) + 0.15 * half and white(thin) < white(c) - 0.15 * half, (white(thin), white(c), white(wide))
        assert strange(wide, c) < 0.06 and strange(thin, c) < 0.06 and min(s1, s2) > 0.45      # only the species' own colours, and the map is nowhere drawn together by more than half
        assert all((v.max(-1) < 0.25)[120, side].sum() >= 3 for v in (wide, thin) for side in (slice(0, 120), slice(120, 240)))      # the dark line is there on both sides, at least half as wide
    # planted: the step before it, which recoloured the strip between the old edge and the new one (a teal line inside the clownfish's black one)
    half = 32; c = coat(half); k = slope(c, half)[4]; ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1)); way = MARK - GROUND
    own = np.clip((c - GROUND) @ way / (way @ way), 0, 1.2); to = np.maximum(own, ss(0.4, 0.6, k + 0.22) * (1 - ss(0.55, 0.75, k))); assert strange(c + way * (to - own)[..., None], c) > 0.2
    assert drawn(coat(8, 2), 8, 0.22, 3 * draw)[1] < 0.2 or drawn(coat(8, 2), 8, -0.30, 3 * draw)[1] < 0.2      # planted: drawn three times as far


def test_a_mark_stands_still_where_a_back_fin_grows_out_of_it():
    """the shift of a fish's own marks dies away toward the middle of its back: a back fin wears them as painted, and a clownfish's black edge was swept along the fin's low foot between the two (29 Dec)."""
    text = open(SHADER).read(); free = [float(v) for v in re.search(r'const vec2 WHO_FREE = vec2\(([\d.]+), ([\d.]+)\)', text).groups()]; ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
    shift, foot, line = 0.017, 0.018, 0.004      # body lengths: as far as a clownfish's band was seen to move; how far from the middle its back fin's foot reaches at the widest; how wide the band's black edge is
    assert shift * ss(*free, foot) < 0.4 * line and shift * ss(*free, 0.06) > 0.9 * shift      # skin and fin agree where they meet, and on the flank each fish still has its own
    z = np.linspace(0, 0.08, 400); assert np.abs(np.gradient(shift * ss(*free, z), z)).max() < 0.8      # ... and the edge bends there, it does not break
    code = re.sub(r'//[^\n]*', '', text); assert len(re.findall(r'\bwho_free\b', code)) == 4, 'the shift along the body, the one on a fin and the width all die away'
    assert shift * ss(-1.0, 0.0, foot) > 2 * line      # planted: free everywhere, as it was


def _flank(n=360):
    x, y = np.meshgrid(np.linspace(0.3, 0.8, n), np.linspace(-0.15, 0.15, int(n * 0.6))); return np.c_[x.ravel(), y.ravel(), np.full(x.size, 0.05)], x.shape


def test_a_marks_pigment_lies_in_cells_dense_or_thin():
    # (Gary, 26 Dec, on a Moorish idol and a triggerfish of flat black shapes: "does not look grown")
    from creature_maker.coat import pigment as K, skin as S
    P, sh = _flank(); bar = (np.abs(P[:, 1]) < 0.03).astype(float); H = K.Hide(P); a, c = K.lay(bar, [9.0, 0, 1], H, 0, dict(thin=[[0.75, 0.0, 0.1, 0.9]])); L = S.to_lab(c); A = a.reshape(sh)
    rows = (A > 0.5).sum(0)[: sh[1] // 2]
    assert rows.std() > 0.7 and abs(rows.mean() - 0.06 / 0.3 * sh[0]) < 3          # its edge is toothed, and it is as wide as it was read
    dense, thin = (P[:, 0] < 0.55) & (np.abs(P[:, 1]) < 0.02), (P[:, 0] > 0.72) & (P[:, 0] < 0.78) & (np.abs(P[:, 1]) < 0.02)
    assert a[dense].mean() > 0.97 and L[dense, 0].mean() < 14 and L[dense, 0].std() > 1.0          # black at its heart, and no two cells alike
    assert L[thin, 0].mean() > L[dense, 0].mean() + 20 and L[thin, 2].mean() > 12 and a[thin].mean() < 0.9          # brown and ochre, and the coat shows through, where it runs out


def test_a_clean_mark_keeps_its_drawn_edge_and_its_living_tones():
    # (Gary, 27 Dec, on a Moorish idol's bands and the line under its cheek, toothed cell by cell: "Can be cleaner")
    from creature_maker.coat import pigment as K, skin as S
    P, sh = _flank(); bar = (np.abs(P[:, 1]) < 0.03).astype(float); H = K.Hide(P); a, c = K.lay(bar, [9.0, 0, 1], H, 0, dict(clean=True)); t, own = K.lay(bar, [9.0, 0, 1], H, 0, {})
    assert np.array_equal(a, bar) and np.abs(t - bar).max() > 0.3          # its edge is the drawn one; without the word cells tooth it
    assert np.array_equal(c, own) and S.to_lab(c[bar > 0])[:, 0].std() > 1.0          # and no two cells inside are alike, as before
    thin = K.lay(bar, [60.0, 0, 1], H, 0, dict(clean=True, thin=[[0.75, 0.0, 0.1, 0.9]]))[0]; near = (np.abs(P[:, 0] - 0.75) < 0.01) & (np.abs(P[:, 1]) < 0.01); assert thin[near].mean() < 0.4          # where the record says it runs thin it still does


def test_calm_pigment_and_no_word_leave_a_mark_as_it_was():
    from creature_maker.coat import grown as G, pigment as K, skin as S
    P, _ = _flank(120); H = K.Hide(P); bar = (np.abs(P[:, 1]) < 0.03).astype(float); a, c = K.lay(bar, [60.0, 10, 40], H, 0, dict(calm=1.0)); assert S.to_lab(c)[:, 0].std() < 1e-6
    col = np.full((len(P), 3), 0.5); L = dict(lab=[60.0, 10, 40], cells={}, name='x'); g = dict(core=bar, ring=None, cells={}, ringCells=None, cls='bars'); one = G.paint(col, [g], None, P, [L]); two = G.paint(col, [dict(g, own_rgb=np.repeat(S.to_rgb(np.array([[60.0, 10, 40]])), len(P), 0))], None, P, [L]); assert np.allclose(one, two, atol=2e-3)


def test_the_line_round_a_mark_swells_and_thins_and_frays_outward():
    # (three close photos of living clownfish, 26 Dec: an even line round a band reads as drawn)
    from creature_maker.coat import pigment as K
    P, sh = _flank(); bar = (np.abs(P[:, 1]) < 0.03).astype(float); H = K.Hide(P); r = K.rim(bar, 0.008, H); up = (r.reshape(sh)[sh[0] // 2:] > 0.5).sum(0) * 0.3 / sh[0]
    assert 0.005 < up.mean() < 0.012 and up.std() > 0.15 * up.mean() and r[np.abs(P[:, 1]) < 0.025].max() < 0.05 and r[np.abs(P[:, 1]) > 0.06].max() < 0.05
    even = K.rim(bar, 0.008, H, dict(calm=1.0)); e = (even.reshape(sh)[sh[0] // 2:] > 0.5).sum(0); assert e.std() < 1


def test_a_living_mark_keeps_its_heart():
    # (the close fish thread, 26 Dec: a mark with both words lost its heart, and with it a sergeant major's blue rim and a clownfish's white middle)
    from creature_maker.coat import grown as G, pigment as K, skin as S
    P, sh = _flank(240); bar = (np.abs(P[:, 1]) < 0.04).astype(float); H = K.Hide(P); a, own = K.lay(bar, [40.0, 0, -30], H); L = dict(lab=[40.0, 0, -30], heart=dict(lab=[90.0, 0, 0], rim_SL=0.01), express='hard')
    g = dict(core=a, ring=None, cells=[], ringCells=None, cls='bars', own_rgb=own); c = S.to_lab(G.paint(np.full((len(P), 3), 0.5), [g], None, P, [L])); mid, rim = np.abs(P[:, 1]) < 0.02, (np.abs(P[:, 1]) > 0.034) & (np.abs(P[:, 1]) < 0.037)
    assert c[mid, 0].mean() > 85 and c[mid, 0].std() > 0.5 and c[rim, 0].mean() < 60 and c[rim, 2].mean() < -12


def test_a_heart_in_patches_goes_scale_by_scale_and_up_the_back():
    # (blind judge 28, 27 Dec: a sergeant major's bar, black in the middle with an even blue rim, was an airbrushed glow; living ones are blue plates that go black in ragged patches, more so up the back)
    from creature_maker.coat import grown as G, skin as S
    P, sh = _flank(240); bar = (np.abs(P[:, 0] - 0.55) < 0.1).astype(float); ids = np.floor(P[:, 0] / 0.02) * 1000 + np.floor((P[:, 1] + 1) / 0.02); blue, black = [40.0, 0, -30], [10.0, 0, 0]
    def L_of(heart, sub=None): return S.to_lab(G.paint(np.full((len(P), 3), 0.5), [dict(core=bar, ring=None, cells=[], ringCells=None, cls='bars', ids=sub)], None, P, [dict(lab=blue, heart=dict(lab=black, **heart), express='hard')]))[:, 0]
    a = L_of(dict(patch=0.05, up=0.5), [ids, ids]); on = bar > 0.5; u, k = np.unique(ids[on], return_inverse=True); n = np.bincount(k); m = np.bincount(k, a[on]) / n
    assert np.sqrt(np.maximum(np.bincount(k, a[on] ** 2) / n - m ** 2, 0)).max() < 0.05                                  # one scale, one value
    assert (m < 16).mean() > 0.15 and (m > 34).mean() > 0.15 and ((m > 16) & (m < 34)).mean() < 0.65                      # black plates and blue ones
    assert a[on & (P[:, 1] > 0.08)].mean() < a[on & (P[:, 1] < -0.08)].mean() - 4                                         # darker up the back
    x = np.abs(P[:, 0] - 0.55); assert abs(a[on & (x > 0.08)].mean() - a[on & (x < 0.03)].mean()) < 9                       # and no rim along its sides
    f = L_of(dict(patch=0.05)); assert f[on].std() > 3                                                                    # a fin has no scales: the drift alone
    assert (a[~on] == a[~on][0]).all()


def test_a_heart_that_melts_on_the_way_down_makes_no_chequers():
    # (blind judges 28 and 29, 27 Dec: black and blue plates side by side were a patchwork of tiles; on living sergeant majors the black of the back turns into blue over the flank, one scale like the next)
    from creature_maker.coat import grown as G, skin as S
    P, sh = _flank(240); bar = (np.abs(P[:, 0] - 0.55) < 0.1).astype(float); ids = np.floor(P[:, 0] / 0.02) * 1000 + np.floor((P[:, 1] + 1) / 0.02); hs = P[:, 1] / 0.15; blue, black = [40.0, 0, -30], [10.0, 0, 0]
    def L_of(heart, hs=hs): return S.to_lab(G.paint(np.full((len(P), 3), 0.5), [dict(core=bar, ring=None, cells=[], ringCells=None, cls='bars', ids=[ids, ids], hs=hs)], None, P, [dict(lab=blue, heart=dict(lab=black, **heart), express='hard')]))[:, 0]
    on = bar > 0.5; u, k = np.unique(ids[on], return_inverse=True); n = np.bincount(k); mean = lambda a: np.bincount(k, a[on]) / n; y, x = mean(P[:, 1]), mean(P[:, 0]); level = np.abs(y) < 0.012
    a, b = mean(L_of(dict(down=[-0.6, 0.6]))), mean(L_of(dict(patch=0.05, up=0.5))); assert a[y > 0.12].mean() < 14 < 36 < a[y < -0.12].mean()
    assert a[level].std() < 0.6 * b[level].std() and a[level].std() > 0.5                                                 # scales at one height are near one tone, not one tone
    f = L_of(dict(down=[-0.6, 0.6]), None); assert abs(f[on].mean() - 25) < 6 and f[on].std() < 0.1                       # a fin has no height on the flank: half way


def test_pale_seams_lie_between_scales_where_the_record_says():
    # (Gary, 27 Dec, on the triggerfish: "Better, but not there yet"; a living one's yellow stripe is netted in lemon)
    from creature_maker.coat import pigment as K, skin as S
    P, sh = _flank(240); plate = np.clip(np.abs(((P[:, 0] / 0.02) % 1) - 0.5) * 4, 0, 1); col = np.repeat(S.to_rgb(np.array([[70.0, 10, 70]])), len(P), 0)
    d = S.to_lab(K.seams(col, plate, P, dict(lab=[93, -3, 4], at=[[0.4, 0.0, 0.08, 0.8]])))[:, 0] - 70; near, seam = (np.abs(P[:, 0] - 0.4) < 0.03) & (np.abs(P[:, 1]) < 0.03), plate < 0.1
    assert d[near & seam].mean() > 4 and np.abs(d[plate > 0.5]).max() < 0.01 and np.abs(d[P[:, 0] > 0.65]).max() < 0.1
    black = np.repeat(S.to_rgb(np.array([[8.0, 1, 1]])), len(P), 0); assert np.abs(K.seams(black, plate, P, dict(lab=[93, -3, 4], much=1.0)) - black).max() < 1e-6


def test_a_mark_may_say_how_much_halo_it_has():
    from creature_maker.coat import pigment as K, skin as S
    P, sh = _flank(240); y = np.abs(P[:, 1]); soft = np.clip((0.08 - y) / 0.05, 0, 1); H = K.Hide(P); edge = (y > 0.06) & (y < 0.07)
    on, off = (S.to_lab(K.lay(soft, [6.0, 0, 0], H, 0.02, w)[1])[edge, 0].mean() for w in ({}, dict(halo=0)))
    assert on > off + 10
