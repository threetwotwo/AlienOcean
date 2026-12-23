#!/usr/bin/env python3
"""Lays out the forest of giant coral trees (sandboxes/coral_trees): the four giants stand where they were given their places, then trees of mixed ages fill the wood, the
oldest first, their crowns apart (crown shyness), each only as tall as its water allows, none on her path, none over the one hole of light. Ground, wall, cave and stump are
grey_trees' own (tools/blockout/trees_level.py). Trees are grown by tools/reef/kit/coral_tree.py and coral_giants.py (all of it: tools/reef/kit/grow_forest.sh).
Usage: coral_trees_level.py <folder with the trees: wood/w*.npz, wood/c*.npz, gi/n_*.npz, gi/c_*.npz> <raw out> ; then tools/blockout/coral_trees_bake.gd <raw out> assets/world/coral_trees"""
import sys, os, math, json, struct, base64, numpy as np
from scipy.ndimage import map_coordinates, gaussian_filter, distance_transform_edt
from scipy.spatial import cKDTree
HERE=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..'); GREY=os.path.join(HERE,'sandboxes','grey_trees'); SRC,RAW=sys.argv[1:3]; os.makedirs(RAW,exist_ok=True)
p=json.load(open(GREY+'/profile.json')); g=p['ground']; Z=np.frombuffer(base64.b64decode(open(GREY+'/ground.b64').read()),'<i2').reshape(g['ny'],g['nx'])/100.; X0,Y0=g['x0'],g['y0']
sand=lambda x,y: map_coordinates(Z,[np.atleast_1d(y)-Y0,np.atleast_1d(x)-X0],order=1,mode='nearest'); S=gaussian_filter(Z,1.5); gy,gx=np.gradient(S); slope=np.hypot(gx,gy)
rng=np.random.default_rng(5); SHAPE={'w0': (12.3, 15.9), 'w1': (11.7, 12.7), 'w3': (9.1, 13.3), 'w4': (11.5, 12.5), 'w7': (8.9, 11.3), 'w8': (10.1, 12.8), 'w14': (8.0, 9.4), 'w17': (7.4, 8.8), 'w2': (8.0, 9.8), 'w10': (7.0, 8.3), 'w19': (5.7, 7.1)}
G=[(12,-9,'grandmother',42,15.5),(33,8,'sisters',80,12),(-47,6,'fallen',70,11.5),(-25,14,'tiptoe',0,11)]
tr=np.array([q[:2] for q in g['trail']]); T=np.vstack([a+(b-a)*np.linspace(0,1,40)[:,None] for a,b in zip(tr,tr[1:])]); trail=cKDTree(T)
hole=np.array([1.5,7.5]); C=[(x,y,r) for x,y,_,_,r in G]+[(12+20*math.cos(math.radians(42))*.95,-9+20*math.sin(math.radians(42))*.95,5.0)]; out=[]      # (her resting limb has its own small crown)
age=gaussian_filter(np.random.default_rng(9).normal(0,1,Z.shape),9); age=(age-age.min())/np.ptp(age)
stump=np.array(p['perch']['at'][:2]); keep=[(np.array(p['low_cave'][:2]),13),(np.array(p['window'][:2])+[0,7],9),(np.array([57.5,-15]),6)]
for big in (11,9.5,8,6.5,5.2,4.2):      # the oldest take their place first, the young fill what is left
    for _ in range(9000):
        x,y=rng.uniform(X0+4,X0+g['nx']-5),rng.uniform(Y0+4,Y0+g['ny']-5); j,i=int(y-Y0),int(x-X0)
        if slope[j,i]>.42 or Z[j,i]>-11.5: continue
        R=big*rng.uniform(.9,1.1); water=-Z[j,i]-4.2
        if R*1.12>water: continue                                   # shallower water, smaller trees
        if R>6 and age[j,i]<.36: continue                           # young glades between the old stands
        q=np.array([x,y]); d=np.hypot(q[0]-hole[0],q[1]-hole[1])
        if d<R+7.0 or np.hypot(*(q-stump))<R*.35+4.5 or any(np.hypot(*(q-a))<r+R*.3 for a,r in keep) or trail.query(q)[0]<max(2.6,R*.36): continue
        if any(math.hypot(x-a,y-b)<(R+r)*.90 for a,b,r in C): continue
        C.append((x,y,R)); out.append((x,y,R))
# her way, 1.4 m wide to each side and from the sand to 5 m up, is kept free of every low branch: a tree is turned until it is, or moved a step, or it is not planted
solid={n:np.load(SRC+'/wood/c%s.npz'%n[1:])['V'] for n in SHAPE}; WAY=np.vstack([T]+[np.array(a,float)+(np.array(b,float)-a)*np.linspace(0,1,40)[:,None] for a,b in (((1,-20),(-10,-8)),((-10,-8),(-33,1)),((-33,1),(-52,9)),((-52,9),(-70,14)),((-70,14),(-92,9)),((25,-5),(43,-16)))]); way=cKDTree(WAY)
def clear_of_her(V,x,y,z,s,a):      # turn a as the game turns it: Godot's y-up turn = the same turn about z here
    c,q=math.cos(math.radians(a)),math.sin(math.radians(a)); E,N_,U=V[:,0]*s,-V[:,2]*s,V[:,1]*s; X_,Y_,Z_=x+c*E-q*N_,y+q*E+c*N_,z+U; k=np.hypot(X_-x,Y_-y)<99; f=Z_-sand(X_,Y_); m=(f>.7)&(f<5.0); return not m.any() or way.query(np.c_[X_[m],Y_[m]])[0].min()>1.4
trees=[]; gone=0
for x,y,R in out:
    n=min(SHAPE,key=lambda k:abs(SHAPE[k][0]-R)*(1+rng.uniform(0,1.2))); s=R/SHAPE[n][0]; s=min(max(s,.62),1.25); s=min(s,(-float(sand(x,y)[0])-4.0)/SHAPE[n][1]); a0=rng.uniform(0,360); z=float(sand(x,y)[0])-.1*s-.1
    fit=next(((x+d*math.cos(b),y+d*math.sin(b),a0+q) for d in (0,1.5,3,4.5) for b in (np.arange(8)*math.pi/4 if d else [0]) for q in range(0,360,30) if np.hypot(x+d*math.cos(b)-hole[0],y+d*math.sin(b)-hole[1])>R+6.5 and all(math.hypot(x+d*math.cos(b)-t_[0],y+d*math.sin(b)-t_[1])>(R+SHAPE[t_[2]][0]*t_[3])*.80 for t_ in trees) and clear_of_her(solid[n],x+d*math.cos(b),y+d*math.sin(b),float(sand(x+d*math.cos(b),y+d*math.sin(b))[0])-.1*s-.1,s,a0+q)),None)
    if fit is None: gone+=1; continue
    trees.append((*map(float,fit[:2]),n,s,fit[2]%360))
for x,y,n,a,_ in G: print(n,'leaves her way free',clear_of_her(np.load(SRC+'/gi/c_%s.npz'%n)['V'],x,y,float(sand(x,y)[0])-.05,1,a))
print('trees',len(trees)+4,'not planted, they would reach into her way',gone)
C=[(x,y,r) for x,y,_,_,r in G]+C[4:5]+[(x,y,SHAPE[n][0]*s_) for x,y,n,s_,_ in trees]
yy,xx=np.mgrid[Y0:Y0+g['ny']:.5,X0:X0+g['nx']:.5]; cov=np.zeros(xx.shape,bool)
for x,y,r in C: cov|=np.hypot(xx-x,yy-y)<r*.97
wood=(np.hypot((xx+8)/75,(yy-3)/45)<1)&(sand(xx.ravel(),yy.ravel()).reshape(xx.shape)<-11.5); print('canopy over the wood %.0f %%'%(100*cov[wood].mean()), 'over her path %.0f %%'%(100*np.mean([any(math.hypot(a-x,b-y)<r for x,y,r in C) for a,b in T])))
def raw(f, to, shade=False):      # x east, y north, z up in the npz's tree frame (y up) -> Godot's; colours as square roots (8 bits hold the dark ones), alpha = where the night glow lives
    d=np.load(f); V,N,F=d['V'],d['N'],d['F'].astype('<i4')[:,::-1]; w=np.clip(d['new']**1.3+.06*np.clip(d['live'],0,1)**3,0,1); C=np.c_[np.sqrt(np.clip(d['C'],0,1)),w]
    for t in to: open(os.path.join(RAW,t+'.raw'),'wb').write(struct.pack('<ii',len(V),F.size)+V.astype('<f4').tobytes()+N.astype('<f4').tobytes()+C.astype('<f4').tobytes()+F.tobytes())
rows=[]; r2=lambda v:round(float(v),2)
for x,y,n,a,r in G: rows.append([n,[x,y,r2(sand(x,y)[0]-.05)],1,a,0,n]); raw(SRC+'/gi/n_%s.npz'%n,[n]); raw(SRC+'/gi/c_%s.npz'%n,[n+'_shade',n+'_col'])
for k,(x,y,n,s_,a) in enumerate(trees): rows.append([n,[r2(x),r2(y),r2(sand(x,y)[0]-.1*s_-.1)],round(s_,3),round(a,1),int(rng.integers(0,6)),''])
for n in sorted({t[2] for t in trees}): raw(SRC+'/wood/%s.npz'%n,[n]); raw(SRC+'/wood/c%s.npz'%n[1:],[n+'_shade',n+'_col'])
crowns=[[x,y,r2(sand(x,y)[0]+(9 if r>9 else 7))] for x,y,r in C if r>6.5]
OUT=os.path.join(HERE,'sandboxes','coral_trees'); os.makedirs(OUT,exist_ok=True); cave=dict(p['cave'])
json.dump({"schema":"sandbox-profile/1","level":"kit-level/1","id":"coral_trees","base":"res://sandboxes/grey_trees/profile.json","light":"coral_trees","note":"The coral trees as a real place: four giants and a forest round them, real sand. Written by tools/blockout/coral_trees_level.py; edit that, not this.",
  "skins":{"ground":"sand","wall.b64":"rock","stump.b64":"tree"},"shapes":[s_ for s_ in p['shapes'] if not s_[1]['file'].startswith('trees_')],
  "trunks":[[r_[1][0],r_[1][1],round(r_[1][2]+3,2)] for r_ in rows],"forest":{"dir":"res://assets/world/coral_trees","trees":rows,"crowns":crowns}},open(OUT+'/profile.json','w'),separators=(',',':'))
print('level written:',len(rows),'trees,',len(crowns),'crowns that light the sand')
