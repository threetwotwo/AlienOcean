"""quick studio pictures of the pack: shot.py pack.blend OUT.jpg "az,el;az,el" [open 0..1] [breath 0..1]   az 0 = from straight behind her"""
import bpy, sys, math, numpy as np
from mathutils import Vector, Quaternion
src, out, views = sys.argv[1:4]; op = float(sys.argv[4]) if len(sys.argv) > 4 else 0.; br = float(sys.argv[5]) if len(sys.argv) > 5 else 0.
bpy.ops.wm.open_mainfile(filepath=src); O = bpy.data.objects
for k in range(5):
    e = O["petal_%d" % k]; e.rotation_mode = "QUATERNION"; e.rotation_quaternion = Quaternion(Vector(e["axis"]), math.radians(58*op))
O["shell"].location.y += .006*br; O["lung"].scale.y = 1+br*.5
s = bpy.context.scene; s.render.engine = "CYCLES"; s.cycles.samples = 24; s.cycles.use_denoising = False; s.cycles.max_bounces = 3; W = 700; s.render.resolution_x = s.render.resolution_y = W; s.view_settings.view_transform = "Standard"
w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.45,.62,.72,1); w.node_tree.nodes["Background"].inputs[1].default_value = .75
L = bpy.data.lights.new("sun", "SUN"); L.energy = 3.2; L.angle = .06; l = O.new("sun", L); s.collection.objects.link(l); l.rotation_euler = Vector((.45,.9,1.2)).to_track_quat("Z","Y").to_euler()
c = bpy.data.cameras.new("c"); c.lens = 85; co = O.new("c", c); s.collection.objects.link(co); s.camera = co; from PIL import Image; ims = []
for v in views.split(";"):
    q = [float(x) for x in v.split(",")]; az, el = map(math.radians, q[:2]); d = q[2] if len(q) > 2 else .75; at = Vector(q[3:6]) if len(q) > 5 else Vector((0,.03,0)); D = Vector((math.sin(az)*math.cos(el), math.cos(az)*math.cos(el), math.sin(el))); co.location = at+D*d; co.rotation_euler = D.to_track_quat("Z","Y").to_euler(); s.render.filepath = "/tmp/_s.png"; bpy.ops.render.render(write_still=True); ims.append(Image.open("/tmp/_s.png").convert("RGB"))
n = min(len(ims), 3); o = Image.new("RGB", (W*n, W*((len(ims)+n-1)//n)))
for i, a in enumerate(ims): o.paste(a, (W*(i % n), W*(i//n)))
o.save(out, quality=90)
