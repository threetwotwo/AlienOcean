"""a tail is a fan: solid along its two leading edges, open between them, its strands ending one by one (fins.tail_open, tail_strands), and it gives as its fork is shallow (cage/fin_fold.soft)."""
import numpy as np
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


def test_the_strands_end_one_by_one(tmp_path, monkeypatch):
    own = fan(tmp_path)[4]; monkeypatch.setattr(FN, 'wears', lambda fin: 1.0)      # (this fish's tail is deeply forked, so its margin is cut clean; here it is worn like a soft one's)
    far = fan(tmp_path)[4]; assert 0.004 < far.std() < 0.05 and far.min() > 0.88, (far.std(), far.min()); assert own.std() < 0.75 * far.std() and own.min() >= far.min(), (own.std(), far.std())
    monkeypatch.setattr(FN, 'TAIL_FRAY', (0.0, 0.0)); cut = fan(tmp_path)[4]; assert cut.std() < 0.002, cut.std()      # planted: cut off in one line


def test_open_only_past_the_foot():
    s = np.linspace(0, 1, 101); assert FN.tail_open(s, 0.05).max() == 0 and FN.tail_open(s, 0.8)[50] > 0.95 and FN.tail_open(s, 0.8)[[0, -1]].max() < 0.02
    assert np.allclose(FN.tail_open(s, 0.6), FN.tail_open(1 - s, 0.6))


def test_a_margin_is_worn_as_the_tail_is_soft():
    x = np.linspace(-1, 1, 15); sickle, fork, square = (FN.wears(dict(lens=0.2 * (1 - d * (1 - np.abs(x))))) for d in (0.7, 0.45, 0.1)); assert sickle < 0.4 < fork < 0.95 < square + 1e-6 <= 1 + 2e-6, (sickle, fork, square)


def test_a_deep_fork_is_stiff():
    a = np.linspace(-0.8, 0.8, 21); out = lambda short: np.stack([np.cos(a), np.sin(a)], -1) * (short + (1 - short) * np.abs(a / 0.8))[:, None]
    assert fin_fold.soft(out(1.0)) == 1.0 and abs(fin_fold.soft(out(0.3)) - fin_fold.TAIL_STIFF[1]) < 1e-9 and fin_fold.TAIL_STIFF[1] < fin_fold.soft(out(0.5)) < 1.0


def test_a_record_says_how_far_a_ray_falls_apart():
    ph = np.linspace(2, 12, 2001); run = lambda split: np.max([FN.tail_lines(ph, 0 * ph + t, 40, 7, split) for t in np.linspace(0.7, 0.95, 12)], 0); n = lambda split: (lambda q: int((np.diff((q > 0.2 * q.max()).astype(int)) == 1).sum()))(run(split))      # (a line is a row of slashes, strong here and gone there, and all of them are fainter at a low split: each is looked for along its way, against the strongest)
    many, two, few = n(1.0), n(0.5), n(0.0); assert many > 32 and few in (10, 11) and few < many / 3 and few < two < many, (many, two, few); assert run(0.0).max() < 0.5 * run(1.0).max()


def test_a_broad_ray_is_a_pale_wedge(tmp_path):
    """split 0.1 with a pale `ray`: each ray is paler than the skin half way to the next one, wider at 0.6 of its length than at 0.35, and gone at the margin (a triggerfish, 27 Dec)."""
    look = lambda t, **k: (lambda at, nr, _: np.stack([at(np.arange(3, nr - 4)[:, None] + np.linspace(-0.5, 0.5, 21)[None], q)[..., :3].mean((0, 2)) for q in t]))(*paint(tmp_path, dict(lab=[60, 0, 0], ray=[88, 0, 0], translucent=True, film=0.72, **k)))
    a, b, c = look((0.35, 0.6, 0.97), split=0.1); wide = lambda v: float((v > (v.max() + v.min()) / 2).mean()); assert b[10] > b[[0, -1]].max() + 0.06 and wide(b) > wide(a) + 0.04, (a, b)
    assert np.ptp(c) < 0.5 * np.ptp(b), (b, c)
    many = look((0.6,))[0]; assert np.ptp(many) < 0.7 * np.ptp(b), many      # planted: nothing said, many fine strands and no wedge
