"""The sand at the Coral Trees' gate in fine grain (25 Dec 2026): banked against the Sisters' roots and rippled as in the picture forest_gate.jpg, laid over the level's 1 m ground ("sheets" in blockout_level.gd).
Run once per layout, after forest_cliffs.py; then coral_trees_bake.gd on <raw out>:  gate_sand.py <forest_gate_pack folder> <raw out>"""
import base64, json, os, sys
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates, minimum_filter
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from canyons_level import raw
PACK, RAW = sys.argv[1:3]; os.makedirs(RAW, exist_ok=True); D = os.path.join(HERE, "..", "..", "sandboxes", "coral_trees")
X0, X1, Y0, Y1, DOWN, UNDER, SOFT = 26., 45., 0., 17.5, 22.5, .06, 1.2      # the sheet's edges; the picture's zero lies DOWN under the water; how far the 1 m ground sinks below it, m; its rim runs into the ground over SOFT m
f = os.path.join(D, "profile.json"); P = json.load(open(f)); g = P["ground"]; b = os.path.join(D, "ground.b64")
if "sheets" in g: sys.exit("the sheet lies there already: take ground.b64 and profile.json as they were before it")
G = np.frombuffer(base64.b64decode(open(b).read()), "<i2").reshape(g["ny"], g["nx"]) / 100.0
s = np.load(os.path.join(PACK, "sand_heights.npz")); i, j = (s["x"] >= X0) & (s["x"] <= X1), (s["y"] >= Y0) & (s["y"] <= Y1); X, Y = np.meshgrid(s["x"][i], s["y"][j], indexing="ij"); c = float(s["x"][1] - s["x"][0])
H = map_coordinates(G, [(Y - g["y0"]) / g["cell"], (X - g["x0"]) / g["cell"]], order=1)
e = np.clip(np.minimum.reduce([X - X0, X1 - X, Y - Y0, Y1 - Y]) / SOFT, 0, 1); e = e * e * (3 - 2 * e)
Z = H + np.clip(s["z"][np.ix_(i, j)] - DOWN - H, -.15, .40) * e - .04 * (1 - e)      # (over .4 m the level has changed since the picture)
dx, dy = np.gradient(Z, c); N = np.dstack([-dx, -dy, np.ones_like(Z)]); N /= np.linalg.norm(N, axis=2, keepdims=True)
def out(k, name):
    q = Z[::k, ::k]; n, m = q.shape; u, v = [t.ravel() for t in np.meshgrid(np.arange(n - 1), np.arange(m - 1), indexing="ij")]; p = u * m + v
    raw(os.path.join(RAW, name), np.c_[X[::k, ::k].ravel(), Y[::k, ::k].ravel(), q.ravel()], N[::k, ::k].reshape(-1, 3), np.ones((q.size, 4)), np.r_[np.c_[p, p + m, p + 1], np.c_[p + m, p + m + 1, p + 1]]); return 2 * len(p)
print(out(1, "gatesand.raw"), "triangles,", out(3, "gatesand_col.raw"), "solid")
low = minimum_filter(Z, int(2 / c)); y, x = np.mgrid[0:g["ny"], 0:g["nx"]]; x = x * g["cell"] + g["x0"]; y = y * g["cell"] + g["y0"]; on = (x > X0 + .8) & (x < X1 - .8) & (y > Y0 + .8) & (y < Y1 - .8)
G[on] = np.minimum(G[on], map_coordinates(low, [(x[on] - X0) / c, (y[on] - Y0) / c], order=0, mode="nearest")) - UNDER
open(b, "w").write(base64.b64encode(np.round(G * 100).astype("<i2").tobytes()).decode()); g["sheets"] = [P["forest"]["dir"] + "/gatesand"]; json.dump(P, open(f, "w"), separators=(",", ":"))
