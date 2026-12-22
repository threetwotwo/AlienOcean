# copied unchanged from project files seabed/tools/rubble_rule.py v11 (Terrain) for tools/floor (layered floor); the project-files copy stays the source of truth until Terrain wakes
"""Alien Ocean - the bommies' RUBBLE APRON RULE, one source (Terrain, 12 Nov 2026; root fix for Probes LW7 "litter shards": 30 of 213
pieces were long, thin, straight and near sand-white).

Used by seabed/tools/make_reef_kit.py (Blender, the real SB_Bommie / Coral_Mushroom meshes) and by World Sketch's offline stand-ins
(island/lagoon/lagoon_bommie_standin.py). No bpy: plain Python + numpy, so both hosts get the same pieces from the same seed.
Rock's rubble kit (world/rock/rubble/rubble.js) stays the tool for loose STONES at rock feet; it has no branch fragments, and its stones
(1-10k triangles each) are too heavy for 110-200 piece aprons merged into a bommie, so the apron's fragments live here.

Why the old sticks read as litter (the root, from how real lagoon rubble looks):
  - COLOUR. Branch fragments were all painted "bleached" (vertex G 0.75-1.0), which M_ReefRock blends toward (0.62, 0.60, 0.54): sand white.
    A fragment is white only for days to weeks after it breaks; then turf algae and, within months, crustose coralline algae cover it, so in a
    calm, pristine lagoon (few fresh breaks) almost all rubble is dull olive-grey with a little coralline pink. Here: FRESH_SHARE = 4 % fresh
    (pale, part-bleached); the rest aged (R 0.45-0.72 on M_ReefRock's ramp, G = 0): albedo L* about 45-60, under the sand's 81.
    G is exactly 0 on aged pieces on purpose: the kit's vertex colours go Blender (linear) -> FBX (sRGB bytes) -> Unreal, and whether Unreal
    decodes them is unproven here; 0 stays 0 either way, and R uses the same space as the bommie body's own exposure, so rubble and rock agree.
  - SHAPE. Each was a straight 3-ring tube. Branching coral breaks at its weak points, so fragments carry a kink or the stub of a side branch
    and taper to the growing tip. Here: 5 rings, a kink of 22-45 deg at 35-65 % of the length (the old branch point), tip 55 % of the base
    radius, rounded tip, and a gentle arc turning the same way as the kink (one growth curve). Measured on 3,000 fragments: 0.2 % read
    straight-and-thin by Probes' LW7 test. (A side-branch stub was tried and dropped: welded on, it pierced its own branch, GX3.)
  - LIE. A loose fragment lies along the sand, part sunk (centre line at 0.45 radius over the floor), not propped at up to 14 deg.
v5 PIECES (13 Nov, Slice look AQ6 after Gary 01:01Z "quality gap": the old pieces read as flat grey shards and thin curls sitting on the
sand): every piece is a broken BRANCH BIT, no round lumps: 60 % sticks (6-16 cm, 2-4 cm thick, was 1.2-3 cm) and 40 % knuckles (3.5-7 cm,
3-5.6 cm thick). Aged pieces are WORN ROUND at both ends (an extra 78 % ring and a pole past each end; fresh ones keep the flat break);
40-69 % BURIED (centre line -0.30..+0.15 radius about the floor, was +0.45); film: 70 % tan (R 0.68-0.88, albedo L* 56-66), 30 % algae
(R 0.55-0.68, L* 48-56), G = 0; 4 % fresh as before. How far the water carries a piece now follows its bulk (cube root of its box).
v6 LAYOUT (13 Nov, Slice look after v5: "let the current clear the upstream face; the upstream third holds only the biggest pieces, lee
about 0.70"): a piece's size is now how THICK it is (rolling depends on that, not bulk); thin bits drift far, fat ones barely; a piece under
SCOUR_D (4.2 cm) never rests where the horseshoe vortex scours (it keeps moving, and its pile spot is refused there); settling may run 9 m of
path (v5's 2.4 m couldn't round a big head); piles spill outward and downstream equally (PILE_DOWN 1.0), fanned +-80 deg, at most 25 steps;
each 3 cm step wanders (TURB 0.35 rad), so pieces don't queue along one streamline. Algae film moved to R 0.62-0.72 (inside the tan's quiet
band). Measured on the five lagoon bommies: lee share 0.66-0.79 (v5 0.54-0.68), upstream third 6-11 % of pieces, median 4.4-4.9 cm thick.
Layout v3 (13 Nov, Slice look: collected in the lee and downslope, grown): settle() moves each piece from where it broke off,
down the floor's slope and downstream into the head's wake, when the host passes a floor sampler. Without one, v2's layout:
make_reef_kit's v1 rule: 110 + 60 rf pieces, distance rf (0.95 + exp mean 0.45) inside 2.5 rf, kept
with chance 0.45 + 0.55 x lee; 60 % fragments, 40 % chunks (was 65 / 35); a piece is redrawn (spot and turn, up to 30 times) until its
plan clears the pieces already down, and left out if it never fits, so pieces don't pass through each other (Probes GX4).
v9 GATHERED (14 Nov, Style ruling 05:48Z on slice 20 sa247: "the rubble chips round bommie 3 read as scribbles or footprints: dozens of thin
crescents scattered evenly. A third as many, larger, gathered at the foot and the lee apron, half buried, nothing thinner than 3 cm showing"):
COUNT_SCALE 1/3 of v8's 110 + 60 rf; every piece thicker (sticks 4.6-6.4 cm across at the break, 10-22 cm long; knuckles 5-7.6 cm, 6-10 cm
long) and less tapered, so even the worn tip is 3 cm or more across; HALF BURIED (centre line -0.10..+0.10 radius about the floor, 45-55 %,
was 40-69 %), so the width at the sand line is the piece's own width (a deep-sunk tube showed only a thin crescent); storms carry pieces about
a set distance (budget mean 0.5 m, was 2.5 head radii, so a big head's rubble spread far) and no piece rests more than 1.2 m past the
head's radius (was 2.5 radii): they stay at the foot and in the wake. Rubble CATCHES on rubble: a moving piece that meets one already lying stops there 75 % of the time, so pieces gather in heaps at
the foot and in the lee instead of an even ring; the current pushes every piece at least 0.3 (was 0.12), so thick ones still reach the lee.
Frames: everything here is in Unreal axes (x, y, z up), metres, relative to the piece's spot on the floor.
"""
import math
import os

import numpy as np

VERSION = 11
PIECE = os.environ.get("RUBBLE_PIECE", "chip")   # v11 (until frozen: hosts keep v10 chips; the kit runs RUBBLE_PIECE=fracture) (Terrain 21 Nov, grown not placed): "fracture" = pieces broken out of the rock by cause, aged by time since the break (see history()); "chip" = v10, "branch" = v9
_V10_PIECE = "chip"     # Terrain: env RUBBLE_PIECE=branch rebuilds kit v18b byte for byte; v10 (Rock 15 Nov, Gary 13:21Z "fracture them, break them up into pieces of varying sizes, so they look less turd-like" + "decrease the width ... or make them slightly smaller"): fractured chips; "branch" = the v9 worn tubes
COUNT_SCALE = 1.0 / 3.0     # v9 (Style 05:48Z): a third as many pieces as v8
TRAVEL_M = 0.5              # v9: storm budget mean in METRES (v3-v8: 2.5 head radii; tried 0.7-2.5: more travel spread pieces out again (b3 gathered 0.39-0.52); a storm moves a stone the same way by any head)
CATCH = 0.75               # v9: a moving piece that touches a resting one stops there this often (rubble catches on rubble: heaps, not a ring)
DRIFT_MIN = 0.3            # v9: the current's least push on a piece (v6-v8: 0.12); thick pieces still reach the lee
REACH_M = 1.2               # v9: no piece rests more than this past the head's radius (v3-v8: out to 2.5 radii)
FRESH_SHARE = 0.04
FRAGMENT_SHARE = 0.60   # v5: the other 40 % are KNUCKLES (short, fat branch bits), no longer round lumps
PILE_STEP = 0.02     # v4: a piece whose resting spot is taken moves out 2 cm at a time (outward, a little downstream) until it fits
PILE_STEPS = 25
PILE_FAN = 1.4
PILE_DOWN = 1.0     # v6: off a pile, outward and as much downstream (v4-v5: 0.5), so piles spill into the lee, not round to the front
SCOUR_D = 0.058     # v9: pieces under 5.8 cm across never rest in the upstream scour (v6-v8 4.2 cm: v9 pieces are all thicker, so the upstream face filled)
TURB = 0.35         # v6: rad, the spread of each 3 cm step's heading (turbulence)     # v6: pieces thinner than this (m across) can't rest where the horseshoe vortex scours the upstream foot
SIDES = 6
# M_ReefRock (seabed/seabed_reef_v1.py), linear: R 0 -> dark, 0.5 -> turf, 1 -> pale; then G blends toward bleach.
DARK, TURF, PALE, BLEACH = (np.array(c) for c in ((0.022, 0.020, 0.015), (0.150, 0.140, 0.085), (0.45, 0.43, 0.37), (0.62, 0.60, 0.54)))


def reef_rock_rgb(R, G):
    """The linear base colour M_ReefRock draws for vertex colour (R, G); offline hosts paint with this."""
    lo = min(max(2.0 * R, 0.0), 1.0); hi = min(max(2.0 * R - 1.0, 0.0), 1.0)
    c = DARK + (TURF - DARK) * lo
    c = c + (PALE - c) * hi
    return c + (BLEACH - c) * G


def spot(rng, rf, cur):
    """Where the next piece lies: (dx, dy) in metres from the bommie centre (make_reef_kit v1's rule, same draws)."""
    for _ in range(20):
        rr = rf * (0.95 + rng.expovariate(1.0 / 0.45))
        a = rng.uniform(0, 2 * math.pi)
        dx, dy = math.cos(a), math.sin(a)
        lee = max(0.0, dx * cur[0] + dy * cur[1])
        if rr < rf + REACH_M and rng.random() < 0.45 + 0.55 * lee:
            break
    return rr * dx, rr * dy


def _scour(x, y, rf, cx, cy):
    """How hard the horseshoe vortex scours at (x, y): 0.6 dead upstream at the foot, fading over half a radius out (v3's term)."""
    rr0 = math.hypot(x, y) or 1.0
    return 0.6 * max(0.0, -(x * cx + y * cy) / rr0) * math.exp(-max(rr0 - rf, 0.0) / (0.5 * rf))


def settle(rng, rf, cur, floor, size, head_r=None, rest=None, src=None, travel=1.0, lose=False):
    """v3 (Slice look 13 Nov: "collected in the lee and downslope, grown, not scattered"): where a piece ends up after it breaks off.
    It breaks from the head (any side), drops at the foot, then while the water stirs it (a random 'storm' budget, mean 2.5 head radii of travel)
    each 3 cm step it creeps down the floor's slope and the current pushes it downstream, harder the lighter it is, except in the head's
    wake (behind it, within about one radius to the side) where the water is slow, so pieces stop and pile up there; the
    horseshoe vortex at the upstream foot stirs harder (+60 %), sweeping that side clean. A piece can't enter the
    head (it slides round it). floor(dx, dy) -> metres; (dx, dy) from the centre.
    v8: head_r(angle) -> metres = the head's real ground outline (a grown head's foot can spread past the moat radius, Rock heads v2 b3);
    the head is then whichever is wider, that outline or the 0.97 rf circle.
    v9: rest = circles (x, y, r) already lying there; a moving piece that comes within its own size of one stops there CATCH of the time."""
    hr = (lambda xx, yy: max(0.97 * rf, head_r(math.atan2(yy, xx)))) if head_r else (lambda xx, yy: 0.97 * rf)
    cx, cy = cur[0], cur[1]; cl = math.hypot(cx, cy) or 1.0; cx, cy = cx / cl, cy / cl
    if src is not None and src[0] == "xy":                                       # v11: broke off a fallen block lying here (collapse debris)
        x, y = src[1] + rng.gauss(0.0, src[3]), src[2] + rng.gauss(0.0, src[3])
    else:
        a = rng.uniform(0, 2 * math.pi) if src is None else src[1] + rng.uniform(-src[2], src[2])   # v11: ("angle", a, spread): broke from that side of the head
        r = hr(math.cos(a), math.sin(a)) / 0.97 * (0.97 + abs(rng.gauss(0.0, 0.12)))
        x, y = r * math.cos(a), r * math.sin(a)
    budget = rng.expovariate(1.0 / TRAVEL_M) * travel                 # storms move loose rubble (v9: about one head radius, so it stays gathered); v11: x the storms it has seen
    drift = min(1.0, max(DRIFT_MIN, (0.022 / max(size, 1e-3)) ** 1.5))              # v6: size = how thick it is (what rolling depends on): thin bits travel, fat ones barely
    h = 0.03
    for _ in range(300):                                                         # v6: 9 m of path at most (v5: 80 steps, 2.4 m, too short to round a big head)
        gx = (floor(x + h, y) - floor(x - h, y)) / (2 * h); gy = (floor(x, y + h) - floor(x, y - h)) / (2 * h)
        g = math.hypot(gx, gy)
        along = x * cx + y * cy; side = -x * cy + y * cx
        wake = math.exp(-(side / (1.1 * rf)) ** 2) * (1.0 if along > 0 else 0.0) * math.exp(-max(along - rf, 0.0) / (2.5 * rf))
        rr0 = math.hypot(x, y) or 1.0
        scour = _scour(x, y, rf, cx, cy)                                          # the horseshoe vortex sweeps the upstream foot
        stir = (1.0 + scour) * (1.0 - 0.92 * wake)                                # slow water in the wake: little moves there
        push = drift * stir
        if budget <= 0:
            break                                                                 # the water calmed: it stays where it is
        grav = 0.6 * min(1.0, g / 0.1) * stir                                     # stirred by the water, it creeps downslope
        mx, my = push * cx, push * cy
        if g > 1e-6:
            mx -= grav * gx / g; my -= grav * gy / g
        if rr0 < hr(x, y) * 1.05 / 0.97 and mx * x + my * y < 0:                               # pressed against the head: it goes round, not into it
            ux, uy = x / rr0, y / rr0; dn = mx * ux + my * uy
            tx, ty = mx - dn * ux, my - dn * uy
            if math.hypot(tx, ty) < 0.3 * abs(dn):                                # dead upstream: round whichever side it lies
                sgn = 1.0 if side > 0 else -1.0
                tx, ty = tx - sgn * uy * abs(dn) * 0.5, ty + sgn * ux * abs(dn) * 0.5
            mx, my = tx, ty
        j = rng.gauss(0.0, TURB)                                                  # v6: eddies: each step wanders a little, so pieces don't queue on one streamline
        mx, my = mx * math.cos(j) - my * math.sin(j), mx * math.sin(j) + my * math.cos(j)
        m = math.hypot(mx, my)
        if m < 0.12:
            break                                                                 # sheltered and flat: it stays
        step = h * min(1.0, m)
        nx, ny = x + mx / m * step, y + my / m * step
        rr = math.hypot(nx, ny)
        if rr < hr(nx, ny):                                                       # against the head: slide round it
            nx, ny = nx / rr * hr(nx, ny), ny / rr * hr(nx, ny)
        if math.hypot(nx, ny) > rf + REACH_M:
            if lose:
                return None                                                       # v11: carried off the apron into the open lagoon (buried there): not part of this head's rubble (v9's stop at the reach drew a ring)
            break
        if not (scour > 0.12 and size < (SCOUR_D_V11 if lose else SCOUR_D)):     # v6: in the scour a thin piece keeps going (the water there never lets it rest)
            budget -= step * (push + 0.5 * grav)
        x, y = nx, ny
        if rest and not (scour > 0.12 and size < (SCOUR_D_V11 if lose else SCOUR_D)) and any((x - X) ** 2 + (y - Y) ** 2 < (Rr + 0.6 * size) ** 2 for X, Y, Rr in rest) and rng.random() < CATCH:
            break                                                                 # v9: caught on rubble (or a colony's base) already lying here
    return x, y


def shade(rng, kind):
    """Vertex colour (R exposure, G bleached) for a piece: aged nearly always, fresh FRESH_SHARE of the time."""
    if rng.random() < FRESH_SHARE:
        return (rng.uniform(0.85, 1.0), rng.uniform(0.45, 0.8))                  # a fresh break: pale, part bleached
    if rng.random() < 0.3:
        return (rng.uniform(0.62, 0.72), 0.0)                                    # v6: an algae film, inside the tan's quiet band (Slice look: no green specks at 3 m)
    return (rng.uniform(0.68, 0.88), 0.0)                                        # v5 (AQ6): sand-grey with a tan film; no bleach at all


def _tube(centres, radii, sides, cap_tip=True, worn=False):
    """Closed tube along a polyline: flat cap at the start (the break), rounded point at the end (the tip). -> V (n,3), F (m,3).
    v5 worn=True (an aged piece, AQ6): both ends worn round: an extra ring at 75 % radius half a radius past each end, then a pole."""
    C = np.asarray(centres, float); radii = np.asarray(radii, float)
    T = np.gradient(C, axis=0); T /= np.maximum(np.linalg.norm(T, axis=1), 1e-9)[:, None]
    if worn:
        C = np.vstack([C[0] - T[0] * 0.5 * radii[0], C, C[-1] + T[-1] * 0.5 * radii[-1]])
        radii = np.concatenate([[0.78 * radii[0]], radii, [0.78 * radii[-1]]])
        T = np.gradient(C, axis=0); T /= np.maximum(np.linalg.norm(T, axis=1), 1e-9)[:, None]
    n = len(C)
    up = np.array([0.0, 0.0, 1.0]); V = []
    for i in range(n):
        a = up - T[i] * T[i] @ up
        if np.linalg.norm(a) < 1e-6: a = np.array([1.0, 0.0, 0.0]) - T[i] * T[i, 0]
        a /= np.linalg.norm(a); b = np.cross(T[i], a)
        for s in range(sides):
            th = 2 * math.pi * s / sides
            V.append(C[i] + radii[i] * (math.cos(th) * a + math.sin(th) * b))
    F = []
    for i in range(n - 1):
        for s in range(sides):
            p0, p1 = i * sides + s, i * sides + (s + 1) % sides
            F += [(p0, p1, p1 + sides), (p0, p1 + sides, p0 + sides)]
    tip = len(V); V.append(C[-1] + T[-1] * radii[-1] * (0.8 if cap_tip else 0.0))
    last = (n - 1) * sides
    F += [(last + s, last + (s + 1) % sides, tip) for s in range(sides)]        # the tip: a low point
    if worn:
        tail = len(V); V.append(C[0] - T[0] * radii[0] * 0.8)                   # the old break, worn round (after the tip: footprint's ring count holds)
        F += [(s, tail, (s + 1) % sides) for s in range(sides)]
    else:
        F += [(0, s + 1, s) for s in range(1, sides - 1)]                       # the break: flat (a fresh piece)
    V = np.array(V); F = np.array(F)
    cen = C.mean(0); e = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    if (np.einsum('ij,ij->i', e, V[F].mean(1) - cen) < 0).mean() > 0.5:
        F = F[:, [0, 2, 1]]
    return V, F


def fragment(rng, length=None, radius=None, worn=True, knuckle=False):
    """A broken branch fragment lying on the sand. -> list of (V, F) closed parts (the branch, maybe a side stub), local frame,
    the branch's middle over (0, 0), its centre line at 0.45 radius over z = 0 (part sunk)."""
    if knuckle:                                                                  # v5: a short, fat branch bit (the base of a fork, a thick stub)
        L = length if length is not None else rng.uniform(0.06, 0.10)          # v9: larger (v5-v8: 3.5-7 cm long, 3.2-5.6 cm thick)
        r0 = radius if radius is not None else rng.uniform(0.025, 0.038)
    else:                                                                        # v5: thicker than v2-v4 (6-15 mm read as thin curls at swim range)
        L = length if length is not None else rng.uniform(0.10, 0.22)          # v9: larger, nothing under 3 cm across (v5-v8: 6-16 cm, 2-4 cm thick)
        r0 = radius if radius is not None else rng.uniform(0.023, 0.032)
    uk = rng.uniform(0.35, 0.65); kink = math.radians(rng.uniform(15, 35) if knuckle else rng.uniform(22, 45)) * (1 if rng.random() < 0.5 else -1)
    kmax = 2.0 * math.atan(0.6 * min(0.5 * uk, 0.5 * (1 - uk)) * L / r0)       # v6: a fat, short piece can't turn so sharply that its rings cross (GX3)
    kink = max(-kmax, min(kmax, kink))
    lift = math.radians(rng.uniform(-2, 2))                                     # v9: +-2 deg (v2-v8 +-6: a half-buried long stick dipped an end under the sand, a thin sliver)
    bend = -math.copysign(rng.uniform(0.02, 0.07), kink) * L                   # the branch keeps turning the way it kinked (one growth arc)
    us = np.array([0.0, 0.5 * uk, uk, uk + 0.5 * (1 - uk), 1.0])
    C = []
    for u in us:                                                                 # first leg along +x, second turned by the kink
        if u <= uk:
            p = np.array([u * L, 0.0, 0.0])
        else:
            d = (u - uk) * L
            p = np.array([uk * L + d * math.cos(kink) * math.cos(lift), d * math.sin(kink), d * math.sin(lift)])
        p[1] += bend * (1 - (2 * u - 1) ** 2)
        C.append(p)
    C = np.array(C)
    R = r0 * (1.0 - 0.25 * us)                                               # v9: 25 % taper (fresh 45 %, worn 30 % before) so the tip stays 3 cm across * np.array([rng.uniform(0.92, 1.08) for _ in us])   # worn: the tip is worn back, less taper
    parts = [_tube(C, R, SIDES, worn=worn)]
    bury = rng.uniform(-0.10, 0.10)                                              # v9: half buried (v5-v8 -0.30..+0.15 = 40-69 %, deep ones showed thin crescents)
    mid = C.mean(0)
    out = []
    for V, F in parts:
        V = V - np.array([mid[0], mid[1], 0.0]); V[:, 2] += bury * r0 - C[:, 2].min()
        out.append((V, F))
    return out


def chip(rng):
    """v10 (Rock 15 Nov, Gary 13:21Z): a FRACTURED piece, not a worn tube: a narrow box cut by 5-8 break planes into a convex chip with
    clean flat facets, lying on its largest face, part sunk. Sizes vary and skew small (long side 4-18 cm: 50 % 4-8, 35 % 8-13, 15 % 13-18;
    v9 sticks were 10-22 cm); narrow (width 0.38-0.58 of the length, v9 sticks 4.6-6.4 cm across; thickness 0.6-0.9 of the width). Flat-shaded: every facet has its own vertices.
    Plain numpy (no scipy), so the Blender host builds the same chip from the same seed. -> [(V, F)] in the local frame, centre over (0, 0)."""
    u = rng.random(); L = rng.uniform(0.04, 0.08) if u < 0.5 else (rng.uniform(0.08, 0.13) if u < 0.85 else rng.uniform(0.13, 0.18))
    W = L * rng.uniform(0.38, 0.58); T = W * rng.uniform(0.6, 0.9); he = np.array([L, W, T]) / 2
    P = [(np.array(n, float), h) for n, h in (([1, 0, 0], he[0]), ([-1, 0, 0], he[0]), ([0, 1, 0], he[1]), ([0, -1, 0], he[1]), ([0, 0, 1], he[2]), ([0, 0, -1], he[2]))]
    for _ in range(rng.randint(5, 8)):                                            # break planes: each knocks off a corner or an edge
        n = np.array([rng.gauss(0, 1) for _k in range(3)]); n /= np.linalg.norm(n); reach = float(np.abs(n) @ he)
        P.append((n, reach * rng.uniform(0.55, 0.85)))
    N = np.array([q[0] for q in P]); H = np.array([q[1] for q in P]); pts = []
    for i in range(len(P)):                                                       # vertices = triple-plane intersections inside every plane
        for j in range(i + 1, len(P)):
            for k in range(j + 1, len(P)):
                A = N[[i, j, k]]
                if abs(np.linalg.det(A)) < 1e-9: continue
                x = np.linalg.solve(A, H[[i, j, k]])
                if (N @ x <= H + 1e-9).all(): pts.append(x)
    pts = np.unique(np.round(np.array(pts), 7), axis=0); V = []; F = []
    for i in range(len(P)):                                                       # each plane's face: its vertices sorted round its centre, fan triangles
        on = pts[np.abs(pts @ N[i] - H[i]) < 1e-6]
        if len(on) < 3: continue
        c = on.mean(0); a = on[0] - c; a /= np.linalg.norm(a); b = np.cross(N[i], a)
        on = on[np.argsort(np.arctan2((on - c) @ b, (on - c) @ a))]; o = len(V); V.extend(on)
        F += [(o, o + t, o + t + 1) for t in range(1, len(on) - 1)]
    V = np.array(V); F = np.array(F)
    # lie on the largest facet: turn its normal to -z, then sink 20-40 % of the thickness
    best = max(range(len(P)), key=lambda i: (np.abs(V @ N[i] - H[i]) < 1e-6).sum() and _facet_area(V, F, N[i], H[i]))
    n = N[best]; z = np.array([0.0, 0.0, -1.0]); v = np.cross(n, z); c = float(n @ z)
    R = np.eye(3) if np.linalg.norm(v) < 1e-9 else (np.eye(3) + _skew(v) + _skew(v) @ _skew(v) / (1 + c) if c > -0.999 else np.diag([1.0, -1.0, -1.0]))
    V = V @ R.T; th = V[:, 2].max() - V[:, 2].min(); V[:, 2] -= V[:, 2].min() + rng.uniform(0.2, 0.4) * th
    V[:, :2] -= V[:, :2].mean(0)
    return [(V, F)]


def _skew(v):
    return np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])


def _facet_area(V, F, n, h):
    on = np.abs(V[F] @ n - h).max(1) < 1e-6
    return float(0.5 * np.linalg.norm(np.cross(V[F[on, 1]] - V[F[on, 0]], V[F[on, 2]] - V[F[on, 0]]), axis=1).sum())


def _footprint_any(V):
    """v10: circles covering any piece's plan: stations every 1 cm along its long axis, radius = its half width there + 3 mm."""
    xy = V[:, :2] - V[:, :2].mean(0); w, e = np.linalg.eigh(np.cov(xy.T)); ax = e[:, 1]; pr = xy @ ax; pe = xy @ np.array([-ax[1], ax[0]])
    c0 = V[:, :2].mean(0); out = []
    for t in np.arange(pr.min(), pr.max() + 1e-9, 0.01):
        m = np.abs(pr - t) < 0.012; r = float(np.abs(pe[m]).max()) if m.any() else 0.005
        out.append((float(c0[0] + t * ax[0]), float(c0[1] + t * ax[1]), r + 0.003))
    return out


def place(V, yaw, at):
    """Turn a local part by yaw about z and move it to at (x, y, z), Unreal axes."""
    c, s = math.cos(yaw), math.sin(yaw)
    return V @ np.array([[c, -s, 0], [s, c, 0], [0, 0, 1.0]]).T + np.asarray(at, float)


def _footprint(V, sides=SIDES):
    """Circles (x, y, r) covering a fragment's plan: ring centres, filled in every ~1 cm, radius = that ring's + 3 mm."""
    n = (len(V) - 1) // sides
    C = np.array([V[k * sides:(k + 1) * sides].mean(0) for k in range(n)])
    R = np.array([np.linalg.norm(V[k * sides:(k + 1) * sides] - C[k], axis=1).max() for k in range(n)])
    out = []
    for a in range(n - 1):
        m = max(1, int(np.linalg.norm(C[a + 1, :2] - C[a, :2]) / 0.01))
        for t in np.linspace(0, 1, m, endpoint=False):
            q = C[a] + (C[a + 1] - C[a]) * t
            out.append((float(q[0]), float(q[1]), float(R[a] + (R[a + 1] - R[a]) * t) + 0.003))
    out.append((float(C[-1, 0]), float(C[-1, 1]), float(R[-1]) + 0.003))
    return out


def _clear(circles, taken):
    return all((x - X) ** 2 + (y - Y) ** 2 > (r + Rr) ** 2 for x, y, r in circles for X, Y, Rr in taken)


# ---------------------------------------------------------------------------------------------------------------------------------------
# v11 GROWN BY CAUSE (Terrain 21 Nov 2026; RULES_NEW "grown, not placed"; Style 14 Nov 08:22-08:24Z rubble age; Gary 15 Nov 13:21Z "fracture
# them, break them up into pieces of varying sizes"). Every piece now has a CAUSE and an AGE, and its shape, colour, burial and how far the
# water has carried it all follow from those two:
#   collapse  - debris of a fallen block (fallen_blocks.py places the blocks): it breaks off where the block hit and lies round it; its age
#               is the block's (a fresh block's debris is fresh). Only heads that shed blocks have it.
#   storm     - surge breaks rock off the exposed side (the wave-facing wall of an emergent head; the up-current side of a drowned one).
#               Storms come at random through the years (Poisson, STORM_RATE a year); a piece's age is the age of the storm that broke it.
#   erosion   - borers and grazers loosen bits all round the undercut foot, all the time: ages spread evenly over the pieces' life.
# A piece lives T_LIFE years before sand and dissolution take it. FRESH (pale, part bleached) only while the break is under FRESH_YR old
# (turf algae cover a break in weeks); then an algal film, then aged (crust, base colour 0.1-0.2 on M_ReefRock per Style 08:22Z). Older pieces
# have been moved by more storms (travel x sqrt(storms seen)) and are sunk deeper; their edges are worn round in proportion to age.
# So the fresh share is no longer drawn: it EMERGES (in a calm lagoon often none; under a fresh fall and after a recent storm, some).
# Shape "fracture": a Voronoi cell of the rock (the piece between its neighbours' break planes, in a layered, flattened space), fresh =
# the exact cell with flat facets and sharp edges; aged = the same cell rounded by a smooth maximum of its planes (wear), 320 triangles.
T_LIFE = 6.0
STORM_RATE = 1.5
FRESH_YR = 0.1
FILM_YR = 0.5
T_BURY = 3.0
STORM_SHARE = 0.35
COLLAPSE_N = (3, 6)
COUNT_SCALE_V11 = 0.6         # v11b (Gary 21 Nov 02:26Z "you can have more rubble while keeping the Japanese garden direction"): 1.8x v11a. Garden check (t_cluster, 6 seeds): Clark-Evans 0.61 -> 0.66 (1 = random), open sand in the 1-2 m ring 85 -> 79 %. v11a = 1/3 (02:00Z "think Japanese garden")
SCOUR_D_V11 = 0.035          # v11: pieces are smaller; only under 3.5 cm across keep moving in the upstream scour (5.8 cm sent most of them out to a ring: critique 21 Nov)
BURIED_GONE = 0.85            # v11: a piece sunk past this share of its thickness is under the sand: not built


def history(rng, n, cur, wave_deg=None, blocks=()):
    """The causes and ages of n pieces. wave_deg = world angle (deg) of the side the surge hits (default: up-current); blocks = fallen blocks
    [(x, y, age_yr, radius_m)] relative to the head. -> list of dicts {cause, age, src, storms} (src as settle() takes it)."""
    storms, t = [], 0.0
    while True:                                                                 # storm ages, newest first
        t += rng.expovariate(STORM_RATE)
        if t > T_LIFE:
            break
        storms.append(t)
    wave = math.radians(wave_deg) if wave_deg is not None else math.atan2(-cur[1], -cur[0])
    seen = lambda age: sum(1 for st in storms if st <= age + 1e-9)
    out = []
    for bx, by, bage, br in blocks:                                              # collapse debris
        for _ in range(rng.randint(*COLLAPSE_N)):
            if len(out) < n:
                out.append(dict(cause="collapse", age=bage, src=("xy", bx, by, 0.35 * br + 0.1), storms=max(seen(bage), 1)))
    rest = n - len(out)
    for k in range(rest):
        if storms and rng.random() < STORM_SHARE:
            age = storms[rng.randrange(len(storms))]
            out.append(dict(cause="storm", age=age, src=("angle", wave, math.radians(60)), storms=seen(age)))
        else:
            age = rng.uniform(0.0, T_LIFE)
            out.append(dict(cause="erosion", age=age, src=None, storms=seen(age)))
    return out, storms


def shade_age(rng, age):
    """Vertex colour (R exposure, G bleached) from the time since the break (v11; replaces the random FRESH_SHARE)."""
    if age < FRESH_YR:
        f = 1.0 - age / FRESH_YR
        return (rng.uniform(0.78, 0.88), rng.uniform(0.2, 0.4) * (0.5 + 0.5 * f))   # a fresh break: light bone, not white (critique 21 Nov), greying as it ages
    if age < FILM_YR:
        return (rng.uniform(0.66, 0.74), 0.0)                                    # weeks to months: a thin grey-green film over the break
    return (rng.uniform(0.54, 0.66), 0.0)                                        # years: turf and crust, base colour 0.15-0.2 (Style 08:22Z: 0.1-0.2)


def _icosphere(sub=2):
    t = (1 + 5 ** 0.5) / 2
    V = [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]
    F = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2),
         (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    V = [np.array(v, float) / np.linalg.norm(v) for v in V]
    for _ in range(sub):
        mid = {}; F2 = []
        def m(a, b):
            k = (min(a, b), max(a, b))
            if k not in mid:
                q = V[a] + V[b]; V.append(q / np.linalg.norm(q)); mid[k] = len(V) - 1
            return mid[k]
        for a, b, c in F:
            ab, bc, ca = m(a, b), m(b, c), m(c, a); F2 += [(a, ab, ca), (b, bc, ab), (c, ca, bc), (ab, bc, ca)]
        F = F2
    return np.array(V), np.array(F)


_ICO = None


def _planes_hull(N, H):
    """Vertices and faces (fan triangles, each facet its own vertices: flat shading) of the convex cell {x: N x <= H}; same method as chip()."""
    pts = []
    for i in range(len(N)):
        for j in range(i + 1, len(N)):
            for k in range(j + 1, len(N)):
                A = N[[i, j, k]]
                if abs(np.linalg.det(A)) < 1e-9: continue
                x = np.linalg.solve(A, H[[i, j, k]])
                if (N @ x <= H + 1e-9).all(): pts.append(x)
    pts = np.unique(np.round(np.array(pts), 7), axis=0); V = []; F = []
    for i in range(len(N)):
        on = pts[np.abs(pts @ N[i] - H[i]) < 1e-6]
        if len(on) < 3: continue
        c = on.mean(0); a = on[0] - c; a /= np.linalg.norm(a); b = np.cross(N[i], a)
        on = on[np.argsort(np.arctan2((on - c) @ b, (on - c) @ a))]; o = len(V); V.extend(on)
        F += [(o, o + t, o + t + 1) for t in range(1, len(on) - 1)]
    return np.array(V), np.array(F)


def fracture(rng, age, L=None, sink_share=None):
    """v11: one piece broken out of the rock: the Voronoi cell of a seed among 9-13 neighbours, in a space flattened like layered reef rock
    (axes 1 : 0.5-0.85 : 0.35-0.6), long side 4-18 cm skewed small (v10's spread). Fresh (under FRESH_YR): the exact cell, flat facets.
    Older: worn: the surface where a smooth maximum of the cell's planes is 0 (softness 1.2-3.6 % of the length, growing over T_BURY years), with a lumpy crust,
    sampled from the cell's centre along 162 directions (320 triangles). Lies on its largest facet; sunk 20-50 % of its thickness, deeper
    with age. -> [(V, F)] local frame, centre over (0, 0)."""
    global _ICO
    if L is None:                                                                # v11b: a caller may give the size (gate-fall blocks 0.2-0.75 m)
        u = rng.random(); L = rng.uniform(0.04, 0.08) if u < 0.5 else (rng.uniform(0.08, 0.13) if u < 0.85 else rng.uniform(0.13, 0.18))
    m = rng.randint(9, 13); N = []; H = []
    for _ in range(m):
        d = np.array([rng.gauss(0, 1) for _k in range(3)]); d /= np.linalg.norm(d)
        N.append(d); H.append(0.5 * rng.uniform(0.6, 1.0))                       # the bisector half-way to a neighbour seed 0.6-1.0 away
    for ax in range(3):                                                          # the seed's own neighbours always close it in (no open cell)
        for sg in (1.0, -1.0):
            e = np.zeros(3); e[ax] = sg; N.append(e); H.append(0.5)
    N = np.array(N); H = np.array(H)
    S = np.diag([1.0, rng.uniform(0.5, 0.85), rng.uniform(0.35, 0.6)])          # layered rock: the cell flattened (planes carried through S)
    Ns = N @ np.linalg.inv(S); nl = np.linalg.norm(Ns, axis=1); Ns /= nl[:, None]; Hs = H / nl
    V, F = _planes_hull(Ns, Hs)
    sc = L / np.ptp(V, 0).max(); V *= sc; Hs = Hs * sc
    if True:                                                                     # v11 (critique 21 Nov): every piece keeps its break facets; fresh ones bevelled, old ones softened
        if _ICO is None:
            _ICO = (_icosphere(1), _icosphere(2))
        D, F = _ICO[1] if (L >= 0.08 or age < FRESH_YR) else _ICO[0]                                # v19 budget: pieces under 8 cm (half of them) take 80 triangles, larger 320
        if L >= 0.3:                                                             # v11b: a block (gate fall, 0.3 m and up) takes 1280 triangles, or its outline shows facets
            if len(_ICO) < 3:
                _ICO = _ICO + (_icosphere(3),)
            D, F = _ICO[2]
        c = V.mean(0); inr = float((Hs - Ns @ c).min())                          # how far the centre is from the nearest facet
        k = min(L * (0.005 + 0.013 * min(1.0, age / T_BURY)), 0.22 * inr)        # softness capped so the smooth max never swallows a thin piece
                                                                                 # (critique 21 Nov: 3-9 % made river pebbles; reef rubble stays angular, edges softened)
        lo = np.zeros(len(D)); hi = np.full(len(D), 2.0 * L)
        for _ in range(32):                                                      # bisection: smooth max of the planes = 0 along each direction
            t = 0.5 * (lo + hi); P = c + D * t[:, None]; z = (P @ Ns.T - Hs) / k; zm = z.max(1)
            f = k * (zm + np.log(np.exp(z - zm[:, None]).sum(1)))
            lo = np.where(f < 0, t, lo); hi = np.where(f < 0, hi, t)
        g = np.array([[rng.gauss(0, 1) for _k in range(3)] for _j in range(5)]); ph = [rng.uniform(0, 6.283) for _j in range(5)]
        crust = sum(np.sin(D @ (g[j] * (5.0 + 2.0 * j)) + ph[j]) for j in range(5)) / 5.0   # crust and borings: a lumpy skin, 3 % of the length
        V = c + D * (0.5 * (lo + hi) * (1.0 + 0.02 * crust * min(1.0, age / FILM_YR)))[:, None]
    # lie on the largest facet of the cell (worn pieces too: the wear keeps the facets' planes)
    areas = []
    for i in range(len(Ns)):
        on = np.abs(V @ Ns[i] - Hs[i]) < 0.025 * L
        areas.append(on.sum())
    best = int(np.argmax(areas))
    n = Ns[best]; z = np.array([0.0, 0.0, -1.0]); v = np.cross(n, z); cc = float(n @ z)
    R = np.eye(3) if np.linalg.norm(v) < 1e-9 else (np.eye(3) + _skew(v) + _skew(v) @ _skew(v) / (1 + cc) if cc > -0.999 else np.diag([1.0, -1.0, -1.0]))
    V = V @ R.T; th = np.ptp(V[:, 2]); sink = 0.2 + 0.3 * min(1.0, age / T_BURY) + 0.35 * max(0.0, age - T_BURY) / (T_LIFE - T_BURY) + rng.uniform(-0.05, 0.05)   # v11: past T_BURY years the sand takes it
    if sink_share is not None:
        sink = sink_share                                                        # v11b: a big block settles by its own rule (fallen_blocks BURY), not a chip's
    V[:, 2] -= V[:, 2].min() + sink * th
    V[:, :2] -= V[:, :2].mean(0)
    if sink > BURIED_GONE:
        return []                                                                # under the sand: nothing shows
    e = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    if (np.einsum("ij,ij->i", e, V[F].mean(1) - V.mean(0)) < 0).mean() > 0.5:
        F = F[:, [0, 2, 1]]
    return [(V, F)]


def apron(rng, rf, cur, floor=None, keep_out=(), head_r=None, wave_deg=None, blocks=()):
    """The apron's pieces in order: dicts {dx, dy, kind 'fragment'|'chunk', yaw, shade, parts (fragment only), size (chunk only)}.
    Hosts add their floor height and build chunks their own way (make_reef_kit: a bent icosphere). Pieces never pass through each other:
    each new one is redrawn (spot, and turn for a fragment) up to 30 times until its plan clears the pieces already down; one that never
    fits is left out (the apron holds what fits). v3: with floor(dx, dy) -> metres given, each spot is GROWN by settle() (downslope and
    into the lee); without it, v2's ring rule (spot()). v4: a grown spot that is already taken doesn't send the piece back to start (v3 did,
    so pieces queued along the moat's floor line in one file, a bead ring); it comes to rest on the outer flank of the pile there: it moves out
    1-3 cm at a time, outward and a little downstream, fanned +-63 deg, until it fits. So rubble heaps where the water drops it.
    v7 (World Sketch 13 Nov, FL3 'zero faults close'): keep_out = circles (dx, dy, r) in metres from the head's centre that something
    solid already stands on (a coral's foot, island/lagoon/coral_feet_vN.json): they start as taken, so a piece that lands there comes to rest
    against the colony's base on the pile rule, never under it poking through.
    v8: head_r(angle) -> metres, the head's real ground outline (see settle): pieces settle round it and never rest inside it."""
    def off_head(circ):
        return head_r is None or all(math.hypot(x, y) - r >= head_r(math.atan2(y, x)) for x, y, r in circ)
    out = []; taken = [(float(x), float(y), float(r)) for x, y, r in keep_out]
    n_all = int((110 + 60 * rf) * (COUNT_SCALE_V11 if PIECE == "fracture" else COUNT_SCALE))
    hist, storms = history(rng, n_all, cur, wave_deg, blocks) if PIECE == "fracture" else (None, None)
    for k in range(n_all):
        hk = hist[k] if hist else None
        knuckle = (rng.random() >= FRAGMENT_SHARE) if not hk else False         # v5: every piece is a branch bit; 40 % short and fat
        sh = shade(rng, "fragment") if not hk else shade_age(rng, hk["age"])    # v11: colour from the time since the break
        if hk:                                                                   # v11: broken out of the rock by its cause, worn by its age
            parts = fracture(rng, hk["age"]); fp = _footprint_any
            if not parts:
                continue                                                         # buried: the sand took it
        elif PIECE == "chip":                                                    # v10: a fractured chip (Gary 13:21Z)
            parts = chip(rng); fp = _footprint_any
        else:
            parts = fragment(rng, worn=sh[1] == 0.0, knuckle=knuckle); fp = _footprint   # aged pieces are worn round at both ends; fresh ones keep the break
        size = 2.0 * (max(r for _x, _y, r in fp(parts[0][0])) - 0.003)  # v6: how thick it is, for how far the water carries it
        frag = True
        ok = False
        for _ in range(30):
            if hk:
                got = settle(rng, rf, cur, floor, size, head_r, taken, src=hk["src"], lose=True) if floor is not None else spot(rng, rf, cur)
                if got is None:
                    break                                                         # v11: lost to the open lagoon
                dx, dy = got
            else:
                dx, dy = settle(rng, rf, cur, floor, size, head_r, taken) if floor is not None else spot(rng, rf, cur)
            out_dir = None
            for _s in range(PILE_STEPS if floor is not None else 1):
                for _t in range(2 if frag else 1):
                    yaw = rng.uniform(0, 2 * math.pi)
                    circ = fp(place(parts[0][0], yaw, (dx, dy, 0.0))) if frag else [(dx, dy, 1.5 * size)]   # a chunk: a lump up to 1.5 size (make_reef_kit: 1 + 0.5 noise)
                    if _clear(circ, taken) and off_head(circ) and not (size < (SCOUR_D_V11 if hk else SCOUR_D) and _scour(dx, dy, rf, cur[0], cur[1]) > 0.12):
                        ok = True; break                                         # v6: and a thin piece never rests in the scour
                if ok:
                    break
                if out_dir is None:                                               # the spot is taken: it comes to rest on the pile's outer flank
                    rr = math.hypot(dx, dy) or 1.0
                    ox, oy = dx / rr + PILE_DOWN * cur[0], dy / rr + PILE_DOWN * cur[1]; ol = math.hypot(ox, oy) or 1.0
                    th = math.atan2(oy, ox) + rng.uniform(-PILE_FAN, PILE_FAN)        # it rolls off the pile any way outward, not along one spoke
                    out_dir = (math.cos(th), math.sin(th))
                st = PILE_STEP * rng.uniform(0.5, 1.5); dx, dy = dx + st * out_dir[0], dy + st * out_dir[1]
            if ok:
                break
        if not ok:
            continue
        taken += circ
        out.append(dict(dx=dx, dy=dy, kind="fragment", knuckle=knuckle, size=size, yaw=yaw, shade=sh, parts=parts,
                        **({"cause": hk["cause"], "age_yr": round(hk["age"], 3), "storms_seen": hk["storms"]} if hk else {})))
    return out
