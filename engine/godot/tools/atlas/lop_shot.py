"""python3.13 lop_shot.py atlas.blend OUT "tag;t;up,back;az,el;size;black|lit;[scale]" ... : pictures of the Lop in any pose"""
import bpy,sys,math,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); from mathutils import Vector; import lop_pose as LP
B,O=sys.argv[1:3]; bpy.ops.wm.open_mainfile(filepath=B); S=bpy.context.scene; S.render.engine="CYCLES"; S.cycles.max_bounces=4; S.render.threads_mode="FIXED"; S.render.threads=int(os.environ.get("TH","1")); S.render.film_transparent=True; S.view_settings.view_transform="Standard"
w=bpy.data.worlds.new("w"); S.world=w; w.use_nodes=True; w.node_tree.nodes["Background"].inputs[0].default_value=(.62,.72,.80,1); w.node_tree.nodes["Background"].inputs[1].default_value=.6
def sun(rot,e,c,a): l=bpy.data.lights.new("s","SUN"); l.energy=e; l.color=c; l.angle=a; o=bpy.data.objects.new("s",l); o.rotation_euler=[math.radians(x) for x in rot]; S.collection.objects.link(o)
sun((38,12,150),2.6,(1,.95,.86),.15); sun((60,0,-40),.7,(.7,.85,1),.6); sun((150,0,30),.35,(1,.9,.7),1.)
c=bpy.data.objects.new("c",bpy.data.cameras.new("c")); S.collection.objects.link(c); S.camera=c; c.data.type="ORTHO"
WORK=LP.WORK
for a in sys.argv[3:]:
    q=a.split(";"); t=float(q[1].strip("w")); LP.arms(t,**(WORK if "w" in q[1] else {})); b_=list(map(float,q[2].split(","))); LP.blades(*b_[:2]); LP.lids(*(b_[2:] or [8,4])); [LP.mood(w[2:]) for w in q[8:] if w.startswith("m=")]; az,el=map(float,q[3].split(",")); a_,e=math.radians(az),math.radians(el); v=Vector((math.sin(a_)*math.cos(e),math.cos(a_)*math.cos(e),math.sin(e))); c.data.ortho_scale=float(q[6]) if len(q)>6 else .95
    tz=float(q[7]) if len(q)>7 else .02; c.location=Vector((0,0,tz))+v*3; c.rotation_euler=(-v).to_track_quat("-Z","Y").to_euler(); S.render.resolution_x=S.render.resolution_y=int(q[4]); lit=q[5]=="lit"; S.cycles.samples=18 if lit else 8; S.cycles.use_denoising=lit; S.render.filepath=f"{O}/{q[0]}.png"; bpy.ops.render.render(write_still=True)
