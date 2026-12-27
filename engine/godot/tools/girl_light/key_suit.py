"""key_suit.py WORN_POSE.pkl LOW.pkl OUT.pkl LIGHT_DIR PACK.npz [POSE] : today's suit and hands on the film model of a key picture (27 Dec 2026; 40 s).
WORN_POSE = she in her pose, already with regear.py and newface.py on her; LOW = the light pieces of low.py before baggy.py; LIGHT_DIR = assets/girl/light (girl_bind.json); PACK.npz from ../girl_pack/pack_film.py; POSE = her pose in poses.py (WONDER).
The game's suit is the film's suit, padded by baggy.py in the rest pose. The film's cloth was made in its own pose, with its own folds, and has other points. So every point of the posed cloth is asked where it would lie at rest
(the game's weights, turned back), baggy.py says there how far the padding stands out and what the paint is, and the way out is turned into the pose again: her folds stay, the padding comes on top.
Her hands are the child's hand of hands.py, bent by the film's own finger joints."""
import sys,os,pickle,json,time,numpy as np; sys.path[:0]=['/home/user/gd','/home/user/gd/game']
from scipy.spatial import cKDTree; from fit import fit; import body as B,poses,baggy,sew,weights as WG; from girl import J; from weights import ss
T0=time.time(); say=lambda *a: print(*a,round(time.time()-T0,1),'s'); unit=lambda v:v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-12)
def frames(PZ):      # turn and place of every joint of the game's girl in the film's pose, from the base body's
    X=B.pose(J,PZ); at={}
    for b in WG.BONES:
        k=b if b in J else 'lowerarm_'+b[-1] if b.startswith('lowerarm') else 'neck_01' if b.startswith('neck') else 'head'
        at[b]=(np.asarray(X[k][0],float),np.asarray(X[k][1],float)-np.asarray(X[k][0],float)@np.asarray(J[k][0],float))
    return X,np.stack([at[b][0] for b in WG.BONES]),np.stack([at[b][1] for b in WG.BONES])
def polar(R): U,_,Vt=np.linalg.svd(R); d=np.sign(np.linalg.det(U@Vt)); U[:,:,2]*=d[:,None]; return U@Vt
class Back:
    """from the pose back to rest: rest points P with normals N and weights W; at(V,N) = (place at rest, turn into the pose)"""
    def __init__(s,P,N,W,R,t):
        s.W,s.R,s.t=W,R,t; A=np.einsum('nb,bij->nij',W,R); s.Q=np.einsum('nij,nj->ni',A,P)+W@t; s.N=unit(np.einsum('nij,nj->ni',A,N)); s.P=P; s.tr=cKDTree(s.Q)
    def at(s,V,N,k=24,r=.022):
        d,j=s.tr.query(V,k=k,workers=-1); w=np.exp(-(d/np.maximum(r,d[:,3:4]))**2)*ss(-.1,.5,(s.N[j]*N[:,None]).sum(2)); w+=1e-6*np.exp(-(d/r)**2)+1e-12; w/=w.sum(1)[:,None]; W=np.einsum('nk,nkb->nb',w,s.W[j].astype(np.float32)); A=np.einsum('nb,bij->nij',W,s.R); x=np.linalg.solve(A,(V-W@s.t)[...,None])[...,0]; return x,polar(A),W
def low_rest(f):
    L=baggy.tighten(baggy.hem_tape(baggy.new_pack(pickle.load(open(f,'rb'))))); WG.fasten([(q['name'],np.asarray(q['V'],float)) for q in L if q['name'].startswith(('collar','belt','pack','petal'))]); return L
def suit_weights(L):
    q=[q for q in L if q['name']=='suit'][0]; V=np.asarray(q['V'],float); W=WG.weights_of('suit',V,q['T']); m,k4,w4=q['eased']; X=np.zeros_like(W); np.add.at(X,(np.arange(len(V))[:,None],k4.astype(int)),w4); return V,unit(np.asarray(q['N'],float)),np.where((w4.sum(1)>0)[:,None],X,W)
def suit(worn,L,R,t):
    V0,N0,W0=suit_weights(L); bk=Back(V0,N0,W0,R,t); at=lambda *n: cKDTree(np.vstack([np.asarray(q['hi'][0] if 'hi' in q else q['V'],float) for q in L if q['name'].startswith(n)])); pack,strap=at('pack'),at('strap'); put=baggy.swell(pack,strap); out=[]; hold=None; rest={q['name']:q for q in L}; tape=[q for q in L if q['name']=='cord'][-1]
    for p in worn:
        p=list(p); n=p[0]; 
        if n=='suit':
            V,T,C=np.asarray(p[1],float),np.asarray(p[2]),np.asarray(p[3],float)[:,:3]; N=B.normals(V,T); N=N if outward(V,N) else -N; parts=np.array_split(np.arange(len(V)),60); r=[bk.at(V[i],N[i]) for i in parts]; x,A,W=[np.concatenate([q[k] for q in r]) for k in range(3)]; say('suit back at rest; off the slim game suit mm',np.percentile(cKDTree(V0).query(x[::20])[0]*1e3,[50,95]).round(1))
            nr=np.einsum('nji,nj->ni',A,N); g=baggy.group(W); Y,_,hd,ha=put('suit',x,nr,g,True); D=np.einsum('nij,nj->ni',A,(Y-x)*slim(x,Y,g,L)[:,None]); say('padding mm',np.percentile(np.linalg.norm(D,axis=1)*1e3,[50,95,100]).round(1))
            C=baggy.worn_off(x,g,C); q=np.maximum(C[:,0],1e-4); yel=(C[:,2]/q<.12)&(C[:,1]/q>.18)&(q>.3); crm=(C[:,2]/q>.45)&(C[:,2]/q<1.1)&(q>.3); k=(np.exp(-(hd/.0017)**2)*(ha>2.5e-3))[:,None]; C=np.where(yel[:,None],C*(1-k)+k*np.array([.80,.235,.004]),np.where(crm[:,None],C*(1-.25*k),C))
            T=np.vstack([T[:,[0,1,2]],T[:,[0,2,3]]]) if T.shape[1]==4 else T; V,D=pit(V,D,T,x,g); D=even(V,D,T,120,.35); V=V+D
            p[1],p[2],p[3]=V,sew.trim(x,T,[np.asarray(r[1],float) for r in RINGS]),C; hold=(cKDTree(V-D),V,D,A)
        elif n in ('jacket','hem','cord','belt'):      # the same points as at rest: baggy.py's way out, turned as the cloth round the point is turned
            P0=np.asarray(REST[n],float); V=np.asarray(p[1],float); assert len(P0)==len(V),n
            q=[q for q in L if q['name']==n][0]; y=np.asarray(q['hi'][0],float); c=np.asarray(q['hi'][2],float); g=np.tile([1.,0,0,0,0],(len(V),1)); A=turn(P0,V)
            if n!='belt':
                nr=np.asarray(q['hi'][1],float); y,_,hd,ha=put(n,y,unit(nr),g,True)
                if n=='jacket': c=baggy.under_belt(P0,c); r=np.maximum(c[:,0],1e-4); yel=(c[:,2]/r<.12)&(c[:,1]/r>.18)&(r>.3); k=(np.exp(-(hd/.0017)**2)*(ha>2.5e-3))[:,None]; c=np.where(yel[:,None],c*(1-k)+k*np.array([.80,.235,.004]),c)
            D=np.einsum('nij,nj->ni',A,y-P0); D=even(V,D,p[2],30,.90) if n=='jacket' else D; p[1]=V+D; p[3]=c; print('%-7s moves mm'%n,np.percentile(np.linalg.norm(D,axis=1)*1e3,[50,95,100]).round(1))
            if n in ('jacket','hem'): SK.append((P0,V,A,D))
        elif n=='strap':
            V=np.asarray(p[1],float); N=B.normals(V,np.asarray(p[2])); N=N if outward(V,N) else -N; x,A,W=bk.at(V,N); y,_,_,_=put('strap',x,np.einsum('nji,nj->ni',A,N),baggy.group(W),True); p[1]=V+np.einsum('nij,nj->ni',A,y-x)
        elif n in ('patch','pocket','pocketbtn'):
            V=np.asarray(p[1],float); j=hold[0].query(V)[1]; N=hold[2][j]; p[1]=V+N.mean(0) if n!='patch' else V+N
        out.append(p)
    tuck(out); say('trousers under the hem')
    # the tape over the seam of jacket and hem
    P0,V,A,D=[np.concatenate([s[k] for s in SK]) for k in range(4)]; v=np.asarray(tape['hi'][0],float); d,j=cKDTree(P0).query(v,k=60,workers=-1); w=np.exp(-(d/(d[:,-1:]*.6))**2); w/=w.sum(1)[:,None]; y,_,_,_=put('cord',v,np.asarray(tape['hi'][1],float),np.tile([1.,0,0,0,0],(len(v),1)),True); a=A[j]; q=((V[j]+np.einsum('nkij,nkj->nki',a,y[:,None]-P0[j]))*w[...,None]).sum(1); m,k=len(v),480
    i,j=np.meshgrid(np.arange(k),np.arange(12),indexing='ij'); T=np.stack([i*12+j,(i+1)%k*12+j,(i+1)%k*12+(j+1)%12,i*12+(j+1)%12],-1).reshape(-1,4); T=np.vstack([T[:,[0,1,2]],T[:,[0,2,3]]]); out.append(['cord',q,T,np.asarray(tape['hi'][2],float),np.zeros(m),'suit']); return out
SK=[]; REST={}; RINGS=[]
def even(V,D,T,n=30,deep=.72):      # the film's cloth has its folds already: the padding gives it volume, not a second set of fine folds. Its way out is evened over about a finger's width, and where two pads would lie into each other in one groove the groove is opened
    T=np.asarray(T); f,iv=sew.weld(V,T); t=iv[T]; t=np.vstack([t[:,[0,1,2]],t[:,[0,2,3]]]) if t.shape[1]==4 else t; t=t[(t[:,0]!=t[:,1])&(t[:,1]!=t[:,2])&(t[:,0]!=t[:,2])]; _,L=sew.lap(t,len(f)); E=D[f].copy()
    for _ in range(n): E=.4*E+.6*(L@E)
    X=V[f]+E; N=sew.vn(X,t); S=N.copy()
    for _ in range(25): S=.3*S+.7*(L@S)
    w=((unit(S)*N).sum(1)<deep).astype(float)
    for _ in range(12): w=np.maximum(w,.92*(L@w))
    w=np.minimum(w*1.4,1)[:,None]; Y=X.copy()
    for _ in range(25): Y=Y*(1-.5*w)+.5*w*(L@Y)
    print('evened: edge %.1f mm, %d of %d points in grooves, opened by up to %.1f mm'%(1e3*np.median(np.linalg.norm(V[f][t[:,0]]-V[f][t[:,1]],axis=1)),(w>.3).sum(),len(f),1e3*np.linalg.norm(Y-X,axis=1).max())); return Y[iv]-V
def pit(V,D,T,x,g):      # where the film's cloth is folded on itself (armpit, inner side of the elbow) two sheets lie on each other and the padding of the one is not that of the other: there the way out is shared with the cloth round it, and the crumbs of the fold are ironed
    a=g[:,1]+g[:,2]; m=(x[:,2]>.98)&(x[:,2]<1.14)&(np.abs(x[:,0])>.10)&(np.abs(x[:,0])<.24)&(a>.05)&(a<.95); f,iv=sew.weld(V,T); t=iv[T]; t=t[(t[:,0]!=t[:,1])&(t[:,1]!=t[:,2])&(t[:,0]!=t[:,2])]; _,L=sew.lap(t,len(f)); N=sew.vn(V[f],t); S=N.copy()
    for _ in range(40): S=.3*S+.7*(L@S)
    w=np.maximum(m[f],((unit(S)*N).sum(1)<.55)&(a[f]>.05)).astype(float)
    for _ in range(30): w=np.maximum(w,.96*(L@w))
    w=np.minimum(w*1.3,1)[:,None]; X,E=V[f].copy(),D[f].copy()
    for _ in range(120): E=E*(1-.8*w)+.8*w*(L@E)
    for _ in range(30): X=X*(1-.5*w)+.5*w*(L@X)
    print('folds: %d points shared, cloth ironed by up to %.1f mm'%((w>.3).sum(),1e3*np.linalg.norm(X-V[f],axis=1).max())); return X[iv],E[iv]
def tuck(out,gap=.0025):      # the trousers' padding stays inside the jacket's knitted hem
    h=[p for p in out if p[0]=='hem'][0]; s=[p for p in out if p[0]=='suit'][0]; H=np.asarray(h[1],float); N=B.normals(H,np.asarray(h[2])); N=N if outward(H,N) else -N; V=np.asarray(s[1],float); d,j=cKDTree(H).query(V,distance_upper_bound=.035,workers=-1); k=np.flatnonzero(np.isfinite(d)); n=unit(N[j[k]]); o=((V[k]-H[j[k]])*n).sum(1); side=np.sqrt(np.maximum(d[k]**2-o**2,0)); mv=np.minimum(np.maximum(o+gap,0),.016)*ss(.030,.004,side); mv[o>.03]=0; D=np.zeros_like(V); D[k]=-n*mv[:,None]; T=np.asarray(s[2]); _,L=sew.lap(T,len(V))
    D0=D.copy(); big=lambda A,B_:np.where((np.linalg.norm(A,axis=1)>np.linalg.norm(B_,axis=1))[:,None],A,B_)
    for r in range(3):      # what goes in takes the cloth below the hem along
        for _ in range(60): D=.4*D+.6*(L@D)
        D=big(D,D0*(.9 if r<2 else 0))
    s[1]=V+D; print('trousers go in under the hem: %d points, up to %.1f mm'%((np.linalg.norm(D,axis=1)>5e-4).sum(),1e3*np.linalg.norm(D,axis=1).max()))
def slim(x,y,g,L):      # a bent sleeve is thicker already than the game's straight one: the padding fills it up to the game's thickness and no further (Gary, 27 Dec: "Maybe arms are bit too fat")
    k=np.ones(len(x)); q=[q for q in L if q['name']=='suit'][0]; P=np.asarray(q['V'],float); Y,_,_,_=baggy.swell(cKDTree(P[:1]+9),cKDTree(P[:1]+9))('suit',P,unit(np.asarray(q['N'],float)),baggy.group(suit_weights(L)[2]),False); z=np.arange(.03,.375,.01); G0=baggy.group(suit_weights(L)[2])
    for i,a in ((1,'arm_l'),(2,'arm_r')):
        a=baggy.A[a]
        def rad(Q): t,o,l=baggy.along(Q,a); u,v=unit(a[1]-a[0]),unit(a[2]-a[1]); return t,np.linalg.norm(Q-np.where((t<l)[:,None],a[0]+np.outer(t,u),a[1]+np.outer(t-l,v)),axis=1)
        def med(Q): t,r=rad(Q); return np.array([np.median(r[np.abs(t-c)<.016]) for c in z])
        m=g[:,i]>.6; game=med(Y[G0[:,i]>.6]); was,new=med(x[m]),med(y[m]); f=np.clip((game-was)/np.maximum(new-was,1e-3),0,1); f=np.convolve(np.r_[f[:2],f,f[-2:]],np.ones(5)/5,'valid'); print('sleeve mm: game',(game[::4]*1e3).round(),'film',(was[::4]*1e3).round(),'padding kept',f[::4].round(2)); k*=1-g[:,i]*(1-np.interp(rad(x)[0],z,f))
    return k
def hands(worn,light,X):
    """the child's hand of hands.py on the film's finger joints, its folds as real relief; the nails shine (p[4] = 1.26)"""
    import hands as H; HERE=os.path.dirname(os.path.abspath(__file__)); bind=json.load(open(light+'/girl_bind.json')); b=bind['bones']; z=np.load(HERE+'/hand_source.npz'); P0=z['P'].astype(float); A,G,S=H.controls(P0,b,z['J'].astype(float),H.normals(P0,z['T'])); P,T=H.sleeve(P0,z['T'].astype(np.int64)); Q=H.soften(H.plate(A,G)(P),T,H.SOFT); o,R,_=H.her_joints(b); fa=R@H.u(o-np.array(b['lowerarm_l']['o'])); W=H.weights(P,T,S,Q,fa)
    for _ in range(2):      # four times finer twice: a fold of the palm is 1 mm wide
        e=np.sort(np.vstack([T[:,[0,1]],T[:,[1,2]],T[:,[2,0]]]),1); u,inv=np.unique(e,axis=0,return_inverse=True); inv=inv.reshape(3,-1)+len(Q); mid=lambda F:np.vstack([F,(F[u[:,0]]+F[u[:,1]])/2]); N=H.normals(Q,T); q=mid(Q); d=Q[u[:,1]]-Q[u[:,0]]; q[len(Q):]+=(N[u[:,0]]*(d*N[u[:,0]]).sum(1)[:,None]-N[u[:,1]]*(d*N[u[:,1]]).sum(1)[:,None])/8; a,b_,c=T.T; x,y,w=inv; T=np.vstack([np.c_[a,x,w],np.c_[x,b_,y],np.c_[w,y,c],np.c_[x,y,w]]); P,W,Q=mid(P),mid(W),q      # the new points lie on the curve between the two, not on the straight line
    _,Lp=sew.lap(T,len(Q))
    for _ in range(12): Q=Q+.5*(Lp@Q-Q); Q=Q-.52*(Lp@Q-Q)      # even: the net of the first, coarse points showed as steps in the light
    base,palm=[np.array(q) for q in bind['hand_skin']]; h,C,nail=H.skin(P,S,base,palm*np.array([1.05,1.12,1.13])); Q=Q+H.normals(Q,T)*h[:,None]; out=[]; wr0=lambda s:np.asarray(J['hand_'+s][0],float); un=WG.un
    old=[p for p in worn if p[0]=='skin_hands'][0]; ov=np.asarray(old[1],float); oc=np.asarray(old[3],float); near=np.min([np.linalg.norm(ov-X['hand_'+s][1],axis=1) for s in 'lr'],0); tone=np.median(oc[near<.2],0)/np.median(C,0); C=C*tone; print('hand paint to the tone of the hands before',tone.round(2)); V2,T2,C2,F2=[],[],[],[]; n=0; cuff={}; rest={p[0]:np.asarray(p[1],float) for p in RINGS}
    for s in 'lr':
        m=np.array([1. if s=='l' else -1.,1,1]); V=un(((Q/1000)@R+o)*m); D={}; wp=np.asarray(X['hand_'+s][1],float); Y=np.zeros_like(V)
        for k,bn in enumerate(H.BN):
            j='lowerarm_'+s if bn.startswith('lowerarm') else bn+'_'+s; r=np.asarray(X[j][0],float); f=not bn.startswith('lowerarm'); a0=wr0(s)+(WG.HK*(np.asarray(J[j][0],float)-wr0(s)) if f else 0); a1=wp+(WG.HK*(np.asarray(X[j][1],float)-wp) if f else 0); Y+=W[:,k:k+1]*((V-a0)@r.T+a1)
        k='wristring_'+s; r1=np.asarray([p for p in worn if p[0]==k][0][1],float); M=fit(rest[k],r1); (cv,_,cc,ct)=sew.cuffs(rest[k],V,np.array([.60,.186,.015]))[1]; cuff['cuff_'+s]=(M[0],M[1],cv,ct,cc); print('cuff',s,'ring fits within mm',round(1e3*float(np.linalg.norm(rest[k]@M[0].T+M[1]-r1,axis=1).max()),2))      # the closed knitted cuffs of sew.py, which lie on this wrist
        V2.append(Y); T2.append((T if s=='r' else T[:,::-1])+n); C2.append(C); F2.append(np.where(nail>.5,1.26,1.)); n+=len(Y)
    F=np.asarray(old[2]); keep=(near>.24)[F].all(1); u=np.unique(F[keep]); print('hands',n,'points; of the old skin stays',len(u)); re=np.full(len(ov),-1); re[u]=np.arange(len(u)); V=np.vstack(V2+[ov[u]]); T=np.vstack(T2+[re[F[keep]]+n]); N=B.normals(np.vstack(V2),np.vstack(T2)); T=T if ((np.vstack(V2)[:n//2]-V2[0].mean(0))*N[:n//2]).sum()>0 else np.vstack([t[:,::-1] for t in T2]+[re[F[keep]]+n])
    for p in worn:
        if p[0]=='skin_hands': p=['skin_hands',V,T,np.vstack(C2+[oc[u]]),np.concatenate(F2+[np.asarray(old[4])[u]]),'skin']
        if p[0] in cuff: R_,t_,cv,ct,cc=cuff[p[0]]; p=[p[0],cv@R_.T+t_,ct,cc,np.zeros(len(cv)),'suit']
        out.append(p)
    return out
def outward(V,N): c=V.mean(0); return ((V-c)*N).sum(1).mean()>0
def turn(P,Q,k=48):      # the turn of the cloth round every point, from its neighbours (regear.py local)
    tr=cKDTree(P[::3]); d,i=tr.query(P,k=k,workers=-1); w=np.exp(-(d/(d[:,-1:]*.6+1e-9))**2); w/=w.sum(1,keepdims=True); p,q=P[::3][i],Q[::3][i]; cp,cq=(p*w[...,None]).sum(1),(q*w[...,None]).sum(1); S=np.einsum('nk,nki,nkj->nij',w,p-cp[:,None],q-cq[:,None]); U,_,Vt=np.linalg.svd(S); d=np.sign(np.linalg.det(np.einsum('nij,njk->nik',U,Vt))); Vt[:,2]*=d[:,None]; return np.einsum('nji,nkj->nik',Vt,U)
def pack(worn,rest,f):
    """today's backpack (../girl_pack/pack_film.py) where the old one hung; what comes out of the jets begins at the new ones"""
    of=lambda L,n:[np.asarray(p[1],float) for p in L if p[0]==n]; M=fit(rest['pack'],of(worn,'pack')[0]); print('old pack to its place within mm',M[2]); z=np.load(f); at=lambda V:V@M[0].T+M[1]; lips=z['titanium_V']; lips=[at(lips[(lips[:,2]<.735)&(np.sign(lips[:,0])==s)]).mean(0) for s in (1,-1)]; was=of(worn,'thrlip'); go=[]
    for w in was: c=w.mean(0); go.append((c,min(lips,key=lambda l:np.linalg.norm(l-c))-c))
    print('jets move mm',[np.round(g[1]*1e3) for g in go]); out=[]
    for p in worn:
        if p[0].startswith(('pack','petal','light','thr')) and p[0]!='throat': continue
        if p[0] in ('foam','bubbles'): p=list(p); V=np.asarray(p[1],float); p[1]=V+min(go,key=lambda g:np.linalg.norm(V-g[0],axis=1).min())[1]
        out.append(p)
    KIND=dict(pearl='shell',petal='shell',titanium='shell',status='light',lung='matte',slate='matte',graphite='matte',teal='suit',teal_deep='matte',web='suit',pad='suit',ochre='suit')
    for m,k in KIND.items(): V=z[m+'_V']; out.append(['pack_'+m,at(V),z[m+'_T'],z[m+'_C'],np.zeros(len(V)),k])
    return out
if __name__=='__main__':
    worn=[list(p) for p in pickle.load(open(sys.argv[1],'rb'))]; PZ=getattr(poses,sys.argv[6] if len(sys.argv)>6 else 'WONDER'); X,R,t=frames(PZ); L=low_rest(sys.argv[2])
    for q in pickle.load(open(sys.argv[2],'rb')):      # as they lay before baggy.py: the belt is drawn in there
        if q['name'] in ('jacket','hem','cord','belt','pack'): REST[q['name']]=np.asarray(q['hi'][0],float)
        if q['name'].startswith('wristring'): RINGS.append((q['name'],q['hi'][0]))
    say('read'); out=suit(worn,L,R,t); say('suit done'); out=hands(out,sys.argv[4],X); say('hands done'); out=pack(out,REST,sys.argv[5]); say('pack done'); pickle.dump(out,open(sys.argv[3],'wb'),protocol=4); say(len(worn),'->',len(out))
