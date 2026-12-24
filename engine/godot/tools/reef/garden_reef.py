#!/usr/bin/env python3
"""garden_reef.py 0.2.0 (reef thread, 22 Dec 2026): grows a dense reef garden on the ground the game draws. In: a reef-skin file (reef_skin_dress.gd --game 1) and the coral kit library;
out: reef-cells/1 rows for build_cells.gd. It replaces the settlement run of surfgrow.js for the lagoon: that one thinned single corals by a cover cap, this one lays FAMILIES, as the garden key
frame does (plans/look/dream_dec22/README.md): one big leader where the light is best, many followers of its own kind that touch it and shrink outward, a few unlike small ones at its foot,
then small ones into the gaps that are left. Every kind picks its ground by slope and light; a family wears one tone; quiet faces stay bare on purpose.
Row: [kind, x, y, z, nx, ny, nz, r, 1, 0, 1, 1, 1, tone number (kit/coral_kit.py TONES, from 1), light, seen from (24 bits)]. Frame as grow_cells.js: x = godot x, y = -godot z, z = godot y - surface.
usage: garden_reef.py <skin.json> <library.json> <out.json> [key=value ...]      (keys: see OPT)
"""
import json, os, sys
import numpy as np, trimesh
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "kit"))
OPT = dict(seed=7, per_m2=32., gap=1.0, bare=.05, thin_from=9., thin_to=30., thin_lo=.35, grain=1.5, cx=21., cy=-19., top=.20, big=1.0, skip="", keep="", keep_m=12., gate="arch", rim=.10, under=.28, warm_from=6.5, near_g=1., near_to=9., speck=.0, speck_from=5., touch=0., shade=0., sun="0,0,1", onto="", deep=.01, want="", view="", area=0., marks="", accent=.07, crumb=.35, least=.22, redo=0.)
# kind: slope it takes (nz from, to), sky it needs (from, to), leader width (m), followers (n), their size against the leader (near it, at the edge), weight, tones and how often
K = {"table": dict(nz=(.6, 1), sky=(.45, 1), D=(.75, 1.35), n=(5, 10), kid=(.68, .38), w=1.2, tone=dict(lilac=1, rose=1, ochre=.9, sea=.15)),
     "staghorn": dict(nz=(.45, 1), sky=(.4, 1), D=(.65, 1.25), n=(12, 22), kid=(.68, .34), w=1.3, tone=dict(cream=1, lilac=1.2, ochre=.6, rose=.4)),
     "leather": dict(nz=(.05, 1), sky=(.25, 1), D=(.5, .95), n=(16, 30), kid=(.74, .36), w=1.7, tone=dict(rose=1.3, teal=.7, orange=.8, sage=.6, lilac=.4)),
     "finger": dict(nz=(.4, 1), sky=(.35, 1), D=(.4, .75), n=(7, 14), kid=(.62, .34), w=.7, tone=dict(lilac=.8, sage=1, rose=.6)),
     "wall_plates": dict(nz=(-.2, .7), sky=(.15, .8), D=(.5, 1.05), n=(9, 17), kid=(.70, .38), w=1.2, tone=dict(ochre=1, lilac=.8, orange=.7)),
     "brain": dict(nz=(.5, 1), sky=(.3, 1), D=(.38, .78), n=(2, 5), kid=(.58, .34), w=.6, tone=dict(ochre=1, orange=.4, moss=.4)),
     "boulder": dict(nz=(.45, 1), sky=(.2, 1), D=(.35, .65), n=(1, 3), kid=(.52, .30), w=.22, tone=dict(sage=1, cream=.6)),
     "fan": dict(nz=(-.75, .35), sky=(.05, .75), D=(.5, 1.1), n=(3, 8), kid=(.70, .36), w=.8, tone=dict(wine=1.3, orange=1)),
     "tubes": dict(nz=(.0, 1), sky=(.05, .75), D=(.32, .6), n=(6, 13), kid=(.72, .42), w=.8, tone=dict(lilac=1.3, ochre=.8, orange=.4)),
     "soft_tree": dict(nz=(-.9, .8), sky=(.03, .7), D=(.35, .7), n=(12, 24), kid=(.78, .42), w=1.0, tone=dict(rose=.9, wine=.5, orange=.6, lilac=.8))}
GUEST = {"leather": 1.6, "brain": .4, "boulder": .15, "soft_tree": .4, "tubes": .5, "wall_plates": .9, "fan": .5}      # small ones that move in at a leader's foot and into gaps
TONES = ["cream", "teal", "orange", "lilac", "sage", "ochre", "rose", "moss", "sea", "wine", "petal", "mauve", "salmon", "grape", "oldrose", "orchid", "iris"]; DRAW = 2.34; SEE = 3.0; ISLE = 5.0; LEADERS = ("table", "staghorn", "leather", "finger")
TARGET = dict(rose=.15, wine=.09, orange=.13, ochre=.13, lilac=.20, sage=.10, teal=.07, cream=.11, moss=.03, sea=.02)      # share of the reef a tone may take (the locked picture, plans/look/dream_dec22/LOCKED_LOOK.md)
WARM = dict(rose=1.3, wine=1, orange=1.7, ochre=1.6, lilac=.8, sage=.5, teal=.2, cream=1.6, moss=.6, sea=.1)      # far from the middle the water between takes the red: warmer paint there, and lighter (FAR_LIGHT)
FAR_LIGHT = 1.12; TALL = dict(finger=.9, fan=.95, tubes=1.2)      # height as a share of width, .65 for the rest

# area > 0: the reef decides its big shapes first. The rock is parted into areas about that many metres wide; each is owned by one colour family, one carpet kind for its tops and one for its walls, and one
# lightness; the odd accent stands in it as a small family of another colour. The shares below are met over the whole reef, never inside a view (met everywhere they made a bouquet: Gary, 23 Dec, garden_big_shapes.jpg).
WEAR = dict(pink=dict(rose=1), violet=dict(lilac=1), gold=dict(ochre=.8, cream=.2), orange=dict(orange=1), green=dict(sage=1), teal=dict(teal=.7, sea=.3))
OWN = {"soft_tree": dict(pink=dict(petal=.6, oldrose=.4), violet=dict(orchid=.6, mauve=.4), orange=dict(salmon=1)), "tubes": dict(violet=dict(iris=.6, grape=.4))}      # these two wear tones of their own
SHARE = dict(pink=.24, violet=.22, gold=.21, orange=.12, green=.11, teal=.10); HOT = dict(pink=1.2, violet=.8, gold=1.6, orange=1.6, green=.45, teal=.2)      # HOT: far from the middle, as WARM
CARPET = dict(top=dict(leather=1.0, staghorn=1.3, finger=1.2, soft_tree=.8), wall=dict(leather=.7, wall_plates=1.3, soft_tree=1.3, tubes=.5, fan=.35)); SUIT = dict(gold=("staghorn", "leather", "wall_plates", "tubes"), violet=("staghorn", "finger", "leather", "tubes", "soft_tree", "wall_plates"), pink=("leather", "soft_tree", "fan", "staghorn"), orange=("leather", "wall_plates", "fan", "soft_tree"), green=("finger", "leather", "staghorn", "wall_plates"), teal=("leather", "finger", "staghorn", "wall_plates"))
AGAINST = dict(pink=("teal", "gold"), violet=("gold", "orange"), gold=("violet", "pink"), orange=("violet", "teal"), green=("pink", "violet"), teal=("orange", "pink"))

def areas(P, nn, sky, dist, o, rng):
    """-> area of every point, and per area: colour family, carpets, lightness, accent. marks = json [[x, y, z, family], ...]: a big hand-placed coral founds the area it stands in, in its own colour; [.., "author"] = a colour drawn there by hand, as wide as it says ("r": .75 m). A sixth entry says more about that area: {"top": kind, "wall": kind, "size": of its corals, "close": how far they may grow into each other (.62 = apart), "plant": width of a family that is planted there first, "rest": 1 = nothing grows there, "kid": width of the family against its first coral, near and far end, "redo": 1}. Option redo=1 with keep=<a grown reef>: that reef is planted again and only the areas marked "redo" grow anew."""
    from scipy.spatial import cKDTree
    S = o["area"]; Q = P * [1, 1, 1.25] + .28 * S * np.stack([field(P, 1.1 * S, rng) for _ in range(3)], 1); marks = json.load(open(o["marks"])) if o["marks"] else []; seeds, fixed, more, tr = [], [], {}, cKDTree(P)
    for m in marks:
        e, j = tr.query(m[:3])
        if e < 1.2 and (m[4:5] == ["author"] or all(np.linalg.norm(Q[j] - q) > .55 * S for q in seeds)): more[len(seeds)] = {**(m[5] if len(m) > 5 else {}), "at": int(j), "drawn": m[4:5] == ["author"]}; seeds.append(Q[j]); fixed.append(m[3])      # "gold" or, with its tone, "gold:ochre"
    for j in rng.permutation(len(P)):
        if all(np.linalg.norm(Q[j] - q) > S * (.95 if len(seeds) % 3 else .7) for q in seeds): seeds.append(Q[j]); fixed.append(None)
    C = np.array(seeds); reg = cKDTree(C).query(Q)[1]; n = len(C); mine = [i for i, q in more.items() if q["drawn"]]
    if mine: d = np.stack([np.linalg.norm(P - P[more[i]["at"]], axis=1) / more[i].get("r", .75) for i in mine], 1) * (1 + .16 * field(P, .6, rng))[:, None]; reg = np.where(d.min(1) < 1, np.array(mine)[d.argmin(1)], reg); reg[np.isin(reg, mine) & (d.min(1) > 1.6)] = -1      # a drawn area is as large as it was drawn
    if mine and (reg < 0).any(): k = np.setdiff1d(np.arange(n), mine); reg[reg < 0] = k[cKDTree(C[k]).query(Q[reg < 0])[1]]
    size = np.bincount(reg, minlength=n).astype(float); near = [[] for _ in range(n)]
    for i in range(n):
        for k in cKDTree(C).query_ball_point(C[i], 1.7 * S): near[i] += [k] * (k != i)
    own = [None] * n; used = dict.fromkeys(SHARE, 0.); fams = list(SHARE)
    for i in sorted(range(n), key=lambda i: (fixed[i] is None, -size[i])):
        J = reg == i; far = J.any() and dist[J].mean() > o["warm_from"]; wall = J.any() and (nn[J, 2] < .5).mean(); w = np.array([max(.0, SHARE[f] - used[f] / size.sum()) ** 1.5 * (HOT[f] if far else 1) * (.04 if any(own[k] == f for k in near[i]) else 1) * (1 + .8 * wall * (f in ("pink", "orange"))) + 1e-9 for f in fams])
        own[i] = (fixed[i] or "").split(":")[0] or fams[rng.choice(len(fams), p=w / w.sum())]; used[own[i]] += size[i]
    out = []
    for i in range(n):
        c = {}
        for part, q in CARPET.items(): q = {k: v for k, v in q.items() if k in SUIT[own[i]]} or q; v = np.array([v * (.25 if any(k < i and out[k][part] == n_ for k in near[i]) else 1) for n_, v in q.items()]); c[part] = list(q)[rng.choice(len(q), p=v / v.sum())]
        w = WEAR[own[i]]; out.append(dict(family=own[i], tone=(fixed[i] or "").partition(":")[2] or list(w)[rng.choice(len(w), p=np.array(list(w.values())) / sum(w.values()))], light=float((.96, 1.03, 1.1)[rng.integers(3)]), accent=AGAINST[own[i]][rng.integers(2)], **c))
    for i, q in more.items(): out[i].update(q)
    print("areas: %d, middle one %.1f m2, families %s" % (n, np.median(size[size > 0]) / 170, {f: round(v / size.sum(), 2) for f, v in used.items()}), flush=True); return reg, out

def crumbs(cells, cover):
    """A coral stands in a field or not at all: every group of touching corals that covers less than `cover` m2 goes (r = 0: the row stays, its place in the list picks the mesh). Drawn, a coral fills about three
    quarters of its width, so two of them touch from .75 of their radii on. Single small ones on bare stone read as litter (key frame lead, 24 Dec); stone without them is a rest."""
    from scipy.spatial import cKDTree
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    rows = [r for c in cells.values() for r in c if r[7] > 0]; P = np.array([r[1:4] for r in rows]); D = np.array([r[7] for r in rows]) * DRAW; i, j = cKDTree(P).query_pairs(1.4, output_type="ndarray").T
    ok = np.linalg.norm(P[i] - P[j], axis=1) < .75 * (D[i] + D[j]) / 2; group = connected_components(coo_matrix((np.ones(ok.sum()), (i[ok], j[ok])), shape=(len(P), len(P))), False)[1]; gone = np.bincount(group, D ** 2 * np.pi / 4)[group] < cover
    for r, g in zip(rows, gone): r[7] = 0 if g else r[7]
    print("crumbs: %d of %d corals stood in groups under %.2f m2, %.0f %% of the cover" % (gone.sum(), len(rows), cover, 100 * (D[gone] ** 2).sum() / (D ** 2).sum()), flush=True)

def field(P, scale, rng):      # smooth random field, about -1..1
    f = np.zeros(len(P))
    for _ in range(9): k = rng.normal(size=3); k *= 2 * np.pi / scale / np.linalg.norm(k) * rng.uniform(.6, 1.3); f += np.cos(P @ k + rng.uniform(0, 6.28))
    return f / 2.6

SINGLE = ("fan", "anemone"); CROWN = (.72, .85); SWIM = 2.2      # a shade giver's table: crown height and shaded radius as shares of its width and half width; open water a path or clearing has (m)
def clear(C, D, held):      # a crown and its stem stay out of every coral that is held: beside it, or well above or below
    ok = np.ones(len(C), bool)
    for q in held[held[:, 3] < 3]: h = np.linalg.norm(C[:, :2] - q[:2], axis=1); mid = q[2] + .7 * q[3]; ok &= ~((h < D / 2 + q[3]) & (abs(C[:, 2] - mid) < .8 * q[3] + .08)) & ~((h < .12 * D + .8 * q[3]) & (C[:, 2] > mid) & (C[:, 2] - .72 * D < q[2] + 1.4 * q[3]))
    return ok
def framed(C, D, views):      # any of the crown or its stem inside a framed view, nearer than its distance
    bad = np.zeros(len(C), bool)
    for w in filter(None, views.split(";")):
        w = [float(q) for q in w.split(",")]; f = np.array(w[3:6]) / np.linalg.norm(w[3:6]); r = np.cross(f, [0, 0, 1]); r /= np.linalg.norm(r); u = np.cross(r, f)
        for t in list(np.arange(12) * np.pi / 6) + [-.2, -.45, -.7]: Q = (C + (np.c_[0 * D, 0 * D, t * D] if t < 0 else np.c_[np.cos(t) * D / 2, np.sin(t) * D / 2, 0 * D])) - w[:3]; z = Q @ f; bad |= (z > .1) & (z < w[8]) & (abs(Q @ r) < z * w[6]) & (abs(Q @ u) < z * w[7])
    return bad
def shade_givers(o, P, nn, sky, ext, held, a, b, tri_piece, ray, hit, put, taken, stands, rows, rng, tone_at=None):
    """Table corals along the edges of paths and clearings, each where its noon shade falls on the reef's front and not on open sand (option shade: 0 = none, 1 = every good place at the spacing tables keep in nature).
    Real tables reach for the light at a reef's edge and shade what stands under them. The level's own sun (option sun: direction towards it, rows frame) says where the shade lands. They stand first; everything else grows round them.
    want = places the level's author marks to lie in shade, "x,y,z,radius;...": from each the pass looks up-sun for a natural seat and takes the one whose crown shades most of it. view = "x,y,z,dx,dy,dz,tan_w,tan_h,m;...": framed views no crown may stand in, nearer than m."""
    s = np.array([float(q) for q in o["sun"].split(",")]); s /= np.linalg.norm(s); slope = np.degrees(np.arccos(np.clip(nn[:, 2], -1, 1))); X = np.zeros((0, 3)); u = (np.arange(24) + .5) / 24; t = np.arange(24) * 2.39996; disc = np.c_[np.sqrt(u) * np.cos(t), np.sqrt(u) * np.sin(t), 0 * u]
    for w in filter(None, o["want"].split(";")):
        w = np.array([float(q) for q in w.split(",")]); j = np.nonzero((ext < 0) & (np.minimum(slope, abs(slope - 45)) < 14) & (slope < 58) & (np.linalg.norm(P - w[:3], axis=1) < 3) & (P[:, 2] > w[2] - 1.2))[0]; best = []
        for H in (0, .25, .4, .55, .7):      # H > 0: the seat is the flat top of a small stone head that stands there (the rows file's "stands"; a level gets it as a rock, a picture as one of its stones)
            for D in (1.3, 1.1, .95, .8, .65, .5):
                foot = P[j] + [0, 0, H]; C = foot + [0, 0, D * CROWN[0]]; Dd = np.full(len(j), D); ok = clear(C, Dd, held) & ~framed(C, Dd, o["view"]) & (C[:, 2] > w[2] + .15) & (C[:, 2] < -o["top"] - .1)
                if H: ok &= (slope[j] < 30) & clear(P[j] + [0, 0, H * .5], np.full(len(j), .5), held) & ~framed(P[j] + [0, 0, H], np.full(len(j), .5), o["view"])
                L = w[:3] + disc * w[3]; k = (C[:, None, 2] - L[None, :, 2]) / s[2]; h = L[None] + s * k[..., None]; part = (np.linalg.norm(h[..., :2] - C[:, None, :2], axis=2) < D * .5 * CROWN[1]).mean(1) * ok; m = part > .35
                best += [(q - .15 * D - .35 * H, q, int(i), D, H) for i, q in zip(j[m], part[m])]      # the smallest crown on the lowest stand that does it
        best.sort(reverse=True); got = None
        for _, q, i, D, H in best[:4000]:
            tone = tone_at(i) if tone_at else ("lilac", "rose", "ochre")[len(X) % 3]
            if H: n = len(rows); rows.append(["table", *np.round(P[i] + [0, 0, H], 4).tolist(), 0.0, 0.0, 1.0, round(D / DRAW, 4), 1, 0, 1, 1, 1, TONES.index(tone) + 1, 1.0]); taken(P[i] + [0, 0, H], D / 2); stands.append([*np.round(P[i], 4).tolist(), H, round(max(.45, .55 * D), 2)])
            elif not put(i, "table", D, tone, 1.0, .5): continue
            got = (q, i, D, H); break
        print("shade wanted at %s: %s" % (w.round(2).tolist(), "table %.2f m wide at %s%s covers %.0f %%" % (got[2], P[got[1]].round(2).tolist(), " on a stone head %.2f m high" % got[3] if got[3] else "", 100 * got[0]) if got else "no seat up-sun of it that keeps the framed views and the big corals clear (%d places, %d shade it)" % (len(j), len(best))), flush=True)
        if got: X = np.r_[X, [P[got[1]]]]
    if not o["shade"]: return
    level = np.minimum(slope, abs(slope - 45)) < 10      # a table holds its crown level to the light: the library has its foot for flat rock and for a 45 degree slope, in between the whole crown would lean
    J = np.nonzero((ext < 0) & level & (nn[:, 2] > .5) & (sky > .45) & (np.hypot(P[:, 0] - o["cx"], P[:, 1] - o["cy"]) < o["thin_from"] + 6))[0]; J = rng.permutation(J)[:9000]
    D = rng.uniform(*K["table"]["D"], len(J)); C = P[J] + np.c_[np.zeros((len(J), 2)), D * CROWN[0]]; ph = np.arange(16) * np.pi / 8; ring = np.c_[np.cos(ph), np.sin(ph), 0 * ph]
    free = np.stack([hit(C, np.tile(q, (len(C), 1))) for q in ring], 1); open_ = free > SWIM; run = np.zeros(len(J), bool)      # an edge: open water over at least a quarter of the horizon, reef or its own shoulder on another part
    for k in range(16): run |= np.all([open_[:, (k + i) % 16] for i in range(5)], 0)
    ok = run & ~open_.all(1) & (hit(C, np.tile([0, 0, 1.], (len(C), 1))) > 1); J, D, C, open_ = J[ok], D[ok], C[ok], open_[ok]; out = (open_[..., None] * ring).sum(1); out /= np.linalg.norm(out, axis=1)[:, None] + 1e-9
    ok = clear(C, D, held) & ~framed(C, D, o["view"]); J, D, C, out = J[ok], D[ok], C[ok], out[ok]
    front = np.zeros(len(J)); sand = np.zeros(len(J))
    for q in disc:
        O = C + q * (D * .5 * CROWN[1])[:, None]; loc, ir, it = ray.intersects_location(O, np.tile(-s, (len(O), 1)), multiple_hits=False); rock = (it >= a) & (it < b); far = np.linalg.norm(loc - P[J[ir]], axis=1) > .16
        sand[ir[~rock]] += 1 / 24; i, l = ir[rock & far], loc[rock & far]; seen = hit(l + out[i] * .03 + [0, 0, .03], out[i]) > SWIM; front[i[seen]] += 1 / 24
    good = (front > .45) & (sand < .25); J, D, C, front = J[good], D[good], C[good], front[good]; space = 1.9 / min(o["shade"], 1) ** .5; n = 0; got = []
    for i in np.argsort(-front * rng.uniform(.8, 1.2, len(J))):
        if len(X) and np.linalg.norm(X - P[J[i]], axis=1).min() < space: continue
        tone = tone_at(J[i]) if tone_at else ("rose", "lilac", "ochre")[n % 3]      # with areas a table wears its area's colour
        if any(put(J[i], "table", D[i] * f, tone, 1.0, .5) for f in (1, .85)): X = np.r_[X, [P[J[i]]]]; n += 1; got.append(front[i])
    print("shade givers: %d tables on %d good edge places, %.0f %% of their shade on the reef's front" % (n, len(J), 100 * np.mean(got) if got else 0), flush=True)

def main(skin, libp, out, **kw):
    o = {**OPT, **kw}; rng = np.random.default_rng(int(o["seed"])); d = json.load(open(skin)); lib = json.load(open(libp)); V = np.array(d["pos"], float).reshape(-1, 3); I = np.array(d["idx"], int).reshape(-1, 3); a, b = d["rock_from"], d.get("floor_from", len(I))
    mesh = trimesh.Trimesh(V, I, process=False); ray = trimesh.ray.ray_pyembree.RayMeshIntersector(mesh, scale_to_box=False) if hasattr(trimesh.ray, "ray_pyembree") else mesh.ray
    T = V[I[a:b]]; n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); A = np.linalg.norm(n, axis=1) / 2; ok = A > 1e-9; piece = np.array(d["tri_piece"])[ok]; T, n, A = T[ok], n[ok] / (2 * A[ok])[:, None], A[ok]
    N = int(A.sum() * 170); i = rng.choice(len(T), N, p=A / A.sum()); w = rng.dirichlet((1, 1, 1), N); P = (T[i] * w[..., None]).sum(1); nn = n[i]; pc = piece[i]
    def hit(O, D_):      # distance to the first face along D_, inf = open water
        t = np.full(len(O), np.inf); loc, ir, _ = ray.intersects_location(O, D_, multiple_hits=False); t[ir] = np.linalg.norm(loc - O[ir], axis=1); return t
    # a garden already judged good is planted again first, coral by coral, where this ground still carries it (keep = its rows file, inside keep_m of the middle); everything else grows round it
    prior = []; ext = np.full(len(P), -1)
    if o["keep"]:
        prior = [r for c in json.load(open(o["keep"]))["cells"].values() for r in c]; prior = sorted((r for r in prior if np.hypot(r[1] - o["cx"], r[2] - o["cy"]) < o["keep_m"]), key=lambda r: -r[7]); q = np.array([r[1:4] for r in prior]); m = np.array([r[4:7] for r in prior])
        loc, ir, it = ray.intersects_location(q + m * .12, -m, multiple_hits=False); ok = (it >= a) & (it < b); loc, ir, it = loc[ok], ir[ok], it[ok]; ok = np.linalg.norm(loc - q[ir], axis=1) < .15; loc, ir, it = loc[ok], ir[ok], it[ok]
        P = np.r_[P, loc]; nn = np.r_[nn, m[ir]]; pc = np.r_[pc, np.array(d["tri_piece"])[it - a]]; ext = np.r_[ext, ir]
    flip = np.zeros(len(P), bool); free = hit(P + nn * .004, nn); up = np.tile([0., 0, 1], (len(P), 1)); back = np.zeros(len(P), bool)
    # living rock: not under the sand, not inside or pressed against another piece, under low water, not a hand-placed coral's seat
    loc, ir, it = ray.intersects_location(P + nn * .004, up, multiple_hits=False); fn = mesh.face_normals[it]; hid = np.zeros(len(P), bool); hid[ir] = (fn[:, 2] > 0)      # the first thing above shows its TOP from below: we are inside or buried
    keep = ~hid & ~np.isin(pc, [m for m, q in enumerate(d["pieces"]) if o["skip"] and o["skip"] in str(q)]) & (free > .16) & (P[:, 2] < -o["top"] - .05)
    # looking straight up is not enough under an overhang: there the first thing above is the rock itself, and 2,217 corals of the lagoon grew where the sand has buried the rock's underside (a fan's tip stuck out of open sand, 23 Dec)
    sand = trimesh.Trimesh(V, I[:a], process=False)
    def buried(Q):      # metres of sand over a point (below 0 = it stands clear)
        h = np.full(len(Q), -np.inf); loc, ir, _ = sand.ray.intersects_location(np.c_[Q[:, :2], np.full(len(Q), 20.)], np.tile([0., 0, -1], (len(Q), 1)), multiple_hits=False); h[ir] = loc[:, 2]; return h - Q[:, 2]
    keep &= buried(P) < 0
    # a hand-placed coral keeps its foot to itself; under the outer half of its crown small ones may stand, as they do under any big colony (a keep-free ball over 1 m is a swimmer's place: nothing in it)
    under = np.zeros(len(P), bool)
    for k in d.get("keep_free", []): q = np.linalg.norm(P - k[:3], axis=1); keep &= q > (k[3] if k[3] > 1.0 else .5 * k[3]) + .02; under |= q < k[3] + .08
    # a gate reads as a gate only while its opening is bare rock: its inner faces (they look at the gate's other leg, or down from its roof) take nothing, and no coral beside them reaches over their rim
    gated = [m for m, q in enumerate(d["pieces"]) if o["gate"] and o["gate"] in str(q)]; g_ = np.nonzero(np.isin(pc, gated))[0]; inner = np.zeros(len(P), bool)
    if len(g_):
        L = nn[g_] * [1, 1, 0]; L /= np.linalg.norm(L, axis=1)[:, None] + 1e-9; loc, ir, it = ray.intersects_location(P[g_] + nn[g_] * .02, L, multiple_hits=False); far_ = np.full(len(g_), np.inf); own = np.isin(np.array(d["tri_piece"])[np.clip(it - a, 0, b - a - 1)], gated) & (it >= a) & (it < b)
        far_[ir[own]] = np.linalg.norm(loc[own] - P[g_][ir[own]], axis=1); inner[g_] = ((far_ > .8) & (far_ < 5) & (nn[g_, 2] < .5)) | (nn[g_, 2] < -.35)
    rim = __import__("scipy.spatial", fromlist=["cKDTree"]).cKDTree(P[inner]) if inner.any() else None; keep &= ~inner
    P, nn, free, pc, under, ext = P[keep], nn[keep], free[keep], pc[keep], under[keep], ext[keep]; q = (np.arange(20) + .5) / 20; ph = np.arange(20) * 2.39996; r = np.sqrt(q); H = np.c_[r * np.cos(ph), r * np.sin(ph), np.sqrt(1 - q)]
    t1 = np.cross(nn, np.where(abs(nn[:, 2:3]) < .9, [[0, 0, 1.]], [[1., 0, 0]])); t1 /= np.linalg.norm(t1, axis=1)[:, None]; t2 = np.cross(nn, t1); sky = np.zeros(len(P))
    for h in H: D_ = t1 * h[0] + t2 * h[1] + nn * h[2]; sky += (hit(P + nn * .02, D_) > 2.5) * np.where(D_[:, 2] > 0, 1, .3) / 20
    # how far the rock falls away under a foot of radius f: worst of 8 rim points, along the seat normal
    F = np.array([.02, .04, .07, .11, .16, .22, .32, .45]); gap = np.zeros((len(P), len(F)))
    for j, f in enumerate(F):
        for t in np.arange(8) * np.pi / 4: O = P + (t1 * np.cos(t) + t2 * np.sin(t)) * f + nn * (f + .05); g = hit(O, -nn) - (f + .05); gap[:, j] = np.maximum(gap[:, j], np.where(np.isfinite(g), g, 9))
    edge = rim.query(P)[0] - o["rim"] if rim else np.full(len(P), np.inf); edge[under] = np.minimum(edge[under], o["under"] / 2)      # how wide half a coral may be here before it hangs into a gate
    area = len(P) / N * A.sum(); dist = np.hypot(P[:, 0] - o["cx"], P[:, 1] - o["cy"]); out_ = np.clip((dist - o["thin_from"]) / (o["thin_to"] - o["thin_from"]), 0, 1)
    # away from the garden the reef is made of larger, fewer colonies (same cover, fewer corals) and only the shaded sides thin out: an island's sunny shoulders stay full
    # a wall seen from 5 m and more: single corals under a hand's width read as dirt on the stone (key frame lead, 22 Dec), so from speck_from on the smallest coral grows to `speck` (at near_to), and colonies are near_g times larger
    mid_ = np.clip((dist - o["speck_from"]) / (o["near_to"] - o["speck_from"]), 0, 1); least = np.maximum(.09, o["speck"] * mid_)
    grain = np.maximum(1 + (o["grain"] - 1) * out_, 1 + (o["near_g"] - 1) * mid_); th = (1 + (o["thin_lo"] - 1) * out_ * np.clip((.75 - sky) / .3, 0, 1)) / grain ** 2; quiet = field(P, 1.5, rng); qk = np.quantile(quiet, o["bare"]); living = nn[:, 2] > -.3; want = float((th * living).sum() / N * A.sum() * o["per_m2"])
    print("living rock %.0f m2 (%.0f of it not underside), want %d colonies" % (area, area * living.mean(), want), flush=True)
    cell = .35; grid = {}; rows = []; X = []; R = []; fam = []; key = lambda p: tuple(np.floor(p / cell).astype(int)); feet = lib["feet"]; names = list(K)
    def fits(p, r, k):
        m = int(np.ceil((r + .7) / cell)); c = key(p); near = [j for x in range(-m, m + 1) for y in range(-m, m + 1) for z in range(-m, m + 1) for j in grid.get((c[0] + x, c[1] + y, c[2] + z), ())]
        if not near: return True
        q = np.array(X)[near] if False else np.array([X[j] for j in near]); s = np.array([R[j] for j in near]); return bool((np.linalg.norm(q - p, axis=1) > (s + r) * k).all())
    def put(j, kind, D, tone, light, k=.55):
        ft = feet[kind]; f = ft[0] * D; g = np.interp(f, F, gap[j]); cap = 1.6 * free[j]
        if D < least[j] and ext[j] < 0: return False
        if tone == "ochre" and sky[j] < .3 and ext[j] < 0: return False      # yellow swallows blue light: in the shade under a taller thicket it goes black, with gold flecks (garden, 24 Dec)
        if g > ft[1] * D * .85 or D > cap or D / 2 > edge[j] or P[j, 2] + D * max(TALL.get(kind, .65) * max(nn[j, 2], .5), .65 * nn[j, 2] + .45 * (1 - nn[j, 2] ** 2) ** .5) > -o["top"] or not fits(P[j], D / 2, k): return False
        n_ = nn[j]
        if own and kind == "wall_plates": n_ = n_ + rng.normal(0, .17, 3); n_ /= np.linalg.norm(n_)      # shelves on one wall never lie at one angle
        X.append(P[j]); R.append(D / 2); grid.setdefault(key(P[j]), []).append(len(X) - 1); rows.append([kind, *np.round(P[j] , 4).tolist(), *np.round(n_, 4).tolist(), round(D / DRAW, 4), 1, 0, 1, 1, 1, TONES.index(tone) + 1, round(light * (FAR_LIGHT if dist[j] > o["warm_from"] else 1), 3)]); return True
    pick = lambda q: list(q)[rng.choice(len(q), p=np.array(list(q.values()), float) / sum(q.values()))]; tr = __import__("scipy.spatial", fromlist=["cKDTree"]).cKDTree(P)
    # families: the best-lit open places first
    reg, own = areas(P, nn, sky, dist, o, np.random.default_rng([int(o["seed"]), 9])) if o["area"] else (None, None); wear = lambda kind, a_, own_=.85: pick(OWN[kind][a_["family"]]) if a_["family"] in OWN.get(kind, {}) else a_["tone"] if rng.random() < own_ else pick(WEAR[a_["family"]])      # inside an area the colour stays one
    even = lambda kind, u, a_={}: (a_["kid"][0] + (a_["kid"][1] - a_["kid"][0]) * u) * (.7 + .6 * rng.random()) if "kid" in a_ else (.5 + 1.1 * rng.random() ** 1.5) * .62 if kind == "wall_plates" else .78 - .2 * u      # with areas: neighbours of nearly one size, but shelves from half to 1.6 of the usual
    rest = np.array([bool(a_.get("rest")) for a_ in own])[reg] if own else np.zeros(len(P), bool); quiet[rest] = -9; new_ = np.array([bool(a_.get("redo")) for a_ in own])[reg] if own and o["redo"] else np.ones(len(P), bool)
    used = {}      # how much of the reef each tone has: no colour owns the view
    order = np.argsort(-(sky * .6 + .5 * rng.random(len(P)) + .15 * (nn[:, 2] > .5)))
    # every island away from the garden has ONE leader, read from 10 to 15 m off: the first family on its highest open shoulder, at twice the size (islands = rocks whose middles stand within ISLE of each other)
    mids = {m: P[pc == m].mean(0) for m in np.unique(pc)}; isle = {m: m for m in mids}
    for m in mids:
        for q in mids:
            if isle[m] != isle[q] and np.linalg.norm((mids[m] - mids[q])[:2]) < ISLE and min(np.hypot(*(mids[u][:2] - [o["cx"], o["cy"]])) for u in (m, q)) > o["thin_from"] + 3: old = isle[q]; isle = {u: isle[m] if v == old else v for u, v in isle.items()}
    ip = np.array([isle[m] for m in pc]); lead = {}
    for m in np.unique(ip):
        J = np.nonzero((ip == m) & (dist > o["thin_from"] + 3) & (nn[:, 2] > .6) & (sky > .55) & (P[:, 2] < -o["top"] - .5))[0]
        if len(J) > 40: J = J[np.argsort(-(P[J, 2] + .3 * sky[J] + .15 * rng.random(len(J))))][:400]; lead.update({int(j): i_ for i_, j in enumerate(J)}); order = np.r_[J, order[~np.isin(order, J)]]
    led = set()
    stands = []
    if o["shade"] or o["want"]:
        held = np.array(d.get("keep_free", []), float).reshape(-1, 4)
        if o["onto"]: held = np.r_[held, np.array([[*r[1:4], r[7] * DRAW / 2] for c in json.load(open(o["onto"]))["cells"].values() for r in c if r[7] * DRAW > (.3 if any(q in r[0] for q in SINGLE) else .6)]).reshape(-1, 4)]      # sea fans, anemones and every other big single coral stay: only small ones make room
        shade_givers(o, P, nn, sky, ext, held, a, b, np.array(d["tri_piece"]), ray, hit, put, lambda p, r: (X.append(p), R.append(r)), stands, rows, np.random.default_rng([int(o["seed"]), 5]), (lambda j: wear("table", own[reg[j]])) if own else None)
    if o["onto"]:      # the shade givers alone, added to a reef that is already grown: what they push aside becomes an r = 0 row (the row's place in the list picks its mesh), nothing else moves
        g = json.load(open(o["onto"])); gone = 0; c_, r_ = np.array(X), np.array(R)
        old = [r for c in g["cells"].values() for r in c if r[7] > 0]; deep = buried(np.array([r[1:4] for r in old])) > o["deep"]
        for q, u in zip(old, deep): q[7] = 0 if u else q[7]
        for q in (r for r in old if r[7] > 0):
            if len(c_) and (np.linalg.norm(c_ - q[1:4], axis=1) < .5 * (r_ + q[7] * DRAW / 2)).any(): q[7] = 0; gone += 1
        for r in rows: g["cells"].setdefault("%d,%d" % (np.floor(r[1] / d["cell"]), np.floor(-r[2] / d["cell"])), []).append(r + [2 ** 24 - 1])
        g["options"] = {**g.get("options", {}), **{k: o[k] for k in ("shade", "sun", "onto")}}; g["stands"] = stands; crumbs(g["cells"], o["crumb"]) if o["area"] else None; json.dump(g, open(out, "w")); print("onto %s: %d tables in, %d corals make room, %d that the sand had buried go" % (os.path.basename(o["onto"]), len(rows), gone, deep.sum())); return
    if prior and o["redo"]:      # the ground is the same: every kept coral stays exactly as it was, only the areas marked "redo" are open
        for r in prior: X.append(np.array(r[1:4])); R.append(r[7] * DRAW / 2); grid.setdefault(key(X[-1]), []).append(len(X) - 1); rows.append(r[:15])
        print("kept as they are: %d" % len(prior), flush=True)
    elif prior:
        n0 = 0; at = np.nonzero(ext >= 0)[0]
        for j in at[np.argsort(ext[at])]:
            r = prior[ext[j]]; D = r[7] * DRAW; tone = TONES[int(r[13]) - 1]
            if put(j, r[0], D, tone, r[14] / (FAR_LIGHT if dist[j] > o["warm_from"] else 1), .45):
                n0 += 1; used[tone] = used.get(tone, 0) + D * D
                if D > .38: fam.append((P[j], r[0], tone))
        print("planted again: %d of %d (%d found on living rock)" % (n0, len(prior), len(at)), flush=True)
    first_ = [a_["at"] for a_ in own or [] if a_.get("plant")]; order = np.r_[np.array(first_, int), order]
    for i_, j in enumerate(order):
        if not new_[j]: continue
        planted = i_ < len(first_); head = int(j) in lead and ip[j] not in led and not planted
        if quiet[j] < qk and not head and not planted: continue
        g = o["gap"] * rng.uniform(.75, 1.3) / th[j] ** .5; c = [f for f in fam if np.linalg.norm(f[0] - P[j]) < 2.6 * g]
        if any(np.linalg.norm(f[0] - P[j]) < g for f in c) and not planted: continue
        w = np.array([K[k]["w"] * (K[k]["nz"][0] <= nn[j, 2] <= K[k]["nz"][1]) * (K[k]["sky"][0] <= sky[j] <= K[k]["sky"][1]) * (.12 if any(f[1] == k for f in c) else 1) for k in names])
        if head: w = w * [k in LEADERS for k in names]
        if own:      # its area's carpet; now and then a table, a dome or a plate of the same colour stands up in it as a landmark; rarely an accent
            a_ = own[reg[j]]; accent = rng.random() < o["accent"] and not head; base = np.array([K[k]["w"] * (K[k]["nz"][0] <= nn[j, 2] <= K[k]["nz"][1]) * (K[k]["sky"][0] <= sky[j] <= K[k]["sky"][1]) for k in names]); mark = np.array([(.5 if k in ("table", "brain") else .3 if k in ("fan", "boulder") else .12) for k in names]); w = base * mark * (.4 if any(f[1] in ("table", "brain", "boulder") for f in c) else 1) + base.astype(bool) * [6. * (k == a_["top" if nn[j, 2] > .5 else "wall"]) for k in names]
            if head: w = w * [k in LEADERS for k in names]
        if planted: w = np.array([float(k == a_["top" if nn[j, 2] > .5 else "wall"]) for k in names]); accent = False
        if w.sum() <= 0: continue
        kind = names[rng.choice(len(names), p=w / w.sum())]; k = K[kind]; far = dist[j] > o["warm_from"]; tn = {t: v * (.08 if any(f[2] == t for f in c) else 1) * max(.03, 1.25 - used.get(t, 0) / (.02 + sum(used.values())) / TARGET[t]) * (WARM[t] if far else 1) for t, v in k["tone"].items()}; tone = pick(tn) if not own else (pick(WEAR[a_["accent"]]) if accent else wear(kind, a_)); D = 0; lt = (lambda lo, hi: a_["light"] * rng.uniform(.97, 1.03)) if own else rng.uniform
        for s in (1, .8, .62, .5):
            if own: s *= (.7 if accent else 1) * a_.get("size", 1)
            D = (k["D"][1] * 1.35 if head else rng.uniform(*k["D"])) * s * o["big"] * grain[j] if not planted else a_["plant"] * s
            if put(j, kind, D, tone, lt(.94, 1.08), a_.get("close", .62) if own else .62): break
        else: continue
        used[tone] = used.get(tone, 0) + D * D; led.add(ip[j]) if head else None; fam.append((P[j], kind, tone)) if not (own and accent) else None; reach = D * .5 + .30 + .75 * D; J = np.array(tr.query_ball_point(P[j], reach)); J = J[(nn[J] @ nn[j] > .1) & (nn[J, 2] >= k["nz"][0] - .2) & (quiet[J] > qk - .15)]; rng.shuffle(J); J = J[:700]; e = np.linalg.norm(P[J] - P[j], axis=1); J = J[np.argsort(e * rng.uniform(.8, 1.25, len(J)))]; m = 0; n_ = int(rng.integers(*k["n"]) * min(1, .5 + .5 * th[j]) * (.4 if own and accent else 1.3 if own else 1)); J = J[reg[J] == reg[j]] if own else J
        for q in J:
            if m >= n_: break
            u = min(np.linalg.norm(P[q] - P[j]) / reach, 1); m += put(q, kind, max(least[q], .16 if own else 0, D * (even(kind, u, a_) if own else k["kid"][0] + (k["kid"][1] - k["kid"][0]) * u) * rng.uniform(.75, 1.2)), tone, lt(.9, 1.12), a_.get("close", .50) if own else .50)
        # a small tube sponge by itself looks like a skull (lagoon judges, 24 Dec)
        gk = pick({q: v for q, v in GUEST.items() if q != kind and not (own and q == "tubes")}); gt = pick(K[gk]["tone"]) if not own else wear(gk, a_); m = 0
        for q in J[:260]:
            if m >= (4 if not own else 2): break
            if K[gk]["nz"][0] <= nn[q, 2] <= K[gk]["nz"][1]: m += put(q, gk, max(rng.uniform(.13, .32), least[q], o["least"] if own else 0), gt, lt(.9, 1.1), .52)
    n1 = len(rows)
    # gaps: the widest first, each by what fits it, of the nearest family's kind or a guest, until the number is there
    KD = __import__("scipy.spatial", fromlist=["cKDTree"]).cKDTree; ft = KD(np.array([f[0] for f in fam])); fi = ft.query(P)[1]; lone = (quiet >= qk) & (rng.random(len(P)) < th ** 1.5); lone |= bool(own) & (dist < o["near_to"]) & ~rest; lone &= new_      # with areas the rests lie between the fields, not in them
    for turn in range(11 if own else 6):      # with areas the first five rings all go to the stone a swimmer sees first: the number of corals ran out before it was close grown
        t = KD(np.array(X)); dd, ii = t.query(P, k=6); clear = (dd - np.array(R)[ii]).min(1); order = np.argsort(-clear * (.6 + .4 * th) * rng.uniform(.8, 1.2, len(P)) + (3 * ((mid_ > .3) | bool(own)) * (clear > o["touch"]) if o["touch"] else 0)); first = own and turn < 5; n0 = len(rows)
        for j in order[:int((clear > .03).sum())]:
            if len(rows) >= want: break
            if not lone[j] or first and dist[j] > o["near_to"]: continue
            f = fam[fi[j]]; kind = f[1]; tone = f[2]; wall = o["touch"] and (mid_[j] > .3 or bool(own))      # with areas also close by: a field is close grown, and between fields the stone is bare (single small ones sat on it like badges)
            if wall and clear[j] > o["touch"]: continue      # out there a gap is closed from its edge, by the family beside it: a coral alone in the middle of a wall is a speck
            if own: a_ = own[reg[j]]; kind = a_["top" if nn[j, 2] > .5 else "wall"]; tone = f[2] if f[1] == kind and f[2] in {**WEAR[a_["family"]], **OWN.get(kind, {}).get(a_["family"], {})} else wear(kind, a_)
            if rng.random() < (.12 if wall or own else .4) or not K[kind]["nz"][0] - .1 <= nn[j, 2] <= K[kind]["nz"][1]:
                c = {q: v for q, v in GUEST.items() if K[q]["nz"][0] <= nn[j, 2] <= K[q]["nz"][1] and not (own and q == "tubes")}
                if not c: continue
                kind = pick(c); tone = list(K[kind]["tone"])[(fi[j] + turn) % len(K[kind]["tone"])] if not own else wear(kind, a_)
            floor_ = max(least[j], o["least"]) if own else least[j]; D = max(float(np.clip(clear[j] * 2.1, .10 * grain[j], .50 * grain[j])) * rng.uniform(.65, 1) * (a_.get("size", 1) if own else 1), floor_)
            lt = (lambda lo, hi: a_["light"] * rng.uniform(.97, 1.03)) if own else rng.uniform; put(j, kind, D, tone, lt(.92, 1.1), .52) or put(j, kind, max(floor_, D * .55), tone, lt(.92, 1.1), .52)
        if len(rows) >= want or len(rows) - n0 < 20 and not first: break
    # what the rock hides: 24 directions (cube faces in quarters), a bit is set when the colony can be seen from there by an eye SEE m off or more (world_dress/reef_cell.gd skips the others)
    C_ = np.array(X); Rr = np.array(R); Nn = np.array([r[4:7] for r in rows]); hgt = Rr * 1.1; a1 = np.cross(Nn, np.where(abs(Nn[:, 2:3]) < .9, [[0, 0, 1.]], [[1., 0, 0]])); a1 /= np.linalg.norm(a1, axis=1)[:, None]; a2 = np.cross(Nn, a1); occ = np.zeros(len(rows), int)
    tips_ = [C_ + Nn * hgt[:, None]] + [C_ + Nn * (hgt * .55)[:, None] + (a1 * np.cos(t) + a2 * np.sin(t)) * (Rr * .85)[:, None] for t in np.arange(4) * np.pi / 2]
    for ax in range(3):
        for sg in (0, 1):
            for qu in range(4):
                bit = (ax * 2 + sg) * 4 + qu; seen = np.zeros(len(rows), bool)
                for u, v in ((.12, .12), (.5, .2), (.2, .5), (.85, .4), (.4, .85), (.8, .8)):
                    D_ = np.zeros(3); D_[ax] = 1 - 2 * sg; D_[(ax + 1) % 3] = u * (1 - 2 * (qu & 1)); D_[(ax + 2) % 3] = v * (1 - 2 * (qu >> 1)); D_ /= np.linalg.norm(D_)
                    if D_[2] < -.75: seen[:] = True; break      # straight up from under the reef: nobody looks from there, and the sand hides nothing worth a test
                    for T_ in tips_:
                        j = np.nonzero(~seen)[0]
                        if len(j): seen[j] = hit(T_[j], np.tile(D_, (len(j), 1))) > SEE
                occ |= seen.astype(int) << bit
    for r, b_ in zip(rows, occ): r.append(int(b_))
    D = 2 * np.array(R); cl = ((0, .12), (.12, .25), (.25, .5), (.5, 1), (1, 9)); W = P[living]; cov = np.zeros(len(W), bool); wt = __import__("scipy.spatial", fromlist=["cKDTree"]).cKDTree(W)
    for p, r_ in zip(X, R): cov[wt.query_ball_point(p, r_ * .8)] = True
    core = dist < o["thin_from"]; cc = np.hypot(np.array(X)[:, 0] - o["cx"], np.array(X)[:, 1] - o["cy"]) < o["thin_from"]; ca = (core & living).sum() / N * A.sum()
    rep = {"islands_led": "%d of %d" % (len(led), len({ip[j] for j in lead})), "families": len(fam), "colonies": len(rows), "of_families": n1, "core_m2": round(float(ca)), "core_per_m2": round(float(cc.sum() / ca), 1), "core_by_width": {"%g-%g" % c: round(float(((D >= c[0]) & (D < c[1]) & cc).sum() / ca), 2) for c in cl}, "core_bare": round(float(1 - cov[core[living]].mean()), 3), "bare": round(float(1 - cov.mean()), 3), "tones": {t: round(float(sum((DRAW * r[7]) ** 2 for r in rows if r[13] == i + 1) / sum((DRAW * r[7]) ** 2 for r in rows)), 2) for i, t in enumerate(TONES)}, "kinds": {k: sum(r[0] == k for r in rows) for k in names}}
    print(json.dumps(rep)); cells = {}
    for r in rows: cells.setdefault("%d,%d" % (np.floor(r[1] / d["cell"]), np.floor(-r[2] / d["cell"])), []).append(r)
    if o["area"]: crumbs(cells, o["crumb"])
    json.dump({"format": "reef-cells/1", "preset": "garden", "frame": "x = godot x, y = -godot z, z = godot y - surface_y", "surface_y": d["surface_y"], "cell": d["cell"], "grower": "tools/reef/garden_reef.py 0.1.0", "options": o, "report": rep, "fields": ["k", "x", "y", "z", "nx", "ny", "nz", "r", "val", "desat", "R", "G", "B", "tone", "light", "seen from"], "cells": cells}, open(out, "w"))

if __name__ == "__main__": main(*sys.argv[1:4], **{k: v if k in ("skip", "gate", "keep", "sun", "onto", "want", "view", "marks") else float(v) for k, v in (a.split("=") for a in sys.argv[4:])})
