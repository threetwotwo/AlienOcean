# HER IRIS, GROWN (28 Dec 2026): a small sheet, round the eye (x) by from the pupil to the rim (y). r = fibres (light), g = pits and gaps between them (dark), b = clouds of dye.
# Fibres run from the ragged ring round the pupil to the rim, wander, meet and part, as in a real iris; nothing repeats round the eye. iris.py OUT.png [seed]
import sys, numpy as np
from PIL import Image
from scipy import ndimage as nd
W,H=1024,192; SS=2; w,h=W*SS,H*SS; rng=np.random.default_rng(int(sys.argv[2]) if len(sys.argv)>2 else 5)
y=(np.arange(h)+.5)/h; x=np.arange(w)
def wav(n,amp,k): return sum(amp/(j+1)**.6*np.sin(2*np.pi*(j+1)*k*np.linspace(0,1,n,endpoint=False)+rng.uniform(0,6.28)) for j in range(6))
ring=.30+wav(w,.030,1)+wav(w,.022,9)+.012*nd.gaussian_filter1d(rng.normal(size=w),5,mode='wrap')*4     # the ragged ring (collarette): how far out it stands at each turn
fib=np.zeros((h,w),np.float32); 
def draw(n,y0,y1,wd,bend,lo,hi,sharp):
    global fib
    for _ in range(n):
        a=rng.uniform(0,w); r0=y0(a) if callable(y0) else y0; r1=y1 if not callable(y1) else y1(a); r0+=rng.uniform(-.04,.08); r1-=rng.random()**2*.35*(r1-r0); m=(y>=r0)&(y<=r1); k=m.sum()
        if k<8: continue
        t=np.linspace(0,1,k); path=a+w/360*bend*(np.sin(t*rng.uniform(2,6)+rng.uniform(0,6))*t+rng.normal(0,.7)*t); b=rng.uniform(lo,hi)*np.clip(t/.08,0,1)*np.clip((1-t)/.25,0,1); s=w/360*wd*rng.uniform(.6,1.5)
        ix=np.arange(-int(s*3)-1,int(s*3)+2); X=(np.floor(path)[:,None]+ix).astype(int); d=np.abs(X-path[:,None])/s; v=b[:,None]*np.exp(-d**sharp); Y=np.where(m)[0][:,None]+0*X; X%=w; fib[Y,X]=np.maximum(fib[Y,X],v)+.18*np.minimum(fib[Y,X],v)
rg=lambda a: float(ring[int(a)%w])
draw(300,rg,1.0,1.3,1.6,.25,.65,2.); draw(420,rg,.98,.55,2.0,.30,1.0,1.6); draw(330,0.0,lambda a: rg(a)+.03,.7,.7,.3,.95,1.8)
R=ring[None,:]; Y=y[:,None]; fib+=.42*np.exp(-((Y-R)/.028)**2)*(.6+.4*nd.gaussian_filter(rng.random((h,w)),(4,14),mode=('nearest','wrap')).clip(.4,.6)/.5)
pit=np.zeros((h,w),np.float32)      # pits: long lens shapes that open beside the ring, and gaps between bundles
yy,xx=np.mgrid[0:h,0:w].astype(np.float32)
for _ in range(17):
    a=rng.uniform(0,w); ln=rng.uniform(.07,.20); wd=w/360*rng.uniform(1.6,4.2); c=rg(a)+.035+ln*.8; dx=np.minimum(np.abs(xx-a),w-np.abs(xx-a))/wd; dy=(yy/h-c)/ln; pit=np.maximum(pit,np.clip(1.15-(dx/np.maximum(1-dy**2,.02)**.8)**2-dy**2*.8,0,1)*rng.uniform(.5,1))
fib*=1-.80*pit
n=lambda sy,sx:(lambda q:(q-q.mean())/q.std())(nd.gaussian_filter(rng.normal(size=(h,w)).astype(np.float32),(sy,sx),mode=('nearest','wrap')))
fur=sum(np.exp(-((Y-(c+wav(w,.010,2)[None,:]))/.010)**2)*np.clip(n(9,70)*.7+.2,0,1) for c in (.62,.74,.85))      # folds round the eye, broken
pit=np.clip(pit*.9+.30*fur+.16*np.clip(n(3,3),0,3)*np.clip(n(30,90),0,1),0,1)
cl=np.clip(.5+.17*n(26,95)+.10*n(12,28)+.05*n(5,7),0,1); fl=np.clip(n(4,6)-2.35,0,1)*np.clip(1.2-Y,0,1); cl=np.clip(cl+.7*fl,0,1)
o=np.stack([np.clip(fib,0,1),pit,cl],2); o=o.reshape(H,SS,W,SS,3).mean((1,3)); Image.fromarray((o*255+.5).astype(np.uint8)).save(sys.argv[1]); print(o.mean((0,1)).round(3))
