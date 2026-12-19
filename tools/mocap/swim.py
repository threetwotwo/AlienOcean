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


# ---------------------------------------------------------------- Abzu's diver (motion hybrid lever 4b)
# The art-direction checks of the lever 4 critique (plans/girl_body/motion_hybrid/lever4b/swim_abzu.md), measured on
# the same stick figure. Kick-and-glide is not a steady periodic kick, so nothing here assumes one frequency: kicks
# are found as the legs' down-sweeps, lags as time delays (cross-correlation), cycles from one kick to the next.

def _frame(s, dt, smooth_s):
    """the body's mean frame: axis (toward the head), right, back; the trunk's undulation averaged over smooth_s"""
    right = _nrm(_box((s["hipR"] - s["hipL"]) + (s["shoulderR"] - s["shoulderL"]), 0.2 / dt))
    axis = _nrm(_box(s["neck"] - s["pelvis"], smooth_s / dt))
    right = _nrm(right - axis * (right * axis).sum(1, keepdims=True))
    return axis, right, np.cross(right, axis)


def _sag(d, axis, back):
    """a direction's angle in the body's side-on plane, deg: 0 along the axis toward the feet, + toward her back"""
    return np.degrees(np.arctan2((d * back).sum(1), (d * -axis).sum(1)))


def _xlag(a, b, dt, max_s):
    """seconds b trails a (the cross-correlation's peak within +-max_s, parabolic refinement); + = b later"""
    a = a - a.mean(); b = b - b.mean()
    m = int(max_s / dt)
    best = []
    for k in range(-m, m + 1):
        if k >= 0: v = float((a[:len(a) - k] * b[k:]).sum())
        else: v = float((a[-k:] * b[:len(b) + k]).sum())
        best.append(v)
    best = np.array(best)
    i = int(np.argmax(best))
    off = 0.0
    if 0 < i < len(best) - 1:
        den = best[i - 1] - 2 * best[i] + best[i + 1]
        if abs(den) > 1e-12: off = 0.5 * (best[i - 1] - best[i + 1]) / den
    return (i - m + off) * dt


def _runs(ok):
    """[start, end) index pairs of the True runs"""
    out = []; i = 0; n = len(ok)
    while i < n:
        if ok[i]:
            j = i
            while j < n and ok[j]: j += 1
            out.append((i, j)); i = j
        else: i += 1
    return out


def abzu(s, dt, height, burst_gap=0.9):
    """a travelling window (cruise or boost): torso, kick, glide and hand numbers"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    n = len(s["pelvis"]); t = np.arange(n) * dt
    axis, right, back = _frame(s, dt, 2.6)
    out = {}
    # the legs against the body's line: hip -> ankle, and the knee (0 = straight)
    leg = {}; knee = {}
    for sd in "LR":
        leg[sd] = _sag(_nrm(s["ankle" + sd] - s["hip" + sd]), axis, back)
        knee[sd] = 180.0 - _ang(s["hip" + sd], s["knee" + sd], s["ankle" + sd])
    out["knee_peak"] = round(float(max(np.percentile(knee["L"], 99.5), np.percentile(knee["R"], 99.5))), 1)
    # streamline: both legs within 5 deg of the body's line (and the knees at their straight-leg rest, under 12 deg)
    stream = (np.abs(leg["L"]) <= 5.0) & (np.abs(leg["R"]) <= 5.0) & (knee["L"] <= 12.0) & (knee["R"] <= 12.0)
    out["stream_share"] = round(float(stream.mean()), 3)
    # kicks: each down-sweep of a leg (toward the belly) of 8 deg or more, at its fastest moment
    ev = {}
    for sd in "LR":
        y = _box(leg[sd], 0.06 / dt); v = np.gradient(y, dt)
        evs = []
        i = 1
        while i < n - 1:
            if v[i] < -20.0:
                j = i
                while j < n - 1 and v[j] < -20.0: j += 1
                if y[i] - y[min(j, n - 1)] >= 8.0: evs.append(i + int(np.argmin(v[i:j])))
                i = j
            else: i += 1
        ev[sd] = evs
    out["kicks_L"] = len(ev["L"]); out["kicks_R"] = len(ev["R"])
    tl = t[ev["L"]]
    if len(tl) < 2:
        out["error"] = "fewer than two kicks found"
        return out
    # bursts: left-leg kicks closer than burst_gap; the cycle runs from one burst's first kick to the next's
    bursts = [[ev["L"][0]]]
    for i in ev["L"][1:]:
        if (i - bursts[-1][-1]) * dt < burst_gap: bursts[-1].append(i)
        else: bursts.append([i])
    starts = [b[0] for b in bursts]
    if len(bursts) < 3: starts = list(ev["L"])     # one unbroken train of kicks (no glide between bursts): each kick is a cycle
    cyc = np.diff(t[starts])
    out["bursts"] = len(bursts)
    out["kicks_per_burst"] = [len(b) for b in bursts[1:-1]] if len(bursts) > 2 else [len(b) for b in bursts]
    out["cycle_s"] = round(float(np.median(cyc)), 3) if len(cyc) else None
    out["kick_hz"] = round(float(1.0 / np.median(np.diff(tl))), 3)     # left-leg kicks a second (a burst's kicks count each)
    out["cycle_hz"] = round(float(1.0 / np.median(cyc)), 3) if len(cyc) else None
    # per cycle: the share on the line, the longest unbroken glide
    sh = []; gl = []
    for a, b in zip(starts[:-1], starts[1:]):
        sh.append(float(stream[a:b].mean()))
        r = _runs(stream[a:b])
        gl.append(max([(j - i) * dt for i, j in r]) if r else 0.0)
    out["stream_share_min"] = round(min(sh), 3) if sh else None
    out["glide_s_min"] = round(min(gl), 3) if gl else None
    out["glide_s_med"] = round(float(np.median(gl)), 3) if gl else None
    # torso: the rib cage's pitch (chest -> neck), the pelvis' line (pelvis -> waist), the bend between them; per cycle
    rib = _sag(_nrm(s["chest"] - s["neck"]), axis, back)
    pel = _sag(_nrm(s["pelvis"] - s["waist"]), axis, back)
    line = _sag(_nrm(s["pelvis"] - s["neck"]), axis, back)
    hv_head = ((s["head"] - _box(s["head"], min(1.4, float(np.median(cyc))) / dt)) * back).sum(1)     # about its mean over one kick (not the water's slow heave)
    def per_cycle(y, f=np.ptp):
        return [float(f(y[a:b])) for a, b in zip(starts[:-1], starts[1:])]
    e = int(1.3 / dt)     # the moving mean's edges
    inner = [(a, b) for a, b in zip(starts[:-1], starts[1:]) if a >= e and b <= n - e] or list(zip(starts[:-1], starts[1:]))
    def pc(y):
        return [float(np.ptp(y[a:b])) for a, b in inner]
    out["torso_pitch_pp"] = round(max(pc(rib)), 2)
    out["trunk_line_pp"] = round(max(pc(line)), 2)
    out["bend_pp"] = round(float(np.median(pc(pel - rib))), 2)
    out["head_heave_h"] = round(max(pc(hv_head)) / height, 4)
    # the wave down the body: seconds each landmark's swing (toward her back, against the neck) trails the pelvis'
    def sw(k):
        return ((s[k] - s["neck"]) * back).sum(1)
    mx = 0.45 * float(np.median(np.diff(tl))) if out["kicks_per_burst"] and max(out["kicks_per_burst"]) > 1 else 0.40
    mx = min(mx, 0.45)
    lg = {"pelvis": 0.0}
    lg["knee"] = _xlag(sw("pelvis"), sw("kneeL"), dt, mx)
    lg["ankle"] = lg["knee"] + _xlag(sw("kneeL"), sw("ankleL"), dt, mx)
    lg["toe"] = lg["ankle"] + _xlag(sw("ankleL"), sw("toeL"), dt, mx)
    out["lag_s"] = {k: round(v, 3) for k, v in lg.items()}
    out["lag_step_min_s"] = round(min(lg["knee"], lg["ankle"] - lg["knee"]), 3)
    # hip-led: the thigh's swing against the trunk, and the knee's own range
    th = _sag(_nrm(s["kneeL"] - s["hipL"]), axis, back)
    out["hip_rom"] = round(float(np.percentile(th, 99) - np.percentile(th, 1)), 1)
    out["knee_rom"] = round(float(np.percentile(knee["L"], 99) - np.percentile(knee["L"], 1)), 1)
    # hands: the wrists' swing toward her back trails the pelvis' by a share of the cycle; they are not welded
    wr = 0.5 * (sw("wristL") + sw("wristR"))
    wl = _xlag(sw("pelvis"), wr, dt, 0.6)
    out["wrist_lag_s"] = round(wl, 3)
    out["wrist_lag_cycle"] = round(wl / float(np.median(cyc)), 3) if len(cyc) else None
    out["wrist_pp"] = round(float(np.median(pc(wr - _box(wr, 2.6 / dt)))), 4)
    out["cycle_cv"] = round(float(np.std(cyc) / np.mean(cyc)), 4) if len(cyc) > 1 else 0.0
    # hands held back along the body (as metrics(): heights from the pelvis; under the chest = ahead of the waist on the belly's side)
    uc = []; wa = []
    for sd in "LR":
        w = s["wrist" + sd] - s["pelvis"]
        al = (w * axis).sum(1) / height; be = -(w * back).sum(1) / height
        trunk = np.linalg.norm(s["neck"] - s["pelvis"], axis=1) / height
        uc.append(float(np.mean((al > trunk / 3.0) & (be > 0.03)))); wa.append(float(np.mean(al)))
    out["under_chest"] = round(max(uc), 3); out["wrist_along"] = round(max(wa), 3)
    # the speed along her travel: what a burst gains and a glide loses (the motor carries the kick)
    cm = com(s)
    v = np.linalg.norm(np.gradient(_box(cm, 0.12 / dt), dt, axis=0), axis=1)
    out["speed"] = round(float(v[e:n - e].mean()), 3)
    gain = []; loss = []; peak_after = []
    for bi in range(1, len(bursts) - 1 if len(bursts) >= 3 else 0):
        a = bursts[bi][0]; b2 = bursts[bi][-1]; nx = bursts[bi + 1][0]
        w0 = max(0, a - int(0.25 / dt)); w1 = min(n - 1, b2 + int(0.45 / dt))
        ip = w0 + int(np.argmax(v[w0:w1]))
        gain.append(float(v[ip] - v[w0])); loss.append(float(v[ip] - v[nx - int(0.1 / dt)]))
        peak_after.append((ip - b2) * dt)
    if gain:
        out["burst_gain"] = round(float(np.median(gain)), 3); out["glide_loss"] = round(float(np.median(loss)), 3)
        out["speed_peak_after_kick_s"] = round(float(np.median(peak_after)), 3)
    return out


def _body_rel(s, k):
    """a landmark against the chest in the trunk's own (instantaneous) frame: m to her right, toward her head, toward her back"""
    ax = _nrm(s["neck"] - s["pelvis"]); rt = _nrm(s["shoulderR"] - s["shoulderL"]); rt = _nrm(rt - ax * (rt * ax).sum(1, keepdims=True))
    bk = np.cross(rt, ax); d = s[k] - s["chest"]
    return np.stack([(d * rt).sum(1), (d * ax).sum(1), (d * bk).sum(1)], 1)


def hand_speed(s, dt):
    """the fastest either wrist moves against the trunk, m/s (smoothed over 50 ms)"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    out = 0.0
    for sd in "LR":
        r = _box(_body_rel(s, "wrist" + sd), 0.05 / dt)
        out = max(out, float(np.linalg.norm(np.gradient(r, dt, axis=0), axis=1).max()))
    return round(out, 3)


def hover(s, dt):
    """a hover: she sways (not static), gently, and does not walk on the spot"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    out = {}
    el = np.degrees(np.arcsin(np.clip(_nrm(s["neck"] - s["pelvis"])[:, 1], -1, 1)))     # the trunk's lean from level
    out["lean"] = round(float(el.mean()), 1); out["lean_pp"] = round(float(np.ptp(_box(el, 0.2 / dt))), 2)
    sway = []; spd = []
    for k in ("wristL", "wristR", "ankleL", "ankleR"):
        r = _box(_body_rel(s, k), 0.1 / dt)
        sway.append(float(np.linalg.norm(np.ptp(r, 0)))); spd.append(float(np.linalg.norm(np.gradient(r, dt, axis=0), axis=1).max()))
    out["sway_min"] = round(min(sway), 4); out["sway_max"] = round(max(sway), 4); out["limb_speed_max"] = round(max(spd), 3)
    a = _body_rel(s, "ankleL")[:, 2]; b = _body_rel(s, "ankleR")[:, 2]
    a = a - a.mean(); b = b - b.mean()
    out["ankle_corr"] = round(float((a * b).sum() / max(1e-9, np.sqrt((a * a).sum() * (b * b).sum()))), 3)
    out["scissor_pp"] = round(float(np.ptp(a - b)), 4)
    kn = [180.0 - _ang(s["hip" + sd], s["knee" + sd], s["ankle" + sd]) for sd in "LR"]
    out["knee_mean"] = round(float(0.5 * (kn[0].mean() + kn[1].mean())), 1)
    wb = 0.5 * (_body_rel(s, "wristL") + _body_rel(s, "wristR")).mean(0)
    out["hands_ahead"] = round(float(-wb[2]), 3); out["hands_along"] = round(float(wb[1]), 3)     # m toward her belly, toward her head, from the chest
    return out


def transition(s, dt, t_in, height):
    """hover to cruise: seconds from her first push (t_in s into the window) to levelled with the hands held back, and
    the fastest hand against the trunk on the way"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    n = len(s["pelvis"]); t = np.arange(n) * dt
    el = _box(np.degrees(np.arcsin(np.clip(_nrm(s["neck"] - s["chest"])[:, 1], -1, 1))), 0.4 / dt)     # the rib cage's lean from level
    al = _box(0.5 * (_body_rel(s, "wristL")[:, 1] + _body_rel(s, "wristR")[:, 1]), 0.4 / dt)
    i0 = int(t_in / dt); e = int(1.5 / dt)
    out = {}
    for nm, y in (("level", el), ("hands", al)):
        y0 = float(y[max(0, i0 - int(0.5 / dt)):i0 + 1].mean()); y1 = float(y[n - e:].mean())
        prog = (y - y0) / (y1 - y0) if abs(y1 - y0) > 1e-6 else np.ones(n)
        done = [i for i in range(i0, n) if prog[i] < 0.90]
        start = [i for i in range(i0, n) if prog[i] > 0.10]
        out[nm + "_s"] = round((done[-1] + 1 - i0) * dt, 3) if done else 0.0
        out[nm + "_start_s"] = round((start[0] - i0) * dt, 3) if start else None
        out[nm + "_from"] = round(y0, 3); out[nm + "_to"] = round(y1, 3)
    out["takes_s"] = max(out["level_s"], out["hands_s"])
    out["hand_speed_max"] = hand_speed({k: v[i0:] for k, v in s.items()}, dt)
    return out


def turn_lead(s, dt):
    """a turn: degrees the head's facing (head -> nose, level) leads the body's heading (pelvis -> neck) and her travel,
    toward the turn; the trunk's curve toward the turn (m the waist lies outside the neck-pelvis line)"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    def hd(v):
        return np.unwrap(np.arctan2(v[:, 0], v[:, 2]))
    # (lever 4c) with the head in the body's line the face looks at the sea bed: where the head points is its own
    # line (head joint -> crown), not the nose
    face = hd(s["crown"] - s["head"]) if "crown" in s else hd(s["nose"] - s["head"])
    body = hd(_box(s["neck"] - s["pelvis"], 0.3 / dt))
    vel = np.gradient(_box(s["pelvis"], 0.5 / dt), dt, axis=0); trav = hd(vel)
    rate = np.gradient(_box(body, 1.0 / dt), dt)
    sg = np.sign(np.median(rate))
    e = int(0.6 / dt); sl = slice(e, len(face) - e)
    def wrap(a):
        return (a + np.pi) % (2 * np.pi) - np.pi
    out = {"turn_rate_deg": round(float(np.degrees(np.median(np.abs(rate[sl])))), 1)}
    out["lead_body"] = round(float(np.degrees(np.median(wrap(face - body)[sl] * sg))), 1)
    out["lead_travel"] = round(float(np.degrees(np.median(wrap(face - trav)[sl] * sg))), 1)
    out["lead_body_min"] = round(float(np.degrees(np.percentile(wrap(face - body)[sl] * sg, 10))), 1)
    ax = _nrm(s["neck"] - s["pelvis"]); w = s["waist"] - s["pelvis"]
    off = w - ax * (w * ax).sum(1, keepdims=True)
    lat = np.cross(np.array([0.0, 1.0, 0.0]), ax)     # level, to her left for a level body
    out["curve_m"] = round(float(-np.median((off * _nrm(lat)).sum(1)[sl]) * sg), 4)     # + = the waist outside the neck-pelvis line: a C toward the turn
    return out


# ---------------------------------------------------------------- flow, wave and line (motion hybrid lever 4c)
# The second critique's checks (plans/girl_body/motion_hybrid/lever4c/swim_r3.md), on the same stick figure.

def _heave(s, k, back, dt, mean_s):
    """a landmark's displacement toward her back about its own path (its mean over mean_s seconds), m"""
    p = 0.5 * (s[k + "L"] + s[k + "R"]) if k + "L" in s else s[k]
    return ((p - _box(p, mean_s / dt)) * back).sum(1)


def _sweeps(leg, dt, n):
    """the left leg's down-sweeps (as abzu()): sample indices"""
    y = _box(leg, 0.06 / dt); v = np.gradient(y, dt)
    evs = []; i = 1
    while i < n - 1:
        if v[i] < -20.0:
            j = i
            while j < n - 1 and v[j] < -20.0: j += 1
            if y[i] - y[min(j, n - 1)] >= 8.0: evs.append(i + int(np.argmin(v[i:j])))
            i = j
        else: i += 1
    return evs


def flow(s, dt, height, burst_gap=0.9):
    """a travelling window: the wave's growth down the body, dead holds, the line, the scissor"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    n = len(s["pelvis"]); t = np.arange(n) * dt
    axis, right, back = _frame(s, dt, 2.6)
    out = {}
    leg = {sd: _sag(_nrm(s["ankle" + sd] - s["hip" + sd]), axis, back) for sd in "LR"}
    knee = {sd: 180.0 - _ang(s["hip" + sd], s["knee" + sd], s["ankle" + sd]) for sd in "LR"}
    ev = _sweeps(leg["L"], dt, n)
    if len(ev) < 2:
        return {"error": "fewer than two kicks found"}
    bursts = [[ev[0]]]
    for i in ev[1:]:
        if (i - bursts[-1][-1]) * dt < burst_gap: bursts[-1].append(i)
        else: bursts.append([i])
    starts = [b[0] for b in bursts]
    if len(bursts) < 3: starts = list(ev)
    cyc = float(np.median(np.diff(t[starts])))
    wave_s = float(np.median(np.diff(t[ev]))) if max(len(b) for b in bursts) > 1 else cyc     # one wave of the kick
    e = int(0.5 * cyc / dt) + 1
    inner = [(a, b) for a, b in zip(starts[:-1], starts[1:]) if a >= e and b <= n - e] or list(zip(starts[:-1], starts[1:]))
    # ---- amplitude: each landmark's heave about its own path, peak to peak per cycle (median), growing to the toes
    chain = ["head", "chest", "pelvis", "knee", "ankle", "toe"]
    hv = {k: _heave(s, k, back, dt, cyc) for k in chain}
    hvL = {k: (_heave({k + "L": s[k + "L"], k + "R": s[k + "L"]}, k, back, dt, cyc) if k + "L" in s else hv[k]) for k in chain}
    pp = {k: float(np.median([np.ptp(hv[k][a:b]) for a, b in inner])) for k in chain}
    for k in chain: out["pp_" + k + "_h"] = round(pp[k] / height, 4)
    out["grow_min"] = round(min(pp[b] / max(1e-9, pp[a]) for a, b in zip(["head", "chest", "pelvis", "knee"], ["chest", "pelvis", "knee", "toe"])), 3)
    out["toe_over_chest"] = round(pp["toe"] / max(1e-9, pp["chest"]), 2)
    # the phase lag down the body: seconds each landmark's heave trails the one above it (the left leg carries the wave)
    mx = min(0.45, 0.45 * wave_s)
    lc = ["head", "chest", "pelvis", "knee", "toe"]
    steps = [_xlag(hvL[a], hvL[b], dt, mx) for a, b in zip(lc[:-1], lc[1:])]
    out["lag_steps_s"] = [round(x, 3) for x in steps]
    out["lag_grow_min_s"] = round(min(steps), 4)
    # ---- no dead holds: against the root (the neck, in the body's mean frame) at least 4 joints move in every 0.3 s
    names = ["head", "chest", "waist", "pelvis", "kneeL", "kneeR", "ankleL", "ankleR", "toeL", "toeR", "elbowL", "elbowR", "wristL", "wristR"]
    sp = []
    for k in names:
        d = s[k] - s["neck"]
        r = _box(np.stack([(d * right).sum(1), (d * axis).sum(1), (d * back).sum(1)], 1), 0.05 / dt)
        sp.append(_box(np.linalg.norm(np.gradient(r, dt, axis=0), axis=1), 0.3 / dt))     # mean speed over 0.3 s
    sp = np.array(sp); w = int(0.15 / dt) + 1
    cnt = (sp[:, w:n - w] > 0.03).sum(0)
    out["moving_min"] = int(cnt.min()); out["dead_share"] = round(float((cnt < 4).mean()), 3)
    # joint angles' velocity is continuous at the packets' edges (the legs leaving and regaining the line, +-0.15 s):
    # the largest angular acceleration there, from the raw second difference at the dump's own rate. A step in the
    # velocity shows as an acceleration that grows with the frame rate (step / dt); a smooth edge reads the same at
    # 20, 60 and 120 Hz and stays under the kick's own.
    stream = (np.abs(leg["L"]) <= 5.0) & (np.abs(leg["R"]) <= 5.0)
    th = {sd: _sag(_nrm(s["knee" + sd] - s["hip" + sd]), axis, back) for sd in "LR"}
    pel = _sag(_nrm(s["pelvis"] - s["waist"]), axis, back)
    elb = {sd: 180.0 - _ang(s["shoulder" + sd], s["elbow" + sd], s["wrist" + sd]) for sd in "LR"}
    edge = np.zeros(n, bool)
    for a, b in _runs(stream):
        for i in (a, b):
            if w < i < n - w: edge[max(0, i - int(0.15 / dt)):i + int(0.15 / dt) + 1] = True
    worst_e = 0.0; worst_all = 0.0
    for y in [th["L"], th["R"], knee["L"], knee["R"], pel]:
        acc = np.abs(y[2:] - 2.0 * y[1:-1] + y[:-2]) / (dt * dt)
        ed = edge[1:-1]
        if ed.any(): worst_e = max(worst_e, float(acc[ed].max()))
        worst_all = max(worst_all, float(acc.max()))
    out["edge_acc"] = round(worst_e, 0); out["kick_acc"] = round(worst_all, 0)
    # ---- the line
    def mid(k): return 0.5 * (s[k + "L"] + s[k + "R"])
    # ear (the head joint: the skull's pivot lies under the ear), shoulders, hips, ankles on one line: the three long
    # lines through the hips (ear-hip, shoulder-hip, hip-ankle) within so many degrees of each other. (The ear and the
    # shoulder joint are 5 cm apart along the body: a line between those two alone turns 11 deg per cm.)
    a1 = _sag(_nrm(mid("hip") - s["head"]), axis, back); a2 = _sag(_nrm(mid("hip") - mid("shoulder")), axis, back)
    a3 = _sag(_nrm(mid("ankle") - mid("hip")), axis, back)
    brk = np.maximum(np.maximum(np.abs(a2 - a1), np.abs(a3 - a2)), np.abs(a3 - a1))
    glide = stream & (knee["L"] <= 14.0) & (knee["R"] <= 14.0)
    out["glide_share"] = round(float(glide.mean()), 3)
    out["line_break_glide"] = round(float(np.median(brk[glide])), 2) if glide.any() else None
    out["line_break_mean"] = round(float(brk.mean()), 2)
    out["line_neck"] = round(float(np.median((a2 - a1)[glide])), 2) if glide.any() else None     # + = the ear on her back's side of the shoulder-hip line
    out["line_hip"] = round(float(np.median((a3 - a2)[glide])), 2) if glide.any() else None       # + = the ankles on her back's side of it
    tr = _nrm(s["neck"] - s["pelvis"])
    # neck extension: how far the head's own line (head joint -> crown) is tipped back off the trunk's (pelvis -> neck)
    crown = _nrm(s["crown"] - s["head"]) if "crown" in s else None
    if crown is not None:
        out["neck_ext"] = round(float(np.median(np.degrees(np.arctan2((crown * back).sum(1), (crown * axis).sum(1))) - np.degrees(np.arctan2((tr * back).sum(1), (tr * axis).sum(1))))), 2)
    else:     # (dumps before the crown landmark: the nose sits 0.09 up and 0.20 ahead of the head joint, 24.2 deg above the face's line)
        face = _nrm(s["nose"] - s["head"])
        out["neck_ext"] = round(float(np.median(np.degrees(np.arcsin(np.clip((face * tr).sum(1), -1, 1))) - 24.23)), 2)
    vel = np.gradient(_box(s["neck"], 0.6 / dt), dt, axis=0)
    pt = np.degrees(np.arcsin(np.clip(tr[:, 1], -1, 1))); pv = np.degrees(np.arcsin(np.clip(_nrm(vel)[:, 1], -1, 1)))
    out["trunk_vs_travel"] = round(float(np.mean((pt - pv)[w:n - w])), 2)     # + = nose-up against her travel
    wb = []; el = []
    for sd in "LR":
        d = s["wrist" + sd] - s["pelvis"]; ax = tr
        off = d - ax * (d * ax).sum(1, keepdims=True)
        wb.append(np.abs((off * back).sum(1)))     # side-on: off the trunk's axis toward her belly or back
        el.append(float(elb[sd].mean()))
    out["wrist_off_h"] = round(float(max(wb[0].mean(), wb[1].mean())) / height, 4)
    out["wrist_off_p95_h"] = round(float(max(np.percentile(wb[0], 95), np.percentile(wb[1], 95))) / height, 4)
    out["elbow_min"] = round(min(el), 1); out["elbow_max"] = round(max(el), 1)
    out["elbow_lo"] = round(float(min(np.percentile(elb["L"], 2), np.percentile(elb["R"], 2))), 1)
    out["elbow_hi"] = round(float(max(np.percentile(elb["L"], 98), np.percentile(elb["R"], 98))), 1)
    # ---- the scissor: the feet's separation side-on, and the quickest reversal of a foot or hand
    sep = np.abs(((s["ankleL"] - s["ankleR"]) * back).sum(1))
    out["feet_sep"] = round(float(np.percentile(sep, 99.5)), 4)
    rev = 9.0
    for k in ("ankleL", "ankleR", "wristL", "wristR"):
        y = _box(((s[k] - s["neck"]) * back).sum(1), 0.05 / dt)
        ext = []     # turning points: each a swing of 1.5 cm or more from the last
        hi = lo = y[0]; ih = il = 0; d = 0
        for i in range(1, n):
            if y[i] > hi: hi = y[i]; ih = i
            if y[i] < lo: lo = y[i]; il = i
            if d >= 0 and hi - y[i] > 0.015:     # was rising (or unknown): the top is behind
                ext.append(ih); d = -1; lo = y[i]; il = i
            elif d <= 0 and y[i] - lo > 0.015:
                ext.append(il); d = 1; hi = y[i]; ih = i
        if len(ext) > 2: rev = min(rev, float(np.min(np.diff(ext[1:]))) * dt)
    out["reversal_min_s"] = round(rev, 3)
    return out


def hover_drift(s, dt, win=4.0):
    """a hover: how far each wrist and ankle drifts against the trunk in 'win' seconds, the pelvis' sway under the
    neck, the knees"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    n = len(s["pelvis"]); m = min(n, int(win / dt))
    dr = []
    for k in ("wristL", "wristR", "ankleL", "ankleR"):
        r = _box(_body_rel(s, k), 0.1 / dt)
        dr += [float(np.linalg.norm(np.ptp(r[a:a + m], 0))) for a in range(0, max(1, n - m + 1), max(1, int(0.25 / dt)))]
    pv = _box(s["pelvis"] - s["neck"], 0.1 / dt)
    ps = [float(np.linalg.norm(np.ptp(pv[a:a + m], 0))) for a in range(0, max(1, n - m + 1), max(1, int(0.25 / dt)))]
    kn = [180.0 - _ang(s["hip" + sd], s["knee" + sd], s["ankle" + sd]) for sd in "LR"]
    return {"drift_min": round(min(dr), 4), "drift_max": round(max(dr), 4), "pelvis_sway_min": round(min(ps), 4), "pelvis_sway_max": round(max(ps), 4),
            "knee_p95": round(float(max(np.percentile(kn[0], 95), np.percentile(kn[1], 95))), 1)}


def turn_curve(s, dt):
    """a turn: degrees the head end of the spine (chest -> head) points into the turn past the pelvis end (pelvis ->
    waist), level; and the bank (the shoulders' line against level, + = the inside shoulder down)"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    def hd(v):
        return np.unwrap(np.arctan2(v[:, 0], v[:, 2]))
    def wrap(a):
        return (a + np.pi) % (2 * np.pi) - np.pi
    body = hd(_box(s["neck"] - s["pelvis"], 0.3 / dt))
    sg = np.sign(np.median(np.gradient(_box(body, 1.0 / dt), dt)))
    e = int(0.6 / dt); sl = slice(e, len(body) - e)
    top = hd(s["head"] - s["chest"]); low = hd(s["waist"] - s["pelvis"])
    sh = _nrm(s["shoulderR"] - s["shoulderL"])
    return {"spine_yaw": round(float(np.degrees(np.median(wrap(top - low)[sl] * sg))), 2),
            "bank": round(float(np.degrees(np.median(np.arcsin(np.clip(sh[:, 1], -1, 1))[sl])) * sg), 2)}


# ---------------------------------------------------------------- the wave, the holds, the line (motion hybrid lever 4d)
# The third critique's checks (plans/girl_body/motion_hybrid/lever4c/critique_r3.md): what the film shows, measured
# on the stick figure. Round 3's moving_min / line_break_glide / pp_head_h / grow_min passed while the film failed.

def _pelvis_rel(s, k):
    """a landmark against the pelvis in the trunk's own (instantaneous) frame: m to her right, toward her head, toward her back"""
    ax = _nrm(s["neck"] - s["pelvis"]); rt = _nrm(s["shoulderR"] - s["shoulderL"]); rt = _nrm(rt - ax * (rt * ax).sum(1, keepdims=True))
    bk = np.cross(rt, ax); d = s[k] - s["pelvis"]
    return np.stack([(d * rt).sum(1), (d * ax).sum(1), (d * bk).sum(1)], 1)


def still(s, dt):
    """dead holds: the share of frames where EVERY leg joint (knees, ankles, toes) moves at under 15 % of its own
    peak speed (the 99th percentile over the window: the kick's peak), and the longest such run.
    (r6) The speed is the joint's against the body's kick-free PATH (the pelvis' place averaged over one kick), what
    a camera riding that path shows. Round 4 measured it against the pelvis itself in the trunk's frame; with the bend
    now low in the back (critique r5, section 6) the hips swing 4-5 cm and carry the legs through the slow start of
    the up-kick: against the hips they hardly move there for 0.3 s while on film they rise with them. A real freeze
    (round 3's packets and holds) is still at rest against the path."""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    ev, per = _kick_marks(s, dt)
    path = _box(s["pelvis"], (per if per else 1.25) / dt)
    sp = []
    for k in ("kneeL", "kneeR", "ankleL", "ankleR", "toeL", "toeR"):
        r = _box(s[k] - path, 0.05 / dt)
        sp.append(np.linalg.norm(np.gradient(r, dt, axis=0), axis=1))
    e = int((per if per else 1.25) * 0.5 / dt)
    sp = np.array(sp)[:, e:len(path) - e] if len(path) > 4 * e else np.array(sp)     # (the moving mean's ends are short)
    pk = np.percentile(sp, 99, axis=1, keepdims=True)
    st = (sp < 0.15 * pk).all(0)
    runs = _runs(st)
    rel = []
    for k in ("ankleL", "ankleR", "toeL", "toeR"):     # (the peak speeds stay against the pelvis: the boost's ratio is gated on them)
        r = _box(_pelvis_rel(s, k), 0.05 / dt)
        rel.append(float(np.percentile(np.linalg.norm(np.gradient(r, dt, axis=0), axis=1), 99)))
    return {"still_share": round(float(st.mean()), 3), "still_longest_s": round(max([(b - a) * dt for a, b in runs] or [0.0]), 3),
            "ankle_speed_peak": round(max(rel[0], rel[1]), 3), "toe_speed_peak": round(max(rel[2], rel[3]), 3)}


def wave4(s, dt, height):
    """a travelling window: holds, the wave's travel head to toe, the trunk's bend, the line, the surge, the arms"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    n = len(s["pelvis"]); t = np.arange(n) * dt
    axis, right, back = _frame(s, dt, 2.6)
    out = still(s, dt)
    leg = _sag(_nrm(s["ankleL"] - s["hipL"]), axis, back)
    ev = _sweeps(leg, dt, n)
    if len(ev) < 3:
        out["error"] = "fewer than three kicks found"
        return out
    per = float(np.median(np.diff(t[ev])))
    out["kick_hz"] = round(1.0 / per, 3)
    e = int(0.6 * per / dt) + 1
    inner = [(a, b) for a, b in zip(ev[:-1], ev[1:]) if a >= e and b <= n - e] or list(zip(ev[:-1], ev[1:]))
    out["leg_swing_pp"] = round(float(np.median([np.ptp(_leg_swing(s, dt)[a:b]) for a, b in inner])), 2)     # deg: the leg's line against the shoulder-hip line, a kick (r6: the re-start's measure)
    # the wave's travel: each landmark's heave about its own path (its mean over one kick), the lag of each on the
    # one above it (cross-correlation within +-0.45 of a kick), summed head to toe, as a share of the kick
    chain = ["head", "chest", "pelvis", "knee", "ankle", "toe"]
    hv = {}
    for k in chain:
        q = s[k + "L"] if k + "L" in s else s[k]
        hv[k] = ((q - _box(q, per / dt)) * back).sum(1)
    steps = [_xlag(hv[a], hv[b], dt, 0.45 * per) / per for a, b in zip(chain[:-1], chain[1:])]
    out["lag_steps_cycle"] = [round(x, 3) for x in steps]
    out["lag_step_min_cycle"] = round(min(steps), 3)
    out["head_toe_lag_cycle"] = round(sum(steps), 3)
    out["chest_pelvis_lag_cycle"] = round(steps[1], 3)
    pp = {k: float(np.median([np.ptp(hv[k][a:b]) for a, b in inner])) for k in chain}
    out["pp_m"] = {k: round(v, 4) for k, v in pp.items()}
    gc = ["head", "chest", "pelvis", "knee", "toe"]     # (the ankle and the toe heave alike: the foot is a fin that trails)
    out["grow_min"] = round(min(pp[b] / max(1e-9, pp[a]) for a, b in zip(gc[:-1], gc[1:])), 3)
    # the trunk bends: the pelvis' line (waist -> pelvis) against the rib cage's (neck -> chest), per kick
    rib = _sag(_nrm(s["chest"] - s["neck"]), axis, back); pel = _sag(_nrm(s["pelvis"] - s["waist"]), axis, back)
    out["trunk_bend_pp"] = round(float(np.median([np.ptp((pel - rib)[a:b]) for a, b in inner])), 2)
    # (r6; critique r5 section 6: "the bend sitting low in the back (lumbar and pelvis), not at the chest") the bend
    # split at the mid-back's line (chest -> waist): the chest's share (rib cage against the mid-back) and the low
    # back's (the mid-back against the pelvis' line), each peak to peak a kick
    mb = _sag(_nrm(s["waist"] - s["chest"]), axis, back)
    out["trunk_bend_upper_pp"] = round(float(np.median([np.ptp((mb - rib)[a:b]) for a, b in inner])), 2)
    out["trunk_bend_lower_pp"] = round(float(np.median([np.ptp((pel - mb)[a:b]) for a, b in inner])), 2)
    out["trunk_bend_low_share"] = round(out["trunk_bend_lower_pp"] / max(1e-6, out["trunk_bend_lower_pp"] + out["trunk_bend_upper_pp"]), 3)
    # the line (the kick's mid line is the glide's pose): the thigh against the shoulder-hip line, the toes off that line extended
    def mid(k): return 0.5 * (s[k + "L"] + s[k + "R"])
    tl = _nrm(mid("hip") - mid("shoulder"))
    th = []; to = []
    for sd in "LR":
        th.append(float((_sag(_nrm(s["knee" + sd] - s["hip" + sd]), axis, back) - _sag(tl, axis, back)).mean()))
        d = s["toe" + sd] - mid("hip"); off = d - tl * (d * tl).sum(1, keepdims=True)
        to.append(float((off * back).sum(1).mean()))
    out["thigh_line_mean"] = round(max(th, key=abs), 2)      # deg, + = the thigh toward her back of the trunk's line
    out["toe_line_mean"] = round(max(to, key=abs), 4)        # m, + = the toes toward her back of the line
    # the surge: her speed along her travel rises on the down-kick and eases between (the body's centre, smoothed 0.1 s)
    cm = com(s)
    v = np.linalg.norm(np.gradient(_box(cm, 0.10 / dt), dt, axis=0), axis=1)
    out["speed"] = round(float(v[e:n - e].mean()), 3)
    out["surge_share"] = round(float(np.median([np.ptp(v[a:b]) for a, b in inner])) / max(1e-6, out["speed"]), 4)
    out.update(arms_legs(s, dt))
    return out


def arms_legs(s, dt):
    """the trailing arms and the legs' spread, in the trunk's own frame: the elbow over the shoulder's level toward her
    back (a wing), the elbow's bend, the ankles' distance apart"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    ax = _nrm(s["neck"] - s["pelvis"]); rt = _nrm(s["shoulderR"] - s["shoulderL"]); rt = _nrm(rt - ax * (rt * ax).sum(1, keepdims=True)); bk = np.cross(rt, ax)
    eb = []; el = []; eo = []
    for sd in "LR":
        d = s["elbow" + sd] - s["shoulder" + sd]
        eb.append(float(np.percentile((d * bk).sum(1), 99))); eo.append(float(np.percentile((d * rt).sum(1) * (1 if sd == "R" else -1), 99)))
        el.append(float(np.percentile(180.0 - _ang(s["shoulder" + sd], s["elbow" + sd], s["wrist" + sd]), 99)))
    return {"elbow_dorsal": round(max(eb), 4), "elbow_out": round(max(eo), 4), "elbow_flex_hi": round(max(el), 1),
            "ankle_sep": round(float(np.percentile(np.linalg.norm(s["ankleL"] - s["ankleR"], axis=1), 99)), 4)}


def _best_hz(y, dt, lo=0.15, hi=1.2):
    """the frequency (Hz) of the sine that fits y best"""
    y = y - y.mean(); t = np.arange(len(y)) * dt
    best = (0.0, lo)
    for f in np.arange(lo, hi, 0.005):
        M = np.stack([np.sin(2 * np.pi * f * t), np.cos(2 * np.pi * f * t), np.ones_like(t)], 1)
        c = np.linalg.lstsq(M, y, rcond=None)[0]
        r = y - M @ c
        sc = 1.0 - float((r * r).sum()) / max(1e-12, float((y * y).sum()))
        if sc > best[0]: best = (sc, float(f))
    return best[1], best[0]


def tread(s, dt):
    """a hover as a relaxed tread: the hands scull (path and beat), the elbows are bent, the knees work in turn, the
    trunk is upright and sways slowly"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    out = {}
    wp = []; hz = []; el = []
    for sd in "LR":
        r = _box(_body_rel(s, "wrist" + sd), 0.1 / dt)
        ax = int(np.argmax(np.ptp(r, 0)))
        wp.append(float(np.ptp(r[:, ax]))); hz.append(_best_hz(r[:, ax], dt)[0])
        el.append(180.0 - _ang(s["shoulder" + sd], s["elbow" + sd], s["wrist" + sd]))
    out["wrist_pp_min"] = round(min(wp), 4); out["scull_hz_lo"] = round(min(hz), 3); out["scull_hz_hi"] = round(max(hz), 3)
    out["elbow_lo"] = round(float(min(np.percentile(el[0], 2), np.percentile(el[1], 2))), 1)
    out["elbow_hi"] = round(float(max(np.percentile(el[0], 98), np.percentile(el[1], 98))), 1)
    kn = [_box(180.0 - _ang(s["hip" + sd], s["knee" + sd], s["ankle" + sd]), 0.1 / dt) for sd in "LR"]
    out["knee_range_min"] = round(float(min(np.ptp(kn[0]), np.ptp(kn[1]))), 1)
    a = kn[0] - kn[0].mean(); b = kn[1] - kn[1].mean()
    out["knee_corr"] = round(float((a * b).sum() / max(1e-9, np.sqrt((a * a).sum() * (b * b).sum()))), 3)
    out["knee_alt_pp"] = round(float(np.ptp(kn[0] - kn[1])) * 0.5, 1)     # deg: how far one knee is bent past the other, each way
    out["knee_max"] = round(float(max(kn[0].max(), kn[1].max())), 1)
    el2 = np.degrees(np.arcsin(np.clip(_nrm(s["neck"] - s["pelvis"])[:, 1], -1, 1)))
    out["lean_off_plumb"] = round(float(np.percentile(90.0 - el2, 98)), 1)
    out["lean_pp"] = round(float(np.ptp(_box(el2, 0.2 / dt))), 2)
    spd = []
    for k in ("wristL", "wristR", "ankleL", "ankleR"):
        r = _box(_body_rel(s, k), 0.1 / dt)
        spd.append(float(np.linalg.norm(np.gradient(r, dt, axis=0), axis=1).max()))
    out["limb_speed_max"] = round(max(spd), 3)
    out["ankle_sep"] = round(float(np.percentile(np.linalg.norm(s["ankleL"] - s["ankleR"], axis=1), 99)), 4)
    return out


# ---------------------------------------------------------------- world-space checks (motion hybrid lever 4e, swim round 5)
# The fourth critique's checks (plans/girl_body/motion_hybrid/lever4d/critique_r4.md). Everything here is measured in
# the WORLD (y up, against the pool), not in the body's frame: what a camera fixed to the water sees.

def _mid(s, k):
    return 0.5 * (s[k + "L"] + s[k + "R"]) if k + "L" in s else s[k]


def _kick_marks(s, dt):
    """the kicks of a travelling window: sample indices of each down-sweep's fastest moment (left leg), the period"""
    n = len(s["pelvis"])
    axis, right, back = _frame(s, dt, 2.6)
    leg = _sag(_nrm(s["ankleL"] - s["hipL"]), axis, back)
    ev = _sweeps(leg, dt, n)
    # (r10) the period from the sweeps' fastest moments refined between samples (a parabola through the leg's speed at
    # the three samples about each): taken at whole samples, at 30 Hz the period came out up to 2.7 % off by where the
    # samples fell (the same 120 Hz swim taken every 4th sample: kick_hz 0.789 or 0.811 by the first sample), and every
    # lag measured in cycles with it (the chest's on the head 0.079 or 0.081)
    y = _box(leg, 0.06 / dt); v = np.gradient(y, dt); fe = []
    for i in ev:
        off = 0.0
        if 0 < i < n - 1:
            den = v[i - 1] - 2.0 * v[i] + v[i + 1]
            if abs(den) > 1e-12: off = float(np.clip(0.5 * (v[i - 1] - v[i + 1]) / den, -0.5, 0.5))
        fe.append(i + off)
    per = float(np.median(np.diff(fe))) * dt if len(ev) >= 3 else None
    return ev, per


def world_wave(s, dt):
    """a travelling window, in the world: each landmark's rise and fall about its own path (its height less its mean
    over one kick), head to toe; the chest's lag on the head; the shoulder-hip line's pitch; the kicks' sizes and the
    up-kick's share of the cycle; the wrists against the pelvis"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    n = len(s["pelvis"])
    ev, per = _kick_marks(s, dt)
    if per is None:
        return {"error": "fewer than three kicks found"}
    out = {"kick_hz": round(1.0 / per, 3)}
    e = int(0.6 * per / dt) + 1
    inner = [(a, b) for a, b in zip(ev[:-1], ev[1:]) if a >= e and b <= n - e] or list(zip(ev[:-1], ev[1:]))
    chain = ["head", "chest", "pelvis", "knee", "ankle", "toe"]
    hv = {k: (_mid(s, k) - _box(_mid(s, k), per / dt))[:, 1] for k in chain + ["wrist"]}
    pp = {k: float(np.median([np.ptp(hv[k][a:b]) for a, b in inner])) for k in hv}
    out["w_pp_m"] = {k: round(v, 4) for k, v in pp.items()}
    out["w_head_pp"] = round(float(np.percentile([np.ptp(hv["head"][a:b]) for a, b in inner], 90)), 4)
    gc = ["head", "chest", "pelvis", "knee", "toe"]
    out["w_grow_min"] = round(min(pp[b] / max(1e-9, pp[a]) for a, b in zip(gc[:-1], gc[1:])), 3)
    out["w_chest_lag_cycle"] = round(_xlag(hv["head"], hv["chest"], dt, 0.45 * per) / per, 3)
    out["w_pelvis_lag_cycle"] = round(_xlag(hv["chest"], hv["pelvis"], dt, 0.45 * per) / per, 3)
    tl = _mid(s, "hip") - _mid(s, "shoulder")
    pit = np.degrees(np.arctan2(tl[:, 1], np.hypot(tl[:, 0], tl[:, 2])))
    out["w_trunk_pitch_pp"] = round(float(np.percentile([np.ptp(pit[a:b]) for a, b in inner], 90)), 2)
    # the kicks' sizes: each kick's ankle travel (about the pelvis' own rise and fall), smallest over largest
    rel = hv["ankle"] - hv["pelvis"]
    size = np.array([np.ptp(rel[a:b]) for a, b in inner])
    out["kick_sizes_m"] = [round(float(x), 3) for x in size]
    out["kick_size_var"] = round(float(1.0 - size.min() / max(1e-9, size.max())), 3)
    # the up-kick (the ankle rising against the pelvis) takes longer than the down-kick: its share of the cycle
    v = np.gradient(_box(rel, 0.04 / dt), dt)
    a0, b0 = inner[0][0], inner[-1][1]
    out["up_share"] = round(float((v[a0:b0] > 0).mean()), 3)
    # the trailing arms: the wrists' rise and fall trails the pelvis', and shows
    out["w_wrist_pp"] = round(pp["wrist"], 4)
    out["w_wrist_lag_cycle"] = round(_xlag(hv["pelvis"], hv["wrist"], dt, 0.45 * per) / per, 3)
    return out


def release(s, dt, t_rel):
    """a stick release at t_rel s into the window (2 s of kicking before it, 4 s of drift after): the time her speed
    takes to halve, the kick's size 1.0-1.6 s on over its size before, the legs' line in the drift"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    n = len(s["pelvis"]); t = np.arange(n) * dt
    cm = com(s)
    v = np.linalg.norm(np.gradient(_box(cm, 0.25 / dt), dt, axis=0), axis=1)
    i0 = int(t_rel / dt)
    # (r6: the speed she HAS when she lets go, not the mean of the 1.5 s before: her speed surges 20 % with each kick,
    # and let go in a kick's trough the mean stood 0.6 m/s over it, which read as a quicker halving)
    v0 = float(v[max(0, i0 - int(0.15 / dt)):i0 + int(0.15 / dt)].mean())
    under = np.where(v[i0:] <= 0.5 * v0)[0]
    out = {"v0": round(v0, 3), "half_s": round(float(under[0]) * dt, 3) if len(under) else round((n - i0) * dt, 3),
           "v_1s": round(float(v[min(n - 1, i0 + int(1.0 / dt))]), 3), "v_3s": round(float(v[min(n - 1, i0 + int(3.0 / dt))]), 3)}
    tl = _nrm(_mid(s, "hip") - _mid(s, "shoulder"))
    axis, right, back = _frame(s, dt, 0.3)
    leg = _sag(_nrm(s["ankleL"] - s["hipL"]), axis, back) - _sag(tl, axis, back)
    def size(a, b):
        return float(np.ptp(leg[max(0, int(a / dt)):min(n, int(b / dt))]))
    before = max(size(t_rel - 1.4, t_rel - 0.1), 1e-6)
    out["kick_left"] = round(size(t_rel + 1.0, t_rel + 1.6) / before, 3)
    sl = slice(min(n - 2, int((t_rel + 1.5) / dt)), min(n, int((t_rel + 3.0) / dt)))
    th = []; to = []
    for sd in "LR":
        th.append(float(np.percentile(np.abs(_sag(_nrm(s["knee" + sd] - s["hip" + sd]), axis, back) - _sag(tl, axis, back))[sl], 90)))
        d = s["toe" + sd] - _mid(s, "hip"); off = d - tl * (d * tl).sum(1, keepdims=True)
        to.append(float(np.percentile(np.abs((off * back).sum(1))[sl], 90)))
    out["drift_thigh_line"] = round(max(th), 2); out["drift_toe_line"] = round(max(to), 4)
    return out


def float_hover(s, dt):
    """a hover as a floating, sat-back scull: the trunk's lean from plumb, the thighs forward of the trunk's line, the
    wrists out from the flank, the pelvis' rise and fall in the world and its rate"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    out = {}
    ax = _nrm(s["neck"] - s["pelvis"])
    out["lean_mean"] = round(float(np.degrees(np.arccos(np.clip(ax[:, 1], -1, 1))).mean()), 1)
    rt = _nrm(s["shoulderR"] - s["shoulderL"]); rt = _nrm(rt - ax * (rt * ax).sum(1, keepdims=True)); bk = np.cross(rt, ax)
    out["lean_back"] = round(float(np.degrees(np.arcsin(np.clip((ax * _nrm(np.stack([bk[:, 0], 0 * bk[:, 1], bk[:, 2]], 1))).sum(1), -1, 1))).mean()), 1)     # + = reclined (toward her back)
    th = []
    for sd in "LR":
        d = _nrm(s["knee" + sd] - s["hip" + sd])
        th.append(np.degrees(np.arctan2(-(d * bk).sum(1), -(d * ax).sum(1))))     # + = the thigh toward her belly of the trunk's line extended
    out["thigh_fwd_mean"] = round(float(0.5 * (th[0].mean() + th[1].mean())), 1)
    wo = []
    for sd, sg in (("L", -1.0), ("R", 1.0)):
        flank = np.abs(((s["hip" + sd] - s["pelvis"]) * rt).sum(1)) + 0.04     # (the flank: 4 cm of flesh outside the hip joint)
        wo.append(float((sg * ((s["wrist" + sd] - s["pelvis"]) * rt).sum(1) - flank).mean()))
    out["wrist_out_min"] = round(min(wo), 3)
    y = _box(s["pelvis"][:, 1], 0.3 / dt)
    out["pelvis_rise_pp"] = round(float(np.ptp(y - np.polyval(np.polyfit(np.arange(len(y)), y, 1), np.arange(len(y))))), 4)
    out["pelvis_rise_hz"] = round(_best_hz(y - np.polyval(np.polyfit(np.arange(len(y)), y, 1), np.arange(len(y))), dt, 0.08, 0.8)[0], 3)
    return out


def launch(s, dt, t_in):
    """hover to cruise, the push t_in s into the window: the knees gather and the legs sweep before the trunk has
    tipped 45 deg, and her speed rises with that sweep"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    n = len(s["pelvis"]); i0 = int(t_in / dt)
    ax = _nrm(_box(s["neck"] - s["pelvis"], 0.1 / dt))
    tip = np.degrees(np.arccos(np.clip(ax[:, 1], -1, 1)))
    past = [i for i in range(i0, n) if tip[i] >= 45.0]
    i45 = past[0] if past else n - 1
    kn = _box(0.5 * sum(180.0 - _ang(s["hip" + sd], s["knee" + sd], s["ankle" + sd]) for sd in "LR"), 0.06 / dt)
    ik = i0 + int(np.argmax(kn[i0:i45 + 1]))
    # her speed: her centre of mass's along its path (r8: she turns about it, m02 ATT_PIVOT; r6-r7 took the head's,
    # as the body's centre swung back under a still head as she tipped over, which read as 1 m/s of "speed" before the
    # sweep; now the head swings forward over her centre as she tips)
    v = np.linalg.norm(np.gradient(_box(com(s), 0.12 / dt), dt, axis=0), axis=1)
    # the sweep: from the knees' deepest bend to the legs' first straightening (the knee under 40 % of that bend, or 0.6 s)
    end = [i for i in range(ik, min(n, ik + int(0.8 / dt))) if kn[i] <= 0.4 * kn[ik]]
    ie = end[0] if end else min(n - 1, ik + int(0.6 / dt))
    return {"t45_s": round((i45 - i0) * dt, 3), "gather_knee": round(float(kn[ik]), 1), "gather_gain": round(float(kn[ik] - kn[max(0, i0 - 1)]), 1),
            "sweep_start_s": round((ik - i0) * dt, 3), "sweep_before_45": round((i45 - ik) * dt, 3),
            "tip_at_sweep": round(float(tip[ik]), 1), "v_at_sweep": round(float(v[ik]), 3), "v_gain_sweep": round(float(v[ie] - v[ik]), 3),
            "v_pre_share": round(float(v[ik] / max(1e-6, v[ie])), 3)}


def turn5(s, dt, t_in=None):
    """a turn: the ankles' distance apart across the body (in its own frame), the hands against the belly, the bank,
    and (t_in s into the window the turn begins) how long the head's yaw leads the trunk's"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    ax = _nrm(s["neck"] - s["pelvis"]); rt = _nrm(s["shoulderR"] - s["shoulderL"]); rt = _nrm(rt - ax * (rt * ax).sum(1, keepdims=True)); bk = np.cross(rt, ax)
    d = s["ankleL"] - s["ankleR"]
    out = {"ankle_sep_body": round(float(np.percentile(np.linalg.norm(np.stack([(d * rt).sum(1), (d * bk).sum(1)], 1), axis=1), 99)), 4)}
    ub = []
    for sd in "LR":
        w = s["wrist" + sd] - s["pelvis"]
        lat = np.abs((w * rt).sum(1)); bel = -(w * bk).sum(1)
        ub.append(float(((lat < np.abs(((s["hip" + sd] - s["pelvis"]) * rt).sum(1))) & (bel > 0.02)).mean()))
    out["hand_under_belly"] = round(max(ub), 3)
    if t_in is not None:
        def hd(v):
            return np.unwrap(np.arctan2(v[:, 0], v[:, 2]))
        face = hd(s["crown"] - s["head"]); body = hd(_box(s["chest"] - s["pelvis"], 0.1 / dt))
        i0 = int(t_in / dt)
        f0 = face[max(0, i0 - int(0.5 / dt)):i0].mean(); b0 = body[max(0, i0 - int(0.5 / dt)):i0].mean()
        lead = []
        for deg in (5.0, 10.0, 15.0, 20.0):
            a = np.where(np.abs(face[i0:] - f0) >= np.radians(deg))[0]; b = np.where(np.abs(body[i0:] - b0) >= np.radians(deg))[0]
            if len(a) and len(b): lead.append((b[0] - a[0]) * dt)
        out["head_lead_s"] = round(float(np.median(lead)), 3) if lead else None
    return out



# ---------------------------------------------------------------- the drift's life and end, the re-start, the hover
# from the side, the push-off's lean (motion hybrid lever 4f, swim round 6)
# The fifth critique's checks (plans/girl_body/motion_hybrid/lever4e/critique_r5.md): round 5's release gates passed
# on a frozen pose that ended in a rear-up, and nothing gated the drift's end or the re-start. In the world.

def _hd(v):
    return np.unwrap(np.arctan2(v[:, 0], v[:, 2]))


def _wrap(a):
    return (a + np.pi) % (2 * np.pi) - np.pi


def _tip(s, dt, smooth_s=0.1):
    """the trunk's line (pelvis -> neck) from plumb, deg (0 upright, 90 level)"""
    ax = _nrm(_box(s["neck"] - s["pelvis"], smooth_s / dt))
    return np.degrees(np.arccos(np.clip(ax[:, 1], -1, 1)))


def _head_speed(s, dt, smooth_s=0.25):
    """her speed: the head's along its path (the body's centre swings under the head as her attitude changes)"""
    return np.linalg.norm(np.gradient(_box(s["head"], smooth_s / dt), dt, axis=0), axis=1)


def _com_speed(s, dt, smooth_s=0.25):
    """(r8) her speed: her centre of mass's along its path. Round 8's motor turns her about it (m02 ATT_PIVOT), so the
    head swings about it as her attitude changes: righting into the float the head's speed carries the swing (it reads
    the drift's death 0.5 s early), as launch's did at the push-off"""
    return np.linalg.norm(np.gradient(_box(com(s), smooth_s / dt), dt, axis=0), axis=1)


def _leg_swing(s, dt):
    """the left leg's line (hip -> ankle) against the shoulder-hip line, side-on, deg"""
    tl = _nrm(_mid(s, "hip") - _mid(s, "shoulder"))
    axis, right, back = _frame(s, dt, 0.3)
    return _sag(_nrm(s["ankleL"] - s["hipL"]), axis, back) - _sag(tl, axis, back)


def drift_life(s, dt, t_rel, t_end):
    """a released drift, t_rel .. t_end s into the window (the kick before it, the stick back or the float after):
    the after-kick's size over the kick's, the kick left after it, the arms' float out and back, the body line's
    slow pitch"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    n = len(s["pelvis"])
    def sl(a, b): return slice(max(0, int(a / dt)), min(n, int(b / dt)))
    leg = _leg_swing(s, dt)
    def swing(x):     # (r8: the swing about the leg's line's trend: let go, her legs sag off her kicking line as the stream
        # lets them go, m02 legs, a slow drift of the line that is no kick)
        if len(x) < 3: return float(np.ptp(x))
        k = np.arange(len(x)); return float(np.ptp(x - np.polyval(np.polyfit(k, x, 1), k)))
    before = max(swing(leg[sl(t_rel - 1.4, t_rel - 0.1)]), 1e-6)
    def pp(a, b):     # (r7: a window cut short by the drift's end, t_end; None when nothing of it is left)
        x = leg[sl(a, min(t_end, b))]
        return round(swing(x) / before, 3) if len(x) > 2 else None
    out = {"after_kick": pp(t_rel + 0.45, t_rel + 1.45), "kick_left": pp(t_rel + 2.2, t_rel + 3.2)}
    # the arms: each wrist's place out from the flank (across the body), smoothed; its travel over the drift
    ax = _nrm(s["neck"] - s["pelvis"]); rt = _nrm(s["shoulderR"] - s["shoulderL"]); rt = _nrm(rt - ax * (rt * ax).sum(1, keepdims=True))
    fl = []
    for sd, sg in (("L", -1.0), ("R", 1.0)):
        o = _box(sg * ((s["wrist" + sd] - s["hip" + sd]) * rt).sum(1), 0.2 / dt)[sl(t_rel, t_end)]
        fl.append((float(o.max() - o[0]), float(o.max() - o[-1])))
    out["arm_float_out"] = round(min(f[0] for f in fl), 4)       # m: out from where they lay at the release
    out["arm_float_back"] = round(min(f[1] for f in fl), 4)      # m: and back in by the drift's end
    # (and what of it the side view shows: the wrist's travel in the body's side-on plane (along the axis and toward
    # the belly) against the shoulder, from its mean place over the last kick before the release)
    axis, right, back = _frame(s, dt, 0.3)
    sd_ = []
    for sd in "LR":
        r = s["wrist" + sd] - s["shoulder" + sd]
        q = np.stack([_box((r * axis).sum(1), 0.2 / dt), _box((r * -back).sum(1), 0.2 / dt)], 1)
        q0 = q[sl(t_rel - 1.25, t_rel)].mean(0)
        sd_.append(float(np.linalg.norm(q[sl(t_rel, t_end)] - q0, axis=1).max()))
    out["arm_float_side"] = round(min(sd_), 4)
    tl = _mid(s, "hip") - _mid(s, "shoulder")
    pit = _box(np.degrees(np.arctan2(tl[:, 1], np.hypot(tl[:, 0], tl[:, 2]))), 0.3 / dt)
    lp = sl(t_rel + 1.5, t_end)
    if lp.stop - lp.start > 2:
        out["line_pitch_pp"] = round(float(np.ptp(pit[lp])), 2)
        out["line_pitch_rate"] = round(float(np.abs(np.gradient(pit, dt))[lp].max()), 2)
    else:
        out["line_pitch_pp"] = out["line_pitch_rate"] = None
    return out


def drift_curve(s, dt, t_rel, t_end, v_min=0.0, slip_on=10.0):
    """a drift let go in a turn (t_rel .. t_end s into the window): where her travel points off her body's heading
    (slip_on deg or more), degrees the head turns toward the drift and degrees the spine's head end points toward it
    (r7: v_min, m/s: only while she still drifts that fast; righting into the float about her chest the head's path
    points anywhere, and round 7's float follows the drift within 1.5 s); held_s (r8), how long from the release the
    head stays turned 5 deg or more and the spine curved 3 deg or more toward the side she drifts to as she lets go"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    n = len(s["pelvis"]); a = max(0, int(t_rel / dt)); b = min(n, int(t_end / dt))
    trav = _hd(np.gradient(_box(s["head"], 0.3 / dt), dt, axis=0)); body = _hd(_box(s["neck"] - s["pelvis"], 0.3 / dt))
    slip = _wrap(trav - body)[a:b]
    # (r8) where the head points: its own line (head joint -> crown), as turn_lead's since lever 4c. Prone, with the head
    # in the body's line, the face looks at the sea bed and the nose's level heading is the bank's roll of it (round 8
    # let go in a banked turn: the nose read the head 5 deg away from her drift, the head's line 30-40 deg toward it)
    face_all = _wrap(_hd((s["crown"] if "crown" in s else s["nose"]) - s["head"]) - body)[a:b]
    top = _hd(s["head"] - s["chest"]); low = _hd(s["waist"] - s["pelvis"])
    spine_all = _wrap(top - low)[a:b]
    # (r8; critique r7 item 8: "3-5 deg for about 1 s after letting go out of a turn")
    s0 = np.sign(np.median(slip[:max(1, int(0.3 / dt))]))
    held = next((i for i in range(len(slip)) if face_all[i] * s0 < np.radians(5.0) or spine_all[i] * s0 < np.radians(3.0)), len(slip))
    out = {"slip_deg": round(float(np.degrees(np.abs(slip).max())), 1), "held_s": round(held * dt, 2)}
    on = (np.abs(slip) > np.radians(slip_on)) & (_head_speed(s, dt)[a:b] >= v_min)
    if on.sum() < int(0.5 / dt):
        out.update({"head_to_drift": None, "spine_to_drift": None})
        return out
    sg = np.sign(slip[on])
    out.update({"head_to_drift": round(float(np.degrees(np.median(face_all[on] * sg))), 2),
                "spine_to_drift": round(float(np.degrees(np.median(spine_all[on] * sg))), 2)})
    return out


def turn_exit(s, dt, t_rel, t_end, settle_rate=3.0):
    """(r9; critique r8 fault 3) letting go in a cruising turn, t_rel s into the window (t_end its end): the bank
    (deg, the shoulder line's roll off level; its value at the release, seconds until it is 1 deg under it, its size
    1.2 s on, the largest roll rate in the 3 s after), her heading (the neck-pelvis line's level heading: its rate over
    the 0.2 s before the release, seconds until it is half that, the largest rate in the 0.5 s after over that one,
    the heading's change until it settles, under settle_rate deg/s for 0.3 s, or the trunk passes 45 deg off plumb),
    and the curve then (the side she drifts to as she lets go, her travel off her heading in the first 0.3 s; the
    spine's head end, head -> chest against waist -> pelvis, and the head's line, head joint -> crown, toward it:
    their medians over the second after the heading settles, and the longest both stay 2.5 and 3 deg or more toward
    it, begun within 0.5 s of the settling)"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    n = len(s["pelvis"]); a = max(0, int(round(t_rel / dt))); b = min(n, int(t_end / dt))
    sh = s["shoulderL"] - s["shoulderR"]
    roll = np.degrees(np.arctan2(sh[:, 1], np.linalg.norm(sh[:, [0, 2]], axis=1)))
    rr = np.gradient(_box(roll, 0.15 / dt), dt)
    yb = np.degrees(_hd((s["neck"] - s["pelvis"]) * np.array([1.0, 0.0, 1.0])))
    yr = np.gradient(_box(yb, 0.15 / dt), dt)
    tip = _tip(s, dt, 0.2)
    w2 = max(1, int(0.2 / dt))
    r0s = float(yr[a - w2:a + 1].mean()); sg = np.sign(r0s) or 1.0; r0 = abs(r0s)
    b0 = float(roll[a]); after = range(a, min(b, a + int(3.0 / dt)))
    fall = next((i for i in after if abs(roll[i]) < abs(b0) - 1.0), None)
    half = next((i for i in after if yr[i] * sg < 0.5 * r0), None)
    w3 = max(1, int(0.3 / dt))
    st = next((i for i in after if np.all(np.abs(yr[i:i + w3]) < settle_rate)), None)
    i45 = next((i for i in after if tip[i] < 45.0), after[-1])
    ie = min(i45, st) if st is not None else i45
    out = {"bank_rel": round(abs(b0), 1),
           "bank_fall_s": round((fall - a) * dt, 2) if fall is not None else None,
           "bank_1p2": round(float(abs(roll[min(n - 1, a + int(1.2 / dt))])), 1),
           "roll_rate_max": round(float(np.abs(rr[a:after[-1]]).max()), 1),
           "head_rate_rel": round(r0, 1),
           "head_half_s": round((half - a) * dt, 2) if half is not None else None,
           "head_rate_rise": round(float((yr[a:a + int(0.5 / dt)] * sg).max()) / max(1e-6, r0), 2),
           "head_change": round(float(np.abs(yb[a:ie + 1] - yb[a]).max()), 1),
           "head_settle_s": round((st - a) * dt, 2) if st is not None else None}
    if st is None:
        out.update({"spine_to_drift": None, "head_to_drift": None, "curve_held_s": 0.0})
        return out
    trav = np.degrees(_hd(np.gradient(_box(com(s), 0.25 / dt), dt, axis=0) * np.array([1.0, 0.0, 1.0])))
    slip = (trav - yb + 180.0) % 360.0 - 180.0
    side = np.sign(np.median(slip[a:a + w3])) or 1.0
    top = _hd(s["head"] - s["chest"]); low = _hd(s["waist"] - s["pelvis"])
    spine = np.degrees(_wrap(top - low)) * side
    head = np.degrees(_wrap(_hd(s["crown"] - s["head"]) - np.radians(yb))) * side
    j = slice(st, min(n, st + int(1.0 / dt)))
    # (the longest run of both, begun within 0.5 s of the heading settling: from the settling's own sample, a head turn
    # still growing through 3 deg there counted 0 s for a curve then held 2 s)
    ok = (spine >= 2.5) & (head >= 3.0)
    held_n = 0
    for k0 in range(st, min(b, st + int(0.5 / dt) + 1)):
        if ok[k0] and (k0 == st or not ok[k0 - 1]):
            k1 = next((k for k in range(k0, b) if not ok[k]), b)
            held_n = max(held_n, k1 - k0)
    out.update({"spine_to_drift": round(float(np.median(spine[j])), 2), "head_to_drift": round(float(np.median(head[j])), 2),
                "curve_held_s": round(held_n * dt, 2), "slip_side_deg": round(float(np.abs(slip[a:a + w3]).max()), 1)})
    return out


def settle(s, dt, t_rel):
    """the drift's end, from the release t_rel s into the window to the float: seconds her speed takes from 1.5 to
    0.3 m/s, the trunk's fastest pitch on the way (deg/s), how upright she ends"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    n = len(s["pelvis"]); i0 = int(t_rel / dt)
    v = _com_speed(s, dt)     # (r8: her centre of mass's; the head's in round 6-7, see _com_speed)
    a = np.where(v[i0:] <= 1.5)[0]; b = np.where(v[i0:] <= 0.3)[0]
    tip = _tip(s, dt, 0.2)
    rate = np.abs(np.gradient(tip, dt))
    return {"slow_s": round(float(b[0] - a[0]) * dt, 3) if (len(a) and len(b)) else None,
            "pitch_rate_max": round(float(rate[i0 + int(0.3 / dt):n - int(0.2 / dt)].max()), 1),
            "v_end": round(float(v[n - int(0.5 / dt):].mean()), 3), "tip_end": round(float(tip[n - int(0.5 / dt):].mean()), 1),
            "stop_m": round(float(np.linalg.norm(_box(s["head"], 0.25 / dt)[min(n - 1, i0 + (b[0] if len(b) else n - 1 - i0))] - _box(s["head"], 0.25 / dt)[i0])), 2)}


def restart(s, dt, t_on, kick_ref):
    """the stick comes back in a glide, t_on s into the window: her speed then, the deepest the knees bend in the
    next 1.2 s (no gather), how far the trunk's pitch moves in the next 2 s, the seconds until the legs swing half of
    a cruise kick again (kick_ref deg, the cruise's leg swing)"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    n = len(s["pelvis"]); i0 = int(t_on / dt)
    v = _head_speed(s, dt, 0.12)
    kn = _box(0.5 * sum(180.0 - _ang(s["hip" + sd], s["knee" + sd], s["ankle" + sd]) for sd in "LR"), 0.06 / dt)
    tip = _tip(s, dt)
    leg = _leg_swing(s, dt)
    w = int(0.7 / dt)
    back = [i for i in range(i0, n - w) if np.ptp(leg[i:i + w]) >= 0.5 * kick_ref]
    j = min(n, i0 + int(2.0 / dt))
    return {"v_on": round(float(v[i0]), 3), "knee_max": round(float(kn[i0:min(n, i0 + int(1.2 / dt))].max()), 1),
            "pitch_change": round(float(np.abs(tip[i0:j] - tip[i0]).max()), 1),
            "kick_back_s": round((back[0] - i0) * dt, 3) if back else None,
            "v_1s": round(float(v[min(n - 1, i0 + int(1.0 / dt))]), 3)}


def hover_side(s, dt):
    """a hover from the side: how far the wrists stand forward of the chest's plane (level, toward her front; the
    95th percentile), the feet's slow paddle (each ankle's path against the pelvis, and its beat)"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    ax = _nrm(s["neck"] - s["pelvis"]); rt = _nrm(s["shoulderR"] - s["shoulderL"]); rt = _nrm(rt - ax * (rt * ax).sum(1, keepdims=True))
    fw = -np.cross(rt, ax); fw[:, 1] = 0.0; fw = _nrm(fw)
    out = {"wrist_fwd": round(float(max(np.percentile(((s["wrist" + sd] - s["chest"]) * fw).sum(1), 95) for sd in "LR")), 3)}
    pp = []; hz = []
    for sd in "LR":
        r = _box(_pelvis_rel(s, "ankle" + sd), 0.1 / dt)
        k = int(np.argmax(np.ptp(r, 0)))
        pp.append(float(np.ptp(r[:, k]))); hz.append(_best_hz(r[:, k], dt)[0])
    out["feet_pp_min"] = round(min(pp), 4); out["feet_hz_lo"] = round(min(hz), 3); out["feet_hz_hi"] = round(max(hz), 3)
    return out


def launch_lean(s, dt, t_in):
    """the push-off, t_in s into the window: degrees the trunk leans FORWARD of plumb (toward where she then travels)
    when the sweep starts (the knees' deepest bend), the gather's length, the pelvis' rise in the world from the push
    to the sweep's end (a hop lifts her: measured at the head)"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    n = len(s["pelvis"]); i0 = int(t_in / dt)
    ax = _nrm(_box(s["neck"] - s["pelvis"], 0.1 / dt))
    go = s["head"][min(n - 1, i0 + int(2.5 / dt))] - s["head"][i0]; go[1] = 0.0; go = go / max(1e-9, np.linalg.norm(go))
    lean = np.degrees(np.arctan2((ax * go).sum(1), ax[:, 1]))
    kn = _box(0.5 * sum(180.0 - _ang(s["hip" + sd], s["knee" + sd], s["ankle" + sd]) for sd in "LR"), 0.06 / dt)
    i45 = next((i for i in range(i0, n) if lean[i] >= 60.0), n - 1)
    ik = i0 + int(np.argmax(kn[i0:i45 + 1]))
    ie = min(n - 1, ik + int(0.5 / dt))
    py = _box(s["head"][:, 1], 0.06 / dt)     # (the head: the pelvis swings up under it as she tips over, which is not a hop)
    # (and against the hover's own slow rise and fall, carried on from the half second before the push)
    j = max(0, i0 - int(0.5 / dt))
    py = py - (py[i0] - py[j]) / max(1e-9, (i0 - j) * dt) * (np.arange(n) - i0) * dt
    return {"lean_at_sweep": round(float(lean[ik]), 1), "lean_before": round(float(lean[max(0, i0 - int(0.3 / dt)):i0].mean()), 1),
            "gather_s": round((ik - i0) * dt, 3), "hop_m": round(float(py[i0:ie].max() - py[i0]), 4),
            "lean_rate_max": round(float(np.abs(np.gradient(lean, dt))[i0:min(n, i0 + int(2.0 / dt))].max()), 0)}


def film_framing(path, windows, scale=265.0):
    """(swim r6; critique r5 fault 7: "body centre stays within 60 px of its place through release and re-start") the
    close film camera's framing, from a stick dump's "cam" rows (test_body_stress.gd _film_follow, run unrendered at the
    film's 30 frames a second: [t, the camera's target xyz, its line of sight xyz]): how far the body's centre (as the
    camera takes it: r9 her centre of mass, rounds 6-8 midway from the crown to the feet) stands from the camera's target in the picture's plane, in px at
    the critique's scale (265 px a metre). windows: {name: (t0, t1)} -> {name: worst px, name + "_t": when}"""
    d = json.load(open(path))
    cam = np.asarray(d.get("cam") or [], float)
    if cam.ndim != 2 or len(cam) == 0:
        return {"error": "no camera rows in the dump"}
    rows = np.asarray(d["rows"], float)
    nm = d["names"]
    def pt(k):
        i = nm.index(k)
        return rows[:, 1 + 3 * i: 4 + 3 * i]
    # (r9: the camera frames her centre of mass now, test_body_stress.gd FILM_SEGMENTS; round 6-8's was midway from the
    # crown to the feet)
    bc = com({k: pt(k) for k in nm})
    idx = np.clip(np.searchsorted(rows[:, 0], cam[:, 0] - 1e-6), 0, len(rows) - 1)
    dv = bc[idx] - cam[:, 1:4]
    ax = cam[:, 4:7]
    dp = dv - ax * (dv * ax).sum(1, keepdims=True)
    px = np.linalg.norm(dp, axis=1) * scale
    out = {}
    for k, (t0, t1) in windows.items():
        m = (cam[:, 0] >= t0) & (cam[:, 0] <= t1)
        if not m.any():
            out[k] = None
            continue
        j = int(np.argmax(np.where(m, px, -1.0)))
        out[k] = round(float(px[j]), 1)
        out[k + "_t"] = round(float(cam[j, 0]), 2)
    return out


def light_kicks(s, dt):
    """a cruise: the kicks' sizes (the ankle's travel about the pelvis' own rise), which are light (15 % or more
    under the median of the full ones) and the longest stretch with no light kick in progress, s"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    ev, per = _kick_marks(s, dt)
    if per is None or len(ev) < 4:
        return {"error": "fewer than three kicks found"}
    hv = {k: (_mid(s, k) - _box(_mid(s, k), per / dt))[:, 1] for k in ("ankle", "pelvis")}
    rel = hv["ankle"] - hv["pelvis"]
    size = np.array([np.ptp(rel[a:b]) for a, b in zip(ev[:-1], ev[1:])])
    full = float(np.median(size[size >= np.median(size)]))
    light = size < 0.85 * full
    gaps = []; last = ev[0]
    for (a, b), lt in zip(zip(ev[:-1], ev[1:]), light):
        if lt:
            gaps.append((a - last) * dt); last = b
    gaps.append((ev[-1] - last) * dt)
    return {"light_share": round(float(light.mean()), 3), "light_gap_s": round(float(max(gaps)), 3), "sizes_m": [round(float(x), 3) for x in size]}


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



def rate_agree(path_a, path_b, slices=((7.0, 9.0), (9.0, 11.0), (11.0, 13.0), (13.0, 15.0), (15.0, 17.0), (17.0, 19.0),
                                       (19.0, 21.0), (21.0, 23.0), (23.0, 25.0), (25.0, 27.0), (29.0, 31.0), (31.0, 33.0),
                                       (33.0, 35.0), (35.0, 37.0), (37.0, 39.0), (39.0, 41.0), (41.0, 43.0), (43.0, 45.0),
                                       (45.0, 47.0)), step=0.1):
    """(r10) the same swim at two tick rates (two B101 stick dumps with their film camera rows): her centre of mass's
    mean speed over each slice (its path's length over the slice, sampled every `step` s at the times both dumps hold,
    the push-off, the cruise, the boost, the cruise back from the drift and the turn), and the motor's kick phase (the
    cam rows' kick_ph, cycles) at those times. Returns speed_diff_pct (the largest |a - b| / b over the slices, %),
    kick_ph_diff (the largest |a - b|, cycles) and where they fall"""
    def ld(path):
        d = json.load(open(path))
        rows = np.asarray(d["rows"], float); cam = np.asarray(d.get("cam") or [], float)
        s = {k: rows[:, 1 + 3 * i: 4 + 3 * i] for i, k in enumerate(d["names"])}
        return rows[:, 0], com(s), cam
    ta, ca, ka = ld(path_a)
    tb, cb, kb = ld(path_b)
    if ka.ndim != 2 or kb.ndim != 2 or len(ka) == 0 or len(kb) == 0:
        return {"error": "no camera rows in the dumps"}
    def at(t, x):     # the row at time x (both dumps hold every 0.1 s: 20 Hz every row, 30-120 Hz every 30 Hz frame)
        i = int(np.argmin(np.abs(t - x)))
        return i if abs(t[i] - x) < 1e-3 else None
    worst = (0.0, None)
    per = []
    for a, b in slices:
        xs = np.arange(a, b + 1e-6, step)
        ia = [at(ta, x) for x in xs]; ib = [at(tb, x) for x in xs]
        if None in ia or None in ib:
            return {"error": "the dumps hold no common rows at %.1f-%.1f s" % (a, b)}
        va = float(np.sum(np.linalg.norm(np.diff(ca[ia], axis=0), axis=1))) / (b - a)
        vb = float(np.sum(np.linalg.norm(np.diff(cb[ib], axis=0), axis=1))) / (b - a)
        dpc = 100.0 * (va - vb) / max(1e-6, vb)
        per.append((a, b, round(va, 3), round(vb, 3), round(dpc, 3)))
        if abs(dpc) > abs(worst[0]): worst = (dpc, (a, b))
    xs = np.arange(1.0, min(ka[-1, 0], kb[-1, 0]) - 0.05, step)
    dph = []
    for x in xs:
        i = at(ka[:, 0], x); j = at(kb[:, 0], x)
        if i is not None and j is not None: dph.append((x, ka[i, 13] - kb[j, 13]))
    dmax = max(dph, key=lambda q: abs(q[1])) if dph else (None, float("nan"))
    return {"speed_diff_pct": round(abs(worst[0]), 3), "speed_worst_at": worst[1], "kick_ph_diff": round(abs(float(dmax[1])), 4),
            "kick_ph_worst_at": dmax[0], "slices": per}


def _cam_back(cam_row):
    """(r10) the film camera's distance over its 2.6 m for one camera row (column 17; test_body_stress.gd FILM_IDLE_BACK:
    hanging still the frame widens), 1 for dumps without it"""
    return float(cam_row[17]) if len(cam_row) > 17 else 1.0


def _front_project(pts, cam_row):
    """(r10) points (n, 3) through the critique's front film camera for one camera row ([t, track xyz, axis xyz, ...]):
    screen px at 1280 x 720 (fov 38 deg, 2.6 m off her track, in front of her and to her side)"""
    up = np.array([0.0, 1.0, 0.0]); fpx = 360.0 / np.tan(np.radians(19.0))
    tgt = np.asarray(cam_row[1:4], float) + np.array([0.0, 0.08, 0.0]); sd = _nrm(np.asarray(cam_row[4:7], float))
    c = tgt + (np.cross(up, sd) * 0.90 + sd * 0.44) * (2.6 * _cam_back(cam_row)) + np.array([0.0, 0.10, 0.0])
    f = _nrm(tgt - c); r = _nrm(np.cross(f, up)); u = np.cross(r, f)
    q = np.atleast_2d(pts) - c; depth = q @ f
    return np.stack([640.0 + fpx * (q @ r) / depth, 360.0 - fpx * (q @ u) / depth], -1)


def round10(path, t_push=6.0, t_boost_rel=27.0, t_turn_rel=47.0):
    """(r10) the ninth critique's checks (lever4i/critique_r9.md) on a B101 stick dump with its film camera rows.
    The arms (fault 1): ak_max_s (s: the longest run of the critique's akimbo index, either arm, anywhere: the upper
    arm out over 25 deg (abduction off the trunk's line), the elbow bent over 45 deg and the wrist within 16 cm of the
    iliac crest, the hip joint 8 cm up the trunk and 4 cm out), front_hoh_n (frames of the front film reading
    hand-on-hip, either arm: the elbow 0.18 crown-to-pelvis lengths or more outside the shoulder-hip line, the wrist
    within 0.30 of the hip joint, the screen elbow 130 deg or less), stream_el_max / stream_abd_max (deg: either arm's
    elbow bend and abduction, their most while her centre of mass moves faster than 1.5 m/s), trail_off_p2 / _p98 (cm:
    the trailing wrists off the thigh's axis, hip -> knee, kicking forward faster than 1.5 m/s), trail_el_p2 / _p98
    (deg: the trailing elbows then), st_el_low_max (deg: from letting go at t_turn_rel, either elbow's bend while its
    wrist is below the hip line along the trunk: the shoulder floats the upper arm forward first, the elbow bends once
    the hand has passed the hip line). The settle (fault 6; let go at t_turn_rel): st_10_s (s until the trunk stays
    within 10 deg of its end), st_nod_drop (the righting rate's largest fall before its peak, over its running top: an
    early nod), st_plumb_gap_s (s between the two arms' take-up crossings of plumb on screen) and st_swing_diff (deg:
    their screen angles' largest difference over the next 6 s), st_band_rate_min (deg/s: the arms' least swing on
    screen while within 15 deg of plumb on that crossing), st_band_el_min (deg: the elbows' least bend then),
    st_el_rate_max (deg/s: either elbow's fastest change of bend over the 6 s: a fold is not a swing)"""
    d = json.load(open(path))
    nm = d["names"]; rows = np.asarray(d["rows"], float); cam = np.asarray(d.get("cam") or [], float)
    if cam.ndim != 2 or len(cam) == 0:
        return {"error": "no camera rows in the dump"}
    t = rows[:, 0]; dt = float(d["dt"]); n = len(t)
    at = lambda x: int(np.searchsorted(t, x - 1e-6))
    s = {k: rows[:, 1 + 3 * i: 4 + 3 * i] for i, k in enumerate(nm)}
    out = {}
    up = _nrm(s["neck"] - s["pelvis"])
    lat = s["shoulderL"] - s["shoulderR"]; lat = _nrm(lat - up * (lat * up).sum(1, keepdims=True))     # (the critique's: to her left)
    fwd = np.cross(lat, up); fwd = fwd * np.sign((fwd * (s["nose"] - s["head"])).sum(1, keepdims=True) + 1e-12)
    vc = _com_speed(s, dt, 0.15)
    A = {}
    for sd, sg in (("L", 1.0), ("R", -1.0)):
        ua = s["elbow" + sd] - s["shoulder" + sd]; fa = s["wrist" + sd] - s["elbow" + sd]
        u = _nrm(ua); dn = -(u * up).sum(1); lt = sg * (u * lat).sum(1)
        abd = np.degrees(np.arctan2(lt, dn))
        el = 180.0 - _ang(s["shoulder" + sd], s["elbow" + sd], s["wrist" + sd])
        crest = s["hip" + sd] + 0.08 * up + 0.04 * sg * lat
        dwc = 100.0 * np.linalg.norm(s["wrist" + sd] - crest, axis=1)
        th = _nrm(s["knee" + sd] - s["hip" + sd]); q = s["wrist" + sd] - s["hip" + sd]
        dth = 100.0 * np.linalg.norm(q - th * (q * th).sum(1, keepdims=True), axis=1)
        off = np.degrees(np.arccos(np.clip((_nrm(s["wrist" + sd] - s["shoulder" + sd]) * -up).sum(1), -1, 1)))
        low = ((s["wrist" + sd] - s["hip" + sd]) * up).sum(1) < 0.0
        A[sd] = dict(abd=abd, el=el, ak=(abd > 25.0) & (el > 45.0) & (dwc < 16.0), dth=dth, off=off, low=low)
    ak = A["L"]["ak"] | A["R"]["ak"]
    run = best = 0
    for x in ak:
        run = run + 1 if x else 0; best = max(best, run)
    out["ak_max_s"] = round(best * dt, 3)
    names = ["shoulderL", "elbowL", "wristL", "hipL", "shoulderR", "elbowR", "wristR", "hipR", "pelvis", "neck", "crown"]
    hoh = 0
    for k in range(len(cam)):
        i = min(n - 1, at(float(cam[k, 0])))
        S = dict(zip(names, _front_project(np.array([s[x][i] for x in names]), cam[k])))
        bsc = np.linalg.norm(S["crown"] - S["pelvis"]); mid = 0.5 * (S["neck"] + S["pelvis"])
        for sd in "LR":
            sh, eb, wr, hp = S["shoulder" + sd], S["elbow" + sd], S["wrist" + sd], S["hip" + sd]
            ax2 = _nrm(hp - sh); n2 = np.array([-ax2[1], ax2[0]]); sgn = np.sign((sh - mid) @ n2) or 1.0
            a_, b_ = sh - eb, wr - eb
            ang = np.degrees(np.arccos(np.clip(a_ @ b_ / max(1e-9, np.linalg.norm(a_) * np.linalg.norm(b_)), -1, 1)))
            if ((eb - sh) @ n2) * sgn >= 0.18 * bsc and np.linalg.norm(wr - hp) <= 0.30 * bsc and ang <= 130.0:
                hoh += 1; break
    out["front_hoh_n"] = hoh
    fast = vc > 1.5
    out["stream_el_max"] = round(float(max(A[sd]["el"][fast].max() for sd in "LR")), 1) if fast.any() else None
    out["stream_abd_max"] = round(float(max(A[sd]["abd"][fast].max() for sd in "LR")), 1) if fast.any() else None
    ki = np.interp(t, cam[:, 0], cam[:, 15])
    tr = fast & (ki > 0.5)
    if tr.any():
        dth = np.concatenate([A[sd]["dth"][tr] for sd in "LR"]); elt = np.concatenate([A[sd]["el"][tr] for sd in "LR"])
        out["trail_off_p2"] = round(float(np.percentile(dth, 2)), 1); out["trail_off_p98"] = round(float(np.percentile(dth, 98)), 1)
        out["trail_el_p2"] = round(float(np.percentile(elt, 2)), 1); out["trail_el_p98"] = round(float(np.percentile(elt, 98)), 1)
    r0 = at(t_turn_rel)
    lows = [A[sd]["el"][r0:][A[sd]["low"][r0:]] for sd in "LR"]
    lows = [x for x in lows if len(x)]
    out["st_el_low_max"] = round(float(max(x.max() for x in lows)), 1) if lows else 0.0
    # ---- the settle (fault 6), let go at t_turn_rel: the trunk's signed pitch on screen's plane (round9's)
    fc = np.cross(s["shoulderL"] - s["shoulderR"], np.array([0.0, 1.0, 0.0]))
    fc = fc * np.sign((fc * (s["nose"] - s["head"])).sum(1, keepdims=True) + 1e-12); fc[:, 1] = 0.0; fc = _nrm(fc)
    tv = s["neck"] - s["pelvis"]
    ts = _box(np.degrees(np.arctan2((tv * fc).sum(1), tv[:, 1])), 0.08 / dt)
    rate = -_box(np.gradient(ts, dt), 0.15 / dt)
    ip = r0 + int(np.argmax(rate[r0:]))
    fin = float(np.median(ts[max(r0, n - int(1.0 / dt)):]))
    far = [i for i in range(r0, n) if abs(ts[i] - fin) >= 10.0]
    out["st_10_s"] = round(((far[-1] + 1) if far else r0) * dt - r0 * dt, 2)     # s from letting go until the trunk stays within 10 deg of its end
    top = drop = 0.0
    for i in range(r0, ip + 1):     # the righting rate's largest fall before its peak, over its running top (once that is 3 deg/s or more)
        top = max(top, float(rate[i]))
        if top >= 3.0: drop = max(drop, (top - float(rate[i])) / top)
    out["st_nod_drop"] = round(drop, 3)
    cm = _film_rows(t, cam)
    S2 = {k: _film_project(s[k], cm) for k in ("head", "nose", "shoulderL", "shoulderR", "wristL", "wristR")}
    fw = np.sign(_box(S2["nose"][:, 0] - S2["head"][:, 0], 0.3 / dt)); fw[fw == 0] = 1.0
    arm = {sd: np.degrees(np.arctan2((S2["wrist" + sd] - S2["shoulder" + sd])[:, 0] * fw, (S2["wrist" + sd] - S2["shoulder" + sd])[:, 1])) for sd in "LR"}
    rs = {sd: np.gradient(_box(arm[sd], 0.15 / dt), dt) for sd in "LR"}
    cross = {}; band_rate = []; band_el = []
    for sd in "LR":
        j = next((i for i in range(r0 + 1, n) if arm[sd][i - 1] < 0.0 <= arm[sd][i]), None)     # the take-up's crossing of plumb (on screen, forward)
        if j is None: continue
        cross[sd] = t[j]
        a = j; b = j
        while a > r0 and abs(arm[sd][a - 1]) < 15.0: a -= 1
        while b < n - 1 and abs(arm[sd][b + 1]) < 15.0: b += 1
        band_rate.append(float(rs[sd][a:b + 1].min())); band_el.append(float(A[sd]["el"][a:b + 1].min()))
    out["st_plumb_gap_s"] = round(abs(cross["L"] - cross["R"]), 3) if len(cross) == 2 else None
    e1 = min(n, at(t_turn_rel + 6.0))
    out["st_swing_diff"] = round(float(np.abs(arm["L"][r0:e1] - arm["R"][r0:e1]).max()), 1)
    out["st_band_rate_min"] = round(min(band_rate), 1) if band_rate else None
    out["st_band_el_min"] = round(min(band_el), 1) if band_el else None
    # (the critique's "the two arms' plumb crossings 0.15 s or more apart, OR their swings differ by 10 deg or more":
    # 1 or more passes)
    g_ = out["st_plumb_gap_s"] if out["st_plumb_gap_s"] is not None else 0.0
    out["st_unmirrored"] = round(max(g_ / 0.15, out["st_swing_diff"] / 10.0), 3)
    out["st_el_rate_max"] = round(float(max(np.abs(np.gradient(_box(A[sd]["el"], 0.1 / dt), dt))[r0:e1].max() for sd in "LR")), 1)
    out.update(_po_kick(s, t, dt, t_push))
    out.update(_bank_in(s, t, dt, 34.0, t_turn_rel))
    out.update(_film_r10(s, t, cam))
    return out


def _side_project(pts, cam_row):
    """(r10) points (n, 3) through the side film camera for one camera row ([t, track xyz, axis xyz, ...]): screen px
    at 1280 x 720 as test_body_stress.gd films it (fov 38 deg, 2.6 m out along the axis, 0.10 m up, looking at the
    track 0.08 m up; _film_project, round 8's, is 2.3 m and 900 px)"""
    up = np.array([0.0, 1.0, 0.0]); fpx = 360.0 / np.tan(np.radians(19.0))
    tgt = np.asarray(cam_row[1:4], float) + np.array([0.0, 0.08, 0.0]); sd = _nrm(np.asarray(cam_row[4:7], float))
    c = tgt + sd * (2.6 * _cam_back(cam_row)) + np.array([0.0, 0.10, 0.0])
    f = _nrm(tgt - c); r = _nrm(np.cross(f, up)); u = np.cross(r, f)
    q = np.atleast_2d(pts) - c; depth = q @ f
    return np.stack([640.0 + fpx * (q @ r) / depth, 360.0 - fpx * (q @ u) / depth], -1)


def _film_r10(s, t, cam, hover=(0.7, 5.8), float_w=(51.5, 57.0)):
    """(r10; critique r9 fault 7) the film camera as the critique measured it, per film frame (the camera rows, 30 a
    second): cam_kbob_cruise_cm / _boost_cm / _cruise2_cm (cm: the camera target's height less its mean over one kick,
    a centred box a kick long, peak to peak, over 11-15, 19-25 and 31-34 s; the kick's length from the motor's phase in
    the rows), cam_idle_head_px (px: the head's screen height's range in the hover, side film), cam_toe_hover_px /
    _float_px and cam_front_toe_hover_px / _float_px (px: the lower toe's lowest screen point in the hover and the
    float, side and front films; the frame is 720 px tall), cam_side_headroom_px / cam_front_headroom_px (px: the
    head's top's least screen height on each film under the critique's y = 58 crop line), cam_slide_px (INFO, px: the body's centre of mass's (as the
    critique's: segment masses) largest move on the side film in any 0.2 s: cam_slide_boost_px over the boost, 19-26.5 s,
    and cam_slide_rel_px over its release, 26.5-29 s, the critique's window; with the times they start, _t)"""
    out = {}
    ct = cam[:, 0]; nr = len(ct)
    ix = np.array([min(len(t) - 1, int(np.searchsorted(t, x - 1e-6))) for x in ct])
    def box(y, n):
        k = np.ones(n) / n
        return np.convolve(np.pad(y, (n // 2, n // 2), mode="edge"), k, "valid")
    cdt = float(np.median(np.diff(ct)))
    for nm_, a, b in (("cruise", 11.0, 15.0), ("boost", 19.0, 25.0), ("cruise2", 31.0, 34.0)):
        m = (ct >= a) & (ct <= b)
        if m.sum() < 10:
            out["cam_kbob_%s_cm" % nm_] = None; continue
        i0, i1 = np.where(m)[0][[0, -1]]
        per = (ct[i1] - ct[i0]) / max(1e-6, cam[i1, 13] - cam[i0, 13])
        n = int(round(per / cdt)) | 1
        y = cam[:, 2]
        out["cam_kbob_%s_cm" % nm_] = round(float(100.0 * np.ptp((y - box(y, n))[m])), 2)
    side = {k: np.array([_side_project(s[k][ix[j]], cam[j])[0] for j in range(nr)]) for k in ("head", "toeL", "toeR")}
    hv = (ct >= hover[0]) & (ct <= hover[1]); fl = (ct >= float_w[0]) & (ct <= float_w[1])
    out["cam_idle_head_px"] = round(float(np.ptp(side["head"][hv, 1])), 1)
    toe = np.maximum(side["toeL"][:, 1], side["toeR"][:, 1])
    out["cam_toe_hover_px"] = round(float(toe[hv].max()), 1); out["cam_toe_float_px"] = round(float(toe[fl].max()), 1)
    # the head's top: 5 cm out from the crown along the head (the films' silhouettes: within 2 px of it on the side
    # film, 5 px under it on the front, upright in the settle and the float, rounds 9 and 10)
    htop = s["crown"] + _nrm(s["crown"] - s["head"]) * 0.05
    fr = np.array([_front_project(np.array([htop[ix[j]], s["toeL"][ix[j]], s["toeR"][ix[j]]]), cam[j]) for j in range(nr)])
    ftoe = np.maximum(fr[:, 1, 1], fr[:, 2, 1])
    out["cam_front_toe_hover_px"] = round(float(ftoe[hv].max()), 1); out["cam_front_toe_float_px"] = round(float(ftoe[fl].max()), 1)
    out["cam_front_headroom_px"] = round(float(fr[:, 0, 1].min()) - 58.0, 1)
    sh = np.array([_side_project(htop[ix[j]], cam[j])[0] for j in range(nr)])
    out["cam_side_headroom_px"] = round(float(sh[:, 1].min()) - 58.0, 1)
    seg = lambda a, b: 0.5 * (s[a] + s[b])
    com = (0.08 * s["head"] + 0.50 * seg("pelvis", "chest")
           + 0.027 * (seg("shoulderL", "elbowL") + seg("shoulderR", "elbowR")) + 0.022 * (seg("elbowL", "wristL") + seg("elbowR", "wristR"))
           + 0.10 * (seg("hipL", "kneeL") + seg("hipR", "kneeR")) + 0.061 * (seg("kneeL", "ankleL") + seg("kneeR", "ankleR"))) / 1.0
    com = com / (0.08 + 0.50 + 0.054 + 0.044 + 0.20 + 0.122)
    sc = np.array([_side_project(com[ix[j]], cam[j])[0] for j in range(nr)])
    w = max(1, int(round(0.2 / cdt)))
    mv = np.linalg.norm(sc[w:] - sc[:-w], axis=1)
    for nm_, a, b in (("boost", 19.0, 26.5), ("rel", 26.5, 29.0)):
        bm = (ct[:-w] >= a) & (ct[:-w] <= b)
        out["cam_slide_%s_px" % nm_] = round(float(mv[bm].max()), 1) if bm.any() else None
        out["cam_slide_%s_t" % nm_] = round(float(ct[:-w][bm][np.argmax(mv[bm])]), 2) if bm.any() else None
    return out


def _bank_in(s, t, dt, t0, t1):
    """(r10) the ninth critique's fault 4, the turn's entry (a cruising turn steered from t0 s, let go at t1): the bank
    (the shoulders' line against level, + the inside shoulder down, over 0.1 s) from where it passes 2 deg into the
    turn to its first top: bank_in_rate_max (deg/s: its fastest roll in), bank_in_25_s (s from 2 to 25 deg)"""
    at = lambda x: int(np.searchsorted(t, x - 1e-6))
    i0, i1 = at(t0), at(t1)
    sh = _nrm(s["shoulderR"] - s["shoulderL"]); bank = np.degrees(np.arcsin(np.clip(sh[:, 1], -1, 1)))
    sg = np.sign(np.median(bank[(i0 + i1) // 2:i1])) or 1.0
    b = _box(bank * sg, 0.1 / dt); rate = np.gradient(b, dt)
    j2 = next((i for i in range(i0, i1) if b[i] >= 2.0), None)
    if j2 is None:
        return {"bank_in_rate_max": None, "bank_in_25_s": None}
    j25 = next((i for i in range(j2, i1) if b[i] >= 25.0), None)
    jp = j2 + int(np.argmax(b[j2:min(i1, j2 + int(3.0 / dt))]))
    return {"bank_in_rate_max": round(float(rate[j2:jp + 1].max()), 1),
            "bank_in_25_s": round(float((j25 - j2) * dt), 2) if j25 is not None else None}


def _po_kick(s, t, dt, t_push):
    """(r10) the ninth critique's fault 2, the push-off's kick (the stick on t_push): the toes' offset off the
    shoulder-hip line (cm, + down past it, toward her belly) from the legs' coming into her line (the hips' bend under
    10 deg: the unfold out of the hover done) to the trunk passing 80 deg forward. po_toe_pp (cm: the largest swing
    between two turns of the toes there: a full visible kick), po_down1_tip (deg: the trunk's pitch as the first
    downbeat starts, the toes' first turn there with a swing down of 8 cm or more after it), po_hip_lead_s (s: the
    hips' bend peaking before the toes on that downbeat: the wave led from the hip), po_steps / po_steps_unled (the
    speed steps after the arms' pull, 0.8 s on, to the trunk 80 deg and 0.3 s more: the centre of mass's acceleration
    peaking at 1 m/s2 or more; and those with no visible downbeat: the toes 8 cm or more down past the line from 0.15 s
    before the step's onset (its acceleration under 30 % of its peak) to its peak)"""
    n = len(t)
    at = lambda x: int(np.searchsorted(t, x - 1e-6))
    i0 = at(t_push); i1 = min(n - 1, at(t_push + 4.0))
    tip = _tip(s, dt, 0.1)
    sh = 0.5 * (s["shoulderL"] + s["shoulderR"]); hp = 0.5 * (s["hipL"] + s["hipR"]); toe = 0.5 * (s["toeL"] + s["toeR"])
    ax_ = _nrm(hp - sh); nr = _nrm(np.cross(_nrm(s["shoulderL"] - s["shoulderR"]), ax_))
    nr = nr * np.sign((nr * (s["nose"] - s["head"])).sum(1, keepdims=True) + 1e-12)
    toff = _box(100.0 * ((toe - hp) * nr).sum(1), 0.05 / dt)
    axb, _rt, bkb = _trunk_frame(s)
    hipf = _box(0.5 * (_hip_flex(s, "L", axb, bkb) + _hip_flex(s, "R", axb, bkb)), 0.05 / dt)
    a80 = next((i for i in range(i0, i1) if tip[i] >= 80.0), i1)
    u0 = next((i for i in range(i0, a80) if hipf[i] < 10.0), a80)
    d = np.sign(np.diff(toff))
    ext = [i for i in range(max(u0, 1), min(a80, n - 1)) if d[i - 1] != 0 and d[i] != d[i - 1]]
    out = {}
    sw = [abs(toff[ext[k + 1]] - toff[ext[k]]) for k in range(len(ext) - 1)]
    out["po_toe_pp"] = round(float(max(sw)), 1) if sw else 0.0
    out["po_down1_tip"] = None; out["po_hip_lead_s"] = None
    for k in range(len(ext) - 1):
        if toff[ext[k + 1]] - toff[ext[k]] >= 8.0:
            out["po_down1_tip"] = round(float(tip[ext[k]]), 1)
            ip = ext[k + 1]
            hpk = [i for i in range(max(1, ext[k] - int(0.4 / dt)), ip + 1) if hipf[i] >= hipf[i - 1] and hipf[i] >= hipf[min(n - 1, i + 1)]]
            if hpk: out["po_hip_lead_s"] = round(float((ip - hpk[-1]) * dt), 3)
            break
    vc = _com_speed(s, dt, 0.15); ac = _box(np.gradient(vc, dt), 0.1 / dt)
    b0 = at(t_push + 0.8); b1 = min(n - 2, a80 + int(0.3 / dt))
    steps = [i for i in range(b0, b1) if ac[i] >= 1.0 and ac[i] >= ac[i - 1] and ac[i] > ac[i + 1]]
    unled = 0
    for i in steps:
        on = i
        while on > b0 - int(0.5 / dt) and ac[on] >= 0.3 * ac[i]: on -= 1
        w = toff[max(0, on - int(0.15 / dt)):i + 1]
        down = max(float(w[j] - w[:j + 1].min()) for j in range(len(w)))
        if not (down >= 8.0 and w.max() >= 0.0): unled += 1
    out["po_steps"] = len(steps); out["po_steps_unled"] = unled
    out["po_step_t"] = [round(float(t[i]), 2) for i in steps]
    return out

def round11(path, t_push=6.0, t_turn_rel=47.0):
    """(r11) the tenth critique's checks (lever4j/critique_r10.md sections 3 and 5) on a B101 stick dump.
    The push-off's legs (fault 1 (a), gated per foot: the mean of both feet passed a 31 cm scissor): each toe's offset
    off the trunk's line (cm, the trunk's normal in the vertical plane, as the critique's), over the tip, t_push + 0.5 to
    + 1.8 s: po_feet_split_cm (the two toes' largest difference) and po_feet_lag_s (s the right toe trails the left: the
    peak of their correlation within 0.5 s; |lag| is gated). The turn's entry (fault 2; the stick steering from 35 s, the
    window 34.8-37 s): the heading (the trunk's line, neck - pelvis, in the level plane, off its value at 34.8 s) and the
    bank (the shoulders' line against level): po... bank_at_head10 (deg: the bank when the heading has turned 10 deg),
    head_at_bank15 (deg: the heading turned when the bank reaches 15), bank50_lag_s (s from the heading rate passing 17
    deg/s, half its turn's, to the bank passing 18 deg, half its own; both over 0.15 s). The settle's arms (fault 5; let
    go at t_turn_rel, to the dump's end): st_fa_down_s (s: either forearm's, elbow -> wrist, longest run within 25 deg
    of straight down), st_cross_gap_s (s between the two arms' crossings of plumb on the side film, the take-up's: as
    round10's st_plumb_gap_s) and st_cross_diff (deg: the two arms' screen angles' largest difference from 0.25 s before
    the first crossing to 0.25 s after the second), st_cross_ok (the critique's either: max(gap / 0.15, diff / 10))"""
    d = json.load(open(path))
    nm = d["names"]; rows = np.asarray(d["rows"], float); cam = np.asarray(d.get("cam") or [], float)
    t = rows[:, 0]; dt = float(d["dt"]); n = len(t)
    at = lambda x: int(np.searchsorted(t, x - 1e-6))
    s = {k: rows[:, 1 + 3 * i: 4 + 3 * i] for i, k in enumerate(nm)}
    out = {}
    # ---- the push-off's feet
    ax = _nrm(s["pelvis"] - s["neck"]); up = np.array([0.0, 1.0, 0.0])
    nr = _nrm(np.cross(np.cross(ax, up), ax))
    toe = {}
    for sd in "LR":
        q = s["toe" + sd] - s["pelvis"]; q = q - ax * (q * ax).sum(1, keepdims=True)
        toe[sd] = 100.0 * (q * nr).sum(1)
    i0, i1 = at(t_push + 0.5), at(t_push + 1.8)
    L = toe["L"][i0:i1 + 1]; R = toe["R"][i0:i1 + 1]
    out["po_feet_split_cm"] = round(float(np.abs(L - R).max()), 1)
    Lc = L - L.mean(); Rc = R - R.mean(); m = len(Lc)
    lags = np.arange(-int(0.5 / dt), int(0.5 / dt) + 1)
    cc = [float(np.corrcoef(Lc[max(0, -k):m - max(0, k)], Rc[max(0, k):m - max(0, -k)])[0, 1]) for k in lags]
    out["po_feet_lag_s"] = round(float(lags[int(np.argmax(cc))] * dt), 3)
    out["po_feet_lag_abs_s"] = abs(out["po_feet_lag_s"])
    # ---- the turn's entry
    def yaw_deg(v):
        return np.degrees(np.unwrap(np.arctan2(v[:, 0], v[:, 2])))
    body = s["neck"] - s["pelvis"]
    yb = yaw_deg(np.stack([body[:, 0], 0.0 * t, body[:, 2]], 1))
    sh = s["shoulderL"] - s["shoulderR"]
    roll = np.abs(np.degrees(np.arctan2(sh[:, 1], np.linalg.norm(sh[:, [0, 2]], axis=1))))
    mw = max(3, int(round(0.15 / dt))) | 1
    def sm(x, k):
        kk = np.ones(k) / k
        return np.convolve(np.pad(x, k // 2, mode="edge"), kk, "valid")
    yr = np.abs(sm(np.gradient(sm(yb, mw), t), mw))
    w = np.where((t >= 34.8) & (t <= 37.0))[0]
    base = yb[w[0]]
    first = lambda c: next((int(i) for i in w if c[i]), None)
    b15 = first(roll > 15.0); b18 = first(roll > 18.0); y10 = first(np.abs(yb - base) > 10.0); h50 = first(yr > 17.0)
    out["bank_at_head10"] = round(float(roll[y10]), 1) if y10 is not None else None
    out["head_at_bank15"] = round(float(abs(yb[b15] - base)), 1) if b15 is not None else None
    out["bank50_lag_s"] = round(float(t[b18] - t[h50]), 3) if (b18 is not None and h50 is not None) else None
    # ---- the settle's arms
    r0 = at(t_turn_rel)
    dn = np.array([0.0, -1.0, 0.0])
    best = 0.0
    for sd in "LR":
        fa = _nrm(s["wrist" + sd] - s["elbow" + sd])
        down = np.degrees(np.arccos(np.clip((fa * dn).sum(1), -1.0, 1.0))) < 25.0
        run = 0
        for x in down[r0:]:
            run = run + 1 if x else 0; best = max(best, run * dt)
    out["st_fa_down_s"] = round(best, 3)
    if cam.ndim == 2 and len(cam):
        cm = _film_rows(t, cam)
        S2 = {k: _film_project(s[k], cm) for k in ("head", "nose", "shoulderL", "shoulderR", "wristL", "wristR")}
        fw = np.sign(_box(S2["nose"][:, 0] - S2["head"][:, 0], 0.3 / dt)); fw[fw == 0] = 1.0
        arm = {sd: np.degrees(np.arctan2((S2["wrist" + sd] - S2["shoulder" + sd])[:, 0] * fw, (S2["wrist" + sd] - S2["shoulder" + sd])[:, 1])) for sd in "LR"}
        cross = {}
        for sd in "LR":
            j = next((i for i in range(r0 + 1, n) if arm[sd][i - 1] < 0.0 <= arm[sd][i]), None)
            if j is not None: cross[sd] = j
        if len(cross) == 2:
            ja, jb = min(cross.values()), max(cross.values())
            out["st_cross_gap_s"] = round(float((jb - ja) * dt), 3)
            a_, b_ = max(r0, ja - int(0.25 / dt)), min(n, jb + int(0.25 / dt) + 1)
            out["st_cross_diff"] = round(float(np.abs(arm["L"][a_:b_] - arm["R"][a_:b_]).max()), 1)
            out["st_cross_ok"] = round(max(out["st_cross_gap_s"] / 0.15, out["st_cross_diff"] / 10.0), 3)
        else:
            out["st_cross_gap_s"] = None; out["st_cross_diff"] = None; out["st_cross_ok"] = None
    return out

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



# ---------------------------------------------------------------- the settle into the float, the float itself, the
# arms let go in a turn, the push-off's turn, the boost's sweep, the cruise's travel per kick (motion hybrid lever 4g,
# swim round 7). The sixth critique's checks (plans/girl_body/motion_hybrid/lever4f/critique_r6.md): round 6's
# settle gates passed a constant-rate pivot into a standing pose; nothing gated the rate's shape, the legs' lead, the
# arrival, the time and distance to the float, the float's posture, the floated arm's elbow or the push-off's speed.

def _hip_flex(s, sd, ax, bk):
    """deg: the thigh forward (toward her belly) of the trunk's line extended (0 in line)"""
    d = _nrm(s["knee" + sd] - s["hip" + sd])
    return np.degrees(np.arctan2(-(d * bk).sum(1), -(d * ax).sum(1)))


def _trunk_frame(s):
    ax = _nrm(s["neck"] - s["pelvis"]); rt = _nrm(s["shoulderR"] - s["shoulderL"]); rt = _nrm(rt - ax * (rt * ax).sum(1, keepdims=True))
    return ax, rt, np.cross(rt, ax)


def _knees(s):
    return 0.5 * sum(180.0 - _ang(s["hip" + sd], s["knee" + sd], s["ankle" + sd]) for sd in "LR")


def settle_shape(s, dt, t_rel):
    """let go at t_rel s into the window, she settles into the float: the trunk's pitch rate (deg/s, from the trunk's
    line smoothed over 0.2 s, then over 0.1 s): its peak, how long it rises to it (from under 15 % of the peak) and
    falls from it (to under 15 %), the longest span within 15 % of it (a plateau); the hips' and knees' bend when the
    trunk passes 60 deg off plumb (the legs lead); band_share, that span x the peak over the rise's whole sweep
    (deg; a Gaussian bell 0.45, a flat plateau 1); the arrival: seconds the rate takes from 20 to 5 deg/s after the
    peak, and how far the trunk goes past its end (deg); the drift's death (seconds from 0.3 to 0.05 m/s); seconds and
    metres from the release to the float (the trunk within 10 deg of its end, and staying), and her speed when the
    rise starts (the trunk 5 deg up from where it lay in the glide)"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    n = len(s["pelvis"]); i0 = int(t_rel / dt)
    tip = _tip(s, dt, 0.2)
    rate = _box(np.gradient(tip, dt), 0.1 / dt)
    up = np.maximum(0.0, -rate)     # the rise: the trunk's tip from plumb falling
    j0 = i0 + int(0.3 / dt)
    ip = j0 + int(np.argmax(up[j0:n - int(0.2 / dt)])); pk = float(up[ip])
    a = ip
    while a > j0 and up[a] > 0.15 * pk: a -= 1
    b = ip
    while b < n - 1 and up[b] > 0.15 * pk: b += 1
    on = up[j0:] >= 0.85 * pk; best = run = 0
    for x in on:
        run = run + 1 if x else 0; best = max(best, run)
    # the plateau's share: that span times the peak over the whole rise (deg): a bell (a Gaussian) 0.45, a plateau 1
    band_share = best * dt * pk / max(1e-6, float(up[j0:].sum() * dt))
    end = float(tip[n - int(0.5 / dt):].mean())
    ax, rt, bk = _trunk_frame(s)
    hip = 0.5 * (_hip_flex(s, "L", ax, bk) + _hip_flex(s, "R", ax, bk)); kn = _knees(s)
    i60 = next((i for i in range(i0, n) if tip[i] <= 60.0), n - 1)
    i20 = max([i for i in range(ip, n) if up[i] >= 20.0] or [ip])
    i5 = next((i for i in range(i20, n) if up[i] <= 5.0), n - 1)
    v = _com_speed(s, dt)     # (r8: her centre of mass's; the head's in round 7, see _com_speed)
    k03 = next((i for i in range(i0, n) if v[i] <= 0.3), n - 1); k005 = next((i for i in range(k03, n) if v[i] <= 0.05), n - 1)
    far = [i for i in range(i0, n) if abs(tip[i] - end) > 10.0]
    ifl = (far[-1] + 1) if far else i0
    # where she lay in the glide: the trunk's lowest (most prone) in the first 1.5 s (let go in a turn, the bank's
    # unwinding first lays the line down a few degrees)
    ig = i0 + int(np.argmax(tip[i0:min(n, i0 + int(1.5 / dt))]))
    tip0 = float(tip[ig])
    ir = next((i for i in range(ig, n) if tip[i] <= tip0 - 5.0), n - 1)
    hp = _box(s["head"], 0.25 / dt); cp = _box(com(s), 0.25 / dt)
    return {"float_m_com": round(float(np.linalg.norm(cp[min(ifl, n - 1)] - cp[i0])), 2), "rate_peak": round(pk, 1), "rate_rise_s": round((ip - a) * dt, 3), "rate_fall_s": round((b - ip) * dt, 3),
            "rate_band_s": round(best * dt, 3), "band_share": round(band_share, 3), "hip_at_60": round(float(hip[i60]), 1), "knee_at_60": round(float(kn[i60]), 1),
            "ease_20_5_s": round((i5 - i20) * dt, 3), "overshoot": round(max(0.0, end - float(tip[i0:].min())), 1),
            "drift_die_s": round((k005 - k03) * dt, 3), "float_s": round((ifl - i0) * dt, 3),
            "float_m": round(float(np.linalg.norm(hp[min(ifl, n - 1)] - hp[i0])), 2), "rise_v": round(float(v[ir]), 3),
            "rise_t": round((ir - i0) * dt, 3), "t_peak": round((ip - i0) * dt, 3), "tip_end": round(end, 1)}


def float_pose(s, dt):
    """a float (the hover, the float she settles into): the trunk's lean forward of plumb (deg, + toward her front),
    the hips' and knees' bend, the wrists' height over the hips' (m; the lower wrist's 5th percentile) and how far
    the hands reach out of the body's line from the side (m: a wrist's distance in front of or behind the trunk's line
    in the body's side-on plane, the farther wrist's largest)"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    ax, rt, bk = _trunk_frame(s)
    fw = -bk.copy(); fw[:, 1] = 0.0; fw = _nrm(fw)
    lean = np.degrees(np.arctan2((ax * fw).sum(1), ax[:, 1]))
    hip = 0.5 * (_hip_flex(s, "L", ax, bk) + _hip_flex(s, "R", ax, bk))
    hy = 0.5 * (s["hipL"][:, 1] + s["hipR"][:, 1])
    wy = np.minimum(s["wristL"][:, 1], s["wristR"][:, 1]) - hy
    out = []
    for sd in "LR":
        d = s["wrist" + sd] - s["pelvis"]
        out.append(np.abs((d * bk).sum(1)))     # off the trunk's line, front or back, side-on (the right axis dropped)
    return {"lean_fwd_mean": round(float(lean.mean()), 1), "lean_fwd_min": round(float(lean.min()), 1), "lean_fwd_max": round(float(lean.max()), 1),
            "hip_mean": round(float(hip.mean()), 1), "knee_mean": round(float(_knees(s).mean()), 1),
            "wrist_over_hip": round(float(np.percentile(wy, 5)), 3), "wrist_out_side": round(float(max(o.max() for o in out)), 3)}


def arm_float(s, dt, t_rel, t_end):
    """the arms let go (t_rel s into the window) while she still drifts on her line (until her trunk has risen 20 deg
    or t_end): each arm off the flank (deg: the shoulder -> wrist line against the trunk's line, down), the elbow's
    bend whenever an arm is more than 15 deg out with its hand past the hip line along the trunk (r10; critique r9
    fault 1: the shoulder floats the upper arm forward first and the elbow bends once the hand has passed the hip line;
    180 when no arm floats out past it in the window), the longest an arm stays more than 20 deg out (s), and the two
    arms' difference (deg) while the body hardly yaws (under 0.15 rad/s: not steering)"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    n = len(s["pelvis"]); i0 = int(t_rel / dt)
    tip = _tip(s, dt, 0.2); tip0 = float(tip[max(0, i0 - int(0.3 / dt)):i0 + 1].mean())
    i1 = next((i for i in range(i0, min(n, int(t_end / dt))) if tip[i] <= tip0 - 20.0), min(n, int(t_end / dt)))
    ax, rt, bk = _trunk_frame(s)
    off = {}; el = {}
    for sd in "LR":
        w = _nrm(s["wrist" + sd] - s["shoulder" + sd])
        off[sd] = _box(np.degrees(np.arccos(np.clip(-(w * ax).sum(1), -1, 1))), 0.1 / dt)
        el[sd] = 180.0 - _ang(s["shoulder" + sd], s["elbow" + sd], s["wrist" + sd])
    sl = slice(i0, max(i0 + 1, i1))
    out_max = max(float(off[sd][sl].max()) for sd in "LR")
    past = {sd: ((s["wrist" + sd] - s["hip" + sd]) * ax).sum(1) > 0.0 for sd in "LR"}
    flo = {sd: (off[sd][sl] > 15.0) & past[sd][sl] for sd in "LR"}
    els = [float(el[sd][sl][flo[sd]].min()) for sd in "LR" if flo[sd].any()]
    hold = 0.0
    for sd in "LR":
        run = 0
        for x in off[sd][sl] > 20.0:
            run = run + 1 if x else 0; hold = max(hold, run * dt)
    yaw = _hd(_box(s["chest"] - s["pelvis"], 0.2 / dt)); yr = np.abs(np.gradient(yaw, dt))
    calm = yr[sl] < 0.15
    asym = float(np.abs(off["L"][sl] - off["R"][sl])[calm].max()) if calm.any() else 0.0
    return {"arm_out_max": round(out_max, 1), "arm_elbow_min": round(min(els), 1) if els else 180.0, "arm_out_hold_s": round(hold, 3),
            "arm_asym": round(asym, 1), "window_s": round((i1 - i0) * dt, 2)}


def launch_turn(s, dt, t_in):
    """the push-off (t_in s into the window): the trunk's fastest pitch on its way from the float to prone (deg/s,
    smoothed as settle_shape), how long the turn takes (s, 10 % to 90 % of it), and the knees' deepest bend in the
    first kick after the sweep (deg; 0.4-1.6 s after the trunk is 90 % of the way)"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    n = len(s["pelvis"]); i0 = int(t_in / dt)
    tip = _tip(s, dt, 0.2)
    rate = _box(np.gradient(tip, dt), 0.1 / dt)
    a0 = float(tip[max(0, i0 - int(0.3 / dt)):i0 + 1].mean()); a1 = float(tip[min(n - 1, i0 + int(3.5 / dt)):min(n, i0 + int(4.5 / dt))].mean())
    prog = (tip - a0) / max(1e-6, a1 - a0)
    i10 = next((i for i in range(i0, n) if prog[i] >= 0.10), n - 1); i90 = next((i for i in range(i10, n) if prog[i] >= 0.90), n - 1)
    kn = _box(_knees(s), 0.06 / dt)
    k0 = min(n - 1, i90 + int(0.4 / dt)); k1 = min(n, i90 + int(1.6 / dt))
    return {"turn_rate_max": round(float(np.abs(rate[i0:min(n, i0 + int(4.0 / dt))]).max()), 1), "turn_s": round((i90 - i10) * dt, 3),
            "first_kick_knee": round(float(kn[k0:k1].max()), 1) if k1 > k0 else None, "tip_from": round(a0, 1), "tip_to": round(a1, 1)}


def sweep_knee(s, dt):
    """a travelling window: the ankle's sweep (m, its travel about the pelvis' own rise and fall, the median kick, as
    world_wave's sizes) and the knees' bend at the down-beat (deg: the median over kicks of each kick's deepest bend)"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    ev, per = _kick_marks(s, dt)
    if per is None or len(ev) < 4:
        return {"error": "fewer than three kicks found"}
    hv = {k: (_mid(s, k) - _box(_mid(s, k), per / dt))[:, 1] for k in ("ankle", "pelvis")}
    rel = hv["ankle"] - hv["pelvis"]
    kn = _knees(s)
    sizes = [float(np.ptp(rel[a:b])) for a, b in zip(ev[:-1], ev[1:])]
    knees = [float(kn[a:b].max()) for a, b in zip(ev[:-1], ev[1:])]
    return {"sweep_m": round(float(np.median(sizes)), 4), "knee_downbeat": round(float(np.median(knees)), 1)}


def travel_per_kick(s, dt, body_len=1.38):
    """a travelling window: how far she travels a kick, in body lengths (the head's mean speed over the kick's beat)"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    ev, per = _kick_marks(s, dt)
    if per is None:
        return {"error": "fewer than three kicks found"}
    v = float(_head_speed(s, dt, 0.5).mean())
    return {"bl_per_kick": round(v * per / body_len, 3), "speed": round(v, 3), "kick_s": round(per, 3)}


# ---------------------------------------------------------------- the seventh critique's checks (swim round 8)
# plans/girl_body/motion_hybrid/lever4g/critique_r7.md sections 3 and 5: the limbs in the two big transitions (the
# push-off, the settle), letting go out of a boost (coast, then brake) and the film camera on letting go; what the
# film shows, measured through the film camera's own rows (test_body_stress.gd _film_follow) where the critique
# measured on screen: 2.3 m out, a focal length of 900 px at 1280 x 720 (391 px a metre at her).
FILM_F_PX, FILM_DIST = 900.0, 2.3


def _film_rows(t, cam):
    """the film camera's rows at the dump's times: [target xyz, line of sight xyz, its distance's factor] ((r10) the
    factor, column 17 of the rows, test_body_stress.gd FILM_BACK: 1 where the dump has none)"""
    cols = [np.interp(t, cam[:, 0], cam[:, 1 + j]) for j in range(6)]
    cols.append(np.interp(t, cam[:, 0], cam[:, 17]) if cam.shape[1] > 17 else np.ones(len(t)))
    return np.stack(cols, 1)


def _film_project(pts, cam):
    """points (n, 3) through the film camera (rows of [target xyz, line of sight xyz, (r10) distance factor] at the
    same times): screen px (x right, y down) at 1280 x 720"""
    up = np.array([0.0, 1.0, 0.0])
    tgt = cam[:, 0:3] + np.array([0.0, 0.08, 0.0]); ax = _nrm(cam[:, 3:6])
    fac = cam[:, 6:7] if cam.shape[1] > 6 else 1.0
    c = tgt + ax * FILM_DIST * fac; f = -ax
    r = _nrm(np.cross(f, up)); u = np.cross(r, f)
    q = pts - c; depth = (q * f).sum(1)
    return np.stack([640.0 + FILM_F_PX * (q * r).sum(1) / depth, 360.0 - FILM_F_PX * (q * u).sum(1) / depth], 1)


def round8(path, t_push=6.0, t_boost_rel=27.0, t_turn_rel=47.0):
    """the seventh critique's checks on a B101 stick dump with its film camera rows: the push-off (stick on t_push s),
    letting go out of a boost (t_boost_rel) and out of a cruising turn into the settle (t_turn_rel).
    push-off: po_arm_min (deg: on screen, the shoulder -> wrist line's least angle from plumb, either arm, while the
    trunk is 15-75 deg forward), po_thigh_min (deg: either thigh's least angle from vertical while the trunk is more
    than 30 deg forward), po_rate_share (the pitch rate's least between 20 % and 80 % of the rotation over its peak),
    po_speed_drop (m/s: her centre of mass's speed's largest fall from its running top once the push is under way,
    from when it passes 0.25 m/s until the trunk is prone (85 deg); po_gather_drop, the same from the stick on to then);
    settle: st_shin_max (deg: either shin's elevation, the ankle over the knee +, while her centre of mass moves faster
    than 0.8 m/s), st_hip_knee_min (deg: the hips' bend less the knees' until the trunk passes 45 deg off plumb),
    st_hands_front (deg: on screen, the lower arm's shoulder -> wrist line in front of the trunk's line, toward her
    face, when the trunk passes 45 deg; and its least over the next 0.5 s);
    letting go: rel_<boost|cruise>_decel (m/s2: the largest slowing of her centre of mass in the first 0.5 s, its speed
    and slowing each smoothed over 0.1 s), rel_<...>_half_s (s until it is at half the speed she let go at);
    film camera on letting go (1.5 s on): cam_<rel1|rel2>_acc (m/s2: the camera's largest acceleration), _over (m/s:
    its speed over the body's fastest so far), _head_px (px: the head's largest move on screen within any 0.2 s);
    cam_push_head_px (the same through the push-off, 0-2 s after the stick)"""
    d = json.load(open(path))
    nm = d["names"]; rows = np.asarray(d["rows"], float); cam = np.asarray(d.get("cam") or [], float)
    if cam.ndim != 2 or len(cam) == 0:
        return {"error": "no camera rows in the dump"}
    t = rows[:, 0]; dt = float(d["dt"]); n = len(t)     # (the rows' times are rounded to 0.1 ms: index by time, step by dt)
    at = lambda x: int(np.searchsorted(t, x - 1e-6))
    s = {k: rows[:, 1 + 3 * i: 4 + 3 * i] for i, k in enumerate(nm)}
    cm = _film_rows(t, cam)
    S = {k: _film_project(s[k], cm) for k in ("head", "nose", "neck", "pelvis", "shoulderL", "shoulderR", "wristL", "wristR")}
    fw = np.sign(_box(S["nose"][:, 0] - S["head"][:, 0], 0.3 / dt)); fw[fw == 0] = 1.0     # +1: she faces screen right
    tip = _tip(s, dt, 0.2)
    vc = _com_speed(s, dt, 0.25)
    out = {}
    # ---- the push-off
    i0 = at(t_push); i1 = min(n, at(t_push + 4.0))
    sel = [i for i in range(i0, i1) if 15.0 <= tip[i] <= 75.0]
    arm = {sd: np.degrees(np.arctan2((S["wrist" + sd] - S["shoulder" + sd])[:, 0] * fw, (S["wrist" + sd] - S["shoulder" + sd])[:, 1])) for sd in "LR"}
    out["po_arm_min"] = round(float(min(np.abs(arm[sd][sel]).min() for sd in "LR")), 1) if sel else None
    th = {sd: np.degrees(np.arccos(np.clip(-_nrm(s["knee" + sd] - s["hip" + sd])[:, 1], -1, 1))) for sd in "LR"}
    sel2 = [i for i in range(i0, i1) if tip[i] > 30.0]
    out["po_thigh_min"] = round(float(min(th[sd][sel2].min() for sd in "LR")), 1) if sel2 else None
    rate = _box(np.gradient(tip, dt), 0.1 / dt)
    a0 = float(tip[max(0, i0 - int(0.3 / dt)):i0 + 1].mean()); a1 = float(tip[min(n - 1, i0 + int(3.5 / dt)):min(n, i0 + int(4.5 / dt))].mean())
    prog = (tip - a0) / max(1e-6, a1 - a0)
    i20 = next((i for i in range(i0, n) if prog[i] >= 0.2), n - 1); i80 = next((i for i in range(i20, n) if prog[i] >= 0.8), n - 1)
    pk = float(rate[i0:i1].max())
    out["po_rate_share"] = round(float(rate[i20:max(i20 + 1, i80)].min()) / max(1e-6, pk), 3)
    def fall(a, b):     # m/s: the speed's largest fall from its running top over [a, b)
        drop = top = 0.0
        for i in range(a, b):
            top = max(top, vc[i]); drop = max(drop, top - vc[i])
        return round(drop, 3)
    j0 = next((i for i in range(i0, n) if vc[i] >= 0.25), n - 1)     # the sweep under way (the gather moves her 0.15 m/s at most)
    jp = next((i for i in range(j0, n) if tip[i] >= 85.0), n - 1)      # prone
    out["po_speed_drop"] = fall(j0, max(j0 + 1, jp))
    out["po_gather_drop"] = fall(i0, j0)     # INFO: from the stick to the sweep
    # ---- the settle (let go in the turn)
    r0 = at(t_turn_rel)
    shin = {sd: np.degrees(np.arcsin(np.clip(_nrm(s["ankle" + sd] - s["knee" + sd])[:, 1], -1, 1))) for sd in "LR"}
    # (r9 finish) from the first frame she has let go: the stick's release at t_turn_rel reaches the motor one or two
    # ticks later (its kick intent falls to 0 in the cam rows at 47.03-47.10 s, by the tick rate), and those frames are
    # still her cruise kick, whose upbeat's top has the feet 2-4 deg over the knees as the knee starts its whip
    jl = next((j for j in range(len(cam)) if cam[j, 0] >= t_turn_rel - 1e-6 and cam[j, 15] < 0.5), None)
    r_let = max(r0, at(float(cam[jl, 0]))) if jl is not None else r0
    fast = [i for i in range(r_let, n) if vc[i] > 0.8]
    out["st_shin_max"] = round(float(max(shin[sd][fast].max() for sd in "LR")), 1) if fast else None
    ax, rt, bk = _trunk_frame(s)
    hip = 0.5 * (_hip_flex(s, "L", ax, bk) + _hip_flex(s, "R", ax, bk)); kn = _knees(s)
    i45 = next((i for i in range(r0 + int(0.3 / dt), n) if tip[i] <= 45.0), n - 1)
    # (r10) through the fold: from the rise's start (the trunk 5 deg up from where it lay in the glide, as settle_shape's
    # rise_v) until it passes 45 deg. Critique r9 fault 6 asks the hip to lead the knee through the fold (a pike, not a
    # sit); before the rise her legs still kick (the cruise kick until the release reaches the motor, then the one fading
    # after-kick, GATED_DRIFT after_kick), and a kick's upbeat bends the knee past the extending hip each beat
    ig = r0 + int(np.argmax(tip[r0:min(n, r0 + int(1.5 / dt))]))
    ir = next((i for i in range(ig, n) if tip[i] <= tip[ig] - 5.0), n - 1)
    out["st_hip_knee_min"] = round(float((hip[ir:i45] - kn[ir:i45]).min()), 1) if i45 > ir else None
    tr = S["pelvis"] - S["neck"]
    def front(sd):     # deg the shoulder -> wrist line lies in front of the trunk's line (neck -> pelvis), toward her face
        v = S["wrist" + sd] - S["shoulder" + sd]
        return -np.degrees(np.arctan2(tr[:, 0] * v[:, 1] - tr[:, 1] * v[:, 0], (tr * v).sum(1))) * fw
    hf = np.minimum(front("L"), front("R"))
    out["st_hands_front"] = round(float(hf[i45]), 1)
    out["st_hands_front_05"] = round(float(hf[i45:min(n, i45 + int(0.5 / dt))].min()), 1)
    out["st_t45_s"] = round((i45 - r0) * dt, 2)
    # ---- letting go: coast, then brake
    v1 = _com_speed(s, dt, 0.1)
    acc = np.gradient(_box(v1, 0.1 / dt), dt)
    for k, tr_ in (("boost", t_boost_rel), ("cruise", t_turn_rel)):
        k0 = at(tr_)
        v0 = float(v1[max(0, k0 - int(0.1 / dt)):k0 + 1].mean())
        out["rel_%s_v0" % k] = round(v0, 2)
        out["rel_%s_decel" % k] = round(float(-acc[k0:k0 + int(0.5 / dt)].min()), 2)
        under = np.where(v1[k0:] <= 0.5 * v0)[0]
        out["rel_%s_half_s" % k] = round(float(under[0]) * dt, 2) if len(under) else None
    # ---- the film camera
    ct = cam[:, 0]; cdt = float(np.median(np.diff(ct)))
    cv = np.gradient(cam[:, 1:4], cdt, axis=0); ca = np.gradient(cv, cdt, axis=0)
    csp = np.linalg.norm(cv, axis=1); cacc = np.linalg.norm(ca, axis=1)
    bc = 0.5 * (s["crown"] + 0.5 * (s["toeL"] + s["toeR"]))
    bsp = np.interp(ct, t, np.linalg.norm(np.gradient(_box(bc, 0.1 / dt), dt, axis=0), axis=1))
    w = max(1, int(round(0.2 / dt)))
    def head_px(a, b):
        hs = S["head"][(t >= a) & (t <= b)]
        return round(max([float(np.linalg.norm(hs[j:j + w + 1] - hs[j], axis=1).max()) for j in range(len(hs) - w)] or [0.0]), 1)
    for k, a in (("rel1", t_boost_rel), ("rel2", t_turn_rel)):
        m = (ct >= a) & (ct <= a + 1.5)
        out["cam_%s_acc" % k] = round(float(cacc[m].max()), 2)
        # (r9 finish) "never faster than her body": against the faster of her body's speed since the release and her
        # kick-free speed when she let go: her mean speed over her last kick (the motor's phase a cycle back, the cam
        # rows' kick_ph) carried to the release by half the change from the kick before (a box's mean stands half a box
        # back; out of the boost she still gains 0.5 m/s a kick). Kicking, the dolly rides her kick-free speed (the
        # beat's surge stays off the picture: r3, r5); she lets go at some phase of the surge, up to 0.3 m/s under it,
        # and the dolly eases onto her speed (test_body_stress.gd FILM_GAP_W) rather than stepping down to it (fault
        # 3's lurch). Round 8 compared it with her speed at the release itself, so the phase she let go in read as the
        # camera's overrun (0.23-0.31 m/s, while her head moved 19 px at most in any 0.2 s: cam_rel1_head_px). The
        # camera still may not run faster than the speed she swam at, nor than her body after: fault 3's 0.5 m/s over
        j0 = min(len(ct) - 1, int(np.searchsorted(ct, a - 1e-6)))
        jk = next((j for j in range(j0, 0, -1) if cam[j, 13] <= cam[j0, 13] - 1.0), None)
        jk2 = next((j for j in range(jk, 0, -1) if cam[j, 13] <= cam[j0, 13] - 2.0), None) if jk is not None else None
        if jk2 is not None and ct[j0] - ct[jk2] <= 5.0:
            m1 = float(bsp[jk:j0 + 1].mean()); m0 = float(bsp[jk2:jk + 1].mean())
            v_kf = m1 + 0.5 * (m1 - m0)
        else:
            v_kf = float(bsp[j0])
        out["cam_%s_over" % k] = round(float((csp[m] - np.maximum(np.maximum.accumulate(bsp[m]), v_kf)).max()), 2)
        out["cam_%s_head_px" % k] = head_px(a, a + 1.5)
    out["cam_push_head_px"] = head_px(t_push, t_push + 2.0)
    return out


def _nbp_arm(s, sd):
    """(r9) the neutral body posture's arm in the trunk's frame (pelvis -> neck up, the shoulders across, the face's side
    forward): the upper arm's raise off the trunk's line down (deg), its azimuth off forward toward its own side (deg),
    the elbow's bend (deg), the wrist in front of the chest (m) and out past its own shoulder (m)"""
    up = _nrm(s["neck"] - s["pelvis"])
    lat = s["shoulderL"] - s["shoulderR"]; lat = _nrm(lat - up * (lat * up).sum(1, keepdims=True))
    fwd = np.cross(lat, up)
    nose = s["nose"] - s["head"]
    fwd = fwd * np.sign((fwd * nose).sum(1, keepdims=True) + 1e-12)
    sg = 1.0 if sd == "L" else -1.0
    ua = s["elbow" + sd] - s["shoulder" + sd]; v = _nrm(ua)
    d = -(v * up).sum(1); f = (v * fwd).sum(1); l = sg * (v * lat).sum(1)
    w = s["wrist" + sd] - s["shoulder" + sd]; wc = s["wrist" + sd] - s["chest"]
    fa = _nrm(s["wrist" + sd] - s["elbow" + sd])
    return {"raise": np.degrees(np.arccos(np.clip(d, -1, 1))), "az": np.degrees(np.arctan2(l, f)),
            "elbow": 180.0 - _ang(s["shoulder" + sd], s["elbow" + sd], s["wrist" + sd]),
            "w_front": (wc * fwd).sum(1), "w_out": sg * (w * lat).sum(1),
            "fa_up": np.degrees(np.arcsin(np.clip((fa * up).sum(1), -1, 1))), "w_below": -(w * up).sum(1),
            "w_fwd": (w * fwd).sum(1)}


def _peak_share(x):
    """(r10) the share of a motion's power (its linear trend out, DC left out) in its top spectral bin: a plain FFT over
    the window, as the critique's 'one clean sine: 93-94 % in one peak' (two cycles of the scull in a 5 s window put a
    sine in one bin; a period that wanders spreads it over its neighbours)"""
    x = np.asarray(x, float); n = len(x)
    if n < 8:
        return None
    k = np.arange(n); x = x - np.polyval(np.polyfit(k, x, 1), k)
    P = np.abs(np.fft.rfft(x)) ** 2
    P = P[1:]
    return float(P.max() / max(1e-12, P.sum()))


def _half_periods(x, dt, sm=0.25):
    """(r10) the half-periods (s) between a motion's successive crossings of its mean (trend out, smoothed sm s)"""
    x = np.asarray(x, float); n = len(x); k = np.arange(n)
    x = _box(x - np.polyval(np.polyfit(k, x, 1), k), max(1, int(sm / dt)))
    c = [i for i in range(1, n) if (x[i - 1] < 0.0) != (x[i] < 0.0)]
    return [(c[j + 1] - c[j]) * dt for j in range(len(c) - 1)]


def nbp_idle(s, dt):
    """(r9; critique r8 fault 2) the hover's or the float's arms and head against the neutral body posture, each as its
    5th and 95th percentile over both arms (a scull sweeps; the critique's bands are the pose's): the upper arm's raise
    off the trunk's line and azimuth off forward, the elbow, the wrist in front of the chest and out past the shoulder
    (m), the lower wrist over the hip joints (m); the left/right scull's correlation (azimuths), its phase offset (deg,
    from the cross-correlation's lag over the scull's period) and the mean azimuth difference (deg); the head joint ->
    crown line forward of the trunk's line, toward the face (deg)"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    A = {sd: _nbp_arm(s, sd) for sd in "LR"}
    def pc(k, q):
        return round(float(np.percentile(np.concatenate([A["L"][k], A["R"][k]]), q)), 3)
    out = {}
    for k in ("raise", "az", "elbow", "w_front", "w_out", "w_below"):
        out[k + "_lo"] = pc(k, 5); out[k + "_hi"] = pc(k, 95)
    # (r10; critique r9 fault 3: the hover's forearms 36-55 deg above the trunk's horizontal, the palms up, a tray) the
    # forearm's rise off the trunk's level plane, its 95th percentile over both arms, and the wrists below the shoulders
    # along the trunk's line (w_below_lo/hi above)
    out["fa_up_hi"] = pc("fa_up", 95)
    # (r10; critique r9 fault 3: "the scull: one clean sine", 93-94 % of the fore-aft wrist motion's power in one
    # spectral peak, 96 % of the azimuth's) the top bin's share, the larger of the two arms', for the wrist's fore-aft
    # place against the shoulder and the upper arm's azimuth; and how the scull's half-periods change from one to the
    # next (the largest change over their mean, either arm)
    out["scull_peak"] = round(max(_peak_share(A[sd]["w_fwd"]) for sd in "LR"), 3)
    out["az_peak"] = round(max(_peak_share(A[sd]["az"]) for sd in "LR"), 3)
    hv_ = []
    for sd in "LR":
        hp = _half_periods(A[sd]["w_fwd"], dt)
        if len(hp) >= 2:
            hv_.append(max(abs(hp[j + 1] - hp[j]) for j in range(len(hp) - 1)) / float(np.mean(hp)))
    out["scull_hp_var"] = round(max(hv_), 3) if hv_ else 0.0
    hy = 0.5 * (s["hipL"][:, 1] + s["hipR"][:, 1])
    wy = np.concatenate([s["wristL"][:, 1] - hy, s["wristR"][:, 1] - hy])
    out["w_hip_lo"] = round(float(np.percentile(wy, 5)), 3); out["w_hip_hi"] = round(float(np.percentile(wy, 95)), 3)
    x = A["L"]["az"] - A["L"]["az"].mean(); y = A["R"]["az"] - A["R"]["az"].mean(); n = len(x)
    out["lr_corr"] = round(float(np.corrcoef(x, y)[0, 1]), 3)
    lags = list(range(-int(1.5 / dt), int(1.5 / dt) + 1))
    cc = [np.corrcoef(x[max(0, -l):n - max(0, l)], y[max(0, l):n - max(0, -l)])[0, 1] for l in lags]
    lb = lags[int(np.argmax(cc))]
    f = np.fft.rfftfreq(8 * n, dt); X = np.abs(np.fft.rfft(x * np.hanning(n), 8 * n)); sel = (f > 0.15) & (f < 1.5)
    per = 1.0 / f[sel][np.argmax(X[sel])]
    out["lr_phase"] = round(float(360.0 * abs(lb * dt) / per) % 360.0, 1)
    out["lr_az_diff"] = round(float(np.abs(A["L"]["az"] - A["R"]["az"]).mean()), 2)
    # (sync: correlated in phase; the critique asks corr 0.5 or less OR 60 deg or more apart: 0 passes)
    out["lr_sync"] = 0.0 if (out["lr_corr"] <= 0.5 or out["lr_phase"] >= 60.0) else round(out["lr_corr"], 3)
    up = _nrm(s["neck"] - s["pelvis"])
    lat = s["shoulderL"] - s["shoulderR"]; lat = _nrm(lat - up * (lat * up).sum(1, keepdims=True))
    fwd = np.cross(lat, up); fwd = fwd * np.sign((fwd * (s["nose"] - s["head"])).sum(1, keepdims=True) + 1e-12)
    hv = _nrm(s["crown"] - s["head"])
    hd = np.degrees(np.arctan2((hv * fwd).sum(1), (hv * up).sum(1)))
    out["head_lo"] = round(float(np.percentile(hd, 5)), 1); out["head_hi"] = round(float(np.percentile(hd, 95)), 1)
    # (r10; critique r9 fault 3: "the head fixed to the chest ... she never looks at anything") the head's own pitch
    # against the trunk (its 5th-95th percentile spread, deg), and its looks: the face's yaw off the trunk's forward
    # (the nose line in the trunk's level plane), each excursion off its median whose peak is 10-20 deg and whose time
    # over half that peak is 0.8-1.5 s (the critique's 'one look per 6 s, 10-20 deg of yaw for 0.8-1.5 s')
    out["head_pitch_pp"] = round(float(np.percentile(hd, 95) - np.percentile(hd, 5)), 1)
    nd = s["nose"] - s["head"]; nd = nd - up * (nd * up).sum(1, keepdims=True)
    yw = _box(np.degrees(np.arctan2((nd * lat).sum(1), (nd * fwd).sum(1))), max(1, int(0.1 / dt)))
    yw = yw - np.median(yw)
    looks = 0; i = 0; n = len(yw); best = 0.0
    while i < n:
        if abs(yw[i]) >= 5.0:
            j = i
            while j < n and abs(yw[j]) >= 5.0 and np.sign(yw[j]) == np.sign(yw[i]):
                j += 1
            pk = float(np.abs(yw[i:j]).max()); best = max(best, pk)
            half = int((np.abs(yw[i:j]) >= 0.5 * pk).sum())
            if 10.0 <= pk <= 20.0 and 0.8 <= half * dt <= 1.5 and i > 0 and j < n:
                looks += 1
            i = j
        else:
            i += 1
    out["head_looks"] = looks; out["head_yaw_max"] = round(best, 1)
    return out


def round9(path, t_push=6.0, t_turn_rel=47.0):
    """(r9) the eighth critique's checks on a B101 stick dump with its film camera rows (lever4h/critique_r8.md
    section 3). The push-off (fault 1; the stick on t_push s, 4 s on): po_knee_max (deg: the knees' mean bend, its
    most while the trunk is 15-60 deg forward), po_shin_max (deg: either shin's elevation, its most while the knees
    are bent over 30 deg and the trunk under 60 deg forward; -90 when they never are), po_v03_s (s from the stick until
    her centre of mass moves 0.3 m/s), po_turn_s (s: the trunk from 10 to 80 deg forward). The settle (faults 4 and 6;
    let go at t_turn_rel): st_front_70 (deg: on screen, the lower arm's shoulder -> wrist line in front of the trunk's
    line, toward her face, as the trunk passes 70 deg: the take-up has started), st_front_45 (deg: its least from the
    trunk passing 45 deg over 0.5 s), st_swing_max (deg/s: either arm's on-screen swing, its fastest from the release
    to 1 s after the float), st_plumb_s (s: either arm's longest run within 15 deg of plumb on screen from 0.5 s on),
    st_right_on_s (s: from the release until the righting's rate is 10 % of its peak), st_ease_s (s: from 20 to 5
    deg/s after the peak), st_over (deg past the float), st_float_s / st_float_m (s and m by her centre of mass from the
    release to the float: the trunk within 3 deg of its end and her centre of mass under 0.1 m/s, the critique's)"""
    d = json.load(open(path))
    nm = d["names"]; rows = np.asarray(d["rows"], float); cam = np.asarray(d.get("cam") or [], float)
    if cam.ndim != 2 or len(cam) == 0:
        return {"error": "no camera rows in the dump"}
    t = rows[:, 0]; dt = float(d["dt"]); n = len(t)
    at = lambda x: int(np.searchsorted(t, x - 1e-6))
    s = {k: rows[:, 1 + 3 * i: 4 + 3 * i] for i, k in enumerate(nm)}
    cm = _film_rows(t, cam)
    S = {k: _film_project(s[k], cm) for k in ("head", "nose", "neck", "pelvis", "shoulderL", "shoulderR", "wristL", "wristR")}
    fw = np.sign(_box(S["nose"][:, 0] - S["head"][:, 0], 0.3 / dt)); fw[fw == 0] = 1.0
    tip = _tip(s, dt, 0.1)
    vc = _com_speed(s, dt, 0.15)
    kn = _knees(s)
    out = {}
    # ---- the push-off
    i0 = at(t_push); i1 = min(n, at(t_push + 4.0))
    w15 = [i for i in range(i0, i1) if 15.0 <= tip[i] <= 60.0]
    out["po_knee_max"] = round(float(kn[w15].max()), 1) if w15 else None
    shin = np.maximum(*[np.degrees(np.arcsin(np.clip(_nrm(s["ankle" + sd] - s["knee" + sd])[:, 1], -1, 1))) for sd in "LR"])
    wk = [i for i in range(i0, i1) if kn[i] > 30.0 and tip[i] < 60.0]
    out["po_shin_max"] = round(float(shin[wk].max()), 1) if wk else -90.0
    j3 = next((i for i in range(i0, i1) if vc[i] >= 0.3), None)
    out["po_v03_s"] = round((j3 - i0) * dt, 3) if j3 is not None else None
    a10 = next((i for i in range(i0, i1) if tip[i] >= 10.0), None); a80 = next((i for i in range(i0, i1) if tip[i] >= 80.0), None)
    out["po_turn_s"] = round((a80 - a10) * dt, 3) if a10 is not None and a80 is not None else None
    # ---- the settle
    r0 = at(t_turn_rel)
    # (the critique's signed pitch: the trunk's line forward of plumb in the upright plane of her facing)
    fc = np.cross(s["shoulderL"] - s["shoulderR"], np.array([0.0, 1.0, 0.0]))
    fc = fc * np.sign((fc * (s["nose"] - s["head"])).sum(1, keepdims=True) + 1e-12); fc[:, 1] = 0.0; fc = _nrm(fc)
    tv = s["neck"] - s["pelvis"]
    ts = _box(np.degrees(np.arctan2((tv * fc).sum(1), tv[:, 1])), 0.08 / dt)
    rate = -_box(np.gradient(ts, dt), 0.15 / dt)
    ip = r0 + int(np.argmax(rate[r0:]))
    pk = float(rate[ip])
    on = [i for i in range(r0, ip) if rate[i] < 0.1 * pk]
    out["st_right_on_s"] = round(((on[-1] if on else r0) - r0) * dt, 2)
    a20 = next((i for i in range(ip, n) if rate[i] <= 20.0), n - 1); a5 = next((i for i in range(a20, n) if rate[i] <= 5.0), n - 1)
    out["st_ease_s"] = round((a5 - a20) * dt, 2)
    # (Gary 19 Dec 06:31Z, R14 card "Measure over a full breath"; AUDIT_LOG 19 Dec) the float is the median over the
    # last 4 s: her trunk sways 1.8-1.9 deg with each hover breath, and a 1 s window read one phase of that sway as
    # overshoot (the same dump cut 0-2 s sooner read 1.07-1.88; over 4 s 1.13-1.30). The 1.5 limit is unchanged
    # (only st_over reads it: the card asked about the overshoot; the float's time and way below keep the 1 s end)
    fin4 = float(np.median(ts[max(r0, n - int(4.0 / dt)):]))
    fin = float(np.median(ts[max(r0, n - int(1.0 / dt)):]))
    out["st_over"] = round(float(fin4 - ts[ip:].min()), 1)
    # (the critique's float: the trunk within 3 deg of its end and the centre of mass under 0.1 m/s, first; r9's own
    # first cut, within 10 deg and staying, passed 0.5 s early)
    ifl = next((i for i in range(r0, n) if abs(ts[i] - fin) < 3.0 and vc[i] < 0.1), n - 1)
    c = com(s)
    out["st_float_s"] = round((ifl - r0) * dt, 2)
    out["st_float_m"] = round(float(np.linalg.norm(c[ifl] - c[r0])), 2)
    tr = S["pelvis"] - S["neck"]
    def front(sd):
        v = S["wrist" + sd] - S["shoulder" + sd]
        return -np.degrees(np.arctan2(tr[:, 0] * v[:, 1] - tr[:, 1] * v[:, 0], (tr * v).sum(1))) * fw
    hf = np.minimum(front("L"), front("R"))
    i70 = next((i for i in range(r0, n) if ts[i] <= 70.0), n - 1); i45 = next((i for i in range(r0, n) if ts[i] <= 45.0), n - 1)
    out["st_front_70"] = round(float(hf[i70]), 1)
    out["st_front_45"] = round(float(hf[i45:min(n, i45 + int(0.5 / dt))].min()), 1)
    arm = {sd: np.degrees(np.arctan2((S["wrist" + sd] - S["shoulder" + sd])[:, 0] * fw, (S["wrist" + sd] - S["shoulder" + sd])[:, 1])) for sd in "LR"}
    e1 = min(n, ifl + int(1.0 / dt))
    out["st_swing_max"] = round(float(max(np.abs(np.gradient(_box(arm[sd], 0.15 / dt), dt))[r0:e1].max() for sd in "LR")), 1)
    run = 0.0
    for sd in "LR":
        k = 0
        for i in range(r0 + int(0.5 / dt), e1):
            k = k + 1 if abs(arm[sd][i]) < 15.0 else 0
            run = max(run, k * dt)
    out["st_plumb_s"] = round(run, 2)
    # ---- the film camera (fault 7): through the push-off (GATED_R8_CAMERA left it INFO) its largest acceleration and
    # the body's centre's (the pelvis and chest's mean, the critique's) largest move on screen in any 0.2 s, 0-3.5 s
    # after the stick; the kick-rate bob (cm: the camera target's height off its 2 s mean, half its 3-97 % spread, in
    # cruise 10-16.5 s and boost 20-26.5 s), the hover's bob on screen (px: the body's centre's height's range,
    # 0.7-5.8 s) and the headroom under the y = 64 crop line (px: the crown's least screen y less 64)
    ct = cam[:, 0]; cdt = float(np.median(np.diff(ct)))
    ca = np.linalg.norm(np.gradient(np.gradient(cam[:, 1:4], cdt, axis=0), cdt, axis=0), axis=1)
    out["cam_push_acc"] = round(float(ca[(ct >= t_push) & (ct <= t_push + 3.5)].max()), 2)
    bcs = _film_project(0.5 * (s["pelvis"] + s["chest"]), cm)
    w = max(1, int(round(0.2 / dt)))
    out["cam_push_body_px"] = round(max(float(np.linalg.norm(bcs[i + w] - bcs[i])) for i in range(i0, min(n, at(t_push + 3.5)) - w)), 1)
    def bob(a, b):
        mm = (ct >= a) & (ct <= b); y = cam[mm, 2]
        x = y - _box(y[:, None], 2.0 / cdt)[:, 0]
        return round(float(100.0 * (np.percentile(x, 97) - np.percentile(x, 3)) / 2.0), 2)
    out["cam_bob_cruise_cm"] = bob(10.0, 16.5); out["cam_bob_boost_cm"] = bob(20.0, 26.5)
    hs = (t >= 0.7) & (t <= 5.8)
    out["cam_idle_bob_px"] = round(float(np.ptp(bcs[hs, 1])), 1)
    out["cam_headroom_px"] = round(float(_film_project(s["crown"], cm)[:, 1].min()) - 64.0, 1)
    return out


def idle_arms(s, dt):
    """(r8; critique r7 item 7) the hover's arms: the wrists' height over the hip joints (m: the higher of the two
    lower-wrist heights over the window, both hands up at some point of the scull) and the elbows' bend (deg: the 2nd
    and 98th percentiles over both arms)"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    hy = 0.5 * (s["hipL"][:, 1] + s["hipR"][:, 1])
    low = np.minimum(s["wristL"][:, 1], s["wristR"][:, 1]) - hy
    el = np.concatenate([180.0 - _ang(s["shoulder" + sd], s["elbow" + sd], s["wrist" + sd]) for sd in "LR"])
    return {"wrist_over_hip_max": round(float(low.max()), 3), "elbow_p2": round(float(np.percentile(el, 2)), 1), "elbow_p98": round(float(np.percentile(el, 98)), 1)}


def descent(s, dt, floor_y=-20.0, t_letgo=8.0, rest=(9.5, 12.0)):
    """(lever 5, the descent; critique r8 separate case B91) the dive onto the sand, on the drawn skeleton against the
    sand's height (the pool's floor, y = -20). Heights are her centre of mass's (com) over the sand.
     - the level-off: the first time her centre, having come down 0.5 m or more from where it started, stops descending
       (its vertical speed, smoothed over 0.2 s, at -0.05 m/s or over); lvl_h its height then, lvl_t the time
     - last1m_fwd_over_vert: over the descent's last metre (centre within 1 m over lvl_h, before the level-off), the
       least of her forward speed over her vertical speed (1 or more: she glides down, she does not drop)
     - last05_vy_max: the most vertical speed over the last 0.5 m (m/s)
     - contact: the least clearance over the sand from 1 s before the level-off to 1 s after it, of the wrists, the knees
       (the joints) and the toes (the balls); touch_v the wrist's speed (m/s, world) as it came within 8 cm of the sand
     - the tip into the head-first descent: the trunk's line from plumb (0 upright, 90 level, over 90 head down), its rate
       (deg/s, from the line smoothed over 0.2 s) up to its most head-down point: tip_rate_peak, tip_humps (rises of the
       rate over half its peak, apart by a dip under a third of it: 1 is a bell), tip_max (deg); flare_rate_peak the most
       rate back up from there to the level-off
     - the rest (hover after letting go at t_letgo, window 'rest'): trunk (deg from plumb) mean and range, knees (deg,
       mean of both), feet_up (the ankles' height over the knees, m, least), wrist_min (m over the sand), com mean
     - after letting go: com_drop (m: how far her centre goes under lvl_h), com_after_min (m: her centre's least height
       over the sand), wrists_after_min (m, from 1 s on), knees / toes_after_min
     - level_contacts: what touched the sand from 1 s before the level-off to 1 s after it: a knee or a toe within 8 cm
       counts, and so does a hand, except one hand coming onto it at 0.3 m/s or less (the critique allows one soft touch)
     - jitter_rev: the most reversals inside any 0.5 s of any landmark from 0.5 s on, counted as the stress test's J11
       does (a tick whose motion turns back, both stretches 1-15 mm): more than 6 is a shake"""
    n = len(s["pelvis"])
    t = np.arange(n) * dt
    c = com(s)
    cs = _box(c, 0.2 / dt)
    v = np.gradient(cs, dt, axis=0)
    vy = v[:, 1]
    vh = np.hypot(v[:, 0], v[:, 2])
    h = cs[:, 1] - floor_y
    out = {}
    i_lv = None
    for i in range(n):
        if h[0] - h[i] >= 0.5 and vy[i] >= -0.05:
            i_lv = i
            break
    if i_lv is None:
        return {"error": "no level-off (centre %.2f -> %.2f m over the sand)" % (h[0], h.min())}
    out["lvl_t"] = round(float(t[i_lv]), 2)
    out["lvl_h"] = round(float(h[i_lv]), 3)
    seg = slice(0, i_lv)
    d1 = (h[seg] - h[i_lv] <= 1.0) & (h[seg] - h[i_lv] > 0.02)
    ratio = vh[seg][d1] / np.maximum(1e-3, -vy[seg][d1])
    out["last1m_fwd_over_vert"] = round(float(ratio.min()), 2) if d1.any() else None
    d05 = h[seg] - h[i_lv] <= 0.5
    out["last05_vy_max"] = round(float((-vy[seg][d05]).max()), 3) if d05.any() else None
    out["descent_vy_max"] = round(float((-vy[seg]).max()), 3)
    out["descent_vh_at_lvl"] = round(float(vh[i_lv]), 3)
    a0 = max(0, i_lv - int(1.0 / dt)); a1 = min(n, i_lv + int(1.0 / dt))
    cl = {}
    for k in ["wristL", "wristR", "kneeL", "kneeR", "toeL", "toeR"]:
        cl[k] = round(float((s[k][a0:a1, 1] - floor_y).min()), 3)
    out["contact"] = cl
    tv = []
    for k in ["wristL", "wristR"]:
        y = s[k][:, 1] - floor_y
        sp = np.linalg.norm(np.gradient(_box(s[k], 0.05 / dt), dt, axis=0), axis=1)
        for i in range(1, n):
            if y[i] < 0.08 <= y[i - 1]:
                tv.append([k, round(float(t[i]), 2), round(float(sp[i]), 2)])
    out["touches"] = tv
    tip = _tip(s, dt, 0.2)
    rate = np.gradient(_box(tip, 0.1 / dt), dt)
    i_mx = int(np.argmax(tip[:i_lv + int(0.5 / dt)])) if i_lv > 0 else 0
    out["tip_max"] = round(float(tip[i_mx]), 1)
    r = rate[:i_mx + 1]
    pk = float(r.max()) if len(r) else 0.0
    out["tip_rate_peak"] = round(pk, 1)
    humps = 0; armed = True
    for x in r:
        if armed and x > 0.5 * pk:
            humps += 1; armed = False
        elif not armed and x < pk / 3.0:
            armed = True
    out["tip_humps"] = humps
    fr = rate[i_mx:i_lv + 1]
    out["flare_rate_peak"] = round(float(-fr.min()), 1) if len(fr) else 0.0
    r0, r1 = int(rest[0] / dt), min(n, int(rest[1] / dt))
    if r1 > r0:
        tr = tip[r0:r1]
        out["rest_trunk_mean"] = round(float(tr.mean()), 1)
        out["rest_trunk_lo"] = round(float(tr.min()), 1)
        out["rest_trunk_hi"] = round(float(tr.max()), 1)
        kn = _knees(s)[r0:r1]
        out["rest_knee_mean"] = round(float(kn.mean()), 1)
        out["rest_knee_lo"] = round(float(kn.min()), 1)
        out["rest_knee_hi"] = round(float(kn.max()), 1)
        out["rest_feet_up"] = round(float(min((s["ankle" + sd][r0:r1, 1] - s["knee" + sd][r0:r1, 1]).min() for sd in "LR")), 3)
        # (hover legs, Gary 11 Dec "hands only") the shins off the trunk's line (knee -> ankle against pelvis -> neck
        # backward, deg, the most of both legs) and the toe tips' least height over the sand: her legs trail behind her
        ax = _nrm(s["neck"] - s["pelvis"])[r0:r1]
        sh_off = []
        for sd in "LR":
            sh = _nrm(s["ankle" + sd] - s["knee" + sd])[r0:r1]
            sh_off.append(np.degrees(np.arccos(np.clip(-(sh * ax).sum(1), -1.0, 1.0))).max())
        out["rest_shin_trunk_max"] = round(float(max(sh_off)), 1)
        out["rest_toe_min"] = round(float(min((s["toe" + sd][r0:r1, 1] - floor_y).min() for sd in "LR")), 3)
        out["rest_wrist_min"] = round(float(min((s["wrist" + sd][r0:r1, 1] - floor_y).min() for sd in "LR")), 3)
        out["rest_com"] = round(float(h[r0:r1].mean()), 3)
        out["rest_com_drift"] = round(float(h[r0:r1].max() - h[r0:r1].min()), 3)
    i_g = int(t_letgo / dt)
    if i_g < n:
        out["com_drop"] = round(float(max(0.0, h[i_lv] - h[i_g:].min())), 3)
        i_g1 = min(n, int((t_letgo + 1.0) / dt))
        out["wrists_after_min"] = round(float(min((s["wrist" + sd][i_g1:, 1] - floor_y).min() for sd in "LR")), 3) if i_g1 < n else None
        out["knees_after_min"] = round(float(min((s["knee" + sd][i_g:, 1] - floor_y).min() for sd in "LR")), 3)
        out["toes_after_min"] = round(float(min((s["toe" + sd][i_g:, 1] - floor_y).min() for sd in "LR")), 3)
        out["com_after_min"] = round(float((c[i_g:, 1] - floor_y).min()), 3)
    t0, t1 = t[a0], t[min(n - 1, a1)]
    bad = sum(1 for k in ["kneeL", "kneeR", "toeL", "toeR"] if cl[k] < 0.08)
    near = [x for x in tv if t0 <= x[1] <= t1]
    if near:
        bad += len(near) - 1 + (1 if near[0][2] > 0.3 else 0)
    elif min(cl["wristL"], cl["wristR"]) < 0.08:
        bad += 1     # (a hand within 8 cm all through the window: it never came onto the sand from over it, it stayed there)
    out["level_contacts"] = bad
    out["lvl_settle_h"] = round(float(h[i_lv:min(n, i_lv + int(1.0 / dt))].mean()), 3)
    out["lvl_h_max"] = round(float(h[i_lv:min(n, i_lv + int(1.0 / dt))].max()), 3)     # (r2, critique_descent fault 7: the heave included)
    worst = 0
    i0 = int(0.5 / dt)
    win = 0.5
    for k, x in s.items():
        dx = np.diff(x[i0:], axis=0)
        L = np.linalg.norm(dx, axis=1)
        rev_t = []
        last_len, cur_len, d_prev = 0.0, 0.0, None
        for i in range(len(dx)):
            if L[i] < 1e-9:
                continue
            d = dx[i] / L[i]
            if d_prev is not None and float(np.dot(d, d_prev)) < 0.0:
                if 0.001 <= last_len <= 0.015 and 0.001 <= cur_len <= 0.015:
                    tt = t[i0 + i + 1]
                    rev_t.append(tt)
                    while rev_t and rev_t[0] < tt - win:
                        rev_t.pop(0)
                    worst = max(worst, len(rev_t))
                last_len, cur_len = cur_len, L[i]
            else:
                cur_len += L[i]
            d_prev = d
    out["jitter_rev"] = worst
    return out


def _turning_swings(x, hyst):
    """the swings of a signal between its turning points (hysteresis 'hyst'): [(i_from, i_to, size)], size signed"""
    out = []
    if len(x) < 2:
        return out
    i_ext = 0; d = 0
    for i in range(1, len(x)):
        if d >= 0:
            if x[i] > x[i_ext]:
                i_ext = i
                if d == 0 and x[i] - x[0] > hyst: d = 1
            elif x[i_ext] - x[i] > hyst:
                if d == 1 or (d == 0 and x[i_ext] > x[0]): out.append((0 if not out else out[-1][1], i_ext))
                d = -1; i_ext = i
        if d <= 0 and d != 0 or (d == 0 and x[i] < x[0] - hyst):
            if d == 0: d = -1; i_ext = i
            if x[i] < x[i_ext]:
                i_ext = i
            elif x[i] - x[i_ext] > hyst:
                out.append((0 if not out else out[-1][1], i_ext))
                d = 1; i_ext = i
    out.append((0 if not out else out[-1][1], i_ext if i_ext > (out[-1][1] if out else 0) else len(x) - 1))
    return [(a, b, float(x[b] - x[a])) for a, b in out if b > a]


def descent_r2(s, dt, floor_y=-20.0, t_letgo=8.0, rest=(9.5, 14.0), glide=(3.0, 8.0)):
    """(lever 5 round 2; critique_descent.md faults 1-5 and 7) B91's descent measured as Abzu's diver against the
    critique's numbers. Body frame per row: axis a (pelvis -> neck), right r, belly b = a x r (prone: down).
     - the tip (fault 1), L2 at 0 s to her trunk at 80 deg off plumb: tip_v07 (her centre of mass's speed by 0.7 s, the
       most, m/s), tip_v45 / tip_v60 (at trunk 45 / 60 deg), tip_sweep45 (m: the largest swing of a toe toward her belly
       across the body line (from the pelvis, along b) before trunk 45: her first downbeat), tip_knee_range (deg, the
       larger leg's, trunk 20 -> 80: the float's legs coming into her line are not a kick), tip_knee_path (m, the same),
       tip_toe_rise (m: the most a toe rises over its lowest before, L2 -> trunk 80), tip_head_lead (deg: the head's
       line, neck -> head joint, toward her belly off the trunk's, side-on: the most from 0.3 s to trunk 30;
       tip_head_lead0 the same at L2)
     - the trim (fault 2), window 'rest': rest_wrist_along_min (m along a from the pelvis, both wrists), rest_wrist_under_max
       (m toward her belly off the trunk's line), rest_elbow_lo / hi (deg), rest_thigh_max (deg: a thigh off the trunk's line
       side-on, either way), scull_pp_lo / hi (m: each wrist's path about its shoulder in the body frame along its main
       axis), scull_hz_lo / hi, scull_mirror_corr (the two wrists' motions, the left mirrored: 1 a mirror, -1 alternating),
       flutter_n / flutter_pp_max / flutter_pp_min / flutter_gap_max (the feet's flicks: a toe's swing along b, high-passed
       over 1 s, 3 cm or more inside 0.8 s, events 1 s apart; the gaps include the window's ends), rest_asym_min (deg: in
       every 2 s, the most left and right differ at some moment, over the knees, hips, elbows and upper arms; the least
       such window)
     - the glide (fault 4), window 'glide': glide_held_s (s: the longest stretch at 1.0 m/s or more), glide_toe_pp (m: past
       its first 1.5 s, each toe's swing along b about its 2.5 s mean over 2 s windows, the median; the lesser toe's:
       B101's cruise 0.23, round 1's glide 0.077), glide_toe_hz,
       glide_coast_ratio (her speed 1.5 s into that stretch over its start's: half or less is a coast)
     - the fold (fault 5), from t_letgo: fold_shin_fast_max (deg: the shins' rise over level, knee -> ankle, while her centre
       moves 0.8 m/s or more, from 0.25 s after letting go: her last kick's upbeat ends), fold_lr_offset (s: the two knees' half-folds apart, from where each lies as she first slows under 0.78 m/s)
     - margins (fault 7): lvl_h_max (m: her centre's most over the sand in the second after the level-off), rest_drift_2s
       (m: in any 2 s of 'rest', how far her centre's height (0.2 s mean) moves)"""
    s = {k: np.asarray(v, float) for k, v in s.items()}
    n = len(s["pelvis"]); t = np.arange(n) * dt
    out = {}
    a = _nrm(s["neck"] - s["pelvis"])
    r0 = s["shoulderR"] - s["shoulderL"]
    r = _nrm(r0 - a * (r0 * a).sum(1, keepdims=True))
    b = np.cross(a, r)
    def bf(p, o):     # body-frame coordinates of p about o: (r, a, b)
        q = p - o
        return np.stack([(q * r).sum(1), (q * a).sum(1), (q * b).sum(1)], 1)
    c = com(s)
    cs = _box(c, 0.2 / dt)
    h = cs[:, 1] - floor_y
    spd = _com_speed(s, dt)
    tip = _tip(s, dt, 0.1)
    knee = {sd: 180.0 - _ang(s["hip" + sd], s["knee" + sd], s["ankle" + sd]) for sd in "LR"}
    def first(cond, frm=0):
        idx = np.nonzero(cond[frm:])[0]
        return int(idx[0]) + frm if len(idx) else None
    # ---- the tip
    i30 = first(tip >= 30.0); i45 = first(tip >= 45.0); i60 = first(tip >= 60.0); i80 = first(tip >= 80.0)
    i80 = i80 if i80 is not None else n - 1
    out["tip_v07"] = round(float(spd[:int(0.7 / dt) + 1].max()), 3)
    out["tip_v45"] = round(float(spd[i45]), 3) if i45 is not None else None
    out["tip_v60"] = round(float(spd[i60]), 3) if i60 is not None else None
    out["tip_t80"] = round(float(t[i80]), 2)
    sw = 0.0
    if i45 is not None and i45 > 2:
        for sd in "LR":
            x = _box(bf(s["toe" + sd], s["pelvis"])[:i45 + 1, 2], 0.05 / dt)
            for _, _, z in _turning_swings(x, 0.005):
                sw = max(sw, z)
    out["tip_sweep45"] = round(sw, 3)
    i20 = first(tip >= 20.0)
    i20 = i20 if (i20 is not None and i20 < i80) else 0
    out["tip_knee_range"] = round(float(max(np.ptp(knee[sd][i20:i80 + 1]) for sd in "LR")), 1)
    km = _mid(s, "knee")[i20:i80 + 1]
    out["tip_knee_path"] = round(float(np.linalg.norm(np.diff(km, axis=0), axis=1).sum()), 3)
    out["tip_toe_rise"] = round(float(max((s["toe" + sd][:i80 + 1, 1] - np.minimum.accumulate(s["toe" + sd][:i80 + 1, 1])).max() for sd in "LR")), 3)
    hd = s["head"] - s["neck"]
    hd = hd - r * (hd * r).sum(1, keepdims=True)
    lead = np.degrees(np.arctan2((hd * b).sum(1), (hd * a).sum(1)))
    lead = _box(lead, 0.1 / dt)
    j0 = int(0.3 / dt)
    j1 = i30 if (i30 is not None and i30 > j0) else j0 + 1
    out["tip_head_lead"] = round(float(lead[j0:j1 + 1].max()), 1)
    out["tip_head_lead0"] = round(float(lead[0]), 1)
    # ---- the trim at rest
    r_0, r_1 = int(rest[0] / dt), min(n, int(rest[1] / dt))
    if r_1 - r_0 > int(2.0 / dt):
        R = slice(r_0, r_1)
        wl = {sd: bf(s["wrist" + sd], s["pelvis"])[R] for sd in "LR"}
        out["rest_wrist_along_min"] = round(float(min(wl[sd][:, 1].min() for sd in "LR")), 3)
        out["rest_wrist_under_max"] = round(float(max(wl[sd][:, 2].max() for sd in "LR")), 3)
        el = {sd: (180.0 - _ang(s["shoulder" + sd], s["elbow" + sd], s["wrist" + sd]))[R] for sd in "LR"}
        out["rest_elbow_lo"] = round(float(min(el[sd].min() for sd in "LR")), 1)
        out["rest_elbow_hi"] = round(float(max(el[sd].max() for sd in "LR")), 1)
        th = {}
        for sd in "LR":
            q = (s["knee" + sd] - s["hip" + sd])[R]
            th[sd] = np.degrees(np.arctan2((q * b[R]).sum(1), (q * -a[R]).sum(1)))
        out["rest_thigh_max"] = round(float(max(np.abs(th[sd]).max() for sd in "LR")), 1)
        out["rest_thigh_mean"] = round(float(np.mean([th[sd].mean() for sd in "LR"])), 1)
        # the scull: each wrist about its shoulder in the body frame
        sc = {}
        pps = []; hzs = []
        for sd in "LR":
            q = bf(s["wrist" + sd], s["shoulder" + sd])[R]
            if sd == "L": q[:, 0] *= -1.0
            q = q - q.mean(0)
            tt = np.arange(len(q)) * dt
            for k in range(3):
                q[:, k] -= np.polyval(np.polyfit(tt, q[:, k], 1), tt)
            sc[sd] = q
            u, sv, vt = np.linalg.svd(q, full_matrices=False)
            pc = _box(q @ vt[0], 0.1 / dt)
            pps.append(float(np.ptp(pc)))
            hzs.append(_best_hz(pc, dt, 0.15, 1.5)[0])
        out["scull_pp_lo"] = round(min(pps), 3); out["scull_pp_hi"] = round(max(pps), 3)
        out["scull_hz_lo"] = round(min(hzs), 2); out["scull_hz_hi"] = round(max(hzs), 2)
        out["scull_mirror_corr"] = round(float((sc["L"] * sc["R"]).sum() / max(1e-12, np.sqrt((sc["L"] ** 2).sum() * (sc["R"] ** 2).sum()))), 2)
        # the fin flutter: a toe's flick along b
        ev = []
        w8 = int(0.8 / dt)
        for sd in "LR":
            x = bf(s["toe" + sd], s["pelvis"])[R, 2]
            x = x - _box(x, 1.0 / dt)
            wpp = np.array([np.ptp(x[max(0, i - w8 // 2):i + w8 // 2 + 1]) for i in range(len(x))])
            for i in range(1, len(x) - 1):
                if wpp[i] >= 0.03 and wpp[i] >= wpp[i - 1] and wpp[i] >= wpp[i + 1]:
                    ev.append((float(i * dt), float(wpp[i])))
        ev.sort()
        merged = []
        for e in ev:
            if merged and e[0] - merged[-1][0] < 1.0:
                if e[1] > merged[-1][1]: merged[-1] = (merged[-1][0], e[1])
            else:
                merged.append(e)
        out["flutter_n"] = len(merged)
        out["flutter_pp_max"] = round(max([e[1] for e in merged]), 3) if merged else 0.0
        out["flutter_pp_min"] = round(min([e[1] for e in merged]), 3) if merged else 0.0
        span = (r_1 - r_0) * dt
        ts = [0.0] + [e[0] for e in merged] + [span]
        out["flutter_gap_max"] = round(float(max(np.diff(ts))), 2)
        out["flutter_t"] = [round(rest[0] + e[0], 2) for e in merged]
        # left / right differ
        def uarm(sd):
            return _ang(s["elbow" + sd], s["shoulder" + sd], s["shoulder" + sd] - a)
        def hipa(sd):
            q = s["knee" + sd] - s["hip" + sd]
            return np.degrees(np.arctan2((q * b).sum(1), (q * -a).sum(1)))
        el_all = {sd: 180.0 - _ang(s["shoulder" + sd], s["elbow" + sd], s["wrist" + sd]) for sd in "LR"}
        diffs = np.max(np.stack([np.abs(knee["L"] - knee["R"]), np.abs(el_all["L"] - el_all["R"]), np.abs(uarm("L") - uarm("R")), np.abs(hipa("L") - hipa("R"))], 1), 1)
        w2 = int(2.0 / dt)
        mins = [float(diffs[i:i + w2].max()) for i in range(r_0, r_1 - w2 + 1, max(1, int(0.1 / dt)))]
        out["rest_asym_min"] = round(min(mins), 1) if mins else None
        # rest drift
        hh = h[R]
        out["rest_drift_2s"] = round(float(max(np.ptp(hh[i:i + w2]) for i in range(0, len(hh) - w2 + 1, max(1, int(0.1 / dt))))), 3)
    # ---- the glide
    g0, g1 = int(glide[0] / dt), min(n, int(glide[1] / dt))
    runs = _runs(spd[g0:g1] >= 1.0)
    best = max(runs, key=lambda q: q[1] - q[0]) if runs else None
    out["glide_held_s"] = round((best[1] - best[0]) * dt, 2) if best else 0.0
    out["glide_toe_pp"] = None; out["glide_toe_hz"] = None; out["glide_coast_ratio"] = None
    if best:
        b0, b1 = g0 + best[0], g0 + best[1]
        i15 = b0 + int(1.5 / dt)
        out["glide_coast_ratio"] = round(float(spd[min(i15, n - 1)] / max(1e-3, spd[b0])), 2)
        if b1 - i15 > int(2.0 / dt):
            xs = {sd: bf(s["toe" + sd], s["pelvis"])[:, 2] for sd in "LR"}
            xs = {sd: (xs[sd] - _box(xs[sd], 2.5 / dt))[i15:b1] for sd in "LR"}
            w2 = int(2.0 / dt)
            pp = [float(np.median([np.ptp(xs[sd][i:i + w2]) for i in range(0, len(xs[sd]) - w2 + 1, max(1, int(0.1 / dt)))])) for sd in "LR"]
            out["glide_toe_pp"] = round(min(pp), 3)
            out["glide_toe_hz"] = round(_best_hz(0.5 * (xs["L"] + xs["R"]), dt, 0.2, 2.0)[0], 2)
    # ---- the let-go fold
    ig = int(t_letgo / dt)
    if ig < n - int(2.0 / dt):
        fast = spd[ig:] >= 0.8
        fast[:int(0.25 / dt)] = False     # (her last kick's upbeat finishes in the first 0.25 s: that is the kick, not the fold)
        sh_el = {sd: np.degrees(np.arcsin(np.clip((s["ankle" + sd][ig:, 1] - s["knee" + sd][ig:, 1]) / np.maximum(1e-6, np.linalg.norm(s["ankle" + sd][ig:] - s["knee" + sd][ig:], axis=1)), -1, 1))) for sd in "LR"}
        out["fold_shin_fast_max"] = round(float(max(sh_el[sd][fast].max() if fast.any() else -90.0 for sd in "LR")), 1)
        th_ = {}
        # (hover legs: RE-BASED) each knee's fold is measured from where it lies as the fold may start (its median over the
        # 0.5 s before her centre first slows under 0.78 m/s, m02 TRIM_FOLD_V.x), not at the let-go. The frog trim folded
        # 65 deg (18 -> 83), so the let-go's mid-kick knee (5-17 deg) hardly moved the half-way mark; the trailing trim folds
        # 12 deg (18 -> 30), and from the let-go's knee the half-way mark fell inside the coast (17-18 deg): 0.3-1.3 s apart
        # by the rate's kick phase. From the fold's start the two legs' half-folds are TRIM_FOLD_LAG's lead, as drawn
        isl = np.nonzero(spd[ig:] < 0.78)[0]
        i0 = int(isl[0]) if len(isl) else 0
        for sd in "LR":
            k = _box(knee[sd], 0.05 / dt)[ig:]
            k0 = float(np.median(k[max(0, i0 - int(0.5 / dt)):max(1, i0)])); k1 = float(k[-int(2.0 / dt):].mean())
            mid = 0.5 * (k0 + k1)
            idx = np.nonzero((k[i0:] - mid) * np.sign(k1 - k0) >= 0)[0]
            th_[sd] = float((i0 + idx[0]) * dt) if len(idx) else None
        out["fold_lr_offset"] = round(abs(th_["L"] - th_["R"]), 3) if (th_["L"] is not None and th_["R"] is not None) else None
    return out
