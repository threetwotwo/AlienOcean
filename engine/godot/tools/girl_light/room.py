"""How thick she is in her suit, for core/m04_body/suit_room.gd: the rig moves a slim bare body, the drawn suit stands 2 to 5 cm outside it.  room.py PARTS.npz girl_bind.json OUT_DIR   (PARTS.npz: clip.py parts)
girl_room.bin   two fields of distances in her made pose, six bytes a point: trunk (suit body, jacket, belt, straps, collar, pack) and head (skull, headphones). A point a cell: distance (int16, tenths of a mm, + = outside), the way out (3 x int8), one byte empty
girl_bind.json  gets "room": the fields' boxes, what share of each spine joint a height of the trunk follows, and balls along arms, hands and legs that fill the sleeves as they are drawn"""
import sys,json,numpy as np,bpy; from mathutils.bvhtree import BVHTree; from scipy.ndimage import gaussian_filter
z=np.load(sys.argv[1]); V,T,K,W,L=[z[k] for k in 'VTKWL']; V=V.astype(float); B=[str(b) for b in z['B']]; J=json.load(open(sys.argv[2])); O={b:np.array(f['o']) for b,f in J['bones'].items()}; H=.0125; REACH=.12
def field(names,lo,hi):
    n=np.ceil((np.array(hi)-lo)/H).astype(int)+1; g=np.stack(np.meshgrid(*[np.arange(k) for k in n],indexing='ij'),-1).reshape(-1,3)*H+lo; d=np.full(len(g),1.)
    for nm in names:      # each piece by itself, then the nearest: a tube of cloth is hollow, what lies in it is inside
        t=T[L==nm]; b0,b1=V[t].reshape(-1,3).min(0)-.002,V[t].reshape(-1,3).max(0)+.002; tr=BVHTree.FromPolygons(V.tolist(),t.tolist())
        for i,p in enumerate(g):
            q,m,_,r=tr.find_nearest(p,.16)
            if q is None: continue
            s=((p[0]-q[0])*m[0]+(p[1]-q[1])*m[1]+(p[2]-q[2])*m[2])/max(r,1e-9); 
            if s<-.45 and ((p<b0)|(p>b1)).any(): s=1.      # cloth ends in open edges (armholes): beyond the piece's own box nothing is inside it
            d[i]=min(d[i],-r if s<-.45 else r)
    D=d.reshape(n); far=D>=1; D=np.minimum(D,REACH); D=gaussian_filter(D,.8); G=np.stack(np.gradient(D,H),-1); l=np.linalg.norm(G,axis=-1); G/=np.maximum(l,1e-6)[...,None]; b=np.zeros(tuple(n),[('d','<i2'),('g','i1',4)]); b['d']=np.round(np.clip(D,-REACH,REACH)*10000); b['g'][...,:3]=np.round(G*127); return b,n
TR=['suit torso','jacket','belt','strap','collar','pack']; HD=['head','phones']
m=np.isin(L,TR); P=V[T[m]].reshape(-1,3); tb,tn=field(TR,(lo:=P.min(0)-.07),P.max(0)+.07)
m=np.isin(L,HD); P=V[T[m]].reshape(-1,3); hb,hn=field(HD,(lh:=P.min(0)-.07),P.max(0)+.07)
# which spine joint a height follows
SP=['pelvis','spine_01','spine_02','spine_03']; v=np.unique(T[np.isin(L,TR[:4])]); full=np.zeros((len(v),4))
for k in range(4):
    for s,b in enumerate(SP): full[:,s]+=W[v,k]*(K[v,k]==B.index(b))
ys=np.arange(lo[1],lo[1]+tn[1]*H,.02); tab=[]
for y in ys: w=np.exp(-((V[v,1]-y)/.02)**2)+1e-9*np.exp(-np.abs(V[v,1]-y)); s=(full*w[:,None]).sum(0); tab.append((s/max(s.sum(),1e-12)).round(3).tolist())
# balls: along each limb's own line the radius that 80 of 100 points of the cloth lie within, a little less where the cloth can give way
def balls(names,a,b,ts):
    t=np.unique(T[np.isin(L,names)]); p=V[t]; ax=b-a; l=np.linalg.norm(ax); ax/=l; s=(p-a)@ax; r=np.linalg.norm(p-a-s[:,None]*ax,axis=1); out=[]
    for u in ts:
        k=np.abs(s-u*l)<.02; c=a+ax*u*l
        if k.sum()<8: continue
        q=p[k]; e1=np.cross(ax,[0,0,1.]); e1/=np.linalg.norm(e1); e2=np.cross(ax,e1); x,y=(q-c)@e1,(q-c)@e2; c=c+e1*(np.quantile(x,.97)+np.quantile(x,.03))/2+e2*(np.quantile(y,.97)+np.quantile(y,.03))/2; R=(np.ptp(np.quantile(x,[.03,.97]))+np.ptp(np.quantile(y,[.03,.97])))/4; out.append([*c.round(4).tolist(),round(float(R),4)])
    return out
R={}
for s in 'lr':
    ua,la,ha,mf=O['upperarm_'+s],O['lowerarm_'+s],O['hand_'+s],O['middle_01_'+s]
    R['upperarm_'+s]=balls(['suit upperarm_'+s,'suit forearm_'+s],ua,la,(.3,.55,.78,1.0)); R['lowerarm_'+s]=balls(['suit forearm_'+s,'cuff_'+s,'suit upperarm_'+s],la,ha,(.3,.55,.78,.98)); R['hand_'+s]=balls(['skin_hands'],ha,mf,(.35,.75,1.05))
    tip=O['middle_03_'+s]; R['hand_'+s]+=[[*((mf+(tip-mf)*u).round(4)).tolist(),.018] for u in (.55,1.1)]
    th,ca,fo,bl=[O[b+s] for b in ('thigh_','calf_','foot_','ball_')]
    R['thigh_'+s]=balls(['suit thigh_'+s],th,ca,(.3,.5,.7,.9)); R['calf_'+s]=balls(['suit calf_'+s],ca,fo,(.12,.34,.56,.78)); t=np.unique(T[L=='suit boot_'+s]); q=V[t]
    R['foot_'+s]=[]
    for c0,c1 in ((-.045,0),(0,.05),(.05,.10),(.10,.15)):
        d=-(q[:,2]-fo[2]); k=(d>=c0)&(d<c1)&(q[:,1]<fo[1]+.03)
        if k.sum()>5: x=q[k][:,0]; R['foot_'+s].append([round(float(x.max()+x.min())/2,4),round(float(q[k][:,1].min()+np.ptp(x)/2),4),round(float(q[k][:,2].mean()),4),round(float(np.ptp(x)/2),4)])
    print(s,{k:[b[3] for b in v] for k,v in R.items() if k.endswith(s)})
    k=q[q[:,1]<.03]; print('boot sole x',k[:,0].min(),k[:,0].max(),'ankle x',fo[0],'inner',abs(fo[0])-np.abs(k[:,0]).min(),'outer',np.abs(k[:,0]).max()-abs(fo[0]))
# in the made pose itself no ball may stand in the trunk
g=tb['d']*1e-4
for k,v in R.items():
    if 'arm' in k or 'hand' in k: print(k,'room in the made pose, mm',[round(1000*(float(g[tuple(np.clip(np.round((np.array(b[:3])-lo)/H).astype(int),0,np.array(tn)-1))])-b[3])) for b in v])
J['room']=dict(cell=H,trunk=dict(o=lo.round(5).tolist(),n=tn.tolist()),head=dict(o=lh.round(5).tolist(),n=hn.tolist()),spine=SP,spine_y0=float(round(ys[0],4)),spine_dy=.02,spine_w=tab,balls=R)
open(sys.argv[3]+'/girl_room.bin','wb').write(tb.tobytes()+hb.tobytes()); json.dump(J,open(sys.argv[3]+'/girl_bind.json','w'),separators=(',',':')); print('fields',tn,hn,(tb.nbytes+hb.nbytes)//1024,'KB')
