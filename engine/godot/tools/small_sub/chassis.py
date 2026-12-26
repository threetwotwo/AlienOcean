"""chassis.py: the big forms of sub 03 "Crown", second body (Gary 26 Dec 2026: "Ship should match atlas in quality", "Headlight area should be beefier and maybe better to hug the glass dome").
One dark frame carries everything: a collar in which the clear ball turns, a bumper that closes it in front, two shoulders, two ribs that meet in the crown, keel and runners. Covers lie over it as plates with one even seam;
frame and covers are cut from the same field, so they always fit. x forward, y left, z up, metres; every form is written for y >= 0 and mirrored."""
import os
import numpy as np      # the ways below are followed in steps of a few millimetres: with 10 mm steps every joint of a way showed as a fine rib in the lacquer
from blend import *
FRONT=os.environ.get('FRONT','A')
R=1.15; DOOR=-.62      # the clear ball; the middle of the way in
UP=R-1.04; LOW=-UP
ROTOR=(-1.60,1.10,-.52); RS=.385      # the main rotors: middle, and the round of the ring that tilts in its socket
LIFT=(.30,1.50,-.455); SIDE=(.62,0,-1.06+LOW)      # lift fans in the arms, sideways fan in the keel's nose
GAP=.009      # half of a seam
IN=.026       # how deep the frame lies under the covers
AIR=.030      # between the ball and everything that stands round it: it turns
P_=lambda P,n: curve(P,n)
ARM=P_([(-1.42,-.25,-.64),(-1.32,.66,-.58),(-.66,1.36,-.50),(.30,1.50,-.46),(.86,1.10,-.50),(1.10,.72,-.525)],1600); ARM_R=[.37,.44,.43,.36,.30,.24]
BOW=P_([(1.13,.62,-.600),(1.195,.34,-.622),(1.215,0.,-.632),(1.195,-.34,-.622)],144); BOW_R=[.105,.172,.165,.172]      # the bumper: it closes the ring under her view and holds the ball from the front
RIB=P_([(-1.46,1.06,-.40),(-1.30,1.10,.20),(-.92,.90,.85),(-.46,.54,1.055+UP),(-.02,.36,1.115+UP)],960); RIB_W=[.25,.175,.150,.125,.10]; RIB_H=[.20,.100,.075,.062,.050]
FLOW=P_([(-1.60,1.10,-.52),(-1.22,1.17,-.50),(-.86,1.46,-.44),(-.50,2.03,-.36)],128); FLOW_R=[.33,.28,.225,.27]      # the water's way from the side of the shoulder to the rotor
HOLES=((.30,.066),(.435,.058),(.57,.050),(.695,.041))      # windows in the ribs: place along, half width
#   the headlight housings lie round the ball like two hands: height of their middle, how far from the upright axis, where they begin and end round it (degrees from straight ahead), half height, and the lamps in them (degrees, radius of the glass)
Z_L=-.525; OUT_L=1.50
HEAD=dict(A=(11,47,.225,((22.,.135),(37.5,.095))),B=(14,45,.265,((29.,.195),)),C=(9,58,.185,((17.,.105),(31.,.105),(45.,.105))))[FRONT]
WAY=(149.,-7.); RW=.138      # where a driving wheel (wheels.py) touches the ball: degrees round from straight ahead, degrees up; its radius. It sits in a slot in the deck, only its top shows
def own(X,y,Z):      # a wheel's own directions: out from the ball, along its axle, up; from its middle
    a,e=np.radians(WAY[0]),np.radians(WAY[1]); c=R+RW-.002; return X*np.cos(a)+y*np.sin(a)-c*np.cos(e),-X*np.sin(a)+y*np.cos(a),Z-c*np.sin(e)
def tyre(X,y,Z,k): o,t,z=own(X,y,Z); return rbox([np.sqrt(o*o+z*z)-RW-k,np.abs(t)-.030-k],.012)
def hypot3(X,Y,Z): return np.sqrt(X*X+Y*Y+Z*Z)
LEGS=[P_([(x0,.44,-.98+LOW),(x0+.01,.66,-1.045+LOW),(x0+.02,.84,-1.18+LOW),(x0+.02,.95,-1.325+LOW)],240) for x0 in (.34,-1.10)]; LEG_W=[.21,.150,.125,.150,.17]; LEG_H=[.075,.052,.046,.058,.07]      # half as long as they are wide, half as thick
TANK=(.95,-1.325+LOW,.135)      # what it stands on: two long pressure tubes, its batteries and its ballast (y, z, radius): the weight hangs low, so it never rolls over
TANK_END=-1.525
def seam(X,Y): return -.56+.07*np.clip((X+1.2)/2.0,0,1)-.10*np.clip((X-.8)/.6,0,1)      # where the upper covers meet the lower ones
def round_(X,y):      # way round the ball at the housings' distance (m from their middle), and the distance from the upright axis
    f0=np.radians((HEAD[0]+HEAD[1])/2); return (np.arctan2(y,np.maximum(X,1e-3))-f0)*1.36,np.sqrt(X*X+y*y)
HALF=np.radians((HEAD[1]-HEAD[0])/2)*1.36
def head(X,y,Z,k=0.):      # the housing itself: a bent block with round corners
    u,q=round_(X,y); return rbox([np.abs(u)-HALF-k,np.abs(Z-Z_L)-HEAD[2]-k,np.abs(q-1.26)-(OUT_L-1.26)-k],.085)
def bowl(X,y,Z,k=0.,deep=.115):      # its opening
    u,q=round_(X,y); return np.maximum(rbox([np.abs(u)-HALF+.050-k,np.abs(Z-Z_L)-HEAD[2]+.055-k],HEAD[2]-.070+k),OUT_L-deep-q)
def arm(X,y,Z):      # round where it must be, with a deck, a side and a tuck that meet in one line from the shoulder to the lamps
    at,q=along(X,y,Z,ARM); r=size_at(at,ARM,ARM_R); T_=np.gradient(ARM,axis=0); o=np.stack([T_[:,1],-T_[:,0]],1); o/=np.linalg.norm(o,axis=1)[:,None]; o*=np.sign((o*ARM[:,:2]).sum(1))[:,None]; g=lambda j: np.interp(at,np.arange(len(ARM)),o[:,j]); a=q[...,0]*g(0)+q[...,1]*g(1); z=q[...,2]; s=np.sqrt((q*q).sum(-1))-r*1.05
    for na,nz,k in ((.22,.975,.80),(.975,.22,.93),(.80,-.60,.92)): s=smax(s,na*a+nz*z-k*r,.045)
    return s
def horse(X,Y,Z):      # the horseshoe closed to a ring, before anything is cut from it
    y=np.abs(Y); s=arm(X,y,Z); s=smin(s,limb(X,y,Z,np.array([(-1.55,1.08,-.52),(-.75,1.18,-.50)]),[.485,.43]),.16); s=smin(s,head(X,y,Z),.05)
    s=smax(s,-1.76-X,.05); return smax(s,-limb(X,y,Z,FLOW,FLOW_R),.045)
def wells(d,X,y,Z,k=0.):      # the socket of the tilting rotor and the lift fan's tunnel
    d=smax(d,RS+.018+k-np.sqrt((X-ROTOR[0])**2+(y-ROTOR[1])**2+(Z-ROTOR[2])**2),.02); d=smax(d,.232+k-np.sqrt((X-LIFT[0])**2+(y-LIFT[1])**2),.02)
    return smax(d,-bowl(X,y,Z,.018 if k else 0.,.13 if k else .115),.014)      # the lamps sit deep in their housing
def rib(X,y,Z,grow=0.): return strap(X,y,Z,RIB,RIB_W,RIB_H,.045,grow=grow)
def windows(at,a,k=0.):      # long holes through the ribs
    L=np.linalg.norm(np.diff(RIB,axis=0),axis=1).sum(); d=None
    for t,w in HOLES: u=np.maximum(np.abs((at-t)*L)-.055,0); q=np.sqrt(u*u+a*a)-w-k; d=q if d is None else np.minimum(d,q)
    return d
def heel(X,y):      # where a rib comes down behind its rotor: one long round place left open by the cover, seen from above, so that no thin tongues of it stay between rotor, rib and water channel
    t=np.clip((X+1.72)/.57,0,1); return np.sqrt(np.maximum(X+1.15,0)**2+(y-1.09)**2)-(.455-.275*t*t*(3-2*t)*.5-.275*t*.5)
def cover(X,Y,Z,part):      # part: 'top' or 'low'
    y=np.abs(Y); s=wells(horse(X,Y,Z),X,y,Z,.030); s=smax(s,R+AIR+.022-hypot3(X,Y,Z),.024); z=Z-seam(X,Y); s=smax(s,(GAP-z) if part=='top' else (GAP+z),.018)
    for q in (np.where(X>.3,(np.arctan2(y,np.maximum(X,1e-3))-np.radians(HEAD[1]+4.5))*1.36,9.), X+.20+.10*(y-1.48), np.where(X<-.7,y-.54,9.)): s=smax(s,GAP-np.abs(q),.018)      # lamp housing, arm, shoulder, tail
    d,at,a,o=rib(X,y,Z,.020); c=None
    for q in (.012-d, -heel(X,y) if part=='top' else -9.+0*d,
        .034-limb(X,y,Z,FLOW,FLOW_R),
        -rbox([np.sqrt((y-ROTOR[1])**2+(Z-ROTOR[2])**2)-.508,X+1.606],.020),
        .012-limb(X,y,Z,BOW,BOW_R),
        .304-np.sqrt((X-LIFT[0])**2+(y-LIFT[1])**2),
        .560-np.sqrt((X-DOOR)**2+Y*Y)): c=q if c is None else smax(c,q,.11)      # what the cover makes room for: rib, water channel, rotor, bumper, lift fan, door; where two of them meet it ends in a round corner, never in a thin point
    s=smax(s,c,.020)
    if part=='top': s=smax(s,-tyre(X,y,Z,.015),.012)
    return s
def cover_rib(X,Y,Z):      # a plate on the outside of each rib
    y=np.abs(Y); d,at,a,o=rib(X,y,Z,.016); d=smax(d,.006-o,.012); d=smax(d,-windows(at,a,.016),.014); d=smax(d,np.maximum(.17-at,at-.86)*2.6,.02); return smax(d,GAP-np.abs(at-.79)*2.6 if False else -9.+0*d,.01)
def casting(X,Y,Z):
    y=np.abs(Y); r=hypot3(X,Y,Z); w=np.sqrt((X-DOOR)**2+Y*Y); d=wells(horse(X,Y,Z)+IN,X,y,Z)
    d=smin(d,limb(X,y,Z,BOW,BOW_R),.05)      # the bumper
    b,at,a,o=rib(X,y,Z); b=smax(b,-windows(at,a),.012); d=smin(d,b,.09)
    q=np.sqrt(X*X+Y*Y); d=smin(d,rbox([np.abs(q-.375)-.095,np.abs(Z-1.105-UP)-.062],.05),.10); d=smin(d,rbox([np.abs(q-.33)-.045,np.abs(Z-1.09-UP)-.10],.03),.05)      # the crown
    d=smin(d,rbox([np.abs(q-np.sqrt(R*R-.42**2)-.062)-.085,np.abs(Z+.42)-.055],.035),.05)      # the collar the ball turns in
    d=smin(d,rbox([np.abs(w-.525)-.055,np.abs(Z+.70-LOW/2)-.35-UP/2],.03),.10); d=smin(d,rbox([np.abs(w-.545)-.09,np.abs(Z+1.0-LOW)-.065],.04),.06)      # way in and its flange
    k_=smax(rbox([np.abs(X+.42)-.95,y-.52,np.abs(Z+.96-LOW)-.12],.035),(y*.62-(Z+.96-LOW)*.785)-.415,.018); d=smin(d,k_,.05); k_=smax(rbox([np.abs(X-.56)-.31,y-.30,np.abs(Z+1.06-LOW)-.20],.07),(y*.6-(Z+1.06-LOW)*.8)-.285,.018); d=smin(d,k_,.05)      # the keel and its nose, their lower edges cut off
    d=smin(d,limb(X,y,Z,P_([(1.16,.16,-.76),(.98,.18,-.98),(.70,.18,-1.10+LOW)],96),[.10,.085,.10]),.10)      # two stays from the bumper to the keel
    for P in LEGS: q_,at,a,o=strap(X,y,Z,P,LEG_W,LEG_H,.030,out=(0,.8,.6)); t_=np.clip(at,0,1); q_=smax(q_,.055-np.sqrt(np.maximum(np.abs(at-.47)*.62-.055,0)**2+a*a),.014); d=smin(d,q_,.055)      # four legs, flat like a wing, each with a window
    d=smin(d,rbox([np.abs(np.sqrt((y-ROTOR[1])**2+(Z-ROTOR[2])**2)-.425)-.050,np.abs(X+1.685)-.080],.024),.03)      # what the socket's lip sits on (the lip itself is turned: gear.py)
    d=smin(d,rbox([np.abs(np.sqrt((X-LIFT[0])**2+(y-LIFT[1])**2)-.262)-.020,np.abs(Z-LIFT[2])-.320],.02),.02)      # the lift fan's tube, its lips are turned: gear.py
    d=smin(d,rbox([np.abs(X+1.72)-.11,y-.27,np.abs(Z+.50)-.075],.045),.05)      # the housing of the charge light
    d=smax(d,-tyre(X,y,Z,.022),.010); d=smax(d,R+AIR-r,.012); d=smax(d,.470-w,.02); d=smax(d,.290-np.where(Z>.5,q,9.),.02); d=wells(d,X,y,Z); return smax(d,.185-np.sqrt((X-SIDE[0])**2+(Z-SIDE[2])**2),.03)
FORMS=dict(chassis=casting,cover_top=lambda X,Y,Z: cover(X,Y,Z,'top'),cover_low=lambda X,Y,Z: cover(X,Y,Z,'low'),cover_rib=cover_rib)
STEP=float(os.environ.get('STEP','.007'))
def build(name,step=None): return made(FORMS,name,('chassis.py','blend.py'),[-2.0,-2.1,-1.64],[1.75,2.1,1.47],step or STEP)
def hidden(X): return np.minimum(FORMS['cover_top'](*X.T),FORMS['cover_low'](*X.T))<-.010      # points of the frame that lie under a cover
def onto(name,V,d,off=0.,n=60):      # walk from V along d until the form's surface
    V=np.array(V,float); d=np.array(d,float); f=FORMS[name]
    for _ in range(n): V=V+d*(f(*V.T)-off)[:,None]*.8
    return V
