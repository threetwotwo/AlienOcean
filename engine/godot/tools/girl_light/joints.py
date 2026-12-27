"""How every joint of the drawn girl moves (dumps of tools/girl_joint_dump.gd): how far it turns about each axis, how fast, and where it jumps.

    python3 joints.py a.bin b.bin ...            each file's worst jumps, then the furthest turns of every joint over all files
    python3 joints.py --table out.json *.bin     also writes the furthest turns (for the cloth's pose test)
    python3 joints.py --rank 40 dir/*.skel.json  the worst jumps over every row of the body tests, worst first (BS_SKEL_DUMP=dir tests/test_body_stress.gd: currents, bumps, rides, seats, stairs, all of them)

Turns are against the parent bone, 0 = the made pose, axes of the made pose (x her right, y up, z her back): what is left once the turn about the bone's own length is taken away, and
that turn. A jump is a tick's turn that stands out of the ones just before and after it."""
import json, struct, sys
import numpy as np

UP = {"spine_01": "pelvis", "spine_02": "spine_01", "spine_03": "spine_02", "neck_lower": "spine_03", "neck_upper": "neck_lower", "head": "neck_upper"}
for s in "lr":
    UP.update({"clavicle_" + s: "spine_03", "upperarm_" + s: "clavicle_" + s, "lowerarm_" + s: "upperarm_" + s, "hand_" + s: "lowerarm_" + s, "thigh_" + s: "pelvis", "calf_" + s: "thigh_" + s, "foot_" + s: "calf_" + s, "ball_" + s: "foot_" + s})
NEXT = {"upperarm": "lowerarm", "lowerarm": "hand", "thigh": "calf", "calf": "foot", "clavicle": "upperarm", "foot": "ball"}


def load(f):
    b = open(f, "rb").read()
    n = struct.unpack("<I", b[:4])[0]
    h = json.loads(b[4 : 4 + n])
    k = len(h["bones"])
    a = np.frombuffer(b[4 + n :], "<f4")
    a = a[: len(a) // (2 + 12 * k) * (2 + 12 * k)].reshape(-1, 2 + 12 * k).astype(float)
    M = a[:, 2:].reshape(-1, k, 4, 3)
    return h, a[:, 0], {b: ortho(np.swapaxes(M[:, i, :3], 1, 2)) for i, b in enumerate(h["bones"]) if b in UP or b == "pelvis"}


def load_row(f):
    """a body test's own dump: the rig's bones, before the suit's room. Turns are against its first tick, so only jumps are read from it"""
    d = json.load(open(f))
    a = np.array(d["rows"], float)
    M = a[:, 1:].reshape(len(a), -1, 4, 3)
    h = {"bones": d["bones"], "case": d["case"], "rest": {b: np.concatenate([M[0, i, 1:], M[0, i, :1]]).ravel() for i, b in enumerate(d["bones"])}}
    return h, a[:, 0], {b: ortho(np.swapaxes(M[:, i, 1:], 1, 2)) for i, b in enumerate(d["bones"]) if b in UP or b == "pelvis"}


def rank(files, n):
    rows = []
    for f in files:
        h, t, B = load_row(f)
        if len(t) < 5:
            continue
        dt = float(np.median(np.diff(t)))
        for b, _, _, J, _ in joints(h, B):
            d = log(np.swapaxes(J[:-1], 1, 2) @ J[1:])
            odd = np.degrees(np.linalg.norm(d[1:-1] - (d[:-2] + d[2:]) / 2, axis=1))
            i = int(np.argmax(odd))
            rows.append((odd[i], b, t[i + 1], np.degrees(np.linalg.norm(d[i + 1])) / dt, h["case"]))
    rows.sort(reverse=True)
    for o, b, at, v, c in rows[:n]:
        print("%5.1f deg  %-11s %6.2f s  %5d deg/s  %s" % (o, b, at, v, c[:70]))


def ortho(B):
    u, _, v = np.linalg.svd(B)
    return u @ v


def log(R):
    a = np.arccos(np.clip((np.einsum("...ii", R) - 1) / 2, -1, 1))
    v = np.stack([R[..., 2, 1] - R[..., 1, 2], R[..., 0, 2] - R[..., 2, 0], R[..., 1, 0] - R[..., 0, 1]], -1)
    n = np.linalg.norm(v, axis=-1, keepdims=True)
    return np.where(n > 1e-9, v / np.maximum(n, 1e-9), 0) * a[..., None]


def split(q, along):
    """turn vectors -> the turn about the bone's length, and what is left, deg"""
    a = np.linalg.norm(q, axis=1)
    w, v = np.cos(a / 2), q * np.where(a > 1e-9, np.sin(a / 2) / np.maximum(a, 1e-9), 0.5)[:, None]
    t = 2 * np.arctan2(v @ along, w)
    t = (t + np.pi) % (2 * np.pi) - np.pi
    c, z = np.cos(t / 2), -np.sin(t / 2)[:, None] * along
    s, sw = w[:, None] * z + c[:, None] * v + np.cross(v, z), w * c - (v * z).sum(1)
    s *= np.where(sw < 0, -1, 1)[:, None]
    n = np.linalg.norm(s, axis=1)
    return np.degrees(t), np.degrees(s / np.maximum(n, 1e-9)[:, None] * (2 * np.arctan2(n, np.abs(sw)))[:, None])


def joints(h, B):
    R0 = {b: ortho(np.array(v, float).reshape(4, 3)[:3].T) for b, v in h["rest"].items() if b in B}
    P0 = {b: np.array(v, float).reshape(4, 3)[3] for b, v in h["rest"].items()}
    W = {b: B[b] @ R0[b].T for b in B}
    for b, p in UP.items():
        while p not in B:
            p = UP[p]
        if b in B:
            nm, s = (b[:-2], b[-1]) if b[-2:] in ("_l", "_r") else (b, "")
            al = P0[NEXT[nm] + "_" + s] - P0[b] if nm in NEXT else np.array([0, 1.0, 0])
            yield b, nm, s, np.swapaxes(W[p], 1, 2) @ W[b], al / np.linalg.norm(al)


def main(files, table):
    reach = {}
    for f in files:
        h, t, B = load(f)
        dt, rows = float(np.median(np.diff(t))), []
        for b, nm, s, J, al in joints(h, B):
            q = log(J)
            tw, sw = split(q, al)
            g = -1 if s == "l" else 1  # both sides as the right one
            reach.setdefault(nm, []).append((f, t, np.stack([sw[:, 0], g * sw[:, 1], g * sw[:, 2], g * tw, np.degrees(np.linalg.norm(q, axis=1))], 1), b))
            d = log(np.swapaxes(J[:-1], 1, 2) @ J[1:])
            v, odd = np.degrees(np.linalg.norm(d, axis=1)) / dt, np.degrees(np.linalg.norm(d[1:-1] - (d[:-2] + d[2:]) / 2, axis=1))
            rows += [(odd[i], b, t[i + 1], v[i + 1]) for i in np.argsort(-odd)[:40]]
        rows.sort(reverse=True)
        out, seen = [], []
        for o, b, at, v in rows:
            if len(out) < 8 and not any(b == q[0] and abs(at - q[1]) < 0.2 for q in seen):
                seen.append((b, at))
                out.append("%s %.2f s: %.1f deg out of line in one tick (%d deg/s)" % (b, at, o, v))
        print(f.split("/")[-1], "\n   " + "\n   ".join(out))
    T = {}
    print("%-11s %14s %14s %14s %14s %7s" % ("deg", "about x", "about y", "about z", "own length", "whole"))
    for nm, e in reach.items():
        A = np.concatenate([q[2] for q in e])
        lo, hi = np.percentile(A, 0.05, axis=0), np.percentile(A, 99.95, axis=0)
        f, t, a, b = max(e, key=lambda q: q[2][:, 4].max())
        T[nm] = dict(low=lo[:4].round(1).tolist(), high=hi[:4].round(1).tolist(), whole=round(float(hi[4]), 1), at="%s %s %.2f s" % (f.split("/")[-1], b, t[a[:, 4].argmax()]))
        print("%-11s" % nm, *["%6.0f..%5.0f  " % (lo[k], hi[k]) for k in range(4)], "%5.0f" % hi[4], " most in", T[nm]["at"])
    if table:
        json.dump(T, open(table, "w"), indent=1)


if __name__ == "__main__":
    a = sys.argv[1:]
    t = a.pop(a.index("--table") + 1) if "--table" in a else None
    if "--rank" in a:
        n = int(a.pop(a.index("--rank") + 1))
        rank([q for q in a if q != "--rank"], n)
        sys.exit()
    main([q for q in a if q != "--table"], t)
