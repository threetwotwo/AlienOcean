"""Exact shade in the lagoon (water and light thread, 22 Dec 2026): boxes on sand under a flat surface with Snell's window and total reflection, in
water that takes light and scatters it, path traced in red, green and blue, as a share of open sand's whole light. The numbers in tests/test_reef_light.gd
and test_reef_light_world.gd. With --dry the water takes light and scatters none (what the reef light did before: grey shade).
Run: python3 tools/lagoon_shade_exact.py   (20 s)"""
import numpy as np, sys
rng=np.random.default_rng(0); H=2.4; SUN=np.array([-.156,.9878,0.]); SUN/=np.linalg.norm(SUN)
ES=np.array([111947.,97989.,81611.]); EK=np.array([7393.,12411.,21183.])   # lux just under the surface at noon, sun and sky (WorldRoot._rl_s)
KS=.1254                        # the drawn sun's loss per m down (neutral: art)
B=np.array([.01418,.0152,.01672]); G=.474   # scattered per m (the forward peak stays on its way: water_physics w_b_glow), HG g
C=np.array([.1349,.0784,.0531]) # lost per m of way (WorldRoot._reef_loss: most of red's extra loss given back, REEF_RED .8, so that shade is blue-violet and not teal)
RS,RR=.36,.40                   # drawn sand / rock albedo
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
def hg(d):
    u=rng.random(len(d)); c=(1+G*G-((1-G*G)/(1-G+2*G*u))**2)/(2*G); s=np.sqrt(np.maximum(1-c*c,0)); p=2*np.pi*rng.random(len(d))
    t=np.where(abs(d[:,:1])<.9,[[1,0,0]],[[0,1,0]]); a=np.cross(t,d); a/=np.linalg.norm(a,axis=1,keepdims=True); b=np.cross(d,a)
    return a*(s*np.cos(p))[:,None]+b*(s*np.sin(p))[:,None]+d*c[:,None]
def E(p,nrm,bx,k,N=40000,events=16):
    """irradiance at p in band k (without its own direct sun), = pi x mean radiance of cosine rays"""
    o=np.repeat([np.array(p,float)+1e-3*np.array(nrm)],N,0); d=cosdir(np.repeat([np.array(nrm,float)],N,0)); w=np.ones(N); L=0.
    beam=lambda y: ES[k]*np.exp(-KS*np.maximum(H-y,0))/SUN[1]
    lit=lambda x: hit(x,np.repeat([SUN],len(x),0),bx)[0]>1e8
    for _ in range(events):
        if len(o)==0: break
        t,i,nn=hit(o,d,bx); ts=np.where(d[:,1]>1e-6,(H-o[:,1])/np.maximum(d[:,1],1e-6),1e9)
        s=-np.log(rng.random(len(o)))/C[k]; sc=s<np.minimum(t,ts); up=~sc&(ts<t); ge=~sc&~up; win=up&(d[:,1]>.661)
        L+=(w[win]*EK[k]/np.pi/.5635).sum()   # sky inside the window (its light spread over the cone's cosine share)
        x=o+d*np.where(sc,s,np.where(up,ts-1e-4,np.minimum(t,500)))[:,None]
        w[sc]*=B[k]/C[k]; q=x[sc]; cs=d[sc]@SUN; L+=(w[sc]*(1-G*G)/(4*np.pi*(1+G*G-2*G*cs)**1.5)*beam(q[:,1])*lit(q)).sum(); d[sc]=hg(d[sc])
        r=up&~win; d[r]*=[1,-1,1]
        y=x[ge]+nn[ge]*1e-3; al=np.where(i[ge]==99,RS,RR); L+=(w[ge]*al/np.pi*beam(y[:,1])*np.maximum(nn[ge]@SUN,0)*lit(y)).sum()
        w[ge]*=al; x[ge]=y; d[ge]=cosdir(nn[ge]); keep=~win&(w>1e-3); o,d,w=x[keep],d[keep],w[keep]
    return np.pi*L/N
V=lambda *a:np.array(a,float)
block=[(V(-2,0,-1),V(2,1.2,1))]
ledge=[(V(-2,0,-2),V(2,.9,-1)),(V(-2,.5,-1),V(2,.9,.5))]
arch=[(V(-3,0,-.7),V(-1.6,1.4,.7)),(V(1.6,0,-.7),V(3,1.4,.7)),(V(-3,1.4,-.7),V(3,1.9,.7))]
stack=[(V(-2,0,-1.2),V(2,1.4,0)),(V(-2,.2,0),V(2,.6,1)),(V(-2,1.1,0),V(2,1.4,1))]   # a head with two shelves one over the other: from above and from below the hollow between them cannot be seen
if __name__=='__main__':
    if '--dry' in sys.argv: C=C-B+1e-9; B=B*0+1e-9
    sky=np.array([E((0,0,8),(0,1,0),block,k) for k in range(3)]); top=ES*np.exp(-KS*H)+sky
    print('share of open sand\'s light, red green blue; open sand', np.round(top), 'lux, its sky part', np.round(sky/top,3))
    for n,p,nr,bx in [('open sand (sky part)',(0,0,8),(0,1,0),block),('wall mid',(0,.6,1),(0,0,1),block),('wall low',(0,.15,1),(0,0,1),block),('sand at wall foot 0.3 m, shade side',(0,0,-1.12),(0,1,0),block),
        ('ledge: back wall',(0,.25,-1),(0,0,1),ledge),('ledge: sand 0.5 m in',(0,0,-.0),(0,1,0),ledge),('ledge: sand 1.2 m in',(0,0,-.7),(0,1,0),ledge),('ledge: underside mid',(0,.5,-.25),(0,-1,0),ledge),
        ('arch: roof underside',(0,1.4,0),(0,-1,0),arch),('arch: sand in its shade',(0,0,0),(0,1,0),arch),('arch: inner leg',(-1.6,.7,0),(1,0,0),arch),
        ('stack: hollow, back wall',(0,.85,0),(0,0,1),stack),('stack: hollow, floor',(0,.6,.5),(0,1,0),stack),('stack: lower shelf, front',(0,.4,1),(0,0,1),stack),('stack: upper shelf, front',(0,1.25,1),(0,0,1),stack)]:
        e=[E(p,nr,bx,k)/top[k] for k in range(3)]; print('%-38s Vector3(%.3f, %.3f, %.3f)'%(n,*e))
