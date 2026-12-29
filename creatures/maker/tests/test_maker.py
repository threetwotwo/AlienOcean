"""Smoke test: the proof record builds, its openings pass, and every planted fault is caught. Run: pytest creatures/maker/tests"""
import json, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); sys.path.insert(0, ROOT)
from creature_maker.build import build
from creature_maker.checks import check

REC = os.path.join(ROOT, 'records', 'beryx_splendens.json')


def test_proof_record(tmp_path):
    out = str(tmp_path / 'beryx')
    build(REC, out, res=64, dense_form=False, log=lambda *a: None)
    R = check(out, REC, with_planted=True)
    assert R['OP1_pass'], R['OP1_topology']
    assert R['OP2_pass']
    assert R['P3_pass'] and R['IC1_pass'] and R['EY1_pass']
    # Two face gates fail on the proof record's own form, and are pinned as failing here (not left out): if either is fixed this test
    # must be updated, and their planted catches, vacuous over a failing baseline, are not counted.
    # FJ2: the loft's x = 0 section is a front disc 2.2 % SL wide at the mouth's height (form.NOSE_CAP), and the side-view mouth line
    # gives the lip no fall across it (y is a function of x), so the lip runs straight across the disc from the front: 2.5 % SL against
    # 2 % SL. More lip points on the disc leave it straight; the fault is the form's nose, not the lip's sampling (critic loop round 3b).
    # FJ3: the eye socket's rim steps 1.5 % SL (a report-level gate of round 3; the eye's socket is not this round's lever).
    known = {'FJ2': R['FJ2_pass'], 'FJ3': R['FJ3_pass']}
    assert known == {'FJ2': False, 'FJ3': False}, known
    vac = {f'{k} planted baseline passes' for k in known} | {k for k in R['PLANTED_caught'] if k.startswith(('FJ2 (', 'FJ3 ('))}
    assert all(v for k, v in R['PLANTED_caught'].items() if k not in vac), R['PLANTED_caught']
    assert R['SIL1_pass'] is False and R['SIL1_reference'] is None      # no traced outline for the proof record yet
    assert set(R['SR1_range']) == {'gape', 'flare', 'bend', 'wave', 'arch', 'combo'}


def test_style_deviation_reaches_the_form():
    from creature_maker.record import adapt
    a, b = adapt(REC), adapt(REC, dict(eye=1.5, mouth=1.2, girth=0.8))
    assert abs(b['eye']['d'] / a['eye']['d'] - 1.5) < 1e-9 and b['style'] == dict(eye=1.5, mouth=1.2, girth=0.8)
    assert abs(b['outline']['hw'][3][1] / a['outline']['hw'][3][1] - 0.8) < 1e-9


def test_export_rig_is_the_stress_pose(tmp_path):
    """the jaw and gill-cover bones skin the cage into exactly the stress test's poses (rig.skin == pose.gape / pose.flare), and a
    jaw pivot moved by 2 % SL is caught (planted)."""
    from creature_maker.record import adapt
    from creature_maker import rig
    out = str(tmp_path / 'beryx'); build(REC, out, res=64, dense_form=False, log=lambda *a: None)
    C = json.load(open(os.path.join(out, 'cage.json'))); V = np.load(os.path.join(out, 'cage.npz'))['V']; rec = adapt(REC, C.get('style'))
    bl = rig.bones(C, V, rec); W, info = rig.weights(C, V, rec)
    assert np.allclose(sum(W.values()), 1.0)
    g = rec.get('gape_deg', 30.0); gd = {'jaw': g}; gd.update({b['name']: b['share'] * g for b in bl if b['name'] == 'hyoid'})   # the throat bar turns with the jaw
    assert np.abs(rig.skin(V, W, bl, gd) - rig.stress_pose(C, V, rec, 'gape', g)).max() < 1e-9
    assert np.abs(rig.skin(V, W, bl, rig.flare_moves(bl, 23)) - rig.stress_pose(C, V, rec, 'flare', 23)).max() < 1e-9   # covers (+ fans with a gill V)
    bad = [dict(b, pivot=[b['pivot'][0] + 0.02, b['pivot'][1], b['pivot'][2]]) if b['name'] == 'jaw' else b for b in bl]
    assert np.abs(rig.skin(V, W, bad, gd) - rig.stress_pose(C, V, rec, 'gape', g)).max() > 1e-3


def test_swim_clip_loops(tmp_path):
    """the swim engine on the cage: one beat at cruise closes on itself, the tail swings wider than the head, and the extras carry
    what the school system reads. The proof record has no gait yet, so this test lends it the trevally record's motion block
    (an ESTIMATE in that record too); a record without one must fail loudly."""
    import shutil, pytest
    if shutil.which('node') is None: pytest.skip('node not installed')
    from creature_maker.record import adapt
    from creature_maker import checks, rig, swim_clip
    out = str(tmp_path / 'beryx'); build(REC, out, res=64, dense_form=False, log=lambda *a: None)
    C = json.load(open(os.path.join(out, 'cage.json'))); V = np.load(os.path.join(out, 'cage.npz'))['V']; rec = adapt(REC, C.get('style'))
    raw = json.load(open(REC)); bl = rig.bones(C, V, rec)
    with pytest.raises(KeyError): swim_clip.model(C, V, dict(raw, body={}), bl)
    raw['body'] = dict(raw.get('body', {}), motion=dict(A=0.1, alpha=3.4, lam=1.0, St=0.3, U=1.5, f=3.0, alphaSlope=0.6, alphaMin=2.8, alphaMax=4.4))
    R = swim_clip.clips(C, V, raw, bl)
    assert R['loop_err'] < 1e-4
    env = R['extras']['wave']['amplitude_envelope_BL']
    assert env[-1][1] > 2 * env[0][1] > 0
    for k in ('wave', 'beat_law', 'clips', 'amp_law'): assert k in R['extras']
    bs = R['extras']['wave']['envelopes_by_speed']          # shader blends between speeds: rising beat, U_rec entry = the main table
    assert len(bs) == 3 and [b['U_BLps'] for b in bs] == sorted(b['U_BLps'] for b in bs)
    assert bs[0]['beat_Hz'] < bs[1]['beat_Hz'] < bs[2]['beat_Hz'] and bs[0]['rows'] == env
    assert all(len(r) == 3 for b in bs for r in b['rows']) and bs[0]['rows'] != bs[2]['rows']
    assert all(b['loop_closure_BL'] < 1e-4 for b in bs)
    bw = R['extras']['beat_law']            # the published law reproduces every measured beat
    for b in bs: assert abs(bw['f_rec_Hz'] * (bw['c_BLps'] + b['U_BLps']) / (bw['c_BLps'] + bw['U_rec_BLps']) - b['beat_Hz']) < 2e-3
    # a cruise below the gait's steady band (the engine swims burst-and-coast there): the loop is taken at the band's floor and closes
    raw['body']['motion'] = dict(raw['body']['motion'], U=0.968, f=1.452)
    R2 = swim_clip.clips(C, V, raw, bl); st = R2['extras']['steady']
    bw = R2['extras']['beat_law']
    for b in R2['extras']['wave']['envelopes_by_speed']: assert abs(bw['f_rec_Hz'] * (bw['c_BLps'] + b['U_BLps']) / (bw['c_BLps'] + bw['U_rec_BLps']) - b['beat_Hz']) < 2e-3
    assert R2['loop_err'] < 1e-4 and st['U_loop_BLps'] == st['U_min_BLps'] > st['U_rec_BLps'] == 0.968


def test_traced_fin_outline_sets_the_silhouette(tmp_path):
    """a fin outline read off a reference goes into the record (skeleton.median.<fin>.edge) and the rebuilt fish matches
    that reference better than the guessed fins (heights and a lean) did: the record is the input, the outline the test."""
    from creature_maker.record import adapt
    from creature_maker import silhouette as S
    out = str(tmp_path / 'a'); build(REC, out, res=64, dense_form=False, log=lambda *a: None)
    C = json.load(open(os.path.join(out, 'cage.json'))); V = np.load(os.path.join(out, 'cage.npz'))['V']; rec = adapt(REC)
    ref = dict(side=S.outline_of(C, V), side_body=S.outline_of(C, V, fins=False))
    for m in rec['fins']['median']:                 # the "photo": every median fin 30 % taller than the record's guess
        a, b = m['base']; sg = 1 if m['top'] else -1
        ref['side'] = [[x, y * 1.3] if a - 0.02 <= x <= b + 0.08 and y * sg > 0 else [x, y] for x, y in ref['side']]
    before = S.score(C, V, rec, ref)['SIL1_iou']
    E = S.fin_edges(ref, rec); E.pop('_faults')
    D = json.load(open(REC)); SL = D['record']['outline']['end']; M = D['record']['skeleton']['median']
    key = {'dorsal1': 'd1', 'dorsal2': 'd2', 'anal': 'an', 'dorsal': 'd', 'caudal': 'caudal'}
    for k, P in E.items(): M[key[k]]['edge'] = [[x * SL, y * SL] for x, y in P]
    if 'caudal' in E: M['caudal']['lobes'] = False      # (this outline is one fish's own, not the average of many: its two lobes are as they are, fins.uneven)
    rp = str(tmp_path / 'traced.json'); json.dump(D, open(rp, 'w'))
    out2 = str(tmp_path / 'b'); build(rp, out2, res=64, dense_form=False, log=lambda *a: None)
    C2 = json.load(open(os.path.join(out2, 'cage.json'))); V2 = np.load(os.path.join(out2, 'cage.npz'))['V']
    after = S.score(C2, V2, adapt(rp), ref)['SIL1_iou']
    assert after > before and after >= 0.93, (before, after)


def test_skin_uv_islands_are_fold_free_twins(tmp_path):
    """the two halves of the skin flatten without a fold or an overlap, SLIM runs on both, and the right island is the
    left one half a texture lower (the bake's left/right check, P6, reads twin texels)."""
    from scipy.spatial import cKDTree
    out = str(tmp_path / 'beryx'); build(REC, out, res=64, dense_form=False, log=lambda *a: None)
    R = check(out, REC, sweep=False)
    assert R['P5_uv_folded_faces'] == 0 and R['P5_uv_overlap_texels'] == 0 and R['P5_uv_relaxed'] and R['P5_pass'], {k: v for k, v in R.items() if k.startswith('P5')}
    C = json.load(open(os.path.join(out, 'cage.json'))); V = np.load(os.path.join(out, 'cage.npz'))['V']
    side = lambda sg: np.array([uv for f, t, u in zip(C['faces'], C['ftag'], C['uv']) if t in ('body', 'eye', 'mouth', 'cap') and (V[f, 2].mean() >= 0) == (sg > 0) for uv in u])
    L, Rt = side(1), side(-1)
    assert L[:, 1].min() > 0.5 > Rt[:, 1].max()
    assert cKDTree(L - [0, 0.5]).query(Rt)[0].max() < 1.5 / 4096         # twins to within a texel and a half at 4K


def test_bake_keeps_interior_and_linings_off_the_skin_maps(tmp_path):
    """the export bake (Blender) on the proof record: no patch of the normal map faces into the skin and both sides carry the
    same map. Baking the cavity and gill passage faces into the skin's own image (they have their own UV island, laid over
    the skin's) put backwards patches on the cheek and throat of one side: P6 must be clean, and the same fault planted
    back (interior faces left on the skin's bake target) must be caught."""
    import shutil, subprocess, pytest
    pytest.importorskip('bpy')
    if shutil.which('node') is None: pytest.skip('node not installed (swim clips)')
    from creature_maker import checks
    from PIL import Image
    D = json.load(open(REC))          # the proof record has no gait yet: lend it one, as test_swim_clip_loops does
    D['body'] = dict(D.get('body', {}), motion=dict(A=0.1, alpha=3.4, lam=1.0, St=0.3, U=1.5, f=3.0, alphaSlope=0.6, alphaMin=2.8, alphaMax=4.4))
    rp = str(tmp_path / 'rec.json'); json.dump(D, open(rp, 'w'))
    # (at res 256 the scales tilt 7-8 % of the texels on the fully scaled trunk and tail, under P6's 10 %: the tail third passed on
    # the stub's own cage-to-form mismatch at the body's end, 49 % of its last twelfth, gone once the peduncle closes on the cage's
    # rings, critic loop round 1: 0.131 -> 0.092. At 512 the scales show: 0.41 / 0.35. Round 6: relief only where a scale spans at least
    # maps.NYQ_LO texels, whole from NYQ_HI; the proof record's scales are 4-7 texels at 512, so the bake runs at 1024)
    out = str(tmp_path / 'beryx'); build(rp, out, res=1024, log=lambda *a: None)

    def bake(env=None):
        p = subprocess.run([sys.executable, '-m', 'creature_maker', 'glb', out, '--record', rp], cwd=ROOT, capture_output=True, text=True, env=dict(os.environ, **(env or {})))
        assert p.returncode == 0, p.stderr[-800:]
        N = np.asarray(Image.open(os.path.join(out, 'body_normal.png'))).astype(float)[..., :3] / 127.5 - 1
        return checks.p6(N, np.load(os.path.join(out, 'body_mask.npy'))[::-1])
    Zc = np.load(os.path.join(out, 'cage.npz'))
    rim_z = lambda: checks.rim_lean(json.load(open(os.path.join(out, 'cage.json'))), Zc['V'], Zc['VN'], np.asarray(Image.open(os.path.join(out, 'body_normal.png'))).astype(float)[..., :3] / 127.5 - 1)
    good = bake()
    assert good['P6_pass'] and rim_z()['P6_rim_pass'] and rim_z()['P6_wall_pass'], (good, rim_z())
    # the walls under the plates' edges are the cage's (cage/plates.edge): their faces keep flat in the map. Baked from the form's
    # bevel again, the edge is in the map a second time over the wall and the plate's flat top beside it, and P6 sees it there
    assert json.load(open(os.path.join(out, 'cage.json')))['walls']
    bake(dict(CREATURE_PLANT_BAKE_FAULT='plate_walls_baked')); r_wall = rim_z()
    assert not r_wall['P6_wall_pass'] and r_wall['P6_rim_pass'], r_wall
    # the lip's roll into the mouth is the cage's too (its rim loop is the lining's, not snapped): flat in the map. Baked from the
    # form again it carries the outer lip's lean (the lighter upper lip band, export PR #277), and P6_roll sees the map tilt there
    bake(); r_good = rim_z(); assert r_good['P6_roll_pass'] and r_good['P6_roll_texels'] > 0, r_good
    bake(dict(CREATURE_PLANT_BAKE_FAULT='lip_roll_baked')); r_roll = rim_z()
    # (lips that are the cage's own rows lie nearer the form, so there is less of its lean to carry: read as so many times the clean map's tilt)
    assert 1 - r_roll['P6_roll_z_p10'] > 2 * max(1 - r_good['P6_roll_z_p10'], 0.0015), (r_good, r_roll)
    bad = bake(dict(CREATURE_PLANT_BAKE_FAULT='interior_on_skin'))
    assert not bad['P6_pass'] and bad['P6_backward_texels'] > 20 * max(good['P6_backward_texels'], 1), bad
    # skin turns in round a rim: the lining at the lips and gill slits carries the skin's colour (EX9), and with the lining
    # mucosa pink right from the rim again the check must see it
    rim = lambda: checks.rim_colour(json.load(open(os.path.join(out, 'cage.json'))), checks._lin(os.path.join(out, 'body_base.png')), checks._lin(os.path.join(out, 'interior_base.png')))
    r_good = rim(); assert r_good['EX9_pass'] and r_good['EX9_rim_vertices'] > 40, r_good
    bake(dict(CREATURE_PLANT_BAKE_FAULT='lining_pink_at_rim')); r_bad = rim()
    assert not r_bad['EX9_pass'] and r_bad['EX9_rim_colour_diff_p95'] > 3 * checks.EX9_DIFF_MAX, r_bad
    # the wall of the mouth is mucosa: gill red stays in the passages (EX10); with the tissue set per vertex again the hole's
    # loop carries its red out over the cavity wall and the check must see it
    wall = lambda: checks.cavity_wall_colour(json.load(open(os.path.join(out, 'cage.json'))), checks._lin(os.path.join(out, 'interior_base.png')))
    w_good = wall(); assert w_good['EX10_pass'], w_good
    bake(dict(CREATURE_PLANT_BAKE_FAULT='gill_red_on_cavity_wall')); w_bad = wall()
    assert not w_bad['EX10_pass'] and w_bad['EX10_cavity_red_texels'] > 0, w_bad
    # the lining is lit as it is seen, with the mouth open (EX11); baked with the lips shut again the wall behind the lips is
    # all floor with a dither where a ray gets out, and the check must see it
    light = lambda: checks.lining_light(json.load(open(os.path.join(out, 'cage.json'))), np.asarray(Image.open(os.path.join(out, 'interior_orm.png')).convert('RGB'), float)[..., 0] / 255)
    bake(dict(CREATURE_PLANT_BAKE_FAULT='lining_lit_with_the_mouth_shut')); l_bad = light()
    bake(); l_good = light()
    assert l_good['EX11_pass'] and not l_bad['EX11_pass'] and l_bad['EX11_cavity_lit_share'] < 0.6 * l_good['EX11_cavity_lit_share'], (l_good, l_bad)
    # the skin's shading stops at the lips: with the lip normals averaged into the lining again (the edges between skin and
    # interior faces left smooth) the map must lean the other way over every skin face at a lip, and P6 sees it
    # on those faces (the map-wide percentile alone no longer trips its gate here: it did while plate walls used up most of its 1 %)
    # (head round 5: the lip's roll and the slit's moved lip keep a flat tangent normal, so the map no longer carries the counter-lean
    # there; the lean is in the GLB's own normals, lit as it stands, and P6_lip_normal reads them)
    assert checks.glb_lip_normals(out)['P6_lip_normal_pass'], checks.glb_lip_normals(out)
    bake(dict(CREATURE_PLANT_BAKE_FAULT='lips_shaded_with_lining'))
    r_lean = checks.glb_lip_normals(out)
    assert not r_lean['P6_lip_normal_pass'] and r_lean['P6_lip_normal_p95_deg'] > 3 * checks.P6_LIP_N_MAX_DEG, r_lean
    # and at the eye rims (skin face / orbit lining): smooth again, the skin round each eye carries the counter-lean
    # (streaks of highlight at the socket's edge), and P6 sees it on the faces round the rims while the lips stay clean
    bake(dict(CREATURE_PLANT_BAKE_FAULT='eye_rims_shaded_with_lining')); r_eye = rim_z()
    assert not r_eye['P6_eye_rim_pass'] and not r_eye['P6_rim_pass'] and r_eye['P6_rim_z_median'] >= checks.P6_RIM_Z_MED_MIN, r_eye
    # the skin round the eye is shaded as the form (EY8): with a ring of the cage's own round the eye again (0.7.0's first head
    # round: a loop of the eye patch sunk as a plate's gap, sharp loops, every face that touches the sunk loop kept out of the
    # bake) the patch is lit flat and darker than the head round it, with the patch's own outline, and the check must see it
    bake(dict(CREATURE_PLANT_BAKE_FAULT='eye_patch_kept_out_of_the_bake')); p_bad = checks.eye_patch_shade(out)
    assert not p_bad['EY8_pass'] and p_bad['EY8_eye_patch_occlusion'] < checks.EY8_AO_MIN, p_bad
    # the eye as exported: inside its triangle budget (lighter than the maker's first port), core glTF materials with their extras
    bake(); st = json.load(open(os.path.join(out, 'glb_stats.json'))); ex = checks.ex_checks(out, st)
    p_good = checks.eye_patch_shade(out)
    assert p_good['EY8_pass'] and p_good['EY8_eye_patch_off_form_deg'][1] < 0.5 * p_bad['EY8_eye_patch_off_form_deg'][1], (p_good, p_bad)
    assert rim_z()['P6_eye_rim_pass'] and ex['EX8_pass'] and ex['EX15_pass'], {k: v for k, v in ex.items() if k.startswith(('EX8', 'EX15'))}
    assert st['eye_tris_per_eye'] <= checks.EYE_TRIS_MAX < checks.EYE_TRIS_FIRST_PORT and st['eye_tris_per_eye_lod1'] <= checks.EYE_LOD1_TRIS_MAX
    from creature_maker.glbpatch import read
    js = read(os.path.join(out, 'fish.glb'))[0]; names = [m['name'] for m in js['meshes']]
    assert not any('lens' in n for n in names) and sum(n.startswith('eye_') for n in names) == 4, names     # iris + cornea an eye: the lens is in the iris's maps


def test_ventral_vs_from_the_record():
    """the lower-jaw V and the gill V are form plates, the slit has a ventral leg, and the hole loop matches the slit loop."""
    from creature_maker.record import adapt
    from creature_maker.form import Form
    from creature_maker.chart import Chart
    from creature_maker.cage import build_cage
    rec = adapt(REC); form = Form(rec)
    assert {'jaw.dentary', 'jaw.mandibleLow'} <= set(rec['defaults_used'])          # the proof record has no jaw bones: listed
    names = [p['name'] for p in form.PLATES]; cover = form.PLATES[names.index('gill cover')]
    assert 'mandible' not in names and len(cover['free']) == 2 and form.vedge['za'] < form.vedge['zc']     # one cover: its free margin is the rear edge, then the V; the rami are the jaw shell (no ridge plate)
    e = form.vedge; xm = 0.5 * (e['xa'] + e['xc']); te = float(form.vedge_th(xm)[0]); ths = te + np.linspace(-0.5, 0.5, 2001)
    S = form.loft_point(np.full(len(ths), xm), ths); arc = np.linalg.norm(S - form.loft_point(np.array([xm]), np.array([te])), axis=1)
    k_in, k_out = (int(np.argmax(np.where(m, -np.abs(arc - cover['bevel']), -9))) for m in (ths > te, ths < te))      # one bevel width either side of the edge, on the skin
    d_in, d_out = (float(form.sd_full(S[k:k + 1])[0] - form.sd_body(S[k:k + 1])[0]) for k in (k_in, k_out))
    assert d_out < d_in - 1e-4                                                      # the membrane stands proud outside the V edge only
    # the proof record's slit is 14 columns long, so the 17-edge cap leaves no leg that reaches the cavity slot; a cover
    # with a lower top (as most records have) gets the leg
    assert build_cage(form, Chart(form), rec).gill.info['ia'] is None
    rec['cover']['rear'] = rec['cover']['rear'][len(rec['cover']['rear']) // 2:]; form = Form(rec)
    B = build_cage(form, Chart(form), rec); g = B.gill.info
    assert g['ia'] is not None and g['ne'] == g['nj'] + g['i'] - g['ia'] <= 17
    for s in B.gill.slits:
        assert len(s['loop']) == len(s['hole']) == 2 * g['ne']
        assert abs(B.V[s['loop'][g['ne']]][2]) < abs(B.V[s['loop'][g['nj']]][2])    # the leg runs in toward the midline


def test_traced_cross_section_reaches_the_form_and_the_front_gate(tmp_path):
    """a traced section (outline.sections: widest above the middle, a thin keel below) is the loft's own shape at its station,
    the skin lies on it (rnorm = 1 on the boundary), and the front gate (SIL2) tells it from the default oval."""
    from creature_maker.record import adapt
    from creature_maker.form import Form
    from creature_maker import silhouette as S
    D = json.load(open(REC)); SL = D['record']['outline']['end']; s = np.linspace(-1, 1, 21)
    w = np.where(s > 0.3, np.sqrt(np.clip(1 - ((s - 0.3) / 0.7) ** 2, 0, 1)), np.clip(1 - np.abs((s - 0.3) / 1.3) ** 1.4, 0, 1) ** 0.9)
    D['record']['outline']['sections'] = [dict(u=0.4 * SL, w=[[float(a), float(b)] for a, b in zip(s, w)])]
    rp = str(tmp_path / 'sec.json'); json.dump(D, open(rp, 'w'))
    F = Form(adapt(rp)); x = np.full(5, 0.4); ss = np.array([-0.8, -0.3, 0.3, 0.6, 0.9])
    # the rows are faired by at most SECT_FAIR_TOL (2 %) of the section's half-size, measured from its centre: a little more in w where the side is steep
    assert np.allclose(F.wnorm(x, ss), np.interp(ss, s, w) / w.max(), atol=0.035) and F.SECT_FAIRED <= 0.02 + 1e-9
    th = np.linspace(0.1, np.pi - 0.1, 9); P = F.loft_point(np.full(9, 0.4), th); c, a, b = F.sec(0.4)
    assert np.allclose(F.rnorm(np.full(9, 0.4), (P[:, 1] - c) / a, P[:, 2] / b), 1, atol=1e-6)
    o1, o2 = str(tmp_path / 'oval'), str(tmp_path / 'sec')
    build(REC, o1, res=64, dense_form=False, log=lambda *a: None); build(rp, o2, res=64, dense_form=False, log=lambda *a: None)
    load = lambda o: (json.load(open(os.path.join(o, 'cage.json'))), np.load(os.path.join(o, 'cage.npz'))['V'])
    (C1, V1), (C2, V2) = load(o1), load(o2)
    ref = dict(front=S.outline2(C2, V2, 'front'))
    assert S.score2(C2, V2, ref)['SIL2_pass'] and not S.score2(C1, V1, ref)['SIL2_pass']


def _cage(rec_dict, tmp_path, name):
    """build the cage only (no maps) from a record dict; returns (cage dict as pose.py reads it, V, adapted record, form, builder)."""
    from creature_maker.record import adapt
    from creature_maker.form import Form
    from creature_maker.chart import Chart
    from creature_maker.cage import build_cage
    p = str(tmp_path / f'{name}.json'); json.dump(rec_dict, open(p, 'w'))
    rec = adapt(p); form = Form(rec); B = build_cage(form, Chart(form), rec); M, G = B.mouth, B.gill
    C = dict(faces=[list(map(int, f)) for f in B.mesh.faces], ftag=B.mesh.ftag, rolls=B.rolls(), junctions=B.junctions(), commissures=B.commissures,
             sharp=[[int(a), int(b)] for a, b in B.sharp], sink=sorted(int(v) for v in B.sink), walls=sorted(int(v) for v in getattr(B, 'walls', ())), plate_rows=B.plates.rows, nostrils=B.nostrils,
             xend=form.XEND, tail_edge=[int(v) for v in B.tail_ring], openings=dict(jr=M.jr, mouth_rows=[list(map(int, r)) for r in M.MROWS], mouth_lining_rows=M.NF,
                                           lip_rows=M.lip_rows, lip_gap=B.lip_gap, rictal=getattr(M, 'rictal', None), lip_sag=getattr(M, 'lip_sag', None), lip_space=getattr(M, 'lip_space', None),
                                           cavity_rows=[list(map(int, r)) for r in M.CROWS + M.DOME] + [[int(M.gut)]],
                                           gill_flaps=[list(map(int, s['A'])) for s in G.slits], gill_rows=[[list(map(int, r)) for r in s['rows']] for s in G.slits],
                                           jaw_joint=rec['jaw_joint'], opercle_hinge=rec['opercle_hinge'], eye_tissue=sorted(B.eye.get('tissue', [])),
                                           gill_v=dict(edge=[[float(x), float(form.vedge_z(x))] for x in np.linspace(form.vedge['xa'], form.vedge['xc'], 16)], under=form.vunder, apex=G.apex) if G.apex else None))
    return C, B.V, rec, form, B


def test_a_jaw_may_reach_back_past_the_eye(tmp_path):
    """planted: a long jaw and a small eye over it, wholly in front of the mouth's corner (grouper, 22 Dec 2026). The eye's patch used to end in front of the
    first ring behind the corner: 14 of its faces were sewn to vertices that were not there, and the build said nothing."""
    from creature_maker.mesh import CageMesh
    from creature_maker.pose import triangles, self_intersections
    raw = json.load(open(REC)); R = raw['record']; g = R['SL'] / 100; e = R['skeleton']['eye']
    M = np.array(R['mouth']['seam'], float); k = 12.5 * g / M[-1][0]; M[:, 0] *= k; M[:, 1] *= 1.2; R['mouth']['seam'] = M.tolist(); R['mouth']['rictus'] = 12.5 * g
    if R['mouth'].get('corner'): R['mouth']['corner'][:2] = R['mouth']['seam'][-1]
    e['R'], e['orbitR'], e['u'], e['y'] = 1.7 * g, 2.1 * g, 7.5 * g, 3.0 * g
    C, V, rec, form, B = _cage(raw, tmp_path, 'jaw_past_eye')
    assert B.T.XS[B.mouth.iK] > form.ex + form.er and all(b[1] > b[0] for b in B.blk)          # the case is the one meant
    assert min(min(f) for f in C['faces']) >= 0
    F = [f for f, t in zip(C['faces'], C['ftag']) if t in ('eye', 'mouth', 'body')]; assert self_intersections(V, triangles(F))[0] == 0
    try: CageMesh().add_face([0, 1, 2, -1], 'eye')
    except ValueError: return
    raise AssertionError('a face sewn to a missing vertex went through')


def test_jaws_enclose_the_mouth_line(tmp_path):
    """planted: an outline traced round an overhanging upper lip, its lower edge above the mouth line for the first 3 % SL
    (triggerfish, blenny, porcupinefish records). The form carries the outline round the seam, so the lips keep their width;
    without the rule they fell on the midline (z = 0) and the lip roll crossed the first loops."""
    from creature_maker.form import JAW_MIN
    raw = json.load(open(REC)); O = raw['record']['outline']
    O['bot'] = [[0.0, -0.2], [3.0, -0.2], [9.0, -0.2]] + [p for p in O['bot'] if p[0] > 9.5]      # the seam at x 9 is at y -6.2
    C, V, rec, form, B = _cage(raw, tmp_path, 'overhang')
    ml = np.array(rec['mouth']['line']); xs = np.linspace(0.002, ml[:, 0].max(), 20); ys = np.interp(xs, ml[:, 0], ml[:, 1])
    assert form.JAW_LIFT > 0.01 and (ys - form.BOT(xs)).min() > 0.8 * JAW_MIN and (form.TOP(xs) - ys).min() > 0.8 * JAW_MIN
    lips = np.array(B.mouth.LIP3); NT = len(lips)
    assert np.abs(lips[1:NT // 2, 2]).min() > 1e-3, np.abs(lips[1:NT // 2, 2]).round(4)      # every lip vertex off the midline
    C0, V0, rec0, form0, B0 = _cage(json.load(open(REC)), tmp_path, 'plain')
    assert form0.JAW_LIFT < 1e-6                                                             # a mouth inside its outline moves nothing


def test_lower_lip_tip_is_charted_under_the_mouth(tmp_path):
    """the snout chart's angle of a front-disc point: straight below the mouth tip is pi, not 2 pi (the lookup answered
    2 pi for every angle, and the loops under the chin started above the lips)."""
    C, V, rec, form, B = _cage(json.load(open(REC)), tmp_path, 'plain'); S = B.mouth.snout
    assert abs(float(S.disc_theta(np.array(S.y_m0 - 0.001), np.array(0.0))) - np.pi) < 1e-6
    assert 0.2 < float(S.disc_theta(np.array(S.y_m0), np.array(0.001))) < np.pi - 0.2
    assert abs(B.mouth.LIPT[len(B.mouth.LIPT) // 2] - np.pi) < 1e-6 and B.mouth.LIPT[0] < 1e-6


def test_jaw_field_holds_when_the_joint_sits_on_the_rictus(tmp_path):
    """planted: the jaw joint 0.5 % SL above the rictus (sweetlips, blenny records). The field's frame is the jaw's own
    line (mouth tip to joint), so the jaw is still the part under the mouth in front of the joint: the lip tips part by
    the whole gape, the upper head stays, and the throat far behind the joint stays. Framed on the line from rictus to
    joint the field turned a quarter turn: half weight on the throat floor far behind the joint, a fold at gape 10."""
    from creature_maker.pose import jaw_weights, OPEN_MIN, CORNER_JAW
    raw = json.load(open(REC)); R = raw['record']; xr, yr = R['mouth']['seam'][-1]
    R['skeleton']['jawJoint'] = [xr + 0.3, yr + 1.5]
    C, V, rec, form, B = _cage(raw, tmp_path, 'joint_on_rictus'); w = jaw_weights(C, V, rec); J = np.array(rec['jaw_joint'])
    lips = C['openings']['mouth_rows'][0]
    assert w[lips[len(lips) // 2]] - w[lips[0]] >= OPEN_MIN
    ml = np.array(rec['mouth']['line']); ml = ml[np.argsort(ml[:, 0])]
    skin = np.zeros(len(V), bool); skin[[v for f, t in zip(C['faces'], C['ftag']) if t in ('mouth', 'body') for v in f]] = True
    behind = V[:, 0] > J[0] + 0.08; above = skin & (V[:, 0] < ml[-1, 0] - 0.01) & (V[:, 1] > np.interp(V[:, 0], ml[:, 0], ml[:, 1]) + 0.01)
    assert w[behind].max() < 0.05 and above.sum() > 10 and w[above].max() < 0.05, (w[behind].max(), above.sum(), w[above].max())
    # (the front 0.3 of the mouth's length, 0.4 to 23 Dec: where the jaw's two halves are one bone. Behind that the skin between them hands over to the throat
    # bar in one slant, pose.FLOOR_CHIN)
    chin = skin & (V[:, 0] < 0.7 * ml[0, 0] + 0.3 * ml[-1, 0]) & (V[:, 1] < np.interp(V[:, 0], ml[:, 0], ml[:, 1]) - 0.01)
    # the chin goes with the jaw: in the open-mouth pose (jaw + throat bar) it sits where a rigid jaw turn puts it. (Read on the
    # jaw weight alone, > 0.95, until the throat bar: the jaw's fade now starts earlier on a wide gape and the bar takes the rest,
    # so the measure is the chin's place, not one bone's share)
    from creature_maker.pose import gape_pose, gape
    g = rec['gape_deg']; off = np.linalg.norm(gape_pose(C, V, rec, g)[chin] - gape(V, np.ones(len(V)), rec['jaw_joint'], g)[chin], axis=1)
    assert chin.sum() > 5 and w[chin].min() > 0.85 and off.max() < 0.0025, (chin.sum(), w[chin].min(), off.max())


def test_corner_blend_stops_short_of_the_lip_tips(tmp_path):
    """planted: the jaw joint as far behind the rictus as the mouth is long (trevally, damsel, hawkfish records). The
    corner's blend is capped at half the mouth, so the lip tips still part by the whole gape (GP1's opening share);
    uncapped they stood at 0.2 and 0.8 and the snout drooped with the jaw."""
    from creature_maker.pose import jaw_weights, OPEN_MIN, CORNER_JAW
    raw = json.load(open(REC)); R = raw['record']; xr, yr = R['mouth']['seam'][-1]
    R['skeleton']['jawJoint'] = [xr + 22.0, yr - 6.0]
    C, V, rec, form, B = _cage(raw, tmp_path, 'joint_far_behind'); w = jaw_weights(C, V, rec); lips = C['openings']['mouth_rows'][0]
    assert w[lips[len(lips) // 2]] - w[lips[0]] >= OPEN_MIN
    assert abs(w[lips[C['openings']['jr']]] - CORNER_JAW) < 1e-6                       # the corner itself keeps the dentary's share: the lip lies on that bar right back to it


def test_gill_slit_opens_as_a_lens(tmp_path):
    """the first passage row is designed all along each slit (flap lining under the flap, lip lining straight in), the
    slit's ends go with the skin round them and every lining vertex follows its own slit vertex: no crossing at rest
    between passage and skin, none in the real flare, and the flap's middle goes with the cover."""
    from creature_maker.pose import cover_weights, stress, self_intersections, triangles
    C, V, rec, form, B = _cage(json.load(open(REC)), tmp_path, 'plain')
    T = triangles(C['faces']); tt = [t for f, t in zip(C['faces'], C['ftag']) for _ in range(len(f) - 2)]
    _, pairs = self_intersections(V, T)
    assert not [p for p in pairs if 'gill' in (tt[p[0]], tt[p[1]])]
    w = cover_weights(C, V, rec)
    for s, rows in zip(C['openings']['gill_flaps'], C['openings']['gill_rows']):
        assert w[s].max() > 0.5 and w[s[0]] < w[s].max()                               # open in the middle, closing toward the ends
        for r, row in enumerate(rows[1:-1], 1):
            assert np.allclose(w[row], w[rows[0]] * (1 - r / (len(rows) - 1)))         # lining follows its slit vertex
    assert stress(C, V, rec)['GF1_pass']
    from creature_maker.pose import jaw_weights
    assert (w + jaw_weights(C, V, rec)).max() <= 1 + 1e-9                              # the cover takes what the jaw leaves: the rig never scales


def test_open_mouth_shows_a_throat_that_narrows(tmp_path, monkeypatch):
    """the open mouth is seen by its throat (export r8, trevally: a black cut-out in the open mouth with a box step under it).
    The throat narrows from the mouth: every cavity ring behind the first oval lies inside the ring in front of it (OP4).
    Sized by the head's own section, which grows behind the rictus, the tube widened behind the first oval and hid the
    throat behind that waist. The fault planted back must be caught."""
    from creature_maker.checks import throat_taper
    from creature_maker.cage import mouth
    C, V, rec, form, B = _cage(json.load(open(REC)), tmp_path, 'plain')
    R = throat_taper(C, V); assert R['OP4_pass'], R
    O = C['openings']; rows = [r for r in O['cavity_rows'][O['mouth_lining_rows']:] if len(r) > 2]
    hw = [np.abs(V[r, 2]).max() for r in rows]; assert hw[-1] < 0.8 * hw[0], hw                 # the pharynx is narrower than the mouth's first oval
    monkeypatch.setattr(mouth, 'TUBE_END', 1e9)                                                 # the tube sized by the head's section alone
    C1, V1, *_ = _cage(json.load(open(REC)), tmp_path, 'untapered')
    assert not throat_taper(C1, V1)['OP4_pass']


def test_the_mouth_grows_the_records_teeth_and_a_tongue(tmp_path, monkeypatch):
    """the inside of the mouth is anatomy, not a tube: the record's own tooth rows and canines stand in the gum (TH1) and the floor
    carries a tongue (TG1). Planted: no teeth, teeth floating off the gum, teeth through the shut lips, and the bare tube."""
    from creature_maker.checks import teeth_check, tongue_check
    from creature_maker.cage import mouth, teeth
    d = json.load(open(REC)); R = d.get('record', d)
    side = dict(rows=[dict(n=12, len=0.4, wid=0.4, lean=0, **{'from': 0.1, 'to': 0.85, 'in': 0.0})], canines=[dict(at=0.05, len=0.9, wid=0.4, curve=10)])
    R['teeth'] = dict(jaws=dict(up=side, lo=side))
    C, V, rec, form, B = _cage(d, tmp_path, 'teeth'); grow = lambda dn: teeth.grow(V, C['openings'], dn, form, dn['f'])
    monkeypatch.setattr(teeth, 'SHED', 0.0)
    T = grow(rec['dentition']); r = teeth_check(dict(C, teeth=T), V, form, rec); assert r['TH1_pass'] and r['TH1_record'] == 52, r
    assert T['stats']['tris'] == sum(len(f) - 2 for f in T['F']) and abs(sum(s for _, s in T['root'][0]) - 1) < 1e-9
    P = np.array(T['V']); of = np.array(T['of']); tr = [t for f in T['F'] for t in ([f] if len(f) == 3 else [f[:3], [f[0], f[2], f[3]]])]      # wound outward: a positive volume
    c0 = P[of == 0].mean(0)
    assert sum(np.dot(P[a] - c0, np.cross(P[b] - c0, P[c] - c0)) for a, b, c in tr if of[a] == 0) > 0
    assert not teeth_check(dict(C, teeth=dict(V=[], F=[], H=[], of=[], root=[])), V, form, rec)['TH1_pass']
    assert not teeth_check(dict(C, teeth=dict(T, V=(P + [0, 0, 0.02]).tolist())), V, form, rec)['TH1_pass']
    monkeypatch.setattr(teeth, 'SKIN_MG', -1.0); long = dict(rec['dentition'], teeth=dict(R['teeth'], lenK=8)); assert not teeth_check(dict(C, teeth=grow(long)), V, form, dict(rec, dentition=long))['TH1_pass']
    t = tongue_check(C, V); assert t['TG1_pass'], t
    monkeypatch.setattr(mouth, 'TONGUE_H', 0.0); C1, V1, *_ = _cage(d, tmp_path, 'tube'); assert not tongue_check(C1, V1)['TG1_pass']


def test_swelling_round_the_eye_stands_highest_at_the_rim(monkeypatch):
    """the skin leaves the eye's plane at the rim with the plane's slope and turns within SWELL_FILLET onto a run-out from the
    rim's height, so going out along a spoke it never stands higher than at the rim (EA3). Carried over the whole run, the
    plane stood higher than the rim where the head falls away from it faster than the plane: a brow bump over each orbit seen
    from the front (export r8). The rim still lies on the eye's plane."""
    from creature_maker.record import adapt
    from creature_maker import form as fm
    from creature_maker.checks import orbit_brow, form_fair
    rec = adapt(REC); F = fm.Form(rec); r = orbit_brow(F)
    assert r['EA3_pass'] and form_fair(F)['FM1_pass'], r
    monkeypatch.setattr(fm, 'SWELL_FILLET', 1e9); F0 = fm.Form(rec)
    bad = orbit_brow(F0); assert not bad['EA3_pass'] and bad['EA3_brow_rise_R'] > r['EA3_brow_rise_R'], (bad, r)
    assert F.ORBIT['rim_off_plane_R'] == F0.ORBIT['rim_off_plane_R'] and F.ORBIT['aim_up_deg'] == F0.ORBIT['aim_up_deg']   # the rim and the aim stay


def test_lower_jaw_has_no_ledge_and_the_cheek_no_basin():
    """the lower jaw is the form's convex shell, with no plate laid over it. (a) Nowhere on the lower jaw may the form's normal
    face away from the bare body's (a ledge: a flat shelf with a jagged edge in the engine, backward texels in the bake).
    (b) The plates round the cheek (maxilla, preopercle, gill cover) leave no basin on the bare skin between them: a ridge
    plate over the rami left the cheek 0.22 % SL below its neighbours, read as a pouch under the jaw (export r12-r13)."""
    from scipy import ndimage as nd
    from creature_maker.record import adapt
    from creature_maker.form import Form
    rec = adapt(REC); form = Form(rec); n = 140; xj = float(rec['jaw_joint'][0])
    assert 'mandible' not in [p['name'] for p in form.PLATES]
    X, T = np.meshgrid(np.linspace(0.005, xj, n), np.linspace(np.pi * 0.6, np.pi, n)); X, T = X.ravel(), T.ravel()
    top, bot = form.TOP(X), form.BOT(X); D = np.stack([np.zeros_like(X), np.cos(T), np.sin(T)], 1); O = np.stack([X, (top + bot) / 2, np.zeros_like(X)], 1)
    lo, hi = np.zeros(len(X)), 1.5 * np.maximum(form.HW(X), (top - bot) / 2) + 0.02; f = lambda P: form.sd_full(P, cleft=False)
    for _ in range(30):                                                                # the form's surface along each ray from the axis
        m = (lo + hi) / 2; ins = f(O + D * m[:, None]) < 0; lo = np.where(ins, m, lo); hi = np.where(ins, hi, m)
    P = O + D * hi[:, None]; e = 2e-4
    g = lambda fn: np.stack([fn(P + e * np.eye(3)[i]) - fn(P - e * np.eye(3)[i]) for i in range(3)], 1)
    a, b = g(f), g(form.sd_body); c = (a * b).sum(1) / (np.linalg.norm(a, axis=1) * np.linalg.norm(b, axis=1) + 1e-15)
    assert c.min() > 0, float(c.min())
    xs = np.linspace(0.0, 0.25, 250); ths = np.linspace(0.3, np.pi, 200); XX, TH = np.meshgrid(xs, ths)
    Tk = form.plates(form.loft_point(XX.ravel(), TH.ravel()))[0].reshape(XX.shape)
    yy, xx = np.mgrid[-20:21, -20:21]; basin = np.maximum(nd.grey_closing(Tk, footprint=(yy / 20) ** 2 + (xx / 20) ** 2 <= 1, mode='constant', cval=0) - Tk, 0)
    cheek = (XX < xj) & (TH > 1.9) & (TH < 2.9)
    assert basin[cheek].max() < 0.001, float(basin[cheek].max())


def test_plates_shape_the_skin_as_one_surface():
    """bone plates are thickness fields on the skin: zero on every outline, a bevel inside a free margin, no wall anywhere
    (FM2). Slabs cut off square at their outlines came out of the dense form as staircases and baked as saw-toothed
    plate edges; the opercle and the membrane under it were two slabs with a seam (export r6). The gill cover is one
    plate whose step holds round its lower corner, and the same fault planted back must be caught."""
    from creature_maker.record import adapt
    from creature_maker.form import Form, PLATE_SLOPE
    from creature_maker import checks
    rec = adapt(REC); form = Form(rec); R = checks.plate_fair(form)
    assert R['FM2_pass'] and R['FM2_plate_slope_max'] <= PLATE_SLOPE * 1.1, R
    # on its outline every plate is the bare body
    for p in form.PLATES:
        S = form.loft_point(p['poly'][:, 0], p['poly'][:, 1]); T, _, _ = form.plates(S)
        own = form.PLATES.index(p) + 1; others = form.plates(S)[1]
        assert T[(others == own) | (others == 0)].max(initial=0) < 0.05 * p['step'], (p['name'], float(T.max()))
    # the cover's step is there just inside its free margin all the way round the corner: rear edge, corner, V
    cover = next(p for p in form.PLATES if p['name'] == 'gill cover'); k = form.PLATES.index(cover) + 1
    xs = np.linspace(0.02, 0.33, 300); X, TH = np.meshgrid(xs, np.linspace(0.05, np.pi - 0.05, 300)); S = form.loft_point(X.ravel(), TH.ravel())
    T, ids, W = form.plates(S); from creature_maker.form import line_d
    # (not beside the preopercle's own margin: there the cover goes under it and keeps only PLATE_TUCK of its step)
    pre = next(p for p in form.PLATES if p['name'] == 'preopercle')
    near = (ids == k) & (line_d(S, cover['free']) < 2.5 * cover['bevel']) & (line_d(S, cover['free']) > 1.2 * cover['bevel']) & (line_d(S, cover['buried']) > 0.06) & (line_d(S, pre['free']) > pre['bevel'])
    assert near.sum() > 100 and T[near].min() > 0.5 * cover['step'], (int(near.sum()), float(T[near].min()))
    from creature_maker.form import SKIN_OVER
    assert np.median(np.abs(form.sd_full(S, cleft=False)[ids > 0] + T[ids > 0] + SKIN_OVER)) < 1e-5          # the solid is the body less the bone: no union on top
    bad = Form(rec)
    for p in bad.PLATES: p['bevel'] = 0.0006
    assert not checks.plate_fair(bad)['FM2_pass']


def test_top_view_closing_to_a_point_at_the_snout_builds(tmp_path):
    """a traced top view may close to zero width at the snout while the side view still has height there; the form keeps
    a least half-width (form.HW_MIN) instead of dividing by zero."""
    from creature_maker.form import Form, HW_MIN
    from creature_maker.record import adapt
    D = json.load(open(REC)); D['record']['outline']['hw'][0][1] = 0.0
    p = str(tmp_path / 'pointy.json'); json.dump(D, open(p, 'w'))
    F = Form(adapt(p)); assert abs(float(F.HW(np.array(0.0))) - HW_MIN) < 1e-12
    P = F.loft_point(np.array([0.0, 0.0]), np.array([0.3, 1.5]))
    assert np.isfinite(P).all()


def test_the_crown_is_one_sheet_with_the_skull():
    """the head's round crown and the traced flank are one convex sheet (FM4): joined as a bare union the crown stands on the
    skull like a bead, a groove along the whole head that the dense form turns into saw teeth above the upper lip."""
    from creature_maker.record import adapt
    from creature_maker import form as fm, checks
    rec = adapt(REC); F = fm.Form(rec); R = checks.crown_groove(F); assert R['FM4_pass'], R
    assert (F._crown['K'] > 1.02).any() and F._crown['K'].min() > 0.999          # it only ever widens the section
    ce = fm.CROWN_EYE      # (planted on the crown as it was, held to the gill cover: this fish has no groove to make in front of its eye)
    try: fm.CROWN_DRAPE, fm.CROWN_EYE = False, 9.0; bad = checks.crown_groove(fm.Form(rec))
    finally: fm.CROWN_DRAPE, fm.CROWN_EYE = True, ce
    assert not bad['FM4_pass'] and bad['FM4_groove_deg'] > 20, bad


def test_snout_closes_round_and_the_jaw_ridge_runs_on_under_the_cover():
    """a traced side outline starts with height at x = 0 (a blunt snout) over a top view that starts at zero width: built as
    traced, the head ends in a flat front cut off square with a knife edge down it (a ridge from the snout through both lips
    into the chin, a box step under the open lower lip: export r7). The front closes on the mouth tip's height and is round
    seen from above (FM3); a snout that comes to a point keeps it. The lower jaw's ridge runs on under the gill cover's
    front instead of ending on the joint (a pit across the throat, the jaw's end a ball in front of it). Each fault planted
    back must be caught."""
    from creature_maker.record import adapt
    from creature_maker import form as fm, checks
    rec = adapt(REC); tip = min(rec['mouth']['line'], key=lambda q: q[0])[1]
    rec['outline']['top'][0][1] = tip + 0.02; rec['outline']['bot'][0][1] = tip - 0.025          # a front 4.5 % SL tall at x = 0
    rec['outline']['hw'][0][1] = 0.0                                                             # over a top view that starts at a point
    F = fm.Form(rec); R = checks.snout_fair(F)
    assert R['FM3_pass'] and R['FM3_front_height_pctSL'] < 1.0 and R['FM3_nose_radius_pctSL'] > 0.5 * R['FM3_nose_radius_wanted_pctSL'] > 0.2, R
    xs = np.linspace(0, 0.05, 200); assert (np.diff(F.TOP(xs) - F.BOT(xs))[:40] > 0).all()        # the front opens evenly from the tip: no corner
    off = lambda x: abs(float(F._TOP0(x)) - float(fm.pch(rec['outline']['top'])(x)))
    assert off(F.NOSE_L * 1.01) <= F.FRONT_FAIRED + 1e-9 and F.FRONT_FAIRED < 0.004 and off(fm.FRONT_FAIR[1] + 0.005) < 1e-9      # behind the round the outline is the record's, but for the hand that fairs a traced front (28 Dec), and exactly from where that ends
    assert 'FM3_jaw_end_share' not in R or R['FM3_jaw_end_share'] > 0.6, R          # (no ridge plate on the rami: nothing to end)
    cap, rnd = fm.NOSE_CAP, fm.NOSE_ROUND
    try:
        fm.NOSE_CAP = 0.0; bad = checks.snout_fair(fm.Form(rec)); assert not bad['FM3_pass'] and bad['FM3_front_height_pctSL'] > 4.0, bad
        fm.NOSE_CAP, fm.NOSE_ROUND = cap, 0.0; bad = checks.snout_fair(fm.Form(rec)); assert not bad['FM3_pass'] and bad['FM3_nose_radius_pctSL'] < 0.5 * bad['FM3_nose_radius_wanted_pctSL'], bad
    finally: fm.NOSE_CAP, fm.NOSE_ROUND = cap, rnd
    class EndsOnJoint(fm.Form): _jaw_ends_on_joint = True
    if fm.PLATE_MANDIBLE > 0: bad = checks.snout_fair(EndsOnJoint(rec)); assert not bad['FM3_pass'] and bad['FM3_jaw_end_share'] < checks.FM3_JAW_END_MIN, bad
    # a snout drawn to a point is left alone
    rp = adapt(REC); rp['outline']['top'][0][1] = tip + 1e-5; rp['outline']['bot'][0][1] = tip - 1e-5; Fp = fm.Form(rp)
    assert Fp.NOSE_L < 1e-4 and abs(float(Fp._TOP0(0.001)) - float(fm.pch(rp['outline']['top'])(0.001))) < 5e-4      # (a snout that comes to a point keeps it)


def test_front_reference_marked_body_only_is_gated_without_fins():
    from creature_maker.silhouette import front_has_fins
    assert front_has_fins({}) and front_has_fins({'front_fins': True})
    assert not front_has_fins({'front_fins': False}) and not front_has_fins({'front_fins': 'body only: spine folded'})


def test_scale_relief_covers_the_trunk(tmp_path):
    """the head mask in maps comes from form part labels; a part that labels the bare flank (a plate whose chamfer ran out
    still blending with the body: export r5) wiped the scale relief off the trunk. A scaled fish keeps relief on most of it."""
    # (res 1024: since round 6 no scale relief is drawn where a scale spans under maps.NYQ_LO texels; the proof record's 70 rows are
    # 2-3 texels at 256, so its trunk is rightly flat there; and since 25 Dec, when the rows were counted from the gill cover on, as published counts are, a scale is
    # 1 / 1.4 as long: 1536 gives it the texels it had at 1024)
    out = str(tmp_path / 'beryx'); build(REC, out, res=1536, dense_form=False, log=lambda *a: None)
    h = np.load(os.path.join(out, 'body_height.npy')); m = np.load(os.path.join(out, 'body_mask.npy')).astype(bool)
    assert (np.abs(h - np.median(h)) > 1e-4)[m].mean() > 0.4


def test_lateral_line_height_falls_back_when_the_record_holds_none(tmp_path):
    from creature_maker.record import adapt, LL_FRAC
    D = json.load(open(REC)); D['record'].setdefault('scales', {}).setdefault('grow', {})['lateral_line'] = {'ll_frac': None}
    p = str(tmp_path / 'r.json'); json.dump(D, open(p, 'w'))
    assert adapt(p)['scales']['ll_frac'] == LL_FRAC


def test_front_reference_marked_as_a_section_is_scored_against_a_slice():
    from creature_maker.silhouette import section_u
    assert section_u({}) is None and section_u({'front_kind': 'projection'}) is None
    assert section_u({'front_kind': 'section', 'front_u': 0.57}) == 0.57


def test_eye_aims_down_its_own_axis_from_a_swelling_and_the_head_keeps_the_scan_line(tmp_path):
    """planted: a record whose eye sits high on a round head (the proof record with its eye moved up to 0.15 eye radii under
    the dorsal outline). On the bare loft the rim's own plane leans far up there (the old aim); the eye's aim stays in the
    scan range, the rim is plane and square to it, the swelling round the rim stays inside the top view and has run out by
    SWELL_MAX eye radii, and the skin ring stays the head's own (inside the scans' band, or where the record's loft put it).
    A head whose ring lies over the band is turned back to it."""
    from creature_maker.record import adapt
    from creature_maker.form import Form, AIM_UP, AIM_FWD, SWELL_MAX, RING_HOLD
    from creature_maker.cage.eye import rim3
    D = json.load(open(REC)); R = D['record']; E = R['skeleton']['eye']; top = np.array(R['outline']['top'])
    E['y'] = float(np.interp(E['u'], top[:, 0], top[:, 1])) - 1.15 * E['R']
    p = str(tmp_path / 'high_eye.json'); json.dump(D, open(p, 'w'))
    rec = adapt(p); F = Form(rec); O = F.ORBIT
    ph = np.linspace(0, 2 * np.pi, 360, endpoint=False); rim = rim3(F, 1, ph)
    keep = F._orb; F._orb = None; bare = rim3(F, 1, ph); F._orb = keep
    up_of = lambda P: (lambda n: float(np.degrees(np.arcsin(abs(n[1])))))(np.linalg.svd(P - P.mean(0))[2][2])
    assert up_of(bare) > O['aim_up_deg'] + 5                               # the fault: the bare rim plane looks further up than the eye
    assert AIM_UP[0] <= O['aim_up_deg'] <= AIM_UP[1] and AIM_FWD[0] <= O['aim_fwd_deg'] <= AIM_FWD[1]
    from creature_maker.checks import EA2_SEAT_MAX
    n = F.eye_axis(1); rn = np.linalg.svd(rim - rim.mean(0))[2][2]
    assert np.degrees(np.arccos(min(abs(float(rn @ n)), 1.0))) < EA2_SEAT_MAX      # the rim's plane is square to the aim: the eye sits true
    assert (rim[:, 2] >= bare[:, 2] - rec['eye']['groove'] * F.er - 1e-9).all()      # tissue is added; the furrow is the only way in
    assert (rim[:, 2] <= F.HW(rim[:, 0]) + rec['eye']['bulge'] * F.er + 1e-9).all()  # and stays inside the top view + the bulge
    assert np.allclose(F.eye_axis(-1), n * [1, 1, -1])
    # the head is the record's: the ring is not filled past the band's lower edge (or past the record's own loft, if that lies lower)
    assert O['skin_up_deg'] >= min(O['bare_skin_up_deg'], O['ring_target_deg'] - RING_HOLD) - 0.15, O
    far = np.stack([F.ex + 1.02 * SWELL_MAX * F.er * np.cos(ph), F.eyy + 1.02 * SWELL_MAX * F.er * np.sin(ph)], -1)
    far = far[(far[:, 1] < F.TOP(far[:, 0])) & (far[:, 1] > F.BOT(far[:, 0])) & (far[:, 0] > 0)]; z1 = F.z_on(far[:, 0], far[:, 1])
    F._orb = None; z0 = F.z_on(far[:, 0], far[:, 1]); F._orb = keep
    assert len(far) > 100 and np.allclose(z1, z0, atol=1e-9)              # past the swelling's longest run the loft is the record's
    from creature_maker.checks import form_fair, FM1_ORBIT_GATED
    Rf = form_fair(F); assert FM1_ORBIT_GATED and Rf['FM1_pass'] and Rf['FM1_orbit_crease_deg'] <= 8.0, Rf    # no crease from the swelling
    # a head that falls away round the eye (its ring 12 deg over the stated facing) is turned back into the band
    D2 = json.load(open(REC)); D2['record']['skeleton']['eye']['skin_up'] = Form(adapt(REC)).ORBIT['bare_skin_up_deg'] - 12.0
    p2 = str(tmp_path / 'falls_away.json'); json.dump(D2, open(p2, 'w')); O2 = Form(adapt(p2)).ORBIT
    assert O2['head_turn'] < 0 and abs(O2['skin_up_deg'] - (O2['ring_target_deg'] + RING_HOLD)) < 0.1, O2
    out = str(tmp_path / 'b'); build(p, out, res=64, dense_form=False, log=lambda *a: None)
    Rk = check(out, p, sweep=False)
    assert Rk['EA2_pass'] and Rk['EY1_pass'] and Rk['EY2_pass'] and Rk['OP1_pass'], {k: Rk[k] for k in Rk if k.startswith(('EA', 'EY'))}


def test_a_stated_aim_wins_and_the_eyeball_is_a_flat_window():
    from creature_maker.record import adapt
    from creature_maker.form import Form
    from creature_maker.cage.eye import optics, CORNEA_SAG
    D = json.load(open(REC)); D['record']['skeleton']['eye']['aim'] = dict(up=8.0, fwd=10.0)
    import tempfile
    with tempfile.TemporaryDirectory() as t:
        p = os.path.join(t, 'r.json'); json.dump(D, open(p, 'w')); rec = adapt(p); F = Form(rec)
    assert F.ORBIT['aim_source'] == 'record skeleton.eye.aim' and abs(F.ORBIT['aim_up_deg'] - 8) < 1.5
    assert any(r['input'] == 'eye aim' for r in rec['provenance'])
    o = optics(rec['eye'], rec['eye']['d'] / 2)
    assert CORNEA_SAG[0] <= o['cornea_sag_R'] <= CORNEA_SAG[1] and o['lens_under_cornea_R'] > 0
    # the record's own pupil (0.42 of the visible eye) is the pupil built: narrower than the DEFAULT lens, the iris lies on it; a record
    # that states none gets the globe's pupil_ED, wider than the lens (the aphakic gap)
    assert rec['eye']['pupil'] == 0.42 and abs(o['pupil_r'] / (rec['eye']['d'] / 2) - 0.42) < 1e-9 and o['pupil_r'] < o['lens_r']
    o0 = optics(dict(rec['eye'], pupil=None), rec['eye']['d'] / 2); assert o0['lens_r'] < o0['pupil_r'] < rec['eye']['d'] / 2
    # the window is the scans' flat one (centre minus rim <= 0.15 eye radii), never the globe's own front: a small lens leaves it
    # WINDOW_DOME high, a large one sinks the eyeball behind its opening and keeps WINDOW_GAP under the highest window
    from creature_maker.cage.eye import WINDOW_DOME, WINDOW_GAP
    from creature_maker import checks
    assert CORNEA_SAG[1] <= 0.15 + 1e-9
    r = rec['eye']['d'] / 2; small = optics(dict(rec['eye'], lens_ED=0.2), r); big = optics(dict(rec['eye'], lens_ED=0.5, axial=0.78), r)
    assert small['globe_sunk_R'] == 0 and abs(small['cornea_sag_R'] - WINDOW_DOME) < 2e-3, small
    assert big['globe_sunk_R'] > 0.1 and abs(big['cornea_sag_R'] - CORNEA_SAG[1]) < 2e-3 and abs(big['lens_under_cornea_R'] - WINDOW_GAP) < 2e-3, big
    assert checks.eyeball_checks(dict(eyes=[dict(optics=o)]))['EY2_pass']
    assert not checks.eyeball_checks(dict(eyes=[dict(optics=dict(o, cornea_sag_R=0.28))]))['EY2_pass']      # 0.7.0 round 1: the globe's front, a bubble
    # a pupil the record states (skeleton.eye.pupil: read on photos, a share of the visible eye) is the pupil built, as a number or
    # as the block the photo reads write, and it is listed with its source; it is not widened to hold a DEFAULT lens (0.47 was built
    # 0.52 up to 0.7.0 round 2), only where the lens itself stands through the iris's plane wider than it
    assert any(row['input'] == 'pupil size' for row in rec['provenance'])
    D2 = json.load(open(REC)); del D2['record']['skeleton']['eye']['pupil']
    with tempfile.TemporaryDirectory() as t:
        p = os.path.join(t, 'r.json'); json.dump(D2, open(p, 'w')); r2 = adapt(p)
    assert r2['eye']['pupil'] is None and not any(row['input'] == 'pupil size' for row in r2['provenance'])
    for stated in (0.47, dict(value=0.47, range=[0.44, 0.5], n=6, _origin='photo reads')):
        D2 = json.load(open(REC)); D2['record']['skeleton']['eye']['pupil'] = stated
        with tempfile.TemporaryDirectory() as t:
            p = os.path.join(t, 'r.json'); json.dump(D2, open(p, 'w')); r2 = adapt(p)
        assert r2['eye']['pupil'] == 0.47 and [row['source'] for row in r2['provenance'] if row['input'] == 'pupil size'][0].startswith('record.skeleton.eye.pupil')
        o2 = optics(r2['eye'], r); C2 = dict(eyes=[dict(optics=o2, r=r)], eye=r2['eye']); R2 = checks.eyeball_checks(C2)
        assert abs(o2['pupil_r'] / r - 0.47) < 1e-9 and o2['pupil_r'] < o2['lens_r'] and R2['EY2_pass'] and R2['EY2_pupil_R'] == [0.47] and R2['EY2_pupil_held'] == [False], (o2, R2)
        assert not checks.eyeball_checks(dict(C2, eyes=[dict(optics=dict(o2, pupil_r=1.02 * o2['lens_r']), r=r)]))['EY2_pass']       # round 2's hold
    o3 = optics(dict(rec['eye'], pupil=0.1), r); R3 = checks.eyeball_checks(dict(eyes=[dict(optics=o3, r=r)], eye=dict(rec['eye'], pupil=0.1)))
    assert o3['pupil_r'] > 0.25 * r and R3['EY2_pupil_held'] == [True] and R3['EY2_pass'], (o3, R3)       # a pupil narrower than the lens stands through: held by the lens

def test_traced_tables_are_faired_and_the_loft_has_no_crease_or_ripple(tmp_path):
    """a traced top view and a traced section carry the trace's jitter (export r5: vertical bands, stripes along the body,
    dark rims). The form fairs each table by no more than its named tolerance, the section's boundary and its blend along
    the body are smooth (C1), and FM1 passes; jitter larger than the tolerance, or a section with a corner, is caught."""
    from creature_maker.record import adapt
    from creature_maker.form import Form, HW_FAIR_TOL, SECT_FAIR_TOL
    from creature_maker.checks import form_fair, FM1_RIPPLE_MAX, FM1_CREASE_MAX, _loft_normal
    D = json.load(open(REC)); O = D['record']['outline']; SL = O['end']; hw = np.array(O['hw']); rng = np.random.default_rng(3)
    s = np.linspace(-1, 1, 21); w = np.sqrt(np.clip(1 - s ** 2, 0, 1)) ** 0.8; w2 = np.clip(1 - np.abs(s) ** 3, 0, 1)

    def rec(name, jit_hw, jit_w, sections=True):
        E = json.loads(json.dumps(D)); xk = np.linspace(0, hw[-1, 0], 51); sg = np.where(np.arange(51) % 2, 1, -1) * (np.arange(51) % 50 > 0)
        E['record']['outline']['hw'] = [[float(a), float(max(b, 0))] for a, b in zip(xk, np.interp(xk, hw[:, 0], hw[:, 1]) + sg * jit_hw * SL)]
        if sections:
            E['record']['outline']['sections'] = [dict(u=u * SL, w=[[float(a), float(np.clip(b + jit_w * rng.uniform(-1, 1) * (0 < i < 20), 0, 1))] for i, (a, b) in enumerate(zip(s, w_))])
                                                  for u, w_ in ((0.35, w), (0.7, w2))]
        p = str(tmp_path / f'{name}.json'); json.dump(E, open(p, 'w')); return adapt(p)
    F = Form(rec('jit', 0.9 * HW_FAIR_TOL, 0.5 * SECT_FAIR_TOL)); R = form_fair(F)
    assert F.HW_FAIRED <= HW_FAIR_TOL + 1e-9 and F.SECT_FAIRED <= SECT_FAIR_TOL + 1e-9
    assert R['FM1_pass'], R
    # theta and the loft are inverses in the head (plain angle) and in the trunk (angle round the section's own shape)
    x = np.array([0.05, 0.2, 0.45, 0.6, 0.9]) * F.XEND; th = np.array([0.2, 1.0, 1.7, 2.6, 3.0]); P = F.loft_point(x, th)
    assert np.allclose(F.theta_of(P[:, 0], P[:, 1], P[:, 2]), th, atol=1e-9) and np.abs(F.sd_body(P)).max() < 1e-9
    # C1 along the body at a station: the normal just in front of the station is the normal just behind it
    for th_ in (0.4, 1.2, 2.5):
        n = _loft_normal(F, F.loft_point(np.array([0.35 - 2e-4, 0.35 + 2e-4]), np.full(2, th_)), 2e-5)
        assert np.degrees(np.arccos(np.clip(n[0] @ n[1], -1, 1))) < 0.5
    # the two sides meet on the midline without a crease: the normal a hair off the dorsal and ventral edge is the edge's own
    for x_ in (0.35, 0.55, 0.7):
        n = _loft_normal(F, F.loft_point(np.full(2, x_), np.array([1e-4, np.pi - 1e-4])), 2e-6)
        assert abs(n[0, 2]) < 0.05 and abs(n[1, 2]) < 0.05, n
    assert form_fair(Form(rec('ripple', 4 * HW_FAIR_TOL, 0.0, sections=False)))['FM1_ripple_deg'] > FM1_RIPPLE_MAX
    G = Form(rec('corner', 0.0, 0.0)); ph = G.SECT['phi']; c_, s_ = np.abs(np.cos(ph)), np.sin(ph)     # a rhombus, drawn row to row
    G.SECT['rho'][:] = 1 / (c_ + s_); G.SECT['drho'][:] = -(np.where(ph < np.pi / 2, -s_, s_) + np.cos(ph)) / (c_ + s_) ** 2
    assert form_fair(G)['FM1_crease_deg'] > FM1_CREASE_MAX



def test_side_outline_kinks_at_fin_origins_are_faired(tmp_path, monkeypatch):
    """a side trace follows the fin bases (a short bump where the dorsal and anal fins meet the body). Through those knots as they
    stand the back and belly turn at each one and the bake draws hard rings round the body (Gary 29 Nov). The form fairs the side
    outline as it fairs the top view (no knot moved more than OUT_FAIR_TOL) and FM1 reads the ripple near the back and belly too;
    with the fairings off the same record fails FM1."""
    from creature_maker.record import adapt
    from creature_maker import form as fm
    from creature_maker.checks import form_fair, FM1_RIPPLE_MAX
    D = json.load(open(REC)); O = D['record']['outline']; SL = O['end']

    def bumped(tab, xs, sgn):
        a = np.array(tab, float); xk = np.unique(np.r_[a[:, 0], [x * SL + d for x in xs for d in (-0.008 * SL, 0.0, 0.008 * SL)]])
        y = np.interp(xk, a[:, 0], a[:, 1]); y += sgn * 0.006 * SL * sum(np.exp(-((xk / SL - x) / 0.004) ** 2) for x in xs); return np.c_[xk, y].tolist()
    O['top'] = bumped(O['top'], (0.45, 0.55), 1); O['bot'] = bumped(O['bot'], (0.5, 0.6), -1)
    p = str(tmp_path / 'kinks.json'); json.dump(D, open(p, 'w')); R = adapt(p)
    F = fm.Form(R); F._orb = None; r = form_fair(F)
    assert F.OUT_FAIRED <= fm.OUT_FAIR_TOL + 1e-9 and r['FM1_pass'], r
    from creature_maker import record as rc
    monkeypatch.setattr(fm, 'OUT_FAIR_TOL', 0.0); monkeypatch.setattr(rc, 'fair_outline', lambda pts, *a: pts); R = adapt(p)      # (both fairings off: the record's own takes such a bump out first since 22 Dec)
    G = fm.Form(R); G._orb = None; assert form_fair(G)['FM1_ripple_deg'] > FM1_RIPPLE_MAX

def _traced_paired(tmp_path, fault=None):
    """the proof record with its paired fins traced: a sickle pectoral laid flat on the flank, a pelvic fin held erect (as a
    specimen photo shows it), its base on the belly line."""
    from creature_maker.record import adapt
    from creature_maker.form import Form
    from creature_maker.fins import build_fins
    D = json.load(open(REC)); S = D['record']['skeleton']; f0 = Form(adapt(REC)); SL = D['record']['outline']['end']
    S['pectoral'].update(base_line=[[112.5, 5.4], [112.5, 0.0], [113.5, -5.4]],
                         edge=[[112.5, 5.4], [135, 7], [155, 2], [172, -10], [156, -5], [135, -5], [113.5, -5.4]])
    by = lambda u: float(f0.BOT(u / SL)) * SL
    S['pelvic'].update(base_line=[[115, by(115)], [120, by(120)], [127, by(127)]],
                       edge=[[115, by(115)], [118, by(118) - 18], [124, by(124) - 36], [128, by(128) - 24], [128.5, by(128) - 10], [127, by(127)]])
    rp = str(tmp_path / 'paired.json'); json.dump(D, open(rp, 'w')); rec = adapt(rp)
    for n in ('pectoral', 'pelvic'): rec['fins'][n]['fault'] = fault
    form = Form(rec); fins = build_fins(form, rec, str(tmp_path))
    return dict(fins={k: dict(V=np.asarray(v['V']).tolist(), F=v['F'], T=v['T']) for k, v in fins.items()}), form, rec


def test_traced_paired_fins_keep_their_size_their_side_and_a_flat_blade(tmp_path):
    """export r6 pixel check, items 1 and 4. A side-view outline is the fin's own shape, so the fin turns about its base line
    (true length), a pelvic fin traced erect is folded to the record's rest angle, the pair stays apart, the blade is flat
    and the base leaves the skin along the skin. The rule before (outline kept as the side view and pushed out by tan(out),
    rows relaxed) fails the size and flatness checks, and each planted fault is caught."""
    from creature_maker.checks import paired_fin_checks, paired_sheets, planted_fins
    from creature_maker.fins import fan_angle
    C, form, rec = _traced_paired(tmp_path); R = paired_fin_checks(paired_sheets(C, rec), form)
    assert all(R[k] for k in ('PF1_pass', 'PF2_pass', 'PF3_pass', 'PF4_pass', 'PF5_pass', 'PF6_pass', 'PF7_pass')), R
    # export r7: the sickle pectoral has a last ray (its lower edge near the root), its tip stands no further off the body
    # than PAIR_STAND although the record says 30 deg, and the pelvic fin turns out at its root (no curtain under the belly).
    # Critic loop round 2: the pectoral at rest lies at the rest angle (the record's out within PAIR_REST_OUT), never further out
    # Critic loop round 5: the resting pectoral is a ray fan whose last ray is the lowest point of the outline still standing
    # off the root line, no shorter than PAIR_LAST_RAY of the leading ray (a sickle's lower rays are short)
    from creature_maker.fins import PAIR_STAND, PAIR_REST_OUT, PAIR_LAST_RAY
    ou = form.PAIRED['pectoral']['out_used']
    assert R['PF5_last_ray_share'] >= PAIR_LAST_RAY and R['PF6_tip_stand_pctSL'] <= 115 * PAIR_STAND and PAIR_REST_OUT[0] <= ou <= min(PAIR_REST_OUT[1], rec['fins']['pectoral']['out']), (R, form.PAIRED)
    P = form.PAIRED['pelvic']; assert P['under'] and P['fan_traced'] > P['fan_record'] and abs(P['fold'] - P['fan_record'] / P['fan_traced']) < 1e-3
    V = np.array(C['fins']['pelvic_L']['V']).reshape(-1, 25, 3); tip = V[-1][np.linalg.norm(V[-1] - V[1, 0], axis=1).argmax()] - V[1, 0]; c = V[1, -1] - V[1, 0]
    ang = np.degrees(np.arccos(tip @ c / np.linalg.norm(tip) / np.linalg.norm(c)))        # the leading ray from the root line, in the fin's own plane
    assert ang <= rec['fins']['pelvic']['fan'] + 6 < P['fan_traced'] - 15, (ang, P)     # 6 deg: measured from the first row, the root row is sunk
    assert np.array(C['fins']['pelvic_L']['V'])[:, 2].min() > 0 > np.array(C['fins']['pelvic_R']['V'])[:, 2].max()
    PL = planted_fins(C, form, rec); assert len(PL) >= 5 and all(PL.values()), PL
    assert {k[:3] for k in PL} >= {'FN1', 'PF1', 'PF2', 'PF3', 'PF5', 'PF6', 'PF7'}, PL
    C0, form0, rec0 = _traced_paired(tmp_path, fault='project'); R0 = paired_fin_checks(paired_sheets(C0, rec0), form0)
    assert not R0['PF2_pass'] and not R0['PF3_pass'], R0


def test_a_swept_fin_lobe_does_not_fold_its_card(tmp_path):
    """the notch behind the trevally's dorsal lobe (export r6, known item): a traced fin with a lobe swept back over the low
    fin behind it. Rows relaxed to the mean of their neighbours fold over behind the lobe; the Winslow grid does not."""
    from creature_maker.record import adapt
    from creature_maker.form import Form
    from creature_maker.fins import build_fins
    from creature_maker.checks import fin_fold_check
    D = json.load(open(REC)); f0 = Form(adapt(REC)); SL = D['record']['outline']['end']; ty = lambda u: float(f0.TOP(u / SL)) * SL
    D['record']['skeleton']['median']['d']['edge'] = [[135, ty(135)], [150, ty(150) + 40], [185, ty(185) + 46], [166, ty(166) + 14], [180, ty(180) + 7], [198, ty(198)]]
    rp = str(tmp_path / 'lobe.json'); json.dump(D, open(rp, 'w')); got = {}
    for mode in ('relaxed', None):
        rec = adapt(rp); rec['fins']['fault'] = mode; fins = build_fins(Form(rec), rec, str(tmp_path))
        got[mode] = fin_fold_check(dict(fins={'dorsal': dict(V=np.asarray(fins['dorsal']['V']), F=fins['dorsal']['F'])}))
    assert not got['relaxed']['FN1_pass'] and got[None]['FN1_pass'], got


def test_a_tail_fans_from_its_root_and_a_fin_stops_where_its_outline_meets_the_skin(tmp_path):
    """export r7, caudal fold and cut-off lobe tips. A forked tail traced from the stalk round both lobes: its two outer rays
    are the lobes' own leading edges and the rays between end on the fork's margin; what the trace drew in front of the root
    row is stalk. With every ray ended somewhere on the outline (the rule before) the outer rays have no length (FN2). A
    dorsal whose trace dips under the skin and runs on along it to the base's end: the dip is brought up to the root row and
    the run along the skin is root, not free edge; left in, the card crosses its own root row (FN1)."""
    from creature_maker.record import adapt
    from creature_maker.form import Form
    from creature_maker.fins import build_fins
    from creature_maker.checks import fin_fold_check, fin_ray_check, FN_OUTER_MIN
    D = json.load(open(REC)); f0 = Form(adapt(REC)); SL = D['record']['outline']['end']; M = D['record']['skeleton']['median']
    ty = lambda u: float(f0.TOP(u / SL)) * SL; cu = M['caudal']['proc']['uUp']; c0, ch = (float(v) * SL for v in f0.sec(cu / SL)[:2])
    M['caudal']['edge'] = [[cu - 14, c0 + ch], [cu, c0 + ch], [cu + 40, c0 + 46], [cu + 78, c0 + 84], [cu + 62, c0 + 40], [cu + 34, c0],
                           [cu + 62, c0 - 40], [cu + 78, c0 - 84], [cu + 40, c0 - 46], [cu, c0 - ch], [cu - 14, c0 - ch]]
    M['d']['edge'] = [[135, ty(135)], [146, ty(146) + 34], [160, ty(160) + 30], [170, ty(170) + 12], [176, ty(176) - 5], [184, ty(184) - 4], [191, ty(191) + 1], [198, ty(198)]]
    rp = str(tmp_path / 'tail.json'); json.dump(D, open(rp, 'w')); got = {}
    for mode in (None, 'allmargin', 'dip'):
        rec = adapt(rp); rec['fins']['fault'] = mode; form = Form(rec); fins = build_fins(form, rec, str(tmp_path))
        C = dict(fins={k: dict(V=np.asarray(v['V']), F=v['F']) for k, v in fins.items()})
        got[mode] = dict(fin_ray_check(C), dorsal=fin_fold_check(dict(fins={'dorsal': C['fins']['dorsal']}))['FN1_folded_area_share'],
                         tail=fin_fold_check(dict(fins={'caudal': C['fins']['caudal']}))['FN1_folded_area_share'], x0=float(C['fins']['caudal']['V'][:, 0].min()),
                         x1=float(C['fins']['dorsal']['V'][:, 0].max()))
    g = got[None]; assert g['FN2_pass'] and g['FN2_outer_ray_share'] > 0.8 and g['tail'] <= 0.002 and g['dorsal'] <= 0.002, got
    assert g['x0'] >= rec['fins']['caudal']['x'] - 0.0121, got            # nothing of the tail in front of its root row
    assert g['x1'] < 180 / SL, got                                        # the dorsal's root row ends where its outline meets the skin
    assert not got['allmargin']['FN2_pass'] and got['allmargin']['FN2_outer_ray_share'] < 0.5 * FN_OUTER_MIN, got
    assert got['dip']['dorsal'] > 0.01 and got['dip']['x1'] > 195 / SL, got


def test_blockout_follows_the_record_and_catches_planted_faults(tmp_path):
    """the blockout (ellipsoid chain + fin plates) matches the record's side and top outline (BK1, BK2) and its fin plates cover the
    traced fin outlines (BK3); a body squashed to 70 % height, or a fin plate grown by 1.25, fails."""
    import copy
    from creature_maker.blockout import blockout, checks, segments
    from creature_maker.record import adapt
    from creature_maker.form import Form
    from creature_maker.fins import build_fins
    D = blockout(REC, str(tmp_path / 'bk'), log=lambda *a: None)
    assert D['checks']['BK1_pass'] and D['checks']['BK2_pass'] and D['checks']['BK3_pass']
    assert D['tris'] < 16000 and len(D['lods'][2]['F']) < 6000
    # the blocks follow the rig's stations: every bone has at least 2, none lies across a joint, and the rigid head bone has its own
    from creature_maker import rig as RIG
    NB, xs = RIG.spine_stations(dict(bones=D['bones'], xend=D['xend'], head_end=D['head_end'])); per = [sum(q['bone'] == i for q in D['segments']) for i in range(NB)]
    assert min(per) >= 2 and per[0] > 2 and all(xs[q['bone']] - 0.021 <= q['c'][0] <= xs[q['bone'] + 1] + 0.031 for q in D['segments']), per
    rec = adapt(REC); form = Form(rec); segs, x_end = segments(form, rec); os.makedirs(tmp_path / 'f'); fins = build_fins(form, rec, str(tmp_path / 'f'))
    sq = copy.deepcopy(segs)
    for s in sq: s['r'][1] *= 0.7
    assert not checks(form, sq, x_end, fins, rec)['BK1_pass']
    # BK3 on a traced fin: give the record's dorsal fin a traced edge equal to its own card's outline, then grow the plate
    m = rec['fins']['median'][0]; Mb = len(fins[m['name']]['lens']); m['edge'] = np.asarray(fins[m['name']]['V'])[-Mb:, :2].tolist()
    ok = checks(form, segs, x_end, fins, rec)['BK3_fin_iou'][m['name']]; assert ok >= 0.85, ok
    big = copy.deepcopy(fins); V = np.asarray(big[m['name']]['V']); c = V[:, :2].mean(0); V[:, :2] = c + (V[:, :2] - c) * 1.25; big[m['name']]['V'] = V
    assert checks(form, segs, x_end, big, rec)['BK3_fin_iou'][m['name']] < ok - 0.1


def test_blockout_cutters_open_the_mouth_gills_and_eyes_and_catch_planted_faults():
    """tier 3 (Gary 28 Nov: "blockouts can be used for holes too? mouth anatomy etc."): the jaw block sits in the jaw's cut out of
    the head (CT1), the gill slits lie under the cover plates (CT2), the eyeballs in their sockets (CT3). A jaw raised into the skull,
    a cover with no overhang over its slits, an eye pushed out of its socket each fail."""
    import copy
    from creature_maker import blockout_cut as CUT
    from creature_maker.blockout import segments
    from creature_maker.record import adapt
    from creature_maker.form import Form
    rec = adapt(REC); form = Form(rec); segs, _ = segments(form, rec)
    kit = CUT.head_kit(rec, segs)
    R = CUT.cut_checks(kit, segs); assert R['CT_pass'] and R['CT1_pass'] and R['CT2_pass'] and R['CT3_pass'], R
    assert {'jaw', 'eyeball'} <= {q['kind'] for q in kit['blocks']} and kit['cover_poly']
    k1 = copy.deepcopy(kit)
    for q in k1['blocks']:
        if q['kind'] == 'jaw': q['c'][1] += 0.6 * q['ry_lo']
    assert not CUT.cut_checks(k1, segs)['CT1_pass']
    k2 = copy.deepcopy(kit); poly = np.asarray(k2['cover_poly']); poly[:, 0] -= 2 * CUT.SLIT_W; k2['cover_poly'] = poly.tolist()
    assert not CUT.cut_checks(k2, segs)['CT2_pass']
    k3 = copy.deepcopy(kit)
    for q in k3['blocks']:
        if q['kind'] == 'eyeball': q['c'][2] *= 1.0 + 3 * q['r'][0] / abs(q['c'][2])
    assert not CUT.cut_checks(k3, segs)['CT3_pass']


def test_clean_plate_outline_fills_notches_and_cuts_burrs():
    """clean pass round 2 (Gary 28 Nov: "spotless"): a traced fin edge's saw-teeth and burrs leave the plate outline; its shape stays."""
    from creature_maker.blockout import _clean2d, _inside, PLATE_CLOSE, PLATE_OPEN
    sq = np.array([[0, 0], [0.2, 0], [0.2, 0.2], [0, 0.2]], float)
    notch = np.array([[0, 0], [0.097, 0], [0.1, 0.05], [0.103, 0], [0.2, 0], [0.2, 0.2], [0, 0.2]], float)       # a slit 0.6 % wide
    burr = np.array([[0, 0], [0.2, 0], [0.2, 0.1], [0.26, 0.1015], [0.2, 0.103], [0.2, 0.2], [0, 0.2]], float)    # a hair 0.3 % thick
    for Q in (notch, burr):
        C = _clean2d(Q)
        assert _inside(np.array([[0.1, 0.02]]), C)[0]                      # the notch is filled
        assert not _inside(np.array([[0.23, 0.101]]), C)[0]                # the burr is gone
        area = 0.5 * abs((C[:, 0] * np.roll(C[:, 1], -1) - np.roll(C[:, 0], -1) * C[:, 1]).sum())
        assert abs(area - 0.04) < 0.002, area                              # the plate keeps its size


def test_clips_have_no_jitter_at_any_tick_rate():
    """JT1 (Gary 28 Nov: no jitter anywhere): a clip keyed 24 times a beat and played by straight lines between keys kinks at every
    key (peak acceleration ~3x the smooth curve's at 120 Hz); keyed at KEY_HZ it is smooth at 30/60/120/144 Hz."""
    from creature_maker.swim_clip import jitter, JT_MAX
    f = 1.8; t = lambda fps: np.arange(int(round(fps / f)) + 1) / fps
    clip = lambda fps: np.stack([np.zeros_like(t(fps)), np.zeros_like(t(fps)), np.sin(2 * np.pi * f * t(fps))], -1)[:, None, :]
    sparse = jitter(clip(24 * f), 24 * f); dense = jitter(clip(67 * f), 67 * f)
    assert not sparse['pass'] and sparse['120Hz'] > 2, sparse
    assert dense['pass'] and max(v for k, v in dense.items() if k.endswith('Hz')) <= JT_MAX, dense


def _rig_setup(tmp_path):
    import shutil, pytest
    if shutil.which('node') is None: pytest.skip('node not installed')
    from creature_maker.record import adapt
    out = str(tmp_path / 'beryx'); build(REC, out, res=64, dense_form=False, log=lambda *a: None)
    C = json.load(open(os.path.join(out, 'cage.json'))); V = np.load(os.path.join(out, 'cage.npz'))['V']; rec = adapt(REC, C.get('style'))
    raw = json.load(open(REC))            # the proof record has no gait yet: lend it one, as test_swim_clip_loops does
    raw['body'] = dict(raw.get('body', {}), motion=dict(A=0.1, alpha=3.4, lam=1.0, St=0.3, U=1.5, f=3.0, alphaSlope=0.6, alphaMin=2.8, alphaMax=4.4))
    return C, V, rec, raw


def test_head_is_one_rigid_bone_and_the_bend_starts_behind_the_gill_covers(tmp_path):
    """RG1 (the reference rigs keep the cranium rigid through a swim and a turn; the first bend starts right behind the gill covers):
    spine_00 runs from the snout to the head's end (the gill cover's rear line of the record, no further back than the pectoral base),
    every vertex ahead of it rides the head bone alone, so linear blend skinning through the swim clip moves no head vertex against
    the head bone. Planted: the old rule (bones evenly from the snout, weights blended between bone centres) bends the skull."""
    from creature_maker import checks, rig, swim_clip
    C, V, rec, raw = _rig_setup(tmp_path)
    he = rig.head_end(rec); assert C['head_end'] == he == min(np.asarray(rec['cover']['rear'])[:, 0].max(), rec['fins']['pectoral']['x'])
    NB, xs = rig.spine_stations(C); assert xs[1] == he and np.allclose(np.diff(xs[1:]), np.diff(xs[1:])[0]) and xs[1] - xs[0] > 2 * (xs[2] - xs[1])
    def run(c):
        bl = rig.bones(c, V, rec) + rig.fin_bones(c); W, _ = rig.weights(c, V, rec); assert np.allclose(sum(W.values()), 1.0)
        return W, swim_clip.rig_checks(C, V, W, bl, swim_clip.clips(c, V, raw, bl))
    W, R = run(C); head = V[:, 0] <= he
    assert np.allclose(sum(w for n, w in W.items() if not n.startswith('spine_') or n == 'spine_00')[head], 1.0)   # head bones and the head alone and W['spine_01'][V[:, 0] > he].max() > 0.99
    assert R['RG1_pass'] and R['RG1_head_bend_pctBL'] < 1e-6 and R['RG1_head_verts'] > 100, R
    Wf, Rf = run(dict(C, rig_fault='even'))
    assert not Rf['RG1_pass'] and Rf['RG1_head_bend_pctBL'] > 0.1, Rf          # the skull's rear moved by over 0.1 % BL against its front
    sw = swim_clip.clips(C, V, raw, rig.bones(C, V, rec) + rig.fin_bones(C))
    assert abs(sw['extras']['wave']['s_rigid'] - he / C['xend']) < 1e-3 and sw['extras']['jitter']['JT1_pass']    # the wave starts at the head's end
    with __import__('pytest').raises(KeyError): rig.spine_stations({k: v for k, v in C.items() if k != 'head_end'})


def test_fin_chains_carry_the_fins_and_trail_the_body(tmp_path):
    """RG2, RG3 (the reference rigs: pectorals flex along the blade, caudal lobes lag past the peduncle bend): paired fins have a
    root -> tip chain, the caudal fin a root and two lobe bones; weights pass along the fin by T; in swim_loop each tip trails its
    rigid place (a positive phase lag) with a measured flex, the loop still closes and no key kinks (JT1 at 30/60/120/144 Hz).
    Planted: a fin all on its root bone, chains that do not trail (boards), chains that LEAD the body."""
    from creature_maker import checks, rig, swim_clip
    C, V, rec, raw = _rig_setup(tmp_path)
    fb = rig.fin_bones(C); bl = rig.bones(C, V, rec) + fb; names = [b['name'] for b in bl]
    assert len(names) == len(set(names)) <= checks.BONES_MAX                                   # the export's bone budget (P7)
    assert not {b['name'] for b in fb} & ({'fin_' + k for k in C['fins']} | set(C['fins']))     # no bone named as a fin's mesh node (Godot)
    assert {'fin_caudal_root', 'fin_caudal_upper', 'fin_caudal_lower'} <= set(names)
    for k, f in C['fins'].items():
        g = rig.fin_groups(C, k); T = np.asarray(f['T'], float); assert np.allclose(sum(g.values()), 1.0)
        own = [n for n in g if n.startswith('fin_')]
        if k.startswith(rig.PAIRED) and f.get('fan'):
            # critic loop round 5: a ray fan's two bones are its end rays; the edge is all the fin's own, the first ray's tip on
            # the root bone, the last ray's on the tip bone, the rays between shared by their place in the fan
            n0, nc = rig.fan_card(f), int(f['fan']['cols']); gr, gt = g[f'fin_{k}_root'], g[f'fin_{k}_tip']
            assert own == [f'fin_{k}_root', f'fin_{k}_tip'] and np.allclose((gr + gt)[T >= 1], 1.0) and gr[n0 - nc] == 1.0 and gt[n0 - 1] == 1.0
        elif k.startswith(rig.PAIRED):
            assert own == [f'fin_{k}_root', f'fin_{k}_tip'] and g[f'fin_{k}_tip'][T >= 1].min() == 1.0 and g[f'fin_{k}_root'][T >= 1].max() == 0.0
            assert sum(g[n] for n in own)[T <= 0].max() == 0.0                    # the root row stays welded to the skin's own bones
        elif k == 'caudal': assert len(own) == 3 and (g['fin_caudal_upper'] + g['fin_caudal_lower'])[T >= 1].min() > 0.999
        else:                                                                     # soft rays lean on their ray bones, spines and the root row ride the trunk
            w = rig.median_place(C, k); nc = f['median']['cols']; tot = sum((g[n] for n in own), np.zeros(len(T)))
            assert np.allclose(tot, w, atol=0.021) and tot[:nc].max() == 0.0 and w.max() > 0.9 * (f['median']['rays'] > f['median']['spines'])
            if f['median']['spines']: assert w.reshape(-1, nc)[:, 0].max() == 0.0
            sw = rig.median_sway(C, k, swim_clip.MED_GAIN); assert sw[:nc].max() == 0.0 and sw.max() <= 1.0
    W, _ = rig.weights(C, V, rec); SW = swim_clip.clips(C, V, raw, bl); R = swim_clip.rig_checks(C, V, W, bl, SW)
    assert R['RG2_pass'] and R['RG3_pass'] and R['RG4_pass'] and R['RG_pass'], R
    c = R['RG3_caudal']['caudal']; assert swim_clip.RG3_FLEX_MIN <= c['flex_peak_deg'] <= swim_clip.FLEX_MAX_DEG and c['tip_lag_turns'] > swim_clip.RG_LAG_MIN, c
    assert SW['loop_err'] < 1e-4 and SW['extras']['jitter']['JT1_pass'] and len(SW['swim'][0]) == C['bones'] + 4 + 2 * len(fb), SW['extras']['jitter']   # chain + 2 covers + fin bones and their tips
    assert set(SW['extras']['rig']['fin_measures']) == {b['name'] for b in fb}
    # planted
    Rr = swim_clip.rig_checks(C, V, W, bl, SW, fin_fault='rigid'); assert not Rr['RG2_pass'] and not Rr['RG3_pass'] and not Rr['RG4_pass'], Rr
    Rb = swim_clip.rig_checks(C, V, W, bl, swim_clip.clips(C, V, raw, bl, fin_fault='board')); assert not Rb['RG2_pass'] and not Rb['RG3_pass'], Rb
    nb = C['bones'] + 4; body = tuple(a[:, :nb] if i > 1 else a[:nb] for i, a in enumerate(SW['swim']))
    lead, m = swim_clip.fin_lag(body, C, bl, {b['fin']: 0.25 for b in fb}, {b['fin']: -0.25 for b in fb})
    Rl = swim_clip.rig_checks(C, V, W, bl, dict(swim=lead, fin_measures=m)); assert not Rl['RG3_pass'] and Rl['RG3_caudal']['caudal']['tip_lag_turns'] < 0, Rl
    # a clip that does not loop (a turn, a start): the chain starts from rest and trails what the body does next
    nl, m2 = swim_clip.fin_lag(body, C, bl, {b['fin']: 8 for b in fb}, {b['fin']: 0.25 for b in fb}, loop=False)
    i = nl[0].index('fin_caudal_upper'); j = body[0].index(swim_clip.bone_joints(C['bones'])[f"spine_{C['bones'] - 1:02d}"])
    assert np.allclose(nl[3][0, i], body[3][0, j]) and m2['fin_caudal_upper']['flex_peak_deg'] > 1


def test_fin_edge_fray_runs_whole_where_rays_crowd(monkeypatch):
    """export r7 fins: the fray between ray tips was a share of the ray's length everywhere, so at a lobe's tip, where the
    columns crowd, it cut V notches as deep as on the open margin (prongs). It is held to FRAY_GAP of the tip-to-tip gap."""
    import creature_maker.fins as FN; monkeypatch.setattr(FN, 'SOFT_FRAY', 0.015)        # the rule, at the ceiling study's fray (the default is 0)
    from creature_maker.fins import fray_depth, FRAY_GAP; SOFT_FRAY = FN.SOFT_FRAY
    Mb = 5; base = np.stack([np.arange(Mb) * 0.02, np.zeros(Mb), np.zeros(Mb)], -1)
    tips = np.stack([[0.0, 0.001, 0.002, 0.04, 0.08], np.full(Mb, 0.2), np.zeros(Mb)], -1)    # three crowded tips, then an open margin
    fin = dict(V=np.r_[base, tips], lens=np.linalg.norm(tips - base, axis=1))
    su = np.array([0.1, 0.9]); d = fray_depth(fin, Mb, su)
    assert d[0] < 0.1 * SOFT_FRAY and abs(d[1] / min(SOFT_FRAY, FRAY_GAP * 0.04 / 0.2) - 1) < 0.02, d      # the open margin: the gap rule


def test_a_flank_fin_lies_along_the_body(tmp_path):
    """export r8: a flat pectoral blade at its out angle stood 6-8 % SL off the lower flank where the body narrows to the
    belly; seen from below the far fin's edge was a needle hanging under the belly. At rest a fin on the flank follows the
    body, no further off the skin under it than PAIR_HUG (PF8); the old flat blade ('loose') must be caught."""
    from creature_maker.fins import paired_sheet, PAIR_HUG
    from creature_maker.checks import paired_fin_checks, PF_HUG_TOL
    C, form, rec = _traced_paired(tmp_path); f = rec['fins']['pectoral']
    sh = lambda flt: {f'pectoral_{s}': (paired_sheet(form, f, g, flt), f) for s, g in (('L', 1), ('R', -1))}
    good, bad = paired_fin_checks(sh(None), form), paired_fin_checks(sh('loose'), form)
    assert good['PF8_pass'] and good['PF2_pass'] and good['PF3_pass'] and good['PF1_pass'], good
    assert bad['PF8_flank_stand_pctSL'] > 100 * PF_HUG_TOL * PAIR_HUG and not bad['PF8_pass'], (good, bad)


def test_a_resting_pectoral_is_a_fan_of_rays_on_a_curved_base(tmp_path):
    """critic loop round 5 (Fable: smooth CG edges not led by the rays, a square-cut base, moire from ray tubes): the resting
    pectoral is built as the real fin is, a fan of rays with membrane between, one card column per record ray and one between
    (PR1), its heads on a short bowed row (PR2), the margin notched between ray tips where rays meet it squarely (PR3), no ray
    kinked (PR4), no relief finer than two pixels and tubes on the leading ray only (PR5). The builder's own faults: the
    old card grid, a straight row of heads, membrane ending on the smooth outline, each caught."""
    from creature_maker.checks import pectoral_ray_checks
    from creature_maker.fins import paired_sheet, PAIR_TUBES
    C, form, rec = _traced_paired(tmp_path); f = rec['fins']['pectoral']
    def built(kind):
        out = {}
        for s_, sg in (('L', 1), ('R', -1)):
            V = paired_sheet(form, f, sg, kind); nr_, nc_ = V.shape[:2]
            out[f'pectoral_{s_}'] = dict(V=V.reshape(-1, 3), F=[[r * nc_ + i, r * nc_ + i + 1, (r + 1) * nc_ + i + 1, (r + 1) * nc_ + i] for r in range(nr_ - 1) for i in range(nc_ - 1)], T=[])
        return out
    tubes = {'pectoral_L': PAIR_TUBES, 'pectoral_R': PAIR_TUBES}
    R = pectoral_ray_checks(C, form, rec, fins={**C['fins'], **built(None)}, tubes=tubes)
    assert all(R[f'PR{i}_pass'] for i in range(1, 6)) and R['PR1_columns'] == [2 * int(f['rays']) - 1], R   # both sides, one column count
    assert not pectoral_ray_checks(C, form, rec, fins={**C['fins'], **built('cardgrid')}, tubes=tubes)['PR1_pass']
    assert not pectoral_ray_checks(C, form, rec, fins={**C['fins'], **built('straightroot')}, tubes=tubes)['PR2_pass']
    # this proof pectoral is a pure sickle: its rays graze the whole rear margin (PR3_grazing_share 1), where the tips lead the edge
    # by running along it and no notch is asked for; there the smooth outline is caught only if it leaves the chords. The fault is
    # caught on the four test fish's builds (checks PLANTED); here it must be caught wherever a gap meets the rays squarely
    R3 = pectoral_ray_checks(C, form, rec, fins={**C['fins'], **built('smoothedge')}, tubes=tubes)
    assert (not R3['PR3_pass']) if R['PR3_grazing_share'] < 1 else R3['PR3_grazing_share'] == 1, (R, R3)
    assert not pectoral_ray_checks(C, form, rec, fins={**C['fins'], **built(None)}, tubes={k: int(f['rays']) for k in tubes})['PR5_pass']


TREV = os.path.join(ROOT, '..', 'tracer', 'tests', 'data', 'trevally_record.json')   # a full Species record with jaw lines and a gill V


def test_gill_holes_keep_the_pharynx_floor(tmp_path, monkeypatch):
    """the gill holes lie in the pharynx's side walls and its floor stays whole (OP5). Run down to the floor (export r8, trevally),
    the two passages met on the midline in a thin septum, seen through the open mouth as two black tabs. Planted back (the floor
    rule off and no tube rings added for the leg) it must be caught."""
    from creature_maker.checks import pharynx_floor
    from creature_maker.cage import gill, mouth
    C, V, rec, form, B = _cage(json.load(open(TREV)), tmp_path, 'trev')
    assert B.gill.info and B.gill.info.get('ia') is not None          # this record has a ventral leg
    R = pharynx_floor(C, V); assert R['OP5_pass'], R
    monkeypatch.setattr(gill, 'FLOOR_DEG', 0.0); monkeypatch.setattr(mouth, 'TUBE_ADD_MAX', 0)
    C1, V1, *_ = _cage(json.load(open(TREV)), tmp_path, 'trev_floor')
    monkeypatch.setattr(gill, 'FLOOR_DEG', 40.0)
    assert not pharynx_floor(C1, V1)['OP5_pass']


def test_throat_bar_drops_the_floor_with_the_jaw(tmp_path):
    """the open mouth is two bars: the jaw about its joint and the throat (hyoid) bar about its rear end, its front tied between the
    jaw's rami. With the jaw alone, faded round under its joint, the throat behind the joint rode up as the jaw dropped (export
    r7-r10, trevally: 0.40 % SL, a notch behind a ballooned chin; GP2). With the bar: no skin rises, the bar's front drops as far as
    the jaw carries it, the rig's skinning is the stress pose, and every weight row sums to 1."""
    from creature_maker import pose, rig
    C, V, rec, form, B = _cage(json.load(open(TREV)), tmp_path, 'trev_hy'); C = dict(C, bones=rec['bones'], head_end=rig.head_end(rec))
    assert rec.get('hyoid') and 'hyoid.' not in str(rec['defaults_used'])
    S = pose.stress(C, V, rec, gape_steps=[rec['gape_deg']], flare_steps=())
    assert S['GP2_pass'] and S['GP1_pass'], S
    bad = pose.stress(C, V, rec, gape_steps=[], flare_steps=(), jaw_w=pose.jaw_weights(C, V, rec, fade_end=170.0), hyoid=False)
    assert not bad['GP2_pass'], bad
    nob = pose.stress(C, V, rec, gape_steps=[], flare_steps=(), hyoid=False)      # GP3: the bar shrinks the open throat's notch
    assert S['GP3_notch_pctSL'] < nob['GP3_notch_pctSL'] and not nob['GP3_pass'], (S['GP3_notch_pctSL'], nob['GP3_notch_pctSL'])
    pv, fr = pose.hyoid_frame(rec); J = C['openings']['jaw_joint']; g = rec['gape_deg']; k = pose.hyoid_share(C, rec)
    assert 0 < k < 1.5 and abs(pose._turn(fr, pv, k * g)[1] - pose._turn(fr, J, g)[1]) < 1e-6
    bl = rig.bones(C, V, rec); W, _ = rig.weights(C, V, rec)
    assert 'hyoid' in W and W['hyoid'].max() > 0.5
    tot = sum(W.values()); used = np.zeros(len(V), bool); used[[v for f in C['faces'] for v in f]] = True
    assert np.abs(tot[used] - 1).max() < 1e-6
    assert rig.gape_moves(C, V, rec, bl, g)['hyoid'] == k * g
    P = rig.skin(V, W, bl, rig.gape_moves(C, V, rec, bl, g))            # jaw, throat bar and (this record has a maxilla) the upper jaw
    assert np.abs(P - rig.stress_pose(C, V, rec, 'gape', g)).max() < 1e-9


def test_upper_jaw_protrudes_with_the_gape(tmp_path):
    """EXP-HEAD-1: a bony fish's mouth is not a scissor. As the jaw drops the maxilla turns about its head (record jaw.maxKnob) and the
    premaxilla slides forward and down (record jaw.linkage), carrying the upper lip: UJ1 at the real gape. The rig's maxilla and premax
    bones skin the cage into exactly that pose, their tables are the exact moves, the bone budget holds, the gape steps add no
    crossings, and the old scissor mouth (planted: no upper jaw) is caught."""
    from creature_maker import pose, pose_head, rig
    from creature_maker.checks import BONES_MAX
    C, V, rec, form, B = _cage(json.load(open(TREV)), tmp_path, 'trev_uj'); C = dict(C, bones=rec['bones'], head_end=rig.head_end(rec))
    L = pose_head.link_of(C, rec, V); assert L is not None and L['PL'] is not None
    g = rec['gape_deg']; t, s = pose_head.moves(L, g)
    assert 0 < t <= pose_head.MX_MOST and s[0] < 0                    # the maxilla turns; the premaxilla goes forward
    R = pose_head.protrusion_check(C, V, rec); assert R['UJ1_pass'], R
    assert not pose_head.protrusion_check(dict(C, rig_fault='no_upper_jaw'), V, rec)['UJ1_pass']
    assert R['UJ2_pass'], R                                                             # UJ2: the slide is shared by the lip's rows
    S = pose.stress(C, V, rec, gape_steps=[10, g], flare_steps=())
    assert all(S['gape'][d]['new_crossings'] == 0 and S['gape'][d]['flipped'] == 0 for d in (10, g)), S['gape']
    bl = rig.bones(C, V, rec); W, _ = rig.weights(C, V, rec); names = [b['name'] for b in bl]
    assert {'maxilla', 'premax', 'rictus'} <= set(names) and len(bl) + 2 * rig.FIN_CHAIN + 3 <= BONES_MAX      # + paired chains + caudal (this cage has no fins)
    used = np.zeros(len(V), bool); used[[v for f in C['faces'] for v in f]] = True
    assert np.abs(sum(W.values())[used] - 1).max() < 1e-6 and min(w.min() for w in W.values()) > -1e-9
    for d in (10, g, 1.3 * g):
        assert np.abs(rig.skin(V, W, bl, rig.gape_moves(C, V, rec, bl, d)) - rig.stress_pose(C, V, rec, 'gape', d)).max() < 1e-9
    cv = {b['name']: b['curve'] for b in bl if 'curve' in b}
    assert abs(cv['maxilla']['turn_deg'][int(g)] - pose_head.maxilla_turn(L, int(g))) < 1e-5 and 'slide_SL' in cv['premax']
    W0, _ = rig.weights(dict(C, rig_fault='no_upper_jaw'), V, rec); assert 'maxilla' not in W0


def test_the_corner_slides_along_the_lower_jaw(tmp_path):
    """no duck's bill (Gary 22 Dec): as the mouth opens its corner stays on the lower lip and slides forward along it, so the upper jaw
    swings toward upright. Measured on a jaw with its joint well behind the mouth (this record's moved 5 % SL back): the maxilla turns at least a third of the
    jaw's angle, never back, slowly at first; the rear edge's foot lies on the lip as the jaw carries it, in the linkage and in the posed skin."""
    from creature_maker import pose, pose_head as H, rig
    raw = json.load(open(TREV)); R_ = raw.get('record', raw); R_['skeleton']['jawJoint'][0] += 0.05 * R_['outline']['end']
    C, V, rec, form, B = _cage(raw, tmp_path, 'trev_mx'); C = dict(C, bones=rec['bones'], head_end=rig.head_end(rec)); L = H.link_of(C, rec, V); g = rec['gape_deg']
    t = np.array([H.maxilla_turn(L, d) for d in np.linspace(0, g, 13)]); assert (np.diff(t) >= 0).all() and t[-1] > g / 3 and t[4] < t[-1] / 3, t
    O = C['openings']; jr = O['jr']; c0 = V[O['mouth_rows'][0][jr]]; P = pose.gape_pose(C, V, rec, g); c = P[O['mouth_rows'][0][jr]]
    foot, head = H.corner_at(L, g), H.bone_end_at(L, g); low = H._rot2(L['seam'], L['joint'], np.radians(g)); o = np.argsort(low[:, 0])      # (since 29 Dec the open mouth's rear edge stands: its foot on the lower lip, its head at the maxilla's end, the corner its middle)
    assert abs(foot[1] - np.interp(foot[0], low[o, 0], low[o, 1])) < 1e-6 and head[1] > foot[1]; assert np.abs(c[:2] - (foot + head) / 2).max() < 0.004 and c[0] < c0[0] - 0.005, (c0, c, foot, head)
    u = np.linspace(0, 1, 200); w = H._lower_run(u, H.SLIDE_MOST); assert w[0] == 1 and w[-1] == 0 and (np.diff(u + H.SLIDE_MOST * w) > 0).all()      # the lip never passes itself


def test_the_open_mouth_is_round_not_a_wedge(tmp_path, monkeypatch):
    """29 Dec 2026: at the record's gape the corner lies no further behind the line from lip to lip than a living snapper's (OPEN_DEPTH; the old rule left a trevally's 1.4 openings back), the
    opening stands well open three quarters of the way in (a V: a quarter), the skin never crosses itself on the way, and the lips' own rows run on: no row of the upper lip passes the next.
    The rig's maxilla carries its glide. Planted: a corner that stays far back, and the upper lip handed over by an eased step."""
    from creature_maker import pose, pose_head as H, rig
    C, V, rec, form, B = _cage(json.load(open(TREV)), tmp_path, 'trev_round'); C = dict(C, bones=rec['bones'], head_end=rig.head_end(rec)); g = rec['gape_deg']; O = C['openings']; jr = O['jr']

    def look():
        q = pose.gape_pose(C, V, rec, g)[O['mouth_rows'][0]][:, :2]; n = len(q) // 2; up, lo = q[0], q[n]; h = np.linalg.norm(lo - up); u = (lo - up) / h; b = np.array([-u[1], u[0]]); b = b if b[0] > 0 else -b
        d = (q[jr] - up) @ b; at = lambda r, s: np.interp(s * d, np.maximum.accumulate((r - up) @ b), (r - up) @ u)
        return d / h, float(at(q[jr:n + 1][::-1], .75) - at(q[:jr + 1], .75)) / h
    depth, rear = look(); assert depth < H.OPEN_DEPTH + .1 and rear > .4, (depth, rear)
    S = pose.stress(C, V, rec, gape_steps=[g * k for k in (.35, .65, 1)], flare_steps=()); assert all(x['new_crossings'] == 0 for x in S['gape'].values()), S['gape']
    b = next(b for b in rig.bones(C, V, rec) if b['name'] == 'maxilla'); assert 'slide_SL' in b['curve'] and abs(np.asarray(b['curve']['slide_SL'][int(g)])[:2] - H.maxilla_slide(H.link_of(C, rec, V), int(g))).max() < 1e-5
    monkeypatch.setattr(H, 'OPEN_DEPTH', 1.4); assert look()[0] > 1.0


def test_cover_fan_is_the_stress_flare(tmp_path):
    """with a gill V the covers flare as a fan closed at the throat (pose.flare blends the lower cover toward a turn about hinge -> apex).
    The export had one bone a side and shipped the vertical turn alone, 2.5 % SL off the tested flare at the real angle; now the
    covers have fan bones and the skin is the stress test's flare exactly, with no new crossings to 1.3 x the real angle."""
    from creature_maker import pose, pose_head, rig
    C, V, rec, form, B = _cage(json.load(open(TREV)), tmp_path, 'trev_fan'); C = dict(C, bones=rec['bones'], head_end=rig.head_end(rec))
    F = pose_head.cover_fan(C, V, rec); assert F is not None
    wc = pose.cover_weights(C, V, rec); assert np.allclose(F[1]['up'] + F[1]['fan'] + F[-1]['up'] + F[-1]['fan'], np.where(V[:, 2] != 0, wc, 0))
    bl = rig.bones(C, V, rec); W, _ = rig.weights(C, V, rec); assert {'opercleL_fan', 'opercleR_fan'} <= set(W)
    for d in (10, pose.FLARE_REAL, 1.3 * pose.FLARE_REAL):
        assert np.abs(rig.skin(V, W, bl, rig.flare_moves(bl, d)) - rig.stress_pose(C, V, rec, 'flare', d)).max() < 1e-9
    plain = rig.skin(V, W, bl, {'opercleL': pose.FLARE_REAL, 'opercleR': pose.FLARE_REAL})        # the old export: covers without fans
    assert np.abs(plain - rig.stress_pose(C, V, rec, 'flare', pose.FLARE_REAL)).max() > 1e-3
    S = pose.stress(C, V, rec, gape_steps=[], flare_steps=(10, 20, round(1.3 * pose.FLARE_REAL)))
    assert all(s['new_crossings'] == 0 and s['flipped'] == 0 for s in S['flare'].values()), S['flare']

def test_lower_jaw_is_built_to_the_record_width():
    """under the mouth the head is the lower jaw: on the mandible's lower edge its half-width is the record's (jaw.mandibleLow z)
    plus the skin (JW1), as one convex shell (JW2), and the loft stays fair doing it (FM1). The traced oval alone (the jaw rule off) is a box round the jaw.
    This record's trace is already slim under the mouth, so the head is traced 1.6 x wider (the stress trevally's box: 2.3 x)."""
    from creature_maker.record import adapt
    from creature_maker.form import Form
    from creature_maker.checks import jaw_width_check, form_fair, jaw_round_check
    rec = adapt(TREV); rec['outline']['hw'] = [[x, 1.6 * w] for x, w in rec['outline']['hw']]; f = Form(rec)
    R = jaw_width_check(f); assert R['JW1_pass'], R
    assert form_fair(f)['FM1_pass']
    R = jaw_round_check(f); assert R['JW2_pass'], R      # one convex shell: no horseshoe round the chin

    class NoJaw(Form):
        def _jaw_profile(self, rec): return None
    assert not jaw_width_check(NoJaw(rec))['JW1_pass']


def test_coat_marks_grow_on_the_skin_and_placed_marks_are_not_drawn(tmp_path):
    """Paint round 11's grown coat (coat/grow_rd.js, ported unchanged) grows dark spots on the proof record's skin: the spots darken
    a share of the trunk texels near the layer's asked cover, the ground elsewhere is untouched, and a placed mark in the same record
    is not drawn but listed (GROWN ONLY)."""
    import shutil, pytest
    if shutil.which('node') is None: pytest.skip('node not installed (grown coat solver)')
    from PIL import Image
    D = json.load(open(REC))
    sp = dict(kind='grown', express='soft', **{'class': 'spots'}, spacing_SL=0.06, size_SL=0.022, soft=0.3,
              cells=dict(M=0.95), zone=dict(s=[0.0, 1.0], region='whole'))
    D['record'].setdefault('paint', {})['marks'] = [sp, dict(kind='bar', s=0.5, w=0.05)]
    rp = str(tmp_path / 'rec.json'); json.dump(D, open(rp, 'w'))
    D0 = json.load(open(REC)); rp0 = str(tmp_path / 'rec0.json'); json.dump(D0, open(rp0, 'w'))
    out, out0 = str(tmp_path / 'grown'), str(tmp_path / 'plain')
    build(rp, out, res=128, dense_form=False, log=lambda *a: None); build(rp0, out0, res=128, dense_form=False, log=lambda *a: None)
    C = json.load(open(os.path.join(out, 'cage.json')))
    assert any(d.get('source') == 'SKIPPED' and 'grown only' in str(d.get('value')) and 'bar' in str(d.get('value')) for d in C['inputs'] if isinstance(d, dict))
    A = np.asarray(Image.open(os.path.join(out, 'body_base.png'))).astype(float)[..., :3].mean(-1)
    B = np.asarray(Image.open(os.path.join(out0, 'body_base.png'))).astype(float)[..., :3].mean(-1)
    M = np.load(os.path.join(out, 'body_mask.npy'))[::-1] > 0
    d = (B - A)[M]
    dark = float((d > 20).mean())
    assert 0.03 < dark < 0.6, dark                        # spots grew, and they do not flood the skin
    assert float((np.abs(d) < 2).mean()) > 0.3            # between the spots the ground is the same as without marks
    assert (d > -3).all()                                 # dark spots only darken


def test_fin_rays_are_darker_than_the_membrane_in_the_colour(tmp_path):
    """the rays carry in the fin's base colour (darker than the membrane between them), not only in the normal map: a sunlit fin
    face showed no rays and a fin pair read as one striped and one pale blade (export interim r16)."""
    from PIL import Image
    from creature_maker import fins as fm
    out = str(tmp_path / 'beryx'); build(REC, out, res=64, dense_form=False, log=lambda *a: None)
    A = np.asarray(Image.open(os.path.join(out, 'fin_base.png'))).astype(float)
    on = A[..., 3] > 0; L = A[..., :3].mean(-1)
    row = int(np.argmax(on.sum(1))); r = L[row][on[row]]
    assert (r.max() - r.min()) / r.max() > 0.5 * fm.RAY_DARK, (r.min(), r.max())


def test_the_orbit_has_one_rim_the_swelling(tmp_path):
    """round the eye the solid is the loft with its swelling (Form._tissue_eye) and the bone plates, nothing laid on top: an old
    circumorbital ring over the swelling made a second rim, a plateau with square walls that baked as a crumpled lid crease from
    above (trevally r15) and doubled the top view's hump over the record's bulge."""
    from creature_maker.record import adapt
    from creature_maker import form as fm
    F = fm.Form(adapt(REC))
    a = np.linspace(0, 2 * np.pi, 48, endpoint=False); rho = np.linspace(0.95, 1.6, 8)
    A, Rr = np.meshgrid(a, rho); x = F.ex + F.er * Rr * np.cos(A); y = F.eyy + F.er * Rr * np.sin(A)
    z = np.abs(F.z_on(x.ravel(), y.ravel())).reshape(x.shape)
    P = np.stack([x, y, z], -1)
    for dz in (-0.004, 0.0, 0.003):
        Q = P + [0, 0, dz]; d0 = F.sd_body(Q); T, _, _ = F.plates(Q, d0)
        assert np.allclose(F.sd_full(Q, cleft=False), d0 - T - fm.SKIN_OVER, atol=1e-9)


def test_a_fin_takes_its_own_measured_colour(tmp_path):
    """record paint.fins.<fin>.lab (measured) colours that fin alone: one colour for every fin left the trevally's dark pectoral as
    pale as its back (value board 29 Nov). The generic fin cells blocks in the records do not count as a measurement."""
    from creature_maker.record import adapt
    D = json.load(open(REC)); D['record'].setdefault('paint', {}).setdefault('fins', {})['pectoral'] = dict(lab=[25.0, 2.0, 4.0])
    rp = str(tmp_path / 'rec.json'); json.dump(D, open(rp, 'w'))
    P = adapt(rp)['paint']; assert set(P['fins']) == {'pectoral'}
    assert sum(P['fins']['pectoral']) < 0.5 * sum(P['fin'])
    D['record']['paint']['fins']['pectoral'] = dict(cells=dict(M=0.9)); json.dump(D, open(rp, 'w'))
    assert 'pectoral' not in adapt(rp)['paint']['fins']


def test_head_regions_colour_the_ground_by_anatomy(tmp_path):
    """record paint.ground.regions: measured head colours by anatomy, part of the ground (Gary 29 Nov, values first): 'head' darkens
    the skin ahead of the gill opening and leaves the trunk as it was."""
    from PIL import Image
    D = json.load(open(REC)); D['record']['paint']['ground']['regions'] = dict(head=dict(lab=[20.0, 3.0, 6.0]))
    rp = str(tmp_path / 'rec.json'); json.dump(D, open(rp, 'w'))
    a, b = str(tmp_path / 'r'), str(tmp_path / 'p')
    build(rp, a, res=64, dense_form=False, log=lambda *a_: None); build(REC, b, res=64, dense_form=False, log=lambda *a_: None)
    A = np.asarray(Image.open(os.path.join(a, 'body_base.png'))).astype(float)[..., :3].mean(-1)
    B = np.asarray(Image.open(os.path.join(b, 'body_base.png'))).astype(float)[..., :3].mean(-1)
    M = np.load(os.path.join(a, 'body_mask.npy'))[::-1] > 0; d = (B - A)[M]
    assert (d > 15).mean() > 0.05 and (np.abs(d) < 2).mean() > 0.5, ((d > 15).mean(), (np.abs(d) < 2).mean())


def test_a_brassy_face_reaches_the_brow_and_ends_in_a_silver_throat(tmp_path):
    """record paint.ground.regions.head.above / silver_below. Planted: until 26 Dec a head's colour stopped at the countershade line and ran on under the chin, and a jack's
    living face (brassy to the snout, silver at the throat) could not be written down: its cheek stood chalky grey. Tried with a blue green no coat here wears: `above` brings it over the brow, silver_below takes it off the throat."""
    from PIL import Image
    shots = {}
    for nm, R_ in dict(old=dict(lab=[60.0, -35.0, -20.0]), new=dict(lab=[60.0, -35.0, -20.0], above=0.5, silver_below=[-0.55, 0.4])).items():
        D = json.load(open(REC)); D['record']['paint']['ground']['regions'] = dict(head=R_); rp = str(tmp_path / f'{nm}.json'); json.dump(D, open(rp, 'w')); o = str(tmp_path / nm)
        build(rp, o, res=64, dense_form=False, log=lambda *a: None); im = np.asarray(Image.open(os.path.join(o, 'body_base.png'))).astype(float)[..., :3]; shots[nm] = im[..., 1:].mean(-1) - im[..., 0]
        M = np.load(os.path.join(o, 'body_mask.npy'))[::-1] > 0
    d = (shots['new'] - shots['old'])[M]
    assert (d > 6).mean() > 0.1 and (d < -6).mean() > 0.05 and (np.abs(d) < 2).mean() > 0.3, ((d > 6).mean(), (d < -6).mean(), (np.abs(d) < 2).mean())


def test_a_fin_of_its_own_pigment_keeps_its_hue_beside_the_flank(tmp_path):
    """record paint.fins.<fin>.own_hue. Planted: until 26 Dec every fin within 25 degrees of the back's hue was drawn to it (one pigment, seen through more or less water), and the lemon fins of a
    bluestripe snapper came out in the mustard gold of its flank."""
    from creature_maker import ao_style
    from creature_maker.record import adapt
    D = json.load(open(REC)); P0 = D['record']['paint']; P0['ground']['back'] = dict(P0['ground'].get('back') or {}, lab=[82.0, -9.0, 86.0]); D['record']['skin'] = dict(D['record'].get('skin') or {}, type='scaled'); got = {}
    for nm, more in dict(drawn={}, own=dict(own_hue=True)).items():
        P0['fins'] = {k: dict(lab=[84.0, -30.0, 80.0], tip_lab=[84.0, -30.0, 80.0], **(more if k == 'caudal' else {})) for k in ('caudal', 'anal')}; p = str(tmp_path / f'{nm}.json'); json.dump(D, open(p, 'w'))
        LK = ao_style.profile('nemo'); rec = adapt(p, ao_style.record_style(LK)); ao_style.apply_record(rec, LK); P = rec['paint']; hue = lambda c: float(np.degrees(np.arctan2(*ao_style.lab(np.asarray(c, float))[[2, 1]])))
        got[nm] = [hue(c) - hue(P['back']) for c in (P['fins']['caudal'], P['fins_tip']['caudal'], P['fins']['anal'])]
    assert max(map(abs, got['drawn'])) < 4 and min(got['own'][:2]) > 10 and abs(got['own'][2]) < 4, got


def test_a_silver_fish_keeps_the_strong_blue_its_record_vouches_for(tmp_path):
    """record paint.fins.<fin>.own_hue and paint.marks[].own_hue on a silver fish. Planted: the style holds a silver fish's fins to a chroma of 54 and its bright marks to 46, and a bluefin
    trevally's cobalt tail (75 to 90 on living ones) came out a pale sky blue, its electric spangles as grey blue ovals."""
    from creature_maker import ao_style
    from creature_maker.record import adapt
    D = json.load(open(REC)); R = D['record']; R['skin'] = dict(R.get('skin') or {}, type='silvery'); blue = [38.0, 29.0, -64.0]; got = {}
    for nm, more in dict(held={}, own=dict(own_hue=True)).items():
        R['paint']['fins'] = {k: dict(lab=blue, **more) for k in ('caudal', 'anal')}
        R['paint']['marks'] = [dict(kind='grown', **{'class': 'spots'}, name='spangles', express='soft', soft=0.1, size_SL=0.01, spacing_SL=0.03, cells=dict(M=0.9), zone=dict(s=[0.1, 0.9], region='whole'), lab=[59.0, 0.0, -66.0], **more)]
        p = str(tmp_path / f'{nm}.json'); json.dump(D, open(p, 'w')); LK = ao_style.profile('nemo'); rec = adapt(p, ao_style.record_style(LK)); ao_style.apply_record(rec, LK); P = rec['paint']; C = lambda L: float(np.hypot(L[1], L[2]))
        own = 'caudal' in (P.get('fins_own_hue') or ()); got[nm] = (C(ao_style.lab(ao_style.fin_colour(np.asarray(P['fins']['caudal']), LK, own=own))), C(P['grown'][0]['lab']))
        assert rec.get('ao_fins') == 'pigment'
    assert got['held'][0] < 56 and got['held'][1] < 48 and got['own'][0] > 68 and got['own'][1] > 64, got


def test_silvery_mirror_lightness_from_flash_photo(tmp_path):
    """record paint.ground.shade.mirror_L: a silvery belly's mirror takes the flash-lit belly lightness (its reflectance), not belly_L, the
    median over photos in any light (a mirror shows what it faces): the belly brightens, the back is unchanged."""
    from PIL import Image
    D = json.load(open(REC)); R = D['record']; R.setdefault('skin', {})['type'] = 'silvery'
    sh = R['paint']['ground'].setdefault('shade', {}); sh['belly_L'] = 60.0
    r0 = str(tmp_path / 'r0.json'); json.dump(D, open(r0, 'w'))
    sh['mirror_L'] = 92.0; r1 = str(tmp_path / 'r1.json'); json.dump(D, open(r1, 'w'))
    a, b = str(tmp_path / 'a'), str(tmp_path / 'b')
    build(r0, a, res=64, dense_form=False, log=lambda *a_: None); build(r1, b, res=64, dense_form=False, log=lambda *a_: None)
    A = np.asarray(Image.open(os.path.join(a, 'body_base.png'))).astype(float)[..., :3].mean(-1)
    B = np.asarray(Image.open(os.path.join(b, 'body_base.png'))).astype(float)[..., :3].mean(-1)
    M = np.load(os.path.join(a, 'body_mask.npy'))[::-1] > 0; d = (B - A)[M]
    assert (d > 10).mean() > 0.2 and (d < -2).mean() < 0.01 and (np.abs(d) < 2).mean() > 0.05, ((d > 10).mean(), (d < -2).mean(), (np.abs(d) < 2).mean())


def test_fins_have_ray_tubes_and_a_see_through_membrane(tmp_path):
    """with no triangle budget every fin's rays are their own geometry (tubes, cage-side fins.<k>.R), and the membrane between them
    lets light through (fin atlas alpha under 1 between rays, 1 on them): opaque cards with painted ridges scored fins 43 (rescore 4 Dec)."""
    from PIL import Image
    from creature_maker import fins as fm
    from creature_maker.record import adapt; from creature_maker.form import Form
    rec = adapt(REC); fins = fm.build_fins(Form(rec), rec, str(tmp_path))
    for k, f in fins.items():
        r = f['rays_mesh']; assert len(r['F']) > 0 and len(r['V']) == len(r['T']) == len(r['UV']), k
    A = np.asarray(Image.open(os.path.join(str(tmp_path), 'fin_base.png'))).astype(float)[..., 3] / 255.0
    on = A > 0.02
    assert (A[on] < 0.9).mean() > 0.3 and (A[on] > 0.97).mean() > 0.05


def test_ray_tubes_fit_inside_the_lod0_budget(tmp_path):
    """the build gives the ray tubes only what LOD0's triangle budget (checks.LOD0_TRIS, P1) leaves after the body, eyes and fin
    cards: a tube on every card row took the trevally to 18,740 (P1 and EX7 failed, export thread 4 Dec). Fins get tubes whole
    (a pair together), and each tube stays within RAY_TOL of its heights of the card."""
    from creature_maker import fins as fm
    from creature_maker.checks import LOD0_TRIS, EYE_TRIS_MAX
    out = str(tmp_path / 'beryx'); B = build(REC, out, res=64, dense_form=False, log=lambda *a: None)
    C = json.load(open(os.path.join(out, 'cage.json')))
    body = sum(2 if len(f) == 4 else 1 for f in C['faces']); cards = sum(2 * len(f['F']) for f in C['fins'].values())
    rays = sum(2 * len(f['R']['F']) for f in C['fins'].values())
    assert body + len(B.eye['rims']) * EYE_TRIS_MAX + cards + rays <= LOD0_TRIS - fm.RAY_SLACK
    has = {k: len(f['R']['F']) > 0 for k, f in C['fins'].items()}
    for k in has:
        if k.endswith('_L'): assert has[k] == has[k[:-2] + '_R'], k
    from creature_maker.record import adapt; from creature_maker.form import Form
    os.makedirs(tmp_path / 'f'); rec = adapt(REC); fins = fm.build_fins(Form(rec), rec, str(tmp_path / 'f'))
    S = fm.ray_strands(fins['caudal'], fins['caudal']['rays']); fm.fit_strands(S, None)
    assert all(fm._stray(st, i, j)[0] <= fm.RAY_TOL for st in S for i, j in zip(st['keep'], st['keep'][1:]))
    small = fm.fit_rays(fins, 200)
    assert small['tris'] <= 200 and sum(2 * len(f['rays_mesh']['F']) for f in fins.values()) == small['tris']


def test_near_touching_median_fins_join_with_a_notch():
    """two traced median fins on one edge nearer than MEDIAN_JOIN share a ray in the gap's middle (one membrane, no box-shaped gap
    between two standing end rays: grouper dorsal, rescore 4 Dec); fins further apart stay two fins."""
    from creature_maker import fins as fm
    class Fm:
        XEND = 1.0
        TOP = staticmethod(lambda x: 0.1 + 0 * np.asarray(x, float)); BOT = staticmethod(lambda x: -0.1 + 0 * np.asarray(x, float))
    a = dict(name='d1', top=True, base=[0.3, 0.5], edge=[[0.3, 0.12], [0.4, 0.15], [0.5, 0.12]])
    b = dict(name='d2', top=True, base=[0.515, 0.8], edge=[[0.515, 0.13], [0.6, 0.14], [0.8, 0.1]])
    j = fm.join_median([a, b], Fm())
    assert j[0]['base'][1] == j[1]['base'][0] and abs(j[0]['base'][1] - 0.5075) < 1e-9 and j[0]['edge'][-1] == j[1]['edge'][0]
    assert abs(j[0]['edge'][-1][1] - (0.1 + fm.MEDIAN_NOTCH * 0.02)) < 1e-9 and a['base'] == [0.3, 0.5]
    on = fm.join_median([a, dict(b, base=[0.505, 0.8], edge=[[0.505, 0.118], [0.6, 0.12], [0.8, 0.1]])], Fm()); assert abs(on[0]['edge'][-1][1] - 0.119) < 1e-9      # (edges that meet have their own dip: none is put in besides)
    far = dict(b, base=[0.6, 0.8], edge=[[0.6, 0.13], [0.8, 0.1]])
    assert fm.join_median([a, far], Fm())[0]['base'] == [0.3, 0.5]


def test_budget_neutral_marks_keep_the_regions_value():
    """r11b budget: marks clumped at the squint scale do not change a region's mean luminance; gaps keep their hue."""
    import numpy as np
    from creature_maker.coat.grown import budget, LUM
    rng = np.random.default_rng(1); P = rng.random((20000, 3)) * [0.6, 0.2, 0.02]
    a = ((np.sin(P[:, 0] / 0.02) > 0.6) & (P[:, 1] > 0.1)).astype(float)       # clumps: marks only on the upper half
    g = np.tile([0.30, 0.25, 0.10], (len(P), 1)); m = np.array([0.02, 0.02, 0.03])
    gb = budget(g, a, m, P)
    comp = lambda gg: (gg * (1 - a[:, None]) + m * a[:, None]) @ LUM
    up = P[:, 1] > 0.1; ref = float(g[0] @ LUM) * (1 - a[up].mean()) + float(m @ LUM) * a[up].mean()
    assert abs(comp(gb)[up].mean() - ref) / ref < 0.08
    hue = gb[a == 0] / gb[a == 0].sum(1, keepdims=True)
    assert np.allclose(hue, g[0] / g[0].sum(), atol=0.02)


def test_coat_checks_catch_their_planted_faults(tmp_path):
    import json
    from creature_maker.checks import coat_checks, planted_coat
    rec = dict(fins=dict(median=[dict(name='dorsal1'), dict(name='anal')], pectoral={}, pelvic={}))
    raw = dict(record=dict(paint=dict(fins={k: dict(lab=[50, 0, 0]) for k in ('caudal', 'dorsal', 'anal', 'pectoral', 'pelvic')})))
    json.dump(dict(layers=[dict(cls='spots', fins=True, areas=True, face=0.01, head=0.02, flank=0.03, fin=0.02)]), open(tmp_path / 'coat_stats.json', 'w'))
    R = coat_checks(str(tmp_path), rec, raw)
    assert R['CT1_pass'] and R['CT2_pass'] and R['CT3_pass']
    assert all(planted_coat(str(tmp_path), rec, raw).values())


def _socket(step0=None, n=14, r=0.02, steep=1.2):
    """a socket by hand: the record's eye circle in the side view (n rim vertices; step0 = the first step in deg, the rest
    even) on skin that turns away toward the snout, a patch ring outside it on skin that falls away from the eye (steeply at the
    front), and a tuck ring. Returns (V, rings as cage.json holds them, the eye's axis)."""
    a = np.radians(np.r_[0.0, step0 + (360.0 - step0) * np.arange(n - 1) / (n - 1)] if step0 else 360.0 * np.arange(n) / n) + 0.4
    ax = np.array([-0.45, 0.0, 1.0]); ax /= np.linalg.norm(ax); z = lambda x: 0.05 + 0.45 * (x - 0.1)      # the eye's plane: square to its axis
    rim = np.stack([0.1 + r * np.cos(a), 0.02 + r * np.sin(a), z(0.1 + r * np.cos(a))], -1)
    fall = np.where(np.cos(a - np.pi) > 0.75, steep, 0.3) * 0.35 * r
    out = np.stack([0.1 + 1.35 * r * np.cos(a), 0.02 + 1.35 * r * np.sin(a), z(0.1 + 1.35 * r * np.cos(a))], -1) - fall[:, None] * ax
    V = np.r_[out, rim, rim - 0.6 * r * ax]; ids = lambda k: list(range(k * n, (k + 1) * n))
    return V, [ids(0), ids(1), ids(2)], ax


def test_a_styles_eye_has_a_clear_dome_and_no_drawn_highlight():
    """EY9: a style's eye.dome lays a clear dome on any rim (cage/eye.py dome_mesh): it stands over the rim, its foot lies under the skin's edge all
    round, its facings are one even cap; without a style there is none and no row. Planted: a highlight drawn in the pupil (22 Dec's eye), a dome sunk
    to a flat shell, one lifted off its rim, facings bent on one side."""
    import copy
    from creature_maker.record import adapt
    from creature_maker.cage.eye import eye_row
    from creature_maker import checks, ao_style
    EY = adapt(REC)['eye']; r = EY['d'] / 2; dome = ao_style.PROFILES['nemo']['eye']['dome']
    for step in (None, 60.0):
        V, rings, ax = _socket(step0=step, r=r)
        def cage(d):
            e = eye_row(V, rings[1], rings[0], ax, 1, EY, dome=d)
            return dict(eyes=[dict(c=e['c'].tolist(), n=e['n'].tolist(), r=e['r'], shells=e['shells'], uv=e['uv'])], openings=dict(eye_rings=[rings]))
        assert checks.eye_dome_checks(cage(None), V) == {}
        C = cage(dome); m = C['eyes'][0]['shells']['dome']; clean = np.full((256, 256, 3), 0.05)
        R = checks.eye_dome_checks(C, V, clean); assert R['EY9_pass'], R
        P = np.array(m['V']); assert len(m['F']) <= 720 and all(np.cross(P[f[1]] - P[f[0]], P[f[2]] - P[f[0]]) @ ax > 0 for f in m['F'])      # (720: a rim of 64 corners reads round at arm's length, 40 did not; two eyes are 2 % of the near fish's triangles)
        def planted(k, move):
            D = copy.deepcopy(C); D['eyes'][0]['shells']['dome'][k] = move(np.array(m[k])).tolist(); return checks.eye_dome_checks(D, V, clean)
        drawn = clean.copy(); drawn[110:122, 118:130] = 1.0
        assert not checks.eye_dome_checks(C, V, drawn)['EY9_pass']
        assert not planted('V', lambda v: v - 0.2 * r * ax)['EY9_pass'] and not planted('V', lambda v: v + 0.12 * r * ax)['EY9_pass']
        def bend(n): n = n.copy(); n[: len(n) // 5] += 0.3 * np.array([1.0, 0, 0]); return n / np.linalg.norm(n, axis=1, keepdims=True)
        assert not planted('N', bend)['EY9_pass']


def test_eye_shells_close_any_socket_and_stay_light():
    """the eye's two shells are laid on the rim as built: on an oval rim (the record's circle on a head that turns away) with
    unevenly spaced vertices they leave no opening beside them, the iris passes under the skin's edge and the cornea over it
    (also where the skin falls steeply away), the eye is centred on its opening and not on the mean of the rim's vertices, and
    all of it is 2 x rim vertices + 32 triangles, 72 at most. The iris is flat from its root to the ring round the pupil, the map
    inside that ring is the eye's own plane (the pupil's drawn edge is a circle on the eye, and lies on no wall), and the lens's
    front stands in it as a low round dome, not a cone. The iris shell's normals are the eye's wet facing: one low cap, leaned to
    the front and up (EY6). The 0.6.x eye (round shells of the mean radius about that mean), the funnel iris, round 2's ring
    inside the pupil and its flat facing are caught."""
    from creature_maker.record import adapt
    from creature_maker.cage.eye import eye_row, frame, lens_foot, wet_normals, RING_MAX, IRIS_RING, PUPIL_RING, LENS_RINGS, LENS_FOOT, CORNEA_RING, WINDOW_GAP, WET_DOME, WET_LEAN
    from creature_maker import checks
    EY = adapt(REC)['eye']; r = EY['d'] / 2

    def seat(V, rings, ax, EY=EY):
        e = eye_row(V, rings[1], rings[0], ax, 1, EY)
        C = dict(eyes=[dict(e, c=e['c'].tolist(), n=e['n'].tolist())], openings=dict(eye_rings=[rings]), eye=EY)
        return e, C, checks.eye_seat_checks(C, V)
    V, rings, ax = _socket(r=r)
    e, C, R = seat(V, rings, ax)
    assert R['EY3_pass'] and R['EY3_cover'][0] >= 1.02 and R['EY3_iris_under_R'][0] > 0.01 and R['EY3_cornea_over_R'][0] > 0.01, R
    tris = lambda k: sum(len(m['F']) for m in e[k].values())
    assert tris('shells') == 2 * 14 + 32 <= checks.EYE_TRIS_MAX < checks.EYE_TRIS_FIRST_PORT and 'shells_lod1' not in e
    assert e['shells']['iris']['rings'] == [14, IRIS_RING] + [k for _, k in LENS_RINGS] and e['shells']['cornea']['rings'] == [14] and CORNEA_RING == RING_MAX
    # the iris is flat to the ring round the pupil; the lens's front: ring heights and radii about the eye's axis, from that ring to the front
    X = np.array(e['shells']['iris']['V']) - e['c']; h = X @ ax; rho = np.linalg.norm(X - np.outer(h, ax), axis=1); k0 = 14
    prof = [(rho[k0:k0 + IRIS_RING].mean(), h[k0:k0 + IRIS_RING].mean())]; k0 += IRIS_RING
    for _, k in LENS_RINGS: prof.append((rho[k0:k0 + k].mean(), h[k0:k0 + k].mean())); k0 += k
    prof.append((0.0, h[-1])); slope = [np.degrees(np.arctan2(b[1] - a[1], a[0] - b[0])) for a, b in zip(prof[:-1], prof[1:])]
    assert R['EY3_iris_drop_R'][0] <= 0.01 and abs(prof[0][1] - e['optics']['iris_seat']) < 1e-9 and LENS_FOOT[0] < lens_foot(e['optics']) < LENS_FOOT[1], (R, prof)
    assert abs(prof[0][0] - PUPIL_RING * e['optics']['pupil_r']) < 1e-9 and np.ptp(h[14:14 + IRIS_RING]) < 1e-12                 # the ring: round the pupil, in the iris's plane
    assert R['EY3_pupil_ring'][0] > 1.05 and R['EY3_pupil_off_round'][0] < 1e-6 and 0 < R['EY3_pupil_lift_R'][0] < checks.EY3_LIFT_MAX, R      # the drawn pupil: inside it, a circle on the eye
    assert all(a > 0 for a in slope) and slope[0] < 20, slope                                                                # a low dome from the ring to the front
    assert R['EY3_pupil_round_from_deg'][0] < 30, R                                                                          # from the front and from above the pupil is its drawn ellipse
    assert e['optics']['cornea_sag'] - h[-1] >= WINDOW_GAP * e['r'] - 1e-9 and rho[14 + IRIS_RING:].max() < e['optics']['pupil_r']       # under the window, inside the drawn pupil
    cu = np.array(e['shells']['cornea']['UV']) - 0.5; assert np.hypot(cu[:, 0], cu[:, 1]).max() < 0.5 and e['uv']['edge_in'] > e['uv']['rim'] * 1.03      # the shade ends inside the shell's edges
    # the cornea's edge has a vertex on each rim vertex's spoke: the skin's edge lies on its map as a polygon in the rim's own circle
    assert abs(e['uv']['rim_out'] - e['uv']['rim']) < 1e-6 and e['uv']['rim'] * 0.9 < e['uv']['rim_in'] < e['uv']['rim'], e['uv']
    for m in e['shells'].values():                                            # every triangle faces out of the head
        P = np.array(m['V']); assert all(np.cross(P[f[1]] - P[f[0]], P[f[2]] - P[f[0]]) @ ax > 0 for f in m['F'])
    # the wet facing: the iris shell's normals are one low cap, WET_DOME at the rim, leaned WET_LEAN to the front and up
    e1, e2, n = frame(ax); N = np.array(e['shells']['iris']['N']); assert np.allclose(N, wet_normals(np.array(e['shells']['iris']['V']), e['c'], e1, e2, n, e['r']))
    assert R['EY6_pass'] and abs(R['EY6_wet_dome_deg'][0] - WET_DOME) < 0.05 and np.allclose(R['EY6_wet_lean_deg'][0], WET_LEAN, atol=0.05) and R['EY6_wet_off'][0] < 1e-6, R
    assert N[-1] @ e1 > 0.2 and N[-1] @ e2 > 0 and (N @ n > 0.8).all() and (np.array(e['shells']['cornea']['N']) @ ax > 0.8).all()       # the middle faces to the front and up
    # every planted eye fault is caught on this socket: the cage's (EY3, EY6) and, with node, the maps' (EY4, EY5)
    import shutil
    PL = checks.planted_eyes(C, V); assert all(PL.values()) and sum(k.startswith('EY6 (') for k in PL) >= 5 and sum(k.startswith('EY3 (') for k in PL) >= 8, {k: v for k, v in PL.items() if not v}
    if shutil.which('node'): assert sum(k.startswith('EY5 (') for k in PL) >= 21 and any(k.startswith('EY5 (round 3: the glow a fifth') for k in PL) and sum(k.startswith('EY4 (') for k in PL) >= 7, PL
    # one step of 60 deg: the rim's vertices crowd on the far side, their mean leaves the opening's middle; the shells still close
    # the socket about the middle, and the straight skin edge itself is reported (EY3_rim_flat_R)
    V, rings, ax = _socket(step0=60.0, r=r)
    e, C, R = seat(V, rings, ax)
    off = np.linalg.norm(V[rings[1]].mean(0) - e['c']) / e['r']
    assert off > checks.EY3_CENTRE_MAX and R['EY3_centre_off_R'][0] < 0.01 and R['EY3_cover'][0] >= 1.02, (off, R)
    assert R['EY3_iris_under_R'][0] > 0 and R['EY3_cornea_over_R'][0] > 0 and R['EY3_rim_flat_R'][0] > checks.EY3_FLAT_MAX and not R['EY3_pass'], R
    PL = checks.planted_eyes(C, V)
    assert all(v for k, v in PL.items() if k.startswith(('EY3 (', 'EY6 ('))), PL
    # a rim of 40 vertices is covered by rings of RING_MAX: the budget holds on any fish
    V, rings, ax = _socket(n=40, r=r)
    e, C, R = seat(V, rings, ax)
    assert R['EY3_pass'] and R['EY6_pass'] and tris('shells') == 2 * RING_MAX + 32 == checks.EYE_TRIS_MAX, (R, tris('shells'))
    # a lens that does not reach the iris's plane stands through nothing: the iris shell is one flat disc (no pit, no funnel)
    V, rings, ax = _socket(r=r)
    e = eye_row(V, rings[1], rings[0], ax, 1, dict(EY, lens_ED=0.05))
    X = np.array(e['shells']['iris']['V']) - e['c']; assert np.ptp((X @ ax)[14:]) < 1e-9 and e['optics']['lens_z'] + e['optics']['lens_r'] < e['optics']['iris_seat']
    # a small stated pupil (0.45 of the eye) and a wide one (0.75): the ring follows the pupil, the drawn edge stays inside it and round
    for pu in (0.45, 0.75):
        e, C, R = seat(V, rings, ax, dict(EY, pupil=pu))
        assert R['EY3_pass'] and abs(e['optics']['pupil_r'] / e['r'] - pu) < 1e-9 and R['EY3_pupil_off_round'][0] < 1e-6 and abs(e['uv']['pupil_ring'] / e['uv']['pupil'] - PUPIL_RING) < 1e-9, (pu, R)

def test_no_rim_step_is_wide_enough_to_flatten_the_eye(tmp_path):
    """no step between two rim vertices round the record's eye circle is wider than cage.eye.RIM_STEP_MAX, so no straight skin
    edge cuts into the eye's round outline (EY3_rim_flat_R); with the steps free again (held in the loft's plane only, as up to
    0.6.x) an eye far forward on a head that turns away gets its long edge back. Shown with the mouth's loops straight past the eye
    (cage.mouth.RING_TURN 99 = no bound): since they go round it, this eye's rim is even with free steps too."""
    from creature_maker.cage import eye as CE, mouth as CM
    from creature_maker.cage.eye import shells
    from creature_maker import checks
    D = json.load(open(REC)); E = D['record']['skeleton']['eye']; E['u'] *= 0.72; E['R'] *= 0.6; E['orbitR'] *= 0.6       # a smaller eye, moved toward the snout
    def flat(tag):
        C, V, rec, form, B = _cage(D, tmp_path, tag)
        Ce = dict(eyes=[dict(e, c=e['c'].tolist(), n=e['n'].tolist()) for e in shells(B, V)], openings=dict(eye_rings=B.eye['rings']))
        return checks.eye_seat_checks(Ce, V)
    R = flat('round'); assert R['EY3_pass'] and max(R['EY3_rim_flat_R']) <= checks.EY3_FLAT_MAX, R
    keep = CE.RIM_STEP_MAX, CM.RING_TURN; CM.RING_TURN = 99.0
    try: R = flat('even'); CE.RIM_STEP_MAX = 360.0; R0 = flat('free')
    finally: CE.RIM_STEP_MAX, CM.RING_TURN = keep
    assert R['EY3_pass'] and max(R['EY3_rim_flat_R']) <= checks.EY3_FLAT_MAX, R
    assert not R0['EY3_pass'] and max(R0['EY3_rim_flat_R']) > checks.EY3_FLAT_MAX > max(R['EY3_rim_flat_R']) + 0.01, (R, R0)


def test_eye_look_is_the_old_iris_designer_in_core_gltf_maps(tmp_path, monkeypatch):
    """the eye's look is ported, not rebuilt: the old Eyes work's iris designer and shine set run unchanged (same files), a
    record's own look reaches the map, a record without one is listed as a default, and the maps pass EY4 (an iris: fibres,
    no even ticks, a ring round the pupil, a dark limbal edge, a black pupil with a round edge, the record's own colour, a map as
    fine as the body's) and EY5 (a wet front: pupil and iris one smooth surface for the lamps' own highlight, the pupil a
    dielectric with the lens's faint glow and no step, a clear cornea that mirrors nothing and carries one soft faint glow, the
    limbus a thin crease in shadow, wider at the top, that ends round on the skin). Without node the plain disc is named and
    fails EY4. Eye paint that is no measurement of the record's own fish is flagged, not replaced."""
    import hashlib, shutil, pytest
    from creature_maker.eye_look import maps as EM
    from creature_maker.record import adapt, EYE_PAINT_TEMPLATE
    from creature_maker import checks
    md5 = lambda f: hashlib.md5(open(os.path.join(os.path.dirname(EM.__file__), f), 'rb').read()).hexdigest()
    assert md5('iris_designer.js') == '29d327e086d3dbb440a6d7fb019925a2' and md5('eye_shine.js') == 'e0027a2ee0c1b65510475a167241f822'
    rec = adapt(REC); V, rings, ax = _socket(r=rec['eye']['d'] / 2)
    from creature_maker.cage.eye import eye_row
    e = eye_row(V, rings[1], rings[0], ax, 1, rec['eye']); uv = e['uv']; C = dict(eyes=[e]); edges = checks.cornea_edges(C)
    assert EM.tex_size(64) == 128 and EM.tex_size(1024) == 1024 and EM.tex_size(4096) == 1024 and EM.cornea_size(1024) == 512
    cr, co, cn = EM.cornea_maps(uv, 128)
    assert co[..., 1].min() == 1 and co[..., 2].max() == 0 and np.allclose(cn, (0.5, 0.5, 1.0))          # the cornea mirrors no lamp, and faces as its shell does
    look = lambda b_, n_, o_, i_, EY=None, **kw: checks.eye_look_checks(dict(dict(base=b_, normal=n_, orm=o_, cornea=cr, cornea_orm=co, info=i_), **kw), uv, EY, edges)
    with monkeypatch.context() as mp:                                          # no node: a plain disc, named, and EY4 fails on it
        mp.setattr(EM.shutil, 'which', lambda *a: None)
        b0, n0, o0, i0 = EM.iris_maps(rec['eye'], uv, 128)
    R0 = look(b0, n0, o0, i0)
    assert i0['designer'].startswith('SKIPPED') and not R0['EY4_pass'] and R0['EY5_pass'], R0
    assert R0['EY5_glows'] == 1 and R0['EY5_glow_at'][1] > 0 and checks.EY5_GLOW[0] <= R0['EY5_glow'] <= checks.EY5_GLOW[1] and R0['EY5_pupil_step'] == 0 and R0['EY5_edge_alpha'] == 0, R0
    # the limbus: over the skin's polygon at nearly full cover, nearly black, thin, and reaching further in at the top (the brow's shadow)
    assert R0['EY5_limbus_alpha'] > 0.9 and R0['EY5_limbus_lum'] < 0.01 and R0['EY5_limbus_reach'][1] > 2 * R0['EY5_limbus_reach'][0] > 0, R0
    x, y, s, a = EM.grid(128); assert cr[(s > 0.3 * uv['rim']) & (s < 0.7 * uv['rim']) & (y < 0)][:, 3].max() < 0.004              # the lower window: clear
    if shutil.which('node') is None: pytest.skip('node not installed (iris designer)')
    b, n, o, i = EM.iris_maps(rec['eye'], uv, 128)
    R = look(b, n, o, i, rec['eye'], body_px=128)
    assert R['EY4_pass'] and R['EY5_pass'] and i['shine']['reflect'] > 0.5, R
    assert not look(b, n, o, i, rec['eye'], body_px=256)['EY4_pass']           # an iris map half the body map's size
    assert o[..., 2].max() > 0.2                                               # the argentea is metal in the map (a mirror, not paint)
    from creature_maker.eye_look import outline; own = outline.share(a, i['hole']); pup = s < 0.9 * uv['pupil'] * own      # (no pupil is a circle: 28 Dec)
    # one wet surface: the same smooth roughness over pupil and iris; the pupil a dielectric, flat in the normal map, dark, with the lens's glow
    assert np.ptp(o[..., 1]) < 1e-9 and o[0, 0, 1] == EM.WET_ROUGH and o[pup][:, 2].max() == 0 and np.allclose(n[pup], (0.5, 0.5, 1.0))
    lum = b @ np.array([0.2126, 0.7152, 0.0722]); assert lum[pup].max() < 0.02 and R['EY5_lens_glow'] >= checks.EY5_LENS_MIN and R['EY5_lens_step'] <= checks.EY5_LENS_STEP_MAX, R
    th = np.radians(EM.GLOW_AT[1]); away = -(x * np.cos(th) + y * np.sin(th)) / uv['pupil']
    assert lum[pup & (away > 0.4)].mean() > 1.5 * lum[pup & (away < -0.4)].mean()                     # the glow lies on the side away from the light
    # the pupil's edge is round at the record's radius: the designer's own (asked 5 % smaller) wobbles by seed inside it
    assert R['EY4_pupil_round'] <= checks.EY4_PUPIL_ROUND_MAX and abs(i['pupil_out'] / uv['pupil'] - 1) < 0.03 and i['pupil_out'] < uv['pupil_ring'] * np.cos(np.pi / 8), (R, i['pupil_out'], uv)
    cover, _ = EM.designer(128, dict(rec['eye']['look'], silver=0.42), dict(shape='round', slit=1, pupil=float(uv['pupil'] / uv['iris_edge'])), span=1.0 / uv['iris_edge'])
    rr = [s[(cover[3] > 0.5) & (np.abs(a - q) < 0.1)].max() for q in np.linspace(-3, 3, 13)]; assert np.ptp(rr) / np.mean(rr) > 2 * checks.EY4_PUPIL_ROUND_MAX, rr      # the designer's own edge
    # the relief has no cliff at the pupil's edge (a bright line round the pupil)
    edge = (s > uv['pupil'] * own - 3 / 128) & (s < uv['pupil'] * own + 3 / 128); mid = (s > uv['pupil'] * own * 1.2) & (s < uv['iris_edge'] * 0.9)
    assert np.abs(n[edge][:, :2] - 0.5).max() <= np.abs(n[mid][:, :2] - 0.5).max() + 1e-9
    if not isinstance((json.load(open(REC))['record'].get('paint') or {}).get('eye', {}).get('look'), dict):
        assert 'paint.eye.look' in rec['defaults_used']
    # colour comes from the record: no colour gain it did not ask for (the designer's full gain turns a khaki iris lemon), and eye
    # paint that is the record generators' template, with no photos of this fish named, is flagged and used as it stands
    D = json.load(open(REC)); D['record'].setdefault('paint', {})['eye'] = dict(EYE_PAINT_TEMPLATE, ball='#2a3020', _about=dict(src='Blueprints eye_colours.json'))
    p = str(tmp_path / 'khaki.json'); json.dump(D, open(p, 'w')); rk = adapt(p)
    assert rk['eye']['look']['stylise'] == 0 and 'paint.eye.look.stylise' in rk['defaults_used']
    assert rk['eye']['paint_source'].startswith('UNMEASURED') and 'paint.eye' in rk['defaults_used'] and rk['eye']['look']['iris'] == EYE_PAINT_TEMPLATE['iris']
    bk, nk, ok_, ik = EM.iris_maps(rk['eye'], uv, 128); Rk = look(bk, nk, ok_, ik, rk['eye'])
    assert Rk['EY4_pass'] and Rk['EY4_sat_gain'] <= checks.EY4_SAT_GAIN_MAX and Rk['EY4_hue_off_deg'] <= checks.EY4_HUE_MAX, Rk
    bl, nl, ol, il = EM.iris_maps(dict(rk['eye'], look=dict(rk['eye']['look'], stylise=1.0)), uv, 128); Rl = look(bl, nl, ol, il, rk['eye'])
    assert not Rl['EY4_pass'] and Rl['EY4_sat_gain'] > checks.EY4_SAT_GAIN_MAX, Rl                 # 0.7.0 round 1's lemon
    assert look(bl, nl, ol, il, dict(rk['eye'], look=dict(rk['eye']['look'], stylise=1.0)))['EY4_pass']     # a record that asks for the gain gets it
    D['record']['paint']['eye']['_about']['photos'] = ['inat 1 CC BY a photographer']; json.dump(D, open(p, 'w'))
    assert adapt(p)['eye']['paint_source'] == 'record' and 'paint.eye' not in adapt(p)['defaults_used']
    D['record']['paint']['eye'] = dict(iris='#4a3038', pupil='#06080c'); json.dump(D, open(p, 'w'))
    assert adapt(p)['eye']['paint_source'] == 'record'
    D = json.load(open(REC)); D['record'].setdefault('paint', {}).setdefault('eye', {})['look'] = dict(iris='#2050c0', iris2='#6080e0', stylise=0)
    p = str(tmp_path / 'blue.json'); json.dump(D, open(p, 'w')); rb = adapt(p)
    assert 'paint.eye.look' not in rb['defaults_used']
    bb = EM.iris_maps(rb['eye'], uv, 128)[0]; x, y, s, a = EM.grid(128); mid = (s > uv['pupil'] * 1.15) & (s < uv['iris_edge'] * 0.9)
    assert bb[mid][:, 2].mean() > 2 * bb[mid][:, 0].mean() and b[mid][:, 2].mean() < b[mid][:, 0].mean()      # blue where the record says so
    # the build writes the maps and the checks read them from the build folder
    out = str(tmp_path / 'b'); build(REC, out, res=64, dense_form=False, log=lambda *a: None)
    Rk = check(out, REC, sweep=False)
    assert Rk['EY3_pass'] and Rk['EY4_pass'] and Rk['EY5_pass'] and Rk['EY6_pass'], {k: Rk[k] for k in Rk if k.startswith('EY')}
    assert all(os.path.exists(os.path.join(out, f)) for f in ('eye_base.png', 'eye_normal.png', 'eye_orm.png', 'cornea_base.png', 'cornea_orm.png', 'cornea_normal.png', 'eye_look.json'))


# ---- head 0.7.0: plates, lips, nostrils and the tail root as cage geometry (cage/plates.py, cage/small.py, mouth.lip_rows, form tail close)
_PLAIN = {}


def _plain(tmp_path):
    """the proof record's cage, built once for the tests that only read it."""
    if 'c' not in _PLAIN: _PLAIN['c'] = _cage(json.load(open(REC)), tmp_path, 'plain_shared')
    return _PLAIN['c']


def _thin_lipped(tmp_path):
    """the proof record with lips too low for rows of their own (under mouth.LIP_ROW_MIN), built once: a mouth of plain loops. (The proof record's
    own lips lay no rows until 25 Dec 2026 for want of room at the corner, LIP_SPACE; spaced evenly round it they do.)"""
    if 'thin' not in _PLAIN:
        raw = json.load(open(REC)); raw['record']['lips'] = dict(thick=dict(up=[0.3, 0.2], lo=[0.3, 0.2])); _PLAIN['thin'] = _cage(raw, tmp_path, 'thin_lipped')
    return _PLAIN['thin']


def test_plate_margins_lie_on_rows_of_the_cage(tmp_path, monkeypatch):
    """bone plates are geometry (PL1): the gill cover's free margin has a bevel row beside it on the plate's step (a lens that
    leaves the margin and comes back to it), on both sides, shaded smooth (one skin: GC1). What stands round the eye is no
    plate of the cage's (EY7: the form's own soft tissue, test_the_eye_surround_is_the_forms_own_soft_tissue). Planted: the
    bevel row laid on the margin itself (the 0.6.x cage: the cover's edge one soft swell, the head a smooth hull without the
    normal map), no rows on the gill cover."""
    from creature_maker.checks import plate_rows_check
    from creature_maker.cage import plates
    C, V, rec, form, B = _plain(tmp_path); R = plate_rows_check(C, V, form)
    assert R['PL1_pass'] and R['PL1_bevel_share_min'] >= 0.7, R
    assert sorted((p['name'], p['side']) for p in C['plate_rows']) == [('gill cover', -1), ('gill cover', 1), ('maxilla', -1), ('maxilla', 1)]      # (the maxilla's edge over the lip, which has rows)
    sharp = set(frozenset(e) for e in C['sharp']); covers = [p for p in C['plate_rows'] if p['name'] == 'gill cover']      # (the maxilla's margin is the lip's own fold: test_lips_are_a_fold_on_the_mouth_loops)
    for p in covers:
        b, m = p['bevel'], p['margin']; assert b[0] == m[0] and b[-1] == m[-1] and len(b) == len(m) and not set(b[1:-1]) & set(m)
        # over its slit the cover's edge is a round of its own skin (plates.round_edge, critic loop round 1): no sharp row on it
        assert len(p['crest']) == len(m) and not any(frozenset(e) in sharp for r in (b, p['crest'], m) for e in zip(r[:-1], r[1:]))
    from creature_maker.checks import head_join_check
    allrows = [[int(a), int(c)] for p in covers for r in (p['bevel'], p['margin']) for a, c in zip(r[:-1], r[1:])]
    assert head_join_check(C, V, form, rec)['GJ1_faults'] == [] and head_join_check(dict(C, sharp=C['sharp'] + allrows), V, form, rec)['GJ1_faults']
    assert not plate_rows_check(dict(C, plate_rows=[p for p in C['plate_rows'] if p['name'] != 'gill cover']), V, form)['PL1_pass']
    monkeypatch.setattr(plates, 'BEVEL_REACH', 0.05)
    C2, V2, _, form2, _ = _cage(json.load(open(REC)), tmp_path, 'bevel_on_margin'); R2 = plate_rows_check(C2, V2, form2)
    assert not R2['PL1_pass'] and any('bevel row' in f for f in R2['PL1_faults']), R2


def test_preopercle_limb_is_carried_by_a_bent_ring(tmp_path, monkeypatch):
    """the preopercle's upright limb lies on one template ring bent onto it, with a bevel row in front on the plate's step: the foot
    and the top of the one skin's step over the bone's edge (critic loop round 4: no gap row, nothing sunk or sharp, GC1). A limb
    close behind a large eye is carried by the rear side of the eye patch's frame: the margin its whole height, the bevel row only
    where the band in front is whole. Planted: a limb further from every ring than a ring can be bent is left to the bake, not forced."""
    from creature_maker.checks import plate_rows_check
    from creature_maker.cage import plates

    def shifted(dx, name):
        raw = json.load(open(REC)); G = raw['record']['skeleton']['gills']; G['preopercle'] = [[p[0] + dx, p[1]] for p in G['preopercle']]
        return _cage(raw, tmp_path, name)
    C, V, rec, form, B = shifted(11.8, 'preop_on_a_ring'); rows = [r for r in C['plate_rows'] if r['name'] == 'preopercle']
    assert B.plates.preop is not None and len(rows) == 2 and plate_rows_check(C, V, form)['PL1_pass']
    limb = plates.upright(form.preop); o = np.argsort(limb[:, 1])
    for r in rows:
        m = np.array(r['margin'][1:-1]); off = V[m, 0] - np.interp(V[m, 1], limb[o, 1], limb[o, 0])
        assert np.abs(off).max() < 0.004, off                                              # the ring lies on the limb (a ring spacing is 1.8 % SL)
        assert len(r['bevel']) == len(r['margin']) and r['gap'] is None
        assert V[r['bevel'][1:-1], 0].mean() < V[m, 0].mean()                                    # the plate in front
        rv = set(r['bevel']) | set(r['margin']) | set(r['shoulder'] or [])
        assert not rv & set(C['sink']) and not any(a in rv and b in rv for a, b in C['sharp'])     # one skin: nothing sunk, nothing sharp
    # a raised limb (PL4, head round 5): the ring in front of the margin stands on the level limb (form.PREOP_LIMB).
    # Planted: the limb run out into the cheek (the round-4 wedge: its margin a cut)
    from creature_maker.checks import limb_check, grad
    L = limb_check(C, V, form); assert L['PL4_pass'] and L['PL4_limbs'] == 2, L
    q = np.array(next(r for r in rows if r.get('shoulder'))['shoulder'], int); V2 = V.copy(); V2[q] = V[q] - form.sd_body(V[q])[:, None] * grad(form.sd_body, V[q])
    assert not limb_check(C, V2, form)['PL4_pass']
    C, V, rec, form, B = shifted(6.4, 'preop_on_the_eye_frame'); rows = [r for r in C['plate_rows'] if r['name'] == 'preopercle']
    assert B.plates.preop is not None and B.plates.preop['i'] == max(b[1] for b in B.blk) and len(rows) == 2 and plate_rows_check(C, V, form)['PL1_pass']
    for r in rows: assert r['gap'] is None and len(r['margin']) >= len(r['bevel'])
    monkeypatch.setattr(plates, 'BEND_MAX', 0.05)
    C, V, rec, form, B = shifted(11.8, 'preop_too_far')
    assert B.plates.preop is None and not any(r['name'] == 'preopercle' for r in C['plate_rows']) and plate_rows_check(C, V, form)['PL1_pass']


def test_preopercle_margin_turns_the_corner_onto_its_lower_limb(tmp_path):
    """the preopercle is an L-shaped plate (head round 6): its margin runs down the upright limb on a bent ring, turns the corner and
    runs forward along the lower limb on one column bent onto it (plates.plan_lower: a ring runs round the section, the lower limb
    along the body), with the bevel row on the plate (in front of the upright, above the lower limb) and the gap row behind and
    below, round the corner. PL5: the margin rows cover both limbs of the record's outline. Planted: the margin rows down the
    upright limb alone (head round 5: the lower limb in the bake only, a slit). A limb that slopes across more columns than the
    cage can bend toward it is left to the bake, with the reason written."""
    import copy
    from creature_maker.checks import plate_rows_check, preop_limbs_check, PL5_TOL
    from creature_maker.cage import plates

    def preop(pts, name):
        raw = json.load(open(REC)); raw['record']['skeleton']['gills']['preopercle'] = [[p[0] + 11.8, p[1]] for p in pts]
        return _cage(raw, tmp_path, name)
    C, V, rec, form, B = preop([[67.5, 33], [73.5, 9], [75, -15], [72, -24], [63, -27], [50, -29]], 'preop_L')
    lo = B.plates.preop['lower']; rows = [r for r in C['plate_rows'] if r['name'] == 'preopercle']
    assert lo is not None and B.plates.lower_note == 'margin along both limbs' and len(rows) == 2, B.plates.lower_note
    limb = plates.lower(form.preop); o = np.argsort(limb[:, 0])
    for r in rows:
        assert r['lower'] == len(lo['rings']) + 1 and len(r['bevel']) == len(r['margin']) and r['gap'] is None
        m = np.array(r['margin'][-r['lower'] + 1:], int)                 # the lower limb's margin vertices past the corner
        assert np.abs(V[m, 1] - np.interp(V[m, 0], limb[o, 0], limb[o, 1])).max() < 0.004
        k = len(r['margin']) - r['lower'] + 1                            # the plate above the lower limb
        assert (V[np.array(r['bevel'][k:-1]), 1] > V[m[:-1], 1]).all()
    assert plate_rows_check(C, V, form)['PL1_pass']
    R = preop_limbs_check(C, V, form); assert R['PL5_pass'] and min(R['PL5_cover'].values()) >= 0.8 and 'lower+1' in R['PL5_cover'], R
    u = np.asarray(plates.upright(form.preop), float); c = copy.deepcopy(C)
    for r in c['plate_rows']:
        if r['name'] == 'preopercle': r['margin'] = [v for v in r['margin'] if np.min(np.linalg.norm(u - V[v, :2], axis=1)) <= 2 * PL5_TOL]
    R2 = preop_limbs_check(c, V, form); assert not R2['PL5_pass'] and R2['PL5_cover']['upright+1'] >= 0.8 > R2['PL5_cover']['lower+1'], R2
    # a lower limb that runs down across the flank: the cage's columns cannot make room for it, the limb stays the bake's
    C, V, rec, form, B = preop([[67.5, 33], [73.5, 9], [75, -15], [67.5, -36], [52.5, -48]], 'preop_steep')
    assert B.plates.preop is not None and B.plates.preop['lower'] is None and 'crowd' in B.plates.lower_note
    assert not preop_limbs_check(C, V, form)['PL5_pass'] and plate_rows_check(C, V, form)['PL1_pass']


def test_a_gap_keeps_clear_of_what_lies_under_it(tmp_path):
    """a row sunk under the skin (a plate's gap, a nostril's floor) goes at most half-way to the first surface under it, a row
    left with no gap worth the name is not laid. Nothing round an eye is sunk (EY7: a gap sunk there went through the orbit's
    lining beside a high-set eye, sand diver, 94 crossing faces, and kept the eye patch out of the bake). A gap row moves with
    its margin when the gill cover flares. Planted: a lining 0.1 % SL under a gap; a row whose gap has no room."""
    from types import SimpleNamespace as NS
    from creature_maker.cage import finish, plates
    from creature_maker import pose
    V = np.array([[0, 0, 0], [1, 0, 0], [1, 1, 0], [0, 1, 0], [0, 0, -0.001], [1, 0, -0.001], [1, 1, -0.001], [0, 1, -0.001], [0.5, 0.5, 0.0]], float)
    faces = [[0, 1, 8], [1, 2, 8], [2, 3, 8], [3, 0, 8], [4, 5, 6, 7]]; down = np.array([0.0, 0.0, -1.0])
    assert np.allclose(finish.room_under(V, {8: down}, faces, [8]), [0.001]) and np.isinf(finish.room_under(V, {8: -down}, faces, [8])[0])
    assert finish.SINK_SHARE * 0.001 < plates.GAP_MIN                                   # that lining leaves no room for a gap
    row = lambda bevel: dict(name='a plate', side=1, bevel=bevel, margin=[0, 1, 2, 3], gap=[8, 8, 8, 8])
    for bevel, left in (([4, 5, 6, 7], 1), (None, 0)):
        B = NS(plates=NS(rows=[row(bevel)]), sink={8: finish.SINK_SHARE * 0.001}, sharp=[(0, 1), (1, 2), (0, 8), (8, 8), (4, 5)])
        plates.settle(B, dict(B.sink)); assert len(B.plates.rows) == left and not B.sink and (8, 8) not in B.sharp and (4, 5) in B.sharp
        assert ((0, 1) in B.sharp) == bool(left) and (not left or B.plates.rows[0]['gap'] is None)       # with a bevel the margin stays a line
    B = NS(plates=NS(rows=[row(None)]), sink={8: plates.GAP_D}, sharp=[(0, 1)]); plates.settle(B, dict(B.sink)); assert len(B.plates.rows) == 1 and B.sink
    C, V, rec, form, B = _plain(tmp_path)
    assert not set(C['sink']) & set(int(v) for rg in B.eye['rings'] for r in rg for v in r)
    w = pose.cover_weights(C, V, rec)
    for r in C['plate_rows']:
        if r.get('gap') and len(r['gap']) == len(r['margin']): assert np.allclose(w[r['gap']], w[r['margin']])


def test_the_eye_surround_is_the_forms_own_soft_tissue(tmp_path, monkeypatch):
    """what stands round the eye is soft tissue, and it is the form's (EY7): a low roll of skin on the orbit's margin (the
    record's orbit radius; old Eyes v9-v12 EYE_ORBIT, the collar round the globe), part of the loft, so the bake carries it.
    The eye patch's loops lie on it (the loop next to the rim on its crest), none of them sunk or shaded sharp, and no plate row
    is laid round the eye. The roll is nothing at the rim (the rim stays on the eye's plane) and stands well under the cornea.
    Planted: 0.7.0's first head round (the ring a plate of the cage's own: a sunk gap, sharp loops: "a faceted bezel ring" in a
    patch kept out of the bake), the old collar's height (the eye in a crater), no tissue, a flat ring with walls (a washer),
    a lip at the rim."""
    from creature_maker import checks, form as fm
    from creature_maker.cage.eye import shells
    C, V, rec, form, B = _plain(tmp_path)
    C = dict(C, eyes=[dict(e, c=e['c'].tolist(), n=e['n'].tolist()) for e in shells(B, V)], openings=dict(C['openings'], eye_rings=B.eye['rings']))
    R = checks.eye_surround_checks(C, V, form)
    assert R['EY7_pass'] and R['EY7_sunk_vertices'] == 0 and R['EY7_sharp_edges'] == 0 and R['EY7_roll_rim_R'] <= checks.EY7_RIM_MAX, R
    assert checks.EY7_ROLL[0] <= R['EY7_roll_R'] <= fm.ORBIT_TISSUE + 1e-3 and R['EY7_roll_x_cornea'] <= checks.EY7_PROUD, R
    assert not any('orbit' in p['name'] for p in C['plate_rows'])
    O = form._orb; m = form.orbit_margin(); er = form.er
    assert np.allclose(form.orbit_roll(np.array([0.9, 1.0, m, 2 * m - 1, 2 * m])), [0, 0, 1, 0, 0], atol=1e-9)
    def roll_at(P):
        z1 = np.abs(form.z_on(P[:, 0], P[:, 1])); keep = O['roll']
        try: O['roll'] = 0.0; return (z1 - np.abs(form.z_on(P[:, 0], P[:, 1]))) / er
        finally: O['roll'] = keep
    for rg, ft in zip(C['openings']['eye_rings'], B.eye['tissue_fit']):          # where a spoke has room, the loop next to the rim lies on the roll's crest and the one behind it down its far side
        # (room: the patch border leaves the spoke's two loops their place, cage/eye.ORBIT_FIT. Read as the 3D chord to the loop behind the
        # crest, a spoke squeezed by the patch border where the skin turns across the body under the head's crown counted as room: that
        # loop stood half-way up the roll's far side)
        rim, l3, l2 = V[rg[4]], V[rg[3]], V[rg[2]]; room = np.array(ft) >= 0.999
        top = np.max([roll_at(rim + t * (l2 - rim)) for t in np.linspace(0, 1, 33)], axis=0); room &= top > 0.2 * fm.ORBIT_TISSUE      # (under the eye the roll keeps a quarter of its height, form.UNDER_EYE)
        assert room.sum() >= 4 and (roll_at(l3)[room] >= 0.8 * top[room]).all() and (roll_at(l2)[room] <= 0.5 * top[room]).all(), (room.sum(), roll_at(l3)[room], roll_at(l2)[room], top[room])
    monkeypatch.setattr(fm, 'ORBIT_TISSUE', 0.0); F0 = fm.Form(rec)                # the rim and the aim are the swelling's, with the roll or without
    assert F0.ORBIT['rim_off_plane_R'] == form.ORBIT['rim_off_plane_R'] and F0.ORBIT['aim_up_deg'] == form.ORBIT['aim_up_deg']
    monkeypatch.undo()
    # the roll is no taller than the loft carries it (form.roll_room): the skin is met once along a ray from a section's centre.
    # Asked for eight times the tissue, the form builds the room and the loft is whole (FM1); built as asked, the skin turns
    # back on a ray and the loft jumps there. And the crest keeps ORBIT_NEAR off the eye's middle whatever orbit the record gives
    assert R['EY7_roll_room_R'] > fm.ORBIT_TISSUE and abs(O['roll'] - fm.ORBIT_TISSUE * er) < 1e-12 and form.ORBIT['roll_R'] == fm.ORBIT_TISSUE, (R, form.ORBIT)
    monkeypatch.setattr(fm, 'ORBIT_TISSUE', 0.4); F1 = fm.Form(rec); room = F1.roll_room()
    assert abs(F1._orb['roll'] - room) < 1e-12 and 0 < room < 0.4 * F1.er and checks._orbit_crease(F1) <= checks.FM1_CREASE_MAX, (room / F1.er, F1.ORBIT)
    F1._orb['roll'] = 0.4 * F1.er; assert checks._orbit_crease(F1) > checks.FM1_CREASE_MAX
    monkeypatch.undo()
    F2 = fm.Form(dict(rec, eye=dict(rec['eye'], orbit=1.02 * er))); assert F2.orbit_margin() == fm.ORBIT_NEAR and F2.er == er
    assert checks.eye_surround_checks(C, V, F2)['EY7_roll_slope'] <= checks.EY7_SLOPE_MAX
    PL = checks.planted_surround(C, V, form)
    assert len(PL) >= 7 and all(PL.values()), {k: v for k, v in PL.items() if not v}


def test_tail_wedge_and_cover_step_fit_the_fish(tmp_path):
    """two measures given in SL are held to the fish's own width: the peduncle's close is no steeper than TAIL_SLOPE and steps its
    area by no more than TAIL_STEP of its section per slice, from further forward on a wide stalk (9 % SL each side closed over 3.4 %
    SL was a chisel with a 72 deg shoulder: pufferfish, 20 folds; critique r0 fault 2), and the gill
    cover's default step is at most COVER_STEP_HW of the head's half-width at the cover (0.6 % SL on a needlefish's 2.9 % stood
    6 % outside the traced outlines once the cage carried it: SIL2). A record that gives the step keeps it."""
    from creature_maker.form import Form, TAIL_RUN_MIN, TAIL_TIP, TAIL_SLOPE, HW_MIN
    from creature_maker.record import adapt, COVER_STEP_HW
    raw = json.load(open(REC)); O = raw['record']['outline']; end = O['end']

    def rec_of(name, r):
        p = tmp_path / (name + '.json'); p.write_text(json.dumps(r)); return adapt(str(p), None)
    base = rec_of('base', raw); hw = np.array(base['outline']['hw']); hw_c = float(np.interp(np.mean([q[0] for q in base['cover']['rear']]), hw[:, 0], hw[:, 1]))
    bare = json.loads(json.dumps(raw)); given_step = bare['record']['skeleton']['gills'].pop('step')
    assert abs(rec_of('bare', bare)['cover']['step'] - min(0.006, COVER_STEP_HW * hw_c)) < 1e-9
    thin = json.loads(json.dumps(bare)); thin['record']['outline']['hw'] = [[a, b * 0.03 / hw_c] for a, b in O['hw']]
    assert abs(rec_of('thin', thin)['cover']['step'] - COVER_STEP_HW * 0.03) < 1e-6
    given = json.loads(json.dumps(thin)); given['record']['skeleton']['gills']['step'] = given_step
    assert abs(rec_of('given', given)['cover']['step'] - given_step / end) < 1e-9 and given_step / end > COVER_STEP_HW * 0.03
    fat = json.loads(json.dumps(raw)); fat['record']['outline']['hw'] = [[a, max(b, 0.09 * end) if a > 0.9 * end else b] for a, b in O['hw']]
    form = Form(rec_of('fat', fat)); f0 = Form(base)
    assert form.tail_run > f0.tail_run >= TAIL_RUN_MIN - 1e-9, (form.tail_run, f0.tail_run)      # a wide stalk starts closing further forward
    x = np.linspace(form.XEND - TAIL_TIP - TAIL_RUN_MIN, form.XEND - TAIL_TIP, 60); slope = float((-np.diff(form.HW(x)) / np.diff(x)).max())
    assert slope < float(np.tan(np.radians(58))), slope                # under the fold limit (60 deg)
    assert float(form.HW(form.XEND - TAIL_TIP)) <= HW_MIN + 1e-9


def test_upright_limb_ends_where_the_margin_turns_forward_or_up():
    """the limb a ring can follow is the margin's upright part: it ends at the corner where the margin runs more forward than down
    (an L), or turns up again (a hook at its lower end: the grouper's preopercle, whose whole curve no ring could reach)."""
    from creature_maker.cage.plates import upright
    L = [[0.25, 0.10], [0.25, 0.05], [0.25, 0.0], [0.24, -0.04], [0.20, -0.05], [0.15, -0.055]]
    assert upright(L).tolist() == L[:4] and upright(L[::-1]).tolist() == L[:4]
    assert upright([[0.25, 0.10], [0.25, 0.0], [0.26, -0.05], [0.27, -0.03]]).tolist() == [[0.25, 0.10], [0.25, 0.0], [0.26, -0.05]]


def test_lips_are_a_fold_on_the_mouth_loops(tmp_path):
    """lips are geometry where the cage can carry them (LP1): the first loop round the mouth is each lip's crest, the second the
    fold behind it (sharp, under the line from the crest to the row behind), and where a plate lies behind the fold (maxilla) the
    third stands on its bevel. The form's lips never stand outside the traced outline (they are cut in behind the crest). A
    mouth whose lip loop leaves the mouth line by more than LIP_SAG lip heights lays plain loops: reported, not failed.
    Planted: the fold flattened (lips a painted band)."""
    from creature_maker.checks import lip_rows_check, plate_rows_check
    from creature_maker.cage.mouth import LIP_SAG, LIP_SPACE
    from creature_maker.form import LIP_CREST
    raw = json.load(open(REC)); R = raw['record']; R['mouth']['seam'] = [[0.0, 0.0], [9.0, -1.0], [18.0, -2.5]]; R['lips'] = dict(thick=dict(up=[4.5, 3.2], lo=[4.5, 3.2]))
    C, V, rec, form, B = _cage(raw, tmp_path, 'lips'); M = B.mouth; L = lip_rows_check(C, V, form)
    assert M.lip_rows and M.lip_sag <= LIP_SAG and M.lip_space >= LIP_SPACE and L['LP1_pass'] and L['MO2_pass'] and L['LP1_fold_sharp'], L
    MR = C['openings']['mouth_rows']; NT = len(MR[0]); jr = C['openings']['jr']; cols = [j for j in range(2, NT - 1) if abs(j - jr) > 1 and abs(j - (NT - jr)) > 1 and j != NT // 2]
    at = lambda k: form.lip_at(V[[MR[k][j] for j in cols]] * np.array([1.0, 1.0, 0.0]) + np.abs(V[[MR[k][j] for j in cols]]) * np.array([0.0, 0.0, 1.0]))      # lip_at reads the left flank
    d1, H1, _ = at(1); d2, H2, _ = at(2)
    assert abs(np.median(d1 / H1) - LIP_CREST) < 0.15 and abs(np.median(d2 / H2) - 1.0) < 0.2, (np.median(d1 / H1), np.median(d2 / H2))
    skin = sorted(set(v for f, t in zip(C['faces'], C['ftag']) if t in ('mouth', 'body') for v in f))
    assert form.lips(V[skin]).max() <= 1e-9                                               # flush: nothing added outside the outline
    assert 'maxilla' in plate_rows_check(C, V, form)['PL1_rows']
    V2 = V.copy(); V2[MR[2]] = 0.5 * (V[MR[1]] + V[MR[3]]); assert not lip_rows_check(C, V2, form)['LP1_pass']
    assert _plain(tmp_path)[4].mouth.lip_rows                                              # the proof record's lips too, as they are traced
    C0, V0, rec0, form0, B0 = _thin_lipped(tmp_path); L0 = lip_rows_check(C0, V0, form0)
    assert not B0.mouth.lip_rows and L0['LP1_pass'] and L0['LP1_lip_rows'] is False


def test_snout_chart_turns_a_hooked_mouth_line(tmp_path):
    """the snout chart's angle is the loft's theta, turned for a hooked mouth line so that its angle runs one way from the tip to
    the corner. A steep line in a deep head is a hook there (its theta runs back as the head deepens under it): unturned, the
    loops blended from the lip loop to the head ring crossed it and the first loop lay across the slit (damsel: the torn mouth
    corner, MO2). A line the loops clear is charted as it lies (a line that only wavers keeps its loops: porcupinefish); the turn
    is undone exactly on the way back to the skin. Planted: a first loop point across the mouth line."""
    from creature_maker.cage.mouth import SnoutChart, loops_cross, SEAM_CROSS
    from creature_maker.checks import lip_rows_check
    C, V, rec, form, B = _plain(tmp_path); S0 = B.mouth.snout; ml = np.array(rec['mouth']['line'])
    assert S0.seam_turn == 0.0 and S0._wx is None and not S0.turned
    S = SnoutChart(form, B.chart, S0.y_m0); S.set_seam(np.array([[ml[0, 0], ml[0, 1]], [0.012, ml[0, 1] - 0.045], [0.06, ml[0, 1] - 0.05]]))
    assert S.seam_turn > 0.1 and S._wx is None, S.seam_turn                                       # a hook, charted as it lies until the loops cross it
    S.turn(); assert S.turned
    a = S._turn(S._wx, S._wt); assert np.all(np.diff(a) * np.sign(a[-1] - a[0]) >= -1e-9)          # charted, the line runs one way
    assert np.allclose(S._turn(S._wx, a, inv=True), S._wt, atol=1e-9)
    xs = np.array([0.01, 0.03, 0.05, 0.02]); th = np.array([0.6, 1.5, 2.6, 4.4]); _, x2, th2 = S.az_inv(S.az(xs, th))
    assert np.allclose(x2, xs, atol=1e-6) and np.allclose(th2, th, atol=1e-6), (x2, th2)
    S.turn(False); assert not S.turned and S._wx is None
    # the loops cross a lip's line when they reach SEAM_CROSS into that lip: four columns each side of a corner (column 2 of 0 .. 4)
    lip = np.array([[0.0, 0.0], [0.01, 0.0], [0.02, 0.0], [0.01, 0.0], [0.0, 0.0]]); out = np.array([[0.0, 0.02], [0.012, 0.02], [0.035, 0.0], [0.012, -0.02], [0.0, -0.02]])
    rows = lambda mid: [np.r_[lip, lip[-2:0:-1]], np.r_[mid, mid[-2:0:-1]], np.r_[out, out[-2:0:-1]]]
    mid = 0.5 * (lip + out); assert not loops_cross(rows(mid), 2, 8)
    graze = mid.copy(); graze[1] = [0.015, -0.3 * SEAM_CROSS]; assert not loops_cross(rows(graze), 2, 8)      # the two lips' chords graze
    hook = mid.copy(); hook[1] = [0.015, -3 * SEAM_CROSS]; assert loops_cross(rows(hook), 2, 8)              # an upper loop point in the lower lip
    L = lip_rows_check(C, V, form); assert L['MO2_pass'] and L['MO2_over_pctSL'] < 0.05, L
    MR = C['openings']['mouth_rows']; v = MR[1][max(C['openings']['jr'] // 2, 1)]; ml = np.array(form.ml, float)
    assert ml[0, 0] + 0.002 < V[v, 0] < ml[-1, 0]
    V2 = V.copy(); V2[v, 1] = float(np.interp(V[v, 0], ml[:, 0], ml[:, 1])) - 0.004; assert not lip_rows_check(C, V2, form)['MO2_pass']


def test_tail_root_closes_onto_the_fin(tmp_path):
    """the body's end closes onto the caudal fin's plane (TL1): over form.tail_run the peduncle's half-width comes in to the least a
    section can have and the last ring is a trailing edge on the fin's plane, its two flanks welded (template.build_tail_edge: no
    pole cap, whose fan faced straight back at its ends), a designed crease. TJ1: the section's area falls smoothly over the last
    6 % SL, no face looks straight back, and the caudal's root row lies 3 % SL inside the skin. Planted: the end left at four times
    that width (an open cup round the fin), the peduncle carried full to its last ring (a boxy stub), the edge pulled forward (a flat
    rear face), the fin glued on at the end."""
    from creature_maker.checks import tail_close_check, tail_join_check, folds, TL1_MAX, _tail_edge
    from creature_maker.form import TAIL_RUN_MIN, TAIL_TIP
    C, V, rec, form, B = _plain(tmp_path); T = tail_close_check(C, V)
    assert T['TL1_pass'] and T['TL1_trailing_edge'] and float(form.HW(form.XEND - TAIL_TIP)) <= TL1_MAX, T
    assert form.tail_run >= TAIL_RUN_MIN - 1e-9 and 'cap' not in C['ftag']
    x = np.linspace(form.XEND - TAIL_TIP - form.tail_run, form.XEND - TAIL_TIP, 12); assert np.all(np.diff(form.HW(x)) <= 1e-12)
    assert float(form.HW(form.XEND - TAIL_TIP - form.tail_run - 0.005)) > 3 * float(form.HW(form.XEND - TAIL_TIP))      # in front of the run the traced width stands
    J = tail_join_check(C, V, form); assert J['TJ1_pass'], J
    e = np.array(_tail_edge(C)[0], int); V2 = V.copy(); V2[e, 2] = 0.012
    assert np.ptp(V[e, 1]) < 0.3 * 2 * float(form.sec(np.array([form.XEND - TAIL_TIP - form.tail_run]))[1][0])      # from the side a tongue over the rays, not an upright edge
    assert not tail_close_check(C, V2)['TL1_pass']
    sb = sorted(set(v for f, t in zip(C['faces'], C['ftag']) if t == 'body' for v in f) - set(e.tolist()))
    V2 = V.copy(); V2[e, 0] = float(V[sb, 0].max()) + 1e-4; assert not tail_join_check(C, V2, form)['TJ1_pass']      # onto the ring in front: a flat face
    from creature_maker.fins import TAIL_ROOT_DEPTH
    xe = float(V[e, 0].mean()); yc = float(form.sec(np.array([xe - TAIL_ROOT_DEPTH]))[0][0])      # a caudal card's root row as fins.build_fins lays it
    card = lambda xr: dict(caudal=dict(V=[[xr, yc - 0.005, 0.0], [xr, yc + 0.005, 0.0], [xe + 0.08, yc, 0.0]]))
    assert tail_join_check(dict(C, fins=card(xe - TAIL_ROOT_DEPTH)), V, form)['TJ1_pass']
    assert not tail_join_check(dict(C, fins=card(xe - 0.002)), V, form)['TJ1_pass']       # the fin glued on at the skin's end


def test_nostrils_are_pits_in_the_cage(tmp_path):
    """the record's nostrils are pits of the cage's own (NO1): a round rim on the skin where the record puts it, a floor under
    the skin by the record's depth, both rings sharp, the same on both sides, with no crease or crossing but the designed ones.
    A nostril whose cell carries another feature's rows (here: on the lips) is left out and reported, not failed, and none is cut
    into a cell of the soft tissue roll round the eye.
    Planted: a pit filled (a flat dot), nostrils on one side only, a pit cut into the roll's cells."""
    from creature_maker.checks import nostril_check, folds
    from creature_maker.pose import self_intersections, triangles
    raw = json.load(open(REC)); raw['record'].update(nostrilA=dict(u=18.0, y=15.0, r=0.9, depth=0.7), nostrilP=dict(u=23.0, y=19.0, r=0.9, depth=0.5))
    C, V, rec, form, B = _cage(raw, tmp_path, 'nostrils'); R = nostril_check(C, V, form, rec)
    assert R['NO1_pass'] and R['NO1_laid'] == 4 and R['NO1_left_out'] == 0, R
    tissue = set(C['openings']['eye_tissue']); assert tissue and all(len(n['cell']) == 4 and not tissue & set(n['cell']) for n in C['nostrils']), C['nostrils']
    n = C['nostrils'][0]; c = dict(C, openings=dict(C['openings'], eye_tissue=sorted(tissue | {n['cell'][0]})))
    assert any('soft tissue' in f for f in nostril_check(c, V, form, rec)['NO1_faults'])
    for n in C['nostrils']:
        c = V[n['rim']].mean(0); assert np.hypot(c[0] - n['x'], c[1] - n['y']) < 1.5 * n['r'] and c[2] * n['side'] > 0
        nn = np.linalg.svd(V[n['rim']] - c)[2][2]            # the floor's depth under its own rim: the pit is a hole in the cage's cell (small.seat)
        assert abs(float(np.median(np.abs((V[n['floor']] - c) @ nn))) / n['depth'] - 1) < 0.3
    C0, V0 = _plain(tmp_path)[:2]
    assert folds(C, V)[0] == folds(C0, V0)[0]
    assert self_intersections(V, triangles(C['faces']))[0] == self_intersections(V0, triangles(C0['faces']))[0]
    raw['record']['nostrilA'] = dict(u=1.0, y=1.5, r=0.9, depth=0.7)
    C, V, rec, form, B = _cage(raw, tmp_path, 'nostril_on_the_lip'); R = nostril_check(C, V, form, rec)
    assert R['NO1_pass'] and R['NO1_laid'] == 2 and R['NO1_left_out'] == 2, R
    n = next(n for n in C['nostrils'] if n['laid']); V2 = V.copy(); V2[n['floor']] += n['depth'] * B.VN[n['floor']]
    assert not nostril_check(C, V2, form, rec)['NO1_pass']
    assert not nostril_check(dict(C, nostrils=[dict(m, laid=m['laid'] and m['side'] > 0) for m in C['nostrils']]), V, form, rec)['NO1_pass']


def test_the_gill_cover_is_one_skin_with_a_thin_free_edge(tmp_path):
    """critic loop round 4 (critiques r0-r2 fault 1 "the head is a separate shell", export r19 items 4-5, Fable 11 Dec: a faceted
    flap, a jagged preopercle hook, damsel shards, black crescents). The gill cover is bone under ONE skin: no row of the cover or
    the preopercle is sharp, sunk or a wall (GC1); its free edge is a thin fold of the skin (plates.FLAP_T) over the bone that
    thins to it (GC2: the bevel row stays on the bone where the form put it, the crest row stands on the fold, the margin low on
    its rear), with the flap's copy as the margin; the opening under it is a narrow shadowed slit from the side, below and behind
    (GC3). edge() keeps a buried margin's bevel row at its height and slides it to STEP_W from the margin (the step in the grey
    shots), nothing sharp or registered as a wall. Planted: round 3's preopercle (rows sharp, margin sunk into a
    gap), round 3's bullnose (crest and margin at the bone's height), the body's lip 0.6 % SL back and 0.3 % SL under (a hole)."""
    from types import SimpleNamespace as NS
    from creature_maker.cage import plates
    from creature_maker.checks import gill_skin_check, plate_rows_check, GC2_EDGE, GC3_DARK_MAX, grad
    from creature_maker.form import sstep
    flat = NS(sd_body=lambda P: np.asarray(P, float)[..., 2]); n = 8
    M = np.c_[np.linspace(0, 0.07, n), np.zeros(n), np.zeros(n)]; T = M[1:-1] + [0, -0.009, 0.004]
    B = NS(form=flat, plates=NS(rows=[dict(name='preopercle', side=1, bevel=[0] + list(range(n, 2 * n - 2)) + [n - 1], margin=list(range(n)), gap=None, lens=True)]))
    W0 = np.r_[M, T]; W = plates.edge(B, W0.copy()); E = plates.EDGE_END; k = np.arange(1, n - 1)
    w = 0.009 * (1 - sstep(np.minimum(k, n - 1 - k) / E) * (1 - plates.STEP_W / 0.009))
    assert np.allclose(W[:n], M) and np.allclose(W[n:, 2], 0.004) and np.allclose(-W[n:, 1], w) and np.allclose(-W[n + E - 1:2 * n - 2 - E + 1, 1], plates.STEP_W)
    assert B.walls == set()          # a buried margin: the skin's step, its height kept, slid to STEP_W (eased from its ends), baked as all the skin
    for name, raw in (('plain', json.load(open(REC))), ('trev_skin', json.load(open(TREV)))):
        C, V, rec, form, B = _cage(raw, tmp_path, name)
        R = gill_skin_check(C, V, form, rec); assert R['GC1_pass'] and R['GC2_pass'] and R['GC3_pass'], R
        assert all(GC2_EDGE[0] * 100 <= e <= GC2_EDGE[1] * 100 for e in R['GC2_edge_pctSL']) and max(R['GC3_dark_pctSL'].values()) <= GC3_DARK_MAX * 100
        assert plate_rows_check(C, V, form)['PL1_pass']
        for p in C['plate_rows']:
            if p['name'] != 'gill cover': continue
            flap = set(next(s_ for s_ in B.gill.slits if s_['side'] == p['side'])['A']); assert set(p['margin'][1:-1]) <= flap and p['lens']
            E = plates.EDGE_END; b, m, k = (np.array(p[q][E:-E], int) for q in ('bevel', 'margin', 'crest'))
            hb, hm, hk = form.sd_body(V[b]), form.sd_body(V[m]), form.sd_body(V[k])
            assert np.all(hk <= plates.FLAP_T * 1.01) and np.all(hm < hk) and np.all(hb > 2 * hk), (hb, hk, hm)      # the bone thins to a thin fold
            assert not (set(p['bevel'][1:-1]) & set(C['walls']))        # the bevel row stays on the bone (the form's own shading)
        pre = [p for p in C['plate_rows'] if p['name'] == 'preopercle']
        if pre:
            c = dict(C, sharp=C['sharp'] + [[int(a), int(b_)] for p in pre for a, b_ in zip(p['margin'][:-1], p['margin'][1:])]); assert not gill_skin_check(c, V, form, rec)['GC1_pass']
            m_ = [int(v) for v in pre[0]['margin'][1:-1]]; V2 = V.copy(); V2[m_] -= 0.0025 * B.VN[m_]
            assert not gill_skin_check(dict(C, sink=sorted(set(C['sink']) | set(m_))), V2, form, rec)['GC1_pass']
        V2 = V.copy(); V3 = V.copy()
        for p in C['plate_rows']:
            if not p.get('open'): continue
            k_, m_, b_ = (np.array(p[q][1:-1], int) for q in ('crest', 'margin', 'bevel')); hb = form.sd_body(V[b_])[:, None]
            for q_, f_ in ((k_, 0.79), (m_, 0.29)): V2[q_] = V[q_] + (f_ * hb - form.sd_body(V[q_])[:, None]) * grad(form.sd_body, V[q_])
            l_ = np.array([v for v in p['lip'] if v >= 0], int); V3[l_] = V[l_] + np.array([0.006, 0, 0]) - 0.003 * grad(form.sd_body, V[l_])
        assert not gill_skin_check(C, V2, form, rec)['GC2_pass'] and not gill_skin_check(C, V3, form, rec)['GC3_pass']


def test_nostril_rings_lie_on_their_cell(tmp_path):
    """a nostril's rim and floor are a hole in the cage's own cell: after the snap they lie on the bilinear patch of the cell's
    four corners where they were laid (floor: sunk from there), so no crease runs from the rim to a corner of a cell that the
    snap bends. Planted: a cell bent after the rings were laid (round 1, snapper's front nostril: "a torn slit tail")."""
    from creature_maker.cage import small
    from types import SimpleNamespace as NS
    raw = json.load(open(REC)); raw['record'].update(nostrilA=dict(u=18.0, y=15.0, r=0.9, depth=0.7), nostrilP=dict(u=23.0, y=19.0, r=0.9, depth=0.5))
    C, V, rec, form, B = _cage(raw, tmp_path, 'nostril_seat'); laid = [n for n in C['nostrils'] if n['laid']]; assert len(laid) == 4
    for n in laid:
        Q = V[n['cell']]; on = np.array([small._bil(Q, s, t) for s, t in n['st']]); k = len(n['rim'])
        assert np.allclose(V[n['rim']], on[:k], atol=1e-9)
        nq = np.cross(Q[2] - Q[0], Q[3] - Q[1]); nq /= np.linalg.norm(nq); d = (on[k:] - V[n['floor']]) @ nq
        assert np.all(np.abs(d) > 0.3 * n['depth']) and len(set(np.sign(d))) == 1       # the floor is sunk from the cell, all one way
    n = laid[0]; V2 = V.copy(); V2[n['cell'][0]] += 0.004 * B.VN[n['cell'][0]]             # the snap lifts one corner (a plate's edge across the cell)
    V3 = small.seat(NS(nostrils=[n]), V2.copy()); Q = V3[n['cell']]
    assert np.allclose(V3[n['rim']], [small._bil(Q, s, t) for s, t in n['st'][:len(n['rim'])]]) and not np.allclose(V3[n['rim']], V2[n['rim']])


def test_the_fold_behind_the_lips_runs_out_round_the_mouth_corner(tmp_path):
    """the fold behind the lips runs out round the mouth corner: whole along the lip, nothing straight behind the corner; kept
    whole round the end the two folds met as one groove round a knob (round 1: "the lip roll ends in a hooked blob"). LP1
    reads the cage's own corner spoke (LP1_corner_fold_share)."""
    from creature_maker.record import adapt
    from creature_maker.form import Form
    raw = json.load(open(REC)); R = raw['record']; R['mouth']['seam'] = [[0.0, 0.0], [9.0, -1.0], [18.0, -2.5]]; R['lips'] = dict(thick=dict(up=[4.5, 3.2], lo=[4.5, 3.2]))
    p = str(tmp_path / 'lips_run.json'); json.dump(raw, open(p, 'w')); form = Form(adapt(p))
    L3 = form.LIPS['L3']; e = L3[-1] - L3[-2]; e /= np.linalg.norm(e); up = np.array([0.0, 1.0, 0.0]); h = 0.5 * form.LIPS['up'][0][1]
    c_tip = form.lip_at((L3[len(L3) // 4] + h * up)[None])[2][0]; c_cor = form.lip_at((L3[-1] + h * up)[None])[2][0]; c_end = form.lip_at((L3[-1] + h * e)[None])[2][0]
    assert c_tip > 0 and c_cor > 0.5 * c_tip and c_end < 1e-9, (c_tip, c_cor, c_end)


def test_the_preopercle_stands_on_the_gill_cover(tmp_path):
    """bone on bone: the preopercle stands on the gill cover that runs on under its margin (PL2: the bone one bevel inside the
    margin is thicker than the bone one bevel outside it), and in the cage the bevel row stands on that step within the bone's
    own bevel of its margin (PL1: the skin's step, no ribbon). Planted: the preopercle laid on the bare body beside the
    cover (flush with it where the cover is as thick: "a knife-cut slit with no plate relief either side", grey read of round
    1); the bevel row laid on the bare body (no step)."""
    from creature_maker.checks import plate_rows_check, plate_stand, PL2_SHARE
    from creature_maker.form import Form, grad
    raw = json.load(open(REC)); G = raw['record']['skeleton']['gills']; G['preopercle'] = [[p[0] + 11.8, p[1]] for p in G['preopercle']]
    C, V, rec, form, B = _cage(raw, tmp_path, 'preop_stand'); S = plate_stand(form); P = plate_rows_check(C, V, form)
    assert S['PL2_pass'] and S['PL2_plates'] and S['PL2_plates'][0]['step_share'] >= PL2_SHARE, S
    assert P['PL1_pass'] and P['PL1_step_w_max_bevels'] is not None and P['PL1_step_w_max_bevels'] <= 1.6, P
    f2 = Form(rec)
    for p in f2.PLATES:
        if p.get('stand') is not None: p['stand'] = (p['stand'][0], np.zeros_like(p['stand'][1]))
    assert not plate_stand(f2)['PL2_pass'], plate_stand(f2)
    row = next(r for r in C['plate_rows'] if r['name'] == 'preopercle' and r.get('bevel') and len(r['bevel']) == len(r['margin']))
    b = np.array(row['bevel'][1:-1], int); V2 = V.copy(); V2[b] = V[b] - form.sd_body(V[b])[:, None] * grad(form.sd_body, V[b])      # the bevel row laid on the bare body
    assert any("bevel row not on the plate's step" in f for f in plate_rows_check(C, V2, form)['PL1_faults'])


def test_the_lips_end_on_a_rictal_fold_and_close_as_near_as_they_can(tmp_path, monkeypatch):
    """the two lips end on the mouth corner: the corner spoke's crest vertex is sunk into the rictal fold (record
    mouth.rictalFold.r, never more than mouth.RICTAL_WALL of the lip's thickness: the lining lies under it) and the spoke is a
    sharp line (LP1). Closed lips that carry rows lie mouth.GAP_THIN apart where the mouth's faces then cross no more than at
    mouth.GAP (cage.build_cage); plain loops keep mouth.GAP. The fold behind a lip is cut behind its crest, not out of the lip's face (LP2).
    Planted: the spoke level with the lips' ends; a thin gap that crosses; the fold cut by each point's own section (the
    lower lip's front cut back: "a pointed beak tip", export thread)."""
    from creature_maker import cage
    from creature_maker.cage import mouth
    from creature_maker.checks import lip_rows_check, lip_face, LP1_RICTAL_MIN
    from creature_maker.chart import Chart
    raw = json.load(open(REC)); R = raw['record']; R['mouth']['seam'] = [[0.0, 0.0], [9.0, -1.0], [18.0, -2.5]]; R['lips'] = dict(thick=dict(up=[4.5, 3.2], lo=[4.5, 3.2]))
    R['mouth']['rictalFold'] = dict(r=1.5)
    C, V, rec, form, B = _cage(raw, tmp_path, 'rictal'); L = lip_rows_check(C, V, form); MR = C['openings']['mouth_rows']; jr = C['openings']['jr']
    assert abs(rec['lips']['rictal_r'] - 1.5 / 300.0) < 1e-9 and B.mouth.lip_rows
    assert L['LP1_pass'] and L['LP1_rictal_sharp'] and L['LP1_rictal_depth_pctSL'] >= LP1_RICTAL_MIN * 100, L
    assert all(B.sink[r[1]] <= mouth.RICTAL_WALL * mouth.TLIP + 1e-12 for r in B.mouth.rictal)
    V2 = V.copy(); V2[MR[1][jr]] = 0.5 * (V[MR[0][jr]] + V[MR[2][jr]]); assert not lip_rows_check(C, V2, form)['LP1_pass']
    assert B.lip_gap == mouth.GAP_THIN and cage.mouth_crossings(B) == 0 and L['LP1_lip_gap_pctSL'] == 0.1
    C0, V0, rec0, form0, B0 = _thin_lipped(tmp_path); assert not B0.mouth.lip_rows and B0.lip_gap == mouth.GAP                 # plain loops keep the wide gap
    monkeypatch.setattr(cage, 'mouth_crossings', lambda b: 1 if b.lip_gap < mouth.GAP else 0)       # planted: the thin gap crosses
    assert cage.build_cage(form, Chart(form), rec).lip_gap == mouth.GAP
    F = lip_face(form); assert F['LP2_pass'] and F['LP2_points'] > 100, F
    assert not lip_face(form, foot=False)['LP2_pass']


def test_the_lips_foot_is_the_nearest_skin_point(tmp_path):
    """the fold behind a lip is cut by where a point's foot lies on the bare body (form.lips), and the foot is the nearest skin point
    (Form.foot: a Newton step on the body field with its own gradient, then FOOT_IT rounds on the tangent plane). The body field is
    a distance along the ray from the section's centre: a step along its unit gradient put the foot of a point under a thin
    snout's skin up to 0.6 % SL from the nearest skin point, and the fold was cut out of the lip's face (LP2: blenny, moorish idol,
    triggerfish, trumpetfish). Planted: the unit-gradient step, and the foot in the point's own section."""
    from creature_maker.record import adapt
    from creature_maker.form import Form, grad
    from scipy.spatial import cKDTree
    raw = json.load(open(REC)); raw['record']['lips'] = dict(thick=dict(up=[4.5, 3.2], lo=[4.5, 3.2]))
    p = str(tmp_path / 'lips.json'); json.dump(raw, open(p, 'w')); form = Form(adapt(p))
    X = float(form.LIPS['L3'][-1, 0]) + 0.005; rng = np.random.default_rng(1); x = rng.uniform(0.0003, X, 300); th = rng.uniform(0.05, np.pi - 0.05, 300)
    S = form.loft_point(x, th); S[:, 2] = np.abs(S[:, 2]); Q = S - 0.001 * grad(form.sd_body, S)          # half a dense-form cell under the skin
    G = np.concatenate([form.loft_point(np.full(600, xv), np.linspace(0.01, np.pi - 0.01, 600)) for xv in np.arange(0, X + 0.004, 0.00005)]); G[:, 2] = np.abs(G[:, 2])
    near = G[cKDTree(G).query(Q)[1]]                                                                    # brute force: the nearest skin point

    def err(F):
        x_ = np.clip(F[:, 0], 0, form.XEND); S_ = form.loft_point(x_, form.theta_of(x_, F[:, 1], np.abs(F[:, 2]))); S_[:, 2] = np.abs(S_[:, 2])
        return float(np.linalg.norm(S_ - near, axis=1).max())
    assert err(form.foot(Q)) < 0.0005, err(form.foot(Q))
    assert err(Q - form.sd_body(Q)[:, None] * grad(form.sd_body, Q)) > 0.002 and err(Q) > 0.002      # planted: the unit-gradient step; the own section


def test_the_maxilla_swings_down_over_the_lower_jaw_with_the_corner(tmp_path):
    """MX1: at the record's gape, the maxilla of the exported rig (pose_head: it turns by its own linkage) adds no skin crossing and flips no
    skin face. The plain blend's weights (pose.maxilla_weights) keep the corner one piece for records that rig cannot read. The cage has one skin from the upper lip over the corner to the lower jaw; the weights carry the lip membrane:
    the corner column is one piece, the lower lip's rear part follows it, the band's turn runs out behind the corner
    (pose.maxilla_weights). Planted: the band turned whole over a still lower lip (export thread: crossings from 10 deg)."""
    from creature_maker import pose
    from creature_maker.checks import pose_checks
    raw = json.load(open(REC)); R = raw['record']; R['mouth']['seam'] = [[0.0, 0.0], [7.0, -0.8], [14.0, -2.0]]; R['lips'] = dict(thick=dict(up=[4.5, 3.2], lo=[4.5, 3.2]))
    R['jaw'] = dict(maxKnob=[3.0, 4.0, 3.0], maxilla=[[3.5, 3.4, 3.0], [8.0, 2.8, 6.0], [13.0, 1.2, 8.0], [17.0, -0.8, 9.0]], linkage=dict(gape=30))
    C, V, rec, form, B = _cage(raw, tmp_path, 'maxilla')      # (a mouth clear of the proof record's large eye: see README, Known limits)
    assert np.allclose(rec['maxilla']['knob'], [0.01, 4.0 / 300.0]) and len(rec['maxilla']['line']) == 4 and B.mouth.lip_rows
    w = pose.maxilla_weights(C, V, rec); O = C['openings']; m0 = O['mouth_rows'][0]; NT = len(m0); jr = O['jr']
    assert w[m0[1]] > 0.9 and w[m0[NT // 2]] == 0.0 and w[m0[jr]] > 0.5                          # the upper lip goes, the lower lip's tip stays, the corner goes
    assert all(abs(w[r[jr]] - w[m0[jr]]) < 1e-9 for r in O['mouth_rows'][:4])                     # the lips' corner column is one piece
    assert 0.0 < w[m0[jr + 1]] <= w[m0[jr]]                                                       # the lower lip's rear part follows the corner
    S = pose.maxilla_swing(C, V, rec); assert S['applicable'] and S['MX1_pass'] and S['moved_verts'] > 50, {k: v for k, v in S.items() if k != 'P'}
    H = pose.maxilla_swing(C, V, rec, weights=pose.maxilla_weights(C, V, rec, hold=0.0, soft=0)); assert not H['MX1_pass'], {k: v for k, v in H.items() if k != 'P'}
    R_ = pose_checks(C, V, rec, sweep=False); assert R_['MX1_applicable'] and R_['MX1_pass'] and R_['MX1_turn_deg'] == S['deg'] > 10
    C0, V0, rec0, form0, B0 = _plain(tmp_path); assert pose.maxilla_swing(C0, V0, rec0) == dict(applicable=False, MX1_pass=True)      # no knob in the record: nothing to turn


def test_plates_stand_over_a_thin_crease_with_a_round_edge(tmp_path):
    """head round 5 (ceiling round 4, 5 Dec: "bony plates read as creases and slabs in grey") and the critic loop's round 1 (critique
    r0 fault 1: "the cover's rear edge reads as a thin blade standing off the body"). PL3: the gill cover stands to its own edge over
    its slit, the edge a round over of its own skin (plates.round_edge: bevel, crest and margin rows on a half round as thick as the
    plate), and the slit's body lip lies SLIT_OPEN behind the round's rearmost point, tucked under it, eased to the slit's ends: a
    thin dark crease, with no square end. GJ1: no sharp row on the round, no corner, a rear face of skin. MX2: a record's maxilla line
    that runs on behind the mouth corner gives the maxilla a blade over the lower jaw's side (form.MAXILLA_END_H). Planted: the cover's
    edge at its outline's height, the slit closed, the lip a slot behind the edge, a knife corner, the maxilla ended on the corner."""
    from creature_maker import checks
    from creature_maker.cage import plates
    from creature_maker.form import Form, TAIL_END_H
    from creature_maker.record import adapt
    C, V, rec, form, B = _plain(tmp_path); R = checks.open_margin_check(C, V, form)
    assert R['PL3_pass'] and R['PL3_rows'] == 2 and R['PL3_open_median_min_pctSL'] >= 100 * checks.PL3_OPEN_MIN, R
    assert R['PL3_open_median_max_pctSL'] <= 100 * checks.PL3_OPEN_MAX, R
    G = checks.head_join_check(C, V, form, rec); assert G['GJ1_turn_max_deg'] <= checks.GJ1_TURN_MAX and G['GJ1_turn_total_median_deg'] >= checks.GJ1_TURN_MIN, G
    for p in C['plate_rows']:
        if not p.get('open'): continue
        lip = [b for b in p['lip'] if b >= 0]; assert lip and all(B.slit_open[b] > 0 for b in lip)
        d = [B.slit_open.get(b, 0.0) for b in p['lip']]; assert d[0] < max(d) and d[-1] < max(d)        # eased to the slit's ends: a lens, no square end
        o_ = p; m_ = np.array(p['margin'][1:-1], int); k_ = np.array(p['crest'][1:-1], int)
    V2 = V.copy(); V2[k_] = V[k_] - form.sd_body(V[k_])[:, None] * checks.grad(form.sd_body, V[k_]); assert not checks.open_margin_check(C, V2, form)['PL3_pass']
    l_ = np.array(o_['lip']); V2 = V.copy(); V2[l_[l_ >= 0]] = V[m_[l_ >= 0]] - 0.0012 * B.VN[l_[l_ >= 0]]; assert not checks.open_margin_check(C, V2, form)['PL3_pass']
    V2 = V.copy(); V2[l_[l_ >= 0]] = V[l_[l_ >= 0]] + np.array([0.006, 0, 0]); assert not checks.open_margin_check(C, V2, form)['PL3_pass']
    raw = json.load(open(REC)); raw['record']['jaw'] = dict(maxKnob=[2.0, -1.0], maxilla=[[4.0, -2.0, 1.0], [12.0, -6.0, 2.0], [20.0, -10.0, 3.0], [28.0, -11.0, 3.0]])
    pth = str(tmp_path / 'maxilla.json'); json.dump(raw, open(pth, 'w')); rec2 = adapt(pth); f2 = Form(rec2); M = checks.maxilla_reach(f2, rec2)
    assert M['MX2_pass'] and M['MX2_reach_behind_corner_pctSL'] > 0, M
    mx = next(q for q in f2.PLATES if q['name'] == 'maxilla'); assert mx['poly'][:, 0].max() > float(np.max(f2.ml[:, 0])) + 0.01
    from creature_maker import form as fm
    e = fm.MAXILLA_TAIL_MIN; fm.MAXILLA_TAIL_MIN = 9.0
    try: assert not checks.maxilla_reach(Form(rec2), rec2)['MX2_pass']
    finally: fm.MAXILLA_TAIL_MIN = e


def _strip(bump=0.0, NX=120, NY=24, SLU=100.0):
    """a curved skin strip 0..0.6 SL long (solver units, SL = 100), quads; vertices ahead of 0.15 SL widened by bump (a head round)."""
    V = []
    for i in range(NX + 1):
        for j in range(NY + 1):
            x = 0.6 * SLU * i / NX; a = -0.6 + 1.2 * j / NY; w = bump * max(0.0, 0.15 * SLU - x) / (0.15 * SLU)
            V.append([x, 12 * np.sin(a) * (1 + w), 12 * np.cos(a) * (1 + w)])
    F = [[i * (NY + 1) + j, (i + 1) * (NY + 1) + j, (i + 1) * (NY + 1) + j + 1, i * (NY + 1) + j + 1] for i in range(NX) for j in range(NY)]
    return np.round(np.array(V), 5), F


def test_the_coat_draw_is_local_and_ct6_catches_the_global_draw(tmp_path):
    """CT6 (5 Dec): the grown coat's point sample is drawn from each triangle's own place and the record's seed, so widening the head
    leaves every point behind the moved skin where it was (same coordinates, same order: the solve sums in that order). The old draw ran
    one RNG stream through the whole skin's area, so a head-only round re-rolled the trevally's flank (CT5 1.27 -> 1.305). Planted: the
    old failure (every dart seeded by the whole skin's area) moves the flank points and fails CT6."""
    import shutil, pytest
    if shutil.which('node') is None: pytest.skip('node not installed (grown coat solver)')
    from creature_maker.checks import coat_draw_check, planted_coat
    V, F = _strip()
    json.dump(dict(faces=F, ftag=['body'] * len(F), head_end=0.15), open(tmp_path / 'cage.json', 'w'))
    np.savez(tmp_path / 'cage.npz', V=V / 100.0)
    raw = dict(record=dict(paint=dict(marks=[dict(kind='grown', express='soft', seed=7, **{'class': 'spots'})])))
    R = coat_draw_check(str(tmp_path), {}, raw)
    assert R['CT6_pass'] and R['CT6_points_behind'] > 1000 and R['CT6_points_redrawn'] == 0, R
    R = coat_draw_check(str(tmp_path), {}, raw, fault='global')
    assert not R['CT6_pass'] and R['CT6_points_redrawn'] > 0.5 * R['CT6_points_behind'], R
    json.dump(dict(layers=[]), open(tmp_path / 'coat_stats.json', 'w'))
    PL = planted_coat(str(tmp_path), dict(fins=dict(median=[])), raw)
    assert PL['CT6 planted baseline passes'] and [v for k, v in PL.items() if k.startswith('CT6 (')] == [True]


def test_moving_head_vertices_leaves_the_flank_coat(tmp_path):
    """a head round leaves the flank's grown coat: the same soft spots layer (zone from 0.25 SL, two growth epochs) grown on a skin strip
    and on the same strip with the skin ahead of 0.15 SL widened 8 % gives the same marks behind 0.3 SL. Every random number of the solve
    belongs to a place (grow_rd.js pointRand) and its sub-steps come from bounds, not the sample; seeds fall only on competent skin."""
    import shutil, subprocess, pytest
    if shutil.which('node') is None: pytest.skip('node not installed (grown coat solver)')
    from creature_maker.coat import grown as GC
    js = tmp_path / 'syn.js'
    js.write_text('''const GR = require(process.argv[2]), J = JSON.parse(require("fs").readFileSync(process.argv[3], "utf8"));
const L = { kind: "grown", express: "soft", class: "spots", spacing_SL: 0.05, size_SL: 0.012, cover: 0.12, soft: 0.1, seed: 7,
  zone: [{ s: [0.25, 1.0], region: "whole" }], growth: { span: 2, persist: [1, 0.7] }, areas: false };
const r = GR.layer(L, { m: { V: J.V, F: J.F }, faceLab: () => 1, solveLab: lb => lb, PV: J.PV, sampleLab: () => 1, extAt: () => ({ yc: 0, up: 12, lo: 12 }),
  arcAt: null, SL: 100, llF: null, notes: [], lm: () => 0.2, eye: null, plan: null, planRegions: false });
require("fs").writeFileSync(process.argv[4], JSON.stringify(Array.from(r.core)));''')
    cores = []
    for b in (0.0, 0.08):
        V, F = _strip(b); Vf, _ = _strip(b, NX=360, NY=72)        # texel stand-ins: a finer grid on the same skin
        jf, of = tmp_path / f'j{b}.json', tmp_path / f'o{b}.json'
        json.dump(dict(V=V.tolist(), F=F, PV=Vf.tolist()), open(jf, 'w'))
        subprocess.run(['node', str(js), os.path.join(os.path.dirname(GC.__file__), 'grow_rd.js'), str(jf), str(of)], check=True)
        cores.append(np.array(json.load(open(of))))
    x = Vf[:, 0] / 100.0; fl = x > 0.3; d = np.abs(cores[0] - cores[1])[fl]
    assert (cores[0][fl] > 0.5).mean() > 0.03                       # marks grew on the flank
    assert d.max() < 0.05 and (d > 0.01).mean() < 0.002, (d.max(), (d > 0.01).mean())


def test_a_wide_pattern_solves_in_super_steps_to_the_same_marks(tmp_path):
    """a pattern far wider than its point spacing (bars 0.9 SL apart: 324 explicit sub-steps a step, over 30 minutes a coat, so the damsel,
    snapper, goatfish and butterflyfish never built) solves its diffusion in Runge-Kutta-Legendre stages. On a flat sheet at 48 points per
    wavelength the grown field is the explicit solve's, point for point, and a coat at the calibrated sampling never takes that path."""
    import shutil, subprocess, pytest
    if shutil.which('node') is None: pytest.skip('node not installed (grown coat solver)')
    from creature_maker.coat import grown as GC
    js = tmp_path / 'sup.js'
    js.write_text('''const G = require(process.argv[2]), run = (ppw, size, iters, mins) => { const lam = 10, V = Float64Array.from([0, 0, 0, size, 0, 0, size, size, 0, 0, size, 0]);
  const B = G.bluePoints(V, Int32Array.from([0, 1, 2, 0, 2, 3]), lam / ppw, 3), E = G.edges(B, null, 0), L = new Float64Array(B.n).fill(lam);
  return mins.map(m => { const r = G.solve(B, E, L, G.CLASS.spots, { seed: 2, iters, superMin: m }); return { sub: r.sub, v: Array.from(r.v) }; }); };
console.log(JSON.stringify({ wide: run(48, 14, 1500, [1e9, undefined]), usual: run(16, 20, 200, [1e9, undefined]) }));''')
    J = json.loads(subprocess.run(['node', str(js), os.path.join(os.path.dirname(GC.__file__), 'grow_rd.js')], check=True, capture_output=True, text=True).stdout)
    a, b = (np.array(r['v']) for r in J['wide'])
    assert J['wide'][0]['sub'] > 8 and a.std() > 0.1                     # it would have needed the sub-steps, and marks grew
    assert np.corrcoef(a, b)[0, 1] > 0.99 and np.abs(a - b).max() < 0.1
    a, b = (np.array(r['v']) for r in J['usual']); assert np.array_equal(a, b)


def test_the_coat_wears_the_fins_colour_where_the_fin_leaves_it(tmp_path):
    """maps.join_coat: the stalk's end wears the tail fin's own ground colour (JC1), dull as a fin, and the flank keeps the coat; a mark
    painted on the fin's foot does not run up the stalk with it (the grouper's white wedges)."""
    from types import SimpleNamespace
    from PIL import Image
    from creature_maker import maps
    FR = 128; img = np.zeros((FR, FR, 4), np.uint8); img[...] = (40, 90, 200, 160); img[:, 60:68] = (255, 255, 255, 160)      # a blue tail, one white spot column
    Image.fromarray(img, 'RGBA').save(tmp_path / 'fin_base.png')
    n = 9; y = np.linspace(-0.04, 0.04, n); x = np.linspace(0.98, 1.2, n)
    V = np.array([[a, 0, b] for a in x for b in y]); UV = np.array([[0.02 + 0.96 * j / (n - 1), 0.02 + 0.96 * i / (n - 1)] for i in range(n) for j in range(n)])
    F = [[i * n + j, i * n + j + 1, (i + 1) * n + j + 1, (i + 1) * n + j] for i in range(n - 1) for j in range(n - 1)]
    form = SimpleNamespace(XEND=1.0, sec=lambda s: (0, 0.04, 0.04), sd_full=lambda P, cleft=False: np.asarray(P)[:, 0] - 1.0)
    g = np.array([[a, 0.0, b] for a in np.linspace(0.6, 1.0, 81) for b in np.linspace(-0.04, 0.04, 17)])
    grey = np.full((len(g), 3), 0.5); col, metal, rough, J, st = maps.join_coat(grey, np.ones(len(g)), np.full(len(g), 0.2), g, {'caudal': dict(V=V, F=F, UV=UV)}, str(tmp_path), form, 0.5)
    end, fl = g[:, 0] > 0.999, g[:, 0] < 0.8
    assert st['caudal']['before'] > 20 and st['caudal']['after'] < 1
    assert metal[end].max() < 0.05 and np.allclose(rough[end], 0.5, atol=0.02)
    assert np.ptp(col[end], axis=0).max() < 0.02                          # one ground colour across the line, no wedge under the spot
    assert np.array_equal(col[fl], grey[fl]) and metal[fl].min() == 1 and J[fl].max() == 0
    mk = np.abs(g[:, 2]) < 0.006; c2 = maps.join_coat(grey, np.ones(len(g)), np.full(len(g), 0.2), g, {'caudal': dict(V=V, F=F, UV=UV)}, str(tmp_path), form, 0.5, marks=mk.astype(float))[0]
    assert np.array_equal(c2[mk], grey[mk]) and np.allclose(c2[~mk], col[~mk])      # the body's own marks run on to the fin
    two = maps.join_coat(grey, np.ones(len(g)), np.full(len(g), 0.2), g, {k: dict(V=V, F=F, UV=UV) for k in ('caudal', 'caudal2')}, str(tmp_path), form, 0.5, ground=grey)[0]
    assert np.allclose(two[end], col[end], atol=0.02)                      # two fins close together turn the ground once, not twice


def test_the_style_fin_atlas_holds_every_ray():
    """ao_style.fin_size: a style's fin atlas keeps its texel density on the fin it serves worst and RAY_TEXELS to each ray's spacing. By area
    a falcate fin's narrow lobe read as dense, so the trevally's atlas came out 32 px, 10 texels to a 20-ray fin: no ray survived it."""
    from creature_maker import ao_style as A
    def card(w_root, w_tip, h, rays, n=11, m=6):        # metres; a fin narrowing to its tip, on its third of the atlas
        V, UV = [], []
        for j in range(m):
            for i in range(n):
                u, t = i / (n - 1), j / (m - 1); V.append([u * (w_root + (w_tip - w_root) * min(4 * t, 1)), h * t, 0]); UV.append([0.02 + 0.29 * u, 0.02 + 0.46 * t])
        return dict(V=V, UV=UV, rays=rays, F=[[j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i] for j in range(m - 1) for i in range(n - 1)])
    C = dict(SL_mm=1000.0, fins=dict(anal=card(0.19, 0.01, 0.11, 20), pelvic_L=card(0.04, 0.02, 0.04, 6), pelvic_R=card(0.04, 0.02, 0.04, 6)))
    P = dict(A.profile('nemo'), fin_px_per_m=256.0); s = A.fin_size(C, 1024, P)     # a density under what the rays ask for, so the rays decide
    assert 0.29 * s / 19 >= A.RAY_TEXELS and s % 16 == 0 and s < 512
    assert A.fin_px_per_m(C, 1024) < 0.29 * 1024 / 0.04                    # the long fin's own density, not the small fins'
    flat = dict(P, fin=dict(P['fin'], rays=False)); assert A.fin_size(C, 1024, flat) < s     # a style with no rays asks for none



def test_the_plain_copy_holds_a_texel_for_every_pixel_it_is_drawn_with():
    """a school draws a fish's plain copy until it is near_px pixels long (engine school_node.gd), whatever its size: at the style's 512 texels a metre a 17 cm surgeonfish had 87 of them from snout to
    tail for those 450 pixels, and looked cut from paper beside a grazing girl (26 Dec)."""
    import re
    from creature_maker import ao_style as A
    node = os.path.join(os.path.dirname(__file__), '../../../engine/godot/adapters/godot/school_node.gd'); assert float(re.search(r'var near_px := ([\d.]+)', open(node).read())[1]) == A.DRAWN_PX
    assert abs(float(re.search(r'var lod_px := Vector2\(([\d.]+)', open(node).read())[1]) - A.DRAWN_FAR * A.DRAWN_PX) < 1e-6
    t = A.profile('nemo')['px_per_m']; assert t * 0.17 < 0.2 * A.DRAWN_PX                    # planted: the style's number alone
    for sl in (0.09, 0.17, 0.55): assert A.drawn_px_per_m(t, sl) * sl >= A.DRAWN_PX
    for sl in (0.03, 0.09): assert abs(A.drawn_px_per_m(t, sl, A.DRAWN_FAR) * sl - 120) < 1e-6 and t * sl < 60      # (the far copies' map; planted: the style's number alone)
    assert A.drawn_px_per_m(t, 12.0) == t                                          # a whale keeps the style's

def test_ct5_measures_each_mark_by_its_own_skin_area():
    """CT5's built spot diameter takes each mark's area from its own texels' skin areas (maps.mark_diameter), so the same mark reads the
    same size on the flank and on the face, which has twice the flank's texels per SL^2 (TX1). Planted: the old measure (texel count over
    the flank's density) reads the face's marks 1.4x too big, and a head round that re-packed the face's texels moved CT5."""
    from creature_maker.maps import mark_diameter
    n = 400; yy, xx = np.mgrid[:n, :n]; a_fl = 1e-6                     # flank texel: 1e-6 SL^2 (1000 texels per SL)
    AI = np.where(xx < n // 2, a_fl / 2, a_fl)                          # left half: face texels, half the skin each
    d = 0.012; IMG = np.zeros((n, n), bool)
    for cy in (60, 200, 340):
        r_fl = d / 2 / np.sqrt(a_fl); r_fa = r_fl * np.sqrt(2)          # the same skin disc in texels: wider where texels are smaller
        IMG |= (xx - 300) ** 2 + (yy - cy) ** 2 < r_fl ** 2; IMG |= (xx - 100) ** 2 + (yy - cy) ** 2 < r_fa ** 2
    assert abs(mark_diameter(IMG, AI, 3 * a_fl) / d - 1) < 0.05
    from scipy import ndimage as nd
    lb, k = nd.label(IMG); cnt = nd.sum(IMG, lb, range(1, k + 1))
    face = 2 * np.sqrt(np.sort(cnt)[-1] * a_fl / np.pi)
    assert face / d > 1.3                                              # the old count measure on a face mark
    assert mark_diameter(np.zeros((8, 8), bool), np.ones((8, 8)), 1.0) is None


def test_a_plate_colour_keeps_to_its_side_of_the_countershade_line():
    # a bone's measured colour is the median of a two-tone patch where the bone straddles the line (snapper gill cover: yellow above,
    # silvery below; laid over the whole bone it pasted a pale panel across the yellow back, head thread 5 Dec)
    from creature_maker.record import region_side
    G = dict(back=dict(lab=[51.2, -2.1, 39.8]), belly=dict(lab=[69.8, 1.1, 1.7]))
    assert region_side([71.0, -0.2, -0.2], G) > 0.8          # silvery: below the line
    assert region_side([50.0, -2.0, 38.0], G) < -0.8         # yellow-olive: above it
    assert abs(region_side([7.0, 3.0, -14.1], dict(back=dict(lab=[45.5, 1.8, -40.8]), belly=dict(lab=[38.1, 1.4, -38.0])))) < 0.15   # a black spot unlike both: the whole bone
    assert region_side([28.2, -1.6, 11.6], dict(back=dict(lab=[52.9, -2.5, 14.6]), belly=dict(lab=[52.9, -2.5, 14.6]))) == 0.0   # one ground colour
    assert region_side([60, 0, 0], dict()) == 0.0


def test_coat_skin_checks_catch_their_planted_faults(tmp_path):
    """round 6 coat gates CC1-CC6 on stats as maps.py / fins.py write them: a baseline that passes, and each planted fault (the round-5
    fault it gates: white see-through fins, faint flecks, disc marks over scales, a seam at the gill opening, stair-stepped relief) caught."""
    import json
    from creature_maker.checks import coat_skin_checks, planted_coat_skin
    from creature_maker.record import lab_to_lin
    rec = dict(fins=dict(median=[dict(name='dorsal1')], pectoral={}), paint=dict(flank=[0.3, 0.3, 0.3], metal=dict(back=0.15, belly=0.85)))
    raw = dict(record=dict(paint=dict(fins=dict(caudal=dict(lab=[40, 7, -15]), pectoral=dict(lab=[60, 0, 0], translucent=True)),
                                      ground=dict(back=dict(lab=[49, -1, 1])),
                                      marks=[dict(kind='grown', lab=[33, 4, -14], size_SL=0.0045), dict(kind='grown', seat='scale', size_SL=0.008)])))
    prof = [[0.2 + 0.005 * i, [[70 + 0.2 * i + j, 0, 0, 0.8, 0.2, 50] for j in range(14)]] for i in range(24)]
    st = dict(layers=[dict(cls='spots', contrast=dict(L_ground=49, L_mark=34, dark=True)), dict(cls='spots', seat=dict(partial=0.05, partial_unseated=0.6))],
              back_lab_ground=[50, -1, 0], back_lab=[52, -1, -3],
              gill_profile=dict(belly=prof, back=[[r[0], [list(c) for c in r[1]]] for r in prof]), relief_step_share=0.0, relief_step_share_centre_read=0.015, relief_min_texels_per_scale=5.0)
    fs = dict(caudal=dict(rgb=lab_to_lin([40, 7, -15]), alpha=1.0, see=False), pectoral=dict(rgb=lab_to_lin([60, 0, 0]), alpha=0.6, see=True))
    json.dump(st, open(tmp_path / 'coat_stats.json', 'w')); json.dump(fs, open(tmp_path / 'fin_coat.json', 'w'))
    R = coat_skin_checks(str(tmp_path), rec, raw)
    assert all(R[k] for k in ('CC1_pass', 'CC2_pass', 'CC3_pass', 'CC4_pass', 'CC5_pass', 'CC6_pass')), R
    PL = planted_coat_skin(str(tmp_path), rec, raw)
    assert len(PL) >= 9 and all(PL.values()), PL


def test_a_measured_fin_is_seen_as_measured_unless_the_record_says_see_through(tmp_path):
    """a measured fin colour (paint.fins.<fin>.lab) is the colour seen in the photos: that fin's membrane is opaque, unless the record
    flags it translucent (round 6: every fin a 40 % film turned the bluefin's blue fins white over light water, export r19). An unmeasured
    fin keeps the see-through membrane."""
    import json
    from creature_maker import fins as fm
    from creature_maker.record import adapt; from creature_maker.form import Form
    D = json.load(open(REC)); FI = D['record'].setdefault('paint', {}).setdefault('fins', {})
    FI['caudal'] = dict(lab=[40.0, 7.0, -15.0]); FI['pectoral'] = dict(lab=[60.0, 0.0, 0.0], translucent=True)
    rp = str(tmp_path / 'r.json'); json.dump(D, open(rp, 'w'))
    rec = adapt(rp); fm.build_fins(Form(rec), rec, str(tmp_path))
    S = json.load(open(tmp_path / 'fin_coat.json'))
    assert S['caudal']['alpha'] > 0.97 and not S['caudal']['see']
    assert S['pectoral']['alpha'] < 0.9 and S['pectoral']['see']
    other = [k for k in S if k not in ('caudal', 'pectoral')]
    assert other and all(S[k]['alpha'] < 0.9 for k in other)


def test_scale_relief_is_anti_aliased_and_starts_without_a_seam(tmp_path):
    """round 6: the scale lattice is read inside each texel (no stair-stepped scale edges, CC6), no finer than the texture carries, and the
    scaled skin starts behind the head with the same mean colour and material as the naked head (CC5)."""
    import json
    from creature_maker.checks import coat_skin_checks, CC6_SHARE
    out = str(tmp_path / 'beryx'); build(REC, out, res=512, dense_form=False, log=lambda *a: None)
    st = json.load(open(os.path.join(out, 'coat_stats.json')))
    assert st['relief_step_share'] <= CC6_SHARE < st['relief_step_share_centre_read'], st
    R = coat_skin_checks(out, adapt_rec(REC), json.load(open(REC)))
    assert R['CC5_pass'] and R['CC6_pass'], R


def adapt_rec(p):
    from creature_maker.record import adapt
    return adapt(p)


def test_ao_style_coat_maps_and_fins_switch_by_env_only(tmp_path, monkeypatch):
    """style candidates (plans/look/STYLE_AB.md, creature_maker/ao_style.py): AO_STYLE is read in one place; unset draws today's coat
    (no 'ao_style' in cage.json); abzu draws flat zones with no metal, opaque ray-free fins without tubes; nemo lifts the photos'
    exposure-dark fin colours to its least luminance with their measured hue and chroma kept, and draws the flank as a mirror."""
    from PIL import Image
    from creature_maker import ao_style as S
    monkeypatch.delenv('AO_STYLE', raising=False)
    assert S.name() is None and S.profile() is None
    monkeypatch.setenv('AO_STYLE', 'Nemo'); assert S.name() == 'nemo' and S.name('') is None
    monkeypatch.setenv('AO_STYLE', 'pixar')
    try: S.name(); assert False, 'an unknown style must stop the build'
    except SystemExit: pass
    P = S.profile('nemo'); c = [0.0308, 0.019, 0.0758]
    L0, L1 = S.lab(c), S.lab(S.fin_colour(c, P)); K = P['silver']['fin']                # 22 Dec: a silver fish's fins are its record's, lifted and stronger, the hue its own
    assert abs(L1[0] - K['L'][0]) < 0.5 and np.hypot(*L1[1:]) <= K['c'] + 0.5 and abs(np.degrees(np.arctan2(L1[2], L1[1]) - np.arctan2(L0[2], L0[1]))) < 2
    r_ = dict(SL_mm=500.0, paint=dict(line=0.0, soft=1.0, silvery=True, fins=dict(dorsal2=S.lab_rgb([46, 6, -26]).tolist(), caudal=S.lab_rgb([39, 7, -15]).tolist(), pectoral=S.lab_rgb([65, 3, 28]).tolist()), grown=[]))
    S.apply_record(r_, S.profile('nemo')); assert r_['ao_fins'] == 'pigment' and 'ao_coat' not in r_      # (its fins are drawn as pigment, its body as a mirror)
    f_ = {k: S.lab(v) for k, v in r_['paint']['fins'].items()}
    assert np.allclose(f_['caudal'], [39, 6, -26], atol=0.5) and np.allclose(f_['pectoral'], [65, 3, 28], atol=0.5)      # two reads of one blue become one; the yellow fin stays yellow
    P0 = dict(P, palette={}, silver=None); lc = S.fin_colour(c, P0)                               # without a palette: the record's, lifted
    assert abs(S.lum(lc) - P['fin']['Y_min']) < 2e-3 and np.allclose(S.lab(lc)[1:], S.lab(c)[1:], atol=0.5)
    G = lambda: [dict(size_SL=0.004, spacing_SL=0.02, seat='scale', cells=dict(M=0.95)), dict(size_SL=0.02, spacing_SL=0.05, lab=[62.9, 0.6, -12.4])]
    rec = dict(SL_mm=500.0, paint=dict(line=0.0, soft=1.0, grown=G()))
    S.apply_record(rec, S.profile('abzu'))
    assert rec['paint']['grown'] == [] and rec['ao_style'] == 'abzu'                 # abzu: the band is its one pattern
    rec = dict(SL_mm=500.0, paint=dict(line=0.0, soft=1.0, grown=G(), silvery=True))      # (a silver fish: one that is no mirror keeps its own colours, own_colours)
    S.apply_record(rec, S.profile('nemo')); g = rec['paint']['grown']
    assert len(g) == 2 and round(g[0]['size_SL'], 4) == 0.006 and g[0]['seat'] == 'scale' and g[0]['budget'] is False and g[0]['lab'][0] < 15   # small dark specks ...
    assert np.hypot(*g[1]['lab'][1:]) > 35 and '_pigment' not in g[1]        # ... and the blue spangles, stronger
    # round A2: the specks are pigment in the skin (a filter over the coat, masking part of the mirror) with a soft edge, not paint
    pg = g[0]['_pigment']; assert 0 < pg['T'] < 1 and 0 < pg['metal'] <= 1 and g[0]['_soften_SL'] > 0
    from creature_maker.coat.grown import paint as gpaint, pigment_filter, mark_rgb
    f = pigment_filter(pg, mark_rgb(g[0], {}, None)); assert abs(S.lum(f) - pg['T']) < 1e-6 and f[2] > f[0]      # luminance T, the fleck's blue
    ground = np.array([[0.55, 0.62, 0.70], [0.004, 0.09, 0.19]]); one = dict(core=np.ones(2), ring=None, cells={}, ringCells={}, cls='spots')
    out_ = gpaint(ground, [one], lambda c: np.zeros(3), None, [g[0]])
    assert np.allclose(out_, ground * f[None, :])                    # the coat under the speck x the filter, on the mirror and on the back
    m_ = S.pigment_metal(np.array([0.9, 0.9]), [g[0]], [dict(core=np.array([1.0, 0.0]))], 2); assert np.allclose(m_, [0.9 * pg['metal'], 0.9])
    k = S.PROFILES['nemo']['eye_scale']                              # style A: the eye slightly enlarged by the builder's own eye knob
    assert 1.1 <= k <= 1.15 and S.record_style(S.profile('nemo')) == {'eye': k} and S.record_style(S.profile('nemo'), {'eye': 2.0, 'girth': 1.1}) == {'eye': 2.0 * k, 'girth': 1.1}
    assert S.record_style(S.profile('abzu')) is None and S.record_style(S.profile('abzu'), {'mouth': 1.2}) == {'mouth': 1.2}
    fh = np.linspace(0, 1, 201); x = np.full(201, 0.6)
    col = S.band(S.profile('abzu'), np.zeros((201, 3)), fh, x, 0.35)
    assert np.allclose(col[np.argmin(np.abs(fh - 0.35 * (1 + 0.6 * 0.125)))], S.srgb_lin(S.PROFILES['abzu']['palette']['accent']), atol=1e-3) and col[0].max() == 0
    monkeypatch.delenv('AO_STYLE', raising=False)
    out0 = str(tmp_path / 'today'); build(REC, out0, res=64, dense_form=False, log=lambda *a: None)
    assert 'ao_style' not in json.load(open(os.path.join(out0, 'cage.json')))
    monkeypatch.setenv('AO_STYLE', 'abzu')
    out = str(tmp_path / 'abzu'); build(REC, out, res=64, dense_form=False, log=lambda *a: None)
    C = json.load(open(os.path.join(out, 'cage.json'))); assert C['ao_style'] == 'abzu'
    assert all(not f['R'] or len(f['R']['F']) == 0 for f in C['fins'].values())      # no ray tubes
    orm = np.asarray(Image.open(os.path.join(out, 'body_orm_pre.png'))).astype(float); M = np.load(os.path.join(out, 'body_mask.npy'))[::-1]
    assert orm[..., 2][M].max() == 0                                 # H7: no metal
    A = np.asarray(Image.open(os.path.join(out, 'fin_base.png'))).astype(float); on = A[..., 3] > 0
    assert np.median(A[..., 3][on]) == 255                          # solid fins
    row = int(np.argmax(on.sum(1))); r = A[..., :3].mean(-1)[row][on[row]]
    assert (r.max() - r.min()) / max(r.max(), 1) < 0.05, (r.min(), r.max())      # flat: no rays in the colour


def test_a_resized_map_keeps_its_colour_where_it_is_clear():
    """a fin or far map's clear texels hold the colour beside them, not black: the engine averages colour and alpha apart in its mips."""
    from PIL import Image
    from creature_maker import ao_style
    a = np.zeros((64, 64, 4), np.uint8); a[16:48, 16:48] = (200, 120, 60, 255)
    o = np.asarray(ao_style.scaled(Image.fromarray(a), (32, 32)), int)
    assert o[0, 0, 3] == 0 and (np.abs(o[..., :3] - (200, 120, 60)).max() <= 1)


def test_the_near_level_lies_on_the_face_and_nl1_catches_its_faults(tmp_path):
    """The near level (cage/near.py): closed, on the form, lips shut; weights and UVs carried from the cage; NL1 catches each planted fault."""
    import copy
    from creature_maker.build import build
    from creature_maker.cage import near
    from creature_maker.checks import near_checks
    from creature_maker.face import Face, edge_side
    from creature_maker.form import Form
    from creature_maker.record import adapt
    out = str(tmp_path / 'b'); build(REC, out, res=128, dense_form=False); C = json.load(open(out + '/cage.json')); V = np.load(out + '/cage.npz')['V']
    F = Form(adapt(REC, C.get('style'))); face = Face(F); R = near.build(C, V, F, face); st = lambda R_: near_checks(dict(near=dict(near.audit(C, R_, face), tris_all=48000), tris_total=12000))
    assert st(R)['NL1_pass'], st(R)
    S = R['S']; assert S.shape == (len(R['V']), len(V)) and np.allclose(np.asarray(S.sum(1)).ravel(), 1)           # every near vertex is a weighted mean of the cage's own
    assert np.allclose(R['V'][S.getnnz(1) == 0], 0) and sum(t in ('cavity', 'gill') for t in R['tags']) > 0
    assert len({v for f in R['faces'] for v in f}) == len(R['V'])           # no point hangs loose (1,300 of the old mouth's rings did, 28 Dec)
    skin = np.where(~R['held'] & (R['V'][:, 0] < 0.25))[0]
    B = copy.copy(R); B['V'] = R['V'].copy(); B['V'][skin] -= 0.002 * R['VN'][skin]; assert not st(B)['NL1_pass']           # the skin sunk under the form
    B = copy.copy(R); B['faces'] = [f[::-1] if k % 50 == 0 else f for k, f in enumerate(R['faces'])]; assert not st(B)['NL1_pass']      # faces turned over
    u = R['under']; B = copy.copy(R); B['V'] = R['V'].copy(); B['V'][u] += 0.012 * R['VN'][u]; assert len(u) and not st(B)['NL1_pass']      # the body's skin standing out through the gill cover it should lie under
    k = next(i for i, f in enumerate(R['faces']) if not R['held'][f].any()); B = copy.copy(R); B['faces'] = [f for i, f in enumerate(R['faces']) if i != k]; B['tags'] = [t for i, t in enumerate(R['tags']) if i != k]
    assert not st(B)['NL1_pass']           # one face missing
    lip = [v for v in np.where(R['side'] != 0)[0] if R['held'][v]]; B = copy.copy(R); B['V'] = R['V'].copy(); B['V'][lip, 1] += 0.004 * R['side'][lip]; assert not st(B)['NL1_pass']       # the lips standing open
    top = (R['V'][:, 0] > 0.15) & (R['V'][:, 0] < 0.33) & (R['VN'][:, 1] > 0.5) & ~R['held']; assert np.percentile(R['fold'][top], 90) < 0.12 and R['lip_shut'].max() > 0.5       # a smooth nape is no fold (a dark smudge on the snapper, 22 Dec); the lip line is
    touch = (R['lip_shut'] > 0.4) & (R['V'][:, 0] < 0.5 * face.M[-1, 0]); assert touch.sum() > 20 and R['fold'][touch].mean() < 0.3 * R['lip_shut'][touch].mean()      # and it is the shut mouth's own, not painted on (its corner's crease is): open, it stood inside the snapper's lip as a grey rubber seal (28 Dec)
    if len(R['teeth']): B = copy.copy(R); B['teeth'] = R['teeth'] + face.N[0] * 0.02; assert not st(B)['NL1_pass']       # tooth tips through the closed lips (a row of dark dots on the snapper, 22 Dec)
    from scipy.sparse import csr_matrix
    e = np.array([(a, b) for f in R['faces'] for a, b in zip(f, list(f[1:]) + [f[0]])]); n = len(R['V']); A_ = csr_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(n, n)); A_ = A_ + A_.T; gill = np.zeros(n)
    for t, f in zip(R['tags'], R['faces']):
        if t == 'gill': gill[f] = 1
    # a cover's own edge is a ridge, not a fold (dashes behind the damsel's gill cover, 22 Dec): however deep its foot lies in the shade (its step grew on 25 Dec, 0.25 to 0.54), that shade runs evenly along it
    # (the body's skin that has gone in under the shut cover is not that edge: it is out of sight, and wears no more than UNDER_SHADE; at the slit's two ends, where the tuck runs out, its shade comes in within a row)
    hid = np.zeros(n, bool); hid[R['under']] = True; assert R['fold'][hid].max() <= near.UNDER_SHADE
    edge = (A_ @ (gill * R['held']) > 0) & ~R['held'] & (gill == 0) & ~hid; pair = e[edge[e].all(1)]; dash = lambda fold: np.abs(fold[pair[:, 0]] - fold[pair[:, 1]]).max()
    assert len(pair) and R['fold'][edge].max() < 0.6 and dash(R['fold']) < 0.15, (R['fold'][edge].max(), dash(R['fold']))
    comb = R['fold'].copy(); comb[np.where(edge)[0][::2]] += 0.3; assert dash(comb) > 0.15
    # (its rim is skin: it faces the way the skin does, not the way of the lining it shares its points with, or a bright splinter stands at both ends of every shut gill, 28 Dec)
    lips_ = np.unique(np.concatenate([np.ravel(f) for t, f in zip(R['tags'], R['faces']) if t == 'gill'])); own_ = near.vnormals(R['V'], [f for t, f in zip(R['tags'], R['faces']) if t in near.SKIN_TAGS]); lips_ = lips_[np.linalg.norm(own_[lips_], axis=1) > 0.5]
    # (where the edge's roll runs out to nothing its own faces are a hair across and know no direction: a few points there face as the skin next to them does, as near.build lays down)
    from scipy.spatial import cKDTree
    skin_ = np.unique(np.concatenate([np.ravel(f) for t, f in zip(R['tags'], R['faces']) if t in near.SKIN_TAGS])); by = skin_[cKDTree(R['V'][skin_]).query(R['V'][lips_], k=2)[1][:, 1]]; as_ = lambda N: (own_[lips_] * N[lips_]).sum(1)
    assert len(lips_) > 40 and (as_(R['VN']) > 0.99).mean() > 0.93 and np.maximum(as_(R['VN']), (R['VN'][by] * R['VN'][lips_]).sum(1)).min() > 0.85 and (as_(near.vnormals(R['V'], R['faces'])) > 0.99).mean() < 0.7      # planted: one direction for both (0.58 since the edge turns by the flank, 29 Dec; its own: over 0.93)
    # (shut, the two lips lie on each other by a hair the whole way to the mouth's corner: three to five times that and the lower's edge stood out over the upper's, a pale splinter once the mouth opened, trevally 28 Dec)
    P_, j_ = R['V'][R['seam']], R['side'][R['seam']]; x_ = np.linspace(0.6, 0.995, 9) * P_[:, 0].max(); y_ = [np.interp(x_, *P_[m][np.argsort(P_[m, 0])][:, :2].T) for m in ((j_ > 0) & (P_[:, 2] > 0), (j_ < 0) & (P_[:, 2] > 0))]; assert np.ptp(y_[1] - y_[0]) < 0.0006 and (y_[1] - y_[0]).max() < 0.0009
    # (and all the rows of a cover's rolled edge wear the shade of the skin they turn out of: a head's drawn lines, laid on after it, left single black dots on them like stitches along a shut gill, 28 Dec)
    on = np.isfinite(R['core'][:, 0]); col = np.unique(R['core'][on].round(9), axis=0, return_inverse=True)[1].ravel(); lo, hi = np.full(col.max() + 1, 9.0), np.full(col.max() + 1, -9.0); np.minimum.at(lo, col, R['fold'][on]); np.maximum.at(hi, col, R['fold'][on]); assert (hi - lo).max() < 1e-6
    # a plate edge's two sides are told apart past its ends too (a jagged corner on the snapper's gill cover, 22 Dec)
    L = np.stack([np.full(20, 0.2), np.linspace(0.1, -0.1, 20)], -1); s = edge_side(np.array([[0.19, 0.2], [0.21, 0.2], [0.19, -0.2], [0.21, -0.2]]), L)[0]; assert s[0] * s[1] < 0 and s[0] * s[2] > 0 and s[1] * s[3] > 0


def test_a_traced_outline_loses_its_corner_and_keeps_its_shape():
    """record.fair_outline: the corner a tracer puts in the back where the fin starts goes; a smooth back, the snout and the stalk stay as traced."""
    from creature_maker.record import fair_outline, FAIR_MOVE
    x = np.linspace(0, 1, 101); y = 0.18 * np.sin(np.pi * np.clip(x, 0, 1)) ** 0.7; smooth = np.c_[x, y]
    bend = lambda P: np.abs(np.diff(np.interp(np.arange(0.2, 0.7, 0.01), *np.asarray(P).T), 2)).max() / 1e-4
    same = np.asarray(fair_outline(smooth.tolist())); assert np.abs(np.interp(x, *same.T) - y).max() < 5e-4
    k = smooth.copy(); k[:, 1] += 0.012 * np.clip(1 - np.abs(x - 0.33) / 0.03, 0, 1); f = np.asarray(fair_outline(k.tolist())); assert bend(k) > 30 and bend(f) < 0.5 * bend(k)
    d = np.abs(np.interp(x, *f.T) - k[:, 1]); assert d.max() <= FAIR_MOVE + 1e-3 and d[x < 0.11].max() == 0 and d[x > 0.86].max() == 0


def test_a_style_keeps_a_fish_that_is_no_mirror_in_its_own_colours():
    """ao_style.own_colours: a dim photo of a yellow fish with blue stripes gives a bright yellow fish with blue stripes, not the silver fish's palette
    (the snapper came out a blue tuna, 22 Dec); its fins share its yellow; a silver fish still takes the palette."""
    from creature_maker import ao_style as A
    paint = lambda silver: dict(back=[0.257, 0.192, 0.034], flank=[0.35, 0.31, 0.23], belly=[0.42, 0.40, 0.39], fin=[0.257, 0.192, 0.034], fins=dict(anal=[0.40, 0.40, 0.05]), line=-0.4, soft=0.8, silvery=silver,
                                grown=[{'class': 'lines', 'size_SL': 0.017, 'spacing_SL': 0.075, 'lab': [57, -1, -32]}, {'class': 'spots', 'size_SL': 0.002, 'spacing_SL': 0.01, 'lab': [79, -10, -17]}])
    P = A.profile('nemo'); r = A.apply_record(dict(paint=paint(False), SL_mm=207.0), P); p = r['paint']; b, f, w = A.lab(p['back']), A.lab(p['fins']['anal']), A.lab(p['belly']); hue = lambda L: np.degrees(np.arctan2(L[2], L[1]))
    assert b[0] > 70 and np.hypot(b[1], b[2]) > 60 and abs(hue(b) - hue(A.lab(paint(False)['back']))) < 6 and abs(hue(f) - hue(b)) < 6 and 84 < w[0] < 92 and 5 < np.hypot(w[1], w[2]) < 9 and 100 < hue(w) < 140      # (warm cream, painted 6 a* greener than it shall look, for the garden's light turns greys that much toward pink, 26 Dec: a neutral belly mirrored the water and two judges called it grey-blue and lifeless, 23 Dec; white skin, not white paper: a yellow back burned out at noon, 22 Dec)
    dark = A.lab(A.develop(A.lab_rgb([17.6, 15.2, 21.8]), 1.3, P['own']['sat'], vivid=P['own']['vivid'], vivid_c=P['own']['vivid_c'])); assert dark[0] < 30       # a dark brown coat stays dark (the grouper came out orange, 22 Dec)
    s, d = p['grown']; assert s['size_SL'] == 0.017 and s['lab'][2] < -36 and d['size_SL'] * 0.207 * P['px_per_m'] >= P['own']['spot_px'] - 1e-6 and r['ao_coat'] == 'pigment' and not P['palette']
    P = A.profile('nemo'); r = A.apply_record(dict(paint=paint(True), SL_mm=518.0), P); assert P['palette'] and 'ao_coat' not in r and r['paint']['back'] == paint(True)['back']


def test_a_fish_photographed_with_its_mouth_open_gets_it_shut():
    """record.close_jaw: a lower profile that steps down a mouth gap closes about the jaw's joint, round at the tip; a shut mouth's profile is left alone."""
    from creature_maker.record import close_jaw, JAW_JOINT
    x = np.r_[0, np.linspace(0.005, 1, 200)]; shut = np.c_[x, -0.18 * np.sin(np.pi * np.clip(x, 0, 1)) ** 0.7]; b, g = close_jaw(shut.tolist()); assert g == 0 and np.allclose(b, shut)
    gape = shut.copy(); gape[:, 1] -= 0.02 * np.clip(1 - x / JAW_JOINT, 0, 1); gape[x < 0.012, 1] = -0.01; b, g = close_jaw(gape.tolist()); b = np.array(b)
    steep = lambda P: np.abs(np.diff(P[P[:, 0] > 0.004][:, 1]) / np.diff(P[P[:, 0] > 0.004][:, 0])).max(); assert g > 0.008 and steep(b) < 0.5 * steep(gape) and (np.diff(b[b[:, 0] < 0.3][:, 1]) < 0).all()
    assert np.allclose(np.interp([0.2, 0.5, 0.9], *b.T), np.interp([0.2, 0.5, 0.9], *gape.T), atol=2e-3)


def test_the_mesh_follows_a_bones_edge_laid_across_its_rows():
    """near._ride: a line at a slant over a grid gets vertices of its own (none before), each with its place on the maps, no face turned, what is held stays."""
    from creature_maker.cage.near import _ride
    from creature_maker.mesh import SKIN_TAGS
    n = 12; g = np.arange(n) / n; V = np.array([[x, y, 0.0] for y in g for x in g]); F = [[i * n + j, i * n + j + 1, (i + 1) * n + j + 1, (i + 1) * n + j] for i in range(n - 1) for j in range(n - 1)]
    uv = [V[f][:, :2] * 0.5 + 0.1 for f in F]; T = [next(iter(SKIN_TAGS))] * len(F); line = lambda P: P[:, 0] - 0.37 * P[:, 1] - 0.313; held = np.zeros(len(V), bool); held[4 * n + 5] = True
    W, U = _ride(V, F, uv, T, held, [line]); X = W @ V; on = np.abs(line(X)) < 1e-9
    assert (np.abs(line(V)) < 1e-9).sum() == 0 and on.sum() >= n - 1 and np.allclose(X[held], V[held])
    assert all(np.allclose(u, X[f][:, :2] * 0.5 + 0.1) for f, u in zip(F, U))
    q = X[np.array(F)]; assert (np.cross(q[:, 2] - q[:, 0], q[:, 3] - q[:, 1])[:, 2] > 0).all() and np.abs(X - V).max() <= 0.5 / n + 1e-9


def test_the_flank_fins_root_is_as_deep_at_arms_length_as_in_the_form():
    """the near level's skin carries the form's own fleshy base (22 Dec 2026: a lower lobe of its own left the trevally's root 0.5-1 % SL out in the open)."""
    from creature_maker.record import adapt
    from creature_maker.form import Form
    from creature_maker.face import Face
    form = Form(adapt(REC)); face = Face(form); p = next(q for q in form.PLATES if q.get('flesh')); c = p['poly'].mean(0)
    x = np.linspace(p['poly'][:, 0].min(), p['poly'][:, 0].max(), 25); P = form.loft_point(x, np.full(25, c[1])); a, b = face.sd(P), form.sd_full(P, cleft=False)
    assert b.min() < -0.002 and (a - b).max() < 0.0005, (a - b)      # (higher is deeper: the cover's own step may lie over it)


def test_a_shut_slit_leaves_the_covers_edge_where_it_is():
    """uv.slits_shut: for the flattening and the grown marks the body's lip comes to the cover's margin. The strip of cover along the margin keeps its width (drawn back to the
    lip it got a third of the texels, and a trevally's specks stood on it as a comb); a slit left open is two edges, and a pattern lines its marks up along an edge."""
    from creature_maker.uv import slits_shut
    x = [0.24, 0.26, 0.278, 0.266, 0.29]      # along the fish: cover, cover, its margin (a) | the body's lip under it (b), flank
    V = np.array([[x_, y, 0.06 - 0.003 * (k == 3)] for y in (0.0, 0.01, 0.02) for k, x_ in enumerate(x)]); A = [2, 7, 12]; B = [3, 8, 13]
    weld, W = slits_shut(V, [dict(A=A, B=B)])
    assert weld == {2: 3, 7: 8, 12: 13} and np.allclose(W[B], V[A]) and np.allclose(np.delete(W, B, 0), np.delete(V, B, 0)) and (V[B, 0] == 0.266).all()
    rows = [[0, 1, 2], [3, 4]]; quads = [[5 * j + a, 5 * j + b, 5 * j + 5 + b, 5 * j + 5 + a] for j in range(2) for r in rows for a, b in zip(r, r[1:])]
    seen = {tuple(sorted(weld.get(v, v) for v in (f[i], f[(i + 1) % 4]))) for f in quads for i in range(4)}
    assert sum(len(set(e) & set(B)) == 2 for e in seen) == 2      # one line of edges where cover and flank meet, not two
    assert slits_shut(V, [])[0] == {} and np.allclose(slits_shut(V, [])[1], V)


def test_a_gill_slit_lies_shut_under_its_cover():
    """near._gill_shut: the slit's rear (body) rim goes to the cover's edge, just under it, and on in under the cover (UNDER_COVER: edge on edge, a hair of the lining showed past it); the cover's edge and the slit's ends stay; a wide opening stays open."""
    from creature_maker.cage.near import TUCK, UNDER_COVER, _gill_shut
    from creature_maker.mesh import SKIN_TAGS
    n = 24; a = 2 * np.pi * np.arange(n) / n
    def slit(w):
        r = lambda k, z: np.c_[0.3 + w * k * np.sin(a), 0.1 * k * np.cos(a), np.full(n, 0.05 + z)]; V = np.r_[r(1.0, 0), r(1.8, 0), r(0.8, -0.02)]; q = lambda o: [[i, (i + 1) % n, o + (i + 1) % n, o + i] for i in range(n)]
        VN = np.tile([0.0, 0.0, 1.0], (len(V), 1)); return V, _gill_shut(V, VN, q(n) + q(2 * n), [next(iter(SKIN_TAGS))] * n + ['gill'] * n)
    V, D = slit(0.004); body = V[:n, 0] > 0.3 + 1e-6; X = V + D
    past = body & (X[n:2 * n, 0] < 0.3 - 0.004 * np.sqrt(np.clip(1 - (X[n:2 * n, 1] / 0.1) ** 2, 0, 1)) - 1e-6)      # (the skin behind the lip slides along the flank; what of it has gone in past the cover's edge lies under the cover)
    assert np.allclose(D[:n][~body], 0) and np.allclose(D[2 * n:], 0) and np.allclose(D[n:2 * n][~body], 0) and np.allclose(D[n:2 * n, 2][~past], 0) and (D[n:2 * n, 2][past] < 0).all() and (X[:n][body][:, 2] <= 0.05 - TUCK + 1e-9).all() and (X[:n][body][:, 2] > 0.05 - 0.003).all() and (X[:n][body][:, 0] <= 0.3 + 1e-6).all()
    m = n // 4; edge_x = V[:n, 0].min(); assert edge_x + 0.003 < 0.3 and X[m, 0] < edge_x - 0.8 * UNDER_COVER, (X[m], edge_x)
    assert np.allclose(slit(0.05)[1][n // 4], 0)
    assert D[m, 0] < D[n + m, 0] < -0.1 * UNDER_COVER      # ... and the skin behind the lip gives some of the way (all of it from the first row pulled a trevally's scales into fingers, 26 Dec)


def test_the_gill_cover_lies_over_the_body_on_both_sides_of_the_fish(monkeypatch):
    """a slit that runs down the flank and forward along the throat: whichever way its rim is counted, the body's lip moves under the cover and the cover's edge stays. Planted: the two taken
    for each other, as on one side of every fish up to 26 Dec: the cover lay in under the flank, a black dash along the throat."""
    from creature_maker.cage import near; from creature_maker.mesh import SKIN_TAGS
    way = np.array([[0.28, 0.10], [0.285, 0.05], [0.28, 0.0], [0.26, -0.05], [0.235, -0.07], [0.21, -0.075], [0.185, -0.079], [0.16, -0.082]]); t = np.linspace(0, 7, 43); way = np.stack([np.interp(t, np.arange(8), way[:, k]) for k in (0, 1)], -1); g = np.gradient(way, axis=0); out = np.c_[-g[:, 1], g[:, 0]] / np.linalg.norm(g, axis=1)[:, None]      # (out of the cover: back, and down under the throat)
    out *= np.where((out @ [1.0, -1.0]) < 0, -1.0, 1.0)[:, None]; body = way[1:-1] + 0.003 * out[1:-1]; m = len(way)
    def moved(flip, hollow=False):
        rim = np.r_[way, body[::-1]]; off = np.r_[-0.012 * out, 0.012 * out[1:-1][::-1]]; off[[0, m - 1]] = [[0, 0.012], [-0.012, 0]]; cover = np.arange(len(rim)) < m
        if hollow: off[16:22] = 0.004 * out[16:22] + 0.012 * g[16:22] / np.linalg.norm(g[16:22], axis=1)[:, None]      # (where the edge is hollow the skin beside it leans across it)
        if flip: o = np.r_[0, np.arange(len(rim) - 1, 0, -1)]; rim, off, cover = rim[o], off[o], cover[o]
        n = len(rim); z = np.full(n, 0.05); V = np.r_[np.c_[rim, z], np.c_[rim + off, z], np.c_[rim, z - 0.02]]; q = lambda o: [[i, (i + 1) % n, o + (i + 1) % n, o + i] for i in range(n)]
        X = near._gill_shut(V, np.tile([0.0, 0.0, 1.0 if flip else -1.0], (len(V), 1)), q(n) + q(2 * n), [next(iter(SKIN_TAGS))] * n + ['gill'] * n)[:n]; D = np.linalg.norm(X, axis=1)
        return D[cover].max(), np.median(D[~cover]) if not hollow else -((X[~cover][:, :2]) * (out[1:-1] if flip else out[1:-1][::-1])).sum(1).max()      # (hollow: how far the point that goes in least goes in)
    for flip in (False, True): c, b = moved(flip); assert c < 1e-9 and b > 0.002, (flip, c, b)
    # ... all of it: where the cover's edge is hollow too (up to 26 Dec each point asked the skin beside it alone, and three of the moon wrasse's went out from under the cover: a slot, open at rest)
    for flip in (False, True): c, b = moved(flip, True); assert c < 1e-9 and b > 0.003, (flip, c, b)      # (the slit is 0.003 wide)
    rule = near._is_cover; monkeypatch.setattr(near, '_is_cover', lambda *a: not rule(*a)); c, b = moved(False); assert c > 0.002 and b < 1e-9      # planted: the two edges taken for each other


def test_what_goes_in_under_a_gill_cover_stays_under_it():
    """near._under: the cover is a bent shell; the skin that runs in under it lies below the cover's own faces, not on the straight way in from the edge (that came out through the cover where it bends
    most: a grey slot in the snapper's cheek, 27 Dec). What has not gone in under it stays where it was asked to be."""
    from creature_maker.cage import near
    bent = lambda x: -25.0 * x ** 2; gx, gy = np.meshgrid(np.arange(-0.05, 0.0, 0.002) + 0.001, np.arange(-0.03, 0.03, 0.002)); q = np.c_[gx.ravel(), gy.ravel(), bent(gx.ravel())]; m = np.c_[-1.0 * -50.0 * q[:, 0], 0 * q[:, 0], np.ones(len(q))] * 4e-6
    y = np.linspace(-0.03, 0.03, 31); X = np.c_[0 * y, y, 0 * y]; G = np.tile([-1.0, 0.0, 0.0], (len(X), 1)); x = np.r_[np.linspace(-0.016, -0.004, 7), 0.003, 0.01]; V = np.c_[np.full(len(x), 0.02), 0 * x, 0 * x]; D = np.c_[x - 0.02, 0 * x, np.full(len(x), -0.002)]
    P = V + D; assert (P[:4, 2] > bent(x[:4])).all()      # planted: the straight way in stands out through the cover
    N = V + near._under(V, D, np.arange(len(x)), X, G, q, m); inside = x < 0; assert (N[inside, 2] < bent(N[inside, 0]) - 0.4 * near.UNDER_DEEP).all(), N[inside, 2] - bent(N[inside, 0]); assert np.allclose(N[~inside], P[~inside]) and np.abs(N - P).max() < 0.006


def test_the_skin_behind_a_shut_gill_slit_is_drawn_in_and_the_cover_stays(monkeypatch):
    """near._drawn: a slit that is all but shut has its two rims in one place, so which of them a point is nearer to says nothing: the clownfish's cover was drawn along and laid in under itself, and the
    body's skin came out through its lower edge as a row of teeth (27 Dec). The way along the skin tells the two sides apart."""
    from creature_maker.cage import near
    n = 13; x = np.linspace(-0.03, 0.03, n); y = np.linspace(0, 0.036, 7); up = np.array([[a, b + 1e-5, 0] for b in y for a in x]); low = np.array([[a, -b - 1e-5, 0] for b in y for a in x]); V = np.vstack([up, low]); k = len(up)
    q = [[r * n + c, r * n + c + 1, (r + 1) * n + c + 1, (r + 1) * n + c] for r in range(6) for c in range(n - 1)]; faces = q + [[k + a for a in f[::-1]] for f in q]; tags = ['body'] * len(faces); VN = np.tile([0, 0, 1.0], (len(V), 1))
    lip = k + np.arange(n); still = np.arange(n); D = np.zeros_like(V); D[lip] = [0, 0.012, 0]; M = near._drawn(V, VN, faces, tags, D, lip, still); row = lambda r, o: M[o + n * r:o + n * (r + 1), 1]
    assert np.abs(M[:k]).max() == 0 and row(1, k).min() > 0.004 and row(1, k).mean() > row(4, k).mean() > 0, (np.abs(M[:k]).max(), row(1, k))
    jitter = V.copy(); jitter[lip, 1] += 2e-5; M = near._drawn(jitter, VN, faces, tags, D, lip, still); assert np.abs(M[:k]).max() == 0 and row(1, k).min() > 0.004      # (the two rims a hair past each other: told by distance alone, all of the body's side stays and none of it is drawn)


def test_a_mouths_rim_is_cut_into_two_jaws_at_its_corners():
    """near._jaws: the rim's higher arc is the upper jaw's whatever the skin beside single vertices says; a rim that is not one loop keeps the guess."""
    from creature_maker.cage.near import _jaws
    n = 24; a = 2 * np.pi * np.arange(n) / n; ring = lambda r, x: np.c_[x + 0.02 * np.abs(np.cos(a)), 0.01 * r * np.sin(a), 0.02 * r * np.cos(a)]
    V = np.r_[ring(1.0, 0.0), ring(1.6, 0.01), ring(0.6, 0.03)]; q = lambda o: [[i, (i + 1) % n, o + (i + 1) % n, o + i] for i in range(n)]
    F = q(n) + q(2 * n); T = ['body'] * n + ['cavity'] * n; lip = np.arange(n); y = V[:n, 1]
    from creature_maker.mesh import SKIN_TAGS; T[:n] = [next(iter(SKIN_TAGS))] * n
    j = _jaws(V, F, T, lip, -np.ones(n)); assert (j[y > 1e-3] == 1).all() and (j[y < -1e-3] == -1).all()
    guess = -np.ones(n); m = 8; two = np.r_[lip, 3 * n + np.arange(m)]; W = np.r_[V, V[::3] + [0.5, 0, 0]]; o = 3 * n     # a second small opening beside the first
    F2 = F + [[o + i, o + (i + 1) % m, o + m + (i + 1) % m, o + m + i] for i in range(m)] + [[o + i, o + (i + 1) % m, o + 2 * m + (i + 1) % m, o + 2 * m + i] for i in range(m)]
    guess = -np.ones(n + m); assert _jaws(W, F2, T + [T[0]] * m + ['cavity'] * m, two, guess) is guess


def test_head_clips_run_front_to_back(tmp_path):
    """the strike's wave (head_clip): jaw, then throat, then gill covers; every clip starts and ends at rest with no jump, and its bones
    pose the cage as the stress test's gape and flare do. Planted: a puppet's mouth, all at once."""
    from creature_maker.record import adapt
    from creature_maker import rig, head_clip as H
    t = np.linspace(0, H.length('feed'), 2000); peak = lambda: [float(t[np.argmax(H.drive('feed', t)[d] > 0.999)]) for d in ('jaw', 'throat', 'cover')]
    a, b, c = peak(); assert a < b < c and H.drive('feed', b)['jaw'] < 0.98      # the mouth has begun to shut as the throat stands full
    for n in H.CLIPS:
        u = np.linspace(-0.01, H.length(n) + 0.01, 4001)
        for d, v in H.drive(n, u).items():
            assert v[0] == v[-1] == 0 and 0 <= v.min() and v.max() <= 1 and np.abs(np.diff(v, 2)).max() < 1e-3, (n, d)
    old = H.CLIPS['feed']; H.CLIPS['feed'] = dict(old, throat=old['jaw'], cover=old['jaw'])
    try: a, b, c = peak(); assert not a < b < c
    finally: H.CLIPS['feed'] = old
    out = str(tmp_path / 'beryx'); build(REC, out, res=64, dense_form=False, log=lambda *a: None)
    C = json.load(open(os.path.join(out, 'cage.json'))); V = np.load(os.path.join(out, 'cage.npz'))['V']; rec = adapt(REC, C.get('style'))
    bl = rig.bones(C, V, rec); W, _ = rig.weights(C, V, rec); R = H.reach(C, rec); P = lambda **d: H.pose(V, W, H.matrices(C, V, rec, bl, d))
    assert np.abs(P(jaw=R['jaw']) - rig.stress_pose(C, V, rec, 'gape', R['jaw'])).max() < 1e-9
    assert np.abs(P(cover=20) - rig.stress_pose(C, V, rec, 'flare', 20)).max() < 1e-9
    full = P(throat=R['throat']); assert V[:, 1].min() - 1e-9 <= full[:, 1].min() and (V - full)[:, 1].max() > 0.01      # the throat drops with the jaw shut
    up = P(skull=R['skull']); i = np.argmin(V[:, 0]); far = V[:, 0] > bl[2]['tail'][0]; assert up[i, 1] > V[i, 1] + 0.02 and np.abs(up[far] - V[far]).max() < 1e-6


def test_the_lower_lip_is_the_jaws_to_the_corner(tmp_path):
    """the lower lip lies on a stiff bone: opened, it keeps its shape (pose.CORNER_JAW). Planted: the corner shared half and half bends it."""
    from creature_maker.record import adapt
    from creature_maker import pose
    out = str(tmp_path / 'beryx'); build(REC, out, res=64, dense_form=False, log=lambda *a: None)
    C = json.load(open(os.path.join(out, 'cage.json'))); V = np.load(os.path.join(out, 'cage.npz'))['V']; rec = adapt(REC, C.get('style')); g = rec.get('gape_deg', 30.0)
    m0 = C['openings']['mouth_rows'][0]; lip = [m0[j] for j in range(len(m0) // 2, C['openings']['jr'], -1)]
    def bend():
        w = pose.jaw_weights(C, V, rec); d = V[lip] + w[lip][:, None] * (pose._turn(V[lip], C['openings']['jaw_joint'], g) - V[lip])
        return float(np.linalg.norm(d - pose._turn(V[lip], C['openings']['jaw_joint'], g), axis=1).max())
    now = bend(); q, l = pose.CORNER_JAW, pose.LOWER_BLEND; pose.CORNER_JAW, pose.LOWER_BLEND = 0.5, 1.0
    try: old = bend()
    finally: pose.CORNER_JAW, pose.LOWER_BLEND = q, l
    assert now < 0.003 and old > 1.5 * now, (now, old)


def test_a_fin_wears_its_rims_and_the_coats_band(tmp_path):
    """a fin's rims lie along its free edge from the edge inward, and a band of the coat that says so runs on over the fin that stands in it
    (clownfish: a black rim, a white band from the stalk on to the tail's foot). Planted: the same fin without either is one colour."""
    from creature_maker.record import adapt
    from creature_maker.fins import build_fins, _poly_sd
    from creature_maker.form import Form
    assert np.allclose(_poly_sd([[0, 0], [1, 0], [1, 1], [0, 1]], np.array([[0.5, 0.5], [2.0, 0.5], [0.5, 0.9]])), [-0.5, 1.0, -0.1])

    def tail(rims, band):
        raw = json.load(open(REC)); P = raw['record']['paint']; P.setdefault('fins', {})['caudal'] = dict(lab=[60, 40, 60], translucent=False, **(dict(rims=[dict(w=0.03, lab=[6, 0, 0])]) if rims else {}))
        P['marks'] = [dict(kind='grown', **{'class': 'bars'}, express='soft', spacing_SL=0.3, lab=[95, 0, 0], cells=dict(I=1.0), run_on=True,
                           prepattern=dict(bars_s=[0.95], bars_w=[0.1], outlines=[[[0.9, -3], [1.03, -3], [1.03, 3], [0.9, 3]]], lines_hold=1))] if band else []
        p = str(tmp_path / 'r.json'); json.dump(raw, open(p, 'w')); rec = adapt(p); form = Form(rec); f = build_fins(form, rec, str(tmp_path), tris_left=0)
        from PIL import Image
        A = np.asarray(Image.open(tmp_path / 'fin_base.png').convert('RGB'), float)[::-1]; uv = np.asarray(f['caudal']['UV'], float); (u0, v0), (u1, v1) = uv.min(0), uv.max(0); n = len(A)
        at = lambda t: A[int((v0 + t * (v1 - v0)) * n), int((u0 + 0.155 * (u1 - u0)) * n)]
        return at(0.98), at(0.6), at(0.12)
    edge, mid, foot = tail(True, True); assert edge.max() < 60 and mid[0] > 1.5 * mid[2] and foot.min() > 150, (edge, mid, foot)
    edge, mid, foot = tail(False, False); assert edge[0] > 100 and foot[0] > 1.3 * foot[2], (edge, mid, foot)


def test_a_green_skin_is_no_green_lamp():
    """a strong pigment goes toward the purest colour a skin of its hue can have (Pointer 1980), not toward the screen's: a wrasse's green flank came out as a neon lime (L* 88 is the
    screen's green, 65 to 70 the greenest leaf). The warm hues, where the two agree, stay as they were."""
    from creature_maker.ao_style import cusp, develop, lab, lab_rgb, PROFILES
    O = PROFILES['nemo']['own']; dev = lambda L: lab(develop(lab_rgb(L), O['dark'], O['sat'], O['L_max'], None, O['vivid'], O['vivid_c'], None, O['cast']))
    assert all(60 < cusp(h)[0] < 72 and cusp(h)[1] > 60 for h in (135, 145)) and cusp(200)[0] < 60 and cusp(245)[0] < 60
    assert abs(cusp(80)[0] - 79) < 1.5 and abs(cusp(55)[0] - 63) < 3 and abs(cusp(100)[0] - 94) < 1.5
    green = dev([54, -30, 30]); assert 55 < green[0] < 70 and 45 < np.hypot(*green[1:]) < 85, green      # rich, and still a skin
    h = np.arange(0, 360, 1.0); assert np.abs(np.diff([cusp(v)[0] for v in h])).max() < 6                # (no step from hue to hue)


def test_a_tails_lobes_wear_their_own_bands(tmp_path):
    """bands along the outermost ray (paint.fins.<fin>.lead) run down both lobes of a tail, side by side from its front edge inward, and leave the middle alone (moon wrasse:
    a blue edge, then red, round the yellow moon). Planted: the same tail without them is one colour across."""
    from creature_maker.record import adapt
    from creature_maker.fins import build_fins
    from creature_maker.form import Form
    from PIL import Image

    def tail(lead):
        raw = json.load(open(REC)); raw['record']['paint'].setdefault('fins', {})['caudal'] = dict(lab=[85, -10, 75], translucent=False, **(dict(lead=[dict(w=0.012, lab=[45, 0, -50]), dict(w=0.03, lab=[45, 55, 30])]) if lead else {})); raw['record']['paint']['marks'] = []
        p = str(tmp_path / 'r.json'); json.dump(raw, open(p, 'w')); rec = adapt(p); form = Form(rec); f = build_fins(form, rec, str(tmp_path), tris_left=0)['caudal']
        A = np.asarray(Image.open(tmp_path / 'fin_base.png').convert('RGB'), float)[::-1]; uv = np.asarray(f['UV'], float); (u0, v0), (u1, v1) = uv.min(0), uv.max(0); n = len(A); row = A[int((v0 + 0.6 * (v1 - v0)) * n), int(u0 * n) + 2:int(u1 * n) - 2]
        return row, lambda c: c[:, 2] > c[:, 0] + 40, lambda c: (c[:, 0] > c[:, 1] + 60) & (c[:, 0] > c[:, 2] + 30), lambda c: (c[:, 1] > c[:, 2] + 50) & (c[:, 0] < c[:, 1] + 60)
    row, blue, red, yellow = tail(True); n = len(row); edge = max(2, n // 100); mid = row[2 * n // 5:3 * n // 5]
    assert blue(row[:edge]).all() and blue(row[-edge:]).all() and yellow(mid).mean() > 0.95 and red(row[:n // 3]).mean() > 0.1 and red(row[-n // 3:]).mean() > 0.1
    row, blue, red, yellow = tail(False); assert not blue(row).any() and not red(row).any() and yellow(row).mean() > 0.95


def test_a_band_that_runs_past_the_stalk_keeps_its_height(tmp_path):
    """a traced band's rear edge, straight on the photo, is straight on the tail: no height is read off the skin where it closes inside the fin
    (a clownfish's tail band ended in a W, 23 Dec). Planted: the heights read off the closing end itself."""
    from creature_maker.record import adapt
    from creature_maker.fins import _run_on, TAIL_TIP, TAIL_ROOT_DEPTH
    from creature_maker.form import Form
    raw = json.load(open(REC)); h = np.linspace(-1, 1, 9)
    raw['record']['paint']['marks'] = [dict(kind='grown', **{'class': 'bars'}, express='soft', spacing_SL=0.3, lab=[95, 0, 0], cells=dict(I=1.0), run_on=True,
                                            prepattern=dict(bars_s=[0.95], bars_w=[0.1], outlines=[[[0.9, 1], [0.9, -1]] + [[x, y] for x, y in zip(0.994 + 0.03 * h ** 2, h)]], lines_hold=1))]
    p = str(tmp_path / 'r.json'); json.dump(raw, open(p, 'w')); rec = adapt(p); form = Form(rec); O = _run_on(rec)[0][0](form)
    # (the outline comes back as a dense smooth ring: its rear edge lies between its two rearmost corners, read at nine places as it was given)
    mid = O[:, 1].mean(); lo, hi = [np.nonzero(m)[0][np.argmax(O[m, 0])] for m in (O[:, 1] < mid, O[:, 1] > mid)]; O = O[np.linspace(*sorted((lo, hi)), 9).astype(int)]
    root = form.XEND - TAIL_TIP - TAIL_ROOT_DEPTH; half = float(form.TOP(root) - form.BOT(root)) / 2
    even = lambda y: np.diff(y)[1:-1].min() / np.diff(y)[1:-1].max()
    assert abs(np.ptp(O[:, 1]) / 2 - half) < 0.1 * half and even(O[:, 1]) > 0.7, (np.ptp(O[:, 1]) / 2, half, O[:, 1])
    x = np.clip(O[:, 0], 0, form.XEND - 0.002); own = form.sec(x)[0] + h * (form.TOP(x) - form.BOT(x)) / 2; assert not (abs(np.ptp(own) / 2 - half) < 0.1 * half and even(own) > 0.7), own


def test_a_light_organ_lies_on_the_cheek_and_a_black_fish_stays_black():
    """record.light_organ (flashlight fish): a shut dome on each cheek, standing `proud` of the skin at its middle, its edge under the skin, both
    sides mirror twins; a fish without one has none; an outline off the fish is refused. A black fish is not developed to a white belly."""
    import copy
    from creature_maker import light_organ as LO, ao_style as S
    from creature_maker.record import adapt
    from creature_maker.form import Form
    from creature_maker.chart import Chart
    from creature_maker.cage import build_cage
    rec = adapt(REC); assert LO.build(rec, np.zeros((3, 3)), [(0, 1, 2)]) == []
    f = Form(rec); B = build_cage(f, Chart(f), rec); V = np.asarray(B.V, float); F = np.array([(q[0], q[k], q[k + 1]) for q in B.mesh.faces for k in range(1, len(q) - 1)])
    side = V[(V[:, 2] > 0)]; u = V[:, 0].min() + 0.22 * np.ptp(V[:, 0]); y = np.median(side[np.abs(side[:, 0] - u) < 0.03][:, 1])
    a = np.linspace(0, 2 * np.pi, 12, endpoint=False); r2 = copy.deepcopy(rec); r2['light_organ'] = dict(outline=np.c_[u + 0.03 * np.cos(a), y + 0.012 * np.sin(a)].tolist(), proud=0.006, lab=[90, 0, 10], glow='#5fe0ff')
    for n in ('near', 'far'):
        L, R = LO.build(r2, V, B.mesh.faces, n); X = L['V']; stand = X[:, 2] - LO.skin_z(V, F, X[:, :2]); m = LO.EDGE_N[n]
        assert np.allclose(L['V'] * [1, 1, -1], R['V']) and stand[-1] > 0.0055 and np.nanmedian(stand[:m]) < 0.0005 and L['c'][2] > 0, (n, stand)
        g = np.array([(q[0], q[k], q[k + 1]) for q in L['F'] for k in range(1, len(q) - 1)]); N = np.cross(X[g[:, 1]] - X[g[:, 0]], X[g[:, 2]] - X[g[:, 0]]); assert (N[:, 2] > 0).all()      # it faces out
    r2['light_organ']['outline'] = [[9, 9], [9.1, 9], [9.1, 9.1]]
    try: LO.build(r2, V, B.mesh.faces); assert False, 'an organ off the fish was taken'
    except ValueError: pass
    O = S.PROFILES['nemo']['own']; grey = lambda v: dict(belly=[v, v, v]); assert S.exposure(grey(0.02), O) == O['dark'] and S.exposure(grey(0.3), O) > O['dark']


def test_style_hue_turns_the_pigment_and_leaves_pale_skin():
    """record.style hue_deg (the snapper's lemon to gold) turns a strong pigment's hue by that many degrees at the same lightness; a pale belly keeps its colour."""
    from creature_maker import ao_style as S
    from creature_maker.record import adapt
    def coat(h):
        r = adapt(REC, dict(hue_deg=h)); P = r['paint']; P['back'] = S.lab_rgb(np.array([55.0, -2.0, 50.0])).tolist(); P['belly'] = S.lab_rgb(np.array([75.0, 1.0, 3.0])).tolist(); S.own_colours(r, S.PROFILES['nemo']); return S.lab(P['back']), S.lab(P['belly'])
    (b0, w0), (b1, w1) = coat(0.0), coat(-8.0); hue = lambda L: np.degrees(np.arctan2(L[2], L[1]))
    assert abs(hue(b1) - hue(b0) + 8) < 1.5 and abs(b1[0] - b0[0]) < 1.5 and np.abs(w1 - w0).max() < 1.0, (b0, b1, w0, w1)


def test_a_silver_white_species_keeps_its_cool_white():
    """record.style cream: the share of the style's warm white a species' pale skin takes (default 1, a snapper's belly); a sergeant major's silver flank takes less. Its strong pigments stay as they are."""
    from creature_maker import ao_style as S
    from creature_maker.record import adapt
    def coat(k):
        r = adapt(REC, dict(cream=k) if k is not None else {}); P = r['paint']; P['back'] = S.lab_rgb(np.array([80.0, -8.0, 70.0])).tolist(); P['belly'] = S.lab_rgb(np.array([82.0, -2.0, -4.0])).tolist(); S.own_colours(r, S.PROFILES['nemo']); return S.lab(P['back']), S.lab(P['belly'])
    (b, w), (b1, w1), (b2, w2) = coat(None), coat(1.0), coat(0.2)
    assert np.abs(w - w1).max() < 0.1 and 5.5 < w[2] < 8.0 and 0.5 < w2[2] < 2.5 and abs(w2[0] - w[0]) < 1.5 and np.abs(b2 - b).max() < 0.1, (w, w1, w2, b, b2)


def test_a_side_fins_last_ray_leaves_its_base_backwards():
    """a paired fin's lowest ray stands LAST_STAND or more off the root row and leaves its head steeper still (fins.fan_grid): root and last ray are
    a corner, not one straight cut. No column folds. Planted: the straight last ray before."""
    from creature_maker import fins as N
    base = np.c_[np.zeros(40), np.linspace(0, -0.08, 40)]; O = np.vstack([np.linspace([0, 0], [0.24, 0.09], 40), np.linspace([0.24, 0.09], [0.073, -0.102], 60)[1:], np.linspace([0.073, -0.102], [0, -0.08], 20)[1:]])
    def angle(fault=None, r=1):
        G = N.fan_grid(base, O, 16, np.linspace(0, 1, 13), fault)[0]; assert not N.folded(G).any(); d = G[r, -1] - G[0, -1]; return float(np.degrees(np.arccos(np.clip(d @ [0, -1] / np.linalg.norm(d), -1, 1))))
    leave, end = angle(), angle(r=-1); assert end >= N.LAST_STAND - 1 and leave > end + 8 and angle('straightlast') < end + 1, (leave, end)


def test_a_black_fish_is_painted_black_all_over():
    """the coat as it is painted (ao_style.ground, fin_colour), not only the palette: a black fish's belly and fins stay black (the first flashlight
    fish came out with a white belly: the mirror's least brightness). Planted: a pale-bellied fish keeps its white belly."""
    from creature_maker import ao_style as S
    from creature_maker.record import adapt
    def painted(L):
        r = adapt(REC); P = r['paint']; st = dict(S.PROFILES['nemo'])
        for k in ('back', 'flank', 'belly'): P[k] = S.lab_rgb(np.array([L if k == 'belly' else 15.0, 1.0, -4.0])).tolist()
        S.own_colours(r, st); col, _, _ = S.ground(P, st, np.array([0.8, -0.9]), np.array([1.0, 0.0])); return S.lab(col[0])[0], S.lab(col[1])[0], S.lab(np.asarray(S.fin_colour(S.lab_rgb(np.array([17.0, 1.0, -8.0])), st)))[0]
    assert max(painted(20.0)) < 26 and painted(70.0)[1] > 70, (painted(20.0), painted(70.0))


def test_the_side_fins_fleshy_base_swells_gently_out_of_the_flank(monkeypatch):
    """form.LOBE_SLOPE: the trevally's base rose as a ramp of 27 deg, whose upper face stood in the sun as a pale patch over the fin's root (23 Dec)."""
    from creature_maker import form as FM
    from creature_maker.record import adapt
    from creature_maker.form import Form
    rec = adapt(REC); steep = lambda: (lambda L: 1.5 * L['step'] / L['ridge'])(Form(rec).fin_lobe(rec))
    assert steep() <= FM.LOBE_SLOPE + 1e-6
    monkeypatch.setattr(FM, 'LOBE_SLOPE', 9.0); assert steep() > 0.25        # planted: the ramp as it was


def test_a_grey_bone_on_grey_skin_is_no_plate():
    """ao_style.apply_record: a head region parts from the skin round it or it is not painted (the trevally's greenish gill cover, 23 Dec)."""
    from creature_maker import ao_style as A
    lin = lambda *L: A.lab_rgb(np.array(L, float)).tolist(); paint = dict(back=lin(45, 0, 8), flank=lin(60, 0, 2), belly=lin(72, 0, 0), fin=lin(50, 0, 5), fins={}, line=0.0, soft=0.5, silvery=True, grown=[],
        regions={'gill cover': dict(rgb=lin(64, -5, 0), soft=0.03), 'head': dict(rgb=lin(50, 5, 30), soft=0.03), 'preopercle': dict(rgb=lin(20, 0, 0), soft=0.03)})
    r = A.apply_record(dict(paint=paint, SL_mm=500.0), A.profile('nemo')); assert set(r['paint']['regions']) == {'head', 'preopercle'}


def test_the_throat_passes_between_big_low_eyes(tmp_path, monkeypatch):
    """a fish with a big low eye right behind its mouth: its throat runs between the eyes, clear of their sockets, tall enough for the palate to come down into it (cage/mouth.py oval). Planted: always
    under the eyes, as it was: a sergeant major's throat was 0.6 % SL tall, the palate came through its floor at 15 degrees of gape and its mouth was held to a crack (24 Dec)."""
    from creature_maker.cage import mouth as M
    class F:      # a plain head: half height 0.09, half width 0.05
        XEND = 1.0; TOP = staticmethod(lambda x: 0.09); BOT = staticmethod(lambda x: -0.09); sec = staticmethod(lambda x: (0.0, 0.09, 0.05)); z_on = staticmethod(lambda x, y: np.full(len(x), 0.055))
    tall = lambda x: M.throat_room(F, x, -0.02, 0.12, 0.014, 0.042, 0.055 - M.SOCKET * 0.042)
    h, w = tall(0.12); assert h > 0.02 and w <= 0.055 - M.SOCKET * 0.042 and tall(0.3)[1] == 0.48 * 0.05
    monkeypatch.setattr(M, 'BELOW_EYES', True); assert tall(0.12)[0] < 0.003
