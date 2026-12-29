"""The calm garden as open, gentle sand: long low dunes, corals on low mounds, no cliffs, no caves (thread "Rethink how she explores the world").
Gary, 29 Dec 2026 Bangkok: "Need stretches of bare sand/terrain too. That's the appeal of journey like games.", "Calm coral garden also should be that. Not on cliffs".
  python3 tools/blockout/garden_gentle_level.py      writes sandboxes/grey_garden_rooms/gentle.json and its ground (run garden_rooms_level.py once before: the corals, stones and wave are its files)
The ground is one height for every spot and never steeper than STEEP allows it to leave a coral's foot, so every coral stays where it stands."""
import base64, json, os
import numpy as np
from scipy.ndimage import gaussian_filter as gf, map_coordinates as mc
import garden_rooms_level as L
from grey_rock import noise
STEEP, FOOT = .30, 1.5                            # m down for each metre away from a reef; m of level ground round its foot
DUNE = dict(run=24.0, high=4.6, along=(.98, .20), first=.10)      # m from crest to crest, m high, the way they are crossed, where the first crest lies (0..1): as long down as up, as sand lies where a tide runs both ways
WHITE = dict(at=(0.0, -59.0), r=(44.0, 24.0), floor=-14.2)      # the plain: on the map she comes to it from the Leaning Stone (-49, -55); the garden lies ahead to her left, the river to the Chimney leaves through (8, -48)
SOUTH = np.arange(-94, -66, L.C)                  # the builder's grid ends at y -66; the plain does not
WAY = [(-32, -52), (-22, -57), (-10, -60.5), (4, -60.5), (13, -57), (15.5, -48.5), (9.5, -40)]      # how the water draws over it, and she with it
OVER, WIDE, SPEED = 1.5, 7.0, 1.2                 # m over the sand, m to its edge, m/s

# three lone rocks she can steer by, each with its own outline (Gary 29 Dec 2026: "Easy to get lost without reference points/guides. Use rock work?"): where, metres high, metres of its foot, name
ROCKS = [((-12, -67.5), 5.2, 3.4, "split"), ((5.5, -52.5), 4.4, 2.6, "table"), ((25, -61), 9.0, 4.6, "tooth")]

def flow(x, y):                                   # which way the water runs there: along the nearest piece of WAY
    P = L.line([(*q, 0) for q in WAY])[:, :2]; i = int(np.clip(np.argmin(np.hypot(P[:, 0] - x, P[:, 1] - y)), 2, len(P) - 3)); v = P[i + 2] - P[i - 2]; return v / np.hypot(*v)

def scour(X, Y):                                  # what a current does round a stone: a hollow at its front and sides, a tail of sand in its lee
    o = np.zeros(X.shape)
    for (x, y), h, r, _ in ROCKS:
        d = flow(x, y); a, b = (X - x) * d[0] + (Y - y) * d[1], -(X - x) * d[1] + (Y - y) * d[0]; q = np.hypot(a, b) / r; o -= .22 * r * np.exp(-((q - 1.15) / .45) ** 2) * np.clip(.65 - .6 * a / (r * np.maximum(q, .1)), 0, 1)
        l = 4.5 * r + 4; k = np.clip(a / l, 0, 1); o += .46 * r * np.clip(a / r, 0, 1) * (1 - k) ** 1.2 * np.exp(-(b / (r * (.62 - .34 * k))) ** 2)
    return o

def rocks(sand):                                  # -> [(points, triangles)], half buried, layered, worn round, no two alike
    from skimage.measure import marching_cubes
    out = []
    for i, ((x, y), h, r, kind) in enumerate(ROCKS):
        c = .35; z0 = sand(x, y); ax = np.arange(-r * 2.4, r * 2.4, c); az = np.arange(-2.4, h + 2, c); A, B, H = np.meshgrid(ax, ax, az, indexing="ij"); n1, n2 = noise(A.shape, 11, 31 + i), noise(A.shape, 5, 41 + i); d = flow(x, y); a, b = A * d[0] + B * d[1], -A * d[1] + B * d[0]; g = H + .30 * a + .7 * n1; bed = (.13 + .10 * n2) * np.sin(2 * np.pi * (g / 2.3 + .35 * np.sin(g * 1.1 + i)))      # beds of uneven thickness, tilted, some run out
        box = lambda u, v, w, p=3.2: 1 - (np.abs(u) ** p + np.abs(v) ** p + np.abs(w) ** p) ** (1 / p)
        if kind == "split":                       # one stone that broke in two: the smaller half has leaned away
            q = np.maximum(2.0 * box((a + 1.3 - .22 * H) / (2.9 - .24 * H), (b + .12 * H) / (2.9 - .16 * H), (H - 1.2) / (h - 1.2), 2.6), 1.6 * box((a - 2.55 - .50 * H) / 1.5, (b - .7) / 2.1, (H - .2) / (h * .55 - .2), 2.8))
        elif kind == "table":                     # worn thin at its foot, wide on top, tilted
            t = np.clip(H / h, 0, 1); q = np.minimum(1.9 + .7 * (1 - t) ** 2 + 1.5 * np.clip((t - .42) / .3, 0, 1) ** 1.3 - np.hypot((a + 1.5 * np.clip((t - .4) / .5, 0, 1)) * np.where(a > 0, 1.12, .95), (b - .3 * t) * 1.2), h - .30 * a + .12 * b - .5 - H)
        else:                                     # the tallest: a tooth that leans with the water, steep on one side, stepped on the other
            t = np.clip(H / h, 0, 1.05); q = np.minimum(1 - np.sqrt(((a - 4.4 * t ** 1.6) / (3.9 - 2.7 * t + .5 * np.floor(4 * (1 - t)) / 4)) ** 2 + ((b + .8 * t) / (2.9 - 1.75 * t)) ** 2), 9) * (2.6 - t); q = np.minimum(q, h - H + .55 * a - 2.4)
        s = q + bed * 1.0 + n1 * .28 + n2 * .10; s[[0, -1]] = s[:, [0, -1]] = -1; s[:, :, 0] = -1; v, t, _, _ = marching_cubes(gf(s, .8), 0.0, spacing=(c,) * 3); v = v + [ax[0] + x, ax[0] + y, az[0] + z0 - .5]; k = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); out.append((v, t if (k * (v[t].mean(1) - v.mean(0))).sum() > 0 else t[:, ::-1]))
    return out

def pad(d, K):                                    # -> x, y, today's ground and the metres to the reefs, down to y -94
    Y = np.r_[SOUTH, L.Y]; X_, Y_ = np.meshgrid(L.X, Y, indexing="ij"); H = d["H"]; Z = mc(H, [Y_ - d["gy"], X_ - d["gx"]], order=1, mode="nearest"); Z[:, len(SOUTH):] = d["Z0"]
    return X_, Y_, Y, Z, np.c_[K[:, :1] + .7 * (L.Y[0] - SOUTH)[None], K]

def ground(X, Y, Z0, K):
    w = noise(X.shape, 40, 5); u, v = DUNE["along"]; a, b = X * u + Y * v, Y * u - X * v; far = np.hypot((X - WHITE["at"][0]) / WHITE["r"][0], (Y - WHITE["at"][1]) / WHITE["r"][1]); calm = np.clip(1.5 - far ** 2 * 1.5, 0, 1); calm = calm * calm * (3 - 2 * calm)
    wave = lambda run: np.cos(2 * np.pi * (a / run - DUNE["first"] + .16 * np.sin(b / 17) + .10 * w)); crest = lambda q: .75 * q + .25 * np.sign(q) * np.abs(q) ** 2      # (broad backs, soft crests)
    want = (gf(Z0, 9) - 1.3 + 1.0 * wave(17.0)) * (1 - calm) + (WHITE["floor"] + .5 * DUNE["high"] * crest(wave(DUNE["run"])) * (.85 + .15 * np.sin(b / 11))) * calm; edge = np.clip(np.minimum.reduce([X - L.X[0], L.X[-1] - X, Y - SOUTH[0], L.Y[-1] - Y]) / 14, 0, 1)
    c = STEEP * np.maximum(K - FOOT, 0) * edge + 1e-6; Z = gf(Z0 + (want - Z0) / (1 + np.abs((want - Z0) / c) ** 4) ** .25, 1.6); k = np.clip(K / 3, 0, 1); rim = np.clip((-75 - Y) / 14, 0, 1); return (Z + scour(X, Y) + 6.5 * rim * rim * (3 - 2 * rim) * (.95 + .05 * np.sin(X / 9))) * k + Z0 * (1 - k)      # (the outer dune is the highest: it turns her back, and hides where the grid ends)

def main():
    [os.remove(os.path.join(L.OUT, f)) for f in os.listdir(L.OUT) if f.startswith('lone')]; d = dict(np.load(L.CACHE)); K = L.build(d)[2]; X_, Y_, Ys, Z0, K = pad(d, K); Zn = ground(X_, Y_, Z0, K); H, x0, y0 = d["H"], int(d["gx"]), int(d["gy"]); low = H.copy()
    for j in range(H.shape[0]):
        for i in range(H.shape[1]):
            u, v = (i + x0 - L.X[0]) / L.C, (j + y0 - Ys[0]) / L.C
            if 0 <= u <= len(L.X) - 1 and 0 <= v <= len(Ys) - 1: low[j, i] = mc(Zn, [[u], [v]], order=1)[0]
    f = d["foot"]; f = f[(f[:, 0] > -54) & (f[:, 0] < 73) & (f[:, 1] > -66) & (f[:, 1] < 51)]; at = lambda Z: mc(Z, [(f[:, 0] - L.X[0]) / L.C, (f[:, 1] - Ys[0]) / L.C], order=1); print("corals whose ground moved over .3 m:", (np.abs(at(Zn) - at(Z0)) > .3).sum(), "of", len(f))
    o = json.load(open(os.path.join(L.OUT, "today.json"))); n = json.load(open(os.path.join(L.OUT, "profile.json"))); o.update(id="grey_garden_gentle", note="The calm garden as open, gentle sand, in plain grey. Built by tools/blockout/garden_gentle_level.py; edit that, not this."); P = L.line([(*q, 0) for q in WAY])[::6, :2]; z = gf(mc(Zn, [(P[:, 0] - L.X[0]) / L.C, (P[:, 1] - Ys[0]) / L.C], order=1), 1.0) + OVER; o["water"] = {**o["water"], "streams": [{"at": np.c_[P, z].round(2).tolist(), "r": WIDE, "speed": SPEED}]}; print("the way over the sand:", np.c_[P, z - OVER].round(1)[::2].tolist())
    lone = []; stones = rocks(lambda x, y: float(mc(Zn, [[(x - L.X[0]) / L.C], [(y - Ys[0]) / L.C]], order=1)[0])); L.files(stones, "lone", L.WAVE_TONE, lone); o["shapes"] += lone; print("rocks:", [(q[3], stones[i][0].max(0).round(1).tolist()) for i, q in enumerate(ROCKS)])
    o["ground"]["file"] = "ground_gentle.b64"; o["shapes"] += [q for q in n["shapes"] if str(q[1].get("file", "")).startswith("wave")]
    open(os.path.join(L.OUT, "ground_gentle.b64"), "w").write(base64.b64encode(np.round(low * 100).astype("<i2").tobytes()).decode()); json.dump(o, open(os.path.join(L.OUT, "gentle.json"), "w"), separators=(",", ":"))
    m = (X_ > -35) & (X_ < 45) & (Y_ > -76) & (Y_ < 35) & (K > 0)
    for t, Z in (("today", Z0), ("gentle", Zn)): s = np.degrees(np.arctan(np.hypot(*np.gradient(Z, L.C))))[m]; print("%s: open sand, steepness middle %.0f, one tenth over %.0f, steepest %.0f degrees; heights %.1f to %.1f" % (t, *np.percentile(s, [50, 90, 100]), Z[m].min(), Z[m].max()))
    np.savez_compressed("/tmp/ao_garden_gentle.npz", Z=Zn, Z0=Z0, y=Ys, s=(Zn[:, len(SOUTH):, None] - L.Zs).astype("f4"), K=K, rv=np.vstack([v for v, _ in stones]).astype('f4'), rn=[len(v) for v, _ in stones])

if __name__ == "__main__": main()
