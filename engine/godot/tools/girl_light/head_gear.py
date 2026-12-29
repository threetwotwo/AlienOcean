# head_gear.py [check] : how far from the middle of her head the headphones, the band and the chin strap begin (R) and end (O), by angle (0 = behind, + her left) and height, read from girl.glb
# -> head_gear.npz for locks.py under(): hair goes under a pad or over it, never into it. After a new headset: run it, then locks.py. check: which locks run into the gear, how deep (nothing printed = none). Blender's python, 3 s
import os,sys,numpy as np; HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
import bpy; from mathutils.bvhtree import BVHTree; from glb import G
from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
m=G(os.path.join(HERE,'../../assets/girl/light/girl.glb')).mesh('girl_suit_LOD0'); V=np.asarray(m['POSITION'],float); F=np.asarray(m['idx']).astype(int).reshape(-1,3)
w=np.unique((V*2e4).round().astype(int),axis=0,return_inverse=True)[1].ravel(); t=w[F]; k=w.max()+1; c=connected_components(coo_matrix((np.ones(2*len(t)),(np.r_[t[:,0],t[:,1]],np.r_[t[:,1],t[:,2]])),shape=(k,k)),directed=False)[1][t[:,0]]
B=np.stack([-V[:,0],V[:,2],V[:,1]],1); P=[F[c==x] for x in np.unique(c)]; P=[f for f in P if B[f][...,2].mean()>1.24]      # everything of the suit that hangs on her head, in the builder's axes
if sys.argv[1:]==['check']:
    import locks as L; T=[(BVHTree.FromPolygons(B.tolist(),f.tolist()),B[f].reshape(-1,3).min(0),B[f].reshape(-1,3).max(0)) for f in P]; D=np.array([[.31,.42,.85],[-.7,.2,.68],[.1,-.93,.35]]); D/=np.linalg.norm(D,axis=1)[:,None]
    def inside(b,p):
        v=0
        for d in D:
            n=0; q=p
            while n<30:
                h=b.ray_cast(q,d,1.)[0]
                if h is None: break
                n+=1; q=np.array(h)+d*1e-5
            v+=n&1
        return v>1
    for i,l in enumerate(L.grow()[0]):
        v=L.body(l,np.random.default_rng(100+i),9)[0]
        for b,lo,hi in T:
            I=[q for q in np.nonzero(((v>lo)&(v<hi)).all(1))[0] if inside(b,v[q])]
            if I: print('lock',i,'kind',l.kind,len(I),'points, deepest %.1f mm'%(max(b.find_nearest(v[q])[3] for q in I)*1e3),'gear at',lo.round(2),hi.round(2))
    sys.exit()
b=BVHTree.FromPolygons(B.tolist(),np.vstack(P).tolist()); A=np.radians(np.arange(-180,181,1.5)); Z=np.arange(1.24,1.6161,.003); R=np.full((len(Z),len(A)),9.,np.float32); O=np.zeros_like(R)
for i,z in enumerate(Z):
    for k,x in enumerate(A):
        s,o=np.sin(x),np.cos(x); h=b.ray_cast((0,-.010,z),(s,o,0),.4)[3]
        if h is not None: R[i,k]=h; O[i,k]=.4-b.ray_cast((.4*s,-.010+.4*o,z),(-s,-o,0),.4)[3]
np.savez_compressed(os.path.join(HERE,'head_gear.npz'),a=A.astype('f4'),z=Z.astype('f4'),R=R,O=O); print('gear over',round(float((R<9).mean()),3),'of all angles and heights')
