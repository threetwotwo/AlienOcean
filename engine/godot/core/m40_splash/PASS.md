# Splash and wake: what breaks the water's surface

One system for everything that goes through the surface or moves along it: the girl, a leaping animal, a ship, Atlas.
Gary, 28 Dec 2026: "This requires layered splash/water surface wake work." "Also make it work for ships later." "And animals that breach the surface. Can use stand in"

Prior work: the Unreal tank's ripple sim, breach and spray v175 to v244 (openocean_tank_v374.py; shelved, "still not quite right"), look/pop_rings (eight ring sums a
pixel, replaced here while awake), look/sea_foam.glsl (whitecaps, 39 cm a texel: too coarse for a body), adapters/godot/sea_spray.gd (wind spray only).
What Gary said of the old spray, and what follows from it: "way too subtle", "tear it into jets and sheets", "less uniform (last one looks like smooth bell)",
"bigger and random, like an explosion", "should be white water", "still not seeing water falling/droplets", "bright droplets that fall on the surface";
stretched cards that reached the lens were his "it's the spray. it has always been the spray".

## How: a body is a few beads, each with a radius and a volume
One law per layer, no amounts by hand for each body. adapters/godot/sea_touch.gd takes the beads each tick.

| layer | what it is | where it comes from |
|---|---|---|
| 1 dent and rim | the water a body pushes aside | a bead's volume V under water at depth d lifts the surface by V d / 2 pi (r2 + d2)^1.5 (Havelock's source); moving, it takes it along |
| 2 rings | trains of ripples that run out, long ones first | the pool: each wave length at its own true speed (gravity and skin tension), look/sea_touch_*.glsl |
| 3 wake | the V behind what moves along the top | the same two, nothing added |
| 4 thrown sheet | thin skin of water round what goes in, torn from its rim into fingers | the wetted edge runs out at dc/dt (Wagner): early fast and thin, later slow and thick |
| 5 drops | torn off the sheet; run off a body that has left the water | flight with air drag, closed form |
| 6 white water | clots of drops, heavy | the same, where much is thrown |
| 7 small rings and pocks | where drops land | the biggest drops' landing spots go back into the pool |
| 8 foam | where the pool breaks and white water lands; carried, thins to lace, gone | the pool's own map |
| 9 air below | bubbles, froth | core/m34_bubbles, in the game already |

## Pass checks (tests/test_splash.gd unless said)
- SP1 a wave of 0.1, 0.4, 1.2 and 6 m runs at its true speed, within 3 %.
- SP2 volume: a bead lowered into still water raises the pool by its volume before the rings leave (height over it within 5 %, volume near by within 12 %: each square holds its own waves only); taken out again, under half a millimetre is left.
- SP3 wake: a body of 2 m/s along the top draws a V whose waves fall to half between 19 and 26.5 deg to each side (Kelvin's 19.5 plus its soft edge), the same at 1.6 and 2.4 m/s.
- SP4 drops: all of them leave from the edge of a body that is in the surface at that moment (within 3 cm), fly down at g less drag, and none is seen under the water.
- SP5 size follows force. Gary, 28 Dec: "Splash size should act accordingly to how much force one uses when breaching the surface" and, on the first film, "Right idea, make it bigger", on the second, 2.5 times as high: "The splash is far too strong. Find balance. Use real life". 0.3 m/s throws nothing; going in at 1.2, 2, 3 and 4.5 m/s
  each step throws at least 1.4 times as high as the one before; her dive (3.6 m/s) throws to between .6 and 1.6 m, the dolphin stand-in (2.6 m, 7 m/s) to between 2.5 and 6 m (life: about as high as the body fell; SeaTouch.WILD, the one number of art, adds a tenth to the speed).
- SP6 torn, not a bell: the rim's height round one splash differs by at least 40 % between its high and low places; two dives with other seeds differ.
- SP7 the same at 30, 60 and 120 ticks: number of drops within 10 %, highest drop within 10 %.
- SP8 rest: asleep 6 s after the last touch at the latest; asleep no step, no read, the sea's programs lighter than today's (tools/m1_weight, sea from below under 8,267).
- SP9 AO_SEA_TOUCH=0: the picture of today without rings and splash.
- SP10 cost: her dive under .08 ms a tick on average and .4 ms in its dearest tick, the building (once, while the place loads) apart; the chip .5 ms (To5G's figure, 28 Dec; the Mac times it).
- SP12 the white a dive leaves is over half closed at once and gone in seven seconds (four until the critique of 28 Dec: "no white water stays"); SP13 a square of the pool that moves on brings nothing from its other side; SP14 a hull that sets off draws no ring of white where the small square ends (28 Dec: it did, a cut-off that was a step in the water).
- SP15 where a wave climbs a hull, the hull shows through it (splash lab, WHO=ship SPEED=4 at 2.0 and 3.3 s: no band of plain sea across the grey; until 28 Dec there was one, for the view through the surface only knew what lies under the level sea).
- SP16 strength (Gary, 28 Dec: "Splash size should act accordingly to how much force one uses when breaching the surface"): coming up with her jets full she lifts water at least 1.25 times as high as from a plain swim, and never higher than her own speed would carry it (5 m/s: 1.3 m; life: what a leaping animal lifts with it is little and breaks up into small drops, Chang et al. 2019, Jumping dynamics of aquatic animals); no row is taken back while its water is in the air.
- SP17 clear water (Gary, 28 Dec, to our "the white pieces look like torn cotton, real water would be glassier": "Ok. Effects we can hear"): what leads is whole water, clear strings that neck and part into beads every nine string radii, 1.9 times as wide as the string (Rayleigh and Plateau: how every thread of water breaks), no bead over 9 mm; white only low down, where air is beaten in; fine spray hardly seen for a body her size.
- SP11 nothing burns: no patch of foam or drops over the white of the sea's own foam (picture, noon).

## A swimmer's own wake (2 Jan 2027; Gary: "Girl doesn’t make her own wake yet?"; tests/test_swim_wake.gd, HALF=1 and HALF=2 run side by side)
What makes it, in look/sea_touch_wake.glsl: the body drags water along and stirs it up; what is stirred boils in domes that run apart and sink between each other, so foam gathers into a net by itself; above 1.2 m/s air goes under and feeds the foam for seconds; the furrow a body leaves sends out the two arms of waves. Slow = nothing, fast = most, no speed is asked for by name.
- SW1 drifting (.3 m/s) she leaves nothing. SW2 the foam behind her grows with her speed: 1.4, 3.4 and 5 m/s. SW3 the arms stand 1.5 to 20 cm high. SW4 never thicker than it can lie, no spot without a number.
- SW5 less than half of the spot where her head goes through the top is foam (first film: white lay on her back and hid her). SW6 the same at 30 and 60 pictures a second. SW7 nine seconds after she stops it is gone.
- SW8 foam she swims through slowly runs to both sides, not into one white line.
- SW9 by picture (tools/wake_girl.gd GEARS=1 CAM=over): slow, full speed, jets; no flicker from picture to picture, no cut edge (in a storm: tools/storm_lab.gd GIRL=over STICK=1).
- SW10 whoever floats is told to the sea: the game's ships and Atlas by themselves (SeaTouch.plug_tick), anything else by SeaTouch.hull (tools/splash_lab.gd WHO=sub, SPEED=0 and 3). At a water line no step of colour and no hair of blue (WHO=line R=1.1 SPEED=0 SAND=1).
- Off: AO_SWIM_WAKE=0. Cost: the sea's pixel program round a swimmer 7,653 instructions (11,579 before), from below 9,704 (14,228).

## What stands in the sea (2 Jan 2027; Gary: "Water surface not reacting correctly to half submerged objects"; photo: sea rock just after a wave, Dietmar Rabich, CC BY-SA 4.0, plans/look/rain_jan2/7_wet_rock_photo_now_before.jpg)
The photo: white all round the rock's foot, as wide as a third of the rock, widest where waves strike and to the lee, solid at the rock and lace farther out; white strings where the last of a wave runs off it; dark sea between. Nothing of it in a still lagoon.
What makes it: SeaTouch.stone(id, node, ...) takes the thing's own skin once, as 1,400 points; those that stand at the water now are its edge. There the water boils and takes air as fast as it goes along the skin, gullies more than flanks, runs out and off to the lee, and ages by the wake's law, longer the larger the thing. In the game: a node in the group "sea_stones".
- ST-A tests/test_splash.gd SP19: white lies within a fifth of the rock's width of its real edge, on all eight sides, more than three times as much in waves of 1 m as of 45 cm, none in 5 cm.
- ST-B by picture (tools/storm_lab.gd THING=rock OWN=5 TALL=12 OVER=2.7, and WHITE=tank TALL=34 OVER=11): no even ring, no gap between white and rock, no white standing in the air, no flicker. TOLD=balls = as before.
- ST-C what floats goes up and down with the sea, no hop at each reading back (tests/test_glide.gd; found by the rain thread).
- ST-D no drop, sheet or mist of a splash is drawn inside the ship's cabin (HazeProgram.ball).

## Climbing water: one solver for whatever the sea strikes (2 Jan 2027)
Gary, 2 Jan: "Right direction. Continue" "Until you are happy" (of the rock), then "Climbing surfaces" "White water solver". adapters/godot/rock_wash.gd, look/rock_wash.glsl: a pool of shallow water over the thing's own shape seen from above, which is the sea at its rim. tests/test_rock_wash.gd (RAFT=1 = only RW7 to RW9, FOAM=1 = only RW10 and RW11):
- RW1 still water round a rough rock stays still (under 1 cm/s).
- RW2 before a wall the crest stands as high as the law says, twice the wave's (.8 to 1.3 H). RW3 on a slope of 45 degrees it climbs 1.0 to 2.0 H. RW4 a round rock: highest before it, lower beside and behind, all of it runs off between two waves.
- RW5 where the pool meets the sea there is no step (under .04 H). RW6 no hole in the sea under what falls off a ledge (under .3 H).
- RW7 a raft at 5 m/s over a still sea: deck dry (under 2 cm), the sea beside it within 1.2 m. RW8 water on her deck behind a low wall stays there and goes along (over 90 % after 2.5 s, half of it on the fore half) and piles up forward when she stops (over 58 %). RW9 she comes up from 2 m under: nothing stands higher than 2.2 m, no hole, the deck drains (under 5 cm after 4 s).
- RW10 what the pool beats white is foam in the touched water's own map: where the pool is white the map has foam (over 80 % of the places), none without a pool, and two seconds after the pool is gone more than a third of it is still there.
- RW11 a hull told as balls has no hollow that holds water, and no gap between them that the sea could only enter from above.
- RW12 a stone that leans out over the sea is a roof, not a wall: under it the water stands on what lies below (within 3 cm); a stone in the water line is solid to its top, also where two stones run into each other.

Gary, 2 Jan 10:02Z: "Right direction. Improve white water. Any ready made solutions online ?" adapters/godot/foam_grains.gd, look/foam_grains.glsl, look/foam_grains.gdshaderinc: foam the film way, a quarter of a million rafts of bubbles carried by the solver's own water. tests/test_foam_grains.gd (PART=1 = FG1 to FG3, PART=2 = FG4 to FG6, half a minute each):
- FG1 foam goes with the water: in a stream of .5 m/s within 5 %, and not aside.
- FG2 no rows and no weave: along the axes at most .18 more alike than slantwise.
- FG3 fresh foam closes (over 93 % covered), and after five seconds it is a net (30 to 85 %, eight holes and more).
- FG4 it dies softly: from one picture to the next under 3 % change, and 25 s later under 2 % is left.
- FG5 spray that comes down lies there as foam, where it came down (within 10 cm).
- FG6 when the pool moves the foam stays where it is (within 2 cm).
- By picture (tools/storm_lab.gd THING=rock, and THING=ship CAM=deck): no folds of cloth, no towers, no white splinters, no closed white on thin water, and in a storm the foam it leaves is the sea's own (adapters/godot/sea_water.gd), not a net beside it. White never ends like a cut sheet: foam, lace, milky water, sea.

## Her own foam, carried by her own water (FoamGrains 0.2.0 with TouchPool)
Same rafts as a rock's, a quarter the size, born where her pool says water is beaten white. tests/test_her_foam.gd
- HF1 three seconds at 3 m/s leave 3 to 14 m2 of foam, over 93 % of it behind her, within a metre of her line.
- HF2 none on her back (under 10 % of it covered), none before her (under .02 m2).
- HF3 two to four metres behind her it has opened (25 to 80 % covered): threads and holes, no band.
- HF4 14 s after she stops under 3 % is left.
- HF5 what falls in leaves its white where it fell (over .05 m2).
- HF6 who lies still in calm water makes none (under .01 m2).
- HF7 one to two and a half metres behind her lies over 1.3 times the foam of four to five and a half (a critic saw the trail grow whiter away from her: .91 then).

## What flies above a splash, as a picture (2 Jan 2027; tests/test_splash_look.gd, one blow of a dive on black)
- SL1: of its single drops fewer than one in ten is darker in its middle than at its rim (now 6 %; the glass balls of before: 57 %).
- SL2: its fine spray is drops with air between them: from one spot to those 3 and 5 spots off the light changes by .40 of itself and more (now .55; the soft puffs of before: .18).
- SL3: a minute later nothing of it is drawn.
- SL4 (3 Jan 2027): the water's mirror is never tilted by the edge of what a body leaves. By picture, her leap at 2.55 s, 17:54 o'clock: dots that flash within her foam 268, drops and gleams (before 1,527; the game until then 900).
- By picture (tools/wake_girl.gd, AT and CAM; DIVE=1 for the leap): threads are white, not grey tubes; old foam goes to lace from within; from below only air shows, no white ceiling; no white speckle in the sun's glitter.

## The storm: a big ship at Beaufort 11 (tools/storm_lab.gd)
Gary, 28 Dec: "How about stormy weather/seas too. Almost maximum Beaufort. Use big ship stand in. Foam work sprays etc". Waves, whitecaps and wind spray were there (core/world/sea_spectrum.gd, look/sea_foam, look/sea_spray); the
ship is one more body of the same splash system, on a pool four times as large (TouchPool.scale). One wind for all: the sea's own (30.5 m/s at 40 degrees), the same the storm sky blows with (skies thread, 28 Dec).
- ST1 what is thrown flies in the wind that raised the sea: a drop of 2 mm that is 2 s in the air at Beaufort 11 lands at least 15 m downwind of where it would in still air.
- ST2 the ship floats by itself: over 30 s its nose goes through at least 8 and at most 40 degrees, it never turns away, never leaves the water, never stays under.
- ST3 its bow throws water higher than its deck stands (7 m) at least once in 20 s, never higher than 30 m.
- ST4 no row is given away while its water is still in the air (256 rows; the ship used 200 a second at first, now a large body leaves them farther apart).
- ST5 cost: the storm's own (waves, foam, spray, ship) at most 1.5 ms a picture more than today's storm on the Mac; the splash part .5 ms as SP10. Not measured yet.
- ST6 the sea stands as walls, not hills: from crest to crest 170 to 260 m at a height of 11.6 to 12 m (`SeaSpectrum.young_storm`), never steeper than 1 in 15; the grown sea of the Beaufort table has 350 m, and seen from the water it was a plain (critique, 36 of 100: "cotton pads", "flat sea", "paint chips", "no wind").
- ST7 the wind is seen in everything: a torn crest is a flag, thick at the crest and thin downwind (`look/sea_spray.gdshader` 0.5.0), old foam lies in streaks at least eight times as long as wide, white water is brighter than the sky behind it.

From the photographs (plans/bubbles_dec27/storm/REAL_STORM.md; Gary, 28 Dec 2026: "Can the horizontal sprays be better? Use real life references for all effects", "10/10 sea foam too. For wakes or floating things"):
- ST8 foam is thread and lace on dark water, no sheet: on the near sea (the lower third of a picture from 8 m over the water) 4 to 20 % of the pixels are brighter than half way from water to foam. The Weather Service's force 9 has 8 %, NOAA's
  ship in a gale 19 %; the sea before this had 22 to 49 %.
- ST9 a sea breaks as much as was measured, whatever its shape: 1.5 to 5 % of it at a time, .45 to .6 of the foam map at force 11 (before: 8 % and .81, `SeaSpectrum._steeper`).
- ST10 spray leaves the lip that falls over, flies level out over the trough at the height of that crest and is gone in 4 s; at most a third of any crest line smokes; none keeps its height over the water under it (that was a carpet).
- ST11 no crest in front of a ship is painted over with sky or haze: a thing behind a wave has a wave before it, never air.
- ST12 behind a ship lie three lanes: the boil from her screws and, clear water between, the two lanes of her bow wave, all three opening into cells and threads.
- ST13 round whatever floats in a moving sea lies a thread of foam that drifts off in rafts; in still water there is none.
What Gary would notice first here: spray that hangs like cotton or stands in balls; foam in flat patches of one grey, with cut edges; foam that has nothing to do with where a wave broke; a ship that slides instead of riding; a bow that goes through
a wave and throws nothing; spray that flies against the wind; everything one grey, so that ship, sea and sky run together; waves that all look alike; drops as large as footballs beside the hull.

## What Gary would notice first
- water thrown before she touches it, after she is gone, or beside her
- a ring of equal teeth, a smooth bell, the same splash twice
- drops that hang, float, or fall at an even speed; none seen falling; none marks the water where it falls
- flat cards, glass shards, anything stretched toward the lens
- rings like circles drawn with compasses, all the same, or that stop at once
- foam as a round stamp that fades as one piece
- the body leaves the water dry
- a slow hand and a leap that splash alike
- it covers her (framing first)

## Critique of 28 Dec (independent, on the first films) and what became of it
| fault | root | mended in |
|---|---|---|
| near the lens cotton lumps and white pills | the size of a pixel came out negative: the picture's own matrix is upside down on Vulkan and Metal, so everything meant for "near" and "far" never happened | splash_drops: abs(PROJECTION_MATRIX[1][1]); near drops are clear with a rim and a spark, a clot is single drops |
| flat scraps with crisp edges | a torn skin was drawn on as long as a fed one | splash_sheet: it tears sooner, its rest is beads |
| spikes sink back as they rose | a clot held together all its flight | it comes apart after its top; twice as many drops mark the sea |
| the late jet: loose lumps | five rows scattered about the hollow | one column, tip first, joined by a skin |
| foam stamped on in one picture | the white was laid at once | _foam: it spreads over .45 s |
| the bubble cloud a separate pale ball | born under her eyes, as bright deep down as at the top | born where the water was hollow; dimmer and bluer with depth |
| no bow wave | rows .12 s apart are not joined | one skin, .055 s apart; foam strip along each side |
| she rises almost dry | run-off counted for dolphins | more rows, a skirt that goes up with her |
| round white puffs of cotton, some all alone at the edge | the fine spray (splash_mist) was as thick for her as for a ship, and every lump was a cloud of white grains | spray by the width of the body; splash_drops: a lump that leads is clear strings, shaded as a lens of water: the sky low in it, the sea high in it, its rim a mirror |
| white tufts that hang alone in the air and shrink to nothing (critique of the first glassy film, 46 of 100) | a lump thrown white stayed white for its whole flight, and slow lumps flew two thirds as fast as the fastest | white water that tears is strings and drops too (one shader, white over clear), it comes apart from a fifth of a second on; what is white leaves at half the speed of what leads, so it stays low |
| drops like ringed bubbles, a dark bar across them; a curtain of equal white dashes over her head; pale cards before the lens | the sea in the lens of a drop had a hard edge; every row that ran off her gave 24 drops all round; near drops were drawn sharp | a soft turn from sky to sea, one hard spark on the sun's side (from afar one drop in ten); `SplashFlight.runs`: 11 drops in three strings; a drop wider than a hundredth of the picture fades |
| a plate of foam with one outline for seconds | thick foam wore away slower than thin, and its thickness hardly varied | both wear at nearly the same rate; the patchiness is half as strong again, so it opens into lace |
| the storm (28 Dec, critique of the stills 49 of 100): the ship's water a woolly mat with a strip of dark hull under it | every puff as thick as the next, all strands, at any height and age | three of a row's eight puffs stay low and dense at the waterline, the rest thin with height, with width (it is the same water) and with age, at last to mist |
| crest spray like searchlights, or smudges behind the crest | a card laid along the wind alone; its middle on the lip | the card is the outline of a flat cloud, its windward end on the lip and thickest there |
| a storm that reads as low swell | the eye stood 8 m over the water, higher than most crests | the eye rides the wave it is on, 3 m over it (CAM=trough) |
| storm foam in pads and pepper | fresh foam was a smooth heap; cells of two pixels were drawn one by one | the wind combs it into streaks; from two pixels down a cell is its mean |
| foam up close like stained glass or a giraffe's coat (film from the trough): clean lines round big panes | two nets laid over each other; the small cells closed to flat white before the big ones did | holes within holes: the big cells say how much foam a small cell has, so what is left between them is pierced and frays (within some 100 m; beyond it their means) |
| pale soft squares in the air before the ship | a veil of spray right before the lens, metres wide, with nothing to see in it | a veil or burst fades as it fills more than a twentieth of the picture |
| a wake of three carpets that begin away from the ship | foam laid only from half her length aft, no air under it | the curl at her stem, faint foam along her side, then the two arms; milky water under all of it |
| tufts beside the buoy | what drifted off was as thick as what had just been made | thinner the farther it has gone |
| a gap between the buoy and its part under water, a thin red line below | what is under water is drawn for a LEVEL sea (port_view, sea_seen); in a trough the part between the waves and the level is bent too | open: the water thread's (film light, 4ynp) |
| Gary, 28 Dec 16:19Z: "the foam/crests seem to be wobbly/jiggly" (a fixed pattern painted on the same sea only stretched gently: the water was not it) | six things. The white of a breaking crest was drawn as rolls, long smooth curves bent further than their own size, and stretched like jelly; steep faces mirrored the horizon's light where there is only the next wave to mirror, and a facet with its back to the eye was stood up level, so pale spots and rings swam about; the foam map was read at one spot of a pixel metres long, so far crests wore rows of dots that jumped; edges and heaps stood still while the wind carried the foam through them; new foam reset the place of the pattern it joined; the break clocks ride with the foam while spray was thrown from fixed places, so flights stopped, jumped or showed for one picture | look/sea_foam_lace 0.3.0 (lumps in lumps, edges frayed by the same lumps and running out into pits and crumbs); look/sea_spray 0.7.0 (thrown from places that ride with the foam, one flight a slot, flown to its end; no pads under force 6); look/sea_top 0.15.0 (from 4 m/s of wind up); look/sea_foam_shade 0.7.0 (four reads along the pixel; sea_foam_run, one clock for all that is drawn on the foam); look/sea_touch_press |
| our own look at the last film: the spray on the big ship's side ended on straight upright lines and little rectangles | every puff of fine spray is a flat picture held square to the eye; where it crossed the hull, the hull cut it | a puff has a thickness (its radius): what hangs before the wall is seen, and it thins to nothing at the wall (`splash_mist` 0.4.0) |
