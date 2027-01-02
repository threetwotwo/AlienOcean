# Creature maker

Version: 0.3.0-dev

Turns a native Species record into a game-ready creature: a designed low-poly cage with real openings (mouth, gills,
throat, eye sockets), UVs, baked maps, fins, a rig and a glTF that Godot imports. One code path for every species: no
species names in the code, every value traced to a record field or listed as a DEFAULT.

Proven so far on fish (the alfonsino proof record and the trevally Species record); 21 of the 38 native records build.

## Run

```
pip install -r requirements.txt
cd creatures/maker
python -m creature_maker build RECORD.json OUT [--res 2048]    # numpy only, a few seconds
python -m creature_maker glb OUT --record RECORD.json           # Blender's Python (bpy): bake, rig, clips, LODs, collision -> OUT/fish.glb + LODs
python -m creature_maker ship OUT ../../engine/godot/assets/creatures/<species>   # copy to the engine, list in assets.lock.json
python -m creature_maker check OUT RECORD.json --planted        # every check, and each planted fault must be caught
python -m creature_maker board OUTROOT RECORD_DIR...            # all records: proves a rule is universal, not hero-only
python -m creature_maker silboard OUTROOT RECORD_DIR...         # SIL1 only, fast: built vs traced outline per species + sheet.png
python -m creature_maker sheet OUT RECORD.json                  # turnarounds: 8 angles x rest / real size / stylized, faults magenta
python -m creature_maker front RECORD.json...                   # seen from straight ahead: head width and eye spacing beside a living one's (record word `front`)
python -m creature_maker deviate OUTROOT RECORD_DIR...          # stylized proportions (eye, mouth, girth) on all records
```

## Stages and their contracts

Each stage reads only what the stage before it wrote. Rules live in the stage that owns them, written next to the code
as a comment that says why.

| # | Stage | Module | Reads | Writes |
|---|---|---|---|---|
| 1 | Record | `record.py` | native Species record (`alien-ocean/sculptor-record/1`) | adapted record in SL units, provenance rows, defaults used, input faults |
| 2 | Form | `form.py` | adapted record | `Form`: loft + bone plates (side: opercle, preopercle, maxilla; from below: lower-jaw rami, branchiostegal membrane) + the swelling round the eye with its soft tissue roll + mouth cleft as a signed-distance solid (bake source, snap target). The jaws enclose the mouth line: along the record's mouth line the loft's upper and lower edge are carried at least one lip thickness (DEFAULT `JAW_MIN` 0.3 % SL) round it, so an outline traced round an overhanging lip (its edge above the mouth line near the tip) still gives two lips with width; `form_rules.jaw_lift_pctSL` in `cage.json` says how far the outline moved (0 for a mouth inside its outline). The snout closes: a traced side outline has one top and one bottom height per x, so a blunt snout arrives as a front cut off square at x = 0 (trevally 4.8 % SL tall) over a top view that starts at a point, a wedge with a knife edge down the front of the head. Over the first DEFAULT `NOSE_CAP` 0.5 of the front's half-height the outline closes on the mouth tip's height as an ellipse arc, and seen from above the tip is a round of DEFAULT `NOSE_ROUND` 1.0 x that half-height (no more than the top view's knots leave room for), run out one radius behind the tip; a snout drawn to a point keeps it. Under the mouth the head is the lower jaw, one convex shell: in front of the jaw joint each section below the mouth line (or below its widest point, where the traced section still widens under a mouth line on its round flank; a mouth line in a waist of the section starts there) is a superellipse z = z_top (1 - t^n)^(1/n) from the loft's width there to the midline at the head's underside, n fitted to the record's rami (jaw.dentary z, jaw.mandibleLow z, plus DEFAULT `JAW_SKIN` 0.2 % SL) within DEFAULT `JAW_N_MIN` 1.6 to `JAW_N_MAX` 8 and faired along the jaw over DEFAULT `JAW_N_RUN` 3 % SL, never wider than the traced section, joined to it and to `JAW_K_MIN` 0.2 by C1 caps over `JAW_SOFT`, built only on a jaw at least DEFAULT `JAW_DEEP` 0.15-0.35 as deep as it is wide (a mouth on a flat underside is seen from below), as far back as both lines are traced (at most to the joint) and handed back to the cheek over `JAW_FADE` 0.5 of the jaw's length plus `JAW_RUN` 1.2 % SL (JW1, JW2, FM1). Laid point by point through the record's lines (export r10 hold), the section turned in under the lip and out again over the lower edge: a horseshoe round the chin and rippled highlights under the jaw. Bone plates shape the skin as one surface: each is a patch of the skin, outlined in (x, theta), whose thickness over the bare body is a field: 0 on every outline, a bevel just inside a FREE margin (gill cover rear edge and membrane edge, preopercle margin, the maxilla's lower edge; DEFAULTS `PLATE_CHAMFER` 0.4 % SL at least, `PLATE_SLOPE` 45 deg at most), fading to nothing toward BURIED outlines; the lower jaw (no free margin) is a round ridge that runs out one ridge-width behind the jaw joint, under the gill cover's front (ended on the joint, ridge and membrane faded to nothing on one line: a pit across the throat). The solid is body minus thickness, no unions. Opercle, subopercle and branchiostegal membrane are one gill cover with one free margin round its lower corner. Slabs cut off square (up to export r6) came out of the 0.2 % SL dense form as staircases: saw-toothed, stacked, embossed plates in the normal map |
| 3 | Chart | `chart.py` | Form | unrolled (length, arc) chart of the loft, near-isometric, where patches are laid out |
| 4 | Cage | `cage/` | Form, Chart, record | quad cage: vertices, tagged faces, designed-crease registers, openings |
| 5 | UV | `uv.py` | cage | two skin islands (left above, right below at the same place: twins) at one texel density, each flattened from the built half skin: Tutte's map, then SLIM with a free border; interior island for its own texture |
| 6 | Maps | `maps.py` | cage, UV, Form | `body_base.png`, `body_orm_pre.png`, `body_height.npy`, `body_mask.npy` |
| 7 | Fins | `fins.py` | Form, record | fin cards + `fin_base.png`, `fin_normal.png` |
| 7b | Eye look | `eye_look/maps.py` (+ `iris_designer.js`, `eye_shine.js`, `iris_bridge.js`) | adapted record (`eye.look`, `eye.ball`, `eye.pupil_rgb`), cage eye rows | `eye_base.png`, `eye_normal.png`, `eye_orm.png`, `cornea_base.png`, `cornea_orm.png`, `cornea_normal.png`, `eye_look.json` |
| 8 | Export | `blender/export_glb.py` (+ `rig.py`, `swim_clip.py`, `collision.py`, `blender/interior.py`, `rigging.py`, `lods.py`, `glbpatch.py`) | everything above + `form_mc.npz` + the record | normal/AO bake, interior slot, rig, clips, swim extras, LODs, collision, `fish.glb`, `fish_LOD1.glb`, `fish_LOD2.glb`, `fish_far_*.png`, `glb_stats.json`, `swim.json` |
| 9 | Checks | `checks.py`, `pose.py` | build folder + record | `checks.json` |

`build.py` runs stages 1 to 7b and writes `cage.npz` + `cage.json`; `board.py` runs it over many records.

### The cage, feature by feature (`cage/`)

| Module | Feature | Key rules |
|---|---|---|
| `template.py` | 50 rings x 36 columns evaluated on the loft; tail-root pole | denser rings at the head |
| `eye.py` | eye hole in the template filled with 4 rings to the rim, then a tuck ring into the orbit | block = the columns within the eye margin of the rim plus one each side; rings laid out in the loft (x, theta) plane with radial spokes (border vertex to the rim point at its own angle), spaced by length on the skin; rim on the record eye circle (EY1); tuck goes down the socket axis, depth scaled to the eye and kept on its own side |
| `mouth.py` | lip loop on the record mouth line, loops out to the shared head ring, lip roll, mouth lining, oval cavity, domed pharynx | snout chart (no snout pole; a front-disc point straight under the mouth tip is charted at pi, the lower lip's tip); corner fan at the rictus, its spoke laid between the first loop's two neighbours of the corner; shared head ring bends round the eye (same eye margin as the eye block, measured on the skin; eye and lip margins shrink together, the ring never enters the eye); each lip column's lining runs straight in to its own point on the first oval behind the rictus (upper lip to the roof arc, lower lip to the floor arc), so the corner column is a hinge line; behind that oval the throat narrows evenly to `TUBE_END` 0.6 of it at the pharynx, every ring inside the one in front (OP4): sized by the head's section alone the tube widened behind the first oval, which hid the throat from the open mouth (a black cut-out with a box step under it, export r8); enough tube rings behind the jaw joint for a ventral gill leg's hole to fit (`TUBE_ADD_MAX`), so the hole lies in the side wall (OP5) |
| `gill.py` | one ring bent onto the cover edge and cut into a slit (flap over body lip); where the cover has a free membrane the cut turns the corner and runs forward under the head along one column, bent onto the form's gill V; flat passage to a hole in the cavity wall | passage loops match the hole loop; the hole is planned with the slit (`gill.holes`): a slot along one cavity band, turning forward along the floor edge behind the jaw joint when the slit has a ventral leg; the leg stops two rings behind the mouth ring, at 17 slit edges (what one side of a cavity ring holds) and where the head's half-width falls under 3 % SL (DEFAULT `HW_MIN`); a leg that cannot run forward past the cavity slot it drains into is not built (long side slits on deep bodies, tube snouts: the form still carries the V); first passage row designed all along every slit (the flap lining turns back under the flap, the body lip's lining runs straight in): left to the relaxation it drew its ends in along the slit, and the flap lining ran slantwise through the body lip at both ends of a slit |
| `finish.py` | one winding over skin and interior; snap onto the full form | rims, linings and the first lip loop follow their neighbours' snap; the snap goes to the outermost crossing of the form within reach (0.8 % SL, scanned every 0.05 % SL), the surface the bake's rays meet first: bisecting from the vertex itself was a coin toss at a plate's edge and fell differently on the two sides; the snap ignores the form's mouth cleft; quads at a slit corner are split from the corner vertex |
| `../mesh.py` | the mesh under construction, `relax_rings` | rings slide, never shrink across a corner |
| `plates.py` | bone plates as geometry: a free margin lies on two rows, the MARGIN row along it and a BEVEL row beside it on the plate, both sharp edges; behind a margin that is no opening a third row lies in a thin GAP under the edge | gill cover: the slit's ring + a bevel row; preopercle: an L, as the bone is: one ring bent onto its upright limb (`upright`: down to the corner where it turns forward or up; at most `BEND_MAX` 0.8 ring spacings, else left to the bake; the ring may be the rear side of the eye patch's frame, the bevel row then only under the patch), and from the corner forward one column bent onto the lower limb (`lower`, `plan_lower`: a ring runs round the section and the lower limb along the body, so no ring can follow it at any bend; the column below the upright's last is bent onto the record's outline as the gill slit's ventral leg is onto the V, the bend fanned over `COL_FAN` 3 columns each side, every column keeping `COL_ROOM` 0.4 of its spacing, else the lower limb is left to the bake and `lower_note` says why; the ring's vertex on that column is the corner, or the point up the rounded corner the ring reaches), + bevel (on the plate: in front of the upright, above the lower limb) + gap (behind and below), both laid by `offset_row` round the corner (inside it the bevel vertex on the corner face's diagonal, outside it the gap row on three vertices); the column heights the upright limb is read on are where the columns lie, after the gill V's bend; nothing round the eye (what stands there is the form's own soft tissue, EY7: a ring of the cage's own kept the eye patch out of the bake); maxilla: the row behind the upper lip's fold. Gap `GAP_W` 0.15 % SL wide, `GAP_D` 0.25 % SL deep (`B.sink`, applied after the snap), and never more than `finish.SINK_SHARE` 0.5 of the way to the first surface under it; a row left with a gap under `GAP_MIN` 0.1 % SL is laid without it, or not at all (`plates.settle`). A gap row takes its margin's gill cover weight (`pose.cover_weights`). Registers `B.sharp` (cage.json `sharp`; the exporter marks them sharp), `B.sink` (`sink`), `B.plates.rows` (`plate_rows`) |
| `mouth.lip_rows` | lips as geometry: loop 1 round the mouth is each lip's crest (`form.LIP_CREST` 0.4 lip heights off the mouth line), loop 2 the fold behind it (sharp), loop 3 the bevel top of a plate behind the fold | the rows are the slit's own outline moved out over the skin (`lip_ways`: square to the lip, turning evenly round the corner) and the columns stand on each at the shares they have on the lip, so they fan evenly round the mouth's corner; the loops behind are evened without ever turning a face over (`ease`). (To 25 Dec 2026 each column aimed at a column of the head ring, and they crowded on one side of the corner: 13 of 32 species folded there.) Laid only where the lip loop follows the mouth line (`LIP_SAG` 0.35 lip heights) and the rows are not cramped (`LIP_SPACE` 0.5) and turn no face over, and kept only where they cross no more at rest than plain loops and open to the record's gape as cleanly (`cage.build_cage`, `gape_faults`), else plain loops and lips in the bake only (reported: `LP1_lip_rows`). The form's lips are flush with the traced outline: the fold is cut in behind the crest (`form.LIP_FOLD`), nothing is added outside |
| `teeth.jaws.*.rows[].crown` | what a row's teeth are: none = cones, `incisor` = flat plates, `villiform` = a band of minute teeth | a band has no solids: a pale, grained strip along the gum on the lining's own map (`blender/interior.py` `tooth_band`, `VILLI_WIDE`, `BAND_IVORY`). (Drawn as the record's 20 to 40 slender cones a flashlight fish had a deep-sea fish's needles, 25 Dec 2026.) |
| `mouth.SnoutChart.set_seam`, `turn`, `mouth.loops_cross` | the chart's angle is turned so the mouth line runs one way from tip to corner | only for a line that hooks across the loops (a steep mouth in a deep head: the damsel's torn corner): the loops are laid on the chart as it lies, and it is turned and they are laid again if they reach `SEAM_CROSS` (a third of the closed lips' gap) into the other lip. Every other line is charted as it lies |
| `spans.py` | a row where one cell would span a whole swell of the skin (`SAG`: an edge cuts at most 0.5 % SL under the skin) | cut through the strip of cells at the skin's highest point, closed in a triangle at both ends |
| `small.py` | nostrils: a pit in the skin cell under each record nostril (`nostrilA` / `nostrilP`: u, y, r, depth), both sides | rim of 8 vertices on the skin at the record radius, floor ring sunk by the record depth, both sharp; the rim keeps `NOSTRIL_ROOM` 1.35 radii off its cell's edges (the centre moves toward the cell's middle, by less than 1.5 radii); a cell that carries another feature's rows (or a corner on the eye's soft tissue loops, `openings.eye_tissue`) or is too small leaves the nostril out (reported: `NO1_left_out`) |
| `template.build_tail_edge` + `form` tail close | the body's end closes onto the caudal fin's plane: over `form.tail_run` (at least `TAIL_RUN_MIN` 6 % SL, the shortest run whose area steps stay under 0.8 x `TAIL_STEP` 15 % of the window's first section per 0.5 % SL and whose outlines fall no steeper than `TAIL_SLOPE` 1.2) the half-width blends to `HW_MIN` and the half-height to `TAIL_END_H` 0.45 of the traced (smoothstep), on rings no more than `template.TAIL_RING` 1.5 % SL apart (the last band `TAIL_EDGE_RING` 0.5 %); the last ring is a welded trailing edge (no pole cap) and the caudal root lies `fins.TAIL_ROOT_DEPTH` 3 % SL inside it | ended at the traced width it was a blunt disc round a fin with no thickness; closed over one ring band (`TAIL_CLOSE`, 0.7.0) it was a boxy stub with a pole cap (critique r0 fault 2); the trailing edge is sharp by design |

### The skin UV (`uv.py`)

Each half of the skin is flattened from the cage as built, not from the loft's unrolled chart: Tutte's map (the half's
longest border on a circle, every other vertex at the mean of its neighbours) cannot fold, and SLIM (symmetric Dirichlet,
free border) then takes it as near to its true shape as a flat sheet allows. Gill slits are welded shut for the
flattening (the cover flap overlaps the body lip by design). The island is turned to the side view and both are packed at
one scale, the right island exactly half a texture below the left. The unrolled (length, arc) chart is still where eye
blocks are sized; as a UV map it folded on all 28 traced records (a midline vertex written as theta 2 pi went to the
belly on the left island only; midline faces of deep heads sheared past their neighbours; mouth loops live on another
chart), so SLIM, which needs a fold-free start, never ran on them.

Texel density by body area (4 Dec, Gary's Ptex idea): SLIM flattens toward a rest shape whose head, ahead of the gill
opening, is scaled by sqrt(`FACE_TEXELS`) (2), so the face, the focal point, gets twice the trunk's texels per SL^2, ramped
over `FACE_RAMP` behind the gill opening. P5 measures stretch against that intended density (`uv.area_weight`); TX1 checks
the face got it (median texels per SL^2, face over flank, at least 3/4 of `FACE_TEXELS`).

### The coat (`coat/grown.py`, `maps.py`)

The record's `paint.marks` of kind `grown` grow by Gray-Scott on the skin (Paint round 11's `grow_rd.js`, maths unchanged; its draw is local since 5 Dec: the
sample and seeds come from each triangle's and point's own place, so a head round leaves the flank's sample, CT6). A layer
with `fins: true` solves body and fin cards together and paints the fin atlas (absent = false: the record says which fins
carry the marks). Soft layers are budget-neutral (r11b): the gaps pay for the marks in luminance, keeping their hue, so a
region's mean value is its own and a finer tier cannot change the squint (`budget: false` = add-over). A layer's measured
`lab` (pooled photo read) beats its cell stand-in, as the ground's does; a layer's `regions` (head/belly/fin) override the
defaults. Checks: CT1 every fin has its own record colour once any is measured (a single `dorsal` covers both dorsals), CT2
face calm (unoriented classes: mark cover within 3 eye radii at most the flank's; `areas: false` or `regions.head.calm` 0 is
listed), CT3 a fins-true layer reaches the fins, CT4 the built head/flank mark share lies in the record's measured
`head_over_flank` range. `coat_stats.json` holds the numbers.

### The underside of the head

Two Vs show from below, both from the record:

| V | Record fields | Rule |
|---|---|---|
| lower jaw | `jaw.dentary`, `jaw.mandibleLow` (DEFAULT: mouth tip to jaw joint on the skin; inner edge at half the width, meeting at the chin) | form ridge per ramus: between the dentary line seen from the side (at least 0.6 % SL under the mouth line: it stays under the lips) and the mandible's lower edge seen from below, out to the jaw joint; thickest midway, nothing at either line |
| gill | `skeleton.gills.preopercle` (ended by the form where the cheek turns under the throat, `PREOP_CLEAR` 20 deg: past it a side view cannot place it), `skeleton.gills.opercle.margin`, `subopercle` (down to the cover's lower corner, where it turns to run more forward than down), `interopercle` (front end = apex; DEFAULT jaw joint x), `branchiostegals.th0, dth, n` (DEFAULT -70, 9, 6) | seen from below the free edge runs from the corner to the isthmus at the apex, at a share of the head's half-width that falls evenly (a straight V on an evenly tapering head); it keeps 1.2 % SL of skin (or half the half-width) to the midline, so the two openings never meet on a keel; isthmus half-width = half-width x sin(90 + th0); a cover whose corner lies above the membrane's top ray (wider than half-width x cos(th0 + (n - 1) dth)) has no free membrane and keeps a side slit (puffers, triggerfish, filefish). The slit's ring is the one nearest the mean x of the whole free edge, ventral margin included. Form: the gill cover's free margin runs on along that line (one plate with the opercle), bevelled, fading out toward the line from the preopercle's front to the apex. Cage: the slit's ventral leg on the same line. Pose: the membrane takes the cover's weight and the flare swings it about the line from the opercle hinge to the V's apex |

The branchiostegal angles are read round the section scaled to its half-width (0 = flank, -90 = ventral midline); `t0, dt, u1,
du` place the rays inside the head and are not used. The record has no field yet for membranes joined to the isthmus (gobies,
blennies): those get a V like the others.

### The eye and the head round it (`form.py` `_orbit`, `_tissue`)

| What | From | Rule |
|---|---|---|
| the dark of the back over the face | `paint.ground.face` (0..1, default 1): the share of the way up from mid flank to the back that the top of the head wears | many fish leave the back's tone at the nape: a clownfish's brow is its flank's orange (`maps.face_height`; the coat ground and the skin's countershade both read it) |
| the brow's colour down to the mouth | `paint.ground.to_mouth` (0..1, default 0): how far the skin over the mouth, in front of its corner, counts as the brow's | on a silver fish the silver begins at one height; the snout is thin and low, so the upper jaw wore the belly's mirror, a white smear over the lip in the sun. Living jacks are the brow's grey green to the lip (`maps.over_mouth`) |
| eye aim | `skeleton.eye.aim {up, fwd}`, else the elevation of a measured `skeleton.eye.gaze`, else the head's skin ring less 7.5 deg (DEFAULT `AIM_BELOW_SKIN`), kept in -6..12 deg up and 4..26 deg forward | the globe sits in the skull: its aim is its own, not the skin's. The eye's plane is square to the aim and touches the loft at the rim's outermost point, proud by `eye.bulge`; where it cannot lie inside the top view the aim gives way toward the skin (still inside those ranges when the record states no aim), only as far as the misfit shrinks; what is left is the furrow |
| swelling round the rim | `eye.bulge`, `eye.groove`; DEFAULTS `SWELL_REACH` 1.6, `SWELL_SLOPE` 0.75, `SWELL_MAX` 3.0, `SWELL_FILLET` 0.1 eye radii, `ROOF_EDGE` 0.25 | the skin leaves the eye's plane at the rim with the plane's slope, turns within `SWELL_FILLET` onto a run-out from the rim's own height (so it stands nowhere higher than at the rim: carried over the whole run the plane raised a brow bump over each orbit, export r8) and has joined the record's loft 1.6 eye radii out, where the scans' skin ring begins. Where the swelling stands high (the brow of a high eye) it runs out further, no steeper than 0.75, as far as the scans' band lets the ring fill. Under the dorsal outline it closes as a roof with a round edge. It only changes a section's width: the side and top outlines stay the record's |
| a shelf of skin over the eye | `eye.brow` {`over`: how far its edge lies down over the ball, `high`: how thick it stands on it (both eye radii), `turn`: degrees the edge rises toward the snout}; unsaid: none | a boxfish's and a cowfish's eyes lie under a soft shelf with a nearly straight edge that covers their top (Gary, 28 Dec: "the brows are a tiny bit more pronounced and cover the top of the eyes"); it is skin, it never moves (`cage/near.py orbit_skin`) |
| how far cover and head go | `jaw.linkage.cover` (deg; unsaid 23), `jaw.linkage.skull` (deg; unsaid 10) | a boxfish's head and gill covers are one shell: its slit opens a crack, its head does not lift (`pose.flare_of`, `head_clip.reach`) |
| a belly with plates of its own colour | `plates.zone.h` [[x, low, high], ...] | the same bony plates as the flank's, run on, but only between two heights (`coat/plates.py`) |
| soft tissue on the orbit's margin | `skeleton.eye.orbit` (the bony orbit's radius: where the roll's crest lies, kept in `ORBIT_NEAR` 1.2..1.3 eye radii); DEFAULTS `ORBIT_TISSUE` 0.05 eye radii, `ROLL_RAY` 0.5 | a low roll of skin round the eye, part of the loft: nothing at the rim (the rim stays on the eye's plane), highest on the orbit's margin, nothing again as far outside it (sin squared), and thinned with the swelling it rides on. Its crest stands at least a fifth of the eye's radius off the rim (nearer, 0.05 high is a ridge: 0.79 steep at a tenth, on 11 of the board's 37 fish). It is no taller than the loft carries it (`form.roll_room`): the loft's skin is met once along a ray from a section's centre, and on a thin deep head with a high eye a roll 0.05 high turned the skin back on such a ray (a jump in the loft, FM1's crease 46 deg on the moorish idol, 22 on the surgeonfish); there it takes half the room the rays leave (surgeonfish 0.035, moorish idol 0.006: none to speak of). A nostril is not cut into the roll's own cells (`cage/small.py`: laid in the cell outside it, or left out). Ported from the old Eyes work's orbit (v9-v12 `EYE_ORBIT`: the cushion, "the eye stands out of a swelling, not a hole", and its collar `EYEORBRING` 0.15 eye radii high, 0.225 out, 0.16 wide): the collar's place and width, a third of its height, so the cornea (0.147) stands proud of it; at the old height the eye lay level with it, in a crater. The eye patch's loops 3 and 2 lie on its crest and its outer foot where a spoke has the room (`cage/eye.py` `ORBIT_FIT` 0.42 of a spoke at most; an eye whose shortest spoke leaves under `ORBIT_FIT_MIN` 0.25 of the room keeps even loops), smooth: the bake carries the roll's round. 0.7.0's first head round laid this ring as a bone plate of the cage's own (a sharp margin, a gap sunk behind it): 20 straight edges, "a faceted bezel ring", and the bake had to be kept off every face that touched the sunk loop: a flat, darker patch of skin round the eye with the patch's own outline (ceiling read 5 Dec) |
| the head round the eye | record sections; scans' line `RING_LINE` (skin ring up = -57.4 + 103.8 x eye height) or `skeleton.eye.skin_up`; DEFAULT `RING_HOLD` 7 deg | the skin ring (best plane of the skin 1.6-2.4 eye radii out) is the record's own. A head whose ring lies more than 7 deg over the line (it falls away round the eye) is turned back to it; a head the record draws flatter than the line keeps the record's shape |

Checks: EA3 (going out along a spoke the swelling never stands more than 0.03 eye radii over its height at the rim), EY7 (the eye's surround is the form's own: every loop of the eye patch on the form, none sunk, none sharp; the roll 0.03..0.06 eye radii high where it stands tallest on the margin, or what the loft's rays leave it room for where that is less, nothing at the rim, no steeper than 0.6, at most 0.7 of the cornea's height), EY8 (after the export: round the eye the normal the engine lights, from the mesh's normal and tangent and the normal map, lies as near the form's as on the head round it, and the occlusion is the head's; planted with `CREATURE_PLANT_BAKE_FAULT=eye_patch_kept_out_of_the_bake`), EA1 (ring no more than 8 deg over the line, and not filled by the builder to more than 8 deg under it: `EA1_flat_by_record`
lists the heads the record itself draws under the band), EA2 (aim in the scans' range, rim seated within 6 deg of it), FM1 on
sections through the swelling (`FM1_orbit_crease_deg`, gated). `cage.json` `form_rules.orbit` carries the numbers.

### The eye itself (`cage/eye.py` shells, `eye_look/`)

Two shells an eye, no more: `eye_iris_<L|R>` (the iris with its pupil and the lens's dome, opaque: it is also the eye's
wet surface, and the lamps' highlight lies on it) and `eye_cornea_<L|R>` (clear but for a soft fallback glow and the
limbus's shade, alpha blended). What the eye looks like is in six maps on the eye's own disc and in the iris shell's
normals, not in mesh (Gary 4 Dec: "use eye work from earlier, but make it more lightweight").

| What | From | Rule |
|---|---|---|
| rim vertices | cage eye patch; DEFAULT `RIM_STEP_MAX` 36 deg | no step between two rim vertices round the eye, as the side view sees it, is wider than 36 deg (a wider one is shortened, the others share the difference; a rim already round stays as its patch laid it). The skin's rim in the glTF is that polygon: two vertices 60 deg apart cut a flat 13 % of the eye's radius off the round eye |
| the opening | the built rim | centre = middle of the rim polygon's area in the eye's plane, radius = its perimeter-weighted mean. The plain mean of unevenly spaced rim vertices lay 0.2 radii off the middle and round shells of the mean radius left an open crescent in the socket (grouper, ceiling scores 4 Dec) |
| optics | record eye `axial`, `lens_ED`, `pupil_ED`, `orbit` (DEFAULTS `EYE_AXIAL` 0.704, `EYE_LENS_ED` 0.405, `EYE_PUPIL_ED` 0.484), `skeleton.eye.pupil`; `IRIS_SEAT` 0.03, `WINDOW_DOME` 0.05, `WINDOW_GAP` 0.05, `CORNEA_SAG` 0.04..0.15 | lens placement as the old lens work (EYELENSOPT): lens ball through the pupil, aphakic gap where the pupil is wider than the lens. The cornea is the old v11 flat window (EYEWINDOME): 0.05 eye radii over its rim, or the lens front plus the gap where that is higher, and never over 0.15 (the scans: centre minus rim 0.04-0.11 on all 8 scanned fish). An eyeball whose lens would stand higher sits that much deeper behind its opening (`globe_sunk_R`). Up to round 1 the window was as high as the globe's own front, 0.25-0.30 on every record: a bubble eye |
| pupil size | `skeleton.eye.pupil` (pupil radius / visible eye radius, read on photos: a number, or a block `{value, range, n, _origin}`), else `pupil_ED` x the globe | the stated pupil is the pupil built and has a provenance row (`pupil size`). It is held wider only where the lens itself stands through the iris's plane wider than it (`EY2_pupil_held`), and never over 0.8 of the eye. Up to round 2 it was held 2 % wider than the whole lens: a pupil read as 0.47 of the eye was built 0.52 to fit a DEFAULT lens. (`paint.eye.pupil_r` is not read) |
| shells | `IRIS_OVER` 1.03, `LIMBUS_OVER` 1.12, `CORNEA_MAP` 1.3, `SKIN_CLEAR` 0.012, `RING_MAX` 20, `IRIS_RING` 8, `PUPIL_RING` 1.16, `LENS_RINGS` (half the foot's angle, 8), `LENS_FOOT` 25..80 deg, `CORNEA_RING` 20 | iris: its root ring follows the rim vertex for vertex under the skin's edge (an even 20-gon round the widest rim where the rim has more), then FLAT to a ring of 8 round the pupil (1.16 pupil radii: its straight edges pass 1.07 from the middle), one ring on the lens's ball and the lens's front: a low dome, the one part of the eye that is a silhouette, and only where the eye is seen from its edge. Inside the ring round the pupil the shell's map is the eye's own plane, so the pupil's drawn edge is a circle on the eye and an ellipse from the front and from above (`EY3_pupil_off_round`, `EY3_pupil_lift_R`); outside it the map follows the rim as built, an oval about the eye's axis. Up to round 2 that ring was the lens's foot, inside the pupil: the drawn edge lay on the oval map, 5 % off round on the trevally, in flats ("a faceted edge with a straight chord"). A single cone of 8 from the pupil's edge read as a black diamond (round 1); an iris running down to the lens as a funnel (17 deg) bent the drawn edge (round 2's first build). Cornea: one fan to its apex from a ring with a vertex on each rim vertex's spoke (an even 20 where the rim has more), so the skin's edge lies on the cornea's map as a polygon in the rim's own circle; it is clear at its edge and has no outline. Triangles = 2 x rim vertices + 32 an eye, at most 72 |
| wet facing | DEFAULTS `WET_DOME` 14.5 deg, `WET_LEAN` (16, 4.5) deg | the iris shell's NORMALS are the eye's wet facing: the window's own low cap (14.5 deg at the rim: a cap 0.13 eye radii high, the scans' range), leaned to the front and up. The shell is flat and opaque, and only an opaque surface can carry a lamp's highlight in core glTF (a blended film's is cut to its alpha in an 8 bit frame). The flat disc is lit as that dome, in grey too, and the scene's own lamps make the highlight on it: soft-edged, and it moves with the view. The lean (art direction, where the old shine's sun stood) puts a key lamp's highlight at the pupil's upper edge and a fill lamp's mirror point at the rim or past it: one highlight. Round 2's normals were the eye's axis: "a flat disc" in grey, and the highlight had to be drawn: "a sticker" |
| iris pigment | `paint.eye.look` over `paint.eye.iris`, `iris_ring`; DEFAULT = the designer's own defaults on the record's iris colour; DEFAULT `EYE_STYLISE` 0 | the old Eyes work's iris designer, run unchanged through node (`iris_designer.js`, md5 29d327e0...): radial fibres, crypts, collarette, flecks, pupil ruff, dark limbal rim. Mirror share (the argentea) goes to metal x the shine set's reflectance (`eye_shine.js`, md5 e0027a2e..., unchanged), not into the paint. The designer's colour gain is "by need" (`look.stylise`): a record that states none gets none, so the iris keeps the record's colour (the full gain turned every khaki iris a saturated lemon). The iris maps are as large as the body's (to 1024; the cornea's half that) |
| eye paint provenance | `paint.eye`, `paint.eye._about.photos`; `EYE_PAINT_TEMPLATE` | eye paint that is no measurement of the record's own fish is flagged and used as it stands, never replaced by an invented one: no `paint.eye.iris`, or the record generators' template values (one other fish's photo medians) with no photos of this fish named. The flag is a provenance row (`paint.eye`, source UNMEASURED), `eye_look.json` `paint`, check row `EY4_paint` and the material's extras |
| wet surface | DEFAULT `WET_ROUGH` 0.14 | ONE smooth surface over pupil and iris (roughness 0.14). The iris's own roughness (the shine set's platelet spread, 0.5, up to round 2) laid every lamp over the whole iris as a pale veil: "the outer iris goes milky and fibre contrast drops" |
| pupil | `paint.eye.pupil` (DEFAULT `EYE_PUPIL` #05080c), `paint.eye.look` shape, notch, oval; DEFAULTS `PUPIL_PAINT` 0.4, `PUPIL_FIT` 0.95, `LENS_GLOW` 0.02, `LENS_TINT` 0.5, `LENS_SIDE` | a dielectric (its 4 % makes the lamp's highlight white; round 2's rough black metal swallowed it: "a hole or a decal"), in the record's pupil colour as paint (0.4 of the colour read on photos: lit, paint comes out about 2.5 times its own colour). In it the lens: no disc, no step, but a faint pale glow on the side away from the light, thinning to nothing at the lens's edge; where the pupil is wider than the lens the gap stays dark (aphakic). A round pupil's edge is drawn round at the record's radius: the designer is asked for one 5 % smaller and its per-seed wobble lies inside (no jitter; the wobble read as "a faceted edge"). A pupil with a shape of its own (slit, U, W, a stated notch) stays as the designer drew it |
| highlight | the lamps; fallback DEFAULTS `GLOW_AT` (0.42 eye radii, 105 deg over the snout's direction), `GLOW` (0.4, 0.17) | the highlight is the scene's lamps' own, on the wet facing. For the views in which no lamp stands at its mirror point the cornea carries ONE soft glow, drawn and lit as paint: a gauss, two fifths of white at its middle, no edge (in the rubric's grazing shot no lamp answers and the glow is all that shows of the window: round 3's fifth came out there at 52 to 55 of 255 over a pupil at 11 to 13, a matte disc; two fifths at 92 to 96). It is a mark on the window, which stands 0.15 eye radii over the iris: all a clear window shows of itself in core glTF. Art direction (a cornea under water mirrors next to nothing). The cornea itself mirrors no lamp (roughness 1): a film's highlight is cut to its alpha (round 1: two or three soft blobs). Round 2's drawn highlight (a crisp bar at 0.95) read as "a hard-edged flat white capsule, the same on both species, that does not move with the view" |
| limbus | `paint.eye.ball`; DEFAULTS `LIMBUS_IN` (0.03, 0.15), `LIMBUS_OUT` 0.04, `LIMBUS_COVER` 0.95, `LIMBUS_LUM` 0.006 | a crease in shadow where skin turns into eye, nearly black in the eyeball's own hue (lit as paint, the eyeball's colour at a third read as a rubber ring). At full cover exactly where the skin's rim polygon lies on the cornea's map (`uv.rim_in`..`rim_out`: as wide as the polygon's corners are deep, 3.5 % of the radius on the trevally, 5.4 % on the grouper), so the eye's outline is round both ways; it thins to nothing 0.04 radii out on the skin, inside the cornea shell's own straight edges, and on the eye it is the brow's shadow: it reaches 0.15 radii in at the top, 0.03 below. Round 2's limbus was one even band of the eyeball's colour, 0.14 radii inside the rim to 0.10 outside: "an eyeliner ring, painted on, dark in grey"; round 1's was skin coloured: a pale gasket ring |
| eye rim in the body bake | `blender/export_glb.py` | the rim edge between skin and orbit lining is sharp, as the lips are: smooth, the rim's vertex normals leaned into the socket and the bake wrote a counter-lean ring round every eye |

Materials are core glTF 2.0 only (base colour, alpha blend, metallic-roughness, normal, occlusion): Godot 4's importer reads
no clear coat, transmission, ior, specular or iridescence extension. What needs a shader of its own (hue drift with the
view, platelet glints, a mirrored water window, refraction) rides as data in the materials' `extras.alien_ocean.eye`
(shine set, wet surface, lens, glow, limbus, ior 1.376 in water 1.333).

An eye with a clear ball (a style's `eye.dome`): level 0 carries that ball too, with 24 points a ring (`cage/eye.py plain_dome`, 72 triangles, no cornea
over it), because the engine draws every such eye as seen through its ball. Until 1 Jan 2027 level 0 kept the flat iris shell: head-on the pupil slid to
the front edge, and a ragged black ring stood round it. A fish gets this with its next export, no new paint.

Triangle budget (EX8): the old eye was 37,440 triangles an eye; the maker's first port 126 (252 both, 3.0 % of LOD0); now
2 x rim vertices + 32, at most 72 an eye and at most 3 % of LOD0 for both (hero trevally 72 an eye, 144 both, 1.7 % of
8,432; grouper 60 an eye); from LOD1 on the far LODs draw one flat disc an eye (16 triangles, `blender/far_lod.py`).

Checks: EY2 the cornea is the scans' flat window (0.04..0.15 eye radii over its rim, lens under it) and a stated pupil is
the pupil built (within 2 %, unless the lens holds it); EY3 the shells close the socket on every fish (cover of the rim >=
1.005 on every spoke, iris root under and cornea edge over the skin's edge, centre within 0.05 radii of the opening's
middle, no rim edge cutting more than 0.08 radii off the circle), the iris is no funnel (root within 0.08 radii of the
plane of the ring round the pupil), the ring passes 1.02 pupil radii out or more, the shell under the pupil's edge stands
under 0.03 radii over the plane, and the record's pupil circle on the map is round on the shell within 1 %; EY4 the iris
is the designer's (fibre contrast, no even tick ring, colour zones, dark limbal rim, black pupil), a round pupil's edge is
round within 2 %, the iris keeps the record's colour (pigment saturation within 0.05 and hue within 10 deg of the record's
unless its look asks for gain) and has a map as large as the body's; `EY4_paint` names unmeasured eye paint; EY5 pupil
and iris are one smooth wet surface (roughness 0.08..0.22, the same on both), the pupil a dielectric with no step in
roughness, metal or facing and with the lens's glow (there, and with no edge), the cornea is clear over the window,
mirrors no lamp and carries one soft faint glow in the upper half (cover 0.3..0.5, no edge), the limbus covers the
skin's polygon (alpha >= 0.8), is nearly black, no more than 0.06 radii wider than the polygon is deep, reaches at least
1.5 times further in at the top than below, and is clear along the cornea shell's own edges; EY6 the wet facing is one
smooth cap, 8..17.5 deg at the rim, leaned to the front and up by 0.9..1.4 of that; EX8 budget, EX15 eye materials are
core glTF with their extras, P6 eye-rim texels do not lean, EY8 the skin round the eye is shaded as the form (see The eye
and the head round it). Each has planted faults in `checks.planted` (round 2's eye
among them: the flat facing, the black metal pupil, the 0.5 iris, the drawn sticker, the even band, the ring inside the
pupil, the designer's pupil wobble, the widened pupil).

Prior work: Eyes v11c/v12 (`plans/handover/eyes.md`; `plans/blueprints/merge/leveroff_21nov/S5_eyes/parts/`), lens
placement EYELENSOPT, the v11 flat window (EYEWINDOME 0.05, scan target centre minus rim <= 0.15), the look's own stylise
("colour gain by need"). Not ported: the 37,440-triangle mesh, the viewer's shine shader (water
window, glint flakes, hue drift: carried as extras), per-fish iris variation, eye joints, lids.

Designed creases are registered where they are made (`rolls`, `junctions`, `commissures` in `cage.json`), so the fold
check can tell a designed crease from a fault.

## Checks

**Silhouette first (SIL1, Gary 27 Nov).** The built fish seen from the side (skin plus dorsal, anal and caudal fin cards,
holes filled) must overlap its traced reference outline by IoU 0.90 or more, for the whole fish and for the head alone
(in front of the gill cover's rear edge), before finer anatomy counts. The reference is
`silhouettes/<record name>.json` beside the record (or its parent folder, or `CREATURE_SIL_DIR`):
`{"source": "<photo>", "traced_by": "...", "side": [[x, y], ...], "side_body": [[x, y], ...]}` in the record's SL units
(snout at x 0, standard-length end at x 1, y as in the record outline; `side_body` is optional, without fins). A record
with no traced reference fails SIL1 with the note "no traced reference silhouette yet". `silhouette.overlay` draws built
(red) over reference (blue).

**Front and top (SIL2, Gary 28 Nov).** The side view cannot see girth, the cross-section's shape or head width. The same
reference file may carry `"front": [[z, y], ...]` (head-on: body and median fins, no paired fins) and `"top": [[x, z], ...]`
(from above: body only), in SL units; each must overlap by IoU 0.90. The cross-section itself can be traced:
`outline.sections: [{"u": <record units>, "w": [[s, w], ...]}]`, half-width share w (0..1) at normalised height s (-1 ventral
edge, +1 dorsal edge), blended linearly between stations. Without it the section is the default (two half superellipses
from nUp/nLo, widest at mid-height, listed as a DEFAULT row) and builds byte-identical to before.

**Traced fins.** A median fin (or the caudal) may carry `edge`: its free outline from the photo, in record units, from
where the leading edge leaves the body to where the rear margin meets it (dorsal and anal front to back, caudal top to
bottom). The fin card then spans its root and that outline, with a Winslow grid between them so swept lobes and filaments
follow the photo instead of being cut by straight rays, and no cell folds over behind a lobe. Without `edge` the card is guessed from `h` and `lean`.
`silhouette.fin_edges(ref, rec)` reads these outlines off a traced reference for the tracer to write into the record (the
record stays the only build input, the reference stays the test) and lists fins whose outline meets the body far from
the record's root ends. On the 28 traced drafts (27 Nov): SIL1 passes 3 with guessed fins, 24 with traced outlines; the
other 4 have record fin roots that disagree with their photo.

**Traced paired fins** (`skeleton.pectoral` / `skeleton.pelvic`: `edge`, the side-view outline from the first root round the
tip to the last root, and `base_line`, root to root). The outline is the fin's own shape (flat in the photo's plane:
trace reach over record `length` is 1.01 in the median of the 31 traced fins; a fin standing 30 deg out of the photo
would read 0.87), so the builder (`fins.paired_sheet`) keeps every length on it and only poses it:

| Step | Rule | From |
|---|---|---|
| fair | the outline loses the trace's jitter, ends and tip held | DEFAULT `EDGE_FAIR_TOL` 0.4 % SL over `EDGE_FAIR_LEN` 5 % SL |
| grid | columns run as rays: first column the leading edge (first root to the farthest free point), last column the last ray (where the rear edge stands on the root line, as far as it runs on without turning away, at most `PAIR_LAST` of the rear edge), top row the margin between them. Rays are straight (a Coons patch of the four sides); where they would cross, as little of Winslow's grid (`fins.winslow`) as clears the fold (`fins.quad_grid`); a last stretch of outline lying on the root line is not free edge | `EDGE_RAYS` columns, `PAIR_BASE_ROWS` 3 + `PAIR_ROWS` 5 rows |
| fold | the fan closes about the first root, base held, until the leading ray stands no further from the base than the record's rest angle (a specimen photo shows the pelvic fin erect); never opened past the photo | record `sweep[0]` (pelvic: deg below the belly line; pectoral: 90 + deg above the body axis) |
| hinge | the sheet turns about its root row by the record's `out`, but no further than puts its tip `PAIR_STAND` 5.5 % SL off the root's plane (the record `out` is one estimate on 26 of 28 records; the one read, snapper, gives 5.4). On the flank the turn is spread over the fleshy base so the fin leaves the skin along the skin; under the belly it turns at the root (`PAIR_UNDER_TURN`). A blade that would pass through the body swings further out until clear (at most `PAIR_OUT_MAX` 85) | record `out`; base depth record `baseBand.w`, DEFAULT `PAIR_BASE` 0.12 of the reach |
| rest (pectoral; critic loop round 2) | the fin is draped on the body: each point of the flat sheet is laid on the bare skin under it and stood off it along the skin's normal by one smooth profile of its depth (`fins.rest_offset`): over the base the rays turn to the rest angle, keep it out to `PAIR_EXIT` 2.5 x the base's depth, then rise as the square root of the depth to `PAIR_HUG` 3 % SL off the skin at the tip; every ray keeps its length. Rest angle = record `out` clamped to `PAIR_REST_OUT` 18-25 deg, lowered a degree at a time (not under 18) until the exit stands no further off than the tip will and the fin stays within `PAIR_WIDE` 1.3 x the body's widest half-width seen from the front. Laid point by point with clamps (round 1's hug) the fin lay 2-5 deg off the flank (a sticker); clamping a steeper fin creased it 30-75 deg | record `out`; DEFAULTS |
| untraced pectoral | its outline is drawn from the record (`record.synth_pectoral`: one ray per sample from its root on base + span, at its sweep angle and length x prof) and built by the same sheet builder. The record's sweep is the specimen's erect fan: at rest the rays turn back toward the body axis, each about its own root, one factor for all (the rays below the axis fold on until they clear the belly), until the fin is no taller than `PAIR_TALL` 0.6 x the body's depth (fitted to 0.93 of it) and no tip lies off the side outline. The old guessed card stood the erect fan out at the out angle: ears in the front view (critique r1, snapper and grouper) | record `base`, `span`, `length`, `sweep`, `prof`; DEFAULTS |
| seat | root row on the skin at the base line, `ROOT_SINK` 0.4 % SL under it; a base drawn on the underside (skin facing down more than sideways, or the belly line itself) sits `PAIR_GAP` 0.6 % SL to its own side of the midline, the fin moved there as one piece; over its base a flank fin lies `PAIR_LIFT` 0.1 % SL off the skin | DEFAULTS |
| insertion (all traced paired fins) | the rays fan from a short insertion (HP-FINBASE-1): the root row is drawn onto its leading `PAIR_INSERT` 0.4 x the fin's widest width (never under `PAIR_INSERT_MIN` 0.5 of the traced root), every ray leaning from its place there to its own traced tip, by an even share all the way up (25 Dec 2026: up to then the fin widened to its traced span over the first 0.35 of the ray, and a belly fin stood on a peg with a shoulder over it); depth into the fin is still measured from the traced root row. A stiff blade: where the short insertion would crease it past `PAIR_STIFF` 25 deg (the corner behind it held down by the hug on a narrowing flank), the insertion widens a tenth of the root at a time. In the atlas both root corners are cut round (`PAIR_ROOT_ROUND`, `PAIR_ROOT_DEPTH`) and the base fades in from the skin over `PAIR_ROOT_FADE` 0.06 of the rays. Tried and dropped: a lobe lifted off the skin on the sheet (any visible height stood the second row 25-45 deg off the skin, PF4: a fleshy base belongs in the body form) | DEFAULTS |
| cup (flank fins) | past the fleshy base the fin is a shallow scoop: its two end rays stand proud of the membrane by `PAIR_CUP` 0.08 of the width across the rays (old Fins builder FRODPELV cup); the hug is applied again after it. A fin hung under the belly stays flat (cupped, its base read as bent off its blade: PF7). Refused: the leading-ray lift of the old F89 (it stood a sickle tip on edge, PF3, and lifted the pufferfish pectoral off the flank, PF8/PF4) | DEFAULTS |
| web between soft rays (near fins) | the skin of a living fin hangs hardly at all between two soft rays, so its sag and the rays' height there are `SOFT_FLAT` 0.4 of what a spiny part has (`cage/near_fins.py`). At one depth for both a clownfish's side fin read as corrugated card, whatever was painted on it (25 Dec 2026) | DEFAULT |
| root of a side fin (near fins, 29 Dec) | it grows out of the flank: small scales of its own (`fin_foot.SMALL`), the flank's ground colour, one fold with one shade on both its sides (`near_fins.fold_dark`, counted from the line where the foot comes out of the drawn skin, `fin_foot.comes_out`), and the fin's colour coming in strand by strand (`PAIR_FINGER`; between opposite pigments the skin's own blue shows, `pigments(under)`). Under the blade lies its soft shade (`blade_shade`) | `paint.fins.pectoral.root` {lab, reach, soft} = a colour of its own there; `paint.fins.pectoral.foot` {over: [from, to], share of the way up where that colour comes in; bands: [{lab, at, w, much}]}. Say nothing where the root is plainly the flank's colour. Mark word `dense` (0..1): a white band stays solid over a clear back fin |
| a back or belly fin's colour at its foot (near level) | the skin's paint runs up the foot of flesh and gives way to the fin's own half way at 0.4 of it: `SKIN_UP` 0.6 (`cage/fin_foot.py`). At 1.3 it stood up to two thirds, a wall that faces the sun, and drew one hard pale line along a trevally's blue fins. Its shading turns to the side over the first third (`WALL` 0.8) |
| two parts of one back fin | where the spiny and the soft part's bases meet within `FINS_MEET` 0.012 SL the style pushes both alike there, easing to each part's own push over `MEET_EASE` 0.4 of its base (`shape.py`); the ray they share ends on the traced edge where the two traced edges meet within `TRACED_ON` 0.012 SL, else at the notch (`MEDIAN_NOTCH`). With two pushes and a fixed dip a sergeant major's back fin stood torn in two (25 Dec 2026) | DEFAULT |
| a tongue of colour along a fin's rays (every fin, 1 Jan) | another pigment that follows the rays, not the edge: ragged where it begins (`fins.HEART_RAGGED`), broadest at `HEART_WIDE` of its length, round where it ends, with the fin's own rays in it | `paint.fins.<fin>.heart` {lab, rays: [from, to] share of the rays from the foremost, over: [from, to] share of their length (past 1 it runs out over the edge), soft}: the red heart in a moon wrasse's blue side fin, the yellow in the hollow of its tail. A band along the front edge is `lead` |
| rays and membrane (every fin) | each record ray is its own tube along the card at atlas column k / (nr - 1) (`fins.ray_strands` + `fit_rays`; a tube keeps only the card rows it needs to stay within `RAY_TOL` 1 of its heights of the membrane, and the tubes get only what LOD0's budget `checks.LOD0_TRIS` 14,000 (Gary 5 Dec) leaves after body, eyes and cards less `RAY_SLACK` 300: forks only if every fin fits with them, else whole fins (pairs together) cheapest a ray first; a fin left out keeps its rays in the atlas; cage.json `fins.<k>.R`, exported in the fin's mesh): `RAY_W` 0.09 x `RAY_H` 0.07 of the spacing, thinning `RAY_TAPER` 0.6 to the tip; soft rays between the two edge rays fork at `RAY_BRANCH` 0.55, branches parting to `RAY_FORK` 0.22 of the spacing; soft ray tips run `RAY_TIP` 0.015 past the margin; spines `SPINE_THICK` 1.6 x, unforked; soft rays carry dark joints (`RAY_JOINT`). The membrane between rays lets `FIN_SEE` 0.5 of the light through (atlas alpha; the fin material is alpha BLEND, both faces) | DEFAULTS |
| joined median fins | two traced median fins on one edge whose bases are nearer than `MEDIAN_JOIN` 2 % SL share a ray in the gap's middle, `MEDIAN_NOTCH` 0.5 of the lower end ray: one membrane with a notch (grouper, snapper, damsel dorsals), not two cards with a box-shaped gap | DEFAULTS |

The base carries the body's skin colour over the same depth (the fin atlas). A soft fin's free edge runs whole (`SOFT_FRAY` 0: the
ceiling study's 1.5 % fray read as saw teeth along the tail at the 1024 atlas); where a fray is drawn it dips between ray tips
by `SOFT_FRAY` of the ray's length at most, and by no more than `FRAY_GAP` 0.05 of the gap between the two tips on the
card's margin (`fins.fray_depth`): depth by length alone cut V notches as deep where the rays crowd at a lobe's tip as on the
open margin (saw teeth along the tail). The last web of a spiny part that runs on into a soft one hangs only a little (`fins.spiny_edge` `onto`): cut like the others it stood as a step there. Over spines the edge dips by the record `notch` between two spine tips only: a
soft fin's single lead spine has no dip (taken under every spine, it cut 22 % of the ray into a falcate lobe's leading edge: two
prongs at the dorsal tip). The pectoral fin's fleshy base is a plate of the form (critic loop round 2, HP-FINBASE-1; port of the mound parked in
`plans/fish_restart/r7fins/parked/`): `form.fin_lobe` lays a plate under the fin's own flat footprint (the ray grid on the
folded outline, out along each ray to the base band (record `baseBand.w`, DEFAULT `LOBE_BASE` 0.12 of the reach) plus the rise,
never past 0.6 of the ray), the root row moved `LOBE_FRONT` 0.1 of its half-length forward and run `LOBE_OVER` 0.15 past its ends,
and grows that outline outward by the rise's width. Every edge is buried: it rises as a round over `LOBE_FALL` 0.7 of the base
band's depth to its step, `LOBE_FULL` 1.2 x what the fin rises over its base at the builder's rest angle (`fins.rest_offset`,
`LOBE_MIN` 0.3 to `LOBE_MAX` 1 % SL), so the base lies in it with no daylight. The fin is draped on the bare skin and its root
row lies inside the lobe. The plate is flesh (`flesh=True`), not bone: the coat keeps its scales and sheen over it (maps.py; as
bone it came out a bare pad outlined by the scales stopping round it, damsel F3). Tried and dropped in round 2: a free rear margin (a boxy pad with a shiny bevel seen through the
see-through membrane, trevally F3) and a lobe reaching 0.35-0.4 round the root (a glossy dome in front of the fin, the parked
mound's fault). Parked, it was a round mound in front of a fin that lay flat on the flank and read as a separate lump. How each fin was placed is written to `cage.json` `form_rules.paired_fins` (fold factor, out used, traced and
record fan angles, share of the fold-free grid).

**Traced median fins and the tail** (`fins.edge_grid`). An end stretch of the outline that stands on the root row
(`LEAD_STAND` 35 deg or more off it) is the fin's end ray: a lobe's leading edge, a first spine, the tail's two outer
rays; it runs until the outline turns away (`LEAD_TURN` 45 deg off the line from the root). The margin between the end
rays is the top row (corners kept), so rays end on the margin, not on a lobe's leading edge, and a lobe's tip is a corner
of the grid. Before the grid is laid out, what the trace drew under the root row is brought up to it, an end stretch
along the skin (within `EDGE_FAIR_TOL`) is root and shortens the root row, and a tail's trace in front of its root row is
stalk. First and last rays run `ATLAS_PAD` texels into the atlas gutter.

Checks: PF1 each paired fin on its own side of the midline, PF2 its reach is the trace's within 5 %, PF3 no part turned
over (0.2 % of its area at most) and a flat blade past the base: a fin at rest (record `rest`, the pectoral) has no crease
(neighbouring cells within 25 deg; its smooth lay-back along the body is 20-40 deg off its mean plane), any other fin no cell
25 deg off the blade's mean plane (a cup). Planted: the blade folded 40 deg across a row 0.7 of the way out (every fish); the
side-view outline pushed out by tan(out) on traced fins only (a synthesized outline pushed out stays flat, PF2 catches its size), PF4 where it lies on the flank it leaves
the skin at 20 deg or less, PF5 a last ray where the rear edge stands on the root line, PF6 the tip no further off the
root's plane than `PAIR_STAND` (unless the body pushes the blade out), PF7 a fin under the belly has no base hanging
straight down, PF8 a fin on the flank lies along the body (past its base no further off the skin under it than `PAIR_HUG`
2 % SL up to round 1, 3 % now, x 1.25: a flat blade standing off the narrowing lower flank read from below as a needle under the
belly; off the skin is the gap in z or the body's own distance where that is less), GC1-GC3 the gill cover as one skin (critic loop round 4, `checks.gill_skin_check`: GC1 no sharp edge, sunk vertex or flat-shaded wall on the cover or preopercle and no two skin faces over 40 deg apart across the preopercle's rows; GC2 the free edge's fold 0.08-0.30 % SL over the bare body with the bone in front at least 1.5x as high; GC3 the passage seen through the opening from the side, below and behind no thicker than 0.25 % SL on 0.02 % SL z-buffers), FJ1-FJ5 the face from the front (critic loop round 3, `checks.face_jaw_check`, on the cage in the view's own frame): FJ1 no corner
of the mouth line (upper and lower lip, corner to corner through the tip, the rictus's last 1 % SL left out) sharper than 120 deg
over a 1 % SL window, front view; FJ2 no straight stretch of it over 2 % SL; FJ3 no step over 0.5 % SL at the eye socket's rim (the
skin's loops and the shells' edge, a rise steeper than 45 deg); FJ4 the head's top section turns no more than 30 deg across the dorsal
midline over 0.5 % SL each side, cage section and form, from two eye radii in front of the eye to the rigid head's end; FJ5 each half
of both jaws' arcs in plan, tip to widest point, bulges out of its chord by 0.12 of it and its tip is no sharper than 120 deg. Planted:
the V (upper lip as chords), a pinched tip (1 % SL), the eye sunk 1 % SL, a keel (midline raised 0.6 % SL). PB1-PB5 the pectoral at rest (critic loop
round 2, `checks.pectoral_pose_checks`, in the picture's frame): PB1 seen from the front the pectorals widen the silhouette by
1.35 x at most, PB2 where the fin leaves its base (1-2.5 x the base's depth) its plane stands 15-40 deg off the flank under it,
PB3 its tip stands 2-6 % SL off the skin (to its nearest point), PB4 in the side view it is no taller than 0.6 x the body's depth,
PB5 a fleshy base: root row under the skin, the base band within 0.3 % SL of it, the form's lobe at least half its step under
the base; planted: the record's out as a flat blade (PB1, PB3), round 1's rule (PB2), the erect fan kept (PB4), no lobe and the
fin lifted 1 % SL (PB5), FN1 no median fin or tail card folded over in the
side view (1.5 % of its area at most), FN2 the tail's outer rays are its edges (each at least 0.25 of its longest ray).

Cage (no Blender): P2 quad share and corners, P3 manifold, P4 skin on the form, P5 skin UV stretch (against the intended density), folds and overlap (no texel
under two skin faces), CT1-CT4 and TX1 the coat (see The coat), IC1 parts
from the record, EY1 eye size, EY2 cornea window, EY3 the eye's shells close its socket (rim cover, centre, flat rim edges), EY4/EY5 the eye's maps (iris of the designer in the record's colour, a black round pupil with the lens's glow, one smooth wet surface, a soft fallback glow, a thin dark limbus: see The eye itself), EY6 the eye's wet facing (the iris shell's normals a low leaned cap), EY7 the eye's surround is the form's own soft tissue (no sunk or sharp loop round the eye, a low roll on the orbit's margin), EA1 the skin ring round the eye against the scans' line, EA2 the eye's aim, OP1 openings are topology (genus 2, the lips reach both gill slits through interior faces),
OP2 interior inside the body, OP3 no fold outside designed creases, OP4 the throat narrows from the mouth (each cavity ring behind the first oval no taller or wider than the one in front), OP5 the pharynx floor is whole (every gill-hole vertex at least half of `gill.FLOOR_DEG` 40 deg of its cavity ring's perimeter from the floor midline, measured along the perimeter so a compressed fish's tall narrow pharynx reads the same: holes run down to the floor left a midline septum seen through the open mouth as two black tabs, export r8), JW1 the lower jaw is built to the record's width (on the mandible's lower edge as the builder takes it (under the mouth line), from 15 % of the way back from the chin to where the jaw starts handing back to the cheek, the head is at most 25 % plus one skin wider than record jaw.mandibleLow z + `JAW_SKIN`; edges drawn above the mouth line are counted as JW1_edge_lifted, a trace question: the traced oval alone was a box round the jaw, a box step under the lower lip and a ball chin), JW2 the lower jaw is one convex shell (under the mouth line no section turns back on itself more than the bare traced loft does plus `JW2_TOL` 3 deg; JW1 allows the narrowest convex jaw the traced outline leaves room for, counted as JW1_convex_bound), FM1 the body loft is fair (no crease round a section: its normal turns at most 8 deg over 0.005 % SL of arc; no ripple along the flank: at most 1.5 deg rms about a 6 % SL running mean; traced half-widths and section rows are faired within named tolerances first, form.py `fair`; the swelling round the eye is held to the same crease limit on 13 sections of its own), FM3 the snout closes round and the jaw ridge runs on (flat front at x = 0 at most 1.2 % SL tall; tip radius seen from above at least half the traced front's half-height; the lower jaw's ridge at the joint at least half its height just in front), FM2 bone plates have no wall (thickness of bone over the bare body, sampled on the skin every 0.1 % SL, rises nowhere faster than 1.25: a plate cut off square is sharper than the dense form carries and bakes as saw teeth), GP0 no crossing faces at rest, GP1 gape to the record's real gape
(`jaw.linkage.gape`, DEFAULT 30; the two lip tips must part by at least 95 % of the gape angle, `GP1_opening_share`: a jaw weight smeared over the snout opens nothing and crosses nothing) and GF1 gill flare 0-20 deg (cover and branchiostegal membrane together, about the hinge-to-apex line when there is a gill V) add no crossings or flipped faces and leave the eye rims in place (`pose.py`), GP2 at the real gape no skin rides up, GP3 the open throat's underside outline seen from the side has no hump or notch the rest outline lacks (at most `pose.NOTCH_MAX` 0.3 % SL over the mean of the outline 2.4 % SL either side; the throat bar is whole at the hypohyal, `HYOID_FRONT`), UJ1 the upper jaw's linkage (`pose_head.py`, record `jaw.maxilla`, `maxKnob`, `premax`, `linkage`) brings the upper lip's front forward and down with the premaxilla at the real gape (at least `UJ1_MIN` 0.5 of the slide; a record with no maxilla is listed in `UJ1_note`), SR1 stylized range:
gape, flare, body C-bend, S-wave, arch and all of them at once are each swept until the first new crossing, fold
(neighbours turning past 90 deg) or crush (a skin triangle under 10 % of its rest area). The target is what the species
can really do, times 1.3: the record gape (capped at 65 deg); for the body, the muscle strain limit (the inside of a bend
shortens by curvature x half-width, at most 30 %); combo is all of them at once at real size. A pose under 10 deg is not
one the body makes and is skipped (no S-wave for a puffer). The jaw weight is one field in the side view, the same for the skin and the lining under it, framed on the lower jaw's own
line (mouth tip to jaw joint; the line from rictus to joint can be 0.6 % SL long and point anywhere): the lips blend to 1/2 toward
the rictus over the length the corner must stretch (gape x rictus-to-joint distance), but never over more than half the
mouth's length (DEFAULT `HINGE_LIPS`), so the lip tips belong to their jaws; a lens-shaped blend joins rictus and
joint, and the jaw fades out by angle about the joint. The cover weights are the cage's structural rules softened by
neighbour averaging over the skin, with the body lips, eyes, mouth and the throat midline held, and never more than the jaw leaves of a vertex (jaw + cover <= 1, so the export rig skins exactly the stress pose): a slit opens as a lens (the flap
takes the weight of the cover skin it ends, the slit's two ends go with the skin round them, and every passage vertex
follows its own slit vertex, fading to the fixed hole in the cavity wall). Export: P1 triangle budget and LODs, P6 normal map
carries the form (tilt in every third that has scale relief), does not carry the cage's shape (1st percentile of normal z >= 0.8), has at most 2 specks, does not lean on the skin faces at a rim (lips, gill slit lips, eye rims: their middle texel within 10 deg of flat), faces out of the skin everywhere and is the same on both sides (twin texels of the two islands), P7 bones, P8 Khronos glTF validator, EX1/EX2 the exported jaw and gill covers skin into exactly the stress
test's gape and flare (within 0.01 % SL), EX3 interior slot at LOD0, FL1-FL4 the far LODs (`blender/far_lod.py`): one mesh with two surfaces (body_far, fins_far), closed (no lining, no open edge, eye sockets under the flat disc), one shared atlas beside the GLBs (`fish_far_*.png`), caps in the passage's shade, EX4 clips and a closed swim loop, EX5 collision
covers the body, EX6 swim settings in the glTF, EX8 eye triangle budget (at most 72 an eye at LOD0, the far LODs' flat disc of 16 from LOD1, 3 % of LOD0 for both), EX15 eye materials are core glTF with `extras.alien_ocean.eye`, EX9 a lining has the skin's colour where it meets the skin (lips, gill slits: interior map against skin map at every shared vertex, within 0.06 linear RGB), EX10 the wall of the mouth is mucosa (no cavity texel redder than 1.7 x its green: gill red stays in the passages), EX11 the mouth's lining is lit with the mouth open (at least 12 % of the wall behind the lip faces above the occlusion floor, no dither). Each check has a planted fault in `checks.planted`.

**Critic loop round 1 (joins).** The gill cover's free edge is a round of its own skin over the slit (`plates.round_edge`, replacing
`RIM_LIFT` / `open_slit`). Across the edge, the plate's top turns down over a half round. Its radius is half the bevel row's height
over the bare body, and its rearmost point lies over the margin's foot. The rows on it:
- the bevel row at 0 deg;
- a crest row at `ROUND_CREST` 55 deg (`plates.split_lens`, laid between margin and bevel from the margin's second vertex to its last
  but one, so the lens ends stay whole triangles);
- the margin at `ROUND_SKIN` 115 deg;
- the flap's lining tucked under at 180 deg, `LINING_UNDER` 0.15 % SL under the skin.

The body lip lies `SLIT_OPEN` 0.15 % SL behind and `SLIT_SINK` 0.15 % SL under the round, so the opening reads as a dark crease under a
thick edge. None of these rows is sharp. The round comes in from the slit's ends by sqrt(w), and the opening by w: eased by w, the
round's ends were the bare plate's knife flap, and unweighted they were needles. Two changes keep the plate rows' lens ends and
out-corners from becoming needles. Lens ends keep at least edge/`END_ASPECT` 8 off the margin. Out-corner rows lie on the bisector
measured on the skin (3D lengths; in (x, theta) the bisector crossed its neighbours), at least diagonal/`CORNER_ASPECT` 5 off.
- GJ1 checks the head join: no triangle over 15:1 on the body's head faces outside the designed row strips, a round of 70-80 deg
  dihedrals with no sharp edge and at least 0.25 % SL thickness, and no crossings or open edges round the cover's rear.
- PL3 checks that the crest stands at most 0.6 of the bevel's height over the skin and that the lip is 0.05-0.4 % SL behind the
  round on half the rows.

The tail closes over `form.tail_run` (see the table: `TAIL_RUN_MIN`, `TAIL_STEP`, `TAIL_SLOPE`, `TAIL_W_SHARE`). Its last ring is a
welded trailing edge (`template.build_tail_edge`, `B.tail_ring`, `cage.json` `tail_edge`), and the caudal root lies
`fins.TAIL_ROOT_DEPTH` 3 % SL inside the edge.
- TL1 checks that the trailing edge is welded and at most 0.3 % SL off the midplane.
- TJ1 checks the last 6 % SL in 0.5 % slices. Each slice's area may change by at most 15 % of the window's first section. The
  critique's wording, per previous slice, cannot be met by any end that closes to a blade: the end would keep 0.85^12 = 14 % of the
  section. TJ1 also needs no face within 30 deg of +x and the caudal root at least 3 % SL inside the outline.
- A constant-section blade in front of the edge was tried and dropped. It forces the window's area to fall within the other 3 %, which
  is more than 1/6 of A0 per slice.

**Critic loop round 2 (pectoral fins).** The pectoral is built as the real thing: rays rooted in a fleshy base at the shoulder
girdle, posed at rest. An untraced pectoral (snapper, grouper) went through the old guessed card, its specimen's erect fan turned
out by the record's out angle: ears 1.4-1.9 x the body's width in the front view, as tall as the body, root off the skin. It now
gets an outline drawn from its record fields (`record.synth_pectoral`) and the traced fins' sheet builder, folded to rest (rays
toward the axis about their own roots) until it is no taller than 0.6 body depths. Traced pectorals (trevally, damsel) lay within
2 % SL of the flank, 3-5 deg off it: stickers. Every pectoral is now draped on the body at rest (see the `rest` row of the paired
fin table) and rooted in the form's fleshy lobe (`form.fin_lobe`). Gates PB1-PB5 with planted faults; PF3 reads creases cell to
cell, PF8 the body's own distance near the belly line. The pelvic fins keep round 1's rules.

**Critic loop round 3 (the face from the front, built as jaws).** Three structures made the face read as lips, a V cut and a keel
(critiques r0-r2 fault 7). (1) The V cut is the cage's topology, not the loft: the lip loop's columns are split at the mouth corner's
theta round the section, so a corner low on a deep head (snapper, grouper: about 145 deg) leaves the lower lip two chords (three
points: tip, widest point, corner), and the upper lip is laid over the lower lip's chords (`mouth.LIP_MEET`): from the front both lips
run from the tip to the widest point as one straight line. Tried and dropped: the upper lip kept on the jaw's round arc over long
chords (it overhangs the chord and the open mouth shows as a dark crescent from the front: the lower lip bounds what the front view
sees), and the corner column moved toward an even split (15-659 crossing faces at the corner for a shift of one to seven columns:
the loops follow the columns' thetas). The fix is a lip loop where each lip has its own columns, the corner pocket that MX1 asks for
(next round); FJ1, FJ2 and FJ5 measure it and fail on those two fish. (2) The jaws are round in plan (`form._jaw_plan`, `_plan_k`;
`JP_P` 2, `JP_P_FIT` 1.4-3, `JP_H` 1, `JP_SOFT` 0.28, `JP_MAX` 1.5): the section is widened to a superellipse arc in plan at the
mouth line, its exponent fitted to the record's own `jaw.premax` (else `lips.upEdge`; 2.1-2.2 on the four test records), from the
tip to where the mouth line is widest (the corner, or before it where the line runs down into a head that narrows toward the
throat), scaled to the loft there and meeting it level; it runs out over the whole height above and below the line, so the snout
over the upper jaw and the chin under it go with it (run out over half the half-height it was a band along the mouth, a lip roll).
The traced top view is the head's widest outline, a straight wedge in front of the eye; the record's jaws are quarter ellipses.
(3) The head's crown is round (`form._crown_k`, `_crown_table`; whole to the gill cover's rear line, `CROWN_RUN` 20 % SL run-out):
the head carried the one traced trunk section to the snout (trevally, snapper, grouper: a ridge on the back) or a superellipse with
nUp 1.6 (damsel), whose crown has no radius. Each section is widened to a circle standing on its dorsal edge, its radius per x the
largest under `CROWN_R` 0.5 half-widths / `CROWN_A` 0.4 half-heights (never past the half-width) whose circle crosses the bare edge
above its own equator at no more than `CROWN_CROSS` 55 deg, then hands over with a C1 cap (`CROWN_SOFT` 0.45). Dropped: a fixed
radius carried down as a wall (on the damsel's tall arch a tombstone section, shoulders from the front), a crossing limit of 30 deg
(the trevally's and snapper's ridges kept), a softer cap of 0.15 (an 18 deg crease where the circle crossed the grouper's shallow snout
roof), and the ratio taken over the bare table's linear cells (a slope step at every knot: `_wnorm0_c1` runs the table C1). The crown
keeps off the eye's swelling (nothing inside `SWELL_REACH`, whole from `RING_R` 2.4 eye radii out: carried into it the rim left the
eye's plane, FJ3, and the swelling creased), so over a high eye (trevally, damsel) the keel is still there. All three widen a section, so `loft_point` solves the skin as the
root of the whole width factor for the rays they can reach. Gates FJ1-FJ5 (`checks.face_jaw_check`, below), each with a planted fault.

**Critic loop round 4 (the gill cover as one skin).** Critiques r0-r2 fault 1 ("the head is a separate shell", three rounds), export r19
items 4-5 (a separate-looking plate behind the eye, a white sliver at its top, a stepped bottom edge, black crescents read as holes) and the
Fable rubric of 11 Dec (a faceted flap behind the trevally's eye, a jagged hook at the lower end of the preopercle crease, damsel shards)
had two roots in `cage/plates.py`. (1) The preopercle was built as a separate plate: margin, bevel, gap and shoulder rows registered
sharp (the export shades them as flat strips), the bevel row slid to a wall 0.3 % SL from the margin over a gap row sunk 0.25 % SL (flat
tangent normal, occlusion x 0.55: a dark line round the plate that faded into a hook at its ends). It is now bone under the one skin
(Sculptor 3c's "the cover is a fold of the same skin", ported): no gap row, nothing sharp or sunk; the bevel row keeps its height over the
margin and lies `STEP_W` 0.5 % SL from it along the skin (`plates.step_`, smooth cage shading), so the step still reads in the grey shots.
(2) The gill cover's free edge was a bullnose as thick as the whole plate (round 1: radius half the 0.6 % SL step) with the plate's flat
top pulled out to it; from below the thick edge stood off the curving flank over the passage (0.36-0.40 % SL crescents on a z-buffer of
the r3 cages). It is now a thin fold (`plates.FLAP_T` 0.2 % SL): the bevel row stays on the bone, the skin falls from it to the fold, the
body's lip lies `SLIT_OPEN` 0.11 / `SLIT_SINK` 0.10 % SL behind and under it, square to the margin's run, eased from the slit's ends by
w^`LIP_EASE` (w on the end pairs). Tried and dropped: a thinner ventral-leg flap (113 rest crossings and no change: the crescent is the
side slit's lower half seen from below). Gates GC1-GC3 (`checks.gill_skin_check`, below); PL1, PL3 and PL4 lost the parts that asked for
the separate-plate build (rows sharp, a gap row, a wall's width; the crest at the bone's height) and keep what still holds (bevel rows on
the step, the step no wider than 1.6 bevels, the fold standing to its edge, the limb's shoulder standing). Still the coat's: the head's
plate colour ends at the gill opening as a hard seam against the scaled trunk (seen from below and the side).

**Head as geometry (0.7.0).** The rubric's grey shots drop the normal map, so what the head is must be in the cage.

Head round 5 (ceiling round 4, 5 Dec: "bony plates read as creases and slabs in grey", H-b 10/25; "box-cut peduncle on all
fish"; export PR #277: no maxilla edge behind the mouth corner). The gill cover stands to its own edge over its slit: the
flap's margin row rises to its bevel row's height (`plates.RIM_LIFT` 1.0; at the outline's height the cover sloped down to the
flap, and where the row eases to its ends that slope was one wide facet: the trevally's "chip" at the opercle's top corner,
the snapper's square-ended flaps), and the slit's body lip moves back `plates.SLIT_OPEN` 0.5 % SL behind the flap's edge and
`SLIT_SINK` 0.3 % SL deeper, eased to the slit's ends (`plates.open_slit`): a lens-shaped dark gap between the plate's edge and
the body, the passage's lining facing forward in it. PL3: the margin at 0.6 of its bevel row's height and the lip 0.25 % SL
behind it on half the middle pairs. The preopercle is a raised limb: a level bar `PLATE_STRIP - PREOP_LIMB` (2 % SL, about a
ring) behind a `form.PREOP_LIMB` 5 % SL rise (over the whole strip where the strip is narrower: a preopercle laid almost along the
body, needlefish PL2), held under the orbit's ring as the maxilla is (`form.LIMB_ORBIT` 1.6 eye radii round the eye, eased over
`LIMB_ORBIT_EASE` 0.4, it stays the wedge: a bar up to the ring cocked the barracuda's rim, EA2 seat 5.9 -> 6.0 deg) (it was a wedge over the whole 7 % SL strip: "a crease"), and the ring in front of its margin (its front edge) is a sharp shoulder row; PL4: that row at 0.6 of the
margin's height, sharp. The maxilla runs on behind the mouth corner to the end of the record's `jaw.maxilla` line (the line
`pose.maxilla_swing` turns), short of the jaw joint by `form.MAXILLA_JOINT`, as a blade `MAXILLA_END_H` 0.6 of its height
tall at its end, free along its lower edge and end (MX2; a form plate: the bake carries its edge, the cage only snaps onto
it). Held under the orbit's ring, the blade's lower edge gives way (at least 3 bevels tall), not the blade (a low-eyed damsel
lost its whole rear end). The cage's snap reaches `finish.SNAP_REACH` 1.2 % SL (`SNAP_SCAN` 24, still 0.05 % SL apart): the
limb's level bar stands up to ~0.9 % SL, past the old 0.8 % reach, and left beryx eye-patch loops 0.024 % SL off the form (EY7). The body's end is round seen from the side: over `form.tail_round` (= `TAIL_ROUND` x the height given up, at most
`TAIL_ROUND_MAX` 3 % SL) the outline comes in to `TAIL_END_H` 0.6 of the stalk's half-height as a quarter ellipse ending on
the cage's last ring, the caudal fin's root row lies `fins.TAIL_ROOT_IN` 0.6 of that round in front of it (its membrane fills
the corners). (A shallower closing wedge, `TAIL_SLOPE` 0.7, was tried and left at 1.2: on the damsel it started inside the
trunk's fairness window, FM1 ripple 1.42 -> 2.02 deg.) TL2: the last ring at most 0.8 of the skin's height where the round starts. The lip's roll into the mouth (the skin faces on the cavity lining's rim, whose loop is the lining's and is not snapped) keeps a
flat tangent normal in the bake, as the walls do: it lies up to 0.5 % SL inside the form, and baked it carried the outer lip's
normals 20-40 deg off its faces, the lighter upper lip band and the lower lip's glare of export PR #277 (P6_roll: its texels' 10th
percentile z at least 0.9; P6_rim leaves it out). With the roll and the slit's moved lip flat in the map the lean of a lip normal
averaged into the lining no longer shows there: P6_lip_normal reads the GLB's own skin normals at every vertex the skin shares with
a lining (95th percentile within 10 deg of the skin faces' own; shaded with the lining, 48-66 deg). P6_wall takes the plates' walls and
the slit's lip each on its own (counted together the lip's near-level faces held the walls over the gate with the form's bevel baked
back). P4 leaves out a face standing in a plate wall (3 of its corners on one): the
open slit's lip is moved off the form by design. Ported: the maxilla line and knob are the record's
(already read by `pose.maxilla_swing`). Not ported, again: GILL_B's own shell and the 3c fold strip (an extra closed mesh over
the cover; the slit and its passage are the opening here).
Head round 6 (lever 1): the preopercle is an L-shaped plate in the cage, not an upright limb with the lower limb in the bake ("a slit"): its margin, bevel and gap rows turn the corner and run forward along the lower limb on one bent column (`plates.plan_lower`, `offset_row`). PL5: the margin rows lie within 0.6 % SL of 80 % of each limb of the record's outline on both sides (`PL5_LIMB_MIN` 1.5 % SL: a shorter lower limb is the corner's round; a record whose margin turns up and back at its lower end has none and is reported). A lower limb that slopes across the flank more steeply than the columns can make room for stays the bake's (reported in `lower_note`; PL5 fails there).
PL1: every plate row the cage lays reads as a line (its bevel row on the plate's step over the margin, or its gap row at least
0.08 % SL under the skin; all rows sharp), and a cage with gill slits has the gill cover's rows on both sides.
LP1: where lip rows are laid, the fold lies under the line from the crest to the row behind on 70 % of the columns and its loop
is sharp; a mouth that lays none is reported, not failed. MO2: every loop round the mouth keeps to its own lip's side of the
mouth line (the torn mouth corner). TL1: the welded trailing edge lies within 0.3 % SL of the midplane (round 1; it was the cap's rim). NO1: the record's nostrils are
pits on both sides, round, within 1.5 radii of the record point, the floor at least half the record depth under the skin,
none cut into a cell of the soft tissue roll round the eye (a corner on its crest or outer-foot loop, `openings.eye_tissue`).
Round 2 (independent grey read of round 1): a plate's edge in the cage is a wall, not the form's bevel. After the snap each
bevel row keeps its height over its margin row and slides along the skin to `plates.EDGE_W` (0.3 % SL) from it
(`plates.edge`; the gill cover's margin row is the flap's own edge; a row comes to its wall over `EDGE_END` 3 pairs from each
end), and a gap row reaches its depth over `EDGE_EASE` of its length from each end. PL1 reads the cage's own
heights and fails an edge wider than `PL1_EDGE_MAX` 0.4 % SL ("a wide bevelled ribbon"). The wall's vertices are registered
(cage.json `walls`) and the faces that hold them, the wall and the plate's flat top beside it, keep a flat tangent normal in the
bake, as sunk rows do: the dense form cannot stand a wall 0.3 % SL wide (its bevel is 0.4 to 1.1 % SL, FM2), and baked over the
wall that bevel was the edge a second time, tilted up to 58 deg (snapper P6 1st percentile 0.804 -> 0.793). P6_wall_z_p10: 90 %
of those faces' texels within 26 deg of flat (baked from the form: 0.79-0.83). A nostril's rings lie on their
own cell after the snap (`small.seat`; NO1: rim within 0.03 % SL of its cell's surface, floor depth read under the rim).
The fold behind the lips runs out round the mouth corner (`form.lip_at`: nothing straight behind it; LP1: at most 0.6 of
the lips' median fold on the corner's spoke); a rise row with less than `mouth.RISE_MIN` 0.15 % SL of rise is no plate row.
The preopercle stands on the gill cover that runs on under its margin (`form._plates` `stand`: its thickness is its own step,
`PREOP_STEP` 0.55 of the cover's, plus the cover's along the margin; laid on the bare body it was flush with the cover's wedge
along the lower half of the limb: "a knife-cut slit with no plate relief either side"), and over a gap row the cage's margin
row is on the plate's top, so the edge falls into the gap as a wall (`plates.edge`). PL2: one bevel inside the margin the bone
is at least half the plate's step thicker than one bevel outside, on 60 % of the margin; PL1: the margin row stands at least
0.6 of its bevel row's height. The lips: the fold is cut where a point's foot lies on the bare body, not in the point's own
section (`form.lips`; LP2: in a lip's face in front of its crest the cut is under 0.15 of the fold's depth: the lower lip's front was cut back 0.2 % SL, "a pointed
beak tip"), and the foot is the nearest skin point (`Form.foot`: a Newton step on the body field with its own gradient, then
`FOOT_IT` 2 rounds on the tangent plane; the field is a distance along the ray from the section's centre, up to 4 times
steeper than the true distance on a thin snout, and a step along its unit gradient cut the fold out of the lip's face there:
moorish idol, triggerfish, trumpetfish, blenny); the two lips end on a rictal fold (record `mouth.rictalFold.r`, DEFAULT `form.RICTAL_R`; the corner spoke's crest
vertex sunk by it, at most `mouth.RICTAL_WALL` 0.35 of the lip's thickness, the spoke sharp; LP1: at least 0.03 % SL under
the chord from the corner to the fold row); closed lips that carry rows lie `mouth.GAP_THIN` 0.1 % SL apart where the mouth's faces then cross no more than at
`mouth.GAP` 0.25 % SL and the rows are still laid (`cage.build_cage` builds both, `LP1_lip_gap_pctSL`; at 0.25 % a mouth with
lip rows was "two tubes with a hard channel between them"); plain loops keep `mouth.GAP`.
MX1 (`pose.maxilla_swing`): at the record's gape, the maxilla turned `MX_TURN` 25 deg about its record knob (`jaw.maxKnob`,
line `jaw.maxilla`; adapted record `maxilla`) adds no skin crossing and flips no skin face over the open mouth alone. The cage
keeps ONE skin from the upper lip over the corner to the lower jaw (no pocket, no second corner vertex: the layout the export
reads is unchanged); the swing is carried by the weights (`pose.maxilla_weights`): the corner column of the lip's rows is one
piece and goes with the band, the lower lip's rear `MX_HOLD` 0.8 of its length follows the corner (the lip membrane), the
band's turn runs out over `MX_REAR` 1 mouth length behind the corner, softened like the jaw's. With the band turned whole over
a still lower lip (the planted fault; export thread, exp_head1) the corner's skin crosses or folds from 10 deg.
Each has planted faults in `checks.planted()` and a test. In the export the faces of sunk rows keep a flat tangent normal
and `SINK_AO` 0.55 of the baked occlusion: the dense form has no gaps or pits, and a bake of it shaded them shut. The faces
of a plate's wall keep a flat tangent normal and their baked occlusion.

## Art direction

**A species' own shape, pushed (`record.style.shape`, shape.py).** A record holds the living fish's measured shape; Finding Nemo's fish lean on what makes that shape their own.
`style.shape` says how far, as gains on what is there: `top`, `bot`, `width` = [[place along the body, gain], ...] with one long smooth curve through them, `eye` = times, `fins` =
{fin: {len, fan, sweep}}. It bends the whole record before anything is built, so form, coat, checks and export see one fish; mouth, gill cover and nostrils ride along, fin roots stay on
the skin. Snapper: a leaf (high shoulder, broad fork). Trevally: an arrowhead (steep forehead, long sickles). Clownfish: a bean with petals (round head, round open fins).
A push stays inside its species (`shape.LIMIT`: body 6 %, width 8 %, eye 10 %, fins 15 %, about what living adults of one species differ among themselves); further raises. What makes a species
known at a glance (a clownfish's blunt face, wide white bands, dark eye) comes from the living fish, never from the push. Judge it from the side AND head-on, beside living fish.

`paint.ground.mirror` (silver fish only, default 1): how much of its mirror the flank holds. At 1 a turning fish's belly goes from sand white to the dark blue of open water in a quarter of a second while the bare cheek (`maps.FACE_DULL`) stays white; at 0.5 flank and cheek answer the water alike. The bluefin trevally wears 0.5.

Scales (26 Dec): `maps.scale_rows` counts them from the snout and from the ridge as sums of the sizes passed on the way, so a scale keeps its shape wherever it lies (smaller on the belly, the ridge and the tail's root). `coat/skin.lean`: every scale leans its own way (style `near_skin.lean`, degrees: own, together), written into the near normal map beside the relief (`near_skin.npy`: relief, pigment, lean x 2); the engine's close mirror leans with it (`scale_mirror`). It is drawn from 1.8 texels a scale on (`LEAN_TEXELS`), the relief from 4.
The lateral line's own course (2 Jan): `scales.grow.lateral_line.path_SL`, [[place along the body (SL), height (-1 belly .. 1 back)], ...] (`maps.line_off`); a jack's scutes (`skeleton.scutes`) stand on it. Unset: `ll_frac` of the way round from the back, falling toward the stalk.
Silver (2 Jan): every scale is a small mirror. Its lean goes into the near normal map: its own (`near_skin.lean[0]`, degrees), and one it shares with the scales on the same block of muscle (`lean[1]`, `skin.lean_together(block)`: top forward, four times as long as broad). `creature_school.gdshader` (`silver_shine`, `shine_shape`) throws the light from above back by that lean: on a flank scale by scale, on a bare cheek as soft foil (read at a coarse mip, without the pores). How much mirror a species has is `paint.ground.mirror`. What a block leans together also goes into the school levels' normal map (`body_lean.npy`, `blender/export_glb.py`), so a flank some metres off keeps its bands.

`cage/near_fins.shade_map`: the water's light a fin loses to its own fish (red of `fin_near_orm`), asked of the built skin in 96 directions, most of the light from above.

`paint.marks[].heart`: `lab` and `rim_SL` = a mark whose middle has another colour than its edge; `run` = [from, to] (SL): the middle's colour holds up to the first and has given way to the edge's at the second.

`paint.marks[].stack` (30 Dec, `coat/stack.py`; any mark with `prepattern.lines`): the stripe is laid scale by scale from its measured course (`lines`, `lines_w`, `lines_taper`, `lines_strength`, `lines_edge`) instead of being drawn as one ribbon and frayed afterwards: every scale's field ends at its own height, the scales' free edges stand in it as dark seams, the dark border (`ring_lab`) is thick on one scale and thin on the next, and it goes out scale by scale toward its ends. No reaction is run for it. Words: `plate_lab` the pale middle, `seam_lab` the seams, `glow_lab`, `glow_SL`, `glow` the warm shade outside the border and how strong; `low` [L*, a*, b*] added where the skin comes to face the sand (its warm light turns a clean blue to mint); `stray`, `drift`, `comb`, `seam`, `tone` override how uneven it is (defaults at the top of the file, read off living bluestripe snappers). It replaces `heart`, `living`, `step`, `waver` and `ring_soft` on that mark.

`paint.marks[].melt` (30 Dec, 0..1, with `step`; `coat/skin.lace`): a scale that lies across the mark's side takes a tone in between, so a bar's side runs out over a scale or two instead of being cut. The sergeant major's bars wear .9 with `step` .75.

`paint.marks[].rows` (30 Dec, `coat/stack.py`): a belly's fine lines are its rows of scales: a pale field in every scale, warm pigment left between two rows. `top` = [[s, h], ...] the course they begin under, `bottom` = [h where they are gone, h where they are whole], `soft`, `end` how gently they begin there and at the two ends, `dot_lab`, `line_lab`, `dot`, `line`, `fill`. No reaction, no courses of their own.

`style.grain` (default 1): how much of the bare skin's fine grain a species shows (`coat/skin.grain`). A snapper's or a trevally's rough scaly head wears all of it, a clownfish's slimy one 0.3.

Style `fin.band` (nemo; None = off): a fin that is pigment through and through (`paint.fins.<fin>.translucent` false, film 0.6 or more) has flat bright rays and hairlines of darker, clearer skin between them (`fins.hairlines`: midway between two rays, then where each forks at 0.34 and 0.6 of its length). `lift` = how much lighter a ray is than the fin's colour, `line` = how much darker a hairline, `deep` = how much deeper its hue, `pale` = how much paler the hue of a ray, `through` = how much of a hairline's light the flat rays let through as well (bone, but thin: at 0 the fin was a tenth darker and a seventh more solid than before). Clear, glassy and spiny fins keep rays as lines on a web.

A clear fin's skin (`paint.fins.<fin>.lab`, `tip_lab` with `film` under 0.6) is written colourless, a little green of neutral (82, -3, 4), and its rays (`ray`) carry the colour. A photo's reading is the average of both; written into the skin it is pink glass, and pink glass before blue water reads violet (hawkfish, sweeper, 2 Jan 2027; `tests/test_clear_web.py`). Fins that are pigment (a squirrelfish's yellow) keep theirs.

`paint.marks[].dense` (silver fish, dark marks; default 0.9 = the black of a speck): how much of the light a mark's pigment takes. A jack's olive scutes 0.72.

`scales.show` (0..1, default 1): how plainly the species' scales read at arm's length. `scales.grow.lateral_series` (scales from gill cover to tail) wins over `lateral_line.pored_scales`.

`build --style eye=1.5,mouth=1.2,girth=0.8` deviates from the record (eye and orbit size, mouth length about its tip,
body half-width) before the form is made, so every stage and check sees one consistent stylized fish. `deviate` runs a
ladder of these on every record and reports per species the widest range that still builds with real openings, the
interior inside, a manifold skin, the eye on its circle and no extra rest crossings (`deviate.json`).

## The export stage (`glb`), part by part

| Part | Where | Rule |
|---|---|---|
| Skin bake | `blender/export_glb.py`, `blender/interior.py` (`slot`) | only faces that lie on the form sample it. Interior faces (cavity, gill passages) and the orbit linings sit on a throwaway bake slot while the skin's normal and AO are baked: their UVs belong to another texture and lie over the skin islands, and a lining lies inside the form. Linings take a flat tangent normal and their rim's AO |
| Eyes | `blender/export_glb.py` | `eye_iris_<side>` (material `eye`, opaque) and `eye_cornea_<side>` (material `cornea`, alpha blend) from the cage's shells with the cage's own vertex normals (iris: the eye's axis; cornea: its flat cap); the far LODs draw one flat disc an eye instead (`far_lod.py`); each shell is rigid on the skin weights at its eye's centre. No lens mesh, no glTF material extension |
| Rig | `rig.py`, `blender/rigging.py` | `spine_00` is the rigid head (snout to `head_end`: the gill cover's rear line, `cover.rear`, no further back than the pectoral base), every vertex ahead of its end rides it alone and the trunk bones run evenly from there to the tail (record bones counts the head), so the first bend starts behind the gill covers (RG1). Paired fins have a `fin_<name>_root` -> `_tip` chain along the blade (weights by the fin's T), the caudal fin `fin_caudal_root` + `_upper` + `_lower`; in `swim_loop` each fin bone points at where its tip was a part of a beat earlier (`swim_clip.fin_lag`: secondary motion, RG2/RG3). Median fins have no bones (they follow the trunk). 30 bones at 10 spine bones (P7). Then `jaw` (pivot `openings.jaw_joint`, axis +z), `hyoid` (the throat bar, floor of the mouth: pivot at the rear end of the record's `skeleton.gills.hyoid`, tail at the hypohyal; it turns with the jaw by `pose.hyoid_share` x the jaw angle, the share that keeps the hypohyal tied between the jaw's rami, so the throat drops with the chin instead of riding up: GP2; the floor between and under the rami, behind the hypohyal, is the bar's alone (`pose.floor_share`), so the open throat's outline drops as one line with no hump or notch: GP3) + `maxilla`/`premax` (the upper jaw, `pose_head.py`: both pivot at the maxilla's head, record `jaw.maxKnob`, and turn about -z by `pose_head.maxilla_turn`, bounded by the tie to the lower lip as the jaw's weights move it; `premax` also slides forward and down by `pose_head.premax_slide`; both follow the jaw by the per-degree table in the bone's `curve`, exported as extras `head_bones.<bone>.turn_deg` / `slide_m`; UJ1; with the cage's rictal fold, `openings.rictal`, the lip membrane carries the corner and the maxilla turns the record's whole swing, eased in as (gape / record gape)^`LINK_EASE`) + `rictus` (with the rictal fold: the jaw's turn after the maxilla's, posed in armature space; it carries the mouth's corner and the lower lip's rear MX_HOLD hanging from it, `pose_head._membrane` from the head's `pose.maxilla_weights`; its share comes out of the jaw's) + `opercleL`/`opercleR` (pivot the opercle hinge on each side's skin, vertical axis) and, with a gill V, `opercleL_fan`/`opercleR_fan` (same pivot, axis the line from the hinge down to the V's apex, turned by the cover's angle in `flare` and `breathe_loop`: the cover's lower part and its membrane open as one fan closed at the throat, `pose_head.cover_fan`; the stress tests flare the same skin, so EX2 is the tested flare). Jaw, throat-bar and cover weights are `pose.jaw_weights` / `pose.hyoid_weights` / `pose.cover_weights` as the stress tests use them (the jaw ends its fade on the ray its turn no longer carries down; the bar takes what the jaw leaves below the jaw's divide; the covers take what both leave), so the exported mouth opens into the pose the tests passed (EX1/EX2) |
| Interior slot | `blender/interior.py` | every `cavity` and `gill` face on material `interior` with its own 512 maps: base colour by tissue, set per face corner (cavity faces are mouth lining all over; passage faces grade to gill red toward the cavity: set per vertex, the red of the passage's hole ran out over the floor of the mouth in streaks; colours are STAND-INs, HARD_PROBLEMS EXP-INT-1), except within 0.6 % SL of a rim, where the lining is skin (its rim's skin colour, no occlusion of its own; tissue from 1.4 % SL in): a closed mouth or gill slit shows no pink or black line, AO baked from the mouth's own walls with the jaw at the record's gape (lips shut, the cavity is a sealed tube: one flat floor value and a dither at the rim) and smoothed over 1.5 texels, wet roughness |
| Gills behind a lifted cover (near level) | `blender/interior.py` (`near_gills`, `leaves`, `gill_place`) | the unused half of the near lining map holds two strips: four gills one under another, sheets of single red filaments with dark gaps between, and the inside of the cover: a narrow pale rim in the fish's own tint (`COVER_OWN`), then the gills again, which fill the room under it (`COVER_GILL`). No extra points. Light under the shut cover is not baked onto them (`GILL_AIR`): lifted, they stood black. The shader tells gill from mouth by the half of the map, not by hue |
| The mouth on level 0 | `mouth_system.py` (`plain`, `write`), `export_glb.py` | the linked mouth lay on the near level alone; the fish of half a metre off had its jaw on a hinge, so a mouth jumped as she came near (a round one from a dark slot, a grin from a V). Level 0 carries the same shapes by the same table now (extras `mouth_shapes.level0`, 0.4 to 0.8 MB a fish; the engine reads it in `head_motion.gd farther`). From the next export |
| What moves under a gill cover (near level) | `mouth_system.py` (`under`) | cover, body lip and the pocket between them took their steps from different points of the coarse body and tore apart (a grey patch, a pale shard at the snapper's cover). What lies under the cover takes the step of the spot of cover over it, the slit's upper end is a hinge (`UPPER`), and the pocket's wall stays a little back (`SLACK`) |
| A gill pocket's walls (near level) | `cage/near.py` (`_beneath`) | each wall lies at least `UNDER` under the skin of its own side as that skin is now. Kept under the form alone, the lining stood out of the body's skin where that has gone in under the cover: a red strip beside the slit when the cover lifts |
| Clips | `swim_clip.py`, `motion/` | `swim_loop`: one tail beat at the record's cruise speed from the project swim engine (`motion/swim.js` v18, ported verbatim from project files motion/swim/v18: record body wave, Lighthill recoil, Bainbridge beat law); `breathe_loop`: one breath at rest (opercles); `gape`, `flare`: 0 -> real size -> 0 in 1 s. Godot's importer strips `_loop` and loops those clips |
| Swim extras | `swim_clip.py`, `glbpatch.py` | rig node `extras.alien_ocean.swim`: measured amplitude envelope (BL), wavelength, beat law f(U), amplitude and alpha laws, playback rule, head bone pivots and axes, SR1 safe limits (when `checks.json` exists); copy in `swim.json` |
| LODs | `blender/lods.py`, `blender/far_lod.py` | meshoptimizer on a seam-split copy, vertex normals as an attribute, designed creases (cage `rolls`) locked, so LOD1 (40 %) and LOD2 (14 %) keep their lips, gill slits and eye rims; slivers dropped. LODs share LOD0's vertices and weights. Far LODs: the skin with its lining cut off and every opening capped (flat, the passage's shade), a flat eye disc an eye, skin and fins on one 1024 x 512 atlas shared by both far GLBs: two draws a far fish |
| Collision | `collision.py` | convex hulls of the form cut into runs of 2 spine bones (overlapping 1 % SL), at most 64 points each, each hull on its middle bone, named `-convcolonly` for Godot's importer. Not CoACD: it cut the bending trunk into one hull |

## Output for the engine

Build folders and glTFs are big binaries and stay out of git (`.gitignore`); published ones are listed in
`assets.lock.json`. Godot imports `fish.glb` from `engine/godot/assets/creatures/<species>/` (agreed with the engine thread).

## History

Rounds 0.1 and 0.2 were proofs in the project files (`plans/fish_restart/proof/`, frozen copies in `archive_v0.2.0/`).
0.3 moves the maker here as stage modules; the first commit's output is byte-identical to the last proof script on both
fish (cage, UVs, maps, fins).

0.7.0 (head): bone plates, lips and nostrils are cage geometry (`cage/plates.py`, `mouth.lip_rows`, `cage/small.py`); the snout
chart turns with a hooked mouth line (damsel's torn corner, GP0 14 -> 0); the tail root closes onto the fin (TL1). Known limits:
lip rows only where the lip loop follows the mouth line (trevally of the four test fish: a mouth corner low on the head leaves the
lower lip two chords); the preopercle's lower limb and the maxilla's rear end are in the bake only; SIL2 top falls by up to 0.02
where the traced body ends wide (the tail close: pufferfish 0.990 -> 0.969). The gill cover's default step is held to a tenth
of the head's half-width at the cover (`record.COVER_STEP_HW`: four slender records; the needlefish's cover stood 6 % outside
its traced outlines once the cage carried the step). A record's maxilla height stands as given (raised to clear the upper lip's
fold, never lowered under the orbit).
Head round 2 limits (quick board of 35 records, 5 Dec). MX1 and PL2 are reported, not gating (as GP3 was): both faults are in
main's geometry too and need work not built yet. MX1 passes on 16 (trevally, goatfish, wrasse, soldierfish, anthias,
flashlightfish of the mouths with lip rows) and fails on 19: a lower lip of two or three chords (snapper, grouper, damsel: one
face spans half the lip), one to three faces flipped beside the corner on six mouths with lip rows, a large eye's frame on the
corner's spoke; linings may still cross linings inside the open mouth (trevally 9 pairs: not counted). Main's cages (0.7.0) swung
the same way fail on the same 19, with as many flips or more (cave cardinalfish 7 faces, round 2 1; sweetlips 6, 1; cleaner
wrasse 18, 12): the fault is the one skin over the corner, and it needs a corner pocket with a corner vertex for each lip. PL2
fails on 10 of 36 records (main: 35): where the preopercle's margin runs along the body the strip is widened along x only, so it
has no width across the margin there and never reaches its step; it needs the strip laid as a band along the margin's normal.
LP2 passes on all 36 records (main fails 27). The fold behind a lip keeps one depth from
tip to corner (shallowed toward the corner, the old cage's `LIPS_GROOVE_FADE`, a face beside the corner flipped at 20 deg of
gape: goatfish), and the lips' band keeps `LIP_END` 0.7 of its height round the corner (narrowed to the rictal radius, three
records lost their lip rows to `LIP_SPACE`). A mouth with lip rows builds its cage twice (P9: about 20 s more). The preopercle's margin
still ends free at both ends of its ring's rows.
