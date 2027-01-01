"""Stage 8, CHECKS: measured from the built outputs, written before judging; every check has a planted fault (--planted).

Cage checks (no Blender):
  P2  quads >= 95 %, worst corner (1st percentile) >= 20 deg
  P3  no non-manifold edges; open borders only at the eye openings
  P4  skin within 0.5 % SL (p95) / 2 % SL (max) of the form (faces standing in a plate wall left out)
  P5  skin UV: area with stretch in [0.8, 1.25] >= 95 %, no folded UV faces, no texel under two skin faces
  IC1 every part the record names exists; input faults and defaults listed
  EY1 eye rim radius within 5 % of the record eye
  EY2 the eyeball is a flat window, no bubble and no goggle: the cornea stands 0.04-0.15 eye radii over its rim (the scans' range)
      and clears the lens; a pupil the record states (skeleton.eye.pupil) is built as stated, held wider only by the lens itself
  EY3 the eye sits in its socket: the iris root and the cornea's edge lie outside the rim all round it (nothing but eye inside the
      skin's edge: no open gap beside a round shell in an oval rim), the eye's centre is the middle of its opening, no straight
      rim edge cuts more than 8 % of the eye's radius off its round outline, the iris is no funnel (its root within 0.08 radii of
      the plane of the ring round the pupil), the drawn pupil lies inside that ring, on a shell that stands under 0.03 radii over
      the plane there, and a circle on the map there is a circle on the eye (EY3_pupil_off_round): the pupil is round, and an
      ellipse from the front and from above
  EY4 the iris reads as an iris and the pupil as a hole: the old iris designer ran; fibres round the iris, no even ticks (no one
      harmonic carries the pattern), a ring of its own colour round the pupil, a darker limbal edge; the pupil black, its edge
      round (no per-seed wobble); the iris keeps the record's colour (no colour gain the record did not ask for) and its map is
      as fine as the body's; a record whose eye paint is no measurement of its own fish is named (EY4_paint)
  EY5 the eye's front is wet, not CG: pupil and iris are ONE smooth surface (the lamps make the highlight on it: soft, moving with
      the view), the pupil a dielectric (a black metal swallows the highlight) with no lens cap in it but the lens's faint glow,
      no step; the cornea is clear over the window, mirrors no lamp (a film's highlight is cut to its alpha) and carries one soft
      faint glow, up, for the views in which no lamp stands at its mirror point (no sticker); at the rim the limbus is a crease in
      shadow: nearly black, as wide as the skin's polygon is deep and no more, reaching further in at the top than below, gone
      before the cornea shell's own straight edges (no eyeliner band, no pale ring, no decal edge)
  EY6 the wet surface faces as a low dome: the iris shell's normals are one smooth cap, 8-17.5 deg at the rim (the scans' windows),
      leaned to the front and up so that a lamp on the viewer's own line has its mirror point at the rim or past it (one highlight)
  EA1 the skin round the eye (best plane of the 1.6-2.4 eye radii ring) faces no further up than the scans' line for the eye's height + 8 deg,
      and the builder has not filled the head to more than 8 deg under it
  EA2 the eye's own aim lies in the range real eye discs keep to (up -6..12, forward 4..26 deg), and the eye sits true in its rim
  EY7 the eye's surround is the form's own: no loop of the eye patch is sunk or shaded sharp and every one lies on the form, so
      the bake carries what stands round the eye; and what stands there is soft tissue, a low roll on the orbit's margin (the
      record's orbit radius), nothing at the rim, well under the cornea's own height (the eye stands proud of it, not in a crater)
  EY8 (after the export) the skin round the eye is shaded as the form: the normal the engine lights (the mesh's own normal and
      tangent with the normal map) lies on the form's normal there as near as on the head round it, and its occlusion is the head's
  EA3 the swelling round the eye stands highest at the rim: going out along any spoke it never rises past the rim's height (or
      past the loft, where the rim lies in the furrow) by more than 0.03 eye radii (a brow bump over the orbit seen from the front)
  OP1 openings are topology: genus 2 (mouth -> throat -> two gill exits), 2 border loops (eyes), consistent winding,
      and the lips reach each gill slit through interior faces only
  OP2 every interior-only vertex lies inside the body (signed distance < -0.1 % SL)
  OP3 no fold (> 60 deg between neighbouring faces) outside the designed creases (rolls, junctions, commissures)
  OP4 the throat narrows from the mouth: every cavity ring behind the first oval is no taller and no wider (about its own centre)
      than the ring in front of it, so its wall faces the open mouth (a ring that widens behind a waist hides the throat: a black cut-out)
  OP5 the pharynx floor is whole: the gill holes lie in the cavity's side walls, every hole vertex at least half of gill.FLOOR_DEG of its
      ring's perimeter from the floor midline (a septum on the midline between two floor slots read as two black tabs in the open throat)
  FM1 the body loft is fair: no crease round a section and no ripple of the flank along the body (what the normal bake
      would write as stripes and bands)
  FM2 bone plates shape the skin as one surface: no wall anywhere on a plate (what the dense form would turn into a
      staircase and the bake into saw-toothed plate edges)
  PL1 bone plates are geometry: each plate row the cage lays has its bevel row on the plate's step, its gap row under the skin and
      sharp edges; a cage with gill slits lays the gill cover's rows (in the normal map only, the head is a smooth hull in grey)
  LP1 lips are geometry where the cage can carry them: the fold behind each lip lies under its crest, on a sharp loop
      (LP1_lip_rows False: lip loop off the mouth line or columns crowded at the corner; the lips are then the bake's only)
  PL2 a plate that lies on another stands over it: one bevel inside the preopercle's margin the bone is thicker than one bevel outside (on the cover)
  LP2 the fold behind a lip is cut behind its crest, never out of the lip's own face (the lower lip's front cut back: a beak)
  MX1 at the real gape the maxilla of the exported rig (pose_head linkage) adds no skin crossing and flips no skin face (pose.maxilla_swing)
  MO2 every loop round the mouth keeps to its own lip's side of the mouth line (a first loop across the slit: the torn mouth corner)
  TL1 the tail root closes onto the caudal fin's plane: the body ends on a trailing edge on the fin's plane, no wider than 0.3 % SL each side (an open cup round the fin's root)
  TJ1 the peduncle narrows into the caudal fin: over the last 6 % SL the section's area changes by at most 15 % of the window's first section per 0.5 % SL
      slice, no skin face faces within 30 deg of straight back, and the caudal fin's root row lies 3 % SL inside the skin (critique r0 fault 2: a boxy stub)
  GJ1 the head and trunk are one skin at the gill cover: no body-skin triangle in the head longer than 15 x its width outside the designed rows, the
      cover's free edge a round over (no sharp row, each turn <= 70 deg, >= 80 deg in all, >= 0.25 % SL thick), no crossing or open edge in its band
      (critique r0 fault 1: a separate shell bolted on, slivers and a thin blade at the gill edge)
  PL3 a plate over an opening (the gill cover over its slit) stands to its own edge (its round's crest at 0.6 of the plate's height), and the body's lip
      lies 0.05-0.4 % SL behind the round's rearmost point: a thin dark crease, not a slot
  PL4 the preopercle is a raised limb: the ring in front of its margin stands on the limb (0.6 of the margin's height) and is sharp
  PL5 the preopercle's margin rows follow the record's outline along both limbs: within 0.6 % SL of 80 % of the upright limb and of the
      lower limb (where it turns forward under the cheek), on both sides (an upright limb alone: the plate read as a slit)
  MX2 the maxilla runs on behind the mouth corner to the end of the record's maxilla line (a blade over the lower jaw's side)
  NO1 the record's nostrils are pits in the cage on both sides: a round rim on the skin where the record puts it, the floor under the skin by the record's depth, none cut into the soft tissue roll round the eye
Export checks (after Blender): P1 triangle budget (LOD0_TRIS) + LODs (far levels simplify the fin cards alone; a level under LOD_FLOOR of its count is redone), P6 the normal map carries the form, faces out, is the same on
both sides and is clean (1st percentile of normal z >= 0.8, at most 2 specks; no lean at the lips or round the eye rims, the GLB's lip normals the skin's own; flat over the walls
under the plates' edges and the lip's roll into the mouth, which the cage carries), P7 bones, P8 Khronos
validator, P11 silhouette against the ceiling frame (info), and the export stage's own rows:
  EX1 Blender's skinning at the real gape equals the stress test's gape pose (pose.gape) within 0.01 % SL, and the jaw moves
  EX2 the same for the gill covers at the real flare (pose.flare)
  EX3 every cavity and gill face is on the 'interior' material at LOD0 (the far LODs carry no lining: FL2 closes them instead)
  FL1 a far LOD (blender/far_lod.py, EXP-LOD-1) is one mesh with at most two surfaces (body_far, fins_far): two draws a far fish
  FL2 a far LOD is closed: no interior triangles, no open edge (every opening capped, the mouth never turns see-through at any gape),
      and its eye sockets lifted to FL_SOCKET_MAX under the rim plane, so no socket wall shows past the flat eye disc
  FL3 the far LODs share one atlas: each far GLB's images are the same files beside it (fish_far_*.png), none embedded
  FL4 the caps carry the passage's shade (the lining's darkest quarter times its occlusion, in the colour): a cap lit by the lamps
      showed a brown plane in an open mouth where the full mesh is dark (EXP-LOD-1 r2)
  FL5 the far atlas is filled past the skin's, the fins' and the eye patch's edges: at mips 1-3 (a far fish down to about 40 px long; past that its eye is under 2 px) the skin's
      edge texels and the ring round the pupil keep at least FL_MIP_MIN of their own light (unfilled, black mixed in: trevally 0.92 and 0.95)
  FL6 a fin's foot has the skin's metal in the far atlas too (the fin half's metal within FL_FOOT_TOL of the fins' own map)
  NL1 the near level (cage/near.py): its skin lies on the face form, looks outward, is closed where finer faces meet coarser, and its lips shut
  EX4 clips swim_loop, breathe_loop, gape, flare exist; swim_loop closes (last frame = first within 1e-4 BL)
  EX5 collision: at least 3 hulls (a body that bends), >= 99 % of the form's inside covered, hull volume <= 1.3 x form volume
  EX6 the swim settings ride in the glTF (rig node extras alien_ocean.swim: envelope with phase, envelopes at >= 2 speeds, wavelength, beat law, clips)
  EX8 the eye stays inside its triangle budget: all eye parts of one eye <= 72 at LOD0 and <= 16 from LOD1 on (one flat disc), both eyes <= 3 % of LOD0
      (the old eye: 37,440 an eye; the maker's first port: 126). The eye's look is in its maps
  EX15 the eye's materials are core glTF (no KHR material extension: Godot's importer reads none of them), the cornea blends, and
      both carry what a shader of its own would need (material extras alien_ocean.eye)
  JW1 (cage stage) the lower jaw is built to the record's width: under the mouth, in front of the joint, the head's half-width on the
      mandible's lower edge is no wider than the record's (jaw.mandibleLow z) plus the skin, by JW1_TOL at most (a wide oval box under the lips: box step, ball chin)
      (or than the narrowest convex jaw the traced outline leaves room for, form.JAW_N_MIN: JW1_convex_bound counts those points)
  JW2 (cage stage) the lower jaw is one convex shell: under the mouth line each section turns back on itself no more than the bare
      traced loft does plus JW2_TOL (a jaw laid point by point through the record's lines: horseshoe chin, rippled highlights)
  FM4 (cage stage) the crown of the head is one convex sheet from its ridge to the flank: no groove beside a round cap set on the traced skull
  FM3 (cage stage) the snout closes round (no flat front, no knife edge seen from above) and the lower jaw's ridge runs on under the gill cover
  EX9 a lining carries the skin's colour where it meets the skin (lips, gill slits): no pink or black line at a closed opening
  RG1 the head is rigid in the swim clip: no vertex ahead of the head's end (rig.head_end: the gill cover's rear line) moves against
      the head bone (linear blend skinning through every key); the bend starts behind the gill covers
  RG2 every paired fin has a chain of 2+ bones along its blade that carries its edge, and the tip trails its rigid place in the swim clip
  RG3 the caudal fin has a root bone and two lobe bones that carry its edge, and the lobes trail the peduncle
      (RG rows are measured here from the cage, numpy, when the record has a gait and node is installed; the exports write the same rows)
  EX11 the mouth's lining is lit with the mouth open: occlusion falls off into the throat, no flat floor, no dither
  EX10 the wall of the mouth is mucosa: gill red stays in the gill passages (no red streak on the floor of an open mouth)
  TH1 the jaws carry the record's own teeth (teeth.jaws), each rooted in the gum it rides with, none through the skin with the mouth shut
  TG1 the floor of the mouth carries a tongue
  ML1 the mouth's lining wears the record's tissue colour, dimmed by its open sky once (not by both maps)
  EX12 the gill passages read as shade: their base colour carries the open mouth's visibility (no bright-red sliver under an unshadowed light)
  EX13 the fin material carries its translucency (material extras alien_ocean.backlight: share, rgb, both faces), so a fin's shaded
       side does not go black in an engine that ignores KHR transmission (r12: mirrored pelvics read one dark, one pale)
  EX14 the mouth's lining takes no direct light (material extras alien_ocean.lighting: direct false, specular 0): lit by an engine's
       lamps through the head, the closed lips' gap showed one dark or pink block per face of the throat's far wall (r14 front)
  EX7 LOD chain by the Unreal-era intake rule (creature_meter K2 + export round trip X4): each level 2.5-6 x fewer triangles, switch distances stated
"""
import json, os, sys, math, copy, hashlib, subprocess, shutil, tempfile
from collections import Counter, defaultdict, deque
import numpy as np
from PIL import Image
from .uv import area_weight
from .mesh import SKIN_TAGS, INNER_TAGS
from .form import grad


def angles(V, f):
    P = V[f]; out = []
    for i in range(len(f)):
        a, b, c = P[i - 1], P[i], P[(i + 1) % len(f)]
        u, v = a - b, c - b; out.append(math.degrees(math.acos(np.clip(u @ v / (np.linalg.norm(u) * np.linalg.norm(v) + 1e-12), -1, 1))))
    return out


def face_normal(V, f):
    P = V[f]; n = np.cross(P[2] - P[0], P[-1] - P[1]) if len(f) == 4 else np.cross(P[1] - P[0], P[2] - P[0])
    return n / (np.linalg.norm(n) + 1e-12)


def expected_parts(a):
    fins = ['caudal'] + [m['name'] for m in a['fins']['median']] + [f'{n}_{s}' for n in ('pectoral', 'pelvic') if n in a['fins'] for s in 'LR']
    return dict(eyes=2, fins=sorted(fins))


def topology(C):
    F = C['faces']; E = Counter()
    for f in F:
        for i in range(len(f)): E[frozenset((f[i], f[(i + 1) % len(f)]))] += 1
    used = set(v for f in F for v in f)
    adj = defaultdict(list)
    for e, n in E.items():
        if n == 1: a, b = tuple(e); adj[a].append(b); adj[b].append(a)
    seen, loops = set(), 0
    for v in adj:
        if v in seen: continue
        loops += 1; st = [v]
        while st:
            x = st.pop()
            if x in seen: continue
            seen.add(x); st += adj[x]
    chi = len(used) - len(E) + len(F)
    D = Counter((f[i], f[(i + 1) % len(f)]) for f in F for i in range(len(f)))
    wind = sum(1 for (a, b), n in D.items() if n > 1)
    return dict(border_loops=loops, nonmanifold=sum(1 for n in E.values() if n > 2), genus=(2 - loops - chi) / 2, winding_faults=wind)


def passages(C):
    """for each gill slit: can the lips reach it through interior faces only?"""
    F, T = C['faces'], C['ftag']; inner = [k for k, t in enumerate(T) if t in INNER_TAGS]
    vf = defaultdict(list)
    for k in inner:
        for v in C['faces'][k]: vf[v].append(k)
    lips = set(C['rolls'][0]); start = [k for k in inner if lips & set(F[k])]
    seen = set(start); dq = deque(start)
    while dq:
        k = dq.popleft()
        for v in F[k]:
            for kk in vf[v]:
                if kk not in seen: seen.add(kk); dq.append(kk)
    reach = set(v for k in seen for v in F[k])
    slits = C['rolls'][2:2 + len(C.get('junctions', []))]
    return [bool(set(s) & reach) for s in slits]


def folds(C, V, limit=60):
    F, T = C['faces'], C['ftag']; designed = set()
    for r in C.get('rolls', []) + C.get('junctions', []):
        for a, b in zip(r, r[1:] + r[:1]): designed.add(frozenset((a, b)))
    for ch in C.get('commissures', []):
        for a, b in zip(ch[:-1], ch[1:]): designed.add(frozenset((a, b)))
    for a, b in C.get('sharp', []): designed.add(frozenset((a, b)))          # plate margins, bevel and gap rows, the fold behind the lips (cage/plates.py)
    for a, b in C['openings'].get('tongue_furrow', []): designed.add(frozenset((a, b)))      # the tongue's side against the jaw's wall
    E = defaultdict(list)
    for k, f in enumerate(F):
        for i in range(len(f)): E[frozenset((f[i], f[(i + 1) % len(f)]))].append(k)
    by = Counter(); dmax = 0.0
    for e, ks in E.items():
        if len(ks) != 2: continue
        a = math.degrees(math.acos(np.clip(face_normal(V, F[ks[0]]) @ face_normal(V, F[ks[1]]), -1, 1)))
        if e in designed: dmax = max(dmax, a); continue
        if a > limit: by['-'.join(sorted((T[ks[0]], T[ks[1]])))] += 1
    return dict(by), dmax


UV_OVERLAP_RES = 512    # DEFAULT: the raster the overlap count is taken on (the smallest body map the maker ships)
UV_OVERLAP_MAX = 0      # DEFAULT: texels allowed under two skin faces. None: such a texel is baked twice and one face loses


def uv_overlap(C, res=UV_OVERLAP_RES):
    """texels whose centre lies inside more than one skin face (strictly inside: a shared edge is not an overlap). A fold
    shows as flipped faces, but one part of an island laid over another (a chart wrapped on itself, a flap over its lip)
    flips nothing, and only this count sees it."""
    cnt = np.zeros((res, res), np.int32)
    for f, t, uv in zip(C['faces'], C['ftag'], C['uv']):
        if t not in SKIN_TAGS: continue
        uv = np.array(uv) * res; x0, y0 = np.floor(uv.min(0)).astype(int); x1, y1 = np.ceil(uv.max(0)).astype(int)
        xs, ys = np.meshgrid(np.arange(max(x0, 0), min(x1 + 1, res)), np.arange(max(y0, 0), min(y1 + 1, res))); px, py = xs + 0.5, ys + 0.5
        inside = np.zeros(xs.shape, bool)
        for tr in ([(0, 1, 2)] if len(f) == 3 else [(0, 1, 2), (0, 2, 3)]):
            A = uv[list(tr)]; d = (A[1, 1] - A[2, 1]) * (A[0, 0] - A[2, 0]) + (A[2, 0] - A[1, 0]) * (A[0, 1] - A[2, 1])
            if abs(d) < 1e-12: continue
            w0 = ((A[1, 1] - A[2, 1]) * (px - A[2, 0]) + (A[2, 0] - A[1, 0]) * (py - A[2, 1])) / d
            w1 = ((A[2, 1] - A[0, 1]) * (px - A[2, 0]) + (A[0, 0] - A[2, 0]) * (py - A[2, 1])) / d
            inside |= (w0 > 1e-3) & (w1 > 1e-3) & (1 - w0 - w1 > 1e-3)
        cnt[ys[inside], xs[inside]] += 1
    return int((cnt > 1).sum())


# ---- eye aim. Source: the Species thread's 79 CC0 photogrammetry scans, plans/species_system/gapfill/README.md "Eye aim,
# round 1" and eye_aim_r1/skin_targets.json + gaze_report.json (meta).
EA1_LINE = (-57.4, 103.8)    # skin ring degrees above horizontal = a + b x eye height in the local body depth (79 species, r 0.84)
EA1_TOL = 8.0                # leave-one-out error of that line (7.7 over all scans, 8.0 inside the board's eye heights)
EA1_FILL_TOL = 1.0          # DEFAULT (deg): under the band, the built skin ring may lie this far below the bare loft's (the swelling's run-out
                             # just reaches the ring's inner edge on some heads: 0.0-0.6 on the 28 traced fish)
EA2_UP = (-6.0, 12.0)        # eye disc, degrees above horizontal: scan median 2, spread 8-10 (regression error 10.7; "noise 10-17 on dead scans")
EA2_FWD = (4.0, 26.0)        # eye disc, degrees toward the snout: scan median 14.3, IQR 10.2-19.6, error 7.8 -> median +- 1.5 errors
EA2_STATED_TOL = 3.0         # DEFAULT: a record that states its own aim (skeleton.eye.aim, or a gaze that is not the stand-in) is held to it within 3 deg
EA2_SEAT_MAX = 6.0           # DEFAULT: the rim's best plane within 6 deg of the aim. At 6 deg the iris shell's edge (1.12 eye radii) stands
                             # 0.12 eye radii off the rim, about what the exporter seats it under the rim (0.4 % SL): more shows as a cocked eye


def eye_aim_checks(C, V, form, rec):
    """EA1 the skin round the eye, EA2 the eye's own aim. Angles as the scans give them: up = degrees above horizontal,
    fwd = degrees toward the snout (x runs snout to tail, y up, z left)."""
    R = {}; E = rec['eye']
    up, fwd, _, h = form.skin_ring()
    tgt = E['skin_up'] if E.get('skin_up') is not None else EA1_LINE[0] + EA1_LINE[1] * h
    R['EA1_skin_up_deg'] = round(up, 1); R['EA1_skin_fwd_deg'] = round(fwd, 1); R['EA1_eye_height'] = round(h, 3)
    R['EA1_target_deg'] = round(float(tgt), 1); R['EA1_target_source'] = 'record skeleton.eye.skin_up' if E.get('skin_up') is not None else 'scan line from eye height'
    R['EA1_dev_deg'] = round(up - float(tgt), 1)
    # two faults. Over the band: skin that faces further up than real skin at that eye height, the head falls away round
    # the eye. Under the band: a head fuller than the scans', if the builder made it so (the swelling round the eye, or the
    # head's turn, took the ring more than EA1_FILL_TOL below the record's own loft: PR #109 did that to 12 of the 28 traced fish).
    # A head the record's own sections draw under the band is listed (EA1_flat_by_record), not failed: the line is no lower
    # limit for a record (same-genus scans sit up to 20 deg under it: Caranx 2.2 at a line value of 14, Diodon 6.9 at 25,
    # Chlorurus 8.7 at 23; a flat-sided head with a high eye is real)
    bare = form.bare_skin_ring()[0]; R['EA1_bare_skin_up_deg'] = round(bare, 1)
    R['EA1_under_band'] = bool(R['EA1_dev_deg'] < -EA1_TOL)
    R['EA1_filled_by_builder'] = bool(R['EA1_under_band'] and up < bare - EA1_FILL_TOL)
    R['EA1_flat_by_record'] = bool(R['EA1_under_band'] and not R['EA1_filled_by_builder'])
    R['EA1_pass'] = bool(R['EA1_dev_deg'] <= EA1_TOL and not R['EA1_filled_by_builder'])
    ups, fwds, seat = [], [], []
    for e, rings in zip(C['eyes'], C['openings']['eye_rings']):
        n = np.array(e['n'], float); n /= np.linalg.norm(n); sg = e['side']
        ups.append(math.degrees(math.asin(n[1]))); fwds.append(math.degrees(math.atan2(-n[0], sg * n[2])))
        P = V[rings[-2]]; rn = np.linalg.svd(P - P.mean(0))[2][2]                  # the rim ring: the opening the shells sit in
        seat.append(math.degrees(math.acos(min(abs(float(rn @ n)), 1.0))))
    R['EA2_aim_up_deg'] = [round(v, 1) for v in ups]; R['EA2_aim_fwd_deg'] = [round(v, 1) for v in fwds]
    R['EA2_below_skin_deg'] = round(up - float(np.mean(ups)), 1)                   # scans: the disc aims 7.5 deg below the skin ring (median, n 48)
    R['EA2_seat_deg'] = [round(v, 1) for v in seat]
    st = E.get('aim') or {}
    bu = (st['up'] - EA2_STATED_TOL, st['up'] + EA2_STATED_TOL) if st.get('up') is not None else EA2_UP
    bf = (st['fwd'] - EA2_STATED_TOL, st['fwd'] + EA2_STATED_TOL) if st.get('fwd') is not None else EA2_FWD
    R['EA2_band_up'] = list(bu); R['EA2_band_fwd'] = list(bf)
    ok = lambda v, band: band[0] <= round(v, 1) <= band[1]                        # to 0.1 deg: an aim held at the band's edge is inside
    R['EA2_pass'] = bool(all(ok(v, bu) for v in ups) and all(ok(v, bf) for v in fwds) and max(seat) <= EA2_SEAT_MAX)
    return R


EY2_PUPIL_TOL = 0.02        # DEFAULT: a pupil the record states is built within this share of it (0.47 of the eye read on photos was built 0.52
                            # up to 0.7.0 round 2: held 2 % wider than a DEFAULT lens)


def eyeball_checks(C):
    """EY2: the cornea window's height over its rim lies in cage.eye.CORNEA_SAG (the scans' flat window, from the old Eyes
    work) and the lens stays under it; the pupil the record states is the pupil built (EY2_pupil_R = built pupil / eye radius),
    unless the lens stands through the iris's plane wider than it (EY2_pupil_held)."""
    from .cage.eye import CORNEA_SAG, lens_foot
    o = [e.get('optics') for e in C['eyes']]
    if not all(o): return dict(EY2_pass=False, EY2_note='no eye optics in the cage')
    sag = [v['cornea_sag_R'] for v in o]; gap = [v['lens_under_cornea_R'] for v in o]
    R = dict(EY2_cornea_sag_R=sag, EY2_lens_under_cornea_R=gap); ok = True; want = (C.get('eye') or {}).get('pupil')
    if all(e.get('r') and 'pupil_r' in v for e, v in zip(C['eyes'], o)):
        got = [v['pupil_r'] / e['r'] for e, v in zip(C['eyes'], o)]
        held = [bool(v['pupil_r'] <= 1.021 * v['lens_r'] * math.sin(math.radians(lens_foot(v))) or v['pupil_r'] >= 0.799 * e['r']) for e, v in zip(C['eyes'], o)]
        R.update(EY2_pupil_R=[round(float(g), 3) for g in got], EY2_pupil_stated=want, EY2_pupil_held=held)
        ok = want is None or all(h or abs(g / want - 1) <= EY2_PUPIL_TOL for g, h in zip(got, held))
    R['EY2_pass'] = bool(all(CORNEA_SAG[0] <= v <= CORNEA_SAG[1] for v in sag) and min(gap) > 0 and ok)
    return R


LOD0_TRIS = 14000           # DEFAULT: P1, the whole fish at LOD0 (body, eyes, fin cards and ray tubes); the build fits the rays inside it.
                            # 10,000 left the trevally real rays on its dorsals and anal only; Gary raised it to 14,000 (card 5 Dec) so every fin keeps its tubes
EYE_TRIS_MAX = 72           # DEFAULT: all eye parts of ONE eye at LOD0 (iris with pupil and lens dome + cornea = 2 x rim vertices + 32, rim <= cage.eye.RING_MAX).
                            # An eye with a clear ball (a style's eye.dome) has that ball alone, cage.eye.plain_dome: 72 too
                            # "Use eye work from earlier, but make it more lightweight" (Gary, 4 Dec): the old eye was 37,440 an eye
                            # (viewer pin eyes_v10_snapper), the maker's first port 126
EYE_LOD1_TRIS_MAX = 16      # DEFAULT: an eye from LOD1 on: the far LODs' one flat disc (blender/far_lod.py, EXP-LOD-1), not the shells
EYE_SHARE_MAX = 0.03        # DEFAULT: both eyes' share of the LOD0 triangles (the ceiling fish, the Nestaeric alfonsino, is about 8.8k whole)
EYE_TRIS_OLD, EYE_TRIS_FIRST_PORT = 37440, 126     # per eye, for the record (reported beside every build's count)

EY3_COVER = 1.005           # DEFAULT: the shells' outer rings lie at least this far outside the rim, x its radius on the same ray (built: 1.03, 1.12)
EY3_CENTRE_MAX = 0.05       # DEFAULT (x eye radius): the eye's centre lies this near the middle of its opening (grouper up to 0.6.x: 0.20)
EY3_DROP_MAX = 0.08         # DEFAULT (x eye radius): the iris's root lies this near the plane of the ring round the pupil: no funnel. Round 2's
                            # first build ran the iris down to the lens, 0.2 radii under its root (17 deg on the trevally): from the front its
                            # near wall is seen at 6 deg. The root follows the rim's lowest point where the rim leaves the eye's plane: to 0.04
EY3_LIFT_MAX = 0.03         # DEFAULT (x eye radius): the shell under the pupil's drawn edge stands this little over that plane (the lens's front
                            # begins to rise inside the ring: built 0.02): from the front and from above the edge is its drawn ellipse. On a
                            # cone from the pupil's edge to the lens's front (round 1) it was "an angular black diamond"
EY3_PUPIL_RING_MIN = 1.02   # DEFAULT (x pupil radius): the ring round the pupil passes at least this far out (its straight edges' middles): the
                            # drawn edge lies inside it, where the shell's map is the eye's own plane (built: 1.07)
EY3_PUPIL_ROUND_MAX = 0.01  # DEFAULT: the record's pupil circle on the map, laid on the shell, is this near round (radius, share of its mean).
                            # Round 2 (ring at the lens's foot, the pupil's edge outside it on the rim's own oval map): trevally 0.026
EY6_DOME = (8.0, 17.5)      # DEFAULT (deg): the wet facing's tilt at the rim. The scans' windows stand 0.04-0.15 eye radii over their rims: caps
                            # of 4.6-17 deg; under 8 the dome no longer reads in grey (round 2: the iris's normals were the eye's axis: "a
                            # flat disc"), over 17.5 it is round 1's bubble
EY6_LEAN = (0.9, 1.4)       # DEFAULT (x the dome's tilt at the rim): the facing's lean to the front and up. At 0.9 or more a lamp on the
                            # viewer's own line (a fill beside the lens) has its mirror point at the rim or past it: one highlight, the key's
EY6_OFF_MAX = 0.02          # DEFAULT (slope): every normal of the iris shell lies this near ONE such cap: no facet, no lens ball shaded as a part
EY3_FLAT_MAX = 0.08         # DEFAULT (x eye radius, side view): a straight rim edge cuts at most this far inside the round outline (grouper up to 0.6.x: 0.13)


def _ray_radius(poly, ph):
    """radius at which the ray from the origin at angle ph leaves the closed polygon poly (n, 2); nan where it meets no edge."""
    d = np.array([np.cos(ph), np.sin(ph)]); a = poly; b = np.roll(poly, -1, 0); e = b - a
    den = d[0] * e[:, 1] - d[1] * e[:, 0]; den = np.where(np.abs(den) < 1e-15, np.nan, den)
    t = (a[:, 0] * e[:, 1] - a[:, 1] * e[:, 0]) / den; u = (a[:, 0] * d[1] - a[:, 1] * d[0]) / den
    ok = (t > 0) & (u >= -1e-9) & (u <= 1 + 1e-9)
    return float(np.nanmax(np.where(ok, t, np.nan))) if ok.any() else float('nan')


def _height_at(mesh, to2, hz, pts):
    """height (along the eye's axis) of a shell's surface over the points pts (n, 2) of the eye's plane; nan where the shell is not over a point."""
    P = np.array(mesh['V']); X = to2(P); Z = hz(P); out = np.full(len(pts), np.nan)
    for f in mesh['F']:
        a, b, c = X[f[0]], X[f[1]], X[f[2]]; T = np.array([b - a, c - a]).T
        if abs(np.linalg.det(T)) < 1e-18: continue
        uvw = np.linalg.solve(T, (pts - a).T).T; ins = (uvw[:, 0] >= -1e-9) & (uvw[:, 1] >= -1e-9) & (uvw.sum(1) <= 1 + 1e-9)
        z = Z[f[0]] + uvw[:, 0] * (Z[f[1]] - Z[f[0]]) + uvw[:, 1] * (Z[f[2]] - Z[f[0]])
        out = np.where(ins & (np.isnan(out) | (z > out)), z, out)
    return out


def eye_seat_checks(C, V):
    """EY3 and EY6 (the wet facing: the iris shell's normals as one low cap, its tilt at the rim and its lean).
    EY3, in each eye's own plane (about its axis): every rim vertex and rim edge middle lies inside the iris shell's root ring
    and inside the cornea's edge ring (EY3_cover = the rings' radius over the rim's on the same ray, the lowest), the iris passes
    under the rim there and the cornea over it (EY3_iris_under_R, EY3_cornea_over_R: the least clearance, x eye radius); the eye's
    centre is the middle of the opening's area; and in the side view the rim's straight edges stay within EY3_FLAT_MAX of the
    round outline."""
    from .cage.eye import frame, opening, _middle
    cover, centre, flat, under, over, nrim, tilt, graze, pring, offr, dome, lean, woff, lk, drop, lift = ([] for _ in range(16))
    for e, rings in zip(C['eyes'], C['openings']['eye_rings']):
        sh = e.get('shells')
        if not sh: return dict(EY3_pass=False, EY6_pass=False, EY3_note='no eye shells in the cage')
        e1, e2, n = frame(e['n']); c = np.array(e['c'], float); r = e['r']; rim = V[rings[-2]]
        p2 = lambda P: np.stack([(np.asarray(P) - c) @ e1, (np.asarray(P) - c) @ e2], -1)
        hz = lambda P: (np.asarray(P) - c) @ n
        rm = p2(rim); pts = np.r_[rm, (rm + np.roll(rm, -1, 0)) / 2]; ph = np.arctan2(pts[:, 1], pts[:, 0]); rad = np.hypot(pts[:, 0], pts[:, 1])
        zr = np.r_[hz(rim), (hz(rim) + np.roll(hz(rim), -1)) / 2]; cv = []
        for part in ('iris', 'cornea'):
            k = sh[part]['rings'][0]; ring = p2(np.array(sh[part]['V'])[:k]); ring = ring[np.argsort(np.arctan2(ring[:, 1], ring[:, 0]))]
            cv.append(np.nanmin([_ray_radius(ring, q) / max(d, 1e-12) for q, d in zip(ph, rad)]))
        cover.append(float(np.nan_to_num(min(cv), nan=0.0)))
        under.append(float(np.nan_to_num(np.min(zr - _height_at(sh['iris'], p2, hz, pts)), nan=-1.0) / r))
        over.append(float(np.nan_to_num(np.min(_height_at(sh['cornea'], p2, hz, pts) - zr), nan=-1.0) / r))
        centre.append(float(np.linalg.norm(opening(V, rings[-2], e['n'])[0] - c) / r))
        cx, cy, rs, _ = _middle(rim[:, 0], rim[:, 1]); t = np.linspace(0, 1, 9)[:-1, None, None]
        D = (rim[None, :, :2] * (1 - t) + np.roll(rim, -1, 0)[None, :, :2] * t).reshape(-1, 2)
        flat.append(float(1 - np.hypot(D[:, 0] - cx, D[:, 1] - cy).min() / rs)); nrim.append(len(rim))
        # the iris between its root ring and the ring round the pupil: how far its root lies off the ring's plane (and that as a lean,
        # info); the shell's height under the pupil's drawn edge over that plane; and (info) the lowest view over the plane at which
        # the lens's dome still lies wholly inside the drawn pupil
        X = np.array(sh['iris']['V']); k0, k1 = sh['iris']['rings'][:2]; rho = np.hypot(*p2(X).T); h = hz(X); ft = slice(k0, k0 + k1)
        drop.append(float(abs(h[:k0].mean() - h[ft].mean()) / r))
        tilt.append(float(np.degrees(np.arctan2(abs(h[:k0].mean() - h[ft].mean()), max(rho[:k0].mean() - rho[ft].mean(), 1e-12)))))
        rp = e.get('optics', {}).get('pupil_r'); up = h[k0 + k1:] - h[ft].mean()
        graze.append(None if not rp else float(np.degrees(np.arctan2(up, np.maximum(rp - rho[k0 + k1:], 1e-12)).max())))
        qa = 2 * np.pi * np.arange(72) / 72
        lift.append(None if not rp else float(np.nanmax(_height_at(sh['iris'], p2, hz, rp * np.stack([np.cos(qa), np.sin(qa)], -1)) - h[ft].mean()) / r))
        # the drawn pupil lies inside that ring, and the record's pupil circle on the map is a circle on the shell
        pring.append(None if not rp else float(rho[ft].min() * math.cos(math.pi / k1) / rp))
        pu = (e.get('uv') or {}).get('pupil'); cr = _lift_circle(sh['iris'], pu, p2) if pu else None
        offr.append(None if cr is None or not len(cr) else float(np.abs(cr / cr.mean() - 1).max()))
        # EY6: the wet facing. Slopes of the shell's normals against place, as ONE cap: t = lean + dome x place / r
        N = np.array(sh['iris']['N']); t = np.stack([N @ e1, N @ e2], -1) / np.maximum(N @ n, 1e-9)[:, None]; x = p2(X) / r
        xm, tm = x.mean(0), t.mean(0); K = float(((x - xm) * (t - tm)).sum() / max(((x - xm) ** 2).sum(), 1e-12)); A = tm - K * xm
        dome.append(float(np.degrees(np.arctan(K)))); lean.append([float(np.degrees(np.arctan(a))) for a in A])
        woff.append(float(np.abs(t - A - K * x).max())); lk.append(float(np.hypot(*A) / max(K, 1e-9)))
    R = dict(EY3_cover=[round(v, 3) for v in cover], EY3_iris_under_R=[round(v, 4) for v in under], EY3_cornea_over_R=[round(v, 4) for v in over],
             EY3_centre_off_R=[round(v, 3) for v in centre], EY3_rim_flat_R=[round(v, 3) for v in flat], EY3_rim_vertices=nrim,
             EY3_iris_drop_R=[round(v, 3) for v in drop], EY3_iris_tilt_deg=[round(v, 1) for v in tilt], EY3_pupil_lift_R=[None if v is None else round(v, 4) for v in lift],
             EY3_pupil_round_from_deg=[None if v is None else round(v, 1) for v in graze],
             EY3_pupil_ring=[None if v is None else round(v, 3) for v in pring], EY3_pupil_off_round=[None if v is None else round(v, 4) for v in offr])
    R['EY3_pass'] = bool(min(cover) >= EY3_COVER and min(under) > 0 and min(over) > 0 and max(centre) <= EY3_CENTRE_MAX and max(flat) <= EY3_FLAT_MAX
                         and max(drop) <= EY3_DROP_MAX and all(v is None or v <= EY3_LIFT_MAX for v in lift) and all(v is None or v >= EY3_PUPIL_RING_MIN for v in pring)
                         and all(v is None or v <= EY3_PUPIL_ROUND_MAX for v in offr))
    R.update(EY6_wet_dome_deg=[round(v, 1) for v in dome], EY6_wet_lean_deg=[[round(a, 1) for a in v] for v in lean], EY6_wet_lean_x_dome=[round(v, 2) for v in lk],
             EY6_wet_off=[round(v, 4) for v in woff])
    R['EY6_pass'] = bool(all(EY6_DOME[0] <= v <= EY6_DOME[1] for v in dome) and all(EY6_LEAN[0] <= v <= EY6_LEAN[1] for v in lk)
                         and all(v[0] > 0 and v[1] >= 0 for v in lean) and max(woff) <= EY6_OFF_MAX)
    return R


def _lift_circle(mesh, radius, to2, na=360):
    """the circle of map radius `radius` (1 = the map's edge) on a shell: its radius in the eye's plane at na angles round the map,
    each map point laid on the shell through the triangle that holds it. None where a point lies on no triangle."""
    UV = np.array(mesh['UV']); P = to2(np.array(mesh['V'])); a = 2 * np.pi * np.arange(na) / na
    T = np.stack([0.5 + 0.5 * radius * np.cos(a), 0.5 + 0.5 * radius * np.sin(a)], -1); out = np.full(na, np.nan)
    for f in mesh['F']:
        A = UV[f]; M = np.array([A[1] - A[0], A[2] - A[0]]).T
        if abs(np.linalg.det(M)) < 1e-18: continue
        w = np.linalg.solve(M, (T - A[0]).T).T; ins = (w[:, 0] >= -1e-9) & (w[:, 1] >= -1e-9) & (w.sum(1) <= 1 + 1e-9) & np.isnan(out)
        q = P[f[0]] + w[:, :1] * (P[f[1]] - P[f[0]]) + w[:, 1:] * (P[f[2]] - P[f[0]]); out = np.where(ins, np.hypot(q[:, 0], q[:, 1]), out)
    return None if np.isnan(out).any() else out


EY4_FIBRE_MIN = 0.05        # DEFAULT: the iris's brightness varies round the eye by at least this (std / mean, mid iris). The designer: 0.11-0.2; one flat colour: 0
EY4_TICK_MAX = 0.30         # DEFAULT: share of that variation one harmonic may carry (4 or more a turn). The designer: under 0.1; even ticks: near 1
EY4_ZONE_MIN = 0.06         # DEFAULT: the ring round the pupil differs from the outer iris by at least this (colour distance, linear rgb / mean brightness)
EY4_LIMBAL_MAX = 0.9        # DEFAULT: the iris's outermost edge is darker than its middle: at most this share of its brightness
EY4_PUPIL_MAX = 0.02        # DEFAULT: the pupil's brightness (linear): black
EY4_SAT_GAIN_MAX = 0.05     # DEFAULT: the iris pigment's saturation over the record's iris colour's, where the record's look asks for no gain (the
                            # designer on a plain record: within 0.004; its full colour gain: +0.12 .. +0.20, a khaki iris "a saturated lemon")
EY4_HUE_MAX = 10.0          # DEFAULT (deg): and its hue lies this near the record's (the designer: within 1)
EY4_CHROMA_MIN = 0.15       # a record iris less saturated than this has no hue to hold (grey, silver)
EY4_MAP_MAX = 1024          # the iris map is as large as the body's map, up to this (eye_look.maps.tex_size)
EY4_PUPIL_ROUND_MAX = 0.02  # DEFAULT: a round pupil's drawn edge: its radius varies round the eye by at most this (half the range / the mean). The
                            # designer's own edge wobbles by seed (value noise and a slight oval): 0.03 to 0.05, "a faceted edge, a straight chord"
EY5_WET_ROUGH = (0.08, 0.22)   # DEFAULT: roughness of pupil and iris (medians): one smooth wet surface. Under 0.08 a lamp is a hard dot (a ball
                            # bearing); the shine set's 0.5 (up to round 2) laid every lamp over the whole iris: "the outer iris goes milky"
EY5_WET_SAME = 0.02         # DEFAULT: and the two differ by no more than this: one surface, no lens cap
EY5_PUPIL_METAL_MAX = 0.1   # DEFAULT: the pupil's metal: a dielectric, whose 4 % makes the lamp's highlight white (round 2's rough black metal
                            # mirrored nothing: "a hole or a decal", and the highlight had to be drawn: "a sticker")
EY5_PUPIL_STEP_MAX = 0.02   # DEFAULT: roughness, metal and facing are the same all over the pupil: no lens drawn in it as a disc of its own
EY5_LENS_MIN = 0.003        # DEFAULT (linear): the pupil's brightness varies by at least this (2nd to 98th percentile): the lens's glow, depth
EY5_LENS_STEP_MAX = 0.002   # DEFAULT (linear): and by no more than this between two neighbouring samples (1/40 of its radius): no disc, no edge
EY5_CLEAR_MAX = 0.06        # DEFAULT: the cornea's alpha over the window (median): clear
EY5_MIRROR_MAX = 0.1        # DEFAULT: 1 - roughness, and metal, of every cornea texel that shows: it mirrors no lamp
EY5_GLOW = (0.3, 0.5)       # DEFAULT: the drawn glow's cover at its middle: it READS where no lamp stands at its mirror point (in the rubric's
                            # grazing shot round 3's 0.2 came out at 52 to 55 of 255 over a pupil at 11 to 13: a matte disc; 0.4 at 92 to
                            # 96), and it is soft paint, no highlight of its own (round 2's drawn highlight: 0.95, "a hard-edged flat
                            # white capsule")
EY5_GLOW_EDGE_MAX = 3.0     # DEFAULT (cover per eye radius): its steepest slope: soft (a gauss of 0.2 over 0.2 radii: 0.9; a crisp patch: over 30)
EY5_GLOW_AREA_MAX = 0.35    # DEFAULT: share of the window it covers by 0.05 or more (a cataract: over half)
EY5_GLOW_AT = (0.2, 0.7)    # DEFAULT (x rim radius): its middle lies this far from the eye's, in the upper half
EY5_EDGE_ALPHA_MAX = 0.02   # DEFAULT: the cornea's alpha along its shell's own edges: it ends clear on the skin (no decal rim, no straight outline)
EY5_LIMBUS_MIN = 0.8        # DEFAULT: the limbus's alpha where the skin's edge lies on the map (uv rim_in..rim_out): its polygon is covered
EY5_LIMBUS_LUM_MAX = 0.02   # DEFAULT: the limbus's brightness there (linear): a crease in shadow. Lit as paint, the eyeball's own colour at a
                            # third (0.03, round 3's first try) reads as a rubber ring; round 1's pale grey (0.3) as a gasket
EY5_LIMBUS_WIDTH_MAX = 0.06 # DEFAULT (x rim radius): how much wider than the skin's polygon is deep the shade is at half cover or more (mean round
                            # the eye; four texels more on a small map). Round 2's band: 0.24 radii wide, "an eyeliner ring"
EY5_LIMBUS_REACH = (0.08, 1.5)   # DEFAULT: how far inside the skin's edge the shade reaches (cover 0.1) at the bottom, at most (x rim radius: it
                            # lies on the eyeball's dark edge, not on the iris), and at the top at least this many times that: the brow's shadow


EY9_RISE = (0.24, 0.42)     # DEFAULT (x eye radius): the near level's dome stands this far over the rim: under it the eye reads as a printed disc behind glass (0.24, 22 to 24 Dec: "can they be a lot
                            # better, with a bulbous mucus layer"), over it goggles (0.52: "too bulging"). Traced on photos of living fish, 24 Dec: clownfish 0.36 and 0.46 (iNaturalist 1531121, 368853122), a snapper from above roughly 0.44 and 0.30 (90691343, through water); no trevally yet
EY9_LIP = 0.012             # DEFAULT (x eye radius): at the skin's edge the dome lies at or under it, to this much: it comes out of the socket, no step and no gap
EY9_DRAWN_MAX = 0.10        # DEFAULT (linear): the brightest texel of the pupil in the near eye's map: the highlight is the light's, not a sticker


def eye_dome_checks(C, V, base=None):
    """EY9: the clear dome over the iris (near level, a style's eye.dome; none asked for: no rows). It stands over the rim by EY9_RISE, its foot lies under the
    skin's edge all round (EY9_lip_R = its height over the edge there, the worst), its facings are one even cap (EY9_curve_off), and nothing is painted in the
    pupil (base = the near eye's map, sRGB 0..1). 22 Dec 2026 a highlight painted on the iris and a flat shell passed every eye row: "Eyes might have regressed too"."""
    from .cage.eye import even_rim, frame, rim_loop
    if 'dome' not in (C['eyes'][0].get('shells') or {}): return {}
    rise, lip, off = [], [], []
    for e, rings in zip(C['eyes'], C['openings']['eye_rings']):
        m = e['shells']['dome']; e1, e2, n = frame(e['n']); c, r = np.array(e['c']), e['r']; X = np.array(m['V']) - c; N = np.array(m['N']); k = m['rings'][0]
        lp = rim_loop(V, rings[-2], rings[-3], c, n); a = np.linspace(-np.pi, np.pi, 180, endpoint=False); R, h = even_rim(lp, a), np.interp(a, lp['dense'][0], lp['dense'][2], period=2 * np.pi)      # (the edge as the near level draws it)
        ang = np.arctan2(X @ e2, X @ e1); rad = np.hypot(X @ e1, X @ e2); hz = X @ n; ring = lambda j: [np.interp(a, ang[j * k:(j + 1) * k], v[j * k:(j + 1) * k], period=2 * np.pi) for v in (rad, hz)]
        (r0, h0), (r1, h1) = ring(0), ring(1); at = h1 + (h0 - h1) * (R - r1) / np.maximum(r0 - r1, 1e-12)
        rise.append(float((hz[-1] - h.mean()) / r)); lip.append([float(((at - h) / r).max()), float((r0 / R).min())])
        s = np.stack([N @ e1, N @ e2], -1); P = np.stack([X @ e1, X @ e2], -1) / np.interp(ang, a, R, period=2 * np.pi)[:, None]; K_ = (s * P).sum() / (P * P).sum(); off.append(float(np.abs(s - K_ * P).max()))
    R_ = dict(EY9_rise_R=[round(v, 3) for v in rise], EY9_lip_R=[round(v[0], 4) for v in lip], EY9_foot=[round(v[1], 3) for v in lip], EY9_curve_off=[round(v, 4) for v in off])
    ok = all(EY9_RISE[0] <= v <= EY9_RISE[1] for v in rise) and all(v[0] <= EY9_LIP and v[1] >= EY3_COVER for v in lip) and max(off) <= EY6_OFF_MAX
    if base is not None:
        q = (np.arange(base.shape[0]) + 0.5) / base.shape[0] * 2 - 1; s = np.hypot(q[None], q[:, None]); p = base[s < 0.9 * C['eyes'][0]['uv']['pupil']] ** 2.2
        R_['EY9_drawn_in_pupil'] = round(float((p @ np.array([0.2126, 0.7152, 0.0722])).max()), 4); ok = ok and R_['EY9_drawn_in_pupil'] <= EY9_DRAWN_MAX
    return dict(R_, EY9_pass=bool(ok))


def eye_maps(out):
    """the eye's maps in a build folder, as float arrays 0..1 (base linear rgb), with eye_look.json; None when they are not there."""
    names = ('eye_base.png', 'eye_normal.png', 'eye_orm.png', 'cornea_base.png', 'cornea_orm.png', 'eye_look.json')
    if not all(os.path.exists(os.path.join(out, f)) for f in names): return None
    im = lambda f, m: np.asarray(Image.open(os.path.join(out, f)).convert(m)).astype(float) / 255
    M = dict(base=im('eye_base.png', 'RGB') ** 2.2, normal=im('eye_normal.png', 'RGB'), orm=im('eye_orm.png', 'RGB'),
             cornea=im('cornea_base.png', 'RGBA'), cornea_orm=im('cornea_orm.png', 'RGB'), info=json.load(open(os.path.join(out, 'eye_look.json'))))
    M['cornea'][..., :3] **= 2.2                                                # linear rgb, as the bake's own arrays
    pb = os.path.join(out, 'body_base.png')
    if os.path.exists(pb): M['body_px'] = Image.open(pb).size[0]
    return M


def _polar(img, s0, s1, ns=12, na=360):
    """img sampled on the eye's disc (radius 1 = the map's edge): array (ns, na, ...) over radii s0..s1 and angles 0..2 pi."""
    n = img.shape[0]; s = np.linspace(s0, s1, ns)[:, None]; a = (np.arange(na) / na * 2 * np.pi)[None]
    col = np.clip(((1 + s * np.cos(a)) / 2 * n).astype(int), 0, n - 1); row = np.clip(((1 - s * np.sin(a)) / 2 * n).astype(int), 0, n - 1)
    return img[row, col]


def _hsv(c):
    """(hue deg, saturation) of an rgb colour 0..1 (display values)."""
    import colorsys
    h, sv, _ = colorsys.rgb_to_hsv(*[float(np.clip(v, 0, 1)) for v in c]); return 360 * h, sv


def _patches(mask):
    """sizes of the 4-connected patches of a boolean image, largest first."""
    lab = np.zeros(mask.shape, int); sizes = []
    for i, j in zip(*np.nonzero(mask)):
        if lab[i, j]: continue
        st = [(i, j)]; lab[i, j] = len(sizes) + 1; k = 0
        while st:
            a, b = st.pop(); k += 1
            for u, v in ((a + 1, b), (a - 1, b), (a, b + 1), (a, b - 1)):
                if 0 <= u < mask.shape[0] and 0 <= v < mask.shape[1] and mask[u, v] and not lab[u, v]: lab[u, v] = len(sizes) + 1; st.append((u, v))
        sizes.append(k)
    return sorted(sizes, reverse=True)


def eye_look_checks(M, uv, EY=None, edges=None):
    """EY4 and EY5 from the eye's maps (M = eye_maps(out) or the same dict built by a test) and the cage's map radii (eyes[0].uv).
    EY = the cage's eye block (the record's iris colour and look); edges = the cornea shells' edge rings on the cornea map
    ([(k, 2) uv], from the cage), where the map is read for EY5_edge_alpha (without them: the circle the edges leave inside)."""
    if M is None: return dict(EY4_pass=False, EY5_pass=False, EY4_note='no eye maps in the build folder')
    hole = (M.get('info') or {}).get('drawn') or (M.get('info') or {}).get('hole')      # (`hole` is the engine's form of it: a flat upper edge is other numbers there, and no boxfish or cowfish could be checked)
    if hole and tuple(hole[:1]) + tuple(hole[2:]) != (1.0, 0.0, 2.0):      # a pupil that is no circle (eye_look/outline.py) is measured along its own outline: the maps drawn back to a round one
        from .eye_look import outline; back = lambda im: outline.redraw(np.asarray(im, float), uv['pupil'], ((M['info'].get('look') or {}).get('point')), hole, undo=True); M = dict(M, **{k: back(M[k]) for k in ('base', 'orm', 'normal') if k in M})
    R = {}; lum = M['base'] @ np.array([0.2126, 0.7152, 0.0722]); pu, ed = uv['pupil'], uv['iris_edge']; w = ed - pu
    band = _polar(lum, pu + 0.35 * w, pu + 0.8 * w).mean(0); F = np.abs(np.fft.rfft(band - band.mean())) ** 2
    inner, outer, mid, limb = (_polar(M['base'], pu + a_ * w, pu + b_ * w, 6).reshape(-1, 3).mean(0) for a_, b_ in ((0.05, 0.3), (0.55, 0.85), (0.4, 0.7), (0.96, 1.0)))
    R['EY4_designer'] = (M.get('info') or {}).get('designer')
    R['EY4_fibre'] = round(float(band.std() / max(band.mean(), 1e-9)), 3)
    R['EY4_tick_share'] = round(float(F[4:].max() / max(F[1:].sum(), 1e-12)), 3)
    R['EY4_zone'] = round(float(np.linalg.norm(inner - outer) / max((inner.mean() + outer.mean()) / 2, 1e-9)), 3)
    R['EY4_limbal'] = round(float(limb.mean() / max(mid.mean(), 1e-9)), 3)
    R['EY4_pupil_lum'] = round(float(_polar(lum, 0.1 * pu, 0.9 * pu, 8).mean()), 4)
    # a round pupil's drawn edge is round: the radius at which the pupil's dark gives way, at 180 angles (bilinear, the crossing between samples)
    shape = (EY or {}).get('look') or {}; R['EY4_pupil_round'] = None
    if shape.get('shape', 'round') == 'round' and shape.get('notch') is None and not shape.get('oval'):
        sr = np.linspace(0.7 * pu, min(1.3 * pu, 0.5 * (pu + ed)), 96); prof = _bilinear(lum, sr[:, None], (np.arange(180) / 180 * 2 * np.pi)[None])
        thr = float(np.median(prof[:8])) + 0.25 * max(float(np.median(prof[-8:]) - np.median(prof[:8])), 1e-6); k = np.argmax(prof > thr, axis=0)
        k = np.clip(k, 1, len(sr) - 1); a0, a1 = prof[k - 1, np.arange(180)], prof[k, np.arange(180)]
        re = sr[k - 1] + (sr[k] - sr[k - 1]) * np.clip((thr - a0) / np.maximum(a1 - a0, 1e-9), 0, 1)
        R['EY4_pupil_round'] = round(float(np.ptp(re) / 2 / re.mean()), 4)
    # the iris keeps the record's colour: its pigment (the brighter half of the outer iris: not flecks, not the ring round the
    # pupil, which is a colour of its own), as displayed, against the record's iris colour
    R['EY4_paint'] = (M.get('info') or {}).get('paint'); colour_ok = True
    if EY is not None and EY.get('iris') is not None:
        P = _polar(M['base'], pu + 0.5 * w, pu + 0.85 * w, 8).reshape(-1, 3); pl = P @ np.array([0.2126, 0.7152, 0.0722])
        got = _hsv(P[pl >= np.median(pl)].mean(0) ** (1 / 2.2)); want = _hsv(EY['iris'])
        R['EY4_sat_gain'] = round(got[1] - want[1], 3); R['EY4_hue_off_deg'] = round(abs((got[0] - want[0] + 180) % 360 - 180), 1)
        asked = float((EY.get('look') or {}).get('stylise') or 0) > 0       # a record that asks for colour gain gets it
        colour_ok = asked or (R['EY4_sat_gain'] <= EY4_SAT_GAIN_MAX and (R['EY4_hue_off_deg'] <= EY4_HUE_MAX or want[1] < EY4_CHROMA_MIN))
    R['EY4_map_px'] = int(M['base'].shape[0]); map_ok = M.get('body_px') is None or R['EY4_map_px'] >= min(int(M['body_px']), EY4_MAP_MAX)
    R['EY4_pass'] = bool(not str(R['EY4_designer'] or 'SKIPPED').startswith('SKIPPED') and R['EY4_fibre'] >= EY4_FIBRE_MIN and R['EY4_tick_share'] <= EY4_TICK_MAX
                         and R['EY4_zone'] >= EY4_ZONE_MIN and R['EY4_limbal'] <= EY4_LIMBAL_MAX and R['EY4_pupil_lum'] <= EY4_PUPIL_MAX and colour_ok and map_ok
                         and (R['EY4_pupil_round'] is None or R['EY4_pupil_round'] <= EY4_PUPIL_ROUND_MAX))
    # EY5: one wet surface over pupil and iris; the pupil a dielectric with the lens's glow in it, no disc, no step
    po = _polar(M['orm'], 0.05 * pu, 0.9 * pu, 10); pn = _polar(M['normal'], 0.05 * pu, 0.9 * pu, 10)[..., 2]; io = _polar(M['orm'], pu + 0.15 * w, pu + 0.85 * w, 10)
    R['EY5_pupil_rough'] = round(float(np.median(po[..., 1])), 3); R['EY5_pupil_metal'] = round(float(np.median(po[..., 2])), 3)
    R['EY5_iris_rough'] = round(float(np.median(io[..., 1])), 3)
    R['EY5_pupil_step'] = round(float(max(np.ptp(po[..., 1]), np.ptp(po[..., 2]), np.ptp(pn))), 3)
    pl = _bilinear(lum, np.linspace(0.02 * pu, 0.9 * pu, 40)[:, None], (np.arange(120) / 120 * 2 * np.pi)[None])
    R['EY5_lens_glow'] = round(float(np.percentile(pl, 98) - np.percentile(pl, 2)), 4)
    R['EY5_lens_step'] = round(float(max(np.abs(np.diff(pl, axis=0)).max(), np.abs(pl - np.roll(pl, 1, axis=1))[10:].max())), 4)
    # the cornea: clear, no mirror, one soft faint glow; the limbus a crease in shadow with a round outline
    ca, co = M['cornea'], M['cornea_orm']; rim = uv['rim']; al = ca[..., 3]; n = al.shape[0]
    q = (np.arange(n) + 0.5) / n * 2 - 1; X, Y = np.meshgrid(q, -q); S = np.hypot(X, Y)
    R['EY5_window_alpha'] = round(float(np.median(_polar(al, 0.05, 0.6 * rim, 6))), 3)
    show = al > 0.02
    R['EY5_mirror'] = round(float(max((1 - co[..., 1])[show].max(), co[..., 2][show].max())), 3) if show.any() else 0.0
    win = S < 0.72 * rim; peak = float(al[win].max()); hot = win & (al >= max(0.5 * peak, 0.02)); gy, gx = np.gradient(al)
    R['EY5_glow'] = round(peak, 3); R['EY5_glows'] = len(_patches(hot)) if peak >= 0.02 else 0
    R['EY5_glow_edge'] = round(float(np.hypot(gx, gy)[win].max() * n * rim / 2), 2)
    R['EY5_glow_area'] = round(float((win & (al >= 0.05)).sum() / max((S < rim).sum(), 1)), 4)
    R['EY5_glow_at'] = [round(float((X * al)[hot].sum() / al[hot].sum() / rim), 3), round(float((Y * al)[hot].sum() / al[hot].sum() / rim), 3)] if peak >= 0.02 else None
    if edges:
        t = np.linspace(0, 1, 16, endpoint=False)[None, :, None]; E = np.concatenate([(np.asarray(g)[:, None] * (1 - t) + np.roll(np.asarray(g), -1, 0)[:, None] * t).reshape(-1, 2) for g in edges])
        R['EY5_edge_alpha'] = round(float(al[np.clip(((1 - E[:, 1]) * n).astype(int), 0, n - 1), np.clip((E[:, 0] * n).astype(int), 0, n - 1)].max()), 3)
    else: R['EY5_edge_alpha'] = round(float(al[S >= min(uv.get('edge_in', 1.0), 1.0) - 2.0 / n].max()), 3)
    r_in, r_out = uv.get('rim_in', 0.96 * rim), uv.get('rim_out', rim)
    lim = _polar(ca, r_in, r_out, 4); R['EY5_limbus_alpha'] = round(float(lim[..., 3].min()), 3)
    R['EY5_limbus_lum'] = round(float((lim[..., :3] @ np.array([0.2126, 0.7152, 0.0722])).max()), 3)
    sr = np.linspace(0.72 * rim, min(1.25 * rim, 1.0), 240); ring = _bilinear(al, sr[:, None], (np.arange(360) / 360 * 2 * np.pi)[None]); ds = sr[1] - sr[0]      # outside the glow's window
    R['EY5_limbus_width'] = round(float(((ring >= 0.5).sum(0) * ds).mean() / rim - (r_out - r_in) / rim), 3)
    reach = lambda a0, a1: float(np.median(np.clip(r_in - sr[np.argmax(ring[:, a0:a1] >= 0.1, axis=0)], 0, None)) / rim) if (ring[:, a0:a1] >= 0.1).any() else 0.0
    R['EY5_limbus_reach'] = [round(reach(250, 291), 3), round(reach(70, 111), 3)]             # below, and at the top
    at = R['EY5_glow_at']; tx = 2.0 / (n * rim)                                               # one texel, in rim radii
    # (an eye under a brow has the orbit's own skin over the shell's edge, and no shade painted on the shell: what of one shows before that skin is a line of specks on the cheek)
    under = bool((EY or {}).get('brow')); shaded = float(ring[(sr >= 0.95 * rim)].max()) <= EY5_CLEAR_MAX if under else bool(
        R['EY5_limbus_alpha'] >= EY5_LIMBUS_MIN and R['EY5_limbus_lum'] <= EY5_LIMBUS_LUM_MAX and R['EY5_limbus_width'] <= EY5_LIMBUS_WIDTH_MAX + 4 * tx
        and R['EY5_limbus_reach'][0] <= EY5_LIMBUS_REACH[0] + 2 * tx and R['EY5_limbus_reach'][1] >= EY5_LIMBUS_REACH[1] * max(R['EY5_limbus_reach'][0], tx))
    R['EY5_pass'] = bool(EY5_WET_ROUGH[0] <= R['EY5_pupil_rough'] <= EY5_WET_ROUGH[1] and EY5_WET_ROUGH[0] <= R['EY5_iris_rough'] <= EY5_WET_ROUGH[1]
                         and abs(R['EY5_pupil_rough'] - R['EY5_iris_rough']) <= EY5_WET_SAME and R['EY5_pupil_metal'] <= EY5_PUPIL_METAL_MAX
                         and R['EY5_pupil_step'] <= EY5_PUPIL_STEP_MAX and R['EY5_lens_glow'] >= EY5_LENS_MIN and R['EY5_lens_step'] <= EY5_LENS_STEP_MAX
                         and R['EY5_window_alpha'] <= EY5_CLEAR_MAX and R['EY5_mirror'] <= EY5_MIRROR_MAX
                         and EY5_GLOW[0] <= R['EY5_glow'] <= EY5_GLOW[1] and R['EY5_glows'] == 1 and R['EY5_glow_edge'] <= EY5_GLOW_EDGE_MAX
                         and R['EY5_glow_area'] <= EY5_GLOW_AREA_MAX and at is not None and EY5_GLOW_AT[0] <= float(np.hypot(*at)) <= EY5_GLOW_AT[1] and at[1] > 0
                         and R['EY5_edge_alpha'] <= EY5_EDGE_ALPHA_MAX and shaded)
    return R


def _bilinear(img, s, a):
    """img (2D) on the eye's disc at radii s and angles a (broadcast), between texels."""
    n = img.shape[0]; fx = (1 + s * np.cos(a)) / 2 * n - 0.5; fy = (1 - s * np.sin(a)) / 2 * n - 0.5
    x0 = np.clip(np.floor(fx).astype(int), 0, n - 2); y0 = np.clip(np.floor(fy).astype(int), 0, n - 2); u = np.clip(fx - x0, 0, 1); v = np.clip(fy - y0, 0, 1)
    return img[y0, x0] * (1 - u) * (1 - v) + img[y0, x0 + 1] * u * (1 - v) + img[y0 + 1, x0] * (1 - u) * v + img[y0 + 1, x0 + 1] * u * v


def cornea_edges(C):
    """the cornea shells' edge rings on the cornea map: [(k, 2) uv] from the cage's eye rows."""
    return [np.array(e['shells']['cornea']['UV'])[:e['shells']['cornea']['rings'][0]] for e in C.get('eyes', []) if e.get('shells')]

FM1_STEP = 0.00005      # DEFAULT: arc (SL) over which a crease is looked for: a tenth of a texel of the 2048 body map, so the
                        # rounding of a narrow back or keel (radius >= 0.1 % SL: under 3 deg over this arc) is not a crease
FM1_CREASE_MAX = 8.0    # DEFAULT: most the loft's normal may turn over FM1_STEP (deg). The 28 traced records: <= 3.1; straight
                        # lines between the rows of a traced section: 19 to 42 (export r5, stripes along the body, dark rims)
FM1_WINDOW = 0.06       # DEFAULT: a ripple is what is left of the flank normal's fore-aft angle after its mean over this length (SL)
FM1_RIPPLE_LINES = (0.35, 0.7, np.pi / 2, 2.45, 2.8)   # DEFAULT: lines along the body (theta from the dorsal midline) the ripple is read on: the
                        # back and belly too (behind the record's gill opening; the widest line over the whole body). On the widest line alone the side outline's kinks at the fin origins never showed (trevally
                        # 0.5 deg there, 3.4 near the belly: hard rings round the body in the bake, Gary 29 Nov)
FM1_TRUNK_END = 0.85    # DEFAULT: back and belly lines end here (share of XEND): behind it the stalk narrows faster than FM1_WINDOW's mean follows
FM1_RIPPLE_MAX = 1.5    # DEFAULT: rms of that ripple (deg). The 28 traced records: <= 1.0; a top view's trace jitter carried into
                        # the half-width: 2.9 (export r5, vertical bands)


def _loft_normal(form, P, e):
    g = np.stack([form.sd_body(P + v) - form.sd_body(P - v) for v in np.eye(3) * e], -1)
    return g / (np.linalg.norm(g, axis=-1, keepdims=True) + 1e-15)


FM1_ORBIT_GATED = True   # the swelling round the eye is held to FM1 too. (PR #109's tissue left a crease where it met the brow and snout, the
                         # boxy roof: 28-37 deg on the 28 traced fish; the swelling that replaced it: <= 5.3 on the body's sections and
                         # on FM1_ORBIT_SECTIONS sections through the swelling itself)
FM1_ORBIT_SECTIONS = 13  # DEFAULT: sections through the swelling round the eye, evenly from its front end to its rear end


def form_fair(form):
    """FM1 on the record loft (the tissue round the eye set aside), with the tissue's own crease listed. See _form_fair."""
    orb = getattr(form, '_orb', None)
    try:
        form._orb = None; R = _form_fair(form)
    finally:
        form._orb = orb
    if orb is not None:
        T = _form_fair(form); cr, at = max((T['FM1_crease_deg'], T['FM1_crease_at_xy']), _orbit_crease(form, True))
        R['FM1_orbit_crease_deg'] = cr; R['FM1_orbit_crease_at_xy'] = at
        if FM1_ORBIT_GATED: R['FM1_pass'] = bool(R['FM1_pass'] and cr <= FM1_CREASE_MAX)
    return R


def _section_crease(form, xs):
    """the most the loft's normal turns, in the section plane, over FM1_STEP of arc round the sections at xs: (deg, [x, y])."""
    th = np.linspace(0, np.pi, 20001); crease = 0.0; at = None
    for x in xs:
        P = form.loft_point(np.full(th.shape, x), th); n = _loft_normal(form, P, 5e-6); n[:, 0] = 0
        n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-15
        arc = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
        j = np.clip(np.searchsorted(arc, arc + FM1_STEP), 0, len(th) - 1)
        t = np.degrees(np.arccos(np.clip((n * n[j]).sum(1), -1, 1))); k = int(t.argmax())
        if t[k] > crease: crease = float(t[k]); at = [round(float(x), 3), round(float(P[k, 1]), 3)]
    return round(crease, 1), at


def _orbit_crease(form, where=False):
    """FM1's crease on sections through the swelling round the eye (the body's 15 sections can all miss a small eye)."""
    w = form._orb['far'] * form.er; xs = np.clip(form.ex + np.linspace(-0.98, 0.98, FM1_ORBIT_SECTIONS) * w, 0.02 * form.XEND, 0.98 * form.XEND)
    c = _section_crease(form, np.unique(xs)); return c if where else c[0]


def _form_fair(form):
    """FM1: the body loft (level 0, before plates) is fair. crease = the most its normal turns, in the section plane, over
    FM1_STEP of arc round a section (15 sections along the body); ripple = rms of the flank normal's fore-aft angle along
    the widest line, less its running mean over FM1_WINDOW. Both are zero on a smooth loft and neither needs a bake."""
    X = form.XEND; crease, at = _section_crease(form, np.linspace(0.08, 0.92, 15) * X)
    xs = np.arange(0.05 * X, 0.95 * X, 0.001); k = int(FM1_WINDOW / 0.001) | 1; ripple, rline = 0.0, None
    g0 = float(form.rec.get('gill_u', 0.0) or 0.0)
    for th in FM1_RIPPLE_LINES:
        ax = np.degrees(np.arcsin(np.clip(_loft_normal(form, form.loft_point(xs, np.full(xs.shape, th)), 1e-4)[:, 0], -1, 1)))
        hp = ax - np.convolve(np.pad(ax, k // 2, mode='edge'), np.ones(k) / k, 'valid')
        if th != np.pi / 2: hp = hp[(xs >= g0) & (xs <= FM1_TRUNK_END * X)]   # back and belly lines: the trunk only (the head's nose round and jaw seam, and the stalk's narrowing to the tail root, turn on purpose: a running mean cannot follow them)
        else: hp = hp[xs <= X - float(getattr(form, 'tail_close', 0.0) or 0.0) - FM1_WINDOW / 2]   # the side line stops half a window before the
        # designed tail close (form.tail_close, held by TJ1/TL1 instead): its onset is a turn on purpose, which a running mean cannot follow
        # (round 1 of the critic loop moved the close's start to ~0.93 XEND, inside this line's old 0.95 end: damsel 1.42 -> 1.89 deg on the onset alone)
        r = float(np.sqrt((hp ** 2).mean()))
        if r > ripple: ripple, rline = r, round(float(th), 2)
    return dict(FM1_crease_deg=crease, FM1_crease_at_xy=at, FM1_ripple_deg=round(ripple, 2), FM1_ripple_line_theta=rline,
                FM1_pass=crease <= FM1_CREASE_MAX and ripple <= FM1_RIPPLE_MAX)


FM2_STEP = 0.001        # DEFAULT: the skin is sampled half a cell of the dense form apart (SL)
FM2_SLOPE_MAX = 1.25    # DEFAULT: steepest rise of bone over the bare body, rise over run: form.PLATE_SLOPE (45 deg) and a quarter. A plate
                        # cut off square at its outline measures its whole step over one sample (6 for a 0.6 % SL step)


def plate_fair(form):
    """FM2: bone plates shape the skin as one surface. Thickness of bone over the bare body, sampled on the skin every
    FM2_STEP along the body and round the section across every plate: nowhere may it rise faster than FM2_SLOPE_MAX. A
    wall (a plate cut off square, an outline edge left out of its fade) is sharper than the dense form's 0.2 % SL cells
    carry: marching cubes makes a staircase of it and the bake writes saw teeth along the plate (export r6)."""
    if not getattr(form, 'PLATES', None): return dict(FM2_plate_slope_max=0.0, FM2_pass=True)
    x0 = max(min(p['poly'][:, 0].min() for p in form.PLATES) - 0.01, FM2_STEP); x1 = min(max(p['poly'][:, 0].max() for p in form.PLATES) + 0.01, form.XEND)
    xs = np.arange(x0, x1, FM2_STEP); X, TH = np.meshgrid(xs, np.linspace(0.01, np.pi - 0.01, 400), indexing='ij')
    S = form.loft_point(X.ravel(), TH.ravel()); T = form.plates(S)[0].reshape(X.shape); S = S.reshape(X.shape + (3,)); worst = 0.0; at = None
    for ax in (0, 1):
        q = np.abs(np.diff(T, axis=ax)) / np.maximum(np.linalg.norm(np.diff(S, axis=ax), axis=-1), 0.25 * FM2_STEP)
        if q.max() > worst: i, j = np.unravel_index(int(np.argmax(q)), q.shape); worst = float(q.max()); at = [round(float(X[i, j]), 4), round(float(np.degrees(TH[i, j])), 1)]
    return dict(FM2_plate_slope_max=round(worst, 2), FM2_plate_slope_at_x_theta=at, FM2_plate_step_max_pctSL=round(float(T.max()) * 100, 3),
                FM2_pass=worst <= FM2_SLOPE_MAX)


FM4_WINDOW = 0.004      # DEFAULT (SL): two cells of the dense form: a groove turned within it is a staircase in the bake, whatever FM1_STEP says
FM4_GROOVE_MAX = 12.0   # DEFAULT: most the skin over the crown may turn INWARD over FM4_WINDOW (deg). The bead on the traced skull (to 22 Dec): 15 to 74


def crown_groove(form):
    """FM4: the head's crown is one convex sheet from its ridge down to the flank. On 12 sections from the snout to the gill cover's
    rear line, over the sheet and a fifth beyond its foot, outside the eye's swelling, the most the section turns inward over FM4_WINDOW of arc.
    (FM1 looks for a crease over a tenth of a texel: a groove rounded over 0.3 % SL passed it and still baked as saw teeth.)"""
    Ct = getattr(form, '_crown', None)
    if Ct is None: return dict(FM4_groove_deg=0.0, FM4_pass=True)
    from . import form as _f
    th = np.linspace(0, np.pi / 2, 2001); worst = 0.0; at = None; h = FM4_WINDOW / 2
    for x in np.linspace(0.02, Ct['x1'], 12):
        P = form.loft_point(np.full(th.shape, x), th); t = np.diff(P[:, 1:], axis=0); L = np.linalg.norm(t, axis=1); arc = np.cumsum(L) - L / 2
        a = np.degrees(np.unwrap(np.arctan2(t[:, 0], t[:, 1]))); g = np.arange(h, arc[-1] - h, h / 5)
        turn = np.interp(g + h, arc, a) - np.interp(g - h, arc, a); y = np.interp(g, arc, P[1:, 1])
        c, a_, _b = form.sec(x); turn = np.where(y > c + a_ * (1 - (1.2 * np.interp(x, Ct['xs'], Ct['foot'])) ** 2), turn, 0.0)
        if getattr(form, 'er', 0) > 0: turn = np.where(np.hypot(x - form.ex, y - form.eyy) / form.er > _f.RING_R[1], turn, 0.0)
        k = int(turn.argmax())
        if turn[k] > worst: worst = float(turn[k]); at = [round(float(x), 3), round(float(y[k]), 3)]
    return dict(FM4_groove_deg=round(worst, 1), FM4_groove_at_xy=at, FM4_pass=worst <= FM4_GROOVE_MAX)


JW1_TOL = 0.25    # DEFAULT: share of the record's width (plus skin) the head may stand off it on the jaw's lower edge
JW1_FRONT = 0.15  # DEFAULT: the first share of the jaw's length (the chin) is left out: the round snout closes it on the midline


def jaw_width_check(form):
    """JW1: the lower jaw is built to the record's width. On the mandible's lower edge (record jaw.mandibleLow, x and y), from
    JW1_FRONT of the way from the chin to the jaw joint back to the joint, the head's half-width (form.z_on) is the record's z
    plus form.JAW_SKIN, no more than JW1_TOL wider than it. The traced loft alone was a wide oval box there (trevally: 2.3 x the record's width
    at the lower edge a third of the way back): the jaw ridge stood on its side, a box step under the lower lip and a ball chin."""
    from .form import JAW_SKIN
    lo = (form.rec.get('jaw') or {}).get('low')
    if not lo or len(lo) < 2: return dict(JW1_pass=True, JW1_worst_share=None)
    l_ = np.array(sorted(lo, key=lambda p: p[0]), float); xj = float(form.rec['jaw_joint'][0])
    from .form import JAW_FADE
    Jw = getattr(form, '_jaw', None)     # as far back as the jaw is built whole (behind that it hands back to the cheek)
    xe = Jw['xe'] - JAW_FADE * (Jw['xe'] - Jw['x0']) if Jw else min(xj, l_[-1, 0])
    xs = np.linspace(l_[0, 0] + JW1_FRONT * (xe - l_[0, 0]), xe, 12)
    ys, zs = np.interp(xs, l_[:, 0], l_[:, 1]), np.interp(xs, l_[:, 0], l_[:, 2]) + JAW_SKIN
    lifted = 0
    if getattr(form, '_jaw', None):   # read on the edge the jaw is built to: a record edge drawn above the mouth line (blenny,
        yl = form._jaw_lines(xs)[3]    # porcupinefish: the trace's lines and its outline disagree) is taken under it by the builder
        lifted = int(np.sum(ys > yl + 1e-3)); ys = np.minimum(ys, yl)
    ys = np.maximum(ys, form.BOT(xs) + 1e-4)          # an edge drawn under the outline is read on the outline
    z = np.array([float(form.z_on(np.array(x), np.array(y))) for x, y in zip(xs, ys)])
    bound = 0
    if Jw:      # a jaw no narrower than the narrowest convex one the traced outline leaves room for (form.JAW_N_MIN): a record
                # lower edge narrower than that, close over the outline's keel under a wide mouth line, would need a dented section (JW2)
        from .form import JAW_N_MIN
        floor = form.jaw_round(xs, ys, form.sec(xs), n=JAW_N_MIN)[0]; bound = int(np.sum(floor > zs)); zs = np.maximum(zs, floor)
    off = np.maximum(z - zs - JAW_SKIN, 0) / zs; k = int(off.argmax())     # within one more skin's thickness is not a step (a 0.1 % SL chin on a tiny jaw)        # wider than the jaw only: the traced top view caps the width (SIL2), so a
                                                                   # record ramus wider than the traced head is the trace's question, not a box
    return dict(JW1_worst_share=round(float(off[k]), 3), JW1_worst_at_x=round(float(xs[k]), 3), JW1_edge_lifted=lifted, JW1_convex_bound=bound,
                JW1_pass=bool(off[k] <= JW1_TOL))


JW2_TOL = 3.0     # DEFAULT: most the lower jaw may turn a section back on itself (deg) past what the traced loft already does there


def _reverse_turn(P):
    """largest turn (deg) of a section curve against its own sense: a convex section turns one way all along (0 here); a
    section that turns in and out again is the size of that dent."""
    d = np.diff(P, axis=0); a = np.unwrap(np.arctan2(d[:, 1], d[:, 0])); a = a * np.sign(a[-1] - a[0] or 1.0)
    return float(np.degrees(np.max(np.maximum.accumulate(a) - a)))


# ---- head plates and lips as geometry (cage/plates.py, cage/mouth.lip_rows). Ceiling rubric round of 4 Dec 2026: "the head plates
# exist only in the normal map; in grey the form is a smooth hull" (the judge's grey shots drop the normal map).
PL1_STEP_MIN = 0.0012   # DEFAULT (SL): a bevel row stands at least this far over its margin row in the form (a third of the lowest plate's step, preopercle 0.33 % SL)
PL1_ROW_MIN = 0.7       # DEFAULT: ... on this share of the row's points (towards its two ends the row closes on the margin)
PL1_GAP_MIN = 0.0008    # DEFAULT (SL): a gap row lies at least this far under the form's skin (plates.GAP_D 0.25 % SL, less the plate's own bevel there)
PL1_EDGE_END = 3        # DEFAULT: ... read between the end pairs over which a row that runs on past its plate comes to its wall (plates.EDGE_END)
PL1_EDGE_MAX = 0.004    # DEFAULT (SL): a bevel row lies no further than this along the skin from its margin row (over plates.EDGE_W 0.3 % SL, under the
                        # narrowest bevel the form lays, 0.4 % SL x plates.BEVEL_REACH): the plate's edge is a wall, not a ribbon
PL1_STEP_W_MAX = 1.6    # DEFAULT: on a buried margin the bevel row lies within this many of the plate's bevel widths from its margin row along the skin
                        # (plates.BEVEL_REACH 1.1, held to BEVEL_ROOM of its edge): the skin's step is the bone's own edge, not a ribbon
LP1_DEPTH_MIN = 0.0004  # DEFAULT (SL): the fold behind a lip lies at least this far under the line from the lip's crest to the row behind the fold
LP1_ROW_MIN = 0.7       # DEFAULT: ... on this share of the columns (at the tips and corners the fold runs out)
LP1_CORNER_MAX = 0.6    # DEFAULT: the fold on the mouth corner's spoke is at most this share of the lips' median fold depth (form.lip_at: nothing straight behind the corner)
PL1_TOP = 0.6           # DEFAULT: over a gap row the margin row stands at least this share of its bevel row's height over the bare body: the plate is
                        # flat to its margin and falls into the gap as a wall (plates.edge). At the bevel's foot the edge was two slopes into a V
PL2_STAND_MIN = 0.5     # DEFAULT: a plate that stands on another (the preopercle on the gill cover) is at least this share of its own step thicker,
                        # one bevel inside its free margin, than the bone one bevel outside it ...
PL2_SHARE = 0.6         # DEFAULT: ... on this share of the margin's points (at its ends the margin runs out)
LP1_RICTAL_MIN = 0.0003 # DEFAULT (SL): the corner spoke's crest vertex lies at least this far under the chord from the corner to the fold row: the rictal
                        # fold (cage/mouth.py; a tenth of the lip's thickness, under the least the lining lets it sink)
LP2_IN = 0.001          # DEFAULT (SL): ... read half a cell of the dense form under the skin
LP2_CREST = 0.4         # the lip's face reaches this share of its height from the mouth line (form.LIP_CREST, held here so a form built with another is caught)
LP2_SHARE = 0.15        # DEFAULT: the fold behind a lip cuts no deeper than this share of its own depth into the lip's face in front of its crest
MO2_TOL = 0.001         # DEFAULT (SL): a loop round the mouth may lie this far over the mouth line on its lip's side
TL1_MAX = 0.003         # DEFAULT (SL): half-width of the body's last ring: 1.5 x the least a section can have (form.HW_MIN)


NO_COVER = 'no gill cover on this fish (skeleton.gills.step 0): its edge is not read'


def no_cover(form):
    """A record that says skeleton.gills.step 0, exactly, has a gill opening with no cover standing over it: a slit in a box of bone.
    What the checks ask of a cover's free edge (PL1, PL3, GJ1's round, GC2) is then not applicable; one skin, no slivers, no crossing
    and no dark hole (GJ1, GC1, GC3) still are."""
    return any(p['name'] == 'gill cover' and p['step'] == 0 for p in getattr(form, 'PLATES', []))


def plate_rows_check(C, V, form):
    """PL1: bone plates are geometry in one skin. Every plate row the cage lays (C['plate_rows']) reads as a step: its bevel row
    stands on the plate's step over the margin (over an opening, over the bare body under the free edge's fold), at no more than
    the bone's own bevel from it: over an opening the fold from the crest row to the margin is at most PL1_EDGE_MAX wide along the
    skin; on a buried margin (the preopercle's over the gill cover) the bevel row lies within PL1_STEP_W_MAX of the plate's bevel width
    from its margin. A cage with gill slits lays the gill cover's rows on both sides. (Only in the normal map, the plates are gone
    wherever the map is: the rubric's grey shots, a far LOD.) Up to round 3 of the critic loop PL1 also asked for the rows to be
    shaded sharp, a gap row sunk behind a buried margin and the bevel row slid to a wall over it: the separate-plate build that
    critiques r0-r2 and export r19 read as a shell; GC1 now holds the cover's skin to one surface."""
    rows = C.get('plate_rows'); names = [p['name'] for p in getattr(form, 'PLATES', [])]
    if rows is None: return dict(PL1_pass=False, PL1_rows=[], PL1_note='no plate rows in this cage')
    bad = []; share = []; edge = []; stepw = []
    bevel_of = {p['name']: float(p['bevel']) for p in getattr(form, 'PLATES', [])}
    along = lambda a, m: (lambda d, n: np.linalg.norm(d - (d * n).sum(1, keepdims=True) * n, axis=1))(V[a] - V[m], grad(form.sd_body, V[m]))
    bare = no_cover(form)
    for p in rows:
        if not p.get('bevel') or bare and p['name'] == 'gill cover': continue
        b, m = np.array(p['bevel'][1:-1], int), np.array(p['margin'][1:-1], int); e = lambda v: form.sd_body(V[v])      # the cage's own heights over the bare body
        whole = len(p['bevel']) == len(p['margin'])
        if whole:
            # (over an opening the margin lies low on the fold, plates.round_edge, and the step is over the body under it: PL3)
            st = e(b) if p.get('open') else e(b) - e(m)
            sh = float(np.mean(st >= PL1_STEP_MIN)) if len(b) else 1.0; share.append(sh)
            if sh < PL1_ROW_MIN: bad.append(f"{p['name']} {p['side']:+d}: bevel row not on the plate's step")
        cr = p.get('crest')
        if p.get('open') and cr and len(cr) == len(p['margin']):          # the free edge: a thin fold from the crest row to the margin
            pr = list(zip(cr, p['margin']))[PL1_EDGE_END:-PL1_EDGE_END]
            if pr:
                k_, m_ = (np.array(c, int) for c in zip(*pr)); w = along(k_, m_); edge.append(float(np.quantile(w, PL1_ROW_MIN)))
                if np.mean(w <= PL1_EDGE_MAX) < PL1_ROW_MIN: bad.append(f"{p['name']} {p['side']:+d}: the free edge is a ribbon ({np.quantile(w, PL1_ROW_MIN) * 100:.2f} % SL wide)")
        elif whole and not p.get('open') and p['name'] in bevel_of:      # a buried margin: the step is the bone's own bevel, not a ribbon
            pr = [(vb, vm) for vb, vm in zip(p['bevel'], p['margin']) if vb != vm][PL1_EDGE_END:-PL1_EDGE_END] or [(vb, vm) for vb, vm in zip(p['bevel'], p['margin']) if vb != vm]
            if pr:
                b_, m_ = (np.array(c, int) for c in zip(*pr)); w = along(b_, m_) / bevel_of[p['name']]; stepw.append(float(np.quantile(w, PL1_ROW_MIN)))
                if np.mean(w <= PL1_STEP_W_MAX) < PL1_ROW_MIN: bad.append(f"{p['name']} {p['side']:+d}: the step is a ribbon ({np.quantile(w, PL1_ROW_MIN):.2f} bevels wide)")
    have = Counter(p['name'] for p in rows)
    if C.get('junctions') and 'gill cover' in names and have['gill cover'] < 2: bad.append('gill cover: no rows on its free margin')
    return dict(PL1_pass=not bad, PL1_rows=sorted(have), PL1_faults=bad, PL1_bevel_share_min=round(min(share), 2) if share else None,
                PL1_edge_w_max_pctSL=round(max(edge) * 100, 3) if edge else None, PL1_step_w_max_bevels=round(max(stepw), 2) if stepw else None, **(dict(PL1_note=NO_COVER) if bare else {}))


PL3_TOP = 0.6           # DEFAULT: over an opening (the gill cover's slit) the plate stands to its own edge: the crest row of the round over the edge
                        # (plates.round_edge, at ROUND_CREST 55 deg: 0.79 of the plate's step) at least this share of its bevel row's height over the bare body ...
PL3_FLAP = 0.002        # DEFAULT (SL): ... of the free edge's fold thickness (plates.FLAP_T, held here), or of the bevel row's height where that is less:
                        # since round 4 of the critic loop the edge is a thin fold of the skin over the bone that thins to it, not the bone's whole step
PL3_OPEN_MIN = 0.0005   # DEFAULT (SL): ... and the body's lip lies at least this far behind the round's rearmost point along the skin (the opening is real) ...
PL3_OPEN_MAX = 0.004    # DEFAULT (SL): ... and no further (critique r0: "the designed gill crease may be at most 0.4 % L wide"; head round 5's lip 0.5 % SL
                        # behind a flap's edge and 0.42 % SL under the skin read as "a black slot, not a flap of skin" in grey)
PL3_ROW_MIN = 0.5       # DEFAULT: ... on this share of the row's middle pairs (between its end pairs, plates.EDGE_END)
PL4_TOP = 0.6           # DEFAULT: the preopercle's limb: the ring in front of its margin (its shoulder row) stands at least this share of the margin's
                        # height over the bare body: a level bar, not a step cut into the cheek
MX2_TOL = 0.003         # DEFAULT (SL): the maxilla plate reaches to within this of the end of the record's maxilla line ...
MX2_JOINT = 0.01        # ... held short of the jaw joint by this (form.MAXILLA_JOINT, held here so a form built with another is caught)
MX2_TAIL_MIN = 0.004    # ... where the line ends at least this far behind the mouth corner (form.MAXILLA_TAIL_MIN, held here)


def open_margin_check(C, V, form):
    """PL3: a plate over an opening stands to its own edge over a thin dark crease. For each plate row over an opening (open: the gill
    cover over its slit) the fold at its edge (plates.round_edge) stands: its crest row at PL3_TOP of the fold's thickness (PL3_FLAP, or
    the bevel row's height over the bare body where that is less); and the body's lip under it lies PL3_OPEN_MIN to PL3_OPEN_MAX behind the round's rearmost point along
    the skin, on PL3_ROW_MIN of the row's middle pairs. (At the outline's height the cover sloped down to the flap and the slit was
    closed under it: "bony plates read as creases and slabs in grey", ceiling round 4; 0.5 % SL behind a knife edge it was a black slot.)"""
    if no_cover(form): return dict(PL3_pass=True, PL3_rows=0, PL3_note=NO_COVER)
    rows = [p for p in C.get('plate_rows') or [] if p.get('open')]; bad = []; top = []; gap = []
    for p in rows:
        b, m, l = (np.array(p[k][1:-1] if k != 'lip' else p.get('lip') or [], int) for k in ('bevel', 'margin', 'lip'))
        cr = np.array((p.get('crest') or p['margin'])[1:-1], int)
        if len(l) != len(m): bad.append(f"{p['name']} {p['side']:+d}: no body lip under the margin"); continue
        k = slice(PL1_EDGE_END - 1, len(m) - PL1_EDGE_END + 1) if len(m) > 2 * PL1_EDGE_END else slice(0, len(m))
        b, m, l, cr = b[k], m[k], l[k], cr[k]; ok = l >= 0
        eb, ec = form.sd_body(V[b]), form.sd_body(V[cr]); tp = float(np.mean(ec >= PL3_TOP * np.minimum(eb, PL3_FLAP))) if len(b) else 0.0; top.append(tp)
        if tp < PL3_ROW_MIN: bad.append(f"{p['name']} {p['side']:+d}: the cover runs out flat at its edge over the opening (no fold)")
        if ok.any():
            n = grad(form.sd_body, V[m[ok]]); t = np.array([1.0, 0, 0]) - n[:, :1] * n; t /= np.linalg.norm(t, axis=1, keepdims=True) + 1e-12
            rear = np.max(np.stack([((V[q[ok]] - V[m[ok]]) * t).sum(1) for q in (b, cr, m)]), 0)      # the round's rearmost point, along t from the margin
            d = ((V[l[ok]] - V[m[ok]]) * t).sum(1) - rear; g = float(np.mean((d >= PL3_OPEN_MIN) & (d <= PL3_OPEN_MAX))); gap.append(float(np.median(d)))
            if g < PL3_ROW_MIN: bad.append(f"{p['name']} {p['side']:+d}: the opening " + ("closed under the plate's edge" if np.median(d) < PL3_OPEN_MIN else "a slot behind the plate's edge"))
        else: bad.append(f"{p['name']} {p['side']:+d}: no body lip under the margin")
    return dict(PL3_pass=not bad, PL3_rows=len(rows), PL3_faults=bad, PL3_top_share_min=round(min(top), 2) if top else None,
                PL3_open_median_min_pctSL=round(min(gap) * 100, 3) if gap else None, PL3_open_median_max_pctSL=round(max(gap) * 100, 3) if gap else None)


GJ1_ASPECT_MAX = 15.0   # DEFAULT: no skin triangle in the head is longer than this many times its width (critique r0 fault 1's check: "no triangle with an
                        # aspect ratio over 15 within 0.25 L of the snout") ...
GJ1_REACH = 0.03        # DEFAULT (SL): ... read from the snout to 0.25 SL or to this far behind the gill cover's rear edge, whichever is further (the cover's
                        # edge lies at 0.27-0.34 SL on the four critic-loop fish: at 0.25 the check would not see the fault it is for) ...
                        # ... outside the designed rows' own strips (a face whose corners all lie on plate rows or a nostril's rings: a round 0.3 % SL
                        # wide along a 3 % SL cell is thin by design, and lies in the surface) and outside the mouth's loops and the eye patch (their
                        # slivers are counted, GJ1_mouth_eye_slivers: faults 7 and 8 of the critique, another lever)
GJ1_TURN_MAX = 70.0     # DEFAULT (deg): over the gill cover's free edge the skin turns at each row by no more than this (a round, not a corner) ...
GJ1_TURN_MIN = 80.0     # DEFAULT (deg): ... and by at least this in all from the plate's top to the round's last face (the edge has a rear face of skin: up to
                        # round 0 of the critic loop the skin stayed flat to a knife corner and the lining turned 140 deg under it, "a thin blade")
GJ1_THICK_MIN = 0.0025  # DEFAULT (SL): ... over an edge at least this thick (the bevel row's height over the bare body, median of the middle pairs)


def _tris(F):
    return [(f[0], f[i], f[i + 1]) for f in F for i in range(1, len(f) - 1)]


def _aspect(V, t):
    P = V[list(t)]; L = max(np.linalg.norm(P[(i + 1) % 3] - P[i]) for i in range(3)); A = 0.5 * np.linalg.norm(np.cross(P[1] - P[0], P[2] - P[0]))
    return L * L / max(2 * A, 1e-18)


# ---- the face from the front, built as jaws (critic loop round 3; critiques r0-r2 fault 7 "faces human or broken", third round:
# the trevally's human lips, the snapper's and grouper's V cut, the damsel's crumpled beak, a keel ridge on top of the head). Each
# number is the critic's own check (critique_r2 section 5, lever 1), measured in the picture's own frame: the cage as the GLB
# carries it, projected on the view the critic reads (front: (z, y); plan: (x, z) from above for the upper jaw, from below for the lower).
FJ_WIN = 0.005          # DEFAULT (SL): a corner is the turn between the line 0.5 % SL before a point and 0.5 % SL after it (a 1 % SL
                        # window: a round of 1 % SL radius turns 60 deg over it, i.e. an inside angle of 120 deg, the critic's limit)
FJ_STEP = 0.0005        # DEFAULT (SL): the lines are resampled this finely along their own length before projecting
FJ_CORNER_SKIP = 0.01   # DEFAULT (SL): the last 1 % SL of each lip's line at a mouth corner is the rictus, where the two lips meet by
                        # design (not a corner of the jaw's arc); left out of FJ1/FJ2
FJ1_ANGLE_MIN = 120.0   # critic: no mouth-line corner sharper than 120 deg (front view)
FJ2_STRAIGHT_MAX = 0.02 # critic: no straight mouth stretch over 2 % SL (front view)
FJ2_TOL = 0.02          # DEFAULT: a stretch is straight where no point of it lies further off its chord than this share of the chord
                        # (a circular arc with that sagitta has a radius of 6 chords: over 2 % SL, a 12 % SL radius, a mouth's whole width)
FJ3_STEP_MAX = 0.005    # critic: no step over 0.5 % SL at the eye socket rim
FJ4_TURN_MAX = 30.0     # critic: the head's top section has no corner sharper than 30 deg (keel), read over FJ_WIN each side of the midline
FJ4_STATIONS = 12       # DEFAULT: sections from the snout's round (form.NOSE_L) to the rigid head's end (cage head_end)
FJ5_SAG_MIN = 0.12      # DEFAULT: each half of a jaw's arc in plan (tip to its widest point) bulges out of its chord by at least this share of the
                        # chord: round in plan. A straight wedge (the V) has 0; a quarter ellipse 0.2; the record's premaxillae 0.17-0.22
FJ5_ANGLE_MIN = 120.0   # DEFAULT: and its tip, read as FJ1 over FJ_WIN, is no sharper than the front view's limit


def _lip_arcs(C, V):
    """the lip loop (mouth row 0) cut at the two mouth corners: (upper, lower) arcs, corner to corner through the tip, 3D."""
    L = list(C['openings']['mouth_rows'][0]); rc = C['openings'].get('rictal') or []
    ks = sorted(L.index(r[0]) for r in rc if r and r[0] in L)
    if len(ks) != 2:       # no rictal fold registered (a mouth without lip rows): the corners are the loop's rearmost point each side
        P = V[L]; ks = sorted(int(np.argmax(np.where(sg * P[:, 2] > 0, P[:, 0], -1.0))) for sg in (1, -1))
        if ks[0] == ks[1]: return None
    a, b = ks; A = V[L[a:b + 1]]; B = V[L[b:] + L[:a + 1]]
    return (A, B[::-1]) if A[:, 1].mean() >= B[:, 1].mean() else (B, A[::-1])


def _resample(P, step=FJ_STEP):
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
    t = np.arange(0, s[-1] + 1e-12, step); return np.stack([np.interp(t, s, P[:, k]) for k in range(P.shape[1])], -1), t, s[-1]


def _min_angle(Q, keep, win=FJ_WIN):
    """smallest inside angle (deg) at the kept points of the 2D polyline Q, read between the points win before and after along Q."""
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1))]; best, at = 180.0, None
    for i in np.nonzero(keep)[0]:
        if s[i] - win < 0 or s[i] + win > s[-1]: continue
        p0 = np.array([np.interp(s[i] - win, s, Q[:, 0]), np.interp(s[i] - win, s, Q[:, 1])]); p1 = np.array([np.interp(s[i] + win, s, Q[:, 0]), np.interp(s[i] + win, s, Q[:, 1])])
        u, v = p0 - Q[i], p1 - Q[i]; nu, nv = np.linalg.norm(u), np.linalg.norm(v)
        if nu < 1e-9 or nv < 1e-9: continue
        a = float(np.degrees(np.arccos(np.clip(u @ v / (nu * nv), -1, 1))))
        if a < best: best, at = a, i
    return best, at


def _longest_straight(Q, tol=FJ2_TOL):
    """longest chord (SL) of the 2D polyline Q over which every point lies within tol x the chord of it."""
    n = len(Q); best = 0.0; j = 0
    for i in range(n):
        j = max(j, i + 1)
        while j < n:
            d = Q[j] - Q[i]; c = np.linalg.norm(d)
            if c < 1e-9: j += 1; continue
            off = np.abs((Q[i:j + 1, 0] - Q[i, 0]) * d[1] - (Q[i:j + 1, 1] - Q[i, 1]) * d[0]) / c
            if off.max() > tol * c: break
            j += 1
        if j - 1 > i: best = max(best, float(np.linalg.norm(Q[j - 1] - Q[i])))
    return best


def _plan_sag(P2):
    """2D half arc tip -> corner in plan (x, |z|): how far it bulges out of its chord (positive: away from the midline), x the chord."""
    d = P2[-1] - P2[0]; c = np.linalg.norm(d)
    if c < 1e-9: return 0.0
    off = ((P2[:, 0] - P2[0, 0]) * d[1] - (P2[:, 1] - P2[0, 1]) * d[0]) / c     # > 0 left of tip->corner, i.e. toward larger z for a
    return float(-off.min() / c) if abs(off.min()) > abs(off.max()) else float(off.max() / c)   # chord running back and out


def _crown_turn(pts, win=FJ_WIN):
    """the turn (deg) across the dorsal midline of one section, from its (z, y) points near the top: the tangent between the
    midline point and the points win along the outline on each side."""
    pts = pts[np.argsort(pts[:, 0])]
    if len(pts) < 4 or pts[0, 0] > -win or pts[-1, 0] < win: return None
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]; i0 = int(np.argmin(np.abs(pts[:, 0])))
    y0 = np.interp(0.0, pts[:, 0], pts[:, 1]); s0 = np.interp(0.0, pts[:, 0], s)
    if s0 - win < 0 or s0 + win > s[-1]: return None
    q = lambda t: np.array([np.interp(t, s, pts[:, 0]), np.interp(t, s, pts[:, 1])])
    u, v = q(s0 - win) - [0.0, y0], q(s0 + win) - [0.0, y0]
    return 180.0 - float(np.degrees(np.arccos(np.clip(u @ v / (np.linalg.norm(u) * np.linalg.norm(v)), -1, 1))))


def _cage_section_top(C, V, x, half=0.02):
    """(z, y) points where the skin faces (the mouth's loops too: on a cage with lips they reach up the forehead) cross the plane x, on the upper
    half near the dorsal midline (|z| < half)."""
    pts = []
    for f, t in zip(C['faces'], C['ftag']):
        if t not in ('body', 'mouth'): continue
        P = V[f]; d = P[:, 0] - x
        if d.min() > 0 or d.max() < 0: continue
        for k in range(len(f)):
            a, b = P[k], P[(k + 1) % len(f)]; da, db = a[0] - x, b[0] - x
            if (da <= 0 < db) or (db <= 0 < da):
                w = da / (da - db); p = a + w * (b - a); pts.append((p[2], p[1]))
    if not pts: return None
    pts = np.array(pts); yc = 0.5 * (pts[:, 1].max() + pts[:, 1].min())
    return pts[(pts[:, 1] > yc) & (np.abs(pts[:, 0]) < half)]


def _keel(C, V, form):
    # the head's top: from two eye radii in front of the eye (the forehead; the snout's tip in front of it is narrower than the window)
    # to the rigid head's end
    x0 = max(float(getattr(form, 'NOSE_L', 0.0)), float(form.ex - 2 * form.er)) + FJ_WIN; x1 = float(C.get('head_end') or form.ring_x)
    worst_c, worst_f, at_c, at_f = 0.0, 0.0, None, None
    for x in np.linspace(x0, x1, FJ4_STATIONS):
        p = _cage_section_top(C, V, x)
        tc = _crown_turn(p) if p is not None and len(p) else None
        th = np.linspace(-0.6, 0.6, 241); P = form.loft_point(np.full(len(th), x), np.abs(th)); P[:, 2] *= np.sign(th)
        tf = _crown_turn(np.c_[P[:, 2], P[:, 1]])
        if tc is not None and tf is not None:      # a few columns turn at each corner by the chords between them, on the roundest head too: the cage's own keel is what it turns
            tc = tf + tc - (_crown_turn(np.c_[p[:, 0], np.interp(p[:, 0], P[:, 2], P[:, 1])]) or 0.0)      # beyond the form cut at the same columns
        if tc is not None and tc > worst_c: worst_c, at_c = tc, x
        if tf is not None and tf > worst_f: worst_f, at_f = tf, x
    return worst_c, at_c, worst_f, at_f


def _eye_step(C, V):
    """largest height step (SL, along the eye's axis) between neighbours of the visible profile out from the eye: the skin's loops
    round the socket (outer to rim; the tuck ring under the shells is not seen) and the eye's own shells' outer edge, counted where
    the height changes more than the radius (steeper than 45 deg: a step, not the swelling's slope)."""
    worst = 0.0
    for ei, e in enumerate(C.get('eyes', [])):
        rings = C['openings']['eye_rings'][ei] if ei < len(C['openings'].get('eye_rings', [])) else None
        if not rings: continue
        c0, n = np.array(e['c']), np.array(e['n'], float); n /= np.linalg.norm(n); prof = []
        for r in rings[:-1]:
            P = V[r] - c0; h = P @ n; prof.append((float(np.linalg.norm(P - np.outer(h, n), axis=1).mean()), float(h.mean())))
        for s_ in ('iris', 'cornea'):
            S = e.get('shells', {}).get(s_)
            if not S: continue
            P = np.array(S['V']) - c0; h = P @ n; rad = np.linalg.norm(P - np.outer(h, n), axis=1); o = np.argsort(-rad)[:max(3, len(rad) // 10)]
            prof.append((float(rad[o].mean()), float(h[o].mean())))
        prof.sort(key=lambda q: -q[0])
        for (r0, h0), (r1, h1) in zip(prof, prof[1:]):
            dh, dr = abs(h1 - h0), abs(r1 - r0)
            if dh > dr: worst = max(worst, dh)
    return worst


def face_jaw_check(C, V, form):
    """FJ1-FJ5, the face from the front built as jaws. FJ1 front view: no corner of the mouth line (upper and lower lip lines, corner to
    corner through the tip, the rictus's last FJ_CORNER_SKIP left out) sharper than FJ1_ANGLE_MIN; FJ2 no straight stretch of it
    longer than FJ2_STRAIGHT_MAX; FJ3 no step over FJ3_STEP_MAX at the eye socket's rim; FJ4 the head's top section turns no more
    than FJ4_TURN_MAX across the dorsal midline (cage and form); FJ5 both jaws' arcs round in plan: each half bulges out of its
    chord by FJ5_SAG_MIN and the tip is no sharper than FJ5_ANGLE_MIN."""
    R = {}; arcs = _lip_arcs(C, V)
    if arcs is None:
        R['FJ1_pass'] = R['FJ2_pass'] = R['FJ5_pass'] = True; R['FJ1_note'] = 'no lip loop with two corners'
    else:
        ang, st, sag, pang = [], [], [], []
        for nm, A in zip(('up', 'lo'), arcs):
            Q, t, L = _resample(A); keep = (t >= FJ_CORNER_SKIP) & (t <= L - FJ_CORNER_SKIP)
            F = Q[:, [2, 1]]; a, _ = _min_angle(F, keep); ang.append(a)
            st.append(_longest_straight(F[keep]) if keep.sum() > 2 else 0.0)
            Pl = Q[:, [0, 2]]; pa, _ = _min_angle(Pl, keep); pang.append(pa)
            k0 = int(np.argmin(np.abs(Q[:, 2])))            # the tip: where the arc crosses the midline
            for h in (Q[:k0 + 1][::-1], Q[k0:]):
                # the arc from the tip to its widest point (the corner, or before it where the mouth line runs down into a head that
                # narrows toward the throat: beyond it the line turns under, on the head's side, and its return would bulge any chord)
                h = h[:int(np.argmax(np.abs(h[:, 2]))) + 1]
                if len(h) > 2: sag.append(_plan_sag(np.c_[h[:, 0], np.abs(h[:, 2])]))
        R['FJ1_front_min_angle_deg'] = [round(a, 1) for a in ang]; R['FJ1_pass'] = min(ang) >= FJ1_ANGLE_MIN
        R['FJ2_front_straight_pctSL'] = [round(100 * s, 2) for s in st]; R['FJ2_pass'] = max(st) <= FJ2_STRAIGHT_MAX
        R['FJ5_plan_sag'] = [round(s, 3) for s in sag]; R['FJ5_plan_min_angle_deg'] = [round(a, 1) for a in pang]
        R['FJ5_pass'] = bool(sag) and min(sag) >= FJ5_SAG_MIN and min(pang) >= FJ5_ANGLE_MIN
    R['FJ3_eye_step_pctSL'] = round(100 * _eye_step(C, V), 3); R['FJ3_pass'] = R['FJ3_eye_step_pctSL'] <= 100 * FJ3_STEP_MAX
    kc, xc, kf, xf = _keel(C, V, form)
    R['FJ4_keel_turn_deg'] = dict(cage=round(kc, 1), cage_x=None if xc is None else round(xc, 3), form=round(kf, 1), form_x=None if xf is None else round(xf, 3))
    R['FJ4_pass'] = kc <= FJ4_TURN_MAX and kf <= FJ4_TURN_MAX
    return R


def head_join_check(C, V, form, rec):
    """GJ1: the head and the trunk are one skin at the gill cover (critique r0 fault 1: "the head is a separate shell bolted onto the body").
    Slivers: no body-skin triangle from the snout to the cover's rear edge + GJ1_REACH longer than GJ1_ASPECT_MAX times its width,
    outside the designed rows' strips. Round: over each open plate row's middle pairs (the gill cover's free edge) the skin runs from
    the plate's top over the bevel row, the crest row and the margin with no sharp edge, turning at each by at most GJ1_TURN_MAX and
    in all by at least GJ1_TURN_MIN, over an edge GJ1_THICK_MIN thick. Joined: no skin or gill face in the cover's band crosses another,
    and no open edge there."""
    from .pose import triangles, self_intersections
    F, T = C['faces'], C['ftag']; rear = float(np.max(np.array(rec['cover']['rear'], float)[:, 0])); x1 = max(0.25, rear + GJ1_REACH)
    des = set()
    for p in C.get('plate_rows') or []:
        for k in ('bevel', 'crest', 'margin', 'gap', 'shoulder', 'lip'): des |= set(int(v) for v in (p.get(k) or []) if v is not None and v >= 0)
    for n_ in C.get('nostrils') or []:
        if n_.get('laid'): des |= set(int(v) for v in n_.get('rim', []) + n_.get('floor', []))
    nos = set(int(v) for n_ in C.get('nostrils') or [] if n_.get('laid') for v in n_.get('rim', []))
    sl, sl_des, sl_me, worst = 0, 0, 0, 0.0
    for f, t in zip(F, T):
        if t not in ('body', 'mouth', 'eye', 'cap') or V[f, 0].mean() >= x1: continue
        for tr in _tris([f]):
            a = _aspect(V, tr)
            if a <= GJ1_ASPECT_MAX: continue
            if t in ('mouth', 'eye'): sl_me += 1
            elif all(v in des for v in f) or nos & set(f): sl_des += 1
            else: sl += 1; worst = max(worst, a)
    R = dict(GJ1_region_x_SL=round(x1, 3), GJ1_slivers=sl, GJ1_sliver_worst=round(worst, 1), GJ1_designed_strip_slivers=sl_des, GJ1_mouth_eye_slivers=sl_me)
    # the round over the free edge
    sharp = set(frozenset(e) for e in C.get('sharp', [])); E = defaultdict(list)
    for k, f in enumerate(F):
        for a, b in zip(f, f[1:] + f[:1]): E[frozenset((a, b))].append(k)
    def fn(k):
        f = F[k]; P = V[f]; n = np.cross(P[2] - P[0], P[-1] - P[1]) if len(f) == 4 else np.cross(P[1] - P[0], P[2] - P[0]); return n / (np.linalg.norm(n) + 1e-18)
    ang = lambda a, b: math.degrees(math.acos(float(np.clip(a @ b, -1, 1))))
    turns, totals, thick, bad = [], [], [], []; bare = no_cover(form)
    for p in C.get('plate_rows') or []:
        if not p.get('open') or bare: continue
        b, m, cr = p['bevel'], p['margin'], p.get('crest')
        if not cr or len(cr) != len(m): bad.append(f"{p['name']} {p['side']:+d}: no crest row: the edge is a corner"); continue
        if any(frozenset((x, y)) in sharp for r_ in (b, cr, m) for x, y in zip(r_[:-1], r_[1:])): bad.append(f"{p['name']} {p['side']:+d}: the round is shaded sharp")
        for k in range(PL1_EDGE_END, len(m) - PL1_EDGE_END - 1):
            eb, ec, em = frozenset((b[k], b[k + 1])), frozenset((cr[k], cr[k + 1])), frozenset((m[k], m[k + 1]))
            fb, fc = E.get(eb, []), E.get(ec, [])
            if len(fb) != 2 or len(fc) != 2: continue
            f_xk = next((q for q in fb if q in fc), None)
            if f_xk is None: continue
            f_top = next(q for q in fb if q != f_xk); f_ka = next(q for q in fc if q != f_xk)
            if T[f_top] != 'body' or T[f_ka] != 'body': continue
            n0, n1, n2 = fn(f_top), fn(f_xk), fn(f_ka); turns += [ang(n0, n1), ang(n1, n2)]; totals.append(ang(n0, n2))
            thick.append(float(form.sd_body(V[[b[k]]])[0]))
    if turns:
        R.update(GJ1_turn_max_deg=round(max(turns), 1), GJ1_turn_total_median_deg=round(float(np.median(totals)), 1), GJ1_thick_median_pctSL=round(float(np.median(thick)) * 100, 3))
        if max(turns) > GJ1_TURN_MAX: bad.append(f"the skin turns {max(turns):.0f} deg at one row of the edge: a corner")
        if np.median(totals) < GJ1_TURN_MIN: bad.append(f"the skin turns {np.median(totals):.0f} deg over the edge: no rear face, a blade")
        if np.median(thick) < GJ1_THICK_MIN: bad.append(f"the edge is {np.median(thick) * 100:.2f} % SL thick: a shell")
    elif bare: R['GJ1_note'] = NO_COVER
    elif C.get('junctions'): bad.append('no gill cover edge rows to read')
    # one skin: no crossing, no open edge in the cover's band
    x0 = rear - 0.08; band = [f for f, t in zip(F, T) if t in ('body', 'gill', 'cap') and x0 < V[f, 0].mean() < rear + GJ1_REACH]
    cross = int(self_intersections(V, triangles(band))[0]) if band else 0
    ec = Counter(frozenset((a, b)) for f in F for a, b in zip(f, f[1:] + f[:1]))
    eyev = set(x for f, t in zip(F, T) if t == 'eye' for x in f)
    opn = sum(1 for e, n in ec.items() if n == 1 and all(x0 < V[v, 0] < rear + GJ1_REACH for v in e) and not any(v in eyev for v in e))
    R.update(GJ1_crossings=cross, GJ1_open_edges=int(opn), GJ1_faults=bad)
    R['GJ1_pass'] = sl == 0 and not bad and cross == 0 and opn == 0
    return R


def limb_check(C, V, form):
    """PL4: the preopercle is a raised limb. Where the cage lays its shoulder row (the ring in front of the margin, cage/plates.py),
    that row stands at PL4_TOP of the margin's height over the bare body (form.PREOP_LIMB: level behind its rise). (Up to round 3 of
    the critic loop it was also shaded sharp: one of the flat strips of the separate-plate build, GC1.)"""
    sharp = set(frozenset(e) for e in C.get('sharp', [])); bad = []; tops = []
    for p in C.get('plate_rows') or []:
        sh = p.get('shoulder')
        if not sh: continue
        es, em = form.sd_body(V[np.array(sh, int)]), form.sd_body(V[np.array(p['margin'][1:-1], int)])
        t = float(np.median(es) / max(float(np.median(em)), 1e-9)); tops.append(t)
        if t < PL4_TOP: bad.append(f"{p['name']} {p['side']:+d}: the limb falls away in front of its margin (a cut, not a bar)")
    return dict(PL4_pass=not bad, PL4_limbs=len(tops), PL4_faults=bad, PL4_top_share_min=round(min(tops), 2) if tops else None)


# ---- the gill cover as one skin (critic loop round 4: critiques r0-r2 fault 1 "the head is a separate shell" three times; export r19
# items 4-5 "the gill-cover strip reads as a separate-looking plate, a white sliver at its top, a stepped bottom edge; black crescents at
# the gill opening read as holes"; Fable rubric 11 Dec "a faceted flap behind the eye, a jagged hook at the lower end of the preopercle
# crease", damsel shards). A real gill cover is bone (opercle, subopercle, interopercle; the preopercle in front) under ONE skin; its free
# rear edge is a thin fold of skin lying over the gill opening, which shows dark only as a narrow shadowed slit.
GC1_DIHEDRAL_MAX = 40.0  # DEFAULT (deg): no two skin faces meet at more than this across an edge of the preopercle's rows (the skin's step over the
                         # bone's edge: r3's wall over its sunk gap met the plate at 50-90 deg between sharp rows: flat strips)
GC2_EDGE = (0.0008, 0.003)   # DEFAULT (SL): the free edge's fold stands this high over the bare body (crest row, median of the middle pairs): a thin
                         # fold of skin (the opercular membrane's edge, 1-2 mm on a 60 cm trevally), not the bone's whole step (r3: 0.47 % SL)
GC2_TAPER = 1.5          # DEFAULT: ... and the bone one row in front (the bevel row) stands at least this many times as high: it thins to the fold
GC3_PIX = 0.0002         # DEFAULT (SL): the opening is read on orthographic z-buffers of the cage this fine (from the side, below and behind) ...
GC3_DARK_MAX = 0.0025    # DEFAULT (SL): ... and the passage that shows through it (faces tagged gill) is no thicker than this in any view (twice the
                         # largest distance from a shown passage pixel to the nearest skin pixel): a narrow shadowed slit, not a hole (r3 from below:
                         # 0.36-0.40 % SL crescents on trevally and grouper, the export's black crescents)


def _zbuf_dark(V, tris, dark, ax2, dax, sgn, pix=GC3_PIX):
    """an orthographic z-buffer of the triangles tris (n, 3) seen along axis dax (nearest = largest sgn * coordinate), over the box
    round the dark triangles only (others culled to it): the boolean image of the pixels a dark triangle shows in."""
    P2 = V[:, ax2]; D = sgn * V[:, dax]; T2 = P2[tris]
    if not dark.any(): return np.zeros((1, 1), bool)
    lo = T2[dark].reshape(-1, 2).min(0) - 0.005; hi = T2[dark].reshape(-1, 2).max(0) + 0.005
    keep = (T2[..., 0].max(1) >= lo[0]) & (T2[..., 0].min(1) <= hi[0]) & (T2[..., 1].max(1) >= lo[1]) & (T2[..., 1].min(1) <= hi[1])
    W, H = (np.ceil((hi - lo) / pix).astype(int) + 1); Z = np.full((W, H), -np.inf); I = np.zeros((W, H), bool)
    for t, dk in zip(tris[keep], dark[keep]):
        a, b, c = P2[t]; da, db, dc = D[t]
        mn = np.maximum(np.floor((np.minimum(np.minimum(a, b), c) - lo) / pix).astype(int), 0)
        mx = np.minimum(np.ceil((np.maximum(np.maximum(a, b), c) - lo) / pix).astype(int), [W - 1, H - 1])
        if (mx < mn).any(): continue
        v0, v1 = b - a, c - a; den = v0[0] * v1[1] - v1[0] * v0[1]
        if abs(den) < 1e-18: continue
        gx, gy = np.meshgrid(np.arange(mn[0], mx[0] + 1), np.arange(mn[1], mx[1] + 1), indexing='ij')
        wx, wy = lo[0] + gx * pix - a[0], lo[1] + gy * pix - a[1]
        u = (wx * v1[1] - v1[0] * wy) / den; v = (v0[0] * wy - wx * v0[1]) / den; ins = (u >= 0) & (v >= 0) & (u + v <= 1)
        d = da + u * (db - da) + v * (dc - da); sel = ins & (d > Z[gx, gy])
        Z[gx[sel], gy[sel]] = d[sel]; I[gx[sel], gy[sel]] = dk
    return I


def gill_skin_check(C, V, form, rec, pix=GC3_PIX):
    """GC1-GC3: the gill cover is one skin over bone with a thin free edge over a narrow slit.
    GC1 one skin: on the gill cover and the preopercle (form.plates' ids, and the cage's rows of those plates) no edge is registered
    sharp, no vertex is sunk, no wall (faces in the cage's own shading) stands on a sharp edge, and no two skin faces meet at more than GC1_DIHEDRAL_MAX across an edge of the preopercle's rows.
    GC2 thin free edge: over each open row the crest row stands GC2_EDGE over the bare body (median of the middle pairs) and the bevel
    row GC2_TAPER times as high.
    GC3 no holes: seen from the side, from below and from behind (orthographic z-buffers at pix), the gill passage that shows is no
    thicker than GC3_DARK_MAX in any view."""
    from scipy.ndimage import distance_transform_edt
    F, T = C['faces'], C['ftag']; rows = C.get('plate_rows') or []; R = {}
    names = [p['name'] for p in getattr(form, 'PLATES', [])]
    ids = {k + 1 for k, n in enumerate(names) if n in ('gill cover', 'preopercle')}
    rowv = set(int(v) for p in rows if p['name'] in ('gill cover', 'preopercle') for q in ('bevel', 'crest', 'margin', 'gap', 'shoulder') for v in (p.get(q) or []) if v is not None and v >= 0)
    skinv = set(v for f, t in zip(F, T) if t == 'body' for v in f); mouthv = set(v for f, t in zip(F, T) if t in ('mouth', 'cavity', 'eye') for v in f)
    sv = np.array(sorted(skinv)); on = set()
    if len(sv) and ids:
        _, pid, sh = form.plates(V[sv]); on = set(int(v) for v, i, w in zip(sv, pid, sh) if i in ids and w > 1e-3)
    cov = (on | rowv) - mouthv
    sharp = [e for e in C.get('sharp', []) if e[0] in cov and e[1] in cov]
    sunk = [v for v in C.get('sink', []) if v in cov]
    fold = set(int(v) for p in rows if p.get('open') for q in ('crest', 'margin', 'lip') for v in (p.get(q) or []) if v is not None and v >= 0)
    fold |= set(int(v) for r in C['openings'].get('gill_rows') or [] for v in r[0] + r[1]) if C.get('openings') else set()
    shv = set(v for e in C.get('sharp', []) for v in e)      # a wall vertex on a sharp edge: a flat-shaded strip (the cage's own shading is smooth elsewhere)
    walls = [v for v in C.get('walls') or [] if v in cov and v not in fold and v in shv]
    pre = set(int(v) for p in rows if p['name'] == 'preopercle' for q in ('bevel', 'margin', 'shoulder') for v in (p.get(q) or []) if v is not None and v >= 0)
    E = defaultdict(list)
    for k, (f, t) in enumerate(zip(F, T)):
        if t != 'body': continue
        for a, b in zip(f, f[1:] + f[:1]): E[frozenset((a, b))].append(k)
    def fn(k):
        P = V[F[k]]; n = np.cross(P[2] - P[0], P[-1] - P[1]) if len(F[k]) == 4 else np.cross(P[1] - P[0], P[2] - P[0]); return n / (np.linalg.norm(n) + 1e-18)
    dih = [math.degrees(math.acos(float(np.clip(fn(ks[0]) @ fn(ks[1]), -1, 1)))) for e, ks in E.items() if len(ks) == 2 and e & pre]
    dmax = max(dih) if dih else 0.0
    R.update(GC1_sharp_edges=len(sharp), GC1_sunk=len(sunk), GC1_flat_walls=len(walls), GC1_preop_dihedral_max_deg=round(dmax, 1))
    R['GC1_pass'] = not sharp and not sunk and not walls and dmax <= GC1_DIHEDRAL_MAX
    # GC2: the free edge
    te, tb, bad = [], [], []; bare = no_cover(form)
    for p in rows:
        if not p.get('open') or bare: continue
        cr = p.get('crest') or p['margin']; b = p['bevel']
        if len(cr) != len(p['margin']) or len(b) != len(cr): bad.append(f"{p['name']} {p['side']:+d}: no fold rows"); continue
        k_ = slice(PL1_EDGE_END, len(cr) - PL1_EDGE_END) if len(cr) > 2 * PL1_EDGE_END + 1 else slice(1, len(cr) - 1)
        ec = form.sd_body(V[np.array(cr[k_], int)]); eb = form.sd_body(V[np.array(b[k_], int)])
        if not len(ec): continue
        te.append(float(np.median(ec))); tb.append(float(np.median(eb)))
        if not GC2_EDGE[0] <= te[-1] <= GC2_EDGE[1]: bad.append(f"{p['name']} {p['side']:+d}: the free edge is {te[-1] * 100:.2f} % SL thick")
        if tb[-1] < GC2_TAPER * te[-1]: bad.append(f"{p['name']} {p['side']:+d}: the cover does not thin to its edge (bone {tb[-1] * 100:.2f} % SL)")
    if bare: R['GC2_note'] = NO_COVER
    elif C.get('junctions') and not te: bad.append('no gill cover edge to read')
    R.update(GC2_edge_pctSL=[round(t * 100, 3) for t in te], GC2_bone_pctSL=[round(t * 100, 3) for t in tb], GC2_faults=bad, GC2_pass=not bad)
    # GC3: the opening seen from the side, below, behind
    tris, dark = [], []
    for f, t in zip(F, T):
        if t not in SKIN_TAGS and t not in INNER_TAGS: continue
        for i in range(1, len(f) - 1): tris.append((f[0], f[i], f[i + 1])); dark.append(t == 'gill')
    tris = np.array(tris, int); dark = np.array(dark, bool); worst = {}
    for name, (ax2, dax, sgn) in dict(side=((0, 1), 2, 1), bottom=((0, 2), 1, -1), back=((2, 1), 0, 1)).items():
        I = _zbuf_dark(V, tris, dark, ax2, dax, sgn, pix)
        worst[name] = round(2 * float(distance_transform_edt(I).max()) * pix * 100, 3) if I.any() else 0.0
        R[f'GC3_{name}_area_pctSL2'] = round(float(I.sum()) * pix * pix * 1e4, 4)
    R['GC3_dark_pctSL'] = worst; R['GC3_pass'] = max(worst.values()) <= GC3_DARK_MAX * 100 + 1e-9
    return R


PL5_COVER = 0.8         # DEFAULT: the preopercle's margin rows cover this share of each limb of the record's outline, on both sides ...
PL5_TOL = 0.006         # DEFAULT (SL): ... an outline point counted where the margin row passes within this of it in the side view (half a cage
                        # cell: the row is a chord between vertices on the outline, and across the rounded corner)
PL5_LIMB_MIN = 0.015    # DEFAULT (SL): a lower limb shorter than this in the record is the corner's own round, not a limb (a margin that turns up
                        # and back at its lower end has none: plates.lower)


def preop_limbs_check(C, V, form):
    """PL5: the preopercle is an L-shaped plate in the cage. Its margin rows (plate rows named preopercle with a bevel or a gap row) pass
    within PL5_TOL of PL5_COVER of the record's outline, measured on the upright limb and on the lower limb each (plates.upright,
    plates.lower), on both sides. (Round 5 laid the upright limb alone, the lower limb was the bake's: in grey a slit, not a plate.)
    Read where the cage lays the preopercle at all (as PL4 is where it lays a shoulder row)."""
    from .cage.plates import upright, lower
    pre = next((p for p in getattr(form, 'PLATES', []) if p['name'] == 'preopercle'), None)
    if pre is None or not C.get('junctions'): return dict(PL5_pass=True, PL5_note='no preopercle over a gill opening')

    def dense(c):
        c = np.asarray(c, float)
        if len(c) < 2: return c[:0], 0.0
        L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))]; t = np.linspace(0, L[-1], max(2, int(L[-1] / 0.0005) + 1))
        return np.c_[np.interp(t, L, c[:, 0]), np.interp(t, L, c[:, 1])], float(L[-1])
    up, lu = dense(upright(form.preop)); lo, ll = dense(lower(form.preop))
    limbs = {'upright': up} | ({'lower': lo} if ll >= PL5_LIMB_MIN else {})

    def seg_d(P, A, B_):
        e = B_ - A; t = np.clip(((P[:, None] - A[None]) * e[None]).sum(-1) / np.maximum((e * e).sum(-1), 1e-18)[None], 0, 1)
        return np.linalg.norm(P[:, None] - (A[None] + t[..., None] * e[None]), axis=-1).min(1)
    rows = [p for p in C.get('plate_rows') or [] if p['name'] == 'preopercle' and (p.get('bevel') or p.get('gap'))]
    if not rows and not C.get('preop_rows_expected', False):     # (the upright limb further from every ring than one bends: plates.plan, PL1's to say)
        return dict(PL5_pass=True, PL5_note='no preopercle rows in this cage: its margin is the bake\'s (plates.plan)')
    cover = {}; bad = []
    for sg in (1, -1):
        mr = [np.asarray(V[np.array(p['margin'], int)][:, :2], float) for p in rows if p['side'] == sg]
        for name, S in limbs.items():
            if not mr: c = 0.0
            else:
                d = np.min([seg_d(S, m[:-1], m[1:]) for m in mr if len(m) >= 2], axis=0); c = float(np.mean(d <= PL5_TOL))
            cover[f'{name}{sg:+d}'] = round(c, 2)
            if c < PL5_COVER: bad.append(f'preopercle {sg:+d}: margin rows on {c:.0%} of its {name} limb')
    return dict(PL5_pass=not bad, PL5_cover=cover, PL5_faults=bad, PL5_lower_limb_pctSL=round(ll * 100, 2),
                PL5_note=None if 'lower' in limbs else 'the record\'s preopercle has no lower limb (it does not run forward from its corner)')


def maxilla_reach(form, rec):
    """MX2: the maxilla runs on behind the mouth corner to the end of the record's maxilla line (jaw.maxilla), short of the jaw joint by
    form.MAXILLA_JOINT, as a plate of the form with a free lower edge and end. (Ended on the corner, no plate edge showed over the lower
    jaw behind it: export PR #277's Godot read, 5 Dec.) A record with no maxilla line, or one that ends at the corner, is not held to it."""
    mx = rec.get('maxilla'); p = next((q for q in getattr(form, 'PLATES', []) if q['name'] == 'maxilla'), None)
    if not mx or p is None: return dict(MX2_pass=True, MX2_note='no maxilla line in the record' if not mx else 'no maxilla plate')
    xe = min(float(mx['line'][-1][0]), float(rec['jaw_joint'][0]) - MX2_JOINT); xr = float(np.max(form.ml[:, 0]))
    if xe <= xr + MX2_TAIL_MIN: return dict(MX2_pass=True, MX2_note='the maxilla line ends at the mouth corner')
    reach = float(p['poly'][:, 0].max())
    return dict(MX2_pass=reach >= xe - MX2_TOL, MX2_reach_behind_corner_pctSL=round((reach - xr) * 100, 2), MX2_line_end_behind_corner_pctSL=round((xe - xr) * 100, 2))


def plate_stand(form):
    """PL2: a plate that lies on another stands over it. Along the free margin of each plate that carries a stand (form._plates: the
    preopercle on the gill cover), the bone one bevel inside the margin is at least PL2_STAND_MIN of the plate's own step thicker than
    the bone one bevel outside it, on PL2_SHARE of the margin's points. (Laid on the bare body beside a cover that thickens toward its
    own rear edge, the two were flush along the lower half of the limb: no step at the margin, only the cage's gap.)"""
    out = dict(PL2_pass=True, PL2_plates=[])
    for p in getattr(form, 'PLATES', None) or []:
        if p.get('stand') is None: continue
        M = np.concatenate(p['free']); t = np.gradient(M, axis=0); t /= np.linalg.norm(t, axis=1, keepdims=True) + 1e-12
        n = grad(form.sd_body, M); b = np.cross(n, t); b /= np.linalg.norm(b, axis=1, keepdims=True) + 1e-12
        def th(Q):
            F = Q - form.sd_body(Q)[:, None] * grad(form.sd_body, Q); T, ids, _ = form.plates(F); return T, ids
        Ta, ia = th(M + p['bevel'] * b); Tb, ib = th(M - p['bevel'] * b); k = form.PLATES.index(p) + 1
        ins = np.where((ia == k)[:, None], np.c_[Ta, Tb], np.c_[Tb, Ta]); d = ins[:, 0] - ins[:, 1]; d = d[len(d) // 8: len(d) - len(d) // 8]
        sh = float(np.mean(d >= PL2_STAND_MIN * p['step'])) if len(d) else 1.0
        out['PL2_plates'].append(dict(name=p['name'], step_share=round(sh, 2), step_median_pctSL=round(float(np.median(d)) * 100, 3) if len(d) else None))
        if sh < PL2_SHARE: out['PL2_pass'] = False
    return out


def lip_face(form, foot=True):
    """LP2: the fold behind a lip is cut behind its crest, not out of the lip's own face. Sampled on the midline profile of the snout
    (the front of both lips, where the skin stands across the body's axis) and on the flank beside the lips: wherever the foot of a
    skin point lies in front of the lip's crest (form.lip_at: within form.LIP_CREST of the lip's height from the mouth line) the lips'
    term LP2_IN under that point is no deeper than LP2_SHARE of the fold's own depth. (With the foot taken in the point's own section the fold's full depth was cut out of the front
    of the lower lip: the upper lip's tip stood 0.2 % SL in front of it, a pointed beak.)"""
    if getattr(form, 'LIPS', None) is None: return dict(LP2_pass=True, LP2_cut_pctSL=0.0)
    L3 = form.LIPS['L3']; x = np.r_[np.linspace(0.0005, 0.004, 8), np.linspace(0.005, float(L3[-1, 0]), 24)]
    S = np.concatenate([form.loft_point(x, np.full(len(x), th)) for th in np.linspace(0.02, np.pi - 0.02, 240)]); S[:, 2] = np.abs(S[:, 2])
    d, H, _ = form.lip_at(S); face = d < 0.9 * LP2_CREST * H
    T = -form.lips(S - LP2_IN * grad(form.sd_body, S), foot=foot)      # under the skin, where the dense form samples the solid
    cut = float(T[face].max()) if face.any() else 0.0; deep = float(T.max())
    return dict(LP2_cut_pctSL=round(max(cut, 0.0) * 100, 3), LP2_fold_pctSL=round(deep * 100, 3), LP2_points=int(face.sum()), LP2_pass=cut <= LP2_SHARE * deep)


def lip_rows_check(C, V, form):
    """LP1: lips are geometry where the cage can carry them: behind each lip's crest row lies its fold, under the line from the crest
    to the row behind, and the fold's loop is sharp. A mouth whose lip loop leaves the mouth line (LP1_lip_sag) or whose columns
    crowd at the corner (LP1_lip_space) lays no lip rows (LP1_lip_rows False: the lips are in the bake only); that is reported, not failed.
    MO2: every loop round the mouth keeps to its own lip's side of the mouth line (the torn mouth corner: a first loop that
    crossed the slit where the mouth line hooks on the snout chart, damsel)."""
    O = C['openings']; MR = O.get('mouth_rows') or []; jr = O.get('jr'); R = dict(LP1_lip_rows=bool(O.get('lip_rows')), LP1_lip_sag=O.get('lip_sag'), LP1_lip_space=O.get('lip_space'))
    if len(MR) < 3 or jr is None: return dict(R, LP1_pass=True, MO2_pass=True, MO2_over_pctSL=0.0)
    NT = len(MR[0]); ml = np.array(form.ml, float); x0, x1 = ml[0, 0], ml[-1, 0]; over = 0.0
    for r in MR[1:-1]:
        for j in range(1, NT // 2):
            if j == jr: continue
            for jj in (j, NT - j):
                x, y = V[r[jj]][:2]
                if not x0 + 0.002 < x < x1: continue
                d = y - float(np.interp(x, ml[:, 0], ml[:, 1])); over = max(over, -d if j < jr else d)
    R.update(MO2_over_pctSL=round(over * 100, 3), MO2_pass=over <= MO2_TOL)
    if not R['LP1_lip_rows']: return dict(R, LP1_pass=True)
    sharp = set(frozenset(e) for e in C.get('sharp', [])); deep = []; corner = []

    def depth(j):
        a, f, b = V[MR[1][j]], V[MR[2][j]], V[MR[3][j]]; e = b - a; t = np.clip((f - a) @ e / max(e @ e, 1e-18), 0, 1); q = a + t * e
        n = np.cross(V[MR[2][(j + 1) % NT]] - V[MR[2][j - 1]], e); n = n / (np.linalg.norm(n) + 1e-18)
        n = n * np.sign(n @ (f - np.array([f[0], float(form.sec(np.clip(f[0], 0, form.XEND))[0]), 0.0])) or 1.0)      # out of the body
        return float((q - f) @ n)
    for j in range(NT):
        if j in (0, NT // 2): continue
        (corner if j in (jr, NT - jr) else deep).append(depth(j))
    ok = float(np.mean(np.array(deep) >= LP1_DEPTH_MIN)); loop_sharp = all(frozenset((a, b)) in sharp for a, b in zip(MR[2], MR[2][1:] + MR[2][:1]))
    # the fold runs out round the mouth corner (form.lip_at): on the corner's own spoke it is no deeper than
    # LP1_CORNER_MAX of the lips' median (kept whole round the end the two folds met as one groove round a knob: "a hooked blob")
    end = max(corner) / max(float(np.median(deep)), 1e-9)
    # the rictal fold (cage/mouth.py): on the corner's spoke the crest vertex lies under the chord from the corner to the fold row,
    # and the spoke is a sharp line: the two lips end on the corner. (Level with them the lips' ends were one band bent round it.)
    ric = []
    for jc in (jr, NT - jr):
        a, m, b = V[MR[0][jc]], V[MR[1][jc]], V[MR[2][jc]]; e = b - a; q = a + np.clip((m - a) @ e / max(e @ e, 1e-18), 0, 1) * e
        ric.append(float((q - m) @ grad(form.sd_body, m[None])[0]))
    spoke = all(frozenset((MR[k][jc], MR[k + 1][jc])) in sharp for jc in (jr, NT - jr) for k in (0, 1))
    return dict(R, LP1_fold_depth_median_pctSL=round(float(np.median(deep)) * 100, 3), LP1_fold_share=round(ok, 2), LP1_fold_sharp=loop_sharp,
                LP1_corner_fold_share=round(end, 2), LP1_rictal_depth_pctSL=round(min(ric) * 100, 3), LP1_rictal_sharp=spoke,
                LP1_lip_gap_pctSL=round(float(O['lip_gap']) * 100, 3) if O.get('lip_gap') is not None else None,
                LP1_pass=ok >= LP1_ROW_MIN and loop_sharp and end <= LP1_CORNER_MAX and min(ric) >= LP1_RICTAL_MIN and spoke)


def _tail_edge(C):
    """the body's trailing edge (template.build_tail_edge, cage.json tail_edge), or the old tail cap's rim (a pole fan): (vertices, is_edge)."""
    if C.get('tail_edge'): return list(C['tail_edge']), True
    cap = [f for f, t in zip(C['faces'], C['ftag']) if t == 'cap']
    if not cap: return [], False
    cnt = Counter(v for f in cap for v in f); pole = max(cnt, key=cnt.get); return sorted(set(v for f in cap for v in f) - {pole}), False


def tail_close_check(C, V):
    """TL1: the tail root closes onto the caudal fin's plane: the body ends on a trailing edge whose vertices lie on the fin's plane
    (no wider than TL1_MAX each side), shared by the two flanks. (Ended at the traced width it was a blunt disc round a fin with no
    thickness: an open cup at the fin's root; closed by a pole, the fan's ends faced straight back, critique r0 fault 2.)"""
    rim, is_edge = _tail_edge(C)
    if not rim: return dict(TL1_pass=False, TL1_rim_half_width_pctSL=None)
    w = float(np.abs(V[rim, 2]).max()); return dict(TL1_rim_half_width_pctSL=round(w * 100, 3), TL1_trailing_edge=is_edge, TL1_pass=w <= TL1_MAX and is_edge)


TJ1_WINDOW = 0.06       # DEFAULT (SL): the peduncle's join with the caudal fin is read over the body's last 6 % SL (critique r0 fault 2) ...
TJ1_SLICE = 0.005       # DEFAULT (SL): ... on slices this far apart, from the window's start to the trailing edge ...
TJ1_STEP_MAX = 0.15     # DEFAULT: ... where the section's area changes by no more than this share of the window's first section from one slice to
                        # the next (form.TAIL_STEP: against each slice's own area no blade end is possible within 6 % SL, see there) ...
TJ1_BACK_DEG = 30.0     # DEFAULT (deg): ... no skin face there faces within this of straight back (a flat rear face) ...
JN2_AT = 0.02           # DEFAULT (SL): the stalk's height this far in front of its trailing edge ...
JN2_MIN = 0.72          # DEFAULT: ... is at least this share of its height TJ1_WINDOW in front
TJ1_ROOT_IN = 0.03      # DEFAULT (SL): ... and the caudal fin's root row lies at least this far in front of the trailing edge, inside the body's outline


def _section_area(V, F, x):
    """area of the section of the closed skin F (outward faces) by the plane at x: segments oriented by their face, shoelace in (y, z)."""
    A = 0.0
    for t in F:
        P = V[list(t)]; s = P[:, 0] - x
        if (s > 0).all() or (s < 0).all(): continue
        pts = []
        for i in range(3):
            a, b = P[i], P[(i + 1) % 3]; sa, sb = s[i], s[(i + 1) % 3]
            if (sa < 0) != (sb < 0): pts.append(a + (b - a) * (sa / (sa - sb)))
        if len(pts) != 2: continue
        n = np.cross(P[1] - P[0], P[2] - P[0]); p, q = pts
        if np.dot(np.cross(q - p, n), [1.0, 0, 0]) < 0: p, q = q, p
        A += 0.5 * (p[1] * q[2] - p[2] * q[1])
    return abs(A)


def tail_join_check(C, V, form):
    """TJ1: the peduncle narrows into the caudal fin, whose rays start inside the skin (critique r0 fault 2: "the body ends in a boxy,
    faceted stub with a flat rear face; the caudal fin starts at that face"). Over the last TJ1_WINDOW before the trailing edge the
    section's area falls smoothly (TJ1_STEP_MAX of the window's first section per TJ1_SLICE), no skin face faces within TJ1_BACK_DEG of
    straight back, and the caudal fin's root row lies TJ1_ROOT_IN in front of the edge inside the body's outline."""
    rim, is_edge = _tail_edge(C)
    skin = [f for f, t in zip(C['faces'], C['ftag']) if t in ('body', 'cap')]
    xe = float(V[rim, 0].mean()) if rim else float(C['xend']); T3 = _tris([f for f in skin if V[f, 0].max() > xe - TJ1_WINDOW - 0.01])
    xs = np.arange(xe - TJ1_WINDOW, xe - TJ1_SLICE / 2, TJ1_SLICE); A = np.array([_section_area(V, T3, x) for x in xs])
    # ... and the trailing edge itself is the last section: a welded edge (TL1) has none, an open one its rim's. Read only up
    # to the slice before it, a stub carried full to the last ring and closed in the band onto the edge passed (trevally, round 1
    # planted: the area stood at 3.5 % SL2 on the last slices, a step of 0.35 of the window's first section left unread)
    if is_edge:      # the edge's own section: its chain (one flank's, dorsal to ventral) and the other flank's mirror of it
        E = V[np.array(rim, int)][:, 1:]; L_ = np.vstack([E, E[::-1] * [1, -1]])
        A = np.append(A, 0.5 * abs(float(np.dot(L_[:, 0], np.roll(L_[:, 1], -1)) - np.dot(L_[:, 1], np.roll(L_[:, 0], -1)))))
    else: A = np.append(A, _section_area(V, T3, xe - 1e-5))
    step = float(np.max(np.abs(np.diff(A))) / max(A[0], 1e-12)) if len(A) > 1 else 0.0
    back = 0
    for t in T3:
        P = V[list(t)]
        if P[:, 0].mean() < xe - TJ1_WINDOW: continue
        n = np.cross(P[1] - P[0], P[2] - P[0]); a = np.linalg.norm(n)
        if a < 1e-14: continue
        if math.degrees(math.acos(float(np.clip(n[0] / a, -1, 1)))) < TJ1_BACK_DEG: back += 1
    cf = (C.get('fins') or {}).get('caudal'); root = None; inside = True
    if cf:
        FV = np.array(cf['V'], float); xr = float(FV[:, 0].min()); root = xe - xr
        R0 = FV[FV[:, 0] < xr + 1e-6]; xc = np.clip(R0[:, 0], 0, form.XEND)
        inside = bool(np.all((R0[:, 1] < form.TOP(xc)) & (R0[:, 1] > form.BOT(xc))))
    R = dict(TJ1_area_step_max=round(step, 3), TJ1_back_faces=int(back), TJ1_root_in_pctSL=round(root * 100, 2) if root is not None else None, TJ1_root_inside=inside,
             TJ1_area_pctSL2=[round(float(a) * 1e4, 3) for a in A])
    # JN2: the stalk keeps its height to the fin and closes by thinning; pinched in height as well it was a pointed stump on a flat card (Gary, 23 Dec)
    xq = xe - np.array([JN2_AT, TJ1_WINDOW]); P_ = np.unique(np.array(T3).ravel()) if len(T3) else []; Yb = [np.ptp(V[[v for v in P_ if abs(V[v, 0] - x) < JN2_AT / 2 + 1e-9], 1]) if any(abs(V[v, 0] - x) < JN2_AT / 2 + 1e-9 for v in P_) else np.nan for x in xq]
    R['JN2_stalk_height'] = round(float(Yb[0] / Yb[1]), 3) if np.all(np.isfinite(Yb)) else None; R['JN2_pass'] = R['JN2_stalk_height'] is None or R['JN2_stalk_height'] >= JN2_MIN
    R['TJ1_pass'] = step <= TJ1_STEP_MAX and back == 0 and (root is None or (root >= TJ1_ROOT_IN - 1e-4 and inside))
    return R


NO1_DEPTH_MIN = 0.5    # DEFAULT: a nostril's floor lies at least this share of the record's depth under the skin
NO1_OFF_MAX = 2.75     # DEFAULT: its rim's centre within this many record radii of the record's point (side view)
NO1_ROUND = 0.25       # DEFAULT: its rim's radius within this share of the laid radius all round
NO1_SEAT_MAX = 0.0003  # DEFAULT (SL): its rim lies within this of its own cell's surface (cage.small.seat): further off, a crease runs from the rim to a corner of the cell


def nostril_check(C, V, form, rec):
    """NO1: the nostrils the record gives are pits in the cage (cage/small.py), the same on both sides: a round rim on the skin
    where the record puts it, a floor under the skin by the record's depth, both rings sharp. A nostril the cage left out (its cell
    carries another feature's rows, or is too small) is reported (NO1_left_out); the check fails when the record gives nostrils
    and a side has none, or a laid pit is flat, off its place or not round, or is cut into a cell of the soft tissue roll round the
    eye (a corner on the loops on its crest or its outer foot, cage.json openings.eye_tissue: those cells are as narrow as the roll,
    and the one found under a nostril close to a large eye took none, flashlightfish, eyes round 4's first build)."""
    want = rec.get('nostrils') or []; N = C.get('nostrils')
    if not want: return dict(NO1_pass=True, NO1_laid=0, NO1_note='no nostrils in the record')
    if N is None: return dict(NO1_pass=False, NO1_laid=0, NO1_note='no nostrils in this cage')
    sharp = set(frozenset(e) for e in C.get('sharp', [])); bad = []; depth = []; laid = [n for n in N if n.get('laid')]
    tissue = set(C.get('openings', {}).get('eye_tissue') or [])
    for sg in (1, -1):
        if not any(n['side'] == sg for n in laid): bad.append(f'side {sg:+d}: no nostril laid')
    for n in laid:
        R_, F_ = n['rim'], n['floor']; c = V[R_].mean(0); rr = np.linalg.norm(V[R_] - c, axis=1); r0 = n.get('r_laid', n['r']); tag = f"({n['x']:.3f}, {n['y']:.3f}) {n['side']:+d}"
        # the floor's depth is read under the pit's own rim (the cage's skin: the rings lie on their cell, cage.small.seat, which on
        # a cell that is not flat is not the form's skin)
        nr = np.linalg.svd(V[R_] - c)[2][-1]; nr = nr * np.sign(nr @ grad(form.sd_body, c[None])[0] or 1.0)
        d = float(np.median((c - V[F_]) @ nr)) / n['depth']; depth.append(d)
        if d < NO1_DEPTH_MIN: bad.append(f'{tag}: floor not under the skin')
        if np.hypot(c[0] - n['x'], c[1] - n['y']) > NO1_OFF_MAX * n['r']: bad.append(f'{tag}: off the record point')
        lo, hi = n.get('r_slit') or (r0, r0)
        if rr.min() < lo * (1 - NO1_ROUND) or rr.max() > hi * (1 + NO1_ROUND): bad.append(f'{tag}: rim not round')
        if not all(frozenset((a, b)) in sharp for ring in (R_, F_) for a, b in zip(ring, ring[1:] + ring[:1])): bad.append(f'{tag}: rings not sharp')
        if tissue & set(n.get('cell') or []): bad.append(f'{tag}: cut into the soft tissue roll round the eye')
        if n.get('cell'):
            Q = V[n['cell']]; on = np.array([(1 - s_) * (1 - t_) * Q[0] + s_ * (1 - t_) * Q[1] + s_ * t_ * Q[2] + (1 - s_) * t_ * Q[3] for s_, t_ in n['st'][:len(R_)]])
            if np.linalg.norm(V[R_] - on, axis=1).max() > NO1_SEAT_MAX: bad.append(f'{tag}: rim off its cell (a crease from the rim to the cell\'s corner)')
    return dict(NO1_pass=not bad, NO1_laid=len(laid), NO1_left_out=len(N) - len(laid), NO1_faults=bad, NO1_floor_depth_min_share=round(min(depth), 2) if depth else None)


MO1_OVERHANG_MAX = 0.0005   # DEFAULT (SL): the closed upper lip may stand out over the lower lip (seen from the front) by at most this


def lip_meet(C, V):
    """MO1: the closed lips meet on one line: along the slit the upper lip's edge stands no further out (|z| at the same x) than
    the lower lip's, so seen from the front the gap is one even line (an overhang between the lower lip's points showed as
    a row of dark and pink blocks, export r12-r13)."""
    rows = C['openings'].get('cavity_rows') or []
    if not rows: return dict(MO1_pass=True, MO1_overhang_pctSL=0.0)
    P = V[rows[0]]; n = len(P); top = P[: n // 2 + 1]; side = top[top[:, 2] >= -1e-9]
    k = int(np.argmax(side[:, 0])); up, lo = side[:k + 1], side[k:][::-1]
    if len(lo) < 2 or len(up) < 3: return dict(MO1_pass=True, MO1_overhang_pctSL=0.0)
    o = np.argsort(lo[:, 0]); dz = np.abs(up[1:-1, 2]) - np.interp(up[1:-1, 0], lo[o, 0], np.abs(lo[o, 2]))
    ov = float(max(dz.max(), 0.0)); return dict(MO1_pass=ov <= MO1_OVERHANG_MAX, MO1_overhang_pctSL=round(ov * 100, 3))


def jaw_round_check(form, n=12, m=500):
    """JW2: seen from the front the lower jaw is one convex shell. On sections from the chin to where the jaw hands back to the
    cheek, the skin under the mouth line turns back on itself (_reverse_turn) by no more than the bare traced loft does there
    plus JW2_TOL. The jaw laid through the record's lines point by point turned in under the lip and out again over the lower
    edge (trevally: a horseshoe lump round the chin from the front, rippled highlights from below)."""
    Jw = getattr(form, '_jaw', None)
    if not Jw: return dict(JW2_pass=True, JW2_reverse_deg=None)
    from .form import Form

    class _Bare(Form):
        def _jaw_profile(self, rec): return None
    bare = _Bare(form.rec); th = np.linspace(0.02, np.pi - 0.02, m); worst, at, excess = 0.0, None, -1e9
    for x in np.linspace(Jw['x0'] + JW1_FRONT * (Jw['xe'] - Jw['x0']), Jw['xe'], n):      # (the chin left out as for JW1)
        ys = float(form._jaw_lines(np.array([x]))[0][0]); r = []
        for F in (form, bare):
            P = F.loft_point(np.full(m, x), th)[:, 1:3]; P = P[P[:, 0] < ys - 1e-4]
            r.append(_reverse_turn(P) if len(P) > 5 else 0.0)
        if r[0] - r[1] > excess: excess, worst, at = r[0] - r[1], r[0], round(float(x), 4)
    return dict(JW2_reverse_deg=round(worst, 2), JW2_excess_deg=round(excess, 2), JW2_at_x=at, JW2_pass=bool(excess <= JW2_TOL))


FM3_FRONT_MAX = 0.012    # DEFAULT: tallest flat front the snout may end in at x = 0 (SL): the two jaws' least thickness and their
                         # round (form.JAW_MIN + JAW_K each) and a fifth. The trevally's traced front, cut off square, was 4.8 % SL
FM3_NOSE_SHARE = 0.5     # DEFAULT: least radius of the snout's tip seen from above, as a share of the traced front's half-height (or of
                         # the widest round the top view's knots leave room for)
FM3_NOSE_X = 0.002       # DEFAULT: where that radius is read (SL): one cell of the dense form behind the tip
FM3_JAW_END_MIN = 0.5    # DEFAULT: least share of the lower jaw ridge still standing at the jaw joint, of its height half a ridge-width in front


def snout_fair(form):
    """FM3: the snout closes and the lower jaw's ridge runs on under the cover. (a) The loft's front at x = 0 is no taller
    than FM3_FRONT_MAX: a traced blunt snout cut off square there is a flat front with a corner over and under the lips.
    (b) Seen from above the tip is round: the circle through the tip and the half-width FM3_NOSE_X behind it has at least
    FM3_NOSE_SHARE of the radius the record asks for (half the traced front's height, or what the top view's knots leave
    room for); a wedge there is a knife edge down the front of the head. (c) At the jaw joint the mandible ridge still
    stands at FM3_JAW_END_MIN of its height half a ridge-width in front of it: ended on the joint it leaves a pit between
    jaw and gill cover."""
    from .form import pch, HW_MIN
    O = form.O; h0 = 0.5 * float(pch(O['top'])(0.0) - pch(O['bot'])(0.0)); k = np.array(O['hw'], float); k = k[k[:, 0] > 1e-6]
    want = max(min(h0, float(np.min((k[:, 1] ** 2 + k[:, 0] ** 2) / (2 * k[:, 0])))), 0.0)
    front = float(form.TOP(0.0) - form.BOT(0.0)); w = float(form.HW(FM3_NOSE_X)); rad = (w * w + FM3_NOSE_X ** 2) / (2 * FM3_NOSE_X)
    R = dict(FM3_front_height_pctSL=round(100 * front, 3), FM3_nose_radius_pctSL=round(100 * rad, 3), FM3_nose_radius_wanted_pctSL=round(100 * want, 3))
    ok = front <= FM3_FRONT_MAX and (want <= 2 * HW_MIN or rad >= FM3_NOSE_SHARE * want)
    md = [p for p in getattr(form, 'PLATES', []) if p['name'] == 'mandible']
    if md:
        # the ridge half a ridge-width in front of the joint against the ridge at the joint, each at its highest round the
        # underside (a jaw whose two lines close on each other toward the joint has little ridge at either place)
        xj = float(form.rec['jaw_joint'][0]); th = np.linspace(np.pi / 2, np.pi - 0.01, 240); k_ = 1 + [p['name'] for p in form.PLATES].index('mandible')
        def top(x):
            T, ids, _ = form.plates(form.loft_point(np.full(len(th), x), th)); m = ids == k_
            return (float(T[m].max()), float(th[m][np.argmax(T[m])])) if m.any() else (0.0, None)
        before, th0 = top(max(xj - 0.5 * md[0]['ridge'], md[0]['poly'][:, 0].min()))
        if th0 is not None and before > 1e-5:
            end = float(form.plates(form.loft_point(np.full(len(th), xj), th))[0][np.abs(th - th0) < 0.15].max())
            R['FM3_jaw_end_share'] = round(end / before, 2); ok = ok and end >= FM3_JAW_END_MIN * before
    R['FM3_pass'] = bool(ok); return R


EX9_DIFF_MAX = 0.06     # DEFAULT: most a lining's texel at a rim may differ from the skin's texel at the same vertex (linear RGB, 95th percentile)


def rim_colour(C, body_lin, int_lin, margin=0.02):
    """EX9: where a lining meets the skin (lips, gill slits) it carries the skin's colour. For every vertex shared by a skin
    face and an interior face: the interior map at that vertex's place in the interior island (remapped as blender/interior.py
    lays it out) against the skin map at its place in the skin island. Images: linear RGB, row 0 at the top."""
    inner = [t in INNER_TAGS for t in C['ftag']]
    rim = set(v for f, i in zip(C['faces'], inner) if i for v in f) & set(v for f, i in zip(C['faces'], inner) if not i for v in f)
    U = np.array([uv for f, i, u in zip(C['faces'], inner, C['uv']) if i for uv in u]); lo, hi = U.min(0), U.max(0)
    px = lambda img, u, v: img[int(np.clip((1 - v) * img.shape[0], 0, img.shape[0] - 1)), int(np.clip(u * img.shape[1], 0, img.shape[1] - 1)), :3]
    skin, own = {}, {}
    for f, uv, i in zip(C['faces'], C['uv'], inner):
        for v, (u_, v_) in zip(f, uv):
            if v not in rim: continue
            if i: own.setdefault(v, []).append(px(int_lin, margin + (1 - 2 * margin) * (u_ - lo[0]) / (hi[0] - lo[0]), margin + (1 - 2 * margin) * (v_ - lo[1]) / (hi[1] - lo[1])))
            else: skin.setdefault(v, []).append(px(body_lin, u_, v_))
    d = np.array([np.abs(np.mean(own[v], 0) - np.mean(skin[v], 0)).max() for v in rim if v in own and v in skin])
    if not len(d): return dict(EX9_rim_vertices=0, EX9_pass=False)
    return dict(EX9_rim_vertices=len(d), EX9_rim_colour_diff_p95=round(float(np.percentile(d, 95)), 3), EX9_rim_colour_diff_max=round(float(d.max()), 3),
                EX9_pass=float(np.percentile(d, 95)) <= EX9_DIFF_MAX)


EX10_RG_MAX = 1.7      # DEFAULT: most a cavity wall texel's red may stand over its green (linear). The stand-in mucosa reads 1.48
                       # (blender/interior.py MUCOSA), skin near 1.1, gill-filament red 8.4: a wall texel one part in ten gill red reads 1.75


def cavity_wall_colour(C, int_lin, margin=0.02):
    """EX10: the wall of the mouth is mucosa; gill red stays in the gill passages. The interior map is read inside every
    cavity face (its centre and each corner drawn a third of the way in), at its place in the interior island as
    blender/interior.py lays it out. Image: linear RGB, row 0 at the top."""
    inner = [t in INNER_TAGS for t in C['ftag']]
    U = np.array([uv for f, i, u in zip(C['faces'], inner, C['uv']) if i for uv in u])
    if not len(U): return dict(EX10_pass=False)
    lo, hi = U.min(0), U.max(0); H, W = int_lin.shape[:2]; rg = []
    for t, uv in zip(C['ftag'], C['uv']):
        if t != 'cavity': continue
        q = np.array(uv, float); c = q.mean(0)
        for p in [c] + [c + (k - c) * (2 / 3) for k in q]:
            u_, v_ = margin + (1 - 2 * margin) * (p - lo) / (hi - lo)
            px = int_lin[int(np.clip((1 - v_) * H, 0, H - 1)), int(np.clip(u_ * W, 0, W - 1)), :3]; rg.append(px[0] / max(px[1], 1e-3))
    if not rg: return dict(EX10_pass=False)
    rg = np.array(rg)
    return dict(EX10_cavity_red_over_green_max=round(float(rg.max()), 3), EX10_cavity_red_texels=int((rg > EX10_RG_MAX).sum()), EX10_pass=float(rg.max()) <= EX10_RG_MAX)


EX11_FLOOR = 0.2            # DEFAULT: an occlusion texel under this is at the floor (blender/interior.py clips at 0.05)
EX11_LIT_MIN = 0.07         # DEFAULT: least share of the mouth's wall behind the lip faces that the open mouth lights above the floor. Baked
                            # with the lips shut that wall is all floor but its first row (stress trevally 0.044). Open, the share depends on
                            # the aperture: 0.133 with the jaw alone, 0.096 once the upper jaw protrudes and the maxillae close the mouth's
                            # corners (yz area of the lip margin 21 % smaller, 1.2 % SL further forward: a longer, rounder tube, EXP-HEAD-1)
EX11_SPECK_MAX = 0.008      # DEFAULT: most of the interior island that may stand 0.25 or more off the median of its 5 x 5 texels: the dither of
                            # a bake where one ray in many gets out


def lining_light(C, int_ao, margin=0.02):
    """EX11: the mouth's lining is lit as it is seen, with the mouth open: its occlusion falls off into the throat, it is not
    one flat floor value, and it has no dither. int_ao: R of interior_orm.png (row 0 at the top), 0..1."""
    from scipy.ndimage import median_filter
    int_ao = np.asarray(int_ao, float) ** 2      # the map carries sqrt(occlusion), the colour the rest (blender/interior.py bounced)
    inner = [t in INNER_TAGS for t in C['ftag']]
    U = np.array([uv for f, i, u in zip(C['faces'], inner, C['uv']) if i for uv in u])
    if not len(U): return dict(EX11_pass=False)
    lo, hi = U.min(0), U.max(0); H, W = int_ao.shape[:2]; v = []
    rim = set(v_ for f, i in zip(C['faces'], inner) if i for v_ in f) & set(v_ for f, i in zip(C['faces'], inner) if not i for v_ in f)
    for t, uv, f in zip(C['ftag'], C['uv'], C['faces']):
        if t != 'cavity' or rim & set(f): continue        # behind the lip's own faces: those are lit as the skin they are
        q = np.array(uv, float); c = q.mean(0)
        for p in [c] + [c + (k - c) * (2 / 3) for k in q]:
            u_, v_ = margin + (1 - 2 * margin) * (p - lo) / (hi - lo); v.append(int_ao[int(np.clip((1 - v_) * H, 0, H - 1)), int(np.clip(u_ * W, 0, W - 1))])
    if not v: return dict(EX11_pass=False)
    lit = float((np.array(v) > EX11_FLOOR).mean()); speck = float((np.abs(int_ao - median_filter(int_ao, 5)) >= 0.25).mean())
    return dict(EX11_cavity_lit_share=round(lit, 3), EX11_speck_share=round(speck, 4), EX11_pass=lit >= EX11_LIT_MIN and speck <= EX11_SPECK_MAX)


EX12_MAX = 0.2      # DEFAULT: brightest a gill passage texel may be in the interior base colour (linear, max channel, 90th percentile, over the passage's
                    # inner half). The stand-in gill red is 0.42: lit by an unshadowed light it read as a bright-red sliver in the
                    # open mouth (export r10); carried with the open mouth's visibility (0.15-0.4 down a passage) it is a dark slot


def _map0(p):
    from PIL import Image
    return np.asarray(Image.open(p).convert('RGB'), float)[..., 0] / 255


ML1_MIN = 0.9       # DEFAULT: least the lining's shown light may be of its tissue colour x its open sky (one bounce); walls lighting each other add to it


def lining_once(C, int_lin, int_map, margin=0.02):
    """ML1: the mouth's lining wears the record's own tissue colour, dimmed once. Over the cavity behind the lips: (base colour x occlusion
    map) / (record lining x open sky), green channel, median. The dimming carried whole by both maps read as the square: about the
    open sky itself (0.2-0.4), one brown-black tube on every species."""
    mp = C.get('mouth_paint')
    if not mp: return dict(ML1_pass=False, ML1_note='no mouth_paint in cage.json')
    inner = [t in INNER_TAGS for t in C['ftag']]; O = C['openings']; deep = set(v for r in O['cavity_rows'][O.get('mouth_lining_rows', 3):] for v in r)
    U = np.array([uv for f, i, u in zip(C['faces'], inner, C['uv']) if i for uv in u]); lo, hi = U.min(0), U.max(0); H, W = int_map.shape[:2]; q = []
    for f, t, uv in zip(C['faces'], C['ftag'], C['uv']):
        if t != 'cavity' or not set(f) <= deep: continue
        u_, v_ = margin + (1 - 2 * margin) * (np.array(uv, float).mean(0) - lo) / (hi - lo); y, x = int(np.clip((1 - v_) * H, 0, H - 1)), int(np.clip(u_ * W, 0, W - 1))
        q.append(int_lin[y, x, 1] * int_map[y, x] / max(mp['mouth'][1] * int_map[y, x] ** 2, 1e-6))
    if not q: return dict(ML1_pass=False)
    return dict(ML1_light_over_once=round(float(np.median(q)), 3), ML1_pass=float(np.median(q)) >= ML1_MIN)


TH1_BUILT_MIN = 0.9    # DEFAULT: least share of the record's teeth that stand (the rest had no room in the shut mouth)
TH1_SEEN_MIN = 0.75    # DEFAULT: ... and at least this share of them large enough to be drawn at all
TH1_FOOT_MAX = 0.004   # DEFAULT (SL): furthest a tooth's foot may lie from the vertices of the gum it rides with (loose teeth)


def teeth_check(C, V, form, rec):
    """TH1: the jaws carry the record's own teeth. As many as teeth.jaws lists and are large enough to be drawn (TH1_BUILT_MIN, TH1_SEEN_MIN), every one rooted in the gum (its foot
    among the gum vertices whose skin weights it rides with), and with the mouth shut no point stands out of the skin."""
    from .cage import teeth as TE
    from . import ao_style as AO
    D = rec.get('dentition') or {}; T = C.get('teeth') or {}; ST = ((AO.from_cage(C) or {}).get('teeth')) or {}
    if D.get('teeth') and ST: D = dict(D, teeth=AO.style_teeth(D['teeth'], ST))      # (a style's teeth are counted as the style draws them)
    ed = T.get('edge') or (None, None); S = [q for up, e in zip((True, False), ed) for sg in (1, -1) for q in TE.slots(D, up, e, sg)] if D.get('teeth') else []
    seen = sum(q[2] * D.get('f', 1.0) >= TE.SEEN for q in S); want = (seen if seen >= TH1_SEEN_MIN * len(S) else len(S))      # (a row's last teeth, too small to be drawn, are the map's: teeth.SEEN)
    got = len(T.get('root', []))
    if not want: return dict(TH1_record=0, TH1_built=got, TH1_pass=got == 0)
    if not got: return dict(TH1_record=want, TH1_built=0, TH1_pass=False)
    P, of, h = np.array(T['V']), np.array(T['of']), np.array(T['H']); tip = P[h >= 1.0]; sd = form.sd_body(tip)
    foot = np.array([P[(of == k) & (h <= 0)].mean(0) for k in range(got)]); gum = np.array([sum(s * V[v] for v, s in r) for r in T['root']])
    ln = np.array([np.linalg.norm(P[(of == k) & (h >= 1)][0] - foot[k]) for k in range(got)]); off = np.linalg.norm(foot - gum, axis=1) - TE.SINK * ln
    return dict(TH1_record=want, TH1_built=got, TH1_foot_off_gum_max=round(float(off.max()), 4), TH1_point_out_max=round(float(sd.max()), 4),
                TH1_pass=got >= TH1_BUILT_MIN * want and float(off.max()) <= TH1_FOOT_MAX and float(sd.max()) < 0)


TG1_MIN = 0.08         # DEFAULT: least the tongue stands off the floor beside it at its highest ring, as a share of the mouth's height there


def tongue_check(C, V):
    """TG1: the floor of the mouth carries a tongue: on some ring between the lips and the pharynx the floor's midline stands over the
    furrow beside it by at least TG1_MIN of the ring's height (a bare tube: 0)."""
    O = C['openings']; rows = [V[r] for r in O['cavity_rows'][O.get('mouth_lining_rows', 3):] if len(r) > 2]
    s = [float((P[len(P) // 2, 1] - P[len(P) // 4:len(P) // 2 + 1, 1].min()) / max(np.ptp(P[:, 1]), 1e-9)) for P in rows]
    return dict(TG1_tongue_height=round(max(s), 3), TG1_pass=max(s) >= TG1_MIN)


def passage_shade(C, int_lin, margin=0.02, int_map=None):
    """EX12: the gill passages read as shade from the open mouth: the interior base colour inside every gill face of the passage's
    inner half (all corners in rows from the middle to the hole in the throat wall), at its place in the interior island. The outer
    half, seen only through the closed slit, keeps its rim's skin colour (EX9). Image: linear RGB, row 0 at the top; int_map = R of
    interior_orm.png: every engine multiplies the two (the lining takes ambient light only), and the pair is what is judged."""
    if int_map is not None: int_lin = int_lin * np.asarray(int_map, float)[..., None]
    inner = [t in INNER_TAGS for t in C['ftag']]
    U = np.array([uv for f, i, u in zip(C['faces'], inner, C['uv']) if i for uv in u])
    if not len(U): return dict(EX12_pass=False)
    deep = set()      # the passage's inner half, toward its hole in the throat wall: what the open mouth shows (rows[0] is the slit)
    for rows in C['openings'].get('gill_rows', []):
        n = len(rows) - 1
        for r, row in enumerate(rows):
            if 2 * r >= n: deep |= set(row)
    lo, hi = U.min(0), U.max(0); H, W = int_lin.shape[:2]; mx = []
    for t, uv, f in zip(C['ftag'], C['uv'], C['faces']):
        if t != 'gill' or not set(f) <= deep: continue
        c_ = np.array(uv, float).mean(0); u_, v_ = margin + (1 - 2 * margin) * (c_ - lo) / (hi - lo)
        mx.append(float(int_lin[int(np.clip((1 - v_) * H, 0, H - 1)), int(np.clip(u_ * W, 0, W - 1)), :3].max()))
    if not mx: return dict(EX12_passage_faces=0, EX12_pass=True)
    p90 = float(np.percentile(mx, 90))
    return dict(EX12_passage_faces=len(mx), EX12_passage_max_p90=round(p90, 3), EX12_pass=p90 <= EX12_MAX)


def _lin(path):
    a = np.asarray(Image.open(path).convert('RGB'), float) / 255; return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


PF_SIZE_TOL = 0.05      # DEFAULT: a traced paired fin's reach (first root to its farthest point) is the trace's within 5 %. Pushed
                        # out of the photo's plane by tan(out), the rule before, it was 15 % long at out 30
PF_FLAT_MAX = 25.0      # DEFAULT (deg): past its base a paired fin's blade is flat: no cell's normal more than this off the blade's
                        # mean (a fin laid round a flank turns a few deg; the cupped pelvic fins of export r6 turned 60-90)
PF_TURNED_MAX = 0.002   # DEFAULT: share of a paired fin's area that may be turned over (a sliver in a corner of the outline)
PF_ROOT_MAX = 20.0      # DEFAULT (deg): over the body a paired fin leaves the skin at no more than this (a sheet standing on the
                        # flank at its out angle is a slab with an open wedge behind it)


FN_TURNED_MAX = 0.015   # DEFAULT: share of a median fin's or the tail's side-view area that may be folded over. Rows relaxed to the
                        # mean of their neighbours folded 15 % of the trevally's second dorsal behind its lobe (the notch) and 1-29 %
                        # on 16 of 28 records; what is left with the Winslow grid is slivers where a traced outline dips under its
                        # own root row (trevally 1.1 %)


def fin_fold_check(C):
    """FN1: no median fin or caudal card is folded over in the side view (cells whose turn is against the card's)."""
    worst, at = 0.0, None
    for k, f in C['fins'].items():
        if k.startswith(('pectoral', 'pelvic')): continue
        P = np.asarray(f['V'], float)[:, :2]; Q = P[np.asarray(f['F'])]
        a = 0.5 * ((Q[:, 2, 0] - Q[:, 0, 0]) * (Q[:, 3, 1] - Q[:, 1, 1]) - (Q[:, 3, 0] - Q[:, 1, 0]) * (Q[:, 2, 1] - Q[:, 0, 1]))
        sh = float(np.abs(a[a * np.sign(a.sum()) < 0]).sum() / (np.abs(a).sum() + 1e-15))
        if sh > worst: worst, at = sh, k
    return dict(FN1_folded_area_share=round(worst, 4), FN1_worst_fin=at, FN1_pass=worst <= FN_TURNED_MAX)


FN_OUTER_MIN = 0.25     # DEFAULT: the tail's two outer rays are at least this share of its longest ray (forked 0.9, truncate 0.9, round
                        # 0.6-0.8, drawn to a point 0.3). With every ray ended somewhere on the outline, lobe edges included, the outer
                        # rays had no length (0.00-0.12 on the 27 traced tails): the rays ran into the lobes' leading edges, cells
                        # folded behind them and the lobe tips were cut off (export r7, trevally)
PF_ROOT_SHARE = 0.8     # DEFAULT: ... which is this share of the largest rest angle (fins.PAIR_REST_OUT 25); asked of a fin the record holds open too
PF_LAST_MIN = 0.1       # DEFAULT: where a paired fin's rear edge stands on its root line, its last ray is at least this share of its
                        # longest (it had no length: every ray ended on the rear edge, down to the root, and fanned out of the corner)
PF_STAND_TOL = 1.15     # DEFAULT: a paired fin's tip may stand off its root line's plane by fins.PAIR_STAND and this much over
PF_HUG_TOL = 1.25      # DEFAULT: a flank fin's blade stands off the skin under it by at most fins.PAIR_HUG and this much over (a
                        # flat blade standing off a narrowing flank: seen from below, a needle under the belly)
PF_HANG_MAX = 0.7       # DEFAULT: under the belly a fin's base cells lie within this share of its out angle of the blade's plane (a base
                        # that hangs straight down before the blade turns out is off by the whole angle)


def fin_ray_check(C):
    """FN2: the tail's outer rays are its upper and lower edges (each at least FN_OUTER_MIN of its longest ray)."""
    f = C['fins'].get('caudal')
    if f is None: return {}
    nc = f['F'][0][3] - f['F'][0][0]; G = np.asarray(f['V'], float).reshape(-1, nc, 3); L = np.linalg.norm(np.diff(G, axis=0), axis=-1).sum(0)
    sh = round(float(min(L[0], L[-1]) / (L.max() + 1e-15)), 3); return dict(FN2_outer_ray_share=sh, FN2_pass=sh >= FN_OUTER_MIN)


def paired_sheets(C, rec):
    """the traced paired fins as built, {fin name: (rows + 1, columns, 3)}; the builder's fin record goes with each."""
    from .fins import EDGE_RAYS
    out = {}
    for n in ('pectoral', 'pelvic'):
        f = rec['fins'].get(n)
        if not f or not (f.get('edge') and f.get('base_line')): continue
        for s_ in 'LR':
            if f'{n}_{s_}' in C['fins']: out[f'{n}_{s_}'] = (pectoral_grid(C['fins'][f'{n}_{s_}']), f)   # (columns: EDGE_RAYS, or 2 rays - 1 on a ray fan)
    return out


def paired_face_check(C):
    """PF9: each paired fin's faces turn away from the body, to its own side (L to +z, R to -z): twins built with one face list
    and mirrored left one fin of each pair facing into the body (trevally r15 from below: a ray-lit pelvic beside a pale flat blade)."""
    bad = []
    for k, f in C['fins'].items():
        if not (k.endswith('_L') or k.endswith('_R')): continue
        V = np.asarray(f['V'], float); s_ = 1.0 if k.endswith('_L') else -1.0
        n_ = sum(np.cross(V[q[1]] - V[q[0]], V[q[2]] - V[q[0]]) for q in f['F'])
        if n_[2] * s_ <= 0: bad.append(k)
    return dict(PF9_facing_in=bad, PF9_pass=not bad) if any(k.endswith(('_L', '_R')) for k in C['fins']) else {}


def paired_fin_checks(sheets, form):
    """PF1 each paired fin stays on its own side of the midline (the pair never meets or crosses). PF2 its reach is the
    traced outline's (true size, not the side view stretched by its out angle). PF3 the sheet is not turned over (at most PF_TURNED_MAX
    of its area, a corner sliver) and its blade is flat (no cup). PF4 where it lies over the body it leaves the skin along the skin (no slab, no wedge)."""
    from .fins import PAIR_BASE, PAIR_STAND, PAIR_GAP, PAIR_CLEAR, PAIR_HUG, EDGE_FINE, EDGE_FAIR_TOL, resample, side_ray, blade_crease
    blade_pts = lambda dist, f: dist >= 1.25 * f.get('base_w', PAIR_BASE) * dist.max()
    R = {}; side, size, flat, turned, root = [], [], [], 0.0, []; last, stand, hang, hug, crease = [], [], [], [], []
    for name, (V, f) in sheets.items():
        sg = 1 if name.endswith('_L') else -1; side.append(float((sg * V[..., 2]).min()))
        E, B = np.asarray(f['edge'], float), np.asarray(f['base_line'], float)
        c2 = V[0, -1, :2] - V[0, 0, :2]; c2 /= np.linalg.norm(c2); sr = (V[0, :, :2] - V[0, 0, :2]) @ c2; o_ = np.argsort(sr)
        Q = V.copy(); Q[..., 2] -= np.interp((V[..., :2] - V[0, 0, :2]) @ c2, sr[o_], V[0, o_, 2])    # measured off the root line's own distance out (the flank's curve is not fin)
        size.append(float(np.linalg.norm(Q - Q[0, 0], axis=-1).max() / np.linalg.norm(E - B[0], axis=1).max()))
        n = np.cross(V[1:, 1:] - V[:-1, :-1], V[1:, :-1] - V[:-1, 1:]); a = np.linalg.norm(n, axis=-1); n = n / (a[..., None] + 1e-15)
        m = (n * a[..., None]).sum((0, 1)); m /= np.linalg.norm(m) + 1e-15; turned = max(turned, float(a[(n @ m) <= 0].sum() / a.sum()))
        # the blade: cells further from the root line (first root to last root) than the base is deep, with some room
        ax = V[0, -1] - V[0, 0]; ax /= np.linalg.norm(ax); W = V - V[0, 0]; dist = np.linalg.norm(W - (W @ ax)[..., None] * ax, axis=-1)
        dc = np.minimum(np.minimum(dist[1:, 1:], dist[:-1, :-1]), np.minimum(dist[1:, :-1], dist[:-1, 1:]))
        blade = (dc >= 1.25 * f.get('base_w', PAIR_BASE) * dist.max()) & (a > 1e-9); nb, ab = n[blade], a[blade]
        mb = (nb * ab[..., None]).sum(0); mb /= np.linalg.norm(mb) + 1e-15
        flat.append(float(np.degrees(np.arccos(np.clip(nb @ mb, -1, 1))).max()) if blade.any() else 0.0); crease.append(blade_crease(V, f.get('base_w', PAIR_BASE), f.get('rays', 0)))
        # PF5: the last ray, where the traced rear edge stands on the root line
        Lc = np.linalg.norm(np.diff(V, axis=0), axis=-1).sum(0); O = resample(E, EDGE_FINE)[::-1]
        if side_ray(O, B[0] - B[-1]) > 0 and np.linalg.norm(O[0] - B[-1]) < EDGE_FAIR_TOL: last.append(float(Lc[-1] / (Lc.max() + 1e-15)))
        # PF6: how far the sheet stands off the plane of its root line; a blade that lies against the body was pushed out by it
        clear = float(form.sd_body(V[blade_pts(dist, f)]).min()) if blade_pts(dist, f).any() else 1.0
        if not f.get('open'): stand.append((float((sg * Q[..., 2]).max()), clear))      # (a fin the record holds open stands off as far as its angle takes it: PB2)
        # PF7: a fin hung under the belly (its root line on the midline side of PAIR_GAP x 2) has turned out at its root: the
        # cells of its base lie near the blade's plane (PF_HANG_MAX of the out angle), no curtain hanging straight down first
        if np.abs(V[0, :, 2]).max() < 2.5 * PAIR_GAP and blade.any():
            base_c = (~blade) & (a > 1e-9); base_c[0] = False
            if base_c.any(): hang.append((float(np.degrees(np.arccos(np.clip(n[base_c] @ mb, -1, 1))).max()), PF_HANG_MAX * float(f['out'])))
        # PF8: a fin on the flank (root line off the midline) lies along the skin under it: no blade point further off it than
        # PAIR_HUG (off the side outline, the skin is the outline's edge)
        if np.abs(V[0, :, 2]).max() >= 2.5 * PAIR_GAP and blade_pts(dist, f).any() and not f.get('open'):
            # off the skin: the gap in z (off the side outline, to the outline's edge), or the body's own distance where that is less
            # (critic loop round 2: near the belly line, where the flank turns under, the z gap reads a fin draped along the skin as
            # standing off it; a flat blade standing off a narrowing flank is far off by both)
            Pb = V[blade_pts(dist, f)]; xb = np.clip(Pb[:, 0], 1e-6, form.XEND - 1e-6); yb = np.clip(Pb[:, 1], form.BOT(xb) + 1e-4, form.TOP(xb) - 1e-4)
            zg = sg * Pb[:, 2] - np.abs(form.z_on(xb, yb)); Pl = Pb * np.array([1, 1, sg])
            hug.append(float(np.minimum(zg, np.linalg.norm(Pl - form.foot(Pl), axis=1)).max()))
        # the second row of cells (the first dives under the skin to the root row) against the skin under it
        P = 0.5 * (V[1] + V[2]); P = 0.5 * (P[1:] + P[:-1]); x, y = np.clip(P[:, 0], 1e-4, form.XEND - 1e-4), P[:, 1]; e_ = 1e-4
        on = (y > form.BOT(x) + 2 * e_) & (y < form.TOP(x) - 2 * e_) & (np.abs(form.z_on(x, y)) > 0.01)
        if on.any():       # where the skin faces sideways more than down (under the belly a fin hangs from the skin, it does not lie on it)
            gx = (np.abs(form.z_on(x + e_, y)) - np.abs(form.z_on(x - e_, y))) / (2 * e_); gy = (np.abs(form.z_on(x, y + e_)) - np.abs(form.z_on(x, y - e_))) / (2 * e_)
            ns = np.stack([-gx, -gy, np.ones_like(gx)], -1); ns /= np.linalg.norm(ns, axis=1, keepdims=True); n1 = n[1] * np.array([1, 1, sg]); on &= a[1] > 1e-9
            ang = np.degrees(np.arccos(np.clip(np.abs((n1 * ns).sum(1)), 0, 1))); on &= np.abs(gy) < 1
            if on.any(): root.append(float(ang[on].max()))
    if not sheets: return R
    R['PF1_own_side_min_pctSL'] = round(min(side) * 100, 3); R['PF1_pass'] = min(side) > 0
    R['PF2_reach_over_trace'] = [round(min(size), 3), round(max(size), 3)]; R['PF2_pass'] = all(abs(v - 1) <= PF_SIZE_TOL for v in size)
    # PF3's flatness is read cell to cell (critic loop round 2): at rest a flank fin leaves its base at its rest angle and lies back
    # along the body, a smooth bend of 20-40 deg off its mean plane (PF3_blade_bend_deg, reported); a crease is a turn between neighbours
    R['PF3_turned_area_share'] = round(turned, 4); R['PF3_blade_bend_deg'] = round(max(flat), 1); R['PF3_blade_crease_deg'] = round(max(crease), 1)
    # a fin at rest (record fins.<name>.rest: the pectoral) is read for creases, any other for its bend off its mean plane (a cup)
    R['PF3_pass'] = turned <= PF_TURNED_MAX and max(c_ if f_.get('rest') else b_ for c_, b_, (_, f_) in zip(crease, flat, sheets.values())) <= PF_FLAT_MAX
    held = max([float(f_.get('open') or 0.0) for _, f_ in sheets.values()])      # (a fin the record holds open has turned further over the same base: the same share of its angle, PF_ROOT_SHARE)
    R['PF4_root_to_skin_deg'] = round(max(root), 1) if root else None; R['PF4_pass'] = not root or max(root) <= max(PF_ROOT_MAX, PF_ROOT_SHARE * held)
    R['PF5_last_ray_share'] = round(min(last), 3) if last else None; R['PF5_pass'] = not last or min(last) >= PF_LAST_MIN
    over = [s_ for s_, cl in stand if s_ > PF_STAND_TOL * PAIR_STAND and cl > 3 * PAIR_CLEAR]
    R['PF6_tip_stand_pctSL'] = round(max(s_ for s_, _ in stand) * 100, 2) if stand else None; R['PF6_pass'] = not over
    R['PF7_under_root_bend_deg'] = round(max(h_ for h_, _ in hang), 1) if hang else None; R['PF7_pass'] = all(h_ <= m_ for h_, m_ in hang)
    R['PF8_flank_stand_pctSL'] = round(max(hug) * 100, 2) if hug else None; R['PF8_pass'] = not hug or max(hug) <= PF_HUG_TOL * PAIR_HUG
    return R


PB_WIDTH_MAX = 1.35       # DEFAULT: seen from the front the pectorals widen the body's silhouette by at most this (critique r1 N1/5.1: the
                          # snapper's and grouper's pectorals stood out as ears, 1.4-1.9 x; a fin folded back along the flank adds little)
PB_PLANE = (15.0, 40.0)   # DEFAULT (deg): at rest the fin's plane (where it leaves its base, PB_EXIT) stands this far off the flank
                          # at its root (critique r1 5.1: folded back 15-40 deg off the flank, not an ear at 60-90 and not a sticker at 0-10)
PB_EXIT = 2.5             # DEFAULT: the plane is read where the fin leaves its fleshy base: from the base's depth (record baseBand.w, fins.PAIR_BASE)
                          # out to this many times it (0.12-0.30 of the reach). Past it a long blade lies back along the body (adducted, its tip
                          # held by PB3): on the widest flank a sickle 0.37 SL long standing 15 deg off over its inner half widens the front view
                          # 1.6 x (trevally), which PB1 forbids
PB_TIP = (0.02, 0.06)     # DEFAULT (SL): ... and its tip (the point farthest from the root) stands this far off the skin (critique r1 5.1:
                          # tips lifted 2-6 % SL, not lying on the flank as a sticker)
PB_TALL = 0.6             # DEFAULT: in the side view a pectoral is no taller than this share of the body's depth at its root (critique r1 5.1:
                          # the snapper's stood as tall as the body, its specimen's erect fan)
PB_OPEN_TOL = 8.0         # DEFAULT (deg): a fin the record holds open (skeleton.pectoral.open) stands off the fish's side plane by that angle, this much more or less, over the outer half of its blade
PB_GAP = 0.003            # DEFAULT (SL): over its fleshy base the fin lies within this of the skin (no daylight between root and body)
PB_LOBE_MIN = 0.5         # DEFAULT: the fleshy base is the body's own: the form stands at least this share of its lobe's step (form.LOBE) off the bare
                          # body somewhere along the root line (a lobe on the fin sheet was refused by PF4, 4 Dec: it goes in the form)


def pectoral_grid(fd):
    """a built paired fin as its grid (rows, columns, 3) (cage.json fins entry)."""
    V = np.asarray(fd['V'], float); g = fd.get('fan_grid')
    nc = int(g['cols']) if g else abs(fd['F'][0][3] - fd['F'][0][0]); return V.reshape(-1, nc, 3)


PR1_BASE_MAX = 0.45      # critique r2 N2: the row of ray heads is at most this share of the fin's reach (a fan from a short base, not a strap)
PR1_SPREAD_MIN = 20.0    # DEFAULT (deg): at rest the first and last rays leave their heads at least this far apart (read over the first third
                         # of the rays; critique r2 N2 asks 40 across the base of the open fan: at rest the pectoral is folded to the record's
                         # rest angle, and a sickle's rays run nearly together: trevally 22, the others 73-88)
PR2_BOW = (0.03, 0.3)    # DEFAULT: the row of ray heads bows off its chord by this share of the chord (fins.ROOT_BOW 0.08 laid on the body):
                         # a curved row on the radials, not a straight cut (export r19 item 6, Fable 11 Dec "pectoral base square-cut")
PR3_NOTCH_MIN = 0.04     # DEFAULT: between two ray tips the membrane's edge lies at least this share of the gap inside the chord from tip to
                         # tip (fins.MARGIN_NOTCH 0.12, faded where the rays graze the margin) ...
PR3_SHARE = 0.8          # DEFAULT: ... on at least this share of the gaps where the rays meet the margin squarely (sine over fins.NOTCH_GRAZE[1];
                         # where they graze it, a sickle's edge, the tips stand staggered along it), and on none does the membrane stand
                         # outside the chord (Fable 11 Dec F-c: "smooth CG outlines not led by the rays")
PR4_TURN_MAX = 8.0       # critique r2 N2: a ray turns no more than this between two segments past the fleshy base (no kinks, no stair-step rings),
                         # read as a kink: over the mean turn of its two neighbouring segments (a ray laid round the belly bends smoothly
                         # over several segments, 10-19 deg each on the grouper and trevally: PR4_ray_turn_max_deg, reported)
PR5_TOL = 2e-5           # DEFAULT (SL): geometric relief left between rays closer than fins.RAY_ROOM[0] (2.2 px at the whole-fish distance)


def pectoral_ray_checks(C, form, rec, fins=None, tubes=None):
    """PR1-PR5, the resting pectoral built like the real thing (critic loop round 5), on the fins as built:
    PR1 a ray fan: one card column per record ray (2 rays - 1 columns, rays even), its row of heads at most PR1_BASE_MAX of its reach,
        first and last rays at least PR1_SPREAD_MIN apart;
    PR2 the heads lie on a curved row: off its chord by PR2_BOW of the chord, in the fin's own surface (toward the blade);
    PR3 the margin is led by the rays: each membrane column ends inside the chord between its two ray tips, PR3_NOTCH_MIN of the gap
        deep on PR3_SHARE of the gaps;
    PR4 the rays are straight past the fleshy base: no turn over PR4_TURN_MAX between two segments;
    PR5 no relief finer than two pixels at the whole-fish distance: no pleat where the rays are closer than fins.RAY_ROOM[0], and
        no ray tube but on the leading rays (fins.PAIR_TUBES; tubes: {fin: tube strands}, else read off cage.json's R)."""
    from .fins import RAY_ROOM, PAIR_TUBES, PAIR_BASE_ROWS, NOTCH_GRAZE
    fins = C['fins'] if fins is None else fins; f = rec['fins'].get('pectoral')
    keys = [k for k in ('pectoral_L', 'pectoral_R') if k in fins]
    if not f or not f.get('edge') or not keys: return {}
    nr = int(f['rays']); R = {}; cols, base, spread, bow, notch, outside, turn, flatgap, ntube, bend, graze = [], [], [], [], [], [], [], [], [], [], []
    for k in keys:
        G = pectoral_grid(fins[k]); cols.append(G.shape[1])
        if G.shape[1] != 2 * nr - 1: continue
        H = G[0]; reach = float(np.linalg.norm(G - H[0], axis=-1).max()); base.append(float(np.linalg.norm(np.diff(H, axis=0), axis=1).sum()) / reach)
        q_ = max(2, len(G) // 3); a0, a1 = G[q_, 0] - G[0, 0], G[q_, -1] - G[0, -1]; spread.append(   # the rays' directions off their heads (a sickle's long rays bow round to its tip)
            float(np.degrees(np.arccos(np.clip(a0 @ a1 / (np.linalg.norm(a0) * np.linalg.norm(a1)), -1, 1)))))
        ch = H[-1] - H[0]; cl = float(np.linalg.norm(ch)); w = H - H[0]; w = w - np.outer(w @ ch / cl ** 2, ch)
        ei = (G[min(2, len(G) - 1)] - H).mean(0); ei -= (ei @ ch) / cl ** 2 * ch; ei /= np.linalg.norm(ei) + 1e-15   # in the fin's surface, off the chord toward the blade
        bow.append(float(np.abs(w @ ei).max()) / cl)                  # in that surface only: a straight row laid round a round flank is no bow
        A, B, Mm = G[-1, 0:-1:2], G[-1, 2::2], G[-1, 1::2]; mid = 0.5 * (A + B); gap = np.linalg.norm(B - A, axis=1)
        ab = (B - A) / gap[:, None]; rr = 0.5 * ((G[-1, 0:-1:2] - G[-2, 0:-1:2]) + (G[-1, 2::2] - G[-2, 2::2]))   # in the fin's own surface at the margin
        nl = np.cross(ab, rr); inw = np.cross(nl, ab); inw *= np.where(((G[-2, 1::2] - mid) * inw).sum(1) < 0, -1.0, 1.0)[:, None]
        inw /= np.linalg.norm(inw, axis=1, keepdims=True) + 1e-15
        rec_ = ((Mm - mid) * inw).sum(1) / gap; outside.append(float(rec_.min()))
        rn = rr / (np.linalg.norm(rr, axis=1, keepdims=True) + 1e-15); sn_ = np.linalg.norm(np.cross(ab, rn), axis=1)      # where the rays meet the margin square enough to show a notch
        meet = sn_ >= NOTCH_GRAZE[1]; notch.append(float(np.mean(rec_[meet] >= PR3_NOTCH_MIN)) if meet.any() else 1.0); graze.append(float(np.mean(~meet)))
        Rr = G[:, ::2]; d = np.diff(Rr, axis=0)[PAIR_BASE_ROWS:]; d /= np.linalg.norm(d, axis=-1, keepdims=True) + 1e-15
        if len(d) > 1:
            tr_ = np.degrees(np.arccos(np.clip((d[1:] * d[:-1]).sum(-1), -1, 1))); bend.append(float(tr_.max()))
            nb_ = np.pad(tr_, ((1, 1), (0, 0)), mode='edge'); turn.append(float((tr_ - 0.5 * (nb_[:-2] + nb_[2:])).max()))
        sp = np.linalg.norm(G[:, 2::2] - G[:, :-2:2], axis=-1); dep = np.linalg.norm(G[:, 1::2] - 0.5 * (G[:, 2::2] + G[:, :-2:2]), axis=-1)
        flatgap.append(float(dep[sp < RAY_ROOM[0]].max()) if (sp < RAY_ROOM[0]).any() else 0.0)
        if tubes is not None: ntube.append(int(tubes.get(k, 0)))
        else:
            Rm = (fins[k].get('R') or {}); uv = np.asarray(Rm.get('UV') or np.zeros((0, 2)), float); ntube.append(len(np.unique(np.round(uv[:, 0], 5))) if len(uv) else 0)
    R['PR1_columns'] = sorted(set(cols)); R['PR1_record_rays'] = nr
    if not base:
        R.update(PR1_pass=False, PR2_pass=False, PR3_pass=False, PR4_pass=False, PR5_pass=False, PR_note='not a ray fan: the card has no column per record ray'); return R
    R['PR1_base_over_reach'] = round(max(base), 3); R['PR1_spread_deg'] = round(min(spread), 1)
    R['PR1_pass'] = len(base) == len(keys) and max(base) <= PR1_BASE_MAX and min(spread) >= PR1_SPREAD_MIN
    R['PR2_bow_over_chord'] = [round(min(bow), 3), round(max(bow), 3)]; R['PR2_pass'] = PR2_BOW[0] <= min(bow) and max(bow) <= PR2_BOW[1]
    R['PR3_notched_share'] = round(min(notch), 3); R['PR3_grazing_share'] = round(max(graze), 3); R['PR3_most_outside'] = round(min(outside), 4); R['PR3_pass'] = min(notch) >= PR3_SHARE and min(outside) >= -0.01
    R['PR4_ray_kink_max_deg'] = round(max(turn), 1) if turn else None; R['PR4_ray_turn_max_deg'] = round(max(bend), 1) if bend else None
    R['PR4_pass'] = not turn or max(turn) <= PR4_TURN_MAX
    R['PR5_pleat_under_room_SL'] = round(max(flatgap), 6); R['PR5_tubes'] = max(ntube); R['PR5_pass'] = max(flatgap) <= PR5_TOL and max(ntube) <= PAIR_TUBES
    return R


def pectoral_pose_checks(C, V, form, rec, fins=None):
    """PB1-PB5, the pectoral fin at rest, measured in the picture's own frame (world, SL), on the fins as built:
    PB1 seen from the front the pectorals widen the silhouette by at most PB_WIDTH_MAX (max |z| with them over the body's);
    PB2 where the fin leaves its fleshy base (PB_EXIT) it stands PB_PLANE off the flank (angle between those cells' mean
    plane and the bare body's tangent plane under them);
    PB3 its tip (the point farthest from the root line's middle) stands PB_TIP off the skin (to its nearest point, form.foot);
    PB4 in the side view it is no taller than PB_TALL x the body's depth at its root;
    (a fin the record holds open, skeleton.pectoral.open, is spread and stands off: PB1, PB3 and PB4, which ask a folded one, are left out, and PB2 reads its blade's angle
    off the fish's side plane against the record's, PB_OPEN_TOL)
    PB5 fleshy base: every root row point is under the skin (form with its plates), the base band lies within PB_GAP of the
    skin, and the form carries a lobe under the fin's base (at least PB_LOBE_MIN x its step off the bare body there)."""
    from .fins import PAIR_BASE
    fins = C['fins'] if fins is None else fins; f = rec['fins'].get('pectoral')
    keys = [k for k in ('pectoral_L', 'pectoral_R') if k in fins]
    if not f or not keys: return {}
    R = {}; Vb = np.asarray(V, float); wb = float(np.abs(Vb[:, 2]).max())
    wf = max(float(np.abs(pectoral_grid(fins[k])[..., 2]).max()) for k in keys)
    R['PB1_front_width_ratio'] = round(max(wb, wf) / wb, 3); R['PB1_pass'] = R['PB1_front_width_ratio'] <= PB_WIDTH_MAX
    bw = f.get('base_w', PAIR_BASE); ang, tip, tall, gap, under, lobe = [], [], [], [], [], []
    for k in keys:
        G = pectoral_grid(fins[k]); sg = 1.0 if k.endswith('_L') else -1.0
        m0 = G[0].mean(0); ax = G[0, -1] - G[0, 0]; ax /= np.linalg.norm(ax) + 1e-15; W = G - G[0, 0]
        dist = np.linalg.norm(W - (W @ ax)[..., None] * ax, axis=-1); D = dist.max()
        n = np.cross(G[1:, 1:] - G[:-1, :-1], G[1:, :-1] - G[:-1, 1:]); a = np.linalg.norm(n, axis=-1); n = n / (a[..., None] + 1e-15)
        dc = 0.25 * (dist[1:, 1:] + dist[:-1, :-1] + dist[1:, :-1] + dist[:-1, 1:])
        inner = (dc >= bw * D) & (dc <= PB_EXIT * bw * D) & (a > 1e-12)       # where the fin leaves its fleshy base
        if not inner.any(): inner = (dc <= 0.5 * D) & (a > 1e-12)
        mn = (n[inner] * a[inner][:, None]).sum(0); mn /= np.linalg.norm(mn) + 1e-15
        # the bare flank's normal under those cells (their area-weighted middle): the fin's plane is read off the flank it stands on
        cc = 0.25 * (G[1:, 1:] + G[:-1, :-1] + G[1:, :-1] + G[:-1, 1:]); c0 = (cc[inner] * a[inner][:, None]).sum(0) / a[inner].sum()
        e = 1e-3; zf = lambda x, y: np.abs(form.z_on(np.clip(x, 1e-6, form.XEND - 1e-6), np.clip(y, form.BOT(np.clip(x, 1e-6, form.XEND)) + 1e-4, form.TOP(np.clip(x, 1e-6, form.XEND)) - 1e-4)))
        ns = np.array([-(zf(c0[0] + e, c0[1]) - zf(c0[0] - e, c0[1])) / (2 * e), -(zf(c0[0], c0[1] + e) - zf(c0[0], c0[1] - e)) / (2 * e), 1.0]) * np.array([1, 1, sg]); ns /= np.linalg.norm(ns)
        ang.append(float(np.degrees(np.arccos(np.clip(abs(mn @ ns), 0, 1)))))
        P = G.reshape(-1, 3); t_ = P[np.linalg.norm(P - m0, axis=1).argmax()]; tip.append(float(np.linalg.norm(t_ - form.foot(t_[None])[0])))   # true distance to the bare body (its nearest point)
        xm = float(np.clip(m0[0], 0, form.XEND)); tall.append(float(np.ptp(P[:, 1]) / (form.TOP(xm) - form.BOT(xm))))
        under.append(float(form.sd_full(G[0]).max()))
        base = G[(dist <= bw * D) & (np.arange(len(G))[:, None] > 0)]
        if len(base): gap.append(float(form.sd_full(base).max()))
        Bb = G[dist <= bw * D]; T = form.plates(np.c_[Bb[:, :2], np.abs(form.z_on(np.clip(Bb[:, 0], 0, form.XEND), Bb[:, 1]))])[0]; lobe.append(float(T.max()))
    R['PB2_plane_off_flank_deg'] = [round(min(ang), 1), round(max(ang), 1)]; R['PB2_pass'] = PB_PLANE[0] <= min(ang) and max(ang) <= PB_PLANE[1]
    R['PB3_tip_off_skin_pctSL'] = [round(min(tip) * 100, 2), round(max(tip) * 100, 2)]; R['PB3_pass'] = PB_TIP[0] <= min(tip) and max(tip) <= PB_TIP[1]
    R['PB4_height_over_depth'] = round(max(tall), 3); R['PB4_pass'] = max(tall) <= PB_TALL
    R['PB5_root_under_skin_max_pctSL'] = round(max(under) * 100, 3); R['PB5_base_gap_pctSL'] = round(max(gap) * 100, 3) if gap else None
    R['PB5_lobe_pctSL'] = round(min(lobe) * 100, 3)
    if f.get('open'):
        for k_ in ('PB1', 'PB3', 'PB4'): R.pop(k_ + '_pass')
        off = []
        for k in keys:
            G = pectoral_grid(fins[k]); h = len(G) // 2; n = np.cross(G[h + 1:, 1:] - G[h:-1, :-1], G[h + 1:, :-1] - G[h:-1, 1:]).sum((0, 1)); off.append(float(np.degrees(np.arccos(abs(n[2]) / np.linalg.norm(n)))))
        R['PB2_open_deg'] = [round(v, 1) for v in off]; R['PB2_pass'] = max(abs(v - f['open']) for v in off) <= PB_OPEN_TOL
    st = (getattr(form, 'LOBE', None) or {}).get('step', 0.0); R['PB5_lobe_step_pctSL'] = round(st * 100, 3)
    R['PB5_pass'] = max(under) < 0 and (not gap or max(gap) <= PB_GAP) and st > 0 and min(lobe) >= PB_LOBE_MIN * st
    return R


OP4_GROW_MAX = 0.02    # DEFAULT: most a cavity ring may stand taller or wider than the ring in front of it (share): the relaxation's play


def throat_taper(C, V):
    """OP4: the throat narrows from the mouth. From the first oval behind the rictus (cavity row mouth_lining_rows) to the
    pharynx's dome, each ring's half-height (about its own centre) and half-width are no larger than the ring's in front of it
    (within OP4_GROW_MAX): its wall faces the open mouth, where it is seen and lit. A ring that widens behind a waist is
    hidden from the mouth behind the waist's rim (export r8: a black cut-out in the open mouth with the rim as its edge)."""
    O = C['openings']; rows = [r for r in O['cavity_rows'][O.get('mouth_lining_rows', 3):] if len(r) > 2]
    if len(rows) < 2: return dict(OP4_pass=True, OP4_grow_max=0.0)
    hh = np.array([np.ptp(V[r, 1]) / 2 for r in rows]); hw = np.array([np.abs(V[r, 2]).max() for r in rows])
    g = np.maximum(hh[1:] / np.maximum(hh[:-1], 1e-9), hw[1:] / np.maximum(hw[:-1], 1e-9)) - 1
    return dict(OP4_grow_max=round(float(g.max()), 3), OP4_grow_at_ring=int(np.argmax(g)) + 1, OP4_pass=float(g.max()) <= OP4_GROW_MAX)


OP5_TOL = 0.5     # DEFAULT: share of gill.FLOOR_DEG a hole vertex must keep from the floor midline. Measured along the ring's
                  # perimeter, not as an angle about its centre: a compressed fish's pharynx is a tall narrow slot, where 40 deg of
                  # perimeter is under 20 deg about the centre (batfish). The septum fault sits at 0-10 deg.


def pharynx_floor(C, V):
    """OP5: the pharynx floor is whole. Each gill passage's last row is its hole in the cavity wall; every vertex of it lies at
    least OP5_TOL x gill.FLOOR_DEG of its own cavity ring's perimeter (straight-line distance to the floor midline vertex,
    x 360 / perimeter) from the floor midline. Holes run down to the floor left a thin septum on the midline whose walls, seen
    edge-on through the open mouth, were two hard black tabs at the back of the throat (export r8, trevally)."""
    from .cage.gill import FLOOR_DEG
    O = C['openings']; rows = O.get('gill_rows') or []
    if not rows: return dict(OP5_pass=True, OP5_floor_min_deg=None)
    ring_of = {v: k for k, r in enumerate(O['cavity_rows']) for v in r}
    worst = 180.0
    for side in rows:
        for v in side[-1]:
            k = ring_of.get(v)
            if k is None: continue
            P = V[O['cavity_rows'][k]]; c = P.mean(0)
            per = float(np.linalg.norm(np.roll(P, -1, 0) - P, axis=1).sum())
            low = P[P[:, 1] < c[1]]; m = low[np.argmin(np.abs(low[:, 2]))] if len(low) else P[np.argmin(P[:, 1])]
            worst = min(worst, float(np.linalg.norm(V[v] - m)) / per * 360.0)
    return dict(OP5_floor_min_deg=round(worst, 1), OP5_pass=worst >= OP5_TOL * FLOOR_DEG)


EA3_RISE_MAX = 0.03    # DEFAULT (x eye radius): most the swelling round the eye may stand, going out along a spoke, over its height at the rim
                       # (over the loft where the rim lies in the furrow). The plane carried over the whole run: 0.061 on the trevally


def orbit_brow(form, n_spokes=72, n_steps=41):
    """EA3: the swelling round the eye stands highest at the rim. Along spokes from the rim out to the swelling's longest run,
    its height over the record's loft (form.z_on with and without the orbit) never rises more than EA3_RISE_MAX eye radii past
    its height at the rim (or past zero, where the rim lies in the furrow). Spokes outside the side outline are left out. The
    soft tissue roll on the orbit's margin (form.ORBIT_TISSUE) is no part of the swelling: it is measured by EY7."""
    O = getattr(form, '_orb', None)
    if O is None or O.get('D') is None: return dict(EA3_pass=True, EA3_brow_rise_R=0.0)
    er = form.er; ph = np.linspace(0, 2 * np.pi, n_spokes, endpoint=False); rr = 1 + np.linspace(0, 1, n_steps) * float(O['L'].max())
    PH, RR = np.meshgrid(ph, rr); qx = form.ex + RR * er * np.cos(PH); qy = form.eyy + RR * er * np.sin(PH)
    ok = (qy < form.TOP(qx)) & (qy > form.BOT(qx)) & (qx > 0) & (qx < form.XEND)
    roll = O.get('roll', 0.0)                              # the soft tissue roll on the orbit's margin is a rise by design (EY7): set aside here
    try: O['roll'] = 0.0; z1 = form.z_on(qx.ravel(), qy.ravel()).reshape(qx.shape)
    finally: O['roll'] = roll
    try: form._orb = None; z0 = form.z_on(qx.ravel(), qy.ravel()).reshape(qx.shape)
    finally: form._orb = O
    h = np.where(ok, (z1 - z0) / er, -np.inf); rise = np.where(ok[0], h.max(0) - np.maximum(h[0], 0), 0.0)
    return dict(EA3_brow_rise_R=round(float(rise.max()), 3), EA3_brow_at_deg=round(float(np.degrees(ph[int(np.argmax(rise))])), 1),
                EA3_pass=float(rise.max()) <= EA3_RISE_MAX)


EY7_OFF_MAX = 0.0002   # DEFAULT (SL): a loop of the eye patch lies this near the form (the snap leaves 1e-6; a plate's gap is sunk 0.25 % SL)
EY7_ROLL = (0.03, 0.06)  # DEFAULT (x eye radius): the tissue roll's height on the orbit's margin where it stands tallest round the eye (it
                       # runs out at the upper jaw and under the roof's edge: barracuda's median round the eye is 0.026): form.ORBIT_TISSUE
                       # (0.05) as built. A head whose loft carries less (form.roll_room: a thin deep head with a high eye) has the
                       # roll its room allows, within EY7_ROOM_TOL, and no more
EY7_ROOM_TOL = 0.1     # DEFAULT: the roll stands within this share of the room the loft's rays leave it, where that is under EY7_ROLL
EY7_RIM_MAX = 0.002    # DEFAULT (x eye radius): the roll's height at the eye's rim: nothing (the skin leaves the eye's plane with the plane's slope)
EY7_PROUD = 0.7        # DEFAULT: the roll stands at most this share of the cornea's own height over its rim: the eye stands proud of the
                       # tissue round it (0.34 under the full window, 0.147; 0.63 under the lowest window on the board, 0.079). The old
                       # collar (0.15 eye radii) stood level with the flat window's apex (0.15): the eye in a crater
EY7_SLOPE_MAX = 0.6    # DEFAULT (rise over run): the roll is soft: no steeper than this anywhere (a sine roll 0.05 high and 0.44 wide: 0.36;
                       # a plate's bevel or a gap's wall: 1.7 and more, "a washer")


def eye_surround_checks(C, V, form):
    """EY7: the eye's surround is the form's own, and it is soft tissue.
    Cage: every loop of an eye patch between its border and the rim lies on the form (EY7_off_form_pctSL), none of its vertices
    is sunk (C['sink']) and none of its edges is shaded sharp (C['sharp']): a ring that is the cage's own (a plate's margin with
    a gap sunk behind it) is a form the bake does not know, and the bake then has to be kept off every face that touches it
    (0.7.0's first head round: a flat, darker patch of skin round the eye, and "a faceted bezel ring"). The patch's border is
    the head's too: a plate's margin may lie on it (a preopercle close behind a large eye).
    Form: the tissue roll on the orbit's margin (form.ORBIT_TISSUE) is there (EY7_roll_R, where it stands tallest round the eye),
    no taller than the loft's rays carry it (EY7_roll_room_R: form.roll_room, a thin deep head carries less), is nothing at the
    rim, is soft (EY7_roll_slope) and stands well under the cornea's height (EY7_roll_x_cornea)."""
    sharp = set(frozenset(e) for e in C.get('sharp', [])); sink = set(C.get('sink', [])); off = 0.0; n_sharp = n_sunk = 0
    lipped = bool(C.get('openings', {}).get('lip_rows'))
    for R_ in C.get('openings', {}).get('eye_rings', []):
        loops = R_[1:-2]; vs = [v for r in loops for v in r]            # the patch's own loops between its border and the rim
        if vs: off = max(off, float(np.abs(form.sd_full(V[vs], cleft=False, lips=lipped)).max()))
        n_sunk += len(sink & set(v for r in R_[1:-1] for v in r))                                    # the patch's loops and the rim
        for r in loops: n_sharp += sum(frozenset((a, b)) in sharp for a, b in zip(r, r[1:] + r[:1]))   # along a loop
        for a, b in zip(R_[:-2], R_[1:-1]): n_sharp += sum(frozenset((u, w)) in sharp for u, w in zip(a, b))    # and along a spoke, border to rim
    R = dict(EY7_off_form_pctSL=round(off * 100, 4), EY7_sunk_vertices=n_sunk, EY7_sharp_edges=n_sharp)
    O = getattr(form, '_orb', None); er = form.er; ok = off <= EY7_OFF_MAX and n_sunk == 0 and n_sharp == 0
    if O is not None and O.get('D') is not None:
        m = form.orbit_margin(); ph = np.linspace(0, 2 * np.pi, 72, endpoint=False); rr = 1 + np.linspace(0, 1, 81) * 2.2 * (m - 1)
        PH, RR = np.meshgrid(ph, rr); qx = form.ex + RR * er * np.cos(PH); qy = form.eyy + RR * er * np.sin(PH)
        inside = (qy < form.TOP(qx)) & (qy > form.BOT(qx)) & (qx > 0) & (qx < form.XEND); inside = inside.all(0)
        z1 = form.z_on(qx.ravel(), qy.ravel()).reshape(qx.shape); roll = O.get('roll', 0.0)
        try: O['roll'] = 0.0; z0 = form.z_on(qx.ravel(), qy.ravel()).reshape(qx.shape)
        finally: O['roll'] = roll
        h = (z1 - z0) / er; k = int(np.argmin(np.abs(rr - m)))
        if inside.any():
            hm = float(h[k][inside].max()); med = float(np.median(h[k][inside])); rim = float(np.abs(h[0][inside]).max())
            slope = float(np.abs(np.diff(h[:, inside], axis=0)).max() / (rr[1] - rr[0]))
        else: hm, med, rim, slope = 0.0, 0.0, 0.0, 0.0
        room = float(form.roll_room()) / er; lo, hi = min(EY7_ROLL[0], (1 - EY7_ROOM_TOL) * room), min(EY7_ROLL[1], (1 + EY7_ROOM_TOL) * room)
        sag = min((e['optics']['cornea_sag_R'] for e in C.get('eyes', []) if e.get('optics')), default=None)
        R.update(EY7_roll_R=round(hm, 4), EY7_roll_median_R=round(med, 4), EY7_roll_room_R=round(min(room, 9.999), 4), EY7_roll_at_R=round(float(m), 3),
                 EY7_roll_rim_R=round(rim, 4), EY7_roll_slope=round(slope, 2), EY7_roll_x_cornea=round(hm / sag, 2) if sag else None)
        ok = ok and (not inside.any() or (lo <= hm <= hi and rim <= EY7_RIM_MAX and slope <= EY7_SLOPE_MAX
                                          and (sag is None or hm <= EY7_PROUD * sag)))
    R['EY7_pass'] = bool(ok)
    return R


P4_WALL_VERTS = 3       # DEFAULT: a skin face with this many corners on a plate wall (cage.json walls) is the wall's face, not the form's


def cage_checks(C, V, form, rec):
    R = {}; faces, tags = C['faces'], C['ftag']
    skin = [k for k, t in enumerate(tags) if t in SKIN_TAGS]
    q = [f for f in faces if len(f) == 4]; R['P2_quad_share'] = round(len(q) / len(faces), 3)
    Amin = np.array([min(angles(V, f)) for f in q]); R['P2_worst_corner_p1_deg'] = round(float(np.percentile(Amin, 1)), 1)
    edges = Counter()
    for f in faces:
        for i in range(len(f)): edges[tuple(sorted((f[i], f[(i + 1) % len(f)])))] += 1
    val = np.zeros(len(V), int)
    for a, b in edges: val[a] += 1; val[b] += 1
    R['P2_poles'] = int(np.sum((val != 4) & (val > 0))); R['P2_max_pole_valence'] = int(val.max())
    R['P2_pass'] = R['P2_quad_share'] >= 0.95 and R['P2_worst_corner_p1_deg'] >= 20
    border = [e for e, n in edges.items() if n == 1]; nonman = [e for e, n in edges.items() if n > 2]
    eyev = set(v for f, t in zip(faces, tags) if t == 'eye' for v in f)
    R['P3_border_edges'] = len(border); R['P3_nonmanifold_edges'] = len(nonman)
    R['P3_border_outside_eye_openings'] = int(sum(1 for a, b in border if not (a in eyev and b in eyev)))
    R['P3_pass'] = len(nonman) == 0 and R['P3_border_outside_eye_openings'] == 0
    rng = np.random.default_rng(0); pts = []; wl = set(C.get('walls') or [])
    # (a face standing in a wall, P4_WALL_VERTS of its corners on it, is the cage's own shape by design: an open plate edge or the
    # gill slit's lip moved back off the form, plates.edge / open_slit. Counted, the damsel's slit walls took p95 0.49 -> 0.53 % SL)
    for k in skin:
        if len(wl.intersection(faces[k])) >= P4_WALL_VERTS: continue
        P = V[faces[k]]
        for w in rng.dirichlet(np.ones(len(faces[k])), 6): pts.append(w @ P)
    d = np.abs(form.sd_full(np.array(pts)))
    R['P4_skin_to_form_p95_pctSL'] = round(float(np.percentile(d, 95)) * 100, 2); R['P4_max_pctSL'] = round(float(d.max()) * 100, 2)
    R['P4_pass'] = R['P4_skin_to_form_p95_pctSL'] <= 0.5 and R['P4_max_pctSL'] <= 2.0
    cr = lambda a, b: a[0] * b[1] - a[1] * b[0]; ratio = []; flips = 0
    for k in skin:
        f, u, t = faces[k], np.array(C['uv'][k]), tags[k]; P = V[f]
        a3 = sum(np.linalg.norm(np.cross(P[i] - P[0], P[i + 1] - P[0])) for i in range(1, len(f) - 1)) / 2
        a2 = sum(abs(cr(u[i] - u[0], u[i + 1] - u[0])) for i in range(1, len(f) - 1)) / 2
        # stretch against the intended density: the head is meant to carry uv.FACE_TEXELS times the trunk's texels per area (uv.area_weight)
        if a3 > 1e-12: ratio.append((a2 / a3 / float(area_weight(P[:, 0].mean(), rec['gill_u'])), a3, float(t != 'eye')))
        s_ = 1 if V[f, 2].mean() >= 0 else -1
        for tri in ([(0, 1, 2)] + ([(0, 2, 3)] if len(f) == 4 else [])):
            a, b, c_ = u[list(tri)]
            if cr(b - a, c_ - a) * s_ <= 0: flips += 1; break
    r = np.array(ratio); r[:, 0] /= np.median(r[:, 0]); ok = (r[:, 0] > 0.8) & (r[:, 0] < 1.25)
    R['P5_stretch_ok_area'] = round(float((ok * r[:, 1]).sum() / r[:, 1].sum()), 3)
    bm = r[:, 2] > 0.5; R['P5_stretch_ok_area_without_eye_patch'] = round(float((ok * r[:, 1])[bm].sum() / r[:, 1][bm].sum()), 3)
    R['P5_uv_folded_faces'] = flips; R['P5_uv_md5'] = hashlib.md5(json.dumps(C['uv']).encode()).hexdigest()[:10]
    R['P5_uv_overlap_texels'] = uv_overlap(C); R['P5_uv_relaxed'] = all(v.get('relaxed') for v in C.get('uv_relax', {}).values())
    R['P5_pass'] = R['P5_stretch_ok_area'] >= 0.95 and flips == 0 and R['P5_uv_overlap_texels'] <= UV_OVERLAP_MAX
    exp = expected_parts(rec); got = dict(eyes=C['parts']['eyes'], fins=sorted(C['parts']['fins']))
    R['IC1_missing'] = sorted(set(exp['fins']) - set(got['fins'])) + (['eye'] * (exp['eyes'] - got['eyes']))
    R['IC1_input_faults'] = C.get('input_faults', []); R['IC1_defaults_used'] = C.get('defaults_used', [])
    R['IC1_pass'] = not R['IC1_missing'] and not R['IC1_input_faults']
    er = rec['eye']['d'] / 2; built = np.mean([e.get('r_side', e['r']) for e in C['eyes']])
    R['EY1_eye_radius_ratio'] = round(float(built / er), 3); R['EY1_pass'] = abs(built / er - 1) <= 0.05
    R.update(eye_aim_checks(C, V, form, rec)); R.update(eyeball_checks(C)); R.update(eye_seat_checks(C, V)); R.update(orbit_brow(form)); R.update(eye_surround_checks(C, V, form))
    tp = topology(C); ps = passages(C)
    R['OP1_topology'] = tp; R['OP1_lips_reach_each_gill'] = ps
    R['OP1_pass'] = tp['genus'] == 2 and tp['border_loops'] == 2 and tp['nonmanifold'] == 0 and tp['winding_faults'] == 0 and len(ps) == 2 and all(ps)
    skinv = set(v for k in skin for v in faces[k])
    deep = sorted(set(v for f, t in zip(faces, tags) if t in INNER_TAGS for v in f) - skinv)
    sd = form.sd_body(V[deep]) if deep else np.array([-1.0])
    R['OP2_interior_sd_max_pctSL'] = round(float(sd.max()) * 100, 3); R['OP2_outside'] = int((sd > -0.001).sum())
    R['OP2_pass'] = R['OP2_outside'] == 0
    by, dmax = folds(C, V)
    R['OP3_folds_by_region'] = by; R['OP3_folds'] = int(sum(by.values())); R['OP3_designed_crease_max_deg'] = round(dmax)
    R['OP3_pass'] = R['OP3_folds'] == 0
    R.update(throat_taper(C, V)); R.update(tongue_check(C, V)); R.update(teeth_check(C, V, form, rec)); R.update(pharynx_floor(C, V)); R.update(lip_meet(C, V))
    R.update(plate_rows_check(C, V, form)); R.update(plate_stand(form)); R.update(lip_rows_check(C, V, form)); R.update(lip_face(form)); R.update(tail_close_check(C, V)); R.update(nostril_check(C, V, form, rec))
    R.update(open_margin_check(C, V, form)); R.update(limb_check(C, V, form)); R.update(preop_limbs_check(C, V, form)); R.update(tail_join_check(C, V, form)); R.update(head_join_check(C, V, form, rec)); R.update(gill_skin_check(C, V, form, rec)); R.update(maxilla_reach(form, rec))
    R.update(form_fair(form)); R.update(crown_groove(form)); R.update(plate_fair(form)); R.update(snout_fair(form)); R.update(jaw_width_check(form)); R.update(jaw_round_check(form)); R.update(paired_fin_checks(paired_sheets(C, rec), form)); R.update(fin_fold_check(C)); R.update(fin_ray_check(C)); R.update(paired_face_check(C))
    R.update(pectoral_pose_checks(C, V, form, rec)); R.update(pectoral_ray_checks(C, form, rec))
    R.update(face_jaw_check(C, V, form))
    return R


def pose_checks(C, V, rec, jaw_w=None, sweep=True):
    """GP0 no crossing faces at rest; GP1 gape to the record's real gape and GF1 gill flare 0-20 deg add no crossings or flipped faces and
    leave the eye rims in place, and the lip tips part by the gape (GP1_opening_share); GP2 at the real gape (jaw + throat bar) no skin
    vertex rides up (the open-mouth balloon: a notch behind the dropped chin); GP3 the open throat's underside outline has no hump or notch
    the rest outline lacks (pose.NOTCH_MAX); SR1 stylized range: gape, flare, C-bend, S-wave, arch and all at once each stay
    clean up to the species' own target x 1.3 (record gape, muscle strain limit for the body), poses it cannot make skipped (pose.py);
    UJ1 the upper jaw's linkage (pose_head.py) brings the upper lip forward and down with the premaxilla at the real gape;
    MX1 at the real gape, the maxilla of the exported rig (its own linkage about jaw.maxKnob) adds no skin crossing and flips no skin
    face over the open mouth alone: its rear end swings down over the lower jaw with the corner's skin, not through it (pose.maxilla_weights)."""
    from .pose import stress, range_sweep, maxilla_swing
    S = stress(C, V, rec, jaw_w=jaw_w)
    R = {'GP0_rest_crossings': S['rest_crossings'], 'GP0_pass': S['GP0_pass'], 'GP1_gape': S['gape'], 'GP1_opening_share': S['opening_share'], 'GP1_pass': S['GP1_pass'],
         'GF1_flare': S['flare'], 'GF1_pass': S['GF1_pass'], 'GP2_throat_rise_pctSL': S['throat_rise_pctSL'], 'GP2_pass': S['GP2_pass'],
         'GP3_notch_pctSL': S['GP3_notch_pctSL'], 'GP3_at_x': S['GP3_at_x'], 'GP3_pass': S['GP3_pass']}
    from .pose_head import protrusion_check
    R.update(protrusion_check(C, V, rec))                           # UJ1: the upper jaw's linkage delivers the protrusion (EXP-HEAD-1)
    MS = maxilla_swing(C, V, rec, jaw_w=jaw_w)
    R.update({'MX1_applicable': MS['applicable'], 'MX1_pass': MS['MX1_pass']})
    if MS['applicable']: R.update({'MX1_turn_deg': MS['deg'], 'MX1_gape_deg': MS['gape_deg'], 'MX1_new_crossings': MS['new_crossings'], 'MX1_flipped': MS['flipped']})
    if sweep:
        R['SR1_range'] = range_sweep(C, V, rec, jaw_w=jaw_w)
        R['SR1_safe'] = {k: v.get('safe') for k, v in R['SR1_range'].items()}
        R['SR1_short'] = sorted(k for k, v in R['SR1_range'].items() if 'skipped' not in v and v['safe'] < v['target'])
        R['SR1_pass'] = not R['SR1_short']
    return R


BONES_MAX = 44         # DEFAULT (P7): 30 + up to 14 ray bones in the back and belly fins (rig.median_bones, one per spine bone under soft rays). The 30: 10 spine + jaw + throat bar (hyoid) + maxilla + premaxilla + rictus + 2 covers + 2 cover fans + 2 x 2 paired-fin
                       # bones + 3 caudal. Was 24 before the throat bar, 25 before the upper jaw, 27 before the covers' fans, 29 before the rictus (EXP-HEAD-1). Godot
                       # skins any bone count; the draw cost is per vertex (4 weights)
P6_BACK_MAX = 1e-4      # DEFAULT: share of skin texels that may face into the skin (single rays at the tail pole); a face baked
                        # from the wrong side is hundreds of texels
P6_Z_P1_MIN = 0.8       # DEFAULT: 1st percentile of the tangent normal's z. Below it more than 1 % of the skin is tilted over 37 deg
                        # from the cage's own shading: the map is carrying shape the cage should (dark rims, export r5: 0.60; r3: 0.83)
P6_SPECKS_MAX = 2       # DEFAULT: isolated texels left after the bake's own speck repair (export r3: 1, r5: 13)
P6_SIDE_DEG, P6_SIDE_MAX = 25.0, 0.02   # DEFAULT: twin texels of the two sides may differ by more than 25 deg (the speck
                                        # limit) on at most 2 % of them (edges that fall on different texel rows)


P6_RELIEF_MIN = 0.10    # DEFAULT: a third of the body is expected to show tilt where at least this share of it has fine relief
                        # (scales) in the height map. Smooth naked skin on a fair loft that the cage follows bakes flat, and should:
                        # the pufferfish trunk showed 53 % tilt only while its traced tables were rippled (6 % once faired)


def p6(N, Mk, H=None):
    """the normal map carries the form: every third of the body that has fine relief (all of them when no height map H is
    given) has >= 10 % of texels tilted > 3 deg, at least one third does (a flat map is a failed bake), the map is not
    inverted and not carrying the cage's shape (1st percentile of z >= P6_Z_P1_MIN), at most P6_SPECKS_MAX isolated specks remain
    (> 25 deg from all 8 neighbours), no texel faces into the skin, and the two sides
    carry the same map. The left island lies in the upper half of the texture and the right island at the same place in
    the lower half (uv.py), so a texel and the one half a texture below it are twins on a body that is the same on both
    sides (every body the maker builds so far). A bake fault is never the same on both sides: the interior faces baked
    over the skin maps (0.3.0) made backwards patches on the cheek and throat of one side and the tail root of the other."""
    if Mk.shape != N.shape[:2]: Mk = np.asarray(Image.fromarray(Mk.astype(np.uint8) * 255).resize(N.shape[:2][::-1])) > 127
    Nn = N / (np.linalg.norm(N, axis=-1, keepdims=True) + 1e-9)
    tilt = Nn[..., 2] < np.cos(np.radians(3)); cols = np.where(Mk.any(0))[0]; a, b = cols.min(), cols.max()
    third = lambda A, k: A[:, a + k * (b - a) // 3: a + (k + 1) * (b - a) // 3][Mk[:, a + k * (b - a) // 3: a + (k + 1) * (b - a) // 3]]
    thirds = [float(third(tilt, k).mean()) for k in range(3)]
    if H is not None and H.shape != N.shape[:2]: H = np.asarray(Image.fromarray(H.astype(np.float32)).resize(N.shape[:2][::-1]))
    relief = [True] * 3 if H is None else [bool(float((third(H, k) > 0.05).mean()) >= P6_RELIEF_MIN) for k in range(3)]
    best = np.full(Nn.shape[:2], -1.0)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            if dy or dx: best = np.maximum(best, (Nn * np.roll(np.roll(Nn, dy, 0), dx, 1)).sum(-1))
    specks = int((best < np.cos(np.radians(25)))[Mk].sum())
    zp1 = float(np.percentile(Nn[..., 2][Mk], 1)); back = int((Nn[..., 2][Mk] < 0).sum())
    h = N.shape[0] // 2; both = Mk[:h] & Mk[h:2 * h]; dot = (Nn[:h] * Nn[h:2 * h]).sum(-1)
    side = float((dot[both] < np.cos(np.radians(P6_SIDE_DEG))).mean()) if both.any() else 1.0
    twins = float(both.sum() / max(Mk.sum() / 2, 1))          # share of skin texels that have a twin: the islands are packed as twins
    return dict(P6_tilted_share_head_trunk_tail=[round(t, 3) for t in thirds], P6_specks=specks, P6_normal_z_p1=round(zp1, 3),
                P6_backward_texels=back, P6_sides_differ_share=round(side, 4), P6_twin_texel_share=round(twins, 3), P6_thirds_with_relief=relief,
                P6_pass=min(t for t, r in zip(thirds + [max(thirds)], relief + [True]) if r) >= 0.10 and specks <= P6_SPECKS_MAX and zp1 >= P6_Z_P1_MIN and back <= P6_BACK_MAX * Mk.sum() and side <= P6_SIDE_MAX and twins >= 0.95)


P6_RIM_Z_MED_MIN = 0.985    # DEFAULT: the middle texel of the skin faces at a rim tilts at most 10 deg. Baked right: 4.4-6.8 deg (trevally, grouper,
                            # pufferfish, blenny, needlefish at 1024-2048 px, the proof record at 256); lips shaded with the lining: 15.2 deg
                            # (head round 2: 11.5 deg over the lips' rows; 10.3 deg with the plates' walls, flat by design, left out)
P6_WALL_Z_P10_MIN = 0.9     # DEFAULT: on the skin faces of a plate's wall (cage.json walls, cage/plates.edge) 90 % of the texels tilt less than 26 deg: the
                            # cage carries the edge and the map does not carry it again. Baked over the wall from the form's bevel: 0.79-0.83 (snapper,
                            # trevally, grouper, damsel at 1024 px); the same faces on main d6a2e5a, the bevel row on the bevel's top: 0.94-0.95


P6_ROLL_Z_P10_MIN = 0.9     # DEFAULT: on the lip's roll into the mouth (skin faces on the cavity lining's rim) 90 % of the texels tilt less than 26 deg:
                            # the roll is the cage's (its rim loop is the lining's, not snapped). Baked from the form it lay up to 0.5 % SL inside:
                            # 20-40 deg off the face (grouper, snapper, damsel 1024 px; P6 rim median 0.95-0.965 over the lips), the lighter upper
                            # lip band and the lower lip's glare of export PR #277's Godot read


def rim_lean(C, V, VN, N):
    """P6, at the rims: the median tangent-normal z over the texels of skin faces that share a vertex with a lining (lips,
    gill slit lips; a plate wall's faces, flat by design, left out), and the same for the skin faces round each eye rim (P6_eye_rim_z_median; the orbit linings themselves are
    flat by design). Rim vertices shaded with the lining lean into the opening and the bake writes the opposite lean over all
    of every such face. The map-wide 1st percentile caught that only while plate walls used up most of its 1 %: with the walls
    gone the planted fault sat at 0.801 against the 0.8 gate on the proof record. N: the normal map as saved (row 0 at the top)."""
    from .maps import raster
    sk = [k for k, t in enumerate(C['ftag']) if t in SKIN_TAGS]; iv = set(v for f, t in zip(C['faces'], C['ftag']) if t in INNER_TAGS for v in f)
    er = C['openings'].get('eye_rings', []); tuck = set(v for rings in er for v in rings[-1]); erim = set(v for rings in er for v in rings[-2])
    F = raster([C['faces'][k] for k in sk], [np.array(C['uv'][k]) for k in sk], V, VN, N.shape[0])[3][::-1]
    lining = lambda k: C['ftag'][k] == 'eye' and bool(tuck & set(C['faces'][k]))
    zmed = lambda m: float(np.median(N[..., 2][m] / (np.linalg.norm(N[m][:, :3], axis=1) + 1e-9)))
    wl = set(C.get('walls') or [])
    # (a wall's faces keep a flat tangent normal by design, as the orbit linings do: the gill cover's ends meet the slit's lips, beryx
    # 32 of 104 rim faces; counted, their flat texels hid the lean of the rest)
    # (and so does the lip's roll into the mouth, the skin faces on the cavity lining's rim: export_glb, P6_roll below)
    cv = set(v for f, t in zip(C['faces'], C['ftag']) if t == 'cavity' for v in f)
    roll_ = lambda k: bool(cv & set(C['faces'][k]))
    rim = np.isin(F, [i for i, k in enumerate(sk) if iv & set(C['faces'][k]) and not lining(k) and not wl & set(C['faces'][k]) and not roll_(k)])
    eye = np.isin(F, [i for i, k in enumerate(sk) if erim & set(C['faces'][k]) and not lining(k)])
    R = dict(P6_eye_rim_texels=int(eye.sum()), P6_eye_rim_z_median=round(zmed(eye), 3) if eye.any() else None)
    R['P6_eye_rim_pass'] = bool(not er or (eye.any() and R['P6_eye_rim_z_median'] >= P6_RIM_Z_MED_MIN))
    # the walls under the plates' edges (P6_WALL_Z_P10_MIN): the cage stands them up, the map keeps flat over their faces
    # (the gill slit's body lip, moved back off the form by plates.open_slit, is flat too and measured on its own: counted with the
    # walls its near-level faces held the walls' 10th percentile over the gate with the form's bevel baked back, beryx 0.912)
    lipv = set(v for r in C.get('plate_rows') or [] for v in (r.get('lip') or []) if v >= 0)
    zq = lambda m: float(np.quantile(N[..., 2][m] / (np.linalg.norm(N[m][:, :3], axis=1) + 1e-9), 0.1))
    wall = np.isin(F, [i for i, k in enumerate(sk) if (wl - lipv) & set(C['faces'][k]) and not lipv & set(C['faces'][k])]) if wl else np.zeros(F.shape, bool)
    slip = np.isin(F, [i for i, k in enumerate(sk) if lipv & set(C['faces'][k])]) if lipv else np.zeros(F.shape, bool)
    zs = [zq(m) for m in (wall, slip) if m.any()]
    R.update(P6_wall_texels=int(wall.sum() + slip.sum()), P6_wall_z_p10=round(min(zs), 3) if zs else None,
             P6_slit_lip_z_p10=round(zq(slip), 3) if slip.any() else None)
    R['P6_wall_pass'] = bool(not wall.any() or R['P6_wall_z_p10'] >= P6_WALL_Z_P10_MIN)
    # the lip's roll (P6_ROLL_Z_P10_MIN): its rim loop is the lining's, not snapped, so the roll lies inside the form and is the cage's
    roll = np.isin(F, [i for i, k in enumerate(sk) if roll_(k) and not lining(k)]) if cv else np.zeros(F.shape, bool)
    zr = N[..., 2][roll] / (np.linalg.norm(N[roll][:, :3], axis=1) + 1e-9)
    R.update(P6_roll_texels=int(roll.sum()), P6_roll_z_p10=round(float(np.quantile(zr, 0.1)), 3) if roll.any() else None)
    R['P6_roll_pass'] = bool(not roll.any() or R['P6_roll_z_p10'] >= P6_ROLL_Z_P10_MIN)
    if not rim.any(): return dict(R, P6_rim_texels=0, P6_rim_z_median=None, P6_rim_pass=False)
    med = zmed(rim)
    return dict(R, P6_rim_texels=int(rim.sum()), P6_rim_z_median=round(med, 3), P6_rim_pass=med >= P6_RIM_Z_MED_MIN and R['P6_eye_rim_pass'])


EY8_DEV_MAX = (3.0, 8.0)    # DEFAULT (deg): round the eye the lit normal lies this near the form's: the middle texel, and 9 in 10. Baked right:
                            # 0.6 and 2.0 (trevally at 1024 px; the head round it 0.3 and 1.4). Kept out of the bake: 1.6 and 34
EY8_DEV_OVER = 1.6          # DEFAULT: ... or within this many times the same measure on the head round the patch, where that is more
                            # (fine relief tilts both alike: a head in scales)
EY8_AO_MIN = 0.8            # DEFAULT: the darker quarter of the surround's occlusion against the head's: a patch kept out of the bake and shaded
                            # as a gap stood at 0.55 (blender/export_glb.py SINK_AO)
EY8_REACH = 1.5             # DEFAULT (x eye radius): "the head round it" is the body's skin this far outside the eye patch's widest point


P6_LIP_N_MAX_DEG = 10.0    # DEFAULT: at a vertex the skin shares with a lining (lips, gill slits) the GLB's skin normal is within this of the skin
                           # faces' own (95th percentile). Shaded with the lining: 48-66 deg (beryx, planted); right: 2.4 deg at the 95th


def lip_normals(C, V, GP, GN):
    """P6_lip_normal: the skin's shading stops at the rims. At every vertex the skin shares with a cavity or gill lining, the normal
    the GLB's skin is drawn with (GP, GN: its positions in the cage's units and normals) is within P6_LIP_N_MAX_DEG (95th percentile)
    of the normal of the skin faces round it alone. (The map no longer shows the lean: the lip's roll and the slit's moved lip keep a
    flat tangent normal, so a lip normal averaged into the lining is lit as it stands, turned up to 66 deg into the opening.)"""
    from scipy.spatial import cKDTree
    faces, tags = C['faces'], C['ftag']
    sv = set(v for f, t in zip(faces, tags) if t in SKIN_TAGS for v in f); iv = set(v for f, t in zip(faces, tags) if t in INNER_TAGS for v in f)
    rim = sorted(iv & sv)
    if not rim: return dict(P6_lip_normal_pass=True, P6_lip_normal_p95_deg=None)
    n = np.zeros_like(V)
    for f, t in zip(faces, tags):
        if t not in SKIN_TAGS: continue
        P = V[f]; c = np.cross(P[2] - P[0], P[3] - P[1]) if len(f) == 4 else np.cross(P[1] - P[0], P[2] - P[0])
        n[f] += c
    n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-18; tr = cKDTree(GP); GN = GN / (np.linalg.norm(GN, axis=1, keepdims=True) + 1e-18); ang = []
    for v in rim:
        ids = tr.query_ball_point(V[v], 1e-5)
        if ids: ang.append(float(np.degrees(np.arccos(np.clip(GN[ids] @ n[v], -1, 1))).min()))
    if not ang: return dict(P6_lip_normal_pass=False, P6_lip_normal_p95_deg=None, P6_lip_normal_note='no rim vertex found in the GLB')
    p95 = float(np.percentile(ang, 95))
    return dict(P6_lip_normal_p95_deg=round(p95, 1), P6_lip_normal_vertices=len(ang), P6_lip_normal_pass=p95 <= P6_LIP_N_MAX_DEG)


def glb_lip_normals(out):
    C = json.load(open(os.path.join(out, 'cage.json'))); V = np.load(os.path.join(out, 'cage.npz'))['V']; G = glb_surface(os.path.join(out, 'fish.glb'))
    if G is None: return dict(P6_lip_normal_pass=False, P6_lip_normal_note='no body surface in the GLB')
    sv = sorted(set(v for f, t in zip(C['faces'], C['ftag']) if t in SKIN_TAGS for v in f)); sc = float(np.ptp(G['P'][:, 0]) / np.ptp(V[sv][:, 0]))
    return lip_normals(C, V, G['P'] / sc, G['N'])


def glb_surface(path, material='body'):
    """the triangles a GLB draws with `material`, as the engine gets them: dict(P, N, T (xyz + handedness), UV, I)."""
    import struct
    from .glbpatch import read
    js, rest = read(path); n1 = struct.unpack('<I', rest[:4])[0]; binb = rest[8:8 + n1]
    CT = {5120: 'i1', 5121: 'u1', 5122: '<i2', 5123: '<u2', 5125: '<u4', 5126: '<f4'}; NC = dict(SCALAR=1, VEC2=2, VEC3=3, VEC4=4)

    def acc(i):
        a = js['accessors'][i]; v = js['bufferViews'][a['bufferView']]; n = NC[a['type']]; dt = np.dtype(CT[a['componentType']])
        off = v.get('byteOffset', 0) + a.get('byteOffset', 0); st = v.get('byteStride') or dt.itemsize * n
        raw = np.frombuffer(binb, np.uint8, count=(a['count'] - 1) * st + dt.itemsize * n, offset=off)
        idx = (np.arange(a['count'])[:, None] * st + np.arange(dt.itemsize * n)[None]).ravel()
        return raw[idx].view(dt).reshape(a['count'], n).astype(float if dt.kind == 'f' else int)
    mi = next((k for k, m in enumerate(js.get('materials', [])) if m.get('name') == material), None); out = dict(P=[], N=[], T=[], UV=[], I=[]); n0 = 0
    for me in js.get('meshes', []):
        for pr in me['primitives']:
            at = pr['attributes']
            if pr.get('material') != mi or not {'POSITION', 'NORMAL', 'TANGENT', 'TEXCOORD_0'} <= set(at) or pr.get('mode', 4) != 4: continue
            P = acc(at['POSITION']); out['P'].append(P); out['N'].append(acc(at['NORMAL'])); out['T'].append(acc(at['TANGENT'])); out['UV'].append(acc(at['TEXCOORD_0']))
            out['I'].append(acc(pr['indices']).reshape(-1, 3) + n0); n0 += len(P)
    return {k: np.concatenate(v) for k, v in out.items()} if out['P'] else None


def eye_patch_shade(out):
    """EY8: the skin round the eye is shaded as the form. For every texel of the eye patch's skin (the faces between the patch's
    border and the eye's rim) the normal an engine lights with is put together as the engine does (the GLB's own normal and
    tangent, with the normal map) and held against the form's normal at that place; the same on the body's skin round the patch.
    A patch kept out of the bake (its faces shaded as the cage: a ring of the cage's own round the eye, 0.7.0's first head
    round) stands off the form by the cage's own tilt, flat and with the patch's outline: "a hard, lighter rectangular patch of
    skin round the eye" (ceiling read 5 Dec). Its occlusion is held against the head's too."""
    from scipy.spatial import cKDTree
    from .maps import raster
    C = json.load(open(os.path.join(out, 'cage.json'))); V = np.load(os.path.join(out, 'cage.npz'))['V']
    G = glb_surface(os.path.join(out, 'fish.glb')); Fm = np.load(os.path.join(out, 'form_mc.npz'))
    if G is None or not C.get('eyes'): return dict(EY8_pass=False, EY8_note='no body surface with tangents in the GLB, or no eyes')
    Nmap = np.asarray(Image.open(os.path.join(out, 'body_normal.png')).convert('RGB')).astype(float) / 127.5 - 1; n = Nmap.shape[0]
    op = os.path.join(out, 'body_orm.png'); AO = np.asarray(Image.open(op).convert('RGB')).astype(float)[..., 0] / 255 if os.path.exists(op) else None
    if AO is not None and AO.shape[0] != n: AO = None
    # the form's normals, a vertex each (area weighted), and the GLB's place in the maker's own units
    fv, ff = Fm['V'], Fm['F']; fn = np.zeros_like(fv); cr = np.cross(fv[ff[:, 1]] - fv[ff[:, 0]], fv[ff[:, 2]] - fv[ff[:, 0]])
    for k in range(3): np.add.at(fn, ff[:, k], cr)
    fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-18); tree = cKDTree(fv)
    sk = [k for k, t in enumerate(C['ftag']) if t in SKIN_TAGS]; sv = sorted(set(v for k in sk for v in C['faces'][k]))
    sc = float(np.ptp(G['P'][:, 0]) / np.ptp(V[sv][:, 0])); GP = G['P'] / sc
    # which texels are the eye patch's skin, which the body's: the cage's faces on the map (rows as the picture's)
    Fid = raster([C['faces'][k] for k in sk], [np.array(C['uv'][k]) for k in sk], V, np.zeros_like(V) + [0, 0, 1.0], n)[3][::-1]
    tag = np.array([C['ftag'][k] for k in sk])
    dev = dict(eye=[], head=[]); ao = dict(eye=[], head=[]); rows = []
    for e, rings in zip(C['eyes'], C['openings']['eye_rings']):
        c = np.array(e['c'], float); r = e['r']; tuck = set(rings[-1]); pv = set(v for rg in rings[:-1] for v in rg)
        patch = np.array([tag[i] == 'eye' and not (tuck & set(C['faces'][k])) and set(C['faces'][k]) <= pv for i, k in enumerate(sk)])
        reach = float(np.linalg.norm(V[rings[0]] - c, axis=1).max()) + EY8_REACH * r
        # the GLB's triangles near this eye, laid on the map: place, normal and tangent at each texel
        tri = G['I'][np.linalg.norm(GP[G['I']].mean(1) - c, axis=1) < reach + 2 * r]
        for t in tri:
            A = G['UV'][t] * n; x0, y0 = np.floor(A.min(0)).astype(int); x1, y1 = np.ceil(A.max(0)).astype(int)
            xs, ys = np.meshgrid(np.arange(max(x0, 0), min(x1 + 1, n)), np.arange(max(y0, 0), min(y1 + 1, n))); px, py = xs + 0.5, ys + 0.5
            d = (A[1, 1] - A[2, 1]) * (A[0, 0] - A[2, 0]) + (A[2, 0] - A[1, 0]) * (A[0, 1] - A[2, 1])
            if abs(d) < 1e-12: continue
            w0 = ((A[1, 1] - A[2, 1]) * (px - A[2, 0]) + (A[2, 0] - A[1, 0]) * (py - A[2, 1])) / d
            w1 = ((A[2, 1] - A[0, 1]) * (px - A[2, 0]) + (A[0, 0] - A[2, 0]) * (py - A[2, 1])) / d
            m = (w0 >= 0) & (w1 >= 0) & (w0 + w1 <= 1)
            if not m.any(): continue
            W = np.stack([w0[m], w1[m], 1 - w0[m] - w1[m]], -1); yy, xx = ys[m], xs[m]; fid = Fid[yy, xx]; ok = fid >= 0
            if not ok.any(): continue
            W, yy, xx, fid = W[ok], yy[ok], xx[ok], fid[ok]
            P = W @ GP[t]; N = W @ G['N'][t]; N /= np.linalg.norm(N, axis=1, keepdims=True)
            T = W @ G['T'][t][:, :3]; T -= N * (N * T).sum(1, keepdims=True); T /= np.maximum(np.linalg.norm(T, axis=1, keepdims=True), 1e-12)
            Bt = np.cross(N, T) * G['T'][t][0, 3]; nt = Nmap[yy, xx]
            ns = T * nt[:, :1] + Bt * nt[:, 1:2] + N * nt[:, 2:3]; ns /= np.maximum(np.linalg.norm(ns, axis=1, keepdims=True), 1e-12)
            a = np.degrees(np.arccos(np.clip((ns * fn[tree.query(P)[1]]).sum(1), -1, 1)))
            near = np.linalg.norm(P - c, axis=1) < reach
            for key, sel in (('eye', patch[fid]), ('head', (tag[fid] == 'body') & near)):
                dev[key].append(a[sel]); ao[key].append(AO[yy, xx][sel] if AO is not None else np.zeros(0))
    q = lambda v, p: float(np.percentile(v, p)) if len(v) else None
    D = {k: np.concatenate(v) if v else np.zeros(0) for k, v in dev.items()}; A_ = {k: np.concatenate(v) if v else np.zeros(0) for k, v in ao.items()}
    R = dict(EY8_eye_patch_texels=int(len(D['eye'])), EY8_head_texels=int(len(D['head'])))
    if not len(D['eye']) or not len(D['head']): return dict(R, EY8_pass=False, EY8_note='no texels round the eye')
    em, e9, hm, h9 = q(D['eye'], 50), q(D['eye'], 90), q(D['head'], 50), q(D['head'], 90)
    R.update(EY8_eye_patch_off_form_deg=[round(em, 1), round(e9, 1)], EY8_head_off_form_deg=[round(hm, 1), round(h9, 1)])
    okn = em <= max(EY8_DEV_MAX[0], EY8_DEV_OVER * hm) and e9 <= max(EY8_DEV_MAX[1], EY8_DEV_OVER * h9); oka = True
    if len(A_['eye']) and len(A_['head']):
        R['EY8_eye_patch_occlusion'] = round(q(A_['eye'], 25) / max(q(A_['head'], 25), 1e-6), 3); oka = R['EY8_eye_patch_occlusion'] >= EY8_AO_MIN
    R['EY8_pass'] = bool(okn and oka)
    return R


def validator(path):
    # external resources (the far LODs' shared atlas fish_far_*.png, externalized beside the GLBs, #275) load from the GLB's own folder
    js = ("const v=require('gltf-validator');const fs=require('fs');const path=require('path');const dir=path.dirname(process.argv[1]);"
          "v.validateBytes(new Uint8Array(fs.readFileSync(process.argv[1])),{uri:path.basename(process.argv[1]),"
          "externalResourceFunction:u=>new Promise((ok,no)=>{const f=path.join(dir,decodeURIComponent(u));"
          "if(path.dirname(path.resolve(f))!==path.resolve(dir))return no('outside the GLB folder: '+u);"
          "fs.readFile(f,(e,d)=>e?no(e.toString()):ok(new Uint8Array(d)))})})"
          ".then(r=>{console.log(JSON.stringify({errors:r.issues.numErrors,warnings:r.issues.numWarnings,infos:r.issues.numInfos,"
          "msgs:r.issues.messages.filter(m=>m.severity<2).slice(0,6).map(m=>m.code+' '+m.message)}))})")
    root = subprocess.run(['npm', 'root', '-g'], capture_output=True, text=True).stdout.strip()
    p = subprocess.run(['node', '-e', js, path], capture_output=True, text=True, env=dict(os.environ, NODE_PATH=root), timeout=120)
    try: return json.loads(p.stdout.strip().splitlines()[-1])
    except Exception: return dict(errors=-1, msgs=[p.stderr[-300:]])


def export_checks(out, st):
    R = {'P1_tris_total': st['tris_total'], 'P1_pass': st['tris_total'] <= LOD0_TRIS}
    lods = st.get('lods', {}); R['P1_lods'] = {k: v['tris'] for k, v in lods.items()}
    R['P1_lod_pass'] = bool(lods) and lods.get('LOD1', {}).get('tris', 1e9) <= 0.6 * st['tris_total'] and lods.get('LOD2', {}).get('tris', 1e9) <= 1000
    R['P7_bones'] = st['bones']; R['P7_pass'] = st['bones'] <= BONES_MAX
    npath = os.path.join(out, 'body_normal.png')
    if os.path.exists(npath):
        N = np.asarray(Image.open(npath)).astype(float) / 127.5 - 1
        hp = os.path.join(out, 'body_height.npy')
        R.update(p6(N, np.load(os.path.join(out, 'body_mask.npy'))[::-1], np.load(hp)[::-1] if os.path.exists(hp) else None))
        cj, cz = os.path.join(out, 'cage.json'), os.path.join(out, 'cage.npz')
        if os.path.exists(cj) and os.path.exists(cz):
            Zc = np.load(cz); R.update(rim_lean(json.load(open(cj)), Zc['V'], Zc['VN'], N[..., :3])); R['P6_pass'] = R['P6_pass'] and R['P6_rim_pass'] and R['P6_wall_pass'] and R['P6_roll_pass']
            if all(os.path.exists(os.path.join(out, f_)) for f_ in ('fish.glb', 'form_mc.npz')): R.update(eye_patch_shade(out))
            if os.path.exists(os.path.join(out, 'fish.glb')): R.update(glb_lip_normals(out)); R['P6_pass'] = R['P6_pass'] and R['P6_lip_normal_pass']
    for name in ('fish.glb', 'fish_LOD1.glb', 'fish_LOD2.glb'):
        if os.path.exists(os.path.join(out, name)): R[f'P8_validator_{name}'] = validator(os.path.join(out, name))
    R['P8_pass'] = all(v.get('errors', 1) == 0 for k, v in R.items() if k.startswith('P8_validator'))
    R.update(ex_checks(out, st))
    bp, ip, cp = (os.path.join(out, n) for n in ('body_base.png', 'interior_base.png', 'cage.json'))
    if all(os.path.exists(p_) for p_ in (bp, ip, cp)): R.update(rim_colour(json.load(open(cp)), _lin(bp), _lin(ip)))
    op = os.path.join(out, 'interior_orm.png')
    if all(os.path.exists(p_) for p_ in (ip, cp)): R.update(cavity_wall_colour(json.load(open(cp)), _lin(ip))); R.update(passage_shade(json.load(open(cp)), _lin(ip), int_map=_map0(op) if os.path.exists(op) else None))
    if all(os.path.exists(p_) for p_ in (op, cp)): R.update(lining_light(json.load(open(cp)), _map0(op))); R.update(lining_once(json.load(open(cp)), _lin(ip), _map0(op)))
    return R


FL_SOCKET_MAX = 0.12      # DEFAULT (x eye radius): far_lod.SOCKET_FLOOR (0.1) plus the simplifier's slack
FL_FOOT_TOL = 0.15        # DEFAULT: the resize alone moves it under 3 %
FL_CAP_MAX = 48           # DEFAULT (sRGB, brightest channel): the trevally's passage shade is 30; its lit lining (the r2 fault) 84
FL_FILES = ('fish_far_base.png', 'fish_far_normal.png', 'fish_far_orm.png')   # far_lod.FILES
FL_MIP_MIN = 0.96     # DEFAULT: the share of its own light a far texture keeps in its mips (filled trevally 0.98, unfilled 0.92)
FIN_BACKLIGHT_RANGE = (0.3, 0.7)   # DEFAULT: light through a fin membrane, share of its base colour (0 = black shaded side, 1 = no shading)


def far_mips(im, mask, eye):
    """FL5: the light a far fish's texture holds at mips 1-3 over the light of the skin (or eye) alone at the same places. mask = the texels
    the skin covers (image rows, any size), eye = the eye patch in the atlas (u0, v0, u1, v1, v up). skin = the texels the skin half
    fills (its edge: the back and belly lines), ring = the outer part of the eye round its pupil. None where a value can't be read."""
    from scipy.ndimage import map_coordinates
    A = np.asarray(im.convert('RGB'), float) / 255; A = np.where(A <= 0.04045, A / 12.92, ((A + 0.055) / 1.055) ** 2.4) @ np.array([0.2126, 0.7152, 0.0722])
    H, W = A.shape; hw = W // 2; m = np.asarray(Image.fromarray(np.asarray(mask, np.uint8) * 255).resize((hw, H), Image.BOX), float) / 255
    A0 = A[:, :hw]; inside = m > 0.999
    box = lambda x, k: x[:x.shape[0] // k * k, :x.shape[1] // k * k].reshape(x.shape[0] // k, k, x.shape[1] // k, k).mean((1, 3))
    out = {}
    for k in (2, 4, 8):
        c = box(inside.astype(float), k); e = (c > 0.4) & (c < 0.999); lv = int(np.log2(k))
        out[f'skin_mip{lv}'] = round(float((box(A0, k)[e]).sum() / (box(A0 * inside, k)[e] / c[e]).sum()), 3) if e.any() else None
        if eye is None: out[f'ring_mip{lv}'] = None; continue
        t = np.linspace(-0.98, 0.98, 41); X, Y = np.meshgrid(t, t); r = np.hypot(X, Y); q = (r > 0.55) & (r < 0.98)
        x = (eye[0] + (eye[2] - eye[0]) * (X[q] + 1) / 2) * W; y = (1 - eye[1] - (eye[3] - eye[1]) * (Y[q] + 1) / 2) * H
        rd = lambda B, k: map_coordinates(B, [y / k - 0.5, x / k - 0.5], order=1, mode='nearest').mean()
        # the truth: the patch alone, its own edge carried on past it
        x0, x1, y0, y1 = [int(round(v)) for v in (eye[0] * W, eye[2] * W, (1 - eye[3]) * H, (1 - eye[1]) * H)]
        yy, xx = np.mgrid[:H, :W]; T = A[np.clip(yy, y0, y1 - 1), np.clip(xx, x0, x1 - 1)]
        out[f'ring_mip{lv}'] = round(float(rd(box(A, k), k) / rd(box(T, k), k)), 3)
    return out


def _far_atlas(fill):
    """A plain far atlas for FL5's planted check: a white ellipse of skin and an eye patch, on their own colours or (fill=False) on black."""
    yy, xx = np.mgrid[:512, :512]; m = ((xx - 256) / 230.0) ** 2 + ((yy - 256) / 120.0) ** 2 < 1
    a = np.zeros((512, 1024, 3), np.uint8); a[:, :512][m if not fill else slice(None)] = 200
    a[464:496, 528:560] = 180
    if fill: a[448:, 512:576] = 180
    return Image.fromarray(a), m, (530 / 1024, 18 / 512, 558 / 1024, 46 / 512)


def far_foot(near, far):
    """FL6: the metal in the far atlas' fin half over the metal in the fins' own map (1 = the fin's foot has the skin's mirror at every distance;
    0 = the silver's pale colour without its mirror, a white dot on each flank). near, far: RGB images. None when the fins' map has no metal."""
    a = np.asarray(near.convert('RGB'), float)[..., 2]; b = np.asarray(far.convert('RGB'), float); w = b.shape[1]; b = b[:round(b.shape[0] * 0.875), w // 2:, 2]
    return round(float(b.mean() / a.mean()), 3) if a.mean() > 1 else None


def far_checks(out, st):
    """FL1-FL6: the far LODs (EXP-LOD-1) from glb_stats.json and the written fish_LOD*.glb."""
    R = {}; lods = st.get('lods') or {}; far = st.get('far') or {}
    R['FL1_levels'] = {k: (v.get('meshes'), v.get('surfaces')) for k, v in lods.items()}
    R['FL1_pass'] = bool(lods) and all(v.get('meshes') == 1 and 1 <= (v.get('surfaces') or 0) <= 2 for v in lods.values())
    R['FL2_levels'] = {k: dict(interior_tris=v.get('interior_tris'), open_edges=v.get('open_edges'), socket_depth=v.get('socket_depth'), socket_lid=v.get('socket_lid'), eye_upright=v.get('eye_upright')) for k, v in lods.items()}
    R['FL2_pass'] = bool(lods) and all(v.get('interior_tris') == 0 and v.get('open_edges') == 0 and v.get('socket_depth') is not None
                                       and v['socket_depth'] <= FL_SOCKET_MAX and (v.get('socket_lid') is None or v['socket_lid'] < 0.0) and (v.get('eye_upright') is None or v['eye_upright'] > 0.7) for v in lods.values())      # (the lid behind the flat eye, the eye the right way up; packs from before 29 Dec do not say)
    shared = {}
    for k in lods:
        gp = os.path.join(out, f'fish_{k}.glb')
        if os.path.exists(gp):
            from .glbpatch import read
            js, _ = read(gp); ims = js.get('images', [])
            shared[k] = sorted(i.get('uri', '<embedded>') for i in ims) if all('uri' in i and 'bufferView' not in i for i in ims) else ['<embedded>']
        else:
            shared[k] = sorted((far.get('shared') or {}).get(k, ['<embedded>']))
    R['FL3_images'] = shared
    R['FL3_pass'] = bool(shared) and all(v == sorted(FL_FILES) for v in shared.values()) and \
        all(os.path.exists(os.path.join(out, f)) for f in FL_FILES) if os.path.isdir(out) else bool(shared) and all(v == sorted(FL_FILES) for v in shared.values())
    bp, mp = os.path.join(out, FL_FILES[0]), os.path.join(out, 'body_mask.npy')
    R['FL5_mip_light'] = m5 = far_mips(Image.open(bp), np.load(mp)[::-1], far.get('eye_patch')) if os.path.exists(bp) and os.path.exists(mp) else None
    R['FL5_pass'] = bool(m5) and all(v is not None and v >= FL_MIP_MIN for v in m5.values())
    fp, op = os.path.join(out, 'fin_orm.png'), os.path.join(out, FL_FILES[2]); R['FL6_foot_metal'] = m6 = far_foot(Image.open(fp), Image.open(op)) if os.path.exists(fp) and os.path.exists(op) else None
    R['FL6_pass'] = m6 is None or abs(m6 - 1) <= FL_FOOT_TOL
    cap = far.get('cap_rgb')
    R['FL4_cap_rgb'] = cap; R['FL4_pass'] = bool(cap) and max(cap) <= FL_CAP_MAX
    return R


NL_OFF_MAX = 0.02        # DEFAULT (% SL): the near level's skin lies on the face form: 95 % of it within this (0.1 mm on a 52 cm fish)
NL_TURNED_MAX = 0.002    # DEFAULT: share of its skin faces that may look the wrong way (a tuck at a mouth corner: 1 in 2,000 on the damsel)
NL_LIPS_MAX = 0.15       # DEFAULT (% SL): the closed lips' rims lie within this of the seam (the cage's own slit: 0.5 to 1.2)
NL_TRIS = (3.0, 7.0)     # DEFAULT: its triangles, x the plain level's: enough to carry a lip as a volume, no more


def near_checks(st):
    """NL1 (export stage): the near level (cage/near.py) from what it measured on itself (near.audit)."""
    n = st.get('near') or {}; k = (n.get('tris_all') or 0) / max(st.get('tris_total') or 1, 1); R = {'NL1_near': dict(n, x_plain=round(k, 2))}
    R['NL1_pass'] = bool(n) and n['off_p95_pctSL'] <= NL_OFF_MAX and not n.get('off_points') and n['turned_share'] <= NL_TURNED_MAX and n['torn_edges'] == 0 and not n.get('covers_flat') and n['lips_apart_pctSL'] <= NL_LIPS_MAX and not n.get('teeth_out') and NL_TRIS[0] <= k <= NL_TRIS[1]
    return R


def ex_checks(out, st):
    """EX1-EX7 (export stage) from glb_stats.json and the written fish.glb."""
    R = {}
    for k, tag in (('EX1', 'EX1_gape'), ('EX2', 'EX2_flare')):
        e, m = st.get(tag + '_max_err_pctSL'), st.get(tag + '_moved_pctSL', 0)
        R[k + '_err_pctSL'] = e; R[k + '_pass'] = e is not None and e < 0.01 and m > 0.1
    cp = os.path.join(out, 'cage.json'); want = None
    if os.path.exists(cp): want = sum(1 for t in json.load(open(cp))['ftag'] if t in INNER_TAGS)
    lods = st.get('lods', {})
    R['EX3_interior_faces'] = st.get('interior_faces'); R['EX3_lod_interior_tris'] = {k: v.get('interior_tris') for k, v in lods.items()}
    R['EX3_pass'] = bool(st.get('interior_faces')) and (want is None or st['interior_faces'] == want)
    R.update(far_checks(out, st)); R.update(near_checks(st))
    clips = st.get('clips', {})
    R['EX4_clips'] = sorted(clips); R['EX4_swim_loop_closure_BL'] = st.get('swim_loop_closure_BL')
    R['EX4_pass'] = {'swim_loop', 'breathe_loop', 'gape', 'flare'} <= set(clips) and (st.get('swim_loop_closure_BL') if st.get('swim_loop_closure_BL') is not None else 1) < 1e-4
    col = st.get('collision', {})
    R['EX5_collision'] = col
    R['EX5_pass'] = col.get('hulls', 0) >= 3 and col.get('coverage', 0) >= 0.99 and col.get('hull_over_form_volume', 9) <= 1.3
    gp = os.path.join(out, 'fish.glb'); sw = None
    if os.path.exists(gp):
        from .glbpatch import read
        js, _ = read(gp)
        sw = next((n['extras']['alien_ocean']['swim'] for n in js.get('nodes', []) if n.get('name') == 'rig' and 'alien_ocean' in n.get('extras', {})), None)
        fx = next((m.get('extras', {}).get('alien_ocean', {}).get('backlight') for m in js.get('materials', []) if m.get('name') == 'fins'), None)
        lx = next((m.get('extras', {}).get('alien_ocean', {}).get('lighting') for m in js.get('materials', []) if m.get('name') == 'interior'), None)
        em = {m['name']: dict(extensions=sorted(m.get('extensions', {})), alphaMode=m.get('alphaMode', 'OPAQUE'), extras=bool(m.get('extras', {}).get('alien_ocean', {}).get('eye')), **({'ball': True} if (m.get('extras', {}).get('alien_ocean', {}).get('eye') or {}).get('dome') else {}))
              for m in js.get('materials', []) if m.get('name') in ('eye', 'cornea', 'eye_lens')}
    else:
        sw = st.get('swim_extras'); fx = st.get('fin_backlight'); lx = st.get('lining_lighting'); em = st.get('eye_materials')
    # EX8 the eye's triangle budget: every eye part of one eye together, at LOD0 and LOD1, and both eyes' share of LOD0
    pe, p1, shr = st.get('eye_tris_per_eye'), st.get('eye_tris_per_eye_lod1'), st.get('eye_share_of_lod0')
    R['EX8_eye_tris_per_eye'] = pe; R['EX8_eye_tris_per_eye_lod1'] = p1; R['EX8_eye_share_of_lod0'] = shr; R['EX8_eye_patch_tris'] = st.get('eye_patch_tris')
    R['EX8_budget'] = dict(per_eye=EYE_TRIS_MAX, per_eye_lod1=EYE_LOD1_TRIS_MAX, share_of_lod0=EYE_SHARE_MAX, old_eye_per_eye=EYE_TRIS_OLD, first_port_per_eye=EYE_TRIS_FIRST_PORT)
    R['EX8_pass'] = bool(pe is not None and p1 is not None and shr is not None and 0 < pe <= EYE_TRIS_MAX and 0 < p1 <= EYE_LOD1_TRIS_MAX and shr <= EYE_SHARE_MAX)
    # EX15 the eye's materials: core glTF only, the cornea blended, the shine set and the film's numbers in the extras
    R['EX15_eye_materials'] = em
    R['EX15_pass'] = bool(em) and ({'eye'} if em.get('eye', {}).get('ball') else {'eye', 'cornea'}) <= set(em) and all(not v.get('extensions') and v.get('extras') for v in em.values()) \
        and em.get('cornea', dict(alphaMode='BLEND')).get('alphaMode') == 'BLEND' and em['eye'].get('alphaMode', 'OPAQUE') == 'OPAQUE'      # (an eye drawn as a clear ball has no second shell over it)
    need = ('wave', 'beat_law', 'clips')
    R['EX6_pass'] = bool(sw) and all(k in sw for k in need) and bool(sw['wave'].get('amplitude_envelope_BL')) and bool(sw['wave'].get('lam_BL')) \
        and len(sw['wave'].get('envelopes_by_speed') or []) >= 2 and all(len(r) == 3 for r in sw['wave']['amplitude_envelope_BL'])
    R['EX13_fin_backlight'] = fx
    R['EX13_pass'] = bool(fx) and FIN_BACKLIGHT_RANGE[0] <= fx.get('share', -1) <= FIN_BACKLIGHT_RANGE[1] and len(fx.get('rgb') or []) == 3 \
        and all(0 < c < 1 for c in fx['rgb']) and fx.get('cull') == 'disabled'
    R['EX14_lining_lighting'] = lx
    R['EX14_pass'] = bool(lx) and lx.get('direct') is False and lx.get('specular', 1) == 0
    # EX7 the LOD chain follows the Unreal-era intake rule (creature_meter K2) and export round trip X4: each level 2.5-6 x fewer
    # triangles than the one before, every level built within 20 % of its count (fin and eye floors), switch distances stated (rising)
    ch = (st.get('lod_chain') or {}).get('levels') or []
    R['EX7_chain'] = [(c['lod'], c.get('tris_built', c['tris']), c['from_m']) for c in ch]
    R['EX7_pass'] = len(ch) >= 2 and all(2.5 <= ch[i - 1].get('tris_built', ch[i - 1]['tris']) / max(ch[i].get('tris_built', ch[i]['tris']), 1) <= 6.0
                                         and ch[i].get('tris_built', 1e9) <= 1.2 * ch[i]['tris'] and ch[i]['from_m'] > ch[i - 1]['from_m'] for i in range(1, len(ch)))
    return R


def planted_fins(C0, form, rec):
    """the fin cards' planted faults (FN1, PF1-PF4); C0 needs only its fins."""
    PL = {}
    fk = next(k for k in C0['fins'] if not k.startswith(('pectoral', 'pelvic'))); f_ = C0['fins'][fk]; fv = np.array(f_['V'], float); nc = f_['F'][0][3] - f_['F'][0][0]
    rows_ = fv.reshape(-1, nc, 3).copy(); rows_[[1, 2]] = rows_[[2, 1]]        # two rows of a median fin laid over each other
    PL['FN1 (two rows of a fin card swapped: the card folded over itself)'] = not fin_fold_check(dict(fins={fk: dict(f_, V=rows_.reshape(-1, 3))}))['FN1_pass']
    pk = next((k for k in C0['fins'] if k.endswith('_R')), None)
    if pk:      # PF9 planted: one twin wound the other way, facing into the body
        PL['PF9 (one paired fin wound the other way: facing into the body)'] = not paired_face_check(dict(fins={**C0['fins'], pk: dict(C0['fins'][pk], F=[q[::-1] for q in C0['fins'][pk]['F']])}))['PF9_pass']
    import copy, tempfile
    from .fins import build_fins
    from .form import Form
    if (rec['fins'].get('caudal') or {}).get('edge') is not None:
        r1 = copy.deepcopy(rec); r1['fins']['fault'] = 'allmargin'
        with tempfile.TemporaryDirectory() as td: f1 = build_fins(copy.copy(form), r1, td)
        PL['FN2 (every ray of the tail ended somewhere on its outline, lobe edges included: no outer rays)'] = not fin_ray_check(dict(fins=f1))['FN2_pass']
    sh = paired_sheets(C0, rec)
    if sh:
        from .fins import paired_sheet, PAIR_STAND, PAIR_HUG
        fault = lambda kind, only=None: {n: (paired_sheet(form, f, 1 if n.endswith('_L') else -1, kind) if only is None or n.startswith(only) else v, f) for n, (v, f) in sh.items()}
        PL['PF planted baseline passes'] = all(v for k, v in paired_fin_checks(sh, form).items() if k.endswith('_pass'))
        old = paired_fin_checks(fault('project'), form)
        # (planted where it is a fault: pushed out by tan(out) a fin grows by 1 / cos(out); at the snapper's read 12 deg that is 2 %, inside PF2's 5 %)
        # (and on traced fins only: it is the traced-outline rule of export r6; a synthesized outline pushed out stays flat, beryx r2)
        if max([1 / np.cos(np.radians(float(f['out']))) - 1 for _, f in sh.values() if not f.get('synth')] or [0.0]) > PF_SIZE_TOL:
            PL['PF2 (side-view outline pushed out by tan(out): the fin too long)'] = not old['PF2_pass']
            PL['PF3 (rows relaxed between root and outline, lifted by distance from the root: turned or cupped)'] = not old['PF3_pass']
        # a crease: the blade folded 40 deg about a row 0.7 of the way out (past the base band's rows; critic loop round 2: always
        # planted, whatever the fin's outline)
        n0 = next(iter(sh)); v0, f0 = sh[n0]; r0 = int(0.7 * v0.shape[0]); o0 = v0[r0, 0]; u0 = v0[r0, -1] - o0; u0 = u0 / np.linalg.norm(u0); t0 = np.radians(40.0)
        W0 = v0[r0:] - o0; v2 = v0.copy(); v2[r0:] = o0 + W0 * np.cos(t0) + np.cross(u0, W0) * np.sin(t0) + u0 * (W0 @ u0)[..., None] * (1 - np.cos(t0))
        PL['PF3 (the blade folded 40 deg across a row: a crease)'] = not paired_fin_checks({**sh, n0: (v2, f0)}, form)['PF3_pass']
        v1 = v0.copy(); v1[..., 2] -= (1 if n0.endswith('_L') else -1) * (np.abs(v0[..., 2]).min() + 0.01)
        PL['PF1 (one fin moved 1 % SL across the midline)'] = not paired_fin_checks({**sh, n0: (v1, f0)}, form)['PF1_pass']
        base_ = paired_fin_checks(sh, form)
        if base_['PF5_last_ray_share'] is not None: PL['PF5 (no last ray: every ray ended on the rear edge down to the root)'] = not paired_fin_checks(fault('nolast'), form)['PF5_pass']
        if max(f['out'] for _, f in sh.values()) >= 20 and base_['PF6_tip_stand_pctSL'] is not None and base_['PF6_tip_stand_pctSL'] < 100 * PF_STAND_TOL * PAIR_STAND:
            wing = paired_fin_checks(fault('wing'), form)
            if wing['PF6_tip_stand_pctSL'] > 100 * PF_STAND_TOL * PAIR_STAND: PL['PF6 (the record out angle on a long fin: the tip stands far off the body, a needle from below)'] = not wing['PF6_pass']
        if base_.get('PF8_flank_stand_pctSL') is not None and base_['PF8_pass']:
            loose = paired_fin_checks(fault('loose'), form)
            if loose['PF8_flank_stand_pctSL'] > 100 * PF_HUG_TOL * PAIR_HUG: PL['PF8 (a flat blade standing off a narrowing flank: a needle under the belly)'] = not loose['PF8_pass']
        if base_['PF7_under_root_bend_deg'] is not None: PL['PF7 (a fin under the belly turned out over its base: a curtain hanging from the belly)'] = not paired_fin_checks(fault('curtain'), form)['PF7_pass']
        if paired_fin_checks(sh, form)['PF4_root_to_skin_deg'] is not None and max(f['out'] for _, f in sh.values()) >= PF_ROOT_MAX + 10:
            PL['PF4 (the whole turn on the root line: a slab on the flank)'] = not paired_fin_checks(fault('hard'), form)['PF4_pass']
    return PL


def planted_pectoral(C0, V0, form, rec):
    """PB1-PB5's planted faults, each built by the builder's own fault switch: 'wing' (the record's out angle as a flat blade, no
    rest pose: ears), 'sticker' (round 1's rule: laid on the flank), 'erect' (the specimen's open fan kept at rest; only where the
    record's fan is taller than PB_TALL), 'nolobe' (the form without its fleshy base) and the fin's base lifted 1 % SL off the skin."""
    import copy as _c
    from .fins import paired_sheet
    f = rec['fins'].get('pectoral'); PL = {}
    if not f or not f.get('edge') or 'pectoral_L' not in C0['fins']: return PL
    def built(kind, form_=form):
        out = {}
        for s_, sg in (('L', 1), ('R', -1)):
            V = paired_sheet(form_, f, sg, kind); nr, nc = V.shape[:2]
            out[f'pectoral_{s_}'] = dict(V=V.reshape(-1, 3), F=[[r * nc + i, r * nc + i + 1, (r + 1) * nc + i + 1, (r + 1) * nc + i] for r in range(nr - 1) for i in range(nc - 1)])
        return out
    run = lambda fins, form_=form: pectoral_pose_checks(C0, V0, form_, rec, fins={**C0['fins'], **fins})
    PL['PB planted baseline passes'] = all(v for k, v in run({}).items() if k.endswith('_pass'))
    if not f.get('open'):
        w = run(built('wing')); PL['PB1 (the record out angle as a flat blade: the pectorals stand out as ears)'] = not w['PB1_pass']
        PL['PB3 (the same: the tip far off the skin)'] = not w['PB3_pass']
    PL['PB2 (round 1 rule: the fin laid flat on the flank, a sticker)'] = not run(built('sticker'))['PB2_pass']
    if not f.get('open') and f.get('edge_open') and np.ptp(np.asarray(f['edge_open'], float)[:, 1]) > np.ptp(np.asarray(f['edge'], float)[:, 1]) * 1.05:
        PL['PB4 (the specimen\'s erect fan kept at rest: as tall as the body)'] = not run(built('erect'))['PB4_pass']
    r2 = _c.deepcopy(rec); r2['fins']['fault'] = 'nolobe'
    from .form import Form
    PL['PB5 (no fleshy base in the form: the fin starts at a cut on the scales)'] = not run({}, Form(r2))['PB5_pass']
    lift = {}
    for k in ('pectoral_L', 'pectoral_R'):
        G = pectoral_grid(C0['fins'][k]).copy(); G[1:, :, 2] += (1 if k.endswith('_L') else -1) * 0.01
        lift[k] = dict(C0['fins'][k], V=G.reshape(-1, 3))
    PL['PB5 (the fin lifted 1 % SL off its base: a gap between root and body)'] = not run(lift)['PB5_pass']
    # PR1-PR5 (critic loop round 5): each fault by the builder's own switch, or the built fin changed
    if 'fan' in C0['fins']['pectoral_L'] or pectoral_grid(C0['fins']['pectoral_L']).shape[1] == 2 * int(f['rays']) - 1:
        pr = lambda fins, tubes=None: pectoral_ray_checks(C0, form, rec, fins={**C0['fins'], **fins}, tubes=tubes)
        PL['PR planted baseline passes'] = all(v for k, v in pr({}).items() if k.endswith('_pass'))
        PL['PR1 (the rule before: EDGE_RAYS card columns slid onto a short root, no column per ray)'] = not pr(built('cardgrid'))['PR1_pass']
        PL['PR2 (the ray heads on a straight row: a square cut)'] = not pr(built('straightroot'))['PR2_pass']
        PL['PR3 (membrane columns ending on the smooth traced outline: the margin not led by the rays)'] = not pr(built('smoothedge'))['PR3_pass']
        G = pectoral_grid(C0['fins']['pectoral_L']).copy(); r_ = max(4, len(G) // 2); j_ = G.shape[1] // 2 & ~1
        d_ = G[r_ + 1:, j_] - G[r_, j_]; ax_ = np.cross(G[r_ + 1, j_] - G[r_, j_], G[r_, j_ + 1] - G[r_, j_]); ax_ /= np.linalg.norm(ax_) + 1e-15
        from scipy.spatial.transform import Rotation as _Rt
        G[r_ + 1:, j_] = G[r_, j_] + _Rt.from_rotvec(ax_ * np.radians(20.0)).apply(d_)
        PL['PR4 (one ray bent 20 deg at a row: a kink)'] = not pr({'pectoral_L': dict(C0['fins']['pectoral_L'], V=G.reshape(-1, 3))})['PR4_pass']
        G = pectoral_grid(C0['fins']['pectoral_L']).copy(); sp_ = np.linalg.norm(G[:, 2::2] - G[:, :-2:2], axis=-1)
        n_ = np.cross(np.gradient(G, axis=1), np.gradient(G, axis=0)); n_ /= np.linalg.norm(n_, axis=-1, keepdims=True) + 1e-15
        G[:, 1::2] -= (0.07 * sp_)[..., None] * n_[:, 1::2]
        PL['PR5 (the pleat kept where the rays crowd under two pixels: moire)'] = not pr({'pectoral_L': dict(C0['fins']['pectoral_L'], V=G.reshape(-1, 3))})['PR5_pass'] or not (sp_ < 0.0025).any()
        PL['PR5 (every ray a tube: sub-pixel tubes alias)'] = not pr({}, tubes={'pectoral_L': int(f['rays']), 'pectoral_R': int(f['rays'])})['PR5_pass']
    return PL


def planted_eyes(C0, V0):
    """the eye checks' planted faults: EY3 on the cage, EY4 and EY5 on maps baked here from the cage's own eye block."""
    from .cage.eye import frame, IRIS_OVER, LIMBUS_OVER
    from .eye_look import maps as EM
    PL = {}; PL['EY3 planted baseline passes'] = eye_seat_checks(C0, V0)['EY3_pass']
    # the 0.6.x shells: round, of the rim's mean radius, about the mean of the rim's vertices
    c = copy.deepcopy(C0)
    for e, rings in zip(c['eyes'], c['openings']['eye_rings']):
        e1, e2, n = frame(e['n']); P = V0[rings[-2]]; c0 = P.mean(0); r0 = float(np.linalg.norm(P - c0, axis=1).mean())
        for part in ('iris', 'cornea'):
            m = e['shells'][part]; k = m['rings'][0]; X = np.array(m['V']); q = 2 * np.pi * np.arange(k) / k
            hz = ((X[:k] - np.array(e['c'])) @ n)[:, None]
            X[:k] = c0 + n * hz + r0 * (np.cos(q)[:, None] * e1 + np.sin(q)[:, None] * e2); m['V'] = X.tolist()
    PL['EY3 (round shells of the mean radius in the rim as built: the 0.6.x eye, open beside the shells)'] = eye_seat_checks(c, V0)['EY3_cover'][0] < EY3_COVER
    c = copy.deepcopy(C0)
    for e in c['eyes']: e['c'] = (np.array(e['c']) + 0.2 * e['r'] * frame(e['n'])[0]).tolist()
    PL["EY3 (eye centred on the mean of the rim's vertices, 0.2 radii off the opening's middle)"] = max(eye_seat_checks(c, V0)['EY3_centre_off_R']) > EY3_CENTRE_MAX
    V = V0.copy(); rim = C0['openings']['eye_rings'][0][-2]; e = C0['eyes'][0]; e1, e2, n = frame(e['n']); d = V[rim] - np.array(e['c'])
    ph = np.arctan2(d @ e2, d @ e1); o = np.argsort(ph); lo = hi = len(o) // 2
    while ph[o[hi]] - ph[o[lo]] < math.radians(60) and (lo > 0 or hi < len(o) - 1): lo, hi = max(lo - 1, 0), min(hi + 1, len(o) - 1)   # the shortest run of rim vertices that spans 60 deg, on any rim
    run = [rim[i] for i in o[lo:hi + 1]]
    for i, v in enumerate(run[1:-1], 1): V[v] = V[run[0]] + (V[run[-1]] - V[run[0]]) * i / (len(run) - 1)
    PL['EY3 (rim vertices 60 deg apart: a straight skin edge across the eye)'] = eye_seat_checks(C0, V)['EY3_rim_flat_R'][0] > EY3_FLAT_MAX
    c = copy.deepcopy(C0)
    for e in c['eyes']:
        m = e['shells']['cornea']; X = np.array(m['V']); X[:m['rings'][0]] -= 0.1 * e['r'] * np.array(e['n']); m['V'] = X.tolist()
    PL["EY3 (cornea's edge sunk under the skin's edge)"] = min(eye_seat_checks(c, V0)['EY3_cornea_over_R']) <= 0
    c = copy.deepcopy(C0)
    for e in c['eyes']:                                                      # round 2's first build: the iris runs down to the lens 0.2 eye radii under the rim
        m = e['shells']['iris']; X = np.array(m['V']); X[m['rings'][0]:] -= 0.2 * e['r'] * np.array(e['n']); m['V'] = X.tolist()
    PL["EY3 (the iris a funnel down to the lens)"] = max(eye_seat_checks(c, V0)['EY3_iris_drop_R']) > EY3_DROP_MAX
    c = copy.deepcopy(C0)
    for e in c['eyes']:                                                      # round 1: a cone from round the pupil up to the lens's front, 0.3 eye radii high
        m = e['shells']['iris']; k = m['rings'][0] + m['rings'][1]; X = np.array(m['V']); X[k:] += 0.3 * e['r'] * np.array(e['n']); m['V'] = X.tolist()
    PL["EY3 (the lens's front a tall cone: the pupil's drawn edge on its wall, an angular outline from the front)"] = max(eye_seat_checks(c, V0)['EY3_pupil_lift_R']) > EY3_LIFT_MAX
    c = copy.deepcopy(C0)
    for e in c['eyes']:                                                      # round 2: the ring at the lens's foot, inside the pupil: its drawn edge lies outside it
        m = e['shells']['iris']; k0, k1 = m['rings'][:2]; X = np.array(m['V']); U = np.array(m['UV']); cc = np.array(e['c']); _, _, n = frame(e['n'])
        d = X[k0:k0 + k1] - cc; d -= np.outer(d @ n, n); f = 0.7 * e['optics']['pupil_r'] / np.linalg.norm(d, axis=1).mean()
        X[k0:k0 + k1] -= (1 - f) * d; U[k0:k0 + k1] = 0.5 + f * (U[k0:k0 + k1] - 0.5); m['V'], m['UV'] = X.tolist(), U.tolist()
    PL["EY3 (the ring round the pupil inside it, at the lens's foot: the pupil's edge on the rim's oval map, in flats)"] = min(eye_seat_checks(c, V0)['EY3_pupil_ring']) < EY3_PUPIL_RING_MIN
    c = copy.deepcopy(C0)
    for e in c['eyes']:                                                      # the map inside the ring not the eye's own plane: 5 % wider along the body
        m = e['shells']['iris']; k0 = m['rings'][0]; U = np.array(m['UV']); U[k0:, 0] = 0.5 + 1.05 * (U[k0:, 0] - 0.5); m['UV'] = U.tolist()
    PL['EY3 (the map round the pupil stretched 5 %: a round pupil drawn oval)'] = max(eye_seat_checks(c, V0)['EY3_pupil_off_round']) > EY3_PUPIL_ROUND_MAX
    # EY6: the wet facing
    PL['EY6 planted baseline passes'] = eye_seat_checks(C0, V0)['EY6_pass']
    def facing(fn):
        c = copy.deepcopy(C0)
        for e in c['eyes']:
            m = e['shells']['iris']; e1, e2, n = frame(e['n']); d = (np.array(m['V']) - np.array(e['c'])) / e['r']
            N = fn(np.stack([d @ e1, d @ e2], -1), m); N = n[None] + N[:, :1] * e1[None] + N[:, 1:] * e2[None]; m['N'] = (N / np.linalg.norm(N, axis=1, keepdims=True)).tolist()
        return eye_seat_checks(c, V0)
    PL["EY6 (round 2: the iris's normals the eye's axis: a flat disc in grey, no lamp's highlight)"] = not facing(lambda x, m: 0 * x)['EY6_pass']
    PL['EY6 (a bubble: the facing 40 deg at the rim)'] = not facing(lambda x, m: math.tan(math.radians(40)) * x + 0.8)['EY6_pass']
    PL["EY6 (no lean: a lamp on the viewer's line mirrored in the pupil's middle, a highlight a lamp)"] = not facing(lambda x, m: math.tan(math.radians(14.5)) * x)['EY6_pass']
    PL['EY6 (leaned back and down)'] = not facing(lambda x, m: math.tan(math.radians(14.5)) * (x - 1.0))['EY6_pass']
    def ball(x, m):                                                          # the lens's dome shaded as a part of its own: a ball's normals inside the ring
        t = math.tan(math.radians(14.5)) * (x + 1.0); k = m['rings'][0] + m['rings'][1]; t[k:] += 2.0 * x[k:]; return t
    PL['EY6 (the lens dome shaded as a ball of its own: a lens cap)'] = not facing(ball)['EY6_pass']
    # maps: baked here at the smallest size from the cage's eye block (the iris designer needs node)
    uv = dict(C0['eyes'][0]['uv'], edge_in=min(e['uv'].get('edge_in', 1.0) for e in C0['eyes'])); n = EM.tex_size(0); EY = C0['eye']; edges = cornea_edges(C0)
    if all('rim_in' in e['uv'] for e in C0['eyes']): uv.update(rim_in=min(e['uv']['rim_in'] for e in C0['eyes']), rim_out=max(e['uv']['rim_out'] for e in C0['eyes']))
    ball = EM._lin(EY.get('ball', [0.17, 0.16, 0.15])); lk0 = EY.get('look') or {}; round_pupil = lk0.get('shape', 'round') == 'round' and lk0.get('notch') is None and not lk0.get('oval')
    base, nrm, orm, info = EM.iris_maps(EY, uv, n); crgba, corm, _ = EM.cornea_maps(uv, n, ball)
    BR, EY = dict(EY, brow=EY.get('brow') or {'over': 0.1}), {k: v for k, v in EY.items() if k != 'brow'}      # (the faults of an open eye's shade, whatever this one wears; one under a brow has none)
    M0 = dict(base=base, normal=nrm, orm=orm, cornea=crgba, cornea_orm=corm, info=info); look = lambda **kw: eye_look_checks({**M0, **kw}, uv, kw.pop('EY', EY), edges)
    if str(info['designer']).startswith('SKIPPED'):
        PL['EY4 (no iris designer: node missing, a plain disc)'] = not look()['EY4_pass']; return PL
    PL['EY4 EY5 planted baseline passes'] = look()['EY4_pass'] and look()['EY5_pass'] and look(cornea=EM.cornea_maps(uv, n, ball, brow=BR['brow'])[0], EY=BR)['EY5_pass']
    PL['EY5 (the shade painted on the shell under a brow: black specks before the skin at the front of the eye)'] = not look(EY=BR)['EY5_pass']
    x, y, s, a = EM.grid(n); iris = ((s > uv['pupil']) & (s < uv['iris_edge']))[..., None]; pup = s < uv['pupil']; rim = uv['rim']
    flat = np.where(iris, base[(s > uv['pupil']) & (s < uv['iris_edge'])].mean(0), base)
    PL['EY4 (iris one flat colour: a bezel ring)'] = not look(base=flat)['EY4_pass']
    PL['EY4 (even ticks round the iris, 24 a turn)'] = look(base=np.where(iris, flat * (1 + 0.5 * np.sin(24 * a))[..., None], base))['EY4_tick_share'] > EY4_TICK_MAX
    PL['EY4 (grey pupil)'] = look(base=np.where(pup[..., None], 0.2, base))['EY4_pupil_lum'] > EY4_PUPIL_MAX
    PL['EY4 (the plain disc drawn when node is missing)'] = not look(info=dict(designer='SKIPPED: node not found'))['EY4_pass']
    gain = EM.iris_maps(dict(EY, look=dict(EY.get('look') or {}, stylise=1.0)), uv, n)[0]       # the designer's full colour gain, on a record that did not ask for it
    PL["EY4 (the designer's full colour gain on a record that asks for none: a lemon iris)"] = not look(base=gain)['EY4_pass'] if _hsv(EY['iris'])[1] >= EY4_CHROMA_MIN else True     # a grey iris has no colour to gain
    PL['EY4 (iris map half the size of the body map: blocky flecks)'] = not look(body_px=2 * n)['EY4_pass']
    if round_pupil:                                                          # the designer's own edge: a wobble by seed
        wob = s < uv['pupil'] * (1 + 0.035 * np.sin(3 * a + 1.0) + 0.02 * np.cos(2 * a)); inner = base[(s > 1.1 * uv['pupil']) & (s < 1.2 * uv['pupil'])].mean(0)
        b2 = np.where(pup[..., None] & ~wob[..., None], inner, base); b2 = np.where(wob[..., None], base[pup].mean(0), b2)
        R2 = look(base=b2); PL["EY4 (the designer's own pupil edge: a wobble by seed, flats and a straight chord)"] = R2['EY4_pupil_round'] > EY4_PUPIL_ROUND_MAX and not R2['EY4_pass']
    # round 2's pupil: one rough black metal (it mirrors nothing: "a hole or a decal", and the highlight had to be drawn)
    o2 = orm.copy(); o2[..., 1] = np.where(pup, 1.0, o2[..., 1]); o2[..., 2] = np.where(pup, 1.0, o2[..., 2])
    PL['EY5 (round 2: the pupil a rough black metal: it swallows the highlight)'] = not look(orm=o2)['EY5_pass']
    o2 = orm.copy(); o2[..., 2] = np.where(pup, 1.0, o2[..., 2])
    PL['EY5 (the pupil a smooth black metal: the highlight comes out in the pupil\'s colour)'] = not look(orm=o2)['EY5_pass']
    o2 = orm.copy(); o2[..., 1] = np.where(pup, o2[..., 1], 0.5)
    PL["EY5 (round 2: the iris at the shine set's roughness 0.5: every lamp a veil over it, the outer iris milky)"] = not look(orm=o2)['EY5_pass']
    o2 = orm.copy(); o2[..., 1] = 0.03
    PL['EY5 (a mirror: every lamp a hard dot)'] = not look(orm=o2)['EY5_pass']
    # the 0.7.0 round 1 pupil: the lens's front a soft mirror of its own (roughness 0.28, a ball in the normal map) inside the pupil
    ln = 0.8 * uv['pupil']; o2 = orm.copy(); o2[..., 1] = np.where(s < ln, 0.28, o2[..., 1])
    PL['EY5 (the lens a surface of its own in the pupil: a lens cap)'] = not look(orm=o2)['EY5_pass']
    n2 = nrm.copy(); t = np.arcsin(np.clip(s / ln, 0, 0.99)); n2[s < ln] = (np.dstack([np.sin(t) * x / np.maximum(s, 1e-9), np.sin(t) * y / np.maximum(s, 1e-9), np.cos(t)]) * 0.5 + 0.5)[s < ln]
    PL['EY5 (a lens ball drawn in the pupil: a hard concentric step)'] = not look(normal=n2)['EY5_pass']
    PL['EY5 (round 2: the pupil one flat colour: no lens, a hole or a decal)'] = not look(base=np.where(pup[..., None], base[pup].min(0), base))['EY5_pass']
    PL['EY5 (the lens a disc with an edge in the pupil: a lens cap)'] = not look(base=np.where((s < ln)[..., None], base + 0.008, base))['EY5_pass']
    # the 0.7.0 round 1 cornea: a mirror film (alpha 0.18, metal, roughness 0.35) over the window: a patch per lamp, each cut to the film's alpha
    ca = crgba.copy(); win = s < 0.9 * rim; ca[..., 3] = np.where(win, np.maximum(ca[..., 3], 0.18), ca[..., 3]); co = corm.copy(); co[..., 1] = np.where(win, 0.35, co[..., 1]); co[..., 2] = np.where(win, 1.0, co[..., 2])
    PL['EY5 (cornea a mirror film: two or three blobs, one a lamp)'] = not look(cornea=ca, cornea_orm=co)['EY5_pass']
    ca = crgba.copy(); ca[..., 3] = np.where(s < 0.72 * rim, 0.0, ca[..., 3])
    PL['EY5 (no glow: a dead eye wherever no lamp stands at its mirror point)'] = not look(cornea=ca)['EY5_pass']
    keep = EM.GLOW; EM.GLOW = (0.2, 0.2)
    try: ca = EM.cornea_maps(uv, n, ball)[0]
    finally: EM.GLOW = keep
    PL['EY5 (round 3: the glow a fifth of white: a matte disc in the grazing shot, no lamp at its mirror point)'] = not look(cornea=ca)['EY5_pass']
    gl = (np.hypot(x - 0.24 * rim, y - 0.34 * rim) < 0.11 * rim); ca = crgba.copy(); ca[gl] = (1, 1, 1, 0.95)
    PL['EY5 (round 2: one drawn highlight, a hard-edged flat white patch: a sticker)'] = not look(cornea=ca)['EY5_pass']
    ca = crgba.copy(); glow2 = crgba[::-1, :, 3] * (s < 0.72 * rim); ca[..., 3] = np.maximum(ca[..., 3], glow2); ca[..., :3] = np.where((glow2 > crgba[..., 3])[..., None], 1.0, ca[..., :3])       # the glow again, below
    PL['EY5 (two glows)'] = not look(cornea=ca)['EY5_pass']
    ca = crgba.copy(); ca[s < 0.55 * rim] = (1, 1, 1, 0.3)
    PL['EY5 (a glow over half the window: a cataract)'] = not look(cornea=ca)['EY5_pass']
    ca = crgba.copy(); ca[..., 3] = np.where(s > rim, 0.6, ca[..., 3])
    PL['EY5 (cornea opaque to its edge: a decal rim on the skin, its outline the shell\'s straight edges)'] = not look(cornea=ca)['EY5_pass']
    ca = crgba.copy(); ca[..., 3] = np.where(s > 0.72 * rim, 0.0, ca[..., 3])
    PL['EY5 (no limbus: the skin\'s straight edges bare round the eye)'] = not look(cornea=ca)['EY5_pass']
    ca = crgba.copy(); ring = (s > 0.86 * rim) & (s < 1.06 * rim); ca[ring] = (0.3, 0.3, 0.3, 0.85)
    PL['EY5 (limbus a pale grey ring: a gasket)'] = not look(cornea=ca)['EY5_pass']
    r2 = 0.94 * EM._sst(0.82 * rim, 0.96 * rim, s) * (1 - EM._sst(rim, min(1.10 * rim, uv['edge_in'] - 2.0 / n), s)); ca = crgba.copy(); band = r2 > ca[..., 3]
    ca[..., 3] = np.maximum(ca[..., 3], r2); ca[..., :3] = np.where(band[..., None], EM.shade_colour(ball), ca[..., :3])
    PL['EY5 (round 2: the limbus one even band, 0.14 radii inside the rim to 0.10 outside: an eyeliner ring)'] = not look(cornea=ca)['EY5_pass']
    ca = crgba.copy(); ca[..., :3] = np.where((s > 0.72 * rim)[..., None], np.clip(ball * 0.35, 0.03, 1), ca[..., :3])
    PL["EY5 (the limbus the eyeball's own colour, lit as paint: a rubber ring)"] = not look(cornea=ca)['EY5_pass']
    keep = EM.LIMBUS_IN; EM.LIMBUS_IN = (keep[0], keep[0])
    try: ca = EM.cornea_maps(uv, n, ball)[0]
    finally: EM.LIMBUS_IN = keep
    PL["EY5 (the limbus the same all round: no brow's shadow at the top, a drawn ring)"] = not look(cornea=ca)['EY5_pass']
    ca = crgba.copy(); ca[..., 3] = np.where(s < 0.6 * rim, 0.6, ca[..., 3])
    PL['EY5 (milky cornea: alpha 0.6 over the window)'] = not look(cornea=ca)['EY5_pass']
    return PL


def planted_surround(C0, V0, form):
    """the planted faults of EY7 (the eye's surround is the form's own soft tissue)."""
    PL = {}
    # EY7: the eye's surround. 0.7.0's first head round: the ring round the eye a plate of the cage's own (the loop behind the
    # tissue's crest sunk as a gap, it and the crest's loop shaded sharp)
    PL['EY7 planted baseline passes'] = eye_surround_checks(C0, V0, form)['EY7_pass']
    if all(len(r) >= 6 for r in C0['openings'].get('eye_rings', [])) and C0.get('eyes'):
        from .cage import plates as _plt
        c = copy.deepcopy(C0); V = V0.copy(); c['sink'] = list(c.get('sink') or []); c['sharp'] = list(c.get('sharp') or [])
        for e_, rg_ in zip(c['eyes'], c['openings']['eye_rings']):
            V[rg_[2]] -= _plt.GAP_D * np.asarray(e_['n'], float); c['sink'] += list(rg_[2])
            for r_ in (rg_[2], rg_[3]): c['sharp'] += [[a_, b_] for a_, b_ in zip(r_, r_[1:] + r_[:1])]
        r_ = eye_surround_checks(c, V, form)
        PL["EY7 (the ring round the eye a plate of the cage's own, its gap sunk and its loops sharp: a washer in a patch kept out of the bake)"] = (
            not r_['EY7_pass'] and r_['EY7_sunk_vertices'] > 0 and r_['EY7_sharp_edges'] > 0 and r_['EY7_off_form_pctSL'] > 100 * EY7_OFF_MAX)
    if getattr(form, '_orb', None) is not None and form._orb.get('D') is not None:
        def _with_roll(h_=None, shape=None):
            f_ = copy.copy(form); f_._orb = dict(form._orb)
            if h_ is not None: f_._orb['roll'] = h_ * form.er
            if shape is not None: f_.orbit_roll = shape
            return eye_surround_checks(C0, V0, f_)
        r_ = _with_roll(0.15)
        PL["EY7 (the old collar's height, 0.15 eye radii: level with the window, the eye in a crater)"] = not r_['EY7_pass'] and r_['EY7_roll_x_cornea'] > EY7_PROUD
        r_ = _with_roll(0.0)
        PL["EY7 (no tissue on the orbit's margin: the skin runs bare to the rim, a hole cut in a plate)"] = not r_['EY7_pass'] and r_['EY7_roll_R'] < EY7_ROLL[0]
        # a thin deep head with a high eye: the loft's rays leave the roll a third of its height, and it is built whole (round 4's
        # first build on the moorish idol and the surgeonfish: the skin turned back on a ray, FM1's crease 46 and 22 deg)
        f_ = copy.copy(form); f_._orb = dict(form._orb); f_.roll_room = lambda: form.ORBIT['roll_R'] * form.er / 3; r_ = eye_surround_checks(C0, V0, f_)
        PL["EY7 (a roll taller than the loft's rays carry: the skin turned back on a ray from the section's centre)"] = not r_['EY7_pass'] and r_['EY7_roll_R'] > (1 + EY7_ROOM_TOL) * r_['EY7_roll_room_R']
        _m = form.orbit_margin()
        r_ = _with_roll(shape=lambda rho: np.where(np.abs(np.asarray(rho, float) - _m) < 0.5 * (_m - 1), 1.0, 0.0))
        PL['EY7 (the tissue a flat ring with walls: a washer)'] = not r_['EY7_pass'] and r_['EY7_roll_slope'] > EY7_SLOPE_MAX
        r_ = _with_roll(shape=lambda rho: np.clip(1 - np.abs(np.asarray(rho, float) - 1) / (2 * (_m - 1)), 0, 1))
        PL["EY7 (the tissue highest at the rim: a lip round the eye, the eye in a cup)"] = not r_['EY7_pass'] and r_['EY7_roll_rim_R'] > EY7_RIM_MAX
    return PL


def planted(C0, V0, VN0, form, rec):
    """each planted fault must be caught by its check."""
    run = lambda c, v: cage_checks(c, v, form, rec); PL = {}
    c = copy.deepcopy(C0); c['parts']['fins'] = c['parts']['fins'][1:]; PL['IC1 (fin removed)'] = not run(c, V0)['IC1_pass']
    c = copy.deepcopy(C0); c['parts']['eyes'] = 1; PL['IC1 (eye removed)'] = not run(c, V0)['IC1_pass']
    sk = next(i for i, t in enumerate(C0['ftag']) if t == 'body'); v_ = C0['faces'][sk][0]
    V = V0.copy(); V[v_] += 0.05 * VN0[v_]; PL['P4 (skin vertex pulled 5 % SL)'] = not run(C0, V)['P4_pass']
    PL['OP3 (same pull folds the skin)'] = not run(C0, V)['OP3_pass']
    c = copy.deepcopy(C0); te_ = set(_tail_edge(C0)[0]); cap = [i for i, (f, t) in enumerate(zip(c['faces'], c['ftag'])) if t == 'cap' or (t == 'body' and te_ & set(f))]
    keep = [i for i in range(len(c['faces'])) if i not in set(cap)]
    for key in ('faces', 'ftag', 'uv'): c[key] = [c[key][i] for i in keep]
    PL['P3 (the body\'s last band deleted: the tail open)'] = not run(c, V0)['P3_pass']
    c = copy.deepcopy(C0); c['eyes'] = [dict(e, r=e['r'] * 0.8, r_side=e.get('r_side', e['r']) * 0.8) for e in c['eyes']]; PL['EY1 (eye 20 % small)'] = not run(c, V0)['EY1_pass']
    # EA2: the eye shells aimed 25 deg further up, as when the aim was the rim's own plane on a head that falls away
    def tip(n, a_=math.radians(25)): n = np.array(n, float); h_ = math.hypot(n[0], n[2]); e_ = math.atan2(n[1], h_) + a_; return [n[0] / h_ * math.cos(e_), math.sin(e_), n[2] / h_ * math.cos(e_)]
    c = copy.deepcopy(C0); c['eyes'] = [dict(e, n=tip(e['n'])) for e in c['eyes']]; PL['EA2 (eyes aimed 25 deg further up)'] = not eye_aim_checks(c, V0, form, rec)['EA2_pass']
    # EA1: the head leaning in round the eye (narrower above it, wider below: no volume round the eye), the skin's slope steeper by tan 40 deg
    class Leaning:
        def __init__(s_, f): s_.f = f
        def __getattr__(s_, k): return getattr(s_.f, k)
        def z_on(s_, x, y): return s_.f.z_on(x, y) - math.tan(math.radians(40)) * (y - s_.f.eyy)
        def skin_ring(s_): return type(s_.f).skin_ring(s_)
    PL['EA1 (head leaning in round the eye)'] = not eye_aim_checks(C0, V0, Leaning(form), rec)['EA1_pass']
    # EA1, the other side: tissue that fills the head round the eye (wider above it, narrower below), the skin's slope less by tan 40 deg
    class Filled(Leaning):
        def z_on(s_, x, y): return s_.f.z_on(x, y) + math.tan(math.radians(40)) * (y - s_.f.eyy)
    r_ = eye_aim_checks(C0, V0, Filled(form), rec); PL['EA1 (head filled out round the eye by the builder)'] = r_['EA1_filled_by_builder'] and not r_['EA1_pass']
    # FM1 on the swelling round the eye: its run-out cut off square a third of the way (a step round the eye)
    f3 = copy.copy(form); t3 = form._tissue
    def cut(x, u, cab=None):
        x, u = np.broadcast_arrays(np.asarray(x, float), np.clip(np.asarray(u, float), -1, 1)); c_, a_, _ = form.sec(x)
        return np.where(np.hypot(x - form.ex, c_ + a_ * u - form.eyy) < 1.2 * form.er, t3(x, u), 1.0)
    f3._tissue = cut
    PL['FM1 (the swelling round the eye cut off square)'] = _orbit_crease(f3) > FM1_CREASE_MAX
    # EA3: the swelling's run-out carrying the eye's plane over its whole length (no fillet): it stands higher than the rim
    from . import form as _fo
    PL['EA3 planted baseline passes'] = orbit_brow(form)['EA3_pass']
    _sf = _fo.SWELL_FILLET
    try: _fo.SWELL_FILLET = 1e9; PL['EA3 (the eye\'s plane carried over the whole run-out: a brow bump over the orbit)'] = not orbit_brow(_fo.Form(rec))['EA3_pass']
    finally: _fo.SWELL_FILLET = _sf
    c = copy.deepcopy(C0); c['uv'] = [(np.array(u) * np.array([1, 1.6])).tolist() if i % 3 == 0 else u for i, u in enumerate(c['uv'])]
    PL['P5 (UV stretched 1.6x on 1/3 of faces)'] = not run(c, V0)['P5_pass']
    c = copy.deepcopy(C0); c['uv'][sk] = c['uv'][sk][::-1]; PL['P5 (one UV face folded)'] = run(c, V0)['P5_uv_folded_faces'] > 0
    c = copy.deepcopy(C0); gl = [i for i, t in enumerate(c['ftag']) if t == 'gill']; gl = set(gl[:len(gl) // 2])   # one passage removed
    keep = [i for i in range(len(c['faces'])) if i not in gl]
    for key in ('faces', 'ftag', 'uv'): c[key] = [c[key][i] for i in keep]
    PL['OP1 (one gill passage deleted)'] = not run(c, V0)['OP1_pass']
    deep = sorted(set(v for f, t in zip(C0['faces'], C0['ftag']) if t == 'cavity' for v in f) - set(v for f, t in zip(C0['faces'], C0['ftag']) if t in SKIN_TAGS for v in f))
    V = V0.copy(); V[deep[len(deep) // 2]] += np.array([0, 0, 0.2]); PL['OP2 (cavity vertex pushed out of the body)'] = not run(C0, V)['OP2_pass']
    # OP4: one tube ring behind the first oval widened by a third about its centre (a waist in front of it)
    PL['OP4 planted baseline passes'] = throat_taper(C0, V0)['OP4_pass']
    _tr = [r for r in C0['openings']['cavity_rows'][C0['openings'].get('mouth_lining_rows', 3):] if len(r) > 2]
    V = V0.copy(); _r = _tr[min(2, len(_tr) - 1)]; _c = V[_r].mean(0); V[_r] = _c + (V[_r] - _c) * 1.33
    PL['OP4 (a throat ring widened behind the first oval: the throat hidden behind a waist)'] = not throat_taper(C0, V)['OP4_pass']
    # OP5: the hole vertex nearest the floor moved onto the floor midline (a slot run down to the floor)
    PL['OP5 planted baseline passes'] = pharynx_floor(C0, V0)['OP5_pass']
    _gr = C0['openings'].get('gill_rows') or []
    if _gr:
        _ring = {v: k for k, r in enumerate(C0['openings']['cavity_rows']) for v in r}; _h = [v for v in _gr[0][-1] if v in _ring]
        _v = min(_h, key=lambda v: V0[v, 1] - V0[C0['openings']['cavity_rows'][_ring[v]]].mean(0)[1]); _rc = V0[C0['openings']['cavity_rows'][_ring[_v]]].mean(0)
        V = V0.copy(); _rad = np.linalg.norm(V0[_v, 1:] - _rc[1:]); _row = C0['openings']['cavity_rows'][_ring[_v]]; V[_v] = V0[_row[len(_row) // 2]] + [0, 0, 0.02 * _rad * np.sign(V0[_v, 2] - _rc[2])]      # (the midline as built: it lies on the tongue)
        PL['OP5 (a gill hole run down to the floor midline: a septum seen as black tabs)'] = not pharynx_floor(C0, V)['OP5_pass']
    from .pose import jaw_weights
    from .pose import triangles, self_intersections
    T_ = triangles(C0['faces']); base = self_intersections(V0, T_)[0]
    V = V0.copy(); cav = C0['openings']['cavity_rows'][3]; V[cav[len(cav) // 4]] += np.array([0, 0, 0.15])
    PL['GP0 (cavity vertex pushed through the cheek)'] = self_intersections(V, T_)[0] > base
    w = jaw_weights(C0, V0, rec); up = C0['openings']['mouth_rows'][1]
    for v in up[1:C0['openings']['jr'] - 1:2]: w[v] = 1.0       # upper-lip loop vertices wrongly bound to the jaw
    PL['GP1 (upper lip loop bound to the jaw)'] = not pose_checks(C0, V0, rec, jaw_w=w, sweep=False)['GP1_pass']
    ws = 0.5 + (jaw_weights(C0, V0, rec) - 0.5) * 0.6            # the gape smeared over the snout: lip tips at 0.2 and 0.8
    from .pose import stress as _stress
    PL['GP2 (no throat bar, the jaw faded round under its joint)'] = not _stress(C0, V0, rec, gape_steps=[], flare_steps=(), jaw_w=jaw_weights(C0, V0, rec, fade_end=170.0), hyoid=False)['GP2_pass']
    PL['GP3 (no throat bar: the chin drops, the floor behind it stays, a hump and a notch between)'] = not _stress(C0, V0, rec, gape_steps=[], flare_steps=(), hyoid=False)['GP3_pass'] if rec.get('hyoid') else True
    from .pose_head import protrusion_check
    PL['UJ1 (no upper jaw: the scissor mouth, the upper lip stays on the skull)'] = not protrusion_check(dict(C0, rig_fault='no_upper_jaw'), V0, rec)['UJ1_pass'] \
        if (rec.get('head_raw') or {}).get('jaw', {}).get('maxilla') else True
    PL['GP1 (jaw weight that opens the mouth by 60 % of the gape)'] = not pose_checks(C0, V0, rec, jaw_w=ws, sweep=False)['GP1_pass']
    from .pose import range_sweep, gape_target
    PL['SR1 (upper lip loop bound to the jaw)'] = range_sweep(C0, V0, rec, jaw_w=w, only=['gape'])['gape']['safe'] < gape_target(rec)
    c = copy.deepcopy(C0); bodyf = [i for i, t in enumerate(C0['ftag']) if t == 'body']; a_, b_ = (np.array(c['uv'][bodyf[i]]) for i in (0, 40))
    c['uv'][bodyf[0]] = (a_ + b_.mean(0) - a_.mean(0)).tolist()
    PL['P5 (one skin face laid over another in UV)'] = run(c, V0)['P5_uv_overlap_texels'] > 0
    yy, xx = np.mgrid[0:64, 0:64]; g = np.sin(xx / 5.0) * 0.5; nm = np.dstack([g, np.cos(yy % 32 / 4.0) * 0.3, np.ones((64, 64))])   # the same relief on both halves
    PL['P6 planted baseline passes'] = p6(nm, np.ones((64, 64), bool))['P6_pass']
    n2 = nm.copy(); n2[40:52, 10:30] = [0, 0, 1.0]
    PL['P6 (flat panel baked on one side only)'] = p6(n2, np.ones((64, 64), bool))['P6_sides_differ_share'] > P6_SIDE_MAX
    n2 = nm.copy(); n2[8:12, 10:20] = [0.3, 0, -0.95]; n2[40:44, 10:20] = [0.3, 0, -0.95]
    PL['P6 (patch baked from the inside, facing into the skin)'] = p6(n2, np.ones((64, 64), bool))['P6_backward_texels'] > P6_BACK_MAX * 64 * 64
    PL['P6 (flat normal map)'] = not p6(np.dstack([np.zeros((64, 64)), np.zeros((64, 64)), np.ones((64, 64))]), np.ones((64, 64), bool))['P6_pass']
    n2 = nm.copy(); n2[4:28, 0:8] = [1.2, 0, 1.0]; n2[36:60, 0:8] = [1.2, 0, 1.0]
    PL['P6 (a rim tilted 50 deg on both sides: the map carries the cage\'s shape)'] = p6(n2, np.ones((64, 64), bool))['P6_normal_z_p1'] < P6_Z_P1_MIN
    n2 = nm.copy()
    for y_, x_ in ((5, 5), (9, 20), (14, 40)): n2[y_, x_] = n2[y_ + 32, x_] = [0.9, 0.9, 0.3]
    PL['P6 (three specks left on each side)'] = p6(n2, np.ones((64, 64), bool))['P6_specks'] > P6_SPECKS_MAX
    flat_ = np.dstack([np.zeros((256, 256)), np.zeros((256, 256)), np.ones((256, 256))]); a_ = math.radians(15.2)
    PL['P6 rim planted baseline passes'] = rim_lean(C0, V0, VN0, flat_)['P6_rim_pass']
    PL['P6 (rim faces leaning 15 deg: lips shaded with the lining)'] = not rim_lean(C0, V0, VN0, flat_ * 0 + [math.sin(a_), 0, math.cos(a_)])['P6_rim_pass']
    if C0.get('walls'):
        PL['P6 wall planted baseline passes'] = rim_lean(C0, V0, VN0, flat_)['P6_wall_pass']
        a_ = math.radians(40.0)     # the form's bevel baked over a plate's wall (its faces tilted 35-58 deg at the 5th percentile, snapper)
        PL["P6 (a plate's wall baked from the form's bevel: the edge in the map a second time)"] = not rim_lean(C0, V0, VN0, flat_ * 0 + [math.sin(a_), 0, math.cos(a_)])['P6_wall_pass']
    _sk = [f for f, t in zip(C0['faces'], C0['ftag']) if t in SKIN_TAGS]; _sn = np.zeros_like(V0); _an = np.zeros_like(V0)
    for f, t in zip(C0['faces'], C0['ftag']):
        P_ = V0[f]; c_ = np.cross(P_[2] - P_[0], P_[3] - P_[1]) if len(f) == 4 else np.cross(P_[1] - P_[0], P_[2] - P_[0]); _an[f] += c_
        if t in SKIN_TAGS: _sn[f] += c_
    PL['P6 lip normal planted baseline passes'] = lip_normals(C0, V0, V0, _sn)['P6_lip_normal_pass']
    PL['P6 (lip normals averaged into the lining: the skin lit as turned into the opening)'] = not lip_normals(C0, V0, V0, _an)['P6_lip_normal_pass']
    if 'cavity' in C0['ftag']:
        PL['P6 roll planted baseline passes'] = rim_lean(C0, V0, VN0, flat_)['P6_roll_pass']
        a_ = math.radians(30.0)     # the outer lip baked over the roll (20-40 deg off its faces, grouper)
        PL["P6 (the lip's roll baked from the form: the outer lip's lean over it)"] = not rim_lean(C0, V0, VN0, flat_ * 0 + [math.sin(a_), 0, math.cos(a_)])['P6_roll_pass']
    from .form import Form
    PL['FM1 planted baseline passes'] = form_fair(form)['FM1_pass']
    r2 = copy.deepcopy(rec); xk = np.arange(0.0, form.XEND + 1e-9, 0.02); hw0 = np.array(rec['outline']['hw'])
    r2['outline']['hw'] = [[float(x_), float(max(np.interp(x_, hw0[:, 0], hw0[:, 1]) + (0.006 if i % 2 else -0.006) * (0 < i < len(xk) - 1), 0.0))] for i, x_ in enumerate(xk)]
    PL['FM1 (half-width rippled by 0.6 % SL from knot to knot)'] = form_fair(Form(r2))['FM1_ripple_deg'] > FM1_RIPPLE_MAX
    f2 = Form(rec); ph = np.linspace(0, np.pi, 361); c_, s_ = np.abs(np.cos(ph)), np.sin(ph)       # a rhombus: a corner on the flank
    f2.SECT = dict(x=np.array([0.5]), s=np.linspace(-1, 1, 3), w=np.array([[0.0, 1.0, 0.0]]), phi=ph, rho=(1 / (c_ + s_))[None],
                   drho=(-(np.where(ph < np.pi / 2, -s_, s_) + np.cos(ph)) / (c_ + s_) ** 2)[None])
    PL['FM1 (section with a corner on the flank)'] = form_fair(f2)['FM1_crease_deg'] > FM1_CREASE_MAX
    flat = np.dstack([np.zeros((64, 64)), np.zeros((64, 64)), np.ones((64, 64))]); n2 = nm.copy(); n2[:, 22:42] = [0, 0, 1.0]
    Hs = np.ones((64, 64)); Hn = Hs.copy(); Hn[:, 22:42] = 0
    PL['FM2 planted baseline passes'] = plate_fair(form)['FM2_pass']
    f3 = Form(rec)
    for p_ in f3.PLATES: p_['bevel'] = 0.0006                     # the old plates' edge: a wall rounded over 0.06 % SL
    PL['FM2 (plates cut off square at their free margins)'] = plate_fair(f3)['FM2_plate_slope_max'] > FM2_SLOPE_MAX
    f3 = Form(rec)
    for p_ in f3.PLATES: p_['buried'] = [l[:max(2, len(l) // 2)] for l in p_['buried']]      # half of each buried outline has no fade: a wall there
    PL['FM2 (a stretch of outline left out of the fade)'] = plate_fair(f3)['FM2_plate_slope_max'] > FM2_SLOPE_MAX
    # FM4: the crown's circle and the traced skull joined as a bare union, where the circle stands out of this record's skull at all
    from . import form as _fm
    PL['FM4 planted baseline passes'] = crown_groove(form)['FM4_pass']
    if form._crown is not None and (form._crown['K'] > 1.02).any():
        ce_ = _fm.CROWN_EYE      # (held to the gill cover, as it was when the bead was found: with the crown gone at the eye a round-headed fish has no stretch left for a groove)
        try: _fm.CROWN_DRAPE, _fm.CROWN_EYE = False, 9.0; g_ = crown_groove(Form(rec)); PL['FM4 (the crown a bead on the skull: a groove along the head)'] = not g_['FM4_pass'] and g_['FM4_groove_deg'] > 1.5 * crown_groove(form)['FM4_groove_deg']
        finally: _fm.CROWN_DRAPE, _fm.CROWN_EYE = True, ce_
    # FM3: the same record with a blunt traced front (2 % SL over and under the mouth tip at x = 0, the top view starting at a point), with and without the rules
    from . import form as _fm
    rb = copy.deepcopy(rec); tip_ = min(rb['mouth']['line'], key=lambda q: q[0])[1]
    rb['outline']['top'][0][1] = max(rb['outline']['top'][0][1], tip_ + 0.02); rb['outline']['bot'][0][1] = min(rb['outline']['bot'][0][1], tip_ - 0.02); rb['outline']['hw'][0][1] = 0.0
    PL['FM3 planted baseline passes'] = snout_fair(Form(rb))['FM3_pass'] and snout_fair(form)['FM3_pass']
    _cap, _rnd = _fm.NOSE_CAP, _fm.NOSE_ROUND
    try:
        _fm.NOSE_CAP = 0.0; PL['FM3 (blunt snout cut off square at x = 0)'] = snout_fair(Form(rb))['FM3_front_height_pctSL'] > 100 * FM3_FRONT_MAX
        _fm.NOSE_CAP, _fm.NOSE_ROUND = _cap, 0.0; PL['FM3 (snout a wedge seen from above: a knife edge down the front)'] = not snout_fair(Form(rb))['FM3_pass']
    finally: _fm.NOSE_CAP, _fm.NOSE_ROUND = _cap, _rnd
    PL['JW1 planted baseline passes'] = jaw_width_check(form)['JW1_pass']
    class _NoJaw(Form):
        def _jaw_profile(self, rec): return None
    if (rec.get('jaw') or {}).get('low'):        # (on the head traced 1.6 x wider: a trace already slim under the mouth is no box to find)
        rw = copy.deepcopy(rec); rw['outline']['hw'] = [[x_, 1.6 * w_] for x_, w_ in rw['outline']['hw']]
        PL['JW1 (head under the mouth left at the traced oval: a box round the lower jaw)'] = not jaw_width_check(_NoJaw(rw))['JW1_pass']
    else: PL['JW1 (head under the mouth left at the traced oval: a box round the lower jaw)'] = True
    class _Dented(Form):      # the jaw's round turned in under the lip and out again over the lower edge (the point-by-point jaw)
        def jaw_round(self, x, y, cab, n=None):
            z, below = Form.jaw_round(self, x, y, cab, n); t = np.clip((self._jaw_table()['ytop'](np.clip(x, *self._jaw['nX'])) - y) / 0.01, 0, 1)
            return z * (1 - 0.35 * np.sin(np.pi * t) ** 2), below
    PL['JW2 planted baseline passes'] = jaw_round_check(form)['JW2_pass']
    PL['JW2 (lower jaw dented under the lip: a horseshoe round the chin)'] = not jaw_round_check(_Dented(rec))['JW2_pass'] if form._jaw else True
    # head plates, lips, mouth loops and tail root as geometry
    pr = plate_rows_check(C0, V0, form); PL['PL1 planted baseline passes'] = pr['PL1_pass']
    rows_ = [p for p in C0.get('plate_rows') or [] if p.get('bevel')]
    if rows_:
        V = V0.copy(); p_ = next((p for p in rows_ if not p.get('open') and len(p['bevel']) == len(p['margin'])), rows_[0]); V[p_['bevel'][1:-1]] = V0[p_['margin'][1:-1]]
        if p_.get('open'):        # over an opening the 0.6.x edge is both rows on the outline
            b_ = np.array(p_['bevel'][1:-1], int); V[b_] = V[b_] - form.sd_body(V[b_])[:, None] * grad(form.sd_body, V[b_])
        PL["PL1 (a plate's bevel row laid on its margin: the plate's edge one soft swell)"] = not plate_rows_check(C0, V, form)['PL1_pass']
        if not p_.get('open'):
            V = V0.copy(); b_, m_ = (np.array(p_[k_][1:-1], int) for k_ in ('bevel', 'margin')); d_ = V0[b_] - V0[m_]
            bw_ = next((float(q['bevel']) for q in form.PLATES if q['name'] == p_['name']), 0.01)
            V[b_] = V0[b_] + 1.7 * bw_ * d_ / (np.linalg.norm(d_, axis=1, keepdims=True) + 1e-12)
            PL["PL1 (a plate's bevel row 1.7 bevels further from its margin: the step a ribbon)"] = not plate_rows_check(C0, V, form)['PL1_pass']
        o1_ = next((p for p in rows_ if p.get('open') and p.get('crest') and len(p['crest']) == len(p['margin'])), None)
        if o1_:
            V = V0.copy(); k_, m_ = (np.array(o1_[q][1:-1], int) for q in ('crest', 'margin')); V[k_] = V0[k_] + 0.006 * (V0[k_] - V0[np.array(o1_['bevel'][1:-1], int)]) / (np.linalg.norm(V0[k_] - V0[np.array(o1_['bevel'][1:-1], int)], axis=1, keepdims=True) + 1e-12) * -1
            PL["PL1 (the free edge's crest row 0.6 % SL in front of its margin: the edge a ribbon)"] = not plate_rows_check(C0, V, form)['PL1_pass']
        c = copy.deepcopy(C0); c['plate_rows'] = [p for p in c['plate_rows'] if p['name'] != 'gill cover']
        if C0.get('junctions') and any(p['name'] == 'gill cover' for p in C0['plate_rows']): PL['PL1 (no rows on the gill cover: its edge in the normal map only)'] = not plate_rows_check(c, V0, form)['PL1_pass']
    # the gill cover as one skin (GC1-GC3, critic loop round 4)
    gs_ = gill_skin_check(C0, V0, form, rec)
    for k_ in ('GC1', 'GC2', 'GC3'): PL[f'{k_} planted baseline passes'] = gs_[f'{k_}_pass']
    pre_ = [p for p in C0.get('plate_rows') or [] if p['name'] == 'preopercle']
    if pre_:      # round 3's preopercle: its rows shaded sharp and its margin sunk into a gap
        c = copy.deepcopy(C0); c['sharp'] = c.get('sharp', []) + [[int(a), int(b)] for p in pre_ for q in ('bevel', 'margin') for a, b in zip((p.get(q) or [])[:-1], (p.get(q) or [])[1:])]
        PL["GC1 (the preopercle's rows shaded sharp: flat strips, a separate plate)"] = not gill_skin_check(c, V0, form, rec)['GC1_pass']
        c = copy.deepcopy(C0); m_ = [int(v) for v in pre_[0]['margin'][1:-1]]; c['sink'] = sorted(set(c.get('sink', [])) | set(m_)); V = V0.copy(); V[m_] -= 0.0025 * VN0[m_]
        PL["GC1 (the preopercle's margin sunk into a gap: the dark line round a plate)"] = not gill_skin_check(c, V, form, rec)['GC1_pass']
    o2_ = [p for p in C0.get('plate_rows') or [] if p.get('open') and p.get('crest') and len(p['crest']) == len(p['margin']) == len(p['bevel'])]
    if o2_:       # round 3's bullnose: the fold's crest and margin lifted to the bone's height (r = half the bevel row's)
        V = V0.copy()
        for p in o2_:
            k_, m_, b_ = (np.array(p[q][1:-1], int) for q in ('crest', 'margin', 'bevel')); hb = form.sd_body(V0[b_])[:, None]
            for q_, f_ in ((k_, 0.79), (m_, 0.29)): nq = grad(form.sd_body, V0[q_]); V[q_] = V0[q_] + (f_ * hb - form.sd_body(V0[q_])[:, None]) * nq
        PL["GC2 (the free edge a bullnose as thick as the bone: a plate)"] = not gill_skin_check(C0, V, form, rec)['GC2_pass']
        V = V0.copy(); l_ = np.array([v for p in o2_ for v in p.get('lip') or [] if v >= 0], int)
        if len(l_):    # the body's lip 0.6 % SL behind the edge and 0.3 % SL under the skin: a slot
            V[l_] = V0[l_] + np.array([0.006, 0, 0]) - 0.003 * grad(form.sd_body, V0[l_])
            PL["GC3 (the body's lip 0.6 % SL back and 0.3 % SL sunk: the opening a black hole)"] = not gill_skin_check(C0, V, form, rec)['GC3_pass']
    ps_ = plate_stand(form); PL['PL2 planted baseline passes'] = ps_['PL2_pass']
    if ps_['PL2_plates']:
        f3 = Form(rec)
        for p_ in f3.PLATES:
            if p_.get('stand') is not None: p_['stand'] = (p_['stand'][0], np.zeros_like(p_['stand'][1]))
        PL['PL2 (the preopercle laid on the bare body beside the cover: flush with it along its margin)'] = not plate_stand(f3)['PL2_pass']
    PL.update(planted_surround(C0, V0, form))
    lr = lip_rows_check(C0, V0, form); PL['LP1 planted baseline passes'] = lr['LP1_pass']; PL['MO2 planted baseline passes'] = lr['MO2_pass']
    MR_ = C0['openings'].get('mouth_rows') or []
    if lr['LP1_lip_rows']:
        V = V0.copy(); V[MR_[2]] = 0.5 * (V0[MR_[1]] + V0[MR_[3]]); PL['LP1 (the fold behind the lips flattened: lips a painted band)'] = not lip_rows_check(C0, V, form)['LP1_pass']
        V = V0.copy(); j_ = C0['openings']['jr']; a_, f_, b_ = (V0[MR_[k_][j_]] for k_ in (1, 2, 3)); n_ = np.cross(V0[MR_[2][j_ + 1]] - V0[MR_[2][j_ - 1]], b_ - a_)
        n_ = n_ / (np.linalg.norm(n_) + 1e-18) * np.sign(n_ @ VN0[MR_[2][j_]] or 1.0); V[MR_[2][j_]] = 0.5 * (a_ + b_) - 1.5 * lr['LP1_fold_depth_median_pctSL'] / 100 * n_
        PL['LP1 (the fold kept whole round the mouth corner: a groove round a knob)'] = not lip_rows_check(C0, V, form)['LP1_pass']
        V = V0.copy(); V[MR_[1][j_]] = 0.5 * (V0[MR_[0][j_]] + V0[MR_[2][j_]])
        PL["LP1 (no rictal fold: the corner spoke level with the lips' ends, one band bent round the corner)"] = not lip_rows_check(C0, V, form)['LP1_pass']
    if getattr(form, 'LIPS', None) is not None:
        PL['LP2 planted baseline passes'] = lip_face(form)['LP2_pass']
        from . import form as form_m_; c_ = form_m_.LIP_CREST; form_m_.LIP_CREST = 0.05
        try: PL["LP2 (the fold cut from the mouth line on: no lip face in front of it)"] = not lip_face(form)['LP2_pass']
        finally: form_m_.LIP_CREST = c_
    if rec.get('maxilla'):
        from .pose import maxilla_swing, maxilla_weights
        PL['MX1 planted baseline passes'] = maxilla_swing(C0, V0, rec)['MX1_pass']
        PL['MX1 (the maxilla band turned whole over a still lower lip: no membrane at the corner)'] = not maxilla_swing(C0, V0, rec, weights=maxilla_weights(C0, V0, rec, hold=0.0, soft=0))['MX1_pass']
    if len(MR_) >= 3:
        jr_ = C0['openings']['jr']; j_ = max(jr_ // 2, 1); V = V0.copy(); ml_ = np.array(form.ml, float)
        V[MR_[1][j_], 1] = float(np.interp(V0[MR_[1][j_], 0], ml_[:, 0], ml_[:, 1])) - 0.004
        if ml_[0, 0] + 0.002 < V0[MR_[1][j_], 0] < ml_[-1, 0]: PL['MO2 (a first loop point across the mouth line: the torn mouth corner)'] = not lip_rows_check(C0, V, form)['MO2_pass']
    # FJ1-FJ5 (critic loop round 3): each gate catches the fault the critic named, planted on this fish's own cage
    fj = face_jaw_check(C0, V0, form)
    for k_ in ('FJ1', 'FJ2', 'FJ3', 'FJ4', 'FJ5'): PL[f'{k_} planted baseline passes'] = fj[f'{k_}_pass']
    arcs = _lip_arcs(C0, V0); L0 = list(C0['openings']['mouth_rows'][0])
    if arcs is not None:
        idx = {tuple(np.round(V0[v], 9)): v for v in L0}
        up = [idx[tuple(np.round(p_, 9))] for p_ in arcs[0]]
        # the V cut: each half of the upper lip a straight chord in plan from the tip to its widest point (r2's snapper and grouper)
        V = V0.copy(); k0 = int(np.argmin(np.abs(V0[up, 2])))
        for h_ in (up[:k0 + 1][::-1], up[k0:]):
            w_ = int(np.argmax(np.abs(V0[h_, 2]))); a_, b_ = V0[h_[0]], V0[h_[w_]]
            for v in h_[1:w_]:
                t_ = (V0[v, 0] - a_[0]) / max(b_[0] - a_[0], 1e-9); V[v, 2] = a_[2] + t_ * (b_[2] - a_[2]); V[v, 1] = a_[1] + t_ * (b_[1] - a_[1])
        r_ = face_jaw_check(C0, V, form)
        PL['FJ2 (the upper lip laid as straight chords from the tip to its widest point: the V cut)'] = not r_['FJ2_pass']
        PL['FJ5 (the upper lip laid as straight chords from the tip to its widest point: the V cut)'] = not r_['FJ5_pass']
        # a pinched tip: the upper lip's tip raised 0.6 % SL over its neighbours (the crumpled beak, the human lips' cupid's bow)
        V = V0.copy(); V[up[k0], 1] += 0.01; PL['FJ1 (the upper lip\'s tip pinched up 1 % SL)'] = not face_jaw_check(C0, V, form)['FJ1_pass']
    # the eye sunk 1 % SL into its socket (both shells moved in along the eye's axis): a step at the rim
    c = copy.deepcopy(C0)
    for e in c.get('eyes', []):
        n_ = np.array(e['n'], float); n_ /= np.linalg.norm(n_)
        for s_ in ('iris', 'cornea'):
            if e.get('shells', {}).get(s_): e['shells'][s_]['V'] = (np.array(e['shells'][s_]['V']) - 0.01 * n_).tolist()
    PL['FJ3 (the eye sunk 1 % SL into its socket)'] = not face_jaw_check(c, V0, form)['FJ3_pass']
    # a keel: the head's dorsal midline vertices raised 0.6 % SL (the knife ridge on top of the head)
    V = V0.copy(); hx = float(C0.get('head_end') or form.ring_x); mid = (np.abs(V0[:, 2]) < 1e-7) & (V0[:, 0] < hx) & (V0[:, 0] > form.ex - 2 * form.er)
    top = mid & (V0[:, 1] > np.array([float(form.sec(np.clip(x_, 0, form.XEND))[0]) for x_ in V0[:, 0]]))
    skin_v = set(v for f_, t_ in zip(C0['faces'], C0['ftag']) if t_ in ('body', 'mouth') for v in f_); top &= np.array([i in skin_v for i in range(len(V0))])
    V[top, 1] += 0.006; PL['FJ4 (the head\'s dorsal midline raised 0.6 % SL: a keel)'] = not face_jaw_check(C0, V, form)['FJ4_pass']
    PL['TL1 planted baseline passes'] = tail_close_check(C0, V0)['TL1_pass']
    te_, _ = _tail_edge(C0); te_ = np.array(te_, int); V = V0.copy()
    nb_ = sorted(set(v for f, t in zip(C0['faces'], C0['ftag']) if t == 'body' and set(te_.tolist()) & set(f) for v in f) - set(te_.tolist()))
    zz_ = float(np.abs(V0[nb_, 2]).max()) if nb_ else 0.01; V[te_, 2] = 4.0 * zz_      # the edge as wide as 4 x the ring in front of it
    PL['TL1 (the tail root left at the traced width: an open cup round the fin)'] = not tail_close_check(C0, V)['TL1_pass']
    tj_ = tail_join_check(C0, V0, form); PL['TJ1 planted baseline passes'] = tj_['TJ1_pass']
    xe_ = float(V0[te_, 0].mean())
    # the 0.7.0 stub: the peduncle carried at the section 3 % SL in front of the edge to the last ring before it, then closed on the edge
    V = V0.copy(); sk_ = sorted(set(v for f, t in zip(C0['faces'], C0['ftag']) if t == 'body' for v in f) - set(te_.tolist()))
    sk_ = np.array([v for v in sk_ if xe_ - 0.03 < V0[v, 0] < xe_ - 1e-6], int)
    if len(sk_):
        x3 = xe_ - 0.03; c3, a3, b3 = (float(np.ravel(q)[0]) for q in form.sec(np.array([x3]))[:3]); c_, a_, b_ = (np.ravel(q) for q in form.sec(np.clip(V0[sk_, 0], 0, form.XEND))[:3])
        V[sk_, 1] = c3 + (V0[sk_, 1] - c_) * a3 / np.maximum(a_, 1e-9); V[sk_, 2] = V0[sk_, 2] * b3 / np.maximum(b_, 1e-9)
    PL['TJ1 (the peduncle carried full to its last ring: a boxy stub)'] = not tail_join_check(C0, V, form)['TJ1_pass']
    # a flat rear face: the trailing edge pulled forward onto the ring in front of it
    sb_ = sorted(set(v for f, t in zip(C0['faces'], C0['ftag']) if t == 'body' for v in f) - set(te_.tolist()))
    V = V0.copy(); V[te_, 0] = float(V0[sb_, 0].max()) + 1e-4
    PL['TJ1 (the body cut off square: a flat rear face)'] = not tail_join_check(C0, V, form)['TJ1_pass']
    if (C0.get('fins') or {}).get('caudal'):
        c = copy.deepcopy(C0); FV_ = np.array(c['fins']['caudal']['V'], float); FV_[:, 0] += (xe_ - FV_[:, 0].min()) - 0.002; c['fins']['caudal']['V'] = FV_.tolist()
        PL['TJ1 (the caudal glued onto the body\'s end: rays start at the skin)'] = not tail_join_check(c, V0, form)['TJ1_pass']
    gj_ = head_join_check(C0, V0, form, rec); PL['GJ1 planted baseline passes'] = gj_['GJ1_pass']
    o_ = next((p for p in C0.get('plate_rows') or [] if p.get('open') and p.get('crest')), None)
    if o_:
        # the round 0 edge: the margin up at its bevel row's height, the crest flat beside it, both rows sharp: a knife corner
        b_, k_, m_ = (np.array(o_[q][1:-1], int) for q in ('bevel', 'crest', 'margin')); V = V0.copy(); n_ = grad(form.sd_body, V0[b_])
        hb_ = form.sd_body(V0[b_])[:, None]; V[m_] = V0[m_] + (hb_ - form.sd_body(V0[m_])[:, None]) * n_; V[k_] = 0.5 * (V0[b_] + V[m_])
        c = copy.deepcopy(C0); c['sharp'] = c['sharp'] + [[int(a), int(b)] for r_ in (o_['bevel'], o_['margin']) for a, b in zip(r_[:-1], r_[1:])]
        PL['GJ1 (the gill cover\'s edge a knife corner over a flat top: a thin blade)'] = not head_join_check(c, V, form, rec)['GJ1_pass']
        # the cover's margin pushed into the trunk: the head a shell through the body
        V = V0.copy(); V[m_] = V0[m_] - 0.012 * grad(form.sd_body, V0[m_]) + np.array([0.006, 0, 0])
        PL['GJ1 (the cover\'s edge pushed through the trunk: crossing skins)'] = not head_join_check(C0, V, form, rec)['GJ1_pass']
    # a needle: a plain skin vertex in the head pulled 95 % of the way onto its neighbour
    des_ = set(int(v) for p in C0.get('plate_rows') or [] for q in ('bevel', 'crest', 'margin', 'gap', 'shoulder', 'lip') for v in (p.get(q) or []) if v is not None)
    hb2 = next((f for f, t in zip(C0['faces'], C0['ftag']) if t == 'body' and len(f) == 4 and 0.1 < V0[f, 0].mean() < 0.2 and not des_ & set(f)), None)
    if hb2:
        V = V0.copy(); V[hb2[1]] = V0[hb2[1]] + 0.95 * (V0[hb2[2]] - V0[hb2[1]]) + 0.0
        PL['GJ1 (a needle triangle in the head: a vertex pulled onto its neighbour)'] = not head_join_check(C0, V, form, rec)['GJ1_pass']
    om_ = open_margin_check(C0, V0, form)
    if om_['PL3_rows']:
        PL['PL3 planted baseline passes'] = om_['PL3_pass']; o_ = next(p for p in C0['plate_rows'] if p.get('open'))
        V = V0.copy(); m_ = np.array((o_.get('crest') or o_['margin'])[1:-1], int); V[m_] = V0[m_] - form.sd_body(V0[m_])[:, None] * grad(form.sd_body, V0[m_])
        PL["PL3 (the gill cover's edge left at its outline's height: the plate slopes down to the flap, a crease)"] = not open_margin_check(C0, V, form)['PL3_pass']
        mm_ = np.array(o_['margin'][1:-1], int); lp_ = np.array(o_['lip']); l_ = np.array([v for v in lp_ if v >= 0], int)
        # moved in along the bare body's normal (the frame PL3 reads in): along the cage's vertex normal the lip landed 0.06 % SL behind
        # the margin where the pectoral's fleshy base (form 'pectoral base') tilts the skin behind the slit (r2 snapper): no closed slit
        V = V0.copy(); q_ = V0[mm_[lp_ >= 0]]; V[l_] = q_ - 0.0012 * grad(form.sd_body, q_)
        PL['PL3 (the slit closed under the flap: no shadow gap)'] = not open_margin_check(C0, V, form)['PL3_pass']
        V = V0.copy(); V[l_] = V0[l_] + np.array([0.006, 0, 0])
        PL['PL3 (the body\'s lip 0.6 % SL behind the edge: a black slot)'] = not open_margin_check(C0, V, form)['PL3_pass']
    lc_ = limb_check(C0, V0, form)
    if lc_['PL4_limbs']:
        PL['PL4 planted baseline passes'] = lc_['PL4_pass']; s_ = next(p for p in C0['plate_rows'] if p.get('shoulder'))
        V = V0.copy(); q_ = np.array(s_['shoulder'], int); V[q_] = V0[q_] - form.sd_body(V0[q_])[:, None] * grad(form.sd_body, V0[q_])
        PL["PL4 (the preopercle a wedge run out into the cheek: its margin a cut, not a limb)"] = not limb_check(C0, V, form)['PL4_pass']
    pc_ = preop_limbs_check(C0, V0, form)
    if 'PL5_cover' in pc_:
        PL['PL5 planted baseline passes'] = pc_['PL5_pass']; c = copy.deepcopy(C0); c['preop_rows_expected'] = True
        if 'lower+1' in pc_['PL5_cover']:       # the lower limb left to the bake: the margin rows down the upright limb alone (head round 5)
            from .cage.plates import upright as up_
            u_ = np.asarray(up_(form.preop), float)
            for p in c['plate_rows']:
                if p['name'] == 'preopercle':
                    p['margin'] = [v for v in p['margin'] if np.min(np.linalg.norm(u_ - V0[v, :2], axis=1)) <= 2 * PL5_TOL]
            PL["PL5 (the preopercle's lower limb in the bake only: margin rows down the upright limb alone, a slit)"] = not preop_limbs_check(c, V0, form)['PL5_pass']
        else:
            c['plate_rows'] = [p for p in c['plate_rows'] if p['name'] != 'preopercle']
            PL['PL5 (no preopercle rows: its margin in the bake only)'] = not preop_limbs_check(c, V0, form)['PL5_pass']
    mr_ = maxilla_reach(form, rec)
    if 'MX2_reach_behind_corner_pctSL' in mr_:
        PL['MX2 planted baseline passes'] = mr_['MX2_pass']
        from . import form as form_m_; e_ = form_m_.MAXILLA_TAIL_MIN; form_m_.MAXILLA_TAIL_MIN = 9.0
        try: PL['MX2 (the maxilla ended on the mouth corner: no plate over the lower jaw behind it)'] = not maxilla_reach(Form(rec), rec)['MX2_pass']
        finally: form_m_.MAXILLA_TAIL_MIN = e_
    if any(n.get('laid') for n in C0.get('nostrils') or []):
        PL['NO1 planted baseline passes'] = nostril_check(C0, V0, form, rec)['NO1_pass']; n_ = next(n for n in C0['nostrils'] if n['laid'])
        V = V0.copy(); V[n_['floor']] += n_['depth'] * VN0[n_['floor']]; PL['NO1 (a nostril pit filled: a flat dot)'] = not nostril_check(C0, V, form, rec)['NO1_pass']
        c = copy.deepcopy(C0); c['nostrils'] = [dict(n, laid=False) if n['side'] < 0 else n for n in c['nostrils']]
        PL['NO1 (nostrils on one side only)'] = not nostril_check(c, V0, form, rec)['NO1_pass']
        V = V0.copy(); V[n_['rim'] + n_['floor'], 0] += 2.0 * n_['r']; PL['NO1 (a nostril two radii off the record point)'] = not nostril_check(C0, V, form, rec)['NO1_pass']
        c = copy.deepcopy(C0); c['openings']['eye_tissue'] = sorted(set(c['openings'].get('eye_tissue') or []) | set(n_.get('cell') or []))
        PL["NO1 (a nostril cut into the eye's soft tissue roll: its cell's corners on the roll's loops, eyes round 4's first build)"] = not nostril_check(c, V0, form, rec)['NO1_pass']
        if n_.get('cell'):
            V = V0.copy(); V[n_['cell'][0]] += 0.004 * VN0[n_['cell'][0]]; PL["NO1 (a nostril's cell bent under its rim: a crease from the rim to the corner)"] = not nostril_check(C0, V, form, rec)['NO1_pass']
    PL['MO1 planted baseline passes'] = lip_meet(C0, V0)['MO1_pass']
    V = V0.copy(); r0 = C0['openings'].get('cavity_rows') or [[]]; n_ = len(r0[0])
    if n_ > 8:       # the upper lip's points pushed out 0.4 % SL from the lower lip's chords (the old sparse-lower-lip slit)
        up_ = [v for v in r0[0][1:n_ // 4]]; V[up_, 2] += np.sign(V[up_, 2]) * 0.004
        PL['MO1 (upper lip standing out over the lower: blocks along the closed slit)'] = not lip_meet(C0, V)['MO1_pass']
    class _EndsOnJoint(Form): _jaw_ends_on_joint = True
    has_md = any(p['name'] == 'mandible' for p in getattr(form, 'PLATES', []))     # (no ridge plate: the jaw is the form's shell, nothing to end)
    PL['FM3 (lower jaw ridge ended on the joint: a pit before the gill cover)'] = snout_fair(_EndsOnJoint(rec)).get('FM3_jaw_end_share', 0.0) < FM3_JAW_END_MIN if has_md else True
    sk_ = np.zeros((64, 64, 3)) + [0.45, 0.42, 0.30]
    PL['EX9 planted baseline passes'] = rim_colour(C0, sk_, sk_.copy())['EX9_pass']
    PL['EX9 (lining mucosa pink right from the rim)'] = not rim_colour(C0, sk_, np.zeros((64, 64, 3)) + [0.62, 0.42, 0.40])['EX9_pass']
    PL['EX10 planted baseline passes'] = cavity_wall_colour(C0, np.zeros((64, 64, 3)) + [0.62, 0.42, 0.40])['EX10_pass']
    PL['EX10 (gill red on the wall of the mouth)'] = not cavity_wall_colour(C0, np.zeros((64, 64, 3)) + [0.52, 0.235, 0.225])['EX10_pass']
    _ao = np.tile(np.linspace(1.0, 0.15, 64), (64, 1)); _rs = np.random.RandomState(3)
    PL['EX12 planted baseline passes'] = passage_shade(C0, np.zeros((64, 64, 3)) + [0.42 * 0.3, 0.05 * 0.3, 0.05 * 0.3])['EX12_pass']
    PL['EX12 (gill passage in its full stand-in red, lit by any light)'] = not passage_shade(C0, np.zeros((64, 64, 3)) + [0.42, 0.05, 0.05])['EX12_pass']
    PL['EX11 planted baseline passes'] = lining_light(C0, np.sqrt(_ao))['EX11_pass']
    PL['EX11 (lining lit with the mouth shut: all floor)'] = not lining_light(C0, np.full((64, 64), 0.15) ** 0.5)['EX11_pass']
    PL['EX11 (dither in the lining occlusion)'] = not lining_light(C0, np.sqrt(np.where(_rs.rand(64, 64) < 0.05, 0.15, _ao)))['EX11_pass']
    PL['P6 naked trunk (no relief in the height map) may bake flat'] = p6(n2, np.ones((64, 64), bool), Hn)['P6_pass']
    PL['P6 (scaled trunk baked flat)'] = not p6(n2, np.ones((64, 64), bool), Hs)['P6_pass']
    PL['P6 (flat normal map on naked skin all over)'] = not p6(flat, np.ones((64, 64), bool), np.zeros((64, 64)))['P6_pass']
    PL['P1 (40k tris)'] = not export_checks('/nonexistent', dict(tris_total=40000, bones=10))['P1_pass']
    good = dict(EX1_gape_max_err_pctSL=0.001, EX1_gape_moved_pctSL=6.0, EX2_flare_max_err_pctSL=0.001, EX2_flare_moved_pctSL=2.0,
                interior_faces=10, lods=dict(LOD1=dict(tris=1, interior_tris=0, meshes=1, surfaces=2, open_edges=0, socket_depth=0.1),
                                             LOD2=dict(tris=1, interior_tris=0, meshes=1, surfaces=2, open_edges=0, socket_depth=0.1)),
                far=dict(cap_rgb=[30.3, 22.0, 21.2], shared=dict(LOD1=list(FL_FILES), LOD2=list(FL_FILES))),
                clips=dict(swim_loop={}, breathe_loop={}, gape={}, flare={}), swim_loop_closure_BL=0.0,
                collision=dict(hulls=5, coverage=1.0, hull_over_form_volume=1.2), eye_tris_per_eye=72, eye_tris_per_eye_lod1=16, eye_share_of_lod0=0.017,
                eye_materials=dict(eye=dict(extensions=[], alphaMode='OPAQUE', extras=True), cornea=dict(extensions=[], alphaMode='BLEND', extras=True)),
                lod_chain=dict(levels=[dict(lod=0, tris=8000, from_m=0.0), dict(lod=1, tris=2000, from_m=5.0, tris_built=1950), dict(lod=2, tris=500, from_m=10.0, tris_built=490)]),
                swim_extras=dict(wave=dict(amplitude_envelope_BL=[[0, 0.02, 0.0]], lam_BL=1.0, envelopes_by_speed=[{}, {}]), beat_law={}, clips={}),
                fin_backlight=dict(share=0.45, rgb=[0.3, 0.28, 0.2], cull='disabled'), lining_lighting=dict(direct=False, specular=0.0))
    ex = lambda **kw: ex_checks('/nonexistent', {**good, **kw})
    PL['EX planted baseline passes'] = all(ex()[k] for k in ('EX1_pass', 'EX2_pass', 'EX3_pass', 'EX4_pass', 'EX5_pass', 'EX6_pass', 'EX7_pass', 'EX8_pass', 'EX13_pass', 'EX14_pass', 'EX15_pass',
                                                             'FL1_pass', 'FL2_pass', 'FL3_pass', 'FL4_pass'))
    _lv = lambda **kw: dict(LOD1=dict(good['lods']['LOD1'], **kw), LOD2=good['lods']['LOD2'])
    PL['FL1 (a far LOD of 9 meshes on 4 materials, the pre-EXP-LOD-1 export)'] = not ex(lods=_lv(meshes=9, surfaces=4))['FL1_pass']
    PL['FL2 (a far LOD keeping the mouth lining)'] = not ex(lods=_lv(interior_tris=120))['FL2_pass']
    PL['FL2 (an opening left uncapped: the head see-through at the gape)'] = not ex(lods=_lv(open_edges=13))['FL2_pass']
    PL['FL2 (the eye socket left deep under the flat disc: a dark wall beside it)'] = not ex(lods=_lv(socket_depth=0.57))['FL2_pass']
    PL['FL2 (the flat eye on its head)'] = not ex(lods=_lv(eye_upright=-1.0))['FL2_pass']
    PL['FL2 (the lid of the eye socket in front of the flat eye: a brow over it)'] = not ex(lods=_lv(socket_lid=0.082))['FL2_pass']
    PL['FL3 (each far GLB embedding its own maps)'] = not ex(far=dict(good['far'], shared=dict(LOD1=['<embedded>'], LOD2=list(FL_FILES))))['FL3_pass']
    PL['FL4 (caps the lit lining colour: brown planes in an open mouth)'] = not ex(far=dict(good['far'], cap_rgb=[84.1, 65.5, 63.8]))['FL4_pass']
    PL['FL5 planted baseline passes'], PL['FL5 (an atlas with black past the skin and beside the eye patch)'] = [
        all(v >= FL_MIP_MIN for v in far_mips(*_far_atlas(fill)).values()) == fill for fill in (True, False)]
    _foot = lambda metal: Image.fromarray(np.dstack([np.full((64, 128), v, np.uint8) for v in (255, 77, metal)])); PL['FL6 (a silver fin foot whose mirror the far atlas dropped)'] = far_foot(_foot(90), _foot(90)) == 1 and far_foot(_foot(90), _foot(0)) < 1 - FL_FOOT_TOL
    PL['EX14 (mouth lining lit by the lamps through the head: blocks along the closed slit)'] = not ex(lining_lighting=None)['EX14_pass']
    PL['EX14 (mouth lining reflecting the sky inside the head)'] = not ex(lining_lighting=dict(direct=False, specular=0.5))['EX14_pass']
    PL['EX13 (fin material without translucency: its shaded side goes black)'] = not ex(fin_backlight=None)['EX13_pass']
    PL['EX13 (fins culled on their back face)'] = not ex(fin_backlight=dict(share=0.45, rgb=[0.3, 0.28, 0.2], cull='back'))['EX13_pass']
    PL["EX8 (the maker's first eye: iris, lens ball and cornea, 126 triangles an eye)"] = not ex(eye_tris_per_eye=EYE_TRIS_FIRST_PORT)['EX8_pass']
    PL["EX8 (round 2's first eye: a lens dome of three rings, 80 triangles an eye)"] = not ex(eye_tris_per_eye=80)['EX8_pass']
    PL['EX8 (the old eye: 37,440 triangles an eye)'] = not ex(eye_tris_per_eye=EYE_TRIS_OLD, eye_share_of_lod0=0.9)['EX8_pass']
    PL['EX8 (LOD1 keeps the LOD0 eye)'] = not ex(eye_tris_per_eye_lod1=72)['EX8_pass']
    PL['EX8 (eyes 5 % of a small fish)'] = not ex(eye_share_of_lod0=0.05)['EX8_pass']
    PL['EX15 (cornea as KHR transmission: opaque in Godot)'] = not ex(eye_materials=dict(eye=dict(extensions=[], alphaMode='OPAQUE', extras=True), cornea=dict(extensions=['KHR_materials_transmission'], alphaMode='OPAQUE', extras=True)))['EX15_pass']
    PL['EX15 (eye materials without their extras: the shine set lost)'] = not ex(eye_materials=dict(eye=dict(extensions=[], alphaMode='OPAQUE', extras=False), cornea=dict(extensions=[], alphaMode='BLEND', extras=True)))['EX15_pass']
    PL.update(planted_eyes(C0, V0))
    c = copy.deepcopy(C0)
    for e in c['eyes']: e['optics'] = dict(e['optics'], cornea_sag_R=0.7)          # the old builds' dome: 0.66-0.77 eye radii on every species
    PL['EY2 (cornea a dome 0.7 eye radii high: goggles)'] = not eyeball_checks(c)['EY2_pass']
    c = copy.deepcopy(C0)
    for e in c['eyes']: e['optics'] = dict(e['optics'], cornea_sag_R=0.28)         # 0.7.0 round 1: the window as high as the globe's own front (0.25-0.30)
    PL["EY2 (cornea as high as the globe's front, 0.28 eye radii: a bubble eye)"] = not eyeball_checks(c)['EY2_pass']
    c = copy.deepcopy(C0); c['eye'] = dict(c.get('eye') or {}, pupil=0.47)         # round 2: a pupil read on photos, built 2 % wider than the whole DEFAULT lens
    for e in c['eyes']: e['optics'] = dict(e['optics'], pupil_r=1.02 * max(e['optics']['lens_r'], 0.5 * e['r']))
    PL['EY2 (a stated pupil of 0.47 eye radii widened to hold a DEFAULT lens)'] = not eyeball_checks(c)['EY2_pass']
    PL['EX1 (jaw skinned off the stress pose by 0.5 % SL)'] = not ex(EX1_gape_max_err_pctSL=0.5)['EX1_pass']
    PL['EX2 (covers never move)'] = not ex(EX2_flare_moved_pctSL=0.0)['EX2_pass']
    PL['EX3 (the mouth interior lost at LOD0)'] = not ex(interior_faces=0)['EX3_pass']
    PL['EX4 (swim loop does not close)'] = not ex(swim_loop_closure_BL=0.01)['EX4_pass']
    PL['EX5 (one rigid hull for a bending body)'] = not ex(collision=dict(hulls=1, coverage=1.0, hull_over_form_volume=1.1))['EX5_pass']
    PL['EX6 (no swim settings in the glTF)'] = not ex(swim_extras=None)['EX6_pass']
    PL['EX7 (LOD1 only 2 x fewer triangles than LOD0)'] = not ex(lod_chain=dict(levels=[dict(lod=0, tris=8000, from_m=0.0), dict(lod=1, tris=2000, from_m=5.0, tris_built=4000)]))['EX7_pass']
    PL['EX6 (one speed only, no envelopes to blend)'] = not ex(swim_extras=dict(wave=dict(amplitude_envelope_BL=[[0, 0.02, 0.0]], lam_BL=1.0, envelopes_by_speed=[{}]), beat_law={}, clips={}))['EX6_pass']
    PL.update(planted_fins(C0, form, rec)); PL.update(planted_pectoral(C0, V0, form, rec))
    return PL


def rig_check(C, V, rec, record_path, planted=False):
    """RG1-RG3 from the cage: the rig's bones and weights (rig.py) through the swim clip (swim_clip.py). planted: also the faults."""
    import shutil
    from . import rig, swim_clip
    from .shape import load
    raw = load(record_path)
    if shutil.which('node') is None or not raw.get('body', {}).get('motion'):
        return dict(RG_note='not measured: ' + ('node is not installed' if shutil.which('node') is None else 'the record has no gait (body.motion)'))
    def run(c=C, fin_fault=None, clip_fault=None):
        bl = rig.bones(c, V, rec) + rig.fin_bones(c); W, _ = rig.weights(c, V, rec)
        return swim_clip.rig_checks(C, V, W, bl, swim_clip.clips(c, V, raw, bl, fin_fault=clip_fault), fin_fault=fin_fault)
    try: R = run()
    except KeyError as e: return dict(RG_note=f'not measured: the record has no full gait (body.motion lacks {e})')
    R['RG_bones'] = len(rig.bones(C, V, rec) + rig.fin_bones(C))
    if planted:
        R['RG_planted'] = {'RG planted baseline passes': R['RG_pass'],
                           'RG1 (bones evenly from the snout, weights blended across the skull)': not run(dict(C, rig_fault='even'))['RG1_pass'],
                           'RG2 (a paired fin all on its root bone)': not run(fin_fault='rigid')['RG2_pass'],
                           'RG3 (the caudal fin all on its root bone)': not run(fin_fault='rigid')['RG3_pass'],
                           'RG2, RG3 (fin chains that do not trail: boards)': not (lambda r: r['RG2_pass'] or r['RG3_pass'])(run(clip_fault='board'))}
        if any('edge_lean' in r for r in R.get('RG4_median', {}).values()):
            R['RG_planted']['RG4 (back and belly fins that only follow the spine)'] = not run(fin_fault='rigid')['RG4_pass']
        if 'PR6_pass' in R:
            R['RG_planted']['PR6 (the pectoral fan never opens: no stroke, rays held)'] = not run(clip_fault='nofold')['PR6_pass']
            R['RG_planted']['PR7 (fins as boards: the margin rides the body)'] = not run(clip_fault='board')['PR7_pass']
    return R


FACE_CALM = 0.8     # CT2: grown-mark cover within 3 eye radii at most 0.8 of the flank's (calmer, not equal: critique 4 Dec) (Gary 21 Nov: the face is the focal point, the coat calmer
                    # near it; soft rule: a record that wants a bold face says regions.head.calm 0 and is listed, not failed)
CT6_H = 0.0035      # CT6: sample spacing for the locality test (SL): grow_rd.js HMAX_SL, the coarsest soft-layer spacing (locality holds at any spacing)
CT6_MARGIN = 0.02   # CT6: points this far (SL) behind the head's end must not move when the head does (dart acceptance may cascade a few spacings)
FIN_SHARE = 0.1     # CT3: a fins-true layer's mean cover on the fins at least this share of its flank cover (r18: an unpainted fin). Low:
                    # fin marks grow at 0.8 of the body wavelength (r11 fin region), so a fully spotted fin covers less (grouper 0.17); absent = 0


def coat_checks(out, rec, raw, stats=None):
    """CT1 every fin has its own record colour (paint.fins.<fin>.lab; a fallback to fins.all or the back is listed); CT2 face calm;
    CT3 a layer the record grows onto the fins reaches the fin atlas. stats: coat_stats.json (maps.py) or a planted copy."""
    R = {}; RR = raw.get('record', raw); FI = (RR.get('paint') or {}).get('fins') or {}
    keys = ['caudal'] + [m['name'] for m in rec['fins'].get('median', [])] + [k for k in ('pectoral', 'pelvic') if k in rec['fins']]
    ALIAS = {'dorsal1': ('dorsal1', 'dorsal'), 'dorsal2': ('dorsal2', 'dorsal')}     # record.py fins_rgb reads a single 'dorsal' for both
    fb = [k for k in keys if not any(isinstance(FI.get(a), dict) and FI[a].get('lab') for a in ALIAS.get(k, (k,)))]
    # a record that measured no fin falls back on purpose (listed); one that measured some must cover every fin (r18: the spiny dorsal missed)
    R['CT1_fin_colour_fallback'] = fb; R['CT1_pass'] = not fb or len(fb) == len(keys)
    if stats is None:
        sp = os.path.join(out, 'coat_stats.json'); stats = json.load(open(sp)) if os.path.exists(sp) else {'layers': []}
    calm = (((RR.get('paint') or {}).get('plan') or {}).get('regions') or {}).get('head', {}).get('calm', None)
    f2, f3 = [], []
    for i, L in enumerate(stats['layers']):
        # unoriented classes only: bars and lines are allowed to lead the eye in (the face lead, Gary 21 Nov: "or patterns that lead the eye
        # to it"); a layer with areas false (record exception, no regions) or regions.head.calm 0 is listed, not failed
        if L.get('face') is not None and L.get('flank') and L['cls'] not in ('bars', 'lines'):
            r = L['face'] / max(L['flank'], 1e-6); R[f'CT2_face_over_flank_{i}_{L["cls"]}'] = round(r, 3)
            if r > FACE_CALM:
                if calm == 0 or L.get('areas') is False: R.setdefault('CT2_listed', []).append(i)
                else: f2.append(i)
        if L.get('fins') and L.get('flank'):
            r = (L.get('fin') or 0.0) / max(L['flank'], 1e-6); R[f'CT3_fin_over_flank_{i}_{L["cls"]}'] = round(r, 3)
            if r < FIN_SHARE: f3.append(i)
    # CT4: where the record measured how the marks share out between head and flank (paint.marks[].head_over_flank [lo, hi], pooled photos),
    # the built share lands in that range (r18: specks too many on the trevally head; measured 0.30, IQR 0.23-0.61)
    f4 = []; GL = [m for m in ((RR.get('paint') or {}).get('marks') or []) if isinstance(m, dict) and m.get('kind') == 'grown']
    for i, L in enumerate(stats['layers']):
        rng = GL[i].get('head_over_flank') if i < len(GL) else None
        if rng and L.get('head') is not None and L.get('flank'):
            r = L['head'] / max(L['flank'], 1e-6); R[f'CT4_head_over_flank_{i}'] = [round(r, 3), rng]
            if not (rng[0] <= r <= rng[1]): f4.append(i)
    # CT5: built spot diameter (median, coat_stats) within 30 % of the record's size_SL (export r18: specks drawn ~1.6x the measured size).
    # 5 Dec: each mark by its own skin area (maps.mark_diameter), on a draw that a head round no longer re-rolls (CT6); limit unchanged
    f5 = []
    for i, L in enumerate(stats['layers']):
        sz = GL[i].get('size_SL') if i < len(GL) else None
        # a scale-seated mark (seat "scale", round 6) is whole scales: it is at least one scale's plate across (maps.seat_scales)
        if sz and (L.get('seat') or {}).get('scale_d_SL'): sz = max(float(sz), float(L['seat']['scale_d_SL']))
        if sz and L.get('diameter_SL'):
            r = L['diameter_SL'] / float(sz); R[f'CT5_diameter_over_record_{i}'] = round(r, 3)
            if not (0.7 <= r <= 1.3): f5.append(i)
    R['CT5_pass'] = not f5
    R['CT2_pass'] = not f2; R['CT3_pass'] = not f3; R['CT4_pass'] = not f4
    # TX1 (Gary's Ptex idea, 4 Dec): the face gets at least 3/4 of uv.FACE_TEXELS times the flank's texels per SL^2 (median, coat_stats texels)
    from .uv import FACE_TEXELS
    TX = stats.get('texels') or {}
    if TX.get('face') and TX.get('flank'):
        R['TX1_face_over_flank_texels'] = round(TX['face'] / TX['flank'], 3); R['TX1_pass'] = R['TX1_face_over_flank_texels'] >= 0.75 * FACE_TEXELS
    return R


# round 6 coat gates (critic loop round 6: the coat; Fable 11 Dec C-a 9/20, C-b 7/20; export r19 item 5). Pass numbers written before the build.
CC1_DE = 15.0       # a measured fin's colour as seen (membrane over a dark L* 20 and a light L* 80 background, by its alpha) within this CIE76
                    # dE of the record's lab (photo IQR on the trevally caudal ~ dE 15); a see-through fin's (record translucent) own colour
CC2_SHARE = 0.7     # a dark mark's built contrast against the ground it lies on reaches this share of the record's (record lab vs that ground)
CC2_L_OVER = 6.0    # and its built L* is at most this over the record's lab L*
CC3_PARTIAL = 0.2   # a scale-seated layer: at most this share of its marked scales only partly covered (a disc cuts most of the scales it touches)
CC4_DE = 8.0        # the back band's ground (hs 0.5..0.8, x 0.3..0.75, before marks) within this dE of the record's back lab (photo IQR L* 41.5..58.6)
CC5_DE = 5.0        # across the gill opening, colour change per 0.01 SL (mean Lab of 0.005 SL bins, two bins apart, belly and back sides) at most this
CC5_MAT = 0.06      # and metalness / roughness change per 0.01 SL at most this
CC6_SHARE = 0.002   # share of whole-relief texels with a neighbour step over maps.STEP_MAX of a scale's step (a hard, stair-stepped edge)


def _de(a, b): return float(np.linalg.norm(np.asarray(a, float) - np.asarray(b, float)))


def _lab_of_lin(c):
    from .maps import lab_rows
    return lab_rows(np.asarray(c, float)[None])[0]


def gill_steps(gp):
    """worst colour (dE76) and material change per 0.01 SL across the gill opening: bins two apart (0.01 SL), compared on the height bands both
    carry (maps.gill_profile), averaged over those bands (count-weighted)."""
    worst = [0.0, 0.0]; n = 0
    for side, rows in gp.items():
        for (_, A), (_, B) in zip(rows, rows[2:]):
            pairs = [(a, b) for a, b in zip(A, B) if a is not None and b is not None]
            if not pairs: continue
            w = np.array([min(a[5], b[5]) for a, b in pairs], float)
            de = np.array([_de(a[:3], b[:3]) for a, b in pairs]); dm = np.array([max(abs(a[3] - b[3]), abs(a[4] - b[4])) for a, b in pairs])
            worst[0] = max(worst[0], float((de * w).sum() / w.sum())); worst[1] = max(worst[1], float((dm * w).sum() / w.sum())); n += 1
    return worst if n else None       # too few texels per cell to compare (a coarse test bake): not measured


JN1_SHARE = 0.35     # DEFAULT: at the skin's line a fin shows at most this share of the ray lines and ridges it shows at mid length (maps.foot_read) ...
JN1_FLOOR = 0.004    # DEFAULT: ... read only where it shows any there
JC1_DE = 5.0        # DEFAULT: colour step (dE) between a fin's painted foot and the skin it leaves (CC5's limit for the gill opening)


def coat_skin_checks(out, rec, raw, stats=None, fstats=None):
    """CC1 fin colour seen vs record; CC2 dark marks dark (contrast, L*); CC3 scale-seated marks cover whole scales;
    CC4 back ground vs record; CC5 no step across the gill opening (colour, metalness, roughness); CC6 no hard relief steps. stats:
    coat_stats.json (maps.py), fstats: fin_coat.json (fins.py), or planted copies."""
    R = {}; RR = raw.get('record', raw); PA = RR.get('paint') or {}
    if stats is None:
        sp = os.path.join(out, 'coat_stats.json'); stats = json.load(open(sp)) if os.path.exists(sp) else {}
    if fstats is None:
        fp = os.path.join(out, 'fin_coat.json'); fstats = json.load(open(fp)) if os.path.exists(fp) else {}
    FI = PA.get('fins') or {}; ALIAS = {'dorsal1': ('dorsal1', 'dorsal'), 'dorsal2': ('dorsal2', 'dorsal')}
    bad1 = []; d1 = {}
    for k, f in fstats.items():
        lab = next((FI[a]['lab'] for a in ALIAS.get(k, (k,)) if isinstance(FI.get(a), dict) and FI[a].get('lab')), None)
        if lab is None: continue
        c = np.asarray(f['rgb'], float); a = float(f['alpha'])
        if f.get('see'):
            de = _de(_lab_of_lin(c), lab)
        else:
            de = max(_de(_lab_of_lin(a * c + (1 - a) * np.full(3, ((L0 + 16) / 116) ** 3)), lab) for L0 in (20.0, 80.0))
        d1[k] = round(de, 1)
        if de > CC1_DE: bad1.append(k)
    R['CC1_fin_seen_dE'] = d1; R['CC1_pass'] = not bad1
    GL = [m for m in (PA.get('marks') or []) if isinstance(m, dict) and m.get('kind') == 'grown']
    bad2 = []; bad3 = []
    for i, L in enumerate(stats.get('layers') or []):
        rl = GL[i] if i < len(GL) else {}
        ct = L.get('contrast')
        if ct and ct.get('dark') and rl.get('lab'):
            want = ct['L_ground'] - float(rl['lab'][0]); got = ct['L_ground'] - ct['L_mark']
            R[f'CC2_contrast_{i}'] = [round(got, 1), round(want, 1), round(ct['L_mark'], 1), float(rl['lab'][0])]
            if want > 0 and (got < CC2_SHARE * want or ct['L_mark'] > float(rl['lab'][0]) + CC2_L_OVER): bad2.append(i)
        se = L.get('seat')
        if rl.get('seat') == 'scale':
            R[f'CC3_partial_{i}'] = [se.get('partial') if se else None, se.get('partial_unseated') if se else None]
            if not se or se.get('partial') is None or se['partial'] > CC3_PARTIAL: bad3.append(i)
    R['CC2_pass'] = not bad2; R['CC3_pass'] = not bad3
    G0 = (PA.get('ground') or {}); bl = (G0.get('back') or {}).get('lab') if isinstance(G0.get('back'), dict) else None
    if bl and stats.get('back_lab_ground'):
        R['CC4_back_ground_dE'] = round(_de(stats['back_lab_ground'], bl), 1); R['CC4_back_full_coat_lab'] = stats.get('back_lab')
        R['CC4_pass'] = R['CC4_back_ground_dE'] <= CC4_DE
    gp = stats.get('gill_profile')
    if gp:
        worst = gill_steps(gp)
    if gp and worst is None: R['CC5_note'] = 'not measured: too few skin texels per profile cell'
    elif gp:
        R['CC5_gill_step_dE_per_0.01SL'] = round(worst[0], 2); R['CC5_gill_step_material'] = round(worst[1], 3)
        R['CC5_pass'] = worst[0] <= CC5_DE and worst[1] <= CC5_MAT
    if any(v.get('read', True) for v in (stats.get('join') or {}).values()):          # JC1: where a fin comes out of the skin the two wear one colour (maps.join_coat): no square tail cut, no stuck-on fin
        R['JC1_join_dE'] = {k: v['after'] for k, v in stats['join'].items() if v.get('read', True)}; R['JC1_unjoined_dE'] = {k: v['before'] for k, v in stats['join'].items()}; R['JC1_not_read'] = [k for k, v in stats['join'].items() if not v.get('read', True)]     # (the map is too coarse to hold a texel on the line)
        R['JC1_pass'] = all(v <= JC1_DE for v in R['JC1_join_dE'].values())
    feet = {k: v['foot'] for k, v in (stats.get('join') or {}).items() if v.get('foot')}      # JN1: a fin's rays rise out of its foot, they do not start at a cut line on the skin
    if feet:
        q = lambda f, k: f[k] / f[k + '_mid'] if f.get(k + '_mid', 0) > JN1_FLOOR else 0.0
        R['JN1_foot'] = {k: [round(q(f, 'lines'), 2), round(q(f, 'ridges'), 2)] for k, f in feet.items()}; R['JN1_pass'] = all(max(v) <= JN1_SHARE for v in R['JN1_foot'].values())
    if stats.get('relief_step_share') is not None:
        R['CC6_relief_step_share'] = round(stats['relief_step_share'], 5); R['CC6_centre_read_share'] = stats.get('relief_step_share_centre_read')
        R['CC6_min_texels_per_scale'] = stats.get('relief_min_texels_per_scale')
        from .maps import NYQ_LO
        R['CC6_pass'] = stats['relief_step_share'] <= CC6_SHARE and (stats.get('relief_min_texels_per_scale') or 1e9) >= NYQ_LO - 1e-6
    return R


def planted_coat_skin(out, rec, raw):
    """CC1-CC6 planted faults, each the round-5 fault it gates: every fin a 40 % film (r19 white fins) and a fin in the flank's colour; dark
    marks at half their contrast (r19 faint flecks); marks laid as discs over the scales (their own unseated
    measure); the back's ground off by dE 12; a dE 12 and a metalness 0.3 step at the gill opening (r5 seam); the relief read once per
    texel centre (r5 staircase, its own measure)."""
    import copy
    sp, fp = os.path.join(out, 'coat_stats.json'), os.path.join(out, 'fin_coat.json')
    st = json.load(open(sp)) if os.path.exists(sp) else {}; fs = json.load(open(fp)) if os.path.exists(fp) else {}
    base = coat_skin_checks(out, rec, raw, st, fs)
    PL = {'CC planted baseline passes': all(v for k, v in base.items() if k.endswith('_pass'))}
    if 'CC1_pass' in base and base.get('CC1_fin_seen_dE'):
        f1 = copy.deepcopy(fs)
        for k in f1:
            if not f1[k].get('see'): f1[k]['alpha'] = 0.6
        if any(not v.get('see') for v in fs.values()):
            PL['CC1 (every fin a 40 % film: r19 white fins)'] = not coat_skin_checks(out, rec, raw, st, f1)['CC1_pass']
        f2 = copy.deepcopy(fs); k0 = next(iter(base['CC1_fin_seen_dE'])); f2[k0]['rgb'] = rec['paint']['flank']; f2[k0]['see'] = True
        PL['CC1 (a fin in the flank colour)'] = not coat_skin_checks(out, rec, raw, st, f2)['CC1_pass']
    if any(k.startswith('CC2_contrast') for k in base):
        s2 = copy.deepcopy(st)
        for L in s2['layers']:
            c = L.get('contrast')
            if c and c.get('dark'): c['L_mark'] = (c['L_ground'] + c['L_mark']) / 2
        PL['CC2 (dark marks at half contrast: r19 faint flecks)'] = not coat_skin_checks(out, rec, raw, s2, fs)['CC2_pass']
    if any(k.startswith('CC3_partial') for k in base):
        s3 = copy.deepcopy(st)
        for L in s3['layers']:
            if L.get('seat'): L['seat']['partial'] = L['seat'].get('partial_unseated')
        PL['CC3 (marks laid as discs over the scales)'] = not coat_skin_checks(out, rec, raw, s3, fs)['CC3_pass']
    if 'CC4_pass' in base:
        s4 = copy.deepcopy(st); s4['back_lab_ground'] = [s4['back_lab_ground'][0] + 12] + s4['back_lab_ground'][1:]
        PL['CC4 (back ground dE 12 off the record)'] = not coat_skin_checks(out, rec, raw, s4, fs)['CC4_pass']
    if 'CC5_pass' in base:
        s5 = copy.deepcopy(st); rows = s5['gill_profile']['belly']; mid = len(rows) // 2
        for r in rows[mid:]:
            for c in r[1]:
                if c is not None: c[0] += 12
        PL['CC5 (a dE 12 colour step at the gill opening: r5 seam)'] = not coat_skin_checks(out, rec, raw, s5, fs)['CC5_pass']
        s6 = copy.deepcopy(st); rows = s6['gill_profile']['back']; mid = len(rows) // 2
        for r in rows[mid:]:
            for c in r[1]:
                if c is not None: c[3] += 0.3
        PL['CC5 (a metalness step at the gill opening)'] = not coat_skin_checks(out, rec, raw, s6, fs)['CC5_pass']
    if 'JC1_pass' in base:
        s8 = copy.deepcopy(st)
        for v in s8['join'].values(): v['after'] = v['before']
        PL['JC1 (the coat runs to the fin and stops)'] = not coat_skin_checks(out, rec, raw, s8, fs)['JC1_pass']
    if 'JN1_pass' in base:
        s9 = copy.deepcopy(st)
        for v in s9['join'].values():
            if v.get('foot'): v['foot'].update({k: v['foot'][k + '_mid'] for k in ('lines', 'ridges') if k + '_mid' in v['foot']})
        PL['JN1 (the rays start at full strength on the skin: 22 Dec)'] = not coat_skin_checks(out, rec, raw, s9, fs)['JN1_pass']
    if 'CC6_pass' in base and st.get('relief_step_share_centre_read') is not None:
        s7 = copy.deepcopy(st); s7['relief_step_share'] = st['relief_step_share_centre_read']
        PL['CC6 (relief read once per texel centre: r5 staircase)'] = not coat_skin_checks(out, rec, raw, s7, fs)['CC6_pass']
    return PL


def coat_draw_check(out, rec, raw, fault=None):
    """CT6 (5 Dec): the grown coat's draw is local. The coat solver (coat/grow_rd.js) samples the skin from the record's seed and each
    triangle's own place, so a change to one part of the body leaves the rest of the coat as it was. Before, one global draw over the whole
    skin meant a head-only round re-rolled the trevally's flank pattern and CT5 swung 1.17-1.32 between builds. Measured on the built skin
    (cage.json faces, cage.npz V, in the solver's units): the sample at the coarsest soft spacing, then again with every vertex ahead of
    the head's end widened 3 %; every point more than CT6_MARGIN behind the moved skin (the last triangle with a moved corner) must be the same point, in the same order (the
    solve's summation order), with the same seed. fault 'global' (planted): the old failure, a draw seeded by the whole skin's area."""
    from .coat import grown as GC
    from .mesh import SKIN_TAGS
    RR = raw.get('record', raw); GL = GC.grown_layers((RR.get('paint') or {}).get('marks'))
    cp = os.path.join(out, 'cage.json')
    if shutil.which('node') is None or not os.path.exists(cp): return dict(CT6_note='not measured: ' + ('node is not installed' if shutil.which('node') is None else 'no cage.json'))
    C = json.load(open(cp)); V = np.load(os.path.join(out, 'cage.npz'))['V']
    T = [[f[0], f[i], f[i + 1]] for f, t in zip(C['faces'], C['ftag']) if t in SKIN_TAGS for i in range(1, len(f) - 1)]
    he = float(C.get('head_end') or 0.27)
    job = dict(V=(np.asarray(V, float) * GC.SLU).ravel().round(5).tolist(), F=np.asarray(T, int).ravel().tolist(), h=CT6_H * GC.SLU,
               seed=int((GL[0].get('seed', 7) if GL else 7)) + 1, x_head=he * GC.SLU, margin=CT6_MARGIN * GC.SLU, fault=fault)
    td = tempfile.mkdtemp(prefix='ct6_'); jf, of = os.path.join(td, 'job.json'), os.path.join(td, 'out.json')
    json.dump(job, open(jf, 'w'))
    r = subprocess.run(['node', os.path.join(os.path.dirname(GC.__file__), 'draw_check.js'), jf, of], capture_output=True, text=True)
    if r.returncode: shutil.rmtree(td, ignore_errors=True); return dict(CT6_note='not measured: ' + r.stderr[-300:], CT6_pass=False)
    o = json.load(open(of)); shutil.rmtree(td, ignore_errors=True)
    return dict(CT6_moved_skin_to_SL=round(o['x_moved'] / GC.SLU, 4), CT6_points_behind=o['behind'][0], CT6_points_redrawn=o['differ'], CT6_pass=bool(o['differ'] == 0 and o['order_same']))


def planted_coat(out, rec, raw):
    """CT1-CT3 planted faults: a fin's record colour removed, a face carrying twice the flank's marks, a fins-true layer missing on the fins."""
    import copy
    sp = os.path.join(out, 'coat_stats.json'); st = json.load(open(sp)) if os.path.exists(sp) else {'layers': []}
    PL = {'CT planted baseline passes': all(v for k, v in coat_checks(out, rec, raw, st).items() if k.endswith('_pass'))}
    r1 = copy.deepcopy(raw); RR = r1.get('record', r1); FI = RR.setdefault('paint', {}).setdefault('fins', {})
    for k in ['caudal', 'dorsal', 'anal', 'pectoral', 'pelvic'] + [m['name'] for m in rec['fins'].get('median', [])]: FI[k] = dict(lab=[50, 0, 0])
    FI['caudal'] = {}      # every fin measured but one
    PL['CT1 (a fin falls back to fins.all)'] = not coat_checks(out, rec, r1, st)['CT1_pass']
    s2 = copy.deepcopy(st); s2['layers'] = s2['layers'] or [dict(cls='spots', fins=True, face=0.2, head=0.2, flank=0.2, fin=0.2)]
    for L in s2['layers']: L['face'] = 2 * (L.get('flank') or 0.2); L['flank'] = L.get('flank') or 0.2; L['cls'] = 'spots'; L['areas'] = True   # an unoriented layer with regions
    PL['CT2 (face twice the flank)'] = not coat_checks(out, rec, raw, s2)['CT2_pass']
    s3 = copy.deepcopy(s2)
    for L in s3['layers']: L['fins'] = True; L['fin'] = 0.0
    PL['CT3 (fins-true layer absent on fins)'] = not coat_checks(out, rec, raw, s3)['CT3_pass']
    r4 = copy.deepcopy(raw); G4 = [m for m in r4.get('record', r4).setdefault('paint', {}).setdefault('marks', []) if isinstance(m, dict) and m.get('kind') == 'grown']
    if not G4: r4['record' if 'record' in r4 else 'x'] = r4.get('record', {}); G4 = [dict(kind='grown')]; r4.get('record', r4)['paint']['marks'] = G4
    G4[0]['head_over_flank'] = [0.23, 0.61]; s4 = copy.deepcopy(s2); s4['layers'][0]['head'] = 1.0 * s4['layers'][0]['flank']
    s5 = copy.deepcopy(st); s5['texels'] = dict(face=1.0, flank=1.0)
    PL['TX1 (one texel density: face as the flank)'] = not coat_checks(out, rec, raw, s5).get('TX1_pass', True)
    s6 = copy.deepcopy(s4); s6['layers'][0]['diameter_SL'] = 0.01; G4[0]['size_SL'] = 0.005
    PL['CT5 (spots drawn twice the record size)'] = not coat_checks(out, rec, r4, s6)['CT5_pass']
    PL['CT4 (head as dense as the flank against a measured 0.23-0.61)'] = not coat_checks(out, rec, r4, s4)['CT4_pass']
    if os.path.exists(os.path.join(out, 'cage.json')) and shutil.which('node'):
        PL['CT6 planted baseline passes'] = coat_draw_check(out, rec, raw)['CT6_pass']
        PL['CT6 (the old global draw: every dart seeded by the whole skin\'s area, a head round re-rolls the flank)'] = not coat_draw_check(out, rec, raw, fault='global')['CT6_pass']
    return PL


def check(out, record_path, with_planted=False, sweep=True):
    from .record import adapt
    from .form import Form
    C = json.load(open(os.path.join(out, 'cage.json'))); Z = np.load(os.path.join(out, 'cage.npz'))
    rec = adapt(record_path, C.get('style')); form = Form(rec)
    R = cage_checks(C, Z['V'], form, rec)
    R.update(pose_checks(C, Z['V'], rec, sweep=sweep))
    R.update(eye_look_checks(eye_maps(out), C['eyes'][0].get('uv', {}), C.get('eye'), cornea_edges(C)) if C.get('eyes') else {})
    eb = os.path.join(out, 'eye_base.png'); R.update(eye_dome_checks(C, Z['V'], np.asarray(Image.open(eb).convert('RGB')) / 255.0 if os.path.exists(eb) else None) if C.get('eyes') else {})
    stp = os.path.join(out, 'glb_stats.json')
    if os.path.exists(stp): R.update(export_checks(out, json.load(open(stp))))
    rg = rig_check(C, Z['V'], rec, record_path, with_planted); rg_pl = rg.pop('RG_planted', {}); R.update(rg)
    R['P9_form_cage_s'] = round(C['stats']['build_s'] - C['stats']['bake_s'], 1); R['P9_pass'] = R['P9_form_cage_s'] < 60
    from .silhouette import silhouette_check
    R.update(silhouette_check(C, Z['V'], rec, record_path))      # SIL1: silhouette before detail
    from .shape import load
    RAW = load(record_path); R.update(coat_checks(out, rec, RAW))      # CT1-CT3: the coat (Paint, 4 Dec)
    R.update(coat_skin_checks(out, rec, RAW))      # CC1-CC6: fin colour seen, dark marks, seated marks, back, gill seam, relief (round 6)
    R.update(coat_draw_check(out, rec, RAW))      # CT6: the coat's draw is local (a head round leaves the flank's coat)
    if with_planted:
        R['PLANTED_caught'] = planted(C, Z['V'], Z['VN'], form, rec)
        R['PLANTED_caught'].update(rg_pl)
        from .silhouette import planted_sil
        R['PLANTED_caught'].update(planted_sil(C, Z['V'], rec))
        from .silhouette import planted_sil2
        R['PLANTED_caught'].update(planted_sil2(C, Z['V']))
        R['PLANTED_caught'].update(planted_coat(out, rec, RAW))
        R['PLANTED_caught'].update(planted_coat_skin(out, rec, RAW))
    J = lambda o: bool(o) if isinstance(o, np.bool_) else (float(o) if isinstance(o, np.generic) else str(o))
    json.dump(R, open(os.path.join(out, 'checks.json'), 'w'), indent=1, default=J)
    return R
