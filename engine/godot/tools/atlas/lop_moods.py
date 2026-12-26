"""python3.13 lop_moods.py atlas.blend [step] : does anything cut through anything while he shows a mood? Every mood, and the way there from rest in `step` parts. Parts of one joint are left out."""
import bpy, sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from mathutils.bvhtree import BVHTree; import lop_pose as LP
bpy.ops.wm.open_mainfile(filepath=sys.argv[1]); LP.rest(); N = int(sys.argv[2]) if len(sys.argv) > 2 else 1; TOP = ("blade_l","blade_r","ear_l","ear_r","lid_u","lid_l","eye"); G = {}
def top(o):
    p = o.parent
    while p:
        if p.name in TOP: return p.name
        if p.name.split("_")[0] == "arm": return None
        p = p.parent
    return "body"
base = lambda o: o.name.split(".")[0]
JOINED = [{"eye_house","shell"},{"eye_house","frame"},{"shoulder","collar"},{"shoulder","wiper"},{"mark","wiper"},{"shoulder","shell"},{"shoulder","frame"},{"mark","shell"},{"mark","frame"},{"knuckle_a","knuckle_b"},{"lid_pin","shell"},{"lid_pin","hinge"},{"lid_pin","frame"},{"lid_pin","lid_pin"},{"lid_pin","lid_low"},{"lid_pin","lid"},{"knuckle_b","neck_frame"},{"knuckle_b","neck_shell"},{"knuckle_a","blade_frame"},{"knuckle_a","blade_shell"}]
for o in bpy.data.objects:
    if o.type == "MESH" and top(o) and base(o) != "dome": G.setdefault(top(o), []).append(o)
def tree(o): return BVHTree.FromPolygons([o.matrix_world @ v.co for v in o.data.vertices], [p.vertices for p in o.data.polygons])
def box(o): X = [o.matrix_world @ v.co for v in o.data.vertices]; return [min(v[i] for v in X) for i in range(3)], [max(v[i] for v in X) for i in range(3)]
still = {o.name: (tree(o), box(o)) for o in G["body"]}; bad = 0
for m, (l, a, b, *e) in LP.MOODS.items():
    for k in range(1, N+1):
        u = k/N; LP.lids(*[x*u for x in l]); LP.blade("l", *[x*u for x in a]); LP.blade("r", *[x*u for x in b]); LP.look(*[x*u for x in (e[0] if e else (0, 0))]); bpy.context.view_layer.update()
        T = {g: [(o, *( still[o.name] if g == "body" else (tree(o), box(o)))) for o in L] for g, L in G.items()}; hit = {}; ks = list(T)
        for i, g in enumerate(ks):
            for h in ks[i+1:]:
                for o, t, (lo, hi) in T[g]:
                    for q, s, (l2, h2) in T[h]:
                        if any(lo[c] > h2[c] or hi[c] < l2[c] for c in range(3)) or {base(o), base(q)} in JOINED: continue
                        n = len(t.overlap(s))
                        if n: hit[f"{g}:{base(o)} x {h}:{base(q)}"] = n
        bad += bool(hit); print("MOOD", m, "%.2f" % u, hit or "clear")
print("MOODS steps with a crossing:", bad)
