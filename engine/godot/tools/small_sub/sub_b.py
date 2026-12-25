"""sub_b.py: "Crown", the clear-ball sub of the corporation's mission, unit 03 (look: MISSION_LOOK.md; shared parts: mission_kit.py). x forward, y left, z up, metres; made for adults of 1.55 to 1.90 m. Silhouette picked by Gary 25 Dec 2026: plans/ships/small_sub_silhouettes_2.jpg."""
from kit import *
import kit, mission_kit as mk
P0=dict(shell='#ebe8e0',low='#c7d1d9',slate='#455463',graph='#1c252e',ti='#8f9ea8',ochre='#eb9e2e',linen='#dfd2ba',wood='#a37d54',stat='#73f7e6',lampc='#fff5db')
def pal():
    q=P0; return dict(shell=mat('m_shell',q['shell'],.34,.5),low=mat('m_low',q['low'],.42,.3),slate=mat('m_slate',q['slate'],.5,.2),graph=mat('m_graph',q['graph'],.65,0),ti=mat('m_ti',q['ti'],.3,.2,metal=.7),ochre=mat('m_ochre',q['ochre'],.4,.4),linen=mat('m_linen',q['linen'],.9,0),wood=mat('m_wood',q['wood'],.5,.2),stat=mat('m_stat',q['stat'],.4,0,emit=1.2),lamp=mat('m_lamp',q['lampc'],.3,0,emit=5),line=mat('m_lining','#b9b3a4',.85,0))
def V3(M,v): return M@Vector(v)
def bar(P,r,m,**k): return tube('bar',P,r,m,**k)
def person(M,h,m):
    """a plain grown-up of height h, seated, for size only (hip at the origin)"""
    k=h/1.75
    for s in (-1,1):
        tube('p',[(0,.09*s,0),(.22,.10*s,.03),(.44,.11*s,.0)],[.085*k,.075*k,.055*k],m,M,n=20); tube('p',[(.44*k,.11*s,.0),(.47*k,.11*s,-.2),(.45*k,.11*s,-.40*k)],[.055*k,.055*k,.04*k],m,M,n=20); ball('p',(.13,.045,.035),m,M@T(.50*k,.11*s,-.43*k),e=2.4)
        tube('p',[(-.05,.19*k*s,.50*k),(.02,.25*k*s,.30*k),(.10,.24*k*s,.22*k)],[.055*k,.05*k,.042*k],m,M,n=20); tube('p',[(.10,.24*k*s,.22*k),(.24,.20*s,.18),(.36,.16*s,.10)],[.042*k,.036*k,.03*k],m,M,n=20); ball('p',(.055,.04,.035),m,M@T(.38,.16*s,.10))
    loft('p',[(-.02,0,0,.17*k,.12*k,.12*k,2.4),(.12*k,0,0,.155*k,.11*k,.11*k,2.4),(.30*k,0,0,.17*k,.12*k,.12*k,2.3),(.46*k,0,0,.19*k,.11*k,.11*k,2.3),(.54*k,0,0,.12*k,.08*k,.08*k,2),(.58*k,0,0,.06*k,.06*k,.06*k,2),(.66*k,0,0,.055*k,.055*k,.055*k,2)],m,M=M@Rt('Y',-90)@Rt('Y',4),n=40,k=60); ball('p',(.105*k,.082*k,.125*k),m,M@T(.0,0,.77*k),e=2.1)
def seat(M,p):
    ball('seat',(.27,.24,.065),p['linen'],M@T(.12,0,-.155),e=3.4); ball('seat_pan',(.29,.26,.05),p['slate'],M@T(.11,0,-.215),e=4); ball('seat_back',(.065,.21,.20),p['linen'],M@T(-.20,0,.03)@Rt('Y',-9),e=3.4); ball('seat_shell',(.055,.235,.225),p['slate'],M@T(-.25,0,.03)@Rt('Y',-9),e=3.6); bar([(.08,0,-.22),(.08,0,-.50)],.055,p['ti'],M=M,k=8)
def post(M,p):      # the controls: a side stick beside each thigh, clear of the knees, with an ochre grip
    for s in (-1,1): bar([(.10,.27*s,-.21),(.26,.265*s,-.19),(.36,.25*s,-.12),(.375,.245*s,.02)],.018,p['ti'],M=M,k=24); bar([(.372,.245*s,.02),(.355,.24*s,.15)],[.024,.027],p['ochre'],M=M,n=16,k=12)
def panel(M,w,p):      # a low console with two quiet screens
    tube('desk',[(-.10,-w,-.02),(.10,-w*.6,0),(.16,0,.0),(.10,w*.6,0),(-.10,w,-.02)],.07,p['slate'],M,flat=.8)
    for y in (-.38,.38): o=ball('screen',(.012,.135,.075),p['stat'],M@T(.045,y,.085)@Rt('Z',-y*30)@Rt('Y',-28),e=6); ball('screen_back',(.02,.155,.095),p['graph'],M@T(.062,y,.085)@Rt('Z',-y*30)@Rt('Y',-28),e=6)
def parts(f):      # shared parts of the mission kit; they arrive in their own colours
    k=set(bpy.data.objects); f(); 
    for o in bpy.data.objects:
        if o not in k: OUT.append(o)
def thr(at,d,R): parts(lambda: mk.thruster(None,at,d,R))
def lam(at,d,R): parts(lambda: mk.lamp(None,at,d,R))
def eye(at,R,rot): parts(lambda: mk.eye(None,at,R,tuple(math.radians(q) for q in rot)))
def han(a,b,out,r=.018): parts(lambda: mk.handle(None,a,b,out,r))
def node(name,f):      # a part that moves on its own in the game: everything f makes belongs to it
    k=len(OUT); f(); [o.__setitem__('node',name) for o in OUT[k:]]
import chassis as ch
EYE=(0.,1.215,-.50)      # the eye's middle in the game's axes, for build.py
def form(name,m): V,F=ch.build(name); return mesh(name,V,F,m)
def number(txt,at,d,size,m,form='cover_top',up=(0,0,1)):
    """raised figures that lie on the form: written on a plane before it, then every point goes along d until it touches"""
    Z=-Vector(d).normalized(); Y=Vector(up); Y=(Y-Z*Y.dot(Z)).normalized(); X=Y.cross(Z); M=Matrix((X,Y,Z)).transposed().to_4x4(); M.translation=Vector(at)
    c=bpy.data.curves.new('nr','FONT'); c.body=txt; c.size=size; c.align_x='CENTER'; c.align_y='CENTER'; c.resolution_u=3; o=bpy.data.objects.new('nr',c); bpy.context.collection.objects.link(o); bpy.context.view_layer.update(); me=bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(o)
    import bmesh; b=bmesh.new(); b.from_mesh(me); [bmesh.ops.bisect_plane(b,geom=b.verts[:]+b.edges[:]+b.faces[:],plane_co=(x,0,0),plane_no=(1,0,0)) for x in np.arange(-size,size,size*.09)]; bmesh.ops.triangulate(b,faces=b.faces); b.to_mesh(me); b.free()
    V=ch.onto(form,[M@v.co for v in me.vertices],-Z,.0035); mesh('nr',V,[tuple(q.vertices) for q in me.polygons],m)
def rotor(p,s):
    """a main rotor in its tilting ring: the ring is a slice of a ball, so it turns in the socket on two trunnions and the gap stays even"""
    J=T(ch.ROTOR[0],ch.ROTOR[1]*s,ch.ROTOR[2]); q=np.radians(np.linspace(-36,36,9)); r=ch.RS; lathe('ring',[(-r*.60,.300)]+[(r*math.sin(a),r*math.cos(a)) for a in q]+[(r*.60,.300),(.16,.292),(-.16,.292),(-r*.60,.300)],p['low'],J,k=60); thr(tuple(J.translation),(1,0,0),.255)
    for t in (-1,1): lathe('trunnion',[(r-.03,.075),(r+.012,.075),(r+.016,.06),(r+.016,.001)],p['ti'],J@Rt('Z',90*t),n=32,k=12)
    torus('ring_mark',.340,.010,p['ochre'],J@T(-r*.545,0,0),k=8,n=60)
def build():
    """03 "Crown": two arms grown from one heavy body hold the clear ball, two ribs rise from its shoulders and meet over her; the back stays open"""
    p=pal(); a=np.radians(np.linspace(0,180,90)); w=lathe('window',np.stack([1.04*np.cos(a),1.04*np.sin(a)],1),glass(),k=120)
    way=lambda R,z0=-1.6,z1=-.02: lathe('way',[(z0,.001),(z0,R),(z1,R),(z1,.001)],p['slate'],T(-.62,0,0)@Rt('Y',-90),smooth=False,n=64)
    cut(w,way(.47,z1=-.38)); form('chassis',p['slate']); form('cover_top',p['shell']); form('cover_low',p['low'])
    torus('door',.468,.036,p['ochre'],T(-.62,0,-1.055)@Rt('Y',90),n=90,k=18); lathe('door_water',[(-.96,.001),(-.96,.468)],glass(),T(-.62,0,0)@Rt('Y',-90),smooth=False,n=48)
    # the crown: lid, its ochre rim, a beacon ring that tells where the sub is
    U=Rt('Y',-90); lathe('hatch_lid',[(1.08,.285),(1.165,.28),(1.205,.25),(1.222,.14),(1.224,.001)],p['shell'],U,n=64); torus('hatch',.312,.018,p['ochre'],U@T(1.192,0,0),k=14); torus('beacon',.165,.014,p['stat'],U@T(1.222,0,0),k=10,n=64); lathe('hatch_hub',[(1.20,.075),(1.245,.07),(1.255,.05),(1.255,.001)],p['ti'],U,n=36,k=16)
    bar([(.34,0,1.10),(.46,0,1.13),(.47,0,EYE[1]-.05)],[.06,.045],p['ti'],k=12); node('eye',lambda: eye((-EYE[2],0,EYE[1]),.075,(0,0,-90)))
    for s in (-1,1):
        node('pod_l' if s>0 else 'pod_r',lambda: rotor(p,s)); lx,ly,lz=ch.LIFT; thr((lx,ly*s,lz),(0,0,1),.182)
        for k in range(3): bar([(lx-.236,ly*s+(k-1)*.105,lz+.315),(lx+.236,ly*s+(k-1)*.105,lz+.315)],.010,p['ti'],n=10,k=4)      # guard over the lift fan
        for z in (-.52,-.42,-.32): bar([(-1.12,1.30*s,z),(-.92,1.475*s,z),(-.66,1.615*s,z),(-.32,1.68*s,z)],.014,p['ti'],n=10,k=16)      # slats before the water's way in
        J=T(ch.LAMP[0],ch.LAMP[1]*s,ch.LAMP[2]); lathe('nose_rim',[(-.05,.128),(.0,.132),(.035,.125),(.045,.108),(.03,.098),(-.02,.095)],p['ti'],J,n=44,k=24); lathe('nose_lamp',[(-.01,.097),(.015,.09),(.035,.05),(.04,.001)],p['lamp'],J,n=36,k=14)
        han((-1.02,1.02*s+.0,.47),(-.70,.83*s,.80),(-.05,.10*s,.05),.019)
        number('03',(.86,2.4*s,-.10),(0,-s,-.20),.20,p['slate'])
    # charge: a bar of light between the rotors, in sight of who follows; it shortens as the boost runs dry (node charge, scaled along x)
    ball('charge_bed',(.02,.235,.048),p['graph'],T(-1.825,0,-.50),e=6); node('charge',lambda: ball('charge_bar',(.012,.205,.020),p['stat'],T(-1.842,0,-.50),e=5))
    thr(ch.SIDE,(0,1,0),.135)
    fl=ball('floor',(.72,.72,.03),p['wood'],T(0,0,-.74),e=2.4); cut(fl,way(.54))
    for y in (.36,-.36): seat(T(0,y,-.30),p); post(T(0,y,-.30),p)
    panel(T(.46,0,-.54),.50,p); bar([(.60,0,-.56),(.52,0,-.74)],.07,p['slate'],k=10)
