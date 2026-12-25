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
    cross each other at rest than at mouth.GAP, nor any as it opens where it opened clean at mouth.GAP. A mouth with plain loops keeps mouth.GAP. A mouth that cannot carry lips is built as
    one that never asked for them (the head ring stands back for their sake). So is one whose lips cross its own faces at rest more than plain
    loops do, or cross and turn faces as it opens to the record's gape where plain loops open clean (where neither opens clean the lips stay)."""
    B = CageBuilder(form, chart, rec, debug_dir).build(); laid = B.mouth.lip_rows
    if form.LIPS is not None:
        rest = mouth_crossings(B) if laid else 0; wide = gape_faults(B, rec, form) if laid else 0
        if not laid or rest or wide:
            P = CageBuilder(form, chart, rec, debug_dir, lips=False).build()
            if not laid or mouth_crossings(P) < rest or (wide and gape_faults(P, rec, form) == 0): B = P
    if B.mouth.lip_rows:
        B2 = CageBuilder(form, chart, rec, debug_dir, lip_gap=mouth.GAP_THIN).build()
        if B2.mouth.lip_rows and mouth_crossings(B2) <= mouth_crossings(B) and not (gape_faults(B2, rec, form) and gape_faults(B, rec, form) == 0): B = B2
    return B


def openings_of(B, rec, form):
    """the cage's openings as cage.json and the pose tests read them."""
    M, G = B.mouth, B.gill
    return dict(jr=M.jr, iK=M.iK, lip_rows=bool(M.lip_rows), lip_gap=float(B.lip_gap), rictal=getattr(M, 'rictal', None), lip_sag=round(float(getattr(M, 'lip_sag', 0.0)), 3), lip_space=round(float(getattr(M, 'lip_space', 0.0)), 3), gill=G.info, xk=M.XK.round(5).tolist(), eye_margin_short_cols=sorted(set(M.XK_EYE_SHORT)),
                    mouth_rows=[list(map(int, r)) for r in M.MROWS], eye_rings=B.eye['rings'], eye_tissue=sorted(B.eye.get('tissue', [])),
                    cavity_rows=[list(map(int, r)) for r in M.CROWS + M.DOME] + [[int(M.gut)]], mouth_lining_rows=M.NF, tongue_furrow=M.FURROW,
                    gill_flaps=[list(map(int, s['A'])) for s in G.slits], gill_rows=[[list(map(int, r)) for r in s['rows']] for s in G.slits], jaw_joint=rec['jaw_joint'], opercle_hinge=rec['opercle_hinge'],
                    gill_v=dict(edge=[[float(x), float(form.vedge_z(x))] for x in np.linspace(form.vedge['xa'], form.vedge['xc'], 16)], under=form.vunder, apex=G.apex) if G.apex else None)   # the built gill V: pose.cover_weights, pose.flare


def gape_faults(B, rec, form):
    """faces that cross or turn over as the mouth opens to the record's gape (pose.stress: beyond those of the rest pose, the corner's own fold apart)."""
    from ..pose import stress
    g = rec.get('gape_deg', 30.0)
    C = dict(faces=[list(map(int, f)) for f in B.mesh.faces], ftag=B.mesh.ftag, rolls=B.rolls(), junctions=B.junctions(), commissures=B.commissures, openings=openings_of(B, rec, form), plate_rows=B.plates.rows, bones=rec['bones'], xend=form.XEND)
    s = stress(C, B.V, rec, gape_steps=[g], flare_steps=())['gape'][g]; return s['new_crossings'] + s['flipped']


def mouth_crossings(B):
    """crossing triangle pairs among the faces of the mouth's loops and its lining, at rest."""
    from ..pose import triangles, self_intersections
    F = [list(map(int, f)) for f, t in zip(B.mesh.faces, B.mesh.ftag) if t in ('mouth', 'cavity')]
    return int(self_intersections(B.V, triangles(F))[0]) if F else 0
