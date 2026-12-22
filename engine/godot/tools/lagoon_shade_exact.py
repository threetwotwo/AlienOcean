"""Exact shade in the lagoon (water and light thread, 22 Dec 2026): boxes on sand under a flat surface with Snell's window and total reflection, path
traced, green band, as a share of open sand's light. The numbers in tests/test_reef_light.gd, test_reef_light_world.gd and test_reef_stack.gd.
Run: python3 tools/lagoon_shade_exact.py   (1 min)"""
import numpy as np, sys
rng=np.random.default_rng(0); H=2.4; ES,EK=106316*.97,16030*.934*.8; SUN=np.array([-.1,.988,.12]); SUN/=np.linalg.norm(SUN)
RS,RR=.36,.40   # drawn sand / rock albedo (green)
C=.07           # loss per m of the diffuse light's way (a + b_eff), green
def hit(o,d,bx):  # o,d (n,3); boxes (m,2,3) -> t, idx, normal
    n=len(o); tb=np.full(n,1e9); idx=np.full(n,-1); nor=np.zeros((n,3))
    inv=1/np.where(abs(d)<1e-9,1e-9,d)
    for k,(lo,hi) in enumerate(bx):
        t1=(lo-o)*inv; t2=(hi-o)*inv; a=np.minimum(t1,t2); b=np.maximum(t1,t2); tn=a.max(1); tf=b.min(1); ok=(tn<tf)&(tn>1e-4)&(tn<tb)
        ax=a.argmax(1); tb=np.where(ok,tn,tb); idx=np.where(ok,k,idx); nn=np.zeros((n,3)); nn[np.arange(n),ax]=-np.sign(d[np.arange(n),ax]); nor=np.where(ok[:,None],nn,nor)
    tf=np.where(d[:,1]<0,-o[:,1]/np.minimum(d[:,1],-1e-9),1e9); f=(tf<tb); tb=np.where(f,tf,tb); idx=np.where(f,99,idx); nor=np.where(f[:,None],[0,1,0],nor); return tb,idx,nor
def cosdir(n):
    u=rng.random((len(n),2)); r=np.sqrt(u[:,0]); p=2*np.pi*u[:,1]; t=np.where(abs(n[:,:1])<.9,[[1,0,0]],[[0,1,0]]); a=np.cross(t,n); a/=np.linalg.norm(a,axis=1,keepdims=True); b=np.cross(n,a)
    return a*(r*np.cos(p))[:,None]+b*(r*np.sin(p))[:,None]+n*np.sqrt(1-u[:,0])[:,None]
def E(p,nrm,bx,N=20000,nb=6,tir=True,parts=False):
    """irradiance at p (without its own direct sun), = pi x mean radiance of cosine rays"""
    o=np.repeat([np.array(p,float)+1e-3*np.array(nrm)],N,0); d=cosdir(np.repeat([np.array(nrm,float)],N,0)); w=np.ones(N); L=np.zeros(N); alive=np.ones(N,bool); first=np.zeros(N)
    for b in range(nb):
        for m in range(3):   # segments through total reflection
            t,i,nn=hit(o,d,bx); ts=np.where(d[:,1]>1e-6,(H-o[:,1])/np.maximum(d[:,1],1e-6),1e9); surf=(ts<t)&alive
            win=surf&(d[:,1]>.661); L[win]+=(w*np.exp(-C*ts)*EK*1.0/np.pi/ .5635)[win]; alive&=~win   # sky inside the window (its light spread over the cone's cosine share)
            refl=surf&~win
            if not tir: alive&=~refl; refl[:]=False
            if not refl.any(): break
            w=np.where(refl,w*np.exp(-C*ts),w); o=np.where(refl[:,None],o+d*ts[:,None]-[0,1e-4,0],o); d=np.where(refl[:,None],d*[1,-1,1],d)
        t=np.minimum(t,200); w=w*np.exp(-C*t); x=o+d*t[:,None]+nn*1e-3; alb=np.where(i==99,RS,RR)
        s=np.repeat([SUN],N,0); ts,_i,_=hit(x,s,bx); lit=(ts>1e8)&((nn@SUN)>0); L+=np.where(alive,w*alb/np.pi*ES*np.where(lit,nn@SUN,0)/SUN[1],0)
        w=w*alb; o=x; d=cosdir(np.where(alive[:,None],nn,[0,1,0]))
        if b==0: first=L.copy()
    return np.pi*L.mean(), np.pi*first.mean()
def fill(up): eh=ES+EK; return EK*up+eh*RS*(1-up)
B=lambda *a:np.array(a,float)
block=[(B(-2,0,-1),B(2,1.2,1))]
ledge=[(B(-2,0,-2),B(2,.9,-1)),(B(-2,.5,-1),B(2,.9,.5))]
arch=[(B(-3,0,-.7),B(-1.6,1.4,.7)),(B(1.6,0,-.7),B(3,1.4,.7)),(B(-3,1.4,-.7),B(3,1.9,.7))]
stack=[(B(-2,0,-1.2),B(2,1.4,0)),(B(-2,.2,0),B(2,.6,1)),(B(-2,1.1,0),B(2,1.4,1))]   # a head with two shelves one over the other: from above and from below the hollow between them cannot be seen
if __name__=='__main__':
    top=ES+EK
    print('irradiance / open sand (%.0f lux). exact = path traced, no mirror = without total reflection, 1 bounce, fill = w_fill as in the game'%top)
    for n,p,nr,bx in [('open sand (sky part)',(0,0,8),(0,1,0),block),('wall mid',(0,.6,1),(0,0,1),block),('wall low',(0,.15,1),(0,0,1),block),('sand at wall foot 0.3 m, shade side',(0,0,-1.12),(0,1,0),block),
        ('ledge: back wall',(0,.25,-1),(0,0,1),ledge),('ledge: sand 0.5 m in',(0,0,-.0),(0,1,0),ledge),('ledge: sand 1.2 m in',(0,0,-.7),(0,1,0),ledge),('ledge: underside mid',(0,.5,-.25),(0,-1,0),ledge),
        ('arch: roof underside',(0,1.4,0),(0,-1,0),arch),('arch: sand in its shade',(0,0,0),(0,1,0),arch),('arch: inner leg',(-1.6,.7,0),(1,0,0),arch),
        ('stack: hollow, back wall',(0,.85,0),(0,0,1),stack),('stack: hollow, floor',(0,.6,.5),(0,1,0),stack),('stack: lower shelf, front',(0,.4,1),(0,0,1),stack),('stack: upper shelf, front',(0,1.25,1),(0,0,1),stack)]:
        e,f=E(p,nr,bx); e2,_=E(p,nr,bx,tir=False); print('%-38s exact %.3f  no mirror %.3f  first bounce %.3f  fill %.3f'%(n,e/top,e2/top,f/top,fill(.5+.5*nr[1])/top))
