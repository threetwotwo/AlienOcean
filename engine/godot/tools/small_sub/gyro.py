"""gyro.py: how the clear ball is held level (Gary 26 Dec 2026: "Where is the parts/mechanism that allows for it to act as gyroscope").
Three jobs, three kinds of part, each in plain sight:
 1. the gyroscope says where level is: a heavy wheel spins in two rings inside a small sealed glass ball in the deck behind the sofa (in the sea it would only churn water);
 2. two driving wheels, behind her left and right, turn the big ball every way it has to go: each is pressed on the glass by a spring, its tyre is made of small rollers so that it pushes up and down and lets the ball slide sideways;
 3. the roller bearings of the collar and the crown (gear.py) carry it.
x forward, y left, z up, metres. What moves is a node of its own: gyro_o (outer ring, turns about x), gyro_i (inner ring, about y), gyro_w (the wheel, about z), wheel_l, wheel_r."""
from kit import *
import kit, chassis as ch, gear
AT=ch.GYRO; GR=ch.GY_R      # the small ball: its middle and radius; chassis.py cuts its seat into the deck
RW=.138      # driving wheel: radius to the outside of its rollers
WAY=((149.,.6),(-149.,.6))      # where they touch: degrees round from straight ahead (left +), degrees up
def fine(e,f):      # what is looked at from near keeps its roundness
    o=kit.ERR; kit.ERR=min(o,e) if o<=.005 else o; f(); kit.ERR=o
def out(a,e): a,e=math.radians(a),math.radians(e); return Vector((math.cos(a)*math.cos(e),math.sin(a)*math.cos(e),math.sin(e)))
def seat(a,e):      # a wheel's own axes: x out from the ball, y along the axle, z up along the glass; origin = middle of the wheel
    d=out(a,e); y=Vector((-math.sin(math.radians(a)),math.cos(math.radians(a)),0)); z=d.cross(y); return Matrix.Translation(d*(ch.R+RW-.002))@Matrix((d,y,z)).transposed().to_4x4()
def coil(P,Q,R,turns,r,m,M):      # a pressed spring from P to Q; from afar a ribbed sleeve
    if kit.ERR>.005: tube('gw_coil',[P,(Vector(P)+Vector(Q))/2,Q],R*.93,m,M,n=8,k=2); return
    P,Q=Vector(P),Vector(Q); a=(Q-P).normalized(); u=a.orthogonal().normalized(); v=a.cross(u); t=np.linspace(0,1,int(turns*9)+1); pts=[P+(Q-P)*float(s)+u*(R*math.cos(2*math.pi*turns*s))+v*(R*math.sin(2*math.pi*turns*s)) for s in t]; fine(.0008,lambda: tube('gw_coil',pts,r,m,M,n=5,k=len(pts)))
def wheel(p,a,e):
    J=seat(a,e)@Rt('Z',90); n=12; h=.024; rr=RW-h      # now x is the axle; h = the rollers' thickest half
    lathe('gw_rim',[(-.026,.044),(-.026,.074),(-.019,RW-.043),(-.019,RW-.031),(.019,RW-.031),(.019,RW-.043),(.026,.074),(.026,.044)],p['ti'],J,n=36,smooth=False)
    if kit.ERR>.005: lathe('gw_roller',[(-.024,RW-.026),(-.020,RW-.008),(0,RW),(.020,RW-.008),(.024,RW-.026)],p['graph'],J,n=24,smooth=False)
    for i in range(n if kit.ERR<=.005 else 0):      # the rollers of its tyre: barrels whose bellies make one true circle
        t=2*math.pi*(i+.5)/n; L=rr*math.tan(math.pi/n)*.93; q=np.linspace(-L,L,5); prof=[(q[0],.002)]+[(x,math.sqrt(RW**2-x*x)-rr) for x in q]+[(q[-1],.002)]
        lathe('gw_roller',prof,p['graph'],J@Rt('X',math.degrees(t))@T(0,0,rr)@Rt('Z',90),n=8,smooth=False)
        ball('gw_key',(.013,.007,.017),p['slate'],J@Rt('X',math.degrees(2*math.pi*i/n))@T(0,0,rr-.005),e=3.,n=6)
    lathe('gw_hub',[(-.036,.001),(-.036,.036),(-.026,.045),(.026,.045),(.036,.036),(.036,.001)],p['slate'],J,n=24,smooth=False)
    for s in (-1,1):
        for i in range(3): ball('gw_mark',(.004,.011,.024),p['ochre'],J@Rt('X',120*i+15)@T(.0245*s,0,RW-.063)@Rt('Y',-9*s),e=3.5,n=8)      # three marks: one sees it turn
HINGE=(.142,0,-.112); SPR=((.170,0,.052),(.300,0,.088))      # in a wheel's own axes: what its cheeks swing on, and the spring from the cheeks' bridge to the post
def mount(p,a,e,s=1):
    """what holds a wheel: two cheeks on a hinge, a spring that presses it on the glass, and its motor on the axle"""
    J=seat(a,e); H=HINGE; A_,B_=(Vector(q) for q in SPR); d=(B_-A_); up=-math.degrees(math.atan2(d.z,d.x))
    for y in (-1,1):
        tube('gw_cheek',[(0,.052*y,0),(.070,.053*y,-.058),(H[0],.052*y,H[2])],[.034,.022,.030],p['slate'],J,n=10,k=12,flat=.42); tube('gw_cheek',[(0,.052*y,0),(.085,.053*y,.026),(A_.x,.050*y,A_.z)],[.034,.021,.022],p['slate'],J,n=10,k=12,flat=.42); lathe('gw_cap',[(.042,.028),(.064,.028),(.069,.023),(.069,.001)],p['ti'],J@Rt('Z',90*y),n=20,smooth=False)
    lathe('gw_hinge',[(-.078,.001),(-.078,.024),(.078,.024),(.078,.001)],p['ti'],J@T(*H)@Rt('Z',90),n=18,smooth=False)
    fine(.0009,lambda: (spun('gw_motor',[(.062,.040),(.066,.055),(.071,.058),(.136,.058),(.147,.053),(.152,.044),(.153,.024),(.158,.021),(.160,.001)],p['slate'],J@Rt('Z',90*s),n=24,smooth=False), spun('gw_band',[(.098,.0580),(.099,.0610),(.113,.0610),(.114,.0580)],p['ochre'],J@Rt('Z',90*s),n=24,smooth=False)))
    tube('gw_rod',[A_,(A_+B_)/2,B_],.012,p['ti'],J,n=10,k=6); coil(A_+d*.13,A_+d*.86,.027,5.,.0056,p['ochre'],J)
    for k in (.11,.88): lathe('gw_cup',[(-.004,.001),(-.004,.033),(.004,.033),(.004,.001)],p['slate'],J@Matrix.Translation(A_+d*k)@Rt('Y',up),n=18,smooth=False)
    tube('gw_bridge',[(A_.x,-.054,A_.z),tuple(A_),(A_.x,.054,A_.z)],.0165,p['ti'],J,n=10,k=5); return J
def stand(p,a,e):      # its foot on the deck: one casting under the hinge, a post behind the spring
    J=seat(a,e); hinge=J@Vector(HINGE); top=J@Vector(SPR[1]); d=out(a,0); y=Vector((-d.y,d.x,0)); part='cover_top' if abs(a)>60 else 'chassis'
    z=lambda q: ch.onto(part,[(q[0],q[1],q[2]+.16)],(0,0,-1.),0.)[0][2]
    b=hinge+d*.050; g=Vector((b.x,b.y,z(b))); g1=b-d*.10; g2=b+d*.10; s_=math.atan2(z(g1)-z(g2),.20); X=Vector((d.x*math.cos(s_),d.y*math.cos(s_),-math.sin(s_))); M=Matrix.Translation(g)@Matrix((X,y,X.cross(y))).transposed().to_4x4(); I=M.inverted()
    ball('gw_foot',(.150,.112,.020),p['slate'],M@T(0,0,.006),e=4.5,n=32)
    for s in (-1,1):
        q=M@Vector((.082,.068*s,.0)); tube('gw_post',[I@(top-(q-top)*.05),I@(top*.5+q*.5+d*.012),I@q],[.017,.016,.022],p['slate'],M,n=10,k=12); q=M@Vector((hinge-g).dot(X)*Vector((1,0,0))+Vector((0,.080*s,0))); tube('gw_ear',[I@(hinge+y*.068*s),I@((hinge+q)/2+y*.070*s*.0),I@q],[.030,.027,.030],p['slate'],M,n=10,k=8,flat=.5)
        for x in (-.112,.118): gear.bolt(M@Vector((x,.086*s,.0255)),X.cross(y),p['ti'],.012)
def well(p):
    """the gyroscope's seat in the deck: a turned ring that clamps its glass, bolts, and a bar on each side: a guard, and what one pulls up on when climbing over the stern"""
    M=T(*AT)@Rt('Y',tilt()); J=M@Rt('Y',-90); zt=sum(edge())/2+.008-AT[2]; c=math.sqrt(GR**2-(zt+.03)**2)      # the deck there, measured from the middle; J's x looks up
    spun('gy_ring',[(zt-.050,c+.018),(zt+.010,c+.056),(zt+.020,c+.055),(zt+.026,c+.046),(zt+.028,c+.008),(zt+.034,c-.002),(zt+.026,c-.008),(zt-.02,c-.010)],p['ti'],J,n=48)
    rb=GR-.014; lathe('gy_bowl',[(zt+.022,c-.009)]+[(-rb*math.cos(a),max(rb*math.sin(a),.001)) for a in np.linspace(math.acos(-(zt+.004)/rb),0,8)],p['graph'],J,n=40,smooth=False)      # inside the seat that chassis.py cuts, so nothing of the deck comes through
    for i in range(8): a=math.radians(45*i+22.5); gear.bolt(M@Vector(((c+.031)*math.cos(a),(c+.031)*math.sin(a),zt+.0265)),M.to_3x3()@Vector((0,0,1)),p['ti'],.0095)
    w=GR+.040; I=M.inverted()
    for s in (-1,1):
        F=[]      # each foot stands on the deck where the deck really is, square to it
        for x in (-.185,.185):
            q=M@Vector((x,w*s,.05)); g=Vector(ch.onto('cover_top',[tuple(q)],(0,0,-1.),0.)[0]); u=Vector(ch.onto('cover_top',[(g.x+.02,g.y,g.z+.05)],(0,0,-1.),0.)[0])-g; v=Vector(ch.onto('cover_top',[(g.x,g.y+.02,g.z+.05)],(0,0,-1.),0.)[0])-g; F.append((I@g,(I.to_3x3()@u.cross(v)).normalized()))
        (f0,n0),(f1,n1)=F; P=[f0,f0+n0*.045,(-.09,(w-.012)*s,GR-.045),(.0,(w-.014)*s,GR-.010),(.09,(w-.012)*s,GR-.045),f1+n1*.045,f1]; fine(.0017,lambda: tube('gy_bar',P,.0150,p['ti'],M,n=12,k=22)); g=[Vector(q) for q in cr([tuple(q) for q in P],45)[13:32]]; fine(.0017,lambda: tube('gy_grip',[tuple(q) for q in g],.0190,p['graph'],M,n=12,k=11))
        for a_,b_ in ((g[0],g[1]),(g[-1],g[-2])): lathe('gy_bead',[(-.007,.0145),(-.007,.0195),(-.003,.0225),(.003,.0225),(.007,.0190)],p['graph'],M@gear.at(a_,b_-a_),n=14,smooth=False)      # the rubber ends in a bead, not in a cut
        for f_,n_ in F: lathe('gy_root',[(-.006,.036),(.006,.034),(.010,.029),(.013,.020),(.022,.0165)],p['ti'],M@gear.at(f_,n_),n=18,smooth=False)
    for x in (-1,1): lathe('gy_pin',[(.186,.020),(.214,.020),(.220,.027),(GR-.012,.027)],p['ti'],T(*AT)@(Rt('Z',180) if x<0 else Matrix()),n=16,smooth=False)      # what the outer ring hangs in: fore and aft
def edge(): a=ch.onto('cover_top',[(AT[0]-.235,0.,.3),(AT[0]+.235,0.,.3)],(0,0,-1.),0.); return a[0][2],a[1][2]      # the deck behind and before the seat
def tilt(): a,b=edge(); return -math.degrees(math.atan2(b-a,.47))
def band(name,R,w,h,m,M,n=64): lathe(name,[(-w,R-h),(-w,R),(-w*.6,R+h*.5),(w*.6,R+h*.5),(w,R),(w,R-h),(-w,R-h)],m,M,n=n,smooth=False)
RO,RI,RF=.180,.148,.126      # outer ring, inner ring, rim of the wheel
def outer(p):      # stands upright across the ship, pins fore and aft; carries the inner ring at its left and right
    J=T(*AT); band('gy_o',RO,.0110,.012,p['ti'],J@Rt('Z',90)@Rt('Z',90))
    for x in (-1,1): lathe('gy_pin2',[(RO-.012,.013),(RO+.012,.013)],p['slate'],J@(Rt('Z',180) if x<0 else Matrix()),n=12,smooth=False)
def inner(p):
    J=T(*AT); band('gy_i',RI,.0105,.011,p['ochre'],J@Rt('Z',90))
    for s in (-1,1): lathe('gy_axle',[(.050,.015),(.110,.011),(RI-.008,.011)],p['ti'],J@Rt('Y',90*s),n=14,smooth=False); lathe('gy_nut',[(RI-.014,.021),(RI+.006,.021),(RI+.010,.015),(RI+.010,.001)],p['ti'],J@Rt('Y',90*s),n=14,smooth=False)
    for s in (-1,1): lathe('gy_cup',[(RI-.004,.018),(RO-.014,.018),(RO-.010,.013)],p['ti'],J@Rt('Z',90*s),n=14,smooth=False)
def rotor(p):      # the weight: a thick rim on a thin web, as a flywheel is
    J=T(*AT)@Rt('Y',-90); R=RF
    for s in (-1,1): lathe('gy_w',[(0,R),(.028*s,R),(.036*s,R-.008),(.034*s,R-.040),(.009*s,R-.048),(.009*s,.036),(.036*s,.030),(.042*s,.020),(.042*s,.001)],p['slate'],J,n=56,smooth=False)
    torus('gy_line',R,.0040,p['stat'],J,k=6,n=56)
    for i in range(5):
        for s in (-1,1): ball('gy_spot',(.0040,.0135,.0135),p['ochre'],J@Rt('X',72*i)@T(.0350*s,0,R-.024),e=2.4,n=8)
def hull(p):      # what stands still
    fine(.0020,lambda: well(p)); [(mount(p,a,e,1 if a>=0 else -1),stand(p,a,e)) for a,e in WAY]
def glass_ball(): fine(.0020,lambda: ball('gy_glass',(GR-.010,)*3,glass(),T(*AT),n=32))
def moving(p,node):
    [node(k,lambda g=g: fine(.0014,lambda: g(p))) for k,g in (('gyro_o',outer),('gyro_i',inner),('gyro_w',rotor))]
    for (a,e),n in zip(WAY,('wheel_l','wheel_r')): node(n,lambda: fine(.0016,lambda: wheel(p,a,e)))
def lid(p):
    """the lid with the bore for Atlas's dock (the robots thread builds it): bore .212, floor 1.210 to 1.180 over the ball's middle with a hole of .055 for the disc that turns with him, a flat seat to .245 at 1.320"""
    U=Rt('Y',-90); spun('hatch_lid',[(1.190,.285),(1.275,.281),(1.306,.266),(1.318,.252),(1.320,.247)],p['shell'],U,n=48,smooth=False); spun('dock_seat',[(1.320,.247),(1.320,.215),(1.317,.212),(1.210,.212),(1.210,.055),(1.182,.055),(1.182,.200),(1.190,.285)],p['slate'],U,n=48,smooth=False); torus('hatch',.312,.016,p['ti'],U@T(1.302,0,0),k=10,n=72)
