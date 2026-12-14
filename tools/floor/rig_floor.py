"""rig_floor 0.7.0: load a layered_floor.py output into a Blender scene (the v8 key-frame rig, scene_v8.py; any Cycles/EEVEE scene).

add(dir, sandm, vc_material=None, hide=None) -> dict(soft=obj, hard=obj, rubble=obj, hard_objs=[...])
  - floor_soft.glb + floor_hard.glb: one continuous floor split by substrate. Both take M_FloorLayers, a copy of the scene's sand material
    (sandm) with the layers mixed in by per-vertex weights sampled from fields.npz at each vertex (so the import's vertex order never
    matters): attribute floorA = (pavement, rubble, shell hash, fine sand), floorB = (ripple strength, sand thickness m, 0, 1).
    Fine sand keeps the sand material as it is (colour, grain, caustic net); ripples turn to cross the current (manifest flow).
  - rubble.glb: the settled pieces, coloured per vertex (rubble_rule v11 reef_rock_rgb); vc_material(kind, attr) if given.
  - hard_objs: what a colony's seat ray may root on (floor_hard + rubble), to join the rig's rock list.
  - hide: objects to hide from render (the old sand plane).
"""
import math, os
import numpy as np
import bpy
from scipy import ndimage

def _sample(fields, key, x, y):
    b = fields['bounds']; r = float(fields['res'])
    i = (y - b[1]) / r; j = (x - b[0]) / r
    return ndimage.map_coordinates(fields[key].astype(np.float32), [i, j], order=1, mode='nearest')

def _import(path):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    for o in new:
        if o.type != 'MESH': o.select_set(False)
    return [o for o in new if o.type == 'MESH']

def _weights(o, F):
    n = len(o.data.vertices); co = np.empty(n * 3, np.float32); o.data.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
    W = np.c_[co, np.ones(n)] @ np.array(o.matrix_world).T; x, y = W[:, 0], W[:, 1]
    A = np.c_[[_sample(F, k, x, y) for k in ('pav', 'rub', 'hash', 'fine')]].T
    s = A.sum(1, keepdims=True); A = np.where(s > 1e-3, A / np.maximum(s, 1e-3), np.array([1.0, 0, 0, 0]))
    B = np.c_[_sample(F, 'ripple', x, y), _sample(F, 't', x, y), _sample(F, 'bed', x, y) if 'bed' in F else np.zeros(n), _sample(F, 'warm', x, y) if 'warm' in F else np.zeros(n)]
    C = np.c_[_sample(F, 'rim', x, y) if 'rim' in F else np.zeros(n), _sample(F, 'crev', x, y) if 'crev' in F else np.zeros(n), np.zeros(n), np.ones(n)]
    for nm, arr in (('floorA', A), ('floorB', B), ('floorC', C)):
        at = o.data.color_attributes.get(nm) or o.data.color_attributes.new(nm, 'FLOAT_COLOR', 'POINT')
        at.data.foreach_set('color', np.c_[arr[:, :3], arr[:, 3:4]].astype(np.float32).ravel())

PLATES_MESH = True

def floor_material(sandm, flow):
    m = sandm.copy(); m.name = 'M_FloorLayers'; N = m.node_tree.nodes; L = m.node_tree.links
    b = next(n for n in N if n.type == 'BSDF_PRINCIPLED')
    sand_col = b.inputs['Base Color'].links[0].from_socket
    sand_h = b.inputs['Normal'].links[0].from_node.inputs['Height'].links[0].from_socket      # SANDM's ripple + grain height
    bump = b.inputs['Normal'].links[0].from_node
    # ripples cross the current: SANDM's wave texture runs its bands along X under a 14 deg mapping; turn the mapping to the flow
    for n in N:
        if n.type == 'MAPPING':
            n.inputs['Rotation'].default_value = (0, 0, math.atan2(flow[1], flow[0]))
        if n.type == 'TEX_WAVE':   # broad soft ripples 0.5-1 m along the current (critic r1 ask c; SANDM's were ~0.34 m)
            n.inputs['Scale'].default_value *= 2.6; n.inputs['Distortion'].default_value = 0.8   # r7: fine ripples 10-15 cm, one direction (critic r6)
        if n.type == 'BUMP': n.inputs['Distance'].default_value = 0.02
    geo = N.new('ShaderNodeNewGeometry')
    fa = N.new('ShaderNodeVertexColor'); fa.layer_name = 'floorA'
    fb = N.new('ShaderNodeVertexColor'); fb.layer_name = 'floorB'
    fc = N.new('ShaderNodeVertexColor'); fc.layer_name = 'floorC'
    sepc = N.new('ShaderNodeSeparateColor'); L.new(fc.outputs['Color'], sepc.inputs[0])
    sep = N.new('ShaderNodeSeparateColor'); L.new(fa.outputs['Color'], sep.inputs[0])
    sepb = N.new('ShaderNodeSeparateColor'); L.new(fb.outputs['Color'], sepb.inputs[0])
    pav, rub, hsh, fine = sep.outputs[0], sep.outputs[1], sep.outputs[2], fa.outputs['Alpha']
    def node(t, **kw):
        n = N.new(t)
        for k, v in kw.items(): setattr(n, k, v)
        return n
    def math_(op, a, b_=None, v=None):
        n = node('ShaderNodeMath', operation=op)
        (L.new(a, n.inputs[0]) if not isinstance(a, (int, float)) else n.inputs[0].__setattr__('default_value', a))
        if b_ is not None: (L.new(b_, n.inputs[1]) if not isinstance(b_, (int, float)) else n.inputs[1].__setattr__('default_value', b_))
        return n.outputs[0]
    def mixc(fac, a, b_):
        n = node('ShaderNodeMix', data_type='RGBA'); L.new(fac, n.inputs['Factor'])
        for sock, v in ((n.inputs[6], a), (n.inputs[7], b_)):
            if isinstance(v, tuple): sock.default_value = (*v, 1)
            else: L.new(v, sock)
        return n.outputs[2]
    def lin(c): return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)
    # pavement: pale limestone with a turf / coralline patina at 0.2-1 m, solution pits darker
    nz = node('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = 3.0; nz.inputs['Detail'].default_value = 4.0; L.new(geo.outputs['Position'], nz.inputs['Vector'])
    pit = node('ShaderNodeTexVoronoi', feature='SMOOTH_F1'); pit.inputs['Scale'].default_value = 9.0; L.new(geo.outputs['Position'], pit.inputs['Vector'])
    # r3 (critic r2): cooler grey, ONE value step darker than the sand; pits and coralline mild (nothing darker than rock shadows)
    patina = mixc(nz.outputs['Fac'], lin((0.52, 0.52, 0.50)), lin((0.43, 0.44, 0.42)))   # r5: cooler neutral, 15-20 % under the sand in frame   # neutral limestone grey (cool grey read blue under water, r3a)
    pinkk = math_('GREATER_THAN', nz.outputs['Fac'], 0.68)
    patina = mixc(math_('MULTIPLY', pinkk, 0.3), patina, lin((0.70, 0.63, 0.63)))
    pavc = mixc(math_('MULTIPLY', math_('LESS_THAN', pit.outputs['Distance'], 0.18), 0.35), patina, lin((0.52, 0.53, 0.50)))
    # shell hash: the sand, coarser and paler, with whole-shell flecks 1-3 cm (bright) and a few dark grains
    fl = node('ShaderNodeTexVoronoi'); fl.inputs['Scale'].default_value = 45.0; fl.inputs['Randomness'].default_value = 1.0; L.new(geo.outputs['Position'], fl.inputs['Vector'])
    fle = math_('LESS_THAN', fl.outputs['Distance'], 0.22)
    one = math_('ADD', fl.outputs['Distance'], 1e9); one = math_('GREATER_THAN', one, 0.0)   # constant 1 as a socket
    hashc0 = mixc(math_('MULTIPLY', fle, 0.3), mixc(math_('MULTIPLY', one, 0.5), sand_col, lin((0.74, 0.71, 0.63))), lin((0.90, 0.88, 0.82)))   # coarse shell sand: a value step darker, NOT warmer (r2: a second warm vs the orange accent)
    hashc = mixc(math_('MULTIPLY', fb.outputs['Alpha'], 0.6), hashc0, lin((0.80, 0.70, 0.55)))   # r4: warmer, coarser band round the aprons
    # under the rubble pieces: sand caught between them, darkened by the pieces' shade
    rubc = mixc(math_('MULTIPLY', one, 0.45), sand_col, lin((0.62, 0.60, 0.54)))
    # weighted sum
    def scale(c, w):
        n = node('ShaderNodeVectorMath', operation='SCALE'); L.new(c, n.inputs[0]); L.new(w, n.inputs['Scale']); return n.outputs[0]
    def add(a, b_):
        n = node('ShaderNodeVectorMath', operation='ADD'); L.new(a, n.inputs[0]); L.new(b_, n.inputs[1]); return n.outputs[0]
    bedc = mixc(math_('MULTIPLY', one, 0.85), sand_col, lin((0.62, 0.58, 0.45)))   # organic sediment pocket under the meadow (r4: ~25 % darker)
    rim = math_('MULTIPLY', math_('MULTIPLY', sepb.outputs[2], math_('SUBTRACT', 1.0, sepb.outputs[2])), 4.0)   # its edge band
    det = math_('MULTIPLY', rim, math_('LESS_THAN', fl.outputs['Distance'], 0.35))
    bedc = mixc(math_('MULTIPLY', det, 0.7), bedc, lin((0.45, 0.40, 0.30)))      # detritus rim: dark flecks (leaf litter) round the pocket
    finec = mixc(sepb.outputs[2], sand_col, bedc)
    # r6: the slab's EDGE: clean pale sand lapping its rim, the lip's shade on the first band of rock
    pale = node('ShaderNodeVectorMath', operation='SCALE'); L.new(sand_col, pale.inputs[0]); pale.inputs['Scale'].default_value = 1.12
    finec = mixc(math_('MULTIPLY', sepc.outputs[0], 0.8), finec, pale.outputs[0])
    hashc = mixc(math_('MULTIPLY', sepc.outputs[0], 0.6), hashc, pale.outputs[0])
    dk = node('ShaderNodeVectorMath', operation='SCALE'); L.new(pavc, dk.inputs[0]); dk.inputs['Scale'].default_value = 0.72
    pavc = mixc(sepc.outputs[1], pavc, dk.outputs[0])
    if PLATES_MESH:
        pavc = hashc   # r7: the pavement is its own plate meshes (plates.glb); under/round them the floor is coarse lag
    else:          # floor 0.13 (Fable r13): the pavement is the bedrock surface itself: warm grey limestone ~0.85-0.9 of shaded sand in frame,
                   # solution-pit mottle (p90/p10 >= 1.25), never the cool value of a caustic shadow
        lime = mixc(nz.outputs['Fac'], lin((0.64, 0.61, 0.55)), lin((0.55, 0.52, 0.47)))   # measured f16b: (0.76,..) landed at sand value
        pavc = mixc(math_('MULTIPLY', math_('LESS_THAN', pit.outputs['Distance'], 0.2), 0.45), lime, lin((0.46, 0.44, 0.40)))
    col = add(add(scale(pavc, pav), scale(rubc, rub)), add(scale(hashc, hsh), scale(finec, fine)))
    sw = os.environ.get('AO_FLOOR_SANDWARM', '')   # Gary 14 Dec: "sand can be warmer ... inviting, alive and soft": linear r,g,b multiplier on every sand class
    if sw:
        mw = N.new('ShaderNodeVectorMath'); mw.operation = 'MULTIPLY'; L.new(col, mw.inputs[0])
        mw.inputs[1].default_value = tuple(float(v) for v in sw.split(','))[:3]; col = mw.outputs[0]
    L.new(col, b.inputs['Base Color'])
    # height: ripples only where the field says (strength) and only on sand; hash lumps; pavement pits and a rough skin
    rip = math_('MULTIPLY', sand_h, math_('MULTIPLY', math_('ADD', math_('MULTIPLY', sepb.outputs[0], 0.85), 0.15), fine))
    hl = math_('MULTIPLY', math_('MULTIPLY', fl.outputs['Distance'], -0.012), hsh)
    ph = math_('MULTIPLY', math_('ADD', math_('MULTIPLY', pit.outputs['Distance'], 0.03), math_('MULTIPLY', nz.outputs['Fac'], 0.035)), pav)   # r4: rock grain, so caustics break on it (r3: same smoothness as sand)   # r2b: calmer skin (r2 read crinkled)
    L.new(math_('ADD', math_('ADD', rip, hl), ph), bump.inputs['Height'])
    b.inputs['Roughness'].default_value = 0.92
    return m

def add(d, sandm, vc_material=None, hide=None, flow=(0.7, -0.7)):
    F = dict(np.load(os.path.join(d, 'fields.npz')))
    for o in (hide or []): o.hide_render = True; o.hide_viewport = True
    global PLATES_MESH; PLATES_MESH = os.path.exists(os.path.join(d, 'plates.glb'))
    fm = floor_material(sandm, flow); out = dict(hard_objs=[])
    for nm in ('floor_soft', 'floor_hard', 'floor_far'):
        p = os.path.join(d, nm + '.glb')
        if not os.path.exists(p): continue
        for o in _import(p):
            _weights(o, F); o.data.materials.clear(); o.data.materials.append(fm); o.name = nm
            for poly in o.data.polygons: poly.use_smooth = True
            out[nm.split('_')[1]] = o
            if nm == 'floor_hard': out['hard_objs'].append(o)
    p = os.path.join(d, 'rubble.glb')
    if os.path.exists(p):
        for o in _import(p):
            attr = o.data.color_attributes[0].name if len(o.data.color_attributes) else ''
            o.data.materials.clear()
            if vc_material: o.data.materials.append(vc_material('rubble', attr, None))
            for poly in o.data.polygons: poly.use_smooth = True   # r6: rounded blocks
            o.name = 'floor_rubble'; out['rubble'] = o; out['hard_objs'].append(o)
    p = os.path.join(d, 'plates.glb')   # r7: limestone plates in the rock family: vertex colour + fine bioerosion pit bump (1.5-3 cm)
    if os.path.exists(p):
        for o in _import(p):
            attr = o.data.color_attributes[0].name if len(o.data.color_attributes) else ''
            o.data.materials.clear()
            if vc_material:
                pm = vc_material('rock', attr, None).copy(); pm.name = 'M_FloorPlates'; Np = pm.node_tree.nodes; Lp = pm.node_tree.links
                bp = next(n for n in Np if n.type == 'BSDF_PRINCIPLED'); bp.inputs['Roughness'].default_value = 0.85
                gp = Np.new('ShaderNodeNewGeometry'); vo = Np.new('ShaderNodeTexVoronoi'); vo.feature = 'SMOOTH_F1'; vo.inputs['Scale'].default_value = 50.0
                Lp.new(gp.outputs['Position'], vo.inputs['Vector'])
                bmp = Np.new('ShaderNodeBump'); bmp.inputs['Distance'].default_value = 0.007; Lp.new(vo.outputs['Distance'], bmp.inputs['Height'])
                Lp.new(bmp.outputs['Normal'], bp.inputs['Normal'])
                o.data.materials.append(pm)
            for poly in o.data.polygons: poly.use_smooth = True
            o.name = 'floor_plates'; out['plates'] = o; out['hard_objs'].append(o)
    p = os.path.join(d, 'shoots.glb')   # stray seagrass shoots in the meadow fringe (r3)
    if os.path.exists(p):
        for o in _import(p):
            attr = o.data.color_attributes[0].name if len(o.data.color_attributes) else ''
            o.data.materials.clear()
            if vc_material: o.data.materials.append(vc_material('grass', attr, None))
            o.name = 'floor_shoots'; out['shoots'] = o
    return out
