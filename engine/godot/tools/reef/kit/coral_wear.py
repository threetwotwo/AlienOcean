"""coral_wear.py 0.1.0 (hero corals thread, 24 Dec 2026): what a life does to a coral. Gary 24 Dec: "They look copy. Need an imperfection / erosion pass".
A shape word with a life behind it, "f.2" instead of "f", is another colony of the same kind: grown from its own seed to its own proportions, then lived in. Life 0 is the untouched one.
Every mark has a cause, and is made in the shape before it is painted, so the far levels carry it too:
  storm    one weather side per colony: arms there are broken off, thick and blunt, and most have put out a few thin fingers since; something heavy once fell on it and left a hollow in the crown
  death    a patch died from the foot or from an old break outward; its skeleton is worn a little lower than the living skin, which stands round it as a raised lip; short turf and pink crust took it over
  bites    fish nip the rims of plates; a slab broke off
Restraint: the big calm shape stays. Dead skin is a tenth of a colony, never white (white = bleached = a sick reef)."""
import numpy as np
from scipy import ndimage
import coral_kit as K

TURF, CRUST, BARE = map(K.srgb, ("#8c826e", "#ab8f97", "#b3a797"))      # short brown turf, pink stone crust, bare old skeleton
OWN = .70      # how much of the coral's own tone its dead skin keeps

def life(shape):      # "f.2" -> ("f", 2)
    s, _, n = shape.partition("."); return s, int(n or 0)

def rng(o, n): return np.random.default_rng(o["seed"] * 1000 + n)

def noise(V, size, g, k=3):      # soft patches about size wide, -1..1, the same in every direction
    f = np.zeros(len(V))
    for w in size / 1.7 ** np.arange(k): d = g.normal(size=(12, 3)); d *= (g.uniform(.6, 1.2, 12) / np.linalg.norm(d, axis=1) * np.pi / w)[:, None]; f += w ** .6 * np.cos(V @ d.T + g.uniform(0, 6.28, 12)).sum(1)
    return np.clip(f / (2 * f.std() + 1e-9), -1, 1)

def storm(S, A, R, st, W, g, hit=.34, dent=1, finger=.0092):
    """Breaks arms. S shoots (parents before children), A ages, R radii, per point. -> the same three, plus per shoot how dead it is (0..1)."""
    a = g.uniform(0, 6.28); wind = np.array([np.cos(a), 0, np.sin(a)]); ends = np.array([s["P"][-1] for s in S]); r = np.linalg.norm(ends * [1, 0, 1], axis=1); cut = {}; dents = []
    for _ in range(dent): i = int(np.argmax((ends @ wind) * g.uniform(.2, 1, len(S)) + .4 * ends[:, 1])); dents.append((ends[i] * [.88, 1.0, .88], W * g.uniform(.24, .36)))
    for j, s in enumerate(S):
        P, m = s["P"], len(s["P"]); face = .5 + .5 * (K.unit(ends[j] * [1, 0, 1]) @ wind); p = hit * face ** 2 * (.4 + .6 * r[j] / W) * (1 if m * st > .10 else .25)
        for c, w in dents:
            d = np.linalg.norm((P - c) * [1, .7, 1], axis=1) / w; k = np.flatnonzero(d < g.uniform(.80, 1.05))
            if len(k): cut[j] = max(int(k[0]), 4 if s["par"] < 0 else 3)
        if j not in cut and g.random() < p and m > 7: cut[j] = max(int(m * g.uniform(.35, .80)), 4)
    out, oA, oR, dead, new = [], [], [], [], {}
    for j, s in enumerate(S):
        if s["par"] >= 0 and (s["par"] not in new or s["i"] >= len(out[new[s["par"]]]["P"]) - 1): continue
        q = cut.get(j, len(s["P"])); new[j] = len(out); P = s["P"][:q]; out.append({**s, "P": P, "par": new.get(s["par"], -1)}); oA.append(A[j][:q]); oR.append(R[j][:q]); dead.append(0.)
        if q == len(s["P"]): continue
        d = K.unit(P[-1] - P[-2]); me = new[j]
        if g.random() < .30: dead[me] = g.uniform(.6, 1); continue      # it never healed
        for f in range(g.integers(1, 4)):      # it lived: thin fingers stand up from the thick stump
            u = K.unit(np.cross(d, g.normal(size=3))); t = K.unit(d + u * g.uniform(.5, 1.1) + [0, .5, 0]); L = int(g.uniform(.030, .085) / st) + 2; q0 = P[-1] + u * oR[me][-1] * .45; X = [q0]
            for _ in range(L): t = K.unit(t + [0, .06, 0]); X.append(X[-1] + t * st)
            X = np.array(X); out.append(dict(P=X, par=me, i=len(P) - 1, order=s["order"] + 1)); b = np.arange(len(X) - 1, -1, -1) * st; oA.append(b); oR.append(finger * (1 + 2.2 * b)); dead.append(0.)
    return out, oA, oR, np.array(dead)

def lumpy(P, r, g, k=.13):      # no arm is a turned rod: it swells and narrows where a year was good or bad
    x = np.arange(len(P)) * .012; return r * (1 + k * (np.sin(x * g.uniform(38, 60) + g.uniform(0, 6.28)) * .6 + np.sin(x * g.uniform(80, 130) + g.uniform(0, 6.28)) * .4))

def patches(V, N, spots, g, size=.09, rag=.55):      # dead 0..1 round each spot (point, radius); its edge wanders as the living skin gained and lost ground
    f = noise(V, size, g); d = np.zeros(len(V))
    for p, r in spots: d = np.maximum(d, np.clip((1 + rag * f - np.linalg.norm(V - p, axis=1) / r) / .10 + .5, 0, 1))
    return d

def erode(V, F, N, dead, deep, lip, Wm, g):      # the dead part lies lower and is pitted, the living edge stands up round it
    for _ in range(2): dead = .5 * dead + .5 * (Wm @ dead)
    edge = 4 * dead * (1 - dead); pit = noise(V, .016, g, 2); V = V + N * (lip * edge * (1 - dead) - deep * dead * (1 + .45 * pit))[:, None]; return V, K.normals(V, F), dead

def paint(C, dead, V, N, g):      # one calm story per patch: pink crust where the living skin has just gone and on the shaded side, brown turf in the light behind it, old skeleton showing through where it is thin
    t = np.clip(.45 + .7 * N[:, 1] + .35 * noise(V, .09, g), 0, 1)[:, None] * np.clip(dead * 2 - 1, 0, 1)[:, None]; X = CRUST * (1 - t) + TURF * t; b = np.clip(noise(V, .05, g) - .35, 0, 1)[:, None]; X = X * (1 - b) + BARE * b
    L = np.array([.2126, .7152, .0722]); own = np.median(C, 0); own = own * .78 + (own @ L) * .22; X = OWN * own * .66 + (1 - OWN) * X * min(1, .75 * (own @ L) / (np.array(TURF) @ L))      # near the coral's own colour and always a step darker: a field stays one colour from afar (blind judges, 24 Dec), brown on violet shouted
    X = X * (1 + .10 * noise(V, .018, g, 2) - .42 * np.clip(4 * dead * (1 - dead), 0, 1) * (dead > .5))[:, None];      # the shade under the living rim: without it a patch is a flat stain (garden's lead, 24 Dec)
    e = (4 * dead * (1 - dead) * (dead < .5))[:, None] * .45; C = C * (1 - e) + np.minimum(C * 1.3 + .06, 1) * e; return C * (1 - dead[:, None]) + X * dead[:, None]

def slab(S, c, u, r, g):      # a piece of a plate broke off along a rough line. S holds this one plate only: in a field with the others the cut would go through them all
    X = [x - q for x, q in zip(S.axes([0, 0, 0], S.D.shape), c)]; w = np.array([-u[2], 0, u[0]]); x = X[0] * u[0] + X[2] * u[2]; y = X[0] * w[0] + X[2] * w[2]; a, b, p = g.uniform(.62, .80), g.uniform(-.18, .18), g.uniform(0, 6.28, 2)
    line = r * (a + .05 * np.sin(y / r * 9 + p[0]) + .015 * np.sin(y / r * 21 + p[1])) + b * y; S.D = np.maximum(S.D, x - line).astype(np.float32)
    return [(c + u * r * a * .92 + [0, .06 * r, 0], r * g.uniform(.12, .22))]

def bites(S, c, r, g, n):      # half-round nips out of a rim, two or three side by side where one fish fed
    a = g.uniform(0, 6.28, max(1, n // 2)); X = [x - q for x, q in zip(S.axes([0, 0, 0], S.D.shape), c)]; out = []
    for k in range(n):
        w = a[k % len(a)] + (k // len(a)) * g.uniform(.12, .2); q = np.array([np.cos(w), 0, np.sin(w)]) * r * g.uniform(.98, 1.08); b = r * g.uniform(.09, .17)
        S.D = np.maximum(S.D, b - np.hypot(X[0] - q[0], X[2] - q[2])).astype(np.float32); out.append((c + q * .9 + [0, .08 * r, 0], b * .7))
    return out

def heal(S, r, k=.10):      # seen from above no corner of the rim is sharper than k x r: a horn left between two cuts wore off long ago
    m = (S.D < 0).any(1); d = ndimage.distance_transform_edt(m); n = k * r / S.h; core = ndimage.gaussian_filter((ndimage.distance_transform_edt(d <= n) - ndimage.distance_transform_edt(d > n) - n) * S.h, 1.5); S.D = np.maximum(S.D, core[:, None, :]).astype(np.float32)

def tear(P, par, W, T, g, n=2):      # a sea fan: what was ripped out, and everything that hung on it. P flat (x, y); parents before children -> dropped or not, and the torn places
    gone = np.zeros(len(P), bool); spots = []
    for k in range(n):
        a = g.uniform(-1.15, 1.15); far = g.uniform(.55, .95) if k else g.uniform(.80, .98); c = np.array([np.sin(a) * W * far, .50 * T + np.cos(a) * .45 * T * far]); r = W * (g.uniform(.22, .36) if k == 0 else g.uniform(.10, .18)); q = (P - c) @ np.array([[np.cos(a), -np.sin(a)], [np.sin(a), np.cos(a)]]).T
        gone |= np.hypot(q[:, 0] * 1.5, q[:, 1] * .8) < r * (1 + .25 * np.sin(np.arctan2(q[:, 1], q[:, 0]) * 3 + k)); spots.append((c, r))
    for i in range(1, len(P)): gone[i] |= gone[par[i]]
    return gone, spots

def for_grower(z, n):      # a worn piece for the reef grower: its colour comes from the lagoon's tones, by the ramp in the vertex alpha. Below .09 the file's own paint shows (look/coral_tones.gdshaderinc): the holdfast, old bare skeleton overgrown like the stone round it (as kit/worn.py's stone, reef thread)
    def stone(V):
        g = np.random.default_rng(7); h = V @ n; k = np.clip((.036 + .020 * noise(V, .07, g) - h) / .022, 0, 1); t = np.clip(.5 + .6 * noise(V, .10, g), 0, 1)[:, None]; return k * k * (3 - 2 * k), (BARE * (1 - t) + CRUST * t) * (.78 + .12 * noise(V, .03, g, 2))[:, None]
    k, X = stone(z["V"]); d = z.get("gone", np.zeros(len(k))); r = np.ravel(z["ramp"]); r = np.maximum(r * (1 - d) + d * (.14 + .05 * noise(z["V"], .03, np.random.default_rng(8), 2)), .09) * (1 - k); z = {**z, "C": np.clip(X, 0, 1), "ramp": r[:, None]}
    if "cV" in z: k, X = stone(z["cV"]); z.update(cC=np.clip(X, 0, 1), cR=(np.maximum(np.ravel(z["cR"]), .09) * (1 - k))[:, None])
    return z

def cut_net(P, par, R, g):      # a table's net of arms (x, z) after its life: a piece of the plate broke off, fish nipped the rim. Cut before anything grows on it, so every edge is round. -> which points stay, where it broke (point, radius)
    out = np.zeros(len(P), bool); spots = []
    if g.random() < .7: a = g.uniform(0, 6.28); u = np.array([np.cos(a), np.sin(a)]); w = np.array([-u[1], u[0]]); y = P @ w; s = g.uniform(.55, .78); out |= P @ u > R * s + .05 * R * np.sin(y / R * 9 + a) + g.uniform(-.2, .2) * y; spots.append((u * R * s * .9, R * g.uniform(.16, .30)))
    for _ in range(int(g.integers(2, 5))): a = g.uniform(0, 6.28); q = np.array([np.cos(a), np.sin(a)]) * R * g.uniform(.92, 1.05); b = R * g.uniform(.12, .22); out |= np.linalg.norm(P - q, axis=1) < b; spots.append((q * .86, b * .5))
    out[np.linalg.norm(P - P[0], axis=1) < .32 * R] = False
    for i in range(1, len(P)): out[i] |= out[par[i]]
    return ~out, spots
