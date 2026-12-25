"""Two places where the film model's cloth is crumpled in a way nobody sees from afar and everybody sees in the game up close (Gary, 25 Dec: "no clipping"), made clean before the girl is made light.
gusset(): the suit is one skin, folded onto itself in the armpit and between the trouser legs; the fold was full of crumbs and small tears. The skin there is laid anew as one smooth web between sleeve and side, as a tailor's gusset.
cuffs(): sleeve end and knitted cuff were two open tubes, torn by the simplifier. Now one closed ribbed cuff that begins inside the cream ring, narrows and rolls in onto her wrist.
plain(): the open skirt of the film model left its shadow on the trousers in bright and grey patches (neck.py took out one height, but the shadow was not level): measured on cream and yellow, taken out."""
import numpy as np
from scipy.sparse import coo_matrix,diags,identity; from scipy.sparse.linalg import spsolve; from scipy.spatial import cKDTree
RIBS=44
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def weld(V,T): _,f,i=np.unique(np.round(V*1e6).astype(np.int64),axis=0,return_index=True,return_inverse=True); return f,i.ravel()
def lap(T,n): e=np.vstack([T[:,[0,1]],T[:,[1,2]],T[:,[2,0]]]); A=coo_matrix((np.ones(2*len(e)),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),shape=(n,n)).tocsr(); A.data[:]=1; return A,diags(1/np.maximum(np.asarray(A.sum(1)).ravel(),1))@A
def vn(V,T): f=np.cross(V[T[:,1]]-V[T[:,0]],V[T[:,2]]-V[T[:,0]]); N=np.zeros_like(V); [np.add.at(N,T[:,k],f) for k in range(3)]; return N/np.maximum(np.linalg.norm(N,axis=1),1e-12)[:,None]
def fold(X,Q,t,box,pick,near,far,lam=400.,name=''):
    """lay the cloth anew round crumbs: pick(P, opp) says which points are crumbs, opp = how much a point's cloth looks the other way than cloth 4 mm beside it (cosine, -1 to 1)"""
    n=len(X); tb=t[box[t].all(1)]; u=np.unique(tb); r=np.full(n,-1); r[u]=np.arange(len(u)); tt=r[tb]; P=X[u]; A,M=lap(tt,len(u)); N=vn(P,tt)
    j=cKDTree(P).query_ball_point(P,.004,workers=-1); opp=np.array([(N[q]@N[i]).min() for i,q in enumerate(j)]); crumb=pick(P,opp)
    if not crumb.any(): print('fold',name,'no crumbs'); return
    free=ss(far,near,cKDTree(P[crumb]).query(P,workers=-1)[0]); m=np.zeros(n,bool); m[np.unique(t[~box[t].all(1)])]=True; free[m[u]]=0; hold=(1-free)**2*50+1e-4+(free<=0)*1e6
    L=identity(len(u))-M; Y=spsolve((diags(hold)+lam*(L.T@L)).tocsc(),hold[:,None]*P); c=Q[u]
    for _ in range(200): c=c*(1-free[:,None])+(M@c)*free[:,None]
    X[u]=Y; Q[u]=c; print('fold',name,'points',len(u),'crumbs',int(crumb.sum()),'moved up to %.1f mm'%(1e3*np.linalg.norm(Y-P,axis=1).max()),'laid anew',int((free>.5).sum()))
def welded(V,T,C): f,iv=weld(V,T); t=iv[T]; return V[f].copy(),C[f].copy(),t[(t[:,0]!=t[:,1])&(t[:,1]!=t[:,2])&(t[:,0]!=t[:,2])],iv
def gusset(V,T,C):
    X,Q,t,iv=welded(V,T,C)
    for s in (1,-1):      # the fold runs down from the front of the shoulder to the armpit and up again behind
        off=lambda P:np.abs(P[:,0]*s-.147-.18*(1.092-P[:,2]))
        fold(X,Q,t,(X[:,0]*s>.085)&(X[:,0]*s<.24)&(X[:,2]>.955)&(X[:,2]<1.165),lambda P,o:(off(P)<.022)&(P[:,2]<1.105)&(o<np.where((off(P)<.012)&(P[:,2]<1.05),.15,-.30)),.013,.026,name='armpit')
    fold(X,Q,t,(np.abs(X[:,0])<.085)&(X[:,2]>.47)&(X[:,2]<.72),lambda P,o:(np.abs(P[:,0])<.0095)&(P[:,2]<.695),.010,.024,name='between the trouser legs')
    return X[iv],Q[iv]
def crumbs(V,T,C,name):      # a stitched seam that folds over itself for a few mm turns into a dark speck
    X,Q,t,iv=welded(V,T,C); fold(X,Q,t,np.ones(len(X),bool),lambda P,o:o<-.30,.004,.010,name=name); return X[iv],Q[iv]
def frame(ring):
    c=ring.mean(0); vt=np.linalg.svd(ring-c,full_matrices=False)[2]; a=vt[2]*(1 if vt[2][2]<0 else -1); x=np.cross(a,[0,1.,0]); x/=np.linalg.norm(x); return c,a,x,np.cross(a,x)
# (m along the wrist from the middle of the ring, radius m or None = that much over her skin, share of the way from the ring's round to her wrist's own shape)
LINE=[(-.004,.0430,0),(.001,.0408,0),(.008,.0392,0),(.016,.0376,.1),(.024,.0356,.25),(.031,.0338,.45),(.037,.0322,.6),(.0415,.0306,.7),(.0440,.0286,.8),(.0447,.0264,.9),(.0436,.0240,1.),(.040,.0205,1.),(.034,.0165,1.)]
def cuffs(ring,skin,col):
    """one side: (low piece V,N,C,T) and (dense piece V,N,C)"""
    c,a,x,y=frame(ring); d=skin-c; h=d@a; m=(h>.030)&(h<.048)&(np.hypot(d@x,d@y)<.032); px,py=(d@x)[m],(d@y)[m]; mid=np.array([(px.max()+px.min())/2,(py.max()+py.min())/2]); th=np.arctan2(py-mid[1],px-mid[0]); rr=np.hypot(px-mid[0],py-mid[1])
    g=np.linspace(-np.pi,np.pi,73)[:-1]; q=np.array([np.percentile(rr[np.abs((th-t+np.pi)%(2*np.pi)-np.pi)<.12],90) for t in g]); F=np.fft.rfft(q); F[5:]=0; q=np.fft.irfft(F,72); wr=lambda t:np.interp(t,np.r_[g,np.pi],np.r_[q,q[0]])
    LN=np.array(LINE); s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(LN[:,:2],axis=0),axis=1))]
    def lay(nu,nv,ribs):
        t=-np.pi+2*np.pi*np.arange(nu)/nu; k=np.interp(np.linspace(0,1,nv)*s[-1],s,np.arange(len(s))); from_=lambda i:np.interp(k,np.arange(len(s)),LN[:,i])
        from scipy.interpolate import PchipInterpolator as PI; hh,rad,sh=[PI(s,LN[:,i])(np.linspace(0,1,nv)*s[-1]) for i in range(3)]; sh=np.clip(sh,0,1)
        R=rad[:,None]+sh[:,None]*(wr(t)[None]-q.mean())*1.; amp=.00115*ss(.0445,.040,np.abs(hh))*ss(0,.010,np.linspace(0,1,nv)*s[-1])*(np.linspace(0,1,nv)*s[-1]<s[-3]); rb=np.abs(np.cos(t*RIBS/2))**.7; R=R+(rb[None]-.62)*amp[:,None]*(1 if ribs else 0)
        X=R*np.cos(t)[None]+sh[:,None]*mid[0]; Y=R*np.sin(t)[None]+sh[:,None]*mid[1]; P=c+X[...,None]*x+Y[...,None]*y+hh[:,None,None]*a
        i,j=np.meshgrid(np.arange(nv-1),np.arange(nu),indexing='ij'); A=i*nu+j; B=i*nu+(j+1)%nu; T=np.concatenate([np.stack([A,B,B+nu],-1).reshape(-1,3),np.stack([A,B+nu,A+nu],-1).reshape(-1,3)]); V=P.reshape(-1,3); N=vn(V,T)
        o=(V-(c+((V-c)@a)[:,None]*a+(sh[:,None]*mid[0]).repeat(nu,1).reshape(-1,1)*x+(sh[:,None]*mid[1]).repeat(nu,1).reshape(-1,1)*y)); f=(N*o).sum(1)[:nu*nv//2].mean()
        if f<0: T=T[:,::-1]; N=-N
        deep=np.linspace(0,1,nv)*s[-1]; dark=1-.55*ss(s[-4],s[-1],deep); C=(col[None,None]*(.74+.30*rb[None,:,None] if ribs else np.ones((1,nu,1)))*dark[:,None,None]*np.ones((nv,nu,1))).reshape(-1,3); return V,N,C.clip(0,1),T
    return lay(48,14,False),lay(RIBS*10,90,True)
def trim(V,T,rings):      # what is left of the old sleeve ends beyond the middle of the ring
    k=np.zeros(len(V),bool)
    for r in rings: c,a,x,y=frame(r); d=V-c; h=d@a; k|=(h>-.0015)&(h<.06)&(np.hypot(d@x,d@y)<.055)
    return T[~k[T].any(1)]
def plain(V,C,z0=.46,z1=.735):
    V=np.asarray(V,float); C=np.array(C,float); r=np.maximum(C[:,0],1e-4); g,b=C[:,1]/r,C[:,2]/r; ref=np.where((b>.45)&(b<1.2)&(g<1.2)&(C[:,0]>.42),.92,np.where((b<.12)&(g>.3),.83,0)); m=(V[:,2]>z0-.03)&(V[:,2]<z1+.02)&(np.abs(V[:,0])<.27); k=np.flatnonzero(m&(ref>0)&(C[:,0]>.12))
    _,i=np.unique(np.floor(V[k]/.010).astype(np.int64),axis=0,return_inverse=True); i=i.ravel(); n=np.bincount(i); q=np.log(C[k,0]/ref[k]); o=np.lexsort((q,i)); at=np.r_[0,np.cumsum(n)[:-1]]; mid=q[o][at+(n*.6).astype(int)]; c=np.stack([np.bincount(i,V[k,a])/n for a in range(3)],1); ok=n>5; c,mid=c[ok],mid[ok]
    j=np.flatnonzero(m); d,e=cKDTree(c).query(V[j],k=16,workers=-1); w=np.exp(-(d/.011)**2)+1e-9; s=np.exp((mid[e]*w).sum(1)/w.sum(1)); z=V[j,2]; want=1-.36*ss(.655,.698,z); f=np.clip(want/s,.6,1.9); t=ss(z1,z1-.015,z)*ss(z0,z0+.04,z); C[j,:3]=np.clip(C[j,:3]*(1+(f-1)*t)[:,None],0,.95)
    for kind in (.92,.83):      # between the two stitched seams the shadow's torn edge had eaten into the colour itself: plain cloth there
        g=ref[j]==kind; a=j[g&(z>.48)&(z<.53)]; a=a[C[a,0]>.6]; base=np.median(C[a,:3],0); h=(ss(.553,.570,z)*ss(.688,.672,z)*g)[:,None]; C[j,:3]=C[j,:3]*(1-h)+base*want[:,None]*h
    return C
def shut(V,N,C,T):      # close the open ends of a light piece (a cord that ends at the band showed its inside, a dark speck of 3 mm)
    f,iv=weld(V,T); t=iv[T]; e=np.vstack([t[:,[0,1]],t[:,[1,2]],t[:,[2,0]]]); have=set(map(tuple,e)); nxt={}
    for a,b in e:
        if (b,a) not in have: nxt.setdefault(b,[]).append(a)      # the other way round: the lid faces outwards
    V,N,C,T=[list(x) for x in (V,N,C,T)]; lids=0
    while nxt:
        a=next(iter(nxt)); loop=[a]; p=a
        while p in nxt:
            q=nxt[p].pop(); nxt[p] or nxt.pop(p); p=q
            if p==a: break
            loop.append(p)
        if p!=a or len(loop)<3: continue
        P=np.array([V[f[i]] for i in loop]); w=np.cross(P-P.mean(0),np.roll(P,-1,0)-P.mean(0)).sum(0); w/=max(np.linalg.norm(w),1e-12); k=len(V); V+=[*P,P.mean(0)]; N+=[w]*(len(P)+1); C+=[C[f[i]] for i in loop]+[C[f[loop[0]]]]; T+=[[k+i,k+(i+1)%len(P),k+len(P)] for i in range(len(P))]; lids+=1
    print('lids',lids); return [np.array(x) for x in (V,N,C,T)]
