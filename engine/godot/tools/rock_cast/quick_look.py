"""quick_look.py 0.1.0 (rock cast, 28 Dec 2026): a finished piece with its own maps and the "dawn" colours, drawn in seconds without the game: enough to judge bands, seams, joints and outline before a still (4 minutes) is worth it. No water, no caustics, no shadow: the game's picture decides.

usage: quick_look.py <piece> "[((eye), (to), degrees across), ...]" <folder with glb and maps> <out.jpg>      with AT='[12 numbers]' in the environment the piece stands where its row puts it, and the eyes are places in the world
"""
import json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
import numpy as np; from PIL import Image; import finish_head as FH
import ast
N, cams, D = sys.argv[1], ast.literal_eval(sys.argv[2]), sys.argv[3]
V,F,uv=FH.read_glb('%s/%s.glb'%(D,N));V=V.astype(float)
if os.environ.get('AT'):M=np.array(json.loads(os.environ['AT'])).reshape(3,4);V=V@M[:,:3].T+M[:,3]
T=lambda k:np.asarray(Image.open('%s/T_%s_%s5.png'%(D,N,k)).convert('RGB'))/255.
rc,nm,orm=T('RC'),T('N'),T('ORM');S=rc.shape[0]
c=[np.array([int(h[i:i+2],16)/255 for i in(0,2,4)])**2.2 for h in os.environ.get("COAT", "c8ab94 a08478 4c3b46 a4959f 7a6a78 3a344a").split()]      # COAT: crown body seam, then the quiet kind's three, as in world_dress/dress_cell.gd COATS
ss=lambda a,b,x:np.clip((x-a)/(b-a),0,1)**2*(3-2*np.clip((x-a)/(b-a),0,1))
vn=np.zeros_like(V);cr=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]);[np.add.at(vn,F[:,k],cr) for k in range(3)];vn/=np.linalg.norm(vn,axis=1,keepdims=True)+1e-9; tg = FH.tangents(V, vn, uv, F)
out=[]
for e,to,fov in cams:
    W,H=900,560;e,to=np.array(e,float),np.array(to,float);f=to-e;f/=np.linalg.norm(f);r=np.cross(f,[0,0,1]);r/=np.linalg.norm(r);u=np.cross(r,f);k=W/2/np.tan(np.radians(fov/2));P=V-e;z=P@f;x=P@r/z*k+W/2;y=-P@u/z*k+H/2
    zb=np.full((H,W),1e9);tb=np.full((H,W),-1);bb=np.zeros((H,W,2))
    A=(z[F]>.2).all(1);idx=np.where(A)[0]
    from numba import njit
    @njit
    def ras(x,y,z,F,idx,zb,tb,bb):
        H,W=zb.shape
        for t in idx:
            a,b,c=F[t];d=(y[b]-y[c])*(x[a]-x[c])+(x[c]-x[b])*(y[a]-y[c])
            if d==0:continue
            for j in range(max(0,int(min(y[a],y[b],y[c]))),min(H-1,int(max(y[a],y[b],y[c]))+1)+1):
                for i in range(max(0,int(min(x[a],x[b],x[c]))),min(W-1,int(max(x[a],x[b],x[c]))+1)+1):
                    p=((y[b]-y[c])*(i-x[c])+(x[c]-x[b])*(j-y[c]))/d;q=((y[c]-y[a])*(i-x[c])+(x[a]-x[c])*(j-y[c]))/d;s=1-p-q
                    if p<0 or q<0 or s<0:continue
                    zz=1/(p/z[a]+q/z[b]+s/z[c])
                    if zz<zb[j,i]:zb[j,i]=zz;tb[j,i]=t;bb[j,i,0]=p*zz/z[a];bb[j,i,1]=q*zz/z[b]
    ras(x,y,z,F.astype(np.int64),idx,zb,tb,bb);m=tb>=0;t=tb[m];w=np.c_[bb[m],1-bb[m].sum(1)][:,:,None];q=(uv[F[t]]*w).sum(1);n=(vn[F[t]]*w).sum(1);n/=np.linalg.norm(n,axis=1,keepdims=True); ta=(tg[F[t]][:,:,:3]*w).sum(1); ta/=np.linalg.norm(ta,axis=1,keepdims=True)+1e-9; bt=np.cross(n,ta)*tg[F[t][:,0],3][:,None]
    ix=np.clip((q*S).astype(int),0,S-1);tn=nm[ix[:,1],ix[:,0]]*2-1; n=ta*tn[:,:1]+bt*tn[:,1:2]+n*tn[:,2:3]; n/=np.linalg.norm(n,axis=1,keepdims=True)+1e-9; R=rc[ix[:,1],ix[:,0]];O=orm[ix[:,1],ix[:,0]];
    B=R[:,2:3];lo=c[2]*(1-B)+c[5]*B;mi=c[1]*(1-B)+c[4]*B;hi=c[0]*(1-B)+c[3]*B;a=ss(-.1,.4,R[:,:1]);col=lo*(1-a)+mi*a;b=ss(.4,1,R[:,:1])*.8;col=col*(1-b)+hi*b;col*=1+.3*(2*R[:,1:2]-1)
    L=np.array([-.4,-.45,.8]);L/=np.linalg.norm(L);col*=(.45+.95*np.clip(n@L,0,1))[:,None]*O[:,:1]
    im=np.zeros((H,W,3));im[:]=(.05,.22,.3);im[m]=col;out.append((np.clip(im*1.5,0,1)**(1/2.2)*255).astype(np.uint8))
Image.fromarray(np.vstack(out)).save(sys.argv[4],quality=90)
