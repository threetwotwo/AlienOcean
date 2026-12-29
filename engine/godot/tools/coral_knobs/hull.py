# the shape of a coral without its knobs: its body on a grid, gaps narrower than 2 r closed, softened, and a skin drawn round it (surface nets). python3 hull.py fine.glb out.npz [voxel mm] [close mm] [soft voxels]
import sys,json,struct,numpy as np
from scipy import ndimage as nd
from scipy.spatial import cKDTree
def load(p):
    b=open(p,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); B=b[28+n:]
    T={5126:('f4',4),5123:('u2',2),5125:('u4',4),5121:('u1',1)}; W={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
    def acc(i):
        a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; t,s=T[a['componentType']]; w=W[a['type']]; o=v.get('byteOffset',0)+a.get('byteOffset',0); st=v.get('byteStride',s*w)
        if st==s*w: x=np.frombuffer(B,t,a['count']*w,o).reshape(-1,w)
        else: x=np.stack([np.frombuffer(B,t,w,o+k*st) for k in range(a['count'])])
        return x.astype('f4')/ (65535 if t=='u2' and w>1 else 1) if t!='u4' and w>1 else x
    best=None
    for m in j['meshes']:
        for q in m['primitives']:
            if 'COLOR_0' in q['attributes'] and (best is None or j['accessors'][q['indices']]['count']>best[0]): best=(j['accessors'][q['indices']]['count'],q)
    q=best[1]; return acc(q['attributes']['POSITION']),acc(q['attributes']['COLOR_0']),acc(q['indices']).reshape(-1,3).astype(int)
def nets(F,lo,h):      # F > 0 inside
    s=F>0; c=np.zeros(tuple(d-1 for d in F.shape),'u1')
    for a in (0,1):
        for b in (0,1):
            for e in (0,1): c+=s[a:F.shape[0]-1+a,b:F.shape[1]-1+b,e:F.shape[2]-1+e]
    on=(c>0)&(c<8); idx=-np.ones(on.shape,int); cell=np.argwhere(on); idx[on]=np.arange(len(cell)); acc=np.zeros((len(cell),3)); cnt=np.zeros(len(cell))
    K=[np.array(k) for k in np.ndindex(2,2,2)]
    for a in K:
        for ax in range(3):
            if a[ax]: continue
            b=a.copy(); b[ax]=1; fa=F[tuple((cell+a).T)]; fb=F[tuple((cell+b).T)]; m=(fa>0)!=(fb>0); t=fa[m]/(fa[m]-fb[m]); acc[m]+=a+(b-a)*t[:,None]; cnt[m]+=1
    V=lo+(cell+acc/cnt[:,None])*h; tri=[]
    for ax in range(3):
        o=[k for k in range(3) if k!=ax]; e=np.zeros(3,int); e[ax]=1; A=s[tuple(slice(0,-1) if k==ax else slice(1,-1) for k in range(3))]; Bb=s[tuple(slice(1,None) if k==ax else slice(1,-1) for k in range(3))]
        for way in (0,1):
            m=(A&~Bb) if way==0 else (~A&Bb); p=np.argwhere(m); p[:,o[0]]+=1; p[:,o[1]]+=1
            d0=np.zeros(3,int); d0[o[0]]=1; d1=np.zeros(3,int); d1[o[1]]=1; q=[idx[tuple((p-d0-d1).T)],idx[tuple((p-d1).T)],idx[tuple(p.T)],idx[tuple((p-d0).T)]]
            if len(p)==0: continue
            nn=np.cross(V[q[1]]-V[q[0]],V[q[2]]-V[q[0]])[:,ax]+np.cross(V[q[2]]-V[q[0]],V[q[3]]-V[q[0]])[:,ax]; out=1 if way==0 else -1      # inside at the lower end: the skin looks up the axis
            if np.sign(nn.sum())!=out: q=q[::-1]
            tri+= [np.stack([q[0],q[1],q[2]],1),np.stack([q[0],q[2],q[3]],1)]
    return V,np.concatenate(tri)
if __name__=='__main__':
    P,C,I=load(sys.argv[1]); h=float(sys.argv[3])/1e3; r=float(sys.argv[4])/1e3; soft=float(sys.argv[5]); rng=np.random.default_rng(1)
    a,b,c=P[I[:,0]],P[I[:,1]],P[I[:,2]]; ar=.5*np.linalg.norm(np.cross(b-a,c-a),axis=1); n=int(ar.sum()/(h*h)*6); k=rng.choice(len(I),n,p=ar/ar.sum()); u=rng.random((n,2)); f=u.sum(1)>1; u[f]=1-u[f]
    S=a[k]+(b-a)[k]*u[:,:1]+(c-a)[k]*u[:,1:]; col=C[I[k,0]]*(1-u.sum(1))[:,None]+C[I[k,1]]*u[:,:1]+C[I[k,2]]*u[:,1:]
    pad=int(r/h)+4; lo=P.min(0)-pad*h; dim=np.ceil((P.max(0)-lo)/h).astype(int)+pad; G=np.zeros(dim,bool); G[tuple(((S-lo)/h+.5).astype(int).T)]=True; G=nd.binary_fill_holes(G)      # (a file is open under its foot: what is ringed round in two of three cuts is body too)
    q=sum(np.stack([nd.binary_fill_holes(g) for g in np.moveaxis(G,ax,0)],ax).astype('u1') for ax in range(3)); G|=q>=2
    D=nd.distance_transform_edt(~G)*h>r; E=nd.distance_transform_edt(~D)*h; E2=nd.distance_transform_edt(D)*h      # D = outside the widened body; E = how deep inside it
    F=E-r-float(sys.argv[6])/1e3 if len(sys.argv)>6 else E-r
    F=np.where(D,-E2-r,F); F=nd.gaussian_filter(np.clip(F,-3*h,3*h),soft); V,T=nets(F,lo,h)
    d,w=cKDTree(S[::4]).query(V,k=24); K=col[::4][w].mean(1)
    T=T[:,[0,2,1]]      # (Godot: clockwise is the front)
    np.savez(sys.argv[2],v=V.astype('f4'),c=K.astype('f4'),i=T.astype('i4')); open(sys.argv[2]+'.bin','wb').write(struct.pack('<ii',len(V),len(T))+V.astype('<f4').tobytes()+K[:,:3].astype('<f4').tobytes()+T.astype('<i4').tobytes())
    e=np.sort(np.concatenate([T[:,[0,1]],T[:,[1,2]],T[:,[2,0]]]),1); _,ct=np.unique(e,axis=0,return_counts=True); vol=(np.einsum('ij,ij->i',V[T[:,0]],np.cross(V[T[:,1]],V[T[:,2]]))).sum()/6; print('HULL grid',dim,'corners',len(V),'triangles',len(T),'open edges',(ct!=2).sum(),'volume',vol.round(4))
