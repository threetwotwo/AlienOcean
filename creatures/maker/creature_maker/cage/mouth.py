"""Mouth: a real opening. The lip loop follows the record mouth line (upper lip tip to rictus, lower lip back), concentric loops
carry the skin from the lips out to the shared head ring iK, and the lips roll inward into an oval cavity that runs back to
the pharynx (domed end). Gill passages join the cavity through holes in its side wall (gill.py), which makes the throat.

Rules: loops are laid on the snout chart (polar round the mouth tip: no snout pole); corner fan at each rictus (pinned
spoke between the first loop's neighbours, HP-LIPS lesson); shared head ring (ring iK bends forward round the eye, held
back from the lips); each lip column's lining runs straight in to the first oval behind the rictus (upper lip to the
roof, lower lip to the floor, the corner column a hinge line); the pharynx ends in a dome.
"""
import numpy as np
from ..mesh import relax_rings
from . import eye as eye_mod, gill

GAP, TLIP = 0.0025, 0.003          # DEFAULTS (SL): closed-lip gap at the lip tips (it closes to nothing at the corner) and lip thickness
GAP_THIN = 0.0010                  # DEFAULT (SL): the gap of closed lips that carry rows, where the mouth's faces then cross no more than at GAP
                                   # (cage.build_cage). At GAP a mouth with lip rows was "two tubes with a hard channel between them" (ceiling
                                   # rubric, grey read of head round 1); the old cage's sealed lips kept 0.02 lip heights (LIPS_GAP, LIPS_SEAL).
                                   # Thin on every fish, a lower lip of few chords went through the upper lip's lining beside the corner
                                   # (copper sweeper 14 crossing faces at rest, trumpetfish 6), and one mouth lost its lip rows (flashlightfish)
RICTAL_WALL = 0.35                 # DEFAULT: the rictal fold is sunk at most this share of the lip's thickness: the lining leaves the corner TLIP inside it
                                   # (sunk by the record's whole radius it went through the lining: sweetlips, 12 crossing faces at rest)
RING_TURN = 1.0                    # DEFAULT: the head ring runs back beside the eye by at most this share of the way round the head (45 deg)
CORNER_ROOM = 2.0                  # DEFAULT: ... at least this many lip heights (the lip's at the corner) of it: a grouper's band was jammed against the ring, 1.2 % SL behind its corner
LIP_MG = 0.008                     # shared head ring: margin behind the lip (SL); the eye margin is eye.margin
LIP_ROOM = 1.5                     # DEFAULT: ... and at least this many lip heights, for the lips' rows and the loops behind them (glassy sweeper: a big eye right over the mouth's corner)
SPOKE_BACK = 0.01                  # DEFAULT (SL): the mouth line's direction at the corner is read over its last 1 % SL (plan: the corner column)
NC, ND = 7, 3                      # cavity rings, dome rings
NF = 3                             # rings 1..NF belong to the mouth proper: lip roll, a ring between, first oval T
TUBE_ADD_MAX = 8                   # most tube rings added so a ventral gill leg's hole fits behind the jaw joint (see build_cavity)


class SnoutChart:
    """polar chart centred on the mouth tip M0 on the front disc: radius = disc radius + surface length along the body,
    angle = loft theta. Front-disc points have x < 0, meaning -(1 - f) * disc radius (the UV map uses it).
    A steep mouth line in a deep head is a hook on this chart (damsel: the line's theta runs 170 -> 75 -> 110 deg from the tip
    to the corner as the head deepens under it): loops blended straight from the lip loop to the head ring crossed it, and the
    first loop lay across the slit at the mouth corner (GP0: 14 crossing faces, the torn corner). For such a line the chart's
    angle is turned at each x so that the line's angle runs one way from the tip to the corner (set_seam, turn).
    Only for such a line: a line the loops clear is charted as it lies and every other record's loops stay where they were
    (build_loops; turned whenever its theta ran back at all, a line that wavers by a few degrees moved the loops under the chin
    by 0.2-0.5 % SL: porcupinefish, 24 more crossing faces at the mouth's floor)."""

    def __init__(self, form, chart, y_m0):
        self.form, self.chart, self.y_m0 = form, chart, y_m0; self.M0 = np.array([0.0, y_m0, 0.0])
        thb = np.linspace(0, 2 * np.pi, 721); pb = form.loft_point(np.zeros(thb.shape), thb)
        self._thb = thb; self._angb = np.unwrap(np.arctan2(pb[:, 2], pb[:, 1] - y_m0)); self._rhob = np.hypot(pb[:, 1] - y_m0, pb[:, 2]); self._wx = None; self.turned = False

    def set_seam(self, ML):
        """the mouth line [(x, y)], tip to corner. Its theta along x, and the angle it is charted at when the chart is turned: the
        same, but never running back towards the tip's side of the corner's (the running extreme from the corner forward).
        Behind the corner: no turn. seam_turn: the most the line's theta runs back (rad)."""
        f = self.form; x = np.linspace(max(ML[0, 0], 1e-4), ML[-1, 0], 48); y = np.interp(x, ML[:, 0], ML[:, 1])
        th = np.clip([float(f.theta_of(a, b, f.z_on(a, b))) for a, b in zip(x, y)], SEAM_TH_MIN, np.pi - SEAM_TH_MIN)
        run = np.maximum.accumulate if th[0] >= th[-1] else np.minimum.accumulate; tb = run(th[::-1])[::-1]
        self.seam_turn = float(np.abs(tb - th).max()); self._seam = (x, th, tb)

    def turn(self, on=True):
        """chart the mouth line turned (or as it lies)."""
        self.turned = bool(on and self.seam_turn > 1e-9); self._wx, self._wt, self._wb = self._seam if self.turned else (None, None, None)

    def _turn(self, x, th, inv=False):
        if self._wx is None: return th
        a, b = np.interp(x, self._wx, self._wt), np.interp(x, self._wx, self._wb); t = np.where(th > np.pi, 2 * np.pi - th, th)
        if inv: a, b = b, a                                       # from a (the line as it lies) to b (as it is charted), or back
        w = np.where(t <= a, t * b / a, b + (t - a) * (np.pi - b) / (np.pi - a))
        return np.where(th > np.pi, 2 * np.pi - w, w)

    def rho0(self, th):
        p = self.form.loft_point(np.zeros(np.shape(th)), th); return np.hypot(p[..., 1] - self.y_m0, p[..., 2])

    def disc_theta(self, y, z):
        """loft theta of a front-disc point = that of the disc rim point on the same ray from the mouth tip."""
        # the table runs from 0 to 2 pi and is looked up as it is. (Taken modulo 2 pi its last entry fell back to 0, the
        # lookup then answered 2 pi for every angle, and the lower lip's tip was charted above the mouth: the first loops
        # under the chin started on the wrong side of the lips.)
        a = np.arctan2(z, y - self.y_m0) % (2 * np.pi); return np.interp(a, self._angb, self._thb)

    def _r(self, x, th):
        return self.rho0(th) + self.chart.len_of(np.maximum(x, 1e-9), th)

    def az(self, x, th, f=None):
        x = np.asarray(x, float); th = np.asarray(th, float)
        r = np.where(x > 0, self._r(x, th), (1.0 if f is None else f) * self.rho0(th)); a = self._turn(np.maximum(x, 0.0), th)
        return np.stack([r * np.sin(a), r * np.cos(a)], -1)

    def az_inv(self, XY):
        ch, lp, M0 = self.chart, self.form.loft_point, self.M0
        a = np.arctan2(XY[:, 0], XY[:, 1]) % (2 * np.pi); r = np.hypot(XY[:, 0], XY[:, 1])
        # x by bisection: the radius grows with x along a charted ray (theta follows the turn back at each x)
        # (the rim's radius on the ray, once: it is the ray's own, but on a turned chart, where the ray's theta moves with x and it is read off a table)
        rim = None if self.turned else self.rho0(a); lo = np.zeros(len(r)); hi = np.full(len(r), float(ch.ARCX[-1]))
        for _ in range(40):
            x = (lo + hi) / 2; t = self._turn(x, a, inv=True); far = (np.interp(t, self._thb, self._rhob) if rim is None else rim) + ch.len_of(np.maximum(x, 1e-9), t) > r
            hi = np.where(far, x, hi); lo = np.where(far, lo, x)
        th0 = self._turn(np.zeros(len(r)), a, inv=True); r0 = self.rho0(th0); on = r > r0
        x = np.where(on, (lo + hi) / 2, 0.0); th = np.where(on, self._turn(x, a, inv=True), th0)
        P = lp(np.maximum(x, 1e-6), th); f = np.clip(r / np.maximum(r0, 1e-9), 0, 1)
        D = M0 + f[:, None] * (lp(np.zeros(th.shape), th) - M0)
        return np.where(on[:, None], P, D), np.where(on, x, -(1 - f) * r0), th


def loops_cross(QM, jr, NT):
    """do the loops laid on the chart (rows of chart points from the lip loop out; the left flank: columns 0 .. NT / 2) cross the
    mouth line? The line as the cage has it: the lip loop, its upper half the upper lip (columns 0 .. jr), its lower half the
    lower. The loops over the upper lip (their own segments, and their columns' from loop to loop) must stay clear of the lower
    lip's line and the loops under the lower lip of the upper's, each taken SEAM_CROSS inside its own lip: the two lips are two
    rows of chords along one line and graze each other by less (porcupinefish 0.05 % SL; the damsel's hook 0.12-0.18).
    A lip point can itself lie across the other lip's chords (where one lip cuts a bend of the line): its column starts inside and
    crosses the line once on its way out, which is no hook."""
    d = lambda a, b, c: (b[..., 0] - a[..., 0]) * (c[..., 1] - a[..., 1]) - (b[..., 1] - a[..., 1]) * (c[..., 0] - a[..., 0])
    def inside(C):                   # a lip's line (upper: tip to corner, lower: corner to tip) moved into its own lip: to the left of its run
        e = np.diff(C, axis=0); n = np.stack([-e[:, 1], e[:, 0]], -1); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-12
        m = np.r_[n[:1], n[:-1] + n[1:], n[-1:]]; return C + SEAM_CROSS * m / (np.linalg.norm(m, axis=1)[:, None] + 1e-12)
    def cuts(p, q, C):               # how often each segment p - q crosses the line C
        p, q = p.reshape(-1, 1, 2), q.reshape(-1, 1, 2); r, t = C[None, :-1], C[None, 1:]
        return ((d(p, q, r) * d(p, q, t) < 0) & (d(r, t, p) * d(r, t, q) < 0)).sum(1)
    def within(p, C):                # is each point to the left of the line C (of its nearest stretch): inside that lip
        r, t = C[None, :-1], C[None, 1:]; e = t - r; pp = p[:, None]
        u = np.clip(((pp - r) * e).sum(-1) / np.maximum((e * e).sum(-1), 1e-18), 0, 1); k = np.linalg.norm(pp - (r + u[..., None] * e), axis=-1).argmin(1)
        return d(C[k], C[k + 1], p) > 0
    P = np.array([r[:NT // 2 + 1] for r in QM])
    for cols, C in ((slice(0, jr), inside(P[0, jr:])), (slice(jr + 1, NT // 2 + 1), inside(P[0, :jr + 1]))):
        seg = slice(cols.start, cols.stop) if cols.start == 0 else slice(jr, NT // 2)
        if cuts(P[1:-1, seg], P[1:-1, seg.start + 1:seg.stop + 1], C).any() or cuts(P[1:-1, cols], P[2:, cols], C).any(): return True
        if (cuts(P[0, cols], P[1, cols], C) > within(P[0, cols], C)).any(): return True
    return False


SEAM_CROSS = GAP / 3   # DEFAULT (SL): how far a loop must reach across a lip's line to count as crossing it: a third of the closed lips' gap
SEAM_TH_MIN = 0.09   # DEFAULT (rad, 5 deg): the mouth line's theta is taken no nearer than this to the dorsal or ventral midline (the turn divides by it)


EYE_SPAN = 3         # DEFAULT: the least number of rings an eye's patch spans behind the head ring


class Mouth:
    pass


TONGUE_H = 0.2    # DEFAULT: the tongue (the soft pad over the basihyal, a teleost's whole tongue) stands this share of the mouth's height over the floor at its edges
TONGUE_HALF = 38.0   # DEFAULT (deg round the cavity from the floor's midline): half its width; under gill.FLOOR_DEG, so it runs between the gill holes
TONGUE_STEEP = 0.6   # DEFAULT: ... and at most this share of its own half-width (damsel: 1 % SL high on 1 % SL, its sides folded over 60 deg)
TONGUE_X = (0.12, 0.35)   # DEFAULT: its tip rises over this stretch of the mouth's floor, from the lips (0) to the pharynx (1). Its root runs on into the pharynx floor
                         # (the basibranchials): sunk again, the throat widened behind it (OP4)
TUBE_MG = 0.005    # the cavity tube stays this far inside (SL): the cage skin is faceted and cuts inside the form
SOCKET = 0.7       # DEFAULT, ESTIMATE: an eyeball stands this share of the eye's radius into the head
BELOW_EYES = False # planted fault: the throat always under the eyes
IN_MG = 0.0015     # interior surfaces stay at least this far inside the body (SL); thin snouts and puffer cheeks broke it
MOUTH_WIDE = 0.7   # DEFAULT, ESTIMATE: the first oval behind the rictus is at least this share of the mouth's own width. Sized by the head's section alone it was half as wide as a wide, short mouth, and the lining
                   # turned square across just behind the corner: a flat wall, and in it the throat as a dark hole beside the tongue (clownfish wide open, 29 Dec)
TUBE_END = 0.6     # DEFAULT: the tube's last ring (the pharynx, before its dome) is this share of the first oval behind the rictus in height
                   # and width; between them it narrows evenly, so every ring's wall faces the mouth (OP4). The gullet is the
                   # narrowest part of the cavity; at 1.0 the tube is a straight pipe whose walls are seen edge-on from the mouth


def keep_inside(form, P, step, it=40):
    """move only the points closer than IN_MG to the skin, by repeated small steps inward, until they clear it."""
    P = P.copy()
    for _ in range(it):
        bad = form.sd_body(P) > -IN_MG
        if not bad.any(): break
        P[bad] = step(P[bad])
    return P


def plan(B):
    """lip loop and the shared head ring, before the template grid is built. Clamps the eye blocks to ring iK.
    Writes B.mouth (ML, x_r, iK, jr, snout chart, lip loop LIP3/LIPX/LIPT/LIPF, XK, XK_EYE_SHORT)."""
    T, form, chart = B.T, B.form, B.chart; NT, XS, TH = T.NT, T.XS, T.TH
    M = B.mouth = Mouth()
    ML = np.array(form.MO['line'], float); ML = ML[np.argsort(ML[:, 0])]; M.ML = ML
    x_r, y_r = ML[-1]; M.x_r = x_r
    # first ring kept behind the rictus (rings in front become loops), with room between for the lips' band round the corner and the loops behind it
    lh = max(form.LIPS['up'][0][1], form.LIPS['lo'][0][1]) if form.LIPS is not None else 0.0; iK = M.iK = int(np.searchsorted(XS, x_r + max(0.012, (CORNER_ROOM if B.lips_wanted else 0.0) * lh)))
    # ring iK can be the eye patch's front side; a jaw that reaches back under or past the eye (grouper: eye at 8 % SL, mouth corner at 11) leaves no
    # ring between them, so the patch then runs on to EYE_SPAN rings behind iK (the ring itself is pulled forward in front of the eye, XK below).
    # (Its rear side used to stay where the eye alone put it, in front of iK: a patch with no template under it, sewn to vertices that were not there.)
    B.blk = [(max(i0, iK), max(i1, iK + EYE_SPAN), j0, j1, sg) for (i0, i1, j0, j1, sg) in B.blk]
    y_m0 = float(np.clip(ML[0, 1], form.BOT(0.0) + 0.002, form.TOP(0.0) - 0.002))     # chart centre: the mouth tip
    S = M.snout = SnoutChart(form, chart, y_m0)
    S.set_seam(ML)
    # The lips are sampled by their length on the skin (3D), not in the side view: round the tip the line runs mostly across the
    # body (z), and points even in (x, y) left the jaw's round in plan one chord 2.4 % SL long (trevally's lower lip at its tip)
    sl2 = np.r_[0, np.cumsum(np.linalg.norm(np.diff(ML, axis=0), axis=1))]; ss = np.linspace(0, sl2[-1], 801)
    Pq = np.stack([np.interp(ss, sl2, ML[:, 0]), np.interp(ss, sl2, ML[:, 1])], -1)
    zq = np.where(Pq[:, 0] > 1e-4, form.z_on(np.maximum(Pq[:, 0], 1e-4), Pq[:, 1]), 0.0)
    if form.LIPS is not None and form.LIPS['blunt'] and zq[0] > 1e-4:      # a pout ends in a disc: most of its short mouth runs across that front, which the line as seen from the side does not show
        (x0, y0), n_ = Pq[0], 80; a = np.linspace(0, x0, n_) if x0 > 1e-4 else np.zeros(1); za = form.z_on(np.maximum(a, 1e-4), np.full(len(a), y0))
        Pq = np.r_[np.c_[np.zeros(n_), np.full(n_, y0)], np.c_[a, np.full(len(a), y0)], Pq]; za = np.maximum(za, 0); d_ = min(float(za[0]), 0.98 * float(S.rho0(S.disc_theta(np.array(y0), np.array(za[0]))))); zq = np.r_[np.linspace(0, d_, n_), np.maximum(za, d_), zq]
    sl = np.r_[0, np.cumsum(np.linalg.norm(np.diff(np.c_[Pq, zq], axis=0), axis=1))]

    def seam_at(t): return np.array([np.interp(t * sl[-1], sl, Pq[:, 0]), np.interp(t * sl[-1], sl, Pq[:, 1])])
    def across(t): return float(np.interp(t * sl[-1], sl, zq))
    # The corner column (jr): the ring column the corner's spoke runs to, which splits ring iK between the lips. It is the one that
    # lies straight on from the corner along the mouth line (on the snout chart): behind the corner the rictal fold carries the
    # mouth line on, and the spoke is that fold. The column nearest the corner's own theta, used before, lay 40-67 deg onto the
    # upper lip's side of that line on three of the four test fish (trevally, damsel, snapper; grouper 6): the spoke then bent back
    # round the corner, and the lower lip's side of it was a patch with a re-entrant edge, where the loops laid on it folded over
    # the spoke (trevally, with the lower lip given its own columns: 13 crossing faces at each corner)
    def chart_pt(u, y): return S.az(np.array([u]), np.array([float(form.theta_of(u, y, form.z_on(u, y)))]))[0]
    pc = chart_pt(x_r, y_r); pb = chart_pt(*seam_at(max(0.0, 1 - SPOKE_BACK / sl[-1]))); e = (pc - pb) / (np.linalg.norm(pc - pb) + 1e-12)
    Js = np.arange(2, NT // 2); RJ = S.az(np.full(len(Js), XS[iK]), TH[Js]) - pc
    M.spoke_turn = np.degrees(np.arctan2(e[0] * RJ[:, 1] - e[1] * RJ[:, 0], RJ @ e))
    jr = M.jr = int(Js[np.argmin(np.abs(M.spoke_turn))]); M.jr_theta = float(np.degrees(TH[jr]))
    # Each lip its own columns (the V cut: see below). The upper lip has the ring's columns from the tip to the corner column (jr);
    # the lower lip, those from there to the ventral midline: a corner low on a deep head (snapper, grouper) left it one or two a
    # side, chords of 4.5-7.6 % SL. The lower lip is therefore given LIP_K columns over each of its ring columns, as many as make its
    # chords no longer than the upper lip's (both lips run the same line; at most jr, a corner one column off the midline); its loops
    # keep them out to the last loop, and the band from there to the head ring (and, inside, from the lining's middle ring to the
    # first oval T) takes them back in to the ring's columns (transition_band). The mouth's rows then have N = NT + 2 (LIP_K - 1)
    # (NT / 2 - jr) columns: j <= jr (and N - j) the upper lip, as before; M.COLU[j] is the ring column (fractional) each lies over.
    nlo = NT // 2 - jr
    k_ = M.LIP_K = int(-(-jr // nlo)); m_ = k_ * nlo; N = M.N = 2 * (jr + m_)
    cu = np.r_[np.arange(jr + 1), jr + np.arange(1, m_ + 1) / k_]; M.COLU = COLU = np.r_[cu, NT - cu[1:-1][::-1]]
    M.lipcol = lambda J: (J if J <= jr else jr + (J - jr) * k_) if J <= NT // 2 else N - ((NT - J) if NT - J <= jr else jr + (NT - J - jr) * k_)
    LIP3, LIPX, LIPT, LIPF = [], [], [], []           # per lip column j: 3D point, x (or <0 on the disc), theta, disc fraction
    for j in range(N):
        sg = 1 if j <= N // 2 else -1; jj = j if sg > 0 else N - j
        if jj <= jr: t = (jj / jr) ** B.lean; off = B.lip_gap / 2 * (1 - t ** 2)
        else: t = (N // 2 - jj) / m_; off = -B.lip_gap / 2 * (1 - t ** 2)
        u, y0 = seam_at(t); y = y0 + off
        z = across(t) if t and u < 1e-4 else 0.0; front = t == 0 or u < 1e-4
        if front: th = float(S.disc_theta(np.array(y), np.array(sg * z))); f = float(np.hypot(y - y_m0, z)) / float(S.rho0(np.array(th)))
        if front and (f <= 1 or t == 0):    # lip tips sit on the front disc, on the midline (a pout's lips run on across it)
            LIP3.append(np.array([0.0, y, sg * z])); LIPT.append(th); LIPF.append(f); LIPX.append(-(1 - f) * float(S.rho0(np.array(th))))
        else:
            # (a point of a pout's slit past the front's edge stands on that edge, by the side's rule: charted as a place on the front its angle was another than its neighbour's, the line had a step there, and
            # a hair's change of the outline turned a face at it and took the pout its lips, 28 Dec)
            u = max(u, 1e-6)
            # |z| is the mouth line's own (at y0, not y): the gap opens in y only, so both lips' edges stand at one |z| along the
            # slit. Taken at y the side wall's slope across the gap put the upper lip out over the lower lip (snapper: 0.14 % SL, MO1).
            p = np.array([u, y, sg * float(form.z_on(np.array(u), np.array(y0)))]); th = float(form.theta_of(u, y, p[2]))
            LIP3.append(p); LIPT.append(th); LIPF.append(1.0); LIPX.append(u)
    # The lips once met on one line by laying the upper lip's points over the lower lip's chords (LIP_MEET): with a lower lip of a
    # few columns the closed slit was otherwise a row of dark and pink blocks from the front (export r12-r13), but on a deep head
    # (snapper, grouper: corner 145-160 deg round the section) the lower lip's two chords of 4.5-7.6 % SL made both lips ONE
    # straight line from the tip to the mouth's widest point, the V cut (critiques r0-r3 fault 7; FJ1, FJ2, FJ5). Each lip now has
    # its own columns at the upper lip's spacing, both on the mouth line, and the laying is dropped: matched by x it also pulled a
    # steep line's upper lip in to the lower lip's width further down the line (damsel: 6 crossing faces with the lining at the tip).
    # Round 3 tried, and dropped, before this: the upper lip kept on its round arc over the lower lip's long chords (a dark crescent
    # from the front: the lower lip bounds what the front view sees) and the corner column moved toward the tip (15-659 crossing faces:
    # it bent the spoke further back round the corner, see the corner column above).
    M.LIP3, M.LIPX, M.LIPT, M.LIPF = np.array(LIP3), LIPX, LIPT, LIPF
    # shared head ring (rule): ring iK is both the outer mouth loop and, where the eye is near, the eye patch's front side.
    # In fish the eye often starts in front of the rictus (alfonsino, trevally), so a straight ring would cut through the
    # eye. Per column the ring is pulled forward to where the column first comes within the eye margin of the rim, and held
    # back LIP_MG behind the lips where the column passes them, so the mouth loops keep room. The distance is taken on the skin along
    # the column itself: comparing chart arcs taken at two different x missed columns that graze the eye, and the ring
    # then cut across it (grouper). If both margins cannot hold they shrink in proportion; the ring never enters the eye
    # (letting the lips win put it inside the rim on a snout-tip eye, blenny).
    XK = np.full(NT, XS[iK]); short = []
    mg = max(LIP_MG, LIP_ROOM * lh) if B.lips_wanted else LIP_MG
    ex, eyy, er = form.ex, form.eyy, form.er; m = eye_mod.margin(form)
    xs = np.linspace(min(T.X0, XS[iK]), XS[iK], 400)
    # how far forward a column's ring point may come: to where the column last lies within the margin of the lips themselves, measured over the skin.
    # (It was the x of the lip point of the same number. On a mouth that falls steeply from the tip that point lies far below the column, and the
    # ring over the snout was held back for nothing: flashlight fish, 8 % SL clear of its lips and 2 % SL inside its eye, 109 crossing faces)
    seam3 = np.c_[Pq, zq][::4]; front = min(T.X0, XS[iK]); LIM = np.zeros(NT)
    for jj in range(NT // 2 + 1):
        P = form.loft_point(xs, np.full(xs.shape, TH[jj])); P[:, 2] = np.abs(P[:, 2]); by = np.linalg.norm(P[:, None] - seam3[None], axis=2).min(1) < mg
        LIM[jj] = LIM[-jj] = min(xs[len(xs) - 1 - int(np.argmax(by[::-1]))], max(LIPX[M.lipcol(jj)], 0.0) + mg) if by.any() else front      # (a column that runs along the lips leaves them late)
    for jj in range(NT):
        near = eye_mod.col_dist(B, jj, xs, 1 if jj <= NT // 2 else -1) < m
        if not near.any(): continue
        xl = float(xs[max(int(np.argmax(near)) - 1, 0)])                    # last sample in front of the margin
        xlip = LIM[jj]
        if xl < xlip:
            short.append(jj)
            P = form.loft_point(xs, np.full(xs.shape, TH[jj])); ins = np.hypot(P[:, 0] - ex, P[:, 1] - eyy) < er
            x_rim = float(xs[max(int(np.argmax(ins)) - 1, 0)]) if ins.any() else XS[iK]
            x0 = max(xlip - mg, 0.0); xl = x0 + max(x_rim - x0, 0.0) * mg / (mg + m) if x_rim < xlip + m else xlip
        XK[jj] = min(XK[jj], xl)
    # The ring goes round the eye on a curve, no steeper than RING_TURN: only the columns that graze the eye were pulled, and the next one stood where the
    # ring did without an eye. A big eye left a step of 3.5 % SL there in one column, the loops of the mouth sheared across it and the skin over the
    # nose was creased (bluestripe snapper with its living eye). The columns beside follow as far as their lip lets them.
    def beside(j, b):                    # the farthest back column j may stand next to column b
        q = form.loft_point(np.array([XK[b], XK[b]]), np.array([TH[j], TH[b]])); return XK[b] + RING_TURN * float(np.linalg.norm(q[0] - q[1]))
    if XK.min() < XS[iK]:
        o = int(np.argmin(XK))
        for way in (1, -1, 1, -1):
            for k in range(1, NT):
                j, b = (o + way * k) % NT, (o + way * (k - 1)) % NT
                if XK[j] > beside(j, b): XK[j] = min(XK[j], max(beside(j, b), LIM[j]))
    # ... and it clears the lips between its columns too: past the mouth's corner a chord from a column pulled forward to one that was not cut across the lips'
    # end (flashlight fish, 0.4 % SL clear of it). The forward one steps back as far as the eye lets it
    clear = lambda j, b: float(np.linalg.norm((lambda A, C: (A[None] + np.linspace(0, 1, 9)[:, None] * (C - A)[None]) * [1, 1, 1])(*form.loft_point(XK[[j, b]], TH[[j, b]]))[:, None] - seam3[None], axis=2).min())
    dx = (xs[-1] - xs[0]) / 100; back = False
    for _ in range(100):
        moved = False
        for j in range(NT // 2):
            if clear(j, j + 1) >= mg: continue
            f = min((j, j + 1), key=lambda c: XK[c]); x = min(XK[f] + dx, XS[iK])
            if x > XK[f] and float(eye_mod.col_dist(B, f, np.array([x]), 1)[0]) >= m / 2: XK[f] = XK[-f] = x; moved = back = True
        if not moved: break
    # (... and then those in front of it follow, each to half-way between its neighbours as long as it stands clear of the eye: the whole step in one column, 7 % SL of a flashlight
    # fish's cheek, creased the skin along it)
    eyed = lambda j, x: float(eye_mod.col_dist(B, j, np.array([x]), 1)[0])
    for _ in range(40 if back else 0):
        moved = False
        for j in range(NT // 2 - 1, 0, -1):
            x = 0.5 * (XK[j - 1] + XK[j + 1])
            if x > XK[j] + 1e-4 and eyed(j, x) >= min(m, eyed(j, XK[j])): XK[j] = XK[-j] = x; moved = True
        if not moved: break
    # an eye that lies wholly in front of the head ring (a jaw that reaches back past it): pulled only on the columns that graze the eye, the ring ran
    # back across its rim on the next one. It goes round the whole patch there, half-way on the column outside it, and the rings behind it, to the
    # patch's rear side, close up after it (ring_dx, read by the template)
    M.pull = {}
    if XS[iK] > ex + er + m:
        for i0, i1, j0, j1, sg in B.blk:
            lim = lambda j: LIM[j % NT]; xf = float(XK[[j % NT for j in range(j0 + 1, j1)]].min())
            for j in (j0, j1): XK[j % NT] = min(XK[j % NT], max((xf + ex) / 2, lim(j)))
            for j, b in ((j0 - 1, j0), (j1 + 1, j1)): XK[j % NT] = min(XK[j % NT], max((XK[b % NT] + XS[iK]) / 2, lim(j)))
            for j in range(j0 - 1, j1 + 2):
                for i in range(iK + 1, i1): M.pull[i, j % NT] = float(XK[j % NT] - XS[iK]) * (i1 - i) / (i1 - iK)
    M.XK, M.XK_EYE_SHORT = XK, short


def build_loops(B):
    """concentric loops from the lip loop out to ring iK on the snout chart. Writes M.LIPV, M.MROWS."""
    T, mesh, M = B.T, B.mesh, B.mouth; NT, TH, grid = T.NT, T.TH, T.grid; S, iK, jr, N = M.snout, M.iK, M.jr, M.N
    M.LIPV = LIPV = [mesh.add_v(p, x, t) for p, x, t in zip(M.LIP3, M.LIPX, M.LIPT)]
    KM = max(iK, 3, int(B.form.MO.get('loops', 0))); jc_ = [jr, N - jr]
    # the loops are laid with the lips' N columns out to ring iK: a lower lip column between two ring columns aims at the ring
    # point between them (x and theta in proportion), which only the last band (transition_band) leaves out
    J0 = np.floor(M.COLU).astype(int); fr = M.COLU - J0; J1 = (J0 + 1) % NT
    xK = np.array([mesh.vuv[grid[iK, j]][0] for j in range(NT)]); THc = np.r_[TH, 2 * np.pi]
    xKN = (1 - fr) * xK[J0] + fr * xK[J1]; thKN = (1 - fr) * THc[J0] + fr * THc[J0 + 1]

    def lay():
        Q0 = S.az(np.array(M.LIPX), np.array(M.LIPT), np.array(M.LIPF)); RK = S.az(xKN, thKN)
        QM = [Q0] + [(1 - k / KM) * Q0 + (k / KM) * RK for k in range(1, KM)] + [RK]
        # corner fan (HP-LIPS lesson): at each rictus the loops step straight back from the corner along a pinned spoke, so
        # the first loops go round the corner instead of sliding across the slit
        # the spoke leaves the corner along the slit's outward bisector (a quadratic curve to ring iK), so the first loops
        # wrap round the corner instead of lying over the lip strip (alfonsino: loops crossed the upper lip at the rictus)
        # The spoke is laid twice. First along the slit's own bisector; then, once the loops have relaxed, along the bisector
        # of the first loop's two neighbours of the corner. Upper and lower lip rarely have the same column spacing, so the
        # slit bisector can lie on the chord from the corner to one of those neighbours: a corner triangle with no area, and
        # the lip roll behind it came through the skin at the first degrees of gape (alfonsino: 1.6 deg of margin, now 14)
        lo = [j % N for j in range(jr, N - jr + 1)]                 # the lower lip's columns, corner to corner through the chin
        for aim in (0, 1):
            for jc in jc_:
                P0, R_ = Q0[jc], RK[jc]; d0 = P0 - 0.5 * (Q0[(jc - 1) % N] + Q0[(jc + 1) % N])
                d0 = d0 / (np.linalg.norm(d0) + 1e-12)
                if aim:
                    a, b = QM[1][(jc - 1) % N] - P0, QM[1][(jc + 1) % N] - P0
                    s_ = a / (np.linalg.norm(a) + 1e-12) + b / (np.linalg.norm(b) + 1e-12)
                    if np.linalg.norm(s_) > 0.2: d0 = s_ / np.linalg.norm(s_) * np.sign(s_ @ d0 or 1.0)
                Cc = P0 + d0 * 0.5 * np.linalg.norm(R_ - P0)
                for k in range(1, KM):
                    t = k / KM; QM[k][jc] = (1 - t) ** 2 * P0 + 2 * t * (1 - t) * Cc + t * t * R_
            relax_rings(QM, 60, pin=jc_, graded=True)
            # The chin (the lower lip's side, between the two spokes and ring iK's arc under the corners) is laid as one patch
            # with its whole boundary held: each inner point the spacing-weighted mean of its four neighbours (a discrete harmonic map, which
            # does not fold where the patch's edge does not turn back on itself: the spoke carries the mouth line on, see the
            # corner column in plan). Straight from the lip to the ring, the lower lip's columns next to a corner ran past the
            # corner across the slit (trevally with its own lower lip columns: 90 crossing faces), and relaxed with the loops round
            # the whole mouth to even spacing the dense columns slid round the corner onto the upper lip's side (relax graded:
            # each point keeps the share of the way between its neighbours that the lip loop and the ring give it)
            QM = harmonic_patch(QM, lo)
        return QM
    # the chart is turned for a mouth line that hooks across the loops, and only for one (SnoutChart)
    QM = lay()
    if S.seam_turn > 1e-9 and loops_cross(QM, jr, N): S.turn(); QM = lay()
    QM, on = lip_rows(B, QM); M.lip_rows = on is not None
    B.debug('mouth', QM=np.array(QM))
    MROWS = [LIPV]; KM = len(QM) - 1
    for k in range(1, KM):
        P3, X_, T_ = S.az_inv(QM[k]); MROWS.append([mesh.add_v(p, x, t) for p, x, t in zip(P3, X_, T_)])
    MROWS.append([grid[iK, j] for j in range(NT)])
    for a, b in zip(MROWS[:-2], MROWS[1:-1]): mesh.band(a, b, 'mouth')
    transition_band(mesh, MROWS[-2], MROWS[-1], M.COLU, 'mouth')
    M.MROWS = MROWS
    if M.lip_rows:
        loop = lambda r: [(int(a), int(b)) for a, b in zip(r, r[1:] + r[:1])]
        B.sharp += loop(MROWS[2])                                # the fold behind the lips: a crisp line
        # the rictal fold: behind the corner the two lips' ends run together into one short fold, the mouth line carried on (record
        # mouth.rictalFold.r, form.RICTAL_R). The corner spoke's first vertex, on the lips' crest row, lies in it: sunk by the fold's
        # radius after the snap (B.sink, never more than finish.SINK_SHARE of the way to the lining under it), the spoke a sharp line
        for jc in (jr, N - jr):
            B.sink[int(MROWS[1][jc])] = min(float(B.form.LIPS['rictal_r']), RICTAL_WALL * TLIP); B.sharp += [(int(MROWS[k][jc]), int(MROWS[k + 1][jc])) for k in (0, 1)]
        M.rictal = [[int(MROWS[k][jc]) for k in (0, 1, 2)] for jc in (jr, N - jr)]
        # where the skin behind the fold rises onto a plate (the maxilla over the upper lip), the row on its bevel's top is the
        # plate's free lower margin: sharp, and registered with the other plate rows (cage/plates.py)
        names = [p['name'] for p in B.form.PLATES]
        for sg, cs in ((1, range(0, N // 2 + 1)), (-1, [(N - j) % N for j in range(0, N // 2 + 1)])):
            run = []
            for j in list(cs) + [None]:
                if j is not None and on[j]: run.append(j); continue
                if len(run) >= 2:
                    B.sharp += [(int(MROWS[3][a]), int(MROWS[3][b])) for a, b in zip(run[:-1], run[1:])]
                    B.plates.rows.append(dict(name=names[on[run[0]] - 1], side=sg, bevel=[int(MROWS[3][a]) for a in run], margin=[int(MROWS[2][a]) for a in run], gap=None))
                run = []


def harmonic_patch(QM, cols):
    """the loops' points in columns cols (the first and last of them held, as are the first and last loop) laid as a discrete
    harmonic map: each the weighted mean of its four grid neighbours (one linear solve)."""
    K, C = len(QM), len(cols); idx = {(k, c): i for i, (k, c) in enumerate((k, c) for k in range(1, K - 1) for c in range(1, C - 1))}
    if not idx: return QM
    # weighted by the grid's own spacings (1 / h^2 along the loops and along the columns): the patch is a grid of the lip's spacing by
    # the loops', and the plain mean of four laid it as if its cells were square. A dense lower lip over a deep chin (grouper: lip
    # columns a fifth of the loops' spacing) then had its columns next to the corner pressed onto the spoke, quads of 9-15 deg in
    # the first four loops (P2's 1st percentile 19.6 deg against 20; 28.2 weighted)
    G = np.array([QM[k][cols] for k in range(K)]); hc = np.linalg.norm(np.diff(G, axis=1), axis=2).mean(); hk = np.linalg.norm(G[-1] - G[0], axis=1).mean() / (K - 1)
    wc, wk = 1.0 / max(hc, 1e-12) ** 2, 1.0 / max(hk, 1e-12) ** 2
    A = np.zeros((len(idx), len(idx))); b = np.zeros((len(idx), 2))
    for (k, c), i in idx.items():
        for kk, cc in ((k - 1, c), (k + 1, c), (k, c - 1), (k, c + 1)):
            wt = wk if cc == c else wc; A[i, i] += wt
            if (kk, cc) in idx: A[i, idx[(kk, cc)]] -= wt
            else: b[i] += wt * QM[kk][cols[cc]]
    X = np.linalg.solve(A, b); QM = [q.copy() for q in QM]
    for (k, c), i in idx.items(): QM[k][cols[c]] = X[i]
    return QM


FAN_QUAD_MIN = 30.0   # DEFAULT (deg): two edges of a transition fan make one quad only if no corner of it is sharper (a long fan, the snapper's
                      # 17 lip columns over one ring interval, made slivers of 10-14 deg: two triangles there; checks.P2 reads quads' corners)


def transition_band(mesh, a, b, colu, tag):
    """faces from a row of the lips' columns (a) out to a ring of the template's (b): colu[j] is the ring column (fractional) a[j]
    lies over, whole where a column runs on into the ring. Each ring interval takes the k columns of a over it as a fan: a quad
    across to the next ring vertex in the middle, and on each side the edges of a fanned to their nearer ring vertex two at a time,
    as quads where no corner is sharper than FAN_QUAD_MIN (a triangle otherwise). (A triangle per edge took the trevally's quad share to 0.949 against P2's 0.95.)"""
    n, L = len(a), len(b)
    if n == L: mesh.band(a, b, tag); return
    whole = [j for j in range(n) if abs(colu[j] - round(colu[j])) < 1e-9]

    def sharpest(f):                 # the face's smallest corner (deg), as laid
        P = np.array([mesh.verts[v] for v in f]); m = 180.0
        for c in range(len(f)):
            u, w = P[c - 1] - P[c], P[(c + 1) % len(f)] - P[c]
            m = min(m, float(np.degrees(np.arccos(np.clip(u @ w / (np.linalg.norm(u) * np.linalg.norm(w) + 1e-15), -1, 1)))))
        return m

    def fan(A, Bv, lo, hi):          # the edges A[lo..hi] fanned to Bv, two to a quad where it is no sliver
        i = lo
        while i < hi:
            q = [A[i], Bv, A[i + 2], A[i + 1]] if i + 2 <= hi else None
            if q and sharpest(q) >= FAN_QUAD_MIN: mesh.add_face(q, tag); i += 2
            else: mesh.add_face([A[i], Bv, A[i + 1]], tag); i += 1
    for i0, i1 in zip(whole, whole[1:] + [whole[0] + n]):
        J = int(round(colu[i0])) % L; B0, B1 = b[J], b[(J + 1) % L]; A = [a[i % n] for i in range(i0, i1 + 1)]; k = i1 - i0; h = (k - 1) // 2
        if mesh.verts[B0][2] + mesh.verts[B1][2] < 0: h = k - 1 - h      # (an even number of columns has its triangle on one side: the same side all round, and the chin's net ran lopsided across the midline, a kink under the clownfish's chin, 2 Jan 2027)
        fan(A, B0, 0, h); mesh.add_face([A[h], B0, B1, A[h + 1]], tag); fan(A, B1, h + 1, k)


LIP_FIT = 0.5      # DEFAULT: the lips' band takes at most this share of the way from the lip line to the head ring on its column (the loops behind keep room)
POUT_FIT = 0.7     # DEFAULT: ... round a pout they may take this much of it
LIP_ROW_MIN = 0.0015   # DEFAULT (SL): a lip lower than this on a column is not given rows of its own there (a beak, a tube mouth's rim)
LIP_SAG = 0.35     # DEFAULT: the lip loop (its points and the middles of its chords) may lie this share of the lip's height off the mouth line (trevally 0.28, damsel 0.22; snapper 0.48, grouper 0.52)
LIP_SPACE = 0.5    # DEFAULT: neighbours on a lip row lie at least this share of their distance on the lip line apart (trevally 0.9; damsel 0.15)
RISE_TOP = 0.9     # DEFAULT: the row behind the fold lies where the skin has risen this share of the way back out of it (onto the plate over the lip: its bevel's top)
RISE_SPAN = 0.02   # DEFAULT (SL): ... looked for no further than this behind the fold (the fold's far side + a plate's bevel)
RISE_MIN = 0.0015  # DEFAULT (SL): a rise lower than this behind the fold is no plate's edge, and its row is not registered as one (checks.PL1_STEP_MIN
                   # 0.12 % SL at RISE_TOP of the rise): round the mouth corner the fold runs out, and a buried strip of a plate behind it has no step


RISE_BARE = 0.6    # DEFAULT: with no plate behind the fold the third row lies this share of the fold's own distance behind it at most
FAN_W = 2.0        # DEFAULT: beside the mouth corner the ways out from the lip fan round it over this many lip heights of the lip
WAY_OWN = 0.35     # DEFAULT: a way out from the lip counts while the lip's nearest point is no further from its own start than this share of how far out it is
WAYS = 6           # DEFAULT: ways followed per lip column: the rows' lines are read off these, and the columns set on them
LOOPS_TURNED = 0   # DEFAULT: a mouth whose loops would turn a face over behind its lips lays no lip rows
LOOPS_LEAST = 3    # DEFAULT: ... but first the loops behind the lips are made fewer, down to this many
STEP_LEAST = 0.3            # DEFAULT: a column of the lips' rows stands at least this share of the mean step from the next
WAY_ON = (0.4, 0.2, 0.0, -0.2, -0.4, -0.7)   # DEFAULT: behind the lips' rows a column goes straight on over this share of its way to the head ring, then bends to it (under 0: it comes in square to the ring over that share of it, as over a snout whose lips run nearly along the ring's columns)


def lip_ways(B, u, up):
    """the ways out from one lip over the skin, from the points at the shares u of the lip's columns (0 .. the corner's; up: the upper lip, tip to corner,
    else the lower): square to the lip along it, straight on behind the corner, and turning evenly from the one to the other over the last FAN_W lip
    heights. A lip is a band round the end of a slit, and its rows are the slit's own outline moved out.
    -> (chart points (ways, steps, 2), skin points (.., 3), step length, which way a row round the lip runs at each)"""
    from ..form import LIP_END
    form, M, S = B.form, B.mouth, B.mouth.snout; unit = lambda v: v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-15)
    cols = np.arange(M.jr + 1) if up else np.arange(M.N // 2, M.jr - 1, -1); L3 = np.array(M.LIP3)[cols]; k = np.arange(len(cols))
    P = np.stack([np.interp(u, k, L3[:, i]) for i in range(3)], -1); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; dist = L[-1] - L
    H = float(form.lip_at(P[-1:] + [[1e-4, 0, 0]])[1][0]) / LIP_END; W = min(FAN_W * H, 0.5 * dist[0])
    # the lip's own way toward the corner, read over half a lip's height (at the snout's midline the lip runs straight across)
    at = lambda a: np.stack([np.interp(a, L, P[:, i]) for i in range(3)], -1); a0 = np.clip(L - H / 4, 0, L[-1] - H / 2); T = unit(at(a0 + H / 2) - at(a0)); T[0] = [0, 0, 1]

    # followed on the snout chart, whose own stretch at each point turns a step over the skin into a step on it
    # (between two columns: straight across the chart. Angle and radius taken in proportion swung round the chart's middle beside the tip, up to
    # 1.2 lip heights off the lip where the line falls steeply from it: flashlight fish, glassy sweeper and triggerfish laid no lips for that)
    XC = S.az(np.array(M.LIPX)[cols], np.array(M.LIPT)[cols], np.array(M.LIPF)[cols]); XY = np.stack([np.interp(u, k, XC[:, i]) for i in (0, 1)], -1); h = 2e-4

    def tangents(XY):                # the skin's point under a chart point, and how it moves with it (along the chart's two axes, read outward from the midline)
        n = len(XY); W_ = np.r_[XY, XY + [h, 0], XY + [0, h], XY - [0, h]]; W_[:, 0] = np.maximum(W_[:, 0], 0.0); Q = S.az_inv(W_)[0].reshape(4, n, 3); return Q[0], (Q[1] - Q[0]) / h, (Q[2] - Q[3]) / (2 * h)

    def solve(E1, E2, D):            # the chart step whose move over the skin is nearest to D
        a, b, c = (E1 * E1).sum(1), (E1 * E2).sum(1), (E2 * E2).sum(1); p, q = (E1 * D).sum(1), (E2 * D).sum(1); det = np.maximum(a * c - b * b, 1e-12); return np.stack([(c * p - b * q) / det, (a * q - b * p) / det], -1)
    Q, E1, E2 = tangents(XY); n = unit(np.cross(E2, E1)); T = unit(T - (T * n).sum(1, keepdims=True) * n)      # (the chart's axes: out to the left flank, and up)
    out = unit(np.cross(T, n)) * (1.0 if up else -1.0); out *= np.sign(out[0, 1] * (1 if up else -1) or 1.0); turn = np.clip(1 - dist / max(W, 1e-9), 0, 1)[:, None] * np.pi / 2
    D = out * np.cos(turn) + T * np.sin(turn); hs = form.LIPS['up' if up else 'lo'][0]; m = 40; ds = (1.6 * float(max(hs)) + RISE_SPAN) / m      # past the lip, its fold and a plate's bevel
    run = T * np.cos(turn) - out * np.sin(turn); PS, CH = [Q], [XY]
    for _ in range(m):
        st = solve(E1, E2, D); mv = E1 * st[:, :1] + E2 * st[:, 1:]; XY = XY + ds * st / (np.linalg.norm(mv, axis=1, keepdims=True) + 1e-12); XY[0, 0] = 0.0; XY[:, 0] = np.maximum(XY[:, 0], 0.0)
        q, E1, E2 = tangents(XY); D = unit(q - Q); Q = q; PS.append(Q); CH.append(XY)
    PS, CH = np.array(PS).transpose(1, 0, 2), np.array(CH).transpose(1, 0, 2); CH[0, :, 0] = 0.0; PS[0, :, 2] = 0.0; return CH, PS, ds, run


def along(P, foot, a, run):
    """which of a row's points P (one per way out from the lip, a: how far out along it, foot: its start on the lip) stand on the row: inside a bend of
    the lip, or under a narrow chin, the ways from its two sides meet, and a way followed past there stands on the other side's ground: the line through
    all of them ran back on itself in a loop. Kept are those that have their own foot still nearest (within WAY_OWN), and that go on the way the row runs. (The two ends stay.)"""
    n = len(P); d = np.linalg.norm(P[:, None] - foot[None], axis=2); near = np.linalg.norm(foot[d.argmin(1)] - foot, axis=1); ok = near <= WAY_OWN * a + 1e-4; ok[[0, -1]] = True
    keep = [0]
    for i in range(1, n):
        if not ok[i]: continue
        while len(keep) > 1 and (P[i] - P[keep[-1]]) @ (run[i] + run[keep[-1]]) <= 0:      # it lies behind the last: of the two the one that is nearer to its own foot's stands
            if i < n - 1 and near[i] / a[i] > near[keep[-1]] / a[keep[-1]]: break
            keep.pop()
        else: keep.append(i)
    return np.array(keep)


def quads(G):
    """per quad of a ring stack G (rings from the lip out, columns, 2) its least corner as an area: under 0 where it is turned over"""
    G = np.asarray(G)
    cr = lambda a, b: a[..., 0] * b[..., 1] - a[..., 1] * b[..., 0]; a, b = G[:-1], np.roll(G[:-1], -1, 1); c, d = np.roll(G[1:], -1, 1), G[1:]
    return np.minimum.reduce([cr(b - a, d - a), cr(c - b, a - b), cr(d - c, b - c), cr(a - d, c - d)])


def turned_over(QS):
    """how many of a ring stack's quads are turned over: two of their corners at least (one alone is a dent)"""
    G = np.array(QS); cr = lambda a, b: a[..., 0] * b[..., 1] - a[..., 1] * b[..., 0]; a, b = G[:-1], np.roll(G[:-1], -1, 1); c, d = np.roll(G[1:], -1, 1), G[1:]
    return int((sum((x <= 0).astype(int) for x in (cr(b - a, d - a), cr(c - b, a - b), cr(d - c, b - c), cr(a - d, c - d))) >= 2).sum())


def untangle(G, still, it=40):
    """rights the turned quads of a ring stack whose first and last rings (and columns still) hold: each inner point beside one goes, of the places round it,
    to the one where the least of its four quads is largest. -> (rings, how many quads stay turned)"""
    G = G.copy(); K, L = G.shape[:2]; a = np.arange(16) * np.pi / 8; way = np.concatenate([np.c_[np.cos(a), np.sin(a)] * f for f in (1.0, 0.5, 0.2, 0.05)])
    for _ in range(it):
        bad = np.argwhere(quads(G) <= 0)
        if not len(bad): break
        moved = False
        for k, j in sorted(set((int(k) + dk, (int(j) + dj) % L) for k, j in bad for dk in (0, 1) for dj in (0, 1))):
            if not 0 < k < K - 1 or still[j]: continue
            c = [(j - 1) % L, j, (j + 1) % L]; N9 = G[k - 1:k + 2][:, c]; q = G[k, j] + way * np.linalg.norm(N9 - G[k, j], axis=2)[[0, 1, 1, 2], [1, 0, 2, 1]].mean()
            T = np.repeat(N9[None], len(q) + 1, 0); T[1:, 1, 1] = q
            cr = lambda a, b: a[..., 0] * b[..., 1] - a[..., 1] * b[..., 0]; A, B_, C, D = T[:, :-1, :-1], T[:, :-1, 1:], T[:, 1:, 1:], T[:, 1:, :-1]
            least = np.minimum.reduce([cr(B_ - A, D - A), cr(C - B_, A - B_), cr(D - C, B_ - C), cr(A - D, C - D)]).reshape(len(T), -1).min(1); b = int(least.argmax())
            if least[b] > least[0] + 1e-15: G[k, j] = q[b - 1]; moved = True
        if not moved: break
    return list(G), int((quads(G) <= 0).sum())


def ease(QS, it=60, pin=(), again=2):
    """evens the inner rings of a ring stack (as mesh.relax_rings; first and last fixed, columns pin fixed) without ever turning a quad over: a point keeps its
    place where the step would leave the least of the four quads round it smaller than it was and turned. The lips' band stands out into the
    patch behind the mouth's corner, and there an unguarded mean (relax_rings, harmonic_patch) slides across it.
    -> (rings, how many quads are turned at the end)"""
    G = np.array(QS); K, L = G.shape[:2]; hc = np.linalg.norm(G - np.roll(G, -1, 1), axis=2).mean(); hk = np.linalg.norm(G[-1] - G[0], axis=1).mean() / (K - 1); wc, wk = 1 / max(hc, 1e-12) ** 2, 1 / max(hk, 1e-12) ** 2
    still = np.zeros(L, bool); still[list(pin)] = True; least = quads
    around = lambda A: np.minimum.reduce([A[:-1], A[1:], np.roll(A[:-1], 1, 1), np.roll(A[1:], 1, 1)]); room = 0.1 * hc * hk; now = least(G)
    for i in range(it):
        for odd in (0, 1):           # every second point of a checkerboard: a point's neighbours stand while it moves
            T = (wk * (G[:-2] + G[2:]) + wc * (np.roll(G[1:-1], 1, 1) + np.roll(G[1:-1], -1, 1))) / (2 * (wk + wc)); mv = ((np.arange(1, K - 1)[:, None] + np.arange(L)) % 2 == odd) & ~still
            G2 = G.copy(); G2[1:-1][mv] += 0.6 * (T - G[1:-1])[mv]
            while True:
                nx = least(G2); bad = mv & (around(nx) < np.minimum(around(now), room) - 1e-15)
                if not bad.any(): break
                G2[1:-1][bad] = G[1:-1][bad]; mv = mv & ~bad
            G, now = G2, nx
    was = int((now <= 0).sum()); G, bad = untangle(G, still)
    return (G, bad) if not was or not again else ease(G, it, pin, again - 1)      # (righted places give the ones beside them room, and stand crooked until they are evened)


def lip_rows(B, QM):
    """the lips as rows (old cage MOUTH_LIPS: "a band of skin along the mouth line becomes the two lips: the band's edge is the
    groove behind each lip, set the record's lip height from the mouth line").
    Three lines run round each lip: its crest (where its flank starts to fall into the fold), the fold's bottom (the lip's height
    from the mouth line, form.lip_at: the cage's rows lie on the form's own lines, so the snap gives them the lip's shape), and,
    where a plate lies behind the fold, the top of its bevel (over the upper lip the maxilla's free lower edge, cage/plates.py).
    They are followed outward from the lip itself (lip_ways), and the columns stand on each of them at the shares of its length they
    have on the lip: evenly, round the corner too. (To 25 Dec 2026 each column kept the path the loops gave it, which aims at a column of
    the head's ring. The ring has none just where the mouth line runs on, so the columns came to the corner at the angle of whichever stood
    nearest: crowded on one side of it. Of 32 fish 13 folded over there and 19 laid no lips at all for want of room.)
    The loops behind run evenly from there to the head ring.
    Returns (rows, on): on[j] the plate number the rise row lies on at column j (0: bare skin); (QM, None) for a record with no
    lips, lips too low for rows, a lip loop that leaves the mouth line (LIP_SAG) or columns too close to carry them (LIP_SPACE)."""
    form, M, S = B.form, B.mouth, B.mouth.snout; NT = M.N; jr = M.jr         # the lips' columns (plan)
    if form.LIPS is None or not B.lips_wanted: return QM, None
    from ..form import LIP_CREST
    # the lip loop must follow the mouth line for rows to follow the lips: a lower lip of two chords (before each lip had its own
    # columns, plan: a mouth corner low on the head) cut half a lip height inside the line, and rows on the form's lips then stood
    # over a lip line sunk under them (snapper, grouper: crossing faces at the corner). Such a mouth keeps its plain loops; its lips
    # are in the form and the bake only
    P0 = np.array(M.LIP3, float); P0[:, 2] = np.abs(P0[:, 2]); P0 = np.r_[P0, (P0 + np.roll(P0, -1, axis=0)) / 2]
    d, H, _ = form.lip_at(P0); M.lip_sag = float((d / np.maximum(H, 1e-9)).max())
    if M.lip_sag > LIP_SAG: return QM, None
    if form.LIPS['blunt']: return pout_rows(B, QM)
    KM = len(QM) - 1; rows = [np.array(QM[0]).copy() for _ in range(KM + 2)]; rows[-1] = np.array(QM[-1]).copy(); on = np.zeros(NT, int); M.lip_space = np.inf
    ring = rows[-1][:NT // 2 + 1]; ra = np.arctan2(ring[:, 0], ring[:, 1]); o = np.argsort(ra); rr = np.hypot(ring[:, 0], ring[:, 1])
    for up in (True, False):
        cols = np.arange(jr + 1) if up else np.arange(NT // 2, jr - 1, -1); nc = len(cols) - 1; u = np.linspace(0, nc, WAYS * nc + 1)
        CH, PS, ds, run = lip_ways(B, u, up); arc = ds * np.arange(CH.shape[1]); A = np.zeros((3, len(u))); pl = np.zeros(len(u), int); steps = np.zeros(len(u))
        shp = PS.shape[:2]; F = PS.reshape(-1, 3); d, H, _ = form.lip_at(F); r = (d / np.maximum(H, 1e-9)).reshape(shp); d = d.reshape(shp)
        PT, ids, _ = form.plates(F); e = (PT + form.lips(F)).reshape(shp); ids = ids.reshape(shp)
        rad = np.hypot(CH[..., 0], CH[..., 1]); past = rad >= np.interp(np.arctan2(CH[..., 0], CH[..., 1]), ra[o], rr[o])
        for i in range(len(u)):
            room = arc[int(np.argmax(past[i]))] if past[i].any() else 2 * arc[-1]      # the skin there is before the head ring (at least)
            top = max(int(np.argmax(d[i])), 1)                                         # a way that comes to the middle between two parts of the lip ends there
            def reach(v, v0, i0=0):              # arc at which v first comes to v0 along the way (from sample i0 on)
                w = v[i0:top + 1] >= v0; q = i0 + int(np.argmax(w)) if w.any() else top
                return arc[q] if q == i0 or not w.any() else arc[q - 1] + ds * (v0 - v[q - 1]) / max(v[q] - v[q - 1], 1e-12)
            a_f = reach(r[i], 1.0); a_c = reach(r[i], LIP_CREST)
            if a_f > LIP_FIT * room: a_f = LIP_FIT * room; a_c = LIP_CREST * a_f      # the loops behind keep room: the lip's rows close up
            if a_f < LIP_ROW_MIN: return QM, None
            # behind the fold the skin rises again: onto the bare skin, or on up a plate's bevel (the maxilla over the upper lip)
            i_f = min(int(np.searchsorted(arc, a_f)), top); i_s = int(np.searchsorted(arc, a_f + RISE_SPAN)); e_f = float(np.interp(a_f, arc, e[i])); e_t = float(e[i][i_f:max(i_s, i_f + 1) + 1].max())
            a_r = min(reach(e[i], e_f + RISE_TOP * (e_t - e_f), i_f), a_f + LIP_FIT * (room - a_f)) if e_t > e_f else 0.0; a_r = max(a_r, a_f + 0.1 * (room - a_f))
            q = int(ids[i][min(int(np.searchsorted(arc, a_r)), len(arc) - 1)])
            if up and q and e_t - e_f >= RISE_MIN and form.PLATES[q - 1]['name'] == 'maxilla': pl[i] = q      # (the maxilla alone has its free edge over a lip; a cheek bone's front is buried there: trevally)
            else: a_r = a_f + min((room - a_f) / (KM - 1), RISE_BARE * a_f)      # bare skin behind the fold: no margin to carry
            A[:, i] = a_c, a_f, max(min(a_r, arc[top]), a_f + 0.1 * a_f)
        w = 2 * WAYS; A[2] = A[1] + np.convolve(np.pad(A[2] - A[1], w, mode='edge'), np.ones(2 * w + 1) / (2 * w + 1), 'valid')      # (the third row runs smooth: a plate's bevel that comes and goes made a saw of it, whose teeth turned faces over)
        lip = np.interp(np.arange(nc + 1), u, np.r_[0, np.cumsum(np.linalg.norm(np.diff(PS[:, 0], axis=0), axis=1))])
        st = np.diff(lip); lip = np.r_[0, np.cumsum(np.maximum(st, STEP_LEAST * st.mean()))]      # (two of a small mouth's columns may meet at the tip: on the rows round it they stand apart)
        for k in range(3):
            at = lambda X: np.stack([[np.interp(A[k, i], arc, X[i, :, c]) for c in range(X.shape[2])] for i in range(len(u))])
            line, L3 = at(CH), at(PS); keep = along(L3, PS[:, 0], A[k], run); line, L3 = line[keep], L3[keep]; L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(L3, axis=0), axis=1))]; want = lip / lip[-1] * L[-1]
            M.lip_space = min(M.lip_space, float(L[-1] / lip[-1])); q = np.stack([np.interp(want, L, line[:, c]) for c in (0, 1)], -1)
            if k == 2: on[cols] = pl[keep[np.clip(np.searchsorted(L, want), 0, len(keep) - 1)]]
            rows[k + 1][cols] = q
    if M.lip_space < LIP_SPACE: return QM, None
    j = np.arange(1, NT // 2); on[jr] = 0; on[NT - j] = on[j]
    for k in (1, 2, 3): rows[k][NT - j] = rows[k][j] * [-1, 1]
    # the loops behind the lips, from the rise row out to the head ring: each column goes on the way it came and bends to its ring point
    # (straight on over less of its way where that would turn faces over: a chin with little room under the corner, grouper)
    n_ = min(KM - 2, B.loops_most or KM); p, q = rows[3], rows[-1]; w = p - rows[2]; w = w / (np.linalg.norm(w, axis=1, keepdims=True) + 1e-12) * np.linalg.norm(q - p, axis=1, keepdims=True); best = None
    t_ = np.roll(q, -1, axis=0) - np.roll(q, 1, axis=0); square = np.stack([-t_[:, 1], t_[:, 0]], -1); square *= np.sign(((p - q) * square).sum(1).sum())      # square to the ring, inward
    square = square / (np.linalg.norm(square, axis=1, keepdims=True) + 1e-12) * np.linalg.norm(q - p, axis=1, keepdims=True)
    # ... and with fewer loops where the head ring stands close behind the lips and as many as the head has rings in front of it would lie turned over in there
    for n_ in range(n_, min(LOOPS_LEAST, n_) - 1, -1):
        for go in WAY_ON:
            c = p + go * w if go > 0 else q - go * square if go else 0.5 * (p + q)
            c[:, 0] = np.where(p[:, 0] >= 0, np.maximum(c[:, 0], 0.5 * p[:, 0]), np.minimum(c[:, 0], 0.5 * p[:, 0]))      # (under a narrow chin the two sides' ways meet at the midline)
            back, bad = ease([(1 - t) ** 2 * p + 2 * t * (1 - t) * c + t * t * q for t in np.arange(n_ + 1) / n_], pin=(jr, NT - jr)) if n_ > 1 else ([p, q], 0)
            # (both flanks alike: righted point by point the two came out different, one clean and one not)
            half = quads(back) <= 0; h_ = NT // 2; a_ = np.arange(NT); a_ = np.where(a_ > h_, NT - a_, a_) if half[:, :h_].sum() <= half[:, h_:].sum() else np.where((a_ < h_) & (a_ > 0), NT - a_, a_)
            back = [np.where((np.arange(NT) == a_)[:, None], b_, b_[a_] * [-1, 1]) for b_ in back]; bad = int((quads(back) <= 0).sum()); over = turned_over(rows[:3] + back)
            if best is None or (over, bad) < best[1]: best = (back, (over, bad))
            if not bad: break
        if not best[1][0]: break
    back = best[0]; M.loops_turned = best[1][0]
    if M.loops_turned > LOOPS_TURNED: return QM, None
    return rows[:3] + back, on


def pout_rows(B, QM):
    """the lips' rows of a mouth at the end of a pout (record lips.tall): the same three lines as lip_rows, set on the ways the plain loops already go. Round a disc a few lip heights across, with an edge to
    it, ways followed square out from the lip run together and cross; the loops' own are laid as one patch and do not. The loops behind share the rest of each way evenly."""
    form, M, S = B.form, B.mouth, B.mouth.snout; NT, KM = M.N, len(QM) - 1; n_ = max(KM - 2, 1); Q = np.array(QM)
    from ..form import LIP_CREST
    t = np.linspace(0, KM, 24 * KM + 1); k = np.minimum(t.astype(int), KM - 1); W = Q[k] + (t - k)[:, None, None] * (Q[k + 1] - Q[k])      # (step, column, 2)
    P = np.array(S.az_inv(W.reshape(-1, 2))[0]).reshape(W.shape[:2] + (3,)); P[0] = M.LIP3; arc = np.r_[np.zeros((1, NT)), np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=2), axis=0)]
    A = P.copy(); A[..., 2] = np.abs(A[..., 2]); d, H, _ = form.lip_at(A.reshape(-1, 3)); r = np.maximum.accumulate((d / np.maximum(H, 1e-9)).reshape(arc.shape), axis=0); a = np.zeros((3, NT))
    for j in range(NT):
        a[0, j], a[1, j] = (float(np.interp(v, r[:, j] + 1e-9 * np.arange(len(t)), arc[:, j])) for v in (LIP_CREST, 1.0)); room = arc[-1, j]
        if a[1, j] > POUT_FIT * room: a[0, j] *= POUT_FIT * room / a[1, j]; a[1, j] = POUT_FIT * room
        a[2, j] = a[1, j] + min((room - a[1, j]) / (n_ + 1), RISE_BARE * a[1, j])
    if a[1].min() < LIP_ROW_MIN: return QM, None
    at = lambda v: np.stack([[np.interp(v[j], arc[:, j], W[:, j, c]) for c in (0, 1)] for j in range(NT)])
    rows = [Q[0], at(a[0]), at(a[1])] + [at(a[2] + (arc[-1] - a[2]) * i / n_) for i in range(n_)] + [Q[-1]]
    if (quads(rows) <= 0).any():      # (at the disc's edge the chart has a corner; both flanks alike)
        still = np.zeros(NT, bool); still[[M.jr, NT - M.jr]] = True; G = np.array(untangle(np.array(rows), still)[0]); j = np.arange(1, NT // 2); G[1:-1, NT - j] = G[1:-1, j] * [-1, 1]; rows = list(G)
    M.lip_space, M.loops_turned = 1.0, turned_over(rows); return (rows, np.zeros(NT, int)) if M.loops_turned <= LOOPS_TURNED else (QM, None)


def raise_tongue(CR, x0, x1):
    """the floor of the mouth carries the tongue: a low rounded pad on the midline with a free tip behind the lower teeth and a furrow
    along each side (the floor's own height there), running on into the pharynx floor behind. The lining's own vertices: no new faces."""
    st = lambda a, b, x: (lambda u: u * u * (3 - 2 * u))(np.clip((x - a) / (b - a), 0, 1)); out = []; feet = []
    for P in CR:
        n = len(P); P = P.copy(); d = np.abs(np.arange(n) - n // 2); s = (P[:, 0] - x0) / (x1 - x0)
        # angle from the floor's midline by the share of the lower half's own arc (rows of the lips' columns are not even round the ring)
        q = np.linalg.norm(np.diff(P, axis=0), axis=1); arc = np.r_[0, np.cumsum(q)]; a = np.abs(arc - arc[n // 2]) / (0.5 * (arc[-1] + np.linalg.norm(P[0] - P[-1]))) * 180.0
        w = np.where(d < n // 2, np.cos(np.clip(a / max(TONGUE_HALF, a[n // 2 + 3]), 0, 1) * np.pi / 2) ** 1.2, 0.0)      # three columns a side at least: on a tall narrow floor one column alone was a ridge
        on = w > 1e-6; half = np.abs(P[on, 2]).max(initial=0.0); h = min(TONGUE_H * np.ptp(P[:, 1]), TONGUE_STEEP * half)
        edge = [k for k in range(n) if not on[k] and (on[(k + 1) % n] or on[k - 1])]      # the floor at the tongue's own edges: it stands on that, whatever the V between them
        if edge: P[:, 1] += np.where(on, np.maximum(P[edge, 1].mean() + h * w - P[:, 1], 0.0), 0.0) * st(TONGUE_X[0], TONGUE_X[1], s)
        out.append(P); feet.append(edge)
    return out, feet


def throat_room(form, x, ym, ex, eyy, er, z_eye):
    """half height and half width of the throat's oval at x, its middle at ym. The eyes (ex, eyy, radius er, their sockets reaching in to z_eye) stand on either side of it: it may pass below
    them or between them, whichever leaves it more room. (Below them only, a fish with a big low eye right behind its mouth had a throat 0.6 % SL tall: the palate came through its floor at
    15 degrees, and its mouth was held to that. Sergeant major, 24 Dec)"""
    _, a_, b_ = form.sec(x); hc, wc = min(0.32 * a_, form.TOP(x) - 0.012 - ym, ym - form.BOT(x) - 0.012), 0.48 * b_
    if abs(x - ex) >= er * 1.2: return hc, wc
    low, mid = min(hc, eyy - er - 0.008 - ym), min(wc, z_eye)
    return (low, wc) if BELOW_EYES or low * wc >= hc * mid else (hc, mid)


def behind_lips(form, x, y, w, corner):
    """the throat's half width at x, y, just behind the lips: the head's own share of it (w), and no narrower than MOUTH_WIDE of the mouth's half width at its corner, as far as the head has room. -> half width"""
    return max(w, min(MOUTH_WIDE * corner, float(form.z_on(np.array([x]), np.array([y]))[0]) - TUBE_MG))


def build_cavity(B):
    """lip roll, mouth lining in to the first oval, oval rings back to the pharynx, domed end; holes in the side wall where
    the gill passages join. Writes M.CROWS, M.DOME, M.gut, M.HOLES ({side: (cells, loop)}, see gill.holes), M.NF."""
    T, form, mesh, M = B.T, B.form, B.mesh, B.mouth; NT, J = T.NT, T.J; jr, LIP3, N = M.jr, M.LIP3, M.N
    ex, eyy, er = form.ex, form.eyy, form.er
    x_back = max(B.rec['gill_u'] - 0.03, M.x_r + 0.05)
    x_c0 = float(LIP3[:, 0].mean()) + 0.004; y_l = float(LIP3[:, 1].mean())

    z_eye = float(form.z_on(np.array([ex]), np.array([eyy]))[0]) - SOCKET * er      # the socket's inner wall
    w_c = float(np.abs(LIP3[[jr, N - jr], 2]).mean())      # half the mouth's width, at its corners

    def oval(x):
        c, a_, b_ = form.sec(x); s_ = np.clip((x - x_c0) / (x_back - x_c0), 0, 1); s_ = s_ * s_ * (3 - 2 * s_)
        ym = (1 - s_) * y_l + s_ * (c - 0.12 * a_)          # the pharynx lies low in the head, under the eyes and brain
        hc, wc = throat_room(form, x, ym, ex, eyy, er, z_eye); near_eye = x > ex - 1.2 * er
        wc = wc if near_eye else behind_lips(form, x, ym, wc, w_c)      # (until the eyes stand in its way)
        if TAPER:        # behind the first oval the throat narrows evenly from it (TUBE_END)
            k_ = 1 - (1 - TUBE_END) * np.clip((x - TAPER[0]) / (x_back - TAPER[0]), 0, 1); hc, wc = min(hc, k_ * TAPER[1]), min(wc, k_ * TAPER[2])
        return ym, max(hc, 0.003), max(wc, 0.004)
    TAPER = []

    def cav_ring(x, ps=2 * np.pi * np.arange(NT) / NT):
        ym, hc, wc = oval(x)
        R = np.stack([np.full(len(ps), x), ym + hc * np.cos(ps), wc * np.sin(ps)], -1)
        cen = np.array([x, ym, 0.0])
        return keep_inside(form, R, lambda P: cen + (P - cen) * 0.97)
    # The mouth proper (rule): each lip column runs straight in to its own point on the first oval T, just behind the
    # rictus. The upper lip takes the arc above the rictus height and the lower lip the arc below, so the two linings part
    # at the lips (palate and floor) and the corner column is a hinge line with room on both sides. Before, the rings were
    # spread evenly back to the pharynx: the lining left the lips along the lips, in needle faces under the cheek skin,
    # which folded or crossed the skin at the first degrees of gape (27 of 37 species).
    x_t = min(M.x_r + 2 * TLIP, 0.5 * (M.x_r + x_back)); ym, hc, _ = oval(x_t)
    ps_r = float(np.arccos(np.clip((LIP3[jr, 1] - ym) / hc, -0.8, 0.8)))

    def frac(cols):          # arc-length share along the lip: 0 at the tip, 1 at the corner
        d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(LIP3[cols], axis=0), axis=1))]; return d / d[-1]
    ps = np.zeros(N); ps_even = 2 * np.pi * np.arange(NT) / NT; ps_even[ps_even > np.pi] -= 2 * np.pi
    for sg in (1, -1):
        up = [j % N for j in (range(0, jr + 1) if sg > 0 else range(N, N - jr - 1, -1))]
        lo = list(range(N // 2, jr - 1, -1) if sg > 0 else range(N // 2, N - jr + 1))
        ps[up] = sg * ps_r * frac(up); ps[lo] = sg * (np.pi - (np.pi - ps_r) * frac(lo))
    # the lining keeps the lips' N columns in to its middle ring; the first oval T has the ring columns (those of the lips' columns
    # that lie on one), and the band between takes them in (transition_band)
    ps[N // 2] = np.pi; TRN = cav_ring(x_t, ps); whole = [M.lipcol(Jc) for Jc in range(NT)]; TR = TRN[whole]; ps = ps[whole]
    # Structure rule: the throat narrows from the mouth. Each ring behind T lies inside the one in front of it, seen along the
    # body, so its wall faces the mouth: it is seen and lit through the open lips. The oval follows the head's own section,
    # which grows behind the rictus, and a tube sized by it widened behind T (trevally: half-width 0.019 SL at T, 0.022 at
    # the joint, 0.032 at the pharynx): T was a waist, the throat behind it was hidden from the open mouth (4 % of its sky,
    # occlusion at the floor from T back) and its rim stood in the open mouth as the hard edge of a black cut-out, with the
    # floor's rise to the joint as a box step under it (export r8). Checked by OP4.
    TAPER[:] = (x_t,) + tuple(oval(x_t)[1:])

    def toward_t(P):         # bring lining points inside along their own line to T: the columns keep their order
        P = P.copy()
        for _ in range(40):
            bad = form.sd_body(P) > -IN_MG
            if not bad.any(): break
            P[bad] += 0.1 * (TRN[bad] - P[bad])
        return P
    # the roll leaves the lip half-way between straight in and its line to T, so the lining is a lip thickness under the
    # skin. Near the lip tips, where the lip is closer to the axis than a lip is thick, it turns toward T instead (straight
    # in would cross to the other side), and on a very small mouth it is never longer than 0.4 of the way to T.
    D = TRN - LIP3; ld = np.linalg.norm(D, axis=1, keepdims=True); cy = form.sec(np.clip(LIP3[:, 0], 0, form.XEND))[0]
    r0 = np.hypot(LIP3[:, 1] - cy, LIP3[:, 2])[:, None]
    D = D / ld - np.array([form.radial(p) for p in LIP3]) * np.clip(r0 / (2 * TLIP), 0, 1)
    lip_in = toward_t(LIP3 + np.minimum(TLIP, 0.4 * ld) * D / np.linalg.norm(D, axis=1, keepdims=True))

    CR = [lip_in] + [toward_t(lip_in + (TRN - lip_in) * k / (NF - 1)) for k in range(1, NF - 1)]
    # Behind T the tube runs evenly back to the pharynx; its first ring takes up half the turn from T's columns to even
    # ones. Where the orbit squeezes the tube (a slender head: less than the tube's own height left under the eye), that
    # ring stands far enough back for the gill holes, two rings on, to open behind the orbit: the passage ran through
    # the eye socket (trumpetfish).
    # Structure rule: enough tube rings behind the jaw joint for the gill hole to lie in the side wall. The hole has one cell
    # less than its slit has edges; a slit with a ventral leg puts its leg's cells forward along the lower side wall, one tube
    # band each, and only bands behind the joint can take them (the floor in front moves with the jaw). With the fixed
    # NC rings (3 bands behind the trevally's joint for a 7-edge leg) the leftover cells went round the ring instead: the
    # hole took the whole side wall from roof to floor, the two passages filled the pharynx and met on the midline in a thin
    # septum, seen through the open mouth as two black tabs (export r8). Rings are added until the leg fits (OP5).
    n_ = NC - NF - 1
    x_4 = x_t + (x_back - x_t) / (n_ + 1); squeezed = (eyy - er - 0.008) - (form.BOT(ex) + 0.012) < 2 * 0.32 * form.sec(ex)[1]
    g_ = B.gill.info; leg = (g_['ne'] - g_['nj']) if g_ and g_.get('ia') is not None else 0
    if leg:
        x_ap = float(B.T.XS[g_['ia']]); xj = float(B.rec['jaw_joint'][0])
        for n_try in range(n_, n_ + TUBE_ADD_MAX + 1):
            xs_ = [x_4 + (x_back - x_4) * k / n_try for k in range(n_try + 1)]; xrow_ = [np.nan] * 4 + xs_; cg_ = n_try + 2; fit_ = 0
            while cg_ - 1 - fit_ >= 2 and xrow_[cg_ - 1 - fit_] >= xj and xrow_[cg_ - fit_] >= x_ap: fit_ += 1
            n_ = n_try
            if fit_ >= leg: break
    k_g = n_ - 2                                    # of the tube rings after the first, the one the hole band starts on
    if squeezed: x_4 = min(max(x_4, (n_ * (ex + 1.2 * er) - k_g * x_back) / (n_ - k_g)), x_back - 0.01 * n_)
    TUBE = [TR, cav_ring(x_4, 0.5 * (ps + ps_even))] + [cav_ring(x_4 + (x_back - x_4) * k / n_) for k in range(1, n_ + 1)]
    if squeezed: BACK = TUBE[1:]; relax_rings(BACK, 20); TUBE = [TR] + BACK      # the first tube ring holds its place
    else: relax_rings(TUBE, 20)
    # relaxing can carry a ring out through a hollow in the profile, and so can the straight wall between two rings
    # (small mouth, deep throat: rabbitfish). Rings shrink until they and the middle of each wall are inside.
    for _ in range(40):
        ok = True
        for k in range(1, len(TUBE)):
            for Q in (TUBE[k], 0.5 * (TUBE[k - 1] + TUBE[k])):
                bad = form.sd_body(Q) > -TUBE_MG
                if bad.any() and k < len(TUBE) - 1: c = TUBE[k].mean(0); TUBE[k][bad] = c + (TUBE[k][bad] - c) * 0.95; ok = False
        if ok: break
    CR += TUBE
    T_, FEET = raise_tongue(CR[1:], float(LIP3[:, 0].mean()), x_back); CR = [CR[0]] + T_
    CROWS = [M.LIPV] + [[mesh.add_v(p, np.nan, np.nan) for p in R_] for R_ in CR]
    # the furrow along each side of the tongue is a crease by design (the tongue's side against the jaw's wall): its edges, for checks OP3
    M.FURROW = [(int(CROWS[k + 2][(c + d) % NT]), int(CROWS[k + 3][(c + d) % NT])) for k in range(len(FEET) - 1) if len(CROWS[k + 2]) == len(CROWS[k + 3]) == NT for c in FEET[k] for d in (-1, 0, 1)]
    # the pharynx ends in a dome (quarter-circle rings), not a flat fan: a flat end is a 90 degree crease
    Rb = CR[-1].copy(); cb = Rb.mean(0); db = 0.5 * min(np.ptp(Rb[:, 1]), np.ptp(Rb[:, 2]))
    DOME = []
    for k in range(1, ND + 1):
        ph_ = k / (ND + 1) * np.pi / 2
        DOME.append([mesh.add_v(cb + (p - cb) * np.cos(ph_) + np.array([db * np.sin(ph_), 0, 0]), np.nan, np.nan) for p in Rb])
    gut = mesh.add_v(cb + np.array([db, 0, 0]), np.nan, np.nan)
    HOLES = gill.holes(B, [np.nan] + [float(R_[:, 0].mean()) for R_ in CR], n_ + 2)     # {side: (cells, loop)}, planned with the slit
    hole_cells = set(c for cells, _ in HOLES.values() for c in cells)
    for c_ in range(len(CROWS) - 1):
        if len(CROWS[c_]) != len(CROWS[c_ + 1]): transition_band(mesh, CROWS[c_], CROWS[c_ + 1], M.COLU, 'cavity'); continue
        L_ = len(CROWS[c_])
        for j in range(L_):
            if (c_, j) in hole_cells: continue
            mesh.add_face([CROWS[c_][j], CROWS[c_ + 1][j], CROWS[c_ + 1][(j + 1) % L_], CROWS[c_][(j + 1) % L_]], 'cavity')
    for a, b in zip([CROWS[-1]] + DOME[:-1], DOME): mesh.band(a, b, 'cavity')
    mesh.fan(DOME[-1], gut, 'cavity')
    M.CROWS, M.DOME, M.gut, M.HOLES, M.NF = CROWS, DOME, gut, HOLES, NF
