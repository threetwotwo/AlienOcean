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
raw(SRC+'/gi/n_sapling.npz',['sapling']); SAP=(-5.8,6.9)      # in the lit sand, a stride from the stump's foot (nearer, its flare covers a small one)
# ---- what lives on the feet: small corals of the reef library in families of one kind and colour, on old wood and between the roots, thick at the giants, thin elsewhere; never in a door, a den or on her way
LIB=json.load(open(os.path.join(HERE,'assets','world','reef','lib_kit','library.json')))['meshes']; HAVE={f.rsplit('_l',1)[0] for f in os.listdir(os.path.join(HERE,'assets','world','reef','lib_kit','meshes'))}; BY={}
for k_,e in LIB.items():
    if k_ in HAVE and k_.endswith(('_v0','_v1')) and len([q for q in BY.get((e['kind'],e['tilt']),[]) if q[0].split('_v')[0]==k_.split('_v')[0]])<1: BY.setdefault((e['kind'],e['tilt']),[]).append((k_,e['D'],e['H']))
KINDS=[('leather',(6,14,3)),('fan',(11,10,3)),('finger',(3,6,14)),('staghorn',(4,2,11)),('wall_plates',(3,14,11)),('brain',(8,6,7)),('boulder',(6,7,4)),('table',(4,2,3))]; life=[]; lr=np.random.default_rng(77)
def feet(npz,x,y,z,s_,a,n_fam,homes=()):
    d=np.load(npz); V,F=d['V'],d['F']; T=V[F]; c=T.mean(1); keep=(c[:,1]*s_<3.4)&(c[:,1]*s_>.12)&(d['live'][F].max(1)<.05); T=T[keep]; c=c[keep]; nn=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); ar=np.linalg.norm(nn,axis=1)+1e-12; nn/=ar[:,None]
    for h_ in homes: far=np.linalg.norm(c-np.array(h_,float),axis=1)>1.9; c,nn,ar=c[far],nn[far],ar[far]
    cc,q=math.cos(math.radians(a)),math.sin(math.radians(a)); W=np.c_[x+s_*(cc*c[:,0]+q*c[:,2]),y+s_*(q*c[:,0]-cc*c[:,2]),z+s_*c[:,1]]; N_=np.c_[cc*nn[:,0]+q*nn[:,2],q*nn[:,0]-cc*nn[:,2],nn[:,1]]; up=W[:,2]-sand(W[:,0],W[:,1]); ok=(up>.05)&(N_[:,2]>-.15); W,N_,up,ar=W[ok],N_[ok],up[ok],ar[ok]
    if len(W)<50: return
    low=np.flatnonzero(up<.7); g_=W[lr.choice(low,1500)].copy() if len(low) else W[:0].copy(); th=lr.uniform(0,6.283,len(g_)); g_[:,:2]+=np.c_[np.cos(th),np.sin(th)]*lr.uniform(.25,1.7,len(g_))[:,None]; g_[:,2]=sand(g_[:,0],g_[:,1])      # and the sand between the roots
    W=np.r_[W,g_]; N_=np.r_[N_,np.tile([0.,0.,1.],(len(g_),1))]; up=np.r_[up,np.zeros(len(g_))]; ar=np.r_[ar,np.full(len(g_),.6*ar.sum()/max(len(g_),1))]
    p_=ar*np.exp(-up/1.3)*(.35+N_[:,2].clip(0)); p_/=p_.sum(); t_=cKDTree(W); mine=[]
    for _ in range(n_fam):
        i=lr.choice(len(W),p=p_); kd,tones=KINDS[lr.integers(len(KINDS))] if N_[i,2]>.6 else (KINDS[1],KINDS[4])[lr.integers(2)]; tone=int(tones[lr.integers(3)]); near_=t_.query_ball_point(W[i],lr.uniform(1.2,2.6)); big=lr.integers(5,16)
        for j in lr.permutation(near_)[:140]:
            if sum(m[3]==i for m in mine)>=big: break
            if kd not in ('fan','wall_plates') and N_[j,2]<.45: continue      # heads and bushes sit on ledges; only fans and plates hold on a wall
            t=0 if N_[j,2]>.86 else 45 if N_[j,2]>.38 else 90; L_=BY.get((kd,t)) or BY.get((kd,45)); size=min(max(float(np.exp(lr.normal(-.45,.5))),.22),1.7); L_=sorted(L_,key=lambda q:abs(math.log(size/q[1])))[:2]; k_,D,H_=L_[lr.integers(len(L_))]; size=min(size,1.6*D)      # drawn width, m
            if any(np.hypot(*(W[j]-m[0])[:2])+abs(W[j][2]-m[0][2])*.5<.40*(size+m[1]) for m in mine) or trail.query(W[j][:2])[0]<1.2+.5*size: continue
            mine.append((W[j],size,k_,i)); life.append([k_,[round(float(v),2) for v in W[j]-.02*N_[j]],[round(float(v),2) for v in N_[j]],round(size/D,3),tone,round(float(lr.uniform(.85,1.12)),2)])
for x,y,n,a,r in G: feet(SRC+'/gi/n_%s.npz'%n,x,y,float(sand(x,y)[0])-.05,1,a,{'grandmother':46,'sisters':28,'fallen':30,'tiptoe':18}[n],[v for v in json.load(open(SRC+'/grown/coral_tree_%s.json'%n))['homes'].values()])
for x,y,n,s_,a in trees: feet(SRC+'/wood/%s.npz'%n,x,y,float(sand(x,y)[0])-.1*s_-.1,s_,a,int(lr.integers(1,4)) if s_*SHAPE[n][0]<7 else int(lr.integers(4,11)))
print('small corals at the feet:',len(life))
crowns=[[x,y,r2(sand(x,y)[0]+(9 if r>9 else 7))] for x,y,r in C if r>6.5]
OUT=os.path.join(HERE,'sandboxes','coral_trees'); os.makedirs(OUT,exist_ok=True); cave=dict(p['cave'])
FAR=[  # far groups of fish (adapters/godot/far_life.gd): round the gate of the Sisters, and over the crowns before the Long Wall. The hole of light with the stump and the glide out stay empty, for rest. Moved? tests/test_far_place.gd
    {"species": "lutjanus_kasmira", "n": 160, "way": [[24.5, 13.2, -16.8], [26.6, 16.6, -16.9], [31.5, 18.0, -16.8], [37, 20.0, -16.6], [42.5, 19.6, -16.4], [43.5, 16.8, -16.4], [37, 16.4, -16.8], [30.5, 15.6, -17.0], [26.6, 12.4, -17.0]], "long": 7, "wide": 1.0, "speed": 0.45, "seed": 41, "start": 0.42, "body_m": 0.24},
    {"species": "lutjanus_kasmira", "n": 150, "way": [[56, -4.5, -4.0], [60.5, -6.5, -3.8], [58, -13, -3.8], [53.5, -21, -4.4], [49.5, -20, -4.2], [52, -12, -3.8]], "long": 8, "wide": 1.1, "speed": 0.5, "seed": 42, "start": 0.0, "body_m": 0.26},
    {"species": "lutjanus_kasmira", "n": 120, "way": [[56, -4.5, -4.0], [60.5, -6.5, -3.8], [58, -13, -3.8], [53.5, -21, -4.4], [49.5, -20, -4.2], [52, -12, -3.8]], "long": 8, "wide": 1.1, "speed": 0.5, "seed": 43, "start": 0.5, "body_m": 0.26}]
ROUND={"seed":5,"species":"longfin_batfish","label":"Longfin batfish","gate":2,"way":[[43.0,6.5,-18.2],[37.9,7.1,-19.0],[33.0,8.0,-19.3],[28.1,8.9,-19.0],[24.0,11.5,-18.0],[26.5,17.5,-17.6],[34.6,19.5,-17.4],[42.0,14.5,-17.6]],"body":"batfish","long":0.58,"params":{"n":8,"young_of":{"7":2}},"forms":{"1":{"form":"old","label":"Old longfin batfish"},"7":{"form":"young","label":"Young longfin batfish"}}}  # seven batfish, one of them old, and a young one under the belly of the largest, on their round through the gate of the two leaning trees (2 Jan, Gary's cards)
SCHOOLS=[{"species":"wrasse","at":[50.3,17.8,-19.4],"count":5,"seed":4,"home_r":2.0,"label":"Moon wrasse","doing":"busy over the corals","forms":{"0":{"form":"male","label":"Moon wrasse, the blue male"}}},{"species":"triggerfish","at":[40.0,-11.0,-19.5],"count":1,"seed":3,"home_r":1.8,"wears":"rhinecanthus_aculeatus_nemo/rare","label":"Golden Picasso triggerfish","doing":"keeping its ground"}]  # four moon wrasses and their one blue male over the small corals; the only gold triggerfish of the game, off her way behind the rocks (2 Jan, Gary's card "All of them")
DUO=[{"species":"hymenocera_picta","body":"harlequin_shrimp","label":"Harlequin shrimp","seed":3,"file":"res://world_dress/coral_trees_shrimps.json","params":{"table_r":0.062,"span":0.07},"meal":0.9}]  # the harlequin pair on the sand between the violet roots (blockout_duo.gd); roots or sand moved there? tools/blockout/home_place.gd finds the place again
DWELL=[{"mind":"nester","grain":[0.88,1.06,1.04],"species":"titan_triggerfish","label":"Titan triggerfish","seed":1,"file":"res://world_dress/coral_trees_nest.json"}]  # the mother titan triggerfish and her nest on the open sand in the east (2 Jan, Gary's card "Yes, put her in"); sand moved there? tools/blockout/nest_dish.py lays the nest anew
json.dump({"schema":"sandbox-profile/1","level":"kit-level/1","id":"coral_trees","swimmer":"girl","base":"res://sandboxes/grey_trees/profile.json","light":"coral_trees","light_grid":"res://assets/world/coral_trees/light.res","hour":16.0,"deep":.72,"round":ROUND,"duo":DUO,"dwell":DWELL,"beside":["../coral_trees/nest_place.json"],"far_life":FAR,"schools":SCHOOLS,"note":"The coral trees as a real place: four giants and a forest round them, real sand. Written by tools/blockout/coral_trees_level.py; edit that, not this.",
  "skins":{"ground":"sand","wall.b64":"rock","stump.b64":"tree"},"shapes":[s_ for s_ in p['shapes'] if not s_[1]['file'].startswith('trees_')],
  "shells":"res://world_dress/coral_trees_shells.json","trunks":[[r_[1][0],r_[1][1],round(r_[1][2]+3,2)] for r_ in rows],"forest":{"dir":"res://assets/world/coral_trees","trees":rows,"crowns":crowns,"life":life,"sapling":["sapling",[*SAP,r2(sand(*SAP)[0])]]}},open(OUT+'/profile.json','w'),separators=(',',':'))
print('level written:',len(rows),'trees,',len(crowns),'crowns that light the sand')
