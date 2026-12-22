"""Puts a maker's newest fish into the poses of a Blender picture's pack (tools/keyframe_stage.gd, SWAP and COATS_DIR).

    python3 keyframe_fish.py PACK_DIR CREATURES_DIR OUT_DIR

The pack holds every fish already bent into its pose. The pose is read back as a smooth map of the fish's own coordinates
(old near level against the bent mesh, matched by UV) and laid on the new near level, so shape, joins and paint are the game's
and only the pose is the picture's. The clownfish of the pack is a repainted sergeant: the real one takes its place and length.
Writes one GLB per piece, fish_map.json for SWAP, and prints the pieces to SKIP.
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
PK,S,OUT=[os.path.join(x,'') for x in sys.argv[1:4]]; os.makedirs(OUT,exist_ok=True)
def write(path,prims,name):
    bl=b'';v=[];a=[];ps=[]
    def put(x,t,ty,mm=False):
        nonlocal bl; v.append({'buffer':0,'byteOffset':len(bl),'byteLength':x.nbytes}); bl+=x.tobytes()+b'\0'*(-x.nbytes%4); e={'bufferView':len(v)-1,'componentType':t,'count':len(x),'type':ty}
        if mm: e['min']=[float(q) for q in x.min(0)]; e['max']=[float(q) for q in x.max(0)]
        a.append(e); return len(a)-1
    for p,n,uv,uv2,i in prims:
        at={'POSITION':put(p.astype('<f4'),5126,'VEC3',True),'NORMAL':put(n.astype('<f4'),5126,'VEC3'),'TEXCOORD_0':put(uv.astype('<f4'),5126,'VEC2')}
        if uv2 is not None: at['COLOR_0']=put(uv2.astype('<f4'),5126,'VEC%d'%uv2.shape[1])
        ps.append({'attributes':at,'indices':put(i.astype('<u4').reshape(-1,1),5125,'SCALAR')})
    j=json.dumps({'asset':{'version':'2.0'},'buffers':[{'byteLength':len(bl)}],'bufferViews':v,'accessors':a,'meshes':[{'primitives':ps}],'nodes':[{'mesh':0,'name':name}],'scenes':[{'nodes':[0]}],'scene':0}).encode(); j+=b' '*(-len(j)%4)
    open(path,'wb').write(struct.pack('<4sIIII',b'glTF',2,28+len(j)+len(bl),len(j),0x4E4F534A)+j+struct.pack('<I4s',len(bl),b'BIN\0')+bl)
def full(f):
    d,b=glb(f);o={}
    for nd in d['nodes']:
        if 'mesh' not in nd: continue
        assert not {'translation','rotation','scale','matrix'}&set(nd), nd
        o[nd['name']]=[(d['materials'][p['material']]['name'],)+tuple(acc(d,b,p['attributes'][k]).astype(float) if k in p['attributes'] else None for k in('POSITION','NORMAL','TEXCOORD_0','NO_COLOR'))+(acc(d,b,p['indices']).ravel(),) for p in d['meshes'][nd['mesh']]['primitives']]
        for p in d['meshes'][nd['mesh']]['primitives']: attrs.add(tuple(p['attributes']))
    return o
attrs=set()
def feats(x,k,x0,sx):
    t=(x[:,0]-x0)/sx; T=np.stack([t**i for i in range(k+1)],1); return np.concatenate([T,T*x[:,1:2],T*x[:,2:3]],1)
def bend(old,new,k):     # the pose as a smooth map of the fish's own coordinates: f(x) + y g(x) + z h(x)
    x0=old[:,0].mean(); sx=np.ptp(old[:,0])/2+1e-9; F=feats(old/1,k,x0,sx); s=np.r_[np.ones(k+1),np.full(2*k+2,30.)]; W=np.linalg.lstsq(np.r_[F*s,1e-4*np.eye(F.shape[1])*len(F)**.5],np.r_[new,np.zeros((F.shape[1],3))],rcond=None)[0]*s[:,None]
    return (lambda q: feats(q,k,x0,sx)@W), new-F@W
def turn(f,p,n):
    e=1e-4; J=np.stack([(f(p+e*np.eye(3)[c])-f(p-e*np.eye(3)[c]))/(2*e) for c in range(3)],2)
    if np.ptp(p[:,2])<1e-6: J[:,:,2]=np.cross(J[:,:,0],J[:,:,1])   # a flat fin says nothing about its own thickness
    m=np.linalg.solve(np.transpose(J,(0,2,1)),n[...,None])[...,0]; return f(p),m/np.linalg.norm(m,axis=1,keepdims=True)
sc=json.load(open(PK+'scene.json')); groups={}
for p in sc['pieces']:
    if p['group'] in('hero','snaps','clown'): groups.setdefault((p['group'],json.dumps(p['places'])),[]).append(p)
swap={}; skip=[]
old=parts(PK+'snapper_near_with_textures.glb'); snap=full(S+'lutjanus_kasmira_nemo/r1_dec22/fish_near.glb'); clown=full(S+'amphiprion_ocellaris_nemo/r1_dec22/fish_near.glb'); print(attrs)
for (g,_),ps in groups.items():
    src=snap if g!='clown' else clown; base={p['piece'].rsplit('.',1)[0]:p for p in ps}; assert len(base)==len(ps),[p['piece'] for p in ps]
    if g!='clown':
        pair={}
        for n,p in base.items():
            key='interior' if n=='teeth' and 'interior' in old else next((k for k in old if k.startswith(n)),None);
            if key is None: print('no old',n); continue
            q=np.concatenate([x[0] for x in list(parts(PK+p['file']).values())[0][0]]); uq=np.concatenate([x[1] for x in list(parts(PK+p['file']).values())[0][0]])
            a=np.concatenate([x[0] for x in old[key][0]]); ua=np.concatenate([x[1] for x in old[key][0]])
            D,I=cKDTree(ua).query(uq); near=cKDTree(np.r_[ua]).query_ball_point(uq,1e-6,return_length=True); ok=(D<1e-6)&(near==1); 
            if ok.sum()<12: ok=D<1e-6
            pair[n]=(a[I[ok]].astype(float),q[ok].astype(float))
        al=[pair[n] for n in pair if n in('body_near','fin_dorsal1','fin_dorsal2','fin_anal','fin_caudal')]; A=np.concatenate([x[0] for x in al]); B=np.concatenate([x[1] for x in al])
        f,r=bend(A,B,7)
        for _ in range(4): good=np.linalg.norm(r,axis=1)<np.quantile(np.linalg.norm(r,axis=1),.85)+1e-5; f,_r=bend(A[good],B[good],7); r=B-f(A)
        print(ps[0]['piece'],'body fit median %.5f p95 %.5f of length 1'%tuple(np.quantile(np.linalg.norm(r,axis=1),[.5,.95])),end=' ')
        maps={n:f for n in base}
        for n in base:
            if n.startswith('fin_'): maps[n],rr=bend(*pair[n],2 if 'pectoral' in n or 'pelvic' in n else 4)   # each fin by its own points: they are few beside the body's; print(n[4:],'%.4f'%np.quantile(np.linalg.norm(rr,axis=1),.95),end=' ')
        print()
    else:
        L=np.concatenate([list(parts(PK+p['file']).values())[0][0][0][0] for p in ps]); lo,hi=L.min(0),L.max(0); every=np.concatenate([x[1] for v in src.values() for x in v]); s=np.ptp(L[:,0])/np.ptp(every[:,0]); mid=(every.min(0)+every.max(0))/2; print(ps[0]['piece'],'box',lo.round(2),hi.round(2),'scale',round(s,3))
        fc=lambda q,s=s,mid=mid,c=(lo+hi)/2:(q-mid)*[-s,s,-s]+c
        maps={n:fc for n in base}
    inner=[x for v in src.values() for x in v if x[0]=='interior']
    for n,p in base.items():
        if n.startswith('eye_cornea'): skip.append(p['piece']); continue
        pr=[x for x in inner] if n=='teeth' else [x for x in src['body_near'] if x[0]=='body_near'] if n in('body','body_near') else src[n]
        out=[(*turn(maps[n],x[1],x[2]),x[3],x[4],x[5]) for x in pr]; fn=OUT+p['piece'].replace('.','_')+'.glb'; write(fn,out,n); swap[p['piece']]=fn
    if 'teeth' not in base:   # the clownfish's mouth is a piece of its own: rides with an eye's cornea slot
        c=[p for n,p in base.items() if n.startswith('eye_cornea')][0]; out=[(*turn(maps['body'],x[1],x[2]),x[3],x[4],x[5]) for x in inner]; fn=OUT+c['piece'].replace('.','_')+'.glb'; write(fn,out,'teeth'); swap[c['piece']]=fn; skip.remove(c['piece'])
json.dump(swap,open(OUT+'fish_map.json','w'),indent=0); print(len(swap),'SKIP='+','.join(skip))
