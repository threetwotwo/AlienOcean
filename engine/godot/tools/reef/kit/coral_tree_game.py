#!/usr/bin/env python3
"""coral_tree_game.py 0.1.0 (open world thread, 23 Dec 2026): a grown coral tree (coral_tree.py) thinned for the game with Blender's quadric thinning.
usage: coral_tree_game.py in.npz out.npz <triangles> [how much the tips are spared, 2]      needs bpy; paint is carried over from the nearest point"""
import sys, bpy, numpy as np
from scipy.spatial import cKDTree
z = np.load(sys.argv[1]); V, F, C = z["V"], z["F"], z["C"]; m = bpy.data.meshes.new("t"); m.from_pydata(V.tolist(), [], F.tolist()) if len(V) < 1000 else None
if len(V) >= 1000: m.vertices.add(len(V)); m.vertices.foreach_set("co", V.astype("f4").ravel()); m.loops.add(F.size); m.loops.foreach_set("vertex_index", F.astype("i4").ravel()); m.polygons.add(len(F)); m.polygons.foreach_set("loop_start", np.arange(0, F.size, 3, dtype="i4")); m.update(calc_edges=True)
o = bpy.data.objects.new("t", m); bpy.context.scene.collection.objects.link(o); d = o.modifiers.new("d", "DECIMATE"); g = o.vertex_groups.new(name="keep")
for k in range(11): g.add(np.flatnonzero(np.round(z["new"] * 10) == k).tolist(), k / 10, "REPLACE")      # finger ends keep more triangles, or they thin to spikes
d.vertex_group = "keep"; d.invert_vertex_group = True; d.vertex_group_factor = float(sys.argv[4]) if len(sys.argv) > 4 else 2.; d.ratio = int(sys.argv[3]) / len(F)
e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); e.calc_loop_triangles()
v = np.empty(len(e.vertices) * 3, "f4"); e.vertices.foreach_get("co", v); v = v.reshape(-1, 3); f = np.empty(len(e.loop_triangles) * 3, "i4"); e.loop_triangles.foreach_get("vertices", f); f = f.reshape(-1, 3); i = cKDTree(V).query(v)[1]; np.savez(sys.argv[2], V=v, F=f, C=C[i], N=z["N"][i], live=z["live"][i], new=z["new"][i]); print("THIN", len(F), "->", len(f), "points", len(v))
