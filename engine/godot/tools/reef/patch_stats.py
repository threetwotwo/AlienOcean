"""patch_stats.py <grow.json> [dropped.json]: size order and clustering of the reef a grow file draws (built rows only).
face = seat nz < .6 (walls), top = the rest. All sizes are drawn widths D = 2.34 r."""
import json,sys,numpy as np
from scipy.spatial import cKDTree
def load(g,d=None):
    G=json.load(open(g)); dr={tuple(x) for x in json.load(open(d))} if d else set()
    return [r for c,C in G['cells'].items() for i,r in enumerate(C) if r[7]>0 and (c,i) not in dr and r[0]!='halimeda']
def stats(R,tag=''):
    P=np.array([r[1:4] for r in R],float);D=np.array([2.34*r[7] for r in R]);K=np.array([r[0] for r in R]);nz=np.array([r[6] for r in R]);out={}
    T=cKDTree(P); d,j=T.query(P,k=2); nn=d[:,1]; same=K[j[:,1]]==K
    for nm,m in(('face',nz<.6),('top',nz>=.6),('all',nz>-2)):
        # clusters: biggest first, takes free colonies within 1.2 x its width (at least .5 m)
        idx=np.nonzero(m)[0]; o=idx[np.argsort(-D[idx])]; used=set(); ra=[];dom=[];sz=[];lone=0
        for i in o:
            if i in used: continue
            q=[k for k in T.query_ball_point(P[i],max(.5,1.2*D[i])) if k not in used and m[k]]; used.update(q)
            if len(q)<3: lone+=len(q); continue
            s=np.sort(D[q])[::-1]; ra.append(s[0]/np.median(s[1:])); dom.append((K[q]==K[i]).mean()); sz.append(len(q))
        x=nn[m]; out[nm]=dict(n=int(m.sum()),D_med=round(float(np.median(D[m])),2),D90=round(float(np.percentile(D[m],90)),2),tiny=round(float((D[m]<.16).mean()),2),same_nn=round(float(same[m].mean()),2),nn_cv=round(float(x.std()/x.mean()),2),clusters=len(ra),lead_ratio=round(float(np.median(ra)),2) if ra else 0,led=round(float(np.mean(np.array(ra)>=2.5)),2) if ra else 0,one_kind=round(float(np.median(dom)),2) if dom else 0,lone=round(lone/max(1,m.sum()),2))
    for k,v in out.items(): print(tag,k,v)
    steep=(nz<.35); print(tag,'massive on steep walls',int((steep&np.isin(K,['brain','boulder'])).sum()),'of',int(np.isin(K,['brain','boulder']).sum()))
if __name__=='__main__': stats(load(*sys.argv[1:3]),sys.argv[1].split('_')[-1][:-5])
