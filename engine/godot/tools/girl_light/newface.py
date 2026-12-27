"""newface.py child WORN.pkl OUT.pkl : the face she has since 26 Dec 2026 (childface.py) on a finished girl in the rest pose.
newface.py posed WORN.pkl REST.pkl OUT.pkl UNITS.json OLD_EXPR REST_EXPR OLD_RIG.pkl : the same head on the girl of a key picture (WORN: posed, REST: the same girl at rest, both still with the old film head in the looks OLD_EXPR and REST_EXPR).
newface.py WORN.pkl OUT.pkl OLD_EXPR NEW_EXPR [OLD_RIG.pkl] : a new head on a finished girl (rest pose or key picture), in a minute instead of a new build.
The head's shape lives in headsdf.py (film model's src). Everything else that is worn (hair, headphones, collar, suit) stays; what the dressing did to the old head is carried over to the new one:
where it stands, how the chin band presses the throat, the slim neck, and the shade that hair and headphones lay on the skin. OLD_EXPR, NEW_EXPR = a name in facerig.EXPR or json."""
import sys,os,json,pickle,numpy as np; sys.path.insert(0,'/home/user/gd')
from scipy.spatial import cKDTree
import scipy.sparse as sp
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
def toned(face,u):      # the child's head with these units, its paint in the tone of her hands
    import childface; new=[list(p) for p in face.make(u)]; c=np.asarray(new[0][3],float); c=c/np.median(c,0); lo=face.soft(c); c=childface.SKIN*lo**np.array([1,.72,.72])*np.clip(c/lo,.3,2)**1.2; w=childface.ss(.04,.45,face.up(childface.Z['mouth'].astype(float)[:,None])); new[0][3]=c*(1-w)+np.minimum(c,np.array([.21,.046,.040]))*w; return new      # the rolled edge between the lips: no sky gets in there
def child(worn,shade=.55):
    """the child's head of childface.py on a finished girl in the rest pose: it was made to stand there, so it only takes the tone of her hands and the soft shade of hair, headphones and collar; the chin band's rim follows her cheek"""
    import childface,ao; new=[tuple(p) for p in toned(childface.load(),{})]; old=np.asarray([p for p in worn if p[0]=='skin_head'][0][1],float); nv=np.asarray(new[0][1]); To,Tn=cKDTree(old),cKDTree(nv); keep=[]
    for p in worn:
        if is_head(p[0]): continue
        if p[0]=='gasket':
            p=list(p); v=np.asarray(p[1],float); d,i=To.query(v); po=old[i]; f=1-np.clip((d-.002)/.014,0,1)**2*(3-2*np.clip((d-.002)/.014,0,1)); sh=nv[Tn.query(po)[1]]-po; sh*=np.minimum(1,.010/np.maximum(np.linalg.norm(sh,axis=1),1e-9))[:,None]*f[:,None]; p[1]=v+carry(cKDTree(v),sh,v,60,.004); print('chin rim moves up to %.1f mm'%(1e3*np.linalg.norm(p[1]-v,axis=1).max())); p=tuple(p)
        keep.append(p)
    out,_=ao.bake(keep+new,{'head':(np.eye(3),np.array([0,-.05,1.40]))},k=shade); a,b=[np.asarray([p for p in q if p[0]=='skin_head'][0][3]) for q in (out,new)]; f=a[:,1]/b[:,1]; print('shade on her skin: middle %.2f, darkest %.2f'%(np.median(f[nv[:,1]<-.12]),f[nv[:,1]<-.12].min())); return out
def gear(keep,rest,M,t,skin,F):      # the chin band with its cushion and glass hung lower for the old, longer chin: they go back towards where they stand at rest until the cushion lies on her chin again, then its rim follows her cheek
    G=[p for p in keep if p[0] in ('chinband','gasket') or p[0].startswith('film')]; R0={}; [R0.setdefault(p[0],[]).append(np.asarray(p[1],float)@M+t) for p in rest if p[0] in {q[0] for q in G}]; T=cKDTree(skin); n={}; I=np.linalg.inv(M); gk=[p for p in G if p[0]=='gasket'][0]; k1=np.asarray(gk[1],float); k0=R0['gasket'][0]; mid=np.abs(((k1-t)@I)[:,0])<.025
    def gap(a): v=(k0*(1-a)+k1*a)[mid]; return np.percentile(T.query(v)[0],2)
    A=np.linspace(-.3,1,27); g=np.array([gap(a) for a in A]); a=float(A[np.flatnonzero(g>g.min()+.0006)[0]] if (g>g.min()+.0006).all() else A[len(A)-1-np.argmax((g<=max(.0012,g.min()+.0003))[::-1])]); print('cushion to chin mm',(g*1e3).round(1),'-> share of the old open jaw %.2f'%a); out=[]
    for p in keep:
        if p[0] in R0:
            i=n.get(p[0],0); n[p[0]]=i+1; q=R0[p[0]]
            if i<len(q) and len(q[i])==len(p[1]): p=list(p); p[1]=q[i]*(1-a)+np.asarray(p[1],float)*a; p=tuple(p)
            else: print(p[0],'keeps its place')
        if p[0]=='gasket':      # the cushion's inner edge seals her air: every point of it stands as far off the new cheek as it stood off the old one
            import body; r=[q for q in rest if q[0]=='skin_head'][0]; f=np.asarray(r[2]); rv=np.asarray(r[1],float); off=lambda v,S,N:(lambda i:((v-S[i])*N[i]).sum(1))(cKDTree(S).query(v)[1]); s0=off((k0-t)@I,rv,body.normals(rv,f)); n1=body.normals(skin,F); v=np.asarray(p[1],float)
            for _ in range(2): i=T.query(v)[1]; s1=((v-skin[i])*n1[i]).sum(1); w=1-np.clip((s0-.002)/.014,0,1)**2*(3-2*np.clip((s0-.002)/.014,0,1)); mv=-np.clip(s1-s0,-.005,.005)[:,None]*n1[i]*w[:,None]; v=v+carry(cKDTree(v),mv,v,160,.009)
            print('chin cushion moves up to %.1f mm onto her cheek'%(1e3*np.linalg.norm(v-p[1],axis=1).max())); p=list(p); p[1]=v; p=tuple(p)
        out.append(p)
    return out
def posed(worn,rest,units,neck_old,neck_rest,hair=None,shade=.55):
    """the same head on the girl of a key picture. worn = she in her pose, rest = the same girl at rest (her headphones tell how the head turned: they are one hard piece); units = her look there (childface units; "lower-teeth" = metres the lower row stands deeper behind the lip, "pupil" = its share of the iris; lids that follow a gaze upwards come by themselves);
    neck_old, neck_rest = the old film head's own points in the picture's look and at rest (facerig make): how her neck bends goes over to the new one; hair = her posed locks as one more piece, only for the shade they throw"""
    import childface,ao; g=lambda L,n:[np.asarray(p[1],float) for p in L if p[0]==n]; st=lambda L:np.vstack([x for n in ('cushion','cap','hinge') for x in g(L,n)]); M,t=likeness(st(rest),st(worn)); print('headphones fit within %.3f mm'%(1e3*np.abs(st(rest)@M+t-st(worn)).max()))
    face=childface.load(); fr={n[-1]:g(worn,n)[0] for n in ('eyeframe_r','eyeframe_l')}; look=lambda q:(lambda f:f/np.linalg.norm(f))(-(q[2]-q[0])@M.T); up=np.mean([np.degrees(np.arcsin(look(q)[2])) for q in fr.values()]); e=float(np.clip((up-6)/20,0,1)); units=dict(units); deep,pup=units.pop('lower-teeth',0.),units.pop('pupil',childface.PUPIL); [units.__setitem__('eye-%s-opened-up'%k,units.get('eye-%s-opened-up'%k,0)+.8*e) for k in ('left','right') if e>0]; print('she looks %.0f degrees up'%up)
    new=toned(face,units); [p for p in new if p[0]=='teeth'][1][1][:,2]-=deep; old,oldr=g(worn,'skin_head')[0],g(rest,'skin_head')[0]; top=np.flatnonzero((oldr[:,2]>1.46)&(oldr[:,1]>-.04))[::20]; Mo,to=likeness(neck_rest[top],oldr[top]); T=cKDTree(neck_rest); mr=oldr-(neck_rest@Mo+to)
    stand=neck_old@Mo+to; k=np.flatnonzero(stand[:,2]<1.36)[::7]; at=stand[k]+carry(T,mr,neck_old[k],6,.004); D=old[k]-(at@M+t); To=cKDTree(at)
    # what is neck is told by her face at rest: in a laugh the jaw drops 3 cm, its corner came into the neck's height, bent along and lay in folds (27 Dec 2026)
    nr=np.asarray(new[0][1],float); w=childface.ss(1.315,1.265,np.asarray(toned(face,{})[0][1],float)[:,2]); bend=np.zeros_like(nr); i=w>0; bend[i]=carry(To,D,nr[i],80,.008)*w[i][:,None]; f=np.asarray(new[0][2]); e=np.r_[f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]; A=sp.coo_matrix((np.ones(2*len(e)),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),(len(nr),)*2).tocsr(); A.data[:]=1; A=sp.diags(1/np.maximum(np.asarray(A.sum(1)).ravel(),1))@A
    for _ in range(60): bend=bend+.6*(A@bend-bend)
    print('her neck bends by up to %.1f mm'%(1e3*np.linalg.norm(bend,axis=1).max()))
    for p in new:
        v=np.asarray(p[1],float)
        if p[0].startswith('eyeframe'):      # she looks where the old head looked
            q=fr[p[0][-1]]; ax=(q[1:4]-q[0])/np.linalg.norm(q[1:4]-q[0],axis=1)[:,None]; c=v[0]@M+t; r=np.linalg.norm(v[1]-v[0]); L=[np.linalg.norm(v[j]-v[0]) for j in (4,5)]; p[1]=np.vstack([c,c+ax*r,c+ax[0]*L[0]*pup/childface.PUPIL,c+ax[0]*L[1]])
        else: p[1]=v@M+t+(bend if p[0]=='skin_head' else 0)
        p[3]=np.asarray(p[3],float)
    new=[tuple(p) for p in new]; keep=gear([p for p in worn if not is_head(p[0])],rest,M,t,np.asarray(new[0][1],float),np.asarray(new[0][2])); R=M/np.cbrt(np.linalg.det(M)); out,_=ao.bake(keep+([hair] if hair is not None else [])+new,{'head':(R.T,np.array([0,-.05,1.40])@M+t)},k=shade); return [p for p in out if hair is None or p[0]!=hair[0]]
if __name__=='__main__' and sys.argv[1]=='child': pickle.dump(child(pickle.load(open(sys.argv[2],'rb'))),open(sys.argv[3],'wb'),protocol=4)
elif __name__=='__main__' and sys.argv[1]=='posed':
    L=lambda f:pickle.load(open(f,'rb')); fo=FR.Face.__new__(FR.Face); fo.__dict__=L(sys.argv[8]); sk=lambda e:np.asarray([p for p in fo.make(expr(e)) if p[0]=='skin_head'][0][1],float); pickle.dump(posed(L(sys.argv[2]),L(sys.argv[3]),json.load(open(sys.argv[5])),sk(sys.argv[6]),sk(sys.argv[7])),open(sys.argv[4],'wb'),protocol=4)
elif __name__=='__main__':
    fo=FR.Face.__new__(FR.Face); fo.__dict__=pickle.load(open(sys.argv[5] if len(sys.argv)>5 else '/tmp/face_rig_old.pkl','rb')); worn=pickle.load(open(sys.argv[1],'rb')); r=face(worn,fo.make(expr(sys.argv[3])),FR.load().make(expr(sys.argv[4]))); pickle.dump(r,open(sys.argv[2],'wb')); print(len(worn),'->',len(r),'pieces')
