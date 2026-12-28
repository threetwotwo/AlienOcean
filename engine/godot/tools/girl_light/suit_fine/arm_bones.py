"""Bones that share a turn along her arm (28 Dec 2026, Gary: "Idk if this is because of the baggy sleeves, but the shoulder bicep area seems off").
  arm_bones.py BIND.json OUT.json      writes them down for the game (girl_model.gd _arms), and hangs the knots of the moving cloth on them
What was wrong: her whole arm turned in one joint. Cloth between trunk and arm was half of the one and half of the other, and the middle of two places that far apart lies near the joint: turned about itself (hand on hip) the
sleeve was wrung to two thirds of its girth, held up it caved in. Now a turn is taken in steps: 'round' has half of the arm's swing, 'tw0' all of its swing and none of its turning about itself, 'tw1' and 'tw2' a third and two
thirds of that; 'upperarm' has all, at the elbow. 'bend' has half of the elbow's bend."""
import json, sys
import numpy as np
from scipy.spatial.transform import Rotation as R
from sleeve import shaped
NEW = ("upperarm_round", "upperarm_tw0", "upperarm_tw1", "upperarm_tw2", "lowerarm_bend"); TURN = (0., 1 / 3, 2 / 3, 1.); AT = (.06, .34, .60, .86)      # how far down the upper arm each step of the turning is reached
FORE = ("lowerarm", "hand", "index", "middle", "ring", "pinky", "thumb", "palm")
def named(side): return [b + "_" + side for b in NEW]
def old(names): return [n for n in names if n[:-2] not in NEW]
def tent(x): x = np.clip(x, 0, 1); return np.maximum(1 - 2 * x, 0), 1 - np.abs(2 * x - 1), np.maximum(2 * x - 1, 0)

def shared(D, V, names, bones):
    """D: how much each point hangs on each of `names`, without the new bones; V: where it is in the made pose. Gives the same for names + the new ones of both sides"""
    out = np.c_[D, np.zeros((len(D), 2 * len(NEW)))]; n = len(names); o = lambda b: np.array(bones[b]["o"], float)
    for k, s in enumerate("lr"):
        up = names.index("upperarm_" + s); fore = [i for i, b in enumerate(names) if b.startswith(FORE) and b.endswith("_" + s)]; a, e = o("upperarm_" + s), o("lowerarm_" + s); L = np.linalg.norm(e - a); F = D[:, fore].sum(1); A = np.minimum(D[:, up] + F, 1); new = n + k * len(NEW)
        trunk, half, arm = tent(A); rest = [i for i in range(n) if i != up and i not in fore]; out[:, rest] *= np.where(A > 1e-6, trunk / np.maximum(1 - A, 1e-9), 1)[:, None]; out[:, new] = half
        upper, bend, lower = tent(F / np.maximum(A, 1e-9)); out[:, new + 4] = arm * bend; out[:, fore] = D[:, fore] / np.maximum(F, 1e-9)[:, None] * (arm * lower)[:, None]
        u = np.clip((V - a) @ (e - a) / L ** 2, AT[0], AT[-1]); j = np.clip(np.searchsorted(AT, u, "right") - 1, 0, 2); f = (u - np.take(AT, j)) / (np.take(AT, j + 1) - np.take(AT, j)); f = f * f * (3 - 2 * f); col = np.array([new + 1, new + 2, new + 3, up]); out[:, col] = 0; r = np.arange(len(D)); out[r, col[j]] += arm * upper * (1 - f); out[r, col[j + 1]] += arm * upper * f
    return out

def turned(M, names, bones):
    """M: poses x joints x 4 x 3 (made pose -> now, one row for each of x, y, z and the place), as tools/girl_clip_dump.gd writes them. Gives the new bones', in the order of shared(). The same as girl_model.gd _arms"""
    Q = lambda b: R.from_matrix(M[:, names.index(b), :3].transpose(0, 2, 1)); T = lambda b: M[:, names.index(b), 3]; o = lambda b: np.array(bones[b]["o"], float); out = []
    def put(q, at, joint): m = np.zeros((len(M), 4, 3)); m[:, :3] = q.as_matrix().transpose(0, 2, 1); m[:, 3] = at - q.apply(np.tile(joint, (len(M), 1))); out.append(m)
    for s in "lr":
        a, e = o("upperarm_" + s), o("lowerarm_" + s); ax = (e - a) / np.linalg.norm(e - a); chest, arm, fore = Q("spine_03"), Q("upperarm_" + s), Q("lowerarm_" + s); rel = chest.inv() * arm; d = rel.apply(ax); q = np.c_[np.cross(ax, d), 1 + d @ ax]; swing = R.from_quat(q / np.maximum(np.linalg.norm(q, axis=1), 1e-9)[:, None])
        at = arm.apply(a) + T("upperarm_" + s); mid = (at + chest.apply(a) + T("spine_03")) / 2; put(chest * R.from_rotvec(swing.as_rotvec() / 2), mid, a); w = (swing.inv() * rel).as_quat(); turn = 2 * np.arctan2(w[:, :3] @ ax, w[:, 3]); turn = (turn + np.pi) % (2 * np.pi) - np.pi
        for f in TURN[:3]: put(chest * swing * R.from_rotvec(ax * (turn * f)[:, None]), at, a)
        put(arm * R.from_rotvec((arm.inv() * fore).as_rotvec() / 2), fore.apply(e) + T("lowerarm_" + s), e)
    return np.stack(out, 1)

if __name__ == "__main__":
    b = json.load(open(sys.argv[1])); bones = b["bones"]
    if "arm_share" not in b:
        names = list(bones); K = [k for k in b["cloth"]["knots"] if k]; D = np.zeros((len(K), len(names))); [D.__setitem__((i, names.index(j)), w) for i, k in enumerate(K) for j, w in zip(k["b"], k["w"])]
        D /= D.sum(1)[:, None]; at = np.array([k["p"] for k in K]); new = shaped(at, np.stack([D[:, [i for i, q in enumerate(names) if q.startswith(("upperarm",) + FORE) and q.endswith("_" + s)]].sum(1) for s in "lr"], 1), bones); [k.update(p=q.round(4).tolist()) for k, q in zip(K, new)]; D = shared(D, at, names, bones); every = names + named("l") + named("r")
        for k, d in zip(K, D): j = [i for i in np.argsort(-d)[:5] if d[i] > .02]; k["b"] = [every[i] for i in j]; k["w"] = (d[j] / d[j].sum()).round(3).tolist()
        for s in "lr": bones.update({n: dict(bones[n.split("_")[0] + "_" + s]) for n in named(s)})
        b["arm_share"] = dict(about="bones that share the turn of her arm along it (tools/girl_light/suit_fine/arm_bones.py, girl_model.gd _arms)", bones=named("l") + named("r"), turn=TURN[:3])
    json.dump(b, open(sys.argv[2], "w"), separators=(",", ":")); print("bones", len(bones))
