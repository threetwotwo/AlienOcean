# locks.py OUT.npz : her hair as real locks (25 Dec 2026). Each lock is one closed, tapering body with a middle line of its own; that line is also its chain of joints in the game.
# Designed from behind first: round crown with a whorl, widest beside the ear cups, falling to the base of her neck in uneven points; the cups and her neck stay visible.
# Builder axes: metres, z up, face to -y. ENV = the soft outer form of the hair without its points: half width and depth behind the middle, by height
import sys,numpy as np; from scipy.interpolate import RegularGridInterpolator, PchipInterpolator
a=np.array; nm=lambda v: v/(np.linalg.norm(v,axis=-1,keepdims=True)+1e-12)
ss=lambda e0,e1,x: (lambda t: t*t*(3-2*t))(np.clip((np.asarray(x,float)-e0)/(e1-e0),0,1))
Y0=-.010; WH=a([.012,.052])      # the middle, and where the whorl sits seen from above
EZ=a([1.230,1.250,1.290,1.330,1.380,1.430,1.480,1.530,1.570,1.600,1.622,1.632])
# the big shape Gary picked (23 Dec, "keep the shape as now"), measured on the film model's hair: as wide as the ear cups, full behind; only its lower edge runs in towards her neck, so that the neck shows from behind
EX=a([.108,.119,.148,.173,.186,.188,.188,.182,.165,.138,.092,.0]); EB=a([.108,.122,.158,.188,.200,.198,.192,.178,.153,.122,.080,.0]); EF=a([.150,.150,.150,.160,.178,.188,.190,.176,.144,.106,.060,.0])
BIG=1.13; CK=1.65      # hanks and curl as much broader as the shape is bigger than a tight cap
ROOTS=.012; LAY=.35; RUN=.62; FINE=1.; DENT=.19; DENTW=.46; FULL=float(__import__('os').environ.get('HAIR_FULL','0'))      # how much of its breadth the curl loses on its way to the point; how much finer the strands of the fringe are; how deep and how broad the ear cups press into the form
def ez(z,E): return PchipInterpolator(EZ,E)(np.clip(z,EZ[0],EZ[-1]))      # the measured outline as one curve: joined by straight lines it gave every lock a corner at the same height
def env(az,z,d=0.):
    """point of the outer form at the angle az (0 = straight behind, + = her left is +x), height z, d metres inside it; the ear cups press their place into it, so they show red from behind"""
    x=ez(z,EX)*(1-.13*ss(.05,.50,-np.cos(az)))*(1+.035*FULL*ss(1.30,1.36,z)*ss(1.56,1.50,z))*(1-DENT*(1-.45*FULL)*np.exp(-(np.cos(az)/DENTW)**2)*np.exp(-((np.asarray(z,float)-1.405)/.050)**2))-d; b=np.where(np.cos(az)>=0,ez(z,EB),ez(z,EF))-d; return np.stack([np.maximum(x,0)*np.sin(az),Y0+np.maximum(b,0)*np.cos(az),np.asarray(z,float)*np.ones_like(az)],-1)
def cr(P,n):
    P=np.vstack([2*P[0]-P[1],P,2*P[-1]-P[-2]]); s=np.r_[0,np.cumsum(np.sqrt(np.linalg.norm(np.diff(P,axis=0),axis=1)))]; f=np.vstack([np.interp(np.linspace(s[1],s[-2],400),s,P[:,k]) for k in range(3)]).T
    for _ in range(200): f[1:-1]=.25*f[:-2]+.5*f[1:-1]+.25*f[2:]
    s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(f,axis=0),axis=1))]; return np.vstack([np.interp(np.linspace(0,s[-1],n),s,f[:,k]) for k in range(3)]).T
R,S=20,8      # rings along a lock, points round it
FREE={1:.24,2:.30,3:.38,4:.24,5:.75,6:.42,7:.10}; NJ=4      # from where along a lock it is free of her head, and how many joints it has from there
FLARE=1.1      # how much wider the curl stands on her crown than it goes on
CURLS=[(0,.0085,.034,1.0),(2.1,.0095,.031,.93),(4.2,.0085,.030,.87),(1.2,.0115,.017,.74),(3.4,.0115,.015,.97),(5.2,.011,.014,.80)]      # the curl's strands: where round its middle, how far out, how broad, how much of its length
STIFF={1:1.9,2:1.35,3:.95,4:.75,5:6.,6:3.2,7:2.0}      # the fringe lies in the still air of her helmet, the curl holds its shape; the two rows underneath give less than those over them, or their ends came through as she set off
class Lock:
    def __init__(s,**k): s.__dict__.update(dict(w=.034,th=.42,d=.0,flick=0.,wave=.0,sweep=0.,root=.55,tip=1.0,tw=0.,kind=0,free=.4,tone=0.,lay=0.,rise=0.,full=0.,up=0.),**k)
CROWN=[.30,.55,.85,1.05,1.0]      # how thick a hank is on its way from the whorl
SMOOTH=.60; SHUT=.22      # and how dark the deepest place between two locks gets
WS=.004                             # how deep it lies in the crown there
# how broad a strand is on its way: it swells, then runs out long and thin and closes in one soft point. (Until 28 Dec the last ring was a sixth of its breadth, closed flat: up close every end looked cut with a chisel, like carved wood.)
PROF=([0,.16,.40,.56,.70,.81,.90,.96,.99,1],[None,.84,1,.97,.83,.63,.40,.21,.10,.045])
AIM=1.35      # rings stand closer towards the tip, where it bends and thins most
GATHER=([0,.2,.5,.75,.9,1],[None,.98,1.06,.84,.52,.34])      # the strands of a hank come together again towards its end, so it ends in one point with a small one beside it, not in a torn edge
ROUND=1.05    # a hank catches the light as one round body: how far its outside turns towards its edges
def soft(t): return 1-(1-np.asarray(t,float))**AIM
FACE=None
def off_face(P,h,B=None,w=0.,lay=0.):
    """the fringe lies on her forehead, never in it: her skin's depth by x and z (face_front.npz). lay: how far over it, so that a lock made over another also lies over it there (small points of the lower ones came through)"""
    global FACE
    if FACE is None:
        import os; G=RegularGridInterpolator; f=np.load(os.path.join(os.path.dirname(os.path.abspath(__file__)),'face_front.npz')); FACE=G((f['z'],f['x']),f['y'],bounds_error=False,fill_value=.05)
    P=P.copy(); y=FACE(P[:,[2,0]])-h*.35-.0025-lay
    if B is not None:      # its edges too: beside the eye the lock's inner edge took in the end of her lashes
        for k in (-.42,.42): Q=P+B*(w*k)[:,None]; y=np.minimum(y,FACE(Q[:,[2,0]])-h*.30-.001-lay-(Q[:,1]-P[:,1]))
    P[:,1]=np.minimum(P[:,1],y); P[1:-1,1]=np.minimum(P[1:-1,1],.5*P[1:-1,1]+.25*(P[:-2,1]+P[2:,1])); return P
FULLER={2:.14,3:.30,4:.16}      # at FULL = 1: how much broader the locks at the back and beside her ears are
RISE={1:.20,2:.28,4:.34}      # over which share of its length
GEAR=None; EASE=.030; OVER=.012      # m: an end that is this near the outside of a cup goes over it
def reach(P): under(P[:2],.01,.01); q=P[:,:2]-a([0,Y0]); return GEAR[0](np.c_[P[:,2],np.arctan2(q[:,0],q[:,1])])
EASY={3:.029}      # m: how softly the outer row goes in behind the ear cups (in .024 its outline had a corner there, in .040 lock 18 trembled at the cup: test H14)
def under(P,h,w,B=None,ease=.024):
    """what the headphones cover goes under them, as hair does under a pad, and an end that turns out over a cup lies on it: never into the cup or the band (head_gear.npz: where they begin and end, by angle and height). Until 28 Dec four broad hanks ran straight into the cups and ended there like a sawn plank"""
    global GEAR
    if GEAR is None: import os; f=np.load(os.path.join(os.path.dirname(os.path.abspath(__file__)),'head_gear.npz')); from scipy.ndimage import minimum_filter,maximum_filter; GEAR=[RegularGridInterpolator((f['z'],f['a']),q,bounds_error=False,fill_value=v) for q,v in ((minimum_filter(f['R'],(5,5)),9.),(maximum_filter(f['O'],(5,5)),0.))]
    if B is None: T=nm(np.gradient(P,axis=0)); O=nm((P-a([0,Y0,0]))*a([1,1,0])); B=np.cross(T,O)
    w=np.broadcast_to(w,len(P)); h=np.broadcast_to(h,len(P)); need=np.zeros(len(P)); over=need.copy()
    for k in (-.45,-.2,0,.2,.45): Q=P+B*(w*k)[:,None]; q=Q[:,:2]-a([0,Y0]); r=np.hypot(q[:,0],q[:,1]); at=np.c_[Q[:,2],np.arctan2(q[:,0],q[:,1])]; c,e=GEAR[0](at),GEAR[1](at); e=np.where((c<1)&(r-h*.5<e+.001)&(r+h*.5>c-.0015),e+h*.5+.001-r,0); over=np.maximum(over,e); need=np.maximum(need,np.where(e>0,r+h*.5+.0015-c,0))
    if need.max()<=0: return P
    if over.max()<OVER: need=-over
    l=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]; s_=np.sign(need.sum()); need=s_*(np.abs(need)[None]*np.exp(-((l[:,None]-l[None])/ease)**2)).max(1); k=np.exp(-((l[:,None]-l[None])/(.4*ease))**2); need=(k*need).sum(1)/k.sum(1);      # and evenly, or the lock bends in corners
    o=nm((P-a([0,Y0,0]))*a([1,1,0])); return P-o*need[:,None]
ROOMS=None; LIE=.0015; LIEB=.004; PRESS=.6; g3=lambda v:np.stack([-v[...,0],v[...,2],v[...,1]],-1); h3=lambda v:np.stack([-v[...,0],v[...,2],v[...,1]],-1)      # to Godot's axes, and back
def rooms():
    global ROOMS
    if ROOMS is None: import os; from touch import Touch; z=np.load(os.path.join(os.path.dirname(os.path.abspath(__file__)),'touch.npz')); ROOMS=[Touch(z,k) for k in ('head','chest','neck','arm')]
    return ROOMS
def arms(r,q,lim):      # her left shoulder, and the right one in the mirror
    for m in (a([1.,1,1]),a([-1.,1,1])): q=r.off(q*m,lim)*m
    return q
def lies(X,lay,t):
    """where a made lock would stand in her head, collar or jacket it lies on them instead (touch.py), its inside LIE over the skin (LIEB over cloth, which gives a little), its outside a pressed lock's thickness over that; only its root grows out of her head"""
    P=g3(X); q=P.copy(); k=ss(.06,.26,t)[...,None]; lay=(PRESS*lay).ravel(); s_=q.shape; q=q.reshape(-1,3); q=arms(rooms()[3],rooms()[2].off(rooms()[1].off(q,LIEB+lay),LIEB+lay),LIEB+lay); q=rooms()[0].off(q,LIE+lay,12)
    return X+k*(h3(q.reshape(s_))-X)
def slim(L,t): return .10+.90*ss(0,L.rise,t) if L.rise>0 else 1.      # a lock that comes out from between others starts as a point and swells: with a full round root it looked like a finger when a swim blew the locks above it back
def fuller(L,t): return 1+L.full*ss(.22,.55,t)      # only from her ears down: broader on the crown too, the locks cut each other there in ragged edges
def frame(L,n):
    """middle line of a hank with its way, outside and side"""
    P=cr(L.P,n); T=nm(np.gradient(P,axis=0)); O=P-a([0,Y0,0]); O[:,2]=(P[:,2]-1.45)*.8*ss(1.40,1.56,P[:,2]); t=np.linspace(0,1,n)
    N=nm(O) if L.kind!=7 else np.tile([0.,1.,0.],(n,1)); N=nm(N-(N*T).sum(1)[:,None]*T); an=L.tw*t; B=np.cross(T,N); return P,T,N*np.cos(an)[:,None]+B*np.sin(an)[:,None],B*np.cos(an)[:,None]-N*np.sin(an)[:,None],t
def strands(L,g,most=9):
    """a hank is no single leaf: it is made of a few strands that lie side by side, part near the end and have points of their own. All of them hang on the hank's one chain of joints.
    -> [middle line, outside, width, share of the hank's length, tone, its place across]"""
    n=65; P,T,N,B,t=frame(L,n); w=L.w
    if L.kind==7:      # the curl: strands wound round its middle
        out=[]
        for k,(ph,r,wk,e) in enumerate(CURLS[:max(3,min(most,len(CURLS)))]):
            r*=CK; wk*=CK*.94; an=ph+t*3.2; o=N*np.cos(an)[:,None]+B*np.sin(an)[:,None]; out.append((P+o*(r*(1+FLARE*(1-ss(0,.17,t)))*(1-ss(.35,1.,t)*.80))[:,None],o,wk,e,g.normal(0,.09),k*31.))
        return out
    wf=w*(FINE if L.kind==6 else 1.); m=min(most,5 if wf>.100 else 4 if wf>.070 else 3 if wf>.044 else 2 if wf>.028 else 1)
    if m==1: return [(P,N,w,1.,0.,0.)]
    x=np.linspace(-1,1,m)+g.normal(0,.10,m); pr=np.interp(t,GATHER[0],[L.root]+GATHER[1][1:])*slim(L,t)*fuller(L,t); own=g.integers(m); out=[]; long_=g.permutation(m); sh=g.uniform(.50,.66,m)*(2.6/(m+.6)); f=(g.normal(0,.0020,m)+x*.0010); f[own]+=np.sign(x[own]+.01)*min(.010,.13*w); ph=g.uniform(0,6,m)
    for k in range(m):
        e=1-.045*long_[k]-.02*g.random()-(.09 if k==own and m>1 else 0); lat=x[k]*w*.33*pr+f[k]*ss(.55,1,t)+.0022*np.sin(t*5.5+ph[k])*ss(.3,.8,t); dep=(.0030*((k%2)-.5)+g.normal(0,.0008))*ss(.1,.5,t)-(.03+.14*ss(.30,.70,t))*w*x[k]**2*pr*L.th*2
        out.append((P+B*lat[:,None]+N*dep[:,None],nm(N+B*(x[k]*.45)),w*sh[k]*1.12,e,g.normal(0,.045),x[k]*w*330.))
    return out
def rings(L):
    if L.kind==7: return (R*2-3,S+2)
    return (int(np.clip(round(np.linalg.norm(np.diff(L.P,axis=0),axis=1).sum()/(.0070 if L.kind==6 else .0125)*R/20),max(6,R*.6),R*1.5)),S) if R>12 else (R,S)      # a long lock gets more rings than a short one      # the curl bends most and stands against the open water
OVER_OF={7:.0030}; OVER_IN={1:(0,.002),2:(0,.004),3:(.002,.014),4:(.006,.018),5:(.006,.012),6:(.003,.005)}      # m: between what a row's locks may lie (those underneath never over those on top, or they came through in a swim)
def over(L):
    """how far towards the eye a lock is drawn (m; look/girl_hair.gdshader lift_k). Bundles may overlap (Gary, 1 Jan 2027), but where two bodies cut each other flat the line between them is a torn edge; so one of them wins whole. Which one: order()"""
    return OVER_OF.get(L.kind,L.up)
def order(LK):
    """who lies on top: seen from the middle of her head, each pair of locks shares some ground. Where now the one, now the other stands farther out, their border is torn. Each lock is lifted in steps until the least ground is torn so (the smaller share of every pair)"""
    c=a([0,Y0,1.44]); ix=[i for i,L in enumerate(LK) if L.kind in OVER_IN]; NA,NE=180,80; M=np.full((len(ix),NA*NE),-1.)
    for k,i in enumerate(ix):
        B=body(LK[i],np.random.default_rng(100+i)); q=B[0]-c; T=q[B[1]]; n=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); T=T[(n*T.mean(1)).sum(1)*(1 if (n*(T.mean(1)-q.mean(0))).sum()>0 else -1)>0]
        b=np.array([(x/7,y/7,1-(x+y)/7) for x in range(8) for y in range(8-x)]); p=(b@T).reshape(-1,3); d=np.linalg.norm(p,axis=1); ce=(np.arctan2(p[:,0],p[:,1])/(2*np.pi)*NA).astype(int)%NA*NE+np.clip(((np.arcsin(p[:,2]/d)/np.pi+.5)*NE).astype(int),0,NE-1); np.maximum.at(M[k],ce,d)
    w=np.cos((np.tile(np.arange(NE),NA)+.5)/NE*np.pi-np.pi/2); ra=[OVER_IN[LK[i].kind] if LK[i].kind!=6 or LK[i].lay else (0,0) for i in ix]      # (the fringe keeps the order it is combed in; her temples' locks lie under it)
    u=np.array([x for x,_ in ra]); top=M.max(0); pr=[[(j,(M[i]>0)&(M[j]>0)&(np.maximum(M[i],M[j])>top-.010)) for j in range(len(ix)) if j!=i] for i in range(len(ix))]; pr=[[(j,M[i][m]-M[j][m],w[m]) for j,m in P if m.sum()>3] for i,P in enumerate(pr)]
    torn=lambda i,x:sum(min(W[D+x-u[j]>0].sum(),W[D+x-u[j]<=0].sum()) for j,D,W in pr[i]); z0=0*u; u,z0=z0,u; was=sum(torn(i,0.) for i in range(len(ix)))/2; u=z0
    for _ in range(12):
        v=u.copy()
        for i in range(len(ix)): st=np.arange(ra[i][0],ra[i][1]+1e-6,.002); co=[torn(i,x)+40*x for x in st]; u[i]=st[int(np.argmin(co))]
        if (v==u).all(): break
    for k,i in enumerate(ix): LK[i].up=float(u[k])
    print('torn ground between locks: %.0f, ordered %.0f cells; lifts mm'%(was,sum(torn(i,u[i]) for i in range(len(ix)))/2),(u*1e3).round().astype(int).tolist())
OVER_MOST=.0205; SKULL=None
def lift(v,o,fringe=False):
    """o, but where the headphones lie over the hair none may show through band or pad: there everything between her skin and the highest lift is pressed in between her skin and them, evenly, so the order stays"""
    global SKULL
    if SKULL is None: import os; f=np.load(os.path.join(os.path.dirname(os.path.abspath(__file__)),'skull.npz')); SKULL=RegularGridInterpolator((f['z'],np.r_[f['a'],np.pi]),np.c_[f['R'],f['R'][:,:1]],bounds_error=False,fill_value=.06)
    q=v[:,:2]-a([0,Y0]); r=np.hypot(q[:,0],q[:,1]); A=np.arctan2(q[:,0],q[:,1]); skin=np.nan_to_num(SKULL(np.c_[v[:,2],A]),nan=.06)+.002; G=np.maximum(reach(v)-.0015-skin,.001); k=G/(G+OVER_MOST*ss(OVER_MOST*2,OVER_MOST,G-(r-skin)))
    if fringe: k=1+(k-1)*ss(-.034,-.012,v[:,2]-np.interp(180-np.abs(np.degrees(A)),*BAND))      # (it hangs out under the band: there nothing lies over it)
    d=np.maximum(r-skin,0); return (d+o)*k-d
def body(L,g,most=9):
    """points of every strand of the hank: place, triangles, t along the hank, x across, in or out, way, tone, strand count"""
    Rn,Sn=rings(L); V=[];F=[];tt=[];xx=[];yy=[];TT=[];to=[];ux=[];NN=[];LA=[];OV=[]; n=0
    for k_,(P,N,w0,e,tone,ox) in enumerate(strands(L,g,most)):
        q=soft(np.linspace(0,1,Rn))*e; s0=np.linspace(0,1,len(P)); P=np.stack([np.interp(q,s0,P[:,k]) for k in range(3)],1); N=np.stack([np.interp(q,s0,N[:,k]) for k in range(3)],1); T=nm(np.gradient(P,axis=0)); N=nm(N-(N*T).sum(1)[:,None]*T); B=np.cross(T,N); t=soft(np.linspace(0,1,Rn))
        w=w0*np.interp(t,PROF[0],[L.root]+PROF[1][1:])*slim(L,t)*fuller(L,t); th=max(L.th,.44); h=w*th*(np.interp(t,[0,.22,.45,.72,1],CROWN) if L.kind in (3,5) else np.interp(t,[0,.25,.7,1],[.55,1,1.05,1.0])); f=np.linspace(0,2*np.pi,Sn,endpoint=False); x=np.cos(f); y=np.sin(f); y=np.where(y>0,np.abs(y)**.85,-.55*np.abs(y))
        if L.kind==6: P=off_face(under(P,h,w,B),h,B,w,L.lay)
        if L.kind in (1,2,3,4,5): P=under(P,h,w,B,EASY.get(L.kind,.024))
        if L.kind==7: k=1-RUN*ss(.52,1.,t); w=w*k; h=h*k      # the curl runs out in one clean point
        X=P[:,None]+(w/2)[:,None,None]*x[None,:,None]*B[:,None]+(h/2)[:,None,None]*y[None,:,None]*N[:,None]; hi=(h/2)[:,None]*(y+.55)[None]; X=lies(X,hi,np.repeat(t[:,None],Sn,1)) if L.kind<7 else X; LA.append(np.r_[hi.ravel(),0,0]); o_=(over(L)+.0008*(k_%2)+.0002*k_)*(ss(.97,.85,q) if L.kind==5 else 1)-(.005*ss(.85,.97,q) if L.kind==5 else 0*q);      # (what ends under the band lies under the fringe there)
        OV.append(np.r_[np.repeat(o_,Sn),o_[0],o_[-1]]); V.append(np.vstack([X.reshape(-1,3),P[0]-T[0]*.004,X[-1].mean(0)+T[-1]*.0012])); m=Rn*Sn; f_=[]
        for i in range(Rn-1):
            for j in range(Sn): p,r=i*Sn+j,i*Sn+(j+1)%Sn; f_+=[(p,r,p+Sn),(r,r+Sn,p+Sn)]
        f_+=[(m,(j+1)%Sn,j) for j in range(Sn)]+[(m+1,(Rn-1)*Sn+j,(Rn-1)*Sn+(j+1)%Sn) for j in range(Sn)]; F.append(a(f_)+n); n+=m+2
        tt.append(np.r_[np.repeat(q,Sn),0,e]); xx.append(np.r_[np.tile(x,Rn),0,0]); yy.append(np.r_[np.tile(y,Rn),0,0]); TT.append(np.vstack([np.repeat(T,Sn,0),T[:1],T[-1:]])); to.append(np.full(m+2,tone)); xk=0. if L.kind==7 else ox/(L.w*330.); ro=ROUND*(xk*.66+np.minimum(1.,w0/L.w)*x)-.45*xk if L.kind!=7 else ROUND*.8*x; NN.append(np.vstack([nm(N[:,None]+ro[None,:,None]*B[:,None]).reshape(-1,3),N[:1],N[-1:]])); ux.append(np.r_[np.tile(x*w0*500+ox+500,Rn),ox+500,ox+500])
    return np.vstack(V),np.vstack(F),np.concatenate(tt),np.concatenate(xx),np.concatenate(yy),np.vstack(TT),np.concatenate(to),np.concatenate(ux),np.vstack(NN),np.concatenate(LA),np.concatenate(OV)
BEHIND=(1.32,1.80)      # radians from straight behind: what hangs from the back of her head stays behind her ear lobe and jaw, above her ears it may come farther round
def behind(A,z):
    """two broad locks came forward under the ear cups and ended in her cheek (29 Dec 2026)"""
    m=BEHIND[0]+(BEHIND[1]-BEHIND[0])*ss(1.37,1.47,z); s_=np.abs(A); k=.14; return np.sign(A)*(m-k*np.logaddexp(0,(m-s_)/k))
def path(az,zr,ze,d,g,whorl=False,sweep=0.,flick=0.,wave=0.,n=9,sink=0.,back=True):
    """from its root along the form, then free: flick = metres its end turns out (or in), sweep = how far it goes round (radians)"""
    z=np.linspace(zr,ze,n); t=np.linspace(0,1,n); A=az+sweep*t**1.4; A=behind(A,z) if back else A; P=env(A,z,d*(1-.35*t)+(WS*ss(1.475,1.560,z) if whorl else 0)+sink*(1-ss(0,.34,t))); out=np.stack([np.sin(A),np.cos(A),0*A],1); sd=np.stack([np.cos(A),-np.sin(A),0*A],1)
    P=P+out*(flick*ss(.55,1,t)**1.3)[:,None]+sd*(wave*np.sin(t*np.pi*1.35+g.uniform(-.4,.4))*t)[:,None]
    if flick>0: P[:,2]+=flick*.45*ss(.7,1,t)
    if whorl:
        w=a([WH[0],WH[1]-0*Y0]); d=d+WS; q=env(a([az]),a([zr]),d)[0]; k=np.linspace(0,1,5)[:-1]; m=w[None]*(1-k)[:,None]+q[:2][None]*k[:,None]; r=np.hypot(m[:,0],m[:,1]-Y0); b=np.arctan2(m[:,0],m[:,1]-Y0); zz=np.linspace(1.23,1.632,400); e=env(np.repeat(b[:,None],400,1),np.repeat(zz[None],len(b),0),d); rr=np.hypot(e[...,0],e[...,1]-Y0); up=zz>1.44
        H=a([np.interp(-r[i],-rr[i][up],zz[up]) for i in range(len(b))]); sw=.5*(1-k)*0; P=np.vstack([np.c_[m,H-.0],P])
    return P
UNDER=None      # the middle lines of the locks that lie on the crown, (place, breadth): grow() sets it
def cap():
    """the combed crown: one calm surface from the whorl down to where the locks part; hair lies on it in a slight spiral"""
    na,nz=72,26; k=np.linspace(0,1,nz); V=[];TT=[]; w=WH; zb=np.linspace(1.632,1.23,300)
    az=np.linspace(-np.pi,np.pi,na,endpoint=False)
    low=lambda A: 1.452+.055*ss(.35,-.7,np.cos(A))+.010*np.sin(A*5+1)+.007*np.sin(A*9)-.045*np.exp(-(np.cos(A)/.45)**2)      # its lower edge, hidden under the locks; above her ears it runs on under the cups, or a swim showed the stumps of the locks that lie there
    for i,kk in enumerate(k):
        A=az+.42*(1-kk)**1.5; L_=low(A); z=L_+(1.632-L_)*np.cos(kk*np.pi/2)**1.15; dd=.0085+.024*ss(.74,1.,kk); e=env(A,z,dd); m=e[:,:2]+(w-a([0,Y0]))[None]*(1-ss(0,.7,kk)); H=z
        if kk<.7:
            b=np.arctan2(m[:,0],m[:,1]-Y0); r=np.hypot(m[:,0],m[:,1]-Y0); q=env(np.repeat(b[:,None],300,1),np.repeat(zb[None],na,0),dd); rr=np.hypot(q[...,0],q[...,1]-Y0); up=zb>1.44; H=np.array([np.interp(r[j],np.maximum.accumulate(rr[j][up]),zb[up]) for j in range(na)])      # (the dent of the ear cups made it fold back there: a hole beside each cup)
        V.append(np.c_[m,H])
    # under its edge it turns in to her head and runs on down it as short hair, behind the ears to the nape: the gap between crown and head showed through her when the locks at the ear blew back
    import os; f=np.load(os.path.join(os.path.dirname(os.path.abspath(__file__)),'skull.npz')); sk=RegularGridInterpolator((f['z'],np.r_[f['a'],np.pi]),np.c_[f['R'],f['R'][:,:1]],bounds_error=False,fill_value=.06); wr=lambda A:(A+np.pi)%(2*np.pi)-np.pi
    W_=np.vstack(V); q=W_[:,:2]-a([0,Y0]); r=np.hypot(q[:,0],q[:,1]); need=np.maximum(0,r-(reach(W_)-.004)); on=np.nonzero(need>0)[0]; d2=((W_[:,None]-W_[None,on])**2).sum(2)
    need=(need[None,on]*np.exp(-d2/EASE**2)).max(1); W_=np.c_[q*(1-need/np.maximum(r,1e-6))[:,None]+a([0,Y0]),W_[:,2]]; V=list(W_.reshape(len(V),na,3))      # pressed in under the cups and the band, and softly round them: with a sharp edge to that dent the locks, which bend in softly, sank into the crown a finger's breadth above the cups and ended there like cut planks (seen from her side, 29 Dec 2026)
    if UNDER is not None:      # and it lies under every lock that lies on it: where a lock goes in behind an ear cup the crown stood over it and cut its end off ragged
        W_=np.vstack(V); q=W_[:,:2]-a([0,Y0]); r=np.hypot(q[:,0],q[:,1]); U,Uw=UNDER; ur=np.hypot(U[:,0],U[:,1]-Y0); d2=((W_[:,None]-U[None])**2).sum(2); i=d2.argmin(0); need=np.maximum(0,r[i]-(ur-.003)); on=np.nonzero((need>0)&(d2.min(0)<.02**2))[0]
        need=(need[None,on]*np.exp(-d2[:,on]/(.55*Uw[None,on])**2)).max(1)*ss(1.575,1.545,W_[:,2]) if len(on) else 0*r; need=np.minimum(need,np.maximum(0,r-np.nan_to_num(sk(np.c_[W_[:,2],wr(np.arctan2(q[:,0],q[:,1]))]),nan=.06)-.003)); V=list(np.c_[q*(1-need/np.maximum(r,1e-6))[:,None]+a([0,Y0]),W_[:,2]].reshape(len(V),na,3))
    A=az; L_=low(A); re=np.hypot(V[-1][:,0],V[-1][:,1]); on=lambda A,z,d: (lambda r: np.c_[r*np.sin(A),r*np.cos(A),z])(np.minimum(sk(np.c_[z,wr(A)])+d,re-.004)); ze=np.minimum(np.interp(np.cos(A),[-1,-.72,-.5,-.25,0,.3,1],[1.560,1.540,1.470,1.415,1.385,1.350,1.335]),L_-.003)
    V=V+[on(A,ze+(L_-.002-ze)*u,.004) for u in (1.,.67,.33,0)]+[on(A,ze-.006,-.010)]; nz+=5; k=np.r_[k,[0.]*5]
    V=np.array(V); T=nm(np.gradient(V,axis=0)); F=[(i*na+j,(i+1)*na+j,i*na+(j+1)%na) for i in range(nz-1) for j in range(na)]+[(i*na+(j+1)%na,(i+1)*na+j,(i+1)*na+(j+1)%na) for i in range(nz-1) for j in range(na)]; return V.reshape(-1,3),T.reshape(-1,3),np.array(F),np.repeat(k,na),np.tile(np.arange(na)/na,nz)
def front(x,z,d=0.):
    """the form seen from the front: depth at the place x, z"""
    ex=ez(z,EX)-d; ef=ez(z,EF)-d; return Y0-ef*np.sqrt(np.clip(1-(x/ex)**2,.0,1))
def fringe(x0,z0,x1,z1,d=.004,bow=.0,n=8):
    t=np.linspace(0,1,n); x=x0+(x1-x0)*t**1.25+bow*np.sin(np.pi*t); z=z0+(z1-z0)*t**(.92); return np.stack([x,front(x,z,d*(1-.4*t)+ROOTS*(1-ss(0,.22,t))),z],1)      # their roots lie under the crown: they stood up behind the band as dark tufts
BAND=([0,16,26,34,42,50,58,66],[1.560,1.556,1.550,1.544,1.535,1.520,1.498,1.470])      # how low a lock from the whorl forward must go to end under the band, by its angle from straight ahead (head_gear.npz). Some ended a finger's breadth over it: pale splinters on the crown (Gary, 2 Jan 2027: "Clean up the hair")
CURL=a([[-.006,.058,1.600],[-.016,.053,1.632],[-.023,.049,1.660],[-.022,.046,1.688],[-.012,.046,1.716],[.006,.049,1.741],[.030,.053,1.757],[.056,.057,1.754],[.074,.061,1.734],[.078,.064,1.708],[.066,.066,1.690]])
def grow(seed=7,**K):
    g=np.random.default_rng(seed); LK=[]; D=np.pi/180
    def one(az,zr,ze,d,w,whorl=False,kind=2,sweep=0.,flick=0.,wave=0.,tone=0.,tw=0.,th=.40,**k): P=path(az*D,zr,ze,d,g,whorl,sweep=sweep,flick=flick,wave=wave,sink=0. if whorl else .026 if kind==4 else .024 if kind==2 else .014 if kind==1 else 0.,back=kind in (1,2,3,4)); LK.append(Lock(P=under(cr(P,25),.012,w,ease=EASY.get(kind,.024)) if kind in (1,2,3,4,5) else P,rise=0. if whorl or kind not in RISE else RISE[kind],full=FULL*FULLER.get(kind,0.),w=w*(BIG if kind!=6 else 1.08),th=th,kind=kind,tone=tone,tw=tw,az=az*D,**k))
    def row(az0,az1,n,zr,ze,d,w,whorl=False,kind=0,fl=(-.006,.016),tone=0.,wv=.008,sw=.16,lean=0.,zv=.014,vee=0.,band=False):
        br=np.tile([1.32,.72,1.1,.62,1.22,.85],3)[:n]; br=br[g.permutation(n)] if n>6 else br; br=br/br.sum()*(az1-az0); c=az0+np.cumsum(br)-br/2      # broad and narrow in turn
        for i in range(n):
            b=br[i]/((az1-az0)/n); zz=ze+g.uniform(-zv,zv)-(b-1)*.028+vee*(abs(c[i])/90)**1.4; zz=np.interp(180-abs((c[i]+180)%360-180),*BAND) if band else zz; one(c[i]+g.normal(0,2),zr+g.uniform(-.008,.008),zz,d+g.uniform(-.003,.004),w*b**.8,whorl,kind,sweep=lean+np.sign(-c[i])*g.uniform(0,.6)*sw+g.normal(0,.07),flick=g.uniform(*fl),wave=g.normal(0,wv),tone=tone+g.normal(0,.10),tw=g.normal(0,.45))
    row(-94,94,9,1.420,1.236,.046,.062,kind=1,fl=(-.004,.012),tone=-.16,lean=.06,wv=.010,vee=.040)      # against her neck, ends in a soft V
    row(-106,106,9,1.505,1.262,.026,.074,kind=2,fl=(-.006,.024),tone=-.10,lean=.14,wv=.014,sw=.24,zv=.020)
    # the outer hanks, set one by one (slim ones lie on broad ones, so where two cross one is wholly on top): angle, how low, width, sweep round, turned out at the end, S
    for az,ze,w,sw,fl,wv,tn in ((-112,1.342,.050,.10,.020,.006,.02),(-92,1.300,.084,.22,.010,-.012,.06),(-60,1.326,.060,.30,.012,.010,-.04),(-38,1.284,.092,.10,.002,.014,.05),(-12,1.318,.064,-.26,.020,-.012,.10),(8,1.276,.088,.18,.000,.016,-.02),(36,1.308,.070,.28,.024,-.010,.06),(56,1.288,.082,-.12,.006,.012,.0),(82,1.330,.058,-.24,.016,-.008,.09),(100,1.302,.076,-.14,.010,.010,-.03),(116,1.350,.046,-.06,.022,.0,.04)):
        one(az,1.556+g.uniform(-.01,.01),ze,g.uniform(-.001,.001)-(0. if w>.07 else .004),w,True,3,sweep=sw,flick=fl,wave=wv,tone=tn,tw=g.normal(0,.5),th=.36 if w>.07 else .46)
    for az,zr,ze,sw,fl,w,wv in ((-76,1.556,1.306,.42,.030,.030,.012),(-24,1.556,1.290,-.40,.016,.028,-.014),(22,1.556,1.300,.46,.030,.026,.014),(68,1.556,1.296,-.36,.026,.030,-.012)): one(az,zr,ze,-.008,w,True,4,sweep=sw,flick=fl,wave=wv,tone=.12,th=.50,root=.22)      # slim ones that cross the others; they too come from the whorl (they began halfway down, and their root stood out like a leaf)
    # three that break the outline: they lift off the round of her head and turn out
    for az,zr,ze,sw,fl,w,wv in ((-54,1.560,1.352,-.22,.040,.042,.010),(40,1.555,1.330,.26,.042,.046,-.010),(8,1.560,1.372,-.30,.030,.036,.012)): one(az,zr,ze,-.012,w,True,4,sweep=sw,flick=fl,wave=wv,tone=.06,th=.50,tw=.3)
    row(124,236,7,1.578,1.552,.004,.066,True,5,(0,0),.02,.002,.0,.0,.004,band=True)      # from the whorl forward, their ends under the band
    # fringe: long pointed locks from one parting on her right, swept across her brow
    for x0,z0,x1,z1,w,bw,tn,d in ((-.074,1.560,-.122,1.428,.044,-.012,-.06,.004),(-.066,1.570,-.096,1.476,.040,-.010,.05,.001),(-.056,1.574,-.052,1.496,.044,.004,.0,.004),(-.048,1.576,-.006,1.490,.052,.012,.06,.0),(-.034,1.576,.034,1.496,.054,.017,-.03,.004),(-.014,1.576,.084,1.498,.054,.020,.05,.001),(.012,1.574,.124,1.466,.052,.020,.0,.004),(-.024,1.578,.058,1.506,.026,.016,.14,-.003),(.034,1.570,.128,1.444,.040,.016,-.05,.007),
        (-.070,1.572,-.074,1.506,.050,.0,-.22,.012),(-.030,1.576,-.010,1.506,.060,.008,-.22,.012),(.010,1.576,.046,1.502,.060,.010,-.22,.012),(.050,1.572,.100,1.500,.054,.010,-.22,.012)):      # the last four lie beneath and close the gaps
        LK.append(Lock(P=fringe(x0,z0,x1,z1,d,bw,10),lay=(.012-d)*LAY,w=w,th=.34,kind=6,tone=tn,tw=0.,root=.8))
    for s_,z1,w,tn,x0 in ((1,1.356,.034,-.04,.088),(-1,1.362,.034,.02,-.086),(-1,1.404,.022,.10,-.080),(1,1.392,.022,.12,.096)): LK.append(Lock(P=fringe(x0,1.545,s_*.132,z1,.006,.012*s_,10),w=w,th=.36,kind=6,tone=tn))
    # the temples: between the band and the ear cups her head must not show
    for az,zr,ze,w,sw,d in ((-124,1.512,1.398,.046,.10,.003),(-140,1.542,1.432,.042,.08,.001),(126,1.516,1.402,.046,-.10,.003),(143,1.544,1.436,.040,-.08,.001)): one(az,zr,ze,d,w,False,6,sweep=sw,flick=-.002,tone=-.05,th=.36,root=.30)      # their roots lie under the band
    # the curl grows out of her crown, broad at its foot. Until 2 Jan 2027 six short locks stood round it and hid the join: in a swim the curl leant away from them and they stood there as thorns
    LK.append(Lock(P=CURL,w=.05,th=.72,kind=7,tone=0.,root=1.25))
    # a second row close to her neck fills what the first leaves open there (29 Dec 2026, Gary: "At the base of the neck add more locks to cover the sparse area a bit more"). Its own dice, so nothing else moves
    g0=g; g=np.random.default_rng(29)
    # eight, no two alike, where the first row leaves her skin open: angle, how low, width, sweep, turned out at the end. They end on the collar, not over it: with her head bent forward ends that stopped short left windows of skin
    for az,ze,w,sw,fl in ((-66,1.238,.042,.16,.004),(-45,1.226,.048,-.10,.002),(-27,1.235,.042,.12,.005),(-9,1.222,.050,-.06,.002),(9,1.232,.044,-.14,.004),(26,1.220,.050,.10,.002),(44,1.233,.044,-.12,.005),(64,1.237,.044,-.16,.003)): one(az,1.400,ze,.052,w,False,1,sweep=sw,flick=fl,wave=g.normal(0,.006),tone=-.17+g.normal(0,.04),tw=g.normal(0,.3))
    g=g0; global UNDER; P=[(cr(L.P,25)[4:],L.w) for L in LK if L.kind in (3,4,5)]; UNDER=(np.vstack([p for p,_ in P]),np.concatenate([np.full(len(p),w) for p,w in P]))
    return LK,g
def along(L,k,root,mid,tip):
    """dark at the root, a little sun-bleached at the end; what goes forward under the band, and what breaks the outline, stays as dark as its neighbours"""
    e=.0 if L.kind==5 else .35 if L.kind==4 else 1.; c=root*(1-ss(0,.35,k))+mid*ss(0,.35,k); return c*(1-e*ss(.45,1,k))+tip*e*ss(.45,1,k)
def pack(LK,g,out):
    V=[];F=[];C=[];n=0; root,mid,tip=[a(c) for c in ((.0190,.0095,.0062),(.040,.0205,.0135),(.066,.0355,.0235))]; ch=[]
    for L in LK:
        v,f,t,x,y,T,tn,ux,*_=body(L,g); P=cr(L.P,9); k=np.clip(t,0,1)[:,None]; c=along(L,k,root,mid,tip); c=c*(1+L.tone+tn)[:,None]*(1-.35*(y<0))[:,None]*(1-.18*np.abs(x)**2)[:,None]; V.append(v); F.append(f+n); C.append(c); n+=len(v); ch.append(P)
    v,t,f,k,u=cap(); c=root*(1-ss(0,.5,k))[:,None]+mid*ss(0,.5,k)[:,None]; V.append(v); F.append(f+n); C.append(c*1.02); n+=len(v)
    V,F,C=np.vstack(V),np.vstack(F),np.vstack(C); np.savez(out,V=V,T=F,C=np.clip(C,0,1),chains=a(ch)); print('locks',len(LK),'points',len(V),'triangles',len(F)); return V,F,C
def shut(V,N,F,own,t,up,n=40,far=.034):
    """how open each point lies between the locks: 1 = free, 0 = shut in. A lock that lies on another shades it softly, so one chunk stands before the next (alpha of the colour; look/girl_hair.gdshader shut_k)"""
    # (up: lift(). What it is drawn over casts no shade on it: a root that lay inside its neighbour stood out as a dark splinter)
    import bpy; from mathutils.bvhtree import BVHTree; b=BVHTree.FromPolygons(V.tolist(),F.tolist()); k=np.arange(n)+.5; ph=k*np.pi*(1+5**.5); zz=np.sqrt(1-k/n); xy=np.sqrt(k/n); D=np.stack([xy*np.cos(ph),xy*np.sin(ph),zz],1); o=np.zeros(len(V))
    U=np.where(np.abs(N[:,2:])<.9,a([[0,0,1.]]),a([[1.,0,0]])); X=nm(np.cross(U,N)); Y=np.cross(N,X)
    for i in range(len(V)):
        q=V[i]+N[i]*.0012; W=D@np.stack([X[i],Y[i],N[i]]); s=0.
        for w in W:
            _,_,f,h=b.ray_cast(q,w,far)
            if h is not None and up[i]-up[F[f,0]]<.5*h: s+=(1-h/far)**.6*(.30 if own[F[f,0]]==own[i] and own[i]>=0 else 1.)      # the strands of one hank shade each other little: it is one chunk
        o[i]=1-s/n
    return 1-(1-np.clip(o,SHUT,1))*np.where(own<0,.45,ss(.10,.60,t))      # where it leaves the crown it is still part of it
def export(LK,g0,out):
    """the raw file the game's builder script reads (tools/girl_hair_build.gd): Godot's axes, every point with its joints"""
    import json,struct; global R,S; R,S=15,8; order(LK); root,mid,tip=[a(c) for c in ((.0190,.0095,.0062),(.040,.0205,.0135),(.066,.0355,.0235))]; meshes=[]; js=[]
    for i,L in enumerate(LK):
        P=cr(L.P,65); t0=FREE[L.kind]; q=np.linspace(t0,1,NJ+1)*64; J=np.stack([np.interp(q,np.arange(65),P[:,k]) for k in range(3)],1); js.append(dict(kind=L.kind,stiff=STIFF[L.kind],w=round(float(L.w),4),j=[[round(float(x),5) for x in v] for v in g3(J)]))
    for lod,(r,s,most) in enumerate(((15,8,9),(8,6,2),(6,5,1))):
        R,S=r,s; A=dict(V=[],N=[],F=[],C=[],T=[],U=[],U2=[],B=[],W=[],Y=[]); own=[]; n=0; rg=np.random.default_rng(11)
        def put(v,f,c,tg,u,u2,b,w,outw=None,y=None,la=None):
            nonlocal n
            fn=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]); nn=np.zeros_like(v); [np.add.at(nn,f[:,k],fn) for k in range(3)]; nn=nm(nn); 
            if (nn*(v-v.mean(0))).sum()<0: nn=-nn; f=f[:,[0,2,1]]
            if outw is not None: k=(SMOOTH*ss(-.35,.15,y))[:,None]; nn=nm(nn*(1-k)+outw*k)      # one broad band of light over a hank instead of a dark seam at every strand
            for k,x in zip('VNFCTUUBW',(v,nn,f+n,c,tg,u,u2,b,w)): pass
            own.append(np.full(len(v),i if outw is not None else -1)); A['V'].append(v);A['N'].append(nn);A['F'].append(f+n);A['C'].append(c);A['T'].append(tg);A['U'].append(u);A['U2'].append(u2);A['B'].append(b);A['W'].append(w); A['Y'].append(np.zeros(len(v)) if la is None else la); n+=len(v)
        for i,L in enumerate(LK):
            v,f,t,x,y,tg,tn,ux,no,la,ov=body(L,np.random.default_rng(100+i),most); tt=np.clip(t,0,1); k=tt[:,None]; c=along(L,k,root,mid,tip); c=c*(1+L.tone+tn)[:,None]*(1-.08*np.abs(x)**2)[:,None]
            # each point leans on three joints with a soft hand-over (a quadratic B-spline), so a lock bends as one curve. (Two joints in a straight hand-over bent it like a hinged stick: four elbows you could count.)
            u=np.clip((tt-FREE[L.kind])/(1-FREE[L.kind])*NJ,-1,NJ-1e-6); lo=np.floor(u); fr=u-lo; jb=lambda k:np.where(k<0,0,1+i*NJ+np.clip(k,0,NJ-1)); b3=np.c_[jb(lo-1),jb(lo),jb(lo+1)].astype(int); w3=np.c_[.5*(1-fr)**2,.75-(fr-.5)**2,.5*fr**2]
            cc=np.random.default_rng(300+i).uniform(0,1,2)
            put(v,f,c,tg,np.c_[ux+37.*i,tt],np.c_[np.full(len(v),cc[0]),lift(v,ov,L.kind==6)],np.c_[b3,0*b3[:,0]],np.c_[w3,0*w3[:,0]],no,y,la)
        v,t,f,k,u=cap(); c=root*(1-ss(0,.5,k))[:,None]+mid*ss(0,.5,k)[:,None]; put(v,f,c,t,np.c_[u*620.,k*.30],np.c_[np.full(len(v),.5),lift(v,0.)],np.zeros((len(v),4),int),np.tile([1.,0,0,0],(len(v),1)))
        M={k:np.concatenate(x) for k,x in A.items()}; M['O']=shut(M['V'],M['N'],M['F'],np.concatenate(own),np.concatenate(A['U'])[:,1],np.concatenate(A['U2'])[:,1]); M['V'],M['N'],M['T']=g3(M['V']),g3(M['N']),g3(M['T']); M['F']=M['F'] if True else 0; meshes.append(M); print('lod',lod,'points',len(M['V']),'triangles',len(M['F']))
    # how each point lies as it was made: from her head, from collar and jacket, and how high in its own lock (thirds of a byte each, 32 mm = all): look/girl_hair.gdshader touch() never lets it deeper
    by=lambda d:np.clip(np.round(d*255),0,255).astype('u1'); E=rooms()
    for M in meshes: v_=M['V'].astype(float); a_,b_,c_,d_=[r.read(v_)[0] for r in E]; d_=np.minimum(d_,E[3].read(v_*a([-1.,1,1]))[0]); M['Q']=np.stack([by(a_/.064+.5),by(np.minimum(np.minimum(b_,c_),d_)/.064+.5),by(M['Y']/.032),by(0*a_)],1)
    tch=[dict(name=k,n=list(r.d.shape),at=[float(x) for x in r.at],size=[float(x) for x in r.size]) for k,r in zip(('head','chest','neck','arm'),E)]
    head=[dict(n=len(M['V']),t=len(M['F'])) for M in meshes]; j=json.dumps(dict(meshes=head,locks=js,touch=tch)).encode(); f=open(out,'wb'); f.write(struct.pack('<I',len(j))+j)
    for M in meshes:
        f.write(M['V'].astype('<f4').tobytes()+M['N'].astype('<f4').tobytes()+np.c_[M['T'],np.ones(len(M['V']))].astype('<f4').tobytes()+np.c_[np.sqrt(np.clip(M['C'],0,1)),M['O']].astype('<f4').tobytes()+M['U'].astype('<f4').tobytes()+M['U2'].astype('<f4').tobytes()+M['B'].astype('<i4').tobytes()+M['W'].astype('<f4').tobytes()+M['F'].astype('<i4').tobytes()+M['Q'].tobytes())
    for r in E: f.write(np.concatenate([by(r.g*.5+.5),by(r.d/.064+.5)[...,None]],-1).transpose(2,1,0,3).tobytes())      # x runs first, then y, then z
    f.close()
if __name__=='__main__':
    LK,g=grow(); pack(LK,g,sys.argv[1])
    if len(sys.argv)>2: export(LK,g,sys.argv[2])
