"""Gait metrics on a stick figure, the same for mocap and for our rig (portable, numpy only).

Stick = dict of landmark -> (F, 3) world positions (y up) + dt. Landmarks:
pelvis chest neck head hipL hipR kneeL kneeR ankleL ankleR toeL toeR shoulderL shoulderR elbowL elbowR wristL wristR
Everything is scaled by leg length (hip -> knee -> ankle), so a CMU actor and our girl compare directly.

metrics(stick, dt) -> dict: speed (leg/s), cadence (steps/s), stride (leg), stance share, and per gait-cycle curves
sampled on 0..100 % of the LEFT cycle (left foot contact to the next): knee/hip/ankle flexion, pelvis bob/list/yaw,
trunk lean, chest-vs-pelvis twist, shoulder swing, elbow flex, swing-foot clearance. Each curve gets mean range/min/max.
"""
import numpy as np

BVH_MAP = {  # CMU (cgspeed) names
    "pelvis": "Hips", "chest": "Spine1", "neck": "Neck1", "head": "Head",
    "hipL": "LeftUpLeg", "hipR": "RightUpLeg", "kneeL": "LeftLeg", "kneeR": "RightLeg",
    "ankleL": "LeftFoot", "ankleR": "RightFoot", "toeL": "LeftToeBase", "toeR": "RightToeBase",
    "shoulderL": "LeftArm", "shoulderR": "RightArm", "elbowL": "LeftForeArm", "elbowR": "RightForeArm",
    "wristL": "LeftHand", "wristR": "RightHand",
}


CMU_M_PER_UNIT = 0.056444  # cgspeed CMU BVH: ASF length unit 0.45 in -> 1 unit = 2.54 / 0.45 cm
G = 9.81


def stick_from_bvh(b, m_per_unit=CMU_M_PER_UNIT):
    pos, _ = b.fk()
    return {k: pos[:, b.index(v)] * m_per_unit for k, v in BVH_MAP.items()}


def _ang(a, b, c):
    """angle at b (deg) between b->a and b->c"""
    u = a - b
    v = c - b
    cs = np.sum(u * v, -1) / (np.linalg.norm(u, axis=-1) * np.linalg.norm(v, axis=-1) + 1e-9)
    return np.degrees(np.arccos(np.clip(cs, -1, 1)))


def _smooth(x, n=5):
    if len(x) < n:
        return x
    k = np.ones(n) / n
    pad = np.pad(x, ((n // 2, n // 2),) + ((0, 0),) * (x.ndim - 1), mode="edge")
    if x.ndim == 1:
        return np.convolve(pad, k, "valid")
    return np.stack([np.convolve(pad[:, i], k, "valid") for i in range(x.shape[1])], 1)


def frames(s, dt):
    """body frame per frame: fwd (horizontal facing, smoothed over 0.5 s), up (world y), right"""
    pel = s["pelvis"]
    hips = s["hipR"] - s["hipL"]
    right = hips.copy()
    right[:, 1] = 0
    right /= np.linalg.norm(right, axis=1, keepdims=True) + 1e-9
    up = np.tile([0.0, 1.0, 0.0], (len(pel), 1))
    fwd = np.cross(up, right)  # facing: for a figure facing -z in a y-up right-handed frame, right = +x and up x right = -z
    fwd = _smooth(fwd, max(3, int(round(0.5 / dt)) | 1))
    fwd /= np.linalg.norm(fwd, axis=1, keepdims=True) + 1e-9
    right = np.cross(fwd, up)
    return fwd, up, right


def _marker_contact(p, dt, leg):
    """one marker (heel = ankle joint, or toe) on the ground: low AND slow, with hysteresis (on 0.04 / off 0.07 leg high,
    on 0.45 / off 0.9 leg/s horizontal speed). The floor is the marker's own 3rd percentile height (offsets cancel)."""
    h = (p[:, 1] - np.percentile(p[:, 1], 3)) / leg
    sp = np.linalg.norm(np.gradient(p[:, [0, 2]], dt, axis=0), axis=1) / leg
    out = np.zeros(len(p), bool)
    on = False
    for i in range(len(p)):
        if on:
            on = h[i] < 0.07 and sp[i] < 0.9
        else:
            on = h[i] < 0.04 and sp[i] < 0.45
        out[i] = on
    return out


def contacts(s, dt, leg, side):
    """foot contact: heel or toe on the ground (heel strike starts it, toe-off ends it)"""
    return _marker_contact(s["ankle" + side], dt, leg) | _marker_contact(s["toe" + side], dt, leg)


def _rises(mask):
    m = mask.astype(int)
    idx = np.where(np.diff(m) == 1)[0] + 1
    return idx


def metrics(s, dt, name=""):
    F = len(s["pelvis"])
    leg = float(np.median(np.linalg.norm(s["hipL"] - s["kneeL"], axis=1) + np.linalg.norm(s["kneeL"] - s["ankleL"], axis=1)))
    fwd, up, right = frames(s, dt)
    out = {"name": name, "leg_m": leg, "frames": F, "dt": dt}
    vel = np.gradient(s["pelvis"], dt, axis=0)
    vh = vel.copy(); vh[:, 1] = 0
    moving = np.linalg.norm(vh, axis=1) > 0.2
    if moving.any():
        out["facing_ok"] = float(np.mean(np.sum(fwd[moving] * vh[moving], 1) > 0))   # share of moving frames facing travel
    out["speed"] = float(np.median(np.linalg.norm(vel[:, [0, 2]], axis=1)) / leg)
    # dynamic similarity (Froude): speed / sqrt(g L), steps per second * sqrt(L / g), so a girl and an adult compare
    out["speed_fr"] = float(np.median(np.linalg.norm(vel[:, [0, 2]], axis=1)) / np.sqrt(G * leg))
    cL = contacts(s, dt, leg, "L")
    cR = contacts(s, dt, leg, "R")
    hsL = _rises(cL)
    hsR = _rises(cR)
    # keep cycles of steady gait: a cycle shorter than 2.5 s and with forward speed
    cyc = [(a, b) for a, b in zip(hsL[:-1], hsL[1:]) if 0.4 < (b - a) * dt < 2.5]
    out["cycles"] = len(cyc)
    if not cyc:
        return out
    durs = np.array([(b - a) * dt for a, b in cyc])
    out["cadence"] = float(2.0 / np.median(durs))
    out["cadence_fr"] = float(out["cadence"] * np.sqrt(leg / G))
    # double support: both feet down, share of the cycle
    out["double"] = float(np.median([(cL[a:b] & cR[a:b]).mean() for a, b in cyc]))
    out["flight"] = float(np.median([(~cL[a:b] & ~cR[a:b]).mean() for a, b in cyc]))
    out["stride"] = float(out["speed"] * np.median(durs))
    out["stanceL"] = float(np.median([cL[a:b].mean() for a, b in cyc]))
    # per-frame channels
    def proj(v, axis):
        return np.sum(v * axis, 1)
    ch = {}
    for sd in "LR":
        ch["knee" + sd] = 180.0 - _ang(s["hip" + sd], s["knee" + sd], s["ankle" + sd])
        th = s["knee" + sd] - s["hip" + sd]
        ch["hip" + sd] = np.degrees(np.arctan2(proj(th, fwd), -proj(th, up)))           # thigh forward of vertical
        ft = s["toe" + sd] - s["ankle" + sd]
        ch["foot" + sd] = np.degrees(np.arctan2(proj(ft, up), proj(ft, fwd)))          # toe up +
        ua = s["elbow" + sd] - s["shoulder" + sd]
        ch["shoulder" + sd] = np.degrees(np.arctan2(proj(ua, fwd), -proj(ua, up)))     # arm forward of vertical
        ch["elbow" + sd] = 180.0 - _ang(s["shoulder" + sd], s["elbow" + sd], s["wrist" + sd])
        lo = np.minimum(s["ankle" + sd][:, 1], s["toe" + sd][:, 1])
        ch["clear" + sd] = (lo - np.percentile(lo, 5)) / leg
    ch["bob"] = (s["pelvis"][:, 1] - np.median(s["pelvis"][:, 1])) / leg
    tr = s["neck"] - s["pelvis"]
    ch["lean"] = np.degrees(np.arctan2(proj(tr, fwd), proj(tr, up)))                     # trunk forward +
    hp = s["hipR"] - s["hipL"]
    ch["list"] = np.degrees(np.arctan2(proj(hp, up), np.linalg.norm(hp, axis=1)))         # right hip up +
    ch["pyaw"] = np.degrees(np.arctan2(-proj(hp, fwd), proj(hp, right)))                  # pelvis yaw (right hip back +)
    sh = s["shoulderR"] - s["shoulderL"]
    ch["cyaw"] = np.degrees(np.arctan2(-proj(sh, fwd), proj(sh, right)))
    ch["twist"] = ch["cyaw"] - ch["pyaw"]
    for k in ("pyaw", "cyaw", "twist"):
        ch[k] = (ch[k] + 180.0) % 360.0 - 180.0
    # sample each over the left cycle, 0..100 %
    curves = {}
    for k, v in ch.items():
        rows = []
        for a, b in cyc:
            x = np.linspace(a, b, 51)
            rows.append(np.interp(x, np.arange(F), v))
        rows = np.array(rows)
        if k in ("bob",):
            rows = rows - rows.mean(1, keepdims=True)
        curves[k] = rows.mean(0)
    out["curves"] = {k: [round(float(x), 3) for x in v] for k, v in curves.items()}
    out["summary"] = {k: {"min": round(float(v.min()), 3), "max": round(float(v.max()), 3), "range": round(float(v.max() - v.min()), 3)} for k, v in curves.items()}
    # stance knee at mid stance (~15 % of cycle for walk; loading peak), swing knee peak
    kc = curves["kneeL"]
    st = out["stanceL"]
    out["knee_loading"] = round(float(kc[: max(2, int(st * 50 * 0.5))].max()), 1)
    out["knee_midstance"] = round(float(kc[int(st * 50 * 0.5)]), 1)
    out["knee_swing_peak"] = round(float(kc[int(st * 50):].max()), 1)
    # arm vs leg phase: correlation of left shoulder swing with right hip swing (should be + in normal gait)
    out["arm_leg_corr"] = round(float(np.corrcoef(curves["shoulderL"], curves["hipR"])[0, 1]), 2)
    # first-harmonic phase: how late (share of a cycle, -0.5..0.5) the left arm's swing is behind the RIGHT thigh's,
    # and each one's first-harmonic amplitude (deg); the lag means little when the arm hardly swings
    def h1(v):
        v = np.asarray(v[:-1]) - np.mean(v[:-1])
        c = np.fft.rfft(v)[1]
        return np.abs(c) * 2.0 / len(v), np.angle(c)
    aa, pa = h1(curves["shoulderL"])
    al, pl = h1(curves["hipR"])
    out["arm_amp"] = round(float(aa), 1)
    out["leg_amp"] = round(float(al), 1)
    out["arm_lag"] = round(float(((pl - pa) / (2 * np.pi) + 0.5) % 1.0 - 0.5), 3)
    return out
