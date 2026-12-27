"""a fin is thin skin between solid rays (creature_maker/fins.py web_thins, record paint.fins.<fin>.web): the light comes through the skin, not through the rays, the root or a black edge."""
import copy, json, os
import numpy as np
import pytest
from PIL import Image
from creature_maker import ao_style

REC = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'records', 'beryx_splendens.json')


def paint(tmp_path, fin, style=None, web=0.5):
    """a tail painted as the record's `fin` says -> (its atlas picture's reader at(place in rays, up the ray), rays, the build's fin)"""
    from creature_maker.record import adapt
    from creature_maker.fins import build_fins
    from creature_maker.form import Form
    raw = json.load(open(REC)); raw['record'].setdefault('skin', {})['type'] = 'cycloid'
    raw['record']['paint'].setdefault('fins', {})['caudal'] = dict(dict(lab=[70, 10, 65], translucent=False, web=web), **fin)
    p = str(tmp_path / 'r.json'); json.dump(raw, open(p, 'w')); LK = copy.deepcopy(ao_style.profile('nemo')); LK['fin'].update(style or {}); rec = adapt(p, ao_style.record_style(LK)); ao_style.apply_record(rec, LK); LK['fin'].update(style or {}); rec['_look'] = LK
    f = build_fins(Form(rec), rec, str(tmp_path), tris_left=0)['caudal']; A = np.asarray(Image.open(tmp_path / 'fin_base.png').convert('RGBA'), float)[::-1] / 255; n = len(A)
    uv = np.asarray(f['UV'], float); (u0, v0), (u1, v1) = uv.min(0), uv.max(0); nr = f['rays']
    return (lambda s, t: A[int((v0 + t * (v1 - v0)) * n), (np.atleast_1d(u0 + np.asarray(s) / (nr - 1) * (u1 - u0)) * n).astype(int)]), nr, f


def tail(tmp_path, web=0.5, style=None, rims=True, see=False, rim=None):
    """a yellow tail with a black edge -> up its length: (colour in a ray, colour in the web, alpha in a ray, alpha in the web), rows from the root to the margin; and the same just inside the edge.
    Each the mean of five rays: every one has its own streaks (fins.streaks)."""
    from creature_maker.fins import RAY_BRANCH, RAY_FORK, parting
    at, nr, _ = paint(tmp_path, dict(translucent=see, web=web, **(dict(rims=[rim or dict(w=0.02, lab=[6, 0, 0])]) if rims else {})), dict(dict(band=None), **(style or {})))      # (band None: rays as lines on a pale web, as spiny and clear fins keep them)
    k = np.arange(5) + max(nr // 8, 1); fork = lambda t: RAY_FORK * parting(t, RAY_BRANCH)      # (branched rays away from the tail's notch and its outer rays; past the fork a branch of each)
    rows = [(at(k + fork(t), t).mean(0), at(k + 0.5, t).mean(0)) for t in (0.1, 0.3, 0.5)]; return rows, at(k + 0.5, 0.93).mean(0)      # (inside the edge's black, short of the worn end: a tail's margin is split up to 0.055 of a ray deep between two rays, fins.TAIL_FRAY)


def glows(rows, edge):
    """the web is paler than its ray and lets more light through, more and more up the fin; the ray and the edge's black stay solid"""
    pale = [w[1] - r[1] for r, w in rows]; thin = [1 - w[3] for r, w in rows]      # (green: a yellow holds next to no blue to read)
    return pale[0] < pale[1] < pale[2] and pale[2] > 0.16 and thin[0] < 0.1 and thin[2] > 0.2 and max(1 - r[3] for r, _ in rows) < 0.04 and edge[3] > 0.96 and edge[:3].max() < 0.2


def test_light_comes_through_the_web_and_not_the_rays_root_or_black_edge(tmp_path):
    ok = tail(tmp_path); assert glows(*ok), ok
    card = tail(tmp_path, web=1.0, style=dict(see_dense=0.09)); assert not glows(*card), card      # planted: the card it was, as deep as its rays and 91 % solid


def test_each_species_says_how_much_pigment_its_web_holds(tmp_path):
    gap = lambda w: (lambda q: q[1][1] - q[0][1])(tail(tmp_path, web=w)[0][2]); a, b = gap(0.5), gap(0.9); assert a > b + 0.08, (a, b)
    film, edge = tail(tmp_path, see=True); thru = [w[3] for _, w in film]; assert thru[0] > 0.85 and thru[0] > thru[1] > thru[2] and 0.5 <= thru[2] < 0.75 and edge[3] > 0.96, (film, edge)      # a fin read as see-through is a film past its fleshy foot, more open the farther out (fins.tail_open)


def test_a_pigmented_soft_fin_is_bright_flat_rays_with_darker_clearer_hairlines(tmp_path):
    def bright(style):      # (how many of the points across a fin are as bright as its rays, and what lies between two of them)
        at, nr, _ = paint(tmp_path, dict(translucent=False, film=0.72), style); s = np.linspace(nr // 4, nr - nr // 4, 900); q = at(s, 0.5); ray, line = at(np.arange(5) + nr // 3, 0.3).mean(0), at(np.arange(5) + nr // 3 + 0.5, 0.3).mean(0)
        return float((q[:, 1] > 0.5 * (q[:, 1].max() + q[:, 1].min())).mean()), ray, line
    share, ray, line = bright({}); assert share > 0.6 and line[1] < 0.8 * ray[1] and line[3] < ray[3] - 0.03, (share, ray, line)
    _, ray, line = bright(dict(band=None)); assert line[1] > ray[1]      # planted: the rays as dark lines on a pale web, until 25 Dec


@pytest.mark.parametrize('see', [False, True])
def test_a_deeper_ray_colour_lies_in_the_fine_lines_and_never_as_a_row_of_vs(tmp_path, see):
    """27 Dec: a snapper's fins, 0.8 filled, light coming through: the record's deeper ray colour was drawn as dark wires that fork over a pale web, one V beside the other"""
    at, nr, _ = paint(tmp_path, dict(translucent=see, film=0.8, lab=[88, -8, 78], ray=[60, 0, 58])); k = np.arange(5) + nr // 3; ray, line = at(k + 0.12, 0.3).mean(0), at(k + 0.5, 0.3).mean(0)
    assert line[1] < 0.85 * ray[1], (ray, line)
    s = np.linspace(nr // 4, nr - nr // 4, 900); low, high = (at(s, t)[:, 1] for t in (0.45, 0.55)); assert np.corrcoef(low, high)[0, 1] > 0.8      # (its lines run straight up the fin: a V's arms move on the way)


def test_a_clear_rim_is_as_clear_as_measured_and_never_a_hole(tmp_path):
    """a clownfish's white rim (alpha 0.35): the web's film thinned it a second time to 0.25 between the rays, where the game cuts a fin out: blue holes all along the rim"""
    for see in (False, True):
        at, nr, _ = paint(tmp_path, dict(translucent=see, rims=[dict(w=0.02, lab=[84, -2, 2], alpha=0.35), dict(w=0.03, lab=[6, 0, 0])])); col = np.linspace(3, nr - 4, 400); P = np.stack([at(col, t) for t in np.linspace(0.3, 1, 300, endpoint=False)]); A = P[..., 3]
        r = 299 - np.argmax((P[::-1, :, :3].max(-1) < 0.3) & (A[::-1] > 0.9), 0); a = np.array([np.median(A[k + 8:k + 14, c]) for c, k in enumerate(r)])
        assert np.percentile(a, 3) > 0.25 and np.percentile(a, 20) < 0.45, (see, np.percentile(a, [3, 20])); assert np.percentile(a, 97) > 0.45, (see, a.max())      # just past the black: clear skin over the game's cut (0.25) all the way round, with the ray tips standing in it as fine hairs
        free = 299 - np.argmax(A[::-1] > 0.25, 0); fine = np.abs(free - np.convolve(np.pad(free.astype(float), 20, mode='edge'), np.ones(41) / 41, 'valid')).mean(); assert free.max() < 299 and fine > 2, (see, free.max(), fine)      # and out at its edge it frays: hairs of uneven length, no cut line round the fish (blind judge 30, 27 Dec)


def test_the_black_of_a_rim_runs_down_single_rays_and_starts_at_one_line(tmp_path):
    """a living clownfish's black rims (24 Dec): one line outside, hairs inside. A cut on both sides was a ribbon stuck on; swaying with the rays it was a saw"""
    def rough(feather):
        from creature_maker import fins as F
        was = F.RIM_FEATHER; F.RIM_FEATHER = feather
        try: at, nr, _ = paint(tmp_path, dict(rims=[dict(w=0.02, lab=[84, -2, 2], alpha=0.35), dict(w=0.03, lab=[6, 0, 0])]))
        finally: F.RIM_FEATHER = was
        s = np.linspace(3, nr - 4, 600); D = np.stack([(at(s, t)[:, :3].max(-1) < 0.3) & (at(s, t)[:, 3] > 0.9) for t in np.linspace(0.3, 1, 300, endpoint=False)]); inner, outer = np.argmax(D, 0), 299 - np.argmax(D[::-1], 0)
        fine = lambda e: float(np.abs(e - np.convolve(np.pad(e.astype(float), 20, mode='edge'), np.ones(41) / 41, 'valid')).mean()); return fine(inner), fine(outer)
    i, o = rough(0.4); assert i > 2.5 * o and i > 1.5, (i, o); i, o = rough(0.0); assert i < 2 * max(o, 0.7), (i, o)      # planted: no feather


def test_a_side_fins_own_film_rays_and_pad(tmp_path):
    """a bluestripe snapper's side fin: an orange pad, yellow rays, clear web (record film, ray, root); without them it was one peach card"""
    at, nr, f = paint(tmp_path, dict(lab=[70, 3, 30], translucent=True, film=0.4, ray=[62, 8, 56], root=dict(lab=[63, 17, 66], reach=0.3, soft=0.3))); k = np.arange(5) + 3
    pad, web, ray = at(k + 0.5, 0.05).mean(0), at(k + 0.5, 0.7).mean(0), at(k, 0.3).mean(0); assert pad[3] > 0.95 and web[3] < 0.62 and web[3] > 0.27 and f['root'], (pad, web)
    assert pad[0] - pad[2] > web[0] - web[2] + 0.04 and ray[0] - ray[2] > web[0] - web[2] + 0.1, (pad, ray, web)


def test_the_rays_of_a_clear_web_are_as_clear_as_the_record_says_but_not_under_its_front_band(tmp_path):
    """a living bluestripe snapper's side fin is yellow on its first rays only; the others are as clear as the web, and only their shadow on the flank tells of them (25 Dec, two blind judges: "a slab")"""
    fin = dict(lab=[88, -18, 52], translucent=True, film=0.3, lead=[dict(w=0.02, lab=[82, -15, 75], soft=0.012)]); hides = {}
    for name, own in (('as before', {}), ('clear', dict(ray_film=0.42))):
        at, nr, _ = paint(tmp_path, dict(fin, **own)); k = np.arange(3) + nr // 2; hides[name] = at(k, 0.4)[:, 3].mean(), at(0.0, 0.4)[:, 3].mean()
    assert hides['as before'][0] > 0.58 and hides['clear'][0] < 0.5 and hides['clear'][0] > 0.27, hides      # (never under the game's cut)
    assert hides['clear'][1] > 0.9, hides


def test_branches_stand_evenly_over_the_web_well_before_the_margin(tmp_path):
    """a belly fin's few rays (25 Dec): each a narrow broom with a bare web beside it was a row of cushions. Four fifths of the way up no bare stretch is wider than two fifths of the space between two rays"""
    from creature_maker import fins as F
    def bare(at, nr, t):
        s = np.linspace(4, nr - 5, 3000); a = at(s, t)[:, 3]; lit = a > 0.5 * (a.max() + a.min()); run = best = 0
        for v in lit: run = 0 if v else run + 1; best = max(best, run)
        return best / 3000 * (nr - 9)
    at, nr, _ = paint(tmp_path, {}, dict(band=None)); now = bare(at, nr, 0.8); was = F.parting; F.parting = lambda tv, a: np.clip((tv - a) / max(1 - a, 1e-6), 0, 1)
    try: at, nr, _ = paint(tmp_path, {}, dict(band=None)); before = bare(at, nr, 0.8)      # planted: parting evenly all the way
    finally: F.parting = was
    assert now < 0.4 < before, (now, before)
