"""Own shape, checked (reef thread, 25 Dec 2026): how far look/coral_own.gdshaderinc moves a coral's points, so that its solid blocks, which do not bend, still fit. The same sums as the shader, in numpy.
  python3 tools/reef/own_shape.py [own_k] file.glb ...      each file at 40 seats, 0.4 m high: PASS when no foot moves and no point moves more than LIMIT of the height at own_k 1"""
import json, struct, sys
import numpy as np

LIMIT = 0.15


def points(path):
    b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); B = b[28 + n:]
    a = j["accessors"][next(m for m in j["meshes"] if "_COL" not in m.get("name", ""))["primitives"][0]["attributes"]["POSITION"]]; v = j["bufferViews"][a["bufferView"]]
    return np.frombuffer(B, "<f4", a["count"] * 3, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, 3).astype(float)


def seed(at):
    p = np.modf(at * [0.7313, 0.6137, 0.8719] + [0.137, 0.713, 0.391])[0] % 1; p = p + p @ (p[[1, 2, 0]] + 19.19); return ((p[[0, 0, 1]] + p[[1, 2, 2]]) * p[[2, 1, 0]]) % 1


def bent(q, at, k=1.0):
    h, g = seed(at), seed(at[[2, 0, 1]] + 7.7); t = q[:, [1, 2, 0]] * 3 + 2 * np.pi * h; z = 1 + 0.055 * k * (2 * g[0] - 1) * np.array([-0.7, 1, -0.7])
    return q * z + 0.07 * k * np.maximum(q[:, 1:2], 0) * np.sin(t) * [1, 0.45, 1]


if __name__ == "__main__":
    a = sys.argv[1:]; k = float(a.pop(0)) if not a[0].endswith(".glb") else 1.0; rng = np.random.default_rng(1); bad = 0
    for f in a:
        v = points(f); r = np.linalg.norm(np.abs(v).max(0)); q = v / r; tall = q[:, 1].max(); far, mid, foot = 0, [], 0
        for _ in range(40):
            d = np.linalg.norm(bent(q, rng.uniform(-40, 40, 3), k) - q, axis=1); far = max(far, d.max() / tall); mid.append(np.median(d[q[:, 1] > 0.7 * tall]) / tall)
            low = (np.abs(q[:, 1]) < 0.02) & (np.linalg.norm(q[:, [0, 2]], axis=1) < 0.1); foot = max(foot, d[low].max() / tall if low.any() else 0)
        ok = foot < 0.01 and far <= LIMIT * max(k, 1); bad += not ok
        print("%s %-34s a 40 cm coral: tips move %.1f cm (middle), %.1f cm at most; foot %.2f cm" % ("PASS" if ok else "FAIL", f.split("/")[-1], 40 * np.mean(mid), 40 * far, 40 * foot))
    sys.exit(bad > 0)
