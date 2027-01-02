"""The near level's teeth, grown on its own gum (cage/near_teeth.py)."""
import numpy as np, pytest
from creature_maker.cage import near_teeth as NT, teeth as T


def mouth(cols=81, r=0.006):
    """a gum of its own shape: two arches round a snout, each a round ridge that falls away to the lip and to the throat. -> (V, gum)"""
    V, at, over, way, jaw, u = [], [], [], [], [], []
    for j in (1, -1):
        for a in np.linspace(-np.pi / 2, np.pi / 2, cols):
            c = np.array([0.05 - 0.04 * np.cos(a), 0.01 * j, 0.03 * np.sin(a)]); b = np.array([np.cos(a) * 0.03, 0, -np.sin(a) * 0.04]); b /= np.linalg.norm(b); n = np.array([0, -1.0 * j, 0]); w = np.linspace(-1.2, 1.2, 9)
            over.append([len(V) + k for k in range(9)]); V += [c + b * r * x + n * -0.9 * r * x * x for x in w]; at.append(over[-1][4]); way.append(n); jaw.append(j); u.append(abs(a) / (np.pi / 2))
    V = np.array(V); return V, dict(crest=V[at], at=np.array(at), over=np.array(over).T, way=np.array(way), jaw=np.array(jaw), u=np.array(u), r=np.full(len(at), r))


def dentition(**k):
    row = dict(n=14, tall=0.06, wid=0.6, lean=0, **{'from': 0.12, 'to': 0.8}); row.update(k); fang = dict(at=0.04, tall=0.13, wid=0.5, curve=15, lean=20)
    return dict(teeth=dict(jaws=dict(up=dict(rows=[row], canines=[fang]), lo=dict(rows=[row], canines=[fang]))), mouth=dict(seam=[[0, 0, 0], [0.05, 0, 0]]))


def test_a_tooth_stands_in_the_gum_with_a_cuff_round_its_neck(monkeypatch):
    """its foot is on the gum's crest, it stands out by its own length, and the gum climbs its neck from the gum's own face. Planted: pegs sunk in the gum, no cuff"""
    V, g = mouth(); R = NT.grow(V, dentition(), g, 1.0); C = V[g['at']]; assert R['stats']['built'] > 48 and (R['H'] < 0).any()
    for t in range(R['stats']['built']):
        m = R['of'] == t; k = m & (R['H'] >= 0); foot = R['V'][k & (R['H'] == 0)].mean(0); assert np.linalg.norm(C - foot, axis=1).min() < 0.0012; tip = np.linalg.norm(R['V'][k] - foot, axis=1).max(); assert tip > 0.001
        q = R['V'][m & (R['H'] < 0)][:NT.CUFF_SIDES]; d = np.array([np.linalg.norm(V - p, axis=1).min() for p in q]); assert d.max() < 0.0022, (t, d.max())
    monkeypatch.setattr(NT, 'PEGS', True); P = NT.grow(V, dentition(), g, 1.0); assert not (P['H'] < 0).any() and P['V'][P['H'] == 0][:, 1].max() > R['V'][R['H'] == 0][:, 1].max() + 0.0008


def test_every_face_and_normal_looks_out():
    V, g = mouth()
    for crown in ({}, dict(crown='incisor', notch=0.5)):
        R = NT.grow(V, dentition(**crown), g, 1.0); assert np.allclose(np.linalg.norm(R['N'], axis=1), 1, atol=1e-6)
        n = np.array([np.cross(R['V'][q[1]] - R['V'][q[0]], R['V'][q[2]] - R['V'][q[0]]) for q in R['F']]); n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-15; m = np.array([R['N'][q].mean(0) for q in R['F']]); assert ((n * m).sum(1) > 0).mean() > 0.995


def test_a_small_row_is_there_from_near():
    """a bluefin trevally's upper row was dropped whole by the plain level's least size. From near it stands"""
    V, g = mouth(); S = T.slots(dentition(tall=0.03), True, 0.08); far = [q for q in S if q[2] >= T.SEEN]; R = NT.grow(V, dentition(tall=0.03), g, 1.0); assert len(far) < 0.5 * len(S) and R['stats']['built'] > 0.75 * R['stats']['record'], R['stats']


def test_the_two_sides_are_not_mirrored(monkeypatch):
    V, g = mouth(); R = NT.grow(V, dentition(), g, 1.0)
    def tips(s): return np.array(sorted([R['V'][(R['of'] == t) & (R['H'] >= 0)][-1] * [1, 1, s] for t in range(R['stats']['built'])], key=lambda p: tuple(p)))
    a = tips(1); b = tips(-1); d = np.array([np.linalg.norm(b - p, axis=1).min() for p in a]); assert np.median(d) > 1e-4
    monkeypatch.setattr(T, 'UNIFORM', True); R = NT.grow(V, dentition(), g, 1.0); a, b = tips(1), tips(-1); assert np.median([np.linalg.norm(b - p, axis=1).min() for p in a]) < 1e-6


def test_a_notch_is_in_some_of_a_damselfishs_teeth():
    V, g = mouth(); p = np.zeros(3); n, b, a = np.eye(3)[[1, 0, 2]]
    top = lambda notch: NT.crown(p, n, b, a, 1.0, 0.3, 0.0, 'incisor', notch)[0][-8:, 1]; assert top(False)[0] > top(False)[2] and top(True)[0] < top(True)[1] - 0.05
    k = [T.notched(dentition(notch=0.5), True, i) for i in range(40)]; assert 14 < sum(k) < 26 and not any(T.notched(dentition(), True, i) for i in range(40))


def test_no_tooth_stands_out_of_the_shut_mouth():
    """one that would leans in, and is shorter if that is not enough"""
    V, g = mouth(); out = lambda P: 0.0085 - P[:, 0]; free = NT.grow(V, dentition(), g, 1.0); held = NT.grow(V, dentition(), g, 1.0, out)
    worst = lambda R: out(R['V'][R['H'] >= 0]).max(); assert worst(free) > 1e-5 > worst(held) and held['stats']['leaned'] > 0, (worst(free), worst(held), held['stats'])


def test_cutting_teeth_stand_in_one_closed_row_and_cones_do_not():
    """a damsel's row is one cutting edge: close-set, evenly spaced, none missing. Spaced by the rule for cones they stood in clumps of two and three with holes between (sergeant major, judge 39, 28 Dec)."""
    def gaps(**k): S = sorted(T.slots(dentition(n=17, wid=0.7, **k), True, 0.05)); t = np.array([q[0] for q in S if q[6] != 'fang']); return np.diff(t)
    cut, cone = gaps(crown='incisor'), gaps(); assert np.ptp(cut) < 1e-6 and len(cut) >= len(cone) and np.ptp(cone) > 0.1 * cone.mean()


def test_a_close_set_row_fills_whatever_gum_it_stands_on():
    """the near level's gum is wider than the plain one: a width of the tooth's own left a triggerfish's eight chisels standing as pegs (2 Jan). Planted: that width"""
    def open_(f, **k):
        d = dentition(**dict(dict(crown='incisor', n=4, rise=[1, 1, 1], **{'from': 0.0, 'to': 0.6}), **k)); d['teeth']['jaws']['up']['canines'] = []; out = []
        for edge in (0.05, 0.08):
            S = sorted(T.socketed(T.slots(d, True, edge), edge, 1.0, dict(too_small=0, no_room=0), 1e-6)); t = np.array([q[0] for q in S]) * edge; w = np.array([q[2] * q[3] for q in S]); assert len(S) == 4
            out.append(max([2 * t[0] - w[0]] + list(np.diff(t) - 0.5 * (w[1:] + w[:-1]))) / (0.15 * edge))      # (the widest gap, the midline's too, over a tooth's place)
        return max(out)
    assert open_(1, fill=0.86) < 0.16 and open_(1, wid=1.9) > 0.3, (open_(1, fill=0.86), open_(1, wid=1.9))


def test_a_jaw_has_no_gap_in_its_middle():
    """where the gum's first columns stand beside the midline, the arch still begins on it: the two middle teeth stood a whole tooth apart (triggerfish, 2 Jan)"""
    V, g = mouth(); d = dentition(crown='incisor', n=4, fill=0.86, rise=[1, 1, 1], **{'from': 0.0, 'to': 0.6}); d['teeth']['jaws']['up']['canines'] = d['teeth']['jaws']['lo']['canines'] = []
    off = np.abs(V[g['at']][:, 2]) > 0.0025; g = dict(g, **{k: g[k][off] for k in ('crest', 'at', 'way', 'jaw', 'u', 'r')}, over=g['over'][:, off]); R = NT.grow(V, d, g, 1.0)
    z = np.sort([R['V'][(R['of'] == t) & (R['H'] == 0)][:, 2].mean() for t in range(R['stats']['built'])]); up = z[::2]; gap = np.diff(up); assert len(up) == 8 and gap[3] < 1.1 * gap[2], gap
