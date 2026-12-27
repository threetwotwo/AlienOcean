"""clear.py: does anything touch while he lands, is lifted, turned, tilted and let go: python3.13 clear.py PLAY.json ATLAS.glb DOCK.glb [every]   (PLAY.json from play.gd)
Prints each pair of parts that goes into one another and when. Meant to touch: the hubs and the flanks, the rails and his belly, the pin and its socket."""
import sys,json,struct,bpy,numpy as np
from mathutils.bvhtree import BVHTree
def glb(p):
    b=open(p,'rb').read(); k=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+k]); B=b[28+k:]; out={}
    def get(i): a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]; t={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']]; return np.frombuffer(B,t,a['count']*n,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,n)
    for n in j['nodes']:
        if 'mesh' not in n: continue
        V=[];F=[];k=0
        for p_ in j['meshes'][n['mesh']]['primitives']: v=get(p_['attributes']['POSITION']); V.append(v); F.append(get(p_['indices']).reshape(-1,3)+k); k+=len(v)
        V=np.vstack(V).astype(float); F=np.vstack(F); u,i=np.unique(np.round(V,5),axis=0,return_inverse=True); out[n['name']]=(u,i.reshape(-1)[F])
    return out
if __name__=='__main__':
    P=json.load(open(sys.argv[1])); A,D=glb(sys.argv[2]),glb(sys.argv[3]); step=int(sys.argv[4]) if len(sys.argv)>4 else 1; hits={}
    for q in P[::step]:
        if q['say'].startswith('away'): continue
        def world(k,M): m=np.array(q['n'][k]); return M@m[:9].reshape(3,3)+m[9:]
        T=[(n,world('d:'+n,v),f) for n,(v,f) in D.items() if 'd:'+n in q['n']]; T=[(n,v,BVHTree.FromPolygons(v.tolist(),f.tolist())) for n,v,f in T]
        for n,(v,f) in A.items():
            if 'a:'+n not in q['n']: continue
            w=world('a:'+n,v); lo,hi=w.min(0),w.max(0); near=[(m,t) for m,x,t in T if (x.max(0)>lo).all() and (x.min(0)<hi).all()]
            if not near: continue
            t=BVHTree.FromPolygons(w.tolist(),f.tolist())
            for m,s in near:
                k=len(t.overlap(s))
                if k: h=hits.setdefault((n,m),[]); h.append((q['t'],k,q['say']))
    for (n,m),h in sorted(hits.items(),key=lambda z:-len(z[1])): print(f"{n:12s} {m:14s} {len(h):4d} frames, {h[0][0]:.2f} to {h[-1][0]:.2f} s, most {max(x[1] for x in h)} triangles, {sorted(set(x[2] for x in h))}")
    print(len(P[::step]),'frames looked at,',len(hits),'pairs')
