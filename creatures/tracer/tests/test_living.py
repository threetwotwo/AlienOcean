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
    top = np.array(R['skeleton']['median']['caudal']['edge'], float); assert abs(np.ptp(top[:, 1]) / SL - np.ptp(np.array(LV['fins']['caudal']['edge'])[:, 1])) < 0.01


def test_what_is_not_named_rides_on_the_body():
    D0 = json.loads(json.dumps(D)); R0 = D0['record']; M = R0['skeleton']['median']
    for k, side, sg in (('d2', 'top', 1), ('an', 'bot', -1)): u = np.linspace(*M[k]['u'], 9); M[k]['edge'] = np.c_[u, edge_of(R0['outline'][side])(u) + sg * np.sin(np.linspace(0, np.pi, 9)) * 12].tolist()
    R = living.apply(D0, dict({k: v for k, v in LV.items() if k != 'mouth'}, fins={}))['record']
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


def test_bands_are_traced_on_the_living_too():
    # (24 Dec: the clownfish's bands came off a museum fish; the one behind its face was half as wide as on living ones)
    D0 = json.loads(json.dumps(D)); D0['record'].setdefault('paint', {})['marks'] = [dict(prepattern=dict(outlines=[[[.1, 1], [.2, -1]], [[.6, 1], [.7, -1]]]))]
    LB = dict(LV, bands=dict(mark=0, outlines=[dict(front=[[.2, .1], [.22, .0], [.2, -.1]], rear=[[.28, .1], [.31, .0], [.28, -.1]]), None]))
    R = living.apply(D0, LB)['record']; o = np.array(R['paint']['marks'][0]['prepattern']['outlines'][0]); SL = R['outline']['end']; ax = axis(R); t, b = edge_of(R['outline']['top']), edge_of(R['outline']['bot'])
    y = np.array([((t(s * SL) + b(s * SL)) / 2 + h * (t(s * SL) - b(s * SL)) / 2 - ax(s * SL)) / SL for s, h in o]); mid = np.abs(y) < .012; assert abs(o[mid, 0].min() - .22) < .004 and abs(o[mid, 0].max() - .31) < .004      # as wide as it was traced, where it was traced
    assert o[:, 1].max() >= 1.29 and o[:, 1].min() <= -1.29      # and it runs on past the back and the belly, onto the fins
    assert R['paint']['marks'][0]['prepattern']['outlines'][1] != [] and len(R['paint']['marks'][0]['prepattern']['outlines'][1]) == 2      # a band without a trace keeps its own


def test_the_head_is_as_wide_as_from_above_and_its_brow_as_flat():
    # (24 Dec, Gary: "Make sure fish also look good from front view": the clownfish's narrow dead snout and roofed brow made a ridge down the middle of its face, a living one's is broad and flat)
    AB = [[0, 0], [.02, .035], [.06, .06], [.14, .08], [.3, .09], [.6, .06], [1, .02]]; R0 = D['record']; J0 = json.loads(json.dumps(R0.get('jaw', {}))); R = living.apply(D, dict(LV, above=AB, round=[[0, 2.2], [.2, 2.6]], width=None, hand=None))['record']; O = R['outline']; SL = O['end']; h = np.array([p[:2] for p in O['hw']], float)
    for x, w in AB: assert abs(np.interp(x * SL, h[:, 0], h[:, 1]) / SL - w) < .0015, x
    assert O['nUp'][1] == [living.r2(.2 * SL), 2.6] and O['nUp'][-1] == R0['outline']['nUp'][-1]      # behind the head the record's own sections
    z = lambda J: np.array([p for k in ('maxilla', 'dentary') for p in (J.get(k) or []) if len(p) == 3], float).reshape(-1, 3)
    a, b = z(J0), z(R.get('jaw', {})); assert len(a) == 0 or (np.isfinite(b).all() and np.abs(b[:, 2]).max() < .12 * SL)      # the jaws go with it and stay in the head


def test_the_mouth_ends_where_the_living_ones_do():
    # (24 Dec, Gary: "Do you see there are issues with clown fish mouth": half as wide as a living one's and curled up at its ends)
    import pytest
    R0 = living.apply(D, LV)['record']; SL = R0['outline']['end']; J = R0['skeleton']['jawJoint'][0]; x = round(0.5 * (R0['mouth']['seam'][-1][0] + 0.9 * J) / SL, 4); LM = dict(LV, mouth=dict(corner=[x, -0.03]))
    R = living.apply(D, LM)['record']; s = np.array(R['mouth']['seam']); ax = axis(D['record']); assert abs(s[-1, 0] / SL - x) < 1e-3 and abs((s[-1, 1] - ax(s[-1, 0])) / SL + 0.03) < 1e-3 and R['mouth']['rictus'] == s[-1, 0]
    assert abs(s[0, 0] - R0['mouth']['seam'][0][0]) < 0.01 and abs(s[0, 1] - ax(0)) < 0.01 and (np.diff(s[:, 0]) > 0).all() and (np.diff(s[:, 1], 2) * np.sign(s[-1, 1] - s[0, 1]) > -0.01).all()      # flat in front, turning evenly to its end
    assert R['skeleton']['jawJoint'] == R0['skeleton']['jawJoint']
    low = lambda Q: [p for k in ('maxilla', 'premax', 'dentary', 'articular', 'mandibleLow') for p in (Q['jaw'].get(k) or [])]; a, b = low(R0), low(R); assert len(a) == len(b) and all(q == p for p, q in zip(a, b) if p[0] >= J) and any(q != p for p, q in zip(a, b))      # its bones go along, up to the joint
    P = json.loads(json.dumps(D)); P['record']['mouth']['seam'][0][1] -= 0.03 * SL; o = P['record']['mouth']['seam'][0][1]; carried = living.apply(P, LV)['record']['mouth']['seam'][0][1]
    assert abs(living.apply(P, LM)['record']['mouth']['seam'][0][1] - o) < 0.01 < abs(carried - o)      # planted: lips low on a dead head, which the new outline alone carries off (sergeant major): the front is the frame's own origin
    with pytest.raises(ValueError): living.apply(D, dict(LV, mouth=dict(corner=[J / SL, -0.03])))      # planted: a mouth that runs past its own joint


def test_the_lips_and_jaws_follow_the_living_mouth_line():
    """a living snout a third as tall as the specimen's: the lips' and jaws' lines run even beside the new mouth line, and an upper line the specimen has under its mouth line is drawn over the lip"""
    R0 = living.apply(D, LV)['record']; SL = R0['outline']['end']; J = R0['skeleton']['jawJoint'][0]; x = round(0.5 * (R0['mouth']['seam'][-1][0] + 0.9 * J) / SL, 4); LM = dict(LV, mouth=dict(corner=[x, -0.03], lip_up=[0.015, 0.01]))
    P = json.loads(json.dumps(D)); r = P['record']; s = np.array([p[:2] for p in r['mouth']['seam']]); at = lambda x: float(np.interp(x, *s.T)); jag = [1.2, -2.0, 0.9, -1.8, 0.4]      # planted: an upper lip's edge that swings over and under the mouth line
    X = np.linspace(s[0, 0] + 0.3, s[-1, 0], 5); r['lips']['upEdge'] = [[float(a), at(a) + j, 1.0 + k] for k, (a, j) in enumerate(zip(X, jag))]
    R = living.apply(P, LM)['record']; n = np.array(R['mouth']['seam']); e = np.array(R['lips']['upEdge']); over = e[:, 1] - np.interp(e[:, 0], *n.T); assert (over > 0.009 * SL).all() and (over < 0.0155 * SL).all() and (np.diff(over) < 0.02).all()
    was, now = (np.array([p[:2] for p in q['jaw']['dentary']]) for q in (D['record'], living.apply(D, LM)['record'])); m = was[:, 0] <= s[-1, 0]
    assert np.allclose((now[:, 1] - np.interp(now[:, 0], *n.T))[m], (was[:, 1] - np.interp(was[:, 0], *s.T))[m], atol=0.06)      # the lower jaw lies as far under the new line as under the old


def test_known_teeth_go_over_the_records_rows():
    # (24 Dec: a sergeant major's one row of cones, the record's default, read head-on as a shark's)
    P = json.loads(json.dumps(D)); P['record']['teeth'] = dict(jaws={k: dict(rows=[dict(n=20, len=0.3, wid=0.6, **{'from': 0.04, 'to': 0.8})], canines=[]) for k in ('up', 'lo')})
    J = living.apply(P, dict(LV, teeth=dict(crown='incisor', n=24)))['record']['teeth']['jaws']; assert all(J[k]['rows'][0]['crown'] == 'incisor' and J[k]['rows'][0]['n'] == 24 and J[k]['rows'][0]['len'] == 0.3 for k in J)
    assert 'crown' not in living.apply(P, LV)['record']['teeth']['jaws']['up']['rows'][0]


def test_how_far_the_lips_roll_out_is_the_living_fishs():
    # (24 Dec, a clownfish with the specimen's dried rims: rubber lips on a face whose living mouth shows as one line)
    P = json.loads(json.dumps(D)); P['record']['lips']['upRoll'] = dict(out=0.2, ry=0.2); SL = P['record']['outline']['end']; m = dict(corner=[0.08, -0.03])
    a, b = (living.apply(P, dict(LV, mouth=q))['record']['lips'] for q in (dict(m, roll=[0.0005, 0.0004]), m))
    assert a['upRoll'] == dict(out=round(0.0005 * SL, 3), ry=0.2) and a['lowRoll']['out'] == round(0.0004 * SL, 3) and b['upRoll']['out'] == 0.2


def test_the_first_and_last_ray_end_where_they_do_on_the_living():
    E = [[0.6, 0], [0.63, 0.03], [0.7, 0.1], [0.8, 0.13], [0.88, 0.1], [0.89, 0]]; R = living.apply(D, dict(LV, fins=dict(LV['fins'], an=dict(edge=E, first=[0.63, 0.03]))))['record']['skeleton']['median']['an']
    assert 0.05 < R['first'] < 0.25 and 'last' not in R and 'first' not in living.apply(D, dict(LV, fins=dict(LV['fins'], an=dict(edge=E))))['record']['skeleton']['median']['an']


def test_the_lower_half_of_the_section_may_be_measured_too():
    O = living.apply(D, dict(LV, round_low=[[0, 2.2], [0.2, 3.0]]))['record']['outline']; SL = O['end']; assert [0.2 * SL, 3.0] == [round(O['nLo'][1][0], 6), O['nLo'][1][1]] or abs(O['nLo'][1][0] - 0.2 * SL) < 0.01
    assert all(b[0] > a[0] for a, b in zip(O['nLo'], O['nLo'][1:]))


def test_a_finishers_hand_is_laid_over_every_rebuild():
    n = len(D['record']['outline']['hw']) - 1; H = {'style.shape.cheek': 0.2, f'outline.hw.{n}.1': 1.25}; LH = dict(LV, hand=H, cover=dict(rear=[[0.4, 0.07], [0.36, -0.06], [0.3, -0.2]], step=0.001))
    a, b = (living.apply(D, q)['record'] for q in (LH, {k: v for k, v in LV.items() if k != 'hand'})); SL = a['outline']['end']; assert a['style']['shape']['cheek'] == 0.2 and a['outline']['hw'][n][1] == 1.25 and a['_hand']['laid'] == H
    assert abs(a['gill']['u'] - 0.4 * SL) < 0.02 and abs(a['skeleton']['gills']['step'] - 0.001 * SL) < 1e-3 and '_hand' not in b and len(b['skeleton']['gills']['opercle']['margin']) == len(D['record']['skeleton']['gills']['opercle']['margin'])


def test_a_mouth_falls_evenly_to_its_corner():
    """seen from the side a living mouth's line is nearly straight: half way back it has fallen about half (0.35 to 0.5), not a quarter and then a plunge (25 Dec: a clownfish that sulked)"""
    assert 0.35 < 0.5 ** living.FALL <= 0.5


def test_the_mouths_line_starts_where_the_living_file_says():
    # (26 Dec: with the line at the snout's very tip a snapper and a trevally wore a duck's bill)
    at = {}
    for f in (0.0, -0.012): R = living.apply(D, dict(LV, fins={}, mouth=dict(corner=[0.086, -0.025], fall=1.2, front=f, lip_low=[0.02, 0.014])))['record']; at[f] = R['mouth']['seam']
    SL = R['outline']['end']; assert abs((at[-0.012][0][1] - at[0.0][0][1]) / SL + 0.012) < 1e-4 and at[-0.012][-1] == at[0.0][-1] and all(a[1] >= b[1] for a, b in zip(at[-0.012], at[-0.012][1:]))
    again = living.apply(living.apply(D, dict(LV, fins={})), dict(LV, fins={}))['record']; once = living.apply(D, dict(LV, fins={}))['record']     # laid on twice it stays where it was
    assert np.allclose(again['mouth']['seam'], once['mouth']['seam'], atol=0.02) and abs(again['skeleton']['eye']['y'] - once['skeleton']['eye']['y']) < 0.02
    assert R['lips']['thick']['lo'] == [round(0.02 * SL, 3), round(0.014 * SL, 3)]


def test_a_longer_jaw_grows_to_its_joint():
    # (2 Jan: the bigeye trevally wore the bluefin's mouth, which ends ahead of the eye; its own ends under the eye's middle, behind the bluefin's jaw joint, where no moved lip could reach)
    R0 = D['record']; SL = R0['outline']['end']; J0 = R0['skeleton']['jawJoint']; j = [J0[0] / SL + 0.028, -0.033]; LJ = dict(LV, fins={}, mouth=dict(joint=j, corner=[J0[0] / SL + 0.014, -0.047], front=0.007, fall=1.35)); G = living.apply(D, LJ); R = G['record']
    at = lambda r, k, i: np.array(r['jaw'][k][i], float)
    assert abs(R['skeleton']['jawJoint'][0] / SL - j[0]) < 1e-3 and abs(R['mouth']['seam'][-1][0] / SL - J0[0] / SL - 0.014) < 1e-3
    for k in ('articular', 'mandibleLow', 'innerTop'): x = [p[0] for p in R['jaw'][k]]; assert all(b > a for a, b in zip(x, x[1:])) and x[-1] - at(R0, k, -1)[0] > 0.02 * SL, k       # every bone of the jaw reaches back with it, in order
    W = living.apply(D, {k: v for k, v in LJ.items() if k != 'mouth'})['record']; assert np.allclose(R['jaw']['hyomandibula'][-1], W['jaw']['hyomandibula'][-1])                     # the skull behind it stays where the living head put it
    assert [b for a, b in R['jaw']['premaxDepth']] == [b for a, b in R0['jaw']['premaxDepth']] and R['jaw']['premaxDepth'][-1][0] == R0['jaw']['premaxDepth'][-1][0]                # (a size by its share of the bone is no place along the fish)
    again = living.apply(G, LJ)['record']; assert np.allclose(np.array(again['jaw']['articular'])[:, :2], np.array(R['jaw']['articular'])[:, :2], atol=0.05) and np.allclose(again['mouth']['seam'], R['mouth']['seam'], atol=0.05)   # laid on twice it stays


def test_a_faces_marks_go_with_its_eye():
    # (26 Dec: a moon wrasse's bands all run to its eye; the eye went up a whole eye, the bands stayed)
    marks = [dict(prepattern=dict(outlines=[[[0.098, -0.08], [0.098, 1.0], [0.098, -1.0], [0.05, 0.2], [0.4, 0.1], [0.0, 0.1]]])), dict(name='spots, nothing laid by hand')]
    R = dict(paint=dict(marks=marks)); living.marks_with_eye(R, 0.098, -0.08, 0.092, 0.24); o = R['paint']['marks'][0]['prepattern']['outlines'][0]
    assert np.allclose(o[0], [0.092, 0.24], atol=1e-3) and o[1][1] == 1.0 and o[2][1] == -1.0 and 0.2 < o[3][1] < 1 and o[4:] == [[0.4, 0.1], [0.0, 0.1]]


def test_the_gill_opening_ends_where_the_throat_holds_it():
    R0 = living.apply(D, dict(LV, fins={}))['record']; SL = R0['outline']['end']; I0 = R0['skeleton']['gills']['interopercle']; at = round(max(p[0] for p in I0) / SL - 0.03, 4)
    I = living.apply(D, dict(LV, fins={}, cover=dict(apex=at)))['record']['skeleton']['gills']['interopercle']; x = [p[0] for p in I]
    assert abs(min(x) / SL - at) < 1e-3 and abs(max(x) - max(p[0] for p in I0)) < 0.02 and [p[1:] for p in I] == [p[1:] for p in I0]


def test_a_long_mouth_keeps_its_joint_and_a_light_organ_goes_with_the_eye():
    # (28 Dec, glassy sweeper: its mouth ends behind the jaw's joint. Moved forward, the bones of the joint shrank with it and hung in the air before it; flashlight fish: its lamp stayed where the old eye had been)
    P = json.load(open(os.path.join(os.path.dirname(__file__), 'base/parapriacanthus_ransonneti.json'))); L = json.load(open(os.path.join(LIV, 'sweeper.json')))
    R0, R = P['record'], living.apply(P, L)['record']; J = R['skeleton']['jawJoint'][0]; assert J < R0['mouth']['seam'][-1][0]
    assert abs(R['jaw']['articular'][-1][0] - J) < 0.02 and abs(R['mouth']['seam'][-1][0] / R['outline']['end'] - L['mouth']['corner'][0]) < 1e-3
    e = R['skeleton']['eye']; s = np.array(R['mouth']['seam']); assert np.hypot(s[:, 0] - e['u'], s[:, 1] - e['y']).min() > e['R']      # the lips do not run into the eye
    P = json.load(open(os.path.join(os.path.dirname(__file__), 'base/anomalops_katoptron.json'))); L = json.load(open(os.path.join(LIV, 'flashlightfish.json')))
    R = living.apply(P, L)['record']; e = R['skeleton']['eye']; o = np.array(R['light_organ']['outline']); assert len(o) == len(L['organ']) and np.hypot(o[:, 0] - e['u'], o[:, 1] - e['y']).min() > e['R']


def test_horns_and_spines_stand_where_they_do_on_the_living():
    """a horn is read like everything else, shares of the length off the mouth's level; the record holds it in its own units, standing on the same place of the skin."""
    LH = dict(LV, horns=dict(brow=dict(line=[[.10, .05, .02], [.02, .20, .09]], r=[.02, .01], blend=.03), back=dict(line=[[.4, .1, 0], [.4, .3, 0]], r=[.01, .01])))
    R = living.apply(json.loads(json.dumps(D)), LH)['record']; SL = R['outline']['end']; ax = axis(R); h = R['skeleton']['horns']; P = np.array(h['brow']['line'])
    assert np.allclose(P[:, 0] / SL, [.10, .02], atol=1e-3) and np.allclose((P[:, 1] - ax(P[:, 0])) / SL, [.05, .20], atol=1.5e-3) and np.allclose(P[:, 2] / SL, [.02, .09], atol=1e-3)
    assert np.allclose(np.array(h['brow']['r'] + [h['brow']['blend']]) / SL, [.02, .01, .03], atol=1e-3) and 'blend' not in h['back'] and 'horns' not in living.apply(json.loads(json.dumps(D)), LV)['record']['skeleton']
