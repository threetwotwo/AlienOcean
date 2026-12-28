"""sub_b.py: the observer, the clear-ball sub of the corporation's mission, unit 03 (look: MISSION_LOOK.md; shared parts: mission_kit.py). x forward, y left, z up, metres; made for adults of 1.55 to 1.90 m. Shape picked by Gary 27 Dec 2026 ("3: Fish tail"): plans/ships/r11/."""
from kit import *
import os, kit, mission_kit as mk, chassis as ch, cabin as cb, gear, wheels as wh
_c=dict(mk.SRGB),dict(mk.KIND),dict(mk.ROUGH)
import importlib.util as iu; _s=iu.spec_from_file_location('atlas_parts',os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','atlas','parts.py')); ap=iu.module_from_spec(_s); _s.loader.exec_module(ap)      # Atlas's jet drives the ship too; his module sets his own colours, the ship keeps the kit's
mk.SRGB.update({k:v for k,v in _c[0].items()}); mk.KIND.update(_c[1]); mk.ROUGH.update(_c[2])
P0=dict(shell='#ebe8e0',low='#c7d1d9',slate='#455463',graph='#1c252e',ti='#8f9ea8',ochre='#eb9e2e',linen='#dfd2ba',wood='#a37d54',stat='#73f7e6',pink='#e9b7a4',lampc='#fff5db',coat=os.environ.get('COAT','#f2bd1a'),head=os.environ.get('HEADC',os.environ.get('COAT','#f2bd1a')),rib=os.environ.get('RIBC',os.environ.get('COAT','#f2bd1a')),under=os.environ.get('LOWC','#e9e6de'))
def pal():
    q=P0; return dict(coat=mat('m_coat',q['coat'],.32,.5),head=mat('m_head',q['head'],.32,.5),rib=mat('m_rib',q['rib'],.32,.5),under=mat('m_under',q['under'],.38,.4),shell=mat('m_shell',q['shell'],.34,.5),low=mat('m_low',q['low'],.42,.3),slate=mat('m_slate',q['slate'],.5,.2),graph=mat('m_graph',q['graph'],.65,0),ti=mat('m_ti',q['ti'],.3,.2,metal=.7),ochre=mat('m_ochre',q['ochre'],.4,.4),linen=mat('m_linen',q['linen'],.9,0),wood=mat('m_wood',q['wood'],.5,.2),shellpink=mat('m_pink',q['pink'],.45,.3),stat=mat('m_stat',q['stat'],.4,0,emit=1.2),lamp=mat('m_lamp',q['lampc'],.3,0,emit=5),line=mat('m_lining','#b9b3a4',.85,0))
def V3(M,v): return M@Vector(v)
def bar(P,r,m,**k): return tube('bar',P,r,m,**k)
def person(M,h,m):
    """a plain grown-up of height h, seated, for size only (hip at the origin)"""
    k=h/1.75
    for s in (-1,1):
        tube('p',[(0,.09*s,0),(.22,.10*s,.03),(.44,.11*s,.0)],[.085*k,.075*k,.055*k],m,M,n=20); tube('p',[(.44*k,.11*s,.0),(.47*k,.11*s,-.2),(.45*k,.11*s,-.40*k)],[.055*k,.055*k,.04*k],m,M,n=20); ball('p',(.13,.045,.035),m,M@T(.50*k,.11*s,-.43*k),e=2.4)
        tube('p',[(-.05,.19*k*s,.50*k),(.02,.25*k*s,.30*k),(.10,.24*k*s,.22*k)],[.055*k,.05*k,.042*k],m,M,n=20); tube('p',[(.10,.24*k*s,.22*k),(.24,.20*s,.18),(.36,.16*s,.10)],[.042*k,.036*k,.03*k],m,M,n=20); ball('p',(.055,.04,.035),m,M@T(.38,.16*s,.10))
    loft('p',[(-.02,0,0,.17*k,.12*k,.12*k,2.4),(.12*k,0,0,.155*k,.11*k,.11*k,2.4),(.30*k,0,0,.17*k,.12*k,.12*k,2.3),(.46*k,0,0,.19*k,.11*k,.11*k,2.3),(.54*k,0,0,.12*k,.08*k,.08*k,2),(.58*k,0,0,.06*k,.06*k,.06*k,2),(.66*k,0,0,.055*k,.055*k,.055*k,2)],m,M=M@Rt('Y',-90)@Rt('Y',4),n=40,k=60); ball('p',(.105*k,.082*k,.125*k),m,M@T(.0,0,.77*k),e=2.1)
def grip(at,s,p):
    """a side stick for one hand: 33 mm thick (a child's hand and a grown-up's both close round it) with a hollow for each finger, a flare that carries the heel of the hand, 10 degrees forward and 8 inward as a resting hand lies; a light under the thumb"""
    import kit; e=kit.ERR; kit.ERR=e*.1      # the finger hollows are under 2 mm deep and she sees them from half a metre
    M=T(at[0],at[1]*s,at[2])@Rt('Y',10)@Rt('X',8*s); lathe('grip',[(-.074,.001),(-.074,.0238),(-.064,.0254),(-.054,.0189),(-.043,.0152),(-.031,.0168),(-.020,.0152),(-.008,.0168),(.004,.0152),(.016,.0172),(.028,.0160),(.042,.0193),(.054,.0184),(.062,.0115),(.063,.001)],p['ochre'],M@Rt('Y',-90),n=40,k=14); kit.ERR=e
    ball('thumb',(.010,.010,.006),p['stat'],M@T(-.006,0,.063),e=2.2); bar([(at[0]-.045,at[1]*s,at[2]-.075),(at[0]-.012,at[1]*s,at[2]-.072)],[.026,.020],p['ti'],n=8,k=12)
def screen(s,p,w=.180,h=.107):
    """the plate a screen shines on, sunk under the hood of the sill (cabin.py dash), square to the driver's eye"""
    at=Vector((cb.SCREEN[0],cb.SCREEN[1]*s,cb.SCREEN[2])); X,Y,Z=[Vector(q) for q in cb.facing(at,cb.EYE)]; M=Matrix((X,Y,Z)).transposed().to_4x4(); M.translation=at; ball('screen',(.010,w,h),p['graph'],M@T(-.002,0,0),e=9)
GAUGE=(cb.SCREEN[0],-cb.SCREEN[1],cb.SCREEN[2])
def gauge(p):
    """the depth gauge: a heavy rim with a grip-milled edge, two needles on one pin. The long pale one is the sub, the short ochre one is the ground under it: when they meet, it touches. Face and figures: adapters/godot/cockpit.gd"""
    at=Vector(GAUGE); X,Y,Z=[Vector(q) for q in cb.facing(at,cb.EYE)]; M=Matrix((-X,-Y,Z)).transposed().to_4x4(); M.translation=at; R=cb.GAUGE      # its x looks at her eye
    lathe('rim',[(-.004,R+.012),(.012,R+.013),(.018,R+.009),(.019,R+.002),(.014,R-.004),(.003,R-.006)],p['ti'],M,n=60,k=12)
    e_=kit.ERR; kit.ERR=.0008 if e_<.005 else e_
    node('ground',lambda: (bar([M@Vector((.0100,0,-.018)),M@Vector((.0100,0,.040)),M@Vector((.0100,0,.066))],[.0052,.0040,.0016],p['ochre'],n=6,k=3))); node('deep',lambda: (bar([M@Vector((.0140,0,-.026)),M@Vector((.0140,0,.060)),M@Vector((.0140,0,.088))],[.0046,.0032,.0012],p['shell'],n=6,k=3),lathe('pin',[(.006,.0095),(.0165,.0095),(.0185,.007),(.0190,.001)],p['ti'],M,n=20,k=6))); kit.ERR=e_
CUP=(.785,0.,-.104); CR=.060; HOOK=(.845,.108,.092)      # the floating compass; where the keepsake hangs
def compass(p):
    """a ball that floats level and keeps to the north while the sub turns round it: read at the near side, so the letter there is the way ahead"""
    import kit; e_=kit.ERR; kit.ERR=.0012 if e_<.005 else e_; M=T(*CUP); ball('compass_ball',(CR,CR,CR),p['shell'],M,n=36); torus('compass_line',CR*.985,.0022,p['graph'],M@T(0,0,-.012)@Rt('Y',90),k=6,n=36)
    for i,(t,m) in enumerate((('N','ochre'),('E','graph'),('S','graph'),('W','graph'))):
        f=math.radians(180-90*i); d=Vector((math.cos(f)*.83,math.sin(f)*.83,.56)); letter(t,Vector(CUP),d,.052,p[m])
    for i in range(24):
        f=math.radians(15*i); 
        if i%6: d=Vector((math.cos(f)*.94,math.sin(f)*.94,.34)); u=d.cross(Vector((0,0,1))).normalized(); o=Vector(CUP)+d*CR; bar([o-Vector((0,0,.006 if i%3 else .011)),o+Vector((0,0,.006 if i%3 else .011))],.0020,p['graph'],n=4,k=2)
    kit.ERR=e_
def letter(t,o,d,size,m):
    Z=d.normalized(); Y=Vector((0,0,1)); Y=(Y-Z*Y.dot(Z)).normalized(); X=Y.cross(Z); c=bpy.data.curves.new('cl','FONT'); c.body=t; c.size=size; c.offset=.0012; c.align_x='CENTER'; c.align_y='CENTER'; c.resolution_u=2; q=bpy.data.objects.new('cl',c); bpy.context.collection.objects.link(q); bpy.context.view_layer.update()
    me=bpy.data.meshes.new_from_object(q.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(q); V=[]
    for v in me.vertices: V.append(o+(Z*CR+X*v.co.x+Y*v.co.y).normalized()*(CR+.0012))
    mesh('cl',V,[tuple(q.vertices) for q in me.polygons],m)
LEVER=(.640,.072,-.158); PUSH=(.640,-.072,-.158); DIAL=(.652,0.,-.142); CALL=(.586,0.,-.1625); STICK=[cb.DRIVER[i]+cb.GRIP[i] for i in range(3)]; STICK[2]-=.080      # what moves on the console and turns about these points
def lever(p):      # the lamps: a thumb-thick lever that is thrown from one side to the other; the ball at its end is what she touches
    M=T(*LEVER); bar([(LEVER[0],LEVER[1],LEVER[2]-.006),(LEVER[0],LEVER[1],LEVER[2]+.050)],[.0075,.0060],p['ti'],n=12,k=4); ball('knob',(.0165,.0165,.0150),p['ochre'],M@T(0,0,.060),n=26)
def push(p): lathe('push',[(-.020,.017),(.012,.017),(.014,.0285),(.022,.0290),(.0275,.025),(.0295,.013),(.0290,.001)],p['ochre'],T(*PUSH)@Rt('Y',-90),n=36,k=26)      # the sonar: a mushroom as wide as two of her fingers
def call(p):      # Atlas: a flat pale key a finger wide with him on it, round, his two wings hanging; pressed, it calls him to the lid (Gary 26 Dec 2026: he is the ship's eyes)
    x,y,z=CALL; M=T(x,y,z)@Rt('Y',-19); lathe('key',[(-.012,.0165),(.0045,.0165),(.0068,.0145),(.0072,.0125),(.0066,.0110),(.0066,.0005)],p['shell'],M@Rt('Y',-90),n=32,k=14); u=.0072
    ball('key_sign',(.0062,.0058,.0014),p['graph'],M@T(-.0010,0,u),n=18); ball('key_eye',(.0025,.0025,.0012),p['ochre'],M@T(-.0008,0,u+.0007),n=12)      # his head with the one eye
    for s in (-1,1): bar([M@Vector((.0044,.0026*s,u)),M@Vector((.0078,.0062*s,u)),M@Vector((.0052,.0102*s,u)),M@Vector((-.0040,.0112*s,u))],[.0011,.0014,.0018,.0010],p['graph'],n=6,k=9)      # and the wings that hang from it, clear of the head
FACE=Rt('Y',-24)      # the dial leans toward her eye
def dial(p):
    import kit; e_=kit.ERR; kit.ERR=.0008 if e_<.005 else e_; M=T(*DIAL)@FACE; lathe('dial',[(-.030,.036),(.004,.036),(.0065,.033),(.0065,.0315),(.002,.031),(.002,.001)],p['ti'],M@Rt('Y',-90),n=40,smooth=False); lathe('dial_face',[(.0024,.0305),(.0025,.001)],p['graph'],M@Rt('Y',-90),n=36,smooth=False)
    for i in range(9):      # from empty at her left to full at her right, over the top
        g=math.radians(120-30*i); c,s_=math.cos(g),math.sin(g); long_=i%4==0; bar([M@Vector((c*(.0205 if long_ else .0235),s_*(.0205 if long_ else .0235),.0030)),M@Vector((c*.0285,s_*.0285,.0030))],.0014 if i>2 else .0020,p['ochre' if i<=2 else 'shell'],n=5,k=2)
    kit.ERR=e_
def needle(p): import kit; e_=kit.ERR; kit.ERR=.0008 if e_<.005 else e_; M=T(*DIAL)@FACE; bar([M@Vector((-.006,0,.0048)),M@Vector((.0255,0,.0048))],[.0030,.0014],p['shell'],n=6,k=2); ball('pin',(.0048,.0048,.0026),p['ti'],M@T(0,0,.0045),n=14); kit.ERR=e_
def signs(p):      # what each control does, raised in the console beside it: a lamp with its rays, rings that go out
    import kit; e_=kit.ERR; kit.ERR=.0008 if e_<.005 else e_; z=lambda x: np.interp(x,[q[0] for q in cb.TOP],[q[1] for q in cb.TOP])+.0008
    x,y=.590,.072; ball('sign',(.0055,.0055,.0016),p['shell'],T(x-.006,y,z(x-.006)),n=14)
    for a in (-38,0,38): c,s_=math.cos(math.radians(a)),math.sin(math.radians(a)); bar([(x+.004*c,y+.011*s_,z(x)),(x+.004+.010*c,y+.020*s_,z(x+.01))],.0013,p['shell'],n=5,k=2)
    for r in (.006,.0125,.019): bar([(x-.010+r*math.cos(t),-y+r*math.sin(t),z(x-.010+r*math.cos(t))) for t in np.linspace(-.85,.85,7)],.0013,p['shell'],n=5,k=7)
    kit.ERR=e_
def charm(p):
    """what the child found and hung up: a scallop on a thread; it swings with the sub"""
    import kit; e_=kit.ERR; kit.ERR=0. if e_<.005 else e_*.2; h=Vector(HOOK); bar([h,h-Vector((0,0,.046))],.0013,p['ochre'],n=5,k=3); ball('bead',(.009,.009,.008),p['wood'],T(h.x,h.y,h.z-.048),n=14); R=[]; f=np.linspace(-1,1,29); rib=np.cos(f*7*math.pi)      # seven ribs, a scalloped rim, two small ears at the hinge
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
def build():
    """03 "Observer": one arch grown from a deep low body holds the clear ball at its widest point; lamps and engines turn on one axle at her lap; a short tail steers"""
    p=pal(); k_=len(OUT); c=Vector(ch.PORT); J=gear.at((0,0,0),c); a0=math.asin(ch.PORT_R/ch.R); a=np.linspace(a0,math.pi,90); lathe('window',np.stack([ch.R*np.cos(a),ch.R*np.sin(a)],1),glass(),J,n=84,k=90)
    # the round way in, let into the ball: a metal seat in the glass, a lid that the water presses shut (node plug, swings down on its hinge behind)
    r=ch.PORT_R; s_=lambda q,off=0.: math.sqrt((ch.R+off)**2-q*q); spun('seat',[(s_(r)-.110,r-.012),(s_(r)-.110,r+.030),(s_(r+.03)-.095,r+.034),(s_(r+.03)+.004,r+.034),(s_(r)+.006,r+.010),(s_(r)+.004,r-.004),(s_(r)-.105,r-.012)],p['slate'],J,n=56,smooth=False)
    room(k_); k_=len(OUT)
    def plug():
        q=np.linspace(.146,r-.012,7); spun('plug',[(ch.R-.072,.001),(ch.R-.072,.126),(ch.R-.064,.134),(s_(.140)-.006,.137)]+[(s_(v)+.002,v) for v in q]+[(s_(r-.012)-.055,r-.014),(s_(r-.012)-.070,r-.03),(ch.R-.118,.185),(ch.R-.128,.165),(ch.R-.128,.001)],p['under'],J,n=56,smooth=False); torus('plug_seal',r-.012,.010,p['ochre'],J@T(s_(r-.012)-.022,0,0),k=8,n=56)
        for k in range(8): a_=math.radians(45*k+22.5); gear.bolt(c*(s_(r-.06)-.007)+(J.to_3x3()@Vector((0,math.cos(a_),math.sin(a_))))*(r-.06),c,p['ti'],.011)
        e_=c.cross(Vector((0,1,0))); e_=e_ if e_.x>0 else -e_
        for y in (-.085,.085): bar([HINGE+Vector((0,y,0)),HINGE+Vector((0,y,0))-e_*.050+c*-.004,HINGE+Vector((0,y,0))-e_*.115+c*-.010],.012,p['ti'],n=9,k=8)      # two hinge arms, their pin on the ball's seat
        for z,o,w in ((ch.R-.072,1,.100),(ch.R-.128,-1,.115)): J2=gear.at(c*z,c*o); torus('plug_wheel',w,.013,p['ochre'],J2@T(.052,0,0),k=8,n=36); [bar([J2@Vector((.052,w*math.cos(t),w*math.sin(t))),J2@Vector((.048,0,0))],.009,p['ti'],n=7,k=3) for t in (0,2.0944,4.1888)]; lathe('plug_hub',[(-.004,.036),(.030,.034),(.056,.026),(.060,.018),(.060,.001)],p['ti'],J2,n=24,smooth=False)      # a hand wheel on both sides, 20 and 23 cm across: it opens from without and within. The outer one lies in a dish, so that nothing stands out of the ball: it has to turn right round in the hull
    node('plug',plug)
    node('room',lambda: bar([HINGE+Vector((0,-.125,0)),HINGE+Vector((0,.125,0))],.0085,p['slate'],n=5,k=10))
    for n,m in (('chassis','slate'),('cover_top','coat'),('cover_low','under'),('cover_rib','rib'),('cover_lid','coat'),('cowl','coat'),('lampshell','coat'),('tail_root','coat'),('fan','graph'),('boot','graph')): form(n,p[m])
    gear.details(p); node('lid',lambda: gear.lid_bar(p)); ring=lambda: torus('door',ch.PORT_R+.026,.0135,p['ochre'],J@T(math.sqrt((ch.R-.008)**2-(ch.PORT_R+.026)**2),0,0),n=72,k=10); node('room',ring)      # it glows when she may come in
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
    way=lambda R,z0=-1.7,z1=-.02: lathe('way',[(z0,.001),(z0,R),(z1,R),(z1,.001)],p['slate'],T(-.62,0,0)@Rt('Y',-90),smooth=False,n=64)
    k_=len(OUT); fl=ball('floor',(.86,.86,.03),p['wood'],T(0,0,cb.FLOOR-.03),e=2.4); cut(fl,way(.54))
    # the cabin: sizes and reasons in cabin.py
    form('pilot',p['linen']); form('pilot_shell',p['slate']); form('sofa',p['linen']); form('sofa_base',p['slate']); form('sofa_shell',p['slate']); node('flap',lambda: form('sofa_flap',p['linen']))
    form('dash',p['graph']); node('compass',lambda: compass(p)); node('charm',lambda: charm(p)); e_=kit.ERR; kit.ERR=.0010 if e_<.005 else e_; node('lever',lambda: lever(p)); node('push',lambda: push(p)); node('call',lambda: call(p)); node('called',lambda: torus('called',.0200,.0020,p['stat'],T(CALL[0],CALL[1],CALL[2]+.0045)@Rt('Y',90-19),k=6,n=32)); lathe('key_seat',[(-.02,.0225),(.0030,.0225),(.0050,.0205),(.0030,.0172)],p['slate'],T(*CALL)@Rt('Y',-90-19),n=32,k=10); node('needle',lambda: needle(p)); dial(p); signs(p); lathe('lever_seat',[(-.02,.030),(.002,.030),(.006,.026),(.004,.012)],p['slate'],T(*LEVER)@Rt('Y',-90),n=32,k=12); lathe('push_seat',[(-.02,.040),(.004,.040),(.008,.036),(.004,.034)],p['slate'],T(*PUSH)@Rt('Y',-90),n=36,k=12); node('ready',lambda: torus('ready',.0375,.0026,p['stat'],T(PUSH[0],PUSH[1],PUSH[2]+.0085)@Rt('Y',90),k=6,n=36)); kit.ERR=e_; torus('compass_cup',.063,.010,p['slate'],T(CUP[0],0,CUP[2]-.030)@Rt('Y',90),k=8,n=40); bar([(HOOK[0]+.02,HOOK[1]+.075,HOOK[2]+.012),(HOOK[0]+.01,HOOK[1]+.03,HOOK[2]+.014),(HOOK[0],HOOK[1],HOOK[2]+.003)],.0035,p['ti'],n=8,k=8)
    q=np.radians(np.linspace(-84,84,57)); d=np.degrees(np.abs(q)); e=cb.smooth(28,62,d); node('line',lambda: tube('lightline',np.stack([(.876+.055*e)*np.cos(q),(.876+.055*e)*np.sin(q),-.335+.075*e],1),.0035,p['stat'],n=6,k=57))      # a thread of light under the sill's edge: at night it draws the cabin
    dx,dy,dz=cb.DRIVER
    for s in (-1,1):
        node('stick_l' if s>0 else 'stick_r',lambda: grip((dx+cb.GRIP[0],cb.GRIP[1],dz+cb.GRIP[2]),s,p)); screen(s,p) if s>0 else gauge(p)
        ball('pedal',(.075,.055,.010),p['graph'],T(.70,.115*s,cb.FLOOR+.045)@Rt('Y',-24),e=4)      # a slope for the feet
        han((dx-.215,.250*s,-.30),(dx-.262,.215*s,-.10),(-.075,.030*s,0),.015)      # on the back of the driver's seat: to pull up on out of the way in, and for who sits behind
    room(k_)      # everything from the floor to here rides in the ball
