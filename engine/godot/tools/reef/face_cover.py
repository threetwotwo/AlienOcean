# face_cover.py <skin> <grow> : living cover on rock faces (|nz|<.6, i.e. tier walls) per region; region = layout (x, y, r)
import json,math,sys
import numpy as np
s=json.load(open(sys.argv[1])); g=json.load(open(sys.argv[2])); DS=float(sys.argv[3]) if len(sys.argv)>3 else 1.17
P=np.array(s['pos'],dtype=np.float32).reshape(-1,3); I=np.array(s['idx'],dtype=np.int64).reshape(-1,3); rf=s['rock_from']
T=I[rf:]     # rock_from = first rock triangle
a,b,c=P[T[:,0]],P[T[:,1]],P[T[:,2]]; n=np.cross(b-a,c-a); A=np.linalg.norm(n,axis=1)*.5; nz=n[:,2]/np.maximum(2*A,1e-9); C=(a+b+c)/3
yaw=0.92806851863861;cy,sy=math.cos(yaw),math.sin(yaw)
def sk(x,y): return c_(x,y)
def c_(x,y): return cy*x+sy*(-y)+24, -(-sy*x+cy*(-y)+20)
cols=np.array([[cc[1],cc[2],cc[3],cc[7]*DS] for k in g['cells'] for cc in g['cells'][k]])
for name,(x,y,r) in {'T3':(-1.1,4.3,1.7),'gate_arch':(-2.9,10.6,3.5),'bommie4':(-0.8,3.4,0.9)}.items():
  X,Y=c_(x,y); m=(np.hypot(C[:,0]-X,C[:,1]-Y)<r)&(nz<.6)&(nz>=float(__import__("os").environ.get("NZLO","-1")))&(A>0)
  Cm=C[m]; Am=A[m]; cov=np.zeros(len(Cm),bool)
  near=cols[np.hypot(cols[:,0]-X,cols[:,1]-Y)<r+2]
  for q in near: cov|=np.linalg.norm(Cm-q[:3],axis=1)<q[3]
  print(name,'face m2 %.1f'%Am.sum(),'cover %.2f'%(Am[cov].sum()/max(Am.sum(),1e-9)),'colonies near',len(near))
