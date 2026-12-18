"""coral_scene.py 0.2.0 (lagoon surfaces thread, 12 Dec 2026): the lagoon key frame with its coral pieces re-grown by colony.js,
for coherence critiques (plans/look/COHERENCE.md R10b: judge a coral in its lagoon frame, not a studio turnaround).

The lagoon's coral pieces (export_pieces.py, from life/colony_maker/lagoon_slice/kinds_v27) are kf_<kind>_<n>. This swaps any of them
for the same kind grown by a newer colony.js, sized to the old piece's plan extent, painted by kf_paint.py (the Godot art direction,
as export_pieces does), keeping the old piece's CoACD hulls as a stand-in until hulls are rebuilt;
a new piece (no old one, e.g. bommie cluster colonies kf_<kind>_c<id>) gets its convex hull. Swapped pieces draw unbaked
(vertex colour + seabed lighting); everything else keeps its baked surfaces. Nothing in the repo or the shared asset folders changes.

Run (bpy venv for step 2; node + Godot for the rest; tools/lagoon_dress/coral_scene.sh does all of it):
  bpyenv python3 coral_scene.py paint <new_dir> <old_pieces_dir> <out_pieces_dir>
new_dir holds kf_<kind>_<n>.glb written by colony.js toGLB (z up, metres, linear COLOR_0)."""
import os, sys, numpy as np
import bpy
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kf_paint

def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def sheet_mask(glb, V):
    """colony.js v79 writes extras.sheet.firstVertex: GLB vertices from there on are the membrane. Blender's importer may reorder or
    split vertices, so the membrane is found by position (each Blender vertex within 0.1 mm of a membrane vertex; glTF y-up -> z-up)."""
    import json, struct
    b = open(glb, 'rb').read(); jl = struct.unpack('<I', b[12:16])[0]; J = json.loads(b[20:20 + jl])
    fv = ((J.get('extras') or {}).get('sheet') or {}).get('firstVertex')
    if fv is None: return None
    a = J['accessors'][J['meshes'][0]['primitives'][0]['attributes']['POSITION']]; v = J['bufferViews'][a['bufferView']]
    P = np.frombuffer(b[20 + jl + 8:], np.float32, count=a['count'] * 3, offset=v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, 3)
    M = P[fv:][:, [0, 2, 1]] * np.array([1, -1, 1])   # glTF (x, y up, z) -> Blender (x, -z, y)
    from scipy.spatial import cKDTree
    d, _ = cKDTree(M).query(V); return d < 1e-4

def paint(new_dir, old_dir, out_dir):
    os.makedirs(out_dir, exist_ok=True)
    for f in sorted(os.listdir(new_dir)):
        if not (f.startswith('kf_') and f.endswith('.glb')): continue
        p = f[:-4]; kind = 'fan_hero' if p.startswith('kf_fan_hero') else 'whip' if p.startswith('kf_wall_whip') else p.split('_')[1]
        clear()
        old = os.path.join(old_dir, f); fresh = not os.path.exists(old)   # a new piece (cluster colonies): one convex hull, made below
        if not fresh: bpy.ops.import_scene.gltf(filepath=old)
        for o in list(bpy.context.scene.objects):
            if o.type == 'MESH' and '_COL_' not in o.name: bpy.data.objects.remove(o, do_unlink=True)
        for m in [m for m in bpy.data.meshes if m.users == 0]: bpy.data.meshes.remove(m)
        before = set(bpy.context.scene.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(new_dir, f))
        o = next(x for x in bpy.context.scene.objects if x not in before and x.type == 'MESH'); o.name = p; o.data.name = p
        me = o.data; n = len(me.vertices)
        V = np.empty(n * 3); me.vertices.foreach_get('co', V); V = V.reshape(-1, 3)
        N = np.empty(n * 3); me.vertices.foreach_get('normal', N); N = N.reshape(-1, 3)
        E = np.empty(len(me.edges) * 2, np.int64); me.edges.foreach_get('vertices', E); E = E.reshape(-1, 2)
        vc = None
        if len(me.color_attributes):
            a = me.color_attributes[0]; c = np.empty(len(a.data) * 4, np.float32); a.data.foreach_get('color', c); c = c.reshape(-1, 4)
            if a.domain == 'CORNER':
                idx = np.empty(len(me.loops), np.int64); me.loops.foreach_get('vertex_index', idx)
                out = np.zeros((n, 4)); cnt = np.zeros(n); np.add.at(out, idx, c); np.add.at(cnt, idx, 1); c = out / np.maximum(cnt, 1)[:, None]
            vc = c
        if fresh:   # collision before import (R11): the colony's convex hull as its one _COL_ piece
            import bmesh
            bm = bmesh.new(); bm.from_mesh(me); r = bmesh.ops.convex_hull(bm, input=bm.verts)
            bmesh.ops.delete(bm, geom=[g for g in r.get('geom_interior', []) + r.get('geom_unused', []) if isinstance(g, bmesh.types.BMVert)], context='VERTS')
            hm = bpy.data.meshes.new(p + '_COL_0'); bm.to_mesh(hm); bm.free()
            for x in list(hm.color_attributes): hm.color_attributes.remove(x)
            ho = bpy.data.objects.new(p + '_COL_0', hm); bpy.context.scene.collection.objects.link(ho); ho.matrix_world = o.matrix_world
        edge = None
        if '_EDGE' in me.attributes and me.attributes['_EDGE'].domain == 'POINT':   # colony.js margin ramp (export with AO_EDGE=1)
            edge = np.empty(n, np.float32); me.attributes['_EDGE'].data.foreach_get('value', edge)
        sheet = sheet_mask(os.path.join(new_dir, f), V)   # colony.js v79: membrane vertices (extras.sheet.firstVertex)
        rgba = kf_paint.paint(kind, V, N, E, vc=vc, edge=edge, sheet=sheet)
        for x in list(me.color_attributes): me.color_attributes.remove(x)
        b = me.color_attributes.new('kf_paint', 'FLOAT_COLOR', 'POINT'); b.data.foreach_set('color', rgba.astype(np.float32).ravel())
        me.color_attributes.active_color = b; me.color_attributes.render_color_index = 0
        bpy.ops.export_scene.gltf(filepath=os.path.join(out_dir, f), export_format='GLB', export_materials='NONE',
                                  export_vertex_color='ACTIVE', export_attributes=True)
        print('PAINTED', p, kind, n, 'verts')

if __name__ == '__main__':
    a = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
    if a and a[0] == 'paint': paint(a[1], a[2], a[3])
    else: print(__doc__)
