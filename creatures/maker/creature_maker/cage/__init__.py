"""Stage 3, CAGE: the designed low-poly topology, built feature by feature on the template.

Order (each step names what it reads and writes on the builder):
  template   rings x columns on the loft                         -> B.T
  eye.blocks eye holes in the template                            -> B.blk
  mouth.plan lip loop, shared head ring iK (clamps the eye blocks) -> B.mouth
  gill.plan  slit ring and its bend onto the cover edge; ventral leg and its column bend onto the gill V -> B.gill
  plates.plan the ring bent onto the preopercle's upright limb     -> B.plates, B.sharp, B.sink
  grid       template vertices and body quads                     -> mesh
  plates     bevel rows beside the plate margins the cage follows  -> B.plates.rows
  eye        eye patches + orbit tucks                            -> B.eye
  mouth      loops round the lips, cavity, pharynx dome, gill holes (gill.holes) -> B.mouth
  gill       slits + passages to the cavity holes                 -> B.gill.slits
  tail edge  the last ring's flanks welded on the fin's plane         -> B.tail_ring
  spans      a row where one cell would span a whole swell of the skin -> B.spans
  small      nostril pits in the skin cells under the record's nostrils -> B.nostrils
  finish     winding, snap onto the full form                     -> V, VN
  horn       horns and spines drawn out of the finished skin (only where the record has any) -> B.horns, V, VN
"""
import os
import numpy as np
from ..mesh import CageMesh
from . import template, eye, mouth, gill, plates, small, spans, finish, horn


LOOPS_FEWER = (5, 3)   # DEFAULT: loops tried behind lips whose skin crosses itself with the head's own number
REST_WEIGHS = 3        # DEFAULT: a crossing seen all the time, mouth shut, weighs as many that come as it opens
LEAN = 1.5             # DEFAULT: ... and with the lip's columns toward its tip by this power of their share. Over a mouth that falls steeply from the tip the head
                       # ring's columns lie far above the lip's, and evenly spaced ones ran nearly along the loops to reach them (flashlight fish: 28 creases, 5 so)
CREASE = 60.0          # DEFAULT (deg): two faces of the skin round a shut mouth at more than this are a crease (checks.folds' own limit)


class CageBuilder:
    def __init__(self, form, chart, rec, debug_dir=None, lip_gap=None, lips=True, loops=None, lean=1.0):
        self.lean = lean             # over 1: the upper lip's columns stand closer toward its tip
        self.loops_most = loops      # most loops behind the lips' rows (None: as many as the head has rings in front of the mouth's)
        self.lips_wanted = lips      # False: a mouth of plain loops, its lips in the bake only
        self.form, self.chart, self.rec = form, chart, rec; self.lip_gap = mouth.GAP if lip_gap is None else lip_gap
        self.T = template.Template(form); self.mesh = CageMesh(); self.debug_dir = debug_dir

    def debug(self, name, **arrays):
        if self.debug_dir: np.savez(os.path.join(self.debug_dir, f'dbg_{name}.npz'), **arrays)

    def build(self):
        self.blk = eye.blocks(self)
        mouth.plan(self)
        gill.plan(self)
        plates.plan(self)
        template.build_grid(self)
        plates.build(self)
        eye.build_patches(self)
        mouth.build_loops(self)
        mouth.build_cavity(self)
        gill.build_slits(self)
        self.commissures = commissures(self)
        template.build_tail_edge(self)
        spans.close(self)
        small.build_nostrils(self)
        V = np.array(self.mesh.verts, float)
        finish.orient(self, V)
        self.V, self.VN = finish.snap_to_form(self, V)
        return self

    # ---- designed-crease registers (the fold check skips these; see mesh.py)
    def rolls(self):
        M = self.mouth
        return [list(map(int, M.LIPV)), list(map(int, M.CROWS[1]))] + [list(map(int, s['loop'])) for s in self.gill.slits] + \
               [list(map(int, r)) for _, r in self.eye['rims']] + [self.tail_ring]

    def junctions(self):
        return [list(map(int, s['hole'])) for s in self.gill.slits]


def commissures(B):
    """a closed slit is a lens, and its two corners are hairpins by design until the slit opens. Mouth: the rictus spokes
    through the lip roll and the first cavity rings. Gill: the two ends of the slit loop through every passage row (the
    passage is a flat duct, like the real opercular chamber), and along a ventral leg the first passage row, where the
    flap's lining turns back under the flap."""
    M, NT = B.mouth, B.T.NT
    out = [[int(r[M.jr]) for r in M.CROWS[:4]], [int(r[len(r) - M.jr]) for r in M.CROWS[:4]]]     # rows of the lips' columns, then T's (mouth.plan)
    for s in B.gill.slits:
        L_ = len(s['loop'])
        for e_ in (0, L_ // 2): out.append([int(r[e_]) for r in s['rows']])
        if len(s['turn']) > 1: out.append(list(map(int, s['turn'])))
    return out


def build_cage(form, chart, rec, debug_dir=None):
    """the cage: the cleanest of those that mouth_tried builds, with the record's horns drawn out of its skin."""
    B = mouth_tried(form, chart, rec, debug_dir); horn.grow(B); return B


def mouth_tried(form, chart, rec, debug_dir=None):
    """the cage. Lips that carry rows (mouth.lip_rows) lie as near as they can when closed: the cage is built with the lips at mouth.GAP_THIN, and where its mouth
    is not clean (faces of its loops and lining cross each other at rest, or cross and turn as it opens to the record's gape), also at mouth.GAP, and with fewer loops
    behind the lips (LOOPS_FEWER: ten of them in the 1 % SL between a glassy sweeper's lips and its eye folded over each other as the corner moved) and its columns
    leaning to the tip (LEAN). The first of the cleanest is kept, creases counted too. A mouth that lays no lip rows in any of these is built as one that never asked for them, at mouth.GAP (the head ring stands back for the lips'
    sake); so is one whose lips cross its own faces at rest more than plain loops do, or that opens with faults where plain loops open clean (where neither does the lips stay)."""
    build = lambda **kw: CageBuilder(form, chart, rec, debug_dir, **kw).build()
    if form.LIPS is None: return build()
    best = None
    for gap, loops, lean in ((mouth.GAP_THIN, None, 1.0), (mouth.GAP, None, 1.0)) + tuple((mouth.GAP_THIN, n, 1.0) for n in LOOPS_FEWER) + tuple((mouth.GAP_THIN, n, LEAN) for n in LOOPS_FEWER):
        if loops and lean == 1.0 and best and len(best[0].mouth.MROWS) - 4 <= loops: continue
        B = build(lip_gap=gap, loops=loops, lean=lean)
        if not B.mouth.lip_rows: continue
        rest, wide = mouth_crossings(B), gape_faults(B, rec, form); score = REST_WEIGHS * rest + wide + (creased(B) if rest + wide else 0)
        if best is None or score < best[3]: best = (B, rest, wide, score)
        if not rest + wide: return B
    P = build(lips=False)
    return P if best is None or mouth_crossings(P) < best[1] or (best[2] and gape_faults(P, rec, form) == 0) else best[0]


def openings_of(B, rec, form):
    """the cage's openings as cage.json and the pose tests read them."""
    M, G = B.mouth, B.gill
    return dict(jr=M.jr, iK=M.iK, lip_rows=bool(M.lip_rows), lip_gap=float(B.lip_gap), rictal=getattr(M, 'rictal', None), lip_sag=round(float(getattr(M, 'lip_sag', 0.0)), 3), lip_space=round(float(getattr(M, 'lip_space', 0.0)), 3), gill=G.info, xk=M.XK.round(5).tolist(), eye_margin_short_cols=sorted(set(M.XK_EYE_SHORT)),
                    mouth_rows=[list(map(int, r)) for r in M.MROWS], eye_rings=B.eye['rings'], eye_tissue=sorted(B.eye.get('tissue', [])),
                    cavity_rows=[list(map(int, r)) for r in M.CROWS + M.DOME] + [[int(M.gut)]], mouth_lining_rows=M.NF, tongue_furrow=M.FURROW,
                    gill_flaps=[list(map(int, s['A'])) for s in G.slits], gill_rows=[[list(map(int, r)) for r in s['rows']] for s in G.slits], jaw_joint=rec['jaw_joint'], opercle_hinge=rec['opercle_hinge'],
                    gill_v=dict(edge=[[float(x), float(form.vedge_z(x))] for x in np.linspace(form.vedge['xa'], form.vedge['xc'], 16)], under=form.vunder, apex=G.apex) if G.apex else None)   # the built gill V: pose.cover_weights, pose.flare


def gape_faults(B, rec, form, steps=(1 / 3, 2 / 3, 1.0)):
    """faces that cross or turn over as the mouth opens to the record's gape, over the shares of it in steps (pose.stress: beyond those of the rest pose, the corner's own fold apart)."""
    from ..pose import stress
    g = rec.get('gape_deg', 30.0)
    C = dict(faces=[list(map(int, f)) for f in B.mesh.faces], ftag=B.mesh.ftag, rolls=B.rolls(), junctions=B.junctions(), commissures=B.commissures, openings=openings_of(B, rec, form), plate_rows=B.plates.rows, bones=rec['bones'], xend=form.XEND)
    s = stress(C, B.V, rec, gape_steps=[g * k for k in steps], flare_steps=())['gape'].values(); return sum(x['new_crossings'] + x['flipped'] for x in s)


def creased(B):
    """edges of the mouth's skin, not laid as sharp lines, where it is folded by more than CREASE with the mouth shut."""
    from ..checks import face_normal
    skip = set(frozenset(e) for e in B.sharp) | set(frozenset(e) for r in B.rolls()[:2] for e in zip(r, r[1:] + r[:1])); E = {}
    for f, t in zip(B.mesh.faces, B.mesh.ftag):
        if t != 'mouth': continue
        n = face_normal(B.V, f)
        for e in zip(f, list(f[1:]) + [f[0]]): E.setdefault(frozenset(map(int, e)), []).append(n)
    return sum(len(v) == 2 and e not in skip and float(v[0] @ v[1]) < np.cos(np.radians(CREASE)) for e, v in E.items())


def mouth_crossings(B):
    """crossing triangle pairs among the faces of the mouth's loops and its lining, at rest."""
    from ..pose import triangles, self_intersections
    F = [list(map(int, f)) for f, t in zip(B.mesh.faces, B.mesh.ftag) if t in ('mouth', 'cavity')]
    return int(self_intersections(B.V, triangles(F))[0]) if F else 0
