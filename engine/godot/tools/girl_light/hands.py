"""Her hands (26 Dec 2026): python hands.py LIGHT_DIR [OUT_DIR]   (numpy, scipy, xatlas, meshoptimizer, pillow; 25 s)
Takes the finished girl.glb and girl_bind.json, takes the old hands out of the skin and puts these in as parts of their own (girl_hands_LOD0..2, one sheet of 1024 for both).
Run it again after every new face or suit: it changes nothing else.

The shape is a sculpted hand by Nanoglyph (hand_source.npz, sketchfab.com/3d-models/acdc0137ee6246ffbdebb88b69c6fff7, given as CC0 "if you attach it to a character";
page licence CC BY 4.0, so named in assets/girl/light/CREDITS.md). It is laid on HER joints by a thin plate through measured points of both hands: bone lengths, palm and
wrist stay hers, the fingers become a child's: as thick as the sculpted ones but shorter, round at the tip. Before it her hand was the base body's, blown up by 1.24:
fingers like cones, a crumpled thumb, no knuckles.
All lengths in mm; hand frame = x towards the thumb, y along the hand, z out of its back."""
import sys,json,struct,os,time,ctypes,numpy as np
from scipy.spatial import cKDTree
import scipy.sparse as sp
T0=time.time(); HERE=os.path.dirname(os.path.abspath(__file__)); u=lambda v:v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-12)
def ss(a,b,x): t=np.clip((np.asarray(x,float)-a)/(b-a),0,1); return t*t*(3-2*t)
FN=('index','middle','ring','pinky','thumb')
#          knuckle        middle joint   last joint     tip      of the sculpted hand
SRC=dict(index=((95,-33),(143,-33.5),(167.4,-35.2),(191.2,-37.7)),middle=((97,-4.6),(150,-3.3),(180,-2.9),(204.7,-2.2)),ring=((92,15),(141,21.2),(166,23.8),(189,26)),
 pinky=((87,28.5),(122,37),(142,40.8),(161,44.6)),thumb=((42,-42),(69,-61.5),(96.6,-78.5),(120.5,-94.5)))
TIP=dict(index=24.8,middle=25.2,ring=24.6,pinky=19.4,thumb=25.5); K=dict(index=1.,middle=1.02,ring=.99,pinky=.96,thumb=1.)      # a child's fingers are short past the last joint
# half width, from the joint to the back, from the joint to the palm side: at the knuckle, the two joints, and near the tip
RAD=dict(f=((None,12.6,14.6),(12.0,9.8,12.0),(10.8,8.4,10.8),(9.3,7.0,9.2)),thumb=((None,14.,17.5),(14.2,12.4,14.4),(12.6,10.2,12.4),(10.8,7.8,10.2)))
SOFT=6.0      # mm: what is smaller than this in the sculpture (tendons, bony knuckles, sinews: a grown-up's hand) goes; Gary, 26 Dec: "Her hands look too old"
WEB=(((117.5,-19.),('index','middle'),17.5),((115,6.5),('middle','ring'),17.5),((109.5,27.0),('ring','pinky'),10.))
TURN=dict(index=-9,middle=-9,ring=-22,pinky=-35,thumb=15)      # so far each fingertip of the sculpted hand is turned about itself (read off the rim of its nail)
NAIL=dict(index=(4.75,11.3),middle=(4.85,12.3),ring=(4.6,12.1),pinky=(3.9,11.2),thumb=(6.7,11.9))      # half width and root of that nail, mm from the tip
BACK=np.array([0,0,1.]); THUMB_BACK=u(np.array([-.37,-.70,.58]))

# ------------------------------------------------------------------ shape
def back_of(f,a,k=1.):      # which way the back of the finger looks, square to its axis a
    b=THUMB_BACK if f=='thumb' else BACK; b=u(b-a*(b@a)); t=np.radians(TURN[f]*k); return b*np.cos(t)+np.cross(a,b)*np.sin(t)
def her_joints(B):
    h=B['hand_l']; o=np.array(h['o']); R=np.stack([np.array(h[k]) for k in 'xyz']); J={}
    for f in FN:
        b=[B['%s_0%d_l'%(f,j)] for j in (1,2,3)]; p=[(R@(np.array(q['o'])-o))*1000 for q in b]; ax=[R@np.array(q['y']) for q in b]; up=[-(R@np.array(q['z'])) for q in b]; J[f]=(np.array(p+[p[2]+ax[2]*TIP[f]]),ax,up)
    return o,R,J
def src_joints(P):
    J={}
    for f in FN:
        q=np.array(SRC[f],float); z=[]
        for i in range(4):
            a=u(q[min(i+1,3)]-q[max(i-1,0)]); k=(abs((P[:,:2]-q[i])@a)<2.)&(abs((P[:,:2]-q[i])@np.array([-a[1],a[0]]))<(6. if i<3 else 8.)); z.append((P[k,2].min()+P[k,2].max())/2 if k.any() else z[-1])
        J[f]=np.c_[q,z]
    return J
def controls(P,B):
    S=src_joints(P); o,R,T=her_joints(B); A,G=[],[]; add=lambda a,b:(A.append(np.asarray(a,float)),G.append(np.asarray(b,float)))
    for f in FN:
        s=S[f]; p,ax,up=T[f]; r=RAD['thumb' if f=='thumb' else 'f']
        for i in range(4):
            sa=u(s[min(i+1,3)]-s[max(i-1,0)]) if i<3 else u(s[3]-s[2]); ta=u(ax[max(i-1,0)]+ax[min(i,2)]) if i<3 else ax[2]; sd=back_of(f,sa,(0,.5,1,1)[i]); td=up[min(i,2)]; td=u(td-ta*(td@ta)); sl,tl=np.cross(sa,sd),np.cross(ta,td)
            c,ct=(s[i],p[i]) if i<3 else (s[2]+(s[3]-s[2])*.7,p[2]+(p[3]-p[2])*.7)
            if i==0 and f=='thumb': add(c,ct); continue
            d=P-c; t=d@sa; k=(abs(t)<1.6)&(np.linalg.norm(d-np.outer(t,sa),axis=1)<(40. if i==0 else 15.)); x,z=d[k]@sl,d[k]@sd; hw,bk,pa=[None if q is None else q*K[f] for q in r[i]]
            if i==0: m=abs(x)<4; add(c+sd*z[m].max(),ct+td*bk); add(c+sd*z[m].min(),ct-td*pa); continue
            zc=(z.max()+z.min())/2; mid=(bk-pa)/2; add(c+sd*z.max(),ct+td*bk); add(c+sd*z.min(),ct-td*pa); add(c+sl*x.max()+sd*zc,ct+tl*hw+td*mid); add(c+sl*x.min()+sd*zc,ct-tl*hw+td*mid)
            if i==3: t=(P-s[2])@sa; near=np.flatnonzero(np.linalg.norm(P-s[2]-np.outer(t,sa),axis=1)<9); add(P[near[t[near].argmax()]],p[3]-td*1.2)
        if f!='thumb':      # between knuckle and middle joint a child's finger is at its fullest: no waist there, or the joint looks bony
            for i,g,hw,bk,pa in ((0,.62,12.7,10.6,12.9),(1,.5,11.7,9.3,11.8)):
                c,ct=s[i]+(s[i+1]-s[i])*g,p[i]+(p[i+1]-p[i])*g; sa,ta=u(s[i+1]-s[i]),ax[i]; sd=back_of(f,sa,(.35,.75)[i]); td=u(up[i]-ta*(up[i]@ta)); sl,tl=np.cross(sa,sd),np.cross(ta,td); d=P-c; t=d@sa; k=(abs(t)<1.6)&(np.linalg.norm(d-np.outer(t,sa),axis=1)<15.); x,z=d[k]@sl,d[k]@sd; hw,bk,pa=hw*K[f],bk*K[f],pa*K[f]; zc=(z.max()+z.min())/2; mid=(bk-pa)/2
                add(c+sd*z.max(),ct+td*bk); add(c+sd*z.min(),ct-td*pa); add(c+sl*x.max()+sd*zc,ct+tl*hw+td*mid); add(c+sl*x.min()+sd*zc,ct-tl*hw+td*mid)
    for (x,y),(a,b),far in WEB:
        k=np.hypot(P[:,0]-x,P[:,1]-y)<3.5; add((x,y,(P[k,2].max()+P[k,2].min())/2),(T[a][0][0]+T[b][0][0])/2+(T[a][1][0]+T[b][1][0])/2*far-(T[a][2][0]+T[b][2][0]))
    def at(x,y,s,r=2.5): k=(np.hypot(P[:,0]-x,P[:,1]-y)<r)&(P[:,2]*s>0); return x,y,P[k,2].max() if s>0 else P[k,2].min()
    def edge(x,s,lim=-1e9): k=np.flatnonzero((abs(P[:,0]-x)<1.3)&(P[:,1]>lim)); return P[k[(P[k,1]*s).argmax()]]
    for a,b in ((at(55,-8,1),(6,58,18.5)),(at(55,-8,-1),(5,58,-15)),(at(55,18,-1),(-23,52,-20)),(at(55,18,1),(-20,54,15.5)),(at(40,-35,-1,4),(28,38,-25)),(at(48,-30,1,4),(27,48,12)),
        (edge(35,1),(-31,30,-1)),(edge(60,1),(-38,56,-2)),(edge(88,1),(-43.5,86,-7)),(edge(100,-1,-55),(46.5,113,-8)),(edge(88,-1,-60),(45,97,-9))): add(a,b)
    k=np.hypot(P[:,0]-79,P[:,1]+50)<3.5; add((79,-51,(P[k,2].min()+P[k,2].max())/2),(47.,80,-16))
    fa=R@u(o-np.array(B['lowerarm_l']['o'])); ex=u(np.array([1.,0,0])-fa*fa[0]); ez=np.cross(ex,fa); ez*=np.sign(ez[2])      # the wrist: round, 46 by 37 mm, where the cuff lies on it
    for x,h in ((10,-1.),(-14,-24.),(-36,-46.)):
        k=abs(P[:,0]-max(x,2))<1.5; hi,lo=P[k].max(0),P[k].min(0); c,q=(hi+lo)/2,(hi-lo)/2
        for a in np.radians(np.arange(0,360,45)): add((x,c[1]-q[1]*np.cos(a),c[2]+q[2]*np.sin(a)),fa*h+ex*(7.4+23.2*np.cos(a))+ez*(-.6+18.4*np.sin(a)))
    return np.array(A),np.array(G),S
def plate(A,G,reg=.15):
    n=len(A); M=np.zeros((n+4,n+4)); M[:n,:n]=np.linalg.norm(A[:,None]-A[None],axis=2)-np.eye(n)*reg; M[:n,n:]=np.c_[np.ones(n),A]; M[n:,:n]=M[:n,n:].T; w=np.linalg.solve(M,np.r_[G,np.zeros((4,3))])
    return lambda X:np.concatenate([np.linalg.norm(x[:,None]-A[None],axis=2)@w[:n]+np.c_[np.ones(len(x)),x]@w[n:] for x in np.array_split(X,1+len(X)//4000)])
def sleeve(P,T):      # the source ends at the wrist: its open edge goes on 40 mm into the sleeve
    d={}; 
    for t in T.tolist():
        for a,b in ((t[0],t[1]),(t[1],t[2]),(t[2],t[0])): d[(a,b)]=1
    nx={a:b for a,b in d if (b,a) not in d}; r=[next(iter(nx))]
    while nx[r[-1]]!=r[0]: r.append(nx[r[-1]])
    r=np.array(r); V,F,prev,n=[P],[T],r,len(P); j=np.roll(np.arange(len(r)),-1)
    for s in range(1,6): c=P[r].copy(); c[:,0]=P[r,0].mean()-8*s; i=np.arange(len(r))+n; n+=len(r); V.append(c); F+= [np.c_[prev[j],prev,i],np.c_[prev[j],i,i[j]]]; prev=i
    return np.vstack(V),np.vstack(F)
def soften(Q,T,mm):
    """the same hand under a child's padding: small forms go, thickness stays (what the smoothing took is given back, itself smoothed)"""
    from scipy.sparse.linalg import splu
    n=len(Q); e=np.unique(np.sort(np.r_[T[:,[0,1]],T[:,[1,2]],T[:,[2,0]]],1),axis=0); a,b=e.T; l=np.linalg.norm(Q[a]-Q[b],axis=1); w=1/np.maximum(l,.3); A=sp.coo_matrix((np.r_[w,w],(np.r_[a,b],np.r_[b,a])),(n,n)).tocsr(); d=np.asarray(A.sum(1)).ravel()
    m=np.bincount(np.r_[a,b],np.r_[l*l*w,l*l*w],n); L=sp.diags(d)-A; M=sp.diags(m/4); f=splu((M+mm*mm/2*L/1.).tocsc()); g=lambda X:f.solve(np.asarray(M@X)); S1=g(Q); S2=S1+g(Q-S1); return S2+.8*g(Q-S2)
def normals(V,T): c=np.cross(V[T[:,1]]-V[T[:,0]],V[T[:,2]]-V[T[:,0]]); N=np.zeros_like(V); [np.add.at(N,T[:,i],c) for i in range(3)]; return u(N)

# ------------------------------------------------------------------ where a point of the source lies on its finger
def along(P,S):
    """for every finger: way along it in mm from the knuckle, its three joints' places on that way, distance from its line, angle round it (0 = back, pi = palm side), side offset"""
    out={}
    for f in FN:
        s=S[f]; L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(s,axis=0),axis=1))]; best=np.full(len(P),1e9); t_=np.zeros(len(P)); ang=np.zeros(len(P)); la=np.zeros(len(P))
        for i in range(3):
            a=u(s[i+1]-s[i]); q=(P-s[i])@a; t=np.clip(q,-60. if i==0 else 0,L[i+1]-L[i]+(30 if i==2 else 0)); d=P-s[i]-np.outer(t,a); r=np.linalg.norm(d,axis=1); k=r<best; up=back_of(f,a,(.25,.75,1)[i]); sd=np.cross(a,up); best[k]=r[k]; t_[k]=L[i]+t[k]; la[k]=(d@sd)[k]; ang[k]=np.arctan2(d@sd,d@up)[k]
        out[f]=dict(t=t_,L=L,r=best,a=ang,s=la)
    return out
BN=['hand','lowerarm_tw3']+['%s_0%d'%(f,j) for f in FN for j in (1,2,3)]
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

# ------------------------------------------------------------------ paint and fine relief, as functions of the place on the source
PALM=[[(75,-44),(67,-34),(56,-24),(40,-17),(22,-16)],[(88,-47),(82,-30),(70,-10),(58,8),(50,20)],[(108,-20),(98,-8),(91,8),(88,22),(84,33)]]      # round the thumb, the middle of the palm, under the fingers
def line_dist(p,pts):
    from scipy.interpolate import splprep,splev
    c=np.array(splev(np.linspace(0,1,160),splprep(np.array(pts,float).T,s=0)[0])).T; d,i=cKDTree(c).query(p[:,:2]); return d,i/159.
def skin(P,S,base,palm):
    """height in mm (minus = a fold) and linear colour"""
    D=along(P,S); h=np.zeros(len(P)); C=np.tile(base,(len(P),1)); g=lambda x,s:np.exp(-(x/s)**2); red=np.zeros(len(P)); dark=np.zeros(len(P)); nail=np.zeros(len(P)); moon=nail.copy(); edge=nail.copy(); rmin=np.stack([D[f]['r'] for f in FN]).min(0)
    N_up=ss(-3,4,P[:,2]); pf=1-N_up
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
        e=L[3]-t; hw,hl=NAIL[f]; hw*=.90; hl=hl*.92/2+.1; q=(np.abs((e-hl+.1)/hl)**2.8+np.abs(d['s']/hw)**2.8)**(1/2.8); m=on*ss(1.06,.98,q)*(a<1.7); nail=np.maximum(nail,m); moon=np.maximum(moon,m*ss(hl*2-2.6,hl*2-1.4,e+.10*d['s']**2)); edge=np.maximum(edge,m*ss(1.15,.6,e-.015*d['s']**2))
        w=on*(a<1.6)*g(q-1.05,.05); h-=.10*w; dark+=.20*w; red+=.4*on*(a<1.6)*g(q-1.2,.15)
    for f in FN[:4]: q=np.hypot(P[:,0]-S[f][0,0],P[:,1]-S[f][0,1]); w=N_up*g(q,5.); h-=.45*w; red+=.2*N_up*g(q,9.)      # a dimple where a grown-up has a knuckle; round, from its own middle, so no seam between two fingers
    for i,(pts,am) in enumerate(zip(PALM,(.20,.0,.13))): d,s=line_dist(P,pts); w=ss(3,-3,P[:,2])*g(d,.85)*ss(0,.16,s)*ss(1,.80,s)*(rmin<60); h-=am*w; dark+=(.20 if am else 0)*w; h+=.10*ss(3,-3,P[:,2])*g(d-2.4,1.6)*ss(0,.2,s)*ss(1,.8,s)
    C=C*(1-pf[:,None])+palm*pf[:,None]; cheeks=ss(3,-3,P[:,2])*(g(np.hypot(P[:,0]-48,P[:,1]+38),17)+.8*g(np.hypot(P[:,0]-50,P[:,1]-24),17)+.7*g(P[:,0]-101,7)*(np.abs(P[:,1]+2)<42)); red+=.45*cheeks
    C=C*(1+np.clip(red,0,1)[:,None]*np.array([.03,-.17,-.16])); C*=1-np.clip(dark,0,1)[:,None]*np.array([.16,.30,.32])
    nc=np.array([.80,.40,.31]); mc=np.array([.88,.60,.50]); ec=np.array([.90,.74,.62]); 
    for m,c,k in ((nail,nc,.85),(moon,mc,.40),(edge,ec,.35)): C=C*(1-k*m[:,None])+c*k*m[:,None]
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
    IN=sys.argv[1]; OUT=sys.argv[2] if len(sys.argv)>2 else IN; os.makedirs(OUT,exist_ok=True); js,get=load(IN+'/girl.glb'); bind=json.load(open(IN+'/girl_bind.json')); B=bind['bones']; z=np.load(HERE+'/hand_source.npz')
    P0=z['P'].astype(float); A,G,S=controls(P0,B); P,T=sleeve(P0,z['T'].astype(np.int64)); f=plate(A,G); Q=soften(f(P),T,SOFT); o,R,J=her_joints(B); fa=R@u(o-np.array(B['lowerarm_l']['o'])); W=weights(P,T,S,Q,fa); NQ=normals(Q,T); print('laid on her joints, points missed by',round(float(np.abs(f(A)-G).max()),2),'mm',round(time.time()-T0,1),'s')
    # her own skin colour, from the hands she had (a palm is lighter and pinker)
    old='/girl_skin_color.png'; base,palm=[np.array(q) for q in bind.get('hand_skin',[0,0])]
    M={m['name']:m for m in js['meshes']}; IX=[js['nodes'][i]['name'] for i in js['skins'][0]['joints']]
    if 'hand_skin' not in bind:
        pr=M['girl_skin_LOD0']['primitives'][0]['attributes']; V=get(pr['POSITION']).astype(float); N=get(pr['NORMAL']); uv=get(pr['TEXCOORD_0']); im=np.asarray(Image.open(IN+old).convert('RGB'))/255.; k=np.flatnonzero((V[:,0]<-.2)&(((V-o)@R[1])>.03)); c=im[np.clip((uv[k,1]*im.shape[0]).astype(int),0,im.shape[0]-1),np.clip((uv[k,0]*im.shape[1]).astype(int),0,im.shape[1]-1)]; c=np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4); d=N[k]@R[2]; base,palm=np.median(c[d>.6],0),np.median(c[d<-.6],0); bind['hand_skin']=[base.round(4).tolist(),palm.round(4).tolist()]
    palm=palm*np.array([1.05,1.12,1.13])
    print('skin, back and palm',base.round(3),palm.round(3))
    # three sizes that share points, one sheet
    q32=(Q/1000).astype(np.float32); att=np.c_[NQ,W[:,2:].max(1)].astype(np.float32); hN,hC,hn=skin(P,S,base,palm); 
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
    d,j=cKDTree(Q).query(I(V),k=7,workers=-1); ww=np.where((NQ[j]*n_[:,None]).sum(2)>.2,1,1e-3)*np.exp(-(d/np.maximum(.9,d[:,3:4]))**2)+1e-9; ww/=ww.sum(1)[:,None]; nh=u((NQ[j]*ww[...,None]).sum(1)); ps=I(P[src]); _,col,_=skin(ps,S,base,palm)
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
        pr=m['primitives'][0]; at_={k:get(i) for k,i in pr['attributes'].items()}; tr=get(pr['indices']).reshape(-1,3).astype(np.int64); tg_=[get(q['POSITION']) for q in pr.get('targets',[])]
        if m['name'].startswith('girl_skin'):
            n0=len(tr); tr=tr[(np.abs(at_['POSITION'][:,0])<.2)[tr].all(1)]; us=np.unique(tr); rr=np.full(len(at_['POSITION']),-1); rr[us]=np.arange(len(us)); tr=rr[tr]; at_={k:v[us] for k,v in at_.items()}; tg_=[q[us] for q in tg_]; print(m['name'],n0,'->',len(tr),'triangles')
        keep.append((m,at_,tr,tg_))
    side={'l':(o,R)}; h=B['hand_r']; side['r']=(np.array(h['o']),np.stack([np.array(h[k]) for k in 'xyz']))
    for name,s_,tr,uv_,gl in parts:
        a={k:[] for k in ('POSITION','NORMAL','TANGENT','TEXCOORD_0','COLOR_0','JOINTS_0','WEIGHTS_0')}; TT=[]; n=0
        for sd in 'lr':
            mir=np.array([1. if sd=='l' else -1.,1,1]); p=((Q[s_]/1000)@R+o)*mir; nn_=(NQ[s_]@R)*mir; a['POSITION'].append(p); a['NORMAL'].append(nn_); idx=[IX.index(b+'_'+sd) for b in BN]; k=np.argsort(-W[s_],1)[:,:4]; ww=np.take_along_axis(W[s_],k,1); ww/=ww.sum(1)[:,None]; ww=np.floor(ww*65535+.5); ww[:,0]+=65535-ww.sum(1); jj=np.array(idx)[k]; jj[ww==0]=0; a['JOINTS_0'].append(jj.astype(np.uint8)); a['WEIGHTS_0'].append(ww.astype(np.uint16))
            if uv_ is not None: a['TEXCOORD_0'].append(uv_); a['TANGENT'].append(np.c_[(TU@R)*mir,-hand*(1 if sd=='l' else -1)]); c=np.zeros((len(s_),4)); c[:,0]=.55*gl[s_]; c[:,3]=1
            else: c=np.c_[np.sqrt(np.clip(hC[s_],0,1)),np.ones(len(s_))]
            a['COLOR_0'].append((c*255+.5).astype(np.uint8)); TT.append((tr if sd=='l' else tr[:,[0,2,1]])+n); n+=len(s_)
        a={k:np.concatenate(v) for k,v in a.items() if v}; tr=np.concatenate(TT); us=np.unique(tr); rr=np.full(n,-1); rr[us]=np.arange(len(us)); tr=rr[tr]; a={k:(v[us].astype(np.float32) if v.dtype==float else v[us]) for k,v in a.items()}; keep.append((dict(name=name),a,tr,[])); print(name,len(tr),'triangles',len(us),'points')
    # which way round the triangles go is the file's own habit: the same as her face's
    gm=[]; nodes=[n for n in js['nodes'] if 'mesh' not in n]; bones=len(js['skins'][0]['joints'])
    ibm=get(js['skins'][0]['inverseBindMatrices']); new=[]
    for m,a,tr,tg_ in keep:
        d={k:w.put(v.astype('<f4') if v.dtype.kind=='f' else v,34962,norm=k in('COLOR_0','WEIGHTS_0') and v.dtype.kind!='f',mm=k=='POSITION') for k,v in a.items()}; pr=dict(attributes=d,indices=w.put(tr.astype('<u4').reshape(-1),34963)); q=dict(name=m['name'],primitives=[pr])
        if tg_: pr['targets']=[dict(POSITION=w.put(x.astype('<f4'),34962,mm=True)) for x in tg_]; q['weights']=m['weights']; q['extras']=m['extras']
        gm.append(q); nd=dict(name=m['name'],mesh=len(gm)-1)
        if 'JOINTS_0' in a: nd['skin']=0
        new.append(nd)
    ib=w.put(ibm.astype('<f4')); rig=[i for i,n in enumerate(nodes) if n['name']=='girl_rig'][0]; js2=dict(asset=js['asset'],scene=0,scenes=[dict(nodes=[rig]+list(range(len(nodes),len(nodes)+len(new))))],nodes=nodes+new,meshes=gm,skins=[dict(joints=js['skins'][0]['joints'],inverseBindMatrices=ib,skeleton=rig)],accessors=w.a,bufferViews=w.v,buffers=[dict(byteLength=len(w.b))])
    assert [nodes[i]['name'] for i in js2['skins'][0]['joints']]==IX
    j_=json.dumps(js2,separators=(',',':')).encode(); j_+=b' '*(-len(j_)%4); w.b+=b'\0'*(-len(w.b)%4); open(OUT+'/girl.glb','wb').write(struct.pack('<4sII',b'glTF',2,28+len(j_)+len(w.b))+struct.pack('<I4s',len(j_),b'JSON')+j_+struct.pack('<I4s',len(w.b),b'BIN\0')+w.b)
    # what a grip must know: where her finger joints lie in the hand and how thick the skin is round them (palm side, back), in metres
    H_={}
    for f_ in FN: p,ax,up=J[f_]; r=RAD['thumb' if f_=='thumb' else 'f']; H_[f_]=dict(p=(p/1000).round(5).tolist(),palm=[round(r[i][2]*K[f_]/1000,5) for i in range(4)],back=[round(r[i][1]*K[f_]/1000,5) for i in range(4)],half=[round((r[i][0] or r[1][0]*1.08)*K[f_]/1000,5) for i in range(4)])
    bind['hand']=H_; json.dump(bind,open(OUT+'/girl_bind.json','w'),separators=(',',':')); print('done',round(time.time()-T0,1),'s')
if __name__=='__main__': main()
