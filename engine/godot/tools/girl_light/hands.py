"""Her hands (27 Dec 2026): python hands.py LIGHT_DIR [OUT_DIR]   (numpy, scipy, xatlas, meshoptimizer, pillow; 25 s)
Takes the finished girl.glb and girl_bind.json, takes the old hands out of the skin and puts these in as parts of their own (girl_hands_LOD0..2, one sheet of 1024 for both).
Run it again after every new face or suit: it changes nothing else.

The shape is a hand an artist sculpted: "Hand Low-Poly Stylized VR (Rigged)" by OKgamedev (CC BY 4.0, hand_art.npz, credit in assets/girl/light/CREDITS.md). Shape and
proportions stay the artist's. Ours: size, a wrist as slim as her cuff, a finer net, joints that sit where this hand bends, nails, folds, her colour. Her finger bones go where
this hand's joints are, so nothing is bent to fit. History: a grown-up's hand looked too old; MakeHuman's child laid on MakeHuman's joints had a thumb that rested bent and
looked broken in an open hand (Gary, 27 Dec). A hand and its joints belong together.
All lengths in mm; source frame = x along the hand, y away from the thumb, z out of the back; her hand's frame = x towards the thumb, y along the hand, z out of its back."""
import sys,json,struct,os,time,math,ctypes,numpy as np
from scipy.spatial import cKDTree
import scipy.sparse as sp
T0=time.time(); HERE=os.path.dirname(os.path.abspath(__file__)); u=lambda v:v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-12)
def ss(a,b,x): t=np.clip((np.asarray(x,float)-a)/(b-a),0,1); return t*t*(3-2*t)
FN=('index','middle','ring','pinky','thumb')
# nail: half width, root and front edge in mm from the tip, how far it sits to the side
NAIL=dict(index=(7.5,17.4,2.8,0.),middle=(7.7,18.2,3.0,0.),ring=(7.3,17.0,2.8,0.),pinky=(6.2,14.4,2.4,0.),thumb=(8.8,19.2,3.0,0.))
M_=np.array([[0,1,0],[-1,0,0],[0,0,1.]])      # from her hand's frame to the source's: hers = source @ M_
UP={}

# ------------------------------------------------------------------ the artist's hand
MM=76.; WRIST=np.array([2.30,-.06,-1.05]); TURN=np.array([[-1,0,0],[0,0,1],[0,-1,0]],float)      # its own units to mm, its wrist's middle, its axes to ours
# two points on each finger's middle line (its own units, wrist = 0), where the web between the fingers ends, and the thumb's three joints
LINE=dict(index=((1.202,-.475),(1.807,-.579)),middle=((1.282,-.119),(1.908,-.129)),ring=((1.291,.263),(1.820,.358)),pinky=((1.172,.620),(1.669,.808)))
WEB=dict(index=1.20,middle=1.24,ring=1.22,pinky=1.12); THUMB=((.20,-.34,-.06),(.60,-.70,-.17),(.885,-.945,-.265))
def art(f=HERE+'/hand_art.npz'):
    """the sculpted hand: points in mm, triangles, joints [finger, knuckle..tip], the artist's shades of colour as a factor"""
    z=np.load(f); P=(z['V'].astype(float)-WRIST)@TURN.T; T=z['T'].astype(np.int64)[:,::-1]; C=z['C'].astype(float); J=np.zeros((5,4,3)); n1=lambda v:v/np.linalg.norm(v)
    for i,f in enumerate(FN[:4]):      # the knuckle lies under the back of the hand, 18 mm behind the web
        a,b=[np.array(q+(.029,)) for q in LINE[f]]; d=n1(b-a); t=(P-a)@d; near=np.linalg.norm(P-a-np.outer(t,d),axis=1)<.17; tip=a+d*t[near].max(); w=a+d*((WEB[f]-a[0])/d[0]); L=np.linalg.norm(tip-w)+.24; J[i]=[tip-d*L,tip-d*L*.56,tip-d*L*.27,tip]
    a,b,c=[np.array(q) for q in THUMB]; d=n1(c-b); t=(P-c)@d; near=np.linalg.norm(P-c-np.outer(t,d),axis=1)<.20; J[4]=[a,b,c,c+d*t[near].max()]; P,J=P*MM,J*MM
    n=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]); n/=np.linalg.norm(n,axis=1)[:,None]+1e-9; T=T[~((P[T][:,:,0].min(1)<-6)&(n[:,0]<-.6))]; g=np.unique(T); re=np.full(len(P),-1); re[g]=np.arange(len(g)); P,T,C=P[g],re[T],C[g]      # its closed end: open, the sleeve goes on there
    k=abs(P[:,0]-2)<5; hi,lo=P[k].max(0),P[k].min(0); c,h=(hi+lo)/2,(hi-lo)/2; k=ss(44,2,P[:,0]); P[:,1]+=k*(-7.4+(P[:,1]-c[1])*23.2/h[1]-P[:,1]); P[:,2]+=k*(-.6+(P[:,2]-c[2])*18.4/h[2]-P[:,2])      # the wrist: 46 by 37 mm, where her cuff lies on it
    return P,T,J,C/np.median(C,0)
def backs(J):      # way out of the back of every finger: the nail's side
    B={f:np.array([0,0,1.]) for f in FN[:4]}; d=u(J[4,3]-J[4,2]); q=np.array([-.55,-.62,.62]); B['thumb']=u(q-d*(q@d)); return B
def fine(Q,T,n):      # four times finer each round: the new points lie on the curve between the two, not on the straight line
    for _ in range(n):
        e=np.sort(np.vstack([T[:,[0,1]],T[:,[1,2]],T[:,[2,0]]]),1); k,inv=np.unique(e,axis=0,return_inverse=True); inv=inv.reshape(3,-1)+len(Q); N=normals(Q,T); q=np.vstack([Q,(Q[k[:,0]]+Q[k[:,1]])/2]); d=Q[k[:,1]]-Q[k[:,0]]; q[len(Q):]+=(N[k[:,0]]*(d*N[k[:,0]]).sum(1)[:,None]-N[k[:,1]]*(d*N[k[:,1]]).sum(1)[:,None])/8
        a,b,c=T.T; x,y,w=inv; T=np.vstack([np.c_[a,x,w],np.c_[x,b,y],np.c_[w,y,c],np.c_[x,y,w]]); Q=q
    return Q,T
def lap(T,N): e=np.r_[T[:,[0,1]],T[:,[1,2]],T[:,[2,0]]]; A=sp.coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),(N,N)).tocsr(); A=((A+A.T)>0).astype(float); return sp.diags(1/np.asarray(A.sum(1)).ravel())@A
def her_hand(bind,n=2):
    """her left hand at rest: points and joints in the source's frame (mm), triangles, bone weights, the artist's shades of colour, (wrist, axes, way of the forearm)"""
    b=bind['bones']; h=b['hand_l']; o=np.array(h['o']); R=np.stack([np.array(h[k]) for k in 'xyz']); fa=R@u(o-np.array(b['lowerarm_l']['o'])); fs=M_@fa; P,T,J,C=art(); m=len(P); P,T=sleeve(P,T); x=np.minimum(P[:,0],0); P=P+x[:,None]*(fs/fs[0]-np.array([1,0,0]))      # behind the wrist: along her forearm
    UP.update({f:[M_.T@v]*3 for f,v in backs(J).items()}); Q,T=fine(P,T,n); A=lap(T,len(Q))
    for _ in range(16): Q=Q+.5*(A@Q-Q); Q=Q-.52*(A@Q-Q)      # even: the net of the first, coarse points showed as steps in the light
    Q=grown(Q,T,J)
    e=np.zeros((len(Q),3)); e[:m]=C; w=(np.arange(len(Q))<m).astype(float)
    for _ in range(40): e=np.where(w[:,None]>0,e,0); g=A@w; e=np.where((w==0)[:,None]&(g>0)[:,None],(A@(e*w[:,None]))/np.maximum(g,1e-9)[:,None],e); w=np.where(w>0,1,(g>0)*1.)
    for _ in range(12): e=e*.4+.6*(A@e)
    if ((Q-Q.mean(0))*normals(Q,T)).sum()<0: T=T[:,::-1]
    return Q,T,J,weights(Q,T,dict(zip(FN,J)),Q@M_,fa),np.clip(e,.5,1.4)**.8*warmth(Q,T),(o,R,fa)
HOLLOW=np.array([.10,.27,.26])      # how much of each colour goes where the skin lies deepest
def warmth(Q,T):
    """in the shade a hand of one colour has no form left: the hollow of the palm and the roots of the fingers are a little deeper and redder, as blood and less light make them; widely and softly, no lines"""
    N=normals(Q,T); N=N*np.sign(((Q-Q.mean(0))*N).sum()); A=lap(T,len(Q)); a=Q; o=0
    for n,full,part in ((60,1.1,.55),(240,3.2,.75)):
        for _ in range(n): a=a+.6*(A@a-a)
        d=np.clip(((a-Q)*N).sum(1)/full,0,1.2)
        for _ in range(12): d=.4*d+.6*(A@d)
        o=o+part*d
    return 1-np.clip(o,0,1)[:,None]*HOLLOW
def frames(J):
    """every finger bone at rest in her hand's frame: (joint in mm, axes as rows: x its hinge, y along it, z the way it bends)"""
    B=backs(J); o={}
    for i,f in enumerate(FN):
        for j in range(3): d=u(J[i,j+1]-J[i,j]); up=u(B[f]-d*(B[f]@d)); y,z=d@M_,-up@M_; o['%s_0%d'%(f,j+1)]=(J[i,j]@M_,np.stack([np.cross(y,z),y,z]))
    return o
def thumb_skin(P,T,W,n=32):
    """the soft skin round the thumb's root and between thumb and index finger, that no bone's thickness describes: n places of it, as far from each other as they can be (every other place is within 7 mm), and how much each goes with the thumb's three bones"""
    w=W[:,[BN.index('thumb_0%d'%j) for j in (1,2,3)]]; k=np.flatnonzero((w.sum(1)>.25)&(w.sum(1)<.97)&(normals(P,T)[:,2]<=.35)); o=[k[P[k,0].argmax()]]
    while len(o)<n: o.append(k[np.min([np.linalg.norm(P[k]-P[i],axis=1) for i in o],0).argmax()])
    return [[*(P[i]@M_/1000).round(5).tolist(),*w[i].round(3).tolist()] for i in o]
# ---- the ball of her thumb: moved by joints alone the skin sinks in under a thumb that closes, and the palm looks hollow and creased; flesh fills that. One shape per hand (girl_hands_LOD0 and 1), shown by as
# much as the thumb's first bone has closed (girl_model.gd _thumbs). A round muscle set on top (8 mm) was tried in the game's light: it threw a dark ditch under the thumb. Filling what lies too deep does not
SHUT=[10.,-32.,44.,11.,31.]      # deg: her thumb round Atlas's bar (hand_grip.gd thumb_pose), there it has swollen all the way
HELD=(np.array([10.31,59.10,-36.51]),np.array([.9129,.4082,0.]),14.5)      # that bar in her hand's frame (middle and axis, radius, mm): the muscle stops before it
BALL=dict(wide=13.5,from_=.05,to=.70,out=9.,ulnar=7.5,even=5.,lines=.35,fill=12.,times=3)      # mm: how wide; its middle along the first bone (shares of it), so far towards the pad's side and towards the little finger; small creases evened over, share of the sculpted lines that stays, how wide a hollow is filled, how often
def rod(v,a): v=u(v); a=math.radians(a); K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]); return np.eye(3)+math.sin(a)*K+(1-math.cos(a))*K@K
def thumb_pose(J,a):      # hand_grip.gd thumb_pose: [joints], [frames, columns x y z], in her hand's frame, mm
    F=frames(J); t=J[4]@M_; B=rod([0,1,0],a[0])@rod([1,0,0],a[1]); TF=F['thumb_01'][1].T; B=B@rod(TF[:,1],a[2])@TF; p=t[0]; o=[p]; fr=[]
    for i,b in enumerate((0,a[3],a[4])): B=B@rod([1,0,0],b); fr.append(B); p=p+B[:,1]*np.linalg.norm(t[i+1]-t[i]); o.append(p)
    return o,fr
def ball(P,T,J,W):
    """how far the skin moves in the hand at rest, mm, source's frame"""
    o,fr=thumb_pose(J,SHUT); F=frames(J); q=P@M_; X=np.zeros_like(q); A=np.zeros((len(P),3,3))
    for k,b in enumerate(BN):
        R=np.eye(3); t=np.zeros(3)
        if b.startswith('thumb'): i=int(b[-1])-1; p0,A0=F[b]; R=fr[i]@A0; t=o[i]-R@p0
        X+=W[:,k:k+1]*(q@R.T+t); A+=W[:,k,None,None]*R
    y=u(o[1]-o[0]); L_=np.linalg.norm(o[1]-o[0]); z=fr[0][:,2]; ul=np.array([-1.,0,0]); ul=u(ul-y*(ul@y)); c=z*BALL['out']+ul*BALL['ulnar']; a0=o[0]+y*L_*BALL['from_']+c; ab=y*L_*(BALL['to']-BALL['from_'])
    t=np.clip((X-a0)@ab/(ab@ab),0,1); d=np.linalg.norm(X-a0-t[:,None]*ab,axis=1); way=u(z*.6+ul*.4); over=(X-o[0]-np.clip((X-o[0])@y,0,L_)[:,None]*y)@way
    near=lambda w:np.exp(-d*d/(2*(BALL['wide']*w)**2)); held=lambda n_,lo:np.clip((W[:,[k for k,b in enumerate(BN) if b in n_]].sum(1)-lo)/.5,0,1); m,a_,r=HELD
    # bent by joints alone the skin there lies in small creases: evened. A third of what the artist sculpted there stays: a full muscle pulls the palm's lines flat, and deep lines make a hand old
    K=lap(T,len(P)); s=max(1,int(round(1.6*(BALL['even']/np.linalg.norm(q[T[:,0]]-q[T[:,1]],axis=1).mean())**2))); a,b=X,q
    for _ in range(s): a=a+.6*(K@a-a); b=b+.6*(K@b-b)
    dX=(a+(A@(q-b)[...,None])[...,0]*BALL['lines']-X)*(near(1.25)*held(('hand','thumb_01'),.4)*ss(-6,6,over))[:,None]
    # what lies behind its own wide surroundings comes out to them, what stands out stays: so the thumb runs over into the palm
    n=max(1,int(round(1.6*(BALL['fill']/np.linalg.norm(q[T[:,0]]-q[T[:,1]],axis=1).mean())**2))); soft=near(1.6)*held(('hand','thumb_01','thumb_02'),.3)*ss(-8,4,over)
    for _ in range(BALL['times']):
        Y=X+dX; a=Y
        for _ in range(n): a=a+.6*(K@a-a)
        N=normals(Y,T); N=N*np.sign(((Y-Y.mean(0))*N).sum()); g=np.maximum(((a-Y)*N).sum(1),0)*soft
        for _ in range(max(1,n//8)): g=g+.6*(K@g-g)
        e=Y-m; e=e-np.outer(e@a_,a_); l=np.linalg.norm(e,axis=1); to=-((e/l[:,None])*N).sum(1); room=np.maximum(l-r-.8,.02)/np.maximum(to,.05); g=np.where(to>.05,(np.maximum(g,1e-4)**-3+room**-3)**(-1/3),g); g[g<.02]=0; dX=dX+g[:,None]*N      # and it stops before the bar
    dX[np.linalg.norm(dX,axis=1)<.02]=0; return np.linalg.solve(A,dX[...,None])[...,0]@M_.T
def ball_way(J): return [v.round(4).tolist() for v in (frames(J)['thumb_01'][1][1],thumb_pose(J,SHUT)[1][0][:,1])]      # her hand's frame: the way the first bone points in the open hand and in the shut one
def grip_record(P,T,J,W):
    """what a grip must know, in metres: where the joints lie and how thick the skin is round them (palm side, back, half width); the palm's skin from below, 4 mm apart"""
    B=backs(J); own=np.stack([W[:,[BN.index('%s_0%d'%(f,j)) for j in (1,2,3)]].sum(1) for f in FN],1); o={}
    for i,f in enumerate(FN):
        th=[]
        for j in range(4):
            c=J[i,j] if j<3 else J[i,3]-u(J[i,3]-J[i,2])*9; d=u(J[i,min(j,2)+1]-J[i,min(j,2)]); up=u(B[f]-d*(B[f]@d)); sd=np.cross(d,up); q=P-c; t=q@d; r=np.linalg.norm(q-np.outer(t,d),axis=1); k=(abs(t)<2.)&((r<19)&(own[:,i]>.5) if j else (abs(q@sd)<6)&(r<24)); x,z=q[k]@sd,q[k]@up; th.append((-z.min(),z.max(),(x.max()-x.min())/2))
        # between two joints lies a pad, thicker than the skin at either: both ends count so much thicker that the straight line between them clears it, or a bar stands in the pads
        th=np.array(th); add=np.zeros(4)
        for j in (1,2):
            a_,b_=J[i,j],(J[i,j+1] if j<2 else J[i,3]-u(J[i,3]-J[i,2])*9); d=u(b_-a_); up=u(B[f]-d*(B[f]@d)); q=P-a_; t=q@d/np.linalg.norm(b_-a_); r=np.linalg.norm(q-np.outer(q@d,d),axis=1); k=(t>.1)&(t<1)&(own[:,i]>.5)&(r<19); e=max(0.,(-(q@up)-th[j,0]-(th[j+1,0]-th[j,0])*t)[k].max()); add[j:j+2]=np.maximum(add[j:j+2],e)
        th[:,0]+=add; th=th/1000; th[0,2]=th[1,2]*1.08; th[0]=th[1] if f=='thumb' else th[0]; o[f]=dict(p=(J[i]@M_/1000).round(5).tolist(),palm=th[:,0].round(5).tolist(),back=th[:,1].round(5).tolist(),half=th[:,2].round(5).tolist())
    o['thumb']['web']=thumb_skin(P,T,W)
    from scipy.ndimage import distance_transform_edt as edt
    q=P@M_/1000; n=normals(P,T); w=W[:,[BN.index('%s_0%d'%(f,j)) for f in FN for j in (1,2,3) if (f,j)!=('thumb',1)]].sum(1); q=q[(w<.5)&(q[:,1]>-.004)&(n[:,2]<-.25)]; x0,y0,st,nx,ny=-.048,0.,.004,25,24; z=np.full((ny,nx),np.nan)
    for j in range(ny):
        for i in range(nx):
            m=np.hypot(q[:,0]-x0-i*st,q[:,1]-y0-j*st)<.0045
            if m.any(): z[j,i]=q[m,2].min()
    z=z[tuple(edt(np.isnan(z),return_distances=False,return_indices=True))]; return o,dict(x0=x0,y0=y0,step=st,nx=nx,ny=ny,z=z.ravel().round(4).tolist())
def rig_record(G,J):
    """the same hand for the rig's own fingers (core/m04_body/hand_rig.gd, body_lengths.gd HAND_KEYS)"""
    F=frames(J); p={f:np.array(G[f]['p']) for f in FN}; L={f:np.linalg.norm(np.diff(p[f],axis=0),axis=1).round(5).tolist() for f in FN}; r=lambda f:round(float(np.mean([G[f]['palm'][1],G[f]['back'][1]])),5)
    return dict(hand_len=round(float(p['middle'][0,1]),5),fingers={f:[p[f][0,:2].round(5).tolist(),L[f]] for f in FN[:4]},thumb_cmc=p['thumb'][0,:2].round(5).tolist(),thumb_len=L['thumb'],finger_r={f:r(f) for f in FN[:4]},thumb_r=r('thumb'),palm_z=round(float(np.mean([G[f]['palm'][0] for f in ('middle','ring')])),5),knuckle_z=round(float(np.mean([p[f][0,2] for f in FN[:4]])),5),thumb_z=round(float(p['thumb'][0,2]),5),thumb_way=F['thumb_01'][1][1].round(4).tolist(),thumb_bend=F['thumb_01'][1][2].round(4).tolist())
def balls(P,J):
    """how much room her hand takes, for core/m04_body/suit_room.gd (room.py measures the rest of her): three balls along the palm and two along the fingers, her hand's frame, m: [[x,y,z,r]]"""
    q=P@M_/1000; a=np.zeros(3); m=J[1]@M_/1000; ax=u(m[0]); l=np.linalg.norm(m[0]); s=q@ax; d1=u(np.cross(ax,[0,0,1.])); d2=np.cross(ax,d1); o=[]
    for t in (.35,.75,1.05):
        k=np.abs(s-t*l)<.02; x,y=q[k]@d1,q[k]@d2; e=lambda v:np.quantile(v,[.03,.97]); o.append([*(ax*t*l+d1*e(x).mean()+d2*e(y).mean()),(np.ptp(e(x))+np.ptp(e(y)))/4])
    return o+[[*(m[0]+(m[2]-m[0])*t),.018] for t in (.55,1.1)]
def sleeve(P,T):      # the source ends at the wrist: its open edge goes on 40 mm into the sleeve
    d={}; 
    for t in T.tolist():
        for a,b in ((t[0],t[1]),(t[1],t[2]),(t[2],t[0])): d[(a,b)]=1
    nx={a:b for a,b in d if (b,a) not in d}; r=[next(iter(nx))]
    while nx[r[-1]]!=r[0]: r.append(nx[r[-1]])
    r=np.array(r); V,F,prev,n=[P],[T],r,len(P); j=np.roll(np.arange(len(r)),-1)
    for s in range(1,6): c=P[r].copy(); c[:,0]=P[r,0].mean()-8*s; i=np.arange(len(r))+n; n+=len(r); V.append(c); F+= [np.c_[prev[j],prev,i],np.c_[prev[j],i,i[j]]]; prev=i
    return np.vstack(V),np.vstack(F)
def normals(V,T): c=np.cross(V[T[:,1]]-V[T[:,0]],V[T[:,2]]-V[T[:,0]]); N=np.zeros_like(V); [np.add.at(N,T[:,i],c) for i in range(3)]; return u(N)

def back_of(f,a,i): b=M_@UP[f][i]; return u(b-a*(b@a))      # which way the back of the finger looks at its bone i, square to its axis a

# ------------------------------------------------------------------ where a point of the source lies on its finger
def along(P,S):
    """for every finger: way along it in mm from the knuckle, its three joints' places on that way, distance from its line, angle round it (0 = back, pi = palm side), side offset"""
    out={}
    for f in FN:
        s=S[f]; L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(s,axis=0),axis=1))]; best=np.full(len(P),1e9); t_=np.zeros(len(P)); ang=np.zeros(len(P)); la=np.zeros(len(P))
        for i in range(3):
            a=u(s[i+1]-s[i]); q=(P-s[i])@a; t=np.clip(q,-60. if i==0 else 0,L[i+1]-L[i]+(30 if i==2 else 0)); d=P-s[i]-np.outer(t,a); r=np.linalg.norm(d,axis=1); k=r<best; up=back_of(f,a,i); sd=np.cross(a,up); best[k]=r[k]; t_[k]=L[i]+t[k]; la[k]=(d@sd)[k]; ang[k]=np.arctan2(d@sd,d@up)[k]
        out[f]=dict(t=t_,L=L,r=best,a=ang,s=la)
    return out
BN=['hand','lowerarm_tw3']+['%s_0%d'%(f,j) for f in FN for j in (1,2,3)]
# ---- the bones in her palm (Gary, 28 Dec 2026: "Fingers. Maybe add more bones/motion. Feeling of graceful fingers, tactile"): one behind each finger, from the row of small bones at her wrist to that finger's
# knuckle. A real palm is no board: the two on the little finger's side swing most, so the hand can cup water, lie round a stone and open softly. At rest they do nothing: the hand looks as it did without them.
PALM_ON=(14.,50.)      # mm from the wrist: where the palm begins to follow them, and where it follows whole
PALM_AT=(16.,.55)      # mm from the wrist where they turn, and how close to each other they stand there (share of the knuckles' distance)
CUP=dict(index=4.,middle=3.,ring=8.,pinky=14.)      # deg: how far each one closes when the hand cups whole; opened flat -1/4 of it
PN=['palm_'+f for f in FN[:4]]
def palm_joint(J,i): k=J[i,0]; return np.array([PALM_AT[0],J[1,0,1]+(k[1]-J[1,0,1])*PALM_AT[1],k[2]*.6])
def palm_frames(J):
    B=backs(J); o={}
    for i,f in enumerate(FN[:4]): a=palm_joint(J,i); d=u(J[i,0]-a); up=u(B[f]-d*(B[f]@d)); y,z=d@M_,-up@M_; o['palm_'+f]=(a@M_,np.stack([np.cross(y,z),y,z]))
    return o
def palm_share(P,T,J,W):
    """what the hand's own bone gives to the four of the palm: soft from ray to ray, so the palm bends as one skin"""
    k=J[:4,0]; a=np.stack([palm_joint(J,i) for i in range(4)]); t=np.clip((P[:,:1]-a[:,0])/(k[:,0]-a[:,0]),-.2,1.25); y=a[:,1]+(k[:,1]-a[:,1])*t; s=np.sign(y[:,3]-y[:,0]); d=(P[:,1:2]-y)*s[:,None]      # across, from the index finger to the little finger
    m=np.zeros((len(P),4)); w_=(y[:,1:]-y[:,:-1])*s[:,None]
    for i in range(3): q=np.clip(d[:,i]/w_[:,i],0,1); in_=(d[:,i]>=0)&(d[:,i+1]<0); m[in_,i]=1-q[in_]; m[in_,i+1]=q[in_]
    m[d[:,0]<0,0]=1; m[d[:,3]>=0,3]=1; h=ss(*PALM_ON,P[:,0]); m=np.c_[1-h,m*h[:,None]]; A=lap(T,len(P))
    for _ in range(60): m=.5*m+.5*(A@m)      # evened over a finger's width: from ray to ray in one bow, no ditch between two of them
    m*=W[:,:1]; return np.c_[m[:,:1],W[:,1:],m[:,1:]]

def weights(P,T,S,Q,fa):
    D=along(P,S); W=np.zeros((len(P),len(BN))); four=FN[:4]; r=np.stack([D[f]['r'] for f in four]); m=np.exp(-(r/7.)**2+(r.min(0)/7.)**2); m/=m.sum(0)
    for i,f in enumerate(four):
        d=D[f]; t,L=d['t'],d['L']; a=ss(-13,13,t)*m[i]; b=ss(-7.5,7.5,t-L[1]); c=ss(-6,6,t-L[2]); k=BN.index(f+'_01'); W[:,k]=a*(1-b); W[:,k+1]=a*b*(1-c); W[:,k+2]=a*b*c
    d=D['thumb']; t,L=d['t'],d['L']; a=ss(-12,26,t)*np.maximum(ss(31,15,d['r']),ss(L[1]-4,L[1]+8,t)*(d['r']<20)); b=ss(-10,10,t-L[1]); c=ss(-7,7,t-L[2]); W*=(1-a)[:,None]; k=BN.index('thumb_01'); W[:,k]=a*(1-b); W[:,k+1]=a*b*(1-c); W[:,k+2]=a*b*c
    W[:,0]=np.clip(1-W[:,2:].sum(1),0,1); e=np.r_[T[:,[0,1]],T[:,[1,2]],T[:,[2,0]]]; n=len(P); A=sp.coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),(n,n)).tocsr(); A=((A+A.T)>0).astype(float); A=sp.diags(1/np.asarray(A.sum(1)).ravel())@A
    for _ in range(14): W=.4*W+.6*(A@W)
    q=(ss(L[1]-4,L[1]-16,t)*ss(48,34,d['r']))[:,None]      # the ball of the thumb is one soft mass: with a short change it folded into a slit when the thumb crossed the palm
    for _ in range(60): W=W*(1-.7*q)+.7*q*(A@W)
    h=Q@fa; k=ss(12,-5,h)[:,None]; W*=1-k; W[:,1]+=k[:,0]; return W/W.sum(1)[:,None]

# ------------------------------------------------------------------ what a tube lacks to be a finger
# The sculpted fingers are tubes: 24.7 mm wide from the root to the last centimetre, then cut flat (measured; Gary's judges: "mitten"). A child's finger (photographs of children's hands, Wikimedia Commons) is
# plump at its root, slims towards the tip, has a soft pad under each bone, a waist where it bends and a round end; the thumb is broad at its last bone and grows out of a ball. Lengths, joints and the hand's outline
# stay the artist's. Shares of the sculpted finger's own half width, thickness to the back and thickness to the palm; places: joint number + share of the way to the next.
#           place  wide  back  palm
FINGER=((0.45,1.00,1.00,1.00),(0.75,1.025,.95,1.08),(1.00,.985,1.02,.93),(1.22,.955,.97,1.00),(1.50,.95,.93,1.08),(1.80,.93,.94,1.00),(2.00,.925,.96,.90),(2.22,.915,.90,.99),(2.50,.94,.84,1.08),(3.00,.90,.77,.95))
THUMB_=((1.20,1.00,1.00,1.00),(1.55,.90,.94,1.00),(1.80,.92,.98,.96),(2.00,.97,1.05,.91),(2.25,.96,.90,1.00),(2.52,.99,.81,1.09),(3.00,.89,.68,.92))
# and no finger is straight: seen from the back it bows a little away from the middle finger and its tip leans back in. mm towards the thumb at the places 1 (joint), 2 and 3 (tip)
BOW=dict(index=(1.1,.3,-1.2),middle=(.2,.1,-.2),ring=(-.6,-.2,.7),pinky=(-1.2,-.3,1.4),thumb=(0.,0.,0.))
def bow(f,t,L):
    from scipy.interpolate import PchipInterpolator as pchip
    return pchip([-80,L[1]*.35,*L[1:4],L[3]+40],[0,0,*BOW[f],BOW[f][2]])(t)
WIDE=dict(index=1.,middle=1.02,ring=.97,pinky=.99,thumb=1.); DOME=dict(index=11.8,middle=12.2,ring=11.6,pinky=10.2,thumb=13.); BLUNT=2.15      # DOME: how long the round end is, mm; BLUNT: 2 = an egg, more = blunter. Gary, 28 Dec: "don't make the tips too pointy. The model we chose were stubby for art direction"
# the palm: a full ball under the thumb, a softer one under the little finger, a hollow between them; the ridge under the fingers lies lower. (x, y, how wide along and across, how much out of the palm), mm
SOFT=((40,-34,22,16,5.2),(56,-43,15,8,4.2),(40,27,23,14,4.4),(60,0,20,15,-2.8),(88,-2,13,46,-2.6),(79,-22,8,9,1.9),(81,3,8,9,1.9),(76,27,8,9,1.7))
# the back: a soft round rise over each knuckle and a hollow towards each web (place along the knuckle's line in mm, how wide along and across, how much out of the back): no bones, no cords, those make a hand old
RISE=(1.,10.5,9.,1.3); DIP=(15.,9.,6.,-.9)
# the little finger's side went out from the wrist like a pear: (x, how wide, mm in)
SIDE=(42.,20.,4.2)
def fair(Y,T,w,s):
    """every point laid onto the smooth bowed sheet its surroundings make (within 2 s mm, only those that look the same way): along its own normal, so nothing slides sideways and no big form is lost"""
    N=normals(Y,T); N=N*np.sign(((Y-Y.mean(0))*N).sum()); q=np.flatnonzero(w>.01); sub=np.arange(0,len(Y),2); d,j=cKDTree(Y[sub]).query(Y[q],k=int(min(420,3.1*(2*s)**2/3)),distance_upper_bound=2*s); ok=np.isfinite(d); j=sub[np.where(ok,j,0)]; n=N[q]; n=u((N[j]*(np.exp(-(np.where(ok,d,1e3)/s)**2))[...,None]).sum(1)); e1=u(np.cross(n,[0,1,.3])); e2=np.cross(n,e1); v=Y[j]-Y[q][:,None]; W_=np.where(ok,np.exp(-(np.where(ok,d,1e3)/s)**2),0)*np.clip((N[j]*n[:,None]).sum(2),0,1)**2
    x,y,z=[(v*e[:,None]).sum(2)/s for e in (e1,e2,n)]; B=np.stack([np.ones_like(x),x,y,x*x,x*y,y*y],2); M=np.einsum('kni,kn,knj->kij',B,W_,B)+1e-6*np.eye(6); c=np.linalg.solve(M,np.einsum('kni,kn->ki',B,W_*z)[...,None])[:,0,0]*s; Y=Y.copy(); Y[q]+=(w[q]*np.clip(c,-3,3))[:,None]*n; return Y
WEBX=90.      # mm from the wrist: where the webs between the fingers lie
def grown(Q,T,J):
    from scipy.interpolate import PchipInterpolator as pchip
    S=dict(zip(FN,J)); D=along(Q,S); R_=np.stack([D[f]['r'] for f in FN]); own=np.exp(-(R_/5.)**2+(R_.min(0)/5.)**2); own/=own.sum(0); A=lap(T,len(Q)); X=np.zeros_like(Q); K=np.zeros(len(Q))
    for i,f in enumerate(FN):
        d=D[f]; t,L,a=d['t'],d['L'],d['a']; th=f=='thumb'; k=own[i]*(ss(48,68,t) if th else ss(16,40,t))*ss(24,16,d['r']); q=np.flatnonzero((k>1e-3)&(d['r']<24)); t,a,r=t[q],a[q],d['r'][q]; at=lambda p:L[int(min(p,2.999))]+(L[int(min(p,2.999))+1]-L[int(min(p,2.999))])*(p-int(min(p,2.999)))
        c=(t>L[1]-6)&(t<L[2]+6) if not th else (t>L[2]-6)&(t<L[2]+10); z=r*np.cos(a); e=lambda v,p:np.quantile(v[c],p); hw=(e(r*np.sin(a),.995)-e(r*np.sin(a),.005))/2; bk,pm=e(z,.99),-e(z,.01)      # the sculpted tube
        tab=np.array(THUMB_ if th else FINGER); g=[pchip([at(p) for p in tab[:,0]],tab[:,j],extrapolate=False) for j in (1,2,3)]; tt=np.clip(t,at(tab[0,0]),L[3]); w,b,p=[g[j](tt)*m for j,m in enumerate((hw*WIDE[f],bk,pm))]; n=2.25
        rs=((np.abs(np.sin(a))/w)**n+(np.abs(np.cos(a))/np.where(np.cos(a)>0,b,p))**n)**(-1/n); m=DOME[f]; h=np.maximum(t-(L[3]-m),0)/m; ph=np.arctan2(h,np.maximum(r/rs,1e-6)); k2=(np.abs(np.sin(ph))**BLUNT+np.abs(np.cos(ph))**BLUNT)**(-1/BLUNT); t2=np.where(h>0,L[3]-m+m*np.sin(ph)*k2,t); r2=np.where(h>0,rs*np.cos(ph)*k2,rs)
        ax=np.zeros((len(q),3)); up=ax.copy(); o=ax.copy()
        for j in range(3):
            y=(t>=L[j]) if j else np.ones(len(q),bool); v=u(S[f][j+1]-S[f][j]); ax[y]=v; up[y]=back_of(f,v,j); o[y]=S[f][j]-v*L[j]
        sd=np.cross(ax,up); P=o+ax*t2[:,None]+(up*np.cos(a)[:,None]+sd*np.sin(a)[:,None])*r2[:,None]+sd*bow(f,t2,L)[:,None]; X[q]+=k[q,None]*(P-Q[q]); K[q]+=k[q]
    Y=Q+X
    # small creases the coarse sculpted net left in the palm and on the back: evened over a centimetre, the big forms stay
    N=normals(Y,T); N=N*np.sign(((Y-Y.mean(0))*N).sum()); soft=lambda m,n:m if n==0 else soft(.4*m+.6*(A@m),n-1); K=soft(K,30); w=(ss(-8,5,Q[:,0])*ss(100,84,Q[:,0])*(1-K)*(.35+.65*soft(ss(.4,-.3,N[:,2]),40)))[:,None]
    Y=fair(Y,T,w[:,0],6.5); Y=fair(Y,T,w[:,0],5.)
    N=normals(Y,T); N=N*np.sign(((Y-Y.mean(0))*N).sum()); pal=soft(ss(.1,-.6,N[:,2]),40)*(1-K)
    for x,y,sx,sy,am in SOFT: Y=Y-np.outer(am*np.exp(-((Y[:,0]-x)/sx)**2-((Y[:,1]-y)/sy)**2)*pal,[0,0,1.])
    bk=soft(ss(-.1,.6,N[:,2]),40)*(1-K); h=np.zeros(len(Y)); e=lambda p,sx,sy:np.exp(-((Y[:,0]-p[0])/sx)**2-((Y[:,1]-p[1])/sy)**2)
    for f in FN[:4]: d=u(S[f][1]-S[f][0]); h+=RISE[3]*e(S[f][0]+d*RISE[0],*RISE[1:3])
    for a,b in zip(FN[:3],FN[1:4]): h+=DIP[3]*e((S[a][0]+S[b][0])/2+[DIP[0],0,0],*DIP[1:3])
    Y=Y+np.outer(h*bk,[0,0,1.]); y0=S['middle'][0,1]; Y[:,1]-=SIDE[2]*np.exp(-((Y[:,0]-SIDE[0])/SIDE[1])**2)*ss(y0+4,y0+46,Y[:,1])
    # between the fingers and round their roots the sculpted net lies in small hard folds: evened, without shrinking
    w=np.exp(-((Q[:,0]-91)/11.)**2)*(np.abs(Q[:,1]+2)<56)*(1-.6*K)+.75*np.exp(-((D['thumb']['t']-46)/14.)**2)*ss(34,22,D['thumb']['r']); w=np.clip(w,0,1)[:,None]
    for _ in range(26): Y=Y+.55*w*(A@Y-Y); Y=Y-.565*w*(A@Y-Y)
    # the skin between two fingers, and between thumb and hand, is a soft round web, no notch: pulled out where it is hollow
    P=np.array([[71,-45,-9.]]+[[WEBX,(S[a][0,1]+S[b][0,1])/2+(S[a][3,1]+S[b][3,1]-S[a][0,1]-S[b][0,1])/2*.32,0] for a,b in zip(FN[:3],FN[1:4])]); w=np.exp(-((Y[:,None]-P)/np.array([8,7,14.]))**2 @ np.ones(3)); w=np.clip(w.max(1),0,1)[:,None]
    for _ in range(40): Y=Y+.5*w*(A@Y-Y)
    return Y
# ------------------------------------------------------------------ paint and fine relief, as functions of the place on the source
PALM=[[(68,-41),(62,-30),(50,-18),(34,-11),(17,-10)],[(66,-39),(62,-25),(57,-8),(50,8),(44,23)],[(67,41),(71,30),(74,16),(77,3),(83,-9)]]      # round the thumb, the middle of the palm, under the fingers
def line_dist(p,pts):
    from scipy.interpolate import splprep,splev
    c=np.array(splev(np.linspace(0,1,160),splprep(np.array(pts,float).T,s=0)[0])).T; d,i=cKDTree(c).query(p[:,:2]); return d,i/159.
def skin(P,S,base,palm):
    """height in mm (minus = a fold) and linear colour"""
    D=along(P,S); h=np.zeros(len(P)); C=np.tile(base,(len(P),1)); g=lambda x,s:np.exp(-(x/s)**2); red=np.zeros(len(P)); dark=np.zeros(len(P)); nail=np.zeros(len(P)); moon=nail.copy(); edge=nail.copy(); rmin=np.stack([D[f]['r'] for f in FN]).min(0)
    N_up=ss(-11,-3,P[:,2]); pf=1-N_up
    for f in FN:
        d=D[f]; t,L,a=d['t'],d['L'],np.abs(d['a']); on=(d['r']<=rmin+1e-6)&(d['r']<22); back=ss(1.75,1.15,a)*on; under=ss(1.35,1.9,a)*on; th=f=='thumb'; in_=ss(6,16,t) if not th else ss(L[1]-6,L[1]+4,t); pf=np.where(on,pf*(1-in_)+ss(1.25,1.9,a)*in_,pf)
        bend=.9*(1-np.cos(a))      # the folds bow round the joint
        for j,(sh,am) in {1:((-1.2,1.2),.035),2:((0,),.03)}.items():
            if th and j==1: continue
            for q in sh: x=t-L[j]-q*(1+.25*bend); w=back*g(x,.8); h-=am*w; dark+=.07*w
        for q,j,am in ((0,1,.16),(0,2,.14)):
            if th and j==1: q-=1
            w=under*g(t-L[j]-q,.8); h-=am*w; dark+=.26*w
        if not th: w=under*g(t-23.5 if f!='pinky' else t-21.5,.7); h-=.16*w; dark+=.26*w
        red+=.16*back*ss(4,14,t)*g(t-L[1],7.)*(not th)+.6*on*ss(L[2]+2,L[3]-3,t)
        # nail: the sculpted one, painted
        e=L[3]-t; hw,root,front,sx=NAIL[f]; hl=(root-front)/2; mid=(root+front)/2; sx=d['s']-sx-bow(f,np.clip(t,0,L[3]),L); q=(np.abs((e-mid)/hl)**2.6+np.abs(sx/hw)**2.6)**(1/2.6); m=on*ss(1.06,.98,q)*(a<1.7); nail=np.maximum(nail,m); moon=np.maximum(moon,m*ss(root-4.6,root-3.2,e-.15*sx**2)); edge=np.maximum(edge,m*ss(front+2.7,front+1.6,e-.05*sx**2))
        h+=.10*m; w=on*(a<1.6)*g(q-1.06,.07); h-=.20*w; dark+=.50*w; red+=.4*on*(a<1.6)*g(q-1.2,.15)
    for f in FN[:4]: q=np.hypot(P[:,0]-S[f][0,0],P[:,1]-S[f][0,1]); w=N_up*g(q,5.); h-=.45*w; red+=.2*N_up*g(q,9.)      # a dimple where a grown-up has a knuckle; round, from its own middle, so no seam between two fingers
    for i,(pts,am) in enumerate(zip(PALM,(.13,.07,.11))): 
        if not am: continue
        d,s=line_dist(P,pts); w=ss(-7,-13,P[:,2])*g(d,1.0)*ss(0,.16,s)*ss(1,.80,s)*(rmin<60); h-=am*w; dark+=.34*w; h+=.10*ss(-7,-13,P[:,2])*g(d-2.4,1.6)*ss(0,.2,s)*ss(1,.8,s)
    C=C*(1-pf[:,None])+palm*pf[:,None]; cheeks=ss(-7,-13,P[:,2])*(g(np.hypot(P[:,0]-48,P[:,1]+38),17)+.8*g(np.hypot(P[:,0]-50,P[:,1]-24),17)+.7*g(P[:,0]-101,7)*(np.abs(P[:,1]+2)<42)); red+=.45*cheeks
    C=C*(1+np.clip(red,0,1)[:,None]*np.array([.03,-.17,-.16])); C*=1-np.clip(dark,0,1)[:,None]*np.array([.16,.30,.32])
    nc=np.array([.86,.43,.35]); mc=np.array([.93,.76,.70]); ec=np.array([.95,.88,.81]);      # Gary, 28 Dec, on nails painted like the skin: "Can't see the nails now. Make the nail more prominent with whiter areas": a light pink plate, a white free edge, a pale half moon, a warm line round it
    for m,c,k in ((nail,nc,.92),(moon,mc,.75),(edge,ec,.88)): C=C*(1-k*m[:,None])+c*k*m[:,None]
    return h,C,nail
def srgb8(c): c=np.clip(c,0,1); return (np.where(c<=.0031308,c*12.92,1.055*c**(1/2.4)-.055)*255+.5).astype(np.uint8)

# ------------------------------------------------------------------ glb
CT={5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}; NC=dict(SCALAR=1,VEC2=2,VEC3=3,VEC4=4,MAT4=16)
def load(path):
    b=open(path,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; js=json.loads(b[20:20+n]); raw=b[28+n:]
    def get(i): a=js['accessors'][i]; v=js['bufferViews'][a['bufferView']]; c=NC[a['type']]; return np.frombuffer(raw,CT[a['componentType']],a['count']*c,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],c).copy()
    return js,get
class Out:
    def __init__(s): s.b=bytearray(); s.v=[]; s.a=[]
    def put(s,x,target=None,norm=False,mm=False):
        x=np.ascontiguousarray(x); x=x.reshape(len(x),-1); s.b+=b'\0'*(-len(s.b)%4); v=dict(buffer=0,byteOffset=len(s.b),byteLength=x.nbytes); s.b+=x.tobytes()
        if target: v['target']=target
        s.v.append(v); a=dict(bufferView=len(s.v)-1,componentType={'u1':5121,'u2':5123,'u4':5125,'f4':5126}[x.dtype.str[1:]],count=len(x),type={1:'SCALAR',2:'VEC2',3:'VEC3',4:'VEC4',16:'MAT4'}[x.shape[1]])
        if norm: a['normalized']=True
        if mm: a['min']=x.min(0).tolist(); a['max']=x.max(0).tolist()
        s.a.append(a); return len(s.a)-1

def main():
    import xatlas,meshoptimizer as mo; from PIL import Image; from scipy.ndimage import distance_transform_edt as edt
    IN=sys.argv[1]; OUT=sys.argv[2] if len(sys.argv)>2 else IN; os.makedirs(OUT,exist_ok=True); js,get=load(IN+'/girl.glb'); bind=json.load(open(IN+'/girl_bind.json')); B=bind['bones']
    P,T,J,W,E,(o,R,fa)=her_hand(bind); S=dict(zip(FN,J)); Q=P@M_; NQ=normals(Q,T); print('her hand',len(P),'points',round(time.time()-T0,1),'s')
    # her own skin colour, from the hands she had (a palm is lighter and pinker)
    old='/girl_skin_color.png'; base,palm=[np.array(q) for q in bind.get('hand_skin',[0,0])]
    M={m['name']:m for m in js['meshes']}; IX=[js['nodes'][i]['name'] for i in js['skins'][0]['joints']]; more=[b+'_'+sd for b in PN for sd in 'lr' if b+'_'+sd not in IX]; IX+=more
    if 'hand_skin' not in bind:
        pr=M['girl_skin_LOD0']['primitives'][0]['attributes']; V=get(pr['POSITION']).astype(float); N=get(pr['NORMAL']); uv=get(pr['TEXCOORD_0']); im=np.asarray(Image.open(IN+old).convert('RGB'))/255.; k=np.flatnonzero((V[:,0]<-.2)&(((V-o)@R[1])>.03)); c=im[np.clip((uv[k,1]*im.shape[0]).astype(int),0,im.shape[0]-1),np.clip((uv[k,0]*im.shape[1]).astype(int),0,im.shape[1]-1)]; c=np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4); d=N[k]@R[2]; base,palm=np.median(c[d>.6],0),np.median(c[d<-.6],0); bind['hand_skin']=[base.round(4).tolist(),palm.round(4).tolist()]
    palm=palm*np.array([1.05,1.12,1.13])
    print('skin, back and palm',base.round(3),palm.round(3))
    # three sizes that share points, one sheet
    q32=(Q/1000).astype(np.float32); att=np.c_[NQ,W[:,2:].max(1)].astype(np.float32); hN,hC,hn=skin(P,S,base,palm); hC=hC*E
    lib=mo.simplifier.lib; c_=ctypes; F_,U_,Z_=c_.POINTER(c_.c_float),c_.POINTER(c_.c_uint),c_.c_size_t; lib.meshopt_simplifyWithAttributes.argtypes=[U_,U_,Z_,F_,Z_,Z_,F_,Z_,F_,Z_,c_.c_void_p,Z_,c_.c_float,c_.c_uint,F_]; lib.meshopt_simplifyWithAttributes.restype=Z_; ptr=lambda a,t:a.ctypes.data_as(t)
    def simp(T_,n,att_,wt,V_,err=.02):
        i=np.ascontiguousarray(T_.reshape(-1).astype(np.uint32)); d=np.zeros(len(i),np.uint32); wt=np.array(wt,np.float32); a_=np.ascontiguousarray(att_); v_=np.ascontiguousarray(V_)
        r=lib.meshopt_simplifyWithAttributes(ptr(d,U_),ptr(i,U_),len(i),ptr(v_,F_),len(v_),12,ptr(a_,F_),a_.shape[1]*4,ptr(wt,F_),len(wt),None,n*3,err,0,None); return d[:r].reshape(-1,3).astype(np.int64)
    L0=simp(T,3800,att,[.5,.5,.5,.1],q32); use=np.unique(L0); re=np.full(len(P),-1); re[use]=np.arange(len(use)); at=xatlas.Atlas(); at.add_mesh(q32[use],re[L0].astype(np.uint32),NQ[use].astype(np.float32)); co=xatlas.ChartOptions(); co.max_cost=9.; co.normal_seam_weight=.6; co.straightness_weight=4; po=xatlas.PackOptions(); po.resolution=1024; po.padding=5; po.bilinear=True; at.generate(co,po); vm,ix,uv=at[0]; src=use[vm]; T1=ix.astype(np.int64); H=1024; uv=uv*np.array([at.width,at.height])/max(at.width,at.height)
    print('near',len(T1),'triangles',len(src),'points',at.chart_count,'pieces of sheet, %.0f %% used'%(100*at.get_utilization(0)))
    V,N=Q[src],NQ[src]; e1,e2=V[T1[:,1]]-V[T1[:,0]],V[T1[:,2]]-V[T1[:,0]]; d1,d2=uv[T1[:,1]]-uv[T1[:,0]],uv[T1[:,2]]-uv[T1[:,0]]; s=np.sign(d1[:,0]*d2[:,1]-d1[:,1]*d2[:,0])[:,None]; TU=np.zeros_like(V); TV=np.zeros_like(V)
    for c in range(3): np.add.at(TU,T1[:,c],u((e1*d2[:,1:]-e2*d1[:,1:])*s)); np.add.at(TV,T1[:,c],u((e2*d1[:,:1]-e1*d2[:,:1])*s))
    TU=u(TU-N*(TU*N).sum(1)[:,None]); hand=np.where((np.cross(N,TU)*TV).sum(1)<0,-1.,1.)
    ti=np.full((H,H),-1,np.int32); bc=np.zeros((H,H,3),np.float32); X_=uv[T1]*H-.5
    for i in range(len(T1)):
        a,b,c=X_[i]; x0,y0=np.maximum(np.floor(X_[i].min(0)).astype(int)-1,0); x1,y1=np.minimum(np.ceil(X_[i].max(0)).astype(int)+2,H); D=(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
        if abs(D)<1e-9: continue
        X=np.arange(x0,x1)[None]; Y=np.arange(y0,y1)[:,None]; w1=((X-a[0])*(c[1]-a[1])-(Y-a[1])*(c[0]-a[0]))/D; w2=((b[0]-a[0])*(Y-a[1])-(b[1]-a[1])*(X-a[0]))/D; w0=1-w1-w2; m=(w0>=-.02)&(w1>=-.02)&(w2>=-.02)&(ti[y0:y1,x0:x1]<0); yy,xx=np.nonzero(m); ti[y0+yy,x0+xx]=i; bc[y0+yy,x0+xx]=np.stack([w0[m],w1[m],w2[m]],1)
    ys,xs=np.nonzero(ti>=0); t=ti[ys,xs]; w=bc[ys,xs]; I=lambda A:(A[T1[t]]*w[...,None]).sum(1); n_=u(I(N)); tg=I(TU); tg=u(tg-n_*(tg*n_).sum(1)[:,None]); bt=np.cross(n_,tg)*hand[T1[t,0]][:,None]
    # each texel: the sculpted surface under it (smooth, all points), then the fine folds as a slope of height
    d,j=cKDTree(Q).query(I(V),k=7,workers=-1); ww=np.where((NQ[j]*n_[:,None]).sum(2)>.2,1,1e-3)*np.exp(-(d/np.maximum(.9,d[:,3:4]))**2)+1e-9; ww/=ww.sum(1)[:,None]; nh=u((NQ[j]*ww[...,None]).sum(1)); ps=I(P[src]); _,col,_=skin(ps,S,base,palm); col=col*I(E[src])
    # directions of the sheet's axes on the source: from the change of place across the sheet
    g3=np.full((H,H,3),np.nan); g3[ys,xs]=ps; q3=np.full((H,H,3),np.nan); q3[ys,xs]=I(V); hh=np.full((H,H),np.nan); hh[ys,xs]=skin(ps,S,base,palm)[0]
    def grad(a,ax): p_,m_=np.roll(a,-1,ax),np.roll(a,1,ax); r=(p_-m_)/2; r=np.where(np.isnan(r),0,r); return r
    hx,hy=grad(hh,1)[ys,xs],grad(hh,0)[ys,xs]; mm=np.linalg.norm(grad(q3,1)[ys,xs],axis=1); mm=np.median(mm[mm>0]); print('one texel is %.2f mm'%mm); lim=lambda v:np.clip(v/mm,-.8,.8); hx,hy=lim(hx),lim(hy); sy=1. if ((np.cross(N,TU)*hand[:,None]*TV).sum(1)>0).mean()>.5 else -1.
    nn=np.stack([(nh*tg).sum(1)-hx,(nh*bt).sum(1)-sy*hy,np.maximum((nh*n_).sum(1),.12)],1); nn=u(nn)
    im=np.zeros((H,H,3)); re_=np.zeros((H,H,3)); im[ys,xs]=col; re_[ys,xs]=nn; fill=tuple(edt(ti<0,return_distances=False,return_indices=True)); Image.fromarray(srgb8(im[fill])).save(OUT+'/girl_hands_color.png'); Image.fromarray(((re_[fill]*.5+.5)*255+.5).clip(0,255).astype(np.uint8)).save(OUT+'/girl_hands_relief.png'); print('painted',round(time.time()-T0,1),'s')
    v32=(V/1000).astype(np.float32); T2=simp(T1,1000,np.c_[N,uv*2].astype(np.float32),[.4,.4,.4,.3,.3],v32,.05); far=simp(T,190,NQ.astype(np.float32),[.2]*3,q32,.2)
    parts=[('girl_hands_LOD0',src,T1,uv,hn),('girl_hands_LOD1',src,T2,uv,hn),('girl_hands_LOD2',np.arange(len(P)),far,None,None)]
    # ---- the file again, without the old hands, with the new
    w=Out(); keep=[]
    for m in js['meshes']:
        if m['name'].startswith('girl_hands'): continue
        pr=m['primitives'][0]; at_={k:get(i) for k,i in pr['attributes'].items()}; tr=get(pr['indices']).reshape(-1,3).astype(np.int64); tg_=[[get(q[k]) for k in ('POSITION','NORMAL') if k in q] for q in pr.get('targets',[])]      # her face's shapes bring their own normals (rig.py): until 2 Jan 2027 they were lost here
        if m['name'].startswith('girl_skin'):
            n0=len(tr); tr=tr[(np.abs(at_['POSITION'][:,0])<.2)[tr].all(1)]; us=np.unique(tr); rr=np.full(len(at_['POSITION']),-1); rr[us]=np.arange(len(us)); tr=rr[tr]; at_={k:v[us] for k,v in at_.items()}; tg_=[[x[us] for x in q] for q in tg_]; print(m['name'],n0,'->',len(tr),'triangles')
        keep.append((m,at_,tr,tg_))
    lines=np.clip((W[:,[k for k,b in enumerate(BN) if b in('hand','thumb_01')]].sum(1)-.5)/.4,0,1)*ss(.1,-.35,NQ[:,2]); dP=ball(P,T,J,W)@M_; dN=normals(Q+dP,T); dN=dN*np.sign((dN*NQ).sum(1))[:,None]-NQ; dN[np.linalg.norm(dN,axis=1)<.004]=0; print('ball of the thumb: %.1f mm at most, %d points'%(np.linalg.norm(dP,axis=1).max(),(np.abs(dP).max(1)>0).sum()))
    side={'l':(o,R)}; h=B['hand_r']; side['r']=(np.array(h['o']),np.stack([np.array(h[k]) for k in 'xyz']))
    WP=palm_share(P,T,J,W)
    for name,s_,tr,uv_,gl in parts:
        a={k:[] for k in ('POSITION','NORMAL','TANGENT','TEXCOORD_0','COLOR_0','JOINTS_0','WEIGHTS_0')}; TT=[]; n=0; bl=[[np.zeros((2*len(s_),3)) for _ in 'pn'] for _ in 'lr']
        for sd in 'lr':
            mir=np.array([1. if sd=='l' else -1.,1,1]); p=((Q[s_]/1000)@R+o)*mir; nn_=(NQ[s_]@R)*mir; bl['lr'.index(sd)][0][n:n+len(s_)]=((dP[s_]/1000)@R)*mir; bl['lr'.index(sd)][1][n:n+len(s_)]=(dN[s_]@R)*mir; a['POSITION'].append(p); a['NORMAL'].append(nn_); idx=[IX.index(b+'_'+sd) for b in BN+PN]; k=np.argsort(-WP[s_],1)[:,:4]; ww=np.take_along_axis(WP[s_],k,1); ww/=ww.sum(1)[:,None]; ww=np.floor(ww*65535+.5); ww[:,0]+=65535-ww.sum(1); jj=np.array(idx)[k]; jj[ww==0]=0; a['JOINTS_0'].append(jj.astype(np.uint8)); a['WEIGHTS_0'].append(ww.astype(np.uint16))
            if uv_ is not None: a['TEXCOORD_0'].append(uv_); a['TANGENT'].append(np.c_[(TU@R)*mir,hand*(1 if sd=='l' else -1)]); c=np.zeros((len(s_),4)); c[:,0]=.55*gl[s_]; c[:,3]=.5+(.5 if sd=='l' else -.5)*lines[s_]      # alpha: where the palm's painted lines go flat while she holds something (look/girl_light.gdshader shut)
            else: c=np.c_[np.sqrt(np.clip(hC[s_],0,1)),np.ones(len(s_))]
            a['COLOR_0'].append((c*255+.5).astype(np.uint8)); TT.append((tr if sd=='l' else tr[:,[0,2,1]])+n); n+=len(s_)
        a={k:np.concatenate(v) for k,v in a.items() if v}; tr=np.concatenate(TT); us=np.unique(tr); rr=np.full(n,-1); rr[us]=np.arange(len(us)); tr=rr[tr]; a={k:(v[us].astype(np.float32) if v.dtype==float else v[us]) for k,v in a.items()}; sh=[[x[us].astype(np.float32) for x in b] for b in bl] if uv_ is not None else []; keep.append((dict(name=name,weights=[0.,0.],extras=dict(targetNames=['ball_l','ball_r'])),a,tr,sh)); print(name,len(tr),'triangles',len(us),'points')
    gm=[]; stay=[i for i,n in enumerate(js['nodes']) if 'mesh' not in n]; to={i:k for k,i in enumerate(stay)}; nodes=[js['nodes'][i] for i in stay]; bones=len(js['skins'][0]['joints'])      # a mesh's node may lie before a bone's: every number follows
    for n in nodes:
        if 'children' in n: n['children']=[to[c] for c in n['children'] if c in to]
    rig_=next(n for n in nodes if n['name']=='girl_rig'); joints=[to[i] for i in js['skins'][0]['joints']]+[len(nodes)+i for i in range(len(more))]; rig_['children']=rig_['children']+joints[bones:]; nodes+=[dict(name=b) for b in more]
    ibm=np.r_[np.array(get(js['skins'][0]['inverseBindMatrices'])).reshape(-1,16),np.zeros((len(more),16),np.float32)]; new=[]; at_n={n['name']:n for n in nodes}
    for b,(p,A) in {**frames(J),**palm_frames(J)}.items():      # her finger bones go where this hand's joints are
        for sd in 'lr': m=np.array([1. if sd=='l' else -1.,1,1]); q=((p/1000)@R+o)*m; X=(A@R)*m; X[0]*=m[0]; B[b+'_'+sd]=dict(o=q.round(6).tolist(),x=X[0].round(6).tolist(),y=X[1].round(6).tolist(),z=X[2].round(6).tolist()); Z=np.eye(4); Z[:3,:3]=X; Z[3,:3]=q; at_n[b+'_'+sd]['matrix']=Z.ravel().tolist(); ibm[IX.index(b+'_'+sd)]=np.linalg.inv(Z).ravel()
    for m,a,tr,tg_ in keep:
        d={k:w.put(v.astype('<f4') if v.dtype.kind=='f' else v,34962,norm=k in('COLOR_0','WEIGHTS_0') and v.dtype.kind!='f',mm=k=='POSITION') for k,v in a.items()}; pr=dict(attributes=d,indices=w.put(tr.astype('<u4').reshape(-1),34963)); q=dict(name=m['name'],primitives=[pr])
        if tg_: pr['targets']=[dict(POSITION=w.put(x[0].astype('<f4'),34962,mm=True),**({'NORMAL':w.put(x[1].astype('<f4'),34962)} if len(x)>1 else {})) for x in tg_]; q['weights']=m['weights']; q['extras']=m['extras']
        gm.append(q); nd=dict(name=m['name'],mesh=len(gm)-1)
        if 'JOINTS_0' in a: nd['skin']=0
        new.append(nd)
    ib=w.put(ibm.astype('<f4')); rig=[i for i,n in enumerate(nodes) if n['name']=='girl_rig'][0]; js2=dict(asset=js['asset'],scene=0,scenes=[dict(nodes=[rig]+list(range(len(nodes),len(nodes)+len(new))))],nodes=nodes+new,meshes=gm,skins=[dict(joints=joints,inverseBindMatrices=ib,skeleton=rig)],accessors=w.a,bufferViews=w.v,buffers=[dict(byteLength=len(w.b))])
    assert [nodes[i]['name'] for i in js2['skins'][0]['joints']]==IX
    j_=json.dumps(js2,separators=(',',':')).encode(); j_+=b' '*(-len(j_)%4); w.b+=b'\0'*(-len(w.b)%4); open(OUT+'/girl.glb','wb').write(struct.pack('<4sII',b'glTF',2,28+len(j_)+len(w.b))+struct.pack('<I4s',len(j_),b'JSON')+j_+struct.pack('<I4s',len(w.b),b'BIN\0')+w.b)
    G,palm_=grip_record(P,T,J,W); c=her_hand(bind,1); G['thumb']['web']=thumb_skin(c[0],c[1],c[3])      # on the plainer net: its places are the ones every grip was tried with
    bind.update(hand=G,palm_skin=palm_,hand_rig=rig_record(G,J),hand_ball=ball_way(J),palm=dict(about='the bones in her palm, inside of the hand and before the first finger joints; cup: degrees each one closes about its x when the hand cups whole',bones=[b+'_'+sd for sd in 'lr' for b in PN],cup=CUP)); bind.pop('hand_scale',None)
    for s_ in 'lr': bind['room']['balls']['hand_'+s_]=[[*((np.array(q[:3])@R+o)*np.array([1. if s_=='l' else -1.,1,1])).round(4).tolist(),round(float(q[3]),4)] for q in balls(P,J)]
    json.dump(bind,open(OUT+'/girl_bind.json','w'),separators=(',',':')); print('done',round(time.time()-T0,1),'s')
if __name__=='__main__': main()
