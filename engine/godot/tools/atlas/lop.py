"""Atlas, the Lop (picked by Gary 26 Dec 05:40Z). python3.13 lop.py OUT_DIR
One cast body; two hanging blades on shoulder joints; each blade has a window with an upright grip in it. Moving parts: blade_l, blade_r (origin = the joint), eye, props; for each side: arm, fore, tele, wrist, finger_0..2 with tip_0..2.
v3 (Gary 26 Dec 07:11Z: "Instead of something that looks like a lift. Something that tucks in neatly and folds out"): each arm lies in its own slot in his belly. The outside of the upper arm IS his skin,
as an aircraft's wheel leg carries its own door: closed, only a seam shows. It swings down from its rear pin, the forearm unfolds over it and the hand opens."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field import *
from mathutils import Matrix
OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True)
if os.environ.get("QUICK"): import field as F_; F_.VOX = .0040      # a rough body in half a minute, to try a mechanism
PIV = A(.098, -.043, .112)      # the joint sits inside the blade's root, so root and shoulder stay together in every pose
# v4 (Gary 26 Dec 10:19Z: "Model takes priority"): the same black shape, finished: pale plates over a dark frame that is really seen, a grey belly pan, blades with an inside, joints in sockets.
SP = lambda y: np.interp(y, [-.225, -.200, -.120, -.066], [.022, .026, .034, .038])      # half width of the dark spine down his back
DS = A(.024, -.004, .026)/np.linalg.norm(A(.024, -.004, .026))      # the way each shoulder looks
TH_ = .40
YP = .096      # the eyelids turn about a line through his cheeks, 14 mm behind the eye's front
def lune(p, r0, h, a, b, bead=0., x=.1035):
    """a piece of a ball round the eyelids' line: from a degrees to b degrees (0 = ahead, 90 = up), its edge at a a little thicker"""
    q = p-A(0,YP,0); r = np.linalg.norm(q, axis=1); u, v = math.radians(a), math.radians(b); s0 = q[:,2]*math.cos(u)-q[:,1]*math.sin(u); s1 = q[:,2]*math.cos(v)-q[:,1]*math.sin(v)
    if a < 0: s0, s1 = -s0, -s1
    h = h+bead*np.exp(-(s0/.0055)**2); return np.maximum(-U(.0035, -(np.abs(r-r0)-h), -np.maximum(-s0, s1)), np.abs(q[:,0])-x)
def pocket(p): return np.minimum(lune(p, .1062, .0048, 74, 162, x=.1095), lune(p, .1005, .0040, -68, -108, x=.1095))      # he keeps them in his brow and in his cheeks
def eyelids(r):
    """v6 (Gary 26 Dec 12:37Z, "push further"): eyelids that move. The upper one slides out from under his brow, the lower one lifts like a cheek that smiles"""
    B = (-.12,-.02,-.12), (.12,.215,.12)
    for n, m, f in (("lid_u", "lid", lambda p: lune(p, .1062, .0021, 62, 152, .0013)), ("lid_l", "lid_low", lambda p: lune(p, .1005, .0018, -62, -100, .0006))):
        e = empty(n, r, (0,YP,0)); k0 = set(bpy.data.objects); field(m, f, "shell" if n == "lid_u" else "shell_low", e, *B, vox=0 if os.environ.get("QUICK") else .0016, exact=4)
        for s in (-1, 1): mesh("lid_pin", turned([(0,-.0045),(.0052,-.0045),(.0060,-.0035),(.0060,.0090),(0,.0090)], (s*.1045,YP,0), (s,0,0), 24), "titanium", e, 50)
        under(e, (0,YP,0), k0)
    for s in (-1, 1):
        T = lambda p, n=36: turned(p, (s*.1318,YP,0), (s,0,0), n)
        mesh("hinge", T([(0,-.006),(.0112,-.006),(.0122,-.0045),(.0122,.0012),(.0110,.0026),(.0082,.0026),(.0076,.0014),(0,.0014)]), "titanium", r, 50); mesh("hinge_key", T([(.0060,.0010),(.0060,.0026),(.0050,.0032),(0,.0032)], 6), "graphite", r, 30)
def atlas():
    r = fresh("atlas_lop"); jy = -.195
    L = Blade([(.112,-.046,.128),(.165,-.068,.186),(.243,-.118,.186),(.288,-.165,.075),(.284,-.182,-.080),(.257,-.180,-.203)], [.029,.042,.064,.088,.078,.017], [.021,.010], ((.2,1,0),(.35,1,.1),(.75,.7,.5),(1,.25,.1),(1,.12,0),(1,.1,0)))
    tz = .070; C = L.C[int(np.abs(L.C[72:,2]-tz).argmin())+72]; BX = C[0]-.066      # the grip stands in a window at the blade's inner edge
    def window(q, g=0.): return box_(q, (BX+.0225, C[1], tz), (.0425+g, .06, .064+g), .022+g)
    def blade(q): return cut(.006, L(q), window(q))
    def hull(p):
        q = sym(p); d = U(.05, blob(p, (0,0,0), (.138,.134,.136)), blob(p, (0,-.095,-.006), (.114,.134,.108))); d = U(.095, d, box_(p, (0,-.052,-.080), (.114,.145,.080), .072))
        d = U(.040, d, seg(q, (.060,-.036,.074), PIV-DS*.036, .054, .0450)); d = haunch(d, q, -.030, jy); h = (q-PIV)@DS; d = cut(.005, d, np.maximum(np.linalg.norm(q-PIV-h[:,None]*DS, axis=1)-.0492, -.0195-h))      # a machined seat for each shoulder's collar
        d = U(.018, d, seg(q, (.117,.046,0), (.1225,YP,0), .018, .0118))      # the cheek that carries his eyelids' hinge
        d = cut(.004, d, np.maximum(pocket(p), YP-.115-p[:,1])); return bore(cut(.004, d, eyecut(p, .120, .078)), q, jy)
    def slot(p, g=0.):
        """the two slots, in the arms' own frame; g = wider all round"""
        q = own(p); u, y, w = q[:,0], q[:,1], q[:,2]; top = np.interp(y, [-.155, SY-.004, SY+.030, .040, .070], [.030, .034, TOP, TOP, .044])
        return np.maximum(box_(np.c_[u, y, w*0], (0, (Y0+Y1)/2, 0), (HW+g, (Y1-Y0)/2+g, .06), HW*.8), w-top-g)
    lid = lambda p: box_(p, (0,-.050,-.16), (.0225,.050,.05), .014)      # the sample drawer between them
    hatch = lambda p, w: np.maximum(np.abs(lid(p))-w, p[:,2]+.10)
    pan = lambda p: np.maximum(box_(np.c_[p[:,0], p[:,1], p[:,2]*0], (0,-.043,0), (.1035,.1235,.06), .040), p[:,2]+.070)      # the belly pan: arms and drawer sit in it
    spine = lambda p: np.maximum(np.maximum(np.abs(p[:,0])-SP(p[:,1]), p[:,1]+.0555), -p[:,2]-.026+9.*p[:,0]**2)      # the dark back of the frame, from his shoulders to his tail light
    q_ = lambda p: sym(p)-A(.140, 0, -.062)
    def gills(p):      # the jets drink here: four slits round each haunch, on the outside
        q = q_(p); a = np.arctan2(q[:,2], q[:,0]); y = p[:,1]+.116; k = np.clip(np.round(y/.0125), -1.5+.5, 1.5-.5); d = np.full(len(p), 9.)
        for c in (-.0190, -.0063, .0063, .0190): d = np.minimum(d, np.hypot(np.maximum(np.abs(a-.12)-.52, 0)*.07, y-c)-.0026)
        return d
    skin = lambda p: cut(.0025, hull(p), np.minimum(slot(p), np.maximum(slot(p, .0035), hull(p)+.006)))      # behind the edge the slot is wider: room for its dark lining
    BODY = lambda p: cut(.0025, skin(p), gills(p))      # open to the dark duct behind
    def chin(p): return np.maximum(p[:,2]+.066-2.35*p[:,0]**2, -.0488-p[:,1])      # his lower front: its upper line rises to both sides, as a mouth does that is pleased
    G = .0022; belt = ring(-.052, w=.0032)      # half a gap between plates
    def upper_(p):
        h = skin(p); h = cut(.0060, h, pan(p)-G); h = cut(.0060, h, spine(p)-G); h = cut(.0060, h, chin(p)-G); h = cut(.0050, h, np.maximum(belt(p), -spine(p)-.02)); return cut(.0022, h, np.maximum(gills(p), hull(p)+0-.02))
    field("shell", upper_, "shell", r, vox=0 if os.environ.get("QUICK") else .0017, exact=4)      # finer: her camera comes within half a metre
    field("chin", lambda p: cut(.0060, -U(.006, -skin(p), -(chin(p)+G)), pan(p)-G), "shell_low", r, (-.24,-.07,-.18), (.24,.13,.06), vox=0 if os.environ.get("QUICK") else .0017, exact=4)
    field("belly", lambda p: cut(.0025, np.maximum(-U(.004, -skin(p), -(pan(p)+G)), -.05*0-9.), hatch(p, .0011)), "shell_low", r, (-.13,-.19,-.19), (.13,.11,-.04))
    field("frame", lambda p: cut(.002, skin(p)+.0052, gills(p)+.0010), "slate", r)
    # the spine: its floor is the frame; a raised rib carries the unit's number and ends in the tail light
    field("lining", lambda p: np.maximum(np.maximum(slot(p, .0045), -slot(p)), hull(p)+.0065), "graphite", r); mesh("pull", tube([(-.0125,-.088,-.1612),(.0125,-.088,-.1612)], .0042, 14), "ochre", r)
    face(r, .110, .074, lx=.088, lz=-.076); jets(r, jy); tail(r, -.222, .012); eyelids(r)
    for s, n in ((-1,"l"),(1,"r")): arm(r, s, n, hull)
    for s, n in ((-1,"blade_l"),(1,"blade_r")):
        P = A(s,1,1)*PIV; e = empty(n, r, P); k0 = set(bpy.data.objects); m = lambda p: p*A(s,1,1); d = DS*A(s,1,1)
        # the socket stays with the body, the ball and its cuff turn with the blade
        mesh("collar", turned([(.0370,-.0235),(.0398,-.0150),(.0412,-.0138),(.0440,-.0146),(.0466,-.0178),(.0474,-.0260),(.0450,-.0300)], P, d, 56), "titanium", r, 50)
        for k in range(6): a = 2*math.pi*(k+.5)/6; u = Vector(d).to_track_quat("Y","Z"); v = u @ Vector((math.cos(a)*.0440, -.0150, math.sin(a)*.0440))+Vector(P); mesh("bolt", turned([(.0024,-.002),(.0024,.0006),(.0018,.0012),(0,.0012)], v, d, 10), "slate", r)
        ball(e, P, (L.C[int(.115*143)]-PIV)*A(s,1,1)); mesh("wiper", turned([(.0400+.0017*math.cos(t), -.0128+.0017*math.sin(t)) for t in np.linspace(0, 2*math.pi, 11)], P, d, 56), "graphite", r)
        V_, F_ = sect_ring(L, .1290, .1500, .0030); mesh("clamp", ([tuple(A(*v)*A(s,1,1)) for v in V_], F_), "titanium", e, 40)
        for q_s in (-1, 1): c1, n1 = L.at(.1395, 0, 0); w1 = L.w[int(.1395*143)]; c1 = c1+w1*q_s*(L.W[int(.1395*143)]+.0022); mesh("bolt", turned([(.0042,-.003),(.0042,.0012),(.0034,.0022),(.0020,.0022),(.0018,.0012),(0,.0012)], c1*A(s,1,1), w1*q_s*A(s,1,1), 14), "slate", e)
        c0, c1 = L.C[int(.115*143)], L.D[int(.115*143)]; hw = float(L.W[int(.115*143)]); R0 = max(hw, float(L.T[int(.115*143)]))
        cw = lambda p: L.own(m(p))
        soft = lambda x: x*x*(3-2*x)
        # the second joint (Gary 26 Dec 12:43Z: "We are also using the wings as means to emote"): beyond the seam the wing bends about its own width, as a hare's ear does
        iH = int(TH_*143); H, wH, dH, WH = L.C[iH], L.w[iH], L.D[iH], float(L.W[iH]); kr = lambda a: .0192*np.sqrt(np.clip(1-(a/(WH+.0105))**2, .10, 1))
        def knuckle(q, g=0.): v = q-H; a = v@wH; return np.maximum(np.linalg.norm(v-a[:,None]*wH, axis=1)-kr(a)-g, np.abs(a)-WH-.012)
        side = lambda q, u: u*np.where(np.linalg.norm(q-H, axis=1) < .075, (q-H)@dH, (L.own(q)[3]-TH_)*.62)      # u = 1: before the joint is inside, -1: beyond it
        hw_ = A(s,1,1)*H; ear = empty("ear_l" if s < 0 else "ear_r", e, hw_-P); ax = wH*(1 if np.cross(wH, L.C[-1]-H)[0] > 0 else -1); ear["axis"] = [float(ax[0]), float(s*ax[1]), float(s*ax[2])]      # turning by + swings its tip outward on both sides
        def inlay(a, t, W, w): k = soft(np.clip((t-.44)/.13, 0, 1))*soft(np.clip((.925-t)/.22, 0, 1)); return np.maximum(np.maximum(np.abs(a-W*.17)-W*(.02+.38*k), np.maximum(.455-t, t-.900)*.62), .0045-w)
        def plates(p):      # two pale shells, front and back, on a dark core: the core is seen as a line round the edge, in the window's frame and as a long inlay on each face
            q = m(p); a, b, c, t, W, T = L.own(q); w = window(q); d = cut(.0025, L(q), w-.0062)
            rim = np.abs(b)-.0026; d = cut(.0045, d, np.maximum(rim, .20-t))                                            # the edge line
            for lo, hi in ((.100,.128),): d = cut(.0045, d, np.maximum(lo-t, t-hi)*.62)                                  # the cuff at his shoulder
            d = cut(.0045, d, knuckle(q, .0012)); d = cut(.0045, d, (.940-t)*.62)                                 # the wing's second joint, and the soft tip
            d = cut(.0050, d, inlay(a, t, W, w))
            return cut(.0030, d, np.linalg.norm(q-PIV, axis=1)-.0412)      # nothing of the blade inside the ball: it would come out below when he lifts it
        LO, HI = ((-.40,-.29,-.25),(-.07,.03,.23)) if s < 0 else ((.07,-.29,-.25),(.40,.03,.23)); vb = 0 if os.environ.get("QUICK") else .0018
        kf = lambda p: cut(.003, cut(.003, np.maximum(np.maximum(L(m(p), -.0030), .10-L.own(m(p))[3]), .0396-np.linalg.norm(m(p)-PIV, axis=1)), window(m(p))), knuckle(m(p), .0014))
        field("neck_shell", lambda p: np.maximum(plates(p), side(m(p), 1)), "shell", e, LO, HI, vb, 5); field("neck_frame", lambda p: np.maximum(kf(p), side(m(p), 1)), "slate", e, LO, HI, vb)
        for lo, hi, nm, mm, par in ((-WH-.0005, -WH*.36, "knuckle_a", "titanium", e), (-WH*.35, WH*.35, "knuckle_b", "graphite", ear), (WH*.36, WH+.0005, "knuckle_a", "titanium", e)):
            h_ = np.linspace(lo, hi, 16); pr = [(0,lo),(float(kr(lo))-.0022,lo),(float(kr(lo))-.0006,lo+.0007)]+[(float(kr(x)), float(x)) for x in h_[1:-1]]+[(float(kr(hi))-.0006,hi-.0007),(float(kr(hi))-.0022,hi),(0,hi)]; o_ = mesh(nm, turned(pr, H, wH, 36), mm, par, 50)
            if s < 0: o_.data.transform(Matrix.Diagonal((-1,1,1,1))); o_.data.flip_normals()
            if par is ear: o_.location = -Vector(hw_)
        under(e, P, k0); inner = e; e = ear; k0 = set(bpy.data.objects)      # from here on: the part beyond the joint
        field("blade_shell", lambda p: np.maximum(plates(p), side(m(p), -1)), "shell", e, LO, HI, vb, 5)
        field("blade_frame", lambda p: np.maximum(kf(p), side(m(p), -1)), "slate", e, LO, HI, vb)
        field("blade_tip", lambda p: np.maximum(L(m(p), -.0004), (.9455-L.own(m(p))[3])*.62), "slate", e, LO, HI, vb, 5)
        y = C[1]; prof = [(0,-.066),(.0145,-.066),(.0145,-.0590)]
        for z in (-.0560,-.0520,-.0480): prof += [(.0145,z-.0012),(.0136,z),(.0145,z+.0012)]
        prof += [(.0148,-.030),(.0150,0),(.0148,.030)]
        for z in (.0480,.0520,.0560): prof += [(.0145,z-.0012),(.0136,z),(.0145,z+.0012)]
        prof += [(.0145,.0590),(.0145,.066),(0,.066)]; mesh("grip", turned(prof, (s*BX,y,tz), (0,0,1), 32), "ochre", e, 50)
        for z, g in ((tz-.0655,1),(tz+.0655,-1)): mesh("foot", turned([(.0225,-.010),(.0225,.0035),(.0205,.0060),(.0170,.0066),(.0165,.0048),(0,.0048)], (s*BX,y,z), (0,0,g), 36), "titanium", e, 50)
        thumb(e, (s*(BX-.0168), y-.0060, tz+.0655), (-s*.86,-.50,.10))      # on the upper foot, where the thumb of a holding hand lies
        for t in (.535,.612,.690):
            c, nn = L.at(t, .33); nn = nn if nn[1] > 0 else -nn; hydrophone(e, m((c+nn*(L.T[int(t*143)]-.0036))[None])[0], A(s*nn[0],nn[1],nn[2]), .0125)
        number(e, L, s, "01", .735)
        under(e, hw_, k0)
    save(OUT, "atlas"); print("GRIP x %.3f y %.3f z %.3f" % (BX, C[1], tz))
def number(e, L, s, text, t0, h=.034, inset=.0030):
    """the unit's number on the back of a blade, lying on its dark inlay: painted, so only a hair thick"""
    c = bpy.data.curves.new("num", "FONT"); c.body = text; c.align_x = "CENTER"; c.align_y = "CENTER"; c.size = h*1.4; c.space_character = 1.12; c.offset = .0011; c.resolution_u = 4; o = bpy.data.objects.new("num", c); bpy.context.collection.objects.link(o); bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(o); bpy.data.objects.remove(o); b = bmesh.new(); b.from_mesh(me); bmesh.ops.triangulate(b, faces=b.faces); bmesh.ops.subdivide_edges(b, edges=[x for x in b.edges if x.calc_length() > .010], cuts=2, use_grid_fill=True); V = np.array([v.co for v in b.verts]); F = [[v.index for v in f.verts] for f in b.faces]; b.free()
    n = np.arange(L.N); ln = np.linalg.norm(L.C[1]-L.C[0])*L.N; I = np.clip(t0*(L.N-1)-V[:,1]*(L.N-1)/np.linalg.norm(np.diff(L.C, axis=0), axis=1).sum(), 0, L.N-1); g = lambda X: np.stack([np.interp(I, n, X[:,j]) for j in range(3)], 1)
    W, T = np.interp(I, n, L.W)-inset, np.interp(I, n, L.T)-inset; a = s*V[:,0]+W*.17; N = g(L.n); q = -np.sign(N[:,1])[:,None]; P = (g(L.C)+g(L.w)*a[:,None]+N*q*(T*np.sqrt(1-(a/W)**2)+.0005)[:,None])*A(s,1,1)
    mesh("num", (P, F), "shell", e, 180)
def under(e, P, k0):
    """parts made in the body's place, now hanging on e, whose origin is P"""
    for o in set(bpy.data.objects)-k0:
        if o.parent == e and o.type == "MESH": o.location = Vector(o.location)-Vector(P)
# ---- the arms. Each has its own frame: u outward along the skin, y ahead, w into the body; its origin lies on the skin of his lower edge, leaning out by TILT ----
O_ = A(.070, 0, -.157); TILT = math.radians(22); HW = .0212; SY, SW = -.138, .0165; EY, EW = .052, .0235; FW = .0372; TOP = .0565; Y0, Y1 = SY-.0165, EY+.0165
def own(p): q = sym(p)-O_; c, n = math.cos(TILT), math.sin(TILT); return np.stack([q[:,0]*c+q[:,2]*n, q[:,1], -q[:,0]*n+q[:,2]*c], 1)
def world(q, s): c, n = math.cos(TILT), math.sin(TILT); return np.stack([s*(O_[0]+q[:,0]*c-q[:,2]*n), q[:,1], O_[2]+q[:,0]*n+q[:,2]*c], 1)      # u counted outward on both sides
def arm(r, s, n, hull):
    """One arm, drawn folded. Joints: swing (rear pin), fold and yaw at the elbow, a reach that slides out, nod and turn at the wrist, three fingers of two links."""
    S, E, T, W = (0,SY,SW), (0,EY,EW), (0,EY-.070,FW), (0,EY-.090,FW); m = "shell_low"
    def at(name, parent, P, P0): return empty(name, parent, Vector(P)-Vector(P0))
    a = empty("arm_"+n, r, world(A(*S)[None], s)[0], (0, -s*TILT, 0)); k0 = set(bpy.data.objects)
    def beam(q):      # his own skin outside, a trough for the forearm inside, round ends about both pins
        u, y, w = q[:,0], q[:,1], q[:,2]; e = .0145
        d = box_(np.c_[u, y, w*0], (0, (SY+EY)/2, 0), (HW-.0021, (EY-SY)/2+.0140, .06), HW*.8); d = np.maximum(d, w-np.interp(y, [SY-.02, SY+.012, SY+.040, EY-.030, EY-.012, EY+.02], [.029, .029, .0215, .0215, .033, .033]))
        d = cut(.003, d, np.hypot(u, w-FW-.0005)-.0185-.02*(y < SY-.05)); h = hull(world(np.c_[u, y, w], 1)); d = cut(.002, d, np.maximum(box_(q, (0, EY+.004, .034), (.0082, .026, .0265), .002), h+.0050)); d = cut(.0015, d, box_(q, (0, (SY+.018+EY)/2, .034), (.0072, (EY-SY-.018)/2, .0272), .002)); return np.maximum(d, h+.0002)      # a channel for the push rod; the elbow's fork is open inside and closed by his skin outside
    field("upper", lambda q: beam(q*A(s,1,1)), m, a, (-.03, SY-.03, -.012), (.03, EY+.03, .045))
    joint(a, S, (1,0,0), .0085, .0375); joint(a, E, (1,0,0), .0080, .0365); 
    for q_s in (-1, 1): mesh("pin_dot", turned([(0,-.001),(.0040,-.001),(.0040,.0006),(.0032,.0012),(0,.0012)], (q_s*.0183,EY,EW), (q_s,0,0), 20), "ochre", a)
    under(a, S, k0)
    # a push rod that really works: its eye sits on the forearm's knuckle, off the pin, and slides in the ram as the elbow turns
    RA, RB = (0,SY+.028,.0180), (0,EY,EW-.0125); v_ = Vector(RB)-Vector(RA); x_ = at("ram_"+n, a, RA, S); k0 = set(bpy.data.objects); mesh("ram", turned([(0,-.004),(.0040,-.004),(.0052,-.002),(.0052,.066),(.0060,.067),(.0060,.074),(.0036,.076),(0,.076)], RA, v_, 18), "graphite", x_, 50); mesh("ram_ring", turned([(.0054,.010),(.0060,.011),(.0060,.015),(.0054,.016)], RA, v_, 18), "ochre", x_); under(x_, RA, k0)
    x_ = at("rod_"+n, a, RB, S); k0 = set(bpy.data.objects); mesh("rod", turned([(0,-.105),(.0027,-.105),(.0027,-.004),(0,-.004)], RB, v_, 14), "titanium", x_); mesh("rod_eye", turned([(0,-.0042),(.0042,-.0042),(.0046,-.0034),(.0046,.0034),(.0042,.0042),(0,.0042)], RB, (1,0,0), 20), "titanium", x_, 50); under(x_, RB, k0)
    f = at("fore_"+n, a, E, S); k0 = set(bpy.data.objects); mesh("knuckle", turned([(0,-.0068),(.0098,-.0068),(.0108,-.0055),(.0108,.0055),(.0098,.0068),(0,.0068)], E, (1,0,0), 32), "slate", f)
    for q_s in (-1, 1): mesh("lug", turned([(0,-.0009),(.0050,-.0009),(.0050,.0009),(0,.0009)], (q_s*.0056,EY,EW-.0118), (1,0,0), 18), "slate", f)
    mesh("elbow", tube([E,(0,EY-.010,EW+.007),(0,EY-.017,FW)], [.0066,.0072,.0085], 18), "slate", f)
    P = (0, EY-.012, FW); mesh("sleeve", turned([(0,0),(.0105,0),(.0142,.004),(.0160,.0150),(.0160,.0188),(.0150,.0194),(.0150,.0212),(.0162,.0220),(.0160,.0300),(.0146,.0306),(.0146,.0384),(.0157,.0390),(.0152,.050),(.0134,.0600),(.0098,.0600),(.0098,.040),(0,.040)], P, (0,-1,0), 36), m, f)
    mesh("sleeve_band", turned([(.0144,.0308),(.0154,.0316),(.0154,.0374),(.0144,.0382)], P, (0,-1,0), 36), "graphite", f)
    mesh("cuff_light", turned([(.0151,.046),(.0161,.0475),(.0159,.0505),(.0146,.0515)], P, (0,-1,0), 36), "status", f); under(f, E, k0)
    t = at("tele_"+n, f, T, E); k0 = set(bpy.data.objects); mesh("tube_in", turned([(0,-.050),(.0088,-.050),(.0088,.004),(.0112,.006),(.0118,.011),(0,.011)], T, (0,-1,0), 32), "titanium", t); mesh("gaiter", turned([(.0098,.0095),(.0127,.0106),(.0108,.0118),(.0126,.0130),(.0107,.0142),(.0119,.0153),(.0095,.0160)], T, (0,-1,0), 32), "graphite", t, 80); under(t, T, k0)
    w = at("wrist_"+n, t, W, T); k0 = set(bpy.data.objects); mesh("wrist_ball", grid(ell(.0122,.0122,.0122,W), 24, 14), "slate", w); mesh("palm", turned([(0,.004),(.0112,.004),(.0150,.010),(.0156,.018),(.0124,.0225),(.006,.0225),(.0052,.019),(0,.019)], W, (0,-1,0), 32), m, w); mesh("palm_light", grid(ell(.0045,.0022,.0045,(0,W[1]-.0195,FW)), 16, 8), "lamp", w); under(w, W, k0)
    for k, ang in enumerate((90, 210, 330)):
        u = Vector((math.cos(math.radians(ang))*s, 0, math.sin(math.radians(ang)))); K = Vector(W)+Vector((0,-.018,0))+u*.0112; L1, L2 = .029, .025; d = Vector((0,-1,0)); K2 = K+d*L1
        g = at("finger_%s_%d" % (n, k), w, K, W); g["axis"] = list(d.cross(u)); k0 = set(bpy.data.objects); ax = d.cross(u); joint(g, K, ax, .0050, .0125); mesh("link", tube([K, K+d*L1*.5+u*.0010, K2], [.0048,.0054,.0043], 14), "slate", g); guard(g, K+d*L1*.52+u*.0040, u, .0047, .0098); under(g, K, k0)
        h = at("tip_%s_%d" % (n, k), g, K2, K); h["axis"] = list(ax); k0 = set(bpy.data.objects); joint(h, K2, ax, .0045, .0105); mesh("link", tube([K2, K2+d*L2*.6, K2+d*L2-u*.0022], [.0043,.0046,.0030], 14), "slate", h); guard(h, K2+d*L2*.40+u*.0030, u, .0042, .0072); mesh("pad", grid(ell(.0040,.0098,.0026,(0,0,0)), 14, 8), "graphite", h)
        o = [o for o in set(bpy.data.objects)-k0 if o.name.startswith("pad")][0]; q = Vector((0,0,1)).rotation_difference(u); o.data.transform(q.to_matrix().to_4x4()); o.location = K2+d*L2*.62-u*.0034; under(h, K2, k0)
def guard(parent, at, u, w, l):
    """a pale plate over the back of a finger"""
    o = mesh("fguard", grid(ell(w, l, .0024, (0,0,0), e=.8), 16, 8), "shell_low", parent); q = Vector((0,0,1)).rotation_difference(u); o.data.transform(q.to_matrix().to_4x4()); o.location = at
def box_(p, c, h, r): q = np.abs(p-A(*c))-A(*h)+r; return np.linalg.norm(np.maximum(q, 0), axis=1)+np.minimum(q.max(1), 0)-r
atlas()
