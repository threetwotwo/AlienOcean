"""build.py: Atlas's dock as game models: python3.13 build.py OUT_DIR  -> dock_0.glb (near), dock_1, dock_2 (far), atlas_lugs.glb (the sockets in his flanks). A few seconds.
Game axes: x right, y up, -z the ship's nose; origin = the dish point. Nodes as in dock.py, one in the other, all straight at rest (arms upright on him, not lifted). Surfaces: shell (look/painted_shell.gdshader:
COLOR = square root of the linear colour, a = how open the place is to light; UV = roughness, own glow, -1 = bare metal; UV2 = -1: no picture) and light (look/sub_line.gdshader)."""
import sys,os,json,struct
H=os.path.dirname(os.path.abspath(__file__)); sys.path[:0]=[H,os.path.join(H,'../small_sub')]
import bpy,numpy as np,kit,sub_b,dock
from mathutils import Matrix,Vector
from mathutils.bvhtree import BVHTree
OUTD=sys.argv[1]; os.makedirs(OUTD,exist_ok=True); G=np.array([[0,-1,0],[0,0,1],[-1,0,0]],float)
def parts(make):
    """[node, surface, corners' places and normals in the dock's axes, triangles by corner, colour, roughness, glow, name]"""
    bpy.ops.wm.read_factory_settings(use_empty=True); kit.MAT.clear(); kit.OUT.clear(); kit.ERR=0.; owner={}; stack=['']
    def node(n,f):
        stack.append(n); k=set(bpy.data.objects); f()
        for o in set(bpy.data.objects)-k: owner.setdefault(o.name,n)
        stack.pop()
    make(sub_b.pal(),node); bpy.context.view_layer.update(); L=[]
    for o in kit.OUT:
        me=o.data
        if not o.get('own') and not all(not p.use_smooth for p in me.polygons): me.set_sharp_from_angle(angle=.61)
        me.calc_loop_triangles(); M=np.array(o.matrix_world); lv=np.array([l.vertex_index for l in me.loops]); X=np.array([v.co for v in me.vertices])@M[:3,:3].T+M[:3,3]; N=np.array([c.vector for c in me.corner_normals]); key=np.c_[lv,np.round(N,2)]; N=N@np.linalg.inv(M[:3,:3])
        N/=np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-9); m=me.materials[0]; b=m.node_tree.nodes['Principled BSDF']; lit=b.inputs['Emission Strength'].default_value>0
        L.append(dict(node=owner.get(o.name,''),surf='light' if lit else 'shell',X=X[lv],N=N,F=np.array([t.loops for t in me.loop_triangles]),key=key,col=np.array(b.inputs['Base Color'].default_value[:3]),rough=b.inputs['Roughness'].default_value,glow=-1. if m.name=='m_ti' else 0.,name=o.name.split('.')[0]))
    return L
def openness(L,rays=48,reach=.6):
    k=np.cumsum([0]+[len(q['X']) for q in L]); T=BVHTree.FromPolygons(np.vstack([q['X'] for q in L]).tolist(),np.vstack([q['F']+a for q,a in zip(L,k)]).tolist()); i=np.arange(rays)+.5; z=np.sqrt(1-i/rays); f=i*2.39996; D=np.stack([np.sqrt(1-z*z)*np.cos(f),np.sqrt(1-z*z)*np.sin(f),z],1)
    for q in L:
        q['open']=np.ones(len(q['key']))
        for a in q['first']:
            n=q['N'][a]; u=np.cross(n,[1,0,0] if abs(n[0])<.8 else [0,1,0]); u/=np.linalg.norm(u)+1e-9; o=Vector(q['X'][a]+n*.0015); h=0.
            for d in D@np.array([u,np.cross(n,u),n]): r=T.ray_cast(o,Vector(d),reach)[3]; h+=1. if r is None else (r/reach)**.7
            q['open'][a]=h/rays
def glb(path,L,pivot):
    B=b''; views=[]; acc=[]; meshes=[]; mats=sorted({q['surf'] for q in L}); names=['body']+[n for n in pivot]; nodes=[]; org={'body':np.zeros(3),**{n:G@np.array(p[1],float) for n,p in pivot.items()}}; tris=0
    def put(a,ct,ty,target,norm=False):
        nonlocal B
        B+=b'\0'*(-len(B)%4); d=a.tobytes(); views.append(dict(buffer=0,byteOffset=len(B),byteLength=len(d),target=target)); q=dict(bufferView=len(views)-1,componentType=ct,count=len(a) if ty!='SCALAR' else a.size,type=ty)
        if norm: q['normalized']=True
        if ty=='VEC3' and target==34962: q['min']=a.min(0).tolist(); q['max']=a.max(0).tolist()
        acc.append(q); B+=d; return len(acc)-1
    for n in names:
        up=pivot[n][0] or 'body' if n!='body' else None; nd=dict(name=n,translation=(org[n]-(org[up] if up else 0)).tolist()); ch=[i for i,c in enumerate(names) if c!='body' and (pivot[c][0] or 'body')==n]
        if ch: nd['children']=ch
        pr=[]
        for s in mats:
            V=[];N=[];C=[];U=[];F=[]; k=0
            for q in L:
                if (q['node'] or 'body')!=n or q['surf']!=s: continue
                f=q['first']; V.append(q['X'][f]@G.T-org[n]); N.append(q['N'][f]@G.T); C.append(np.c_[np.tile(np.sqrt(q['col']),(len(f),1)),q['open'][f]]); U.append(np.tile([q['rough'],q['glow']],(len(f),1))); F.append(q['inv'][q['F']]+k); k+=len(f)
            if not V: continue
            V,N,C,U,F=map(np.vstack,(V,N,C,U,F)); t=V[F]; F=F[np.linalg.norm(np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]),axis=1)>1e-10]; tris+=len(F)
            pr.append(dict(attributes=dict(POSITION=put(V.astype('<f4'),5126,'VEC3',34962),NORMAL=put(N.astype('<f4'),5126,'VEC3',34962),COLOR_0=put((np.clip(C,0,1)*255+.5).astype('u1'),5121,'VEC4',34962,True),TEXCOORD_0=put(U.astype('<f4'),5126,'VEC2',34962),TEXCOORD_1=put(np.full((len(V),2),-1.,'<f4'),5126,'VEC2',34962)),indices=put(F.astype('<u4').ravel(),5125,'SCALAR',34963),material=mats.index(s)))
        if pr: meshes.append(dict(name=n,primitives=pr)); nd['mesh']=len(meshes)-1
        nodes.append(nd)
    j=json.dumps(dict(asset=dict(version='2.0',generator='atlas_dock/build.py'),scene=0,scenes=[dict(nodes=[0])],nodes=nodes,meshes=meshes,materials=[dict(name=m) for m in mats],accessors=acc,bufferViews=views,buffers=[dict(byteLength=len(B)+(-len(B)%4))]),separators=(',',':')).encode(); j+=b' '*(-len(j)%4); B+=b'\0'*(-len(B)%4)
    open(path,'wb').write(struct.pack('<III',0x46546C67,2,28+len(j)+len(B))+struct.pack('<II',len(j),0x4E4F534A)+j+struct.pack('<II',len(B),0x004E4942)+B); print(f"{os.path.basename(path)}: {tris} triangles, {len(meshes)} pieces, {os.path.getsize(path)//1024} KB")
def points(L):
    for q in L: _,q['first'],q['inv']=np.unique(q['key'],axis=0,return_index=True,return_inverse=True); q['inv']=q['inv'].reshape(-1)
for w in range(3):
    dock.WEIGHT=w; L=parts(lambda p,node: dock.dock(p,Matrix(),node)); points(L)
    A=parts(lambda p,node: dock.dock(p,Matrix(),node,dock.poses(lift=dock.LIFT)))      # its shade is measured with the arms up and long, where every part stands free
    for a,q in zip(A,L): assert a['name']==q['name'] and a['X'].shape==q['X'].shape; a['first']=q['first']
    openness(A)
    for a,q in zip(A,L): q['open']=a['open']
    glb(f'{OUTD}/dock_{w}.glb',L,dock.PIVOT)
dock.WEIGHT=0; L=parts(lambda p,node: dock.lugs(p)); points(L)
for q in L: q['open']=np.full(len(q['key']),.45 if q['name']=='lug_in' else .85)
glb(f'{OUTD}/atlas_lugs.glb',L,{})
