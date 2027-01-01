# sdf.py fine.glb out voxel_mm : a distance field of the fine shape (signed, clipped to +-4 voxels, 8 bit) with its paint beside it, as raw volumes; hull.py's own reader
import sys,os,struct,numpy as np,time; from scipy import ndimage as nd; from scipy.spatial import cKDTree
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); from hull import load
P,C,I=load(sys.argv[1]); h=float(sys.argv[3])/1e3; t0=time.time(); rng=np.random.default_rng(1)
a,b,c=P[I[:,0]],P[I[:,1]],P[I[:,2]]; cr=np.cross(b-a,c-a); ar=.5*np.linalg.norm(cr,axis=1); n=int(ar.sum()/(h*h)*10); k=rng.choice(len(I),n,p=ar/ar.sum()); u=rng.random((n,2)); f=u.sum(1)>1; u[f]=1-u[f]
S=a[k]+(b-a)[k]*u[:,:1]+(c-a)[k]*u[:,1:]; col=(C[I[k,0]]*(1-u.sum(1))[:,None]+C[I[k,1]]*u[:,:1]+C[I[k,2]]*u[:,1:])[:,:3]; N=(cr/np.maximum(np.linalg.norm(cr,axis=1),1e-12)[:,None])[k]
pad=6; lo=P.min(0)-pad*h; dim=(np.ceil((P.max(0)-lo)/h)+pad).astype(int); G=np.zeros(dim,bool); G[tuple(((S-lo)/h).astype(int).T)]=True
near=nd.binary_dilation(G,iterations=5); q=np.argwhere(near); X=lo+(q+.5)*h; tr=cKDTree(S); d,w=tr.query(X,k=4,workers=2)
s=((X[:,None]-S[w])*N[w]).sum(2).mean(1); s*=1 if ((P-P.mean(0))[I[:,0]]*cr).sum()>0 else -1      # outward normals by the file's winding
sd=np.where(s<0,-1,1)*np.maximum(np.abs(s)*.5+d[:,0]*.5,0); D=np.ones(dim,'f4')*4*h; D[tuple(q.T)]=sd
# far inside: what is closed in by the skin
out=nd.label(~near)[0]; e=out[0,0,0]; D[(~near)&(out!=e)]=-4*h
D=nd.gaussian_filter(D,.6); V=np.clip(D/(4*h)*.5+.5,0,1); K=np.zeros((*dim,3),'f4'); K[tuple(q.T)]=col[w].mean(1)
idx=nd.distance_transform_edt(~near,return_distances=False,return_indices=True); K=K[tuple(idx)]
R=np.concatenate([K,V[...,None]],3); R=(np.clip(R,0,1)*255+.5).astype('u1').transpose(2,1,0,3)      # z slices of y rows of x
open(sys.argv[2],'wb').write(struct.pack('<iii3ff',*dim,*lo.astype('f4'),h)+R.tobytes()); print('SDF',dim,'%.1f MB'%(R.nbytes/1e6),'inside share',(V<.5).mean().round(4),'%.0f s'%(time.time()-t0))
