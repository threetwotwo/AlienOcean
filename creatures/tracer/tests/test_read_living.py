"""read_living.py on fish whose shape is known: a record's own outline, changed, drawn as cut-outs at any place, size and turn"""
import copy, json, os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import numpy as np
from PIL import Image, ImageDraw
from species_tracer import read_living as RL
from species_tracer.ready import steps

REC = os.path.join(os.path.dirname(__file__), '..', '..', 'maker', 'records', 'beryx_splendens.json')


def outline(): return RL.Outline(json.load(open(REC)))


def draw(d, T, top, bot, fins, seed, n=9, stray=()):
    r = np.random.default_rng(seed); rows = []
    for i in range(n):
        L = r.uniform(420, 620); fl = r.choice([1, -1]); a = r.uniform(-0.5, 0.5); p = np.array([0, 0, np.log(L), a]); c = RL.to_px(p, np.array([[0.55, 0]]), fl)[0]; p[:2] = [500, 400] - c
        k = 1.25 if i in stray else 1.0; im = Image.new('L', (1000, 800)); D = ImageDraw.Draw(im); poly = lambda P: D.polygon([tuple(q) for q in RL.to_px(p, P * [1, k], fl)], fill=255)
        poly(np.r_[np.c_[T.x, top], np.c_[T.x, bot][::-1]]); [poly(e) for e in fins]
        im.save(f'{d}/{i}.mask.png'); im.convert('RGB').save(f'{d}/{i}.jpg'); rows.append(dict(id=i, photo=i, license='cc0', url=''))
    json.dump(rows, open(f'{d}/rows.json', 'w'))


def test_a_changed_back_is_read_and_strays_are_dropped(tmp_path):
    T = outline(); top = T.top + 0.03 * np.sin(np.pi * T.x) ** 2; fins = [e for k, e in T.fins.items() if k == 'caudal']; draw(tmp_path, T, top, T.bot, fins, 1, stray=(2, 5))
    LV, _, K, V = RL.read(json.load(open(REC)), str(tmp_path)); assert {v.q['id'] for v in K} == set(range(9)) - {2, 5}
    free = ~T.under('top'); got = np.interp(RL.X, *RL.body(LV['top']).T); want = np.interp(RL.X, T.x, top); assert np.abs(got - want)[free].mean() < 0.006 < 0.8 * np.abs(T.edge('top') - want)[free].mean() + 0.006
    assert RL.score(T, LV, dict(top=[[x, y] for x, y in zip(T.x[::10], top[::10])]))['top']['read'] < RL.score(T, LV, dict(top=[[x, y] for x, y in zip(T.x[::10], top[::10])]))['top']['record']


def test_another_fish_is_left_out(tmp_path):
    T = outline(); draw(tmp_path, T, T.top * 0.4, T.bot * 0.4, [], 2, n=6)
    assert not RL.views(T, str(tmp_path))
    try: RL.read(json.load(open(REC)), str(tmp_path)); raise AssertionError('a shape was read off another fish')
    except ValueError as e: assert 'side views' in str(e)


def test_ready_tells_drafted_from_own():
    D = json.load(open(REC)); S = steps(D); assert S['shape'][0] == 'none'
    D = copy.deepcopy(D); D.setdefault('_trace', {})['living'] = dict(parts=['outline.top', 'outline.bot', 'skeleton.eye']); S = steps(D); assert S['shape'][0] == S['eye'][0] == 'own'
    D['record'].setdefault('paint', {})['marks'] = [dict(kind='spots')]; assert steps(D)['marks'][0] == 'none'
    D['record']['paint']['marks'].append(dict(kind='grown')); assert steps(D)['marks'][0] == 'part'
