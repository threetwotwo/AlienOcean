"""Small anatomy as geometry: the nostrils are pits of the cage's own.

A nostril is 0.5 to 0.8 % SL across (record nostrilA / nostrilP: u, y, r, depth in the side view), a third of a cage cell, and
up to 0.6.x it was in no map at all: the snout between lip and eye was bare (ceiling rubric H-f, small anatomy: 0).

Rule: the cell of skin under each nostril takes a pit. A rim ring of NOSTRIL_N vertices lies on the skin at the record's
radius, a floor ring inside it is sunk by the record's depth (B.sink), and both rings are sharp edges (B.sharp): a dark
round hole with a crisp rim, not a dimple. The rim keeps clear of its cell's edges (the cell's own corners do not move), so
a nostril is laid within NOSTRIL_MOVE radii of where the record puts it; a cell too small for it, or one that carries rows of
another feature (a plate's margin, the lips, an orbit), leaves it out and says so (B.nostrils: laid False).
"""
import numpy as np
from ..mesh import SKIN_TAGS

NOSTRIL_N = 8          # DEFAULT: rim vertices (walls 45 deg apart: no crease between two walls)
NOSTRIL_FLOOR = 0.55   # DEFAULT: the floor ring's radius as a share of the rim's (walls of about 60 deg at the record depths)
NOSTRIL_ROOM = 1.35    # DEFAULT: the rim's centre keeps this many radii off its cell's edges
NOSTRIL_MOVE = 2.5    # DEFAULT: the centre moves at most this many record radii off the record's point to find that room (0.7 % SL; checks.NO1_OFF_MAX allows for the snap). 1.25 until 22 Dec: the trevally, given its own longer jaw, lost both
NOSTRIL_FIT = 0.7      # DEFAULT: a cell too small for the record's rim takes one of at least this share of its radius, else none
NOSTRIL_SLIT = 0.5     # DEFAULT: ... and one of that size may be a slit: its narrow half width at least this share of the record's radius (a hind nostril is an oval slit in living snappers and groupers)
NOSTRIL_NEAR = 0.012   # DEFAULT (SL): the cell under a nostril is looked for within this distance of the record's point


def _bil(Q, s, t):
    return (1 - s) * (1 - t) * Q[0] + s * (1 - t) * Q[1] + s * t * Q[2] + (1 - s) * t * Q[3]


def _locate(Q, p):
    """(s, t, miss) of point p on the bilinear patch of the quad Q (4 x 3): Gauss-Newton from the middle."""
    s = t = 0.5
    for _ in range(12):
        r = _bil(Q, s, t) - p
        Js = (1 - t) * (Q[1] - Q[0]) + t * (Q[2] - Q[3]); Jt = (1 - s) * (Q[3] - Q[0]) + s * (Q[2] - Q[1])
        A = np.array([[Js @ Js, Js @ Jt], [Js @ Jt, Jt @ Jt]]); b = -np.array([Js @ r, Jt @ r])
        if abs(np.linalg.det(A)) < 1e-18: break
        ds, dt = np.linalg.solve(A, b); s, t = float(np.clip(s + ds, -0.5, 1.5)), float(np.clip(t + dt, -0.5, 1.5))
    return s, t, float(np.linalg.norm(_bil(Q, s, t) - p))


def _seg_dist(p, a, b):
    d = b - a; u = float(np.clip((p - a) @ d / max(d @ d, 1e-18), 0, 1)); return float(np.linalg.norm(p - a - u * d))


def seat(B, V):
    """after the snap: a pit is a hole in the cage's own cell. Its rim and floor rings lie on the cell's surface (the bilinear
    patch of its four snapped corners) where they were laid, not each on the form: a cell that the snap bends over a plate's
    edge or a swelling had rim vertices on both sides of the bend, and a crease ran from the rim to the cell's corner (snapper's
    front nostril: spokes turned 48 and 40 deg, "a torn slit tail", ceiling rubric grey read of round 1). Returns V."""
    for n in getattr(B, 'nostrils', []):
        if not n['laid']: continue
        Q = V[n['cell']]
        for v, (ss, tt) in zip(n['rim'] + n['floor'], n['st']): V[v] = _bil(Q, ss, tt)
    return V


def pits(nostrils, V):
    """where each laid nostril really lies and how wide it is, [{side, x, y, r}], off its rim on the finished skin V. The record's own point is only asked for: a pit moves to where its cell has room
    (NOSTRIL_MOVE), and paint laid by the record's point stood beside a moon wrasse's nostrils as two more black dots (1 Jan)"""
    out = []
    for n in nostrils or []:
        if n.get('laid'): R = np.asarray(V, float)[[int(v) for v in n['rim']]]; c = R.mean(0); out.append(dict(side=n['side'], x=float(c[0]), y=float(c[1]), r=float(np.linalg.norm(R - c, axis=1).mean())))
    return out


def build_nostrils(B):
    """cut a pit into the skin cell under each record nostril, both sides. Writes B.nostrils = [dict(side, x, y, r, depth, laid,
    rim, floor, cell: the four corners of the skin cell it is cut into)], B.sharp, B.sink. Reads B.rec['nostrils'], the registers of
    the features built before it."""
    form, mesh = B.form, B.mesh; B.nostrils = []
    NS = B.rec.get('nostrils') or []
    if not NS: return
    busy = set(v for e in B.sharp for v in e) | set(B.sink) | set(v for r in B.rolls() + B.junctions() + list(B.commissures) for v in r)
    busy |= set(v for _, r in B.eye['rims'] for v in r) | set(v for _, r in B.eye['tucks'] for v in r) | set(int(v) for r in B.mouth.MROWS[:2] for v in r)
    # the loops on the soft tissue round the eye (its crest and its outer foot) carry no pit: the cells between them are a part of
    # the roll and as narrow as it is. A nostril whose point falls there is laid in the cell outside it, within NOSTRIL_MOVE, or
    # left out. (While those loops were a plate's sharp rows they were busy as such; smooth and free, the narrow cell on the roll
    # was the one found under a nostril close to a large eye and was too small for it: flashlightfish, both nostrils left out)
    busy |= set(B.eye.get('tissue', ()))
    N = NOSTRIL_N; ang = (np.arange(N) + 0.5) * 2 * np.pi / N
    for n in NS:
        for sg in (1, -1):
            V = np.array(mesh.verts, float); p0 = np.array([n['x'], n['y'], sg * float(form.z_on(n['x'], n['y']))])
            ent = dict(side=sg, x=n['x'], y=n['y'], r=n['r'], depth=n['depth'], laid=False, rim=None, floor=None); B.nostrils.append(ent)
            cand = [k for k, (f, t) in enumerate(zip(mesh.faces, mesh.ftag)) if len(f) == 4 and t in SKIN_TAGS and not busy & set(f)
                    and np.linalg.norm(V[f].mean(0) - p0) < NOSTRIL_NEAR + 0.03]
            # the pit keeps NOSTRIL_ROOM radii clear of its cell's four edges (measured on the skin, so a wedge of a cell near the mouth counts
            # by its narrow side). A record point that falls on a row of the grid belongs to both cells beside it: of every spot within
            # NOSTRIL_MOVE radii, in any of them, it takes the one with the most room (up to what it needs), and of those the nearest.
            # (It used to slide toward the middle of the one cell found under it: the slide's part along the row was wasted, and a
            # nostril near a row was left out though both cells had room for it: trevally, 22 Dec 2026, with the gill cover read anew.)
            best = None
            for k in cand:
                Q = V[mesh.faces[k]]; sc, tc, miss = _locate(Q, p0)
                if miss > NOSTRIL_NEAR + NOSTRIL_MOVE * n['r']: continue
                p_rec = _bil(Q, sc, tc) if -1e-6 <= sc <= 1 + 1e-6 and -1e-6 <= tc <= 1 + 1e-6 else p0
                w = NOSTRIL_MOVE * n['r'] / max(min(np.linalg.norm(Q[(i + 1) % 4] - Q[i]) for i in range(4)), 1e-9)
                for sa in np.append(np.linspace(np.clip(sc - w, 0, 1), np.clip(sc + w, 0, 1), 13), np.clip(sc, 0, 1)):
                    for ta in np.append(np.linspace(np.clip(tc - w, 0, 1), np.clip(tc + w, 0, 1), 13), np.clip(tc, 0, 1)):
                        X = _bil(Q, sa, ta); off = float(np.linalg.norm(X - p_rec))
                        if off > NOSTRIL_MOVE * n['r']: continue
                        gaps = [_seg_dist(X, Q[i], Q[(i + 1) % 4]) / NOSTRIL_ROOM for i in range(4)]
                        r = min(n['r'], *gaps); ra, rb = (r, r) if r >= NOSTRIL_FIT * n['r'] else (min(n['r'], gaps[1], gaps[3]), min(n['r'], gaps[0], gaps[2])); key = (round((ra * rb) ** 0.5 / n['r'], 2) if r < NOSTRIL_FIT * n['r'] else 1 + round(r / n['r'], 2), -off)
                        if best is None or key > best[0]: best = (key, k, float(sa), float(ta), ra, rb)
            if best is None or min(best[4:]) < NOSTRIL_SLIT * n['r'] or (best[4] * best[5]) ** 0.5 < NOSTRIL_FIT * n['r'] - 1e-12: continue
            _, k, s, t, ra, rb = best; r = (ra * rb) ** 0.5; f = list(mesh.faces[k]); Q = V[f]; tag = mesh.ftag[k]
            U = np.array([mesh.vuv[v] for v in f], float); U[:, 1] = U[0, 1] + (U[:, 1] - U[0, 1] + np.pi) % (2 * np.pi) - np.pi

            # a round rim: a circle in the skin's own plane at the pit's centre, its first direction along the cell's rows
            c0 = _bil(Q, s, t); e1 = (1 - t) * (Q[1] - Q[0]) + t * (Q[2] - Q[3]); e1 /= np.linalg.norm(e1)
            e2 = (1 - s) * (Q[3] - Q[0]) + s * (Q[2] - Q[1]); e2 -= (e2 @ e1) * e1; e2 /= np.linalg.norm(e2)

            st = {}

            def ring(share):
                out = []
                for a in ang:
                    ss, tt, _ = _locate(Q, c0 + share * (ra * np.cos(a) * e1 + rb * np.sin(a) * e2)); u = _bil(U, ss, tt)
                    out.append(mesh.add_v(_bil(Q, ss, tt), u[0], u[1] % (2 * np.pi))); st[int(out[-1])] = (float(ss), float(tt))
                return out
            # the cell's own four edges stay. Each edge takes a triangle to the rim vertex that faces it (the one nearest the
            # foot of the centre on that edge), each corner a fan over the rim vertices between its two edges' own: every
            # spoke then leaves the rim outwards, whatever the cell's shape. (Joined by a fixed pattern, rim vertex k to edge
            # k / 2, the strip crossed the pit in a cell near the mouth, which is a wedge or a rhomb.)
            m = []
            for i in range(4):
                a_, b_ = Q[i], Q[(i + 1) % 4]; ft = a_ + float(np.clip((c0 - a_) @ (b_ - a_) / ((b_ - a_) @ (b_ - a_)), 0, 1)) * (b_ - a_) - c0
                m.append(int(np.argmin(np.abs((ang - np.arctan2(ft @ e2 / rb, ft @ e1 / ra) + np.pi) % (2 * np.pi) - np.pi))))
            if sum((m[(i + 1) % 4] - m[i]) % N for i in range(4)) != N: continue      # a cell the centre does not see all round
            R, F = ring(1.0), ring(NOSTRIL_FLOOR); strip = []
            for i in range(4):
                strip.append([f[i], f[(i + 1) % 4], R[m[i]]]); j = m[i]
                while j != m[(i + 1) % 4]: strip.append([f[(i + 1) % 4], R[(j + 1) % N], R[j]]); j = (j + 1) % N
            mesh.faces[k] = strip[0]
            for q in strip[1:]: mesh.add_face(q, tag)
            for i in range(N): mesh.add_face([R[i], R[(i + 1) % N], F[(i + 1) % N], F[i]], tag)                 # walls
            for q in ([F[0], F[1], F[2], F[3]], [F[0], F[3], F[4], F[7]], [F[7], F[4], F[5], F[6]]): mesh.add_face(q, tag)   # floor
            for ring_ in (R, F): B.sharp += [(int(ring_[i]), int(ring_[(i + 1) % N])) for i in range(N)]
            for v in F: B.sink[int(v)] = float(n['depth'] * r / n['r'])
            busy |= set(R) | set(F)      # the cell's own corners stay free: the next cell can take the other nostril
            ent.update(laid=True, rim=[int(v) for v in R], floor=[int(v) for v in F], r_laid=float(r), r_slit=[float(min(ra, rb)), float(max(ra, rb))], cell=[int(v) for v in f], st=[list(st[int(v)]) for v in R + F])
