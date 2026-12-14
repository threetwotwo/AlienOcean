#!/usr/bin/env python3
"""check_drawn.py: the girl's DRAWN frames, the way a viewer sees them (Gary 13 Dec: "the 119 checks failed to catch
some obvious bugs: limbs snapping on stairs, head teleporting/bobbing while riding the dolphin, jitter, elbows bending
backwards").

Reads the frame dumps of tests/test_body_stress.gd (BS_SKEL_DUMP=<dir>: every drawn bone's whole frame, every tick: the
frames the skin follows, MPFB body or stand-in alike; body_model.gd puts each mesh bone on its rig bone and turns the
forearm twist bones by the hand's roll, which D4 judges). Model-agnostic: every measure is on joint POSITIONS and frame
ROTATIONS against the body's own pelvis, with no bone-axis convention and no lengths of any one body.

  D1 snap (position): a joint that jumps in one tick. A one-tick step of s mm shows as a second difference of s mm at
     any tick rate, while smooth motion's second difference (a * dt^2) is far smaller and shrinks with the rate: a joint
     fails where its second difference against the pelvis is over SNAP_MM and over SNAP_X times the local level
     (median of the 13 ticks around it, + 1 mm). Head and neck in the pelvis frame = the rider's head path.
  D2 flip (rotation): a bone frame that turns more than FLIP_DEG in one tick against the pelvis, and over SNAP_X times
     its local level (eyes, lids and jaw are exempt: blinks and saccades are one-tick by design).
  D3 jitter: a joint whose motion against the pelvis reverses direction more than JIT_REV times within 0.5 s, each
     reversal over JIT_MM (a vibration a viewer sees; a smooth sway reverses about twice a second).
  D4 forearm: the hand's roll about the forearm must stay inside a person's range. With the elbow bent the thumb side of
     the hand (pinky knuckle -> index knuckle) never points away from the side the forearm flexes towards: supinated it
     points out along the elbow's hinge (0 deg), neutral towards the flexion side (90), pronated in (180). A roll past
     those (thumb pointing back, beyond FA_MARGIN) is the "elbow bent backwards" look on a skinned arm.

Moves across a gap in the rows (a frame the game skipped, B40) are not judged as one tick's.
The first SETTLE_S of a case are not judged (the case places the body there; tests/test_body_stress.gd settles).
Usage: check_drawn.py <dump dir or files...> [--fault snap|flip|jitter|twist|head] [--json]
       [--baseline tests/check_drawn_baseline.json --tag standin60 [--write-baseline]]
  --baseline: the faults still open when the check was written (15 Dec: 588 smaller pop clusters at 60 Hz, causes in
  plans/handover/girl_body.md) are debt: reported, and a case fails only on a new kind of fault or a worse one. Fix one,
  then re-write the baseline so it ratchets down.
  --fault plants one of Gary's faults into each dump (in memory) to prove the check catches it: exit 1 expected.
exit 0 = all green.
"""
import sys, os, json, glob, argparse
import numpy as np
import signal
signal.signal(signal.SIGPIPE, signal.SIG_DFL)     # (run_all shows the first lines through | head: a closed pipe ends the listing quietly)

SNAP_MM = 12.0      # mm: one-tick step a viewer sees on a limb at arm's length (a finger joint 12 mm ~ a knuckle width)
SNAP_ACC = 40.0     # m/s2: plus what a quick human reach's change of speed puts in one tick (a * dt^2: 100 mm at 20 Hz, 11 at 60, 3 at 120)
SNAP_X = 5.0        # times the local level
FLIP_DEG = 25.0     # deg in one tick against the pelvis
FLIP_ACC = 400.0    # rad/s2: plus a quick hand turn's change of rate in one tick (57 deg at 20 Hz, 6 at 60, 2 at 120)
JIT_MM = 1.5        # mm per tick of motion each side of a reversal
JIT_REV = 6         # reversals within 0.5 s
FA_MARGIN = 25.0    # deg past the anatomical range
FA_BEND = 10.0      # deg: elbow bent at least this for the hinge to be defined (the rig eases its stop in over 3-8 deg)
SETTLE_S = 0.75
EXEMPT = {"eye_l", "eye_r", "lid_l", "lid_r", "jaw"}


def load(p):
    d = json.load(open(p))
    R = np.array(d["rows"], dtype=np.float64)
    n = len(d["bones"])
    X = R[:, 1:].reshape(len(R), n, 4, 3)
    return d, R[:, 0], X


def plant(fault, names, t, X):
    X = X.copy()
    k = len(t) // 2
    ix = {nm: i for i, nm in enumerate(names)}
    if fault == "snap":       # a calf (knee) jumps 4 cm for one tick: the stair limb snap
        X[k, ix["calf_l"], 0, 1] += 0.04
    elif fault == "head":     # head and neck teleport 8 cm for one tick: the dolphin ride
        for b in ("head", "neck_upper", "neck_lower"):
            if b in ix: X[k, ix[b], 0, 2] += 0.08
    elif fault == "flip":     # an upper arm frame turns 120 deg about its bone for one tick
        i = ix["upperarm_r"]; B = X[k, i, 1:].T
        a = np.radians(120); y = B[:, 1] / np.linalg.norm(B[:, 1])
        K = np.array([[0, -y[2], y[1]], [y[2], 0, -y[0]], [-y[1], y[0], 0]])
        Rm = np.eye(3) + np.sin(a) * K + (1 - np.cos(a)) * K @ K
        X[k, i, 1:] = (Rm @ B).T
    elif fault == "jitter":   # a hand vibrates +-3 mm every tick for 1 s
        n = int(round(1.0 / (t[1] - t[0])))
        for j in range(k, min(len(t), k + n)):
            for b in [b for b in names if b.endswith("_l") and (b.startswith("hand") or b[:-2].rstrip("_0123") in ("index", "middle", "ring", "pinky", "thumb"))]:
                X[j, ix[b], 0, 0] += 0.003 * (1 if j % 2 else -1)
    elif fault == "twist":    # the hand rolled 180 deg about the forearm for 0.5 s (fingers with it)
        n = int(round(0.5 / (t[1] - t[0])))
        for sd in "l":
            e = ix["lowerarm_" + sd]; w = ix["hand_" + sd]
            for j in range(k, min(len(t), k + n)):
                ax = X[j, w, 0] - X[j, e, 0]; ax /= np.linalg.norm(ax)
                K = np.array([[0, -ax[2], ax[1]], [ax[2], 0, -ax[0]], [-ax[1], ax[0], 0]])
                Rm = np.eye(3) + 2 * K @ K    # 180 deg
                for b in names:
                    if b.endswith("_" + sd) and (b.startswith("hand") or any(b.startswith(f) for f in ("index", "middle", "ring", "pinky", "thumb"))):
                        i = ix[b]
                        X[j, i, 0] = X[j, w, 0] + Rm @ (X[j, i, 0] - X[j, w, 0])
                        X[j, i, 1:] = (Rm @ X[j, i, 1:].T).T
    return X


def local_level(a, h=6):
    out = np.empty_like(a)
    for k in range(len(a)):
        out[k] = np.median(a[max(0, k - h):k + h + 1])
    return out


def judge(path, fault=None):
    d, t, X = load(path)
    names = d["bones"]; dt = float(d["dt"])
    if fault: X = plant(fault, names, t, X)
    ix = {nm: i for i, nm in enumerate(names)}
    ip = ix.get("pelvis", 0)
    P = np.stack([X[:, ip, 1], X[:, ip, 2], X[:, ip, 3]], -1)     # columns = pelvis axes
    for c in range(3): P[:, :, c] /= np.linalg.norm(P[:, :, c], axis=1, keepdims=True)
    Po = X[:, ip, 0]
    ok = t >= SETTLE_S
    # (B40 frame hitches: the dump has no row for a tick the game skipped; a move across a gap is not one tick's)
    for g in np.where(np.diff(t) > 1.5 * dt)[0]:
        ok[max(0, g - 1):g + 4] = False
    rows = {"case": d.get("case", os.path.basename(path)), "rate": int(round(1.0 / dt)), "fails": []}
    worst = {"snap_mm": (0.0, "", 0.0), "flip_deg": (0.0, "", 0.0), "jit_rev": (0, "", 0.0), "fa_deg": (-999.0, "", 0.0)}

    def rel(i):
        return np.einsum("tji,tj->ti", P, X[:, i, 0] - Po)

    # D1 snap: pelvis in the world (it carries the whole body), every other joint against the pelvis
    for nm in names:
        if nm in EXEMPT: continue
        i = ix[nm]
        p = X[:, i, 0] if i == ip else rel(i)
        if len(p) < 5: continue
        # the tick's move against the mean of the moves either side: a jump (0, s, 0) shows whole, a steady change of
        # speed not at all, a speed set in one tick half
        dd = (p[1:] - p[:-1]) * 1000.0
        k2 = np.linalg.norm(dd[1:-1] - 0.5 * (dd[:-2] + dd[2:]), axis=1)
        lv = local_level(k2) + 1.0
        lim = SNAP_MM + SNAP_ACC * dt * dt * 1000.0
        okk = ok[2:-1]
        bad = (k2 > lim) & (k2 > SNAP_X * lv) & okk
        j = int(np.argmax(np.where(okk & (k2 > SNAP_X * lv), k2, 0)))
        if k2[j] > worst["snap_mm"][0] and okk[j] and k2[j] > SNAP_X * lv[j]: worst["snap_mm"] = (float(k2[j]), nm, float(t[j + 2]))
        for j in np.where(bad)[0][:3]:
            rows["fails"].append("D1 snap %s %.0f mm in one tick at %.2f s (limit %.0f, local %.1f)" % (nm, k2[j], t[j + 2], lim, lv[j] - 1.0))
    # D2 flip
    for nm in names:
        if nm in EXEMPT or ix[nm] == ip: continue
        i = ix[nm]
        B = np.stack([X[:, i, 1], X[:, i, 2], X[:, i, 3]], -1)
        for c in range(3): B[:, :, c] /= np.linalg.norm(B[:, :, c], axis=1, keepdims=True)
        Rr = np.einsum("tji,tjk->tik", P, B)
        tr = np.einsum("tij,tij->t", Rr[1:], Rr[:-1])
        a0 = np.degrees(np.arccos(np.clip((tr - 1.0) / 2.0, -1.0, 1.0)))
        ang = np.concatenate([[0.0], a0[1:-1] - 0.5 * (a0[:-2] + a0[2:]), [0.0]])     # (the tick's turn against the turns either side)
        lv = local_level(np.abs(ang)) + 1.0
        lim = FLIP_DEG + np.degrees(FLIP_ACC * dt * dt)
        bad = (ang > lim) & (ang > SNAP_X * lv) & ok[1:]
        j = int(np.argmax(np.where(ok[1:] & (ang > SNAP_X * lv), ang, 0)))
        if ang[j] > worst["flip_deg"][0] and ang[j] > SNAP_X * lv[j]: worst["flip_deg"] = (float(ang[j]), nm, float(t[j + 1]))
        for j in np.where(bad)[0][:3]:
            rows["fails"].append("D2 flip %s %.0f deg in one tick at %.2f s (limit %.0f, local %.1f)" % (nm, ang[j], t[j + 1], lim, lv[j] - 1.0))
    # D3 jitter
    win = max(2, int(round(0.5 / dt)))
    for nm in names:
        if nm in EXEMPT or ix[nm] == ip: continue
        p = rel(ix[nm])
        v = np.diff(p, axis=0) * 1000.0
        sp = np.linalg.norm(v, axis=1)
        rev = (np.einsum("ti,ti->t", v[1:], v[:-1]) < -0.5 * sp[1:] * sp[:-1]) & (sp[1:] > JIT_MM) & (sp[:-1] > JIT_MM) & ok[2:]
        if not rev.any(): continue
        cs = np.concatenate([[0], np.cumsum(rev)])
        cnt = cs[win:] - cs[:-win]
        j = int(np.argmax(cnt))
        if cnt[j] > worst["jit_rev"][0]: worst["jit_rev"] = (int(cnt[j]), nm, float(t[j + 2]))
        if cnt[j] > JIT_REV:
            rows["fails"].append("D3 jitter %s %d reversals over %.1f mm within 0.5 s from %.2f s" % (nm, cnt[j], JIT_MM, t[j + 2]))
    # D4 forearm roll
    for sd, sgn in (("l", -1.0), ("r", 1.0)):
        need = ["upperarm_" + sd, "lowerarm_" + sd, "hand_" + sd, "index_01_" + sd, "pinky_01_" + sd]
        if not all(b in ix for b in need): continue
        S, E, W, I, Pk = (X[:, ix[b], 0] for b in need)
        u = E - S; f = W - E
        u /= np.linalg.norm(u, axis=1, keepdims=True); f /= np.linalg.norm(f, axis=1, keepdims=True)
        bend = np.degrees(np.arccos(np.clip(np.einsum("ti,ti->t", u, f), -1, 1)))
        h = np.cross(u, f) * sgn
        hn = np.linalg.norm(h, axis=1, keepdims=True); h = h / np.maximum(hn, 1e-9)
        a = -u - np.einsum("ti,ti->t", -u, f)[:, None] * f
        a /= np.maximum(np.linalg.norm(a, axis=1, keepdims=True), 1e-9)
        r = I - Pk
        r = r - np.einsum("ti,ti->t", r, f)[:, None] * f
        phi = np.degrees(np.arctan2(np.einsum("ti,ti->t", r, a), np.einsum("ti,ti->t", r, h)))
        # past the range: the thumb side pointing away from the flexion side, beyond the margin (phi in (-180+m, -m))
        past = np.where(phi < 0, np.minimum(-phi, 180.0 + phi), 0.0)
        m = (bend > FA_BEND) & ok
        if not m.any(): continue
        j = int(np.argmax(np.where(m, past, -1)))
        if past[j] > worst["fa_deg"][0]: worst["fa_deg"] = (float(past[j]), "forearm_" + sd, float(t[j]))
        badm = m & (past > FA_MARGIN)
        if badm.any():
            js = np.where(badm)[0]
            rows["fails"].append("D4 forearm_%s hand rolled %.0f deg past a person's range at %.2f s (%d ticks, %.2f s in all; elbow bent %.0f deg)" % (
                sd, past[js].max(), t[js[np.argmax(past[js])]], len(js), len(js) * dt, bend[js[np.argmax(past[js])]]))
    rows["worst"] = {k: {"value": round(v[0], 2), "bone": v[1], "t": round(v[2], 2)} for k, v in worst.items()}
    return rows


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("paths", nargs="+")
    ap.add_argument("--fault", default="")
    ap.add_argument("--json", action="store_true")
    ap.add_argument("--baseline", default="", help="json of each case's worst D1-D4 today (the open debt): a case fails only past it")
    ap.add_argument("--tag", default="", help="baseline key (body + rate), e.g. standin60")
    ap.add_argument("--write-baseline", action="store_true")
    a = ap.parse_args()
    base_all = json.load(open(a.baseline)) if (a.baseline and os.path.exists(a.baseline)) else {}
    base = base_all.get(a.tag, {}) if not a.fault else {}
    new_base = {}
    files = []
    for p in a.paths:
        files += sorted(glob.glob(os.path.join(p, "*.skel.json"))) if os.path.isdir(p) else [p]
    if not files:
        print("FAIL check_drawn: no frame dumps (BS_SKEL_DUMP)"); sys.exit(1)
    allok = True; out = []
    for f in files:
        r = judge(f, a.fault or None)
        out.append(r)
        w = r["worst"]
        cid = r["case"].split(" ")[0]
        wv = {"D1": w["snap_mm"]["value"], "D2": w["flip_deg"]["value"], "D3": w["jit_rev"]["value"], "D4": max(0.0, w["fa_deg"]["value"])}
        kinds = sorted(set(m[:2] for m in r["fails"]))
        new_base[cid] = {k: wv[k] for k in kinds}
        # RATCHET: a fault open today (in the baseline, with its worst value) is debt, reported; the case fails if a
        # kind appears that it did not have, or its worst grows past the recorded worst by 15 % (+ a little)
        b = base.get(cid, {})
        slack = {"D1": 2.0, "D2": 2.0, "D3": 1.0, "D4": 3.0}
        hard = [m for m in r["fails"] if m[:2] not in b or wv[m[:2]] > float(b[m[:2]]) * 1.15 + slack[m[:2]]]
        tag = "PASS" if not r["fails"] else ("DEBT" if not hard else "FAIL")
        allok &= not hard
        print("%s  D %s @%d Hz: snap %.0f mm (%s %.2f s), flip %.0f deg (%s), jitter %d rev (%s), forearm past range %.0f deg (%s %.2f s)" % (
            tag, r["case"].split(" ")[0], r["rate"], w["snap_mm"]["value"], w["snap_mm"]["bone"], w["snap_mm"]["t"], w["flip_deg"]["value"], w["flip_deg"]["bone"],
            w["jit_rev"]["value"], w["jit_rev"]["bone"], max(0.0, w["fa_deg"]["value"]), w["fa_deg"]["bone"], w["fa_deg"]["t"]))
        if tag == "DEBT": print("    open debt, within its recorded worst: %s" % ", ".join("%s %.0f" % (k, float(b[k])) for k in kinds))
        for kind in ("D1", "D2", "D3", "D4"):
            ms = [m for m in r["fails"] if m.startswith(kind)]
            for m in ms[:2]: print("    " + m)
            if len(ms) > 2: print("    %s ... %d more" % (kind, len(ms) - 2))
    if a.write_baseline and a.baseline and a.tag:
        base_all[a.tag] = new_base
        json.dump(base_all, open(a.baseline, "w"), indent=0, sort_keys=True)
        print("BASELINE %s written: %d cases with open faults" % (a.tag, len(new_base)))
    if a.json: print("CHECK_DRAWN " + json.dumps(out))
    sys.exit(0 if allok else 1)


if __name__ == "__main__":
    main()
