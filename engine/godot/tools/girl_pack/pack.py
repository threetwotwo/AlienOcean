"""The girl's backpack (27 Dec 2026, Gary: "Backpack could use some upgrade too. Match the quality of atlas and ship, while adding subtle physics and diegetic feel"). python3.13 pack.py OUT_DIR  -> pack.blend
It makes her air and pushes her along (Gary, 22 Dec). Its form is a sand dollar's: a round pale shell with five petals. A real sand dollar breathes through its petals, and so does this one:
they are shutters over the intake and turn open as she breathes in and as the two jets work. Between shell and frame lies a soft lung that fills and empties with her.
Same way of building as Atlas (../atlas/field.py, parts.py): a pale shell over a dark frame, both one field, real gaps. Size 240 x 250 mm, 95 off her back and low on it: a bigger one hid her head from the player (audit of 25 Dec).
Own frame: x to her left, y out from her back, z up along the pack; y = 0 where it rests on the jacket. place.py puts it on her.
Moving parts: shell (out and in with her breath), petal_0..4 (turn about their own length), lung (stretches), prop_l, prop_r, ring (her light), loop (the soft handle by which a grown-up lifts her)."""
import sys, os; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "atlas"))
from field import *
import mission_kit as K, math
OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True); QUICK = bool(os.environ.get("QUICK"))
K.SRGB.update(pearl=(.875,.785,.635), petal=(.500,.042,.062), petal_in=(.36,.05,.07), teal=(.070,.205,.235), teal_deep=(.045,.125,.150), lung=(.90,.56,.10), pad=(.085,.255,.300), web=(.075,.255,.310)); K.KIND.update({k: (.4,0,.1) for k in ("pearl","petal","petal_in","teal","teal_deep","lung","pad","web")}); K.ROUGH.update(pearl=.42, petal=.60, petal_in=.6, teal=.50, teal_deep=.62, lung=.78, pad=.85, web=.80)
R0, LOBE = .1130, .016                      # the round, and how far its five sides swell
Y_SH, H_AP, DROP = .0375, .0765, .0250      # where the shell begins, its highest point, how much lower it is at the edge
P0, P1 = .0325, .0935; PW = .0172           # a petal: from, to (m from the middle), half its width
ANG = [math.radians(90+72*k) for k in range(5)]
rho = lambda p: np.hypot(p[:,0], p[:,2])
def rim(p, g=0.): a = np.arctan2(p[:,2], p[:,0]); return rho(p)-(R0*(1+LOBE*np.cos(5*(a-ANG[0])))+g)      # the outline: five soft lobes, one at the end of each petal
top = lambda r: H_AP-DROP*(np.minimum(r, .13)/R0)**2.2
sm = lambda k, a, b: -U(k, -a, -b)          # both, with a round edge
def body(p, g=0.): return sm(.020, rim(p, g), sm(.004, (p[:,1]-top(rho(p))-g)*.90, Y_SH-g-p[:,1]))
def hw(t): return PW*np.clip(np.sin(np.pi*np.clip(t, 0, 1)**1.12), 0, 1)**.62      # broad beyond its middle, pointed at both ends, as on the animal
def own_petal(p, k): c, s = math.cos(ANG[k]), math.sin(ANG[k]); return p[:,0]*c+p[:,2]*s, -p[:,0]*s+p[:,2]*c      # (along the petal, across it)
def leaf(p, k, g=0.): u, w = own_petal(p, k); t = (u-P0)/(P1-P0); return np.maximum((np.abs(w)-hw(t)-g)*.86, np.maximum(P0-u, u-P1)*.55-g*.6)
def leaves(p, g=0.): return np.min([leaf(p, k, g) for k in range(5)], axis=0)
SKIN = .0050
def shell(p):
    d = body(p); f = rho(p)
    d = cut(.0030, d, leaves(p, .0026)); d = cut(.0030, d, np.maximum(f-.0288, .02-p[:,1]))      # sockets for the petals and for the light, right through
    lip = np.exp(-(leaves(p, .0026)/.0030)**2); d = d-.0016*lip*(p[:,1] > top(f)-.004)            # a fine raised edge round each socket
    d = np.maximum(d, -(body(p, -SKIN)))                                                           # it is a cover, 5 mm thick
    d = cut(.0016, d, np.maximum(np.abs(rim(p, -.0135))-.0013, top(f)-.0022-p[:,1]))              # the seam between cover and outer ring
    for a in ANG:                                                                                   # seats for five screws, between the petals
        b = a+math.radians(36); c = A(math.cos(b)*.0880, 0, math.sin(b)*.0880); q = p-c; d = cut(.0010, d, np.maximum(np.hypot(q[:,0], q[:,2])-.0058, top(f)-.0026-p[:,1]))
    return d
JX, JZ, JY, JR = .0670, -.0970, .0290, .0240      # the two jets: small, dark, tucked under (audit of 25 Dec: two white ones read as goggle eyes)
AIM_ = lambda s: A(-s*.12, -.16, 1.)/np.linalg.norm(A(-s*.12, -.16, 1.))      # they push her head first; the water leaves away from her legs
def frame(p):
    q = sym(p); d = sm(.009, rim(p, .0050), sm(.005, .0110-p[:,1], p[:,1]-.0300)); d = cut(.004, d, sm(.004, rho(p)-.0880, .0165-p[:,1]))      # a dark tray with a rounded bumper all round
    u = AIM_(1); c = A(JX, JY, JZ); a, b = c-u*.0235, c+u*.030; d = U(.036, d, seg(q, a, b, .0352, .0310))      # it swells round the jets
    h = (q-c)@u; r = np.linalg.norm(q-c-h[:,None]*u, axis=1); d = sm(.0030, d, -(h+.0245)); d = cut(.0030, d, np.maximum(r-.0306, h-.0190))      # an open mouth with a rounded lip, room for the jet
    d = cut(.0016, d, np.maximum(np.abs(rim(p, .0050))-.0016, np.abs(p[:,1]-.0190)-.0013))      # a fine line round the bumper, where its two halves meet
    d = U(.026, d, slab(q, TAB_A, TAB_B, (1,0,0), .0165, .0056)); return U(.022, d, slab(q, WING_A, WING_B, (0,0,1), .0145, .0052))      # what the shoulder straps and the belt are buckled to: it reaches down to them, for they lie on her back and the frame stands off it
TAB_A, TAB_B = (.0650,.0130,.0860), (.0735,-.0300,.1040); WING_A, WING_B = (.0940,.0110,.0520), (.1120,-.0330,.0575)      # measured on her: her straps lie at x .0735 and the belt at z .058
def slab(p, a, b, side, w, t):      # a flat bar from a to b, w half its width along side, t half its thickness
    a, b, e = A(*a), A(*b), A(*side); L = np.linalg.norm(b-a); u = (b-a)/L; e = e-u*(e@u); e /= np.linalg.norm(e); n = np.cross(u, e); d = p-(a+b)/2; return box_(np.c_[d@u, d@e, d@n], (0,0,0), (L/2+.004, w, t), .0030)
def buckle(p, c, along, out, w):      # a ladder buckle: a flat ring with a bar across its middle; the strap comes up through it, over the bar and down again
    u, n = A(*along), A(*out); u /= np.linalg.norm(u); n = n-u*(n@u); n /= np.linalg.norm(n); e = np.cross(u, n); d = p-A(*c); x, y, z = d@e, d@u, d@n; q = np.c_[np.abs(x), np.abs(y), z]; f = box_(q, (0,0,0), (w, .0125, .0026), .0024); hole = box_(q, (0,.0060,0), (w-.0045, .0032, .02), .0012); return cut(.0010, f, hole)
def threaded(p, c, along, out, w):      # the piece of strap that lies over that bar
    u, n = A(*along), A(*out); u /= np.linalg.norm(u); n = n-u*(n@u); n /= np.linalg.norm(n); e = np.cross(u, n); d = p-A(*c); x, y, z = d@e, d@u, d@n; arch = .0036*np.clip(1-(y/.0088)**2, -2, 1); return np.maximum(box_(np.c_[x, y, z*0], (0,0,0), (w-.0055, .0088, 1), .0010), (np.abs(z-arch)-.0011)*.75)
BUCKLES = [((s*.0735,-.0305,.1120), (s*.02,-.10,1), (0,1,.10), .0190) for s in (-1, 1)]+[((s*.1150,-.0335,.0585), (s*.93,-.37,0), (s*.37,.93,0), .0195) for s in (-1, 1)]
def well(p):      # the dark bowl behind the petals
    f = rho(p); y = .0225+.010*(f/.088)**3; return np.maximum(np.maximum(np.abs(p[:,1]-y)-.0018, f-.0915), -np.maximum(f-.0, -9))
def pad(p):      # a soft cushion that carries it on her back: quilted rolls each side, seen from the side between frame and jacket, a channel for air between
    q = sym(p); z = p[:,2]; w = .0060*np.abs(np.sin((z+.008)/.060*math.pi))**.55; d = np.maximum(rim(p, -.0040), .0075-q[:,0]); return sm(.0065, d, np.abs(p[:,1]+.0030)-(.0078+w))
def petals(r):
    for k in range(5):
        a = ANG[k]; c, s = math.cos(a), math.sin(a); um = (P0+P1)/2; y0 = float(top(np.array([P0+.004]))[0])-.0046; y1 = float(top(np.array([P1-.004]))[0])-.0046; ax = Vector((c*(P1-P0), y1-y0, s*(P1-P0))).normalized(); at = Vector((c*um, (y0+y1)/2, s*um))
        e = empty("petal_%d" % k, r, at); e["axis"] = list(ax); k0 = set(bpy.data.objects)
        def f(p):      # a shutter: a slim leaf, full in the middle, thin at its edge, with the fine double groove the animal has
            u, w = own_petal(p, k); t = (u-P0)/(P1-P0); h = np.maximum(hw(t), 1e-4); x = np.clip(np.abs(w)/h, 0, 1); mid = (p-A(*at))@A(*ax); yb = at[1]+(u-um)*(y1-y0)/(P1-P0); th = .0009+.0031*np.sqrt(np.clip(1-x*x, 0, 1)); g = .0009*np.exp(-((x-.42)/.10)**2)*soft_(t, .06, .16)*soft_(1-t, .06, .16)
            return sm(.0012, leaf(p, k, -.0002), np.abs(p[:,1]-yb-.0006)-(th-g))
        lo = A(at[0], at[1], at[2])-.046; hi = A(at[0], at[1], at[2])+.046; field("petal", f, "petal", e, lo, hi, .0016 if QUICK else .0008, 4)
        for uu, ln in ((P0-.0002, -1), (P1+.0002, 1)):      # the pin it turns on, at both ends
            o_ = Vector((c*uu, y0 if ln < 0 else y1, s*uu)); mesh("pin", turned([(0,-.0060),(.0016,-.0060),(.0016,.0040),(.0011,.0046),(0,.0046)], o_, ax*ln, 14), "titanium", e, 50)
        under(e, at, k0)
def box_(p, c, h, r): q = np.abs(p-A(*c))-A(*h)+r; return np.linalg.norm(np.maximum(q, 0), axis=1)+np.minimum(q.max(1), 0)-r
soft_ = lambda t, a, b: (lambda q: q*q*(3-2*q))(np.clip((t-a)/(b-a), 0, 1))
def light(r):
    """her light: a ring under thick glass, wide enough to be read from the player's place three metres behind her. It fills as she breathes in and empties as she breathes out"""
    y = H_AP-.0040; T = lambda p, n=64: turned(p, (0,y,0), (0,1,0), n)
    mesh("bezel", T([(.0200,-.010),(.0272,-.010),(.0277,.0010),(.0271,.0032),(.0255,.0042),(.0236,.0040),(.0226,.0026),(.0222,-.0010)]), "titanium", r, 50)
    mesh("cup", T([(.0224,-.0012),(.0206,-.0050),(.0078,-.0054),(.0066,-.0040),(0,-.0040)]), "graphite", r, 40)
    e = empty("ring", r, (0,y,0)); k0 = set(bpy.data.objects); mesh("glow", T([(.0142+.0062*math.cos(t), -.0036+.0026*math.sin(t)) for t in np.linspace(0, 2*math.pi, 15)], 80), "status", e); under(e, (0,y,0), k0)
    mesh("cap", T([(.0064,-.0050),(.0066,-.0008),(.0058,.0004),(.0030,.0010),(0,.0011)], 40), "pearl", r, 50)      # pale: a dark or red one made an eye of it
def fan(r):
    """what the petals open over: a quiet fan that draws the water in"""
    e = empty("fan", r, (0,.0300,0)); k0 = set(bpy.data.objects); N = 9
    for k in range(N):
        a0 = 2*math.pi*k/N; V = []
        for j in range(9):
            r_ = .020+.0640*j/8; ch = .62*(.45+.55*math.sin(math.pi*min(.2+.62*j/8, 1))); tw = math.radians(38-14*j/8)
            for i in range(5): s_ = (i/4-.5)*ch+.30*(j/8)**2; a = a0+s_*math.cos(tw)*.9; V.append((r_*math.cos(a), .0300+s_*math.sin(tw)*.016, r_*math.sin(a)))
        mesh("fanblade", (V, [(j*5+i, j*5+i+1, j*5+i+6, j*5+i+5) for j in range(8) for i in range(4)]), "titanium", e, thick=.0011)
    mesh("fanhub", turned([(0,-.004),(.0210,-.004),(.0225,.001),(.0200,.0045),(0,.0055)], (0,.0300,0), (0,1,0), 40), "slate", e, 50); under(e, (0,.0300,0), k0)
def pack():
    r = fresh("girl_pack"); sh = empty("shell", r); B = (-.140,-.034,-.166), (.140,.085,.145); 
    field("cover", shell, "pearl", sh, (-.13,.02,-.13), (.13,.085,.13), .0022 if QUICK else .0010, 5); petals(sh); light(sh)
    for a in ANG:
        b = a+math.radians(36); c = Vector((math.cos(b)*.0880, float(top(np.array([.0880]))[0])-.0030, math.sin(b)*.0880)); n = Vector((math.cos(b)*.16, 1, math.sin(b)*.16)).normalized()
        mesh("screw", turned([(.0050,-.004),(.0050,.0008),(.0042,.0017),(.0026,.0017),(.0024,.0004),(0,.0004)], c, n, 20), "titanium", sh, 50)
    field("frame", frame, "teal", r, *B, .0022 if QUICK else .0011, 5); field("well", well, "teal_deep", r, (-.10,.01,-.10), (.10,.05,.10), .0030); field("pad", pad, "pad", r, (-.12,-.03,-.12), (.12,.02,.12), .0022, 3); fan(r)
    for c, u, n, w in BUCKLES: lo, hi = A(*c)-.027, A(*c)+.027; field("buckle", lambda p: buckle(p, c, u, n, w), "titanium", r, lo, hi, .0009, 4); field("threaded", lambda p: threaded(p, c, u, n, w), "web", r, lo, hi, .0008, 4)
    # the lung: a soft bellows between frame and shell
    e = empty("lung", r, (0,.0285,0)); k0 = set(bpy.data.objects); a = np.linspace(0, 2*np.pi, 121)[:-1]; V = []; ys = np.linspace(.0275, .0425, 17); n_ = len(ys)
    for j, y in enumerate(ys):
        w = .0042*abs(math.sin(2*math.pi*(j/(n_-1))))**.7
        for t in a: R_ = R0*(1+LOBE*math.cos(5*(t-ANG[0])))-.0095+w; V.append((R_*math.cos(t), y, R_*math.sin(t)))
    mesh("bellows", (V, [(j*120+i, j*120+(i+1) % 120, (j+1)*120+(i+1) % 120, (j+1)*120+i) for j in range(n_-1) for i in range(120)]), "lung", e, 80, thick=.0010); under(e, (0,.0285,0), k0)
    for s in (-1, 1): thruster(r, (s*JX, JY, JZ), AIM_(s), JR, 1.55, "teal_deep")
    # the soft handle: a grown-up's four fingers lift her by it. Webbing with a stitched grip in its middle, on two pins of the frame
    lp = empty("loop", r, (0,.0205,.1105)); k0 = set(bpy.data.objects); C = curve([(-.0440,.0205,.1100),(-.0448,.0212,.1220),(-.0400,.0225,.1390),(-.0230,.0238,.1495),(0,.0242,.1520),(.0230,.0238,.1495),(.0400,.0225,.1390),(.0448,.0212,.1220),(.0440,.0205,.1100)], 60); V = []; n_ = 16
    for i, c in enumerate(C):
        t_ = C[min(i+1, 59)]-C[max(i-1, 0)]; t_ /= np.linalg.norm(t_); o_ = np.cross(t_, A(0,1,0)); o_ /= np.linalg.norm(o_); g = soft_(np.array([1-abs(i/59-.5)*2]), .38, .47)[0]; wy, wo = .0100-.0022*g, .0010+.0052*g-.0007*g*(abs(math.sin((i-29.5)*math.pi/4.5)) < .30)
        for j in range(n_): q = 2*math.pi*j/n_; e_ = lambda x: math.copysign(abs(x)**(.55+.35*g), x); V.append(c+A(0,1,0)*wy*e_(math.cos(q))+o_*wo*e_(math.sin(q)))
    mesh("haul", (V, [(i*n_+j, i*n_+(j+1) % n_, (i+1)*n_+(j+1) % n_, (i+1)*n_+j) for i in range(59) for j in range(n_)]), "web", lp, 60)
    for s in (-1, 1): mesh("eyelet", turned([(0,-.0118),(.0032,-.0118),(.0046,-.0106),(.0046,.0106),(.0032,.0118),(0,.0118)], (s*.0440,.0205,.1105), (0,1,0), 20), "titanium", lp, 50)
    under(lp, (0,.0205,.1105), k0); save(OUT, "pack")
def under(e, P, k0):
    for o in set(bpy.data.objects)-k0:
        if o.parent == e and o.type == "MESH": o.location = Vector(o.location)-Vector(P)
if __name__ == "__main__": pack()
