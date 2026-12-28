"""Puts the maker's newest snapper, clownfish or sergeant major into the poses of a Blender picture's pack (tools/keyframe_stage.gd).

    python3 keyframe_fish.py PACK_DIR FISH_NEAR_GLB OUT_DIR [snapper|clownfish|sergeant] [OPEN[,DOWN]] [JAW[,COVER[,CORNER]]] [OWN]

The pack holds every fish already bent into its pose. The pose is read back as a smooth map of the fish's own coordinates
(the pack's fish at rest against the bent mesh, matched by UV) and laid on the new near level, so shape, joins and paint are
the game's and only the pose is the picture's. Each eye gets the frame the game's eye dome is drawn from.
Writes one GLB per piece, named as in the pack's mesh folder: they take the old ones' place, and FISH_NEAR_GLB that of
snapper_near_with_textures.glb or clownfish_near_with_textures.glb (its textures). PACK_DIR stays the pack as it was: the pose is read from its own fish.
OPEN = degrees the breast fins swing out from the body about their roots, as a fish holds them when it hovers (0 = as in the pack); DOWN = degrees they paddle down.
A sergeant major is a fish of the small school 5 m off: it takes the MIDDLE level (abudefduf_vaigiensis_nemo/fish.glb), the pack's fish at rest is the plain species' own file
(abudefduf_vaigiensis/fish.glb), and FISH_GLB stands in the pack as sergeant_with_textures.glb: the stage then wears its coat.
JAW, COVER = how far the mouth and the gill covers stand open, as shares of the maker's reach (its "curious": 0.22 to 0.3 and 0.25); CORNER = how far the corners of the
mouth are drawn up (+) or down (-), -1 to 1. The head turns on the maker's own bones, as in a swimming school (creature_school.gdshader head_pose, creature_school_mesh.gd mouth_weights).
OWN = how much of its own swim each fish of a group has (0 = the pack's: seven snappers in three poses, eighteen sergeant majors in five; both garden judges read copies, 25 Dec). At 1 every
fish stands at its own moment of the swimming wave, laid on the pack's pose (the big one in front keeps the picture's); the group's pieces are then written once a place and OUT_DIR/scene.json names them
(copy it over the pack's; the files go into its mesh folder as before). The more fish, the more meshes: the same triangles, no longer drawn in one call.
"""
import os
import sys

import json,struct
import numpy as np
from scipy.spatial import cKDTree

def glb(f):
    b=open(f,'rb').read();n=struct.unpack('<I',b[12:16])[0];return json.loads(b[20:20+n]),b[28+n:]
T={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'};C={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
def acc(d,b,i):
    a=d['accessors'][i];v=d['bufferViews'][a['bufferView']];c=C[a['type']];t=np.dtype(T[a['componentType']]);o=v.get('byteOffset',0)+a.get('byteOffset',0);s=v.get('byteStride',0)
    if s and s!=c*t.itemsize: return np.ndarray((a['count'],c),t,b,o,(s,t.itemsize)).copy()
    return np.frombuffer(b,t,a['count']*c,o).reshape(-1,c)
def parts(f):
    d,b=glb(f);o={}
    for nd in d['nodes']:
        if 'mesh' in nd: o[nd['name']]=([ (acc(d,b,p['attributes']['POSITION']),acc(d,b,p['attributes']['TEXCOORD_0']) if 'TEXCOORD_0' in p['attributes'] else None) for p in d['meshes'][nd['mesh']]['primitives']],{k:nd[k] for k in('translation','rotation','scale','matrix') if k in nd})
    return o
PK,OUT=[os.path.join(x,'') for x in (sys.argv[1],sys.argv[3])]; os.makedirs(OUT,exist_ok=True)
def write(path,prims,name):
    bl=b'';v=[];a=[];ps=[]
    def put(x,t,ty,mm=False):
        nonlocal bl; v.append({'buffer':0,'byteOffset':len(bl),'byteLength':x.nbytes}); bl+=x.tobytes()+b'\0'*(-x.nbytes%4); e={'bufferView':len(v)-1,'componentType':t,'count':len(x),'type':ty}
        if mm: e['min']=[float(q) for q in x.min(0)]; e['max']=[float(q) for q in x.max(0)]
        a.append(e); return len(a)-1
    for p,n,uv,uv2,i,*tg in prims:
        at={'POSITION':put(p.astype('<f4'),5126,'VEC3',True),'NORMAL':put(n.astype('<f4'),5126,'VEC3'),'TEXCOORD_0':put(uv.astype('<f4'),5126,'VEC2')}
        if tg: at['TANGENT']=put(tg[0].astype('<f4'),5126,'VEC4')
        if uv2 is not None: at['COLOR_0']=put(uv2.astype('<f4'),5126,'VEC%d'%uv2.shape[1])
        ps.append({'attributes':at,'indices':put(i.astype('<u4').reshape(-1,1),5125,'SCALAR')})
    j=json.dumps({'asset':{'version':'2.0'},'buffers':[{'byteLength':len(bl)}],'bufferViews':v,'accessors':a,'meshes':[{'primitives':ps}],'nodes':[{'mesh':0,'name':name}],'scenes':[{'nodes':[0]}],'scene':0}).encode(); j+=b' '*(-len(j)%4)
    open(path,'wb').write(struct.pack('<4sIIII',b'glTF',2,28+len(j)+len(bl),len(j),0x4E4F534A)+j+struct.pack('<I4s',len(bl),b'BIN\0')+bl)
def flesh(d,b,at):     # where a fin is flesh and lit as the body's skin (vertex colour R, creature_school.gdshader fin_flesh); the other channels are its sway in a swim, and a posed fish holds still
    if 'COLOR_0' not in at: return None
    a=d['accessors'][at['COLOR_0']]; r=acc(d,b,at['COLOR_0'])[:,0]/{5121:255.,5123:65535.,5126:1.}[a['componentType']]; return np.stack([r]+[np.ones(len(r))]*3,1)
def full(f):
    d,b=glb(f);o={}
    for nd in d['nodes']:
        if 'mesh' not in nd or 'material' not in d['meshes'][nd['mesh']]['primitives'][0]: continue      # (its shapes for collision carry none)
        assert not {'translation','rotation','scale','matrix'}&set(nd), nd
        o[nd['name']]=[(d['materials'][p['material']]['name'],)+tuple(acc(d,b,p['attributes'][k]).astype(float) if k in p['attributes'] else None for k in('POSITION','NORMAL','TEXCOORD_0'))+(flesh(d,b,p['attributes']) if nd['name'].startswith('fin') else None,)+(acc(d,b,p['indices']).ravel(),) for p in d['meshes'][nd['mesh']]['primitives']]
        for p in d['meshes'][nd['mesh']]['primitives']: attrs.add(tuple(p['attributes']))
    return o
KIND=sys.argv[4] if len(sys.argv)>4 else 'snapper'; OPEN=np.radians([float(x) for x in ((sys.argv[5] if len(sys.argv)>5 else '0')+',0').split(',')[:2]]); GROUPS={'snapper':('hero','snaps'),'clownfish':('clown',),'sergeant':('serg',)}[KIND]
def eye_axis(f):     # the way the left eye looks, as the maker wrote it into the eye's material
    return next(m for m in glb(f)[0]['materials'] if m['name']=='eye')['extras']['alien_ocean']['eye']['dome']['axis_gltf']
attrs=set(); MID=KIND=='sergeant'; BODY='body' if MID else 'body_near'; AX=None if MID else eye_axis(sys.argv[2])
def feats(x,k,x0,sx):
    t=(x[:,0]-x0)/sx; T=np.stack([t**i for i in range(k+1)],1); return np.concatenate([T,T*x[:,1:2],T*x[:,2:3]],1)
def bend(old,new,k):     # the pose as a smooth map of the fish's own coordinates: f(x) + y g(x) + z h(x)
    x0=old[:,0].mean(); sx=np.ptp(old[:,0])/2+1e-9; F=feats(old/1,k,x0,sx); s=np.r_[np.ones(k+1),np.full(2*k+2,30.)]; W=np.linalg.lstsq(np.r_[F*s,1e-4*np.eye(F.shape[1])*len(F)**.5],np.r_[new,np.zeros((F.shape[1],3))],rcond=None)[0]*s[:,None]
    return (lambda q: feats(q,k,x0,sx)@W), new-F@W
def near_body(q):     # a fin's root: its points nearest the body
    d=cKDTree(snap[BODY][0][1]).query(q)[0]; return q[d<=np.quantile(d,.1)]
def towards(ax,tip,goal,ang):     # the turn about ax that takes the tip towards goal (row vectors)
    a=ang*np.sign(np.cross(ax,tip)@goal); K=np.array([[0,-ax[2],ax[1]],[ax[2],0,-ax[0]],[-ax[1],ax[0],0]]); return (np.eye(3)+np.sin(a)*K+(1-np.cos(a))*K@K).T
def paired(f,old,new,root,fin,out):     # a paired fin rides on the body's bend and is turned about its own root: true also where the new fin is longer or lies further back than the pack's
    d=cKDTree(snap[BODY][0][1]).query(old)[0]; o=f(old[d<=np.quantile(d,.1)]).mean(0); P=f(old)-o; o2=new[d<=np.quantile(d,.1)].mean(0); Q=new-o2
    U,S,V=np.linalg.svd(P.T@Q); s=np.sign(np.linalg.det(U@V)); s=1. if s==0 else s; k=np.argmin(S); D=np.ones(3); D[k]=s; R=U@np.diag(D)@V; r0=f(root).mean(0)
    side=r0-f(root*[1,1,0]).mean(0); side/=np.linalg.norm(side); up=f(root+[0,1e-3,0]).mean(0)-r0; up/=np.linalg.norm(up); tip=((f(fin)-r0)@R).mean(0)     # the fish's own side and upright
    O=towards(side,tip,-up,out[1])@towards(up,tip,side,out[0])     # first down along the body, then out from it
    return (lambda q: (f(q)-r0)@R@O+r0), (P@R-Q)
def slope(f,p,flat=False):     # how the pose stretches and turns the fish at p, one column for each of its own directions
    e=1e-4; J=np.stack([(f(p+e*np.eye(3)[c])-f(p-e*np.eye(3)[c]))/(2*e) for c in range(3)],2)
    if flat: c=np.cross(J[:,:,0],J[:,:,1]); J[:,:,2]=c/np.sqrt(np.linalg.norm(c,axis=1,keepdims=True))   # a flat fin says nothing about its own thickness: it grows as the fin does
    return J
def pinned(f,old,new,root):     # a fin of the midline: its own points, the new fin's root held on the body, and as thick as it is long and high
    k=max(1,len(old)//len(root)); A=np.r_[old,np.repeat(root,k,0)]; B=np.r_[new,np.repeat(f(root),k,0)]; m=bend(A,B,4)[0]
    h=.01*np.ptp(old[:,0]); t=h*slope(m,old,True)[:,:,2]; m=bend(np.r_[A,old+[0,0,h],old-[0,0,h]],np.r_[B,m(old)+t,m(old)-t],4)[0]; return m,new-m(old)
def to_scale(m,old,new,root):
    """a tail longer than the pack's bends as the pack's does, only larger: its points are read inside the old tail's reach and the way from its root is scaled back up. Past the old tail's end the map is a
    guess: longer lobes were drawn out into horns or curled in (27 Dec). Returns the map and the scale."""
    o=root.mean(0,keepdims=True); to=np.sign((old[:,0]-o[0,0]).mean()); an=lambda q: np.arctan2(q[:,1]-o[0,1],to*(q[:,0]-o[0,0])); rr=lambda q: np.linalg.norm((q-o)[:,:2],axis=1)
    far=rr(new)>.4*rr(new).max(); ao,ro,aq,rq=an(old),rr(old),an(new[far]),rr(new[far]); w=np.radians(4); wide=np.quantile(ao[ro>.6*ro.max()],[.02,.98])
    reach=np.array([ro[abs(ao-t)<w].max() if (abs(ao-t)<w).any() else np.nan for t in np.clip(aq,*wide)]); s=float(np.clip(np.nanmin(reach/rq),.4,1.)); return (lambda q: m(o)+(m(o+(q-o)*s)-m(o))/s),s
def turn(f,p,n,flat=False):
    J=slope(f,p,flat); m=np.linalg.solve(np.transpose(J,(0,2,1)),n[...,None])[...,0]; return f(p),m/np.linalg.norm(m,axis=1,keepdims=True)
def off_faces(p,n,i):     # degrees between the normals and the faces they stand on, median: a posed fin that says much more than the fish as built is lit from the wrong side
    i=np.asarray(i).reshape(-1,3).astype(int); g=np.cross(p[i[:,1]]-p[i[:,0]],p[i[:,2]]-p[i[:,0]]); v=np.zeros_like(p,dtype=float)
    for k in range(3): np.add.at(v,i[:,k],g)
    l=np.linalg.norm(v,axis=1); q=l>0; return np.degrees(np.median(np.arccos(np.clip((v[q]*n[q]).sum(1)/l[q],-1,1))))
def act(f,parts,jaw,cover,corner):     # the head's bones turned at rest, before the body's pose is laid on: positions and normals of every part
    d,b=glb(f); sw=next(x['swim'] for x in (n.get('extras',{}).get('alien_ocean',{}) for n in d['nodes']) if 'swim' in x); hb=sw['head_bones']; far=sw['head_motion']['reach_deg']; g=jaw*far['jaw']
    names=[d['nodes'][j]['name'] for j in d['skins'][0]['joints']]; M={}
    for k,h in hb.items():
        deg=g if k=='jaw' else h['share']*g if k=='hyoid' else cover*far['cover'] if k.startswith('opercle') else np.interp(g,h['gape_deg'],h['turn_deg']); t=np.radians(deg); u=np.array(h['axis_gltf'],float); u/=np.linalg.norm(u)
        K=np.array([[0,-u[2],u[1]],[u[2],0,-u[0]],[-u[1],u[0],0]]); mv=np.array([np.interp(g,h['gape_deg'],np.array(h['slide_m'])[:,c]) for c in range(3)]) if 'slide_m' in h else np.zeros(3); M[names.index(k)]=(np.eye(3)+np.sin(t)*K+(1-np.cos(t))*K@K,np.array(h['pivot_m'],float),mv)
    ws={}; alone=[]; ric=names.index('rictus')
    for nd in d['nodes']:
        if 'mesh' not in nd: continue
        for k,p in enumerate(d['meshes'][nd['mesh']]['primitives']):
            at=p['attributes']; J=acc(d,b,at['JOINTS_0']).astype(int); W=acc(d,b,at['WEIGHTS_0']).astype(float); W/=W.sum(1,keepdims=True); ws[nd['name'],k]=(J,W); alone.append(parts[nd['name']][k][1][(W*(J==ric)).sum(1)>=.9])
    at=np.concatenate(alone)[:,:2].mean(0); eye=np.concatenate([x[1] for n in parts if n.startswith('eye_') for x in parts[n]])[:,:2]; ec=(eye.min(0)+eye.max(0))/2; er=np.ptp(eye,0).mean()/2; ss=lambda a,b,x: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
    for n in parts:
        for k,x in enumerate(parts[n]):
            P,N=x[1],x[2]; J,W=ws[n,k]; Q=np.zeros_like(P); R=np.zeros_like(N); rest=np.ones(len(P))
            u=P[:,0]/at[0]; h=np.minimum(abs(P[:,1]-at[1])/(.6*at[0]),1); w=np.where(u<1,np.clip(u,0,1)**2,1-ss(1,1.8,u))*ss(1.15,1.9,np.linalg.norm(P[:,:2]-ec,axis=1)/er)*(1-h*h)**2     # the corners' share, by where a point lies
            if n.startswith('eye_'): w=w*0
            P=P+(w*.18*at[0])[:,None]*np.array([.3*abs(corner),corner,0])
            for j,(T,o,mv) in M.items():
                q=(W*(J==j)).sum(1); rest-=q; Q+=q[:,None]*((P-o)@T.T+o+mv); R+=q[:,None]*(N@T.T)
            Q+=rest[:,None]*P; R+=rest[:,None]*N; parts[n][k]=(x[0],Q,R/np.linalg.norm(R,axis=1,keepdims=True))+tuple(x[3:])
OWN=float(sys.argv[7]) if len(sys.argv)>7 else 0.; GOLD=.6180339887; TURN=.09     # (the tail's root stands up to this share of the length off the line of the snout: a gentle turn)
def swim(k,L,nose,s):     # the k-th fish's own moment: a point of the fish at rest (L long, its nose at x = nose, s = +1 looking along +x) is moved sideways with the body's wave, sections staying square to it; quiet from the nose to the gills, a twentieth of the length at the tail, on top of the picture's
    ph=2*np.pi*((k*GOLD+.25)%1); a=OWN*(.75+.5*((k*GOLD*GOLD+.4)%1)); b=OWN*TURN*(2*((k*.7548777+.1)%1)-1)     # (b: how far it is turning, left or right: seven fish bent alike read as one fish set down seven times, Gary, 26 Dec: 'the copy and paste look')
    def g(q):
        q=np.asarray(q,float); r=s*(nose-q[:,0])/L; t=np.clip(r,0,1.1); h=a*(.008+.05*t**2); w=2*np.pi*t/1.05-ph; d=-s*(a*.1*t*np.sin(w)+h*np.cos(w)*2*np.pi/1.05+2*b*t); c=1/np.sqrt(1+d*d)     # (h, w: the wave's height and its way along the body; d its slope)
        o=np.array(q); o[:,0]=q[:,0]-q[:,2]*d*c; o[:,2]=L*(h*np.sin(w)+b*t*t)-s*d*L*np.maximum(r-t,0)+q[:,2]*c; return o     # (behind the tail's root the fin runs on the way the root points: held level there it stood hooked)
    return g
sc=json.load(open(PK+'scene.json')); groups={}
for p in sc['pieces']:
    if p['group'] in GROUPS: groups.setdefault((p['group'],json.dumps(p['places'])),[]).append(p)
swap={}; skip=[]; split={}; kth=0
old=parts(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../assets/creatures/abudefduf_vaigiensis/fish.glb') if MID else PK+KIND+'_near_with_textures.glb'); snap=full(sys.argv[2]); print(attrs)
if len(sys.argv)>6 and any(float(x) for x in sys.argv[6].split(',')): act(sys.argv[2],snap,*([float(x) for x in sys.argv[6].split(',')]+[0.,0.])[:3])
for (g,_),ps in groups.items():
    src=snap; base={p['piece'].rsplit('.',1)[0]:p for p in ps}; assert len(base)==len(ps),[p['piece'] for p in ps]
    pair={}
    for n,p in base.items():
        key='interior' if n=='teeth' and 'interior' in old else next((k for k in old if k.startswith(n)),None);
        if key is None: print('no old',n); continue
        q=np.concatenate([x[0] for x in list(parts(PK+p['file']).values())[0][0]]); uq=np.concatenate([x[1] for x in list(parts(PK+p['file']).values())[0][0]])
        a=np.concatenate([x[0] for x in old[key][0]]); ua=np.concatenate([x[1] for x in old[key][0]])
        D,I=cKDTree(ua).query(uq); near=cKDTree(np.r_[ua]).query_ball_point(uq,1e-6,return_length=True); ok=(D<1e-6)&(near==1); 
        if ok.sum()<12: ok=D<1e-6
        pair[n]=(a[I[ok]].astype(float),q[ok].astype(float))
    al=[pair[n] for n in pair if n in(BODY,'fin_dorsal1','fin_dorsal2','fin_anal','fin_caudal')]; A=np.concatenate([x[0] for x in al]); B=np.concatenate([x[1] for x in al])
    f,r=bend(A,B,7)
    for _ in range(4): good=np.linalg.norm(r,axis=1)<np.quantile(np.linalg.norm(r,axis=1),.85)+1e-5; f,_r=bend(A[good],B[good],7); r=B-f(A)
    print(ps[0]['piece'],'body fit median %.5f p95 %.5f of length 1'%tuple(np.quantile(np.linalg.norm(r,axis=1),[.5,.95])),end=' ')
    maps={n:f for n in base}
    for n in base:
        if not n.startswith('fin_'): continue
        new=src[n if n in src else n.replace('fin_','finnear_')][0][1]; root=near_body(new)
        maps[n],rr=paired(f,*pair[n],root,new,OPEN if 'pectoral' in n else (0,0)) if 'pectoral' in n or 'pelvic' in n else pinned(f,*pair[n],root)   # each fin by its own points: they are few beside the body's
        if n=='fin_caudal': maps[n],s_=to_scale(maps[n],pair[n][0],new,root); print('tail to scale %.2f'%s_,end=' ')
        print(n[4:],'fit %.4f, root off the body %.4f'%(np.quantile(np.linalg.norm(rr,axis=1),.95),np.linalg.norm(maps[n](root)-f(root),axis=1).max()),end='; ')
    print()
    inner=[x for v in src.values() for x in v if x[0]=='interior']
    count=len(ps[0]['places']) if OWN else 1; x_=src[BODY][0][1][:,0]; ahead=np.concatenate([x[1][:,0] for n_ in src if n_.startswith('eye_') for x in src[n_]]).mean()>(x_.min()+x_.max())/2
    for i_ in range(count):
        mine=OWN and not (g=='hero' and i_==0); b_=swim(kth,np.ptp(x_),*((x_.max(),1) if ahead else (x_.min(),-1))) if mine else None; kth+=1      # (the big fish in front keeps the picture's pose)
        M={n:(lambda q,m=m,b=b_: m(b(q))) if mine else m for n,m in maps.items()}
        if mine and 'fin_caudal' in M:     # the tail fin stands past the end of what the pose's map was read from: sent through it at the side it hooked at its tips. It keeps the pose as it is and goes along with its root
            c_=near_body(src['fin_caudal' if 'fin_caudal' in src else 'finnear_caudal'][0][1]).mean(0,keepdims=True); M['fin_caudal']=lambda q,m=maps['fin_caudal'],b=b_,J=slope(f,c_)[0]: m(q)+(b(q)-q)@J.T
        for n,p in base.items():
            if n.startswith('eye_cornea') and not MID: skip.append(p['piece']); continue
            pr=[x for x in inner] if n=='teeth' else [x for x in src[BODY] if x[0]==BODY] if n in('body','body_near') else src[n if n in src else n.replace('fin_','finnear_') if n.startswith('fin_') else n.replace('eye_iris','eye_dome')+'_near']
            out=[(*turn(M[n],x[1],x[2],n.startswith('fin_')),x[3],x[4],x[5]) for x in pr]; 
            if n.startswith('eye_') and not MID:   # the eye's surface carries its own frame (creature_school_mesh._dome_frame): NORMAL = its axis, TANGENT = toward the snout
                new=[]
                for x,o in zip(pr,out):
                    q=x[1]; sg=np.sign(q[:,2].mean()); a=np.array([AX[0],AX[1],abs(AX[2])*sg]); a/=np.linalg.norm(a); up=np.array([0,1.,0])-a*a[1]; up/=np.linalg.norm(up); fw=np.cross(up,a); fw=-fw if fw[0]>0 else fw; w=np.sign(np.cross(a,fw)@up)
                    e=1e-4; c=q.mean(0,keepdims=True); t=(M[n](c+e*fw)-M[n](c-e*fw))[0]; m=turn(M[n],c,a[None])[1][0]; t-=m*(t@m); t/=np.linalg.norm(t); print(n,'axis',m.round(2),'snout',t.round(2),w)
                    new.append((o[0],np.tile(m,(len(q),1)),o[2],o[3],o[4],np.tile(np.r_[t,w],(len(q),1))))
                out=new
            if n.startswith('fin_'):
                was,now=[max(off_faces(x[i],x[i+1],x[-1]) for x in xs) for xs,i in ((pr,1),(out,0))]
                assert now<was+8, '%s is lit from the wrong side: its normals stand %.0f degrees off its faces, %.0f as built'%(p['piece'],now,was)
            tag='_p%d'%i_ if OWN else ''; fn=OUT+p['piece'].replace('.','_')+tag+'.glb'; write(fn,out,n); swap[p['piece']+tag]=fn
            if OWN: split.setdefault(p['piece'],[]).append(dict(p,piece=p['piece']+tag,file=os.path.join(os.path.dirname(p['file']),os.path.basename(fn)),places=[p['places'][i_]],count=1))
if OWN: sc['pieces']=[q for p in sc['pieces'] for q in split.get(p['piece'],[p])]; json.dump(sc,open(OUT+'scene.json','w'))
print(len(swap),'pieces')
