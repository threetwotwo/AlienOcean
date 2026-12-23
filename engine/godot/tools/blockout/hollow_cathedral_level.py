"""Grey level of Gary's own sculpt "Cathedral 1" with a hall inside (22 Dec 22:30Z, card "Yes, hollow it out": "The outside stays exactly as you sculpted
it. Inside comes a hall with light from the roof, entered through your own opening."). Usage: hollow_cathedral_level.py world.npz sculpt.npz [out folder]
  world.npz   the map's ground (plans/open_world_map/src/world.py); sculpt.npz  p, i: the sculpt at 64 m, turned 145 degrees (colony_library.json cathedral1)
The outside keeps the sculpt's own triangles: they are only CUT where a door or a light hole goes through, never moved. The hall is a second skin inside,
at least WALL thick everywhere else, and goes down below the sea floor, so it is twice as high within as it looks from without.
Frame of the numbers here: metres from the sculpt's middle, z up from its foot."""
import base64, json, math, os, sys
import numpy as np
from scipy.ndimage import label, map_coordinates
from scipy.spatial import cKDTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from grey_rock import CELL, Column, mesh, noise, normals, smax, write_rock
MID = (-378, 178); FOOT = -39.5                   # map: the sculpt's middle, the sea floor it stands on
WALL = 1.9                                        # m of rock left between the hall and the outside
SUN = (.155, .189)                                # how far the light moves east and north on each metre down (11:00)
O = np.array([-32., -25., -12.]); N = (124, 96, 84)
NAVE = (-3.0, 2.0, -8.0); CHOIR = (-18.5, 11.0, 2.4)                                               # the two floors: x, y, z
DOOR = [((6.2, -4.5, 3.0), 2.5), ((.5, -1.8, 2.6), 2.4), ((-3.4, .8, -.8), 2.8)]                    # in the tall gate, in the face of its west pillar: level, then down
BACK = [((-10.6, 7.2, 2.2), 1.7), ((-14.2, 10.2, 3.0), 1.7), ((-18, 11.4, 4.4), 2.0)]                # in the low gate: seen from inside as a blue light
STARS = 9
HIDE = .05                                        # the card: "The outside stays exactly as you sculpted it": a light hole is cut only where at most one in twenty places beside the sculpt sees it.
EYES = (2, 5, 8, 11, 14)                          # m above the sand. From higher up a hole in a roof always shows (0 of 718 places are hidden from 20 m up)

def solid(p, t):                                  # signed distance on the grid, + inside the sculpt
    v = p[t]; r = np.random.default_rng(0); tree = cKDTree(np.vstack([p, v.mean(1)] + [(v * r.dirichlet([1, 1, 1], len(v))[:, :, None]).sum(1) for _ in range(6)]))
    g = [O[k] + CELL * np.arange(N[k]) for k in range(3)]; G = np.meshgrid(*g, indexing="ij"); d = tree.query(np.c_[G[0].ravel(), G[1].ravel(), G[2].ravel()], workers=-1)[0].reshape(N)
    c = Column(p, t); ins = np.zeros(N, bool)
    for i, x in enumerate(g[0]):
        for j, y in enumerate(g[1]):
            h = c(x + .003, y + .007)
            for a, b in zip(h[::2], h[1::2]): ins[i, j] |= (g[2] > a) & (g[2] < b)
    return G, np.where(ins, d, -d)

def tube(G, a, ra, b, rb):                        # + inside a round passage from a to b
    a, b = np.array(a, float), np.array(b, float); d = b - a; u = np.clip(sum((G[k] - a[k]) * d[k] for k in range(3)) / (d @ d), 0, 1); return ra + u * (rb - ra) - np.sqrt(sum((G[k] - a[k] - u * d[k]) ** 2 for k in range(3)))

def clip(p, n, t, f):                             # keeps the part of the triangles where f <= 0, cut along f = 0
    P, Q, T = list(map(tuple, p)), list(map(tuple, n)), []; made = {}
    def cut(a, b):
        k = (min(a, b), max(a, b))
        if k not in made: u = f[a] / (f[a] - f[b]); made[k] = len(P); P.append(tuple(p[a] + u * (p[b] - p[a]))); Q.append(tuple(n[a] + u * (n[b] - n[a])))
        return made[k]
    for tri in t:
        out = []
        for a, b in zip(tri, np.roll(tri, -1)):
            if f[a] <= 0: out.append(a)
            if (f[a] <= 0) != (f[b] <= 0): out.append(cut(a, b))
        for k in range(1, len(out) - 1): T.append((out[0], out[k], out[k + 1]))
    P, Q, T = np.array(P), np.array(Q), np.array(T, int); u, inv = np.unique(T, return_inverse=True); return P[u], Q[u], inv.reshape(-1, 3)

def main():
    W, R = np.load(sys.argv[1]), np.load(sys.argv[2]); p, t = R["p"].astype(float), R["i"].astype(int); out = sys.argv[3] if len(sys.argv) > 3 else os.path.join(os.path.dirname(__file__), "..", "..", "sandboxes", "grey_hollow_cathedral"); os.makedirs(out, exist_ok=True)
    G, S = solid(p, t); X, Y, Z = G; at = lambda F, q: map_coordinates(F, ((np.atleast_2d(q) - O) / CELL).T, order=1, mode="nearest")
    kz = int((2.5 - O[2]) / CELL); low = np.arange(N[2]) < kz; SX = S.copy(); SX[:, :, low] = S[:, :, kz:kz + 1]                      # below its foot the rock goes on as at the foot
    # ---- the hall, in the two western pillars and over the low gate between them; the eastern ones stay solid ----------------------------------------------------------------------------------------------------------------------------
    w = np.clip((np.hypot(X - CHOIR[0], Y - CHOIR[1]) - 5.5) / 6.0, 0, 1); floor = CHOIR[2] + (NAVE[2] - CHOIR[2]) * w * w * (3 - 2 * w) + .028 * np.hypot(X - NAVE[0], Y - NAVE[1]) ** 1.6 * w      # a bowl under the nave, a high ledge over the low gate
    hall = np.minimum(SX - WALL - .10 * np.maximum(-Z, 0), np.minimum(Z - floor, 7.5 - (X - .6 * Y))) - np.maximum(noise(N, 7, 3), 0) * .35
    rough = noise(N, 5, 8) * .22 - noise(N, 11, 9) * .22                                             # doors worn by water, not drilled
    for D in (DOOR, BACK):
        for (a, ra), (b, rb) in zip(D, D[1:]): hall = smax(hall, tube(G, a, ra, b, rb) + rough, .8)
    # the stars: where the outside already has a hollow between two towers and the roof under it is thin
    top = np.full(N[:2], np.nan); ceil = np.full(N[:2], np.nan)
    for i in range(N[0]):
        for j in range(N[1]):
            a, b = np.nonzero(S[i, j] > 0)[0], np.nonzero(hall[i, j] > 0)[0]
            if len(a): top[i, j] = O[2] + a[-1] * CELL
            if len(b): ceil[i, j] = O[2] + b[-1] * CELL
    ring = np.array([(math.cos(a) * r, math.sin(a) * r) for r in (3, 5) for a in np.arange(0, 6.28, .52)]); cand = []
    for i in range(12, N[0] - 12):
        for j in range(12, N[1] - 12):
            if np.isnan(top[i, j]) or np.isnan(ceil[i, j]): continue
            q = np.array([top[np.clip(int(i + a / CELL), 0, N[0] - 1), np.clip(int(j + b / CELL), 0, N[1] - 1)] for a, b in ring]); deep = np.nanmean(np.where(np.isnan(q), top[i, j] - 3, q)) - top[i, j]; cand.append((deep * 1.2 - .5 * (top[i, j] - ceil[i, j]), i, j))
    eyes = np.array([(46 * math.cos(q), 46 * math.sin(q), z) for q in np.arange(0, 6.28, .175) for z in EYES])
    def seen(x, y, z, r):                          # share of the places round the sculpt, from the sand to 14 m up, that see any of the hole
        q = np.array([(x + r * c, y + r * s_, z + .15) for c, s_ in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1))]); out = np.zeros(len(eyes), bool); u = np.linspace(.02, 1, 90)
        for k, o in enumerate(q):
            h = at(S, o)[0]; o = o + [0, 0, max(h + .1, 0) if k else 0]; ray = o + (eyes[:, None] - o) * u[None, :, None]; out |= (at(S, ray.reshape(-1, 3)).reshape(len(eyes), -1) > .05).sum(1) == 0
        return out.mean()
    lit = lambda i, j: all(hall[int(i + SUN[0] * q / CELL), int(j + SUN[1] * q / CELL), int((top[i, j] - q - O[2]) / CELL)] > 0 for q in (8, 11))
    cand = [(seen(O[0] + i * CELL, O[1] + j * CELL, float(top[i, j]), .6), -v_, i, j) for v_, i, j in cand if top[i, j] > 10 and top[i, j] - ceil[i, j] < 7 and lit(i, j)]; cand.sort(); stars = []
    print("light holes: places to choose from", len(cand), "hidden from every side", sum(c[0] == 0 for c in cand), [round(c[0], 2) for c in cand[::max(len(cand) // 12, 1)]])
    for s, _, i, j in cand:
        x, y = O[0] + i * CELL, O[1] + j * CELL
        if s <= HIDE and len(stars) < STARS and all(math.hypot(x - a[0], y - a[1]) > 2.6 for a in stars): stars.append((x, y, float(top[i, j]), float(ceil[i, j])))
    big = min(range(len(stars)), key=lambda k: math.hypot(stars[k][0] - NAVE[0], stars[k][1] - NAVE[1])); ST = []
    for k, (x, y, zt, zc) in enumerate(stars):
        r = 1.0 if k == big else .45 + .2 * ((k * .618) % 1); a, b = zt + 1.5, zc - 2.0; hall = np.maximum(hall, tube(G, (x - SUN[0] * 1.5, y - SUN[1] * 1.5, a), r * .9, (x + SUN[0] * (zt - b), y + SUN[1] * (zt - b), b), r * 1.15)); ST.append([x, y, zt, r])
    lab, _ = label(hall > 0); hall = np.where((lab == lab[tuple(((np.array([-3., 2, 0]) - O) / CELL).astype(int))]) | (hall <= 0), hall, -.05)
    show = [round(float(seen(x, y, z, r)), 3) for x, y, z, r in ST]; print("seen from beside it", show); assert max(show) <= HIDE + .01, "a light hole shows from beside the sculpt"
    print("stars", [[round(q, 1) for q in s] for s in ST], "hall m3", int((hall[SX > 0] > 0).sum() * CELL ** 3))
    # ---- the two skins -----------------------------------------------------------------------------------------------------------------------
    n = normals(p, t); c = p[t].mean(1) + n[t].mean(1) * .4
    if at(S, c).mean() > 0: n = -n; t = t[:, ::-1]
    area = lambda P_, T_: float(np.linalg.norm(np.cross(P_[T_[:, 1]] - P_[T_[:, 0]], P_[T_[:, 2]] - P_[T_[:, 0]]), axis=1).sum() * .5)
    A = clip(p, n, t, at(hall, p)); v, m, q = mesh(-hall, O)
    box = ((v < O + CELL) | (v > O + CELL * (np.array(N) - 2))).any(1); q = q[~box[q].any(1)]                # the outer box of the grid is no wall: it came up through the sand 12 m behind the rock
    B = clip(v, m, q, np.where(v[:, 2] < .4, -1.0, -at(S, v)))
    cut = 1 - area(A[0], A[2]) / area(p, t); keep = cKDTree(p).query(A[0])[0]; print(f"outside: {cut * 100:.1f} % of its face cut away for doors and stars, no point of the rest moved")
    up = np.array([MID[0], MID[1], FOOT]); print("outside", write_rock([(A[0] + up, A[1], A[2])], os.path.join(out, "sculpt.b64"), MID), "hall", write_rock([(B[0] + up, B[1], B[2])], os.path.join(out, "hall.b64"), MID))
    # ---- the ground: the map's, open inside the pillars ---------------------------------------------------------------------------------------
    x0, y0, nx, ny = -72, -72, 145, 145; g = W["Zin"][MID[1] + y0 + 460:MID[1] + y0 + 460 + ny, MID[0] + x0 + 640:MID[0] + x0 + 640 + nx].astype(float).copy(); gx, gy = np.meshgrid(np.arange(nx) + x0, np.arange(ny) + y0)
    dug = at(hall, np.c_[gx.ravel(), gy.ravel(), np.full(gx.size, 1.2)]).reshape(gx.shape) > 0; s = at(S, np.c_[gx.ravel(), gy.ravel(), np.full(gx.size, 1.0)]).reshape(gx.shape); r = np.hypot(gx, gy); a = np.clip((44 - r) / 12, 0, 1); g = g * (1 - a) + np.clip(g, FOOT + .1, FOOT + .7) * a; G16 = np.round(g * 100).astype("<i2"); G16[((s > 1.4) | (dug & (s > .9))) & (np.hypot(gx, gy) < 40)] = -32768
    open(os.path.join(out, "ground.b64"), "w").write(base64.b64encode(G16.tobytes()).decode())
    # ---- light and life: one great hall kept almost empty, everything in it leads to the light ---------------------------------------------------
    l = lambda x, y, z: [round(float(x), 2), round(float(y), 2), round(float(z) + FOOT, 2)]; rnd = np.random.default_rng(4); soft = {"fid_m": 1.6, "wait_lo": .4, "wait_hi": 1.6, "rise_hl": .8}
    def deep(x, y): h = np.nonzero(hall[int((x - O[0]) / CELL), int((y - O[1]) / CELL)] > 0)[0]; return O[2] + h[0] * CELL if len(h) else -8
    def cloud(c, sd, k, sp, lab_, doing, seed): return {"kind": "roof", "species": sp, "label": lab_, "doing": doing, "size": .5, "flow_deg": 0, "seed": seed, "params": soft, "at": [l(*(c[q] + rnd.normal(0, sd[q]) for q in range(3))) for _ in range(k)]}
    C = [cloud((2, -26, 9), (9, 3, 3), 90, "chromis", "Chromis", "feeding off the wall", 4)]
    shafts = []
    for x, y, zt, r in ST: f = deep(x + SUN[0] * 18, y + SUN[1] * 18); shafts.append({"at": l(x, y, zt), "r": round(r, 2), "foot": round(f + FOOT, 1), "k": 2.0, "n": 9 if r > .9 else 3, "w": [.4, 1.1] if r > .9 else [.25, .7]})
    bx, by, bz, _ = ST[big]; f = deep(bx + 4, by + 4); circ = [l(NAVE[0] + 4.2 * math.cos(a), NAVE[1] + 1.0 + 4.6 * math.sin(a), 3.5 + 2.6 * math.sin(a * .5) ** 2) for a in np.arange(0, 6.28, .7)]
    prof = {"schema": "sandbox-profile/1", "level": "kit-level/1", "id": "grey_hollow_cathedral", "hour": 11.0, "roofed": True,
            "cave": {"dark": .05, "clear": .3, "pools": [{"at": l(bx + SUN[0] * (bz - f), by + SUN[1] * (bz - f), f + 1), "r": 3.0, "k": 1.1, "reach": 34, "fill": .24, "fill_m": 22}, {"at": l(CHOIR[0], CHOIR[1], CHOIR[2] + 1.5), "r": 1.6, "k": .6, "reach": 16, "fill": .14, "fill_m": 12}, {"at": l(3.5, -3.2, 2), "r": 2.6, "k": .8, "reach": 14, "fill": .16, "fill_m": 9}, {"at": l(*BACK[0][0]), "r": 1.6, "k": .6, "reach": 9, "fill": .42, "fill_m": 9}], "shafts": shafts},
            "note": "Gary's own sculpt with a hall inside. Built by tools/blockout/hollow_cathedral_level.py; edit that, not this.", "map_middle": list(MID),
            "ground": {"file": "ground.b64", "nx": nx, "ny": ny, "x0": x0, "y0": y0, "cell": 1.0}, "spawn": {"at": l(-24, -34, 9), "yaw": 38},
            "shapes": [["rock", {"file": "sculpt.b64"}, [0, 0, 0], 0], ["rock", {"file": "hall.b64"}, [0, 0, 0], 0]], "colonies": C, "items": [],
            "visitors": [{"species": "turtle", "label": "Green turtle", "on_way": "coming down through the light", "doing": "turning under the stars", "second": "resting on the high ledge", "scale": .9, "route": circ, "station": 4, "start_m": 0.0, "params": {"notice_m": 12, "trust_s": 16, "stay_s": .2, "away_s": 6, "cruise": .8}}], "schools": [],
            "rooms": {"door": l(*DOOR[1][0]), "nave": l(*NAVE), "choir": l(*CHOIR), "back door": l(*BACK[1][0])}, "stars": [l(*q[:3]) + [round(q[3], 2)] for q in ST]}
    json.dump(prof, open(os.path.join(out, "profile.json"), "w"), separators=(",", ":"))
    fig = os.environ.get("AO_SECTION")
    if fig:                                        # a section and three plans, to look at
        import matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt
        _, ax = plt.subplots(2, 3, figsize=(21, 12)); ax = ax.ravel(); E_ = [O[0], O[0] + N[0] * CELL, O[1], O[1] + N[1] * CELL]; V_ = [O[2], O[2] + N[2] * CELL]; I = (S > 0) * 1.0 - (hall > 0) * 1.6
        for a, z in zip(ax, (-3, 2, 9)): a.imshow(I[:, :, int((z - O[2]) / CELL)].T, origin="lower", extent=E_); a.set_title(f"plan z {z}"); a.grid(alpha=.4)
        for a, y in zip(ax[3:5], (1, 10)): a.imshow(I[:, int((y - O[1]) / CELL)].T, origin="lower", extent=E_[:2] + V_); a.set_title(f"section y {y}"); a.grid(alpha=.4)
        ax[5].imshow(I[int((-3 - O[0]) / CELL)].T, origin="lower", extent=E_[2:] + V_); ax[5].set_title("section x -3"); ax[5].grid(alpha=.4); plt.tight_layout(); plt.savefig(fig, dpi=60)

if __name__ == "__main__": main()
