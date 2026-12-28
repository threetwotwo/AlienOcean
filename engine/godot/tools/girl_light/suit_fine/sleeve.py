"""The shape of her sleeves (28 Dec 2026, Gary: "the shoulder bicep area seems off"). Used by shoulder.py and arm_bones.py.
A padded jacket is round over the shoulder, widest at the upper arm and slimmer towards the wrist. Hers was the other way round: over the joint the cloth lay 2 cm lower than on either side of it, so a raised arm looked
broken off there, and the widest place was the elbow. One smooth change of the whole sleeve, point for point: pads, sewn lines and folds go along with it."""
import numpy as np
LINE = ((-.05, 1.), (.10, 1.), (.15, 1.03), (.20, 1.), (.24, .945), (.28, .915), (.31, .92), (.34, .955), (.37, 1.), (.50, 1.))      # m down the arm from the joint: how wide against before. The last 2 cm keep the cuff's width
CAP = ((-.045, 0.), (-.02, .004), (.00, .009), (.02, .0125), (.04, .0115), (.06, .006), (.08, .002), (.11, .001), (.15, .004), (.19, .002), (.23, 0.), (.50, 0.))      # and how much is laid on top, m, on the side that faces away from her
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def soft(line, t):      # through the points of a line without a corner
    x, y = np.array(line).T; q = np.linspace(x[0], x[-1], 1101); v = np.interp(q, x, y); s = int(round(.012 / (q[1] - q[0]))); k = np.exp(-(np.arange(-3 * s, 3 * s + 1) / s) ** 2 / 2); return np.interp(t, q, np.convolve(np.pad(v, 3 * s, mode="edge"), k / k.sum(), "valid"))

def along(P, L):      # m down the arm; the way out from its middle line; both go along with it round the elbow
    A, B, C = L; l1, l2 = np.linalg.norm(B - A), np.linalg.norm(C - B); u, v = (B - A) / l1, (C - B) / l2; t1, t2 = (P - A) @ u, (P - B) @ v; w = ss(-.05, .05, (P - B) @ ((u + v) / np.linalg.norm(u + v)))
    return t1 * (1 - w) + (l1 + t2) * w, (P - A - t1[:, None] * u) * (1 - w[:, None]) + (P - B - t2[:, None] * v) * w[:, None], u

def shaped(P, arm, bones):
    """P: points; arm: how much each hangs on the left and on the right arm (n x 2)"""
    out = P.copy()
    for i, s in enumerate("lr"):
        L = [np.array(bones[b + "_" + s]["o"], float) for b in ("upperarm", "lowerarm", "hand")]; t, o, u = along(P, L); r = np.maximum(np.linalg.norm(o, axis=1), 1e-6); up = np.array([-1. if s == "l" else 1., 0, 0]); up = up - u * (up @ u); up /= np.linalg.norm(up); side = ss(-.25, .95, (o @ up) / r)
        out += o * ((soft(LINE, t) - 1) * ss(.5, .95, arm[:, i]))[:, None] + o / r[:, None] * (soft(CAP, t) * side * ss(.0, .25, arm[:, i]))[:, None]
    return out

def leaning(P, N, arm, bones, h=1e-4):      # the way the changed cloth faces
    J = np.stack([(shaped(P + h * e, arm, bones) - shaped(P - h * e, arm, bones)) / (2 * h) for e in np.eye(3)], 2); n = np.einsum("nij,nj->ni", np.linalg.inv(J).transpose(0, 2, 1), N); return n / np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
