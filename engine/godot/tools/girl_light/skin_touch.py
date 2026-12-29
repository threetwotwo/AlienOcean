# FINISHING TOUCHES ON HER FACE'S PAINT (29 Dec 2026, Gary: "any more finishing touches for some areas of the skin to bring the score higher", "paint"). Called by skin_paint.py, before the coat is grown on it.
# Her head is a sculpture, its paint was laid over it later, and in four places the paint does not do what the sculpture says:
#  shade    the artist's soft shade (nose, chin, hairline, corners of the mouth) is grey: on living skin shade is red brown, because the light in it has been through blood.
#  freckles were smeared sideways over the cheeks and are the same left and right. Taken out, and grown anew where the artist had them: round, of every size, a little different on each side.
#  lips     the colour is a third narrower than the sculpted lips, so her mouth ran on as a dark slit in plain skin. The colour now follows the ridge of the sculpture and thins out towards the corners.
#  brows    one flat brown: hairs, laid the way brow hairs lie.
# The shape is not touched. face(...) takes and gives linear colour per dot of the sheet.
import numpy as np, cv2
from scipy import ndimage as nd
from scipy.spatial import cKDTree
from skin_coat import noise, warp
W=np.array([.2126,.7152,.0722]); ss=lambda v,a,b:np.clip((v-a)/(b-a),0,1)**2*(3-2*np.clip((v-a)/(b-a),0,1))
WARM=np.array([.60,1.06,1.22])       # what shade on skin takes out of red, green, blue
MELANIN=np.array([.88,1.12,1.18])     # a freckle
LIP=np.array([.055,.430,.270])       # a child's lip against her skin

def front(P,I,x0,x1,y0,y1,q):        # her face seen from before: how far away the nearest skin is, and which way it looks up, on a grid of q metres
    import numba as nb
    @nb.njit
    def go(X,Z,N,I,w,h):
        zb=np.full((h,w),1e9); ny=np.zeros((h,w))
        for t in range(len(I)):
            a,c,d=X[I[t,0]],X[I[t,1]],X[I[t,2]]; den=(c[1]-d[1])*(a[0]-d[0])+(d[0]-c[0])*(a[1]-d[1])
            if abs(den)<1e-12: continue
            for y in range(max(int(np.floor(min(a[1],c[1],d[1]))),0),min(int(np.ceil(max(a[1],c[1],d[1]))),h-1)+1):
                for x in range(max(int(np.floor(min(a[0],c[0],d[0]))),0),min(int(np.ceil(max(a[0],c[0],d[0]))),w-1)+1):
                    u=((c[1]-d[1])*(x-d[0])+(d[0]-c[0])*(y-d[1]))/den; v=((d[1]-a[1])*(x-d[0])+(a[0]-d[0])*(y-d[1]))/den; k=1-u-v
                    if min(u,v,k)<-1e-6: continue
                    z=u*Z[I[t,0]]+v*Z[I[t,1]]+k*Z[I[t,2]]
                    if z<zb[y,x]: zb[y,x]=z; ny[y,x]=u*N[I[t,0]]+v*N[I[t,1]]+k*N[I[t,2]]
        return zb,ny
    n=np.cross(P[I[:,1]]-P[I[:,0]],P[I[:,2]]-P[I[:,0]]); return go,(x1-x0)/q,(y1-y0)/q

def lips(p,lin,P,N,I,skin,K):
    x0,x1,y0,y1,q=-.045,.045,1.300,1.362,.0001; go,w,h=front(P,I,x0,x1,y0,y1,q); w,h=int(w),int(h); X=np.stack([(P[:,0]-x0)/q,(y1-P[:,1])/q],1); zb,ny=go(X,P[:,2],N[:,1],I.astype(np.int64),w,h)
    # where her lips meet: seen from before the upper lip's underside looks down and the next dot, the lower lip, looks up
    sx=[];sy=[]
    for c in range(w):
        r=np.where((ny[:-1,c]<-.05)&(ny[1:,c]>.25))[0]; r=r[(r>150)&(r<330)]
        if len(r): sx.append(c); sy.append(r[np.argmax(ny[r+1,c]-ny[r,c])])
    sx=np.array(sx); sy=nd.median_filter(np.array(sy,float),15); lo,hi=sx.min(),sx.max(); cx=x0+(lo+hi)/2*q; half=(hi-lo)/2*q
    seal=lambda x:y1-np.interp((x-x0)/q,sx,sy)*q
    on=np.where((np.abs(p[:,0]-cx)<half+.004)&(p[:,1]>y0)&(p[:,1]<y1-.001)&(p[:,2]<-.12))[0]; a=p[on]; u=np.abs(a[:,0]-cx)/half; g=np.stack([(y1-a[:,1])/q,(a[:,0]-x0)/q])
    dz=a[:,2]-nd.map_coordinates(np.where(zb>1e8,0,zb),g,order=1,mode='nearest'); s=seal(a[:,0]); lip_=((a[:,1]<s+.0004)&(a[:,1]>s-.0042)).astype(float); vis=1-ss(dz,.0010+.0028*lip_,.0034+.0030*lip_)      # the lower lip runs in under the upper one: its edge there is lip too, not the dark of the mouth
    up=y1-np.interp(u,[0,.27,.50,.72,.90,1.02],[93,93,136,184,226,249])*q; dn=y1-np.interp(u,[0,.20,.42,.60,.75,.90,1.02],[437,430,404,366,325,283,251])*q      # the ridges, read off the sculpture
    y=a[:,1]; e=.0002*noise(a,.003,7)
    above=(y>s); hi_=np.clip((y-s+e)/np.maximum(up-s,.0008),0,2); lo_=np.clip((s-y+e)/np.maximum(s-dn,.0008),0,2)      # strongest where they meet, thinning out to the ridge above and nearly to the rim below: a child's lips, never painted ones
    m=np.where(above,(1-.97*ss(hi_,.06,.92))*.86,(1-ss(lo_,.42,1.42))*.94)*(1-.45*ss(u,.55,1.0)); 
    tone=np.where(above,1.12,.94)*(1+.10*noise(a*[1,.18,.18],.0011,21)+.08*noise(a,.004,22)); tone=tone*(1-.16*g2(np.hypot((a[:,0]-cx)/.011,(y-(s+dn)/2)/.0040)))      # fine lines from the seal outwards; the lower lip's middle a little lighter
    ring=(skin[on]>.9)&(vis>.9)&(m<.01)&(np.abs(y-1.318)<.012); own=np.median(lin[on][ring],0) if ring.sum()>50 else np.median(lin[on],0)
    d=np.abs(y-s); od=LIP*(m*tone*K['lip'])[:,None]+np.array([.55,1.15,1.05])*(np.exp(-(d/.00055)**2)*(1-.35*ss(u,.8,1.))*K['seal'])[:,None]+np.array([.16,.42,.42])*(np.exp(-(d/.0020)**2)*np.where(above,1.,.45)*ss(1.04-u,0,.25))[:,None]
    cov=vis*np.maximum(ss(up-y,-.0012,.0010)*ss(y-dn,-.0046,-.0014),ss(.0040-d,0,.0015))*ss(1.05-u,0,.06); new=own*np.exp(-od); lin=lin.copy(); lin[on]=lin[on]*(1-cov[:,None])+new*cov[:,None]
    print('lips: %.0f mm wide, colour over %d dots'%(2e3*half,(cov>.5).sum())); keep=np.zeros(len(p)); keep[on]=np.maximum(m,np.exp(-(d/.003)**2))*vis; return lin,keep
g2=lambda v:np.exp(-v*v)

def shade(lin,skin,ref,k):
    od=-np.log(np.maximum(lin,1e-4)/ref); o=(od@np.array([.3,.5,.2])); grey=ss(od[:,0]/np.maximum(od[:,1],1e-3),.42,.72); w=k*grey*ss(o,.015,.07)*(1-ss(o,1.1,1.7))*skin
    new=o[:,None]*WARM*.92; return ref*np.exp(-(od*(1-w[:,None])+new*w[:,None])),w

def freckles(p,n,lin,ok,S,i_,eyes,K,rng):
    im=np.zeros((S,S,3),np.float32); im[ok]=lin**(1/2.2); im=im[i_[0],i_[1]]; med=np.stack([cv2.medianBlur((im[...,c]*255+.5).astype(np.uint8),25) for c in range(3)],-1).astype(np.float32)/255; med=cv2.GaussianBlur(med,(0,0),3.); a=np.abs(p[:,0])
    e=np.min([np.linalg.norm((p-q)*[.8,1.15,1],axis=1) for q in eyes],0)
    zone=ss(-.095-p[:,2],0,.012)*ss(p[:,1],1.345,1.356)*ss(1.462-p[:,1],0,.010)*ss(e,.030,.035)*(1-ss(.021-a,0,.004)*ss(1.383-p[:,1],0,.004))*(1-ss(.030-a,0,.004)*ss(1.372-p[:,1],0,.004))
    was=lin**(1/2.2); bg=med[ok]; dark=1-(was@W)/np.maximum(bg@W,1e-3); spot=np.zeros((S,S),np.float32); spot[ok]=dark*zone; lb,k=nd.label(spot>.035); f=lb[ok]; cnt=np.bincount(f,minlength=k+1); lin=(was*(1-zone[:,None])+bg*zone[:,None])**2.2
    big=np.where((cnt>=5)&(np.arange(k+1)>0))[0]; C=np.stack([np.bincount(f,p[:,c],k+1)/np.maximum(cnt,1) for c in range(3)],1)[big]; D=(np.bincount(f,dark,k+1)/np.maximum(cnt,1))[big]; A=cnt[big]*.137
    long=[]
    for b_ in big[A>.8]: q=p[f==b_]; s=np.linalg.svd(q-q.mean(0),full_matrices=False)[1]/np.sqrt(len(q)); long.append(s[0]/max(s[1],1e-6))
    print('freckles found',len(big),'as long as wide x',np.round(np.percentile(long,[50,90]),2))
    # the artist's own places, each side a little its own; then small ones between, thick over the bridge of the nose and the tops of the cheeks where the sun gets to
    keep=rng.random(len(C))<np.where(C[:,0]>0,.80,.92); C=C[keep]; D=D[keep]; A=A[keep]; C=C+rng.normal(0,1,C.shape)*np.where(C[:,:1]>0,.0024,.0010); R=np.clip(np.sqrt(A/np.pi)*1e-3*.92,.0005,.0014)*rng.uniform(.8,1.2,len(C)); H=np.clip(D*3.2,.18,.55)
    cand=np.where((zone>.6)&(n[:,2]<-.1))[0]; q=p[cand]; dens=1.0*g2((q[:,1]-1.412)/.015)*g2(np.maximum(np.abs(q[:,0])-.030,0)/.024)+.55*g2((q[:,1]-1.428)/.011)*g2(q[:,0]/.016)+.10*g2((q[:,1]-1.385)/.02)*g2(np.maximum(np.abs(q[:,0])-.03,0)/.03)
    patch=np.clip(.5+1.1*noise(q,.013,77),0,1.4); w=dens*patch; m=int(K['many']); t=rng.choice(len(cand),m,p=w/w.sum(),replace=False); C=np.r_[C,q[t]]; r=np.exp(rng.normal(np.log(.00062),.34,m)).clip(.00036,.0014); R=np.r_[R,r]; H=np.r_[H,rng.uniform(.10,.34,m)]
    fr=np.where((zone>0)|((p[:,2]<-.09)&(p[:,1]>1.34)&(p[:,1]<1.47)))[0]; tr=cKDTree(p[fr]); od=np.zeros(len(p)); wob=noise(p[fr],.0011,31)*.30+noise(p[fr],.0005,32)*.12
    low=ss(np.abs(C[:,0]),.034,.060)*ss(1.392-C[:,1],0,.012); H=H*rng.uniform(.45,1.12,len(H))*(1-.55*ss(R,.0008,.0013)*ss(np.abs(C[:,0]),.03,.05)); go_=low<.5; C,R,H=C[go_],R[go_],H[go_]      # they thin out from her nose over the cheekbones; single ones low on a cheek read as spots
    j,snap=tr.query(C); C=p[fr][snap]      # onto the skin
    for c,r_,h_ in zip(C,R,H):
        z=np.array(tr.query_ball_point(c,r_*2.2),int); v=np.linalg.norm(p[fr[z]]-c,axis=1)/r_*(1+wob[z]); g_=h_*(1-ss(v,.10,1.65)); od[fr[z]]=np.maximum(od[fr[z]],g_)+.35*np.minimum(od[fr[z]],g_)
    print('freckles laid',len(C),'mean size mm',(R.mean()*2e3).round(2)); return lin*np.exp(-od[:,None]*MELANIN*K['freckle']),od

def blush(p,n,lin,skin,k,z):
    """where blood stands and where it does not: the apples of her cheeks most, with an edge the skin breaks up; from there it runs thinly into nose, chin and ears; her forehead is the palest place, under the cheek and along the jaw she is cooler and deeper.
    k = the blush, z = the zones of the face. Two judges on the first try (one even pink patch from eye to jaw): "a red patch on one peach"."""
    a=np.abs(p[:,0]); q3=np.stack([a,p[:,1],p[:,2]],1); w=warp(warp(q3,.024,.0050,61),.0085,.0021,63); D=lambda x,y,z_,k_=(1,1,1):np.linalg.norm((w-[x,y,z_])*k_,axis=1); mot=.55*noise(warp(p,.012,.004,64),.0075,65)+.45*noise(p,.0032,66)
    d=np.stack([(w[:,0]-.066)*np.where(w[:,0]>.066,.74,.95),(w[:,1]-1.392-(w[:,0]-.066)*.30)*1.18],1); r=np.linalg.norm(d,axis=1); b=(.62*g2(r/.0205)+.38*g2(r/.041))*ss(-p[:,2],.045,.105)*(1+.20*mot)
    thin=.50*g2(D(0,1.390,-.206)/.015)+.22*g2(D(.019,1.381,-.180)/.010)+.34*g2(D(0,1.290,-.172,(.8,1,1))/.017)+.70*ss(a,.096,.106)*ss(p[:,1],1.37,1.39)*ss(1.47-p[:,1],0,.02)+.16*g2(D(.034,1.468,-.17,(.7,1,1))/.012)
    pale=ss(p[:,1],1.448,1.480)*ss(-p[:,2],.06,.12); jaw=ss(a,.030,.062)*g2((p[:,1]-1.322+.10*(a-.05))/.020)*ss(-p[:,2],.0,.07)+.8*ss(1.286-p[:,1],0,.018)
    od=(b*k+z*(.42*thin*(1+.25*mot)+.05*mot-.16*pale))[:,None]*np.array([.015,.330,.200])+(z*jaw*(1+.2*mot))[:,None]*np.array([.115,.120,.075])-(z*pale)[:,None]*np.array([.030,.030,.045])
    return lin*np.exp(-od*skin[:,None])

def brows(p,lin,q,K):      # hairs: at her nose they stand up, over the eye they lie outwards, at the end they come down
    a=p[q]; s=np.sign(a[:,0]); x=np.abs(a[:,0]); t=np.clip((x-.027)/.070,0,1); th=np.interp(t,[0,.14,.35,.7,1.],[1.20,.72,.28,.02,-.42]); d=np.stack([np.cos(th),np.sin(th)],1); u=x*d[:,0]+a[:,1]*d[:,1]; v=-x*d[:,1]+a[:,1]*d[:,0]
    f=lambda c,l,k:noise(np.stack([v/c,u/l,s*3.+k],1).astype(np.float64),1.,int(k)); h=.70*f(.0024,.018,5)+.45*f(.0046,.022,7); mid=np.array([.054,.0245,.0145])*K['brow']      # tufts, not single hairs: her brows have few dots on the sheet, finer than this turns into wood grain
    out=lin.copy(); out[q]=mid*np.exp(.34*h)[:,None]*1.; return out

def face(p,n,c0,vc,P,N,I,ok,S,i_,eyes,skin,K,rng):
    lin=c0**2.2; near=(p[:,2]<-.12)&(p[:,1]>1.29)&(p[:,1]<1.47)&(skin>.95); ref=np.median(lin[near],0); print('her skin',ref.round(3)); hairs=(vc[:,2]>.2)&(vc[:,1]<.02)&(p[:,1]>1.460)&(p[:,1]<1.492)&(p[:,2]<-.13)&((c0@W)<.36)
    lin,w=shade(lin,np.maximum(skin,ss(c0@W,.28,.40)*(vc[:,2]<.9)*(vc[:,0]<.1)),ref,K['warm']); lin,mo=lips(p,lin,P,N,I,skin,K); lin=blush(p,n,lin,np.maximum(skin,.0),K['blush'],K['zones']); lin,od=freckles(p,n,lin,ok,S,i_,eyes,K,rng); lin=brows(p,lin,hairs,K); print('brow dots',hairs.sum()); return np.clip(lin,0,1)**(1/2.2),mo


def hand(p,n,lin,joints,tips,palm,skin,K):
    """a child's hand from life: blood stands where the skin lies thin over a joint, on the knuckles most, in the last joints least; between them the back is paler and a little cooler; the pads of the fingers are pink, not red.
    joints: [place, share, how wide in m along the finger, how wide across, the finger's own way]"""
    w=warp(p,.022,.0016,83); b=np.zeros(len(p)); back=1-ss(palm,.15,.65)
    for c,am,l,q,ax in joints:
        r=w-c; hi=(r*n).sum(1); t=r-n*hi[:,None]; u=t@ax; v=np.sqrt(np.maximum((t*t).sum(1)-u*u,0)); m=am*np.exp(-(u/l)**2-(v/q)**2)*(np.linalg.norm(r,axis=1)<.034)*(hi>0); b=np.maximum(b,m)+.35*np.minimum(b,m)
    d_t=np.min([np.linalg.norm(p-t,axis=1) for t in tips],0); pad=np.exp(-(np.maximum(d_t-.006,0)/.011)**2); near=np.min([np.linalg.norm(p-j[0],axis=1) for j in joints],0)
    pale=back*ss(near,.014,.030)*(1-pad); mot=noise(warp(p,.016,.004,87),.014,88)
    od=(b*back*(1+.12*mot)*K['knuckle']-.26*pad*K['pad'])[:,None]*np.array([.025,.300,.225])+(pale*(.10+.06*mot)*K['pale'])[:,None]*np.array([.060,-.10,-.16])
    return lin*np.exp(-od*skin[:,None]),b*back
