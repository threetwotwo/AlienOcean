"""chassis.py: the big forms of sub 03 "Crown" as distance fields: one dark casting that carries everything, and pale covers that clip over it with one even gap.
The load goes round in one loop: horseshoe, ribs, hatch ring, ribs, horseshoe; the way in, the keel and the runners grow out of its underside. x forward, y left, z up, metres."""
import os,hashlib,tempfile,numpy as np
from blend import *
R=1.04; DOOR=-.62      # the clear ball; the middle of the way in
ROTOR=(-1.60,1.02,-.52); RS=.385      # the main rotors: middle, and the round of the ring that tilts in its socket
LIFT=(.34,1.40,-.455); SIDE=(.62,0,-1.06); LAMP=(1.86,.60,-.56)      # lift fans in the arms, sideways fan in the keel's nose, headlights
GAP=.014      # half of the gap between two covers
P_=lambda P,n: curve(P,n)
ARM=P_([(-1.42,-.25,-.66),(-1.30,.62,-.60),(-.62,1.30,-.50),(.35,1.42,-.44),(1.15,1.12,-.46),(1.90,.58,-.56)],96); ARM_R=np.interp(np.linspace(0,1,len(ARM)),np.linspace(0,1,6),[.36,.43,.43,.35,.25,.125])
RIB=P_([(-1.46,.98,-.40),(-1.24,1.03,.18),(-.84,.82,.78),(-.42,.50,1.045),(-.02,.37,1.105)],64); RIB_R=np.interp(np.linspace(0,1,len(RIB)),np.linspace(0,1,5),[.25,.165,.135,.112,.062])
FLOW=P_([(-1.60,1.02,-.52),(-1.22,1.09,-.50),(-.86,1.38,-.44),(-.50,1.95,-.36)],32); FLOW_R=np.interp(np.linspace(0,1,len(FLOW)),np.linspace(0,1,4),[.33,.28,.225,.27])      # the water's way from the side of the shoulder to the rotor
def seam(X,Y): return -.60+.09*np.clip((X+1.2)/2.0,0,1)-.07*np.clip((X-.9)/1.0,0,1)      # where the pale upper covers meet the lower ones
def horse(X,Y,Z):
    y=np.abs(Y); s=limb(X,y,Z,ARM,ARM_R); s=smin(s,limb(X,y,Z,[(-1.55,1.00,-.52),(-.75,1.10,-.50)],[.45,.42]),.18); s=smax(s,-1.76-X,.05); s=smax(s,X-LAMP[0],.03)
    return smax(s,-limb(X,y,Z,FLOW,FLOW_R),.045)
def wells(d,X,y,Z,k=0.):      # the socket of the tilting rotor and the lift fan's tunnel
    d=smax(d,RS+.018+k-np.sqrt((X-ROTOR[0])**2+(y-ROTOR[1])**2+(Z-ROTOR[2])**2),.02); return smax(d,.232+k-np.sqrt((X-LIFT[0])**2+(y-LIFT[1])**2),.02)
def cover(X,Y,Z,part):      # part: 'top' or 'low'
    y=np.abs(Y); s=wells(horse(X,Y,Z),X,y,Z,.030); r=np.sqrt(X*X+Y*Y+Z*Z); s=smax(s,1.088-r,.014); z=Z-seam(X,Y); s=smax(s,(GAP-z) if part=='top' else (GAP+z),.010)
    for q in (X-1.36+.45*(y-.98), X+.17+.10*(y-1.4), np.where(X<-.7,y-.50,9.)): s=smax(s,GAP-np.abs(q),.010)      # lamp cap, arm, shoulder, tail
    s=smax(s,.050-limb(X,y,Z,RIB,RIB_R),.014); s=smax(s,.034-limb(X,y,Z,FLOW,FLOW_R),.014); s=smax(s,np.where(y>.52,-1.672-X,-9.),.014); s=smax(s,.560-np.sqrt((X-DOOR)**2+Y*Y),.012); return s
def casting(X,Y,Z):
    y=np.abs(Y); r=np.sqrt(X*X+Y*Y+Z*Z); w=np.sqrt((X-DOOR)**2+Y*Y); d=wells(horse(X,Y,Z)+.020,X,y,Z)
    rib=limb(X,y,Z,RIB,RIB_R); d=smin(d,rib,.10)
    q=np.sqrt(X*X+Y*Y); d=smin(d,rbox([np.abs(q-.375)-.095,np.abs(Z-1.105)-.062],.055),.15); d=smin(d,rbox([np.abs(q-.33)-.045,np.abs(Z-1.09)-.10],.03),.05)      # hatch ring
    d=smin(d,rbox([np.abs(q-1.00)-.085,np.abs(Z+.42)-.045],.035),.05)      # the seat of the ball
    d=smin(d,rbox([np.abs(w-.525)-.055,np.abs(Z+.70)-.35],.03),.10); d=smin(d,rbox([np.abs(w-.545)-.09,np.abs(Z+1.0)-.065],.04),.06)      # way in and its flange
    d=smin(d,rbox([np.abs(X+.42)-.95,y-.56,np.abs(Z+.96)-.12],.11),.12); d=smin(d,rbox([np.abs(X-.56)-.30,y-.30,np.abs(Z+1.06)-.19],.16),.14)      # battery keel and its nose
    for x0 in (.36,-1.16): d=smin(d,limb(X,y,Z,P_([(x0,.50,-.94),(x0+.02,.74,-1.06),(x0+.04,.90,-1.30)],12),np.linspace(.135,.095,13)),.13)
    d=smin(d,limb(X,y,Z,P_([(.98,.90,-1.20),(.76,.90,-1.33),(.3,.90,-1.36),(-1.1,.90,-1.36),(-1.46,.90,-1.33),(-1.62,.90,-1.24)],24),[.07]+[.088]*25+[.07]*5),.07)      # runners
    d=smin(d,rbox([np.abs(np.sqrt((y-ROTOR[1])**2+(Z-ROTOR[2])**2)-.425)-.035,np.abs(X+1.755)-.045],.028),.03)      # the socket's lip
    d=smin(d,rbox([np.abs(np.sqrt((X-LIFT[0])**2+(y-LIFT[1])**2)-.262)-.026,np.abs(Z-LIFT[2])-.335],.02),.02)      # the lift fan's ring
    d=smin(d,rbox([np.abs(X+1.72)-.11,y-.27,np.abs(Z+.50)-.075],.045),.05)      # the housing of the charge light
    d=smax(d,1.050-r,.012); d=smax(d,.470-w,.02); d=smax(d,.290-np.where(Z>.5,q,9.),.02); d=wells(d,X,y,Z); return smax(d,.185-np.sqrt((X-SIDE[0])**2+(Z-SIDE[2])**2),.03)
FORMS=dict(chassis=casting,cover_top=lambda X,Y,Z: cover(X,Y,Z,'top'),cover_low=lambda X,Y,Z: cover(X,Y,Z,'low'))
def build(name,step=None):
    step=step or (.014 if name=='chassis' else .0105)
    here=os.path.dirname(os.path.abspath(__file__)); k=hashlib.md5(b''.join(open(os.path.join(here,f),'rb').read() for f in ('chassis.py','blend.py'))).hexdigest()[:12]; f=os.path.join(tempfile.gettempdir(),f'sub03_{name}_{step}_{k}.npz')      # worked out once for each state of these two files
    if os.path.exists(f): q=np.load(f); return q['V'],q['F']
    V,F=near_surface(FORMS[name],np.array([-2.0,-2.0,-1.52]),np.array([2.05,2.0,1.36]),step,m=6); np.savez(f+f'.{os.getpid()}.npz',V=V,F=F); os.replace(f+f'.{os.getpid()}.npz',f); return V,F
def normals(name,V,e=.004):
    f=FORMS[name]; N=np.stack([f(*(V+e*a).T)-f(*(V-e*a).T) for a in np.eye(3)],1); return N/np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-9)
def hidden(X): return np.minimum(FORMS['cover_top'](*X.T),FORMS['cover_low'](*X.T))<-.010      # points of the casting that lie under a cover
def onto(name,V,d,off=0.,n=60):      # walk from V along d until the form's surface
    V=np.array(V,float); d=np.array(d,float); f=FORMS[name]
    for _ in range(n): V=V+d*(f(*V.T)-off)[:,None]*.8
    return V
