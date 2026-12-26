"""Atlas, the Lop (picked by Gary 26 Dec 05:40Z). python3.13 lop.py OUT_DIR
One cast body; two hanging blades on shoulder joints; each blade has a window with an upright grip in it. Moving parts: blade_l, blade_r (origin = the joint), eye, props; cradle, and on it for each side: arm, fore, tele, wrist, finger_0..2 with tip_0..2.
v2 (Gary 26 Dec 06:01Z: "Make the arms retractable and more functional/complex"): the arms lie folded inside his belly; the cradle sinks, they open outward and reach."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field import *
OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True)
PIV = A(.098, -.043, .112)      # the joint sits inside the blade's root, so root and shoulder stay together in every pose
def atlas():
    r = fresh("atlas_lop"); jy = -.195
    L = Blade([(.112,-.046,.128),(.165,-.068,.186),(.243,-.118,.186),(.288,-.165,.075),(.284,-.182,-.080),(.256,-.180,-.212)], [.034,.046,.064,.088,.078,.010], [.021,.009], ((.2,1,0),(.35,1,.1),(.75,.7,.5),(1,.25,.1),(1,.12,0),(1,.1,0)))
    tz = .070; C = L.C[int(np.abs(L.C[24:,2]-tz).argmin())+24]; BX = C[0]-.066      # the grip stands in a window at the blade's inner edge
    def window(q): return np.maximum(box_(q, (BX+.0225, C[1], tz), (.0425, .06, .064), .022), -1)
    def blade(q): return cut(.006, L(q), window(q))
    LX, LY, LC, ZA = .098, .138, -.045, -.106      # the opening in his belly: half width, half length, middle; height of the folded arms
    lid = lambda p, g=0: box_(p, (0, LC, -.30), (LX-g, LY-g, .60), .052)
    room = lambda p: np.maximum(lid(p), p[:,2]+.084)
    brow = [(.098*math.sin(a), .116+.012*math.cos(a), .098*math.cos(a)) for a in np.linspace(-1.35, 1.35, 15)]
    def hull(p):
        q = sym(p); d = U(.05, blob(p, (0,0,0), (.138,.134,.136)), blob(p, (0,-.095,-.010), (.112,.132,.106))); d = U(.05, d, box_(p, (0,-.045,-.080), (.118,.156,.080), .072))
        d = U(.05, d, seg(q, (.062,-.036,.078), (.086,-.040,.104), .052, .040)); d = haunch(d, q, -.035, jy); d = U(.034, d, pipe(p, brow, [.004]+[.007]+[.011]*11+[.007]+[.004], 28)); return bore(cut(.004, d, eyecut(p, .120, .078)), q, jy)
    body = lambda p: cut(.004, hull(p), room(p))
    cast(r, body, [ring(-.052)]); face(r, .110, .074, lx=.088, lz=-.076); jets(r, jy); tail(r, -.222, .012)
    # ---- the cradle: his belly plate, on two posts ----
    c = empty("cradle", r, (0, LC, ZA)); k0 = set(bpy.data.objects); PZ = -.1275
    field("cradle_shell", lambda p: np.maximum(np.maximum(hull(p), lid(p, .003)), p[:,2]-PZ), "shell", c); mesh("cradle_floor", slab([(x*(LX-.014), LC+y*(LY-.014)) for x, y in ((-1,-.7),(-.88,-.9),(-.6,-1),(.6,-1),(.88,-.9),(1,-.7),(1,.7),(.88,.9),(.6,1),(-.6,1),(-.88,.9),(-1,.7))], .003, (0,0,PZ+.0012), "z"), "graphite", c)
    for y in (LC-.085, LC+.085): mesh("post", tube([(0,y,PZ),(0,y,PZ+.100)], .0085, 24), "titanium", c); mesh("post_foot", turned([(.015,0),(.015,.006),(.011,.010),(0,.010)], (0,y,PZ), (0,0,1), 28), "slate", c)
    mesh("tray", slab([(x*.021, LC+y*.052) for x, y in ((-1,-.85),(-.7,-1),(.7,-1),(1,-.85),(1,.85),(.7,1),(-.7,1),(-1,.85))], .024, (0,0,PZ+.013), "z"), "shell_low", c, 38, .003); mesh("tray_well", slab([(x*.015, LC+y*.045) for x, y in ((-1,-.85),(-.7,-1),(.7,-1),(1,-.85),(1,.85),(.7,1),(-.7,1),(-1,.85))], .003, (0,0,PZ+.0248), "z"), "graphite", c)
    under(c, (0, LC, ZA), k0)
    for s, n in ((-1,"l"),(1,"r")): arm(c, s, n, ZA, (0, LC, ZA))
    for s, n in ((-1,"blade_l"),(1,"blade_r")):
        P = A(s,1,1)*PIV; e = empty(n, r, P); k0 = set(bpy.data.objects); m = lambda p: p*A(s,1,1)
        mesh("shoulder", grid(ell(.043,.043,.043,P), 40, 24), "titanium", e)
        def plates(p): q = m(p); return cut(.003, cut(.003, blade(q), L.band(.16, False)(q)), L.band(.40, False)(q))
        field("blade_shell", plates, "shell", e); field("blade_frame", lambda p: np.maximum(blade(m(p))+.004, np.linalg.norm(m(p)-L.C[13], axis=1)-.16), "slate", e)
        y = C[1]; mesh("grip", tube([(s*BX, y, z) for z in np.linspace(tz-.070, tz+.070, 24)], .0145, 24), "ochre", e)
        for z, d in ((tz-.064,1),(tz+.064,-1)): mesh("foot", turned([(.0225,-.014),(.0225,.004),(.018,.009),(0,.010)], (s*BX,y,z), (0,0,d), 32), "titanium", e)
        for t in (.46,.54,.62): 
            c, nn = L.at(t, .42); nn = nn if nn[1] > 0 else -nn; hydrophone(e, m((c+nn*L.T[int(t*47)]*.95)[None])[0], A(s*nn[0],nn[1],nn[2]), .0115)
        under(e, P, k0)
    save(OUT, "atlas"); print("GRIP x %.3f y %.3f z %.3f" % (BX, C[1], tz))
def under(e, P, k0):
    """parts made in the body's place, now hanging on e, whose origin is P"""
    for o in set(bpy.data.objects)-k0:
        if o.parent == e and o.type == "MESH": o.location = Vector(o.location)-Vector(P)
def arm(c, s, n, z, C0):
    """One arm, drawn folded. Joints: swing and dip at the shoulder, fold at the elbow, a reach that slides out, nod and turn at the wrist, three fingers of two links."""
    X = lambda x: s*x; UPX, FX = .043, .078; S = (X(UPX), -.136, z); E = (X((UPX+FX)/2), .058, z); T = (X(FX), -.046, z); W = (X(FX), -.074, z)
    def at(name, parent, P, P0): return empty(name, parent, Vector(P)-Vector(P0))
    a = at("arm_"+n, c, S, C0); k0 = set(bpy.data.objects); m = "shell"
    mesh("sh_base", turned([(.0165,-.0165),(.0165,-.007),(.012,-.006),(0,-.006)], S, (0,0,1), 32), "slate", a); joint(a, S, (0,0,1), .0135, .026)
    mesh("upper", grid(ell(.0155, .080, .0155, (S[0],-.040,z), e=.72), 28, 36), m, a); P = [(S[0]-s*.0170,-.108,z+.004),(S[0]-s*.0170,-.030,z+.004)]; mesh("ram", tube(P, .0056, 16), "graphite", a); mesh("rod", tube([P[1],(S[0]-s*.0125,.036,z+.003)], .0030, 12), "titanium", a)
    for zz in (-.0105, .0105): mesh("yoke", tube([(S[0],.034,z+zz),(E[0],E[1],z+zz)], .0042, 12), "titanium", a)
    under(a, S, k0)
    f = at("fore_"+n, a, E, S); k0 = set(bpy.data.objects); joint(f, E, (0,0,1), .0115, .027)
    mesh("elbow", tube([E,(T[0],.044,z)], np.linspace(.0085,.0110,2), 20), "slate", f); mesh("sleeve", turned([(0,0),(.0120,0),(.0156,.005),(.0166,.030),(.0154,.084),(.0136,.090),(.0098,.090),(.0098,.060),(0,.060)], (T[0],.050,z), (0,-1,0), 36), m, f)
    mesh("cuff_light", turned([(.0154,.074),(.0164,.0755),(.0163,.079),(.0150,.080)], (T[0],.050,z), (0,-1,0), 36), "status", f); under(f, E, k0)
    t = at("tele_"+n, f, T, E); k0 = set(bpy.data.objects); mesh("tube_in", turned([(0,-.082),(.0088,-.082),(.0088,.018),(.0118,.020),(.0124,.026),(0,.026)], T, (0,-1,0), 32), "titanium", t); under(t, T, k0)
    w = at("wrist_"+n, t, W, T); k0 = set(bpy.data.objects); mesh("wrist_ball", grid(ell(.0126,.0126,.0126,W), 24, 14), "slate", w); mesh("palm", turned([(0,.004),(.0112,.004),(.0152,.010),(.0160,.018),(.0124,.0225),(.006,.0225),(.0052,.019),(0,.019)], W, (0,-1,0), 32), m, w); mesh("palm_light", grid(ell(.0045,.0022,.0045,(W[0],W[1]-.0195,z)), 16, 8), "lamp", w)
    under(w, W, k0)
    for k, ang in enumerate((0, 120, 240)):
        u = Vector((math.cos(math.radians(ang))*s, 0, math.sin(math.radians(ang)))); K = Vector(W)+Vector((0,-.018,0))+u*.0122; L1, L2 = .029, .025; d = Vector((0,-1,0)); K2 = K+d*L1
        g = at("finger_%s_%d" % (n, k), w, K, W); g["axis"] = list(d.cross(u)); k0 = set(bpy.data.objects); ax = d.cross(u); joint(g, K, ax, .0052, .013); mesh("link", tube([K, K+d*L1*.5+u*.0012, K2], [.0050,.0056,.0044], 14), "slate", g); under(g, K, k0)
        h = at("tip_%s_%d" % (n, k), g, K2, K); h["axis"] = list(ax); k0 = set(bpy.data.objects); joint(h, K2, ax, .0046, .011); mesh("link", tube([K2, K2+d*L2*.6, K2+d*L2-u*.0022], [.0044,.0047,.0030], 14), "slate", h); mesh("pad", grid(ell(.0040,.0098,.0026,(0,0,0)), 14, 8), "graphite", h)
        o = [o for o in set(bpy.data.objects)-k0 if o.name.startswith("pad")][0]; q = Vector((0,0,1)).rotation_difference(u); o.data.transform(q.to_matrix().to_4x4()); o.location = K2+d*L2*.62-u*.0034; under(h, K2, k0)
def box_(p, c, h, r): q = np.abs(p-A(*c))-A(*h)+r; return np.linalg.norm(np.maximum(q, 0), axis=1)+np.minimum(q.max(1), 0)-r
atlas()
