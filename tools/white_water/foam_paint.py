# foam_paint.py out.png [seed] : foam laid with a brush (29 Dec 2026, Gary: "sea of thieves uses a hybrid approach of painted foam. Verify, see if that can work", "Hand painted"). Rare: the wave maths make a mask, "blended with artist-authored textures to give
# a more stylized appearance to the foam". So: where foam lies, runs and dies stays with the physics (look/sea_white.glsl); this tile is only the hand that draws it. Same four channels as foam_veil.py, so either can be worn (AO_FOAM_TILE).
# How it is painted, as a painter would: first where the masses lie (a few big soft shapes, bare water between), then broad strokes that follow the water's turning, then smaller ones over them, last a few thin bright ones along the edges. Every stroke is
# one pull of a brush: it starts loaded and runs dry, its bristles leave streaks, one side carries more paint. The tile repeats.
import numpy as np, sys
from PIL import Image
N=1024; r=np.random.default_rng(int(sys.argv[2]) if len(sys.argv)>2 else 5); k=np.fft.fftfreq(N,1/N); kx,ky=np.meshgrid(k,k); K=np.hypot(kx,ky); K[0,0]=1
def field(lo,hi,p):
    f=np.fft.fft2(r.standard_normal((N,N)))*K**p*np.exp(-(K/hi)**2)*(1-np.exp(-(K/lo)**2)); f[0,0]=0; return f
def real(f): a=np.real(np.fft.ifft2(f)); return a/a.std()
def even(c): return c.ravel().argsort().argsort().reshape(c.shape)/c.size
def soft(a,w): return np.real(np.fft.ifft2(np.fft.fft2(a)*np.exp(-(K*w*np.pi/N)**2)))
def way(lo,hi,lean):      # which way the water turns: eddies, and a lean down the wind (x)
    P=field(lo,hi,-2.0); u=np.real(np.fft.ifft2(1j*ky*P)); v=-np.real(np.fft.ifft2(1j*kx*P)); q=np.sqrt((u*u+v*v).mean()); return u/q+lean, v/q
def paint(can,mass,flow,n,length,width,load,cover,edge):
    u,v=flow; got=0
    while got<n:
        x,y=r.random(2)*N; m=mass[int(y),int(x)]
        if r.random()>m**1.6: continue
        got+=1; L=length*(.55+.9*r.random()); w=width*(.5+r.random()); st=max(int(L/3),6); px=np.empty(st); py=np.empty(st); s=1 if r.random()<.5 else -1
        for i in range(st):
            px[i]=x; py[i]=y; a=u[int(y)%N,int(x)%N]; b=v[int(y)%N,int(x)%N]; q=np.hypot(a,b)+1e-6; x+=s*3*a/q; y+=s*3*b/q
        ns=int(L*1.6); t=np.linspace(0,st-1,ns); X=np.interp(t,np.arange(st),px); Y=np.interp(t,np.arange(st),py); dx=np.gradient(X); dy=np.gradient(Y); q=np.hypot(dx,dy)+1e-6; nx,ny=-dy/q,dx/q
        nt=max(int(w*3.2),8); c=np.linspace(-1,1,nt); S=np.linspace(0,1,ns)[:,None]
        press=np.clip(S/.10,0,1)**.6*np.clip((1-S)/.45,0,1)**.7                     # pressed on, lifted off
        br=np.interp(np.linspace(0,1,nt),np.linspace(0,1,max(int(w*.55),5)),r.random(max(int(w*.55),5))); dry=np.clip(1.25-1.15*S+.55*(br[None]-.5)*2*(.35+S),0,1)      # bristles: as it runs dry the streaks open
        side=np.clip((1-np.abs(c))/.28,0,1)[None]; rim=1+edge*np.exp(-((c-.62)/.2)**2)[None]
        al=cover*press*dry*side; val=np.clip(load*(.75+.5*r.random())*rim*(.86+.28*br[None]),0,1.15)
        o=c[None]*w*(.45+.55*press); xi=np.rint(X[:,None]+nx[:,None]*o).astype(int)%N; yi=np.rint(Y[:,None]+ny[:,None]*o).astype(int)%N; val=np.broadcast_to(val,al.shape)
        can[yi,xi]=can[yi,xi]*(1-al)+val*al
    return can
def tile(big,scale,seed_flow,counts):
    mass=np.clip(even(real(field(*big)))*1.15-.12,0,1); F=way(*seed_flow); can=.30*mass**1.5
    can=paint(can,mass,F,counts[0],250*scale,58*scale,.62,.50,.12); can=soft(can,5*scale)
    can=paint(can,mass,F,counts[1],170*scale,27*scale,.80,.50,.25); can=soft(can,2.2*scale)
    can=paint(can,mass,F,counts[2],120*scale,9*scale,1.0,.55,.3); return soft(can,1.0)
R=tile((2,5,-.8),1.0,(2,6,1.75),(420,520,170)); G=tile((5,14,-.8),.42,(4,13,1.55),(1900,2400,800))
R=.72*even(R)+.28*R.clip(0,1); G=.72*even(G)+.28*G.clip(0,1)
s=soft(R,2.0); gx=(np.roll(s,-1,1)-np.roll(s,1,1))*.5*N/12; gy=(np.roll(s,-1,0)-np.roll(s,1,0))*.5*N/12
o=np.stack([R,G,.5+.5*np.clip(gx,-1,1),.5+.5*np.clip(gy,-1,1)],-1); Image.fromarray((o*255).round().astype('uint8'),'RGBA').save(sys.argv[1]); print('slope clipped',(np.abs(gx)>1).mean(),(np.abs(gy)>1).mean())
Image.fromarray(np.hstack([(R*255),(G*255)]).astype('uint8')).save('/tmp/paint.png')
