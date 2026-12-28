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
DUNE = dict(run=17.0, high=2.7)                   # m from crest to crest, m high
WHITE = dict(at=(9.0, -47.5), r=(27.0, 17.0), deep=4.0)      # the long bare stretch before the stone wave

def ground(d, K):
    X, Y, Z0 = L.XX, L.YY, d["Z0"]; w = noise(X.shape, 26, 5); a, b = X * .86 - Y * .51, X * .51 + Y * .86
    ph = a / DUNE["run"] + .30 * np.sin(b / 14) + .20 * w; ph -= np.floor(ph); dune = np.where(ph < .68, .5 - .5 * np.cos(np.pi * ph / .68), .5 + .5 * np.cos(np.pi * (ph - .68) / .32)) - .5
    far = np.hypot((X - WHITE["at"][0]) / WHITE["r"][0], (Y - WHITE["at"][1]) / WHITE["r"][1]); calm = np.clip(1 - far ** 2, 0, 1)
    want = gf(Z0, 9) - 1.6 + DUNE["high"] * dune * (.75 + .25 * np.sin(b / 9)) - WHITE["deep"] * calm; free = STEEP * np.maximum(K - FOOT, 0); near_edge = np.clip(np.minimum.reduce([X - L.X[0], L.X[-1] - X, Y - L.Y[0], L.Y[-1] - Y]) / 12, 0, 1)
    c = free * near_edge + 1e-6; Z = Z0 + c * np.tanh((want - Z0) / c); return gf(Z, 1.2) * np.clip(K / 3, 0, 1) + Z0 * (1 - np.clip(K / 3, 0, 1))

def main():
    d = dict(np.load(L.CACHE)); K = L.build(d)[2]; Zn = ground(d, K); H, x0, y0 = d["H"], int(d["gx"]), int(d["gy"]); low = H.copy()
    for j in range(H.shape[0]):
        for i in range(H.shape[1]):
            u, v = (i + x0 - L.X[0]) / L.C, (j + y0 - L.Y[0]) / L.C
            if 0 <= u <= len(L.X) - 1 and 0 <= v <= len(L.Y) - 1: low[j, i] = mc(Zn, [[u], [v]], order=1)[0]
    f = d["foot"]; f = f[(f[:, 0] > -54) & (f[:, 0] < 73) & (f[:, 1] > -66) & (f[:, 1] < 51)]; at = lambda Z: mc(Z, [(f[:, 0] - L.X[0]) / L.C, (f[:, 1] - L.Y[0]) / L.C], order=1); print("corals whose ground moved over .3 m:", (np.abs(at(Zn) - at(d["Z0"])) > .3).sum(), "of", len(f))
    o = json.load(open(os.path.join(L.OUT, "today.json"))); n = json.load(open(os.path.join(L.OUT, "profile.json"))); o.update(id="grey_garden_gentle", note="The calm garden as open, gentle sand, in plain grey. Built by tools/blockout/garden_gentle_level.py; edit that, not this."); o["ground"]["file"] = "ground_gentle.b64"; o["shapes"] += [q for q in n["shapes"] if str(q[1].get("file", "")).startswith("wave")]
    open(os.path.join(L.OUT, "ground_gentle.b64"), "w").write(base64.b64encode(np.round(low * 100).astype("<i2").tobytes()).decode()); json.dump(o, open(os.path.join(L.OUT, "gentle.json"), "w"), separators=(",", ":"))
    m = (L.XX > -35) & (L.XX < 45) & (L.YY > -62) & (L.YY < 35) & (K > 0)
    for t, Z in (("today", d["Z0"]), ("gentle", Zn)): s = np.degrees(np.arctan(np.hypot(*np.gradient(Z, L.C))))[m]; print("%s: open sand, steepness middle %.0f, one tenth over %.0f, steepest %.0f degrees; heights %.1f to %.1f" % (t, *np.percentile(s, [50, 90, 100]), Z[m].min(), Z[m].max()))
    np.savez_compressed("/tmp/ao_garden_gentle.npz", Z=Zn, s=(Zn[..., None] - L.Zs).astype("f4"), K=K)

if __name__ == "__main__": main()
