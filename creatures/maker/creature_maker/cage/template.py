"""The designed quad template: NU rings along the body by NT columns round it, evaluated on the loft in (x, theta).

Features cut holes in the template (eye blocks, the rings in front of the mouth) and fill them with their own designed
patches, so every feature keeps the template's edge flow at its border.
"""
import numpy as np

NU, NT = 50, 36                 # rings along the body, columns round the section (16 per side + 2 midline columns)
TAIL_TONGUE = 0.9               # DEFAULT, ESTIMATE from photos: the skin's tongue on the tail reaches this share of the body end's half height past its corners
TAIL_BACKSET = 0.001            # DEFAULT (SL): ... whose corners lie this far in front of the old straight edge
TAIL_RING = 0.015               # DEFAULT (SL): over the peduncle's close (form.tail_close) rings lie no further apart than this. On the 50
                                # rings alone the close was one band 2.9 % SL long (the rings thin out toward the tail): the section fell by
                                # 88 % between two rings, a boxy stub (critique r0 fault 2). Halved, the close's smooth curve lies on 4-5
                                # chords (checks TJ1 reads the area on 0.5 % SL slices); at 0.8 % SL the 12 rings more (+600 triangles)
                                # took the pectoral fins' ray tubes out of the LOD0 budget (checks.LOD0_TRIS)
TAIL_EDGE_RING = 0.005          # DEFAULT (SL): ... and the last band, the one onto the trailing edge, is cut into pieces no longer than this:
                                # the half-width comes in to HW_MIN flat at the edge (form._closing), and on one chord 1.5 % SL long that
                                # arrival was a straight 33-43 deg wedge onto the welded edge, a chisel in the caudal close-up (round 1 grey
                                # read). Two rings more (+144 triangles)


class Template:
    def __init__(self, form):
        self.NU, self.NT = NU, NT
        self.X0, self.X1 = 0.004, form.XEND - 0.004
        s = np.linspace(0, 1, NU); xs = self.X0 + (self.X1 - self.X0) * (0.5 * s + 0.5 * s ** 1.9)   # denser at the head
        # ... and dense again over the peduncle's close: the template's own rings stay where they are (the head's features keep
        # their rings), the bands behind the close's start are cut into TAIL_RING pieces
        x_run = form.XEND - getattr(form, 'tail_close', 0.0); out = [xs[0]]
        for a, b in zip(xs[:-1], xs[1:]):
            k = int(np.ceil((b - a) / (TAIL_EDGE_RING if b >= self.X1 - 1e-9 else TAIL_RING))) if b > x_run else 1
            out += list(a + (b - a) * np.arange(1, k + 1) / k)
        self.XS = np.array(out); self.NU = len(self.XS)
        self.TH = np.linspace(0, 2 * np.pi, NT, endpoint=False)
        self.grid = -np.ones((self.NU, NT), int)

    def J(self, j): return j % self.NT

    def blk_col(self, j, sg):
        """column index unwrapped for a block on side sg (right-side blocks may run past NT)."""
        return j if sg > 0 or j >= self.NT // 2 else j + self.NT


def build_grid(B):
    """template vertices and body quads outside the feature holes. Reads B.blk, B.mouth.iK, B.mouth.XK, B.gill.ring_dx, B.gill.col_dth, B.plates.ring_dx, B.plates.col_dth."""
    T, form, mesh = B.T, B.form, B.mesh; NU, NT, XS, TH, grid = T.NU, T.NT, T.XS, T.TH, T.grid
    blk, iK, XK = B.blk, B.mouth.iK, B.mouth.XK
    col_dth = lambda i, j: B.gill.col_dth(i, j) + B.plates.col_dth(i, j)     # the gill V's ventral column, the preopercle's lower limb's column
    ring_dx = lambda i, j: B.gill.ring_dx(i, j) + B.plates.ring_dx(i, j) + B.mouth.pull.get((i, j), 0.0)      # the slit's ring on the cover edge, a ring on the preopercle's limb, the rings beside an eye in front of the mouth's corner

    def in_block(i, j):
        for (i0, i1, j0, j1, sg) in blk:
            if i0 < i < i1 and j0 < T.blk_col(j, sg) < j1: return True
        return False
    for i, x in enumerate(XS):
        if i < iK: continue                       # in front of the rictus: replaced by the loops round the mouth
        for j, th in enumerate(TH):
            if in_block(i, j): continue
            if i == NU - 1 and j > NT // 2:          # the trailing edge: the two flanks meet on the fin's plane (build_tail_edge)
                grid[i, j] = grid[i, NT - j]; continue
            xx = XK[j] if i == iK else x + ring_dx(i, j)
            th = th + col_dth(i, j)                 # the gill V bends one ventral column (gill.plan_leg), the preopercle one more (plates.plan_lower)
            p = form.loft_point(np.array(xx), np.array(th))
            if i == NU - 1: p = np.array(p, float); p[2] = 0.0
            grid[i, j] = len(mesh.verts); mesh.verts.append(p); mesh.vuv.append((xx, th))
    for i in range(NU - 1):
        for j in range(NT):
            q = [grid[i, j], grid[i + 1, j], grid[i + 1, T.J(j + 1)], grid[i, T.J(j + 1)]]
            if min(q) < 0: continue
            if any(i0 <= i < i1 and j0 <= T.blk_col(j, sg) < j1 for (i0, i1, j0, j1, sg) in blk): continue
            mesh.add_face(q, 'body')


def build_tail_edge(B):
    """the body's end is a trailing edge, not a cap: the last ring's two flanks meet on the caudal fin's plane, column j on column
    NT - j (build_grid), from the dorsal to the ventral midline. The peduncle has come in to HW_MIN there (form: the close over
    form.tail_run), and the fin's root row lies fins.TAIL_ROOT_DEPTH inside the skin. Up to the critic loop's round 1 the last
    ring was closed by a pole (a fan of NT triangles): at the fan's dorsal and ventral ends its faces looked straight back
    (trevally 19 deg off the body's axis), the flat rear face of a stub. The edge is sharp by design and a designed crease."""
    T, mesh = B.T, B.mesh; NT = T.NT
    edge = [int(T.grid[T.NU - 1, j]) for j in range(NT // 2 + 1)]
    # seen from the side the skin runs out over the fin's rays as a tongue, longest in the middle (every photo of a scaled tail root). Cut off
    # straight, the thin blade still showed its two square corners and an upright edge where body and tail meet (snapper at arm's length, 22 Dec)
    P = np.array([mesh.verts[v] for v in edge], float); half = 0.5 * float(np.ptp(P[:, 1])); q = np.clip((P[:, 1] - P[:, 1].mean()) / max(half, 1e-9), -1, 1)
    for v, q_ in zip(edge, q): p_ = np.array(mesh.verts[v], float); p_[0] += TAIL_TONGUE * half * (1 - q_ * q_) - TAIL_BACKSET; mesh.verts[v] = p_
    B.tail = None; B.tail_ring = edge
    B.sharp += list(zip(edge[:-1], edge[1:]))
