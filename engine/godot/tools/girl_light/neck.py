"""neck.py : her neck, made anew on the finished pieces (rest pose, builder axes). A slim neck with a nape instead of a tube as wide as the back of her head; skin instead of hair paint down to the collar, with a soft hairline;
a knitted funnel collar that stands off the neck; a pack much smaller and flatter, so that it hides less of her head from behind; and the skirt made a jacket with a knitted band. pieces(list) -> list"""
import sys,numpy as np
ss=lambda e0,e1,x: (lambda t: t*t*(3-2*t))(np.clip((np.asarray(x,float)-e0)/(e1-e0),0,1)); G=lambda x,s: np.exp(-.5*(x/s)**2)
CY=.004
def form(V):
    V=np.array(V,float); x,y,z=V.T; r=np.hypot(x,y-CY); az=np.arctan2(x,y-CY)      # 0 = straight behind
    w=ss(1.352,1.288,z)*(1-ss(.070,.090,np.where(z>1.262,r,0)))*np.where(y<-.02,1-ss(1.250,1.268,z)*ss(-.030,-.052,y),1)      # the neck only: not the jaw, not the chin
    fx=np.interp(z,[1.17,1.21,1.25,1.29,1.32],[1.00,.90,.815,.80,.90]); fb=np.interp(z,[1.17,1.21,1.25,1.285,1.32],[1.02,.96,.86,.80,.90]); ff=np.interp(z,[1.17,1.21,1.25,1.29],[1.0,.95,.90,.90])
    fy=np.where(y>CY,fb,ff); X=x*(1-w*(1-fx)); Y=CY+(y-CY)*(1-w*(1-fy)); o=np.stack([np.sin(az),np.cos(az)],1); lo=ss(1.205,1.235,z)*w
    d=.0022*(G(az-.42,.17)+G(az+.42,.17))*ss(1.335,1.30,z)-.0034*G(az,.17)*ss(1.33,1.29,z)*ss(1.215,1.25,z)      # the two cords of the nape and the hollow between them
    t=np.clip((z-1.205)/.125,0,1); a0=np.pi-.25-1.25*t; d=d+.0024*(G(az-a0,.15)+G(az+a0,.15))*ss(0,.15,t)*ss(1.0,.75,t)      # the muscle from behind her ear to the pit of the throat
    V[:,0]=X+o[:,0]*d*lo; V[:,1]=Y+o[:,1]*d*lo; return V
def paint(V0,C):
    C=np.array(C,float); x,y,z=V0.T; r=np.hypot(x,y-CY); az=np.arctan2(x,y-CY); m=(z<1.25)&(y<-.02)&(z>1.19); skin=np.median(C[m][:,:3],0); hair=np.array([.105,.043,.022]); ab=np.abs(az)
    line=1.306+.010*G(az,.16)-.006*G(ab-.42,.16)+.022*ss(.6,1.25,ab)      # a soft W at the nape, rising behind the ears
    k=ss(line+.012,line-.010,z)*ss(-.055,-.030,y)*ss(.130,.112,np.abs(x)); dark=np.linalg.norm(C[:,:3]-skin,axis=1)>.0; shade=1-.16*ss(1.262,1.236,z)*(y>-.06)-.06*ss(1.27,1.30,z)
    c=skin[None]*np.array([1.02,.97,.95])*shade[:,None]; C[:,:3]=C[:,:3]*(1-k)[:,None]+c*k[:,None]; print('neck: skin',skin.round(3)); return C
def collar(col):
    na,rib=176,44; f=np.linspace(0,2*np.pi,na,endpoint=False)      # outer wall up, over a rolled lip, down inside: (radius, height, knit)
    pr=[(.0590,1.160,.2),(.0665,1.1725,.3),(.0715,1.182,.5),(.0770,1.1795,.4),(.0822,1.1825,.7),(.0846,1.1920,1),(.0842,1.207,1),(.0826,1.222,1),(.0800,1.2345,.8),(.0764,1.2430,.5),(.0724,1.2455,.35),(.0692,1.2415,.4),(.0668,1.230,.6),(.0652,1.212,.7),(.0635,1.186,.5)]      # a turtleneck folded over: the tube, the lip of the fold, its soft belly, the round edge, down inside
    V=[];C=[]
    for i,(r,z,k) in enumerate(pr):
        kn=.0011*k*np.cos(f*rib); a,b=r+kn,(r-.004)+kn; yy=.002+b*np.cos(f); xx=a*np.sin(f); zz=z+.16*(yy-.0)*ss(1.165,1.245,z); V.append(np.c_[xx,yy,zz]); C.append(np.array(col)[None]*((1-.30*k*(np.cos(f*rib)<-.25))*(.72 if i<3 else 1. if i<10 else .60 if i<12 else .32))[:,None]*np.ones((na,1)))
    F=[(i*na+j,i*na+(j+1)%na,(i+1)*na+(j+1)%na,(i+1)*na+j) for i in range(len(pr)-1) for j in range(na)]; return np.vstack(V),F,np.vstack(C)
PK,PD,PZ=.75,.50,.862      # the pack: its size and depth against the first one (319 x 332, 175 off her back), and its middle: 240 x 250, 95 off her back (audit of 25 Dec: it hid her head from behind)
def pack(V): V=np.array(V,float); V[:,0]*=PK; V[:,2]=PZ+(V[:,2]-.875)*PK; V[:,1]=np.where(V[:,1]>.095,.095+(V[:,1]-.095)*PD,V[:,1]); return V
def nozzle(V,c,k=.66,up=.030,inw=.010):      # small, sunk into the pack's lower sides: two big ones under a round disc read as goggle eyes
    V=c+(np.asarray(V,float)-c)*[k,k*1.15,k]; V[:,2]+=up; V[:,0]-=np.sign(c[0])*inw; return V
HZ0=.717      # where the skirt ended up as a jacket: at the second of its three padded rows
def hull(V,z0,z1,n=360):
    """how far out a belt lies on her at every angle, all round and without hollows"""
    from scipy.spatial import ConvexHull
    v=V[(V[:,2]>z0)&(V[:,2]<z1)&(np.abs(V[:,0])<.26)][:,:2]; h=v[ConvexHull(v).vertices]; c=np.array([0,-.012]); f=np.linspace(0,2*np.pi,n,endpoint=False); d=np.stack([np.sin(f),np.cos(f)],1); q=h-c; e=np.roll(q,-1,0)-q; r=np.zeros(n)
    for i,(u,w) in enumerate((u,None) for u in d):
        den=u[0]*e[:,1]-u[1]*e[:,0]; t=(q[:,0]*e[:,1]-q[:,1]*e[:,0])/np.where(np.abs(den)<1e-12,1e-12,den); k=(q[:,0]*u[1]-q[:,1]*u[0])/np.where(np.abs(den)<1e-12,1e-12,den); ok=(t>0)&(k>=-1e-6)&(k<=1+1e-6); r[i]=t[ok].max()
    k=np.exp(-.5*(np.arange(-20,21)/8.)**2); k/=k.sum(); return c,np.convolve(np.r_[r[-20:],r,r[:20]],k,'valid')
def cut(p,z):
    V=np.asarray(p[1],float); F=[f for f in p[2] if V[list(f),2].min()>z]; u=np.unique(np.concatenate([np.asarray(f) for f in F])); r=np.full(len(V),-1); r[u]=np.arange(len(u)); p[1]=V[u]; p[2]=[tuple(r[list(f)]) for f in F]; p[3]=np.asarray(p[3])[u] if np.ndim(p[3])==2 and len(p[3])==len(V) else p[3]
    if len(p)>4 and np.ndim(p[4])>0 and len(p[4])==len(V): p[4]=np.asarray(p[4])[u]
    return p
def tuck(V,c,rh):
    """the last padded row comes in to the knitted band"""
    V=np.array(V,float); d=V[:,:2]-c; r=np.hypot(*d.T); a=np.arctan2(d[:,0],d[:,1])%(2*np.pi); t=np.interp(a,np.linspace(0,2*np.pi,len(rh)+1),np.r_[rh,rh[0]])+.013; k=ss(.768,HZ0,V[:,2])**1.5; V[:,:2]=c+d*(((1-k)*r+k*np.minimum(r,t))/r)[:,None]; return V
def band(c,rh,col):
    """a knitted band closes the jacket round her hips, as at her wrists: nothing gapes when she lies flat (audit, 25 Dec: the skirt was an open bell, 6 cm off her behind)"""
    na,rib=240,60; f=np.linspace(0,2*np.pi,na,endpoint=False); R=np.interp(f,np.linspace(0,2*np.pi,len(rh)+1),np.r_[rh,rh[0]]); V=[];C=[]
    pr=[(.004,.731,.3),(.0095,.7265,.6),(.0125,.719,1),(.0135,.709,1),(.0130,.698,1),(.0110,.688,.9),(.0070,.6815,.6),(.0015,.6795,.4),(-.0060,.6825,.3),(-.0160,.690,.2)]
    for i,(d,z,k) in enumerate(pr):
        r=R+d+.0012*k*np.cos(f*rib); V.append(np.c_[c[0]+r*np.sin(f),c[1]+r*np.cos(f),z+0*f]); C.append(np.array(col)[None]*((1-.30*k*(np.cos(f*rib)<-.25))*(1. if i<7 else .55))[:,None]*np.ones((na,1)))
    F=[(i*na+j,(i+1)*na+j,(i+1)*na+(j+1)%na,i*na+(j+1)%na) for i in range(len(pr)-1) for j in range(na)]; return np.vstack(V),F,np.vstack(C)
def strap(V):
    """the film's big pack hid where the straps end on her back: with the small one they stopped in mid-cloth, so they run on down and under her belt"""
    V=np.array(V,float); m=(V[:,1]>.04)&(V[:,2]<1.10); z0=V[m,2].min(); V[m,2]=1.10-(1.10-V[m,2])*(1.10-.912)/(1.10-z0); V[:,1]+=.004*m*ss(1.02,.96,V[:,2]); return V
def shade(V,C,n):
    """the first, big pack left its shadow in the cloth's paint: take it out and lay the small pack's own in its place"""
    V=np.asarray(V,float); C=np.array(C,float); f=dict(suit=([0,.08,.104,.128,.140,.152,.164,.200,.212],[.6,.58,.51,.385,.36,.73,.885,.92,1.]),jacket=([0,.08,.104,.128,.140,.152,.164,.176,.188],[.65,.65,.58,.44,.385,.495,.67,.85,1.]))[n]
    old=np.interp(np.hypot(V[:,0],V[:,2]-.875),*f); new=np.interp(np.hypot(V[:,0],V[:,2]-PZ)/PK,*f); k=1+(new/old-1)*ss(.03,.07,V[:,1]); k=np.where(k>1,np.minimum(k,np.maximum(1.,.91/np.maximum(C[:,0],1e-3))),k); C[:,:3]=np.clip(C[:,:3]*k[:,None],0,.95); return C      # never brighter than the clean cloth
def pieces(ps):
    out=[]; mid={np.sign(q.mean(0)[0]):q.mean(0) for q in (pack(p[1]) for p in ps if p[0]=='thrband')}
    c0,rh=hull(np.asarray([q for q in ps if q[0]=='suit'][0][1],float),.680,.724); knit=np.percentile(np.asarray([q for q in ps if q[0]=='collar'][0][3],float)[:,:3],70,axis=0)
    for p in ps:
        p=list(p); n=p[0]
        if n=='suit': z=np.asarray(p[1],float)[:,2]; k=np.where((z<.735)&(np.abs(np.asarray(p[1])[:,0])<.27),(1-.36*ss(.655,.698,z))/(1-.64*ss(.577,.625,z)),1.); C=np.array(p[3],float); C[:,:3]=np.clip(C[:,:3]*k[:,None],0,1); p[3]=C      # the skirt's old shadow leaves the trousers, a small one stays under the band
        if n in ('jacket','cord'): p=cut(p,HZ0); p[1]=tuck(p[1],c0,rh)
        if n in ('suit','jacket') and np.ndim(p[3])==2: p[3]=shade(p[1],p[3],n)
        if n=='strap': p[1]=strap(p[1])
        if n=='hem': p[1],p[2],p[3]=band(c0,rh,knit); p[4]=np.zeros(len(p[1]))
        if n=='skin_head': p[3]=paint(np.asarray(p[1],float),p[3]); p[1]=form(p[1])
        elif n=='collar': c=np.asarray(p[3],float); V,F,C=collar(np.percentile(c[:,:3],70,axis=0)); p[1],p[2],p[3]=V,F,C; p[4]=np.zeros(len(V))
        elif n.startswith(('pack','petal','light','thr')) and n!='throat': p[1]=pack(p[1]); p[1]=nozzle(p[1],mid[np.sign(p[1].mean(0)[0])]) if n.startswith('thr') else p[1]
        out.append(tuple(p))
    return out
if __name__=='__main__':      # neck.py WORN.pkl OUT.pkl : the dressed film model in, the same without its strands of hair and with the new neck, collar and pack out
    import pickle
    w=pieces([p for p in pickle.load(open(sys.argv[1],'rb')) if not p[0].startswith('strands')]); pickle.dump(w,open(sys.argv[2],'wb')); print(len(w),'pieces')
