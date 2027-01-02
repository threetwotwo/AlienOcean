# touch.py [OUT.npz] : what her hair can touch, as four small rooms of numbers (29 Dec 2026): how far each place is from her surface (minus = inside) and which way is out.
# head = head, ears, headphones, band, chin strap, all that is fixed to her head; chest = jacket, straps, collar and pack; neck = her neck and the collar round it; arm = her left shoulder (the right one is its mirror picture). Each stands in the pose she was made in
# and is carried by one joint (head, spine_03, neck_lower, upperarm_round_l). locks.py lays the made locks on it, look/girl_hair.gdshader every point of a lock in every picture (touch), so neither goes through her.
# After a new girl.glb: this, then locks.py. Blender's python, 25 s
import os,sys,numpy as np; HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
from scipy import ndimage as nd
FAR=.032      # m: farther than this it is all the same
ROOM=dict(head=((-.232,1.215,-.236),(.232,1.665,.172),.0058),chest=((-.205,.930,-.176),(.205,1.262,.262),.0068),neck=((-.112,1.135,-.108),(.112,1.300,.112),.0050),arm=((-.232,1.020,-.112),(-.040,1.245,.112),.0068))
def parts():
    from glb import G
    g=G(os.path.join(HERE,'../../assets/girl/light/girl.glb')); names=[g.j['nodes'][i]['name'] for i in g.j['skins'][0]['joints']]; out={k:[] for k in ROOM}
    for lod in ('girl_suit_LOD0','girl_skin_LOD0'):
        m=g.mesh(lod); V=m['POSITION'].astype(float); T=m['idx'].astype(int); J,W=m['JOINTS_0'].astype(int),m['WEIGHTS_0']; own=lambda *k:(W*np.array([[any(names[j].startswith(q) for q in k) for j in r] for r in J])).sum(1)
        h,s,n,u=own('head','jaw','lid','eye'),own('spine','clavicle','pelvis'),own('neck'),own('upperarm_round')*(V[:,0]<0); f=lambda a:T[a[T].mean(1)>.5]
        out['head'].append((V,f(h))); out['chest'].append((V,T[((s+n)[T].mean(1)>.55)&(h[T].max(1)<.4)&(V[T][...,1].min(1)>.88)])); out['neck'].append((V,T[((n+.5*s)[T].mean(1)>.42)&(V[T][...,1].min(1)>1.13)&(np.abs(V[T][...,0]).max(1)<.108)])); out['arm'].append((V,T[(u[T].mean(1)>.35)&(V[T][...,1].min(1)>1.0)]))
    for e in ('girl_eye_l','girl_eye_r'): m=g.mesh(e); out['head'].append((m['POSITION'].astype(float),m['idx'].astype(int)))
    p=G(os.path.join(HERE,'../../assets/girl/pack/pack_0.glb'))
    def local(q):
        if 'matrix' in q: return np.array(q['matrix'],float).reshape(4,4).T
        x,y,z,w=q.get('rotation',(0,0,0,1)); M=np.eye(4); M[:3,:3]=np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])*np.array(q.get('scale',(1,1,1))); M[:3,3]=q.get('translation',(0,0,0)); return M
    up={c:i for i,q in enumerate(p.j['nodes']) for c in q.get('children',())}
    for i,q in enumerate(p.j['nodes']):
        if q.get('name') not in ('body','shell','loop'): continue
        M=local(q); j=i
        while j in up: j=up[j]; M=local(p.j['nodes'][j])@M
        m=p.mesh(q['name']); out['chest'].append((m['POSITION'].astype(float)@M[:3,:3].T+M[:3,3],m['idx'].astype(int)))
    r={}
    for k,x in out.items():
        o=0; VV=[];TT=[]
        for v,t in x: VV.append(v); TT.append(t+o); o+=len(v)
        r[k]=(np.vstack(VV),np.vstack(TT))
    return r
def seg(P,a,b): a,b=np.array(a),np.array(b); t=np.clip(((P-a)@(b-a))/((b-a)@(b-a)),0,1); return np.linalg.norm(P-a-t[...,None]*(b-a),axis=-1)
CORE=dict(head=[],chest=[((0,.93,0),(0,1.10,0),.072),((-.09,1.125,0),(.09,1.125,0),.050),((0,1.10,0),(0,1.262,0),.050)],neck=[((0,1.13,0),(0,1.30,0),.050)],arm=[((-.105,1.120,.0),(-.150,1.105,.0),.040),((-.150,1.105,0),(-.21,1.04,-.015),.030)])      # what lies deep inside her and has no faces of its own
def bake(V,T,k):
    """inside = most ways one can look from there meet the back of a face first (that holds for a jacket open at neck and hem, and for a head without a floor), or the full core (CORE), or a hollow the water cannot reach.
    How deep: to the outer faces only, what lies inside (lining, the parts of an ear cup) does not count"""
    import bpy; from mathutils.bvhtree import BVHTree
    lo,hi,s=ROOM[k]; lo,hi=np.array(lo),np.array(hi); n=np.ceil((hi-lo)/s).astype(int)+1; hi=lo+(n-1)*s; tri=V[T]; T=T[((tri.max(1)>lo-.06)&(tri.min(1)<hi+.06)).all(1)]; tree=BVHTree.FromPolygons(V.tolist(),T.tolist()); full=np.zeros(n,bool); m=np.arange(12)+.5; z=1-2*m/12; f=m*np.pi*(1+5**.5); D=[tuple(q) for q in np.stack([np.sqrt(1-z*z)*np.cos(f),np.sqrt(1-z*z)*np.sin(f),z],1)]
    X=np.stack(np.meshgrid(*[lo[i]+np.arange(n[i])*s for i in range(3)],indexing='ij'),-1); side=lambda p,c,q:(p[0]-c[0])*q[0]+(p[1]-c[1])*q[1]+(p[2]-c[2])*q[2]
    for i in np.ndindex(*n):
        p=X[i]; q=tuple(p); c,nn,_,r=tree.find_nearest(q,FAR+.008)
        if c is not None and r<1.2*s and abs(side(p,c,nn))>.8*r: full[i]=side(p,c,nn)<0; continue      # right at a face its own side tells
        full[i]=sum(1 for v in D for h,hn in (tree.ray_cast(q,v,.8)[:2],) if h is not None and hn[0]*v[0]+hn[1]*v[1]+hn[2]*v[2]>0)>6
    core=np.zeros(n,bool)
    for a,b,r in CORE[k]: core|=seg(X,a,b)<r
    if k=='head': core|=(np.abs(np.abs(X[...,0])-.177)<.029)&(np.hypot(X[...,1]-1.400,X[...,2]+.008)<.050); w=(np.abs(X)-np.array([.098,1.384,0])-np.array([0,0,1])*0)/np.array([.021,.034,.030]); w[...,2]=(X[...,2]+.022)/.030; core|=(w**2).sum(-1)<1      # an ear cup is full; and so is an ear, as hair feels it: its folds are finer than a cell
    full|=core
    if k in ('chest','neck'):
        for j in range(n[1]): full[:,j]=nd.binary_fill_holes(full[:,j])      # no lock slips down between her neck and the collar round it
    lab,_=nd.label(np.pad(~full,1,constant_values=True)); full=(lab!=lab[0,0,0])[1:-1,1:-1,1:-1]
    c=V[T].mean(1); nn=np.cross(V[T[:,1]]-V[T[:,0]],V[T[:,2]]-V[T[:,0]]); nn/=np.linalg.norm(nn,axis=1)[:,None]+1e-12; u=((c+nn*s*1.3-lo)/s); ok=((u>=-1)&(u<=n)).all(1); near=nd.map_coordinates(full.astype(float),u.T,order=1,mode='nearest'); o=BVHTree.FromPolygons(V.tolist(),T[ok&(near<.5)].tolist()); d=np.zeros(n)
    for i in np.ndindex(*n): r=o.find_nearest(tuple(X[i]),FAR)[3]; d[i]=(-1 if full[i] else 1)*(FAR if r is None else r)
    return dict(at=lo,size=hi-lo,d=(np.round(d*2e4)/2e4).astype('f2'))
WIDE=dict(chest=.016,neck=.016)      # m: how wide a look at her tells which way is out. Close up it turns from one cell to the next over the collar's rim: half the points of a lock's end went up, half went back, and the ends at the base of her neck looked torn (1 Jan 2027)
class Touch:
    """locks.py and the clip checks read the rooms with this, as the shader does"""
    def __init__(s,z,k): s.at,s.size,s.d=[z[k+'_'+q].astype(float) for q in ('at','size','d')]; c=s.size/(np.array(s.d.shape)-1); g=np.stack(np.gradient(nd.gaussian_filter(s.d,WIDE[k]/c if k in WIDE else .8),*c),-1); s.g=g/(np.linalg.norm(g,axis=-1,keepdims=True)+1e-9)
    def read(s,P):
        u=(P-s.at)/s.size; ok=((u>=0)&(u<=1)).all(-1); c=(np.clip(u,0,1)*(np.array(s.d.shape)-1)).T; d=nd.map_coordinates(s.d,c,order=1); g=np.stack([nd.map_coordinates(s.g[...,i],c,order=1) for i in range(3)],-1); return np.where(ok,d,FAR),g/(np.linalg.norm(g,axis=-1,keepdims=True)+1e-9)
    def off(s,P,lim,n=3):
        P=P.copy()
        for _ in range(n): d,g=s.read(P); P+=g*np.maximum(lim-d,0)[:,None]
        return P
if __name__=='__main__':
    R=parts(); z={}
    for k,(V,T) in R.items(): b=bake(V,T,k); [z.__setitem__(k+'_'+q,v) for q,v in b.items()]; print(k,b['d'].shape,'inside %.3f'%(b['d']<0).mean(),flush=True)
    np.savez_compressed(sys.argv[1] if len(sys.argv)>1 else os.path.join(HERE,'touch.npz'),**z)
