# foam_veil.py out.png : how thin foam lies on water (29 Dec 2026, Sea of Thieves as the way to look at it): a soft veil, thick here, thin there, drawn into folds by the water's own stirring. No holes, no edges.
# Grown: a smooth cover of foam is carried round by eddies of many sizes (each size turns as fast as real turbulence does: speed ~ size^(1/3)) until it lies in folds, and spreads a little meanwhile. The tile repeats.
# R: the great folds (tile 12 m), G: the same water stirred longer, finer, B, A: slope of R / 2 + .5 for its soft light
import numpy as np, sys
from PIL import Image
N=512; r=np.random.default_rng(11); k=np.fft.fftfreq(N,1/N); kx,ky=np.meshgrid(k,k); K=np.hypot(kx,ky); K[0,0]=1
def noise(lo,hi,p):
    f=np.fft.fft2(r.standard_normal((N,N)))*K**p*np.exp(-(K/hi)**2)*(1-np.exp(-(K/lo)**2)); f[0,0]=0; return f
def tap(a,x,y):
    x0=np.floor(x).astype(int); y0=np.floor(y).astype(int); u=x-x0; v=y-y0; u=u*u*(3-2*u)*.0+u; g=lambda i,j:a[(y0+j)%N,(x0+i)%N]
    return (g(0,0)*(1-u)+g(1,0)*u)*(1-v)+(g(0,1)*(1-u)+g(1,1)*u)*v
def stir(steps,seed_lo,seed_hi,eddy_lo,eddy_hi,amp,soft):
    X,Y=np.meshgrid(np.arange(N)*1.,np.arange(N)*1.); px,py=X.copy(),Y.copy()
    # stream functions: speed ~ size^(1/3)  ->  psi_k ~ k^(-4/3 - 1)
    A=noise(eddy_lo,eddy_hi,-2.33); B=noise(eddy_lo,eddy_hi,-2.33)
    c0=np.real(np.fft.ifft2(noise(seed_lo,seed_hi,-1.2))); c0/=c0.std()
    for s in range(steps):
        t=s/steps*np.pi*.5; P=A*np.cos(t)+B*np.sin(t); u=np.real(np.fft.ifft2(1j*ky*P)); v=-np.real(np.fft.ifft2(1j*kx*P)); q=amp/np.sqrt((u*u+v*v).mean())
        mx=X-u*q; my=Y-v*q; dx=tap(px-X,mx,my); dy=tap(py-Y,mx,my); px=mx+dx; py=my+dy
    c=tap(c0,px,py); f=np.fft.fft2(c)*np.exp(-(K/soft)**2); c=np.real(np.fft.ifft2(f)); return c
def even(c): s=c.ravel().argsort().argsort().reshape(c.shape)/c.size; return s       # every value equally often: so 'more than x' covers just 1 - x
R=stir(9,3,14,3,20,1.7,80); G=stir(10,10,60,10,80,.75,230)
R=.75*even(R)+.25*(.5+.18*R).clip(0,1); G=.75*even(G)+.25*(.5+.18*G).clip(0,1)
gx=(np.roll(R,-1,1)-np.roll(R,1,1))*.5*N/12; gy=(np.roll(R,-1,0)-np.roll(R,1,0))*.5*N/12
o=np.stack([R,G,.5+.5*np.clip(gx,-1,1),.5+.5*np.clip(gy,-1,1)],-1); Image.fromarray((o*255).round().astype('uint8'),'RGBA').save(sys.argv[1])
Image.fromarray(np.hstack([(R*255),(G*255)]).astype('uint8')).save('/tmp/veil.png')
