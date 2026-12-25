"""build.py: the small sub as game models (thread "Design and build the ships", 25 Dec 2026). Blender 5.1 python:
  python build.py OUT_DIR [0|1|2]    -> small_sub_0.glb (near), _1, _2 (far), and one line of numbers each. About a minute.
Game axes: x right, y up, -z ahead; origin = middle of the round window, the frame of core/m09_vessel/small_sub.json.
Surfaces (= material names): hull (its two colours are drawn by look/painted_shell.gdshader), shell, glass, pool; nodes: body, prop_l, prop_r (turn round z).
COLOR = square root of the linear colour, a = how open the place is to light; UV = roughness, own glow."""
import sys,os,json,struct,time
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import bpy,numpy as np,kit,sub_a
from mathutils import Matrix,Vector
from mathutils.bvhtree import BVHTree
OUTD=sys.argv[1]; ONLY=int(sys.argv[2]) if len(sys.argv)>2 else None; os.makedirs(OUTD,exist_ok=True); G=np.array([[0,-1,0],[0,0,1],[-1,0,0]],float); PROP=np.array([[-1.28,1.16,.16],[-1.28,-1.16,.16]])@G.T
def outward(name,V,N,F):      # open forms: the side that is seen
    c={'inside':(np.array([0,0,.4]),-1),'hull':(np.array([0,0,.6]),1),'door_wall':(np.array([0,-.9,.62]),-1),'back_wall':(np.array([0,.45,1.3]),-1),'back_collar':(np.array([0,.45,1.3]),1),'window':(np.zeros(3),1),'back_glass':(np.array([0,.3,1.1]),1),'door_water':(np.array([0,-2.,.62]),1)}.get(name)
    if c and c[1]*((V-c[0])*N).sum(1).mean()<0: return -N,F[:,::-1]
    return N,F
def collect():
    P={}
    for o in [o for o in bpy.data.objects if o.type=='MESH']:
        me=o.data; n=o.name.split('.')[0]; M=np.array(o.matrix_world); me.calc_loop_triangles(); V=np.array([v.co for v in me.vertices]); F=np.array([t.vertices for t in me.loop_triangles]); N=np.array([v.vector for v in me.vertex_normals])
        V=V@M[:3,:3].T+M[:3,3]; N=N@np.linalg.inv(M[:3,:3]); N/=np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-9)
        V,N=V@G.T,N@G.T
        if np.linalg.det(M[:3,:3])<0: F=F[:,::-1]
        t=V[F]; fn=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]); keep=np.linalg.norm(fn,axis=1)>1e-10; F,fn=F[keep],fn[keep]
        bad=(fn*N[F].mean(1)).sum(1).mean()<0; F=F[:,::-1] if bad else F; N,F=outward(n,V,N,F)
        m=me.materials[0]; b=m.node_tree.nodes.get('Principled BSDF')
        if b: col=np.array(b.inputs['Base Color'].default_value[:3]); r=b.inputs['Roughness'].default_value; e=min(b.inputs['Emission Strength'].default_value,5) if b.inputs['Emission Strength'].default_value else 0
        else: col,r,e=np.ones(3),.03,0
        e=0 if e and m.name not in ('lamp','glow') else e
        s='glass' if m.name=='glass' else 'pool' if n=='door_water' else 'hull' if n=='hull' else 'shell'
        node='body' if n not in ('blade','hub') else ('prop_l' if V[:,0].mean()<0 else 'prop_r')
        P.setdefault((node,s),[]).append((V,N,F,np.tile(np.append(np.sqrt(col),1.),(len(V),1)),np.tile([r,e],(len(V),1)),n))
    return P
def join(L):
    k=np.cumsum([0]+[len(q[0]) for q in L]); return [np.vstack([q[0] for q in L]),np.vstack([q[1] for q in L]),np.vstack([q[2]+a for q,a in zip(L,k)]),np.vstack([q[3] for q in L]),np.vstack([q[4] for q in L])]
def openness(J,rays=40,reach=1.3):      # part of the half ball over a point from which light can come
    S=[J[k] for k in J if k[1] in ('hull','shell')]; k=np.cumsum([0]+[len(q[0]) for q in S]); T=BVHTree.FromPolygons(np.vstack([q[0] for q in S]).tolist(),np.vstack([q[2]+a for q,a in zip(S,k)]).tolist()); i=np.arange(rays)+.5; z=np.sqrt(1-i/rays); f=i*2.39996; D=np.stack([np.sqrt(1-z*z)*np.cos(f),np.sqrt(1-z*z)*np.sin(f),z],1)
    for q in S:
        for a,(v,n) in enumerate(zip(q[0],q[1])):
            u=np.cross(n,[1,0,0] if abs(n[0])<.8 else [0,1,0]); u/=np.linalg.norm(u)+1e-9; w=np.cross(n,u); o=Vector(v+n*.006); h=0.
            for d in D@np.array([u,w,n]):
                r=T.ray_cast(o,Vector(d),reach)[3]; h+=1. if r is None else (r/reach)**.7
            q[3][a,3]=h/rays
def glb(path,J):
    B=b''; views=[]; acc=[]; meshes=[]; nodes=[]; mats=sorted({k[1] for k in J})
    def put(a,ct,ty,target,norm=False):
        nonlocal B
        B+=b'\0'*(-len(B)%4); d=a.tobytes(); views.append(dict(buffer=0,byteOffset=len(B),byteLength=len(d),target=target)); q=dict(bufferView=len(views)-1,componentType=ct,count=len(a) if ty!='SCALAR' else a.size,type=ty)
        if norm: q['normalized']=True
        if ty=='VEC3' and target==34962: q['min']=a.min(0).tolist(); q['max']=a.max(0).tolist()
        acc.append(q); B+=d; return len(acc)-1
    for node in ('body','prop_l','prop_r'):
        o=np.zeros(3) if node=='body' else PROP[0 if node=='prop_l' else 1]; pr=[]
        for k in sorted(J):
            if k[0]!=node: continue
            V,N,F,C,U=J[k]; pr.append(dict(attributes=dict(POSITION=put((V-o).astype('<f4'),5126,'VEC3',34962),NORMAL=put(N.astype('<f4'),5126,'VEC3',34962),COLOR_0=put((np.clip(C,0,1)*255+.5).astype('u1'),5121,'VEC4',34962,True),TEXCOORD_0=put(U.astype('<f4'),5126,'VEC2',34962)),indices=put(F.astype('<u4').ravel(),5125,'SCALAR',34963),material=mats.index(k[1])))
        meshes.append(dict(name=node,primitives=pr)); nodes.append(dict(name=node,mesh=len(meshes)-1,translation=o.tolist()))
    j=json.dumps(dict(asset=dict(version='2.0',generator='small_sub/build.py'),scene=0,scenes=[dict(nodes=[0,1,2])],nodes=nodes,meshes=meshes,materials=[dict(name=m) for m in mats],accessors=acc,bufferViews=views,buffers=[dict(byteLength=len(B))]),separators=(',',':')).encode(); j+=b' '*(-len(j)%4); B+=b'\0'*(-len(B)%4)
    open(path,'wb').write(struct.pack('<III',0x46546C67,2,28+len(j)+len(B))+struct.pack('<II',len(j),0x4E4F534A)+j+struct.pack('<II',len(B),0x004E4942)+B)
FAR=('petal','dial','rail','lamp_arm','bar','bar_post','grip','stay','seal','band_edge','back_line','duct_line','seat_foot')      # too small to be seen from the far model's distance
for lod,err in enumerate((.0027,.006,.016)):
    if ONLY is not None and lod!=ONLY: continue
    t=time.time(); [bpy.data.objects.remove(o) for o in list(bpy.data.objects)]; [bpy.data.materials.remove(m) for m in list(bpy.data.materials)]; kit.MAT.clear(); kit.OUT.clear(); kit.ERR=err; sub_a.bell(); bpy.context.view_layer.update(); P=collect()
    if lod==2: P={k:[q for q in L if q[5] not in FAR] for k,L in P.items()}
    big={}
    for k,L in P.items():
        for q in L: big[q[5]]=big.get(q[5],0)+len(q[2])
    J={k:join(L) for k,L in P.items() if L}; openness(J,40 if lod<2 else 24); f=f'{OUTD}/small_sub_{lod}.glb'; glb(f,J)
    A_=np.vstack([q[0] for q in J.values()]); print(f"lod {lod}: {sum(len(q[2]) for q in J.values())} triangles, {sum(len(q[0]) for q in J.values())} points, {len(J)} surfaces, {os.path.getsize(f)//1024} KB, box {A_.min(0).round(2)} {A_.max(0).round(2)}, {time.time()-t:.0f} s; most: {sorted(big.items(),key=lambda x:-x[1])[:9]}",flush=True)
