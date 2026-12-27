"""The fine pack for a film picture: python3.13 pack_film.py pack.blend OUT.npz (3 s). Every part in her rest frame (x to her left, y out from her back, z up), one mesh for each material, with its colour at every point.
../girl_light/key_suit.py hangs it on the film model of a key picture. PLACE is the one of pack_game.py: change both."""
import bpy, sys, math, numpy as np
bpy.ops.wm.open_mainfile(filepath=sys.argv[1]); bpy.context.view_layer.update(); LEAN = math.radians(10.0); R = np.array([[1,0,0],[0,math.cos(LEAN),math.sin(LEAN)],[0,-math.sin(LEAN),math.cos(LEAN)]]); T = np.array([0, .1360, .8480]); out = {}
for o in [o for o in bpy.data.objects if o.type == "MESH"]:
    me = o.data; me.calc_loop_triangles(); n = len(me.vertices); V = np.empty(n*3); me.vertices.foreach_get("co", V); M = np.array(o.matrix_world); V = V.reshape(-1,3)@M[:3,:3].T+M[:3,3]; F = np.empty(len(me.loop_triangles)*3, int); me.loop_triangles.foreach_get("vertices", F); m = me.materials[0]; b = np.array(m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value[:3]); C = np.empty(n*4); me.color_attributes["Col"].data.foreach_get("color", C); C = C.reshape(-1,4)[:,:3]
    C = C if np.ptp(C, 0).max() > .02 else np.tile(b, (n,1)); q = out.setdefault(m.name, [[],[],[],0]); q[0].append(V@R.T+T); q[1].append(F.reshape(-1,3)+q[3]); q[2].append(C); q[3] += n
np.savez_compressed(sys.argv[2], **{k+"_"+a: np.vstack(q[i]) for k, q in out.items() for i, a in enumerate("VTC")}); print({k: (q[3], np.vstack(q[2]).mean(0).round(3).tolist()) for k, q in out.items()})
