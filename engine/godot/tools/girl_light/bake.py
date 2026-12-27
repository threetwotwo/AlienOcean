"""step 2: one sheet of paint for the suit and one for skin: unwrap, then every texel takes colour and relief from the full piece it was made light from"""
import sys,os,pickle,time,numpy as np,xatlas; from scipy.spatial import cKDTree; from scipy.ndimage import distance_transform_edt as edt; from PIL import Image
T0=time.time(); S={'suit':2048,'skin':2048}; low=pickle.load(open(os.environ.get('LOW','/tmp/low.pkl'),'rb')); G={}
def srgb8(c): c=np.clip(c,0,1); return (np.where(c<=.0031308,c*12.92,1.055*c**(1/2.4)-.055)*255+.5).astype(np.uint8)
def soles(ps,dark='#1f5561',flower='#8fc9cc',now='#2b717d'):
    """the film model's soles are so dark that in shade a boot seen from below read as a black hole with blue specks (27 Dec): a lighter teal between the flowers, the flowers as they were"""
    D,L,N=[np.where((c:=np.array([int(q[k:k+2],16) for k in (1,3,5)])/255)<=.04045,c/12.92,((c+.055)/1.055)**2.4) for q in (dark,flower,now)]; up=lambda c:c+(N-D)*(1-np.clip((c-D)@(L-D)/((L-D)@(L-D)),0,1))[:,None]*((c[:,2]>c[:,0]*1.3)&(c[:,0]<.35))[:,None]
    for p in ps:
        if p['name'].startswith('sole') and not p['full']: hv,hn,hc=p['hi']; k=(hn[:,2]<-.45)[:,None]; p['hi']=(hv,hn,np.where(k,up(hc),hc)); p['C']=np.where((p['N'][:,2]<-.45)[:,None],up(p['C']),p['C'])
def merge(ps):
    o=0; V=[];N=[];C=[];T=[];pid=[]
    for i,p in enumerate(ps): V.append(p['V']);N.append(p['N']);C.append(p['C']);T.append(p['T']+o);pid.append(np.full(len(p['T']),i)); o+=len(p['V'])
    return np.vstack(V),np.vstack(N),np.vstack(C),np.vstack(T),np.concatenate(pid)
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def zones(ps,V,T,pid):      # what the camera meets first gets more of the sheet, what lies under hair, pack or lips less: (zone number, scale) of every triangle
    c=V[T].mean(1); z=pid*4; k=np.ones(len(T)); nm=np.array([p['name'] for p in ps])[pid]
    h=nm=='skin_head'; f=h&(c[:,1]<-0.045)&(c[:,2]>1.262)&(c[:,2]<1.50)&(np.abs(c[:,0])<0.125); z[f]+=1; k[f]=1.55; k[h&~f]=0.45
    for n,q in dict(pack=.06,skin_hands=0.95,teeth=1.0,tongue=.5,throat=.3,lipin=.8,lash=.7,brow=1.3,moist=.8,suit=1.0,sole=.6,jacket=.9,belt=1.0,pad=.5,cushion=.6,hinge=.6,patch=1.3,band=.9,cap=1.0,cuff=.8,gasket=.7).items(): k[np.char.startswith(nm.astype(str),n)&~h]=q
    return z,k
def unwrap(ps,V,N,T,pid,R):      # every zone is one mesh for the packer
    z,k=zones(ps,V,T,pid); at=xatlas.Atlas(); ids=[]; uv=np.zeros((len(T),3,2),np.float32)
    for q in np.unique(z):
        m=np.flatnonzero(z==q); u,i=np.unique(T[m],return_inverse=True); at.add_mesh((V[u]*k[m[0]]).astype(np.float32),i.reshape(-1,3).astype(np.uint32),N[u].astype(np.float32)); ids.append(m)
    co=xatlas.ChartOptions(); co.max_cost=14.0; co.normal_seam_weight=0.3; co.normal_deviation_weight=0.7; co.straightness_weight=3; co.max_iterations=2; po=xatlas.PackOptions(); po.resolution=R; po.padding=5; po.bilinear=True
    lo,hi=100.,20000.; best=None      # the largest scale that still fits one sheet
    at.generate(co,po); po.resolution=R
    print('charts',at.chart_count,'sheets',at.atlas_count,'size',at.width,at.height,'use %.2f'%at.get_utilization(0)); W,H=at.width,at.height; S_=max(W,H)
    for j,m in enumerate(ids): vm,ix,u=at[j]; uv[m]=u[ix.astype(np.int64)].reshape(-1,3,2)*np.array([W,H])/S_
    return uv
soles(low)
for g in ('suit','skin'):
    ps=[p for p in low if p['skin']==(g=='skin')]; V,N,C,T,pid=merge(ps); uv=unwrap(ps,V,N,T,pid,S[g]); print(g,'unwrapped',len(T),round(time.time()-T0))
    # split points at the seams
    k=np.round(uv.reshape(-1,2)*1e6).astype(np.int64); vi=T.reshape(-1); key=np.c_[vi,k]; _,first,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); inv=inv.ravel(); src=vi[first]; UV=uv.reshape(-1,2)[first]; T2=inv.reshape(-1,3); V2,N2=V[src],N[src]
    e1,e2=V2[T2[:,1]]-V2[T2[:,0]],V2[T2[:,2]]-V2[T2[:,0]]; d1,d2=UV[T2[:,1]]-UV[T2[:,0]],UV[T2[:,2]]-UV[T2[:,0]]; r=d1[:,0]*d2[:,1]-d1[:,1]*d2[:,0]; s=np.sign(r)[:,None]; tu=(e1*d2[:,1:]-e2*d1[:,1:])*s; tv=(e2*d1[:,:1]-e1*d2[:,:1])*s
    tu/=np.linalg.norm(tu,axis=1)[:,None]+1e-20; tv/=np.linalg.norm(tv,axis=1)[:,None]+1e-20; TU=np.zeros_like(V2);TV=np.zeros_like(V2)
    for c in range(3): np.add.at(TU,T2[:,c],tu); np.add.at(TV,T2[:,c],tv)
    TU-=N2*(TU*N2).sum(1)[:,None]; ln=np.linalg.norm(TU,axis=1); bad=ln<1e-6; TU[bad]=np.cross(N2[bad],[0.31,0.8,0.5]); TU/=np.linalg.norm(TU,axis=1)[:,None]; W=np.where((np.cross(N2,TU)*TV).sum(1)<0,-1.0,1.0)
    R=S[g]; ti=np.full((R,R),-1,np.int32); bc=np.zeros((R,R,3),np.float32); P=UV[T2]*R-0.5
    for i in range(len(T2)):
        a,b,c=P[i]; x0,y0=np.floor(P[i].min(0)).astype(int)-1; x1,y1=np.ceil(P[i].max(0)).astype(int)+2; x0,y0=max(x0,0),max(y0,0); x1,y1=min(x1,R),min(y1,R); D=(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
        if abs(D)<1e-9 or x1<=x0 or y1<=y0: continue
        X=np.arange(x0,x1)[None]; Y=np.arange(y0,y1)[:,None]; w1=((X-a[0])*(c[1]-a[1])-(Y-a[1])*(c[0]-a[0]))/D; w2=((b[0]-a[0])*(Y-a[1])-(b[1]-a[1])*(X-a[0]))/D; w0=1-w1-w2; e=0.02
        m=(w0>=-e)&(w1>=-e)&(w2>=-e)&(ti[y0:y1,x0:x1]<0); yy,xx=np.nonzero(m); ti[y0+yy,x0+xx]=i; bc[y0+yy,x0+xx]=np.stack([w0[m],w1[m],w2[m]],1)
    own_=np.bincount(ti[ti>=0],minlength=len(T2)); lost=np.flatnonzero(own_==0); at_={}; free=np.argwhere(edt(ti<0)>4)[::7]      # slivers no texel's middle falls into took the paint of whatever lay next to them on the sheet: a blue speck in a yellow armpit. Each gets a texel of its own; those the unwrapper left out get a free place
    for q_,i in enumerate(lost):
        D=abs((P[i][1,0]-P[i][0,0])*(P[i][2,1]-P[i][0,1])-(P[i][1,1]-P[i][0,1])*(P[i][2,0]-P[i][0,0]))
        if D<1e-6 and np.ptp(P[i],0).max()<1e-3:
            o_=next((at_[v] for v in T2[i] if v in at_),None); o_=tuple(free[(q_*37)%len(free)]) if o_ is None else o_
            for v in T2[i]: at_[v]=o_; UV[v]=(np.array(o_[::-1])+.5)/R
            y_,x_=o_
        else: x_,y_=np.clip(np.round(P[i].mean(0)).astype(int),0,R-1)
        if ti[y_,x_]<0: ti[y_,x_]=i; bc[y_,x_]=1/3
    print('slivers given a texel',len(lost),'of them left out by the unwrapper',len(at_)//3)
    ys,xs=np.nonzero(ti>=0); t=ti[ys,xs]; w=bc[ys,xs]; print('filled %.0f %%'%(100*len(ys)/R/R),round(time.time()-T0)); I=lambda A:(A[T2[t]]*w[...,None]).sum(1); p_=I(V2); n_=I(N2); n_/=np.linalg.norm(n_,axis=1)[:,None]; tg=I(TU); ws=W[T2[t,0]]; b_=np.cross(n_,tg)*ws[:,None]; col=I(C[src]); nh=n_.copy()
    pt=pid[t]
    for i,q in enumerate(ps):
        if q['full']: continue
        m=np.flatnonzero(pt==i); hv,hn,hc=q['hi']
        if not len(m): continue
        if 'grid' in q:      # her head: every texel knows its place in the child's own quad, so upper and lower lip or lid never take each other's paint
            gr=q['grid']; o=sum(len(r['T']) for r in ps[:i]); r=t[m]-o; k=gr['grid'].shape[1]-1; u=np.clip((gr['uv'][r]*w[m][:,:,None]).sum(1),0,1)*k; a=np.minimum(u.astype(int),k-1); f=u-a; Gq=gr['quad'][r]; W4=[(1-f[:,0])*(1-f[:,1]),f[:,0]*(1-f[:,1]),(1-f[:,0])*f[:,1],f[:,0]*f[:,1]]; J4=[gr['grid'][Gq,a[:,1]+y,a[:,0]+x_] for y,x_ in ((0,0),(0,1),(1,0),(1,1))]
            col[m]=sum(hc[j]*v[:,None] for j,v in zip(J4,W4)); x=sum(hn[j]*v[:,None] for j,v in zip(J4,W4)); nh[m]=x/np.maximum(np.linalg.norm(x,axis=1),1e-6)[:,None]; continue
        d,j=cKDTree(hv).query(p_[m],k=4,workers=-1); face=(hn[j]*n_[m][:,None]).sum(2)>-0.2; ww=np.where(face,1,1e-3)/(d+5e-5)**2; ww/=ww.sum(1)[:,None]; col[m]=(hc[j]*ww[...,None]).sum(1); x=(hn[j]*ww[...,None]).sum(1); x=x/np.maximum(np.linalg.norm(x,axis=1),1e-6)[:,None]
        if q['name'] in ('suit','jacket'): f=ss(.35,.62,(x*n_[m]).sum(1))[:,None]; x=n_[m]*(1-f)+x*f; x/=np.maximum(np.linalg.norm(x,axis=1),1e-6)[:,None]      # a crease in cloth is never that steep: what is comes from the other side of a fold, and glittered
        nh[m]=x
    tn=np.stack([(nh*tg).sum(1),(nh*b_).sum(1),np.maximum((nh*n_).sum(1),0.12)],1); tn/=np.linalg.norm(tn,axis=1)[:,None]
    A=np.zeros((R,R,3),np.float32); M=np.zeros((R,R,3),np.float32); A[ys,xs]=col; M[ys,xs]=tn; ix=edt(ti<0,return_distances=False,return_indices=True); A=A[tuple(ix)]; M=M[tuple(ix)]
    Image.fromarray(srgb8(A)).save('/tmp/girl_%s_color.png'%g); Image.fromarray(((M*.5+.5)*255+.5).clip(0,255).astype(np.uint8)).save('/tmp/girl_%s_relief.png'%g)
    ez=lambda i,z: np.concatenate([p['eased'][i] if 'eased' in p else np.zeros((len(p['V']),)+z,np.float32) for p in ps])[src]
    G[g]=dict(eased=(ez(0,()),ez(1,(4,)),ez(2,(4,))) if g=='suit' else None,V=V2,V0=np.vstack([p.get('V0',p['V']) for p in ps])[src],loose=np.concatenate([p.get('loose',np.zeros(len(p['V']))) for p in ps])[src],N=N2,TU=TU,W=W,UV=UV,T=T2,src=src,pid=pid,own=np.concatenate([np.full(len(p['V']),i) for i,p in enumerate(ps)])[src],C=C[src],names=[p['name'] for p in ps],kind=[p['kind'] for p in ps],shape={s:np.vstack([p.get('shape',{}).get(s,np.zeros_like(p['V'])) for p in ps])[src] for s in ('eye_close_l','eye_close_r','eye_half_l','eye_half_r','eye_up_l','eye_up_r','mouth_open','brow_raise','brow_knit','smile','squint') if any(s in p.get('shape',{}) for p in ps)} if g=='skin' else {}); print(g,'points',len(V2),round(time.time()-T0))
pickle.dump(G,open('/tmp/baked.pkl','wb'))
