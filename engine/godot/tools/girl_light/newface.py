"""newface.py child WORN.pkl OUT.pkl : the face she has since 26 Dec 2026 (childface.py) on a finished girl in the rest pose.
newface.py WORN.pkl OUT.pkl OLD_EXPR NEW_EXPR [OLD_RIG.pkl] : a new head on a finished girl (rest pose or key picture), in a minute instead of a new build.
The head's shape lives in headsdf.py (film model's src). Everything else that is worn (hair, headphones, collar, suit) stays; what the dressing did to the old head is carried over to the new one:
where it stands, how the chin band presses the throat, the slim neck, and the shade that hair and headphones lay on the skin. OLD_EXPR, NEW_EXPR = a name in facerig.EXPR or json."""
import sys,os,json,pickle,numpy as np; sys.path.insert(0,'/home/user/gd')
from scipy.spatial import cKDTree
import facerig as FR
HEAD=('skin_head','eye','filmcornea','eyeball','eyeframe','lash','moist','brow','lipin','throat','teeth','tongue'); INSIDE=('lipin','throat','teeth','tongue')
is_head=lambda n: any(n==h or n.startswith(h+'_') for h in HEAD) and n!='skin_hands'
def expr(e): return dict(FR.EXPR[e]) if e in FR.EXPR else json.loads(open(e).read() if os.path.exists(e) else e)
def likeness(A,B):      # B = A @ M + t, M a turn times one scale
    a,b=A.mean(0),B.mean(0); U,S,Vt=np.linalg.svd((A-a).T@(B-b)); D=np.diag([1,1,np.sign(np.linalg.det(U@Vt))]); R=U@D@Vt; k=(S*np.diag(D)).sum()/((A-a)**2).sum(); return k*R,b-a@(k*R)
def carry(tree,val,q,k,w):      # a field known at the old points, softly read at new ones
    d,i=tree.query(q,k=k); g=np.exp(-(d/w)**2)+1e-9; return (val[i]*g[...,None]).sum(1)/g.sum(1)[:,None]
def own_shade(p,V,D,mid):      # how much of the sky each point of the bare head sees, as ao.py lays it on the skin of a dressed one
    import ao; q=(p[0],V,p[2],np.ones((len(V),3)),None,'skin'); return np.asarray(ao.bake([q],{'head':(D,mid)})[0][0][3],float)
def face(worn,old,new):
    W=[p for p in worn if is_head(p[0])]; by=lambda L: (lambda d: [d.setdefault(p[0],[]).append(p) for p in L] and d)({}); w,o,n=by(W),by(old),by(new); print({k:(len(w[k]),len(o.get(k,[])),len(n.get(k,[]))) for k in w})
    P=lambda d,k,i=0: np.asarray(d[k][i][1],float); M,t=likeness(np.vstack([P(o,'eye',i) for i in (0,1)]),np.vstack([P(w,'eye',i) for i in (0,1)])); print('eyes sit within %.3f mm'%(1e3*np.abs(np.vstack([P(o,'eye',i) for i in (0,1)])@M+t-np.vstack([P(w,'eye',i) for i in (0,1)])).max()),'size %.4f'%np.cbrt(np.linalg.det(M)))
    so,sw,sn=P(o,'skin_head'),P(w,'skin_head'),P(n,'skin_head'); assert len(so)==len(sw),'the old expression is not the one she wears'
    move=sw-(so@M+t); tint=np.asarray(w['skin_head'][0][3],float)[:,:3]/np.maximum(np.asarray(o['skin_head'][0][3],float)[:,:3],1e-3)
    D=(M/np.cbrt(np.linalg.det(M))).T; mid=np.vstack([P(w,'eye',i) for i in (0,1)]).mean(0); own=lambda h,V: own_shade(h,V,D,mid)      # the shade a head lays on itself is made anew: the old nose's shade on the new nose looked like dirt
    tint=np.clip(tint/own(o['skin_head'][0],sw),0,1.3); fresh=own(n['skin_head'][0],sn@M+t); s=np.arange(0,len(so),61); T=cKDTree(so); Ts=cKDTree(so[s]); print('dressing moved the skin by up to %.1f mm, shade %.2f to %.2f'%(1e3*np.linalg.norm(move,axis=1).max(),*np.percentile(tint,[1,99])))
    used=np.zeros(len(so),bool); used[np.unique(np.asarray(w['skin_head'][0][2]))]=True; mv=lambda q: carry(T,move,q,6,.004); out=[]
    for name,L in n.items():
        for i,p in enumerate(L):
            p=list(p); v=np.asarray(p[1],float); c=np.asarray(p[3],float); face_=v[:,2]>1.30; p[1]=v@M+t+mv(v) if name in ('skin_head','lipin','brow') else v@M+t
            if name=='skin_head':
                p[3]=c[:,:3]*np.clip(carry(Ts,tint[s],v,24,.009),0,1.3)*fresh; F=np.asarray(p[2]); hid=~used[T.query(v)[1]]; p[2]=F[~hid[F].all(1)]; p[4]=p[4] if p[4] is not None else np.ones(len(v))
            elif name in INSIDE and i<len(w.get(name,[])) and len(w[name][i][1])==len(v) and np.ndim(w[name][i][3])==2: p[3]=c[:,:3]*np.clip(np.asarray(w[name][i][3],float)[:,:3]/np.maximum(np.asarray(o[name][i][3],float)[:,:3],1e-3),0,1.5)
            if p[4] is None: p[4]=np.ones(len(v))*(p[5]=='skin')
            out.append(tuple(p))
    # the soft rim of the chin band seals her air: it goes with the cheek it lies on (a slimmer jaw left an open slit beside it)
    nv=np.asarray([p for p in out if p[0]=='skin_head'][0][1]); To=cKDTree(sw[used]); Tn=cKDTree(nv); keep=[]
    for p in worn:
        if is_head(p[0]): continue
        if p[0]=='gasket':
            v=np.asarray(p[1],float); d,i=To.query(v); po=sw[used][i]; sh=(nv[Tn.query(po)[1]]-po)*(1-np.clip((d-.002)/.014,0,1)**2*(3-2*np.clip((d-.002)/.014,0,1)))[:,None]; sh=carry(cKDTree(v),sh,v,min(60,len(v)),.004); p=list(p); p[1]=v+sh; p=tuple(p); print('rim of the chin band follows her cheek by up to %.1f mm'%(1e3*np.linalg.norm(sh,axis=1).max()))
        keep.append(p)
    return out+keep
def child(worn,shade=.55):
    """the child's head of childface.py on a finished girl in the rest pose: it was made to stand there, so it only takes the tone of her hands and the soft shade of hair, headphones and collar; the chin band's rim follows her cheek"""
    import childface,ao; face=childface.load(); new=[list(p) for p in face.make({})]; c=np.asarray(new[0][3],float); c=c/np.median(c,0); lo=face.soft(c); c=childface.SKIN*lo**np.array([1,.72,.72])*np.clip(c/lo,.3,2)**1.2; w=childface.ss(.04,.45,face.up(childface.Z['mouth'].astype(float)[:,None])); new[0][3]=c*(1-w)+np.minimum(c,np.array([.21,.046,.040]))*w;      # the rolled edge between the lips: no sky gets in there
    new=[tuple(p) for p in new]; old=np.asarray([p for p in worn if p[0]=='skin_head'][0][1],float); nv=np.asarray(new[0][1]); To,Tn=cKDTree(old),cKDTree(nv); keep=[]
    for p in worn:
        if is_head(p[0]): continue
        if p[0]=='gasket':
            p=list(p); v=np.asarray(p[1],float); d,i=To.query(v); po=old[i]; f=1-np.clip((d-.002)/.014,0,1)**2*(3-2*np.clip((d-.002)/.014,0,1)); sh=nv[Tn.query(po)[1]]-po; sh*=np.minimum(1,.010/np.maximum(np.linalg.norm(sh,axis=1),1e-9))[:,None]*f[:,None]; p[1]=v+carry(cKDTree(v),sh,v,60,.004); print('chin rim moves up to %.1f mm'%(1e3*np.linalg.norm(p[1]-v,axis=1).max())); p=tuple(p)
        keep.append(p)
    out,_=ao.bake(keep+new,{'head':(np.eye(3),np.array([0,-.05,1.40]))},k=shade); a,b=[np.asarray([p for p in q if p[0]=='skin_head'][0][3]) for q in (out,new)]; f=a[:,1]/b[:,1]; print('shade on her skin: middle %.2f, darkest %.2f'%(np.median(f[nv[:,1]<-.12]),f[nv[:,1]<-.12].min())); return out
if __name__=='__main__' and sys.argv[1]=='child': pickle.dump(child(pickle.load(open(sys.argv[2],'rb'))),open(sys.argv[3],'wb'),protocol=4)
elif __name__=='__main__':
    fo=FR.Face.__new__(FR.Face); fo.__dict__=pickle.load(open(sys.argv[5] if len(sys.argv)>5 else '/tmp/face_rig_old.pkl','rb')); worn=pickle.load(open(sys.argv[1],'rb')); r=face(worn,fo.make(expr(sys.argv[3])),FR.load().make(expr(sys.argv[4]))); pickle.dump(r,open(sys.argv[2],'wb')); print(len(worn),'->',len(r),'pieces')
