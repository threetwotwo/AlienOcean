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
# THE CHAIR TO HER MEASURE (Gary, 28 Dec 2026: "Arm rest. Comfy. Chair comfy and functional."): the numbers are her own underside and back as she sits in the game (tools/ship_fit.gd writes her down, fit.py measures), and what the cushion gives: she sinks in 10 mm under her seat, 6 under her thighs.
from scipy.interpolate import PchipInterpolator as _P
_SP=_P([-.12,0,.085,.145,.205,.265,.33,.42,.54],[-.122,-.122,-.120,-.145,-.139,-.131,-.121,-.124,-.140])
def spine(z):      # how far the backrest's face lies behind the hips at height z over the cushion: filled at the loins, open to her shoulder blades
    return _SP(np.clip(z,-.12,.54))
def wrap(y): return 1.6*np.maximum(y-.12,0)**2      # its two wings come round her a little
def groove(u,w=.010): return .0065*np.exp(-(u/w)**2)      # where a cushion is sewn down
PACK=(.132,.112,.408,.062)      # the window in the driver's back: half its width, its floor and its top over the cushion, how round its corners are; she leans back and her pack goes through it. Her pack: .24 wide, .24 high, .115 deep (girl_pack.gd)
def gap(y,z,k=0.): return rbox([y-PACK[0]-k,np.abs(z-(PACK[1]+PACK[2])/2)-(PACK[2]-PACK[1])/2-k],PACK[3])
def crown(y,z,w,k=0.): return np.sqrt(np.maximum(y-w+.130,0)**2+np.maximum(z-.395-k,0)**2)-.130      # the back ends in one round line over both shoulders
def pilot(X,Y,Z):      # the driver's cushions: a hollow for her seat, sides that hold her thighs, a front that falls away before it meets her calves; a back sewn down in three bands
    x,y,z=X-DRIVER[0],np.abs(Y),Z-Z0; top=np.interp(x,[-.16,.0,.05,.10,.22],[.044,.038,.026,.011,.006])+.050*np.clip((y-.125)/.095,0,1)**2-.095*np.clip((x-.165)/.080,0,1)**2-groove(x-.055)-groove(x-.150)
    pan=smax(rbox([np.abs(x-.035)-.207,y-.247,np.abs(z+.020)-.080],.062),z-top,.030); pan=smax(pan,rbox([np.abs(x-.035)-.209,y-.249],.085),.03)
    w=np.interp(z,[0,.28,.50],[.232,.228,.220]); f=spine(z)+wrap(y)-groove(z-.105)-groove(z-.215)-groove(z-.325); back=smax(smax(rbox([np.abs(x-f+.040)-.044,y-w,np.abs(z-.260)-.265],.040),crown(y,z,w),.02),-gap(y,z),.036)
    return smin(pan,back,.022)
CUP_=(.495,.300); CUP_R=(.064,.045)      # where lever and stick stand, both sides: ahead, aside; half as long, half as wide: 2 cm clear of her knees
def pilot_shell(X,Y,Z):      # what carries the cushions: one sheet of bent wood, seat and back in a single curve, and two bent arms to the holders of lever and stick
    x,y,z=X-DRIVER[0],np.abs(Y),Z-Z0; f=spine(np.clip(z,.09,1))+wrap(y); w=np.interp(z,[0,.28,.46],[.246,.242,.234])
    s=smax(smax(rbox([np.abs(x-f+.092)-.013,y-w,np.abs(z-.225)-.312],.012),crown(y,z,w,.010),.02),-gap(y,z,.004),.016); s=smin(s,smax(rbox([np.abs(x-.020)-.218,y-.252,np.abs(z+.110)-.013],.012),rbox([np.abs(x-.020)-.218,y-.252],.090),.012),.090)
    return smin(s,limb(x,y,z,curve([(-.222,.205,.02),(-.195,.280,.080),(-.11,.302,.108),(.06,.303,.112),(.20,.302,.092),(.300,.300,.052)],25),np.linspace(.024,.020,26)),.035)
def pilot_foot(X,Y,Z):      # the dark iron: a holder at the end of each arm, a column, two runners that let the chair slide to who sits in it
    x,y,z=X-DRIVER[0],np.abs(Y),Z-Z0; a,b=CUP_R; q=np.hypot((x-CUP_[0]+DRIVER[0])/a,(y-CUP_[1])/b); s=smax((q-1)*b,np.abs(z-.050)-.036,.022)
    s=np.minimum(s,rbox([np.abs(x-.02)-.075,y-.075,np.abs(z+.245)-.135],.04)); return smin(s,rbox([np.abs(x-.03)-.20,np.abs(y-.13)-.026,np.abs(z+SEAT-.012)-.018],.012),.05)
REST=(.150,.293,(.250,.222))      # the armrests' middle: ahead of her hips, aside, over the cushion (left, right): under the thick of her forearm; in the game they ride on a soft spring and follow it
def rest(X,Y,Z):      # one of them: a long soft pad, hollow along its middle, its front end rolled off before the heel of her hand; 0 = the middle of its top
    y=np.abs(Y); return smax(rbox([np.abs(X)-.108,y-.046,np.abs(Z+.017)-.025],.023),Z-.008*np.clip(y/.040,0,1)**2+.016*np.clip((X-.055)/.055,0,1)**2+.006*np.clip((-X-.070)/.040,0,1)**2,.012)
def mat_(X,Y,Z): return smax(np.hypot((X-DRIVER[0]-.460)/.175,Y/.245)*.17-.17,np.abs(Z-FLOOR-.006)-.0085,.007)      # under her feet: she reaches it with the whole sole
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
GAUGE=.064; DEPTH_AT=(.800,-.284,-.052)      # the depth dial, small and plain (Gary, 28 Dec 2026: "Those can be more minimal"): m from its middle to its rim, its middle
SCREEN=(.800,.320,-.030); SCR=(.146,.090); EYE=(DRIVER[0]+.06,0.,DRIVER[2]+.62)      # middle of the left screen, further off and larger than an arm's length away: the eye goes from reef to screen and back with little to refocus; the driver's eyes
def facing(at,to):      # axes of a plate that looks from at to the eye: away from it, sideways, up
    x=np.array(at,float)-np.array(to,float); x/=np.linalg.norm(x); y=np.cross([0,0,1.],x); y/=np.linalg.norm(y); return x,y,np.cross(x,y)
def _ax(X,Y,Z,at): x_,y_,z_=facing(at,EYE); D=[X-at[0],Y-at[1],Z-at[2]]; return [sum(v*k for v,k in zip(D,e)) for e in (x_,y_,z_)]      # a screen's own axes: away from her eye, sideways, up
def rr(u,v,r): return np.sqrt(np.maximum(u+r,0)**2+np.maximum(v+r,0)**2)+np.minimum(np.maximum(u,v)+r,0)-r      # a rectangle with round corners
def pod(a,q,c,full,rim,up):
    """a housing like a pebble hollowed out in front: q = the outline seen from her eye (0 at its edge), full = how fat its back is, rim = how thick its wall; up = where its lid ends, it falls from there down the sides to a thin lip: it keeps the surface's light off the face"""
    t=np.clip(-q/.105,0,1); back=a-.014-full*np.sqrt(np.maximum(1-(1-t)**2,0)); lid=.012+.050*smooth(-.75*up,.95*up,c); s=smax(smax(q,back,.030),-a-lid,.014); return smax(s,-np.maximum(q+rim,a-.004),.010)
def neck(a,b,c,w,top): t=top-c; f=smooth(.02,.20,t); return smax(np.sqrt((b/(w*(.86+.9*f)))**2+((a-.040-.085*smooth(0,.19,t))/(.020+.018*f))**2)*.024-.024,c-top,.03)      # what carries it: a slim stalk that leans away from her knees and stands on the sill, in one long curve
def sill(X,Y,Z):      # one dark sill along the glass from armrest to armrest: it closes the gap at the ball's seat and hides the bright arms outside from the driver's eyes; low in the middle, where the way ahead is; at both ends it runs out like the tip of a ski
    y=np.abs(Y); q=np.hypot(X,Y); th=np.degrees(np.arctan2(y,X)); side=smooth(28,62,th); g=np.sqrt(np.maximum((R-.030)**2-Z*Z,.01)); end=smooth(.34,.03,X)
    top=-.285+.075*side-.030*end; inn=.883+.055*side; low=-.475+.02*side+.085*end; s=smax(smax(inn-q,q-g,.02),np.maximum(Z-top-np.where(q<.95,.10,-.50)*(q-.95)*(1-side),low-Z+.55*np.maximum(.93-q,0)),.048); return smax(s,.030-X,.085)      # before her it falls away towards the glass: in the steepest dive she looks over it
def dash(X,Y,Z):      # the sill and what grows out of it: the screen on the left, the round depth gauge (sub_b.py gauge) on the right, one family
    a,b,c=_ax(X,Y,Z,SCREEN); l=smin(pod(a,rr(np.abs(b)-SCR[0]-.020,np.abs(c)-SCR[1]-.020,.056),c,.044,.014,SCR[1]+.02),smax(neck(a,b,c,.034,-SCR[1]+.030),-.36-Z,.03),.035)
    a,b,c=_ax(X,Y,Z,DEPTH_AT); r=smin(pod(a,np.hypot(b,c)-GAUGE-.019,c,.040,.011,GAUGE),smax(neck(a,b,c,.023,-GAUGE+.025),-.36-Z,.03),.028); m=Y<0
    p=smax(np.where(m,r,l),np.sqrt(X*X+Y*Y+Z*Z)-(R-.035),.02); return smin(sill(X,Y,Z),p,.050)
def rail(X,Y,Z):      # the wood on it: one board from end to end along the glass, a window sill to lean on; 14 mm thick, it follows the soft form under it
    q=np.hypot(X,Y); s=sill(X,Y,Z); side=smooth(28,62,np.degrees(np.arctan2(np.abs(Y),X)))
    return smax(rr(rr(.115-X,(.883+.055*side)+.010-q,.035),np.abs(s)-.007,.0060),-.325-Z,.006)
TOP=[(.50,-.192),(.60,-.166),(.70,-.146),(.80,-.140),(.88,-.165),(.96,-.285)]      # the console's top along its middle: a hand's breadth over the knees, rising away from her so that every control faces her
BALL=(.832,0.,-.052); BALL_R=.118      # the glass ball on the console: the ship in small and what is round it, as large as her two hands can hold; its middle, its radius
from scipy.interpolate import PchipInterpolator as _P
_top=_P(*np.array(TOP).T); _deep=_P([.50,.60,.70,.80,.93],[.046,.052,.062,.090,.150])
def plan(X,Y):      # its outline from above: blown round what she uses. The key and the dial in the middle, lever and plunger at the sides, the compass beyond
    c=lambda x,y,r: np.hypot(X-x,Y-y)-r; return smin(smin(smin(c(.628,.069,.064),c(.628,-.069,.064),.05),c(.610,0,.080),.05),c(BALL[0],0,1.2*BALL_R),.060)
def console(X,Y,Z):      # a pebble that grows out of the sill between the screens to where a child's hand reaches from the sticks; no edge on it anywhere
    x=np.clip(X,.50,.93); t=_top(x)-.35*Y*Y; d=_deep(x)-1.2*Y*Y; return rr(rr(plan(X,Y),Z-t,.030),np.maximum(t-d-Z,X-.93),.028)
def lay(x,y,f=None):      # how high the console's top is at x, y: everything on it is set down on this
    f=f or console; x,y=np.broadcast_arrays(np.asarray(x,float),np.asarray(y,float)); lo=np.full(x.shape,-.215); hi=np.full(x.shape,-.10)
    for _ in range(22): m=(lo+hi)/2; k=f(x,y,m)<0; lo=np.where(k,m,lo); hi=np.where(k,hi,m)
    return (lo+hi)/2
def dash_all(X,Y,Z): return smin(dash(X,Y,Z),console(X,Y,Z),.05)
FORMS=dict(dash=dash_all,rail=rail,sofa=sofa,sofa_flap=sofa_flap,sofa_base=sofa_base,sofa_shell=sofa_shell,pilot=pilot,pilot_shell=pilot_shell,pilot_foot=pilot_foot,rest=rest,mat_=mat_)
HINGE=(-.80*WIDE,0.,Z0-.03)
HID=dict(sofa=sofa_shell,sofa_shell=sofa,dash=rail,rail=dash_all)      # each hides the other's inner side: those triangles go to what is seen
BOX=dict(dash=([-.12,-1.12,-.60],[1.12,1.12,.17]),rail=([-.12,-1.12,-.40],[1.12,1.12,-.10]),pilot=([-.18,-.30,-.56],[.46,.30,.16]),pilot_shell=([-.20,-.36,-.56],[.56,.36,.18]),pilot_foot=([-.20,-.38,-.80],[.60,.38,-.28]),rest=([-.13,-.06,-.06],[.13,.06,.02]),mat_=([.42,-.27,-.79],[.82,.27,-.74])); FINE=dict(dash=.0045,rail=.0045,pilot=.007,pilot_shell=.0062,pilot_foot=.0065,rest=.0035,mat_=.0045)      # where a form lies, so that nothing is worked out in empty air; how finely, for what she sees close by
def build(name,step=None):
    V,F=made(FORMS,name,('cabin.py','blend.py'),*BOX.get(name,([-1.2,-1.2,-.80],[1.15,1.2,.35])),step or FINE.get(name,.0105),half=False)
    if name in HID: F=F[(HID[name](*V.T)>-.004)[F].any(1)]; u,i=np.unique(F,return_inverse=True); V,F=V[u],i.reshape(F.shape)
    return V,F
