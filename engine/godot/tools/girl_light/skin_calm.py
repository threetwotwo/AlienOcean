# skin_calm.py: where the painted planes rest. The green of the coat sheet holds two things: under a half = how much the light is cut in planes (0 = one long slope), over a half = thin skin the sun comes through
import sys; import os; HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
import numpy as np
from glb import G
from PIL import Image
from scipy import ndimage as nd
D=os.path.join(HERE,'../../assets/girl/light/')
what,src,dst=sys.argv[1:4]; again=len(sys.argv)>4;      # again: src is a finished sheet; only the thin skin at her temples is taken back (skin_paint.py says why)
im=np.asarray(Image.open(src).convert('RGB')).copy(); S=im.shape[0]; H=S//2
g=G(D+'girl.glb'); m=g.mesh('girl_%s_LOD0'%what); P=m['POSITION']; UV=m['TEXCOORD_0']; I=m['idx'].astype(int); pl=np.ones((S,S),np.float32)
if what=='skin':
    E=[g.mesh('girl_eye_%s'%s)['POSITION'].mean(0) for s in 'lr']; print(np.round(E,3), P.min(0),P.max(0))
    def calm(x):
        mo=np.linalg.norm((x-np.array([0,1.322,-.190]))*[.42,.80,.50],axis=1); e=np.min([np.linalg.norm(x-q,axis=1) for q in E],0); br=np.linalg.norm((x-np.array([0,1.432,-.19]))*[1.,.7,.5],axis=1)
        s=lambda v,a,b:np.clip((v-a)/(b-a),0,1)**2*(3-2*np.clip((v-a)/(b-a),0,1))
        return s(mo,.016,.050)*(.25+.75*s(e,.024,.040))*(.05+.95*s(br,.016,.046))
    n=12; w=np.array([(i/n,j/n,1-(i+j)/n) for i in range(n+1) for j in range(n+1-i)],np.float32); o=np.zeros((H,H),np.float32); c=np.zeros((H,H),np.float32); tm=np.zeros((H,H),np.float32)
    for s in range(0,len(I),20000):
        t=I[s:s+20000]; p=np.einsum('kc,tcd->tkd',w,P[t]).reshape(-1,3); u=np.einsum('kc,tcd->tkd',w,UV[t]).reshape(-1,2); q=np.clip((u*H).astype(int),0,H-1); np.add.at(o,(q[:,1],q[:,0]),calm(p)); np.add.at(c,(q[:,1],q[:,0]),1); np.add.at(tm,(q[:,1],q[:,0]),(np.abs(p[:,0])>.085)&(p[:,2]<-.070))
    ok=c>0; o[ok]/=c[ok]; tm[ok]/=c[ok]; i=nd.distance_transform_edt(~ok,return_distances=False,return_indices=True); o=o[i[0],i[1]]; tm=tm[i[0],i[1]]; pl=np.asarray(Image.fromarray(o).resize((S,S),Image.BILINEAR))
if again:
    g=im[...,1]; t_=np.asarray(Image.fromarray(tm).resize((S,S),Image.BILINEAR)); k=t_>.5; g[k]=(127.5*pl[k]+.5).astype(np.uint8); Image.fromarray(im).save(dst); print('temples',k.sum()); sys.exit()
th=im[...,1]/255.; f=np.clip((th-.03)/.08,0,1); im[...,1]=np.clip((.5*pl*(1-f)+(.5+.5*th)*f)*255+.5,0,255).astype(np.uint8); Image.fromarray(im).save(dst); print('calm share',(pl<.5).mean().round(3))
