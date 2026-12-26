"""Atlas's body as one smooth field (26 Dec 2026, companions thread): distances to simple forms, melted together, then turned into a mesh whose points lie exactly on the skin.
x sideways, y forward, z up, metres. The shared parts (eye, jet, lamp, joint) come from tools/small_sub/mission_kit.py."""
import sys, os; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "small_sub"))
from mission_kit import *
bpy.utils.expose_bundled_modules(); import openvdb
VOX = .0024
def jet(r, at, R, d): thruster(r, at, d, R)
def hydrophone(parent, at, d, R=.020):
    """a sound ear: ribbed dark rubber in a titanium rim"""
    T = lambda p: turned([(a*R, b*R) for a, b in p], at, d, 32); mesh("ear_rim", T([(0,-.6),(1.12,-.6),(1.18,-.1),(1.12,.22),(.98,.22),(.95,.05)]), "titanium", parent, 50)
    mesh("ear_rubber", T([(0,-.4),(.96,-.4),(.96,.06),(.84,.22),(.74,.10),(.62,.26),(.50,.12),(.36,.28),(.22,.14),(.10,.28),(0,.29)]), "graphite", parent)
V = A = lambda *a: np.array(a, float)
def seg(p,a,b,ra,rb,sy=1.,sz=1.):
    a,b=V(*a),V(*b); s=V(1,sy,sz); q=(p-a)*s; d=(b-a)*s
    h=np.clip((q@d)/(d@d),0,1); return (np.linalg.norm(q-h[:,None]*d,axis=1)-(ra+(rb-ra)*h))/max(1,sy,sz)
def pipe(p,pts,rs,n=14,**k):
    """one tapered bent tube through the points (Catmull-Rom)"""
    P=np.array(pts,float); P=np.vstack([2*P[0]-P[1],P,2*P[-1]-P[-2]]); R=np.array([rs[0],*rs,rs[-1]],float)
    c=[];r=[]
    m=len(pts)-1; per=max(9,3*n//m)
    for i in range(1,m+1):
        for t in np.linspace(0,1,per,endpoint=(i==m)):
            f=lambda A:.5*(2*A[i]+(A[i+1]-A[i-1])*t+(2*A[i-1]-5*A[i]+4*A[i+1]-A[i+2])*t*t+(3*A[i]-A[i-1]-3*A[i+1]+A[i+2])*t**3)
            c.append(f(P)); r.append(f(R))
    d=np.full(len(p),9.)
    for i in range(len(c)-1): d=U(.02,d,seg(p,c[i],c[i+1],r[i]-.002,r[i+1]-.002,**k))
    return d
def blob(p,c,r,tilt=0):
    q=p-V(*c)
    if tilt: t=np.radians(tilt); q=np.stack([q[:,0]*np.cos(t)+q[:,2]*np.sin(t),q[:,1],-q[:,0]*np.sin(t)+q[:,2]*np.cos(t)],1)
    r=V(*r); k0=np.linalg.norm(q/r,axis=1); k1=np.linalg.norm(q/r**2,axis=1); return k0*(k0-1)/np.maximum(k1,1e-6)
def U(k,*d):
    o=d[0]
    for e in d[1:]: h=np.maximum(k-np.abs(o-e),0)/k; o=np.minimum(o,e)-h*h*h*k/6
    return o
def cut(k,a,b): return -U(k,-a,b)
class Blade:
    """a long flat ear: centre line, half width along it, the direction it is wide in"""
    N = 144      # pieces of the centre line: with 48 each piece showed as a stripe on the lit skin
    def __init__(s, pts, W, T, wide):
        n = s.N; s.C = curve(pts, n); s.t = np.linspace(0, 1, n); k = np.linspace(0, 1, len(W)); s.W = curve([(a, b, 0) for a, b in zip(k, W)], n)[:,1]; s.T = np.linspace(T[0], T[1], n)
        D = np.gradient(s.C, axis=0); s.D = D/np.linalg.norm(D, axis=1)[:,None]; wide = np.array(wide, float); wide = np.stack([np.interp(s.t, np.linspace(0, 1, len(wide)), wide[:,j]) for j in range(3)], 1) if wide.ndim == 2 else np.tile(wide, (n, 1))
        w = wide-s.D*(wide*s.D).sum(1)[:,None]; s.w = w/np.linalg.norm(w, axis=1)[:,None]; s.n = np.cross(s.D, s.w)
    def own(s, p):
        """a point in the blade's own frame: across, through, past the ends (m), place along it (0..1), half width and half thickness there"""
        n = s.N; best = np.full(len(p), 9.); I = np.zeros(len(p))
        for i in range(n-1):
            d = s.C[i+1]-s.C[i]; h = np.clip((p-s.C[i])@d/(d@d), 0, 1); r = np.linalg.norm(p-s.C[i]-h[:,None]*d, axis=1); k = r < best; best[k] = r[k]; I[k] = i+h[k]
        g = lambda X: np.stack([np.interp(I, np.arange(n), X[:,j]) for j in range(X.shape[1])], 1); q = p-g(s.C)
        W, T = np.interp(I, np.arange(n), s.W), np.interp(I, np.arange(n), s.T); return (q*g(s.w)).sum(1), (q*g(s.n)).sum(1), (q*g(s.D)).sum(1), I/(n-1), np.maximum(W, T*.8), T
    def __call__(s, p, grow=0.):
        a, b, c, _, W, T = s.own(p); W, T = W+grow, T+grow; c = np.where(c > 0, c*T/(W*.95), c)      # the free end is round, not chopped
        k0 = np.sqrt((a/W)**2+(b/T)**2+(c/T)**2); k1 = np.sqrt((a/W**2)**2+(b/T**2)**2+(c/T**2)**2); return k0*(k0-1)/np.maximum(k1, 1e-6)
    def band(s, t, mirror=True, w=.0035):
        """a seam across the blade at t"""
        i = int(t*(s.N-1)); c = s.C[i]; d = s.D[i]
        def f(p): q = sym(p) if mirror else p; v = q-c; return np.maximum(np.abs(v@d)-w, np.linalg.norm(v, axis=1)-.085)
        return f
    def at(s, t, side=0, up=0): i = int(t*(s.N-1)); return s.C[i]+s.w[i]*side*s.W[i]+s.n[i]*up*s.T[i], s.n[i]
def sym(p): q = p.copy(); q[:,0] = np.abs(q[:,0]); return q
def field(name, f, m, r, lo=(-.42,-.66,-.36), hi=(.42,.36,.60), vox=0, exact=2):
    """turn a field into a mesh; only the cells near the skin are worked out finely"""
    lo, hi = A(*lo), A(*hi); B = 8; VOX = vox or globals()["VOX"]; n = (np.ceil((hi-lo)/(VOX*B))).astype(int); S = VOX*B
    ax = [lo[i]+S*(np.arange(n[i])+.5) for i in range(3)]; P = np.stack(np.meshgrid(*ax, indexing="ij"), -1).reshape(-1, 3); d = f(P); near = np.nonzero(np.abs(d) < S*3)[0]
    G = np.repeat(np.repeat(np.repeat(np.where(d < 0, -.01, .01).reshape(n).astype("f4"), B, 0), B, 1), B, 2); o = np.stack(np.meshgrid(*[np.arange(B)]*3, indexing="ij"), -1).reshape(-1, 3)
    for k in range(0, len(near), 1500):
        c = np.stack(np.unravel_index(near[k:k+1500], n), 1)*B; I = (c[:,None]+o[None]).reshape(-1, 3); G[I[:,0], I[:,1], I[:,2]] = np.clip(f(lo+VOX*(I+.5)), -.01, .01)
    g = openvdb.FloatGrid(.01); g.copyFromArray(G); V, F = g.convertToQuads(0.); V = lo+VOX*(V+.5)
    E = np.vstack([F[:, [0,1]], F[:, [1,2]], F[:, [2,3]], F[:, [3,0]]]); E = np.unique(np.sort(E, 1), axis=0); deg = np.zeros(len(V)); np.add.at(deg, E[:,0], 1); np.add.at(deg, E[:,1], 1)
    def slope(V, d=None): return np.stack([f(V+e)-f(V-e) for e in np.eye(3)*.0008], 1)/.0016
    for k in range(exact+3):      # every point exactly onto the skin; between, the points spread evenly along it, so an edge runs as a line and not as a saw
        d = f(V); g_ = slope(V); st = (d/np.maximum((g_**2).sum(1), .2))[:,None]*g_; V = V-st*np.minimum(1, VOX*.6/np.maximum(np.linalg.norm(st, axis=1), 1e-9))[:,None]
        if k < exact+1:
            c = np.zeros_like(V); np.add.at(c, E[:,0], V[E[:,1]]); np.add.at(c, E[:,1], V[E[:,0]]); V = V+.6*(c/np.maximum(deg, 1)[:,None]-V)
    return mesh(name, (V, F[:, ::-1].tolist()), m, r, 50)
def cast(r, body, seams, inset=.006):
    """one heavy casting: pale plates over a slate body that shows only in the seams"""
    def plates(p):
        d = body(p)
        for s in seams: d = cut(.004, d, s(p))
        return d
    field("shell", plates, "shell", r); field("frame", lambda p: body(p)+inset, "slate", r)
def eyecut(p, y, R, z=0): q = p-A(0,0,z); return np.maximum(np.hypot(q[:,0], q[:,2])-R*1.22, (y-R*.9)-q[:,1])
def face(r, y, R, z=0, lz=-.092, lx=.080):
    eye(r, (0, y, z), R)
    for s in (-1, 1): lamp(r, (s*lx, y-.042, lz+z), (s*.10,1,-.12), .0135)
def jets(r, y1, x=.140, z=-.062, R=.045):
    for s in (-1, 1): jet(r, (s*x, y1-.012, z), R, AIM(s))
def haunch(d, q, y0, y1, x=.140, z=-.062, R0=.074, R1=.064): return U(.055, d, seg(q, (x-.012, y0, z), (x, y1+.01, z), R0, R1))
def bore(d, q, y1, x=.140, z=-.062, R=.051): t = np.hypot(q[:,0]-x, q[:,2]-z); d = cut(.012, d, np.maximum(t-.076, q[:,1]-y1)); return cut(.006, d, np.maximum(t-R, q[:,1]-y1-.05))
def tail(r, y, z=0, R=.020): mesh("tail_ring", turned([(0,.012),(R*1.5,.012),(R*1.55,-.002),(R*1.25,-.010),(R*1.05,-.006)], (0,y,z)), "slate", r, 50); mesh("tail_light", grid(ell(R, R*.75, R, (0,y-.004,z)), 28, 16), "status", r)
ring = lambda y, *blades, w=.0035: (lambda p: np.max([np.abs(p[:,1]-y)-w]+[.010-b(sym(p) if m else p) for b, m in blades], axis=0))      # a seam round the body that stops at the blades
AIM = lambda s: (-s*.15, .96, .24)      # the water leaves a little outward and down, under her
