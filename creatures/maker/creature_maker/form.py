"""Stage 2, FORM: the creature as a signed-distance solid, built only from the adapted record.

Structure level 0 is the body mass (a loft of record sections). Structure level 1 is bone plates under the skin (opercle,
preopercle, maxilla; from below the lower-jaw rami and the branchiostegal membrane) and the mouth cleft (the orbit's rim is the
swelling round the eye, Form._tissue_eye, part of the loft). The form is never shipped: it is the bake source and the surface the
cage snaps to. Input: the adapted record (record.adapt). Output: a Form object (and, optionally, a dense mesh for the bake).
"""
import weakref
import numpy as np
from scipy.interpolate import PchipInterpolator, CubicSpline
from scipy.optimize import lsq_linear
from . import horns


def pch(tab):
    a = np.array(tab, float); f = PchipInterpolator(a[:, 0], a[:, 1], extrapolate=False)
    lo, hi = a[0, 0], a[-1, 0]
    return lambda x: f(np.clip(x, lo, hi))


def smax(a, b, k):
    """smooth maximum: exactly a where b is more than k below it."""
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1); return a * (1 - h) + b * h + k * h * (1 - h)


JAW_MIN = 0.003    # DEFAULT: least thickness of each jaw at the mouth line (SL): one lip thickness (cage.mouth.TLIP)
JAW_K = 0.002      # DEFAULT: the outline is carried round the mouth line over this height (SL), no crease
JAW_SKIN = 0.002   # DEFAULT: skin over the lower jaw's bone (SL): the head below the mouth is this much wider than the record's rami
JAW_RUN = 0.012    # DEFAULT: behind the jaw joint the head returns to its traced section over this length (SL), a ridge-width
JAW_BAND = 0.25    # DEFAULT: least depth (share of the head's depth under the mouth line) between the mouth line and the ramus's outer line
JAW_SOFT = 0.08    # DEFAULT: width of the smooth minimum between the jaw's width and the traced section's (share of the width)
JAW_FADE = 0.5     # DEFAULT: share of the jaw's length, chin to its built end, over which it hands back to the loft (plus JAW_RUN).
                   # The back of the ramus lies under the cheek (preopercle, adductor muscle); handed back over JAW_RUN alone, a
                   # deep jaw narrower than the cheek ended in a ledge on the flank (angelfish: 40 % of the width in 1.2 % SL)
JAW_N_MIN = 1.6    # DEFAULT: least exponent of the lower jaw's round (jaw_round): 1 is a straight V, a crease down the midline keel
JAW_N_MAX = 3.0    # DEFAULT: most (a round this square is the loft: the cap takes over)
JAW_DEEP = (0.15, 0.35)   # DEFAULT: the jaw's round is built where the jaw is at least the first of these deep for its width (depth
                   # under the round's start / half-width there), whole from the second
JAW_N_RUN = 0.03   # DEFAULT: length (SL) over which the round's exponent is faired along the jaw
JAW_K_MIN = 0.2    # DEFAULT: the lower jaw narrows a traced section to no less than this share (a record ramus inside the midline;
                   # the triggerfish's beak jaw is 0.21 of its traced section: 0.35 left it 44 % too wide, JW1)
TAIL_TIP = 0.004  # DEFAULT (SL): the body's trailing edge lies this far in front of its end (the cage's last ring, template.X1, where the two
                  # flanks meet on the caudal fin's plane)
TAIL_RUN_MIN = 0.06  # DEFAULT (SL): the peduncle closes onto the caudal fin's plane over at least the body's last 6 % SL (critique r0 fault 2:
                     # "over the last 6 % of body length the cross-section area falls smoothly"). Closed over the last 3.4 % SL as a wedge
                     # (TAIL_CLOSE, round 1 of 0.7.0) it was one ring band of the cage: trevally's half-width 1.09 -> 0.19 % SL and its area
                     # -88 % between two rings 2.9 % SL apart, damsel's 4.4 -> 0.19 % SL: "a flat boxy stub where the caudal is glued on"
TAIL_STEP = 0.15     # DEFAULT: ... and its area falls by no more than this share of the peduncle's own section (the area TAIL_RUN_MIN in
                     # front of the trailing edge) per TAIL_SLICE (the critique's measurable check). Read against each slice's own area
                     # the check forbids a closed end within 6 % SL (the end would keep 0.85^12 = 14 % of the section: damsel's trailing
                     # ring 2 % SL thick), and the only profile that meets it, a constant rate in log space, stands at 62 deg where a
                     # wide stalk starts closing: the shoulder the check is there to catch
TAIL_SLICE = 0.005   # DEFAULT (SL): ... (0.5 % SL slices)
TAIL_SLOPE = 1.2     # DEFAULT: ... and the half-width and the outline fall no steeper than this along the body over that window (50 deg,
                     # 0.7.0's wedge limit; the critique's "no body face within 30 deg of facing straight back" is 60)
TAIL_W_SLOPE = 0.6   # DEFAULT: ... seen from above it thins no steeper than this (31 deg a side). At the outline's 1.2 the snapper's thick stalk (its last tenth is
                     # not in the photo from above: carried on in a straight line) held its width to 5 % SL from the end and closed at 45 deg: a round knob
                     # with a pale ring round the foot of the tail (23 Dec)
TAIL_STEP_FIT = 0.8  # DEFAULT: the run is sized for this share of TAIL_STEP on the form: the cage carries the curve on rings
                     # template.TAIL_RING apart, and a chord between two rings steps a little more than the curve under it
TAIL_RUN_MAX = 0.15  # DEFAULT (SL): ... over no more than this
TAIL_W_SHARE = 0.92  # DEFAULT: the half-width comes in to HW_MIN over this first share of the run, evenly (TAIL_W_SOFT): the stalk
                     # thins sideways to a blade that lies on the fin's rays. Closed at the edge itself the last band was a chisel
TAIL_W_SOFT = 0.3    # DEFAULT: share of that taper spent easing in, and easing out. A smoothstep put most of the turn in one band: a dark
                     # collar round the tail root (joins sheet, 23 Dec)
TAIL_END_H = 0.95  # DEFAULT, from photos: the stalk keeps this share of its traced half-height to the edge. A real stalk stays full height
                  # to the fin's root and closes by thinning (the traced tail.fleshEnd margins: snapper, trevally, flashlight fish stand at
                  # full height over their last 4 % SL). Brought in to 0.45 it ended as a pointed stump lying on the fin (Gary, 23 Dec)
TAIL_LOBE = (0.045, 0.985)      # DEFAULT, from the traced margins: over the last 4.5 % SL the skin's edge rounds off seen from the side, a shallow
                  # convex margin across the rays. In the cage alone it lay outside the form and took no true normal: a dark wedge
HW_MIN = 0.002    # DEFAULT: least half-width of a cross-section (SL). A traced top view can close to a point at the snout
                  # while the side view still has height there; a zero width is a section with no inside (the loft divided by it)
NOSE_ROUND = 1.0   # DEFAULT: radius of the snout tip seen from above, x half the snout's height at x = 0 (as round from above as it is blunt from the side)
SNOUT_FROM = 2.5   # DEFAULT: the snout, seen from above, is what lies in front of this many lengths of the mouth
FRONT_FAIR = (0.004, 0.13)      # DEFAULT (SL): the outline's front is faired over this much of its own length, back to here
NOSE_CAP = 0.5     # DEFAULT: length of the snout's round front seen from the side, x half the height of the traced front at x = 0
# ---- the eye's aim, the swelling round its rim and the head's facing round it. Source for the scan numbers: the Species thread's 79 CC0 photogrammetry scans
# (plans/species_system/gapfill/README.md "Eye aim, round 1"; eye_aim_r1/gaze_report.json meta, skin_targets.json meta).
RING_R = (1.6, 2.4)          # DEFAULT: the skin ring round the eye (x eye radius) whose best plane is "the skin's facing" (the scans' ring, eyedir.py)
AIM_BELOW_SKIN = 7.5         # DEFAULT (deg): the eye disc aims this far below the skin ring's plane (scan median, n 48)
AIM_UP = (-6.0, 12.0)        # DEFAULT (deg above horizontal): the range real eye discs keep to: scan median 2, spread 8-10 (regression error 10.7,
                             # "noise 10-17 on dead scans"); the skin follows the head's shape, the globe sits in the skull and stays near level
AIM_FWD = (4.0, 26.0)        # DEFAULT (deg toward the snout): scan median 14.3, IQR 10.2-19.6, error 7.8 -> median +- 1.5 errors
SWELL_REACH = RING_R[0]      # DEFAULT (x eye radius): the swelling round the rim has run out where the scans' skin ring begins, so the ring
                             # stays the head's own. (PR #109 ran tissue out to 3 radii and along the whole skull roof: 17 of 28 traced heads
                             # came out more than 8 deg fuller than the scan line, with a boxy roof creased from brow to snout)
RING_LINE = (-57.4, 103.8)   # the scans' line: skin ring degrees above horizontal = a + b x eye height in the local body depth (79 species, r 0.84;
                             # the same line as checks.EA1_LINE)
RING_HOLD = 7.0              # DEFAULT (deg): a head whose skin ring lies further than this off the line (or off record eye.skin_up) is turned
                             # back to it: 1 deg inside the line's leave-one-out error (8.0, checks.EA1_TOL)
SWELL_SLOPE = 0.75           # DEFAULT: where the swelling stands high (the brow of a high eye) it runs out further, no steeper than this
                             # (rise over run), as far as the scans' band lets the skin ring fill (RING_HOLD) and never past SWELL_MAX
UNDER_EYE = (0.25, 0.25)     # DEFAULT: under the eye the swelling runs out this much gentler, and the roll round it is this share of its height: the skin below an eye lies flush on the cheek
                             # (living snappers, iNaturalist 25906811, 14126203). As steep and as high there as over the eye, the eye stood on a mound whose underside fell into shade
                             # with a hard edge: "a dirty smudge", "a button in a machined ring" (blind judge, 25 Dec)
SWELL_MAX = 3.0              # DEFAULT (x eye radius): HP-HEAD-ORBIT-1 read the scan skin profile to 2.0 R; the ring ends at 2.4
ORBIT_TISSUE = 0.05          # DEFAULT (x eye radius): the soft tissue over the orbit's bony margin: a low roll of skin round the eye, this high over
                             # the swelling, its crest on the margin (the record's orbit radius), run out to nothing at the eye's edge and as far
                             # outside the margin again. Old Eyes v9-v12 EYE_ORBIT ("the eye stands out of a swelling, not a hole"): the collar
                             # EYEORBRING 0.12 / EYEORBRINGC 0.18 / EYEORBRINGW 0.13 globe radii = 0.15 eye radii high, 0.225 out, 0.16 wide.
                             # Place and width are the old collar's; its height is a third of the scan-true window's (cage.eye.CORNEA_SAG <=
                             # 0.15), so the cornea stands proud of it: at the old height the eye lay level with the roll, in a crater
ORBIT_NEAR = 1.2             # DEFAULT (x eye radius): the roll's crest stands no nearer the eye's middle than this, whatever orbit the record
                             # gives (a traced record's visible eye can be as large as its bony orbit). Nearer, a roll ORBIT_TISSUE high is
                             # a ridge: held a tenth of the radius off the rim (round 4's first build) it was 0.79 steep on 11 of the board's
                             # 37 fish, against 0.36 on the trevally (checks.EY7_SLOPE_MAX 0.6)
ROLL_RAY = 0.5               # DEFAULT: the roll takes at most this share of the room the swelling leaves it on the loft's rays. The loft's skin
                             # is met ONCE along a ray from a section's centre (loft_point looks for that one root). On a thin deep head
                             # with a high eye the skin under the eye lies close to such a ray already, and a roll 0.05 eye radii high
                             # turned it back on the ray: a jump in the loft there, FM1's crease 46 deg on the moorish idol and 22 on the
                             # surgeonfish (round 4's first build). Such a head carries a lower roll (surgeonfish 0.035) or next to
                             # none (moorish idol 0.006)
ROLL_SECTIONS = 15           # DEFAULT: sections through the roll on which that room is measured, evenly from its front end to its rear end
SWELL_FILLET = 0.1           # DEFAULT (x eye radius): the skin turns from the eye's plane onto the swelling's run-out within about this far
                             # of the rim (the plane's slope is kept at the rim itself: no crease there). A tenth of the radius is half
                             # a cell of the eye patch's first ring; the brow it can still raise is under 0.03 eye radii (check EA3)
HOLD_REACH = 2 * RING_R[1]   # DEFAULT (x eye radius): that turn is whole out to the ring's outer edge and has run out at twice that
HOLD_K = (0.5, 1.5)          # DEFAULT: the turn narrows or widens a section to no less than half, no more than half again (and never past the half-width)
ORBIT_SWELL = 1.0            # DEFAULT: half-length of the dorsal outline's swell over an eye that stands above it, x the eye's radius + margin:
                             # the eye's own length. (PR #109 made it 2.0 to hide the bar its boxy roof left across the forehead; the side
                             # silhouette paid: porcupinefish head IoU 0.973 -> 0.953, SIL1 lost. With the roof's round edge there is no bar.)
ROOF_EDGE = 0.25             # DEFAULT (x eye radius): where the swelling reaches the dorsal outline (a high eye) the section closes on the midline
                             # as a roof with a round edge this deep at the rim, deeper further out (the two taken as a hypotenuse: no
                             # corner at the rim). On the 28 traced fish: at 0.15 the edge is tight enough to read as a crease (FM1 11.8 deg,
                             # grouper), at 0.35 the rim's top falls 0.16 eye radii short of the eye's plane; at 0.25 FM1 <= 5.2, rim <= 0.05.
                             # (A superellipse of exponent 6, PR #109, closed as a flat lid with a square edge: FM1 54 deg on the proof
                             # record with a traced section.)
U_EDGE = 1 - 1e-9            # DEFAULT: the section's edge (normalised height) at which a width factor is held; past it lies the outline. (At
                             # 0.999, PR #109, a swelling that reached the outline was cut off there as a lid up to 0.2 % SL wide)
BARE_X, BARE_TH = 1201, 361      # DEFAULT: sections and rays of the bare body as triangles (Form.off_skin)
BARE_OUT = 0.002                 # DEFAULT (SL): further off than this the triangles say which side of the skin a point lies on, nearer the field does
_BARE = weakref.WeakKeyDictionary()      # each form's own, made when first asked for (a search tree can be neither copied nor sent to another process)
ROOT_TOL = 1e-8       # DEFAULT: _ray_root stops early once every ray's residual (t x rnorm - 1: a share of the radius) is under it
                     # (1e-9 SL on a 0.1 SL head: FM1's normals over 5e-6 SL see 0.01 deg of it)
LOFT_ITERS = 12      # DEFAULT: false-position steps of loft_point through the swelling round the eye; against 40 bisections on the 28 traced fish the worst difference is 4e-7 SL
HW_FAIR_TOL = 0.002   # DEFAULT: a half-width knot is faired by at most this (SL). A top view traced from a photo carries the trace's
                      # jitter (about 0.3 of 170 record units, 0.18 % SL, at knots 2 % SL apart): through the knots as they stand the
                      # flank's normal swings a few degrees from knot to knot, and the bake writes that as vertical bands (export r5)
HW_FAIR_LEN = 0.12    # DEFAULT: width changes shorter than this along the body (SL) are the trace's, longer ones the fish's: six
                      # knots of a 2 % SL trace. Jitter from knot to knot (wavelength 4 % SL) is cut 80 times. Trevally flank
                      # ripple (checks FM1): 2.9 deg as traced, 0.96 at 0.08, 0.54 at 0.12, 0.46 at 0.16
OUT_FAIR_TOL = 0.008  # DEFAULT: the side outline's knots (top, bot) are faired by at most this (SL). A side trace follows the fin bases
                      # where a fin meets the body (a bump of up to 1 % SL at the dorsal, pelvic and anal origins), which the body has not:
                      # at the half-width's 0.002 the back/belly ripple (FM1) stayed 3.5-4.6 deg rms on goatfish and butterflyfish,
                      # at 0.005 1.0-1.6, at 0.01 <= 1.35 on all six tested (knots moved <= 1.0 % SL)
FAIR_DEPTH_EASE = 0.1   # DEFAULT (SL): behind the gill opening the faired trunk's depth scale eases in over this length
OUT_FAIR_LEN = HW_FAIR_LEN  # DEFAULT: over the half-width's length: shorter turns are the trace's, longer ones the fish's
SECT_FAIR_LEN = 1.2   # DEFAULT: the same round a section, in radians of its polar angle: about eight rows of a 21-row trace (a
                      # section is one closed oval: what is shorter than a third of its half-boundary is the reading)
SECT_RUN = 0.03        # DEFAULT: traced cross-sections no further apart than this (SL) are one run, read as a curve through them; further apart, single readings with a smooth step between (_across)
SECT_FAIR_TOL = 0.02  # DEFAULT: a traced cross-section row is faired by at most this share of the section's half-size (rows are read
                      # off a scan every 0.1 of the height to about 2 % of the width: plateaus and steps between rows are the reading)
COL_HEAD, COL_BLEND = 0.04, 0.20   # DEFAULTS: the columns round the body keep the head's even angles to this far behind the gill
                      # cover's rear edge (SL), and reach the trunk's spacing over this length (see Form._asp)
PLATE_CHAMFER = 0.004   # DEFAULT: a plate's free edge rises to its full step over two cells of the dense form (0.2 % SL each). An edge
                        # sharper than the bake source can carry comes out of marching cubes as a staircase, and the bake writes
                        # the staircase into the normal map: saw-toothed plate edges (export r6, trevally: 6.5 % of the head's
                        # dense-form normals more than 10 deg off the form's own gradient; check FM2)
PLATE_SLOPE = 1.0       # DEFAULT: and no steeper than this (rise over run, 45 deg) at its steepest: a bone's edge under skin is a bevel, and
                        # a wall in the normal map is the cage's shape in the map (P6). The crisp line of a gill cover is the cage's
                        # own flap edge at the slit, not this bevel
PLATE_STRIP = 0.07      # DEFAULT: the preopercle shows as a strip this wide in front of its free margin (SL): a level limb PLATE_STRIP - PREOP_LIMB
                        # wide (about one cage ring: its front edge is the cage's ring in front of the margin, cage/plates.py) and its rise
PLATE_SHELL = 0.012     # DEFAULT: plates are worked out within this distance of the bare body's surface (SL), twice the thickest
                        # step a record carries (cover.step 0.6 % SL): further out or in, the solid is the bare body's
SKIN_OVER = 0.0003      # DEFAULT: the skin's outer face is taken this far outside the loft that the mouth and gill linings are laid out in
                        # (SL). Up to export r6 it was a by-product, never stated: two smooth unions of plates with the body each lowered
                        # the whole solid by a quarter of their 0.06 % SL blend. The unions are gone; the clearance is not yet
                        # spare: without it the lip loops of narrow mouths cross their own lining (8 traced fish: rest crossings
                        # 147 -> 200; moorish idol 34 -> 80, blenny 113 -> 119, pufferfish 0 -> 1). It stays, as a stated number,
                        # until the mouth's own clearances carry it (mouth round 3)
PLATE_MANDIBLE = 0.0    # DEFAULT: the lower-jaw ridge plate's step, a share of the cover's step (it was 0.6). The rami's shape is the form's
                        # convex jaw shell (jaw_round, JW1/JW2); a round ridge laid over it doubled the ramus: a band under the closed
                        # mouth, and between its upper flank, the maxilla and the preopercle the bare cheek lay 0.22 % SL lower (a basin
                        # read as a pouch under the jaw, export r12-r13; 0.03 % SL without the ridge)
PLATE_TUCK = 0.5        # DEFAULT: where a plate runs on under another's free margin (the gill cover under the preopercle) it keeps this
                        # share of the upper plate's step at that margin and runs out one bevel under it: the margin reads as the upper
                        # bone's step down onto the lower one. Faded to nothing on the margin itself, the skin behind it fell to the
                        # bare body and rose again: a groove along the preopercle's lower limb, read as a pouch under the jaw (export r12)
LOBE_OVER = 0.15        # DEFAULT: the pectoral's fleshy base reaches this much past the root line's ends (0.35 parked mound, r7fins: with
                        # LOBE_FRONT 0.4 it stood round the root as a glossy dome in front of the trevally's fin, r2 second build)
LOBE_FULL = 1.2         # DEFAULT: the lobe stands this much fuller than the fin's rise over its base, so the base lies in it (no daylight)
LOBE_FALL = 0.7         # DEFAULT: it rises from every edge as a round over this share of the base band's depth (all its edges buried:
                        # a free rear margin, a bevelled wall under the fin, showed through the membrane as a pad with a shiny rim, trevally r2 first build)
LOBE_SLOPE = 0.25       # DEFAULT: ... and never steeper than this (14 deg): a muscle swells out of the flank. On a long fin (trevally) the step is at its
                        # cap and the rise was a ramp of 27 deg, whose upper face stood in the sun as a pale patch above the fin's root (23 Dec)
LOBE_CLEAR = 0.003      # DEFAULT (SL): ... but starts no further forward than this behind the gill cover's free margin (the flap's own wall)
LOBE_FRONT = 0.1        # DEFAULT: ... and runs out in front of the root line over this share of its half-length (0.8 parked: the mound
                        # read as a lump in front of the fin; the wedge needs only to start under the fin's root)
LOBE_BASE = 0.12        # DEFAULT: its depth behind the root line, a share of the fin's reach: the fin's base band (record baseBand.w; fins.PAIR_BASE)
LOBE_MIN, LOBE_MAX = 0.003, 0.01   # DEFAULTS (SL): its step (what the fin rises over its base at its rest angle: sin(angle) / 2 of the
                        # base's depth) is kept within these
LOBE_OPEN = 0.022, 0.7  # DEFAULT (SL; share): under a fin the record holds open (skeleton.pectoral.open) the base is the muscle that rows it, a stub that stands out of the
                        # flank: its step may go up to the first, its sides be as steep as the second (living boxfish and cowfish, head-on: 2 to 3 % of the length, 28 Dec)
PLATE_P = 4.0           # DEFAULT: where plates overlap their thicknesses join as a p-norm: the thicker one, with a round fillet
MAXILLA_STEP = 0.6      # DEFAULT: the maxilla's step, a share of the gill cover's (record cover.step; it was the plate call's own 0.6)
MAXILLA_END_H = 0.6     # DEFAULT: behind the mouth corner the maxilla runs on as a blade this share of its height (mouth.maxilla_h) tall at its end
                        # (an expanded rear end, the perciform maxilla's: as tall as its shaft or taller; at least three bevels, so it has a top)
MAXILLA_TAIL_MIN = 0.004  # DEFAULT (SL): a maxilla line that ends less than this behind the mouth corner adds no blade
MAXILLA_JOINT = 0.01    # DEFAULT (SL): ... and the blade ends at least this far in front of the jaw joint (the lower jaw's hinge stays the jaw's)
LIMB_ORBIT = 1.6        # DEFAULT (eye radii): inside this of the eye's centre the preopercle's limb stays the wedge (the maxilla's orbit hold, 1.6 radii)
LIMB_ORBIT_EASE = 0.4   # DEFAULT (eye radii): ... easing to the limb over this much further out
PREOP_LIMB = 0.05       # DEFAULT (SL): the preopercle rises over this width from the front edge of its strip (PLATE_STRIP) and is a level limb
                        # behind it to its margin: a raised bar. As a wedge over the whole strip (thick at the margin, nothing at the front) it
                        # read as a step cut into the cheek, "a crease" (ceiling round 4, 5 Dec, H-b). The rise is as gentle as the wedge's
                        # front was: a 2.5 % SL rise lifted the skin under a large eye's patch off its loops (beryx EY7 0.024 % SL)
PREOP_CLEAR = 20.0      # DEFAULT (deg round the section from straight below, the angle a gill V's isthmus takes): the preopercle is a bone of the cheek and ends
                        # where the cheek turns under the throat. A line traced from the side cannot tell the two apart: a clownfish's ran on along its belly outline, so
                        # both bones met on the midline and the coat drew their shaded edges down the middle of the throat as a dark crack, forked at the gill
                        # slits (24 Dec). A living throat is smooth there
PREOP_STEP = 0.75       # DEFAULT: the preopercle's step, a share of the gill cover's (record cover.step). It stands on the cover that runs on
                        # under its margin (plates: stand): the cover is a wedge that thickens toward its own rear edge, and where it was
                        # as thick as the preopercle (the lower half of the trevally's limb: 0.42 % SL of cover under a 0.33 % SL plate)
                        # the two were flush and the margin had no step, only the cage's gap: "a knife-cut slit with no plate relief
                        # either side" (ceiling rubric, independent grey read of head round 1, 4 Dec)
# ---- lips (old cage MOUTH_LIPS, 11 Nov "clean head base": lips by form, drape, rounded end; never switched on there)
LIP_CREST = 0.4         # DEFAULT: the lip keeps the body's own surface this share of its height from the mouth line (its crest), then falls into the fold
LIP_FOLD = 1.6          # DEFAULT: depth of the fold behind the lip (the groove where the lip's skin turns into the snout's or the chin's), as a multiple
                        # of how far the record says the lip rolls out (lips.upRoll.out). The lip stands over its fold, never over the traced
                        # outline: the record's outline is the lips' own (a crest 0.15 % SL proud of it cost the trevally 0.003 of its top-view
                        # IoU, SIL2). The old cage slid the band's edge to the lip's height and called it the groove
LIP_FOLD_W = 0.004      # DEFAULT (SL): the fold's far side runs out to the skin over this width: two cells of the dense form, as PLATE_CHAMFER
LIP_H_CAP = 0.45        # DEFAULT: a lip is no taller than this share of the mouth's length (damsel: record lips.thick 3.7 on a mouth 3.2 long)
LIP_END = 0.7           # DEFAULT: round the mouth corner the lips' band keeps this share of its height (old cage LIPS_TAPER: "the lips' end is round")
LIP_SLOPE = 1.0         # DEFAULT: a lip's flanks are no steeper than this (rise over run), as PLATE_SLOPE: taller than that the crest is lowered
FOOT_IT = 2             # DEFAULT: rounds of the foot's correction on the tangent plane (Form.foot). The body field is a distance taken along
                        # the ray from the section's centre, not along the skin's normal: on a thin snout or a head that widens fast it
                        # grows up to 4 times as fast as the true distance, and a step along its unit gradient put the foot of a point
                        # 0.1 % SL under the skin up to 0.6 % SL from its nearest skin point (95th percentile 0.37 % SL, moorish idol; LP2
                        # failed on the moorish idol, triggerfish, blenny, trumpetfish). Against a brute-force search round the lips: the
                        # Newton step alone 0.05 % SL at the 95th percentile, one round 0.014-0.027, two 0.010-0.015, three 0.009-0.010
# the face from the front, built as jaws (critic loop round 3). Structure rule: seen from the front the mouth is two bone arcs, the
# premaxilla's over the dentary's, each round in plan (owner's skull_3: both arcs a U, never a V). The lip loop lies on the loft at the
# mouth line's height, and for a straight mouth line (y falling evenly with x) the front view of the mouth IS its plan: z(x) along the
# line. The traced top view is the head's widest outline, a straight wedge in front of the eye on the snapper and grouper (the nose's
# round, NOSE_ROUND, ends 2 % SL behind the tip): lips laid on it run from the tip as straight lines, a V from the front (critiques
# r0-r2 fault 7; on the snapper and grouper the cage's lower lip of two chords was the larger part of it, cage/mouth.py plan). The record draws each jaw's arc with its width (jaw.premax, lips.upEdge, jaw.dentary: x, y, z): quarter
# ellipses in plan. At the mouth line the section is widened to that arc, scaled to the loft's own width where the line is widest.
JP_P = 2.0              # DEFAULT: the arc's superellipse exponent in plan, z = W (1 - (1 - s)^p)^(1/p), s from tip to corner, where the record
                        # draws no jaw with width (2: a quarter ellipse; the four test records' premaxillae fit 1.8-2.4)
JP_P_FIT = (1.4, 3.0)   # DEFAULT: the exponent fitted to the record's lines is held in this range (1: the wedge; past 3 a box front)
JP_P_SLIM = 0.75        # DEFAULT: ... unless the head from above is slimmer than such an arc: down to this one (under 1 the arc is hollow, a beak: butterflyfishes, idols)
JP_H = 1.0              # DEFAULT: above and below the mouth line the widening runs out over this share of the way to the section's edge
JP_SOFT = 0.28          # DEFAULT: the widening starts from the loft's width with a C1 cubic over this share (cap_smooth): no crease where it begins
                        # (0.08: FM1 ripple 1.6 deg on the flank line of the tests' stress trevally; 0.35: one crossing face at the damsel's corner)
JP_RUN = 0.012          # DEFAULT (SL): the widening is looked for this far past the arc's end (it is nothing there: the arc meets the loft level)
JP_OVER = 1.06          # DEFAULT: ... and no lip stands further out than this x the head's traced half-width there: the trace from above IS the widest outline. A round arc
                        # drawn to the loft's width at the mouth's corner made the snapper's snout 0.061 SL wide 2 % behind the tip where its photo from
                        # above has 0.032: a duck's bill (23 Dec). The arc's exponent gives way until the arc lies inside (snapper 1.7, trevally 1.5, idol 1.1)
JP_MAX = 2.5            # DEFAULT: the most the jaw's arc widens a section (the loft_point root's bracket). The damsel's steep mouth line runs low on
                        # a narrow snout and asks 1.8-2 there: held at 1.5 its lips swelled at the tip and pinched behind it, a 104-107 deg corner
                        # from the front and in plan (FJ1, FJ5), in the form itself. (2.5 gave the damsel 13 crossing faces with round 3's mouth
                        # cage; with each lip its own columns, none.) Snapper asks 1.5, grouper 1.36, trevally 1.07
# Structure rule: the head's top is the skull's roof under skin, round from the front (the critic's "keel ridge on top of the head" on the
# trevally and snapper: one traced trunk section, its ridge carried to the snout, and a superellipse under 2 on the damsel, n 1.6, whose
# crown has no radius at all). In the head the section's crown is at least a circle of CROWN_R x its half-width: the section is widened
# under its dorsal edge to that circle where it is narrower, the skin drawn over both as one convex sheet,
# whole to the eye's rear edge; from there the skull carries its crest between the nape's muscles and the crown runs out, to CROWN_RUN past the gill cover.
CROWN_R = 0.5           # DEFAULT: least radius of the head's crown from the front, x the section's half-width (critic: no corner sharper than
                        # 30 deg over a 1 % SL window: a radius of 1.9 % SL; half-widths at the eye 4-8 % SL on the four test fish)
CROWN_A = 0.4           # DEFAULT: ... and of CROWN_A x its half-height (never past the half-width): the cage's columns stand 10 deg apart round
                        # the head's section centre (plain angle, template 36 columns), so the first column off the midline lies 0.17 x the
                        # half-height across, and a crown carries a turn under 30 deg at that vertex only with a radius of 1.9 such spacings
CROWN_RUN = 0.10        # DEFAULT (SL): the crown has handed back to the traced section this far behind the gill cover's rear line: the nape's
                        # muscle (epaxial) runs on from the back of the skull, no edge between them. At 0.06 the round head stood on the sharper back as
                        # a cap, a V-shaped step across the nape (seen from above, 23 Dec); past 0.4 SL the traced section stands alone (0.18 still changed it there)
CROWN_EYE = 0.0         # DEFAULT (SL): and begins to this far behind the eye's rear edge: in a perch-like fish the skull's crest (supraoccipital) rises
                        # there. Held whole to the gill cover the back narrowed to a third within 0.1 SL, 0.39 SL a SL: still a helmet from above and
                        # a dent the stripes kinked across (both judges, 23 Dec)
BROW_FROM = 1.3         # DEFAULT (x eye radius): from here up to the roof the skin over the eye is one convex sheet as well: it lies over the swelling round the eye and
                        # the crown, with fat and muscle under it, and dips into no trough between the two. (Without: the trevally's swelling fell at 45 deg onto the
                        # foot of the crown, a crease of 68 deg over the brow: 'a crumpled patch, ragged highlights', judge 23 Dec)
BROW_REACH = (1.7, 2.6) # DEFAULT (x eye radius): whole as far ahead of the eye and behind it as the first, run out at the second
CROWN_SMOOTH = 0.03     # DEFAULT (SL): the crown's radius, as a share of its default, is carried along the body as its mean over this length
CROWN_T = 160           # DEFAULT: samples of the crown's width factor down the upper half of a section, even in the root of the depth under the edge
CROWN_CROSS = 55.0      # DEFAULT (deg): the most the crown's circle may cross the bare edge at: a circle that crosses steeper is wider than the
                        # head it stands on (the damsel's tall arch: shoulders from the front)
CROWN_DRAPE = True      # the skin over the crown runs down the common tangent of circle and flank (tests only: False is the bare union, a bead on the skull)
CROWN_WALL = 2.0        # the crown's circle reaches two radii under the edge (its diameter): no ray below that is solved with it
RICTAL_R = 0.35         # DEFAULT: the rictal fold's radius, as a share of the lower of the two lips at the corner, when the record has no
                        # mouth.rictalFold.r. The cage sinks the corner spoke's crest vertex by it (cage/mouth.py): the two lips end on the
                        # corner and their folds run together into the short fold behind it


def fair(x, y, tol, length, hold=()):
    """a traced table without the trace's jitter: the knot values of the smoothing spline that passes wavelengths longer than
    `length` and takes out shorter ones (least sum of (y - record)^2 dx + (length / 2 pi)^4 y''^2 dx), each knot moved by at
    most `tol` (knots listed in `hold` stay). Knots further apart than `length` are left as they are, so a table that is
    already fair moves little (the 28 hand-made half-width tables: 0.06 % SL at the median, at the close knots by the snout
    and tail root); knots closer than that lose what alternates from knot to knot. Returns the faired values."""
    x, y = np.asarray(x, float), np.asarray(y, float); n = len(x)
    if n < 4 or tol <= 0: return y.copy()
    h = np.diff(x); A = np.zeros((n - 2, n)); lam = (length / (2 * np.pi)) ** 4
    for i in range(n - 2):                       # second divided difference at knot i + 1, weighted by its share of the length
        g = np.sqrt(lam * (h[i] + h[i + 1]) / 2) * 2 / (h[i] + h[i + 1])
        A[i, i:i + 3] = g * np.array([1 / h[i], -1 / h[i] - 1 / h[i + 1], 1 / h[i + 1]])
    w = np.sqrt(np.r_[h[0], h[:-1] + h[1:], h[-1]] / 2)
    t = np.full(n, float(tol)); t[list(hold)] = 1e-9
    r = lsq_linear(np.vstack([A, np.diag(w)]), np.r_[np.zeros(n - 2), w * y], bounds=(y - t, y + t), tol=1e-13)
    return np.clip(r.x, y - t, y + t)


def pch_fair(tab, tol, length, keep=None):
    """pch through the faired knots (ends held: where the table closes it stays closed; keep: knots that stay too)."""
    a = np.array(tab, float); k = [0, -1] + ([] if keep is None else np.where(keep)[0].tolist()); return pch(np.c_[a[:, 0], fair(a[:, 0], a[:, 1], tol, length, hold=k)])


def cap_smooth(r, c, k):
    """r capped at c from below it: r up to c - k, c from c on, and between them the cubic that meets both with value and
    slope (C1). A smooth maximum of the two (smax) is not c where r = c, so a factor capped at 1 with it jumped where it began."""
    r = np.asarray(r, float); s = np.clip((r - (c - k)) / k, 0, 1)
    f = (c - k) + k * (s + s * s - s ** 3)        # value c - k with slope 1 at s = 0, value c with slope 0 at s = 1
    return np.where(r <= c - k, r, np.where(r >= c, c, f))


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)


def poly_sd2(px, py, poly):
    """signed distance to a closed polygon in the side plane (negative inside)."""
    P = np.array(poly, float); d = np.full(px.shape, 1e9); s = np.ones(px.shape)
    for i in range(len(P)):
        a, b = P[i], P[(i + 1) % len(P)]
        e = b - a; wx, wy = px - a[0], py - a[1]
        if e @ e < 1e-18: continue                # a repeated record point
        t = np.clip((wx * e[0] + wy * e[1]) / (e @ e), 0, 1)
        dx, dy = wx - e[0] * t, wy - e[1] * t; d = np.minimum(d, dx * dx + dy * dy)
        c1 = py >= a[1]; c2 = py < b[1]; c3 = e[0] * wy > e[1] * wx
        flip = (c1 & c2 & c3) | (~c1 & ~c2 & ~c3); s = np.where(flip, -s, s)
    return s * np.sqrt(d)


def line_d(P, lines):
    """smooth distance from points P (n, 3) to a set of open polylines (each (m, 3)): the distance d at which a straight
    line of infinite length would have the same pull, pull = integral of ds / r^3 along the lines (= 2 / d^2 for that
    line; closed form per segment). Beside a long edge it is the plain distance. It has no ridge where two edges are
    equally near (the plain nearest-edge distance has one along every corner's bisector, and a thickness made from it
    carried the ridges into the skin as faint creases from each corner of a plate)."""
    I = np.zeros(len(P))
    for A in lines:
        A = np.asarray(A, float)
        for a, b in zip(A[:-1], A[1:]):
            e = b - a; L = np.linalg.norm(e)
            if L < 1e-9: continue
            e = e / L; w = P - a; s1 = -(w @ e); s2 = s1 + L; d2 = np.maximum((w * w).sum(1) - s1 * s1, 0) + 1e-14
            I += (s2 / np.sqrt(d2 + s2 * s2) - s1 / np.sqrt(d2 + s1 * s1)) / d2
    return np.sqrt(2 / np.maximum(I, 1e-12))


def sstep(u):
    u = np.clip(u, 0, 1); return u * u * (3 - 2 * u)


def smooth_curve(pts, n=24):
    a = np.array(pts, float)
    a = a[np.r_[True, np.linalg.norm(np.diff(a, axis=0), axis=1) > 1e-9]]     # repeated record points would stall the spline
    t = np.r_[0, np.cumsum(np.linalg.norm(np.diff(a, axis=0), axis=1))]
    tt = np.linspace(0, t[-1], n)
    return [[float(PchipInterpolator(t, a[:, 0])(v)), float(PchipInterpolator(t, a[:, 1])(v))] for v in tt]


def notched(curve, notch, toward):
    """a bone's edge with the notch the record gives it (at: where, depth, width; SL): cut in square from above, run out in a round from below.
    toward: a point on the side the edge is cut into."""
    if not notch: return curve
    a = np.array(curve, float); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(a, axis=0), axis=1))]; t = np.linspace(0, s[-1], max(len(a), int(s[-1] / 0.0012)))
    a = np.stack([np.interp(t, s, a[:, k]) for k in (0, 1)], -1); i = int(np.argmin(((a - np.array(notch['at'])) ** 2).sum(1)))
    g = np.gradient(a, axis=0); n = np.c_[-g[:, 1], g[:, 0]]; n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
    n *= np.where(((np.array(toward) - a) * n).sum(1) < 0, -1.0, 1.0)[:, None]; down = -1.0 if a[-1, 1] > a[0, 1] else 1.0
    u = down * (t - t[i]) / notch['width']; k = sstep((u + 0.5) / 0.3) * sstep((0.8 - u) / 0.8)
    return (a + n * (notch['depth'] * k)[:, None]).tolist()


def edge_x(curve, y):
    c = np.array(sorted(curve, key=lambda p: p[1])); return np.interp(y, c[:, 1], c[:, 0])


def grad(f, P, e=4e-4):
    g = np.stack([(f(P + v) - f(P - v)) for v in np.eye(3) * e], -1)
    return g / (np.linalg.norm(g, axis=-1, keepdims=True) + 1e-12)


def low_end(line):
    """the preopercle's front lower end: its foremost point in the lower half (over all of it, a steep bone's top is the foremost: grouper)."""
    q = np.asarray(line, float); low = q[:, 1] <= 0.5 * (q[:, 1].min() + q[:, 1].max()); return int(np.argmin(np.where(low, q[:, 0], np.inf)))


class Form:
    """Body coordinates: x from snout (0) to tail root (XEND) in SL, y up, z to the left flank. theta 0 = dorsal midline,
    pi/2 = left (+z) flank."""

    def __init__(self, rec):
        self.rec = rec; O = self.O = rec['outline']
        # the side outline is faired as the top view is (HW_FAIR): a traced outline carries extra knots where a fin meets the body
        # (trevally top 0.524/0.531/0.572/0.589, bottom 0.335/0.344/0.493/0.523), and through them as they stand the back and belly
        # turned at each knot: the outline's curvature jumped there, and the bake wrote it as hard rings round the body at the fin
        # origins (Gary 29 Nov: "a hard groove around the middle"; the old cage fish have none)
        # the head's profile stays as traced (snout, nape and jaw shapes are the head's; the parrotfish's front silhouette moved when they
        # were faired): knots in front of the record's gill opening are held, the trunk's are faired
        _g = float(rec.get('gill_u', 0.0) or 0.0)
        def _fair(k):
            a = np.array(O[k], float); hd = list(np.nonzero(a[:, 0] < _g)[0]) + [len(a) - 1]
            y = fair(a[:, 0], a[:, 1], OUT_FAIR_TOL, OUT_FAIR_LEN, hold=tuple(hd)); y[hd] = a[hd, 1]      # held knots exact, not to 1e-9
            # the body keeps its traced depth: fairing lowers the deepest point a little, and the front silhouette's height is that point
            # (SIL2 on the parrotfish fell 0.901 -> 0.889). The faired trunk is scaled back to the traced extreme, the scale easing in
            # from the gill opening over FAIR_DEPTH_EASE so the head's held knots meet it without a step.
            j = int(np.argmax(np.abs(a[:, 1]))); r = a[j, 1] / y[j] if abs(y[j]) > 1e-9 else 1.0
            w = np.clip((a[:, 0] - _g) / FAIR_DEPTH_EASE, 0, 1); w = w * w * (3 - 2 * w)
            return pch(np.c_[a[:, 0], y * (1 + (r - 1) * w)])
        _top, _bot = _fair('top'), _fair('bot'); self.NUP, self.NLO = (pch(O[k]) for k in ('nUp', 'nLo'))
        self.OUT_FAIRED = max(float(np.max(np.abs(f(np.array(O[k], float)[:, 0]) - np.array(O[k], float)[:, 1]))) for f, k in ((_top, 'top'), (_bot, 'bot')))
        # structure rule: the snout closes. A traced side outline has one top and one bottom height per x, so a blunt snout
        # arrives as a front cut off square at x = 0, as tall as the lips (trevally 4.8 % SL): a flat front with a corner
        # above the upper lip and under the lower one, a horn and a box step once the jaw opens (export r7). The real front
        # is round: over the first NOSE_CAP of the front's half-height the outline closes on the mouth tip's height as an
        # ellipse arc (the jaws keep their JAW_MIN there: TOP, BOT). A snout that comes to a point keeps it.
        _ml0 = np.array(rec['mouth']['line'], float); _ml0 = _ml0[np.argmin(_ml0[:, 0])]; _t0, _b0 = float(_top(0.0)), float(_bot(0.0))
        self.NOSE_H = _h0 = 0.5 * (_t0 - _b0); self.NOSE_L = _L = NOSE_CAP * _h0; _yt = float(np.clip(_ml0[1], _b0, _t0)) if _ml0[0] < _L else 0.5 * (_t0 + _b0)
        _cap = lambda x: np.sqrt(np.clip(1 - (1 - np.clip(np.asarray(x, float) / max(_L, 1e-9), 0, 1)) ** 2, 0, 1))
        self._TOP0 = (lambda x: _yt + (_top(x) - _yt) * _cap(x)) if _L > 1e-4 else _top
        self._BOT0 = (lambda x: _yt + (_bot(x) - _yt) * _cap(x)) if _L > 1e-4 else _bot
        # structure rule: a blunt chin is one curve. A trace has one height per x, rounded and joined from two readings: where the
        # line falls steeply its direction shook by 3 degrees every 0.2 % SL, small steps down the sergeant major's chin and a
        # ragged foot under its lip (28 Dec). So the front of both outlines is faired along the line's own length, not along x.
        self.FRONT_FAIRED = 0.0
        def _front(own):
            from scipy.ndimage import gaussian_filter1d
            x = (FRONT_FAIR[1] + 0.02) * np.linspace(0, 1, 1500) ** 2; y = np.asarray(own(x), float); s = np.r_[0, np.cumsum(np.hypot(np.diff(x), np.diff(y)))]; ds = 4e-4; S = np.arange(0, s[-1], ds); X, Y = np.interp(S, s, x), np.interp(S, s, y)
            n = min(len(S) - 1, int(5 * FRONT_FAIR[0] / ds)); f = lambda A, flip: gaussian_filter1d(np.r_[flip(A[n:0:-1]), A], FRONT_FAIR[0] / ds, mode='nearest')[n:]      # (past the tip the line goes on as its other half)
            w = np.clip(S / (2 * FRONT_FAIR[0]), 0, 1) * np.clip((FRONT_FAIR[1] - X) / 0.03, 0, 1); w = w * w * (3 - 2 * w); X1, Y1 = X + w * (f(X, lambda q: q) - X), Y + w * (f(Y, lambda q: 2 * Y[0] - q) - Y)
            k = np.r_[True, X1[1:] > np.maximum.accumulate(X1)[:-1] + 1e-7]; g = PchipInterpolator(X1[k], Y1[k]); self.FRONT_FAIRED = max(self.FRONT_FAIRED, float(np.abs(g(X[2:-2]) - Y[2:-2])[X[2:-2] > 0.004].max())); e = FRONT_FAIR[1]
            return lambda x: np.where(np.asarray(x, float) < e, g(np.clip(x, 0, e)), own(x))
        self._TOP0, self._BOT0 = _front(self._TOP0), _front(self._BOT0)
        _hw0 = np.array(O['hw'], float)
        # a run of sections is one body, each laid as its share of the width there: that width is theirs, no trace to be evened. Faired, every section slid by another bit, and round the foot of
        # a cowfish's tube of a mouth, where the width goes from .05 to .10 in .02, a sharp crest stood up that tore in the near body (1 Jan 2027)
        _run = np.sort([q['x'] for q in O.get('sections') or [dict(x=np.inf)]]); _gap = np.r_[np.inf, np.diff(_run), np.inf]; _run = _run[np.maximum(_gap[:-1], _gap[1:]) <= SECT_RUN]
        _hw = pch_fair(O['hw'], HW_FAIR_TOL, HW_FAIR_LEN, np.abs(_hw0[:, :1] - _run[None]).min(1) < SECT_RUN / 2 if len(_run) else None)
        self.HW_FAIRED = float(np.max(np.abs(_hw(_hw0[:, 0]) - _hw0[:, 1])))       # how far the fairing moved a knot (SL)
        # structure rule: the snout is round seen from above where it is blunt seen from the side. A side outline that starts
        # with height at x = 0 (a blunt snout: the tracer's first column) over a top view that starts at zero width and
        # runs straight to its first knot is a wedge with a knife edge down the front of the head, as tall as the snout:
        # baked, a ridge from the snout through both lips into the chin, and a nipple on the nose from above (export r7).
        # The nose's radius seen from above is half the snout's height at the tip, and no more than keeps the round inside
        # the top view at every traced knot; a snout that closes to a point in the side view keeps its point.
        _k = _hw0[_hw0[:, 0] > 1e-6]
        self.NOSE_R = _R = max(min(NOSE_ROUND * _h0, float(np.min((_k[:, 1] ** 2 + _k[:, 0] ** 2) / (2 * _k[:, 0])))), 0.0)
        # the round joins the traced width with no step and no crease: half-width^2 = traced^2 + 2 R x (1 - x / R)^3, the
        # circle's own rise at the tip, run out (C2) one radius behind it. (A circle carried to its full radius and cut off
        # there stood proud of a narrow snout's traced width at its end: a step across the snout, a wall in the plates on
        # it and crossings in the mouth, 3 of 14 records.)
        _nose2 = lambda x: 2 * _R * x * (1 - np.clip(x / max(_R, 1e-9), 0, 1)) ** 3
        self.HW = lambda x: np.maximum(np.sqrt(_hw(x) ** 2 + _nose2(np.clip(np.asarray(x, float), 0, None))) if _R > 2 * HW_MIN else _hw(x), HW_MIN)
        # structure rule: a snout is nowhere sharper than a parabola, nor has it a waist. A trace gives the front of the top view one or two knots, and between
        # the nose's round and the first good one the head came out a wedge with a waist (clownfish 0.8 % SL at 1 %, traced 5.5 at 6 %): the lips laid on it met in a
        # fold down the chin and the mouth opened as a triangle (23 Dec). In front of where it is bluntest (the widest parabola from the tip, half-width^2 / x) half-width^2
        # is concave: its own upper hull. A long beak keeps its beak: the snout is measured in mouths (SNOUT_FROM), and never past the head's widest parabola.
        _hwr = self.HW; _g2 = np.linspace(0, 1, 401)[1:] ** 2 * max(SNOUT_FROM * float(np.ptp(np.array(rec['mouth']['line'], float)[:, 0])), 1e-3); _h2 = _hwr(_g2) ** 2; _i = np.where(_g2 > _R, _h2 / _g2, 0); _i = int(np.argmax(_i)); self.SNOUT_X = float(_g2[_i])
        _hu = [(0.0, float(_hwr(0.0)) ** 2)]      # (the tip itself is as wide as it was traced: at nothing, the lips' middle columns met there and lost their rows, beryx)
        for _p in zip(_g2[:_i + 1], _h2[:_i + 1]):
            while len(_hu) > 1 and (_hu[-1][1] - _hu[-2][1]) * (_p[0] - _hu[-1][0]) <= (_p[1] - _hu[-1][1]) * (_hu[-1][0] - _hu[-2][0]): _hu.pop()
            _hu.append(_p)
        _hu = np.array(_hu); self.SNOUT_FILLED = float(np.max(np.sqrt(np.interp(_g2[:_i + 1], _hu[:, 0], _hu[:, 1])) - np.sqrt(_h2[:_i + 1])))      # how much half-width it gave (SL)
        self.HW = lambda x: np.where(np.asarray(x, float) < self.SNOUT_X, np.maximum(np.sqrt(np.interp(x, _hu[:, 0], _hu[:, 1])), HW_MIN), _hwr(x))
        self.XEND = O['top'][-1][0]
        # the tail root closes onto the caudal fin's plane. Carried at the traced width to its end the stalk was a blunt disc
        # (trevally 1.2 % SL wide, damsel 8.8) round a fin with no thickness, an open cup at the fin's root (rubric round of 4 Dec);
        # closed as a wedge over the last 3.4 % SL (0.7.0, TAIL_CLOSE / TAIL_SLOPE) and rounded seen from the side over the last
        # 3 % (TAIL_ROUND) it was one band of the cage: a flat boxy stub with the caudal glued on (critique r0 fault 2, all four fish)
        _hwt = self.HW; _xe = self.XEND; _t1, _b1 = self._TOP0, self._BOT0
        # structure rule: the peduncle narrows into the fin. Over the run in front of the trailing edge (TAIL_TIP before the end)
        # the section's half-width comes in to HW_MIN (over the run's first TAIL_W_SHARE: a thin blade at the edge) and its
        # half-height to TAIL_END_H of the traced, smooth blends (_closing). The run is the shortest (never under TAIL_RUN_MIN)
        # whose area steps stay under TAIL_STEP_FIT x TAIL_STEP of the window's first section per TAIL_SLICE and whose outlines
        # fall no steeper than TAIL_SLOPE: a wide stalk (damsel, snapper) closes from further forward
        _xt = _xe - TAIL_TIP
        def _ease(t):
            t = np.clip(t, 0, 1); return t * t * (3 - 2 * t)
        def _even(t):   # an even taper with soft ends (TAIL_W_SOFT): the flank turns toward the fin a little everywhere, not in one band
            t = np.clip(t, 0, 1); k = TAIL_W_SOFT; m = 1 / (1 - k)
            return np.where(t < k, m * t * t / (2 * k), np.where(t > 1 - k, 1 - m * (1 - t) ** 2 / (2 * k), m * (t - k / 2)))
        def _closing(L, rnd=False):
            # a blend from the traced value to the end value, smooth at both ends: at a share s of the run the trace weighs 1 - s,
            # so what the trace does in the run's last slices (a top view cut where the fin starts, a side view flaring into the
            # fin's base) fades out with the trace itself, and the trailing edge meets the fin's plane flat (a sheath, no chisel)
            hh_end = TAIL_END_H * 0.5 * float(_t1(_xt) - _b1(_xt)); x0 = _xt - L      # the run: x0 .. the trailing edge
            lobe = lambda x: np.sqrt(1 - (TAIL_LOBE[1] * np.clip((np.asarray(x, float) - _xt) / TAIL_LOBE[0] + 1, 0, 1)) ** 2) if rnd else 1.0
            def fw(x):
                s_ = _even((np.asarray(x, float) - x0) / (TAIL_W_SHARE * L)); h = np.maximum(_hwt(x), HW_MIN); return ((1 - s_) * h + s_ * HW_MIN) / h
            def fh(x):
                s_ = _ease((np.asarray(x, float) - x0) / L); h = np.maximum(0.5 * (_t1(x) - _b1(x)), 1e-6); return ((1 - s_) * h + s_ * hh_end) / h * lobe(x)
            return fw, fh
        def _worst(L):
            xs = np.arange(_xt, _xt - TAIL_RUN_MIN - TAIL_SLICE / 2, -TAIL_SLICE)[::-1]; fw, fh = _closing(L)      # the critique's window: the last TAIL_RUN_MIN
            A = np.maximum(_hwt(xs) * fw(xs), HW_MIN) * np.maximum(_t1(xs) - _b1(xs), 1e-6) * fh(xs)
            xf = np.linspace(_xt - max(TAIL_RUN_MIN, L), _xt, 600); hw = _hwt(xf) * fw(xf); c = 0.5 * (_t1(xf) + _b1(xf)); hh = 0.5 * (_t1(xf) - _b1(xf)) * fh(xf)
            # (the slope over the whole run and blade, the steps over the critique's window)
            dx = xf[1] - xf[0]; sl = max(np.max(np.abs(np.diff(c + hh))), np.max(np.abs(np.diff(c - hh)))) / dx
            return max(float(np.max(np.abs(np.diff(A)))) / float(A[0]) / (TAIL_STEP_FIT * TAIL_STEP), sl / TAIL_SLOPE, float(np.max(np.abs(np.diff(hw)))) / dx / TAIL_W_SLOPE)
        _Ls = np.arange(TAIL_RUN_MIN, TAIL_RUN_MAX + 1e-9, TAIL_SLICE); _ws = [_worst(L_) for L_ in _Ls]
        _ok = [L_ for L_, w_ in zip(_Ls, _ws) if w_ <= 1.0]
        _Lr = float(_ok[0]) if _ok else float(_Ls[int(np.argmin(_ws))])     # the shortest run that meets both, else the best one
        self.tail_close = _Lr + TAIL_TIP; self.tail_run = _Lr; self.tail_step = round(_worst(_Lr), 3)     # (_Lr: _L is the nose cap's, read late by _cap)
        _fw, _fh = _closing(_Lr, True); self.lobe = lambda x: np.where(np.asarray(x, float) > _xt - TAIL_LOBE[0], np.sqrt(1 - (TAIL_LOBE[1] * np.clip((np.asarray(x, float) - _xt) / TAIL_LOBE[0] + 1, 0, 1)) ** 2), 1.0)      # (what the rounded edge leaves of the stalk's height: where the skin runs on onto the tail, cage/fin_foot.py, there is no such edge)
        self.HW = lambda x: np.maximum(_hwt(x) * _fw(x), HW_MIN)
        self.tail_round = 0.0
        def _closed(own, sgn, x0=_xt - _Lr):
            def f(x):       # the outline itself in front of the run (the trunk's outlines are called often: P9)
                x = np.asarray(x, float); y = np.array(own(x), float); m = x > x0
                if not m.any(): return y if x.ndim else y[()]
                xm = x[m] if x.ndim else x; t, b = _t1(xm), _b1(xm); r = 0.5 * (t + b) + sgn * 0.5 * (t - b) * _fh(xm)
                if x.ndim: y[m] = r; return y
                return np.float64(r)
            return f
        self._TOP0, self._BOT0 = _closed(_t1, 1.0), _closed(_b1, -1.0)
        self.SECT = self._sections(O.get('sections'))
        self.EY = EY = rec['eye']; self.CV = CV = rec['cover']; self.MO = MO = rec['mouth']
        # structure rule: the jaws enclose the mouth. A traced outline can leave the mouth line in the open (an upper lip
        # that overhangs, a notch where the lips part: the outline is one height per x), and lips laid on a seam outside the
        # loft fell on the midline, a mouth with no width. Each jaw is at least JAW_MIN thick at the seam.
        _ml = np.array(MO['line'], float); self._seam = _ml[np.argsort(_ml[:, 0])]
        self.ex, self.eyy, self.er = EY['x'], EY['y'], EY['d'] / 2
        # structure rule: the orbit shapes the head profile. Where the record's eye (plus a skin margin for the eye loops)
        # rises above the dorsal outline, the outline is lifted over it (ceiling frame: the alfonsino eye bulges the profile).
        self._CLR = 0.15 * EY['d'] / 2
        _xs = np.linspace(0, self.XEND, 2000); self._swell = None; _l = self._top_orbit(_xs) - self._TOP0(_xs)
        self.ORBIT_LIFT = float(np.max(_l)); self._swell = (float(_xs[int(np.argmax(_l))]), self.ORBIT_LIFT) if self.ORBIT_LIFT > 1e-5 else None
        _xm = np.linspace(0, self._seam[-1, 0], 60)
        self.JAW_LIFT = float(max(np.max(self.TOP(_xm) - np.maximum(self._top_orbit(_xm), _top(_xm))), np.max(np.minimum(self._BOT0(_xm), _bot(_xm)) - self.BOT(_xm)), 0.0))    # past the record's own outline (the round front lies inside it)
        self._jaw = self._jaw_profile(rec)
        self._crown = self._jp = None; self._crown = self._crown_table(rec); self._jp = self._jaw_plan(rec)
        self._orb = self._brow = None; self.ORBIT = self._orbit(); self._brow = self._brow_table()
        self.rear, self.preop = smooth_curve(CV['rear']), smooth_curve(CV['preop'])
        self.ring_x = float(np.mean([p[0] for p in smooth_curve(CV['edge_all'])]))      # where the slit's ring goes (see record.py)
        self.ml = np.array(MO['line'])
        self.LIPS = self._lips(rec)
        self.preop = self._on_cheek(self.preop)
        self.PLATES = self._plates(rec)
        self.HORNS = horns.read(rec)

    # ---- level 1: bone plates. Structure rule: a bone under the skin shapes the skin as ONE surface. Each plate is a patch
    # of the skin with an outline whose stretches are either FREE (the bone's margin shows: gill cover rear edge and
    # membrane edge, preopercle margin, the maxilla's lower edge) or BURIED (the bone runs on under its neighbours, or the
    # outline is only where the record stops describing it). Its thickness over the bare body is a field on the skin:
    #   with a free margin:  step x bevel(distance to the free margin) x share(buried -> free)
    #   with none (lower jaw rami):  step x a round ridge between its two lines
    # so it is 0 on every outline (no wall anywhere), full only just inside a free margin, and the solid is
    # body - thickness: no stacked unions. Before (up to export r6) each plate was a slab cut off square at its outline and
    # joined with a 0.06 % SL smooth union, in two projections: side-view plates had a wall round all four sides
    # (embossed rectangles; opercle, preopercle, maxilla and membrane stacked on each other), and plates drawn from below
    # were tested in the bottom view on skin that is edge-on to it under the jaw (the lower jaw's outer line: scallops).
    # Walls 0.06 % SL wide came out of the 0.2 % SL dense form as staircases (saw-tooth edges in the normal map, r6).
    # Outlines live in (x, theta) on the skin, where a side-view line and a from-below line are both well placed, and
    # distances are measured along the skin (between the points' feet on the loft).
    def th_side(self, x, y):
        """theta of the left-flank skin point seen at (x, y) in the side view; y is held inside the outline."""
        x = np.clip(np.atleast_1d(np.asarray(x, float)), 0, self.XEND); c, a, _ = self.sec(x); y = np.clip(y, c - a, c + a)
        lo, hi = np.zeros(len(x)), np.full(len(x), np.pi)
        for _ in range(20):      # to 3e-6 rad
            m = 0.5 * (lo + hi); up = self.loft_point(x, m)[:, 1] > y; lo, hi = np.where(up, m, lo), np.where(up, hi, m)
        return 0.5 * (lo + hi)

    def th_below(self, x, z):
        """theta on the underside where the loft is as wide as z, seen from below."""
        x = np.clip(np.atleast_1d(np.asarray(x, float)), 0, self.XEND); lo, hi = np.full(len(x), np.pi / 2), np.full(len(x), np.pi)
        for _ in range(20):      # to 3e-6 rad
            m = 0.5 * (lo + hi); out = self.loft_point(x, m)[:, 2] > z; lo, hi = np.where(out, m, lo), np.where(out, hi, m)
        return 0.5 * (lo + hi)

    def cheek_th(self, x):
        """theta where the cheek turns under the throat at x (PREOP_CLEAR)."""
        x = np.clip(np.atleast_1d(np.asarray(x, float)), 0, self.XEND); return self.th_below(x, self.HW(x) * np.sin(np.radians(PREOP_CLEAR)))

    def _on_cheek(self, line):
        """the preopercle's margin (side view, from the top down and forward), ended where it runs in under the throat."""
        L = np.asarray(line, float); up = L[0, 1] < L[-1, 1]; L = L[::-1] if up else L; over = self.cheek_th(L[:, 0]) - self.th_side(L[:, 0], L[:, 1])
        k = np.nonzero(over < 0)[0]; k = k[k > 1]
        if not len(k): return line
        k = int(k[0]); t = over[k - 1] / max(over[k - 1] - over[k], 1e-9); L = np.r_[L[:k], [L[k - 1] + (L[k] - L[k - 1]) * t]]; return L[::-1] if up else L

    def vedge_th(self, x):
        """theta of the gill V's free edge at x: where the loft is as wide as the edge seen from below, and never nearer
        the ventral midline than the isthmus leaves room for. The cage cuts the slit's ventral leg on the same line."""
        x = np.atleast_1d(np.asarray(x, float)); th = self.th_below(x, self.vedge_z(x))
        return np.minimum(th, self.isthmus_th(np.clip(x, 0, self.XEND)))

    def _plates(self, rec):
        """the plates: dicts name, step (SL), poly (outline in (x, theta)), free / buried (lists of polylines on the loft, 3D),
        bevel (width of the free margin's rise) or ridge (half-width of a plate with no free margin), source.
        Sets self.vedge (the gill V's free edge; None: no V) and self.vunder (the side-view line the membrane stays under)."""
        CV, MO = self.CV, self.MO; xj, yj = rec['jaw_joint']; step = CV['step']; out = []
        side = lambda pts: np.c_[np.clip([p[0] for p in pts], 0, self.XEND), self.th_side([p[0] for p in pts], np.array([p[1] for p in pts]))]

        def plate(name, t0, free, buried, source, ridge=None, under=(), tuck=0.0, limb=None, flesh=False):
            """free, buried: lists of (x, theta) polylines that together close the outline, given in order round it. under: buried
            stretches that run on under another plate's free margin (offset one bevel under it); tuck: the share of this plate's
            step kept at that margin. flesh: a swelling of the scaled skin, not bone (the pectoral's fleshy base): the coat keeps its
            scales and its sheen over it (maps.py)."""
            runs = sorted([(k, 0, np.asarray(a, float)) for k, a in free] + [(k, 1, np.asarray(a, float)) for k, a in buried]
                          + [(k, 2, np.asarray(a, float)) for k, a in under], key=lambda r: r[0])
            poly = np.concatenate([r[2] for r in runs]); P3 = lambda a: self.loft_point(a[:, 0], a[:, 1])
            runs = [(k, b, np.r_[runs[i - 1][2][-1:], a]) for i, (k, b, a) in enumerate(runs)]     # each stretch starts where the one before it ended: no gap in the outline

            def fine(a):       # an outline edge is straight in (x, theta); its chord through the body is not on the skin, so long edges are cut up
                n = np.maximum(1, np.ceil(np.linalg.norm(np.diff(P3(a), axis=0), axis=1) / PLATE_CHAMFER)).astype(int)
                return np.concatenate([a[i] + (a[i + 1] - a[i]) * np.arange(k)[:, None] / k for i, k in enumerate(n)] + [a[-1:]])
            runs = [(k, b, fine(a)) for k, b, a in runs]
            if len(poly) < 3 or np.ptp(poly[:, 0]) < 0.01: return
            if ridge is not None: t0 = min(t0, ridge * PLATE_SLOPE / 1.5)        # a narrow ridge is a low one: its flanks keep to the same slope
            out.append(dict(name=name, step=float(t0), poly=poly, free=[P3(r[2]) for r in runs if r[1] == 0], buried=[P3(r[2]) for r in runs if r[1] == 1],
                            under=[P3(r[2]) for r in runs if r[1] == 2], tuck=float(tuck),
                            bevel=max(PLATE_CHAMFER, 1.5 * t0 / PLATE_SLOPE), ridge=ridge, source=source, limb=limb, flesh=bool(flesh)))

        # gill V: from the cover's lower corner the free edge runs straight (seen from below) to the isthmus at the apex.
        # A cover whose corner stays above the membrane's top ray has no free membrane: a side slit only (puffers).
        self.vedge = None; self.vunder = None
        xc, yc = self.rear[-1]; zc = float(self.z_on(xc, yc)); xa = CV.get('apex_x'); xa = xj if xa is None else xa
        # the fan's angles are taken round the section scaled to its half-width: |z| = half-width x cos(angle)
        if zc <= float(self.HW(xc)) * np.cos(np.radians(CV.get('membrane_top_deg', 25))) and xa < xc - 0.03:
            # (the isthmus' width is an estimate, the edge is measured: where the edge has already come in closer to the midline, as a sweeper's, it runs straight on from there)
            za = min(max(float(self.HW(xa)) * np.sin(np.radians(CV.get('isthmus_deg', 20))), self.isthmus_z(xa)), zc)
            self.vedge = dict(xa=xa, za=za, xc=xc, zc=zc, fa=za / float(self.HW(xa)), fc=zc / float(self.HW(xc)))
            px, py = self.preop[low_end(self.preop)]          # under the opercle's lower side
            self.vunder = [[float(min(px, xc - 1e-3)), float(py)], [float(xc), float(yc)]]
        # gill cover: opercle, subopercle and (with a V) the branchiostegal membrane are one cover with one free margin, from
        # the top of the rear edge round the lower corner to the isthmus; it is buried along the preopercle margin, at its
        # top, and under the head along the line from the preopercle's front to the apex
        pre_line = notched(self.preop, CV.get('preop_notch'), (self.ex, self.eyy)); rear, pre = side(self.rear), side(pre_line)
        # the cover runs on under the preopercle: its outline there is the preopercle's margin moved one bevel in under it (in the
        # side view, towards the eye), and it keeps PLATE_TUCK of the preopercle's step at the margin itself
        bev = max(PLATE_CHAMFER, 1.5 * step / PLATE_SLOPE); pp = np.array(pre_line, float); tg = np.gradient(pp, axis=0)
        nn = np.c_[-tg[:, 1], tg[:, 0]] / (np.linalg.norm(tg, axis=1, keepdims=True) + 1e-12)
        nn *= np.sign(((np.array([self.ex, self.eyy]) - pp) * nn).sum(1, keepdims=True) + 1e-12)
        pre_u = side(pp + bev * nn); show = float(np.clip((CV.get('show') or (1.0, 1.0))[1], 0, 1)); tuck = min(1.0, PLATE_TUCK * PREOP_STEP) * show          # the preopercle's step is PREOP_STEP of the cover's
        if self.vedge is not None:
            xv = np.linspace(xc, xa, 16)[1:]; V = np.c_[xv, self.vedge_th(xv)]; k0 = low_end(pre_line)
            under = lambda x: np.minimum(np.interp(x, *zip(*self.vunder)), self.sec(np.clip(x, 0, self.XEND))[0])
            xu = np.linspace(xa, self.vunder[0][0], 8); U = np.c_[xu, np.minimum(self.th_side(xu, under(xu)), V[-1, 1])]
            plate('gill cover', step, [(0, rear), (1, V)], [(2, U), (4, rear[:1])],
                  'opercle to branchiostegal membrane, one cover: free margin = record cover.rear, then cover corner to the isthmus at the interopercle front '
                  '(angles from branchiostegals th0, dth, n); runs on under cover.preop (PLATE_TUCK); step cover.step', under=[(3, pre_u[:k0 + 1][::-1])], tuck=tuck)
        else:
            plate('gill cover', step, [(0, rear)], [(2, rear[:1])],
                  'opercle: free margin = record cover.rear; runs on under cover.preop (PLATE_TUCK); step cover.step', under=[(1, pre_u[::-1])], tuck=tuck)
        if out and out[-1]['name'] == 'gill cover': out[-1]['show'] = float(np.clip((CV.get('show') or (1.0, 1.0))[0], 0, 1))      # (... and the cover's own: on a clownfish swimming free hardly a line runs down its white band, 26 Dec)
        strip = side([[p[0] - PLATE_STRIP, p[1]] for p in self.preop])
        plate('preopercle', step * PREOP_STEP * max(show, 0.04), [(0, pre)], [(1, np.r_[strip[::-1], pre[:1]])], 'preopercle bone: free margin = record cover.preop, a strip in front of it (a level limb behind a PREOP_LIMB rise); it stands on the gill cover under its margin', limb=PREOP_LIMB)
        if out and out[-1]['name'] == 'preopercle': out[-1]['show'] = show      # (record skeleton.gills.show: a triggerfish's or an idol's lies hidden under a thick skin; its low limb ran along the cheek as a second mouth, 25 Dec)
        if out and out[-1]['name'] == 'preopercle' and out[0]['name'] == 'gill cover':
            # bone on bone: the preopercle's step is over the cover under its margin, not over the bare body. Its thickness is
            # step + what the cover has at the nearest stretch of the margin (stand: the cover's thickness along the margin; plates),
            # and its bevel is as wide as that whole rise needs (PLATE_SLOPE)
            p_ = out[-1]; M_ = np.concatenate(p_['free']); M_ = M_[:: max(1, len(M_) // 48)]
            x_ = np.clip(M_[:, 0], 0, self.XEND); th_ = self.theta_of(x_, M_[:, 1], np.abs(M_[:, 2]))
            p_['stand'] = (M_, self._plate_t(out[0], x_, th_, M_)); p_['bevel'] = max(p_['bevel'], 1.5 * (p_['step'] + float(p_['stand'][1].max())) / PLATE_SLOPE)
        ml = self._seam; mh = MO['maxilla_h']; lo_y = np.full(len(ml), 0.002); mx_src = 'maxilla bone: record mouth.line + mouth.maxilla_h; free along its lower edge and rear end'
        if self.LIPS is not None:
            # with lips the maxilla lies above the upper lip: its free lower edge is the far side of the fold behind the lip (the
            # premaxilla is the lip, the maxilla the plate over it), and it stands at least three bevels tall above that edge and
            # under the orbit's ring. (With its edge on the mouth line, as before the lips, lip and plate stood on each other.)
            hu, _ = self.LIPS['up']; t_ = np.r_[0, np.cumsum(np.linalg.norm(np.diff(ml, axis=0), axis=1))]; t_ = t_ / max(t_[-1], 1e-9)
            lo_y = hu[0] + (hu[1] - hu[0]) * t_ + LIP_FOLD_W; bv = max(PLATE_CHAMFER, 1.5 * step * 0.6 / PLATE_SLOPE)
            # (raised, not lowered: the record's own height stands. Held under the orbit's ring too, a maxilla that the record runs up
            # past the eye left the skin in front of the eye 0.3 % SL lower and the eye's rim 1.5 deg further off its aim: barracuda, EA2)
            top = np.minimum(ml[:, 1] + np.maximum(mh, lo_y + 3 * bv), np.where(np.abs(ml[:, 0] - self.ex) < 1.6 * self.er, self.eyy - 1.6 * self.er, 9.0))
            top = np.maximum(top, ml[:, 1] + mh)
            mh = np.maximum(top - ml[:, 1], lo_y + 1e-3); mx_src = 'maxilla bone: record mouth.line + mouth.maxilla_h, above the upper lip (record lips.thick.up); free along its lower edge and rear end'
        lower, upper = side(ml + np.c_[np.full(len(ml), 0.004), lo_y]), side(ml + np.c_[np.zeros(len(ml)), np.broadcast_to(mh, (len(ml),))])
        # the maxilla's rear end: the bone runs on behind the mouth corner as a blade over the lower jaw's side, to the end of the
        # record's maxilla line (jaw.maxilla, the line pose.maxilla_swing turns), free along its lower edge and its end. Ended on
        # the corner, no plate edge showed over the lower jaw behind it, and the corner the rig swings had no bone over it (export
        # PR #277's Godot read, 5 Dec; PRIOR_WORK: "still in the bake only: maxilla rear end")
        mx = rec.get('maxilla'); tail_l = tail_u = np.zeros((0, 2))
        if mx and len(mx.get('line', [])) >= 2:
            xr = float(ml[-1, 0]); xe, ye = (float(c) for c in mx['line'][-1]); xe = min(xe, xj - MAXILLA_JOINT)
            if xe > xr + MAXILLA_TAIL_MIN:
                mh_ = np.broadcast_to(mh, (len(ml),)); lo_ = np.broadcast_to(lo_y, (len(ml),)); bv = max(PLATE_CHAMFER, 1.5 * step * MAXILLA_STEP / PLATE_SLOPE)
                he = max(MAXILLA_END_H * float(np.mean(mh_)), 3 * bv); s_ = np.linspace(0, 1, 7)[1:]; xs = xr + (xe - xr) * s_
                ylo = (ml[-1, 1] + lo_[-1]) * (1 - s_) + (ye - 0.5 * he) * s_; yup = (ml[-1, 1] + mh_[-1]) * (1 - s_) + (ye + 0.5 * he) * s_
                yup = np.minimum(np.maximum(yup, ylo + 3 * bv), np.where(np.abs(xs - self.ex) < 1.6 * self.er, self.eyy - 1.6 * self.er, 9.0))
                # held under the orbit's ring the blade's lower edge gives way, not the blade: (dropped where the ring left it less
                # than 2 bevels tall, a low-eyed damsel lost the whole rear end, MX2 0.4 of 4.0 % SL)
                ylo = np.minimum(ylo, yup - 3 * bv); ok = yup > ylo + 2 * bv
                if ok.all():
                    tail_l, tail_u = side(np.c_[xs + 0.004, ylo]), side(np.c_[xs, yup])
                    mx_src += '; runs on behind the corner to the end of record jaw.maxilla (a blade MAXILLA_END_H of its height at its end)'
        lo_all = np.r_[lower, tail_l]; up_all = np.r_[upper, tail_u]
        plate('maxilla', step * MAXILLA_STEP * MO.get('maxilla_show', 1.0), [(0, np.r_[lo_all, up_all[-1:]])], [(1, np.r_[up_all[::-1], lo_all[:1]])], mx_src)
        # lower jaw: each ramus lies between the dentary line (outer, seen from the side) and the mandible's lower edge
        # (inner, seen from below); the two meet at the chin, so from below they read as a V with the throat skin between
        JW = rec.get('jaw') or {}; dn, lo = JW.get('dentary'), JW.get('low'); tip = self.ml[np.argmin(self.ml[:, 0])]
        on = lambda x, y: 0.92 * float(self.z_on(x, y))
        if not dn: dn = [[x, y, on(x, y)] for x, y in zip(np.linspace(tip[0] + 0.001, xj, 5), np.linspace(tip[1] - 0.004, yj, 5))]
        dn = sorted(dn, key=lambda p: p[0])
        if xj > dn[-1][0] + 1e-4: dn = dn + [[xj, yj, max(on(xj, yj), dn[-1][2])]]          # the ramus ends at the jaw joint
        if not lo: lo = [[p[0], 0, 0.5 * p[2] * k / (len(dn) - 1)] for k, p in enumerate(dn)]
        lo = sorted(lo, key=lambda p: p[0]); d_, l_ = np.array(dn, float), np.array(lo, float)
        if PLATE_MANDIBLE > 0 and len(dn) >= 2 and dn[-1][0] - dn[0][0] > 0.01:
            # the ramus keeps under the lips (two lip thicknesses below the mouth line), or the first loops round the mouth cross
            lip = lambda x: np.interp(x, self.ml[:, 0], self.ml[:, 1] - 0.006, right=1e9)
            xs = np.linspace(d_[0, 0], d_[-1, 0], 16); up = np.c_[xs, self.th_side(xs, np.minimum(np.interp(xs, d_[:, 0], d_[:, 1]), lip(xs)))]
            xl = np.linspace(l_[0, 0], l_[-1, 0], 16); low = np.c_[xl, np.maximum(self.th_below(xl, np.interp(xl, l_[:, 0], l_[:, 2])), np.interp(xl, xs, up[:, 1]))]
            half = 0.5 * np.linalg.norm(self.loft_point(up[:, 0], up[:, 1]) - self.loft_point(low[:, 0], low[:, 1]), axis=1)
            ridge = max(float(np.median(half)), PLATE_CHAMFER)
            # bone runs on under bone: behind the joint the jaw's end lies under the cover's front (the angular under the
            # interopercle), so the ridge runs out one ridge-width behind the joint, under the membrane's own rise. Ended on
            # the joint, ridge and membrane both faded to nothing on one line: a dent across the throat with the jaw's end
            # standing in front of it as a ball, and a step in the throat's outline (export r7).
            if not getattr(self, '_jaw_ends_on_joint', False):
                xo = np.minimum(xs[-1] + ridge * np.array([0.5, 1.0]), self.XEND); yo = min(float(d_[-1, 1]), float(lip(xs[-1])))
                up = np.r_[up, np.c_[xo, self.th_side(xo, np.full(2, yo))]]
                low = np.r_[low, np.c_[xo, np.maximum(self.th_below(xo, np.full(2, l_[-1, 2])), up[-2:, 1])]]
            plate('mandible', step * PLATE_MANDIBLE, [], [(0, np.r_[up, low[::-1], up[:1]])], 'lower jaw rami: record jaw.dentary + jaw.mandibleLow (to the jaw joint, running out one ridge-width behind it), a round ridge between the two lines',
                  ridge=ridge)
        # the pectoral fin's fleshy base (critic loop round 2; HP-FINBASE-1, port of the parked mound plans/fish_restart/r7fins/parked/):
        # the rays root in the radials and their muscles under the shoulder girdle's skin, a lobe of the body, not of the fin sheet
        # (a lobe on the sheet was refused by PF4, 4 Dec). It fills the wedge under the fin's base: from nothing in front of the
        # root line it rises across it to its step at the end of the base band, where the fin leaves it, and falls there over a
        # free margin's bevel under the fin. The fin's root row lies inside it, and the rays come out of its rear slope. Parked
        # before as a round mound ahead of a fin that lay flat on the flank, it read as a lump in front of the fin
        self.LOBE = lobe = self.fin_lobe(rec)
        if lobe is not None:
            plate('pectoral base', lobe['step'], [], [(0, side(np.r_[lobe['front'], lobe['rear'][1:]]))],
                  f"fleshy base of the pectoral fin: record skeleton.pectoral {lobe['source']}; {lobe['step'] * 100:.2f} % SL high under the fin's base band, "
                  f"from {lobe['fore'] * 100:.1f} % SL in front of the root line to {lobe['over'] * 100:.1f} % SL behind it, a round rise {lobe['ridge'] * 100:.1f} % SL wide "
                  "(DEFAULTS LOBE_OVER, LOBE_FRONT, LOBE_BASE, LOBE_FALL; step = what the fin rises over its base at its rest angle, fins.PAIR_REST_OUT)",
                  ridge=lobe['ridge'], flesh=True)
        return out

    def fin_lobe(self, rec):
        """the pectoral fin's fleshy base in the side view: dict front (top end of the root row round its front to the bottom end),
        rear (bottom end round the rear to the top: the fin's own base band, LOBE_FALL further along each ray), step, fore / over
        (how far it reaches in front of the root row and along the rays behind it), ridge, source. The footprint is the fin's own:
        the builder's flat sheet (fins.ray_grid and fins.insertion on the record's outline, folded as fins.paired_sheet folds it),
        so the lobe lies under the base band wherever the rays leave it (an outline drawn round the root line alone missed the
        rays that leave the base upward: the grouper's leading rays stood 0.37 % SL off the skin). None: no pectoral fin, or the
        planted fault 'nolobe'."""
        F = rec.get('fins') or {}; f = F.get('pectoral')
        if not f or not f.get('edge') or not f.get('base_line') or F.get('fault') == 'nolobe': return None
        from .fins import PAIR_REST_OUT, PAIR_HUG, rest_offset, flat_fan   # (fins reads the form)
        bw = f.get('base_w', LOBE_BASE)
        G = flat_fan(f)['G'][..., :2]       # the builder's own flat sheet: the ray fan on its bowed row of heads (critic loop round 5)
        reach = float(np.linalg.norm(G - G[0, :1], axis=-1).max()); band = bw * reach; R0 = G[0]
        if np.linalg.norm(R0[-1] - R0[0]) < 1e-4: return None
        # the fin's rest angle as the builder sets it (fins.paired_sheet: the record's out clamped, lowered until the exit stands no
        # further off than the tip will; the front-view width rule, which needs the draped fin, is left to the builder)
        open_ = float(f.get('open') or 0.0); most, slope = LOBE_OPEN if open_ else (LOBE_MAX, LOBE_SLOPE)
        out_ = open_ or float(np.clip(float(f.get('out', 30.0)), *PAIR_REST_OUT))
        while not open_ and out_ > PAIR_REST_OUT[0] and rest_offset(np.zeros(1), reach, band, np.radians(out_), bw)[1] > PAIR_HUG: out_ -= 1.0
        rise = 0.5 * np.sin(np.radians(out_))                         # the fin's rise over its base at its rest angle
        step = float(np.clip(LOBE_FULL * rise * band, LOBE_MIN, most)); ridge = max(LOBE_FALL * band, 1.5 * step / slope); over = band + LOBE_FALL * band
        # rear: along each ray (grid column) `over` from its root; the ends turn round past the root's two ends
        rear = []
        for j in range(G.shape[1]):
            s_ = np.r_[0, np.cumsum(np.linalg.norm(np.diff(G[:, j], axis=0), axis=1))]; d = min(over, 0.6 * s_[-1])
            rear.append([np.interp(d, s_, G[:, j, 0]), np.interp(d, s_, G[:, j, 1])])
        rear = np.array(rear); cr = (R0[-1] - R0[0]) / np.linalg.norm(R0[-1] - R0[0]); n_ = np.array([-cr[1], cr[0]]); n_ = n_ if (rear.mean(0) - R0.mean(0)) @ n_ > 0 else -n_
        fore = LOBE_FRONT * 0.5 * float(np.linalg.norm(R0[-1] - R0[0])); ext = LOBE_OVER * 0.5 * float(np.linalg.norm(R0[-1] - R0[0]))
        front = np.r_[[R0[0] - ext * cr], R0 - fore * n_, [R0[-1] + ext * cr]]
        rear = np.r_[rear[::-1]]
        # the round rise lies outside the footprint: the outline is the footprint grown by the rise's width (vertex normals), so the
        # lobe stands whole under the leading and last rays too (drawn on the footprint, those rays lay on its outline: 0 high)
        P_ = np.r_[front, rear]; nf = len(front); sgn = np.sign(np.sum(P_[:, 0] * np.roll(P_[:, 1], -1) - np.roll(P_[:, 0], -1) * P_[:, 1]))
        tn = np.roll(P_, -1, 0) - np.roll(P_, 1, 0); nv = np.c_[tn[:, 1], -tn[:, 0]] * sgn; nv /= np.linalg.norm(nv, axis=1, keepdims=True) + 1e-12
        P_ = P_ + ridge * nv
        # ... and it starts behind the gill opening: the fin hangs on the shoulder girdle, which the cover closes on, so where the
        # lobe reaches in front of the cover's free margin it lies UNDER the cover. Raised through it, the lobe was pressed into the
        # flap itself, a round tongue on the cover's edge that swung out with it (trevally, 22 Dec)
        if F.get('fault') != 'lobe_on_cover':
            rl = np.array(rec['cover']['rear'], float); rl = rl[:int(np.argmin(rl[:, 1])) + 1][::-1]; in_ = (P_[:, 1] >= rl[0, 1]) & (P_[:, 1] <= rl[-1, 1])
            P_[:, 0] = np.where(in_, np.maximum(P_[:, 0], np.interp(P_[:, 1], rl[:, 1], rl[:, 0]) + LOBE_CLEAR), P_[:, 0])
        front, rear = P_[:nf], P_[nf:]
        return dict(front=front, rear=rear, step=step, over=over, ridge=ridge, fore=fore, root=np.array([R0[0], R0[-1]]),
                    source='base_line (traced)' if not f.get('synth') else 'base + span (outline drawn from them)')

    def isthmus_th(self, x, room=0.012):
        """the angle nearest the ventral midline that still leaves `room` (SL) of skin to it: on a keeled belly a small |z|
        lies almost on the keel, and the two openings would meet. x: one station or an array of them."""
        xs = np.atleast_1d(np.asarray(x, float)); mid = self.loft_point(xs, np.full(len(xs), np.pi))
        lo, hi = np.full(len(xs), np.pi / 2), np.full(len(xs), np.pi); room = np.minimum(room, 0.5 * self.HW(xs))
        for _ in range(30):
            m = 0.5 * (lo + hi); far = np.linalg.norm(self.loft_point(xs, m) - mid, axis=1) > room; lo, hi = np.where(far, m, lo), np.where(far, hi, m)
        return lo if np.ndim(x) else float(lo[0])

    def isthmus_z(self, x):
        return float(self.loft_point(np.array(x), np.array(self.isthmus_th(x)))[2])

    def vedge_z(self, x):
        """|z| of the gill V's free edge at x, seen from below: a share of the head's half-width that falls evenly from the
        corner to the isthmus. On an evenly tapering head that is a straight V; a straight line in z left the body where a
        tube snout necks in (trumpetfish)."""
        e = self.vedge; s_ = np.clip((np.asarray(x, float) - e['xa']) / (e['xc'] - e['xa']), 0, 1.2)
        return self.HW(np.clip(x, 0, self.XEND)) * (e['fa'] + (e['fc'] - e['fa']) * s_)

    # ---- level 0: the loft
    def _top_orbit(self, x):
        """the dorsal outline lifted over the orbit. Where the eye's circle (plus its skin margin) stands above the record
        outline, the outline clears it, and the lift ends as a swell ORBIT_SWELL times as long as the eye's radius + margin,
        as high as the circle stands out and no higher. An eye under the outline lifts nothing. Toward the snout the swell
        runs no further than the rictus where the mouth lies under the eye (porcupinefish, blenny: an eye that reaches the
        snout; a swell over the lips thickened the upper jaw into the mouth cavity)."""
        E = self.EY; x = np.asarray(x, float); t0 = self._TOP0(x); rr = E["d"] / 2 + self._CLR; dx = x - E['x']
        bump = E['y'] + rr * np.sqrt(np.clip(1 - (dx / rr) ** 2, 0, 1)) - (np.abs(dx) >= rr) * 1.0
        lift = smax(t0, bump, 0.004) - t0
        if self._swell is None: return t0 + lift
        xp, L = self._swell; d2 = x - xp
        w = np.where(d2 < 0, np.clip(xp - self._seam[-1, 0], 0.25 * rr, rr * ORBIT_SWELL), rr * ORBIT_SWELL)
        bell = L * np.clip(1 - (d2 / w) ** 2, 0, 1) ** 2
        return t0 + smax(lift, bell, 0.2 * L)

    def _seam_y(self, x):
        """mouth line height at x, and whether x lies in the mouth (in front of the rictus)."""
        x = np.asarray(x, float); return np.interp(x, self._seam[:, 0], self._seam[:, 1]), x <= self._seam[-1, 0]

    def TOP(self, x):
        y, on = self._seam_y(x); return smax(self._top_orbit(x), np.where(on, y + JAW_MIN, -1.0), JAW_K)

    def BOT(self, x):
        y, on = self._seam_y(x); return -smax(-self._BOT0(x), np.where(on, JAW_MIN - y, -1.0), JAW_K)

    def stalk(self, top, x, half=False):
        """the tail stalk's upper or lower outline as it would run on without the rounded edge the skin ends in (TAIL_LOBE), level past the body's end; half: its half height."""
        x = np.minimum(np.asarray(x, float), self.XEND - TAIL_TIP); t, b = self.TOP(x), self.BOT(x); h = 0.5 * (t - b) / self.lobe(x); return h if half else 0.5 * (t + b) + np.where(top, h, -h)

    # ---- the cross-section. Without traced sections it is two half superellipses (record nUp above, nLo below the
    # section centre), widest at mid-height. A traced section (record outline.sections) is the photo's own shape: half-width
    # w (0..1 of the record half-width) at normalised height s (-1 ventral edge, +1 dorsal edge), so a keel, a flat flank or
    # a widest point above the middle come from the reference. Width stays the record hw; height stays top/bot (front and
    # top silhouette: SIL2).
    # The boundary is one smooth closed curve: the rows become knots of the polar radius rho(phi) (phi 0 = dorsal edge,
    # pi = ventral edge), are faired by at most SECT_FAIR_TOL, and a C2 spline runs through them with zero slope at both
    # edges, so the two sides meet on the midline without a crease. Straight lines from row to row made a crease at every
    # row (up to 19 deg on the trevally) and a wedge on the midline; the bake wrote them as stripes along the body and dark
    # rims on the back and belly (export r5). The table is looked up with its slope (cubic Hermite, C1). Between stations
    # the shape blends with a smooth step in x (C1: no kink at a station); before the first and after the last it holds.
    SECT_S, SECT_PHI = 513, 361          # DEFAULTS: samples down a traced section (w table) and round its polar boundary

    def _sections(self, S):
        if not S: return None
        S = sorted(S, key=lambda q: q['x']); ss = np.linspace(-1, 1, self.SECT_S); phi = np.linspace(0, np.pi, self.SECT_PHI)
        pd = np.linspace(0, np.pi, 4001); X, W, RHO, DRHO, moved = [], [], [], [], 0.0
        gap = np.r_[np.inf, np.diff([q['x'] for q in S]), np.inf]; run = np.maximum(gap[:-1], gap[1:]) <= SECT_RUN      # (_across: a run of sections is one body, already smooth; each faired by itself they no longer agree, ribs round the body)
        stiff = lambda t, r: CubicSpline(t, r, bc_type=((1, 0.0), (1, 0.0)))
        # a section of a run is read at many heights, close together as seen from the middle where a notch or a wall is (a cowfish's face over its
        # snout): there the stiff curve swung past its rows by up to the section's own size, in each section elsewhere: a ridge for every one, and
        # the more of them the closer they were read. A run's curve stays between its rows; mirrored over both edges, it still meets the midline square
        held = lambda t, r: PchipInterpolator(np.r_[-t[3:0:-1], t, 2 * np.pi - t[-2:-5:-1]], np.r_[r[3:0:-1], r, r[-2:-5:-1]])
        for q, in_run in zip(S, run):
            w = np.array(q['w'], float); w = w[np.argsort(w[:, 0])]; s_ = np.clip(w[:, 0], -1, 1); w_ = np.clip(w[:, 1], 0, None)
            w_ = w_ / max(w_.max(), 1e-9); on = (w_ > 1e-6) & (np.abs(s_) < 1)   # the rows at s = -1 and +1 are the edges themselves: the poles below
            ang, rad = np.arctan2(w_[on], s_[on]), np.hypot(w_[on], s_[on]); o = np.argsort(ang); ang, rad = ang[o], rad[o]
            keep = np.r_[True, np.diff(ang) > 1e-6] & (ang > 1e-6) & (ang < np.pi - 1e-6); ang, rad = ang[keep], rad[keep]
            ph = np.r_[0, ang, np.pi]; r0 = np.r_[1, rad, 1]                 # the section closes on the midline at both edges
            r1 = r0 if in_run else fair(ph, r0, SECT_FAIR_TOL, SECT_FAIR_LEN, hold=(0, -1)); moved = max(moved, float(np.abs(r1 - r0).max()))
            curve = held if in_run else stiff; r = curve(ph, r1)(pd)
            u, v = r * np.cos(pd), r * np.sin(pd); v = v / v.max()           # widest point = the record half-width
            a2 = np.arctan2(v, u); a2[0], a2[-1] = 0.0, np.pi; a2 = np.maximum.accumulate(a2); k2 = np.r_[True, np.diff(a2) > 1e-9]
            c2 = curve(a2[k2], np.hypot(u, v)[k2])
            o = np.argsort(u); X.append(q['x']); W.append(np.interp(ss, u[o], v[o])); RHO.append(c2(phi)); DRHO.append(c2(phi, 1))
            W[-1][0] = W[-1][-1] = 0.0
        self.SECT_FAIRED = moved
        return dict(x=np.array(X), s=ss, w=np.array(W), phi=phi, rho=np.array(RHO), drho=np.array(DRHO))

    def _station(self, x):
        """the two stations round x and the smooth-step weight of the second (0 at and before the first, 1 at the second)."""
        X = self.SECT['x']; k = np.clip(np.searchsorted(X, x) - 1, 0, len(X) - 1); k1 = np.minimum(k + 1, len(X) - 1)
        t = np.clip((x - X[k]) / np.maximum(X[k1] - X[k], 1e-9), 0, 1)
        return k, k1, t * t * (3 - 2 * t)

    def _across(self, at, x):
        """a table's value at x between its two stations (at(k): the value at station k). Stations far apart are single readings: a smooth step
        leads from one to the next. A run of stations no more than SECT_RUN apart is a body read all along (a boxfish's box: face, sides, end wall):
        a curve through them, each with the slope its two neighbours give it. By the smooth step such a run stood still at every station and hurried
        in between, terraces round the body in the relief whatever their spacing (boxfish, 28 Dec). No slope = the smooth step itself."""
        k, k1, t = self._station(x); y = (1 - t) * at(k) + t * at(k1); X = self.SECT['x']; g = np.diff(X)
        run = np.r_[False, np.maximum(g[:-1], g[1:]) <= SECT_RUN, False]
        if not run.any(): return y
        h = np.maximum(X[k1] - X[k], 1e-9); q = np.clip((x - X[k]) / h, 0, 1)

        def slope(j):
            j = np.clip(j, 1, len(X) - 2); a, b = X[j] - X[j - 1], X[j + 1] - X[j]; m = at(j); l, r = (m - at(j - 1)) / a, (at(j + 1) - m) / b; most = 3 * np.minimum(np.abs(l), np.abs(r))
            return np.clip((l * b + r * a) / (a + b), -most, most)      # (never past its neighbours: at a face that stands up square the curve swung through nothing, and the skin shot out to infinity)
        return y + h * q * (1 - q) * (np.where(run[k], (1 - q) * slope(k), 0) - np.where(run[k1], q * slope(k1), 0))

    def rnorm(self, x, u, v, n=None):
        """how far (u, v) = (dy / a, dz / b) lies out from the section centre, in units of the boundary (1 = on the skin)."""
        return self._rnorm0(x, u, v / self._tissue(x, u), n)

    def wnorm(self, x, s):
        """half-width (0..1 of the record half-width) of the section at normalised height s."""
        return self._wnorm0(x, s) * self._tissue(x, s)

    def _rnorm0(self, x, u, v, n=None):
        """rnorm of the bare loft (record sections only, no tissue round the eye)."""
        if self.SECT is None:
            n = np.where(u > 0, self.NUP(x), self.NLO(x)) if n is None else n
            return (np.abs(u) ** n + np.abs(v) ** n) ** (1 / n)
        S = self.SECT; x, u, v = np.broadcast_arrays(np.asarray(x, float), u, v); N = len(S['phi']); h = np.pi / (N - 1)
        ph = np.arctan2(np.abs(v), u) / h; i = np.clip(ph.astype(int), 0, N - 2); f = ph - i
        h00, h10, h01, h11 = (1 + 2 * f) * (1 - f) ** 2, f * (1 - f) ** 2, f * f * (3 - 2 * f), f * f * (f - 1)
        at = lambda k: h00 * S['rho'][k, i] + h10 * h * S['drho'][k, i] + h01 * S['rho'][k, i + 1] + h11 * h * S['drho'][k, i + 1]
        if len(S['x']) == 1: rb = at(np.zeros(i.shape, int))
        else: rb = self._across(at, x)
        return np.hypot(u, v) / np.maximum(rb, 1e-9)

    def _wnorm0(self, x, s):
        """wnorm of the bare loft."""
        if self.SECT is None:
            nn = np.where(s > 0, self.NUP(x), self.NLO(x))
            return np.maximum(1 - np.minimum(np.abs(s), 1) ** nn, 1e-6) ** (1 / nn)
        S = self.SECT; x, s = np.broadcast_arrays(np.asarray(x, float), s)
        q = (np.clip(s, -1, 1) + 1) / 2 * (len(S['s']) - 1); i = np.clip(q.astype(int), 0, len(S['s']) - 2); f = q - i
        # in the cell at each edge the boundary closes on the midline as a round (width ~ root of the depth under the edge), which
        # is how the polar table closes it; a straight line there was a tent, up to 20 x narrower than the polar boundary a hair
        # under the edge, and the swelling round a high eye, a factor on the width, made a lid of the difference
        end = (i == 0) | (i == len(S['s']) - 2)
        at = lambda k: np.where(end, np.sqrt(S['w'][k, i] ** 2 * (1 - f) + S['w'][k, i + 1] ** 2 * f), S['w'][k, i] * (1 - f) + S['w'][k, i + 1] * f)
        return np.maximum(self._across(at, x), 1e-6)

    def _wnorm0_c1(self, x, s):
        """_wnorm0 with a C1 run across the table's cells (Catmull-Rom on the squared width, so the cells at the edges still close
        as a root, as _wnorm0's do): the crown's factor is a ratio over the bare width, and the bare table's linear cells put a
        slope step in it at every knot (a 6 deg kink, FM1 10.8 deg on the grouper's crown; the root cells alone, 4 deg at the edge)."""
        if self.SECT is None: return self._wnorm0(x, s)
        S = self.SECT; x, s = np.broadcast_arrays(np.asarray(x, float), s); ns = len(S['s'])
        q = (np.clip(s, -1, 1) + 1) / 2 * (ns - 1); i = np.clip(q.astype(int), 0, ns - 2); f = q - i
        im, ip = np.clip(i - 1, 0, ns - 1), np.clip(i + 2, 0, ns - 1); W2 = S['w'] ** 2
        def at(k):
            p0, p1, p2, p3 = W2[k, im], W2[k, i], W2[k, i + 1], W2[k, ip]
            # at the table's ends the outer neighbour is the end knot mirrored (a straight run of w^2 there: the root's own shape)
            p0 = np.where(i == 0, 2 * p1 - p2, p0); p3 = np.where(i == ns - 2, 2 * p2 - p1, p3)
            return np.sqrt(np.maximum(0.5 * (2 * p1 + (p2 - p0) * f + (2 * p0 - 5 * p1 + 4 * p2 - p3) * f ** 2 + (3 * p1 - p0 - 3 * p2 + p3) * f ** 3), 0))
        return np.maximum(self._across(at, x), 1e-6)

    def sec(self, x):
        t, b, w = self.TOP(x), self.BOT(x), self.HW(x)
        return (t + b) / 2, (t - b) / 2, w

    def loft_point(self, x, th):
        """exact point of the record loft at body coords (x, theta)."""
        c, a, b = self.sec(x); dy, dz = np.cos(th), np.sin(th) / self._asp(x, a, b)
        rho = rho0 = 1 / self._rnorm0(x, dy / a, dz / b)
        fin = self._head_rays(x, dy, a, b, c, rho0)
        if self._orb is not None:
            # the swelling round the eye (and the head's turn) change the section's width by a factor that changes with height,
            # so the skin along a ray from the section centre is a root, looked for between the narrowest the turn may make
            # the section and the section's own limits (the outline's height, the half-width plus the bulge). Only sections
            # the swelling reaches are searched (PR #109 searched the whole head: form + cage took twice as long)
            x_, rho = np.broadcast_arrays(np.asarray(x, float), rho); rho = rho.copy()
            m = (np.abs(x_ - self.ex) < self._orb['far'] * self.er) & ~fin   # (the head's last pass, below, solves its own rays)
            if m.any():
                bc = lambda v: np.broadcast_to(v, x_.shape)[m]
                xm, u, v, cm, am, bm = x_[m], bc(dy / a), bc(dz / b), bc(c), bc(a), bc(b)
                lo = 0.9 * HOLD_K[0] * rho[m]; hi = np.minimum(1 / np.maximum(np.abs(u), 1e-9), (max(HOLD_K[1], 1) + (self._orb['past'] + self._orb.get('roll', 0.0)) / bm) / np.maximum(np.abs(v), 1e-9))
                hi = np.maximum(hi, lo)
                # and only rays that pass within the swelling's reach of the eye, between those two ends
                y0, y1 = cm + lo * u * am, cm + hi * u * am; gap = np.maximum(np.minimum(y0, y1) - self.eyy, self.eyy - np.maximum(y0, y1))
                k = np.hypot(xm - self.ex, np.maximum(gap, 0)) < self._orb['far'] * self.er
                if k.any():
                    xk, uk, vk, cab = xm[k], u[k], v[k], (cm[k], am[k], bm[k]); r_ = rho[m]
                    r_[k] = self._ray_root(lambda t: t * self._rnorm0(xk, uk, vk / self._tissue(xk, t * uk, cab)) - 1, lo[k], hi[k]); rho[m] = r_
        if self._jaw is not None:
            # under the mouth in front of the joint the lower jaw narrows the section by a factor that changes with height: the
            # skin along a downward ray is a root between the narrowest the jaw may make the section and the bare loft
            x_, rho = np.broadcast_arrays(np.asarray(x, float), rho); rho = rho.copy(); dyb = np.broadcast_to(dy, x_.shape)
            # (every ray that meets the mouth line's height before the bare loft: not only downward ones, the mouth line can
            # stand above the section's centre)
            lo0 = 0.9 * min(JAW_K_MIN, HOLD_K[0]) * np.broadcast_to(rho0, x_.shape); cb = np.broadcast_to(c, x_.shape)
            m = np.array(x_ < self._jaw['xe'] + JAW_RUN, ndmin=1).reshape(x_.shape) & ~fin
            if m.any():
                r0b = np.broadcast_to(rho0, x_.shape)
                m = m & ((cb + np.minimum(lo0 * dyb, r0b * dyb)) < self._jaw_lines(x_)[0])
            if m.any():       # (solved with the whole width factor, eye's included: the head's turn reaches under a low eye)
                bc = lambda v: np.broadcast_to(v, x_.shape)[m]; r0 = np.broadcast_to(rho0, x_.shape)[m]
                xm, u, v, cab = x_[m], bc(dy / a), bc(dz / b), (bc(c), bc(a), bc(b))
                hi_ = r0 * (max(HOLD_K[1], 1.0) if self._orb is not None else 1.0001)
                rho[m] = self._ray_root(lambda t: t * self._rnorm0(xm, u, v / self._tissue(xm, t * u, cab)) - 1, 0.9 * min(JAW_K_MIN, HOLD_K[0]) * r0, hi_)
        if fin.any():
            # the crown and the jaws' arcs widen the section: on the rays they can reach (_head_rays) the skin is the root of the
            # whole width factor, between the narrowest the lower jaw may make the section and the widest the arcs, the crown or the
            # eye's swelling may (never past the outline's height). These rays skip the passes above (each solved the same factor
            # in a narrower bracket: twice the loft calls, P9 122 s against 55 s on the trevally)
            x_, rho = np.broadcast_arrays(np.asarray(x, float), rho); rho = rho.copy(); m = fin
            bc = lambda v: np.broadcast_to(v, x_.shape)[m]; r0 = np.broadcast_to(rho0, x_.shape)[m]
            xm, u, v, cab = x_[m], bc(dy / a), bc(dz / b), (bc(c), bc(a), bc(b))
            lo_ = 0.9 * min(JAW_K_MIN, HOLD_K[0]) * r0; hi_ = r0 * max(JP_MAX, HOLD_K[1], 1 / max(CROWN_R, 1e-3))
            if self._orb is not None:
                hi_ = np.maximum(hi_, (max(HOLD_K[1], 1) + (self._orb['past'] + self._orb.get('roll', 0.0)) / cab[2]) / np.maximum(np.abs(v), 1e-9))
            hi_ = np.maximum(np.minimum(hi_, 1 / np.maximum(np.abs(u), 1e-9)), r0)
            rho[m] = self._ray_root(lambda t: t * self._rnorm0(xm, u, v / self._tissue(xm, t * u, cab)) - 1, lo_, hi_)
        return np.stack([x, c + rho * dy, rho * dz], -1)

    def _head_rays(self, x, dy, a, b, c, rho0):
        """the rays the crown or the jaws' arcs can reach (P9: the head's rays are most of the cage build's loft calls): every ray in
        front of the arcs' end, and behind it, to the crown's end, the rays that can rise into the crown's band under the dorsal
        edge (u over the foot of its sheet) within the bracket. Any other ray meets factors of 1 all along its
        bracket. (A ray skipped where both factors were 1 at the root found so far was left at the end of a smaller bracket: FM1
        creases of 70-110 deg; the band over 1 - one radius only left out the rays under it: a 6 deg kink on the grouper.)"""
        x_ = np.broadcast_arrays(np.asarray(x, float), rho0)[0]; fin = np.zeros(x_.shape, bool)
        xz = max(self._crown['x2'] if self._crown else 0.0, self._jp['xe'] if self._jp else 0.0)
        m = x_ < xz
        if not m.any(): return fin
        a_, b_ = (np.broadcast_to(v_, x_.shape)[m] for v_ in (a, b)); r0m = np.broadcast_to(rho0, x_.shape)[m]
        kx = max(JP_MAX, HOLD_K[1], 1 / max(CROWN_R, 1e-3)); ud = np.broadcast_to(dy / a, x_.shape)[m]
        umin = 1 - np.interp(x_[m], self._crown['xs'], self._crown['foot']) ** 2 if self._crown else 1.0
        cand = (x_[m] < (self._jp['xe'] if self._jp else -1.0))
        if self._crown: cand = cand | ((x_[m] < self._crown['x2']) & (ud > 0) & (r0m * kx * ud > umin))
        fin[m] = cand; return fin

    @staticmethod
    def _ray_root(f, lo, hi, n=LOFT_ITERS):
        """root of f (negative inside the skin, positive outside) between lo and hi: false position with the Illinois
        halving, which lands within 1e-6 of the bracket in LOFT_ITERS steps where plain bisection took 26 (the cage
        build asks for some thousands of single points, and the 26 steps were most of its time)."""
        flo, fhi = f(lo), f(hi); side = np.zeros(np.shape(lo), int)
        # no crossing inside the bracket: the skin is at the end bisection would have run to
        lo, hi = np.where(fhi <= 0, hi, lo), np.where(flo >= 0, lo, hi); t = 0.5 * (lo + hi)
        for _ in range(n):
            d = fhi - flo; ok = (flo < 0) & (fhi > 0) & (np.abs(d) > 1e-15)
            t = np.where(ok, (lo * fhi - hi * flo) / np.where(ok, d, 1), 0.5 * (lo + hi))
            ft = f(t); out = ft > 0
            # Illinois: an end that stays twice running is halved in weight, so neither end can stall
            flo, fhi = np.where(out, np.where(side == 1, 0.5 * flo, flo), ft), np.where(out, ft, np.where(side == -1, 0.5 * fhi, fhi))
            lo, hi, side = np.where(out, lo, t), np.where(out, t, hi), np.where(out, 1, -1)
            hit = np.abs(ft) < 1e-12; lo, hi = np.where(hit, t, lo), np.where(hit, t, hi)   # found: stay there
            # every ray within ROOT_TOL of its skin (a share of its radius): done (P9: the head's pass
            # solves most of the cage build's rays, and false position is there in 5 to 7 of the LOFT_ITERS steps)
            if np.all(np.abs(ft) < ROOT_TOL): break
        return t

    def theta_of(self, x, y, z):
        c, a, b = self.sec(x); return np.arctan2(z * self._asp(x, a, b), y - c) % (2 * np.pi)

    def _asp(self, x, a, b):
        """what theta measures. In the head it is the plain angle round the section centre (the eye, mouth, gill and cavity
        are laid out in it). In the trunk it is the angle in the section scaled to a circle (z x height / width), so even
        steps of theta are even steps round the section's own shape: on a deep narrow body plain angles put most columns
        on the flat of the flank and left one cell from the back's midline to 3 % SL down the side; the ridge inside that
        cell is rounder than the cell can show, and the bake wrote the difference as a dark rim along the back and belly
        (export r5: normal_z_p1 0.60). The factor goes from 1 to height / width with a smooth step behind the gill cover.
        A point and its theta still lie on one ray from the section centre, so theta_of and loft_point stay inverses."""
        t = np.clip((np.asarray(x, float) - self.ring_x - COL_HEAD) / COL_BLEND, 0, 1); return (a / b) ** (t * t * (3 - 2 * t))

    def z_on(self, x, y):
        """flank z of the loft at side-view point (x, y)."""
        c, a_, b_ = self.sec(x); return b_ * self.wnorm(x, (y - c) / a_)

    def skin_z(self, x, y, plates=True):
        """the skin's z on the left flank at side-view point (x, y): the loft with its plates (the fleshy pectoral base
        included). Points off the side outline are read on it."""
        x = np.clip(np.asarray(x, float), 1e-6, self.XEND - 1e-6); y = np.clip(np.asarray(y, float), self.BOT(x) + 1e-5, self.TOP(x) - 1e-5)
        z = np.abs(self.z_on(x, y)); T = self.plates(np.stack([x, y, z], -1))[0] if plates and self.PLATES else 0.0
        return z + T

    def skin_point(self, x, y, e=1e-3, plates=True):
        """the skin point over side-view point (x, y) on the left flank and its outward unit normal (from the skin's height field)."""
        x, y = np.asarray(x, float), np.asarray(y, float); h = self.skin_z(x, y, plates)
        hx = (self.skin_z(x + e, y, plates) - self.skin_z(x - e, y, plates)) / (2 * e); hy = (self.skin_z(x, y + e, plates) - self.skin_z(x, y - e, plates)) / (2 * e)
        N = np.stack([-hx, -hy, np.ones_like(h)], -1); N /= np.linalg.norm(N, axis=-1, keepdims=True)
        return np.stack([x, y, h], -1), N

    def radial(self, p):
        """unit direction from the section centre line to p, in the section plane."""
        c = float(self.sec(np.clip(p[0], 0, self.XEND))[0]); v = np.array([0.0, p[1] - c, p[2]]); n = np.linalg.norm(v)
        return v / n if n > 1e-9 else np.array([0.0, 1.0, 0.0])

    SD_CHUNK = 100_000   # points per pass, so memory stays bounded at any map resolution

    def sd_body(self, P, *a, **k):
        """pointwise body distance, taken in chunks so memory stays bounded at any map resolution (same values as one pass)."""
        P = np.asarray(P, float); sh = P.shape[:-1]; Q = P.reshape(-1, 3)
        if len(Q) <= self.SD_CHUNK: return self._sd_body(P, *a, **k)
        return np.concatenate([self._sd_body(Q[i:i + self.SD_CHUNK], *a, **k) for i in range(0, len(Q), self.SD_CHUNK)]).reshape(sh)

    def _sd_body(self, P):
        XEND = self.XEND
        x, y, z = P[..., 0], P[..., 1], P[..., 2]
        xc = np.clip(x, 0, XEND); c, a, b = self.sec(xc)
        dy = y - c; n = None if self.SECT is not None else np.where(dy > 0, self.NUP(xc), self.NLO(xc))
        r = self.rnorm(xc, dy / a, z / b, n)
        q = np.sqrt(dy * dy + z * z) + 1e-9
        d = q * (1 - 1 / np.maximum(r, 1e-6))
        h = 2e-3  # slope correction so the field stays close to a distance
        s = (q / np.maximum(r, 1e-6))
        c2, a2, b2 = self.sec(np.clip(xc + h, 0, XEND))
        r2 = self.rnorm(np.clip(xc + h, 0, XEND), (y - c2) / a2, z / b2, n)      # same exponents as r: a slope, not a new shape
        s2 = q / np.maximum(r2, 1e-6)
        d = d / np.sqrt(1 + ((s2 - s) / h) ** 2)
        return np.maximum(d, np.maximum(-x, x - XEND))

    # ---- the orbit: the eye's aim, the swelling round its rim, and the head held to the scans' line.
    # Structure rule: the globe sits in the skull, so its aim is its own and not the skin's. Real eye discs aim 7.5 deg below
    # the skin round them and stay near level (AIM_UP, AIM_FWD), while the skin's facing follows the head. Taking the aim
    # from the eye rim's plane on the loft (0.5.x) pointed every eye up, most on round heads with high eyes, where a
    # loft section falls away above the eye (HP-HEAD-ORBIT-1, Gary 28 Nov).
    # The scans' heads fall away round an eye that bulges sideways: so the head keeps the record's sections, and the eye's
    # plane (square to the aim, never under the loft at the rim) is carried by a swelling round the rim that has run out
    # where the scans' skin ring begins (SWELL_REACH). The skin ring is then the head's own; where it lies off the scans'
    # line by more than RING_HOLD the head is turned back to it (narrower above the eye and wider below, or the reverse).
    # All of it only changes a section's width, in z, and never past the record half-width + the bulge, so the side and
    # top outlines stay the record's.
    def flesh_rise(self, Q):
        """how far the fleshy base of the flank fin (PLATES' own `flesh`) stands over the loft at points beside it, 0 elsewhere."""
        Q = np.asarray(Q, float); out = np.zeros(len(Q)); b = next((p for p in self.PLATES if p.get('flesh')), None)
        if b is None: return out
        x = np.clip(Q[:, 0], 1e-4, self.XEND); th = self.theta_of(x, Q[:, 1], np.abs(Q[:, 2])); S = self.loft_point(x, th); c, t = self._plate_share(b, x, th, S)
        if len(c): out[c] = np.maximum((b['step'] + self._stand(b, S[c])) * t, 0)
        return out

    def sd_flank(self, P):
        """distance to the skin of the flank a side fin stands on: the loft with the fin's fleshy base on it, without what lies over both (the covers' edges, face.relief)."""
        P = np.asarray(P, float); Q = P.reshape(-1, 3)
        def raw(Q):
            d = self.sd_body(Q); m = np.abs(d) < 0.05
            if m.any(): q = Q[m]; t = np.clip(np.abs(q[:, 2]) / (0.35 * np.maximum(self.HW(np.clip(q[:, 0], 0, 1)), 1e-3)), 0, 1); d[m] -= self.flesh_rise(q) * t * t * (3 - 2 * t)
            return d
        # over its own slope: on a thin tall body the loft's value grows 2.5 times as fast as the way to the skin (young longfin batfish; 1.8 on the grown one), and the foot of its side fin folded up
        d = raw(Q); e = 4e-4; g = np.stack([raw(Q + e * np.eye(3)[k]) - d for k in range(3)], -1) / e
        return (d / np.maximum(np.linalg.norm(g, axis=1), 1.0)).reshape(P.shape[:-1])

    def skin_ring(self, r=RING_R):
        """best plane of the skin ring round the left eye, as the scans measure it: (degrees above horizontal, degrees
        toward the snout, unit normal, eye height in the local body depth)."""
        ex, eyy, er = self.ex, self.eyy, self.er
        ph = np.linspace(0, 2 * np.pi, 90, endpoint=False); pts = []
        for rr in np.linspace(r[0], r[1], 5) * er:
            qx, qy = ex + rr * np.cos(ph), eyy + rr * np.sin(ph)
            ok = (qy < self.TOP(qx)) & (qy > self.BOT(qx)) & (qx > 0) & (qx < self.XEND)
            pts.append(np.stack([qx[ok], qy[ok], self.z_on(qx[ok], qy[ok])], -1))
        P = np.vstack(pts); n = np.linalg.svd(P - P.mean(0))[2][2]; n = n if n[2] > 0 else -n
        h = (eyy - float(self.BOT(ex))) / (float(self.TOP(ex)) - float(self.BOT(ex)))
        return float(np.degrees(np.arcsin(n[1]))), float(np.degrees(np.arctan2(-n[0], n[2]))), n, float(h)

    def bare_skin_ring(self):
        """skin_ring of the record's own loft: the swelling round the eye and the head's turn set aside."""
        orb = self._orb
        try: self._orb = None; return self.skin_ring()
        finally: self._orb = orb

    _RIM_N = 360         # DEFAULT: points round the rim where the swelling's height is tabled

    def _orbit(self):
        """sets the eye's aim, the swelling round the rim and the head's turn (self._orb); returns the numbers for the
        build report."""
        EY, er = self.EY, self.er
        up0, fwd0, _, h = self.skin_ring()                                          # the bare loft's skin ring
        a = EY.get('aim') or {}
        ph = np.linspace(0, 2 * np.pi, self._RIM_N, endpoint=False); qx, qy = self.ex + er * np.cos(ph), self.eyy + er * np.sin(ph)
        qx = np.clip(qx, 0, self.XEND)
        past = EY['bulge'] * er                                                     # the bulge may show in the top view, no more
        sink = EY['groove'] * er                                                    # the eye's edge may lie this far under the skin: the furrow
        I = {}

        def build(tau, slope=SWELL_SLOPE):
            """the head turned by tau, the eye's plane on it, the swelling to that plane; returns the built skin ring."""
            self._orb = dict(tau=tau, D=None, past=past, roll=self.EY.get('rim', ORBIT_TISSUE) * er, far=HOLD_REACH if tau else 0.0)
            I['up_h'], I['fwd_h'], _, _ = self.skin_ring()                           # the head as held, before the swelling
            up = a['up'] if a.get('up') is not None else float(np.clip(I['up_h'] - AIM_BELOW_SKIN, *AIM_UP))
            fwd = a['fwd'] if a.get('fwd') is not None else float(np.clip(I['fwd_h'], *AIM_FWD))
            z1 = self.z_on(qx, qy)

            def plane(up_, fwd_):
                cu, su, cf, sf = np.cos(np.radians(up_)), np.sin(np.radians(up_)), np.cos(np.radians(fwd_)), np.sin(np.radians(fwd_))
                n = np.array([-sf * cu, su, cf * cu]); t = (n[0] * (qx - self.ex) + n[1] * (qy - self.eyy)) / n[2]
                # the plane touches the loft at the rim's outermost point and stands proud of it by the periorbital bulge
                return n, t, float(np.max(z1 + t)), float(np.min(self.HW(qx) + past + t))
            n, t, touch, room = plane(up, fwd); lam = 0.0
            if room + sink < touch:
                # the eye's plane cannot lie inside the record's top view at this aim (an eye on the round of a blunt snout):
                # a small misfit is the furrow round the eye; past that the top view is measured and the aim is a rule, so the aim
                # gives way toward the skin's own facing
                lo, hi = 0.0, 1.0; u_, f_ = up, fwd
                # toward the skin's facing, but inside the scans' range where the record states no aim (EA2's band)
                uh = I['up_h'] if a.get('up') is not None else float(np.clip(I['up_h'], *AIM_UP))
                fh = I['fwd_h'] if a.get('fwd') is not None else float(np.clip(I['fwd_h'], *AIM_FWD))
                at = lambda l: plane(u_ + l * (uh - u_), f_ + l * (fh - f_))
                miss = lambda l: (lambda p_: p_[2] - p_[3] - sink)(at(l))
                if miss(1.0) <= 0:
                    for _ in range(12):
                        lam = 0.5 * (lo + hi); lo, hi = (lo, lam) if miss(lam) <= 0 else (lam, hi)
                    lam = hi
                else:
                    # no aim on the way fits: give way only as far as the misfit shrinks (golden section). Taken all the way
                    # to the skin's facing, a misfit of 0.012 eye radii became 0.025 and the aim jumped 7 deg out of the scans'
                    # band when a narrower lower jaw turned the skin ring 1.5 deg forward (anthias, EA2)
                    g = 0.5 * (np.sqrt(5) - 1); a_, b_ = 0.0, 1.0
                    for _ in range(20):
                        c_, d_ = b_ - g * (b_ - a_), a_ + g * (b_ - a_)
                        a_, b_ = (a_, d_) if miss(c_) <= miss(d_) else (c_, b_)
                    lam = 0.5 * (a_ + b_)
                    if miss(0.0) <= miss(lam): lam = 0.0
                up, fwd = u_ + lam * (uh - u_), f_ + lam * (fh - f_); n, t, touch, room = plane(up, fwd)
            zd = min(touch + past / n[2], max(room, touch - sink))
            # the swelling's height over the held loft at each point of the rim (under 0: the furrow): it sets each spoke's run
            D = np.r_[zd - t - z1, zd - t[0] - z1[0]]
            # each spoke's run: SWELL_REACH, or longer where the swelling is high, so it is no steeper than `slope` (a smoothstep's
            # steepest slope is 1.5 x rise / run)
            # (taken smoothly between its two limits: a run with a corner in it round the rim is a crease along that spoke)
            most = EY.get('reach', SWELL_MAX) - 1      # (a record's turret: the swelling has run out there, however steep that makes it)
            L = np.hypot(1.5 * D / er / (slope * self.under_eye(np.sin(np.r_[ph, ph[0]]), EY.get('under', UNDER_EYE[0]))), min(SWELL_REACH - 1, most)); L = L / (1 + (L / most) ** 6) ** (1 / 6)
            self._orb.update(n=n, zd=zd, D=D, L=L, far=max(self._orb['far'], 1 + float(L.max())))
            I.update(up=up, fwd=fwd, lam=lam, z1=z1, t=t, zd=zd)
            return self.skin_ring()[0]

        tgt = EY['skin_up'] if EY.get('skin_up') is not None else RING_LINE[0] + RING_LINE[1] * h
        # the swelling may fill the skin ring down to the band's lower edge, no further (a head the record itself draws
        # flatter than that keeps the record's ring): the gentlest run-out that allows
        build(0.0, 1e9); floor = min(self.skin_ring()[0], float(tgt) - RING_HOLD) - 0.05; slope = SWELL_SLOPE; ring = build(0.0)
        if ring < floor:
            lo, hi = SWELL_SLOPE, 16 * SWELL_SLOPE
            for _ in range(8):
                slope = np.sqrt(lo * hi); lo, hi = (lo, slope) if build(0.0, slope) >= floor else (slope, hi)
            slope = hi; ring = build(0.0, slope)
            if ring < floor: slope = 1e9; ring = build(0.0, slope)
        tau = 0.0; goal = min(ring, float(tgt) + RING_HOLD)
        if abs(ring - goal) > 1e-6:
            # the head's turn that brings the built ring to the band's edge: secant steps (the ring turns almost evenly with tau)
            t0_, r0_, t1_ = 0.0, ring, 0.02 * np.sign(ring - goal)
            for _ in range(8):
                r1_ = build(t1_, slope)
                if abs(r1_ - goal) < 0.02 or abs(r1_ - r0_) < 1e-9: break
                t0_, r0_, t1_ = t1_, r1_, t1_ + (goal - r1_) * (t1_ - t0_) / (r1_ - r0_)
            tau = float(t1_); ring = build(tau, slope)
        # the soft tissue's roll: as high as the record says (skeleton.eye.rim) or ORBIT_TISSUE, or as high as the loft's rays carry it on this head (roll_room)
        room = self.roll_room(); self._orb['roll'] = float(min(EY.get('rim', ORBIT_TISSUE) * er, room))
        fwd1 = self.skin_ring()[1]; rim = self.z_on(qx, qy)
        return dict(roll_R=round(self._orb['roll'] / er, 4), roll_room_R=round(float(min(room / er, 9.999)), 4), roll_at_R=round(self.orbit_margin(), 3),
                    aim_up_deg=round(I['up'], 1), aim_fwd_deg=round(I['fwd'], 1), bare_skin_up_deg=round(up0, 1), bare_skin_fwd_deg=round(fwd0, 1),
                    skin_up_deg=round(ring, 1), skin_fwd_deg=round(fwd1, 1), eye_height=round(h, 3), ring_target_deg=round(float(tgt), 1),
                    head_turn=round(tau, 4), swell_slope=round(min(float(slope), 99.0), 2), swell_reach_R=round(1 + float(self._orb['L'].max()), 2), held_skin_up_deg=round(I['up_h'], 1),
                    tissue_max_R=round(float((rim - I['z1']).max()) / er, 2), aim_gave_way=round(I['lam'], 2),
                    rim_off_plane_R=round(float(np.abs(rim - (I['zd'] - I['t'])).max()) / er, 3),
                    aim_source=EY.get('aim_source', 'skin ring - AIM_BELOW_SKIN, kept in AIM_UP / AIM_FWD (DEFAULT)'))

    def orbit_margin(self):
        """where the soft tissue's crest stands, x eye radius from the eye's middle: on the orbit's bony margin (the record's orbit
        radius), never nearer the eye's middle than ORBIT_NEAR, and no further than half-way to where the swelling has run out (the
        roll on it ends inside the swelling)."""
        return float(np.clip(float(self.EY.get('orbit') or 0.0) / self.er, ORBIT_NEAR, 1 + 0.5 * (SWELL_REACH - 1)))

    @staticmethod
    def under_eye(up, share):
        """1 over the eye, `share` under it, evenly between. up: the sine of the way out from the eye's middle."""
        t = np.clip((np.asarray(up, float) + 0.6) / 1.0, 0, 1); return share + (1 - share) * t * t * (3 - 2 * t)

    def orbit_roll(self, rho):
        """the soft tissue roll's height at rho eye radii from the eye's middle, 0..1: nothing at the rim, 1 on the orbit's margin,
        nothing again as far outside it, level at all three (no crease)."""
        t = (np.asarray(rho, float) - 1) / (2 * (self.orbit_margin() - 1)); return np.where((t > 0) & (t < 1), np.sin(np.pi * np.clip(t, 0, 1)) ** 2, 0.0)

    def roll_room(self):
        """the tallest roll (SL) the loft carries on the orbit's margin: ROLL_RAY of what keeps the skin met once along every ray
        from a section's centre. In a section the skin's half-width z(y) is met once by the rays from the centre (c, 0) as long as
        z - (y - c) z' > 0 all along it. The roll adds its height A times its own shape s(y) to z (the shape with the upper jaw's
        and the roof's run-outs in it), so A may be as large as the least of (z - (y - c) z') / -(s - (y - c) s') where the
        shape's term is negative: measured on ROLL_SECTIONS sections through the whole roll, on the swelling without the roll and
        without the brow's sheet, which is laid over the finished orbit (_brow_table)."""
        O = self._orb
        if O is None or O.get('D') is None: return 0.0
        er = self.er; reach = 2 * self.orbit_margin() - 1; keep = O.get('roll', 0.0); brow, self._brow = self._brow, None; best = np.inf; A0 = 1e-3 * er
        try:
            for off in np.linspace(-0.97, 0.97, ROLL_SECTIONS) * reach:
                x = self.ex + off * er
                if not 0 < x < self.XEND: continue
                c, a, _ = (float(np.ravel(v)[0]) for v in self.sec(np.array([x]))); half = np.sqrt(reach ** 2 - off ** 2) * er
                y = np.linspace(self.eyy - half, self.eyy + half, 801); u = (y - c) / a; y, u = y[np.abs(u) < 0.995], u[np.abs(u) < 0.995]
                if len(y) < 8: continue
                xs = np.full(y.shape, x); O['roll'] = 0.0; z = self.z_on(xs, y); O['roll'] = A0; s = (self.z_on(xs, y) - z) / A0
                G, Gs = z - (y - c) * np.gradient(z, y), s - (y - c) * np.gradient(s, y); k = Gs < -1e-9
                if k.any(): best = min(best, float((np.maximum(G[k], 0.0) / -Gs[k]).min()))
        finally:
            O['roll'] = keep; self._brow = brow
        return ROLL_RAY * best

    def eye_axis(self, sg=1):
        """unit aim of the eye on side sg (+1 left)."""
        n = self._orb['n']; return np.array([n[0], n[1], sg * n[2]])

    def _tissue(self, x, u, cab=None):
        """the section's width factor at (x, u): the eye's (swelling and head turn) times the lower jaw's, the crown's and the jaws'
        arc in plan."""
        if cab is None:     # the sections once for all four factors (each looked them up again: P9)
            x, u = np.broadcast_arrays(np.asarray(x, float), np.asarray(u, float)); cab = self.sec(x)
        ke = self._tissue_eye(x, u, cab)
        return ke * self._jaw_k(x, u, cab) * self._crown_k(x, u, cab, ke) * self._plan_k(x, u, cab) * self._brow_k(x, u, cab)

    def _brow_table(self):
        """the skin from the swelling round the eye to the roof as one convex sheet (BROW_FROM): per x the upper hull of the section's width over its depth, as a factor."""
        if self._orb is None or BROW_FROM <= 0: return None
        er = self.er; xs = np.linspace(self.ex - BROW_REACH[1] * er, self.ex + BROW_REACH[1] * er, 121); xs = xs[(xs > 0) & (xs < self.XEND)]; c, a, b = self.sec(xs)
        t = np.linspace(0, 1, CROWN_T); D = a[:, None] * t ** 2; X = np.broadcast_to(xs[:, None], D.shape); U = 1 - t ** 2; U = np.broadcast_to(U, D.shape)
        Z = b[:, None] * self._wnorm0_c1(X, U) * self._tissue(X, U); Z[:, 0] = 0.0; K = np.ones(D.shape)
        yr = self.eyy + np.sqrt(np.clip((BROW_FROM * er) ** 2 - (xs - self.ex) ** 2, 0, None)); dr = c + a - yr       # how deep under the roof the sheet may begin
        for i in np.where((dr > 0) & (a > 1e-9))[0]:
            n = int(np.searchsorted(D[i], dr[i])); h = []
            if n < 6: continue
            d, z = D[i, :n], Z[i, :n]
            for j in range(n):
                while len(h) > 1 and (z[h[-1]] - z[h[-2]]) * (d[j] - d[h[-2]]) <= (z[j] - z[h[-2]]) * (d[h[-1]] - d[h[-2]]): h.pop()
                h.append(j)
            w = np.interp(d, d[h], z[h]) - z; K[i, 1:n] = 1 + (w * sstep((dr[i] - d) / (0.5 * er)))[1:] / np.maximum(z[1:], 1e-9); K[i, 0] = K[i, 1]
        n_ = max(1, int(round(0.4 * er / max(xs[1] - xs[0], 1e-9)))) | 1; pad = np.pad(K, ((n_ // 2, n_ // 2), (0, 0)), mode='edge')
        for _ in range(2): cs = np.cumsum(np.r_[np.zeros((1, CROWN_T)), pad], 0); pad = np.pad((cs[n_:] - cs[:-n_]) / n_, ((n_ // 2, n_ // 2), (0, 0)), mode='edge')
        K = pad[n_ // 2:len(pad) - n_ // 2]; K = 1 + (K - 1) * sstep((BROW_REACH[1] - np.abs(xs - self.ex) / er) / (BROW_REACH[1] - BROW_REACH[0]))[:, None]
        return dict(x0=float(xs[0]), x1=float(xs[-1]), K=K, t=float(np.sqrt(np.clip(np.max(dr / np.maximum(a, 1e-9)), 0, 1))) + 2.0 / CROWN_T) if (K > 1 + 1e-6).any() else None

    def _brow_k(self, x, u, cab=None):
        B = self._brow
        if B is None: return 1.0
        x, u = np.broadcast_arrays(np.asarray(x, float), np.clip(np.asarray(u, float), -U_EDGE, U_EDGE)); k = np.ones(x.shape); m = (x > B['x0']) & (x < B['x1']) & (u > 1 - B['t'] ** 2)
        if not m.any(): return k
        K = B['K']; q = np.sqrt(np.clip(1 - u[m], 0, None)) * (CROWN_T - 1); i = np.clip(q.astype(int), 0, CROWN_T - 2); f = q - i
        w = (x[m] - B['x0']) / (B['x1'] - B['x0']) * (len(K) - 1); j = np.clip(w.astype(int), 0, len(K) - 2); g = w - j; k[m] = (1 - g) * ((1 - f) * K[j, i] + f * K[j, i + 1]) + g * ((1 - f) * K[j + 1, i] + f * K[j + 1, i + 1])
        return k

    def _zone_cab(self, x, u, cab, xmax):
        x, u = np.broadcast_arrays(np.asarray(x, float), np.clip(np.asarray(u, float), -U_EDGE, U_EDGE)); m = x < xmax
        if not m.any(): return x, u, m, None
        c, a, b = self.sec(x[m]) if cab is None else (np.broadcast_to(v_, x.shape)[m] for v_ in cab)
        return x, u, m, (c, a, b)

    def _crown_table(self, rec):
        """where the head's crown is held round: whole to the eye's rear edge (CROWN_EYE), run out to CROWN_RUN past the gill cover's rear line."""
        if CROWN_R <= 0: return None
        xr = float(np.mean([p[0] for p in rec['cover']['rear']])); x2 = min(xr + CROWN_RUN, self.XEND)
        x1 = min(xr, self.ex + self.er + CROWN_EYE)
        xs = np.linspace(0.0, x2, 241); c, a, b = self.sec(xs); R0 = np.minimum(b, np.maximum(CROWN_R * b, CROWN_A * a))
        # per x the radius is the largest under the default one whose circle crosses the bare edge above its own equator (below it
        # the circle is inside the section and hands back) at no more than CROWN_CROSS, the angle the C1 cap can round. A fixed radius
        # carried down as a wall stood a tombstone on the damsel's tall n 1.6 arch (shoulders from the front); on the grouper's
        # snout, a narrow ridge on a shallow roof, the circle crossed the roof at 75 deg: a crease of 18 deg over FM1_STEP
        dg = np.linspace(0.002, CROWN_WALL, 400)
        def fits(R):
            D = R[:, None] * dg[None, :]; A = np.maximum(a, 1e-9)[:, None]; X = np.broadcast_to(xs[:, None], D.shape)
            z0 = b[:, None] * self._wnorm0_c1(X, np.clip(1 - D / A, -1, 1))
            zc = np.sqrt(np.clip(2 * R[:, None] * D - D * D, 0, None))
            out = zc > z0; cross = out[:, :-1] & ~out[:, 1:]; has = cross.any(1); j = np.argmax(cross, 1); rows = np.arange(len(R))
            hd = np.maximum(D[:, 1] - D[:, 0], 1e-12); s0 = (z0[rows, j + 1] - z0[rows, j]) / hd
            sc = (zc[rows, j + 1] - zc[rows, j]) / hd
            ang = np.degrees(np.abs(np.arctan(s0) - np.arctan(sc)))
            # the angle between the two edges in the section: z against depth, slopes dz/dd (the wall is dz/dd 0)
            # crossing on the circle itself, above its equator: a crossing on the wall (both edges near vertical, a small angle) stood
            # a cap wider than the head on a neck, notched where the wall met the bare edge (the damsel, the trevally behind the eye)
            return has & (ang <= CROWN_CROSS) & (R > 0) & (dg[j] < 0.98)
        # the largest fitting radius on a grid down from the default (the fit is not monotone in R: bisection landed on wall crossings)
        lo = np.zeros_like(R0)
        for q in np.linspace(1.0, 0.05, 39):
            f = fits(q * R0) & (lo == 0); lo[f] = q * R0[f]
        # each x's radius is found on its own, on that grid: along the body its share of the default jumped by up to 0.18 from one
        # station to the next (the tests' jittered beryx: 0.85, 0.975, 0.8), a ripple on the back's line (FM1 1.51 deg). The share
        # is carried along the body as its mean over CROWN_SMOOTH
        n_ = max(1, int(round(CROWN_SMOOTH / max(xs[1] - xs[0], 1e-9)))) | 1; q_ = lo / np.maximum(R0, 1e-12)
        q_ = np.convolve(np.pad(q_, n_ // 2, mode='edge'), np.ones(n_) / n_, mode='valid')
        # The skin is drawn over the circle and the traced flank as one convex sheet, as skin lies over the skull's crest and the
        # muscle beside it: from the circle it runs straight down its common tangent with the flank. (The wider of the two, with their
        # crossing rounded over a share of the width, left the circle standing on the head like a bead: a groove of 30-60 deg within
        # 0.4 % SL all along the crown, which the dense form's 0.2 % SL cells turn into saw teeth: "a ragged line above the upper lip", 22 Dec)
        R_ = q_ * R0; t = np.linspace(0, 1, CROWN_T); K = np.ones((len(xs), CROWN_T)); foot = np.zeros(len(xs))
        for i in np.where((R_ > 0) & (a > 1e-9))[0]:
            d = a[i] * t ** 2; z0 = b[i] * self._wnorm0_c1(np.full(CROWN_T, xs[i]), 1 - t ** 2); z0[0] = 0.0
            zc = np.sqrt(np.clip(2 * R_[i] * d - d * d, 0, None)); out = np.where(zc > z0)[0]
            if not len(out): continue
            z = np.maximum(z0, zc); h = [] if CROWN_DRAPE else list(range(CROWN_T))                                                    # the upper hull of (depth, width), edge to equator
            for j in range(CROWN_T if CROWN_DRAPE else 0):
                while len(h) > 1 and (z[h[-1]] - z[h[-2]]) * (d[j] - d[h[-2]]) <= (z[j] - z[h[-2]]) * (d[h[-1]] - d[h[-2]]): h.pop()
                h.append(j)
            e = h[int(np.searchsorted(h, min(out[-1] + 1, CROWN_T - 1)))]                      # where the sheet comes down on the flank; under it the traced section
            z[:e + 1] = np.interp(d[:e + 1], d[h], z[h]); K[i, 1:] = z[1:] / np.maximum(z0[1:], 1e-9); K[i, 0] = K[i, 1]; foot[i] = t[e]
        pad = np.pad(K, ((n_ // 2, n_ // 2), (0, 0)), mode='edge'); cs = np.cumsum(np.r_[np.zeros((1, CROWN_T)), pad], 0); K = (cs[n_:] - cs[:-n_]) / n_
        foot = np.pad(foot, n_ // 2, mode='edge'); foot = np.max([foot[q:q + len(xs)] for q in range(n_)], 0)
        return dict(x1=x1, x2=x2, xs=xs, R=R_, K=K, foot=foot + 2.0 / (CROWN_T - 1))

    def _crown_k(self, x, u, cab=None, ke=1.0):
        """the crown's width factor at (x, u): under the dorsal edge the bare section is at least as wide as a circle of CROWN_R x the
        half-width standing on that edge, away from the eye's swelling."""
        Ct = self._crown
        if Ct is None: return 1.0
        x, u, m, cab_ = self._zone_cab(x, u, cab, Ct['x2']); k = np.ones(x.shape)
        if cab_ is None: return k
        c, a, b = cab_; um = u[m]; xm = x[m]; tm = np.sqrt(np.clip(1 - um, 0, None))
        near = tm < np.minimum(np.interp(xm, Ct['xs'], Ct['foot']), 1.0)      # (under the sheet's foot the factor is 1: no table lookups there, P9)
        if not near.any(): return k
        # the table is read C1 down the section (Catmull-Rom) and linear along the body
        K = Ct['K']; q = tm[near] * (CROWN_T - 1); i = np.clip(q.astype(int), 0, CROWN_T - 2); f = q - i
        w = np.clip(xm[near] / max(Ct['xs'][-1], 1e-9), 0, 1) * (len(K) - 1); j = np.clip(w.astype(int), 0, len(K) - 2); g = w - j
        at = lambda n: (1 - g) * K[j, np.clip(n, 0, CROWN_T - 1)] + g * K[j + 1, np.clip(n, 0, CROWN_T - 1)]
        p0, p1, p2, p3 = at(i - 1), at(i), at(i + 1), at(i + 2)
        kk = 0.5 * (2 * p1 + (p2 - p0) * f + (2 * p0 - 5 * p1 + 4 * p2 - p3) * f ** 2 + (3 * p1 - p0 - 3 * p2 + p3) * f ** 3)
        wx = sstep((Ct['x2'] - xm[near]) / max(Ct['x2'] - Ct['x1'], 1e-9))
        # the orbit's swelling is built on the bare loft (the eye's plane, the rim's height): the crown keeps off it, whole from the
        # skin ring's outer edge (RING_R) out, nothing inside the swelling's reach. Carried into it, the crown lifted the skin round a
        # high eye's rim off the eye's plane (FJ3 0.79 % SL on the damsel) and creased the swelling (FM1 orbit 67 deg, proof record)
        # (Keyed on the eye itself, not on the swelling being built: the loft without the swelling, EA3's reference, kept the crown on
        # the orbit, and the swelling's rise over it read the crown's fade: the planted brow bump, 0.025 eye radii, passed)
        if getattr(self, 'er', 0) > 0:
            ro = np.hypot(xm[near] - self.ex, c[near] + a[near] * um[near] - self.eyy) / self.er
            wx = wx * sstep((ro - SWELL_REACH) / (RING_R[1] - SWELL_REACH))
        kn = np.ones(xm.shape); kn[near] = 1 + (kk - 1) * wx; k[m] = kn
        return k

    def _jaw_plan(self, rec):
        """the jaws' arcs in plan (see JP_P): the exponent fitted to the record's premaxilla (upper arc: jaw.premax, else lips.upEdge)
        and dentary (lower arc), and per x the widening the arc asks for at the mouth line, as a share over the loft's width there."""
        raw = rec.get('head_raw', {}); J = raw.get('jaw') or {}; L = raw.get('lips') or {}
        def fit(pts):
            if not pts or len(pts) < 3: return JP_P, False
            P = np.array(pts, float); P = P[np.argsort(P[:, 0])]
            if P.shape[1] < 3 or np.ptp(P[:, 0]) < 1e-9 or P[:, 2].max() < 1e-9: return JP_P, False
            s_ = (P[:, 0] - P[0, 0]) / np.ptp(P[:, 0]); g = np.clip(P[:, 2] / P[:, 2].max(), 0, 1)
            ps = np.linspace(*JP_P_FIT, 81); err = [float(np.sum((np.clip(1 - (1 - s_) ** p_, 0, 1) ** (1 / p_) - g) ** 2)) for p_ in ps]
            return float(ps[int(np.argmin(err))]), True
        p_up, f_up = fit(J.get('premax') or L.get('upEdge')); p_lo, f_lo = fit(J.get('dentary'))
        ml = self._seam; x0, xc = float(ml[0, 0]), float(ml[-1, 0])
        if xc - x0 < 4 * HW_MIN: return None
        X = np.linspace(0.0, xc + JP_RUN, 200); ys, _ = self._seam_y(X); c, a, b = self.sec(X)
        uz = np.clip((ys - c) / a, -U_EDGE, U_EDGE)
        zl = b * self._wnorm0(X, uz) * self._crown_k(X, uz)            # the loft at the mouth line (no eye: the swelling ends at the upper jaw)
        # the arc runs from the tip to where the mouth line is widest (the corner, or before it where the line runs down into a head
        # that narrows toward the throat: snapper, grouper; seen from the front the line beyond that point turns under, on the
        # head's side), and there meets the loft with no slope of its own (the arc's end and the loft's widest both turn level)
        jm = X <= xc; im = int(np.argmax(np.where(jm, zl, -1.0))); xm, Wm = float(X[im]), float(zl[im])
        out = dict(xc=xc, x0=x0, xm=xm, p_up=p_up, p_lo=p_lo, fitted=(f_up, f_lo), Wm=Wm)
        if xm - x0 < 4 * HW_MIN: return None
        for key, p_ in (('A_up', p_up), ('A_lo', p_lo)):
            # (never past the head's own outline from above: the arc is drawn out to a slimmer one until it lies inside; a cap laid over a round arc rippled the flank
            # where it began to bite, FM1 2.1 deg. What still sticks out of a snout more hollow than the slimmest arc is capped)
            s_ = np.clip((X - x0) / (xm - x0), 0, 1); hw_ = JP_OVER * np.asarray(self.HW(X), float); jt = (s_ > 0.04) & (X <= xm)
            arc = lambda p: np.where(X <= xm, Wm * np.clip(1 - (1 - s_) ** p, 0, 1) ** (1 / p), 0.0)
            ps = np.linspace(JP_P_SLIM, p_, 60); ok = [bool((arc(p)[jt] <= hw_[jt]).all()) for p in ps]; p_ = float(ps[max(np.flatnonzero(ok), default=0)])
            W = arc(p_); W = cap_smooth(W, hw_, JP_SOFT * hw_) if not any(ok) else W; out[key + '_p'] = p_
            r = -cap_smooth(-(W / np.maximum(zl, 1e-9)), -1.0, JP_SOFT); r = np.minimum(r, JP_MAX)
            out[key] = PchipInterpolator(X, r - 1, extrapolate=False)
        out['xe'] = xm + JP_RUN
        return out

    def _plan_k(self, x, u, cab=None):
        """the jaws' arcs' width factor at (x, u): whole at the mouth line, running out over JP_H of the half-height above (upper arc)
        and below (lower arc)."""
        Jp = self._jp
        if Jp is None: return 1.0
        x, u, m, cab_ = self._zone_cab(x, u, cab, Jp['xe']); k = np.ones(x.shape)
        if cab_ is None: return k
        c, a, b = cab_; xm = x[m]; y = c + a * u[m]; ys, _ = self._seam_y(xm); dy = y - ys; up = dy >= 0
        # one arc for both jaws at the line (the premaxilla's: what the front view sees; under it the lower jaw's own round shell,
        # _jaw_k, takes the section in to the rami). Two arcs, one each side of the line, were a step in the width along the mouth
        # line (FM1 68 deg on the stress trevally)
        A = np.nan_to_num(Jp['A_up'](xm))
        # over the whole height above the line (to the dorsal edge) and below it (to the ventral edge): the snout over the upper jaw
        # and the chin under the lower one are carried with them. Run out over half the half-height, the widening was a band along
        # the mouth, wider than the head above and below it (a lip roll from the front, and rays that cross the skin twice)
        room = np.maximum(np.where(up, c + a - ys, ys - (c - a)), 1e-6)
        k[m] = 1 + np.maximum(A, 0) * sstep(1 - np.abs(dy) / (JP_H * room))
        return k

    # ---- the lower jaw. Structure rule: under the mouth the head is the lower jaw, skin over two rami that meet at the chin.
    # Seen from the front each ramus is the record's dentary line (outer, its half-width z) over the mandible's lower edge
    # (its half-width z, smaller: the rami lean in to the chin), and under the lower edges the throat skin closes on the
    # midline between them. The traced loft knows only the head's widest outline from above, so below the mouth line it
    # was a wide oval box (trevally: 0.023 SL half-width at the dentary line where the record's ramus is 0.015): the jaw ridge
    # sat on the box's side, a box step under the lower lip with the mouth open and a ball chin from the front. Each section in
    # front of the joint is narrowed, below the mouth line, to the rami's own width plus JAW_SKIN (never widened past the
    # traced top view: SIL2): at the mouth line it is the loft's (the lips meet there), down to the dentary line it turns
    # onto the ramus, and behind the joint it runs back to the traced section over JAW_RUN. Checked by JW1.
    def _jaw_profile(self, rec):
        J = rec.get('jaw') or {}; dn, lo = J.get('dentary'), J.get('low')
        if not dn or not lo or len(dn) < 2 or len(lo) < 2: return None
        d_, l_ = np.array(sorted(dn, key=lambda p: p[0]), float), np.array(sorted(lo, key=lambda p: p[0]), float)
        P = lambda a, k: PchipInterpolator(a[:, 0], a[:, k], extrapolate=False)
        x1 = float(min(d_[-1, 0], l_[-1, 0])); xj = float(rec['jaw_joint'][0])
        # the jaw is built only as far back as both its lines are traced (and no further than the joint), then runs out to
        # the loft over JAW_RUN: held past a dentary traced short of the joint (goby: traced to 0.072, joint 0.102) the lines
        # stayed while the head deepened behind them, a pocket narrowing to 0.78 that sprang back (FM1 97 deg)
        return dict(yd=P(d_, 1), zd=P(d_, 2), yl=P(l_, 1), zl=P(l_, 2), xj=xj,
                    x0=float(max(d_[0, 0], l_[0, 0])), x1=x1, xe=min(xj, x1))

    def _jaw_lines(self, x):
        Jw = self._jaw; xc = np.clip(x, Jw['x0'], Jw['x1']); ys, _ = self._seam_y(x)
        bot0 = self.BOT(np.clip(x, 0, self.XEND))
        # the ramus's outer line is taken at least JAW_BAND of the head's depth under the mouth line: behind the rictus the
        # dentary and articular run on under the cheek and the maxilla, a hair under the rictus's height, and narrowing the
        # head to them there was a shelf (the width fell a fifth in 0.2 % SL: FM1 13 deg); the maxilla's own free edge is the
        # bone plate's, not the loft's
        yd = np.minimum(Jw['yd'](xc), ys - np.maximum(JAW_BAND * (ys - bot0), 1e-3)); yl = np.minimum(Jw['yl'](xc), yd - 1e-3)
        bot = np.minimum(bot0, yl - 1e-3)
        return ys, yd, Jw['zd'](xc) + JAW_SKIN, yl, Jw['zl'](xc) + JAW_SKIN, bot

    def _jaw_table(self):
        """laid once over the jaw's length (160 sections, chin to where it has handed back to the cheek): where the round starts
        (ytop: the mouth line, or lower where the section is still widening under it: its widest point there) and its exponent
        n. n is the one whose round comes nearest the record's two rami lines (dentary, mandible's lower edge; widths plus
        JAW_SKIN), held to [JAW_N_MIN, JAW_N_MAX] and faired along x. Fitted per point, the round followed every kink of the
        traced lines and each one was a highlight running across the underside of the jaw."""
        Jw = self._jaw
        if 'n' not in Jw:
            X = np.linspace(0.0, Jw['xe'] + JAW_RUN, 160); ys, yd, zd, yl, zl, _ = self._jaw_lines(X)
            c_, a_, b_ = self.sec(np.clip(X, 0, self.XEND)); bot = self.BOT(np.clip(X, 0, self.XEND))
            U = np.linspace(-U_EDGE, U_EDGE, 801)[None]; W = self._wnorm0(np.broadcast_to(X[:, None], (len(X), U.shape[1])), np.broadcast_to(U, (len(X), U.shape[1])))
            Y = c_[:, None] + a_[:, None] * U; Wd = np.where(Y <= ys[:, None], W, -1.0)      # widest at or under the mouth line
            ytop = Y[np.arange(len(X)), np.argmax(Wd, 1)]
            # ... but only where the mouth line lies on the section's round flank over its widest point. A mouth line in a waist
            # of the traced section (lionfish: the head pinched at the mouth line, a bulge round the jaw below it) starts the
            # round at the waist, which has the waist's own upright slope: the bulge is the box round the jaw (JW1)
            ws = b_ * self._wnorm0(X, np.clip((ys - c_) / a_, -U_EDGE, U_EDGE))
            above = np.where((Y > ys[:, None]) & (Y < (ys + 0.3 * (ys - bot))[:, None]), W, 0.0).max(1) * b_
            ytop = np.where(above > ws * 1.002, ys, ytop)
            ytop = np.minimum(ytop, ys); ytop = np.maximum(ytop, bot + 0.2 * (ys - bot))       # (a jaw of at least a fifth of the depth)
            zs = np.maximum(b_ * self._wnorm0(X, np.clip((ytop - c_) / a_, -U_EDGE, U_EDGE)), 1e-6); dep = np.maximum(ytop - bot, 1e-6)
            td, tl = np.clip((ytop - yd) / dep, 1e-3, 1 - 1e-3), np.clip((ytop - yl) / dep, 1e-3, 1 - 1e-3)
            N = np.geomspace(JAW_N_MIN, JAW_N_MAX, 200)[:, None]
            rd = np.clip(1 - td[None] ** N, 0, 1) ** (1 / N); rl = np.clip(1 - tl[None] ** N, 0, 1) ** (1 / N)
            err = (rd - np.minimum(zd / zs, 1)) ** 2 + (rl - np.minimum(zl / zs, 1)) ** 2
            n = fair(X, np.log(N[np.argmin(err, 0), 0]), 1.0, JAW_N_RUN)       # (in log: a tenth of the exponent is the same change round any n)
            ytop = fair(X, ytop, 0.01, JAW_N_RUN)
            # a jaw much shallower than it is wide is seen from below, not from the front: no round to build there (porcupinefish,
            # a mouth on a flat underside, 0.1 % SL deep for 1.2 % SL wide: narrowed, the flat underside took a step). One weight
            # for the whole jaw, from its median depth for its width (a weight changing along the jaw is a ripple across it)
            jm = X <= Jw['xe']; wd = np.full(len(X), float(sstep((np.median(dep[jm] / zs[jm]) - JAW_DEEP[0]) / (JAW_DEEP[1] - JAW_DEEP[0]))))
            Jw['n'] = PchipInterpolator(X, np.exp(n), extrapolate=True); Jw['ytop'] = PchipInterpolator(X, ytop, extrapolate=True); Jw['nX'] = (X[0], X[-1])
            Jw['wd'] = PchipInterpolator(X, wd, extrapolate=True)
        return Jw

    def jaw_round(self, x, y, cab, n=None):
        """half-width (SL) of the lower jaw's skin at side-view point (x, y) under where its round starts (ytop, see _jaw_table):
        one convex round from the loft's width there to the midline at the head's underside, a superellipse
        z = z_top (1 - t^n)^(1/n) in t = depth under ytop / the head's depth there (n 2: an ellipse; toward JAW_N_MIN a V keel
        rounded at the midline). Started at the section's widest point (or at the mouth line, where the loft already narrows and
        the cap joins the two), it leaves the loft along the loft's own slope. Structure rule: seen from the front the lower jaw is
        one convex shell (two rami meeting at the chin, the throat skin closing under them). Laid through the record's lines
        point by point (a cubic through the mouth line, the dentary line and the lower edge) the section turned in under the lip
        and out again over the lower edge: a horseshoe lump round the chin from the front and rippled highlights from below
        (pixel read 28 Nov). Returns (half-width, below: the point lies under ytop). n given: that exponent instead (JW1 asks
        for JAW_N_MIN: the narrowest convex jaw the traced outline leaves room for)."""
        Jw = self._jaw_table(); xc = np.clip(x, *Jw['nX']); c, a, b = cab
        ytop = Jw['ytop'](xc); bot = np.minimum(self.BOT(np.clip(x, 0, self.XEND)), ytop - 1e-4); n = Jw['n'](xc) if n is None else n
        zt = np.maximum(b * self._wnorm0(x, np.clip((ytop - c) / a, -U_EDGE, U_EDGE)), 1e-6)
        t = np.clip((ytop - y) / (ytop - bot), 0, 1)
        return zt * np.clip(1 - t ** n, 0, 1) ** (1 / n), y < ytop

    def _jaw_k(self, x, u, cab=None):
        Jw = self._jaw
        if Jw is None: return 1.0
        x, u = np.broadcast_arrays(np.asarray(x, float), np.clip(np.asarray(u, float), -U_EDGE, U_EDGE)); k = np.ones(x.shape)
        m = x < Jw['xe'] + JAW_RUN      # (not u < 0: where the mouth line stands above the section's centre the jaw starts above
                                        # it, and a factor cut off at u = 0 was a corner on the flank: goby FM1 95 deg)
        if not m.any(): return k
        xm, um = x[m], u[m]; c, a, b = self.sec(xm) if cab is None else (np.broadcast_to(v_, x.shape)[m] for v_ in cab)
        y = c + a * um; z0 = np.maximum(b * self._wnorm0(xm, um), 1e-9)
        zj, below = self.jaw_round(xm, y, (c, a, b))
        if not below.any(): return k
        r = zj / z0
        # never wider than the traced section, never narrower than JAW_K_MIN, each joined by a cubic over JAW_SOFT that meets
        # the limit with its slope and value (no corner where the jaw meets the loft; the limit itself is kept exactly)
        r = cap_smooth(r, 1.0, JAW_SOFT); r = -cap_smooth(-r, -JAW_K_MIN, JAW_SOFT)
        kk = np.where(below, r, 1.0)
        wx = sstep((Jw['xe'] + JAW_RUN - xm) / (JAW_RUN + JAW_FADE * (Jw['xe'] - Jw['x0'])))                                     # back to the traced section behind the joint
        wx = wx * np.clip(Jw['wd'](np.clip(xm, *Jw['nX'])), 0, 1)
        k[m] = 1 + (kk - 1) * wx
        return k

    def _tissue_eye(self, x, u, cab=None):
        """how far the head's turn and the swelling round the eye change the section's width at (x, u = normalised
        height): 1 = the bare loft. Inside the rim the skin lies on the eye's plane. From the rim out the swelling keeps the
        height it has at the rim point on the same spoke and runs out by SWELL_REACH eye radii. Under both lies the head's
        turn (tau: the share of its width a section loses per eye radius above the eye and gains below), whole out to
        the skin ring's outer edge and run out at HOLD_REACH. cab: the sections' (centre, half-height, half-width) at x, if
        the caller has them (loft_point asks for the same sections a dozen times over)."""
        O = self._orb
        if O is None: return 1.0
        # beyond the outline's height the widening is that of the outline's edge, so the distance field stays whole
        # (cut off there, a point a hair over the roof read as far outside a section with no width)
        x, u = np.broadcast_arrays(np.asarray(x, float), np.clip(np.asarray(u, float), -U_EDGE, U_EDGE)); k = np.ones(x.shape)
        er, ex, eyy = self.er, self.ex, self.eyy
        m = np.abs(x - ex) < O['far'] * er
        if not m.any(): return k
        xm, um = x[m], u[m]; c, a, b = self.sec(xm) if cab is None else (np.broadcast_to(v_, x.shape)[m] for v_ in cab); dx, dy = xm - ex, c + a * um - eyy; rho = np.hypot(dx, dy) / er
        near = rho < O['far']
        if not near.any(): return k
        kk = np.ones(xm.shape)
        xm, um, dx, dy, rho, a, b = xm[near], um[near], dx[near], dy[near], rho[near], a[near], b[near]
        z0 = b * self._wnorm0(xm, um); z = z0
        if O['tau']:
            s_ = np.clip((HOLD_REACH - rho) / (HOLD_REACH - RING_R[1]), 0, 1)
            z = z0 * np.clip(1 - O['tau'] * dy / er * s_ * s_ * (3 - 2 * s_), *HOLD_K)
        if O['D'] is not None:
            f = (np.arctan2(dy, dx) % (2 * np.pi)) / (2 * np.pi) * self._RIM_N; i = np.minimum(f.astype(int), self._RIM_N - 1); f = f - i
            L = O['L'][i] * (1 - f) + O['L'][i + 1] * f; s_ = np.clip((1 + L - rho) / L, 0, 1); n = O['n']
            # the skin leaves the eye's plane at the rim with the plane's own slope (no crease at the rim), turns within
            # SWELL_FILLET onto a run-out from the rim's own height and has joined the loft at the end of the spoke's run, so
            # it stands nowhere higher than at the rim. (The plane carried over the whole run stood higher than the rim
            # wherever the head falls away from the plane faster than the plane itself: above and in front of a high eye
            # on a round head, a brow bump over each orbit seen from the front, up to 0.33 eye radii against 0.27 at
            # the rim on the trevally)
            Dr = O['D'][i] * (1 - f) + O['D'][i + 1] * f; sm = s_ * s_ * (3 - 2 * s_)
            z = z + sm * Dr + s_ ** (L / SWELL_FILLET) * sm * (O['zd'] - (n[0] * dx + n[1] * dy) / n[2] - z - Dr)
        # the swelling is skull and the skin over it: it ends at the upper jaw (above the maxilla, record mouth.maxilla_h over
        # the mouth line), or the lips and the mouth cavity under them part company (porcupinefish: an eye that reaches the snout)
        ys, _ = self._seam_y(xm); xr = self._seam[-1, 0]
        # (above the maxilla or behind the rictus: the two are joined as 1 - (1 - a)(1 - b), the greater of them had a corner)
        s_ = np.clip((dy + eyy - ys - self.MO['maxilla_h']) / er, 0, 1); s2 = np.clip((xm - xr) / er, 0, 1)
        s_ = 1 - (1 - s_ * s_ * (3 - 2 * s_)) * (1 - s2 * s2 * (3 - 2 * s2))
        # out: inside the half-width + bulge, under a roof with a round edge (ROOF_EDGE), so a section still closes on the midline
        # (a soft limit: the swelling's height e in the room r it has goes to e / (1 + (e / r)^6)^(1/6), which leaves a low
        # swelling as it is and a high one without a corner)
        z = z0 + s_ * (z - z0)
        d = a * (1 - np.abs(um)) / (er * np.hypot(ROOF_EDGE, np.maximum(rho - 1, 0)))           # depth under the outline, in roof edges
        edge = np.sqrt(1 - (1 - np.minimum(d, 1)) ** 2)
        e = np.maximum(z - z0, 0) * edge; r = np.maximum(b + O['past'] - z0, 1e-9)
        e = e / (1 + (e / r) ** 6) ** (1 / 6)
        z = np.minimum(z, z0) + e
        # the soft tissue over the orbit's margin (ORBIT_TISSUE): a roll ON the swelling, nothing at the rim (the skin still leaves
        # the eye's plane there with the plane's own slope), highest on the margin, nothing again as far outside it. It ends with
        # the swelling at the upper jaw and under the roof's edge, and may show on the bulge in the top view by its own height
        if O['D'] is not None and O.get('roll'): z = z + O['roll'] * self.orbit_roll(rho) * self.under_eye(dy / er / np.maximum(rho, 1e-6), self.EY.get('rim_low', UNDER_EYE[1])) * s_ * edge
        kk[near] = np.maximum(z, HOLD_K[0] * z0) / z0; k[m] = kk
        return k

    # ---- level 1: bone plates, mouth cleft
    def plates(self, P, d0=None):
        """bone over the bare body at P: (thickness (SL), plate number (1-based, 0 = none), share of that plate's step 0..1).
        A function of where P's foot lies on the skin (x, theta) only, so the solid has one surface over every point."""
        P = np.asarray(P, float); sh = P.shape[:-1]; Q = P.reshape(-1, 3); d0 = self.sd_body(Q) if d0 is None else np.asarray(d0).reshape(-1)
        T = np.zeros(len(Q)); ids = np.zeros(len(Q), np.int8); W = np.zeros(len(Q))
        if not self.PLATES: return T.reshape(sh), ids.reshape(sh), W.reshape(sh)
        x0 = min(p['poly'][:, 0].min() for p in self.PLATES); x1 = max(p['poly'][:, 0].max() for p in self.PLATES)
        m = np.where((np.abs(d0) < max(PLATE_SHELL, 2 * max(p['step'] for p in self.PLATES))) & (Q[:, 0] >= x0) & (Q[:, 0] <= x1))[0]
        if not len(m): return T.reshape(sh), ids.reshape(sh), W.reshape(sh)
        x = Q[m, 0]; th = self.theta_of(x, Q[m, 1], np.abs(Q[m, 2])); S = self.loft_point(x, th); acc = np.zeros(len(m)); best = np.zeros(len(m))
        for k, p in enumerate(self.PLATES):
            c, t = self._plate_share(p, x, th, S)
            if not len(c): continue
            acc[c] += ((p['step'] + self._stand(p, S[c])) * t) ** PLATE_P
            new = t > best[c]; ids[m[c[new]]] = k + 1; best[c[new]] = t[new]
        T[m] = acc ** (1 / PLATE_P); W[m] = best; ids[W < 1e-3] = 0
        return T.reshape(sh), ids.reshape(sh), W.reshape(sh)

    def _plate_share(self, p, x, th, S):
        """one plate at the skin points S (their x, theta): (indices of the points inside its outline, share of its step 0..1 there)."""
        poly = p['poly']; c = np.where((x >= poly[:, 0].min()) & (x <= poly[:, 0].max()) & (th >= poly[:, 1].min()) & (th <= poly[:, 1].max()))[0]
        if len(c): c = c[poly_sd2(x[c], th[c], poly) < 0]
        if not len(c): return c, np.zeros(0)
        db = line_d(S[c], p['buried']) if p['buried'] else np.full(len(c), 1e9)
        if not p['free']: return c, sstep(db / p['ridge'])
        df = line_d(S[c], p['free'])
        # a limb: level behind its rise, and where the strip is narrower than the rise it rises over the whole strip (a preopercle laid
        # almost along the body, its strip a sliver in x: risen over PREOP_LIMB the needlefish's limb stood 0.025 % SL over its cover, PL2)
        share = sstep(db / (db + df + 1e-12))
        if p.get('limb'):
            # ... and held under the orbit's ring (LIMB_ORBIT eye radii round the eye, as the maxilla is): there it stays the wedge over its
            # strip. A level bar up to the ring raised the skin under the rim's rear and cocked the rim's plane (barracuda EA2 seat 5.9 -> 6.0 deg)
            ro = np.hypot(S[c, 0] - self.ex, S[c, 1] - self.eyy) / self.er; w = sstep((ro - LIMB_ORBIT) / LIMB_ORBIT_EASE)
            share = (1 - w) * share + w * sstep(db / np.minimum(p['limb'], db + df + 1e-12))
        if p['under']:          # runs on under another plate's free margin, one bevel in (PLATE_TUCK)
            bv = p['bevel']; du = line_d(S[c], p['under'])
            share = np.maximum(share, p['tuck'] * sstep(db / bv) * (1 - sstep((du - bv) / (2 * bv)))) * sstep(du / bv)
        return c, sstep(df / p['bevel']) * share

    def _plate_t(self, p, x, th, S):
        """one plate's own thickness at the skin points S."""
        T = np.zeros(len(S)); c, t = self._plate_share(p, x, th, S); T[c] = p['step'] * t; return T

    @staticmethod
    def _stand(p, S):
        """what a plate stands on at the skin points S, over the bare body: the thickness of the plate that runs on under its free
        margin, taken along the margin (p['stand'] = (margin points, the lower plate's thickness at each)) and carried over the
        plate by the inverse fourth power of the distance to each margin point: smooth, and the nearest stretch's value beside it."""
        if p.get('stand') is None: return 0.0
        M_, t_ = p['stand']; d2 = ((S[:, None, :] - M_[None]) ** 2).sum(-1) + 1e-10; w = 1.0 / d2 ** 2
        return (w * t_[None]).sum(1) / w.sum(1)

    def _lips(self, rec):
        """the lips' table: the mouth line on the left flank in 3D (tip to corner), its length, and each lip's height and roll-out."""
        LP = rec.get('lips'); ml = self._seam
        if not LP or len(ml) < 2: return None
        t = np.r_[0, np.cumsum(np.linalg.norm(np.diff(ml, axis=0), axis=1))]; tt = np.linspace(0, t[-1], 33)
        x, y = np.interp(tt, t, ml[:, 0]), np.interp(tt, t, ml[:, 1]); L3 = np.stack([x, y, np.where(x > 1e-4, self.z_on(np.clip(x, 0, self.XEND), y), 0.0)], -1)
        s = tt / max(t[-1], 1e-9)
        if L3[0, 2] > 1e-6:           # a blunt snout: the line runs on round the front to the midline (without it the lips had no front: the tip was half a snout width from the line)
            L3 = np.r_[[[min(L3[0, 0], 0.0), L3[0, 1], 0.0]], L3]; s = np.r_[0.0, s]
        cap = LIP_H_CAP * float(t[-1]) if LP.get('tall') is None else float(LP['tall']) * float(np.linalg.norm(np.diff(L3, axis=0), axis=1).sum()); k = {}
        for key, o in (('up', 'out_up'), ('lo', 'out_lo')):
            h = np.minimum(np.array(LP[key], float), cap)          # height at the tip and at the corner
            # the fold is shallower where the lip is too low to carry it: the lip's flank keeps to LIP_SLOPE (1.5: the steepest point of a smooth step)
            c = min(float(LP[o]), LIP_SLOPE / 1.5 * float(h.min()) * LIP_END * (1 - LIP_CREST) / LIP_FOLD)
            k[key] = (h, c)
        hc = float(min(k['up'][0][1], k['lo'][0][1])); r_ = LP.get('rictal_r'); r_ = RICTAL_R * hc if r_ is None else float(r_)
        return dict(L3=L3, s=s, blunt=LP.get('tall') is not None, up=k['up'], lo=k['lo'], reach=float(max(k['up'][0].max(), k['lo'][0].max())) + LIP_FOLD_W, rictal_r=r_)

    def lip_at(self, S):
        """where the skin points S (left flank, z >= 0) lie on the lips: (distance to the mouth line on the skin, the lip's height
        there, its roll-out). Round the corner the band runs on at LIP_END of its height: the lips' end is round."""
        LT = self.LIPS; L3 = LT['L3']; best = np.full(len(S), 1e9); u = np.zeros(len(S)); on = np.zeros(len(S))
        for i, (a, b) in enumerate(zip(L3[:-1], L3[1:])):
            e = b - a; t = np.clip(((S - a) @ e) / (e @ e), 0, 1); d = np.linalg.norm(S - (a + t[:, None] * e), axis=1)
            new = d < best; best = np.where(new, d, best); u = np.where(new, LT['s'][i] + t * (LT['s'][i + 1] - LT['s'][i]), u)
            if i == len(L3) - 2:      # behind the corner: how far round the end the point lies (0 beside the corner, 1 straight on behind it)
                v = S - b; on = np.clip((v @ e) / (np.linalg.norm(e) * np.linalg.norm(v, axis=1) + 1e-12), 0, 1)
        # which lip: above or below the mouth line in the side view (behind the corner: its last stretch run on)
        ml = self._seam; ys = np.interp(S[:, 0], ml[:, 0], ml[:, 1]); far = S[:, 0] > ml[-1, 0]
        ys = np.where(far, ml[-1, 1] + (S[:, 0] - ml[-1, 0]) * (ml[-1, 1] - ml[-2, 1]) / max(ml[-1, 0] - ml[-2, 0], 1e-9), ys); side = S[:, 1] - ys
        # an oval end: no step in the band's width beside the corner. (Narrowed further, to the rictal fold's radius, the lips' rows
        # beside the corner closed up on the corner's own and three records lost their lip rows: cage LIP_SPACE.)
        hu, cu = LT['up']; hl, cl = LT['lo']; end = 1 - (1 - LIP_END) * on ** 2
        Hu = (hu[0] + (hu[1] - hu[0]) * u) * end; Hl = (hl[0] + (hl[1] - hl[0]) * u) * end
        # the fold runs out round the corner: whole along the lip, nothing straight behind the corner. Kept round the end (LIP_END alone)
        # the two folds met behind the corner as one deep groove round a knob: "the lip roll ends in a hooked blob" (ceiling rubric,
        # independent grey read of round 1, 4 Dec, trevally gape). (Shallowed along the lip before the corner as well, the rows
        # beside the corner lay in one line on the skin: a face with no area that flipped at 10 deg of gape, goatfish GP1.)
        run = 1 - on ** 2
        w = sstep(0.5 + side / (0.3 * np.minimum(Hu, Hl) + 1e-9)); return best, Hl + (Hu - Hl) * w, (cl + (cu - cl) * w) * end * run

    def foot(self, P, d0=None, it=FOOT_IT):
        """the nearest point of the bare body to each point P (n, 3): a Newton step onto the skin along the body field's own gradient
        (not its unit direction: the field is a distance along the ray from the section's centre, steeper than the true distance
        where the section is thin or the head widens fast), then `it` rounds of P's foot on the tangent plane there, taken back
        onto the skin the same way. (A step along the unit gradient alone is LP2's planted fault in the tests.)"""
        P = np.asarray(P, float); d = self.sd_body(P) if d0 is None else np.asarray(d0, float)
        grad_u = lambda F: np.stack([(self.sd_body(F + v) - self.sd_body(F - v)) / 8e-4 for v in np.eye(3) * 4e-4], -1)
        g = grad_u(P); F = P - (d / np.maximum((g * g).sum(1), 1e-12))[:, None] * g
        for _ in range(it):
            n = grad_u(F); n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
            T = P - ((P - F) * n).sum(1, keepdims=True) * n                                             # P's foot on the tangent plane at F
            g = grad_u(T); F = T - (self.sd_body(T) / np.maximum((g * g).sum(1), 1e-12))[:, None] * g      # ... back onto the skin
        return F

    def lips(self, P, d0=None, foot=True):
        """the lips over the bare body at P (SL; - the fold behind the lip), a function of where P's foot lies on the skin.
        Across a lip, from the mouth line out: the body's own surface up to the crest (LIP_CREST of the lip's height: the closed lips
        meet on the loft and their crest is the traced outline), the fold's bottom at the lip's height, the skin again LIP_FOLD_W
        further (lip_at)."""
        P = np.asarray(P, float); sh = P.shape[:-1]; Q = P.reshape(-1, 3); T = np.zeros(len(Q)); LT = self.LIPS
        if LT is None: return T.reshape(sh)
        d0 = self.sd_body(Q) if d0 is None else np.asarray(d0).reshape(-1); L3 = LT['L3']; R = LT['reach']
        m = np.where((np.abs(d0) < PLATE_SHELL) & (Q[:, 0] < L3[-1, 0] + R) & (Q[:, 1] < L3[:, 1].max() + R) & (Q[:, 1] > L3[:, 1].min() - R))[0]
        if not len(m): return T.reshape(sh)
        # P's foot is the nearest point of the bare body (Form.foot). (Taken in P's own section, at P's x, the foot of a point just
        # inside the snout's front lay on that section's rim, a lip height from the mouth line: over the front of the snout, where
        # the skin stands across the body's axis, the fold's full depth was cut out of the lip itself, most out of the lower one.
        # The upper lip's tip stood 0.2 % SL in front of the lower: "a pointed beak tip", export thread)
        F = self.foot(Q[m], d0[m]) if foot else Q[m]       # foot=False: the foot in P's own section (planted fault of LP2)
        x = np.clip(F[:, 0], 0, self.XEND); th = self.theta_of(x, F[:, 1], np.abs(F[:, 2])); S = self.loft_point(x, th); S[:, 2] = np.abs(S[:, 2])
        best, H, C = self.lip_at(S); r = best / np.maximum(H, 1e-9); rc = LIP_CREST
        T[m] = -LIP_FOLD * C * np.where(r < 1, sstep((r - rc) / (1 - rc)), 1 - sstep((best - H) / LIP_FOLD_W))
        return T.reshape(sh)

    def horned(self, d, P):
        """the skin's distance d at the points P with the record's horns grown into it (skeleton.horns; without them d itself)."""
        if not self.HORNS: return d
        return horns.join(d.reshape(-1), P.reshape(-1, 3), self.HORNS, smin, [(np.array([self.ex, self.eyy, sg * self._orb['zd']]), self.eye_axis(sg), self.er) for sg in (1, -1)], self.off_skin).reshape(d.shape)

    def off_skin(self, Q):
        """(the body field, the true distance) of the points Q to the bare body, both negative inside. The field is a distance along the ray in each section, set right by the slope from one section to
        the next: at the skin it is one, but a tenth of the head off it, over an eye on a turret, it jumps from ray to ray and reads a third of the way there. Whatever grows into the body from outside
        by a wide blend (a horn's foot) asks here. (The bare body between BARE_X sections and BARE_TH rays as triangles, made once.)"""
        import igl
        if self not in _BARE:
            x = np.linspace(0, self.XEND, BARE_X); th = np.linspace(0, np.pi, BARE_TH); S = np.array([self.loft_point(np.full(BARE_TH, a), th) for a in x]); S[:, [0, -1], 2] = 0
            i = (np.arange(BARE_X - 1)[:, None] * BARE_TH + np.arange(BARE_TH - 1)).ravel(); T = np.r_[np.c_[i, i + 1, i + BARE_TH + 1], np.c_[i, i + BARE_TH + 1, i + BARE_TH]]
            c, _, _ = self.sec(np.array([0.0])); n = BARE_X * BARE_TH; j = np.arange(BARE_TH - 1)      # (a blunt snout's flat front is skin too)
            V, T = np.asfortranarray(np.r_[S.reshape(-1, 3), [[0.0, float(c[0]), 0.0]]]), np.asfortranarray(np.r_[T, np.c_[j, j + 1, np.full(BARE_TH - 1, n)]].astype(np.int64)); tree = igl.AABB(); tree.init(V, T); _BARE[self] = tree, V, T
        b = self.sd_body(Q); tree, V, T = _BARE[self]; P = np.c_[Q[:, :2], np.abs(Q[:, 2])]; e, i, C = tree.squared_distance(V, T, np.asfortranarray(P)); e = np.sqrt(e)
        A, B_, C_ = V[T[i]].transpose(1, 0, 2); out = ((P - C) * np.cross(B_ - A, C_ - A)).sum(1) > 0      # (off the skin the field also turns solid along single rays: there the triangles say which side it is)
        return b, np.where((b > 0) | out & (e > BARE_OUT), 1.0, -1.0) * e

    def sd_full(self, P, parts=False, cleft=True, lips=True):
        d0 = self.sd_body(P); T, ids, _ = self.plates(P, d0); d = d0 - T - (self.lips(P, d0) if lips else 0.0) - SKIN_OVER
        d = self.horned(d, P)
        x, y, z = P[..., 0], P[..., 1], P[..., 2]
        # no circumorbital ring here: the orbit's rim is the swelling round the eye (_tissue_eye), which is part of the loft and
        # held inside the half-width + record eye.bulge. A ring laid on top of it (an annulus 0.98-1.46 eye radii, cut square
        # in the side plane, standing 0.25 % SL proud of the swollen skin and switched off where |z| < 0.3 x the half-width)
        # was a second rim on the first: a plateau 0.13 eye radii high with walls the dense form's 0.2 % SL cells cannot hold
        # (a crumpled crease in the bake), cut short over a high eye where the head narrows (trevally: 1.25 instead of 1.46
        # radii above and in front of the eye), and the top view's hump twice the record's bulge (0.24 eye radii, bulge 0.12)
        # mouth cleft: the gape between the jaws is a real gap in the solid (groove cut by the lips meeting)
        ml = self.ml
        cl = np.abs(poly_sd2(x, y, [list(p) for p in ml] + [list(p - [0, 0.0012]) for p in ml[::-1]]))
        if cleft: d = np.maximum(d, -(cl - 0.0008) - np.clip(d0 + 0.004, 0, 1) * 10)
        return (d, ids) if parts else d

    def provenance(self):
        return [dict(region=p['name'], source=p['source'] + f"; free margin bevelled over {p['bevel'] * 100:.2f} % SL" if p['free'] else p['source']) for p in self.PLATES] + [
            dict(region='mouth cleft', source='gape between jaws: record mouth.line'),
            dict(region='eye aim', source=f"{self.ORBIT['aim_source']}: {self.ORBIT['aim_up_deg']} deg up, {self.ORBIT['aim_fwd_deg']} deg forward "
                                          f"(bare loft skin ring {self.ORBIT['bare_skin_up_deg']} up, {self.ORBIT['bare_skin_fwd_deg']} forward)"),
            dict(region='swelling round the eye', source=f"eye plane square to the aim, proud by record eye.bulge, furrow to record eye.groove; the skin leaves it at the rim and has joined the loft "
                                                         f"{SWELL_REACH:g} to {self.ORBIT['swell_reach_R']} eye radii out (DEFAULT SWELL_REACH, SWELL_SLOPE, SWELL_MAX); up to {self.ORBIT['tissue_max_R']} eye radii high at the rim"),
            dict(region='head round the eye', source=f"record sections; skin ring {self.ORBIT['skin_up_deg']} deg up (bare loft {self.ORBIT['bare_skin_up_deg']}), scans' line {self.ORBIT['ring_target_deg']} "
                                                     f"(DEFAULT RING_LINE, or record skeleton.eye.skin_up); head turn {self.ORBIT['head_turn']} (0 = the ring lies no more than {RING_HOLD:g} deg over the line)"),
            dict(region='body mass', source='record outline top/bot/hw/nUp/nLo loft; half-width knots faired over '
                                            f'{HW_FAIR_LEN * 100:g} % SL, by at most {HW_FAIR_TOL * 100:g} % SL (DEFAULTS; moved {self.HW_FAIRED * 100:.3f} % SL)'
                                            + (f', traced section rows by at most {SECT_FAIR_TOL * 100:g} % (DEFAULT; moved {self.SECT_FAIRED * 100:.2f} %)' if self.SECT is not None else '')
                                            + '; lifted over the orbit, and carried round the mouth line '
                                            f'(each jaw at least {JAW_MIN * 100:g} % SL thick at record mouth.seam, DEFAULT; moved the outline {self.JAW_LIFT * 100:.2f} % SL)')]

    def dense_mesh(self, hres=0.002):
        """the form as a dense triangle mesh (marching cubes) and the form's own normal at each vertex: the bake source, never shipped.
        (Shaded by the triangles' own mean the 0.2 % SL cells stood in the bake as saw teeth wherever the form turns within two of
        them: the fold behind the upper lip read as a torn edge, 22 Dec. The form itself is smooth there: its gradient, taken across one cell so no vertex samples
        a turn finer than the mesh carries, is.)"""
        from skimage.measure import marching_cubes
        O, XEND = self.O, self.XEND
        ya = np.array(O['top'])[:, 1].max() + 0.03; yb = np.array(O['bot'])[:, 1].min() - 0.03; za = np.array(O['hw'])[:, 1].max() + 0.03
        xa, xb = -0.01, XEND + 0.01
        for h in self.HORNS: xa, xb, ya, yb, za = min(xa, h.box[0][0]), max(xb, h.box[1][0]), max(ya, h.box[1][1]), min(yb, h.box[0][1]), max(za, h.box[1][2], -h.box[0][2])
        gx = np.arange(xa, xb, hres); gy = np.arange(yb, ya, hres); gz = np.arange(-za, za, hres)
        Gd = np.zeros((len(gx), len(gy), len(gz)), np.float32)
        YY, ZZ = np.meshgrid(gy, gz, indexing='ij')
        for k, xv in enumerate(gx):
            Gd[k] = self.sd_full(np.stack([np.full(YY.shape, xv), YY, ZZ], -1))
        vv, ff, _, _ = marching_cubes(Gd, 0.0, spacing=(hres,) * 3)
        vv += [gx[0], gy[0], gz[0]]
        nn = np.concatenate([grad(self.sd_full, vv[i:i + 40000], hres / 2) for i in range(0, len(vv), 40000)])
        return vv, ff, nn.astype(np.float32)
