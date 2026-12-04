"""Swim metrics on a stick figure (the 18 landmarks of gait.py, y up), the same on our rig's dumps and on prone mocap,
measured the way the swimming papers measure (sources: plans/girl_body/motion_hybrid/lever4/swim.md):
 - heave = a landmark's displacement across the body (toward her back +), about its own path: the position less its
   mean over one kick period (what a side-on pool camera sees as "vertical displacement" of a marker)
 - kick phase from the toes' heave (0 = top of the up-kick, the down-kick starts), per leg
 - first-harmonic amplitude and lag of every landmark's heave against that phase: the wave down the body
 - knee / hip / ankle angles as the papers define them (0 = straight; hip = thigh against the trunk)
 - centre of mass from segment masses (de Leva 1996 shares): its heave and its speed along her travel within a kick
 - wrists in the body's frame (hands held back along the body, or under the chest)
python3 swim.py --rig dump.json:t0:t1 [--height 1.38]      table of a rig dump
python3 swim.py --ref clip.bvh[:t0:t1]                     the same on a prone mocap clip (shapes only: no water)"""
import json, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

# segment mass shares (de Leva 1996, female, rounded; hands with the forearms, toes with the feet), each as
# (proximal landmark, distal landmark, share of body mass, centre of mass from the proximal end)
SEGMENTS = [("neck", "head", 0.067, 1.0), ("neck", "pelvis", 0.426, 0.45),
            ("shoulderL", "elbowL", 0.026, 0.58), ("shoulderR", "elbowR", 0.026, 0.58),
            ("elbowL", "wristL", 0.019, 0.60), ("elbowR", "wristR", 0.019, 0.60),
            ("hipL", "kneeL", 0.148, 0.36), ("hipR", "kneeR", 0.148, 0.36),
            ("kneeL", "ankleL", 0.048, 0.44), ("kneeR", "ankleR", 0.048, 0.44),
            ("ankleL", "toeL", 0.013, 0.50), ("ankleR", "toeR", 0.013, 0.50)]
CHAIN = ["head", "chest", "pelvis", "knee", "ankle", "toe"]


def _nrm(v):
    return v / np.maximum(1e-9, np.linalg.norm(v, axis=-1, keepdims=True))


def _box(x, n):
    """centred moving average over n samples, n not whole (a kick's period is rarely a whole number of samples, and a
    window a sample too long leaves 4-10 % of the kick in the 'mean' at 60 / 20 Hz): the integral of the linearly
    interpolated signal over [i - n/2, i + n/2], shrunk symmetrically at the edges"""
    x = np.asarray(x, float)
    n = float(n)
    if n <= 1.0 or len(x) < 3:
        return x.copy()
    one = x.ndim == 1
    if one:
        x = x[:, None]
    c = np.concatenate([np.zeros((1, x.shape[1])), np.cumsum(0.5 * (x[1:] + x[:-1]), 0)], 0)     # trapezoid integral at each sample
    idx = np.arange(len(x), dtype=float)
    h = np.minimum(n / 2.0, np.minimum(idx, len(x) - 1 - idx))
    out = np.empty_like(x)
    for k in range(x.shape[1]):
        hi = np.interp(idx + h, idx, c[:, k]); lo = np.interp(idx - h, idx, c[:, k])
        out[:, k] = np.where(h > 1e-9, (hi - lo) / np.maximum(2.0 * h, 1e-9), x[:, k])
    return out[:, 0] if one else out


def _ang(a, b, c):
    u, v = _nrm(a - b), _nrm(c - b)
    return np.degrees(np.arccos(np.clip((u * v).sum(-1), -1, 1)))


def _fit(phi, y):
    """y ~ m + A sin(phi - lag) + second harmonic: (A, lag, A2)"""
    M = np.stack([np.ones_like(phi), np.sin(phi), np.cos(phi), np.sin(2 * phi), np.cos(2 * phi)], 1)
    c = np.linalg.lstsq(M, y, rcond=None)[0]
    return float(np.hypot(c[1], c[2])), float(np.arctan2(-c[2], c[1])), float(np.hypot(c[3], c[4]))


def com(s):
    out = 0.0
    tot = 0.0
    for a, b, m, k in SEGMENTS:
        out = out + m * (s[a] + (s[b] - s[a]) * k)
        tot += m
    return out / tot


def _freq(y, dt):
    """dominant frequency (Hz) of a signal, 0.3..4 Hz, by the spectrum's peak (parabolic refinement)"""
    y = y - _box(y[:, None], 1.6 / dt)[:, 0]
    n = len(y)
    w = np.hanning(n)
    nf = 1 << int(np.ceil(np.log2(n * 8)))
    sp = np.abs(np.fft.rfft(y * w, nf))
    fr = np.fft.rfftfreq(nf, dt)
    ok = (fr > 0.3) & (fr < 4.0)
    i = int(np.argmax(np.where(ok, sp, 0)))
    if 0 < i < len(sp) - 1:
        a, b, c = sp[i - 1], sp[i], sp[i + 1]
        den = a - 2 * b + c
        if abs(den) > 1e-12:
            i = i + 0.5 * (a - c) / den
    return float(i * fr[1])


def _phase(y, dt, f):
    """continuous kick phase (rad) from a heave signal: 0 at each top (the down-kick starts), linear in between;
    tops = maxima of the signal smoothed over a quarter period. Returns (phase, tops)"""
    ys = _box(y[:, None], 0.25 / f / dt)[:, 0]
    tops = []
    gap = int(0.6 / f / dt)
    for i in range(1, len(ys) - 1):
        if ys[i] >= ys[i - 1] and ys[i] > ys[i + 1] and ys[i] > 0 and (not tops or i - tops[-1] >= gap):
            tops.append(i)
    if len(tops) < 2:
        return None, tops
    ph = np.full(len(y), np.nan)
    for k in range(len(tops) - 1):
        a, b = tops[k], tops[k + 1]
        ph[a:b + 1] = 2 * np.pi * (k + (np.arange(a, b + 1) - a) / float(b - a))
    return ph, tops


def metrics(s, dt, height):
    s = {k: np.asarray(v, float) for k, v in s.items()}
    n = len(s["pelvis"])
    out = {"height": height}
    right = _nrm(_box((s["hipR"] - s["hipL"]) + (s["shoulderR"] - s["shoulderL"]), 0.2 / dt))
    # first pass: the frame from the trunk smoothed over 1 s, the kick's frequency from the toes' heave in it
    ax0 = _nrm(_box(s["neck"] - s["pelvis"], 1.0 / dt))
    back0 = _nrm(np.cross(right, ax0))
    toe0 = {sd: ((s["toe" + sd] - s["pelvis"]) * back0).sum(1) for sd in "LR"}
    f = _freq(toe0["L"], dt)
    out["kick_hz"] = round(f, 3)
    per = 1.0 / f / dt     # samples per kick
    axis = _nrm(_box(s["neck"] - s["pelvis"], per))     # toward her head, the undulation averaged out
    right = _nrm(right - axis * (right * axis).sum(1, keepdims=True))
    back = np.cross(right, axis)

    def heave(p):
        return ((p - _box(p, per)) * back).sum(1)
    hv = {k: heave(s[k]) for k in s}
    cm = com(s)
    hv["com"] = heave(cm)
    hv["shoulder"] = heave(0.5 * (s["shoulderL"] + s["shoulderR"]))
    e = int(per * 0.5) + 1     # the moving mean's edges
    sl = slice(e, n - e)
    ph, tops = {}, {}
    for sd in "LR":
        ph[sd], tops[sd] = _phase(hv["toe" + sd][sl], dt, f)
    if ph["L"] is None or ph["R"] is None:
        out["error"] = "no kick cycles found"
        return out
    out["cycles"] = len(tops["L"]) - 1

    def pp(y, sd="L"):
        """median over the kicks of the peak-to-peak"""
        t = tops[sd]
        return float(np.median([np.ptp(y[sl][t[k]:t[k + 1] + 1]) for k in range(len(t) - 1)]))
    for k in ["head", "shoulder", "pelvis", "com"]:
        out[k + "_pp_h"] = round(pp(hv[k]) / height, 4)
    for k in ["knee", "ankle", "toe"]:
        out[k + "_pp_h"] = round(0.5 * (pp(hv[k + "L"], "L") + pp(hv[k + "R"], "R")) / height, 4)
    # the wave down the body: first-harmonic lag of each landmark against the leg's own kick phase
    lags = {}
    for sd in "LR":
        ok = np.isfinite(ph[sd])
        row = []
        last = None
        for k in CHAIN:
            key = k if k in ("head", "chest", "pelvis") else k + sd
            a, lag, _ = _fit(ph[sd][ok], hv[key][sl][ok])
            if last is not None:
                lag = last + (lag - last + np.pi) % (2 * np.pi) - np.pi
            last = lag
            row.append(lag)
        lags[sd] = [round(x - row[0], 3) for x in row]
        out["amp1_" + sd] = {k: round(_fit(ph[sd][ok], hv[k if k in ("head", "chest", "pelvis") else k + sd][sl][ok])[0], 4) for k in CHAIN}
    out["lags_L"] = lags["L"]; out["lags_R"] = lags["R"]
    # (the trunk and the left leg carry the wave; the right leg runs from just behind the left to opposite it, a flutter)
    out["lag_pelvis_toe"] = round(lags["L"][5] - lags["L"][2], 3)
    out["lag_head_toe"] = round(lags["L"][5], 3)
    out["lag_steps_min"] = round(min([lags["L"][i + 1] - lags["L"][i] for i in range(0, 5)] + [lags["R"][i + 1] - lags["R"][i] for i in range(3, 5)]), 3)
    # joint angles (0 = straight)
    for sd in "LR":
        knee = 180.0 - _ang(s["hip" + sd], s["knee" + sd], s["ankle" + sd])
        th = _nrm(s["knee" + sd] - s["hip" + sd]); tr = _nrm(s["pelvis"] - s["chest"])
        hipf = np.degrees(np.arctan2(-(th * back).sum(1), (th * -axis).sum(1)) - np.arctan2(-(tr * back).sum(1), (tr * -axis).sum(1)))     # + = flexed (thigh toward the belly)
        ank = _ang(s["knee" + sd], s["ankle" + sd], s["toe" + sd]) - 90.0     # plantar flexion: 90 = foot in line with the shin
        out["knee_max_" + sd] = round(float(np.percentile(knee[sl], 99)), 1)
        out["knee_min_" + sd] = round(float(np.percentile(knee[sl], 1)), 1)
        out["hip_rom_" + sd] = round(float(np.percentile(hipf[sl], 99) - np.percentile(hipf[sl], 1)), 1)
        out["hip_ext_" + sd] = round(float(-np.percentile(hipf[sl], 1)), 1)
        out["hip_flex_" + sd] = round(float(np.percentile(hipf[sl], 99)), 1)
        out["ankle_rom_" + sd] = round(float(np.percentile(ank[sl], 99) - np.percentile(ank[sl], 1)), 1)
        # share of the kick spent on the down-kick (toe moving toward the belly)
        v = np.gradient(_box(hv["toe" + sd][:, None], 0.08 / f / dt)[:, 0], dt)[sl]
        t = tops[sd]
        out["down_share_" + sd] = round(float(np.mean(v[t[0]:t[-1]] < 0)), 3)
    for k in ["knee_max", "knee_min", "hip_rom", "hip_ext", "hip_flex", "ankle_rom", "down_share"]:
        out[k] = round(0.5 * (out[k + "_L"] + out[k + "_R"]), 3)
    out["knee_rom"] = round(out["knee_max"] - out["knee_min"], 1)
    # trunk: the lower (chest -> pelvis) and upper (neck -> chest) segment's tilt in the body's plane, peak to peak
    for nm, p0, p1 in (("trunk_low_rom", "chest", "pelvis"), ("trunk_up_rom", "neck", "chest")):
        d = _nrm(s[p1] - s[p0])
        tl = np.degrees(np.arctan2((d * back).sum(1), (d * -axis).sum(1)))
        t = tops["L"]
        out[nm] = round(float(np.median([np.ptp(tl[sl][t[k]:t[k + 1] + 1]) for k in range(len(t) - 1)])), 1)
    # travel: speed, kick length, Strouhal; the speed's swing within a kick (centre of mass, along the travel)
    vel = np.gradient(_box(cm, per), dt, axis=0)
    spd = np.linalg.norm(vel, axis=1)
    U = float(np.mean(spd[sl]))
    out["speed"] = round(U, 3)
    if U > 0.2:
        tdir = _nrm(vel)
        vf = (np.gradient(cm, dt, axis=0) * tdir).sum(1)
        vf = _box(vf[:, None], 0.10 / f / dt)[:, 0] - spd     # the swing about the smoothed speed
        # phase of the two legs' mean kick: the left leg's (a dolphin kick's legs are together; a flutter has two beats)
        ok = np.isfinite(ph["L"])
        a1, lag1, a2 = _fit(ph["L"][ok], vf[sl][ok])
        t = tops["L"]
        out["surge_pp"] = round(float(np.median([np.ptp(vf[sl][t[k]:t[k + 1] + 1]) for k in range(len(t) - 1)])), 4)
        out["surge_h1"] = round(a1, 4); out["surge_h2"] = round(a2, 4)
        out["surge_peak_phase"] = round(float(((lag1 + np.pi / 2) % (2 * np.pi)) / (2 * np.pi)), 3)     # share of the kick from its top where the speed peaks (first harmonic)
        out["surge_rel"] = round(out["surge_pp"] / U, 4)
        out["kick_len_h"] = round(U / f / height, 3)
        out["strouhal"] = round(f * out["toe_pp_h"] * height / U, 3)
    # hands in the body's frame, about the pelvis (in body heights): along = toward her head +, belly = toward her belly +
    for sd, sg in (("L", -1.0), ("R", 1.0)):
        w = s["wrist" + sd] - s["pelvis"]
        al = (w * axis).sum(1) / height; be = -(w * back).sum(1) / height; la = sg * (w * right).sum(1) / height
        trunk = np.linalg.norm(s["neck"] - s["pelvis"], axis=1) / height
        out["wrist_along_" + sd] = round(float(np.mean(al[sl])), 3)
        out["wrist_belly_" + sd] = round(float(np.mean(be[sl])), 3)
        out["wrist_out_" + sd] = round(float(np.mean(la[sl])), 3)
        # under the chest: ahead of the waist (past a third of the trunk from the pelvis) and on the belly's side of the trunk
        out["under_chest_" + sd] = round(float(np.mean((al[sl] > trunk[sl] / 3.0) & (be[sl] > 0.03))), 3)
        out["wrist_move_" + sd] = round(float(np.ptp(_box(al[:, None], 3)[sl]) + np.ptp(_box(be[:, None], 3)[sl])), 3)
    out["under_chest"] = max(out["under_chest_L"], out["under_chest_R"])
    out["wrist_along"] = max(out["wrist_along_L"], out["wrist_along_R"])
    return out


def glide(s, dt, height):
    """a glide (no stroke): 1 / speed against time is a straight line when the drag goes with the speed squared
    (dv/dt = -v^2 / C, C = the glide factor in m; Naemi & Sanders). Returns C in body heights and the fit's r^2,
    and for comparison the fit of a drag that goes with the speed (ln v against time)."""
    cm = com({k: np.asarray(v, float) for k, v in s.items()})
    v = np.linalg.norm(np.gradient(_box(cm, 0.3 / dt), dt, axis=0), axis=1)
    e = int(0.2 / dt)
    v = v[e:-e]; t = np.arange(len(v)) * dt
    ok = v > 0.3
    if ok.sum() < 8:
        return {}
    def r2(x, y):
        p = np.polyfit(x, y, 1); res = y - np.polyval(p, x)
        return p[0], 1.0 - res.var() / max(1e-12, y.var())
    k_q, r_q = r2(t[ok], 1.0 / v[ok])
    k_l, r_l = r2(t[ok], np.log(v[ok]))
    return {"v0": round(float(v[ok][0]), 2), "v1": round(float(v[ok][-1]), 2), "secs": round(float(t[ok][-1]), 2),
            "glide_factor_h": round(1.0 / k_q / height, 2) if k_q > 1e-6 else None, "r2_quadratic": round(r_q, 4),
            "linear_drag_rate": round(-k_l, 2), "r2_linear": round(r_l, 4)}


def load_rig(spec):
    import compare
    return compare.load_rig(spec)[:2]


def load_bvh(spec):
    import bvh, gait
    parts = spec.split(":")
    b = bvh.read(parts[0])
    s = gait.stick_from_bvh(b)
    dt = b.frame_time
    if len(parts) >= 3:
        a, c = int(float(parts[1]) / dt), int(float(parts[2]) / dt)
        s = {k: v[a:c] for k, v in s.items()}
    return s, dt


if __name__ == "__main__":
    a = sys.argv[1:]
    h = float(a[a.index("--height") + 1]) if "--height" in a else None
    if "--rig" in a:
        s, dt = load_rig(a[a.index("--rig") + 1])
        print(json.dumps(metrics(s, dt, h or 1.38), indent=1))
    if "--ref" in a:
        s, dt = load_bvh(a[a.index("--ref") + 1])
        if h is None:     # stature from the stick: head joint to ankle, lying straight, plus the head's top and the heel (~12 %)
            h = float(np.median(np.linalg.norm(s["head"] - s["neck"], axis=1) + np.linalg.norm(s["neck"] - s["pelvis"], axis=1)
                                + np.linalg.norm(s["hipL"] - s["kneeL"], axis=1) + np.linalg.norm(s["kneeL"] - s["ankleL"], axis=1))) * 1.12
        print(json.dumps(metrics(s, dt, h), indent=1))
