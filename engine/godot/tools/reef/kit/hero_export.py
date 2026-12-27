#!/usr/bin/env python3
"""hero_export.py 0.5.0 (hero corals thread, 24 Dec 2026; big corals 27 Dec: a plate gets 64,000 even-sided triangles, thin_sheet.py, for it stands at up to 2.4 times its size): a hero coral (hero_staghorn.py, hero_table.py, hero_fan.py, hero_pillar.py, hero_plate.py) -> game piece: <name>.glb (skin of 12,000 triangles with the far tubes as shading, collision hulls
that leave the open crown open) + <name>_near.glb (the tubes as real shapes, drawn inside 2.1 m). Measured before it is written; a failed row stops it.
A name that starts with hero_ is for the reef grower: its vertex alpha is the place on the paint ramp (0 foot and heart, .5 living skin, 1 growing end; look/coral_tones.gdshaderinc), so one shape
wears any tone. The kf_ pieces keep their own paint and alpha 1 (a kf_fan's alpha means membrane, seabed_surface.gdshader).
usage: hero_export.py <out dir> <[table_|fan_|pillar_|plate_|dome_|brain_]shape_way> <name> [size]      size = multiply the colony (a young one is grown, not shrunk: keep it within 0.7 .. 1.6 as drawn)
"""
import json, os, sys
import numpy as np, fast_simplification
from scipy.cluster.vq import kmeans2
from scipy.spatial import cKDTree, ConvexHull
from scipy import ndimage
import coral_kit as K, kit_export as X, hero_staghorn as H, hero_table as HT, hero_fan as HF, hero_pillar as HP, hero_plate as HL, hero_dome as HD, hero_brain as HB, coral_wear as CW, thin_sheet as TS

def crown(V, n=8):      # the outline from n sides: share of its hull that is open water, width over height
    out = []
    for a in np.arange(n) * np.pi / n:
        P = np.c_[V[:, 0] * np.cos(a) + V[:, 2] * np.sin(a), V[:, 1]][V[:, 1] > 0]; q = ((P - P.min(0)) * 250).astype(int) + 2; M = np.zeros(q.max(0)[::-1] + 4, bool); M[q[:, 1], q[:, 0]] = 1; M = ndimage.binary_closing(M); lab, m = ndimage.label(~M); small = np.flatnonzero(ndimage.sum(~M, lab, range(1, m + 1)) < 4) + 1; M |= np.isin(lab, small)
        w = np.ptp(P, axis=0); out.append((1 - M.sum() / ConvexHull(np.argwhere(M)).volume, w[0] / w[1]))
    return np.array(out)

def hulls(V, k=12):      # one convex hull per bundle of arms: a fish may enter the crown, the girl can't swim through it
    c, l = kmeans2(V.astype(float), k, seed=4, minit="++"); out = []
    for j in range(k):
        if (l == j).sum() > 30: h = ConvexHull(V[l == j]); i = h.vertices; m = np.full((l == j).sum(), -1); m[i] = np.arange(len(i)); v = V[l == j][i]; f = m[h.simplices]; b = v.mean(0); s = (np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]) * (v[f[:, 0]] - b)).sum(1) < 0; f[s] = f[s][:, ::-1]; out.append((v, f))
    return out

def octa(n):
    n = n / abs(n).sum(1)[:, None]; w = np.where(n[:, 2:] < 0, (1 - abs(n[:, 1::-1])) * np.where(n[:, :2] >= 0, 1, -1), n[:, :2]); return w

if __name__ == "__main__":
    out, sw, name = sys.argv[1:4]; size = float(sys.argv[4]) if len(sys.argv) > 4 else 1.0; os.makedirs(out, exist_ok=True); table = sw.startswith("table_"); fan = sw.startswith("fan_"); pil = sw.startswith("pillar_"); pla = sw.startswith("plate_"); bra = sw.startswith("brain_"); dom = bra or sw.startswith("dome_"); B = HB if bra else HD if dom else HL if pla else HP if pil else HT if table else HF if fan else H; z = B.build(*sw.split("_")[table or fan or pil or pla or dom:]); TRIS = HP.TRIS[sw.split("_")[1]] if pil else (64000 if name.startswith("kf_") else 24000 if "." in sw else 14000) if pla else 22000 if table else 64000 if "tall" in sw else 46000 if "big" in sw else 16000 if fan else 12000; key = lambda k: sw.split("_")[k].split(".")[0]; V, F, N, C = z["V"], z["F"], z["N"], z["C"]; ramp = name.startswith("hero_"); z = CW.for_grower(z, B.build.seat) if ramp and "." in sw else z; C = z["C"]; C = np.c_[C, z["ramp"]] if ramp else C
    T = cKDTree(V)
    if pla: v, f = TS.even(V, F, N, TRIS, TS.seen(V, F, N)); i = T.query(v, k=3)[1]; n, paint = TS.carry(V, N, C, v, f, T)
    else: v, f = fast_simplification.simplify(V.astype("f4"), F, target_count=TRIS, agg=5)[:2]; i = T.query(v, k=3)[1]; n = N[i].mean(1); n /= np.linalg.norm(n, axis=1)[:, None]; paint = C[i].mean(1)
    w = np.clip(z["sky"][i[:, 0]] * 1.3, 0, 1) * np.clip(v @ B.build.seat / .06 - 1, 0, 1)
    c = crown(V); row = {"tips": B.build.info["heads" if dom else "plates" if pla else "fingers" if table else "joins" if fan else "tips"], "open": c[:, 0].round(2).tolist(), "wide_over_tall": c[:, 1].round(2).tolist(), "size_m": (np.ptp(V, axis=0) * size).round(2).tolist(), "tris": len(f), "near_tris": len(z["cF"]) if "cF" in z else 0,
        "outline_1m5": round(X.overlap(X.shape(V, F, 1.5), X.shape(v.astype(float), f, 1.5)), 3), "form_px_1m5": round(X.form(V, N, v.astype(float), f, 1.5), 2)}
    young = sw.startswith("young"); stout = not (table or fan or pil or pla or dom) and "tip" in H.SHAPES[key(0)]; slope = sw.endswith("_t45");      # on a slope half the water is stone: fewer arms, and the outline is not the level one
    ok = {"tips": row["tips"] >= (20 if young else 45 if slope or stout else 80), "open": (.16 if stout else .20) <= c[:, 0].mean() <= .45, "wide": (slope or (1.0 if stout else 1.25) <= c[:, 1].mean() <= 1.8), "outline_1m5": row["outline_1m5"] >= .94, "near": row["near_tris"] <= 45000}
    if table: ok = {"fingers": row["tips"] >= (200 if "." in sw else 300) * np.pi * HT.SHAPES[key(1)]["R"] ** 2, "wide": slope or 1.8 <= c[:, 1].mean() <= 3.5, "outline_1m5": ok["outline_1m5"]}
    if fan: ok = {"joins": row["tips"] >= 60, "outline_1m5": row["outline_1m5"] >= .90}
    if pil: ok = {"lobes": row["tips"] >= 150, "stands": .5 <= c[:, 1].mean() <= 1.0, "stepped": .10 <= c[:, 0].mean() <= .35, "outline_1m5": row["outline_1m5"] >= .96}      # stepped = the columns end at their own heights, not in one block
    if pla: ok = {"plates": row["tips"] >= 3, "wide": 1.2 <= c[:, 1].mean() <= 2.4, "outline_1m5": row["outline_1m5"] >= .97}
    if dom: ok = {("ridges" if bra else "heads"): 5 <= row["tips"] <= 12 if bra else row["tips"] >= 40, "wide": 1.0 <= c[:, 1].mean() <= 1.9, "outline_1m5": row["outline_1m5"] >= .97}
    if "." in sw and "open" in ok: ok.update(open=c[:, 0].mean() <= .50, tips=row["tips"] >= (45 if stout or young or slope else 60))      # a storm took up to a quarter of the arms and opened the crown
    row["fails"] = [k for k, q in ok.items() if not q]; print("PASS" if all(ok.values()) else "FAIL", name, json.dumps(row))
    X.glb(os.path.join(out, name + ".glb"), name, v * size, f, n, paint, [(a * size, b) for a, b in hulls(V, 4 if dom else 9 if fan or pil else 12)], np.c_[np.full(len(v), .0075 if bra else .014 if dom else .012 if pla else H.CUP_GAP * .9), (0 if fan else .5 if dom else .8 if pla else .55) * w], None if bra else np.c_[np.full(len(v), 2.4 if dom or pla else 1.5), np.zeros(len(v))])
    if "cV" in z: X.glb(os.path.join(out, name + "_near.glb"), name + "_near", z["cV"] * size, z["cF"], z["cN"], np.c_[z["cC"], z["cR"]] if ramp else z["cC"], None, np.c_[-z["cS"][:, 3] * size, np.zeros(len(z["cV"]))], octa(z["cS"][:, :3]))
    json.dump(row, open(os.path.join(out, name + ".json"), "w"), indent=1); sys.exit(not all(ok.values()))
