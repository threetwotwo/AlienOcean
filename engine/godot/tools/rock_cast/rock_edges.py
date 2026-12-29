#!/usr/bin/env python3
"""rock_edges.py 0.1.0 (rock cast, 29 Dec 2026): what broke off a rock's edges and what cracked through its beds; field in, field out (d > 0 inside, metres; h = cell). Grown with the stone wave, used by low_beds.py and broad_planes.py.
  signed(b, h): solid or not -> metres   noise(shape, h, size, rng, I): smooth numbers about 1 wide at the places I
  joints(...): each hard bed cracked by itself, along two sets of nearly upright planes   chips(...): edges knapped off, cell by cell
Only the bite is ever softened, never the whole stone: blurring it anew with every pass had made dough of it.
"""
import numpy as np
from scipy import ndimage as nd
from scipy.spatial import cKDTree


def signed(b,h): return ((nd.distance_transform_edt(b)-nd.distance_transform_edt(~b))*h).astype(np.float32)
def noise(shape,h,size,rng,I): n=[max(4,int(np.ceil(s*h/size))+4) for s in shape]; return nd.map_coordinates(rng.standard_normal(n).astype(np.float32),[i.astype(np.float32)*h/size+1 for i in I],order=3,mode='nearest').astype(np.float32)/.55
def joints(d,h,w,bed,j1,j2,hard,seed=5,depth=.17,width=.055,open_=.55,shift=.05):
    """each hard bed cracked by itself, along two sets of nearly upright planes, uneven; what lies between two cracks stands a little in or out. -> field, cleft (0..1)"""
    r=np.random.default_rng(seed); I=np.nonzero(np.abs(d)<.5); b=bed[I]; a=[j1[I]+.10*np.sin(1.3*w[I])+.05*noise(d.shape,h,.7,r,I),j2[I]+.10*np.sin(1.1*w[I]+1)+.05*noise(d.shape,h,.7,r,I)]; fade=[noise(d.shape,h,1.6,r,I) for _ in range(2)]; g=np.zeros(len(b),np.float32); off=np.zeros(len(b),np.float32)
    for k in np.unique(b):
        if not hard[k]: continue
        m=b==k; seg=np.zeros(m.sum(),int)
        for q,mean in ((0,1.9),(1,2.6)):
            v=a[q][m]*np.cos(.12*(k%3-1))+a[1-q][m]*np.sin(.12*(k%3-1)); p=[v.min()-r.random()*mean]
            while p[-1]<v.max(): p.append(p[-1]+mean*np.clip(np.exp(.55*r.standard_normal()-.15),.45,2.2))
            p=np.array(p); i=np.clip(np.searchsorted(p,v),1,len(p)-1); lo,hi=v-p[i-1],p[i]-v; x=np.minimum(lo,hi); n=np.where(lo<hi,i-1,i); luck=np.clip(1.6*r.random(len(p)+1)-.25,0,1)[n]; on=luck*np.clip((fade[q][m]-np.quantile(fade[q],1-open_))/.5+.5,0,1); wd=width*(.6+.9*r.random(len(p)+1))[n]; g[m]=np.maximum(g[m],on*(.75*np.exp(-(x/wd)**2)+.25*np.exp(-x/(3*wd)))); seg=seg*97+i
        _,inv=np.unique(seg,return_inverse=True); off[m]=np.clip(r.standard_normal(inv.max()+1),-1.5,1.5)[inv]*shift
    e=np.zeros(d.shape,np.float32); e[I]=(off-depth*g)*np.clip((.5-np.abs(d[I]))/.15,0,1); c=np.zeros(d.shape,np.float32); c[I]=np.clip(1.5*g,0,1); return d+nd.gaussian_filter(e,.5),c
def chips(d,h,P,flat,seed,size=.5,deep=.17,share=.8,calm=.35,calm_deep=.05,extra=None):
    """edges knapped off: the stone round each edge is cut in cells, each cell loses its corner along one plane. P: coordinates (3 arrays); flat: the across-bed coordinate, cells are flatter that way; extra: 0..1, where broken faces are rougher"""
    r=np.random.default_rng(seed); s=nd.gaussian_filter(d,1.6); G=[-np.gradient(s,axis=k) for k in range(3)]; conv=d-nd.gaussian_filter(d,.22/h); I=np.nonzero(np.abs(d)<.42); X=np.stack([q[I] for q in P],1).astype(np.float32); N=np.stack([g[I] for g in G],1); N/=np.linalg.norm(N,axis=1,keepdims=True)+1e-9; Q=np.c_[X[:,:2],1.6*flat[I]]+np.stack([.10*noise(d.shape,h,.6,r,I) for _ in range(3)],1); on=np.abs(d[I])<.75*h; C=conv[I]
    k=np.flatnonzero(on); k=r.permutation(k); S=[]; tree=None      # one middle every "size" m or so, uneven
    cell=np.floor(Q[k]/(size*r.uniform(.9,1.1))).astype(int); _,u=np.unique(cell[:,0]*1000003+cell[:,1]*1009+cell[:,2],return_index=True); S=Q[k[u]]; _,c=cKDTree(S).query(Q.astype(np.float32),workers=2); n=len(S)
    cn=np.bincount(c[on],minlength=n)+1e-9; mean=lambda v: np.bincount(c[on],v[on],n)/cn; A=np.stack([mean(N[:,j]) for j in range(3)],1); bend=1-np.linalg.norm(A,axis=1); A/=np.linalg.norm(A,axis=1,keepdims=True)+1e-9; cv=mean(C); ex=mean(extra[I]) if extra is not None else np.zeros(n)
    edge=np.clip((cv-.012)/.03,0,1)*np.clip(bend/.05,0,1); take=np.where(r.random(n)<share,edge,0); quiet=(r.random(n)<calm+.4*ex)*(1-edge); A=A+r.normal(0,1,(n,3))*(.24*take+.09*quiet)[:,None]; A/=np.linalg.norm(A,axis=1,keepdims=True); t=(X*A[c]).sum(1); top=np.full(n,-1e9); np.maximum.at(top,c[on],t[on]); bot=np.full(n,1e9); np.minimum.at(bot,c[on],t[on])
    cut=take*np.minimum(deep*r.uniform(.35,1.25,n),.62*(top-bot))+quiet*(calm_deep*(1+2*ex)*r.uniform(.2,1.2,n)); cut=np.where(cn<25,0,cut); plane=(top-cut)[c]-t; e=np.zeros(d.shape,np.float32); v=d[I]; e[I]=np.where(cut[c]>.004,np.minimum(v,plane)-v,0)*np.clip((.42-np.abs(v))/.1,0,1); e=d+nd.gaussian_filter(e,.03/h);      # only the bite is softened: blurring the whole stone five times over had made dough of it
    print('chips: %d cells, %d edges cut, %d calm faces, %.2f m3 off'%(n,(take>0).sum(),(quiet>0).sum(),((d>0)&(e<=0)).sum()*h**3),flush=True); far=np.abs(d)>.42; return np.where(far,d,e)
