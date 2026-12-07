"""Bone plates as geometry: the cage carries a plate's free margin on rows of its own.

The form shapes each plate as a patch of skin with a bevel just inside its free margin (form.Form._plates). Up to 0.6.x
the cage met those bevels wherever its rings and columns happened to cross them: a bevel half a percent of SL wide under
cells three times that size is a soft swell, so without the normal map the head was one smooth hull and the gill cover a
hairline (ceiling rubric round of 4 Dec: "the head plates exist only in the normal map").

Rule: a free margin the cage can follow lies on two rows. The MARGIN row runs along the margin itself (the gill cover's
rear edge: the slit's ring, gill.plan; the preopercle's upright limb: one template ring bent onto it, here). The BEVEL
row is inserted beside it on the plate, where the bevel has reached the plate's full step. Both rows are registered as
sharp edges (B.sharp), so the plate, its bevel and the skin below are three planes with two crisp lines between them,
and behind a margin that is not a real opening a third row lies in a thin gap (B.sink) under the plate's edge.
"""
import numpy as np
from ..form import grad, sstep

BEVEL_REACH = 1.1      # DEFAULT: the bevel row lies this many bevel widths inside the margin: just past the bevel's top (form: full step from 1.0)
BEVEL_ROOM = 0.6       # DEFAULT: and no further than this share of the way to the next row on the plate (that row keeps cells of its own)
GAP_W = 0.0015         # DEFAULT (SL): where a margin is no opening (preopercle over gill cover) the gap under the plate's edge is this wide
GAP_D = 0.0025         # DEFAULT (SL): and this deep under the skin behind it: a wall of about 60 deg under the edge, the thin dark line
                       # between two plates of the ceiling's heads (the gill cover's own gap is its slit: 0.22 % SL, gill.build_slits)
BEND_MAX = 0.8         # DEFAULT: a ring is bent onto a margin by at most this share of the ring spacing; a margin further from every ring is left to the bake
LIMB_MIN_COLS = 3      # DEFAULT: least columns a margin must cross to be carried (two edges)
BEND_RINGS = 3         # DEFAULT: rings each side over which a bend runs out
GAP_MIN = 0.001        # DEFAULT (SL): a gap left shallower than this (median of its row) by what lies under it is not laid (checks.PL1_GAP_MIN 0.08 % SL)
EDGE_W = 0.003         # DEFAULT (SL): the wall under a plate's edge is this wide in the cage (twice GAP_W: at 0.15 % SL a wall that faces the tail
                       # is hidden from the front quarter and the edge read as a hairline). The form's bevel is what the bake can carry
                       # (form.PLATE_SLOPE: 0.4 to 0.9 % SL wide); with the bevel row on its top the edge was that bevel as two rows of faces:
                       # "a wide, faceted bevelled ribbon, not a thin shadow gap" (ceiling rubric, independent grey read of round 1, 4 Dec)
EDGE_END = 3           # DEFAULT: a bevel row comes to its wall over this many pairs from each end (over 2, a wall face by the lower end of a
                       # gill cover's row turned over at 20 deg of flare, where the cover's fan shears its edge: glow goby, GF1)
EDGE_EASE = 0.3        # DEFAULT: a gap row comes to its full depth over this share of its length from each end (a margin that ends on open
                       # skin fades out; at full depth to its last vertex it read as "a knife-cut, free-ended slit", same read)
RIM_LIFT = 1.0         # DEFAULT: a free margin over an opening (the gill cover over its slit) stands at this share of its bevel row's height over
                       # it: the plate is flat to its own edge, and the drop is across the opening. Left at the outline's height (the form's
                       # thickness is 0 on every outline) the cover sloped from its bevel row down to the flap's edge on the body: "bony plates
                       # read as creases and slabs in grey" (ceiling round 4, 5 Dec, H-b 10/25), and where the row eases to its ends the slope
                       # was one wide facet, "a faceted chip at the opercle's top corner" (trevally)
SLIT_OPEN = 0.005      # DEFAULT (SL): ... and the body's lip under it lies this far behind the flap's edge, along the skin: the opening shows
                       # between the plate's edge and the body as a thin dark line (the passage's lining, which faces forward there). Closed
                       # (the flap 0.25 % SL over the lip) the opening was hidden from every view the rubric takes: no shadow gap. The Alfonsino
                       # ceiling: "cover plate with crisp rear edge and dark gap" (rubric v1 part 2, 100 anchor)
SLIT_SINK = 0.003      # DEFAULT (SL): ... and lies this much deeper under the skin than the tuck it had (gill.build_slits, 0.12 % SL): the opening
                       # is a gutter under the plate's edge, and the step from the plate's top down to the body's lip is the plate's own (the
                       # gill cover's 0.6 % SL) and this


class Plates:
    pass


def upright(curve):
    """the upright limb of a margin given top to bottom: its points down to the corner where it turns to run more forward than down
    (the same corner rule as the gill cover's lower corner, record.adapt), or turns up again (a hook at its lower end: grouper)."""
    c = np.array(curve, float)
    if c[0, 1] < c[-1, 1]: c = c[::-1]
    k = next((m for m in range(1, len(c) - 1) if c[m + 1, 0] - c[m, 0] < -abs(c[m + 1, 1] - c[m, 1]) or c[m + 1, 1] >= c[m, 1]), len(c) - 1)
    return c[:k + 1]


def plan(B):
    """choose the ring that carries the preopercle's upright limb and its bend. Reads B.blk, B.mouth.iK, B.gill.info/ring_dx.
    Writes B.plates (ring_dx, preop) and the empty registers B.sharp (edges shaded sharp) and B.sink (vertex: how far it is sunk
    under the skin after the snap)."""
    T, form = B.T, B.form; NT, XS, TH = T.NT, T.XS, T.TH
    PL = B.plates = Plates(); PL.preop = None; PL.ring_dx = lambda i, j: 0.0; PL.rows = []
    B.sharp, B.sink = [], {}
    g = B.gill.info
    pre = next((p for p in form.PLATES if p['name'] == 'preopercle'), None)
    if g is None or pre is None: return
    limb = upright(form.preop)
    if len(limb) < 2 or np.ptp(limb[:, 1]) < 0.01: return
    # behind the eye, clear of the slit's ring. The ring may be the rear side of the eye patch's frame (a limb close behind a
    # large eye: damsel): the margin and its gap then run the limb's whole height, the bevel row where the band in front is
    # whole, under the patch (build)
    i_lo = max([b[1] for b in B.blk] + [B.mouth.iK + 2]); i_hi = g['i'] - 2
    if i_hi < i_lo: return
    xm = float(np.mean(limb[:, 0])); gdx = B.gill.ring_dx
    i_p = min(range(i_lo, i_hi + 1), key=lambda i: abs(XS[i] - xm))
    yj = form.loft_point(np.full(NT, XS[i_p]), TH)[:, 1]
    cols = [j for j in range(1, min(NT // 2, g['bot'] - 1)) if limb[:, 1].min() <= yj[j] <= limb[:, 1].max()]
    if len(cols) < LIMB_MIN_COLS: return
    cols = list(range(min(cols), max(cols) + 1)); sp = float(min(XS[i_p] - XS[i_p - 1], XS[i_p + 1] - XS[i_p]))
    o = np.argsort(limb[:, 1]); dx = np.zeros(NT)
    for j in cols:
        d = float(np.interp(yj[j], limb[o, 1], limb[o, 0])) - (XS[i_p] + gdx(i_p, j))
        dx[j] = dx[NT - j] = d
    if np.abs(dx).max() > BEND_MAX * sp: return
    for j in (cols[0] - 1, cols[-1] + 1):                      # the ring eases onto the limb over one column at each end
        if 1 <= j < NT // 2: dx[j] = dx[NT - j] = 0.5 * dx[cols[0] if j < cols[0] else cols[-1]]
    W = int(min(BEND_RINGS, g['i'] - i_p - 1, i_p - B.mouth.iK - 1))

    def ring_dx(i, j):
        k = abs(i - i_p)
        return 0.0 if k > W else dx[j] * 0.5 * (1 + np.cos(np.pi * k / (W + 1)))
    PL.ring_dx = ring_dx; PL.preop = dict(i=i_p, cols=cols, bevel=float(pre['bevel']), step=float(pre['step']))


def insert_row(B, i_m, i_o, cols, sg, reach):
    """a row inserted beside ring i_m (the margin) toward ring i_o (the next ring in front or behind) over the columns cols of
    side sg, `reach` (SL) from the margin. The row starts and ends on the margin itself (a lens): between its ends each quad of
    the band is cut in two along the margin, and the two end quads are cut into a triangle and a quad from the margin's end
    vertex. Returns (new row, margin row) as vertex ids, ends included, or None where the band is not whole."""
    T, form, mesh = B.T, B.form, B.mesh; NT, grid = T.NT, T.grid; col = (lambda j: j) if sg > 0 else (lambda j: NT - j)
    fid = {frozenset(f): k for k, f in enumerate(mesh.faces)}; cols = list(cols)
    M = {j: grid[i_m, col(j)] for j in cols}; O = {j: grid[i_o, col(j)] for j in cols}
    band = lambda a, b: fid.get(frozenset((M[a], O[a], O[b], M[b])))
    if len(cols) < 3 or min(list(M.values()) + list(O.values())) < 0 or any(band(a, b) is None for a, b in zip(cols[:-1], cols[1:])): return None
    X = {}
    for j in cols[1:-1]:
        (xm, thm), (xo, tho) = mesh.vuv[M[j]], mesh.vuv[O[j]]
        t = min(reach / max(abs(xo - xm), 1e-9), BEVEL_ROOM); x, th = xm + t * (xo - xm), thm + t * (tho - thm)
        X[j] = mesh.add_v(form.loft_point(np.array(x), np.array(th)), x, th)
    for a, b in zip(cols[:-1], cols[1:]):
        k = band(a, b); tag = mesh.ftag[k]
        if a in X and b in X:
            mesh.faces[k] = [M[a], X[a], X[b], M[b]]; mesh.add_face([X[a], O[a], O[b], X[b]], tag)
        elif b in X:          # the row leaves the margin at its first vertex
            mesh.faces[k] = [M[a], X[b], M[b]]; mesh.add_face([M[a], O[a], O[b], X[b]], tag)
        else:                 # and comes back to it at its last
            mesh.faces[k] = [M[a], X[a], M[b]]; mesh.add_face([X[a], O[a], O[b], M[b]], tag)
    return [int(v) for v in [M[cols[0]]] + [X[j] for j in cols[1:-1]] + [M[cols[-1]]]], [int(M[j]) for j in cols]


def whole_run(B, i_m, i_o, cols, sg):
    """the longest run of the columns cols of side sg over which the band of quads between rings i_m and i_o is whole (beside
    an eye the patch takes the band's place)."""
    T, mesh = B.T, B.mesh; NT, grid = T.NT, T.grid; col = (lambda j: j) if sg > 0 else (lambda j: NT - j)
    fid = set(frozenset(f) for f in mesh.faces); cols = list(cols); best, run = [], []
    for a, b in zip(cols[:-1], cols[1:]):
        q = (grid[i_m, col(a)], grid[i_o, col(a)], grid[i_o, col(b)], grid[i_m, col(b)])
        run = (run or [a]) + [b] if min(q) >= 0 and frozenset(q) in fid else []
        if len(run) > len(best): best = run
    return best


def build(B):
    """insert the bevel and gap rows (after the template grid, before the slits are cut: the gill cover's flap then takes its
    bevel row with it). Writes B.plates.rows = [dict(name, side, bevel, margin, gap)], B.sharp, B.sink."""
    PL, form = B.plates, B.form; g = B.gill.info
    chain = lambda r: [(int(a), int(b)) for a, b in zip(r[:-1], r[1:])]
    if g is not None:
        cov = next((p for p in form.PLATES if p['name'] == 'gill cover'), None)
        if cov is not None:
            for sg in (1, -1):
                r = insert_row(B, g['i'], g['i'] - 1, range(g['top'], g['bot'] + 1), sg, BEVEL_REACH * cov['bevel'])
                if r is None: continue
                PL.rows.append(dict(name='gill cover', side=sg, bevel=r[0], margin=r[1], gap=None, lens=True, open=True)); B.sharp += chain(r[0])
    if PL.preop is not None:
        p = PL.preop
        for sg in (1, -1):
            cb = whole_run(B, p['i'], p['i'] - 1, p['cols'], sg)          # the bevel row: where the band in front is whole
            r = insert_row(B, p['i'], p['i'] - 1, cb, sg, BEVEL_REACH * p['bevel']) if len(cb) >= LIMB_MIN_COLS else None
            # no opening behind this margin: the gap under the plate's edge is a row of its own, GAP_W behind the margin and
            # GAP_D under the skin there, closing on the margin at both ends
            q = insert_row(B, p['i'], p['i'] + 1, p['cols'], sg, GAP_W)
            if q is None and (r is None or len(cb) < len(p['cols'])): continue      # a margin is a line its whole height, or left to the bake
            m = q[1] if q else r[1]
            # the limb's front: the preopercle is a level bar from its margin to where it rises off the cheek (form.PREOP_LIMB), and the
            # ring in front of the margin lies on that edge: sharp, the limb is a plane of its own between two lines. (Smooth, the limb
            # ran out into the cheek and its margin was a cut: "a crease", ceiling round 4, 5 Dec)
            col = (lambda j: j) if sg > 0 else (lambda j: B.T.NT - j)
            sh = [int(B.T.grid[p['i'] - 1, col(j)]) for j in cb] if len(cb) >= LIMB_MIN_COLS else []
            if min(sh, default=-1) < 0: sh = []
            PL.rows.append(dict(name='preopercle', side=sg, bevel=r[0] if r else None, margin=m, gap=q[0] if q else None, lens=True, shoulder=sh or None))
            B.sharp += chain(sh) if sh else []
            B.sharp += chain(m) + (chain(r[0]) if r else [])
            if q:
                B.sharp += chain(q[0])
                n_ = len(q[0]) - 1
                for k_, v in enumerate(q[0][1:-1], 1): B.sink[int(v)] = GAP_D * float(sstep(min(k_, n_ - k_) / max(EDGE_EASE * n_, 1e-9)))


def edge(B, V):
    """after the snap: a plate's edge is a wall. Each bevel row keeps the height over its margin row that the form gave it on
    the plate's step, and slides along the skin to EDGE_W from the margin: the plate is flat to its edge, the edge a wall over
    the margin (the gill cover's slit, the gap under the preopercle, the fold behind the upper lip under the maxilla), and the
    form's bevel is not baked over it. The outline does not move: no row is raised. Returns V, and writes B.walls: the vertices
    moved onto a wall, whose faces take the cage's own shading in the bake (export: the dense form cannot carry a wall EDGE_W
    wide, its bevel is 0.4 to 1.1 % SL (form.PLATE_SLOPE, checks FM2), and baked over the wall and the flat top beside it that
    bevel was the cage's shape a second time, tilted up to 58 deg: snapper P6 1st percentile 0.804 -> 0.793)."""
    form = B.form; B.walls = set()
    for p in B.plates.rows:
        b, m = p.get('bevel'), p.get('margin')
        if not b or len(b) != len(m): continue
        # the wall comes to its width over EDGE_END pairs from each end of the row: from the end vertices of a row that leaves
        # its margin and comes back to it (a lens: insert_row; those two are the margin's own), from the end pairs of one that
        # runs on as a row of the cage past the plate's end (the maxilla's over the upper lip). At full width from its first
        # pair the wall stood beside a column that has none: a sliver up the snout from the lip's tip, two folds and a crossing
        # with the slit's lining at the ends of a gill cover's row
        pairs = list(zip(b, m))[1:-1] if p.get('lens') else [(vb, vm) for vb, vm in zip(b, m) if vb != vm]
        if not pairs: continue
        vb, vm = (np.array(c, int) for c in zip(*pairs)); n = grad(form.sd_body, V[vm]); d = V[vb] - V[vm]
        dn = (d * n).sum(1, keepdims=True); dt = d - dn * n; L = np.linalg.norm(dt, axis=1, keepdims=True)
        k = np.arange(len(pairs)) + (1 if p.get('lens') else 0); w = sstep(np.minimum(k, k[0] + k[-1] - k) / EDGE_END)      # (a lens: counted from its end vertices on the margin)
        V[vb] = V[vm] + dn * n + dt * (1 - w[:, None] * (1 - np.minimum(1.0, EDGE_W / np.maximum(L, 1e-12)))); B.walls |= set(int(v) for v in vb[w > 1e-6])
        # a margin that is no opening has its gap row behind it: the plate is flat to the margin itself and the wall falls from
        # there into the gap. (With the margin row at the bevel's foot the edge was two shallow slopes into a V: no wall, "a
        # knife-cut slit with no plate relief either side", ceiling rubric grey read of round 1.) Eased in like the wall's width
        if p.get('gap'): V[vm] = V[vm] + w[:, None] * np.maximum(dn, 0.0) * n; B.walls |= set(int(v) for v in vm[w > 1e-6])
        # a margin over an opening (open: the gill cover's flap over its slit) stands up too, and the body's lip under it moves back
        # to SLIT_OPEN behind it: the plate is flat to its edge, and between its edge and the body the opening shows dark
        if p.get('open'):
            V[vm] = V[vm] + (RIM_LIFT * w)[:, None] * np.maximum(dn, 0.0) * n; B.walls |= set(int(v) for v in vm[w > 1e-6])
            p['lip'] = open_slit(B, V, vm, w)
    return V


def open_slit(B, V, vm, w):
    """the body's lip of a slit (gill.build_slits: B under A) moves back along the skin, to SLIT_OPEN behind its flap vertex (the
    margin vertices vm, eased in by w as the row is). Writes B.slit_open: body lip vertex -> how far it moved (SL). Returns the body
    lip vertex under each of vm (-1: none)."""
    lip = {int(a): int(b) for s in getattr(B.gill, 'slits', []) for a, b in zip(s['A'], s['B'])}
    B.slit_open = getattr(B, 'slit_open', {})
    for a, wk in zip(vm, w):
        b = lip.get(int(a))
        if b is None or wk <= 1e-6: continue
        n = grad(B.form.sd_body, V[b][None])[0]; t = np.array([1.0, 0, 0]) - n[0] * n; t /= np.linalg.norm(t) + 1e-12   # rearward along the skin
        d = float(wk) * max(0.0, float((V[a] - V[b]) @ t) + SLIT_OPEN)
        # a form of the cage's own (the dense form has no gutter under the flap): the faces on it keep the cage's shading in the bake,
        # as a wall's do (B.walls; baked from the form they leaned 10 deg and more at the slit's rim: grouper P6_rim 0.996 -> 0.984)
        V[b] = V[b] + d * t - float(wk) * SLIT_SINK * n; B.slit_open[b] = d; B.walls.add(int(b))
    return [lip.get(int(a), -1) for a in vm]


def settle(B, under):
    """after the gaps' depths are known (finish.snap_to_form: under = vertex: how far under the skin it goes, limited by what
    lies under it): a row whose gap is left shallower than GAP_MIN is laid without it, and a row with neither gap nor bevel
    is not laid: its edges are shaded smooth again."""
    keep = []
    for p in B.plates.rows:
        g = p.get('gap')
        if g:
            sunk = sorted(set(v for v in g if v in B.sink))
            if sunk and np.median([under[v] for v in sunk]) < GAP_MIN:
                drop = set(g) if p.get('bevel') else set(g) | set(p['margin'])
                for v in sunk: del B.sink[v]
                B.sharp[:] = [e for e in B.sharp if not (e[0] in drop and e[1] in drop)]
                if not p.get('bevel'): continue
                p['gap'] = None
        keep.append(p)
    B.plates.rows[:] = keep
