"""The child's hand her hands are made from (26 Dec 2026): python hand_child.py BASE_OBJ TARGET_DIR   (bpy, numpy; 5 s) writes hand_source.npz beside this file.
Source: MakeHuman's own body and its age shapes, CC0 (github.com/makehumancommunity/makehuman, makehuman/data/3dobjs/base.obj and data/targets/macrodetails/
caucasian-female-{baby,child}.target, universal-female-{baby,child}-averagemuscle-averageweight.target; LICENSE.md C: assets are CC0).
Her skeleton has MakeHuman's finger joints already (within 4 % after one scale), so this hand fits her bones without bending anything.
AGE = share of the baby in the child: MakeHuman's "child" is about 11 and slim; some of the baby gives short soft padding.
Frame of the file, mm: x along the hand, y away from the thumb, z out of the back; origin at the wrist joint."""
import sys,os,numpy as np,bpy,bmesh
AGE=.42; HERE=os.path.dirname(os.path.abspath(__file__)); u=lambda v:v/np.linalg.norm(v)
def main(obj,tg):
    V,F,J,g=[],[],{},''
    for l in open(obj):
        p=l.split()
        if not p: continue
        if p[0]=='v': V.append([float(x) for x in p[1:4]])
        elif p[0]=='g': g=p[1]
        elif p[0]=='f':
            q=[int(x.split('/')[0])-1 for x in p[1:]]
            if g=='body': F.append(q)
            elif g.startswith('joint-l-'): J.setdefault(g[8:],set()).update(q)
    V=np.array(V); used=np.unique([i for f in F for i in f])
    def shape(age):
        D=V.copy()
        for n in ('caucasian-female-%s','universal-female-%s-averagemuscle-averageweight'):
            for l in open(os.path.join(tg,n%age+'.target')):
                a=l.split()
                if len(a)==4 and l[0]!='#': D[int(a[0])]+=[float(x) for x in a[1:]]
        return D/np.ptp(D[used,1])
    P=(1-AGE)*shape('child')+AGE*shape('baby'); jp=lambda k:P[list(J[k])].mean(0)
    f=np.array([[jp('finger-%d-%d'%(i,j)) for j in (1,2,3,4)] for i in (2,3,4,5,1)]); w=jp('hand'); x=u(f[1,0]-w); y=u(f[3,0]-f[0,0]); y=u(y-x*(x@y)); R=np.array([x,y,np.cross(x,y)]); s=107./np.linalg.norm(f[1,0]-w); T=lambda q:(q-w)@R.T*s
    Q=T(P); near=np.linalg.norm(Q-[90,0,0],axis=1)<175; fs=[q for q in F if near[q].all()]; ids=np.unique([i for q in fs for i in q]); re={i:k for k,i in enumerate(ids)}
    me=bpy.data.meshes.new('h'); me.from_pydata(Q[ids].tolist(),[],[[re[i] for i in q] for q in fs]); o=bpy.data.objects.new('h',me); bpy.context.scene.collection.objects.link(o); m=o.modifiers.new('s','SUBSURF'); m.levels=2
    me=bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],plane_co=(-6,0,0),plane_no=(-1,0,0),clear_outer=True)
    seen=max(bm.verts,key=lambda v:v.co.x); st,ok=[seen],{seen}
    while st:
        for e in st.pop().link_edges:
            for v in e.verts:
                if v not in ok: ok.add(v); st.append(v)
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if v not in ok],context='VERTS'); bmesh.ops.triangulate(bm,faces=bm.faces[:]); bm.verts.index_update()
    p=np.array([v.co[:] for v in bm.verts]); t=np.array([[v.index for v in q.verts] for q in bm.faces]); np.savez_compressed(HERE+'/hand_source.npz',P=p.astype(np.float32),T=t.astype(np.int32),J=T(f).astype(np.float32)); print(len(p),'points',len(t),'triangles',p.min(0).round(),p.max(0).round())
main(*sys.argv[1:3])
