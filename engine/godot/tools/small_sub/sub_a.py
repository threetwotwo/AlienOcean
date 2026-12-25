"""sub_a.py: the round small sub (design A, "wears her headphones"). Origin = middle of the window; x forward, y left, z up; metres.
The three designs it was picked from: project files plans/ships/kit."""
from kit import *
YEL,CRE,TEA,RED='#f4aa18','#f7edd8','#1d5866','#b3202c'
def pal(): return dict(pool=mat('pool','#8fe6e2',.05,0),red=mat('red',RED,.28,.8),cream=mat('cream',CRE,.4,.4),teal=mat('teal',TEA,.45,.3),rub=mat('rubber','#17343d',.7,0),yel=mat('yellow',YEL,.3,.6),pad=mat('pad','#efe0c4',.85,0),dark=mat('dark','#0d2a33',.5,.2),lamp=mat('lamp','#fff0c4',.3,0,emit=5),steel=mat('steel','#c9d3d4',.3,.2,metal=.6),lining=mat('lining','#79b9b8',.8,0),glow=mat('glow','#9ff3e6',.4,0,emit=1.6))
def flower(M,r,p,off=.012):      # the five petals of her headphones
    for i in range(5): a=i*72; ball('petal',(off,r*.15,r*.30),p['red'],M@Rt('X',a)@T(0,0,r*.42))
    ball('petal',(off*1.2,r*.10,r*.10),p['red'],M)
def ear(side,x,y,z,r,p,thin=1.):      # the cups of her headphones, here listening to the sea
    M=T(x,side*y,z)@Rt('Z',90*side)@Matrix.Diagonal((thin,1,1,1)); lathe('ear_cushion',[(-.10*r/.34,.55*r),(-.10*r/.34,.96*r),(.02,1.0*r),(.10*r/.34,.9*r),(.10*r/.34,.5*r)],p['rub'],M); lathe('ear',[(.04,.2*r),(.05,.90*r),(.16*r/.34,.92*r),(.25*r/.34,.80*r),(.27*r/.34,.62*r),(.27*r/.34,.01)],p['red'],M); lathe('ear_face',[(.255*r/.34,.66*r),(.285*r/.34,.64*r),(.298*r/.34,.4*r),(.302*r/.34,.001)],p['cream'],M); flower(M@T(.302*r/.34,0,0),r*.72,p)
def duct(M,r,p,col='cream'):      # a thruster: a thick soft ring with a slow broad propeller
    lathe('duct',[(-.62*r,.86*r),(-.66*r,.97*r),(-.4*r,1.08*r),(.25*r,1.20*r),(.52*r,1.14*r),(.56*r,1.04*r),(.40*r,.95*r),(-.1*r,.93*r),(-.62*r,.86*r)],p[col],M,k=90); torus('duct_line',1.10*r,.030*r+.004,p['teal'],M@T(-.34*r,0,0),k=12); ball('hub',(.42*r,.23*r,.23*r),p['red'],M)
    for i in range(5):
        R=[]
        for q in np.linspace(0,1,14): c=(.17+.20*math.sin(math.pi*min(q*1.05,1)**.8))*r; tw=math.radians(62-34*q); rad=(.16+.74*q)*r; h=[(t*c,.035*r*(1-(2*t)**2)**.5*sg) for t,sg in [(-.5,1),(-.3,1),(0,1),(.3,1),(.5,1),(.3,-1),(0,-1),(-.3,-1)]]; R.append([(a*math.cos(tw)-b*math.sin(tw),a*math.sin(tw)+b*math.cos(tw)+.10*r*q**2,rad) for a,b in h])
        V,F=grid(A(R)); q=int(F[0][1]-F[0][0]); F=list(F)+[tuple(range(len(V)-q,len(V)))]; mesh('blade',V,F,p['teal'],M@Rt('X',72*i))
    for a in (0,120,240): tube('stay',[(-.42*r,0,.15*r),(-.46*r,0,.55*r),(-.45*r,0,.94*r)],.035*r,p['teal'],M@Rt('X',a+30),n=12,k=12)
def lamp(M,r,p): lathe('lamp_shell',[(-.9*r,.1*r),(-.8*r,.6*r),(-.3*r,1.0*r),(.2*r,1.12*r),(.34*r,1.05*r),(.30*r,.9*r)],p['cream'],M); lathe('lamp_ring',[(.18*r,1.1*r),(.30*r,1.16*r),(.42*r,1.06*r),(.36*r,.9*r),(.2*r,.9*r),(.18*r,1.1*r)],p['teal'],M); lathe('lamp_glass',[(.2*r,.92*r),(.34*r,.75*r),(.44*r,.4*r),(.47*r,.001)],p['lamp'],M)
def seat(M,p): ball('seat',(.27,.25,.09),p['pad'],M@T(.10,0,-.15),e=3); ball('seat_back',(.085,.25,.27),p['pad'],M@T(-.22,0,.10)@Rt('Y',-10),e=3); ball('seat_head',(.06,.13,.07),p['yel'],M@T(-.255,0,.385)@Rt('Y',-10),e=2.6); ball('seat_foot',(.2,.16,.12),p['teal'],M@T(.02,0,-.32),e=3)
def desk(M,p,w=.62):      # a low curved board with a few round dials, below her eyes
    tube('desk',[(.02,-w,-.03),(.16,-w*.55,0),(.21,0,.01),(.16,w*.55,0),(.02,w,-.03)],.075,p['teal'],M,flat=.75)
    for y in (-.36,-.13,.13,.36): x=.18-.45*y*y-.055; lathe('dial',[(0,.052),(.018,.050),(.022,.03),(.022,.001)],p['glow'] if abs(y)<.2 else p['teal'],M@T(x-.02,y,.052)@Rt('Y',-118),n=32,k=16)
    for s in (-1,1):      # a soft handlebar before each seat; the grips stand where small_sub.json puts her hands
        B=Matrix.Translation((.36,.36*s,-.20)); tube('bar_post',[(.25,0,-.24),(.20,0,-.14),(.10,0,-.05),(.045,0,-.01)],[.034,.026,.024],p['cream'],B,n=16,k=24); tube('bar',[(.0,-.10,.0),(.035,-.06,-.006),(.045,0,-.01),(.035,.06,-.006),(.0,.10,.0)],.019,p['cream'],B,n=16,k=30)
        for h in (-1,1): tube('grip',[(.008,.10*h,.0),(-.004,.15*h,.004),(-.022,.205*h,.004)],[.024,.027,.024],p['red'],B,n=16,k=16)
def lean(o,deg,a,b):      # the front of the hull leans back with the window
    V=A([v.co for v in o.data.vertices]); t=np.clip((V[:,0]-a)/(b-a),0,1); V[:,0]-=math.tan(math.radians(deg))*V[:,2]*t*t*(3-2*t)*.97; o.data.vertices.foreach_set('co',V.astype('f4').ravel()); o.data.update()
def bell():
    """A. a round window that wears her headphones"""
    p=pal(); R=.95; body=paint('bell_paint',YEL,CRE,TEA,-.34,.0,ky=-.10,stripes=((-1.34,-1.02,CRE),))
    loft('hull',[(-2.05,0,.17,.001,.001,.001,2),(-2.02,0,.17,.17,.15,.15,2),(-1.86,0,.15,.36,.32,.32,2),(-1.5,0,.11,.65,.58,.60,2.1),(-1.0,0,.05,.92,.84,.88,2.2),(-.45,0,.01,1.07,1.02,1.05,2.3),(-.10,0,0,1.10,1.07,1.10,2.3),(.05,0,0,1.08,1.05,1.08,2.2),(.12,0,0,1.02,1.0,1.02,2.1)],body,cap=False); lean(OUT[-1],16,-1.1,.10); W=Rt('Y',-16)
    lathe('inside',[(.12,1.0),(.05,.965),(-.3,.955),(-.6,.90),(-1.0,.76),(-1.3,.55),(-1.45,.3),(-1.5,.001)],p['lining'],n=240,k=200); lean(OUT[-1],16,-1.1,.10); a=np.radians(np.linspace(0,88,40)); lathe('window',np.stack([1.06*R*np.cos(a),R*np.sin(a)],1),glass(),W,k=80)
    torus('band',1.02,.080,p['red'],W@T(.08,0,0),flat=1.35); torus('band_edge',1.005,.022,p['cream'],W@T(.185,0,0),k=16); torus('seal',.958,.024,p['rub'],W@T(.16,0,0),k=16)
    for s in (-1,1):
        ear(s,.05,1.08,.02,.33,p,.5); seat(T(-.10,.36*s,-.32),p); duct(T(-1.28,1.16*s,.16),.33,p); tube('arm',[(-1.22,.72*s,.13),(-1.22,.9*s,.15)],.10,p['teal'],k=8); tube('skid',[(-1.35,.70*s,-1.22),(-1.0,.72*s,-1.30),(0,.74*s,-1.31),(.72,.70*s,-1.29),(1.02,.62*s,-1.16),(1.14,.56*s,-.98)],.072,p['cream'])
        for x in (-.85,.35): tube('strut',[(x,.52*s,-.86),(x-.02,.64*s,-1.06),(x,.735*s,-1.29)],[.075,.06,.075],p['teal'],k=20)
        lamp(T(.80,.46*s,-.86)@Rt('Y',6),.145,p); tube('lamp_arm',[(.30,.44*s,-.94),(.55,.46*s,-.90),(.74,.46*s,-.87)],.05,p['teal'],k=14)
        import mathutils; bpy.context.view_layer.update(); h=[o for o in OUT if o.name.split('.')[0]=='hull'][0]; ok,hp,hn,_=h.closest_point_on_mesh((-.80,1.0*s,.36)); hn=hn if hn.y*s>0 else -hn
        ring=[h.ray_cast(hp+hn*.4+hn.orthogonal().normalized().cross(hn)*.19*math.cos(t)+hn.orthogonal().normalized()*.19*math.sin(t),-hn) for t in np.linspace(0,6.28,24)]; out=[(r[1]-hp).dot(hn) for r in ring if r[0]]; M=T(*(hp+hn*(np.mean(out))))@hn.to_track_quat('X','Z').to_matrix().to_4x4()
        torus('port',.185,.044,p['cream'],M@T(.0,0,0),k=16,n=64); lathe('port_glass',[(.0,.18),(.045,.12),(.065,.001)],p['dark'],M,n=48,k=20)
        ball('fin',(.30,.36,.05),p['yel'],T(-1.72,.72*s,-.08)@Rt('Z',24*s)@Rt('X',16*s),e=2.3); flower(T(-1.74,.80*s,.0)@Rt('X',16*s)@Rt('Y',-90),.17,p,.0)
    BW=T(-1.40,0,.52)@Rt('Y',180+36)      # the round window behind: from there you see her while you follow
    part=lambda n:[o for o in OUT if o.name.split('.')[0]==n][0]; cut(part('hull'),lathe('hole',[(-.34,.50),(.9,.50)],p['cream'],BW,smooth=False,k=2))
    import bmesh; q=[o for o in OUT if o.name.split('.')[0]=='inside'][0]; I=BW.inverted(); b=bmesh.new(); b.from_mesh(q.data); bmesh.ops.delete(b,geom=[v for v in b.verts if (lambda t: t.x>-.9 and t.y**2+t.z**2<.505**2)(I@v.co)],context='VERTS'); b.to_mesh(q.data); b.free()
    torus('back_ring',.535,.062,p['cream'],BW@T(.235,0,0),k=18); torus('back_line',.488,.022,p['rub'],BW@T(.26,0,0),k=14); lathe('back_glass',[(.235,.495),(.30,.38),(.345,.2),(.36,.001)],glass(),BW); lathe('back_collar',[(-.52,.86),(-.36,.765),(-.20,.68),(-.04,.612),(.11,.572),(.235,.553)],p['yel'],BW); lathe('back_wall',[(-.40,.489),(-.2,.489),(.235,.489)],p['cream'],BW,smooth=False,k=3)
    desk(T(.46,0,-.46),p,.50); ball('floor',(.55,.62,.03),p['cream'],T(-.05,0,-.72),e=3); 
    D=T(-.62,0,-1.02)@Rt('Y',90)      # the way in: a real hole through hull, lining and floor (x of D points down)
    for n in ('hull','inside','floor'): cut(part(n),lathe('hole',[(-.42,.415),(.5,.415)],p['cream'],D,smooth=False,k=2))
    torus('belly_door',.44,.05,p['red'],D,n=80,k=16); lathe('door_wall',[(-.33,.43),(-.30,.405),(-.15,.40),(.0,.40),(.05,.425)],p['cream'],D,k=24); lathe('door_water',[(-.05,.402),(-.05,.2),(-.05,.001)],p['pool'],D,smooth=False)
    tube('rail',[(-.75,-.16,1.02),(-.75,-.16,1.13),(-.55,-.16,1.17),(-.25,-.16,1.19),(-.12,-.16,1.09)],.022,p['teal'],k=40); tube('rail',[(-.75,.16,1.02),(-.75,.16,1.13),(-.55,.16,1.17),(-.25,.16,1.19),(-.12,.16,1.09)],.022,p['teal'],k=40)
    return join('bell'),[T(-.06,-.36,-.21)],-1.38
