"""a tail is a fan: solid along its two leading edges, open between them, ending in one thin hem (fins.tail_open, tail_strands, TAIL_HEM), and it gives as its fork is shallow (cage/fin_fold.soft)."""
import numpy as np
from scipy.signal import find_peaks
from creature_maker import fins as FN
from creature_maker.cage import fin_fold
from test_fin_light import paint


def fan(tmp_path, **fin):
    """its alpha in the middle and at the leading edges, half and four fifths of the way up; how far up each of 200 columns goes, over the middle half; the least alpha inside the fan."""
    at, nr, _ = paint(tmp_path, dict(dict(translucent=True, film=0.6, ray_film=0.97), **fin)); s = np.linspace(0, nr - 1, 400); mid = np.abs(s / (nr - 1) - 0.5) < 0.15; edge = np.minimum(s, nr - 1 - s) < 0.25 * 1
    a = np.stack([at(s, t)[:, 3] for t in np.linspace(0.05, 0.995, 150)]); far = (a > 0.1).sum(0) / 150; q = np.abs(s / (nr - 1) - 0.5) < 0.25
    return a[75][mid].mean(), a[75][edge].mean(), a[118][mid].mean(), a[118][edge].mean(), far[q], a[8:130][:, q].min()


def test_the_middle_is_thin_and_the_edges_are_solid(tmp_path):
    m5, e5, m8, e8, far, least = fan(tmp_path); assert m5 < e5 - 0.1 and m8 < e8 - 0.15 and e5 > 0.9 and e8 > 0.85, (m5, e5, m8, e8)
    assert least > 0.3, least      # (the game cuts a fin out under 0.25: no slits)


def test_a_margin_has_no_nick_and_is_no_ruled_line(tmp_path, monkeypatch):
    """a tail spread by hand is split between its strands, a swimming one is not: nicks in ours read as tears (blind judge, 27 Dec)."""
    monkeypatch.setattr(FN, 'wears', lambda fin: 1.0); far = fan(tmp_path)[4]; assert far.std() < 0.006 and far.min() > 0.97, (far.std(), far.min())      # (worn as a soft tail is: this fish's own is deeply forked and cut cleaner still)
    monkeypatch.setattr(FN, 'TAIL_FRAY', (0.024, 0.055)); torn = fan(tmp_path)[4]; assert torn.min() < 0.97 and torn.std() > 1.6 * far.std(), (torn.std(), far.std())      # planted: what it was until then


def test_a_tail_ends_in_a_thin_plain_hem(tmp_path, monkeypatch):
    """past the last forks the strands lie side by side: darker, thinner, and none of the lines between them runs through it (living snappers and trevallies, 27 Dec)."""
    def look(t, **k):
        at, nr, _ = paint(tmp_path, dict(dict(lab=[60, 0, 0], ray=[30, 0, 0], translucent=True, film=0.62, ray_film=0.97), **k)); s = np.linspace(0.35, 0.65, 300) * (nr - 1); q = np.mean([at(s, t + d) for d in (-0.01, 0.0, 0.01)], 0); return q[:, 0].mean(), q[:, 3].mean(), q[:, 3].std()
    (_, a, line), (c1, a1, line1) = look(0.78), look(0.97); assert a1 < a - 0.03 and line1 < 0.6 * line, (a, a1, line, line1)
    assert a1 > 0.95 * FN.TAIL_LEAST, a1      # (it keeps the fin's own colour: at 0.40 the game drew every tail's hem as a ribbon of clear green glass)
    c1, a1, line1 = look(0.97, ray=[60, 0, 0]); c2, a2, line2 = look(0.97, ray=[60, 0, 0], hem=0); assert c1 < 0.98 * c2 and a1 < a2 - 0.03, (c1, c2, a1, a2)      # record `hem` 0: none, the fin's own colour and film to its end (a moorish idol's coat draws its margin)


def test_the_hem_comes_on_slowly(tmp_path, monkeypatch):
    """the skin thins out over the last fifth of a ray. All at once, near its end, it was a strip of tape along every tail (27 Dec)."""
    def step():
        at, nr, _ = paint(tmp_path, dict(lab=[60, 0, 0], ray=[60, 0, 0], translucent=True, film=0.62, ray_film=0.97)); s = np.linspace(0.35, 0.65, 120) * (nr - 1)
        a = np.stack([at(s, t)[:, [0, 3]] for t in np.arange(0.70, 0.985, 0.01)]); return np.abs(a[2:] - a[:-2]).max(0).mean(0)      # the greatest change of its colour and of its film over a fiftieth of a ray
    slow = step(); monkeypatch.setattr(FN, 'TAIL_HEM', ((0.11, 0.07), 0.62, 0.50)); tape = step(); assert slow[0] < 0.6 * tape[0] and slow[1] < 0.06, (slow, tape)      # planted: the strip


def test_a_leading_band_can_run_out_before_the_tip(tmp_path):
    """record paint.fins.<fin>.lead `to`: a trevally's silver is broad where the lobe leaves the stalk and gone before its tip."""
    band = dict(w=0.03, lab=[90, 0, 0], soft=0.004); wide = lambda **k: [float((at(np.linspace(0.6, (nr - 1) / 2, 200), t)[:, 0] > 0.7).mean()) for at, nr, _ in [paint(tmp_path, dict(lab=[40, 0, 0], ray=[40, 0, 0], translucent=True, film=0.8, lead=[dict(band, **k)]))] for t in (0.3, 0.6, 0.85)]
    a, b = wide(to=0.8), wide(); assert a[0] > 0.1 and a[1] < 0.8 * b[1] and a[2] < 0.02 < b[2], (a, b)


def test_the_strands_show_through_a_soft_band(tmp_path, monkeypatch):
    """laid flat over the lines between the strands a trevally's silver looked sprayed on (blind judge, 27 Dec)."""
    def lines():
        at, nr, _ = paint(tmp_path, dict(lab=[40, 0, 0], ray=[10, 0, 0], translucent=True, film=0.8, lead=[dict(w=0.05, lab=[90, 0, 0], soft=0.02)])); v = at(np.linspace(1.0, 3.5, 200), 0.6)[:, 0]; assert v.mean() > 0.5, v.mean(); return float(v.std())
    own = lines(); monkeypatch.setattr(FN, 'LEAD_LINES', 0.0); assert own > 2 * lines()      # planted: the band alone


def test_open_only_past_the_foot():
    s = np.linspace(0, 1, 101); assert FN.tail_open(s, 0.05).max() == 0 and FN.tail_open(s, 0.8)[50] > 0.95 and FN.tail_open(s, 0.8)[[0, -1]].max() < 0.02
    assert np.allclose(FN.tail_open(s, 0.6), FN.tail_open(1 - s, 0.6))


def test_a_margin_is_worn_as_the_tail_is_soft():
    x = np.linspace(-1, 1, 15); sickle, fork, square = (FN.wears(dict(lens=0.2 * (1 - d * (1 - np.abs(x))))) for d in (0.7, 0.45, 0.1)); assert sickle < 0.4 < fork < 0.95 < square + 1e-6 <= 1 + 2e-6, (sickle, fork, square)


def test_a_deep_fork_is_stiff():
    a = np.linspace(-0.8, 0.8, 21); out = lambda short: np.stack([np.cos(a), np.sin(a)], -1) * (short + (1 - short) * np.abs(a / 0.8))[:, None]
    assert fin_fold.soft(out(1.0)) == 1.0 and abs(fin_fold.soft(out(0.3)) - fin_fold.TAIL_STIFF[1]) < 1e-9 and fin_fold.TAIL_STIFF[1] < fin_fold.soft(out(0.5)) < 1.0


def test_a_record_says_how_far_a_ray_falls_apart():
    ph = np.linspace(2, 12, 2001); run = lambda split: np.max([FN.tail_lines(ph, 0 * ph + t, 40, 7, split) for t in np.linspace(0.7, 0.95, 12)], 0); n = lambda split: (lambda q: len(find_peaks(q, prominence=0.12 * q.max())[0]))(run(split))      # (a line is a row of slashes, strong here and gone there, and all of them are fainter at a low split: each is looked for along its way, against the strongest)
    many, two, few = n(1.0), n(0.5), n(0.0); assert many > 32 and few in (10, 11) and few < many / 3 and few < two < many, (many, two, few); assert run(0.0).max() < 0.5 * run(1.0).max()


def test_a_broad_ray_is_a_pale_wedge(tmp_path):
    """split 0.1 with a pale `ray`: each ray is paler than the skin half way to the next one, wider at 0.6 of its length than at 0.35, and gone at the margin (a triggerfish, 27 Dec)."""
    look = lambda t, **k: (lambda at, nr, _: np.stack([at(np.arange(3, nr - 4)[:, None] + np.linspace(-0.5, 0.5, 21)[None], q)[..., :3].mean((0, 2)) for q in t]))(*paint(tmp_path, dict(lab=[60, 0, 0], ray=[88, 0, 0], translucent=True, film=0.72, **k)))
    a, b, c = look((0.35, 0.6, 0.97), split=0.1); wide = lambda v: float((v > (v.max() + v.min()) / 2).mean()); assert b[10] > b[[0, -1]].max() + 0.06 and wide(b) > wide(a) + 0.04, (a, b)
    assert np.ptp(c) < 0.5 * np.ptp(b), (b, c)
    many = look((0.6,))[0]; assert np.ptp(many) < 0.7 * np.ptp(b), many      # planted: nothing said, many fine strands and no wedge


def test_a_fin_read_as_clear_is_as_clear_as_its_record_says(tmp_path, monkeypatch):
    """Gary, 28 Dec: "Fish fins. They should be somewhat see through yes, for some species". A glassy sweeper's fins were read at 0.40 and came out at 0.50 in the middle and 0.85 along the front."""
    m5, e5, m8, e8, _, least = fan(tmp_path, film=0.40); assert m5 < 0.52 and e8 < 0.8 and least > 0.3, (m5, e5, m8, e8, least)      # (never under the game's cut)
    monkeypatch.setattr(FN, 'GLASS_LEAST', FN.TAIL_LEAST); monkeypatch.setattr(FN, 'GLASS_SHUT', FN.TAIL_SEE[0]); old = fan(tmp_path, film=0.40); assert old[0] > m5 + 0.04 and old[3] > e8 + 0.08, (old, m5, e8)      # planted: what it was until then


def test_a_clear_side_fin_is_one_even_skin(tmp_path, monkeypatch):
    """a squirrelfish's side fin stood in hard stripes, clear beside yellow: its web swung between .24 and .49, and the game shows .30 as glass and .62 as solid (28 Dec)."""
    def webs():
        at, nr, _ = paint(tmp_path, dict(translucent=True, film=0.40, ray_film=0.75), key='pectoral_L'); a = at(np.linspace(1, nr - 2, 1200), 0.7)[:, 3]; return np.percentile(a, 5), np.median(a) - np.percentile(a, 5)
    low, swing = webs(); assert low > 0.33 and swing < 0.05, (low, swing)
    monkeypatch.setattr(FN, 'GLASS_EVEN', 0.0); monkeypatch.setattr(FN, 'GLASS_LEAST', 0.0); low0, swing0 = webs(); assert swing0 > 1.5 * swing, (low0, swing0, swing)      # planted: what it was until then


def test_a_fin_without_a_dense_front_edge(tmp_path):
    """record paint.fins.<fin>.wedge 0: a boxfish's back fin is clear from edge to edge. With the wedge half of a cowfish's stood as solid skin beside the other half's glass, a hard line down the middle (28 Dec)."""
    _, edge, _, high, _, _ = fan(tmp_path, film=0.36, ray_film=0.36); mid, clear, mid8, clear8, _, _ = fan(tmp_path, film=0.36, ray_film=0.36, wedge=0)
    assert clear < edge - 0.05 and clear8 < high - 0.05 and abs(clear - mid) < 0.12 and abs(clear8 - mid8) < 0.12, (edge, clear, mid, high, clear8, mid8)


def test_a_tongue_of_another_pigment_grows_along_the_rays(tmp_path):
    """record paint.fins.<fin>.heart: the yellow in the hollow of a moon wrasse's tail, the red in its blue side fin: inside it the tongue's colour, before, beside and past it the fin's."""
    at, nr, _ = paint(tmp_path, dict(lab=[50, 60, 30], translucent=True, film=0.7, ray_film=0.97, heart=dict(lab=[88, -8, 76], rays=[0.3, 0.7], over=[0.3, 0.9])))
    green = lambda s, t: (lambda c: c[1] / max(c[0], 1e-6))(np.median([at(np.linspace(s - 0.03, s + 0.03, 60) * (nr - 1), t + d)[:, :3].mean(0) for d in (-0.01, 0.0, 0.01)], 0))
    tongue, others = green(0.5, 0.7), [green(0.5, 0.1), green(0.1, 0.6), green(0.9, 0.6), green(0.5, 0.97)]; assert tongue > 0.8 and max(others) < 0.5, (tongue, others)
