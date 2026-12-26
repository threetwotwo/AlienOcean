"""Atlas as game models: python3.13 atlas_game.py atlas.blend OUT_DIR  -> atlas_0.glb (near), atlas_1, atlas_2 (far) + numbers.
Game axes: x right, y up, -z ahead. Nodes: body > blade_l, blade_r (origin = joint), eye, prop_l, prop_r (turn round their own z).
Surface "shell" for look/painted_shell.gdshader: COLOR = square root of the linear colour, a = openness to light; UV = roughness, own glow. The dome over the eye is left out: the lens has its own gloss."""
import bpy, sys, os, json, struct, math, numpy as np
from mathutils import Vector; from mathutils.bvhtree import BVHTree; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import skin
from parts import GLOW as GLOWS, METAL
SRC, OUT = sys.argv[1:3]; os.makedirs(OUT, exist_ok=True); bpy.ops.wm.open_mainfile(filepath=SRC); G = np.array([[1,0,0],[0,0,1],[0,-1,0]], float); D = bpy.context.evaluated_depsgraph_get
JOINTS = ["blade_l","blade_r","ear_l","ear_r","eye","lid_u","lid_l"]+["%s_%s" % (a, s) for s in "lr" for a in ("arm","ram","rod","fore","tele","wrist")]+["%s_%s_%d" % (a, s, k) for s in "lr" for a in ("finger","tip") for k in range(3)]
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
BIG = ("shell","neck_shell","neck_frame","chin","lid_low","frame","belly","lid","blade_shell","blade_frame","blade_tip","upper","lining"); TINY = ("glint","foot","vane","pull","laser","laser_dot","ear_rubber","iris","pupil","eye_bed","lamp_house","joint","pad","wrist","blade","hub","duct_in","drawer_frame","tick","ember","barrel","coat","eye_step","spiral","thumb_cup","thumb_key","tail_glass","mark","pin_dot","lug","ram_ring","hinge_key","rod_eye","fguard","gaiter","lid_pin","rod")
ROUND = ("eye_rim","eye_rim2","eye_step","eye_bed","tick","status","ember","barrel","barrel_ring","tail_ring","tail_glass","foot","grip","duct_lip","duct_band","guard","vane","hub","spiral","thumb_cup","thumb_key","collar","glint","hinge","hinge_key","lid_pin","wiper","clamp","mark","pin_dot","ram","ram_ring","rod","rod_eye","lug","sleeve_band","gaiter","knuckle_a","knuckle_b")      # near by these are drawn as made: thinning makes a ring angular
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
    q = V[F]; F = F[np.linalg.norm(np.cross(q[:,1]-q[:,0], q[:,2]-q[:,0]), axis=1) > 1e-10]; b = o.data.materials[0].node_tree.nodes["Principled BSDF"]; g = GLOWS.get(o.data.materials[0].name, -1. if o.data.materials[0].name in METAL else 0.)      # below nothing = bare metal
    gl = np.full(len(V), g)
    if base(o).startswith("iris"): c_ = np.array(bpy.data.objects["eye"].matrix_world.translation); h = np.clip(.45-(V[:,2]-c_[2])/.125, 0, 1); gl = .25+2.6*h*h      # light pools in the lower half of an eye
    return [V, N, F, np.tile(np.append(np.sqrt(b.inputs["Base Color"].default_value[:3]), 1.), (len(V), 1)), np.c_[np.full(len(V), b.inputs["Roughness"].default_value), gl], np.full(len(V), OBJ.index(o))]
def openness(J, rays):      # the arms work outside and the eyelids come out of their pocket, so they are measured without the body round them
    A_ = {k: q for k, q in J.items() if k.split("_")[0] in ("arm","ram","rod","fore","tele","wrist","finger","tip")}
    L_ = [{k: q} for k, q in J.items() if k.startswith("lid_")]
    for part_ in ({k: q for k, q in J.items() if k not in A_ and not k.startswith("lid_")}, A_, *L_): _open(part_, rays)
def _open(J, rays, reach=.5):
    k = np.cumsum([0]+[len(q[0]) for q in J.values()]); T = BVHTree.FromPolygons(np.vstack([q[0] for q in J.values()]).tolist(), np.vstack([q[2]+a for q, a in zip(J.values(), k)]).tolist()); i = np.arange(rays)+.5; z = np.sqrt(1-i/rays); f = i*2.39996; H = np.c_[np.cos(f)*np.sqrt(1-z*z), np.sin(f)*np.sqrt(1-z*z), z]
    for q in J.values():
        for a, (v, n) in enumerate(zip(q[0], q[1])):
            u = np.cross(n, [1,0,0] if abs(n[0]) < .8 else [0,1,0]); u /= np.linalg.norm(u)+1e-9; w = np.cross(n, u); o = Vector(v+n*.004); h = 0.
            for d in H @ np.array([u, w, n]): r = T.ray_cast(o, Vector(d), reach)[3]; h += 1. if r is None else (r/reach)**.7
            q[3][a,3] = h/rays
def own_frame(n):
    if n not in AX: return ROT.get(n, np.eye(3))
    z = -(G @ AX[n]); x = np.cross([0,1,0], z); x /= np.linalg.norm(x); return np.c_[x, np.cross(z, x), z]      # a prop turns round its local z
def glb(path, J):
    B = b""; views = []; acc = []; meshes = []; nodes = []; names = list(ORG)
    def put(a, ct, ty, target, norm=False):
        nonlocal B
        B += b"\0"*(-len(B) % 4); d = a.tobytes(); views.append(dict(buffer=0, byteOffset=len(B), byteLength=len(d), target=target)); q = dict(bufferView=len(views)-1, componentType=ct, count=a.size if ty == "SCALAR" else len(a), type=ty)
        if norm: q["normalized"] = True
        if ty == "VEC3": q["min"] = a.min(0).tolist(); q["max"] = a.max(0).tolist()
        acc.append(q); B += d; return len(acc)-1
    for n in names:
        V, N, F, C, U = J[n][:5]; sheet = J[n][5] if len(J[n]) > 5 and J[n][5].ndim == 2 else None; o = ORG[n]; V = V-o
        R = own_frame(n)
        V, N = V @ G.T @ R, N @ G.T @ R
        meshes.append(dict(name=n, primitives=[dict(attributes=dict(POSITION=put(V.astype("<f4"),5126,"VEC3",34962), NORMAL=put(N.astype("<f4"),5126,"VEC3",34962), COLOR_0=put((np.clip(C,0,1)*255+.5).astype("u1"),5121,"VEC4",34962,True), TEXCOORD_0=put(U.astype("<f4"),5126,"VEC2",34962), **(dict(TEXCOORD_1=put(sheet.astype("<f4"),5126,"VEC2",34962)) if sheet is not None else {})), indices=put(F.astype("<u4").reshape(-1),5125,"SCALAR",34963), material=0)]))
        t = np.eye(4); t[:3,:3] = R; t[:3,3] = G @ o; nodes.append(dict(name=n, mesh=len(meshes)-1, matrix=t.T.reshape(-1).tolist()))
    for k, n in enumerate(names):      # places counted from the joint it hangs on and in its frame
        if k: u_ = UP.get(n, "body"); Q = ROT.get(u_, np.eye(3)).T; m = np.eye(4); m[:3,:3] = Q @ np.array(nodes[k]["matrix"]).reshape(4,4).T[:3,:3]; m[:3,3] = Q @ G @ (ORG[n]-ORG[u_]); nodes[k]["matrix"] = m.T.reshape(-1).tolist(); nodes[names.index(UP.get(n, "body"))].setdefault("children", []).append(k)
        if n in AXIS: nodes[k]["extras"] = dict(axis=AXIS[n])
    j = json.dumps(dict(asset=dict(version="2.0", generator="atlas_game.py"), scene=0, scenes=[dict(nodes=[0])], nodes=nodes, meshes=meshes, materials=[dict(name="shell")], accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(B))])).encode(); j += b" "*(-len(j) % 4); B += b"\0"*(-len(B) % 4)
    open(path, "wb").write(struct.pack("<III", 0x46546C67, 2, 28+len(j)+len(B))+struct.pack("<II", len(j), 0x4E4F534A)+j+struct.pack("<II", len(B), 0x004E4942)+B)
#            shell frame blade_shell blade_frame other tiny rays
ONLY = os.environ.get('LODS', '012')      # LODS=0 while trying things
for lod, (a, b, c, d, e, f, rays) in enumerate(((9500,1300,3600,900,360,80,36),(2400,420,800,180,64,18,24),(760,120,220,50,18,0,16))):
    if str(lod) not in ONLY: continue
    P = {}
    for o in OBJ:
        n = base(o); t = dict(shell=a, frame=b, belly=a//6, chin=a//5, lid=a//9, lid_low=a//16, shoulder=[1500,160,60][lod], lid_seal=a//40, blade_shell=int(c*.75), neck_shell=int(c*.4), blade_frame=int(d*.75), neck_frame=int(d*.4), blade_tip=c//20, num=[400,120,0][lod], bolt=[24,0,0][lod], lip=[320,90,30][lod], collar=[420,110,30][lod], lining=int(b*.4), sleeve=e*2, upper=e*4, link=max(f//2,10), pad=max(f//4,6), joint=max(f//2,10) if lod else 44).get(n, f if n.split("_")[0]+"" in ("iris",) or n in TINY else e)
        if n in ("eye_rim","status","duct"): t = int(t*(2.2 if lod == 0 else 1.6))
        if n in ROUND and lod == 0: t = 10**6
        if n in ("tick","spiral","mark") and lod: t = [0,40,0][lod]*(n == "spiral")
        if t: P.setdefault(NODE[o.name], []).append(part(o, t))
    if any(k not in P for k in ORG): 
        for k in ORG:
            if k not in P: P[k] = [part(next(o for o in OBJ if NODE[o.name] == k), 12)]
    J = {k: (lambda L, s: [np.vstack([q[0] for q in L]), np.vstack([q[1] for q in L]), np.vstack([q[2]+x for q, x in zip(L, s)]), np.vstack([q[3] for q in L]), np.vstack([q[4] for q in L]), np.concatenate([q[5] for q in L])])(L, np.cumsum([0]+[len(q[0]) for q in L])) for k, L in P.items()}
    openness(J, rays); FR = [i for i, o in enumerate(OBJ) if base(o) in ("shell","belly","chin","blade_shell","neck_shell")]; UNDER = [i for i, o in enumerate(OBJ) if base(o) in ("frame","blade_frame","neck_frame")]; gone = 0
    for k, q in J.items():      # the frame under his plates is never seen
        h = (q[3][q[2],3].max(1) < .03) & np.isin(q[5][q[2][:,0]], FR); T_ = BVHTree.FromPolygons(q[0].tolist(), q[2][np.isin(q[5][q[2][:,0]], FR)].tolist() or [(0,0,0)])
        of_ = q[5][q[2][np.isin(q[5][q[2][:,0]], FR)][:,0]]
        for t in np.nonzero(h)[0]: v_ = q[0][q[2][t]].mean(0); n_ = q[1][q[2][t]].mean(0); r_ = T_.ray_cast(Vector(v_+n_*.0004), Vector(n_), .03)[2]; h[t] = r_ is not None and of_[r_] != q[5][q[2][t,0]]      # only what ANOTHER plate covers: the walls of a slot face each other and are seen
        for t in np.nonzero(np.isin(q[5][q[2][:,0]], UNDER))[0]:      # a plate lies over the whole triangle: asked at points 3 mm apart, for a seam is only 6 mm wide
            a_, b_, c_ = q[0][q[2][t]]; n_ = Vector(q[1][q[2][t]].mean(0)); m_ = int(np.ceil(max(np.linalg.norm(b_-a_), np.linalg.norm(c_-a_), np.linalg.norm(c_-b_))/.003))
            h[t] = all(T_.ray_cast(Vector(a_+(b_-a_)*i/m_+(c_-a_)*j/m_), n_, .012)[0] is not None for i in range(m_+1) for j in range(m_+1-i))
        q[2] = q[2][~h]; gone += h.sum(); u, inv = np.unique(q[2], return_inverse=True); q[2] = inv.reshape(-1,3); q[:2] = [q[0][u], q[1][u]]; q[3:] = [x[u] for x in q[3:]]
    print("hidden triangles left out:", gone)
    if lod < 2: J = skin.bake(J, {i: (o, base(o) in BIG) for i, o in enumerate(OBJ)}, G, {n: G.T @ own_frame(n) for n in J}, f"{OUT}/atlas_{lod}", [2048,1024][lod])
    p = f"{OUT}/atlas_{lod}.glb"; glb(p, J); print(f"LOD {lod}: {sum(len(q[2]) for q in J.values())} triangles, {sum(len(q[0]) for q in J.values())} points, {os.path.getsize(p)//1024} KB", {k: len(q[2]) for k, q in J.items()})
