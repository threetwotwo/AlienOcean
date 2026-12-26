"""Ease: the cloth that a closed pose hides, given back to her suit. The suit was modelled with arms low and legs together, so sleeve and side, and the two trouser legs, are one sheet where they touch; when an arm goes up that sheet
has nothing to unfold and is pulled like a bat's wing (measured by limits.py: 9 times its length). A tailor cuts sleeve and side to the real armpit and lets the cloth fold away while the arm hangs. So here: she is set in an open pose
(arms well up, legs apart), wherever the cloth had to be pulled it is laid anew there as one smooth fillet between sleeve and side, it takes its joints from the body in that same open pose, and is taken back to the made pose, where it folds in.
  ease(V,T,C, coarse) -> V,T,C, joints and paint source      full piece of the suit in, a lighter one (90,000 triangles) out; builder axes"""
import os,time,numpy as np
from scipy.sparse import coo_matrix,diags,identity; from scipy.sparse.linalg import splu; from scipy.spatial import cKDTree
import weights as WG,limits as LM,sew
from weights import ss,g3,un,one,four
OPEN=LM.OPEN
def mats(p):      # joint matrices of a pose, Godot axes
    k=LM.Kit.__new__(LM.Kit); k.B=list(WG.BONES); k.O={b:WG.fr[b][0] for b in k.B}; return k.mats(p)
def bend(P,W,M,back=False):
    A=np.einsum('nb,bij->nij',W,M[0]); t=W@M[1]; X=g3(P)
    return un(np.linalg.solve(A,(X-t)[...,None])[...,0] if back else np.einsum('nij,nj->ni',A,X)+t)
def body_open(M):      # the body under the suit, in the open pose, with its joints: what the new cloth takes its joints from
    S=WG.split(WG.P0,WG.armM); return bend(WG.P0,S/np.maximum(S.sum(1),1e-9)[:,None],M),S
def grow(A,m,n):
    for _ in range(n): m=m|((A@m.astype(float))>0)
    return m
def bending(X,T,both=False):      # how much a surface bends, true to its size: thick and thin parts of the mesh count alike (area of every point, bending energy per m2)
    n=len(X); C=0
    for a,b,c in ((0,1,2),(1,2,0),(2,0,1)):
        u,v=X[T[:,b]]-X[T[:,a]],X[T[:,c]]-X[T[:,a]]; k=np.clip((u*v).sum(1)/np.maximum(np.linalg.norm(np.cross(u,v),axis=1),1e-12),.05,8)/2; i,j=T[:,b],T[:,c]; C=C+coo_matrix((np.r_[k,k,-k,-k],(np.r_[i,j,i,j],np.r_[i,j,j,i])),shape=(n,n))
    ar=np.bincount(T.ravel(),np.repeat(np.linalg.norm(np.cross(X[T[:,1]]-X[T[:,0]],X[T[:,2]]-X[T[:,0]]),axis=1)/6,3),n); ar=np.maximum(ar,1e-7); C=C.tocsr(); return (ar,C.T@diags(1/ar)@C)+((C,) if both else ())
PLAIN=np.array([.859,.357,.006])      # her yellow where nothing shades it
def soft(X,T,l=None,n=3):      # joints change slowly over the cloth, on the same number of centimetres whatever the size of the triangles: a step of two hundredths is a dent of 3 mm once the arm hangs
    ar,_,C=bending(X,T,True); H=splu((diags(ar)+(l or float(os.environ.get('EASE_WIDE','.014')))**2*C).tocsc())
    def f(W):
        a=np.flatnonzero(W.sum(0)>0); Y=W[:,a]
        for _ in range(n): Y=H.solve(ar[:,None]*Y)
        W=np.zeros_like(W); W[:,a]=np.clip(Y,0,1); return W
    return f
def ease(V,T,C,coarse,out=None):
    t0=time.time(); f,iv=sew.weld(V,T); X=V[f]; t=iv[T]; t=t[(t[:,0]!=t[:,1])&(t[:,1]!=t[:,2])&(t[:,0]!=t[:,2])]; M=mats(OPEN)
    c=coarse(X,t); u=np.unique(c); r=np.full(len(X),-1); r[u]=np.arange(len(u)); c=r[c]; P=X[u]; W0=four(WG.weights_of('suit',P,c,soft(P,c))); Q0=bend(P,W0,M)      # a lighter copy to work on
    e=np.vstack([c[:,[0,1]],c[:,[1,2]],c[:,[2,0]]]); pull=np.linalg.norm(Q0[e[:,0]]-Q0[e[:,1]],axis=1)/np.maximum(np.linalg.norm(P[e[:,0]]-P[e[:,1]],axis=1),1e-6); h=np.zeros(len(P)); np.maximum.at(h,e[:,0],pull); np.maximum.at(h,e[:,1],pull)
    x,z=np.abs(P[:,0]),P[:,2]; wall=lambda v,a,b,m:ss(a,a+m,v)*ss(b,b-m,v); soft_box=np.maximum(wall(x,.06,.36,.03)*wall(z,.88,1.165,.035),ss(.15,.12,x)*wall(z,.42,float(os.environ.get('EASE_TOP','.70')),.035)); box=soft_box>.6; seed=(h>float(os.environ.get('EASE_PULL','1.3')))&box; d=cKDTree(Q0[seed]).query(Q0,workers=-1)[0]; far,near=[float(v) for v in os.environ.get('EASE_ROOM','.050,.015').split(',')]
    free=ss(far,near,d)*soft_box; hold=(1-free)**2*40+1e-5+(free<=0)*1e6; A,Mn=sew.lap(c,len(P)); L=identity(len(P))-Mn; S=splu((diags(hold)+4000*(L.T@L)).tocsc()); Q1=S.solve(hold[:,None]*Q0)
    B1,S1=body_open(M); tb=cKDTree(B1)
    def on(q): d,j=tb.query(q,k=12,workers=-1); w=np.exp(-((d-d[:,:1])/.008)**2); w/=w.sum(1)[:,None]; b=(B1[j]*w[...,None]).sum(1); v=q-b; l=np.linalg.norm(v,axis=1); return b,v/np.maximum(l,1e-6)[:,None],l
    # laid over the body with the suit's own thickness, as it has it all round the place
    th=on(Q0)[2]; th[free>0]=np.median(th[(free<=0)&box]); i=free>0
    for _ in range(400): th=np.where(i,Mn@th,th)
    low_=ss(.80,.72,z); th=np.maximum(th,(.028+float(os.environ.get("EASE_LOOSE",".012"))*low_)*(free>0)); pull_=float(os.environ.get('EASE_BODY','1.0')); hd=(1-free)**2*40+(free<=0)*1e6; bd=pull_*free**2; ar,K=bending(Q1,c); S=splu((diags(ar*(hd+bd))+float(os.environ.get('EASE_LEN','.028'))**4*K).tocsc())
    for _ in range(int(os.environ.get('EASE_IT','14'))): b,v,l=on(Q1); Y=Q1+np.clip(th-l,-.012,.012)[:,None]*v; Q1=S.solve(ar[:,None]*(hd[:,None]*Q0+bd[:,None]*Y))
    print('ease: %d points of %d laid anew, moved up to %.0f mm, thickness %.0f to %.0f mm, %.0f s'%((free>.5).sum(),len(P),1e3*np.linalg.norm(Q1-Q0,axis=1).max(),*np.percentile(1e3*on(Q1)[2][free>.5],[5,95]),time.time()-t0))
    def joints(q,p):      # of new cloth: the open body's, over a hand's width; low on her side it stays with belt and jacket
        d,j=tb.query(q,k=60,workers=-1); w=np.exp(-((d-d[:,:1])/.016)**2)/(d+.004); w/=w.sum(1)[:,None]; o=(S1[j]*w[...,None]).sum(1); return o/o.sum(1)[:,None]
    J1=joints(Q1,P); fr3=free[:,None]
    limb=[k for k,b in enumerate(WG.BONES) if b.startswith(('upperarm','lowerarm','hand','thigh','calf'))]; rest_=[k for k in range(len(WG.BONES)) if k not in limb]      # from trunk to limb on a short way, right in the armpit: there the cloth folds in unseen when the arm hangs, further down it would hang over her side
    a=J1[:,limb].sum(1); lo_,hi_=[float(v) for v in os.environ.get('EASE_SHARP','.35,.95').split(',')]; a1=ss(lo_,hi_,a); J1[:,limb]*=(a1/np.maximum(a,1e-6))[:,None]; J1[:,rest_]*=((1-a1)/np.maximum(1-a,1e-6))[:,None]; J1=soft(Q1,c,float(os.environ.get('EASE_PIT','.007')))(J1); up=P[:,2]>.85; p=bend(Q1,J1,M,True); J1[up]=WG.under(p[up],J1[up],ss(.5,0,J1[up][:,limb].sum(1)))
    W1=W0*(1-fr3)+J1*fr3; g=ss(0,.4,free)[:,None]; W1=four(W1*(1-g)+soft(Q1,c,float(os.environ.get('EASE_PIT','.007')))(W1)*g); P1=bend(Q1,W1,M,True)
    if out is not None: out.update(P=P,P1=P1,c=c,W0=W0,W1=W1,Q0=Q0,Q1=Q1,free=free,seed=seed)
    # the paint: the closed pose's shade is painted into the cloth where sleeve and side, and the two legs, had touched: a dark patch once they part. Shade is cloth of her yellow's hue, only darker, so it goes back to plain cloth; a stitched line
    # is redder and stays, except on cloth that lay hidden, where only torn bits of it were. The game's own light shades the fold while it is one
    Cc=C[f][u][:,:3]; a_,_,K_=bending(Q1,c,True); H_=splu((diags(a_)+float(os.environ.get('EASE_SHADE','.012'))**2*K_).tocsc()); sm=lambda v:np.clip(H_.solve(a_*v),0,1); share=sm(np.maximum(np.maximum(soft_box**.5,ss(.05,.4,free)),wall(z,.34,.80,.02)*ss(.30,.27,x))); hid=sm(ss(.15,.5,free)); tr=cKDTree(P); r_=np.maximum(Cc[:,0],1e-4); lit=((Cc[:,2]/r_<.12)&(Cc[:,1]/r_>.37)&(r_>.74))*1.; Hw=splu((diags(a_)+.030**2*K_).tocsc()); sw=lambda v:Hw.solve(a_*Hw.solve(a_*v)); plain=np.clip((sw(lit*r_)+.002*PLAIN[0])/(np.maximum(sw(lit),0)+.002),.80,.95)      # how light the plain cloth round every place is
    def plain_paint(q,col):
        d,j=tr.query(q,k=6,workers=-1); w=1/(d+1e-4)**2; w/=w.sum(1)[:,None]; at=lambda v:(v[j]*w).sum(1); col=np.array(col[:,:3],float); r=np.maximum(col[:,0],1e-4); g_=col[:,1]/r; y=(col[:,2]/r<.12)&(g_>.18)&(r>.05); s_=at(share)*np.maximum(ss(.29,.37,g_),at(hid))*y; base=at(plain); dark=np.minimum(np.log(r/base),0)
        return col*(1-s_)[:,None]+PLAIN/PLAIN[0]*(base*np.exp(.12*dark)*s_)[:,None]
    C=np.array(C,float); Cw=C[f]; new=plain_paint(X,Cw); print('shade taken out of the paint: %.0f %% of the suit lighter by a tenth or more'%(100*(new[:,0]>Cw[:,0]*1.1).mean())); Cw[:,:3]=new; C=None
    # what the paint is taken from: the full piece where nothing was moved, the new cloth, split fine, where it was
    N=sew.vn(X,t); go=P1-P; Np=sew.vn(P,c); N1=sew.vn(P1,c); d,j=tr.query(X,k=8,workers=-1); w=((Np[j]*N[:,None]).sum(2)>.2)/(d+3e-4)**2+1e-9; w/=w.sum(1)[:,None]; far_=np.linalg.norm((go[j]*w[...,None]).sum(1),axis=1); q=ss(1e-4,6e-4,far_)[:,None]      # every point of the full piece goes along with the light copy round it, so the paint stays as fine as it was
    Xm=X+(go[j]*w[...,None]).sum(1); Nm=N*(1-q)+(N1[j]*w[...,None]).sum(1)*q; Nm/=np.maximum(np.linalg.norm(Nm,axis=1),1e-6)[:,None]
    k4=np.argsort(-W1,axis=1)[:,:4]; return P1,c,Cw[u],dict(mask=free,K=k4.astype(np.uint8),W=np.take_along_axis(W1,k4,1).astype(np.float32),hi=(Xm.astype(np.float32),Nm.astype(np.float32),Cw.astype(np.float32)))
