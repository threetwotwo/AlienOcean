# HER PAINTED LAYER (28 Dec 2026). Every texel of skin takes the light of the brush stroke that lies on top there: one stroke = one way of looking (the skin's own normal at the stroke's middle,
# turned a few degrees) and one mix of colour. Strokes are laid on her body at rest, not on the sheets, so no seam cuts one. Out: a colour sheet and a relief sheet in place of today's: nothing more to draw.
# skin_paint.py skin|hands OUT [k=v ...]
import sys; import os; HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
import numpy as np, numba as nb, time
from glb import G
from PIL import Image
from scipy.spatial import cKDTree
from scipy import ndimage as nd
D=os.path.join(HERE,'../../assets/girl/light/')
what,out=sys.argv[1:3]; K=dict(soft=1.,tone=.55,paint=1.,body=.35,coat=1.,cloud=1.,stroke=1.,turn=9.,mix=.62,col=1.,zone=1.,L=1.,W=1.,cover=5.,seed=3,small=1.,touch=1.,warm=.85,lip=1.,seal=1.,freckle=1.,many=150,brow=1.,blush=1.,zones=1.,grain=1.,knuckle=1.,pad=1.,pale=1.)
for a in sys.argv[3:]: k,v=a.split('='); K[k]=float(v)
t0=time.time(); rng=np.random.default_rng(int(K['seed']))
m=G(D+'girl.glb').mesh('girl_%s_LOD0'%what); P=m['POSITION'].astype(float); N=m['NORMAL'].astype(float); T=m['TANGENT'].astype(float); UV=m['TEXCOORD_0'].astype(float); I=m['idx'].astype(int); C=m['COLOR_0'].astype(float)
col=np.asarray(Image.open(D+'girl_%s_color.png'%what).convert('RGB')).astype(np.float32)/255; rel=np.asarray(Image.open(D+'girl_%s_relief.png'%what).convert('RGB')).astype(np.float32)/255
S=col.shape[0]; assert rel.shape[0]==S
@nb.njit(cache=True)
def raster(uv,I,S):
    f=-np.ones((S,S),np.int32); b=np.zeros((S,S,3),np.float32)
    for t in range(len(I)):
        a,c,d=uv[I[t,0]]*S-.5,uv[I[t,1]]*S-.5,uv[I[t,2]]*S-.5
        x0=max(int(np.floor(min(a[0],c[0],d[0])))-1,0); x1=min(int(np.ceil(max(a[0],c[0],d[0])))+1,S-1); y0=max(int(np.floor(min(a[1],c[1],d[1])))-1,0); y1=min(int(np.ceil(max(a[1],c[1],d[1])))+1,S-1)
        den=(c[1]-d[1])*(a[0]-d[0])+(d[0]-c[0])*(a[1]-d[1])
        if abs(den)<1e-9: continue
        for y in range(y0,y1+1):
            for x in range(x0,x1+1):
                w0=((c[1]-d[1])*(x-d[0])+(d[0]-c[0])*(y-d[1]))/den; w1=((d[1]-a[1])*(x-d[0])+(a[0]-d[0])*(y-d[1]))/den; w2=1-w0-w1
                lo=min(w0,w1,w2)
                if lo>=-1e-4: f[y,x]=t; b[y,x,0]=w0; b[y,x,1]=w1; b[y,x,2]=w2
    return f,b
# a few triangles of a lash or a lid lie torn across half the sheet: they go first, so that the skin that has its paint there lies over them (29 Dec 2026: one of them held a patch of her upper lip)
_a=np.linalg.norm(np.cross(P[I[:,1]]-P[I[:,0]],P[I[:,2]]-P[I[:,0]]),axis=1); _u=UV[I[:,1]]-UV[I[:,0]]; _v=UV[I[:,2]]-UV[I[:,0]]; _o=np.argsort(-np.abs(_u[:,0]*_v[:,1]-_u[:,1]*_v[:,0])/np.maximum(_a,1e-10)); f,b=raster(UV,I[_o],S); ok=f>=0; f[ok]=_o[f[ok]]
i_=nd.distance_transform_edt(~ok,return_distances=False,return_indices=True)      # the rim of a chart copies its nearest texel, so no seam shows
def at(V): r=(V[I[f[ok]]]*b[ok][:,:,None]).sum(1); return r
nz=lambda v:v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-9)
p=at(P); n=nz(at(N)); tw=at(T); t=nz(tw[:,:3]-n*(tw[:,:3]*n).sum(1,keepdims=True)); bi=np.cross(n,t)*np.sign(tw[:,3:4]); vc=at(C)
c0=col[ok]; lum=c0.mean(1)
# where paint goes: smooth skin, not lips, lids, nostrils, nails, teeth, scalp
lin=c0**2.2; hue=np.stack([lin[:,0]/np.maximum(lin[:,1],1e-4),lin[:,1]/np.maximum(lin[:,2],1e-4)],1)
skin=np.clip((lum-.42)/.10,0,1)*np.clip((.86-lum)/.06,0,1)*np.clip((lin[:,0]-lin[:,2])/.12,0,1)
if what=='skin': skin*=np.clip(1-vc[:,0]*3,0,1)*np.clip(1-vc[:,2]*3,0,1)
tree=cKDTree(p[::7]); d_,j_=tree.query(p[::7],k=24,distance_upper_bound=.004); s7=skin[::7]; j_=np.where(j_==len(s7),np.arange(len(s7))[:,None],j_); sm=np.minimum(s7,s7[j_].mean(1)); _,q=tree.query(p); skin=np.minimum(skin,sm[q])
if what=='skin' and K['touch']>0:      # what the artist's paint lacks: warm shade, round freckles, lips to their corners, hairs in her brows
    import skin_touch; ey=[G(D+'girl.glb').mesh('girl_eye_%s'%q_)['POSITION'].mean(0).astype(float) for q_ in 'lr']
    c0,mo_=skin_touch.face(p,n,c0,vc,P,N,I,ok,S,i_,ey,skin,K,np.random.default_rng(11)); lin=c0.astype(np.float64)**2.2; col[ok]=c0; col=col[i_[0],i_[1]]; skin=skin*(1-.85*mo_)
# strokes: laid over the surface evenly, big ones first, small ones on top where the form is small
A=np.linalg.norm(np.cross(P[I[:,1]]-P[I[:,0]],P[I[:,2]]-P[I[:,0]]),axis=1)/2
Z=P[:,1].max()
def lay(L,W,cover,keep=None):
    a=A.copy()
    if what=='skin': cen=P[I].mean(1); a=a*(1-np.clip(C[I].mean(1)[:,2]*2,0,1))
    k=int(cover*a.sum()/(L*W)); tr=rng.choice(len(I),k,p=a/a.sum()); r=rng.random((k,2)); fl=r.sum(1)>1; r[fl]=1-r[fl]; w=np.stack([1-r.sum(1),r[:,0],r[:,1]],1)
    c=(P[I[tr]]*w[:,:,None]).sum(1); nn=nz((N[I[tr]]*w[:,:,None]).sum(1)); return c,nn,np.full(k,L)*rng.uniform(.7,1.3,k),np.full(k,W)*rng.uniform(.75,1.25,k)
def flow(c,nn):
    if what=='hands':      # along the fingers and round the ball of the hand: from wrist to tip, as the arm hangs
        sd=np.sign(c[:,0])[:,None]; d=np.repeat(np.array([[0,-1.,0]]),len(c),0); v=[]
        for s in (-1,1):
            q=P[np.sign(P[:,0])==s]; w=q-q.mean(0); u=np.linalg.svd(w[::3],full_matrices=False)[2][0]; v.append(u)
        d=np.where(sd<0,v[0],v[1])
    else:
        eyes=[np.array([.031,1.402,-.165]),np.array([-.031,1.402,-.165])] if EYES is None else EYES
        d=np.zeros_like(c)
        for e in eyes: r=c-e; q=np.linalg.norm(r,axis=1,keepdims=True); d+=np.cross(nn,r)/np.maximum(q,1e-6)*np.exp(-(q/.030)**2)*np.sign(e[0])*2.
        mth=(eyes[0]+eyes[1])/2+np.array([0,-.062,-.012]); r=c-mth; q=np.linalg.norm(r,axis=1,keepdims=True); d+=np.cross(nn,r)/np.maximum(q,1e-6)*np.exp(-(q/.034)**2)*1.2*np.where(c[:,:1]>0,1,-1)
        side=np.where(c[:,:1]>0,1.,-1.); d+=np.array([[.55,-1.,.0]])*np.hstack([side,np.ones_like(side),side])*.55      # cheeks and brow: down and outwards, as the form falls
    d=d-nn*(d*nn).sum(1,keepdims=True); d=nz(d); a=rng.normal(0,.38,len(c))[:,None]; return nz(d*np.cos(a)+np.cross(nn,d)*np.sin(a))
EYES=None
if what=='skin':
    g=G(D+'girl.glb'); EYES=[]
    for s in 'lr': e=g.mesh('girl_eye_%s'%s)['POSITION']; EYES.append(e.mean(0).astype(float))
    print('eyes',np.round(EYES,3).tolist())
sizes=[(.030,.0105,K['cover']),(.017,.0060,K['cover']*.8*K['small'])] if what=='skin' else [(.026,.0080,K['cover']),(.013,.0044,K['cover']*.8*K['small'])]
c,nn,Ls,Ws=[np.concatenate(x) for x in zip(*[lay(L*K['L'],W*K['W'],cv) for L,W,cv in sizes])]; k=len(c); first=np.zeros(k); first[int(sizes[0][2]*0+len(lay(sizes[0][0]*K['L'],sizes[0][1]*K['W'],sizes[0][2])[0])):]=1
dr=flow(c,nn); order=first*.55+rng.random(k)      # small ones mostly on top
if what=='skin':      # small strokes near eyes, nose and mouth, broad ones on brow, cheek and neck
    e=np.minimum(np.linalg.norm(c-EYES[0],axis=1),np.linalg.norm(c-EYES[1],axis=1)); mo=np.linalg.norm(c-((EYES[0]+EYES[1])/2+[0,-.045,-.015]),axis=1); near=np.minimum(np.clip((e-.016)/.022,0,1),np.clip((mo-.014)/.026,0,1)); f_=.45+.55*near; Ls*=f_; Ws*=.55+.45*near
ax=nz(rng.normal(size=(k,3))); sn=nz(nn+np.tan(np.radians(K['turn']))*rng.random((k,1))**.5*(ax-nn*(ax*nn).sum(1,keepdims=True)))
LT=np.array([0,.72,-.69]) if what=='skin' else None
def shade(nn_,c_):      # how a painter lights a head: from above and before it, once for good; the turning of the form decides, not the sun of the moment
    if what=='skin': return np.clip((nn_@LT+.25)/1.25,0,1)**1.1
    return np.clip(.5+.5*(nn_*HN[np.where(c_[:,0]<0,0,1)]).sum(1),0,1)
if what=='hands':
    import json; B_=json.load(open(D+'girl_bind.json'))['bones']; q_=lambda k_:np.array(B_[k_]['o'],float); HN=np.zeros((2,3))
    for sd in 'lr': v_=np.cross(q_('index_01_'+sd)-q_('hand_'+sd),q_('pinky_01_'+sd)-q_('hand_'+sd)); v_/=np.linalg.norm(v_); v_*=np.sign(v_[1]) if abs(v_[1])>.2 else 1; HN[0 if q_('hand_'+sd)[0]<0 else 1]=v_
val=shade(nn,c)+rng.normal(0,.035,k); val0=None; tone=rng.normal(0,1,k); sid=rng.random(k)*1000
def nearf(x):      # calm round the eyes and the mouth: no stroke cuts a lid or a lip
    if what!='skin': return np.ones(len(x))
    e=np.minimum(np.linalg.norm(x-EYES[0],axis=1),np.linalg.norm(x-EYES[1],axis=1)); mo=np.linalg.norm((x-[0,1.330,-.195])*[.75,1.,.8],axis=1); br_=np.linalg.norm((x-[0,1.470,-.175])*[1.,.8,.5],axis=1); return np.clip((br_-.016)/.022,.12,1)*np.clip((e-.026)/.016,0,1)*np.clip((mo-.013)/.012,0,1)
KT=cKDTree(c); R=(Ls.max()*.55)
@nb.njit(cache=True)
def h(x): v=np.sin(x*91.17)*4375.85; return v-np.floor(v)
@nb.njit(cache=True)
def br(x): i=np.floor(x); q=x-i; q=q*q*(3-2*q); return h(i)*(1-q)+h(i+1)*q
@nb.njit(parallel=True,cache=True)
def paint(soft,p,n,base,ptr,ids,c,nn,dr,sn,Ls,Ws,val,tone,sid):
    k=len(p); on=np.empty((k,3),np.float32); oc=np.zeros((k,3),np.float32)
    for i in nb.prange(k):
        v=n[i].copy(); a_=base[i]; t_=0.; cov=0.
        for q in range(ptr[i],ptr[i+1]):
            j=ids[q]; r=p[i]-c[j]; w=r[0]*nn[j,0]+r[1]*nn[j,1]+r[2]*nn[j,2]
            if abs(w)>.35*Ls[j] or n[i,0]*nn[j,0]+n[i,1]*nn[j,1]+n[i,2]*nn[j,2]<.45: continue
            u=r[0]*dr[j,0]+r[1]*dr[j,1]+r[2]*dr[j,2]; sx=nn[j,1]*dr[j,2]-nn[j,2]*dr[j,1]; sy=nn[j,2]*dr[j,0]-nn[j,0]*dr[j,2]; sz=nn[j,0]*dr[j,1]-nn[j,1]*dr[j,0]; s=r[0]*sx+r[1]*sy+r[2]*sz
            s=s+u*u/Ls[j]*.5*(h(sid[j])-.5)*2.      # a stroke is a small bow, never a ruler's line
            x=2*u/Ls[j]; y=2*s/Ws[j]
            if abs(x)>1.05 or abs(y)>1.05: continue
            b1=br(s/.00055+sid[j]); b2=br(s/.0016+sid[j]*3.); hair=.55*b1+.45*b2      # the brush's hairs: its ends fray, its body streaks
            end=1.-abs(x)-.34*hair*(1. if x>0 else .35); side=1.-abs(y)*(1.+.10*(br(u/.004+sid[j]*7.)-.5))
            a=min(max(end/(.10*soft),0.),1.)*min(max(side/((.14 if y>0 else .14*soft)*soft),0.),1.)*(.80+.20*hair)
            if a<=0: continue
            v[0]=v[0]*(1-a)+sn[j,0]*a; v[1]=v[1]*(1-a)+sn[j,1]*a; v[2]=v[2]*(1-a)+sn[j,2]*a; a_=a_*(1-a)+(val[j]+.10*(hair-.5))*a; t_=t_*(1-a)+tone[j]*a; cov=cov*(1-a)+a
        l=np.sqrt(v[0]**2+v[1]**2+v[2]**2)+1e-9; on[i,0]=v[0]/l; on[i,1]=v[1]/l; on[i,2]=v[2]/l; oc[i,0]=a_; oc[i,1]=t_; oc[i,2]=cov
    return on,oc
live=np.where(skin>.01)[0]; pl=p[live]; B=20000; on=np.zeros((len(live),3),np.float32); oc=np.zeros((len(live),3),np.float32); near8=cKDTree(pl)
for s in range(0,len(live),200000):
    q=slice(s,s+200000); L_=KT.query_ball_point(pl[q],R,workers=-1); ln=np.array([len(x) for x in L_]); ptr=np.concatenate([[0],np.cumsum(ln)]); ids=np.concatenate([np.array(x,int) for x in L_]) if ln.sum() else np.zeros(0,int); wh=np.repeat(np.arange(len(ln)),ln); o=np.lexsort((order[ids],wh)); ids=ids[o]
    on[q],oc[q]=paint(K['soft'],pl[q],n[live][q],shade(n[live][q],pl[q]).astype(np.float64),ptr,ids,c,nn,dr,sn,Ls,Ws,val,tone,sid)
print('strokes',k,'texels',len(live),round(time.time()-t0,1),'s')
# the light: her own fine relief stays on top of the stroke's one way of looking
r0=rel[ok]*2-1; r0=nz(r0); nl=n[live]; loc=np.stack([(on*t[live]).sum(1),(on*bi[live]).sum(1),(on*nl).sum(1)],1); wgt=(K['stroke']*K['mix']*skin[live])[:,None]
rn=r0[live].copy(); new=nz(np.stack([rn[:,0]+loc[:,0]/np.maximum(loc[:,2],.35)*wgt[:,0],rn[:,1]+loc[:,1]/np.maximum(loc[:,2],.35)*wgt[:,0],rn[:,2]],1)); r1=r0.copy(); r1[live]=new
import skin_coat as coat, json
pt=p[live]; nt=n[live]
if what=='skin': fe=coat.face(pt,nt)
else:
    B=json.load(open(D+'girl_bind.json'))['bones']; o=lambda k:np.array(B[k]['o'],float); tips=[];kn=[]
    for sd in 'lr':
        for fg in ('thumb','index','middle','ring','pinky'): a_,b_,c_=[o('%s_0%d_%s'%(fg,q,sd)) for q in (1,2,3)]; tips.append(c_+(c_-b_)*.85); kn+= [b_,c_]+([a_] if fg!='thumb' else [])
    pa=np.zeros(len(pt))
    for sd in 'lr':
        pn=np.cross(o('index_01_'+sd)-o('hand_'+sd),o('pinky_01_'+sd)-o('hand_'+sd)); pn/=np.linalg.norm(pn); s_=np.sign(pt[:,0])==np.sign(o('hand_'+sd)[0]); vm=np.sign(P[:,0])==np.sign(o('hand_'+sd)[0]); mk=np.abs(C[:,3]-.5)*2>.15; sg=np.sign((N[vm&(np.abs(C[:,3]-(.0 if C[vm,3].min()<.3 else 1.))<.35)]@pn).mean()); pa[s_]=np.clip((nt[s_]@pn)*sg*1.6+.3,0,1)
    kn=np.array(kn); tips=np.array(tips)
    dk=np.min([np.linalg.norm(pt-k,axis=1) for k in kn],0); print('palm share',pa.mean().round(2),'nearest to a joint, mm',(dk.min()*1e3).round(1)); kn=[k for k in kn]
    # a joint lies inside the finger: on the skin over it, not at it
    if K['touch']>0:
        import skin_touch; J_=[]
        for sd in 'lr':
            for fg in ('thumb','index','middle','ring','pinky'):
                a_,b_,c_=[o('%s_0%d_%s'%(fg,q,sd)) for q in (1,2,3)]; z_=1. if fg!='pinky' else .85
                if fg!='thumb': J_.append((a_,.50,.0125*z_,.0120*z_,nz(b_-a_)))      # the knuckle: round
                J_.append((b_,.56 if fg!='thumb' else .42,.0080*z_,.0130*z_,nz(c_-b_)))      # the middle joint: broad across the finger
                J_.append((c_,.28,.0055*z_,.0110*z_,nz(c_-b_)))
        q_,kb_=skin_touch.hand(pt,nt,lin[live],J_,tips,pa,skin[live],K); lin[live]=q_; print('blood over the joints, most',kb_.max().round(2))
    fe=coat.hand(pt,nt,tips,[k+0 for k in kn] if K['knuckle']>0 else [],pa); w_=np.exp(-((np.maximum(dk-.0125,0))/.005)**2)*(1-pa)*min(K['knuckle'],1.); fe=(fe[0]+.55*w_,fe[1],fe[2]*(1-w_),fe[3])
od,mo=coat.layers(pt,nt,fe,K); od-=np.average(od,axis=0,weights=skin[live]); print('layers, spread',od.std(0).round(3))
th=coat.thick(P,N,.05); thin=np.exp(-at(th[:,None])[:,0]/.009)
# her ears and the wings of her nose. (Her temples counted as thin too, because the socket of the eye is hollow behind them: until 29 Dec they glowed red between the locks.)
if what=='skin': thin*=np.clip((np.abs(p[:,0])-.093)/.008,0,1)*np.clip((p[:,2]+.085)/.02,0,1)+.6*np.exp(-(np.linalg.norm(np.stack([np.abs(p[:,0]),p[:,1],p[:,2]],1)-[.018,1.380,-.180],axis=1)/.009)**2) 
# the colour: light and dark, warm and cool from stroke to stroke; and a painter's zones: red where blood is near, a little green grey where it isn't
c1=lin.copy(); sk=skin[live][:,None]; s0=shade(nt,pt)[:,None]; a=K['body']*s0+K['stroke']*K['paint']*(oc[:,:1]-K['body']*0)*(1-K['body'])+(1-K['stroke'])*(1-K['body'])*0; mu=np.average(a,axis=0,weights=skin[live]); a=np.clip(a-mu,-1,1); tn=np.clip(oc[:,1:2],-2,2)
lin0=lin.copy(); lin[live]=lin[live]*np.exp(-od*sk*K['coat'])
dk=np.array([[.46,.78,.72]]); g_=np.exp(a*dk*K['tone']); hu=np.where(tn>0,1+K['stroke']*K['col']*tn*np.array([[.020,-.030,-.045]]),1+K['stroke']*K['col']*-tn*np.array([[-.035,.012,.045]]))
c1[live]=lin[live]*(1-sk)+lin[live]*g_*hu*sk; print('mean before',lin0[live].mean(0).round(3),'after',c1[live].mean(0).round(3))
def sheet(v): o=np.zeros((S,S,3),np.float32); o[ok]=v; return o[i_[0],i_[1]]
m_=np.zeros((ok.sum(),3),np.float32); m_[:,0]=.35; m_[live,0]=mo; m_[:,1]=thin; m_[:,2]=.5; m_[live,2]=np.clip(.5+.25*K['stroke']*oc[:,1]*skin[live]*nearf(pt),0,1); mp=sheet(m_)
near=nd.distance_transform_edt(~ok)<9
co=sheet(np.clip(c1,0,1)**(1/2.2)); co=np.where(near[...,None],co,col); ro=sheet(r1*.5+.5); ro=np.where(near[...,None],ro,rel)
Image.fromarray((co*255+.5).astype(np.uint8)).save(out+'_color.png'); Image.fromarray((ro*255+.5).astype(np.uint8)).save(out+'_relief.png'); Image.fromarray((np.clip(mp,0,1)*255+.5).astype(np.uint8)).resize((S//2,S//2),Image.BOX).save(out+'_coat.png'); print('done',round(time.time()-t0,1),'s')
