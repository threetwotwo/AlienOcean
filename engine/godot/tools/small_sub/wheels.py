"""wheels.py: what holds the clear ball level (Gary 26 Dec 2026: "Where is the parts/mechanism that allows for it to act as gyroscope"; then "do we need a gyroscope at the back? Risk of too much noise": it is gone, and its guard bars, springs and motors with it).
Two driving wheels turn the ball every way it has to go. They sit in slots in the deck behind her, left and right, motors and springs under the deck: one sees the tyre on the glass, its axle in two bearings, and that it turns.
The tyre is made of small rollers, so it pushes up and down and lets the ball slide sideways. The rollers of the collar and the crown (gear.py) carry the ball.
x forward, y left, z up, metres. Nodes: wheel_l, wheel_r. Also here: the lid with the bore for Atlas's dock."""
from kit import *
import kit, chassis as ch
RW=ch.RW      # driving wheel: radius to the outside of its rollers
WAY=((ch.WAY[0],ch.WAY[1]),(-ch.WAY[0],ch.WAY[1]))      # where they touch: degrees round from straight ahead (left +), degrees up
def fine(e,f):      # what is looked at from near keeps its roundness
    o=kit.ERR; kit.ERR=min(o,e) if o<=.005 else o; f(); kit.ERR=o
def out(a,e): a,e=math.radians(a),math.radians(e); return Vector((math.cos(a)*math.cos(e),math.sin(a)*math.cos(e),math.sin(e)))
def seat(a,e):      # a wheel's own axes: x out from the ball, y along the axle, z up along the glass; origin = middle of the wheel
    d=out(a,e); y=Vector((-math.sin(math.radians(a)),math.cos(math.radians(a)),0)); z=d.cross(y); return Matrix.Translation(d*(ch.R+RW-.002))@Matrix((d,y,z)).transposed().to_4x4()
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
def bearings(p,a,e):      # what its axle turns in: a round cap each side of the slot, half sunk in the deck
    J=seat(a,e)
    for y in (-90,90):
        lathe('gw_bed',[(.049,.001),(.049,.033),(.054,.038),(.088,.038),(.096,.032),(.098,.022),(.098,.001)],p['slate'],J@Rt('Z',y),n=28,smooth=False); lathe('gw_nut',[(.095,.019),(.103,.019),(.107,.014),(.107,.001)],p['ti'],J@Rt('Z',y),n=18,smooth=False)
        lathe('gw_axle',[(.030,.016),(.052,.016)],p['ti'],J@Rt('Z',y),n=14,smooth=False)
def hull(p): fine(.0014,lambda: [bearings(p,a,e) for a,e in WAY])      # what stands still
def moving(p,node):
    for (a,e),n in zip(WAY,('wheel_l','wheel_r')): node(n,lambda: fine(.0016,lambda: wheel(p,a,e)))
def lid(p):
    """the lid with the bore for Atlas's dock (the robots thread builds it): bore .212, floor 1.210 to 1.180 over the ball's middle with a hole of .055 for the disc that turns with him, a flat seat to .245 at 1.320"""
    U=Rt('Y',-90); spun('hatch_lid',[(1.190,.285),(1.275,.281),(1.306,.266),(1.318,.252),(1.320,.247)],p['shell'],U,n=48,smooth=False); spun('dock_seat',[(1.320,.247),(1.320,.215),(1.317,.212),(1.210,.212),(1.210,.055),(1.182,.055),(1.182,.200),(1.190,.285)],p['slate'],U,n=48,smooth=False); torus('hatch',.312,.016,p['ti'],U@T(1.302,0,0),k=10,n=72)
