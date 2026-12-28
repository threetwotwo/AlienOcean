"""cabin.py: everything in sub 03 that a person touches, as distance fields: the driver's seat in the middle and one curved sofa for two along the back wall.
x forward, y left, z up, metres; the ball's middle is 0. Every size below comes from a body: hers (1.45 m) and grown-ups from a small woman to a tall man (5th percentile woman, 95th man:
NC State Ergonomics Center, Anthropometry Summary Tables: lower leg .35 to .47, seat to back of knee .44 to .55, hips .31 to .39, shoulders .41 to .57, elbow over the seat .19 to .29, reach .62 to .83)."""
from blend import *
import math
R=1.20; DOOR=-.62      # as far out as anything in the ball goes (4 cm into the glass)
WIDE=1.045      # the sofa and the sill were drawn for a ball of 1.11 m inside; now it is 1.16
FLOOR=-.77                    # its top
HIP=.085                      # a hip joint over the cushion it sits on
SEAT=.375                     # cushion over the floor: a small woman's lower leg with a shoe on, so no one's thigh is pressed; hers reach the floor with the toes
DEPTH=.41                     # cushion before the backrest: shorter than a small woman's thigh, a hand is free behind her knee
Z0=FLOOR+SEAT                 # top of both cushions
DRIVER=(.16,0.,Z0+HIP)        # hip joints of the driver ...
REAR=(-.627,.564,Z0+HIP)        # ... and of who sits on the left of the sofa
GRIP=(.33,.262,.150)          # middle of a grip from the driver's hips: elbow at the side, forearm level
GAP=.012
def spine(z):      # how far the backrest's face lies behind the hips at height z over the cushion: filled at the loins, then leaning 14 degrees
    return np.interp(z,[-.10,.0,.10,.20,.32,.46],[-.150,-.150,-.128,-.142,-.180,-.226])
PACK=(.132,.150,.050)      # the gap in the driver's back (half its width, its floor over the cushion, how round its corners are): open at the top like a seat in a fire engine, so that she sits down with her pack on. Her pack: .24 wide, .24 high, .115 deep (girl_pack.gd)
def gap(y,z,k=0.): return rbox([y-PACK[0]-k,PACK[1]-k-z],PACK[2])
def pillars(y,z,w): return np.sqrt(np.maximum(y-w+.075,0)**2+np.maximum(z-.375,0)**2)-.075      # the two sides end round
def pilot(X,Y,Z):      # the driver's cushions: a pan with raised sides and a front that falls away, a back that holds the loins and ends under the shoulder blades
    x,y,z=X-DRIVER[0],np.abs(Y),Z-Z0; top=-.018+.030*np.clip((y-.09)/.12,0,1)**2-.055*np.clip((x-.17)/.12,0,1)**2
    pan=smax(rbox([np.abs(x-.075)-.225,y-.235,np.abs(z+.05)-.09],.05),z-top,.03)
    w=np.interp(z,[0,.28,.46],[.225,.222,.215]); f=spine(z)+.55*y*y; back=smax(smax(rbox([np.abs(x-f+.030)-.034,y-w,np.abs(z-.225)-.225],.032),pillars(y,z,w),.02),-gap(y,z),.030)
    pad=limb(x,y,z+.0,[(-.10,.285,.205),(.17,.285,.212)],[.040,.040]); pad=smax(pad,.196-z,.012)
    return np.minimum(smin(pan,back,.035),pad)
CUP_=(.495,.262)      # where they stand, both sides: ahead, aside
def pilot_shell(X,Y,Z):      # what carries them: one bent shell, two arms that end under the grips, a foot on two rails
    x,y,z=X-DRIVER[0],np.abs(Y),Z-Z0; f=spine(z)+.55*y*y; w=np.interp(z,[0,.28,.46],[.245,.240,.232])
    s=smax(smax(rbox([np.abs(x-f+.082)-.024,y-w,np.abs(z-.19)-.27],.022),pillars(y,z,w)-.004,.02),-gap(y,z,.004),.020); s=smin(s,rbox([np.abs(x-.055)-.235,y-.245,np.abs(z+.105)-.035],.03),.07)
    s=smin(s,limb(x,y,z,curve([(-.20,.20,.02),(-.17,.275,.12),(-.09,.290,.172),(.17,.290,.178),(.265,.277,.130),(.325,.262,.040)],25),np.linspace(.027,.030,26)),.04); s=smin(s,rr(np.hypot(x-CUP_[0]+DRIVER[0],y-CUP_[1])-.060,np.abs(z-.050)-.036,.024),.030)
    s=smin(s,rbox([np.abs(x-.02)-.085,y-.085,np.abs(z+.24)-.13],.04),.07); return smin(s,rbox([np.abs(x-.03)-.20,np.abs(y-.13)-.026,np.abs(z+SEAT-.012)-.018],.012),.03)
def _q(X,Y): return np.hypot(X+.02,Y)
def _z(X): t=np.clip((-X-.02)/.60,0,1); return .185+.25*t*t*(3-2*t)      # the back's upper edge over the cushion: shoulder blades behind, falling in one curve to an arm rest at the open ends
def _wall(X,Y,Z): return np.sqrt(X*X+Y*Y+Z*Z)-(R-.030)
def _split(Y,g): return np.abs(np.abs(Y)-.305)-g
def _c(z): return .955+.17*np.clip(z,0,.5)-.022*np.exp(-((z-.13)/.09)**2)      # how far out the middle of the back stands at height z: it leans, and is filled at the loins
ROLL=.072      # so much of the cushion rolls over the upper edge of its shell
def sofa(X,Y,Z):      # one cushioned line round the back wall; the middle of its seat is a piece of its own and folds up over the way in
    A_,B_,X,Y=X,Y,X/WIDE,Y/WIDE
    y=np.abs(Y); q=_q(X,Y); z=Z-Z0; h=_z(X); c=_c(z)
    b=rbox([np.abs(q-c)-.058,np.abs(z-h/2+.05)-h/2-.05],.050); b=smax(b,X+.02,.06); b=smax(b,_wall(A_,B_,Z),.02); b=smax(b,.010-np.abs(y-.305),.022); b=smax(b,np.minimum(q-c+.006,(h-ROLL)-z),.022)
    top=-.012-.05*np.clip((X+.33)/.12,0,1)**2; s=smax(smax(np.abs(z+.05)-.05,q-.93,.03),X+.205,.07); s=smax(s,z-top,.02); s=smax(s,.310-y,.030); s=smax(s,_wall(A_,B_,Z),.02); return smin(s,b,.035)
LOW=-.125      # the shell's lower edge under the top of the cushion
def _arc(X,Y): return np.arctan2(np.abs(Y),-(X+.02))
def sofa_shell(X,Y,Z):      # what carries the cushions and what the sea sees of the sofa: one bent shell from arm rest to arm rest, pressed in once behind each place, its foot on the plinth
    A_,B_,X,Y=X,Y,X/WIDE,Y/WIDE
    y=np.abs(Y); q=_q(X,Y); z=Z-Z0; h=_z(X)-ROLL-.006; t=q-_c(z); H=h-LOW; v=(z-LOW)/H-.5
    s=rbox([np.abs(t-.014)-.038,np.abs(v)*H-H/2],.014); s=smax(s,X+.075,.03); u=np.abs(_arc(X,Y)); g=np.where(u<.5*(.27+.40),u-.245,np.abs(u-.86)-.44)
    k=rbox([g+0.*z,np.abs(v)*H-H*.5+.055],.060); s=smax(s,-smax(k,.029-t,.022),.030)
    f=smax(rbox([np.abs(q-.90)-.10,np.abs(z-LOW+.0)-.016],.014),X+.25,.03); f=smax(f,.555-np.hypot(A_-DOOR,B_),.02); return smax(smin(s,f,.05),_wall(A_,B_,Z)+.004,.01)
def sofa_flap(X,Y,Z):
    A_,B_,X,Y=X,Y,X/WIDE,Y/WIDE
    z=Z-Z0; top=-.012-.05*np.clip((X+.33)/.12,0,1)**2; return smax(rbox([np.abs(X+.505)-.300,np.abs(Y)-.300,np.abs(z+.05)-.05],.035),z-top,.02)
def sofa_base(X,Y,Z):      # the plinth, set back so that heels find room; it leaves the way in free
    A_,B_,X,Y=X,Y,X/WIDE,Y/WIDE
    y=np.abs(Y); z=Z-Z0; q=_q(X,Y); s=smax(rbox([q-.86,np.abs(z+.115)-.030],.02),X+.25,.03); f=smax(rbox([q-.80,np.abs(z+.24)-.15],.03),X+.36,.04); s=smin(s,f,.05)
    s=smax(s,.320-y,.015); s=smax(s,.555-np.hypot(A_-DOOR,B_),.02); return smax(s,_wall(A_,B_,Z),.02)
def smooth(a,b,v): t=np.clip((v-a)/(b-a),0,1); return t*t*(3-2*t)
GAUGE=.064; DEPTH_AT=(.800,-.272,-.052)      # the depth dial, small and plain (Gary, 28 Dec 2026: "Those can be more minimal"): m from its middle to its rim, its middle
SCREEN=(.800,.305,-.030); SCR=(.146,.090); EYE=(DRIVER[0]+.06,0.,DRIVER[2]+.62)      # middle of the left screen, further off and larger than an arm's length away: the eye goes from reef to screen and back with little to refocus; the driver's eyes
def facing(at,to):      # axes of a plate that looks from at to the eye: away from it, sideways, up
    x=np.array(at,float)-np.array(to,float); x/=np.linalg.norm(x); y=np.cross([0,0,1.],x); y/=np.linalg.norm(y); return x,y,np.cross(x,y)
def _ax(X,Y,Z,at): x_,y_,z_=facing(at,EYE); D=[X-at[0],Y-at[1],Z-at[2]]; return [sum(v*k for v,k in zip(D,e)) for e in (x_,y_,z_)]      # a screen's own axes: away from her eye, sideways, up
def rr(u,v,r): return np.sqrt(np.maximum(u+r,0)**2+np.maximum(v+r,0)**2)+np.minimum(np.maximum(u,v)+r,0)-r      # a rectangle with round corners
def pod(a,q,c,full,rim,up):
    """a housing like a pebble hollowed out in front: q = the outline seen from her eye (0 at its edge), full = how fat its back is, rim = how thick its wall; up = where its lid ends, it falls from there down the sides to a thin lip: it keeps the surface's light off the face"""
    t=np.clip(-q/.105,0,1); back=a-.014-full*np.sqrt(np.maximum(1-(1-t)**2,0)); lid=.012+.050*smooth(-.75*up,.95*up,c); s=smax(smax(q,back,.030),-a-lid,.014); return smax(s,-np.maximum(q+rim,a-.004),.010)
def neck(a,b,c,w,top): t=top-c; f=smooth(.03,.30,t); return smax(np.sqrt((b/(w*(.88+1.1*f)))**2+((a-.044-.034*smooth(0,.20,t))/(.024+.022*f))**2)*.026-.026,c-top,.03)      # what carries it: a stalk that spreads into the sill, in one long curve
def sill(X,Y,Z):      # one dark sill along the glass from armrest to armrest: it closes the gap at the ball's seat and hides the bright arms outside from the driver's eyes; low in the middle, where the way ahead is; at both ends it runs out like the tip of a ski
    y=np.abs(Y); q=np.hypot(X,Y); th=np.degrees(np.arctan2(y,X)); side=smooth(28,62,th); g=np.sqrt(np.maximum((R-.030)**2-Z*Z,.01)); end=smooth(.34,.03,X)
    top=-.285+.075*side-.030*end; inn=.883+.055*side; low=-.475+.02*side+.085*end; s=smax(smax(inn-q,q-g,.02),np.maximum(Z-top-np.where(q<.95,.10,-.50)*(q-.95)*(1-side),low-Z+.55*np.maximum(.93-q,0)),.048); return smax(s,.030-X,.085)      # before her it falls away towards the glass: in the steepest dive she looks over it
def dash(X,Y,Z):      # the sill and what grows out of it: the screen on the left, the round depth gauge (sub_b.py gauge) on the right, one family
    a,b,c=_ax(X,Y,Z,SCREEN); l=smin(pod(a,rr(np.abs(b)-SCR[0]-.020,np.abs(c)-SCR[1]-.020,.056),c,.044,.014,SCR[1]+.02),smax(neck(a,b,c,.042,-SCR[1]+.030),-.40-Z,.05),.035)
    a,b,c=_ax(X,Y,Z,DEPTH_AT); r=smin(pod(a,np.hypot(b,c)-GAUGE-.019,c,.040,.011,GAUGE),smax(neck(a,b,c,.029,-GAUGE+.025),-.40-Z,.05),.030); m=Y<0
    p=smax(np.where(m,r,l),np.sqrt(X*X+Y*Y+Z*Z)-(R-.035),.02); return smin(sill(X,Y,Z),p,.050)
def rail(X,Y,Z):      # the wood on it: one board from end to end along the glass, a window sill to lean on and to set a mug on; 14 mm thick, it follows the soft form under it
    q=np.hypot(X,Y); s=sill(X,Y,Z); side=smooth(28,62,np.degrees(np.arctan2(np.abs(Y),X)))
    return smax(rr(rr(.115-X,(.883+.055*side)+.010-q,.035),np.abs(s)-.007,.0060),-.325-Z,.006)
TOP=[(.50,-.192),(.60,-.166),(.70,-.146),(.80,-.140),(.88,-.165),(.96,-.285)]      # the console's top along its middle: a hand's breadth over the knees, rising away from her so that every control faces her
BALL=(.812,0.,-.062); BALL_R=.100      # the glass ball on the console: the ship in small and what is round it, as large as her two hands can hold; its middle, its radius
from scipy.interpolate import PchipInterpolator as _P
_top=_P(*np.array(TOP).T); _deep=_P([.50,.60,.70,.80,.93],[.046,.052,.062,.090,.150])
def plan(X,Y):      # its outline from above: blown round what she uses. The key and the dial in the middle, lever and plunger at the sides, the compass beyond
    c=lambda x,y,r: np.hypot(X-x,Y-y)-r; return smin(smin(smin(c(.628,.069,.064),c(.628,-.069,.064),.05),c(.610,0,.080),.05),c(BALL[0],0,.120),.060)
def console(X,Y,Z):      # a pebble that grows out of the sill between the screens to where a child's hand reaches from the sticks; no edge on it anywhere
    x=np.clip(X,.50,.93); t=_top(x)-.35*Y*Y; d=_deep(x)-1.2*Y*Y; return rr(rr(plan(X,Y),Z-t,.030),np.maximum(t-d-Z,X-.93),.028)
def lay(x,y,f=None):      # how high the console's top is at x, y: everything on it is set down on this
    f=f or console; x,y=np.broadcast_arrays(np.asarray(x,float),np.asarray(y,float)); lo=np.full(x.shape,-.215); hi=np.full(x.shape,-.10)
    for _ in range(22): m=(lo+hi)/2; k=f(x,y,m)<0; lo=np.where(k,m,lo); hi=np.where(k,hi,m)
    return (lo+hi)/2
def dash_all(X,Y,Z): return smin(dash(X,Y,Z),console(X,Y,Z),.05)
FORMS=dict(dash=dash_all,rail=rail,sofa=sofa,sofa_flap=sofa_flap,sofa_base=sofa_base,sofa_shell=sofa_shell,pilot=pilot,pilot_shell=pilot_shell)
HINGE=(-.80*WIDE,0.,Z0-.03)
HID=dict(sofa=sofa_shell,sofa_shell=sofa,dash=rail,rail=dash_all)      # each hides the other's inner side: those triangles go to what is seen
BOX=dict(dash=([-.12,-1.12,-.60],[1.12,1.12,.17]),rail=([-.12,-1.12,-.40],[1.12,1.12,-.10])); FINE=dict(dash=.0045,rail=.0045)      # where a form lies, so that nothing is worked out in empty air; how finely, for what she sees close by
def build(name,step=None):
    V,F=made(FORMS,name,('cabin.py','blend.py'),*BOX.get(name,([-1.2,-1.2,-.80],[1.15,1.2,.35])),step or FINE.get(name,.0105),half=False)
    if name in HID: F=F[(HID[name](*V.T)>-.004)[F].any(1)]; u,i=np.unique(F,return_inverse=True); V,F=V[u],i.reshape(F.shape)
    return V,F
