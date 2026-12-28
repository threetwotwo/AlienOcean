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
def pilot_shell(X,Y,Z):      # what carries them: one bent shell, two arms that end under the grips, a foot on two rails
    x,y,z=X-DRIVER[0],np.abs(Y),Z-Z0; f=spine(z)+.55*y*y; w=np.interp(z,[0,.28,.46],[.245,.240,.232])
    s=smax(smax(rbox([np.abs(x-f+.082)-.024,y-w,np.abs(z-.19)-.27],.022),pillars(y,z,w)-.004,.02),-gap(y,z,.004),.020); s=smin(s,rbox([np.abs(x-.055)-.235,y-.245,np.abs(z+.105)-.035],.03),.07)
    s=smin(s,limb(x,y,z,curve([(-.20,.20,.02),(-.17,.275,.12),(-.09,.290,.172),(.17,.290,.178),(.29,.270,.115)],20),np.full(21,.027)),.04)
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
GAUGE=.105      # m from the depth gauge's middle to its rim: a hand's length across, its figures as tall as a fingernail
SCREEN=(.800,.335,.0); EYE=(DRIVER[0]+.06,0.,DRIVER[2]+.62)      # middle of the left screen, further off and larger than an arm's length away: the eye goes from reef to screen and back with little to refocus; the driver's eyes
def facing(at,to):      # axes of a plate that looks from at to the eye: away from it, sideways, up
    x=np.array(at,float)-np.array(to,float); x/=np.linalg.norm(x); y=np.cross([0,0,1.],x); y/=np.linalg.norm(y); return x,y,np.cross(x,y)
def dash(X,Y,Z):      # one dark sill along the glass from armrest to armrest: it closes the gap at the ball's seat, hides the bright arms outside from the driver's eyes and rises twice, for the screen on the left and the round depth gauge on the right; low in the middle, where the way ahead is
    y=np.abs(Y); q=np.hypot(X,Y); th=np.degrees(np.arctan2(y,X)); side=smooth(28,62,th); g=np.sqrt(np.maximum((R-.030)**2-Z*Z,.01))
    top=-.285+.075*side; inn=.883+.055*side; low=-.475+.02*side; s=smax(smax(inn-q,q-g,.02),np.maximum(Z-top-np.where(q<.95,.10,-.50)*(q-.95)*(1-side),low-Z+.55*np.maximum(.93-q,0)),.035); s=smax(s,.035-X,.04)      # before her it falls away towards the glass: in the steepest dive she looks over it
    x_,y_,z_=facing(SCREEN,EYE); D=[X-SCREEN[0],y-SCREEN[1],Z-SCREEN[2]]; a,b,c=[sum(v*k for v,k in zip(D,e)) for e in (x_,y_,z_)]      # in the screen's own axes
    e=np.maximum(-c-.105,0); rr=lambda u,v,r: np.sqrt(np.maximum(u+r,0)**2+np.maximum(v+r,0)**2)+np.minimum(np.maximum(u,v)+r,0)-r      # under the screen it draws back and in, clear of the knees
    pod=smax(rr(np.abs(b)-.200+.55*e,np.abs(c+.045)-.170,.050),np.abs(a-.050-.9*e)-.048-.10*np.maximum(.04-np.abs(c),0),.028); o=rr(np.abs(b)-.206,np.abs(c)-.133,.052); hood=smax(np.abs(o)-.009,np.maximum(a-.03,-a-.072*smooth(-.115,.03,c)+.012),.014)      # the hood goes round the screen's upper half and keeps the surface's light off it
    m=Y<0      # on the right a round housing: the depth gauge (sub_b.py gauge), a clock's case on a short neck, its visor over the upper half
    r_=np.hypot(b,c); case=smax(r_-(GAUGE+.020)+.30*np.maximum(a-.05,0),np.abs(a-.050)-.052,.026); neck=smax(rbox([np.abs(b)-.085+.12*np.clip(-c-.12,0,1),np.abs(c+.13)-.10,np.abs(a-.062)-.034],.03),-9.,.01); vis=smax(np.abs(r_-GAUGE-.022)-.009,np.maximum(a-.03,-a-.075*smooth(-.07,.05,c)+.012),.014)
    pod=np.where(m,smin(case,neck,.05),pod); hood=np.where(m,vis,hood)
    pod=smin(pod,hood,.022); pod=smax(pod,np.sqrt(X*X+Y*Y+Z*Z)-(R-.035),.02); return smin(s,pod,.10)
TOP=[(.555,-.176),(.60,-.166),(.70,-.146),(.80,-.138),(.86,-.170),(.93,-.285)]      # the console's top along its middle: a hand's breadth over the knees, rising away from her so that every control faces her
def console(X,Y,Z):      # a tongue that grows out of the sill between the screens to where a child's hand reaches from the sticks: compass, lamp lever, sonar plunger, charge dial
    y=np.abs(Y); t=np.interp(X,[q[0] for q in TOP],[q[1] for q in TOP]); w=np.interp(X,[.55,.70,.86,.95],[.112,.122,.105,.135]); d=np.interp(X,[.55,.62,.80,.90],[.034,.044,.075,.150])
    u=np.maximum(np.abs(X-.745)-.190+.05,0); v=np.maximum(y-w+.05,0); return smax(np.sqrt(u*u+v*v)-.05,np.maximum(Z-t,t-d-Z),.022)
def dash_all(X,Y,Z): return smin(dash(X,Y,Z),console(X,Y,Z),.05)
FORMS=dict(dash=dash_all,sofa=sofa,sofa_flap=sofa_flap,sofa_base=sofa_base,sofa_shell=sofa_shell,pilot=pilot,pilot_shell=pilot_shell)
HINGE=(-.80*WIDE,0.,Z0-.03)
HID=dict(sofa=sofa_shell,sofa_shell=sofa)      # each hides the other's inner side: those triangles go to what is seen
def build(name,step=.0105):
    V,F=made(FORMS,name,('cabin.py','blend.py'),[-1.2,-1.2,-.80],[1.15,1.2,.35],step,half=False)
    if name in HID: F=F[(HID[name](*V.T)>-.004)[F].any(1)]; u,i=np.unique(F,return_inverse=True); V,F=V[u],i.reshape(F.shape)
    return V,F
