"""sub_b.py: the observer, the clear-ball sub of the corporation's mission, unit 03 (look: MISSION_LOOK.md; shared parts: mission_kit.py). x forward, y left, z up, metres; made for adults of 1.55 to 1.90 m. Shape picked by Gary 27 Dec 2026 ("3: Fish tail"): plans/ships/r11/."""
from kit import *
import os, kit, mission_kit as mk, chassis as ch, cabin as cb, gear, wheels as wh
_c=dict(mk.SRGB),dict(mk.KIND),dict(mk.ROUGH)
import importlib.util as iu; _s=iu.spec_from_file_location('atlas_parts',os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','atlas','parts.py')); ap=iu.module_from_spec(_s); _s.loader.exec_module(ap)      # Atlas's jet drives the ship too; his module sets his own colours, the ship keeps the kit's
mk.SRGB.update({k:v for k,v in _c[0].items()}); mk.KIND.update(_c[1]); mk.ROUGH.update(_c[2])
P0=dict(shell='#ebe8e0',low='#c7d1d9',slate='#455463',graph='#1c252e',ti='#8f9ea8',ochre='#eb9e2e',linen='#dfd2ba',wood='#a37d54',stat='#73f7e6',lampc='#fff5db',coat=os.environ.get('COAT','#ee9f12'),head=os.environ.get('HEADC',os.environ.get('COAT','#ee9f12')),rib=os.environ.get('RIBC',os.environ.get('COAT','#ee9f12')),under=os.environ.get('LOWC','#e9e6de'),
    # inside the ball, three things (Gary, 28 Dec 2026: "I prefer the black from the previous cockpit. Now it's too noisy with too many material"): soft black for all that is built (graph), pale cloth where a body rests (linen), the mission's yellow where a hand goes (ochre). bed: what lies behind a display
    bed='#070a0d',shellpink='#e9b7a4',shellpale='#f4e6d2',shellred='#dc9c84')
def pal():
    q=P0; return dict(coat=mat('m_coat',q['coat'],.32,.5),head=mat('m_head',q['head'],.32,.5),rib=mat('m_rib',q['rib'],.32,.5),under=mat('m_under',q['under'],.38,.4),shell=mat('m_shell',q['shell'],.34,.5),low=mat('m_low',q['low'],.42,.3),slate=mat('m_slate',q['slate'],.5,.2),graph=mat('m_graph',q['graph'],.65,0),satin=mat('m_satin',q['graph'],.33,0),hide=mat('m_hide',q['graph'],.62,0),ti=mat('m_ti',q['ti'],.3,.2,metal=.7),ochre=mat('m_ochre',q['ochre'],.4,.4),linen=mat('m_linen',q['linen'],.9,0),wood=mat('m_wood',q['wood'],.54,.2),bed=mat('m_bed',q['bed'],1.,0),shellpink=mat('m_pink',q['shellpink'],.45,.3),shellpale=mat('m_pale',q['shellpale'],.45,.3),shellred=mat('m_red',q['shellred'],.45,.3),stat=mat('m_stat',q['stat'],.4,0,emit=1.2),lamp=mat('m_lamp',q['lampc'],.3,0,emit=5),line=mat('m_lining','#b9b3a4',.85,0))
def near(e):      # what she sees from half a metre is drawn to e metres; in the models for further off to what is asked there
    def wrap(f):
        def g(*a,**k):
            o=kit.ERR; kit.ERR=e if o<.005 else o; r=f(*a,**k); kit.ERR=o; return r
        return g
    return wrap
def V3(M,v): return M@Vector(v)
def bar(P,r,m,**k): return tube('bar',P,r,m,**k)
def person(M,h,m):
    """a plain grown-up of height h, seated, for size only (hip at the origin)"""
    k=h/1.75
    for s in (-1,1):
        tube('p',[(0,.09*s,0),(.22,.10*s,.03),(.44,.11*s,.0)],[.085*k,.075*k,.055*k],m,M,n=20); tube('p',[(.44*k,.11*s,.0),(.47*k,.11*s,-.2),(.45*k,.11*s,-.40*k)],[.055*k,.055*k,.04*k],m,M,n=20); ball('p',(.13,.045,.035),m,M@T(.50*k,.11*s,-.43*k),e=2.4)
        tube('p',[(-.05,.19*k*s,.50*k),(.02,.25*k*s,.30*k),(.10,.24*k*s,.22*k)],[.055*k,.05*k,.042*k],m,M,n=20); tube('p',[(.10,.24*k*s,.22*k),(.24,.20*s,.18),(.36,.16*s,.10)],[.042*k,.036*k,.03*k],m,M,n=20); ball('p',(.055,.04,.035),m,M@T(.38,.16*s,.10))
    loft('p',[(-.02,0,0,.17*k,.12*k,.12*k,2.4),(.12*k,0,0,.155*k,.11*k,.11*k,2.4),(.30*k,0,0,.17*k,.12*k,.12*k,2.3),(.46*k,0,0,.19*k,.11*k,.11*k,2.3),(.54*k,0,0,.12*k,.08*k,.08*k,2),(.58*k,0,0,.06*k,.06*k,.06*k,2),(.66*k,0,0,.055*k,.055*k,.055*k,2)],m,M=M@Rt('Y',-90)@Rt('Y',4),n=40,k=60); ball('p',(.105*k,.082*k,.125*k),m,M@T(.0,0,.77*k),e=2.1)
LEVER_L=(cb.CUP_[0],cb.CUP_[1],-.335); ARM=.178      # left: the thrust lever turns about this, so far from there to the middle of its grip
STICK_R=(cb.CUP_[0]-.005,-cb.CUP_[1],-.300)      # right: the stick leans about this
RAKE=Rt('X',-28).to_3x3()@Rt('Z',-6).to_3x3(); UPPER=.017      # the bar's inner end stands higher and a little nearer to her, as a resting hand lies: half turned, its thumb on top. So she sees thumb, first finger and the bar they go round, and not only the back of her hand (2 Jan 2027); and it is so much longer there, for the thumb
@near(.0005)
def thrust(p):
    """her left hand: the heavy one. A drum in the cup at the end of the seat's arm, a forged arm, a bar across it for the palm: ahead = ahead, back = astern, a notch in the middle. It is round and 36 mm thick where the palm lies, thinner to both ends, turned down toward the little finger as a resting hand lies"""
    c=Vector(LEVER_L); D=T(*c)@Rt('Z',90); lathe('drum',[(-.030,.001),(-.030,.040),(-.027,.0480),(-.020,.0535),(-.010,.0555),(0,.0560),(.010,.0555),(.020,.0535),(.027,.0480),(.030,.040),(.030,.001)],p['graph'],D,n=72,k=60)
    for s in (-1,1): lathe('drum_cap',[(.0290*s,.036),(.0330*s,.034),(.0345*s,.028),(.0345*s,.001)],p['satin'],D,n=40,k=14)
    i_=cb.CUP_[1]-cb.GRIP[1]; top=c+Vector((0,-i_,ARM)); loft('arm',[(.040,0,0,.0125,.018,.018,2.6),(.066,-.08*i_,0,.0110,.0160,.0160,2.8),(.092,-.34*i_,0,.0098,.0138,.0138,2.8),(.120,-.70*i_,0,.0092,.0122,.0122,2.8),(.146,-.93*i_,0,.0092,.0116,.0116,2.6),(ARM-.004,-i_,0,.0110,.0125,.0125,2.2)],p['graph'],M=T(*c)@Rt('Y',-90),n=40,k=40)
    K=RAKE; G=[top+K@Vector(q) for q in ((-.007,.056,-.009),(-.0025,.030,-.003),(0,0,0),(-.0005,-.026,.0005),(-.0015,-.050,0),(-.003,-.050-UPPER,-.0015))]; tube('grip',G,[.0138,.0168,.0182,.0176,.0160,.0146],p['ochre'],n=40,k=40)
    for P,Q,r in ((G[0],G[1],.0162),(G[-1],G[-2],.0168)): J=gear.at(P,(P-Q).normalized()); lathe('grip_cap',[(-.0085,r-.0030),(-.0080,r-.0006),(-.0065,r+.0004),(.0075,r+.0006),(.0100,r-.0002),(.0142,r-.0042),(.0150,r-.0058),(.0154,.0001)],p['satin'],J,n=44,k=34)
@near(.0005)
def stick(p):
    """her right hand: a side stick, as in an aircraft. Round where the palm lies, a shelf under the hand's heel, a hollow for each finger, 10 degrees ahead and 8 inward as a resting hand lies; a rubber boot closes its joint"""
    e=.0165; M=T(*[STICKS[0],-STICKS[1],STICKS[2]])@Rt('Y',10)@Rt('X',-8); S=[(-.074,0,-.001,.010,.010,.010,2),(-.071,0,-.002,.0205,.0225,.0250,2.1),(-.064,0,-.002,.0215,.0225,.0275,2.1),(-.055,0,0,.0175,.0170,.0195,2.1)]
    for z,w,f in ((-.044,.0158,.0148),(-.034,.0162,.0170),(-.024,.0162,.0150),(-.013,.0164,.0174),(-.003,.0162,.0152),(.008,.0164,.0174),(.018,.0162,.0152),(.029,.0166,.0172)): S.append((z,0,0,w,.0172,f,2.05))      # half widths: to the side, toward her, ahead
    S+=[(.0385,0,.001,.0170,.0186,.0160,2.1),(.0410,0,.001,.0164,.0180,.0152,2.1),(.0418,0,.001,.0120,.0130,.0110,2.1)]; J=M@Rt('Y',-90)
    loft('grip',S,p['ochre'],M=J,n=56,k=110); loft('stick_head',[(.0385,0,.001,.0150,.0166,.0140,2.1),(.0400,0,.001,.0172,.0188,.0160,2.1),(.0425,0,.0015,.0186,.0204,.0170,2.15),(.0520,0,.002,.0204,.0232,.0176,2.25),(.0610,0,.002,.0205,.0236,.0172,2.3),(.0660,0,.002,.0190,.0220,.0158,2.3),(.0690,0,.002,.0160,.0186,.0130,2.3),(.0700,0,.002,.0100,.0118,.0080,2.2),(.0702,0,.002,.002,.002,.002,2)],p['satin'],M=J,n=56,k=70)      # its head, where the thumb rests: of the frames' black
    lathe('thumb_ring',[(-.004,.0098),(.0006,.0098),(.0014,.0090),(.0010,.0078),(-.0010,.0072)],p['graph'],M@T(-.006,0,.0702)@UP,n=36,k=14); ball('thumb',(.0070,.0070,.0014),p['ochre'],M@T(-.006,0,.0700),n=28)
    b=Vector(STICK_R); g=M@Vector((0,0,-.070)); tube('rod',[b,b+Vector((0,0,.045)),b.lerp(g,.52),g-(M.to_3x3()@Vector((0,0,.030))),g],[.0095,.0095,.0095,.0100,.0105],p['graph'],n=20,k=18)
@near(.0005)
def boot(p):      # stays where it is, on the cup: its folds give as the stick leans
    b=Vector(STICK_R); lathe('stick_boot',[(-.03,.0387),(.000,.0387),(.008,.0365),(.0115,.0315),(.0150,.0306),(.0200,.0261),(.0225,.0216),(.0265,.0212),(.0310,.0185),(.0335,.0150),(.0385,.0148),(.0430,.0105)],p['graph'],T(*b)@UP,n=56,k=70); lathe('stick_ring',[(-.010,.0428),(.001,.0428),(.0050,.0410),(.0052,.0383),(.0030,.0369)],p['satin'],T(*b)@UP,n=64,k=16)
STICKS=(cb.DRIVER[0]+cb.GRIP[0],cb.GRIP[1],cb.DRIVER[2]+cb.GRIP[2])
def frame(s=1):      # a display's own axes at its middle: x away from her eye, y sideways, z up (s: 1 left, -1 right)
    at=Vector((cb.SCREEN[0],cb.SCREEN[1]*s,cb.SCREEN[2])); X,Y,Z=[Vector(q) for q in cb.facing(at,cb.EYE)]; M=Matrix((X,Y,Z)).transposed().to_4x4(); M.translation=at; return M
def screen(p): ball('screen',(.004,cb.SCR[0]+.008,cb.SCR[1]+.008),p['bed'],frame()@T(.012,0,0),e=9)      # the plate the left picture shines on, sunk under the lid of its case (cabin.py side)
def corners(w,h,r,u=0.,n=9):      # a rectangle with round corners, u further out than half as wide w, half as high h: its points, and which way is out
    a=np.linspace(0,math.pi/2,n); q=[(sx*(w-r),sz*(h-r),k*math.pi/2+a) for k,(sx,sz) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1)))]; L=[(y+(r+u)*math.cos(t),z+(r+u)*math.sin(t)) for y,z,A_ in q for t in A_]; o=[]
    for (a_,b_),(c_,d_) in zip(L,L[1:]+L[:1]): k=max(1,int(math.hypot(c_-a_,d_-b_)/.045)); o+=[(a_+(c_-a_)*i/k,b_+(d_-b_)*i/k) for i in range(k)]
    return A(o)
def bezel(p,s):
    """the frame of a display: one straight piece of satin black metal let into the padding, cut at an angle inside and outside, so that a thin clean light runs round the picture (Gary, 28 Dec 2026: "silhouette is right. But far from 10/10": what was missing were true edges beside the soft form)"""
    M=frame(s); W,H=cb.SCR; k=.038/(2*H+.04); n_=Vector((-1,0,-k)).normalized()
    def ring(u,h): return [M@Vector((.0075,y,z)) if h is None else M@(Vector((-float(cb.lid(z)),y,z))+n_*h) for y,z in corners(W,H,.052,u)]
    for q in (((-.0010,None),(0,-.0036)),((0,-.0036),(.0016,-.0004),(.0044,.0018)),((.0044,.0018),(.0080,.0021),(.0116,.0018)),((.0116,.0018),(.0140,.0004),(.0152,-.0024)),((.0152,-.0024),(.0154,-.0090))):      # each face on its own: true edges between them
        R=[ring(*a) for a in q]; n=len(R[0]); mesh('bezel',[v for r in R for v in r],[(i*n+j,i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j) for i in range(len(R)-1) for j in range(n)],p['satin'])
# HER FOUR CONTROLS (Gary, 28 Dec 2026: "Buttons are way too similar. Need better design. In real life one would keep pressing the wrong one"; 29 Dec: "The buttons can be of a different shape no need to be all round", "Maybe the sign can be separated").
# A hand knows each by its form before the eye reads it, as an aircraft's wheel lever ends in a wheel and its flap lever in a flap (US rule 14 CFR 25.781), and each has a motion of its own:
#   call   a soft shield, pale as Atlas, hollow for a fingertip: pressed      lamps  a fat stubby toggle, as on a light switch in a cartoon (Gary, 29 Dec: "bigger/stumpier, cartoonish light switch"), thrown up and down, a small light in its end
#   sonar  a square plunger that stands out of the board, a rib across it: a deep push      watch  a black slider with three ridges in a long slot: where it stands is what it does, and the slot behind it fills with warm light
# What each does stands beside it on the leather (signs.py), where no finger covers it: pale while it is off, lit while it is on.
SHIELD=.0245; PUSH=(.0205,.0065); SLOT=(.0280,.0060); SLIDE=.0310; GATE=(.0150,.0188)      # m: half as wide; half a side, its round corner; half the slider's slot, how far it goes; half the toggle's oval gate (how far it goes, and where its end stands: small_sub.json controls.lamps)
def _shield():
    P=[(0,-56),(34,-56),(62,-44),(62,-20),(62,14),(30,54),(0,58),(-30,54),(-62,14),(-62,-20),(-62,-44),(-34,-56),(0,-56)]; t=np.linspace(0,1,13,endpoint=False)[:,None]; P=A(P); Q=np.concatenate([(1-t)**3*P[i]+3*t*(1-t)**2*P[i+1]+3*t*t*(1-t)*P[i+2]+t**3*P[i+3] for i in (0,3,6,9)])*[1,-1]*SHIELD/62.
    d=np.roll(Q,-1,0)-np.roll(Q,1,0); n=np.stack([d[:,1],-d[:,0]],1); n/=np.linalg.norm(n,axis=1,keepdims=True); n*=np.sign((n*Q).sum(1).mean()); return Q,n
def outline(k,u=0.):      # the opening a control sits in, u further out: its points (sideways, up)
    if k=='call': Q,n=_shield(); return Q+n*u
    w,h,r={'sonar':(PUSH[0],PUSH[0],PUSH[1]),'watch':(*SLOT,SLOT[1]-.0002),'lamps':(*GATE,GATE[0]-.0002)}[k]; return corners(w,h,r,u,n=8)
def skin(k,at=None):      # the leather round a control, in its own axes: how high it lies y sideways and z up
    b0,s=(at or cb.KEYS)[k]; M=key_at(b0,s); back=M.inverted()
    def h(y,z): P,N=cb.face(b0-y*s,s,cb.ROW+z); return (back@Vector(P)).x
    return h
def collar(p,k,gap=.0014,rim=.0066,deep=.0060):
    """what a control sits in: a rim of satin black let into the leather, bent as the padded roll it lies on, and a black well inside it"""
    b0,s=cb.KEYS[k]; ring=lambda u,q: [Vector(P)+Vector(N)*q for P,N in (cb.face(b0-y*s,s,cb.ROW+z) for y,z in outline(k,u+gap))]
    for n_,L,m in (('plate',((rim+.0020,-.0034),(rim+.0010,.0004),(rim-.0010,.0024)),'graph'),('plate',((rim-.0010,.0024),(rim-.0024,.0031),(.0014,.0031)),'satin'),('plate',((.0014,.0031),(0,.0018)),'satin'),('key_well',((0,.0018),(0,-deep)),'bed')):
        R=[ring(*q) for q in L]; n=len(R[0]); F=[(i*n+j,i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j) for i in range(len(R)-1) for j in range(n)]; mesh(n_,[v for r_ in R for v in r_],F+([tuple((len(R)-1)*n+j for j in range(n))] if m=='bed' else []),p[m])
@near(.0004)
def rail(p):
    """the line of light: it lies in a slim satin black rail on the padding, and both its ends sink into it"""
    P,N=cb.thread(); T_=np.gradient(P,axis=0); T_/=np.linalg.norm(T_,axis=1,keepdims=True); S=np.cross(N,T_); e=np.minimum(np.arange(len(P)),np.arange(len(P))[::-1]); sink=-.0080*np.clip(1-e/6.,0,1)**2; strip=lambda q: np.stack([P+S*a+N*(h+sink)[:,None] for a,h in q],1)
    for n,q,m in (('rail',((-.0085,-.0030),(-.0058,.0040),(-.0040,.0026),(.0040,.0026),(.0058,.0040),(.0085,-.0030)),'satin'),('lightline',((-.0041,.0027),(-.0020,.0036),(0,.0039),(.0020,.0036),(.0041,.0027)),'stat')): V,F=grid(strip(q),False); mesh(n,V,F,p[m])
    if kit.ERR<.03: V,F=grid(A([a+b*.0045 for a,b in (cb.thread(46,over=h) for h in (-.052,-.034,-.020,-.008,.004,.016,.030))]),False); mesh('halo',V,F,p['stat'])      # the light it throws on the padding (look/sub_halo.gdshader)
UP=Rt('Y',-90)      # a turned part stands upright
def key_at(b,s):      # a place in the roll: x out of it, y to her right, z up the slope
    P,N=cb.face(b,s); x=Vector(N).normalized(); z=(Vector((0,0,1))-x*x.z).normalized(); M=Matrix((x,z.cross(x),z)).transposed().to_4x4(); M.translation=Vector(P); return M
KEY={k:key_at(*q) for k,q in cb.KEYS.items()}; BESIDE={k:key_at(*q) for k,q in cb.SIGNS.items()}
import signs as sg; SIGN=sg.signs()
def sign(name,k,part,at,m,piece=.0085):
    """one form of a sign on the leather beside its control; at(y,z) = how high the ground lies there. Cut into pieces, so that it follows the roll"""
    import bmesh; b=bmesh.new(); vs=[b.verts.new((y,z,0)) for y,z in part]; f=b.faces.new(vs); f.normal_update(); bmesh.ops.triangulate(b,faces=[f],ngon_method='EAR_CLIP')      # (without its normal a hollow form is filled)
    for _ in range(3):
        long=[e for e in b.edges if e.calc_length()>piece]
        if not long: break
        bmesh.ops.subdivide_edges(b,edges=long,cuts=1); b.normal_update(); bmesh.ops.triangulate(b,faces=b.faces[:],ngon_method='EAR_CLIP')
    M=BESIDE[k]; b.verts.index_update(); V=[M@Vector((at(v.co.x,v.co.y)+.0007,v.co.x,v.co.y)) for v in b.verts]; n=M.to_3x3()@Vector((1,0,0)); F=[]
    for q in b.faces: i=[v.index for v in q.verts]; F.append(i if (V[i[1]]-V[i[0]]).cross(V[i[2]]-V[i[0]]).dot(n)>0 else i[::-1])
    b.free(); mesh(name,V,F,m)
def rise(name,M,L,m,top=False):
    if kit.ERR>.005: L=[(Q[::4],x) for Q,x in (L[0],L[-1])]      # from a few metres off
    # rings (outline points, x out of the board): each group on its own, so that there are true edges between them
    R=[[M@Vector((x,y,z)) for y,z in Q] if not hasattr(x,'__len__') else [M@Vector((a,y,z)) for a,(y,z) in zip(x,Q)] for Q,x in L]; n=len(R[0]); mesh(name,[v for r in R for v in r],[(a*n+b,a*n+(b+1)%n,(a+1)*n+(b+1)%n,(a+1)*n+b) for a in range(len(R)-1) for b in range(n)]+([tuple((len(R)-1)*n+b for b in range(n))] if top else []),m)
@near(.00020)
def key(p,k):
    """the part of a control that moves, drawn as it stands at rest (the lever: in the middle of its way; the slider: at the dark end)"""
    M=KEY[k]
    if k=='call':      # a pillow with a hollow in it: her fingertip finds its middle by itself
        Q,n=_shield(); rise('key_pale',M,[(Q+n*u,x) for u,x in ((-.0002,-.0080),(-.0002,.0036),(-.0006,.0054),(-.0016,.0068),(-.0032,.0077),(-.0050,.0079))],p['under']); C=Q-n*.0050; c0=A([0,.0012])
        rise('key_pale',M,[(c0+(C-c0)*q,x) for q,x in ((1,.0079),(.90,.0076),(.76,.0067),(.58,.0056),(.38,.0048),(.18,.0044),(.02,.0043))],p['under'],True); return
    if k=='sonar':      # a block that stands out, softened at every edge, a rib across the middle of it
        w,r=PUSH; o=lambda u: corners(w,w,r,u,n=7); rise('key',M,[(o(u),x) for u,x in ((-.0002,-.0140),(-.0004,.0150),(-.0010,.0172),(-.0024,.0186),(-.0044,.0191),(-.0063,.0192))],p['ochre'],True)
        rib=lambda u: corners(.0122,.0030,.0028,u,n=9); rise('key',M,[(rib(u),x) for u,x in ((.0016,.0189),(.0002,.0196),(-.0006,.0208),(-.0016,.0215),(-.0027,.0217))],p['ochre'],True); return
    if k=='watch':      # rides in its slot, three ridges for the finger
        M=M@T(0,-SLIDE/2,0); o=lambda u: corners(.0112,.0132,.0036,u,n=9); rise('key_bar',M,[(o(u),x) for u,x in ((-.0004,.0034),(0,.0042),(0,.0092),(-.0007,.0104),(-.0020,.0110),(-.0035,.0111))],p['satin'],True)
        for y in (-.0052,0,.0052): r_=lambda u: corners(.0012,.0088,.0011,u,n=5); rise('key_pale',M@T(0,y,0),[(r_(u),x) for u,x in ((.0004,.0108),(0,.0118),(-.0006,.0122))],p['under'],True)      # pale, or at dusk it is black on black
        return
    ball('key_ball',.0144,p['graph'],M@T(-.0042,0,0),n=30)      # the toggle: a ball in its gate, and a fat round club on it, thicker than her thumb
    near(.00013)(loft)('key_arm',[(.0048,0,0,.0114,.0102,.0102,2.1),(.0114,0,0,.0120,.0106,.0106,2.2),(.0180,0,0,.0150,.0125,.0125,2.3),(.0246,0,0,.0180,.0145,.0145,2.5),(.0300,0,0,.0188,.0151,.0151,2.6),(.0341,0,0,.0175,.0138,.0138,2.6),(.0364,0,0,.0141,.0107,.0107,2.6),(.0374,0,0,.0090,.0059,.0059,2.5)],p['ochre'],M=M,n=44,k=40)
@near(.00030)
def key_seat(p,k):      # what stays: its collar and its sign, which is lit while it is on
    collar(p,k); M=KEY[k]; at=skin(k,cb.SIGNS); node('on_'+k,lambda: [sign('on_'+k,k,P,at,p['stat']) for P,c in SIGN[k] if c=='lit']); [sign('key_well',k,P,lambda y,z: at(y,z)+.0004,p['bed']) for P,c in SIGN[k] if c=='hole']
    if k=='lamps': node('on_end',lambda: rise('on_end',M,[(corners(.0090,.0036,.0035,u,n=9),x) for u,x in ((.0004,.0358),(0,.0379),(-.0011,.0388))],p['stat'],True))      # the small light in the toggle's end goes with the lever (vessel_rig.gd)
    if k=='watch':      # the slot behind the slider, warm while the watch is on
        h=skin(k); L=np.linspace(-SLOT[0]+.0015,SLOT[0]-.0015,9); w=.0030; V=[M@Vector((h(y,z)+.0011,y,z)) for y in L for z in (-w,w)]; node('on_slot',lambda: mesh('on_slot',V,[(2*i,2*i+2,2*i+3,2*i+1) for i in range(8)],p['stat']))
_b,cb.BROW=cb.BROW,0; _h=cb.face(-cb.SCR[0]-.012,1,cb.SCR[1]-.020)[0]; cb.BROW=_b; HOOK=tuple(_h+np.array([-.020,-.095,.030]))      # where the keepsake hangs: before the upper inner corner of the left display, as it always did; nothing in reach of its swing
def charm(p):
    """the thread and its bead, on a thin arm that grows out of the display's case: what she finds hangs here. The shell is a part of its own, so that another can take its place (Gary, 28 Dec 2026: "can be replaced with newer shells she picks up along the way")"""
    h=Vector(HOOK); near(.0002)(tube)('thread',[h,h-Vector((0,0,.046))],.0009,p['linen'],n=5,k=3); near(.0002)(ball)('bead',(.0065,.0065,.0060),p['ochre'],T(h.x,h.y,h.z-.048),n=14)
@near(.0003)
def crook(p):
    P,N=Vector(_h),Vector(cb.face(-cb.SCR[0]-.012,1,cb.SCR[1]-.020)[1]); h=Vector(HOOK); tube('crook',[P-N*.012,P+Vector((-.009,-.018,.022)),h+Vector((.009,.018,.007)),h+Vector((0,.001,0))],[.0042,.0034,.0023,.0016],p['graph'],n=14,k=40)
def keepsake(p):
    """the first one: a scallop as it grows (Gary, 28 Dec 2026: "just needs refinement"): nineteen round ribs that run from the hinge and widen to a softly waved rim, a few growth bands from pale to coral, a full belly toward her, two ears of unlike size"""
    import kit; e_=kit.ERR; h=Vector(HOOK); top=h.z-.0545; W=1.03; D_=.0535; many=e_<.005; f=np.linspace(-1,1,19*(6 if many else 2)+1 if e_<.03 else 11); rib=np.abs(np.cos(f*9.5*math.pi))**.8 if e_<.03 else 0*f; a=f*W
    out=D_*np.cos(a*.97)**.52*(1-.16*np.clip((np.abs(f)-.80)/.20,0,1)**2)      # how far it is from the hinge to the rim
    def at(r,side): e=out*r*(1+.013*(rib-.5)*r**3); belly=(1-r**2.4)**.55*(1-np.abs(f)**3)**.4*(.62+.38*math.sin(math.pi*min(r*1.15+.12,1))); x=-.0135*belly-.0015*rib*r**.8-.0008 if side<0 else .0034*belly+.0005; x=x*(1-np.abs(f)**14); return np.stack([h.x+x*np.ones(len(f)),h.y+np.sin(a)*e,top-np.cos(a)*e],1)
    kit.ERR=0.; n=(4,4,2,4) if many else (2,)*4; edge=(.02,.40,.70,.77,1.)
    for i,m in enumerate(('shellpale','shellpink','shellpale','shellred')): V,F=grid(A([at(r,-1) for r in np.linspace(edge[i],edge[i+1],n[i])]),False); mesh('scallop',V,F,p[m])
    V,F=grid(A([at(r,-1 if r==1. else 1) for r in (1.,.93,.5,.02)]),False); mesh('scallop',V,F,p['shellpale'])
    for y,w in ((1,.0165),(-1,.0125)):      # the ears: a flat plate each side of the hinge, two soft folds in it
        g=np.linspace(0,1,7); R=[np.stack([h.x+s_*(.0011+.0004*np.cos(g*4*math.pi))*(1-.7*g**3)-.0008,h.y+y*(g*w+.0006),top+.0030-t*(.0030+.0105*(1-.35*g))],1) for t,s_ in ((0,0),(.12,-1),(.88,-1),(1,0),(.88,1),(.12,1),(0,0))]; V,F=grid(A(R),False); mesh('scallop',V,F,p['shellpink'])
    kit.ERR=e_
def parts(f):      # shared parts of the mission kit; they arrive in their own colours
    k=set(bpy.data.objects); f(); 
    for o in bpy.data.objects:
        if o not in k: OUT.append(o)
def thr(at,d,R): parts(lambda: mk.thruster(None,at,d,R))
def lam(at,d,R): parts(lambda: mk.lamp(None,at,d,R))
def han(a,b,out,r=.018): parts(lambda: mk.handle(None,a,b,out,r))
def node(name,f):      # a part that moves on its own in the game: everything f makes belongs to it
    k=len(OUT); f(); [o.__setitem__('node',name) for o in OUT[k:] if not o.get('node')]
FIELDS={**ch.FORMS,**cb.FORMS}
RAW={}      # the big forms as they were worked out: Blender's own cleaning turns some faces of a thin plate over, and then it can't be thinned
def form(name,m): V,F=(ch if name in ch.FORMS else cb).build(name); RAW[name]=V,F; return mesh(name,V[:3],[[0,1,2]],m)
def number(txt,at,d,size,m,form='cover_top',up=(0,0,1)):
    """raised figures that lie on the form: written on a plane before it, then every point goes along d until it touches"""
    Z=-Vector(d).normalized(); Y=Vector(up); Y=(Y-Z*Y.dot(Z)).normalized(); X=Y.cross(Z); M=Matrix((X,Y,Z)).transposed().to_4x4(); M.translation=Vector(at)
    c=bpy.data.curves.new('nr','FONT'); c.body=txt; c.size=size; c.align_x='CENTER'; c.align_y='CENTER'; c.resolution_u=3; o=bpy.data.objects.new('nr',c); bpy.context.collection.objects.link(o); bpy.context.view_layer.update(); me=bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(o)
    import bmesh; b=bmesh.new(); b.from_mesh(me); [bmesh.ops.bisect_plane(b,geom=b.verts[:]+b.edges[:]+b.faces[:],plane_co=(x,0,0),plane_no=(1,0,0)) for x in np.arange(-size,size,size*.09)]; bmesh.ops.triangulate(b,faces=b.faces); b.to_mesh(me); b.free()
    V=ch.onto(form,[M@v.co for v in me.vertices],-Z,.0035); mesh('nr',V,[tuple(q.vertices) for q in me.polygons],m)
def room(k):      # what was made since then belongs to the ball, which turns in its collar and stays level
    for o in OUT[k:]:
        if not o.get('node'): o['node']='room'
_c=Vector(ch.PORT); _e=_c.cross(Vector((0,1,0))); _e=_e if _e.x>0 else -_e
HINGE=_c*(math.sqrt(ch.R**2-ch.PORT_R**2)-.018)+_e*(ch.PORT_R+.020)      # the floor lid hangs on the front edge of the way in and swings down and forward 110 degrees: there the hull ends, behind it the lid would hit the body (swing.py)
def rest(p,k):      # an armrest on its spring: the pad, and the rod that slides in the chair's arm
    h=T(cb.DRIVER[0]+cb.REST[0],(1,-1)[k]*cb.REST[1],cb.Z0+cb.REST[2][k]); V,F=RAW['rest'] if 'rest' in RAW else cb.build('rest'); RAW['rest']=V,F; mesh('rest',V[:3],[[0,1,2]],p['linen']).matrix_world=h; lathe('rest_rod',[(-.135,.001),(-.135,.0070),(-.052,.0070),(-.050,.017),(-.036,.021),(-.034,.001)],p['graph'],h@UP,n=20,k=10)
def cabin(p):
    """everything she lives with: sizes and reasons in cabin.py"""
    way=lambda R,z0=-1.7,z1=-.02: lathe('way',[(z0,.001),(z0,R),(z1,R),(z1,.001)],p['slate'],T(-.62,0,0)@Rt('Y',-90),smooth=False,n=64)
    k_=len(OUT); fl=ball('floor',(.86,.86,.03),p['graph'],T(0,0,cb.FLOOR-.03),e=2.4); cut(fl,way(.54))
    for n in ('pilot','sofa'): form(n,p['linen'])
    for n in ('pilot_shell','pilot_foot','mat_','sofa_base','sofa_shell'): form(n,p['graph'])
    form('dash',p['hide'])      # black leather over padding: its grain and seams are drawn by look/cabin_finish.gdshaderinc, which knows it by its roughness
    for k in (0,1): node('rest_'+'lr'[k],lambda: rest(p,k))
    node('flap',lambda: form('sofa_flap',p['linen'])); node('charm',lambda: charm(p)); node('keepsake',lambda: keepsake(p)); crook(p); boot(p); screen(p)
    for k in KEY: node('key_'+k,lambda: key(p,k)); key_seat(p,k)
    node('line',lambda: rail(p)); [bezel(p,k) for k in (1,-1)]      # one rail with a line of light under the base's edge: it glows warm on the side where rock is near, so that she need not look at a display for it
    dx,dy,dz=cb.DRIVER
    for s in (-1,1):
        node('stick_l' if s>0 else 'stick_r',lambda: thrust(p) if s>0 else stick(p))
        ball('pedal',(.075,.055,.010),p['graph'],T(.70,.115*s,cb.FLOOR+.045)@Rt('Y',-24),e=4)      # a slope for the feet
        han((dx-.215,.250*s,-.30),(dx-.262,.215*s,-.10),(-.075,.030*s,0),.015)      # on the back of the driver's seat: to pull up on out of the way in, and for who sits behind
    room(k_)      # everything from the floor to here rides in the ball
def build(only=''):
    """03 "Observer": one arch grown from a deep low body holds the clear ball at its widest point; lamps and engines turn on one axle at her lap; a short tail steers"""
    p=pal(); k_=len(OUT); c=Vector(ch.PORT); J=gear.at((0,0,0),c); a0=math.asin(ch.PORT_R/ch.R); a=np.linspace(a0,math.pi,90); lathe('window',np.stack([ch.R*np.cos(a),ch.R*np.sin(a)],1),glass(),J,n=84,k=90)
    # the round way in, let into the ball: a metal seat in the glass, a lid that the water presses shut (node plug, swings down on its hinge behind)
    r=ch.PORT_R; s_=lambda q,off=0.: math.sqrt((ch.R+off)**2-q*q); spun('seat',[(s_(r)-.110,r-.012),(s_(r)-.110,r+.030),(s_(r+.03)-.095,r+.034),(s_(r+.03)+.004,r+.034),(s_(r)+.006,r+.010),(s_(r)+.004,r-.004),(s_(r)-.105,r-.012)],p['slate'],J,n=56,smooth=False)
    ring=lambda: torus('door',ch.PORT_R+.026,.0135,p['ochre'],J@T(math.sqrt((ch.R-.008)**2-(ch.PORT_R+.026)**2),0,0),n=72,k=10); node('room',ring)      # it glows when she may come in
    node('room',lambda: bar([HINGE+Vector((0,-.125,0)),HINGE+Vector((0,.125,0))],.0085,p['slate'],n=5,k=10))
    room(k_); cabin(p)
    if only=='ball': [node('lamp_'+n,lambda: gear.front(p,s)) for n,s in (('l',1),('r',-1))]; return      # build.py BALL=...: the hull stays the one that is there
    def plug():
        q=np.linspace(.146,r-.012,7); spun('plug',[(ch.R-.072,.001),(ch.R-.072,.126),(ch.R-.064,.134),(s_(.140)-.006,.137)]+[(s_(v)+.002,v) for v in q]+[(s_(r-.012)-.055,r-.014),(s_(r-.012)-.070,r-.03),(ch.R-.118,.185),(ch.R-.128,.165),(ch.R-.128,.001)],p['under'],J,n=56,smooth=False); torus('plug_seal',r-.012,.010,p['ochre'],J@T(s_(r-.012)-.022,0,0),k=8,n=56)
        for k in range(8): a_=math.radians(45*k+22.5); gear.bolt(c*(s_(r-.06)-.007)+(J.to_3x3()@Vector((0,math.cos(a_),math.sin(a_))))*(r-.06),c,p['ti'],.011)
        e_=c.cross(Vector((0,1,0))); e_=e_ if e_.x>0 else -e_
        for y in (-.085,.085): bar([HINGE+Vector((0,y,0)),HINGE+Vector((0,y,0))-e_*.050+c*-.004,HINGE+Vector((0,y,0))-e_*.115+c*-.010],.012,p['ti'],n=9,k=8)      # two hinge arms, their pin on the ball's seat
        for z,o,w in ((ch.R-.072,1,.100),(ch.R-.128,-1,.115)): J2=gear.at(c*z,c*o); torus('plug_wheel',w,.013,p['ochre'],J2@T(.052,0,0),k=8,n=36); [bar([J2@Vector((.052,w*math.cos(t),w*math.sin(t))),J2@Vector((.048,0,0))],.009,p['ti'],n=7,k=3) for t in (0,2.0944,4.1888)]; lathe('plug_hub',[(-.004,.036),(.030,.034),(.056,.026),(.060,.018),(.060,.001)],p['ti'],J2,n=24,smooth=False)      # a hand wheel on both sides, 20 and 23 cm across: it opens from without and within. The outer one lies in a dish, so that nothing stands out of the ball: it has to turn right round in the hull
    node('plug',plug)
    for n,m in (('chassis','slate'),('cover_top','coat'),('cover_low','under'),('cover_rib','rib'),('cover_lid','coat'),('cowl','coat'),('lampshell','coat'),('tail_root','coat'),('fan','graph'),('boot','graph')): form(n,p[m])
    gear.details(p); node('lid',lambda: gear.lid_bar(p))
    wh.lid(p); wh.hull(p); wh.moving(p,node)
    for s in (-1,1):
        n='l' if s>0 else 'r'; node('pod_'+n,lambda: gear.engine(p,s,parts,ap)); node('lamp_'+n,lambda: gear.lamp(p,s)); gear.ram(p,s,node)
        node('pod_'+n,lambda: number('03',(ch.AX[0]-.62,(ch.AX[1]+.6)*s,ch.AX[2]+.02),(0,-s,0),.20,p['graph'],'cowl'))
        # the ship's breath: three lights behind its gills; they shorten as the boost runs dry (node charge)
        def light():
            for i in range(3):
                z0=ch.GZ+.012*i; h=ch.GILLS[i]-.010; P=[]
                for z in np.linspace(z0-h,z0+h,9): x=-ch.GX-.114*i-.55*(z-ch.GZ-.01)**2; y=np.arange(1.2,.5,-.002); y=y[np.argmax(ch.whole(np.full_like(y,x),y,np.full_like(y,z))<0)]-.036; P.append((x,y*s,z))      # 3 cm under the skin, in the middle of its slot
                bar(P,.0095,p['stat'],n=7,k=9)
        node('charge_'+n,light)
