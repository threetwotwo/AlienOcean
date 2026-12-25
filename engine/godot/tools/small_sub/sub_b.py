"""sub_b.py: the clear-ball sub of the corporation's mission, unit 03 (look: MISSION_LOOK.md; shared parts: mission_kit.py). x forward, y left, z up, metres; made for adults of 1.55 to 1.90 m. Design picture: plans/ships/small_sub_mission_designs.jpg."""
from kit import *
import kit, mission_kit as mk
P0=dict(shell='#ebe8e0',low='#c7d1d9',slate='#455463',graph='#1c252e',ti='#8f9ea8',ochre='#eb9e2e',linen='#dfd2ba',wood='#a37d54',stat='#73f7e6',lampc='#fff5db')
def pal():
    q=P0; return dict(shell=mat('m_shell',q['shell'],.34,.5),low=mat('m_low',q['low'],.42,.3),slate=mat('m_slate',q['slate'],.5,.2),graph=mat('m_graph',q['graph'],.65,0),ti=mat('m_ti',q['ti'],.3,.2,metal=.7),ochre=mat('m_ochre',q['ochre'],.4,.4),linen=mat('m_linen',q['linen'],.9,0),wood=mat('m_wood',q['wood'],.5,.2),stat=mat('m_stat',q['stat'],.4,0,emit=1.2),lamp=mat('m_lamp',q['lampc'],.3,0,emit=5),line=mat('m_lining','#b9b3a4',.85,0))
def V3(M,v): return M@Vector(v)
def skin(name,S,x0,x1,a0,a1,m,off=.0,t=.035,n=60,k=60,full=False,soft=.0,edge=.010):
    """a shell plate: the part of the lofted body S between x0 and x1 and the angles a0..a1 (0 = left side, 90 = top), standing `off` over it, t thick, all its edges rounded"""
    s=cr(S,240); X=s[:,0]; o=np.argsort(X); at=lambda x:[np.interp(x,X[o],s[o,c]) for c in range(1,7)]; a=np.radians(np.linspace(a0,a1,n+(0 if full else 1),endpoint=not full)); xs=np.linspace(x0,x1,k+1)
    def P(x,A_,q):
        y,z,w,hu,hd,e=at(x); p=2/max(e,1.6); c,si=np.cos(A_),np.sin(A_); h=hu if si>0 else hd; Y=np.sign(c)*abs(c)**p; Z=np.sign(si)*abs(si)**p; nx=np.array([Y*max(h,.01),Z*max(w,.01)]); nx=nx/(np.linalg.norm(nx)+1e-9); return (x,y+Y*w+nx[0]*q,z+Z*h+nx[1]*q)
    out=np.array([[P(x,q,off+t) for q in a] for x in xs]); V,F=grid(out,close=full); o_=mesh(name,V,F,m)
    d=o_.modifiers.new('s','SOLIDIFY'); d.thickness=t; d.offset=-1; b=o_.modifiers.new('b','BEVEL'); b.width=edge; b.segments=2 if kit.ERR<.005 else 1; b.limit_method='ANGLE'; b.angle_limit=math.radians(50); o_.modifiers.new('n','WEIGHTED_NORMAL'); return o_
def bar(P,r,m,**k): return tube('bar',P,r,m,**k)
def person(M,h,m):
    """a plain grown-up of height h, seated, for size only (hip at the origin)"""
    k=h/1.75
    for s in (-1,1):
        tube('p',[(0,.09*s,0),(.22,.10*s,.03),(.44,.11*s,.0)],[.085*k,.075*k,.055*k],m,M,n=20); tube('p',[(.44*k,.11*s,.0),(.47*k,.11*s,-.2),(.45*k,.11*s,-.40*k)],[.055*k,.055*k,.04*k],m,M,n=20); ball('p',(.13,.045,.035),m,M@T(.50*k,.11*s,-.43*k),e=2.4)
        tube('p',[(-.05,.19*k*s,.50*k),(.02,.25*k*s,.30*k),(.10,.24*k*s,.22*k)],[.055*k,.05*k,.042*k],m,M,n=20); tube('p',[(.10,.24*k*s,.22*k),(.24,.20*s,.18),(.36,.16*s,.10)],[.042*k,.036*k,.03*k],m,M,n=20); ball('p',(.055,.04,.035),m,M@T(.38,.16*s,.10))
    loft('p',[(-.02,0,0,.17*k,.12*k,.12*k,2.4),(.12*k,0,0,.155*k,.11*k,.11*k,2.4),(.30*k,0,0,.17*k,.12*k,.12*k,2.3),(.46*k,0,0,.19*k,.11*k,.11*k,2.3),(.54*k,0,0,.12*k,.08*k,.08*k,2),(.58*k,0,0,.06*k,.06*k,.06*k,2),(.66*k,0,0,.055*k,.055*k,.055*k,2)],m,M=M@Rt('Y',-90)@Rt('Y',4),n=40,k=60); ball('p',(.105*k,.082*k,.125*k),m,M@T(.0,0,.77*k),e=2.1)
def seat(M,p):
    ball('seat',(.27,.24,.065),p['linen'],M@T(.12,0,-.155),e=3.4); ball('seat_pan',(.29,.26,.05),p['slate'],M@T(.11,0,-.215),e=4); ball('seat_back',(.07,.23,.33),p['linen'],M@T(-.21,0,.16)@Rt('Y',-9),e=3.4); ball('seat_shell',(.06,.255,.36),p['slate'],M@T(-.265,0,.16)@Rt('Y',-9),e=3.6); ball('seat_head',(.05,.13,.085),p['linen'],M@T(-.275,0,.60)@Rt('Y',-9),e=3); bar([(.08,0,-.22),(.08,0,-.50)],.055,p['ti'],M=M,k=8)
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
def ring(p,M=None):      # the way in from below, the size of a grown-up with a pack
    M=M or T(-.62,0,-1.02); torus('door',.46,.045,p['ochre'],M@Rt('Y',90),n=90,k=18); lathe('door_wall',[(-.02,.52),(.16,.50),(.22,.46)],p['slate'],M@Rt('Y',90),k=20)
def surf(S,x,deg,off):      # point and outward normal on a lofted body
    s=cr(S,240); o=np.argsort(s[:,0]); f=lambda x_,q:(lambda v:np.array([x_,v[0]+np.sign(np.cos(q))*abs(np.cos(q))**(2/v[5])*v[2],v[1]+np.sign(np.sin(q))*abs(np.sin(q))**(2/v[5])*(v[3] if np.sin(q)>0 else v[4])]))([np.interp(x_,s[o,0],s[o,c]) for c in range(1,7)])
    q=math.radians(deg); p=f(x,q); n=np.cross(f(x+.02,q)-f(x-.02,q),f(x,q+.02)-f(x,q-.02)); n/=np.linalg.norm(n); n=n if n@(p-f(x,q+math.pi))>0 else -n; return p+n*off,n
def number(txt,S,x,deg,size,m,off=.037,up=(0,0,1)):
    p,n=surf(S,x,deg,off); Z=Vector(n); Y=Vector(up); Y=(Y-Z*Y.dot(Z)).normalized(); X=Y.cross(Z); M=Matrix((X,Y,Z)).transposed().to_4x4(); M.translation=Vector(p)
    c=bpy.data.curves.new('nr','FONT'); c.body=txt; c.size=size; c.extrude=.003; c.align_x='CENTER'; c.align_y='CENTER'; o=bpy.data.objects.new('nr',c); bpy.context.collection.objects.link(o); c.materials.append(m); o.matrix_world=M; OUT.append(o)
def skids(p,x0,x1,y,z,xs,top):
    for s in (-1,1):
        bar([(x0-.12,y*s,z+.10),(x0,y*s,z+.01),(x0+.3,y*s,z),(x1-.35,y*s,z),(x1,y*s,z+.05),(x1+.16,y*s,z+.20)],.062,p['slate'],k=60)
        for x in xs: bar([(x,top[0]*s,top[1]),(x,y*s,z+.03)],.045,p['ti'],k=8)
def node(name,f):      # a part that moves on its own in the game: everything f makes belongs to it
    k=len(OUT); f(); [o.__setitem__('node',name) for o in OUT[k:]]
import chassis as ch
_f=np.array([ch.UP[2],0,-ch.UP[0]]); _e=ch.UP*1.21+_f*.385+np.array([.03,0,.075]); EYE=(0.,float(_e[2]),float(-_e[0]))      # the eye's middle in the game's axes, for build.py
POD=(-.42,1.47,-.20)      # the shoulder joint: here a side pod turns on the chassis
def pod(p,s):
    """a side pod: float, thruster and headlight in one, turning about the shoulder as a whole. x along it, 0 = the joint"""
    x0,y0,z0=POD; S=[(-1.02,0,.0,.10,.10,.10,2),(-.86,0,.0,.17,.18,.18,2),(-.55,0,0,.28,.31,.31,2.3),(-.10,0,0,.345,.40,.38,2.6),(.45,0,0,.34,.39,.37,2.6),(.85,0,0,.275,.30,.29,2.3),(1.03,0,0,.225,.235,.235,2),(1.10,0,0,.20,.21,.21,2)]
    S=[(x+x0,y+y0*s,z+z0,w,u,d,e) for x,y,z,w,u,d,e in S]; g=1.6
    loft('float_frame',S,p['slate'],n=40,k=50)
    for a,b in ((.34,1.035),(-.80,.314)): skin('float_top',S,a+x0,b+x0,-10+g,190-g,p['shell'],t=.035,n=64); skin('float_low',S,a+x0,b+x0,190+g,350-g,p['low'],t=.035,n=52)
    at=lambda x: (x+x0,y0*s,z0); thr(at(-1.10),(1,0,0),.27)
    lathe('nose_rim',[(1.0,.262),(1.06,.268),(1.13,.255),(1.155,.232),(1.14,.205),(1.09,.20)],p['ti'],T(*at(0)),k=30); lathe('nose_well',[(1.09,.205),(1.05,.12),(1.045,.001)],p['graph'],T(*at(0)),k=16); lathe('nose_lamp',[(1.05,.125),(1.09,.12),(1.115,.07),(1.12,.001)],p['lamp'],T(*at(0)),k=16); a=np.linspace(0,1,12); lathe('window',[(1.12+.055*math.sqrt(1-q*q),.205*q) for q in a[::-1]*.999+.001],glass(),T(*at(0)),k=16)
    J=T(*at(0))@Rt('Z',90*s); lathe('joint',[(-.40,.215),(-.40,.235),(-.33,.245),(-.28,.22)],p['ti'],J,k=20)      # the turning half of the shoulder, inside
    lathe('cap',[(.345,.17),(.375,.17),(.392,.155),(.392,.12),(.380,.11),(.380,.001)],p['ti'],J,k=24); lathe('cap_mark',[(.380,.030),(.392,.026),(.392,.001)],p['ochre'],J,k=10)      # and its outer bearing cap
    number('03',S,.02+x0+.36,8 if s>0 else 172,.30,p['slate'],off=.037)
def build():
    """03. one clear ball, held by one casting: hatch ring, hoop, shoulders, way in, battery keel and runners flow into each other; two heavy pods turn at the shoulders"""
    p=pal(); a=np.radians(np.linspace(0,180,90)); w=lathe('window',np.stack([1.04*np.cos(a),1.04*np.sin(a)],1),glass(),k=120)
    way=lambda R,z0=-1.6,z1=-.02: lathe('way',[(z0,.001),(z0,R),(z1,R),(z1,.001)],p['slate'],T(-.62,0,0)@Rt('Y',-90),smooth=False,n=64)
    cut(w,way(.47)); V,F=ch.build(); mesh('chassis',V,F,p['slate']); torus('door',.468,.036,p['ochre'],T(-.62,0,-1.055)@Rt('Y',90),n=90,k=18); lathe('door_water',[(-.96,.001),(-.96,.468)],glass(),T(-.62,0,0)@Rt('Y',-90),smooth=False,n=48)
    # battery keel: a pearl cover over the casting, two service caps
    B=[(-1.96,0,-.62,.05,.05,.05,2.2),(-1.90,0,-.62,.24,.15,.16,2.6),(-1.70,0,-.64,.38,.25,.2,3.0),(-1.40,0,-.66,.49,.305,.25,3.2),(-1.16,0,-.67,.53,.31,.25,3.4),(-1.06,0,-.67,.53,.30,.24,3.4)]; skin('pack',B,-1.86,-1.12,12,168,p['shell'],t=.04)
    for s in (-1,1): lathe('air',[(-.02,.085),(.035,.085),(.05,.07),(.05,.05),(.04,.045),(.04,.001)],p['ti'],T(-1.46,.24*s,-.365)@Rt('Y',-90),n=40,k=20)
    # the hatch on the hoop, its lid and the eye that looks round
    H=T(0,0,0)@Rt('Y',-90+math.degrees(math.atan2(ch.UP[0],ch.UP[2]))); lathe('hatch_lid',[(1.10,.29),(1.165,.285),(1.20,.25),(1.215,.12),(1.217,.001)],p['shell'],H,n=64); torus('hatch',.315,.020,p['ochre'],H@T(1.185,0,0),k=14); lathe('hatch_hub',[(1.20,.075),(1.245,.07),(1.255,.05),(1.255,.001)],p['ti'],H,n=36,k=16)
    for s in (-1,1): bar([tuple(np.array(ch.UP)*1.235+np.array([.0,.0,.0])+np.array([0,.06*s,0])),tuple(np.array(ch.UP)*1.24+np.array([0,.17*s,0])),tuple(np.array(ch.UP)*1.20+np.array([0,.235*s,0]))],.016,p['ochre'],n=12,k=14)
    f=np.array([ch.UP[2],0,-ch.UP[0]]); e=ch.UP*1.21+f*.385; bar([tuple(ch.UP*1.10+f*.36),tuple(e)],[.05,.035],p['ti'],k=8); node('eye',lambda: eye(tuple(e+np.array([.03,0,.075])),.085,(0,0,-90)))
    for s in (-1,1):
        c=lambda q,r: (-.42,r*math.cos(math.radians(q))*s,r*math.sin(math.radians(q))); u=c(38,1.0); han(c(47,1.09),c(24,1.09),(0,u[1]*.10,u[2]*.10),.021)
        bar([(-.42,1.05*s,-.20),(-.42,1.16*s,-.20)],.17,p['ti'],n=32,k=6); node('pod_l' if s>0 else 'pod_r',lambda: pod(p,s))
    # sideways fan in its tunnel through the keel
    thr((-1.46,0,-.68),(0,1,0),.135)
    fl=ball('floor',(.72,.72,.03),p['wood'],T(0,0,-.74),e=2.4); cut(fl,way(.54))
    for y in (.36,-.36): seat(T(0,y,-.30),p); post(T(0,y,-.30),p)
    panel(T(.46,0,-.54),.50,p); bar([(.60,0,-.56),(.52,0,-.74)],.07,p['slate'],k=10)
