"""step 1b: the baggy suit (26 Dec 2026, Gary: "keep the suit baggy ... a comfortable insulation material"). The light pieces of low.py stand 1 to 2 cm further out: trouser legs and sleeves are wide and gathered at boot and cuff, the jacket
blouses over belt and band, and every width of cloth between two stitched lines is a filled pad with small gathers along its stitches. Belt, straps, pack, collar, boots, cuffs and hands stay where they are, so the cloth swells round them.
  baggy.py [IN.pkl OUT.pkl]      every piece keeps its points of before in q['V0'] (rig.py takes the joints from there) and gets q['loose'], 0 to 1: how much of the cloth's own movement it may take (look/girl_light.gdshader)"""
import sys,os,pickle,time,numpy as np; sys.path[:0]=['/home/user/gd','/home/user/gd/game']
from scipy.spatial import cKDTree; import weights as WG; from weights import ss,un,fr,BONES
mm=1e-3; pt=lambda b:un(np.asarray(fr[b][0],float)); K=float(os.environ.get('BAG','1')); PUFF=float(os.environ.get('PUFF','1'))
A={}      # the limbs' own lines
for s in 'lr': A['arm_'+s]=[pt('upperarm_'+s),pt('lowerarm_'+s),pt('hand_'+s)]; A['leg_'+s]=[pt('thigh_'+s),pt('calf_'+s),pt('foot_'+s)]
def along(P,L):      # (metres down the limb, way out from its line); the line bends softly at elbow and knee
    a,b,c=L; l1,l2=np.linalg.norm(b-a),np.linalg.norm(c-b); u,v=(b-a)/l1,(c-b)/l2; t1=(P-a)@u; t2=(P-b)@v; w=ss(-.05,.05,(P-b)@((u+v)/np.linalg.norm(u+v)))[:,None]; o1=P-a-t1[:,None]*u; o2=P-b-t2[:,None]*v; o=o1*(1-w)+o2*w; w=w[:,0]; return t1*(1-w)+(l1+t2)*w,o/np.maximum(np.linalg.norm(o,axis=1),1e-6)[:,None],l1
def curve(x,ks): k=np.array(ks,float); from_=np.interp(x,k[:,0],k[:,1]); return from_
def pads(x,lines):      # 0 on a stitched line, 1 in the middle of the pad between two
    e=np.array(lines); i=np.clip(np.searchsorted(e,x)-1,0,len(e)-2); f=np.clip((x-e[i])/(e[i+1]-e[i]),0,1); return np.where((x<e[0])|(x>e[-1]),0,(1-np.abs(2*f-1)**2.4)),np.abs(x[:,None]-e).min(1)
# how far out, mm, by the way down the limb (sleeve: from the shoulder joint; leg and trunk: by height)
ARM=[(-.05,0),(0,1),(.06,3),(.13,5),(.20,6),(.30,6.5),(.345,8),(.375,7),(.388,2),(.392,0)]      # Gary, 27 Dec 2026, on 19 to 21 mm: "Maybe arms are bit too fat"
LEG=[(.200,0),(.218,7),(.25,12),(.31,11),(.39,7),(.47,8),(.55,11),(.62,9),(.665,5),(.70,2),(.75,1),(.80,0)]
TRUNK=[(.90,0),(.928,2),(.955,15),(1.00,19),(1.05,17),(1.10,11),(1.15,5),(1.19,1),(1.21,0)]
JACKET=[(.68,8),(.728,10),(.75,17),(.785,23),(.83,21),(.875,16),(.90,4),(.92,2)]
ARM_L=[.044,.100,.156,.212,.268,.324,.380]; LEG_L=[.205,.38,.535,.672]; TRUNK_L=[.93,1.03,1.15]; JACKET_L=[.735,.815,.905]
AMP=dict(arm=4.8,leg=6.5,trunk=8.,jacket=8.)
def flank(o): return 1-.62*ss(.50,.90,np.abs(o[:,0]))      # where her arms hang the padding lies flat: puffed out there it held them away from her, and she looked fat in the arms (27 Dec)
def fields(name,P,g):      # out (n,3) metres, pads 0..1, distance to a stitched line; g = share of (trunk, arm l, arm r, leg l, leg r)
    D=np.zeros_like(P); q=np.zeros(len(P)); d=np.full(len(P),1.); am=np.zeros(len(P))
    if name in ('jacket','hem','cord'):
        o=np.c_[P[:,0]/.17**2,(P[:,1]+.01)/.14**2,0*P[:,2]]; o/=np.maximum(np.linalg.norm(o,axis=1),1e-9)[:,None]; am=curve(P[:,2],JACKET)*mm*K
        if name!='hem': q,d=pads(P[:,2],JACKET_L)
        f=flank(o); am=am*f; return o*(am+q*f*AMP['jacket']*mm*PUFF)[:,None],q,d,am
    x,y,z=P.T; o=np.c_[x/.16**2,(y+.01)/.13**2,.6*ss(1.08,1.2,z)/.15]; o/=np.maximum(np.linalg.norm(o,axis=1),1e-9)[:,None]; a=curve(z,TRUNK)*mm*K; pq,pd=pads(z,TRUNK_L); w=g[:,0]; f=np.where(z<1.13,flank(o),1); a=a*f; D+=o*((a+pq*f*AMP['trunk']*mm*PUFF)*w)[:,None]; q+=pq*w; am+=a*w; d=np.where(w>.5,pd,d)
    for i,k in enumerate(('arm_l','arm_r','leg_l','leg_r')):
        w=g[:,i+1]
        if not (w>1e-3).any(): continue
        t,o,l=along(P,A[k])
        if k[0]=='a': a=curve(t,ARM); pq,pd=pads(t,ARM_L); am_=AMP['arm']; inn=np.maximum(-o[:,0]*np.sign(A[k][0][0]),0)*ss(.30,.20,t); a=a*(1-.5*inn); pq=pq*(1-.35*inn)      # flatter where it lies on her side
        else:
            a=curve(z,LEG); pq,pd=pads(z,LEG_L); am_=AMP['leg']; s=np.sign(A[k][0][0]); inn=np.maximum(-o[:,0]*s,0); low=ss(.50,.38,z); a=a*(1-(.55+.35*low)*inn); pq=pq*(1-(.5+.4*low)*inn)
        D+=o*((a*mm*K+pq*am_*mm*PUFF)*w)[:,None]; q+=pq*w; am+=a*mm*K*w; d=np.where(w>.5,pd,d)
    return D,q,d,am
def group(W): B=BONES; f=lambda *n:[i for i,b in enumerate(B) if b.startswith(n)]; r=lambda n,s:[i for i in f(*n) if B[i].endswith('_'+s)]; a=('upperarm','lowerarm','hand'); l=('thigh','calf','foot','ball'); g=np.stack([W[:,r(a,'l')].sum(1),W[:,r(a,'r')].sum(1),W[:,r(l,'l')].sum(1),W[:,r(l,'r')].sum(1)],1); return np.c_[np.clip(1-g.sum(1),0,1),g]
def worn_off(P,g,C):      # the narrow sleeve's and trouser's folds were painted dark where they met cuff and boot; the cloth stands open there now
    k=np.zeros(len(P))
    for i,q in enumerate(('arm_l','arm_r')): m=g[:,i+1]>.5; t=along(P[m],A[q])[0]; k[m]=ss(.29,.33,t)
    m=g[:,3:].max(1)>.5; k[m]=ss(.27,.235,P[m,2]); r=np.maximum(C[:,0],1e-4); y=(C[:,2]/r<.12)&(C[:,1]/r>.22)&(r>.02); b=np.maximum(r,.80)*np.exp(.10*np.log(np.minimum(r/.80,1))); k=(k*y)[:,None]; return C*(1-k)+k*np.array([1.,.357/.859,.006/.859])*np.minimum(b,.86)[:,None]
def under_belt(P,C):      # the jacket's upper edge was painted dark green where the belt lay on it; it swells out there now
    r=np.maximum(C[:,0],1e-4); k=(ss(.80,.86,P[:,2])*((C[:,2]/r<.12)&(C[:,1]/r>.22)&(r>.02)))[:,None]; b=np.minimum(np.maximum(r,.80)*np.exp(.10*np.log(np.minimum(r/.80,1))),.86); return C*(1-k)+k*np.array([1.,.357/.859,.006/.859])*b[:,None]
def under_strap(P,C,S):      # the front panel's blue edge and its shade were painted wide and black where the straps lie on it; the cloth moves under them now: outward of a strap's middle it is plain yellow, inward the panel's own cream
    F=S[S[:,1]<-.02]; z=np.round((F[:,2]-.86)/.004).astype(int); ax=np.abs(F[:,0]); n=z.max()+1; lo=np.full(n,9.); hi=np.full(n,-9.); np.minimum.at(lo,z,ax); np.maximum.at(hi,z,ax); ok=hi>0; zz=.86+.004*np.arange(n); lo,hi=np.interp(P[:,2],zz[ok],lo[ok]),np.interp(P[:,2],zz[ok],hi[ok])
    x=np.abs(P[:,0]); on=(P[:,1]<-.02)&(P[:,2]>.94)&(P[:,2]<1.17)&(x<hi+.020)&(x>lo-.035); mid=lo+.45*(hi-lo); r=np.maximum(C[:,0],1e-4); ink=((C[:,2]/r>.9)|(C.max(1)<.14)|((C[:,2]/r>.13)&(C[:,2]/r<.45)&(x>mid))); k=(on&ink&(x>mid)).astype(float)
    C=C*(1-k[:,None])+k[:,None]*np.array([.86,.357,.006]); r=np.maximum(C[:,0],1e-4); g=on&(x<=mid)&(C[:,2]/r>.45)&(C[:,2]/r<=.9)&(r<.86); C=C.copy(); C[g]*=((.86*(r/.86)**.15)/r)[g][:,None]; print('under the straps: ink',int(k.sum()),'shade',int(g.sum())); return C
MOVES=('suit','jacket','hem','cord','strap','patch','pocket','pocketbtn')
def swell(pack,strap):      # clouds of the pack's and the straps' points
    def press(P):      # pack and straps press the pads flat
        return ss(.012,.060,pack.query(P,workers=-1)[0]),.15+.85*ss(.016,.048,strap.query(P,workers=-1)[0])
    def put(n,P,N,g,fine):
        kp,ks=press(P); ks=ks if n!='strap' else np.full(len(P),.55); 
        def f(X):
            D,qd,d,am=fields(n,X,g); D=D*(kp*ks)[:,None]
            if fine:      # small gathers that start at every stitched line
                t=np.arctan2(X[:,1]+.02,np.abs(X[:,0])-(.13 if (g[:,3:].sum(1)>.5).any() else 0)); s=X@np.array([1.,.8,0]); w=np.exp(-d/.010)*ss(0,.006,d); h=np.sin(s/.0105*2*np.pi+3*np.sin(s*61)+7*np.round(X[:,2]*9))+.6*np.sin(s/.0173*2*np.pi+4*np.sin(s*37+1.)); D=D+N*(h*w*.0009*(am>3e-3)*kp*ks*(n in ('suit','jacket')))[:,None]
            return X+D,d,am*kp*ks
        Y,d,am=f(P); e=.0012 if fine else .004; a=np.cross(N,np.where(np.abs(N[:,:1])<.8,[[1.,0,0]],[[0,1.,0]])); a/=np.maximum(np.linalg.norm(a,axis=1),1e-9)[:,None]; b=np.cross(N,a); M=np.cross(f(P+a*e)[0]-f(P-a*e)[0],f(P+b*e)[0]-f(P-b*e)[0]); l=np.linalg.norm(M,axis=1); M/=np.maximum(l,1e-12)[:,None]; o=Y-P; o/=np.maximum(np.linalg.norm(o,axis=1),1e-9)[:,None]; M=np.where((l<1e-9)[:,None],o,M); return Y,M,d,am
    return put
def shares(n,V,T,eased=None):      # of trunk, sleeves and legs in every point
    if n in ('jacket','hem','cord'): return np.tile([1.,0,0,0,0],(len(V),1))
    W=WG.weights_of(n,V,T)
    if eased is not None: m,k4,w4=eased; X=np.zeros_like(W); np.add.at(X,(np.arange(len(V))[:,None],k4.astype(int)),w4); W=np.where((w4.sum(1)>0)[:,None],X,W)
    return group(W)
def for_low(ps,n,V,N,T,eased=None):      # low.py picks the light piece's points on the swollen cloth, so its triangles stand where the pads bend: picked on the slim suit, single flat triangles caught the light on the chest
    at=lambda s: cKDTree(np.vstack([np.asarray(p[1],float).reshape(-1,3) for p in ps if p[0].startswith(s)])); Y,M,_,_=swell(at('pack'),at('strap'))(n,V,N/np.maximum(np.linalg.norm(N,axis=1),1e-9)[:,None],shares(n,V,T,eased),False); return Y,M
def iron(V0,Y,M,T,free,lim=.0015):
    """the light piece's triangles laid even: its points are picked from cloth full of small wrinkles, so single triangles stood askew by 1 mm and the sun lit or shaded them one by one, hard at their edges. Every point goes up to 1.5 mm in or out
    (free = 0 at collar, cuffs and boots: stays), the wrinkles stay in the relief. The normals are the even triangles' own, welded over the paint's seams: the game's shadow rests on them"""
    import sew; f,iv=sew.weld(V0,T); t=iv[T]; t=t[(t[:,0]!=t[:,1])&(t[:,1]!=t[:,2])&(t[:,0]!=t[:,2])]; X=Y[f].copy(); A,L=sew.lap(t,len(X)); e=np.sort(np.vstack([t[:,[0,1]],t[:,[1,2]],t[:,[2,0]]]),1); u,k=np.unique(e,axis=0,return_counts=True); w=free[f].copy(); w[u[k==1].ravel()]=0; Z=X.copy()
    for _ in range(10):
        for s in (.5,-.45): N=sew.vn(Z,t); Z=Z+N*(((L@Z-Z)*N).sum(1)*s*w)[:,None]
        D=Z-X; Z=X+D*np.minimum(1,lim/np.maximum(np.linalg.norm(D,axis=1),1e-12))[:,None]
    N=sew.vn(Z,t)[iv]; l=np.linalg.norm(N,axis=1); return Z[iv],np.where((l>.5)[:,None],N/np.maximum(l,1e-9)[:,None],M)
def even_edge(P,C,r=.0095):      # the shoulder patches were painted on wrinkled cloth, their edge wandered by 2 mm to and fro and looked torn once the pads stood out: both edges of the blue line run smooth now
    m=np.flatnonzero((P[:,2]>1.0)&(np.abs(P[:,0])>.09)); Q,c=P[m],C[m]; x=np.maximum(c[:,0],1e-4); ink=c[:,2]>1.15*c[:,0]; crm=~ink&(c[:,2]/x>.40)&(x>.25); near=np.flatnonzero(cKDTree(Q[ink]).query(Q,distance_upper_bound=.012,workers=-1)[0]<.012); few=np.arange(0,len(Q),4); d,j=cKDTree(Q[few]).query(Q[near],k=320,distance_upper_bound=r*1.5,workers=-1); ok=j<len(few); j=few[np.where(ok,j,0)]; w=np.exp(-(d/r)**2*1.5)*ok; w/=w.sum(1)[:,None]
    a=ss(.44,.56,((ink|crm)[j]*w).sum(1)); b=ss(.44,.56,(crm[j]*w).sum(1)); old=np.where(crm,2,np.where(ink,1,0)); pure=[]
    for k in range(3): g=np.flatnonzero(old==k); o=np.flatnonzero(old!=k); far=cKDTree(Q[o]).query(Q[g],distance_upper_bound=.004,workers=-1)[0]>(.0008 if k==1 else .003); g=g[far]; pure.append(c[g[cKDTree(Q[g]).query(Q[near],k=6,workers=-1)[1]]].mean(1))      # each cloth's own colour, from where no other is near
    a,b=a[:,None],np.minimum(a,b)[:,None]; new=pure[2]*b+pure[1]*(a-b)+pure[0]*(1-a); t=ss(.011,.007,cKDTree(Q[ink]).query(Q[near],workers=-1)[0])[:,None]; out=c.copy(); out[near]=c[near]*(1-t)+new*t; C=C.copy(); C[m]=out; return C
PACK=os.environ.get('PACK','/tmp/pack/hull.npz')      # written by ../girl_pack/pack_game.py
def new_pack(L):      # since 27 Dec her backpack is a thing of its own (tools/girl_pack, adapters/godot/girl_pack.gd). Here it is one coarse body: it presses the cloth, carries belt and straps and stands in every measure; rig.py does not draw it
    h=np.load(PACK); V,N,T=h['V'],h['N'],h['T']; C=np.tile([.02,.06,.07],(len(V),1)); return [q for q in L if not q['name'].startswith(('pack','petal','light','thr'))]+[dict(name='pack',kind='matte',skin=False,V=V,N=N,C=C,T=T.astype(np.int64),full=False,hi=(V.astype(np.float32),N.astype(np.float32),C.astype(np.float32)))]
def hem_tape(L,z=.7205,r=.0031):      # the jacket's cloth met its knitted hem in a ragged line and the blue piping of the cream stripes broke off 6 mm before it: a real jacket has a tape sewn over that seam, and the piping ends in it. It is a 'cord' like the piping, so it moves as that does
    P=np.vstack([q['hi'][0] for q in L if q['name'] in ('jacket','hem')]); P=P[np.abs(P[:,2]-z)<.0045]; k=360; a=np.arctan2(P[:,0],-(P[:,1]+.01)); b=((a+np.pi)/(2*np.pi)*k).astype(int)%k; R=np.zeros(k); np.maximum.at(R,b,np.hypot(P[:,0],P[:,1]+.01)); ok=np.flatnonzero(R>0); R=np.interp(np.arange(k),ok,R[ok],period=k)
    w=np.exp(-.5*(np.arange(-12,13)/4.)**2); R=np.convolve(np.r_[R[-12:],R,R[:12]],w/w.sum(),'valid'); blue=np.median(np.vstack([q['hi'][2] for q in L if q['name']=='cord']),0)
    def tube(n,m):
        t=np.arange(n)*2*np.pi/n; c=np.arange(m)*2*np.pi/m; rr=np.interp((t/(2*np.pi)*k-.5),np.arange(k),R,period=k); t=t-np.pi; o=np.c_[np.sin(t),-np.cos(t),0*t]; C0=o*rr[:,None]+[0,-.01,z]; N=o[:,None]*np.cos(c)[None,:,None]+np.array([0,0,1.])*np.sin(c)[None,:,None]; V=C0[:,None]+N*r*np.array([.8,.8,1.25]); i,j=np.meshgrid(np.arange(n),np.arange(m),indexing='ij'); A,B,D,E=i*m+j,(i+1)%n*m+j,(i+1)%n*m+(j+1)%m,i*m+(j+1)%m
        V,N=V.reshape(-1,3),N.reshape(-1,3); T=np.stack([np.stack([A,B,D],-1),np.stack([A,D,E],-1)],2).reshape(-1,3); f=(np.cross(V[T[:,1]]-V[T[:,0]],V[T[:,2]]-V[T[:,0]])*N[T[:,0]]).sum(1); T=T if np.median(f)>0 else T[:,::-1]; return V,N,np.tile(blue,(len(V),1)),T.astype(np.int64)
    v,n,c,t=tube(96,6); H=tube(480,12); return L+[dict([q for q in L if q['name']=='cord'][0],V=v,N=n,C=c,T=t,hi=tuple(x.astype(np.float32) for x in H[:3]))]
def main(src,dst):
    t0=time.time(); L=hem_tape(new_pack(pickle.load(open(src,'rb')))); WG.fasten([(q['name'],np.asarray(q.get('V0',q['V']),float)) for q in L if q['name'].startswith(('collar','belt','pack','petal'))]); at=lambda *n: cKDTree(np.vstack([q['hi'][0] if 'hi' in q else q['V'] for q in L if q['name'].startswith(n)]))
    pack,strap=at('pack'),at('strap'); suit=[q for q in L if q['name']=='suit'][0]
    put=swell(pack,strap)
    for q in L:
        n=q['name']
        if n not in MOVES or q['skin']: continue
        V=np.asarray(q['V'],float); g=shares(n,V,q['T'],q.get('eased')); tr=cKDTree(V)
        N=np.asarray(q['N'],float); Y,M,d,am=put(n,V,N/np.maximum(np.linalg.norm(N,axis=1),1e-9)[:,None],g,False)
        if 'hi' in q:
            hv,hn,hc=[np.asarray(v,float) for v in q['hi']]; Nl=np.asarray(q['N'],float); dj,j=tr.query(hv,k=10,workers=-1); w=((Nl[j]*hn[:,None]).sum(2)>.3)/(dj+1e-3)**2+1e-7; w/=w.sum(1)[:,None]; gh=(g[j]*w[...,None]).sum(1); hy,hm,hd,ha=put(n,hv,hn/np.maximum(np.linalg.norm(hn,axis=1),1e-9)[:,None],gh,True); r=np.maximum(hc[:,0],1e-4); hc=even_edge(hv,under_strap(hv,worn_off(hv,gh,hc),np.asarray(strap.data))) if n=='suit' else under_belt(hv,hc) if n=='jacket' else hc; r=np.maximum(hc[:,0],1e-4); yel=(hc[:,2]/r<.12)&(hc[:,1]/r>.18)&(r>.3); crm=(hc[:,2]/r>.45)&(hc[:,2]/r<1.1)&(r>.3)
            if n in ('suit','jacket'):      # the stitched line itself
                k=(np.exp(-(hd/.0017)**2)*(ha>2.5e-3))[:,None]; hc=np.where(yel[:,None],hc*(1-k)+k*np.array([.80,.235,.004]),np.where(crm[:,None],hc*(1-.25*k),hc))
            q['hi']=(hy.astype(np.float32),hm.astype(np.float32),hc.astype(np.float32))
        if n in ('suit','jacket'): Y,M=iron(V,Y,M,q['T'],np.minimum(am/.004,1))
        q['V0'],q['V'],q['N']=V,Y,M; q['loose']=np.clip(am/.016,0,1)
        if n in ('strap','hem'): q['loose']*=.4
        if n in ('suit','jacket'):      # belt and straps hold the cloth they lie on: loose right up to them, it sagged 3 cm over the belt when she landed, and the straps sank in
            z=V[:,2]; trunk=1 if n=='jacket' else np.clip(g[:,0]*2-1,0,1); q['loose']*=1-trunk*(1-ss(.0,.085,np.maximum(z-.928,.895-z)))*(z>.80); q['loose']*=1-.6*np.exp(-(strap.query(V,workers=-1)[0]/.022)**2)
        print('%-10s moved %.0f mm median, %.0f most; turned over %d of %d'%(n,1e3*np.median(np.linalg.norm(Y-V,axis=1)),1e3*np.linalg.norm(Y-V,axis=1).max(),((np.cross(Y[q['T'][:,1]]-Y[q['T'][:,0]],Y[q['T'][:,2]]-Y[q['T'][:,0]])*M[q['T'][:,0]]).sum(1)<0).sum(),len(q['T'])),round(time.time()-t0))
    pickle.dump(L,open(dst,'wb'))
if __name__=='__main__': main(*(sys.argv[1:3] if len(sys.argv)>2 else ('/tmp/low.pkl','/tmp/low_baggy.pkl')))
