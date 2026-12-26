"""the push of a species' own shape (shape.py): long clean curves, roots that stay on the skin, a head that rides along, with planted faults."""
import copy, json, os
import numpy as np
import pytest
from creature_maker import shape as S

TREV = os.path.join(os.path.dirname(__file__), '..', '..', 'tracer', 'tests', 'data', 'trevally_record.json')
PUSH = dict(top=[[0, 0], [.12, .045], [.45, .02], [.85, -.04], [1, -.05]], bot=[[0, 0], [.5, .05], [1, -.05]], width=[[0, 0], [.3, .07], [1, 0]], eye=1.1,
            fins=dict(d2=dict(len=1.15, sweep=.15), an=dict(len=1.15, sweep=.15), caudal=dict(len=1.1, fan=1.15), pectoral=dict(len=1.1), pelvic=dict(len=1.1)))


def rec():
    """the draft trevally with a sickle drawn on its back and belly and a forked tail (the draft's own fins are lists of heights)"""
    R = json.load(open(TREV))['record']; O = R['outline']; M = R['skeleton']['median']; SL = O['end']; h = np.array([0, .05, .1, .12, .06, .02, .015, 0]) * SL
    for k, side, sg in (('d2', 'top', 1), ('an', 'bot', -1)): u = np.linspace(*M[k]['u'], 8); M[k]['edge'] = np.c_[u, S.edge_of(O[side])(u) + sg * h].tolist()
    t, b = (float(S.edge_of(O[k])(.97 * SL)) for k in ('top', 'bot')); M['caudal']['edge'] = [[.97 * SL, t], [1.05 * SL, t + .06 * SL], [1.17 * SL, t + .16 * SL], [1.09 * SL, 0], [1.17 * SL, b - .16 * SL], [1.05 * SL, b - .06 * SL], [.97 * SL, b]]
    return R


def pushed(p=PUSH): R = rec(); S.push(R, copy.deepcopy(p)); return R


def test_nothing_pushed_changes_nothing():
    a, b = rec(), pushed({}); u = np.linspace(0, a['outline']['end'], 200)
    for k in ('top', 'bot'): assert np.allclose(S.edge_of(a['outline'][k])(u), S.edge_of(b['outline'][k])(u), atol=1e-6)
    assert a['skeleton']['eye'] == b['skeleton']['eye'] and np.allclose([p[1] for p in a['mouth']['seam']], [p[1] for p in b['mouth']['seam']], atol=0.011)


def test_pushed_by_the_stated_share():
    a, b = rec(), pushed(); SL = a['outline']['end']; ax = S.axis(a)
    for k, s, g in (('top', .12, .045), ('top', .45, .02), ('bot', .5, .05)):
        h = lambda R: float(S.edge_of(R['outline'][k])(s * SL) - ax(s * SL)); assert abs(h(b) / h(a) - 1 - g) < 0.01, (k, s, h(b) / h(a))
    assert abs(b['skeleton']['eye']['R'] / a['skeleton']['eye']['R'] - 1.1) < 1e-3


def test_the_styles_bigger_eye_counts_toward_the_limit():
    from creature_maker import ao_style as A
    P = A.profile('nemo'); own = P['eye_scale']; assert own > 1 + S.LIMIT['eye']      # planted: on its own the style would go past it
    total = lambda push: A.record_style(P, None, push)['eye'] * push.get('eye', 1.0)
    assert total(dict(top=[[0, 0.01]])) == pytest.approx(1 + S.LIMIT['eye']) and total(dict(eye=1.08)) == pytest.approx(1 + S.LIMIT['eye']) and total(dict(eye=.94)) == pytest.approx(.94 * own)
    assert A.record_style(P)['eye'] == own      # a fish with no living shape: as before


def turns(R, k='top'):
    """how often the edge's bend changes sides, read at 2 % SL: a lump on a long curve adds two"""
    SL = R['outline']['end']; u = np.linspace(.04, .96, 47) * SL; b = np.diff(S.edge_of(R['outline'][k])(u), 2) / SL; b = b[np.abs(b) > 4e-4]; return int((np.diff(np.sign(b)) != 0).sum())


def test_a_push_adds_no_lump():
    flat = rec(); SL = flat['outline']['end']; u = np.linspace(0, SL, 200); arch = lambda s: 40 * np.sqrt(np.clip(s, 0, 1)) * (1 - s) + 4      # a clean back, so what the push adds is what is read
    flat['outline']['top'] = [[a, float(arch(a / SL))] for a in u]; R = copy.deepcopy(flat); S.push(R, copy.deepcopy(PUSH)); assert turns(R) <= turns(flat) + 1
    lump = copy.deepcopy(flat); lump['outline']['top'] = [[a, y * (1 + .12 * np.exp(-((a / SL - .36) / .03) ** 2))] for a, y in lump['outline']['top']]; assert turns(lump) > turns(flat) + 1      # planted: a swelling, not a long curve
    with pytest.raises(ValueError): S.push(copy.deepcopy(flat), dict(top=[[0, 0], [.3, 0], [.36, .05], [.42, 0], [1, 0]]))      # and a push that would draw one is refused


def test_fins_keep_their_roots_and_grow_past_them():
    a, b = rec(), pushed()
    for k, side, sg in (('d2', 'top', 1), ('an', 'bot', -1)):
        ha, hb = (S.fin_heights(R['skeleton']['median'][k], S.edge_of(R['outline'][side]), sg) for R in (a, b))
        assert abs(hb[0, 1]) <= max(1.5 * abs(ha[0, 1]), 0.05) and abs(hb[:, 1].max() / ha[:, 1].max() - 1.15) < 0.02 and hb[np.argmax(hb[:, 1]), 0] > ha[np.argmax(ha[:, 1]), 0]
    span = lambda R: np.ptp([p[1] for p in R['skeleton']['median']['caudal']['edge']]); assert 1.1 < span(b) / span(a) < 1.2


def test_mouth_and_gill_stay_in_their_section():
    from creature_maker.reseat import SectionMap
    a, b = rec(), pushed(); M = SectionMap(a['outline']['top'], a['outline']['bot'], b['outline']['top'], b['outline']['bot'])
    for p, q in zip(a['mouth']['seam'], b['mouth']['seam']): assert p[0] == q[0] and abs(M.Y(*p) - q[1]) < 0.02
    G = b['skeleton']['gills']; e = b['skeleton']['eye']; assert max(p[0] for p in G['preopercle']) > e['u'] + e['R']      # the cheek stands behind the bigger eye


def test_a_misspelt_push_is_refused():
    with pytest.raises(ValueError): pushed(dict(back=[[0, 0], [1, 0]]))
    with pytest.raises(ValueError): pushed(dict(fins=dict(d2=dict(length=2))))


def test_a_push_out_of_the_species_is_refused():
    # (Gary, 24 Dec 2026, on a clownfish with its eye 1.25 times, its tail 1.4 times and its forehead a tenth past the living ones: "it has lost its iconic clownfish face and look")
    for far in (dict(top=[[0, 0], [.1, .1], [1, 0]]), dict(bot=[[0, 0], [.5, -.09], [1, 0]]), dict(width=[[0, 0], [.4, .12], [1, 0]]), dict(eye=1.25), dict(eye=.8), dict(fins=dict(caudal=dict(len=1.4))), dict(fins=dict(d2=dict(fan=1.22))), dict(fins=dict(an=dict(sweep=.4)))):
        with pytest.raises(ValueError, match='out of its species'): pushed(far)
    pushed()      # and all of them at once, inside the limit, are not


def test_a_band_goes_as_far_up_a_taller_fin():
    # (24 Dec: on the clownfish's taller back fin the white band ended half way up in a straight cut)
    top, bot = [[0, 0], [50, 20], [100, 5]], [[0, 0], [50, -20], [100, -5]]; fin = lambda h: dict(d1=dict(edge=[[30, 12], [50, 20 + h], [70, 14]]), caudal=dict(edge=[[98, 5], [120, 15], [120, -15], [98, -5]]))
    rec = lambda h, y: dict(outline=dict(end=100, top=top, bot=bot), skeleton=dict(median=fin(h)), paint=dict(marks=[dict(run_on=True, prepattern=dict(outlines=[[[.5, y], [.5, .9], [.5, -1.2]]]))]))
    R = rec(20, 1.5); S.carry_marks(R, rec(10, 1.5)); o = R['paint']['marks'][0]['prepattern']['outlines'][0]
    assert abs(o[0][1] - 2.0) < 1e-6 and o[1][1] == .9 and o[2][1] == -1.2      # (it stood at the fin's edge, 10 over the back, and stands at it now, 20 over; what lies on the skin or has no fin stays)


def test_two_parts_of_one_back_fin_stay_one_edge():
    R = rec(); M = R['skeleton']['median']; sk = S.edge_of(R['outline']['top']); u = np.linspace(60, 90, 40); v = np.linspace(90.5, 120, 40)
    M['d1']['edge'] = [[float(a), float(sk(a) + 16)] for a in u]; M['d2']['edge'] = [[float(a), float(sk(a) + 16)] for a in v]
    S.ride(R, copy.deepcopy(R['outline']), dict(d2=dict(len=1.12))); a, b = np.array(M['d1']['edge']), np.array(M['d2']['edge']); h = lambda E: E[:, 1] - np.array([sk(x) for x in E[:, 0]])
    assert abs(h(a)[-1] - h(b)[0]) < 0.1 and abs(h(a)[0] - 16) < 0.05 and abs(h(b)[-1] - 16 * 1.12) < 0.05      # planted until 25 Dec: a step of 1.9 where they meet
