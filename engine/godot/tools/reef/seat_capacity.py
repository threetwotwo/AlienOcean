# seat capacity of a reef skin: how many non-overlapping flat-enough seats for medium (D 0.5-1.5) and big (D > 1.5) domes the rock offers
# (SurfGrow bury limit: relief under the foot <= buryMax x hd x D; brain hd .5, buryMax .3), per head (10 m patch), below the surf zone
import json,sys,numpy as np
from scipy.spatial import cKDTree
S=json.load(open(sys.argv[1])); P=np.array(S['pos']).reshape(-1,3); I=np.array(S['idx']).reshape(-1,3)[S['rock_from']:]
bury=float(sys.argv[2]) if len(sys.argv)>2 else 0.3; hd=0.5; surf=float(sys.argv[3]) if len(sys.argv)>3 else 0.3
a,b,c=P[I[:,0]],P[I[:,1]],P[I[:,2]]; n=np.cross(b-a,c-a); A=np.linalg.norm(n,axis=1); n/=A[:,None]+1e-12
# rock surface points = triangle centroids (the dress rock is ~800 tris/m2)
pts=(a+b+c)/3; nrm=n
tr=cKDTree(pts)
rng=np.random.default_rng(0)
cand=np.where((nrm[:,2]>0.0)&(pts[:,2]<-surf))[0]; cand=rng.permutation(cand)[:1500]
out={}
for D in (1.6,0.6):
    R=D/2; ok=[]
    for i in cand:
        q=tr.query_ball_point(pts[i],R); Q=pts[q]
        if len(Q)<20: continue
        m=Q.mean(0); u,s,vt=np.linalg.svd(Q-m); nn=vt[2]*(1 if vt[2]@nrm[i]>0 else -1)
        if nn@nrm[i]<0.5: continue
        h=(Q-m)@nn
        if h.max()-h.min()<=bury*hd*D+0.01 and pts[i][2]+hd*D*nn[2]< -0.05: ok.append(i)
    # greedy non-overlap
    taken=[]
    for i in ok:
        if all(np.linalg.norm(pts[i]-pts[j])>=D for j in taken): taken.append(i)
    out[D]=taken
for D,t in out.items():
    pc={}
    for i in t: k=(int(np.floor(pts[i][0]/10)),int(np.floor(pts[i][1]/10))); pc[k]=pc.get(k,0)+1
    print('D',D,'seats',len(t),'per 10 m patch',pc)
