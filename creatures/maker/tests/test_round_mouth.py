"""A small mouth at the end of a tube opens as a round hole (mouth_system.Round; record jaw.linkage.round): a longhorn cowfish's, 30 Dec 2026."""
import json, os
import numpy as np
import pytest
from creature_maker import mouth_system as M, pose as po
from creature_maker.record import adapt
from test_maker import _cage

REC = os.path.join(os.path.dirname(__file__), '..', 'records', 'lactoria_cornuta.json')


@pytest.fixture(scope='module')
def fish(tmp_path_factory):
    D = json.load(open(REC)); D['record']['jaw']['linkage'].update(gape=28, round=dict(narrow=.42, lift=.35)); C, V, rec, F, _ = _cage(D, tmp_path_factory.mktemp('round'), 'cow'); return C, np.asarray(V, float), rec


def hole(P, m): q = P[m.row]; return np.ptp(q[:, 2]) / np.linalg.norm(q[m.n // 2, :2] - q[0, :2])      # how wide over how high


def test_it_opens_round_and_the_jaw_alone_would_leave_a_box(fish):
    C, V, rec = fish; assert M.fits(C, V, rec); m = M.of(C, V, rec); assert isinstance(m, M.Round); at = lambda j: m.pose({p: j if p in ('jaw', 'lips') else 0. for p in M.PARTS})
    assert np.abs(at(0.) - V).max() < 1e-12 and hole(at(1.), m) < 1.3 and hole(at(.5), m) < 2.6
    flat = V + m.wj[:, None] * (po._turn(V, m.J, .5 * m.g) - V); assert hole(flat, m) > 1.4 * hole(at(.5), m)      # planted: no ring muscle
    q = at(1.)[m.row]; w = np.abs(q[:, 2]) / np.abs(q[:, 2]).max(); mid = .5 * (q[0, 1] + q[m.n // 2, 1]); h = np.abs(q[:, 1] - mid) / np.abs(q[:, 1] - mid).max(); r = np.hypot(w, h); assert r.min() > .9 and r.max() < 1.1      # an oval, no corners


def test_the_lips_never_pass_each_other_and_the_shell_stays(fish):
    C, V, rec = fish; m = M.of(C, V, rec); up, lo = [np.nonzero(k)[0] for k in (m.isup, ~m.isup)]; tri = po.triangles(C['faces']); rest = po.self_intersections(V, tri)[0]
    for z in M.takes(20, 5):
        P = m.pose(dict(zip(M.PARTS, z))); q = P[m.row]; o = np.argsort(m.u[up]); gap = np.interp(m.u[lo], m.u[up][o], q[up, 1][o]) - q[lo, 1]; assert gap.min() > -.0012, z
    P = m.pose(dict(jaw=1., maxilla=1., throat=0., lips=1., sides=1., cover=0.)); eye = list(po.eye_held(C)); high = V[:, 1] > np.array(V[m.row[0]])[1] + 3 * m.half
    assert np.abs(P[eye] - V[eye]).max() == 0 and np.abs(P[high] - V[high]).max() < 1e-9 and po.self_intersections(P, tri)[0] <= rest


def test_eight_shapes_hold_all_of_it(fish):
    C, V, rec = fish; s = M.shapes(M.of(C, V, rec)); assert s['off'][0] < .003 and s['off'][1] < .01 and float(np.abs(M.terms(np.zeros(6)) @ s['table']).max()) == 0


def test_a_record_says_both_numbers_or_none(tmp_path):
    D = json.load(open(REC)); at = tmp_path / 'r.json'
    for bad in (dict(narrow=.4), dict(narrow=.4, lift=.3, wide=1), dict(narrow=.9, lift=.3), dict(narrow=.4, lift=.3, roll=2)):
        D['record']['jaw']['linkage']['round'] = bad; at.write_text(json.dumps(D))
        with pytest.raises(ValueError): adapt(str(at))
    D['record']['jaw']['linkage'].pop('round'); at.write_text(json.dumps(D)); assert 'round' not in adapt(str(at))['mouth']


def test_soft_lips_roll_in_round_the_hole(fish):
    """living ones carry a soft ring of lip whose inner side turns in to a hollow (iNaturalist 71774986, 767886585); without it the hole had a punched edge. Shut, the mouth is as built."""
    C, V, rec = fish; flat = M.of(C, V, rec); soft = M.of(C, V, dict(rec, mouth=dict(rec['mouth'], round=dict(rec['mouth']['round'], roll=.7)))); st = {p: 1. if p in ('jaw', 'lips') else 0. for p in M.PARTS}; O = C['openings']['mouth_rows']
    assert np.abs(soft.pose(dict.fromkeys(M.PARTS, 0.)) - V).max() < 1e-12
    P, Q = flat.pose(st), soft.pose(st); deep = (Q - P)[:, 0]; edge, crest, foot = (deep[np.array(O[k])] for k in (0, 1, 4)); assert np.all(edge > .6 * .7 * soft.half) and np.all(crest < .7 * edge) and np.all(foot < .2 * soft.half) and np.abs((Q - P)[:, 1:]).max() < 1e-9
    tri = po.triangles(C['faces']); rest = po.self_intersections(V, tri)[0]
    for j in (.3, .6, 1.): assert po.self_intersections(soft.pose({p: j if p in ('jaw', 'lips') else 0. for p in M.PARTS}), tri)[0] <= rest, j
    s = M.shapes(soft); assert s['off'][0] < .003 and s['off'][1] < .01


def test_lips_that_roll_in_wear_no_shade_of_the_shut_fold(fish):
    C, V, rec = fish; n = len(V); rows = C['openings']['mouth_rows']; say = lambda **k: dict(round=dict(narrow=.2, lift=.5, **k))
    assert M.unfolded(C, {}, n) is None and M.unfolded(C, say(), n) is None      # every other mouth keeps its baked shade
    w = M.unfolded(C, say(roll=.7), n); assert all((w[np.array(r)] == 1).all() for r in rows[:3]) and w[np.array(rows[5])].max() == 0 and np.abs(V[w > 0, 0]).max() < .03      # (the lips alone, not the tube's foot)


def test_level_0_opens_its_mouth_as_the_near_level_does(fish, tmp_path):
    """until 2 Jan 2027 the fish of half a metre off had its jaw on a hinge alone: a dark slot where the near one's mouth is round."""
    import struct
    from creature_maker import glbpatch as G
    C, V, rec = fish; C = dict(C, SL_mm=80.); m = M.of(C, V, rec); mm = .08; tri = po.triangles(C['faces']); N = M._normals(V, np.asarray(tri)); parts = [(V * mm).astype(np.float32), N.astype(np.float32), np.asarray(tri, np.uint32).reshape(-1, 1), np.zeros((len(V), 4), np.uint8), np.c_[m.wj, 1 - m.wj, 0 * m.wj, 0 * m.wj].astype(np.float32)]
    parts[3][:, 1] = 1; js = dict(asset=dict(version='2.0'), buffers=[dict(byteLength=0)], bufferViews=[], accessors=[], nodes=[dict(name='jaw'), dict(name='spine')], skins=[dict(joints=[0, 1])]); raw = b''
    for x, kind, code in zip(parts, ('VEC3', 'VEC3', 'SCALAR', 'VEC4', 'VEC4'), (5126, 5126, 5125, 5121, 5126)): js['bufferViews'].append(dict(buffer=0, byteOffset=len(raw), byteLength=x.nbytes)); js['accessors'].append(dict(bufferView=len(js['bufferViews']) - 1, componentType=code, count=len(x), type=kind)); raw += x.tobytes()
    js['buffers'][0]['byteLength'] = len(raw); js['meshes'] = [dict(name='body', primitives=[dict(attributes=dict(POSITION=0, NORMAL=1, JOINTS_0=3, WEIGHTS_0=4), indices=2)])]; p = str(tmp_path / 'fish.glb'); G.write(p, js, struct.pack('<I4s', len(raw), b'BIN\0') + raw)
    s = M.shapes(m); x, done = M.write(p, C, V, rec, M.plain(C, V), s, ('body', 'teeth')); js, rest = G.read(p); T = js['meshes'][0]['primitives'][0]['targets']; D = np.zeros((M.SHAPES, len(V), 3)); assert len(T) == 2 * M.SHAPES and x['table'] == [[round(float(q), 5) for q in r] for r in s['table']]
    for k in range(M.SHAPES):
        a = js['accessors'][T[k]['POSITION']]['sparse']; of = lambda q, t: np.frombuffer(rest[8:][js['bufferViews'][q]['byteOffset']:][:js['bufferViews'][q]['byteLength']], t); D[k, of(a['indices']['bufferView'], np.uint32)] = of(a['values']['bufferView'], np.float32).reshape(-1, 3) / mm
    for z in M.takes(12, 3):      # (poses a living mouth comes through; the shapes are made for those)
        P = V + np.tensordot((M.terms([z]) @ np.array(x['table']))[0], D, 1); want = m.pose(dict(zip(M.PARTS, z))); off = np.linalg.norm(P - want, axis=1).max() / m.head; assert off < .012, (z, off)
