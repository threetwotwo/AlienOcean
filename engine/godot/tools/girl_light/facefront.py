"""face_front.npz: how far forward her skin stands, by x and z, for the fringe and the locks beside her cheeks (locks.py). facefront.py WORN_REST.pkl [OUT.npz]"""
import sys,os,pickle,numpy as np
import bpy
from mathutils.bvhtree import BVHTree
from mathutils import Vector
HERE=os.path.dirname(os.path.abspath(__file__)); W=pickle.load(open(sys.argv[1],'rb')); V=[];F=[];n=0
for q in W:      # skin, lashes, and the eyeballs behind the lids
    if q[0] in ('skin_head','lash') or q[0].startswith('eyeball'): v=np.asarray(q[1],float); V.append(v); F+=[tuple(int(i)+n for i in f if i>=0) for f in q[2]]; n+=len(v)
V=np.vstack(V)
t=BVHTree.FromPolygons(V.tolist(),F); x=np.linspace(-.14,.14,57); z=np.linspace(1.26,1.60,69); y=np.zeros((len(z),len(x)))
for i,c in enumerate(z):
    for j,b in enumerate(x): h=t.ray_cast(Vector((b,-.6,c)),Vector((0,1,0)),1.); y[i,j]=h[0][1] if h[0] is not None and h[0][1]<0 else 0
o=os.path.join(HERE,'face_front.npz') if len(sys.argv)<3 else sys.argv[2]
if os.path.exists(o):
    from scipy.interpolate import RegularGridInterpolator as G; f=np.load(o); q=G((z,x),y); y=np.minimum(y,np.where(np.meshgrid(z,x,indexing='ij')[0]<f['z'][0],0,G((f['z'],f['x']),f['y'],bounds_error=False,fill_value=0)(np.stack(np.meshgrid(z,x,indexing='ij'),-1))));      # her picked hair keeps its place, it only gives way where the new skin stands further forward
    X,Z=np.meshgrid(f['x'],f['z']); d=(q(np.stack([Z,X],-1))-f['y'])*1e3; print('new minus old, mm (minus = stands further forward)'); [print('%.2f'%f['z'][i],d[i,::2].round(0).astype(int).tolist()) for i in range(0,len(f['z']),2)]
np.savez_compressed(o if len(sys.argv)>2 else '/tmp/face_front_new.npz',x=x,z=z,y=y)
