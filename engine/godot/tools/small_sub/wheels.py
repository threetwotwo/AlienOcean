"""wheels.py: what turns the clear ball (Gary: "how does the gyroscopic mechanism really work? solve this first"; plans/ships/r11/how_the_ball_works.jpg). Three wheels in the arch, set askew: together they turn the ball every way. The heavy floor keeps
it upright by itself, the wheels only help. Two run behind round windows in the arch, where the player sees them, the third under Atlas's dock. The tyre is made of small rollers, so it pushes one way and lets the ball slide the other.
x forward, y left, z up, metres. Nodes: wheel_l, wheel_r, wheel_t. Also here: the lid with the bore for Atlas's dock."""
from kit import *
import kit, chassis as ch
RW=ch.RW      # driving wheel: radius to the outside of its rollers
N_=Vector((ch.C_,0,ch.S_))      # across the arch
def fine(e,f):      # what is looked at from near keeps its roundness
    o=kit.ERR; kit.ERR=min(o,e) if o<=.005 else o; f(); kit.ERR=o
def seat(t,s):      # a wheel's own axes: x out from the ball, y along the axle, z the way it rolls, 45 degrees to the arch; origin = middle of the wheel. t = degrees from the arch's top
    a=math.radians(t); d=Vector((-math.cos(a)*ch.S_,math.sin(a)*s,math.cos(a)*ch.C_)); g=N_.cross(d); z=(N_*.7071+g*.7071*s).normalized(); y=z.cross(d); u=-.045 if t else 0.; at_=(d*(ch.R+RW)+N_*u); return Matrix.Translation(at_)@Matrix((d,y,z)).transposed().to_4x4()
WAY=((ch.WHEEL,1),(ch.WHEEL,-1),(0.,1))
def wheel(p,a,e):
    J=seat(a,e)@Rt('Z',90); n=10; h=.017; rr=RW-h      # now x is the axle; h = the rollers' thickest half
    lathe('gw_rim',[(-.024,.020),(-.024,.040),(-.017,RW-.030),(-.017,RW-.022),(.017,RW-.022),(.017,RW-.030),(.024,.040),(.024,.020)],p['ti'],J,n=36,smooth=False)
    if kit.ERR>.005: lathe('gw_roller',[(-.020,RW-.020),(-.016,RW-.006),(0,RW),(.016,RW-.006),(.020,RW-.020)],p['graph'],J,n=24,smooth=False)
    for i in range(n if kit.ERR<=.005 else 0):      # the rollers of its tyre: barrels whose bellies make one true circle
        t=2*math.pi*(i+.5)/n; L=rr*math.tan(math.pi/n)*.93; q=np.linspace(-L,L,5); prof=[(q[0],.002)]+[(x,math.sqrt(RW**2-x*x)-rr) for x in q]+[(q[-1],.002)]
        lathe('gw_roller',prof,p['graph'],J@Rt('X',math.degrees(t))@T(0,0,rr)@Rt('Z',90),n=7,smooth=False)
        ball('gw_key',(.010,.005,.012),p['slate'],J@Rt('X',math.degrees(2*math.pi*i/n))@T(0,0,rr-.005),e=3.,n=6)
    lathe('gw_hub',[(-.030,.001),(-.030,.020),(-.024,.026),(.024,.026),(.030,.020),(.030,.001)],p['slate'],J,n=24,smooth=False)
    for s in (-1,1):
        for i in range(3): ball('gw_mark',(.003,.008,.014),p['ochre'],J@Rt('X',120*i+15)@T(.0215*s,0,RW-.040)@Rt('Y',-9*s),e=3.5,n=8)      # three marks: one sees it turn
def bearings(p,a,e):      # what its axle turns in: a block each side
    J=seat(a,e)
    for y in (-90,90): lathe('gw_bed',[(.034,.001),(.034,.018),(.038,.022),(.068,.022),(.074,.016),(.074,.001)],p['slate'],J@Rt('Z',y),n=20,smooth=False); lathe('gw_axle',[(.018,.010),(.040,.010)],p['ti'],J@Rt('Z',y),n=12,smooth=False)
def lips(p):      # a soft lip along the covers' edge, lying on the glass: it keeps sand out of the wheels and wipes the ball as it turns, and it closes the gap to the eye
    for front,n in ((True,73),(False,65)): tube('lip',ch.lip(front,n),.0110,p['graph'],n=4,k=n)
def hull(p): fine(.0014,lambda: [bearings(p,a,e) for a,e in WAY]); fine(.0012,lambda: lips(p))      # what stands still
def moving(p,node):
    for (a,e),n in zip(WAY,('wheel_l','wheel_r','wheel_t')): node(n,lambda: fine(.0016,lambda: wheel(p,a,e)))
def lid(p):
    """the lid with the bore for Atlas's dock (the robots thread builds it): bore .212, floor 1.210 to 1.180 over the ball's middle with a hole of .055 for the disc that turns with him, a flat seat to .245 at 1.320"""
    U=T(ch.DK[0],0,ch.DK[1]-1.320)@Rt('Y',-90); spun('hatch_lid',[(1.190,.285),(1.275,.281),(1.306,.266),(1.318,.252),(1.320,.247)],p['shell'],U,n=48,smooth=False); spun('dock_seat',[(1.320,.247),(1.320,.215),(1.317,.212),(1.210,.212),(1.210,.055),(1.182,.055),(1.182,.200),(1.190,.285)],p['slate'],U,n=48,smooth=False); torus('hatch',.312,.016,p['ti'],U@T(1.302,0,0),k=10,n=72)
