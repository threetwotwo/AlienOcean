# share of reef GLB vertices inside the rock (parity of +z ray crossings vs the skin's rock triangles), per kind-less sample
import json,sys,struct,numpy as np
skin,glb=sys.argv[1:3]; N=int(sys.argv[3]) if len(sys.argv)>3 else 6000
S=json.load(open(skin));P=np.array(S['pos']).reshape(-1,3);I=np.array(S['idx']).reshape(-1,3)[S['rock_from']:]
A,B,C=P[I[:,0]],P[I[:,1]],P[I[:,2]]
b=open(glb,'rb').read();L=struct.unpack('<I',b[12:16])[0];J=json.loads(b[20:20+L]);bin0=20+L+8
acc=J['accessors'][J['meshes'][0]['primitives'][0]['attributes']['POSITION']];bv=J['bufferViews'][acc['bufferView']]
V=np.frombuffer(b,dtype='<f4',count=acc['count']*3,offset=bin0+bv.get('byteOffset',0)+acc.get('byteOffset',0)).reshape(-1,3)
# glTF (x, y up, z) layout-local -> need world SurfGrow; instead compare in the same frame: convert skin to layout via anchor in argv[4..]
yaw=float(sys.argv[4]); ax=float(sys.argv[5]); az=float(sys.argv[6]); sy=S['surface_y']
# SurfGrow (x, y, z) -> godot (x, z+sy, -y) -> layout-local = R(-yaw) * (g - anchor)
def to_local(Q):
    g=np.stack([Q[:,0]-ax, Q[:,2]+sy, -Q[:,1]-az],1); c,s=np.cos(-yaw),np.sin(-yaw)
    return np.stack([c*g[:,0]+s*g[:,2], g[:,1], -s*g[:,0]+c*g[:,2]],1)
A,B,C=to_local(A),to_local(B),to_local(C)
rng=np.random.default_rng(1); Vs=V[rng.choice(len(V),min(N,len(V)),replace=False)]
# vertical ray +y parity; bucket triangles by xz
G=0.5; lo=np.minimum(np.minimum(A,B),C); hi=np.maximum(np.maximum(A,B),C)
from collections import defaultdict
bk=defaultdict(list)
for t in range(len(A)):
    for i in range(int(np.floor(lo[t,0]/G)),int(np.floor(hi[t,0]/G))+1):
        for k in range(int(np.floor(lo[t,2]/G)),int(np.floor(hi[t,2]/G))+1): bk[(i,k)].append(t)
inside=0; deep=0; INS=[]
for v in Vs:
    ts=np.array(bk.get((int(np.floor(v[0]/G)),int(np.floor(v[2]/G))),[]),dtype=int)
    if len(ts)==0: continue
    a,bb,c=A[ts],B[ts],C[ts]
    # 2D point in triangle (xz) + height of plane above v
    def cr(p,q,r): return (q[:,0]-p[:,0])*(r[:,2]-p[:,2])-(q[:,2]-p[:,2])*(r[:,0]-p[:,0])
    vv=np.tile(v,(len(ts),1)); d1=cr(a,bb,vv);d2=cr(bb,c,vv);d3=cr(c,a,vv)
    m=((d1>=0)&(d2>=0)&(d3>=0))|((d1<=0)&(d2<=0)&(d3<=0))
    if not m.any(): continue
    a,bb,c=a[m],bb[m],c[m]; n=np.cross(bb-a,c-a); ok=np.abs(n[:,1])>1e-12
    y=a[ok,1]-((v[0]-a[ok,0])*n[ok,0]+(v[2]-a[ok,2])*n[ok,2])/n[ok,1]
    above=(y>v[1]+0.02).sum()
    if above%2==1: inside+=1; INS.append(v)
print('vertices sampled',len(Vs),'inside rock (>2 cm, parity)',inside,'share',round(inside/len(Vs),3))

# by kind (BY_KIND=<grow.json>): nearest colony centre to each sampled vertex, sampled vs inside per kind
import os
if os.environ.get('BY_KIND'):
    Gw=json.load(open(os.environ['BY_KIND'])); cols=[c for k in Gw['cells'] for c in Gw['cells'][k]]
    Q=to_local(np.array([[c[1],c[2],c[3]] for c in cols])); K=[c[0] for c in cols]
    from scipy.spatial import cKDTree
    T=cKDTree(Q); _,ia=T.query(Vs); _,ib=T.query(np.array(INS)) if INS else (0,[])
    from collections import Counter
    ca=Counter(K[i] for i in ia); cb=Counter(K[i] for i in ib)
    for k,n in ca.most_common(): print('  %-16s sampled %5d inside %5d share %.2f'%(k,n,cb.get(k,0),cb.get(k,0)/n))
# SIGNED CHECK (SIGNED=1): nearest rock triangle (by centroid, k=8 then exact point-plane on the closest) and its outward normal; a parity-inside
# vertex on the outer side of its nearest face is a parity artefact (open rock where the skin dropped rock inside other rock)
if os.environ.get('SIGNED') and INS:
    from scipy.spatial import cKDTree
    Cc=(A+B+C)/3; Nn=np.cross(B-A,C-A); Nn/=np.maximum(np.linalg.norm(Nn,axis=1,keepdims=True),1e-12)
    T2=cKDTree(Cc); X=np.array(INS); _,ii=T2.query(X,k=8)
    sd=np.array([min(((X[q]-Cc[j])*Nn[j]).sum() for j in ii[q]) if True else 0 for q in range(len(X))])
    dd=np.array([((X[q]-Cc[ii[q][0]])*Nn[ii[q][0]]).sum() for q in range(len(X))])
    print('signed: parity-inside',len(X),'nearest face says inside (< -2 cm)',int((dd<-0.02).sum()),'share of sample',round((dd<-0.02).sum()/len(Vs),3))
