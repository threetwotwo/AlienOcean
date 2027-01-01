# lock_cuts.py [RAW.npz-like picture out] : where one lock of her hair runs through another, in the made pose (29 Dec 2026, Gary: "Does the hair clip with one another still. I see them doing that")
# A line along the edge of one of the two is hair: the one lies on the other, or beside it. A line that runs ACROSS both is a cut: there one lock comes out of the middle of another. Lengths of the line where two skins meet, only where it can be seen from outside.
import sys,numpy as np, bpy, locks as L; from mathutils.bvhtree import BVHTree
a=np.array; nm=L.nm
def tri(p,q):
    """the line where two triangles meet: its two ends, or None"""
    n1=np.cross(p[1]-p[0],p[2]-p[0]); n2=np.cross(q[1]-q[0],q[2]-q[0]); d=np.cross(n1,n2); k=np.linalg.norm(d)
    if k<1e-16: return None
    d/=k; e=[]
    for t,n,o in ((p,n2,q[0]),(q,n1,p[0])):
        s=(t-o)@n; r=[]
        for i,j in ((0,1),(1,2),(2,0)):
            if (s[i]>0)!=(s[j]>0): r.append(t[i]+(t[j]-t[i])*s[i]/(s[i]-s[j]))
        if len(r)<2: return None
        e.append(sorted(r,key=lambda x:x@d))
    lo=max(e[0][0],e[1][0],key=lambda x:x@d); hi=min(e[0][-1],e[1][-1],key=lambda x:x@d); return (lo,hi) if (hi-lo)@d>1e-7 else None
def gear():
    """headphones, band and strap (what of the suit hangs on her head), in the builder's axes: what they cover is not seen"""
    import os; from glb import G; from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    m=G(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../assets/girl/light/girl.glb')).mesh('girl_suit_LOD0'); V=np.asarray(m['POSITION'],float); F=np.asarray(m['idx']).astype(int).reshape(-1,3); w=np.unique((V*2e4).round().astype(int),axis=0,return_inverse=True)[1].ravel(); t=w[F]; k=w.max()+1
    c=connected_components(coo_matrix((np.ones(2*len(t)),(np.r_[t[:,0],t[:,1]],np.r_[t[:,1],t[:,2]])),shape=(k,k)),directed=False)[1][t[:,0]]; B=np.stack([-V[:,0],V[:,2],V[:,1]],1); f=np.vstack([F[c==x] for x in np.unique(c) if B[F[c==x]][...,2].mean()>1.24]); u,i=np.unique(f,return_inverse=True); return B[u],i.reshape(-1,3)
def cuts(P,wide=30.,hidden=False,body=None):
    """P = for each lock (points, triangles, way along the lock, t). body = (points, triangles) of what else hides hair, else her headphones and straps as they were made. Returns rows: lock, lock, middle, length, across?, t of both"""
    B=[BVHTree.FromPolygons(v.tolist(),f.tolist()) for v,f,_,_ in P]; lo=[v.min(0) for v,*_ in P]; hi=[v.max(0) for v,*_ in P]; n=np.cumsum([0]+[len(v) for v,*_ in P])
    g=gear() if body is None else body; allb=BVHTree.FromPolygons(np.vstack([v for v,*_ in P]+[g[0]]).tolist(),np.vstack([f+n[i] for i,(_,f,_,_) in enumerate(P)]+[g[1]+n[-1]]).tolist()); out=[]; c=a([0,-.01,1.46])
    for i in range(len(P)):
        for j in range(i+1,len(P)):
            if (lo[i]>hi[j]).any() or (lo[j]>hi[i]).any(): continue
            for f,g in B[i].overlap(B[j]):
                x,y=P[i][1][f],P[j][1][g]; p,q=P[i][0][x],P[j][0][y]; s=tri(p,q)
                if s is None: continue
                m=(s[0]+s[1])/2; w=s[1]-s[0]; ln=np.linalg.norm(w); n1=np.cross(p[1]-p[0],p[2]-p[0]); n2=np.cross(q[1]-q[0],q[2]-q[0]); o=m-c; o[2]*=.6; o/=np.linalg.norm(o)
                n1=nm(n1)*np.sign(n1@o or 1); n2=nm(n2)*np.sign(n2@o or 1); r=nm(n1+n2); seen=False
                for v in (nm(r+o),nm(r+2*o+a([0,0,.8])),nm(r+2*o-a([0,0,.8]))):
                    if allb.ray_cast((m+v*.0009).tolist(),v.tolist(),.4)[0] is None: seen=True; break
                if not (seen or hidden): continue
                w=w/ln; ang=[np.degrees(np.arccos(min(1.,abs(w@nm(P[k][2][z].mean(0)))))) for k,z in ((i,x),(j,y))]; out.append((i,j,m,ln,min(ang)>wide,P[i][3][x].mean(),P[j][3][y].mean(),max(ang)))
    return out
def made(LK,most=2,r=15,s=8):
    L.R,L.S=r,s; o=[]
    for i,k in enumerate(LK): v,f,t,x,y,T,tn,ux,no,la=L.body(k,np.random.default_rng(100+i),9); o.append((v,f,T,np.clip(t,0,1)))
    return o
def table(LK,C):
    print('seen lines where two locks meet: %d mm, of these ACROSS a lock: %d mm'%(1000*sum(x[3] for x in C),1000*sum(x[3] for x in C if x[4]))); d={}
    for x in C:
        if x[4]: k=(LK[x[0]].kind,LK[x[1]].kind); d[k]=d.get(k,0)+x[3]*1000
    print('by kinds',{k:int(v) for k,v in sorted(d.items(),key=lambda z:-z[1])[:12]}); d={}
    for x in C:
        if x[4]: d.setdefault((x[0],x[1]),[]).append(x)
    for k,v in sorted(d.items(),key=lambda z:-sum(q[3] for q in z[1]))[:16]: m=np.mean([q[2] for q in v],0); print(k,'kinds',LK[k[0]].kind,LK[k[1]].kind,'%d mm'%(1000*sum(q[3] for q in v)),'at',np.round(m,3),'t %.2f %.2f'%(np.mean([q[5] for q in v]),np.mean([q[6] for q in v])))
if __name__=='__main__':
    LK,g=L.grow(); C=cuts(made(LK)); table(LK,C)
