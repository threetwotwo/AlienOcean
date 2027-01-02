"""Stage 8, EXPORT (Blender Python, bpy): cage + form -> Blender bake (selected-to-active, MikkTSpace normal + AO) -> interior slot,
rig (spine, jaw, gill covers), clips (swim_loop, breathe_loop, gape, flare), swim extras, LODs (meshoptimizer), collision (CoACD) ->
fish_near.glb, fish.glb, fish_LOD1.glb, fish_LOD2.glb + glb_stats.json + renders.
Usage: python -m creature_maker glb OUTDIR --record RECORD.json [--res 2048] [--views] [--wire] [--form] [--samples N]
"""
import bpy, bmesh, json, sys, os, math
import numpy as np
from mathutils import Vector, Matrix
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))   # the maker root: creature_maker
from creature_maker import rig as RIG, swim_clip, collision, glbpatch
from creature_maker.record import adapt
from creature_maker.shape import load
from creature_maker.blender import interior, lights, rigging, lods as LODS

OUT = sys.argv[1]; C = json.load(open(os.path.join(OUT, 'cage.json'))); Z = np.load(os.path.join(OUT, 'cage.npz'))
S = C['SL_mm'] / 1000.0
from creature_maker import ao_style
LK = ao_style.from_cage(C)    # the AO_STYLE candidate the build drew (cage.json 'ao_style'); None = today's export, unchanged
def B(p): return Vector((p[0] * S, -p[2] * S, p[1] * S))     # record (x fwd-to-tail, y up, z left) -> Blender Z-up, metres

bpy.ops.wm.read_factory_settings(use_empty=True)
scn = bpy.context.scene

def image(name, path, non_color=False):
    im = bpy.data.images.load(os.path.join(OUT, path)); im.name = name
    if non_color: im.colorspace_settings.name = 'Non-Color'
    return im

def pbr(name, base, normal=None, orm=None, alpha=False, two_sided=False, blend=False):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; bs = nt.nodes['Principled BSDF']
    tb = nt.nodes.new('ShaderNodeTexImage'); tb.image = base; nt.links.new(tb.outputs['Color'], bs.inputs['Base Color'])
    if alpha == 'blend':
        # alpha BLEND: the fin membrane is a thin film between opaque rays (fins.FIN_SEE); the outline is cut by alpha 0. The exporter
        # writes alphaMode BLEND for the texture's alpha wired straight in with the blended render method
        nt.links.new(tb.outputs['Alpha'], bs.inputs['Alpha'])
        try: m.surface_render_method = 'BLENDED'
        except Exception: pass
        if hasattr(m, 'blend_method'):
            try: m.blend_method = 'BLEND'
            except Exception: pass
    elif alpha:
        # alpha MASK (clip at 0.5): the exporter writes alphaMode MASK for 1 - (alpha < cutoff); no sorting in schools
        lt = nt.nodes.new('ShaderNodeMath'); lt.operation = 'LESS_THAN'; lt.inputs[1].default_value = 0.5
        sb = nt.nodes.new('ShaderNodeMath'); sb.operation = 'SUBTRACT'; sb.inputs[0].default_value = 1.0
        nt.links.new(tb.outputs['Alpha'], lt.inputs[0]); nt.links.new(lt.outputs[0], sb.inputs[1]); nt.links.new(sb.outputs[0], bs.inputs['Alpha'])
        m.blend_method = 'CLIP' if hasattr(m, 'blend_method') else None
        try: m.surface_render_method = 'DITHERED'
        except Exception: pass
    if blend:      # alpha BLEND from the base map's alpha (a clear layer over what lies under it)
        nt.links.new(tb.outputs['Alpha'], bs.inputs['Alpha'])
        try: m.surface_render_method = 'BLENDED'
        except Exception: m.blend_method = 'BLEND'
    if normal:
        tn = nt.nodes.new('ShaderNodeTexImage'); tn.image = normal
        nm = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(tn.outputs['Color'], nm.inputs['Color']); nt.links.new(nm.outputs['Normal'], bs.inputs['Normal'])
    if orm:
        to = nt.nodes.new('ShaderNodeTexImage'); to.image = orm
        sp = nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(to.outputs['Color'], sp.inputs['Color'])
        nt.links.new(sp.outputs['Green'], bs.inputs['Roughness']); nt.links.new(sp.outputs['Blue'], bs.inputs['Metallic'])
        # glTF exporter takes occlusion from a 'glTF Material Output' group; AO is R of the same ORM texture (occlusionTexture)
        g = bpy.data.node_groups.get('glTF Material Output')
        if g is None:
            g = bpy.data.node_groups.new('glTF Material Output', 'ShaderNodeTree')
            g.interface.new_socket('Occlusion', in_out='INPUT', socket_type='NodeSocketFloat')
        gn = nt.nodes.new('ShaderNodeGroup'); gn.node_tree = g; nt.links.new(sp.outputs['Red'], gn.inputs['Occlusion'])
    m.use_backface_culling = not two_sided
    return m

from PIL import Image as _PI
RES = int(sys.argv[sys.argv.index('--res') + 1]) if '--res' in sys.argv else _PI.open(os.path.join(OUT, 'body_base.png')).size[0]  # match the cage maps
FIN_FILES = ('fin_base.png', 'fin_normal.png')
if LK:   # H1: the fin atlas at the style's texel density (copies beside the full-res atlas, which the checks and far atlas read)
    _FRn = _PI.open(os.path.join(OUT, 'fin_base.png')).size[0]; _fs = ao_style.fin_size(C, _FRn, LK)
    _fv = np.asarray(_PI.open(os.path.join(OUT, 'fin_base.png')).convert('RGBA'))[..., 3] > 0
    FIN_FILES = ('fin_base_ao.png', 'fin_normal_ao.png')
    ao_style.resample(os.path.join(OUT, 'fin_base.png'), (_fs, _fs), _fv, os.path.join(OUT, FIN_FILES[0]))
    ao_style.resample(os.path.join(OUT, 'fin_normal.png'), (_fs, _fs), _fv, os.path.join(OUT, FIN_FILES[1]))
    if os.path.exists(os.path.join(OUT, 'fin_orm.png')): FIN_FILES += ('fin_orm_ao.png',); ao_style.resample(os.path.join(OUT, 'fin_orm.png'), (_fs, _fs), _fv, os.path.join(OUT, FIN_FILES[2]))
fin_m = pbr('fins', image('fin_base', FIN_FILES[0]), image('fin_normal', FIN_FILES[1], True), *([image('fin_orm', FIN_FILES[2], True)] if len(FIN_FILES) > 2 else []), alpha='blend', two_sided=True)
fin_m.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = LK['fin']['rough'] if LK else 0.5
# no KHR_materials_transmission on fins: Godot's importer ignores it. A single-sheet fin with no light through it goes black on its
# shaded side, so a pair of mirrored fins reads as one dark and one pale (r12 pelvics, 28 Nov). The fin material carries its
# translucency as data instead (material extras alien_ocean.backlight), and every engine-side consumer applies it as backlight.
FIN_BACKLIGHT = 0.45      # DEFAULT: light through the membrane, share of the fin's own base colour (0.4-0.5 reads as a lit membrane)
if LK: FIN_BACKLIGHT = LK['fin']['backlight']
FIN_WEB = max(LK['fin'].get('see_dense', 0), LK['fin']['see']) if LK else 0.4      # the light the thinnest of the skin between the rays lets through (fins.py film): the map's alpha says where
_fb = np.asarray(_PI.open(os.path.join(OUT, 'fin_base.png')).convert('RGBA'), float) / 255.0
_fa = _fb[..., 3] > 0.25
FIN_RGB = [round(float(c), 4) for c in (_fb[..., :3][_fa].mean(0) if _fa.any() else _fb[..., :3].reshape(-1, 3).mean(0))]
MAT_X = {'fins': {'alien_ocean': dict(backlight=dict(share=FIN_BACKLIGHT, web=FIN_WEB, rgb=[round(FIN_BACKLIGHT * c, 4) for c in FIN_RGB], cull='disabled',
                                               rule='thin membrane: backlight = share x mean fin base colour (sRGB), both faces drawn'))},
         # Structure rule: inside the head the only light is what comes in by the mouth, and the lining's colour and occlusion map
         # already carry it (blender/interior.py). An engine lights the lining with its lamps as if the head were glass (its shadow
         # map is coarser than the mouth), so through the closed lips' gap the throat's far wall showed one flat dark or pink block
         # per face, shaded 4-128 on a texture that is one colour there (export r14 front). The lining is lit by ambient light only.
         'interior': {'alien_ocean': dict(lighting=dict(direct=False, specular=0.0,
                                                        rule='inside the head: ambient light only (no lamps, no reflections), occlusion map kept'))}}
_OWN = json.load(open(os.path.join(OUT, 'coat_stats.json'))).get('own')
# Two kinds of fish keep their marks where the species has them, and vary in colour and build alone. A shell of plates: a spot sits in the middle of its bone, it cannot lie a little aside from fish to fish
# (and moved, the spots on a broad flat back were cut at the middle line, where the two flanks' maps end). Horns: they lie on the map in strips of their own, so it has no one run along the fish: bent as if it
# had, a cowfish's skin was torn at the feet of its hind horns.
_marks = lambda q: ((q.get('record', q).get('paint') or {}).get('marks') or [])
if _OWN and (any(h_.get('laid') for h_ in C.get('horns') or []) or '--record' in sys.argv and any(m_.get('plates') for m_ in _marks(json.load(open(sys.argv[sys.argv.index('--record') + 1]))))): _OWN.pop('uv_BL', None)
if LK:    # the style rides in the materials' extras, so an engine draws the candidate's own light model (school shader) from the asset itself
    for _mn in ('body', 'fins', 'interior'):    # (the far LODs' materials take it where they are made, below; the eyes after their own extras)
        MAT_X.setdefault(_mn, {}).setdefault('alien_ocean', {})['style'] = LK['name']
        if C.get('ao_coat') and _mn != 'interior': MAT_X[_mn]['alien_ocean']['coat'] = C['ao_coat']      # 'pigment': no mirror (ao_style.own_colours)
        if C.get('ao_wet') is not None and _mn != 'interior': MAT_X[_mn]['alien_ocean']['wet'] = C['ao_wet']      # how much of the wet film it wears close by (record paint.ground.wet)
        if _OWN and _mn != 'interior': MAT_X[_mn]['alien_ocean']['own'] = _OWN      # what gives every fish its own coat (coat/skin.py own_range, engine fish/individual.gd)
        if C.get('ao_fins') and _mn.startswith('fins'): MAT_X[_mn]['alien_ocean']['coat'] = C['ao_fins']      # a silver fish's coloured fins are pigment too

def mesh_obj(name, verts, faces, uvs, mat, smooth=True, normals=None):
    me = bpy.data.meshes.new(name); me.from_pydata([B(v) for v in verts], [], faces); me.update()
    uvl = me.uv_layers.new(name='UV0')
    for poly, fuv in zip(me.polygons, uvs):
        for li, uv in zip(poly.loop_indices, fuv): uvl.data[li].uv = (uv[0], uv[1])
    for p in me.polygons: p.use_smooth = smooth
    if normals is not None:       # the normals a part's maps were drawn against (eye shells), one a vertex
        me.normals_split_custom_set_from_vertices([tuple(B(v).normalized()) for v in normals])
    me.materials.append(mat); ob = bpy.data.objects.new(name, me); scn.collection.objects.link(ob); return ob

V = Z['V']
if os.environ.get('CREATURE_PLANT_BAKE_FAULT', '') == 'eye_patch_kept_out_of_the_bake':
    # tests only: 0.7.0's first head round put back, to show EY8 catches it. The loop behind the tissue's crest is a plate's gap,
    # sunk down the socket (a form of the cage's own), it and the crest's loop are sharp, and the bake is kept off every face that
    # touches the sunk loop (SUNK below): the skin round the eye is shaded as the cage, flat and darker, with the patch's outline
    from creature_maker.cage import plates as _plt
    V = V.copy(); C.setdefault('sink', []); C.setdefault('sharp', [])
    for _e, _rg in zip(C['eyes'], C['openings']['eye_rings']):
        V[_rg[2]] -= _plt.GAP_D * np.asarray(_e['n'], float); C['sink'] += list(_rg[2])
        for _r in (_rg[2], _rg[3]): C['sharp'] += [[int(a_), int(b_)] for a_, b_ in zip(_r, _r[1:] + _r[:1])]
# ---------------------------------------------------------------- BAKE: the professional step, in Blender's own tangent frame
tmp_m = bpy.data.materials.new('bake_tmp'); tmp_m.use_nodes = True
body = mesh_obj('body', V, C['faces'], C['uv'], tmp_m)
INT_IDX, INT_SKIP = interior.slot(body, C)     # interior faces off the skin's bake target before anything is baked
# orbit linings (the tuck ring of each eye patch) turn into the socket and lie inside the form by design, up to 1.6 % SL deep,
# further than the bake cage reaches out: their rays start inside the solid and hit the form's far side from behind. They do not
# sample the form: they wait on the throwaway slot too, and take a flat tangent normal (the cage's own shading) and the rim's AO.
_tuck = set(v for rings in C['openings']['eye_rings'] for v in rings[-1])
LINING = [k for k, (f, t) in enumerate(zip(C['faces'], C['ftag'])) if t == 'eye' and _tuck & set(f)]
# the skin's shading stops where the skin does: the edges between a skin face and an interior face (the lip rolls, the gill
# slits' lips) are sharp, so a lip vertex takes its normal from the skin faces only. Averaged with the lining, which turns
# inward there, the lip normals leaned up to 90 deg into the opening and the bake wrote the opposite lean over every skin face
# that touches a lip: one large face at the corner of the gill slit carried most of the map's steepest texels and all but one
# of its specks (export r5). The eye rims are such edges too (skin face / orbit lining): up to 0.6.x they were smooth, and the
# skin round every eye carried the counter-lean as streaks of highlight at the socket's edge (ceiling scores 4 Dec, E-e).
_ln = _ln_all = set(LINING); _ek = {}
for _p in body.data.polygons:
    for _k in _p.edge_keys: _ek.setdefault(_k, set()).add(1 if C['ftag'][_p.index] in interior.INNER else 2 if _p.index in _ln else 0)
_plant = os.environ.get('CREATURE_PLANT_BAKE_FAULT', '')
_soft = dict(lips_shaded_with_lining={0, 1}, eye_rims_shaded_with_lining={0, 2}).get(_plant)     # tests only: the lean back, to show P6 catches it
for _e in body.data.edges: _e.use_edge_sharp = len(_c := _ek.get(tuple(sorted(_e.vertices)), ())) == 2 and set(_c) != _soft
# ... and at the cage's own sharp edges: the rows on a bone plate's free margin, its bevel and the gap under it, the fold behind
# the lips (cage/plates.py: three planes with two crisp lines between them; shaded smooth the planes were one soft swell)
_sh = set(tuple(sorted(_e)) for _e in C.get('sharp', []))
for _e in body.data.edges:
    if tuple(sorted(_e.vertices)) in _sh: _e.use_edge_sharp = True
for k in LINING: body.data.polygons[k].material_index = INT_IDX
PLANT = os.environ.get('CREATURE_PLANT_BAKE_FAULT', '')   # tests only: puts the 0.3.0 fault back, to show P6 catches it
_inner = [k for k, t in enumerate(C['ftag']) if t in interior.INNER]
if PLANT == 'interior_on_skin':
    for k in _inner: body.data.polygons[k].material_index = 0
Fm = np.load(os.path.join(OUT, 'form_mc.npz'))
me = bpy.data.meshes.new('form'); me.from_pydata([B(v) for v in Fm['V']], [], Fm['F'].tolist()); me.update()
for p_ in me.polygons: p_.use_smooth = True
if PLANT != 'form_shaded_by_its_triangles': me.normals_split_custom_set_from_vertices([tuple(B(v).normalized()) for v in Fm['N']])     # the form's own normal, not its cells'
form = bpy.data.objects.new('form', me); scn.collection.objects.link(form)
scn.render.engine = 'CYCLES'; scn.cycles.device = 'CPU'; scn.cycles.samples = 64
def bake(kind, img):
    nt = tmp_m.node_tree; tn = nt.nodes.new('ShaderNodeTexImage'); tn.image = img; nt.nodes.active = tn
    for o in scn.objects: o.select_set(False)
    form.select_set(True); body.select_set(True); bpy.context.view_layer.objects.active = body
    bpy.ops.object.bake(type=kind, use_selected_to_active=True, cage_extrusion=0.012 * S, max_ray_distance=0.03 * S,
                        normal_space='TANGENT', margin=16, use_clear=True)
    return np.array(img.pixels[:], np.float32).reshape(RES, RES, 4)
import time as _t_mod; t0 = _t_mod.time()
imn = bpy.data.images.new('bake_n', RES, RES, float_buffer=True); imn.colorspace_settings.name = 'Non-Color'
NB_ = bake('NORMAL', imn)[..., :3] * 2 - 1
ima = bpy.data.images.new('bake_ao', RES, RES, float_buffer=True); ima.colorspace_settings.name = 'Non-Color'
scn.cycles.samples = 32; AO = bake('AO', ima)[..., 0]
bake_s = round(_t_mod.time() - t0, 1)
for k in LINING: body.data.polygons[k].material_index = 0
for k in _inner: body.data.polygons[k].material_index = INT_IDX
# the cage's sunk rows (C['sink']: the gap under a plate's edge, a nostril's floor) are forms of the cage's own that the dense
# form does not have: a bake of the form over them would shade them shut. Their faces keep a flat tangent normal (the cage's
# own shading) and stand in the shade of their depth (SINK_AO)
SINK_AO = 0.55    # DEFAULT: occlusion on a sunk row's floor, as a share of the baked one (a gap 0.25 % SL deep under an edge: the thin dark line); it runs out up the walls (maps.sunk_shade)
_snk = set(C.get('sink', [])); SUNK = [k for k, (f, t) in enumerate(zip(C['faces'], C['ftag'])) if t in ('body', 'eye', 'mouth') and _snk & set(f)]
# ... and so are the walls under the plates' edges (C['walls'], cage/plates.edge): the cage stands the edge up EDGE_W 0.3 % SL wide,
# the dense form cannot (its bevel is 0.4 to 1.1 % SL wide, checks FM2). Baked over the wall and the plate's flat top beside it the
# form's bevel was the cage's shape a second time (tilted up to 58 deg: snapper P6 1st percentile 0.804 -> 0.793). Their faces keep a
# flat tangent normal and their baked occlusion (P6_wall_z_p10)
_wal = set(C.get('walls', [])) if PLANT != 'plate_walls_baked' else set()       # tests only: the walls baked from the form again
WALL = [k for k, (f, t) in enumerate(zip(C['faces'], C['ftag'])) if t in ('body', 'eye', 'mouth') and _wal & set(f)]
# ... and so is the lip's roll into the mouth: the ring of skin faces on the cavity lining's rim. The rim loop is the lining's and is
# not snapped (finish.snap_to_form), so these faces lie up to 0.5 % SL inside the form, and baked they carried the outer lip's
# normals tilted 20-40 deg: the upper lip band shading lighter than the snout and the glare on the lower lip (export PR #277's
# Godot read, 5 Dec; grouper, snapper, damsel). Their faces keep a flat tangent normal (the cage's own roll) and the baked occlusion
_cav = set(v for f, t in zip(C['faces'], C['ftag']) if t == 'cavity' for v in f) if PLANT != 'lip_roll_baked' else set()   # tests only: baked again
# on the rim's half of the ring, and hand over to the bake evenly on the other half (cut off at the loop, the two normals met in a step along
# the texels' stairs: a second ragged line round the upper lip, 22 Dec)
ROLL = [k for k, (f, t) in enumerate(zip(C['faces'], C['ftag'])) if t in ('body', 'eye', 'mouth') and _cav & set(f)]
if LINING or SUNK or WALL or ROLL:
    from scipy.ndimage import distance_transform_edt
    from creature_maker.maps import raster, sunk_shade
    _sk = [k for k, t in enumerate(C['ftag']) if t in ('body', 'eye', 'mouth', 'cap')]; _ln = set(LINING); _sn = set(SUNK) - _ln
    _F = raster([C['faces'][k] for k in _sk], [np.array(C['uv'][k]) for k in _sk], V, Z['VN'], RES)[3]     # face per texel, Blender's row order
    _lin = np.isin(_F, [i for i, k in enumerate(_sk) if k in _ln]); _src = (_F >= 0) & ~_lin
    if LINING:
        _iy, _ix = distance_transform_edt(~_src, return_distances=False, return_indices=True)
        NB_[_lin] = (0.0, 0.0, 1.0); AO[_lin] = AO[_iy[_lin], _ix[_lin]]
    _sun = np.isin(_F, [i for i, k in enumerate(_sk) if k in _sn])
    NB_[_sun] = (0.0, 0.0, 1.0)
    if _sn: AO = AO * sunk_shade([C['faces'][k] for k in SUNK if k in _sn], [np.array(C['uv'][k]) for k in SUNK if k in _sn], len(V), _snk, RES, SINK_AO)
    _wl = set(WALL) - _ln - _sn
    if _wl: NB_[np.isin(_F, [i for i, k in enumerate(_sk) if k in _wl])] = (0.0, 0.0, 1.0)
    _ro = [k for k in ROLL if k not in _ln and k not in _sn and k not in _wl]
    if _ro:
        _rim = np.zeros(np.shape(V)); _rim[sorted(_cav)] = 1.0; _w = raster([C['faces'][k] for k in _ro], [np.array(C['uv'][k]) for k in _ro], _rim, Z['VN'], RES)[0][..., :1]
        _w = np.clip(2 * np.nan_to_num(_w), 0, 1); _w = _w * _w * (3 - 2 * _w); NB_ = NB_ * (1 - _w) + np.array([0.0, 0.0, 1.0]) * _w; NB_ /= np.linalg.norm(NB_, axis=-1, keepdims=True) + 1e-9
if '--record' in sys.argv:      # (soft lips that roll in: no fold behind them, mouth_system.unfolded)
    from creature_maker import mouth_system as _MS, maps as _MP
    _un = _MS.unfolded(C, adapt(sys.argv[sys.argv.index('--record') + 1], C.get('style'))['mouth'], len(V))
    if _un is not None:
        _uf = [k for k, (f, t) in enumerate(zip(C['faces'], C['ftag'])) if t in ('body', 'eye', 'mouth') and _un[list(f)].max() > 0]; _w = np.clip(np.nan_to_num(_MP.raster([C['faces'][k] for k in _uf], [np.array(C['uv'][k]) for k in _uf], np.repeat(_un[:, None], 3, 1), Z['VN'], RES)[0][..., 0]), 0, 1); AO = AO + _w * (1 - AO)
# fine relief: UV-space height -> tangent normal, combined with the baked form normal (reoriented normal mapping)
H = np.load(os.path.join(OUT, 'body_height.npy')); Mk = np.load(os.path.join(OUT, 'body_mask.npy'))
if H.shape[0] != RES:
    from PIL import Image as _I
    H = np.asarray(_I.fromarray(H).resize((RES, RES), _I.BILINEAR)); Mk = np.asarray(_I.fromarray(Mk.astype(np.uint8) * 255).resize((RES, RES))) > 127
k = C['hamp'] * RES * C.get('s_uv', 0.94 / (C['xend'] + 0.02))
from creature_maker.maps import slopes
k_H = k; gx, gy = slopes(H, Mk, k)
Nd = np.stack([-gx, -gy, np.ones_like(H)], -1); Nd /= np.linalg.norm(Nd, axis=-1, keepdims=True); Nl = Nd
# a silver side breaks the light block of muscle by block of muscle, and that is broad enough to be seen some metres off: without it the school's own fish was one even sheet of white there (2 Jan; maps.py body_lean)
_bl = os.path.join(OUT, 'body_lean.npy')
if LK and os.path.exists(_bl):
    from PIL import Image as _I
    _bl = np.load(_bl)
    if _bl.shape[0] != RES: _bl = np.stack([np.asarray(_I.fromarray(_bl[..., c_]).resize((RES, RES), _I.BILINEAR)) for c_ in range(2)], -1)
    Nl = np.stack([_bl[..., 0] - gx, _bl[..., 1] - gy, np.ones_like(H)], -1); Nl /= np.linalg.norm(Nl, axis=-1, keepdims=True)
t_ = NB_ + np.array([0, 0, 1.0]); u_ = Nl * np.array([-1, -1, 1.0])
NRM = t_ * (t_ * u_).sum(-1, keepdims=True) / t_[..., 2:3] - u_
NRM /= np.linalg.norm(NRM, axis=-1, keepdims=True)
# bake specks: ISOLATED texels (more than 25 deg from all 8 neighbours: a ray that hit the wrong side) get their 3x3 median.
# Scale and plate edges are never isolated (their neighbours along the edge agree), so real relief is untouched.
from scipy.ndimage import median_filter, binary_dilation
def isolated(Nn, deg=25):
    best = np.full(Nn.shape[:2], -1.0)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            if dy or dx: best = np.maximum(best, (Nn * np.roll(np.roll(Nn, dy, 0), dx, 1)).sum(-1))
    return best < np.cos(np.radians(deg))
SPECKS_FIXED = 0; _roi = binary_dilation(Mk, iterations=3)   # H/Mk share Blender's row order with NRM
for _pass in range(3):   # pairs of bad texels become isolated singles after one pass
    _bad = isolated(NRM) & _roi
    if not _bad.any(): break
    SPECKS_FIXED += int(_bad.sum())
    _med = np.stack([median_filter(NRM[..., c], size=3) for c in range(3)], -1); _med /= np.linalg.norm(_med, axis=-1, keepdims=True) + 1e-9
    NRM[_bad] = _med[_bad]
from PIL import Image as _I
_I.fromarray(((NRM[::-1] * 0.5 + 0.5) * 255 + 0.5).clip(0, 255).astype(np.uint8)).save(os.path.join(OUT, 'body_normal.png'))
orm = np.asarray(_I.open(os.path.join(OUT, 'body_orm_pre.png'))).astype(np.float32) / 255
_pp = os.path.join(OUT, 'body_pocket.npy')     # round 6: the pockets' share from maps.py (mean-neutral, no step where the scales end)
_PK = np.load(_pp) if os.path.exists(_pp) else (1 - H) * (H > 0)
if _PK.shape[0] != RES: _PK = np.asarray(_I.fromarray(_PK.astype(np.float32)).resize((RES, RES), _I.BILINEAR))
orm = orm.copy(); orm[..., 0] = np.clip(AO[::-1] * (1 - 0.25 * _PK[::-1]), 0.3, 1)
_I.fromarray((orm * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, 'body_orm.png'))
bpy.data.objects.remove(form)
NEAR_FOLD = (0.7, 0.6)     # DEFAULT: share of the open water's light a full fold takes, in the coat and in the occlusion map


def bounce(a, rho):
    """the light left in a fold open to a share a of the water, for skin of reflectance rho (linear): what the skin's own colour bounces back in
    (Jimenez et al. 2016, multi-bounce occlusion). A fold in yellow skin goes gold; the same grey laid on every colour made it green-black."""
    return np.maximum(a, ((a * (2.0404 * rho - 0.3324) + (0.6417 - 4.7951 * rho)) * a + (2.7552 * rho + 0.6903)) * a)

NEAR_PX_M = 4000.0     # DEFAULT: the near level's maps, texels a metre of fish: one a pixel at 0.3 m (1080 lines, 50 deg)
NEAR_PX_LEAST = 1024   # DEFAULT: and never less than this: a small fish is looked at from closer. A 9 cm clownfish got 336 px for its six fins, 100 a fin: no ray, no feathered edge could be drawn (24 Dec)
NEAR_PX_SKIN = 2048    # DEFAULT: and its skin never less than this, both flanks on one picture: a face filling the screen (0.42 lengths off, 1080 lines) shows 1900 px a body length, and at 1024
                       # the skin held 780 of them: scales, the frayed edge of a stripe and the grain of the bare head were blurred into clay (25 Dec, laid beside two living snappers)
BODY_FILES = ('body_base.png', 'body_normal.png', 'body_orm.png')
if LK:   # H1: the body maps at the style's texel density (box/Lanczos down from the bake: a prefilter, so no detail finer than a texel)
    _bs = min(RES, ao_style.size_for(RES, ao_style.body_px_per_m(OUT, S, RES), ao_style.drawn_px_per_m(LK['px_per_m'], S), lo=128))      # (a small fish is looked at from closer: a 9 cm clownfish got 48 px)
    _bv = np.load(os.path.join(OUT, 'body_mask.npy'))[::-1]
    if _bv.shape[0] != RES: _bv = np.asarray(_I.fromarray(_bv.astype(np.uint8) * 255).resize((RES, RES))) > 127
    BODY_FILES = ('body_base_ao.png', 'body_normal_ao.png', 'body_orm_ao.png')
    for _a, _b in zip(('body_base.png', 'body_normal.png', 'body_orm.png'), BODY_FILES): ao_style.resample(os.path.join(OUT, _a), (_bs, _bs), _bv, os.path.join(OUT, _b))
body_m = pbr('body', image('body_base', BODY_FILES[0]), image('body_normal', BODY_FILES[1], True), image('body_orm', BODY_FILES[2], True))
body.data.materials[0] = body_m
# interior slot: cavity + gill passage faces on their own material 'interior' (engine contract), maps baked from the cage itself
# the linings are lit as they are seen: with the mouth open to the record's gape (interior.setup)
from creature_maker import pose as _pose, rig as _rigm
_rec0 = adapt(sys.argv[sys.argv.index('--record') + 1], C.get('style'))
_R0 = json.load(open(sys.argv[sys.argv.index('--record') + 1])); _R0 = _R0.get('record', _R0)
_Vg = _pose.gape_pose(C, np.asarray(V, float), _rec0, _rec0.get('gape_deg', 30.0))     # jaw + throat bar
_Vf = _rigm.stress_pose(C, _Vg, _rec0, 'flare', _pose.flare_of(_rec0)) if C['openings'].get('gill_rows') else None      # the covers lifted as a yawn lifts them
INT_IDX, INT_STATS = interior.setup(body, body_m, C, OUT, INT_IDX, INT_SKIP, V=V, open_co=[tuple(B(v)) for v in _Vg], flare_co=None if _Vf is None else [tuple(B(v)) for v in _Vf])
int_m = pbr('interior', image('interior_base', 'interior_base.png'), None, image('interior_orm', 'interior_orm.png', True), two_sided=False)
body.data.materials[INT_IDX] = int_m
# underwater skin: reflectance 0.01-0.06 % (lessons, fins handover s5) -> IOR of water-skin, not 1.5
for m_ in (body_m, fin_m, int_m):
    try: m_.node_tree.nodes['Principled BSDF'].inputs['IOR'].default_value = 1.33
    except Exception: pass
def colour0(ob, vals, sway=None, back=None, fold=None, tight=None):      # R fin thickness, G 1 - a back or belly fin's share of the body's sway (rig.median_sway; 1 = none), B 1 - how far back of its ray's root it lies (s, rig.back_reach body lengths)
    # fold (hinge, turn): A 1 - how far it turns when its fin folds (of half a turn; 1 = not at all), TEXCOORD_1 its ray's hinge (x, y, metres): cage/fin_fold.py
    # tight: A 1 - how tightly the near skin turns there (cage/near.py film_tight)
    ca = ob.data.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); one = np.ones_like(vals)
    ca.data.foreach_set('color', np.stack([vals, one if sway is None else 1 - sway, one if back is None else 1 - back, (one if tight is None else 1 - tight) if fold is None else 1 - np.abs(fold[1]) / np.pi], -1).ravel())
    ob.data.color_attributes.active_color = ca
    if fold is not None:
        me = ob.data; uv = np.stack([fold[0][:, 0] * S, 1 - fold[0][:, 1] * S], -1); li = np.empty(len(me.loops), int); me.loops.foreach_get('vertex_index', li)      # (the exporter turns v over)
        me.uv_layers.new(name='FinHinge').data.foreach_set('uv', uv[li].ravel()); me.uv_layers.active_index = 0
sway_of = lambda c, k: (RIG.median_sway(c, k, swim_clip.MED_GAIN), np.clip((np.asarray(c['fins'][k]['V'], float)[:, 0] - RIG.median_root(c, k)) / C['xend'] / RIG.back_reach(c), 0, 1))
colour0(body, np.ones(len(body.data.vertices)))
from creature_maker.cage import fin_fold as FOLD      # noqa: E402
from creature_maker.form import Form as _Form         # noqa: E402
_FO = _Form(_rec0); FOLDS = FOLD.folds(C, _FO)
def fold_of(k, V, S_=None, T_=None):
    """the fold's hinge and turn at a fin's points: through their shares S_ of the card's, or the nearest of the card's (the first ones are the card's own)."""
    d = FOLDS.get(k)
    if d is None: return None
    if S_ is None: i = np.argmin(((np.asarray(V, float)[:, None] - np.asarray(C['fins'][k]['V'], float)[None]) ** 2).sum(-1), 1); return d['hinge'][i], d['turn'][i]
    if T_ is None: return S_ @ d['hinge'], S_ @ d['turn']
    return FOLD.at_points(d, S_, T_)
FAR_STEP = 10.0      # DEFAULT (m): a far level is one mesh, its fins have no names: a hinge's x there carries its drive too, FAR_STEP x (channel + 1) further on
def mark_fold(lo, of):
    k = next((k for k, o in fin_cards.items() if o is of), None); l = lo.data.uv_layers.get('FinHinge')
    if k in FOLDS and l:
        uv = np.zeros(len(lo.data.loops) * 2, np.float32); l.data.foreach_get('uv', uv); uv[::2] += FAR_STEP * (FOLDS[k]['channel'] + 1); l.data.foreach_set('uv', uv)
fin_obs = {}
FOOT_TURN = 0.4      # DEFAULT, ESTIMATE: a side fin's facing leaves the body's own over this share of its rays


RAY_BARE = 0.7         # DEFAULT: how much of a rod's own roundness the skin over a fin's ray leaves in its shading (1 to 1 with the web's facing at 1)


def foot_normals(k, fv, f, foot=None):
    """a side fin grows out of the flank: at its root it faces the way the skin there does and turns to its own facing over FOOT_TURN of its
    rays. Shaded as a flat card from its first row, the light changed in one line along the root: a leaf glued on (23 Dec). A fin on the midline
    keeps its own (both its faces are seen, and the body's thins to a blade there). None: Blender's own (a far fish's fin on the midline)."""
    n1 = f.get('cols', 0) * f.get('rows', 0); side = k.endswith(('_L', '_R')); near = 0 < n1 <= len(fv)      # (a near fin's sheet comes first and its rods after it; only spines have one, near_fins.SOFT_RODS)
    if not side and not near: return None
    from scipy.spatial import cKDTree
    fv = np.asarray(fv, float); n = np.zeros_like(fv)
    for q in f['F']:
        for a, b, c in ((q[0], q[i], q[i + 1]) for i in range(1, len(q) - 1)):
            m = np.cross(fv[b] - fv[a], fv[c] - fv[a]); n[[a, b, c]] += m
    unit = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12); n = unit(n); n[~np.any(n, axis=1)] = (0, 0, 1.0 if k.endswith('_L') else -1.0)
    if near and n1 < len(fv):      # a ray lies IN the fin's skin (near_fins.py): what shows of it is the skin drawn over it, so its light turns less than a bare rod's
        w_ = n[:n1][cKDTree(fv[:n1]).query(fv[n1:])[1]]; n[n1:] = unit(RAY_BARE * n[n1:] + np.where((n[n1:] * w_).sum(-1, keepdims=True) < 0, -1, 1) * w_)
    if not side: return n
    if foot is not None: return FOOTF.root_facing(foot, n)
    skin = np.array(sorted({v for q, t in zip(C['faces'], C['ftag']) if t == 'body' for v in q})); _, i = cKDTree(V[skin]).query(fv, k=6)
    t = np.zeros(len(fv)); T_ = f['T'] if f.get('free') is None else f['free']; t[:len(T_)] = T_; t[len(T_):] = 1.0; w = np.clip(1 - t / FOOT_TURN, 0, 1); w = (w * w * (3 - 2 * w))[:, None]
    return unit(n * (1 - w) + unit(Z['VN'][skin][i].mean(1)) * w)


# each fin's rays are their own tubes (cage.json fins.<k>.R), one mesh with the card: same material, bound by T like the card
FINS_M = {}
for k, f in C['fins'].items():
    R_ = f.get('R') or dict(V=[], F=[], UV=[], T=[]); n0 = len(f['V'])
    FINS_M[k] = dict(f, V=list(f['V']) + list(R_['V']), F=list(f['F']) + [[i + n0 for i in q] for q in R_['F']],
                     UV=list(f['UV']) + list(R_['UV']), T=list(f['T']) + list(R_['T']))
CM = dict(C, fins=FINS_M)
for k, f in FINS_M.items():
    fv = np.array(f['V']); fuv = np.array(f['UV'])
    fin_obs[k] = mesh_obj('fin_' + k, fv, f['F'], [[fuv[i] for i in q] for q in f['F']], fin_m, normals=foot_normals(k, fv, f))
    colour0(fin_obs[k], 1 - 0.85 * np.array(f['T']), *(sway_of(CM, k) if f.get('median') else (None, None)), fold_of(k, fv))   # COLOR_0 R = fin thickness (FUNDAMENTALS: fish exports), root 1 -> edge 0.15

# eyes: two small shells an eye, made with the cage (cage/eye.py shell_meshes: the iris with its pupil and the lens's dome, the
# cornea), laid on the rim as built. The look is in the maps (eye_look/maps.py, written by the build): iris pigment from the old iris
# designer, the argentea as metal, the pupil with the lens's glow, pupil and iris one smooth wet surface; on the clear cornea a soft
# fallback glow and the limbus's shade. Core glTF only (alpha blend, metallic-roughness, normal): Godot's importer reads no clear
# coat, transmission, ior or iridescence extension.
# The shells carry the normals their maps were drawn against (iris: the eye's wet facing, a low leaned cap: the lamps' own highlight
# lies on it; cornea: its flat cap's sphere). Triangle budget: checks EX8.
# the eye's maps are drawn again from the record given here, so a word changed about an eye needs no new body (a pack of before 28 Dec 2026 gets its pupil's own outline this way)
from creature_maker.eye_look import maps as EYE_MAPS
if '--record' in sys.argv: _said = adapt(sys.argv[sys.argv.index('--record') + 1], C.get('style'))['eye']; C['eye'] = dict(C['eye'], **{k: _said[k] for k in ('look', 'iris', 'pupil_rgb', 'ball', 'brow', 'dome') if k in _said}); EYE_MAPS.bake(OUT, RES, C)
EYE_INFO = json.load(open(os.path.join(OUT, 'eye_look.json')))
eye_m = pbr('eye', image('eye_base', 'eye_base.png'), image('eye_normal', 'eye_normal.png', True), image('eye_orm', 'eye_orm.png', True))
cor_m = pbr('cornea', image('cornea_base', 'cornea_base.png'), image('cornea_normal', 'cornea_normal.png', True), image('cornea_orm', 'cornea_orm.png', True), blend=True)
def eye_shells(key, tag='', parts=('iris', 'cornea')):
    obs = []
    for e in C['eyes']:
        for part, mat in zip(parts, (eye_m, cor_m)):
            m = e[key][part]
            obs.append(mesh_obj(f"eye_{part}_{'L' if e['side'] > 0 else 'R'}{tag}", m['V'], m['F'], [[m['UV'][i] for i in f] for f in m['F']], mat, normals=m['N']))
    for ob in obs: colour0(ob, np.ones(len(ob.data.vertices)))
    return obs
DOME = (C['eye'].get('dome') or (LK or {}).get('eye', {}).get('dome')) if 'dome' in C['eyes'][0]['shells'] else None
if DOME:
    from creature_maker.cage.eye import redome, plain_dome
    for _e in C['eyes']: redome(_e, DOME); _e['shells']['ball'] = plain_dome(_e['shells']['dome'])
eye_obs = eye_shells('shells', '', ('ball',)) if DOME else eye_shells('shells')      # (an eye with a clear ball has that ball on level 0 too, for the engine draws it as one)
dome_obs = eye_shells('shells', '_near', ('dome',)) if DOME else []     # the near level's eye: the cornea's own form, opaque
for ob in dome_obs: ob.hide_render = True
IRIS_OVER = 1.04                                 # DEFAULT: the far LODs' flat eye disc reaches this far under the rim (x eye radius), no gap at a glancing view
def lathe(c, n, prof, seg, name, mat, uv_r):
    """a shell of revolution round the eye's axis: prof = [(radius, height over the rim plane)] from the outer edge in; a
    last radius of 0 is a pole. UV = the disc, radius / uv_r, u toward the snout and v up as on the eye's own shells (cage/eye.py frame). Laid along the
    shell's own turn, every fish's eye stood on its head from far away, and on one side back to front: on a round eye nobody saw it (29 Dec)."""
    from creature_maker.cage.eye import frame
    n = np.array(n); c = np.array(c); t = np.cross(n, [0, 1, 0]); t /= np.linalg.norm(t); b = np.cross(n, t); e1, e2, _ = frame(n)
    pole = prof[-1][0] <= 0; rings = prof[:-1] if pole else prof; vs, uvs = [], []
    for rad, hgt in rings:
        for s in range(seg):
            ph = 2 * math.pi * s / seg; d = t * math.cos(ph) + b * math.sin(ph)
            vs.append(c + n * hgt + d * rad); rr = min(rad / uv_r, 1.0); uvs.append((0.5 + 0.5 * rr * float(d @ e1), 0.5 + 0.5 * rr * float(d @ e2)))
    fs = [[k * seg + s, k * seg + (s + 1) % seg, (k + 1) * seg + (s + 1) % seg, (k + 1) * seg + s] for k in range(len(rings) - 1) for s in range(seg)]
    if pole:
        vs.append(c + n * prof[-1][1]); uvs.append((0.5, 0.5))
        fs += [[(len(rings) - 1) * seg + s, (len(rings) - 1) * seg + (s + 1) % seg, len(vs) - 1] for s in range(seg)]
    return mesh_obj(name, vs, [f[::-1] for f in fs], [[uvs[i] for i in f[::-1]] for f in fs], mat)
# what a shader of its own could add rides as data (the old iris shine's one parameter set, eye_look/eye_shine.js params(look)); the
# cornea names what it stands for, so an engine with screen refraction can swap its own clear material in
MAT_X['eye'] = {'alien_ocean': dict(eye=dict(layer='iris', shine=EYE_INFO.get('shine'), wet=EYE_INFO.get('wet'), lens=EYE_INFO.get('lens'), paint=EYE_INFO.get('paint'),
                                               rule='base = pigment only; metal = mirror share x reflect; pupil and iris one smooth wet surface (the normals a low leaned cap: '
                                                    'the highlight is the lamps\' own); the pupil a dielectric with the lens\'s glow; hue drift and glints are not in the maps'))}
MAT_X['cornea'] = {'alien_ocean': dict(eye=dict(layer='cornea', glow=EYE_INFO.get('glow'), limbus=EYE_INFO.get('limbus'), ior=1.376, ior_medium=1.333,
                                                  rule='clear (alpha 0) but for one soft faint glow (the fallback where no lamp stands at its mirror point) and the shade at the rim; it mirrors no lamp'))}
if DOME:     # what the engine's eye needs (fish/creature_school.gdshader eye_dome): the axis of the +z (glTF -z) side's eye, how far the dome stands, how far out the iris goes, the skin seen through the clear layer past it
    _el = next(e for e in C['eyes'] if e['side'] > 0)
    def socket_ring(n=24):      # the rim's own coat, linear, at n turns round the eye (0 = toward the snout, on over the brow): the soft ring round the iris carries it in, so a bar through the eye runs on to the iris as on a
        # living butterflyfish (one colour all round cut it off at a round glass: Gary 27 Dec). look.socket in the record's eye says one colour instead.
        own = ((_R0.get('paint') or {}).get('eye') or {}).get('look') or {}
        if own.get('socket'): return [[round(float(v), 4) for v in ao_style.srgb_lin([int(own['socket'][i:i + 2], 16) for i in (1, 3, 5)])]] * n
        from creature_maker.cage.eye import frame
        im = np.asarray(_PI.open(os.path.join(OUT, 'body_base.png')).convert('RGB'), float) / 255; n_ = im.shape[0]; e1, e2, ax = frame(_el['n']); P = np.asarray(Z['V'], float); rim = set(v for rg in C['openings']['eye_rings'] for v in rg[-2] if P[v][2] * _el['c'][2] > 0)
        at = [(v, t) for f, u in zip(C['faces'], C['uv']) for v, t in zip(f, u) if v in rim]; uv = np.array([t for _, t in at]); d = P[[v for v, _ in at]] - np.asarray(_el['c'], float); turn = np.arctan2(d @ e2, d @ e1)
        px = im[np.clip(((1 - uv[:, 1]) * n_).astype(int), 0, n_ - 1), np.clip((uv[:, 0] * n_).astype(int), 0, n_ - 1)] ** 2.2; out = []
        for k in range(n):
            off = np.angle(np.exp(1j * (turn - 2 * np.pi * k / n))); w = np.exp(-(off / 0.15) ** 2) + 1e-6; out.append([round(float(v), 4) for v in (w[:, None] * px).sum(0) / w.sum()])
        return out
    RING = socket_ring()
    MAT_X['eye']['alien_ocean']['eye']['dome'] = dict(axis_gltf=[float(v) for v in np.asarray(_el['n']) * [1, 1, -1]], rise=DOME, iris_share=float((((_R0.get('paint') or {}).get('eye') or {}).get('look') or {}).get('share', LK['eye']['iris_share'])), socket_rgb=[round(float(v), 4) for v in np.median(RING, 0)], socket_ring=RING,
        catch=list(EYE_INFO.get('catch') or LK['eye']['catch'][1:]), rim_uv=1.0 / 1.03, foil=EYE_INFO.get('foil'), point=EYE_INFO.get('point'), hole=EYE_INFO.get('hole'), lip=EYE_INFO.get('lip'), **({'lip_to': EYE_INFO['lip_to']} if EYE_INFO.get('lip_to') is not None else {}), foil_in=round(float(EYE_INFO.get('pupil_out') or 0.6) * 1.03 + 0.005, 4), rule='the iris is seen through this dome; the highlight is drawn where light and viewer put it, never in the map')
if LK:    # the eyes too (round 2): an engine draws the style's eye (nemo: a wet cornea's catch light)
    for _mn in ('eye', 'cornea'): MAT_X[_mn]['alien_ocean']['style'] = LK['name']

# ---------------------------------------------------------------- rig: spine chain, jaw, gill covers (creature_maker.rig), fin bones
REC_PATH = sys.argv[sys.argv.index('--record') + 1] if '--record' in sys.argv else None
if REC_PATH is None: raise SystemExit('glb needs --record RECORD.json (jaw, cover and swim come from the record)')
REC = adapt(REC_PATH, C.get('style')); RAW = load(REC_PATH)
BL = RIG.bones(C, V, REC) + RIG.fin_bones(C); NB, xs = RIG.spine_stations(C)
rig = rigging.build_armature(scn, BL, B)
W_body, RIG_INFO = RIG.weights(C, V, REC)
rigging.bind_groups(body, rig, W_body)
# the teeth (cage/teeth.py): solids of their own on the interior slot, one mesh; each rides rigidly with the gum its root stands in
tooth_obs = []; TEETH = C.get('teeth') or {}
if TEETH.get('F'):
    _tw = (interior.TOOTH_PX / 2) / _PI.open(os.path.join(OUT, 'interior_base.png')).size[0]
    # (one ivory, half way up the strip: from a distance a tooth is a few dots, and drawn up the whole of a strip 5 texels wide they took in the gum's pink beside it)
    _t = mesh_obj('teeth', TEETH['V'], TEETH['F'], [[(_tw, 0.45 + 0.01 * TEETH['H'][i]) for i in q] for q in TEETH['F']], int_m); tooth_obs.append(_t)
    colour0(_t, np.ones(len(TEETH['V']))); _of = np.asarray(TEETH['of'])
    rigging.bind_groups(_t, rig, {n: np.array([sum(s * w[v] for v, s in r) for r in TEETH['root']])[_of] for n, w in W_body.items()})
spine_groups = lambda xv: RIG.spine_groups(C, xv)
for k, ob in fin_obs.items():
    # every fin vertex follows the spine at its own x, so median fins bend with the body; paired fins and the caudal fin hand over to
    # their own bone chains from root (T = 0) to edge (T = 1) (rig.fin_groups); a median fin's soft rays lean on their ray bones (rig.median_bones), its spines ride the trunk
    rigging.bind_groups(ob, rig, RIG.fin_groups(CM, k))   # (the card and its rays; the bones come from the card alone)
# the far LODs simplify each fin's card alone: the ray tubes are under a pixel from LOD1's distance on, the atlas draws the rays there,
# and a tube's faces have no area in UV (one column), so the simplifier's sliver filter dropped them all after counting them: the
# level came out far under its count (trevally LOD1 2,145 for 3,305 with every fin tubed, EX7 6.2 x, 5 Dec)
fin_cards = {}
for k, f in C['fins'].items():
    fv = np.array(f['V']); fuv = np.array(f['UV'])
    fin_cards[k] = mesh_obj('fincard_' + k, fv, f['F'], [[fuv[i] for i in q] for q in f['F']], fin_m, normals=foot_normals(k, fv, f)); fin_cards[k].hide_render = True
    colour0(fin_cards[k], 1 - 0.85 * np.array(f['T']), *(sway_of(C, k) if f.get('median') else (None, None)), fold_of(k, fv)); rigging.bind_groups(fin_cards[k], rig, RIG.fin_groups(C, k))
# far LODs' eyes: one flat disc an eye on the rim plane (16 triangles), coloured from the atlas' eye patch, in place of the three shells
eye_discs = []
for e in C['eyes']:
    sd = 'L' if e['side'] > 0 else 'R'
    d_ = lathe(e['c'], e['n'], [(IRIS_OVER * e['r'], 0.0), (0, 0.0)], 16, 'eye_disc_' + sd, body_m, IRIS_OVER * e['r'])
    for p in d_.data.polygons: p.flip()
    colour0(d_, np.ones(len(d_.data.vertices))); d_.hide_render = True; eye_discs.append(d_)
for ob in eye_obs + dome_obs + eye_discs:   # a rigid shell: the skin weights at the eye centre, for every shell vertex (eyes ride with the skin round them)
    e = C['eyes'][0 if ob.name.removesuffix('_near').endswith('L') == (C['eyes'][0]['side'] > 0) else 1]
    g = {n: np.full(len(ob.data.vertices), float(w[0])) for n, w in spine_groups(np.array([e['c'][0]])).items()}
    rigging.bind_groups(ob, rig, g)

# a light organ (light_organ.py): its own surface, material 'glow', on every level: far off it is all there is to see of the fish
organ_obs, organ_far = [], []
if REC.get('light_organ'):
    from creature_maker import light_organ as LORG, ao_style as _aos
    _lo = REC['light_organ']; glow_m = bpy.data.materials.new('glow'); glow_m.use_nodes = True; _bs = glow_m.node_tree.nodes['Principled BSDF']
    _gl = [float(v) for v in _aos.srgb_lin([int(_lo['glow'][i:i + 2], 16) for i in (1, 3, 5)])]
    _bs.inputs['Base Color'].default_value = (*[float(v) for v in _aos.lab_rgb(_lo['lab'])], 1.0); _bs.inputs['Roughness'].default_value = 0.35
    def organs(V_, faces_, tags_, W_, _lv, _to):      # (it rides on the skin it sits on. Bound to the spine alone, the cheek swelled over its front end as the jaws opened, 25 Dec)
        _sk = [f_ for f_, t_ in zip(faces_, tags_) if t_ not in interior.INNER]; _iv = np.unique(np.concatenate([np.asarray(f_, int) for f_ in _sk]))
        for o_ in LORG.build(REC, V_, _sk, _lv):
            _ride = LORG.ride(o_, np.asarray(V_, float)[_iv])
            ob = mesh_obj(f"organ_{_lv}_{'L' if o_['side'] > 0 else 'R'}", o_['V'], o_['F'], [[o_['UV'][i] for i in f_] for f_ in o_['F']], glow_m)
            colour0(ob, np.ones(len(ob.data.vertices))); rigging.bind_groups(ob, rig, {n: _ride @ np.asarray(w, float)[_iv] for n, w in W_.items()}); ob.hide_render = True; _to.append(ob)
        return o_
    organs(V, C['faces'], C['ftag'], W_body, 'near', organ_obs); o_ = organs(V, C['faces'], C['ftag'], W_body, 'far', organ_far)
    MAT_X['glow'] = {'alien_ocean': dict(light_organ=dict(glow=_gl, at_m=[float(v) * S for v in o_['c'] * [1, 1, -1]], r_m=float(o_['r']) * S, rule='shines by itself, blinks: the engine drives it'))}
    if LK: MAT_X['glow']['alien_ocean']['style'] = LK['name']

# ---------------------------------------------------------------- clips: swim engine (swim_loop, breathe_loop) + head hinges (gape, flare)
CHK = {}
_cp = os.path.join(OUT, 'checks.json')
if os.path.exists(_cp):
    _c = json.load(open(_cp)); CHK = dict(SR1_safe=_c.get('SR1_safe'))
from creature_maker.pose import flare_of
FLARE_REAL = flare_of(REC); GAPE_REAL = float(REC.get('gape_deg', 30.0)); CHK['real_gape_deg'] = GAPE_REAL; CHK['real_flare_deg'] = FLARE_REAL
SW = swim_clip.clips(C, V, RAW, BL, CHK)
# the shipped clips open only as far as the stress test found clean (SR1_safe): a clip past it would ship a measured fold. The real
# angle stays in pose_limits.real, and SR1 keeps failing upstream until the cage reaches it.
_safe = CHK.get('SR1_safe') or {}
GAPE_CLIP = min(GAPE_REAL, float(_safe.get('gape', GAPE_REAL))); FLARE_CLIP = min(FLARE_REAL, float(_safe.get('flare') or FLARE_REAL))
FPS = 120; scn.render.fps = FPS; scn.render.fps_base = 1.0
cmap = {j: b for b, j in swim_clip.bone_joints(NB).items()}; cmap.update({b['name']: b['name'] for b in BL if b.get('fin')})   # engine joint -> bone
def timed(clip, fps):
    return [(k / fps, P) for k, P in enumerate(rigging.engine_frames(rig, clip, cmap))]
cmap_b = dict(opercleL='opercleL', opercleR='opercleR')   # breathe keys the covers only, so it layers over swim
def timed_b(clip, fps):
    out = []
    for k, P in enumerate(rigging.engine_frames(rig, clip, cmap_b)):
        for fn in FANS:            # each fan turns with its cover: the cover's angle about its own axis, read from the engine's pose
            cv = fn[:-4]; R_ = (P[cv] @ rig.data.bones[cv].matrix_local.inverted()).to_quaternion(); ax_ = hinge(cv)[2]
            ang = math.degrees(R_.angle) * (1.0 if R_.axis.dot(ax_) >= 0 else -1.0); P.update(rigging.hinge_pose(rig, [hinge(fn)], ang))
        out.append((k / fps, P))
    return out
bspec = {b['name']: b for b in BL}
UJ = [n for n in ('maxilla', 'premax', 'rictus') if n in bspec]          # the upper jaw (EXP-HEAD-1): turn and slide as functions of the jaw's angle
from creature_maker import pose_head
_UJL = pose_head.link_of(C, REC, V) if UJ else None              # as rig.gape_moves reads it, once
def _hinge_m(name, deg):
    b = bspec[name]; pv = B(b['pivot']); ax = B(b['axis']) / S
    return Matrix.Translation(pv) @ Matrix.Rotation(math.radians(deg), 4, ax) @ Matrix.Translation(-pv)
def _uj_move(name, deg):
    t, s_ = pose_head.uj_move(_UJL, name, deg); return t, B(s_)
def hinge(name):
    b = bspec[name]; ax = B(b['axis']) / S                                 # B scales by S: axis back to unit length
    return (name, B(b['pivot']), ax, (lambda d, n=name: _uj_move(n, d)) if name in UJ else float(b.get('share', 1.0)))
FANS = [n for n in ('opercleL_fan', 'opercleR_fan') if n in bspec]   # the covers' lower parts (pose_head.cover_fan): the cover's angle about hinge -> gill V apex
JAW = [hinge('jaw')] + ([hinge('hyoid')] if 'hyoid' in bspec else []) + [hinge(n) for n in UJ]; COVERS = [hinge('opercleL'), hinge('opercleR')] + [hinge(n) for n in FANS]
rigging.key_clip(rig, 'swim_loop', timed(SW['swim'], SW['swim_fps']), FPS)
rigging.key_clip(rig, 'breathe_loop', timed_b(SW['breathe'], SW['breathe_fps']), FPS)
rigging.key_clip(rig, 'gape', rigging.hinge_frames(rig, JAW, GAPE_CLIP), FPS)
rigging.key_clip(rig, 'flare', rigging.hinge_frames(rig, COVERS, FLARE_CLIP), FPS)
# the head in motion (head_clip.py): the feeding strike and the rest, from the same bones; held to the clean range like the two above
from creature_maker import head_clip as HC, made as MADE
HEAD_FAR = dict(HC.reach(C, REC), jaw=GAPE_CLIP, cover=FLARE_CLIP); _T = np.array([[S, 0, 0, 0], [0, 0, -S, 0], [0, S, 0, 0], [0, 0, 0, 1.0]]); _Ti = np.linalg.inv(_T)
def head_frames(name):
    n = int(math.ceil(swim_clip.KEY_HZ * HC.length(name))); out = []
    for t in np.linspace(0, HC.length(name), n + 1):
        M = HC.matrices(C, V, REC, BL, {d: float(v) * HEAD_FAR[d] for d, v in HC.drive(name, t).items()})
        P = {b: Matrix((_T @ A @ _Ti).tolist()) @ rig.data.bones[b].matrix_local for b, A in M.items()}
        if 'skull' in HC.CLIPS[name]:      # (at rest the matrices leave the neck out: keyed all through, and the bone behind it held)
            for b in ('spine_00', 'spine_01', 'spine_02'): P.setdefault(b, rig.data.bones[b].matrix_local.copy())
        out.append((float(t), P))
    return out
for _n in HC.CLIPS:
    rigging.key_clip(rig, _n, head_frames(_n), FPS); SW['extras']['clips'][_n] = dict(seconds=round(HC.length(_n), 5), loop=False)
SW['extras']['fin_fold'] = {k_: dict(channel=d_['channel'], way=d_['way'], room_deg=[round(v_, 1) for v_ in d_['room']], **({'seam_m': [round(v_ * S, 6) for v_ in d_['seam']]} if 'seam' in d_ else {}), **({'middle_m': round(d_['middle'] * S, 6)} if 'middle' in d_ else {})) for k_, d_ in FOLDS.items()}      # what the game's fold_pose needs beside each point's own hinge and turn
if SW['extras']['fin_fold']: SW['extras']['fin_fold']['far_step_m'] = FAR_STEP
SW['extras']['head_motion'] = HC.extras(REC, BL, HEAD_FAR, S, C, V); SW['extras']['made'] = MADE.read(OUT, REC_PATH)      # (which maker, which record: made.py)
SW['extras']['clips']['gape']['peak_deg'] = GAPE_CLIP; SW['extras']['clips']['flare']['peak_deg'] = FLARE_CLIP
SW['extras']['clips']['gape']['peak_rule'] = SW['extras']['clips']['flare']['peak_rule'] = 'min(real angle, SR1_safe): the clip never opens past the clean stress-test range'
SW['extras']['head_bones'] = {n: dict(pivot_m=[round(c, 6) for c in (B(bspec[n]['pivot']).x, B(bspec[n]['pivot']).z, -B(bspec[n]['pivot']).y)],
                                      axis_gltf=[round(c, 6) for c in (hinge(n)[2].x, hinge(n)[2].z, -hinge(n)[2].y)],
                                      opens='positive angle about axis_gltf (armature space, right hand)') for n in ('jaw', 'opercleL', 'opercleR')}
if 'hyoid' in bspec:      # the throat bar turns with the jaw: share x the jaw's angle, in every clip that opens the mouth
    n = 'hyoid'; SW['extras']['head_bones'][n] = dict(pivot_m=[round(c, 6) for c in (B(bspec[n]['pivot']).x, B(bspec[n]['pivot']).z, -B(bspec[n]['pivot']).y)],
                                                     axis_gltf=[round(c, 6) for c in (hinge(n)[2].x, hinge(n)[2].z, -hinge(n)[2].y)],
                                                     follows='jaw', share=bspec[n]['share'], opens='share x the jaw angle about axis_gltf')
for n in FANS:
    SW['extras']['head_bones'][n] = dict(pivot_m=[round(c, 6) for c in (B(bspec[n]['pivot']).x, B(bspec[n]['pivot']).z, -B(bspec[n]['pivot']).y)],
                                         axis_gltf=[round(c, 6) for c in (hinge(n)[2].x, hinge(n)[2].z, -hinge(n)[2].y)], follows=n[:-4],
                                         opens='the same angle as ' + n[:-4] + ', about axis_gltf (the line from the hinge to the gill V apex)')
for n in UJ:              # the upper jaw follows the jaw too, by table (pose_head: the mouth's corner stays on the lower lip, so not linear)
    cv = bspec[n]['curve']; SW['extras']['head_bones'][n] = dict(
        pivot_m=[round(c, 6) for c in (B(bspec[n]['pivot']).x, B(bspec[n]['pivot']).z, -B(bspec[n]['pivot']).y)],
        axis_gltf=[round(c, 6) for c in (hinge(n)[2].x, hinge(n)[2].z, -hinge(n)[2].y)], follows='jaw', gape_deg=cv['gape_deg'], turn_deg=cv['turn_deg'],
        opens='at jaw angle g: turn by turn_deg(g) about axis_gltf through pivot_m' + (', then move by slide_m(g)' if 'slide_SL' in cv else '') + '; linear between table rows')
    if 'slide_SL' in cv: SW['extras']['head_bones'][n]['slide_m'] = [[round(sx * S, 7), round(sy * S, 7), 0.0] for sx, sy in cv['slide_SL']]
RG = swim_clip.rig_checks(C, V, W_body, BL, SW); SW['extras']['rig']['checks'] = RG; print('RG', {k: v for k, v in RG.items() if k.endswith('_pass') or k.endswith('pctBL')})
json.dump(dict(SW['extras']), open(os.path.join(OUT, 'swim.json'), 'w'), indent=1, default=float)

# EX1/EX2: Blender's skinning at the real gape / flare equals the stress test's pose (creature_maker.pose), vertex for vertex
def posed_body(Ps):
    for n, P in Ps.items():
        b = rig.data.bones[n]; pb = rig.pose.bones[n]; pb.rotation_mode = 'QUATERNION'
        Pp = b.parent.matrix_local; basis = (Pp.inverted() @ b.matrix_local).inverted() @ Pp.inverted() @ P
        loc, q, _ = basis.decompose(); pb.rotation_quaternion = q; pb.location = loc
    dg = bpy.context.evaluated_depsgraph_get(); ev = body.evaluated_get(dg).data
    P = np.array([v.co[:] for v in ev.vertices]); 
    for pb in rig.pose.bones: pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0)
    return np.c_[P[:, 0], P[:, 2], -P[:, 1]] / S                          # Blender -> record units
EXS = {}
for tag, specs, deg, name in (('EX1_gape', JAW, GAPE_REAL, 'gape'), ('EX2_flare', COVERS, FLARE_REAL, 'flare')):
    Pb = posed_body(rigging.hinge_pose(rig, specs, deg)); Ps = RIG.stress_pose(C, V, REC, name, deg)
    EXS[tag + '_max_err_pctSL'] = round(float(np.abs(Pb - Ps).max()) * 100, 5); EXS[tag + '_moved_pctSL'] = round(float(np.abs(Ps - V).max()) * 100, 3)
print('EX', EXS)

# ---------------------------------------------------------------- collision: CoACD hulls of the form, each on its nearest spine bone
Fm = np.load(os.path.join(OUT, 'form_mc.npz')); HUL = collision.hulls(Fm['V'], Fm['F'], xs)
cov, vol = collision.coverage(np.asarray(Fm['V']), np.asarray(Fm['F']), HUL)
col_obs = []
for k, (hv, hf, bi) in enumerate(HUL):
    me_ = bpy.data.meshes.new(f'col_{k:02d}'); me_.from_pydata([B(v) for v in hv], [], hf.tolist()); me_.update()
    ob = bpy.data.objects.new(f'col_{k:02d}-convcolonly', me_); scn.collection.objects.link(ob)
    ob.parent = rig; ob.parent_type = 'BONE'; ob.parent_bone = f'spine_{bi:02d}'
    bpy.context.view_layer.update(); ob.matrix_world = Matrix.Identity(4); ob.hide_render = True
    col_obs.append(ob)
bpy.context.view_layer.update()

# ---------------------------------------------------------------- export
EXP = dict(export_format='GLB', export_animations=True, export_skins=True, export_tangents=True, export_image_format='AUTO',
           export_vertex_color='ACTIVE', export_animation_mode='NLA_TRACKS', export_force_sampling=True, export_extras=False,
           export_optimize_animation_size=True, export_optimize_animation_keep_anim_armature=False)   # a clip carries only the bones it moves
def _exp(path, objs, **kw):
    for o in scn.objects: o.select_set(False)
    for o in objs: o.select_set(True)
    try: bpy.ops.export_scene.gltf(filepath=path, use_selection=True, **EXP, **kw)
    except TypeError:
        e2 = dict(EXP); e2.pop('export_vertex_color'); bpy.ops.export_scene.gltf(filepath=path, use_selection=True, **e2, **kw)
anim_x = {n: dict(loop=n.endswith('_loop')) for n in ('swim_loop', 'breathe_loop', 'gape', 'flare', *HC.CLIPS)}
def tris_of(objs):
    return sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs if o.type == 'MESH' and not o.name.startswith('col_'))
def finish(path, lod):
    glbpatch.patch(path, node_extras={'rig': {'alien_ocean': dict(swim=SW['extras'], lod=lod, species=C['species'])}}, anim_extras=anim_x,
                   material_extras=MAT_X)
# the eye's opening is no circle (eye_look/outline.py): one smooth field brings the skin, the clear ball and the far disc to the record's outline together, last of all, so nothing parts and nothing measured above moves
from creature_maker.eye_look import outline as EYE_FORM
OPENING = EYE_FORM.form(((_R0.get('skeleton') or {}).get('eye') or {}).get('outline'), EYE_FORM.OPENING)
def open_eyes(obs):
    for ob in obs:
        P = np.empty(3 * len(ob.data.vertices)); ob.data.vertices.foreach_get('co', P); P = P.reshape(-1, 3) / S; P = EYE_FORM.opened(np.stack([P[:, 0], P[:, 2], -P[:, 1]], -1), C['eyes'], OPENING)
        ob.data.vertices.foreach_set('co', (np.stack([P[:, 0], -P[:, 2], P[:, 1]], -1) * S).ravel()); ob.data.update()
if C['eye'].get('brow'):      # a brow (cage/near.py orbit_skin) is form, not finish: the fish an arm's length off wears it too, or its eyes would open as it comes near
    from creature_maker.cage import near as _NB
    _sf = [f_ for f_, t_ in zip(C['faces'], C['ftag']) if t_ in _NB.SKIN_TAGS]; _on, _wl = np.zeros((2, len(V)), bool); _on[[v_ for f_ in _sf for v_ in f_]] = True; _wl[[v_ for r_ in C['openings']['eye_rings'] for v_ in r_[-1]]] = True
    _bw = _NB.orbit_skin(C, V, _on, float(C['eye'].get('soft', 1.0)), _wl, C['eye']['brow'], _NB.vnormals(V, _sf))[0]; body.data.vertices.foreach_set('co', (np.stack([_bw[:, 0], -_bw[:, 2], _bw[:, 1]], -1) * S).ravel()); body.data.update()
open_eyes([body] + eye_obs + dome_obs + eye_discs + organ_obs + organ_far)
# a lower jaw that is longer than the upper one (record mouth.lead) stands out ahead: laid on every level alike, last (pose.jaw_lead)
from creature_maker.pose import jaw_lead
LEAD = jaw_lead(C, V, REC)
def ahead(ob, dx):
    if not np.any(dx): return
    P = np.empty(3 * len(ob.data.vertices)); ob.data.vertices.foreach_get('co', P); dx = np.asarray(dx, float) * S; P += np.stack([dx[:, 0], -dx[:, 2], dx[:, 1]], -1).ravel(); ob.data.vertices.foreach_set('co', P); ob.data.update()
ahead(body, LEAD)
_ldt = np.array([sum(s_ * LEAD[v_] for v_, s_ in r_) for r_ in TEETH['root']])[np.asarray(TEETH['of'])] if tooth_obs else None
for _t in tooth_obs: ahead(_t, _ldt)
glb = os.path.join(OUT, 'fish.glb'); LOD0 = [body, rig] + list(fin_obs.values()) + eye_obs + organ_obs + tooth_obs + col_obs
_exp(glb, LOD0); finish(glb, 0)
# LOD chain: meshoptimizer on seam-split copies (blender/lods.py); eyes dropped at LOD2, collision only on LOD0
lods = {}; lod_obs = {}; CREASES = set(v for r in C['rolls'] for v in r)
# LOD chain = the Unreal-era intake rule (tools/optimise/creature_meter.py K2, proven on the v107 exports): level 0 is needed only
# inside reach0, the distance where its own triangle count gives 2-pixel edges (1920 px, 90 deg view); each later level has 4 x fewer
# triangles and starts at twice the distance, down to about 300 triangles. Targets are triangle counts, met by scaling the ratio
# down until the level is inside its count; the switch distances ride in the extras for the engine's LOD ranges. The simplifier's error
# bound doubles per level with the distance, so the error stays the same size on screen at each level's first distance.
T0 = tris_of(LOD0)
def area_of(objs):
    a = 0.0
    for o in objs:
        if o.type != 'MESH' or o.name.startswith('col_'): continue
        M = o.matrix_world; W = [M @ v.co for v in o.data.vertices]
        for p in o.data.polygons:
            vs = [W[i] for i in p.vertices]; a += sum(((vs[i] - vs[0]).cross(vs[i + 1] - vs[0])).length / 2 for i in range(1, len(vs) - 1))
    return a
PPM = 960.0; A0 = area_of(LOD0); REACH0 = math.sqrt(A0 / (0.433 * T0)) * PPM / 2.0
CHAIN = [dict(lod=0, tris=T0, from_m=0.0)]; _tc, _dc = T0, REACH0
while _tc / 4.0 >= 300 and len(CHAIN) < 3:
    _tc = int(_tc / 4.0); CHAIN.append(dict(lod=len(CHAIN), tris=_tc, from_m=round(_dc, 3))); _dc *= 2.0
# far LODs (blender/far_lod.py, EXP-LOD-1): the skin with its lining cut off and its openings capped, the fins, one mesh, one atlas
# shared by every far level (two surfaces: body_far, fins_far), no eye shells
from creature_maker.blender import far_lod as FL
FAR = dict(cap_rgb=FL.atlas(OUT), levels={}, eye_patch=[*FL._uv_patch(FL.EYE_PATCH, 0, 0), *FL._uv_patch(FL.EYE_PATCH, 1, 1)])   # (u0, v0, u1, v1), v up
if LK:   # H1: the far atlas at the style's density too (its body half holds the whole body atlas)
    _W0 = _PI.open(os.path.join(OUT, FL.FILES[0])).size[0]
    _fw = ao_style.size_for(_W0, ao_style.body_px_per_m(OUT, S, RES) * (_W0 / 2) / RES, ao_style.drawn_px_per_m(LK['px_per_m'], S, ao_style.DRAWN_FAR), mult=32, lo=64); _fw = min(_fw, _W0)
    for _f in FL.FILES: ao_style.resample(os.path.join(OUT, _f), (_fw, _fw // 2))
    FAR['ao_style'] = dict(style=LK['name'], atlas=[_fw, _fw // 2])
_fb, _fn, _fo = image('far_base', FL.FILES[0]), image('far_normal', FL.FILES[1], True), image('far_orm', FL.FILES[2], True)
far_b = pbr('body_far', _fb, _fn, _fo); far_f = pbr('fins_far', _fb, _fn, _fo, alpha=True, two_sided=True)
for m_ in (far_b, far_f):
    try: m_.node_tree.nodes['Principled BSDF'].inputs['IOR'].default_value = 1.33
    except Exception: pass
# the shared atlas files ride in the far materials' extras too: Godot's importer, on a first import, copies an external image into
# each GLB's own texture (fish_LOD1_fish_far_base.png, fish_LOD2_...), so an engine loader that wants one texture set loads these files
_tx = dict(textures=dict(base=FL.FILES[0], normal=FL.FILES[1], orm=FL.FILES[2], rule='far LODs share these files beside the GLB'))
MAT_X['fins_far'] = {'alien_ocean': dict(MAT_X['fins']['alien_ocean'], **_tx)}; MAT_X['body_far'] = {'alien_ocean': dict(_tx)}
if LK and _OWN: MAT_X['body_far']['alien_ocean']['own'] = {k: v for k, v in _OWN.items() if k != 'uv_BL'}      # (its map is laid out another way: it is not bent)
if LK and C.get('ao_coat'): MAT_X['body_far']['alien_ocean']['coat'] = C['ao_coat']
if LK: MAT_X['body_far']['alien_ocean']['style'] = LK['name']     # the far body is drawn in the candidate's style too (engine: no shader paint over its coat)
_bn = lambda n: (n[0], -n[2], n[1])   # a direction, record -> Blender axes (B without the scale)
_sockets = [(tuple(B(e['c'])), _bn(e['n']), e['r'] * S, sorted(set(v for ring in rings for v in ring))) for e, rings in zip(C['eyes'], C['openings']['eye_rings'])]
CLOSED, FAR['caps'], FAR['open_edges_closed'], _remap = FL.closed_body(body, INT_IDX, _sockets)
CLOSED.hide_render = True; CREASES_C = set(_remap[v] for v in CREASES if v in _remap)
def _socket_depth(ob):   # deepest eye-patch vertex under its rim plane (x eye radius): FL.SOCKET_FLOOR once the far sockets are lifted
    W = np.array([v.co[:] for v in ob.data.vertices]); d = 0.0
    for c, n, r, ids in _sockets:
        n = np.asarray(n, float) / np.linalg.norm(n); P = W[[_remap[i] for i in ids if i in _remap]] - np.asarray(c, float)
        h = P @ n; rad = np.linalg.norm(P - h[:, None] * n, axis=1); sel = rad <= 1.1 * r
        if not sel.any(): raise SystemExit('far LOD: no eye-patch vertex round an eye axis (frame mismatch)')
        d = max(d, float(-h[sel].min()) / r)
    return round(d, 3)
FAR['socket_depth_closed'] = _socket_depth(CLOSED)
def _open_edges(ob):
    bm_ = bmesh.new(); bm_.from_mesh(ob.data); n = sum(1 for e in bm_.edges if e.is_boundary); bm_.free(); return n
LOD_TRIES = 10     # DEFAULT: simplifier passes a far level may take to land between its floor and its count
LOD_FLOOR = 0.75   # DEFAULT: a far level built under this share of its triangle count is simplified again, less (4 x / 0.75 = 5.3 x, inside EX7's 6 x)
for lod, ratio, budget in [(c['lod'], 0.4 if c['lod'] == 1 else 0.14, c['tris']) for c in CHAIN[1:]]:
    r_lo, r_hi = 0.0, 1.0                         # the ratio bracketed between a level under its floor and one over its count
    for attempt in range(LOD_TRIES):
        obs = []
        for o in [CLOSED] + list(fin_cards.values()):
            lo, nt = LODS.simplify(o, ratio if o is CLOSED else max(ratio * 1.6, 0.3 * min(1.0, ratio / 0.14)), f'{o.name}_LOD{lod}', error=0.02 * 2 ** (lod - 1), lock=CREASES_C if (o is CLOSED and lod == 1) else (), closed=o is CLOSED); lo.hide_render = True; mark_fold(lo, o); obs.append(lo)
        got = tris_of(obs)
        # inside its count, and not so far under it that the step from the level before passes EX7's 6 x
        if (got <= budget and (got >= LOD_FLOOR * budget or ratio >= 1.0)) or attempt == LOD_TRIES - 1: break
        for lo in obs: bpy.data.objects.remove(lo, do_unlink=True)
        if got > budget: r_hi = ratio
        else: r_lo = ratio
        ratio = min(ratio * 0.97 * budget / got, 1.0)
        if not (r_lo < ratio < r_hi): ratio = 0.5 * (r_lo + r_hi)
    CHAIN[lod]['tris_built'] = got
    open_e = FL.close_holes(obs[0]); open_after = _open_edges(obs[0]); sock = _socket_depth(obs[0]); lid = FL.socket_lid(obs[0], _sockets)
    discs = FL.eye_discs(eye_discs, lod)
    far = FL.merged(f'fish_LOD{lod}', obs[0], obs[1:], far_b, far_f, extra_body=discs); far.hide_render = True
    keep = [far, rig] + organ_far
    pth = os.path.join(OUT, f'fish_LOD{lod}.glb'); _exp(pth, keep); finish(pth, lod)
    lods[f'LOD{lod}'] = dict(tris=tris_of(keep), kb=round(os.path.getsize(pth) / 1024), interior_tris=0, meshes=1, surfaces=len(far.data.materials), open_edges_simplified=open_e, open_edges=open_after, socket_depth=sock, socket_lid=lid, eye_upright=FL.eye_upright(eye_discs))
    lod_obs[lod] = [far]
# ---------------------------------------------------------------- the near level (cage/near.py): the head's form as geometry, for the fish within an arm's length
from creature_maker.cage import near as NEARL
from creature_maker.cage.small import pits as NOSTRIL_PITS
from creature_maker.face import Face
from creature_maker.form import Form
_t = _t_mod.time(); _uvl = body.data.uv_layers['UV0'].data
NR = NEARL.build(dict(C, uv=[[tuple(_uvl[li].uv) for li in p_.loop_indices] for p_ in body.data.polygons]), V, _FO, Face(_FO))    # (the lining's UVs are the interior slot's)
NEAR_FILES = ('near_base.png', 'near_normal.png', 'near_orm.png')
_nv = np.load(os.path.join(OUT, 'body_mask.npy'))[::-1]
if _nv.shape[0] != RES: _nv = np.asarray(_I.fromarray(_nv.astype(np.uint8) * 255).resize((RES, RES))) > 127
# its form is in the mesh, so its normal map holds the skin's own relief alone (the bake of the form would lay every edge a second time);
# a style that leaves the scales off the school's fish has them here (maps.py near_skin)
_nsk = os.path.join(OUT, 'near_skin.npy'); _nsk = np.load(_nsk) if LK and os.path.exists(_nsk) else None; _Nn = Nd
if _nsk is not None:
    if _nsk.shape[0] != RES: _nsk = np.stack([np.asarray(_I.fromarray(_nsk[..., c_]).resize((RES, RES), _I.BILINEAR)) for c_ in range(_nsk.shape[2])], -1)
    _sx, _sy = slopes(_nsk[..., 0], Mk, k_H); _Nn = np.stack([_nsk[..., 2] - _sx, _nsk[..., 3] - _sy, np.ones(_nsk.shape[:2])], -1); _Nn /= np.linalg.norm(_Nn, axis=-1, keepdims=True)
_I.fromarray(((_Nn[::-1] * 0.5 + 0.5) * 255 + 0.5).clip(0, 255).astype(np.uint8)).save(os.path.join(OUT, NEAR_FILES[1]))
_ns = ao_style.size_for(RES, ao_style.body_px_per_m(OUT, S, RES), NEAR_PX_M, mult=32, lo=min(NEAR_PX_SKIN, RES))
# (its own coat: no tail's colour run forward into the stalk, the tail stands in the stalk's skin here)
from creature_maker.maps import OWN_COAT as _OWN
_na = ['body_base.png', NEAR_FILES[1], 'body_orm.png']
if all(os.path.exists(os.path.join(OUT, f_)) for f_ in _OWN):
    _oo = np.asarray(_I.open(os.path.join(OUT, _OWN[1])).convert('RGB').resize((orm.shape[1], orm.shape[0]))).copy(); _oo[..., 0] = (orm[..., 0] * 255 + 0.5).astype(np.uint8); _I.fromarray(_oo).save(os.path.join(OUT, 'body_orm_near.png')); _na[0], _na[2] = _OWN[0], 'body_orm_near.png'
for _a, _b in zip(_na, NEAR_FILES): ao_style.resample(os.path.join(OUT, _a), (_ns, _ns), _nv, os.path.join(OUT, _b))
# ... and what the form's folds shade (lip line, gum fold, behind the cheek and the covers) is laid into occlusion and colour: water light comes
# from all round, so on a pale throat no lamp draws these forms (22 Dec, first look in the game: the lower face one flat white)
_fd = NEARL.fold_map(NR, interior.INNER + ('lip',), _ns)
for _f, _amt in ((NEAR_FILES[0], NEAR_FOLD[0]), (NEAR_FILES[2], NEAR_FOLD[1])):
    _im = np.asarray(_I.open(os.path.join(OUT, _f))).astype(np.float32); _c = _im[..., :3] / 255; _open = 1 - _amt * _fd[..., None]
    if _f == NEAR_FILES[0]:      # (linear light, on an sRGB map; with the pockets' pigment)
        _q = bounce(_open, _c ** 2.2)
        if _nsk is not None: _q = _q * (1 + np.asarray(_I.fromarray(_nsk[::-1, :, 1]).resize((_ns, _ns), _I.BOX)))[..., None]
        _c = _c * _q ** (1 / 2.2)
    else: _c = _c * np.concatenate([_open, np.ones_like(_c[..., 1:])], -1)
    _im[..., :3] = np.clip(_c, 0, 1) * 255 + 0.5; _I.fromarray(_im.astype(np.uint8)).save(os.path.join(OUT, _f))
near_m = pbr('body_near', image('near_base', NEAR_FILES[0]), image('near_normal', NEAR_FILES[1], True), image('near_orm', NEAR_FILES[2], True))
near_m.node_tree.nodes['Principled BSDF'].inputs['IOR'].default_value = 1.33
if LK: MAT_X['body_near'] = {'alien_ocean': dict(MAT_X['body']['alien_ocean'], lip_in=[round(float(q), 4) for q in np.clip(np.array(C['mouth_paint']['mouth']) * interior.MOUTH_ROSE, 0, 1)], film_tight=1.0)}      # (COLOR.r: cage/near_mouth.py lip_in, COLOR.g: near.py LIP_SHUT, 1 - COLOR.a: near.py film_tight)
from creature_maker.cage import sculpt as SCULPT
NR['V'] = SCULPT.press(NR['V'], C.get('sculpt'), sorted({v_ for f_, t_ in zip(NR['faces'], NR['tags']) if t_ not in interior.INNER for v_ in f_}))      # (the finisher's own strokes, last of all)
# ... and a lining of its own (interior.py near_lining): the mouth's strip drawn out, the tongue on it
_li = ('interior_base.png', 'interior_orm.png'); _ln = ('interior_near_base.png', 'interior_near_orm.png'); _lb, _lo, _lu = interior.near_lining(*(_I.open(os.path.join(OUT, f_)).convert('RGB') for f_ in _li), NR, C['mouth_paint']['mouth'], C)
for _g, _m in zip(_ln, (_lb, _lo)): _I.fromarray(_m).save(os.path.join(OUT, _g))
_lt = {k_ for k_, t_ in enumerate(NR['tags']) if t_ in interior.INNER}
near_ob = mesh_obj('body_near', NR['V'], NR['faces'], [_lu[k_] if k_ in _lt else u_ for k_, u_ in enumerate(NR['uv'])], near_m); near_ob.data.materials.append(int_m)
for p_, t_ in zip(near_ob.data.polygons, NR['tags']): p_.material_index = 1 if t_ in interior.INNER else 0
_ek = {}
for p_ in near_ob.data.polygons:
    for _k in p_.edge_keys: _ek.setdefault(_k, set()).add(1 if p_.material_index else 2 if NR['up'][p_.index] in _ln_all else 0)
for _e in near_ob.data.edges: _e.use_edge_sharp = len(_ek.get(tuple(sorted(_e.vertices)), ())) == 2
colour0(near_ob, 1 - NR['lip_in'], sway=NR['lip_shut'], tight=NEARL.film_tight(NR['V'], NR['VN'], NR['faces'], NR['tags'], per=C['xend'], pits=NOSTRIL_PITS(C.get('nostrils'), V))); rigging.bind_groups(near_ob, rig, {n_: NR['S'] @ np.asarray(w_, float) for n_, w_ in W_body.items()})
_bm = bmesh.new(); _bm.from_mesh(near_ob.data); bmesh.ops.triangulate(_bm, faces=[f_ for f_ in _bm.faces if len(f_.verts) > 4]); _bm.to_mesh(near_ob.data); _bm.free()     # (the faces that took in a finer neighbour's points: tangents need triangles)
NR['stats']['light_off_deg'] = lights.given(near_ob.data, [B(q_) for q_ in NR['VN']], NR['lit'], lambda p_: p_.material_index == 0)
_teeth = []; _g = NR['grown']
if _g and _g['F']:      # its teeth are grown on its own gum (cage/near_teeth.py): a crown wears the ivory patch from the gum up, the cuff round its neck the gum it grows from; both ride with that gum
    _at = {v_: u_ for k_, f_ in enumerate(NR['faces']) if NR['tags'][k_] == 'cavity' for v_, u_ in zip(f_, _lu[k_])}; _uv = [interior.near_tooth(h_) if h_ >= 0 else _at[max(_g['root'][t_], key=lambda q_: q_[1])[0]] for h_, t_ in zip(_g['H'], _g['of'])]
    _t1 = mesh_obj('teeth_near', _g['V'], _g['F'], [[_uv[i] for i in q] for q in _g['F']], int_m, normals=_g['N']); _teeth.append(_t1); colour0(_t1, np.ones(len(_g['V'])))
    _rt = {n_: NR['S'] @ np.asarray(w_, float) for n_, w_ in W_body.items()}; rigging.bind_groups(_t1, rig, {n_: np.array([sum(s_ * w_[v_] for v_, s_ in r_) for r_ in _g['root']])[_g['of']] for n_, w_ in _rt.items()})
elif NR['teeth'] is not None and len(NR['teeth']):
    for _t0 in tooth_obs:
        _t1 = _t0.copy(); _t1.data = _t0.data.copy(); scn.collection.objects.link(_t1); _t1.name = 'teeth_near'; _teeth.append(_t1)
        for _v, _p in zip(_t1.data.vertices, NR['teeth']): _v.co = B(_p)
        for _l in _t1.data.uv_layers['UV0'].data: _l.uv = interior.near_tooth((_l.uv[1] - 0.45) / 0.01)
_organs = []      # (its light organ sits on its own, finer skin: seated on the plain level's, that skin came through its rim, 25 Dec)
if organ_obs: organs(NR['V'], NR['faces'], NR['tags'], {n_: NR['S'] @ np.asarray(w_, float) for n_, w_ in W_body.items()}, 'near', _organs)
for _t0, _t1 in zip(organ_obs, _organs): _t1.name = _t0.name + '_close'
# ... and fins of its own (cage/near_fins.py): rods for rays, a slack web, spines that stand clear; bound and coloured as the card they are laid out on
from creature_maker.cage import near_fins as NEARF
open_eyes([near_ob] + _organs)
_ld = NR['S'] @ LEAD; ahead(near_ob, _ld)
if _g and _g['F']: ahead(_teeth[0], np.array([sum(s_ * _ld[v_] for v_, s_ in r_) for r_ in _g['root']])[_g['of']])
else:
    for _t1 in _teeth: ahead(_t1, _ldt)      # (the plain level's own teeth, laid on this one's gum)
_nfo = []
_skin = np.array(sorted({v for q, t in zip(C['faces'], C['ftag']) if t == 'body' for v in q}))
_NF = NEARF.build(C, body=(V[_skin], Z['VN'][_skin]), form=_FO)
# ... every fin stands in a foot of flesh (cage/fin_foot.py): the skin climbs its rays, let into the body as it is drawn
from creature_maker.cage import fin_foot as FOOTF
_SKIN = (NR['V'], [f_ for f_, t_ in zip(NR['faces'], NR['tags']) if t_ not in interior.INNER])
_FEET = {**FOOTF.build(C['fins'], _NF, _FO, _SKIN), **FOOTF.build_pairs(C['fins'], _NF, _FO, _SKIN), **FOOTF.build_tail(C['fins'], _NF, _FO, _SKIN)}; FOOTF.sheathe(_NF)
_thick = lambda r_, ft_: r_ if not ft_ else np.r_[r_[:len(r_) - len(ft_['V'])], FOOTF.flesh(ft_)]      # (a foot is as thick as the body: no sun comes through it)
for k, f in _NF.items():
    _card = C['fins'][k]; _ft = _FEET.get(k); f = FOOTF.begin(f, _ft) if _ft and k[-2:] in ('_L', '_R') else dict(f); _nn = foot_normals(k, f['V'], f, _ft); _hg = fold_of(k, None, f['S'], f['T'])
    if _ft: f.update(F=f['F'] + [[i + len(f['V']) for i in q] for q in _ft['F']], V=np.vstack([f['V'], _ft['V']]), UV=np.vstack([f['UV'], _ft['UV']]), S=FOOTF.vstack([f['S'], _ft['S']]).tocsr()); _nn = np.vstack([_nn, FOOTF.facing(_ft, _nn)])
    _o = mesh_obj('finnear_' + k, f['V'], f['F'], [[f['UV'][i] for i in q] for q in f['F']], fin_m, normals=_nn); _nfo.append(_o)
    colour0(_o, _thick(f['S'] @ (1 - FOOTF.WEB_LESS * np.array(_card['T'])), _ft), *([f['S'] @ np.asarray(a_, float) for a_ in sway_of(C, k)] if _card.get('median') else (None, None)), _hg if _hg is None or not _ft else [np.concatenate(q_) for q_ in zip(_hg, fold_of(k, None, _ft['S']))])
    rigging.bind_groups(_o, rig, {n_: f['S'] @ np.asarray(w_, float) for n_, w_ in RIG.fin_groups(C, k).items()})
NEAR_OBS = [near_ob, rig] + _nfo + (dome_obs or eye_obs) + _organs + _teeth; _np = os.path.join(OUT, 'fish_near.glb')

# ... its fins read the same atlas at the close level's own density (the school's copy is 200-400 px for all the fins together: at half a metre every ray was a smear, 23 Dec)
_swap = []
if LK:
    _fn = ao_style.fin_size(C, _FRn, dict(LK, fin_px_per_m=NEAR_PX_M)); _fn = max(_fn, min(NEAR_PX_LEAST, _FRn))
    for _f, _g in zip(FIN_FILES, ('fin_near_base.png', 'fin_near_normal.png', 'fin_near_orm.png')):
        ao_style.resample(os.path.join(OUT, _f.replace('_ao', '')), (_fn, _fn), _fv, os.path.join(OUT, _g))
    # ... and the skin's own scales, marks and relief run out onto the roots of the side fins and the tail (both sides of a pair read one map)
    _out = [k_ for k_, t_ in enumerate(NR['tags']) if t_ not in interior.INNER + ('lip',)]; _sk = dict(V=NR['V'], faces=[NR['faces'][k_] for k_ in _out], uv=[np.asarray(NR['uv'][k_]) for k_ in _out])
    _rd = lambda n_: np.asarray(_I.open(os.path.join(OUT, n_))).astype(float); _sm = [_rd(n_)[..., :3] for n_ in NEAR_FILES]; _fg = ('fin_near_base.png', 'fin_near_normal.png', 'fin_near_orm.png'); _fm = [_rd(n_) for n_ in _fg]; _bare = [m_.copy() for m_ in _fm]
    for k in ('pectoral_L', 'pelvic_L', 'caudal'):
        if k in _NF and not (k in ('caudal', 'pectoral_L') and k in _FEET):      # (a tail and a side fin have a foot, and it alone wears the skin: under it the fin's own root wore it too, a second ring of scales past the first)
            _fm, _ = NEARF.root_skin(dict(_NF[k], pad=float(k.split('_')[0] in (REC['paint'].get('fins_root') or {}))), _sk, _fm, _sm, bands=[(b_[0](_FO), b_[3]) for b_ in NEARF.FINS._run_on(REC)] if k == 'caudal' else ())
    for k, _ft in ((k_, f_) for k_, f_ in _FEET.items() if k_[-2:] != '_R'):
        if k.startswith('pectoral'):
            _root = {**((REC['paint'].get('fins_root') or {}).get('pectoral') or {}), **((REC['paint'].get('fins_foot') or {}).get('pectoral') or {})}; _fm, _ = NEARF.pair_skin(dict(_ft, V=_ft['look'], real=_ft['V']), _sk, _fm, _sm, root=_root, under=_bare); continue
        _fm, _ = NEARF.root_skin(dict(V=_ft['look'], F=_ft['F1'], UV=_ft['UV'][:_ft['one']], free=_ft['free'] if 'free' in _ft else NEARF.ROOT_SKIN[1] * _ft['bare'] ** FOOTF.SKIN_UP, cols=_ft['one'], rows=1, flesh=FOOTF.FLESH, steep='free' in _ft, rise=_ft['rise'], place=_ft.get('place'), tone=_ft.get('tone'), again=_ft.get('again'), sheet=_NF[k] if C['fins'][k].get('median') else None), _sk, _fm, _sm, bands=[(b_[0](_FO), b_[3]) for b_ in NEARF.FINS._run_on(REC)], under=_bare)
    # ... and the fish stands in the light of its own fins (a belly fin hangs under the belly, a side fin before the flank)
    from mathutils.bvhtree import BVHTree as _BVH
    _bv = _BVH.FromPolygons([tuple(map(float, v_)) for v_ in NR['V']], [tuple(NR['faces'][k_]) for k_ in _out]); _hit = lambda o_, d_: np.array([_bv.ray_cast(tuple(p_), tuple(q_))[0] is not None for p_, q_ in zip(o_, d_)])
    _fm[2] = NEARF.shade_map(C['fins'], _fm[2], _hit, feet=_FEET)
    for _g, _m in zip(_fg, _fm): _I.fromarray(np.clip(_m + 0.5, 0, 255).astype(np.uint8)).save(os.path.join(OUT, _g))
    _e = [FOOTF.comes_out(_FEET[k_]) for k_ in ('pectoral_L', 'pectoral_R') if k_ in _FEET]
    if _e:      # (and round the side fins' feet the flank has their fold, and under them their soft shade)
        _I.fromarray(np.clip(NEARF.folds(dict(_sk, N=NR['VN']), _rd(NEAR_FILES[0]), _e, blades=[NEARF._grid(C['fins'][k_])[0] for k_ in ('pectoral_L', 'pectoral_R') if k_ in _FEET]) + 0.5, 0, 255).astype(np.uint8)).save(os.path.join(OUT, NEAR_FILES[0])); bpy.data.images['near_base'].reload()
    for _f, _g in zip(FIN_FILES, _fg):
        _im = image(_g[:-4], _g, _g != 'fin_near_base.png')
        for _nd in fin_m.node_tree.nodes:
            if _nd.type == 'TEX_IMAGE' and _nd.image and os.path.basename(_nd.image.filepath) == _f: _swap.append((_nd, _nd.image)); _nd.image = _im
    if len(_swap) != len(FIN_FILES): raise SystemExit(f'near fins: {len(_swap)} of {len(FIN_FILES)} maps found in the fin material')
# ... and the lining's own maps
for _f, _g in zip(_li, _ln):
    for _nd in int_m.node_tree.nodes:
        if _nd.type == 'TEX_IMAGE' and _nd.image and os.path.basename(_nd.image.filepath) == _f: _swap.append((_nd, _nd.image)); _nd.image = image(_g[:-4], _g, _g == _ln[1])
_exp(_np, NEAR_OBS)
# the mouth, throat, cheeks and gill covers as one linked system: its whole range as a few shapes on this level (mouth_system.py; the engine adds them up)
from creature_maker import mouth_system as MSYS
# (_exp laid the eyes' own opening into the file, so the level it is held against has it too: up to .009 of a cowfish's length round its eye)
if MSYS.fits(C, V, REC):
    _sh = MSYS.shapes(MSYS.of(C, V, REC)); SW['extras']['mouth_shapes'], _ms = MSYS.write(_np, C, V, REC, dict(NR, V=EYE_FORM.opened(NR['V'], C['eyes'], OPENING) + _ld), _sh)
    # ... and on level 0, the fish of half a metre off, by the same table: with its jaw on a hinge alone the mouth jumped as she came near, a round one from a dark slot, a grin from a V (2 Jan 2027). Its skin is the cage itself, as it stands now
    _v0 = np.empty(3 * len(body.data.vertices)); body.data.vertices.foreach_get('co', _v0); _v0 = _v0.reshape(-1, 3) / S; _v0 = np.stack([_v0[:, 0], _v0[:, 2], -_v0[:, 1]], -1)
    _m0 = MSYS.write(glb, C, V, REC, MSYS.plain(C, _v0), _sh, ('body', 'teeth'))[1]; SW['extras']['mouth_shapes']['level0'] = True; print('MOUTH', _ms, _m0, SW['extras']['mouth_shapes']['off_pct_head'])
finish(_np, -1)
for _nd, _im in _swap: _nd.image = _im
NEAR = dict(NR['stats'], tris_all=tris_of(NEAR_OBS), map_px=_ns, fin_px=_fn if LK else 0, kb=round(os.path.getsize(_np) / 1024), build_s=round(_t_mod.time() - _t, 1)); near_ob.hide_render = True
for _o in _nfo: _o.hide_render = True
for _o in _teeth: _o.hide_render = True
SW['extras']['lod_chain'] = dict(levels=CHAIN, reach0_m=round(REACH0, 3), area_m2=round(A0, 5),
    rule='Unreal-era intake rule (tools/optimise/creature_meter.py K2): level 0 is needed inside reach0 (2 px edges at 1920 px, 90 deg); each level 4 x fewer triangles from twice the distance; from_m = first distance to draw that level')
for _p, _l in [(glb, 0)] + [(os.path.join(OUT, f'fish_LOD{c["lod"]}.glb'), c['lod']) for c in CHAIN[1:]]: finish(_p, _l)
for c in CHAIN[1:]:   # the far levels share one atlas: files beside the GLBs (fish_far_*.png), not embedded in each (EXP-LOD-1)
    _p = os.path.join(OUT, f'fish_LOD{c["lod"]}.glb'); _mv = glbpatch.externalize(_p, {os.path.splitext(f)[0]: f for f in FL.FILES})   # the exporter names an image by its file
    if len(_mv) != len(FL.FILES): raise SystemExit(f'far LOD{c["lod"]}: atlas not externalized ({_mv}): each far GLB would embed its own copy')
    FAR['levels'][c['lod']] = dict(kb=round(os.path.getsize(_p) / 1024)); lods[f'LOD{c["lod"]}']['kb'] = FAR['levels'][c['lod']]['kb']
    FAR.setdefault('shared', {})[f'LOD{c["lod"]}'] = sorted(i.get('uri', '<embedded>') for i in glbpatch.read(_p)[0].get('images', []))
json.dump(dict(SW['extras']), open(os.path.join(OUT, 'swim.json'), 'w'), indent=1, default=float)
stats = dict(glb_kb=round(os.path.getsize(glb) / 1024), objects=len([o for o in LOD0 if o.type == 'MESH' and not o.name.startswith('col_')]))
stats['far'] = FAR; stats['tris_total'] = tris_of(LOD0); stats['normal_specks_fixed'] = SPECKS_FIXED; stats['bones'] = len(rig.data.bones); stats['lods'] = lods; stats['near'] = NEAR; stats['lod_chain'] = SW['extras']['lod_chain']; stats['blender_bake_s'] = bake_s
stats.update(INT_STATS); stats.update(RIG_INFO); stats.update(EXS); stats.update(RG)
stats['teeth'] = dict(TEETH.get('stats') or {}, tris=tris_of(tooth_obs)); stats['eye_shell_tris'] = tris_of(eye_obs); stats['eye_tris_per_eye'] = tris_of(eye_obs) // max(len(C['eyes']), 1)
stats['eye_tris_per_eye_lod1'] = tris_of(eye_discs) // max(len(C['eyes']), 1)   # far LODs draw one flat disc an eye (far_lod.py)
stats['eye_share_of_lod0'] = round(tris_of(eye_obs) / max(tris_of(LOD0), 1), 4)
stats['eye_patch_tris'] = sum(len(f) - 2 for f, t in zip(C['faces'], C['ftag']) if t == 'eye')
stats['clips'] = {n: dict(loop=v['loop']) for n, v in anim_x.items()}; stats['swim_loop_closure_BL'] = SW['loop_err']
stats['collision'] = dict(hulls=len(HUL), coverage=round(cov, 4), hull_over_form_volume=round(vol, 3), verts=[len(h[0]) for h in HUL], bones=[f'spine_{h[2]:02d}' for h in HUL])
json.dump(stats, open(os.path.join(OUT, 'glb_stats.json'), 'w'), default=float); print('EXPORT', stats)
for o in sum(lod_obs.values(), []): o.hide_render = True; o.hide_viewport = True

# ---------------------------------------------------------------- turnaround renders
if '--views' in sys.argv or '--wire' in sys.argv or '--form' in sys.argv:
    smp = int(sys.argv[sys.argv.index('--samples') + 1]) if '--samples' in sys.argv else 32
    scn.render.engine = 'CYCLES'; scn.cycles.samples = smp; scn.cycles.device = 'CPU'
    try: scn.cycles.use_denoising = True
    except Exception: pass
    scn.render.resolution_x, scn.render.resolution_y = 900, 560; scn.render.film_transparent = False
    w = bpy.data.worlds.new('w'); scn.world = w; w.use_nodes = True
    bg = w.node_tree.nodes['Background']; bg.inputs['Color'].default_value = (0.035, 0.05, 0.085, 1); bg.inputs['Strength'].default_value = 2.2
    sun = bpy.data.objects.new('sun', bpy.data.lights.new('sun', 'SUN')); sun.data.energy = 3.2; sun.rotation_euler = (0, math.radians(-20), 0)   # from above and a little ahead: both sides lit alike (was from the fish's right, so side_L and q_above showed the shadow side; coat critique 3, 4 Dec)
    scn.collection.objects.link(sun)
    fill = bpy.data.objects.new('fill', bpy.data.lights.new('fill', 'SUN')); fill.data.energy = 0.8; fill.data.color = (0.6, 0.75, 1.0)
    fill.rotation_euler = (math.radians(180), 0, 0); scn.collection.objects.link(fill)
    scn.view_settings.view_transform = 'AgX' if 'AgX' in [v for v in ['AgX']] else 'Filmic'
    cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); scn.collection.objects.link(cam); scn.camera = cam
    cam.data.type = 'ORTHO'; cam.data.ortho_scale = 0.46 * C['SL_mm'] / 300 * 1.0 * 1.0
    ctr = Vector((0.55 * S, 0, 0)); D = 2.0
    VIEWS = {'side_L': (0, 1, 0), 'side_R': (0, -1, 0), 'top': (0, 0, 1), 'bottom': (0, 0, -1), 'front': (-1, 0, 0), 'back': (1, 0, 0),
             'q_above': (-0.6, 0.7, 0.45), 'q_below': (-0.6, 0.7, -0.45)}
    def shoot(tag, only=None):
        for o in scn.objects:
            if o.type == 'MESH': o.hide_render = o.name.startswith('col_') or '_LOD' in o.name or (only is not None and o.name not in only)
        for vn, d in VIEWS.items():
            if tag != 'view' and vn not in ('side_L', 'q_above', 'front', 'bottom'): continue
            d = Vector(d).normalized(); cam.location = ctr + d * D
            up = Vector((0, 1, 0)) if abs(d.z) > 0.9 else Vector((0, 0, 1))
            if abs(d.z) < 0.9: cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
            else: cam.rotation_euler = (0, 0, 0) if d.z > 0 else (math.pi, 0, 0)
            cam.data.ortho_scale = (0.30 if vn in ('front', 'back') else 0.46) * S / 0.3 * 1.05
            # key light rides with the camera, raised ~50 deg: every view shows its lit side, and vertical fins get light (top-only light left them near-black)
            kd = (d + Vector((0, 0, 1.2))).normalized(); sun.rotation_euler = (-kd).to_track_quat('-Z', 'Y').to_euler()
            scn.render.filepath = os.path.join(OUT, f'{tag}_{vn}.png'); bpy.ops.render.render(write_still=True)
    if '--views' in sys.argv:
        shoot('view')
        # silhouette mask from alpha (P11): the shaded render's colour is not a reliable key
        scn.render.film_transparent = True; d = Vector(VIEWS['side_R']); cam.location = ctr + d * D
        cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler(); cam.data.ortho_scale = 0.46 * S / 0.3 * 1.05
        scn.render.image_settings.color_mode = 'RGBA'; scn.render.filepath = os.path.join(OUT, 'mask_side_R.png'); bpy.ops.render.render(write_still=True)
        scn.render.film_transparent = False; scn.render.image_settings.color_mode = 'RGB'
    if '--wire' in sys.argv:
        scn.render.use_freestyle = True; vl = scn.view_layers[0]; vl.use_freestyle = True
        fs = vl.freestyle_settings; ls = fs.linesets.new('wire') if not fs.linesets else fs.linesets[0]
        ls.select_by_edge_types = True; ls.select_edge_mark = True; ls.select_silhouette = True; ls.select_border = True
        ls.visibility = 'VISIBLE'
        if ls.linestyle is None: ls.linestyle = bpy.data.linestyles.new('wire')
        ls.linestyle.thickness = 0.8; ls.linestyle.color = (0.02, 0.02, 0.02)
        for o in scn.objects:
            if o.type == 'MESH':
                at = o.data.attributes.get('freestyle_edge') or o.data.attributes.new('freestyle_edge', 'BOOLEAN', 'EDGE')
                at.data.foreach_set('value', [True] * len(o.data.edges))
        clay = bpy.data.materials.new('clay'); clay.use_nodes = True; clay.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (0.75, 0.75, 0.75, 1)
        saved = {o.name: list(o.data.materials) for o in scn.objects if o.type == 'MESH'}
        for o in scn.objects:
            if o.type == 'MESH' and not o.name.startswith('eye_cornea'): o.data.materials[0] = clay
        shoot('wire', only=[o.name for o in scn.objects if o.type == 'MESH' and not o.name.startswith('eye_cornea')])
        for o in scn.objects:
            if o.type == 'MESH': o.data.materials[0] = saved[o.name][0]
        scn.render.use_freestyle = False
    if '--form' in sys.argv and os.path.exists(os.path.join(OUT, 'form_mc.npz')):
        Fm = np.load(os.path.join(OUT, 'form_mc.npz'))
        me = bpy.data.meshes.new('form2'); me.from_pydata([B(v) for v in Fm['V']], [], Fm['F'].tolist()); me.update()
        for p in me.polygons: p.use_smooth = True
        clay2 = bpy.data.materials.new('clay2'); clay2.use_nodes = True; clay2.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (0.7, 0.7, 0.72, 1)
        me.materials.append(clay2); fo = bpy.data.objects.new('form', me); scn.collection.objects.link(fo)
        shoot('form', only=['form'])
