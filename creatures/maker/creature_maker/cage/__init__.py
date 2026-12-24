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
"""
import os
import numpy as np
from ..mesh import CageMesh
from . import template, eye, mouth, gill, plates, small, spans, finish


class CageBuilder:
    def __init__(self, form, chart, rec, debug_dir=None, lip_gap=None, lips=True):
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
    """the cage. Lips that carry rows (mouth.lip_rows) lie as near as they can when closed: the cage is built again with the lips
    at mouth.GAP_THIN, and that one is kept when it still lays the lip rows and no more faces of the mouth's loops and lining
    cross each other at rest than at mouth.GAP. A mouth with plain loops keeps mouth.GAP. A mouth that cannot carry lips is built as
    one that never asked for them (the head ring stands back for their sake), and so is one whose lips cross its own faces more than plain loops do."""
    B = CageBuilder(form, chart, rec, debug_dir).build(); laid = B.mouth.lip_rows
    if form.LIPS is not None and not (laid and mouth_crossings(B) == 0):
        P = CageBuilder(form, chart, rec, debug_dir, lips=False).build()
        if not laid or mouth_crossings(P) < mouth_crossings(B): B = P
    if B.mouth.lip_rows:
        B2 = CageBuilder(form, chart, rec, debug_dir, lip_gap=mouth.GAP_THIN).build()
        if B2.mouth.lip_rows and mouth_crossings(B2) <= mouth_crossings(B): B = B2
    return B


def mouth_crossings(B):
    """crossing triangle pairs among the faces of the mouth's loops and its lining, at rest."""
    from ..pose import triangles, self_intersections
    F = [list(map(int, f)) for f, t in zip(B.mesh.faces, B.mesh.ftag) if t in ('mouth', 'cavity')]
    return int(self_intersections(B.V, triangles(F))[0]) if F else 0
