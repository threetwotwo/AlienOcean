"""repaint_pieces.py 0.1.0 (lagoon surfaces thread, 18 Dec 2026): repaint built rock pieces with kf_paint.py, geometry untouched.

A paint lever (kf_paint AO_PAINT_TRIAL=..., AO_STYLE=nemo) no longer needs a full export_pieces.py rerun (sources, skirts, hulls,
gate fall) or a 15 min re-bake: this reads each built GLB (plain or baked: the baked copy has its own UVs, which are kept), welds the
glTF corner splits back to the mesh export_pieces painted (same V, N, E => same pointiness and zones), paints with kf_paint.paint,
spreads the colour back to every split corner and writes the GLB again with its UVs, normals and _COL_ hull nodes.
Check: with no trial set, a repaint matches the piece's own COLOR_0 (prints the max difference).

Run (bpy venv): AO_STYLE=nemo [AO_PAINT_TRIAL=geo] python3 repaint_pieces.py <out_dir> <piece.glb>...
"""
import os, sys, numpy as np
import bpy
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kf_paint

def weld(V, tol=1e-5):
    k = np.round(V / tol).astype(np.int64)
    _, first, inv = np.unique(k, axis=0, return_index=True, return_inverse=True)
    return first, inv.ravel()

def repaint(src, out_dir):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src, merge_vertices=False)
    worst = 0.0
    for o in [o for o in bpy.context.scene.objects if o.type == 'MESH' and '_COL_' not in o.name and not o.name.endswith('_TRI')]:
        me = o.data; n = len(me.vertices)
        V = np.empty(n * 3); me.vertices.foreach_get('co', V); V = V.reshape(-1, 3)
        first, inv = weld(V)
        Vw = V[first]
        N = np.empty(n * 3); me.vertices.foreach_get('normal', N); N = N.reshape(-1, 3)
        Nw = np.zeros((len(first), 3)); np.add.at(Nw, inv, N); Nw /= np.maximum(np.linalg.norm(Nw, axis=1), 1e-9)[:, None]
        E = np.empty(len(me.edges) * 2, np.int64); me.edges.foreach_get('vertices', E); E = inv[E.reshape(-1, 2)]
        E = E[E[:, 0] != E[:, 1]]; E = np.unique(np.sort(E, axis=1), axis=0)
        old = None
        if len(me.color_attributes):
            a = me.color_attributes[0]; c = np.empty(len(a.data) * 4, np.float32); a.data.foreach_get('color', c); c = c.reshape(-1, 4)
            if a.domain == 'CORNER':
                idx = np.empty(len(me.loops), np.int64); me.loops.foreach_get('vertex_index', idx)
                acc = np.zeros((n, 4)); cnt = np.zeros(n); np.add.at(acc, idx, c); np.add.at(cnt, idx, 1); c = acc / np.maximum(cnt, 1)[:, None]
            old = c
        col = kf_paint.paint('rock', Vw, Nw, E)
        rgba = col[inv]
        if rgba.shape[1] == 3: rgba = np.hstack([rgba, np.ones((n, 1))])
        if old is not None: worst = max(worst, float(np.abs(rgba[:, :3] - old[:, :3]).max()))
        for a in list(me.color_attributes): me.color_attributes.remove(a)
        a = me.color_attributes.new('kf_paint', 'FLOAT_COLOR', 'POINT'); a.data.foreach_set('color', rgba.astype(np.float32).ravel())
        me.color_attributes.active_color = a; me.color_attributes.render_color_index = 0
    out = os.path.join(out_dir, os.path.basename(src))
    bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_vertex_color='ACTIVE', export_all_vertex_colors=False,
                              export_texcoords=True, export_normals=True, export_tangents=True, export_apply=False, export_yup=True, export_materials='NONE')
    print('REPAINTED', os.path.basename(src), 'max diff vs old COLOR_0 %.4f' % worst)

if __name__ == '__main__':
    od = sys.argv[1]; os.makedirs(od, exist_ok=True)
    for f in sys.argv[2:]: repaint(f, od)
