"""a fin is thin skin between solid rays (creature_maker/fins.py web_thins, record paint.fins.<fin>.web): the light comes through the skin, not through the rays, the root or a black edge."""
import json, os
import numpy as np
from PIL import Image
from creature_maker import ao_style

REC = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'records', 'beryx_splendens.json')


def tail(tmp_path, web=0.5, style=None, rims=True, see=False, rim=None):
    """a yellow tail with a black edge -> up its length: (colour in a ray, colour in the web, alpha in a ray, alpha in the web), rows from the root to the margin; and the same just inside the edge"""
    from creature_maker.record import adapt
    from creature_maker.fins import build_fins
    from creature_maker.form import Form
    raw = json.load(open(REC)); raw['record'].setdefault('skin', {})['type'] = 'cycloid'
    raw['record']['paint'].setdefault('fins', {})['caudal'] = dict(lab=[70, 10, 65], translucent=see, web=web, **(dict(rims=[rim or dict(w=0.02, lab=[6, 0, 0])]) if rims else {}))
    p = str(tmp_path / 'r.json'); json.dump(raw, open(p, 'w')); LK = ao_style.profile('nemo'); LK['fin'].update(style or {}); rec = adapt(p, ao_style.record_style(LK)); ao_style.apply_record(rec, LK); LK['fin'].update(style or {}); rec['_look'] = LK
    f = build_fins(Form(rec), rec, str(tmp_path), tris_left=0)['caudal']; A = np.asarray(Image.open(tmp_path / 'fin_base.png').convert('RGBA'), float)[::-1] / 255; n = len(A)
    uv = np.asarray(f['UV'], float); (u0, v0), (u1, v1) = uv.min(0), uv.max(0); nr = f['rays']; k = nr // 4      # (a branched ray away from the tail's notch and its outer rays)
    at = lambda s, t: A[int((v0 + t * (v1 - v0)) * n), int((u0 + s / (nr - 1) * (u1 - u0)) * n)]
    rows = [(at(k, t), at(k + 0.5, t)) for t in (0.1, 0.3, 0.5)]; return rows, at(k + 0.5, 0.97)


def glows(rows, edge):
    """the web is paler than its ray and lets more light through, more and more up the fin; the ray and the edge's black stay solid"""
    pale = [w[1] - r[1] for r, w in rows]; thin = [1 - w[3] for r, w in rows]      # (green: a yellow holds next to no blue to read)
    return pale[0] < pale[1] < pale[2] and pale[2] > 0.2 and thin[0] < 0.1 and thin[2] > 0.2 and max(1 - r[3] for r, _ in rows) < 0.04 and edge[3] > 0.96 and edge[:3].max() < 0.2


def test_light_comes_through_the_web_and_not_the_rays_root_or_black_edge(tmp_path):
    ok = tail(tmp_path); assert glows(*ok), ok
    card = tail(tmp_path, web=1.0, style=dict(see_dense=0.09)); assert not glows(*card), card      # planted: the card it was, as deep as its rays and 91 % solid


def test_each_species_says_how_much_pigment_its_web_holds(tmp_path):
    gap = lambda w: (lambda q: q[1][1] - q[0][1])(tail(tmp_path, web=w)[0][2]); a, b = gap(0.5), gap(0.9); assert a > b + 0.08, (a, b)
    film, edge = tail(tmp_path, see=True); assert all(0.55 < w[3] < 0.75 for _, w in film) and edge[3] > 0.96, (film, edge)      # a fin read as see-through is the film it was measured as


def test_a_clear_rim_is_as_clear_as_measured_and_never_a_hole(tmp_path):
    """a clownfish's white rim (alpha 0.35): the web's film thinned it a second time to 0.25 between the rays, where the game cuts a fin out: blue holes all along the rim"""
    for see in (False, True):
        edge = tail(tmp_path, see=see, rim=dict(w=0.02, lab=[84, -2, 2], alpha=0.35))[1]; assert abs(edge[3] - 0.35) < 0.02, (see, edge)
