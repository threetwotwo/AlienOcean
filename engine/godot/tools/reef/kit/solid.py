#!/usr/bin/env python3
"""solid.py: gives a finished coral file what a swimmer bumps into, one or two closed blocks, and leaves its drawn part as it is, byte for byte.
A bush is cut once by the plane that leaves the least empty water inside the two blocks; one block is enough when the cut saves under 8 %.
Usage: python3 solid.py OUT_DIR FILE.glb ...     Prints per file: blocks, corners, how far the coral stands out of them, how far an empty block face is from the coral."""
import json, os, struct, sys
import numpy as np
from scipy.spatial import ConvexHull, cKDTree

DIRS = np.array([(x, y, z) for x in (-1, 0, 1) for y in (-1, 0, 1) for z in (-1, 0, 1) if x or y or z], float); DIRS /= np.linalg.norm(DIRS, axis=1)[:, None]


def load(path):
    b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); return j, b[28 + n:]


def verts(j, B):
    a = j["accessors"][j["meshes"][0]["primitives"][0]["attributes"]["POSITION"]]; v = j["bufferViews"][a["bufferView"]]; o = v.get("byteOffset", 0) + a.get("byteOffset", 0)
    assert v.get("byteStride", 12) == 12; return np.frombuffer(B, "<f4", a["count"] * 3, o).reshape(-1, 3).astype(float)


def block(P):           # few corners: the coral's outermost points in 26 directions
    Q = P[np.unique((P @ DIRS.T).argmax(0))]; h = ConvexHull(Q); F = h.simplices.copy(); n = np.cross(Q[F[:, 1]] - Q[F[:, 0]], Q[F[:, 2]] - Q[F[:, 0]]); flip = (n * h.equations[:, :3]).sum(1) < 0; F[flip] = F[flip][:, ::-1]; return Q, F, h


def blocks(P):
    one = block(P); best = (one[2].volume, [one])
    for d in DIRS[13:]:
        s = P @ d
        for q in np.linspace(.15, .85, 15):
            t = np.quantile(s, q); a, b = P[s <= t], P[s > t]
            try: A, C = block(a), block(b)
            except Exception: continue
            vol = A[2].volume + C[2].volume
            if vol < best[0]: best = (vol, [A, C])
    return best[1] if best[0] < .92 * one[2].volume else [one]


def add(j, B, name, bl):
    B = bytearray(B[:j["buffers"][0]["byteLength"]])
    def put(a, t, ct, target, mm=False):
        B.extend(b"\0" * (-len(B) % 4)); j["bufferViews"].append({"buffer": 0, "byteOffset": len(B), "byteLength": a.nbytes, "target": target}); B.extend(a.tobytes())
        d = {"bufferView": len(j["bufferViews"]) - 1, "componentType": ct, "count": a.size // (3 if t == "VEC3" else 1), "type": t}
        if mm: d["min"], d["max"] = a.min(0).tolist(), a.max(0).tolist()
        j["accessors"].append(d); return len(j["accessors"]) - 1
    for k, (Q, F, _) in enumerate(bl):
        N = Q - Q.mean(0); N /= np.linalg.norm(N, axis=1)[:, None]; nm = "%s_COL_%d" % (name, k)
        j["meshes"].append({"name": nm, "primitives": [{"attributes": {"POSITION": put(Q.astype("<f4"), "VEC3", 5126, 34962, True), "NORMAL": put(N.astype("<f4"), "VEC3", 5126, 34962)}, "indices": put(F.astype("<u4").ravel(), "SCALAR", 5125, 34963)}]})
        j["nodes"].append({"mesh": len(j["meshes"]) - 1, "name": nm}); j["scenes"][0]["nodes"].append(len(j["nodes"]) - 1)
    B.extend(b"\0" * (-len(B) % 4)); j["buffers"][0]["byteLength"] = len(B); t = json.dumps(j).encode(); t += b" " * (-len(t) % 4)
    return struct.pack("<III", 0x46546C67, 2, 28 + len(t) + len(B)) + struct.pack("<II", len(t), 0x4E4F534A) + t + struct.pack("<II", len(B), 0x004E4942) + bytes(B)


if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True); rng = np.random.default_rng(1)
    for f in sys.argv[2:]:
        j, B = load(f); name = os.path.basename(f)[:-4]; assert len(j["nodes"]) == 1, name + " has blocks already"
        P = verts(j, B); bl = blocks(P); up = P[P[:, 1] > 0]
        stick = np.min([(up @ h.equations[:, :3].T + h.equations[:, 3]).max(1) for _, _, h in bl], 0).clip(0)
        S = []
        for Q, F, _ in bl:
            a = np.linalg.norm(np.cross(Q[F[:, 1]] - Q[F[:, 0]], Q[F[:, 2]] - Q[F[:, 0]]), axis=1); i = rng.choice(len(F), 4000, p=a / a.sum()); r = np.sort(rng.random((4000, 2)), 1); w = np.c_[r[:, 0], r[:, 1] - r[:, 0], 1 - r[:, 1]]; S.append((Q[F[i]] * w[:, :, None]).sum(1))
        S = np.concatenate(S); S = S[S[:, 1] > 0]; gap = cKDTree(P).query(S)[0]
        open(os.path.join(out, name + ".glb"), "wb").write(add(j, B, name, bl))
        print("%-26s blocks %d corners %-8s coral out of them: worst %.1f cm, 99 %% %.1f cm; empty face to coral: 95 %% %.1f cm, worst %.1f cm" % (name, len(bl), "+".join(str(len(b[0])) for b in bl), stick.max() * 100, np.quantile(stick, .99) * 100, np.quantile(gap, .95) * 100, gap.max() * 100))
