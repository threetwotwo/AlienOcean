"""The calm garden as open, gentle sand: long low dunes, corals on low mounds, no cliffs, no caves (thread "Rethink how she explores the world").
Gary, 29 Dec 2026 Bangkok: "Need stretches of bare sand/terrain too. That's the appeal of journey like games.", "Calm coral garden also should be that. Not on cliffs".
  python3 tools/blockout/garden_gentle_level.py      writes sandboxes/grey_garden_rooms/gentle.json and its ground (run garden_rooms_level.py once before: the corals, stones and wave are its files)
The ground is one height for every spot and never steeper than STEEP allows it to leave a coral's foot, so every coral stays where it stands."""
import base64, json, os
import numpy as np
from scipy.ndimage import gaussian_filter as gf, maximum_filter, map_coordinates as mc
import garden_rooms_level as L
from grey_rock import noise
STEEP, FOOT = .30, 1.5                            # m down for each metre away from a reef; m of level ground round its foot
DUNE = dict(run=24.0, high=4.6, along=(.98, .20), first=.10)      # m from crest to crest, m high, the way they are crossed, where the first crest lies (0..1): as long down as up, as sand lies where a tide runs both ways
WHITE = dict(at=(0.0, -59.0), r=(44.0, 24.0), floor=-14.2)      # the plain: on the map she comes to it from the Leaning Stone (-49, -55); the garden lies ahead to her left, the river to the Chimney leaves through (8, -48)
SOUTH = np.arange(-94, -66, L.C)                  # the builder's grid ends at y -66; the plain does not
WAY = [(-32, -52), (-22, -57), (-10, -60.5), (4, -60.5), (13, -57), (15.5, -48.5), (9.5, -40)]      # how the water draws over it, and she with it
OVER, WIDE, SPEED = 1.5, 7.0, 1.2                 # m over the sand, m to its edge, m/s

# three lone rocks she can steer by, each with its own outline (Gary 29 Dec 2026: "Easy to get lost without reference points/guides. Use rock work?"): where, metres high, metres of its foot, name
import broken_gate as GATE
ROCKS = [(GATE.A, 9.0, 4.6, "tall leg"), (GATE.B, 7.0, 3.2, "low leg"), (GATE.FALL["at"], 6.0, 2.8, "fallen top")]      # one arch, broken (Gary 29 Dec 2026: "can they be stronger. In framing and story"): see broken_gate.py
DRAG = dict(deep=.75, wide=2.3)                   # m: the track in the sand from under the gate to where its top came to rest

def flow(x, y):                                   # which way the water runs there: along the nearest piece of WAY
    P = L.line([(*q, 0) for q in WAY])[:, :2]; i = int(np.clip(np.argmin(np.hypot(P[:, 0] - x, P[:, 1] - y)), 2, len(P) - 3)); v = P[i + 2] - P[i - 2]; return v / np.hypot(*v)

def scour(X, Y):                                  # what a current does round a stone: a hollow at its front and sides, a tail of sand in its lee
    o = np.zeros(X.shape)
    for (x, y), h, r, _ in ROCKS:
        d = flow(x, y); a, b = (X - x) * d[0] + (Y - y) * d[1], -(X - x) * d[1] + (Y - y) * d[0]; q = np.hypot(a, b) / r; o -= .22 * r * np.exp(-((q - 1.15) / .45) ** 2) * np.clip(.65 - .6 * a / (r * np.maximum(q, .1)), 0, 1)
        l = 4.5 * r + 4; k = np.clip(a / l, 0, 1); o += .46 * r * np.clip(a / r, 0, 1) * (1 - k) ** 1.2 * np.exp(-(b / (r * (.62 - .34 * k))) ** 2)
    a, b = (np.array(GATE.A) + GATE.B) / 2 + [2, 0], np.array(GATE.FALL["at"]) - [2.5, 0]; v = b - a; l = np.hypot(*v); k = ((X - a[0]) * v[0] + (Y - a[1]) * v[1]) / l; e = (-(X - a[0]) * v[1] + (Y - a[1]) * v[0]) / l + .8 * np.sin(k / 4.2); m = np.clip(k / 4, 0, 1) * np.clip((l - k) / 2 + .6, 0, 1); q = np.abs(e) / DRAG["wide"]
    return o + DRAG["deep"] * m * (.55 * np.exp(-((q - 1.25) / .38) ** 2) - np.exp(-q ** 2 * 1.6))

def rocks(sand):                                  # -> [(points, triangles)]
    from skimage.measure import marching_cubes
    x, y, z, F = GATE.field(sand); out = []
    for f in F:
        f[[0, -1]] = f[:, [0, -1]] = -1; f[:, :, 0] = -1; v, t, _, _ = marching_cubes(f, 0.0, spacing=(GATE.C,) * 3); v = v + [x[0], y[0], z[0]]; k = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); out.append((v, t if (v[t[:, 0]] * k).sum() > 0 else t[:, ::-1]))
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
    o = json.load(open(os.path.join(L.OUT, "today.json"))); n = json.load(open(os.path.join(L.OUT, "profile.json"))); o.update(id="grey_garden_gentle", note="The calm garden as open, gentle sand, in plain grey. Built by tools/blockout/garden_gentle_level.py; edit that, not this."); P = L.line([(*q, 0) for q in WAY])[::6, :2]; z = mc(Zn, [(P[:, 0] - L.X[0]) / L.C, (P[:, 1] - Ys[0]) / L.C], order=1); z = np.maximum(gf(maximum_filter(z, 7), 2.0), z) + OVER      # from crest to crest, not down into every hollow: so she looks ahead, not at the sand
    o["water"] = {**o["water"], "streams": [{"at": np.c_[P, z].round(2).tolist(), "r": WIDE, "speed": SPEED}]}; print("the way over the sand:", np.c_[P, z - OVER].round(1)[::2].tolist())
    lone = []; stones = rocks(lambda x, y: float(mc(Zn, [[(x - L.X[0]) / L.C], [(y - Ys[0]) / L.C]], order=1)[0])); L.files(stones, "lone", L.WAVE_TONE, lone); o["shapes"] += lone; print("rocks:", [(q[3], stones[i][0].max(0).round(1).tolist()) for i, q in enumerate(ROCKS)])
    o["ground"]["file"] = "ground_gentle.b64"; o["shapes"] += [q for q in n["shapes"] if str(q[1].get("file", "")).startswith("wave")]
    open(os.path.join(L.OUT, "ground_gentle.b64"), "w").write(base64.b64encode(np.round(low * 100).astype("<i2").tobytes()).decode()); json.dump(o, open(os.path.join(L.OUT, "gentle.json"), "w"), separators=(",", ":"))
    m = (X_ > -35) & (X_ < 45) & (Y_ > -76) & (Y_ < 35) & (K > 0)
    for t, Z in (("today", Z0), ("gentle", Zn)): s = np.degrees(np.arctan(np.hypot(*np.gradient(Z, L.C))))[m]; print("%s: open sand, steepness middle %.0f, one tenth over %.0f, steepest %.0f degrees; heights %.1f to %.1f" % (t, *np.percentile(s, [50, 90, 100]), Z[m].min(), Z[m].max()))
    np.savez_compressed("/tmp/ao_garden_gentle.npz", Z=Zn, Z0=Z0, y=Ys, s=(Zn[:, len(SOUTH):, None] - L.Zs).astype("f4"), K=K, rv=np.vstack([v for v, _ in stones]).astype('f4'), rn=[len(v) for v, _ in stones])

if __name__ == "__main__": main()
