"""The corals of the locked giant ray picture for the game's Canyons: every colony where the picture has it (plans/look/dream_dec22/canyons_pack, written by its pack.py). Fans, tables and staghorns
are the hero corals' own game pieces, which are the picture's with their far levels; the small kinds are the picture's meshes thinned here. Used by canyons_level.py. Needs numpy, bpy."""
import json, os, struct, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import coral_parts
S_ = "assets/world/lagoon_keyframe/style_nemo/"
HERO = {"hfan_orange_0": "kf_fan_a_orange_v208", "hfan_rose_0": "kf_fan_a_rose_v208", "hfan_violet_0": "kf_fan_b_violet_v208", "htable_ember_0": "kf_table_a_ember_v203", "htable_lilac_0": "kf_table_b_lilac_v209", "htable_teal_0": "kf_table_b_teal_v203",
    "staghorn_gold_0": "kf_staghorn_a_gold_v214", "staghorn_green_0": "kf_staghorn_c_green_v214", "staghorn_rose_0": "kf_staghorn_c_rose_v214", "staghorn_violet_0": "kf_staghorn_b_violet_v202",
    "thicket_cream_0": "kf_thicket_d_cream_v214", "thicket_cream_1": "kf_thicket_e_cream_v214", "thicket_lilac_0": "kf_thicket_d_lilac_v214", "thicket_lilac_1": "kf_thicket_e_lilac_v214"}
# Colonies of their own, worn and with softer tips (the big corals thread, 24 Dec), take turns in each kind's places: one colony repeated a hundred times read as plastic tubes with white ends.
WORN = {"staghorn_gold_0": ["kf_staghorn_a%d_gold_v218" % i for i in (1, 2, 3)], "staghorn_rose_0": ["kf_staghorn_c%d_rose_v220" % i for i in (0, 2, 3)], "staghorn_green_0": ["kf_staghorn_c%d_green_v216" % i for i in (2, 3, 4)],
    "thicket_cream_0": ["kf_thicket_d%d_cream_v216" % i for i in (1, 2)], "thicket_cream_1": ["kf_thicket_e%d_cream_v216" % i for i in (1, 2)], "thicket_lilac_0": ["kf_thicket_d%d_lilac_v218" % i for i in (0, 1, 2)], "thicket_lilac_1": ["kf_thicket_e%d_lilac_v218" % i for i in (0, 1, 2)]}
def worn(life):      # "pic_staghorn_gold_0" becomes "pic_staghorn_gold_0_w2": which colony stands where hangs on the place alone
    for q in life:
        k = WORN.get(q[0][4:]) if q[0].startswith("pic_") else None
        if k: q[0] += "_w%d" % (int(sum(abs(c) for c in q[1]) * 100 + .5) % len(k))
    return life
BIG = {"hfan_orange_0": ("kf_fan_big_orange_v208", 2.09, 2.09), "hfan_rose_0": ("kf_fan_big_rose_v208", 2.09, 2.09), "hfan_violet_0": ("kf_fan_tall_lavender_v214", 3.28, 2.55)}      # the same fan grown tall, for the large ones: how many times as tall, and as wide
TINT = {"thicket_cream_0": [1.02, .74, .66, 1], "thicket_cream_1": [.98, .72, .80, 1], "staghorn_gold_0": [1.12, .98, .72], "hfan_rose_0": [.76, .82, .52], "hfan_violet_0": [.85, .85, .6], "staghorn_rose_0": [1, .92, .62], "softo_1": [.74, 1.42, .5], "softo_2": [.74, 1.42, .5], "soft_1": [.74, 1.12, 1.10], "soft_2": [.74, 1.12, 1.10]}      # x their paint, for places 12 m down and more, where the red is gone and rose and violet turn to neon (softo: ochre, which the eye's red turns to salmon)
FROM = [0, 3, 7, 15, 24]; END = 60.0      # m, for a coral 1 m in size: the makers' own (plans/coral_shapes/hero_dec22/far_levels.json)
OPEN = ((123.1, 22.6, -18.1), (110.8, 12.2, -19.4))      # sea fans stood here into the open water where one floats and looks up at the ray
THIN = (30000, 8000, 2400, 900, 300); THIN_FROM = [0, 4, 9, 18, 32]; PARTS_FROM = [0, 2, 6.5, 14, 27]; GREAT, GREAT_FROM = 1.4, [0, 7, 15, 30, 50]      # no triangle wider than about 4 points of a 1080 screen: at 8,000 for the nearest and 700 from 7 m on, small corals stood there like cut paper

def glb(path):
    b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); bin_ = b[28 + n:]; p = j["meshes"][0]["primitives"][0]; T = {5126: "f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}; W = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}
    def get(i): a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; assert not v.get("byteStride"); d = np.frombuffer(bin_, T[a["componentType"]], a["count"] * W[a["type"]], v.get("byteOffset", 0) + a.get("byteOffset", 0)); d = d.reshape(-1, W[a["type"]]) if W[a["type"]] > 1 else d; return d / float(np.iinfo(d.dtype).max) if a.get("normalized") else d
    return get(p["attributes"]["POSITION"]), get(p["attributes"]["NORMAL"]), get(p["attributes"]["COLOR_0"])[:, :3], get(p["indices"]).reshape(-1, 3).astype("i4")

def thinned(name, pack, raw, skin_down):      # near to far: fewer triangles, the picture's paint and normals read back from the nearest point
    from scipy.spatial import cKDTree
    V, N, K, T = glb(os.path.join(pack, "mesh", name + ".glb")); put = lambda i, v, n, c, t: open(os.path.join(raw, "coral_%s_%d.raw" % (name, i)), "wb").write(struct.pack("<ii", len(v), t.size) + v.astype("<f4").tobytes() + n.astype("<f4").tobytes() + np.c_[c, np.ones(len(v))].astype("<f4").tobytes() + t[:, ::-1].astype("<i4").tobytes()); D = float(np.ptp(V[:, [0, 2]], axis=0).max())
    L = coral_parts.levels(V, N, K, T, skin_down) if coral_parts.made_of_parts(V, T) else [None] * len(THIN)      # balls and arms are drawn anew from what they are: folding them together broke each ball into a crumb (25 Dec)
    _, one, inv = np.unique(np.round(V, 5), axis=0, return_index=True, return_inverse=True); v0, t0 = V[one], inv.ravel()[T]; t0 = t0[(t0[:, 0] != t0[:, 1]) & (t0[:, 1] != t0[:, 2]) & (t0[:, 0] != t0[:, 2])]; tree = cKDTree(V); files = []
    for i, n in enumerate(THIN):
        files.append("coral_%s_%d.raw" % (name, i))
        if L[i]: put(i, *L[i]); continue
        v, t = skin_down(v0, t0, min(n / len(t0), 1)); k = tree.query(v, k=6 if i else 3)[1]; nn = N[k].mean(1); nn /= np.linalg.norm(nn, axis=1, keepdims=True) + 1e-9; put(i, v, nn, K[k].mean(1), t)
    return name, files, D

EYE = (102., 15.2, -17.7)
def rows(pack, to_level, light, eye=EYE, rose=.65, **crowd):      # one line of the level's "life" for each. Every other cream thicket comes as a gold staghorn: so many pale ones side by side read as bleached in the game's clear light
    out = []; box = {}; turn = lambda d: to_level(d) - to_level(np.zeros((1, 3)))
    for p in json.load(open(os.path.join(pack, "scene.json")))["pieces"]:
        if p["group"] != "life": continue
        M = np.array(p["places"], float).reshape(-1, 3, 4); s = np.linalg.norm(M[:, :, 0], axis=1); at = to_level(M[:, :, 3]); up, x = turn(M[:, :, 2] / s[:, None]), turn(M[:, :, 0] / s[:, None]); li = light(at + up * .15)
        for i in range(len(s)):
            near = eye is not None and p["piece"].startswith("tiers") and (s[i] > 2.6 or np.linalg.norm(at[i] - np.array(eye)) < 9)      # stacks of plates right before the camera: the locked picture has branching rose corals there
            big = p["piece"] in BIG and s[i] > 1.6; n = "pic_staghorn_rose_0" if near else "pic_staghorn_gold_0" if i % 2 and p["piece"].startswith("thicket_cream") else "pic_" + p["piece"] + ("_big" if big else ""); r = lambda a, k=2: [round(float(q), k) for q in a]; out.append([n, r(at[i]), r(up[i]), round(float(min(s[i], 1.3) if near else s[i] / (BIG[p["piece"]][1] if big else 1)), 3), 0, round(float(li[i]), 2), r(x[i])])
    for q in out:
        if "hfan_rose" in q[0]: q[5] = round(q[5] * rose, 2)      # the rose fan's paint is made for the garden's shallow light; here it stood out like neon
    return worn(spaced(out, **crowd))

ROOM, NEAR = .75, .3      # of a sea fan's own size: no other large fan stands closer than ROOM; its own young ones (at most YOUNG, none over .6 of its size) crowd round its foot, NEAR apart
YOUNG = 3
def spaced(out, ROOM=ROOM, NEAR=NEAR, YOUNG=YOUNG):      # sea fans in families: one large, a few young ones at its foot, open rock to the next. Hundreds one over the other read as wire, single ones of one size as stickers. No ember plate over 2 m (it stood through the ledge above it)
    fan = [i for i, q in enumerate(out) if "hfan" in q[0]]; size = {i: out[i][3] * (2.55 if out[i][0].endswith("_big") else 1) for i in fan}; at = {i: np.array(out[i][1]) for i in fan}; old, all_, young = [], [], {}
    for i in sorted(fan, key=lambda i: -size[i]):
        if any(np.linalg.norm(at[i] - at[j]) < NEAR * size[j] for j in all_): continue
        by = [j for j in old if np.linalg.norm(at[i] - at[j]) < ROOM * size[j]]
        if by and (size[i] > .6 * size[by[0]] or young[by[0]] >= YOUNG): continue
        all_.append(i)
        if by: young[by[0]] += 1
        else: old.append(i); young[i] = 0
    gone = set(fan) - set(all_); return [q for i, q in enumerate(out) if i not in gone and not (q[0] == "pic_htable_ember_0" and q[3] > 2) and not ("hfan" in q[0] and np.linalg.norm(np.array(OPEN) - q[1], axis=1).min() < 1)]

def feet(life, v, N, light, seed=7):      # what grows round the foot of a large fan: a crust of one or two small kinds, so none stands alone on bare rock like a pin. v, N: the rock's skin
    from scipy.spatial import cKDTree
    r = np.random.default_rng(seed); rock, there = cKDTree(v), cKDTree(np.array([q[1] for q in life])); new = []
    for q in [q for q in life if "hfan" in q[0] and q[3] * (2.55 if q[0].endswith("_big") else 1) > 1.1]:
        at = np.array(q[1]); near = np.array(rock.query_ball_point(at, 1.25)); kinds = r.choice(["bush_rose_0", "bush_teal_1", "moon_sage_1", "brain_ochre_1", "fingers_lilac_1", "bush_rose_1", "bush_teal_0"], 2, replace=False); got = [at]
        if not len(near): continue
        for i in r.permutation(near)[:60]:
            if len(got) > 6: break
            if min(np.linalg.norm(v[i] - g) for g in got) < .3 or there.query(v[i])[0] < .3: continue
            up = N[i] / np.linalg.norm(N[i]); x = np.cross(up, r.normal(size=3)); x /= np.linalg.norm(x); d = np.linalg.norm(v[i] - at); k = lambda a, n=2: [round(float(c), n) for c in a]; got.append(v[i])
            new.append(["pic_" + kinds[int(r.random() < .3)], k(v[i] - up * .02), k(up), round(float(r.uniform(.42, .8) * (1.15 - .4 * d)), 3), 0, round(float(light(v[i][None] + up * .15)[0]), 2), k(x)])
    return life + new

def great(life):      # a soft coral that stands at one and a half to two and a half times its size is looked at from that much farther off as if it were near: it changes to its coarser levels later. Its balls were cut gems at 6 m, round in the Blender picture (25 Dec)
    for q in life:
        if q[0].startswith("pic_soft") and not q[0].endswith("_big") and q[3] > GREAT: q[0] += "_big"
    return life

def rooted(life, v, N, light, inside, seed=11):      # soft corals on a rounded edge: the stone cut the stem off at a slant, like a peg stuck into clay, and its foot came out again lower down as a loose chip. A stem leaves the stone along the stone's own normal and then bends up; its young stand round the place. v, N: the rock's skin
    from scipy.spatial import cKDTree
    r = np.random.default_rng(seed); rock = cKDTree(v); there = cKDTree(np.array([q[1] for q in life])); new, turned, deeper = [], 0, 0; k = lambda a, n=2: [round(float(c), n) for c in a]; one = lambda a: a / np.linalg.norm(a)
    for q in life:
        if "soft" not in q[0] or q[3] < .7 or not inside(np.array(q[1])): continue
        at = np.array(q[1], float); up = one(np.array(q[2], float)); d, i = rock.query(at, k=12)
        if d[0] > .4: continue
        n = one(N[i].mean(0)); face = v[i[0]]
        if up @ n < .8: up = one(up * .85 + n * .3); q[1] = k(face - n * .035 * q[3]); q[2] = k(up); x = np.array(q[6], float); q[6] = k(one(x - up * (x @ up))); turned += 1
        c = np.arange(12) / 6 * np.pi; X = np.array(q[6], float); X = one(X - up * (X @ up)); foot = q[3] * (.058 * (X * np.cos(c)[:, None] + np.cross(X, up) * np.sin(c)[:, None]) - .004 * up)      # its spread foot (coral_parts.py draw_trunk): on a rounded edge it goes in until the stone holds nearly all of it
        for _ in range(8):
            w = np.array(q[1], float) + foot; j = rock.query(w)[1]; out = ((w - v[j]) * N[j]).sum(1)
            if np.sort(out)[-3] < .015: break
            q[1] = k(np.array(q[1]) - n * .02, 3); deeper += 1
        near = np.array(rock.query_ball_point(face, .2 + .13 * q[3])); got = []
        for j in r.permutation(near)[:80]:
            if len(got) >= (4 if q[3] > 1.3 else 2): break
            if np.linalg.norm(v[j] - face) < .06 + .05 * q[3] or N[j][2] < -.35 or any(np.linalg.norm(v[j] - g) < .11 for g in got) or len(there.query_ball_point(v[j], .1)): continue
            u = one(N[j] * .7 + np.array([0, 0, .5])); x = np.cross(u, r.normal(size=3)); x = one(x); got.append(v[j]); new.append([q[0], k(v[j] - N[j] * .015), k(u), round(float(r.uniform(.2, .36) * min(q[3], 1.7) ** .5), 3), 0, round(float(light(v[j][None] + u * .1)[0]), 2), k(x)])
    print(turned, "soft corals turned out of the stone, sunk", deeper, "times 2 cm,", len(new), "young ones at their feet"); return life + new

def kit(pack, raw, skin_down, at_once):
    names = [p["piece"] for p in json.load(open(os.path.join(pack, "scene.json")))["pieces"] if p["group"] == "life"]; o = {}
    for n in names:
        for i, f_ in enumerate(WORN.get(n, [])): o["pic_%s_w%d" % (n, i)] = dict(D=.9, end=END, **{"from": FROM}, files=[S_ + f_ + q + ".glb" for q in ("", "_l1", "_l2", "_l3", "_l4")])
        if n in WORN: continue
        for h, k in ((HERO, ""), (BIG, "_big")):
            if n in h: f_, _, z = h[n] if k else (h[n], 1.0, 1.0); o["pic_" + n + k] = dict(D=.9 * z, end=END * z, **{"from": [a * z for a in FROM]}, files=[S_ + f_ + q + ".glb" for q in ("", "_l1", "_l2", "_l3", "_l4")])
    for n, files, D in at_once(lambda q: thinned(q, pack, raw, skin_down), [n for n in names if n not in HERO]): o["pic_" + n] = dict(D=D, end=END, **{"from": PARTS_FROM if n.startswith("soft") else THIN_FROM}, files=files)
    for n in [n for n in o if n.startswith("pic_soft")]: o[n + "_big"] = dict(o[n], end=END * 2, **{"from": GREAT_FROM})
    for n, e in o.items():
        t = TINT.get(n[4:].split("_w")[0].removesuffix("_big"))
        if t: e["tint"] = t
    json.dump(o, open(os.path.join(raw, "picture_kit.json"), "w"))
