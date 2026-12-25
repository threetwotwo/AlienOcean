"""chassis.py: the one-piece chassis of sub 03. The load goes round in one loop: hatch ring, hoop over the ball, shoulders, way in, battery keel, legs, runners."""
import numpy as np
from blend import *
R=1.04; UP=np.array([-.42,0,.951]); UP/=np.linalg.norm(UP)      # the ball; the way the hatch looks (out of the ball, over the hoop)
HOOP=-.42; SH=-.20; DOOR=-.62      # the hoop's place along the ball; the shoulders' height; the middle of the way in
def field(X,Y,Z):
    y=np.abs(Y); r=np.sqrt(X*X+Y*Y+Z*Z)+1e-9; el=Z/np.sqrt(Y*Y+Z*Z+1e-9); side=np.exp(-((Z-SH)/.34)**2)
    d=rbox([np.abs(r-1.108)-(.062+.02*side),np.abs(X-HOOP)-(.105+.085*side+.09*np.clip((el-.45)/.5,0,1)**2)],.045)      # the hoop: a broad band that lies on the ball
    d=smin(d,rbox([np.sqrt((X-HOOP)**2+(Z-SH)**2)-.235,np.abs(y-1.0)-.115],.04),.10)      # shoulders
    h=X*UP[0]+Z*UP[2]; q=np.sqrt(np.maximum(r*r-h*h,0)); d=smin(d,rbox([np.abs(q-.365)-.062,np.abs(h-1.10)-.095],.035),.09)      # hatch ring
    w=np.sqrt((X-DOOR)**2+Y*Y); d=smin(d,rbox([np.abs(w-.525)-.052,np.abs(Z+.66)-.40],.03),.12); d=smin(d,rbox([np.abs(w-.545)-.085,np.abs(Z+1.0)-.065],.04),.06)      # way in and its flange
    t=np.clip((-1.10-X)/.80,0,1); d=smin(d,rbox([np.abs(X+1.42)-.50,y-(.50-.20*t*t),np.abs(Z+.70-.07*t*t)-(.25-.07*t*t)],.17),.16)      # battery keel, drawn in to a tail
    L=curve([(-.38,.76,-.78),(-.12,.90,-1.02),(.20,.99,-1.27),(.46,1.0,-1.40)],12); d=smin(d,limb(X,y,Z,L,np.linspace(.105,.075,len(L))),.13)
    L=curve([(-1.30,.36,-.80),(-1.28,.68,-1.0),(-1.16,.94,-1.24),(-.98,1.0,-1.40)],12); d=smin(d,limb(X,y,Z,L,np.linspace(.105,.075,len(L))),.13)
    L=curve([(1.06,1.0,-1.27),(.88,1.0,-1.375),(.62,1.0,-1.405),(-.4,1.0,-1.405),(-1.3,1.0,-1.405),(-1.58,1.0,-1.375),(-1.72,1.0,-1.30)],24); d=smin(d,limb(X,y,Z,L,np.full(len(L),.075)),.08)
    d=smax(d,1.052-r,.015); d=smax(d,.470-w,.02); d=smax(d,.300-np.where(h>.5,q,9.),.02)      # room for the ball, the way in, the hatch
    return smax(d,.185-np.sqrt((X+1.46)**2+(Z+.68)**2),.03)      # the tunnel of the sideways fan
def build(step=.022):
    lo=np.array([-1.95,-1.30,-1.56]); hi=np.array([1.22,1.30,1.40]); A=[np.arange(a,b+step,step) for a,b in zip(lo,hi)]; X,Y,Z=np.meshgrid(*A,indexing='ij'); return surface(field(X,Y,Z),lo,step)
if __name__=='__main__':
    V,F=build(); E={}
    for q in F:
        for a,b in zip(q,np.roll(q,-1)): E[(a,b)]=E.get((a,b),0)+1
    print(len(V),'points',len(F),'quads; closed and turned one way:',all(v==1 and (b,a) in E for (a,b),v in E.items())); t=V[F[:,:3]]; print('volume m3 (positive = turned outward)',np.einsum('ij,ij->i',V[F[:,0]],np.cross(V[F[:,1]],V[F[:,2]])).sum()/6+np.einsum('ij,ij->i',V[F[:,0]],np.cross(V[F[:,2]],V[F[:,3]])).sum()/6)
