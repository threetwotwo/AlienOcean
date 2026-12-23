"""Cave thin 0.1.0: cuts one piece out of the locked cave rock and thins it for a grey level, without opening a gap to its neighbour.
Every point on the cut (used by a triangle that stays and by one that goes) is pinned, so two pieces cut along the same line and thinned on
their own still meet point for point. Needs Blender's Python module (bpy).
Usage: cave_thin.py <rock_all.npz> <out.npz> <x0> <x1> <y0> <y1> <triangles>      box in map metres, by the middle of each triangle; x0 < x <= x1"""
import sys, bpy, numpy as np

def weld(p, i):
    _, first, inv = np.unique(np.round(p * 1000).astype(np.int64), axis=0, return_index=True, return_inverse=True); i = inv.reshape(-1)[i]
    return p[first], i[(i[:, 0] != i[:, 1]) & (i[:, 1] != i[:, 2]) & (i[:, 0] != i[:, 2])]

def thin(p, i, pinned, tris):
    me = bpy.data.meshes.new("r"); me.vertices.add(len(p)); me.vertices.foreach_set("co", p.astype(np.float32).ravel()); me.loops.add(i.size); me.loops.foreach_set("vertex_index", i.ravel().astype(np.int32))
    me.polygons.add(len(i)); me.polygons.foreach_set("loop_start", np.arange(0, i.size, 3, dtype=np.int32)); me.update(calc_edges=True)
    ob = bpy.data.objects.new("r", me); bpy.context.scene.collection.objects.link(ob); g = ob.vertex_groups.new(name="free"); g.add(np.nonzero(~pinned)[0].tolist(), 1.0, "REPLACE")
    mo = ob.modifiers.new("d", "DECIMATE"); mo.ratio = tris / len(i); mo.use_collapse_triangulate = True; mo.vertex_group = "free"
    e = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); e.calc_loop_triangles()
    v = np.empty(len(e.vertices) * 3, np.float32); e.vertices.foreach_get("co", v); f = np.empty(len(e.loop_triangles) * 3, np.int32); e.loop_triangles.foreach_get("vertices", f)
    return v.reshape(-1, 3), f.reshape(-1, 3)

if __name__ == "__main__":
    x0, x1, y0, y1 = map(float, sys.argv[3:7]); d = np.load(sys.argv[1]); p, i = weld(d["p"], d["i"]); c = p[i].mean(1)
    m = (c[:, 0] > x0) & (c[:, 0] <= x1) & (c[:, 1] > y0) & (c[:, 1] <= y1); on = lambda t: np.bincount(t.ravel(), minlength=len(p)) > 0
    cut = on(i[m]) & on(i[~m]); u, k = np.unique(i[m], return_inverse=True); v, f = thin(p[u], k.reshape(-1, 3), cut[u], int(sys.argv[7]))
    have = {tuple(q) for q in np.round(v * 1000).astype(int)}; lost = sum(tuple(q) not in have for q in np.round(p[cut] * 1000).astype(int))
    print(f"{m.sum()} -> {len(f)} triangles, {cut.sum()} points on the cut, {lost} of them moved"); np.savez(sys.argv[2], p=v, i=f); sys.exit(1 if lost else 0)
