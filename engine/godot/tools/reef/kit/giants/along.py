"""along.py 0.1.0 (giant tree thread, 27 Dec 2026): what lives on a giant goes along when her wood was moved a little after it had settled (sisters.py: `ease`, `lay_again`).
Plants and small corals are picked by chance off her skin: picked again, all of them would stand elsewhere, and with them the homes. So they stay the same ones, and each keeps its height over the wood it stands on.
usage: along.py <old looks.npz> <new looks.npz> <new sisters.npz> <old raw folder> <new raw folder> <old profile.json> <new profile.json> <old set> <new set> [name]"""
import sys, os, json, math, shutil
import numpy as np
from scipy.spatial import cKDTree
from grow import carried

def main():
    old, new, z, raw0, raw1, p0, p1, set0, set1 = sys.argv[1:10]; name = sys.argv[10] if len(sys.argv) > 10 else "sisters"; A, B, z = np.load(old), np.load(new), np.load(z); moved = {0: (z["eX"], z["er"], z["ed"])} if "eX" in z else {}; ta, tb = cKDTree(A["V"]), cKDTree(B["V"])
    def go(P):      # -> the new places, how far each went
        P = np.asarray(P, float); i = ta.query(P)[1]; h = ((P - A["V"][i]) * A["N"][i]).sum(1); d = carried(moved, A["V"][i].astype(float)); Q = P + d
        for _ in range(3): j = tb.query(Q)[1]; Q = Q + ((h - ((Q - B["V"][j]) * B["N"][j]).sum(1))[:, None]) * B["N"][j]
        near = np.linalg.norm(P - A["V"][i], axis=1) < 1.2; return np.where(near[:, None], Q, P), np.linalg.norm(Q - P, axis=1) * near
    for f in os.listdir(raw0):
        if f.startswith("flora_"): shutil.copy(os.path.join(raw0, f), raw1)
    J = json.load(open(os.path.join(raw0, name + "_flora.json")))
    for kind, rows in J.items():
        at = [r["at"] for r in rows] if kind == "soft" else rows
        if not len(at): continue
        Q, far = go([[r[3], r[7], r[11]] for r in at]); [r.__setitem__(k, round(float(q[m]), 4)) for r, q, f in zip(at, Q, far) if f > .003 for m, k in enumerate((3, 7, 11))]; print(kind, len(at), "moved", int((far > .003).sum()), "furthest %.2f m" % far.max())
    json.dump(J, open(os.path.join(raw1, name + "_flora.json"), "w")); p = json.load(open(p0)); f = p["forest"]; t = next(q for q in f["trees"] if len(q) > 5 and q[5] == name); o, a = np.array(t[1], float), math.radians(t[3]); c, s = math.cos(a), math.sin(a)
    L = np.array([q[1] for q in f["life"]], float) - o; E = np.c_[c * L[:, 0] + s * L[:, 1], L[:, 2], s * L[:, 0] - c * L[:, 1]] / t[2]; on = ta.query(E, distance_upper_bound=.45)[0] < .45; Q, far = go(E); W = np.c_[c * Q[:, 0] + s * Q[:, 2], s * Q[:, 0] - c * Q[:, 2], Q[:, 1]] * t[2] + o
    for q, w, m, e in zip(f["life"], W, on, far):
        if m and e > .003: q[1] = [round(float(v), 2) for v in w]
    print("corals on her", int(on.sum()), "moved", int((on & (far > .003)).sum()), "furthest %.2f m" % far[on].max()); open(p1, "w").write(json.dumps(p, separators=(",", ":")).replace(set0 + "/", set1 + "/"))

if __name__ == "__main__": main()
