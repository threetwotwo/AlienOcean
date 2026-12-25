"""Mission kit 0.1 (25 Dec 2026, thread "Build the robots and AI companions"): the corporation's shared parts, for robots, sub, ships and Haven.
Look rules: ../MISSION_LOOK.md. Colours are Gary's own from Thalassa v20.19 (companion-assets.js, expedition-assets.js).
Metres; forward = Blender +Y (Godot -Z); up = Z. Parts: eye, thruster, lamp, handle, joint, limb, gripper, shell. Materials go by name."""
import bpy, bmesh, math, os
import numpy as np
from mathutils import Vector
SRGB = dict(shell=(.92,.91,.88), shell_low=(.78,.82,.85), slate=(.27,.33,.39), graphite=(.11,.145,.18), titanium=(.56,.62,.67), ochre=(.92,.62,.18),
            lens=(.03,.045,.06), iris=(.20,.30,.35), status=(.45,.97,.90), lamp=(1,.96,.86), shine=(1,1,1))
KIND = dict(shell=(.45,0,.05), shell_low=(.35,0,.15), slate=(.25,0,.3), graphite=(.15,0,.5), titanium=(.9,0,0), ochre=(.4,0,.1), lens=(.7,0,.2), iris=(.8,0,0), status=(0,1,0), lamp=(0,1,0), shine=(0,1,0))   # polished, glows, dull
ROUGH = dict(shell=.38, shell_low=.45, slate=.55, graphite=.7, titanium=.28, ochre=.42, lens=.05, iris=.3)
lin = lambda c: c/12.92 if c <= .04045 else ((c+.055)/1.055)**2.4
def mat(n):
    m = bpy.data.materials.get(n)
    if m: return m
    m = bpy.data.materials.new(n); m.use_nodes = True; p = m.node_tree.nodes["Principled BSDF"]; c = (*map(lin, SRGB[n]), 1)
    p.inputs["Base Color"].default_value = c; p.inputs["Roughness"].default_value = ROUGH.get(n, .4); p.inputs["Metallic"].default_value = .8 if n == "titanium" else 0
    if KIND[n][1]: p.inputs["Emission Color"].default_value = c; p.inputs["Emission Strength"].default_value = 1.5
    return m
def mesh(name, VF, m, parent=None, sharp=38, bevel=0, thick=0):
    V, F = VF; me = bpy.data.meshes.new(name); me.from_pydata([tuple(map(float, v)) for v in V], [], F); me.update()
    b = bmesh.new(); b.from_mesh(me); bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-6)
    if thick: bmesh.ops.recalc_face_normals(b, faces=b.faces); bmesh.ops.solidify(b, geom=b.faces[:], thickness=thick)
    if bevel: bmesh.ops.bevel(b, geom=[e for e in b.edges if e.is_manifold and e.calc_face_angle() > math.radians(sharp)], offset=bevel, segments=3, profile=.5, affect="EDGES")
    bmesh.ops.recalc_face_normals(b, faces=b.faces); b.to_mesh(me); b.free()      # the game draws only outsides
    me.materials.append(mat(m)); c = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); c.data.foreach_set("color", [*KIND[m], 1.]*len(me.vertices))
    me.polygons.foreach_set("use_smooth", [True]*len(me.polygons)); me.set_sharp_from_angle(angle=math.radians(sharp))
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); o.parent = parent; return o
def empty(name, parent=None, at=(0,0,0), rot=(0,0,0)):
    o = bpy.data.objects.new(name, None); bpy.context.collection.objects.link(o); o.parent = parent; o.location = at; o.rotation_euler = rot; return o
def grid(fn, nu, nv, wrap_u=True, flip=False):
    """fn(u,v) -> xyz, u round (0..1), v along (0..1)"""
    V = [fn(i/nu, j/nv) for j in range(nv+1) for i in range(nu if wrap_u else nu+1)]; w = nu if wrap_u else nu+1; F = []
    for j in range(nv):
        for i in range(nu):
            a, b = j*w+i, j*w+(i+1) % w
            q = (a, b, b+w, a+w); F.append(q[::-1] if flip else q)
    return V, F
def ell(rx, ry, rz, c=(0,0,0), v0=0., v1=1., e=1.):
    def f(u, v):
        t = (v0+(v1-v0)*v)*math.pi; a = u*2*math.pi; s = lambda x: math.copysign(abs(x)**e, x)
        return (c[0]+rx*s(math.sin(t))*s(math.cos(a)), c[1]+ry*s(math.sin(t))*s(math.sin(a)), c[2]+rz*s(math.cos(t)))
    return f
def tube(P, r, n=14, closed=False, cap=True):
    P = np.array(P, float); r = np.broadcast_to(r, len(P)).astype(float)
    T = (np.roll(P,-1,0)-np.roll(P,1,0)) if closed else np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1)[:,None]
    up = np.array([0,0,1.]) if abs(T[0][2]) < .9 else np.array([1.,0,0]); N = []
    for t in T: up = up-t*(up@t); up /= np.linalg.norm(up); N.append(up.copy())
    V = [P[i]+r[i]*(math.cos(2*math.pi*k/n)*N[i]+math.sin(2*math.pi*k/n)*np.cross(T[i],N[i])) for i in range(len(P)) for k in range(n)]
    F = []; L = len(P)
    for i in range(L if closed else L-1):
        for k in range(n): F.append((i*n+k, i*n+(k+1)%n, ((i+1)%L)*n+(k+1)%n, ((i+1)%L)*n+k))
    if cap and not closed: F += [tuple(range(n))[::-1], tuple((L-1)*n+k for k in range(n))]
    return V, F
def lathe(prof, n=48, axis="y", c=(0,0,0)):
    """prof: [(radius, along)]; smooth ring body round an axis"""
    def put(r, h, a):
        x, y = r*math.cos(a), r*math.sin(a)
        p = dict(y=(x, h, y), z=(x, y, h), x=(h, x, y))[axis]; return tuple(p[i]+c[i] for i in range(3))
    V = [put(r, h, 2*math.pi*k/n) for r, h in prof for k in range(n)]; L = len(prof); s = {"y":1,"z":0,"x":0}[axis]; F = []
    for j in range(L-1):
        for k in range(n):
            q = (j*n+k, j*n+(k+1)%n, (j+1)*n+(k+1)%n, (j+1)*n+k); F.append(q[::-1] if s else q)
    return V, F
def curve(pts, n=40):
    """Catmull-Rom through pts"""
    P = np.array(pts, float); P = np.vstack([2*P[0]-P[1], P, 2*P[-1]-P[-2]]); out = []
    m = len(P)-3
    for q in np.linspace(0, m-1e-6, n):
        i = int(q); t = q-i; a,b,c,d = P[i:i+4]
        out.append(.5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3))
    return np.array(out)

def turned(prof, at=(0,0,0), d=(0,1,0), n=40):
    """a turned part: prof [(radius, along)] round the direction d from the point at"""
    V, F = lathe(prof, n, "y"); q = Vector((0,1,0)).rotation_difference(Vector(d).normalized()); return [q @ Vector(v)+Vector(at) for v in V], F
def hull(ys, w, up, dn, e=2.6, zc=lambda y: 0, nu=72, u0=0., u1=1.):
    """a body lofted along Y with rounded-box sections (e: 2 = ellipse, 4 = boxy); u0..u1 picks a part of the way round (0 = right, .25 = top)"""
    def f(u, v):
        y = ys[min(int(v*(len(ys)-1)+.5), len(ys)-1)]; a = 2*math.pi*(u0+(u1-u0)*u); s = lambda q: math.copysign(abs(q)**(2/e), q); h = up(y) if math.sin(a) > 0 else dn(y)
        return (w(y)*s(math.cos(a)), y, zc(y)+h*s(math.sin(a)))
    return grid(f, nu, len(ys)-1, wrap_u=(u1-u0) >= .9999)
def blunt(y0, y1, p0=2.4, p1=2.4, a0=.1, a1=.1):
    """1 in the middle, closing roundly over the lengths a0 and a1 at the two ends"""
    def f(y):
        q = 1.
        if y < y0+a0: q *= max(1-abs((y0+a0-y)/a0)**p0, 0)**(1/p0)
        if y > y1-a1: q *= max(1-abs((y-y1+a1)/a1)**p1, 0)**(1/p1)
        return q
    return f
def cosy(y0, y1, n): return [y0+(y1-y0)*(.5-.5*math.cos(math.pi*k/n)) for k in range(n+1)]
def slab(outline, thick, at=(0,0,0), axis="x"):
    """a flat plate from an outline [(a, b)]: axis x -> a = y, b = z"""
    V = []; n = len(outline)
    for s in (-.5, .5):
        for a, b in outline: p = dict(x=(s*thick, a, b), z=(a, b, s*thick), y=(a, s*thick, b))[axis]; V.append(tuple(p[i]+at[i] for i in range(3)))
    return V, [tuple(range(n))[::-1], tuple(range(n, 2*n))]+[(i, (i+1) % n, n+(i+1) % n, n+i) for i in range(n)]

# ---- shared parts ----
def eye(parent, at, R, rot=(0,0,0), opening=.42):
    """The one camera eye, looking along +Y. R = radius of the glass. Named parts can move: eye (gimbal), iris_k (blades), status (light)."""
    e = empty("eye", parent, at, rot); T = lambda p: turned([(a*R, b*R) for a, b in p])
    mesh("eye_house", T([(0,-1.0),(.70,-1.0),(.98,-.82),(1.16,-.45),(1.20,-.10)]), "slate", e)
    mesh("eye_rim", T([(1.20,-.10),(1.27,-.06),(1.28,.06),(1.24,.16),(1.12,.20),(1.03,.15),(1.0,.05),(1.0,-.12)]), "titanium", e, 50)
    mesh("eye_bed", T([(0,-.30),(.99,-.30),(.99,-.03),(.80,-.10),(0,-.12)]), "lens", e)
    mesh("status", turned([(R*(.885+.040*math.cos(t)), R*(-.02+.040*math.sin(t))) for t in np.linspace(0, 2*math.pi, 13)], n=64), "status", e)
    N = 8; o = opening
    for k in range(N):      # real blades: each leans over the next one
        V = []; a0 = 2*math.pi*k/N
        for j in range(7):
            q = j/6
            for i in range(7):
                p = i/6; r = (o+.04+(.80-o-.04)*q)*R; a = a0+(p*1.10+(1-q)*.45)*2*math.pi/N
                if j == 0: r = R*(o/math.cos((p-.5)*2*math.pi/N*.92)*.985)
                V.append((r*math.sin(a), R*(-.075+.050*p+.045*(1-q)), r*math.cos(a)))
        mesh("iris_%d" % k, (V, [(j*7+i, j*7+i+1, j*7+i+8, j*7+i+7) for j in range(6) for i in range(6)]), "iris", e, thick=.012*R)
    mesh("pupil", T([(0,-.11),(o*1.1,-.11),(o*1.1,-.03),(0,-.030)]), "lens", e)
    B = lambda x, z: .12*R*math.sqrt(max(1-x*x-z*z, 0))
    for x, z, r in ((-.30,.36,.13), (.26,-.30,.05)): mesh("glint", grid(ell(R*r, R*.02, R*r, (R*x, B(x,z), R*z)), 20, 8), "shine", e)
    return e
def thruster(parent, at, d, R=.045, L=1.25, duct="shell"):
    """The one ducted thruster, pushing water along -d. R = blade radius."""
    t = empty("thruster", parent); T = lambda p, n=44: turned([(a*R, b*R) for a, b in p], at, d, n)
    mesh("duct", T([(1.05,.50*L),(1.13,.545*L),(1.25,.50*L),(1.31,.32*L),(1.29,.0),(1.20,-.38*L),(1.13,-.50*L)]), duct, t)
    mesh("duct_in", T([(1.13,-.50*L),(1.07,-.505*L),(1.03,-.3*L),(1.03,.38*L),(1.05,.50*L),(1.10,.50*L),(1.13,-.50*L)]), "graphite", t)
    mesh("hub", T([(0,.42),(.10,.40),(.22,.26),(.25,.05),(.25,-.30),(.17,-.52),(0,-.62)], 24), "titanium", t)
    y = Vector(d).normalized(); q = Vector((0,1,0)).rotation_difference(y); p = empty("prop", t)
    for k in range(3):
        a0 = 2*math.pi*k/3; V = []
        for j in range(9):
            r = .2+.78*j/8; c = .62*math.sin(math.pi*min(.25+.62*j/8, 1)); tw = math.radians(62-34*j/8)
            for i in range(7): s = (i/6-.5)*c+.10*(j/8)**2; a = a0+s*math.sin(tw)/r; V.append(q @ Vector((r*R*math.cos(a), s*math.cos(tw)*R*.75, r*R*math.sin(a)))+Vector(at))
        mesh("blade_%d" % k, (V, [(j*7+i, j*7+i+1, j*7+i+8, j*7+i+7) for j in range(8) for i in range(6)]), "slate", p, thick=.045*R)
    for k in range(3):
        a = 2*math.pi*(k+.5)/3; u = q @ Vector((math.cos(a), 0, math.sin(a))); b = Vector(at)-y*(.36*R*L); mesh("vane", tube([b+u*.18*R, b+u*1.08*R], .055*R, 8), "titanium", t)
    return t
def lamp(parent, at, d=(0,1,0), R=.015):
    l = empty("lamp", parent); T = lambda p: turned([(a*R, b*R) for a, b in p], at, d, 28)
    mesh("lamp_house", T([(0,-1.5),(.75,-1.45),(1.08,-1.0),(1.15,0),(1.10,.16),(.95,.16),(.92,-.06)]), "titanium", l); mesh("lamp_lens", T([(0,-.4),(.93,-.4),(.93,-.05),(.6,.08),(0,.12)]), "lamp", l); return l
def handle(parent, a, b, out, r=.008, m="ochre"):
    """The one handle, for a gloved adult hand: ochre grip on two titanium feet"""
    a, b, o = Vector(a), Vector(b), Vector(out); L = b-a; P = curve([a, a+o*.72+L*.035, a+o+L*.16, a+o+L*.5, a+o+L*.84, b+o*.72-L*.035, b], 40)
    mesh("handle", tube(P, r, 14), m, parent)
    for p in (a, b): mesh("foot", turned([(r*2.1,-r*.3),(r*2.1,r*.5),(r*1.7,r*.9),(0,r*1.0)], p, o, 24), "titanium", parent)
def joint(parent, at, axis, r, w):
    ax = Vector(axis).normalized(); T = lambda p: turned(p, at, ax, 32); h = w/2
    mesh("joint", T([(0,-h*.92),(r*.55,-h*.92),(r*.60,-h),(r*.88,-h),(r,-h*.82),(r,h*.82),(r*.88,h),(r*.60,h),(r*.55,h*.92),(0,h*.92)]), "titanium", parent, 50)
def limb(parent, p, q, r0, r1, m="shell", gap=.0):
    """a limb's shell: a soft tapered sleeve between two joints"""
    p, q = Vector(p), Vector(q); L = (q-p).length; d = (q-p)/L; n = 12; prof = [(0, 0)]
    for k in range(n+1): a = math.pi/2*k/n; prof.append((r0*(.55+.45*math.sin(a)), r0*.5*(1-math.cos(a))))
    prof += [((r0+(r1-r0)*t)*(1+.10*math.sin(math.pi*t)), r0*.5+(L-r0*.5-r1*.5)*t) for t in np.linspace(.08,.92,10)]
    for k in range(n+1): a = math.pi/2*k/n; prof.append((r1*(.55+.45*math.cos(a)), L-r1*.5+r1*.5*math.sin(a)))
    mesh("limb", turned(prof+[(0, L)], p, d, 32), m, parent)
def gripper(parent, at, d, side, s=1., spread=.55):
    """The one hand: a titanium wrist and three padded fingers, two against one"""
    y = Vector(d).normalized(); x = Vector(side); x = (x-y*x.dot(y)).normalized(); z = x.cross(y); at = Vector(at); g = empty("gripper", parent)
    mesh("wrist", turned([(0,-.004*s),(.015*s,-.004*s),(.018*s,.0),(.018*s,.014*s),(.014*s,.020*s),(0,.022*s)], at, y, 28), "titanium", g, 50)
    for sx, sz in ((1,.55), (1,-.55), (-1,0)):
        b = at+y*.016*s+x*sx*.010*s+z*sz*.018*s; o = x*sx
        P = curve([b, b+y*.018*s+o*.020*s*spread*1.4, b+y*.042*s+o*.022*s*spread*1.5, b+y*.064*s+o*.006*s], 18); mesh("finger", tube(P, np.linspace(.0072, .0050, 18)*s, 12), "slate", g)
        mesh("pad", grid(ell(.0066*s, .0066*s, .0066*s, P[-1]), 16, 10), "graphite", g)
def save(out, name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, name+".glb"), export_apply=True, export_vertex_color="ACTIVE", export_yup=True); bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, name+".blend"))
    print(name, sum(len(p.vertices)-2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons), "triangles")
def fresh(name): bpy.ops.wm.read_factory_settings(use_empty=True); return empty(name)
