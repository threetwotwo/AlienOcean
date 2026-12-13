"""grass_trial.py 0.2.0 (lagoon surfaces thread, 13 Dec 2026): seagrass meadow tile candidate g8 from an exported kf_LG_seagrass piece.
Fable v8 r7c: the meadow reads as "another hand" beside the reef -> 15-20 % less saturation, hue toward teal, a darker base, fewer and
broader clumps (the A2-A5 lesson: low soft clumps beat dense ribbons). Whole blades are kept or dropped by a broad clump field (~1.4 m
features, ~40 % of blades go), so the meadow becomes fewer, wider patches; the paint is the tile's own COLOR_0 transformed (sat x0.82,
12 % toward teal #3f7f6a, base x0.55 rising to x1 by mid-blade (uv V)). Trial until it beats the baseline blind; if it wins, the paint
moves into kf_paint.grass and the clump cull into export_pieces.
Usage: bpy-python grass_trial.py <in.glb> <out.glb> <place x> <place y>   (place = the item's layout 'at', so neighbouring tiles share the field)"""
import sys, numpy as np, bpy, bmesh
sys.path.insert(0, __file__.rsplit('/', 1)[0]); import kf_paint
src, dst, px, py = sys.argv[-4], sys.argv[-3], float(sys.argv[-2]), float(sys.argv[-1])
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=src)
o = next(x for x in bpy.context.scene.objects if x.type == 'MESH'); me = o.data
n = len(me.vertices); V = np.empty(n * 3); me.vertices.foreach_get('co', V); V = V.reshape(-1, 3)
E = np.empty(len(me.edges) * 2, np.int64); me.edges.foreach_get('vertices', E); E = E.reshape(-1, 2)
# blades = connected components
par = np.arange(n)
def find(a):
    while par[a] != a: par[a] = par[par[a]]; a = par[a]
    return a
for a, b in E:
    ra, rb = find(a), find(b)
    if ra != rb: par[ra] = rb
root = np.array([find(i) for i in range(n)])
ca = me.color_attributes[0]; c = np.empty(len(ca.data) * 4, np.float32); ca.data.foreach_get('color', c); c = c.reshape(-1, 4)
idx = np.empty(len(me.loops), np.int64); me.loops.foreach_get('vertex_index', idx)
if ca.domain == 'CORNER':
    cv = np.zeros((n, 4)); cnt = np.zeros(n); np.add.at(cv, idx, c); np.add.at(cnt, idx, 1); cv /= np.maximum(cnt, 1)[:, None]
else: cv = c.astype(np.float64)
uvl = me.uv_layers[0].data; luv = np.empty(len(me.loops) * 2); uvl.foreach_get('uv', luv); luv = luv.reshape(-1, 2)
uv = np.zeros((n, 2)); uv[idx] = luv; v = 1.0 - uv[:, 1]   # Blender flips V: 0 base .. 1 tip
col = kf_paint.sat(cv[:, :3], 0.82); col = kf_paint.mixl(col, kf_paint.lin('#3f7f6a') * (col @ [0.2126, 0.7152, 0.0722])[:, None] / float(kf_paint.lin('#3f7f6a') @ [0.2126, 0.7152, 0.0722]), 0.12)
col = col * (0.55 + 0.45 * kf_paint.smooth(v, 0.0, 0.5))[:, None]
# blade roots in world plan position -> broad clump field; keep a blade where the field clears the 40 % quantile of the roots
roots = np.unique(root); base = {r: None for r in roots}
order = np.argsort(V[:, 2]); first = {}
for i in order:
    r = root[i]
    if r not in first: first[r] = i
R = np.array([V[first[r], :2] for r in roots]) + [px, py]
f = kf_paint.broad(np.c_[R, np.zeros(len(R))], 1.4, 21)
import os; drop = float(os.environ.get('GRASS_DROP', 0.40))   # g9 (r7d critic: 40 % read as wire strands, sand through): 0.12
keep_r = set(roots[f >= np.quantile(f, drop)])
keep = np.array([r in keep_r for r in root])
out = np.c_[np.clip(col, 0, 1), np.ones(n)]
for x in list(me.color_attributes): me.color_attributes.remove(x)
b_ = me.color_attributes.new('kf_paint', 'FLOAT_COLOR', 'POINT'); b_.data.foreach_set('color', out.astype(np.float32).ravel())
me.color_attributes.active_color = b_; me.color_attributes.render_color_index = 0
bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table()
bmesh.ops.delete(bm, geom=[bm.verts[i] for i in np.where(~keep)[0]], context='VERTS'); bm.to_mesh(me); bm.free()
name = dst.rsplit('/', 1)[-1][:-4]; o.name = name; me.name = name
bpy.ops.export_scene.gltf(filepath=dst, export_format='GLB', export_materials='NONE', export_vertex_color='ACTIVE', export_attributes=True)
print('G8', name, 'blades', len(roots), '->', len(keep_r), 'verts', n, '->', int(keep.sum()))
