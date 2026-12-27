"""Atlas's own finer parts (26 Dec 2026, companions thread; Gary on v4: "Right way, push further"): the eye as a real lens, a jet no finger gets into, the tail light, the thumb button.
They stand on the mission kit's forms and colours; names of moving parts are the kit's (eye, prop, hub), so the rig finds them."""
import sys, os; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "small_sub"))
from mission_kit import *
import mission_kit as K
K.SRGB.update(shell=(.835,.840,.830), shell_low=(.66,.71,.745), titanium=(.50,.56,.61), lens=(.012,.020,.030), iris=(.07,.38,.43), coat=(.17,.13,.36), ember=(.16,.62,.62)); K.KIND.update(coat=(.7,0,.1), ember=(0,1,0)); K.ROUGH.update(iris=.24, coat=.06, ember=.3)
GLOW = dict(status=1.6, lamp=1.6, shine=1.6, ember=.35, iris=.24, coat=.18); METAL = ("titanium",)
hoop = lambda R, r, y, n=13, k=1.: [(R+r*math.cos(t), y+k*r*math.sin(t)) for t in np.linspace(0, 2*math.pi, n)]
def eye(parent, at, R):
    """looking along +Y: a metal bezel with a dark step, a marked cone, the light, nine blades that lean over each other, and behind them a barrel with its coated glass"""
    e = empty("eye", parent, at); T = lambda p, n=72: turned([(a*R, b*R) for a, b in p], n=n)
    mesh("eye_house", T([(0,-1.0),(.70,-1.0),(.98,-.82),(1.16,-.45),(1.20,-.10)]), "slate", e)
    mesh("eye_rim", T([(1.20,-.10),(1.265,-.07),(1.285,-.02),(1.285,.05),(1.265,.105),(1.225,.135),(1.185,.135),(1.170,.120),(1.170,.095)]), "titanium", e, 50)
    mesh("eye_step", T([(1.172,.10),(1.150,.085),(1.128,.095)]), "graphite", e)
    mesh("eye_rim2", T([(1.128,.090),(1.126,.120),(1.108,.134),(1.088,.126),(1.0,.030),(.985,-.02),(.985,-.10)]), "slate", e, 50)
    for k in range(24):      # the marks of a focus ring, long at every sixth
        a = 2*math.pi*k/24; long = k % 6 == 0; u = np.array([math.sin(a), 0, math.cos(a)]); v = np.array([math.cos(a), 0, -math.sin(a)]); w = .0085 if long else .0050; P = []
        for r in ((1.022, 1.076) if long else (1.045, 1.076)):
            h = .030+(r-1.0)*(.096/.088)+.0035
            for s in (-1, 1): P.append(tuple(R*(u*r+v*s*w)+np.array([0, R*h, 0])))
        mesh("tick", (P, [(0,1,3,2)]), "shell", e)
    mesh("eye_bed", T([(.99,-.10),(.99,-.03),(.955,-.045),(.80,-.10),(.80,-.16),(.40,-.16)]), "lens", e)
    mesh("status", T(hoop(.915, .034, -.022)), "status", e)
    N, o = 9, .47
    for k in range(N):      # each blade leans over the next one, with a raised edge toward the light
        V = []; a0 = 2*math.pi*k/N
        for j in range(9):
            q = j/8
            for i in range(9):
                p = i/8; r = (o+.03+(.845-o-.03)*q)*R; a = a0+(p*1.14+(1-q)*.60)*2*math.pi/N
                if j == 0: r = R*(o/math.cos((p-.5)*2*math.pi/N*.92)*.985)
                V.append((r*math.sin(a), R*(-.115+.066*p+.050*(1-q)-.012*math.exp(-(p/.10)**2)), r*math.cos(a)))
        mesh("iris_%d" % k, (V, [(j*9+i, j*9+i+1, j*9+i+10, j*9+i+9) for j in range(8) for i in range(8)]), "iris", e, thick=.012*R)
    mesh("ember", T(hoop(o*1.03, .012, -.135)), "ember", e)      # light that leaks round the pupil: he is awake
    mesh("barrel", T([(o*1.12,-.14),(o*1.0,-.15),(o*.96,-.24),(o*.80,-.245),(o*.78,-.33),(o*.62,-.335),(o*.60,-.44),(0,-.44)], 48), "lens", e, 30)
    for r, y, h in ((o*.80,-.250,.05), (o*.62,-.345,.045)): mesh("barrel_ring", T(hoop(r, .010, y, 9), 48), "slate", e)
    mesh("coat", grid(ell(R*o*.60, R*.10, R*o*.60, (0,-.40*R,0)), 32, 16), "coat", e)
    B = lambda x, z: .10*R*math.sqrt(max(1-x*x-z*z, 0))
    for x, z, r in ((-.29,.37,.120), (-.10,.50,.030), (.27,-.31,.048)): mesh("glint", grid(ell(R*r, R*.02, R*r, (R*x, B(x,z), R*z)), 24, 8), "shine", e)
    return e
def thruster(parent, at, d, R=.045, L=1.25, duct="shell"):
    """pushes water along -d. Five blades, a nose with a painted spiral that shows it turns, and two rings on five ribs before the opening: no finger gets in"""
    t = empty("thruster", parent); T = lambda p, n=56: turned([(a*R, b*R) for a, b in p], at, d, n)
    mesh("duct", T([(1.05,.50*L),(1.13,.545*L),(1.25,.50*L),(1.31,.32*L),(1.29,.0),(1.20,-.38*L),(1.13,-.50*L)]), duct, t)
    mesh("duct_in", T([(1.13,-.48*L),(1.07,-.49*L),(1.03,-.3*L),(1.03,.38*L),(1.05,.50*L),(1.10,.50*L),(1.13,-.48*L)]), "graphite", t)
    b = np.linspace(-.25, -.36, 5)*L; f = lambda h: np.interp(-h/L, [0, .38, .50], [1.29, 1.20, 1.13]); mesh("duct_band", T([(f(h)+(.003 if k in (0, 4) else .014), h) for k, h in enumerate(b)]), "ochre", t)      # the warning band: something turns in here
    mesh("duct_lip", T(hoop(1.095, .050, -.500*L, 15, .8)), "titanium", t)
    y = Vector(d).normalized(); q = Vector((0,1,0)).rotation_difference(y); p = empty("prop", t); hub = [(0,.42),(.10,.40),(.22,.26),(.25,.05),(.25,-.22),(.235,-.32),(.20,-.42),(.14,-.51),(.07,-.565),(0,-.58)]
    mesh("hub", T(hub, 32), "graphite", t); hr = np.array(hub[4:])[::-1]
    S = []
    for i in range(33):
        u = i/32; a = u*2.6*math.pi; hh = -.555+u*.33; r = np.interp(hh, hr[:,1], hr[:,0])+.004; S.append(q @ (Vector((r*math.cos(a), hh, r*math.sin(a)))*R)+Vector(at))
    mesh("spiral", tube(S, np.linspace(.5, 1, 33)*.026*R, 6), "ochre", p)
    for k in range(5):
        a0 = 2*math.pi*k/5; V = []
        for j in range(9):
            r = .2+.78*j/8; c = .50*math.sin(math.pi*min(.25+.60*j/8, 1)); tw = math.radians(62-34*j/8)
            for i in range(7): s = (i/6-.5)*c+.16*(j/8)**2; a = a0+s*math.sin(tw)/r; V.append(q @ Vector((r*R*math.cos(a), s*math.cos(tw)*R*.75, r*R*math.sin(a)))+Vector(at))
        mesh("blade_%d" % k, (V, [(j*7+i, j*7+i+1, j*7+i+8, j*7+i+7) for j in range(8) for i in range(6)]), "slate", p, thick=.045*R)
    g = -.475*L
    for r, w in ((.40,.030), (.72,.030)): mesh("guard", T(hoop(r, w, g, 9), 44), "titanium", t)
    for k in range(5):
        a = 2*math.pi*(k+.5)/5; P = [Vector(at)+q @ (Vector((math.cos(a+x*.55)*x, g/R*R, math.sin(a+x*.55)*x))*R) for x in np.linspace(.40, 1.08, 8)]; mesh("vane", tube(P, .034*R, 8), "titanium", t)
    return t
def tail(r, y, z=0, R=.020):
    """the tail light says the same as his eye: a ring of light round a dark glass"""
    T = lambda p, n=56: turned([(a*R, -b*R) for a, b in p], (0,y,z), n=n)
    mesh("tail_ring", T([(0,-.60),(1.50,-.60),(1.55,.05),(1.50,.32),(1.36,.44),(1.22,.42),(1.14,.28),(1.12,.12)]), "slate", r, 50)
    mesh("tail_glass", T([(1.13,.10),(.95,.16),(.50,.30),(0,.36)]), "lens", r); mesh("status", T(hoop(.86, .150, .235, 13, .7)), "status", r)
def thumb(parent, at, d, R=.0070):
    """a button where the thumb of a holding hand lies: a dark cup, a soft key, a ring of light. d = the way it looks"""
    T = lambda p: turned([(a*R, b*R) for a, b in p], at, d, 28)
    mesh("thumb_cup", T([(0,-.7),(1.30,-.7),(1.38,.0),(1.30,.22),(1.14,.26),(1.04,.10)]), "titanium", parent, 50); mesh("status", T(hoop(.96, .085, .12, 9)), "status", parent); mesh("thumb_key", T([(0,-.3),(.84,-.3),(.86,.16),(.74,.34),(.45,.30),(0,.24)]), "graphite", parent)

def sect_ring(L, t0, t1, e, n=48):
    """a clamp round a blade's arm: it follows the arm's own oval, with a softened edge"""
    V = []; prof = [(0,.2),(0,.8),(.18,1.),(.82,1.),(1.,.8),(1.,.2)]
    for a, h in prof:
        i = (t0+(t1-t0)*a)*(L.N-1); k = int(i); f = i-k; g = lambda X: X[k]*(1-f)+X[min(k+1, L.N-1)]*f; W, T = g(L.W)+e*h-.0004, g(L.T)+e*h-.0004
        V += [tuple(g(L.C)+g(L.w)*W*math.cos(2*math.pi*j/n)+g(L.n)*T*math.sin(2*math.pi*j/n)) for j in range(n)]
    return V, [(j*n+i, j*n+(i+1) % n, (j+1)*n+(i+1) % n, (j+1)*n+i) for j in range(len(prof)-1) for i in range(n)]
def ball(parent, P, ax, R=.0400):
    """a shoulder ball turned on a lathe: two grooves and between them the marks of its angle"""
    a = np.linspace(0, math.pi, 97); g = lambda c, w: np.exp(-((np.degrees(a)-c)/w)**2); r = R*(1-.034*g(66, 1.5)-.034*g(80, 1.5)); mesh("shoulder", turned([(max(r[i]*math.sin(a[i]), 0), r[i]*math.cos(a[i])) for i in range(97)], P, ax, 56), "graphite", parent, 60)
    q = Vector((0,1,0)).rotation_difference(Vector(ax).normalized())
    for k in range(36):
        f = 2*math.pi*k/36; lo, hi = (69.5, 77) if k % 3 == 0 else (72, 77); w = .0011 if k % 3 == 0 else .0007; V = []
        for d in (lo, (lo+hi)/2, hi):
            t = math.radians(d); m = Vector((math.sin(t)*math.cos(f), math.cos(t), math.sin(t)*math.sin(f))); c = Vector((-math.sin(f), 0, math.cos(f)))
            for s in (-1, 1): V.append(tuple(q @ (m*(R+.00025)+c*s*w)+Vector(P)))
        mesh("mark", (V, [(0,1,3,2),(2,3,5,4)]), "shell_low", parent)
