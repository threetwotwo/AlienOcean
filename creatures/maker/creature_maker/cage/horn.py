"""Horns and spines as geometry: the skin itself drawn out over the bone (horns.py: the record's word and the form's solid).

After the cage's skin lies on the form, the cells a horn stands in are taken out; from the loop they leave, rings of the same number of vertices climb over the horn's foot, along it and over its round
tip. No second shell pushed through the skin: one closed surface, whose foot is a slope and no seam.

A low one, whose middle nowhere comes out of the bare skin (a boxfish's two corners over its eyes), is a swelling and gets no cells of its own: the skin that is there is brought onto the form. Rings
squeezed onto so low a rise lay in a dent round it, like a lid (28 Dec)."""
import numpy as np
from ..mesh import vnormals
from ..form import grad

FOOT_ROWS = 2        # DEFAULT: rings on the slope between the skin and the horn's own shaft
ROW = 2.8            # DEFAULT: rings along the shaft stand this many half thicknesses apart
TIP = (0.60, 0.92)   # DEFAULT: the last two rings lie on the round tip at this share of its radius out (the cap's pole at 1)
ROWS_MOST = 14
EASE = 3             # DEFAULT: over this many rings the loop's own spacing gives way to an even one
STANDS = 0.1         # DEFAULT: a vertex this near the horn's own skin (share of its foot's flare) stands in it
LOST = 1e-3          # DEFAULT (SL): one left this far off the form by the snap, which reaches 1.2 % SL (a broad brow swells higher), is brought onto it; one that does not get there stands in the horn too
STEP = 5e-4          # (SL): how far apart the form is read for its slope
HIGH = 0.5           # DEFAULT: a vertex of the loop nearer the horn's skin than this share of the foot's flare stands up its slope
NEXT = 0.03          # DEFAULT (SL): ... and of the skin round an eye as far as this from the loop
EASED = 10           # DEFAULT: rounds of evening the cells round a foot
OFF = 1e-4           # DEFAULT (SL): a vertex of the loop further off than this is brought onto the form
NOTCH, NOTCHES = np.radians(45.0), 12      # DEFAULT: a corner of the loop turned inward by more than this is a notch; most rounds of taking notches out
TURN = (0.4, 1.7)     # DEFAULT: two neighbours of the loop stand this share of an even turn apart round the horn, at least and at most


def _loop(faces):
    """the one border loop round a patch of faces, in the order its faces run; None where the patch is no disc."""
    E = {(f[i], f[(i + 1) % len(f)]) for f in faces for i in range(len(f))}; nx = {a: b for a, b in E if (b, a) not in E}
    if len(nx) != sum((b, a) not in E for a, b in E) or not nx: return None
    v = next(iter(nx)); out = [v]
    while nx[out[-1]] != v:
        out.append(nx[out[-1]])
        if len(out) > len(nx): return None
    return out if len(out) == len(nx) else None


def _onto(form, P, it=8):
    """points brought onto the form along its own slope. (Before a blunt face its distance runs up to four times too fast: whole steps by it sprang to and fro over the skin.)"""
    f = lambda Q: form.sd_full(Q, cleft=False); mid = np.abs(P[:, 2]) < 1e-9
    for _ in range(it): d = f(P); g = grad(f, P); g[mid, 2] = 0; k = (f(P + STEP * g) - f(P - STEP * g)) / (2 * STEP); P = P - np.clip(d / np.maximum(k, 1.0), -0.01, 0.01)[:, None] * g      # (the back's own line stays on the midline)
    return P


def _patch(mesh, V, on, kept, S, d, h, form, own):
    """the cells a horn stands in, as their vertex lists, or None. own: the vertices of S no other horn is nearer to."""
    near = h.sd(V[S]); stood = set(int(v) for v in S[(near < STANDS * h.blend) | ((near < h.blend) & (d > LOST) & own)])
    if not stood: foot = h.P[int(np.argmax(form.sd_body(h.P) > 0))]; stood = {int(S[np.linalg.norm(V[S] - foot, axis=1).argmin()])}
    out = [k for k in on if stood & set(mesh.faces[k])]; L = _loop([mesh.faces[k] for k in out])
    for _ in range(NOTCHES):      # a cell with two of its edges on the loop, or a corner that points into it, is a notch: taken out too (held cells stay), so that the rings leave from a round loop
        if L is None: break
        E = {frozenset(e) for e in zip(L, L[1:] + L[:1])}; free = [k for k in on if k not in out and not kept & set(mesh.faces[k])]
        more = [k for k in free if sum(frozenset(e) in E for e in zip(mesh.faces[k], mesh.faces[k][1:] + mesh.faces[k][:1])) > 1]
        if not more:
            P = V[L]; n = np.linalg.svd(P - P.mean(0))[2][2]; a, b = P - np.roll(P, 1, 0), np.roll(P, -1, 0) - P; t = np.arctan2(np.cross(a, b) @ n, (a * b).sum(1)); t *= np.sign(t.sum()); v = L[int(t.argmin())]
            more = [k for k in free if v in mesh.faces[k]] if t.min() < -NOTCH else []
        if not more: break
        wide = _loop([mesh.faces[k] for k in out + more])
        if wide is None: break
        out, L = out + more, wide
    return [list(mesh.faces[k]) for k in out] if L else None


def _ease(form, mesh, V, held, lid, horns, spokes=()):
    """the cells round every horn's foot evened out over the form: its loop, the rings on its slope and the cells next to them, each vertex drawn toward the middle of its neighbours. (An eye's cells end
    in teeth, and a horn that stands right at them had its first ring lie back over their tips.) What `held` names stays; the skin ring round
    an eye (`lid`) gives way with it, up to the eye's own rim. spokes: that ring's vertices in rows from the head in to the rim: where an outer one gives way all between it and the rim do. (One that
    stayed, a hair further from the loop than NEXT, then stood outside the row that had gone past it: a fold at the front corner of a longhorn cowfish's eye, a torn piece at a few metres, 1 Jan.)"""
    if not horns: return V
    on = {}
    for f in mesh.faces:
        for a, b in zip(f, f[1:] + f[:1]): on.setdefault(int(a), set()).add(int(b)); on.setdefault(int(b), set()).add(int(a))
    free = set(v for L, rows in horns for v in L) | set(v for _, rows in horns for r in rows[:FOOT_ROWS + 1] for v in r); own = [v for _, rows in horns for r in rows for v in r]; free |= set(w for L, _ in horns for v in L for w in on[v]) - set(own); more = free & lid
    while more: more = set(w for v in more for w in on[v] if w in lid and min(np.linalg.norm(V[L] - V[w], axis=1).min() for L, _ in horns) < NEXT) - free; free |= more
    for q in spokes: free |= set(q[next((i for i, v in enumerate(q) if v in free), len(q)):])
    free = np.array(sorted(free - held)); near = [np.array(sorted(on[v])) for v in free]
    for _ in range(EASED): V[free] = _onto(form, V[free] + 0.5 * (np.array([V[n].mean(0) for n in near]) - V[free]), 4)
    return V


def _mirrored(mesh, V, on, cells):
    """the same cells on the other side of the fish (a cage's two sides are twins to rounding, and a threshold must not part them)."""
    vs = np.array(sorted(set(v for k in on for v in mesh.faces[k]))); at = {v: int(vs[np.linalg.norm(V[vs] - V[v] * [1, 1, -1], axis=1).argmin()]) for c in cells for v in c}; faces = {frozenset(mesh.faces[k]): mesh.faces[k] for k in on}
    try: return [list(faces[frozenset(at[v] for v in c)]) for c in cells]
    except KeyError: return None


def grow(B):
    """draw every horn of the record out of the cage's skin. Writes B.horns = [dict(name, side, laid, foot: the loop it stands on, rows: its rings, tip)]; B.V, B.VN and the mesh are renewed."""
    form, mesh = B.form, B.mesh; B.horns = []
    if not form.HORNS: return
    V = np.array(B.V, float); held = set(v for r in B.rolls() + B.junctions() + list(B.commissures) for v in r) | set(v for e in B.sharp for v in e) | set(int(v) for _, r in B.eye['tucks'] for v in r); lid = sorted(set(int(v) for v in B.eye.get('tissue', ())) - held)
    low = [bool(form.sd_body(h.P).max() <= 0) for h in form.HORNS]
    if any(low):
        r = np.array(sorted(set(v for f, t in zip(mesh.faces, mesh.ftag) if t in ('body', 'eye') for v in f) - held - set(int(v) for _, q in B.eye['rims'] for v in q))); r = r[(np.min([h.sd(V[r]) - (1 + STANDS) * h.blend for h, l in zip(form.HORNS, low) if l], 0) < 0) & (np.abs(form.sd_full(V[r], cleft=False)) > OFF)]
        if len(r): V[r] = _onto(form, V[r])
    if lid:      # (the skin round an eye was laid on the head before it had horns: where a horn's foot swells over it, it lay under the skin)
        r = np.array(lid); r = r[(np.min([h.sd(V[r]) - h.blend for h in form.HORNS], 0) < 0) & (np.abs(form.sd_full(V[r], cleft=False)) > OFF)]
        if len(r): V[r] = _onto(form, V[r])
        held |= set(lid)
    on = [k for k, t in enumerate(mesh.ftag) if t in ('body', 'eye')]; kept = set(v for k in on if held & set(mesh.faces[k]) for v in mesh.faces[k]); S = np.array(sorted(set(v for k in on for v in mesh.faces[k]) - kept))      # (the ring round an eye right under a horn, a slit, the lips: their own cells stay, and the horn's foot begins at them)
    d = np.abs(form.sd_full(V[S], cleft=False)); far = np.array([h.sd(V[S]) / h.blend for h in form.HORNS]); near = far.min(0) - STANDS; up = np.flatnonzero((d > LOST) & (near >= 0) & (near < 1)); places = []
    if len(up): V[S[up]] = _onto(form, V[S[up]]); d[up] = np.abs(form.sd_full(V[S[up]], cleft=False))      # (taken out with the horn's own cells they joined the two brows of a cowfish into one patch over the midline)
    for h, l, own in zip(form.HORNS, low, far <= far.min(0)):
        if l: places.append(None); continue
        twin = next((q for q, g in zip(places, form.HORNS) if g.name == h.name and q), None); places.append((_mirrored(mesh, V, on, twin) if twin else None) or _patch(mesh, V, on, kept, S, d, h, form, own))
    for h, l, cells in zip(form.HORNS, low, places):
        ent = dict(name=h.name, side=h.side, laid=False, foot=[], rows=[], tip=None); B.horns.append(ent)
        if l: ent['low'] = True; continue
        L = _loop([list(c) for c in cells]) if cells else None
        if L is None or (h.P[:, 2] != 0).any() and np.ptp(np.sign(np.round(V[L][:, 2], 6))) > 1: ent['why'] = 'no whole patch of skin under its foot'; continue
        cells = set(frozenset(c) for c in cells); out = [k for k, f in enumerate(mesh.faces) if frozenset(f) in cells]
        far = [v for v in L if abs(float(form.sd_full(V[[v]], cleft=False)[0])) > OFF]
        if far: V[far] = _onto(form, V[far])
        # the shaft's own rings: from where it stands clear of the skin (its foot's slope behind it) to its round tip
        s = np.linspace(0, h.length, 400); clear = form.sd_body(h.at(s)[0]) - h.at(s)[1]; s0 = float(s[np.argmax(clear > 0.3 * h.blend)]); r1 = float(h.R[-1]); n = int(np.clip(round((h.length - s0) / (ROW * float(np.interp(s0, h.S, h.R)))), 3, ROWS_MOST))
        A = list(np.linspace(s0, h.length, n + 1)); M = len(L)
        # a turning frame along it, and each loop vertex's place round it (round where the horn's own line leaves the skin: a brow's loop runs in to the midline, and round its middle the rings came twisted), none closer to the next or further from it than TURN (a foot on a sharp keel is seen edge-on)
        T = np.gradient(h.P, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True); e = np.cross(T[0], [0.0, 0.0, 1.0] if abs(T[0, 2]) < 0.9 else [0.0, 1.0, 0.0]); F = []
        for t in T: e = e - (e @ t) * t; e /= np.linalg.norm(e); F.append(e)
        F = np.array(F); frame = lambda q: [(lambda v: v / np.linalg.norm(v))(np.array([np.interp(q, h.S, X[:, k]) for k in range(3)])) for X in (F, T)]
        e1, t0 = frame(s0); e2 = np.cross(t0, e1); q = V[L] - h.at(s[np.argmax(clear > 0)])[0]; own = np.arctan2(q @ e2, q @ e1); way = np.sign(np.angle(np.exp(1j * (np.roll(own, -1) - own))).sum()) or 1.0
        turn = np.clip(way * np.angle(np.exp(1j * (np.roll(own, -1) - own))), TURN[0] * 2 * np.pi / M, TURN[1] * 2 * np.pi / M); arc = way * 2 * np.pi * np.r_[0, np.cumsum(turn)[:-1]] / turn.sum(); arc += np.angle(np.exp(1j * (own - arc)).mean())
        flat = way * 2 * np.pi * np.arange(M) / M; flat += np.angle(np.exp(1j * (arc - flat)).mean()); flat = arc + (flat - arc + np.pi) % (2 * np.pi) - np.pi
        # where the cells beside it had to stay (an eye's), the loop already stands some way up the foot: there the rings start that much further on, or they would fold back over it
        up = h.S[[int(np.linalg.norm(h.P - p, axis=1).argmin()) for p in V[L]]] if len(h.P) > 40 else np.array([s[int(np.linalg.norm(at - p, axis=1).argmin())] for at in [h.at(s)[0]] for p in V[L]]); late = np.where(h.sd(V[L]) < HIGH * h.blend, np.clip(up + ROW * r1 - s0, 0, 0.6 * (h.length - s0)), 0.0)
        for _ in range(3): late = np.maximum(late, 0.25 * np.roll(late, 1) + 0.5 * late + 0.25 * np.roll(late, -1))
        def ring(q, share=1.0, on=0.0, k=EASE):
            c, r = h.at(q); u, t = frame(q); w = np.cross(t, u); a = arc + (flat - arc) * min((k + 1) / EASE, 1.0); P = c + on * r * t + share * r * (np.cos(a)[:, None] * u + np.sin(a)[:, None] * w)
            more = late * (h.length - q) / (h.length - s0); return P + (h.at(q + more)[0] - c) if late.any() else P
        R = [ring(a, k=k) for k, a in enumerate(A)]; first = _onto(form, R[0])
        along = _onto(form, np.concatenate([(1 - f) * V[L] + f * first for f in np.linspace(0, 1, FOOT_ROWS + 2)[1:-1]] + R[1:])).reshape(-1, M, 3)
        rows = list(along[:FOOT_ROWS]) + [first] + list(along[FOOT_ROWS:]) + [ring(A[-1], float(np.sqrt(1 - x * x)), x) for x in TIP]; c, r = h.at(A[-1]); pole = c + r * T[-1]
        # its vertices take the places the cells left free first, then new ones; on the skin's chart they stand on the loop's own places, drawn in to its middle
        free = sorted(set(v for k in out for v in mesh.faces[k]) - set(L)); xt = np.array([mesh.vuv[v] for v in L], float); xt[:, 1] = xt[0, 1] + (xt[:, 1] - xt[0, 1] + np.pi) % (2 * np.pi) - np.pi; mid = xt.mean(0); V = list(V)
        def put(p, x):
            x = (float(x[0]), float(x[1] % (2 * np.pi)))
            if free: v = free.pop(0); V[v] = p; mesh.verts[v] = np.array(p); mesh.vuv[v] = x; return v
            V.append(p); return mesh.add_v(p, *x)
        N = len(rows); ids = [[put(p, mid + (xt[j] - mid) * (1 - (k + 1) / (N + 1))) for j, p in enumerate(r_)] for k, r_ in enumerate(rows)]; tip = put(pole, mid)
        drop = set(out); mesh.faces, mesh.ftag = [f for k, f in enumerate(mesh.faces) if k not in drop], [t for k, t in enumerate(mesh.ftag) if k not in drop]
        for a, b in zip([L] + ids[:-1], ids):
            for j in range(M): mesh.add_face([a[j], a[(j + 1) % M], b[(j + 1) % M], b[j]], 'horn')
        for j in range(M): mesh.add_face([ids[-1][j], ids[-1][(j + 1) % M], tip], 'horn')
        V = np.array(V); ent.update(laid=True, foot=[int(v) for v in L], rows=[[int(v) for v in r_] for r_ in ids], tip=int(tip))
    V = _ease(form, mesh, V, held - set(lid), set(lid), [(h['foot'], h['rows']) for h in B.horns if h['laid']], [q for r in B.eye['rings'] for q in zip(r[2], r[3])] if lid else ()); B.V, B.VN = V, vnormals(V, mesh.faces)


STRIP_GAP = 0.03     # NUM: between two horns' strips (share of the map): the close-up level's faces at a foot reach over their strip's end by up to a face (0.007), and at 0.012 a cowfish's hind horns wore a thread of the front ones' white round their feet


def shaft(h):
    """a laid horn's rings from where its shaft begins, at the end of its foot's slope"""
    return ([h['foot']] + h['rows'])[FOOT_ROWS:]


def slopes(B):
    """the faces of the skin on the horns' feet, between the body and the shafts. It lies in the body's own part of the UV map: a cowfish's two feet are as wide as its brow, and laid in the horns' strips,
    a hundred texels round, the skin between them had a fifth of the texels its face has (28 Dec: the spots there came out in rags)."""
    out = set(); at = [(k, f) for k, (f, t) in enumerate(zip(B.mesh.faces, B.mesh.ftag)) if t == 'horn']
    for h in getattr(B, 'horns', []):
        if h['laid']: own = set(v for r in ([h['foot']] + h['rows'])[:FOOT_ROWS + 1] for v in r); out |= {k for k, f in at if own.issuperset(f)}
    return out


def strips(B, box):
    """the horns' own place in the UV map: each shaft laid open along its length in a strip, side by side in box = {side: (u0, v0, u1, v1)}. Returns {face: (corners, 2)}."""
    mesh, V = B.mesh, B.V; at = {frozenset(f): k for k, f in enumerate(mesh.faces) if mesh.ftag[k] == 'horn'}; out = {}
    for sg, (u0, v0, u1, v1) in box.items():
        H = [h for h in B.horns if h['laid'] and h['side'] == sg]
        if not H: continue
        gap = STRIP_GAP; w = (u1 - u0 - gap * (len(H) - 1)) / len(H)
        for i, h in enumerate(H):
            R = shaft(h); M = len(R[0]); c = np.array([V[r].mean(0) for r in R] + [V[h['tip']]]); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))]; L = np.maximum.accumulate(L + 1e-4 * np.arange(len(L))); x = u0 + i * (w + gap) + w * L / L[-1]
            uv = lambda k, j: (x[k], v0 + (v1 - v0) * j / M)
            for k in range(len(R) - 1):
                for j in range(M):
                    place = {R[k][j]: uv(k, j), R[k][(j + 1) % M]: uv(k, j + 1), R[k + 1][(j + 1) % M]: uv(k + 1, j + 1), R[k + 1][j]: uv(k + 1, j)}; f = at[frozenset(place)]; out[f] = np.array([place[v] for v in mesh.faces[f]])
            for j in range(M):
                a, b = R[-1][j], R[-1][(j + 1) % M]; place = {a: uv(len(R) - 1, j), b: uv(len(R) - 1, j + 1), h['tip']: uv(len(R), j + 0.5)}; f = at[frozenset(place)]; out[f] = np.array([place[v] for v in mesh.faces[f]])
    return out
