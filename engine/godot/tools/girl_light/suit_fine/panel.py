"""The knitted panel under each arm as a piece of cloth of its own (28 Dec 2026, seen in the garden: its ribs ran in zigzags as soon as an arm reached forward; Gary, on a ring all round the armhole: "Yes, but without the ring").
What was wrong: the panel was drawn on the cloth as it lies in the made pose, crumpled under a hanging arm; there a few texels of the sheet became centimetres of cloth when she reached out. Here it is cut out, laid flat as
it lies on average over all the arm positions of shoulder_poses.npz, and gets a strip of its own on the sheet: round the armhole along the strip, from trunk to sleeve across it. Its ribs are straight lines there.
panels() gives what sheet.py needs: which triangles, their new corners, and for every corner w (across, -1 .. 1), how far round from the lowest point (radians), how fast w and that rise (1/m; the second along the rib's own way) where all this is known (1; elsewhere and on top of the shoulder, where the way round begins anew, 0), and which way a rib runs."""
import numpy as np
from scipy.sparse import csr_matrix, diags
from scipy.sparse.linalg import splu
from arm_bones import named, turned
HALF, FAR = .16, 1.6      # its half breadth on the way from trunk (0) to sleeve (1), whose middle is the seam; and how far round the armhole it goes to each side of the lowest point, in radians
EVEN, LONG = .009, .060      # m over which the way from trunk to sleeve is evened: across the ribs, and along them, so that a rib is one calm line
CALM = .030      # m over which a sewn line that meets the panel is evened
EDGE = 1.30      # the piece reaches so far past the panel's own edge: its furrow and stitches are on it too

unit = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)

def panels(M, I, joints, bones, arm, suit, file):      # arm: how much of each point is sleeve, for both sides; suit: which triangles are the suit's own cloth
    z = np.load(file); names = [str(q) for q in z["names"]]; own = [q for q in joints if q in names]; A = z["M"][:, [names.index(q) for q in own]].astype(float); A = np.concatenate([A, turned(A, own, bones)], 1); own += named("l") + named("r"); A = A[:, [own.index(q) for q in joints]]; made = np.zeros((1,) + A.shape[1:]); made[:, :, :3] = np.eye(3); A = np.concatenate([made, A])
    V, N, J, W = M["POSITION"].astype(float), M["NORMAL"].astype(float), M["JOINTS_0"].astype(int), M["WEIGHTS_0"].astype(float); W = W / W.sum(1)[:, None]; key, first = (lambda q: (q[2].ravel(), q[1]))(np.unique((V * 2e5).round().astype(int), axis=0, return_index=True, return_inverse=True)); out = []
    for side in range(2):
        t = arm[:, side]; tri = np.nonzero(suit & (t[I] > .015).any(1) & (t[I] < .985).any(1))[0]; use = np.unique(key[I[tri]]); at = np.full(len(first), -1); at[use] = np.arange(len(use)); T = at[key[I[tri]]]; good = (T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 2] != T[:, 0]); tri, T = tri[good], T[good]; v = first[use]; n = len(v); t = t[v].astype(float)
        X = np.stack([np.einsum("nk,nkij->nij", W[v], B[J[v]]) for B in A]); Q = np.einsum("ni,pnij->pnj", V[v], X[:, :, :3]) + X[:, :, 3]
        # each triangle laid flat with the sides it has on average
        l = np.sqrt((np.linalg.norm(Q[:, T[:, [1, 2, 0]]] - Q[:, T[:, [2, 0, 1]]], axis=3) ** 2).mean(0)); l = np.maximum(l, 2e-4); a, b, c = l.T; x = (b * b + c * c - a * a) / (2 * c); y = np.sqrt(np.maximum(b * b - x * x, (.02 * c) ** 2)); flat = np.zeros((len(T), 3, 2)); flat[:, 1, 0] = c; flat[:, 2] = np.c_[x, y]; area = c * y / 2
        turn = lambda e: np.stack([-e[..., 1], e[..., 0]], -1); G = np.stack([turn(flat[:, (k + 2) % 3] - flat[:, (k + 1) % 3]) for k in range(3)], 1) / (2 * area)[:, None, None]; w_ = np.einsum("tai,tbi->tab", G, G) * area[:, None, None]; L = csr_matrix((w_.ravel(), (np.repeat(T, 3, 1).ravel(), np.tile(T, (1, 3)).ravel())), (n, n))
        grad = lambda f: np.einsum("tk,tki->ti", f, G)
        mass = np.zeros(n); np.add.at(mass, T.ravel(), np.repeat(area / 3, 3)); level = lambda q: (lambda o: (np.add.at(o, T.ravel(), np.repeat(q * area / 3, 3)), o / np.maximum(mass, 1e-12))[1])(np.zeros(n))
        # from trunk to sleeve: as the cloth hangs, without the unevenness of single corners
        t = splu((diags(mass) + EVEN ** 2 * L).tocsc()).solve(mass * t)
        # and round it: evenly, once about, from the lowest point
        P = V[v]; ring = np.abs(t - .5) < .06; low, top = np.percentile(P[ring][:, 1], [1, 99]); mid = np.median(P[ring & (P[:, 1] < low + .03)][:, 2]); r = np.arctan2(P[:, 2] - mid, (low + top) / 2 - P[:, 1]); wrap = lambda q: (q + np.pi) % (2 * np.pi) - np.pi; d = np.c_[0 * T[:, 0], wrap(r[T[:, 1]] - r[T[:, 0]]), wrap(r[T[:, 2]] - r[T[:, 0]])]
        rhs = np.zeros(n); [np.add.at(rhs, T[:, k], -(np.einsum("ti,ti->t", G[:, k], grad(d)) * area)) for k in range(3)]; s = splu((L + diags(np.full(n, 1e-9))).tocsc()).solve(rhs); s -= np.median(s); r = wrap(r + s); d = np.c_[0 * T[:, 0], wrap(r[T[:, 1]] - r[T[:, 0]]), wrap(r[T[:, 2]] - r[T[:, 0]])]
        e = (lambda q: q / np.maximum(np.linalg.norm(q, axis=1), 1e-9)[:, None])(grad(d)); q = np.einsum("tai,ti->ta", G, e); w_ = q[:, :, None] * q[:, None] * area[:, None, None]; A_ = csr_matrix((w_.ravel(), (np.repeat(T, 3, 1).ravel(), np.tile(T, (1, 3)).ravel())), (n, n)); t = splu((diags(mass) + (LONG ** 2 - EVEN ** 2) * A_).tocsc()).solve(mass * t)
        far = np.abs(r); w = (t - .5) / HALF; gw, gr = grad(w[T]), grad(d); fast, slow = (level(np.linalg.norm(q, axis=1)) for q in (gw, gr))
        pick = (np.abs(w[T]).min(1) < EDGE) & (np.abs(w[T]).max(1) < 4) & (far[T].min(1) < FAR * 1.12) & (np.abs(d).max(1) < 1); print("panel", "lr"[side], pick.sum(), "triangles; turns back:", (lambda q: int((np.sign(q) != np.sign(np.median(q))).sum()))((gr[:, 0] * gw[:, 1] - gr[:, 1] * gw[:, 0])[pick]))
        # which way a rib runs, in every one of the positions, carried back to the made pose: up the slope of w, a quarter turn
        run = np.zeros((n, 3)); out_ = np.sign(np.median((np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]) * N[v][T[:, 0]]).sum(1)))      # so that the way out of the cloth x run is up the slope of w
        for q in range(len(A)):
            E1, E2 = Q[q][T[:, 1]] - Q[q][T[:, 0]], Q[q][T[:, 2]] - Q[q][T[:, 0]]; nn = np.cross(E1, E2) * out_; g = ((w[T][:, 1] - w[T][:, 0])[:, None] * np.cross(E2, nn) + (w[T][:, 2] - w[T][:, 0])[:, None] * np.cross(nn, E1)) * out_; o = np.cross(unit(g), unit(nn)) * np.linalg.norm(nn, axis=1)[:, None]; on = np.sign(np.median(((d[:, 1:2] * np.cross(E2, nn) + d[:, 2:] * np.cross(nn, E1)) * out_ * o).sum(1))) if q == 0 else on; s = np.zeros((n, 3)); [np.add.at(s, T[:, k], o) for k in range(3)]
            run += np.einsum("ni,nij->nj", s, np.linalg.inv(X[q][:, :3]))
        # which way is out of the cloth, for all the positions at once: the made pose's own normals point every way where the cloth lies crumpled there, and points moved along those stood up as spikes once an arm was raised
        A2, b2 = np.zeros((n, 3, 3)), np.zeros((n, 3))
        for q in range(len(A)):
            nn = np.cross(Q[q][T[:, 1]] - Q[q][T[:, 0]], Q[q][T[:, 2]] - Q[q][T[:, 0]]) * out_; s = np.zeros((n, 3)); [np.add.at(s, T[:, k], nn) for k in range(3)]; R = X[q][:, :3].transpose(0, 2, 1); A2 += np.einsum("nji,njk->nik", R, R); b2 += np.einsum("nji,nj->ni", R, unit(s))
        up = np.linalg.solve(A2 + 1e-6 * np.eye(3), b2[:, :, None])[:, :, 0]
        m = np.abs(w) < .5; tm = m[T].all(1); wide = np.average(1 / np.maximum(np.linalg.norm(gw[tm], axis=1), 1), weights=area[tm]); long_ = 2 * np.pi * np.average(1 / np.maximum(np.linalg.norm(gr[tm], axis=1), 1), weights=area[tm]); print("  ", round(long_ * 1000), "mm round, half breadth", round(wide * 1000), "mm")
        back = at[key]; k = (back >= 0) & (np.abs(r[back]) < FAR * 1.3); data = np.zeros((len(V), 5)); data[k] = np.c_[w, r, fast, slow * on, np.ones(n)][back[k]]; high = np.zeros((len(V), 3)); high[k] = up[back[k]]; way = np.zeros((len(V), 3)); way[k] = run[back[k]]; way = unit(way - N * (way * N).sum(1)[:, None])
        def even(f, back=back, t0=arm[v, side].astype(float), smooth=splu((diags(mass) + CALM ** 2 * L).tocsc()), mass=mass, v=v):      # f: some measure of every point; how much its evened self differs from it, by which a line drawn along f runs calmly over cloth that lies crumpled in the made pose
            d = (smooth.solve(mass * f[v]) - f[v]) * (lambda q: q * q * (3 - 2 * q))(np.clip((np.minimum(t0, 1 - t0) - .015) / .12, 0, 1)); return np.where(back >= 0, d[back], 0)
        out.append(dict(even=even, tri=tri[pick], round=r[T[pick]][:, :1] + d[pick], across=w[T[pick]], data=data, run=way, up=high, long=long_, wide=wide))
    return out
