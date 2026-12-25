"""The First Cave as its locked picture has it (plans/look/dream_dec22/first_cave_pack: the same room's field, grown again finer by the key frames thread), set into the Canyons level: its rock
takes the place of the grey room's (room2), its corals the place of the level's own there, and its sand lies level where the sharks sleep and past the west door.
Usage: first_cave.py <raw folder> <pack: scene.json, sand_heights.npz and mesh/ with every GLB the scene names>, after canyons_level.py, before coral_trees_bake.gd. Needs numpy, scipy, bpy."""
import base64, json, os, sys
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree
HERE = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")); sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import picture_corals as PC
from canyons_level import at_once, raw, skin_down
from ledge_rock import noise3
BLUER = np.array([.73, 1.06, .95])      # x the picture's paint: the eye's own red (a level's "warmth", "neutral") turns its violet stone to magenta in the game
BLOCK = 7.0      # m, one piece
KEEP = {"stone_near": .36, "stone_room": .45}      # the share of the picture's triangles each part keeps
SLEEP = (22.6, 28.1, -22.4, -18.0, -19.45)      # the sharks' bed: x, x, y, y, height
NEAR_BOX = ((19.5, 33.5), (-26.8, -14.0))      # x, y the finer rock covers; past it the stone pales with distance
FILM, FILM_PAINT = .90, np.array([1.04, 1.12, .50])      # how much of it a level top wears, its hue
def aged(v, n, K):      # what time does to bare stone: hollows and joints hold dark growth, worn edges are paler. How hollow: how far the skin round a spot stands before it, over 15 cm and over half a metre. And one paint for the two parts, so that no seam of tone runs through a block
    K = K.copy(); far = np.maximum.reduce([NEAR_BOX[0][0] - v[:, 0], v[:, 0] - NEAR_BOX[0][1], NEAR_BOX[1][0] - v[:, 1], v[:, 1] - NEAR_BOX[1][1]]); far = np.clip((far + .5) / 3.5, 0, 1); far = (far * far * (3 - 2 * far))[:, None]; grey = (K @ [.3, .55, .15])[:, None]; K = K + ((grey + (K - grey) * .6) * 1.4 - K) * far
    beds = noise3(v[:, 0] * .08, v[:, 1] * .08, v[:, 2] + .22 * noise3(*v.T, 2.5, 51), .42, 52); hue = noise3(v[:, 0] * .3, v[:, 1] * .3, v[:, 2], 1.1, 53); K = K * (1 + far * np.clip(.30 * beds, -.45, .45)[:, None]) * (1 + far * hue[:, None] * np.array([.20, -.02, .08]))      # the far walls: bed after bed of its own tone and colour, which still reads through ten metres of haze
    r = np.random.default_rng(3); dark = np.zeros(len(v))
    for size, much in ((.16, 1.0), (.55, .75)):
        some = v[r.permutation(len(v))[:max(int(len(v) / (1 + 14 * (size > .3))), 1)]]; d, i = cKDTree(some).query(v, k=24, distance_upper_bound=size, workers=-1); ok = np.isfinite(d); q = np.where(ok[..., None], some[np.minimum(i, len(some) - 1)] - v[:, None], 0); h = (q * n[:, None]).sum(-1).sum(1) / np.maximum(ok.sum(1), 1) / size; dark += much * h
    hollow = np.clip(dark / .22, 0, 1); edge = np.clip(-dark / .25, 0, 1)
    # light and silt come from above: what faces up wears a pale green film and fine sand, what faces sideways keeps the bare violet stone, with stains of its own in between
    stain = noise3(*v.T, .75, 54); K = K * (1 + (1 - far) * stain[:, None] * np.array([.05, -.03, .0])); up = np.clip((n[:, 2] + .10 * noise3(*v.T, .3, 55) - .42) / .3, 0, 1); up = (up * up * (3 - 2 * up) * (1 - .8 * hollow))[:, None] * FILM; K = K * (1 - up) + (.45 * (K @ [.3, .55, .15])[:, None] + .55 * .45) * FILM_PAINT * up
    return K * (1 - .74 * hollow + .10 * edge)[:, None] * (1 - hollow[:, None] * np.array([.10, .04, -.06]))

upright = lambda P: np.c_[P[:, 0], -P[:, 2], P[:, 1]].astype(float)      # a GLB's axes -> x east, y north, z up

def main():
    RAW, PACK = sys.argv[1:3]; F_ = os.path.join(HERE, "sandboxes", "canyons", "profile.json"); P = json.load(open(F_)); g = P["ground"]; gf = os.path.join(HERE, "sandboxes", "canyons", "ground.b64")
    G = np.frombuffer(base64.b64decode(open(gf).read()), "<i2").reshape(g["ny"], g["nx"]) / 100.0; W = np.load(os.path.join(RAW, "walls.npz")); old = cKDTree(W["v"])
    # ---- the sand: the picture's heights (without its ripples: the sand's skin has them), where the picture has open floor
    s = np.load(os.path.join(PACK, "sand_heights.npz")); hx, hy = s["x"], s["y"]; Z = gaussian_filter(s["z"], .5 / (hx[1] - hx[0])); gx, gy = np.meshgrid(np.arange(g["nx"]) + g["x0"], np.arange(g["ny"]) + g["y0"]); inside = (gx > hx[0] + 1) & (gx < hx[-1] - 1) & (gy > hy[0] + 1) & (gy < hy[-1] - 1)
    new = map_coordinates(Z, [(gx - hx[0]) / (hx[1] - hx[0]), (gy - hy[0]) / (hy[1] - hy[0])], order=1, mode="nearest"); G = np.where(inside, np.where(new < G + 1.0, new, G), G); ground = lambda x, y: map_coordinates(G, [np.asarray(y) - g["y0"], np.asarray(x) - g["x0"]], order=1, mode="nearest")
    # ---- the rock, thinned, cut in pieces, with the light of the sky the level worked out there
    def body(n):
        V, N, K, T = PC.glb(os.path.join(PACK, "mesh", n + ".glb")); V, N = upright(V), upright(N); one, inv = np.unique(np.round(V, 4), axis=0, return_index=True, return_inverse=True)[1:]; v, t = V[one], inv.ravel()[T]; t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]
        m = v[t].mean(1); t = t[m[:, 2] > ground(m[:, 0], m[:, 1]) - .5]; use, r = np.unique(t, return_inverse=True); v, t = skin_down(v[use], r.reshape(-1, 3), KEEP[n]); near = cKDTree(V).query(v, k=3)[1]; nn = N[near].mean(1); nn /= np.linalg.norm(nn, axis=1, keepdims=True) + 1e-9
        f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); t = t if (f * nn[t].mean(1)).sum() > 0 else t[:, ::-1]; dd, i = old.query(v, k=4); w = 1 / (dd + .1) ** 2; sky = (W["sky"][i] * w).sum(1) / w.sum(1)
        d = (lambda q: q * q * (3 - 2 * q))(np.clip(1 - (v[:, 2] - ground(v[:, 0], v[:, 1]) + .22 * noise3(*v.T, 1.4, 21)) / .5, 0, 1))[:, None] * .8; C = np.c_[aged(v, nn, K[near].mean(1) * BLUER) * (1 - d) + np.array([.55, .49, .41]) * d, sky]; m = v[t].mean(1); key = np.floor(m[:, 0] / BLOCK).astype(int) * 100 + np.floor(m[:, 1] / BLOCK).astype(int); names = []
        for i, k in enumerate(np.unique(key)):
            use, r = np.unique(t[key == k], return_inverse=True); r = r.reshape(-1, 3); a, b = v[use], nn[use]
            if len(r) < 40: continue
            nm = "cave%s_%02d" % (n[6], i); raw(os.path.join(RAW, nm + ".raw"), a, b, C[use], r); names.append(nm); vc, tc = skin_down(a, r, .16); raw(os.path.join(RAW, nm + "_col.raw"), vc, np.zeros_like(vc), np.zeros_like(vc), tc)
            nc = b[cKDTree(a).query(vc)[1]]; raw(os.path.join(RAW, nm + "_shade.raw"), vc - nc * .12, nc, np.zeros_like(vc), tc)
        return names, v, nn, sky, len(t)
    for f in os.listdir(RAW):
        if f.startswith(("caven", "caver")): os.remove(os.path.join(RAW, f))
    import shutil; [shutil.rmtree(os.path.join(RAW, q), ignore_errors=True) for q in ("bare",)]; [os.remove(os.path.join(RAW, "uncut", f)) for f in (os.listdir(os.path.join(RAW, "uncut")) if os.path.isdir(os.path.join(RAW, "uncut")) else []) if f.startswith("cave")]      # copies of the stone that is replaced here
    got = at_once(body, list(KEEP)); v, N, sky = [np.concatenate([q[i] for q in got]) for i in (1, 2, 3)]; rock = cKDTree(v); print({k: (len(q[0]), q[4]) for k, q in zip(KEEP, got)}, "pieces, triangles")
    # ---- the corals: the level's own go where the picture's stand
    light = lambda q: .45 + .55 * sky[rock.query(q, k=5)[1]].mean(1); at = np.array([q[1] for q in P["forest"]["life"]]); lo, hi = np.array([q for q in v]).min(0), v.max(0); home = (at > lo).all(1) & (at < hi).all(1) & (rock.query(at)[0] < .8)
    mine = PC.rows(PACK, lambda p: p, light, eye=None, rose=.9, ROOM=.42, NEAR=.2, YOUNG=6); mine = [q for q in mine if "soft" not in q[0] or rock.query(q[1])[0] < .12 * max(q[3], 1)]; keep = [q for q, h in zip(P["forest"]["life"], home) if not h]; P["forest"]["life"] = keep + mine; print(home.sum(), "corals of the level's own out,", len(mine), "of the picture's in")      # (a soft coral far from any stone stood in the picture on stone that lies under the level's sand)
    kit = json.load(open(os.path.join(RAW, "picture_kit.json"))); PC.kit(PACK, RAW, skin_down, at_once); more = json.load(open(os.path.join(RAW, "picture_kit.json"))); json.dump({**kit, **more}, open(os.path.join(RAW, "picture_kit.json"), "w"))
    P["ledges"]["parts"] = [q for q in P["ledges"]["parts"] if not q.startswith(("room2_", "cave"))] + got[0][0] + got[1][0]; open(gf, "w").write(base64.b64encode(np.round(G * 100).astype("<i2").tobytes()).decode()); json.dump(P, open(F_, "w"), separators=(",", ":"))

if __name__ == "__main__": main()
