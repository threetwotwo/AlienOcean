"""The key picture's tawny nurse shark as a living body (25 Dec 2026, stories thread): plans/look/dream_dec22/src/nurse.py grows the picture's sleeper along a spine; here the same skin is taken BEFORE it is
bent, straight, so that the game's bones can bend it (blockout/blockout_shark.gd), and three things it does are added as shapes: eyes open, one breath, a yawn. Paint as tools/blockout/first_cave_light.py shark()
gives it (grey tan; blind judges liked it). Usage: nurse_shark.py <dream_dec22/src> <out.raw>, then godot --script tools/blockout/nurse_shark_bake.gd. Needs numpy, scipy, scikit-image, bpy.
File: nv, ni, then nv x (place, normal, paint rgba), ni indices, the number of shapes, for each nv x (place, normal). 1 m long, nose at z 0, tail at z 1, up is y, belly at 0."""
import os, struct, sys, types
import numpy as np
from scipy.spatial import cKDTree

def value_noise(P, seed):      # smooth noise, four sizes, as the picture's scene kit has it: only the paint's soft patches hang on it
    def one(p, s):
        i = np.floor(p).astype(np.int64); f = p - i; f = f * f * (3 - 2 * f); o = 0.0
        for c in range(8):
            d = np.array([c & 1, c >> 1 & 1, c >> 2]); q = i + d; h = (q[:, 0] * 374761393 + q[:, 1] * 668265263 + q[:, 2] * 2147483647 + s * 1274126177) & 0xffffffff; h = ((h ^ h >> 13) * 1274126177) & 0xffffffff
            o = o + ((h ^ h >> 16) / 2**31 - 1) * np.where(d, f, 1 - f).prod(1)
        return o
    return np.stack([sum(.6 * .5**k * one(P * f * 2.1**k + [j * 7, 0, 0], seed + j * 31 + k) for k in range(4)) for j, f in enumerate((.35, .55, .8, 3.5))], 1)

# The picture's sleeper, grown for a closer look (25 Dec, two blind judges: "ragged tail"): its fins ran out thinner than the grid they were grown on and came out as crumbs, and its body's core
# ran on under the tail fin to a prong of its own. A finer grid, fins that end at a centimetre on a three metre shark, a core that ends inside the tail, and the long low tail with its one notch
GROWN = [("H=.0030", "H=.0020"), ("return np.where(v<=0,", "return np.minimum(np.sqrt(np.minimum(v-.0018,0)**2+n*n)-.0018, np.where(v<=0,"), ("+.0004,np.abs(n)-th)", "+.0004,np.abs(n)-th))"), ("np.maximum(-X-.0,X-1.0)", "np.maximum(-X-.0,X-.90)"),
    ("(.93,.056),(.965,.055),(.985,.046),(.999,.030),(1.000,.020),(.985,.012),(.968,.010),(.955,-.006),(.93,-.012),(.90,-.018)", "(.93,.058),(.962,.058),(.984,.050),(.997,.036),(.996,.024),(.984,.017),(.970,.018),(.960,.022),(.950,.012),(.928,-.003),(.90,-.015)")]
def grown(src):
    kit = types.ModuleType("uw"); kit.lin = lambda h: (lambda c: np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055)**2.4))(np.array([int(h.lstrip("#")[i:i + 2], 16) / 255 for i in (0, 2, 4)])); kit._noise = value_noise; kit.mesh_data = kit.principled = None
    sys.modules["uw"] = kit; sys.path.insert(0, src); text = open(os.path.join(src, "nurse.py")).read()
    for a, b in GROWN: assert text.count(a) == 1, a; text = text.replace(a, b)
    nurse = types.ModuleType("nurse"); exec(compile(text, "nurse.py", "exec"), nurse.__dict__); return nurse, nurse.build()

def thinner(v, t, w, keep):      # fewer triangles, most of them left where w is high (the head)
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True); m = bpy.data.meshes.new("m"); m.from_pydata(v.tolist(), [], t.tolist()); m.update(); o = bpy.data.objects.new("m", m); bpy.context.scene.collection.objects.link(o)
    g = o.vertex_groups.new(name="w"); [g.add(np.where(np.abs(w - q) < .05)[0].tolist(), float(q), "REPLACE") for q in np.arange(0, 1.01, .1)]
    d = o.modifiers.new("d", "DECIMATE"); d.ratio = keep; d.use_collapse_triangulate = True; d.vertex_group = "w"; d.invert_vertex_group = True; d.vertex_group_factor = .12; e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); e.calc_loop_triangles()
    V = np.empty(len(e.vertices) * 3, "f4"); e.vertices.foreach_get("co", V); T = np.empty(len(e.loop_triangles) * 3, "i4"); e.loop_triangles.foreach_get("vertices", T); return V.reshape(-1, 3).astype(float), T.reshape(-1, 3)

def normals(v, t):
    f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); n = np.zeros_like(v); [np.add.at(n, t[:, k], f) for k in range(3)]; return n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-12)
def feeler(N_, sd):      # a soft thread from the nostril, forward and down, that ends in a point just over the sand
    q = np.linspace(0, 1, 10); r = .0024 * (1 - q**1.5); L = np.stack([.006 - .010 * q, sd * (.017 + .008 * q), N_._z(.02) - .002 - .0135 * q], 1); h = np.linspace(0, 2 * np.pi, 8, endpoint=False)
    v = (L[:, None] + np.stack([np.cos(h), np.sin(h), 0 * h], 1)[None] * r[:, None, None]).reshape(-1, 3); g = np.array([(i * 8 + j, (i + 1) * 8 + j, (i + 1) * 8 + (j + 1) % 8, i * 8 + (j + 1) % 8) for i in range(9) for j in range(8)]); return v, np.concatenate([g[:, [0, 1, 2]], g[:, [0, 2, 3]]]), np.tile(sys.modules["uw"].lin("#c9a07a"), (len(v), 1))
SUNK = .0016      # its eyes lie a little deeper than in the picture: open, they stood out like buttons from the front
def eye(N_, sd):      # a small golden eye with an upright dark slit, seen from the side; finer than the picture's, which was nearly shut
    a = np.linspace(0, np.pi * .62, 12); b = np.linspace(0, 2 * np.pi, 24, endpoint=False); S = np.stack([np.outer(np.sin(a), np.cos(b)), np.outer(np.cos(a), np.ones(24)), np.outer(np.sin(a), np.sin(b))], -1).reshape(-1, 3)
    f = np.array([(i * 24 + j, i * 24 + (j + 1) % 24, (i + 1) * 24 + (j + 1) % 24, (i + 1) * 24 + j) for i in range(11) for j in range(24)]); f = np.concatenate([f[:, [0, 1, 2]], f[:, [0, 2, 3]]]); r = np.hypot(S[:, 0], S[:, 2]); slit = np.hypot(S[:, 0] / .40, S[:, 2] / .60)
    lin = sys.modules["uw"].lin; k = np.where((slit < 1)[:, None], lin("#0d0a0a"), np.where((r < .74)[:, None], lin("#a8834a"), lin("#3a2a1c"))); v = S * [.0085, .0060, .0062]; v[:, 1] *= sd; f = f if sd < 0 else f[:, ::-1]
    n = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); f = f if (n * v[f].mean(1)).sum() > 0 else f[:, ::-1]; return v + [.079, sd * (.0625 - SUNK), N_._z(.079) + .0205], f, k
ss = lambda x, a, b: (lambda q: q * q * (3 - 2 * q))(np.clip((x - a) / (b - a), 0, 1))

def main(src, out):
    N_, parts = grown(src); V, T, C, _ = parts[0]; T = np.asarray(T)
    x = V[:, 0]; w = np.where(x < .24, .62 - .30 * ss(x, .10, .24), .32 + .40 * ss(np.abs(V[:, 1]), .075, .12) + .40 * ss(V[:, 2] - N_._z(np.clip(x, 0, 1)) - N_._u(np.clip(x, 0, 1)), .004, .02)); w[(x < .06) & (V[:, 2] < N_._z(np.clip(x, 0, 1)) + .008)] = 1
    v, t = thinner(V, T, w, float(os.environ.get("KEEP", .13))); near = cKDTree(V).query(v, k=4)[1]; hi = normals(V, T)[near].mean(1); c = C[near].mean(1); n = normals(v, t)
    if (n * hi).sum() < 0: t = t[:, ::-1]; n = -n
    n = n * .4 + hi * .6; n /= np.linalg.norm(n, axis=1, keepdims=True)
    # ---- the mouth line: dark inside, so that a yawn shows a mouth and not stretched skin
    lip = v[:, 2] - N_._z(np.clip(v[:, 0], 0, 1)) + .0035 + .10 * (v[:, 0] - .02); inside = np.exp(-(lip / .0022)**2) * (1 - ss(v[:, 0], .034, .054)); 
    P = [(v, n, c, t, "body")]
    for i, (a, f, k, kind) in enumerate(parts[1:]):
        a = np.array(a, float); f = np.asarray(f)
        if i % 3 == 0: a, f, k = eye(N_, np.sign(a[:, 1].mean()))
        if i % 3 == 1: m = a.mean(0) * [0, 1, 0]; a = a - np.sign(m) * SUNK
        if i % 3 == 2: a, f, k = feeler(N_, np.sign(a[:, 1].mean()))
        P.append((a, normals(a, f), np.asarray(k, float)[:, :3], f, kind))
    names = ["body"] + ["eye", "lid", "barbel"] * 2      # (the order in which nurse.build() lays them down, one side after the other)
    skin_mean = np.concatenate([q[2] for q in P]).mean(1, keepdims=True).mean()
    shapes = []; V_, N__, K_, T_, k0 = [], [], [], [], 0; S_ = {"lid": [], "breath": [], "yawn": []}
    for (a, nn, k, f, _), name in zip(P, names):
        lid = a.copy(); br = a.copy(); ya = a.copy(); X = a[:, 0]; Z = a[:, 2] - N_._z(np.clip(X, 0, 1))
        if name == "lid":      # the upper lid turns up and back under the brow
            sd = np.sign(a[:, 1].mean()); m = np.array([.079, sd * .0625, N_._z(.079) + .0205]); m[1] -= sd * SUNK; q = np.radians(50) * sd; d = a - m; lid = m + np.c_[d[:, 0], d[:, 1] * np.cos(q) - d[:, 2] * np.sin(q), d[:, 1] * np.sin(q) + d[:, 2] * np.cos(q)] * [1, .97, 1]
        if name == "body":
            side = np.sign(a[:, 1]); gill = np.exp(-((X - .180) / .030)**2) * ss(np.abs(a[:, 1]), .03, .06) * (1 - ss(np.abs(a[:, 1]), .082, .098)) * np.exp(-((Z - .006) / .026)**2); br[:, 1] += side * .0085 * gill      # the cheeks swell, the slits lift behind it
            br[:, 1] += side * .0045 * gill * np.cos((X - .158) / .0115 * 2 * np.pi)
            gular = np.exp(-((X - .10) / .045)**2) * (1 - ss(Z, -.02, .0)); br[:, 2] -= .004 * gular
            br[:, 1] += side * .0030 * np.exp(-((X - .36) / .12)**2) * (np.abs(a[:, 1]) < .085)
        if name in ("body", "barbel"):
            jaw = (1 - ss(X, .030, .068)) * (1 - ss(lip if name == "body" else np.full(len(a), 1.0), -.0012, .0012)); q = np.radians(19) * jaw; dx = X - .066; dz = Z + .004; ya[:, 0] = .066 + dx * np.cos(q) - dz * np.sin(q); ya[:, 2] = a[:, 2] + dx * np.sin(q) + dz * (np.cos(q) - 1)
            up = (1 - ss(X, .0, .06)) * (1 - jaw) ; ya[:, 2] += .004 * up
        for key, m in (("lid", lid), ("breath", br), ("yawn", ya)): S_[key].append((m, normals(m, f) - normals(a, f) + nn))
        V_.append(a); N__.append(nn); K_.append(k); T_.append(f + k0); k0 += len(a)
    cat = np.concatenate; V, N, K, T = cat(V_), cat(N__), cat(K_), cat(T_); K = np.clip((K * .45 + K.mean(1, keepdims=True) * .55) * [.66, .62, .62], 0, 1)
    # the coat (blind judges, 25 Dec: "one plain peach"): a brown grey back over a pale belly, as every tawny nurse shark, and soft clouds in the brown; no spots, which the grown animal has not
    x, y, z = V.T; high = ss(.55 * N[:, 2] + .45 * np.clip((z - N_._z(np.clip(x, 0, 1))) / .05, -1.5, 1.5), -.55, .75)
    wave = lambda f, a, b, c: np.sin(f * x + a + 1.7 * np.sin(f * .6 * y + b)) * np.sin(f * .8 * z + c + 1.3 * np.sin(f * .5 * x + a)); cloud = .5 * wave(21, .3, 1.1, 2.0) + .3 * wave(44, 1.9, .2, .7) + .2 * wave(90, .6, 2.4, 1.2)
    K = np.clip(K * (1.2 - .6 * high + .26 * cloud * (.35 + .65 * high))[:, None] * (np.array([1.0, 1.02, 1.06]) * (1 - high)[:, None] + np.array([1.0, .97, .93]) * high[:, None]), 0, 1)
    own = cat([np.full(len(q[0]), n in ("eye",)) for q, n in zip(P, names)]); K[own] = cat([q[2] for q in P])[own]; K[:len(inside)] += (np.array([.030, .008, .008]) - K[:len(inside)]) * .94 * np.clip(inside * 1.3, 0, 1)[:, None]      # eyes keep their own colour; the mouth is dark inside
    g = lambda q: np.c_[q[:, 1], q[:, 2], q[:, 0]].astype("<f4"); u = lambda q: q / (np.linalg.norm(q, axis=1, keepdims=True) + 1e-9)      # (a turn, not a mirror: the faces keep their side; Godot's front is clockwise)
    with open(out, "wb") as h:
        h.write(struct.pack("<ii", len(V), T.size) + g(V).tobytes() + g(N).tobytes() + np.c_[K, high].astype("<f4").tobytes() + T[:, ::-1].astype("<i4").tobytes() + struct.pack("<i", 3))
        for key in ("lid", "breath", "yawn"): a = cat([q[0] for q in S_[key]]); b = u(cat([q[1] for q in S_[key]])); h.write(g(a).tobytes() + g(b).tobytes()); print(key, "moves at most %.4f" % np.linalg.norm(a - V, axis=1).max())
    print(len(T), "triangles, head", int((V[T][:, :, 0].mean(1) < .24).sum()), "paint", K.mean(0).round(3)); u_ = np.linspace(0, 1, 27); print("middle line", [round(float(q), 4) for q in N_._z(u_)])

if __name__ == "__main__": main(*sys.argv[1:3])
