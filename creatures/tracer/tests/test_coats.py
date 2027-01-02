"""species_tracer.coats: a drawn fish whose marks are known, read back. Planted: a photo without the mark, a seed on the wrong colour."""
import os, sys
import numpy as np
from PIL import Image, ImageDraw
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.dirname(HERE))
from species_tracer import coats

W, H = 600, 300                                  # snout at (60, 150), tail base at (500, 150): 440 px = 1 SL; depth 0.36 SL


def fish(tmp_path, marks=True):
    im = Image.new('RGB', (W, H), (90, 160, 170)); d = ImageDraw.Draw(im); d.ellipse((60, 70, 500, 230), fill=(240, 200, 60))
    if marks:
        d.rectangle((200, 60, 230, 240), fill=(20, 20, 24))
        for y in (120, 150, 180): d.rectangle((300, y - 3, 420, y + 3), fill=(60, 120, 220))
        for k in range(24): x, y = 90 + 18 * (k % 6), 130 + 14 * (k // 6); d.ellipse((x - 3, y - 3, x + 3, y + 3), fill=(200, 30, 30))
        im.paste((120, 120, 120), (330, 140, 350, 162))      # something lying over the middle line
    p = str(tmp_path / 'fish.png'); im.save(p); x = np.linspace(0, 1, 60); y = 0.1818 * np.sqrt(np.maximum(1 - (2 * x - 1) ** 2, 0)) * 100
    T = dict(px=[W, H], snout=[10, 50], cbase=[500 / 6, 50], fins={}); R = dict(SL=100.0, outline=dict(top=np.c_[x * 100, y].tolist(), bot=np.c_[x * 100, -y].tolist()), paint=dict(marks=[1]))
    return p, T, R


SPEC = dict(ground=[[25, 38], [48, 33], [75, 50]], smooth_SL=0.002,
            hide=[dict(poly=[[54, 45], [59, 45], [59, 55.5], [54, 55.5]], flow=0)],
            layers=[dict(name='bar', seeds=[[35.8, 50]]),
                    dict(name='lines', seeds=[[52, 50]], local=dict(axis=[-1, 0, -1], SL=0.02, over=6), within=[[48, 30], [72, 30], [72, 70], [48, 70]]),
                    {'name': 'spots', 'as': 'spots', 'seeds': [[15, 43.3]], 'within': [[13, 38], [33, 38], [33, 62], [13, 62]], 'min_SL': 0.005}])


def test_marks_come_back_where_they_are_drawn(tmp_path):
    p, T, R = fish(tmp_path); marks, fields, S, rep = coats.read(SPEC, p, T, R); bar, lines, spots = marks
    o = np.array(bar['prepattern']['outlines']); assert len(o) == 1 and abs(o[0][:, 0].min() - 140 / 440) < 0.009 and abs(o[0][:, 0].max() - 170 / 440) < 0.009, rep
    assert o[0][:, 1].max() > 1.02 and o[0][:, 1].min() < -1.02                                    # it runs over the back and the belly, not up to a rim of ground
    L = lines['prepattern']['outlines']; assert len(L) == 3, rep                                     # the covered one is carried through in one piece
    h = sorted(float(np.mean(np.array(q)[:, 1])) for q in L); assert abs(h[1]) < 0.06 and h[2] > 0.3 and h[0] < -0.3
    assert all(abs(np.array(q)[:, 0].max() - 360 / 440) < 0.012 and abs(np.array(q)[:, 0].min() - 240 / 440) < 0.012 for q in L)
    assert rep['spots']['spots'] == 24 and abs(spots['size_SL'] - 7 / 440) < 0.003 and spots['class'] == 'spots' and 'prepattern' not in spots      # many alike: biology only, the maker grows them
    assert all(m['kind'] == 'grown' and len(m['lab']) == 3 and m['_origin'] for m in marks)
    assert coats.write(R, dict(set=dict(ground=dict(back=dict(lab=[1, 2, 3])))), marks)['paint']['ground']['back']['lab'] == [1, 2, 3] and R['paint']['marks'] is marks


def test_no_mark_on_the_photo_no_mark_read(tmp_path):
    p, T, R = fish(tmp_path, marks=False); marks, _, _, rep = coats.read(dict(SPEC, hide=[], layers=SPEC['layers'][1:2]), p, T, R)
    assert marks == [] and rep['lines'] == 'NOT FOUND'


def test_a_yellow_back_runs_on_under_its_bars(tmp_path):
    """a colour that lies under another (a bar across a yellow back) is read in one piece, with no pale seam along the bar; without `hide` of its own it breaks there"""
    p, T, R = fish(tmp_path, marks=False); im = Image.open(p); d = ImageDraw.Draw(im); a = np.asarray(im).copy(); y, x = np.mgrid[0:H, 0:W]; body = (a == (240, 200, 60)).all(-1)
    a[body] = (225, 225, 222); a[body & (y < 125) & (x > 180)] = (235, 200, 20); a[body & (x > 260) & (x < 290)] = (20, 20, 60); Image.fromarray(a).save(p)
    back = dict(name='back', seeds=[[38, 33], [55, 33]]); bar = dict(name='bar', seeds=[[45.8, 50]]); S = dict(ground=[[40, 60], [60, 60]], layers=[back, bar])
    cut = coats.read(S, p, T, R)[0][0]['prepattern']['outlines']; assert len(cut) == 2
    whole = coats.read(dict(S, layers=[dict(back, hide=[dict(poly=[[42, 20], [49.5, 20], [49.5, 45], [42, 45]], flow=0)]), bar]), p, T, R)[0][0]['prepattern']['outlines']; assert len(whole) == 1


def test_a_living_fish_is_read_against_its_own_back(tmp_path):
    """heights are shares of the photographed fish's own half depth, whatever the record's outline is (a hunched specimen)"""
    p, T, R = fish(tmp_path); a = coats.read(dict(SPEC, layers=SPEC['layers'][1:2]), p, T, R)[0][0]['prepattern']['outlines']
    P = lambda Q: [[10 + q[0] / 100 * (500 / 6 - 10), 50 - q[1] / 100 * (500 / 6 - 10) * W / H] for q in Q]; own = dict(id='drawn', px=T['px'], snout=T['snout'], cbase=T['cbase'], top=P(R['outline']['top']), bot=P(R['outline']['bot']))
    R['outline']['top'] = [[x, 1.5 * y] for x, y in R['outline']['top']]; m = coats.read(dict(SPEC, layers=SPEC['layers'][1:2], photo=own), p, None, R)[0][0]; b = m['prepattern']['outlines']
    h = lambda O: sorted(float(np.mean(np.array(q)[:, 1])) for q in O); assert np.allclose(h(a), h(b), atol=0.01) and 'drawn' in m['_origin']


def test_a_line_a_scale_row_goes_on_under_the_side_fin(tmp_path):
    """upright lines drawn as dashes, one a scale, are read as lines (along_SL), and under a fin that lies over them the skin beside it stands in (hide `from`): carried
    across, the fine lines there were wiped away"""
    p, T, R = fish(tmp_path, marks=False); im = Image.open(p); d = ImageDraw.Draw(im)
    for x in range(200, 420, 11):
        for y in range(105, 195, 9): d.rectangle((x, y, x + 3, y + 5), fill=(150, 40, 40))
    d.rectangle((250, 100, 294, 200), fill=(40, 90, 220)); im.save(p); fin = [[41.4, 33], [49.3, 33], [49.3, 67.3], [41.4, 67.3]]
    L = dict(name='lines', seeds=[[25, 50]], local=dict(axis=[-1, 1, 0], SL=0.012, over=3), within=[[32, 36], [70, 36], [70, 64], [32, 64]], min_SL=0.006, smooth_SL=0.0008); S = dict(ground=[[25, 50]], smooth_SL=0.0015, layers=[L])
    read = lambda **k: [np.array(o) for o in coats.read(dict(S, **k), p, T, R)[0][0]['prepattern']['outlines']]
    under = lambda O: sum((o[:, 0].mean() * 440 + 60 > 252) & (o[:, 0].mean() * 440 + 60 < 292) & (np.ptp(o[:, 1]) > 0.7) for o in O)
    along = dict(L, local=dict(L['local'], along_SL=0.015, over=2)); f = [{'poly': fin, 'from': [55 / 6, 0]}]; whole = read(layers=[along], hide=f)
    assert under(whole) >= 4 and sum(np.ptp(o[:, 1]) > 0.7 for o in whole) >= 18, [round(float(np.ptp(o[:, 1])), 2) for o in whole]
    assert under(read(layers=[along], hide=[dict(poly=fin, flow=0)])) <= 1 and all(np.ptp(o[:, 1]) < 0.3 for o in read(hide=f))      # (planted: carried across; not joined)


def test_a_colour_is_a_rival_only_where_its_layer_may_lie(tmp_path):
    """the redder end of a pink band stays the band's, though another layer, elsewhere on the fish, is redder still"""
    p, T, R = fish(tmp_path, marks=False); im = Image.open(p); d = ImageDraw.Draw(im); d.rectangle((150, 140, 220, 160), fill=(240, 130, 150)); d.rectangle((221, 140, 260, 160), fill=(215, 80, 90)); d.rectangle((400, 130, 440, 170), fill=(170, 30, 40)); im.save(p)
    band, root = dict(name='band', seeds=[[30, 50]]), dict(name='root', seeds=[[70, 50]]); S = dict(ground=[[50, 35], [50, 65]], layers=[band, root])
    end = lambda s: np.array(coats.read(s, p, T, R)[0][0]['prepattern']['outlines'][0])[:, 0].max() * 440 + 60
    assert end(S) < 225 and end(dict(S, layers=[band, dict(root, within=[[63, 40], [76, 40], [76, 60], [63, 60]])])) > 255


def test_a_coat_off_two_photos(tmp_path):
    """the face off one photo, the flank off another: each part keeps its own photo, and both stand in the record in the order of the parts"""
    import json
    p, T, R = fish(tmp_path); q = str(tmp_path / 'half.png'); Image.open(p).resize((W // 2, H // 2), Image.LANCZOS).save(q); P = lambda Q: [[10 + a / 100 * (500 / 6 - 10), 50 - b / 100 * (500 / 6 - 10) * W / H] for a, b in Q]
    own = dict(id='drawn', px=[W, H], snout=T['snout'], cbase=T['cbase'], top=P(R['outline']['top']), bot=P(R['outline']['bot'])); part = lambda k, px: dict(SPEC, hide=[], layers=SPEC['layers'][k:k + 1], photo=dict(own, px=px))
    json.dump(dict(parts=[part(0, [W, H]), part(2, [W // 2, H // 2])]), open(tmp_path / 's.json', 'w')); json.dump(dict(record=R), open(tmp_path / 'r.json', 'w'))
    coats.main([str(tmp_path / 's.json'), str(tmp_path / 'r.json'), f'{p},{q}', '-', str(tmp_path / 'o.json')]); M = json.load(open(tmp_path / 'o.json'))['record']['paint']['marks']
    assert [m['name'] for m in M] == ['bar', 'spots'] and abs(np.array(M[0]['prepattern']['outlines'][0])[:, 0].min() - 140 / 440) < 0.009


def test_rows_are_blades_on_the_scale_rows():
    """fine lines grown on the scale rows (coats.rows): as many as the spacing says, each a slim pointed blade inside its reach, none over its neighbour, the same every time."""
    from species_tracer.coats import rows
    Q = dict(SL=0.0155, s=[0.33, 0.93], h=[-0.88, 0.62], w=0.3, second=0.68, blade_h=0.62, bow_SL=0.006, fine_to=0.45, dash_from=0.78)
    O = rows(Q); assert O == rows(Q)
    A = [np.array(o) for o in O]; mid = np.array([a[:, 0].mean() - 0.006 * (1 - a[:, 1].mean() ** 2) for a in A]); i = np.round((mid - 0.33) / (0.6 / 39)).astype(int)
    assert len(set(i)) == 40 and np.abs(mid - 0.33 - i * 0.6 / 39).max() < 0.25 * 0.0155
    for a in A:
        n = len(a) // 2; b = a[n:, 0][::-1] - a[:n, 0]; assert 0 < b.max() <= 0.31 * 0.0155 and b[0] < 0.6 * b.max() and b[-1] < 0.6 * b.max()      # pointed at both ends
        assert a[:, 1].min() >= -0.89 and a[:, 1].max() <= 0.63


def test_a_line_of_beads_swells_once_a_scale():
    """a moon wrasse's red lines are pigment on each scale's own edge: with `bead` a line swells once a scale row and never tears, and its neighbour swells half a row lower."""
    from species_tracer.coats import rows
    Q = dict(SL=0.0155, s=[0.3, 0.6], h=[-0.9, 0.7], w=0.4, second=1.0, blade_h=1.05, gap_h=0.05, bead=[0.27, 0.4, 0.003]); A = [np.array(o) for o in rows(Q)]; swell = {}
    for a in A:
        n = len(a) // 2; b = (a[n:, 0][::-1] - a[:n, 0])[2:-2]; h = a[:n, 1][2:-2]; assert b.min() > 0 and b.max() <= 1.41 * 0.4 * 0.0155
        up = np.flatnonzero((b[1:-1] > b[:-2]) & (b[1:-1] > b[2:])) + 1; k = int(round((a[:, 0].mean() - 0.3) / (0.3 / 19))) % 2; swell.setdefault(k, []).extend(h[up] / 0.27 % 1)
    low, high = (np.angle(np.mean(np.exp(2j * np.pi * np.array(swell[k])))) for k in (0, 1)); assert abs(abs(np.angle(np.exp(1j * (low - high)))) - np.pi) < 0.5


def test_a_toothed_bar_keeps_only_its_course():
    """coats.trend: the teeth one fish's scales cut into a bar go, its course, breadth and reach stay. Planted: the bar as traced."""
    from species_tracer.coats import trend
    h = np.linspace(-0.8, 1.2, 60); mid = 0.4 + 0.03 * h ** 2; tooth = 0.008 * np.sign(np.sin(2 * np.pi * h / 0.18)); O = np.r_[np.c_[mid - 0.05 + tooth, h], np.c_[mid + 0.05 + tooth, h][::-1]].tolist()
    def read(o):
        o = np.array(o); out = []
        for side in (-1, 1):
            q = o[np.sign(o[:, 0] - 0.4 - 0.03 * o[:, 1] ** 2) == side]; q = q[(q[:, 1] > -0.6) & (q[:, 1] < 1.0)]; out.append(q[:, 0] - (0.4 + 0.03 * q[:, 1] ** 2))
        return max(np.ptp(v) for v in out), np.median(out[1]) - np.median(out[0]), np.ptp(o[:, 1])
    rough, wide, tall = read(trend(O, 0.036)); assert rough < 0.006 and abs(wide - 0.1) < 0.006 and abs(tall - 2.0) < 0.01, (rough, wide, tall)
    assert read(O)[0] > 0.014


def test_a_marks_zone_holds_its_whole_outline():
    """at a snout's tip heights run far past 1: a zone that stops at 1.3 leaves a hole in the mark there (titan triggerfish's lower lip, 2 Jan)"""
    m = coats._mark(dict(name='lip'), [70, 5, 2], [[[-0.1, 0.4], [0.05, 0.1], [0.02, -3.0], [-0.1, -8.0]]], 'test')
    assert m['zone']['h_bottom'] < -8.0 and m['zone']['h_top'] == 1.3
