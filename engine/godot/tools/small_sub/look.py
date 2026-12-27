"""look.py OUT.png GLB views...: the built model as it is, Cycles, plain sun and blue water light (env SIZE SPP COLS)"""
import sys,os,math; import bpy; from mathutils import Vector; from PIL import Image
out,glb=sys.argv[1:3]; W,H=(int(v) for v in os.environ.get('SIZE','800x600').split('x')); bpy.ops.wm.read_factory_settings(use_empty=True); S=bpy.context.scene; bpy.ops.import_scene.gltf(filepath=glb)
for m in bpy.data.materials:
    if not m.use_nodes: continue
    n=m.node_tree; b=n.nodes.get('Principled BSDF')
    if m.name in ('m_glass','glass','m_window') or 'glass' in m.name:
        n.nodes.clear(); o=n.nodes.new('ShaderNodeOutputMaterial'); t=n.nodes.new('ShaderNodeBsdfTransparent'); g=n.nodes.new('ShaderNodeBsdfGlossy'); g.inputs['Roughness'].default_value=.03; x=n.nodes.new('ShaderNodeMixShader'); l=n.nodes.new('ShaderNodeLayerWeight'); l.inputs[0].default_value=.12; n.links.new(l.outputs['Facing'],x.inputs[0]); n.links.new(t.outputs[0],x.inputs[1]); n.links.new(g.outputs[0],x.inputs[2]); n.links.new(x.outputs[0],o.inputs[0])
for m in bpy.data.materials:
    if 'glass' in m.name or m.name in('pool','bubble'): continue
    n=m.node_tree; b=n.nodes.get('Principled BSDF'); a=n.nodes.new('ShaderNodeVertexColor'); a.layer_name='Color'; g=n.nodes.new('ShaderNodeGamma'); g.inputs[1].default_value=2.; n.links.new(a.outputs[0],g.inputs[0]); n.links.new(g.outputs[0],b.inputs['Base Color']); b.inputs['Metallic'].default_value=0; b.inputs['Roughness'].default_value=.38
    if m.name.split('.')[0] in ('lamp','pulse','line','ready','called'): n.links.new(g.outputs[0],b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value=2.5
w=bpy.data.worlds.new('w'); S.world=w; w.use_nodes; w.node_tree.nodes['Background'].inputs[0].default_value=(.42,.62,.72,1); w.node_tree.nodes['Background'].inputs[1].default_value=.8
L=bpy.data.lights.new('s','SUN'); L.energy=3.6; L.angle=.05; o=bpy.data.objects.new('s',L); o.rotation_euler=(math.radians(32),math.radians(18),0); S.collection.objects.link(o)
S.render.engine='CYCLES'; S.cycles.samples=int(os.environ.get('SPP','12')); S.cycles.use_denoising=True; S.cycles.max_bounces=5; S.cycles.transparent_max_bounces=10; S.render.resolution_x=W; S.render.resolution_y=H; S.view_settings.view_transform='Standard'
c=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',c); S.collection.objects.link(co); S.camera=co; c.lens=50
V=dict(rear=(-4.9,2.9,1.7),front34=(5.0,3.4,1.2),side=(-.75,7.0,.2),low=(3.4,3.0,-2.6),lowback=(-3.9,2.2,-2.3),arch=(-2.6,2.7,1.6),tail=(-3.9,2.2,.5),hub=(-1.6,4.4,.9),deck=(-3.4,.9,1.5),lamp=(3.0,3.2,.35),belly=(-.4,1.2,-3.4),top=(.01,0,8.),game=(-4.35,0,1.22),wheel=(-1.4,3.0,1.0),dock=(-2.4,1.2,2.2)); T=dict(rear=(-.7,0,-.1),front34=(-.4,.1,-.1),side=(-.75,0,-.05),low=(-.5,0,-.35),lowback=(-.8,0,-.4),arch=(-.3,.95,.45),tail=(-1.8,.15,-.5),hub=(-.35,1.6,-.3),deck=(-1.3,.3,-.3),lamp=(.1,1.7,-.25),belly=(-.55,0,-1.1),wheel=(-.2,1.25,.25),game=(11.,0,0),dock=(-.6,0,1.1)); Z=dict(game=26)
ims=[]
for v in sys.argv[3:]:
    q=lambda a: Vector((-a[1],a[0],a[2])); p=q(V[v]); c.lens=Z.get(v,50); co.location=p; co.rotation_euler=(q(T.get(v,(-.1,0,-.1)))-p).to_track_quat('-Z','Y').to_euler(); f=f'/tmp/l_{os.getpid()}_{v}.jpg'; S.render.image_settings.file_format='JPEG'; S.render.filepath=f; bpy.ops.render.render(write_still=True); ims.append(Image.open(f).convert('RGB'))
n=min(len(ims),int(os.environ.get('COLS','2'))); I=Image.new('RGB',(W*n,H*((len(ims)+n-1)//n)))
for i,q in enumerate(ims): I.paste(q,(W*(i%n),H*(i//n)))
I.save(out)
