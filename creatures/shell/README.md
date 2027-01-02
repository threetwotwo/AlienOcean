# Animals in a jointed shell

One kit, two makers, one record a species. From a record to a skinned body in three detail levels: 25 to 50 s.

| file | what it is |
|---|---|
| `kit.py` | what both share: closed surfaces from formulas, one picture for all pieces, clear bodies, shade, solids, the glb |
| `shrimp.py` | every shrimp: `shrimp.py lysmata_amboinensis OUT`, `shrimp.py hymenocera_picta OUT` |
| `crab.py` | every crab: `crab.py lybia_tessellata OUT`, `crab.py neopetrolisthes_maculatus OUT` (flat claws and two sweeping fans are words of the record) |
| `records/<id>.json` | a species: its outline read off one sharp photograph, sources, and what is only estimated |
| `coats.py` | one function a species: marks, layers, relief |
| `clay.py` | a grey look in seconds, and the outline drawn over the photograph (`--over`, `--from front`) |

In the game: `engine/godot/fish/shell_animal.gd` (feet that stand, legs that reach) and one small script a species: `cleaner_shrimp.gd`, `glass_shrimp.gd`, `banded_shrimp.gd`, `harlequin_shrimp.gd`, `boxer_crab.gd`, `porcelain_crab.gd`.

## Three kinds of surface (0.3)
- DENSE shell: its coat's alpha says how glazed it is at each point (`glaze(C, k)` in coats.py), the record's `rough` how glazed the whole animal: .14 is china, .22 to .26 a wet living shell, .35 bare lime. A claw or a back of one even gloss reads as a toy whatever its colours.
- CLEAR shell and limbs (`glass`): alpha is how much one sees of what lies inside.
- GLASS (`"glass": true` in a record, 0.4): an animal one sees the reef through. Shell and limbs go to the see-through surface too: `soft='glass'` walls (seen by their marks, by what their rim mirrors and a wet line of light along the back), `soft='stem'` clear limbs, `soft='cloud'` for the true organs inside (`organs`: gut, liver, stomach, heart as bodies of their own, so they shift behind the shell as one goes round). `chest` = where the body's middle lies when back and belly are not level. What is see-through is laid on in the order of the list: far walls first, then organs, then near walls; a limb is there twice, before the body and after it, and the shader shows the one that is right for the side one looks from.
- SOFT flesh and hairs (`Surface(soft=True)`, `Hairs`): a second surface of the finest level alone, truly see-through (`fish/shell_hair.gdshader`). The underwater view repaints the whole screen from a copy without see-through things, so it is drawn after that (render_priority 2). Coarser levels carry the soft flesh in their one skin and no hairs.

## What twelve blind judges said, and what helped (28 Dec 2026)
- The eye first: dark and wet, one bright window and a faint one low on the other side. Stripes in it read as turned wood, pale grey as a glued-on toy eye.
- Marks follow what lies under them: veins and strokes in rows from root to tip, freckles thicker at a rim, a joint with soft darker flesh. An even dot pattern is wallpaper.
- Thorns in rows along a limb, not strewn. Claws are drawn over a photograph, never from memory.
- One judge is ten points off either way: take three, and the mean.

## A crab that shows its face (0.5, the boxer crab part by part)
- In a photograph from the front a flat crab stands REARED: `rear` tilts the shell with eyes, feelers and mouth; `hull.slant` lets the face run back as it goes down; `hull.sit` lowers the shell onto its legs; `breast` is the belly between them. It stays narrower than the shell, or it reads as a bowl under a lid.
- But keep `rear` under about 15 degrees: above that the chin comes before the brow and the face is a wall. `python3 fit_outline.py` fits `hull.sag`, `hull.top` and `hull.low` to the outline measured on a photograph (shoulders lie below the brow, the eyes stand on them). `hull.round` shapes the shell behind the face: `dome` lets the back fall to either side, `edge` ends the shell at its side edge (the flank below belongs to the breast), `top` and `low` draw the walls in.
- A claw with `gape` ends in two open fingers; the polyp's waist is then placed between them. `breast.chin` says where the chin's triangle begins.
- Before any paint: the outline at eight heights and every field's border drawn over the photograph. Within .02 of the shell's width is enough.
- The face is not one board: `hull.brow` (a step and a hollow under it), `hull.lobes`, `mouth[].plate` (doors with an outline of their own, `dome`, `thick`), `margin` (the shell's side edge).
- The eye: `eye.egg` + `along` + `way` = a capsule that lies in a real orbit (the shell gives way round it); where its pupil is painted, `look.follow` 0 and `look.glint_on` 1 keep the light on the pupil.
- Dark lanes run where the two deepest fields are even; fields named in `fields.kin` have no lane between them. `coats.even` measures the depth along the skin, so that a line keeps its width on a wall.
- `kit.cut` cuts each square of a net along the truer diagonal: grooves that cross the net aslant stay lines.

## The outline first (0.6, the boxer crab after "Silhouette can be stronger")
- Judge the animal as a plain BLACK SHAPE from the front, three-quarter, side and above, beside the living one cut out the same way. Each part has to be told apart by its edge alone: shell, eyes, claws, polyps, every leg.
- A reared crab carries its WHOLE shell above its legs: the knees stand at the height of the chin, never beside the flank. The ground is then `ground` below the breast line; `sit` and the breast line go down with it.
- Legs must keep a bend: rest length over the two long pieces at most .85, or the feet let go when the body sways.
- `hull.rim` (how sharp the shell's side edge is) and `hull.tooth` [length, half width] give the edge a corner that shows in the outline.
- Arms: `hip`, a long upper piece, an elbow, a palm (`joint` = how thin the skin between two pieces is), then two fingers. `grip` opens the fingers in the plane ACROSS what they hold, or the column runs through a finger. Polyps go forward and outward, clear of the face.
- `hair_on` = a weight for hairs on each piece of a limb. `polyp.waist` = how wide the held column is along its length, pinched where the fingers close; `polyp.foot` = how far it reaches below them.
- Mouth plates: `swell` (how domed) and `lip` (how high the rim stands); plates that meet to a seam, no open hole between them.
- The broad body's shade under the sun is five short rods side by side (`_slices` in shell_animal.gd), each as wide as its own skin: one rod threw a pill longer than the crab.

## Legs that lead to the face (0.7, after "Refine the legs too", "Legs should help draw attention to the face")
- `limbs.*.form` {bow, ridge, furrow} draws a walker's leg piece by piece: narrow where it leaves the body, the thigh a flat blade, arched above and widest past its middle, a short knee piece, a rod that thins, a long nearly straight claw. `bow` = how far each piece arches, `ridge` = the edge along its back, `furrow` = the shallow lane down each side. `high` makes a thin leg deep: thin from the front, a blade from the side. Skin between two pieces (`joint`) nearly as wide as the leg (.95): thinner and every knee becomes a bead.
- The legs fan out from one place under the chin, so that their lines lead there. Arms wear the face's cream and hold clear of the legs; legs wear their own quiet colour.
- The coat goes quiet toward the feet and toward the back pairs: bands thinner and paler, dots smaller and duller, but never none. Strongest contrast beside the face.
- `look_first.py` gives the face's pull over the legs' (aim over 1.9) and the picture as it reads at a glance.
- A leg pulled nearly straight in one of the acts turns its claw with a jerk (W3 in tests/run_shells.sh): raise its knee until rest length over the two long pieces is under .80 for the middle pairs, .83 for the front.

## A clear shrimp with a face (0.8, the red cleaner shrimp part by part)
- `face` = how much the body inside narrows at its front end (.42 when the word is missing); .16 closes the face under the eyes, as on a cleaner. `carapace.widest` = how far down its side the chest is widest (.52 when missing); .42 = higher up, so the breast narrows downward like a wedge. `carapace.fold` = the ledge of the shell's hem over the gills.
- `antenna.foot_r` = the big round foot of the long feelers. They root right UNDER the eyes; a foot of its own width fills the hole an open face leaves.
- `mouth`: each limb is a line with a KNEE (two points close together at its top), rooted under the chin, up and forward, then folded back down and inward; the pairs lie nested, one behind the other. Straight ones side by side read as a row of fingers. `hair` = [from, to] along the limb where it wears hairs (only the shin). The outer pair stays inside x 1.04, y .16, or the claws cut it while it grazes (W7).
- `fan.tilt` opens the tail blades toward the side, `swim.hair` and `tuft` = hairs on the swimmerets and the last segment.
- `skin` = how thick the clear skin over the organs is, `flesh_k` = how much flesh stands between them (.60 when missing; .35 = glassy). Organs in ONE hue and different depths; two hues read as paint.
- The picture's alpha is stored on the same curve as its colours: .014 is seen as .12, .09 as .33. For a clear belly `veil` and `haze` must be a tenth of what looks right on paper.
- Judge pictures are taken near (`NEAR=.74`, face `.50`) and without a flash of caustics on the slab.

## The whole animal at a glance (0.9, the red cleaner shrimp after "I can't say it's truly better than the last")
- `lean` [degrees, x, z] carries the body nose up over feet that stay where they stand: the legs' points after the hip are written in the world.
- `carapace.wedge` (1.9) narrows the shell toward the ridge, so the head is a wedge and no egg.
- `organs[].fill`: one soft body that fills the shell from a closed face to the tail (`mass()` in shrimp.py). `front` = its cross sections before x .6 [x, lowest z, half width (0 = the shell's own), how far under the roof], `low`, `blunt`, `wide` = how close it comes to the hem, how square, how close to the side walls. Two of them in one another: a dense `core` that carries the paint of liver, gut, gills, muscle and roe, and a pale `flesh` (`"soft": "flesh"`, whole up to its rim) that lets half of it through. The flesh has to touch the walls: a gap of .04 is a halo of plastic wrap.
- The flaps that hang past the flesh are solid (`flap()` in the coat); clear is only the window in the flank. The inside of a painted plate is honey (`lining()`), or the red shows through the flesh as brown rags.
- `antennule.smooth`, `antenna.smooth`: a thick feeler root is ONE skin over its joints (`stalk()`); pieces pushed into one another show as a row of cups from the front.
- A glass animal wears its see-through surface at every distance: the coarser levels count both surfaces, so `rows` and `round` of the organs decide whether level 1 stays under 8800 triangles. In test_shell_animals.gd its row needs `"glass": true`.

## Claws that are shields, small arms that are petals (1.0, the harlequin shrimp)
- `great` = claws as large as the chest: `hi` / `lo` are the outline above and below the line from wrist to tip, `fields` the patches of colour as polygons read off one living claw that shows it broadside, `soft` how round their corners grow, `wander` how far their edges stray, `grow` how bold they are, `puff` how far each swells out of the plate, `bulge` and `thick` how much body the plate has.
- The second finger (`finger`) is a piece of the plate BEYOND a dark slit, in the plate's own plane: `lo` steps back where it begins. Laid on top of the plate it looks like glass, with a gap and stripes like a banana.
- `face` turns the shields: half to the front, half to the side. Fully to the front they are narrow clams from the side.
- `pads` = the small arms as `cushion`s: `dome` on the outer face, `hollow` .3 = a third of it on the inner one. A cupped lobe (below 0) is an empty shell from the side, an even one an egg. Two arms with air between them, so that the mouth shows.
- Round, separate spots of uneven size. Large ones that merge are nearer to some living animals and still read as camouflage.
- `ground` (record) lowers the whole body onto its legs. `tail.rings`: `corner`, `point`, `step` = tail plates with edges that overlap and pointed lower flaps.
- A picture on the grey stage shows less than half of what one sees in the lagoon: choose the last version there.

## Fans that are baskets (1.1, the porcelain crab)
- `nets.pieces` = the five pieces of a fan arm: `r` (half widths from root to end), `flat`, `lobe` [where, how long, how far] = the round flap on the outer edge, `arch` = how far a piece bows out. Pieces that are pinched at both ends read as a string of beads: let them overlap (`over`) and keep the ends as thick as three quarters of the middle.
- `nets.fans`: every fan stands on ONE piece (`piece`, `span`) and opens `[from, parting, to]` in degrees. All hairs out of one point look like a broom; along the edge of the piece they look alive. `comb`, `bow` = away from the parting, `hollow` = the basket, `curl` = how far a hair has turned at its end (95 degrees). A flat fan is a board from the side.
- Judges want the shell free of hairs: no fan on the lowest pieces, the arms wide apart.
- Hairs: gold only where they stand, silver on the way, half clear at the tip. In fish/shell_hair.gdshader a hair is a ribbon that turns to the eye, and its alpha stays under .98: at 1 it writes a depth, and a grey ring stands round the root of the fan.
- `hull.orbit` [how deep, how far the brow stands out] and `hull.beak` [how far, how broad, how high]: an eye that lies in a notch under a brow, with a point between the eyes. An eye on the rim is a glass bead.
- A white face behind white arms is a heap of lumps: the plates of the mouth are amber and lie further back.
- Claws: `keel` [where, how broad, how much] and `edge` .86 make a plate with a ridge; `edge` .62 is a boxing glove. No claw lower than .1 over the ground, or the shade on the ground cuts a grey band across it.
- Dark spots lose their gloss (alpha .007 in the coat, which is seen as .08), or they look faded wherever the light falls on them.

## A new species, in this order
1. One sharp photograph from the side (a crab: from the front, and one from above). Read the outline in its pixels into a record.
2. `--shape`, then `clay.py --over`: lay the grey body over the photograph and move the record until the outlines meet. No coat before that.
3. The coat, read off the same photographs in layers.
4. `engine/godot/tools/shell_shot.gd` for pictures and films (a crab walks with `WALK=side`), `tools/shell_in_place.gd` in a real place's light (`--scan` finds where it can stand), `tools/shell_in_lagoon.gd` in the calm lagoon (up in a minute and a half; `SCAN=1` finds places in 20 s).
5. `engine/godot/tests/test_shell_animals.gd`: add a row.

## Sea star (star.py)
`python3 star.py fromia_monilis OUT` (15 s), then copy OUT/body*.glb to engine/godot/assets/creatures/sea_star/ and import. 12 cm, on its back, food for the harlequin pair: fish/sea_star.gd, arm(1..5) = where a shrimp eats. Measures are estimates, no photo traced.

## Arms that end in hands (1.2, the banded shrimp)
Word `arms` in a shrimp's record: `line` = hip, elbow, wrist, hinge, tip, where they stand in the world; `open` = which way the two fingers part; `upper`, `wrist`, `palm` = half widths along each piece; `flat` = how thin the palm is; `fingers`, `gap` = how thick they are and how far apart at root, knee, two thirds, tip; `thorns` = rows (where round the piece, how long at its root end, at its far end); `hair` = (how many on the palm, how long). Bones stay clawa .. clawe.
- What made it another animal at a glance was the STANCE and the thickness, not the paint: arms raised above the head like a boxer's, palms half as wide as the body, a slim tail behind a full chest. In the old one the arms hung in front of the body and were a third as thick.
- Thorns stand in rows like the teeth of a saw, the longest on the two edges of the palm; scattered evenly they read as fur. They wear the skin they stand on, so a dark band has dark ones.
- A band has a dark plum middle, blood red round it, a rim that burns orange, and an edge that frays into single stars. A smooth glow round it reads as neon.
- The face behind the mouth limbs is a deep colour (wine), or it reads as an open mouth with a tongue.
- The long feelers leave the head forward and up. One that first goes down reads as a hose.
- How much of a clear piece one sees is written as seen(0..1) in its coat: the picture keeps alpha on the colours' curve.

What the judges' notes taught on the last pass:
- Elbow and wrist bend hard. One even curve from hip to hand reads as a striped stocking.
- Nothing dark under a pale brow: it reads as an open mouth. A white blaze from the brow down makes the face.
- The long feelers point mostly forward in the record; the movement turns them outward by itself.
- White that glows inside a clear shell, soft at its edge, is alive; the same white on the shell is plastic.
- The second leg's knee stands behind the arm's root and a little lower than it, or the arm cuts it in the snatch.

## Eyes stay free (crab.py, words `sight` and `swing` of the nets)
A fan's hairs end where they would cross what the eyes look at: a cone in front of each eye, tried at rest and with the arm swung down and folded in, as it is while the crab feeds. In the lagoon hairs had lain across one eye, which no picture at rest shows.

## Glass with a heart (1.3, the clear shrimp)
- The first try copied the colour of one photo (green jelly). It sank into green coral and no longer read as this shrimp: judged worse than the old one. Red and white marks on clear glass are its sign; keep what is good in the old body.
- "Milky plastic film" was the paint, not the light: `glass(k)` and organs are kept on the colours' curve, so .13 stands there as .4. A tint of the head and the muscle of the tail at .15 made a wall of milk. Now .01 and .05.
- What lies inside must be dense and darker than one wants it: light and the clear walls before it make honey into cream. An orange liver and golden eggs under the belly (organ `eggs`: beads, each with its own bright point) are what one sees from a step away.
- A rim that only mirrors the water beside it is not seen before that same water. `rim_light` and `rim_pow` in fish/shell_hair.gdshader give clear glass a bright unbroken outline (0 and 3.2 leave the others as they were).
- Limb word `gape` [half way, at the tip]: how far the second finger of a small pincer stands off. Open tongs read as hands, closed ones as a felt pen.
- The two long arms held out in front at the height of the chest made it another animal at a glance; hung down they were three more legs.
- Walking legs carry few, uneven bands with clear stretches between; the arms keep all of theirs. Every limb banded alike is a tangle. Leg roots stand apart along the chest, or all legs come out of one knot.

## A tail under the body (1.4, the porcelain crab)
- `flap` in a crab's record: the tail folded under it, from behind the shell down and forward along the breast. `line`, `wide`, `thick`, `rings` (plates), `cup` (its sides bend in round the body: without it one looks between tail and body from behind, and it reads as a rolled sausage), `fan` (the small blades at its end). It begins INSIDE the shell, under its hind rim, or a gap shows.
- Its bones are flapa, flapb, .. as in a limb, never a1 and tail: by those names the game knows a shrimp and moves plates a crab does not have.
- The tiny last legs are a limb like any other (`pick`, three pieces and `pincer`), folded over the hind rim of the shell. Laid along the last walking leg they are cut by it whenever that leg wipes.
- Under the belly it stands .07 over the ground at rest; lower, and it dips in when the crab ducks.

## Eyes that sit in a head (1.5, all of them)
- `eye.cup` = [how high its edge hangs over the eye in degrees above level, its edge below, how thick, how far the brow leans outward]. The skin of the stalk runs on round the ball and reaches farther over the top. Three blind judges out of three called the bare ball "a glued bead"; the cup answers it with form, and its edge lays its own shade on the ball (`eyecup` in shrimp.py). The brow leans to the OUTER side: gentle. The other way it scowls.
- It is the edge of a shell, not a lid: it never moves on the eye and never blinks (Gary, 28 Dec, on the fish: no eyelids).
- From .9 m on there is no cup in the mesh: the ball wears it as a picture, and where the picture's alpha is 0 the shader makes no eye (fish/shell.gdshader `wet`). Look at that level close up with LODM=.05 in tools/shell_shot.gd, or the cup pops off and on as she swims by unseen by us.
- The bright window in the eye is white in its core with a blue hem and a soft edge. A flat blue disc reads as a sticker.
- The pupil needs a colour round it that is clearly lighter than it is: deep gold beside a red brow, not brown.
- Two round marks side by side anywhere near the face (mouth plates, arm joints) are a second face. Take them off.

## A seat on a living thing (1.6, 29 Dec 2026)
Gary, 29 Dec: "Wait for an anemone home". `engine/godot/adapters/godot/soft_perch.gd` seats any shell animal on any soft one (SoftLife); `blockout/blockout_perch.gd` puts it into a level (record "perch"); stage `tools/shell_on_soft.gd`; test `tests/test_soft_perch.gd`.
- An animal set down on the anemone's skin sinks out of sight: its arms are 9 cm long, the crab is 4. Set down higher it stands on air. What is true in life is a balance: it presses the arms down and stands on them. So the seat works out the arms beside it
  with the shader's own curve, tries 8 heights, and takes the one where most feet find an arm and no arm goes through the shell.
- First the arms gave way through LeafMovers, as they do to a passing fish. They stood a finger away from it all round, and three judges of three said: it hovers. An arm that is touched does not flee, it LIES against what touches it. So the skin is told who sits there (`SoftLife.sit`,
  round capsules for shell and claws) and each arm leans just as far as it must to lie against him: need = thickness of both less the distance, over the lever of that place on the arm; three places along it, twice over (`make_room` in look/soft_life.gdshader, `_given` here: the same numbers, test SP6).
- Each arm leans away from where the animal STANDS, by its own root, not only off the nearest part of him: pushed off the nearest part, arms crossed before his face. One more capsule before the face keeps it free; arms there lean outward only.
- Soft shade (`rest_shade`) lies on the arms where he and his feet touch them, point by point: that and the closed nest took the hovering away.
- An arm starts in the flesh with a wide foot (`rooted`): lit as the flesh it grows out of, dim between its neighbours. Without it the bared feet beside the crab looked sawn off: the first thing all three judges named.
- It rides: each tick the arms under its feet are asked how far the water has leaned them, and the animal is carried by their mean (ShellAnimal.carry). One sum of the waves for all feet is enough: no foot strays more than 2 mm from its own arm.
- Its soft shade lies on the skin between the arms (`shade_on`), not on the arms: laid over them it was a dark staircase.
- White on cream is lost from a metre: the crab's coat went from straw to clean porcelain (`china`), its red drops stay. Dark between the arms does the rest.
- Look for the seat with the neighbours in mind: each clownfish has its own place to hide. Ask the family where (`nest`), and sit between two of them.

## A tail held straight up (1.8, 2 Jan 2027, the anemone shrimp Thor amboinensis, second body)
- The first body lay exactly on the outline of one photograph and Gary said "Not yet, keep improving": that animal held its tail half down, and our fan stood open: one thick cigar at a slant with a feather duster. Lay twenty photographs side by side as THUMBNAILS and trace the carriage the species is known by, not the sharpest picture.
- What makes it this kind, in the order the eye takes it: a low level head; a notch; a tail that goes straight up, humped over the third plate, each plate narrower than the last; a fan shut to a point. All of it is `tail.top`, `tail.hem` and `fan.shut`; no new geometry. Back shell as long as it is deep; legs 1.3 units tall, or it crawls.
- `fan.shut` = lancets that lie round one another like a bud (`out`, `sink` = where their roots stand; `tilt` 2.2 turns the outer pair on edge). Its bands are painted along the fan's own axis, not along each blade, or they break into a chequer.
- `tail.arch` = degrees the tail is bent up at each place where two plates meet, for a photograph of another carriage; `swim.local` = swimmerets that hang from their own plate; the fan's upper side is the back's side whichever way the tail points.
- The flesh inside (`organs`, `fill`) stays narrower than the narrowest plate that lies over it there; before, it showed in zigzags at the seams of a slim tail.
- Marks (`_shields`) are measured along the bend of the skin, and only on their own side: measured flat, a shield on the back ran down the whole flank.
- Marbling = drops of cream that run together on a dark ground (`_drops`); clouds and winding lines both read as stains. Painted for the garden's sun: twice as dark as it looks right on the grey stage.
- Chestnut, not orange: light through amber flesh gives all the orange it needs. Colours were chosen in the calm garden (tools/place_look.gd, FRESH_SHELL).
- Amber is not a window for thin limbs: `clearness` .22. A white eye with a black dot is a toy's: `look.iris` = a coloured ring round the pupil. First feelers between the eyes are two pipes across the face: splay them out below the eyes.

## A mother with her eggs (1.9)
- The plates carry the eggs, they do not hang under them: over her eggs every plate's hem reaches lower and stands wider, and one soft body of eggs fills that cradle from wall to wall. So her outline alone says it: a deep round belly between chest and tail.
- Record word `eggs` = {from, to: along the tail's knots; low, full: one number a knot, how far the hem hangs lower (units) and how much wider the plate stands; past: how far the eggs bulge out between the hems; fill: how near they come to the walls; r: an egg's half width; colour: [where light gathers, yolk, the deep between two]}; built with `--eggs`, without it the same record gives the same animal without them. About 1,200 triangles.
- `chest` = how much lower her back shell hangs behind, so that chest and belly are one curve; the hems of the last two plates hang lower too, or the belly ends in a hard corner under the tail (three judges of three).
- The flanks over the eggs are clear (coat `ring`: what hangs past the flesh is solid gold elsewhere, a film here), so the eggs lie IN her and go soft toward her hems.
- Over them the red runs as one even band to the last piece, her own flesh ends clear instead of dense, the pale rims of the plates fade: each of these was a hard line across the eggs ("wires").
- Single eggs are in the skin of that body: seeds as far apart as an egg is wide, each a low dome, its neighbour parted by a weak line. What is weak near by is calm from afar. (1.8 had 1,500 true beads on a bed under the hems: a bag of hard pearls that belonged to nobody, and noise from two metres. Gary: "Not yet, keep improving".)
- Her own flesh keeps its old place above them (`tB0`, `tW0`); the small swimming legs hang on the new hems, a quarter shorter: their tips show.
- Gary on the calm one: "Can the eggs be more prominent". What did it, beside a living mother: the eggs yellow green against her orange chest (the plates over them hold no amber of their own now), the red band a little narrower over them, the belly a quarter deeper, an egg .034 wide and `bead` 1.9 (1: a calm mass, 2: one can count them from near by). `high`, `mid`: how far up toward her back they go, how low their widest line lies.
- Bones eggsa, eggsb .. one under each plate, for the movement thread: she fans them.

## She and he (2.0, 2 Jan 2027, after Gary's "Let's add sexual dimorphism as well")
- Record word `forms` = {female: {..}, male: {..}}: words laid over the kind's own (`other()`); `{"*": .9}` = nine tenths of the kind's number, or of each in a list. `shrimp.py RECORD OUT --form female`; the body goes to `assets/creatures/<kind>/female/`. The form's `sex` is what the coat asks (`o['shrimp'].r.get('sex')`).
- Only what a source shows for the species is built. Banded coral shrimp: she is larger and carries blue green eggs. Harlequin shrimp: she is larger and her belly plates are blue and violet, his are bare. Cleaner shrimps (Lysmata) are both at once: no pair to make.
- Size alone is seen only where both stand side by side. Each needs a sign of its own, and where the legs do not hide it: her blue plates hang below the flank as leaves with a crisp edge; smeared over the flank they read as dirt.
- `tools/shell_shot.gd` MATE=male/ puts both on one slab.

## Eggs in a body of glass (2.1, the clear shrimp's next body)
- `eggs.cloud` (0..1): how much of the light behind them the eggs hold; they thin out toward their rim. `taper` [front, back]: how much of its length each end takes to close. Drawn with the organs, before the marks on her plates: drawn after them they cut every red mark to crumbs.
- Glass is read by its marks. Marks from large to fine in one field (56 of them), the large ones on the plates' hems, clear glass between: that is the kind's sign at a glance. All of one size is a pattern, all soft is a stain.
- A hump filled with orange (flesh, liver and eggs in one haze) is no glass. Keep the top of the hump empty: one sees the sea through it, and that says clear better than any rim.
- A wholesale change lost against the old body a third time (soft marks, beige legs: 51 against 50). What won was the old body's legs, banding and hump with the new marks, eggs and fan.
- Anemone shrimp, she: larger, dark red eggs behind clear flanks under the saddle of her back, the white shields stay over them, and the belly hangs deeper than the chest (photograph of a living mother: iNaturalist 180904236, brianmayes, measuring only). Males are smaller: the same body, `size` in the place's file.

## A mother crab (2.2, the boxer crab)
- Record word `eggs` of a crab (`crab.py`, `bowl()`): one round mass between her breast and the tail folded under it. `at`, `half` (length, width, height), `top` (narrower up where the legs leave), `tip` (its front hangs lower), `rough` (never an even bowl), `r`, `stand` (how far each egg stands out), `colour`, `bead`. With it goes `flap`, the broad tail of a female that holds them. Bone eggsa.
- `ball` (coats.clutch): eggs are round and touch, the dark is only what lies between three of them. Without it they are pressed together like cells: read as orange peel or corn.
- Gaps too dark: polka dots. Eggs too large: a bowl of berries. A pale rim under them: a real bowl. Fine, dense, a little irregular, tucked up so that legs and breast overlap them: a mother (photographs of living ones, measuring only: iNaturalist 20093613, 20292848, 396874244, 19296226).
- Her red belly is the first thing one sees from two metres, more than any change of her coat.
