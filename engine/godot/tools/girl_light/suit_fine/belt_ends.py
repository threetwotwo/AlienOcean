"""What the two loose ends of her pack's belt lie on (28 Dec 2026): ten places of her jacket under each, and what each of them hangs on, so that the game knows where the cloth is while she bends (girl_model.gd carry_pack).
  belt_ends.py GIRL.glb PACK_0.glb BIND.json      last, after make.py: writes "belt_ends" into BIND.json
What was wrong: the ends knew the jacket as it lies in the made pose. When she arched her back it rose round them and they sank into it, up to twelve millimetres deep."""
import json, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from glb import G
SIDE, TOP, STEP, HOW = .126, .06, .02, 10      # in the pack's own axes, as girl_pack.gd LIE: how far to each side, from this height down in these steps, how many
NU, NV = 8, 6      # the moving cloth's knots round and down each of its nets (suit_cloth.gd)

def places(girl, pack):
    g = G(girl); m = g.mesh("girl_suit_LOD0"); P, I, J = m["POSITION"].astype(float), m["idx"].astype(int), m["JOINTS_0"].astype(int); W = m["WEIGHTS_0"].astype(float); W /= W.sum(1)[:, None]; at, low = m["TEXCOORD_1"].astype(float), m["COLOR_0"][:, 3].astype(float); low = low / (255 if low.max() > 1.5 else 1)
    names = [g.j["nodes"][q]["name"] for q in g.j["skins"][0]["joints"]]; body = next(q for q in G(pack).j["nodes"] if q["name"] == "body"); X = np.array(body.get("matrix", np.eye(4).ravel()), float).reshape(4, 4).T; X[:3, 3] = body.get("translation", X[:3, 3])
    inv = np.linalg.inv(X); Q = P @ inv[:3, :3].T + inv[:3, 3]; T = Q[I]; near = (np.abs(T).max(1) < .3).all(1); I, T = I[near], T[near]; out = []
    for s in (1, -1):
        row = []
        for k in range(HOW):      # straight in from outside: the first cloth that is met
            best = None
            for beside in (-.007, 0, .007):      # the webbing is 14 mm wide and lies on the highest of what is under it
                x = np.array([s * (SIDE + beside), TOP - STEP * k]); a, b, c = T[:, 0, :2], T[:, 1, :2], T[:, 2, :2]; cr = lambda u, v: u[:, 0] * v[:, 1] - u[:, 1] * v[:, 0]; d = cr(b - a, c - a); d = np.where(np.abs(d) < 1e-12, 1e-12, d); w = np.stack([cr(b - x, c - x), cr(c - x, a - x), cr(a - x, b - x)], 1) / d[:, None]
                hit = (w >= -1e-9).all(1); z = np.where(hit, (w * T[:, :, 2]).sum(1), -9); i = int(z.argmax()); assert hit[i], (s, k)
                if best is None or z[i] > best[0]: best = z[i], I[i], w[i]
            _, v, f = best; D = np.zeros(len(names)); [np.add.at(D, J[q], W[q] * h) for q, h in zip(v, f)]; j = np.argsort(-D)[:4]; j = j[D[j] > .01]
            K = np.zeros(5 * NU * NV)
            for q, h in zip(v, f):      # as look/girl_light.gdshader lays the cloth: sixteen knots round the point
                sh = int(at[q, 0]); u, r = at[q, 0] % 1 * NU, np.clip(at[q, 1], 0, 1) * NV - .5; iu, ir = int(np.floor(u)), int(np.floor(r)); bs = lambda t: np.array([(1 - t) ** 3, 4 - 6 * t * t + 3 * t ** 3, 4 - 6 * (1 - t) ** 2 + 3 * (1 - t) ** 3, t ** 3]) / 6; wu, wr = bs(u - iu), bs(r - ir)
                for y in range(4):
                    for e in range(4): K[(sh * NV + min(max(ir + y - 1, 0), NV - 1)) * NU + (iu + e - 1) % NU] += wr[y] * wu[e] * low[q] * h
            n = np.nonzero(K > .006)[0]; p = P[v].T @ f; row.append(dict(p=np.round(p, 5).tolist(), b=[names[q] for q in j], w=np.round(D[j] / D[j].sum(), 4).tolist(), k=n.tolist(), kw=np.round(K[n], 4).tolist()))
        out.append(row); print("belt end", "+-"[s < 0], "x lies", [round(float(inv[2, :3] @ np.array(q["p"]) + inv[2, 3]), 4) for q in row])
    return out

if __name__ == "__main__":
    b = json.load(open(sys.argv[3])); b["belt_ends"] = places(sys.argv[1], sys.argv[2]); json.dump(b, open(sys.argv[3], "w"), separators=(",", ":"))
