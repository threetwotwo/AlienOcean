"""The calm garden with its sand sunk between the corals: rooms of water joined by gaps, as a grey level to swim in (thread "Rethink how she
explores the world", 28 Dec 2026; the idea and its numbers: project files plans/exploration_dec28/). Every big coral stays where it stands.
  python3 tools/blockout/garden_rooms_level.py [--fresh]      writes sandboxes/grey_garden_rooms and, for the comparison, its today.json (the same corals and stones on today's ground)
Reads the calm garden's own record, stones and corals (fetched assets) and the stone wave's mesh (WAVE, project files). Needs numpy, scipy, scikit-image,
fast-simplification, trimesh. Frame: the garden picture's, x right, y away, z over the sea."""
import base64, json, os, sys
import numpy as np
from scipy.ndimage import distance_transform_edt as edt, gaussian_filter as gf, map_coordinates as mc, binary_dilation, label, minimum_filter
from scipy.spatial import cKDTree
HERE = os.path.dirname(os.path.abspath(__file__)); G = os.path.normpath(os.path.join(HERE, "..", "..")); sys.path.insert(0, HERE)
from grey_rock import noise, normals, write_rock
from through import mesh as load_mesh
C = .5; X = np.arange(-54, 74, C); Y = np.arange(-66, 52, C); Zs = np.arange(-25, 1.01, C); XX, YY = np.meshgrid(X, Y, indexing="ij")
OUT = os.path.join(G, "sandboxes", "grey_garden_rooms"); CACHE = os.environ.get("AO_ROOMS_CACHE", "/tmp/ao_garden_rooms.npz"); WAVE = os.environ.get("AO_ROOMS_WAVE", "/mnt/project-files/plans/exploration_dec28/src/wavemesh.npz")
SAND, ROCK, STONE, CORAL, WAVE_TONE = [.833, .815, .741], [.47, .43, .40], [.42, .38, .36], [.72, .42, .47], [.52, .47, .43]      # greys with a hint of what they stand for
top = lambda b: np.where(b.any(2), Zs[len(Zs) - 1 - b[:, :, ::-1].argmax(2)], -99)

# ---- today's garden as numbers ---------------------------------------------------------------------------------------------------------
def columns(V,F,out):
    """fills what lies under a mesh's skin, column by column: between pairs of walls where they pair up, else from the top down"""
    T=V[F]; lo,hi=T[:,:,:2].min(1),T[:,:,:2].max(1); i0=np.ceil((lo[:,0]-X[0])/C).astype(int); i1=np.floor((hi[:,0]-X[0])/C).astype(int); j0=np.ceil((lo[:,1]-Y[0])/C).astype(int); j1=np.floor((hi[:,1]-Y[0])/C).astype(int)
    hit={}
    for k in np.nonzero((i1>=i0)&(j1>=j0)&(i1>=0)&(j1>=0)&(i0<len(X))&(j0<len(Y)))[0]:
        a,b,c=T[k]; D=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1])
        if abs(D)<1e-9: continue
        for i in range(max(i0[k],0),min(i1[k],len(X)-1)+1):
            for j in range(max(j0[k],0),min(j1[k],len(Y)-1)+1):
                x,y=X[i],Y[j]; u=((b[1]-c[1])*(x-c[0])+(c[0]-b[0])*(y-c[1]))/D; v=((c[1]-a[1])*(x-c[0])+(a[0]-c[0])*(y-c[1]))/D
                if u>=0 and v>=0 and u+v<=1: hit.setdefault((i,j),[]).append(u*a[2]+v*b[2]+(1-u-v)*c[2])
    for (i,j),z in hit.items():
        z=np.sort(z); z=z[np.r_[True,np.diff(z)>.02]]
        if len(z)%2: z=np.array([-99,z[-1]])
        for q in range(0,len(z),2): out[i,j,(Zs>=z[q])&(Zs<=z[q+1])]=True

def _less(P, F, n):                               # (points that lie on each other are one first: a mesh split along its seams falls apart into shards)
    import fast_simplification as fs
    _, i, r = np.unique(np.round(P / max(np.ptp(P, 0).max(), 1e-6) * 4000), axis=0, return_index=True, return_inverse=True); P, F = P[i], r.reshape(-1)[F]; F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]
    if len(F) > n: P, F = fs.simplify(P.astype("f4"), F.astype("i4"), 1 - n / len(F))
    return P.astype(float), F.astype(int)

def read():                                       # -> today's ground, its stones and corals as solid cells, and both as light meshes
    lv = os.path.join(G, "sandboxes", "calm_garden"); g = json.load(open(os.path.join(lv, "profile.json")))["ground"]; H = np.frombuffer(base64.b64decode(open(os.path.join(lv, g["file"])).read()), "<i2").astype(float).reshape(g["ny"], g["nx"]) / 100
    Z0 = mc(H, [YY - g["y0"], XX - g["x0"]], order=1, mode="nearest"); s, w = [json.load(open(os.path.join(lv, f))) for f in ("scene.json", "way_out.json")]; ST = "assets/world/lagoon_keyframe/style_nemo/"
    path = lambda f: os.path.join(G, f.replace("res://", "")); stone = np.zeros((len(X), len(Y), len(Zs)), bool); coral = np.zeros_like(stone); foot, sp, cp = [], [], []
    for q in s["stones"] + w["stones"]:
        V, F = load_mesh(path(q.get("file") or ST + q["piece"] + ".glb")); m = np.array(q["at"], float).reshape(3, 4); P, F = _less(V @ m[:, :3].T + m[:, 3], F, 25000); columns(P, F, stone); sp.append(_less(P, F, 2600))
    for e in s["reef"]:
        if "/kf_" not in e["file"]: continue
        f = path(e["file"]); l = f.replace(".glb", "_l2.glb"); V, F = load_mesh(l if os.path.exists(l) else f); few = _less(V, F, 160); V = V[np.random.default_rng(1).permutation(len(V))[:900]]
        for a in np.array(e["at"], float).reshape(-1, 3, 4):
            P = V @ a[:, :3].T + a[:, 3]; foot.append(a[:, 3]); I = np.round((P - [X[0], Y[0], Zs[0]]) / C).astype(int); I = I[((I >= 0) & (I < coral.shape)).all(1)]; coral[I[:, 0], I[:, 1], I[:, 2]] = True; cp.append((few[0] @ a[:, :3].T + a[:, 3], few[1]))
    pack = lambda q: dict(v=np.vstack([p for p, _ in q]), f=np.vstack([f for _, f in q]), nv=[len(p) for p, _ in q], nf=[len(f) for _, f in q]); o = dict(Z0=Z0, H=H, gx=g["x0"], gy=g["y0"], stone=stone, coral=coral, foot=np.array(foot))
    for k, q in (("s", sp), ("c", cp)):
        for a, b in pack(q).items(): o[k + a] = b
    np.savez_compressed(CACHE, **o); return o

# ---- the new ground ----------------------------------------------------------------------------------------------------------------------
def inside(P):
    P=np.array(P,float); r=np.zeros(XX.shape,bool)
    for a,b in zip(P,np.roll(P,-1,0)): r^=((a[1]>YY)!=(b[1]>YY))&(XX<(b[0]-a[0])*(YY-a[1])/((b[1]-a[1]) or 1e-9)+a[0])
    return r
def sd(m): return (edt(m)-edt(~m))*C                      # m inside > 0
def line(P,n=40): P=np.array(P,float); s=np.r_[0,np.cumsum(np.hypot(*np.diff(P[:,:2],axis=0).T))]; t=np.arange(0,s[-1]+.01,.5); L=np.c_[[np.interp(t,s,P[:,k]) for k in range(P.shape[1])]].T; g=gf(L,(3,0),mode='nearest'); return g
def near(L):                                                  # -> metres to the line, and its other numbers there
    from scipy.spatial import cKDTree; q,i=cKDTree(L[:,:2]).query(np.c_[XX.ravel(),YY.ravel()]); return q.reshape(XX.shape),L[i].reshape(XX.shape+(L.shape[1],))
POOL=[(-11.5,-35),(-6,-38),(2,-38.5),(9,-37),(13.5,-31),(12.5,-24),(13,-15),(11,-9.5),(5,-8.6),(-1.5,-9.6),(-7,-10.5),(-9,-17),(-12.5,-19.5),(-12.6,-28)]
RUN=[(4.0,18.5,-11.5,3.0),(8,21,-14.5,4.4),(14,24,-17.2,5.6),(21,27.5,-17.8,6.0),(27,29.4,-16.2,3.4),(33,29.5,-14.8,5.2),(40,28.4,-12.2,4.2),(45,28.3,-11.4,3.4)]
CRACK=[(3.0,-11.2,-17.2,2.1),(8.6,-10.4,-17.0,2.3),(8.9,-6,-16.8,2.2),(9.6,-1.5,-15.8,2.0),(13.4,1.6,-15.4,2.2),(14.5,8,-15.6,1.9),(14.2,14.5,-16.4,2.2),(13,21,-17.2,2.8)]
ROOM=dict(at=(-8.6,-4.8),r=(6.4,6.0),floor=-18.4,roof=-12.0); SHAFT=(-13.0,-3.2,2.85); DOOR=[(-3.0,-14.8,-18.7,3.7),(-5.8,-10.2,-18.5,3.3),(-8,-6,-18.4,3.2)]
WHITE=dict(at=(9.0,-47.5),r=(24.0,14.5),floor=-17.2,dune=(12.5,1.9))      # the empty room before the stone wave (Gary 28 Dec 2026: "How about white space"): a stretch of bare sand in long dunes, open water, nothing added; dune = metres from crest to crest, height
GROT=dict(at=(17.6,-33.5),r=(4.6,3.7),floor=-17.0,roof=-12.2,hole=(18.2,-34.4,1.25)); GDOOR=[(6.6,-26,-17.6,1.9),(7.6,-29.5,-17.4,2.0),(11,-31.8,-17.2,2.0),(17,-33.5,-16.8,1.9)]
def build(d):
    Z0=d['Z0']; stone,coral=d['stone'],d['coral']
    P3=np.broadcast_to(Zs,XX.shape+(len(Zs),)); n1=noise(P3.shape,9,3); n2=noise(P3.shape,4.2,4); n=n1*.62+n2*.22; w2=noise(XX.shape,11,8)
    seen=(np.maximum(top(coral),top(stone))>Z0+.35); lab,k=label(binary_dilation(seen,iterations=1)); sz=np.bincount(lab.ravel()); keep=np.isin(lab,np.nonzero(sz>10)[0][1:]); fm=np.ones(XX.shape,bool); f=d['foot']; f=f[(f[:,0]>-54)&(f[:,0]<73)&(f[:,1]>-66)&(f[:,1]<51)]; fm[np.round((f[:,0]+54)/C).astype(int),np.round((f[:,1]+66)/C).astype(int)]=False; K=np.minimum(-sd(keep),edt(fm)*C-.7)      # m to the reefs that stay
    Zf=P3; steps=lambda depth,h=3.1: depth*.13+.95*np.floor(depth/h+.25)-.35*np.sin(depth*6.28/h)      # a wall in beds: ledge, step back, ledge
    dep=np.maximum(-9.6-Zf,0)
    pool=sd(inside(POOL)); fl=-19.2+.9*np.clip((7-pool)/7,0,1)**2+.25*w2; ramp=np.clip(-12.4-(XX-1)*0,-99,0)
    # to the south the wall is gone: the floor climbs softly into the empty room's bowl of smooth sand
    x,y=WHITE['at']; far=np.hypot((XX-x)/WHITE['r'][0],(YY-y)/np.where(YY>y,18.5,WHITE['r'][1])); dish=WHITE['floor']+(-9.6-WHITE['floor'])*np.clip(far,0,1.3)**2.2; fl=np.maximum(fl,np.where(XX>-9,-19.2+.30*np.clip(-24-YY,0,14),-99))
    # its dunes as moving water lays them: a long back she glides up, a crest, a short steep face; the crests bend and die out toward the rim
    g,h=WHITE['dune']; ph=(XX*.86-YY*.51)/g+.22*np.sin((XX*.51+YY*.86)/9.5)+.18*w2; ph=ph-np.floor(ph); dune=np.where(ph<.72,.5-.5*np.cos(np.pi*ph/.72),.5+.5*np.cos(np.pi*(ph-.72)/.28)); dish=dish+h*(dune-.35)*np.clip((1.15-far)/.45,0,1)*(.8+.3*np.sin((XX*.51+YY*.86)/7))
    o=np.hypot(np.maximum(np.abs(XX-14)-5,0),YY+31)-6.5; up=-9.2-.42*np.maximum(o,0)-.012*np.maximum(o,0)**2; q=np.clip(.5+(up-dish)/5,0,1); dish=dish+(up-dish)*q+1.25*q*(1-q)      # over the hidden room's roof the sand swells up in one soft rise
    lean_=np.clip(.03+.15*noise(XX.shape,13,21),-.16,.20)[...,None]; reef=K[...,None]-.55+.45*np.clip(1-dep/1.6,0,1)**2-lean_*dep-np.where(dep>6,(dep-6)*.22,0)+.5*np.sin(dep*.75+1.2*w2[...,None])*np.clip(dep/2,0,1)      # each tower its own: some hang over, some stand broad, all with a foot
    v=np.minimum(np.minimum(pool[...,None]-steps(dep)+n*.55,reef+n*.45),Zf-fl[...,None])
    lipside=np.clip((-9-XX)/3,0,1)*(YY<-20)                      # under the edge where she comes in the wall falls back: she swims out over nothing
    v=np.maximum(v,np.minimum(np.minimum(pool[...,None]+.6+1.3*np.clip((dep-2.2)/2.5,0,1)*lipside[...,None]-9*(1-lipside[...,None])+n*.4,reef),np.minimum(Zf-fl[...,None],-14.0-Zf)))
    v=np.maximum(v,np.minimum(np.minimum(Zf-dish[...,None],K[...,None]-1.2),(1.25-far)[...,None]*8))
    q,L=near(line(RUN)); hr=np.maximum(Zf-L[...,2][...,None],0); run=np.minimum(np.minimum(L[...,3][...,None]+.10*hr+.85*np.floor(hr/2.9+.3)-q[...,None]+n*.6,K[...,None]-.5+n*.3),Zf-L[...,2][...,None]-.02*q[...,None]**2); v=np.maximum(v,run)
    q,L=near(line(CRACK)); hc=Zf-L[...,2][...,None]; crack=np.minimum(L[...,3][...,None]*(1-.09*np.clip(hc-2.5,0,5))+.28*np.sin(hc*1.3+XX[...,None]*.5)+n*.3-q[...,None],hc); crack=np.minimum(crack,np.where(Zf>-11.5,K[...,None]-.35,9)); v=np.maximum(v,crack)
    def cave(c,door):
        x,y=c['at']; zc,hh=(c['floor']+c['roof'])/2,(c['roof']-c['floor'])/2; e=2.5; r=(1-((np.abs((XX-x)/c['r'][0])**e+np.abs((YY-y)/c['r'][1])**e)[...,None]+np.abs((Zf-zc)/hh)**e)**(1/e))*min(c['r'])*.9+n*.4
        q,L=near(line(door)); h=Zf-L[...,2][...,None]; t=np.minimum(L[...,3][...,None]*(1+.10*np.sin(h+1))+n*.4-q[...,None]+.12*h,np.minimum(h,4.6+.22*(XX-x)[...,None]*0+.35*np.sin(XX*.9)[...,None]-h)); return np.maximum(r,t)
    v=np.maximum(v,cave(ROOM,DOOR)); v=np.maximum(v,cave(GROT,GDOOR))
    # the room under the wave: a leaning stone holds its roof, a shelf runs round its far side; its shaft leans the way the afternoon sun comes down (.49 m east and .45 m north a metre), so the light in it is the sun's own
    h=Zf+18.4; edge_=np.hypot((XX-ROOM['at'][0])/ROOM['r'][0],(YY-ROOM['at'][1])/ROOM['r'][1])[...,None]; dome=np.maximum(Zf+17.6-5.4*np.clip(1.12-edge_**2*.8,0,1)-.25*n-1.0*np.clip((-XX-8)/5,-.4,1)[...,None],.9*(edge_-.62)*6-1.1*h)*np.where(YY>-9.5,1,0)[...,None]-9*(YY<=-9.5)[...,None]
    post=1.0+.05*(h-2.6)**2+n*.3-np.hypot((XX+4.4)[...,None]+.20*h,((YY+3.0)*1.2)[...,None]+.12*h)
    blocks=np.max([r_-np.sqrt(((XX-x_)[...,None]/a_)**2+((YY-y_)[...,None]/b_)**2+((Zf-z_)/c_+.25*(XX-x_)[...,None]/a_)**2)+n*.22 for x_,y_,z_,r_,a_,b_,c_ in ((-7.2,-.2,-17.9,1.0,1.7,1.2,1.3),(-9.6,.3,-17.9,1.0,1.1,1.0,.9),(-13.9,-4.9,-17.9,1.0,1.2,1.6,1.4),(-13.0,-7.2,-18.2,1.0,.9,1.0,.7))],0); shelf=np.maximum(blocks,dome)
    under_=Zf<-11.2; v=np.where(under_,np.minimum(v,np.maximum(-np.maximum(post,shelf),-3.0*0+np.where((np.abs(XX-ROOM['at'][0])<7.5)&(np.abs(YY-ROOM['at'][1])<7),-99,99)[...,None])),v)
    x,y,r=SHAFT; dn=np.maximum(-9.6-Zf,-3); v=np.maximum(v,np.minimum(r+n*.42+.5*np.sin(np.arctan2(YY-y,XX-x)*2+1)[...,None]-np.hypot((XX-x)[...,None]-.49*dn,((YY-y)*1.06)[...,None]-.45*dn),Zf+16.2))
    x,y,r=GROT['hole']; v=np.maximum(v,np.minimum(r+n*.2-np.hypot(XX-x,YY-y)[...,None],Zf+12))
    # the run's north bank stands back half way up, so that its two sides are never alike
    v=np.maximum(v,np.minimum(np.minimum(3.2+1.2*np.sin(XX*.31)[...,None]+n*.6-np.hypot(np.maximum(np.abs(XX-15)-6,0),YY-31.5)[...,None],Zf+12.6+.4*w2[...,None]),K[...,None]-.6+n*.3))
    # what has fallen from the walls lies at their feet: a few big blocks, sunk, with smaller ones beside them
    rng=np.random.default_rng(12); feet=np.argwhere((v>0).any(2)&((YY>-28)|(XX<-9))&(K>.6)&(K<2.6)&(np.where((v>0),Zs,9).min(2)<-15.5)&(YY<-11)|((v>0).any(2)&(np.where((v>0),Zs,9).min(2)<-15.5)&(np.abs(near(line(RUN))[0]-4.6)<.6)&(XX>8)&(XX<24))); fall_=np.full(v.shape,-9.0)
    for a_,b_ in feet[rng.permutation(len(feet))[:26]]:
        x_,y_=X[a_],Y[b_]; z_=np.where(v[a_,b_]>0,Zs,9).min(); r_=rng.choice([.55,.7,1.3],p=[.45,.35,.2]); g_=[(slice(max(a_-6,0),a_+7)),(slice(max(b_-6,0),b_+7))]; q_=r_-np.sqrt(((XX[g_[0],g_[1]]-x_)[...,None]/rng.uniform(.8,1.4))**2+((YY[g_[0],g_[1]]-y_)[...,None]/rng.uniform(.8,1.3))**2+((Zf[g_[0],g_[1]]-z_-.1*r_)/.8)**2)+n[g_[0],g_[1]]*.12; fall_[g_[0],g_[1]]=np.maximum(fall_[g_[0],g_[1]],q_)
    v=np.minimum(v,-fall_)
    base=(Z0[...,None]-Zf)
    # a bar of reef over the run: a roof to pass under, a top to look out from
    t=np.clip((YY-14)/28,0,1); cx=27.5-3.2*np.sin(t*3.2+.2)+1.2*np.sin(YY*.5); hi=-5.4-1.7*np.sin(t*4.2)-5.5*np.clip(t-.62,0,1)/.38-3.5*np.clip(.16-t,0,1)/.16; wide=3.0+.9*np.sin(YY*.42+1)+.5*np.sin(YY*.9)
    across=np.abs(XX-cx)[...,None]-.7*np.clip((XX-cx)[...,None],0,9)*.4; bed_=.45*np.sin((Zf+.12*XX[...,None])*2.0); bar=np.minimum(wide[...,None]+(-7.5-Zf)*.22+bed_-across,(hi+.10*(XX-cx)*-1-.10*np.abs(XX-cx)**1.6)[...,None]-Zf)*.9+n*.6
    u=np.minimum(4.3+.4*np.sin(Zf*.9)-np.hypot((YY-28.6)[...,None]-.38*(Zf+14),np.maximum(Zf+13.4,0)*1.25),Zf+17.8); bar=np.minimum(np.minimum(bar,-u-n*.3),(YY-9.5)[...,None]*.8+n*.5)      # (it ends before the corals south of it)
    solid=np.maximum(np.minimum(base,-v),np.minimum(bar,Zf-Z0[...,None]+14)); 
    return solid,v,K,pool

def new_ground(d):                                # -> solid field, new top, the void, metres to the reefs that stay
    s, v, K, _ = build(d); s = gf(s, (.6, .6, .45)); Zn = top(s > 0); i = np.clip(((Zn - Zs[0]) / C).astype(int), 0, len(Zs) - 2); a = np.take_along_axis(s, i[..., None], 2)[..., 0]; b = np.take_along_axis(s, i[..., None] + 1, 2)[..., 0]
    return s, Zs[i] + C * a / np.maximum(a - b, 1e-3), v, K

# ---- the level's files -------------------------------------------------------------------------------------------------------------------
def files(parts, name, tone, shapes, cap=60000, **more):  # meshes joined into files the kit can read (under 65,536 points each)
    now, n, k = [], 0, 0
    def out():
        nonlocal now, n, k
        if now: f = "%s_%d.b64" % (name, k); write_rock(now, os.path.join(OUT, f), (0, 0)); shapes.append(["rock", {"file": f, "tone": tone, **more}, [0, 0, 0], 0]); now, n, k = [], 0, k + 1
    for v, t in parts:
        if n + len(v) > cap: out()
        now.append((v, normals(v, t), t)); n += len(v)
    out()

def pick(v, t, m):                                # only these triangles, and only their points
    t = t[m]; u, r = np.unique(t, return_inverse=True); return v[u], r.reshape(t.shape)

def tiles(v, t, nx=3, ny=3):
    c = v[t].mean(1); i = np.clip(((c[:, 0] - X[0]) / (X[-1] - X[0]) * nx).astype(int), 0, nx - 1) * ny + np.clip(((c[:, 1] - Y[0]) / (Y[-1] - Y[0]) * ny).astype(int), 0, ny - 1); return [pick(v, t, i == k) for k in range(nx * ny) if (i == k).any()]

def unpack(d, k):
    v, f, i, j = d[k + "v"], d[k + "f"], 0, 0
    for a, b in zip(d[k + "nv"], d[k + "nf"]): yield v[i:i + a], f[j:j + b]; i += a; j += b

def main():
    from skimage.measure import marching_cubes
    d = dict(np.load(CACHE)) if os.path.exists(CACHE) and "--fresh" not in sys.argv else read(); os.makedirs(OUT, exist_ok=True); s, Zn, v, K = new_ground(d); Z0 = d["Z0"]; f = d["foot"]; f = f[(f[:, 0] > -54) & (f[:, 0] < 73) & (f[:, 1] > -66) & (f[:, 1] < 51)]
    ij = lambda P: (np.round((P[:, 0] - X[0]) / C).astype(int), np.round((P[:, 1] - Y[0]) / C).astype(int)); moved = np.abs((Zn - Z0)[ij(f)]) > .5; print("corals whose ground moved:", moved.sum(), "of", len(f), f[moved].round(1).tolist()); print("sunk", int((Zn < Z0 - 1).sum() * C * C), "m2, lowest", Zn.min().round(1))
    for k in os.listdir(OUT):
        if k.endswith(".b64"): os.remove(os.path.join(OUT, k))
    depth_in = np.minimum(Z0[..., None], 0) - Zs; changed = (np.abs(Zn - Z0) > .06) | ((v > -.3) & (depth_in > 0)).any(2); own = binary_dilation(changed, iterations=9); gone = binary_dilation(changed, iterations=3)      # the rooms are drawn as their own mesh; the ground grid dives under them
    V, T, _, _ = marching_cubes(s, 0.0, spacing=(C,) * 3); V = V + [X[0], Y[0], Zs[0]]; T = T[:, ::-1]; n = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); c = V[T].mean(1); g_ = lambda q: mc(s, ((q - [X[0], Y[0], Zs[0]]) / C).T, order=1, mode="nearest"); n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
    if g_(c + .3 * n).mean() > g_(c - .3 * n).mean(): T = T[:, ::-1]; n = -n
    here = own[ij(c)] & (c[:, 2] > -24); new = []; files(tiles(*pick(V, T, here)), "rooms", ROCK, new, sandy=True)
    both = []; files(unpack(d, "s"), "stones", STONE, both); cut = []; both_new = []
    for a, t in unpack(d, "s"):                   # a stone's buried root is not left hanging in a room that was sunk beside it
        c = a[t].mean(1); m = (c[:, 0] > X[0]) & (c[:, 0] < X[-1]) & (c[:, 1] > Y[0]) & (c[:, 1] < Y[-1]); z = mc(Z0, [(c[:, 0] - X[0]) / C, (c[:, 1] - Y[0]) / C], order=1, mode="nearest"); inside_ = mc(v, ((c - [X[0], Y[0], Zs[0]]) / C).T, order=1, mode="nearest") > -.4; k_ = ~(m & inside_ & (c[:, 2] < z - .8))
        if k_.any(): cut.append(pick(a, t, k_))
    files(cut, "stones_cut", STONE, both_new); cs = []; files(unpack(d, "c"), "corals", CORAL, cs); both += cs; both_new += cs; w = np.load(WAVE); wave = []; files([(w["V"].astype(float), w["F"].astype(int))], "wave", WAVE_TONE, wave)
    H, x0, y0 = d["H"], int(d["gx"]), int(d["gy"]); under = np.where(v > 0, Zs, 99).min(2); under = np.where(under > 90, Z0, under); under = np.where(gone, np.minimum(under, Zn), Z0); under = np.where(gone, minimum_filter(under, 7) - .8, Z0); low = H.copy(); gi, gj = np.nonzero(gone); on = (X[gi] % 1 == 0) & (Y[gj] % 1 == 0); gi, gj = gi[on], gj[on]
    low[(Y[gj] - y0).astype(int), (X[gi] - x0).astype(int)] = under[gi, gj]      # (no holes: what the water's look knows of the sea floor comes from this grid, and a hole reads as bottomless blue)
    put = lambda h, f_: open(os.path.join(OUT, f_), "w").write(base64.b64encode(np.round(h * 100).astype("<i2").tobytes()).decode()); put(H, "ground_today.b64"); put(low, "ground.b64")
    base = {"schema": "sandbox-profile/1", "level": "kit-level/1", "hour": 15.1, "light": "calm_garden", "water": {"depth": 9.0, "lee": .35}, "sun": {"turn": 244}, "swimmer": "girl", "spawn": {"at": [-32.3, -52.1, -9.4], "yaw": 40}}; gr = lambda f_: {"file": f_, "nx": H.shape[1], "ny": H.shape[0], "x0": x0, "y0": y0, "cell": 1.0, "tone": SAND}
    streams = [{"at": [[2, 14, -12.5], [8, 21, -12.5], [14, 24, -14], [21, 27.5, -14.4], [27, 29.4, -13.4], [33, 29.5, -11.8], [45, 28.3, -9]], "r": 4.5, "speed": 1.1}, {"at": [[-4.4, -12.5, -16.0], [-7.8, -6, -15.8], [-9.8, -2.4, -14.9], [-11.6, -2.6, -12.2], [-13, -3.2, -9.6], [-12.4, -3.8, -6.8]], "r": 3.6, "speed": .8}, {"at": [[9.2, -13, -16], [8.7, -7, -14.8], [9.6, -1.5, -13.8], [13.4, 1.6, -13.4], [14.5, 8, -13.6], [14.2, 14.5, -14], [13, 21, -14.6]], "r": 2.2, "speed": .5}]
    note = "Built by tools/blockout/garden_rooms_level.py; edit that, not this."
    json.dump({**base, "id": "grey_garden_rooms", "note": "The calm garden's sand sunk between its corals, in plain grey. " + note, "water": {**base["water"], "streams": streams}, "roofed": True, "cave": {"dark": .34, "clear": .5, "pools": [{"at": [-8.8, -0.6, -16.4], "r": 2.2, "k": .9, "reach": 26, "fill": .2, "fill_m": 14}]}, "ground": gr("ground.b64"), "shapes": new + both_new + wave}, open(os.path.join(OUT, "profile.json"), "w"), separators=(",", ":"))
    json.dump({**base, "id": "grey_garden_today", "note": "Today's calm garden in the same grey, to compare. " + note, "roofed": True, "cave": {"dark": .16, "clear": .35, "pools": []}, "ground": gr("ground_today.b64"), "shapes": both}, open(os.path.join(OUT, "today.json"), "w"), separators=(",", ":"))
    np.savez_compressed(CACHE.replace(".npz", "_new.npz"), Z=Zn, s=s.astype("f4"), v=v.astype("f4"), K=K.astype("f4")); print({q: os.path.getsize(os.path.join(OUT, q)) // 1000 for q in sorted(os.listdir(OUT))})

if __name__ == "__main__": main()
