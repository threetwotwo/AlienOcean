"""blend.py: one casting from many simple forms. Every form is a distance field; they are joined with a soft minimum, so where two meet there is a real fillet and no seam, then the surface is drawn as quads (surface nets).
x forward, y left, z up, metres. Mirror forms with abs(y)."""
import os,hashlib,tempfile,numpy as np
def smin(a,b,k): h=np.clip(.5+.5*(b-a)/k,0,1); return b+(a-b)*h-k*h*(1-h)
def smax(a,b,k): return -smin(-a,-b,k)
def rbox(q,r): q=[v+r for v in q]; return np.sqrt(sum(np.maximum(v,0)**2 for v in q))+np.minimum(np.maximum.reduce(q),0)-r      # q = |distance| - half size, along each axis
_TREE={}
def along(X,Y,Z,P):      # for each point: nearest place on the way P (piece, share of it), and the offset from there
    P=np.asarray(P,float); k=P.tobytes()
    if k not in _TREE:
        from scipy.spatial import cKDTree
        n=max(1,int(np.ceil(np.linalg.norm(np.diff(P,axis=0),axis=1).max()/.02))); t=np.linspace(0,len(P)-1,(len(P)-1)*n+1); i=np.minimum(t.astype(int),len(P)-2); f=(t-i)[:,None]; _TREE[k]=(cKDTree(P[i]+(P[i+1]-P[i])*f),t)
    T,t=_TREE[k]; S=np.broadcast(X,Y,Z).shape; Q=np.stack([np.broadcast_to(np.asarray(v,float),S).ravel() for v in (X,Y,Z)],1); near=t[T.query(Q,workers=-1)[1]]; best=np.full(len(Q),1e9); at=np.zeros(len(Q)); off=np.zeros_like(Q)
    for d in (-.51,.51):
        i=np.clip(np.floor(near+d*.5).astype(int),0,len(P)-2); u=P[i+1]-P[i]; h=np.clip(((Q-P[i])*u).sum(1)/(u*u).sum(1),0,1); q=Q-P[i]-u*h[:,None]; e=(q*q).sum(1); m=e<best; best[m]=e[m]; at[m]=(i+h)[m]; off[m]=q[m]
    return at.reshape(S),off.reshape(S+(3,))
def size_at(at,P,R): R=np.broadcast_to(R,(len(R) if np.ndim(R) else 2,)); return np.interp(at/(len(P)-1),np.linspace(0,1,len(R)),R)      # a size given at a few even places along the way
def limb(X,Y,Z,P,R):      # a round limb through the points P, its radius R at each of them
    at,q=along(X,Y,Z,P); return np.sqrt((q*q).sum(-1))-size_at(at,P,R)
def strap(X,Y,Z,P,W,H,r,out=None,grow=0.):
    """a flat limb: half as wide as W across, half as thick as H away from the origin (or along out); returns distance, place along it, across, outward"""
    P=np.asarray(P,float); at,q=along(X,Y,Z,P); T_=np.gradient(P,axis=0); T_/=np.linalg.norm(T_,axis=1)[:,None]; N=P/np.linalg.norm(P,axis=1)[:,None] if out is None else np.tile(out,(len(P),1)); N=N-T_*(N*T_).sum(1)[:,None]; N/=np.linalg.norm(N,axis=1)[:,None]; B=np.cross(T_,N); g=lambda A: np.stack([np.interp(at,np.arange(len(P)),A[:,j]) for j in range(3)],-1)
    o=(q*g(N)).sum(-1); a=(q*g(B)).sum(-1); c=(q*g(T_)).sum(-1); w=size_at(at,P,W)+grow; h=size_at(at,P,H)+grow; return rbox([np.abs(a)-w,np.abs(o)-h],np.minimum(r+grow,h*.98))+np.maximum(np.abs(c)-.004,0),at/(len(P)-1),a,o
def curve(P,n=24):      # smooth way through the points
    P=np.array(P,float); Q=np.vstack([2*P[0]-P[1],P,2*P[-1]-P[-2]]); O=[]
    for i in range(1,len(Q)-2):
        for t in np.linspace(0,1,n//(len(P)-1)+1)[:-1]: a,b,c,d=Q[i-1:i+3]; O.append(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    return np.array(O+[P[-1]])
def surface(D,lo,h):
    """quads of the surface D = 0 on a grid with corner lo and step h: one point in every cell the surface crosses, in the middle of its edge crossings"""
    D=D.astype(np.float32); S=D<0; n=np.array(D.shape); c=np.zeros(n-1,np.int8)
    for i in (0,1):
        for j in (0,1):
            for k in (0,1): c+=S[i:n[0]-1+i,j:n[1]-1+j,k:n[2]-1+k]
    C=np.argwhere((c>0)&(c<8)); idx=np.full(n-1,-1,np.int64); idx[tuple(C.T)]=np.arange(len(C)); P=np.zeros((len(C),3)); W=np.zeros(len(C)); K=[(i,j,k) for i in (0,1) for j in (0,1) for k in (0,1)]
    for a in K:
        for ax in range(3):
            if a[ax]: continue
            b=list(a); b[ax]=1; p=C+a; q=C+b; u,v=D[tuple(p.T)],D[tuple(q.T)]; m=(u<0)!=(v<0); t=np.where(m,u/np.where(m,u-v,1),0); x=np.array(a)[None]+np.eye(3)[ax][None]*t[:,None]; P+=x*m[:,None]; W+=m
    V=(C+P/W[:,None])*h+lo; F=[]
    for ax in range(3):
        o1,o2=[v for v in range(3) if v!=ax]; A=[slice(None)]*3; B=[slice(None)]*3; A[ax]=slice(0,-1); B[ax]=slice(1,None); E=np.argwhere(S[tuple(A)]!=S[tuple(B)]); E=E[(E[:,o1]>0)&(E[:,o2]>0)&(E[:,o1]<n[o1]-1)&(E[:,o2]<n[o2]-1)]; e1,e2=np.eye(3,dtype=int)[o1],np.eye(3,dtype=int)[o2]
        Q=np.stack([idx[tuple((E-d).T)] for d in (e1*0,e1,e1+e2,e2)],1); flip=S[tuple(E.T)]^(ax==1); Q[~flip]=Q[~flip][:,::-1]; F.append(Q)
    return V,np.vstack(F)
def near_surface(f,lo,hi,h,m=6):
    """the surface of the form f(X,Y,Z), the same on both sides of y = 0: one side is worked out, finely only where a grid m times coarser says it passes, and mirrored"""
    H=h*m; lo,hi=np.array(lo,float),np.array(hi,float); lo[1]=0; n=np.ceil((hi-lo)/H).astype(int)+1; C=[lo[i]+H*(np.arange(n[i])+.5) for i in range(3)]; c=f(*np.meshgrid(*C,indexing='ij')); near=np.abs(c)<H*1.5
    D=np.repeat(np.repeat(np.repeat(np.where(c<0,-H,H).astype(np.float32),m,0),m,1),m,2); I=np.argwhere(near); o=np.stack(np.meshgrid(*[np.arange(m)]*3,indexing='ij'),-1).reshape(-1,3)
    for part in np.array_split(I,max(1,len(I)//4000)):
        P=(part[:,None]*m+o[None]).reshape(-1,3); D[tuple(P.T)]=f(*(lo+h*(P+.5)).T)
    D=np.concatenate([D[:,::-1],D],1); return surface(D,lo+h*.5-np.array([0,h*n[1]*m,0]),h)
def near_surface_whole(f,lo,hi,h,m=5):
    """the surface of the form f(X,Y,Z), worked out finely only where a grid m times coarser says it passes"""
    H=h*m; n=np.ceil((hi-lo)/H).astype(int)+1; C=[lo[i]+H*np.arange(n[i]) for i in range(3)]; c=f(*np.meshgrid(*C,indexing='ij')); near=np.abs(c)<H*1.8
    N=n*m; D=np.repeat(np.repeat(np.repeat(np.where(c<0,-H,H).astype(np.float32),m,0),m,1),m,2); I=np.argwhere(near); o=np.stack(np.meshgrid(*[np.arange(m)]*3,indexing='ij'),-1).reshape(-1,3)
    for part in np.array_split(I,max(1,len(I)//4000)):
        P=(part[:,None]*m+o[None]).reshape(-1,3); D[tuple(P.T)]=f(*(lo-H*.4+0*lo+P*h).T)
    return surface(D,lo-H*.4,h)
def settle(f,V,F,h,rounds=4,half=True):
    """after Atlas's tools/atlas/field.py: each point goes exactly onto the form, and between, the points spread evenly along it, so that an edge runs as a line and not as a saw"""
    E=np.vstack([F[:,[0,1]],F[:,[1,2]],F[:,[2,3]],F[:,[3,0]]]); E=np.unique(np.sort(E,1),axis=0); n=len(V); deg=np.bincount(E.ravel(),minlength=n).astype(float); mid=(np.abs(V[:,1])<h*.01) if half else np.zeros(n,bool)
    for k in range(rounds+2):
        d=f(*V.T); e=h*.25; g=np.stack([f(*(V+a).T)-f(*(V-a).T) for a in np.eye(3)*e],1)/(2*e); st=(d/np.maximum((g*g).sum(1),.2))[:,None]*g; V=V-st*np.minimum(1,h*.6/np.maximum(np.linalg.norm(st,axis=1),1e-9))[:,None]
        if k<rounds: c=np.stack([np.bincount(E[:,0],V[E[:,1],j],n)+np.bincount(E[:,1],V[E[:,0],j],n) for j in range(3)],1); V=V+.6*(c/np.maximum(deg,1)[:,None]-V)
        V[mid,1]=0.
    return V
def made(forms,name,files,lo,hi,step,half=True):
    """the surface of forms[name], worked out once for each state of the files it is written in"""
    here=os.path.dirname(os.path.abspath(__file__)); k=hashlib.md5(b''.join(open(os.path.join(here,f),'rb').read() for f in files)).hexdigest()[:12]; f=os.path.join(tempfile.gettempdir(),f'sub03_{name}_{step}_{os.environ.get('FRONT','A')}_{k}.npz')
    if os.path.exists(f): q=np.load(f); return q['V'],q['F']
    lo,hi=np.array(lo,float),np.array(hi,float); g=forms[name]
    V,F=(near_surface if half else near_surface_whole)(g,lo,hi,step,m=6); V=settle(g,V,F,step,half=half); np.savez(f+f'.{os.getpid()}.npz',V=V,F=F); os.replace(f+f'.{os.getpid()}.npz',f); return V,F
def normals(f,V,e=.004):
    N=np.stack([f(*(V+e*a).T)-f(*(V-e*a).T) for a in np.eye(3)],1); return N/np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-9)
