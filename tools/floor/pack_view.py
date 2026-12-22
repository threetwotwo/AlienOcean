#!/usr/bin/env python3
"""Pack preview (lagoon floor thread, 22 Dec 2026): a floor pack with the layout's rocks and corals from a manifest camera in 20 s, before the
20-minute game render: what is in view, how large, behind what. Points on the triangles into a z-buffer, vertex colour, one sun; no water, no
seating (colonies on rock stand at their layout height). python3 pack_view.py FLOOR08 <pack folder> <camera> <out.png> [yaw]
camera: a name, or x,y,z,look_x,look_y,look_z in layout metres (a swimmer's view, 60 deg)"""
import sys,json,glob,numpy as np,trimesh
from PIL import Image
import os
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path[:0]=[sys.argv[1],HERE]
import layered_floor as LF, game_floor as GF
R=HERE+'/../../engine/godot/'; man=json.load(open(R+'world_dress/lagoon_v8.json')); D=R+'assets/world/lagoon_keyframe/style_nemo/'
pack,cam,out=sys.argv[2:5]; W=GF.World(man,float(sys.argv[5]) if len(sys.argv)>5 else 53.1744092); c=dict(zip(('at','look','vfov'),(lambda n:(n[:3],n[3:6],60.0))([float(q) for q in cam.split(',')]))) if ',' in cam else man['cams'].get(cam) or man['cams_v8'][cam]
S=[]
for f in glob.glob(pack+'/*.glb'):
    for m in trimesh.load(f,process=False).geometry.values():
        v=np.asarray(m.vertices); x,y=W.to_layout(v[:,0],v[:,2]); S.append((np.c_[x,y,v[:,1]],np.asarray(m.faces),np.asarray(m.visual.vertex_colors)[:,:3]/255.))
z0=np.median(np.concatenate([s[0][:,2] for s in S if len(s[0])>9000]))
for s in S: s[0][:,2]-=z0
for it in man['items']:
    if it['p'].startswith(('SB_','v8_','kf_')) and 'outcrop' not in it.get('role','') and 'skirt' not in it['p'].lower() and 'rubble' not in it['p'] and os.path.exists(D+it['p']+'.glb'):
        V,F=LF.load_glb(D+it['p']+'.glb'); S.append((LF.place(V,it),F,LF.load_glb.colours[:,:3]))
e=np.array(c['at'],float); l=np.array(c['look'],float); f=l-e; f/=np.linalg.norm(f); r=np.cross(f,[0,0,1]); r/=np.linalg.norm(r); u=np.cross(r,f)
w,h=960,540; k=h/2/np.tan(np.radians(c['vfov']/2)); rng=np.random.default_rng(0); Z=np.full(w*h,1e9); I=np.zeros((w*h,3)); sun=np.array([.25,.1,.95]); sun/=np.linalg.norm(sun)
for V,F,C in S:
    P=V-e; Q=np.c_[P@r,P@u,P@f]; T=Q[F]; ok=(T[...,2].min(1)>.15)&(np.abs(T[...,0]).min(1)<T[...,2].max(1)*w/2/k*1.05)&(np.abs(T[...,1]).min(1)<T[...,2].max(1)*h/2/k*1.05); T=T[ok]; F=F[ok]
    if not len(F): continue
    n=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); a=np.linalg.norm(n,axis=1); n/=a[:,None]+1e-12; px=a/2*(k/T[...,2].mean(1))**2; N=np.clip(np.ceil(px*3),1,200000).astype(int)
    tot=N.sum()
    for q in np.array_split(np.arange(len(F)),max(1,int(tot/4e6))):
        t=np.repeat(q,N[q]); b=rng.random((len(t),2)); s=b.sum(1)>1; b[s]=1-b[s]; b=np.c_[1-b.sum(1),b]; p=(T[t]*b[...,None]).sum(1); col=(C[F[t]]*b[...,None]).sum(1)*(0.35+0.65*np.abs(n[t]@sun))[:,None]
        x=(w/2+k*p[:,0]/p[:,2]).astype(int); y=(h/2-k*p[:,1]/p[:,2]).astype(int); g=(x>=0)&(x<w)&(y>=0)&(y<h); id=y[g]*w+x[g]; z=p[g,2]; col=col[g]
        o=np.argsort(-z); zz=np.full(w*h,1e9); cc=np.zeros((w*h,3)); zz[id[o]]=z[o]; cc[id[o]]=col[o]; m=zz<Z; Z[m]=zz[m]; I[m]=cc[m]
Image.fromarray((np.clip(I,0,1)**(1/2.2)*255).astype(np.uint8).reshape(h,w,3)).save(out)
