"""Ages 0.1.0 (reef thread, 25 Dec 2026): a small bush is a YOUNG one with a few stems and a large bush an OLD one with many, their arms equally thick; until now both were one shape shrunk or blown up.
Reads a garden_scene.json and gives every teal and rose bush seat the age its width asks for: under YOUNG m wide y1..y4, over OLD m wide o1..o8, else the worn bush w1..w8. The seat keeps its place, its turn and its
width; only the number that scales the file changes. Which of an age's shapes stands where: the one whose nearest twin is farthest, largest seats first.
  python3 tools/reef/ages.py garden_scene.json out.json v226"""
import json, re, sys
import numpy as np

WIDE = {"w": .62, "y": .33, "o": .91}      # m at scale 1
YOUNG, OLD = .38, .78
TRIS = {"w": [12000, 4000, 1680, 588, 195], "y": [4000, 1500, 640, 230, 96], "o": [24000, 9000, 3700, 1300, 400]}
START = [0, 1.96, 4.9, 12.24, 17.14]      # m where each level begins, for a coral as wide as the worn bush
PATH = "assets/world/lagoon_keyframe/style_nemo/kf_kit_bush_%s_%s_%s.glb"


def main(src, out, ver):
    d = json.load(open(src)); rest = []; seats = {"teal": [], "rose": []}; extra = None
    for t in d["things"]:
        m = re.search(r"kf_kit_bush_(teal|rose)_w\d_v\d+\.glb$", t.get("file") or "")
        if not m: rest.append(t); continue
        many = [k for k, v in t.items() if isinstance(v, list) and len(v) == len(t["places"]) and k not in ("places", "triangles", "start_m_at_scale_1")]
        for i, p in enumerate(t["places"]): seats[m[1]].append((np.array(p, float).reshape(3, 4), {k: t[k][i] for k in many}, t))
    for dye, all_ in seats.items():
        stand = {}; count = {}
        for M, own, t in sorted(all_, key=lambda s: -np.linalg.norm(s[0][:, 0])):
            s = np.linalg.norm(M[:, 0])
            if s < 1e-6: continue      # taken out by the garden's lead
            w = s * WIDE["w"]; age = "y" if w < YOUNG else "o" if w > OLD else "w"; M = M.copy(); M[:, :3] *= WIDE["w"] / WIDE[age]; at = M[:, 3]
            names = [age + str(k) for k in range(1, 5 if age == "y" else 9)]; far = [min([np.linalg.norm(at - q[0][:, 3]) for q in stand.get(n, [])] or [99]) for n in names]; best = max(far)
            n = min((n for n, f in zip(names, far) if f >= .98 * best), key=lambda n: len(stand.get(n, []))); stand.setdefault(n, []).append((M, own, t)); count[age] = count.get(age, 0) + 1
        for n, L in sorted(stand.items()):
            t = {k: v for k, v in L[0][2].items() if k not in L[0][1]}; f = WIDE[n[0]] / WIDE["w"]
            t.update(name="bush_%s_%s" % (dye, n), n=len(L), file=PATH % (dye, n, ver), triangles=TRIS[n[0]], start_m_at_scale_1=[round(x * f, 2) for x in START], places=[[round(x, 4) for x in M.ravel()] for M, _, _ in L]); t.pop("fit", None)
            for k in L[0][1]: t[k] = [o[k] for _, o, _ in L]
            rest.append(t)
        print(dye, count, "scales now", {a: np.round(np.percentile([np.linalg.norm(q[0][:, 0]) for n, L in stand.items() if n[0] == a for q in L], [0, 50, 100]), 2).tolist() for a in count})
    d["things"] = rest; json.dump(d, open(out, "w"), separators=(",", ":"))


if __name__ == "__main__": main(*sys.argv[1:4])
