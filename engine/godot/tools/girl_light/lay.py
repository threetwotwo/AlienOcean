# lay.py : locks.grow() calls it. No lock of her hair is made through another (29 Dec 2026, Gary: "Does the hair clip with one another still. I see them doing that")
# Before, each lock got a depth of its own and nothing knew of its neighbour: 2.6 m of lines were seen where one lock came out of another. Now they lie one over the other, as combed hair does: what is on top keeps
# its place, so the big shape stays, and what it covers is pressed in under it and comes up again softly beside it. Check: lock_cuts.py
import numpy as np, bpy, locks as L; from mathutils.bvhtree import BVHTree; from scipy.ndimage import gaussian_filter, maximum_filter, distance_transform_edt
a=np.array; ZC=1.46; GAP=.0012      # from here up "out" points away from one middle, below it straight away from her neck; the air left between two locks
NT,NX=33,33; XM=.080      # how far a lock is moved out (in = minus): along it, across it (as far as XM to either side)
HID={4:.38,8:.12}      # this much of its length a lock of this kind comes out from under the others: it starts there as a point
def out(X):
    """the middle each point is seen from, and the way out"""
    o=np.zeros_like(X); o[:,1]=L.Y0; o[:,2]=np.minimum(X[:,2],ZC); d=X-o; return o,d/np.maximum(np.linalg.norm(d,axis=1),1e-6)[:,None]
def spread_(val,t,X): m=val.min(); return m+spread(val-m,t,X)
def lift(F,t,x):
    """how far the point t along, x (m) across a lock is moved out"""
    u=np.clip(t,0,1)*(NT-1); v=np.clip((x+XM)/(2*XM),0,1)*(NX-1); i=np.minimum(u.astype(int),NT-2); j=np.minimum(v.astype(int),NX-2); f=u-i; g=v-j
    return (F[i,j]*(1-f)+F[i+1,j]*f)*(1-g)+(F[i,j+1]*(1-f)+F[i+1,j+1]*f)*g
def moved(X,k,t,x):
    """the points of a lock where it lies: its outside moved by .lift, what is under that drawn together to the share .thin of its thickness; what lies under a pad or the band stays under it. Also gives back .thin there"""
    o,d=out(X); w=lift(k.thin,t,x); l=lift(k.lift,t,x)+np.maximum(lift(k.top,t,x)-np.linalg.norm(X-o,axis=1),0)*(1-w); u=np.nonzero((l>1e-5)&(X[:,1]<.03))[0]
    if len(u):
        h=lambda P: np.hypot(P[:,0],P[:,1]-L.Y0); u=u[h(X[u])<L.reach(X[u])]; ok=np.zeros(len(u))
        for s in np.linspace(.2,1,5): P=X[u]+d[u]*(l[u]*s)[:,None]; ok=np.where(h(P)<L.reach(P)-.0025,s,ok)
        l[u]*=ok
    return X+d*l[:,None],w
def spread(need,t,X):
    """from single points to a soft field over the whole lock"""
    G=np.zeros((NT,NX)); I=np.round(np.clip(t,0,1)*(NT-1)).astype(int); J=np.round(np.clip((X+XM)/(2*XM),0,1)*(NX-1)).astype(int); np.maximum.at(G,(I,J),need); M=np.zeros((NT,NX),bool); M[I,J]=True
    e=distance_transform_edt(~M,return_distances=False,return_indices=True); return gaussian_filter(maximum_filter(G[e[0],e[1]],(3,3)),(2.,1.8),mode='nearest')
CUP=.146,.207,.062,-.008,1.400      # her ear cups: from here to here sideways, how wide, where their middle is (the builder's axes: -y is before her ears; until 1 Jan 2027 it stood 16 mm too far back)
def cupped(P,m=.006): return (abs(P[:,0])>CUP[0]-m)&(abs(P[:,0])<CUP[1]+m)&(np.hypot(P[:,1]-CUP[3],P[:,2]-CUP[4])<CUP[2]+m)
PAD=.012      # m: what runs less deep than this into the inner face of a cup belongs under it
def free_cup(k,g):
    """a lock is lifted only so far that it doesn't run into an ear cup it hung clear of"""
    for _ in range(4):
        v,f,t,x,y,T,tn,ux,no,la=L.body(k,g()); X=k.across; l=lift(k.lift,t,X); d=out(v)[1]; was=v-d*l[:,None]; m=np.where(cupped(was),.0005,.006); q=np.nonzero(cupped(v,m)&(l>.0005)&~cupped(was,m))[0]      # one made close beside the cup keeps what room it has
        p=np.nonzero(cupped(v,-.001)&(abs(v[:,0])<CUP[0]+PAD))[0]; need=np.zeros(len(v)); need[p]=(abs(v[p,0])-CUP[0])/np.maximum(abs(d[p,0]),.3)+.001      # made a little into the pad: it lies under it
        if not len(q) and not len(p): break
        ok=np.zeros(len(q)); go=np.ones(len(q),bool)
        for s in np.linspace(.1,1,10): go&=~cupped(was[q]+d[q]*(l[q]*s)[:,None],m[q]); ok=np.where(go,s,ok)
        need[q]=np.maximum(need[q],l[q]*(1-ok)+.001); k.lift=k.lift-spread(need,t,X)
THICK=.006      # m: and no lock is thicker than this under its outside. Its inside nobody sees, but as deep as it was made it pushed the next lock down into her crown
FACE=.004      # m: on her face it keeps this much more off, or her brows came through between two of its points
THIN=.0025      # m: so thick a lock stays at least, where it lies under others
def hits(b,own,o,d,most=40):
    """which locks a line from the middle outwards meets, each with where it leaves it"""
    h=0.; r={}
    for _ in range(most):
        _,_,f,l=b.ray_cast((o+d*h).tolist(),d.tolist(),.5-h)
        if f is None: break
        h+=l+1e-4; r[own[f]]=h
    return r
SETTLE={3:.42,4:.66,5:.42}      # so far from its root a lock of this kind lies down on what is under it
def settle(LK,order,rg):
    """what lay under the outermost locks has gone down; near the whorl they stood over it as thin wires (29 Dec 2026). From the inside out each lies down on those under it, wholly at its root, softly less until SETTLE"""
    P=[];F=[];n=0; g=np.linspace(0,1,NT)[:,None]
    for i in order:
        k=LK[i]
        if k.kind in (7,8): continue
        if k.kind in SETTLE and P:
            S_=SETTLE[k.kind]; v,*_=L.body(k,rg(i)); t=_[1]; X=k.across; o,d=out(v); r=np.linalg.norm(v-o,axis=1); b=BVHTree.FromPolygons(np.vstack(P).tolist(),np.vstack(F).tolist()); gap=np.full(len(v),np.nan)
            for p in np.nonzero(t<S_+.1)[0]:
                h=b.ray_cast((v[p]+d[p]*.004).tolist(),(-d[p]).tolist(),.06)[3]
                if h is not None: gap[p]=max(0,h-.004-GAP)
            q=np.nonzero(np.isfinite(gap))[0]
            if len(q)>8: k.lift=k.lift-np.maximum(-spread_(-gap[q],t[q],X[q]),0)*L.ss(S_,S_*.5,g)
        v,f,*_=L.body(k,rg(i)); P.append(v); F.append(f+n); n+=len(v)
def lay(LK,order,rounds=3,fine=(22,12)):
    """order = the locks from the inside out. From the outermost inwards each is laid under all that lie over it: its outside goes down under their inside, and where there is little room between them and her head it lies flatter, as covered hair does. So every lock has a room of its own, seen or not:
    the outermost ones keep the big shape. (The first way moved only the pairs that were SEEN to cut each other: 13 m of lines still crossed under the cover, and a swim laid some of them open.)"""
    rg=lambda i: np.random.default_rng(100+i); keep=L.R,L.S; L.R,L.S=fine; at={k:n for n,k in enumerate(order)}; hid=lambda i: HID.get(LK[i].kind,-1); rooms=L.rooms()[:3]; far_=lambda P: np.min([r.read(L.g3(P))[0] for r in rooms],0)
    made=[]; own=[]
    for i,k in enumerate(LK): k.lift=k.top=k.thin=None; v,f,t,*_=L.body(k,rg(i)); made.append((v,f[(t[f]>hid(i)).all(1)]))
    n=np.cumsum([0]+[len(v) for v,_ in made]); all_=BVHTree.FromPolygons(np.vstack([v for v,_ in made]).tolist(),np.vstack([f+n[i] for i,(_,f) in enumerate(made)]).tolist()); own=np.concatenate([np.full(len(f),i) for i,(_,f) in enumerate(made)]); done=[]; m=0
    for i in order[::-1]:
        k=LK[i]
        if k.kind==7: continue
        v,f,t,x,y,T,tn,ux,no,la=L.body(k,rg(i)); X=k.across; o,d=out(v); r=np.linalg.norm(v-o,axis=1); q=np.nonzero(t>=(hid(i) if hid(i)>0 else .12 if k.kind in (3,5) else .03))[0]
        if not len(q): continue
        k.top=top=spread_(r[q],t[q],X[q]); low=-spread_(-r[q],t[q],X[q]); R=lift(top,t,X); H=np.maximum(R-lift(low,t,X),.001); skin=R-far_(o+d*R[:,None])+FACE*L.ss(-.03,-.07,v[:,1])*L.ss(1.55,1.50,v[:,2]); up=BVHTree.FromPolygons(np.vstack([z[0] for z in done]).tolist(),np.vstack([z[1] for z in done]).tolist()) if done else None
        floor=np.full(len(v),-1.); each=np.full(len(v),THIN)
        for p in q: w=hits(all_,own,o[p],d[p]); under=sum(at[z]<at[i] for z in w); each[p]=min(THIN,max(max(w.values(),default=0)-skin[p]-L.LIE,.001)/(len(w)+.5)); floor[p]=skin[p]+L.LIE+under*each[p]
        k.lift=np.zeros((NT,NX)); k.thin=np.ones((NT,NX))
        for rd in range(rounds):
            if rd: v,*_=L.body(k,rg(i)); o,d=out(v); r=np.linalg.norm(v-o,axis=1)
            dn=np.zeros(len(v)); 
            for p in q:
                h=up.ray_cast(o[p].tolist(),d[p].tolist(),.5)[3] if up else None
                if h is not None: dn[p]=max(0,(r[p] if rd else R[p])-(h-GAP))
            now=lift(k.lift,t,X); dn=np.minimum(dn,R+now-floor-each)      # not into her head, and room for what lies under it
            if rd and dn[q].max()<.0004: break
            k.lift=k.lift-spread(np.maximum(dn[q],0),t[q],X[q]); now=lift(k.lift,t,X); k.lift=k.lift+spread(np.maximum(floor+each-R-now,0)[q],t[q],X[q]); now=lift(k.lift,t,X)
            k.thin=1-spread(1-np.clip(np.minimum(R+now-floor,THICK)/H,.08,1)[q],t[q],X[q])
        free_cup(k,lambda: rg(i)); v,f,t,*_=L.body(k,rg(i)); done.append((v,f[(t[f]>hid(i)).all(1)]+m)); m+=len(v)
    settle(LK,order,rg)
    L.R,L.S=keep
CROWN=.0015,.030      # m: her combed crown lies this much under the locks that lie on it, and sinks at most so far
def under_all(LK,V):
    """the combed crown is what lies lowest: rows of points, pressed in under every lock over it. While it kept its place, locks that others had pressed down went under it, and the crown showed bald with torn edges (29 Dec 2026)"""
    keep=L.R,L.S; L.R,L.S=22,12; P=[]; n=0; F=[]
    for i,k in enumerate(LK):
        if k.kind in (7,8): continue
        v,f,*_=L.body(k,np.random.default_rng(100+i)); P.append(v); F.append(f+n); n+=len(v)
    L.R,L.S=keep; b=BVHTree.FromPolygons(np.vstack(P).tolist(),np.vstack(F).tolist()); q=V.reshape(-1,3); o,d=out(q); r=np.linalg.norm(q-o,axis=1); need=np.zeros(len(q))
    for i in range(len(q)):
        h=r[i]-CROWN[1]; l=b.ray_cast((o[i]+d[i]*h).tolist(),d[i].tolist(),CROWN[1]+.004)      # the first skin of a lock from inside
        if l[3] is not None: need[i]=max(0,r[i]-(h+l[3]-CROWN[0]))
    N=need.reshape(V.shape[:2]); N=gaussian_filter(maximum_filter(N,(3,3),mode=('nearest','wrap')),(1.,1.),mode=('nearest','wrap')); return (q-d*N.reshape(-1)[:,None]).reshape(V.shape)
