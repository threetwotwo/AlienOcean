"""The skin runs out onto a fin's root scale for scale (cage/near_fins.root_skin): where the sheet leaves the skin the two pictures are the same, so no line shows."""
import numpy as np
from creature_maker.cage import near_fins as NF


def scene(n=128):
    """a flat flank with a chequered coat on its own map, and a fin's sheet that rises off it."""
    SV = np.array([[0, -0.5, 0], [1, -0.5, 0], [1, 0.5, 0], [0, 0.5, 0]], float) * (0.4, 0.4, 1); skin = dict(V=SV, faces=[[0, 1, 2, 3]], uv=[np.array([[0, 0], [1, 0], [1, 1], [0, 1]], float)])
    cols, rows = 9, 13; c, r = np.meshgrid(np.linspace(-0.05, 0.05, cols), np.linspace(0, 1, rows)); V = np.c_[(0.15 + 0.2 * r).ravel(), c.ravel(), (0.04 * r ** 2).ravel()]; uv = np.c_[(0.25 + 5 * c).ravel(), r.ravel()]
    F = [[a * cols + b, a * cols + b + 1, (a + 1) * cols + b + 1, (a + 1) * cols + b] for a in range(rows - 1) for b in range(cols - 1)]; fin = dict(V=V, F=F, UV=uv, free=r.ravel(), cols=cols, rows=rows)
    q = (np.indices((n, n)) // 6).sum(0) % 2; coat = np.repeat(np.where(q, 220.0, 60.0)[..., None], 3, 2); flat = np.tile([127.5, 127.5, 255.0], (n, n, 1)); bump = flat.copy(); bump[..., 0] = np.where(q, 180.0, 90.0)
    return fin, skin, [np.concatenate([np.full((n, n, 3), 120.0), np.full((n, n, 1), 150.0)], -1), flat.copy(), np.full((n, n, 3), 200.0)], [coat, bump, np.full((n, n, 3), 90.0)]


def test_the_skin_goes_on_over_the_fins_root():
    fin, skin, fm, sm = scene(); out, W = NF.root_skin(fin, skin, fm, sm); n = len(W); col = slice(int(0.05 * n), int(0.45 * n)); row = lambda t: n - 1 - int(t * n)      # (the map's foot is the picture's last row)
    root, far = out[0][row(0.01), col], out[0][row(0.5), col]
    P = np.c_[0.15 + 0.2 * np.full(root.shape[0], 0.01), (np.arange(n)[col] + 0.5) / n * 0.2 - 0.05]; want = sm[0][n - 1 - ((P[:, 1] / 0.4 + 0.5) * n).astype(int), (P[:, 0] / 0.4 * n).astype(int), 0]
    assert (np.abs(root[:, 0] - want) < 40).mean() > 0.8 and np.ptp(root[:, 0]) > 100 and root[:, 3].min() > 200      # the coat's own chequers, and no see-through web there
    assert np.abs(far[:, 0] - 120).max() < 1 and np.abs(far[:, 3] - 150).max() < 1 and W[row(0.5), col].max() == 0      # the open fin keeps its own
    g = out[1][row(0.01), col]; assert np.ptp(g[:, 1]) > 40 and np.abs(np.linalg.norm(g / 127.5 - 1, axis=1) - 1).max() < 0.02      # the relief came along, turned: the skin's x is the fin's y here
    assert np.abs(out[2][row(0.01), col] - 90).max() < 3
    # planted: only the skin's tone carried over, as before: the root is smooth on a chequered flank
    assert np.ptp(fm[0][row(0.01), col][:, 0]) < 1


def test_a_bands_dark_line_stays_whole_on_the_fins_root():
    """a white stalk ends in front of the band's border: the line behind it is the fin's own, all the way across (the clownfish's tail: the stalk's white had wiped out its middle)."""
    fin, skin, fm, sm = scene(); skin['V'] = skin['V'].copy(); skin['V'][1:3, 0] = 0.155; band = [(np.array([[-1, -1], [0.165, -1], [0.165, 1], [-1, 1]], float), 0.004)]
    n = len(fm[0]); row = lambda x: n - 1 - int((x - 0.15) / 0.2 * n); col = slice(int(0.05 * n), int(0.45 * n))
    W = NF.root_skin(fin, skin, fm, sm, bands=band)[1]; assert W[row(0.152), col].min() > 0.8 and W[row(0.168), col].max() < 0.05 and W[row(0.175), col].max() < 0.01
    assert NF.root_skin(fin, skin, fm, sm)[1][row(0.168), col].min() > 0.2      # planted: the skin carried on past the border


def test_a_second_sheet_shows_no_ghost_of_the_first():
    """a foot of flesh is painted over the place its fin's root was painted on first, from skin a little further on: half worn, it lets the bare fin through, not the first one's scales."""
    fin, skin, fm, sm = scene(); foot = dict(fin, V=fin['V'] + [0.02, 0.01, 0]); first = NF.root_skin(fin, skin, fm, sm)[0]; alone, W = NF.root_skin(foot, skin, fm, sm); half = (W > 0.2) & (W < 0.8)
    off = lambda m: np.abs(m[0][half][:, :3] - alone[0][half][:, :3]).max(); assert half.sum() > 200 and off(NF.root_skin(foot, skin, first, sm, under=fm)[0]) < 1e-6 and off(NF.root_skin(foot, skin, first, sm)[0]) > 20      # planted: laid over the first as it is


def test_a_foot_takes_its_scales_from_one_place_and_its_tone_from_another():
    """a flank that is pale in front and dark behind: a foot that reads its scales back from the pale part, with the tone of the dark one, wears chequers as dark as those there."""
    fin, skin, fm, sm = scene(512); pale = np.linspace(110, -60, 512)[None, :, None]; coat = np.clip(sm[0] * 0.3 + 60 + pale, 0, 255); sm = [coat, sm[1], sm[2]]; foot = dict(fin, V=fin['V'] * [0, 1, 0] + [0.08, 0, 0], free=0 * fin['free'])
    n = 512; at = (slice(int(0.3 * n), int(0.6 * n)), slice(int(0.05 * n), int(0.45 * n)), 0); was = NF.root_skin(foot, skin, fm, sm)[0][0][at]; now = NF.root_skin(dict(foot, tone=foot['V'] + [0.2, 0, 0]), skin, fm, sm)[0][0][at]; here, there = (float(coat[:, int(x / 0.4 * n), 0].mean()) for x in (0.08, 0.28))
    assert abs(now.mean() - there) < 12 < 60 < was.mean() - now.mean() and abs(was.mean() - here) < 12 and now.std() > 0.7 * was.std() > 8, (now.mean(), was.mean(), here, there, now.std(), was.std())      # planted: without a place for its tone the pale skin comes back


def test_flesh_thins_out_into_the_web():
    """a foot of flesh is solid below, and at its upper edge as see-through as the web it ends on, even where it still wears a good deal of the skin: no line across the rays."""
    fin, skin, fm, sm = scene(); r = np.linspace(0, 1, 13).repeat(9); foot = dict(fin, V=np.c_[0.15 + 0.1 * r, fin['V'][:, 1], 0 * r], UV=np.c_[fin['UV'][:, 0], 0.5 * r], free=0.17 * r, rise=r, flesh=0.45); n = 128; col = int(0.25 * n)
    root = NF.root_skin(dict(fin, free=np.where(fin['UV'][:, 1] < 0.51, 0.34 * fin['UV'][:, 1], 0.17 + 0.5 * (fin['UV'][:, 1] - 0.5))), skin, fm, sm)[0]; a = NF.root_skin(foot, skin, root, sm, under=fm)[0][0][:, col, 3][::-1]
    assert a[:int(0.2 * n)].min() > 250 and np.abs(np.diff(a[:int(0.9 * n)])).max() < 12 and abs(a[int(0.9 * n)] - 150) < 1      # (the web's own is 150)
    old = np.maximum(a, 255.0 * (np.arange(n) < 0.5 * n)); assert np.abs(np.diff(old)).max() > 60      # planted: solid up to its edge


def test_a_steep_foot_turns_into_its_fins_colour_along_the_skin(monkeypatch):
    """a trevally's yellow side fin on a silver flank (25 Dec): its foot stands up steeply out of the skin, so by height it was all yellow a thousandth of the body from its edge: one hard line."""
    fin, skin, fm, sm = scene(512); sm = [np.full_like(sm[0], 215.0), sm[1], sm[2]]; fm[0][..., :3] = (225, 180, 40); r = np.linspace(0, 1, 13).repeat(9); n = 512; col = int(0.25 * n)
    foot = dict(fin, V=np.c_[0.15 + 0.03 * r, fin['V'][:, 1], 0 * r], free=0.11 * np.minimum(6 * r, 1), rise=r, flesh=0.45, steep=True); blue = lambda: NF.root_skin(foot, skin, fm, sm)[0][0][:, col, 2][::-1]
    a = blue(); assert a[int(0.05 * n)] > 180 and a[int(0.8 * n)] < 90 and np.abs(np.diff(a)).max() < 4      # silver at its edge, yellow well before the web
    monkeypatch.setattr(NF, 'FOOT_RUN', 1e-6); b = blue(); assert b[int(0.13 * n)] < 90 < 150 < a[int(0.13 * n)]      # planted: by its height alone


def test_a_belly_fins_foot_ends_in_its_fin_and_in_no_line(monkeypatch):
    """its flesh climbs only a tenth of its rays: the skin it wears is gone at its upper edge all the same (a white stump under a sergeant major's belly, 27 Dec)."""
    fin, skin, fm, sm = scene(256); n = 256; sm[0][:] = 235; fm[0][..., :3] = [150, 170, 205]; r = fin['free']; foot = dict(fin, V=np.c_[0.15 + 0.03 * r, fin['V'][:, 1], 0 * r], UV=fin['UV'] * (1, 0.2), free=0.08 * r, rise=r, flesh=0.45, steep=True); col = slice(int(0.12 * n), int(0.38 * n))
    def step(): c = NF.root_skin(foot, skin, fm, sm)[0][0][::-1][:, col, 0].mean(1); return np.abs(np.diff(c[:int(0.3 * n)])).max(), c[1]
    even, low = step(); assert even < 6 and low > 200, (even, low)      # (at the belly it is the belly's own white)
    # ... and where it stands out past its fin's front ray, the map empty there, it is no hole (a black dot in the sergeant major's belly fins, 27 Dec)
    bare = [fm[0].copy(), *fm[1:]]; bare[0][:, :int(0.2 * n), 3] = 0; thin = lambda: NF.root_skin(foot, skin, bare, sm)[0][0][::-1][:int(0.17 * n), int(0.14 * n):int(0.18 * n), 3].min(); assert thin() > 100, thin()
    monkeypatch.setitem(foot, 'rise', 0 * r); assert step()[0] > 40      # planted: by its height alone


def test_a_tails_foot_comes_into_its_fins_colour_along_every_ray_without_a_ladder(monkeypatch):
    """the fin's colour comes down into a tail's foot along its rays in fingers (fin_foot FINGER). A pale stalk with a yellow tail (the snapper's lower corner, 25 Dec): along a ray it only ever turns yellower,
    and never back to pale in rungs. (Its V says where the skin it wears comes from, and that is read back again past half way: fin_foot OUT_FROM.)"""
    fin, skin, fm, sm = scene(512); sm = [np.full_like(sm[0], 215.0), sm[1], sm[2]]; fm[0][..., :3] = (225, 180, 40); n = 512; r = np.linspace(0, 1, 13).repeat(9); c = np.tile(np.arange(9), 13)
    b = np.clip((r - 0.3) / 0.7, 0, 1); b = np.clip(b + 0.22 * np.cos(np.pi * c) * 4 * b * (1 - b), 0, 1); foot = dict(fin, V=np.c_[0.15 + 0.05 * (0.5 - np.abs(r - 0.5)), fin['V'][:, 1], 0 * r], free=0.2 * b ** 1.3, rise=r, flesh=0.45)
    def back(**kw): m = NF.root_skin(dict(foot, **kw), skin, fm, sm)[0][0][:, int(0.06 * n):int(0.44 * n), 2][::-1]; return float((m - np.minimum.accumulate(m, 0)).max()), float(m[int(0.02 * n)].min()), float(m[int(0.97 * n)].max())
    a = back(); assert a[0] < 6 and a[1] > 180 and a[2] < 90, a
    monkeypatch.setattr(NF, 'FOOT_GOES', 0.999)      # (a belly fin's foot fades that way out over its height, which would hide half of what is planted next)
    assert back(steep=True)[0] > 40      # planted: its way along the skin measured there: it comes past the same corners again


def test_round_a_pair_of_fins_the_two_sides_wear_one_coat():
    """the two fins of a pair read one map, painted from the left side's skin: at the right fin's root the right side must wear that same coat, and farther off its own."""
    from creature_maker import maps
    rng = np.random.default_rng(3); xy = np.stack(np.meshgrid(np.arange(0.2, 0.6, 0.004), np.arange(-0.15, 0.15, 0.004), indexing='ij'), -1).reshape(-1, 2); z = 0.1 * np.sqrt(np.clip(1 - (xy[:, 1] / 0.2) ** 2, 0, 1))
    P = np.concatenate([np.c_[xy, z], np.c_[xy + 0.0007, -z]]); coat = rng.random((len(P), 3)); u, t = np.meshgrid(np.linspace(0, 1, 9), np.linspace(0, 1, 9)); V = np.stack([0.35 + 0.15 * t, 0.03 - 0.06 * u, 0.1 + 0.02 * t], -1).reshape(-1, 3)
    fins = dict(pectoral_L=dict(V=V, UV=np.stack([u, t], -1).reshape(-1, 2)), pectoral_R=dict(V=V * [1, 1, -1], UV=np.stack([u, t], -1).reshape(-1, 2)), dorsal1=dict(V=V * [1, 1, 0], UV=np.stack([u, t], -1).reshape(-1, 2)))
    n = len(xy); on = np.hypot(xy[:, 0] - 0.35, xy[:, 1]) < 0.03; off = xy[:, 0] < 0.27; new = maps.both_alike(P, fins)(coat); step = lambda A, m: float(np.abs(A[:n][m] - A[n:][m]).mean())
    assert np.array_equal(new[:n], coat[:n]) and np.array_equal(new[n:][off], coat[n:][off])      # the left side is left as it is, and so is the right one away from the fin
    assert step(new, on) < 0.12 and step(coat, on) > 0.3      # planted: each side its own
    assert np.allclose(maps.both_alike(P, fins)(coat[:, 0]), new[:, 0]) and maps.both_alike(P, dict(dorsal1=fins['dorsal1'])) is None


def side_foot(fin, top=1.0):
    """a side fin's foot over the scene's flank: it rises rearward out of the skin, `top` of the map's height tall."""
    r = np.linspace(0, 1, 13).repeat(9); V = np.c_[0.15 + 0.03 * r, fin['V'][:, 1], 0 * r]; one = lambda *q: np.tile(np.array(q, float), (len(r), 1))
    return dict(V=V, real=V + np.c_[0 * r, 0 * r, 0.01 * r], F1=fin['F'], UV=fin['UV'] * (1, top), rise=r, worn=V + (V - V.mean(0)) * 0.4, climb=one(1, 0, 0), N=one(0, 0, 1), back=np.array([1.0, 0, 0]), wide_=np.array([0, 1.0, 0]), base=np.full(len(r), 0.5))


def test_a_side_fins_foot_wears_small_scales_of_its_own_and_no_mark_of_the_flanks(monkeypatch):
    """25 to 29 Dec: a side fin's foot was one blurred colour from edge to edge, a gap in the scales (every blind judge's "pad"). In life it is skin with small scales in the flank's ground colour, a fold where it
    rises out of the flank, and the fin's own colour and rays begin near its upper edge."""
    fin, skin, fm, sm = scene(256); n = 256; q = (np.indices((n, n)) // 5).sum(0) % 4 == 0; sm = [np.where(q[..., None], [104.0, 174, 74], [90.0, 160, 60]), sm[1], sm[2]]; fm[0][..., :3] = (225, 180, 40); foot = side_foot(fin, 0.5); col = slice(int(0.12 * n), int(0.38 * n)); row = lambda t: n - 1 - int(0.5 * t * n)
    m = NF.pair_skin(foot, skin, fm, sm)[0]; spread = lambda m, t: float(m[0][row(t), col, 0].std())
    assert 1.0 < spread(m, 0.25) < 12      # scales, small ones
    light = lambda t: float(m[0][row(t), col, :3].sum(1).mean()); assert 0.7 < light(0.01) / light(0.3) < 0.95      # the fold: a shade, not a drawn ring
    # the fin's colour comes in on some rays well before others, and is whole a little past the foot (29 Dec: all on one line, the fin was cut out and laid on)
    def starts(): c = NF.pair_skin(foot, skin, fm, sm)[0][0][::-1][:int(0.98 * n), col, 0]; return (c > 160).argmax(0) / (0.5 * n)
    a = starts(); assert np.abs(m[0][row(1.9), col, :3] - (225, 180, 40)).max() < 8 and 0.05 < a.std() < 0.3 and 0.6 < a.mean() < 1.3, (a.mean(), a.std())
    keep = NF.PAIR_FINGER; monkeypatch.setattr(NF, 'PAIR_FINGER', (0.0, 0.0, 0.0)); assert starts().std() < 0.02; monkeypatch.setattr(NF, 'PAIR_FINGER', keep)      # planted: ruled
    assert np.abs(m[1][row(0.25), col, :2] - 127.5).max() > 6 > np.abs(m[1][row(0.99), col, :2] - np.asarray(fm[1])[row(0.99), col, :2]).max()
    plain = [np.full((n, n, 3), 120.0), np.full((n, n, 3), (127.5, 127.5, 255.0)), sm[2]]; assert spread(NF.pair_skin(foot, skin, fm, plain)[0], 0.25) < 1.0      # planted: a flank without scales gives none
    # a bar of the flank's that ends right where the foot reads its scales leaves nothing on it (29 Dec: a dark scalloped patch on the sergeant major's blue foot)
    bar = [np.where(np.arange(n)[:, None, None] < n // 2, [20.0, 30, 90], [200.0, 205, 210]) * np.ones((n, n, 1)), sm[1], sm[2]]; own = dict(rgb=[0.02, 0.05, 0.3], over=[0, 0.05]); mark = lambda: float(NF.pair_skin(foot, skin, fm, bar, root=own)[0][0][row(0.4):row(0.12), col, :3].mean(2).std())
    kept = mark(); monkeypatch.setattr(NF, 'PAIR_MARK', 1e9); assert kept < 3.2 and mark() > 2 * kept, (kept, mark())      # planted: read like scales


def test_a_side_fins_foot_has_the_colours_its_record_names():
    """29 Dec, living photos: a bluestripe snapper's foot is orange on a silver flank, a sergeant major's the dark blue its first bar ends in, and a moon wrasse has a magenta line along the rays' heads with blue past it."""
    fin, skin, fm, sm = scene(256); n = 256; sm = [np.full((n, n, 3), 170.0), sm[1], sm[2]]; fm[0][..., :3] = (225, 180, 40); foot = side_foot(fin, 0.5); col = slice(int(0.12 * n), int(0.38 * n)); at = lambda m, t: m[0][n - 1 - int(0.5 * t * n), col, :3].mean(0)
    own = NF.pair_skin(foot, skin, fm, sm)[0]; blue = NF.pair_skin(foot, skin, fm, sm, root=dict(rgb=[0.01, 0.02, 0.2]))[0]; late = NF.pair_skin(foot, skin, fm, sm, root=dict(rgb=[0.01, 0.02, 0.2], over=[0.45, 0.6]))[0]
    line = NF.pair_skin(foot, skin, fm, sm, root=dict(bands=[dict(rgb=[0.5, 0.0, 0.2], at=0.5, w=0.1), dict(rgb=[0.0, 0.1, 0.6], at=1.3, w=0.2)]))[0]
    assert np.ptp(at(own, 0.4)) < 12 and at(blue, 0.4)[2] - at(blue, 0.4)[0] > 60 and np.abs(at(blue, 1.9) - at(own, 1.9)).max() < 12      # it runs out on the rays: a little past the foot the fin's own colour
    assert np.abs(at(late, 0.2) - at(own, 0.2)).max() < 3 and at(late, 0.75)[2] - at(late, 0.75)[0] > 40
    weak = NF.pair_skin(foot, skin, fm, sm, root=dict(bands=[dict(rgb=[0.5, 0.0, 0.2], at=0.5, w=0.1, much=0.4)]))[0]; pink = lambda m: at(m, 0.5)[0] - at(m, 0.5)[1]
    assert pink(line) > 60 and 0.7 * pink(line) > pink(weak) > 10 and np.abs(at(line, 0.2) - at(own, 0.2)).max() < 3 and at(line, 1.3)[2] - at(line, 1.3)[0] > 40 and np.abs(at(line, 1.95) - at(own, 1.95)).max() < 3


def test_the_fold_of_a_side_fin_is_dark_on_both_its_sides(monkeypatch):
    """29 Dec: the flank had the fold's soft shade and the foot had none, so where the foot runs out flat on the flank it began a third lighter: a pale torn rim round it (trevally, moon wrasse, snapper; both
    blind critics: "a peeling sticker"). Along the line where it comes out it is the very colour of the skin there; at its upper edge the shade is left behind."""
    fin, skin, fm, sm = scene(256); n = 256; sm = [np.where((np.indices((n, n)) // 9).sum(0)[..., None] % 2, [150.0, 165, 170], [120.0, 150, 160]), sm[1], sm[2]]; fm[0][..., :3] = (225, 180, 40); foot = dict(side_foot(fin, 0.5), base=np.zeros(len(fin['V']))); col = slice(int(0.12 * n), int(0.38 * n))
    row = lambda t: n - 1 - int(0.5 * t * n); line = np.asarray(foot['real'])[np.asarray(foot['rise']) == 0]; flank = NF.folds(skin, sm[0], [line]); P, _ = NF._on_map(skin['faces'], skin['uv'], np.asarray(skin['V'], float), np.zeros(len(skin['V'])), n); at = np.argwhere(np.isfinite(P[..., 0]))
    F, _ = NF._on_map(foot['F1'], [foot['UV'][q] for q in foot['F1']], foot['V'], np.zeros(len(foot['V'])), n); k = F[int(0.5 * 0.02 * n), col]; i = at[np.argmin(np.linalg.norm(P[tuple(at.T)][None] - k[:, None], axis=2), 1)]; there = np.asarray(flank, float)[::-1][i[:, 0], i[:, 1], :3]
    step = lambda: float(np.abs(NF.pair_skin(foot, skin, fm, sm)[0][0][row(0.02), col, :3] - there).mean()); assert step() < 5, step()
    dark = NF.fold_dark(np.array([0.0, 0.01, 0.1])); assert 0.6 < dark[0] < 0.7 and dark[0] < dark[1] < dark[2] and dark[2] > 0.999
    monkeypatch.setattr(NF, 'fold_dark', lambda d, scale=1.0: np.ones(len(d))); assert step() > 15, step()      # planted: a lit foot in its own dark ring


def test_between_two_opposite_pigments_the_skins_own_blue_shows_and_no_brown():
    """29 Dec, both blind critics: a moon wrasse's magenta rays began in the green skin with a brown outline round each ("pinking shears"). Green is yellow cells over a layer that shines blue, magenta red cells
    over the same: where both run out the blue is left. Colours that are not opposite, and pale ones, mix as they did."""
    from creature_maker.maps import lab_rows
    w = np.linspace(0, 1, 21)[:, None]; two = lambda a, b: (np.tile(np.array(a, float), (21, 1)), np.tile(np.array(b, float), (21, 1))); green, pink = two((78, 128, 88), (210, 88, 112)); lab = lambda c: lab_rows(NF._lin(np.clip(c, 0, 255)))
    warm = lambda m: float(lab(m)[3:14, 2].max()); assert warm(NF.pigments(green, pink, w, 1.0)) < 17 and lab(NF.pigments(green, pink, w, 1.0))[8:13, 2].max() < 0 and lab(NF.pigments(green, pink, w))[8:13, 2].min() > 8      # planted: straight across
    for a, b in (((78, 128, 88), (210, 88, 112)), ((200, 180, 60), (110, 165, 140)), ((240, 238, 236), (30, 40, 90))): m = NF.pigments(*two(a, b), w, 1.0); assert np.abs(m[0] - a).max() < 1.5 and np.abs(m[-1] - b).max() < 1.5 and np.abs(np.diff(m, axis=0)).max() < 60
    for a, b in (((200, 180, 60), (110, 165, 140)), ((240, 238, 236), (30, 40, 90))): assert np.abs(NF.pigments(*two(a, b), w, 1.0) - NF.pigments(*two(a, b), w)).max() < 1


def test_a_side_fin_throws_a_soft_shade_on_the_flank_below_it():
    """29 Dec, both blind critics: the shade lay round the root like a halo and none under the blade, so the fin lay on the flank like a cut-out. Water light comes mostly from above: it is darkest under the
    fin and below it, a little of it above, none far off."""
    y = np.linspace(-0.1, 0.1, 41); P = np.c_[0 * y, y, 0 * y]; N = np.tile([0.0, 0, 1], (41, 1)); x, t = np.meshgrid(np.linspace(-0.05, 0.05, 5), np.linspace(0, 1, 4)); blade = np.stack([x, 0.02 - 0.02 * t, 0.004 + 0.02 * t], -1); s = NF.blade_shade(P, N, blade)
    at = lambda h: float(np.interp(h, y, s)); assert at(0.0) > 0.4 and at(-0.02) > 2 * at(0.04) and at(-0.095) < 0.12 and at(0.095) < 0.02, (at(0.0), at(-0.02), at(0.04), at(-0.095), at(0.095))
    u, v = np.meshgrid(np.linspace(0, 1, 41), np.linspace(0, 1, 41)); V = np.c_[0.4 * u.ravel(), 0.4 * v.ravel() - 0.2, 0 * u.ravel()]; F = [[41 * a + b, 41 * a + b + 1, 41 * a + b + 42, 41 * a + b + 41] for a in range(40) for b in range(40)]; uv = np.c_[u.ravel(), v.ravel()]
    skin = dict(V=V, N=np.tile([0.0, 0, 1], (len(V), 1)), faces=F, uv=[uv[q] for q in F]); c = V.mean(0); blade = np.stack([c[0] + x, c[1] + 0.02 - 0.02 * t, c[2] + 0.004 + 0.02 * t], -1); far = [np.array([[9.0, 9, 9], [9.1, 9, 9]])]
    clear, shaded = (np.asarray(NF.folds(skin, np.full((128, 128, 3), 180.0), far, blades=b), float) for b in ((), [blade])); assert np.abs(clear - 180).max() < 1 and shaded.min() < 165 and shaded.min() > 100


def test_a_fins_own_rays_and_colour_run_down_over_its_foot():
    """27 Dec, three blind judges of three: a side fin began at a smooth lozenge in the flank's colour, and a tail at a bare strip with all its rays starting in one line. The skin over the rays' heads is
    thin: their dark and light shows through it, and it is the fin's colour, but where a dark spot covers the root."""
    fin, skin, fm, sm = scene(256); n = 256; sm = [np.full((n, n, 3), 200.0) * (0.95, 0.8, 0.25), sm[1], sm[2]]; stripes = np.where((np.arange(n) // 4) % 2, 1.0, 0.7)[None, :, None]; r = np.linspace(0, 1, 13).repeat(9)
    fm[0][..., :3] = np.array([230.0, 110, 40]) * stripes; fin['UV'] = fin['UV'] * (1, 0.5); foot = dict(fin, V=np.c_[0.15 + 0.03 * r, fin['V'][:, 1], 0 * r], free=0.11 * r, rise=r, flesh=0.45, steep=True); col = slice(int(0.12 * n), int(0.38 * n)); row = lambda t: n - 1 - int(0.5 * t * n)
    rays = lambda m, t: float(m[row(t), col, 0].std() / m[row(t), col, 0].mean()); m = NF.root_skin(foot, skin, fm, sm)[0][0]
    assert rays(m, 0.05) < 0.04 and rays(m, 0.8) > 0.55 * rays(m, 0.98) > 0.04 and rays(m, 0.6) > 0.02, [rays(m, t) for t in (0.05, 0.6, 0.8, 0.98)]
    side = side_foot(dict(fin, UV=fin['UV'] / (1, 0.5)), 0.5); m = NF.pair_skin(side, skin, fm, sm)[0][0]      # a side fin's foot is flesh: the rays sink into it from its far end, none over its front (a grille), and it wears the flank's colour in the half that is seen first
    assert max(rays(m, 0.05), rays(m, 0.4)) < 0.04 and rays(m, 1.9) > rays(m, 1.2) > 0.03, [rays(m, t) for t in (0.05, 0.4, 1.2, 1.9)]
    green = [m[row(t), col, 1].mean() for t in (0.05, 0.4, 1.1, 1.9)]; assert min(green[:2]) > 125 > 115 > green[3] and green[1] > green[2] > green[3], green
    dark = [np.full((n, n, 3), 40.0), sm[1], sm[2]]; m = NF.pair_skin(side, skin, [np.where(np.arange(4) < 3, 230.0, fm[0]), *fm[1:]], dark)[0][0]; assert m[row(0.4), col, :3].max() < 60      # a damsel's dark spot stays whole


def test_the_flank_folds_round_a_side_fins_base():
    fin, skin, fm, sm = scene(512); n = 512; a = np.linspace(0, 2 * np.pi, 40); ring = np.c_[0.2 + 0.03 * np.cos(a), 0.05 * np.sin(a), 0 * a]; flat = np.full((n, n, 3), 180.0); m = NF.folds(skin, flat, [ring])
    at = lambda x, y: float(m[n - 1 - int((y / 0.4 + 0.5) * n), int(x / 0.4 * n), 0]); assert 140 < at(0.23, 0.0) < 160 < 174 < at(0.28, 0.0) and at(0.05, 0.1) == 180.0      # (a shade, no line)


def test_a_scale_is_as_long_as_the_count_says():
    """the published count runs from the gill opening to the tail. A bluestripe snapper's scale is 0.0137 to 0.0146 of its length (its record, scales.step_SL); spread from the snout it was 0.020."""
    from creature_maker import maps
    s = maps.scale_step(dict(gill_u=0.327, scales=dict(lateral_line=49.5)), 1.0); assert 0.0137 <= s <= 0.0146 < 1 / 49.5


def test_a_fish_without_scales_is_measured_in_its_grain():      # (rows 0 with nothing said means scales too fine to count; they were drawn as rings on a cowfish's hind horns, 28 Dec 2026: such a fish says scales.grow.type_body 'naked')
    from creature_maker import maps
    assert maps.scale_step(dict(gill_u=0.27, scales=dict(lateral_line=0.0)), 1.0) == maps.BARE_GRAIN
    assert maps.scale_step(dict(gill_u=0.27, scales=dict(lateral_line=0.0, grain=0.005)), 1.0) == 0.005


def test_bare_skin_has_a_surface_of_its_own():
    """light stood on a head in one clean spot, "plastic" (every blind judge, 25 Dec): skin without scales has a low grain, felt by the light, never as strong as a scale's edge and never a net."""
    from creature_maker import maps
    from creature_maker.coat import skin
    sp, t, k = 0.0144, 0.0005, 0.0011; u, v = np.meshgrid(np.arange(240) * t, np.arange(240) * t); P = np.stack([u.ravel(), v.ravel(), 0.02 * np.cos(8 * u.ravel())], -1)
    tilt = lambda a: np.degrees(np.arctan(1.1 * k * np.hypot(*np.gradient(0.55 * a.reshape(240, 240), t)))); g = skin.grain(P, sp); T = tilt(g); S = tilt(maps.scale_lattice(P[:, 0] / sp, P[:, 1] / (0.82 * sp))[0])
    assert abs(g.mean()) < 0.1 and 1.6 < np.median(T) < 2.8 and np.percentile(T, 99) < np.percentile(S, 90), (g.mean(), np.median(T), np.percentile(T, 99), np.percentile(S, 90))
    a = g.reshape(240, 240) - g.mean(); c = np.fft.ifft2(np.abs(np.fft.fft2(a)) ** 2).real; c /= c[0, 0]; far = c[int(0.02 / t):120, :120]; assert far.max() < 0.6, far.max()      # it does not repeat
    few = skin.grain(P, sp, shown=lambda q: float(q > 0.5 * sp)); assert 0.5 < few.std() / g.std() < 1 and np.median(tilt(few)) < np.median(T)      # a coarse picture leaves the finest out and keeps the rest


def test_a_mark_can_have_a_heart_of_another_colour():
    """a moon wrasse's magenta patches are violet inside, with a coral line round them (living fish, 25 Dec); a thin mark is all edge."""
    from creature_maker.coat import grown
    from creature_maker.record import lab_to_lin
    u, v = np.meshgrid(np.linspace(0, 0.1, 201), np.linspace(0, 0.1, 201)); P = np.stack([u.ravel(), v.ravel(), 0 * u.ravel()], -1); r = np.hypot(P[:, 0] - 0.03, P[:, 1] - 0.05); core = ((r < 0.02) | (np.abs(P[:, 0] - 0.08) < 0.0025)).astype(float)
    L = dict(lab=[62.0, 52.0, 2.0], express='soft', heart=dict(lab=[54.0, 42.0, -24.0], rim_SL=0.006)); g = dict(core=core, ring=None, cells=dict(M=1.0), cls='bars'); base = np.full((len(P), 3), 0.2)
    c = grown.paint(base, [g], lambda q: [0.1, 0.1, 0.1], P, [L]); edge, heart = np.asarray(lab_to_lin(L['lab'])), np.asarray(lab_to_lin(L['heart']['lab'])); at = lambda x, y: c[np.argmin(np.hypot(P[:, 0] - x, P[:, 1] - y))]
    assert np.abs(at(0.03, 0.05) - heart).max() < 1e-6 and np.abs(at(0.03, 0.0695) - edge).max() < 0.02 and np.abs(at(0.08, 0.05) - edge).max() < 0.02 and np.abs(at(0.06, 0.05) - 0.2).max() < 1e-9
    plain = grown.paint(base, [g], lambda q: [0.1, 0.1, 0.1], P, [{k: q for k, q in L.items() if k != 'heart'}]); assert np.abs(plain[r < 0.015] - edge).max() < 1e-9      # planted: no heart, one flat colour


def test_a_band_that_runs_on_over_a_fin_is_not_climbed_by_the_plain_ground(tmp_path):
    """maps.join_coat, skin_out: a back fin's foot wears the skin's ground, but not over a band of the coat drawn there (moorish idol: pale stitches across its black band)"""
    from types import SimpleNamespace
    from PIL import Image
    from creature_maker import maps
    FR = 128; n = 9; x = np.linspace(0.4, 0.8, n); y = np.linspace(-0.02, 0.2, n); img = np.zeros((FR, FR, 4), np.uint8); img[...] = (10, 10, 10, 255)
    V = np.array([[a, b, 0] for b in y for a in x]); UV = np.array([[0.02 + 0.96 * j / (n - 1), 0.02 + 0.96 * i / (n - 1)] for i in range(n) for j in range(n)])
    F = [[i * n + j, i * n + j + 1, (i + 1) * n + j + 1, (i + 1) * n + j] for i in range(n - 1) for j in range(n - 1)]; g = np.array([[a, 0.0, b] for a in np.linspace(0.3, 0.9, 121) for b in np.linspace(-0.02, 0.02, 9)])
    run = np.zeros((FR, FR)); run[:, 64:] = 1.0; white = np.full((len(g), 3), 0.8); foot = {}
    for on in (False, True):
        Image.fromarray(img, 'RGBA').save(tmp_path / 'fin_base.png'); form = SimpleNamespace(XEND=1.0, sec=lambda s: (0, 0.04, 0.04), sd_full=lambda P, cleft=False: np.asarray(P)[:, 1], **({'FIN_RUN': run} if on else {}))
        maps.join_coat(white, np.zeros(len(g)), np.full(len(g), 0.5), g, {'dorsal2': dict(V=V, F=F, UV=UV, rays=9)}, str(tmp_path), form, 0.5, skin_out=0.3)
        foot[on] = np.asarray(Image.open(tmp_path / 'fin_base.png').convert('RGB'), float)[::-1][16:20].mean((0, 2))
    assert foot[False][80:110].min() > 60 and foot[True][80:110].max() < 20 and np.allclose(foot[True][20:40], foot[False][20:40], atol=2)
    # ... nor does a thin line of the coat pale there, blurred with the rays that sink into the foot (a butterflyfish's grey lines broke off at its fin's root, 26 Dec)
    run[:] = 0; run[:, 80:86] = 1.0; img[..., :3] = 200; img[:, 80:86, :3] = 10; thin = {}
    for on in (False, True):
        Image.fromarray(img, 'RGBA').save(tmp_path / 'fin_base.png'); form = SimpleNamespace(XEND=1.0, sec=lambda s: (0, 0.04, 0.04), sd_full=lambda P, cleft=False: np.asarray(P)[:, 1], **({'FIN_RUN': run} if on else {}))
        maps.join_coat(white, np.zeros(len(g)), np.full(len(g), 0.5), g, {'dorsal2': dict(V=V, F=F, UV=UV, rays=9)}, str(tmp_path), form, 0.5, skin_out=0.3)
        thin[on] = np.asarray(Image.open(tmp_path / 'fin_base.png').convert('RGB'), float)[::-1][16:20].mean((0, 2))
    assert thin[True][81:85].max() < 20 and thin[True][60:76].min() > 180 and thin[False][81:85].min() > 60, (thin[True][78:88], thin[False][78:88])


def test_a_back_fins_foot_does_not_wear_the_slice_of_a_mark_at_its_very_end(monkeypatch):
    """a moorish idol's nape, 25 Dec: a texel or two of the head's dark band at the foot's front end leaked over it as a dark dash, seen from further off. (The call itself, not only foot_ends: at first it never reached a median foot.)"""
    n = 512; fin, skin, fm, sm = scene(n); r = np.linspace(0, 1, 13).repeat(9); coat = np.full_like(sm[0], 215.0); coat[n - 1 - int((-0.048 / 0.4 + 0.5) * n):] = 20.0; sm = [coat, sm[1], sm[2]]
    foot = dict(fin, V=np.c_[0.15 + 0.03 * r, fin['V'][:, 1], 0 * r], free=0.02 * r, rise=r, flesh=0.45); root = lambda: NF.root_skin(foot, skin, fm, sm)[0][0][n - 1 - int(0.05 * n), 2:42, 0]
    monkeypatch.setattr(NF, 'FOOT_END', 0.04); assert root().min() > 150
    monkeypatch.setattr(NF, 'foot_ends', lambda c, on: c); assert root().min() < 80      # planted: as it was


def test_silver_flank_and_cheek_are_one_skin():
    """a trevally that turned showed a dark blue belly beside a white cheek, with a hard edge at the gill cover (film, 25 Dec): the flank was a whole mirror, the cheek half a one"""
    from creature_maker import maps
    f = np.linspace(0, 1, 11); assert np.allclose(maps.silver_share(f), 1 - maps.FACE_DULL * f)      # unsaid: as before
    assert np.ptp(maps.silver_share(f, 0.5)) < 1e-9 and np.allclose(maps.silver_share(f, 0.3), 0.3)      # a face never holds more than its flank


def test_a_silver_fishs_lips_are_skin_and_no_mirror():
    """chrome lips read as a white wire, hooks and false teeth from the front (blind judge, bluefin trevally, 2 Jan 2027)."""
    from creature_maker import maps
    from creature_maker.coat import pigment
    col = np.array([[0.85, 0.86, 0.88], [0.85, 0.86, 0.88], [0.1, 0.12, 0.08]]); m, r = np.full(3, 0.9), np.array([0.2, 0.2, 0.8]); c, M, R = maps.soft_lips(col, m, r, np.array([0.0, 1.0, 1.0]), np.array([0.0, 1.0, 1.0]), np.array([0.0, 0.0, 1.0])); plate = pigment.to_lab(maps.soft_lips(0.8 * col, m, r, np.ones(3), np.zeros(3))[0]); Mp, Mm = (maps.soft_lips(col, m, r, np.ones(3), np.zeros(3), np.full(3, k))[1] for k in (0.0, 1.0))
    assert np.allclose(c[0], col[0]) and M[0] == 0.9 and R[0] == 0.2      # the cheek beside them as it was
    L = pigment.to_lab(c)[:, 0]; assert abs(L[1] - maps.LIP_L) < 0.5 and abs(plate[1, 0] - pigment.to_lab(0.8 * col)[1, 0]) < 0.5 and np.allclose(c[2], col[2], atol=2e-3); assert Mm[1] < 0.3 and 0.55 < Mp[1] < 0.75, 'a jaw plate with a colour of its own is as dull as the lips, one without stays silver'; assert np.allclose(pigment.to_lab(c)[1, 1:], maps.LIP_SKIN, atol=0.5); assert M[1] < 0.3 and 0.35 < R[1] <= maps.LIP_ROUGH and R[2] == 0.8      # a marked lip keeps its colour, a rough one its roughness, a bare one is plain grey


def test_a_foot_below_its_sheet_wears_the_skin_it_stands_on():
    """a back fin's foot reaches further down than the sheet it shares the map with: there a line of the coat stood on it a second time, from the sheet's place on the map (moorish idol, 27 Dec)."""
    fin, skin, fm, sm = scene(256); n = len(fm[0]); fm[0][..., :3] = np.array([20.0, 200.0, 20.0]); sm[0][:] = np.where((np.arange(n) + 0.5) / n * 0.4 < 0.12, 220.0, 30.0)[None, :, None]      # (the sheet's own map: green; the flank: pale up to x 0.12, dark behind)
    band = [(np.array([[-1, -1], [0.12, -1], [0.12, 1], [-1, 1]], float), 0.004)]; low = fin['V'] - [0.04, 0, 0]; foot = dict(fin, V=low - [0.02, 0, 0], place=low); col = int(0.25 * n); x = 0.11 + 0.2 * (np.arange(n)[::-1] + 0.5) / n; k = (x > 0.112) & (x < 0.131)
    green = lambda **q: float((lambda c: (c[k, 1] - c[k, 0]).max())(NF.root_skin(dict(foot, **q), skin, fm, sm, bands=band)[0][0][:, col])); c = NF.root_skin(dict(foot, sheet=fin), skin, fm, sm, bands=band)[0][0][:, col]
    assert green(sheet=fin) < 5 and c[(x > 0.112) & (x < 0.118), 0].min() > 200 and c[(x > 0.124) & (x < 0.131), 0].max() < 50; assert green() > 100      # planted: left with the sheet's paint from its own place on the map


def test_a_marks_border_across_a_fins_rays_is_no_ray():
    # (27 Dec: beside a moorish idol's black band the yellow at its back fin's root was drawn half as light again, a bright chip)
    from creature_maker.cage.near_fins import _no_mark
    ray, border = np.array([[0.95, 0.94, 0.96]]), np.array([[1.6, 1.5, 1.1]])
    assert np.allclose(_no_mark(ray), ray) and np.allclose(_no_mark(1 / ray), 1 / ray) and np.allclose(_no_mark(border), 1) and np.allclose(_no_mark(np.array([[0.5, 0.5, 0.5]])), 1)


def test_lips_silver_by_a_mark_alone_are_skin_too():
    """a sergeant major's ground is no mirror, its marks are: its lips stayed chrome while the trevallies' became skin (2 Jan 2027). Lips that are no mirror keep what they have."""
    import inspect
    from creature_maker import maps
    s = inspect.getsource(maps); i = s.index('col, metal, rough = soft_lips('); assert '(metal > LIP_MIRROR).any()' in s[i - 1200:i]
    col = np.full((2, 3), .6); k = np.clip(np.array([0.5, 0.0]) / maps.LIP_MIRROR, 0, 1); c, M, R = maps.soft_lips(col, np.array([0.5, 0.0]), np.full(2, .3), k, k, np.ones(2)); assert M[0] < .2 and R[0] > .4 and R[1] == .3 and np.allclose(c[1], col[1])


def test_round_lips_without_a_jaw_plate_the_fold_is_skin_too():
    from creature_maker import maps
    col = np.full((2, 3), .6); lip = np.ones(2); _, M, _ = maps.soft_lips(col, np.full(2, .5), np.full(2, .3), lip, np.zeros(2), np.zeros(2), plate=False); _, P, _ = maps.soft_lips(col, np.full(2, .5), np.full(2, .3), lip, np.zeros(2), np.zeros(2)); assert M[0] < .2 < P[0]


def test_bare_skin_of_a_fish_told_as_seen_is_grey_at_every_lightness():
    """a sergeant major's lips, 3 Jan 2027: one paint for every lightness was a brown and olive outline round its mouth"""
    from creature_maker import garden_light as gl, maps
    from creature_maker.coat import pigment
    lip, roll = np.ones(3), np.zeros(3); col = pigment.to_rgb(np.array([[40.0, -6, -14], [63, -3, -25], [80, -1, -18]]))      # (paler than this the film itself goes to white)
    c, _, _ = maps.soft_lips(col, np.full(3, .5), np.full(3, .3), lip, roll, 0.0, plate=False, seen=True); q = np.array([gl.seen(v) for v in pigment.to_lab(c)])
    assert np.abs(q[:, 1:] - gl.GREY).max() < 1.5, q
    old = np.array([gl.seen(v) for v in pigment.to_lab(maps.soft_lips(col, np.full(3, .5), np.full(3, .3), lip, roll, 0.0, plate=False)[0])]); assert old[1:, 2].min() > 0      # (what it was: warm)
