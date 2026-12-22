"""bake_surfaces.py 0.7.0 (Audit lagoon slice gaps thread, 28 Nov 2026; 0.2.0 lagoon surfaces thread, 11 Dec): the key frame's own rock and coral materials, baked into
game textures for the dressed lagoon pieces.

WHY (gap audit, 28 Nov): in the game every dress piece is drawn from its vertex colour only (kf_paint.py evaluates the key frame
material family once per vertex; look/seabed_surface.gdshader has no textures). kf_paint says what it leaves out: the 10-30 cm
form (real displacement in the key frame) and the 0.25-6 m near detail maps. So the rocks read as smooth clay next to v7c. This
tool is the missing half of that port, done the game way: the offline material is baked once per piece, the runtime reads maps.

WHAT: per piece, with the key frame family (papers/.../keyframe/v7/kf_family_v7.py, the v7c rig's file and settings):
  - UVs: Blender Smart UV Project when the piece has none (island margin for mip safety).
  - BC (sRGB): the family's base colour with its fine detail OFF (a far camera: Near = 0). Fine grain stays a runtime job
    (triplanar tiles fading with distance, same tiles and fade as kf_family's _detail), because a texel here is ~1-2 cm.
  - N (tangent space, OpenGL +Y): the family's normal with displacement as BUMP, i.e. the 10-30 cm form (_form mounds, lips,
    crevices at KF_ROCK_FORM 0.3 as v7c) plus the zones' broad bump. The silhouette keeps the mesh's own form.
  - ORM: R = Cycles AO (0.5 m, the family's Hollow distance), G = roughness, B = form height (for the runtime grain mix).
0.2.0 (11 Dec): ONE colour source. The albedo stays the piece's COLOR_0 from kf_paint.py, which carries the Godot art direction the
  Fable critiques set (sage tops TOP_CHROMA 0.5, WALL_DARK/CHROMA, table salmon); a BC baked from the raw Blender family brought back
  the lime tops and the saturated table (measured 11 Dec: table green x0.43, patch rock C* 17 -> 31). So BC is no longer baked by
  default (BAKE_BC=1 for comparisons); the bake adds only what the vertex paint cannot carry: N (form) and ORM (R = AO, G = roughness,
  B = 0), one packed map instead of two. Per-pass samples: colour/normal/roughness 4, AO BAKE_SPP.
Run: bpyenv python3 bake_surfaces.py <pieces_dir> <out_dir> [piece ...]   (env BAKE_RES=2048 (max) BAKE_TEXEL BAKE_SPP=16 BAKE_BC=0 BAKE_HIGH=1 (round 2: N from the subdivided + displaced copy; BAKE_CAGE m) BAKE_HIGH_DIR=<dir with <piece>_hero.glb> (authored high mesh as N source) KF_FAMILY=...)
"""
import os, sys, math, json, importlib.util
import bpy

KF = '/mnt/project-files/papers/process/art_bible/style_level/keyframe/v7/kf_family_v7.py'
ROCK_FORM = os.environ.get('BAKE_ROCK_FORM', '0.3')   # v7c: KF_ROCK_FORM 0.3 (keyframe-rerender, 28 Nov); style A form round may raise it

def kind_of(name):
    n = name.lower()
    # one rule with dress_cell._kind (and the level tool's rules.js): skirts are sand, kit SB_ heads and grown v8 heads/bommies/pinnacles
    # are rock. Was 'sb_bommie' only, so no v8 rock piece was ever baked and the game drew them in plain vertex paint (18 Dec, v8 gv8 fault 2)
    if n.startswith('sb_skirt') or n.endswith('_skirt') or '_skirt_' in n: return None
    if n.startswith(('sb_bommie', 'v8_head_', 'v8_bommie_', 'v8_pinnacle_')): return 'rock'
    for k in ('table', 'brain', 'boulder', 'staghorn', 'finger'):
        if k in n: return 'coral_' + k
    return None

def res_for(o, kind):
    """Texture size from the piece's own surface: a texel of BAKE_TEXEL m (rock 1 cm: the 10-30 cm form is 10+ texels; coral 5 mm: brain
    lobes and table grooves are 2-3 cm), x1.6 for Smart UV's packing loss, next power of two, 256..BAKE_RES (2048). Was a fixed 2048 for
    every rock (a 3 m bommie got the 11 m arch's size: 4x the memory for nothing)."""
    area = sum(p.area for p in o.data.polygons)
    t = float(os.environ.get('BAKE_TEXEL', 0.01 if kind == 'rock' else 0.005))
    want = math.sqrt(area * 1.6) / t
    return int(min(int(os.environ.get('BAKE_RES', 2048)), max(256, 2 ** math.ceil(math.log2(max(want, 1.0))))))

def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def load_piece(path, nm):
    """The piece's drawn mesh (the node named like the file); its _COL_ hulls stay untouched and travel back out with it."""
    bpy.ops.import_scene.gltf(filepath=path)
    ms = [o for o in bpy.context.scene.objects if o.type == 'MESH' and '_COL_' not in o.name]
    o = next((m for m in ms if m.name == nm), ms[0])
    for h in bpy.context.scene.objects:   # the hulls wrap the piece: hidden from the bake's rays, or the AO bakes black
        if '_COL_' in h.name: h.hide_render = True
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
    return o

def ensure_uv(o):
    me = o.data
    if os.environ.get('BAKE_REUV', '1') == '1' or len(me.uv_layers) == 0:   # the pieces' TEXCOORD sets are data channels (flow, trough, grass), never an unwrap
        while len(me.uv_layers): me.uv_layers.remove(me.uv_layers[0])
        me.uv_layers.new(name='bake')
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
        # glTF import keeps every corner split (per-corner colour/normal): weld first, or each triangle becomes its own UV island
        bpy.ops.mesh.remove_doubles(threshold=1e-5)
        bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.004, area_weight=1.0)
        bpy.ops.object.mode_set(mode='OBJECT')
    else:
        me.uv_layers.active_index = 0
    me.uv_layers[0].active_render = True

def family(tex_dir):
    os.environ['KF_ROCK_FORM'] = ROCK_FORM
    spec = importlib.util.spec_from_file_location('kf_family', os.environ.get('KF_FAMILY', KF))
    m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
    return m, m.build_family(bpy, tex_dir=tex_dir, near=(0.5, 6.0))

def far_camera():
    cam = bpy.data.objects.new('far', bpy.data.cameras.new('far')); bpy.context.scene.collection.objects.link(cam)
    cam.location = (0, 0, 500.0); bpy.context.scene.camera = cam   # View Distance >> 6 m: the family's fine detail is off

def fill_empty(px, covered):
    """Pull-push fill of the texels no UV island covers (the bake leaves them 0): each empty texel takes the mean of the covered ones
    at the finest level that has any. Without it the lower mips mix black into every island edge: AO seams darken with distance."""
    import numpy as np
    levels = [(px * covered[..., None], covered.astype(np.float32))]
    while levels[-1][0].shape[0] > 1:
        c, w = levels[-1]; h = c.shape[0] // 2
        c2 = c[:2 * h, :2 * h].reshape(h, 2, h, 2, -1).sum((1, 3)); w2 = w[:2 * h, :2 * h].reshape(h, 2, h, 2).sum((1, 3))
        levels.append((c2, w2))
    full = levels[-1][0] / np.maximum(levels[-1][1], 1e-6)[..., None]
    for c, w in reversed(levels[:-1]):
        up = np.repeat(np.repeat(full, 2, 0), 2, 1)[:c.shape[0], :c.shape[1]]
        full = np.where(w[..., None] > 0, c / np.maximum(w, 1e-6)[..., None], up)
    return full

def denoise(x, covered, sigma):
    """0.5.0 (13 Dec, Fable v8 r5 "fine rock speckle under the clearer light"): Cycles AO at BAKE_SPP 16 and roughness at 4 spp are
    per-texel noise (arch ORM: R fine-band std 0.096 vs 0.116 for the whole 1.5-8 texel band). AO at a 0.5 m distance has no real
    detail under a few cm, so the map is smoothed inside its UV islands (normalized gaussian: texels outside an island neither give
    nor take, so island edges don't pick up the fill)."""
    import numpy as np
    from scipy.ndimage import gaussian_filter
    if sigma <= 0: return x
    w = covered.astype(np.float32)
    return np.where(covered, gaussian_filter(x * w, sigma) / np.maximum(gaussian_filter(w, sigma), 1e-6), x)

def uv_covered(glb, res):
    """The texels a baked piece's UV0 islands cover (for denoising a map baked before 0.5.0). Reads the GLB directly (trimesh drops
    UV0 when the piece also has vertex colour); _COL_ hulls skipped."""
    import json, struct, numpy as np
    from PIL import Image, ImageDraw
    b = open(glb, 'rb').read(); jl = struct.unpack('<I', b[12:16])[0]; J = json.loads(b[20:20 + jl]); B = b[20 + jl + 8:]
    def acc(k):
        a = J['accessors'][k]; v = J['bufferViews'][a['bufferView']]; o = v.get('byteOffset', 0) + a.get('byteOffset', 0)
        n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]; dt = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8}[a['componentType']]
        st = v.get('byteStride', 0) or n * np.dtype(dt).itemsize
        raw = np.frombuffer(B, np.uint8, count=st * (a['count'] - 1) + n * np.dtype(dt).itemsize, offset=o)
        return np.lib.stride_tricks.as_strided(raw.view(dt) if st == n * np.dtype(dt).itemsize else np.frombuffer(B, dt, count=a['count'] * st // np.dtype(dt).itemsize, offset=o).reshape(a['count'], -1)[:, :n], (a['count'], n)) if False else (np.frombuffer(B, dt, count=a['count'] * n, offset=o).reshape(-1, n) if st == n * np.dtype(dt).itemsize else np.frombuffer(B, dt, count=a['count'] * st // np.dtype(dt).itemsize, offset=o).reshape(a['count'], -1)[:, :n])
    im = Image.new('L', (res, res), 0); d = ImageDraw.Draw(im)
    for m in J['meshes']:
        if '_COL_' in m.get('name', ''): continue
        for pr in m['primitives']:
            if 'TEXCOORD_0' not in pr['attributes'] or 'indices' not in pr: continue
            uv = acc(pr['attributes']['TEXCOORD_0']).astype(np.float64); F = acc(pr['indices']).reshape(-1, 3)
            P = uv * res   # glTF UV origin is top-left, as PIL's
            for f in F: d.polygon([tuple(P[k]) for k in f], fill=255, outline=255)
    from scipy.ndimage import binary_dilation
    return binary_dilation(np.asarray(im) > 0, iterations=8)   # + the bake's 8 texel margin, as the bake's own coverage

HIGH_MATS = ('KF_Rock', 'KF_Coral_boulder')   # kf_family _DISPLACED: the materials the key frame displaces for real (prepare_rock)

def _n_relative(nd, ns):
    """Tangent normal nd re-expressed in the frame where ns is up (the rotation taking ns to +Z, applied to nd): detail of nd over ns.
    Returns flat RGBA pixels for a Blender image."""
    import numpy as np
    ns = ns / np.maximum(np.linalg.norm(ns, axis=2, keepdims=True), 1e-6); nd = nd / np.maximum(np.linalg.norm(nd, axis=2, keepdims=True), 1e-6)
    z = np.array([0, 0, 1.0], np.float32)
    ax = np.cross(ns, z); s = np.linalg.norm(ax, axis=2, keepdims=True); c = ns[..., 2:3]
    k = ax / np.maximum(s, 1e-6)
    # Rodrigues: v cos + (k x v) sin + k (k.v)(1 - cos)
    v = nd * c + np.cross(k, nd) * s + k * np.sum(k * nd, axis=2, keepdims=True) * (1 - c)
    v = np.where(s > 1e-6, v, nd); v[..., 2] = np.maximum(v[..., 2], 0.05)
    v /= np.linalg.norm(v, axis=2, keepdims=True)
    px = np.ones(nd.shape[:2] + (4,), np.float32); px[..., :3] = v * 0.5 + 0.5
    return px.ravel()

def make_high(o, mat):
    """0.3.0 (round 2, 11 Dec): the surface the key frame actually renders. kf_family's prepare_rock subdivides each displaced piece
    (Catmull-Clark, 2 levels) and the material displaces it for real (_form mounds, lips, crevices; displacement BOTH). That rounding
    is why the v7c arch reads as soft lumps where the raw game mesh shows flutes and facets. A copy of the piece gets the same
    subdivision and true displacement; its normal is then baked onto the game mesh (selected to active)."""
    hi = o.copy(); hi.data = o.data.copy(); hi.name = o.name + '_high'; bpy.context.scene.collection.objects.link(hi)
    md = hi.modifiers.new('kf_subdiv', 'SUBSURF'); md.subdivision_type = 'CATMULL_CLARK'
    md.levels = md.render_levels = int(os.environ.get('BAKE_HIGH_LEVELS', 2))
    mh = mat.copy(); mh.name = mat.name + '_high'; mh.displacement_method = 'BOTH'
    hi.data.materials.clear(); hi.data.materials.append(mh)
    return hi

def load_hero(d, nm, mat):
    """0.4.0 (11 Dec): an authored high mesh as the normal source. BAKE_HIGH_DIR/<piece>_hero.glb is the same colony grown at hero
    detail (colony.js C.build detail 'hero', e.g. the table's upright branchlet bed that the view mesh can only carry as speckle).
    Same frame as the piece; the bake casts its normal onto the piece's own mesh (selected to active, short cage)."""
    path = os.path.join(d, nm + '_hero.glb') if d else ''
    if not path or not os.path.exists(path): return None
    before = set(bpy.context.scene.objects); bpy.ops.import_scene.gltf(filepath=path)
    new = [x for x in bpy.context.scene.objects if x not in before and x.type == 'MESH']
    for x in new: x.name = nm + '_hero'
    hi = new[0]; hi.data.materials.clear(); hi.data.materials.append(mat)
    print('HERO', path, len(hi.data.polygons))
    return hi

def bake(o, mat, res, out, name, hero=None):
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'
    sc.cycles.samples = int(os.environ.get('BAKE_SPP', 16)); sc.render.bake.margin = 8
    o.data.materials.clear(); o.data.materials.append(mat); mat.displacement_method = 'BUMP'
    nt = mat.node_tree; imgs = {}
    def target(tag, srgb):
        im = bpy.data.images.new('%s_%s' % (name, tag), res, res, alpha=False, float_buffer=not srgb)
        im.colorspace_settings.name = 'sRGB' if srgb else 'Non-Color'
        n = nt.nodes.new('ShaderNodeTexImage'); n.image = im; n.select = True; nt.nodes.active = n
        imgs[tag] = im; return n
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
    spp = sc.cycles.samples; sc.cycles.samples = 4
    if os.environ.get('BAKE_BC', '0') == '1':
        target('BC', True);   sc.render.bake.use_pass_direct = False; sc.render.bake.use_pass_indirect = False; sc.render.bake.use_pass_color = True
        bpy.ops.object.bake(type='DIFFUSE')
    target('N', False);   sc.render.bake.normal_space = 'TANGENT'
    hi = hero if hero is not None else (make_high(o, mat) if os.environ.get('BAKE_HIGH', '0') == '1' and any(mat.name.startswith(m) for m in HIGH_MATS) else None)
    if hi is not None:   # high-to-low: the normal of the surface the key frame renders, cast onto the game mesh
        hi.select_set(True); o.select_set(True); bpy.context.view_layer.objects.active = o
        b = sc.render.bake; b.use_selected_to_active = True; b.cage_extrusion = float(os.environ.get('BAKE_CAGE', 0.03 if hero is not None else 0.10)); b.max_ray_distance = 2.0 * b.cage_extrusion
        bpy.ops.object.bake(type='NORMAL')
        if hero is None and os.environ.get('BAKE_N_DETAIL', '1') == '1':
            # 0.7.0 (19 Dec, v8 pair r2: hard-edged dark blotch where the bommie's column meets its shelf; flat N map removes it): the
            # high copy is Catmull-Clark subdivided AND displaced, and the subdivision alone rounds every concave junction into a fillet
            # whose normal differs from the game mesh by 20-35 deg, per UV island. That term is not the key frame's form (it is the
            # game mesh's own crease, which its vertex normals already shade). Bake the subdivided-only copy too and keep only what the
            # displacement adds: the displaced normal re-expressed relative to the subdivided one.
            import numpy as np
            nd = np.array(imgs['N'].pixels[:], dtype=np.float32).reshape(res, res, 4)[..., :3] * 2 - 1
            plain = bpy.data.materials.new('plain_high'); plain.use_nodes = True
            hi.data.materials.clear(); hi.data.materials.append(plain)
            bpy.ops.object.bake(type='NORMAL')
            ns = np.array(imgs['N'].pixels[:], dtype=np.float32).reshape(res, res, 4)[..., :3] * 2 - 1
            imgs['N'].pixels.foreach_set(_n_relative(nd, ns))
        b.use_selected_to_active = False; bpy.data.objects.remove(hi, do_unlink=True)   # the source never travels out with the piece
    else:
        bpy.ops.object.bake(type='NORMAL')
    target('R', False);   bpy.ops.object.bake(type='ROUGHNESS')
    sc.cycles.samples = spp
    target('AO', False);  sc.world = sc.world or bpy.data.worlds.new('w'); sc.world.light_settings.distance = 0.5; bpy.ops.object.bake(type='AO')
    files = {}
    import numpy as np
    if 'N' in imgs and os.environ.get('BAKE_N_CLEAN', '1') == '1':
        # 0.6.0 (19 Dec, v8 blind pair: black specks along a mound's lip): selected-to-active rays at a concave lip or an island edge
        # hit the high mesh's far side and write normals tilted past 70 deg (tangent z < 0.35, which no 10-30 cm form bump makes).
        # Those texels are dropped and refilled from their valid neighbours (pull-push), then renormalised.
        im = imgs['N']; v = np.array(im.pixels[:], dtype=np.float32).reshape(res, res, 4)[..., :3] * 2 - 1
        cov = np.array(imgs['AO'].pixels[:], dtype=np.float32).reshape(res, res, 4)[..., 0] > 0.0 if 'AO' in imgs else np.ones((res, res), bool)
        ok = cov & (v[..., 2] >= 0.35)
        print('N clean: dropped %d of %d covered texels' % (int((cov & ~ok).sum()), int(cov.sum())))
        v = fill_empty(v, ok); v /= np.maximum(np.linalg.norm(v, axis=2, keepdims=True), 1e-6)
        px = np.ones((res, res, 4), np.float32); px[..., :3] = v * 0.5 + 0.5; im.pixels.foreach_set(px.ravel())
    for tag in ('BC', 'N'):
        if tag in imgs:
            im = imgs[tag]; im.filepath_raw = os.path.join(out, 'T_%s_%s.png' % (name, tag)); im.file_format = 'PNG'; im.save(); files[tag] = im.filepath_raw
    # ORM: R = AO, G = roughness, B = 0 (one map for the runtime instead of two)
    import numpy as np
    ao = np.array(imgs['AO'].pixels[:], dtype=np.float32).reshape(res, res, 4)[..., 0]
    ro = np.array(imgs['R'].pixels[:], dtype=np.float32).reshape(res, res, 4)[..., 0]
    orm = bpy.data.images.new('%s_ORM' % name, res, res, alpha=False, float_buffer=False); orm.colorspace_settings.name = 'Non-Color'
    # 0.6.1 (19 Dec, v8 pair r2: "scratchy dark hatch" under the near mound's lip): the smoothing is a length on the rock, not a texel
    # count. 2.5 texels was 2.5 cm at the 1 cm rock texel, but only 7.5 mm on the near mound's 3 mm map, so its AO noise read as hatching.
    # BAKE_AO_SIGMA_M (default 0.025 m = the old 2.5 texels at 1 cm); BAKE_AO_SIGMA (texels) still overrides; 0 = off.
    texel_m = math.sqrt(sum(p.area for p in o.data.polygons) * 1.6) / res
    sg = float(os.environ['BAKE_AO_SIGMA']) if 'BAKE_AO_SIGMA' in os.environ else float(os.environ.get('BAKE_AO_SIGMA_M', 0.025)) / max(texel_m, 1e-6)
    print('AO denoise sigma %.2f texels (texel %.1f mm)' % (sg, texel_m * 1000))
    ao = denoise(ao, ao > 0.0, sg); ro = denoise(ro, ao > 0.0, sg)
    px = np.ones((res, res, 4), np.float32); px[..., 0] = ao; px[..., 1] = ro; px[..., 2] = 0.0
    px[..., :3] = fill_empty(px[..., :3], ao > 0.0)
    orm.pixels.foreach_set(px.ravel()); orm.filepath_raw = os.path.join(out, 'T_%s_ORM.png' % name); orm.file_format = 'PNG'; orm.save()
    files['ORM'] = orm.filepath_raw
    return files

def main():
    a = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
    if a and a[0] == 'denoise':   # denoise <baked piece.glb> <T_..._ORM.png in> <out png>: a map baked before 0.5.0, without a rebake
        import numpy as np
        from PIL import Image
        m = np.asarray(Image.open(a[2]).convert('RGB')).astype(np.float32) / 255; cov = uv_covered(a[1], m.shape[0])
        sg = float(os.environ.get('BAKE_AO_SIGMA', 2.5))
        for c in (0, 1): m[..., c] = denoise(m[..., c], cov, sg)
        m = fill_empty(m, cov); Image.fromarray(np.clip(m * 255 + 0.5, 0, 255).astype(np.uint8)).save(a[3]); return
    if a and a[0] == 'denoise_n':   # denoise_n <baked piece.glb> <T_..._N.png in> <out png>: keep the FORM band of the normal map only
        # (Fable v8 r7b: the arch still read as grain after the ORM denoise. Its N map carries the displaced high mesh's 1-3 cm relief,
        # which a renderer without texture mips (the Cycles rig) aliases into pixel grain at 3-8 m; the game's mips average it to a
        # flat tone anyway). Low-pass inside the islands (BAKE_N_SIGMA texels, default 3), renormalise.
        import numpy as np
        from PIL import Image
        m = np.asarray(Image.open(a[2]).convert('RGB')).astype(np.float32) / 255; cov = uv_covered(a[1], m.shape[0])
        sg = float(os.environ.get('BAKE_N_SIGMA', 3.0)); v = m * 2 - 1
        for c in range(3): v[..., c] = denoise(v[..., c], cov, sg)
        v /= np.maximum(np.linalg.norm(v, axis=2, keepdims=True), 1e-6); m = fill_empty(v * 0.5 + 0.5, cov)
        Image.fromarray(np.clip(m * 255 + 0.5, 0, 255).astype(np.uint8)).save(a[3]); return
    pieces, out = a[0], a[1]; only = a[2:]
    tex = os.environ.get('BAKE_TEX', os.path.join(os.path.dirname(__file__), '../../assets/world/worldtex'))
    os.makedirs(out, exist_ok=True); log = {}
    names = only or sorted(f[:-4] for f in os.listdir(pieces) if f.endswith('.glb'))
    for nm in names:
        k = kind_of(nm)
        if k is None: continue
        clear(); far_camera()
        o = load_piece(os.path.join(pieces, nm + '.glb'), nm); ensure_uv(o)
        fm, fam = family(tex)
        mat = fam['KF_Rock'] if k == 'rock' else (fam.get('KF_Coral_' + k[6:]) or fam['KF_Coral'])
        if k == 'rock' and hasattr(fm, 'receive'):
            try: fm.receive(o)
            except Exception as e: print('receive skipped', e)
        hero = load_hero(os.environ.get('BAKE_HIGH_DIR', ''), nm, mat)
        r = res_for(o, k); files = bake(o, mat, r, out, nm, hero)
        # the UVs used for the bake travel with the piece: write it back out beside the maps
        bpy.ops.export_scene.gltf(filepath=os.path.join(out, nm + '.glb'), export_format='GLB', use_selection=False,
                                  export_materials='NONE', export_vertex_color='ACTIVE', export_attributes=True, export_tangents=True)
        log[nm] = dict(kind=k, res=r, files=files, tris=sum(len(p.vertices) - 2 for p in o.data.polygons))
        print('BAKED', nm, json.dumps(log[nm]))
    json.dump(log, open(os.path.join(out, 'bake_log.json'), 'w'), indent=1)

if __name__ == '__main__':
    main()
