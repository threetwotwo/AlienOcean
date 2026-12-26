"""gear.py: what is bolted to the outside of sub 03 (26 Dec 2026, Gary: "Ship should match atlas in quality. Chassis needs upgrading. Parts too"). Each part names its job.
x forward, y left, z up, metres. Rotor: Atlas's own jet (tools/atlas/parts.py), so that ship and scout share it."""
from kit import *
import kit, chassis as ch
def out_of(d): return Vector((1,0,0)).rotation_difference(Vector(d).normalized()).to_matrix().to_4x4()      # turns a part made along x to look along d
def at(p,d): return Matrix.Translation(Vector(p))@out_of(d)
def bolt(p,d,m,r=.011):
    """a flat hex head on its washer: seen under a metre and a half"""
    lathe('bolt',[(-.002,r*1.5),(.0035,r*1.45),(.0045,r),(.0115,r*.92),(.0115,.0001)],m,at(p,d),n=6,smooth=False)
def bearing(p,mats):
    """what the ball turns on: a hard ball in a cup, free to roll every way, pressed against the glass"""
    p=Vector(p); d=p.normalized(); M=at(d*ch.R,d); lathe('cup',[(.016,.026),(.013,.036),(.018,.050),(.034,.054),(.082,.054),(.093,.050),(.099,.040),(.101,.016),(.107,.013),(.108,.001)],mats['graph'],M,n=20,k=16); lathe('cup_ring',[(.0145,.037),(.0125,.043),(.017,.0505)],mats['ti'],M,n=20,k=5); ball('roller',(.026,.026,.026),mats['ti'],M@T(.026,0,0),n=16)
def bearings(mats):      # in the collar all round and in the crown: from every side something holds it
    f=[12,62,101,127,162]; e=math.radians(-11)
    for a in f:
        a_=math.radians(a); el=math.radians(-24.5) if a<30 else e
        for s in (-1,1): bearing((math.cos(a_)*math.cos(el),math.sin(a_)*math.cos(el)*s,math.sin(el)),mats)
    e=math.acos(.372/ch.R)
    for a in (0,120,240): a_=math.radians(a); bearing((math.cos(a_)*math.cos(e),math.sin(a_)*math.cos(e),math.sin(e)),mats)
def hold(a,b,o,m,r=.016):
    """to hold on to: a rubber grip with rings for wet hands between two metal feet; 45 mm of air behind it for a glove"""
    a,b,o=Vector(a),Vector(b),Vector(o); L=b-a; P=[a,a+o*.72+L*.035,a+o+L*.16,a+o+L*.5,a+o+L*.84,b+o*.72-L*.035,b]; tube('hold',P,r*.86,m['ti'],n=10,k=26); g=[a+o+L*t for t in np.linspace(.15,.85,9)]; 
    n=15; tube('grip_out',[a+o*(1+.0)+L*t for t in np.linspace(.17,.83,n)],[r*(1.13 if i%2 else 1.0) for i in range(n)],m['graph'],n=12,k=n)
    for p,q in ((a,o),(b,o)): lathe('foot',[(-.004,r*2.3),(.006,r*2.3),(.010,r*1.8),(.016,r*1.1)],m['ti'],at(p,q),n=16,k=6)
def lifting_eye(p,d,m,r=.034):
    """where the ship's crane hooks on"""
    M=at(p,d); lathe('eye_foot',[(-.004,r*1.15),(.010,r*1.10),(.016,r*.7),(.020,.001)],m['ti'],M,n=16,k=8); torus('eye_ring',r*.78,r*.24,m['ti'],M@T(.016+r*.78,0,0)@Rt('Z',90),k=8,n=20)
def lamp_guard(m,s):
    """two bars before the lamps: they take the knock when she noses into a rock"""
    lo,hi=ch.HEAD[0],ch.HEAD[1]; q=ch.OUT_L+.010; h=ch.HEAD[2]-.030
    for f in (lo+(hi-lo)*.115,lo+(hi-lo)*.60,lo+(hi-lo)*.90):
        t=math.radians(f); c=lambda r,z: (r*math.cos(t),r*math.sin(t)*s,ch.Z_L+z); tube('guard',[c(q-.030,-h),c(q+.004,-h*.86),c(q+.012,0),c(q+.004,h*.86),c(q-.030,h)],.0105,m['ti'],n=8,k=12)
def fender(m):
    """a rubber strip on the bumper, and the ring a tow line goes through"""
    f=np.linspace(-15,15,25); P=[(1.385*math.cos(math.radians(a)),1.385*math.sin(math.radians(a)),-.622+.0*a) for a in f]; tube('fender',P,[.030 if i%2 else .025 for i in range(25)],m['graph'],n=12,k=25,flat=1.5)
    lifting_eye((1.335,0,-.745),(.8,0,-.6),m,.040)
def louvres(m):
    """the batteries' heat goes out here: slits with lips that look down, so no sand falls in"""
    for s in (-1,1):
        for k in range(4): x=-1.40-.052*k; z=ch.onto('cover_top',[(x,.40*s,.2)],(0,0,-1.),0.)[0][2]; ball('louvre',(.020,.095,.010),m['graph'],T(x,.40*s,z+.002)@Rt('Y',-24),e=3.2,n=16)
def plate(m):
    """the stern board: the charge light deep in a dark frame, and a step under it for whoever climbs up from behind"""
    hold((-1.80,-.20,-.735),(-1.80,.20,-.735),(-.10,0,.0),m,.017)
def lips(m):
    """turned rings where water goes in and out: round the rotors' sockets and at both ends of the lift fans' tubes"""
    for s in (-1,1):
        spun('lip',[(-1.62,.505),(-1.70,.506),(-1.770,.498),(-1.788,.478),(-1.786,.420),(-1.772,.398),(-1.72,.394)],m['slate'],T(0,ch.ROTOR[1]*s,ch.ROTOR[2]),n=48)
        for z,k in ((.345,1),(-.335,-1)): spun('lip',[(-.10,.292),(-.02,.292),(.0,.285),(.004,.268),(-.004,.246),(-.03,.236),(-.09,.234)],m['slate'],T(ch.LIFT[0],ch.LIFT[1]*s,ch.LIFT[2]+z)@Rt('Y',-90*k),n=36 if k>0 else 24)
def tanks(m):
    """what she stands on: two long pressure tubes, batteries and ballast, so the weight hangs low and she never rolls over. Each leg ends in a clamp; a rubber sole takes the sand"""
    y,z,r=ch.TANK
    for s in (-1,1):
        J=T(0,y*s,z); e=np.radians(np.linspace(0,90,12)); spun('tank',[(-1.40-.13*math.cos(a),max(r*math.sin(a),.001)) for a in e]+[(.90+.15*math.cos(a),max(r*math.sin(a),.001)) for a in e[::-1]],m['under'],J,n=26,smooth=False)
        for x0 in (-1.40,.90): spun('tank_seam',[(-.014,r-.004),(-.011,r+.007),(.011,r+.007),(.014,r-.004)],m['graph'],J@T(x0,0,0),n=26,smooth=False)
        for x0 in (-1.08,.36): spun('clamp',[(-.085,r-.006),(-.083,r+.022),(-.070,r+.030),(.070,r+.030),(.083,r+.022),(.085,r-.006)],m['slate'],J@T(x0,0,0),n=26,smooth=False)
        ball('sole',(1.12,.062,.030),m['graph'],J@T(-.26,0,-r-.004),e=5,n=20)
def details(m):
    lips(m); tanks(m)
    for s in (-1,1):
        for k in range(12):      # round the sockets
            a=math.radians(15+30*k); bolt((-1.787,ch.ROTOR[1]*s+.450*math.cos(a),ch.ROTOR[2]+.450*math.sin(a)),(-1,0,0),m['ti'])
        lamp_guard(m,s); q=ch.RIB[int(.085*(len(ch.RIB)-1))]; o=Vector((-.75,.65*s,.12)); p=ch.onto('chassis',[Vector((q[0],q[1]*s,q[2]))+o*.5],-o.normalized(),0.)[0]; lifting_eye(p,o,m)
        for x0 in (-1.13,-1.03,.31,.41): bolt((x0,(ch.TANK[0]+ch.TANK[2]+.030)*s,ch.TANK[1]),(0,s,0),m['ti'],.013)
        lathe('valve',[(-.03,.050),(.012,.050),(.018,.044),(.018,.030),(.034,.028),(.038,.022),(.038,.001)],m['ti'],at((ch.TANK_END,ch.TANK[0]*s,ch.TANK[1]),(-1,0,0)),n=20,k=14)      # the tubes are filled here
    for k in range(10): a=math.radians(18+36*k); bolt((.405*math.cos(a),.405*math.sin(a),1.166+ch.UP),(0,0,1),m['ti'])      # round the crown
    for k in range(16): a=math.radians(11.25+22.5*k); bolt((ch.DOOR+.585*math.cos(a),.585*math.sin(a),-1.066+ch.LOW),(0,0,-1),m['ti'])      # round the way in
    bearings(m); fender(m); louvres(m); plate(m)
