"""Game version of the girl, step 1: every finished piece of the dressed girl in the pose REST -> a light piece whose points are points of the full one
(so colours, shapes of the face and weights carry over point for point). low.py  (env TRI = share of the triangle budget, 1)"""
import sys,os,pickle,time,numpy as np,importlib.util
sys.path.insert(0,'/home/user/gd')
import facerig,mouthform as MF,baggy
from girl import J,PP
from lib import ss
from place import tri,outward
import body as B
spec=importlib.util.spec_from_file_location('lods','/home/user/alienocean/creatures/maker/creature_maker/blender/lods.py'); LODS=importlib.util.module_from_spec(spec); spec.loader.exec_module(LODS)
T0=time.time(); K=float(os.environ.get('TRI','1')); worn=pickle.load(open('/tmp/worn_REST.pkl','rb'))
SUIT={'suit':15000,'jacket':3200,'hem':900,'cord':800,'belt':900,'strap':700,'petal':160,'pack':1500,'packrim':700,'packwall':1100,'light':80,'lightrim':200,'cuff':700,'collar':1500,'thr':200,'thrband':240,'thrlip':260,'thrin':60,'thrglow':60,'wristring':640,'wristline':400,'patch':120,'pocket':160,'pocketbtn':40,'sole':1000,
 'band':900,'chinband':700,'pad':700,'cushion':400,'hinge':160,'cap':220,'capslot':70,'caplight':50,'gasket':700}
SKIN={'skin_head':17500,'skin_hands':8000,'lipin':1700,'throat':300,'teeth':500,'tongue':150,'lash':700,'brow':1100,'moist':120}
SKIP=('eye','filmcornea','eyeframe','eyeball','film_b','lamp','lampspot','strands','hair','film_rim')
def key(n):
    for t in (SUIT,SKIN):
        for k in sorted(t,key=len,reverse=True):
            if n==k or n.startswith(k+'_') or (k=='petal' and n.startswith(k)): return k,t[k],t is SKIN
    return None
def near(V,c=(0,-.200,1.350 if os.environ.get('FACE','child')=='film' else 1.358),a=1.6,r=.055):      # nose and lips swollen for the simplifier, so that it counts a millimetre there as 2.6: the bridge of her nose came out 2 mm off, a lump in profile
    d=V-np.array(c); return np.array(c)+d*(1+a*np.exp(-(d**2).sum(1)/r**2))[:,None]
def light(V,T,N,C,n,wC=0.35,err=0.05,tight=False,face=False):
    if len(T)<=n: return T
    if face: V=near(V)
    if tight: V=V+N*3e-5; wC=0      # the cuff's knit is folded flat on itself: two sheets in one place, which the simplifier will not touch
    _,fi,iv=np.unique(np.round(V*1e6).astype(np.int64),axis=0,return_index=True,return_inverse=True); T=fi[iv.ravel()][T]; T=T[(T[:,0]!=T[:,1])&(T[:,1]!=T[:,2])&(T[:,0]!=T[:,2])]      # points with one place are one point for the simplifier
    o=LODS.simplify_attr(T.reshape(-1).astype(np.uint32),V.astype(np.float32),np.hstack([N,C]).astype(np.float32),([0.02]*3+[0.1]*3 if tight else [0.4]*3+[wC]*3),np.zeros(len(V),np.uint8),int(n)*3,err); return o.reshape(-1,3).astype(np.int64)
def bold(V,T,sides=5,every=10,fat=3.2):
    """brows and lashes: a few hundred single hairs turn into dots at the game's picture size. Keep one in ten or so, spread evenly, and make it a stroke"""
    rings=9 if len(V)==3780 else 7; s=sides*rings; n=len(V)//s; P=V.reshape(n,rings,sides,3); c=P.mean(2,keepdims=True); m=c[:,rings//2,0]; d=np.full(n,9.); k=[int(np.argmin(m[:,0]))]
    for _ in range(max(1,n//every)-1): d=np.minimum(d,np.linalg.norm(m-m[k[-1]],axis=1)); k.append(int(np.argmax(d)))
    keep=np.zeros(n,bool); keep[k]=True; return (c+(P-c)*fat).reshape(-1,3),T[keep[T[:,0]//s]]
def sewn(ps):
    """armpit, sleeve ends and trousers made clean first (sew.py); the new cuffs come as a light piece with a dense one to take its ribs from"""
    import sew
    by={p[0]:list(p) for p in ps if p[0] in ('suit','wristring_l','wristring_r','cuff_l','cuff_r','skin_hands')}; s=by['suit']; V=np.asarray(s[1],float); T=outward(V,tri(s[2]).astype(np.int32)).astype(np.int64); C=sew.plain(V,np.asarray(s[3],float)[:,:3]); V,C=sew.gusset(V,T,C)
    r={k:np.asarray(by['wristring_'+k][1],float) for k in 'lr'}; T=sew.trim(V,T,r.values()); h=np.asarray(by['skin_hands'][1],float); KNIT.update({'cuff_'+k:sew.cuffs(r[k],h[h[:,0]*r[k][:,0].mean()>0],np.array([.60,.186,.015])) for k in 'lr'}); 
    import ease,weights as WG; WG.fasten([(p[0],np.asarray(p[1],float)[::7]) for p in ps if p[0].startswith(('collar','belt','pack','petal'))])      # cloth for a raised arm and a long stride, which the film model's low arms and closed legs hid
    V,T,C,EASED['suit']=ease.ease(V,T,C,lambda X,t: light(X,t,B.normals(X,t),np.zeros((len(X),3)),90000,wC=0,err=.02))
    s[1],s[2],s[3]=V,T,C; out=[]
    for p in ps:
        if p[0]=='suit': p=tuple(s)
        elif p[0]=='jacket': p=list(p); V=np.asarray(p[1],float); T=outward(V,tri(p[2]).astype(np.int32)).astype(np.int64); p[1],p[3]=sew.crumbs(V,T,np.asarray(p[3],float)[:,:3],'jacket'); p[2]=T; p=tuple(p)
        out.append(p)
    return out
KNIT={}; EASED={}
def main():
    ps=worn
    lay0=MF.lay; MF.lay=lambda s,V2,c:(lay0(s,V2,c)[0],None)      # the game's mouth keeps the points of the closed one: no walls are cut
    old=os.environ.get('FACE','child')=='film'      # film = the head of headsdf.py and facerig.py, before 26 Dec 2026
    if old: fr=facerig.load(); warm=dict(facerig.EXPR['warm']); mk=lambda **k: fr.make(dict(warm,**k)); base=mk()
    else: import childface; fr=childface.load(); mk=lambda **k: fr.make(k); base=mk()
    SH=dict(eye_close_l=dict(lidup_l=1.0,lidlo_l=0.55),eye_close_r=dict(lidup_r=1.0,lidlo_r=0.55),mouth_open=dict(jaw=.45,upper=.45,lower=.25,tongue=-1.0),brow_raise=dict(browin=1.2,browout=1.2,browout_l=1.2,browout_r=1.2,lidup=-0.75),brow_knit=dict(browdn=1.0,browin=1.0,browout_l=-.4,browout_r=-.4),smile=dict(smile_l=1.0,smile_r=1.0,cheek=1.7,lidlo=.9),squint=dict(lidup=.35,lidlo=1.0))
    SH=SH if old else fr.SHAPES; sh={n:mk(**k) for n,k in SH.items()}; print('faces',round(time.time()-T0))
    hk=PP.get('head_k',1.07) if old else 1.; out=[]; bi={}
    only=os.environ.get('ONLY')=='head'      # the suit of the run before stays
    if only: import newface; out=[q for q in pickle.load(open('/tmp/low.pkl','rb')) if not newface.is_head(q['name'])]; use=[p for p in ps if newface.is_head(p[0])]
    for p in (use if only else sewn(ps)):
        n=p[0]
        if n in SKIP or n.startswith(('film','eyeframe','eyeball','strands')): continue
        k=key(n)
        if n in KNIT: (V,N,C,T),(hV,hN,hC,_)=KNIT[n]; out.append(dict(name=n,kind=p[5],skin=False,V=V,N=N,C=C,T=T,full=False,hi=(hV.astype(np.float32),hN.astype(np.float32),hC.astype(np.float32)))); print('%-12s new -> %6d'%(n,len(T))); continue
        if k is None: print('left out',n); continue
        V=np.asarray(p[1],float); T=tri(p[2]).astype(np.int64); T=T[(T[:,0]!=T[:,1])&(T[:,1]!=T[:,2])&(T[:,0]!=T[:,2])]; T=outward(V,T.astype(np.int32)).astype(np.int64); N=B.normals(V,T); C=np.asarray(p[3],float); C=np.tile(C,(len(V),1)) if C.ndim==1 else C[:,:3]
        if n=='cord': T=T[(V[T][:,:,2]>.7285).all(1)]      # their lowest cm folds over itself under the band's edge
        if n=='tongue': C=C*np.array([.62,.48,.48] if old else [.27,.20,.22])      # it lies in the dark of the mouth
        stroke=n in ('brow','lash') and len(V) in (9100,3780)
        if n=='lipin': C=C*np.array([.42,.30,.30])      # the lips' inner walls: lit orange, they drew a dotted line along the mouth from 3 m
        if stroke: V,T=bold(V,T,every=13 if n=='brow' else 5,fat=5. if n=='brow' else 3.2); N=B.normals(V,T)
        elif n in ('brow','lash') and old: V=V+N*(.0011 if n=='brow' else .0007)      # the body under the strokes carries the shape from afar
        VS,NS=baggy.for_low(ps,n,V,N,T,(lambda e:(e['mask'],e['K'],e['W']))(EASED[n]) if n in EASED else None) if n in ('suit','jacket') else (V,N)      # their triangles are picked on the padded shape (baggy.py)
        grid=None
        if n=='skin_head' and not old: L,grid=fr.light(int(k[1]*K),('eye_close_l','eye_close_r','eye_up_l','eye_up_r','mouth_open','smile'))
        else: L=T if stroke or (not old and n in ('teeth','tongue')) else light(VS,T,NS,C,k[1]*K,err=1.0 if k[0] in ('cuff','collar') else 0.05,tight=k[0] in ('cuff','collar'),face=n=='skin_head')
        u=np.unique(L); m=np.full(len(V),-1); m[u]=np.arange(len(u)); q=dict(name=n,kind=p[5],skin=k[2],V=V[u],N=N[u],C=C[u],T=m[L],full=len(L)==len(T),src=len(out))
        if n in EASED: e=EASED[n]; q.update(eased=(e['mask'][u],e['K'][u],e['W'][u]),hi=e['hi'])      # its joints come with it (ease.py)
        if grid is not None:
            if (np.cross(V[L[:,1]]-V[L[:,0]],V[L[:,2]]-V[L[:,0]])*N[L[:,0]]).sum()<0: q['T']=q['T'][:,::-1].copy(); grid['uv']=grid['uv'][:,::-1].copy()
            q['grid']=grid
        if n=='cord': import sew; q['V'],q['N'],q['C'],q['T']=sew.shut(q['V'],q['N'],q['C'],q['T'])
        if not q['full'] and n not in EASED: q['hi']=(V.astype(np.float32),N.astype(np.float32),C.astype(np.float32))
        if k[2] and n!='skin_hands':
            i=bi.get(n,0); bi[n]=i+1; b=[x for x in base if x[0]==n][i]; q['shape']={}
            if len(b[1])==len(V):
                w=ss(1.215,1.285,np.asarray(b[1])[:,2])[:,None]
                for s in SH:
                    e=[x for x in sh[s] if x[0]==n][i]; D=(np.asarray(e[1])-np.asarray(b[1]))*hk*w; q['shape'][s]=D[u]
                    if n=='skin_head': print(s,'moves up to %.1f mm'%(1e3*np.linalg.norm(D,axis=1).max()))
            else: print('no shapes for',n,len(b[1]),len(V))
        for sd in 'lr':      # half way down the straight line of a face shape runs through the eyeball: this one keeps the lid on it (girl: weight 4 w (1 - w))
            if 'eye_half_'+sd in q.get('shape',{}): q['shape']['eye_half_'+sd]=q['shape']['eye_half_'+sd]-.5*q['shape']['eye_close_'+sd]
        out.append(q); print('%-12s %8d -> %6d'%(n,len(T),len(L)))
    pickle.dump(out,open('/tmp/low.pkl','wb')); print('suit',sum(len(q['T']) for q in out if not q['skin']),'skin',sum(len(q['T']) for q in out if q['skin']),round(time.time()-T0),'s')
    ey={p[0]:p for p in ps if p[0].startswith(('eyeball','eyeframe'))}; pickle.dump(ey,open('/tmp/eyes.pkl','wb')); pickle.dump([p for p in ps if p[0]=='film'],open('/tmp/film.pkl','wb')); pickle.dump([p for p in ps if p[0].startswith(('hair','strands'))],open('/tmp/hairp.pkl','wb'))
if __name__=='__main__': main()
