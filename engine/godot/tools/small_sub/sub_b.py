"""sub_b.py: the observer, the clear-ball sub of the corporation's mission, unit 03 (look: MISSION_LOOK.md; shared parts: mission_kit.py). x forward, y left, z up, metres; made for adults of 1.55 to 1.90 m. Shape picked by Gary 27 Dec 2026 ("3: Fish tail"): plans/ships/r11/."""
from kit import *
import os, kit, mission_kit as mk, chassis as ch, cabin as cb, gear, wheels as wh
_c=dict(mk.SRGB),dict(mk.KIND),dict(mk.ROUGH)
import importlib.util as iu; _s=iu.spec_from_file_location('atlas_parts',os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','atlas','parts.py')); ap=iu.module_from_spec(_s); _s.loader.exec_module(ap)      # Atlas's jet drives the ship too; his module sets his own colours, the ship keeps the kit's
mk.SRGB.update({k:v for k,v in _c[0].items()}); mk.KIND.update(_c[1]); mk.ROUGH.update(_c[2])
P0=dict(shell='#ebe8e0',low='#c7d1d9',slate='#455463',graph='#1c252e',ti='#8f9ea8',ochre='#eb9e2e',linen='#dfd2ba',wood='#a37d54',stat='#73f7e6',pink='#e9b7a4',lampc='#fff5db',coat=os.environ.get('COAT','#f2bd1a'),head=os.environ.get('HEADC',os.environ.get('COAT','#f2bd1a')),rib=os.environ.get('RIBC',os.environ.get('COAT','#f2bd1a')),under=os.environ.get('LOWC','#e9e6de'),
    # inside the ball (Gary, 28 Dec 2026: "make it feel like home"): oiled wood, soft hide in the green of deep water, linen, brass. Warm colour only where a hand goes or where something of hers lies
    plate='#523722',board='#5e4529',hide='#2a4648',frame='#3b5856',brass='#b08d5a',wool='#e09a35',rug='#b4523a',cream='#efe6d2')
def pal():
    q=P0; return dict(coat=mat('m_coat',q['coat'],.32,.5),head=mat('m_head',q['head'],.32,.5),rib=mat('m_rib',q['rib'],.32,.5),under=mat('m_under',q['under'],.38,.4),shell=mat('m_shell',q['shell'],.34,.5),low=mat('m_low',q['low'],.42,.3),slate=mat('m_slate',q['slate'],.5,.2),graph=mat('m_graph',q['graph'],.65,0),ti=mat('m_ti',q['ti'],.3,.2,metal=.7),ochre=mat('m_ochre',q['ochre'],.4,.4),linen=mat('m_linen',q['linen'],.9,0),wood=mat('m_wood',q['wood'],.54,.2),plate=mat('m_plate',q['plate'],.55,.3),board=mat('m_board',q['board'],.56,.2),hide=mat('m_hide',q['hide'],.65,0),frame=mat('m_frame',q['frame'],.58,0),brass=mat('m_brass',q['brass'],.34,.2,metal=.7),wool=mat('m_wool',q['wool'],.80,0),rug=mat('m_rug',q['rug'],.80,0),yarn=mat('m_yarn',q['cream'],.80,0),cream=mat('m_cream',q['cream'],.5,.1),shellpink=mat('m_pink',q['pink'],.45,.3),stat=mat('m_stat',q['stat'],.4,0,emit=1.2),lamp=mat('m_lamp',q['lampc'],.3,0,emit=5),line=mat('m_lining','#b9b3a4',.85,0))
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
@near(.0005)
def thrust(p):
    """her left hand: the heavy one. A drum in the cup at the end of the seat's arm, a forged arm, a bar across it for the palm: ahead = ahead, back = astern, a notch in the middle. It is round and 36 mm thick where the palm lies, thinner to both ends, turned down toward the little finger as a resting hand lies"""
    c=Vector(LEVER_L); D=T(*c)@Rt('Z',90); lathe('drum',[(-.030,.001),(-.030,.040),(-.027,.0480),(-.020,.0535),(-.010,.0555),(0,.0560),(.010,.0555),(.020,.0535),(.027,.0480),(.030,.040),(.030,.001)],p['graph'],D,n=72,k=60)
    for s in (-1,1): lathe('drum_cap',[(.0290*s,.036),(.0330*s,.034),(.0345*s,.028),(.0345*s,.001)],p['brass'],D,n=40,k=14)
    for i in range(-5,6):      # a scale round the drum, long and ochre in the middle: how much it pushes, felt by a thumb and seen from the side
        f=math.radians(90+11*i); q=[c+Vector((math.cos(f)*.0562,y,math.sin(f)*.0562)) for y in ((-.018,.018) if i==0 else (-.010,.010))]; 
        if i: tube('tick',q,.0010,p['shell'],n=5,k=2)
    i_=cb.CUP_[1]-cb.GRIP[1]; top=c+Vector((0,-i_,ARM)); loft('arm',[(.040,0,0,.0125,.018,.018,2.6),(.066,-.08*i_,0,.0110,.0160,.0160,2.8),(.092,-.34*i_,0,.0098,.0138,.0138,2.8),(.120,-.70*i_,0,.0092,.0122,.0122,2.8),(.146,-.93*i_,0,.0092,.0116,.0116,2.6),(ARM-.004,-i_,0,.0110,.0125,.0125,2.2)],p['brass'],M=T(*c)@Rt('Y',-90),n=40,k=40)
    G=[top+Vector((-.007,.056,-.009)),top+Vector((-.0025,.030,-.003)),top,top+Vector((-.001,-.026,.001)),top+Vector((-.004,-.052,-.001))]; tube('grip',G,[.0138,.0168,.0182,.0174,.0146],p['wool'],n=40,k=40)
    for P,Q,r in ((G[0],G[1],.0162),(G[-1],G[-2],.0168)): J=gear.at(P,(P-Q).normalized()); lathe('grip_cap',[(-.008,r-.0024),(-.0065,r-.0004),(-.004,r),(.008,r),(.0125,r-.0022),(.0150,r-.0075),(.0155,.001)],p['graph'],J,n=36,k=20)
@near(.0005)
def stick(p):
    """her right hand: a side stick, as in an aircraft. Round where the palm lies, a shelf under the hand's heel, a hollow for each finger, 10 degrees ahead and 8 inward as a resting hand lies; a rubber boot closes its joint"""
    e=.0165; M=T(*[STICKS[0],-STICKS[1],STICKS[2]])@Rt('Y',10)@Rt('X',-8); S=[(-.074,0,-.001,.010,.010,.010,2),(-.071,0,-.002,.0205,.0225,.0250,2.1),(-.064,0,-.002,.0215,.0225,.0275,2.1),(-.055,0,0,.0175,.0170,.0195,2.1)]
    for z,w,f in ((-.044,.0158,.0148),(-.034,.0162,.0170),(-.024,.0162,.0150),(-.013,.0164,.0174),(-.003,.0162,.0152),(.008,.0164,.0174),(.018,.0162,.0152),(.029,.0166,.0172)): S.append((z,0,0,w,.0172,f,2.05))      # half widths: to the side, toward her, ahead
    S+=[(.042,0,.001,.0185,.0205,.0170,2.2),(.053,0,.002,.0190,.0225,.0165,2.3),(.062,0,.002,.0170,.0205,.0140,2.3),(.0675,0,.002,.0110,.0130,.0090,2.2),(.069,0,.002,.002,.002,.002,2)]
    loft('grip',S,p['ochre'],M=M@Rt('Y',-90),n=56,k=110); ball('thumb',(.0085,.0085,.0040),p['stat'],M@T(-.007,0,.0655)@Rt('Y',-14),n=32); lathe('thumb_ring',[(-.004,.0112),(.0010,.0112),(.0024,.0100),(.0010,.0088)],p['graph'],M@T(-.007,0,.0655)@Rt('Y',-14)@UP,n=36,k=12)
    b=Vector(STICK_R); g=M@Vector((0,0,-.070)); tube('rod',[b,b+Vector((0,0,.045)),b.lerp(g,.52),g-(M.to_3x3()@Vector((0,0,.030))),g],[.0095,.0095,.0095,.0100,.0105],p['brass'],n=20,k=18)
@near(.0005)
def boot(p):      # stays where it is, on the cup: its folds give as the stick leans
    b=Vector(STICK_R); lathe('stick_boot',[(-.03,.0387),(.000,.0387),(.008,.0365),(.0115,.0315),(.0150,.0306),(.0200,.0261),(.0225,.0216),(.0265,.0212),(.0310,.0185),(.0335,.0150),(.0385,.0148),(.0430,.0105)],p['graph'],T(*b)@UP,n=56,k=70); lathe('stick_ring',[(-.010,.0428),(.001,.0428),(.0050,.0410),(.0052,.0383),(.0030,.0369)],p['brass'],T(*b)@UP,n=64,k=16)
STICKS=(cb.DRIVER[0]+cb.GRIP[0],cb.GRIP[1],cb.DRIVER[2]+cb.GRIP[2])
def screen(p,w=cb.SCR[0]+.004,h=cb.SCR[1]+.004):
    """the plate a screen shines on, sunk under the hood of the sill (cabin.py dash), square to the driver's eye"""
    at=Vector(cb.SCREEN); X,Y,Z=[Vector(q) for q in cb.facing(at,cb.EYE)]; M=Matrix((X,Y,Z)).transposed().to_4x4(); M.translation=at; ball('screen',(.010,w,h),p['hide'],M@T(-.002,0,0),e=9)
GAUGE=cb.DEPTH_AT
@near(.0005)
def gauge(p):
    """the depth dial: a thin rim, one needle. Face and figures: adapters/godot/cockpit.gd"""
    at=Vector(GAUGE); X,Y,Z=[Vector(q) for q in cb.facing(at,cb.EYE)]; M=Matrix((-X,-Y,Z)).transposed().to_4x4(); M.translation=at; R=cb.GAUGE      # its x looks at her eye
    lathe('rim',[(-.004,R+.0075),(.006,R+.0075),(.0095,R+.0062),(.0104,R+.0040),(.0092,R+.0018),(.004,R+.0004)],p['brass'],M,n=72,k=18)
    node('deep',lambda: (bar([M@Vector((.0095,0,-.014)),M@Vector((.0095,0,-.004)),M@Vector((.0088,0,.050))],[.0024,.0022,.0008],p['shell'],n=8,k=8),lathe('pin',[(.003,.0072),(.0105,.0070),(.0120,.0052),(.0124,.0005)],p['slate'],M,n=28,k=10)))
CUP=cb.BALL; HOOK=(.772,-.432,.098)      # the ball with the compass round it; where the keepsake hangs, on the free side beside the depth dial: nothing in reach of its swing
BIG=cb.BALL_R/.100; RING=((.0890*BIG,-.0530*BIG),(.1065*BIG,-.0470*BIG))      # the compass card: from this radius and height over the bowl's middle to that, leaning in
@near(.0004)
def compass(p):
    """a ring that floats round the ball and keeps to the north while the ship turns: the letter on the far side is the way ahead, right beside what the ball shows there"""
    (r0,z0),(r1,z1)=RING; M=T(*CUP)@UP; lathe('compass_ring',[(z0-.006,r0-.0002),(z0-.0012,r0-.0002),(z0,r0+.0010),(z0*.35+z1*.65,r0*.35+r1*.65),(z1,r1-.0012),(z1-.0010,r1),(z0-.006,r1)],p['cream'],M,n=120,smooth=False)
    P=lambda f,k,h=.0004: Vector(CUP)+Vector((math.cos(f)*(r0+(r1-r0)*k),math.sin(f)*(r0+(r1-r0)*k),z0+(z1-z0)*k+h))
    for i,(t,m) in enumerate((('N','ochre'),('E','graph'),('S','graph'),('W','graph'))): letter(t,-math.pi/2*i,.0195 if i==0 else .0165,p[m],P)
    for i in range(72):
        f=math.radians(5*i); big=i%6==0
        if min(i%18,18-i%18)<2: continue      # a letter stands here
        a,b=(.52 if big else .74 if i%2==0 else .84),.94; w=.0011 if big else .0006; mesh('compass_mark',[P(f-w/r1,a),P(f+w/r1,a),P(f+w/r1,b),P(f-w/r1,b)],[(0,1,2,3)],p['graph'])
def letter(t,f,size,m,P):
    import bmesh; c=bpy.data.curves.new('cl','FONT'); c.body=t; c.size=size; c.offset=.0005; c.align_x='CENTER'; c.align_y='CENTER'; c.resolution_u=4; q=bpy.data.objects.new('cl',c); bpy.context.collection.objects.link(q); bpy.context.view_layer.update()
    me=bpy.data.meshes.new_from_object(q.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(q); r0,r1=RING[0][0],RING[1][0]; rm=(r0+r1)/2; mesh('cl',[P(f-v.co.x/rm,.5+v.co.y/(r1-r0)) for v in me.vertices],[tuple(q.vertices) for q in me.polygons],m)
@near(.0005)
def cup(p):      # what holds the ball: a soft skirt out of the plate, a gutter for the ring, the dark hollow under the glass; an ochre mark dead ahead. What the ball shows: adapters/godot/sea_ball.gd
    M=T(*CUP)@UP; r1=RING[1][0]; z=RING[1][1]; lathe('cup',[(-.100*BIG,r1+.0150),(-.084*BIG,r1+.0142),(-.073*BIG,r1+.0115),(-.062*BIG,r1+.0080),(z-.004,r1+.0060),(z+.0010,r1+.0044),(z+.0018,r1+.0026),(z-.0002,r1+.0011),(z-.008,r1+.0008),(z-.013,r1+.0006)],p['frame'],M,n=120,k=44)
    R_=cb.BALL_R-.0012; h_=.066*BIG; a=np.linspace(math.asin(.0585*BIG/R_),math.asin(h_/R_),8); lathe('cup_in',np.concatenate([[(z-.0125,r1+.001),(z-.0125,.0885*BIG),(-.0560*BIG,.0880*BIG)],np.stack([-R_*np.sin(a),R_*np.cos(a)],1),[(-h_,.0290*BIG)]]),p['graph'],M,n=72,smooth=False)
    lathe('cup_ring',[(-h_-.004,.0290*BIG),(-h_+.0016,.0290*BIG),(-h_+.0026,.0275*BIG),(-h_+.0010,.0255*BIG),(-h_-.004,.0250*BIG)],p['brass'],M,n=48,k=12); lathe('cup_lens',[(-h_-.002,.0258*BIG),(-h_+.0005,.0200*BIG),(-h_+.0030,.0100*BIG),(-h_+.0036,.0005)],p['low'],M,n=40,k=12)      # the lamp that draws the small sea in light
    c=Vector(CUP); q=[c+Vector((r1+x,y,z+h)) for x,y,h in ((.0016,0,.0024),(.0085,-.0045,-.0030),(.0085,.0045,-.0030))]; mesh('cup_mark',q+[v+Vector((-.001,0,-.003)) for v in q],[(0,1,2),(0,3,4,1),(1,4,5,2),(2,5,3,0)],p['ochre'])
LEVER=(.640,.072,-.158); PUSH=(.640,-.072,-.158); DIAL=(.652,0.,-.142); CALL=(.586,0.,-.1625);      # what moves on the console and turns about these points
UP=Rt('Y',-90)      # a turned part stands upright
OFF=.017; THICK=.0024      # the plate ends so far inside the console's outline and is so thick
def out(X,Y,r):      # the outline drawn in by r, as a way round: from its middle outward until it is met
    lo=np.zeros_like(X); hi=np.full_like(X,.30); c=(.668,0.)
    for _ in range(24): m=(lo+hi)/2; k=cb.plan(c[0]+X*m,c[1]+Y*m)<-r; lo=np.where(k,m,lo); hi=np.where(k,hi,m)
    return c[0]+X*lo,c[1]+Y*lo
@near(.00025)
def plate(p):      # one plate let into the soft console, the same line all round, everything she uses stands on it
    t=np.linspace(0,2*np.pi,96,endpoint=False); X,Y=np.cos(t),np.sin(t); R=[]
    for k in (.001,.25,.5,.72,.88): x,y=out(X,Y,OFF+.004); x=.668+(x-.668)*k; y=y*k; R.append(np.stack([x,y,cb.lay(x,y)+THICK],1))
    for r,h in ((.004,1.),(.0022,.95),(.0009,.72),(.0002,.30),(0.,-1.)): x,y=out(X,Y,OFF+r); R.append(np.stack([x,y,cb.lay(x,y)+THICK*h],1))
    V,F=grid(A(R)); mesh('plate',V,F,p['plate'])
SEAT=[(-.012,1.00),(.0010,1.00),(.0036,.965),(.0048,.90),(.0044,.835),(.0024,.80),(-.012,.79)]      # one ring for every control: a soft lip that comes out of the plate, a finger finds it without looking
def seat(name,at,r,m,tilt=0.,long=1.,q=SEAT): lathe(name,[(z,a*r) for z,a in q],m,T(*at)@Rt('Y',-tilt)@Matrix.Diagonal((long,1,1,1))@UP,n=64,k=22)
def on(at,h=0.): return (at[0],at[1],float(cb.lay(at[0],at[1]))+THICK+h)
@near(.0004)
def lever(p):      # the lamps: a drop on a stalk, thrown ahead or back; her fingertip lies in the hollow behind its head
    M=T(*LEVER)@UP; lathe('stem',[(-.010,.0068),(.012,.0060),(.034,.0050),(.044,.0056)],p['brass'],M,n=24,k=10); lathe('knob',[(.0400,.0058),(.0405,.0074),(.0450,.0094),(.0530,.0138),(.0610,.0166),(.0690,.0158),(.0750,.0112),(.0772,.0050),(.0774,.0005)],p['ochre'],M,n=36,k=26)
@near(.0004)
def push(p): lathe('push',[(-.020,.0165),(.010,.0165),(.0125,.0235),(.0165,.0282),(.0220,.0296),(.0275,.0282),(.0302,.0246),(.0300,.0205),(.0284,.0140),(.0276,.0070),(.0274,.0005)],p['ochre'],T(*PUSH)@UP,n=56,k=36)      # the sonar: a button hollowed like a spoon, as wide as two of her fingers
@near(.0003)
def call(p):      # Atlas: a flat pale key a finger wide with him on it, round, his two wings hanging; pressed, it calls him to the lid (Gary 26 Dec 2026: he is the ship's eyes)
    x,y,z=CALL; M=T(x,y,z)@Rt('Y',-TILT); lathe('key',[(-.012,.0168),(.0040,.0168),(.0062,.0154),(.0068,.0132),(.0064,.0090),(.0062,.0005)],p['shell'],M@UP,n=48,k=16); u=.0066
    ball('key_sign',(.0040,.0060,.0010),p['graph'],M@T(.0052,0,u),n=24); ball('key_eye',(.0013,.0013,.0007),p['ochre'],M@T(.0052,0,u+.0006),n=12)      # his head with the one eye
    for s in (-1,1): tube('key_sign',[M@Vector((a,b*s,u)) for a,b in ((.0066,.0044),(.0062,.0078),(.0024,.0096),(-.0040,.0090),(-.0104,.0060))],[.0008,.0014,.0023,.0024,.0005],p['graph'],n=8,k=14,flat=.45)      # and the wings that hang from it, clear of the head
TILT=19; FACE=Rt('Y',-24)      # the key follows the console's slope; the dial leans toward her eye
def arc(name,r0,r1,a,b,h,m,M,n=24): t=np.radians(np.linspace(a,b,n)); V,F=grid(A([np.stack([r*np.cos(t),r*np.sin(t),np.full(n,h)],1) for r in (r0,r1)]),False); mesh(name,[M@Vector(v) for v in V],F,m)
@near(.0003)
def dial(p):
    M=T(*DIAL)@FACE; lathe('dial',[(-.034,.0375),(.0005,.0375),(.0040,.0366),(.0058,.0346),(.0054,.0326),(.0030,.0312),(.0012,.0306)],p['brass'],M@UP,n=64,k=20); lathe('dial_face',[(.0014,.0310),(.0014,.0005)],p['graph'],M@UP,n=48,smooth=False)
    arc('dial_mark',.0262,.0286,120,60,.0019,p['ochre'],M)      # the last quarter: from here it runs dry
    for i in range(13):      # from empty at her left to full at her right, over the top
        g=math.radians(120-20*i); c,s_=math.cos(g),math.sin(g); l=.0070 if i%3==0 else .0036; w=.00095 if i%3==0 else .0006; P=[Vector((c*(.0286-l*e)-s_*w*k,s_*(.0286-l*e)+c*w*k,.0021)) for e,k in ((0,-1),(0,1),(1,1),(1,-1))]; mesh('dial_mark',[M@v for v in P],[(0,1,2,3)],p['shell'])
@near(.0003)
def needle(p): M=T(*DIAL)@FACE; bar([M@Vector((-.0085,0,.0046)),M@Vector((-.0030,0,.0046)),M@Vector((.0262,0,.0040))],[.0019,.0017,.0006],p['shell'],n=8,k=7); lathe('pin',[(.0014,.0058),(.0050,.0056),(.0064,.0044),(.0068,.0005)],p['slate'],M@UP,n=28,k=10)
@near(.0003)
def signs(p):      # what each control does, let into the plate beside it: a lamp with its rays, rings that go out
    d=lambda x,y: Vector((x,y,float(cb.lay(x,y))+THICK+.0002)); x,y=SIGN; r_=.00115; ball('sign',(.0048,.0048,.0009),p['cream'],T(*d(x-.006,y)),n=20)
    for a in (-42,0,42): c,s_=math.cos(math.radians(a)),math.sin(math.radians(a)); tube('sign',[d(x-.006+k*c,y+k*s_) for k in (.0085,.0145)],r_,p['cream'],n=6,k=3,flat=.5)
    ball('sign',(.0019,.0019,.0008),p['cream'],T(*d(x-.008,-y)),n=14)
    for r in (.0065,.0120,.0175): tube('sign',[d(x-.008+r*math.cos(t),-y+r*math.sin(t)) for t in np.linspace(-.80,.80,9)],r_,p['cream'],n=6,k=11,flat=.5)
SIGN=(.594,.066)
def seats(p):
    seat('lever_seat',on(LEVER),.0215,p['brass'],12,1.40); lathe('slot',[(.0008,.0176),(.0004,.0005)],p['graph'],T(*on(LEVER))@Rt('Y',-12)@Matrix.Diagonal((1.40,1,1,1))@UP,n=32,smooth=False)      # a slot, as long as the way it is thrown
    seat('push_seat',on(PUSH),.0400,p['brass'],12); node('ready',lambda: torus('ready',.0338,.0022,p['stat'],T(*on(PUSH,.0030))@Rt('Y',-12)@Rt('Y',90),k=8,n=64)); lathe('slot',[(.0008,.0330),(.0004,.0005)],p['graph'],T(*on(PUSH))@Rt('Y',-12)@UP,n=40,smooth=False)
    seat('key_seat',CALL,.0232,p['brass'],TILT); node('called',lambda: torus('called',.0190,.0013,p['stat'],T(CALL[0],CALL[1],CALL[2]+.0030)@Rt('Y',90-TILT),k=6,n=48))
    cup(p)
def drape(f,at,way,n,step,off):
    """how a cloth lies: from the point `at` it goes along the form f, n steps in the upright plane of `way`, off metres over it"""
    P=[]; x=np.array(at,float); w=np.array(way,float); t=w.copy(); side=np.cross(w,[0,0,1.])
    for i in range(n):
        for _ in range(6): g=np.array([float(f(*(x+d))-f(*(x-d))) for d in np.eye(3)*.003])/.006; g-=side*np.dot(g,side); x=x-g*(float(f(*x))-off)/max(np.dot(g,g),.2)
        P.append(x.copy()); u=g/np.linalg.norm(g); t=t-u*np.dot(t,u); t/=np.linalg.norm(t); x=x+t*step
    return np.array(P)
def home(p):
    """what makes it hers: a blanket over one end of the sofa, a cushion on the other. They lie behind her; before her is only what she needs (Gary: "Mug can go")"""
    far=1 if kit.ERR<.005 else 2 if kit.ERR<.03 else 4; n,step,w=60//far+1,.0250*far,20//far+1; R=[]; f=lambda x,y,z: np.minimum(cb.sofa(x,y,z),cb.sofa_shell(x,y,z))
    for u in np.linspace(-.21,.21,w):      # it lies over the back of the seat, one end before it and one behind
        th=math.radians(127)+u/.86; o=np.array([math.cos(th),math.sin(th),0]); R.append(drape(f,o*(.560+.010*math.sin(u*31))+np.array([0,0,cb.Z0-.075+.012*math.sin(u*23+1)]),o,n,step,.0150+.0045*math.sin(u*40+.6)))
    R=A(R); s=(np.arange(n-1)+.5)*step; s=np.minimum(s,s[-1]+s[0]-s); band=np.where((abs(s-.125)<.025)|(abs(s-.300)<.025),1,np.where(abs(s-.2125)<.0125,2,0))      # woven stripes at both ends
    for k,m in enumerate(('rug','yarn','wool')):
        V,Q=[],[]
        for i in np.flatnonzero(band==k): b=len(V); V+=[*R[:,i],*R[:,i+1]]; Q+=[(b+j,b+j+1,b+j+1+w,b+j+w) for j in range(w-1)]
        mesh('rug',V,Q,p[m])
    th=math.radians(-124); o=Vector((math.cos(th),math.sin(th),0)); n=(o*.93+Vector((0,0,-.36))).normalized(); y=Vector((-o.y,o.x,0)); M=Matrix((n,y,n.cross(y))).transposed().to_4x4(); M.translation=o*.800+Vector((0,0,cb.Z0+.150)); near(.0015)(ball)('pillow',(.060,.165,.135),p['wool'],M@Rt('X',9),e=2.7,n=64)
def charm(p):
    """the thread and its bead, on a small brass crook that stands on the sill: what she finds hangs here. The shell is a part of its own, so that another can take its place (Gary, 28 Dec 2026: "can be replaced with newer shells she picks up along the way")"""
    h=Vector(HOOK); near(.0002)(tube)('thread',[h,h-Vector((0,0,.046))],.0013,p['ochre'],n=5,k=3); near(.0002)(ball)('bead',(.009,.009,.008),p['wood'],T(h.x,h.y,h.z-.048),n=14)
def crook(p): h=Vector(HOOK); near(.0004)(tube)('crook',[(.806,-.508,-.300),(.803,-.506,-.16),(.799,-.501,.02),(.793,-.488,.088),(.783,-.462,.112),h+Vector((.002,-.006,.008)),h+Vector((0,.002,-.003))],.0040,p['brass'],n=14,k=60); near(.0004)(lathe)('crook_foot',[(-.02,.014),(.004,.014),(.008,.011),(.011,.0060),(.012,.0040)],p['brass'],T(.806,-.508,-.279)@UP,n=28,k=12)
def keepsake(p):
    """the first one: a scallop with seven ribs, a wavy rim and two small ears at the hinge"""
    import kit; e_=kit.ERR; kit.ERR=0. if e_<.005 else e_*.2; h=Vector(HOOK); R=[]; f=np.linspace(-1,1,29); rib=np.cos(f*7*math.pi)
    for r,sg in [(r,-1) for r in (.03,.3,.6,.85,1.)]+[(r,1) for r in (.7,.03)]:
        a=f*1.15; e=r*.056*(1+.05*rib*r-.12*np.abs(f)**3); w=.013*math.sqrt(max(1-r*r,0))+(.0032*rib*r if sg<0 else 0); R.append(np.stack([h.x+sg*w*np.ones(29),h.y+np.sin(a)*e,h.z-.060-np.cos(a)*e],1))
    V,F=grid(A(R),False); mesh('scallop',V,F,p['shellpink']); ball('scallop',(.005,.017,.006),p['shellpink'],T(h.x,h.y,h.z-.061),e=3,n=12); kit.ERR=e_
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
def rest(p,k):      # an armrest on its spring: the pad, and the brass rod that slides in the wooden arm
    h=T(cb.DRIVER[0]+cb.REST[0],(1,-1)[k]*cb.REST[1],cb.Z0+cb.REST[2][k]); V,F=RAW['rest'] if 'rest' in RAW else cb.build('rest'); RAW['rest']=V,F; mesh('rest',V[:3],[[0,1,2]],p['linen']).matrix_world=h; lathe('rest_rod',[(-.135,.001),(-.135,.0070),(-.052,.0070),(-.050,.017),(-.036,.021),(-.034,.001)],p['brass'],h@UP,n=20,k=10)
def cabin(p):
    """everything she lives with: sizes and reasons in cabin.py"""
    way=lambda R,z0=-1.7,z1=-.02: lathe('way',[(z0,.001),(z0,R),(z1,R),(z1,.001)],p['slate'],T(-.62,0,0)@Rt('Y',-90),smooth=False,n=64)
    k_=len(OUT); fl=ball('floor',(.86,.86,.03),p['wood'],T(0,0,cb.FLOOR-.03),e=2.4); cut(fl,way(.54))
    form('pilot',p['linen']); form('pilot_shell',p['board']); form('pilot_foot',p['frame']); form('mat_',p['hide']); [node('rest_'+'lr'[k],lambda: rest(p,k)) for k in (0,1)]; form('sofa',p['linen']); form('sofa_base',p['frame']); form('sofa_shell',p['frame']); node('flap',lambda: form('sofa_flap',p['linen']))
    form('dash',p['hide']); form('rail',p['board']); node('compass',lambda: compass(p)); node('charm',lambda: charm(p)); node('keepsake',lambda: keepsake(p)); crook(p); plate(p); node('lever',lambda: lever(p)); node('push',lambda: push(p)); node('call',lambda: call(p)); node('needle',lambda: needle(p)); dial(p); signs(p); near(.0004)(seats)(p); boot(p); home(p);
    q=np.radians(np.linspace(-84,84,57)); d=np.degrees(np.abs(q)); e=cb.smooth(28,62,d); node('line',lambda: tube('lightline',np.stack([(.876+.055*e)*np.cos(q),(.876+.055*e)*np.sin(q),-.335+.075*e],1),.0035,p['stat'],n=6,k=57))      # a thread of light under the sill's edge: at night it draws the cabin
    dx,dy,dz=cb.DRIVER
    for s in (-1,1):
        node('stick_l' if s>0 else 'stick_r',lambda: thrust(p) if s>0 else stick(p)); screen(p) if s>0 else gauge(p)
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
    if only=='ball': return      # build.py BALL=...: the hull stays the one that is there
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
