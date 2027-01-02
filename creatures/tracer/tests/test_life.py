"""species_tracer.life: one species' young, old, egg-full and rare fish are whole records of their own, and the grown one's record is only read."""
import copy, json, os, sys
import numpy as np
import pytest
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.dirname(HERE)); sys.path.insert(0, os.path.join(HERE, '..', '..', 'maker'))
from species_tracer import life
from creature_maker import ao_style
from creature_maker.record import adapt
from creature_maker.shape import edge_of

REC = os.path.join(HERE, '..', '..', 'maker', 'records'); get = lambda n: json.load(open(os.path.join(REC, n + '.json'))); LV = json.load(open(os.path.join(HERE, '..', 'living', 'batfish_young.json')))
BAT = get('platax_teira'); COATED = ['platax_teira', 'lutjanus_kasmira', 'amphiprion_ocellaris', 'rhinecanthus_aculeatus', 'acanthurus_triostegus', 'chaetodon_auriga']
deep = lambda R: max(p[1] for p in R['outline']['top']) - min(p[1] for p in R['outline']['bot'])


def test_the_young_has_its_own_shape_and_the_grown_one_is_untouched():
    A = copy.deepcopy(BAT); Y = life.young(A, LV); R = Y['record']; SL = R['outline']['end']; assert A == BAT and Y['species'] == 'platax_teira_young' and R['life']['stage'] == 'young'
    a, b = R['outline']['_living_axis']      # (in front of a hundredth of the length an edge starts at the lips' own height)
    for k in ('top', 'bot'):
        for x, y in LV[k]: assert x < 0.01 or abs(edge_of(R['outline'][k])(x * SL) - (y * SL + a + x * (b - a))) / SL < 0.005, (k, x)
    assert deep(R) / SL > 1.15 * deep(A['record']) / SL and abs(R['size']['SL_mm'] - LV['life']['SL_mm']) < 0.1
    assert abs(R['skeleton']['eye']['R'] / SL - LV['eye']['R']) < 1e-3 and R['mouth']['rictus'] < R['skeleton']['jawJoint'][0] < R['gill']['u']
    assert {m['name'] for m in R['paint']['marks']} == {m['name'] for m in LV['marks_seen']}


@pytest.mark.parametrize('lack', life.NEEDS)
def test_nothing_of_a_young_fish_is_guessed(lack):
    with pytest.raises(ValueError, match=lack): life.young(BAT, {k: v for k, v in LV.items() if k != lack})


@pytest.mark.parametrize('n', COATED)
def test_old_full_and_rare_keep_the_species(n):
    A = get(n); A0 = copy.deepcopy(A); SL = A['record']['outline']['end']; O, F, G = life.old(A), life.full(A), life.rare(A, 'gold'); assert A == A0 and life.old(A) == O
    assert O['record']['size']['SL_mm'] > 1.2 * A['record']['size']['SL_mm'] and deep(O['record']) > deep(A['record']) and O['record']['life']['nicks']
    assert max(p[1] for p in F['record']['outline']['hw']) > 1.05 * max(p[1] for p in A['record']['outline']['hw']) and deep(F['record']) > deep(A['record'])
    for D in (O, F):      # within a life's limits, on the grown fish's own stations (an old snapper's outline, points a hundredth apart, could not be faired)
        for k in ('top', 'bot'):
            assert [p[0] for p in D['record']['outline'][k]] == [p[0] for p in A['record']['outline'][k]]; d = np.array([a[1] - b[1] for a, b in zip(D['record']['outline'][k], A['record']['outline'][k])]); assert np.abs(d).max() < life.LIFE_LIMIT['bot'] * deep(A['record'])
    assert G['record']['outline'] == A['record']['outline'] and len(G['record']['paint']['marks']) == len(A['record']['paint']['marks'])


@pytest.mark.parametrize('n', COATED)
def test_an_old_fishs_nicks_never_cross(n):
    for seed in range(1, 6):
        D = life.old(get(n), seed); M = D['record']['skeleton']['median']; assert 1 <= len(D['record']['life']['nicks']) <= 3
        for k in {q[0] for q in D['record']['life']['nicks']}:
            P = np.array(M[k]['edge'], float); A, B = P[:-1], P[1:]; side = lambda a, b, c: np.sign((b[..., 0] - a[..., 0]) * (c[..., 1] - a[..., 1]) - (b[..., 1] - a[..., 1]) * (c[..., 0] - a[..., 0])); a, b, c, d = A[:, None], B[:, None], A[None], B[None]
            hit = (side(a, b, c) * side(a, b, d) < 0) & (side(c, d, a) * side(c, d, b) < 0); assert not hit.any(), (seed, k)


@pytest.mark.parametrize('coat', life.COATS)
@pytest.mark.parametrize('n', COATED)
def test_a_rare_fishs_marks_are_still_read(n, coat):
    A = get(n); P0, P = A['record']['paint'], life.rare(A, coat)['record']['paint']; off = lambda m, q: np.linalg.norm(np.subtract(m['lab'], q['ground']['back']['lab']))
    for m0, m in zip(P0['marks'], P['marks']): assert not m.get('lab') or off(m0, P0) < life.MARK_SEEN or off(m, P) >= life.MARK_LEAST, m.get('name')


def test_a_fish_whose_colours_were_never_read_is_refused():
    with pytest.raises(ValueError, match='not read yet'): life.rare(get('beryx_splendens'), 'gold')


def test_an_egg_full_bellys_lower_fin_keeps_its_depth():
    """2 Jan 2027: the belly of a surgeonfish sank over its lower fin and left half of it; measured square to the belly's line it stands as deep as before"""
    A = get('acanthurus_triostegus'); F = life.full(A)
    def depth(q):
        E, B = (np.array(v, float) for v in (q['record']['skeleton']['median']['an']['edge'], q['record']['outline']['bot'])); u = np.linspace(E[0, 0], E[-1, 0], 400); L = np.c_[u, np.interp(u, B[:, 0], B[:, 1])]
        return np.linalg.norm(E[:, None] - L[None], axis=2).min(1)
    a, f = depth(A), depth(F); assert f.max() > .93 * a.max() and np.mean(f) > .9 * np.mean(a)


SEXES = os.path.join(os.path.dirname(__file__), '..', 'sexes')


@pytest.mark.parametrize('f', sorted(q for q in os.listdir(SEXES) if q.endswith('.json')))
def test_the_other_sex_differs_as_its_file_says_and_nowhere_else(f, tmp_path):
    S = json.load(open(os.path.join(SEXES, f))); A = get(S['species']); A0 = copy.deepcopy(A); D = life.sex(A, S); a, d = A['record'], D['record']; assert A == A0 and D['species'] == f"{S['species']}_{S['sex']}" and d['life']['seen']
    assert d['size']['SL_mm'] == S['life']['SL_mm'] and d['skeleton']['eye']['R'] == a['skeleton']['eye']['R'] and d['teeth'] == a['teeth']
    if S.get('tail'): E = np.array(d['skeleton']['median']['caudal']['edge'], float); assert abs((E[:, 0].max() - E[0, 0]) / d['outline']['end'] - S['tail']['reach']) < .01
    by = {m['name']: m for m in d['paint']['marks']}; assert all(by[k]['lab'] == v['lab'] for k, v in S.get('marks', {}).items() if 'lab' in v)
    p = tmp_path / 'r.json'; p.write_text(json.dumps(D)); adapt(str(p), ao_style.record_style(ao_style.profile('nemo')))      # (the maker reads it)


def test_a_sex_without_its_sources_is_refused():
    S = json.load(open(os.path.join(SEXES, 'moon_wrasse_male.json'))); A = get('thalassoma_lunare')
    for k in ('seen', 'from', 'life'):
        with pytest.raises(ValueError): life.sex(A, {q: v for q, v in S.items() if q != k})
    with pytest.raises(ValueError): life.sex(get('platax_teira'), S)
