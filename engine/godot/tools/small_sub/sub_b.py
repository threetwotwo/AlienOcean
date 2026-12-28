"""sub_b.py: the observer, the clear-ball sub of the corporation's mission, unit 03 (look: MISSION_LOOK.md; shared parts: mission_kit.py). x forward, y left, z up, metres; made for adults of 1.55 to 1.90 m. Shape picked by Gary 27 Dec 2026 ("3: Fish tail"): plans/ships/r11/."""
from kit import *
import os, kit, mission_kit as mk, chassis as ch, cabin as cb, gear, wheels as wh
_c=dict(mk.SRGB),dict(mk.KIND),dict(mk.ROUGH)
import importlib.util as iu; _s=iu.spec_from_file_location('atlas_parts',os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','atlas','parts.py')); ap=iu.module_from_spec(_s); _s.loader.exec_module(ap)      # Atlas's jet drives the ship too; his module sets his own colours, the ship keeps the kit's
mk.SRGB.update({k:v for k,v in _c[0].items()}); mk.KIND.update(_c[1]); mk.ROUGH.update(_c[2])
P0=dict(shell='#ebe8e0',low='#c7d1d9',slate='#455463',graph='#1c252e',ti='#8f9ea8',ochre='#eb9e2e',linen='#dfd2ba',wood='#a37d54',stat='#73f7e6',lampc='#fff5db',coat=os.environ.get('COAT','#f2bd1a'),head=os.environ.get('HEADC',os.environ.get('COAT','#f2bd1a')),rib=os.environ.get('RIBC',os.environ.get('COAT','#f2bd1a')),under=os.environ.get('LOWC','#e9e6de'),
    # inside the ball, three things (Gary, 28 Dec 2026: "I prefer the black from the previous cockpit. Now it's too noisy with too many material"): soft black for all that is built (graph), pale cloth where a body rests (linen), the mission's yellow where a hand goes (ochre). bed: what lies behind a display
    bed='#070a0d',shellpink='#e9b7a4',shellpale='#f4e6d2',shellred='#dc9c84')
def pal():
    q=P0; return dict(coat=mat('m_coat',q['coat'],.32,.5),head=mat('m_head',q['head'],.32,.5),rib=mat('m_rib',q['rib'],.32,.5),under=mat('m_under',q['under'],.38,.4),shell=mat('m_shell',q['shell'],.34,.5),low=mat('m_low',q['low'],.42,.3),slate=mat('m_slate',q['slate'],.5,.2),graph=mat('m_graph',q['graph'],.65,0),ti=mat('m_ti',q['ti'],.3,.2,metal=.7),ochre=mat('m_ochre',q['ochre'],.4,.4),linen=mat('m_linen',q['linen'],.9,0),wood=mat('m_wood',q['wood'],.54,.2),bed=mat('m_bed',q['bed'],1.,0),shellpink=mat('m_pink',q['shellpink'],.45,.3),shellpale=mat('m_pale',q['shellpale'],.45,.3),shellred=mat('m_red',q['shellred'],.45,.3),stat=mat('m_stat',q['stat'],.4,0,emit=1.2),lamp=mat('m_lamp',q['lampc'],.3,0,emit=5),line=mat('m_lining','#b9b3a4',.85,0))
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
    for s in (-1,1): lathe('drum_cap',[(.0290*s,.036),(.0330*s,.034),(.0345*s,.028),(.0345*s,.001)],p['graph'],D,n=40,k=14)
    i_=cb.CUP_[1]-cb.GRIP[1]; top=c+Vector((0,-i_,ARM)); loft('arm',[(.040,0,0,.0125,.018,.018,2.6),(.066,-.08*i_,0,.0110,.0160,.0160,2.8),(.092,-.34*i_,0,.0098,.0138,.0138,2.8),(.120,-.70*i_,0,.0092,.0122,.0122,2.8),(.146,-.93*i_,0,.0092,.0116,.0116,2.6),(ARM-.004,-i_,0,.0110,.0125,.0125,2.2)],p['graph'],M=T(*c)@Rt('Y',-90),n=40,k=40)
    G=[top+Vector((-.007,.056,-.009)),top+Vector((-.0025,.030,-.003)),top,top+Vector((-.001,-.026,.001)),top+Vector((-.004,-.052,-.001))]; tube('grip',G,[.0138,.0168,.0182,.0174,.0146],p['ochre'],n=40,k=40)
    for P,Q,r in ((G[0],G[1],.0162),(G[-1],G[-2],.0168)): J=gear.at(P,(P-Q).normalized()); lathe('grip_cap',[(-.008,r-.0024),(-.0065,r-.0004),(-.004,r),(.008,r),(.0125,r-.0022),(.0150,r-.0075),(.0155,.001)],p['graph'],J,n=36,k=20)
@near(.0005)
def stick(p):
    """her right hand: a side stick, as in an aircraft. Round where the palm lies, a shelf under the hand's heel, a hollow for each finger, 10 degrees ahead and 8 inward as a resting hand lies; a rubber boot closes its joint"""
    e=.0165; M=T(*[STICKS[0],-STICKS[1],STICKS[2]])@Rt('Y',10)@Rt('X',-8); S=[(-.074,0,-.001,.010,.010,.010,2),(-.071,0,-.002,.0205,.0225,.0250,2.1),(-.064,0,-.002,.0215,.0225,.0275,2.1),(-.055,0,0,.0175,.0170,.0195,2.1)]
    for z,w,f in ((-.044,.0158,.0148),(-.034,.0162,.0170),(-.024,.0162,.0150),(-.013,.0164,.0174),(-.003,.0162,.0152),(.008,.0164,.0174),(.018,.0162,.0152),(.029,.0166,.0172)): S.append((z,0,0,w,.0172,f,2.05))      # half widths: to the side, toward her, ahead
    S+=[(.042,0,.001,.0185,.0205,.0170,2.2),(.053,0,.002,.0190,.0225,.0165,2.3),(.062,0,.002,.0170,.0205,.0140,2.3),(.0675,0,.002,.0110,.0130,.0090,2.2),(.069,0,.002,.002,.002,.002,2)]
    loft('grip',S,p['ochre'],M=M@Rt('Y',-90),n=56,k=110); ball('thumb',(.0085,.0085,.0040),p['stat'],M@T(-.007,0,.0655)@Rt('Y',-14),n=32); lathe('thumb_ring',[(-.004,.0112),(.0010,.0112),(.0024,.0100),(.0010,.0088)],p['graph'],M@T(-.007,0,.0655)@Rt('Y',-14)@UP,n=36,k=12)
    b=Vector(STICK_R); g=M@Vector((0,0,-.070)); tube('rod',[b,b+Vector((0,0,.045)),b.lerp(g,.52),g-(M.to_3x3()@Vector((0,0,.030))),g],[.0095,.0095,.0095,.0100,.0105],p['graph'],n=20,k=18)
@near(.0005)
def boot(p):      # stays where it is, on the cup: its folds give as the stick leans
    b=Vector(STICK_R); lathe('stick_boot',[(-.03,.0387),(.000,.0387),(.008,.0365),(.0115,.0315),(.0150,.0306),(.0200,.0261),(.0225,.0216),(.0265,.0212),(.0310,.0185),(.0335,.0150),(.0385,.0148),(.0430,.0105)],p['graph'],T(*b)@UP,n=56,k=70); lathe('stick_ring',[(-.010,.0428),(.001,.0428),(.0050,.0410),(.0052,.0383),(.0030,.0369)],p['graph'],T(*b)@UP,n=64,k=16)
STICKS=(cb.DRIVER[0]+cb.GRIP[0],cb.GRIP[1],cb.DRIVER[2]+cb.GRIP[2])
def frame(s=1):      # a display's own axes at its middle: x away from her eye, y sideways, z up (s: 1 left, -1 right)
    at=Vector((cb.SCREEN[0],cb.SCREEN[1]*s,cb.SCREEN[2])); X,Y,Z=[Vector(q) for q in cb.facing(at,cb.EYE)]; M=Matrix((X,Y,Z)).transposed().to_4x4(); M.translation=at; return M
def screen(p): ball('screen',(.004,cb.SCR[0]+.004,cb.SCR[1]+.004),p['bed'],frame()@T(.012,0,0),e=9)      # the plate the left picture shines on, sunk under the lid of its case (cabin.py side)
UP=Rt('Y',-90)      # a turned part stands upright
KEY_R=.0205; TRAVEL=.0045
def key_at(k):      # where a key lies in the roll: x out of it, z up the slope
    P,N=cb.face(*cb.KEYS[k]); x=Vector(N).normalized(); z=(Vector((0,0,1))-x*x.z).normalized(); M=Matrix((x,z.cross(x),z)).transposed().to_4x4(); M.translation=Vector(P); return M
KEY={k:key_at(k) for k in cb.KEYS}
@near(.00025)
def key(p,k):
    """one key for everything: round, a hand's middle finger wide, hollowed a little so that a fingertip finds it; black in the yellow what it does"""
    M=KEY[k]; r=KEY_R; f=lambda x,y: M@Vector((.0091-.06*(x*x+y*y)*0,x,y)); lathe('key',[(-.012,r),(.0052,r),(.0080,r-.0022),(.0092,r-.0055),(.0088,r-.0100),(.0084,.0005)],p['ochre'],M,n=56,k=20)
    line=lambda P,w=.00115: tube('key_sign',[f(*q) for q in P],w,p['graph'],n=6,k=max(3,len(P)),flat=.55); dot=lambda x,y,a,b: ball('key_sign',(.0010,a,b),p['graph'],M@T(.0087,x,y),n=20); ring=lambda x,y,q,a,b,n=11: [(x+q*math.cos(t),y+q*math.sin(t)) for t in np.radians(np.linspace(a,b,n))]
    if k=='call': dot(0,.0030,.0050,.0037); [line([(s*.0042,.0048),(s*.0086,.0050),(s*.0100,.0010),(s*.0084,-.0062)],.0013) for s in (-1,1)]      # Atlas: his head, and the two wings that hang from it
    if k=='lamps': dot(-.0060,0,.0037,.0037); [line([(-.0060+q*math.cos(t),q*math.sin(t)) for q in (.0068,.0148)]) for t in (-.62,0,.62)]      # a lamp and its rays
    if k=='sonar': dot(0,-.0070,.0023,.0023); [line(ring(0,-.0070,q,42,138)) for q in (.0070,.0125)]      # rings that go out
    if k=='watch': line([(-.0108,-.0040),(.0108,-.0040)]); line(ring(0,-.0040,.0062,0,180)); [line([(q*math.cos(t),-.0040+q*math.sin(t)) for q in (.0095,.0130)]) for t in (.60,1.571,2.542)]      # the quiet watch: the sun half under the edge of the sea
@near(.0004)
def key_seat(p,k):      # a soft lip out of the roll, and the thread of light that says "on"
    r=KEY_R; lathe('key_seat',[(-.010,r+.0068),(.0006,r+.0068),(.0022,r+.0052),(.0018,r+.0026),(-.006,r+.0014)],p['graph'],KEY[k],n=56,k=16); node('on_'+k,lambda: torus('on_'+k,r+.0042,.0010,p['stat'],KEY[k]@T(.0021,0,0),k=6,n=56))
_h=cb.face(-cb.SCR[0]-.012,1,cb.SCR[1]-.020)[0]; HOOK=tuple(_h+np.array([-.035,-.070,.030]))      # where the keepsake hangs: before the upper inner corner of the left display, as it always did; nothing in reach of its swing
def charm(p):
    """the thread and its bead, on a thin arm that grows out of the display's case: what she finds hangs here. The shell is a part of its own, so that another can take its place (Gary, 28 Dec 2026: "can be replaced with newer shells she picks up along the way")"""
    h=Vector(HOOK); near(.0002)(tube)('thread',[h,h-Vector((0,0,.046))],.0009,p['linen'],n=5,k=3); near(.0002)(ball)('bead',(.0065,.0065,.0060),p['ochre'],T(h.x,h.y,h.z-.048),n=14)
@near(.0003)
def crook(p):
    P,N=[Vector(q) for q in cb.face(-cb.SCR[0]-.012,1,cb.SCR[1]-.020)]; h=Vector(HOOK); tube('crook',[P-N*.012,P+Vector((-.009,-.018,.022)),h+Vector((.009,.018,.007)),h+Vector((0,.001,0))],[.0042,.0034,.0023,.0016],p['graph'],n=14,k=40)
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
    for n in ('pilot_shell','pilot_foot','mat_','sofa_base','sofa_shell','dash'): form(n,p['graph'])
    for k in (0,1): node('rest_'+'lr'[k],lambda: rest(p,k))
    node('flap',lambda: form('sofa_flap',p['linen'])); node('charm',lambda: charm(p)); node('keepsake',lambda: keepsake(p)); crook(p); boot(p); screen(p)
    for k in KEY: node('key_'+k,lambda: key(p,k)); key_seat(p,k)
    node('line',lambda: tube('lightline',cb.thread(),.0032,p['stat'],n=6,k=90))      # one thread of light under the base's edge: it glows warm on the side where rock is near, so that she need not look at a display for it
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
