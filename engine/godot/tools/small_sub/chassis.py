"""chassis.py: the big forms of sub 03 "Observer", third body (Gary 27 Dec 2026: "chassis obstructs the view when driving"; "maybe a seamoth type kind of chassis"; "one unified system working seamlessly"; tapped "3: Fish tail"; "Refine the tail to make it less
angular, softer shapes. Add more functionality through complexity without adding too much noise"; "somewhat heavy duty and reliable vessel for observation"; "Start with the silhouette again, and then its underlying mechanisms and parts joining things together. Also keep in mind the human design").
A boxfish: the clear ball is its head, one arch holds it at its widest point and leans back, a deep body lies low behind her, a short tail steers. Nothing stands before her.
One dark frame carries everything; covers lie over it as plates with one even seam, cut from the same field, so they always fit. Lamp and engine turn on one axle across the ship at the height of her lap.
x forward, y left, z up, metres; the ball's middle is 0; every form is written for y >= 0 and mirrored."""
import os
import numpy as np
from blend import *
R=1.26; THICK=.100      # the clear ball outside and its glass, good for 200 m: (glass / radius) squared decides (plans/ships/r11). Gary 28 Dec 2026: "make the glass dome a bit bigger so it hugs the frame more closely"; it was 1.205
AIR=.012; NEAR=.010; GAP=.007; IN=.024      # between the ball and the lips it turns in; so much further off lie the covers; half of a seam; how deep the frame lies under the covers
LEAN=np.radians(28.); C_,S_=np.cos(LEAN),np.sin(LEAN)      # the arch leans back
AX=np.array([0.,1.80,-.30]); HUB=1.44      # the axle of lamp and engine: middle of the engine; where the arch's hub ends
TJ=np.array([-1.80,0.,-.56])      # the tail's hinge
DK=(-.745,1.32)      # Atlas's dock: x, and the height of its rim
PORT=np.array([-S_,0.,-C_]); PORT_R=.420      # the round way in, let into the ball low behind her: its direction from the middle, its radius in the glass
DOOR=float(PORT[0]*R)
TANK=(.79,-1.215,.165,-1.36,.02)      # water tanks and feet: y, z, radius, back end, front end
GILLS=(.150,.135,.105); GX,GZ=.915,-.468; HOLDS=(30,45,60); WHEEL=75.; RW=.068      # handholds up the arch and the window of the ball's wheel, degrees from the top; the wheel's radius
RAM=((-1.50,.40,-.42),(-.20,.125,.05))      # a ram that swings the tail: where it hangs on the body; where it holds the tail, from the tail's hinge
LID=(-1.415,.225,.300)      # the lid for what she collects: middle, half length, half width
ip=np.interp
def lay(X,Z): return X*C_+Z*S_,-X*S_+Z*C_      # across the arch, along it
def hypot3(X,Y,Z): return np.sqrt(X*X+Y*Y+Z*Z)
def flow(s,V,n=64):      # a smooth line through even places 0..1
    Q=curve(np.c_[np.linspace(0,1,len(V)),V],n); return np.interp(s,Q[:,0],Q[:,1])
def soft(p,q,a,b,n):      # distance to a soft box outline
    u,v=np.maximum(np.abs(p)/a,1e-6),np.maximum(np.abs(q)/b,1e-6); r=(u**n+v**n)**(1/n); g=np.sqrt((u**(n-1)/a)**2+(v**(n-1)/b)**2)/r**(n-1); return (r-1)/np.maximum(g,1/np.maximum(a,b))
def cut(*L,k=.008):      # inside all of these
    d=L[0]
    for q in L[1:]: d=smax(d,q,k)
    return d
def port(X,y,Z): a=X*PORT[0]+Z*PORT[2]; return np.where(a>0,np.sqrt(np.maximum(X*X+y*y+Z*Z-a*a,0)),9.)      # distance from the line through the way in
# ---- the arch
def on_arch(X,y,Z): u,w=lay(X,Z); return u,np.sqrt(y*y+w*w),np.degrees(np.arctan2(y,w))      # across it, out from the ball, degrees from its top
def arch(X,y,Z):
    """soft on its back, crisp at its two rims, straight from the crown to the axle; below it the band turns back into the body"""
    u,r,t=on_arch(X,y,Z); to=106.; u=u+.20*np.clip((t-62)/44,0,1.2)**2-.03*np.sin(np.clip(t/70,0,1)*np.pi); s=np.clip(t/to,0,1); f,b=flow(s,(.17,.17,.22,.20)),flow(s,(.17,.21,.34,.44)); m=(f-b)/2; h=(f+b)/2
    o=1.425+ip(t,[0,50,95,to],[0,0,.03,0]); d=np.maximum(r-o+.34*((u-m)**2)/h,np.abs(u-m)-h); d=smax(d,R+AIR+NEAR-hypot3(X,y,Z),.02); d=smax(d,(np.abs(u-m)-h+r-o+.06)*.75,.03); return smax(d,(t-to)*np.pi/180*1.3,.10)
def hub(X,y,Z): return cut(np.sqrt((X-AX[0])**2+(Z-AX[2])**2)-.225,y-HUB,1.0-y,k=.03)
def boss(X,y,Z): q=np.sqrt(((X-DK[0]-.015)/.39)**2+(y/.40)**2+((Z-DK[1]+.105)/.135)**2); return cut((q-1)*.13,Z-DK[1]+.022,k=.012)      # what Atlas's dock stands on
# ---- the body
BW=(1.06,1.17,1.21,1.13,.86,.46,.25); BT=(-.34,-.24,-.16,-.13,-.165,-.25,-.30); BB=(-1.04,-1.18,-1.23,-1.22,-1.12,-.93,-.82); X0,X1=.2,-1.75      # half width, top, bottom, from the axle to the tail
place=lambda X:np.clip((X0-X)/(X0-X1),0,1)
def body(X,y,Z):
    s=place(X); a,t,b=flow(s,BW),flow(s,BT),flow(s,BB); d=soft(y,Z-(t+b)/2,a,(t-b)/2,2.9); d=smax(smax(d,X-.26-.36*(Z+.40),.20),X1-X,.05); return smax(d,smax(R+AIR+NEAR-hypot3(X,y,Z),.500-port(X,y,Z),.04),.04)
def tank(X,y,Z,g=0.): y0,z0,r,x0,x1=TANK; t=np.clip(X,x0+r,x1-r); return np.sqrt((X-t)**2+(y-y0)**2+(Z-z0)**2)-r-g
def whole(X,y,Z):
    q=smin(arch(X,y,Z),hub(X,y,Z),.10); d=smin(smin(q,body(X,y,Z),.22),boss(X,y,Z),.10); d=smax(d,R+AIR+NEAR-hypot3(X,y,Z),.01); d=smin(d,cut(tank(X,y,Z,.040),-1.185-Z,np.abs(X-(TANK[3]+TANK[4])/2)-.60,k=.03),.05); d=smax(d,R+AIR+NEAR+.006-hypot3(X,y,Z),.012); d=smax(d,-np.maximum(np.sqrt((X-DK[0])**2+y*y)-.288,DK[1]-.142-Z),.008); return smax(smax(d,-tank(X,y,Z,.012),.012),.500-port(X,y,Z),.02)      # (the bore for Atlas's dock)
low=lambda X:flow(place(X),(-.86,-.84,-.80,-.76,-.72,-.68,-.64))      # where the yellow back meets the pale belly
def joint(X,y,Z): return smin(arch(X,y,Z),hub(X,y,Z)+.03,.06)-.085      # + = body, - = arch: where their covers meet
def gill(X,y,Z,g=0.):      # three slots on the shoulder, bowed like a fish's: water in, air out; the ship's light beats behind them
    d=None
    for i,h in enumerate(GILLS): x=X+GX+.114*i+.55*(Z-GZ-.01)**2; e=cut(np.sqrt(x*x+np.maximum(np.abs(Z-GZ-.012*i)-h,0)**2)-.025-g,.78-.075*i-y,k=.010); d=e if d is None else np.minimum(d,e)
    return d
lid=lambda X,y:soft(X-LID[0],y,LID[1],LID[2],3.)
def pocket(X,y,Z,w,g=0.):      # a round-cornered pocket with a bar to hold: three up the arch on each side, one in the lid; w = distance to the bare body. And the round window of the wheel
    u,r,t=on_arch(X,y,Z); d=np.full(np.shape(X),9.)
    for a in HOLDS: d=np.minimum(d,cut(soft(u+.03,(t-a)*np.pi/180*1.38,.092+g,.095+g,3.),R+.075-r-g,k=.02))
    d=np.minimum(d,cut(np.sqrt((u+.045)**2+((t-WHEEL)*np.pi/180*1.38)**2)-.112-g,R-.01-r,k=.012)); return np.minimum(d,cut(soft(X+1.535,y,.062+g,.115+g,3.),-w-.070-g,-.6-Z,k=.02))
def ram_hole(X,y,Z,k=0.): return limb(X,y,Z,[(-1.36,.45,-.40),RAM[0],(-1.62,.335,-.43),(-1.95,.18,-.49)],[.058+k]*4)
# ---- the covers and the frame
def _cover(X,Y,Z,part):
    y=np.abs(Y); w=whole(X,y,Z); d=smax(w,-pocket(X,y,Z,w),.010)
    if part=='rib': return smax(d,joint(X,y,Z)+GAP,.012)
    d=smax(d,GAP-joint(X,y,Z),.012); z=Z-low(X); d=smax(d,(GAP-z) if part!='low' else (GAP+z),.012)
    if part=='low': return d
    l=np.where(Z>-.6,lid(X,y),1.)
    if part=='lid': return smax(d,l+GAP,.012)
    return smax(smax(smax(d,GAP-l,.012),-gill(X,y,Z),.010),-ram_hole(X,y,Z),.014)
def lip(front,n=81,inset=.013,r=R+.0095):
    """the soft lip that lies on the glass along the covers' edge: behind her one closed ring round the opening, before her from tank to tank over the arch. Looked for on the ball, outward from the middle of each opening, so it follows whatever the forms do. Points r from the ball's middle"""
    C=np.array([.90,0.,.10] if front else [-.93,0.,.37]); C/=np.linalg.norm(C); E=np.array([0,0,1.])-C*C[2]; E/=np.linalg.norm(E); S=np.array([0,1.,0])
    at=lambda q,f: C*np.cos(q)[...,None]+(E*np.cos(f)[...,None]+S*np.sin(f)[...,None])*np.sin(q)[...,None]
    f=np.linspace(0,np.pi,241); q=np.arange(.25,2.3,.004); P=at(*np.meshgrid(q,f))*(R+AIR+NEAR+.012); w=whole(P[...,0],P[...,1],P[...,2])<-.004; k=w.any(1); a=q[w.argmax(1)]+inset/R      # one half, from the top down
    if front: p=at(a,f)*R; k&=(p[:,2]>-.5)|(p[:,1]>TANK[0]-.03); m=len(k) if k.all() else k.argmin(); a,f=a[:m],f[:m]
    g=np.hanning(13)[1:-1]; a=np.convolve(np.pad(a,5,mode='reflect'),g/g.sum(),'valid'); L=at(a,f); L=np.vstack([L[::-1]*[1,-1,1],L[1:]]); l=np.r_[0,np.cumsum(np.linalg.norm(np.diff(L,axis=0),axis=1))]
    L=np.stack([np.interp(np.linspace(0,l[-1],n),l,L[:,c]) for c in range(3)],-1); return L/np.linalg.norm(L,axis=1)[:,None]*r
def frame(X,Y,Z):
    y=np.abs(Y); r=hypot3(X,y,Z); w=whole(X,y,Z); u,ra,t=on_arch(X,y,Z); d=smax(w+IN,-pocket(X,y,Z,w,-.003),.008); d=smax(d,-tank(X,y,Z,.060),.01)
    o=np.maximum(r,R+AIR+NEAR+.018)/np.maximum(r,.1)      # the band keeps inside the covers' edge, which is felt a finger further out, inside the covers (under the dock's bore it goes through)
    q=cut(np.abs(r-R-AIR-.022)-.024,np.abs(u+.01)-.150-.09*np.clip(t/120,0,1)+.25*np.clip((t-88)/22,0,1.2)**2,(t-112)*np.pi/180*1.2,np.where((np.hypot(X-DK[0],y)<.40)&(Z>.9),-1.,whole(X*o,y*o,Z*o)+.003),k=.012); d=smin(d,q,.01)      # the band the ball turns in: two lips it leans on
    p=port(X,y,Z); d=np.minimum(d,cut(np.abs(p-.528)-.032,w-.012,R+AIR-r,k=.010))      # the ring round the way in
    d=np.minimum(d,cut(np.sqrt((X-AX[0])**2+(Z-AX[2])**2)-.190,y-HUB-.030,1.1-y,k=.012))      # the axle's bearing
    d=smax(d,-gill(X,y,Z,-.004)+.0*d,.006); d=smin(d,cut(gill(X,y,Z,.03),w+.050,k=.01),.004)      # the gills are deeper
    d=smax(d,-ram_hole(X,y,Z,-.004),.01); h=np.sqrt((X-TJ[0]-.02)**2+(Z-TJ[2])**2*.30); d=np.minimum(d,cut(h-.13,y-.10,k=.02))      # the tail's hinge
    return smax(smax(d,R+AIR-r,.010),.496-p,.01)
# ---- the engine and the lamp, both on the axle (drawn in place, level)
def at_axle(X,Y,Z): return X-AX[0],np.abs(Y)-AX[1],Z-AX[2]
def cowl_(x,y,z,g=0.): r=flow(np.clip((-x-.26)/.90,0,1),(.285,.350,.372,.355,.285)); return cut((np.sqrt(y*y+z*z)-r-g)*.93,x+.26-g,-x-1.16-g,k=.06)
def fork(x,y,z): a=np.abs(y); q=np.sqrt(x*x+z*z); h=ip(np.clip(-x,0,.5),[0,.30,.5],[.115,.165,.27]); return smin(cut(np.abs(a-.225)-.036,np.abs(z)-h,x,-x-.52,k=.035),cut(np.abs(a-.225)-.044,q-.140,k=.025),.03)
def cowl(X,Y,Z):
    x,y,z=at_axle(X,Y,Z); s=np.sqrt(y*y+z*z)-.262; bore=np.minimum(np.maximum(s,x+.30),np.maximum(np.maximum(s,np.abs(y)-.183),-x-.36))      # open behind; in front the water comes in between the two arms, round the lamp
    return cut(smin(cowl_(x,y,z),fork(x,y,z),.09),-bore,-cut(cowl_(x,y,z,.05),np.abs(x+.95)-.030),np.sqrt(x*x+z*z)*-1+.052,k=.010)
def lampshell(X,Y,Z): x,y,z=at_axle(X,Y,Z); q=np.sqrt(x*x+z*z); s=np.sqrt(y*y+z*z); return cut(smin(cut(q-.285,np.abs(y)-.170,k=.05),cut(s-.230,x-.36,-x-.05,k=.05),.05),-cut(s-.182,.22-x,k=.01),k=.012)
# ---- the tail, drawn round its hinge
def at_tail(X,Y,Z): return X-TJ[0],Y-TJ[1],Z-TJ[2]
def edge(t):      # how far the soft fan reaches in each direction from its root (degrees up from straight back): two round lobes, a notch, the upper one longer
    return (1.05+.13*np.tanh(t/14.))*(1-.27*np.exp(-((t+3)/17.)**2))*np.sqrt(np.clip(1-(np.abs(t)/72.)**5,0,1))
def fan_(x,y,z,g=0.,th=.016):
    u=x-.02; s=np.sqrt(u*u+z*z); t=np.degrees(np.arctan2(z,-u)); r=edge(t); dr=(edge(t+1.5)-edge(t-1.5))/np.radians(3.); f=(s-r)/np.sqrt(1+np.clip(dr/np.maximum(s,.15),-4,4)**2); T=th+.026*np.clip(1-s/.75,0,1)+g; k=np.clip(s/np.maximum(r,.05),0,1); return cut(np.abs(y)-T*np.sqrt(np.clip(1-.75*k**6,0,1)),f-g,k=.008)
RAY=((50,.86),(30,.97),(9,.74),(-13,.66),(-36,.80))
def rays(x,y,z):      # ribs that carry the soft fan: thick at the root, gone at the edge
    d=None
    for a,l in RAY:
        a=np.radians(a); e=(-np.cos(a),np.sin(a)); u=x+.10; s=u*e[0]+z*e[1]; q=-u*e[1]+z*e[0]+.10*s*s*np.sign(a); k=np.clip(s/l,0,1); f=cut(soft(q,y,.034*(1-k)+.013,.052*(1-k)**.8+.026,2.),.20-s,s-l,k=.03); d=f if d is None else smin(d,f,.045)
    return d
def tail_root(X,Y,Z): x,y,z=at_tail(X,Y,Z); s=np.clip(-x/.6,0,1); r=smin(cut(soft(y,z,.17*(1-.55*s),.215*(1+.05*s),2.2),x+.12,-x-.40,k=.06),cut(fan_(x,y,z,.014),np.sqrt((x-.02)**2+z*z)-.40,k=.04),.08); return smin(r,rays(x,y,z),.05)
def fan(X,Y,Z): return fan_(*at_tail(X,Y,Z))
def boot(X,Y,Z):      # soft rings over the hinge
    x,y,z=at_tail(X,Y,Z); r=np.sqrt(y*y/.72+z*z); d=cut(r-.185,-x-.16,x-.10,k=.02)
    for i in range(3): d=smin(d,np.sqrt(((x-.035+.058*i)/.60)**2+np.maximum(r-.190+.004*i,0)**2)*.75-.030,.010)
    return d
FORMS=dict(chassis=frame,cover_top=lambda X,Y,Z:_cover(X,Y,Z,'top'),cover_low=lambda X,Y,Z:_cover(X,Y,Z,'low'),cover_rib=lambda X,Y,Z:_cover(X,Y,Z,'rib'),cover_lid=lambda X,Y,Z:_cover(X,Y,Z,'lid'),cowl=cowl,lampshell=lampshell,tail_root=tail_root,fan=fan,boot=boot)
STEP=float(os.environ.get('STEP','.007'))
def build(name,step=None): return made(FORMS,name,('chassis.py','blend.py'),[-3.1,-2.3,-1.5],[.75,2.3,1.42],step or STEP)
def hidden(X): return np.minimum.reduce([FORMS[k](*X.T) for k in ('cover_top','cover_low','cover_rib','cover_lid')])<-.010      # points of the frame that lie under a cover
def onto(name,V,d,off=0.,n=60):      # walk from V along d until the form's surface
    V=np.array(V,float); d=np.array(d,float); f=FORMS[name]
    for _ in range(n): V=V+d*(f(*V.T)-off)[:,None]*.8
    return V
