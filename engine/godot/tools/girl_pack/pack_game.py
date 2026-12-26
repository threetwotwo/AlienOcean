"""The pack as game models: python3.13 pack_game.py pack.blend OUT_DIR -> pack_0.glb (near), pack_1, pack_2 (far), pack_{0,1}_{n,m}.png, and hull.npz (its outside in her own frame, for cloth and arms).
Same conventions as Atlas (../atlas/atlas_game.py, skin.py): COLOR = square root of the linear colour, a = openness to light; UV = roughness, own glow (below 0 = bare metal); UV2 = place on the painted skin. Game axes, hers: x to her right, y up, z out from her back.
Its place on her: PLACE below. LODS=0 while trying things."""
import bpy, sys, os, json, struct, math, numpy as np
from mathutils import Vector; from mathutils.bvhtree import BVHTree
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "atlas")); import skin
SRC, OUT = sys.argv[1:3]; os.makedirs(OUT, exist_ok=True); bpy.ops.wm.open_mainfile(filepath=SRC); bpy.context.view_layer.update()
G = np.array([[-1,0,0],[0,0,1],[0,1,0]], float); D = bpy.context.evaluated_depsgraph_get; base = lambda o: o.name.split(".")[0]
LEAN = math.radians(10.0); PLACE = np.eye(4); PLACE[:3,:3] = [[1,0,0],[0,math.cos(LEAN),math.sin(LEAN)],[0,-math.sin(LEAN),math.cos(LEAN)]]; PLACE[:3,3] = [0, .1360, .8480]      # leans with the small of her back: its foot nearer to her than its top
JOINTS = ["shell"]+["petal_%d" % k for k in range(5)]+["ring","lung","fan","loop","prop_l","prop_r"]; UP = {n: "shell" for n in ["ring"]+["petal_%d" % k for k in range(5)]}
BIG = ("cover","frame","petal","pad"); AS_MADE = ("glow","bezel","duct_lip","bellows"); TINY = ("pin","fanblade","vane","guard","spiral","screw","eyelet")
JX, JZ, JY = .0660, -.0930, .0245; aim = lambda s: np.array([-s*.12, -.16, 1.])/np.linalg.norm([.12, .16, 1.])
OBJ = [o for o in bpy.data.objects if o.type == "MESH"]
def node_of(o):
    if base(o) in ("hub","spiral","blade_0","blade_1","blade_2","blade_3","blade_4"): return "prop_l" if np.mean([(o.matrix_world @ v.co)[0] for v in o.data.vertices]) > 0 else "prop_r"
    p = o.parent
    while p:
        if p.name in JOINTS: return p.name
        p = p.parent
    return "body"
NODE = {o.name: node_of(o) for o in OBJ}; ORG = dict(body=np.zeros(3)); ROT = {}
for n in JOINTS:
    if n.startswith("prop"): s = 1 if n == "prop_l" else -1; ORG[n] = np.array([s*JX, JY, JZ])
    else: ORG[n] = np.array(bpy.data.objects[n].matrix_world.translation)
def turned_to(axis):      # a node whose own z runs along axis (in game axes)
    z = G@axis; x = np.cross([0,1,0], z) if abs(z[1]) < .9 else np.cross([0,0,1], z); x /= np.linalg.norm(x); return np.c_[x, np.cross(z, x), z]
for k in range(5): ROT["petal_%d" % k] = turned_to(np.array(bpy.data.objects["petal_%d" % k]["axis"]))
for n, s in (("prop_l",1),("prop_r",-1)): ROT[n] = turned_to(aim(s))
ROT["fan"] = turned_to(np.array([0,1.,0]))
def thin(o, tris):
    n = sum(len(p.vertices)-2 for p in o.data.polygons)
    if n <= tris: return o.data.copy()
    me = o.data; me.calc_loop_triangles(); import meshoptimizer as mo; V = np.array([v.co for v in me.vertices], "f4"); F = np.array([t.vertices for t in me.loop_triangles], "u4").reshape(-1); d = np.zeros(len(F), "u4"); c = mo.simplify(d, F, V, target_index_count=int(tris*3), target_error=.05, options=0); F = d[:c].reshape(-1,3); u, inv = np.unique(F, return_inverse=True); m = bpy.data.meshes.new("t"); m.from_pydata(V[u].tolist(), [], inv.reshape(-1,3).tolist()); m.polygons.foreach_set("use_smooth", [True]*len(m.polygons)); m.set_sharp_from_angle(angle=math.radians(50)); m.update(); return m
def part(o, tris):
    me = thin(o, tris); me.calc_loop_triangles(); M = np.array(o.matrix_world); L = np.array([t.loops for t in me.loop_triangles]); lv = np.array([l.vertex_index for l in me.loops]); X = np.array([v.co for v in me.vertices])
    if base(o) in BIG:      # the light follows the fine form, not the few triangles
        S = o.data; T = BVHTree.FromPolygons([v.co for v in S.vertices], [p.vertices for p in S.polygons]); fn = np.array([p.normal for p in me.polygons]); lp = np.empty(len(me.loops), int); cache = {}; cn = []
        for p in me.polygons: lp[p.loop_start:p.loop_start+p.loop_total] = p.index
        for l in range(len(me.loops)):
            i = lv[l]
            if i not in cache: near = T.find_nearest_range(Vector(X[i]), .0022); cache[i] = np.array([list(h[1]) for h in near]) if near else np.array([list(T.find_nearest(Vector(X[i]))[1])])
            N = cache[i]; f = fn[lp[l]]; k = N@f > .55; a = N[k].mean(0) if k.any() else f; cn.append(a/np.linalg.norm(a))
        cn = np.array(cn)
    else: cn = np.array([c.vector for c in me.corner_normals])
    key = np.round(np.c_[lv, cn*8]); _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); V = X[lv[first]]@M[:3,:3].T+M[:3,3]; N = cn[first]@np.linalg.inv(M[:3,:3]); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9); F = inv.reshape(-1)[L]
    q = V[F]; F = F[np.linalg.norm(np.cross(q[:,1]-q[:,0], q[:,2]-q[:,0]), axis=1) > 1e-10]; m = o.data.materials[0]; b = m.node_tree.nodes["Principled BSDF"]; g = 1. if m.name == "status" else -1. if m.name == "titanium" else 0.
    return [V, N, F, np.tile(np.append(np.sqrt(b.inputs["Base Color"].default_value[:3]), 1.), (len(V), 1)), np.c_[np.full(len(V), b.inputs["Roughness"].default_value), np.full(len(V), g)], np.full(len(V), OBJ.index(o))]
def openness(J, rays, reach=.25):
    k = np.cumsum([0]+[len(q[0]) for q in J.values()]); T = BVHTree.FromPolygons(np.vstack([q[0] for q in J.values()]).tolist(), np.vstack([q[2]+a for q, a in zip(J.values(), k)]).tolist()); i = np.arange(rays)+.5; z = np.sqrt(1-i/rays); f = i*2.39996; H = np.c_[np.cos(f)*np.sqrt(1-z*z), np.sin(f)*np.sqrt(1-z*z), z]
    for q in J.values():
        for a, (v, n) in enumerate(zip(q[0], q[1])):
            u = np.cross(n, [1,0,0] if abs(n[0]) < .8 else [0,1,0]); u /= np.linalg.norm(u)+1e-9; w = np.cross(n, u); o = Vector(v+n*.0016); h = 0.
            for d in H@np.array([u, w, n]): r = T.ray_cast(o, Vector(d), reach)[3]; h += 1. if r is None else (r/reach)**.7
            q[3][a,3] = h/rays
def glb(path, J):
    B = b""; views = []; acc = []; meshes = []; nodes = []; names = list(ORG)
    def put(a, ct, ty, target, norm=False):
        nonlocal B
        B += b"\0"*(-len(B) % 4); d = a.tobytes(); views.append(dict(buffer=0, byteOffset=len(B), byteLength=len(d), target=target)); q = dict(bufferView=len(views)-1, componentType=ct, count=a.size if ty == "SCALAR" else len(a), type=ty)
        if norm: q["normalized"] = True
        if ty == "VEC3": q["min"] = a.min(0).tolist(); q["max"] = a.max(0).tolist()
        acc.append(q); B += d; return len(acc)-1
    P = np.eye(4); P[:3,:3] = G@PLACE[:3,:3]@G.T; P[:3,3] = G@PLACE[:3,3]
    for n in names:
        R = ROT.get(n, np.eye(3)); u = UP.get(n, "body") if n != "body" else None; m = np.eye(4); m[:3,:3] = R; m[:3,3] = G@(ORG[n]-(ORG[u] if u else 0))
        if n == "body": m = P
        node = dict(name=n, matrix=m.T.reshape(-1).tolist())
        if n in J:
            V, N, F, C, U = J[n][:5]; sheet = J[n][5] if len(J[n]) > 5 and J[n][5].ndim == 2 else None; V, N = (V-ORG[n])@G.T@R, N@G.T@R
            meshes.append(dict(name=n, primitives=[dict(attributes=dict(POSITION=put(V.astype("<f4"),5126,"VEC3",34962), NORMAL=put(N.astype("<f4"),5126,"VEC3",34962), COLOR_0=put((np.clip(C,0,1)*255+.5).astype("u1"),5121,"VEC4",34962,True), TEXCOORD_0=put(U.astype("<f4"),5126,"VEC2",34962), **(dict(TEXCOORD_1=put(sheet.astype("<f4"),5126,"VEC2",34962)) if sheet is not None else {})), indices=put(F.astype("<u4").reshape(-1),5125,"SCALAR",34963), material=0)])); node["mesh"] = len(meshes)-1
        nodes.append(node)
    for k, n in enumerate(names):
        if k: nodes[names.index(UP.get(n, "body"))].setdefault("children", []).append(k)
    j = json.dumps(dict(asset=dict(version="2.0", generator="pack_game.py"), scene=0, scenes=[dict(nodes=[0])], nodes=nodes, meshes=meshes, materials=[dict(name="shell")], accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(B))])).encode(); j += b" "*(-len(j) % 4); B += b"\0"*(-len(B) % 4)
    open(path, "wb").write(struct.pack("<III", 0x46546C67, 2, 28+len(j)+len(B))+struct.pack("<II", len(j), 0x4E4F534A)+j+struct.pack("<II", len(B), 0x004E4942)+B)
def marks(P, N, name):      # stencils: her number (six grown-ups and one child came: she is 07), and what the handle is for
    och = np.zeros(len(P)); dark = np.zeros(len(P)); x, y, z = P.T
    if name == "cover": k = (N[:,1] > .5) & (np.hypot(x-.0, z+.0) < .11); a = math.radians(-54); dark[k] = skin.stencil("07", .0105)(-(x[k]-math.cos(a)*.066), z[k]-math.sin(a)*.066)
    return och, dark
skin.marks = marks; ONLY = os.environ.get("LODS", "012")
for lod, (cover, frame, petal, other, tiny, rays) in enumerate(((5200,3600,420,520,90,48),(1300,900,120,130,24,24),(340,260,24,30,0,16))):
    if str(lod) not in ONLY: continue
    P = {}
    for o in OBJ:
        n = base(o); t = dict(cover=cover, frame=frame, petal=petal, pad=[1100,240,40][lod], buckle=[420,90,0][lod], threaded=[180,40,0][lod], bellows=[1920,480,0][lod], well=[260,90,40][lod], haul=[900,220,60][lod], glow=[10**6,240,40][lod], fanblade=[10**6,16,0][lod], pin=[60,0,0][lod], screw=[10**6,16,0][lod], duct_lip=[900,160,0][lod], duct=[600,150,0][lod], bezel=[10**6,260,60][lod]).get(n, tiny if n in TINY else other)
        if n.startswith("blade_"): t = [10**6,30,0][lod]
        if t: P.setdefault(NODE[o.name], []).append(part(o, t))
    J = {k: (lambda L, s: [np.vstack([q[0] for q in L]), np.vstack([q[1] for q in L]), np.vstack([q[2]+x for q, x in zip(L, s)]), np.vstack([q[3] for q in L]), np.vstack([q[4] for q in L]), np.concatenate([q[5] for q in L])])(L, np.cumsum([0]+[len(q[0]) for q in L])) for k, L in P.items()}
    if lod == 0:      # what cloth and arms meet of it (../girl_light/baggy.py, clip.py, room.py): its big forms, coarse
        H = [part(o, dict(cover=420, frame=760, pad=260)[base(o)]) for o in OBJ if base(o) in ("cover","frame","pad")]; c = np.cumsum([0]+[len(q[0]) for q in H]); np.savez(OUT+"/hull.npz", V=np.vstack([q[0] for q in H])@PLACE[:3,:3].T+PLACE[:3,3], N=np.vstack([q[1] for q in H])@PLACE[:3,:3].T, T=np.vstack([q[2]+k for q, k in zip(H, c)]))
    openness(J, rays); gone = 0
    for k, q in J.items(): h = q[3][q[2],3].max(1) < .012; q[2] = q[2][~h]; gone += h.sum(); u, inv = np.unique(q[2], return_inverse=True); q[2] = inv.reshape(-1,3); q[:2] = [q[0][u], q[1][u]]; q[3:] = [x[u] for x in q[3:]]
    J = {k: q for k, q in J.items() if len(q[2])}
    if lod < 2: J = skin.bake(J, {i: (o, base(o) in BIG) for i, o in enumerate(OBJ)}, G, {n: G.T@ROT.get(n, np.eye(3)) for n in J}, f"{OUT}/pack_{lod}", [1024,512][lod])
    p = f"{OUT}/pack_{lod}.glb"; glb(p, J); print(f"LOD {lod}: {sum(len(q[2]) for q in J.values())} triangles (never seen, left out: {gone}), {os.path.getsize(p)//1024} KB", {k: len(q[2]) for k, q in J.items()})
