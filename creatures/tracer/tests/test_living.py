"""species_tracer.living on the trevally: the record takes the living fish's edges, eye and fins, and everything in the head rides along."""
import json, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.dirname(HERE))
from species_tracer import living
from creature_maker.shape import axis, edge_of

D = json.load(open(os.path.join(HERE, 'data', 'trevally_record.json'))); LIV = os.path.join(os.path.dirname(HERE), 'living'); LV = json.load(open(os.path.join(LIV, 'trevally.json')))


def test_record_takes_the_living_shape():
    R0 = D['record']; R = living.apply(D, LV)['record']; SL = R['outline']['end']; ax = axis(R0)
    for k in ('top', 'bot'):
        for x, y in LV[k][1:]: assert abs((edge_of(R['outline'][k])(x * SL) - ax(x * SL)) / SL - y) < 0.0015, (k, x)
    e = R['skeleton']['eye']; assert abs(e['u'] / SL - LV['eye']['x']) < 1e-3 and abs(e['R'] / SL - LV['eye']['R']) < 1e-3 and e['orbitR'] > e['R']
    top = np.array(R['skeleton']['median']['caudal']['edge'], float); assert abs(np.ptp(top[:, 1]) / SL - (.262 + .272)) < 0.01


def test_what_is_not_named_rides_on_the_body():
    D0 = json.loads(json.dumps(D)); R0 = D0['record']; M = R0['skeleton']['median']
    for k, side, sg in (('d2', 'top', 1), ('an', 'bot', -1)): u = np.linspace(*M[k]['u'], 9); M[k]['edge'] = np.c_[u, edge_of(R0['outline'][side])(u) + sg * np.sin(np.linspace(0, np.pi, 9)) * 12].tolist()
    R = living.apply(D0, dict(LV, fins={}))['record']
    for k, side, sg in (('d2', 'top', 1), ('an', 'bot', -1)):
        h = lambda Q: np.array([sg * (y - edge_of(Q['outline'][side])(u)) for u, y in Q['skeleton']['median'][k]['edge']]); assert np.abs(h(R) - h(R0)).max() < 0.03
    assert [p[0] for p in R['mouth']['seam']] == [p[0] for p in R0['mouth']['seam']]


def test_belly_fins_and_the_cheek_notch_go_with_the_skin():
    # (24 Dec: the snapper's belly fins and the notch in its cheek bone stayed where the old body had them; the notch tore the bone's edge open over the new cheek)
    D0 = json.loads(json.dumps(D)); R0 = D0['record']; O = R0['outline']; SL = O['end']; sk = R0['skeleton']; bot = edge_of(O['bot']); u = np.array([.36, .39, .42]) * SL; bone = sk['gills']['preopercle'][3]
    sk['pelvic'].update(base_line=[[float(a), float(bot(a))] for a in u], edge=[[float(u[0]), float(bot(u[0]))], [.45 * SL, float(bot(u[1])) - .08 * SL], [float(u[2]), float(bot(u[2]))]]); sk['gills']['preopercle_notch'] = dict(at=bone[:2], depth=2, width=3)
    R = living.apply(D0, dict(LV, fins={}))['record']; b = np.array(R['skeleton']['pelvic']['base_line']); assert np.abs(b[:, 1] - edge_of(R['outline']['bot'])(b[:, 0])).max() < 0.004 * SL
    assert np.allclose(R['skeleton']['gills']['preopercle_notch']['at'], R['skeleton']['gills']['preopercle'][3][:2], atol=0.02)


def test_every_living_file_names_its_photos():
    for f in os.listdir(LIV):
        L = json.load(open(os.path.join(LIV, f))); assert L['photos'] and all(p['id'] and p['license'] for p in L['photos']) and all(L[k][0][0] == 0 and L[k][-1][0] == 1 for k in ('top', 'bot') if k in L) and any(k in L for k in ('top', 'bot', 'eye', 'fins')) and L['species'] + '.json' == f
