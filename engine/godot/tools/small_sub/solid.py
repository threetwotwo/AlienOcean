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
A_=np.vstack(A_)
from scipy.ndimage import distance_transform_edt as edt
import wheels as wh
h=.03; lo,hi=np.array([-3.1,-.06,-1.6]),np.array([1.4,2.4,1.5]); g=[np.arange(l,u,h) for l,u in zip(lo,hi)]; X,Y,Z=np.meshgrid(*g,indexing='ij'); F=lambda *n: np.minimum.reduce([ch.FORMS[k](X,Y,Z) for k in n])
bare=np.minimum.reduce([ch.whole(X,np.abs(Y),Z),F('cowl','lampshell','tail_root'),F('fan')-.02,ch.tank(X,np.abs(Y),Z)]); q=np.sqrt((np.abs(Y)-ch.AX[1])**2+(Z-ch.AX[2])**2); bare=np.minimum(bare,np.maximum(q-.30,np.abs(X+.70)-.42)); bare=np.minimum(bare,np.maximum(q-.10,np.abs(X)-.2))      # the jets are solid too
bare=np.minimum(bare,np.maximum(np.sqrt((X-ch.AX[0])**2+(Z-ch.AX[2])**2)-.12,np.abs(np.abs(Y)-1.6)-.2)); ball=np.sqrt(X*X+Y*Y+Z*Z)-ch.R; solid=np.minimum(bare,ball)<0; D=edt(solid)*h; left=(bare<0)&(ball>.02); need=left.sum(); O=[(0.,0.,0.,ch.R)]; I=np.argwhere(left|((ball<0)&(ball>-.35))); C=lo+I*h; Rr=D[tuple(I.T)]+.045
U=np.argwhere(left); P=lo+U*h; free=np.ones(len(P),bool); from scipy.spatial import cKDTree
fan=(F('fan')<0)&(X<-1.95)&(Y>=0); a=np.argwhere(fan)*h+lo      # the fan is a thin sheet: a net of equal balls, not the largest that fit
while len(a): c=a[np.lexsort((a[:,2],a[:,0]))[0]]; k=np.linalg.norm(a[:,[0,2]]-(c[[0,2]]+[.07,.05]),axis=1)<.135; m=a[k].mean(0); O.append((m[0],0.,m[2],.14)); a=a[~k]
for w in range(16): O.append((ch.DK[0]+.285*np.cos(w*np.pi/8),.285*np.sin(w*np.pi/8),ch.DK[1]-.11,.10))      # the wall of Atlas's dock, and room for him inside it
O.append((ch.DK[0]+.02,0.,ch.DK[1]-.215,.13))
for s in (1,-1): O.append((.20,s*ch.AX[1],ch.AX[2],.20))
for o in O[1:]: free&=np.linalg.norm(P-o[:3],axis=1)>o[3]+.01
print('balls in the fan:',len(O)-1)
while free.sum()>.004*need and len(O)<188:
    T=cKDTree(P[free]); near=T.query(C,distance_upper_bound=.5)[0]; ok=np.flatnonzero(near<Rr); c=ok if len(ok)<5000 else np.random.default_rng(len(O)).choice(ok,5000,replace=False); n=np.array([len(k) for k in T.query_ball_point(C[c],Rr[c])]); k=c[n.argmax()]; x,y,z=C[k]; r=Rr[k]; y=0. if y<r*.35 else y; O+= [(x,s*y,z,r) for s in ((1,-1) if y>0 else (1,))]; free&=np.linalg.norm(P-[x,y,z],axis=1)>r
O=np.array(O); out=np.min([np.linalg.norm(P-o[:3],axis=1)-o[3] for o in O],0); print(f'{len(O)} balls; the furthest solid point outside them {out.max():.3f} m, 99 of 100 within {np.percentile(out,99):.3f}')
w=P[out>.12]; print('left over:',len(w),'of',len(P)); [print('  ',np.round(w[np.linalg.norm(w-c,axis=1)<.15].mean(0),2),(np.linalg.norm(w-c,axis=1)<.15).sum()) for c in w[np.random.default_rng(1).choice(len(w),min(14,len(w)),replace=False)]]
E=np.argwhere(~solid); Q=lo+E*h; far=D*0; Do=edt(~solid)*h; ins=np.min([np.linalg.norm(Q-o[:3],axis=1)-o[3] for o in O],0)<0; print(f'where a ball stands out into the water: at most {Do[tuple(E[ins].T)].max():.3f} m')
print('"hull_balls":',json.dumps([[round(-o[1],2),round(o[2],2),round(-o[0],2),round(o[3],2)] for o in O.tolist()]))
B2=[(-.60,-.30,.40,1.80),(.12,-.30,.32,1.80),(-1.05,-.30,.32,1.80),(-.20,-1.22,.17,.77),(-1.18,-1.22,.17,.77),(-.85,-.68,.52,.72),(-1.35,-.60,.36,.42)]; print('"probes":',json.dumps([[-1.75,-.56,.27,0.],[-2.45,-.42,.22,0.],[-2.45,-.80,.18,0.],[-.72,1.12,.24,0.]]+[[a,b_,c,s*e] for s in (1,-1) for a,b_,c,e in B2]))
G=np.array([[0,-1,0],[0,0,1],[-1,0,0]],float); print('"wheels":',json.dumps({k:np.round(G@np.array(wh.seat(*w).to_3x3().col[1]),4).tolist() for k,w in zip(('wheel_l','wheel_r','wheel_t'),wh.WAY)}))
rim=[]
for w in range(24):
    a=np.pi*w/12; u=np.array([-np.sin(a),0,-np.cos(a)]); l=A_-(np.array([0.,ch.DK[1]-.017,-ch.DK[0]])+[0,.318,0]+u*.11); h=np.hypot(l[:,0],l[:,2]); k=(h>.30)&(l@u>h*.990); rim.append(np.degrees(np.arctan2(-l[k,1],h[k])).min() if k.any() else 90.)
rim=np.array(rim); f=rim[::3].copy()
for _ in range(400):      # as high as the straight lines between the eight numbers stay under what the hull lets him see
    x=np.arange(24)/3; i=x.astype(int); t=x-i; says=f[i%8]*(1-t)+f[(i+1)%8]*t; e=np.maximum(says-rim-.2,0); np.subtract.at(f,i%8,e*(1-t)*.5); np.subtract.at(f,(i+1)%8,e*t*.5)
print('rim every 15 degrees:',rim.round(0).astype(int).tolist()); print('"dish_free":',np.floor(f).astype(int).tolist())
