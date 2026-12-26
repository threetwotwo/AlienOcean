"""Atlas as game models: python3.13 atlas_game.py atlas.blend OUT_DIR  -> atlas_0.glb (near), atlas_1, atlas_2 (far) + numbers.
Game axes: x right, y up, -z ahead. Nodes: body > blade_l, blade_r (origin = joint), eye, prop_l, prop_r (turn round their own z).
Surface "shell" for look/painted_shell.gdshader: COLOR = square root of the linear colour, a = openness to light; UV = roughness, own glow. The dome over the eye is left out: the lens has its own gloss."""
import bpy, sys, os, json, struct, math, numpy as np
from mathutils import Vector; from mathutils.bvhtree import BVHTree
SRC, OUT = sys.argv[1:3]; os.makedirs(OUT, exist_ok=True); bpy.ops.wm.open_mainfile(filepath=SRC); G = np.array([[1,0,0],[0,0,1],[0,-1,0]], float); D = bpy.context.evaluated_depsgraph_get
JOINTS = ["blade_l","blade_r","eye"]+["%s_%s" % (a, s) for s in "lr" for a in ("arm","fore","tele","wrist")]+["%s_%s_%d" % (a, s, k) for s in "lr" for a in ("finger","tip") for k in range(3)]
UP = {}      # each joint's own parent joint
def node_of(o):
    p = o
    while p:
        b = p.name.split(".")[0]
        if b in JOINTS: return b
        if b == "prop": return "prop_r" if (np.array([(p.children[0].matrix_world @ v.co)[0] for v in p.children[0].data.vertices]).mean() > 0) else "prop_l"
        p = p.parent
    return "body"
base = lambda o: o.name.split(".")[0]
OBJ = [o for o in bpy.data.objects if o.type == "MESH" and base(o) not in ("dome",)]
for o in OBJ:
    if base(o) == "hub": o["n"] = "prop_r" if np.mean([v.co[0] for v in o.data.vertices]) > 0 else "prop_l"
NODE = {o.name: o.get("n") or node_of(o) for o in OBJ}
wv = lambda o: np.array([o.matrix_world @ v.co for v in o.data.vertices])
ORG = dict(body=np.zeros(3)); AXIS = {}; ROT = {}      # ROT: how a joint's own frame leans at rest, in game axes
for n in JOINTS:
    o = bpy.data.objects[n]; ORG[n] = np.array(o.matrix_world.translation); p = o.parent; UP[n] = p.name if p and p.name in JOINTS else "body"; ROT[n] = G @ np.array(o.matrix_world.to_3x3().normalized()) @ G.T
    if "axis" in o: AXIS[n] = (G @ np.array(o["axis"])).round(4).tolist()      # the finger joints' hinge, in game axes
for s in "lr": ORG["prop_"+s] = np.vstack([wv(o) for o in OBJ if NODE[o.name] == "prop_"+s and base(o) == "hub"]).mean(0)
AX = {}
for s in "lr":      # the jets lean, so each prop turns round its own axis
    q = -1 if s == "l" else 1; u = np.array([-q*.15, .96, .24]); AX["prop_"+s] = u/np.linalg.norm(u)
BIG = ("shell","frame","belly","lid","blade_shell","blade_frame","blade_tip","upper","lining"); GLOW = ("status","lamp","shine"); TINY = ("glint","foot","vane","pull","laser","laser_dot","ear_rubber","iris","pupil","eye_bed","lamp_house","joint","pad","wrist","blade","hub","duct_in","drawer_frame","tail_ring")
def thin(o, tris):
    n = len(o.data.polygons) and sum(len(p.vertices)-2 for p in o.data.polygons); me = o.data.copy()
    if n > tris:
        t = bpy.data.objects.new("t", me); bpy.context.collection.objects.link(t); m = t.modifiers.new("d","DECIMATE"); m.ratio = max(tris/n, .002); m.use_symmetry = base(o) in ("shell",) ; bpy.context.view_layer.update(); me = bpy.data.meshes.new_from_object(t.evaluated_get(D()), depsgraph=D()); bpy.data.objects.remove(t)
    return me
def part(o, tris):
    me = thin(o, tris); me.calc_loop_triangles(); M = np.array(o.matrix_world); L = np.array([t.loops for t in me.loop_triangles]); lv = np.array([l.vertex_index for l in me.loops]); X = np.array([v.co for v in me.vertices])
    if base(o) in BIG:      # the light follows the fine form, not the few triangles
        src = o.data; T = BVHTree.FromPolygons([v.co for v in src.vertices], [p.vertices for p in src.polygons]); vn = np.array([v.normal for v in src.vertices]); cn = []; fn = np.array([p.normal for p in me.polygons]); lp = np.empty(len(me.loops), int)
        for p in me.polygons: lp[p.loop_start:p.loop_start+p.loop_total] = p.index
        cache = {}
        for l in range(len(me.loops)):
            i = lv[l]
            if i not in cache:
                near = T.find_nearest_range(Vector(X[i]), .0045); cache[i] = np.array([list(h[1]) for h in near]) if near else np.array([list(T.find_nearest(Vector(X[i]))[1])])
            N = cache[i]; f = fn[lp[l]]; k = N @ f > .55; a = N[k].mean(0) if k.any() else f; cn.append(a/np.linalg.norm(a))
        cn = np.array(cn)
    else: cn = np.array([c.vector for c in me.corner_normals])
    key = np.round(np.c_[lv, cn*8]); _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); V = X[lv[first]] @ M[:3,:3].T+M[:3,3]; N = cn[first] @ np.linalg.inv(M[:3,:3]); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9); F = inv.reshape(-1)[L]
    q = V[F]; F = F[np.linalg.norm(np.cross(q[:,1]-q[:,0], q[:,2]-q[:,0]), axis=1) > 1e-10]; b = o.data.materials[0].node_tree.nodes["Principled BSDF"]; g = o.data.materials[0].name in GLOW
    return [V, N, F, np.tile(np.append(np.sqrt(b.inputs["Base Color"].default_value[:3]), 1.), (len(V), 1)), np.tile([b.inputs["Roughness"].default_value, 1.6 if g else 0.], (len(V), 1))]
def openness(J, rays):      # the arms work outside, so they are measured without the body round them
    A_ = {k: q for k, q in J.items() if k.split("_")[0] in ("arm","fore","tele","wrist","finger","tip")}
    for part_ in ({k: q for k, q in J.items() if k not in A_}, A_): _open(part_, rays)
def _open(J, rays, reach=.5):
    k = np.cumsum([0]+[len(q[0]) for q in J.values()]); T = BVHTree.FromPolygons(np.vstack([q[0] for q in J.values()]).tolist(), np.vstack([q[2]+a for q, a in zip(J.values(), k)]).tolist()); i = np.arange(rays)+.5; z = np.sqrt(1-i/rays); f = i*2.39996; H = np.c_[np.cos(f)*np.sqrt(1-z*z), np.sin(f)*np.sqrt(1-z*z), z]
    for q in J.values():
        for a, (v, n) in enumerate(zip(q[0], q[1])):
            u = np.cross(n, [1,0,0] if abs(n[0]) < .8 else [0,1,0]); u /= np.linalg.norm(u)+1e-9; w = np.cross(n, u); o = Vector(v+n*.004); h = 0.
            for d in H @ np.array([u, w, n]): r = T.ray_cast(o, Vector(d), reach)[3]; h += 1. if r is None else (r/reach)**.7
            q[3][a,3] = h/rays
def glb(path, J):
    B = b""; views = []; acc = []; meshes = []; nodes = []; names = list(ORG)
    def put(a, ct, ty, target, norm=False):
        nonlocal B
        B += b"\0"*(-len(B) % 4); d = a.tobytes(); views.append(dict(buffer=0, byteOffset=len(B), byteLength=len(d), target=target)); q = dict(bufferView=len(views)-1, componentType=ct, count=a.size if ty == "SCALAR" else len(a), type=ty)
        if norm: q["normalized"] = True
        if ty == "VEC3": q["min"] = a.min(0).tolist(); q["max"] = a.max(0).tolist()
        acc.append(q); B += d; return len(acc)-1
    for n in names:
        V, N, F, C, U = J[n]; o = ORG[n]; V = V-o
        R = ROT.get(n, np.eye(3))
        if n in AX: z = -(G @ AX[n]); x = np.cross([0,1,0], z); x /= np.linalg.norm(x); R = np.c_[x, np.cross(z, x), z]      # local z = the prop's axis
        V, N = V @ G.T @ R, N @ G.T @ R
        meshes.append(dict(name=n, primitives=[dict(attributes=dict(POSITION=put(V.astype("<f4"),5126,"VEC3",34962), NORMAL=put(N.astype("<f4"),5126,"VEC3",34962), COLOR_0=put((np.clip(C,0,1)*255+.5).astype("u1"),5121,"VEC4",34962,True), TEXCOORD_0=put(U.astype("<f4"),5126,"VEC2",34962)), indices=put(F.astype("<u4").reshape(-1),5125,"SCALAR",34963), material=0)]))
        t = np.eye(4); t[:3,:3] = R; t[:3,3] = G @ o; nodes.append(dict(name=n, mesh=len(meshes)-1, matrix=t.T.reshape(-1).tolist()))
    for k, n in enumerate(names):      # places counted from the joint it hangs on and in its frame
        if k: u_ = UP.get(n, "body"); Q = ROT.get(u_, np.eye(3)).T; m = np.eye(4); m[:3,:3] = Q @ np.array(nodes[k]["matrix"]).reshape(4,4).T[:3,:3]; m[:3,3] = Q @ G @ (ORG[n]-ORG[u_]); nodes[k]["matrix"] = m.T.reshape(-1).tolist(); nodes[names.index(UP.get(n, "body"))].setdefault("children", []).append(k)
        if n in AXIS: nodes[k]["extras"] = dict(axis=AXIS[n])
    j = json.dumps(dict(asset=dict(version="2.0", generator="atlas_game.py"), scene=0, scenes=[dict(nodes=[0])], nodes=nodes, meshes=meshes, materials=[dict(name="shell")], accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(B))])).encode(); j += b" "*(-len(j) % 4); B += b"\0"*(-len(B) % 4)
    open(path, "wb").write(struct.pack("<III", 0x46546C67, 2, 28+len(j)+len(B))+struct.pack("<II", len(j), 0x4E4F534A)+j+struct.pack("<II", len(B), 0x004E4942)+B)
#            shell frame blade_shell blade_frame other tiny rays
for lod, (a, b, c, d, e, f, rays) in enumerate(((9000,1500,3800,900,220,70,36),(2400,420,800,180,64,18,24),(760,120,220,50,18,0,16))):
    P = {}
    for o in OBJ:
        n = base(o); t = dict(shell=a, frame=b, belly=a//6, lid=a//12, lid_seal=a//40, blade_shell=c, blade_frame=d, blade_tip=c//20, num=[400,120,0][lod], bolt=[24,0,0][lod], lip=[320,90,30][lod], collar=[420,110,30][lod], lining=int(b*.4), sleeve=e*2, upper=e*4, link=max(f//2,10), pad=max(f//4,6), joint=max(f//2,10) if lod else 44).get(n, f if n.split("_")[0]+"" in ("iris",) or n in TINY else e)
        if n == "eye_rim" or n == "status" or n == "duct": t = int(t*(2.2 if lod == 0 else 1.6))
        if t: P.setdefault(NODE[o.name], []).append(part(o, t))
    if any(k not in P for k in ORG): 
        for k in ORG:
            if k not in P: P[k] = [part(next(o for o in OBJ if NODE[o.name] == k), 12)]
    J = {k: (lambda L, s: [np.vstack([q[0] for q in L]), np.vstack([q[1] for q in L]), np.vstack([q[2]+x for q, x in zip(L, s)]), np.vstack([q[3] for q in L]), np.vstack([q[4] for q in L])])(L, np.cumsum([0]+[len(q[0]) for q in L])) for k, L in P.items()}
    openness(J, rays); p = f"{OUT}/atlas_{lod}.glb"; glb(p, J); print(f"LOD {lod}: {sum(len(q[2]) for q in J.values())} triangles, {sum(len(q[0]) for q in J.values())} points, {os.path.getsize(p)//1024} KB", {k: len(q[2]) for k, q in J.items()})
