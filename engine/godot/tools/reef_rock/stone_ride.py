#!/usr/bin/env python3
"""stone_ride.py 0.1.0 (reef rock, 24 Dec 2026): the garden's corals stay on their stones where stone_grow.py's `rest` filled a hollow: each one moves
out along the new skin until it sits exactly as deep as it did. What is not on a changed stone stays where it is.
usage: stone_ride.py <the picture's scene.json> <out.json>
"""
import json, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import stone_grow as S, grid as G
r=json.load(open(os.path.join(HERE, 'records/garden2.json'))); sc=json.load(open(sys.argv[1])); n_=0; big=0; left=[]
F={}
for n in [k for k, v in r.items() if v.get('rest')]:
    c=.03 if n=='LP' else r[n]['cell']; F[n]=(np.array(r[n]['lo']),np.array(r[n]['hi']),c,*[G.redistance((-S.grow(r[n],q,c)[1]).astype(np.float32),c,1.) for q in (0,r[n]['rest'])])
s=lambda d,p,lo,c: float(G.sample(d,((np.array(p,float)[None]-lo)/c).astype(np.float32))[0])
for p in sc['pieces']:
    if p['group'] not in('life','lead'): continue
    for m in p['places']:
        x=np.array([m[3],m[7],m[11]]); best=None
        for n,(lo,hi,c,a,b) in F.items():
            if (x>lo+2*c).all() and (x<hi-2*c).all():
                q=s(a,x,lo,c)
                if abs(q)<.15 and (best is None or abs(q)<abs(best[1])): best=(n,q)
        if not best: continue
        lo,hi,c,a,b=F[best[0]]; y=x.copy()
        for k in range(6):   # out along the new skin's own slope until it sits as deep as it did
            e=s(b,y,lo,c)-best[1]
            if abs(e)<.004: break
            g=np.array([s(b,y+c*u,lo,c)-s(b,y-c*u,lo,c) for u in np.eye(3)]); y=y-g/max(np.linalg.norm(g),1e-9)*e
        if np.linalg.norm(y-x)>.01: m[3],m[7],m[11]=[round(float(v),5) for v in y]; n_+=1; big=max(big,np.linalg.norm(y-x))
        left.append(abs(s(b,y,lo,c)-best[1]))
json.dump(sc,open(sys.argv[2],'w')); print(n_,'corals moved, farthest %.2f m; seat depth off by p99 %.3f max %.3f'%(big,np.quantile(left,.99),max(left)),len(left))
