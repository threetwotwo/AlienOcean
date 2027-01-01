# guides.py : what carries her locks when she moves (29 Dec 2026, Gary: "Does the hair clip with one another still. I see them doing that")
# Until then each of some eighty locks was a chain of joints that swung on its own: neighbours went different ways, and one came out through the other in every swim. Film hair is moved by a few guides, and all that lies
# between two of them goes between: so do these. Where a point of hair goes depends only on where it is, not on whose it is, so what lies over another lock stays over it. girl_hair.gd moves the guides; their joints are the bones of the mesh.
import numpy as np, locks as L; from mathutils.bvhtree import BVHTree; from scipy.ndimage import distance_transform_edt
a=np.array; ss=L.ss; NJ=L.NJ
BACK=dict(kinds=(1,2,3,4),kind=3,az=np.radians(np.linspace(-105,105,13)),top=1.56,way=1,stiff=.70)      # ear to ear behind her head, free from the height where her head turns in: with a guide that began at her ears the hair streamed back half as far as in the film Gary knew (1 Jan 2027)
FRONT=dict(kinds=(5,6),kind=6,az=np.radians(np.linspace(-75,75,6)),top=1.565,way=-1,stiff=3.2)      # the fringe, from under the band
OWN=(7,8)      # the curl and the short locks at its foot keep a chain each
def angle(V,way): return np.arctan2(V[:,0],way*(V[:,1]-L.Y0))
def make(V,F,own,LK):
    """[dict(kind, stiff, w, j = NJ+1 places)], the back first, then the fringe, then the curl and its foot"""
    kind=a([k.kind for k in LK]+[0]); out=[]
    for g in (BACK,FRONT):
        m=np.isin(kind[own],g['kinds'])&(own>=0); f=F[m[F].all(1)]; b=BVHTree.FromPolygons(V.tolist(),f.tolist()); A=angle(V[m],g['way']); z=V[m][:,2]; step=g['az'][1]-g['az'][0]
        end=a([np.percentile(z[abs(A-q)<step*.6],3) for q in g['az']]); end=np.convolve(np.pad(end,1,mode='edge'),[.25,.5,.25],'valid'); R=[]; print('guides',g['kind'],'lower ends',end.round(3))
        for q,e in zip(g['az'],end):
            r=[]
            for h in np.linspace(g['top'],e,NJ+1):
                o=a([0,L.Y0,h]); d=a([np.sin(q),g['way']*np.cos(q),0]); near=b.ray_cast((o+d*.05).tolist(),d.tolist(),.4)[3]; far=b.ray_cast((o+d*.45).tolist(),(-d).tolist(),.4)[3]; r.append(np.nan if near is None else (.05+near+.45-far)/2)
            R.append(r)
        R=a(R); e_=distance_transform_edt(np.isnan(R),return_distances=False,return_indices=True); R=R[e_[0],e_[1]]; R=np.stack([np.convolve(np.pad(c,1,mode='edge'),[.25,.5,.25],'valid') for c in R.T],1)
        for q,e,r in zip(g['az'],end,R): out.append(dict(kind=g['kind'],stiff=g['stiff'],w=.05,j=[[r_*np.sin(q),L.Y0+g['way']*r_*np.cos(q),h] for r_,h in zip(r,np.linspace(g['top'],e,NJ+1))]))
    for i,k in enumerate(LK):
        if k.kind in OWN: P=L.cr(k.P,65); u=np.linspace(L.FREE[k.kind],1,NJ+1)*64; out.append(dict(kind=k.kind,stiff=L.STIFF[k.kind],w=round(float(k.w),4),j=np.stack([np.interp(u,np.arange(65),P[:,c]) for c in range(3)],1).tolist(),lock=i))
    return out
def bend(u,g):
    """a place u joints along the chain g leans on three of its joints with a soft hand-over, so hair bends as one curve"""
    u=np.clip(u,-1,NJ-1e-6); lo=np.floor(u); f=u-lo; jb=lambda k: np.where(k<0,0,1+g*NJ+np.clip(k,0,NJ-1)).astype(int); return np.c_[jb(lo-1),jb(lo),jb(lo+1)],np.c_[.5*(1-f)**2,.75-(f-.5)**2,.5*f**2]
def skin(V,own,t,LK,G):
    """the eight joints each point leans on, and how much"""
    B=np.zeros((len(V),8),int); W=np.zeros((len(V),8)); W[:,0]=1; kind=a([k.kind for k in LK]+[0]); n0=0
    for g in (BACK,FRONT):
        q=np.nonzero(np.isin(kind[own],g['kinds'])&(own>=0))[0]; P=V[q]; n=len(g['az']); s=np.clip((angle(P,g['way'])-g['az'][0])/(g['az'][1]-g['az'][0]),0,n-1-1e-6); i=s.astype(int); f=s-i; f=f*f*(3-2*f); b=np.zeros((len(q),6),int); w=np.zeros((len(q),6))
        for k in range(n):
            J=G[n0+k]['j']; u=(J[0][2]-P[:,2])/(J[0][2]-J[NJ][2])*NJ;      # by height alone: with the nearest place on the guide, what lies inside of its bend jumped from one joint to the next
            for side,share in ((0,1-f),(1,f)): m=(i+side)==k; b_,w_=bend(u[m],n0+k); b[m,3*side:3*side+3]=b_; w[m,3*side:3*side+3]=w_*share[m][:,None]
        B[q,:6]=b; W[q]=0; W[q,:6]=w; n0+=n
    for c,g in enumerate(G):
        if 'lock' in g: q=own==g['lock']; fr=L.FREE[g['kind']]; b_,w_=bend((np.clip(t[q],0,1)-fr)/(1-fr)*NJ,c); B[q,:3]=b_; W[q]=0; W[q,:3]=w_
    return B,W
