"""The bright way from the bare sand to the Chimney, as a grey level: reef towers standing in deep pools, and the Chimney's leaning shaft, up which the water lifts her
(thread "Rethink how she explores the world", 29 Dec 2026). Gary: "There are parts from the previous footage that are valid and useable too. Verticality, but need to place them in the right place."
  python3 tools/blockout/towers_level.py [world.npz]      writes sandboxes/grey_towers; ground = the open world map's (project files plans/open_world_map/src/world_v313.npz)
Frame: the grey low way's (map minus (240, -112)), x east, y north, z over the sea, so that the two ways can be laid together. The corals on the towers are groups lent by the calm
garden's (garden_rooms_level.py's cache). Places below are along her way: t = metres from the sand toward the Chimney, n = metres to her right."""
import base64, json, os, sys
import numpy as np
from scipy.ndimage import gaussian_filter as gf, map_coordinates as mc
from skimage.measure import marching_cubes
import garden_rooms_level as L
from grey_rock import noise, normals, write_rock
C = .5; MID = np.array([240., -112.]); WORLD = sys.argv[1] if len(sys.argv) > 1 else "/mnt/project-files/plans/open_world_map/src/world_v313.npz"; OUT = os.path.join(L.G, "sandboxes", "grey_towers")
S, CHIM = np.array([200., -58.]) - MID, np.array([117., -90.]) - MID; U = (CHIM - S) / np.hypot(*(CHIM - S)); W = np.array([U[1], -U[0]]); W = -W if U[0] * W[1] - U[1] * W[0] > 0 else W      # W = her right hand
END = float((CHIM - S) @ U); at = lambda t, n: S + U * t + W * n
# t, n, radius at the crown, crown's depth, how far it leans (m over its height, along t and n)
TOWERS = [(15, -10.8, 5.6, -1.5, .9, 1.5), (17, 8.6, 5.0, -6.6, 0, -.9), (37, -1.2, 4.0, -4.2, -.8, .6), (31, -17, 7.6, -4.6, 0, .5), (32, 18, 6.2, -2.0, 1.0, -1.2), (47, -14.5, 5.6, -8.0, -.5, 1.2), (49, 13, 6.4, -5.0, 0, -1.4),
          (63, -15, 6.4, -2.2, 1.0, 1.6), (66, 12.5, 6.2, -7.0, -.6, -.8), (69, -5.5, 4.4, -9.0, .3, .3), (4, -21, 6.5, -6.5, 0, 0), (8, 21, 7.0, -5.8, 0, 0), (82, -21, 7.5, -5.5, 0, .4), (80, 20, 7.0, -6.0, 0, -.5)]
POOLS = [(29, 1, 12.5, 13, -20.6), (56, 0, 13.5, 13, -22.4), (77, 1, 8, 7, -18.6)]      # t, n, half lengths, floor
ARCH = dict(a=(37, -1.2), b=(49, 13), z=-9.2, thick=1.7, wide=2.2)      # two towers that grew together: under it or over it
SHAFT = dict(top=(-1.9, .3, -2.6), foot=(3.4, -.6, -16.6), r=2.35)      # from the Chimney's middle (along t reversed: + = toward her): it leans as the afternoon sun falls
CORALS = [((-10, -14), 3, 3.4), ((3, -25), 0, 3.2), ((5.5, -4.5), 6, 3.0), ((-5, -6), 4, 2.6), ((19, 18), 7, 3.0)]      # a group in the garden (its middle), the tower that carries it, m across

def field(X, Y, Zs, floor):                       # solid > 0
    P = (X - S[0]) * U[0] + (Y - S[1]) * U[1]; N = (X - S[0]) * W[0] + (Y - S[1]) * W[1]; Z = Zs[None, None]; sh = X.shape + (len(Zs),); n1, n2, n3 = noise(sh, 11, 3), noise(sh, 4.6, 4), noise(X.shape, 14, 5); s = np.full(sh, -9.0)
    for i, (t, n, r, top, lt, ln) in enumerate(TOWERS):
        h = np.clip(top - Z, -2, 20); a, b = P[..., None] - t - lt * (h / 6 - .5), N[..., None] - n - ln * (h / 6 - .5); th = np.arctan2(b, a); d = np.hypot(a, b); foot = np.clip(1 - (Z - floor[..., None]) / 4.5, 0, 1)
        bed = .40 * np.sin((h + .10 * a) * 2 * np.pi / 2.7 + i); waist = r * (1 - .24 * np.clip((h - 1.2) / 4.5, 0, 1) ** .8) + 1.7 * foot ** 2      # a crown wider than its waist, a broad foot
        q = np.minimum(waist * (1 + .13 * np.sin(2 * th + i * 1.7) + .07 * np.sin(3 * th + i)) + bed - d, (top - Z + .5 * np.sin(a * .5 + i) - .035 * np.minimum(d, 9) ** 2 + .5 * n3[..., None]) * .9); s = np.maximum(s, q)
    A, B = np.array(ARCH["a"]), np.array(ARCH["b"]); v = B - A; l = np.hypot(*v); v = v / l; k = (P - A[0]) * v[0] + (N - A[1]) * v[1]; o = -(P - A[0]) * v[1] + (N - A[1]) * v[0]; m = np.clip(k / l, 0, 1)
    zc = ARCH["z"] + 1.5 * np.sin(np.pi * m ** .8) - .6 * m; s = np.maximum(s, np.where((k > -1) & (k < l + 1), 1, -9)[..., None] * 0 + np.minimum(1.15 * ARCH["thick"] * (1 - np.sqrt(((Z - zc[..., None]) / ARCH["thick"]) ** 2 + ((o - 1.3 * np.sin(np.pi * m))[..., None] / (ARCH["wide"] + 1.2 * (2 * m[..., None] - 1) ** 2)) ** 2)), np.minimum(k, l - k)[..., None] + 1.5))
    # the Chimney: a leaning pillar, wide at its foot, its crown broken on her side; the shaft inside leans down toward her
    cx, cy = CHIM; a, b = -((X - cx) * U[0] + (Y - cy) * U[1])[..., None], ((X - cx) * W[0] + (Y - cy) * W[1])[..., None]; h = np.clip((-3.0 - Z) / 13, 0, 1.4); th = np.arctan2(b, a - 1.8 * h); body = np.minimum((6.2 + 3.0 * h ** 1.2) * (1 + .09 * np.sin(2 * th + 1) + .06 * np.sin(3 * th)) + .45 * np.sin(Z * 2.2) - np.hypot(a - 1.8 * h, b), -2.8 - .16 * a - .5 * np.cos(th * 2) - Z)
    p0, p1 = np.array(SHAFT["top"]), np.array(SHAFT["foot"]); f = np.clip((p0[2] - Z) / (p0[2] - p1[2]), -.15, 1.0); shaft = np.minimum(SHAFT["r"] + .35 * np.sin(Z * .8) + .7 * np.clip(f * 2 - 1.2, 0, 1) - np.hypot(a - p0[0] - (p1[0] - p0[0]) * f, (b - p0[1] - (p1[1] - p0[1]) * f) * (1 + .18 * np.sin(Z * .5))), Z - p1[2])
    ts = np.arctan2(b - p0[1] - (p1[1] - p0[1]) * f, a - p0[0] - (p1[0] - p0[0]) * f); lip = np.clip(1.15 - 2.2 * f, 0, 1); gap = lambda m, w: np.exp(-(np.angle(np.exp(1j * (ts - m))) / w) ** 2)      # its mouth is broken: one deep notch, one shallow bite, a tongue of rock left standing
    shaft = np.minimum(shaft + lip * (2.6 * gap(.7, .30) + 1.0 * gap(2.6, .55) - .55 * gap(-1.7, .35)), Z - p1[2])
    door = np.minimum(np.minimum(2.5 + .10 * (Z - p1[2]) - np.abs(b - p1[1] + .22 * (Z - p1[2]) - .5), p1[2] + 4.7 + .5 * np.sin(a) + .35 * b - Z), np.minimum(a - 2.0, np.minimum(14 - a, Z - p1[2])))
    s = np.maximum(s, np.minimum(body + n1 * .3, 9)); return np.minimum(s + n1 * .45 + n2 * .18, -np.maximum(shaft, door) + n2 * .15), np.maximum(shaft, door)

def main():
    os.makedirs(OUT, exist_ok=True); w = np.load(WORLD); G = w["Z"].astype(float); gx, gy = np.arange(-160, 21), np.arange(-50, 101); GX, GY = np.meshgrid(gx, gy, indexing="ij"); H = mc(gf(G, 2.0), [GY + MID[1] + 460, GX + MID[0] + 640], order=1)
    P, N = (GX - S[0]) * U[0] + (GY - S[1]) * U[1], (GX - S[0]) * W[0] + (GY - S[1]) * W[1]; n = noise(H.shape, 13, 9)
    near = np.clip(1.6 - np.hypot(np.maximum(np.abs(P - 34) - 58, 0) / 14, np.maximum(np.abs(N) - 18, 0) / 12), 0, 1); base = -12.8 + 1.3 * np.sin(P / 7.5) * np.clip(1 - P / 16, 0, 1) - .035 * np.clip(P, 0, 60) + .4 * n      # the sand's last dunes run in between the first two towers
    H = H * (1 - near) + base * near
    for t, m, a, b, z in POOLS: e = np.hypot((P - t) / a, (N - m) / b) + .10 * n; q = np.clip((1.3 - e) / .75, 0, 1); H = np.minimum(H, H * (1 - q) + (z + .25 * n) * q)
    q = np.clip((8 - np.hypot(P - END + 7, N)) / 4, 0, 1); H = H * (1 - q) + -17.0 * q      # the Chimney's door
    hs = lambda x, y: mc(H, [np.asarray(x) - gx[0], np.asarray(y) - gy[0]], order=1, mode="nearest")
    x, y = np.arange(-150, -10, C), np.arange(-30, 88, C); X, Y = np.meshgrid(x, y, indexing="ij"); Zs = np.arange(-25, .51, C); fl = hs(X, Y); s, void = field(X, Y, Zs, fl); V, T, _, _ = marching_cubes(gf(s, .7), 0.0, spacing=(C,) * 3); V = V + [x[0], y[0], Zs[0]]
    c = V[T].mean(1); T = T[c[:, 2] > hs(c[:, 0], c[:, 1]) - 1.2]; k = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); c = V[T].mean(1); g = lambda q: mc(s, ((q - [x[0], y[0], Zs[0]]) / C).T, order=1, mode="nearest")
    if g(c + .3 * k).mean() > g(c - .3 * k).mean(): T = T[:, ::-1]
    for f in os.listdir(OUT):
        if f.endswith(".b64"): os.remove(os.path.join(OUT, f))
    L.OUT = OUT; shapes = []; i = np.clip(((V[T].mean(1)[:, 0] - x[0]) / 24).astype(int), 0, 9); L.files([L.pick(V, T, i == k) for k in range(10) if (i == k).any()], "towers", L.ROCK, shapes, sandy=True)
    d = dict(np.load(L.CACHE)); parts = list(L.unpack(d, "c")); foot = d["foot"]; lent = []; tops = np.where(s > 0, Zs, -99).max(2)
    for (px, py), tw, r in CORALS:
        t, m = TOWERS[tw][:2]; o = at(t, m)
        for j in np.nonzero(np.hypot(foot[:, 0] - px, foot[:, 1] - py) < r)[0]:
            v, f = parts[j]; to = foot[j, :2] - [px, py] + o; z = tops[int((to[0] - x[0]) / C), int((to[1] - y[0]) / C)]
            if z > TOWERS[tw][3] - 2.2: lent.append((v - foot[j] + [*to, z - .1], f))
    L.files(lent, "corals", L.CORAL, shapes); open(os.path.join(OUT, "ground.b64"), "w").write(base64.b64encode(np.round(H.T * 100).astype("<i2").tobytes()).decode())
    pt = lambda t, m, z: [*at(t, m).round(2).tolist(), z]; cm = lambda a, b, z: [*(CHIM - U * a + W * b).round(2).tolist(), z]
    streams = [{"at": [pt(-14, 0, -10.6), pt(2, 0, -10.6), pt(14, -.5, -11.8), pt(24, 4, -14.5)], "r": 5.5, "speed": 1.2}, {"at": [pt(70, 3, -15.4), pt(END - 13, .5, -15.0), cm(4, -.6, -14.6), cm(2.4, -.4, -13.2), cm(.2, 0, -8.5), cm(-1.8, .3, -3.0), cm(-2.6, .3, -1.5)], "r": 3.4, "speed": 1.7, "draw": .6}]
    json.dump({"schema": "sandbox-profile/1", "level": "kit-level/1", "id": "grey_towers", "note": "From the bare sand between reef towers to the Chimney, in plain grey. Built by tools/blockout/towers_level.py; edit that, not this.", "map_middle": MID.tolist(), "hour": 15.1, "light": "calm_garden", "water": {"depth": 9.0, "lee": .35, "streams": streams}, "sun": {"turn": 305},
               "swimmer": "girl", "spawn": {"at": pt(-16, 0, -9.6), "yaw": round(float(np.degrees(np.arctan2(U[0], U[1])) % 360))}, "roofed": True, "cave": {"dark": .30, "clear": .5, "pools": [{"at": cm(3.0, -.5, -16.0), "r": 1.9, "k": .8, "reach": 18, "fill": .2, "fill_m": 9}]},
               "ground": {"file": "ground.b64", "nx": len(gx), "ny": len(gy), "x0": int(gx[0]), "y0": int(gy[0]), "cell": 1.0, "tone": L.SAND}, "shapes": shapes, "way": {"start": S.tolist(), "along": U.tolist(), "right": W.tolist(), "chimney": END}}, open(os.path.join(OUT, "profile.json"), "w"), separators=(",", ":"))
    np.savez_compressed("/tmp/ao_towers.npz", s=s.astype("f4"), x=x, y=y, z=Zs, H=H, gx=gx, gy=gy, void=void.astype("f4")); print("way", END.__round__(1), "m; along", U.round(3), "right", W.round(3), "corals", len(lent), {q: os.path.getsize(os.path.join(OUT, q)) // 1000 for q in sorted(os.listdir(OUT))})

if __name__ == "__main__": main()
