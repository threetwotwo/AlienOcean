"""build.py: the small sub as game models (thread "Design and build the ships", 25 Dec 2026). Blender 5.1 python:
  python build.py OUT_DIR [0|1|2]    -> small_sub_0.glb (near), _1, _2 (far), and one line of numbers each. About a minute.
  BALL=DIR python build.py OUT_DIR    -> only what rides in the glass ball is built anew (cabin, controls, seats); the hull and its paint come from the models in DIR.
Game axes: x right, y up, -z ahead; origin = middle of the round window, the frame of core/m09_vessel/small_sub.json.
Surfaces (= material names): hull (its two colours are drawn by look/painted_shell.gdshader), shell, glass, pool, lamp (look/ship_lamp.gdshader), pulse (the light that beats: hatch ring, charge bar), way (the ring she climbs in by); nodes: body, pod_l, pod_r (the rotors' rings, tilt round x), prop_l, prop_r (ride on them, turn round z), fan_l, fan_r (lift, turn round y), fan_x (sideways, turns round x), flap (the middle of the sofa, folds up round x), charge (scaled along x).
COLOR = square root of the linear colour, a = how open the place is to light; UV = roughness, own glow."""
import sys,os,json,struct,time,shutil
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import bpy,numpy as np,kit,thin,paint,sub_b as sub
from mathutils import Matrix,Vector
from mathutils.bvhtree import BVHTree
OUTD=sys.argv[1]; ONLY=int(sys.argv[2]) if len(sys.argv)>2 else None; os.makedirs(OUTD,exist_ok=True); BALL=os.environ.get('BALL'); G=np.array([[0,-1,0],[0,0,1],[-1,0,0]],float); g3=lambda q,s=1: (-q[1]*s,q[2],-q[0]); AX,TJ,c_=sub.ch.AX,sub.ch.TJ,np.array(sub.ch.PORT); TIP=TJ+np.array(sub.ch.RAM[1]); RB=np.array(sub.ch.RAM[0]); both=lambda n,p: {n+'_l':g3(p),n+'_r':g3(p,-1)}
NODES=dict(body=(0,0,0),room=(0,0,0),**both('pod',AX),**both('prop',AX+[-.99,0,0]),**both('lamp',AX),tail=g3(TJ),boot=g3(TJ),**both('ram',RB),**both('rod',TIP),lid=g3((sub.ch.LID[0]+sub.ch.LID[1],0,-.13)),plug=g3(sub.HINGE),**both('charge',(-1.0,1.0,-.45)),flap=g3(sub.cb.HINGE),charm=g3(sub.HOOK),keepsake=g3(sub.HOOK),line=(0,0,0),**{a+k:g3(M.translation) for a,L in (('key_',sub.KEY),('on_',sub.BESIDE)) for k,M in L.items()},on_end=g3(sub.KEY['lamps'].translation),on_slot=g3(sub.KEY['watch'].translation),rest_l=g3((sub.cb.DRIVER[0]+sub.cb.REST[0],sub.cb.REST[1],sub.cb.Z0+sub.cb.REST[2][0])),rest_r=g3((sub.cb.DRIVER[0]+sub.cb.REST[0],-sub.cb.REST[1],sub.cb.Z0+sub.cb.REST[2][1])),stick_l=g3(sub.LEVER_L),stick_r=g3(sub.STICK_R),**{k:g3(sub.wh.seat(*w).translation) for k,w in zip(('wheel_l','wheel_r','wheel_t'),sub.wh.WAY)}); FORM_NODE=dict(cowl='pod',lampshell='lamp',tail_root='tail',fan='tail',boot='boot',cover_lid='lid'); PARTS={}
HULL=('cover_top','cover_low','cover_rib','cover_lid','cowl','lampshell','tail_root')      # the big outer forms: the solid balls of the record are measured against them
OUTSIDE=('body','pod_l','pod_r','prop_l','prop_r','lamp_l','lamp_r','tail','boot','ram_l','ram_r','rod_l','rod_r','lid','wheel_l','wheel_r','wheel_t')
def middle(f,X,F,N):
    """the thinned half's open edge runs exactly along the middle line again, so that the two halves meet without a crack"""
    E=np.sort(np.vstack([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]),1); u,c=np.unique(E,axis=0,return_counts=True); k=np.unique(u[c==1]); k=k[X[k,1]<.06]; x=X[k].copy(); x[:,1]=0.
    for _ in range(4): d=f(*x.T); g=np.stack([f(*(x+a).T)-f(*(x-a).T) for a in np.eye(3)*.001],1)/.002; g[:,1]=0; x-=np.clip(d/np.maximum((g*g).sum(1),.3),-.02,.02)[:,None]*g
    ok=np.linalg.norm(x-X[k],axis=1)<.07; X=X.copy(); X[k[ok]]=x[ok]; N=sub.ch.normals(f,X); return X,N
def collect(ratio):
    P={}; PARTS.clear(); g=bpy.context.evaluated_depsgraph_get()
    for o in [o for o in bpy.data.objects if o.type in ('MESH','FONT') and not o.hide_render]:
        n=o.name.split('.')[0].rsplit('_',1)[0] if o.name.split('.')[0][-1].isdigit() else o.name.split('.')[0]; me=bpy.data.meshes.new_from_object(o.evaluated_get(g),depsgraph=g); M=np.array(o.matrix_world); q=ratio(n); q=q/(2*(len(sub.RAW[n][1]) if n in sub.RAW else len(me.polygons))) if q>1 else q
        fine=None
        if n in sub.FIELDS:      # the big forms: what lies hidden in another one goes first, then the rest is thinned; each point keeps the fine form's place and light
            X,F=sub.RAW[n]; F=np.vstack([F[:,[0,1,2]],F[:,[0,2,3]]]); hid=sub.ch.hidden(X) if n=='chassis' else sub.ch.FORMS['chassis'](*X.T)<-.008 if n in HULL[:4] else np.zeros(len(X),bool); F=F[~hid[F].all(1)]; half=n in sub.ch.FORMS; F=F[(X[F,1]>-1e-6).all(1)] if half else F; F=thin.trim(F) if half else F; u,F=np.unique(F,return_inverse=True); X=X[u]; X,F,fine,off=thin.thin(X,F.reshape(-1,3),sub.ch.normals(sub.FIELDS[n],X),round(q*(1 if half else 2)*len(sub.RAW[n][1])))
            if half: F=F[~thin.crumbs(X,F)]
            if n in EVEN: X,F,fine=thin.even(X,F,sub.FIELDS[n],EVEN[n][LOD])
            if half and n not in ('cowl','lampshell'): X,fine=middle(sub.FIELDS[n],X,F,fine)      # one half is thinned, the other is its mirror picture: both wear one skin
        elif q<1:      # the shared parts come finer than the game needs
            t=bpy.data.objects.new('thin',me); bpy.context.collection.objects.link(t); d=t.modifiers.new('d','DECIMATE'); d.ratio=q; bpy.context.view_layer.update(); g=bpy.context.evaluated_depsgraph_get(); me2=bpy.data.meshes.new_from_object(t.evaluated_get(g)); bpy.data.objects.remove(t); g=bpy.context.evaluated_depsgraph_get(); me=me2
        if not me.polygons: continue
        if fine is not None: t_=X[F]; F=F if (np.cross(t_[:,1]-t_[:,0],t_[:,2]-t_[:,0])*fine[F[:,0]]).sum()>0 else F[:,::-1]; L=F; lv=np.arange(len(X)); cn=fine
        else: me.calc_loop_triangles(); L=np.array([t.loops for t in me.loop_triangles]); lv=np.array([l.vertex_index for l in me.loops]); X=np.array([v.co for v in me.vertices]); cn=np.array([c.vector for c in me.corner_normals])
        key=np.round(np.c_[lv,cn*(1 if n!='nr' else 50)],1); _,first,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); V=X[lv[first]]; N=cn[first]; F=inv.reshape(-1)[L]      # one point for each side of a hard edge
        V=V@M[:3,:3].T+M[:3,3]; N=N@np.linalg.inv(M[:3,:3]); N/=np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-9); V,N=V@G.T,N@G.T
        if np.linalg.det(M[:3,:3])<0: F=F[:,::-1]
        t=V[F]; fn=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]); k=np.linalg.norm(fn,axis=1)>1e-10; F=F[k]
        m=o.data.materials[0]; b=m.node_tree.nodes.get('Principled BSDF')
        if b: col=np.array(b.inputs['Base Color'].default_value[:3]); r=b.inputs['Roughness'].default_value; e=min(b.inputs['Emission Strength'].default_value,5) if m.name in GLOW else 1.2 if n=='door' else 0
        else: col,r,e=np.ones(3),.03,0
        s='lamp' if n=='nose_lamp' else 'pulse' if n in ('beacon','charge_bar') else 'way' if n=='door' else 'line' if n=='lightline' else 'halo' if n=='halo' else n if n.startswith('on_') else 'pool' if n=='door_water' else 'glass' if m.name=='glass' else 'hull' if n in paint.FORMS else 'shell'; node=o.get('node') or (o.parent.get('node') if o.parent else None) or 'body'
        if n in ('blade','hub','spiral'): c=V.mean(0); node=min(('prop_l','prop_r'),key=lambda k:np.linalg.norm(np.array(NODES[k])-c))
        if n in sub.ch.FORMS: node=FORM_NODE.get(n,'body'); two=node in ('pod','lamp'); node,other=(node+'_l',node+'_r') if two else (node,node)
        if s=='shell' and node in OUTSIDE: s='hull'; e=-1. if m.name in ('m_ti','titanium') else e      # what is bolted on outside wears the same paint, bare metal is bare metal
        E_=(np.tile(np.append(np.sqrt(col),1.),(len(V),1)),np.tile([r,e],(len(V),1))); PARTS[n]=PARTS.get(n,0)+len(F)*(2 if n in sub.ch.FORMS else 1)
        if n=='nr': E_[1][:,0]=.42      # the number is paint like the coat under it: it chips with it (look/ship_scars.gdshaderinc tells stuffs by how rough they are)
        if n in ('dash','crook','bezel','plate','key_bar','rail','key_well','stick_head','grip_cap','drum_cap','stick_ring','thumb_ring'): E_[0][:,:3]*=.42**.5      # it lies open to the sky under the glass: as dark as the cockpit Gary knew ("I prefer the black from the previous cockpit")
        if n in ('key','key_arm'): E_[0][:,:3]*=.66**.5      # the sun falls right on them
        if n=='key_pale': E_[0][:,:3]=np.sqrt([.46,.43,.36])      # ivory: in the hull's own white it shone like a lamp by day
        if n=='dash': B_=sub.cb.stage(np.c_[-V[:,2],-V[:,0],V[:,1]]); E_[0][B_,:3]=np.sqrt([.0021,.0030,.0040]); E_[1][B_,0]=1.      # behind the displays it is black, whatever light falls in (1 = no shine at all)
        if n=='dash': E_[1][:,1]=np.where(B_,0.,np.clip(.5+sub.cb.root_of(np.c_[-V[:,2],-V[:,0],V[:,1]])*4.,0,1))      # it has no glow of its own: here stands how far the seam is where the cases grow out of the base
        if n=='fan':      # the soft fan lets light through where it is thin: dark at its root, sea green at its edge
            x_,z_=-V[:,2]-sub.ch.TJ[0],V[:,1]-sub.ch.TJ[2]; k_=np.clip(np.hypot(x_,z_)/np.maximum(sub.ch.edge(np.degrees(np.arctan2(z_,-x_))),.2),0,1)[:,None]; k_=np.clip((k_-.30)/.72,0,1)**1.7; c_0=np.array([.012,.022,.030]); c_1=np.array([.045,.200,.225]); E_=(np.c_[np.sqrt(c_0+(c_1-c_0)*k_),np.ones(len(V))],np.c_[np.full(len(V),r),.9*k_])
        if n in sub.ch.FORMS: M_=np.array([-1.,1,1]); P.setdefault((node,s),[]).append((V,N,F,*E_,n+':l')); P.setdefault((other,s),[]).append((V*M_,N*M_,F[:,::-1],E_[0].copy(),E_[1].copy(),n+':r'))
        else: P.setdefault((node,s),[]).append((V,N,F,*E_,n))
    return P
CAST=dict(chassis=.20,cover_top=.32,cover_low=.12,cover_rib=.40,cover_lid=.035,cowl=.30,lampshell=.10,tail_root=.10,fan=.05,boot=.05,sofa=.060,sofa_shell=.060,sofa_flap=.012,sofa_base=.02,pilot=.20,pilot_shell=.19,pilot_foot=.05,rest=.045,mat_=.02)      # the big forms' shares of the triangles set for them
CLOSE=dict(dash=(7600,2300,420),pilot=(3600,1100,260),pilot_shell=(3200,1000,240),pilot_foot=(900,360,110),rest=(850,260,60))      # she sits half a metre from them: many more than their size would ask for
EVEN=dict(dash=(.080,.13,.30)); LOD=0      # m: no edge longer than that, where the light glides over padded hide
GLOW=('m_lamp','m_stat','lamp','status','shine')
def join(L):
    k=np.cumsum([0]+[len(q[0]) for q in L]); return [np.vstack([q[0] for q in L]),np.vstack([q[1] for q in L]),np.vstack([q[2]+a for q,a in zip(L,k)]),np.vstack([q[3] for q in L]),np.vstack([q[4] for q in L])]
def openness(J,rays=40,reach=1.3,only=None):      # part of the half ball over a point from which light can come
    S=[J[k] for k in J if k[1] in ('hull','shell')]; k=np.cumsum([0]+[len(q[0]) for q in S]); T=BVHTree.FromPolygons(np.vstack([q[0] for q in S]).tolist(),np.vstack([q[2]+a for q,a in zip(S,k)]).tolist()); i=np.arange(rays)+.5; z=np.sqrt(1-i/rays); f=i*2.39996; D=np.stack([np.sqrt(1-z*z)*np.cos(f),np.sqrt(1-z*z)*np.sin(f),z],1)
    for q in (S if only is None else [J[k] for k in only if k[1] in ('hull','shell')]):
        for a,(v,n) in enumerate(zip(q[0],q[1])):
            u=np.cross(n,[1,0,0] if abs(n[0])<.8 else [0,1,0]); u/=np.linalg.norm(u)+1e-9; w=np.cross(n,u); o=Vector(v+n*.006); h=0.
            for d in D@np.array([u,w,n]):
                r=T.ray_cast(o,Vector(d),reach)[3]; h+=1. if r is None else (r/reach)**.7
            q[3][a,3]=h/rays
        soft=np.abs(q[4][:,0]-.62)<.004      # the dashboard's hide: forty rays a point leave specks, and on black leather each speck is a crease
        for _ in range(4 if soft.any() else 0): E=np.vstack([q[2][:,[0,1]],q[2][:,[1,2]],q[2][:,[2,0]]]); E=np.vstack([E,E[:,::-1]]); E=E[soft[E].all(1)]; a_=np.bincount(E[:,0],q[3][E[:,1],3],len(soft)); c_n=np.bincount(E[:,0],minlength=len(soft)); k_=soft&(c_n>0); q[3][k_,3]=.4*q[3][k_,3]+.6*a_[k_]/c_n[k_]
        E=np.vstack([q[2][:,[0,1]],q[2][:,[1,2]],q[2][:,[2,0]]]); E=np.vstack([E,E[:,::-1]]); o_=q[3][:,3].copy(); hi=np.zeros(len(o_)); lo=np.ones(len(o_)); np.maximum.at(hi,E[:,0],o_[E[:,1]]); np.minimum.at(lo,E[:,0],o_[E[:,1]]); k_=np.unique(E[:,0]); q[3][k_,3]=np.clip(o_,lo,hi)[k_]      # one point whose rays slipped through another part shone as a blue dot in the black: none is more open than all its neighbours, none less
def read(path):      # a model written by glb(), as collect() and join() hold it
    b=open(path,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); B=b[28+n:]; J={}
    def get(i): a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; d=np.frombuffer(B,{5126:'<f4',5121:'u1',5125:'<u4'}[a['componentType']],offset=v['byteOffset'],count=v['byteLength']//{5126:4,5121:1,5125:4}[a['componentType']]); return d.reshape(a['count'],-1) if a['type']!='SCALAR' else d.reshape(-1,3).astype(int)
    for q in j['nodes']:
        for p in j['meshes'][q['mesh']]['primitives']: a=p['attributes']; J[q['name'],j['materials'][p['material']]['name']]=[get(a['POSITION'])+np.array(q['translation']),get(a['NORMAL']),get(p['indices']),get(a['COLOR_0'])/255.,get(a['TEXCOORD_0'])]+([get(a['TEXCOORD_1'])] if 'TEXCOORD_1' in a else [])
    return J
def refront(old,new):      # BALL=...: what is new goes onto the hull that stays: its lamps get a new front, scraps of skin come off
    for k,q in old.items():
        if k[1]=='hull' and len(q)>5:
            F=q[2]; skin=(q[5][F[:,0],0]>=0); bad=np.zeros(len(F),bool); bad[skin]=thin.crumbs(q[0],F[skin])
            if k[0][:5]=='lamp_': p=q[0]-np.array(NODES[k[0]]); f=(q[5][:,0]<0)&(-p[:,2]>sub.gear.FRONT['x'])&(np.hypot(p[:,0],p[:,1])<sub.gear.FRONT['r']); bad|=f[F].all(1)
            F=F[~bad]; u,F=np.unique(F,return_inverse=True); print(f'  {k[0]}: {bad.sum()} old triangles off'); q=[q[0][u],q[1][u],F.reshape(-1,3),q[3][u],q[4][u],q[5][u]]
            if k in new: a=new[k]; a[3][:,3]=1.; n=len(q[0]); q=[np.vstack([q[i],a[i] if i!=2 else a[2]+n]) for i in range(5)]+[np.vstack([q[5],np.full((len(a[0]),2),-1.)])]
            old[k]=q
    return {**old,**{k:v for k,v in new.items() if k not in old or k[1]!='hull'}}
def glb(path,J):
    B=b''; views=[]; acc=[]; meshes=[]; nodes=[]; mats=sorted({k[1] for k in J})
    def put(a,ct,ty,target,norm=False):
        nonlocal B
        B+=b'\0'*(-len(B)%4); d=a.tobytes(); views.append(dict(buffer=0,byteOffset=len(B),byteLength=len(d),target=target)); q=dict(bufferView=len(views)-1,componentType=ct,count=len(a) if ty!='SCALAR' else a.size,type=ty)
        if norm: q['normalized']=True
        if ty=='VEC3' and target==34962: q['min']=a.min(0).tolist(); q['max']=a.max(0).tolist()
        acc.append(q); B+=d; return len(acc)-1
    for node in NODES:
        o=np.array(NODES[node],float); pr=[]
        for k in sorted(J):
            if k[0]!=node: continue
            V,N,F,C,U=J[k][:5]; two=dict(TEXCOORD_1=put(J[k][5].astype('<f4'),5126,'VEC2',34962)) if len(J[k])>5 else {}; pr.append(dict(attributes=dict(**two,POSITION=put((V-o).astype('<f4'),5126,'VEC3',34962),NORMAL=put(N.astype('<f4'),5126,'VEC3',34962),COLOR_0=put((np.clip(C,0,1)*255+.5).astype('u1'),5121,'VEC4',34962,True),TEXCOORD_0=put(U.astype('<f4'),5126,'VEC2',34962)),indices=put(F.astype('<u4').ravel(),5125,'SCALAR',34963),material=mats.index(k[1])))
        if not pr: continue      # nothing of it is left at this distance
        meshes.append(dict(name=node,primitives=pr)); nodes.append(dict(name=node,mesh=len(meshes)-1,translation=o.tolist()))
    j=json.dumps(dict(asset=dict(version='2.0',generator='small_sub/build.py'),scene=0,scenes=[dict(nodes=list(range(len(nodes))))],nodes=nodes,meshes=meshes,materials=[dict(name=m) for m in mats],accessors=acc,bufferViews=views,buffers=[dict(byteLength=len(B))]),separators=(',',':')).encode(); j+=b' '*(-len(j)%4); B+=b'\0'*(-len(B)%4)
    open(path,'wb').write(struct.pack('<III',0x46546C67,2,28+len(j)+len(B))+struct.pack('<II',len(j),0x4E4F534A)+j+struct.pack('<II',len(B),0x004E4942)+B)
FINE=('lamp','blade','hub','vane','duct','handle','foot','nr','guard','spiral')
MID=('on_call','on_lamps','on_sonar','on_watch','on_end','on_slot','plate','bolt','gw_key','gw_nut','thumb_ring','key_well','halo')      # not seen from 11 m
FAR=(*MID,'crook','thread','thumb','stick_boot','stick_ring','drum_cap','rest_rod','mat_','grip_cap','bezel','plate','rail','stick_head','rod','roller','hold','grip_out','eye_foot','eye_ring','valve','spiral','guard','nose_ring','duct_band','duct_lip','air','handle','screen','lamp_house','foot','nr','key','key_arm','key_ball','key_bar','key_pale','on_call','on_lamps','on_sonar','on_watch','on_end','on_slot','boot','bead','scallop','hook','vane','gw_key','gw_mark','gw_nut','gw_axle','gw_bridge','gw_band','gw_ear','gy_pin','gy_pin2','gy_cup','gy_spot','gy_nut','gy_axle','gy_glass','gy_root','gy_grip','gy_line')      # too small to be seen from the far model's distance
for lod,(err,small,cast) in enumerate(((.0036,.45,18900),(.012,.18,9300),(.05,.06,3200))):
    if ONLY is not None and lod!=ONLY: continue
    LOD=lod
    t=time.time(); bpy.ops.wm.read_factory_settings(use_empty=True); kit.MAT.clear(); kit.OUT.clear(); kit.ERR=err; sub.build('ball' if BALL else ''); bpy.context.view_layer.update(); P=collect(lambda n: CLOSE[n][lod] if n in CLOSE else cast*CAST[n] if n in CAST else small if n.split('_')[0] in FINE else 1)
    if lod: P={k:[q for q in L if q[5].split(':')[0] not in (FAR if lod==2 else MID)] for k,L in P.items()}
    J={k:join(L) for k,L in P.items() if L}; NEW=None
    if BALL: NEW=[k for k in J if k[0][:5]!='lamp_']; rides={k[0] for k in NEW}|{'ground'}; J=refront({k:v for k,v in read(f'{BALL}/small_sub_{lod}.glb').items() if k[0] not in rides},J); [shutil.copy(f'{BALL}/small_sub_{lod}_{q}.png',OUTD) for q in 'mn' if lod<2 and os.path.abspath(BALL)!=os.path.abspath(OUTD)]
    openness(J,40 if lod<2 else 24,only=NEW)
    for k in J:
        if k[0]=='keepsake' and len(J[k][3]): J[k][3][:,3]=1.      # its ribs are finer than the rays can tell: they only gave it specks
    if lod<2 and not BALL:      # the painted skin of the big forms (paint.py): worked out for the left half, the right wears it mirrored
        S=[]; rest={}      # S: node, where its points lie in J, their number, triangles, form
        for key,L in P.items():
            if key[1]!='hull': continue
            at=0
            for a in L:
                n_,h=(a[5].split(':')+[''])[:2]
                if n_ in paint.FORMS and h: (S.append((key,at,len(a[0]),a[2],n_)) if h=='l' else None)
                else: rest.setdefault(key,[]).append(a[2]+at)
                at+=len(a[0])
        k_=np.cumsum([0]+[s[2] for s in S]); cat=lambda j: np.vstack([J[s[0]][j][s[1]:s[1]+s[2]] for s in S]); V,N,C,U=cat(0),cat(1),cat(3),cat(4)
        i,F,uv=paint.bake(V@G,N@G,np.vstack([s[3]+a for s,a in zip(S,k_)]),C[:,3],np.concatenate([np.full(len(s[3]),paint.FORMS.index(s[4])) for s in S]),f'{OUTD}/small_sub_{lod}',2048>>lod); M_=np.array([-1.,1,1]); new={}
        for s,a,b in zip(S,k_[:-1],k_[1:]):
            m=(i>=a)&(i<b); w=np.cumsum(m)-1; f=w[F[m[F[:,0]]]]; j=i[m]; q=[V[j],N[j],f,C[j],U[j],uv[m]]; other=(s[0][0][:-2]+'_r' if s[0][0][-2:]=='_l' else s[0][0],'hull'); new.setdefault(s[0],[]).append(q); new.setdefault(other,[]).append([q[0]*M_,q[1]*M_,f[:,::-1],q[3],q[4],q[5]])
        for key in {k for k in J if k[1]=='hull'}:
            L=new.get(key,[]); q=J[key]
            if key in rest: u,R_=np.unique(np.vstack(rest[key]),return_inverse=True); L=L+[[q[0][u],q[1][u],R_.reshape(-1,3),q[3][u],q[4][u],np.full((len(u),2),-1.)]]
            z=np.cumsum([0]+[len(a[0]) for a in L]); J[key]=[np.vstack([a[c] for a in L]) if c!=2 else np.vstack([a[2]+o for a,o in zip(L,z)]) for c in range(6)]
    for k in J:
        if k[1]=='hull' and len(J[k])<6: J[k]=J[k]+[np.full((len(J[k][0]),2),-1.)]      # no place on the skin's sheet
    f=f'{OUTD}/small_sub_{lod}.glb'; glb(f,J)
    A_=np.vstack([q[0] for q in J.values()]); print(f"lod {lod}: {sum(len(q[2]) for q in J.values())} triangles, {sum(len(q[0]) for q in J.values())} points, {len(J)} surfaces, {os.path.getsize(f)//1024} KB, box {A_.min(0).round(2)} {A_.max(0).round(2)}, {time.time()-t:.0f} s")
    print('  heaviest:',sorted(PARTS.items(),key=lambda q:-q[1])[:14])
