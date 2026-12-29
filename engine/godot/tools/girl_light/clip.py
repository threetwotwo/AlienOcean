"""Where one part of her goes through another while she moves.
  clip.py parts RIGGED.pkl HAIR.raw PARTS.npz        once after rig.py (and locks.py): her near mesh with the name of every part
  clip.py glb GIRL.glb OLD_PARTS.npz PARTS.npz       the same for a finished body (suit_fine/make.py), names from an earlier one
  clip.py DUMP.bin PARTS.npz [TOP]                   measures; env EACH=n every n-th pose, JOBS=4
DUMP.bin comes from tools/girl_clip_dump.gd: how her joints and locks stand in each picture. Skin, suit and hair are bent here as the game bends them, every pair of triangles that cut each
other is found, what is sewn into each other in the made pose is left out, and of the rest the length of the cut that can be SEEN from outside is added up, in mm.
Prints for each pair of parts: in how many poses, how deep, how long the cut, when. What it lists has to be cured in neck.py, low.py, rig.py, locks.py, girl_hair.gd, or in the pose (body_rig.gd)."""
import sys,os,json,pickle,time,numpy as np,bpy
from mathutils.bvhtree import BVHTree; from scipy.spatial import cKDTree
g3=lambda v:np.stack([-v[...,0],v[...,2],v[...,1]],-1)
REG=[('hand',('hand','index','middle','ring','pinky','thumb')),('forearm',('lowerarm',)),('upperarm',('upperarm',)),('thigh',('thigh',)),('calf',('calf',)),('boot',('foot','ball')),('neck',('neck',)),('head',('head','eye','lid','jaw')),('torso',('spine','pelvis','clavicle','root'))]
GROUP={**{k:'pack' for k in 'pack packrim packwall light lightrim thr thrband thrlip thrin thrglow petal0 petal1 petal2 petal3 petal4'.split()},**{k:'phones' for k in 'cap capslot caplight cushion hinge pad band chinband gasket'.split()},**{k:'face' for k in 'lash moist brow lipin throat teeth tongue'.split()},
    'pocketbtn':'pocket','skin_head':'head','cord':'jacket','hem':'jacket','wristring_l':'cuff_l','wristline_l':'cuff_l','wristring_r':'cuff_r','wristline_r':'cuff_r','sole_l':'suit boot_l','sole_r':'suit boot_r'}
def region(b):
    for r,k in REG:
        if b.startswith(k): return r+(b[-2:] if b[-2:] in ('_l','_r') and r!='torso' else '')
    return b
def hair_raw(path):      # the near mesh of locks.py: points, triangles, joints, weights
    b=open(path,'rb').read(); k=int(np.frombuffer(b,'<u4',1)[0]); m=json.loads(b[4:4+k])['meshes'][0]; n,t=m['n'],m['t']; o=4+k; g=lambda a,c,ty: np.frombuffer(b,ty,n*c,o+4*n*a).reshape(n,c)
    return g(0,3,'<f4'),np.frombuffer(b,'<i4',t*3,o+4*n*34).reshape(t,3),g(18,8,'<i4'),g(26,8,'<f4')
def parts(rig,hair,out):
    d=pickle.load(open(rig,'rb')); B=list(d['BONES']); V=[];T=[];W=[];L=[];E=[]; o=0
    for g in ('suit','skin'):
        q=d['G'][g]; V.append(g3(q['V'])); T.append(q['T']+o); W.append(q['Wt']); E.append(q['eased'][0] if q.get('eased') is not None else np.zeros(len(q['V']))); o+=len(q['V']); dom=[region(B[i]) for i in q['Wt'].argmax(1)]
        for t,p in zip(q['T'],q['pid']): n=q['names'][p]; L.append('suit '+dom[t[0]] if n=='suit' else 'neck skin' if n=='skin_head' and dom[t[0]] in('neck','torso') else GROUP.get(n,n))
    V,T,W=np.vstack(V),np.vstack(T),np.vstack(W); k=np.argsort(-W,1)[:,:4]; w=np.take_along_axis(W,k,1); w/=w.sum(1)[:,None]; hv,ht,hb,hw=hair_raw(hair)
    c=d['G']['suit'].get('cloth'); m=len(V)-(len(c[0]) if c else 0); np.savez_compressed(out,cm=np.vstack([c[0],np.zeros((m,2))]).astype(np.float32) if c else np.zeros((len(V),2)),lo=np.r_[c[1],np.zeros(m)].astype(np.float32) if c else np.zeros(len(V)),V=V.astype(np.float32),T=T.astype(np.int32),K=k.astype(np.uint8),W=w.astype(np.float32),L=np.array(L),E=np.concatenate(E).astype(np.float32),B=np.array(B),hv=hv,ht=ht,hb=hb.astype(np.int16),hw=hw); print(out,os.path.getsize(out)//1024,'KB',len(T),'+',len(ht),'triangles')
def parts_glb(glb,old,out):      # the same, from the finished body: the names of the parts come from the PARTS file of an earlier body, by place (hair, face and pack are its own)
    from glb import G; g=G(glb); z=dict(np.load(old)); names=[g.j['nodes'][i]['name'] for i in g.j['skins'][0]['joints']]; B=[str(b) for b in z['B']]; B+=[n for n in names if n not in B]; col=np.array([B.index(n) for n in names]); tree=cKDTree(z['V'][z['T']].mean(1)); V=[];T=[];K=[];W=[];M=[];O=[]; o=0
    for lod in ('girl_suit_LOD0','girl_skin_LOD0','girl_hands_LOD0'):
        m=g.mesh(lod); n=len(m['POSITION']); V.append(m['POSITION']); T.append(m['idx'].astype(int)+o); K.append(col[m['JOINTS_0'].astype(int)]); W.append(m['WEIGHTS_0']); o+=n; suit='suit' in lod; M.append(m['TEXCOORD_1'] if suit else np.zeros((n,2))); O.append(m['COLOR_0'][:,3] if suit else np.zeros(n))
    V,T,K,W=np.vstack(V),np.vstack(T),np.vstack(K),np.vstack(W)
    z.update(V=V.astype(np.float32),T=T.astype(np.int32),B=np.array(B),K=K.astype(np.uint8),W=(W/W.sum(1)[:,None]).astype(np.float32),cm=np.vstack(M).astype(np.float32),lo=np.concatenate(O).astype(np.float32),L=z['L'][tree.query(V[T].mean(1))[1]],E=np.zeros(len(V),np.float32)); np.savez_compressed(out,**z); print(out,len(T),'triangles')
def cut(A,B):      # the line in which two triangles cross: its two ends
    n1=np.cross(A[:,1]-A[:,0],A[:,2]-A[:,0]); n2=np.cross(B[:,1]-B[:,0],B[:,2]-B[:,0]); d=np.cross(n1,n2); dl=np.linalg.norm(d,axis=1); d=d/np.maximum(dl,1e-20)[:,None]
    def span(X,n,o):
        s=((X-o[:,None])*n[:,None]).sum(2); lo=np.full(len(X),np.inf); hi=np.full(len(X),-np.inf); P=np.zeros((len(X),2,3))
        for i,j in((0,1),(1,2),(2,0)):
            m=s[:,i]*s[:,j]<0; t=np.where(m,s[:,i]/np.where(m,s[:,i]-s[:,j],1),0)[:,None]; q=X[:,i]+(X[:,j]-X[:,i])*t; v=(q*d).sum(1); a=m&(v<lo); lo[a]=v[a]; P[a,0]=q[a]; a=m&(v>hi); hi[a]=v[a]; P[a,1]=q[a]
        return lo,hi,P
    l1,h1,P1=span(A,n2,B[:,0]); l2,h2,P2=span(B,n1,A[:,0]); ok=(np.minimum(h1,h2)>np.maximum(l1,l2))&(dl>1e-16); u=lambda n:n/np.maximum(np.linalg.norm(n,axis=1),1e-20)[:,None]
    return ok,np.where((l1>l2)[:,None],P1[:,0],P2[:,0]),np.where((h1<h2)[:,None],P1[:,1],P2[:,1]),u(n1),u(n2)
def seen(p,n1,n2,trees):      # a cut is seen when, looking along some way that both surfaces face, nothing stands before it
    b=n1+n2; l=np.linalg.norm(b,axis=1); r=np.zeros(len(p),bool); s=np.cross(n1,n2); s/=np.maximum(np.linalg.norm(s,axis=1),1e-9)[:,None]
    for i in np.flatnonzero(l>.15):
        m=b[i]/l[i]; o=p[i]+m*.0015
        for a in (0,.7,-.7,1.4,-1.4):
            v=m+a*s[i]; v=v/np.linalg.norm(v)
            if all(t.ray_cast(o,v,3.)[0] is None for t in trees): r[i]=True; break
    return r
NU,NV=8,6; SL=np.array([.52,.39,.39,.535,.535]); sm=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
def cloth(X,cm,lo,q):      # her suit as cloth, point by point as look/girl_light.gdshader lays it; q = what suit_cloth.gd gave in that picture
    q=q.reshape(-1,4).astype(float); D,mid,fold,f2=q[:240,:3],q[270:282],q[282:286],q[286:290]; i=np.flatnonzero(lo>.004); X=X.copy(); p=X[i]; at=cm[i].astype(float); sh=np.floor(at[:,0]).astype(int); u=(at[:,0]%1)*NU; v=np.clip(at[:,1],0,1)*NV-.5; iu,iv=np.floor(u),np.floor(v); fu,fv=u-iu,v-iv
    bs=lambda f:np.stack([(1-f)**3,4-6*f*f+3*f**3,4-6*(1-f)**2+3*(1-f)**3,f**3],1)/6; wu,wv=bs(fu),bs(fv); d=0
    for j in range(4):
        r=np.clip(iv.astype(int)+j-1,0,NV-1)
        for k in range(4): d=d+D[(sh*NV+r)*NU+(iu.astype(int)+k-1)%NU]*(wv[:,j]*wu[:,k])[:,None]
    p=p+d*lo[i,None]; r0,r1=np.clip(iv.astype(int),0,NV-1),np.clip(iv.astype(int)+1,0,NV-1); f=np.clip(fv,0,1)[:,None]
    m=sh>=3; a=(sh[m]-3)*NV; pl=mid[a+r0[m]]*(1-f[m])+mid[a+r1[m]]*f[m]; h=np.maximum(pl[:,3]-(p[m]*pl[:,:3]).sum(1),0)*sm(.02,.10,at[m,1]); p[m]+=pl[:,:3]*h[:,None]
    m=sh>=1; pl=fold[sh[m]-1]; k=f2[sh[m]-1]; t=at[m,1]*SL[sh[m]]-k[:,1]; sg=np.where(t<0,1.,-1.); h=np.maximum(.001-sg*((p[m]*pl[:,:3]).sum(1)-pl[:,3]),0)*k[:,0]*sm(.020,.055,np.abs(t)); p[m]+=pl[:,:3]*(sg*h)[:,None]; X[i]=p; return X
class Body:
    def __init__(s,dump,pt):
        z=np.load(pt); s.V,s.T,s.K,s.W,s.L,B=[z[k] for k in ('V','T','K','W','L','B')]; s.V=s.V.astype(float); s.HV,s.HT,s.HB,s.HW=[z[k] for k in ('hv','ht','hb','hw')]; s.B=[str(b) for b in B]; s.ids=sorted(set(s.L)); s.Li=np.array([s.ids.index(x) for x in s.L]); s.mid=s.V[s.T].mean(1)
        f=open(dump,'rb'); hd=json.loads(f.read(int(np.frombuffer(f.read(4),'<u4')[0]))); s.nb,s.nh=len(hd['bones']),hd['hair']; s.nc=hd.get('cloth',0) if 'cm' in z else 0; s.cm,s.lo=(z['cm'],z['lo']) if 'cm' in z else (None,None); s.R=np.frombuffer(f.read(),'<f4').reshape(-1,1+12*(s.nb+s.nh)+hd.get('cloth',0)+hd.get('pack',0)); s.C=s.R[:,1+12*(s.nb+s.nh):][:,:hd.get('cloth',0)]; s.R=s.R[:,:1+12*(s.nb+s.nh)]; s.col=[hd['bones'].index(b) for b in s.B]; s.land=hd['course']=='land'; s.HL=np.full(len(s.HT),'hair')
        t0=BVHTree.FromPolygons(s.V.tolist(),s.T.tolist()); P=np.array(t0.overlap(t0)); P=P[(s.Li[P[:,0]]!=s.Li[P[:,1]])|(np.linalg.norm(s.mid[P[:,0]]-s.mid[P[:,1]],axis=1)>.004)]; key=s.Li[P[:,0]]*1000+s.Li[P[:,1]]; s.sewn={k:cKDTree(s.mid[P[key==k,0]]) for k in np.unique(key)}
    def mats(s,i): M=s.R[i][1:].reshape(-1,4,3).astype(float); return M[:s.nb][s.col],M[s.nb:]
    def pose(s,i):
        M,H=s.mats(i); X=sum(s.W[:,j,None]*(np.einsum('ni,nij->nj',s.V,M[s.K[:,j]][:,:3])+M[s.K[:,j]][:,3]) for j in range(4)); Y=sum(s.HW[:,j,None]*(np.einsum('ni,nij->nj',s.HV,H[s.HB[:,j]][:,:3])+H[s.HB[:,j]][:,3]) for j in range(s.HB.shape[1])); X=cloth(X,s.cm,s.lo,s.C[i]) if s.nc and os.environ.get('STIFF') is None else X; return X,Y
    def at(s,i,bone,p=None): M=s.mats(i)[0][s.B.index(bone)]; q=s.rest(bone) if p is None else p; return q@M[:3]+M[3]
    def rest(s,bone): k=s.B.index(bone); m=(s.K[:,0]==k); return s.V[m].mean(0)
    def yaw(s,i): M=s.mats(i)[0][s.B.index('pelvis')][:3]; f=np.array([0,0,-1.])@M+np.array([0,1.,0])@M; return np.arctan2(-f[0],-f[2])      # which way she faces, standing or lying in the water
    def is_sewn(s,i,j):
        r=np.zeros(len(i),bool); key=s.Li[i]*1000+s.Li[j]
        for k in np.unique(key):
            if k in s.sewn: m=key==k; r[m]=s.sewn[k].query(s.mid[i[m]])[0]<.014
        return r
    def cuts(s,i):      # [(part, part, line start, line end, mm, seen, triangle, triangle)]: her own parts, then hair against her
        X,Y=s.pose(i); tr=BVHTree.FromPolygons(X.tolist(),s.T.tolist()); th=BVHTree.FromPolygons(Y.tolist(),s.HT.tolist()); O=np.array(tr.overlap(tr)); O=O[O[:,0]<O[:,1]]; a,b=O.T; keep=~(s.is_sewn(a,b)|s.is_sewn(b,a))&(np.linalg.norm(s.mid[a]-s.mid[b],axis=1)>.012)
        Oh=np.array(th.overlap(tr)).reshape(-1,2); rows=[]
        for A,TA,LA,a,b in ((X,s.T,s.L,a[keep],b[keep]),(Y,s.HT,np.full(len(s.HT),'hair'),Oh[:,0],Oh[:,1])):
            ok,S,E,n1,n2=cut(A[TA[a]],X[s.T[b]]); ln=np.linalg.norm(E-S,axis=1)*1000; m=ok&(ln>.05); a,b,S,E,n1,n2,ln=[q[m] for q in (a,b,S,E,n1,n2,ln)]; rows.append((LA[a],s.L[b],S,E,ln,seen((S+E)/2,n1,n2,(tr,th)),a,b))
        return rows
    def deep(s,i,rows):      # {(part, part): mm}: how far the one stands in the other, straight in from its surface, close to a cut that shows
        X,Y=s.pose(i); d={}
        for k,(a,b,S,E,ln,v,_,_) in enumerate(rows):
            for x,y in sorted(set(zip(a[v].tolist(),b[v].tolist()))):
                key=(x,y) if k or x<y else (y,x); m=v&(((a==x)&(b==y))|((a==y)&(b==x)&(k==0))); c=cKDTree(S[m]); best=d.get(key,0)
                for (P,TP,LP,n1),(Q,TQ,LQ,n2) in (((Y if k else X,s.HT if k else s.T,s.HL if k else s.L,x),(X,s.T,s.L,y)),((X,s.T,s.L,y),(Y if k else X,s.HT if k else s.T,s.HL if k else s.L,x))):
                    if x==y and not k: continue
                    u=np.unique(TP[LP==n1]); u=u[c.query(P[u],distance_upper_bound=.05)[0]<.05]; tq=TQ[LQ==n2]; tr=BVHTree.FromPolygons(Q.tolist(),tq.tolist())
                    for p in P[u]:
                        loc,n,_,r=tr.find_nearest(p,.06)
                        if loc is None or r<.001: continue
                        w=(p[0]-loc[0])*n[0]+(p[1]-loc[1])*n[1]+(p[2]-loc[2])*n[2]
                        if w<-.7*r: best=max(best,-w*1000)
                d[key]=best
        return d
D=None
def one(i):
    d={}; R=D.cuts(i)
    for k,(a,b,S,E,ln,v,_,_) in enumerate(R):
        for x,y,l in zip(a[v],b[v],ln[v]): key=(x,y) if k or x<y else (y,x); d[key]=d.get(key,0)+l
    return float(D.R[i,0]),d,D.deep(i,R)
def main(dump,pt,top=40):
    global D; D=Body(dump,pt); import multiprocessing as mp; I=range(0,len(D.R),int(os.environ.get('EACH','1')))
    with mp.get_context('fork').Pool(int(os.environ.get('JOBS','4'))) as p: res=p.map(one,I,chunksize=2)
    tab={}; [tab.setdefault(k,[]).append((e[k],l,t)) for t,d,e in res for k,l in d.items() if l>2]; tot=[sum(d.values()) for _,d,_ in res]; print('%d poses, cuts that show: %.0f mm a pose, worst %.0f mm at %.2f s'%(len(res),np.mean(tot),max(tot),res[int(np.argmax(tot))][0]))
    print('%-38s %6s %8s %8s %8s'%('goes through','poses','deepest','deep','cut mm'))      # deepest mm at all, deepest mm in the middle pose of those where it shows, mean length of the cut
    for k,v in sorted(tab.items(),key=lambda q:-sum(x[0]*x[1] for x in q[1]))[:int(top)]:
        print('%-38s %5d%% %8.1f %8.1f %8.0f  deepest at %.2f s'%(' x '.join(k),round(100*len(v)/len(res)),max(v)[0],np.median([x[0] for x in v]),np.mean([x[1] for x in v]),max(v)[2]))
if __name__=='__main__': parts(*sys.argv[2:5]) if sys.argv[1]=='parts' else parts_glb(*sys.argv[2:5]) if sys.argv[1]=='glb' else main(*sys.argv[1:4])
