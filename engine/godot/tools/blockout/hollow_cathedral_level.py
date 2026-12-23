"""Grey level of Gary's own sculpt "Cathedral 1" with a hall inside (22 Dec 22:30Z, card "Yes, hollow it out": "The outside stays exactly as you sculpted
it. Inside comes a hall with light from the roof, entered through your own opening."). Usage: hollow_cathedral_level.py world.npz sculpt.npz [out folder]
  world.npz   the map's ground (plans/open_world_map/src/world.py); sculpt.npz  p, i: the sculpt at 64 m, turned 145 degrees (colony_library.json cathedral1)
The outside keeps the sculpt's own triangles: they are only CUT where a door or a light hole goes through, never moved. The hall is a second skin.
Under the sand it is one wide dark room, free of the sculpt's outline; over it stands the western pillar, hollow, as a lantern with one hole at its top.
(Critic round 5, 23 Dec: "no arrival, a thin beam that stops in mid water, the porch is the brightest spot": hence one room, one broad beam, one pale place to rest.)
Frame of the numbers here: metres from the sculpt's middle, z up from its foot."""
import base64, json, math, os, sys
import numpy as np
from scipy.ndimage import binary_dilation, label, map_coordinates, maximum_filter
from scipy.spatial import cKDTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from grey_rock import CELL, Column, mesh, noise, normals, smax, write_rock
MID = (-378, 178); FOOT = -39.5                   # map: the sculpt's middle, the sea floor it stands on
WALL = 1.9                                        # m of rock left between the hall and the outside
SUN = (.155, .189)                                # how far the light moves east and north on each metre down (11:00)
O = np.array([-32., -25., -20.]); N = (124, 106, 100)
ROOM = (-12.0, 11.0, 16.0, 13.5, -13.0, -2.2)     # the room under the sand: middle x, y, half widths, floor, crown of its vault
REST = (15.0, 38.0, .56, -9.0)                    # the broad ledge along the east wall: middle and half width in degrees from the room's middle, where it begins (share of the way to the wall), its top
LAMP = (-18.0, 11.0, 8.5)                         # the hollow pillar
STAR = (-17.5, 9.5, 1.6)                          # the one hole in its top: x, y, radius
DOOR = [((6.2, -4.5, 3.0), 2.5), ((.5, -1.8, 2.6), 2.3), ((-3.0, 1.2, -1.6), 2.2), ((-6.5, 4.5, -6.0), 3.0)]      # in the tall gate, in the face of its west pillar: level, then down through the edge of the vault
BACK = [((-10.6, 7.2, 2.2), 1.7), ((-14.2, 10.2, 3.0), 1.7), ((-16.5, 11.2, 4.4), 2.0)]                            # up in the light, out by the low gate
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
    # ---- the hall ------------------------------------------------------------------------------------------------------------------------------
    cx, cy, rx, ry, zf, zc = ROOM; e = np.hypot((X - cx) / rx, (Y - cy) / ry) + noise(N, 9, 3) * .035; wave = noise(N, 6, 5)
    room = np.minimum(np.minimum(zc - 4.6 * e ** 2 + wave * .25 - Z, Z - (zf + 2.6 * np.clip(e - .45, 0, 1) ** 2 * 3)), (1 - e) * ry)
    # a ledge to stay on, 4 m over the floor: the light, its pale place, the turtle's round and the pillar are all before her, a wall behind her (critic round 6: "the longest rest offers only a slope")
    step = lambda v, a, b: np.clip((v - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((v - a) / (b - a), 0, 1)); q = np.abs(np.degrees(np.arctan2((Y - cy) / ry, (X - cx) / rx)) - REST[0]) + noise(N, 7, 22) * 5
    shelf = REST[3] - (REST[3] - zf + .4) * np.maximum(1 - step(e + noise(N, 6, 23) * .04, REST[2] - .08, REST[2] + .08), step(q, REST[1] - 14, REST[1] + 26)) + noise(N, 5, 21) * .15 - Z; room = -smax(-room, shelf * .8, .8)
    lamp = np.minimum(np.minimum(SX - WALL, LAMP[2] - np.hypot(X - LAMP[0], Y - LAMP[1])), Z + 9); hall = smax(room, lamp, 1.4)
    rough = noise(N, 5, 8) * .22 - noise(N, 11, 9) * .22                                             # doors worn by water, not drilled
    for D in (DOOR, BACK):
        for (a, ra), (b, rb) in zip(D, D[1:]): hall = smax(hall, tube(G, a, ra, b, rb) + rough, .8)
    # the star: a hole nobody beside the sculpt sees, and its light all the way down to the floor
    col = np.nonzero(S[int(round((STAR[0] - O[0]) / CELL)), int(round((STAR[1] - O[1]) / CELL))] > 0)[0]; zt = float(O[2] + col[-1] * CELL); ray = lambda z: (STAR[0] + SUN[0] * (zt - z), STAR[1] + SUN[1] * (zt - z), z)
    hall = np.maximum(hall, np.maximum(tube(G, ray(zt + 1.5), STAR[2] * .95, ray(zt - 3.5), STAR[2] * 1.2), np.minimum(tube(G, ray(zt - 2.5), 1.9, ray(-3.0), 2.6), SX - 1.1))); SEAT = ray(zf + .5); ST = [[*STAR[:2], zt, STAR[2]]]
    eyes = np.array([(46 * math.cos(q), 46 * math.sin(q), z) for q in np.arange(0, 6.28, .175) for z in EYES])
    def seen(x, y, z, r):                          # share of the places round the sculpt, from the sand to 14 m up, that see any of the hole
        q = np.array([(x + r * c, y + r * s_, z + .15) for c, s_ in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1))]); out = np.zeros(len(eyes), bool); u = np.linspace(.02, 1, 90)
        for k, o in enumerate(q):
            h = at(S, o)[0]; o = o + [0, 0, max(h + .1, 0) if k else 0]; ray = o + (eyes[:, None] - o) * u[None, :, None]; out |= (at(S, ray.reshape(-1, 3)).reshape(len(eyes), -1) > .05).sum(1) == 0
        return out.mean()
    lab, _ = label(hall > 0); hall = np.where((lab == lab[tuple(((np.array([cx, cy, -8.]) - O) / CELL).astype(int))]) | (hall <= 0), hall, -.05)
    show = [round(float(seen(x, y, z, r)), 3) for x, y, z, r in ST]; print("seen from beside it", show); assert max(show) <= HIDE + .01, "a light hole shows from beside the sculpt"
    print("star", [round(q, 1) for q in ST[0]], "its light lands at", [round(float(q), 1) for q in SEAT], "way of the light free", min(float(at(hall, ray(z))[0]) for z in np.arange(zf + 1, zt, .5)), "hall m3", int((hall[SX > 0] > 0).sum() * CELL ** 3))
    # ---- the two skins -----------------------------------------------------------------------------------------------------------------------
    n = normals(p, t); c = p[t].mean(1) + n[t].mean(1) * .4
    if at(S, c).mean() > 0: n = -n; t = t[:, ::-1]
    area = lambda P_, T_: float(np.linalg.norm(np.cross(P_[T_[:, 1]] - P_[T_[:, 0]], P_[T_[:, 2]] - P_[T_[:, 0]]), axis=1).sum() * .5)
    under = lambda P_, T_: (P_[T_][:, :, 2].max(1) < .5) & (abs(np.cross(P_[T_[:, 1]] - P_[T_[:, 0]], P_[T_[:, 2]] - P_[T_[:, 0]])[:, 2]) > 1.6 * .5 * np.linalg.norm(np.cross(P_[T_[:, 1]] - P_[T_[:, 0]], P_[T_[:, 2]] - P_[T_[:, 0]]), axis=1))
    c = p[t].mean(1); base = under(p, t); lid = base & (at(hall, np.c_[c[:, :2], np.zeros(len(c))]) > -2.5); whole = area(p, t[~base])      # its underside lies in the sand, unseen: over the hall it was a floor she could not pass
    A = clip(p, n, t[~lid], at(hall, p)); v, m, q = mesh(-hall, O)
    box = ((v < O + CELL) | (v > O + CELL * (np.array(N) - 2))).any(1); q = q[~box[q].any(1)]                # the outer box of the grid is no wall: it came up through the sand 12 m behind the rock
    B = clip(v, m, q, np.where(v[:, 2] < .4, -1.0, -at(S, v) - np.where(v[:, 2] < 8, .12, 0)))
    cut = 1 - area(A[0], A[2][~under(A[0], A[2])]) / whole; keep = cKDTree(p).query(A[0])[0]; print(f"outside: {cut * 100:.1f} % of its face cut away for the doors and the star, no point of the rest moved")
    up = np.array([MID[0], MID[1], FOOT]); print("outside", write_rock([(A[0] + up, A[1], A[2])], os.path.join(out, "sculpt.b64"), MID), "hall", write_rock([(B[0] + up, B[1], B[2])], os.path.join(out, "hall.b64"), MID))
    # ---- the ground: the map's, open inside the pillars ---------------------------------------------------------------------------------------
    x0, y0, nx, ny = -72, -72, 145, 145; g = W["Zin"][MID[1] + y0 + 460:MID[1] + y0 + 460 + ny, MID[0] + x0 + 640:MID[0] + x0 + 640 + nx].astype(float).copy(); gx, gy = np.meshgrid(np.arange(nx) + x0, np.arange(ny) + y0)
    dug = at(hall, np.c_[gx.ravel(), gy.ravel(), np.full(gx.size, 1.2)]).reshape(gx.shape) > 0; s = at(S, np.c_[gx.ravel(), gy.ravel(), np.full(gx.size, 1.0)]).reshape(gx.shape); r = np.hypot(gx, gy); a = np.clip((44 - r) / 12, 0, 1); g = g * (1 - a) + np.clip(g, FOOT + .1, FOOT + .7) * a; G16 = np.round(g * 100).astype("<i2"); gone = ((s > 1.4) | (dug & (s > .9))) & (np.hypot(gx, gy) < 40)
    # the sand's edge at the two ways down: the metre grid of the ground is taken away round them and a fine sheet follows the rock's own lip (the grid had left saw teeth in the doorway)
    gz = lambda q: map_coordinates(g, (q[:, 1] - y0, q[:, 0] - x0), order=1) - FOOT - .01; void = lambda q: np.minimum(at(hall, np.c_[q[:, :2], gz(q)]), at(S, np.c_[q[:, :2], np.full(len(q), 1.0)]) - .3)
    fx, fy = np.meshgrid(np.arange(x0 * 4, (x0 + nx - 1) * 4 + 1) * .25, np.arange(y0 * 4, (y0 + ny - 1) * 4 + 1) * .25); q = np.c_[fx.ravel(), fy.ravel()]; open_ = void(q).reshape(fx.shape) > 0
    ring = binary_dilation(maximum_filter(open_, 5)[::4, ::4], iterations=2); gone |= ring; G16[gone] = -32768
    sheet = np.kron(binary_dilation(ring, np.ones((3, 3), bool)), np.ones((4, 4), bool))[:fx.shape[0] - 1, :fx.shape[1] - 1]; k = np.arange(fx.size).reshape(fx.shape); a, b, c_, d = (m[sheet] for m in (k[:-1, :-1], k[:-1, 1:], k[1:, 1:], k[1:, :-1])); T = np.vstack([np.c_[a, b, c_], np.c_[a, c_, d]])
    used, T = np.unique(T, return_inverse=True); T = T.reshape(-1, 3); V = np.c_[q[used], gz(q[used])]; E = clip(V, normals(V, T), T, void(V))
    print("sill", write_rock([(E[0] + up, E[1], E[2])], os.path.join(out, "sill.b64"), MID))
    open(os.path.join(out, "ground.b64"), "w").write(base64.b64encode(G16.tobytes()).decode())
    # ---- light and life: one great hall kept almost empty, everything in it leads to the light ---------------------------------------------------
    l = lambda x, y, z: [round(float(x), 2), round(float(y), 2), round(float(z) + FOOT, 2)]; rnd = np.random.default_rng(4); soft = {"fid_m": 1.6, "wait_lo": .4, "wait_hi": 1.6, "rise_hl": .8}
    def cloud(c, sd, k, sp, lab_, doing, seed): return {"kind": "roof", "species": sp, "label": lab_, "doing": doing, "size": .5, "flow_deg": 0, "seed": seed, "params": soft, "at": [l(*(c[q] + rnd.normal(0, sd[q]) for q in range(3))) for _ in range(k)]}
    C = [cloud((2, -26, 9), (9, 3, 3), 90, "chromis", "Chromis", "feeding off the wall", 4)]
    shafts = [{"at": l(*ST[0][:3]), "r": STAR[2], "foot": round(SEAT[2] + FOOT, 1), "k": 3.6, "n": 14, "w": [.6, 1.7]}]
    mid = ray(-5.0); circ = [l(mid[0] - .6 + 4.6 * math.cos(a), mid[1] - 1.6 + 4.4 * math.sin(a), -6.5 + 3.5 * math.sin(a * .5) ** 2) for a in np.arange(0, 6.28, .7)]
    # the place to rest: a level disc of pale sand where the light lands, a hand above the floor
    a_ = np.linspace(0, 2 * np.pi, 41)[:-1]; ring = lambda k, z: np.c_[SEAT[0] - .4 + k * (1 + .05 * np.sin(3 * a_ + 1)) * np.cos(a_), SEAT[1] - .6 + k * (1 + .05 * np.sin(3 * a_ + 1)) * np.sin(a_), np.full(40, z)]
    V = np.vstack([ring(6.0, zf - .6), ring(4.6, zf + .55), ring(2.0, zf + .62), [[SEAT[0] - .4, SEAT[1] - .6, zf + .63]]]); F = [(b * 40 + k, b * 40 + (k + 1) % 40, b * 40 + 40 + k) for b in (0, 1) for k in range(40)] + [(b * 40 + (k + 1) % 40, b * 40 + 40 + (k + 1) % 40, b * 40 + 40 + k) for b in (0, 1) for k in range(40)] + [(80 + k, 80 + (k + 1) % 40, 120) for k in range(40)]
    F = np.array(F); nv = normals(V, F); print("seat", write_rock([(V + up, nv if nv[-1, 2] > 0 else -nv, F)], os.path.join(out, "seat.b64"), MID))
    prof = {"schema": "sandbox-profile/1", "level": "kit-level/1", "id": "grey_hollow_cathedral", "hour": 11.0, "roofed": True,
            "cave": {"dark": .05, "clear": .3, "pools": [{"at": l(SEAT[0], SEAT[1], zf + 1.4), "r": 3.4, "k": 1.5, "reach": 30, "fill": .10, "fill_m": 20}, {"at": l(*ray(6.0)), "r": 1.8, "k": .6, "reach": 13, "fill": .16, "fill_m": 9}, {"at": l(-.6, -1.0, 1.6), "r": 2.0, "k": .5, "reach": 12, "fill": .38, "fill_m": 14}, {"at": l(*BACK[0][0]), "r": 1.6, "k": .9, "reach": 9, "fill": .52, "fill_m": 11}], "shafts": shafts},
            "note": "Gary's own sculpt with a hall inside. Built by tools/blockout/hollow_cathedral_level.py; edit that, not this.", "map_middle": list(MID),
            "ground": {"file": "ground.b64", "nx": nx, "ny": ny, "x0": x0, "y0": y0, "cell": 1.0}, "spawn": {"at": l(-24, -34, 9), "yaw": 38},
            "shapes": [["rock", {"file": "sculpt.b64"}, [0, 0, 0], 0], ["rock", {"file": "hall.b64"}, [0, 0, 0], 0], ["rock", {"file": "sill.b64"}, [0, 0, 0], 0], ["rock", {"file": "seat.b64", "pale": True}, [0, 0, 0], 0]], "colonies": C, "items": [],
            "visitors": [{"species": "turtle", "label": "Green turtle", "on_way": "coming down through the light", "doing": "circling through the light", "second": "resting at the edge of the light", "scale": 1.2, "route": circ, "station": 4, "start_m": 0.0, "params": {"notice_m": 12, "trust_s": 16, "stay_s": .2, "away_s": 6, "cruise": .8}}], "schools": [],
            "rooms": {"door": l(*DOOR[1][0]), "room": l(cx, cy, -8), "seat": l(*SEAT), "ledge": l(1.5, 14.0, REST[3]), "back door": l(*BACK[1][0])}, "stars": [l(*q[:3]) + [round(q[3], 2)] for q in ST]}
    json.dump(prof, open(os.path.join(out, "profile.json"), "w"), separators=(",", ":"))
    fig = os.environ.get("AO_SECTION")
    if fig:                                        # a section and three plans, to look at
        import matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt
        _, ax = plt.subplots(2, 3, figsize=(21, 12)); ax = ax.ravel(); E_ = [O[0], O[0] + N[0] * CELL, O[1], O[1] + N[1] * CELL]; V_ = [O[2], O[2] + N[2] * CELL]; I = (S > 0) * 1.0 - (hall > 0) * 1.6
        for a, z in zip(ax, (-9, -4, 9)): a.imshow(I[:, :, int((z - O[2]) / CELL)].T, origin="lower", extent=E_); a.set_title(f"plan z {z}"); a.grid(alpha=.4)
        for a, y in zip(ax[3:5], (4, 13)): a.imshow(I[:, int((y - O[1]) / CELL)].T, origin="lower", extent=E_[:2] + V_); a.set_title(f"section y {y}"); a.grid(alpha=.4)
        ax[5].imshow(I[int((-15 - O[0]) / CELL)].T, origin="lower", extent=E_[2:] + V_); ax[5].set_title("section x -15"); ax[5].grid(alpha=.4); plt.tight_layout(); plt.savefig(fig, dpi=60)

if __name__ == "__main__": main()
