"""cabin.py: everything in sub 03 that a person touches, as distance fields: the driver's seat in the middle and one curved sofa for two along the back wall.
x forward, y left, z up, metres; the ball's middle is 0. Every size below comes from a body: hers (1.45 m) and grown-ups from a small woman to a tall man (5th percentile woman, 95th man:
NC State Ergonomics Center, Anthropometry Summary Tables: lower leg .35 to .47, seat to back of knee .44 to .55, hips .31 to .39, shoulders .41 to .57, elbow over the seat .19 to .29, reach .62 to .83)."""
from blend import *
R=1.15; DOOR=-.62
FLOOR=-.77                    # its top
HIP=.085                      # a hip joint over the cushion it sits on
SEAT=.375                     # cushion over the floor: a small woman's lower leg with a shoe on, so no one's thigh is pressed; hers reach the floor with the toes
DEPTH=.41                     # cushion before the backrest: shorter than a small woman's thigh, a hand is free behind her knee
Z0=FLOOR+SEAT                 # top of both cushions
DRIVER=(.16,0.,Z0+HIP)        # hip joints of the driver ...
REAR=(-.60,.54,Z0+HIP)        # ... and of who sits on the left of the sofa
GRIP=(.33,.262,.150)          # middle of a grip from the driver's hips: elbow at the side, forearm level
GAP=.012
def spine(z):      # how far the backrest's face lies behind the hips at height z over the cushion: filled at the loins, then leaning 14 degrees
    return np.interp(z,[-.10,.0,.10,.20,.32,.46],[-.150,-.150,-.128,-.142,-.180,-.226])
def pilot(X,Y,Z):      # the driver's cushions: a pan with raised sides and a front that falls away, a back that holds the loins and ends under the shoulder blades
    x,y,z=X-DRIVER[0],np.abs(Y),Z-Z0; top=-.018+.030*np.clip((y-.09)/.12,0,1)**2-.055*np.clip((x-.17)/.12,0,1)**2
    pan=smax(rbox([np.abs(x-.075)-.225,y-.235,np.abs(z+.05)-.09],.05),z-top,.03)
    w=np.interp(z,[0,.28,.46],[.225,.215,.165]); f=spine(z)+.55*y*y; back=smax(smax(rbox([np.abs(x-f+.030)-.034,y-w,np.abs(z-.225)-.225],.032),np.sqrt((np.maximum(y-.06,0))**2+(np.maximum(z-.32,0))**2)-.135,.03),-9.,.01)
    pad=limb(x,y,z+.0,[(-.10,.285,.205),(.17,.285,.212)],[.040,.040]); pad=smax(pad,.196-z,.012)
    return np.minimum(smin(pan,back,.035),pad)
def pilot_shell(X,Y,Z):      # what carries them: one bent shell, two arms that end under the grips, a foot on two rails
    x,y,z=X-DRIVER[0],np.abs(Y),Z-Z0; f=spine(z)+.55*y*y; w=np.interp(z,[0,.28,.46],[.245,.235,.18])
    s=smax(rbox([np.abs(x-f+.082)-.024,y-w,np.abs(z-.19)-.27],.022),np.sqrt((np.maximum(y-.06,0))**2+(np.maximum(z-.32,0))**2)-.150,.03); s=smin(s,rbox([np.abs(x-.055)-.235,y-.245,np.abs(z+.105)-.035],.03),.07)
    s=smin(s,limb(x,y,z,curve([(-.20,.20,.02),(-.17,.275,.12),(-.09,.290,.172),(.17,.290,.178),(.29,.270,.115)],20),np.full(21,.027)),.04)
    s=smin(s,rbox([np.abs(x-.02)-.085,y-.085,np.abs(z+.24)-.13],.04),.07); return smin(s,rbox([np.abs(x-.03)-.20,np.abs(y-.13)-.026,np.abs(z+SEAT-.012)-.018],.012),.03)
def _q(X,Y): return np.hypot(X+.02,Y)
def _z(X): return np.interp(X,[-.80,-.45,-.12,.0],[.435,.40,.215,.185])      # the back's upper edge over the cushion: shoulder blades behind, an arm rest at the open ends
def _wall(X,Y,Z): return np.sqrt(X*X+Y*Y+Z*Z)-(R-.030)
def _split(Y,g): return np.abs(np.abs(Y)-.305)-g
def sofa(X,Y,Z):      # one cushioned line round the back wall; the middle of its seat is a piece of its own and folds up over the way in
    y=np.abs(Y); q=_q(X,Y); z=Z-Z0; h=_z(X); c=.955+.17*np.clip(z,0,.5)-.022*np.exp(-((z-.13)/.09)**2)
    b=rbox([np.abs(q-c)-.058,np.abs(z-h/2+.05)-h/2-.05],.050); b=smax(b,X+.02,.06); b=smax(b,_wall(X,Y,Z),.02); b=smax(b,.010-np.abs(y-.305),.022)
    top=-.012-.05*np.clip((X+.33)/.12,0,1)**2; s=smax(smax(np.abs(z+.05)-.05,q-.93,.03),X+.205,.07); s=smax(s,z-top,.02); s=smax(s,.310-y,.030); s=smax(s,_wall(X,Y,Z),.02); return smin(s,b,.035)
def sofa_flap(X,Y,Z):
    z=Z-Z0; top=-.012-.05*np.clip((X+.33)/.12,0,1)**2; return smax(rbox([np.abs(X+.505)-.300,np.abs(Y)-.300,np.abs(z+.05)-.05],.035),z-top,.02)
def sofa_base(X,Y,Z):      # the plinth, set back so that heels find room; it leaves the way in free
    y=np.abs(Y); z=Z-Z0; q=_q(X,Y); s=smax(rbox([q-.86,np.abs(z+.115)-.030],.02),X+.25,.03); f=smax(rbox([q-.80,np.abs(z+.24)-.15],.03),X+.36,.04); s=smin(s,f,.05)
    s=smax(s,.320-y,.015); s=smax(s,.555-np.hypot(X-DOOR,Y),.02); return smax(s,_wall(X,Y,Z),.02)
FORMS=dict(sofa=sofa,sofa_flap=sofa_flap,sofa_base=sofa_base,pilot=pilot,pilot_shell=pilot_shell)
HINGE=(-.80,0.,Z0-.03)
def build(name,step=.0105): return made(FORMS,name,('cabin.py','blend.py'),[-1.2,-1.2,-.80],[.72,1.2,.35],step)
