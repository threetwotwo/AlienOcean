"""Can she get lost on the bare sand? From every spot on it, 1.8 m over the ground: how many of the lone rocks and is any reef in open sight within SEE metres. Reads what
tools/blockout/garden_gentle_level.py leaves in /tmp/ao_garden_gentle.npz.   python3 tests/grey_garden_gentle_check.py"""
import os, sys
import numpy as np
from scipy.ndimage import map_coordinates as mc
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "tools", "blockout"))
import garden_rooms_level as L
SEE = 28.0                                        # m: how far a rock's outline still reads in this water (judged from the pictures of 29 Dec)
q = np.load("/tmp/ao_garden_gentle.npz"); d = np.load(L.CACHE); Z, y = q["Z"], q["y"]; h = lambda P: mc(Z, [(P[..., 0] - L.X[0]) / L.C, (P[..., 1] - y[0]) / L.C], order=1, mode="nearest")
E = np.array([(a, b) for a in np.arange(-34, 32, 3.) for b in np.arange(-78, -38, 3.)]); k = mc(q["K"], [(E[:, 0] - L.X[0]) / L.C, (E[:, 1] - y[0]) / L.C], order=1); E = E[k > 2.5]; eye = np.c_[E, h(E) + 1.8]
def seen(T):                                      # T: points of one thing; seen = a tenth of them in clear sight
    v = T[None] - eye[:, None]; l = np.linalg.norm(v, axis=2); s = np.linspace(.03, .94, 40); P = eye[:, None, None] + v[:, :, None] * s[None, None, :, None]; return ((P[..., 2] > h(P)).all(2) & (l < SEE)).mean(1) > .1
i = np.r_[0, np.cumsum(q["rn"])]; R = np.array([seen(q["rv"][a:b][::max((b - a) // 50, 1)]) for a, b in zip(i, i[1:])]); f = d["foot"]; f = f[f[:, 1] < -18]; r = np.random.default_rng(1); g = f[r.permutation(len(f))[:260]] + [0, 0, .7]
reef = np.zeros(len(eye), int)
for t in g: reef += seen(t[None])
reef = reef >= 2; any_ = R.any(0) | reef; two = R.sum(0) + reef
print("spots on the sand %d; the reef in sight from %.0f %%, a lone rock from %.0f %%, either from %.0f %%, two or more marks from %.0f %%" % (len(eye), 100 * reef.mean(), 100 * R.any(0).mean(), 100 * any_.mean(), 100 * (two > 1).mean())); print("nothing in sight at", E[~any_].astype(int).tolist()[:20]); print("each rock from", (100 * R.mean(1)).round().tolist(), "%"); sys.exit(any_.mean() < .95)
