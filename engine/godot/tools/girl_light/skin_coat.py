# HER SKIN'S COAT (28 Dec 2026), in thin layers like a fish's: under the artist's paint lie blood (warm: cheeks, nose, ears, lids, finger ends, knuckles), a yellow layer (brow, neck: where the sun gets to),
# and thin skin where little blood is near and it leans to a cool grey green (temples, round the mouth, under the eyes); every one of them in uneven clouds at three sizes, never a flat field.
# On her neck, cheeks and jaw the clouds are only a breath (28 Dec 2026, Gary: "Shoulder armpit neck cheeks need to be cleaner"): in deep blue water a warm cloud beside a cool one read as a smear.
# Then how moist it is from place to place, and how thin (ears, wings of the nose, fingers: the sun comes through).
import numpy as np, numba as nb
@nb.njit(cache=True)
def _h(i,j,k,s): 
    v=(i*73856093)^(j*19349663)^(k*83492791)^(s*2654435761); v=(v^(v>>13))*1274126177; v=v^(v>>16); return (v&0xffff)/65535.
@nb.njit(parallel=True,cache=True)
def noise(p,cell,s):
    o=np.empty(len(p),np.float32)
    for q in nb.prange(len(p)):
        x=p[q,0]/cell; y=p[q,1]/cell; z=p[q,2]/cell; i=int(np.floor(x)); j=int(np.floor(y)); k=int(np.floor(z)); a=x-i; b=y-j; c=z-k; a=a*a*(3-2*a); b=b*b*(3-2*b); c=c*c*(3-2*c); v=0.
        for di in (0,1):
            for dj in (0,1):
                for dk in (0,1): v+=_h(i+di,j+dj,k+dk,s)*(a if di else 1-a)*(b if dj else 1-b)*(c if dk else 1-c)
        o[q]=2*v-1
    return o
def warp(p,cell,amt,s): return p+amt*np.stack([noise(p,cell,s),noise(p,cell,s+1),noise(p,cell,s+2)],1)
g=lambda d,r:np.exp(-(d/r)**2)
K_NOSE=.70      # the artist painted the tip of her nose pink already
def face(p,n):
    a=np.abs(p[:,0]); q=np.stack([a,p[:,1],p[:,2]],1); D=lambda x,y,z,k=(1,1,1):np.linalg.norm((q-[x,y,z])*k,axis=1)
    w=warp(q,.018,.0045,11); Dw=lambda x,y,z,k=(1,1,1):np.linalg.norm((w-[x,y,z])*k,axis=1)
    blood=.95*g(Dw(.058,1.392,-.150,(1.,1.12,.7)),.030)+.50*g(Dw(.030,1.388,-.175,(.8,1.2,.7)),.020)+.95*K_NOSE*g(Dw(0,1.388,-.206),.0165)+.80*g(Dw(.018,1.380,-.180),.010)      # cheeks run into the nose, its tip and its wings
    blood+=1.05*g(np.maximum(.108-w[:,0],0),.010)*g(np.maximum(np.abs(w[:,1]-1.425)-.03,0),.02)+.28*g(Dw(0,1.284,-.165),.018)+.06*np.exp(-((D(.0545,1.445,-.160)-.027)/.007)**2)*(p[:,2]<-.12)+.10*g(Dw(0,1.355,-.196),.008)
    yellow=.85*g(np.maximum(1.475-w[:,1],0),.022)*(w[:,2]<-.02)+.30*np.clip((1.285-p[:,1])/.07,0,1)
    cool=.75*g(Dw(0,1.312,-.170,(1.,1.,1.)),.017)+.65*g(Dw(.030,1.335,-.160),.013)+.55*g(Dw(.050,1.412,-.158,(.6,1.8,1)),.018)+.7*g(Dw(.094,1.455,-.110),.026)+.35*g(Dw(0,1.442,-.186,(1.4,1,1)),.011)
    moist=.40-.08*g(D(0,1.40,-.200,(1.6,.45,1)),.014)-.30*g(D(0,1.357,-.195,(.6,1.2,.6)),.009)+.30*g(D(0,1.52,-.17,(.7,1,1)),.030)+.12*g(D(0,1.29,-.17),.014)+.35*np.exp(-((D(.0545,1.445,-.160)-.026)/.006)**2)-.12*g(D(.062,1.385,-.145),.022)
    return blood,yellow,cool,moist
def hand(p,n,tips,knuck,palm):
    d_t=np.min([np.linalg.norm(p-t,axis=1) for t in tips],0); d_k=np.min([np.linalg.norm(p-k,axis=1) for k in knuck],0) if len(knuck) else np.full(len(p),9.)
    w=.003*noise(p,.012,5); blood=.55*g(np.maximum(d_t+w-.006,0),.010)+.45*g(np.maximum(d_k+w-.004,0),.007)*(1-palm)+.35*palm; yellow=.5*(1-palm); cool=.55*(1-palm)*g(np.maximum(.018-d_k,0),.008)*(d_t>.03); moist=.42+.12*palm-.05*(1-palm); return blood,yellow,cool,moist
# what each layer takes out of white light, as dye (red, green, blue)
KB=np.array([.030,.300,.265]); KY=np.array([.035,.075,.300]); KC=np.array([.215,.075,.090])
def layers(p,n,f,K):
    b,y,c,mo=f; c1=noise(warp(p,.012,.003,31),.011,41); c2=noise(warp(p,.005,.0013,51),.0046,61); c3=noise(p,.0019,71); c4=noise(p,.00085,81)
    k=K.get('cloud',1.); z=K.get('zone',1.); b=b*z; c=c*K.get('cool',1.); blood=np.maximum(b*(1+.30*k*c1+.22*k*c2)+k*(.150*c1+.105*c2+.060*c3),-.35); yel=np.maximum(y*(1+.25*k*c2)+k*.10*noise(p,.016,91),-.2); cool=np.maximum(c*(1+.3*k*c1)+k*.10*noise(p,.0085,101),-.15)
    s=K.get('coat',1.); od=s*(blood[:,None]*KB+yel[:,None]*KY+cool[:,None]*KC)+s*.022*K.get('grain',1.)*c4[:,None]
    mo=np.clip(mo+K.get('grain',1.)*(.10*c1+.12*c2+.12*c4),0.02,1.); return od,mo
@nb.njit(parallel=True,cache=True)
def thick(P,N,mx):
    o=np.full(len(P),mx)
    for i in nb.prange(len(P)):
        for j in range(len(P)):
            r0=P[j,0]-P[i,0]; r1=P[j,1]-P[i,1]; r2=P[j,2]-P[i,2]; l=np.sqrt(r0*r0+r1*r1+r2*r2)
            if l<.0008 or l>o[i]: continue
            if -(r0*N[i,0]+r1*N[i,1]+r2*N[i,2])>.80*l and N[i,0]*N[j,0]+N[i,1]*N[j,1]+N[i,2]*N[j,2]<-.1: o[i]=l
    return o
