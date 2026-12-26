"""blend.py: one casting from many simple forms. Every form is a distance field; they are joined with a soft minimum, so where two meet there is a real fillet and no seam, then the surface is drawn as quads (surface nets).
x forward, y left, z up, metres. Mirror forms with abs(y)."""
import os,hashlib,tempfile,numpy as np
def smin(a,b,k): h=np.clip(.5+.5*(b-a)/k,0,1); return b+(a-b)*h-k*h*(1-h)
def smax(a,b,k): return -smin(-a,-b,k)
def rbox(q,r): q=[v+r for v in q]; return np.sqrt(sum(np.maximum(v,0)**2 for v in q))+np.minimum(np.maximum.reduce(q),0)-r      # q = |distance| - half size, along each axis
def limb(X,Y,Z,P,R):      # a round limb through the points P, its radius R at each of them
    P=np.array(P,float); d=None
    for a,b,ra,rb in zip(P[:-1],P[1:],R[:-1],R[1:]):
        ab=b-a; t=np.clip(((X-a[0])*ab[0]+(Y-a[1])*ab[1]+(Z-a[2])*ab[2])/(ab@ab),0,1); q=np.sqrt((X-a[0]-t*ab[0])**2+(Y-a[1]-t*ab[1])**2+(Z-a[2]-t*ab[2])**2)-(ra+(rb-ra)*t); d=q if d is None else np.minimum(d,q)
    return d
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
def near_surface(f,lo,hi,h,m=5):
    """the surface of the form f(X,Y,Z), worked out finely only where a grid m times coarser says it passes"""
    H=h*m; n=np.ceil((hi-lo)/H).astype(int)+1; C=[lo[i]+H*np.arange(n[i]) for i in range(3)]; c=f(*np.meshgrid(*C,indexing='ij')); near=np.abs(c)<H*1.8
    N=n*m; D=np.repeat(np.repeat(np.repeat(np.where(c<0,-H,H).astype(np.float32),m,0),m,1),m,2); I=np.argwhere(near); o=np.stack(np.meshgrid(*[np.arange(m)]*3,indexing='ij'),-1).reshape(-1,3)
    for part in np.array_split(I,max(1,len(I)//4000)):
        P=(part[:,None]*m+o[None]).reshape(-1,3); D[tuple(P.T)]=f(*(lo-H*.4+0*lo+P*h).T)
    return surface(D,lo-H*.4,h)
def made(forms,name,files,lo,hi,step):
    """the surface of forms[name], worked out once for each state of the files it is written in"""
    here=os.path.dirname(os.path.abspath(__file__)); k=hashlib.md5(b''.join(open(os.path.join(here,f),'rb').read() for f in files)).hexdigest()[:12]; f=os.path.join(tempfile.gettempdir(),f'sub03_{name}_{step}_{k}.npz')
    if os.path.exists(f): q=np.load(f); return q['V'],q['F']
    V,F=near_surface(forms[name],np.array(lo,float),np.array(hi,float),step,m=6); np.savez(f+f'.{os.getpid()}.npz',V=V,F=F); os.replace(f+f'.{os.getpid()}.npz',f); return V,F
def normals(f,V,e=.004):
    N=np.stack([f(*(V+e*a).T)-f(*(V-e*a).T) for a in np.eye(3)],1); return N/np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-9)
