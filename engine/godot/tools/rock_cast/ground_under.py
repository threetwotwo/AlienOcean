#!/usr/bin/env python3
"""Lowers a level's bare height grid where a cast stone stands on it, so that the map's own cliff (one metre a cell, a saw's teeth at its rim) no longer looks out of the stone.
Usage: ground_under.py <place file with "stones"> <ground .b64> <x0> <y0> <nx> <folder of the pieces' .glb>   Writes the ground in place; running it again changes nothing."""
import sys, json, struct, base64, os
import numpy as np
from scipy.ndimage import binary_dilation, median_filter
COVER = 1.2      # m of stone over the ground that is left inside it
LOW = 5.0        # m under the stone's top: a cell at its edge, where the stone falls away, goes down to the ground beside it

def verts(path):      # x east, y north, z up, as the place files have it
    b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); B = b[28 + n:]; out = []
    for m in j["meshes"]:
        for p in m["primitives"]:
            a = j["accessors"][p["attributes"]["POSITION"]]; v = j["bufferViews"][a["bufferView"]]
            out.append(np.ndarray((a["count"], 3), "<f4", B, v.get("byteOffset", 0) + a.get("byteOffset", 0), (v.get("byteStride", 12), 4)).copy())
    V = np.vstack(out); return np.c_[V[:, 0], -V[:, 2], V[:, 1]]

def main():
    place, ground, x0, y0, nx, folder = sys.argv[1:7]; x0, y0, nx = int(x0), int(y0), int(nx)
    g = np.frombuffer(base64.b64decode(open(ground).read()), "<i2").reshape(-1, nx).astype(float) / 100; old = g.copy()
    for s in json.load(open(place))["stones"]:
        M = np.array(s["at"]).reshape(3, 4); P = verts(os.path.join(folder, s["piece"] + ".glb")) @ M[:, :3].T + M[:, 3]; top = np.full(g.shape, -99.0)
        i, j = np.round(P[:, 0] - x0).astype(int), np.round(P[:, 1] - y0).astype(int); ok = (i >= 0) & (i < nx) & (j >= 0) & (j < g.shape[0]); np.maximum.at(top, (j[ok], i[ok]), P[ok, 2])
        in_ = top > -90; high = top > P[:, 2].max() - LOW
        g[high] = np.minimum(g[high], top[high] - COVER)
        for y, x in zip(*np.nonzero(in_ & ~high & (old > top - COVER))):      # at the edge: as low as the lowest ground two cells round it
            a = old[max(0, y - 2):y + 3, max(0, x - 2):x + 3]; g[y, x] = min(g[y, x], max(a.min(), P[:, 2].min()))
        near = binary_dilation(in_, iterations=3)
        for _ in range(4): m = median_filter(g, 5); g = np.where(near & (g > m + 1.0), m, g)      # a cell just outside that now stands alone would be a spike
    g[old < -300] = old[old < -300]; print("%d cells lowered, by %.1f m at most" % ((g < old - .005).sum(), (old - g).max()))
    open(ground, "w").write(base64.b64encode(np.round(g * 100).astype("<i2").tobytes()).decode())
if __name__ == "__main__": main()
