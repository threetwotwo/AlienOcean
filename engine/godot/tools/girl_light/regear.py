"""regear.py WORN_REST(old) WORN_POSE(old) OUT.pkl : the neck, collar, pack, straps and jacket that neck.py made in the arms-out pose, carried over to a finished film pose. Nothing of her pose, face, hands or gaze is touched."""
import sys,pickle,numpy as np
import neck as K; from fit import fit
from scipy.spatial import cKDTree
ss=K.ss; A=[p for p in pickle.load(open(sys.argv[1],'rb')) if not p[0].startswith('strands')]; W=[list(p) for p in pickle.load(open(sys.argv[2],'rb'))]
B=K.pieces([tuple(p) for p in A]); a={};b={}
for p,q in zip(A,B): a.setdefault(p[0],[]).append(p); b.setdefault(q[0],[]).append(q)
P=lambda d,n,i=0: np.asarray(d[n][i][1],float)
w0={}; [w0.setdefault(p[0],[]).append(p) for p in W]
H=fit(P(a,'cushion'),P(w0,'cushion')); C=fit(P(a,'collar'),P(w0,'collar')); D=fit(P(a,'pack'),P(w0,'pack')); print('head',H[2],'collar',C[2],'pack',D[2])
inv=lambda T,x: np.linalg.solve(T[0],(x-T[1]).T).T; fwd=lambda T,x: x@T[0].T+T[1]
np.savez('/tmp/regear_T.npz',HM=H[0],Ht=H[1],CM=C[0],Ct=C[1],DM=D[0],Dt=D[1])
def neckrest(p):
    x=inv(H,p); xc=inv(C,p); s=None
    for _ in range(6):
        s=ss(1.205,1.290,(x if s is None else y)[:,2])[:,None]; y=xc*(1-s)+x*s
    return y,s
# the jacket: same points in both poses; each carries its own small turn
ja,jw=P(a,'jacket'),P(w0,'jacket'); sub=np.arange(0,len(ja),4); tr=cKDTree(ja[sub]); 
def local(x,k=48):
    """the turn and shift of the cloth round each place x of the arms-out pose"""
    d,i=tr.query(x,k=k); w=np.exp(-(d/(d[:,-1:]*.6+1e-9))**2); w/=w.sum(1,keepdims=True); p,q=ja[sub][i],jw[sub][i]; cp,cq=(p*w[...,None]).sum(1),(q*w[...,None]).sum(1); S=np.einsum('nk,nki,nkj->nij',w,p-cp[:,None],q-cq[:,None]); U,_,Vt=np.linalg.svd(S); d=np.sign(np.linalg.det(np.einsum('nij,njk->nik',U,Vt))); Vt[:,2]*=d[:,None]; R=np.einsum('nji,nkj->nik',Vt,U); return R,cp,cq
seen={}; out=[]
for p in W:
    n=p[0]; i=seen.get(n,0); seen[n]=i+1; p=list(p)
    if n.startswith('strands') or n=='hair': continue
    V=np.asarray(p[1],float)
    if n=='skin_head':
        x,s=neckrest(V); y=K.form(x); d=y-x; p[1]=V+(d@C[0].T)*(1-s)+(d@H[0].T)*s; p[3]=K.paint(x,p[3]); print('head moves up to %.1f mm'%(1e3*np.linalg.norm(d,axis=1).max()))
    elif n=='collar': y=P(b,n); s=.30*ss(1.19,1.245,y[:,2])[:,None]; p[1]=fwd(C,y)*(1-s)+fwd(H,y)*s; p[2],p[3],p[4]=b[n][0][2],b[n][0][3],np.zeros(len(y))
    elif (n.startswith(('pack','petal','light','thr')) and n!='throat') : p[1]=fwd(D,P(b,n,i))
    elif n=='foam': k=int(np.argmin([np.linalg.norm(P(w0,'thrband',j).mean(0)-V[np.argsort(np.linalg.norm(V-P(w0,'thrband',j).mean(0),axis=1))[:50]].mean(0)) for j in (0,1)])); p[1]=V+fwd(D,P(b,'thrband',k)).mean(0)-P(w0,'thrband',k).mean(0)      # the jets begin at the small nozzles
    elif n=='strap': x=inv(D,V); y=K.strap(x); p[1]=V+(y-x)@D[0].T
    elif n in ('jacket','cord'):
        o=a[n][i]; q=K.cut([n,np.asarray(o[1],float),o[2],o[3],np.arange(len(o[1]))],K.HZ0); ix=np.asarray(q[4]); c0,rh=K.hull(P(a,'suit'),.680,.724); y=K.tuck(q[1],c0,rh); R,_,_=local(q[1]); p[1]=V[ix]+np.einsum('nij,nj->ni',R,y-q[1]); p[2]=q[2]; col=np.asarray(p[3],float); p[3]=col[ix] if col.ndim==2 else p[3]; p[4]=np.asarray(p[4])[ix] if np.ndim(p[4]) and len(p[4])==len(V) else p[4]
        if n=='jacket' and np.ndim(p[3])==2: p[3]=K.shade(q[1],p[3],n)
    elif n=='hem': y=P(b,n); R,cp,cq=local(y,160); p[1]=cq+np.einsum('nij,nj->ni',R,y-cp); p[2],p[3],p[4]=b[n][0][2],b[n][0][3],np.zeros(len(y))
    elif n=='suit':
        up=ss(.90,.95,inv(D,V)[:,2])[:,None]; k=cKDTree(jw[::4]).query(V)[1]; R,_,_=local(ja[::4]); x=(np.einsum('nji,nj->ni',R[k],V-jw[::4][k])+ja[::4][k])*(1-up)+inv(D,V)*up; col=np.array(p[3],float); z=x[:,2]; far=np.linalg.norm(V-jw[::4][k],axis=1)
        kk=np.where((z<.735)&(np.abs(x[:,0])<.27),(1-.36*ss(.655,.698,z))/(1-.64*ss(.577,.625,z)),1.); kk=1+(kk-1)*ss(.09,.04,far); col[:,:3]=np.clip(col[:,:3]*kk[:,None],0,1); p[3]=K.shade(x,col,'suit') 
    out.append(p)
pickle.dump(out,open(sys.argv[3],'wb')); print(len(out),'pieces')
