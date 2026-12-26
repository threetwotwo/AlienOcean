"""Recorded walks of real people, turned to the girl's bones and cut into the tables engine/godot/core/m04_body/people_walk.gd plays from.

    python3 people_walk.py --style <100STYLE dir> --cmu <dir of CMU .bvh> --out ../../engine/godot/assets/girl/walk [people]

put()   lays one recording on her bones: her size and limb lengths, the person's angles, her boots standing where the person's feet stood.
loop()  closes the cleanest whole stride of a short straight clip and repeats it.
cut()   brings a clip to 30 frames a second and into her own frame (the ground point under her hips, facing -z).
Table   the numbers a frame is looked up by: her way in 0.2, 0.4 and 0.6 s, her ankles and their speed, her own speed; and which gait it is.
pack()  writes <name>.json (what is in it) and <name>.walk (int16 / float16 tables with a box per 16 frames).

Sources: 100STYLE (Mason, Starke, Komura 2022, CC BY 4.0, doi 10.5281/zenodo.8127870; needs Frame_Cuts.csv beside the style folders);
CMU Graphics Lab Motion Capture Database (free, also commercially; mocap.cs.cmu.edu), clips by fetch_cmu.py's address.
girl_rest.json: her resting bones, place and axes, as engine/godot has them.
"""

import argparse, csv, json, pathlib
import numpy as np
import bvh

HERE = pathlib.Path(__file__).resolve().parent
RUNS = ("16_35", "35_17")
SPRINTS = ("16_46", "127_07", "127_08")
WALKS = ("08_01", "08_08", "35_01", "07_01", "08_04", "12_01")
SETS = {
    "people": [("Neutral", g) for g in ("ID", "FW", "TR1")] + [("CMU", c) for c in RUNS + WALKS] + [("Elated", g) for g in ("FW", "TR1")] + [("CMU", c) for c in SPRINTS],
}
# jumps: the clip, its first and last second, what it is for, and the boot she leaves the ground from (l, r, or b for both)
JUMPS = [("16_03", 0.95, 2.65, "stand", "b"), ("49_04", 1.05, 2.1, "run", "l"), ("49_05", 0.2, 1.42, "run", "r")]
SPRINGY = "Elated_"  # the clips of the springy walk: looked at only while she is in that mood; the calm ones do everything else
R = json.load(open(HERE / "girl_rest.json"))
P0 = {k: np.array(v[:3]) for k, v in R.items()}
B0 = {k: np.array(v[3:]).reshape(3, 3).T for k, v in R.items()}
SOLE = -0.0492
HEEL = 0.0699 - 0.012
TOE = 0.1907 - 0.02
BALL = 0.093
PAR = {
    "spine_01": "pelvis",
    "spine_02": "spine_01",
    "spine_03": "spine_02",
    "neck_lower": "spine_03",
    "neck_upper": "neck_lower",
    "head": "neck_upper",
    "jaw": "head",
    "eye_l": "head",
    "eye_r": "head",
    "lid_l": "head",
    "lid_r": "head",
}
for s in "lr":
    PAR.update(
        {
            "clavicle_" + s: "spine_03",
            "upperarm_" + s: "clavicle_" + s,
            "lowerarm_" + s: "upperarm_" + s,
            "hand_" + s: "lowerarm_" + s,
            "thigh_" + s: "pelvis",
            "calf_" + s: "thigh_" + s,
            "foot_" + s: "calf_" + s,
            "ball_" + s: "foot_" + s,
        }
    )
    for f in ["thumb", "index", "middle", "ring", "pinky"]:
        PAR[f + "_01_" + s] = "hand_" + s
        PAR[f + "_02_" + s] = f + "_01_" + s
        PAR[f + "_03_" + s] = f + "_02_" + s
ORD = ["pelvis"]
while len(ORD) < len(PAR) + 1:
    for k, p in PAR.items():
        if k not in ORD and p in ORD:
            ORD.append(k)
AIM = {"clavicle": "upperarm", "upperarm": "lowerarm", "lowerarm": "hand", "thigh": "calf", "calf": "foot"}


def n(v):
    return v / np.linalg.norm(v, axis=-1, keepdims=True)


def between(a, b):
    a, b = n(a), n(b)
    v = np.cross(a, b)
    c = (a * b).sum(-1)
    K = np.zeros(v.shape[:-1] + (3, 3))
    K[..., 0, 1] = -v[..., 2]
    K[..., 0, 2] = v[..., 1]
    K[..., 1, 0] = v[..., 2]
    K[..., 1, 2] = -v[..., 0]
    K[..., 2, 0] = -v[..., 1]
    K[..., 2, 1] = v[..., 0]
    return np.eye(3) + K + K @ K / (1 + c)[..., None, None]


def Ry(a):
    a = np.asarray(a, float)
    o = np.ones_like(a)
    z = 0 * a
    return np.moveaxis(np.array([[np.cos(a), z, np.sin(a)], [z, o, z], [-np.sin(a), z, np.cos(a)]]), [0, 1], [-2, -1])


STYLE = {"pelvis": "Hips", "spine_01": "Chest", "spine_02": "Chest3", "spine_03": "Chest4", "neck_lower": "Neck", "neck_upper": "Neck", "head": "Head"}
for s, S in (("l", "Left"), ("r", "Right")):
    for a, b in (
        ("clavicle", "Collar"),
        ("upperarm", "Shoulder"),
        ("lowerarm", "Elbow"),
        ("hand", "Wrist"),
        ("thigh", "Hip"),
        ("calf", "Knee"),
        ("foot", "Ankle"),
        ("ball", "Toe"),
    ):
        STYLE[a + "_" + s] = S + b
_c = {}


def from_bvh(path, a=0, b=None, step=1):
    if path not in _c:
        m = bvh.read(path)
        _c[path] = m
    m = _c[path]
    k = m.motion
    m2 = bvh.Bvh()
    m2.__dict__.update(m.__dict__)
    m2.motion = k[a:b:step]
    p, r = m2.fk()
    T = Ry(np.pi)
    p = p @ T.T / 100
    rest = {}
    for j, nm in enumerate(m.names):
        rest[nm] = (rest[m.names[m.parents[j]]] if m.parents[j] >= 0 else np.zeros(3)) + np.array(m.offsets[j]) / 100
    I = {k: m.names.index(v) for k, v in STYLE.items()}
    return dict(
        fps=1 / m.frame_time / step,
        D={k: T @ r[:, i] @ T.T for k, i in I.items()},
        pos={k: p[:, i] for k, i in I.items()},
        rest={k: T @ rest[v] for k, v in STYLE.items()},
    )


def smooth(x, sd):
    if sd <= 0:
        return x
    r = int(3 * sd) + 1
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / sd) ** 2)
    k /= k.sum()
    p = np.pad(x, ((r, r),) + ((0, 0),) * (x.ndim - 1), mode="edge")
    return np.stack([np.convolve(c, k, "valid") for c in p.reshape(len(p), -1).T], 1).reshape(x.shape)


WRIST = 14.0


def wrist(arm, hand, along):
    """A hand that hangs from its forearm. The recordings' hands are the loosest thing in them (100STYLE's stands up to 63 degrees bent and 79 rolled
    in a turn, with nothing in it): each angle follows the person while it is small and never passes WRIST degrees."""
    r = np.einsum("fji,fjk->fik", arm, hand)
    w = np.sqrt(np.maximum(1 + np.einsum("fii->f", r), 1e-9)) / 2
    v = np.stack([r[:, 2, 1] - r[:, 1, 2], r[:, 0, 2] - r[:, 2, 0], r[:, 1, 0] - r[:, 0, 1]], 1) / (4 * w[:, None])
    q = np.concatenate([w[:, None], v], 1)
    q /= np.linalg.norm(q, axis=1, keepdims=True)
    a = along / np.linalg.norm(along)
    soft = lambda x: WRIST * np.tanh(x / WRIST)
    # roll about the forearm first, then what is left is the bend
    tw = 2 * np.arctan2(q[:, 1:] @ a, q[:, 0])
    c, z = np.cos(tw / 2), -np.sin(tw / 2)[:, None] * a
    sw = np.concatenate([(q[:, 0] * c - (q[:, 1:] * z).sum(1))[:, None], q[:, :1] * z + c[:, None] * q[:, 1:] + np.cross(q[:, 1:], z)], 1)
    ang = 2 * np.arctan2(np.linalg.norm(sw[:, 1:], axis=1), sw[:, 0])
    axis = sw[:, 1:] / np.maximum(np.linalg.norm(sw[:, 1:], axis=1, keepdims=True), 1e-9)
    turn = lambda ax, x: np.stack([_rot(ax[i], np.radians(soft(np.degrees(x[i])))) for i in range(len(x))])
    return arm @ turn(axis, ang) @ turn(np.repeat(a[None], len(tw), 0), tw)


def _rot(a, x):
    K = np.array([[0, -a[2], a[1]], [a[2], 0, -a[0]], [-a[1], a[0], 0]])
    return np.eye(3) + np.sin(x) * K + (1 - np.cos(x)) * K @ K


def put(d, straight=True, lift=0.0, lock=True, stands=(0.45, 0.05)):
    D, pos, rest, fps = d["D"], d["pos"], d["rest"], d["fps"]
    F = len(pos["pelvis"])
    if straight:
        t = pos["pelvis"][-1] - pos["pelvis"][0]
        T = Ry(-(np.arctan2(-t[0], -t[2])))
        D = {k: T @ v for k, v in D.items()}
        pos = {k: v @ T.T for k, v in pos.items()}
    leg = lambda q: np.linalg.norm(q["thigh_l"] - q["calf_l"]) + np.linalg.norm(q["calf_l"] - q["foot_l"])
    s = leg(P0) / leg(rest)
    W = {}
    L = {}
    for k in ORD:
        b, _, sd = k.rpartition("_")
        if b in AIM:
            L[k] = between((P0[AIM[b] + "_" + sd] - P0[k])[None], (rest[AIM[b] + "_" + sd] - rest[k])[None])[0]
        elif b in ("foot", "ball"):
            g = P0["ball_" + sd] - P0["foot_" + sd]
            o = rest["ball_" + sd] - rest["foot_" + sd]
            L[k] = between((g * [1, 0, 1])[None], (o * [1, 0, 1])[None])[0]
        elif b == "hand":
            L[k] = L["lowerarm_" + sd]
        else:
            L[k] = np.eye(3)
        W[k] = (D[k] @ L[k]) if k in D else W[PAR[k]]
        if b == "hand":
            W[k] = wrist(W[PAR[k]], W[k], P0[k] - P0[PAR[k]])
    # the head: neck_upper half way
    root = pos["pelvis"] * s
    root = root - root[0] * [1, 0, 1]
    X = {"pelvis": root}
    for k in ORD[1:]:
        if k.split("_")[0] in ("calf", "foot", "ball"):
            continue
        X[k] = X[PAR[k]] + np.einsum("fij,j->fi", W[PAR[k]], P0[k] - P0[PAR[k]])
    foot = {}
    for sd in "lr":
        for k in ("calf_", "foot_", "ball_"):
            X[k + sd] = X[PAR[k + sd]] + np.einsum("fij,j->fi", W[PAR[k + sd]], P0[k + sd] - P0[PAR[k + sd]])
        A = P0["foot_" + sd]
        g = lambda k, o: X[k + sd] + np.einsum("fij,j->fi", W[k + sd], o - P0[k + sd])
        foot[sd] = dict(
            heel=g("foot_", np.array([A[0], SOLE, A[2] + HEEL])), ball=g("foot_", np.array([A[0], SOLE, A[2] - BALL])), toe=g("ball_", np.array([A[0], SOLE, A[2] - TOE]))
        )
    # height: her standing sole on the ground
    st = []
    for sd in "lr":
        st.append(np.minimum(foot[sd]["heel"][:, 1], foot[sd]["ball"][:, 1]))
    low = np.minimum(*st)
    off = -np.percentile(low, 20)
    # contacts from the person's own feet
    con = {}
    hz = 1 / fps
    for sd in "lr":
        rs = rest["foot_" + sd]
        hl = pos["foot_" + sd] + np.einsum("fij,j->fi", D["foot_" + sd], np.array([0, rest["ball_" + sd][1] - rs[1], 0.05]))
        bl = pos["ball_" + sd]
        for nm, q in (("heel", hl), ("ball", bl)):
            v = np.linalg.norm(np.gradient(smooth(q, 1.5), hz, axis=0), axis=1)
            h = q[:, 1] - np.percentile(q[:, 1], 5)
            c = (v < stands[0]) & (h < stands[1])
            # close holes, drop crumbs
            for val, mn in ((False, 4), (True, 4)):
                i = 0
                while i < F:
                    j = i
                    while j < F and c[j] == c[i]:
                        j += 1
                    if c[i] == val and j - i < mn and i > 0 and j < F:
                        c[i:j] = not val
                    i = j
            con[sd, nm] = c
    out_con = con
    # targets of the ankle: the standing point keeps its place
    ank = {}
    for sd in "lr":
        A = X["foot_" + sd] + [0, off, 0]
        corr = np.full((F, 3), np.nan)
        lab = np.where(con[sd, "heel"] & con[sd, "ball"], 1, np.where(con[sd, "heel"], 2, np.where(con[sd, "ball"], 3, 0)))
        pt = {k: v + [0, off, 0] for k, v in foot[sd].items()}
        # one place a stance: kept through heel, flat, ball
        i = 0
        while i < F:
            if lab[i] == 0:
                i += 1
                continue
            j = i
            while j < F and lab[j] > 0:
                j += 1
            hold = None
            for f in range(i, j):
                p = "heel" if lab[f] == 2 or (lab[f] == 1 and f == i) else ("ball" if lab[f] == 3 else cur)
                if hold is None:
                    m = (i + j) // 2
                    hold = pt["ball"][m].copy()
                    hold[1] = 0
                    # where the ball stands in the middle; the heel's place follows from a flat foot
                    ff = W["foot_" + sd][m] @ np.array([0, 0, 1.0])
                    ff[1] = 0
                    ff = n(ff)
                    H = {"ball": hold, "heel": hold + ff * (HEEL + BALL)}
                cur = p
                corr[f] = H[p] - pt[p][f] if p in H else 0
            i = j
        ok = ~np.isnan(corr[:, 0])
        x = np.arange(F)
        full = np.stack([np.interp(x, x[ok], corr[ok, c]) for c in range(3)], 1) if ok.any() else np.zeros((F, 3))
        full = smooth(full, 1.2)
        A2 = A + (full if lock else 0)
        # never under the ground
        for q in ("heel", "ball"):
            y = pt[q][:, 1] + (A2 - A)[:, 1]
            A2 = A2 + np.outer(smooth(np.maximum(0, -y), 1.0), [0, 1, 0])
        ank[sd] = A2
    # pelvis comes down where a leg would be over long
    a = np.linalg.norm(P0["thigh_l"] - P0["calf_l"])
    b = np.linalg.norm(P0["calf_l"] - P0["foot_l"])
    mx = (a + b) * 0.997
    drop = np.zeros(F)
    for sd in "lr":
        h = X["thigh_" + sd] + [0, off, 0]
        dxz = np.linalg.norm((ank[sd] - h)[:, [0, 2]], axis=1)
        need = h[:, 1] - ank[sd][:, 1] - np.sqrt(np.maximum(1e-4, mx**2 - dxz**2))
        drop = np.maximum(drop, np.maximum(0, need))
    ds = smooth(drop, 4.0)
    ds = ds + smooth(np.maximum(0, drop - ds), 2)
    # her hips stand as high over a standing foot as the person's did, in leg lengths (as straight a leg)
    rl = np.linalg.norm(rest["thigh_l"] - rest["calf_l"]) + np.linalg.norm(rest["calf_l"] - rest["foot_l"])
    ups = []
    for sd in "lr":
        c = con[sd, "heel"] & con[sd, "ball"]
        r = np.linalg.norm(pos["thigh_" + sd] - pos["foot_" + sd], axis=1) / rl * (a + b)
        h = X["thigh_" + sd] + [0, off, 0]
        dxz = np.linalg.norm((ank[sd] - h)[:, [0, 2]], axis=1)
        ups += list((ank[sd][:, 1] + np.sqrt(np.maximum(1e-4, r**2 - dxz**2)) - h[:, 1])[c])
    hup = np.median(ups) if len(ups) else 0.0
    drop = np.zeros(F)
    for sd in "lr":
        h = X["thigh_" + sd] + [0, off + hup, 0]
        dxz = np.linalg.norm((ank[sd] - h)[:, [0, 2]], axis=1)
        drop = np.maximum(drop, np.maximum(0, h[:, 1] - ank[sd][:, 1] - np.sqrt(np.maximum(1e-4, mx**2 - dxz**2))))
    ds = smooth(drop, 4.0)
    ds = ds + smooth(np.maximum(0, drop - ds), 2)
    print("   hips up %.0f mm" % (hup * 1000)) if 0 else None
    sh = np.zeros((F, 3))
    sh[:, 1] = off + hup - ds
    for k in X:
        X[k] = X[k] + sh
    for sd in "lr":
        h = X["thigh_" + sd]
        kn = X["calf_" + sd]
        t = ank[sd]
        v = t - h
        dd = np.linalg.norm(v, axis=1)
        dc = np.minimum(dd, (a + b) * 0.9995)
        u = v / dd[:, None]
        # the knee's side as the person had it
        w = kn - h
        ot = X["foot_" + sd] - h
        ot = n(ot)
        w = w - (w * ot).sum(1)[:, None] * ot
        fw = W["thigh_" + sd] @ np.linalg.inv(L["thigh_" + sd]) @ np.array([0, 0, -1.0])
        w = w + fw * 0.02
        w = w - (w * u).sum(1)[:, None] * u
        w = n(w)
        ca = (a * a + dc * dc - b * b) / (2 * a * dc)
        K = h + u * (a * ca)[:, None] + w * (a * np.sqrt(np.maximum(0, 1 - ca**2)))[:, None]
        t = h + u * dc[:, None]
        W["thigh_" + sd] = between(kn - h, K - h) @ W["thigh_" + sd]
        W["calf_" + sd] = between(X["foot_" + sd] - kn, t - K) @ W["calf_" + sd]
        X["calf_" + sd] = K
        X["foot_" + sd] = t
        X["ball_" + sd] = t + np.einsum("fij,j->fi", W["foot_" + sd], P0["ball_" + sd] - P0["foot_" + sd])
    # toes: flat while the ball stands and the heel is up
    con2 = {}
    for sd in "lr":
        A = P0["foot_" + sd]
        g = lambda k, o: X[k + sd] + np.einsum("fij,j->fi", W[k + sd], o - P0[k + sd])
        foot[sd] = dict(
            heel=g("foot_", np.array([A[0], SOLE, A[2] + HEEL])), ball=g("foot_", np.array([A[0], SOLE, A[2] - BALL])), toe=g("ball_", np.array([A[0], SOLE, A[2] - TOE]))
        )
    return dict(W=W, X=X, con=out_con, foot=foot, fps=fps, s=s, drop=ds)


def polar(M):
    u, _, v = np.linalg.svd(M)
    return u @ v


def heading(d, a, b):
    t = d["pos"]["pelvis"][b] - d["pos"]["pelvis"][a]
    return np.arctan2(-t[0], -t[2])


def loop(d, times=6, blend=10, minp=40, maxp=90):
    """the cleanest whole stride inside d, closed and repeated; straightened so it goes to -z"""
    F = len(d["pos"]["pelvis"])
    T = Ry(-heading(d, 0, F - 1))
    D = {k: T @ v for k, v in d["D"].items()}
    pos = {k: v @ T.T for k, v in d["pos"].items()}
    f = np.concatenate([(pos[k] - pos["pelvis"]) for k in ("ball_l", "ball_r", "foot_l", "foot_r", "calf_l", "calf_r", "hand_l", "hand_r", "head")], 1)
    best = None
    for p in range(minp, min(maxp, F - blend - 1)):
        for a in range(0, F - p - blend):
            e = np.abs(f[a : a + blend] - f[a + p : a + p + blend]).mean()
            if best is None or e < best[0]:
                best = (e, a, p)
    e, a, p = best
    print("  stride %.2f s, ends differ by %.1f mm a joint" % (p / d["fps"], e * 1000))
    w = (np.arange(p) / blend).clip(0, 1)
    w = w * w * (3 - 2 * w)
    w = w[:, None]
    step = (pos["pelvis"][a + p] - pos["pelvis"][a]) * [0, 0, 1]
    lin = np.outer(np.arange(F + 1) / p, step)
    oD = {}
    oP = {}
    for k in D:
        A = D[k][a : a + p]
        C = D[k][np.minimum(a + p + np.arange(p), F - 1)]
        oD[k] = np.concatenate([polar(A * w[..., None] + C * (1 - w[..., None]))] * times)
        q = pos[k] - pos["pelvis"][a] * [1, 0, 1]
        A = q[a : a + p] - lin[:p]
        i2 = np.minimum(a + p + np.arange(p), F - 1)
        C = q[i2] - lin[:p] - step
        one = A * w + C * (1 - w)
        oP[k] = np.concatenate([one + lin[:p] + step * n_ for n_ in range(times)])
    return dict(d, D=oD, pos=oP, stride=p)


CMU = {"pelvis": "Hips", "spine_01": "LowerBack", "spine_02": "Spine", "spine_03": "Spine1", "neck_lower": "Neck", "neck_upper": "Neck1", "head": "Head"}
for s, S in (("l", "Left"), ("r", "Right")):
    for a, b in (
        ("clavicle", "Shoulder"),
        ("upperarm", "Arm"),
        ("lowerarm", "ForeArm"),
        ("hand", "Hand"),
        ("thigh", "UpLeg"),
        ("calf", "Leg"),
        ("foot", "Foot"),
        ("ball", "ToeBase"),
    ):
        CMU[a + "_" + s] = S + b


def from_cmu(path):
    m = bvh.read(path)
    m2 = bvh.Bvh()
    m2.__dict__.update(m.__dict__)
    m2.motion = m.motion[1::2]
    p, r = m2.fk()
    T = Ry(np.pi)
    p = p @ T.T * 0.056444
    rest = {}
    for j, nm in enumerate(m.names):
        rest[nm] = (rest[m.names[m.parents[j]]] if m.parents[j] >= 0 else np.zeros(3)) + np.array(m.offsets[j]) * 0.056444
    I = {k: m.names.index(v) for k, v in CMU.items()}
    return dict(
        fps=0.5 / m.frame_time, D={k: T @ r[:, i] @ T.T for k, i in I.items()}, pos={k: p[:, i] for k, i in I.items()}, rest={k: T @ rest[v] for k, v in CMU.items()}
    )


BON = ["pelvis", "spine_01", "spine_02", "spine_03", "neck_lower", "neck_upper", "head"] + [
    b + s for s in ("_l", "_r") for b in ("clavicle", "upperarm", "lowerarm", "hand", "thigh", "calf", "foot", "ball")
]


def quat(M):
    m = M
    t = np.trace(m, axis1=-2, axis2=-1)
    q = np.zeros(m.shape[:-2] + (4,))
    K = np.zeros(m.shape[:-2] + (4, 4))
    K[..., 0, 0] = m[..., 0, 0] - m[..., 1, 1] - m[..., 2, 2]
    K[..., 1, 1] = m[..., 1, 1] - m[..., 0, 0] - m[..., 2, 2]
    K[..., 2, 2] = m[..., 2, 2] - m[..., 0, 0] - m[..., 1, 1]
    K[..., 3, 3] = t
    for a, b, v in (
        (0, 1, m[..., 0, 1] + m[..., 1, 0]),
        (0, 2, m[..., 0, 2] + m[..., 2, 0]),
        (1, 2, m[..., 1, 2] + m[..., 2, 1]),
        (0, 3, m[..., 2, 1] - m[..., 1, 2]),
        (1, 3, m[..., 0, 2] - m[..., 2, 0]),
        (2, 3, m[..., 1, 0] - m[..., 0, 1]),
    ):
        K[..., a, b] = v
        K[..., b, a] = v
    w, v = np.linalg.eigh(K / 3)
    q = v[..., :, -1]
    return q * np.where(q[..., 3:] < 0, -1, 1)


def cut(d, name, stands=(0.45, 0.05)):
    o = put(d, straight=False, stands=stands)
    W, X = o["W"], o["X"]
    F = len(X["pelvis"])
    f = o["fps"] * np.sqrt(1 / 0.8)
    fw = W["pelvis"] @ np.array([0, 0, -1.0]) + W["spine_03"] @ np.array([0, 0, -1.0])
    yaw = np.unwrap(np.arctan2(-fw[:, 0], -fw[:, 2]))
    yaw = smooth(yaw[:, None], 12)[:, 0]
    root = smooth(X["pelvis"] * [1, 0, 1], 9)
    n_ = int((F - 1) / f * 30)
    t = np.arange(n_) / 30 * f
    i0 = t.astype(int)
    k = t - i0
    at = lambda v: v[i0] + (v[np.minimum(i0 + 1, F - 1)] - v[i0]) * k.reshape((-1,) + (1,) * (v.ndim - 1))
    y = at(yaw)
    r = at(root)
    Ri = Ry(-y)
    loc = lambda v: np.einsum("fij,fj->fi", Ri, at(v) - r)
    rot = np.stack([Ri @ polar(at(W[b])) for b in BON], 1)
    return dict(
        name=name,
        q=quat(rot),
        pel=loc(X["pelvis"]),
        ankL=loc(X["foot_l"]),
        ankR=loc(X["foot_r"]),
        toe=np.stack([at(X["ball_l"]), at(X["ball_r"])], 1),
        con=np.stack([(at((o["con"][s, "heel"] | o["con"][s, "ball"]).astype(float)) > 0.5) for s in "lr"], 1),
        heel=np.stack([(at(o["con"][s, "heel"].astype(float)) > 0.5) for s in "lr"], 1),
        ball=np.stack([(at(o["con"][s, "ball"].astype(float)) > 0.5) for s in "lr"], 1),
        root=r,
        yaw=y,
    )


def clip(src, style, g):
    if style == "CMU":
        run = g in RUNS + SPRINTS
        return cut(loop(from_cmu(str(src.cmu / (g + ".bvh"))), times=7, minp=30, maxp=60 if run else 90), ("Sprint_" if g in SPRINTS else "Run_" if run else "Walk_") + g, stands=(0.75, 0.055) if run else (0.45, 0.05))
    c = {r["STYLE_NAME"]: r for r in csv.DictReader(open(src.style / "Frame_Cuts.csv"))}[style]
    return cut(from_bvh(str(src.style / style / ("%s_%s.bvh" % (style, g))), int(c[g + "_START"]), int(c[g + "_STOP"])), style + "_" + g)


def jump(src, g, t0, t1, kind, foot):
    """One jump: a = the frame her last boot leaves the ground, p = her highest, b = the first boot is down again. Between a and b the flight's own arc is
    taken out of her hips and boots (the game's own arc carries them, whatever its height), so what is left is how she holds herself in the air."""
    d = from_cmu(str(src.cmu / (g + ".bvh")))
    x = d["pos"]
    if kind == "run":
        T = Ry(-heading(d, 0, len(x["pelvis"]) - 1))
        d = dict(d, D={k: T @ v for k, v in d["D"].items()}, pos={k: v @ T.T for k, v in x.items()})
        x = d["pos"]
    c = cut(d, "Jump_" + g, stands=(0.75, 0.055) if kind == "run" else (0.45, 0.05))
    slow = 30 / (d["fps"] * np.sqrt(1 / 0.8))  # frames of the table to a frame of the recording
    low = np.minimum(x["ball_l"][:, 1], x["ball_r"][:, 1])
    air = low - np.percentile(low, 5) > 0.035
    mid = int(np.argmax(low))
    a = mid
    while air[a - 1]:
        a -= 1
    b = mid
    while air[b]:
        b += 1
    a, b = a * slow, b * slow
    n_ = len(c["yaw"])
    t = np.arange(n_)
    hips = c["pel"][:, 1].copy()
    ya, yb = np.interp([a, b], t, hips)
    line = ya + (yb - ya) * (t - a) / (b - a)
    p = a + int(np.argmax(hips[int(a) : int(b) + 1]))
    p = min(max(p, a + 0.35 * (b - a)), b - 0.35 * (b - a))
    u = np.where(t < p, (p - t) / (p - a), (t - p) / (b - p))
    high = np.interp(p, t, hips - line)
    arc = np.where((t > a) & (t < b), high * (1 - u**2), 0)
    for k in ("pel", "ankL", "ankR"):
        c[k][:, 1] -= arc
    i, j = int(t0 * d["fps"] * slow), min(int(t1 * d["fps"] * slow), n_)
    c = {k: (v if k == "name" else v[i:j]) for k, v in c.items()}
    print("  %s %s: leaves %.2f, highest %.2f, down %.2f of %.2f s; %.2f m high" % (g, kind, (a - i) / 30, (p - i) / 30, (b - i) / 30, (j - i) / 30, high))
    return c, dict(kind=kind, foot=foot, a=round(a - i, 2), p=round(p - i, 2), b=round(b - i, 2), n=j - i)


class Table:
    """All frames of a set and what they are looked up by."""

    def __init__(self, clips):
        self.clips = clips
        cat = lambda k: np.concatenate([c[k] for c in clips])
        self.n = sum(len(c["yaw"]) for c in clips)
        self.q, self.pel, self.con, self.ball = cat("q"), cat("pel"), cat("con"), cat("ball")
        self.ank = np.stack([cat("ankL"), cat("ankR")], 1)
        self.springy = np.concatenate([np.full(len(c["yaw"]), c["name"].startswith(SPRINGY), int) for c in clips])
        self.still = np.concatenate([np.full(len(c["yaw"]), c["name"].endswith("_ID"), int) for c in clips])
        self.left = np.concatenate([np.arange(len(c["yaw"]))[::-1] for c in clips])
        F, V, T, G = [], [], [], []
        for c in clips:
            n_ = len(c["yaw"])
            r, y = c["root"], c["yaw"]
            Ri = Ry(-y)
            vl = np.einsum("fij,fj->fi", Ri, np.gradient(r, 1 / 30.0, axis=0))
            f = []
            for h in (6, 12, 18):
                j = np.minimum(np.arange(n_) + h, n_ - 1)
                d = np.einsum("fij,fj->fi", Ri, r[j] - r)
                f += [d[:, 0], d[:, 2], np.sin(y[j] - y), np.cos(y[j] - y)]
            for a in (c["ankL"], c["ankR"]):
                f += list(a.T)
            for a in (c["ankL"], c["ankR"]):
                f += list((np.gradient(a, 1 / 30.0, axis=0) + vl).T)
            F.append(np.stack(f + [vl[:, 0], vl[:, 2]], 1))
            V.append(vl)
            T.append(np.gradient(y, 1 / 30.0))
            # a run is where both feet are off the ground around it; a walk only what is a walk from end to end; the rest serves both
            up = np.convolve((~c["con"].any(1)).astype(float), np.ones(21), "same") > 0.5
            nm = c["name"]
            G.append(np.where(up | nm.startswith(("Run_", "Sprint_")), 1, 2 if nm.endswith("_FW") or nm.startswith("Walk_") else 0))
        F = np.concatenate(F)
        self.vl, self.turn, self.gait = np.concatenate(V), np.concatenate(T), np.concatenate(G)
        weight = np.array([1.9, 1.9, 1.2, 1.2] * 3 + [1.0] * 6 + [0.8] * 6 + [1.0, 1.0])
        fast = np.concatenate([np.full(len(c["yaw"]), c["name"].startswith("Sprint_"), int) for c in clips])
        own = F[(self.springy == 0) & (fast == 0)]  # (what is near is measured by the calm walk and run, so adding a mood or a faster run does not change it)
        sd = own.std(0)
        for a, b in ((0, 2), (4, 6), (8, 10), (12, 15), (15, 18), (18, 21), (21, 24), (24, 26)):
            sd[a:b] = sd[a:b].mean()
        sd[[2, 3, 6, 7, 10, 11]] = 0.35
        self.mean, self.scale = own.mean(0), weight / sd
        self.F = ((F - self.mean) * self.scale).astype(np.float32)
        self.ok = self.left > 24


def pack(t, name, out, jumps=None):
    N, NF = t.n, t.F.shape[1]
    fl = t.con[:, 0] * 1 + t.con[:, 1] * 2 + t.ball[:, 0] * 4 + t.ball[:, 1] * 8 + (t.gait == 1) * 16 + (t.gait == 2) * 32 + t.still * 64 + t.springy * 128
    pos = np.concatenate([t.pel, t.ank.reshape(N, 6), t.vl[:, [0, 2]], t.turn[:, None]], 1)
    f16 = t.F.astype("<f2")
    K = (N + 15) // 16
    lo, hi = np.full((K, NF), 1e3, "<f4"), np.full((K, NF), -1e3, "<f4")
    for k in range(K):
        s = slice(k * 16, k * 16 + 16)
        a = f16[s].astype(np.float32)[t.ok[s]]
        if len(a):
            lo[k], hi[k] = a.min(0), a.max(0)
    parts = (
        np.round(t.q * 32767).astype("<i2"),
        np.round(pos * 4000).clip(-32767, 32767).astype("<i2"),
        f16,
        np.minimum(t.left, 32000).astype("<i2"),
        fl.astype("<i2"),
        lo,
        hi,
    )
    (out / (name + ".walk")).write_bytes(b"".join(x.tobytes() for x in parts))
    at, clips = 0, []
    for c in t.clips:
        clips.append([c["name"], at, len(c["yaw"])])
        at += len(c["yaw"])
    about = (
        "Recorded walks of real people on the girl's bones (tools/mocap/people_walk.py). 100STYLE (Mason, Starke, Komura 2022), CC BY 4.0, "
        "doi 10.5281/zenodo.8127870, and the CMU Graphics Lab Motion Capture Database (mocap.cs.cmu.edu, funded by NSF EIA-0196217); turned to her bones and size, and cut."
    )
    rest = {k: [round(x, 5) for x in [*P0[k].tolist(), *B0[k].T.reshape(-1).tolist()]] for k in ORD if k in BON}
    j = dict(
        about=about, frames=N, fps=30, bones=BON, rest=rest, sole=SOLE, heel=HEEL, ball=BALL, mean=t.mean.round(6).tolist(), scale=t.scale.round(6).tolist(), clips=clips
    )
    if jumps:
        j["jumps"] = [dict(q, at=c[1]) for q, c in zip(jumps, clips)]
    (out / (name + ".json")).write_text(json.dumps(j))


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("sets", nargs="*", default=list(SETS) + ["jumps"])
    for k in ("style", "cmu", "out"):
        ap.add_argument("--" + k, type=pathlib.Path, required=True)
    a = ap.parse_args()
    a.out.mkdir(parents=True, exist_ok=True)
    for name in a.sets:
        if name == "jumps":
            js = [jump(a, *q) for q in JUMPS]
            pack(Table([c for c, _ in js]), name, a.out, [q for _, q in js])
            continue
        t = Table([clip(a, s, g) for s, g in SETS[name]])
        pack(t, name, a.out)
        print(name, t.n, "frames;", ", ".join("%s %.1f m/s" % (c["name"], np.median(np.linalg.norm(np.diff(c["root"], axis=0), axis=1)) * 30) for c in t.clips))
