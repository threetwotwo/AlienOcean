"""drift.py: the pink soft corals of a grown reef in three calm tones, one tone leading each drift (judges, 22 Dec: one loud coral pink). rows in, rows out."""
import json,sys,numpy as np
from collections import Counter
g=json.load(open(sys.argv[1]));rng=np.random.default_rng(5);R=[r for q in g['cells'].values() for r in q if r[0]=='soft_tree' and int(r[13]) in (7,10)]
P=np.array([r[1:4] for r in R]);A=rng.uniform(-6,6,(40,3))+0;K=rng.normal(size=(24,3))/1.6;ph=rng.uniform(0,6.28,24)      # smooth noise, about 2.5 m a drift
f=np.stack([np.cos(P@K[i*8:(i+1)*8].T+ph[i*8:(i+1)*8]).sum(1) for i in range(3)],1)+np.array([.4,.6,.3]);lead=f.argmax(1)
for r,l,u in zip(R,lead,rng.random(len(R))): r[13]=(7,12,11)[l if u<.78 else rng.integers(3)]
for q in g['cells'].values():
    for r in q:
        if (r[0],int(r[13])) in (('soft_tree',3),('tubes',4)): r[13]={'soft_tree':13,'tubes':14}[r[0]]      # salmon for orange, grape for the tube sponges: the locked garden's colours
json.dump(g,open(sys.argv[2],'w'));print(Counter(r[13] for r in R))
