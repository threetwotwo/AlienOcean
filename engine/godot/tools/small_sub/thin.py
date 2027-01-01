"""thin.py: a form in fewer triangles (meshoptimizer 0.2x, `uv pip install meshoptimizer`). Blender's Decimate folds the edges of thin plates over (69 faces inside out, 29 mm off, on a cover); this one keeps every face the right way round
and spends its triangles where the light bends. Every point stays one of the fine form's own points, so it lies exactly on it."""
import ctypes as C, numpy as np
from meshoptimizer._loader import lib
_f=lib.meshopt_simplifyWithAttributes; P_=C.POINTER; _z=C.c_size_t
_a=[P_(C.c_uint),P_(C.c_uint),_z,P_(C.c_float),_z,_z,P_(C.c_float),_z,P_(C.c_float),_z,P_(C.c_ubyte),_z,C.c_float,C.c_uint,P_(C.c_float)]
def thin(V,F,N,count,bend=.05):
    """V points, F triangles or quads, N normals at the points, count triangles wanted -> points, triangles, normals, how far off (m)"""
    F=np.asarray(F); F=np.vstack([F[:,[0,1,2]],F[:,[0,2,3]]]) if F.shape[1]==4 else F; c=V.mean(0); X=np.ascontiguousarray(V-c,np.float32); I=np.ascontiguousarray(F,np.uint32).ravel(); A=np.ascontiguousarray(N,np.float32); w=np.full(3,bend,np.float32); D=np.zeros(I.size,np.uint32); e=C.c_float(0); p=lambda a,t: a.ctypes.data_as(P_(t))
    a=lambda T: np.linalg.norm(np.cross(V[T[:,1]]-V[T[:,0]],V[T[:,2]]-V[T[:,0]]),axis=1).sum(); a0=a(F); old=_f.argtypes,_f.restype; _f.argtypes,_f.restype=_a,_z
    for far in (1.,.05,.03,.02,.01,.006,.003):      # where an edge can't be thinned any more it would eat the middle of the plate instead: then it stops earlier, with more triangles than asked for
        k=_f(p(D,C.c_uint),p(I,C.c_uint),I.size,p(X,C.c_float),len(X),12,p(A,C.c_float),12,p(w,C.c_float),3,None,int(count)*3,far,0,C.byref(e)); left=a(D[:k].reshape(-1,3))/a0
        if abs(left-1)<.03: break
    _f.argtypes,_f.restype=old; assert abs(left-1)<.03,f'thinning tore the form: {left:.2f} of its skin left'
    u,G=np.unique(D[:k],return_inverse=True); return V[u],G.reshape(-1,3),N[u],e.value*np.ptp(X,axis=0).max()
def trim(F,rounds=6):
    """what is left of a form after its hidden part was cut off: its ragged edge loses the triangles that hang on by one side, and points where two edges only touch"""
    for _ in range(rounds):
        E=np.sort(np.stack([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]],1),2).reshape(-1,2); _,i,c=np.unique(E,axis=0,return_inverse=True,return_counts=True); one=(c[i.reshape(-1)]==1); n=one.reshape(-1,3).sum(1); v=np.bincount(E[one].ravel(),minlength=F.max()+1); bad=(n>=2)|(((v[F]>2)).any(1)&(n>=1))
        if not bad.any(): break
        F=F[~bad]
    return F

def even(V,F,field,most,rounds=12):
    """no edge longer than `most` m: a long one is halved, both triangles at it alike, and its middle is laid onto the form. thin() leaves long narrow triangles where the form is nearly flat; light and shade worked out at their three far points
    lie across them as dark creases (the back of the displays, 29 Dec 2026). -> points, triangles, and the way out of the form at each point"""
    V=np.asarray(V,float); F=np.asarray(F); grad=lambda P: np.stack([field(*(P+a).T)-field(*(P-a).T) for a in np.eye(3)*.001],1)/.002
    for _ in range(rounds):
        E=np.sort(np.stack([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]],1),2); u,i=np.unique(E.reshape(-1,2),axis=0,return_inverse=True); i=i.reshape(-1,3); long_=np.linalg.norm(V[u[:,0]]-V[u[:,1]],axis=1)>most
        if not long_.any(): break
        M=(V[u[long_,0]]+V[u[long_,1]])/2
        for _k in range(4): g=grad(M); M=M-(field(*M.T)/np.maximum((g*g).sum(1),.25))[:,None]*g
        at=np.full(len(u),-1); at[long_]=len(V)+np.arange(long_.sum()); V=np.vstack([V,M]); G=[]
        for t,m in zip(F,at[i]):
            k=(m>=0).sum()
            if k==0: G.append(t); continue
            if k==3: G+=[(t[0],m[0],m[2]),(m[0],t[1],m[1]),(m[2],m[1],t[2]),(m[0],m[1],m[2])]; continue
            r=int(np.argmax(m>=0)) if k==1 else (int(np.argmin(m>=0))+1)%3; t,m=np.roll(t,-r),np.roll(m,-r)      # the first edge is halved, with two the second as well
            if k==1: G+=[(t[0],m[0],t[2]),(m[0],t[1],t[2])]
            else: G+=[(m[0],t[1],m[1])]+([(t[0],m[0],m[1]),(t[0],m[1],t[2])] if np.linalg.norm(V[t[0]]-V[m[1]])<np.linalg.norm(V[m[0]]-V[t[2]]) else [(t[0],m[0],t[2]),(m[0],m[1],t[2])])
        F=np.array(G)
    n=grad(V); return V,F,n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-9)
def crumbs(V,F,small=.075):
    """which triangles belong to an island of skin smaller than that: a scrap left over where one form dips in and out of another (a white flake lay on the roof before Atlas's dock)"""
    k=np.unique(np.round(np.asarray(V)*2e4).astype(int),axis=0,return_inverse=True)[1].ravel(); lab=np.arange(k.max()+1); E=k[np.vstack([F[:,[0,1]],F[:,[1,2]]])]
    while True:
        m=np.minimum(lab[E[:,0]],lab[E[:,1]]); new=lab.copy(); np.minimum.at(new,E[:,0],m); np.minimum.at(new,E[:,1],m); new=new[new]
        if (new==lab).all(): break
        lab=new
    L=lab[k]; bad=np.zeros(len(F),bool)
    for q in np.unique(L[F[:,0]]):
        if np.linalg.norm(np.ptp(V[L==q],axis=0))<small: bad|=L[F[:,0]]==q
    return bad
