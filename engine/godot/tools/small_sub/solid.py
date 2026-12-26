"""solid.py OUT_DIR: the numbers of core/m09_vessel/small_sub.json that follow from the drawn hull: hull_balls (what is solid), probes (where the pilot's sense of room is asked), dish_free (how far below level Atlas sees from the lid).
Prints them as json lines and how well the balls fit: the furthest hull point outside them, and how far a ball stands out where no hull is. Game axes."""
import sys,os,json,struct,numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); import chassis as ch
b=open(sys.argv[1]+'/small_sub_0.glb','rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); B=b[28+n:]; H=[]; A_=[]
def get(i): a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; t={5126:'<f4',5121:'u1',5125:'<u4'}[a['componentType']]; k={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]; return np.frombuffer(B,t,a['count']*k,v['byteOffset']).reshape(-1,k)
for q in j['nodes']:
    for p in j['meshes'][q['mesh']]['primitives']:
        V=get(p['attributes']['POSITION'])+np.array(q['translation']); A_.append(V)
        if j['materials'][p['material']]['name']=='hull' and q['name']=='body': H.append(V)
H=np.vstack(H); A_=np.vstack(A_); L=[]
def way(P,R,n,lo=0.,hi=1.,k=1.):
    for t in np.linspace(lo,hi,n): i=t*(len(P)-1); q=[np.interp(i,range(len(P)),P[:,a]) for a in range(3)]; L.append((q[0],q[1],q[2],k*float(np.interp(t,np.linspace(0,1,len(R)),R))))
way(ch.ARM,ch.ARM_R,9,.06,.97); L.append((-1.52,1.10,-.52,.50)); L.append((-.46,.66,-1.20,.14)); L.append((-1.10,1.34,-.20,.16)); L.append((-.62,.93,-.86,.12)); L.append((-1.74,.17,-.70,.16)); L.append((0.,0.,1.225,.11)); L.append((ch.LIFT[0],ch.LIFT[1],-.36,.30)); L.append((ch.LIFT[0],ch.LIFT[1],-.60,.30))
for f in (15,26,37,47): a=np.radians(f); L.append((1.265*np.cos(a),1.265*np.sin(a),ch.Z_L,.235))
way(ch.RIB,np.array(ch.RIB_W),9,.12,1.,.92); way(ch.P_([(x,ch.TANK[0],ch.TANK[1]) for x in (-1.38,.90)],24),[.165,.165],7)
for P in ch.LEGS: way(P,[.17,.13,.13],2,.15,.65)
M=[(1.215,0,-.63,.165),(1.20,.2,-.625,.165),(1.07,.16,-.90,.12),(.95,.18,-1.05,.13),(.62,0,-1.17,.24),(-1.36,0,-.62,.36),(-1.38,.3,-.60,.40),(.50,0,-1.27,.20),(.30,.16,-1.26,.18),(.80,.18,-1.17,.19),(-1.36,0,-1.06,.19),(-1.34,.3,-1.06,.17)]; L+=[(x,y,z,r) for x,y,z,r in M]
for a in range(0,181,45): L.append((.36*np.cos(np.radians(a)),.36*np.sin(np.radians(a)),1.20,.11))
for a in range(-10,200,30): 
    q=np.radians(a); x,y=ch.DOOR+.56*np.cos(q),.56*np.sin(q)
    if y>-.05: L.append((x,max(y,0.),-1.05,.13))
for x in (.1,.4): L+=[(x,.2,-1.08,.14),(x,.42,-1.05,.12)]
O=[(0.,0.,0.,1.15)]
for x,y,z,r in L:
    for s in ((1,-1) if y>.02 else (1,)): O.append((-y*s,z,-x,r))
O=np.array(O); d=np.min(np.linalg.norm(H[:,None]-O[None,:,:3],axis=2)-O[:,3],axis=1) if len(H)*len(O)<4e7 else None; i=d.argsort()[::-1]
print('"hull_balls":',json.dumps(np.round(O,2).tolist())); out=[(round(float(d[k]),3),H[k].round(2).tolist()) for k in i[:600:60]]
from scipy.spatial import cKDTree
T=cKDTree(A_); D=np.random.default_rng(1).normal(size=(400,3)); D/=np.linalg.norm(D,axis=1)[:,None]; fat=[]
for k,o in enumerate(O[1:]):
    p=o[:3]+D*o[3]; free=np.min(np.linalg.norm(p[:,None]-np.delete(O,k+1,0)[None,:,:3],axis=2)-np.delete(O,k+1,0)[:,3],axis=1)>0; f=np.stack([ch.FORMS[m](-p[:,2],-p[:,0],p[:,1]) for m in ('chassis','cover_top','cover_low')]).min(0); q=T.query(p)[0]; e=np.where(free&(f>0),q,0); fat.append((round(float(e.max()),3),o.round(2).tolist()))
print(len(O),'balls; hull points outside them:',out[:6]); print('balls that stand out (tubes have few points, see them apart):',sorted([q for q in fat if q[1][1]>-1.3],reverse=True)[:6])
P=[(1.27,-.52,.27,.35),(1.05,-.52,.29,.82),(.60,-.48,.36,1.28),(-.30,-.50,.45,1.42),(-1.15,-.55,.48,1.05),(-1.50,-.52,.48,1.10),(.80,-1.42,.18,.95),(-.25,-1.42,.18,.95),(-1.35,-1.42,.18,.95)]; print('"probes":',json.dumps([[-1.45,-.60,.38,0.],[1.24,-.63,.18,0.],[.62,-1.17,.26,0.],[0.,1.20,.20,0.]]+[[a,b_,c,s*e] for s in (1,-1) for a,b_,c,e in P]))
rec=json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../core/m09_vessel/small_sub.json'))); f=[]
rim=[]
for w in range(24):
    a=np.pi*w/12; u=np.array([-np.sin(a),0,-np.cos(a)]); l=A_-(np.array(rec['dish'])+[0,.318,0]+u*.11); h=np.hypot(l[:,0],l[:,2]); k=(h>.30)&(l@u>h*.990); rim.append(np.degrees(np.arctan2(-l[k,1],h[k])).min() if k.any() else 90.)
rim=np.array(rim); f=rim[::3].copy()
for _ in range(400):      # as high as the straight lines between the eight numbers stay under what the hull lets him see
    x=np.arange(24)/3; i=x.astype(int); t=x-i; says=f[i%8]*(1-t)+f[(i+1)%8]*t; e=np.maximum(says-rim-.2,0); np.subtract.at(f,i%8,e*(1-t)*.5); np.subtract.at(f,(i+1)%8,e*t*.5)
print('rim every 15 degrees:',rim.round(0).astype(int).tolist()); print('"dish_free":',np.floor(f).astype(int).tolist())
