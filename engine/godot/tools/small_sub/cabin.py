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
SCREEN=(.700,.515,-.028); SCR=(.205,.114); DEEP=.122; EYE=(DRIVER[0]+.06,0.,DRIVER[2]+.62)      # middle of the left display (the right one is its mirror), half as wide, half as high: read in one glance, below the way ahead, outside of it (Gary, 28 Dec 2026: "Clear the middle part"; "Player should spend time looking at the ocean not the displays"); how deep the stage of the right one is; the driver's eyes
def facing(at,to):      # axes of a plate that looks from at to the eye: away from it, sideways, up
    x=np.array(at,float)-np.array(to,float); x/=np.linalg.norm(x); y=np.cross([0,0,1.],x); y/=np.linalg.norm(y); return x,y,np.cross(x,y)
def _ax(X,Y,Z,at): x_,y_,z_=facing(at,EYE); D=[X-at[0],Y-at[1],Z-at[2]]; return [sum(v*k for v,k in zip(D,e)) for e in (x_,y_,z_)]      # a display's own axes: away from her eye, sideways, up
def rr(u,v,r): return np.sqrt(np.maximum(u+r,0)**2+np.maximum(v+r,0)**2)+np.minimum(np.maximum(u,v)+r,0)-r      # a rectangle with round corners
def sill(X,Y,Z):      # the thick base along the glass from armrest to armrest: it closes the gap at the ball's seat and hides the bright arms outside from the driver's eyes; low in the middle, where the way ahead is
    y=np.abs(Y); q=np.hypot(X,Y); th=np.degrees(np.arctan2(y,X)); side=smooth(16,60,th); g=np.sqrt(np.maximum((R-.030)**2-Z*Z,.01)); end=smooth(.30,-.04,X)
    top=-.300+.095*side-.060*end; inn=.885+.035*side; low=-.475-.02*side+.085*end; s=smax(smax(inn-q,q-g,.02),np.maximum(Z-top-np.where(q<.95,.10,-.50)*(q-.95)*(1-side),low-Z+.55*np.maximum(.93-q,0)),.060); return smax(s,-X,.10)      # before her it falls away towards the glass: in the steepest dive she looks over it
def flank(X,y,Z):      # a display's outer side runs down into the base like the root of a wing
    x=facing(SCREEN,EYE); a=np.array(SCREEN)+x[0]*.085+x[1]*(SCR[0]-.05)-x[2]*.055; d=np.array([.10,.955,-.300])-a; P=[X-a[0],y-a[1],Z-a[2]]; h=np.clip(sum(p*k for p,k in zip(P,d))/(d@d),0,1); return np.sqrt(sum((p-h*k)**2 for p,k in zip(P,d)))-.100+.055*smooth(0,1,h)
def bed(b,c): return rr(np.abs(b)-SCR[0]-.006,np.abs(c)-SCR[1]-.006,.058)      # the opening in the padding; the frame that sits in it (sub_b.py bezel) closes it down to what her eye sees
def lid(c): return .012+.038*np.clip((c+SCR[1]+.020)/(2*SCR[1]+.040),0,1)      # how far the case comes out toward her at height c: a true plane, so that a straight frame lies on it
BROW=.052; LIP=.0068      # how far the brow reaches toward her over the case, half as thick
def browed(c):      # how much of it there is at height c: it comes out toward her at one even slope, so its two sides and the seam on them are straight lines from wherever one looks (29 Dec 2026: with a soft swing in and out of it they were bent like an S)
    t=np.clip((c+.135)/.239,0,1); return t*t/(t+.15)*1.15
def brow(X,Y,Z):
    """a low padded brow over each display (Gary, 29 Dec 2026: "Similar displays have a raised brow. What is the use of that. Is it a good fit here"): her roof is clear glass, so the surface's light falls on the screens all day; at dusk it keeps their glow off the glass ahead.
    It is drawn along her own lines of sight: from her eye it lies on the frame's upper edge, hides nothing of the picture and stands no higher than the case behind it. It is deepest in the middle and runs out down both sides"""
    a,b,c=_ax(X,np.abs(Y),Z,SCREEN); W,H=SCR; f=browed(c); u=rr(np.abs(b)-W,np.abs(c)-H,.052); out=-a-lid(c); ext=BROW*f*(1-.12*np.clip(b/W,-1.2,1.2)**2)
    t=np.clip(out/BROW,0,1.2); w=smooth(.0,.10,H-c); mid=.0222-.0050*w-.0065*(1-f)-.0060*smooth(-.03,-.13,out)-.0250*((1-w)*f*t**1.6+w*t**1.1)      # the middle of its thickness: it swells out of the case's top, passes over the frame, and bends down along her line of sight
    return smax(smax(np.abs(u-mid)-LIP,out-ext+.006*(1-f),.011),-out-.13,.02)+.004*(1-f)**2
def side(X,Y,Z,wing=True):      # what carries a display: it swells out of the base like a shoulder, no neck, no edge; under the display a padded roll, where a hand may rest and where the keys lie
    y=np.abs(Y); a,b,c=_ax(X,y,Z,SCREEN); W,H=SCR; b0=b; b=np.where(b<0,np.minimum(b+HEM,0.),b); q=rr(np.abs(b)-W-.024,np.abs(c)-H-.024,.075); t=np.clip(-q/.085,0,1)
    back=a-.052-.165*np.sqrt(np.maximum(1-(1-t)**2,0)); s=smax(smax(q,back,.045),-a-lid(c),.018)      # its lid keeps the surface's light off the face
    foot=smax(rr(rr(np.abs(b)-W-.010+.25*np.maximum(-c-H-.05,0),np.abs(c+H+.10)-.13,.07),np.abs(a-.075)-.085,.06),-.52-Z,.03); roll=rr(np.abs(b)-W-.012,np.hypot(a-.022,(c+H+.062)/1.12)-.056,.045)
    s=smin(smin(s,foot,.06),roll,.035); s=smin(s,flank(X,y,Z),.10) if wing else s; s=smax(s,-np.maximum(bed(b0,c),a-np.where(Y<0,DEEP,.012)),.010); return smin(s,brow(X,Y,Z),.014) if BROW else s      # left a pane of glass, right a dark stage for the light
def dash(X,Y,Z): return smin(sill(X,Y,Z),smax(side(X,Y,Z),np.sqrt(X*X+Y*Y+Z*Z)-(R-.035),.02),.090)
def root_of(P):
    """m along the skin from the line where a display's case grows out of the base: over 0 = base, under 0 = case. There the two hides are sewn together, and there the base's long seam ends (look/cabin_finish.gdshaderinc; build.py writes it into the points).
    Until 29 Dec 2026 the seam was drawn as a circle seen from above, wherever the skin looked up: it climbed over the cases' backs and broke off in the middle of the leather (Gary: "Cockpit artifacts and stitching could use cleaning")"""
    f=lambda q: side(*q,wing=False)-smin(sill(*q),flank(q[0],np.abs(q[1]),q[2]),.10); q=np.asarray(P,float).T; e=.002; g=np.stack([f(q+d[:,None])-f(q-d[:,None]) for d in np.eye(3)*e])/(2*e); n=np.stack([dash(*(q+d[:,None]))-dash(*(q-d[:,None])) for d in np.eye(3)*e]); n/=np.maximum(np.linalg.norm(n,axis=0),1e-9); g-=n*(g*n).sum(0)
    return f(q)/np.maximum(np.linalg.norm(g,axis=0),.35)
def stage(P): a,b,c=_ax(P[:,0],np.abs(P[:,1]),P[:,2],SCREEN); return (bed(b,c)<.004)&(a>-.004)&(a<np.where(P[:,1]<0,DEEP,.012)+.005)      # which points lie in a display's bed: they are black, whatever light falls in
HEM=.013      # m: how much wider the case is on the side of the way ahead: room for the seam and its thread between the frame and the round edge (29 Dec 2026: it ran over the edge there and broke up)
ROW=-SCR[1]-.050      # how far under a display's middle its controls lie: close under it, so that a hand on lever or stick covers none of them
def face(b,s=1,c=ROW):      # the dashboard's skin where she sees it at b, c of a display (s: 1 left, -1 right): the place and the way out of it
    x,y,z=facing(SCREEN,EYE); E=np.array(EYE); d=np.array(SCREEN)+b*y+c*z-E; d/=np.linalg.norm(d); t=np.arange(.3,1.2,.0005); v=dash(*(E[:,None]+d[:,None]*t)); k=int(np.argmax(v<0)); p=E+d*(t[k]-.0005*v[k]/(v[k]-v[k-1])); g=np.array([float(dash(*(p+e))-dash(*(p-e))) for e in np.eye(3)*.002]); m=np.array([1,s,1]); return p*m,g/np.linalg.norm(g)*m
KEYS=dict(call=(-.0382,1),lamps=(-.1672,1),sonar=(.046,-1),watch=(-.102,-1))      # her four controls, in the roll under the displays: Atlas and the lamps for the left hand, the sonar and the quiet watch for the right one
SIGNS=dict(call=(.0264,1),lamps=(-.1170,1),sonar=(-.014,-1),watch=(-.168,-1))      # each one's sign lies on the leather to its left, where the finger that works it does not cover it (Gary, 29 Dec 2026: "Maybe the sign can be separated"; "Need better spacing"): 12 mm from a sign to its control, 32 mm from one pair to the next, on both sides alike
def out(p):      # the way out of the dashboard's skin at p
    g=np.array([float(dash(*(p+e))-dash(*(p-e))) for e in np.eye(3)*.003]); return g/np.linalg.norm(g)
def thread(n=90,lim=41,over=0.):      # where the line of light runs: on the base's inner side, a hand under its edge, from one display to the other; places on the skin and the way out of it; over: so far over it
    d=np.linspace(-lim,lim,n); t=np.radians(d); z=-.345+.060*smooth(16,60,np.abs(d))+over; q=np.arange(.40,1.0,.001); r=np.array([q[int(np.argmax(dash(q*np.cos(a),q*np.sin(a),np.full_like(q,h))<0))] for a,h in zip(t,z)]); r=np.convolve(np.pad(r,5,'edge'),np.ones(11)/11,'valid'); P=np.stack([r*np.cos(t),r*np.sin(t),z],1); return P,np.array([out(p) for p in P])
FORMS=dict(dash=dash,sofa=sofa,sofa_flap=sofa_flap,sofa_base=sofa_base,sofa_shell=sofa_shell,pilot=pilot,pilot_shell=pilot_shell,pilot_foot=pilot_foot,rest=rest,mat_=mat_)
HINGE=(-.80*WIDE,0.,Z0-.03)
HID=dict(sofa=sofa_shell,sofa_shell=sofa)      # each hides the other's inner side: those triangles go to what is seen
BOX=dict(dash=([-.14,-1.16,-.62],[1.14,1.16,.26]),pilot=([-.18,-.30,-.56],[.46,.30,.16]),pilot_shell=([-.20,-.36,-.56],[.56,.36,.18]),pilot_foot=([-.20,-.38,-.80],[.60,.38,-.28]),rest=([-.13,-.06,-.06],[.13,.06,.02]),mat_=([.42,-.27,-.79],[.82,.27,-.74])); FINE=dict(dash=.0045,pilot=.007,pilot_shell=.0062,pilot_foot=.0065,rest=.0035,mat_=.0045)      # where a form lies, so that nothing is worked out in empty air; how finely, for what she sees close by
def build(name,step=None):
    V,F=made(FORMS,name,('cabin.py','blend.py'),*BOX.get(name,([-1.2,-1.2,-.80],[1.15,1.2,.35])),step or FINE.get(name,.0105),half=False)
    if name in HID: F=F[(HID[name](*V.T)>-.004)[F].any(1)]; u,i=np.unique(F,return_inverse=True); V,F=V[u],i.reshape(F.shape)
    return V,F
