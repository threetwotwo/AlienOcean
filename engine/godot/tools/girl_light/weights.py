"""Which joints every piece of her hangs on: the joints of the body under it, and rules for what is fastened or hard. Used by rig.py (all pieces) and ease.py (the cloth laid anew under arms and between legs)."""
import sys,os,json,pickle,numpy as np; sys.path[:0]=['/home/user/gd','/home/user/gd/game']
from scipy.spatial import cKDTree; from scipy.sparse import coo_matrix,diags; import body as B
from lib import ss
HK=1.24
REP='/home/user/alienocean/engine/godot/assets/girl/route_a/'; BIND=json.load(open(REP+'girl_body_bind.json')); LEN=json.load(open(REP+'girl_route_a_lengths.json'))['measured']
BV,BF,W,J=pickle.load(open('/home/user/gd/base.pkl','rb')); g3=lambda v:np.stack([-v[...,0],v[...,2],v[...,1]],-1); un=lambda v:np.stack([-v[...,0],v[...,2],v[...,1]],-1)
body=np.array(sorted(set(i for i,w in W['body']))); nb,M=B.weights(W,J,len(BV)); M=M[body]; P0=BV[body].copy(); ok=M.sum(1)>0.5; P0,M=P0[ok],M[ok]
BONES=[b for b in BIND['bones']]; SK=[];  IX={b:i for i,b in enumerate(BONES)}; NB=len(BONES)
fr={n:np.array([BIND['bones'][n][k] for k in 'oxyz'],float) for n in BIND['bones']}
# her own neck: the base body is a child with a small head, its skull turned about a point under her jaw. m up from and behind spine_03 (audit of 25 Dec; body_lengths.gd reads the same block)
NECK=dict(base_up=.098,base_back=.034,upper_up=.183,upper_back=.024,head_up=.263,head_back=.002); _s=fr['spine_03'][0]
for n,k in (('neck_lower','base'),('neck_upper','upper'),('head','head')): fr[n][0]=[0,_s[1]+NECK[k+'_up'],_s[2]+NECK[k+'_back']]
for n,c in (('neck_lower','neck_upper'),('neck_upper','head')): y=fr[c][0]-fr[n][0]; fr[n][2]=y/np.linalg.norm(y); fr[n][3]=np.cross(fr[n][1],fr[n][2])
# her hands are 1.24 of the base body's: the finger joints stand further out on the same hand
for sd in 'lr':
    wr=g3(np.asarray(J['hand_'+sd][0],float))
    for n in fr:
        if n.endswith('_'+sd) and n.split('_')[0] in ('index','middle','ring','pinky','thumb','hand'): fr[n][0]=wr+HK*(fr[n][0]-wr)
def split(P,M_):      # the base body's joints -> ours: neck in two, forearm in four
    O=np.zeros((len(P),NB)); gp=g3(P)
    for k,b in enumerate(nb):
        w=M_[:,k]
        if not w.any(): continue
        if b=='neck_01':
            a,e=[np.asarray(J[b][i],float) for i in (0,1)]; t=ss(.25,.75,((P-a)@(e-a))/((e-a)@(e-a))); O[:,IX['neck_lower']]+=w*(1-t); O[:,IX['neck_upper']]+=w*t
        elif b.startswith('lowerarm_'):
            f=fr[b]; t=np.clip((gp-f[0])@f[2]/LEN['forearm_len'],0,1)*3; names=[b]+['lowerarm_tw%d_%s'%(i,b[-1]) for i in (1,2,3)]
            for i,n in enumerate(names): O[:,IX[n]]+=w*np.clip(1-np.abs(t-i),0,1)
        elif b in IX: O[:,IX[b]]+=w
        elif b=='Root': O[:,IX['pelvis']]+=w
    return O
tree=cKDTree(P0); fing=np.array([b.split('_')[0] in ('index','middle','ring','pinky','thumb','hand') for b in nb]); Mb=M.copy()
handpt=M[:,fing].sum(1)>0.5; PH=P0.copy()
for sd in 'lr': wr=np.asarray(J['hand_'+sd][0],float); s=np.sign(wr[0]); m=handpt&(P0[:,0]*s>0); PH[m]=wr+HK*(P0[m]-wr)
handtree=cKDTree(PH[handpt]); armM=M.copy()
for sd in 'lr':      # what a sleeve lies on: no fingers, no hand, only the forearm
    hs=[k for k,b in enumerate(nb) if b.endswith('_'+sd) and fing[k]]; armM[:,nb.index('lowerarm_'+sd)]+=armM[:,hs].sum(1); armM[:,hs]=0
def near(t,A,p,k=8): d,j=t.query(p,k=k,workers=-1); w=1/(d+.004)**2; w/=w.sum(1)[:,None]; return (A[j]*w[...,None]).sum(1)
def smooth(Wt,T,V,it,fix=None):
    _,i=np.unique(np.round(V*1e5).astype(np.int64),axis=0,return_inverse=True); i=i.ravel(); n=i.max()+1; e=i[np.vstack([T[:,[0,1]],T[:,[1,2]],T[:,[2,0]]])]; A=coo_matrix((np.ones(2*len(e)),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),shape=(n,n)).tocsr(); A.data[:]=1; A=diags(1/np.maximum(np.asarray(A.sum(1)).ravel(),1))@A
    X=np.zeros((n,Wt.shape[1])); X[i]=Wt
    for _ in range(it): X=.5*X+.5*(A@X)
    return X[i]
def one(n,d): o=np.zeros((n,NB)); [o.__setitem__((slice(None),IX[b]),w) for b,w in d.items()]; return o
belt=np.array([0.,-.010]); ang=lambda p:np.arctan2(p[:,0]-belt[0],-(p[:,1]-belt[1]))%(2*np.pi)
PACK={'spine_01':.55,'spine_02':.45}; WAIST={'pelvis':.55,'spine_01':.45}; HZ=.912
JT,JZ0,JZ1,JN=[float(x) for x in os.environ.get('JK','1,.860,.790,40').split(',')]
def jacket(p):      # from the belt down it goes over from the waist to what the hips and thighs under it do, all the way: a raised thigh takes the band along
    t=JT*ss(JZ0,JZ1,p[:,2])[:,None]; return one(len(p),WAIST)*(1-t)+split(p,near(tree,armM,p,int(JN)))*t
ON={}
def fasten(ps):      # where collar, pack and belt sit: (name, points) of every piece
    part=lambda *n: cKDTree(np.vstack([np.asarray(v,float) for m,v in ps if m in n])); ON.update(collar=part('collar'),pack=part('pack','packrim','packwall','petal0','petal1','petal2','petal3','petal4'),belt=part('belt'))
def under(p,q,own=1.):      # cloth that lies under something fastened to her moves with that thing, not with the arm or the spine by itself: under belt and jacket, under the pack, round the collar's foot. own = share of a point that is her trunk (the new cloth of an armpit folds in under the belt's height, but belongs to the sleeve)
    if os.environ.get('UNDER')=='0': return q
    arm=(np.abs(p[:,0])>.19)&(np.asarray(own)>=1.); z=p[:,2]; k=ss(.990,.925,z)*ss(.770,.800,z)*~arm*own; q=q*(1-k)[:,None]+jacket(p)*k[:,None]
    k=ss(.070,.018,ON['pack'].query(p)[0])*(p[:,1]>.03)*ss(.93,.97,z)*~arm*own; q=q*(1-k)[:,None]+one(len(p),PACK)*k[:,None]
    k=ss(.080,.022,ON['collar'].query(p)[0])*own; return q*(1-k)[:,None]+one(len(p),{'spine_03':.9,'neck_lower':.1})*k[:,None]
def held(p,q):      # the belt holds a hand's width of cloth over it: when she lands and crouches her chest bends above that, not at the belt, where it folded down over it (27 Dec 2026)
    limb=[i for i,b in enumerate(BONES) if b.split('_')[0] in ('clavicle','upperarm','lowerarm','hand','thigh','calf')]; own=np.clip(1-2*q[:,limb].sum(1),0,1); k=(ss(1.050,.970,p[:,2])*ss(.80,.88,p[:,2])*ss(.075,.025,p[:,1])*own)[:,None]; return q*(1-k)+one(len(p),WAIST)*k
def weights_of(name,p,T,soft=None):
    n=len(p); a=name.split('_')[0]
    if name.startswith(('pack','light','petal','thr')) and a!='throat': return one(n,PACK)
    if a in ("jacket","hem","cord"): q=jacket(p); k=ss(.090,.012,ON["pack"].query(p)[0])*(p[:,1]>.03)*ss(.745,.785,p[:,2]); return q*(1-k)[:,None]+one(n,PACK)*k[:,None]
    if a=="belt": k=ss(.090,.012,ON["pack"].query(p)[0])*(p[:,1]>.03); return one(n,WAIST)*(1-k)[:,None]+one(n,PACK)*k[:,None]
    if a in ('band','chinband','pad','cushion','hinge','cap','capslot','caplight','gasket','lipin','throat','teeth','tongue','lash','brow','moist','film'): return one(n,{'head':1.})
    if a in ('cuff','wristring','wristline'): return one(n,{'lowerarm_tw3_'+name[-1]:1.})
    if name=='skin_hands':      # what is inside the cuff stays with the forearm: a bent hand pushed its wrist out through the knit
        q=smooth(split(p,near(handtree,M[handpt],p,6)),T,p,3)
        for s in 'lr': m=np.sign(p[:,0])==np.sign(J['hand_'+s][0][0]); w,d=J['hand_'+s][0],J['hand_'+s][0]-J['lowerarm_'+s][0]; h=(p-w)@(d/np.linalg.norm(d)); k=(ss(.012,-.005,h)*m)[:,None]; q=q*(1-k)+one(n,{'lowerarm_tw3_'+s:1.})*k
        return q
    if name=='skin_head':
        o=split(p,near(tree,M,p)); x,y,z=p.T      # the skull begins on a slant, from under her chin up to the hairline; below it the two neck bones share the turn, so the nape bends over its whole length
        zs=np.interp(y,[-.06,.07],[1.258,1.332]); h=ss(zs-.040,zs+.012,z); up=ss(1.258,1.306,z); lo=ss(1.192,1.238,z); keep=np.clip(1-lo,0,1)[:,None]
        nk=one(n,{'neck_lower':1.})*(1-up)[:,None]+one(n,{'neck_upper':1.})*up[:,None]; nk=o*keep+nk*(1-keep); return smooth(nk*(1-h)[:,None]+one(n,{'head':1.})*h[:,None],T,p,4)
    if a=='collar': t=ss(1.18,1.25,p[:,2])[:,None]; return one(n,{'spine_03':.75,'neck_lower':.25})*(1-t)+one(n,{'spine_03':.3,'neck_lower':.7})*t
    if a=='sole': s=name[-1]; b=J['ball_'+s][0]; t=ss(b[1]+.022,b[1]-.022,p[:,1])[:,None]; return one(n,{'foot_'+s:1.})*(1-t)+one(n,{'ball_'+s:1.})*t
    q=split(p,near(tree,armM,p,12)); q=soft(q) if soft else smooth(q,T,p,{'suit':14,'strap':14}.get(a,6))
    if a in ('suit','strap'): q=under(p,q)
    if a=='strap': t=ss(.06,.115,p[:,1])[:,None]*ss(1.2,1.1,p[:,2])[:,None]; q=q*(1-t)+one(n,PACK)*t
    if a in ('patch','pocket','pocketbtn'): q[:]=q.mean(0)
    if a=='suit':      # between the legs the cloth goes over from one thigh to the other on a hand's width and stays a little with her hips; on 20 mm it turned inside out in a long stride
        x,z=p[:,0],p[:,2]; r=p[:,0]*np.sign(J['thigh_l'][0][0]); l=ss(-.045,.045,r)[:,None]; k=(ss(.055,.020,np.abs(x))*ss(.505,.550,z)*ss(.80,.72,z))[:,None]; h=float(os.environ.get('SEAM','.35')); q=q*(1-k)+(one(n,{'pelvis':h})+(1-h)*(one(n,{'thigh_l':1.})*l+one(n,{'thigh_r':1.})*(1-l)))*k
    return q
def four(W):      # no more than four joints a point (the engine's limit), without a step where the fourth and the fifth change places: all give up as much as the fifth has
    s=np.sort(W,axis=1)[:,-5:-4]; W=np.maximum(W-s,0); return W/np.maximum(W.sum(1),1e-12)[:,None]
