"""Whole swimmers for the girl: arms, legs and back of one person in one stroke, for engine/godot/core/m04_body/people_swim.gd.

    python3 people_swim.py --ual <AnimationLibrary_Godot_Standard.glb> --cmu <dir of CMU .bvh> --out ../../engine/godot/assets/girl/walk

Each stroke is one closed cycle on her bones, seen as if she stood upright in it: y along her trunk (its mean over the cycle), facing -z. u = 0 where the pull ends, HOLD = the
reach forward she rides on, 1 = the pull's end again; the swimmer's own timing is kept inside the recovery and the pull, only the ride between them is as long as we ask.

Sources: Quaternius, Universal Animation Library (CC0), Swim_Fwd_Loop and Swim_Idle_Loop, animated by hand; CMU Graphics Lab Motion Capture Database
(free, also commercially), subject 125, breaststroke on a bench: the mean of its cleanest strokes."""
import argparse, json, struct
import numpy as np
import people_walk as pw

N = 48
HOLD = (0.42, 0.60)
UAL = {"pelvis": "hips", "spine_01": "spine.001", "spine_02": "spine.002", "spine_03": "spine.003", "neck_lower": "neck", "neck_upper": "neck", "head": "head"}
for s, S in (("l", "L"), ("r", "R")):
    for a, b in (("clavicle", "shoulder"), ("upperarm", "upper_arm"), ("lowerarm", "forearm"), ("hand", "hand"), ("thigh", "thigh"), ("calf", "shin"), ("foot", "foot"), ("ball", "toe")):
        UAL[a + "_" + s] = b + "." + S


def qmat(q):
    x, y, z, w = np.moveaxis(np.asarray(q, float) / np.linalg.norm(q, axis=-1, keepdims=True), -1, 0)
    return np.moveaxis(np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]), [0, 1], [-2, -1])


def from_glb(path, clip, fps=60):
    b = open(path, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    js, raw = json.loads(b[20 : 20 + n]), b[28 + n :]

    def acc(i):
        a = js["accessors"][i]
        v = js["bufferViews"][a["bufferView"]]
        c = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
        return np.frombuffer(raw, "<f4", a["count"] * c, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(a["count"], c).astype(float)

    N_ = js["nodes"]
    up = {c: i for i, q in enumerate(N_) for c in q.get("children", [])}
    an = [a for a in js["animations"] if a["name"] == clip][0]
    end = max(acc(s["input"])[-1, 0] for s in an["samplers"])
    t = np.arange(0, end, 1 / fps)
    ch = {(c["target"]["node"], c["target"]["path"]): an["samplers"][c["sampler"]] for c in an["channels"]}

    def track(i, path, rest):
        s = ch.get((i, path))
        if s is None:
            return np.repeat(np.array(rest, float)[None], len(t), 0)
        k, v = acc(s["input"])[:, 0], acc(s["output"])
        if path == "rotation":
            v = v * np.where(np.cumprod(np.r_[1, np.where((v[1:] * v[:-1]).sum(1) < 0, -1, 1)]) < 0, -1, 1)[:, None]
        return np.stack([np.interp(t, k, v[:, c]) for c in range(v.shape[1])], 1)

    def world(anim):
        P, R, out = {}, {}, {}

        def go(i):
            if i in P:
                return
            q = N_[i]
            tr, ro, sc = q.get("translation", [0, 0, 0]), q.get("rotation", [0, 0, 0, 1]), q.get("scale", [1, 1, 1])
            if anim:
                tr, ro = track(i, "translation", tr), track(i, "rotation", ro)
            else:
                tr, ro = np.array(tr, float)[None], np.array(ro, float)[None]
            M = qmat(ro)
            if i in up:
                go(up[i])
                P[i], R[i] = P[up[i]] + np.einsum("fij,fj->fi", R[up[i]], tr * SC[up[i]]), R[up[i]] @ M
                SC[i] = SC[up[i]] * np.array(sc)
            else:
                P[i], R[i], SC[i] = tr, M, np.array(sc, float)

        SC = {}
        for i in range(len(N_)):
            go(i)
        for k, nm in UAL.items():
            i = [i for i, q in enumerate(N_) if q["name"] == "DEF-" + nm][0]
            out[k] = (P[i], R[i])
        return out

    T = pw.Ry(np.pi)
    r0, a = world(False), world(True)
    return dict(fps=fps, D={k: T @ a[k][1] @ r0[k][1][0].T @ T.T for k in a}, pos={k: a[k][0] @ T.T for k in a}, rest={k: T @ r0[k][0][0] for k in r0})


def on_her(d):
    """the person's turns on her own resting bones: W[bone] turns her rest, and where her joints then are (from her hips)"""
    W, X = {}, {}
    line = {}
    for k in pw.ORD:
        if k not in d["D"]:
            continue
        b, _, s = k.partition("_") if k[-2:] in ("_l", "_r") else (k, "", "")
        nx = pw.AIM.get(b)
        if k in ("foot_l", "foot_r"):
            nx = "ball"
        elif k in ("hand_l", "hand_r"):
            nx = None
        if nx:
            q = nx + "_" + s
            L = pw.between(pw.P0[q] - pw.P0[k], d["rest"][q] - d["rest"][k])
        elif k.startswith(("hand", "ball")):
            L = line[pw.PAR[k]]
        else:
            L = np.eye(3)
        line[k] = L
        W[k] = d["D"][k] @ L
        X[k] = X[pw.PAR[k]] + np.einsum("fij,j->fi", W[pw.PAR[k]], pw.P0[k] - pw.P0[pw.PAR[k]]) if k != "pelvis" else np.zeros((len(W[k]), 3))
    return W, X


def upright(W, X):
    y = pw.n((X["neck_lower"] - X["pelvis"]).mean(0))
    x = (X["thigh_r"] - X["thigh_l"]).mean(0) + (X["upperarm_r"] - X["upperarm_l"]).mean(0)
    x = pw.n(x - y * (x @ y))
    R = np.stack([x, y, np.cross(x, y)])
    return {k: R @ v for k, v in W.items()}, {k: v @ R.T for k, v in X.items()}


def mean_rot(M, axis=0):
    u, _, vt = np.linalg.svd(np.asarray(M).mean(axis))
    return u @ (np.eye(3) * np.array([1, 1, 1])) @ vt


def at(W, f):
    """W at fractional frames of a closed cycle"""
    n = len(W)
    i = np.floor(f).astype(int)
    k = (f - i)[:, None, None]
    M = W[i % n] * (1 - k) + W[(i + 1) % n] * k
    u, _, vt = np.linalg.svd(M)
    return u @ vt


def soft_cycle(W, sd):
    """a closed cycle smoothed over sd frames (hand keys are straight lines between frames, recordings tremble)"""
    n = len(W)
    k = np.exp(-0.5 * (np.minimum(np.arange(n), n - np.arange(n)) / sd) ** 2)
    M = np.fft.irfft(np.fft.rfft(W, axis=0) * np.fft.rfft(k / k.sum())[:, None, None], n, axis=0)
    u, _, vt = np.linalg.svd(M)
    return u @ vt


def events(X):
    """where the pull ends (the wrists furthest back) and where she reaches furthest with straight legs"""
    w = sum(X["hand_" + s] - X["upperarm_" + s] for s in "lr") / 2
    a = sum(X["foot_" + s] - X["thigh_" + s] for s in "lr") / 2
    e = int(w[:, 1].argmin())
    r = pw.n(w)[:, 1] * np.linalg.norm(w, axis=1) - 0.7 * a[:, 1]
    return e, int(r.argmax())


def retime(W, X, hold=HOLD):
    from scipy.interpolate import PchipInterpolator

    n = len(X["pelvis"])
    e, g = events(X)
    g = (g - e) % n
    d = 0.02 * n
    U = np.arange(N) / N
    f = PchipInterpolator([0, hold[0], hold[1], 1], [0, g - d, g + d, n])(U) + e
    print("   pull ends at frame", e, "reach at", g, "of", n)
    return {k: at(W[k], f) for k in W}


def cycles(path, lo=1.0, hi=2.6):
    """a recorded swimmer's strokes: cut where the pull ends, the ones that are like each other averaged"""
    d = pw.from_cmu(path)
    W, X = on_her(d)
    n = len(X["pelvis"])
    a, b = int(n * 0.12), int(n * 0.94)
    W, X = upright({k: v[a:b] for k, v in W.items()}, {k: v[a:b] for k, v in X.items()})
    y = pw.smooth(sum(X["hand_" + s][:, 1] - X["upperarm_" + s][:, 1] for s in "lr") / 2, 4)
    cut = [i for i in range(20, len(y) - 20) if y[i] == y[max(0, i - 30) : i + 31].min()]
    S = [{k: at_open(v[i:j], 96) for k, v in W.items()} for i, j in zip(cut, cut[1:]) if lo * d["fps"] <= j - i <= hi * d["fps"]]
    if not S:
        return None
    dist = np.array([[sum(np.abs(p[k] - q[k]).mean() for k in p) for q in S] for p in S])
    c = dist.mean(1).argmin()
    near = np.argsort(dist[c])[: max(3, len(S) // 2)]
    print("  ", path[-10:], len(S), "strokes of", round(float(np.mean(np.diff(cut))) / d["fps"], 2), "s, kept", len(near), "spread %.3f" % dist[c][near].mean())
    M = {k: np.stack([S[i][k] for i in near]).mean(0) for k in W}
    out = {}
    for k, v in M.items():
        u, _, vt = np.linalg.svd(v)
        out[k] = u @ vt
    return out


def at_open(W, m):
    f = np.linspace(0, len(W), m, endpoint=False)
    i = np.minimum(f.astype(int), len(W) - 1)
    return W[i]


def places(W):
    X = {"pelvis": np.zeros((len(W["pelvis"]), 3))}
    for k in pw.ORD[1:]:
        if k in W:
            X[k] = X[pw.PAR[k]] + np.einsum("fij,j->fi", W[pw.PAR[k]], pw.P0[k] - pw.P0[pw.PAR[k]])
    return X


RAISE = 57.0  # deg: the nearest an upper arm comes to the line past her ear. Measured (suit_room.gd's fields, face 40 to 45 deg up as she looks ahead): from 60 down she is free,
SOFT = 14.0  # at 45 the sleeve stands 15 to 25 mm in ear cup and chin, at 0 60 mm. The swimmer is slim and small headed; her reach is elbows in front, forearms on straight ahead
OUT = np.radians(38)  # an arm that comes near the line goes to the front and this much to its own side
LEGS = 5.0  # deg: each thigh at least this far out: trousers and boots are thick


def her_size(W):
    """the swimmer's stroke inside what her head and her trousers leave free: the upper arm is carried down, the forearm keeps its way"""
    W = dict(W)
    for s, g in (("l", -1.0), ("r", 1.0)):
        rest = pw.n(pw.P0["lowerarm_" + s] - pw.P0["upperarm_" + s])
        C = W["spine_03"]
        a = np.einsum("fji,fj->fi", C, np.einsum("fij,j->fi", W["upperarm_" + s], rest))
        way = np.array([g * np.sin(OUT), 0, -np.cos(OUT)])
        up = np.degrees(np.arccos(np.clip(a[:, 1], -1, 1)))
        near = np.clip((RAISE + 15 - up) / RAISE, 0, 1)
        flat = a * [1, 0, 1] + way * (0.5 * near**2)[:, None]
        flat = pw.n(flat)
        x = up - RAISE
        to = np.radians(RAISE + 0.5 * (x + np.sqrt(x * x + SOFT * SOFT)))
        b = flat * np.sin(to)[:, None] + np.array([0, 1.0, 0]) * np.cos(to)[:, None]
        R = C @ pw.between(a, b) @ np.swapaxes(C, 1, 2)
        W["upperarm_" + s] = R @ W["upperarm_" + s]
        rest = pw.n(pw.P0["calf_" + s] - pw.P0["thigh_" + s])
        P = W["pelvis"]
        a = np.einsum("fji,fj->fi", P, np.einsum("fij,j->fi", W["thigh_" + s], rest))
        o = np.degrees(np.arcsin(np.clip(g * a[:, 0], -1, 1))) - LEGS
        add = np.radians(0.5 * (o + np.sqrt(o * o + 9)) - o)
        c, z = np.cos(add), np.sin(add) * g
        L = np.zeros((len(a), 3, 3))
        L[:, 0, 0], L[:, 0, 1], L[:, 1, 0], L[:, 1, 1], L[:, 2, 2] = c, -z, z, c, 1
        L = P @ L @ np.swapaxes(P, 1, 2)
        for k in ("thigh_", "calf_", "foot_", "ball_"):
            W[k + s] = L @ W[k + s]
    return W


WHIP = 42.0, 0.035, 0.085  # deg, when, how long: the feet are drawn up and turned out as the kick begins and whip straight in it. The animator left them pointed all the way (9 deg of play);
TURN_OUT = 22.0  # a breaststroke swimmer pushes with the soles (Maglischo 2003). The one thing here that is a rule


def whip(W):
    W = dict(W)
    u = np.arange(N) / N
    d = np.minimum((u - WHIP[1]) % 1, (WHIP[1] - u) % 1)
    b = np.exp(-0.5 * (d / WHIP[2]) ** 2)
    for s, g in (("l", -1.0), ("r", 1.0)):
        C = W["calf_" + s]
        along = pw.n(pw.P0["foot_" + s] - pw.P0["calf_" + s])
        up = np.stack([pw._rot(np.array([1.0, 0, 0]), np.radians(WHIP[0] * x)) for x in b])
        out = np.stack([pw._rot(along, np.radians(g * TURN_OUT * x)) for x in b])
        for k in ("foot_", "ball_"):
            W[k + s] = C @ out @ up @ np.swapaxes(C, 1, 2) @ W[k + s]
    return W


def row(W, about, secs):
    W = her_size(W)
    if "Fwd" in about:
        W = whip(W)
    for s in "lr":
        W["hand_" + s] = pw.wrist(W["lowerarm_" + s], W["hand_" + s], pw.P0["hand_" + s] - pw.P0["lowerarm_" + s])
    q = np.stack([pw.quat(W[k]) for k in pw.BON], 1)
    return dict(about=about, seconds=round(secs, 3), n=len(q), q=[round(float(x), 4) for x in q.reshape(-1)])


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--ual", required=True)
    ap.add_argument("--cmu", default="", help="also the CMU breaststrokes, to compare (not in the game)")
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    clips = {}
    d = from_glb(a.ual, "Swim_Fwd_Loop")
    W, X = upright(*on_her(d))
    W = {k: soft_cycle(v, 1.6) for k, v in W.items()}
    clips["stroke"] = row(retime(W, X), "Quaternius, Swim_Fwd_Loop", len(X["pelvis"]) / 60)
    d = from_glb(a.ual, "Swim_Idle_Loop")
    W, X = on_her(d)
    W = {k: soft_cycle(v, 2.5) for k, v in W.items()}
    f = np.arange(N) / N * len(X["pelvis"])
    clips["hang"] = row({k: at(v, f) for k, v in W.items()}, "Quaternius, Swim_Idle_Loop", len(X["pelvis"]) / 60)
    for c in ("125_01", "125_02", "125_03", "125_04") if a.cmu else ():
        M = cycles("%s/%s.bvh" % (a.cmu, c))
        if M:
            M = {k: soft_cycle(v, 1.5) for k, v in M.items()}
            clips["cmu_" + c] = row(retime(M, places(M)), "CMU %s breaststroke" % c, 1.6)
    about = "A whole swimmer on the girl's bones (tools/mocap/people_swim.py): Quaternius, Universal Animation Library, CC0 (quaternius.com), Swim_Fwd_Loop and Swim_Idle_Loop, animated by hand."
    json.dump(dict(about=about, bones=pw.BON, hold=HOLD, clips=clips), open(a.out + "/swim.json", "w"), separators=(",", ":"))
    print({k: v["n"] for k, v in clips.items()})
