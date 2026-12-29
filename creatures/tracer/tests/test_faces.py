"""species_tracer.faces: a face read on a photo lands in the record where it was read."""
import copy
import numpy as np
from species_tracer import faces

F = dict(photo='x.jpg', mouth=[[0, -0.2], [3, -1.5], [7, -3.5]], maxilla=[[1, 0], [9, -4]], maxilla_h=2.5, lip_up=[1.2, 0.9], lip_lo=[1.4, 1.0],
         preop=[[18, 7], [18.5, 0], [15, -6]], opercle=[[24, 11], [27.5, 1], [20, -8]])


def rec():
    return dict(SL=200.0, mouth=dict(seam=[[0, 0], [10, -4]], rictus=10, corner=[10.5, -4.3, 5.0]),
                jaw=dict(maxilla=[[2, 0, 2], [8, -2, 4], [14, -5, 5]], maxKnob=[2, 0, 2], premax=[[0.5, -1, 0], [9, -3, 4]], dentary=[[0.2, -3, 1], [13, -7, 5]]),
                lips=dict(upEdge=[[0.6, -1, 1], [6, -2, 3], [12, -5, 4]], upFront=dict(c=[0.6, -1, 0]), upRoll=dict(out=0.4), thick=dict(up=[2, 1.5], lo=[2, 1.5])),
                skeleton=dict(gills=dict(preopercle=[[30, 15, 7], [31, 0, 8], [25, -10, 5]], subopercle=[[1, 1, 1]], opercle=dict(margin=[[45, 20], [44, -10]], tri=[[35, 10], [45, 20], [44, -10]]))))


def test_the_lines_land_where_they_were_read():
    R = faces.write(rec(), F); G = R['skeleton']['gills']
    assert np.allclose(R['mouth']['seam'][0], [0, -0.4]) and np.allclose(R['mouth']['seam'][-1], [14, -7]) and R['mouth']['rictus'] == 14
    assert np.allclose(R['jaw']['maxilla'][-1][:2], [18, -8]) and np.allclose(G['opercle']['margin'][1], [55, 2]) and np.allclose([p[:2] for p in G['preopercle']], np.array(F['preop']) * 2)
    assert np.allclose([p[:2] for p in G['opercle']['margin'] + G['subopercle'][1:]], np.array(F['opercle']) * 2)      # (one line, in its two parts)
    assert R['mouth']['maxilla_h'] == 0.025 and R['lips']['thick']['up'] == [2.4, 1.8] and R['lips']['upRoll']['out'] == 0.48 and faces.unread(R) == []


def test_reading_twice_changes_nothing_and_a_part_not_read_keeps_its_label():
    R = faces.write(rec(), F); Q = faces.write(copy.deepcopy(R), F)
    assert np.allclose(R['jaw']['maxilla'], Q['jaw']['maxilla'], atol=0.02) and R['mouth']['seam'] == Q['mouth']['seam']
    assert faces.unread(faces.write(rec(), dict(preop=F['preop']))) == ['mouth', 'lips', 'gill cover']


def test_the_covers_edge_is_cut_where_it_turns_forward():
    G = faces.write(rec(), dict(opercle=[[26, 9], [27, 3], [27, -3], [24, -9], [20, -12], [14, -14]]))['skeleton']['gills']
    assert G['opercle']['margin'][-1] == [48, -18] and [p[:2] for p in G['subopercle']] == [[48, -18], [40, -24], [28, -28]]


def test_an_eye_read_again_moves_the_eye_and_keeps_its_orbit_ratio():
    R = rec(); R['skeleton']['eye'] = dict(u=18.0, y=12.0, R=6.0, orbitR=7.5); e = faces.write(R, dict(eye=[9.25, 8.1, 3.3]))['skeleton']['eye']
    assert [e[k] for k in ('u', 'y', 'R', 'orbitR')] == [18.5, 16.2, 6.6, 8.25]


def test_a_nostril_is_the_photos_or_stays_unless_it_floats():
    R = rec(); R['skeleton']['eye'] = dict(u=36.0, y=12.0, R=6.0, orbitR=7.0); R['outline'] = dict(top=[[0, 2], [20, 14], [40, 26]]); R['nostrilA'] = dict(u=10.0, y=14.0, r=0.6); R['nostrilP'] = dict(u=22.0, y=11.0, r=0.6)
    Q = faces.write(copy.deepcopy(R), {}); a, p = Q['nostrilA'], Q['nostrilP']
    assert (p['u'], p['y']) == (22.0, 11.0) and '_origin' not in p                       # on the skin: kept
    assert a['_origin'].startswith('ESTIMATE') and a['u'] < p['u'] and a['y'] < 2 + 0.6 * a['u']      # it floated ahead of the forehead: under it now
    Q = faces.write(R, dict(nostrils=[None, [12.0, 5.0, 0.5]])); assert [Q['nostrilP'][k] for k in 'uyr'] == [24.0, 10.0, 1.0] and Q['nostrilP']['_origin'].startswith('MEASURED')


def test_a_stretch_of_the_back_is_read_again():
    R = rec(); R['outline'] = dict(top=[[0, 2], [17.99, 21], [22, 27], [30, 28], [40, 30]]); T = faces.write(R, dict(back=[[9, 10], [15, 13]]))['outline']['top']
    assert T == [[0, 2], [18, 20], [30, 26], [40, 30]]


def test_the_jaw_bones_lie_about_the_species_own_mouth():
    R = rec(); R['jaw']['dentary'] = [[0.2, 3, 1], [13, 4, 5]]; Q = faces.write(R, F)      # (a draft whose lower jaw lay above the mouth line)
    s = np.array(Q['mouth']['seam']); at = lambda P: np.array([p[1] - np.interp(p[0], s[:, 0], s[:, 1]) for p in P if p[0] <= s[-1, 0]])
    assert (at(Q['jaw']['dentary']) < 0).all() and (at(Q['jaw']['premax']) > 0).all() and (at(Q['lips']['upEdge']) > 0).all()


def test_a_small_steep_mouth_keeps_its_jaw_in_order():
    """a triggerfish's mouth, 2 % long and falling at 45 degrees (29 Dec): bones laid square off it ran ahead of the snout and were set back to one u, and the maker's curve broke; the lower jaw stayed over the lips"""
    import json, os
    from species_tracer import faces
    R = json.load(open(os.path.join(os.path.dirname(__file__), '..', '..', 'maker', 'records', 'rhinecanthus_aculeatus.json')))['record']
    faces.write(R, dict(mouth=[[.5, -2.4], [1.0, -2.9], [1.6, -3.6], [2.3, -4.4]], lip_up=[1.7, 1.1], lip_lo=[1.2, .8]))
    J = R['jaw']; low = lambda u: np.interp(u, *np.asarray(J['dentary'], float)[:, :2].T)
    for n in ('premax', 'dentary'): assert all(b[0] > a[0] for a, b in zip(J[n], J[n][1:])), n
    for n in ('innerTop', 'mandibleLow'): assert all(p[1] < low(p[0]) for p in J[n] if p[0] <= J['dentary'][-1][0]), n
