"""One mouth, all its parts (29 Dec 2026; Gary: "a complete robust and coherent system connecting every relevant body part").
One command in: how far the jaw is told to open. Every other part follows the part that pulls it, as bones and skin do in a living fish:

  jaw -> maxilla (the door beside the mouth) -> lips (premaxilla: out last, still out while the jaw shuts)
  jaw -> throat bar -> sides (the cheeks, pushed apart by the bar) -> gill covers (a valve);   effort -> skull (engine: the neck's joints)

A bite, a breath and a mood are the same chain, driven hard, gently or long. MEASURED, red snapper (Case, Westneat, Marshall 2008, J Exp Biol 211:3826), in shares
of the time the jaw takes to open: jaw 1, maxilla 1.10, throat 1.30, lips 1.35, skull 1.40. Bass (Sanford and Wainwright 2002; robot J Exp Biol 219:2048): cheeks last,
after the throat; covers after them (their numbers here: ESTIMATE).
  Mouth(C, V, rec).pose(shares) = the cage posed; shapes(M) = that whole range as SHAPES displacements a point and the table that says how strongly each is on
(within half a percent of the head's length), so an engine adds six vectors and knows nothing of bones; near_shapes / write carry them onto a finished mesh as morph targets."""
import math

import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial import cKDTree

from . import pose as po, pose_head as ph

SIDE_DEG = 12.0    # ESTIMATE: how far each cheek swings out about its hinge under the skull
OVER_THROAT = 21.0 # ESTIMATE: the bar's own turn past the jaw's
COVER_DEG = 16.0    # ESTIMATE: the cover's own swing on top of the cheek that carries it
LIP_TIP = 1.25      # ... while the lip on it swings down all the way: from the side its edge runs straight from the snout to the lower jaw, like a plank
LIP_ROOM = 19        # DEFAULT: ... unless its skin is in the way. A tall lip under a steep snout (batfish), or a thick one over a low roof (hawkfish), swung whole is pushed through the skin above or behind it (110 and 92 crossing
                     # pairs, 2 Jan): it swings as far as leaves no more crossings than this at the widest moments of a bite (Mouth.lip_room)
LIP_STEPS = (1.25, 1.1, .95, .8, .65, .5, .35)      # ... tried in this order; a fish that is clean at the first keeps it
PM_TIP = .35         # the lip's bone tips with the door, and only as far as the jaw is open now: shut under it, it lies level, slid forward and down
CHEEK_MOST = .24  # ESTIMATE: ... but never further than this share of the head's half width there (thin deep heads: surgeonfish, triggerfish feed with small stiff mouths)
PURSE = (.14,.0)  # ESTIMATE: the two doors' lower ends draw together as they swing forward: the mouth narrows by the first, and at its top and bottom by the second more (a round funnel, not a box)
RING = .80         # ESTIMATE: how nearly the open lips stand in a slanted oval ring (drawn by the ring muscle and the skin round the mouth); the rest is where the bones alone would leave them
BOW = 1.15         # ESTIMATE: from the side the ring's edge runs back to the corner nearly straight (1 = straight, 2 = a deep C)
PUFF = .0        # ESTIMATE (heads): the lips' fold unrolls as they are pushed out: they stand fuller by this
POCKET = .5       # DEFAULT: the pocket behind a gill cover goes with its rim, less and less the deeper it lies, and by this share with the throat round it
BAG_EDGE = .35    # MEASURED on five fish (mouth lengths; .2 and .5 do the same): over this way from the lips the sinking floor comes in. It began in one step at the first row below them, and that row was drawn out ten times its length: a pale flat patch under the snapper's mouth corner while the mouth shut
SPREAD = .018     # DEFAULT (body lengths): the sinking floor's edge is this soft, by place and not along the skin: what lies on each other at the shut gill sinks alike
JOINED = .006     # DEFAULT (body lengths): points of one place that go this far apart are two points (the lips of a shut mouth), not one
CLEAR = .0012     # DEFAULT (body lengths): two lips that come together while they are still pushed out rest on each other with this much between them (none when shut: the fish as built)
DOOR = .016        # ESTIMATE (heads): how far the door stands out of the cheek while it is swung out
BONE = (.06, .30, .05)  # ESTIMATE (mouth lengths): the bone under the eye ends this far above the jaw bone's line, in front and (added) at its rear end; it holds still and the jaw slides out from below it: all the skin's give lies in the strip from there to the third below the line
BONE_FRONT = (.20, .50)  # ESTIMATE (mouth lengths behind the snout's tip): in front of this the snout's soft skin goes with the lip; behind it the bone holds
BONE_HOLD = .65         # DEFAULT, by eye on two fish: ... and how firmly: the skin over that bone gives a little too. Held whole, all the way of the jaw fell on the narrow strip below: the trevally's slim jaw plate grew into a broad oval and the tip of the snapper's stripe was drawn out (a blind critic, 29 Dec); at half the stripe grew wide again

PEAK = dict(maxilla=1.10, throat=1.30, lips=1.35, skull=1.40, sides=1.50, cover=1.80)
def ease(t): t = np.clip(t, 0, 1); return t ** 3 * (10 - 15 * t + 6 * t * t)
def jaw_cmd(t, hold=.08, shut=1.15): return np.where(t < 1, ease(t), np.where(t < 1 + hold, 1.0, 1 - ease((t - 1 - hold) / shut)))
def follow(u, dt, up, down):
    """a part drawn by u through soft tissue: it comes after it, quicker while it is pulled than while it is let go (two steps in a row: no jump in speed)."""
    a = b = 0.0; out = []
    for v in u:
        k = up if v > a else down; a += (v - a) * (1 - np.exp(-dt / k)); k = up if a > b else down; b += (a - b) * (1 - np.exp(-dt / k)); out.append(b)
    return np.array(out)
FALL = 2.4       # ESTIMATE: a part let go falls back this many times slower than it was drawn (snapper: throat and lips come back after the mouth is shut)
LAGS = {n: (p, a, FALL * a) for n, p, a in (('maxilla', 'jaw', 0.02), ('throat', 'jaw', 0.1), ('lips', 'maxilla', 0.095), ('skull', 'jaw', 0.145), ('sides', 'throat', 0.08), ('cover', 'sides', 0.11))}
SHUT = .30        # ESTIMATE: the gill cover is a valve: the pull of the opening mouth holds it shut until the cheeks are this far out (it starts to open just before the mouth is widest, Lauder 1980)
def valve(u): return np.clip((np.asarray(u, float) - SHUT) / (1 - SHUT), 0, None)
def run(cmd, dt, lags=LAGS):
    S = dict(jaw=np.asarray(cmd, float))
    for n in ('maxilla', 'throat', 'lips', 'skull', 'sides', 'cover'): p, a, b = lags[n]; S[n] = follow(valve(S[p]) if n == 'cover' else S[p], dt, a, b)
    return S
def gains(dt=.01):
    t = np.arange(0, 6, dt); S = run(jaw_cmd(t), dt); return {k: 1 / v.max() for k, v in S.items()}, {k: t[v.argmax()] for k, v in S.items()}


def fits(C, V, rec):
    """can this fish wear the linked mouth? It needs a mouth of its own, a gill cover and an upper jaw that slides (a maxilla in the record: pose_head.link_of);
    without one of them the pack carries no shapes and moves as before. Or its record says that it opens round (jaw.linkage.round)."""
    return bool(C['openings'].get('mouth_rows')) and bool(rec.get('cover')) and (bool(rec['mouth'].get('round')) or ph.link_of(C, rec, V) is not None)


def of(C, V, rec): return (Round if rec['mouth'].get('round') else Mouth)(C, V, rec)


class Mouth:
    def __init__(s,C,V,rec):
        V=np.asarray(V,float); s.C,s.V,s.rec=C,V,rec; s.g=float(rec['gape_deg']); s.wj=po.jaw_weights(C,V,rec); s.hy=po.hyoid_rig(C,V,rec,s.wj); s.uj=ph.upper_jaw_rig(C,V,rec,s.wj); s.wc=po.cover_weights(C,V,rec); s.fan=ph.cover_fan(C,V,rec,s.wc); s.L=s.uj[2]
        s.J=np.array(C['openings']['jaw_joint'],float); O=C['openings']; r=np.array(O['mouth_rows'][0]); s.row=r; s.n=len(r); s.jr=O['jr']; L=s.L
        # the arch of the lips from above: half width over x
        a=V[r[:s.jr+1]]; o=np.argsort(a[:,0]); s.arch=lambda x:np.interp(x,a[o,0],np.abs(a[o,2]))
        # the sides: hinge under the skull, whole from the jaw joint down, nothing at the chin's tip and at the midline
        rec_e=rec['eye']; hx,hy=O['opercle_hinge']; x,y,z=V.T; s.hx=hx; ye=rec_e['y']-.2*rec_e.get('r',.03); yh=np.interp(x,[rec_e['x'],hx],[ye,hy]); s.arm=float(np.interp(s.J[0],[rec_e['x'],hx],[ye,hy])-s.J[1])
        hw=np.array(rec['outline']['hw'],float); hwx=np.interp(x,hw[:,0],hw[:,1]); f=np.clip(np.abs(z)/np.maximum(hwx,1e-4),0,1); f=np.where(f<.8,f,np.minimum(f,1.0))
        rear=max(p[0] for p in rec['cover']['rear']); s.rear=rear; tip=V[r[0],0]; s.tip=tip; s.head=rear-tip
        s.arm0=s.arm; down=np.clip((yh-y)/s.arm0,0,1.1); fore=np.clip((x-tip)/(s.J[0]-tip),0,1); aft=1-po.smooth((x-hx)/(1.0*(rear-hx)))
        w=down*np.where(x<s.J[0],fore,1.0)*np.sqrt(f)*np.where(x>hx,aft,1.0)
        body=np.where(x>hx,aft,1.0); cov=np.clip(s.wc,0,1); w=np.where(cov>.02,np.maximum(w,cov*down*np.sqrt(f)),w)
        s.eye=po.eye_held(C); gl_=set(v for r_ in O.get('gill_rows',[]) for v in r_[-1])-set(v for q in O['gill_flaps'] for v in q); hold=set(s.eye)|gl_; w[list(hold)]=0; s.ws=po.soften(C,w,hold,it=8,tags=('body','cap','mouth','eye'))
        s.cw=np.clip(s.L['corner']+s.uj[0],0,1); used=np.zeros(len(V),bool); used[[v for F in C['faces'] for v in F]]=True; s.used=used
        # the floor between chin and girdle is a bag: what the bar drops past the jaw it hangs from both ends of, nothing at the chin's tip, most in its middle
        if s.hy: wh,pv,k=s.hy; bl=pv[0]-tip; q=np.clip((x-tip)/bl,0,1); yl=np.interp(x,[tip,s.J[0],pv[0]],[L['seam'][0][1],s.J[1],pv[1]]); Bt=np.array(rec['outline']['bot']); room=np.maximum(yl-np.interp(x,Bt[:,0],Bt[:,1]),.004); s.bag=np.where(used,po.smooth((yl-y)/(.85*room))*po.smooth(q/.75)*(1-0*q),0); lips=set(v for rr in O['mouth_rows'][:4] for v in rr); s.bag[list(lips|s.eye)]=0; sk_=np.array(sorted({v for f,t in zip(C['faces'],C['ftag']) if t in ('body','cap','mouth') for v in f})); lf_=np.isin(sk_,list(lips|set(s.eye))); dn,jn=cKDTree(V[sk_]).query(V[sk_],k=48); wn=np.exp(-(dn/SPREAD)**2); b_=(s.bag[sk_][jn]*wn).sum(1)/wn.sum(1); s.bag[sk_]=np.where(lf_,0,b_); s.bag=np.where(x<pv[0],s.bag,0)
        s.arm=min(s.arm,CHEEK_MOST*float(np.interp(s.J[0],hw[:,0],hw[:,1]))/math.sin(math.radians(SIDE_DEG)))
        lp=np.array(sorted(set(v for rr in O['mouth_rows'][:3] for v in rr))); ml=float(np.linalg.norm(L['seam'][-1]-L['seam'][0])); s.ml=ml; dd=cKDTree(V[lp]).query(V)[0]
        if s.hy: s.bag=s.bag*po.smooth(cKDTree(V[np.array(sorted(lips))]).query(V)[0]/(BAG_EDGE*ml))
        s.lw=1-po.smooth(dd/(.55*ml)); s.lw[list(s.eye)]=0; s.lt=1-po.smooth(dd/(.40*ml))
        # which column of the lips each point of skin follows (its nearest lip point's), and how far round the ring that column stands: 0 the tip, 1 the corner
        rows=O['mouth_rows'][:4]+O['cavity_rows'][:3]; cid=np.full(len(V),-1); 
        for rr in rows:
            for j,v in enumerate(rr): cid[v]=j
        lv=np.where(cid>=0)[0]; nd,ni=cKDTree(V[lv]).query(V,k=6); s.nj=cid[lv[ni]]; w_=1/np.maximum(nd,1e-5)**2; s.njw=w_/w_.sum(1,keepdims=True); rz=np.abs(V[s.row,2]); s.share=np.clip(np.abs(V[:,2])[:,None]/np.maximum(rz[s.nj],1e-6),0,1);      # a step to the side is a share of the width: a row narrower than the lip's edge steps less, and the middle not at all (else its points cross over)
        s.rw=1-po.smooth(np.where(cid>=0,0,nd[:,0])/(.75*ml)); s.rw[list(s.eye)]=0
        a_=V[r]; seg=np.r_[0,np.cumsum(np.linalg.norm(np.diff(a_[:s.jr+1],axis=0),axis=1))]; lo_=np.r_[0,np.cumsum(np.linalg.norm(np.diff(a_[s.jr:s.n//2+1],axis=0),axis=1))]; u=np.zeros(s.n)
        for j in range(s.n):
            q_=j if j<=s.n//2 else s.n-j; u[j]=seg[q_]/seg[-1] if q_<=s.jr else 1-lo_[q_-s.jr]/lo_[-1]
        s.u=u; s.isup=np.array([(j if j<=s.n//2 else s.n-j)<=s.jr for j in range(s.n)])
        h_=s.n//2; s.inner=[np.array(rr) for rr in (O['mouth_rows'][0],O['mouth_rows'][1],O['cavity_rows'][1],O['cavity_rows'][2]) if len(rr)==s.n]; s.halves=[(np.arange(0,s.jr+1),np.arange(h_,s.jr-1,-1)),((-np.arange(0,s.jr+1))%s.n,np.arange(h_,s.n-s.jr+1))]
        nn=np.zeros_like(V); 
        for f in C['faces']: c_=np.cross(V[f[1]]-V[f[0]],V[f[2]]-V[f[0]]); nn[list(f)]+=c_
        s.nn=nn/np.maximum(np.linalg.norm(nn,axis=1),1e-12)[:,None]; mv_=[v for v in rows[2]]; s.nsg=np.sign((s.nn[mv_]*np.c_[np.zeros(len(mv_)),np.zeros(len(mv_)),V[mv_,2]]).sum()) or 1.; s.puff=(1-po.smooth(dd/(.16*ml)))
        # the door: a ridge along the jaw bone's own line, broad at its lower end
        M_=L['ML']; q=np.linspace(0,1,40); Lx=np.interp(q*np.r_[0,np.cumsum(np.linalg.norm(np.diff(M_,axis=0),axis=1))][-1],np.r_[0,np.cumsum(np.linalg.norm(np.diff(M_,axis=0),axis=1))],M_[:,0]); Ly=np.interp(Lx,M_[:,0],M_[:,1]); d_,i_=cKDTree(np.c_[Lx,Ly]).query(V[:,:2]); wd=ml*(.06+.10*i_/39); s.bone=s._bone(M_,ml,hwx); s.door=np.exp(-(d_/wd)**2*1.2)*po.smooth(i_/10)*(1-po.smooth(1-dd/(.12*ml)))*(np.abs(z)>.3*hwx)*(~np.isin(np.arange(len(V)),list(set(v for rr in O['cavity_rows'] for v in rr))))
        s.tip_k=LIP_TIP; s.tip_k=s.lip_room()
    def lip_room(s):
        """how far past the door's turn the lip swings: LIP_TIP, or less where it would be pushed through the skin round it. Measured on the fish itself, at the two moments a bite is widest."""
        t=np.arange(0,1.6,.01); g,_=gains(); X=run(jaw_cmd(t),.01); W=[{k:min(float(X[k][i])*g[k],1.05) for k in PARTS} for i in (100,130)]; tri=po.triangles(s.C['faces']); near=.13
        def front(k):
            s.tip_k=k; return max(sum(s.V[tri[a]].mean(0)[0]<near for a,b in po.self_intersections(s.pose(w),tri)[1]) for w in W)
        best=None
        for k in (LIP_TIP,)+tuple(q for q in LIP_STEPS if q<LIP_TIP):
            n=front(k)
            if best is None or n<best[0]: best=(n,k)
            if n<=(LIP_ROOM if k==LIP_TIP else LIP_ROOM//2): return k      # (once it gives way, it gives way clear of the edge: the shapes an engine adds up miss the pose by a hair, batfish 10 -> 26)
        return best[1]
    def _bone(s,ML,ml,hwx):
        """how firmly each point of skin sits on the bone under the eye (1 = does not go with the jaw at all; BONE_HOLD at most). 29 Dec: the skin gave way all the way up to the eye, and the snapper's blue stripe there grew twice as wide in a bite."""
        V=s.V; x,y,z=V.T; q=np.clip((x-ML[0,0])/max(ML[-1,0]-ML[0,0],1e-6),0,1); low=np.interp(x,ML[:,0],ML[:,1])-BONE[2]*ml; h=np.clip((y-low)/(ml*(BONE[2]+BONE[0]+BONE[1]*q**3)),0,1)*po.smooth(((x-s.tip)/ml-BONE_FRONT[0])/(BONE_FRONT[1]-BONE_FRONT[0]))
        skin=np.zeros(len(V),bool); skin[[v for f,t in zip(s.C['faces'],s.C['ftag']) if t in ('body','cap','mouth','eye') for v in f]]=True; skin[[v for rr in s.C['openings']['mouth_rows'][:3] for v in rr]]=False
        return np.where(skin,BONE_HOLD*h,0.)
    def contact(s,p):
        """least jaw turn that clears a lip that is out by share p"""
        L=s.L; d=L['prot']*p; yy=L['seam'][0][1]-d*math.sin(math.radians(ph.LINK_PROT_DIR)); lo,hi=0.,s.g
        for _ in range(30):
            m=.5*(lo+hi); lo,hi=(m,hi) if ph._lip_at(L,1.0,m)[1]>yy else (lo,m)
        return hi
    def pose(s,st):
        """st: shares 0..1 of jaw maxilla throat lips sides cover -> the cage's points"""
        V,L,g0=s.V,s.L,s.g; wm,wp,_=s.uj; wr=L['corner']; keep=L['keep']; em=st['maxilla']*g0; ep=st['lips']*g0
        g=max(st['jaw']*g0,s.contact(st['lips'])*min(1,st['lips']*50)); s.now=g
        P=V+(s.wj*keep)[:,None]*(po._turn(V,s.J,g)-V)
        if s.hy: wh,pv,k=s.hy; tied=k*g; own=st['throat']*(k*g0+OVER_THROAT)-tied; P=P+(wh*keep)[:,None]*(po._turn(V,pv,tied)-V)+s.bag[:,None]*(po._turn(V,pv,own)-V)
        # the upper jaw: the corner lies on the lower lip where the jaw has it NOW, as far along as the door has swung
        tm=ph.maxilla_turn(L,em); ss=ph.corner_slide(L,em); c=ph._lip_at(L,ss,g); q=min(em/L['stroke'],1); a=math.radians(ph.LINK_PROT_DIR); pr=L['prot']*min(L['over'],ep/L['stroke']); u=np.array([math.cos(a),math.sin(a)])
        end=c+ph.OPEN_REAR*q*(L['seam'][0]-pr*u-ph._lip_at(L,1.0,g)); K=L['K']; e0=L['seam'][-1]
        mg=end-ph._rot2(e0,K,-math.radians(tm)); tA=ph.maxilla_turn(L,min(em,ep,1.15*g)); tp=PM_TIP*tA; tl=s.tip_k*tA; t0=L['PL'][0] if L['PL'] is not None else K; pg=-pr*u+t0-ph._rot2(t0,K,-math.radians(tp)); rg=c-ph._rot2(e0,K,math.radians(g))
        def mv(w,ang,m): R=V.copy(); R[:,:2]=ph._rot2(V[:,:2],K,math.radians(ang)); return w[:,None]*(R+np.r_[m,0.]-V)
        P=P+mv(wm,-tm,mg)+mv(wp*(1-s.lt),-tp,pg)+mv(wp*s.lt,-tl,-pr*u+t0-ph._rot2(t0,K,-math.radians(tl)))+mv(wr,g,rg)
        # the corner follows the arch of the jaw: nearer the front it is narrower
        x0=e0[0]; sl=ss*abs(x0-L['seam'][0][0]); nar=s.arch(x0)-s.arch(x0-sl); hz=max(s.arch(x0),1e-5); P[:,2]-=V[:,2]/hz*nar*np.clip(s.cw,0,1)*np.where(np.abs(V[:,2])>0,1,0)*(np.abs(V[:,2])<1.6*hz)
        up_,lo_=P[s.row[0],:2],P[s.row[s.n//2],:2]; ax=lo_-up_; h2=ax@ax; vv=np.clip(2*((P[:,:2]-up_)@ax)/max(h2,1e-9)-1,-1.2,1.2) if h2>1e-9 else 0*V[:,0]; op=st['maxilla']*po.smooth(g/(.6*g0)); P[:,2]*=1-s.lw*op*(PURSE[0]+PURSE[1]*vv*vv)
        # the ring: every column of the lips goes to its place on a slanted oval, seen from the front round, seen from the side nearly straight
        q=P[s.row]; th=s.u*np.pi/2; C0=q[s.jr]; Zc=.5*(abs(q[s.jr,2])+abs(q[s.n-s.jr,2])); T_=q.copy()
        for up in (True,False):
            m=s.isup==up; tip_=q[0] if up else q[s.n//2]; e=(C0-tip_)[:2]; H_=ax/max(np.sqrt(h2),1e-9); B_=np.array([-H_[1],H_[0]]); dh,db=e@H_,e@B_; c_=1-np.cos(th[m]); T_[m,:2]=tip_[:2]+np.outer(c_*dh,H_)+np.outer(np.power(c_,1/BOW)*db,B_); T_[m,2]=np.sign(V[s.row][m,2])*Zc*np.sin(th[m])
        s.delta=(T_-q)*RING*op; go=s.delta[s.nj]*s.njw[:,:,None]; go[:,:,2]*=s.share; P+=s.rw[:,None]*go.sum(1)
        P+=s.nn*(s.nsg*s.puff*PUFF*s.head*np.clip(st['lips'],0,1))[:,None]
        # contact: the lower lip lies on the upper one wherever they meet, from the middle to the corner, on the lip's edge and just inside it
        q=P[s.row]; a_=q[s.jr,:2]-.5*(q[0,:2]+q[s.n//2,:2]); a_=a_/max(np.linalg.norm(a_),1e-9); U_=np.array([-a_[1],a_[0]]); U_=U_ if U_[1]>0 else -U_; push=np.zeros(s.n); need=CLEAR*min(1.,4*max(st['lips'],0))
        for rr in s.inner:
            Q_,R_=P[rr],V[rr]; hq=Q_[:,:2]@U_
            for half in s.halves:
                up,lo=half; uu,ul=s.u[up],s.u[lo]; gap=np.interp(ul,uu,hq[up])-hq[lo]; rest_=np.interp(ul,uu,R_[up,1])-R_[lo,1]; push[lo]=np.maximum(push[lo],np.minimum(rest_,0)*0+np.maximum(0,np.minimum(rest_,.002)+need*(1-ul**4)-gap))
        push=np.maximum(push,.5*(np.roll(push,1)+np.roll(push,-1))*(~s.isup)); D_=np.c_[-U_[0]*push,-U_[1]*push,0*push]; P+=s.rw[:,None]*(D_[s.nj]*s.njw[:,:,None]).sum(1)
        P[:,2]+=np.sign(V[:,2])*s.door*DOOR*s.head*po.smooth(st['maxilla']/.6)
        P=V+(1-s.bone)[:,None]*(P-V)      # the bone under the eye holds still
        # the sides swing out about their hinge (small angle: out, and up a little)
        b=math.radians(SIDE_DEG*st['sides']); sg=np.sign(V[:,2]); P[:,2]+=sg*s.ws*s.arm*math.sin(b); P[:,1]+=s.ws*s.arm*(1-math.cos(b))*.5
        s.held=P-V      # (every step but the covers' own swing: what lies under a cover takes this one from it, `under`)
        if s.fan: P=P+(ph.flare_fan(V,s.fan,COVER_DEG*st['cover'])-V)
        elif st['cover']>0: O=s.C['openings']; P=P+(po.flare(V,s.wc,O['opercle_hinge'],COVER_DEG*st['cover'],ph._hinge_z(s.C,V),po.flare_apex(s.C))-V)
        for R in s.C['openings'].get('gill_rows',[]):      # the pocket behind each cover hangs on its rim, and the deeper it lies the more it goes with the throat round it (else it came out through the cover)
            for k,row in enumerate(R[1:],1): h=k/(len(R)-1); P[row]=V[row]+(1-h)*(P[R[0]]-V[R[0]])+POCKET*h*(P[row]-V[row])
        return P


ROUND_FIELD = .85     # DEFAULT (half widths of the mouth): so far off the lips the skin still goes with the ring, less and less
ROUND_THROAT = 2.0    # an engine asks half of a throat's whole way in a calm breath (head_motion.gd LINK_CALM, set for heads whose bar turns 21 degrees); a shell's soft floor keeps the way it had (head_clip.reach)
NOTCH = .06           # DEFAULT: over this share of the mouth's round the lip is evened in width
ROLL_OVER = .8        # DEFAULT: a lip that rolls in does so over this share of half the mouth's width, from the edge out
ROUND_COVER = 1.0     # the record's own small swing of the gill slit's skin (jaw.linkage.cover), whole


class Round(Mouth):
    """a small mouth at the end of a tube, in a head that is one hard shell (boxfish, cowfish; 30 Dec 2026): nothing slides, no cheek swings. The lower jaw drops, and the ring muscle draws the lips together into
    a round hole: narrower than the shut mouth, its upper lip lifted (living longhorn cowfish head-on, iNaturalist 71774986, 767886585, 252367396: every one holds it open so). Turned by the jaw alone, a wide flat slit
    became a box with corners. lips = how far the ring has closed; jaw, throat, cover as everywhere; maxilla and sides move nothing."""
    def __init__(s, C, V, rec):
        V = np.asarray(V, float); s.C, s.V, s.rec = C, V, rec; O = C['openings']; s.g = float(rec['gape_deg']); s.wj = po.jaw_weights(C, V, rec); s.hy = po.hyoid_rig(C, V, rec, s.wj); s.wc = po.cover_weights(C, V, rec); s.fan = None
        s.J = np.array(O['jaw_joint'], float); r = np.array(O['mouth_rows'][0]); s.row, s.n, s.jr = r, len(r), O['jr']; s.tip = V[r[0], 0]; s.rear = max(p[0] for p in rec['cover']['rear']); s.head = s.rear - s.tip; s.half = float(np.abs(V[r, 2]).max()); far = ROUND_FIELD * s.half
        rows = O['mouth_rows'][:4] + O['cavity_rows'][:3]; cid = np.full(len(V), -1)
        for rr in rows:
            for j, v in enumerate(rr): cid[v] = j
        lv = np.where(cid >= 0)[0]; nd, ni = cKDTree(V[lv]).query(V, k=6); s.nj = cid[lv[ni]]; w = 1 / np.maximum(nd, 1e-5) ** 2; s.njw = w / w.sum(1, keepdims=True); rz = np.abs(V[r, 2]); s.share = np.clip(np.abs(V[:, 2])[:, None] / np.maximum(rz[s.nj], 1e-6), 0, 1)
        held = list(po.eye_held(C)); s.rw = 1 - po.smooth(np.where(cid >= 0, 0, nd[:, 0]) / far); s.rw[held] = 0; s.lw = s.rw.copy()
        side = lambda j: j if j <= s.n // 2 else s.n - j; seg = np.r_[0, np.cumsum(np.linalg.norm(np.diff(V[r[:s.jr + 1]], axis=0), axis=1))]; low = np.r_[0, np.cumsum(np.linalg.norm(np.diff(V[r[s.jr:s.n // 2 + 1]], axis=0), axis=1))]
        s.isup = np.array([side(j) <= s.jr for j in range(s.n)]); s.u = np.array([seg[side(j)] / seg[-1] if side(j) <= s.jr else 1 - low[side(j) - s.jr] / low[-1] for j in range(s.n)]); s.ask = rec['mouth']['round']
        o = V[np.array(O['mouth_rows'][2])] - V[r] if len(O['mouth_rows'][2]) == s.n else V[np.array(O['mouth_rows'][1])] - V[r]; s.out = np.arctan2(np.abs(V[r, 2] + o[:, 2]) - np.abs(V[r, 2]), o[:, 1])      # (which way each column's lip stands off the mouth's edge, seen from the front: 0 up, a quarter turn to the side, half down)
        # (at the corners of the shut mouth the lip's first row lies close to the edge: round the open hole that is a notch, so there the lip is let out to its neighbours' width)
        e = np.abs(V[np.array(O['mouth_rows'][1])]) - np.abs(V[r]); s.len = np.maximum(np.hypot(V[np.array(O['mouth_rows'][1]), 1] - V[r, 1], e[:, 2]), 1e-6); s.out_by = np.maximum(gaussian_filter1d(s.len, NOTCH * s.n, mode='wrap') - s.len, 0)
        # soft lips roll in: the edge lies at the bottom of a shallow funnel, its crest halfway out on the lip, and the lining goes back with the edge (record round.roll, a share of half the mouth's width; unsaid: a flat edge)
        s.inner = np.zeros(len(V), bool); s.inner[[v for f, t in zip(C['faces'], C['ftag']) if t == 'cavity' for v in f]] = True; s.roll = s.ask.get('roll', 0.) * s.half
        s.zh = ph._hinge_z(C, V)
        from .head_clip import reach; s.deep = ROUND_THROAT * reach(C, rec)['throat']

    def pose(s, st):
        V = s.V; g = st['jaw'] * s.g; P = V + s.wj[:, None] * (po._turn(V, s.J, g) - V); hy = 0 * V
        if s.hy: wh, pv, k = s.hy; hy = wh[:, None] * (po._turn(V, pv, k * g + st['throat'] * s.deep) - V); P = P + hy
        # the mouth's edge: where the jaw has it, and the round hole the ring draws it to
        q = P[s.row]; up, lo = q[0].copy(), q[s.n // 2].copy(); up[2] = lo[2] = 0; up[:2] += s.ask['lift'] * (up - lo)[:2]; on = np.clip(st['lips'], 0, 1); on = on * (2 - on); th = s.u * np.pi / 2
        corner = np.r_[.5 * (q[s.jr] + q[s.n - s.jr])[0], .5 * (up + lo)[1]]; T = q.copy(); wide = s.half * (1 - s.ask['narrow'])
        for m, mid in ((s.isup, up), (~s.isup, lo)): T[m, :2] = mid[:2] + np.outer(1 - np.cos(th[m]), corner - mid[:2])
        # the lips go with it, each column whole: it keeps its length, tips with the jaw as far as its edge does, and stands off the hole all round. (Each row by its own share of the jaw, the columns beside the
        # corners lay across each other in the wide mouth, 61 places of a longhorn's, and a crease ran from there up the tube: 1 Jan 2027)
        high = max(.5 * float(np.linalg.norm((up - lo)[:2])), 1e-6); way = np.arctan2(np.sin(th) / wide, np.where(s.isup, 1, -1) * np.cos(th) / high); turn = way - s.out; turn[[0, s.n // 2]] = 0
        of = lambda a: (a[s.nj] * s.njw).sum(1); aside = lambda a: (a[s.nj] * s.njw * s.share).sum(1); E = V[s.row]; a, w = of(turn), of(s.wj[s.row])[:, None]
        o = np.c_[V[:, 0] - of(E[:, 0]), V[:, 1] - of(E[:, 1]), np.abs(V[:, 2]) - aside(np.abs(E[:, 2]))]; J = np.r_[s.J[:2], 0.]; o = o + w * (po._turn(J + o, s.J, g) - J - o)
        d = np.hypot(o[:, 1], o[:, 2]); o[:, 1:] *= (1 + of(s.out_by) * np.minimum(d / of(s.len), 1) / np.maximum(d, 1e-9))[:, None]
        L = np.c_[of(T[:, 0]) + o[:, 0], of(T[:, 1]) + o[:, 1] * np.cos(a) - o[:, 2] * np.sin(a), np.sign(V[:, 2]) * (aside(wide * np.sin(th)) + o[:, 1] * np.sin(a) + o[:, 2] * np.cos(a))] + hy
        if s.roll: L[:, 0] += s.roll * np.where(s.inner, 1, np.maximum(1 - np.hypot(o[:, 1], o[:, 2]) / (ROLL_OVER * s.half), 0) ** 2)
        P = P + (on * s.rw)[:, None] * (L - P); s.now = g; s.held = P - V
        if st['cover'] > 0: P = P + po.flare(V, s.wc, s.C['openings']['opercle_hinge'], ROUND_COVER * po.flare_of(s.rec) * st['cover'], s.zh, po.flare_apex(s.C)) - V
        return P


UNFOLD = (1., 1., 1., .7, .25)      # DEFAULT: the lip's rows from the edge out, and how far each one's shade is the open lip's


def unfolded(C, mouth, n):
    """a mouth whose lips roll in is never quite shut, and its lips drawn in lie smooth: the fold behind a shut lip and the pit at its corner are seen by nobody. Their shade was baked into the skin all the
    same, a dark moustache on a cowfish's upper lip (1 Jan 2027). -> per cage vertex, how far its baked shade is to be let go; None for every other mouth"""
    if not (mouth.get('round') or {}).get('roll'): return None
    w = np.zeros(n); [w.__setitem__(np.array(r), np.maximum(w[np.array(r)], k)) for r, k in zip(C['openings']['mouth_rows'], UNFOLD)]; return w


# ---------------------------------------------------------------- the whole range of the mouth as a few shapes
PARTS = ('jaw', 'maxilla', 'throat', 'lips', 'sides', 'cover')      # the six shares a pose takes (the skull lifts by the neck's own joints)
SHAPES = 8            # MEASURED on eleven species: tests/test_mouth_system.py (six leave a gill cover flared on a shut mouth up to 7 % of a head off)
LIPS_FIRST = 2.0      # DEFAULT: the lips count this much more than the cheek in the fit
MOODS = 4             # DEFAULT: how often each of the moods' own moves counts
TAKES = (60, 7)       # moves drawn at random for the fit, and moments of each


def terms(Z):
    """the table's columns: each share, then each pair's product. Shut = all 0 = the fish as built, exactly."""
    Z = np.atleast_2d(Z); n = Z.shape[1]
    return np.stack([Z[:, i] for i in range(n)] + [Z[:, i] * Z[:, j] for i in range(n) for j in range(i, n)], 1)


def takes(n=TAKES[0], seed=2):
    """moments of bites, breaths and held moods through the chain, each with its own speed and depth"""
    r = np.random.default_rng(seed); out = []; dt = 1 / 60; g, _ = gains()
    for q in range(n):
        T = .12 * 10 ** r.uniform(0, 1.2); t = np.arange(0, 5 * T, T / 60); u = r.uniform(.15, 1) * jaw_cmd(t / T, hold=r.choice([.08, 1.5])); X = dict(jaw=u); kp = r.uniform(.5, 1.6)
        for p in PARTS[1:]:
            of, a, b = LAGS[p]; own = r.uniform(0, .4) * np.sin(np.pi * np.clip(t / T / 2, 0, 1)) ** 2 if p in ('throat', 'cover') else 0
            X[p] = np.clip(follow((valve(X[of]) if p == 'cover' else X[of]) + own, dt, a * kp, b * kp) * g[p], 0, 1.05)
        out += [[float(X[p][i]) for p in PARTS] for i in r.integers(0, len(t), TAKES[1])]
    # ... and what a mood does alone: covers flared or a throat puffed on a shut mouth
    for p in ('throat', 'cover', 'sides'):
        for a in (.35, .7, 1.0): out += MOODS * [[a if q == p else 0. for q in PARTS]]
    return np.array(out)


def shapes(M, k=SHAPES, X=None):
    """-> dict(D k x points x 3, table terms x k, states, coefficients, off (99th, worst: shares of the head's length))"""
    X = takes() if X is None else X; P, H = (np.array(q) for q in zip(*((M.pose(dict(zip(PARTS, x))) - M.V, M.held) for x in X))); Y = P.reshape(len(P), -1)
    w = np.repeat(1 + LIPS_FIRST * M.lw, 3)      # (where two lips meet, a small error is a gap)
    U, s, W = np.linalg.svd(Y * w, full_matrices=False); D = W[:k]; T = terms(X); tab = np.linalg.lstsq(T, (Y * w) @ D.T, rcond=None)[0]
    m = np.abs(T @ tab).max(0); D = D * m[:, None]; tab = tab / m      # (each shape's strength stays within -1 .. 1)
    D = np.linalg.lstsq(T @ tab, Y, rcond=None)[0]                     # (the shapes once more, for the strengths the table really gives)
    e = np.linalg.norm((T @ tab @ D - Y).reshape(P.shape), axis=2) / M.head
    return dict(D=D.reshape(k, -1, 3), held=np.linalg.lstsq(T @ tab, H.reshape(len(H), -1), rcond=None)[0].reshape(k, -1, 3), table=tab, X=X, c=T @ tab, off=(float(np.percentile(e, 99)), float(e.max())))


def _normals(P, tri):
    n = np.zeros_like(P); f = np.cross(P[tri[:, 1]] - P[tri[:, 0]], P[tri[:, 2]] - P[tri[:, 0]])
    for i in range(3): np.add.at(n, tri[:, i], f)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def normal_shapes(P0, D, tri, c, weld=None):
    """how each shape turns the skin: the posed mesh's own normals over many poses, laid on the same strengths. `weld`: the points of one place share a normal (a mesh cut along its map's seams)."""
    q = tri if weld is None else weld[tri]; N0 = _normals(P0, q); pick = c[np.linspace(0, len(c) - 1, min(len(c), 90)).astype(int)]
    if weld is None: R = np.array([_normals(P0 + np.tensordot(a, D, 1), q) - N0 for a in pick])
    else: R = np.array([(_normals(P0 + np.tensordot(a, D, 1), q) - N0)[weld] for a in pick])
    return np.linalg.lstsq(pick, R.reshape(len(pick), -1), rcond=None)[0].reshape(len(D), -1, 3)


# ---------------------------------------------------------------- onto a finished fish (fish_near.glb): morph targets, SHAPES of them for where a point goes, SHAPES more for how its normal turns
STILL = 2e-4          # DEFAULT: a point that no shape moves this far (shares of the head's length) is left out of the file
NEAR_ENOUGH = 1e-3    # DEFAULT: farther than this (shares of the body's length) no point of the file may lie from the near level as built a second time: it comes out the same to the last digits (a cowfish: 3e-5), the opening of its eyes laid in (export_glb.py) ...
TWIN = 2e-5           # DEFAULT (body lengths): a point this near to one of the maker's IS that point
SAME_WAY = .25        # DEFAULT: ... and one that is not: the nearest that also goes the way its own skin goes there (this much of the way it goes counts like distance). Two lips and two sheets of a shut gill lie
                      # on each other, so neither nearness nor facing tells whose a point is (29 Dec: scraps of lining outside the cover, slits beside the mouth); the skin it hangs on does
GUM = 24              # DEFAULT: a tooth rides stiffly on at least this many points of its gum


def _teeth(V, N, tri, jaw, NR, gum_jaw, D, c):
    """each tooth a stiff thing on the gum its root stands in -> (where its points go, how they turn) for each shape. V, N, tri: the teeth in the file; jaw, gum_jaw: how far each point goes with the lower jaw.
    (By nearness alone a lower tooth of a shut mouth found the upper gum, 29 Dec: a cloud of loose teeth between the jaws.)"""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    _, w = np.unique(np.round(V, 7), axis=0, return_inverse=True); w = w.ravel(); m = w.max() + 1; e = w[tri]; e = np.r_[e[:, :2], e[:, 1:]]
    of = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(m, m)), False)[1][w]; P0 = np.asarray(NR['V'], float); pick = c[np.linspace(0, len(c) - 1, 60).astype(int)]
    next_ = {}
    for f, t in zip(NR['faces'], NR['tags']):
        if t == 'cavity':
            for v in f: next_.setdefault(v, set()).update(f)
    gum = np.array(sorted(next_)); near_ = [cKDTree(P0[gum[q]]) for q in (gum_jaw[gum] > .5, gum_jaw[gum] <= .5)]; of_ = [gum[gum_jaw[gum] > .5], gum[gum_jaw[gum] <= .5]]
    go = np.zeros((len(pick),) + V.shape); turn = np.zeros_like(go)
    for t in np.unique(of):
        i = np.where(of == t)[0]; side = int(jaw[i].mean() <= .5); d, k = near_[side].query(V[i]); g = {int(of_[side][k[d.argmin()]])}
        while len(g) < GUM:      # (out along the gum itself, never across to the other jaw)
            m = set().union(*(next_.get(v, ()) for v in g)) | g
            if len(m) == len(g): break
            g = m
        g = np.array(sorted(g)); a = P0[g]; a0 = a.mean(0)
        for q, w in enumerate(pick):
            b = a + np.tensordot(w, D[:, g], 1); b0 = b.mean(0); u, _, vt = np.linalg.svd((a - a0).T @ (b - b0)); R = vt.T @ np.diag([1, 1, np.sign(np.linalg.det(vt.T @ u.T))]) @ u.T
            go[q, i] = (V[i] - a0) @ R.T + b0 - V[i]; turn[q, i] = N[i] @ R.T - N[i]
    fit = lambda Y: np.linalg.lstsq(pick, Y.reshape(len(pick), -1), rcond=None)[0].reshape(len(D), -1, 3)
    return fit(go), fit(turn)


def _twins(v, f, jaw, P0, probe):
    """for each point v of a piece of the file (triangles f): the maker's points it stands for and their shares. A point that lies on one is that one; the others learn from the skin they hang on which way they go."""
    from scipy.sparse import coo_matrix, diags
    from scipy.sparse.linalg import cg
    _, a, w = np.unique(np.c_[np.round(v, 6), np.round(jaw, 1)], axis=0, return_index=True, return_inverse=True); w = w.ravel(); x = v[a]; n = len(x)
    T = cKDTree(P0); e, k = T.query(x, k=6); go = probe[k]; on = e < TWIN; same = np.where(on[:, :, None], np.abs(go - go[:, :1]), 0).max((1, 2)) < JOINED / 3; sure = on[:, 0] & same
    t = w[f]; g = np.r_[t[:, :2], t[:, 1:], t[:, [0, 2]]]; g = g[g[:, 0] != g[:, 1]]; q = 1 / np.maximum(np.linalg.norm(x[g[:, 0]] - x[g[:, 1]], axis=1), 1e-5)
    A = coo_matrix((np.r_[q, q], (np.r_[g[:, 0], g[:, 1]], np.r_[g[:, 1], g[:, 0]])), shape=(n, n)).tocsr(); free = np.where(~sure)[0]; way = go[:, 0].copy()
    if len(free) and sure.any():
        L = diags(np.asarray(A.sum(1)).ravel() + 1e-6) - A; Lf = L[free]; rhs = -Lf[:, np.where(sure)[0]] @ way[sure] + 1e-6 * way[free]; Q = Lf[:, free]; pre = diags(1 / Q.diagonal())
        way[free] = np.stack([cg(Q, rhs[:, i], x0=way[free][:, i], M=pre, rtol=1e-5, maxiter=2000)[0] for i in range(rhs.shape[1])], -1)
    K = cKDTree(np.c_[P0, SAME_WAY * probe]); e2, k2 = K.query(np.c_[x, SAME_WAY * way], k=3); s = 1 / np.maximum(e2, 1e-7) ** 2; s /= s.sum(1, keepdims=True)
    k2[sure] = k[sure][:, :1]; s[sure] = [1, 0, 0]
    return k2[w], s[w]


EDGE, REACH = .008, .04      # DEFAULT (body lengths): so far from a gill slit's edge every sheet goes with the edge itself; so far off the skin has nothing of it any more
UPPER = (.12, .38)      # DEFAULT (of the slit's length): so near its upper end the edge has no say over its neighbours, and from here down its whole one
SLACK = .12           # DEFAULT: ... and the pocket stays back under its skin by this share of the way out and down (its few wide facets under a skin that bends came out through it as a dark chip; told as a sum, for a pose adds and takes away shapes)
UNDER = .02           # DEFAULT (body lengths): so deep under a gill cover the skin and the pocket still go with the cover over them, less and less


def _film(P, edges, told, near):
    """a step told at some points of a skin runs out evenly to nothing at the rim of `near` -> add(D, steps of the told points)"""
    from scipy.sparse import coo_matrix, diags
    from scipy.sparse.linalg import splu
    n = len(P); free = near.copy(); free[told] = False; free[~np.isin(np.arange(n), edges)] = False; free = np.where(free)[0]; w = 1 / np.maximum(np.linalg.norm(P[edges[:, 0]] - P[edges[:, 1]], axis=1), 1e-5)
    A = coo_matrix((np.r_[w, w], (np.r_[edges[:, 0], edges[:, 1]], np.r_[edges[:, 1], edges[:, 0]])), shape=(n, n)).tocsr(); L = (diags(np.asarray(A.sum(1)).ravel()) - A).tocsr()[free]; lu = splu(L[:, free].tocsc()) if len(free) else None; B = -L[:, told]
    def add(D, step):
        D[:, told] += step
        if lu is not None:
            for i in range(len(D)): D[i, free] += lu.solve(B @ step[i])
    add.fixed = len(told); return add


def under(M, NR):
    """what lies under a gill cover goes the way of the very spot of the cover over it: (steps, steps without the covers' own swing) -> steps. (At the slit's low, forward end nothing parts the cover and the body, and each took its own share of the throat's
    drop: the body's lip and the pocket came out through the cover, a torn grey patch at the snapper's widest gape and a small one in every breath, 29 Dec.) The body's side stays when the cover swings out; the pocket's outer wall swings with it."""
    C = M.C; O = C['openings']; P = np.asarray(NR['V'], float); S = NR['S']; flaps = set(v for q in O.get('gill_flaps', []) for v in q); mark = lambda q: np.asarray(S @ np.array([float(v in q) for v in range(len(M.V))])).ravel()
    if not flaps or not O.get('gill_rows'): return lambda D, held: D
    cov = np.asarray(S @ np.maximum(np.clip(M.wc, 0, 1), [float(v in flaps) for v in range(len(M.V))])).ravel(); h = len(O['gill_rows'][0][0]) // 2; wall = mark({v for R in O['gill_rows'] for r in R for v, u in zip(r, R[0]) if u in flaps})
    tri = [(f[0], f[i], f[i + 1]) for f, t in zip(NR['faces'], NR['tags']) if t == 'body' and cov[list(f)].min() > .5 for i in range(1, len(f) - 1)]; who, at, share = [], [], []; lie = {}
    if not tri: return lambda D, held: D      # (a stiff box's small cover on the plain level has no face of its own)
    tri = np.array(tri)
    skin = np.zeros(len(P), bool); skin[[v for f, t in zip(NR['faces'], NR['tags']) if t == 'body' for v in f]] = True; gill = np.zeros(len(P), bool); gill[[v for f, t in zip(NR['faces'], NR['tags']) if t == 'gill' for v in f]] = True
    for side in (1, -1):
        t = tri[P[tri][:, :, 2].mean(1) * side > 0]; A, B, K = (P[t[:, i]] for i in range(3)); d = (B[:, 0] - A[:, 0]) * (K[:, 1] - A[:, 1]) - (K[:, 0] - A[:, 0]) * (B[:, 1] - A[:, 1]); ok = np.abs(d) > 1e-12; t, A, B, K, d = t[ok], A[ok], B[ok], K[ok], d[ok]
        lo, hi = P[t][:, :, :2].min((0, 1)), P[t][:, :, :2].max((0, 1)); q = np.where((skin & (cov < .5) | gill & ~skin) & (P[:, 2] * side > 0) & (P[:, :2] >= lo).all(1) & (P[:, :2] <= hi).all(1))[0]
        for v in q:
            x, y, z = P[v]; b = ((x - A[:, 0]) * (K[:, 1] - A[:, 1]) - (K[:, 0] - A[:, 0]) * (y - A[:, 1])) / d; c = ((B[:, 0] - A[:, 0]) * (y - A[:, 1]) - (x - A[:, 0]) * (B[:, 1] - A[:, 1])) / d; over = (b * (B[:, 2] - A[:, 2]) + c * (K[:, 2] - A[:, 2]) + A[:, 2] - z) * side
            j = np.where((b >= -1e-6) & (c >= -1e-6) & (b + c <= 1 + 1e-6) & (over > -1e-4) & (over < UNDER))[0]
            if not len(j): continue
            j = j[over[j].argmin()]; w = (1 - b[j] - c[j], b[j], c[j])
            if skin[v]: who.append(v); at.append(t[j]); share.append(w)
            else: lie[v] = (t[j], w, max(over[j], 0))
    if not who: return lambda D, held: D
    # round the slit's edge every sheet goes with the edge: the cover's round, which hangs over it, was drawn out of points farther up and lagged behind (a red strip at the slit's forward end). Between what is told where to go and the skin beyond
    # REACH each step runs out evenly over the skin (a soap film: no facets beside the slit)
    edge = np.where((mark({v for R in O['gill_rows'] for v in R[0] if v in flaps or v in (R[0][0], R[0][h])}) > .9) & gill)[0]; d, k = cKDTree(P[edge]).query(P, k=3); q = 1 / np.maximum(d, 1e-5) ** 2; q /= q.sum(1, keepdims=True); d = d[:, 0]
    hinge = np.array([max((np.asarray(M.V[R[0][k_]], float) for k_ in (0, h)), key=lambda x: x[1]) for R in O['gill_rows']]); run = [max(float(np.linalg.norm(np.asarray(M.V[R[0][0]], float) - np.asarray(M.V[R[0][h]], float))), 1e-6) for R in O['gill_rows']]
    low = np.min([po.smooth((np.linalg.norm(P - a, axis=1) / b - UPPER[0]) / (UPPER[1] - UPPER[0])) for a, b in zip(hinge, run)], axis=0)      # (the slit's upper end hangs on the hinge, no throat pulls at it: there each skin's own step runs out to a point, and the edge's in its place left a blunt black notch)
    who, at, share = np.array(who), np.array(at), np.array(share); v_ = np.where((skin | gill) & (d < EDGE))[0]; k, q = edge[k[v_]], q[v_]; ours = ((cov > .5) & skin | (wall > .5))[v_][:, None]
    e_ = np.unique(np.sort(np.array([(a, b) for f, t in zip(NR['faces'], NR['tags']) if t == 'body' for a, b in zip(f, (*f[1:], f[0]))]), 1), axis=0); near_ = skin & (d < REACH)
    first, second = _film(P, e_, v_[skin[v_]], near_), _film(P, e_, np.r_[who, np.setdiff1d(v_[skin[v_]], who)], near_ & (cov < .5)); n_ = len(who); on_ = skin[v_]
    hang = []      # (the pocket: its outer wall on the cover, its inner one on the body's skin, each by the few points of it that lie nearest)
    for wall_ in (True, False):
        on, v = np.where(skin & ((cov > .5) == wall_))[0], np.where(gill & ~skin & ((wall > .5) == wall_))[0]
        if not len(v) or len(on) < 5: continue
        d, k_ = cKDTree(P[on]).query(P[v], k=4); k_ = on[k_]; q_ = 1 / np.maximum(d, 1e-5) ** 2; q_ /= q_.sum(1, keepdims=True); d = d[:, 0]
        for i_, u in enumerate(v):
            if wall_ and u in lie: k_[i_, :3], q_[i_, :3], q_[i_, 3], d[i_] = lie[u][0], lie[u][1], 0, lie[u][2]      # (right under the cover: the very spot over it)
        hang.append((v, k_, q_, (1 - po.smooth(d / UNDER))[:, None], np.c_[np.zeros((len(v), 2)), SLACK * wall_ * np.sign(P[v, 2])]))
    def go(D, held):
        D, held = D.copy(), held.copy(); at_edge = lambda A: np.einsum('kvji,vj->kvi', A[:, k], q); b = at_edge(held); a = np.where(ours, at_edge(D), b) - D[:, v_]; b = b - held[:, v_]; a, b = a * low[v_][:, None], b * low[v_][:, None]; D[:, v_[~on_]] += a[:, ~on_]; first(D, a[:, on_]); first(held, b[:, on_])
        step = (np.einsum('kvji,vj->kvi', held[:, at], share) - D[:, who]) * low[who][:, None]; second(D, np.concatenate([step, np.zeros((len(D), second.fixed - n_, 3))], 1))
        for v, k_, q_, m_, in_ in hang: go_ = np.einsum('kvji,vj->kvi', D[:, k_], q_); D[:, v] += m_ * (go_ - in_ * (go_[..., 2] * np.sign(P[v, 2]) - go_[..., 1])[..., None] - D[:, v])
        return D
    return go


def plain(C, V0):
    """level 0 as `write` takes a level: the cage itself (V0: its points as they stand in the file)."""
    from scipy.sparse import identity
    return dict(S=identity(len(V0), format='csr'), V=V0, faces=C['faces'], tags=C['ftag'])


def write(path, C, V, rec, NR, s=None, names=('body_near', 'teeth_near')):
    """the shapes onto the near level NR (cage/near.py build), or level 0 (`plain`), of the finished file `path` -> what an engine needs beside them (swim extras `mouth_shapes`). s: the shapes, if made already: two levels share one table."""
    from . import glbpatch
    M = of(C, V, rec); s = s or shapes(M); S = NR['S']; P0 = np.asarray(NR['V'], float); D = under(M, NR)(*(np.stack([S @ d for d in q]) for q in (s['D'], s['held'])))
    tri = np.array([(f[0], f[i], f[i + 1]) for f in NR['faces'] for i in range(1, len(f) - 1)]); N = normal_shapes(P0, D, tri, s['c'])
    # (a face normal of the maker's points inward or outward as the cage winds; the file's own normals say which)
    js, rest = glbpatch.read(path); mm = C['SL_mm'] / 1000.0; far = STILL * M.head; at = lambda p: np.asarray(p, float) / mm      # glTF metres -> record units: the same three ways (x to the tail, y up, z to the fish's own side +1, export_glb.py B). Turned over in z the shapes of each side were read off the other one: no harm on a body that is its own mirror image to the last point, and a cowfish's close level, which is not, was refused (1 Jan 2027)
    B = glbpatch.Points(js, rest); T = cKDTree(P0); done = {}
    probe = np.concatenate(list(np.tensordot((terms([(1, 1, .8, 1, .72, 0), (.4, .9, 1, 1, 1, 1)]) @ np.array(s['table'])), D, 1)), 1)      # (where every point goes in a wide open mouth and as it closes with the covers out)
    held = []
    def one(v, ds):      # (points of one place are one point of the fish, on whichever map or material: they go together)
        _, w = np.unique(np.round(v, 6), axis=0, return_inverse=True); w = w.ravel(); c = np.bincount(w); return [np.stack([np.bincount(w, x[..., i], len(c)) / c for i in range(3)], -1)[w] for x in ds]
    for m in js['meshes']:
        if m['name'] not in names: continue
        for p in m['primitives']:
            p.pop('targets', None); v = at(B.get(p['attributes']['POSITION'])); nn = B.get(p['attributes']['NORMAL']); f = B.get(p['indices']).reshape(-1, 3).astype(int)
            if m['name'] == names[1]: d, n = _teeth(v, nn, f, B.bone(p, 'jaw'), NR, S @ M.wj, D, s['c']); off = 0.0
            else:
                k, w = _twins(v, f, B.bone(p, 'jaw'), P0, probe); off = float(np.linalg.norm(P0[k[:, 0]] - v, axis=1).max())
                own = _normals(P0, tri); face = np.sign((own[T.query(v)[1]] * nn).sum()) or 1.0
                d = np.einsum('kvji,vj->kvi', D[:, k], w); n = np.einsum('kvji,vj->kvi', N[:, k], w) * face
                if off > NEAR_ENOUGH: raise SystemExit(f'mouth shapes: {path}: a point of the file lies {off:.5f} of the length from the near level it should be')
            held.append((m['name'], p, v, d, n, off))
        m['weights'] = [0.0] * (2 * len(D))
    skin = [h for h in held if h[0] == names[0]]; whole = one(np.concatenate([h[2] for h in skin]), np.concatenate([h[3] for h in skin], 1)); cut = np.cumsum([0] + [len(h[2]) for h in skin]); at_ = 0
    for name, p, v, d, n, off in held:
        if name == names[0]: d = np.stack([w[cut[at_]:cut[at_ + 1]] for w in whole]); at_ += 1
        go = np.where(np.linalg.norm(d, axis=2).max(0) > far)[0]; done[name + ' ' + str(p.get('material'))] = (len(v), len(go), round(off, 7))
        p['targets'] = [dict(POSITION=B.add(len(v), go, (d[i][go] * mm))) for i in range(len(D))] + [dict(POSITION=B.add(len(v), go, n[i][go])) for i in range(len(D))]
    glbpatch.write(path, js, B.bytes())
    return dict(shapes=len(D), parts=list(PARTS), table=[[round(float(q), 5) for q in r] for r in s['table']], lags={p: [q[0], q[1], q[2]] for p, q in LAGS.items()}, gains={p: round(float(q), 4) for p, q in gains()[0].items()}, valve=SHUT,
        off_pct_head=[round(100 * q, 3) for q in s['off']], rule='share of each part (parts) -> its table: each share, then each pair s_i s_j (i <= j); terms x table = how strongly each shape is on; morph targets 0 .. shapes-1 move a point, the next as many its normal (as positions)'), done


def near_of(out, rec_path):
    """a finished build's near level once more, from its own folder (the maker's numbers are the same each time)."""
    import json, os
    from .cage import near as NEARL, sculpt as SCULPT
    from .face import Face
    from .form import Form
    from .record import adapt
    C = json.load(open(os.path.join(out, 'cage.json'))); V = np.load(os.path.join(out, 'cage.npz'))['V']; rec = adapt(rec_path, C.get('style')); F = Form(rec)
    NR = NEARL.build(C, V, F, Face(F)); NR['V'] = SCULPT.press(NR['V'], C.get('sculpt'), sorted({v for f, t in zip(NR['faces'], NR['tags']) if t not in NEARL.INNER_TAGS for v in f}))
    from .eye_look import outline as EYE_FORM      # (the export's last touch: the eyes' own opening, a soft field over the whole face)
    raw = json.load(open(rec_path)); raw = raw.get('record', raw); NR['V'] = EYE_FORM.opened(NR['V'], C['eyes'], EYE_FORM.form(((raw.get('skeleton') or {}).get('eye') or {}).get('outline'), EYE_FORM.OPENING)) + NR['S'] @ po.jaw_lead(C, V, rec); return C, V, rec, NR


if __name__ == '__main__':      # python -m creature_maker.mouth_system BUILD_FOLDER RECORD.json: the shapes onto a fish that is built already
    import json, os, sys
    C, V, rec, NR = near_of(sys.argv[1], sys.argv[2]); x, done = write(os.path.join(sys.argv[1], 'fish_near.glb'), C, V, rec, NR); print(done, x['off_pct_head'])
    from . import glbpatch
    p = os.path.join(sys.argv[1], 'swim.json'); w = json.load(open(p)); w['mouth_shapes'] = x; json.dump(w, open(p, 'w'), indent=1)
    for n in ('fish_near.glb', 'fish.glb', 'fish_LOD1.glb', 'fish_LOD2.glb'):
        q = os.path.join(sys.argv[1], n); js, rest = glbpatch.read(q)
        for nd in js['nodes']:
            if nd.get('name') == 'rig' and 'swim' in nd.get('extras', {}).get('alien_ocean', {}): nd['extras']['alien_ocean']['swim']['mouth_shapes'] = x
        glbpatch.write(q, js, rest)
