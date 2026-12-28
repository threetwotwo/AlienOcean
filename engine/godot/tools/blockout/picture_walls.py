"""The rock walls of the locked giant ray picture (plans/look/dream_dec22/src/k1.py + rock.py: the same forms, seeds and paint), grown again for the game: what canyons_level.py sets into
the open world's canyon. Picture frame: x right, y away, z up from its sand; ORIGIN and the turn (it looks east) say where that lies in the level. Needs numpy, numba, scipy."""
import math, os, sys
import numpy as np
from numba import njit, prange
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "reef_rock"))
from grid import vnoise, _h
A = np.array
ORIGIN = (116.2, 16.1, -19.4)
EYE = (102., 15.2, -17.7)      # where the picture was taken from: nothing stands right before it
to_level = lambda P: np.c_[ORIGIN[0] + P[:, 1], ORIGIN[1] - P[:, 0], ORIGIN[2] + P[:, 2]]
to_picture = lambda P: np.c_[ORIGIN[1] - P[:, 1], P[:, 0] - ORIGIN[0], P[:, 2] - ORIGIN[2]]

# ---- the stone's own form (rock.py)
@njit(cache=True,fastmath=True)
def smin(a,b,k):
    h=max(k-abs(a-b),0.0)/k; return min(a,b)-h*h*k*0.25
@njit(cache=True,fastmath=True)
def fbm(x,y,z,s,o):
    a=0.5; r=0.0
    for i in range(o): r+=a*vnoise(x,y,z,s+i*17); x*=2.03; y*=2.03; z*=2.03; a*=0.5
    return r
@njit(cache=True,fastmath=True)
def worley(x,y,z,s):
    i,j,k=int(math.floor(x)),int(math.floor(y)),int(math.floor(z)); a=9.0; b=9.0; w=0.0
    for p in range(i-1,i+2):
        for q in range(j-1,j+2):
            for r in range(k-1,k+2):
                d=(x-p-_h(p,q,r,s))**2+(y-q-_h(p,q,r,s+1))**2+(z-r-_h(p,q,r,s+2))**2
                if d<a: b=a; a=d; w=_h(p,q,r,s+3)
                elif d<b: b=d
    return math.sqrt(a),math.sqrt(b),w
@njit(parallel=True,cache=True,fastmath=True)
def field(lo,h,n,P,S,seed,bed,bedamp,warp,crack,csize,knob,ksize):
    """P rows: kind(0 ellipsoid,1 capsule,2 cut capsule) ax ay az bx by bz ra rb sx sy sz k. >0 outside"""
    F=np.empty((n[0],n[1],n[2]),np.float32)
    for i in prange(n[0]):
        for j in range(n[1]):
            for k in range(n[2]):
                x0,y0,z0=lo[0]+i*h,lo[1]+j*h,lo[2]+k*h
                f=1.0/(6*warp)
                x=x0+warp*vnoise(x0*f,y0*f,z0*f,seed)+0.4*warp*vnoise(x0*f*2.3,y0*f*2.3,z0*f*2.3,seed+3)
                y=y0+warp*vnoise(x0*f+9,y0*f,z0*f,seed+1)+0.4*warp*vnoise(x0*f*2.3+4,y0*f*2.3,z0*f*2.3,seed+4)
                z=z0+0.5*warp*vnoise(x0*f,y0*f+9,z0*f,seed+2)
                d=1e3
                for q in range(len(P)):
                    p=P[q]
                    if p[0]==0:
                        qx,qy,qz=(x-p[1])/p[9],(y-p[2])/p[10],(z-p[3])/p[11]; e=math.sqrt(qx*qx+qy*qy+qz*qz); m=min(p[9],p[10],p[11]); g=(e-1)*m*(0.6+0.4*min(e,2.0)); d=smin(d,g,p[12])
                    else:
                        vx,vy,vz=p[4]-p[1],p[5]-p[2],p[6]-p[3]; t=((x-p[1])*vx+(y-p[2])*vy+(z-p[3])*vz)/max(vx*vx+vy*vy+vz*vz,1e-9); t=min(max(t,0.0),1.0)
                        g=math.sqrt(((x-p[1]-t*vx)/p[9])**2+((y-p[2]-t*vy)/p[10])**2+((z-p[3]-t*vz)/p[11])**2)*min(p[9],p[10],p[11])-(p[7]+(p[8]-p[7])*t)*min(p[9],p[10],p[11])
                        if p[0]==1: d=smin(d,g,p[12])
                        else: d=-smin(-d,g,p[12])
                if abs(d)<4*max(bedamp,knob,crack)+4*h:
                    # beds: ledges stand out, soft beds are worn back; thickness varies
                    zz=z0+0.35*bed*fbm(x0/(bed*5),y0/(bed*5),1.7,seed+20,2)
                    u=zz/bed+0.6*vnoise(0.3,0.7,zz/(bed*3),seed+21); c=u-math.floor(u); w=_h(int(math.floor(u)),3,1,seed+5)
                    s=min(c/0.22,1.0)*min((1-c)/0.12,1.0); s=s*s*(3-2*s)
                    patch=0.5+0.5*vnoise(x0/(bed*4),y0/(bed*4),z0/(bed*3),seed+22)
                    d+=bedamp*(1-s*(0.55+0.75*w))*(0.35+0.9*patch)
                    # joints
                    a,b,w2=worley(x0/csize+3,y0/csize,z0/(csize*0.8),seed+6); e=b-a
                    d+=crack*math.exp(-(e/0.07)**2)*(0.3+0.9*patch); d-=crack*1.1*(w2-0.5)
                    # coralline knobs: gathered in places, open faces quiet
                    m=min(max(1.4*vnoise(x0/(ksize*9),y0/(ksize*9),z0/(ksize*9),seed+30)+0.35,0.0),1.0)
                    a,b,w3=worley(x0/ksize,y0/ksize,z0/ksize,seed+7); d-=knob*m*(max(0.0,1-1.25*a)**1.0)
                    d+=0.35*knob*fbm(x0/ksize*0.7,y0/ksize*0.7,z0/ksize*0.7,seed+9,3)
                F[i,j,k]=d
    return F
def E(c,r,k=.6): return [0,*c,0,0,0,0,0,*r,k]
def C(a,b,ra,rb,k=.6,s=(1,1,1),cut=False): return [2 if cut else 1,*a,*b,ra,rb,*s,k]

# ---- its paint (uw.py)
def lin(h):
    c=A([int(h.lstrip('#')[i:i+2],16)/255 for i in (0,2,4)]); return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
CR=dict(lilac='#978a90',rose='#a86a70',cream='#cdb596',ochre='#b58a55',sage='#7f9474',slate='#8f7c73',deep='#65504c',crust='#b8607c',sponge='#c4693a',white='#e3d8c6')      # slate, deep: the picture had them blue, and its lamps warmed them; the game's shade is the water's own blue, so here the stone's own paint is warm grey and brown, and reads mauve and plum. crust, sponge: what lives under a ledge, pink coralline algae and orange sponge
def stone_paint(V,F,seed=1,scale=1.,warm=1.):
    """families of crust by light and slope: sun tops, walls, hollows; edges pale and worn, creases dark and violet"""
    from scipy import sparse; from grid import vnoise
    E=np.concatenate([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]); W=sparse.coo_matrix((np.ones(2*len(E)),(np.r_[E[:,0],E[:,1]],np.r_[E[:,1],E[:,0]])),(len(V),)*2).tocsr(); W=sparse.diags(1/np.maximum(np.asarray(W.sum(1)).ravel(),1))@W
    fn=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); Nn=np.zeros_like(V)
    for i in range(3):
        for a in range(3): Nn[:,a]+=np.bincount(F[:,i],fn[:,a],len(V))
    Nn/=np.linalg.norm(Nn,axis=1)[:,None]+1e-9; h=np.linalg.norm(V[F[:,0]]-V[F[:,1]],axis=1).mean()
    U=V.copy(); cav=np.zeros(len(V))
    for it in range(1,25):
        U=W@U
        if it in (4,10,24): cav+=((U-V)*Nn).sum(1)/(h*math.sqrt(it))      # >0 = hollow
    cav=np.clip(cav/1.2,-1,1); up=Nn[:,2]; from numba import njit,prange
    n=_noise(V/scale,seed); a,b,c,d=n.T; col=lambda k:lin(CR[k])
    base=np.where((up>.45)[:,None],col('cream')*warm*(.9+.1),col('lilac')); mix=lambda C,k,t:C*(1-t[:,None])+k*t[:,None]; ss=lambda x,a,b:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
    t=ss(up+.25*a,.15,.75); base=mix(np.tile(col('lilac'),(len(V),1)),col('cream'),t); base=mix(base,col('rose'),.75*ss(b+.15*c,.12,.34)*(1-.6*t)); base=mix(base,col('ochre'),.65*ss(a-.3*b+.1*d,.18,.38)*t); base=mix(base,col('sage'),.6*ss(c+.2*d,.2,.42)); base=mix(base,col('slate'),.75*ss(-up,.1,.7)); lee=ss(-up,-.25,.35); base=mix(base,col('crust'),.7*lee*ss(b-.2*a+.1*d,.02,.26)); base=mix(base,col('sponge'),.75*lee*ss(a+.35*c-.2*b,.24,.4)); base=mix(base,col('deep'),.7*ss(cav,.12,.6)); base=mix(base,col('white'),.55*ss(-cav,.1,.5)*ss(up,-.3,.5)); base=base*(1+.22*d)[:,None]; return np.clip(base,.01,1),Nn,cav
def _noise(P,seed):
    from numba import njit,prange; global _nz
    if '_nz' not in globals():
        from grid import vnoise
        @njit(parallel=True,fastmath=True)
        def _nz(P,s):
            o=np.empty((len(P),4),np.float32)
            for i in prange(len(P)):
                x,y,z=P[i,0],P[i,1],P[i,2]
                for j,f in enumerate((.35,.55,.8,3.5)):
                    q=0.0; a=.6; g=f
                    for k in range(4): q+=a*vnoise(x*g+j*7,y*g,z*g,s+j*31+k); g*=2.1; a*=.5
                    o[i,j]=q
            return o
    return _nz(np.asarray(P,np.float64),seed)

# ---- the five walls (k1.py): one mass with buttresses, stepped back at three ledges
def butt(x,y,sd,s=1.,top=17.):      # s: +1 = left wall (faces +x), -1 = right wall
    r=np.random.default_rng(sd); q=lambda a: x+s*a+r.normal()*.25; yy=lambda: y+r.normal()*.5
    return [C((q(-2.4),y,-3),(q(-2.6),y+.3,top-2.5),3.5,2.6,1.2),E((q(1.3),yy(),1.6),(2.6,3.0,1.7),1.1),E((q(.75),yy(),4.1),(3.3,3.4,.85),.55),E((q(.2),yy(),8.5),(3.1,3.2,.80),.55),E((q(-.5),yy(),13.1),(3.3,3.3,.80),.55),E((q(-1.2),yy(),top-.7),(3.0,3.0,1.0),.8)]
WL=butt(-7.6,-3.4,3)+[E((-4.9,-6.4,.1),(2.2,1.7,1.2),.6),E((-5.6,-7.4,1.5),(1.5,1.3,.7),.4)]
WR=butt(8.6,-.8,5,-1.,16.2)+[E((6.2,-4.4,.0),(2.3,1.8,1.2),.6),E((7.4,-5.2,1.5),(1.6,1.4,.7),.4)]
BL=butt(-10.6,9.,7,1.,16.4)+butt(-8.4,19.,8,1.,17.)+[C((-17,-6,6),(-16,26,6),6.,6.,3.,(1,1,1.7))]
BR=butt(11.8,9.5,9,-1.,17.)+butt(8.9,21.,10,-1.,15.5)+[C((18.4,-6,6),(18,28,6),6.,6.,3.,(1,1,1.7))]
FA=butt(-8.2,31,11,1.,15.5)+butt(-3.6,43,12,1.,13.)+butt(12.5,38,13,-1.,16.5)+butt(9.6,58,14,-1.,12.)+butt(-1.5,66,15,1.,15.)+[C((-22,26,6),(-20,60,6),7,7,3.,(1,1,1.6)),C((23,28,6),(24,64,6),7,7,3.,(1,1,1.6))]
# not in the picture, seen from the calm garden and from the way in (27 Dec 2026): the long wall right of WR stood flat, its top a ruler's line (blind judges: "a dam"); two more towers and broken blocks on its top
GW=butt(12.4,-7.6,21,-1.,17.9)+butt(12.9,-13.6,22,-1.,13.6)+[E((15.2,-3.4,16.9),(2.6,2.0,.95),.5),E((15.6,-12.6,17.2),(2.4,1.7,1.0),.5),E((15.0,-15.6,15.6),(2.6,1.8,1.2),.5)]
# and left of the gate, before WL: seen from the garden the level's own wall there is open from behind; these are whole all round
GL=butt(-10.8,-12.2,23,1.,15.2)+butt(-13.0,-18.,24,1.,11.5)
_K = dict(bed=1.35, bedamp=.34, warp=.7, crack=.09, csize=2.2, knob=.05, ksize=.34); _B = dict(_K, bed=1.9, bedamp=.5, warp=1.)
WALLS = {"WL": (WL, (-15, -10.5, -1.), (-1.6, 2.2, 18.4), .06, 3, 1.1, _K, .5), "WR": (WR, (3.4, -8.4, -1.), (16, 4.6, 17.6), .06, 8, 1.1, _K, .5), "BL": (BL, (-20, 3, -1.), (-3, 25, 18.6), .12, 5, 1.8, _B, .45),
    "BR": (BR, (4.4, 3, -1.), (21, 27, 18.6), .12, 6, 1.8, _B, .45), "GW": (GW, (7.2, -18.6, -1.), (19.6, -1.6, 18.6), .09, 17, 1.4, dict(_K, bed=1.6, bedamp=.42), .45), "GL": (GL, (-20, -23.6, -1.), (-5.2, -6.6, 16.8), .09, 19, 1.3, dict(_K, bed=1.5, bedamp=.4), .45), "FA": (FA, (-24, 26, -1.), (26, 76, 18.6), .24, 7, 2.4, dict(_K, bed=2.6, bedamp=.7, warp=1.4, knob=.1, ksize=.8), .45)}      # forms, box, cell m, seed, paint's scale, stone, share of triangles kept

def grown(name, h=None):      # solid > 0, on the level's axes: (field [x, y, z], its first corner, cell)
    P, lo, hi, h0, seed, _, k, _ = WALLS[name]; h = h or h0; n = np.ceil((A(hi) - lo) / h).astype(int) + 1
    F = -field(A(lo, float), h, n, A(P, float), 0, seed, k["bed"], k["bedamp"], k["warp"], k["crack"], k["csize"], k["knob"], k["ksize"])
    F[[0, -1]] = -1; F[:, [0, -1]] = -1; F[:, :, -1] = -1; F = F.transpose(1, 0, 2)[:, ::-1]      # (its foot stays open: it stands in the sand)
    return np.ascontiguousarray(F), A([ORIGIN[0] + lo[1], ORIGIN[1] - (lo[0] + (n[0] - 1) * h), ORIGIN[2] + lo[2]]), np.full(3, h)

def together(xs, ys, zs):      # all five on one grid of the level (-9 where there is nothing)
    out = np.full((len(xs), len(ys), len(zs)), -9., "f4"); h = xs[1] - xs[0]
    for w in WALLS:
        F, o, c = grown(w, h); i = np.round((o - [xs[0], ys[0], zs[0]]) / h).astype(int); a = np.maximum(i, 0); b = np.minimum(i + F.shape, out.shape); s = tuple(slice(*q) for q in zip(a, b)); t = tuple(slice(*q) for q in zip(a - i, b - i)); out[s] = np.maximum(out[s], F[t])
    return out

def paint(name, V, T): return stone_paint(to_picture(V).astype(float), T, WALLS[name][4], WALLS[name][5])[0]

def sand(px, py):      # the picture's sand (common.py sand, without its fine ripples: the sand's skin has them), m above the picture's zero
    P = np.stack([px, py, 0 * px], -1).reshape(-1, 3); d = _noise(P * .35, 9)[:, 0] * .8 + _noise(P * 1.1, 10)[:, 1] * .10
    for hx, hy, r, h in ((-7, -4, 4.5, .7), (8.5, -1.5, 4.8, .7), (-10, 12, 7, 1), (11, 14, 7, 1)): d += h * np.exp(-(np.hypot(P[:, 0] - hx, P[:, 1] - hy) / r) ** 4 * .7)
    return (d + .1).reshape(px.shape)

def behind(solid, xs, ys, zs, mid, deep=4.0):      # where another wall may still stand among these: > 0 from `deep` m behind their fronts, seen from the way's middle (mid: its y at each x); free before and past them
    X = xs[:, None]; left = ys[None] > mid[:, None]; Y = np.broadcast_to(ys, left.shape); out = np.full(solid.shape, 9., "f4")
    from scipy.ndimage import gaussian_filter
    for k in range(len(zs)):
        s = solid[..., k] > 0; a = np.where(s & left, Y, 99).min(1); b = np.where(s & ~left, Y, -99).max(1)
        fill = lambda f, none: np.interp(xs, xs[np.abs(f) < 90], f[np.abs(f) < 90]) if (np.abs(f) < 90).sum() > 20 else np.full(len(xs), none)
        a, b = gaussian_filter(fill(a, 60), 4), gaussian_filter(fill(b, -60), 4); far = np.maximum(100.5 - X, X - 187)      # their first and last metres
        out[..., k] = np.maximum(np.maximum(ys[None] - a[:, None], b[:, None] - ys[None]) - deep, far)
    return out
