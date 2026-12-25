"""step 3: joints for the light girl. Every point gets the joints of the body under it, the skirt and the hair get joints of their own; writes girl.glb + girl_bind.json
Godot axes: (x,y,z) of the builder -> (-x, z, y)"""
import sys,os,json,struct,pickle,time,numpy as np; sys.path[:0]=['/home/user/gd','/home/user/gd/game']
from scipy.spatial import cKDTree; from scipy.sparse import coo_matrix,diags; import low,body as B
from lib import ss
OUT=sys.argv[1] if len(sys.argv)>1 else '/tmp/game'; T0=time.time(); HK=1.24
REP='/home/user/alienocean/engine/godot/assets/girl/route_a/'; BIND=json.load(open(REP+'girl_body_bind.json')); LEN=json.load(open(REP+'girl_route_a_lengths.json'))['measured']
BV,BF,W,J=pickle.load(open('/home/user/gd/base.pkl','rb')); G=pickle.load(open('/tmp/baked.pkl','rb')); g3=lambda v:np.stack([-v[...,0],v[...,2],v[...,1]],-1); un=lambda v:np.stack([-v[...,0],v[...,2],v[...,1]],-1)
body=np.array(sorted(set(i for i,w in W['body']))); nb,M=B.weights(W,J,len(BV)); M=M[body]; P0=BV[body].copy(); ok=M.sum(1)>0.5; P0,M=P0[ok],M[ok]
BONES=[b for b in BIND['bones']]; SK=[];  IX={b:i for i,b in enumerate(BONES)}; NB=len(BONES)
fr={n:np.array([BIND['bones'][n][k] for k in 'oxyz'],float) for n in BIND['bones']}
# her own neck: the base body is a child with a small head, its skull turned about a point under her jaw. m up from and behind spine_03 (audit of 25 Dec; body_lengths.gd reads the same block)
NECK=dict(base_up=.098,base_back=.034,upper_up=.183,upper_back=.024,head_up=.263,head_back=.002); _s=fr['spine_03'][0]
for n,k in (('neck_lower','base'),('neck_upper','upper'),('head','head')): fr[n][0]=[0,_s[1]+NECK[k+'_up'],_s[2]+NECK[k+'_back']]
for n,c in (('neck_lower','neck_upper'),('neck_upper','head')): y=fr[c][0]-fr[n][0]; fr[n][2]=y/np.linalg.norm(y); fr[n][3]=np.cross(fr[n][1],fr[n][2])
# her hands are 1.24 of the base body's: the finger joints stand further out on the same hand
for sd in 'lr':
    wr=g3(np.asarray(J['hand_'+sd][0],float))
    for n in fr:
        if n.endswith('_'+sd) and n.split('_')[0] in ('index','middle','ring','pinky','thumb','hand'): fr[n][0]=wr+HK*(fr[n][0]-wr)
def split(P,M_):      # the base body's joints -> ours: neck in two, forearm in four
    O=np.zeros((len(P),NB)); gp=g3(P)
    for k,b in enumerate(nb):
        w=M_[:,k]
        if not w.any(): continue
        if b=='neck_01':
            a,e=[np.asarray(J[b][i],float) for i in (0,1)]; t=ss(.25,.75,((P-a)@(e-a))/((e-a)@(e-a))); O[:,IX['neck_lower']]+=w*(1-t); O[:,IX['neck_upper']]+=w*t
        elif b.startswith('lowerarm_'):
            f=fr[b]; t=np.clip((gp-f[0])@f[2]/LEN['forearm_len'],0,1)*3; names=[b]+['lowerarm_tw%d_%s'%(i,b[-1]) for i in (1,2,3)]
            for i,n in enumerate(names): O[:,IX[n]]+=w*np.clip(1-np.abs(t-i),0,1)
        elif b in IX: O[:,IX[b]]+=w
        elif b=='Root': O[:,IX['pelvis']]+=w
    return O
tree=cKDTree(P0); fing=np.array([b.split('_')[0] in ('index','middle','ring','pinky','thumb','hand') for b in nb]); Mb=M.copy()
handpt=M[:,fing].sum(1)>0.5; PH=P0.copy()
for sd in 'lr': wr=np.asarray(J['hand_'+sd][0],float); s=np.sign(wr[0]); m=handpt&(P0[:,0]*s>0); PH[m]=wr+HK*(P0[m]-wr)
handtree=cKDTree(PH[handpt]); armM=M.copy()
for sd in 'lr':      # what a sleeve lies on: no fingers, no hand, only the forearm
    hs=[k for k,b in enumerate(nb) if b.endswith('_'+sd) and fing[k]]; armM[:,nb.index('lowerarm_'+sd)]+=armM[:,hs].sum(1); armM[:,hs]=0
def near(t,A,p,k=8): d,j=t.query(p,k=k,workers=-1); w=1/(d+.004)**2; w/=w.sum(1)[:,None]; return (A[j]*w[...,None]).sum(1)
def smooth(Wt,T,V,it,fix=None):
    _,i=np.unique(np.round(V*1e5).astype(np.int64),axis=0,return_inverse=True); i=i.ravel(); n=i.max()+1; e=i[np.vstack([T[:,[0,1]],T[:,[1,2]],T[:,[2,0]]])]; A=coo_matrix((np.ones(2*len(e)),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),shape=(n,n)).tocsr(); A.data[:]=1; A=diags(1/np.maximum(np.asarray(A.sum(1)).ravel(),1))@A
    X=np.zeros((n,Wt.shape[1])); X[i]=Wt
    for _ in range(it): X=.5*X+.5*(A@X)
    return X[i]
def one(n,d): o=np.zeros((n,NB)); [o.__setitem__((slice(None),IX[b]),w) for b,w in d.items()]; return o
belt=np.array([0.,-.010]); ang=lambda p:np.arctan2(p[:,0]-belt[0],-(p[:,1]-belt[1]))%(2*np.pi)
PACK={'spine_01':.55,'spine_02':.45}; WAIST={'pelvis':.55,'spine_01':.45}; HZ=.912
JT,JZ0,JZ1,JN=[float(x) for x in os.environ.get('JK','1,.860,.790,40').split(',')]
def jacket(p):      # from the belt down it goes over from the waist to what the hips and thighs under it do, all the way: a raised thigh takes the band along
    t=JT*ss(JZ0,JZ1,p[:,2])[:,None]; return one(len(p),WAIST)*(1-t)+split(p,near(tree,armM,p,int(JN)))*t
part=lambda *n: cKDTree(np.vstack([q0['V'][np.isin(q0['own'],[i for i,x in enumerate(q0['names']) if x in n])] for q0 in (G['suit'],)]))
ON=dict(collar=part('collar'),pack=part('pack','packrim','packwall','petal0','petal1','petal2','petal3','petal4'),belt=part('belt'))
def under(p,q):      # cloth that lies under something fastened to her moves with that thing, not with the arm or the spine by itself: under belt and jacket, under the pack, round the collar's foot
    if os.environ.get('UNDER')=='0': return q
    arm=np.abs(p[:,0])>.19; z=p[:,2]; k=ss(.990,.925,z)*ss(.770,.800,z)*~arm; q=q*(1-k)[:,None]+jacket(p)*k[:,None]
    k=ss(.070,.018,ON['pack'].query(p)[0])*(p[:,1]>.03)*ss(.93,.97,z)*~arm; q=q*(1-k)[:,None]+one(len(p),PACK)*k[:,None]
    k=ss(.080,.022,ON['collar'].query(p)[0]); return q*(1-k)[:,None]+one(len(p),{'spine_03':.9,'neck_lower':.1})*k[:,None]
def weights_of(name,p,T):
    n=len(p); a=name.split('_')[0]
    if name.startswith(('pack','light','petal','thr')) and a!='throat': return one(n,PACK)
    if a in ("jacket","hem","cord"): q=jacket(p); k=ss(.090,.012,ON["pack"].query(p)[0])*(p[:,1]>.03)*ss(.745,.785,p[:,2]); return q*(1-k)[:,None]+one(n,PACK)*k[:,None]
    if a=="belt": k=ss(.090,.012,ON["pack"].query(p)[0])*(p[:,1]>.03); return one(n,WAIST)*(1-k)[:,None]+one(n,PACK)*k[:,None]
    if a in ('band','chinband','pad','cushion','hinge','cap','capslot','caplight','gasket','lipin','throat','teeth','tongue','lash','brow','moist','film'): return one(n,{'head':1.})
    if a in ('cuff','wristring','wristline'): return one(n,{'lowerarm_tw3_'+name[-1]:1.})
    if name=='skin_hands':      # what is inside the cuff stays with the forearm: a bent hand pushed its wrist out through the knit
        q=smooth(split(p,near(handtree,M[handpt],p,6)),T,p,3)
        for s in 'lr': m=np.sign(p[:,0])==np.sign(J['hand_'+s][0][0]); w,d=J['hand_'+s][0],J['hand_'+s][0]-J['lowerarm_'+s][0]; h=(p-w)@(d/np.linalg.norm(d)); k=(ss(.012,-.005,h)*m)[:,None]; q=q*(1-k)+one(n,{'lowerarm_tw3_'+s:1.})*k
        return q
    if name=='skin_head':
        o=split(p,near(tree,M,p)); x,y,z=p.T      # the skull begins on a slant, from under her chin up to the hairline; below it the two neck bones share the turn, so the nape bends over its whole length
        zs=np.interp(y,[-.06,.07],[1.258,1.332]); h=ss(zs-.040,zs+.012,z); up=ss(1.258,1.306,z); lo=ss(1.192,1.238,z); keep=np.clip(1-lo,0,1)[:,None]
        nk=one(n,{'neck_lower':1.})*(1-up)[:,None]+one(n,{'neck_upper':1.})*up[:,None]; nk=o*keep+nk*(1-keep); return smooth(nk*(1-h)[:,None]+one(n,{'head':1.})*h[:,None],T,p,4)
    if a=='collar': t=ss(1.18,1.25,p[:,2])[:,None]; return one(n,{'spine_03':.75,'neck_lower':.25})*(1-t)+one(n,{'spine_03':.3,'neck_lower':.7})*t
    if a=='sole': s=name[-1]; b=J['ball_'+s][0]; t=ss(b[1]+.022,b[1]-.022,p[:,1])[:,None]; return one(n,{'foot_'+s:1.})*(1-t)+one(n,{'ball_'+s:1.})*t
    q=split(p,near(tree,armM,p,12)); q=smooth(q,T,p,{'suit':14,'strap':14}.get(a,6))
    if a in ('suit','strap'): q=under(p,q)
    if a=='strap': t=ss(.06,.115,p[:,1])[:,None]*ss(1.2,1.1,p[:,2])[:,None]; q=q*(1-t)+one(n,PACK)*t
    if a in ('patch','pocket','pocketbtn'): q[:]=q.mean(0)
    if a=='suit':      # between the legs the cloth goes over from one thigh to the other on a hand's width and stays a little with her hips; on 20 mm it turned inside out in a long stride
        x,z=p[:,0],p[:,2]; r=p[:,0]*np.sign(J['thigh_l'][0][0]); l=ss(-.045,.045,r)[:,None]; k=(ss(.055,.020,np.abs(x))*ss(.505,.550,z)*ss(.80,.72,z))[:,None]; h=float(os.environ.get('SEAM','.35')); q=q*(1-k)+(one(n,{'pelvis':h})+(1-h)*(one(n,{'thigh_l':1.})*l+one(n,{'thigh_r':1.})*(1-l)))*k
    return q
def four(Wt):
    i=np.argsort(-Wt,axis=1)[:,:4]; w=np.take_along_axis(Wt,i,1); w/=w.sum(1)[:,None]; q=np.floor(w*65535+.5); q[:,0]+=65535-q.sum(1); return i.astype(np.uint8),q.astype(np.uint16)
def cluster(V,T,h):      # one point a cell: from 13 m a cell is a pixel
    _,i=np.unique(np.floor(V/h).astype(np.int64),axis=0,return_inverse=True); i=i.ravel(); n=i.max()+1; c=np.zeros((n,3)); np.add.at(c,i,V); c/=np.bincount(i)[:,None]; d=((V-c[i])**2).sum(1); o=np.lexsort((d,i)); rep=np.full(n,-1); rep[i[o][::-1]]=o[::-1]; X=rep[i][T]; X=X[(X[:,0]!=X[:,1])&(X[:,1]!=X[:,2])&(X[:,0]!=X[:,2])]; _,k=np.unique(np.sort(X,axis=1),axis=0,return_index=True); return X[k]
KIND={'shell':(1.,0,0),'light':(0,1.,0),'matte':(0,0,1.),'hair':(0,0,1.),'skin':(0,0,0),'suit':(0,0,0)}; meshes=[]
def mesh(name,V,N,T,Wt=None,UV=None,UV2=None,C=None,TA=None,shape=None,idx=None): meshes.append(dict(name=name,V=g3(V),N=g3(N),T=T[:,[0,2,1]] if False else T,W=Wt,UV=UV,UV2=UV2,C=C,TA=TA,shape=shape))
for g in ('suit','skin'):
    q=G[g]; V,T=q['V'],q['T']; Wt=np.zeros((len(V),NB)); own=q['own']
    for i,n in enumerate(q['names']): m=np.flatnonzero(own==i); r=np.full(len(V),-1); r[m]=np.arange(len(m)); Wt[m]=weights_of(n,V[m],r[T[q['pid']==i]])
    C=np.array([KIND[k] for k in q['kind']],np.float32)[own]
    if g=='skin': C[:,0]=np.isin(own,[i for i,n in enumerate(q['names']) if n in ('teeth','moist','tongue')])      # wet
    q['Wt']=Wt; TA=np.c_[g3(q['TU']),-q['W']]      # the axes change hands with the mirror, so the sign does too
    sh={k:g3(v) for k,v in q['shape'].items()} if q['shape'] else None
    # far versions share the points
    lv=[T]
    att=np.hstack([q['N'],q['UV']*2]).astype(np.float32)
    for n in ((13000,) if g=='suit' else (5200,)): Tn=low.LODS.simplify_attr(T.reshape(-1).astype(np.uint32),V.astype(np.float32),att,[.3]*3+[.5]*2,np.zeros(len(V),np.uint8),n*3,.3).reshape(-1,3); lv.append(Tn)
    print(g,[len(t) for t in lv],round(time.time()-T0))
    # the farthest one gives up the paint sheet for colour on its points, so nothing holds the sheet's seams open
    _,fi,iv=np.unique(np.round(V*1e5).astype(np.int64),axis=0,return_index=True,return_inverse=True); Tw=fi[iv.ravel()][T]; Tw=Tw[(Tw[:,0]!=Tw[:,1])&(Tw[:,1]!=Tw[:,2])&(Tw[:,0]!=Tw[:,2])]; far=cluster(V,Tw,.021 if g=='suit' else .017); u=np.unique(far); r=np.full(len(V),-1); r[u]=np.arange(len(u)); mesh('girl_%s_LOD2'%g,V[u],q['N'][u],r[far],Wt[u],None,None,np.sqrt(np.clip(q['C'][u],0,1)))
    for l,t in enumerate(lv[:2]):
        u=np.unique(t); r=np.full(len(V),-1); r[u]=np.arange(len(u)); mesh('girl_%s_LOD%d'%(g,l),V[u],q['N'][u],r[t],Wt[u],q['UV'][u],None,C[u],TA[u],{k:v[u] for k,v in sh.items()} if sh and l==0 else None)
# the glass
from place import tri,outward
def slim(p,n): V=np.asarray(p[1],float); T=outward(V,tri(p[2]).astype(np.int32)).astype(np.int64); N=B.normals(V,T); C=np.asarray(p[3],float); C=np.tile(C,(len(V),1)) if C.ndim==1 else C[:,:3]; L=low.light(V,T,N,C,n,wC=.1,err=.3); u=np.unique(L); r=np.full(len(V),-1); r[u]=np.arange(len(u)); return V[u],N[u],C[u],r[L]
for p in pickle.load(open('/tmp/film.pkl','rb')): V,N,C,T=slim(p,1200); mesh('girl_film',V,N,T,one(len(V),{'head':1.}))
ey=pickle.load(open('/tmp/eyes.pkl','rb')); eyes={}
for sd in 'lr': V,N,C,T=slim(ey['eyeball_'+sd],1500); mesh('girl_eye_'+sd,V,N,T,None,C[:,:2],np.c_[C[:,2],C[:,2]*0]); eyes[sd]=g3(np.asarray(ey['eyeframe_'+sd][1],float)).round(6).tolist()
FT={}
for sd in 'lr':      # what she stands on: the sole of her boot, in the foot joint's own frame (as tools/girl_route_a/export_body.py measures the bare foot)
    q=G['suit']; k=q['names'].index('sole_'+sd); P=g3(q['V'][q['own']==k]); an=fr['foot_'+sd][0]; fy0=fr['ball_'+sd][0]-an; fy0[1]=0; fy0/=np.linalg.norm(fy0); up=np.array([0,1.,0]); fx=np.cross(fy0,up); L=np.stack([(P-an)@fx,(P-an)@fy0,(P-an)@up],1); h=L[L[:,1]<0]; t=L[L[:,1]>.07]; h=h[h[:,2].argmin()]; t=t[t[:,2].argmin()]; pt=np.arctan2(t[2]-h[2],t[1]-h[1]); fy=fy0*np.cos(pt)+up*np.sin(pt); fz=np.cross(fx,fy)
    for n in ('foot_','ball_'): fr[n+sd][1:]=fx,fy,fz
    L=np.stack([(P-an)@fx,(P-an)@fy,(P-an)@fz],1); un=L[:,2].min(); con=L[L[:,2]<un+.006]; hy,ty=con[:,1].min(),con[:,1].max()
    def wide(y): r=con[np.abs(con[:,1]-y)<.012]; return float(min(r[:,0].max(),-r[:,0].min())) if len(r) else 0.
    bl=np.array([(fr['ball_'+sd][0]-an)@a for a in (fx,fy,fz)]); FT[sd]=dict(ankle_h=-un,heel_y=hy,toe_y=ty,heel_corner_in=.024,hw_heel=wide(hy+.024),toe_corner_in=.030,hw_toe=wide(ty-.030),ball_y=bl[1],ball_z=bl[2],heel_back=-L[:,1].min(),toe_tip=L[:,1].max(),half_width=np.ptp(L[:,0])/2,pitch_deg=np.degrees(pt)); print('foot',sd,{a:round(float(b),4) for a,b in FT[sd].items()})
FOOT={k:float((FT['l'][k]+FT['r'][k])/2) for k in FT['l']}
pickle.dump(dict(G=G,BONES=BONES),open('/tmp/rigged.pkl','wb'))
# her hair is its own thing since 25 Dec 2026: locks.py, adapters/godot/girl_hair.gd
# ---- glb
buf=bytearray(); views=[]; acc=[]
def put(a,ct,ty,target=None,norm=False,mm=False):
    while len(buf)%4: buf.append(0)
    b=a.tobytes(); views.append({k:v for k,v in dict(buffer=0,byteOffset=len(buf),byteLength=len(b),target=target).items() if v is not None}); buf.extend(b); d=dict(bufferView=len(views)-1,componentType=ct,count=len(a),type=ty)
    if norm: d['normalized']=True
    if mm: d['min']=a.min(0).tolist(); d['max']=a.max(0).tolist()
    acc.append(d); return len(acc)-1
f4=lambda a:np.ascontiguousarray(a,'<f4'); nodes=[]; gm=[]; ibm=np.zeros((NB,4,4),np.float32)
for b,i in IX.items():
    o,x,y,z=fr[b]; R=np.stack([x,y,z],1); u,s,vt=np.linalg.svd(R); R=u@vt; m=np.eye(4); m[:3,:3]=R; m[:3,3]=o; ibm[i]=np.linalg.inv(m).T; nodes.append(dict(name=b,matrix=[float(k) for k in m.T.reshape(-1)]))
ib=put(ibm,5126,'MAT4')
for q in meshes:
    n=q['N']/np.maximum(np.linalg.norm(q['N'],axis=1),1e-9)[:,None]; a=dict(POSITION=put(f4(q['V']),5126,'VEC3',34962,mm=True),NORMAL=put(f4(n),5126,'VEC3',34962))
    if q['TA'] is not None: a['TANGENT']=put(f4(q['TA']),5126,'VEC4',34962)
    if q['UV'] is not None: a['TEXCOORD_0']=put(f4(q['UV']),5126,'VEC2',34962)
    if q['UV2'] is not None: a['TEXCOORD_1']=put(f4(q['UV2']),5126,'VEC2',34962)
    if q['C'] is not None: c=q['C'] if q['C'].shape[1]==4 else np.c_[q['C'],np.ones(len(q['C']))]; a['COLOR_0']=put(np.ascontiguousarray((np.clip(c,0,1)*255+.5).astype(np.uint8)),5121,'VEC4',34962,True)
    if q['W'] is not None: i,w=four(q['W']); i[w==0]=0; a['JOINTS_0']=put(np.ascontiguousarray(i),5121,'VEC4',34962); a['WEIGHTS_0']=put(np.ascontiguousarray(w),5123,'VEC4',34962,True)
    pr=dict(attributes=a,indices=put(np.ascontiguousarray(q['T'].astype('<u4').reshape(-1)),5125,'SCALAR',34963)); d=dict(name=q['name'],primitives=[pr])
    fv=q['V'][q['T']]; assert ((np.cross(fv[:,1]-fv[:,0],fv[:,2]-fv[:,0])*n[q['T'][:,0]]).sum(1)>0).mean()>.7,(q['name'],'inside out')
    if q['shape']: pr['targets']=[dict(POSITION=put(f4(v),5126,'VEC3',34962,mm=True)) for v in q['shape'].values()]; d['weights']=[0]*len(q['shape']); d['extras']=dict(targetNames=list(q['shape']))
    gm.append(d); nd=dict(name=q['name'],mesh=len(gm)-1); 
    if q['W'] is not None: nd['skin']=0
    nodes.append(nd); print('%-18s %6d points %6d triangles'%(q['name'],len(q['V']),len(q['T'])))
sk=len(nodes); nodes.append(dict(name='girl_rig',children=list(range(NB)))); js=dict(asset=dict(version='2.0',generator='girl game/rig.py'),scene=0,scenes=[dict(nodes=[sk]+list(range(NB,sk)))],nodes=nodes,meshes=gm,skins=[dict(joints=list(range(NB)),inverseBindMatrices=ib,skeleton=sk)],accessors=acc,bufferViews=views,buffers=[dict(byteLength=len(buf))])
j=json.dumps(js,separators=(',',':')).encode(); j+=b' '*(-len(j)%4); buf+=b'\0'*(-len(buf)%4); import os; os.makedirs(OUT,exist_ok=True)
open(OUT+'/girl.glb','wb').write(struct.pack('<4sII',b'glTF',2,28+len(j)+len(buf))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(buf),b'BIN\0')+buf)
json.dump(dict(about='rest frames of the light girl (game/rig.py), Godot axes',bones={b:dict(o=f[0].round(6).tolist(),x=f[1].round(6).tolist(),y=f[2].round(6).tolist(),z=f[3].round(6).tolist()) for b,f in fr.items()},twist=dict(bones=BIND['twist']['bones'],k=3),hand_scale=HK,neck=NECK,foot_plate=FOOT,head_lift=[0.50,0.22],skirt=SK,eyes=eyes,lod_from_m=dict(LOD0=0,LOD1=4.5,LOD2=13.0)),open(OUT+'/girl_bind.json','w'),indent=0); print('done',len(buf)>>10,'kB',round(time.time()-T0),'s')
