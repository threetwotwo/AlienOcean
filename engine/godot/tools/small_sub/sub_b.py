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
        if o not in k and o.parent is None: OUT.append(o)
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
def build():
    """B. a clear ball held between two floats; everything it needs hangs on an open frame"""
    p=pal(); a=np.radians(np.linspace(0,180,90)); w=lathe('window',np.stack([1.04*np.cos(a),1.04*np.sin(a)],1),glass(),k=120); b=torus('waist',1.05,.05,p['slate'],T(-.42,0,0)@Matrix.Scale(.93,4),flat=1.6)
    # the way in: a round trunk that joins the ball from below, behind the seats; everything in its path is cut away
    way=lambda R,z0=-1.6,z1=-.02: lathe('way',[(z0,.001),(z0,R),(z1,R),(z1,.001)],p['slate'],T(-.62,0,0)@Rt('Y',-90),smooth=False,n=64)
    cut(w,way(.47)); cut(b,way(.47)); tr=lathe('trunk',[(-1.05,.46),(-1.05,.52),(-.30,.52),(-.30,.46),(-1.05,.46)],p['slate'],T(-.62,0,0)@Rt('Y',-90),smooth=False,n=64); cut(tr,ball('b',1.045,p['slate'],n=96)); torus('door',.46,.045,p['ochre'],T(-.62,0,-1.04)@Rt('Y',90),n=90,k=18); lathe('door_water',[(-.96,.001),(-.96,.455)],glass(),T(-.62,0,0)@Rt('Y',-90),smooth=False,n=48)
    F=[(-2.0,0,0,.03,.03,.03,2),(-1.95,0,0,.17,.24,.22,2.3),(-1.6,0,0,.33,.46,.42,2.7),(-.6,0,0,.41,.58,.52,3),(.25,0,0,.38,.52,.46,2.9),(.80,0,-.02,.27,.36,.32,2.5),(.98,0,-.03,.12,.17,.15,2.2),(1.0,0,-.03,.02,.02,.02,2)]
    for s in (-1,1):
        Sf=[(x,1.42*s+y,z-.10,w,u,d,e) for x,y,z,w,u,d,e in F]; loft('float_frame',Sf,p['slate'],n=40,k=60); g=1.5
        for x0,x1 in ((.02,.985),(-1.10,-.006),(-1.86,-1.126)): skin('float_top',Sf,x0,x1,-14+g,194-g,p['shell'],t=.03,n=70); skin('float_low',Sf,x0,x1,194+g,346-g,p['low'],t=.03,n=56)
        thr((-2.05,1.42*s,-.10),(1,0,0),.33); thr((-.42,1.42*s,.36),(0,0,1),.27); han((.05,1.42*s-.0,.53),(.50,1.42*s,.47),(0,0,.08),.018); number('03',Sf,-.55,20 if s>0 else 160,.26,p['slate'],off=.032)
        for x in (-1.32,.30): bar([(x,1.12*s,-.42),(x*.95,.80*s,-.78),(x*.9,.40*s,-1.0),(x*.9,0,-1.04)],.055,p['slate'],k=30)
        bar([(-1.0,1.12*s,.30),(-.92,.86*s,.72),(-.80,.45*s,1.02),(-.78,0,1.12)],.06,p['slate'],k=40); lam((.98,1.02*s,.02),(1,-.06*s,-.08),.10); lam((.80,.62*s,-1.10),(1,.0,-.14),.10); bar([(.27,.62*s,-.90),(.62,.62*s,-1.08)],.035,p['ti'],k=10); bar([(.70,1.10*s,.05),(.84,1.04*s,.10)],.035,p['ti'],k=8)
    # the pack behind the ball: air, batteries; low, so that one sees in from behind
    B=[(-2.10,0,-.42,.05,.05,.05,2.4),(-2.03,0,-.42,.45,.24,.30,3.2),(-1.70,0,-.40,.62,.32,.42,3.6),(-1.28,0,-.40,.62,.30,.45,3.6),(-1.16,0,-.40,.5,.22,.36,3)]; loft('pack_frame',B,p['slate'],n=80,k=60); skin('pack',B,-1.98,-1.26,12,168,p['shell'],t=.03); 
    for s in (-1,1): lathe('air',[(0,.001),(.03,.10),(.12,.145),(.72,.145),(.81,.10),(.84,.001)],p['ti'],T(-2.02,.32*s,.0),n=48)
    lathe('hatch_rim',[(.0,.36),(.06,.36),(.10,.33),(.10,.29),(.0,.29)],p['slate'],T(-.18,0,.985)@Rt('Y',-90),k=30); torus('hatch',.31,.024,p['ochre'],T(-.18,0,1.095)@Rt('Y',90),k=14); lathe('hatch_lid',[(.0,.29),(.05,.26),(.075,.13),(.08,.001)],p['low'],T(-.18,0,1.09)@Rt('Y',-90)); eye((-.62,0,1.20),.075,(-6,0,-90)); bar([(-.78,0,1.12),(-.70,0,1.16)],.05,p['ti'],k=8)
    skids(p,-1.7,.85,.98,-1.42,(-1.10,.28),(1.16,-.50))
    # the tray before it, for samples
    for y in (-.46,.46): bar([(.45,y,-1.12),(1.25,y,-1.16),(1.36,y,-1.12)],.026,p['ti'],k=20)
    for x in (.70,.95,1.20): bar([(x,-.46,-1.155),(x,.46,-1.155)],.018,p['ti'],k=6)
    bar([(1.36,-.46,-1.12),(1.38,0,-1.12),(1.36,.46,-1.12)],.026,p['ochre'],k=20)
    fl=ball('floor',(.72,.72,.03),p['wood'],T(0,0,-.74),e=2.4); cut(fl,way(.54))
    for y in (.36,-.36): seat(T(0,y,-.30),p); post(T(0,y,-.30),p)
    panel(T(.46,0,-.54),.50,p)
