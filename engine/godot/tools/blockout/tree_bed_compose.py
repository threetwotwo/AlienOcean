"""tree_bed_compose.py plan.npz out.npz stone.npz... : what one sees once the carved stones stand: their tops in the plan's grid, the sand between and in their hollows"""
import numpy as np,sys
from scipy.ndimage import map_coordinates, gaussian_filter as G, distance_transform_edt as EDT
q=dict(np.load(sys.argv[1]))
if 1:      # twice as fine: a root as thick as a thumb lies on the stone itself, not on its mean
    from scipy.ndimage import zoom
    for k in list(q):
        if q[k].ndim==2: ny,nx=q[k].shape; v,u=np.mgrid[0:2*ny-1,0:2*nx-1]/2.; q[k]=map_coordinates(q[k].astype('f4'),[v,u],order=0 if q[k].dtype==bool else 1).astype(q[k].dtype)
    q['cell']=np.float64(float(q['cell'])/2)
C=float(q['cell']); R=q['rock'].astype(float); S=q['sand'].astype(float); NY,NX=R.shape; x=float(q['x0'])+np.arange(NX)*C; y=float(q['y0'])+np.arange(NY)*C; XX,YY=np.meshgrid(x,y); root=q['root'].astype(bool); had=np.zeros(R.shape,bool); sm=lambda a,b,v:(lambda t:t*t*(3-2*t))(np.clip((v-a)/(b-a),0,1))
for f in sys.argv[3:]:
    z=np.load(f); T=z['top'].astype(float); ok=np.isfinite(T); T0=np.where(ok,T,-99); c=float(z['tcell']); ij=[(YY-float(z['ty0']))/c,(XX-float(z['tx0']))/c]; t=map_coordinates(T0,ij,order=1,mode='constant',cval=-99); m=t>-40; near=map_coordinates(ok.astype(float),ij,order=1,mode='constant',cval=0)>.99; m&=near; R=np.where(m,t,R); had|=m
# the sand is one smooth sheet that runs on under the stone: they meet where the stone rises out of it. Nothing is cut out along the edge (that made teeth), and no pockets of sand stand on the beds: the water keeps them clean
ins=EDT(R>S)*C; S2=S-.45*sm(.5,1.7,ins); low=(S2>R)&(ins>1.2); S2=np.where(low,R-.04,S2)
# the water leaves sand where the stone breaks its way: a low bank along the foot, higher in the lee (it comes from the north), hardly any where it strikes. Never above the ground of today
m_=G((R>S2).astype('f4'),.9/C); gy,gx=np.gradient(m_,C); lee=np.clip(.5+.5*gy/(np.hypot(gx,gy)+1e-4),0,1); out=EDT(R<=S2)*C; lift=(.05+.27*G(lee,.5/C)**1.5)*np.exp(-(out/.75)**1.2)*sm(.15,.6,G((R-S2).clip(0,1.5),.7/C)*3); S3=np.minimum(S2+lift*(ins<.6),np.maximum(q['today'],S2)); S2=np.where(ins<.6,S3,S2); print('sand banked, m3',round(float((S3-np.maximum(R,S2-lift)).clip(0)[ins==0].sum()*C*C),1),'highest',round(float(lift.max()),2))
H=np.maximum(R,S2); q.update(rock=R.astype('f4'),sand=S2.astype('f4'),height=H.astype('f4'),rocky=sm(-.02,.06,R-S2).astype('f4'),carved=had); np.savez(sys.argv[2],**q); print('carved m2',had.sum()*C*C,'sand taken out of hollows m2',low.sum()*C*C)
