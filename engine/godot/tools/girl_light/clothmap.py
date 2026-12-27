"""Where every point of her suit lies on the cloth's net (26 Dec 2026), for core/m04_body/suit_cloth.gd and look/girl_light.gdshader. Five sheets: trunk, two sleeves, two trouser legs; on each U is the way round (0 to 1) and V the way down (0 to 1).
A point keeps (sheet + U, V) in UV2 and how loose it is in COLOR.a. The net has NU x NV knots a sheet; a knot rests in the middle of the cloth round it and hangs on the joints of that cloth."""
import numpy as np, baggy as BG, weights as WG
from weights import ss,g3,BONES
NU,NV=8,6; TOP,LOW=1.20,.68; ARM=.39; LT,LB=.74,.205; KEY=('arm_l','arm_r','leg_l','leg_r'); PAD_=.6
def frame(L):      # two ways out from a bent limb's line that go along with it round the bend, so that U means the same side above and below the elbow
    a,b,c=L; u,v=(b-a)/np.linalg.norm(b-a),(c-b)/np.linalg.norm(c-b); e=np.array([0,-1.,0]); e=e-u*(e@u); e/=np.linalg.norm(e); x=np.cross(u,v); s=np.linalg.norm(x); k=u@v; X=np.array([[0,-x[2],x[1]],[x[2],0,-x[0]],[-x[1],x[0],0]]); R=np.eye(3)+X+X@X*((1-k)/max(s*s,1e-12)); return (e,np.cross(u,e)),(R@e,np.cross(v,R@e))
def coords(P,g,name):      # sheet, U, V, share the sheet's own cloth has here
    n=len(P); k=g.argmax(1); U=np.zeros(n); V=np.zeros(n); x,y,z=P.T; m=k==0; U[m]=np.arctan2(-x[m]/.16,-(y[m]+.01)/.13)/(2*np.pi)%1; V[m]=(TOP-z[m])/(TOP-LOW)
    for i,q in enumerate(KEY):
        m=k==i+1
        if not m.any(): continue
        a,b,c=BG.A[q]; t,o,l=BG.along(P[m],BG.A[q]); (e1,f1),(e2,f2)=frame(BG.A[q]); w=ss(-.05,.05,t-l); w=w[:,None]; U[m]=np.arctan2((o*(f1*(1-w)+f2*w)).sum(1),(o*(e1*(1-w)+e2*w)).sum(1))/(2*np.pi)%1; V[m]=t/ARM if q[0]=='a' else (LT-z[m])/(LT-LB)
    end=np.where(k==0,1.,np.where(k<3,ss(.955,.86,V),ss(.985,.90,V))); return k,U,np.clip(V,0,1),ss(.55,.92,g.max(1))*end      # its last cm belong to cuff and boot
def net(P0,P,N,W,k,U,V,loose):      # knots: [sheet, place, way out, joints, weights, how far in, how far away it may go]; P0 slim, P baggy, builder axes
    out=[]; bag=np.maximum(((P-P0)*N).sum(1),0)
    for s in range(5):
        for j in range(NV):
            for i in range(NU):
                du=np.abs(U-i/NU); du=np.minimum(du,1-du)*NU; dv=(V-(j+.5)/NV)*NV; w=np.exp(-(du**2+dv**2)/.35)*(k==s)*(du<1.2)*(np.abs(dv)<1.2)*(loose+.03)
                if w.sum()<1e-3: out.append(None); continue
                w/=w.sum(); n=(N*w[:,None]).sum(0); n/=max(np.linalg.norm(n),1e-9); q=(W*w[:,None]).sum(0); o=np.argsort(-q)[:4]; q=q[o]/q[o].sum(); l=float((loose*w).sum()); b=float((bag*w).sum())
                out.append(dict(p=g3((P*w[:,None]).sum(0)).round(4).tolist(),n=g3(n).round(3).tolist(),b=[BONES[a] for a,x in zip(o,q) if x>.02],w=[round(float(x),3) for x in q if x>.02],i=round(b,4),l=round(l,3)))
    return out
