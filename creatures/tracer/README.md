# Species tracer

Version: 0.1.0

Writes a fish's side silhouette from its own photo into its native Species record (alien-ocean/sculptor-record/1), in place
of the drafted values (the snapper template scaled), and checks the result against the photo. Silhouettes come before any
detail work (Gary, 27 Nov): a record that fails here is not built on.

It reuses the shared photo tracer (plans/text_species/tools/autotrace.py: BiRefNet segmentation + potrace + landmarks read
by eye); this package only turns that trace into record fields, checks them and draws the pictures. One rule for every
species, no species names in the code.

## Run

```
pip install -r requirements.txt
cd creatures/tracer
python -m species_tracer run MANIFEST --out DIR            # traced records, overlays, SIL1 silhouettes, run_report.json
python -m species_tracer run MANIFEST --write              # also replace each PASSING record (old copy kept) + silhouette
python -m species_tracer check MANIFEST                    # SIL2 on the records as they stand
python -m pytest -q tests
```

MANIFEST (JSON): `{"records_root": DIR, "fin_bases": DIR, "rows": [{"species", "record", "trace", "photo", "box"?}]}`.
The live one is plans/species_trace/manifest.json in project files.

## Coats (coats.py)

`python -m species_tracer.coats coats/<species>.json RECORD PHOTO TRACE OUT.json --sheet sheet.jpg` reads a species' bars, lines, masks and spots off the same photo
into `paint.marks` (kind "grown"), for the maker's coat. `coats/<species>.json` says only which colours are on the skin and where on the photo to see each; the reader
finds how they run. Shapes with a course of their own become settled outlines, many alike (`"as": "spots"`) only their size, spacing and zone, which the maker grows.
Look at the sheet (photo left, what was read right) before a record is written.

## What it writes (write.py)

| Field | From | Label |
|---|---|---|
| outline.top / bot | photo body edge at fixed stations (dense at the head) plus extra stations wherever a straight run would leave the edge by more than 0.15 % SL; first station = the lip block at 0.6 % SL | MEASURED (part ESTIMATE when a span under a fin had no base points) |
| under the dorsal / anal fin | through fin-base points read by eye on the same photo (monotone cubic); short gaps under 10 % SL with no points: convex arc | MEASURED / ESTIMATE, listed in outline._bridges |
| skeleton.eye u, y, R | eye landmark; R held 0.3 % SL inside the outline when the photo eye reaches the profile | MEASURED (R ESTIMATE when held) |
| mouth.seam, rictus | straight from the snout tip to the closed-lip junction | ends MEASURED, line ESTIMATE |
| gill.u, opercle margin | gill-cover rear edge on the photo | MEASURED |
| skeleton.median d1/d2/an/d .u and .edge, caudal .edge | fin edges traced on the photo (maker PR #50 reads .edge) | MEASURED |
| pectoral / pelvic base | landmarks | MEASURED |
| skeleton.pectoral.edge / base_line | trace fins.pect.edge, upper root round the tip to lower root; **flagged, not written** when it is coarse (< 20 points), has a short root (< 4 % SL or < 1/4 of the fin's widest width) or is an even-width strap (pectoral.shape_flags); the record then keeps its own pectoral and the report carries a `FLAG` note | MEASURED |
| skeleton.pelvic.edge / base_line | trace fins.pelvic.silhouette (the segmentation mask's edge, cut out by autotrace) | MEASURED |
| everything else with an absolute position | keeps its section fraction on the new outline (creature_maker/reseat.py) | ESTIMATE |

Every record gets a `_trace` block listing MEASURED and ESTIMATE fields, the photo, the trace and the tool version.

## The living fish's shape (living.py)

`python -m species_tracer.living living/<species>.json RECORD.json OUT.json` puts the shape of the living animal over what write.py read off one dead museum fish: outline
(top, bottom), eye size, place and aim (`eye.fwd`: how far it looks toward the nose, read off its ring head-on), pupil (`eye.pupil`, share of the visible eye), nostrils, and any fin whose living shape was measured. `living/<species>.json` holds a few points per edge in one frame (x from the mouth's front to
the tail's root, y off that line, shares of the standard length) and names every photo they were read from. How one is made: 5 to 10 side views of living adults, each cut out
of its photo, turned into that frame by two landmarks (mouth front, tail root), laid over each other; the points follow the middle of the bunch, a folded back fin taken off.
`mouth` = where the closed lips' line ends (`corner`; the jaws' bones go along up to the joint) and how tall the upper lip stands (`lip_up`, tip and corner).
A mouth that ends behind the specimen's own jaw joint (a bigeye trevally laid on a bluefin's record) also says `joint`: the whole jaw, its muscles and the mouth's floor grow back to it. `lead` = how far the lower jaw stands ahead of the
upper one (share of the length): the maker lays it on every finished level, skin, gum and teeth alike, along the mouth's own line (creature_maker/pose.py jaw_lead). An outline cannot say it: both lips became a beak.
`bands` = the two edges of each white band of a coat, in the same frame, for a mark drawn by outlines. Photos under a non-commercial licence are for measuring only. The head's inner parts, nostrils, cheek bones and unmeasured fins ride along (`creature_maker/reseat.py`).

## One species, several lives (life.py)

`python -m species_tracer.life young|old|full|rare GROWN.json [...] OUT.json` writes a whole second record from a grown fish's: the young one, the one old and big fish of a place, a female full of eggs, a seldom
colour (`--coat gold|pale|dark`). The maker builds it like any record and knows nothing of age; the grown fish's record is only read.
A young fish is no small grown one (a young longfin batfish stands three times as tall as it is long), so `young` needs its own `living/<species>_young.json`: shape, eye, mouth, jaw joint (`jaw_joint`), gill cover,
fins, colours, marks, iris and length (`life`), read off photos of young ones. What is missing is named and nothing is written. `old` and `full` bend the grown fish's own shape under `LIFE_LIMIT`; `old` also gets
healed nicks in its fins (the same `--seed`, the same fish) and a duller coat. A fish in a hard shell (boxfish, cowfish) cannot swell: do not use `full` on one. In a living file's marks the word `dense` (0 to 1)
keeps a mark's colour solid where it runs on over a clear fin.
A sunken belly carries the lower fin with it, square to the belly's line (`hang`). On a fish with very long belly fins state `skeleton.pelvic.baseBand.w` (the fin's fleshy foot as a share of its length, .12 if
unstated): on the young batfish the usual eighth stood out as a sleeve. Judge a life beside the grown fish of its kind: a change below about a quarter cannot be seen.

How the nine in the game were made (from `creatures/tracer`, R=../maker/records; each then built with `creature_maker build` and `glb`; `record.json` in each store pack is the record it was built from):

| Body in assets/creatures | Command |
|---|---|
| platax_teira_nemo/young | `life young $R/platax_teira.json living/batfish_young.json OUT` |
| platax_teira_nemo/old | `life old $R/platax_teira.json OUT` |
| lutjanus_kasmira_nemo/old | `life old $R/lutjanus_kasmira.json OUT` |
| amphiprion_ocellaris_nemo/full, acanthurus_triostegus_nemo/full | `life full $R/<species>.json OUT` |
| acanthurus_triostegus_nemo/rare | `life rare $R/acanthurus_triostegus.json OUT --coat pale` |
| rhinecanthus_aculeatus_nemo/rare | `life rare $R/rhinecanthus_aculeatus.json OUT --coat gold` |
| abudefduf_vaigiensis_nemo/male, thalassoma_lunare_nemo/male | `life male $R/<species>.json sexes/<sergeant|moon_wrasse>_male.json OUT` |

When a grown fish's record or the maker changes, its other lives are built again with it. In the game: a place names who wears which body (`forms`, or `wears` for a fish by itself; engine/godot/adapters/godot/school_node.gd).

## From photos to a close fish, step by step (ready.py, read_living.py, read_coat.py)

What a species still lacks: `python -m species_tracer.ready RECORDS...`, eight steps (shape, eye, fins, face, colours, fin colours, marks, iris), each its own, part or none.

    R=RECORD.json; D=photos/<latin>; S=<species>                                     # R: the record write.py made, never one living.py has been over
    python -m species_tracer.read_living gather "Acanthurus triostegus" $D            # 60 photos with an open licence; measured only, they stay out of repo, game and pages
    python -m species_tracer.read_living segment $D --record $R --enough 14           # the fish cut out (7 GB, some 10 s a photo)
    python -m species_tracer.read_living read $R $D living/$S.json --sheet sheet.jpg  # the living shape
    python -m species_tracer.read_coat $R $D living/$S.json out/                      # the living skin, and ground, marks and fin colours read off it
    python -m species_tracer.living living/$S.json $R a.json && python -m species_tracer.read_coat dress a.json out/paint.json NEW.json

Two looks by a person: `sheet.jpg` (is it one species, side on; where is the eye? The machine's place is drawn in blue: write `eye {x, y, R, pupil}` into living/$S.json, `eye_seen` out) and
`out/read.png` (the skin above, the paint read off it below).

Measured 25 Dec 2026 against shapes read by hand, mean distance in % of the length along the back / the belly (the museum outline's in brackets): snapper 1.40 / 0.70 (2.40 / 0.85), moon wrasse
0.97 / 1.06 (1.64 / 2.91), sergeant major 2.05 / 1.45 (1.93 / 4.48). All six: 1.27 (2.37). The back under a raised fin is the weakest place: pick photos with the fins folded.
Reads well: bars, saddles, broad patches, true blacks, ground colours. The snapper's four thin stripes come out whole on the blended skin, broken in the paint where two colours meet. Not yet: a face pattern of fine curls (moon wrasse), a mark on the
tail's root, the side fin's colour, the iris, how clear a fin is.

What a reader may say in living/$S.json where the machine cannot tell (each with `from`, the photos): `white [s0, s1, h0, h1]` where the fish is white, if its belly is not (a foxface's cheek; `--no-white` if nowhere);
`marks_seen` a small mark placed by hand; `marks_tone [{at [s, h], lab}]` a colour set right; `fins_seen {fin: {lab, tip_lab}}`; `iris`, `iris_ring` (a dark iris is written as dark for the style, too);
`onto_fins 0.27` bands that run on up the back and belly fins, leaning back so much.

### By eye, off one sharp photo (one_photo.py): the better way for stripes, faces and bright patterns

    python -m species_tracer.one_photo square PHOTO sx sy tx ty flat.png              # the pixels of the snout and of the tail's root; pick a flat side view, 1000 px a length and up
    python -m species_tracer.one_photo crop flat.png 0 .5 -.3 .4 head.png 2           # a piece under a grid: read the outline, fins, eye and marks off it into living/$S.json
    python -m species_tracer.one_photo lab flat.png .3,.1 .8,0                        # colours
    python -m species_tracer.read_coat hand living/$S.json out/                       # instead of the blend: ground_tone, marks_seen, fins_seen and iris are the whole paint
    python -m species_tracer.living living/$S.json $R a.json && python -m species_tracer.read_coat dress a.json out/paint.json NEW.json

`one_photo.line`, `patch` and `spot` give a stripe, a patch and a freckle for `marks_seen`. Lay a wide colour UNDER the one that borders it (a gap shows the ground as white dots); give a patch on the
face `fade_SL` about 0.01; a fish bent over its coral has its middle line taken out of every reading first. A mark with `fins: true` lies on a fin exactly where it was read.
An outline read point by point is run as one calm curve but at its corners (`one_photo.calm`); between clicks it showed as facets.
**Colours** go into the living file exactly as they were read off daylight or flash photos. `dress` marks the record `paint.as_seen`: its colours are what the picture is to show, and the maker finds the paint that the
garden's light and film turn into them (`creature_maker/garden_light.py`). Never correct a colour by eye against the picture; correct the reading.
Large scales of two tones (a squirrelfish): `scale_lines {lab, reach [back, belly], soft, from}`: every built scale is pale from its free edge inward, `reach` in scale lengths; `scales.nape` (x) lets the body's scales run on over the nape.
Words for `hand` that a close look asked for: `skeleton.median.<fin>.rays_show` 0..1 (a thick plain fin hides its rays), `skeleton.gills.show [cover, cheek bone]` (0 = the cheek bone lies hidden),
`skeleton.eye.pupil` (its radius, a share of the visible eye); `fins_seen.<fin>.root {lab, reach, soft, rays}` the pigment of a side fin's fleshy root, `rays` = the share of rays it covers from the foremost.
`hand {dotted.record.path: value}` is laid last of all, over the photos' colours too. A photo the reader used is named with its licence.

## Pectoral re-trace (pectoral.py)

A pectoral lying on the flank is inside the body silhouette, so the mask cannot give it (the pelvic outline comes from the mask
edge). `python -m species_tracer.pectoral SEEDS.json OUT_DIR` takes a seed outline read by eye per photo (photo %, upper root
-> leading edge -> tip -> margin -> lower root, optional tip) and snaps its free edge to the fin margin: a Fisher discriminant on
smoothed Lab colour (seed inside vs a ring outside) plus the grey gradient, searched along the normal with a smoothness-weighted
dynamic programme; root ends and tip held. Output 40 points, base_line and a report (edge strength vs the seed's).
`overlay.pectoral_overlay` draws the check picture (old red, new green, root thick, tip ring). Re-traced records are patched in
skeleton.pectoral only (edge, base_line, _origin_edge), never by rerunning the full writer.

## The face (faces.py)

The silhouette trace gives the mouth's two ends and nothing round them, so until 22 Dec 2026 most records kept the snapper's lips, jaw bones and
cheek line, scaled, under an ESTIMATE label. `python -m species_tracer.faces sheet` lays the photo's head out in the record's frame with a % SL grid;
the lips' meeting line, maxilla, preopercle and gill cover edge are read off it into a reads file (live: plans/species_trace/faces.json) and
`faces write` puts them in the record. `faces unread RECORD ...` lists the face parts that are still not the species' own: a finished record has none.

## The check (check.py, SIL2)

Independent of the rule that wrote the outline: the reference is the photo's segmentation mask and the fin-base points.
OUT (no bulge past the fish, read against the mask closed with the tracer's 1.2 % SL envelope disc), FREE (on free edges
the outline is within 1 % SL of the mask edge over any run of 3 % SL or more), BASE (within 1 % SL of every fin-base point),
EYE (centre within 1.5 % SL of the landmark), and the writer's FAULT notes. Two planted faults per record (template forehead,
4 % SL bulge under a fin) must be caught. A record is written only if it passes, catches both, and its photo is not
flagged WAIT.

## Inputs read by eye (stand-ins, logged in HARD_PROBLEMS.md)

plans/species_trace/fin_bases/<species>.json: `top` / `bot` points on the body edge under the fins (photo %), `wait`
(why this photo cannot give the outline), `appendages` (spans where the mask edge is a barbel or similar, not the body),
`from_mask` (gap points taken from the mask edge where the belly is free, checked by eye). Automatic fin-base detection
would replace these.
