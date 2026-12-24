"""A chimney through the First Cave's roof, along the midday sun, so that its light lands where the nurse sharks sleep (12 to 1 o'clock with the Canyons' turn). Cut through every rock piece it meets, with
walls of its own; she can swim up it. And the picture's sleeping nurse shark as one body for the game's own three (blockout_colony.gd "rest"). Usage: first_cave_light.py <raw folder> <pack>, after first_cave.py, before coral_trees_bake.gd. Run again, it starts from the uncut pieces it kept (raw folder/uncut)."""
import base64, json, os, shutil, struct, sys
import numpy as np
from scipy.spatial import cKDTree
HERE = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")); sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from canyons_level import raw, skin_down
from picture_corals import glb
from ledge_rock import noise3
FOOT = np.array([25.7, -20.4, -19.3]); SUN = np.array([.19, -.028, .981]); SUN = SUN / np.linalg.norm(SUN)      # where the light lands; toward the midday sun, in the water
WIDE = 1.75; LOW, HIGH = -12.0, -1.0      # m; the roof lies between these heights
E1 = np.cross([0, 1.0, 0], SUN); E1 /= np.linalg.norm(E1); E2 = np.cross(SUN, E1)

def rim(a, h):      # its width by angle and height: uneven, wider at both mouths
    x, y = np.cos(a) * 1.6, np.sin(a) * 1.6; return WIDE * (1 + .16 * noise3(x + 9, y + 9, h * .5 + 20, 1.5, 31) + .06 * noise3(x + 9, y + 9, h + 20, .5, 32))
def flat(v):
    d = v - FOOT; h = d @ SUN; x, y = d @ E1, d @ E2; return np.arctan2(y, x), np.hypot(x, y), h
def read(f):
    b = open(f, "rb").read(); nv, ni = struct.unpack("<ii", b[:8]); a = np.frombuffer(b, "<f4", nv * 10, 8); q = lambda s: (lambda m: np.c_[m[:, 0], -m[:, 2], m[:, 1]].astype(float))(a[s * nv * 3:(s + 1) * nv * 3].reshape(-1, 3))
    return q(0), q(1), a[nv * 6:].reshape(-1, 4).astype(float), np.frombuffer(b, "<i4", ni, 8 + nv * 40).reshape(-1, 3)[:, ::-1].copy()

def fine(v, N, K, t, most=.45):      # wide faces near the hole are quartered first: a flat lid (shadow and collision pieces are coarse) has no corner inside it, so it stayed shut (24 Dec)
    while True:
        Q = v[t]; c = Q.mean(1); wide = np.linalg.norm(Q - np.roll(Q, 1, 1), axis=2).max(1); _, r, h = flat(c); e = np.where((wide > most) & (r < 2.6 + wide) & (c[:, 2] > LOW - wide) & (c[:, 2] < HIGH + wide))[0]
        if not len(e): return v, N, K, t
        a, b, c = t[e].T; k = len(v); m = len(e); mid = lambda q: np.r_[q, (q[a] + q[b]) / 2, (q[b] + q[c]) / 2, (q[c] + q[a]) / 2]; v, N, K = mid(v), mid(N), mid(K); x = k + np.arange(m); y = x + m; z = y + m
        t = np.r_[np.delete(t, e, 0), np.c_[a, x, z], np.c_[x, b, y], np.c_[z, y, c], np.c_[x, y, z]]

def cut(v, t):      # faces wholly inside go; what is left is pulled out to the rim, so the hole's edge is clean
    a, r, h = flat(v); R = rim(a, h); on = (v[:, 2] > LOW) & (v[:, 2] < HIGH) & (r < R); t = t[~on[t].all(1)]; e = np.where(on)[0]
    v = v.copy(); v[e] = FOOT + SUN * h[e, None] + (E1 * np.cos(a[e])[:, None] + E2 * np.sin(a[e])[:, None]) * R[e, None]; return v, t, len(e)

BEDS = [[25.9, -20.9, 285, 3.0], [24.5, -19.3, 62, 2.8], [24.85, -20.75, -8, 2.6]]      # the picture's: x, y, heading (degrees from east, against the clock), length
def shark(RAW, PACK):      # the seven parts of its scene (its src/nurse.py) in one: 1 m long, nose north, belly at 0
    V, N, K, T, k = [], [], [], [], 0
    for j in range(7):
        a, n, c, t = glb(os.path.join(PACK, "mesh", "nurse0_%d.glb" % j)); V.append(a); N.append(n); K.append(c[:, :3]); T.append(t + k); k += len(a)
    V, N, K, T = [np.concatenate(q).astype(float) for q in (V, N, K, T)]; g = lambda q: np.c_[-q[:, 2], -q[:, 0], q[:, 1]]; V, N = g(V), g(N); T = T.astype(int)      # its nose lies to -x, up is +y
    v, t = skin_down(V, T, .3); i = cKDTree(V).query(v, k=3)[1]; n = N[i].mean(1); n /= np.linalg.norm(n, axis=1, keepdims=True); f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); t = t if (f * n[t].mean(1)).sum() > 0 else t[:, ::-1]
    C = np.c_[(lambda c: (c * .45 + c.mean(1, keepdims=True) * .55) * [.66, .62, .62])(K[i].mean(1)), np.full(len(v), .6)]      # a grey tan: its own brown glowed orange in the sunbeam
    raw(os.path.join(RAW, "nurse_shark.raw"), v, n, C, t); print("shark", v.min(0).round(2), v.max(0).round(2), len(t), "triangles")

def hollow(P, low=-19.74, whole=1.9, edge=2.2):      # the sharks lie at -19.66 in a bed they have worn into the sand: it stood 11 cm over their bellies and swallowed the front one's jaw (24 Dec)
    g = P["ground"]; f = os.path.join(HERE, "sandboxes", "canyons", "ground.b64"); G = np.frombuffer(base64.b64decode(open(f).read()), "<i2").reshape(g["ny"], g["nx"]) / 100.0; y, x = np.mgrid[0:g["ny"], 0:g["nx"]]
    d = np.min([np.hypot(x * g["cell"] + g["x0"] - bx - t * m * np.cos(np.radians(a)), y * g["cell"] + g["y0"] - by - t * m * np.sin(np.radians(a))) for bx, by, a, m in BEDS for t in (-.4, 0, .4)], axis=0); k = np.clip((whole + edge - d) / edge, 0, 1); k = k * k * (3 - 2 * k)
    G = np.minimum(G, G + (low - G) * k); open(f, "w").write(base64.b64encode(np.round(G * 100).astype("<i2").tobytes()).decode()); print("bed in the sand:", int((k > 0).sum()), "cells")

def main():
    RAW = sys.argv[1]; shark(RAW, sys.argv[2]); F = os.path.join(HERE, "sandboxes", "canyons", "profile.json"); P = json.load(open(F)); keep = os.path.join(RAW, "uncut"); os.makedirs(keep, exist_ok=True); parts = [q for q in P["ledges"]["parts"] if q != "cavelight"]; edge = []; paint = []
    for n in parts:
        for k in ("", "_col", "_shade"):
            f = os.path.join(RAW, n + k + ".raw"); o = os.path.join(keep, n + k + ".raw")
            if not os.path.exists(f): continue
            v, N, K, t = read(o if os.path.exists(o) else f); v, N, K, t = fine(v, N, K, t) if k else (v, N, K, t); a, r, h = flat(v); near = (v[:, 2] > LOW) & (v[:, 2] < HIGH) & (r < 3.2)
            if not near.any():
                if os.path.exists(o): shutil.copy(o, f)
                continue
            if k == "": edge.append(v[near]); paint.append(K[near])
            w, s, moved = cut(v, t)
            if len(s) == len(t) and not moved:
                if os.path.exists(o): shutil.copy(o, f)      # an older hole went through it, this one does not
                continue
            if not os.path.exists(o): shutil.copy(f, o)
            raw(f, w, N, K, s)
            if k == "": print(n, len(t) - len(s), "faces out,", moved, "corners to the rim")
    # ---- its walls: from the roof's underside to the reef's top, found all round
    B = np.concatenate(edge); K = np.concatenate(paint); a, r, h = flat(B); nA, nH = 72, 40; A = np.arange(nA) / nA * 2 * np.pi; lo, hi = np.empty(nA), np.empty(nA)
    for i, x in enumerate(A):
        m = (np.abs((a - x + np.pi) % (2 * np.pi) - np.pi) < .22) & (r > WIDE * .85) & (r < WIDE * 1.5); lo[i], hi[i] = np.percentile(h[m], 1), np.percentile(h[m], 99)
    soft = lambda q: sum(np.roll(q, j) for j in (-2, -1, 0, 1, 2)) / 5; lo, hi = soft(lo) - .05, soft(hi) + .02; print("roof from", (FOOT[2] + lo * SUN[2]).round(1).min(), "to", (FOOT[2] + hi * SUN[2]).round(1).max())
    u = np.linspace(0, 1, nH)[:, None]; H = lo + (hi - lo) * u; AA = np.broadcast_to(A, H.shape); R = rim(AA.ravel(), H.ravel()).reshape(H.shape) + .03; g = lambda q: q.reshape(-1, 1)
    v = FOOT + SUN * g(H) + (E1 * g(np.cos(AA)) + E2 * g(np.sin(AA))) * g(R); i, j = np.meshgrid(np.arange(nH - 1), np.arange(nA), indexing="ij"); p = (i * nA + j).ravel(); q = (i * nA + (j + 1) % nA).ravel(); t = np.r_[np.c_[p, p + nA, q], np.c_[q, p + nA, q + nA]]
    f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); c = v[t].mean(1); inward = -(c - FOOT - SUN * ((c - FOOT) @ SUN)[:, None])
    if (f * inward).sum() < 0: t = t[:, ::-1]; f = -f
    n = np.zeros_like(v); [np.add.at(n, t[:, k], f) for k in range(3)]; n /= np.linalg.norm(n, axis=1, keepdims=True); near = cKDTree(B).query(v, k=6)[1]; C = K[near].mean(1); C[:, 3] = np.clip(.35 + .6 * g(np.broadcast_to(u, H.shape))[:, 0], 0, 1)
    raw(os.path.join(RAW, "cavelight.raw"), v, n, C, t); z = np.zeros_like(v); raw(os.path.join(RAW, "cavelight_col.raw"), v, z, z, t); raw(os.path.join(RAW, "cavelight_shade.raw"), v - n * .12, n, z, t)
    life = P["forest"]["life"]; at = np.array([q[1] for q in life]); a, r, h = flat(at); out = (at[:, 2] > LOW) & (r < rim(a, h) + .25); P["forest"]["life"] = [q for q, o in zip(life, out) if not o]; P["ledges"]["parts"] = parts + ["cavelight"]; print(out.sum(), "corals over the hole out")
    P["less"] = {"colonies": ["nurse_shark"]}; P["more"] = {"colonies": [{"kind": "rest", "species": "nurse_shark", "label": "Tawny nurse sharks", "doing": "asleep in a heap", "second": "one yawns and settles again", "size": 2.8, "flow_deg": 90, "seed": 5,
        "body": "res://assets/world/canyons/nurse_shark.res", "at": [[x, y, -19.66] for x, y, _, _ in BEDS], "beds": [[a, m] for _, _, a, m in BEDS], "away": [11.5, -3.5, 3], "params": {"fid_m": 3.2, "still_k": .35, "hide_hl": 1.4, "rise_hl": 2.6, "wait_lo": 9, "wait_hi": 14, "notice_m": 12, "trust_s": 20}}]}
    P["ledges"]["chimney"] = {"foot": FOOT.tolist(), "up": SUN.round(4).tolist()}      # (tests/test_chimney.gd)
    P["ledges"]["hue"] = .8; P["ledges"]["other"] = [{"begins": b, "stone": k, "tile": 3.0, "hue": h, "tone": t} for b, k, h, t in (("cave", "fine", .9, .8), ("caver", "fine", .5, 1.15), ("wall", "pores", .8, .62), ("room", "pores", .8, .62), ("pic", "pores", .8, .62))]      # (tools/blockout/ledge_pores.py)
    hollow(P)
    json.dump(P, open(F, "w"), separators=(",", ":"))

if __name__ == "__main__": main()
