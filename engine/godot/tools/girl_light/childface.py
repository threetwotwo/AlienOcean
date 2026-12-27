"""Her face since 26 Dec 2026 (Gary: "Yes, build her with it"): a child's head sculpted by Ida Faber ("Day 29 - Nerd", CC BY 4.0, name the artist), with the moving
topology of MakeHuman's child (CC0) laid over it, then made hers. child_head.npz = control points, how each expression moves them, brows, tongue, lid lines
(made with wrap2.py, export.py, detail.py in plans/girl_body/hair_dec25/src/sculpt_face_dec26.tar of the project files, from assets_src/ida_faber_child_head.tar and assets_src/makehuman_cc0.tar).
load().make(units) -> the head's pieces in the form of the film model (name, points, faces, colour, sheen, kind), the same points whatever she does.
Used by newface.py (puts her on the finished girl) and low.py (face shapes). Frame: metres, x to her left, y back, z up, head in the rest pose.
The face stays as the artist made it (Gary: "Be careful of adjusting the human made work too much"): own() lifts the corners of the mouth a little, paint() tints. Change one thing, then look from all sides, calm and laughing."""
import os,numpy as np
from scipy.spatial import cKDTree
HERE=os.path.dirname(os.path.abspath(__file__)); Z=np.load(HERE+'/child_head.npz')
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
BALL=[(c,r) for c,r in zip(Z['ball_c'],Z['ball_r'])]      # her right eye, her left
TINT=np.array([1.06,.72,.51])
IRIS,PUPIL=.613,.57      # share of the ball's radius; share of the iris
SKIN=np.array([.622,.277,.153])      # the same skin as her hands
# units of the real child for each shape of the game (girl_model.gd sets them)
SHAPES=dict(eye_close_l={'eye-left-closure':1.},eye_close_r={'eye-right-closure':1.},eye_half_l={'eye-left-closure':.5},eye_half_r={'eye-right-closure':.5},eye_up_l={'eye-left-opened-up':.8},eye_up_r={'eye-right-opened-up':.8},mouth_open={'laugh-open':.50,'lips-thin':.75},brow_raise={'eyebrows-left-up':.8,'eyebrows-right-up':.8,'eyebrows-left-inner-up':.5,'eyebrows-right-inner-up':.5},
 brow_knit={'eyebrows-left-down':.9,'eyebrows-right-down':.9},smile={'mouth-corner-puller':.70,'mouth-elevation':.12,'lips-thin':.35,'eye-left-slit':.12,'eye-right-slit':.12},squint={'eye-left-slit':.85,'eye-right-slit':.85})
def warm(C): k=C[:,0]/C[:,1]; f=np.clip(k/1.78,.6,1)**.75; r=ss(2.05,2.6,k); return C*np.c_[1-.03*r,f*(1-.02*r),f**1.6*(1+.38*r)]      # the artist's pale grey round the mouth turned greenish under her tint
def own(v):      # the sculpted face stays as the artist made it; only the corners of the mouth lift by a millimetre and a half, so that calm is friendly
    v=np.asarray(v,float).copy()
    for x in (-1,1):
        for c,q,d in (((.0335*x,-.1715,1.3350),(.0075,.03,.0065),(.0009*x,.0003,.0020)),((.040*x,-.165,1.345),(.012,.03,.012),(.0006*x,-.0004,.0010)),((.056*x,-.150,1.392),(.022,.05,.016),(.0004*x,-.0012,.0012))): v+=TINY*np.exp(-(((v-np.array(c))/np.array(q))**2).sum(1))[:,None]*np.array(d)
    return v
TINY=.75
def neck(v): r=np.hypot(v[:,0],v[:,1]-.002); k=1-ss(1.244,1.268,v[:,2]); f=1-k*(1-np.minimum(1,.0598/np.maximum(r,1e-6))); return np.c_[v[:,0]*f,(v[:,1]-.002)*f+.002,v[:,2]]      # it stands inside the collar
def finer(F,n):      # Catmull-Clark as one matrix per level: (faces, matrix from the points before)
    from scipy.sparse import coo_matrix
    F=[tuple(int(i) for i in f if i>=0) for f in F]; E={}; fl=[]; ed=[]
    for k,f in enumerate(F):
        for a,b in zip(f,f[1:]+f[:1]): E.setdefault((min(a,b),max(a,b)),[]).append(k)
    ei={e:i for i,e in enumerate(E)}; nf,ne=len(F),len(ei); R,C,W=[],[],[]; add=lambda r,c,w:(R.append(r),C.append(c),W.append(w)); fv=[[] for _ in range(n)]; ev=[[] for _ in range(n)]
    for k,f in enumerate(F):
        for i in f: add(n+ne+k,i,1/len(f)); fv[i].append(k)
    for (a,b),ks in E.items():
        i=n+ei[(a,b)]; ev[a].append((b,len(ks))); ev[b].append((a,len(ks)))
        if len(ks)==2:
            add(i,a,.25); add(i,b,.25)
            for k in ks: [add(i,j,.25/len(F[k])) for j in F[k]]
        else: add(i,a,.5); add(i,b,.5)
    for i in range(n):
        m=len(ev[i]); rim=[b for b,k in ev[i] if k==1]
        if not m: add(i,i,1.); continue
        if rim: add(i,i,.75 if len(rim)==2 else 1.); [add(i,b,.125) for b in rim if len(rim)==2]; continue
        add(i,i,(m-3)/m+1/m); [add(i,b,1/m/m) for b,_ in ev[i]]      # 2 * mean of edge middles / m ...
        for k in fv[i]: [add(i,j,1/m/m/len(F[k])) for j in F[k]]
    G=[]
    for k,f in enumerate(F):
        for a,b,c in zip(f[-1:]+f[:-1],f,f[1:]+f[:1]): G.append((b,n+ei[(min(b,c),max(b,c))],n+ne+k,n+ei[(min(a,b),max(a,b))]))
    return np.array(G),coo_matrix((W,(R,C)),(n+ne+nf,n)).tocsr()
def cage(F0,n,ed,X,want,must,weight,lev=3):
    """her light head: the child's own face loops round eyes and mouth instead of a simplifier's triangles, so lids and lips still meet when they close.
    F0 = faces of the control points, ed = {edge: its middle point}, X = finished points of every shape (points of coarser levels keep their numbers). Quads that lie worst are cut in four until `want` triangles are used.
    -> triangles (numbers of fine points), the quad each lies in, its corners' places in that quad (0..1), and G = the fine points of every quad as a grid"""
    nq=len(F0); ne=len(ed); fc=n+ne+np.arange(nq); e=np.array([[ed[(min(a,b),max(a,b))] for a,b in zip(f,np.roll(f,-1))] for f in F0.tolist()]); err=np.zeros(nq)
    for x in X:
        c=x[F0]; m=np.linalg.norm(x[e]-(c+np.roll(c,-1,1))/2,axis=2).max(1); d=np.linalg.norm(x[fc]-c.mean(1),axis=1); err=np.maximum(err,np.maximum(m,d))
    r=np.where(must,1e3,err*weight); cut=np.zeros(nq,bool); cut[np.argsort(-r)[:max(int(must.sum()),(want-2*nq)//7)]]=True; half=np.zeros(n+ne,bool); half[e[cut].ravel()]=True      # 7 = eight small triangles for two, and about one more at the seam
    P=np.array([[0,0],[1,0],[1,1],[0,1]],float); M=(P+np.roll(P,-1,0))/2; O=np.array([.5,.5]); T,Q,U=[],[],[]; x=X[0]
    def tri(k,ids,uv): T.append(ids); Q.append(k); U.append(uv)
    def quad(k,i,uv):
        a=np.linalg.norm(x[i[0]]-x[i[2]]); b=np.linalg.norm(x[i[1]]-x[i[3]]); o=((0,1,2),(0,2,3)) if a<=b else ((0,1,3),(1,2,3)); [tri(k,[i[j] for j in t],[uv[j] for j in t]) for t in o]
    for k,f in enumerate(F0):
        if cut[k]:
            for j in range(4): quad(k,[f[j],e[k][j],fc[k],e[k][j-1]],[P[j],M[j],O,M[j-1]])
            continue
        ring,uv=[],[]
        for j in range(4):
            ring.append(f[j]); uv.append(P[j])
            if half[e[k][j]]: ring.append(e[k][j]); uv.append(M[j])
        if len(ring)==4: quad(k,ring,uv)
        else: [tri(k,[ring[j],ring[(j+1)%len(ring)],fc[k]],[uv[j],uv[(j+1)%len(ring)],O]) for j in range(len(ring))]
    return np.array(T,np.int64),np.array(Q),np.array(U)
def grids(Fl,nq,lev=3):      # the fine points of every quad as a grid of (2^lev + 1) squared; Fl = all fine faces in the order finer() makes them
    uv=np.tile(np.array([[0,0],[1,0],[1,1],[0,1]],float),(nq,1,1))
    for _ in range(lev): m=(uv+np.roll(uv,-1,1))/2; o=uv.mean(1); uv=np.stack([np.stack([uv[:,j],m[:,j],o,m[:,j-1]],1) for j in range(4)],1).reshape(-1,4,2)
    k=2**lev; g=np.rint(uv*k).astype(int); G=np.zeros((nq,k+1,k+1),np.int64); q=np.repeat(np.arange(nq),k*k)[:,None]; G[q,g[...,1],g[...,0]]=Fl; return G
def teeth(low,gap=.0023,n=181,m=9):      # one clean row: a single curved band with shallow lines between the teeth, and her small gap in the middle
    w=np.array([.0062,.0062,.0066,.0070,.0076,.0080] if low else [.0096,.0078,.0078,.0076,.0080,.0084]); e=np.r_[0,np.cumsum(w)]; A,B=(.0300,.0345) if low else (.0325,.0365); y0=-.1752 if low else -.1790; top,tip=(1.3175,1.3288) if low else (1.3460,1.3310)
    s_=np.linspace(-1,1,n)*e[-1]; q=np.abs(s_); k=np.clip(np.searchsorted(e,q,side='right')-1,0,len(w)-1); t=(q-e[k])/w[k]; line=np.minimum(np.abs(t),np.abs(1-t))*w[k]; g=np.exp(-(line/.00042)**2)*np.where(q<w[0]*.5,0,1); mid=np.exp(-(q/(gap*.55))**4)*(0 if low else 1); tn=np.exp(-((line)/.0011)**2)*np.where((q<w[0]*.5)&(~low if isinstance(low,np.ndarray) else True),1,1)
    a=s_/A*.93; x=A*np.sin(a); y=y0+B*(1-np.cos(a)); nx,ny=np.sin(a)*B,-np.cos(a)*A; l=np.hypot(nx,ny); nx,ny=nx/l,ny/l; rise=.10*q**2/e[-1]      # the row climbs a little to the back
    edge=tip+(rise if not low else -.4*rise)+(1 if not low else -1)*.0007*tn; v=np.linspace(0,1,m); V=[]
    for j in v:      # from the gum down the front, round the edge, up the back
        f=min(j/.72,1.); bk=max((j-.72)/.28,0.); z=top+(edge-top)*f if bk==0 else edge+(top-edge)*bk*.6; d=.0010*np.sin(np.pi*min(f,1)*.55)-.0006*f**3-.00034*g-.0030*mid-.0042*bk**.6*(bk>0)-.0011*(f>=1)*(bk==0)*.5; V.append(np.c_[x+nx*d,y+ny*d,np.broadcast_to(z,x.shape)])
    V=np.stack(V,1).reshape(-1,3); F=[(i*m+j,(i+1)*m+j,(i+1)*m+j+1,i*m+j+1) for i in range(n-1) for j in range(m-1)]; return V,F
class Child:
    SHAPES=SHAPES; scale=1.0
    def __init__(s,lev=3):
        s.V=Z['V'].astype(float); s.rims={}; s.U={str(n):d.astype(float) for n,d in zip(Z['units'],Z['D'])}; s.i={str(n):k for k,n in enumerate(Z['units'])}; s.M=[]; F=Z['F']; n=len(s.V)
        s.U['laugh-open']=s.even(s.U['laugh-open'],1-ss(1.312,1.330,s.V[:,2]))
        for _ in range(lev): F,m=finer(F,n); s.M.append(m); n=m.shape[0]
        s.all=F; s.F=F; s.R=s.points({}); s.fine=s.up(s.R); q=s.fine[s.F].mean(1); s.F=s.F[q[:,2]>1.185]; s.tree=cKDTree(s.R); s.lids=[(own(s.curve(u)),own(s.curve(l))) for u,l in ((Z['upr'],Z['lor']),(Z['upl'],Z['lol']))]; s.h=s.height(); s.C=s.paint(s.fine); s.brows=[s.brow(Z['brow_'+k].astype(float),Z['brow_'+k+'F']) for k in 'rl']; s.tooth=(teeth(False),teeth(True))
    def light(s,want,shapes):
        """the light head for low.py; shapes = names of SHAPES that must fit too"""
        F0=Z['F'].astype(np.int64); n=len(s.V); ed={}
        for f in F0.tolist():
            for a,b in zip(f,f[1:]+f[:1]): ed.setdefault((min(a,b),max(a,b)),n+len(ed))
        c=s.R[F0].mean(1); X=[s.skin(s.R)]+[s.skin(s.points(SHAPES[k]),s.calm(SHAPES[k])) for k in shapes]; ball=np.min([np.linalg.norm((c-o)/(r+.004),axis=1) for o,r in zip(Z['ball_c'],Z['ball_r'])],0); rim=(ball<1.02)&(c[:,1]<-.14)
        lips=(Z['lip'][F0].max(1)>.05)|(np.abs(c-np.array([0,-.178,1.335]))<np.array([.040,.012,.014])).all(1); must=(rim|lips)&(c[:,1]<-.12); ins=Z['mouth'][F0].all(1)
        w=np.where(c[:,1]<-.06,1.,.35)*np.where(np.abs(c[:,0])>.105,.3,1.)*np.where(ins,.15,1.)*np.where(c[:,2]<1.29,.5,1.); T,Q,U=cage(F0,n,ed,X,want,must&~ins,w); ok=c[Q][:,2]>1.185; print('light head: %d quads, %d must be cut, %d triangles'%(len(F0),(must&~ins).sum(),ok.sum())); return T[ok],dict(quad=Q[ok],uv=U[ok],grid=grids(s.all,len(F0)))
    def even(s,d,w,n=30):      # a unit without its folds where w is 1: the child's own laugh laid a crease under each side of the jaw (seen from below, 26 Dec)
        e=s.edges(); w=w*(1-np.clip(np.maximum(Z['mouth'],Z['lip'])*4,0,1))
        for _ in range(n): d=d+.6*w[:,None]*(np.stack([np.bincount(e[:,0],d[e[:,1],k],len(d))+np.bincount(e[:,1],d[e[:,0],k],len(d)) for k in range(3)],1)/s.deg[:,None]-d)
        return d
    def edges(s):
        if not hasattr(s,'e_'): F0=Z['F'].astype(int); s.e_=np.unique(np.sort(np.vstack([F0[:,[j,(j+1)%4]] for j in range(4)]),1),axis=0); s.deg=np.maximum(np.bincount(s.e_.ravel(),minlength=len(s.V)),1.)
        return s.e_
    def soft(s,c):      # a colour per fine point without its fine marks (freckles)
        G=grids(s.all,len(Z['F'])); q=c[G].mean((1,2)); n=len(s.V); o=np.zeros((n,3)); w=np.zeros(n)
        for j in range(4): np.add.at(o,Z['F'][:,j],q); np.add.at(w,Z['F'][:,j],1)
        return s.up(o/np.maximum(w,1)[:,None])
    def height(s):      # the sculpture's surface over the smooth head; none in the mouth, and soft in the crease under the nose, where one point stood out as a splinter
        if 'h' not in Z.files: return None
        h=Z['h'].astype(float)*(1-np.clip(s.up(Z['mouth'].astype(float)[:,None])[:,0]*2-.6,0,1)); w=1-ss(.0045,.009,np.linalg.norm(s.fine-np.array([0,-.1925,1.3580]),axis=1)); i=np.flatnonzero(w>0); g=np.exp(-(np.linalg.norm(s.fine[i][:,None]-s.fine[i][None],axis=2)/.003)**2) if len(i)<6000 else None; o=h.copy(); o[i]+=w[i]*((g@np.clip(h[i],-.00015,.00015))/g.sum(1)-h[i]); return o*(1-(1-ss(1.300,1.314,s.fine[:,2]))*ss(-.13,-.15,s.fine[:,1])*(1-ss(1.262,1.250,s.fine[:,2])))      # none in the crease under her chin: a notch half a millimetre deep drew a ragged line there from below
    def calm(s,u):      # the fold of the open lid is not on the closed one
        w=[min(1,u.get(k+'closure',0)+.4*u.get(k+'slit',0)+.7*u.get(k+'opened-up',0)) for k in ('eye-right-','eye-left-')]
        return None if max(w)<.05 else 1-.85*np.clip(s.up((w[0]*Z['lidr']+w[1]*Z['lidl'])[:,None].astype(float))[:,0],0,1)
    def up(s,v):
        for m in s.M: v=m@v
        return v
    def skin(s,v,flat=None):      # the artist's own surface on the moved points
        f=s.up(v)
        if s.h is None: return f
        T=np.vstack([s.F[:,[0,1,2]],s.F[:,[0,2,3]]]); q=np.cross(f[T[:,1]]-f[T[:,0]],f[T[:,2]]-f[T[:,0]]); N=np.zeros_like(f); [np.add.at(N,T[:,k],q) for k in range(3)]; N/=np.maximum(np.linalg.norm(N,axis=1),1e-12)[:,None]; return f+N*(s.h if flat is None else s.h*flat)[:,None]
    def points(s,u,lift=.0007):      # control points with these units; lids slide over the ball, not through it
        v=s.V+sum((w*s.U[k] for k,w in u.items()),np.zeros_like(s.V)); o=v.copy()
        for (c,r),m in zip(zip(Z['ball_c'],Z['ball_r']),(Z['lidr'],Z['lidl'])):
            q=(v-c)/(r+lift); k=1-q[:,0]**2-q[:,2]**2; yb=c[1]-(r[1]+lift)*np.sqrt(np.clip(k,0,1)); i=m&(k>0)&(v[:,1]>yb)&(v[:,1]<c[1]+.01); o[i,1]=yb[i]
        for b,k in enumerate(('eye-right-','eye-left-')):      # a closed lid lies evenly on the ball: the child's own closing pushed single points far out, and her lids looked swollen
            c=min(1,u.get(k+'closure',0)+.5*u.get(k+'slit',0)); m=Z['lidr' if b==0 else 'lidl']
            if c<.05: continue
            C0,r=Z['ball_c'][b],Z['ball_r'][b]; i=np.flatnonzero(m); q=(o[i]-C0)/r; rn=np.linalg.norm(q,axis=1); go=ss(.002,.010,np.linalg.norm(o[i]-s.V[i],axis=1)/c); far=np.maximum(rn-1.075,0); rt=np.where(rn>1.075,1.075+.05*np.tanh(far/.12),rn); o[i]=C0+q*((rn+(rt-rn)*go*c)/rn)[:,None]*r
            e=s.edges(); on=np.zeros(len(o)); on[i]=go*c; R=np.linalg.norm((o-C0)/r,axis=1); f=R.copy()      # only how far it stands off the ball is smoothed; the way down stays, or the lids would not meet
            for _ in range(8): a=np.bincount(e[:,0],f[e[:,1]],len(o))+np.bincount(e[:,1],f[e[:,0]],len(o)); f=f+.6*on*(np.minimum(a/s.deg,1.13)-f)
            f=np.where(on>.3,np.maximum(f,1.022),f); o=C0+(o-C0)*(f/np.maximum(R,1e-6))[:,None]
            o[s.rim(b),2]-=.0009*c
        for b,k in enumerate(('eye-right-','eye-left-')):      # a lid that follows her eyes upwards slides over the ball at the distance it had: the child's own lift pulled its edge up to 9 mm off it
            c=u.get(k+'opened-up',0)
            if c<.05: continue
            C0,r=Z['ball_c'][b],Z['ball_r'][b]; i=np.flatnonzero(Z['lidr' if b==0 else 'lidl']); q=(o[i]-C0)/r; rn=np.linalg.norm(q,axis=1); r0=np.linalg.norm((s.V[i]-C0)/r,axis=1); go=ss(.001,.006,np.linalg.norm(o[i]-s.V[i],axis=1)/c); ri=s.rim(b); a=lambda p:np.degrees(np.arctan2(p[:,2]-C0[2],C0[1]-p[:,1])); x=np.abs(s.V[ri,0]); d=a(o[i])-np.interp(np.abs(s.V[i,0]),x,a(o[ri])); cap=np.where(d>-1,1.03+.007*np.clip(d-4,0,40),9.); o[i]=C0+q*((rn+(np.minimum(rn,np.minimum(cap,np.maximum(r0,1.022)+.02))-rn)*go)/rn)[:,None]*r      # and flat for the first degrees above its edge, where her lashes lie
        return neck(own(o))
    def curve(s,c,n=60):      # a lid's edge, inner to outer, on the ball
        x=np.linspace(c[0,0],c[-1,0],n); k=np.argsort(c[:,0]); z=np.interp(x,c[k,0],c[k,1]); b=0 if x[-1]<0 else 1; o,r=Z['ball_c'][b],Z['ball_r'][b]; q=1-((x-o[0])/r[0])**2-((z-o[2])/r[2])**2; return np.c_[x,o[1]-(r[1]+.0016)*np.sqrt(np.clip(q,.02,1)),z]
    def ride(s,p,v,k=6): d,i=s.tree.query(p,k=k); w=1/(d+1e-4)**2; return p+((v-s.R)[i]*w[...,None]).sum(1)/w.sum(1)[:,None]
    def paint(s,R):      # the artist's paint, tinted to the skin she has in the game; TINT = her skin over the sculpture's
        C=np.tile(SKIN,(len(R),1)) if 'C' not in Z.files else warm((Z['C']/255.)**2.2*TINT); ins=np.clip(s.up(Z['mouth'].astype(float)[:,None])*2.0-.12,0,1); deep=s.up(ss(.010,.028,s.R[:,1:2]+.1885-(s.R[:,:1]/.035)**2*.0175)*Z['mouth'][:,None]); C=C*(1-ins)+ins*(np.array([.17,.055,.045])*(1-deep)+deep*np.array([.022,.004,.005])); return C      # deep in the mouth no light comes back; and the lips' rolled edge is dark already: lit from above it drew an orange line along her mouth
    def brow(s,b,F): return own(b),[tuple(int(i) for i in f) for f in F]      # the artist's own brows
    def lash(s,v,b):      # the artist's own lash line, a third of a millimetre before the lid; towards the nose it runs out thin (it ended there in a black bar)
        k='rl'[b]; p=own(Z['lash_'+k].astype(float))+[0,-.0004,0]; u=s.lids[b][0]; x=np.abs(p[:,0]); near=u[np.argmin(np.abs(np.abs(u[:,0])[None]-x[:,None]),1)]; w=(1-ss(.0005,.010,x-x.min()))[:,None]; p=p+(near+[0,-.0006,0]-p)*w*.8; return s.roll(p,v,b),[tuple(int(i) for i in f) for f in Z['lash_'+k+'F']]
    def rim(s,b):
        if b not in s.rims: s.rims[b]=None; s.rims[b]=s.rim_(b)
        return s.rims[b] if s.rims[b] is not None else np.zeros(0,int)
    def rim_(s,b):      # control points of the upper lid's edge, from the nose outwards
        c=Z['upr' if b==0 else 'upl']; o,r=Z['ball_c'][b],Z['ball_r'][b]; d=cKDTree(c).query(s.V[:,[0,2]])[0]; i=np.flatnonzero((d<.0016)&(np.linalg.norm((s.V-o)/r,axis=1)<1.075)&(s.V[:,1]<o[1])); w=s.points({'eye-%s-closure'%('right' if b==0 else 'left'):1.}); m=s.R[i,2]-w[i,2]; x=np.abs(s.V[i,0]); keep=[j for j in range(len(i)) if m[j]>=m[np.abs(x-x[j])<.0034].max()-.0015]; i=i[keep]; return i[np.argsort(np.abs(s.V[i,0]))]      # of the few rows at the edge the one that travels farthest
    def before(s,lash,S,b,gap=.0009,wide=0.):      # no lash inside the lid: where skin lies behind one, the lash stands a millimetre before it, seen from the ball's middle
        L,F=lash; o,r=Z['ball_c'][b],Z['ball_r'][b]; q=(S-o)/r; n=np.linalg.norm(q,axis=1); k=(q[:,1]<0)&(np.abs(q[:,0])<1.2)&(n<1.5); u,n=q[k]/n[k][:,None],n[k]; p=(L-o)/r; m=np.linalg.norm(p,axis=1); d,i=cKDTree(u).query(p/m[:,None],k=6); need=np.where(d<.035,n[i],0).max(1)+gap/r[1]; f=np.maximum(m,need)/m
        if wide>0:      # with the lid up the skin over the line is gathered and pushed single points of it forward, a ragged edge: they stand before the skin's smooth course, a little farther off
            d,i=cKDTree(u).query(p/m[:,None],k=150); w=np.exp(-(d/float(os.environ.get('LASHW','.05')))**2)*(d<.12)+1e-12; g=np.maximum(m,np.where(d[:,0]<.035,(w*n[i]).sum(1)/w.sum(1),0)+float(os.environ.get('LASHG','.0013'))/r[1])/m; e=np.maximum(f-g,0); d,i=cKDTree(L).query(L,k=80); near=d<.0035; e=(e[i]*near).max(1); w=np.exp(-(d/.0022)**2); e=(e[i]*w).sum(1)/w.sum(1); f=f+(g+e-f)*min(1,wide/.3)      # and where the lid's rim still came through, the whole place goes with it
        return o+p*f[:,None]*r,F
    def roll(s,p,v,b):      # (going up they keep 4 mm before the lid, which gathers there) the lash line rolls over the eyeball with the lid's edge: riding on the nearest skin it was torn as she closed her eyes
        i=s.rim(b); o=Z['ball_c'][b]; ang=lambda q:np.arctan2(q[:,2]-o[2],o[1]-q[:,1]); rad=lambda q:np.hypot(q[:,2]-o[2],o[1]-q[:,1]); x=np.abs(s.R[i,0]); da=ang(v[i])-ang(s.R[i]); k=rad(v[i])/rad(s.R[i]); g=np.linspace(x[0],x[-1],40); w=np.exp(-((g[:,None]-x)/.0035)**2)+1e-12; w/=w.sum(1)[:,None]
        A=np.interp(np.abs(p[:,0]),g,w@da); K=np.interp(np.abs(p[:,0]),g,w@k); K=K*(1-.16*min(1,max(0,(-da).max())/.7)*(1-ss(.0325,.0415,np.abs(p[:,0])))); K=K*(1+.10*np.clip(A/.22,0,1)); y,z=p[:,1]-o[1],p[:,2]-o[2]; c,n=np.cos(-A),np.sin(-A); q=np.c_[p[:,0],o[1]+K*(y*c-z*n),o[2]+K*(y*n+z*c)]
        go=np.stack([np.interp(np.abs(p[:,0]),g,w@(v[i]-s.R[i])[:,j]) for j in range(3)],1); go[:,0]*=0; return np.where((A>0)[:,None],p+go,q)      # a lid that opens wider carries its lash line up as it stands: turned up with the lid, the line showed its broad underside to a camera below and looked like paint round her eyes
    def eye(s,b,n=(44,38)):      # the piece of the ball that shows, also with the lid up; colour = below the upper lid, above the lower one (1 = 30 mm), along the eye. And its frame, as girl_light_eye.gdshader reads it
        (c,r),(u,l)=BALL[b],s.lids[b]; x0,x1=sorted((u[0,0],u[-1,0])); X=np.linspace(x0-.006,x1+.006,n[0]); Zz=np.linspace(l[:,2].min()-.005,u[:,2].max()+.024,n[1]); x,z=[q.ravel() for q in np.meshgrid(X,Zz)]; k=1-((x-c[0])/r[0])**2-((z-c[2])/r[2])**2; ok=k>.03; y=c[1]-r[1]*np.sqrt(np.clip(k,.03,1)); V=np.c_[x,y,z]; o=np.argsort(u[:,0]); zu=np.interp(x,u[o,0],u[o,2]); zl=np.interp(x,l[o,0],l[o,2]); al=(x-u[0,0])/(u[-1,0]-u[0,0]); C=np.c_[(zu-z)/.03,(z-zl)/.03,al]
        F=[(j*n[0]+i,j*n[0]+i+1,(j+1)*n[0]+i+1,(j+1)*n[0]+i) for j in range(n[1]-1) for i in range(n[0]-1)]; F=[f for f in F if ok[list(f)].all()]; ra=float(np.mean(r)); fr=c+np.array([[0,0,0],[ra,0,0],[0,ra,0],[0,0,ra],[PUPIL*ra,0,0],[IRIS*ra,0,0]]); return (V,F,C),(fr,[(0,1,2),(0,2,3),(0,2,4),(0,2,5)],np.ones((6,3)))
    def make(s,u):
        """u = units, or the name of a shape"""
        u={k:float(w) for k,w in (SHAPES[u] if isinstance(u,str) else u).items() if k in s.U}; v=s.points(u); one=lambda V,c:np.tile(np.array(c,float),(len(V),1)); P=[]
        def put(n,V,F,C,x,kind): V=np.asarray(V,float); P.append((n,V,F,one(V,C) if np.ndim(C)==1 else C,np.full(len(V),x),kind))
        S=s.skin(v,s.calm(u)); put('skin_head',S,s.F,s.C,1.,'skin')
        for b,sd,sg in ((0,'r',-1),(1,'l',1)):
            e,f=s.eye(b); put('eye',*e,0.,'eye'); put('eyeball_'+sd,*e,0.,'eye'); put('eyeframe_'+sd,*f,0.,'eye'); put('lash',*s.before(s.lash(v,b),S,b,wide=u.get(('eye-right-','eye-left-')[b]+'opened-up',0.)),(.030,.014,.010),0.,'matte')
            q,f=s.brows[b]; put('brow',s.ride(q,v),f,(.105,.045,.023),0.,'hair')
        (tu,fu),(tl,fl)=s.tooth; put('teeth',tu,fu,(.66,.58,.50),1.,'skin'); dl=sum((w*Z['lowerD'][s.i[k]] for k,w in u.items()),np.zeros(3)); put('teeth',tl+dl,fl,(.60,.51,.44),1.,'skin')
        put('tongue',Z['tongue']+[0,0,.0005]+sum((w*Z['tongueD'][s.i[k]] for k,w in u.items()),0.),Z['tongueF'],(.45,.13,.11),1.2,'skin'); return P
_L=None
def load(lev=3):
    global _L
    _L=_L or Child(lev); return _L
