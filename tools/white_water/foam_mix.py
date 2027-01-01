# foam_mix.py out.png [seed] : grown foam traced with a brush (29 Dec 2026, Gary: "Grown or not, whichever looks best. Maybe hybrid"). The folds are grown, as foam_veil.py grows them: a cover of foam stirred by eddies. The brush then follows those folds, as a
# painter would who has the water before him: strokes run along each fold, thick where the foam lies thick, none where the water is bare. So it is one picture, not a pattern laid over another. Same four channels as foam_veil.py and foam_paint.py, and every
# value as often as in foam_veil.py, so the physics' share of white stays what it is (AO_FOAM_TILE=foam_mix). Needs both of them beside it; about 40 s.
import sys, numpy as np, importlib.util, os
from PIL import Image
D=os.path.dirname(os.path.abspath(__file__)); out=sys.argv[1]; seed=sys.argv[2] if len(sys.argv)>2 else '5'; share=float(sys.argv[3]) if len(sys.argv)>3 else .5
def load(name):      # their functions, without their pictures
    src=open(os.path.join(D,name+'.py')).read().split('\nR=')[0]; m={'__name__':name,'__file__':name}; keep=sys.argv; sys.argv=[name,'x',seed]; exec(compile(src,name,'exec'),m); sys.argv=keep; return m
V=load('foam_veil'); P=load('foam_paint'); N=P['N']; soft=P['soft']; even=P['even']
def big(a):      # to the brush's finer canvas, by its waves
    n=a.shape[0]; f=np.fft.fftshift(np.fft.fft2(a)); q=np.zeros((N,N),complex); o=(N-n)//2; q[o:o+n,o:o+n]=f; return np.real(np.fft.ifft2(np.fft.ifftshift(q)))*(N/n)**2
def along(a,w,lean):      # along the folds, and always with the wind a little: a stroke is pulled one way
    s=soft(a,w); gx=np.roll(s,-1,1)-np.roll(s,1,1); gy=np.roll(s,-1,0)-np.roll(s,1,0); u,v=-gy,gx; q=np.sqrt((u*u+v*v).mean()); f=np.where(u<0,-1.,1.); u=soft(u*f/q,w); v=soft(v*f/q,w); return u+lean,v
def trace(g,scale,counts,w,lean):
    m=np.clip(g*1.2-.18,0,1); F=along(g,w,lean); can=.55*g**1.3
    for n,L,W,load_,cov,edge,s in ((counts[0],230,44,.70,.42,.15,3.5),(counts[1],170,22,.88,.46,.25,1.8),(counts[2],130,8,1.08,.55,.3,.9)): can=soft(P['paint'](can,m,F,n,L*scale,W*scale,load_,cov,edge),s*scale)
    return can
gR=even(big(V['stir'](9,3,14,3,20,1.7,80))); gG=even(big(V['stir'](10,7,40,7,60,1.0,200)))
R=trace(gR,.80,(420,700,300),7,.55); G=trace(gG,.36,(1700,2600,1000),3,.45)
R=even((1-share)*gR+share*even(R)); G=even((1-share)*gG+share*even(G))
s=soft(R,4.0); gx=(np.roll(s,-1,1)-np.roll(s,1,1))*.5*N/12; gy=(np.roll(s,-1,0)-np.roll(s,1,0))*.5*N/12; R=.88*R+.06; G=.88*G+.06      # (foam_veil's own spread: .09 to .91 holds nine tenths)
o=np.stack([R,G,.5+.5*np.clip(.88*gx,-1,1),.5+.5*np.clip(.88*gy,-1,1)],-1); Image.fromarray((o*255).round().astype('uint8'),'RGBA').save(out); print('spread',np.percentile(R,(5,25,50,75,95)).round(2),'slope clipped',(np.abs(gx)>1.1).mean().round(3),(np.abs(gy)>1.1).mean().round(3))
Image.fromarray(np.hstack([(R*255),(G*255)]).astype('uint8')).save('/tmp/mix.png')
