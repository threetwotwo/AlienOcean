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
inside=0; deep=0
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
    if above%2==1: inside+=1
print('vertices sampled',len(Vs),'inside rock (>2 cm, parity)',inside,'share',round(inside/len(Vs),3))
