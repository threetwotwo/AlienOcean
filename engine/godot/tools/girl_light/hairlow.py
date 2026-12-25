"""her hair for the game: one closed volume (the dark full hair raised to the lie of the hairs) and some two thousand broad locks, each the path of a real groomed hair"""
import pickle,time,numpy as np; from scipy.spatial import cKDTree; from lib import ss
NCARD,NCURL,NR=2300,420,7
def add(mesh,NB,IX,CU,BO,fr,g3,slim,T0):
    hp=pickle.load(open('/tmp/hairp.pkl','rb')); vol=[p for p in hp if p[0]=='hair'][0]; st=[p for p in hp if p[0].startswith('strands')][0]; R=int(st[0][7:])
    Q=np.asarray(st[1],np.float32).reshape(-1,R,2,3); q=Q.mean(2); C=np.asarray(st[3],np.float32).reshape(-1,R,2,3)[:,:,0]; ln=np.linalg.norm(np.diff(q,axis=1),axis=2).sum(1); keep=np.flatnonzero((ln>.055)&(np.linalg.norm(np.diff(q,axis=1),axis=2).min(1)>1e-7)); q,C,ln=q[keep],C[keep],ln[keep]; curl=q[:,:,2].max(1)>1.628
    VV,VN,VC,VT=slim(vol,7000); tv=cKDTree(np.asarray(vol[1])); import body as B; from place import tri,outward; hv=np.asarray(vol[1],float); hn=B.normals(hv,outward(hv,tri(vol[2]).astype(np.int32)))
    rng=np.random.default_rng(5); d,j=tv.query(q[:,::3].reshape(-1,3),workers=-1); lift=((q[:,::3].reshape(-1,3)-hv[j])*hn[j]).sum(1).reshape(len(q),-1); out=lift.mean(1)
    def pick(idx,n,w):      # far apart from each other in path, the outermost first
        idx=idx[out[idx]>np.quantile(out[idx],.35)]; idx=rng.permutation(idx)[:26000]; F=np.hstack([q[idx,2],q[idx,R//2]*1.4,q[idx,-2]*1.2]); D=np.full(len(idx),1e9); s=[int(np.argmax(out[idx]))]
        for _ in range(n-1): D=np.minimum(D,((F-F[s[-1]])**2).sum(1)); s.append(int(np.argmax(D)))
        return idx[s]
    a=pick(np.flatnonzero(~curl),NCARD,1); b=pick(np.flatnonzero(curl),NCURL,1); ch=np.r_[a,b]; iscurl=np.r_[np.zeros(len(a),bool),np.ones(len(b),bool)]
    t=np.linspace(0,1,NR); s=np.linspace(0,1,R); P=np.stack([np.stack([np.interp(t,s,q[k,:,c]) for c in range(3)],1) for k in ch]); CC=np.stack([np.stack([np.interp(t,s,C[k,:,c]) for c in range(3)],1) for k in ch])
    P[:,1:-1]=.25*P[:,:-2]+.5*P[:,1:-1]+.25*P[:,2:]; g=np.gradient(P,axis=1); g/=np.linalg.norm(g,axis=2)[...,None]+1e-9; _,j=tv.query(P.reshape(-1,3)); n=hn[j].reshape(P.shape); n-=(n*g).sum(2)[...,None]*g; n/=np.linalg.norm(n,axis=2)[...,None]+1e-9; n[:,1:-1]=.25*n[:,:-2]+.5*n[:,1:-1]+.25*n[:,2:]; n/=np.linalg.norm(n,axis=2)[...,None]+1e-9
    side=np.cross(g,n); hw=np.where(iscurl,.0022,.0036)*rng.uniform(.75,1.25,len(ch)); pr=np.interp(t,[0,.12,.55,.85,1],[.55,1,1,.62,.10]); w=(hw[:,None]*pr)[...,None]
    X=np.stack([P-side*w,P+n*w*.28,P+side*w],2).reshape(-1,3); NN=np.stack([n*.8-side*.6,n,n*.8+side*.6],2).reshape(-1,3); NN=np.nan_to_num(NN); NN/=np.linalg.norm(NN,axis=1)[:,None]+1e-9      # three points across: a lock is round
    TT=[]; 
    for r in range(NR-1):
        for c in (0,1): a0=r*3+c; TT+=[(a0,a0+1,a0+3),(a0+1,a0+4,a0+3)]
    TT=np.array(TT); T=(TT[None]+np.arange(len(ch))[:,None,None]*NR*3).reshape(-1,3); fn=np.cross(X[T[:,1]]-X[T[:,0]],X[T[:,2]]-X[T[:,0]]); 
    if (fn*NN[T[:,0]]).sum()<0: T=T[:,[0,2,1]]
    bad=(np.cross(X[T[:,1]]-X[T[:,0]],X[T[:,2]]-X[T[:,0]])*NN[T[:,0]]).sum(1)<0; T[bad]=T[bad][:,[0,2,1]]
    print('locks',len(ch),'lift of the hairs over the volume mm',np.percentile(out*1e3,[5,50,95]).round(1),'colour',CC.reshape(-1,3).mean(0).round(3),VC.mean(0).round(3),round(time.time()-T0))
    uv=np.tile(np.stack([np.tile([0,.5,1.],NR),np.repeat(t,3)],1),(len(ch),1)); rd=np.repeat(rng.uniform(0,1,(len(ch),2)),NR*3,0); GD=np.repeat(g.reshape(-1,3),3,0); col=np.repeat(CC.reshape(-1,3),3,0)
    # joints: three up the curl, eight round the bob; what lies inside the glass or near its roots stays with the head
    top=P[iscurl]; z0=1.600; path=[]; tipz=np.percentile(top[...,2],99); c_=[]
    for lo,hi in ((1.592,1.62),(1.62+.33*(tipz-1.62)-.008,1.62+.33*(tipz-1.62)+.008),(1.62+.66*(tipz-1.62)-.008,1.62+.66*(tipz-1.62)+.008)):
        m=(top[...,2]>lo)&(top[...,2]<hi); c_.append(top[m].mean(0))
    print('curl joints',np.round(c_,3),'tip',round(tipz,3))
    for i,b in enumerate(CU): fr[b]=np.array([g3(c_[i]),[1,0,0],[0,1,0],[0,0,1.]],float)
    ctr=np.array([0,-.02]); PZ=1.475
    for i,b in enumerate(BO):
        a=2*np.pi*i/8; d=np.array([np.sin(a),-np.cos(a),0]); c=np.r_[ctr+d[:2]*.135,PZ]; z=g3(d); y=np.array([0,1.,0]); fr[b]=np.array([g3(c),np.cross(y,z),y,z])
    def wt(p,cu):
        o=np.zeros((len(p),NB)); r=np.arange(len(p)); zc=[x[2] for x in c_]; k=np.interp(p[:,2],[zc[0]-.004,zc[0]+.012,zc[1],zc[1]+.012,zc[2],zc[2]+.012],[0,1,1.6,2,2.6,3]); k=np.where(cu,k,0)
        a=(np.arctan2(p[:,0]-ctr[0],-(p[:,1]-ctr[1]))%(2*np.pi))/(2*np.pi)*8; i=np.floor(a).astype(int)%8; f=ss(0,1,a-np.floor(a)); bw=np.where(cu,0,ss(PZ-.02,PZ-.17,p[:,2])); front=ss(-.10,-.05,p[:,1]); bw=bw*front
        for m in range(4): h=np.clip(1-np.abs(k-m),0,1)*(1-bw); o[:,IX['head'] if m==0 else IX[CU[m-1]]]+=h
        o[r,[IX[BO[x]] for x in i]]+=bw*(1-f); o[r,[IX[BO[(x+1)%8]] for x in i]]+=bw*f; return o
    sq=lambda c:np.sqrt(np.clip(c,0,1)); cu=np.repeat(iscurl,NR*3)
    mesh('girl_locks',X,NN,T,wt(X,cu),uv,rd,np.c_[sq(col),np.repeat(iscurl,NR*3)],np.c_[g3(GD),np.ones(len(GD))])
    # every third lock, twice as broad, for the middle distance is chosen in the shader-free way: a shorter list over the same points
    lk=np.repeat(np.arange(len(ch))%3==0,(NR-1)*4); T1=T[lk]; u=np.unique(T1); r=np.full(len(X),-1); r[u]=np.arange(len(u)); Pc=np.repeat(P.reshape(-1,3),3,0); X1=Pc+(X-Pc)*1.8; mesh('girl_locks_LOD1',X1[u],NN[u],r[T1],wt(X1[u],cu[u]),uv[u],rd[u],np.c_[sq(col[u]),cu[u]],np.c_[g3(GD[u]),np.ones(len(u))])
    # the volume takes colour and flow of the hairs that lie on it
    tq=cKDTree(q[:,::2].reshape(-1,3)); gq=np.gradient(q,axis=1)[:,::2].reshape(-1,3); cq=C[:,::2].reshape(-1,3); dd,j=tq.query(VV,k=6); fl=gq[j].mean(1); fl-=(fl*VN).sum(1)[:,None]*VN; fl/=np.linalg.norm(fl,axis=1)[:,None]+1e-9; vc=.35*VC+.65*cq[j].mean(1)*.72; cv=VV[:,2]>1.628
    mesh('girl_hair',VV,VN,VT,wt(VV,cv),np.c_[np.full(len(VV),.5),np.full(len(VV),.5)],np.zeros((len(VV),2)),np.c_[sq(vc),cv],np.c_[g3(fl),np.ones(len(VV))])
