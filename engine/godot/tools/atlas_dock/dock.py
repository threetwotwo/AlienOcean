"""dock.py: Atlas's dock on the small sub's crown (companions thread, 27 Dec 2026). Gary: "surface should not be just flat. Need a proper functional docking mechanism for atlas body"; "Maybe atlas can also attached
like a gimbal system that allows almost for 360 motion. Also grounded, diegetic."
Frame: x to the nose, y left, z up, metres; origin = `dish` in small_sub.json; the lid's flat top is .017 over it. Made for his body of v6. He looks along x when everything stands at 0.
How it works, as a searchlight's mount: he comes down on two sprung rails; two arms, hinged on a turning ring, close on round hubs in his flanks and a pin locks into his belly; the pin lets go, the arms lengthen
and lift him clear. The ring runs on a fixed toothed ring, pushed round by one small wheel; the hubs tilt him. Alone, the arms lie folded inwards over the rails. A shaft carries a disc under the lid: seen through the ball it shows where he looks.
What moves (each hangs on the one before the slash): dock_ring (round z) / dock_wheel (round z), dock_rails (down), dock_pin (up), dock_arm_l, dock_arm_r (round x at HINGE) / dock_mid_l, _r and dock_slide_l, _r (along the arm; mid goes half the way) / dock_hub_l, _r (round y).
Shared with the ship: bare titanium moves, dark casting holds, ochre only marks, module 5 mm."""
import math, numpy as np
from mathutils import Vector
from kit import *
MOD=.005; TEETH=94; WHEEL=12; RG=MOD*TEETH/2; RW=MOD*WHEEL/2      # the fixed ring (its teeth outside) and the driving wheel
LID=.017; FLOOR=-.093; BORE=.212; SEAT=.245      # what the ship gives
REST=.055                       # his belly on the rails, over the dish point
HUB=(-.010,.2035,-.055)         # the hubs' middle from his own: forward, to the side, up
HINGE=(HUB[0],.229,.053)        # where an arm turns
ARM=.167+REST+HUB[2]-HINGE[2]   # hinge to hub, short
LIFT=.095                       # how much longer the arms get
FOLD,OPEN=-91.,34.              # degrees: folded inwards, held open for him; 0 = closed on him
AT_WHEEL=180.                   # the wheel stands behind him
WEIGHT=0                        # 0 near, 1, 2 far: fewer sides, and what is too small to be seen is left out
SIDES=(1.,.5,.3); GONE=((),('dock_bolt','dock_rack','dock_dot','dock_tick','dock_index','dock_foot','dock_roller','dock_axle','dock_tie','dock_lip2','dock_hub','dock_cable'),
    ('dock_bolt','dock_rack','dock_dot','dock_tick','dock_index','dock_foot','dock_roller','dock_axle','dock_tie','dock_lip2','dock_hub','dock_cable','dock_plunger','dock_damper','dock_root','dock_lip','dock_flange','dock_ear','dock_step','dock_spoke','dock_shaft','dock_shows','dock_key','dock_bracket','dock_cog','dock_face','dock_rail'))
few=lambda n,least=5: max(least,int(round(n*SIDES[WEIGHT])))
def made(make):      # a part that is too small for this weight is not made at all
    return lambda name,*a,**k: None if name in GONE[WEIGHT] else make(name,*a,**k)
_lathe,_spun,_tube,_torus=lathe,spun,tube,torus
lathe=made(lambda name,prof,m,M=None,n=20,smooth=False: _lathe(name,prof,m,M,n=n if n==6 else few(n,6),smooth=smooth))
tube=made(lambda name,P,r,m,M=None,n=10,k=8,flat=1.: _tube(name,P,r,m,M,n=few(n),k=k if k==2 else few(k,3),flat=flat))
torus=made(lambda name,R0,r,m,M=None,n=64,k=6: _torus(name,R0,r,m,M,n=few(n),k=few(k,3)))
def up(M): return M@Rt('Y',-90)      # a turned part stands up
@made
def gear(name,r,n,h,z,m,M,inner=None,deep=.011):
    """a toothed ring (inner = its smooth other side) or wheel; teeth with sloping flanks"""
    if WEIGHT==2: q,n=[(0,0),],22      # a plain ring
    else: q=[(0,1),(.22,1),(.42,-1),(.80,-1)] if WEIGHT==0 else [(.1,1),(.6,-1)]
    a=[(i+f)/n*2*math.pi for i in range(n) for f,_ in q]; rr=[r+s*deep/2 for i in range(n) for _,s in q]; o=inner or .004; P=[]
    for zz,edge in ((z,0),(z+h,0)): P.append([(math.cos(t)*k,math.sin(t)*k,zz) for t,k in zip(a,rr)])
    lo=[(math.cos(t)*o,math.sin(t)*o,z) for t in a]; hi=[(math.cos(t)*o,math.sin(t)*o,z+h) for t in a]; R=np.array([lo,P[0],P[1],hi]); k_=len(a); V=R.reshape(-1,3); F=[]
    for i in range(4):
        j=(i+1)%4
        if i in(0,3): continue      # its underside and its bore are never seen
        F+=[(i*k_+t,i*k_+(t+1)%k_,j*k_+(t+1)%k_,j*k_+t) for t in range(k_)]
    ob=mesh(name,V,F,m,M); ob.data.shade_flat(); return ob
@made
def block(name,s,m,M,e=7.):
    """a box of half sizes s with small bevels; each corner's light goes by its own big face, so the bevel shines as a rounded edge"""
    s=np.array(s,float); w=min(s.min()*.45,.0035)*(1 if e>4.5 else 1.3); V=[]; N=[]; at={}
    for c in np.ndindex(2,2,2):
        g=np.array(c)*2.-1
        for k in range(3): v=g*(s-w); v[k]=g[k]*s[k]; n=np.zeros(3); n[k]=g[k]; at[c+(k,)]=len(V); V.append(v); N.append(n)
    F=[]
    for k in range(3):
        a,b=[x for x in range(3) if x!=k]
        for g in(0,1): F.append([at[tuple(g if x==k else (u if x==a else v) for x in range(3))+(k,)] for u,v in((0,0),(1,0),(1,1),(0,1))])
        for u in(0,1):
            for v in(0,1): e0,e1=[tuple(g if x==k else (u if x==a else v) for x in range(3)) for g in(0,1)]; F.append([at[e0+(a,)],at[e0+(b,)],at[e1+(b,)],at[e1+(a,)]])
    F+=[[at[c+(k,)] for k in range(3)] for c in np.ndindex(2,2,2)]
    o=mesh(name,V,F,m,M); me=o.data; me.normals_split_custom_set_from_vertices([N[int(np.argmin(((np.array(V)-np.array(v.co))**2).sum(1)))] for v in me.vertices]); o['own']=1; return o
def hexa(at,M,m,r=.011,h=.007): return lathe('dock_bolt',[(0,r),(h-.002,r),(h,r*.8),(h,.001)],m,M@T(*at)@Rt('Y',-90),n=6,smooth=False)
def rod(name,a,b,r,m,n=10,M=Matrix()):      # a bar with small bevels at its ends
    a,b=Vector(a),Vector(b); L=(b-a).length; return lathe(name,[(0,.001),(0,r*.75),(.0014,r),(L-.0014,r),(L,r*.75),(L,.001)],m,M@Matrix.Translation(a)@(b-a).to_track_quat('X','Z').to_matrix().to_4x4(),n=n)
@made
def turned(name,prof,m,M,n=48): return _spun(name,prof,m,M,n=few(n),smooth=False)
def dock(p,M,node,pose=None):
    """node(name, make) hangs what make() builds on a moving part; pose(name) = how far that part has moved, for pictures"""
    q=pose or (lambda n: Matrix()); ti,dark,rub,och,coat=p['ti'],p['slate'],p['graph'],p['ochre'],p['coat']; U=up(M)
    # fixed: the flange on the ship's seat, the well with its rollers, the toothed ring, the light round it
    turned('dock_flange',[(FLOOR,.056),(FLOOR,BORE-.004),(LID-.014,BORE-.004),(LID+.002,BORE-.010),(LID+.0105,BORE-.010),(LID+.0105,SEAT-.024),(LID+.008,SEAT-.004),(LID-.002,SEAT-.001)],dark,U,56)
    gear('dock_teeth',RG,TEETH,.012,LID+.010,ti,M,inner=BORE-.002); torus('dock_light',SEAT-.0035,.0042,p['stat'],U@T(LID+.0065,0,0),k=5,n=56)
    for i in range(6): a=i*math.pi/3+.5; b=M@T(.170*math.cos(a),.170*math.sin(a),0)@Rt('Z',math.degrees(a)); block('dock_foot',(.030,.020,.030),dark,b@T(.008,0,-.060),6.); lathe('dock_roller',[(-.013,.004),(-.013,.017),(.013,.017),(.013,.004)],ti,b@T(0,0,-.013),n=14,smooth=False)
    def ring():
        R=M@q('dock_ring'); V=up(R)
        turned('dock_ring',[(.004,.158),(.004,.196),(.031,.204),(.031,RG-.013),(.0335,RG-.009),(.043,RG-.009),(.0455,RG-.013),(.0455,.170),(.043,.164),(.012,.158),(.004,.158)],dark,V,56)
        turned('dock_shaft',[(-.118,.004),(-.118,.044),(-.114,.047),(-.108,.047),(-.108,.021),(.004,.021),(.006,.052),(.016,.052),(.019,.046),(.019,.016)],ti,V,32); block('dock_shows',(.017,.0045,.002),p['stat'],R@T(.024,0,-.1185),4.)
        for a in(38,142,218,322): c,s=math.cos(math.radians(a)),math.sin(math.radians(a)); tube('dock_spoke',[R@Vector((.040*c,.040*s,.010)),R@Vector((.105*c,.105*s,.014)),R@Vector((.172*c,.172*s,.024))],[.014,.011,.013],dark,n=8,k=6,flat=.8)
        for i in range(8): a=(i+.5)*math.pi/4; hexa((.193*math.cos(a),.193*math.sin(a),.0455),R,ti)
        block('dock_index',(.013,.0055,.002),och,R@T(.193,0,.0465),4.)
        # the wheel that pushes it round, on a bracket, its motor on top
        W=R@Rt('Z',AT_WHEEL); r=RG+RW+.0006; tube('dock_bracket',[W@Vector((.196,-.030,.051)),W@Vector((r-.006,-.030,.054)),W@Vector((r+.024,0,.054)),W@Vector((r-.006,.030,.054)),W@Vector((.196,.030,.051))],.0085,dark,n=8,k=12)
        lathe('dock_motor',[(.044,.004),(.044,.023),(.048,.027),(.084,.027),(.090,.021),(.092,.001)],dark,W@T(r,0,0)@Rt('Y',-90),n=24,smooth=False); rod('dock_cable',(r-.010,0,.080),(.200,0,.050),.0048,rub,8,W)
        node('dock_wheel',lambda: (gear('dock_cog',RW,WHEEL,.013,LID+.0095,ti,W@T(r,0,0)@q('dock_wheel')),block('dock_dot',(.0045,.0045,.0015),och,W@T(r,0,0)@q('dock_wheel')@T(.017,0,LID+.0095),2.)))
        def rails():
            C=R@q('dock_rails')
            for s in(-1,1):
                tube('dock_rail',[C@Vector((-.150,.062*s,REST-.022)),C@Vector((-.128,.062*s,REST-.0105)),C@Vector((-.03,.062*s,REST-.0095)),C@Vector((.022,.062*s,REST-.0095)),C@Vector((.046,.062*s,REST-.020))],.0095,rub,n=10,k=12)
                for x in(-.105,.012): rod('dock_plunger',(x,.062*s,REST-.016),(x,.062*s,.004),.0062,ti,10,C)
            for x in(-.105,.012): rod('dock_tie',(x,-.062,REST-.024),(x,.062,REST-.024),.006,ti,8,C)
        node('dock_rails',rails)
        for s in(-1,1):
            for x in(-.105,.012): lathe('dock_damper',[(-.040,.004),(-.040,.0135),(.020,.0135),(.0235,.011),(.0235,.007)],dark,R@T(x,.062*s,0)@Rt('Y',-90),n=16,smooth=False)
        node('dock_pin',lambda: lathe('dock_key',[(.010,.0125),(REST-.014,.0125),(REST-.011,.0095),(REST-.004,.0095),(REST,.0130),(REST+.008,.0130),(REST+.014,.0080),(REST+.015,.001)],ti,R@q('dock_pin')@Rt('Y',-90),n=20,smooth=False))
        for s in(-1,1):
            n='l' if s>0 else 'r'; hx,hy,hz=HINGE; hy*=s
            for x in(-.034,.034): block('dock_ear',(.0085,.0165,.0165),dark,R@T(hx+x,hy-.004*s,hz-.005),5.)
            block('dock_step',(.050,.020,.0065),dark,R@T(hx,hy-.012*s,.0455),6.)
            A_=R@T(hx,hy,hz)@q('dock_arm_'+n)
            def arm(A_=A_,s=s,n=n):      # a column of three that slide in one another; a rack up its outer face
                rod('dock_axle',(-.047,0,0),(.047,0,0),.0085,ti,12,A_); block('dock_root',(.030,.0110,.014),dark,A_@T(0,0,.004),5.)
                block('dock_sleeve',(.0265,.0100,.040),coat,A_@T(0,0,.044),9.); block('dock_lip',(.0290,.0115,.0055),dark,A_@T(0,0,.0805),6.); block('dock_tick',(.012,.0014,.0035),och,A_@T(0,.0112*s,.0805),4.)
                def mid(B=A_@q('dock_mid_'+n),s=s,n=n):
                    block('dock_tube',(.0215,.0075,.039),ti,B@T(0,0,.046),9.); block('dock_lip2',(.0235,.0088,.0040),dark,B@T(0,0,.0845),6.)
                    for i in range(7): block('dock_rack',(.0050,.0016,.0019),dark,B@T(0,.0078*s,.026+i*.0085),4.)
                node('dock_mid_'+n,mid)
                def slide(B=A_@q('dock_slide_'+n),s=s,n=n):
                    block('dock_inner',(.0165,.0052,.044),ti,B@T(0,0,.056),9.)
                    H=B@T(0,0,ARM)@Rt('X',90*s)@Rt('Y',-90); lathe('dock_eye',[(-.0085,.024),(-.0085,.031),(-.006,.0335),(.006,.0335),(.0085,.031),(.0085,.024)],dark,H,n=24,smooth=False); lathe('dock_cap',[(-.0085,.026),(-.0135,.023),(-.0135,.0165),(-.0205,.0165),(-.0225,.0145),(-.0225,.001)],dark,H,n=20,smooth=False)
                    node('dock_hub_'+n,lambda: (lathe('dock_hub',[(-.007,.0235),(.012,.0235),(.012,.029),(.0165,.029)],ti,H@q('dock_hub_'+n),n=28,smooth=False),lathe('dock_face',[(.0162,.029),(.0245,.0275),(.0252,.0255),(.0252,.013),(.021,.011),(.021,.001)],rub,H@q('dock_hub_'+n),n=28,smooth=False)))
                node('dock_slide_'+n,slide)
            node('dock_arm_'+n,arm)
    node('dock_ring',ring)
PIVOT=dict(dock_ring=('',(0,0,0)),dock_wheel=('dock_ring',(-(RG+RW+.0006),0,0)),dock_rails=('dock_ring',(0,0,0)),dock_pin=('dock_ring',(0,0,0)))      # each moving part: what it hangs on, and where it turns, over the dish point
for n_,s_ in(('l',1),('r',-1)): PIVOT.update({'dock_arm_'+n_:('dock_ring',(HINGE[0],HINGE[1]*s_,HINGE[2])),'dock_mid_'+n_:('dock_arm_'+n_,(HINGE[0],HINGE[1]*s_,HINGE[2])),'dock_slide_'+n_:('dock_arm_'+n_,(HINGE[0],HINGE[1]*s_,HINGE[2])),'dock_hub_'+n_:('dock_slide_'+n_,(HINGE[0],HINGE[1]*s_,HINGE[2]+ARM))})
def lugs(p):
    """the two sockets in his flanks that the hubs go into, in his own axes turned as the dock's (nose along x), origin = his middle"""
    for s in(-1,1): H=T(HUB[0],0,HUB[2])@Rt('Z',90*s); _lathe('lug',[(.196,.0370),(.2075,.0352),(.2100,.0335),(.2100,.0300),(.2085,.0286),(.2030,.0286),(.2030,.001)],p['ti'],H,n=28,smooth=False); _lathe('lug_in',[(.2033,.0284),(.2036,.001)],p['graph'],H,n=28,smooth=False)
def poses(turn=0.,sink=0.,pin=0.,arm_l=0.,arm_r=0.,lift=0.,tilt=0.):
    """matrices for pictures. pin 0 down, 1 locked; arm: FOLD .. OPEN, + outwards; tilt + = he looks up"""
    P=dict(dock_ring=Rt('Z',turn),dock_wheel=Rt('Z',turn*TEETH/WHEEL),dock_rails=T(0,0,-sink),dock_pin=T(0,0,-.034*(1-pin)),dock_arm_l=Rt('X',-arm_l),dock_arm_r=Rt('X',arm_r),dock_mid_l=T(0,0,lift/2),dock_mid_r=T(0,0,lift/2),dock_slide_l=T(0,0,lift),dock_slide_r=T(0,0,lift),dock_hub_l=Rt('X',0),dock_hub_r=Rt('X',0)); return lambda n: P[n]
def sits(turn=0.,sink=0.,lift=0.,tilt=0.):
    """where his middle is, his nose along x"""
    h=Vector((HUB[0],0,.167+REST+HUB[2]-sink+lift)); return Rt('Z',turn)@Matrix.Translation(h)@Rt('Y',-tilt)@T(-HUB[0],0,-HUB[2])
