"""cover.py <grow>[:dropped] ... : rock cover and share of 1.5 m rock patches (>= 1 m2 rock, open to light side) with no colony of D >= .2"""
import json,sys,numpy as np;sys.path.insert(0,'/tmp/lc');from patch_stats import load
s=json.load(open('/home/user/work/reef/lagoon/skin_v058.json'));p=np.array(s['pos']).reshape(-1,3);I=np.array(s['idx']).reshape(-1,3)[s['rock_from']:]
a,b,c=p[I[:,0]],p[I[:,1]],p[I[:,2]];n=np.cross(b-a,c-a);A=np.linalg.norm(n,axis=1)/2;nz=n[:,2]/(2*A+1e-12);C=(a+b+c)/3;k=(nz>-.3)&(C[:,2]>-2.2);C,A=C[k],A[k]
q=np.floor(C/1.5).astype(int);u,inv=np.unique(q,axis=0,return_inverse=True);ar=np.bincount(inv.ravel(),A);idx={tuple(x):i for i,x in enumerate(u)}
for t in sys.argv[1:]:
    g,*d=t.split(':');R=load(g,d[0] if d else None);cv=np.zeros(len(u))
    for r in R:
        i=idx.get(tuple(np.floor(np.array(r[1:4])/1.5).astype(int)))
        if i is not None and 2.34*r[7]>=.2: cv[i]+=np.pi*(1.17*r[7])**2
    m=ar>=1; print(g.split('_')[-1],'patches',m.sum(),'bare',round(float((cv[m]==0).mean()),3),'cover',round(float(cv.sum()/ar.sum()),3))
