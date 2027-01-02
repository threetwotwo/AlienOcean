"""What is sewn on her suit as a piece of its own, made anew and clean (2 Jan 2027): the round badge on her left sleeve and the blue cord on both cuffs.
The badge: the film model's plate had been thinned to an outline with ten corners, and its picture was 60 dots wide, so its edges looked like fur. Now it is a true circle measured ALONG the sleeve, with a round cord about it, and its picture is drawn by form. It lies on the cloth below it, hangs on that cloth's joints and is as loose as that.
The cuffs' cord: a five-sided tube sunk to its middle in the white ring, so each corner of the ring made it wider or narrower. Now it lies ON the ring and is as wide all the way round.
Her shoulder straps: when shoulder.py gave the cloth round each armhole a share of the arm's joints (28 Dec), the straps on it kept the trunk's alone. Reaching forward she pushed the cloth up over them and they had a gap of a hand's breadth. Now they ride on the cloth below them.
  python trims.py GAME/girl.glb GAME/girl_suit_fine_color.png GAME/girl_suit_fine_relief.png OUT_DIR       (45 s, once, after make.py and sunk.py)"""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import binary_dilation, distance_transform_edt as edt, gaussian_filter
from scipy.sparse import csr_matrix, diags
from scipy.sparse.linalg import splu
from scipy.spatial import cKDTree
from arm_bones import named, turned
from bodyfile import Body, pieces
Image.MAX_IMAGE_PIXELS = None
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1)); nz = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)
lin = lambda c: np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4); srgb = lambda c: np.where(c <= .0031308, c * 12.92, 1.055 * np.maximum(c, 1e-9) ** (1 / 2.4) - .055)
CRM, CORD, SEA, SUN = (lin(np.array(c)) for c in ((.965, .925, .83), (.13, .31, .35), (.25, .595, .64), (.965, .675, .085)))
R, FINE = 35., 5.      # mm: how far its edge lies from its middle; dots of the sheet to the mm
RING = (1.03, 1., .982, .955, .925, .90, .87, .80, .62, .36)      # places from the edge to the middle
CORD_W = 2.1      # mm: half the cord
def high(r):      # mm above the cloth, r mm from the middle: it goes under at its edge, the cord stands up round, the felt inside lies a little lower
    e = R - r; return np.where(e < 2 * CORD_W, np.sqrt(np.clip(1 - ((e - CORD_W) / (CORD_W * 1.12)) ** 2, 0, 1)) * 2.3 + .2, 1.5) * ss(-1.2, .4, e) - .8 * ss(.5, -1.2, e)

def cloth(b, pr):
    P, N, I = b.get(pr, "POSITION").astype(float), b.get(pr, "NORMAL").astype(float), b.tris(pr); key, c = pieces(P, I); n = np.bincount(c); pick = [l for l in np.unique(c[(P[:, 0] < -.2) & (P[:, 1] > 1.05) & (P[:, 1] < 1.2)]) if 20 < n[l] < 900]; assert len(pick) == 1, "which piece is the badge?"
    return P, N, I, c == pick[0], c == np.bincount(c).argmax()
def swap(b, pr, old, new, F):      # the points `old` and their triangles go, the new piece comes in their place
    I = b.tris(pr); keep = ~old; re = np.cumsum(keep) - 1; base = keep.sum(); I2 = np.concatenate([re[I[keep[I].all(1)]], F + base])
    for q in pr["attributes"]: D = b.get(pr, q); v = new[q]; b.put(pr, q, np.concatenate([D[keep], (np.round(v) if D.dtype.kind != "f" else v).astype(D.dtype)]))
    big = b.get(pr, "POSITION").shape[0] > 65535; b.data[pr["indices"]] = I2.reshape(-1, 1).astype(np.uint32 if big else np.uint16); a = b.j["accessors"][pr["indices"]]; a["count"] = I2.size; a["componentType"] = 5125 if big else 5123
def facing(P, N, I): t = I[:4000]; return np.sign((np.cross(P[t[:, 1]] - P[t[:, 0]], P[t[:, 2]] - P[t[:, 0]]) * N[t[:, 0]]).sum(1).mean())      # which way round its triangles go
def cuffs(b, name, seg, spot, sheet, W=2.3):      # W: half the cord, mm; spot: a place of its colour on the sheet
    for sd in (-1, 1):
        pr = b.prim(name); P, N, I, uv, C = (b.get(pr, "POSITION").astype(float), b.get(pr, "NORMAL").astype(float), b.tris(pr), b.get(pr, "TEXCOORD_0"), b.get(pr, "COLOR_0")); key, c = pieces(P, I); q = (P[:, 0] * sd > .28) & (P[:, 1] > .84) & (P[:, 1] < .97); dye = sheet[(np.clip(uv[:, 1], 0, .9999) * 4096).astype(int), (np.clip(uv[:, 0], 0, .9999) * 4096).astype(int)].astype(float); L = [l for l in np.unique(c[q]) if (c == l).sum() < 900]
        ring = [l for l in L if C[c == l][:, 0].min() > 200]; cord = [l for l in L if C[c == l][:, 0].max() < 50 and np.median(dye[c == l][:, 0]) < 60]; assert len(ring) == len(cord) == 1, (name, sd, ring, cord); X = P[c == ring[0]]; old = c == cord[0]; o = X.mean(0); e = np.linalg.svd(X - o, full_matrices=False)[2]; e[2] *= np.sign(np.linalg.det(e)); Y = (X - o) @ e.T * 1000; a = np.arctan2(Y[:, 1], Y[:, 0]); r = np.hypot(Y[:, 0], Y[:, 1])
        basis = lambda a: np.stack([np.ones_like(a), np.cos(a), np.sin(a), np.cos(2 * a), np.sin(2 * a), np.cos(3 * a), np.sin(3 * a)], -1); ends = np.array([(aa, r[k].min(), r[k].max(), np.ptp(Y[k, 2]) / 2, (Y[k, 2].min() + Y[k, 2].max()) / 2) for aa in np.linspace(-np.pi, np.pi, 24, endpoint=False) for k in [np.abs((a - aa + np.pi) % (2 * np.pi) - np.pi) < .2] if k.sum() > 7]); fit = lambda v: basis(t) @ np.linalg.lstsq(basis(ends[:, 0]), v, rcond=None)[0]; t = np.arange(seg) * 2 * np.pi / seg
        out, mid = fit(ends[:, 2]), fit(ends[:, 4]); s = np.linspace(-.62, .62, 7 if seg > 30 else 4) * np.pi; rr = out[:, None] + .35 + W * np.cos(s) ; zz = mid[:, None] + W * np.sin(s); rad = np.stack([np.cos(t), np.sin(t)], 1); V = np.stack([rr * rad[:, :1], rr * rad[:, 1:], zz], -1).reshape(-1, 3); n = np.stack([np.cos(s)[None] * rad[:, :1], np.cos(s)[None] * rad[:, 1:], np.broadcast_to(np.sin(s), rr.shape)], -1).reshape(-1, 3); m = len(s); k = np.arange(seg)[:, None] * m + np.arange(m - 1)[None]; k2 = (np.arange(seg)[:, None] + 1) % seg * m + np.arange(m - 1)[None]; F = np.concatenate([np.stack([k, k2, k2 + 1], -1).reshape(-1, 3), np.stack([k, k2 + 1, k + 1], -1).reshape(-1, 3)]); V, n = o + V @ e / 1000, n @ e
        if facing(V, n, F) != facing(P, N, I): F = F[:, ::-1]
        near = np.nonzero(old)[0][cKDTree(P[old]).query(V)[1]]; new = {q_: b.get(pr, q_)[near].astype(float) for q_ in pr["attributes"]}; tt = np.repeat(np.stack([-np.sin(t), np.cos(t), 0 * t], 1) @ e, m, 0); new["POSITION"], new["NORMAL"], new["TANGENT"] = V, n, np.c_[tt, np.ones(len(V))]; new["TEXCOORD_0"][:] = spot; print(name, "cuff", "left" if sd < 0 else "right", len(F), "triangles for", old[I].all(1).sum(), "; the ring is %.1f to %.1f mm wide" % (out.min(), out.max())); swap(b, pr, old, new, F)
def straps(b, name, poses, reach=.026):
    pr = b.prim(name); P, N, I, J, W = (b.get(pr, "POSITION").astype(float), b.get(pr, "NORMAL").astype(float), b.tris(pr), b.get(pr, "JOINTS_0"), b.get(pr, "WEIGHTS_0")); full = 1. if W.dtype.kind == "f" else np.iinfo(W.dtype).max; key, c = pieces(P, I); suit = c == np.bincount(c).argmax(); w = np.array([(i, j, 6 - i - j) for i in range(7) for j in range(7 - i)]) / 6; D = np.zeros((len(P), len(b.names))); np.add.at(D, (np.repeat(np.arange(len(P)), 4), J.ravel()), W.ravel() / full); was = D.copy(); way = facing(P, N, I)
    def four(E): o = np.argsort(-E, 1)[:, :4]; v = np.maximum(np.take_along_axis(E, o, 1) - np.sort(E, 1)[:, -5:-4], 0); v /= v.sum(1)[:, None]; r = np.zeros_like(E); np.put_along_axis(r, o, v, 1); return r      # the fifth joint fades out before it is dropped
    L = {sd: np.nonzero(c == [l for l in np.unique(c[(P[:, 0] * sd > .05) & (P[:, 0] * sd < .125) & (P[:, 1] > 1.20)]) if (lambda q: q[:, 0].min() * q[:, 0].max() > 0 and np.ptp(q[:, 1]) > .25)(P[c == l])][0])[0] for sd in (-1, 1)}; rest = cKDTree(P[~suit & ~np.isin(np.arange(len(P)), np.concatenate(list(L.values())))])
    T = I[suit[I].all(1)]; kt = key[T]; E_ = np.concatenate([kt[:, [0, 1]], kt[:, [1, 2]], kt[:, [2, 0]]]); first = np.unique(key, return_index=True)[1]; m = len(first); V = P[first]; l_ = 1 / np.maximum(np.linalg.norm(V[E_[:, 0]] - V[E_[:, 1]], axis=1), 5e-4); g = csr_matrix((np.r_[l_, l_], (np.r_[E_[:, 0], E_[:, 1]], np.r_[E_[:, 1], E_[:, 0]])), (m, m)); Lp = (diags(np.asarray(g.sum(1)).ravel()) - g).tocsr(); on = np.zeros(m, bool); on[kt.ravel()] = True; F0 = D[first]; S = None
    for sd, a in L.items():      # the cloth under the strap and beside it: one even slope from the trunk to the sleeve, where it had a step
        d = cKDTree(P[a]).query(V)[0]; f = np.nonzero(on & (d < reach) & (V[:, 1] > 1.0) & (rest.query(V)[0] > .006))[0]; o = np.ones(m, bool); o[f] = False; F0[f] = splu(Lp[f][:, f].tocsc()).solve(-(Lp[f][:, o] @ F0[o])); F0[f] = four(np.maximum(F0[f], 0)); print(name, len(f), "points of cloth round the strap")
    D[suit] = F0[key[suit]]; T = T[P[T][:, :, 1].max(1) > .9]; S = (w @ P[T]).reshape(-1, 3)
    for sd, a in L.items():      # and the strap hangs on what lies under it
        Q = P[a]; d, i = cKDTree(S).query(Q, k=12); i = np.where(np.abs(d - d[:, :1]) < .004, i, i[:, :1]); E = (w[i % len(w)][..., None] * D[T[i // len(w)]]).sum(2).mean(1); E = np.stack([E[q].mean(0) for q in cKDTree(Q).query_ball_point(Q, .007)]); k = ss(.99, 1.06, Q[:, 1])[:, None]; D[a] = four(D[a] * (1 - k) + E * k)
        names, M = poses; at_ = [b.names.index(q) for q in names]; skin = lambda Q, D_: np.einsum("nj,jba,nb->na", D_[:, at_], m_[:, :3], Q) + D_[:, at_] @ m_[:, 3]; s = a[((N[a] * nz(Q - S[i[:, 0]])).sum(1) > .3) & (Q[:, 1] > 1.0)]; q = T[(np.linalg.norm(P[T].mean(1) - Q.mean(0), axis=1) < .3)]; v_ = np.unique(q); s2 = I[np.isin(I, a).all(1)]; res = []
        for m_ in M:      # how much of its upper side lies under cloth, in fourteen arm positions: cloth within 5 mm of the line straight out of it
            for D_ in (was, D):
                Z = np.zeros_like(P); Z[v_] = skin(P[v_], D_[v_]); Z[a] = skin(P[a], D_[a]); n = np.zeros_like(P); fn = np.cross(Z[s2[:, 1]] - Z[s2[:, 0]], Z[s2[:, 2]] - Z[s2[:, 0]]) * way; [np.add.at(n, s2[:, k_], fn) for k_ in range(3)]; n = nz(n); H = (w @ Z[q]).reshape(-1, 3); near = cKDTree(H).query_ball_point(Z[s] + n[s] * .012, .0125); over = np.array([max([0.] + [((H[x] - Z[u]) @ n[u])[np.linalg.norm(np.cross(H[x] - Z[u], n[u]), axis=1) < .004].max(initial=0.)]) if len(x) else 0. for u, x in zip(s, near)]); res.append(((over > .0005).mean() * 100, over.max() * 1000))
        res = np.array(res).reshape(-1, 2, 2); print(name, "strap", "left" if sd < 0 else "right", "under cloth, of its upper side: %s %% in each arm position, was %s" % (res[:, 1, 0].round().astype(int).tolist(), res[:, 0, 0].round().astype(int).tolist()), "up to %.0f mm, was %.0f" % (res[:, 1, 1].max(), res[:, 0, 1].max()))
    o = np.argsort(-D, 1)[:, :4]; v = np.take_along_axis(D, o, 1); ch = np.abs(D - was).max(1) > 1e-6; v = v / v.sum(1)[:, None] * full
    if W.dtype.kind != "f": v = np.round(v); v[:, 0] += full - v.sum(1)
    J, W = J.copy(), W.copy(); J[ch], W[ch] = o[ch].astype(J.dtype), v[ch].astype(W.dtype); b.put(pr, "JOINTS_0", J); b.put(pr, "WEIGHTS_0", W)
def sewn(b, name, rings, seg, place, uv0, way):
    """place: where the badge sits (middle, way out of the cloth, up), from the fine body; uv0: its middle on the sheet"""
    pr = b.prim(name); P, N, I, old, suit = cloth(b, pr); o, d, up = place; x = nz(np.cross(up, d)); y = np.cross(d, x); q = (P - o) * 1000; h = np.stack([q @ x, q @ y, q @ d], 1); T = I[suit[I].all(1)]; T = T[(np.hypot(h[T][:, :, 0], h[T][:, :, 1]) < 62).any(1) & ((N[T] @ d).mean(1) > .05) & (np.abs(h[T][:, :, 2]) < 45).all(1)]
    w = np.array([(i, j, 8 - i - j) for i in range(9) for j in range(9 - i)]) / 8; D = (w @ h[T]).reshape(-1, 3); g = np.arange(-60, 61.); gx, gy = np.meshgrid(g, g); k = np.round(D[:, :2] + 60).astype(int); ok = ((k >= 0) & (k <= 120)).all(1); Z = np.full((121, 121), -1e3); np.maximum.at(Z, (k[ok][:, 1], k[ok][:, 0]), D[ok][:, 2]); raw = Z.copy(); i = edt(Z < -900, return_distances=False, return_indices=True); Z = Z[i[0], i[1]]; Z = gaussian_filter(np.maximum(Z, gaussian_filter(Z, 3.)), 3.5)
    from scipy.ndimage import map_coordinates as mc; zc = lambda u, v: mc(Z, [v + 60, u + 60], order=3, mode="nearest")
    a = np.arange(seg) * 2 * np.pi / seg; s = np.linspace(0, 48, 241); U, V = np.cos(a)[:, None] * s, np.sin(a)[:, None] * s; zz = zc(U, V); L = np.c_[np.zeros(seg), np.cumsum(np.hypot(np.diff(zz, axis=1), s[1]), 1)]      # the way along the cloth, out from the middle
    flat, pts = [(0., 0.)], [(0., 0., zc(np.zeros(1), np.zeros(1))[0] + high(0.))]
    nc = lambda u, v: nz(np.stack([-(zc(u + .5, v) - zc(u - .5, v)), -(zc(u, v + .5) - zc(u, v - .5)), np.ones_like(u)], -1))
    for r in rings[::-1]: t = np.array([np.interp(r * R, L[j], s) for j in range(seg)]); u, v = np.cos(a) * t, np.sin(a) * t; n_ = nc(u, v); q_ = np.stack([u, v, zc(u, v)], 1) + n_ * np.asarray(high(r * R))[..., None]; pts += q_.tolist(); flat += np.stack([np.cos(a), np.sin(a)], 1).__mul__(r * R).tolist()
    pts, flat = np.array(pts), np.array(flat); F = [[0, 1 + j, 1 + (j + 1) % seg] for j in range(seg)]
    for k in range(len(rings) - 1):
        A, B = 1 + k * seg, 1 + (k + 1) * seg
        for j in range(seg): j2 = (j + 1) % seg; F += [[A + j, B + j, B + j2], [A + j, B + j2, A + j2]]
    F = np.array(F); far = F[(np.hypot(*flat[F].transpose(2, 0, 1)) < R * .99).all(1)]; w3 = np.array([(i, j, 6 - i - j) for i in range(7) for j in range(7 - i)]) / 6; low = 0
    for _ in range(40):      # nowhere may a corner of the cloth below look through it: where one does, the badge's own corners round it rise
        q_ = w3 @ pts[far]; c_ = np.round(q_[..., :2] + 60).astype(int); need = raw[c_[..., 1], c_[..., 0]] + .7 - q_[..., 2]; low = max(low, need.max()); up_ = np.zeros(len(pts)); np.maximum.at(up_, far.ravel(), np.repeat(np.maximum(need.max(1), 0), 3)); pts[:, 2] += .5 * up_
        if need.max() < .05: break
    print(name, "badge: the cloth stood up to %.1f mm through it, now %.1f" % (low - .7, need.max() - .7))
    W = o + (pts[:, :1] * x + pts[:, 1:2] * y + pts[:, 2:] * d) / 1000; fn = np.cross(W[F[:, 1]] - W[F[:, 0]], W[F[:, 2]] - W[F[:, 0]]); n = np.zeros_like(W); [np.add.at(n, F[:, k], fn) for k in range(3)]; n = nz(n)
    if (n @ d).mean() < 0: F = F[:, ::-1]; n = -n
    if facing(P, N, I) < 0: F = F[:, ::-1]
    t = (W[1 + seg * (len(rings) - 1)] - W[0]); t = np.repeat(t[None], len(W), 0); t = nz(t - n * (t * n).sum(1)[:, None]); uv = uv0 + np.stack([flat[:, 0], flat[:, 1] * way], 1) * FINE / 4096
    # what it hangs on: the cloth under each point, shared out over that triangle's corners
    C = h[T][:, :, :2]; e0, e1 = C[:, 1] - C[:, 0], C[:, 2] - C[:, 0]; den = e0[:, 0] * e1[:, 1] - e0[:, 1] * e1[:, 0]; J, Wt = b.get(pr, "JOINTS_0"), b.get(pr, "WEIGHTS_0"); full = 1. if Wt.dtype.kind == "f" else np.iinfo(Wt.dtype).max; row = []
    for m_ in pts:
        r = m_[:2] - C[:, 0]; l1 = (r[:, 0] * e1[:, 1] - r[:, 1] * e1[:, 0]) / np.where(np.abs(den) < 1e-6, 1e9, den); l2 = (e0[:, 0] * r[:, 1] - e0[:, 1] * r[:, 0]) / np.where(np.abs(den) < 1e-6, 1e9, den); l = np.stack([1 - l1 - l2, l1, l2], 1); inside = l.min(1); z = (l * h[T][:, :, 2]).sum(1); k = np.where(inside > -1e-3, z, -1e3 + inside).argmax(); l = np.clip(l[k], 0, 1); row.append((T[k], l / l.sum()))
    new = {}
    for q_ in pr["attributes"]:
        D_ = b.get(pr, q_).astype(float); new[q_] = np.array([(D_[v] * l[:, None]).sum(0) for v, l in row])
    new["POSITION"], new["NORMAL"], new["TEXCOORD_0"], new["TANGENT"] = W, n, uv, np.c_[t, np.ones(len(W))]; new["COLOR_0"][:, :3] = 0
    for i, (v, l) in enumerate(row):
        s_ = {}
        for a_, b_ in zip(v, l):
            for j, w_ in zip(J[a_].tolist(), Wt[a_].tolist()): s_[j] = s_.get(j, 0) + w_ * b_
        s_ = sorted(s_.items(), key=lambda q_: -q_[1])[:4]; s_ += [(0, 0.)] * (4 - len(s_)); w_ = [q_[1] / sum(q_[1] for q_ in s_) * full for q_ in s_]
        if Wt.dtype.kind != "f": w_ = [int(round(q_)) for q_ in w_]; w_[0] += int(full) - sum(w_)
        new["JOINTS_0"][i], new["WEIGHTS_0"][i] = [q_[0] for q_ in s_], w_
    swap(b, pr, old, new, F)
    print(name, "badge: %d triangles for %d, its edge %.1f to %.1f mm from the middle as seen from outside" % (len(F), old[I].all(1).sum(), np.hypot(pts[-seg:, 0], pts[-seg:, 1]).min(), np.hypot(pts[-seg:, 0], pts[-seg:, 1]).max()))
def picture(k=4):      # its colour and its slopes on the sheet, drawn k times finer
    H = int(2 * (R + 3) * FINE) // 2 * 2; g = (np.arange(H * k) + .5) / (FINE * k) - H / FINE / 2; x, y = np.meshgrid(g, g); r = np.hypot(x, y); soft = lambda d: np.clip(.5 - d * FINE, 0, 1)      # a dot wide
    sea = y - (-4.2 - .60 * x - 3.6 * np.sin((x + 1.5) / 7.6)); inner = R - 2 * CORD_W; sea = np.maximum(sea, r - (inner - 2.6)) ; sea = np.maximum(sea, 0) + np.minimum(sea, 0); sun = np.hypot(x - 2.2, y - 9.5) - 5.8; C = np.ones((H * k, H * k, 3)) * CRM
    for d, c in ((sea, SEA), (sun, SUN), (inner - r, CORD)): m = soft(d)[..., None]; C = C * (1 - m) + c * m
    C *= (1 - .20 * np.exp(-((r - inner) / 1.1) ** 2) * (r < inner))[..., None]; h = .35 * ss(.9, -.9, sea) + .35 * ss(.9, -.9, sun)      # two pieces of felt, sewn on
    gy, gx = np.gradient(h, 1 / (FINE * k)); S = nz(np.stack([-gx, -gy, np.ones_like(gx)], 2)); mean = lambda F: F.reshape(H, k, H, k, 3).mean((1, 3)); return (srgb(mean(C)) * 255 + .5).astype(np.uint8), ((nz(mean(S)) * .5 + .5) * 255 + .5).astype(np.uint8), H

if __name__ == "__main__":
    src, col, rel, out = sys.argv[1:5]; b = Body(src); pr = b.prim("girl_suit_LOD0"); P, N, I, old, suit = cloth(b, pr); uv = b.get(pr, "TEXCOORD_0").astype(float); T = b.get(pr, "TANGENT").astype(float)
    A, B, C = (P[I[:, k]] for k in range(3)); a, q, d = (uv[I[:, k]] for k in range(3)); den = (q - a)[:, 0] * (d - a)[:, 1] - (d - a)[:, 0] * (q - a)[:, 1]; k = np.abs(den) > 1e-9; dv = ((C - A) * (q - a)[:, :1] - (B - A) * (d - a)[:, :1])[k] / den[k, None]; t = T[I[k, 0]]; way = np.sign(np.median((dv * np.cross(N[I[k, 0]], t[:, :3])).sum(1) * t[:, 3]))      # which way down the sheet is, against n x t
    f = old[I].all(1); mid = P[I[f]].mean(1); ar = np.linalg.norm(np.cross(B - A, C - A), axis=1)[f]; o = (mid * ar[:, None]).sum(0) / ar.sum(); near = suit & (np.linalg.norm(P - o, axis=1) < .03); d = nz(N[near].mean(0)); up = np.array([0, 1., 0]); print("middle", o.round(4), "out", d.round(2), "down the sheet", way)
    im, H = picture()[0::2]; rl = picture()[1]; S = np.asarray(Image.open(col).convert("RGB")).copy(); Rl = np.asarray(Image.open(rel).convert("RGB")).copy(); assert len(S) == 4096
    im_ = Image.new("1", (4096, 4096)); pen = ImageDraw.Draw(im_); [pen.polygon([tuple(v) for v in t_], fill=1, outline=1) for t_ in (uv[I[~f]] * 4096).tolist()]; used = binary_dilation(np.asarray(im_), iterations=8).reshape(512, 8, 512, 8).any((1, 3)); g = -(-(H + 16) // 8); sat = np.pad(np.cumsum(np.cumsum(used, 0), 1), ((1, 0), (1, 0))); yy, xx = np.nonzero((sat[g:, g:] - sat[:-g, g:] - sat[g:, :-g] + sat[:-g, :-g]) == 0); assert len(yy), "no room on the sheet"
    x0, y0 = xx[0] * 8 + 8, yy[0] * 8 + 8; fl = (lambda F: F) if way > 0 else (lambda F: F[::-1])
    rl = rl.copy(); S[y0 - 8:y0 + H + 8, x0 - 8:x0 + H + 8] = (srgb(CORD) * 255 + .5).astype(np.uint8); Rl[y0 - 8:y0 + H + 8, x0 - 8:x0 + H + 8] = (128, 128, 255); S[y0:y0 + H, x0:x0 + H] = fl(im); Rl[y0:y0 + H, x0:x0 + H] = fl(rl)
    uv0 = np.array([x0 + H / 2, y0 + H / 2]) / 4096
    for name, rings, seg in (("girl_suit_LOD0", RING, 56), ("girl_suit_LOD1", (1.01, .94, .84, .5), 20)): sewn(b, name, rings, seg, (o, d, up), uv0, way)
    for name, seg in (("girl_suit_LOD0", 48), ("girl_suit_LOD1", 24)): cuffs(b, name, seg, (np.array([x0, y0]) - 4) / 4096, S)
    z = np.load(os.path.join(os.path.dirname(os.path.abspath(__file__)), "shoulder_poses.npz")); bones = json.load(open(os.path.join(os.path.dirname(src), "girl_bind.json")))["bones"]; was = [str(q) for q in z["names"]]; pose = (was + named("l") + named("r"), np.concatenate([z["M"], turned(z["M"], was, bones)], 1)); [straps(b, q, pose) for q in ("girl_suit_LOD0", "girl_suit_LOD1")]
    b.write(out + "/girl.glb"); Image.fromarray(S).save(out + "/girl_suit_fine_color.png"); Image.fromarray(Rl).save(out + "/girl_suit_fine_relief.png"); print("its place on the sheet", x0, y0, H)
