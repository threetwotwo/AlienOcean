"""The terrain kit: a place is a short list of pieces (tower, bridge, pool, wall, hall, tunnel, ledges, lone, dune), and one command builds it, looks at it and measures it.
Gary 29 Dec 2026: "Terrain: can we have a modular system for fast and coherent iterations."      (thread "Rethink how she explores the world")
  python3 tools/blockout/terrain_kit.py PLACE [--look] [--level]     PLACE = sandboxes/grey_kit/places/PLACE.json;  --look = clay pictures from her height, some seconds;  --level = also write the
  level she can swim (sandboxes/grey_kit/PLACE).      Without either: build and measure only.
WHY THE PIECES FIT:  1. Every piece speaks the same three layers (LAYERS): a way out at "deep", "sand" or "high" on one piece meets the same layer on the next.  2. Every opening has room for her (DOOR), and the
kit measures each way for it.  3. No piece has a skin of its own: the beds of the rock run through ALL pieces of a place in one go (law()), as if one reef had been cut up, so what is moved still belongs.
Where: t = metres along the place's own line (from -> to on the world map), n = metres to her right, z = metres under the sea (minus). Ground outside the place = the world map's."""
import json, os, sys, time
import numpy as np
from scipy.ndimage import gaussian_filter as gf, map_coordinates as mc, distance_transform_edt as edt
from skimage.measure import marching_cubes
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import garden_rooms_level as L
from grey_rock import noise
C = .5; WORLD = "/mnt/project-files/plans/open_world_map/src/world_v313.npz"; KIT = os.path.join(L.G, "sandboxes", "grey_kit"); PLACES = os.path.join(KIT, "places")
LAYERS = dict(deep=-17.0, sand=-12.0, high=-4.5)  # m: where she swims on each floor of the park
DOOR = 2.6                                        # m: least width of clear water anywhere on a way (she is 1.6 m long, .5 m wide; the camera needs the rest)
Z_ = lambda z: LAYERS[z] if isinstance(z, str) else float(z)

class Place:
    def __init__(s, name):
        s.name = name; s.q = q = json.load(open(os.path.join(PLACES, name + ".json"))); s.mid = np.array(q["map_middle"], float); a, b = (np.array(q[k], float) - s.mid for k in ("from", "to")); s.a = a; s.len = float(np.hypot(*(b - a))); s.u = (b - a) / s.len; s.r = np.array([s.u[1], -s.u[0]]); s.own = (s.a, s.u, s.r)
        s.parts = [(s.own, s.len, q)] if q.get("pieces") else []; s.took = {}      # "join": other places built in here as they are, each along its own line
        for k in q.get("join", []):
            j = k if isinstance(k, dict) else {"place": k}; k = j["place"]      # {"place": k, "along": [t, n], "rivers": {id: {key: value}}}: the same place, but set on this place's own line, some of its waters changed
            o = json.load(open(os.path.join(PLACES, k + ".json"))); oa, ob = (np.array(o[e], float) - s.mid for e in ("from", "to"))
            if "along" in j: t0, n0 = j["along"]; oa, ob = (s.a + s.u * (t0 + x) + s.r * n0 for x in (0, float(np.hypot(*(ob - oa)))))
            for r in o.get("puzzle", {}).get("rivers", []): r.update(j.get("rivers", {}).get(r["id"], {}))
            ol = float(np.hypot(*(ob - oa))); ou = (ob - oa) / ol; s.took[k] = o; s.parts.append(((oa, ou, np.array([ou[1], -ou[0]])), ol, o)); q["free"] = q.get("free", []) + o.get("free", [])
            for e in ("streams", "dark"): q[e] = q.get(e, []) + [dict(w, at=[s.mine(k, x) for x in w["at"]] if isinstance(w["at"][0], list) else s.mine(k, w["at"])) for w in o.get(e, []) if w.get("name") not in q.get("without", {}).get(k, [])]
        side = q.get("side", 30); c = np.array([a + s.u * t + s.r * n for t in (-30, s.len + 22) for n in (-side, side)]); lo, hi = np.floor(c.min(0)), np.ceil(c.max(0)); s.x, s.y, s.z = np.arange(lo[0], hi[0], C), np.arange(lo[1], hi[1], C), np.arange(-26, max([q.get("air", 0)] + [o.get("air", 0) for o in s.took.values()]) + .51, C)      # "air": m of rock over the water (a rim she leaps)
        X, Y = np.meshgrid(s.x, s.y, indexing="ij"); s.P, s.N = s.tn(X, Y); s.gx, s.gy = np.arange(lo[0] - 24, hi[0] + 25), np.arange(lo[1] - 24, hi[1] + 25)
        s.n1, s.n2 = noise(X.shape + (len(s.z),), 11, 3).astype("f4"), noise(X.shape + (len(s.z),), 4.6, 4).astype("f4"); s.PN = {id(f): s.tn(X, Y, f) for f, _, _ in s.parts}; s.ways = {k: [[t, n, Z_(z)] for e in w for t, n, z in (s.borrow(e) if isinstance(e, str) else [e])] for k, w in q["ways"].items()}
    def mine(s, k, x):                            # a point of the joined place k, in this place's own t and n
        (a, u, r), _, _ = next(p for p in s.parts if p[2] is s.took[k]); p = a + u * x[0] + r * x[1] - s.own[0]; return [float(p @ s.own[1]), float(p @ s.own[2]), *[Z_(z) for z in x[2:]]]
    def borrow(s, e): k, w, *c = e.split(":"); W = s.took[k]["ways"][w]; return [s.mine(k, x) for x in (W[int(c[0]):] if c else W)]      # "PLACE:WAY[:first point]" in a way
    def tn(s, X, Y, f=None): a, u, r = f or s.own; return (X - a[0]) * u[0] + (Y - a[1]) * u[1], (X - a[0]) * r[0] + (Y - a[1]) * r[1]
    def at(s, t, n, z=None): p = s.a + s.u * t + s.r * n; return p if z is None else np.array([*p, z])
    def ground(s, q=None):
        G = np.load(WORLD)["Z"].astype(float); GX, GY = np.meshgrid(s.gx, s.gy, indexing="ij"); H = mc(gf(G, 2.0), [GY + s.mid[1] + 460, GX + s.mid[0] + 640], order=1, mode="nearest"); n = noise(H.shape, 13, 9)
        for f, ln, q0 in s.parts: P, N = s.tn(GX, GY, f); H = s.bed(H, P, N, n, ln, q0)
        for f, ln, q0 in s.parts: P, N = s.tn(GX, GY, f); H = s.dig(H, P, N, n, q0)
        s.H = H; s.hs = lambda x, y: mc(H, [np.asarray(x) - s.gx[0], np.asarray(y) - s.gy[0]], order=1, mode="nearest"); return H
    def bed(s, H, P, N, n, ln, q0):
        side = q0.get("side", 30)
        near = np.clip(1.6 - np.hypot(np.maximum(np.abs(P - ln / 2 + 2) - ln / 2 - 16, 0) / 14, np.maximum(np.abs(N) - side * .55, 0) / 12), 0, 1); near = near * near * (3 - 2 * near); sand = q0.get("sand", -12.8); H = H * (1 - near) + (sand + (q0.get("sand_end", sand) - sand) * np.clip(P / ln, 0, 1.15) + .4 * n) * near      # "sand_end": the bed falls evenly to that depth
        for p in q0["pieces"]:
            t, m = p.get("at", (0, 0))[:2]
            if p["is"] == "dune": k = np.radians(p.get("turn", 0)); a, b = (P - t) * np.cos(k) + (N - m) * np.sin(k), -(P - t) * np.sin(k) + (N - m) * np.cos(k); H += p["high"] * np.exp(-np.abs(a / p["size"][0]) ** 2.4) * np.exp(-np.abs(b / p["size"][1]) ** 2.4)
            if p["is"] == "pool": e = np.hypot((P - t) / p["size"][0], (N - m) / p["size"][1]) + .10 * n; q = np.clip((1.3 - e) / .75, 0, 1); q = q * q * (3 - 2 * q) * .5 + q * .5; H = np.minimum(H, H * (1 - q) + (Z_(p["floor"]) + .25 * n) * q)
        return H
    def dig(s, H, P, N, n, q0):
        for p in q0["pieces"]:                    # a room and a door dig their own sand: it lies on their floor, and slopes in from outside
            if p["is"] == "hall": e = np.hypot((P - p["at"][0]) / p["room"][0], (N - p["at"][1]) / p["room"][1]); k = np.clip((1.35 - e) / .4, 0, 1); H = H + (np.minimum(H, Z_(p["floor"]) + .15 * n) - H) * k
            if p["is"] == "tunnel" and "flat" in p:
                A = np.array([[a, b, Z_(z), w] for a, b, z, w in p["through"]])
                for a, b in zip(A, A[1:]): v = b[:2] - a[:2]; f = np.clip(((P - a[0]) * v[0] + (N - a[1]) * v[1]) / (v @ v), 0, 1); d = np.hypot(P - a[0] - f * v[0], N - a[1] - f * v[1]); to = a[2] + (b[2] - a[2]) * f - p["flat"]; H = np.minimum(H, to + np.maximum(d - (a[3] + (b[3] - a[3]) * f) - .6, 0) * .75)
        return H
    def box(s, t, n, R): c = s.at(t, n); return tuple(slice(max(int((c[k] - R - g[0]) / C), 0), max(int((c[k] + R - g[0]) / C) + 1, 0)) for k, g in ((0, s.x), (1, s.y)))
    # ---- the pieces: rock (rock > 0) and water cut out of it (cut > 0)
    def tower(s, p, i):                           # at, r (crown), top; lean [t, n] m over its height; waist 0..; foot m; flat 0..1 = how level its crown is
        t, n = p["at"]; r = p["r"]; l = p.get("lean", (0, 0)); I = s.box(t, n, r * 1.6 + 5); Z = s.z[None, None]; top = Z_(p["top"]); h = np.clip(top - Z, -2, 20); a, b = s.P[I][..., None] - t - l[0] * (h / 6 - .5), s.N[I][..., None] - n - l[1] * (h / 6 - .5); th, d = np.arctan2(b, a), np.hypot(a, b)
        fl = s.hs(*s.xy(I)); foot = np.clip(1 - (Z - fl[..., None]) / 4.5, 0, 1); w = r * (1 - p.get("waist", .24) * np.clip((h - 1.2) / 4.5, 0, 1) ** .8) + p.get("foot", 1.7) * foot ** 2
        return I, np.minimum(w * (1 + .13 * np.sin(2 * th + i * 1.7) + .07 * np.sin(3 * th + i)) - d, (top - Z + .5 * np.sin(a * .5 + i) + p.get("tilt", .10) * a - .035 * np.minimum(d, 9) ** 2) * .9), None
    def lone(s, p, i): return s.tower(dict(dict(waist=-.3, foot=.6, tilt=.5), **p), i)      # one stone on bare sand: widest at its foot, a slanted head
    def ledges(s, p, i):                          # steps that climb round a tower: on, from, to (z), turn (degrees where they begin), sweep, n
        T = s.named(p["on"]); t, n = T["at"]; R = T["r"]; I = s.box(t, n, R * 1.6 + 6); o = np.full(s.P[I].shape + (len(s.z),), -9.0); Z = s.z[None, None]
        for k in range(p["n"]):
            f = k / max(p["n"] - 1, 1); g = np.radians(p.get("turn", 0) + p.get("sweep", 200) * f); z = Z_(p["from"]) + (Z_(p["to"]) - Z_(p["from"])) * f; w = 3.4 + .6 * np.sin(k * 2.4 + i); a, b = s.P[I][..., None] - t - R * .72 * np.cos(g), s.N[I][..., None] - n - R * .72 * np.sin(g)
            o = np.maximum(o, 1.6 * (1 - ((np.hypot(a, b) / w) ** 3 + (np.abs(Z - z + .10 * a) / np.where(Z > z, 1.1, 3.2)) ** 2) ** .5))      # flat above, bellied below, as a coral shelf is
        return I, o, None
    def bridge(s, p, i):                          # a, b = names of towers or [t, n]; z, thick, wide, rise, bow
        A, B = (np.array(s.named(k)["at"] if isinstance(k, str) else k, float) for k in (p["a"], p["b"])); v = B - A; l = np.hypot(*v); v /= l; I = s.box(*(A + B) / 2, l / 2 + 7); a, b = s.P[I] - A[0], s.N[I] - A[1]; k = a * v[0] + b * v[1]; o = -a * v[1] + b * v[0]; m = np.clip(k / l, 0, 1); Z = s.z[None, None]
        zc = Z_(p["z"]) + p.get("rise", 1.5) * np.sin(np.pi * m ** .8) - .6 * m; e = (2 * m - 1) ** 2; T, W = p.get("thick", 1.7) + .9 * e, p.get("wide", 2.2) + 1.6 * e
        return I, np.minimum(1.2 * T[..., None] * (1 - np.sqrt(((Z - zc[..., None]) / T[..., None]) ** 2 + ((o - p.get("bow", 1.3) * np.sin(np.pi * m)) / W)[..., None] ** 2)), np.minimum(k, l - k)[..., None] + 1.5), None
    def wall(s, p, i):                            # along = [[t, n], ...]; top, thick; lean over her side (m); gaps [[metres along, width], ...]
        A = np.array(p["along"], float); c = A.mean(0); I = s.box(*c, np.hypot(*(A - c).T).max() + p["thick"] + 6); P, N = s.P[I], s.N[I]; D = np.full(P.shape, 99.0); S = np.zeros(P.shape); off = np.zeros(P.shape); s0 = 0; Z = s.z[None, None]; top = Z_(p["top"])
        for a, b in zip(A, A[1:]):
            v = b - a; l = np.hypot(*v); v /= l; k = np.clip((P - a[0]) * v[0] + (N - a[1]) * v[1], 0, l); d = np.hypot(P - a[0] - k * v[0], N - a[1] - k * v[1]); o = -(P - a[0]) * v[1] + (N - a[1]) * v[0]; m = d < D; D[m] = d[m]; S[m] = (s0 + k)[m]; off[m] = o[m]; s0 += l
        h = np.clip((top - Z) / 10, 0, 1.4); sd = p["thick"] * (1 + .22 * np.sin(S / 5.1 + i) + .12 * np.sin(S / 2.3))[..., None] * (.75 + .45 * h) - np.abs(np.where(D < p["thick"] * 2.5, off, D)[..., None] + p.get("lean", 0) * (1 - h)); sd = np.minimum(sd, (p["thick"] * 1.6 - D)[..., None] + 1)
        for g, w in p.get("gaps", []): sd = np.minimum(sd, np.abs(S - g)[..., None] - w / 2 * (1 + .25 * np.sin(Z * .7 + g)) - .12 * (Z - top))
        return I, np.minimum(sd, top + 1.3 * np.sin(S / 6.3 + i)[..., None] - Z), None
    def hall(s, p, i):                            # a hill with a room in it: at, size [t, n] and top of the hill; room [t, n, high], floor. Doors and roof holes are tunnels
        t, n = p["at"]; a0, b0 = p["size"]; I = s.box(t, n, max(a0, b0) * 1.25 + 4); a, b = s.P[I][..., None] - t, s.N[I][..., None] - n; Z = s.z[None, None]; th = np.arctan2(b / b0, a / a0); top = Z_(p["top"]); f = Z_(p["floor"]); q = np.hypot(a / a0, b / b0) / (1 + .10 * np.sin(2 * th + i) + .06 * np.sin(3 * th + 2 * i)); h = np.clip((Z - f) / (top - f), 0, 1.3)
        rock = np.minimum((1 - q) * min(a0, b0) - 2.2 * h ** 2, top + .8 * np.sin(a * .35 + i) - .09 * np.minimum(np.hypot(a, b), 12) ** 1.4 - Z); A, B, H = p["room"]; e = np.sqrt((a / A) ** 2 + (b / B) ** 2 + (np.maximum(Z - f - .5, 0) / H) ** 2) / (1 + .08 * np.sin(3 * th + i)); return I, rock, np.minimum((1 - e) * min(A, B, H), Z - f)
    def tunnel(s, p, i):                          # water cut through whatever stands there: through = [[t, n, z, radius], ...]; flat = level floor below its middle
        A = np.array([[a, b, Z_(z), r] for a, b, z, r in p["through"]]); c = A[:, :2].mean(0); I = s.box(*c, np.hypot(*(A[:, :2] - c).T).max() + A[:, 3].max() + 3); P, N, Z = s.P[I][..., None], s.N[I][..., None], s.z[None, None]; o = np.full(np.broadcast_shapes(P.shape, Z.shape), -9.0)
        for a, b in zip(A, A[1:]):
            v = b[:3] - a[:3]; l2 = v @ v; k = np.clip(((P - a[0]) * v[0] + (N - a[1]) * v[1] + (Z - a[2]) * v[2]) / l2, 0, 1); d = np.sqrt((P - a[0] - k * v[0]) ** 2 + (N - a[1] - k * v[1]) ** 2 + (Z - a[2] - k * v[2]) ** 2); q = a[3] + (b[3] - a[3]) * k - d
            if "flat" in p: q = np.minimum(q, Z - (a[2] + k * v[2]) + p["flat"])
            o = np.maximum(o, q)
        return I, None, o + .5 * s.n1[I] * p.get("rough", 1)      # its rim is never round: the same worn noise as the rock, coarse
    # ----
    def xy(s, I): return np.meshgrid(s.x[I[0]], s.y[I[1]], indexing="ij")
    def named(s, k): return next(p for p in s.now["pieces"] if p.get("name") == k)
    def turn(s, f, q0): s.a, s.u, s.r = f; s.P, s.N = s.PN[id(f)]; s.now = q0; return True      # build along this part's own line
    def law(s, S, Z):                             # one reef: beds 2.6 m thick on the whole, tilted the same way everywhere, bent by the same noise; hard beds stand out, soft ones are eaten back
        g = Z + .09 * s.P[..., None] + .05 * s.N[..., None] + .5 * s.n1; bed = np.sin(2 * np.pi * (g / 2.6 + .22 * np.sin(g * .9))); return S + (.30 + .12 * s.n2.clip(-1, 1)) * np.sign(bed) * np.abs(bed) ** .55 + .38 * s.n1 + .15 * s.n2
    def build(s):
        s.ground(); rock = np.full(s.P.shape + (len(s.z),), -9.0, "f4"); cut = rock.copy(); late = None
        for i, p in ((i, p) for f, _, q0 in s.parts for i, p in enumerate(q0["pieces"]) if s.turn(f, q0)):
            if p["is"] in ("pool", "dune"): continue
            I, r, c = getattr(s, p["is"])(p, p.get("seed", i))      # "seed" = its outline; without one, its number in the list
            if r is not None and p.get("late"):      # "late": stands in what the tunnels have cut (a stone inside a pool)
                late = np.full(rock.shape, -9.0, "f4") if late is None else late; late[I] = np.maximum(late[I], r)
            elif r is not None: rock[I] = np.maximum(rock[I], r)
            if c is not None: cut[I] = np.maximum(cut[I], c)
        s.a, s.u, s.r = s.own; X, Y = np.meshgrid(s.x, s.y, indexing="ij"); s.P, s.N = s.tn(X, Y); s.fl = s.hs(X, Y); S = s.law(rock, s.z[None, None]); S = np.minimum(S, -cut + .12 * s.n2); S = S if late is None else np.maximum(S, s.law(late, s.z[None, None])); s.s = gf(S, .55).astype("f4"); s.cut = cut; s.solid = np.maximum(s.s, s.fl[..., None] - s.z[None, None]); return s
    # ---- measuring
    def path(s, way, step=.5): A = np.array(s.ways[way], float); d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(A, axis=0), axis=1))]; k = np.arange(0, d[-1], step); return np.c_[[np.interp(k, d, A[:, j]) for j in range(3)]].T
    def ijk(s, W): return [(W[..., 0] - s.x[0]) / C, (W[..., 1] - s.y[0]) / C, (W[..., 2] - s.z[0]) / C]
    def world(s, T): return np.c_[s.a + np.outer(T[:, 0], s.u) + np.outer(T[:, 1], s.r), T[:, 2]]
    def seen(s, E, G, far=45):                    # E eyes, G points: is each in open sight?
        k = np.linspace(.02, .93, 90)[:, None]; return np.array([[np.linalg.norm(g - e) < far and (mc(s.solid, s.ijk(e + (g - e) * k), order=1, mode="nearest") < 0).all() for g in G] for e in E])
    def measure(s):
        wide = edt(s.solid < 0) * C * 2; ok = True; out = {}
        for w in s.ways:
            T = s.path(w); W = s.world(T); d = mc(wide, s.ijk(W), order=1, mode="nearest"); roof = np.array([(mc(s.solid, s.ijk(np.c_[np.full(20, p[0]), np.full(20, p[1]), np.linspace(p[2] + 1, -.6, 20)]), order=1, mode="nearest") > 0).any() for p in W[::2]]); i = int(d.argmin()); good = d[i] >= DOOR; ok &= good
            out[w] = dict(m=round(len(T) * .5), s=round(len(T) * .5 / 2.6), narrow=round(float(d[i]), 1), where=T[i].round(1).tolist(), rise=round(float(np.ptp(T[:, 2])), 1), roofed=round(float(roof.mean()), 2)); g = [q for q in s.q.get("goal", []) if mc(s.solid, s.ijk(s.world(np.array([[*q[:2], Z_(q[2])]], float))), order=1, mode="nearest")[0] < 0]; ok &= len(g) == len(s.q.get("goal", []))      # a goal inside the rock can never be seen
            if g: v = s.seen(W[::6], s.world(np.array([[*q[:2], Z_(q[2])] for q in g]))).any(1); out[w]["goal_seen"] = round(float(v.mean()), 2); out[w]["goal_lost_and_found"] = int((np.diff(v.astype(int)) == 1).sum())
            print("%s %-6s %3d m, about %2d s; heights %.1f m; under a roof %2.0f %%; narrowest %.1f m%s%s" % ("ok  " if good else "TIGHT", w, out[w]["m"], out[w]["s"], out[w]["rise"], 100 * out[w]["roofed"], d[i], "" if good else " at t %.0f n %.0f z %.0f" % tuple(T[i]), "; the goal in sight %.0f %% of the way, found again %d times" % (100 * out[w]["goal_seen"], out[w]["goal_lost_and_found"]) if g else ""))
        X, Y = np.meshgrid(s.x, s.y, indexing="ij"); top = np.where((s.s > 0).any(2), s.z[s.s.shape[2] - 1 - (s.s > 0)[:, :, ::-1].argmax(2)], -99.0)
        for nm, mx, my, r, high in s.q.get("free", []):      # spots other places need: [name, map x, map y, radius, how high above the sand rock may stand there]
            near = np.hypot(X - (mx - s.mid[0]), Y - (my - s.mid[1])) < r; bad = near & (top > s.fl + high); good = not bad.any(); ok &= good; out.setdefault("free", {})[nm] = bool(good); print("%s free: %s%s" % ("ok  " if good else "TAKEN", nm, "" if good else ", rock stands on %.0f m2 of it, up to %.1f m high" % (bad.sum() * C * C, (top - s.fl)[bad].max())))
        if len(g) < len(s.q.get("goal", [])): print("WRONG goal: %d of its points lie inside the rock" % (len(s.q["goal"]) - len(g)))
        A = [s.path(w) for w in s.ways]
        if len(A) > 1: print("     the ways part by up to %.0f m, in height by up to %.0f m, and end %.1f m from each other" % (max(np.linalg.norm(A[1][:, None, :2] - A[0][None, :, :2], axis=2).min(1)), max(p[2] - A[0][np.abs(A[0][:, 0] - p[0]).argmin(), 2] for p in A[1]), np.linalg.norm(A[0][-1] - A[1][-1])))
        return out, ok
    # ---- a quick look, in clay and water
    def look(s, eye, to, size=(640, 360), fov=78):
        e, g = s.world(np.array([[*eye[:2], Z_(eye[2])], [*to[:2], Z_(to[2])]], float)); f = (g - e) / np.linalg.norm(g - e); r = np.cross(f, [0, 0, 1]); r /= np.linalg.norm(r); up = np.cross(r, f); k = np.tan(np.radians(fov / 2)); u, v = np.meshgrid(np.linspace(-k, k, size[0]), np.linspace(k, -k, size[1]) * size[1] / size[0]); D = f + u[..., None] * r + v[..., None] * up; D = (D / np.linalg.norm(D, axis=2, keepdims=True)).reshape(-1, 3)
        sol = lambda W: np.maximum(mc(s.s, np.array(s.ijk(W)), order=1, mode="constant", cval=-9), s.hs(W[:, 0], W[:, 1]) - W[:, 2])
        t = np.full(len(D), .4); live = np.arange(len(D)); hit = np.zeros(len(D), bool); last = np.full(len(D), .4)
        for _ in range(230):
            W = e + D[live] * t[live, None]; q = sol(W); h = q > 0; hit[live[h]] = True; go = ~h & (t[live] < 75) & (W[:, 2] < 0); live = live[go]; last[live] = t[live]; t[live] += np.clip(-q[go] * .6, .16, 1.2)
            if not len(live): break
        a, b = last.copy(), t.copy()
        for _ in range(5): m = (a + b) / 2; q = sol(e + D * m[:, None]) > 0; b = np.where(q, m, b); a = np.where(q, a, m)
        t = np.where(hit, b, t); W = e + D * t[:, None]; o = .3; N = -np.c_[[sol(W + o * np.eye(3)[j]) - sol(W - o * np.eye(3)[j]) for j in range(3)]].T; N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
        sun = np.array(s.q.get("sun", [.42, .40, .82])); sun = sun / np.linalg.norm(sun); lit = np.ones(len(D)); S0 = W + N * .5
        for d in np.arange(.5, 22, .7): lit = np.minimum(lit, np.clip(.5 - sol(S0 + sun * d) * 1.2 * 1, 0, 1) if d > 1 else 1)
        ao = np.clip(-sol(W + N * 1.6) / 1.6, .25, 1); sand = (s.hs(W[:, 0], W[:, 1]) > W[:, 2] - .12) & hit; col = np.where(sand[:, None], [.93, .87, .78], [.60, .54, .52]); sh = (np.clip(N @ sun, 0, 1) * lit)[:, None] * [1.0, .97, .88] * .95 + (ao * (.55 + .45 * N[:, 2]))[:, None] * [.22, .36, .45]; col = col * sh
        blue = np.array([.05, .38, .58]) * (.75 + .55 * np.clip(D[:, 2:] + .25, 0, 1)); fog = 1 - np.exp(-np.maximum(t - 2, 0) / 26)[:, None]; top = ~hit & (W[:, 2] >= -.01) & (D[:, 2] > 0); col = np.where(hit[:, None], col * (1 - fog) + blue * fog, blue); w = np.sin(W[:, 0] * 1.3 + 2 * np.sin(W[:, 1] * .7)) * np.sin(W[:, 1] * 1.7 + np.sin(W[:, 0])); col = np.where(top[:, None], blue + (np.array([.25, .30, .28]) * (.6 + .4 * w[:, None])) * np.exp(-t / 22)[:, None], col)
        return (np.clip(col, 0, 1) ** (1 / 1.35) * 255).astype("u1").reshape(size[1], size[0], 3)
    def puzzle(s, pt):                            # what moves in this place (blockout/blockout_puzzle.gd): every point goes from the place's own line to the world, directions too; a tower with "lee": m keeps that much calm water behind it
        z = {}      # joined places bring theirs along; the place's own goal wins
        for f, _, q0 in sorted(s.parts, key=lambda p: p[0] is not s.own) + ([] if any(f is s.own for f, _, _ in s.parts) else [(s.own, 0, s.q)]):
            (a, u, r), own = f, f is s.own; at = lambda x: pt([*[float((a + u * x[0] + r * x[1] - s.own[0]) @ e) for e in s.own[1:]], x[2]])
            turn = lambda q: {k: ([at(e) for e in v] if k in ("at", "way", "spots") and isinstance(v[0], list) else at(v) if k in ("at", "hinge", "from") else (u * v[0] + r * v[1]).round(4).tolist() if k in ("closed", "open") else v) for k, v in q.items()}
            for k, v in q0.get("puzzle", {}).items():
                if isinstance(v, list): z[k] = z.get(k, []) + [turn(q) for q in v]
                elif own or k not in z: z[k] = turn(v) if isinstance(v, dict) else v
            z["lees"] = z.get("lees", []) + [dict(at=at([*p["at"][:2], 0]), r=p["r"], long=p["lee"], top=Z_(p["top"])) for p in q0.get("pieces", []) if "lee" in p]
        return z
    def life(s, pt, out):                         # animals and things to take, as the level knows them, but with their places on this place's own line. "face" of a dwell: the rock face it lives on (tools/blockout/couple_place.gd finds its cracks afterwards)
        o = {k: s.q[k] for k in ("companion",) if k in s.q}
        if "items" in s.q: o["items"] = [dict(q, at=pt(q["at"])) for q in s.q["items"]]
        if "schools" in s.q: o["schools"] = [dict(q, at=pt(q["at"]), **({"way": [pt(e) for e in q["way"]]} if "way" in q else {})) for q in s.q["schools"]]      # fish that pass: "way" = the round they swim, a closed line
        if "dwell" in s.q:
            o["dwell"] = []
            for i, q in enumerate(s.q["dwell"]):
                n = "dwell_%d.json" % i; f = q["face"]; json.dump({k: [pt(e) for e in v] if k == "eyes" else pt(v) if k in ("from", "to") else v for k, v in f.items()}, open(os.path.join(out, n), "w")); o["dwell"].append(dict({k: v for k, v in q.items() if k != "face"}, file="res://sandboxes/grey_kit/%s/%s" % (s.name, n)))
        return o
    # ---- the level she can swim
    def level(s):
        out = os.path.join(KIT, s.name); os.makedirs(out, exist_ok=True); [os.remove(os.path.join(out, f)) for f in os.listdir(out) if f.endswith(".b64")]; V, T, _, _ = marching_cubes(s.s, 0.0, spacing=(C,) * 3); V = V + [s.x[0], s.y[0], s.z[0]]; c = V[T].mean(1); T = T[c[:, 2] > s.hs(c[:, 0], c[:, 1]) - 1.2]; k = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); c = V[T].mean(1); g = lambda q: mc(s.s, np.array(s.ijk(q)), order=1, mode="nearest")
        if g(c + .3 * k).mean() > g(c - .3 * k).mean(): T = T[:, ::-1]
        L.OUT = out; shapes = []; cell = np.floor(V[T].mean(1)[:, :2] / 24).astype(int); ids = np.unique(cell, axis=0); L.files([L.pick(V, T, (cell == i).all(1)) for i in ids], "rock", L.ROCK, shapes, sandy=True); open(os.path.join(out, "ground.b64"), "w").write(L.base64.b64encode(np.round(s.H.T * 100).astype("<i2").tobytes()).decode()); pt = lambda q: [*s.at(q[0], q[1]).round(2).tolist(), round(Z_(q[2]), 2)]
        st = [dict({k: v for k, v in w.items() if k != "at"}, at=[pt(q) for q in w["at"]]) for w in s.q.get("streams", [])]; pools = [dict({k: v for k, v in w.items()}, at=pt(w["at"])) for w in s.q.get("dark", [])]; sp = s.q.get("spawn", [-16, 0, -9.6])
        json.dump({"schema": "sandbox-profile/1", "level": "kit-level/1", "id": "grey_kit_" + s.name, "note": "Built by tools/blockout/terrain_kit.py from sandboxes/grey_kit/places/%s.json; edit that, not this." % s.name, "map_middle": s.mid.tolist(), "hour": s.q.get("hour", 15.1), "light": "calm_garden", "water": {"depth": 9.0, "lee": .35, "streams": st}, "sun": {"turn": s.q.get("turn", 305)}, "swimmer": "girl",
                   "spawn": {"at": pt(sp), "yaw": round(float(np.degrees(np.arctan2(s.u[0], s.u[1])) % 360))}, "roofed": True, "cave": {**{"dark": .30, "clear": .5}, **s.q.get("cave", {}), "pools": pools}, "ground": {"file": "ground.b64", "nx": len(s.gx), "ny": len(s.gy), "x0": int(s.gx[0]), "y0": int(s.gy[0]), "cell": 1.0, "tone": L.SAND}, "shapes": shapes, "ways": {w: [pt(q) for q in s.ways[w]] for w in s.ways}, **({"puzzle": s.puzzle(pt)} if any("puzzle" in q0 for q0 in [s.q] + [p[2] for p in s.parts]) else {}), **s.life(pt, out)}, open(os.path.join(out, "profile.json"), "w"), separators=(",", ":"))
        return out

def main():
    name = sys.argv[1]; t0 = time.time(); s = Place(name).build(); t1 = time.time(); print("%s: %d pieces, built in %.0f s" % (name, sum(len(p[2]["pieces"]) for p in s.parts), t1 - t0)); m, ok = s.measure()
    if "--look" in sys.argv:
        from PIL import Image
        o = os.environ.get("OUT", "/tmp/kit"); os.makedirs(o, exist_ok=True); t1 = time.time(); V = s.q["views"]; n = 2; w, h = 640, 360; c = Image.new("RGB", (w * n, h * ((len(V) + n - 1) // n)))
        for i, v in enumerate(V): c.paste(Image.fromarray(s.look(v[0], v[1])), (w * (i % n), h * (i // n)))
        c.save(os.path.join(o, name + ".png")); print("%d views in %.0f s: %s/%s.png" % (len(V), time.time() - t1, o, name))
    if "--level" in sys.argv: print("level:", s.level())
    sys.exit(not ok)

if __name__ == "__main__": main()
