"""accent_vis.py <manifest> <pieces dir> <reef.glb> <accent.glb> [cams key,wide,player] [res 480x270]: how much of an accent group a rig
camera sees (coherence lead r7j: five crown spires hid behind the crown plate; changed pixels 0.3-0.5 %). Cycles CPU, flat emission colours (Workbench needs EGL):
the manifest's pieces (dress seat rules approximated: seat 'hard' = highest rock hit + at z) and the reef GLB as grey occluders, the accent
GLB red. Prints per camera: accent pixels visible, share of the frame, share of the accent's own unoccluded pixels, and the highest
visible accent pixel row (top of frame = 0) so a 'breaks the silhouette' read is measurable. Writes /tmp/accent_vis_<cam>.png.
Needs pip bpy (Blender as a module). Cameras from the manifest's cams_v8, then cams."""
import bpy, json, sys, math, os
import numpy as np
from mathutils import Vector
a = sys.argv[1:]
MAN = json.load(open(a[0])); SD, REEF, ACC = a[1], a[2], a[3]
CAMS = (a[4] if len(a) > 4 else 'key,wide,player').split(','); RX, RY = map(int, (a[5] if len(a) > 5 else '480x270').split('x'))
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
ROCK = ('SB_', 'v8_head_', 'v8_bommie_', 'v8_pinnacle_')
def imp(path):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=path); return [o for o in bpy.data.objects if o not in before]
def place(it, objs):
    h = bpy.data.objects.new('h', None); sc.collection.objects.link(h)
    h.location = tuple(it['at']); h.rotation_euler = (0, 0, float(it.get('rot', 0))); h.scale = (float(it.get('s', 1)),) * 3
    for o in objs:
        if o.parent is None: o.parent = h
    return h
rocks = []
for it in MAN['items']:
    if not it['p'].startswith(ROCK) or 'skirt' in it['p'].lower(): continue
    f = f"{SD}/{it['p']}.glb"
    if os.path.exists(f): place(it, imp(f)); rocks.append(it)
bpy.context.view_layer.update()
rmesh = [o for o in bpy.data.objects if o.type == 'MESH']
def top(x, y):
    best = None
    for o in rmesh:
        inv = o.matrix_world.inverted(); p0 = inv @ Vector((x, y, 20.0)); d = (inv.to_3x3() @ Vector((0, 0, -1))).normalized()
        ok, loc, n, fi = o.ray_cast(p0, d)
        if ok:
            z = (o.matrix_world @ loc).z; best = z if best is None or z > best else best
    return best
for it in MAN['items']:
    if it['p'].startswith(ROCK) or 'skirt' in it['p'].lower(): continue
    f = f"{SD}/{it['p']}.glb"
    if not os.path.exists(f): continue
    it2 = dict(it)
    if it.get('seat') == 'hard':
        z = top(it['at'][0], it['at'][1]); it2['at'] = [it['at'][0], it['at'][1], (z or 0) + it['at'][2]]
    place(it2, imp(f))
if not os.environ.get('SKIP_REEF'): imp(REEF)
acc = imp(ACC)
grey = bpy.data.materials.new('g'); grey.diffuse_color = (0.5, 0.5, 0.5, 1); red = bpy.data.materials.new('r'); red.diffuse_color = (1, 0, 0, 1)
accm = set(o.name for o in acc if o.type == 'MESH') | set(c.name for o in acc for c in o.children_recursive if c.type == 'MESH')
for o in bpy.data.objects:
    if o.type != 'MESH': continue
    o.color = (1, 0, 0, 1) if o.name in accm else (0.5, 0.5, 0.5, 1)
def emis(name, rgb):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    e = nt.nodes.new('ShaderNodeEmission'); e.inputs[0].default_value = (*rgb, 1); o = nt.nodes.new('ShaderNodeOutputMaterial'); nt.links.new(e.outputs[0], o.inputs[0]); return m
G_, R_ = emis('g', (0.5, 0.5, 0.5)), emis('r', (1, 0, 0))
for o in bpy.data.objects:
    if o.type != 'MESH': continue
    m = R_ if o.name in accm else G_
    o.data.materials.clear(); o.data.materials.append(m)
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 1; sc.cycles.use_denoising = False; sc.cycles.max_bounces = 0
sc.render.filter_size = 0.01
sc.render.resolution_x, sc.render.resolution_y = RX, RY; sc.render.film_transparent = True
sc.view_settings.view_transform = 'Standard'
cd = bpy.data.cameras.new('c'); cam = bpy.data.objects.new('c', cd); sc.collection.objects.link(cam); sc.camera = cam
C = dict(MAN.get('cams', {})); C.update(MAN.get('cams_v8', {}))
def shot(name, only_acc):
    for o in bpy.data.objects:
        if o.type == 'MESH': o.hide_render = only_acc and o.name not in accm
    out = f'/tmp/accent_vis_{name}{"_alone" if only_acc else ""}.png'; sc.render.filepath = out; bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(out); px = np.array(im.pixels[:]).reshape(RY, RX, 4)[::-1]; bpy.data.images.remove(im)
    m = (px[..., 0] > 0.8) & (px[..., 1] < 0.3) & (px[..., 3] > 0.5); return m
for name in CAMS:
    c = C[name]; p = Vector(c['at']); l = Vector(c['look'])
    cam.location = p; cam.rotation_euler = (l - p).to_track_quat('-Z', 'Y').to_euler(); cd.sensor_fit = 'VERTICAL'; cd.angle_y = math.radians(c.get('vfov', 50))
    vis = shot(name, False); alone = shot(name, True)
    rows = np.where(vis.any(1))[0]
    print(f'ACCENT_VIS {name}: visible {int(vis.sum())} px = {100 * vis.mean():.2f} % of frame, {100 * vis.sum() / max(1, alone.sum()):.0f} % of its unoccluded {int(alone.sum())} px, top row {int(rows[0]) if len(rows) else -1}/{RY}')
