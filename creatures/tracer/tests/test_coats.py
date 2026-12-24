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
