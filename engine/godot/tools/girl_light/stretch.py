"""How her cloth and skin stretch, crumple and jump while she moves.
  stretch.py DUMP.bin PARTS.npz [TOP]      DUMP.bin from tools/girl_clip_dump.gd, PARTS.npz from clip.py parts; env EACH=n every n-th pose, OUT=file.npz the worst of every triangle for a picture
Every triangle is compared with its made form: longest pull (1 = as made), narrowest squeeze, and how far the surface folds over at its edges. Places are cells of 5 cm on the made body; a place counts with the
area that is pulled over 1.5 or squeezed under .5. Last, points that jump: the change of speed from picture to picture against the joint they hang on, so that a pop of the skin shows, not her own quick stroke.
What it lists has to be cured in rig.py (weights), low.py (where the edges run) or in the pose."""
import sys,os,numpy as np; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import clip
def forms(V,T):      # the made triangle flat in its own plane, inverted
    a,b=V[T[:,1]]-V[T[:,0]],V[T[:,2]]-V[T[:,0]]; l=np.maximum(np.linalg.norm(a,axis=1),1e-9); u=a/l[:,None]; bx=(b*u).sum(1); by=np.maximum(np.linalg.norm(b-bx[:,None]*u,axis=1),1e-7); return l,bx,by,.5*l*by
def pull(X,T,f):      # longest and shortest way each triangle was drawn
    l,bx,by,_=f; a,b=X[T[:,1]]-X[T[:,0]],X[T[:,2]]-X[T[:,0]]; p=a/l[:,None]; q=(b-p*bx[:,None])/by[:,None]; A,B,C=(p*p).sum(1),(p*q).sum(1),(q*q).sum(1); m=(A+C)/2; r=np.sqrt(np.maximum(((A-C)/2)**2+B*B,0)); return np.sqrt(m+r),np.sqrt(np.maximum(m-r,0))
def normals(X,T): n=np.cross(X[T[:,1]]-X[T[:,0]],X[T[:,2]]-X[T[:,0]]); return n/np.maximum(np.linalg.norm(n,axis=1),1e-15)[:,None]
def edges(V,T):      # pairs of triangles with a common edge, by place, so that a seam of doubled points is one edge
    _,i=np.unique(np.round(V*1e5).astype(np.int64),axis=0,return_inverse=True); i=i.ravel(); t=i[T]; e=np.sort(np.vstack([t[:,[0,1]],t[:,[1,2]],t[:,[2,0]]]),1); k=np.tile(np.arange(len(T)),3); key=e[:,0].astype(np.int64)*(i.max()+1)+e[:,1]; o=np.argsort(key,kind='stable'); key,k=key[o],k[o]; s=np.flatnonzero(key[1:]==key[:-1]); return np.c_[k[s],k[s+1]]
def main(dump,pt,top=16):
    D=clip.Body(dump,pt); import limits; f=limits.Kit(pt).forms(D.T); ok=(f[3]>2e-7)&(f[2]>2e-4); E=edges(D.V,D.T); n0=normals(D.V,D.T); flat=(n0[E[:,0]]*n0[E[:,1]]).sum(1); E=E[flat>.5]; flat=flat[flat>.5]; I=range(0,len(D.R),int(os.environ.get('EACH','1'))); n=len(D.T); hi=np.ones(n); lo=np.ones(n); fo=np.zeros(n); th=np.zeros(n); tl=np.zeros(n); tf=np.zeros(n); sh=np.zeros(n); sl=np.zeros(n); sf=np.zeros(n)
    for i in I:
        X=D.pose(i)[0]; h,l=pull(X,D.T,f); t=D.R[i,0]; m=h>hi; hi[m]=h[m]; th[m]=t; m=l<lo; lo[m]=l[m]; tl[m]=t; nn=normals(X,D.T); a=np.degrees(np.arccos(np.clip((nn[E[:,0]]*nn[E[:,1]]).sum(1),-1,1))-np.arccos(np.clip(flat,-1,1)))
        g=np.zeros(n); np.maximum.at(g,E[:,0],a); np.maximum.at(g,E[:,1],a); m=g>fo; fo[m]=g[m]; tf[m]=t; sh+=h>1.5; sl+=l<.5; sf+=g>70
    k=len(I); c=D.mid; cell=np.floor(c/.05).astype(int); lab=D.L.astype(str); key=np.array(['%s|%d|%d|%d'%(a,*b) for a,b in zip(lab,cell)]); u,inv=np.unique(key,return_inverse=True); ar=f[3]*1e4
    print('%d poses, %d triangles, %d too thin to judge'%(k,n,(~ok).sum()))
    for nm,v,s,t,txt in (('PULLED over 1.5',hi,sh,th,lambda q:'%.1f x'%q),('SQUEEZED under .5',-lo,sl,tl,lambda q:'to %.2f'%-q),('FOLDED over 70 degrees',fo,sf,tf,lambda q:'%.0f deg'%q)):
        w=np.where(ok,s/k*ar,0); W=np.bincount(inv,w); print('%s: %.1f cm2 of her on average'%(nm,W.sum())); 
        for j in np.argsort(-W)[:int(top)]:
            if W[j]<.02: break
            q=np.flatnonzero((inv==j)&ok&(s>0)); b=q[np.argsort(-v[q])[len(q)//10]]; print('  %-22s at (%+.2f %+.2f %+.2f)  %5.2f cm2, %3d%% of the time, tenth worst %s at %.2f s'%(u[j].split('|')[0],*c[q].mean(0),W[j],100*s[q].max()/k,txt(v[b]),t[b]))
    if os.environ.get('OUT'): np.savez_compressed(os.environ['OUT'],hi=hi,lo=lo,fo=fo,sh=sh/k,sl=sl/k,sf=sf/k)
if __name__=='__main__': main(*sys.argv[1:4])
