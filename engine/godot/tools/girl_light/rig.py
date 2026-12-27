"""step 3: joints for the light girl. Every point gets the joints of the body under it, the skirt and the hair get joints of their own; writes girl.glb + girl_bind.json
Godot axes: (x,y,z) of the builder -> (-x, z, y)"""
import sys,os,json,struct,pickle,time,numpy as np; sys.path[:0]=['/home/user/gd','/home/user/gd/game']
from scipy.spatial import cKDTree; from scipy.sparse import coo_matrix,diags; import low,body as B,weights as WG
from lib import ss; from weights import *
OUT=sys.argv[1] if len(sys.argv)>1 else '/tmp/game'; T0=time.time()
G=pickle.load(open('/tmp/baked.pkl','rb')); fasten([(n,G['suit']['V0'][G['suit']['own']==i]) for i,n in enumerate(G['suit']['names'])])
def packed(Wt):
    i=np.argsort(-Wt,axis=1)[:,:4]; w=np.take_along_axis(Wt,i,1); w/=w.sum(1)[:,None]; q=np.floor(w*65535+.5); q[:,0]+=65535-q.sum(1); return i.astype(np.uint8),q.astype(np.uint16)
def cluster(V,T,h):      # one point a cell: from 13 m a cell is a pixel
    _,i=np.unique(np.floor(V/h).astype(np.int64),axis=0,return_inverse=True); i=i.ravel(); n=i.max()+1; c=np.zeros((n,3)); np.add.at(c,i,V); c/=np.bincount(i)[:,None]; d=((V-c[i])**2).sum(1); o=np.lexsort((d,i)); rep=np.full(n,-1); rep[i[o][::-1]]=o[::-1]; X=rep[i][T]; X=X[(X[:,0]!=X[:,1])&(X[:,1]!=X[:,2])&(X[:,0]!=X[:,2])]; _,k=np.unique(np.sort(X,axis=1),axis=0,return_index=True); return X[k]
KIND={'shell':(1.,0,0),'light':(0,1.,0),'matte':(0,0,1.),'hair':(0,0,1.),'skin':(0,0,0),'suit':(0,0,0)}; meshes=[]
def mesh(name,V,N,T,Wt=None,UV=None,UV2=None,C=None,TA=None,shape=None,idx=None): meshes.append(dict(name=name,V=g3(V),N=g3(N),T=T[:,[0,2,1]] if False else T,W=Wt,UV=UV,UV2=UV2,C=C,TA=TA,shape=shape))
HIPF=('hipf_l','hipf_r')      # two joints more, for the front of the jacket's hem: they go forward and up with the thigh and stay when it swings back (girl_model.gd _hips_front). On the thigh itself the hem was pulled down like a tongue in every long stride
for b in HIPF: IX[b]=len(BONES); BONES.append(b); fr[b]=fr['thigh_'+b[-1]].copy()
NB=len(BONES)
for g in ('suit','skin'):
    q=G[g]; V,T=q['V'],q['T']; Wt=np.zeros((len(V),WG.NB)); own=q['own']
    for i,n in enumerate(q['names']): m=np.flatnonzero(own==i); r=np.full(len(V),-1); r[m]=np.arange(len(m)); Wt[m]=weights_of(n,q['V0'][m],r[T[q['pid']==i]])
    if q.get('eased') is not None:      # cloth laid anew brings its own joints
        m,k4,w4=q['eased']; X=np.zeros_like(Wt); np.add.at(X,(np.arange(len(V))[:,None],k4.astype(int)),w4); Wt=np.where((w4.sum(1)>0)[:,None],X,Wt)
    for i,n in enumerate(q['names']):
        if n in ('suit','strap'): m=np.flatnonzero(own==i); Wt[m]=held(q['V0'][m],Wt[m])
    for i,n in enumerate(q['names']):      # the badge goes with the sleeve under it, point by point
        if n=='patch': m,s_=np.flatnonzero(own==i),np.flatnonzero(own==q['names'].index('suit')); d,j=cKDTree(q['V'][s_]).query(q['V'][m],k=4); w=1/(d+1e-3)**2; Wt[m]=(Wt[s_[j]]*(w/w.sum(1)[:,None])[...,None]).sum(1)
    Wt=np.hstack([Wt,np.zeros((len(V),2))]); m=np.flatnonzero(np.isin(own,[i for i,n in enumerate(q['names']) if n in ('jacket','hem','cord')])); f=ss(.030,-.050,q['V0'][m,1])
    for b in HIPF: t=IX['thigh_'+b[-1]]; Wt[m,IX[b]]=Wt[m,t]*f; Wt[m,t]*=1-f
    C=np.array([KIND[k] for k in q['kind']],np.float32)[own]
    if g=='skin': C[:,0]=np.isin(own,[i for i,n in enumerate(q['names']) if n in ('teeth','moist','tongue')])      # wet
    CM=None
    if g=='suit':      # where every point lies on the cloth's net, and how loose it is (clothmap.py)
        import clothmap as CL,baggy; k_,u_,v_,own_=CL.coords(q['V0'],baggy.group(Wt),None); lo_=np.clip(q['loose']*own_,0,1); CM=np.c_[k_+np.minimum(u_,.9995),v_]; C=np.c_[C,lo_]; CLOTH=dict(nu=CL.NU,nv=CL.NV,knots=CL.net(q['V0'],V,q['N'],Wt,k_,u_,v_,lo_)); q['cloth']=(CM,lo_)
    q['Wt']=Wt; TA=np.c_[g3(q['TU']),q['W']]      # g3 turns, it does not mirror: the sign stays (it was turned round until 27 Dec 2026: one axis of the relief stood upside down, and wherever two pieces of the paint sheet met, hard-edged patches of light lay on her back and sleeves)
    sh={k:g3(v) for k,v in q['shape'].items()} if q['shape'] else None
    # far versions share the points
    T=T[~np.isin(q['pid'],[i for i,n in enumerate(q['names']) if n=='pack'])]; lv=[T]      # her pack is drawn by adapters/godot/girl_pack.gd
    att=np.hstack([q['N'],q['UV']*2]).astype(np.float32)
    for n in ((13000,) if g=='suit' else (5200,)): Tn=low.LODS.simplify_attr(T.reshape(-1).astype(np.uint32),V.astype(np.float32),att,[.3]*3+[.5]*2,np.zeros(len(V),np.uint8),n*3,.3).reshape(-1,3); lv.append(Tn)
    print(g,[len(t) for t in lv],round(time.time()-T0))
    # the farthest one gives up the paint sheet for colour on its points, so nothing holds the sheet's seams open
    _,fi,iv=np.unique(np.round(V*1e5).astype(np.int64),axis=0,return_index=True,return_inverse=True); Tw=fi[iv.ravel()][T]; Tw=Tw[(Tw[:,0]!=Tw[:,1])&(Tw[:,1]!=Tw[:,2])&(Tw[:,0]!=Tw[:,2])]; far=cluster(V,Tw,.021 if g=='suit' else .017); u=np.unique(far); r=np.full(len(V),-1); r[u]=np.arange(len(u)); mesh('girl_%s_LOD2'%g,V[u],q['N'][u],r[far],Wt[u],None,None,np.sqrt(np.clip(q['C'][u],0,1)))
    for l,t in enumerate(lv[:2]):
        u=np.unique(t); r=np.full(len(V),-1); r[u]=np.arange(len(u)); mesh('girl_%s_LOD%d'%(g,l),V[u],q['N'][u],r[t],Wt[u],q['UV'][u],None if CM is None else CM[u],C[u],TA[u],{k:v[u] for k,v in sh.items()} if sh and l==0 else None)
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
    if q['W'] is not None: i,w=packed(q['W']); i[w==0]=0; a['JOINTS_0']=put(np.ascontiguousarray(i),5121,'VEC4',34962); a['WEIGHTS_0']=put(np.ascontiguousarray(w),5123,'VEC4',34962,True)
    pr=dict(attributes=a,indices=put(np.ascontiguousarray(q['T'].astype('<u4').reshape(-1)),5125,'SCALAR',34963)); d=dict(name=q['name'],primitives=[pr])
    fv=q['V'][q['T']]; assert ((np.cross(fv[:,1]-fv[:,0],fv[:,2]-fv[:,0])*n[q['T'][:,0]]).sum(1)>0).mean()>.7,(q['name'],'inside out')
    if q['shape']: pr['targets']=[dict(POSITION=put(f4(v),5126,'VEC3',34962,mm=True)) for v in q['shape'].values()]; d['weights']=[0]*len(q['shape']); d['extras']=dict(targetNames=list(q['shape']))
    gm.append(d); nd=dict(name=q['name'],mesh=len(gm)-1); 
    if q['W'] is not None: nd['skin']=0
    nodes.append(nd); print('%-18s %6d points %6d triangles'%(q['name'],len(q['V']),len(q['T'])))
sk=len(nodes); nodes.append(dict(name='girl_rig',children=list(range(NB)))); js=dict(asset=dict(version='2.0',generator='girl game/rig.py'),scene=0,scenes=[dict(nodes=[sk]+list(range(NB,sk)))],nodes=nodes,meshes=gm,skins=[dict(joints=list(range(NB)),inverseBindMatrices=ib,skeleton=sk)],accessors=acc,bufferViews=views,buffers=[dict(byteLength=len(buf))])
j=json.dumps(js,separators=(',',':')).encode(); j+=b' '*(-len(j)%4); buf+=b'\0'*(-len(buf)%4); import os; os.makedirs(OUT,exist_ok=True)
open(OUT+'/girl.glb','wb').write(struct.pack('<4sII',b'glTF',2,28+len(j)+len(buf))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(buf),b'BIN\0')+buf)
json.dump(dict(about='rest frames of the light girl (game/rig.py), Godot axes',bones={b:dict(o=f[0].round(6).tolist(),x=f[1].round(6).tolist(),y=f[2].round(6).tolist(),z=f[3].round(6).tolist()) for b,f in fr.items()},twist=dict(bones=BIND['twist']['bones'],k=3),hips_front=list(HIPF),hand_scale=HK,neck=NECK,foot_plate=FOOT,head_lift=[0.50,0.22],eyes=eyes,cloth=CLOTH,lod_from_m=dict(LOD0=0,LOD1=4.5,LOD2=13.0)),open(OUT+'/girl_bind.json','w'),indent=0); print('done',len(buf)>>10,'kB',round(time.time()-T0),'s')
