"""a crab shell's top and bottom curves fitted to the outline measured on a photograph taken from the front (here the boxer crab's; all lengths in shell widths, heights from the brow's edge): prints hull.sag, hull.top and hull.low for the record. Two seconds.
    python3 fit_outline.py"""
import json, os
import numpy as np
from crab import Crab
from scipy.optimize import minimize
r=json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'records/lybia_tessellata.json'))); a=np.deg2rad(-4.)
side=[(-.091,.455),(-.153,.488),(-.220,.503),(-.287,.497),(-.364,.478),(-.431,.452),(-.498,.425)]; top=[(.27,-.045),(.34,-.048),(.40,-.058),(.435,-.075)]
q=np.array([0,.2,.35,.5,.62,.72,.8,.87,.92,.96,.985,1.]); t0,l0=.207,.29
u,v=np.meshgrid(np.linspace(0,.5,90),np.linspace(0,1,200),indexing='ij')
def curves(p): return t0*np.clip(1-q**p[0],0,1)**p[1]+.012*q, l0*np.clip(1-q**p[2],0,1)**p[3]+.012*q
def put(p):
    T,L=curves(p); h=r['hull']; h['sag']=float(p[4]); h['top']=[[float(x),round(float(y),4)] for x,y in zip(q,T)]; h['low']=[[float(x),round(float(y),4)] for x,y in zip(q,L)]
def outline(p):
    put(p); s=S; s.r['hull']=r['hull']; f=s.hull(); P=s.lift(s.bare(u,v)); z=P[...,0]*np.sin(a)+P[...,2]*np.cos(a); y=np.abs(P[...,1]); ref=s.lift(np.array([.452,0,.965])); z=z-(ref[0]*np.sin(a)+ref[2]*np.cos(a))
    w=[y[np.abs(z-t)<.012].max() if (np.abs(z-t)<.012).any() else 0 for t,_ in side]; hgt=[z[np.abs(y-t)<.02].max() for t,_ in top]; return np.array(w),np.array(hgt)
S=Crab(json.loads(json.dumps(r)),3)
def cost(p):
    if min(p[:4])<.3 or p[4]<-.05: return 9.
    w,h=outline(p); return ((w-[b for _,b in side])**2).sum()+1.5*((h-[b for _,b in top])**2).sum()
best=None
for p0 in ([3.,.5,3.,.5,.02],[4.,.6,5.,.5,.05]):
    m=minimize(cost,p0,method='Nelder-Mead',options=dict(maxfev=220,xatol=1e-3,fatol=1e-6)); best=m if best is None or m.fun<best.fun else best
p=best.x; w,h=outline(p); print('cost %.5f'%best.fun,'params',p.round(3)); print('width at heights ours',w.round(3),'photo',[b for _,b in side]); print('top at',[t for t,_ in top],'ours',h.round(3),'photo',[b for _,b in top])
print(json.dumps(dict(sag=r['hull']['sag'],top=r['hull']['top'],low=r['hull']['low'])))
