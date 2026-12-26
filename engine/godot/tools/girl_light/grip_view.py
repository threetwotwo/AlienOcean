"""grip_view.py LAB.json LIGHT_DIR OUT_PREFIX [rows] : her real right hand on the things of tools/grip_lab.gd, two sides each (Blender's python, 3 s a picture)"""
import bpy,sys,os,json,numpy as np
from mathutils import Vector as V,Matrix
lab=json.load(open(sys.argv[1])); D=sys.argv[2]; OUT=sys.argv[3]; rows=[int(q) for q in sys.argv[4].split(',')] if len(sys.argv)>4 else range(len(lab)); bind=json.load(open(D+'/girl_bind.json'))['bones']
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=D+'/girl.glb'); O=bpy.data.objects; h=O['girl_hands_LOD0']; me=h.data
nm=[g.name for g in h.vertex_groups]; P=np.array([v.co for v in me.vertices]); P=np.c_[P[:,0],P[:,2],-P[:,1]]; W=np.zeros((len(P),len(nm)))      # back to the file's axes
for v in me.vertices:
    for g in v.groups: W[v.index,g.group]=g.weight
F=np.array([p.vertices for p in me.polygons]); uv=np.zeros((len(P),2)); L=me.uv_layers[0].data
for l in me.loops: uv[l.vertex_index]=L[l.index].uv
left=P[:,0]<0; r=np.full(len(P),-1); r[left]=np.arange(left.sum()); F=r[F[left[F].all(1)]]; P=P[left]; W=W[left]; uv=uv[left]
def fr(b): q=bind[b]; m=np.eye(4); m[:3,:3]=np.stack([q['x'],q['y'],q['z']],1); m[:3,3]=q['o']; return m
H=fr('hand_l'); Hi=np.linalg.inv(H)
for q in list(O): O.remove(q)
S=bpy.context.scene; S.render.engine='CYCLES'; S.cycles.samples=12; S.cycles.use_denoising=True; S.cycles.max_bounces=3; S.view_settings.view_transform='Standard'; S.render.resolution_x=S.render.resolution_y=560
w=bpy.data.worlds.new('w'); S.world=w; w.use_nodes=True; b=w.node_tree.nodes['Background'].inputs; b[0].default_value=(.35,.62,.8,1); b[1].default_value=.7
c=bpy.data.objects.new('c',bpy.data.cameras.new('c')); S.collection.objects.link(c); S.camera=c; c.data.lens=80; l=bpy.data.lights.new('s','SUN'); l.energy=3; l.angle=.1; lo=bpy.data.objects.new('s',l); S.collection.objects.link(lo)
def mat(f=None,n=None,col=(.9,.5,.08)):
    m=bpy.data.materials.new('m'); m.use_nodes=True; T=m.node_tree; b=T.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=.5; b.inputs['Base Color'].default_value=(*col,1)
    if f: t=T.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(D+'/'+f); T.links.new(t.outputs[0],b.inputs['Base Color']); t=T.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(D+'/'+n); t.image.colorspace_settings.name='Non-Color'; k=T.nodes.new('ShaderNodeNormalMap'); T.links.new(t.outputs[0],k.inputs['Color']); T.links.new(k.outputs[0],b.inputs['Normal'])
    return m
skin,bar=mat('girl_hands_color.png','girl_hands_relief.png'),mat()
for i in rows:
    g=lab[i]; X=np.zeros((len(P),3))
    for j,n in enumerate(nm):
        if not W[:,j].any(): continue
        b=n[:-2]
        if b in g['bones']: q=g['bones'][b]; B=np.eye(4); B[:3,:3]=np.array(q[:3]).T; B[:3,3]=q[3]; M=B@np.linalg.inv(fr(n))
        else: M=Hi
        X+=W[:,j,None]*(P@M[:3,:3].T+M[:3,3])
    m=bpy.data.meshes.new('h'); m.from_pydata(X.tolist(),[],F.tolist()); m.shade_smooth(); u=m.uv_layers.new(); [setattr(u.data[k.index],'uv',uv[k.vertex_index]) for k in m.loops]; m.materials.append(skin); ob=bpy.data.objects.new('h',m); S.collection.objects.link(ob)
    s=[V(q) for q in g['seat']]; k=g['g']
    if k['kind']=='button': bpy.ops.mesh.primitive_cylinder_add(radius=k['r'],depth=.012,location=s[0]+s[2]*.006); z=s[2]
    else: bpy.ops.mesh.primitive_cylinder_add(radius=k['r'],depth=k['length'],location=s[0],vertices=48); z=s[1]
    t=bpy.context.object; t.rotation_euler=z.to_track_quat('Z','Y').to_euler(); bpy.ops.object.shade_smooth(); t.data.materials.append(bar)
    C=V((.0,.095,-.015))
    for a,(dr,up) in enumerate(((V((.55,.25,-1)),V((0,1,0))),(V((.6,.35,1)),V((0,1,0))),(V((1,.15,-.1)),V((0,1,0))))):
        dr.normalize(); x=up.cross(dr).normalized(); y=dr.cross(x); c.matrix_world=Matrix.Translation(C+dr*.60)@Matrix((x,y,dr)).transposed().to_4x4(); lo.rotation_euler=(dr+x*.8+y*.8).to_track_quat('Z','Y').to_euler(); S.render.filepath='%s%d_%d.png'%(OUT,i,a); bpy.ops.render.render(write_still=True)
    O.remove(ob); O.remove(t)
