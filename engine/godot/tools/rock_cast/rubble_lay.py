#!/usr/bin/env python3
"""rubble_lay.py 0.1.0 (rock cast, 1 Jan 2027): the heaps of a way laid again as rock falls: one large layered block, two halves, a few quarters, the crumbs stay.

A blind judge on the loose stones before: "smooth lumps of much the same size, in a row, on the sand rather than in it". Each heap keeps its place and its coat. Its largest stone becomes a block (v8_head_block_a..d) up to 3.3 m, the next two .5 to .62 of it, five more about a third; each leans 12 to 34 degrees and lies a third in the sand, off her way (ways.out of the level's profile) and out of the rocks.
Run in engine/godot. Then sand_bank.py for the sand against them and reseat.py for the crumbs.
usage: rubble_lay.py <scene part.json> <its drifts .sand> <out.json> [--level sandboxes/calm_garden] [--until 98: heaps east of this x stay]"""
import argparse, json, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('scene', 'sand', 'out')]; ap.add_argument('--level', default='sandboxes/calm_garden'); ap.add_argument('--until', type=float, default=98); a_ = ap.parse_args()
from rock_way import Sand,read_glb;from rock_fall import Drifted
from isle_build import Rock
from scipy.cluster.hierarchy import fclusterdata
S='assets/world/lagoon_keyframe/style_nemo/';D=a_.level.rstrip('/')+'/';w=json.load(open(a_.scene));g=Drifted(Sand(D),a_.sand);rng=np.random.default_rng(7);B={k:read_glb(S+'v8_head_block_%s.glb'%k)[0].astype(float) for k in 'abcd'};V={}
W=np.array(json.load(open(D+'profile.json'))['ways']['out'])[:,:2];way=np.concatenate([p+(q-p)*np.linspace(0,1,40)[:,None] for p,q in zip(W[:-1],W[1:])])
rocks=[(Rock(S+s['piece']+'.sdf',2.0),np.array(s['at'],float).reshape(3,4)) for s in w['stones'] if os.path.exists(S+s['piece']+'.sdf')]
far=lambda p:np.min([k.far(p,M[:,:3],M[:,3]) for k,M in rocks],0)
L=[]
for r in w['rubble']:
    p=r['piece']
    if p not in V: V[p]=float(np.ptp(read_glb(S+p+'.glb')[0],0).max())
    for m in r['at']: M=np.array(m).reshape(3,4);L.append([r,m,M[:,3],V[p]*np.linalg.norm(M[:,0])])
X=np.array([l[2][:2] for l in L]);size=np.array([l[3] for l in L]);big=np.where(size>.55)[0];c=fclusterdata(X[big],2.1,'distance');new={};n=0
def rot(z,x,y): c,s=np.cos,np.sin;return np.array([[c(z),-s(z),0],[s(z),c(z),0],[0,0,1]])@np.array([[1,0,0],[0,c(x),-s(x)],[0,s(x),c(x)]])@np.array([[c(y),0,s(y)],[0,1,0],[-s(y),0,c(y)]])
last=''
for k in np.unique(c):
    i=big[c==k];i=i[np.argsort(-size[i])]
    if X[i].mean(0)[0]>a_.until: continue
    top=size[i[0]];lead=np.clip(top*1.45,1.3,3.3) if len(i)>1 else top*1.15
    for q,j in enumerate(i):
        want=lead if q==0 else lead*rng.uniform(.5,.62) if q<3 else lead*rng.uniform(.24,.36) if q<8 else None
        if want is None: continue
        r,m,T,s0=L[j];xy=T[:2].copy();want=max(want,.45);dw=np.hypot(*(way-xy).T)
        room=dw.min()-want*.5; 
        if room<1.3: a=way[dw.argmin()];xy+=(xy-a)/(dw.min()+1e-6)*min(1.3-room,1.5)
        kind=rng.choice([b for b in 'abcd' if b!=last]);last=kind;best=None
        for _ in range(24):
            R=rot(rng.uniform(0,6.28),np.radians(rng.choice([-1,1])*rng.uniform(12,34)),np.radians(rng.uniform(-14,14)))*(want/float(np.ptp(B[kind],0).max()));v=B[kind][::9]@R.T;h=np.ptp(v[:,2]);z=float(np.median(g(v[:,0]*.7+xy[0],v[:,1]*.7+xy[1])))-v[:,2].min()-.30*h;p=v+[*xy,z];f=far(p);ins=float((f<-.15).mean());cost=ins*3-.5*float((np.abs(f)<.25).mean())
            if best is None or cost<best[0]: best=(cost,R,z,ins)
        _,R,z,ins=best;new.setdefault((kind,r['coat']),[]).append([round(float(a),5) for a in np.c_[R,[*xy,z]].ravel()]);r['at'].remove(m);n+=1
        if q==0: print('heap of %d at (%.1f, %.1f): %.1f m, was %.1f; %.1f m from her way, %.0f %% inside rock'%(len(i),*xy,want,top,np.hypot(*(way-xy).T).min(),100*ins))
w['rubble']=[r for r in w['rubble'] if r['at']]+[dict(piece='v8_head_block_'+k,coat=c,fresh=0,at=a) for (k,c),a in new.items()];json.dump(w,open(a_.out,'w'));print(n,'blocks')
