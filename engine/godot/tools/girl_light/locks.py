# locks.py OUT.npz : her hair as real locks (25 Dec 2026). Each lock is one closed, tapering body with a middle line of its own; that line is also its chain of joints in the game.
# Designed from behind first: round crown with a whorl, widest beside the ear cups, falling to the base of her neck in uneven points; the cups and her neck stay visible.
# Builder axes: metres, z up, face to -y. ENV = the soft outer form of the hair without its points: half width and depth behind the middle, by height
import sys,numpy as np; from scipy.interpolate import RegularGridInterpolator
a=np.array; nm=lambda v: v/(np.linalg.norm(v,axis=-1,keepdims=True)+1e-12)
ss=lambda e0,e1,x: (lambda t: t*t*(3-2*t))(np.clip((np.asarray(x,float)-e0)/(e1-e0),0,1))
Y0=-.010; WH=a([.012,.052])      # the middle, and where the whorl sits seen from above
EZ=a([1.230,1.250,1.290,1.330,1.380,1.430,1.480,1.530,1.570,1.600,1.622,1.632])
# the big shape Gary picked (23 Dec, "keep the shape as now"), measured on the film model's hair: as wide as the ear cups, full behind; only its lower edge runs in towards her neck, so that the neck shows from behind
EX=a([.108,.119,.148,.173,.186,.188,.188,.182,.165,.138,.092,.0]); EB=a([.108,.122,.158,.188,.200,.198,.192,.178,.153,.122,.080,.0]); EF=a([.150,.150,.150,.160,.178,.188,.190,.176,.144,.106,.060,.0])
BIG=1.13; CK=1.65      # hanks and curl as much broader as the shape is bigger than a tight cap
RUN=.62; FINE=1.; FOOT=1.; DENT=.19; DENTW=.46      # how much of its breadth the curl loses on its way to the point; how much finer the strands of the fringe are; how wide the hair round its foot is gathered in; how deep and how broad the ear cups press into the form
def env(az,z,d=0.):
    """point of the outer form at the angle az (0 = straight behind, + = her left is +x), height z, d metres inside it; the ear cups press their place into it, so they show red from behind"""
    x=np.interp(z,EZ,EX)*(1-.13*ss(.05,.50,-np.cos(az)))*(1-DENT*np.exp(-(np.cos(az)/DENTW)**2)*np.exp(-((np.asarray(z,float)-1.405)/.050)**2))-d; b=np.where(np.cos(az)>=0,np.interp(z,EZ,EB),np.interp(z,EZ,EF))-d; return np.stack([np.maximum(x,0)*np.sin(az),Y0+np.maximum(b,0)*np.cos(az),np.asarray(z,float)*np.ones_like(az)],-1)
def cr(P,n):
    P=np.vstack([2*P[0]-P[1],P,2*P[-1]-P[-2]]); s=np.r_[0,np.cumsum(np.sqrt(np.linalg.norm(np.diff(P,axis=0),axis=1)))]; f=np.vstack([np.interp(np.linspace(s[1],s[-2],400),s,P[:,k]) for k in range(3)]).T
    for _ in range(60): f[1:-1]=.25*f[:-2]+.5*f[1:-1]+.25*f[2:]
    s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(f,axis=0),axis=1))]; return np.vstack([np.interp(np.linspace(0,s[-1],n),s,f[:,k]) for k in range(3)]).T
R,S=15,8      # rings along a lock, points round it
FREE={1:.24,2:.30,3:.38,4:.24,5:.75,6:.42,7:.10,8:.97}; NJ=4      # from where along a lock it is free of her head, and how many joints it has from there
CURLS=[(0,.0085,.034,1.0),(2.1,.0095,.031,.93),(4.2,.0085,.030,.87),(1.2,.0115,.017,.74),(3.4,.0115,.015,.97),(5.2,.011,.014,.80)]      # the curl's strands: where round its middle, how far out, how broad, how much of its length
STIFF={1:1.9,2:1.35,3:.95,4:.75,5:6.,6:3.2,7:2.0,8:9.}      # the fringe lies in the still air of her helmet, the curl holds its shape; the two rows underneath give less than those over them, or their ends came through as she set off
class Lock:
    def __init__(s,**k): s.__dict__.update(dict(w=.034,th=.42,d=.0,flick=0.,wave=.0,sweep=0.,root=.55,tip=1.0,tw=0.,kind=0,free=.4,tone=0.),**k)
CROWN=[.30,.55,.85,1.05,1.0]      # how thick a hank is on its way from the whorl
SMOOTH=.60
WS=.004                             # how deep it lies in the crown there
PROF=([0,.18,.45,.62,.78,.90,.97,1],[None,.86,1,.98,.84,.60,.37,.16])
FACE=None
def off_face(P,h,B=None,w=0.):
    """the fringe lies on her forehead, never in it: her skin's depth by x and z (face_front.npz)"""
    global FACE
    if FACE is None:
        import os; G=RegularGridInterpolator; f=np.load(os.path.join(os.path.dirname(os.path.abspath(__file__)),'face_front.npz')); FACE=G((f['z'],f['x']),f['y'],bounds_error=False,fill_value=.05)
    P=P.copy(); y=FACE(P[:,[2,0]])-h*.35-.0025
    if B is not None:      # its edges too: beside the eye the lock's inner edge took in the end of her lashes
        for k in (-.42,.42): Q=P+B*(w*k)[:,None]; y=np.minimum(y,FACE(Q[:,[2,0]])-h*.30-.001-(Q[:,1]-P[:,1]))
    P[:,1]=np.minimum(P[:,1],y); P[1:-1,1]=np.minimum(P[1:-1,1],.5*P[1:-1,1]+.25*(P[:-2,1]+P[2:,1])); return P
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
            r*=CK; wk*=CK*.94; an=ph+t*3.2; o=N*np.cos(an)[:,None]+B*np.sin(an)[:,None]; out.append((P+o*(r*(1-ss(.35,1.,t)*.80))[:,None],o,wk,e,g.normal(0,.09),k*31.))
        return out
    wf=w*(FINE if L.kind==6 else 1.); m=min(most,7 if wf>.110 else 5 if wf>.076 else 4 if wf>.056 else 3 if wf>.036 else 2 if wf>.024 else 1)
    if m==1: return [(P,N,w,1.,0.,0.)]
    x=np.linspace(-1,1,m)+g.normal(0,.10,m); pr=np.interp(t,[0,.2,.5,.75,1],[L.root,.86,1,.92,.62]); out=[]; long_=g.permutation(m); sh=g.uniform(.45,.62,m)*(2.6/(m+.6)); f=g.normal(0,.0035,m)+x*.0050; ph=g.uniform(0,6,m)
    for k in range(m):
        e=1-.055*long_[k]-.03*g.random(); lat=x[k]*w*.33*pr+f[k]*ss(.55,1,t)+.0022*np.sin(t*5.5+ph[k])*ss(.3,.8,t); dep=(.0030*((k%2)-.5)+g.normal(0,.0008))*ss(.1,.5,t)-.10*w*x[k]**2*pr*L.th*2
        out.append((P+B*lat[:,None]+N*dep[:,None],nm(N+B*(x[k]*.45)),w*sh[k]*1.12,e,g.normal(0,.045),x[k]*w*330.))
    return out
def rings(L): return (R*2-3,S+2) if L.kind==7 else (R,S)      # the curl bends most and stands against the open water
def body(L,g,most=9):
    """points of every strand of the hank: place, triangles, t along the hank, x across, in or out, way, tone, strand count"""
    Rn,Sn=rings(L); V=[];F=[];tt=[];xx=[];yy=[];TT=[];to=[];ux=[];NN=[]; n=0
    for (P,N,w0,e,tone,ox) in strands(L,g,most):
        q=np.linspace(0,1,Rn)**.94*e; s0=np.linspace(0,1,len(P)); P=np.stack([np.interp(q,s0,P[:,k]) for k in range(3)],1); N=np.stack([np.interp(q,s0,N[:,k]) for k in range(3)],1); T=nm(np.gradient(P,axis=0)); N=nm(N-(N*T).sum(1)[:,None]*T); B=np.cross(T,N); t=np.linspace(0,1,Rn)
        w=w0*np.interp(t,PROF[0],[L.root]+PROF[1][1:]); th=max(L.th,.44); h=w*th*(np.interp(t,[0,.22,.45,.72,1],CROWN) if L.kind in (3,5) else np.interp(t,[0,.25,.7,1],[.55,1,1.05,1.0])); f=np.linspace(0,2*np.pi,Sn,endpoint=False); x=np.cos(f); y=np.sin(f); y=np.where(y>0,np.abs(y)**.85,-.55*np.abs(y))
        if L.kind==6: P=off_face(P,h,B,w)
        if L.kind==7: k=1-RUN*ss(.52,1.,t); w=w*k; h=h*k      # the curl runs out in one clean point
        X=P[:,None]+(w/2)[:,None,None]*x[None,:,None]*B[:,None]+(h/2)[:,None,None]*y[None,:,None]*N[:,None]; V.append(np.vstack([X.reshape(-1,3),P[0]-T[0]*.004,P[-1]+T[-1]*.002])); m=Rn*Sn; f_=[]
        for i in range(Rn-1):
            for j in range(Sn): p,r=i*Sn+j,i*Sn+(j+1)%Sn; f_+=[(p,r,p+Sn),(r,r+Sn,p+Sn)]
        f_+=[(m,(j+1)%Sn,j) for j in range(Sn)]+[(m+1,(Rn-1)*Sn+j,(Rn-1)*Sn+(j+1)%Sn) for j in range(Sn)]; F.append(a(f_)+n); n+=m+2
        tt.append(np.r_[np.repeat(q,Sn),0,e]); xx.append(np.r_[np.tile(x,Rn),0,0]); yy.append(np.r_[np.tile(y,Rn),0,0]); TT.append(np.vstack([np.repeat(T,Sn,0),T[:1],T[-1:]])); to.append(np.full(m+2,tone)); NN.append(np.vstack([np.repeat(N,Sn,0),N[:1],N[-1:]])); ux.append(np.r_[np.tile(x*w0*500+ox+500,Rn),ox+500,ox+500])
    return np.vstack(V),np.vstack(F),np.concatenate(tt),np.concatenate(xx),np.concatenate(yy),np.vstack(TT),np.concatenate(to),np.concatenate(ux),np.vstack(NN)
def path(az,zr,ze,d,g,whorl=False,sweep=0.,flick=0.,wave=0.,n=9,sink=0.):
    """from its root along the form, then free: flick = metres its end turns out (or in), sweep = how far it goes round (radians)"""
    z=np.linspace(zr,ze,n); t=np.linspace(0,1,n); A=az+sweep*t**1.4; P=env(A,z,d*(1-.35*t)+(WS*ss(1.475,1.560,z) if whorl else 0)+sink*(1-ss(0,.34,t))); out=np.stack([np.sin(A),np.cos(A),0*A],1); sd=np.stack([np.cos(A),-np.sin(A),0*A],1)
    P=P+out*(flick*ss(.55,1,t)**1.3)[:,None]+sd*(wave*np.sin(t*np.pi*1.35+g.uniform(-.4,.4))*t)[:,None]
    if flick>0: P[:,2]+=flick*.45*ss(.7,1,t)
    if whorl:
        w=a([WH[0],WH[1]-0*Y0]); d=d+WS; q=env(a([az]),a([zr]),d)[0]; k=np.linspace(0,1,5)[:-1]; m=w[None]*(1-k)[:,None]+q[:2][None]*k[:,None]; r=np.hypot(m[:,0],m[:,1]-Y0); b=np.arctan2(m[:,0],m[:,1]-Y0); zz=np.linspace(1.23,1.632,400); e=env(np.repeat(b[:,None],400,1),np.repeat(zz[None],len(b),0),d); rr=np.hypot(e[...,0],e[...,1]-Y0); up=zz>1.44
        H=a([np.interp(-r[i],-rr[i][up],zz[up]) for i in range(len(b))]); sw=.5*(1-k)*0; P=np.vstack([np.c_[m,H-.0],P])
    return P
def cap():
    """the combed crown: one calm surface from the whorl down to where the locks part; hair lies on it in a slight spiral"""
    na,nz=72,26; k=np.linspace(0,1,nz); V=[];TT=[]; w=WH; zb=np.linspace(1.632,1.23,300)
    az=np.linspace(-np.pi,np.pi,na,endpoint=False)
    low=lambda A: 1.452+.055*ss(.35,-.7,np.cos(A))+.010*np.sin(A*5+1)+.007*np.sin(A*9)      # its lower edge, hidden under the locks
    for i,kk in enumerate(k):
        A=az+.42*(1-kk)**1.5; L_=low(A); z=L_+(1.632-L_)*np.cos(kk*np.pi/2)**1.15; dd=.0085+.024*ss(.74,1.,kk); e=env(A,z,dd); m=e[:,:2]+(w-a([0,Y0]))[None]*(1-ss(0,.7,kk)); H=z
        if kk<.7:
            b=np.arctan2(m[:,0],m[:,1]-Y0); r=np.hypot(m[:,0],m[:,1]-Y0); q=env(np.repeat(b[:,None],300,1),np.repeat(zb[None],na,0),dd); rr=np.hypot(q[...,0],q[...,1]-Y0); up=zb>1.44; H=np.array([np.interp(r[j],np.maximum.accumulate(rr[j][up]),zb[up]) for j in range(na)])      # (the dent of the ear cups made it fold back there: a hole beside each cup)
        V.append(np.c_[m,H])
    # under its edge it turns in to her head and runs on down it as short hair, behind the ears to the nape: the gap between crown and head showed through her when the locks at the ear blew back
    import os; f=np.load(os.path.join(os.path.dirname(os.path.abspath(__file__)),'skull.npz')); sk=RegularGridInterpolator((f['z'],np.r_[f['a'],np.pi]),np.c_[f['R'],f['R'][:,:1]],bounds_error=False,fill_value=.06); wr=lambda A:(A+np.pi)%(2*np.pi)-np.pi
    A=az; L_=low(A); re=np.hypot(V[-1][:,0],V[-1][:,1]); on=lambda A,z,d: (lambda r: np.c_[r*np.sin(A),r*np.cos(A),z])(np.minimum(sk(np.c_[z,wr(A)])+d,re-.004)); ze=np.minimum(np.interp(np.cos(A),[-1,-.72,-.5,-.25,0,.3,1],[1.560,1.540,1.470,1.415,1.385,1.350,1.335]),L_-.003)
    V=V+[on(A,ze+(L_-.002-ze)*u,.004) for u in (1.,.67,.33,0)]+[on(A,ze-.006,-.010)]; nz+=5; k=np.r_[k,[0.]*5]
    V=np.array(V); T=nm(np.gradient(V,axis=0)); F=[(i*na+j,(i+1)*na+j,i*na+(j+1)%na) for i in range(nz-1) for j in range(na)]+[(i*na+(j+1)%na,(i+1)*na+j,(i+1)*na+(j+1)%na) for i in range(nz-1) for j in range(na)]; return V.reshape(-1,3),T.reshape(-1,3),np.array(F),np.repeat(k,na),np.tile(np.arange(na)/na,nz)
def front(x,z,d=0.):
    """the form seen from the front: depth at the place x, z"""
    ex=np.interp(z,EZ,EX)-d; ef=np.interp(z,EZ,EF)-d; return Y0-ef*np.sqrt(np.clip(1-(x/ex)**2,.0,1))
def fringe(x0,z0,x1,z1,d=.004,bow=.0,n=8):
    t=np.linspace(0,1,n); x=x0+(x1-x0)*t**1.25+bow*np.sin(np.pi*t); z=z0+(z1-z0)*t**(.92); return np.stack([x,front(x,z,d*(1-.4*t)),z],1)
CURL=a([[-.006,.058,1.600],[-.016,.053,1.632],[-.023,.049,1.660],[-.022,.046,1.688],[-.012,.046,1.716],[.006,.049,1.741],[.030,.053,1.757],[.056,.057,1.754],[.074,.061,1.734],[.078,.064,1.708],[.066,.066,1.690]])
def grow(seed=7,**K):
    g=np.random.default_rng(seed); LK=[]; D=np.pi/180
    def one(az,zr,ze,d,w,whorl=False,kind=2,sweep=0.,flick=0.,wave=0.,tone=0.,tw=0.,th=.40,**k): LK.append(Lock(P=path(az*D,zr,ze,d,g,whorl,sweep=sweep,flick=flick,wave=wave,sink=.026 if kind==4 and not whorl else 0.),w=w*(BIG if kind!=6 else 1.08),th=th,kind=kind,tone=tone,tw=tw,az=az*D,**k))
    def row(az0,az1,n,zr,ze,d,w,whorl=False,kind=0,fl=(-.006,.016),tone=0.,wv=.008,sw=.16,lean=0.,zv=.014,vee=0.):
        br=np.tile([1.32,.72,1.1,.62,1.22,.85],3)[:n]; br=br[g.permutation(n)] if n>6 else br; br=br/br.sum()*(az1-az0); c=az0+np.cumsum(br)-br/2      # broad and narrow in turn
        for i in range(n):
            b=br[i]/((az1-az0)/n); zz=ze+g.uniform(-zv,zv)-(b-1)*.028+vee*(abs(c[i])/90)**1.4; one(c[i]+g.normal(0,2),zr+g.uniform(-.008,.008),zz,d+g.uniform(-.003,.004),w*b**.8,whorl,kind,sweep=lean+np.sign(-c[i])*g.uniform(0,.6)*sw+g.normal(0,.07),flick=g.uniform(*fl),wave=g.normal(0,wv),tone=tone+g.normal(0,.10),tw=g.normal(0,.45))
    row(-94,94,9,1.420,1.236,.046,.062,kind=1,fl=(-.004,.012),tone=-.16,lean=.06,wv=.010,vee=.040)      # against her neck, ends in a soft V
    row(-106,106,9,1.505,1.262,.021,.074,kind=2,fl=(-.006,.024),tone=-.10,lean=.14,wv=.014,sw=.24,zv=.020)
    # the outer hanks, set one by one: angle, how low, width, sweep round, turned out at the end, S
    for az,ze,w,sw,fl,wv,tn in ((-112,1.342,.050,.10,.020,.006,.02),(-92,1.300,.084,.22,.010,-.012,.06),(-60,1.326,.060,.30,.026,.010,-.04),(-38,1.284,.092,.10,.002,.014,.05),(-12,1.318,.064,-.26,.020,-.012,.10),(8,1.276,.088,.18,.000,.016,-.02),(36,1.308,.070,.28,.024,-.010,.06),(56,1.288,.082,-.12,.006,.012,.0),(82,1.330,.058,-.24,.028,-.008,.09),(100,1.302,.076,-.14,.010,.010,-.03),(116,1.350,.046,-.06,.022,.0,.04)):
        one(az,1.556+g.uniform(-.01,.01),ze,.001+g.uniform(-.004,.004),w,True,3,sweep=sw,flick=fl,wave=wv,tone=tn,tw=g.normal(0,.5),th=.36 if w>.07 else .46)
    for az,zr,ze,sw,fl,w,wv in ((-76,1.515,1.306,.42,.030,.030,.012),(-24,1.530,1.290,-.40,.016,.028,-.014),(22,1.525,1.300,.46,.030,.026,.014),(68,1.510,1.296,-.36,.026,.030,-.012)): one(az,zr,ze,-.003,w,False,4,sweep=sw,flick=fl,wave=wv,tone=.12,th=.50,root=.22)      # slim ones that cross the others
    # three that break the outline: they lift off the round of her head and turn out
    for az,zr,ze,sw,fl,w,wv in ((-54,1.560,1.352,-.22,.040,.042,.010),(40,1.555,1.330,.26,.042,.046,-.010),(8,1.560,1.372,-.30,.030,.036,.012)): one(az,zr,ze,-.007,w,True,4,sweep=sw,flick=fl,wave=wv,tone=.06,th=.50,tw=.3)
    row(124,236,7,1.578,1.552,.004,.066,True,5,(0,0),.02,.002,.0,.0,.004)      # from the whorl forward, their ends under the band
    # fringe: long pointed locks from one parting on her right, swept across her brow
    for x0,z0,x1,z1,w,bw,tn,d in ((-.074,1.560,-.122,1.428,.044,-.012,-.06,.004),(-.066,1.570,-.096,1.476,.040,-.010,.05,.001),(-.056,1.574,-.052,1.496,.044,.004,.0,.004),(-.048,1.576,-.006,1.490,.052,.012,.06,.0),(-.034,1.576,.034,1.496,.054,.017,-.03,.004),(-.014,1.576,.084,1.498,.054,.020,.05,.001),(.012,1.574,.124,1.466,.052,.020,.0,.004),(-.024,1.578,.058,1.506,.026,.016,.14,-.003),(.034,1.570,.128,1.444,.040,.016,-.05,.007),
        (-.070,1.572,-.074,1.506,.050,.0,-.22,.012),(-.030,1.576,-.010,1.506,.060,.008,-.22,.012),(.010,1.576,.046,1.502,.060,.010,-.22,.012),(.050,1.572,.100,1.500,.054,.010,-.22,.012)):      # the last four lie beneath and close the gaps
        LK.append(Lock(P=fringe(x0,z0,x1,z1,d,bw,10),w=w,th=.34,kind=6,tone=tn,tw=0.,root=.8))
    for s_,z1,w,tn,x0 in ((1,1.356,.034,-.04,.088),(-1,1.362,.034,.02,-.086),(-1,1.404,.022,.10,-.080),(1,1.392,.022,.12,.096)): LK.append(Lock(P=fringe(x0,1.545,s_*.132,z1,.006,.012*s_,10),w=w,th=.36,kind=6,tone=tn))
    # the temples: between the band and the ear cups her head must not show
    for az,zr,ze,w,sw,d in ((-124,1.540,1.398,.046,.10,.003),(-140,1.548,1.432,.042,.08,.001),(126,1.540,1.402,.046,-.10,.003),(143,1.548,1.436,.040,-.08,.001)): one(az,zr,ze,d,w,False,6,sweep=sw,flick=-.002,tone=-.05,th=.36)
    # the hair round the foot of the curl is gathered up into it
    cv=cap()[0]; foot=cr(CURL,60)
    for f,r,up,w in ((.3,.062,12,.030),(1.35,.054,16,.026),(2.5,.066,11,.032),(3.5,.056,17,.026),(4.4,.064,13,.030),(5.4,.055,15,.026)):
        r*=1.25*FOOT; w*=1.12*FOOT; q=foot[4,:2]+r*a([np.cos(f),np.sin(f)]); m=foot[4,:2]+.45*r*a([np.cos(f+.25),np.sin(f+.25)]); h=lambda xy: cv[np.argmin(np.where(cv[:,2]>1.50,np.linalg.norm(cv[:,:2]-xy,axis=1),9))][2]; o=a([np.cos(f+.5),np.sin(f+.5),0])
        LK.append(Lock(P=np.vstack([np.r_[q,h(q)-.012],np.r_[m,h(m)+.004],foot[6]+o*.017*CK,foot[up]+o*.008*CK]),w=w,th=.5,kind=8,tone=g.normal(0,.03),root=.3))
    LK.append(Lock(P=CURL,w=.05,th=.72,kind=7,tone=0.,root=.95))
    return LK,g
def along(L,k,root,mid,tip):
    """dark at the root, a little sun-bleached at the end; what is gathered into the curl, and what breaks the outline, stays as dark as its neighbours"""
    e=.0 if L.kind==8 else .35 if L.kind==4 else 1.; c=root*(1-ss(0,.35,k))+mid*ss(0,.35,k); return c*(1-e*ss(.45,1,k))+tip*e*ss(.45,1,k)
def pack(LK,g,out):
    V=[];F=[];C=[];n=0; root,mid,tip=[a(c) for c in ((.0190,.0095,.0062),(.040,.0205,.0135),(.066,.0355,.0235))]; ch=[]
    for L in LK:
        v,f,t,x,y,T,tn,ux,_=body(L,g); P=cr(L.P,9); k=np.clip(t,0,1)[:,None]; c=along(L,k,root,mid,tip); c=c*(1+L.tone+tn)[:,None]*(1-.35*(y<0))[:,None]*(1-.18*np.abs(x)**2)[:,None]; V.append(v); F.append(f+n); C.append(c); n+=len(v); ch.append(P)
    v,t,f,k,u=cap(); c=root*(1-ss(0,.5,k))[:,None]+mid*ss(0,.5,k)[:,None]; V.append(v); F.append(f+n); C.append(c*1.02); n+=len(v)
    V,F,C=np.vstack(V),np.vstack(F),np.vstack(C); np.savez(out,V=V,T=F,C=np.clip(C,0,1),chains=a(ch)); print('locks',len(LK),'points',len(V),'triangles',len(F)); return V,F,C
def export(LK,g0,out):
    """the raw file the game's builder script reads (tools/girl_hair_build.gd): Godot's axes, every point with its joints"""
    import json,struct; global R,S; g3=lambda v:np.stack([-v[...,0],v[...,2],v[...,1]],-1); root,mid,tip=[a(c) for c in ((.0190,.0095,.0062),(.040,.0205,.0135),(.066,.0355,.0235))]; meshes=[]; js=[]
    for i,L in enumerate(LK):
        P=cr(L.P,65); t0=FREE[L.kind]; q=np.linspace(t0,1,NJ+1)*64; J=np.stack([np.interp(q,np.arange(65),P[:,k]) for k in range(3)],1); js.append(dict(kind=L.kind,stiff=STIFF[L.kind],w=round(float(L.w),4),j=[[round(float(x),5) for x in v] for v in g3(J)]))
    for lod,(r,s,most) in enumerate(((15,8,9),(8,6,2),(6,5,1))):
        R,S=r,s; A=dict(V=[],N=[],F=[],C=[],T=[],U=[],U2=[],B=[],W=[]); n=0; rg=np.random.default_rng(11)
        def put(v,f,c,tg,u,u2,b,w,outw=None,y=None):
            nonlocal n
            fn=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]); nn=np.zeros_like(v); [np.add.at(nn,f[:,k],fn) for k in range(3)]; nn=nm(nn); 
            if (nn*(v-v.mean(0))).sum()<0: nn=-nn; f=f[:,[0,2,1]]
            if outw is not None: k=(SMOOTH*ss(-.35,.15,y))[:,None]; nn=nm(nn*(1-k)+outw*k)      # one broad band of light over a hank instead of a dark seam at every strand
            for k,x in zip('VNFCTUUBW',(v,nn,f+n,c,tg,u,u2,b,w)): pass
            A['V'].append(v);A['N'].append(nn);A['F'].append(f+n);A['C'].append(c);A['T'].append(tg);A['U'].append(u);A['U2'].append(u2);A['B'].append(b);A['W'].append(w); n+=len(v)
        for i,L in enumerate(LK):
            v,f,t,x,y,tg,tn,ux,no=body(L,np.random.default_rng(100+i),most); tt=np.clip(t,0,1); k=tt[:,None]; c=along(L,k,root,mid,tip); c=c*(1+L.tone+tn)[:,None]*(1-.08*np.abs(x)**2)[:,None]
            u=np.clip((tt-FREE[L.kind])/(1-FREE[L.kind])*NJ,-1,NJ)-.5; lo=np.floor(u); fr=u-lo; b0=np.where(lo<0,0,1+i*NJ+np.clip(lo,0,NJ-1)); b1=np.where(lo+1<0,0,1+i*NJ+np.clip(lo+1,0,NJ-1)); w1=np.where(lo+1<0,0,fr); cc=np.random.default_rng(300+i).uniform(0,1,2)
            put(v,f,c,tg,np.c_[ux+37.*i,tt],np.tile([cc[0],1. if L.kind==6 else 0.],(len(v),1)),np.c_[b0,b1,0*b0,0*b0].astype(int),np.c_[1-w1,w1,0*w1,0*w1],no,y)
        v,t,f,k,u=cap(); c=root*(1-ss(0,.5,k))[:,None]+mid*ss(0,.5,k)[:,None]; put(v,f,c,t,np.c_[u*620.,k*.30],np.tile([.5,0.],(len(v),1)),np.zeros((len(v),4),int),np.tile([1.,0,0,0],(len(v),1)))
        M={k:np.concatenate(x) for k,x in A.items()}; M['V'],M['N'],M['T']=g3(M['V']),g3(M['N']),g3(M['T']); M['F']=M['F'] if True else 0; meshes.append(M); print('lod',lod,'points',len(M['V']),'triangles',len(M['F']))
    head=[dict(n=len(M['V']),t=len(M['F'])) for M in meshes]; j=json.dumps(dict(meshes=head,locks=js)).encode(); f=open(out,'wb'); f.write(struct.pack('<I',len(j))+j)
    for M in meshes:
        f.write(M['V'].astype('<f4').tobytes()+M['N'].astype('<f4').tobytes()+np.c_[M['T'],np.ones(len(M['V']))].astype('<f4').tobytes()+np.c_[np.sqrt(np.clip(M['C'],0,1)),np.ones(len(M['V']))].astype('<f4').tobytes()+M['U'].astype('<f4').tobytes()+M['U2'].astype('<f4').tobytes()+M['B'].astype('<i4').tobytes()+M['W'].astype('<f4').tobytes()+M['F'].astype('<i4').tobytes())
    f.close()
if __name__=='__main__':
    LK,g=grow(); pack(LK,g,sys.argv[1])
    if len(sys.argv)>2: export(LK,g,sys.argv[2])
