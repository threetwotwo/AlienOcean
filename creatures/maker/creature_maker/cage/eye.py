"""Eye: a block of template cells around the record eye, filled with KR rings from the block border to the eye rim, then a
tuck ring that turns the skin into the orbit (a real opening for the eye shells).

Rules: the block takes the columns that pass within the eye margin of the rim, plus one each side; the rings are laid out in
the loft's (x, theta) plane with radial spokes and spaced by length on the skin (no fold possible); the rim lies on the
record eye circle in the side view (EY1); the tuck goes down the eye's axis, scaled to the eye, and stays on its side.
"""
import numpy as np

KR = 4   # rings from block boundary to the eye rim
TUCK_MAX, TUCK_K = 0.012, 0.6   # orbit lining depth: at most 1.2 % SL, and 0.6 eye radii on small eyes
GAP_LO, GAP_HI = 0.6, 2.0    # spoke angle step round the rim, as a multiple of an even step (0.25 up to 23 Dec: two spokes of a trevally ran so close side by side that no loop between them lay open)
RIM_STEP_MAX = 36.0          # DEFAULT (deg): widest step between two rim vertices round the record's eye circle (side view). The skin's
                             # rim in the glTF is the polygon of these vertices: a straight edge over 36 deg cuts 0.049 of the eye's radius
                             # off its round outline (checks.EY3_FLAT_MAX 0.08 is reached at 46 deg). Up to 0.6.x only the spokes' angles in
                             # the loft's plane were held (GAP_LO, GAP_HI): on the circle two rim vertices could stand 60 deg apart (grouper,
                             # 14 vertices), a flat 13 % of the radius deep on the socket's edge (ceiling scores 4 Dec). Only a step over it
                             # is shortened and the others share the difference: a rim already round stays as its patch laid it (holding
                             # every rim to 0.65..1.35 of an even step added 6 folds to a patch squeezed between eye and mouth, barracuda)
MG_K = 0.6   # skin margin kept between the eye rim and the patch border / shared head ring (x eye radius)
ORBIT_FIT = 0.42       # DEFAULT: the two loops on the soft tissue round the eye (its crest and its outer foot) take at most this share of a
                       # spoke (rim to patch border); the loop behind keeps the rest. On a spoke of 0.7 eye radii the outer loop then
                       # lies 0.3 out, where the first head round's ring had its own, so the cells outside the tissue keep their width:
                       # they carry the nostrils of a large-eyed fish (at 0.45 the flashlightfish's were a tenth narrower and took none)
ORBIT_FIT_MIN = 0.25   # DEFAULT: loops squeezed to under this share of their place are not laid on the tissue: that eye keeps even loops (an
                       # eye hard against the mouth's head ring: barracuda, a sixth of the room on two spokes, the rim's seat pulled 1.5 deg
                       # off the aim by the rows crowded there, EA2)


def margin(form): return float(np.clip(MG_K * form.er, 0.003, 0.02))


def rim3(form, sg, ph):
    """the record's eye circle (side view) lifted onto side sg of the loft."""
    qx = form.ex + form.er * np.cos(ph); qy = form.eyy + form.er * np.sin(ph)
    return np.stack([qx, qy, sg * form.z_on(qx, qy)], -1)


def socket_axis(form, sg):
    """the eye's aim on side sg (form.Form._orbit): the orbit lining goes down it. Up to 0.5.x this was the rim's own best
    plane on the loft, which leans up wherever the head falls away above the eye."""
    return form.eye_axis(sg)


def col_dist(B, j, xs, sg):
    """distance (3D, straight) from template column j, sampled at xs, to the eye rim on side sg. One measure for 'this
    column is near the eye', shared by the block (below) and the head ring (mouth.plan), so they agree."""
    R = rim3(B.form, sg, np.linspace(0, 2 * np.pi, 180, endpoint=False))
    P = B.form.loft_point(xs, np.full(xs.shape, B.T.TH[j % B.T.NT]))
    return np.linalg.norm(P[:, None] - R[None], axis=-1).min(1)


def rim_chart(B, sg, n=720):
    """the record's eye circle (side view) lifted onto side sg of the loft and unrolled into the chart."""
    form, chart = B.form, B.chart; ex, eyy, er = form.ex, form.eyy, form.er
    ph = np.linspace(0, 2 * np.pi, n, endpoint=False); qx = ex + er * np.cos(ph); qy = eyy + er * np.sin(ph)
    zz = form.z_on(qx, qy)
    return chart.chart(qx, form.theta_of(qx, qy, sg * zz))


def blocks(B):
    """eye block in template cells: rings sized on the unrolled chart, columns by distance to the rim on the skin.
    Returns [(i0, i1, j0, j1, side)]."""
    T, form, chart = B.T, B.form, B.chart; NU, NT, XS, TH = T.NU, T.NT, T.XS, T.TH; ex = form.ex
    out = []
    for sgn in (1, -1):
        rim = rim_chart(B, sgn); cen = rim.mean(0); ha, hb = np.ptp(rim, 0) / 2
        the = chart.unchart(cen[None], sgn)[1][0]
        lens = chart.len_of(XS, np.full(XS.shape, the))
        i0 = int(np.searchsorted(lens, cen[0] - 1.6 * ha)) - 1; i1 = int(np.searchsorted(lens, cen[0] + 1.6 * ha))
        # columns: every column that passes within the margin of the rim, plus one each side, so the patch sides are
        # columns the head ring does not bend (a side on a bent column is one long edge across the eye, and a block
        # reaching past them has a front side that runs radially away from the eye: both folded the fill)
        i1 = min(i1, NU - 2); xs = np.linspace(T.X0, XS[i1], 400); m = margin(form)
        js = list(range(0, NT // 2 + 1) if sgn > 0 else range(NT // 2, NT + 1))
        dmin = np.array([col_dist(B, j, xs, sgn).min() for j in js])
        near = [j for j, d in zip(js, dmin) if d < m] or [js[int(np.argmin(dmin))]]
        j0, j1 = max(min(near) - 1, js[0]), min(max(near) + 1, js[-1])
        out.append((max(i0, 1), min(i1, NU - 2), j0, j1, sgn))
    return out


UNTANGLE = 0.08        # DEFAULT: the least a triangle between the patch border and the first loop may have, x the middle one there


def untangled(outer, ring, inner, order, least=UNTANGLE):
    """the loop next to the patch border with every quad on both its sides open, whichever way it is cut. Where the border turns a corner
    or doubles back as seen from the eye (a trevally: two border vertices one below the other in front of the eye), the spoke of one
    vertex ran past the other and the skin crossed itself. Only the loop's vertices of such a quad move, square to the edge they stood on
    the wrong side of, and no further than it takes."""
    L = len(ring); m = np.arange(L); n = (m + 1) % L; turn = np.array([[0, -1], [1, 0]], float) * -order; P = np.concatenate([outer, ring, inner]); own = lambda T: (T >= L) & (T < 2 * L)
    need = [least * np.median(np.linalg.norm(a - b, axis=1) * np.linalg.norm(a[n] - a, axis=1)) / 2 for a, b in ((outer, ring), (ring, inner))]
    for _ in range(200):
        still = True
        for o, least_ in zip((0, L), need):
            for T in ([m, L + m, L + n], [m, L + n, n], [n, m, L + m], [n, L + m, L + n]):
                T = np.stack(T, 1) + o; G = np.stack([(P[T[:, (k + 2) % 3]] - P[T[:, (k + 1) % 3]]) @ turn.T / 2 for k in range(3)], 1) * own(T)[..., None]     # how the area grows with each corner
                e, f = P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]; A = -order * (e[:, 0] * f[:, 1] - e[:, 1] * f[:, 0]) / 2; low = A < least_ * (1 - 1e-3)
                if low.any(): still = False; np.add.at(P, T[low], G[low] * ((least_ - A[low]) / ((G[low] ** 2).sum((1, 2)) + 1e-18))[:, None, None])
        if still: break
    return P[L:2 * L]


def build_patches(B):
    """fill each eye block. Writes B.eye = dict(rims=[(side, rim)], tucks=[(rim, tuck)], rings=[...], tissue=[vertices of the
    loops laid on the soft tissue round the eye])."""
    T, form, mesh = B.T, B.form, B.mesh; grid, J = T.grid, T.J
    ex, eyy, er = form.ex, form.eyy, form.er; verts, vuv = mesh.verts, mesh.vuv
    rims, tucks, all_rings, tissue, fits = [], [], [], [], []
    for (i0, i1, j0, j1, sg) in B.blk:
        loop = [(i0, j) for j in range(j0, j1)] + [(i, j1) for i in range(i0, i1)] + \
               [(i1, j) for j in range(j1, j0, -1)] +[(i, j0) for i in range(i1, i0, -1)]
        bidx = [grid[i, J(j)] for i, j in loop]
        L = len(bidx)
        # rings are laid out in the loft's own (x, theta) plane, scaled to the skin at the eye. It is the one map of the
        # skin that never folds (side and socket views are edge-on at a blunt snout or the crown; the unrolled chart
        # shears a round eye into a bean on a deep head), so a layout that does not fold there cannot fold on the skin.
        # Spokes are radial: border vertex m joins the rim point seen at its own angle from the eye centre. Matching by
        # arc-length fraction twisted the spokes wherever the eye is off-centre in its block and folded the rings.
        thc = float(form.theta_of(ex, eyy, sg * form.z_on(ex, eyy)))
        sc = float(np.linalg.norm(form.loft_point(np.array(ex), np.array(thc + 1e-3)) - form.loft_point(np.array(ex), np.array(thc - 1e-3)))) / 2e-3
        view = lambda x, th: np.stack([x - ex, sc * (th - thc)], -1)
        bx = np.array([vuv[k][0] for k in bidx]); bt = np.array([2 * np.pi * j / T.NT for _, j in loop]); Pb = view(bx, bt)
        al = np.unwrap(np.arctan2(Pb[:, 1], Pb[:, 0])); order = 1 if al[-1] > al[0] else -1
        # the angular step is kept within GAP_LO..GAP_HI of an even one: a border that doubles back as seen from the eye
        # would cross spokes, and one long border edge would leave a flat on the rim (the eye must stay round, EY1)
        gap = order * np.diff(np.r_[al, al[0] + order * 2 * np.pi])
        for _ in range(8): gap = np.clip(gap, GAP_LO * 2 * np.pi / L, GAP_HI * 2 * np.pi / L); gap *= 2 * np.pi / gap.sum()
        a2 = al[0] + order * np.r_[0, np.cumsum(gap)[:-1]]; al = a2 + (al - a2).mean()
        # rim on the record eye circle in the side view (EY1): the circle point seen at each spoke angle
        phs = np.linspace(0, 2 * np.pi, 1440, endpoint=False); R3 = rim3(form, sg, phs)
        rv = view(R3[:, 0], form.theta_of(R3[:, 0], R3[:, 1], R3[:, 2])); ar = np.arctan2(rv[:, 1], rv[:, 0])
        pick = np.argmin(np.abs((ar[None] - al[:, None] + np.pi) % (2 * np.pi) - np.pi), 1)
        # and round the circle itself no step between two rim vertices is wider than RIM_STEP_MAX: the loft's plane shears the
        # circle, so even spokes there are not even on it. The order round the eye is kept, so no spoke crosses another
        pc = np.unwrap(phs[pick]); od = 1 if pc[-1] > pc[0] else -1; gp = od * np.diff(np.r_[pc, pc[0] + od * 2 * np.pi])
        cap = max(np.radians(RIM_STEP_MAX), 1.02 * 2 * np.pi / L)                 # never under the even step itself (a rim of 10 vertices or fewer)
        for _ in range(8): gp = np.minimum(gp, cap); gp *= 2 * np.pi / gp.sum()
        p2 = pc[0] + od * np.r_[0, np.cumsum(gp)[:-1]]; p2 = p2 + (pc - p2).mean()
        pick = np.round(p2 / (2 * np.pi) * len(phs)).astype(int) % len(phs); Rb, Rb3 = rv[pick], R3[pick]

        def lift(Q):
            x = np.clip(Q[..., 0] + ex, 1e-4, form.XEND); th = np.clip(Q[..., 1] / sc + thc, *((0, np.pi) if sg > 0 else (np.pi, 2 * np.pi)))
            return form.loft_point(x, th), x, th
        ts = np.linspace(0, 1, 49)
        S3 = lift(Pb[:, None] + ts[None, :, None] * (Rb - Pb)[:, None])[0]       # (L, samples, 3) spokes on the skin
        # ring k sits at k/KR of the spoke's length on the skin
        cl = np.concatenate([np.zeros((L, 1)), np.cumsum(np.linalg.norm(np.diff(S3, axis=1), axis=-1), axis=1)], 1)
        # the soft tissue round the eye (form.ORBIT_TISSUE: a low roll of skin over the orbit's bony margin, part of the loft): the
        # loop next to the rim lies on its crest (the record's orbit radius), the loop behind it on its outer foot (as far outside
        # the crest again) and the first loop half-way from the patch border to that. The roll is the FORM's: the loops lie on it
        # and are shaded smooth, and the bake carries its round. (0.7.0's first head round laid this ring as a bone plate of the
        # cage's own: a sharp margin on the orbit radius and a gap sunk behind it, which the form does not have. Its 20 straight
        # edges read as "a faceted bezel ring", and the bake had to be kept off every face that touched the sunk loop: a flat,
        # darker patch of skin round the eye with the patch's own outline, ceiling read 5 Dec)
        wr = (form.orbit_margin() - 1) * er; fit = np.minimum(1.0, ORBIT_FIT * cl[:, -1] / (2 * wr)); ring = float(fit.min()) >= ORBIT_FIT_MIN
        dk = {}
        if ring:
            dk[3] = cl[:, -1] - wr * fit; dk[2] = cl[:, -1] - 2 * wr * fit; dk[1] = 0.5 * dk[2]
        rings = [bidx]; QS = [Pb]
        along = lambda k: np.array([np.interp(dk[k][m] if ring else k / KR * cl[m, -1], cl[m], ts) for m in range(L)]) if k < KR else np.ones(L)
        for k in range(1, KR + 1):
            tk = along(k)
            Q2 = Pb + tk[:, None] * (Rb - Pb)
            if k == 1: Q2 = untangled(Pb, Q2, Pb + along(2)[:, None] * (Rb - Pb), order)
            P3, qx, qt = lift(Q2)
            if k == KR: P3 = Rb3
            QS.append(Q2); rings.append([mesh.add_v(p, x_, t_) for p, x_, t_ in zip(P3, qx, qt)])
        B.debug(f'eye{sg}', QS=np.array(QS))
        # tuck ring: skin turns into the orbit (a short lining) so the eye shell sits inside a real opening
        # it goes down the socket axis, not straight across the body, and its depth follows the eye size and stops
        # short of the midline: a fixed 1.2 % SL step in z carried the tucks of small eyes set high on the head through
        # the midline into each other (sand diver) and into the gill passage (trumpetfish)
        Rm = np.array([verts[k] for k in rings[-1]]); ax = socket_axis(form, sg)
        depth = min(TUCK_MAX, TUCK_K * er, 0.75 * float((sg * Rm[:, 2]).min()) / max(sg * ax[2], 1e-6))
        tuck = []
        for k in rings[-1]:
            p = verts[k] - depth * ax; tuck.append(len(verts)); verts.append(p)
            qx, qy = p[0] + (ex - p[0]) * 0.18, p[1] + (eyy - p[1]) * 0.18      # lining gets its own UV strip inside the rim
            vuv.append((qx, form.theta_of(qx, qy, sg * 0.5 * abs(p[2]) + sg * 1e-4)))
        rings.append(tuck); tucks.append((rings[-2], tuck))
        for a, b in zip(rings[:-1], rings[1:]):
            for m in range(L):
                q = [a[m], b[m], b[(m + 1) % L], a[(m + 1) % L]]
                mesh.add_face(q if order < 0 else q[::-1], 'eye')
        rims.append((sg, rings[-2])); all_rings.append([list(map(int, r)) for r in rings]); fits.append([round(float(f_), 4) for f_ in fit])
        if ring: tissue += [int(v) for r_ in (rings[2], rings[3]) for v in r_]      # the loops on the roll's outer foot and on its crest
    B.eye = dict(rims=rims, tucks=tucks, rings=all_rings, tissue=tissue, tissue_fit=fits)     # tissue_fit: per spoke, the share of its place the roll's loops keep


EYE_RULE = 0.8         # DEFAULT: visible eye radius / globe radius, the Species records' own eye rule (skeleton.eye._origin: "R = 0.8 orbitR")
LENS_M = 2.55          # DEFAULT: Matthiessen's ratio, retina to lens centre = 2.55 lens radii (old Eyes work: EYELENSOPT, handover/eyes.md)
WINDOW_DOME = 0.05     # DEFAULT (x eye radius): the cornea window's least height over its rim (old Eyes v11 EYEWINDOME 0.05, the flat window)
WINDOW_GAP = 0.05      # DEFAULT (x eye radius): the cornea clears the lens front by this (old eyes.js: cornea thickness EYE_CORT 0.025 + EYE_LENS_GAP 0.02)
IRIS_SEAT = 0.03       # DEFAULT (x eye radius): the iris root lies this far under the rim's edge. The skin's edge lies on the globe: a
                       # root 0.10 under it (up to 0.6.x, the record's eye.groove) showed that much of the orbit lining as a wall round
                       # the iris, the eye a part set into a cut hole (ceiling scores 4 Dec: "socket is a cut hole")
CORNEA_SAG = (0.04, 0.15)   # the cornea's height over its rim, x eye radius: a flat window. Scans: centre minus rim 0.04-0.11 on all 8 scanned
                            # fish, target <= 0.15 (old Eyes v11, handover/eyes.md item 3, scan_eye/builder_vs_scan.txt). Up to 0.7.0 round 1
                            # the window was as high as the globe's own front (0.25-0.30 on every record): "the globe bulges as a near-full
                            # hemisphere, a bubble eye" (ceiling read 4 Dec); HP-EYE-PROUD's 0.40 was the goggles limit, not the target


def optics(EY, r):
    """the eyeball behind a rim of radius r, as heights along the eye's axis over the rim plane (SL). Ported from the old
    Eyes work (HARD_PROBLEMS HP-EYE-PROUD, handover/eyes.md), the look and not the mesh:
      the globe is a sphere of the orbit's radius whose FRONT is shortened by record eye.axial (the retina keeps the back
      half), and the rim is where that front has the visible eye's radius;
      the lens is a ball of record lens_ED, its centre LENS_M lens radii in front of the retina (focus), so it stands
      through the pupil; the pupil (record skeleton.eye.pupil, else pupil_ED) may be wider than the lens: the dark gap round it
      is real (aphakic), or narrower: the iris then lies on the lens;
      the iris is a flat disc just under the rim (IRIS_SEAT), the lens's front standing through it; the cornea is a flat window (old Eyes v11: EYEWINDOME, "window apex from
      the lens sweep"): WINDOW_DOME over its rim, or the lens front plus WINDOW_GAP where that is higher, and never over
      CORNEA_SAG's scan limit: an eyeball whose lens would stand higher sits that much deeper behind its opening (the rim is
      the skin's edge as read on a photo, the globe behind it as large as the eye rule makes it)."""
    # the globe is at least the visible eye / EYE_RULE: on traced records the visible eye (measured on the photo) can be
    # as large as the bony orbit (FishBase), and a globe no wider than its own window is a hemisphere: goggles
    Rg = max(EY['orbit'], r / EYE_RULE); ax = float(np.clip(EY['axial'], 0.55, 1.0)); af = Rg * (2 * ax - 1)
    eq = -af * np.sqrt(1 - (r / Rg) ** 2)                                   # the globe's equator, under the rim plane
    rL = EY['lens_ED'] * Rg; zL = eq - Rg + LENS_M * rL                      # lens radius and centre
    sink = max(0.0, zL + rL + (WINDOW_GAP - CORNEA_SAG[1]) * r); eq -= sink; zL -= sink     # the lens front stays WINDOW_GAP under the highest window
    sag = max(WINDOW_DOME * r, zL + rL + WINDOW_GAP * r)                     # cornea apex over the rim plane
    seat = -IRIS_SEAT * r                                                    # the iris: one flat disc just under the rim
    # the pupil: the record's own (skeleton.eye.pupil, read on photos: a share of the visible eye) or the globe's pupil_ED. It holds
    # the lens where the lens stands through the iris's plane and no more: up to 0.7.0 round 2 it was held 2 % wider than the whole
    # lens, which widened a measured pupil to fit a DEFAULT lens (0.47 of the eye read on photos became 0.52)
    through = rL * np.sin(np.radians(lens_foot(dict(iris_seat=seat, lens_z=zL, lens_r=rL))))      # where the ball stands through the iris's plane
    rp = float(np.clip(EY['pupil_ED'] * Rg if EY.get('pupil') is None else EY['pupil'] * r, 1.02 * through, 0.8 * r))
    return dict(globe_r=float(Rg), lens_r=float(rL), lens_z=float(zL), pupil_r=rp, iris_seat=float(seat), globe_sunk_R=round(float(sink / r), 3),
                cornea_sag=float(sag), cornea_sag_R=round(float(sag / r), 3), lens_under_cornea_R=round(float((sag - zL - rL) / r), 3))


# ---- the eye's parts as meshes: two shells an eye, laid on the rim as built. "Use the eye work from earlier, but make it more
# lightweight" (Gary, 4 Dec): the old eye (viewer pin eyes_v10_snapper) was 37,440 triangles an eye (ball 14,592, cornea 6,912,
# lens 4,416, lens core 11,520); the maker's first port 126 (iris 48, lens 30, cornea 48). Here 2 x rim vertices + 32, 72 at most
# (trevally 72, grouper 60): what read as mesh is in the maps (eye_look/maps.py): the pupil's edge and the limbus's shade are drawn,
# the highlight is the lamps' own on the shell's wet facing (its normals), and no shell edge is ever a silhouette (the cornea's rim
# is clear, the iris root lies under the skin). The one part that IS a silhouette is the lens's front standing through the iris,
# seen from the front and from above: it has the rings.
IRIS_RING = 8          # DEFAULT: vertices of the ring round the pupil (PUPIL_RING), in the iris's own plane. The pupil's edge is drawn round in the
                       # map on the FLAT iris inside it, so it is an ellipse from any side. Up to round 2's first build the iris ran down
                       # to the ball as a funnel (17 deg on the trevally) with the pupil's edge on its wall: from the front that wall is seen
                       # at 6 deg and its few triangles bent the pupil's outline. (12 up to round 2: four of them are now the cornea's)
PUPIL_RING = 1.16      # DEFAULT (x pupil radius): that ring's radius: its straight edges pass 1.07 pupil radii from the middle. Inside the
                       # ring the shell's map is the eye's own plane (a circle on the map is a circle on the eye); outside it the map
                       # follows the rim as built, an oval about the eye's axis, and a circle there comes out as one bent stretch a
                       # triangle. Up to round 2 the ring was the lens's foot (0.34 eye radii) and the pupil's edge (0.47 to 0.6) lay
                       # outside it: off round by 5 % on the trevally, in flats: "a faceted edge with a straight chord" (ceiling read 4 Dec)
LENS_RINGS = ((0.5, 8),)     # DEFAULT: the lens's front inside the pupil's ring, on the lens's own ball: (share of the foot's angle round the
                       # ball, vertices) a ring. One cone of 8 from the pupil's edge to the front (up to 0.7.0 round 1) stood in the views
                       # from the front and from above as "an angular black diamond or hexagon" (ceiling read 4 Dec)
LENS_FOOT = (25.0, 80.0)     # (deg) where the lens's ball stands through the iris's plane, round the ball from its front, at least and at
                       # most: a lens that does not reach the plane still has a front (a low dome), one whose middle is over it no overhang
RING_MAX = 20          # DEFAULT: most vertices of the iris root ring: a rim with more is covered by an even ring of this many
CORNEA_RING = RING_MAX # DEFAULT: most vertices of the cornea's edge, then its apex: one fan. One vertex on each rim vertex's spoke (an even ring
                       # where the rim has more), so the skin's edge lies on the cornea's map as a polygon in the rim's own circle, and the
                       # limbus's shade need be no wider than that polygon's corners are deep (eye_look/maps.py). Up to round 2 it was an
                       # even ring of 12 over a rim of up to 20: the skin's edge wandered 5 % of the radius on the map (trevally; grouper 7 %)
IRIS_POKE = 0.005       # DEFAULT (x eye radius): an iris root that would stand further than this over the skin behind the rim goes down under it (under this nothing shows)
IRIS_OVER = 1.03       # DEFAULT (x rim radius): the iris root lies under the skin's edge, past the rim: nothing but iris shows inside it
LIMBUS_OVER = 1.12     # DEFAULT (x rim radius): the cornea runs on over the skin's edge at least this far, so that its own straight edges lie
                       # outside the limbus's shade, which ends round on the skin (eye_look/maps.py LIMBUS_OUT)
CORNEA_MAP = 1.3       # DEFAULT (x rim radius): the cornea map's edge. The cornea's edge ring lies inside it wherever the rim is oval
                       # (an even ring of 12 round a rim 10 % oval reaches 1.28)
SKIN_CLEAR = 0.012     # DEFAULT (x eye radius): the cornea lies this far over the rim and over the skin under its edge (no z-fight)
WET_DOME = 14.5        # DEFAULT (deg): the eye's wet facing, at the rim: the window's own curve as a lamp sees it (the scans' windows stand
                       # 0.04-0.15 eye radii over their rims, CORNEA_SAG: 14.5 deg at the rim is a cap 0.13 high). It is the iris shell's
                       # NORMALS, not its shape: the iris is flat and opaque, and only an opaque surface can carry a lamp's highlight in
                       # core glTF (a blended film's is cut to its alpha). The flat disc is lit as that dome: shaded round, in grey too
WET_LEAN = (16.0, 4.5) # DEFAULT (deg, toward the snout and up): that facing leans to the front and up, where the light is (art direction, as
                       # the old shine's sun stood in its water window): a lamp above and in front of the viewer makes ONE highlight, at
                       # the pupil's upper edge, and it moves with the view; a fill lamp beside or below the viewer makes none (its mirror
                       # point lies past the rim: a highlight a lamp was "two or three blobs", ceiling read 4 Dec)
IRIS_SHARE = 0.95      # DEFAULT: the iris's own edge, share of the rim's radius; the dark ball shows past it (old eyes.js IRIS_SHARE 0.95)
IRIS_UV = IRIS_SHARE / IRIS_OVER     # radius of the iris's own edge on the eye maps (1 = the iris shell's root)
EDGE_SLOPE = 1.5       # the skin's slope under the cornea's edge is read no steeper than this (height per radius)


def frame(n):
    """the eye's own frame: e1 toward the snout, e2 up, both square to the aim n (the iris designer's x and y, the same on both sides)."""
    n = np.asarray(n, float); n = n / np.linalg.norm(n)
    up = np.array([0.0, 1.0, 0.0]) if abs(n[1]) < 0.95 else np.array([-1.0, 0.0, 0.0])
    e2 = up - (up @ n) * n; e2 /= np.linalg.norm(e2); e1 = np.cross(e2, n)
    return (e1 if e1[0] < 0 else -e1), e2, n


def _middle(x, y):
    """middle of the area of the closed polygon (x, y), and its mean radius about that middle along its length."""
    x1, y1 = np.roll(x, -1), np.roll(y, -1); cr = x * y1 - x1 * y; A = cr.sum() / 2
    cx, cy = ((x + x1) * cr).sum() / (6 * A), ((y + y1) * cr).sum() / (6 * A)
    L = np.hypot(x1 - x, y1 - y); rad = np.hypot(x - cx, y - cy)
    return cx, cy, float(((rad + np.roll(rad, -1)) / 2 * L).sum() / L.sum()), L


def opening(V, rim, n):
    """the eye's opening as built: (centre, radius, side-view radius) of the rim ring. The centre is the middle of the opening's
    AREA in the eye's plane and the radius its mean along the rim's LENGTH. Up to 0.6.x both were plain means over the rim's
    vertices, which crowd where the patch border is near (grouper: 60 deg between two of 14): the centre lay 0.2 eye radii off
    the opening's middle, and round shells about it left the socket open at the front (ceiling scores 4 Dec)."""
    e1, e2, n = frame(n); P = V[rim]; c0 = P.mean(0); d = P - c0
    cx, cy, r, L = _middle(d @ e1, d @ e2); hz = d @ n
    c = c0 + e1 * cx + e2 * cy + n * float(((hz + np.roll(hz, -1)) / 2 * L).sum() / L.sum())
    return c, r, _middle(P[:, 0], P[:, 1])[2]


def rim_loop(V, rim, outer, c, n, sub=8):
    """the rim ring as built, round the eye's axis from centre c: per rim vertex (in order of angle) the angle ph, radius rho, height
    h over the eye's plane and the skin's slope away from the rim (height per radius, to the patch ring outside, on the same spoke);
    and the same along the rim's straight edges (sub points an edge: 'dense'), so a radius can be read at any angle."""
    e1, e2, n = frame(n)
    def polar(P):
        d = P - c; return np.arctan2(d @ e2, d @ e1), np.hypot(d @ e1, d @ e2), d @ n
    ph, rho, h = polar(V[rim]); _, rho3, h3 = polar(V[outer])
    slope = np.clip((h3 - h) / np.maximum(rho3 - rho, 1e-9), -EDGE_SLOPE, EDGE_SLOPE)
    if np.sum((np.diff(np.r_[ph, ph[0]]) + np.pi) % (2 * np.pi) - np.pi) < 0: ph, rho, h, slope = ph[::-1], rho[::-1], h[::-1], slope[::-1]; rim = list(rim)[::-1]
    k = int(np.argmin(ph)); roll = lambda a: np.roll(a, -k, axis=0)
    ph, rho, h, slope, P = roll(ph), roll(rho), roll(h), roll(slope), roll(V[rim])
    t = (np.arange(sub) / sub)[None, :, None]; D = (P[:, None] * (1 - t) + np.roll(P, -1, axis=0)[:, None] * t).reshape(-1, 3)
    dph, drho, dh = polar(D); ds = (slope[:, None] * (1 - t[..., 0]) + np.roll(slope, -1)[:, None] * t[..., 0]).ravel(); o = np.argsort(dph)
    return dict(ph=ph, rho=rho, h=h, slope=slope, dense=(dph[o], drho[o], dh[o], ds[o]))


def _strip(a, b, qa, qb):
    """triangles between ring a (outer) and ring b (inner): vertex ids and their angles round the axis, each ring in rising angle."""
    na, nb = len(a), len(b); j0 = int(np.argmin(np.abs((np.asarray(qb) - qa[0] + np.pi) % (2 * np.pi) - np.pi)))
    A = np.r_[qa, qa[0] + 2 * np.pi]; A = A[0] + np.r_[0, np.cumsum((np.diff(A) + 2 * np.pi) % (2 * np.pi))]; A[-1] = A[0] + 2 * np.pi
    qb = np.roll(qb, -j0); b = list(np.roll(b, -j0)); Bq = np.r_[qb, qb[0]]
    Bq = A[0] + ((Bq[0] - A[0] + np.pi) % (2 * np.pi) - np.pi) + np.r_[0, np.cumsum((np.diff(Bq) + 2 * np.pi) % (2 * np.pi))]; Bq[-1] = Bq[0] + 2 * np.pi
    i = j = 0; out = []
    while i < na or j < nb:
        if j >= nb or (i < na and A[i + 1] <= Bq[j + 1]): out.append([a[i], a[(i + 1) % na], b[j % nb]]); i += 1
        else: out.append([a[i % na], b[(j + 1) % nb], b[j]]); j += 1
    return [[int(v) for v in f] for f in out]


def outer_ring(loop, over, k=RING_MAX):
    """a shell's outer ring, `over` x the rim: (angle, radius, rim radius, lowest and highest rim height, skin slope) per vertex.
    One vertex on each rim vertex's spoke, so the ring runs beside the rim's own edges; a rim of more than k vertices is covered
    by an even ring of k, each vertex as far out as the rim reaches within a step of it (and by 1 / cos(pi / k) more: its
    straight edges stay outside), with the rim's lowest and highest point in that step (a shell under the rim stays under it,
    one over it over it, where the rim leaves the eye's plane)."""
    if len(loop['ph']) <= k: return loop['ph'], over * loop['rho'], loop['rho'], loop['h'], loop['h'], loop['slope']
    dph, drho, dh, ds = loop['dense']; q = -np.pi + 2 * np.pi * np.arange(k) / k; step = 2 * np.pi / k
    near = np.abs((dph[None] - q[:, None] + np.pi) % (2 * np.pi) - np.pi) <= step
    at = lambda v: np.interp(q, dph, v, period=2 * np.pi); ext = lambda v, f: np.array([f(v[m]) for m in near])
    return q, over / np.cos(np.pi / k) * ext(drho, np.max), at(drho), ext(dh, np.min), ext(dh, np.max), at(ds)


def lens_foot(o):
    """where the lens's ball stands through the iris's plane: the angle round the ball from its front (deg), within LENS_FOOT."""
    return float(np.clip(np.degrees(np.arccos(np.clip((o['iris_seat'] - o['lens_z']) / o['lens_r'], -1.0, 1.0))), *LENS_FOOT))


def wet_normals(X, c, e1, e2, n, r):
    """the wet facing at points X of the iris shell: the eye's axis, tilted outward by WET_DOME at the rim (a low cap, even all
    over: any three points give the facing between them exactly) and leaned by WET_LEAN."""
    d = np.atleast_2d(X) - c; K = np.tan(np.radians(WET_DOME)); A = np.tan(np.radians(WET_LEAN))
    N = n[None] + e1[None] * (A[0] + K * (d @ e1) / r)[:, None] + e2[None] * (A[1] + K * (d @ e2) / r)[:, None]
    return N / np.linalg.norm(N, axis=1, keepdims=True)


def shell_meshes(e, loop):
    """the iris (with its pupil and the lens's front) and the cornea of one eye e (eye_row()), as two small meshes: dict(V, F, UV, N,
      rings) each (rings = vertices in each ring, outermost first; the last vertex is the pole).
      The outer rings follow the rim as built (loop = rim_loop()), not a circle of its mean radius: the record's round eye in the
      side view lies on the head as an oval about the eye's own axis (trevally 5 % each way, grouper 13 %). The iris root lies
      under the skin's edge all round, the cornea runs on over it.
      Iris: root -> flat to the ring round the pupil (IRIS_RING, PUPIL_RING) -> rings on the lens's ball (LENS_RINGS) -> the lens's
      front: a low dome inside the pupil, an outline only where the eye is seen from its edge.
      Cornea: its edge over the skin (CORNEA_RING) -> the apex, one fan: a clear window whose curve nothing shows (its normals are
      the cap's).
      UV = the eye's disc, u toward the snout, v up: iris radius 1 = IRIS_OVER x the rim (IRIS_UV = the iris's own edge), cornea
      radius 1 = CORNEA_MAP x the rim.
      N = the facing the light meets: on the iris shell the eye's WET facing (wet_normals: the window's low cap, leaned to the front
      and up; the shell itself is flat and its relief is in eye_normal.png), on the cornea the window's own flat cap."""
    kmax, ki, kc = RING_MAX, IRIS_RING, CORNEA_RING
    e1, e2, n = frame(e['n']); c = np.asarray(e['c'], float); o = e['optics']; r = e['r']
    rad = lambda q: e1 * np.cos(q)[:, None] + e2 * np.sin(q)[:, None]
    P = lambda q, R, z: c + n * np.asarray(z)[:, None] + rad(q) * np.asarray(R)[:, None]
    uv = lambda q, s: np.stack([0.5 + 0.5 * s * np.cos(q), 0.5 + 0.5 * s * np.sin(q)], -1)
    even = lambda k, ph=0.5: -np.pi + 2 * np.pi * (np.arange(k) + ph) / k
    flip = float(np.cross(e1, e2) @ n) < 0                                   # the frame is left-handed on one side of the body

    def mesh(rings, pole):
        """rings = [(q, points, uv, normals)], outermost first; pole = (point, uv, normal)."""
        V, UV, N, F, ids = [], [], [], [], []
        for q, p, t, nn in rings:
            ids.append(list(range(len(V), len(V) + len(q)))); V += list(p); UV += list(t); N += list(nn)
        for (a, b), (ra, rb) in zip(zip(ids[:-1], ids[1:]), zip(rings[:-1], rings[1:])): F += _strip(a, b, ra[0], rb[0])
        V.append(pole[0]); UV.append(pole[1]); N.append(pole[2]); a = ids[-1]
        F += [[a[j], a[(j + 1) % len(a)], len(V) - 1] for j in range(len(a))]
        if flip: F = [f[::-1] for f in F]
        return dict(V=np.array(V).tolist(), F=F, UV=np.array(UV).tolist(), N=np.array(N).tolist(), rings=[len(a) for a in ids])

    # iris: root under the skin's edge (it follows the rim where the rim leaves the eye's plane), down to the lens's ball, the lens's dome
    zL, rL, seat = o['lens_z'], o['lens_r'], o['iris_seat']; q0, R0, rho0, h0, _, sl0 = outer_ring(loop, IRIS_OVER, kmax)
    # where the skin falls so steeply away from the eye that a root laid flat would stand over it (an oval opening beside a horn: the even ring
    # reaches .15 eye radii past the rim, the skin there is down by .11), the root goes down with the skin and stays as far under it
    skin = h0 + (R0 - rho0) * sl0; root = np.where(seat + h0 > skin + IRIS_POKE * r, skin + seat, seat + h0)
    k = 1.0 / (IRIS_OVER * r); wet = lambda X: wet_normals(X, c, e1, e2, n, r); X0 = P(q0, R0, root)
    rings = [(q0, X0, uv(q0, np.minimum(R0 / (IRIS_OVER * rho0), 1.0)), wet(X0))]
    foot = lens_foot(o); qa = even(ki, 0.0); ra = PUPIL_RING * o['pupil_r']; Xa = P(qa, np.full(ki, ra), np.full(ki, seat))
    rings.append((qa, Xa, uv(qa, ra * k), wet(Xa)))                          # the pupil's ring: flat, round, the map true inside it
    for j, (f, kl) in enumerate(LENS_RINGS):
        deg = f * foot; ql = even(kl, 0.5 * ((j + 1) % 2)); rl, zl = min(rL * np.sin(np.radians(deg)), 0.9 * ra), max(zL + rL * np.cos(np.radians(deg)), seat)
        Xl = P(ql, np.full(kl, rl), np.full(kl, zl)); rings.append((ql, Xl, uv(ql, rl * k), wet(Xl)))
    iris = mesh(rings, (c + n * max(zL + rL, seat), (0.5, 0.5), wet(c)[0]))
    # cornea: its edge on the skin outside the rim, its apex as high as the optics' window; its normals a low cap of a sphere over the rim
    sag = o['cornea_sag']; Rs = (r * r + sag * sag) / (2 * sag); cl = SKIN_CLEAR * r
    def capn(q, t): s = np.clip(np.asarray(t) * r / Rs, 0, 0.95); return n * np.sqrt(1 - s * s)[:, None] + rad(q) * s[:, None]
    q0, R0, rho0, _, h0, sl0 = outer_ring(loop, LIMBUS_OVER, kc); t0 = R0 / rho0
    # the edge lies on the skin, but never so low that the shell would cut under the rim on its way in (skin falling steeply away
    # from the eye): from the edge to the apex it passes the rim at 2 x the clearance or more
    f = (R0 - rho0) / np.maximum(R0, 1e-12); z0 = np.maximum(h0 + (R0 - rho0) * sl0 + cl, (h0 + 2 * cl - f * (sag + cl)) / (1 - f))
    cornea = mesh([(q0, P(q0, R0, z0), uv(q0, np.minimum(t0 / CORNEA_MAP, 1.0)), capn(q0, t0))], (c + n * (sag + cl), (0.5, 0.5), n))
    return dict(iris=iris, cornea=cornea)


DOME_SEG, DOME_RINGS = 64, 6     # DEFAULT: the near level's cornea dome: vertices a ring, rings from its foot to its top (even steps of its own turn)


def cap(e, rise):
    """height over the rim's plane and sideways part of the facing, at e rim radii from the middle, on the ball's cap that stands `rise` over a rim of radius 1."""
    Rs = (1 + rise * rise) / (2 * rise); return np.sqrt(np.maximum(Rs * Rs - np.square(e), 0.0)) - (Rs - rise), np.asarray(e) / Rs


def even_rim(loop, q):
    """the rim's radius at the angles q on the even oval the near level draws the skin's edge on (near.round_rims: the same fit through the ring's own vertices)."""
    B = lambda t: np.stack([np.ones_like(t), np.cos(t), np.sin(t), np.cos(2 * t), np.sin(2 * t)], -1); return B(q) @ np.linalg.lstsq(B(loop['ph']), loop['rho'], rcond=None)[0]


def dome_mesh(e, loop, rise):
    """the eye of the near level (22 Dec 2026, "eyes might have regressed too"): one OPAQUE shell with the cornea's own form: it leaves the
    socket under the skin's edge all round and stands `rise` eye radii over it as a piece of a ball, so a head seen from the front has a
    round eye and not a disc in a hole (24 Dec 2026, "a bulbous mucus layer": a live fish's eye bulges, clear to its edge). The iris is drawn on it as it is seen THROUGH the clear dome (the engine's shader shifts it by the dome's depth; a
    viewer without that shader sees it lie on the dome). Opaque, because an engine draws a blended film as a dither in the opaque pass.
      N = the ball's own. UV as the iris shell's (radius 1 = IRIS_OVER x the rim): the eye's own plane
      out to the pupil's ring, turning into the rim's oval at the foot."""
    e1, e2, n = frame(e['n']); c = np.asarray(e['c'], float); r = e['r']; o = e['optics']; dph, drho, dh, _ = loop['dense']
    q = -np.pi + 2 * np.pi * np.arange(DOME_SEG) / DOME_SEG; rho, h = (np.interp(q, dph, v, period=2 * np.pi) for v in (drho, dh))
    rho = even_rim(loop, q)      # (laid on the cage rim's own corners, some 20 uneven ones, the eye's outline was a polygon: 'cut in facets', judge 23 Dec)
    rad = e1 * np.cos(q)[:, None] + e2 * np.sin(q)[:, None]; k = 1.0 / (IRIS_OVER * r); V, UV, N, F = [], [], [], []; a0 = np.arcsin(min(float(cap(IRIS_OVER, rise)[1]), 1.0))
    for t in np.sin(a0 * (1 - np.arange(DOME_RINGS) / DOME_RINGS)) / np.sin(a0):
        R = t * IRIS_OVER * rho; up, out = cap(t * IRIS_OVER, rise); z = o['iris_seat'] + h * t ** 2 + r * float(up); w = np.clip((t - 0.6) / 0.4, 0, 1) ** 2
        s = np.minimum((1 - w) * R * k + w * t, 1.0); d = rad * R[:, None]
        nn = n * np.sqrt(1 - min(float(out), 1.0) ** 2) + rad * float(out); V += list(c + d + n * z[:, None]); UV += list(np.stack([0.5 + 0.5 * s * np.cos(q), 0.5 + 0.5 * s * np.sin(q)], -1)); N += list(nn / np.linalg.norm(nn, axis=1, keepdims=True))
    V.append(c + n * (o['iris_seat'] + rise * r)); UV.append((0.5, 0.5)); N.append(n); m = DOME_SEG
    for a in range(DOME_RINGS - 1):
        for i in range(m): j = (i + 1) % m; F += [[a * m + i, a * m + j, (a + 1) * m + j], [a * m + i, (a + 1) * m + j, (a + 1) * m + i]]
    a = (DOME_RINGS - 1) * m; F += [[a + i, a + (i + 1) % m, len(V) - 1] for i in range(m)]
    if float(np.cross(e1, e2) @ n) < 0: F = [f[::-1] for f in F]
    return dict(V=np.array(V).tolist(), F=F, UV=np.array(UV).tolist(), N=np.array(N).tolist(), rings=[m] * DOME_RINGS)


def redome(e, rise):
    """the same eye with its clear ball `rise` high (eye radii), for an export of a body that stands: the foot stays under the skin's edge."""
    m = e['shells']['dome']; n = np.asarray(e['n'], float); n = n / np.linalg.norm(n); X = np.asarray(m['V'], float); N = np.asarray(m['N'], float); t = np.minimum(2 * np.hypot(*(np.asarray(m['UV'], float) - 0.5).T), 1.0) * IRIS_OVER
    old = float((X[-1] - np.asarray(e['c'], float)) @ n - e['optics']['iris_seat']) / e['r']      # (its top)
    if abs(old - rise) < 1e-6: return
    (z0, _), (z1, out) = cap(t, old), cap(t, rise); X = X + np.outer(e['r'] * (z1 - z0), n); out = np.minimum(out, 1.0)[:, None]; side = N - np.outer(N @ n, n); side /= np.maximum(np.linalg.norm(side, axis=1, keepdims=True), 1e-9)
    N = n * np.sqrt(1 - out ** 2) + side * out; m['V'], m['N'] = X.tolist(), (N / np.linalg.norm(N, axis=1, keepdims=True)).tolist()


PLAIN_SEG, PLAIN_RINGS = 24, (0, 3)     # DEFAULT: level 0's dome: points a ring, and which of the near dome's rings (its foot and half its turn): with its top 72 triangles, as many as the flat iris and its cornea had (checks EX8)


def plain_dome(m, seg=PLAIN_SEG, rings=PLAIN_RINGS):
    """the same dome with few points, for level 0. The engine draws every eye of a style with a clear ball as seen through that ball: the iris lies below the surface by the ball's height there. On level 0 that surface was the
    flat iris shell until 1 Jan 2027: head-on the pupil slid to the front edge and half under it, on every fish, the more the higher its ball (a cowfish's .62)."""
    k = m['rings'][0]; at = np.arange(seg) * k / seg; i = at.astype(int); w = (at - i)[:, None]; o = {}
    for q in ('V', 'UV', 'N'): X = np.asarray(m[q], float); o[q] = np.concatenate([(1 - w) * X[r * k + i] + w * X[r * k + (i + 1) % k] for r in rings] + [X[-1:]])
    o['N'] /= np.linalg.norm(o['N'], axis=1, keepdims=True); F = []; L = len(rings) * seg
    for a in range(len(rings)):
        for b in range(seg): c = (b + 1) % seg; F += [[a * seg + b, a * seg + c, L]] if a == len(rings) - 1 else [[a * seg + b, a * seg + c, (a + 1) * seg + c], [a * seg + b, (a + 1) * seg + c, (a + 1) * seg + b]]
    if np.cross(*(np.asarray(m['V'], float)[m['F'][0][j]] - np.asarray(m['V'], float)[m['F'][0][0]] for j in (1, 2))) @ o['N'][0] * (np.cross(*(o['V'][F[0][j]] - o['V'][F[0][0]] for j in (1, 2))) @ o['N'][0]) < 0: F = [f[::-1] for f in F]
    return dict({q: X.tolist() for q, X in o.items()}, F=F, rings=[seg] * len(rings))


def eye_row(V, rim, outer, n, side, EY, dome=None):
    """one eye from its rim ring as built (outer = the patch ring outside it): placement, optics, shells and map radii."""
    c, r, r_side = opening(V, rim, n)
    e = dict(c=c, n=np.asarray(n, float), r=r, r_side=r_side, side=side); e['optics'] = o = optics(EY, r)
    loop = rim_loop(V, rim, outer, c, n)
    e['shells'] = shell_meshes(e, loop)
    if dome: e['shells']['dome'] = dome_mesh(e, loop, dome)
    k = 1.0 / (IRIS_OVER * r); sag = o['cornea_sag']                      # eye map radius per SL on the iris shell (its root = 1)
    cu = np.array(e['shells']['cornea']['UV'])[:-1] - 0.5; cu = cu[np.argsort(np.arctan2(cu[:, 1], cu[:, 0]))]; d = np.roll(cu, -1, 0) - cu
    edge_in = float((np.abs(cu[:, 0] * d[:, 1] - cu[:, 1] * d[:, 0]) / np.maximum(np.hypot(d[:, 0], d[:, 1]), 1e-12)).min() * 2)
    # where the skin's own edge (the rim polygon, vertices and straight edges) lies on the cornea's map: each rim point through the
    # fan triangle over it. The limbus's shade is at full cover between the two radii and no wider (eye_look/maps.py)
    dph, drho = loop['dense'][:2]; cm = np.array(e['shells']['cornea']['UV'])[:-1] - 0.5; e1, e2, _ = frame(n)
    cp = (np.array(e['shells']['cornea']['V'])[:-1] - c); cp = np.stack([cp @ e1, cp @ e2], -1); oq = np.argsort(np.arctan2(cp[:, 1], cp[:, 0])); cp, cm = cp[oq], cm[oq]
    qa = np.arctan2(cp[:, 1], cp[:, 0]); j = (np.searchsorted(qa, dph, side='right') - 1) % len(qa); j1 = (j + 1) % len(qa)
    P2 = np.stack([drho * np.cos(dph), drho * np.sin(dph)], -1); det = cp[j, 0] * cp[j1, 1] - cp[j, 1] * cp[j1, 0]
    wa = (P2[:, 0] * cp[j1, 1] - P2[:, 1] * cp[j1, 0]) / det; wb = (cp[j, 0] * P2[:, 1] - cp[j, 1] * P2[:, 0]) / det
    sr = 2 * np.linalg.norm(wa[:, None] * cm[j] + wb[:, None] * cm[j1], axis=1)
    e['uv'] = dict(iris_edge=IRIS_UV, pupil=o['pupil_r'] * k, pupil_ring=PUPIL_RING * o['pupil_r'] * k,                                    # the lens shows in the iris's plane as far as it stands through it
                   lens=float(o['lens_r'] * np.sin(np.radians(lens_foot(o)))) * k, lens_r=float(o['lens_r']) * k, rim_iris=1.0 / IRIS_OVER, rim=1.0 / CORNEA_MAP,
                   rim_in=float(sr.min()), rim_out=float(sr.max()),                                # the skin's edge on the cornea map: its innermost and outermost point
                   edge_in=edge_in,                                                                # the cornea map's radius that its shell's straight edges leave inside them
                   cap=float(2 * sag * r / (r * r + sag * sag)))                                   # sine of the cornea cap's tilt at the rim
    return e


def shells(B, V, dome=None):
    """eye shell placement and meshes, seated on each rim ring and aimed down the eye's own axis. The rim lies in the plane
    square to that axis (the form's swelling round the rim carries the skin out to it), so the shells sit true in the opening.
    Up to 0.5.x the aim was the normal of three rim points: the skin's facing at the eye, further up than the skin round it,
    where real eyes aim below it."""
    return [eye_row(V, rim, rings[-3], B.form.eye_axis(sg), sg, B.form.EY, dome) for (sg, rim), rings in zip(B.eye['rims'], B.eye['rings'])]
