"""Atlas's painted skin (26 Dec 2026, companions thread): what the fine body knows and the light game body can't carry in its points, laid into two pictures.
  *_n.png  rgb = the fine skin's direction in the moving part's own axes, a = how open the place is to light
  *_m.png  r = paint rubbed through on edges, g = silt in seams, b = ochre marks, a = 1 - dark marks
Everything comes from the body itself: bent edges are rubbed, narrow gaps hold silt. Marks are laid flat on it like stencils. Used by atlas_game.py."""
import bpy, os, numpy as np
from scipy.spatial import cKDTree
from scipy.ndimage import distance_transform_edt, map_coordinates, gaussian_filter
from mathutils import Vector; from mathutils.bvhtree import BVHTree
from PIL import Image, ImageDraw, ImageFont
soft = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a), 0, 1))
def noise(P, seed=0):
    i = np.floor(P).astype(np.int64); f = P-i; f = f*f*(3-2*f); out = 0.
    for k in range(8):
        c = np.array([k & 1, k >> 1 & 1, k >> 2]); q = i+c; h = (q[:,0]*374761393+q[:,1]*668265263+q[:,2]*2147483647+seed*974711) & 0xffffffff; h = ((h ^ (h >> 13))*1274126177) & 0xffffffff; h = ((h ^ (h >> 16)) & 0xffff)/65535.
        out = out+h*np.prod(np.where(c, f, 1-f), axis=1)
    return out
fbm = lambda P, s=0: (noise(P, s)+.5*noise(P*2.03, s+1)+.25*noise(P*4.1, s+2))/1.75
def fine(o):
    """points of a fine part in the world, their direction, and how sharply the skin bends there (1/m, + = outward edge)"""
    n = len(o.data.vertices); X = np.empty(n*3); N = np.empty(n*3); o.data.vertices.foreach_get("co", X); o.data.vertices.foreach_get("normal", N); M = np.array(o.matrix_world); X = X.reshape(-1,3)@M[:3,:3].T+M[:3,3]; N = N.reshape(-1,3)@np.linalg.inv(M[:3,:3]); N /= np.linalg.norm(N, axis=1)[:,None]+1e-12
    E = np.empty(len(o.data.edges)*2, int); o.data.edges.foreach_get("vertices", E); E = E.reshape(-1,2); d = X[E[:,1]]-X[E[:,0]]; L = (d*d).sum(1)+1e-12; k = np.zeros(n); c = np.zeros(n)
    for a, b, s in ((0,1,1),(1,0,-1)): np.add.at(k, E[:,a], -2*s*(d*N[E[:,a]]).sum(1)/L); np.add.at(c, E[:,a], 1)
    k /= np.maximum(c, 1)
    for _ in range(2): q = np.zeros(n); np.add.at(q, E[:,0], k[E[:,1]]); np.add.at(q, E[:,1], k[E[:,0]]); k = .4*k+.6*q/np.maximum(c, 1)
    return X, N, k
def spread(P, N, A, reach):
    """values on the skin laid evenly along it (not round a corner): what is measured at the light body's few points shows their triangles as teeth on every edge"""
    q = np.unique(np.floor(P/(reach*.45)).astype(np.int64), axis=0, return_inverse=True)[1].reshape(-1); side = (N > .5)@np.array([1,2,4])+(N < -.5)@np.array([8,16,32]); q = np.unique(q*64+side, return_inverse=True)[1].reshape(-1); n = np.bincount(q); mean = lambda v: np.bincount(q, v)/n
    Pc = np.stack([mean(P[:,i]) for i in range(3)], 1); Nc = np.stack([mean(N[:,i]) for i in range(3)], 1); Nc /= np.linalg.norm(Nc, axis=1)[:,None]+1e-9; Ac = np.stack([mean(a) for a in A.T], 1); d, j = cKDTree(Pc).query(P, k=min(14, len(Pc)), workers=-1)
    if d.ndim == 1: return A
    w = np.exp(-(d/(reach*.6))**2)*np.clip(np.einsum("ijk,ik->ij", Nc[j], N)-.2, 0, 1)*n[j]+1e-12; return np.einsum("ij,ijk->ik", w, Ac[j])/w.sum(1)[:,None]
def unwrap(V, F, ids, size):
    """one flat sheet for all parts; points that only differ in direction are one point here"""
    _, first, inv = np.unique(np.c_[np.round(V*1e6), ids], axis=0, return_index=True, return_inverse=True); inv = inv.reshape(-1); G_ = inv[F]; u, G_ = np.unique(G_, return_inverse=True); me = bpy.data.meshes.new("sheet"); me.from_pydata(V[first][u].tolist(), [], G_.reshape(-1,3).tolist()); o = bpy.data.objects.new("sheet", me); bpy.context.collection.objects.link(o)
    for q in bpy.context.selected_objects: q.select_set(False)
    bpy.context.view_layer.objects.active = o; o.select_set(True); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(angle_limit=np.radians(78), island_margin=0., area_weight=.3); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(rotate=True, margin=5./size, margin_method="FRACTION", shape_method="CONCAVE"); bpy.ops.object.mode_set(mode="OBJECT")
    uv = np.empty(len(me.loops)*2); me.uv_layers.active.data.foreach_get("uv", uv); uv = uv.reshape(-1,3,2); bpy.data.objects.remove(o); return uv
def raster(uv, size):
    """for every dot of the sheet: which triangle, and where in it"""
    T = np.full((size, size), -1, np.int32); W = np.zeros((size, size, 3), "f4"); Q = uv*size-.5
    for t, q in enumerate(Q):
        if q[0,0] < -1: continue
        lo = np.maximum(np.ceil(q.min(0)-.6).astype(int), 0); hi = np.minimum(np.floor(q.max(0)+.6).astype(int), size-1)
        if (hi < lo).any(): continue
        a, b, c = q; D = (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
        if abs(D) < 1e-9: continue
        y, x = np.mgrid[lo[1]:hi[1]+1, lo[0]:hi[0]+1]; v = ((x-a[0])*(c[1]-a[1])-(y-a[1])*(c[0]-a[0]))/D; w = ((b[0]-a[0])*(y-a[1])-(b[1]-a[1])*(x-a[0]))/D; u = 1-v-w; m = np.minimum(np.minimum(u, v), w); e = .5*np.sqrt(((q-np.roll(q,1,0))**2).sum(1)).max()/abs(D); k = m > -e; k &= (T[y,x] < 0) | (m >= 0)
        T[y[k],x[k]] = t; W[y[k],x[k]] = np.stack([u[k],v[k],w[k]], 1)
    return T, W
def stencil(text, h, px=160):
    f = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", px); L = f.getlength(text); im = Image.new("L", (int(L)+20, int(px*1.3)), 0); ImageDraw.Draw(im).text((10, 0), text, font=f, fill=255); a = np.asarray(im, "f4")/255; r = np.nonzero(a.max(1))[0]; cap = len(r); k = cap/h; pad = int(k*.004); a = np.pad(a[r[0]:r[-1]+1], pad)
    a = np.clip(.5+(distance_transform_edt(a > .5)-distance_transform_edt(a <= .5))/k/.0036, 0, 1)      # how far from the letter's edge, 1.8 mm each way: the shader draws the edge sharp from it
    def at(u, v): return map_coordinates(a, [(a.shape[0]-1)/2-v*k, (a.shape[1]-1)/2+u*k], order=1, mode="constant")      # u to the right, v up, metres from the middle
    return at
def marks(P, N, name):
    """stencils: his name on both flanks, one word at the drawer"""
    och = np.zeros(len(P)); dark = np.zeros(len(P)); x, y, z = P.T
    if name == "shell":
        s = np.sign(x); side = (np.abs(N[:,0]) > .35)
        k = side & (np.abs(y) < .09) & (np.abs(z) < .09)
        u, v = y[k]*s[k], z[k]
        dark[k] = stencil("ATLAS", .0125)(u-.018*s[k], v-.0300)
    if name == "belly": k = z < -.10; dark[k] = stencil("PULL", .0066)(-x[k], y[k]+.1035)
    return och, dark
def bake(J, objs, G, FRAME, path, size=2048):
    """J: node -> [V, N, F, C, U, part number]; objs: the fine parts by number; FRAME: node -> matrix from the world to the part's own axes. Returns node -> new lists with sheet places."""
    names = list(J); k = np.cumsum([0]+[len(J[n][0]) for n in names]); V, N, C, ids = (np.concatenate([J[n][i] for n in names]) for i in (0, 1, 3, 5)); F = np.vstack([J[n][2]+a for n, a in zip(names, k)]); node = np.repeat(np.arange(len(names)), [len(J[n][2]) for n in names])
    big_ = np.isin(ids[F[:,0]], [i for i, (o, b) in objs.items() if b]); uv = np.full((len(F), 3, 2), -1.); uv[big_] = unwrap(V, F[big_], ids, size); T, W = raster(uv, size); yy, xx = np.nonzero(T >= 0); t = T[yy,xx]; w = W[yy,xx].astype(float); f = F[t]; mix = lambda A: np.einsum("ij,ij...->i...", w, A[f]); P, Nl, op = mix(V), mix(N), mix(C[:,3]); Nl /= np.linalg.norm(Nl, axis=1)[:,None]+1e-9; pid = ids[f[:,0]]
    light0 = op; Nf = Nl.copy(); bend = np.zeros(len(P)); near = np.full(len(P), .02); och = np.zeros(len(P)); dark = np.zeros(len(P)); K = {i: fine(o) for i, (o, big) in objs.items()}; tree = {i: cKDTree(q[0]) for i, q in K.items() if len(q[0])}; box = {i: (q[0].min(0), q[0].max(0)) for i, q in K.items() if len(q[0])}
    for i in np.unique(pid):
        s = np.nonzero(pid == i)[0]; o, big = objs[i]; p = P[s]
        if big:
            X, Nn, kk = K[i]; d, j = tree[i].query(p, k=12, workers=-1); a = np.exp(-(d/.0020)**2)*np.maximum((Nn[j]*Nl[s][:,None]).sum(2)-.15, 0)+1e-12; q = (Nn[j]*a[...,None]).sum(1); good = a.sum(1) > 1e-6; L = np.linalg.norm(q, axis=1)[:,None]; Nf[s] = np.where(good[:,None], q/np.maximum(L, 1e-12), Nl[s]); on = np.where(good[:,None], (X[j]*a[...,None]).sum(1)/a.sum(1)[:,None], p); p = p+((on-p)*Nf[s]).sum(1)[:,None]*Nf[s]; bend[s] = (kk[j]*a).sum(1)/a.sum(1)*good
        for j, (lo, hi) in box.items():      # how near the next part is (an eyelid slides past the shell: neither gathers silt from the other)
            lids = [objs[q][0].name.startswith("lid") for q in (i, j)]
            if j == i or lids[0] != lids[1] or (lo > p.max(0)+.006).any() or (hi < p.min(0)-.006).any(): continue
            dd, jj = tree[j].query(p, distance_upper_bound=.012 if objs[j][1] else .030, workers=-1); c = np.nonzero(np.isfinite(dd))[0]
            if not len(c): continue
            if objs[j][1]: to = K[j][0][jj[c]]
            else: B_ = BVHTree.FromPolygons(K[j][0].tolist(), [q.vertices for q in objs[j][0].data.polygons]); c = c[light0[s[c]] > .02]; to = np.array([B_.find_nearest(Vector(v))[0] for v in p[c]]).reshape(-1,3)
            v = to-p[c]; L = np.linalg.norm(v, axis=1); beside = (v*Nf[s[c]]).sum(1) > -.55*L; near[s[c]] = np.where(beside, np.minimum(near[s[c]], L), near[s[c]])      # what lies under a plate is no gap
        if big: q = spread(p, Nf[s], np.c_[near[s], bend[s]], .0025); near[s], bend[s] = q.T; op[s] = spread(p, Nf[s], op[s][:,None], .006)[:,0]
        och[s], dark[s] = marks(p, Nl[s], o.name.split(".")[0])
    n1, n2 = fbm(P*120), fbm(P*14, 7); edge = soft(45, 130, bend)
    wear = soft(.52, .74, edge*.62+(n1-.5)*.75+(n2-.5)*.9)*soft(.05, .35, edge)*.6      # rubbed through on edges, here and there, never all along
    silt = np.clip(soft(.0055, .0010, near)*.9+soft(30, 160, -bend)*.6, 0, 1)*(.45+.75*n2)*(1-wear)
    light = op*(1-.45*soft(.0050, .0012, near)); R = np.stack([FRAME[n] for n in names])[node[t]]; Nn = np.einsum("ij,ijk->ik", Nf, R)
    A = np.zeros((size, size, 8)); A[yy,xx] = np.c_[Nn*.5+.5, light, wear, np.clip(silt, 0, 1), och, 1-dark]; idx = distance_transform_edt(T < 0, return_distances=False, return_indices=True); A = A[idx[0], idx[1]]; A = (np.clip(A, 0, 1)*255+.5).astype("u1"); A[...,[3,7]] = np.maximum(A[...,[3,7]], 21)      # below 20 the game's import takes a dot for see-through and paints over it
    for a, e in ((A[...,:4], "n"), (A[...,4:], "m")): Image.fromarray(a, "RGBA").save(f"{path}_{e}.png")      # row 0 = v 0, as glTF counts
    ar = np.linalg.norm(np.cross(V[F[:,1]]-V[F[:,0]], V[F[:,2]]-V[F[:,0]]), axis=1)/2; who = {}
    for i in np.unique(ids): q = objs[i][0].name.split(".")[0]; who[q] = who.get(q, 0)+ar[ids[F[:,0]] == i].sum()
    if os.environ.get("AREAS"): print({q: round(v, 3) for q, v in sorted(who.items(), key=lambda x: -x[1])[:14]})
    out = {}; c = 0
    for a, n in enumerate(names):
        fn = F[node == a]-k[a]; q = uv[node == a].reshape(-1, 2); key = np.c_[fn.reshape(-1), np.round(q*size*8)]; _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); v = fn.reshape(-1)[first]; out[n] = [x[v] for x in J[n][:2]]+[inv.reshape(-1).reshape(-1,3)]+[x[v] for x in J[n][3:5]]+[q[first]]
    print("skin %s: %d dots used of %d (%.0f %%), %.2f mm a dot, rubbed %.1f %%, silt %.1f %%" % (path.split("/")[-1], len(P), size*size, 100*len(P)/size**2, 1000*np.sqrt(np.linalg.norm(np.cross(V[F[:,1]]-V[F[:,0]], V[F[:,2]]-V[F[:,0]]), axis=1).sum()/2/len(P)), 100*wear.mean(), 100*silt.mean())); return out
