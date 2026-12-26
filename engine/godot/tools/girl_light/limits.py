"""Pose test of her mesh without the game: every joint to its limit, alone and together, with the weights as they are.
  limits.py PARTS.npz [POSE,POSE]      PARTS.npz from clip.py parts; prints per pose the cloth pulled, squeezed and folded and where it is worst; env SUNK=jacket/suit how deep one part stands in another, DUMP=file.bin writes the poses for tools/girl_pose_film.gd, which draws them as the game would (pose 0 at second 0, and so on)
Axes as in the game: x to her right, y up, z behind her. A pose = joint: (deg about x, y, z of the made body), turned about the joint, parents first. Left and right are mirrored by both()."""
import sys,os,json,struct,numpy as np; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import stretch as St
from scipy.spatial.transform import Rotation as Ro
UP={'spine_01':'pelvis','spine_02':'spine_01','spine_03':'spine_02','neck_lower':'spine_03','neck_upper':'neck_lower','head':'neck_upper','jaw':'head'}
for s in 'lr': UP.update({'clavicle_'+s:'spine_03','upperarm_'+s:'clavicle_'+s,'lowerarm_'+s:'upperarm_'+s,'hand_'+s:'lowerarm_'+s,'thigh_'+s:'pelvis','calf_'+s:'thigh_'+s,'foot_'+s:'calf_'+s,'ball_'+s:'foot_'+s,'eye_'+s:'head','lid_'+s:'head'}); UP.update({'lowerarm_tw%d_%s'%(i,s):'lowerarm_'+s for i in (1,2,3)})
def up(b): return UP.get(b) or ('hand_'+b[-1] if b.split('_')[0] in ('index','middle','ring','pinky','thumb') else None)
def one(s,**k): q=1 if s=='r' else -1; return {b+'_'+s:(x,y*q,z*q) for b,(x,y,z) in k.items()}      # right side as written: +z lifts the arm sideways, +x swings forward and up
def both(**k): return {**one('l',**k),**one('r',**k)}
POSES={'made':{},
 'arms level':both(clavicle=(0,0,8),upperarm=(0,0,40)),'arms up 45':both(clavicle=(0,0,18),upperarm=(0,0,75)),'arms overhead':both(clavicle=(0,0,28),upperarm=(0,0,102)),
 'arms down':both(clavicle=(0,0,-2),upperarm=(0,0,-28)),'arms forward':both(clavicle=(0,8,0),upperarm=(0,62,0),lowerarm=(0,20,0)),'arms forward up':both(clavicle=(0,6,20),upperarm=(35,35,75)),'arms back':both(clavicle=(0,-8,0),upperarm=(0,-45,-20)),'hug':both(clavicle=(0,15,0),upperarm=(0,100,-8),lowerarm=(0,60,0)),
 'step':{**one('r',thigh=(26,0,2),calf=(-12,0,0)),**one('l',thigh=(-18,0,2),calf=(-20,0,0))},'run':{**one('r',thigh=(62,0,3),calf=(-85,0,0)),**one('l',thigh=(-38,0,3),calf=(-55,0,0))},'step wide':{**one('r',thigh=(32,0,10),calf=(-30,0,0)),**one('l',thigh=(-5,0,8),calf=(-10,0,0))},
 'elbows bent':both(lowerarm=(100,60,0)),
 'stride':{**one('r',thigh=(45,0,0),calf=(-20,0,0)),**one('l',thigh=(-28,0,0),calf=(-35,0,0))},'knee high':one('r',thigh=(110,0,0),calf=(-110,0,0)),'legs apart':both(thigh=(0,0,42)),'frog':both(thigh=(75,-25,35),calf=(-125,0,0)),'legs closed':both(thigh=(0,0,-7)),'legs crossed':{**one('r',thigh=(12,0,-18)),**one('l',thigh=(-12,0,-18))},'legs back':both(thigh=(-30,0,0),calf=(-60,0,0)),
 'seated':both(thigh=(90,0,6),calf=(-90,0,0)),'crouch':{**both(thigh=(125,0,18),calf=(-140,0,0),foot=(25,0,0)),'spine_01':(-15,0,0),'spine_02':(-15,0,0)},
 'curled':{'spine_01':(-14,0,0),'spine_02':(-14,0,0),'spine_03':(-14,0,0),'neck_lower':(-20,0,0),'neck_upper':(-15,0,0)},'arched':{'spine_01':(10,0,0),'spine_02':(10,0,0),'spine_03':(10,0,0),'neck_lower':(20,0,0),'neck_upper':(20,0,0)},
 'twisted':{'spine_01':(0,14,0),'spine_02':(0,14,0),'spine_03':(0,14,0),'neck_lower':(0,30,0),'neck_upper':(0,30,0)},'bent aside':{'spine_01':(0,0,11),'spine_02':(0,0,11),'spine_03':(0,0,11),'neck_lower':(0,0,15),'neck_upper':(0,0,12)},
 'toes down':both(foot=(-50,0,0)),'toes up':both(foot=(28,0,0),ball=(30,0,0))}
OPEN=both(clavicle=(0,0,14),upperarm=(0,0,62),thigh=(0,0,34))      # the pose ease.py cuts new cloth in
BIND=os.environ.get('BIND',os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../assets/girl/light/girl_bind.json'))
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
class Kit:
    def __init__(s,pt,bones=None):
        z=np.load(pt); s.V=z['V'].astype(float); s.T=z['T'].astype(np.int32); s.K,s.W=z['K'],z['W'].astype(float); s.L=z['L'].astype(str); s.B=[str(b) for b in z['B']]; j=json.load(open(bones or BIND))['bones']; s.O={b:np.array(j[b]['o'],float) for b in s.B if b in j}
        s.E=z['E'] if 'E' in z else np.zeros(len(s.V))
    def forms(s,T):      # how long every triangle was cut: as it lies in the made pose; the cloth of ease.py in the open pose it was cut in
        a=St.forms(s.V,T)
        if not s.E.any(): return a
        m=s.E[T].max(1)>.3; b=St.forms(s.pose(OPEN),T); return tuple(np.where(m,y,x) for x,y in zip(a,b))
    def mats(s,p):
        M={}
        def get(b):
            if b in M: return M[b]
            u=up(b); R0,t0=get(u) if u else (np.eye(3),np.zeros(3)); o=s.O.get(b)
            if b in p and o is not None: r=Ro.from_euler('xyz',p[b],degrees=True).as_matrix(); R=R0@r; t=t0+R0@(o-r@o)
            else: R,t=R0,t0
            M[b]=(R,t); return M[b]
        return np.array([get(b)[0] for b in s.B]),np.array([get(b)[1] for b in s.B])
    def pose(s,p,V=None,K=None,W=None):
        V=s.V if V is None else V; K=s.K if K is None else K; W=s.W if W is None else W; R,t=s.mats(p); return sum(W[:,j,None]*(np.einsum('nij,nj->ni',R[K[:,j]],V)+t[K[:,j]]) for j in range(K.shape[1]))
def dump(k,names,path):      # the poses as tools/girl_clip_dump.gd writes them, one a second, so that tools/girl_pose_film.gd draws them in the game's own paint
    here=os.path.dirname(os.path.abspath(__file__)); j=json.load(open(BIND)); B=list(j['bones'])+j['twist']['bones']; k.O.update({b:np.array(f['o'],float) for b,f in j['bones'].items()}); n=4*len(json.load(open(os.environ.get('HAIR',os.path.join(here,'../../assets/girl/hair/girl_hair.json'))))['locks']); B0=k.B; k.B=B; h=B.index('head')
    head=json.dumps(dict(bones=B,hair=1+n,every=1,course='limits')).encode(); out=[struct.pack('<I',len(head)),head]
    for i,p in enumerate(names):
        R,t=k.mats(POSES[p]); M=np.concatenate([R.transpose(0,2,1).reshape(-1,9),t],1); out.append(np.concatenate([[i],M.ravel(),np.tile(M[h],1+n)]).astype('<f4').tobytes())
    k.B=B0; open(path,'wb').write(b''.join(out)); print('poses in',path,', '.join('%d %s'%x for x in enumerate(names)))
def sunk(k,X,over='jacket',under='suit'):      # how deep points of one part stand in another: share of them deeper than 4 mm, and the deepest twentieth, mm
    from mathutils.bvhtree import BVHTree
    a=np.unique(k.T[k.L==over]); T=k.T[np.char.startswith(k.L,under)]; t=BVHTree.FromPolygons(X.tolist(),T.tolist()); d=np.zeros(len(a))
    for i,p in enumerate(X[a]):
        q,n,_,l=t.find_nearest(p.tolist()); d[i]=max(0.,-float(np.dot(p-np.array(q),np.array(n))))
    return a,d
def main(pt,which=None):
    k=Kit(pt); sk=os.environ.get('SKIP','').split(',') if os.environ.get('SKIP') else []; m=~np.isin(k.L,sk); T=k.T[m]; L=k.L[m]; f=k.forms(T); ok=(f[3]>2e-7)&(f[2]>2e-4); ar=f[3]*1e4; mid=k.V[T].mean(1); tot=np.zeros(2)
    names=which.split(',') if which else list(POSES)
    for n in names:
        X=k.pose(POSES[n]); hi,lo=St.pull(X,T,f); a,b=(ar*ok*(hi>1.5)).sum(),(ar*ok*(lo<.5)).sum(); c=(ar*ok*(hi>3)).sum(); w=ar*ok*np.maximum(hi-1.5,0); cell=np.array(['%s %+.1f %+.1f'%(l,x,y) for l,(x,y) in zip(L,mid[:,:2])]); u,i=np.unique(cell,return_inverse=True); s=np.bincount(i,w); o=np.argsort(-s)[:3]; tot+=[a,b]
        print('%-16s pulled over 1.5 %5.0f cm2, over 3 %4.0f, worst %4.1f x | squeezed under .5 %4.0f cm2 | %s'%(n,a,c,np.sort(hi[ok])[-20],b,'; '.join(u[j] for j in o)))
        if os.environ.get('SUNK'):
            o_,u_=os.environ['SUNK'].split('/'); a_,d_=sunk(k,X,o_,u_); r_=sunk(k,k.V,o_,u_)[1] if n==names[0] else r_; e_=np.maximum(d_-r_,0)*1e3; w_=np.argsort(-e_)[:12]; print('      %s in %s: %4.1f %% deeper than 4 mm, worst %.0f mm at %s'%(o_,u_,100*(e_>4).mean(),np.percentile(e_,99),k.V[a_[w_]].mean(0).round(2)))
    print('all poses: pulled %.0f, squeezed %.0f'%tuple(tot/len(names)))
    if os.environ.get('DUMP'): dump(k,names,os.environ['DUMP'])
if __name__=='__main__': main(*sys.argv[1:3])
