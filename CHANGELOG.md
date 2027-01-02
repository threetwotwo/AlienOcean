# Changelog

Newest first. Format: version, date, milestone, what changed, what it supersedes. Rules: VERSIONING.md.
Entries 0.1.0 to 0.5.0 were filed on 27 Nov 2026 from the audit log, memory index and handovers; dates are the
day the milestone was reached.

## The mother triggerfish at her nest (3 Jan 2027, animal stories thread; in the game since 3 Jan, Gary's card "Put the mother triggerfish and her nest in the coral trees?": "Yes, put her in")

- A titan triggerfish over her eggs in a sand hollow east of the coral trees. She rises, turns her side with the spine up, comes in short runs that end over a metre before the diver, follows upward and lets go to the side. Who hangs still outside and then comes slowly may watch her from under 4 m; haste takes that back. core/m35_lives/nester.gd 0.2.0, blockout_dwell.gd mind "nester", blockout_eggs.gd.
- Her crater is laid on the place's drawn sand: tools/blockout/sand_patch.gd reads the sand as bodies meet it, nest_dish.py makes the mesh and the stones (assets/world/coral_trees_nest_r1). Places: sandboxes/grey_nest (numbers, PASS.md N1 to N10), sandboxes/grey_tree_nest (T1 to T6). Checks: tests/test_grey_nest_alone.gd, tests/test_nest.gd.
- A level's ground may say how much one count is worth ("unit", m; .01 as before).
- She stands in the coral trees' own record (sandboxes/coral_trees: nest_place.json, world_dress/coral_trees_nest.json) with the fish maker's finished body, 20 m deep at level (53.5, -21.5); grey_tree_nest is now only a start beside her, for the test.
- Mended on the way: adapters/godot/foam_grains.gd gave a script error in every run without a graphics chip (--headless), since her foam went in.
- Rough: small in the picture from where the diver hangs; not seen at night, not timed on the Mac.
## Three close fish with better faces: bluefin trevally, bigeye trevally, clownfish (3 Jan 2027, close fish thread; Gary 2 Jan 18:39Z, card "Put the three close fish with better faces in the game?": "All three")
- What you will see: the bluefin's lower jaw is strong and round from its very tip on, where it thinned out under a pouting lip, and blue lines stand over its lip and round its eye, as on living ones. Both trevallies have skin for lips where they were polished metal, which read as a white wire, hooks at the corners and false teeth from the front; the jaw blade keeps its silver. The clownfish has a full soft upper lip whose fold runs down round the corner of its mouth, where it had a thin straight line. Nostrils are clean round dark holes, not drilled stars. The cheeks of all silver fish shine calmly, without cloudy patches.
- Measured on living fish, looked at only: four bluefins (iNaturalist 307755714, 106477328, 20915360, 136780823), nine clownfish seen close up; creatures/tracer/living/trevally.json and clownfish.json.
- Shared maker, for any silver fish: maps.py soft_lips (hardly a mirror on lips and the fold round the jaw plate; a plate without a mark of its own keeps most of its silver, PLATE_SOFT, or it looks like plaster; the two lips plain grey where no mark colours them, because bare paint that lay under a mirror is mint green in blue water); face.py on_lips knows `upper_lip`, `over_lips`, `fold` and `rolls`, and a record mark may say `on`: "upper_lip", "over_lips" or "lips".
- Shared maker, for any fish: cage/near.py round_pits lays the skin round a nostril on one smooth sheet and sinks a round bowl into it with a low soft rim; pit_rims gives the rim the light of the skin outside (the rim leaned into the hole and drew a star round it).
- Shared maker, for any fish: cage/mouth.py transition_band joins the lips' fine net to the chin alike on both sides (it ran lopsided over the midline: a kink under the clownfish's chin); record.py hands on mouth.chin, how much of the lower jaw's bone shows under the skin, which was written down but never read.
- All silver fish close by: fish/creature_school.gdshader shine_head 2.0 to 0.8 (two blind judges called the cheek cloudy).
- Test mended: tests/test_eats.gd, a fish with a movement record but no school yet (titan triggerfish) breathes through a snapper.
- Replaces caranx_melampygus_nemo r27_silver_jan2 by r28_mouth_jan2, caranx_sexfasciatus_nemo r2_mouth_jan2 by r3_lips_jan2, amphiprion_ocellaris_nemo r20_gills_dec30 by r21_lips_jan2.
- Shared maker, for fish that are silver by their marks alone (a sergeant major): their lips become skin as far as they are a mirror, without a jaw plate the whole fold round them too; only a mark of the lips' own counts as their colour; bare skin of a fish told as it is seen is the grey that is SEEN as grey at each lightness (garden_light.grey). A nostril's rim stands lower (cage/near.py NARE_LIP): on shiny fish it was a white ring.
- A living file may say how soft a mouth is, how deep its cheek fold and how much of the chin's bone shows (tracer living.py).
- The sergeant major gets the soft lips and the new nostrils with its next version; moon wrasse and snapper were tried and stay as they are (no gain).

## Her foam lies in airy water, and no dashes round it in the evening (3 Jan 2027, splash thread; in the game since 3 Jan, Gary's card "Yes, put it all in")
Gary, 2 Jan: "Right direction. Improve white water."
- What you will see: round the white of a leap the sea is pale with sunken bubbles; the foam is white where it lies thick, lets the water through where it is thin, and ends in a veil of single bubbles. Before: one flat white with a cut edge, like a sticker. In the evening the row of little white dashes along every edge of foam is gone (it is in the game today as well, round whatever makes foam).
- No water string of a splash is thicker than a finger; a few hung there three centimetres thick and smooth, like tusks (`look/splash_drops` 0.3.1).
- Foam that a rock or ship leaves opens unevenly, wide windows here, a closed raft some metres on (`look/foam_grains.glsl` 0.2.1). With foam now living on outside the rock's own pool, in still water, one law for all holes had packed them into a honeycomb.
- Root of the dashes: the sea's mirror was tilted along the foam's edge by a slope taken from one block of four dots to the next. That slope is for the sea's own whitecaps; what a body leaves brings its own (`look/sea_top` 0.15.1, `caps_`; the storm sea has done without it since 29 Dec).
- A skin of bubbles breaks the sky's mirror as well as the sun's: in the evening the bright sky glared through her foam.
- Checks: SL4 in `tests/test_splash_look.gd`; by picture 1,527 flashing dots before, 268 now. The sea's program grew by 1 % (11,174 instructions, 75 reads).
- Rough: her foam keeps one outline while the crown stands. Not timed on the Mac.

## No thin dark line beside a body in clear water (3 Jan 2027, splash thread; in the game since 3 Jan, the same card)
Gary, 29 Dec: "i see faint black thin hairlines too."
- What you will see: looking down through the water at the girl, a fish or a stone, the thin dotted outline a hand away from it is gone, and with it stray dots of her suit's colour and a doubled edge.
- Root: the sea finds what a bent ray meets in three steps, each from how far off the last spot lay. Where the last step came down on something clearly nearer, or half on its edge, that thing's colour was taken, though its own bend puts it elsewhere. Now the spot before stays (`look/sea_top` 0.15.1; one look at the depth picture more).
- Check: V9 in `tests/test_sea_view.gd`: 40 stray dots a picture before, none now.

## What flies above a splash: strokes of light, white strings, fine drops (2 Jan 2027, splash thread; in the game since 3 Jan, Gary's card "Yes, put it all in")
Gary, 2 Jan: "Right direction. Improve white water." His words before: "Use real life references for all effects", "the sprays especially the ones in direct contact is still rough. Like ai coded."
- What you will see: where the girl (or a dolphin, or the small ship) breaks the surface, white water stands up in frayed strings that are dark at the foot and bright at the tips, and round them flies a fan of very many fine drops and a few large ones. Before: glass rings, wires with an outline, and soft puffs of mauve smoke.
- Root: every drop was drawn as a still ball of glass and every puff as torn noise on a card. Now a drop is what a film camera has of it, a soft stroke over half a picture's time (`look/splash_drops` 0.3.0), and a puff is the drops it is made of, each with its own size in metres, in a fan that points away from where it was thrown (`look/splash_mist` 0.5.0, `swarm`). When, where and how hard water is thrown is as before.
- What flies takes the sun's colour as the foam does (it was grey over rosy foam in the evening). Round her foam the water is pale with sunken bubbles for a hand's width.
- Checks: SL1 to SL3 in `tests/test_splash_look.gd`, in the nightly run; the old splash fails both of the first two.
- Rough: her foam keeps one outline while the crown stands. Not timed on the Mac.

## Her own foam, carried by her own water (2 Jan 2027, splash thread; in the game since 3 Jan, Gary's card "Yes, put it all in")
Gary, 2 Jan: "Right direction. Improve white water. Any ready made solutions online ?"
- What you will see: where the girl leaps, falls in or swims fast, the white spreads with the water, opens into a net, goes to lace and dies away over pale water. Before, a leap left one flat white patch that faded where it lay. Close to her eye the single bubbles show.
- Root: her white was a map drawn through a tile; now the same small rafts of bubbles that a rock's surf has (`FoamGrains` 0.2.0) ride on her own wake's water (`TouchPool` tells how it runs). One set for both: beside the ship or a rock there is one foam, no seam. In a storm the sea's own map takes her white, as before.
- The trail is brightest at her feet and thins out behind her: most foam is gone within a second, a little lasts five. Old foam goes to lace from within and turns see-through before it goes; thin foam is lit from all sides (no grey threads); the sun's glitter knows where bubbles lie (no white specks).
- A splash's fine spray no longer hangs there as mauve smoke (`look/splash_mist.gdshader`), and foam round a rock or ship has a little less grain from some metres off.
- Off switch: AO_HER_GRAINS=0. Checks: HF1 to HF7 in `tests/test_her_foam.gd`, in the nightly run.
- Rough: not timed on the Mac. New there: a step on the graphics chip whenever she is at the surface (98,304 rafts, a map of 2048 x 2048, about 50 MB).

## The heap of stones past the rock arch is laid again (3 Jan 2027, rock thread; Gary's card 18:37Z: "Yes, put it in")
- What you will see: four fallen blocks of layered stone lying in the sand slope at (107, 53), in place of one lump and many small equal stones. 391 loose stones on the way out, 408 before.
- Only `rubble` of sandboxes/calm_garden/way_out.json changed. The blocks lie with the slope, 40 % of their height in the sand, then `settle.py`. No new pieces.


## The titan triggerfish has her own body (2 Jan 2027, fish maker thread; Gary 14:08Z: "Merge when front view is good")
- What you will see: nothing yet on your own way; she is ready for her nest beyond the garden (animal stories thread), where she takes the place of the smaller Picasso triggerfish that stands in for her. Pictures: look/titan_jan2/ in the project files.
- Balistoides viridescens, 72 cm with the tail: net of yellow scales, gold cheek with a ragged edge, dark band over thick grey lips, white eye cones that each look by themselves, golden spots on a brown crown, black teeth along the fins. Her back spine lies shut and locks upright when she warns (gait.raise).
- Pack balistoides_viridescens_nemo r1_jan2; species name titan_triggerfish. Read by eye off photos of living ones, which are not in the game or the repo.
- Head-on, redone on his word: a round crown, a snout round at its tip, one even roll of grey lips, a narrower mouth with a few stout teeth.
- Tracer, for every traced fish: a mark's zone holds its whole outline; cut at height 1.3 it left a hole at the tip of the snout (test_coats.py).
- Maker, for every fish at its next build: thick lips bend evenly over their own thickness, and the fold behind them follows the true distance under the skin too; before, it left a notch under each corner of her lower lip (face.py, test_thick_lips.py). A record's mouth.chin (how plainly the jaw bones show under the skin) is heard now; it had been written down and never read. Six other fish: mouths move by at most .04 % of their length.
- Rough: folded, the spine still stands up a little. Not seen in motion in the game's light, not timed on the Mac.

## One species, several lives: young, old, full of eggs, rare, and males (2 Jan 2027, life stages thread; in the game on Gary's card of 19:16 Bangkok, "All of them")

- What you will see. Coral trees: a young longfin batfish, tall and orange-edged, under the belly of the largest of the seven, and one of them old; four moon wrasses with one blue male over the small corals of the tree the batfish circle; the only gold triggerfish of the game, off her way behind the rocks. Calm garden: the snapper that comes to look at her is the old one of its group; two of the fourteen surgeonfish are full of eggs and one is pale; the mother on the blue carpet anemone is full of eggs; a sergeant male in his steel-blue dress watches over the mint corals by the sand.
- Game: a school's single fish may wear another body (`FishSchool.forms`, school_node.gd `Body`): each body has its own six levels, shadow and map copies for its own fish alone, and its own block of rows in the head texture (HeadMotion `page`). A school without `forms` is as it was. What a fish does does not change; a small one beats faster (ESTIMATE, by the root of its length). Each body goes to the graphics card in a picture of its own.
- round.gd `young_of`: a young one keeps under the belly of its grown one on the round, in flight and in the ring before her. A place's free swimmers with a `label` can be filmed.
- species_tracer/life.py writes a second record from a grown fish's; the maker builds it like any other (README: how each of the nine was made). Young batfish: tracer/living/batfish_young.json; males: tracer/sexes/ with sources.
- Maker: the distance to a flank (form.sd_flank) is a true distance, so the foot of a side fin no longer folds on a thin tall body. Acts at a fish's next build.
- Maker: the rows of a close-up fin lie in order from the root out (`cage/near_fins.py` `_rising`). The young batfish's belly fin, longer than its body, began past its own foot: an open ring. Fins already in order do not change.
- fish_close.gd: views `wings`, `wingsturn`, `wingsmeet` for fish much taller than they are long.
- Stores: assets/creatures/lives/ (one .tar a body, with the record it was built from). Test: tests/test_school_lives.gd (L1 to L7).

## The canyon wall on her way out is grown new, and no loose stone hangs in the water (2 Jan 2027, rock thread; Gary's card 14:24Z: "Yes, put it in")
- What you will see: one wall with its end broken off. The layers run on across the gap, which is 3 m wide for her, and four fallen blocks lie at the broken end.
- `v8_head_wall_c` replaces `v8_head_wall_a` (row 6 of sandboxes/calm_garden/way_out.json), sand `way_gap`, moss `gap_v306`, store rocks_wall_r2. Record: tools/rock_cast/cuts/wall_event.json (--cell .09) and wall_worn.json.
- Bug: 57 of 404 loose stones hung over the sand, up to 1.7 m, since later rounds of drifts had taken the sand from under them. New tool `settle.py` lets them down; run it last of all. The same stone in the same coat is one row again (98 to 46).
- Tests: `test_way_out.py` takes a part without ground, stones or rubble (way_corals.json). `test_calm_garden.gd` asked for at most 64 things near her and so missed big rocks where many stones lie: row G3 (10 s of open water on her way out) passed wrongly. Asked for all, it finds 7 s with the old wall, and fails. Open, for the garden's play thread.
- `event_grow.py`: `joints_at` says the heights of the layers' joints outright. `worn_beds.py` 0.4.0: `pieces` keeps a rock's broken-off end.

## The ship's scrapes run out thin and go deeper (2 Jan 2027, ships thread; in the game on Gary's card, 21:23 Bangkok, "Yes, put it in")
- Scrapes stay rough, but end thin; the worst one is deeper and the sheet under it gives way, so the damage sits in the metal instead of on top of it. The pale reef dust beside a fresh scrape lies in straight streaks, no longer in swirls like wood grain.
- Pictures: project files plans/ships/r42.

## Her left hand really holds the ship's thrust lever (2 Jan 2027, ships thread; in the game on Gary's card, 21:22 Bangkok, "Yes, put it in")
- The lever's yellow bar slants up to her thumb, as a resting hand lies: through her eyes one sees thumb, finger and bar, before only the back of her hand. Her hands are the same. Models assets/vessel/r37.
- A plain mend with it: the map on the left display goes dark softly where nobody has been; it had ended in a hard wavy line with an amber rim.
- Pictures: project files plans/ships/r41.

## White water the film way: foam is carried by the water, not painted on it (2 Jan 2027, splash thread; PR 1014; Gary's card, 20:14 Bangkok: "Yes, put it in")
Gary, 2 Jan: "Right direction. Improve white water. Any ready made solutions online ?"
- What you will see: where the sea strikes a rock or the ship, white water pours off as a thick apron, drifts with the water, opens into a net and dies away softly over pale green water. Spray that falls back becomes foam where it lands.
- Root: foam near a rock was a pattern laid over a soft map, so it marbled and looked flat. Now a quarter of a million small rafts of bubbles are carried by the solver's own water (the method of film effects, Ihmsen and others 2012), push each other apart, draw together and open round growing holes; the picture only adds the single bubbles. `adapters/godot/foam_grains.gd`, `look/foam_grains.glsl`, `look/foam_grains.gdshaderinc`; off: `AO_FOAM_GRAINS=0`.
- A wave that strikes hard throws one white body of water that tears into falling strings and fine drops and leaves a thin veil; before, each clot was one round white ball (snow in the grey storm). Water that falls off a ledge is white and is read from the side; the sheet left on the stone ends in tongues.
- In a storm the sea's own foam map no longer takes the rock's white inside the pool, only at its edge: one foam, not two.
- No ready-made one: Godot's free shoreline waves have no foam of this kind, the good ones are for sale or for other engines.
- Checks: FG1 to FG6 in `tests/test_foam_grains.gd`.
- Rough: not timed on the Mac (the sea's program is 6 % longer there, near a rock or ship only, and a new step runs on the graphics chip); the girl's own foam still is the older kind.

## The sea climbs what it strikes, and wakes, foam and storm are one system (30 Dec to 2 Jan 2027, splash thread; PR 1014; Gary's card, 2 Jan 20:14 Bangkok: "Yes, put it in")
- What you will see: water piles up against a rock or the ship in the open sea, climbs it, goes round it and pours back white (`RockWash`, a small pool of real shallow water over the thing's own shape). Your own swimming leaves a white trail that widens into a net and dies; ship and Atlas make rings at rest and a wake under way (`look/sea_touch_wake.glsl`, `SeaTouch`, `WakeWater`). The storm's foam has a memory and is carried, torn and aged by the same law near and far (`SeaWater`).
- A stone keeps its shape behind the water: the bend of light starts at one still level, no longer at the height of each wave (`WorldRoot.sea_bend`; Gary: "The climbing water is morphing the target behind it").
- What floats glides: 1.3 mm from picture to picture in a swell of 1 m, 67 before. She swims in the storm's water, no longer on its foam. A body adrift throws up nothing.
- Colour: a clear sky's storm sea is deep blue with turquoise crests; foam under any sky is lit by one law (`sky_on_white`), no longer brown at dusk.
- Mended: the storm's spray never ran on the Mac (a function carried the name of a Metal type); pink step and blue hairline at water lines; wind spray inside the ship's cabin.
- Cheaper on the Mac's compiler: storm from below 7,975 instructions (9,483); the sea round a swimmer from below 9,704 (14,228). Dearer: the sea from above within a few metres of a body, 10,856 (11,579 before her wake, 7,653 with it).
- Supersedes: `HullWave`'s wash (the wake takes it), the painted rings round rocks. Off switches: AO_ROCK_WASH, AO_SWIM_WAKE, AO_WAKE, AO_SEA_BOIL = 0.
- Checks and pass numbers: `core/m40_splash/PASS.md`, the pull request's text. Rough: nothing timed on the Mac; no rock of the game stands out of the sea yet, so the climbing shows on the ship first; lobes of water between two stones swell like jelly.

## The wet film follows the water that climbs (2 Jan 2027, rain thread; goes in together with the white water solver, PR 1014; Gary's card, 20:14 Bangkok: "Yes, put it in")
- What you will see: where the solver's water climbs a rock or the ship and pours back, the stone or paint under it is wet exactly as high as it came, and dries from the top. Bare wet stone shines; the dancing net of light lies only on what is under water, no longer on stone a trough lays bare nor on the seats in the ship's ball.
- At the blue hour the floating ship and the girl are lit like the sea round them (they were nearly black).
- Roots: the film reads the solver's own pictures (`WetBody.climbs`, wash_top and wash_flow); `wet_sea_y` asks the pool how high the sea stands at each spot of a rock, not one flat plane; the sun's ray into the ball is followed to the glass; the film's cells grow with the thing (half of a 7 m rock stayed dry).
- Checks: RW8 in `test_rain_wet`; the wet programs are now in the Mac's slots check (`test_shader_slots`).
- Rough: not timed on the Mac; no rock of the game stands out of the sea yet.

## The ship's glass ball has a clean thick rim all the way round (2 Jan 2027, ships thread; in the game on Gary's card, 20:09 Bangkok, "Yes, put it in")
- What you will see: from her elbows down the cabin is sharp right up to the glass, and the ball ends in one clear thick ring. Before, low down and at the sides the black desk, the floor and the sofa melted into a pale green haze. The bright rippled sea in the top of the ball is as it was.
- WHY: both judges of the catalogue on the glass (66): "Towards the bottom the glass fades into a blurry dark edge."
- HOW: the ball mirrors pale sand low down, in a soft edge as wide as a tenth of its radius; now that mirror keeps close to the rim (four numbers in `look/ship_ball.gdshader`). Details: engine/godot/CHANGELOG.md.
- Tests: test_sub_model 34, ship body 13, shader places 2, rain and wet 7.
- Seen by day, by moonlight and in the blue hour. Not timed on the Mac (nothing was added).

## The rock arch on her way out is grown new (2 Jan 2027, rock thread; Gary's card 12:50Z: "Yes, put it in")
- What you will see: one arch whose layers run from foot to foot over the top, in large calm planes, paler, without the old torn edges. The rock before the Canyons' door stands framed in its opening. 105 broken stones round it wear its colour. It is heavier than the old one, with a thicker span.
- `v8_head_arch_e` replaces `v8_head_arch_d` (row 1 of sandboxes/calm_garden/way_out.json), sand `way_span`, moss `arch_v305`, store rocks_arch_r3. Record: tools/rock_cast/cuts/arch_event.json (--cell .08) and arch_worn.json.
- `worn_beds.py` 0.3.0: `slits` closes short upright gaps between two blocks (they read as keyholes), the grooves along the layers stay. A wavy line like a worm came from the stone skin's own joints: `"joints" 0` in the field file.

## The calm garden's 46 mint green plates are new leaf corals (2 Jan 2027, big corals thread; placed by the garden picture thread on Gary's card of 7:06 PM Bangkok, "Yes, put them in")

- Crowns of smooth, wavy leaves in the teal of their neighbours instead of one pleated sheet with torn edges: kf_plate_w4, w5, w6_mint_v319 for kf_plate_b1, b2, b3_mint v264, v265, v273, in the same places. Store: assets/world/lagoon_keyframe/style_nemo/mint_leaves_v319.tar.
- Checked and not checked: see the pull request.

## The butterflyfish, hawkfish and silver sweeper are new (2 Jan 2027, fish maker thread; Gary's card of 12:02Z, "Yes, all three")
- What you will see: the butterflyfish's two sets of stripes meet in one clean chevron; the hawkfish has a rosy tail and clear fins; the silver sweeper's fins are clear glass instead of violet. New above, before below: look/fish_mends_jan2/three_new_and_today.jpg in the project files.
- Cause of the violet fins: a photo's colour of a clear fin is skin and rays averaged. Painted into the skin it is pink glass, which reads violet on blue water. The skin is now near clear and the colour sits in the rays (rule in creatures/maker/README.md, test_clear_web.py).
- Packs: chaetodon_auriga_nemo r4_jan2, paracirrhites_forsteri_nemo r5_jan2, parapriacanthus_ransonneti_nemo r5_jan2.
- Maker, for every fish at its next build: a fin's small marks keep their size (test_small_marks.py). Their outline was evened over the same length as a broad bar's, and a narrow black tooth lost up to nine tenths of itself. These three packs were built before that.
- On the way, not in the game: the titan triggerfish's reading, her gait with a back spine that folds into its groove (gaits.json `spiny`) and eyes that each look by themselves. Her body waits for its own pictures and its own yes.
- Rough: a dark speck at the sweeper's gill. Not seen in motion, not timed on the Mac.

## Three new rocks on her way out: big cliff, first tall rock, the rock before the Canyons' door (2 Jan 2027, rock thread; in the game on Gary's three cards, 17:40 Bangkok, "Yes, put it in")

- One old rock that her way cut in two: the big cliff (v8_head_cliff_e8 for e6) and the first tall rock across from it (v8_head_tall_e for v8_head_tall_c) have the same level layers. The last rock before the door (v8_head_door_a for v8_head_isle_p2_w2) has the Canyons' flat slabs in a stone between the two places' colours (coats "pale", "door", "slate" in dress_cell.gd).
- ROOT CAUSE of the soft, dough-like look: layers cut into an old round body, and layers worn on a grid that left stairs. Now the rocks are grown new (event_grow.py: "base" = one thick bed under all, "least_bed" = no thin bed without a soft one between, which read as folds of cloth) and worn_beds.py 0.2.0 takes out the stairs only. Gary on the cliff's first try: "I see artifacts. Not clean." "Careful of too much noise."
- Tool: rubble_out.py pushes the broken stones a wider rock swallowed out to its new foot (26 at the tall rock, 44 at the cliff, 2 at the door); moss.py: the tower's moss without small lone spots (v304). level_stills.gd: looks may switch off the sand's tiles and choose what casts a shadow.
- Checked: test_way_out.py (rock 1.5 m from her way at least), both garden swims (all but G10), handover_count (32.6 of at most 48 KB), place_files (0 missing), stills in the new light. Not checked: the Mac.
- Stores: assets/world/rocks_cliff_r3, rocks_pair_r1. No longer used by the garden: way_gate_sand, v8_head_cliff_e6, v8_head_tall_c, v8_head_isle_p2_w2, moss tower v301.

## The plain wall before the First Cave is real rock (2 Jan 2027, caves + Canyons thread; Gary's card 10:51Z: "Yes, put it in")
- What you will see: on the way through the Canyons the big smooth blue wall with a row of white teeth on top is layered rock.
- Cause: the map's bare height grid climbed 11 m in one metre there and the canyon's rock walls stopped a metre short. sandboxes/canyons/way_wall.json stands the garden's wall stone v8_head_wall_a over it, its other side to her; tools/rock_cast/ground_under.py lowers the grid inside a cast stone (for any level).
- Checked: run_canyons all pass (C8 1.00, on its limit), room beside her way 2 m or more, no coral loose, swim past it filmed. Not checked: the Mac.

## The bigeye trevally has its own mouth (2 Jan 2027, close fish thread; Gary's card 10:33Z: "Yes, put it in")
- What you will see: its mouth runs back to under the middle of its big eye and slants, the lower jaw is twice as deep and stands a little ahead, the lips are thinner and the upper jaw ends in a clear blade. It bites wide. It wore the bluefin trevally's mouth before: short, flat and a little sad.
- Measured on seven living bigeye trevallies (ids in creatures/tracer/living/bigeye_trevally.json; looked at and measured only).
- Shared maker, for any fish: a mouth that reaches behind the old jaw joint takes the whole jaw with it (living file `mouth.joint`, species_tracer/living.py move_joint); the lower jaw can stand ahead of the upper (record `mouth.lead`, pose.py jaw_lead), pushed along the mouth's own line, so no slit opens; the mouth's pink goes as far out on a lip near the corner as elsewhere (cage/near_mouth.py lip_in).
- All close fish: a pink stain on the lower lip beside the corner, in a bite. The skin that the upper jaw's blade covers while the mouth is shut mirrored the mouth's pink as it opened; only the lip's rim does now (fish/creature_school.gdshader lip_sees).
- Replaces caranx_sexfasciatus_nemo r1_jan2 by r2_mouth_jan2.

## No spray seen through the water (2 Jan 2027, motes thread)
- What you will see: under water in a storm over deep water there are no white streaks beside her any more.
- Cause: the spray that a storm tears off the waves (adapters/godot/spray_parcels.gd) was drawn for an eye under the water too, in front of everything and without the water between. It is not drawn there now, as the other spray never was. Found by the light and fish school threads, who took it for specks. Test: test_storm_dress.gd SD8, SD9 (fails without the mend).

## The calm garden's pink table coral and its 114 leaf corals are new (2 Jan 2027, big corals thread; placed by the garden picture thread)
- Gary's card 3:43 PM Bangkok "Put the new pink table coral and new leaf corals in the garden?": "Yes, both".
- What you will see: the pink table near her start has three shallow dishes with a pale rim instead of speckled flat plates. The pink and violet leaf corals are crowns of thick, round, wavy leaves instead of one pleated sheet with torn edges.
- kf_tiers_e_rose_v313 stands in the seat of kf_tiers_t_softrose_v294, kf_plate_w1..3 v287 in those of kf_plate_a1..3, each leaning with its rock. Here 19 of them slid up their stone (.14 m in the middle, .39 at most), for their low leaves lay on the sand; two lavender fans that stood through leaves moved .33 and .80 m.
- Still rough: in some places a tall neighbour still stands up through a leaf. Not checked: look and speed on the Mac.

## Two large golden ringed corals for the hill, ready to place (27 Dec, big corals thread; not in the game yet)
- What you will see once they are placed: the two big orange domes that look like heaps of balls become two different 2 m colonies in golden orange, covered in small ringed cups, their edge creeping over the rock.
- kf_star_l1_golden_v282 and kf_star_l2_golden_v282 (kit/hero_star.py 0.3.2, pack golden_stars_v282, seats in kit/star_seats.json) are meant to take the place of kf_dome_c1_salmon_v226 numbers 0 and 10 on the hill. Each is grown for its own seat.

## The triggerfish opens its own mouth, and the batfish's belly spot is no second eye (2 Jan 2027, fish maker thread; Gary's cards of 08:00Z, "Yes, put it in" on both)
- What you will see: the triggerfish's mouth opens to a wide almond, as on living ones, with eight short white teeth side by side in each jaw, where it had a slit full of long grey fangs. The batfish's belly spot is a ragged splash of ink, its yellow belly fins are broad blades, and its back is lighter and runs out into the back fin. New above, before below: look/triggerfish_mouth_jan2/ and look/batfish_jan2/ in the project files.
- Records: triggerfish gape 34 (was 18, a guess for the family), no push of the lip borrowed from the snapper, teeth as close-set chisels; batfish spot traced off iNaturalist photo 333085771 (portioid, CC BY), belly fin measured where it lies open.
- Maker, for every fish at its next export: a close-set row of teeth fills its gum (`fill`), near teeth begin at the midline (each jaw had a gap in its middle), ivory is no longer lilac (`interior.TOOTH_WARM`).
- Packs: rhinecanthus_aculeatus_nemo r7_jan2, platax_teira_nemo r4_jan2. The maker changed, so `creature_maker stable` counts the others as made by an older one until they are built again; their looks do not change.
- Rough: the triggerfish's teeth show more than on living ones, whose lips hide them; a dark smudge stands where the batfish's hind bar meets its back fin. Not seen in motion, not timed on the Mac.

## The garden's way out looks like the Canyons behind it (2 Jan 2027, light thread; found in the film of the whole way) (Gary's card 2 Jan, 15:31 Bangkok: "Yes, put it in")
- What you will see: over the garden's last 30 metres the water turns clear blue and the sand cream, so the two sides of the door are one sea. By day only; the nights, and the garden before the arch, stay as they are.
- Rough: her suit gets a little lighter and yellower there. Not checked: the swim through the real door, the Mac.

## Gold around the setting sun under water; specks that catch the beams by day (2 Jan 2027, motes thread; Gary's card 07:58Z: "Yes, put both in")
- What you will see: at sunset, looking toward the sun from under water, its glow is gold, with a little rose at its edge, and the water everywhere else stays blue and green (it was green up to the sun). Sunset specks are fewer, smaller and paler. By day specks light up where a sunbeam crosses them. The coral trees have a few specks of their own.
- How: a few metres down the water has taken all red out of its own light, so no multiplier gives gold, only green. "under.gold" of a mood [r, g, b, how much, how close to the sun] is a tint near the sun as it stands in the water (look/water_physics w_side_gold), on the haze and on the surface from below alike. Between gold and blue it goes by rose: mixed straight they make grey.
- Weighed for the M1 Pro: haze and sea from below about 1 percent more instructions. Not timed or seen on the Mac.

## The Canyons have room under their time limit again; test_told_alone passes (2 Jan 2027, caves thread)
- A tenth less a tick in the Canyons (C8 0.96 where the same slow machine gave 1.07 to 1.09): her camera asks all that lives on every second step, sleeping sharks and far flashlight fish live at half the beat, still pools of air under rock are left alone.
- The hanging sweepers begin where the water has carried them (core/m35_lives/hang.gd): all set off at once to catch up when a place loaded (T4). T7 counted a thought that stands for two ticks as one; it measures per tick now, same limit.

## The sand at the First Cave's way out has no hole any more (2 Jan 2027, caves thread)
- What you will see: round the dark low rock to the left of her, where she leaves the cave, the rippled sand goes on. There lay a flat pale patch with a cut edge.
- Root: `sand_waves.py` left the sand out round a low ledge ("bare"), and the level's old ground showed in the hole. 0.3.0 lets it run on there, thin and even, a finger over the ground. Supersedes sand_out.glb of new_first_cave_r4 (store new_first_cave_r6).

## Atlas follows her in the Canyons and the First Cave (2 Jan 2027, caves thread; on Gary's yes of 04:00Z to his place at the edge of the picture)
- sandboxes/canyons/profile.json "companion": "atlas". Two scripted swims: never in rock (nearest 0.36 m), 0.25 to 0.32 ms a tick. C11 holds him under 0.5 ms, C8 and N11 count the place without him.
- He stood flat white in the dark hall: the sun that his paint lets into its own shade counted the eye's opening in the dark as open sea. It asks the place's grid now (look/reef_light.gdshaderinc w_sea_at, painted_shell.gdshader room_k, set for Atlas only). Places without a grid of their own look as before.
- Canyons C8 0.95 ms without him: a bubble under rock goes on from the climb an earlier one felt (roof_air.gd), the sharks think 15 times a second while she is over 40 m off (blockout_heap.gd; the same story to 0.6 s in 8 minutes).

## The First Cave's long visits pass again; its animals cost less (2 Jan 2027, caves thread)
- The nightly run's N10: the test's own record still stood at 12:36 and sent its swimmer to where the old cave's sharks lay. It takes the hour and the places from sandboxes/cave_noon/place.json now. The game was right.
- N11: the silver sweepers under the roof live at half the beat while they only hang, and every told school (blockout/told_sim.gd) keeps each fish's way as angles: plugs 1.55 to 1.21 ms a tick, the animals among them 0.74 (game_root.gd stats.lives_ms). Moves as before, to 0.00003.

## The squirrelfish opens its gill covers wide for its cleaner again (2 Jan 2027, fish maker thread)
- What you will see: while the cleaner shrimp works on the squirrelfish its gill covers stand as far open as before its rebuild (.78 of their reach; since this morning only .55).
- Cause: a fish with the linked mouth damps what a breath asks of its covers, and the game counted covers held open on purpose as a breath. `fish/head_motion.gd` now takes those whole (`asks_cover` in `fish/acting.gd`). Found by the crustacean thread.
- Tests: `test_cleaner.gd` all five runs pass, `test_eats`, `test_kept_work`, `test_head_pass` pass. `test_head_turn.py`: the low eye's planted fault is planted again (the redrawn eye had needed no holding, so the test proved nothing).

## A clear shrimp with golden eggs, and males and females in the shrimp maker (2 Jan 2027, crustacean thread)
- What you will see: in the calm garden the clear shrimp that cleans fish has a calmer, whole body: one warm belly of golden eggs in clear glass, a tail that holds together, a wider tail fan (Gary's card, 2 Jan: "Yes, put her in"). Supersedes the body of 29 Dec.
- The maker of crabs and shrimps builds a male and a female from one record now (after Gary's "Let's add sexual dimorphism as well. Without it something's missing."). No pair is in the game yet: they wait for their own cards.
- Rough: the finest feelers break into dots from half a metre; not seen at night, not timed on the Mac. Details: `engine/godot/CHANGELOG.md`.

## The ship: layers in its torn patches, and yellow seams on the outer side of the black desk (2 Jan 2027, ships thread; in the game on Gary's cards, 12:45 and 12:46 Bangkok, "Yes, put it in" and "Yes, but pure black")
- What you will see: a patch torn by a hard blow has flakes of pale primer, dark undercoat under its upper edge and calmer metal, darker at the top of the hollow and lighter at the bottom. And from outside, the black desk in front of her shows its parts: the seams she sees from her seat now also run where each display case grows out of the base and along the front. The leather stays as black as it was.
- WHY: beside the new gouges the patches looked flat and grey; and both judges of the catalogue named the desk, "one flat, near-black shape" that hides her, as what holds the ship back most.
- HOW: `look/ship_scars.gdshaderinc`, `look/cabin_finish.gdshaderinc`; details in engine/godot/CHANGELOG.md.
- Tests: test_ship_scars 23, test_sub_model 34, ship body 13, thrift 8, programs 3, shader places 2.
- Still rough: not timed on the Mac. The bottom of the glass still fades into a blurry dark edge.

## A fish that has seen her keeps an eye on her (2 Jan 2027, fish movement thread; found by the fish maker's thread)
- `test_fish_senses.gd` F7 (no twitch) failed on main since 28 Dec (PR 856): 6 reversals of a fish's attention a minute, 4 allowed. CAUSE: she was lost at a hard line at the rim of its sight, and since each fish swims its own way the trevally really turns in arcs, so one degree of turn switched her on and off. Now the eye of a fish that is aware of her turns back after her by up to 20 degrees (ESTIMATE) before she is lost (`core/m31_school/fish_senses.gd` FOLLOW). 3 a minute. New check F15.
- What changes in play: once a fish has seen her, she is out of its sight only within 10 degrees of straight behind it, not within 30.

## The silver sweeper anew, and nine fish from one maker (2 Jan 2027, fish maker thread)
- What you will see: the sweeper has a bigger bright yellow eye with a smaller pupil, a silver side, a pale cheek and a yellow chin that fades out; the batfish's gill edge is one clean curve (it had a kink). Foxface, triggerfish, hawkfish, squirrelfish, butterflyfish, surgeonfish, flashlight fish and Moorish idol keep their look, with cleaner gills, side fin roots and lips.
- ROOTS: the gill slit follows the measured edge of the cover round its lower corner (`cage/gill.py`); the line along the side grows out of the gill (`maps.py`); in a bite the upper lip swings only as far as its skin has room for (`mouth_system.py` `lip_room`; before, a batfish's folded through itself); the gill's lining is no longer pushed out where the cover's edge rolls in (`cage/near.py` `_beneath`: a black speck on the batfish's cheek).
- Marks on a silver fish may hold mirror and their own hue (`shine`, `own_hue` in the living file, `species_tracer/read_coat.py`).
- All ten are built and packed by one frozen maker (d2a00600).
- With the new mouths some fish breathed alike: squirrelfish, Moorish idol and hawkfish have their own rest between breaths (`core/m31_school/gaits.json` `work`; `tests/test_eats.gd` B1).
- Rough: a tiny dark speck under the sweeper's gill from very near; the triggerfish's open mouth is too wide and flat; the flashlight fish's thin skin between eye and lip runs into itself (black there).
- NOT checked: motion and time on the Mac.

## One count for all screen noise (2 Jan 2027, sky thread; nightly test IQ6)
- What you will see: next to nothing. The beam of the ship's lamps showed a fine grid of dots where it is strong (clear at ten times its light, at its own light under half a step of 255), the shade on anemones had the same fault.
- WHY: a pass that takes few steps starts each dot a little further on, and the next pictures average that out, if the starting points change from picture to picture. In `look/ship_beam.gdshader` and `look/kept_shade.gdshaderinc` (`kept_free`, asked by `look/soft_life.gdshader`) they stood still, so the grid stayed. The kept sun shade (`look/sun_screen.glsl`) stepped by the wall clock and the plankton's haze by a count of its own, also where nothing averages: there it boiled.
- HOW: `WorldRoot.noise_frame` is the one count (0 to 7 where pictures are averaged, else 0); global `sea_god.y` for materials, `frame8` for the passes.
- The check (`tests/test_image_quality.gd` IQ6) had failed since 28 Dec for five programs. It now knows what else may stand still: what is drawn after the averaging (`sleep_fade`) and a picture made once and kept (`sky_map`).

## One film of the whole way, in pieces (tools only, 2 Jan 2027, whole-way thread)
- `tools/rock_cast/way_film.gd` 0.2.0: `--draw` (only these seconds are drawn, the rest is swum unseen), `--also` and `--every` (one picture a second, for judging), `--mood` (under another sky), `--settle`. `tools/rock_cast/film_look.py`: sheets, and the places where one picture jumps.
- Found with it: corals hanging in the water at the garden's end (PR 1070), the grey figure behind the door (PR 1075), the light in the First Cave stepping in one picture at four places (light thread).
- Nothing in the game changes.

## The red cleaner shrimp with eggs looks after them (2 Jan 2027, crab and shrimp movement thread; Gary's card, 10:57 Bangkok: "Yes, put it in")
- What you will see: she calls less than her mate and keeps her tail high. Her swimming legs beat in slow waves, the eggs sway with them, and every few seconds she lifts the whole tail and lets it down. Now and then one slim claw after the other reaches back under her, feels along the eggs and comes out to her mouth. After a fright she looks to them first.
- HOW: record `cleaner_shrimp_eggs` ("like" her mate's) in `fish/shell_ways.json`, `_do_brood` and `_do_tend` in `fish/shell_ways.gd`.
- All crabs and shrimps: two or more close to her take turns with the heavy part of their work and glide in between; feelers cost a third less. The pair at the leaning trees: .45 ms a tick.
- Rough: the beat (1.1 a second) is an estimate. Not timed on the Mac, not filmed at the leaning trees.

## Far sand in the calm garden melts into the water's blue, no longer mint green (2 Jan 2027, garden picture thread; found in the film of the whole way) (Gary's card 2 Jan, 10:55 AM Bangkok, "Put the blue far sand in the calm garden?": "Yes, put it in")
- What you will see: sand more than about 20 metres off turns the water's own blue. Before it stood mint green in nearly every open view and read as another ground. Sand near her keeps its cream.
- Root: a level's "sand_far" took only the red out of the floor's paint with distance (`look/ground_surface.gdshader`), and cream without red is green. Now the yellow goes with it. Measured at 14:36: far dunes green/blue .96 before the water's .84; now .83 before .79. Only the calm garden uses the number (.07); every other place is drawn as before.
- `tools/blockout/quick_stills.gd`: a view's fifth part may also try numbers of a level's water, {"water": {"sand_far": 0.07}}, its rooms of light, {"rooms": [...]}, and a sky, {"mood": "golden_hour"}, several in one run.

## The ship's scrapes are a few long rough gouges, with the layers of its coat in them (2 Jan 2027, ships thread; in the game on Gary's card, 11:01 Bangkok, "Yes, put it in")
- What you will see: where the ship dragged along rock there are two to four long gouges that run one way, wide in one place and narrow in the next. Paint has broken off in flakes that show pale primer; the upper wall is dark undercoat, the bottom brushed metal, and the paint round it is worn deeper orange. Before, fine lines knotted like wood grain wherever two marks met.
- WHY: lowest mark of the ship in the catalogue (54): "a jagged tangle, like a stamped picture". Gary on the first version: "Yes, but fainter", "Right direction. But may need layers and refinement"; on a thin, clean second one: "They look too perfect." "Last version was better". This is the first one's shape, narrower, with layers.
- HOW: what runs the same way on the same side is one scrape with its own straight frame (`ship_scars.gd gouges()`); each layer breaks along an edge of its own (`look/ship_scars.gdshaderinc scar_gouges()`). Details: engine/godot/CHANGELOG.md.
- Tests: test_ship_scars 23 (one new, with a planted fault), test_sub_model 34, ship body 13, thrift 8, programs 3, shader places 2.
- Still rough: dents and torn patches do not have these layers yet. Not timed on the Mac (the hull's paint weighs 3.8 % more).

## The Grandmother stands on thick main roots, with a finer web between (2 Jan 2027, giant coral thread; Gary's cards: "Mix the two", 02:55Z, and "Put the mix of thick and fine roots in the game?", 03:58Z: "Yes, put it in")
- What you will see: a few thick braided roots come down out of her trunk, get thinner, fork and go into cracks of the rock; finer ones grow out of them and feel their way along the joints. The rock has risen beside each root, so it lies in it instead of on it, and the torn flat edges are gone. Trunk, crown, colour and the Sisters are as before.
- Supersedes the roots of 28 Dec (`giants_r8`, `coral_trees_bed_r4`, `coral_trees_crust_r2`). Details: `engine/godot/CHANGELOG.md`.
- Rough: close up, root and rock change colour in one line. Not checked: speed on the Mac.

## Nightly: run_all gets 4.5 h; a kill before the limit is named as one (2 Jan 2027, nightly tests thread)
- run_all grew past the 3 h a suite gets (2 Jan: cut in M31 fish schools, no test hung). It now has AO_RUN_ALL_TIMEOUT, 16200 s by default.
- A suite killed well before its limit (2 Jan: place_speed "Killed" after 255 s, out of memory) now reads "KILLED after N s (out of memory?)", not "TIMED OUT (hung)".

## Every mood has its own haze; deep places can be seen in a storm (2 Jan 2027, motes thread; Gary's card 2 Jan 03:46Z: "Yes, both")
- What you will see: a sunny day is clearer and bluer. A storm is murky and green, the far reef sinks into it. After it the water is milky turquoise and clears from the near to the far. Rain coming, sunset, blue hour and moonlight are a little softer than day; the starry night is as it was. The coral trees and the Canyons, black in a storm until now, can be swum.
- WHY: how far one sees was the place's number alone; no mood touched it. And only the garden opened the eye in a storm ("ev_dim").
- HOW: `world_dress/sky/moods.json` "haze": silt + (fine stuff stirred up, as much in clear water as in milky), clear x, cdom + (greener), glow x. `WorldRoot.of_water`; a room that describes its own water (First Cave) keeps it; one sky passes into the next smoothly (SkyPass). Places 16 m down and more: `ev_storm` (stops in a storm alone) and `murk` (how brightly its haze shines there).
- Mended: a place's colour setting (`motes_tint`) stopped the reading of every setting after it. Tests: `tests/test_level_light.gd` T32, T33.
- Storm specks fainter and fewer: an independent critic called them snow.

## The motes, lit by the real light of every mood (2 Jan 2027, motes thread; Gary's card 2 Jan 03:46Z: "Yes, both")
- What you will see: the small specks that drift in the water can be seen again, and each mood has its own. Gold dust in the low sun's beams, silver under the moon, next to none under the stars (that night belongs to the glowing plankton), thick and torn along in the storms, sinking after them. Passing them quickly draws them out into short lines.
- WHY THEY WERE GONE: a speck was painted with the water's own colour, was smaller than a pixel, and the far layer was off in most places. No mood had numbers of its own.
- HOW: `look/mote_light.gdshaderinc` gives a speck the sun, moon and sky light that reaches its spot, through the same waves, beams and haze as all else; both layers (near 2.5 m, and 12,000 dots to 5.5 m) read it. They drift in loose clouds with empty water between, take on the water's colour with the distance, fade before what is close (her hair), and under a roof the eye opens for them as for the walls. What drifts = the place (`world_dress/light/*.json` "water": `motes`, `motes_n`, `motes_mm`, `motes_far`, `motes_near`) times the mood (`world_dress/sky/moods.json` "motes": n, k, mm, far, churn, sink, glint, tint).
- Tool: `tools/motes_lab.gd`, motes in any mood in seconds. Test: `tests/test_marine_snow.gd` MS7 to MS10.
- Gone: `look/marine_snow.gdshader` (the old walk along every pixel's ray; nothing used it).
- Weighed for the M1: near speck 1,650 instructions a pixel (was 1,620), far dot 330 (was 1,160). Not checked: speed on the Mac.
## A red cleaner shrimp that carries her eggs (2 Jan 2027, crustacean thread)
- What you will see: at the two leaning trees a second red cleaner shrimp beside the first, with a deep yellow green belly of eggs under the red (Gary's card, 2 Jan: "Yes, put her in"; "Can the eggs be more prominent").
- The shrimp maker knows mothers now: record word `eggs`, built with `--eggs`; her tail plates hang lower and wider round the eggs and one sees them through her clear flanks. Replaces the beads hung under the tail, which Gary had sent back.
- Rough: no fanning of her own yet; about twice life size; not seen at night, not timed on the Mac. Details: `engine/godot/CHANGELOG.md`.

## Clean edges on her suit, and a shoulder strap that stays whole (2 Jan 2027, girl model thread)
- The blue edge of both white shoulder patches is an even line all the way round: it was measured flat from the front, now along the cloth (`suit_fine/top.py` Edge, patch()). The round badge is a true circle with a clean picture, the blue cord on both cuffs has one width (`suit_fine/trims.py`).
- ROOT CAUSE mended: her blue shoulder straps looked cut in two whenever she reached forward. Since 28 Dec the cloth beside a strap went with the arm while strap and cloth under it stayed with the trunk, so it folded over the strap. Both go over in one even slope now.
- girl.glb and the suit's two big sheets come from light_r28.tar (before: light_r25.tar). Face, skin, hair and hands unchanged.

## The Canyons' floor is whole again before the cave, and one strange rock belongs (2 Jan 2027, caves thread)
- What you will see: on the last 35 metres to the First Cave she swims over one bed of sand. Before, sharp scraps of grey rock and sand cut through each other. The big smooth grey rock on her left wears the same colour as the walls round it.
- Root of the scraps: the tunnel is carved from one body of rock with a floor of its own, at the height of the place's ground. `tools/blockout/sand_over_floor.py` (new, with `mesh_dump.gd`) lets the sand win: it lies level across the tunnel, just over the middle of that floor; the sloping sides stay rock, with their corals. 27 of 11,825 corals that would have stood in sand are out.
- Root of the strange rock: it was the ground's own steep side where no wall covers it, in the lagoon's stone. A place's record may now say "ground": {"rock": [colour, its cracks]} (`blockout/blockout_level.gd`).
- After a new build with canyons_level.py and canyon ground: run mesh_dump.gd, then sand_over_floor.py --way "81,-11;76,-16;70,-18;60,-22.5;54,-25.5;48,-26;43,-24.2".

## The calm garden's clock stands at 14:36, like the Canyons and the First Cave behind it (2 Jan 2027, garden picture thread; asked by the caves thread, agreed with the light thread)
- What you will see: nothing new in the garden. Going through its door the clock no longer goes back half an hour (15:06 to 14:36); the hour may only go forward.
- Looked at first: six approved views at both hours in one run, then the stone wave and the clownfish home at each hour at two moments 25 s apart. Which coral lies in the drifting shade changes within 25 s at one hour about as much as between the hours; colour, mood and form stay. `sandboxes/calm_garden/profile.json` "hour" 14.6, was 15.1. Nothing is baked by the hour.
- `tools/blockout/quick_stills.gd`: `{"hour": 14.6, "tick": 1200}` in a view's fifth part draws hours of one place in one run, under the same waves.
- Not checked: with the kept shadows drawn, and on the Mac.

## Three anemone shrimps at the foot of the big anemones in the calm garden (2 Jan 2027, crustacean thread; Gary's card "Put these new anemone shrimps in the calm garden?", 07:48 Bangkok: "Yes, put them in")

- What you will see: on the flat rock in front of the big anemones on the sand, three small honey-brown shrimps with round pearl shields, tails straight up, swaying them from side to side. They turn to her when she stops, and draw back from a rush.
- A living one is about 1.5 cm long; here the largest is 9 cm, so that she finds them from a metre.
- HOW: the shrimp maker learned a tail held straight up (`creatures/shell/README.md` 1.8); body `thor_amboinensis`, stored as shell/r11; places `world_dress/calm_garden_shells.json`, `"shells"` in the garden's profile.
- All crabs and shrimps now cost less of the game's time (three near her: .64 before, .38 ms now).
- Rough: the dance is a stand-in until the movement thread makes their own. Not timed on the Mac, not looked at by night.

## A blue carpet anemone with a second clownfish family in the calm garden (2 Jan 2027; Gary's card "Put this blue carpet anemone with its clownfish in the calm garden?", 01:13Z: "Yes, put it in")
- What you will see: on the bare front of the low cream mound lies a thick folded carpet of about 5,000 short fingers, blue fading to violet, 87 cm wide, with four clownfish close above it, each with a hollow of its own to bathe in.
- New: `creatures/soft/carpet.py` grows a body that buckles into folds and lies on the measured rock (`tools/place_look.gd` SEAT= writes that rock); `families` in a place's record = more clownfish homes, each on its own kind of anemone; `near` and `nests` in `core/m35_lives/family.gd` (unset: as before); `seat_shade` in `soft_life.gd`.
- Rough: the fish hover over the folds more than they nestle in them, and the soft shade on the rock is faint. Not looked at by night, touched, or timed on the Mac. The rock under it is firm, the carpet itself is not.

## The glow lights the place (2 Jan 2027, plankton thread)
- Gary, 2 Jan 2027 05:57 Bangkok, on five pictures of a glowing bay: "These look prettty good"; 08:13, on the card: "Yes, but dimmer on the floor" (half the light on sand and stones).
- What you will see on the moonless night: a swimmer's glow falls on stones, rock and sand under its wake. The glow is ragged patches with sparks in clusters, deep blue to cyan, white only in the hottest torn water. From over the sea the ripples break it up, and dolphins' backs stay dark.
- Roots: the glow was a picture over the water and lit nothing (`adapters/godot/plankton_lamps.gd`, lamps left behind in the wake); a back fin's light lay on the back (`look/plankton_skin.gdshader`); fine stripes came from step noise (`look/plankton_haze.glsl`).
- Off: AO_PLANKTON_LAMPS=0, AO_RAGGED=0. Test: `tests/test_plankton_lamps.gd`.

## She stays herself in the Canyons, the First Cave and the coral tree forest (2 Jan 2027, caves thread)
- What you will see: through the door from the garden she keeps her own face, hair and suit. Before, she turned back into the old grey figure.
- Root: these places' records never named who swims ("swimmer"), so the game took the stand-in; our films set AO_GIRL_BODY by hand and hid it. Mended where the records are written (`tools/blockout/canyons_level.py`, `coral_trees_level.py`) and in the records; the First Cave at noon takes it from the Canyons.
- Found by the thread that swims the whole way as one.

## hands.py keeps her face's own normals (2 Jan 2027, girl model thread; tool only, nothing looks different)
- ROOT CAUSE mended: `tools/girl_light/hands.py` dropped the normals of her face's shapes each time it ran (they had been put back by hand after it). Run on today's girl it now gives today's file back, every mesh the same.
- Her hands stay as they are. Tried and refused the same day: knuckles, pads and waists (Gary, 07:28 Bangkok: "Too much noise.") and a smooth one-colour hand with bent fingers at rest (08:01: "Today's hands are ok."). Both are in the history of this branch (092abf6a, 29ed3ebc).

## The other fish move as well as the boxfish and the cowfish (2 Jan 2027, fish movement thread; Gary 1 Jan 22:57Z: "How about other fish")
- Every fish that hangs wanders a little; every rower rows itself round a turn; no two side fins mirror each other; sergeant major and butterflyfish pause between strokes; snapper, squirrelfish, batfish and foxface beat faster the faster they swim; clownfish, surgeonfish and Moorish idol beat a little faster; the soft back and belly fins of five more fish ripple. Shared code (`fish/gait.gd`), driven by the records (`core/m31_school/gaits.json`); meanings, sources and ESTIMATES: `fish/GAIT.md`.
- A fish that backed up (sergeant major, squirrelfish, butterflyfish, sweeper, triggerfish, boxfish) stood dead within one picture. ROOT CAUSE: the line in `school_sim.gd` that keeps a fish above its slowest speed lifted it there at once. Now it brakes in a tenth of a second. New check F6 in `test_gaits.gd`.
- `test_gaits.gd` F4 read a nose steeper than 64 degrees as a dead stop; it now measures along the nose.

## No more corals hanging in open water at the end of the calm garden (2 Jan 2027, rock thread; found by the whole-way thread)

- What you will see: on her way out, from about (78, 37) to (105, 59), the corals that hung in the water or lay on bare sand are gone.
- ROOT CAUSE: the new canyon wall (PR 1039) took out the old wall's parts, but the garden's record still borrowed the 904 corals that grew on them (`profile.json` "forest"). Their box is gone from "in", 15 more loose ones are in "gone", and "hidden_from" is measured anew against the new wall, so none pops into view.
- Test: G13 in `tests/calm_garden_check.py` counts borrowed corals without rock within .6 m: none allowed.

## No more dark blotches on her suit in the shade of rock (2 Jan 2027, caves thread)
- Gary, 2 Jan 2027 00:15 Bangkok: "Girl looks weirdly shaded in the top picture" (the First Cave's way out); 05:45, on the card: "Yes, put it in".
- What you will see: in the shade of a rock her suit is one even cloth. Before, the rims of her folds shone orange and the rest stood beside them as brown-black patches. In open water nothing changes.
- Root: a side that turns from the sun keeps a fixed share of it, so that her own shadow does not count twice. It kept that share also where rock takes the sun away. Now it asks the kept shadow picture of what stands still, in which she is not (`look/kept_shade.gdshaderinc` sun_round; girl_light, girl_hair; `round_k` 0 = before).
- `place_keyframe.gd` tries: "hers" sets values on the game's girl, "still": true keeps her pose from try to try.

## The First Cave's rocks keep their form out of the sun (2 Jan 2027, caves thread)
- What you will see: up close and in the shade, moss stands up in soft cushions and the stone is a little crisper. Nothing changes in other places.
- Root: relief (the moss's tufts, the rock's baked bumps) bent only the sun's light; the soft light knew the broad form alone, and in a cave most rock lies out of the sun. Now it falls on both (`look/rock_surface.gdshader` shade_form). The finest tufts looked woven in it and leave three times as early; a moss edge is drawn no steeper than `moss_steep` .3, or it stood there as small stairs.
- Per level: `"stones": {"form": 1}` in its profile; `AO_STONE_FORM=0` = as before. About 1 % more work per dot of moss rock (m1_weight).

## Moon wrasse's blue and red side fin, trevally's finer blue spots, one belly fin (2 Jan 2027, close fish thread; Gary 1 Jan 23:18Z "All three" on "Put the new moon wrasse, trevally and cleaner silver in the game?")
- Moon wrasse (r15_fins_jan2, before r14): the side fin is a blue paddle with a red heart along its rays, the yellow of the tail lies in its hollow, toward the rear edge. New in the maker for any fin: `paint.fins.<fin>.heart` (another pigment along the rays, from one ray to another, over part of their length).
- Trevally (r26_spots_jan2, before r25): blue scales smaller, paler and apart; the brow's colour runs down to the mouth where a white smear lay on the lip (`paint.ground.to_mouth`, `maps.over_mouth`); the side fin's yellow comes in ray by ray out of a silver root.
- Every close fish: where two belly fins overlap, the farther one no longer stands inside the nearer as a darker shape with a hard edge. ROOT CAUSE: a clear fin takes its share from what stands behind it, and both fins did, in the order the mesh holds them. Now the farther fin gives its light only where it shows alone (`creature_school.gdshader`, `far_fin`). Check FT5 in `test_fins_through.gd`: from left and right .74 of the belly fins' dots looked otherwise, .06 since.
- Every fish at its next build: no white crumb of light under each nostril (`cage/near.film_tight`, pits).
- Every silver fish, near and far: no mint green on a belly or a low fin over pale sand. ROOT CAUSE: a mirror looked at the sand through the water's true loss of red, while the eye sees the sand itself with its red given back (`w_c_eye`, 22 Dec); so the same sand was pink beside the fish and green on it. Now a fish's mirror sees it as the eye does (`look/water_light_read.gdshaderinc`, and the full maths in `water_light_direct.gdshaderinc`). Trevally's belly: Lab a -10.8 before, -3.1 since. Seen beside the old on trevally, silver sweeper and squirrelfish.
- Close silver is as soft as far silver (`mirror_lobe` .65 on the near body, was one sharp ray): each leaning scale showed either sand or open water and the side flaked where the two meet.
- The soft mirror's looks stand still in the water (six at fixed heights, weighed by the skin's lean) instead of leaning with it: no jump from open water to sand along a silver side, and a side can carry two to three times the metal (`creature_school.gdshader`).
- Checked: test_water_light_table, test_shader_slots, test_shader_numbers, test_fins_through, test_fish_shade, test_near_maps, test_school_maps, the maker's own tests. School: all but S32 (look/spray_parcels.gdshader, in main before this, PR 1014). Not checked: the garden's corals level (too big for the cloud machine), the speed on the Mac (near silver skin asks for the water's light six times a pixel, once before).
- Still rough: the wrasse's bars are too even, the trevally shines less than living ones (next).

## Her hair, cleaned up (2 Jan 2027, girl model thread)
- Gary, 2 Jan: "Clean up the hair". Card, 2 Jan 06:00 Bangkok: "Yes, put it in".
- What you will see: the same hair, moving the same way. Close up no more torn lines where two bundles cross, no pale splinters on her crown, the curl grows out of her crown by itself with no torn bits round its foot, no pale stump behind her right ear cup, no chips of hair along the headband.
- ROOT CAUSE: two round bundles that overlap cut each other flat, and the cut is a torn line. The builder now works out which bundle lies on top, and the picture draws that one whole (`order()`, `over()`, `lift()` in `tools/girl_light/locks.py`, `lift_k` in `look/girl_hair.gdshader`; test H15). Nothing is moved for it, so every bundle keeps its own swing. Store: `hair_r10`, supersedes `hair_r9`.
- One lock could leap 4 to 6 cm in a single tick as she came up to the surface (found by the swimming thread). ROOT CAUSE: an end that lay on an ear cup and sank into it was put over the cup's rim at once. Now it slides there (`OUT` in `adapters/godot/girl_hair.gd`, test H16: 4.7 cm before, 0.6 after).
- Still rough: a few small notches where bundles meet, seen only close up. Not checked: the garden's light, the Mac.

## The rock arch on her way out is firm broken rock (2 Jan 2027, rock thread; in the game on Gary's card, 05:36 Bangkok, "Yes, put it in")

- Same place, same shape (v8_head_arch_d for v8_head_isle_s2_w1, calm garden only): broken blocks in place of horns and soft knobs. Its moss was grown again; a low dune covers its flat foot, and 88 stones stand on the new sand. The sand elsewhere is unchanged.
- Tools: sand_near.py (new sand only round one changed rock); bed_cut.py no longer shows the stairs of its own grid on flat faces.
- Store: assets/world/rocks_arch_r2. No longer used by the garden: way_wall_sand, film_1_v286, kf_kit_creeper_moss_arch_v286.
## Closing the game soon after its first start no longer crashes it (2 Jan 2027, speed thread)
- In the minutes after a very first start the game packs its pictures in the background. Closed meanwhile, it ended in a crash, five times of five in the test. ROOT CAUSE: the work was a lambda and was freed with its script while it ran. Now it is a named function (`adapters/godot/kept.gd` `_work`), and the picture in hand is finished before the game goes (`Kept.stop`, `quit_clean.gd`).
- Test: `tests/run_quit_clean.sh` QC3. The packing is now among the jobs `tools/core_ops.py` checks. Not checked: the Mac.
- Next Mac run: `garden_new31` also times the great anemone (PR 1060) from 1 m, with and without.

## The longhorn cowfish has soft lips, and keeps its face half a metre off (2 Jan 2027, boxfish thread; Gary's card, 05:45 Bangkok, "Yes, put them in")
- What you will see: its mouth is a pale soft ring that rolls inward, rosier inside, and opens round as it breathes; no dark smudge on the upper lip, no yellow chin, no black wedge at the gill slit. A little farther off its eyes look ahead instead of sliding to the side, and its mouth opens round there too.
- WHY: a hole with a punched edge is not a mouth. And the body drawn from about 17 cm of the camera on had a flat eye that the engine draws as a clear ball, and a jaw on a hinge alone.
- HOW: record word `jaw.linkage.round.roll`, `mouth_system.unfolded`; level 0 carries the eye's ball (`cage/eye.py plain_dome`, as many triangles as before) and the near level's mouth shapes (`mouth_system.plain`, `mouth_shapes.level0`, `head_motion.gd farther`). EVERY fish gets the last two with its next export, no new paint. Pack lactoria_cornuta_nemo r4_jan2 in place of r3_jan1.
- Tests: round mouth 7, linked mouth 4, eyes 41, the export test, `test_gaits`, `test_eats`.
- Still rough: from half a metre the mouth's inside is darker than up close and the side fins are solid white. Not timed on the Mac.

## Night from the ship is as dark as night in the water, and the ship stays orange in it (2 Jan 2027, ships thread; in the game on Gary's card, 05:37 Bangkok, "Yes, put it in")
- What you will see: in shallow water the night round the ship is darker and the lamps draw a clear pool of light on the sand. The two displays are 40 % dimmer in the dark. The hull is orange at dusk and by night, where it was grey brown or pale brick. By day nothing changes.
- WHY: Gary, 2 Jan 01:16 Bangkok, on a night picture: "Why is night so bright". Since 28 Dec her eye opened to the dark while she sat in the ship, in shallow water too. And from dusk on the light has too little red for orange paint.
- HOW: her eye opens in the ship only in the deep, under a roof of rock and in the quiet watch (`VesselRig.eye_most`); coloured paint keeps its own hue, and takes the less help the more red the light still has (`look/painted_shell.gdshader` `hue_k`). Details: engine/godot/CHANGELOG.md.
- Tests: test_sub_model 34 (two new, each with a planted fault), ship body 13, thrift 8 (now says at once when it is run in real time), programs 3, shader places 2.
- Still rough: not looked at far down, not timed on the Mac (the hull's paint weighs about 5 % more).

## The great anemone anew (1 Jan 2027, crustacean thread; Gary's card 22:35Z "Yes, put it in")
- What you will see: every great anemone in the calm garden, and the clownfish family's home, is a full crown of long soft lilac arms with pale ends on a broad, folded plum body that grips the rock. The arms bend together with the water. Touch it, and the body draws shut like a purse with a tuft of arms on top. Before, it was a flat rosette of thick white-tipped fingers with no body to be seen, and shut it was a heap of stubs.
- The clownfish swim and bathe higher up, in the taller arms; the porcelain crab sits on the bright lip in front of them.
- HOW: creatures/soft/soft_life.py 0.6.0 (`crown`, `purse`), look/soft_life.gdshader CROWN. Supersedes store life/soft/anemone_magnifica/soft_v4_dec23.

## Moss on sunny rock no longer breaks into dots (2 Jan 2027, caves thread)
- What you will see: from 2 to 9 metres the moss on a sunlit rock is one soft coat. Before, it broke into light and dark dots as she came near.
- Root: its tufts stand up from the rock down to 1.4 cm, finer than one dot of the picture covers from a few metres, so the slope from dot to dot was chance. Each size of tuft now leaves before that (`look/rock_surface.gdshader`, `moss_fine` 0 = as before). Dot-to-dot jump on the rock at the way out: 16.9 to 3.3.

## The new sand at the First Cave's way out runs out under the ground (2 Jan 2027, caves thread)
- After the bend its edge stood 10 to 30 cm in the air, cut like saw teeth (in the game since 2 Jan 01:00 Bangkok, PR 1021). Root: it lies on a slightly raised copy of the ground and ended there. `sand_waves.py` 0.2.0 lets it dive under the drawn ground where it ends, and stops when an edge hangs.

## The loading check counts the game's own hand-overs only (2 Jan 2027, speed thread)
- `tools/perf_runner/handover_count` said 71 KB (limit 64) for a very first start (grass thread). False alarm: Godot presses pictures small on a graphics device of its own, with a buffer of its own, and the check had added both up. Now each device is counted by itself. A cold start passes: 45.5 KB at most, none past the end on either device.
- Next Mac run: `garden_sand31`, the sand's close ripples on and off (PR 1048), view `sand_close`.

## Her eye adjusts to the dark and back, by what she sees (1 Jan 2027, light thread; Gary's pick, 18:29Z)
- What you will see: swimming into the First Cave it is dim at first, then opens up to the brightness you know in about three seconds. Coming out, the day is a little too bright for a moment, then settles. Open water, the sun, the night and the deep blue stay as they were.
- Not checked: the full Canyons with corals in one film (this machine is too small), speed on the Mac.



## It rains, and what the rain and the sea touch is wet (2 Jan 2027, rain thread)
- Gary, 2 Jan 2027 00:19 Bangkok: "10/10 rain. Photo refs. And how rain interacts with surfaces. We need wet surfaces sim. For water/rain."
- What you will see: in both storms rain falls round her. Each drop throws up a small crown, leaves a ring on the sea (from below too), and the far sea is lost in the rain. Ship and Atlas are beaded like a car's paint, drops run down the glass ball in threads while the cabin stays dry, rain bursts on the hull and drips off its edges. Her face has drops on it, her suit is darker, her hair shines. What comes up out of the sea is wet too, runs off and dries in a few minutes.
- ALSO SEEN: out of the water ship, Atlas and girl are lit by the sky. They were lit by the water's light up there, which made the ship brown.
- THE SEA ON THINGS (Gary, 2 Jan 05:50 Bangkok: "surfaces like ship or rock or half submerged objects should have a dynamic wet film when waves/water touches them"; 07:25, of the first film: "Jittery and doesn't look right especially on rock"): each wave leaves a sheet of water that thins from its top and runs off. On paint and glass it is one quiet skin, then drops. Stone goes dark and shiny with a soft upper edge and thin white threads run out of its cracks for a few seconds (photographs of sea rock; the glassy layer of the first try is in none of them). The water is worked out 15 times a second and drawn gliding between two steps: that was the jitter on the skin; the sea's own height still goes in steps in calm seas until PR 1014 is in.
- After a second critique: wet tops catch the grey sky in the rain, thin long runs instead of chalky drips, a fine bright lip where the sea meets rock, hull and legs, wet paint darker than dry. The ship's lamps are bent by the sea like her hull (they hung loose below the engines, seen from the air).
- Half in the sea: there is air in the ship's glass ball, the sea no longer runs through the cabin; hull, rock and suit keep their colour right under the line (they went black in the storm, then pale).
- HOW: `adapters/godot/rain.gd` (the rain round the eye; a mood's "rain" in mm an hour, `world_dress/sky/moods.json`), `adapters/godot/wet_body.gd` + `look/wet_body.glsl` (the water on a thing's skin, worked out in a small box of cells that goes with it) + `look/wet.gdshaderinc` (how it looks). One system for everything above the sea. Under water each thing wears its old program, so it costs nothing there.
- Check: `tests/test_rain_wet.gd` (RW1 to RW7). Workbench: `tools/rain_lab.gd`. AO_WET=0 = without the wetness.
- Weight on the M1: the sea from above 5,628 to 5,958 instructions, from below 9,791 to 10,068, the wet hull 17,898 to 22,977 (only over the water). Not timed on the Mac.

## Sand close to her has form: ripples after photos of real ones (2 Jan 2027, sand thread; on Gary's card of 01:22 Bangkok, "Yes, the calmer one"; AO_SAND_CLOSE=0 = off)
- What you will see: within 5 m about half the sand has ripples a hand apart with thin sharp crests and wide round hollows, here and there faint rungs across the hollows; the other half stays smooth. Further off it is as calm as before
- ROOT CAUSE of the flat look: between the grain (17 mm) and the built ripples (16 cm and up) the sand had no form. Now one grown tile for every place's sand (`tools/floor/sand_close.py`, `look/sand_close.gdshaderinc`), shaped after photos of shallow Bahamas sand (project files plans/sand/close_jan1/PHOTOS.md)
- Her marks (sand_marks): a touch wipes the ripples out. Two old faults mended: the sand round a mark was pale (its piece of ground lacked the floor's own slope gain), and dark red nicks lay along its edge (it stood 2 mm proud of the floor, which the contact shade saw)
- Not timed on the Mac.
## The calm garden: a real low rock under her start, and the stone wave in broken stone (2 Jan 2027, garden picture thread; on Gary's card "Put the new start rock and the new stone wave in the game?": "Yes, both")
- What you will see: at her start the corals stand on a low layered rock that lies in the sand, at different heights, where thin flat slabs lay. The stone wave is broken stone instead of smooth dough, its opening has two large broken faces instead of a rounded edge with something like a face in it, and its shaded side is lighter.
- Sand lies higher against both rocks. Single flat scraps of stone that came through the sand there are covered.
- HOW: `tools/rock_cast/low_beds.py` 0.2.0 (one buried bed that comes out as five rocks; from .3 m over the sand downward the stone only grows wider, so no underside shows), `broad_planes.py`, `coral_seat.py`, `sand_bank.py` 0.9.2 (a low bit of rock that comes through alone goes under). The wave's stone row wears `paint_k` 1.5: not the light was too weak, its own paint was too dark. Stores rocks_start_r1, rocks_wave_r2, garden_sand_jan1; supersedes v8_head_crest_start7 in this garden and rocks_wave_r1's v8_head_stone_wave.
- `tools/blockout/quick_stills.gd`: stills of a place on a machine without a graphics card, before and after from exactly the same spots, several paints in one run.
- Checked: garden test, all corals root on stone, swim past both rocks, light, the three pairs of fish that live there, 45.5 of 64 KB handed over in the fullest picture (limit 48), what the machine has to draw (`test_place_speed.gd`, 20 of 20 lines, on a cut-out: the whole garden no longer fits a cloud machine for it).
- Still rough: the wave reads more like an arch than a wave. About 15 smaller scraps elsewhere. Not looked at or timed on the Mac.

## The sea is made before the place, so loading hands everything over once (2 Jan 2027, speed thread)
- Nothing looks different. While a place loads, each picture hands lists to the graphics card, and a Mac takes 64 KB of them in one picture before the game dies without a word. One of the calm garden's stood at 43 KB, and at 49 with the animals being added.
- ROOT CAUSE: the sea brings the pictures nearly every material reads (waves, floor from above, reef's light, mirror). It was made after the place, so all that was there was handed over a second time. Now it is made as soon as the level's light and ground are known (`adapters/godot/game_root.gd` `_make_sea`). That picture: 42.5 to 1.9 KB. AO_SEA_FIRST=0 = as before.
- `tools/perf_runner/handover_count` looks at 75 pictures, not 42, so that a fuller place's last ones count too.
- Checked: same picture in the small grey place (three views: 2 dots of 691,200 differ, by 14 of 255 at most). Not checked: the whole garden's picture (too big for the cloud), the Mac. The fullest is now the place's own last picture, 45.8 KB (animal stories thread splits it).

## The longhorn cowfish's new face (2 Jan 2027, boxfish thread; PR 1040, on Gary's card of 01:13 Bangkok, "Yes, put it in")
- What you will see: clear domes over its eyes with a deep blue, lopsided pupil, brown above and silver blue below; fine raised grains on its skin; a pale snout whose mouth opens as a small hole when it breathes and blows sand. Its home and its way of swimming stay.
- Pack `assets/creatures/lactoria_cornuta_nemo/r3_jan1`, in place of r2_dec29; its record in `creatures/maker/records`; its breath in `core/m31_school/gaits.json` (`rest`: this mouth is never quite shut).
- New words for any fish (each does nothing unless a record says it): `eye.dome`, `paint.eye.look.shine_back` and `lip_to`, `scales.granules`, `jaw.linkage.round`, `breath.rest`.
- MENDED in the fish maker, for every fish from its next pack: mouth shapes were written with left and right swapped (`mouth_system.py`); a row of brow skin jumped where it crosses the eye's circle, two dark scratches (`cage/near.py`); a point left behind beside a horn's foot tore the eye's corner (`cage/horn.py`); torn notches at the foot of a snout (`form.py`, tracer `box.py`); `check` broke on every pupil with a flat upper edge (`checks.py`).
- Checked: a blue-striped snapper built with the old and the new maker has the same paint to the byte and the same skin.
- Still rough: its lips are hardly shaped, its gill slit opens as a plain dark hole. Not checked: cost on the Mac (its nearest body is 17.5 MB, was 10.8).

## The first tall rock on her way out is pale layered stone (2 Jan 2027, rock thread)

- Same place, same outline (v8_head_tall_c for v8_head_isle_s2, in the calm garden only; the Canyons and the coral trees keep the old one). Slanted layers are cut along the rock's own ribs; its coat is "shell" instead of "earth", and so are the 27 small stones round it. Its moss was grown again.
- Tools: a rock that lies on its side in the game now knows the sea's up (`up`, `foot` in bed_cut.py, read by stone_skin.py): light tops, silt and growth sit on the right side.
- Store: assets/world/rocks_tall_r1. No longer used by the garden: film_0_v286, kf_kit_creeper_moss_tower_v286.
## The water in a cave's door stays as clear as it is (1 Jan 2027, light thread)
- What you will see: where a cave's light meets the day's, the water no longer turns pale from one picture to the next.
- Her eye that adjusts by what she sees is ready but off; Gary picks between it, by place, and as today.
- Not checked: speed on the Mac.

## No white film on her or Atlas under a roof (1 Jan 2027, night glitches thread)
- Gary, 1 Jan: "Check in other lighting conditions if such film exists". Drawn in all nine skies and in the First Cave, each with and without her edge and the mirrored sky (`tools/pale_edge.gd`, new). Open water: no film by day, golden hour, blue hour, rain, storm. Found in the dark of caves.
- CAVES, root: her pale edge, the shine on her hair, the wet film on her skin, her visor, and the sky mirrored in Atlas and her pack took the open water's light without asking the place's light grid, and their shaded sides always kept a fixed share of the sun. Both go by the spot now: `w_sheen_here` and `w_sea_round` in `look/reef_light.gdshaderinc`, used by `girl_light`, `girl_hair`, `girl_light_glass`, `painted_shell`. In open water both are 1.
- MOONLIT NIGHT: a pale edge half as strong was tried and not taken (Gary's card, 1 Jan: "Only the cave mend"); moon_night "rim" stays 8.
- Test: `tests/test_sheen_under_roof.gd` (nightly). Supersedes: nothing.

## Her hair: every bundle swings on its own, and the base of her neck is covered (2 Jan 2027, girl model thread)
- Gary, 1 Jan: "I think my no clipping rule might be ruining the direction. In motion there be one looks very bad, all the hair is stuck together and moving as one. No more hair stand bundle physics"; 29 Dec: "At the base of the neck add more locks to cover the sparse area a bit more". Card, 2 Jan 00:44 Bangkok: "Yes, put it in".
- What you will see: the same hair as before when she hangs still. In a swim each bundle sets off and comes to rest in its own time and its soft end curls and trails. At the base of her neck eight soft pointed locks more.
- Two bundles beside her ear cups trembled in every swim, 5 mm to and fro each tick. ROOT CAUSE: the last push out of the cup left the chain too long, and the next tick pulled it back in. Now each round ends at its true length, and an end caught behind a cup slides round it in calm steps (`adapters/godot/girl_hair.gd`, test H14: 1.1 mm, before 7.3). Hair in her collar and straps in a swim: less than half.
- No two bundles alike: `OWN`, `BEAT`, `LOOSE` in `girl_hair.gd`. Ends on the collar are pointed, not torn (`tools/girl_light/touch.py` WIDE). Store: `hair_r9`, supersedes `hair_r5`.
- Refused on the way, so nobody builds them again: every lock laid apart from its neighbours ("Regressed. Today was better"), and shared chains for neighbours (his words above). Why: `tools/girl_light/README.md` "Her hair".
- Still rough: bundles overlap a little as they swing. Not checked: the garden's light, the Mac.

## The canyon wall at the end of the garden is broken stone (2 Jan 2027, rock thread)
- Gary, card 2 Jan 2027 00:23 Bangkok: "Yes, put it in".
- What you will see: where a soft pink wall stood at the end of her way out, a layered headland stands. Its end has broken off and leans away, blue water shows in the gap, and she can swim through it (1.5 m of free room on every side). A fallen block lies beside it, green moss grows round the gap.
- `way_out.json`: `v8_head_wall_a`, `v8_head_wall_b` (coat `reef`), three blocks, sand `way_wall_sand`, moss `gap` (`tools/reef/kit/moss.py`) with its film. Records `rock_cast/cuts/canyon_wall_a.json` (cell .09), `canyon_wall_b.json` (cell .11).
- In the garden only: `profile.json` no longer names the Canyons' `solid_00` to `_18` nor `canyon_foot.json`. The Canyons keep their own walls and moss. Supersedes in the garden the wall of PR 887 and the sand canyon_foot.
- Store: `rocks_wall_r1`.

## The ship has clear glass and a hull made of plates (1 Jan, ships thread; in the game on Gary's card, 2 Jan, 00:37 Bangkok, "Yes, put it in")
- What you will see: the glass ball is clear to its foot, so her shoes and the cabin's floor show. The hull has soft seams, is darker where engines, arch and feet meet it, and the sky stands in its lacquer as a small bright window. At dusk there is a little more light on her face.
- WHY: two blind judges named "a thick, milky green rim and a foggy fade that cuts off the cabin floor" and "even, smooth plastic with hard, broken seam lines". The same judges found no difference between the yellow and the orange coat from the same places.
- MENDED: orange teeth along the arch at dusk; a small blue ship beside the dash, seen from outside; a ship that did not go dark after she left it in 5 m of water.
- HOW, tests, weight: engine/godot/CHANGELOG.md. New tools: `tools/ship_studio.gd` (the ship in a picture that waits for orders), `tools/small_sub/repaint.py` (new paint in a minute).
- Still rough: at blue hour the orange hull turns grey brown. Not timed on the Mac.

## The grey storm's clouds have depth too (2 Jan 2027, sky thread; PR 1037, on Gary's card of 00:18 Bangkok, "Yes, use it")
- What you will see: the grey storm's sky is as closed and as grey as before, and its clouds are bodies that hang down and cover one another, where one blurred sheet hung.
- HOW: the ceiling of the storm with low sun (below, `look/sky_map.glsl` deep()) for mood `storm`: only its numbers in `world_dress/sky/moods.json` change ("hang_m" 420, "torn", "skin_m", rain curtains nearer and denser).
- Still rough: its rain is hardly visible. Not checked: speed on the Mac.

## Dark night: no burning chips in the corals, no white balls, no white film, slimmer comet trails (1 Jan 2027, night glitches thread)
- Gary, 30 Dec, on three pictures of the moonless night: "yes the burning patches within coral. and white orbs when she swims. also the white film over her and atlas in second pic. comet trails of her and atlas might need to be even tighter so they do not hog the screen/view, when observing other animals." The darkness stays as it was ("the darkness is ok").
- BURNING PATCHES, root: one mint plate coral on the teal mound has 74 corners painted with no red at all. The corals raise their paint to a power, which is nought where the paint is in full light, and nought to the power nought is no number on a chip that goes by the logarithm, as the Mac's quick way does (in the cloud it is one, so no picture from there showed it; worked out from the source, not yet seen on the Mac). A coral some metres off is painted at its corners, so one broken corner broke whole triangles: a black chip by day, and burning white, with a red glow round it, once the Mac had enlarged the night. Drawn in the cloud the way the Mac works it out, the same coral breaks at the same spot in the same shape. Now no paint is ever wholly without a colour (`look/seabed_surface.gdshader` PAINT_LEAST), and the stones' powers are guarded too. New check `tests/test_no_nought_power.gd`.
- WHITE BALLS, two roots: (1) the plankton's sparks grew and shone without end close to the lens (`look/plankton_spark.gdshader`); (2) the stand-in light balls from before the plankton still lit round her near the clownfish (`blockout/blockout_stir.gd`): where the plankton lives it takes the stir itself now (`Plankton.tell`).
- WHITE FILM, root: two lights that belong to a moon or a bright sky shone on the night that has neither: the pale edge on her, and the bright window of sky mirrored in Atlas and her pack (`look/painted_shell.gdshader`, sky_mirror). Both are numbers of the night now (`moods.json`, star_night "rim", "mirror"). The moonlit night keeps them.
- TRAILS: a slim swimmer drags less water along and lights it closer to the skin (`Plankton.SLIM`: her .85 and Atlas .9, fish as before; `AO_SLIM=0` = as on 30 Dec). Check P9 in `tests/test_plankton.gd`.
## Storm with low sun: a cloud ceiling with real depth over a burning strip of sky (2 Jan 2027, sky thread; PR 1035, on Gary's card of 00:06 Bangkok, "Yes, put it in")
- What you will see: a second storm beside the grey one. Heavy slate clouds hang low with torn undersides, far to one side the sky is open, and the low sun shines in under them: it gilds their rims there and leaves the rest dark. A torn scrap stands before the sun, rain falls slanted from the edge, the sea is slate green with a path of gold. From below: dark teal, the storm's light golden overhead.
- ROOT CAUSE of the grey blur a storm's sky was: its closed layer was one flat sheet with shades painted on it (`look/sky_map.glsl` deck()). Now one marches up into bodies that hang from it (deep(), mood numbers "hang_m", "torn", "skin_m" in "deck"), so near ones cover far ones, and the sun's light is followed in under the layer's edge. Only a mood with "hang_m" has it: the grey storm and all other skies are as they were.
- Mood `storm_break` (a draft since 29 Dec): sun at 3.4 degrees, its own light under water.
- COST: this map takes about 2.3 times as long as the grey storm's to draw (here, without a graphics card), still one small piece a picture. Not timed on the Mac.
- Check: `tests/test_sky_map.gd` SK9 (open on the sun's side only, closed down to the horizon everywhere else).

## Moss on steep rock no longer smears (1 Jan 2027, caves thread)
- Close by, moss on slanted rock wore long streaks: its tufts were a flat pattern read at a slant, which never changes along that slant. Now a pattern in all three directions (`look/rock_surface.gdshader`, moss_field). Four blind judges in two rounds, all for the new one. `place_keyframe.gd` tries: "stone": {"named": "v8_head_*"} sets values on reusable rocks.

## New broken stones on her way out of the calm garden (1 Jan 2027, rock thread)
- Gary, card 1 Jan 2027 23:22 Bangkok: "Yes, put them in".
- What you will see: the loose stones along her way to the Canyons are broken layered blocks now, half sunk, in heaps with one that leads, where round lumps lay before.
- `way_out.json`: four blocks `v8_head_block_a` to `_d`, heaps laid by `rock_cast/rubble_lay.py`, sand `way_blocks_sand`. Blocks from `slab_grow.py` 0.3.0 (unequal beds, lines that fade, broken corners), records in `rock_cast/events.json`. `event_grow.py` 0.3.0 grows a wall from a ground plan (for the canyon wall, not in the game yet).
- Store: `rocks_blocks_r1`. Supersedes the heaps of PR 986 and 1000.

## A rare crash in the fish schools is mended (1 Jan 2027, small fish thread)
- What you will see: nothing different. Before, the game could close by itself at a school's very first picture (seen once, in a test of the grass thread on 1 Jan; by our count about once in 700 first pictures).
- Cause, in the engine (godotengine/godot issue 124010): Godot 4.7 writes down at an operator's first run which function it calls, if it did not know both sides when it read the script. Two processor cores that come to such a line for the first time together: one reads the half-written note and jumps to nowhere (signal 11). Made to happen on purpose: 2 of 4 runs with such lines, 0 of 4 without.
- Cure: no such line is left in the work that runs on several cores: the fish's poses, which corals are drawn (both eyes), the coral polyps, the seagrass beds, the rock's paint, the ground's cells. Same sums, same results. The schools' thinking has 151 of them still (it reads its numbers from a dictionary), so the first thought of the whole game is thought alone.
- New: `tools/core_ops.py` (list of jobs: `tools/core_ops.json`) reads every function such a job calls and names each line that two cores can trip over; in `tests/run_all.sh` with a planted fault. A new job on other cores goes into that list.

## Golden hour: gold clouds, sweeping veils, deep blue above (1 Jan 2027, sky thread; PR 1023, on Gary's card of 23:16 Bangkok, "Yes, put it in")
- What you will see: the clouds are gold where they were beige, fine high veils sweep from the sun to the tall cloud where one big slab hung, the sky above is deep blue, and the sun's side glows without burning to white. Under water the light stays as it was.
- ROOT CAUSE: the picture was as bright as at noon, and so bright a gold bleaches. A mood can now say how bright it looks from over the water too ("ev", stops, `adapters/godot/world_root.gd`; only golden hour does, -0.95), as it could from below.
- The low sun itself glows in the air: its rim goes over into its own warm light. It was a white cut-out with a hard edge, the same fault as the moons' of 30 Dec (`look/sky.gdshader` sun_glow, mood number "sun_in_air"; only golden hour, and a passing's low sun).
- The sun stays at today's height: lower, its colours came more easily, but no light was left in the water.
- While the sky passes over her as she sleeps (`adapters/godot/sky_pass.gd`), three faults of a dusk seen from over the water are mended: the new number runs along with the others; a dusk that begins with a low sun starts at its beginning (it had a third of the night in its first picture); the high veils and the closed layer thin away and gather like the low clouds do (they changed from one picture to the next, a flicker). New check: test_sky_pass CASE=3, dusk over the water; before, 2.2 stops back and forth.
- Still rough: the middle of the sea is a little dark. Not checked: speed on the Mac.

## Moon wrasse with a fuller body, trevally with a silver side (1 Jan 2027, close fish thread; Gary's card, 1 Jan 23:18 Bangkok, "Both")
- Moon wrasse (r14_body_jan1, before r13): a deeper breast and a slimmer stalk instead of an even tube; fine dark red lines over a calm clean green; the brown band before the tail is gone. ROOT CAUSE of the tube: our own style's push (`style.shape`) took 5 % off its body; the record now says how deep a living one is. Its lines are its rows of scales (`coats.rows`).
- Trevally (r25_silver_jan1, before r24): a silver side and cheek where it was green, a tail blue to its edges, fewer and finer black specks. ROOT CAUSE of the green: the colours of its head and gill cover ran on far below the mouth's line; `silver_below` in the record (paint.ground.regions) lets the silver begin where it begins on a living one.
- A blind critic (Opus, not told which is new) picked the new one for both: 62 against 49, 61 against 44. Engine tests: near maps, shader slots, school maps, clear fins, shader numbers, fish shade pass; of the school's only S32 and M2, which fail in main as well.
- Pictures: project files look/fish_close_dec23/{wrasse_body,trevally_silver}_new_and_today_1jan.jpg.
- Still rough: the trevally's silver is more chalk than metal, a pale smear on its upper lip; the wrasse's belly is a little straight. Not checked: among the garden's corals (out of memory here), speed on the Mac.

## Boxfish and cowfish: their side fins beat twice as fast; no fish starts out inside a rock (1 Jan, fish movement thread; Gary's card, 1 Jan 23:17 Bangkok, "Yes, put them in")
- Gary, 30 Dec 21:42 Bangkok: "My last comment regarding boxfish dorsal (misspelled) needs correction, I inteded to refer to its pectorals."
- What you will see: the yellow boxfish whirrs along on its side fins, 9 to 12 beats a second (before: 6 to 8), the longhorn cowfish on 4 to 6 (before: 2 to 3). Their back and belly fins are back at the pace of the film he said yes to on 29 Dec.
- Only numbers of their two records (`core/m31_school/gaits.json`: `side.hz`, `rays`, `waddle`). ESTIMATES: nobody has measured a boxfish of 3 cm; a fish of 12 cm beats about half as fast.
- ROOT CAUSE of a fish in a rock (found by the close fish thread, `test_school` M2): a fish looks round for rocks every fourth step, and until its first look "no rock near" was only the value it started with, so the guard that keeps fish out of rock passed it over. One set down half a millimetre before a rock swam in and stayed. Now all are guarded until each has looked round once (`core/m31_school/school_sim.gd`, guard).
- Prior work: the words and the shell of PR 946; nothing new built.
- Not checked: speed on the Mac (nothing is drawn that was not drawn before).

## A porcelain crab lives on the clownfish family's anemone in the calm garden (built 29 Dec, in the game 1 Jan, crustacean thread; on Gary's card of 29 Dec 15:17 Bangkok, "Yes, put it in"; before: "Wait for an anemone home")
- What you will see: on the great anemone of the clownfish family sits a white crab with red spots, about twice life size, fans of hair at its arms. The anemone's arms lie against it like a nest, its feet hold on to them, it rocks with them in the current, shows its claws when a fish comes near and ducks down when she comes in fast. When the anemone shuts, it is startled once, then stands up and looks out over the shut arms.
- Every anemone of this kind: its arms grow out of the flesh with a wide soft foot and dark between them, no longer sawn off. Shut, the arms curl in like fingers; before, they were short pegs with ragged feet.
- HOW: record "perch" in the garden's profile.json, `blockout/blockout_perch.gd`, `adapters/godot/soft_perch.gd` (the seat), `SoftLife.sit()` (only that one anemone wears the program in which arms make room). Body store shell/r10, supersedes shell/r2/porcelain_crab.tar.
- Still rough: from a metre off it is a small thing to discover. Not timed on the Mac, not looked at by night. The pictures were judged once, before the nest was made.

## Fins without steps along their edge before the water's surface (1 Jan 2027, close fish thread)
- What you will see: the back fin and tail of every close fish end in a clean line before the bright water overhead. Until now that line stood in little steps, while the fish's body beside it was smooth.
- ROOT CAUSE: the water keeps its newest frame (`look/sea_fresh.glsl`), and water was told by "something see-through wrote depth here". A close fish's clear fins do that too, so the water's pixel right beside a fin counted as open water and was left out of the smoothing over time. Now every pixel round it must lie as high as the waves do; and a wave is 1.5 Hs + 5 cm from the still level (`SeaFreshEffect.WAVE_HS`, `WAVE_PAD`), not the 2 Hs + 1 m the surface keeps the eye clear of: in a lagoon that took every fin in the upper metre for water.
- New check F5 (`tests/test_water_fresh.gd`): a clear blade's edge before the water runs through a pixel in .58 of its columns (.17 before). F1 to F4, the clear fins (`test_fins_through`) as before.
- Not checked: on the Mac, where FSR 2 does the smoothing (the same rule feeds it).

## Two foxfaces behind the stone wave (1 Jan 2027, calm garden and animals' stories threads; Gary's card 29 Dec, 15:38 Bangkok: "Yes, put them in")
- What you will see: swim slowly through the opening in the stone wave and two shy yellow foxfaces live at the red fan behind it, nowhere else in the garden. Come fast and they hide behind the fan, then come back.
- Atlas comes after 5 seconds of good film of a new animal, whatever it does meanwhile (before: up to 17 seconds). While Atlas scans, your view zooms in on an animal that is far away.
- Not timed on the Mac yet. More: `engine/godot/CHANGELOG.md`.

## Coming rain: a tall sunlit cloud and a curtain of rain (1 Jan 2027, sky thread)
- Gary, card 1 Jan 2027 21:26 Bangkok: "Yes, put it in"; 21:26: "Check reflection near horizon. And underwater shots" (both checked, the reflection mended).
- What you will see: in the sky "rain coming" a tall white cloud stands on a dark slate foot, slanted rain falls from it with light beside it, and the sky on the left stays open. Before, a flat torn cloud with jagged edges lay over the right half and the rain hardly showed.
- The far sea goes over softly into the sky there, and on every calm sea a cloud's upright edge is mirrored soft, no longer as if cut with a knife.
- The storm and after the storm share the same rain: same skies, softer rain (even thin stripes stood side by side like a comb).
- `world_dress/sky/moods.json` rain_coming: the deck is gone, five standing clouds grow toward the right, two curtains 8 km away hang from higher than the clouds' own foot, so no strip of blue shows between cloud and rain. Damp air on the sea ("mist_m" 220): the last strip of sea mirrored the cloud's dark foot and stood as a violet line under the rain (7 steps of 255 darker than the sea next to it, now none).
- `look/sky_map.glsl` rain(): broad soft folds, the top lost in the cloud, slate blue instead of brown smoke.
- `look/sky_map.gdshaderinc` sky_clouds_rough: the ripples turn the mirrored ray to the side too, not only up and down.
- Still rough: a small stray puff left of the rain. Not checked: speed on the Mac.

## No dark flash in a cave's door, no strip of sand under the horizon (1 Jan 2027, light thread)
- What you will see: swimming through the First Cave's doors the light no longer drops for a moment, in or out. Low over the garden's sand, no hard band stands under the horizon where the ground falls away (at the big cliff's gap, and toward the Canyons).
- Her adjusting eye is built but off: Gary compares "way out only" with "both ways" first.
- Not checked: the full garden (this machine is too small), speed on the Mac.

## Blue hour: the moon is a slim crescent beside the set sun (1 Jan 2027, sky thread)
- Gary, card 1 Jan 2027 21:27 Bangkok: "Yes, put it in".
- What you will see: the blue hour's moon is a thin golden crescent with a soft glow on its lit side; its dark side is hardly more than the sky it hangs in. Before, it was a flat beige coin. The picture looks up 3 degrees more, so the moon has room.
- ROOT CAUSE: this moon stands 47 degrees from the sun, so a sixth of it is lit, but its dark side was drawn with 40 % of the lit side's light (the planetshine that carries the faces of the moonlit night). Now each mood says how much ("shine": .014 here).
- `look/sky.gdshader`: a moon that sits in the air ("melt") is shaded as a ball only when it is full; a crescent lies on the rim and keeps its light and most of its edge (moon_full), and its glow comes from its lit side. The moonlit night's two moons are as before (test SF6, the same numbers).
- Test SF6 also measures the crescent: lit edge .94, dark side .50, the sky round it .47.
- Not checked: speed on the Mac.

## Moonlit night: both moons sit in the sky, and their two lights melt together (30 Dec, sky thread; Gary's card, 30 Dec 09:58 Bangkok, "Yes, put it in")
- Gary: "Should the warm moon glow affect more things around it?"; "Both moons look pasted on"; "Should we blend the two lighting from warm and cold moon so it's coherent and they don't fight".
- What you will see: each moon is rounder, its edge soft, and it lights the air close round it; a thin veil before it lights up. The warm moon also lights the clouds over it, the edges of the bank before it and the haze under it. Away from it its light turns rose, then violet, before it meets the blue; on the sea its path has a rose skirt that lies over the cool path's side. Stars close to a moon drown in its light.
- ROOT CAUSES: (1) a moon was one even brightness up to a one-pixel edge, and the light round it began at a tenth of that: air and eye know no such step (`look/sky.gdshader`, moon_in_air; a mood's "moons": "melt", asked for by the moonlit night only: no other sky changes). (2) The night's blue tint lay over the warm moon's glow as well, so the air round it stayed cold: its glow is now added after the tint ("in_air"), close to it only. (3) Gold laid thinly over blue is grey: melt() in `look/sky_map.glsl` turns a moon's own light to rose and violet as it thins out.
- The night has as much light as before: the glow is weighed in with the rest (`SkyMap._pack`; test SK2). New check SF6 (`tests/test_star_field.gd`): no step at either moon's edge, its own light round it, by day and with no mood as before.
- Still rough: the warm moon's face is a little paler than it was. Not checked: speed on the Mac.

## Bluestripe snapper with softer blue lines, sergeant major with softer bars (30 Dec, close fish thread; Gary's card, 30 Dec 09:15 Bangkok, "Both")
- Catalogue judge, 29 Dec: "The blue lines are hard and even, and the belly lines are smeared"; "The dark bars have jagged edges, as if stamped on".
- What you will see: each of the snapper's four blue lines has a breadth of its own, the lower two the broadest, and is made of real scales with a thin dark border instead of a drawn outline; its belly is a calm silver. The sergeant major's dark bars run out over one scale of a tone in between.
- ROOT CAUSES: the maker drew a line as a band of one breadth with an unbroken border laid over the scales. Now a line is laid scale by scale (`coat/stack.py`, record word `stack`, breadths `lines_w` measured on living fish), the belly's fine lines are its rows of scales (`rows`), and a scale across a bar's side may take a tone in between (`melt`). Words in the maker's README; any fish's record can use them.
- FISH MAKER: the first two rows of scales behind the head no longer take a paint of their own beside a two-toned flank (`own_share` counts whole scales): the loose flat orange chips behind the snapper's gill. The packs of today still have them; the next snapper will not.
- Still rough: those chips; the snapper's lowest line looks a little green in the light off the sand (its paint is blue).
- Not checked: speed on the Mac (as many points and materials as before); test_place_speed (17 GB). `test_school` S32 (spray_parcels, mended in PR 1014) and M2 (lagoon_baitfish) fail in main as well.
- Supersedes packs snapper r25 and sergeant major r14 (_gills_dec30).

## The warm moon has its own light (30 Dec, sky thread; Gary's card, 30 Dec 09:16 Bangkok, "Yes, put it in")
- Gary, 30 Dec 07:27 Bangkok: "You mentioned the warm moon needs its own light too".
- What you will see: on the moonlit night the low warm moon lays its own peach path on the sea beside the cool moon's silver one, as wide as the moon itself (Gary on the first, thin one, 08:31: "Should the patch be that thin"). It swells and thins where puffs of wind roughen the water, and gets weaker where clouds stand before the moon. The edges of the clouds before it are warm.
- ROOT CAUSES: (1) only the brighter moon ever sent light to the sea (`look/sea_top.gdshader`): the other now has a path too (`sky_moon2`, `SkyMap.second_moon`). (2) every moon's light was blue (`SkyClock.MOON_TINTS`), also that of a moon painted warm: it lit its clouds blue. A moon with a colour of its own in a mood ("moons": {"A": [r, g, b]}) now gives light of that colour (`SkyMap.moon_hue`).
- In `moods.json`, "moons": "path" = how strong the second path is, or its colour; "on_clouds" = how much of its light the clouds take. Without a mood, by day, or with that moon down nothing changes, nor in any other sky.
- Weight of the sea's program on the stand-in for the Mac's chip (not timed on the Mac): no mood 5,602 instructions against 5,604, with a mood 7,864 against 7,674 (2.5 % more)
- Check: SK8 in tests/test_sky_map.gd.

## Plankton swirls 2.0, neon specks, and the school fish fit the Mac again (30 Dec, plankton thread; Gary's card, 30 Dec 08:34 Bangkok, "Yes, put them in")
- Gary: "Refine the swirls. They are stuttering and I think they become somewhat angular"; "For the trailing specks, check the color".
- What you will see: each kick or tail beat leaves a round curl with fine wisps that flow; the specks are the glow's own neon blue, white hot only in the brightest hearts.
- ROOT CAUSES: a pattern turned by a formula had corners, and wisps swapped on one shared beat stuttered; now the water itself carries them (`look/plankton_water.glsl` STEP_FLOW). The specks held some green and red and the film bleached them.
- FISH: since the plankton (PR 1005) `creature_school.gdshader` handed over 32 values, one more than an Apple chip takes; how much glow a fish wakes now rides in COLOR.a.
- Not checked: cost on the Mac (the haze is drawn at half size instead of a third), the fish repair on a real Mac.

## The five close fish: red gills behind the gill cover, a bright mouth, whole gill covers (30 Dec, close fish thread with the eating thread; Gary's card, 30 Dec 06:42 Bangkok, "Yes, all five")
- Gary: "Do we need gills or something cheap that looks like gills"; "Mouth cavity needs some love".
- What you will see: when the bluestripe snapper, bluefin trevally, sergeant major, moon wrasse or clownfish lifts its gill cover, red gills lie behind it one under another, and the cover's inside is pale in the fish's own tint. In a bite no black gap opens behind the cover and no grey patch tears in it. The snapper's open mouth is warm red instead of dark brown with a grey plate in it, and its blue stripe keeps its width; no pale patch flashes under its mouth corner when the mouth shuts. The sergeant major's back fin and tail are slate grey with a thin blue hem, as in life; the moon wrasse's back fin has no see-through slits.
- ROOT CAUSES mended in the shared maker: (1) the gills were 12 texels of blurred red and wore the shade of a shut cover; they have two strips of the near lining map of their own now (`blender/interior.py` near_gills, no new points); (2) cover, body and the pocket between them took their steps from different points of the coarse body and tore apart (`mouth_system.py` under); (3) the pocket's wall was kept under the form, not under the skin that has gone in beneath the cover, and stood out of it as a red strip (`cage/near.py` _beneath); (4) the skin gave way all the way up to the eye, so the stripe there grew twice as wide in a bite (`mouth_system.py` _bone, eating thread); (5) the sinking throat began in one step at the first row of skin under the lips, and that row was drawn out ten times its length: a flat pale patch under the snapper's mouth corner while the mouth shut, in the game since PR 1006 (`mouth_system.py` BAG_EDGE).
- Shader (`creature_school.gdshader`): gills are told by their half of the map, not by their hue. The mouth's own red had been taken for blood and lay in a tenth of its light. A wall deep in the throat no longer mirrors the bright water.
- `tools/fish_close.gd`: a running studio takes a changed shader text into every fitted program.
- A blind critic picked the new version for five of five (two narrowly) and its notes were worked in after that.
- Packs: snapper r25, trevally r24, sergeant major r14, moon wrasse r13, clownfish r20, all _gills_dec30; they take the place of the _roots_dec29 packs.
- Still rough: a thin dark line at the top of the moon wrasse's gill and the bottom of the clownfish's in a bite; a small pale gloss deep in the snapper's mouth; the throat ends in a plain pink wall; the sergeant major's mouth corner is puffy. Not checked: speed on the Mac (test_place_speed needs 17 GB, not run either). test_school's M2 (lagoon_baitfish) fails with and without this change.

## The wear on the ship, Atlas and her pack in a quarter of the memory (30 Dec, speed thread)
- What you will see: nothing. WHY: Gary asked why there is a 400 MB line: it is our own warning for large uncompressed pictures; they had grown to 430 MB, now 371 (test_place_speed PS7).
- `Kept.shell` loads a painted shell's two pictures and packs its marks (paint rubbed through, silt, stains: .2 of 255 off in the mean; the ship drawn both ways .02 apart). Its relief stays whole (1.8 off, rough at seams), and so do the fish's colours. AO_PACK=0 = nothing packed.

## Corals, rock and sand without Godot's own light by day (29 Dec, speed thread)
- What you will see: nothing, and that is the point: the same picture for less work.
- WHY: Godot's lit program asks for lamps, decals, probes and its own shadow maps at every pixel, before a line of ours. By day the garden has one sun, whose shade we keep ourselves, and one even light. So corals, rock and sand wear their own text "unshaded" and the sum of the light is made there (`look/own_light.gd`, `adapters/godot/own_light_place.gd`). By the M1 weights, steps a pixel: corals about 5,700 to 2,600, rock 8,200 to 4,200, near sand 15,700 to 10,900, far sand 10,000 to 6,000. Not timed on the Mac.
- The moment a lamp that can be seen reaches them, or the kept shade stops, they wear Godot's program again; both are built while the place loads.
- FOUND ON THE WAY: the ship's two cabin lamps were on by day with no light in them, and were asked at every pixel near them; now they are off.
- Godot turns the normal to length one and lays the relief picture on only after fragment(); a program that sums its own light must do both itself first. What light() adds is in the picture's units already: the sun is brought into them before, never the sum after (the water's soft light in deep gaps went missing by it, and the test, at exposure 1, could not see it; it runs at .25 now). The sea's mirror and the floor map draw at exposure 1: our light asks which camera it is (`own_x`), or the corals' reflections go dark (OL3).
- Off: AO_OWN_LIGHT=0. Tests: test_own_light.gd OL0 to OL3, test_place_speed.gd PS19. Pair of the whole garden: tools/coral_knobs/garden.gd --pair-light.

## Sunlight back in the distance (29 Dec, coral trees thread)
- What you will see: trees, rocks and sand more than about 30 m away get their sun again where they stood in full shade since this morning's new sun shadows. A small change: 1 to 2 % of the picture at the coral trees, all of it far off.
- WHY: the shadow pictures made while a place loads were never drawn, but counted as ready. Now one counts only once it is drawn. Two smaller faults of the same system are mended with it. Details in engine/godot/CHANGELOG.md.

## The five close fish: side fins that grow out of the body (29 Dec, close fish thread; in the game on Gary's card, 15:07 Bangkok, "All five")
- What you will see: on the bluestripe snapper, bluefin trevally, sergeant major, moon wrasse and clownfish the flank's small scales run onto the side fin, its rays begin one by one, and the fin lays a soft shade on the body under it. Before, every root was one blurred patch with a pale torn rim. The clownfish's white band is solid over its back fin, and the dotted dark line under that fin is gone.
- WHY it looked stuck on (every blind critic since 25 Dec): the foot wore one blurred colour; only the flank had the fold's shade, the foot beside it stayed lit; the light on the foot turned by its own height and not by the line where it leaves the skin; and nothing lay under the blade. All four are cured in the shared maker (`cage/near_fins.py`, `cage/fin_foot.py`), driven by the records: `paint.fins.pectoral.foot` {over, bands}, `root`, mark word `dense` (maker's README, "root of a side fin"). Other fish get it with their next pack.
- Shader: each fish's own small shift of its marks dies away toward the back and belly line (`WHO_FREE`), or skin and fin do not meet there.
- Packs: snapper r24, trevally r23, sergeant major r13, moon wrasse r12, clownfish r19 (all _dec29); with the linked mouths of PR 1006 on them; they take the place of r23_mouth, r22_mouth, r12_mouth, r11_mouth, r18_mouth.
- The build stopped for a fish without a sliding upper jaw since the linked mouths went in (only the proof record has none): `mouth_system.fits` now says what the chain needs.
- Still rough: a small torn grey patch at the lower front end of the snapper's gill cover when the mouth is wide open (also in the packs before these, since the linked mouths); the tip of the sergeant major's belly fin, the snapper's lower blue stripe at the widest gape and the hard pale edge inside its upper lip. Not checked: speed on the Mac (same points and maps as before, so no change is expected), and test_place_speed, which needs more memory than the cloud machine has.

## One linked mouth: the five close fish bite and breathe with the whole head (29 Dec, eating thread; Gary's card 20:09 Bangkok "Yes, put them in")
- Gary: "Have you checked how real fish mouth works/feeds? ... Needs a complete robust and coherent system connecting every relevant body part"; "So we need to give breath/life too?" "Do".
- What you will see: snapper, bluefin trevally, sergeant major, moon wrasse and clownfish drop the jaw, push the lips out into a round opening, fill the throat, and let the water out at the gills last.
- HOW: one command (the jaw); every other part follows the part that pulls it, with lags measured on a filmed red snapper (Case et al. 2008; cheeks and covers are estimates). creatures/maker mouth_system.py poses the head and bakes its whole range as eight shapes on the close level of each fish; fish/head_motion.gd runs the chain; creature_school.gdshader adds the shapes up. A pack without shapes moves as before. A full build writes them by itself (that call has not run in a full build yet).
- ROOT CAUSES mended: the lips swelled through each other; a step to the side was not a share of the row's width; points of the finished file could go with the OTHER lip (slits, loose sheets, a boxy cheek): a point now goes with the skin it hangs on (_twins).
- In a breath the parts come back as quickly as they went (LINK_BREATH), so each species keeps its pace and rest.
- Tests: creatures/maker/tests/test_mouth_system.py (six fish), test_school S46 S54, test_eats B1. Blind judge on strips: new picked for 5 of 5 (two narrowly), 32 v 23.
- Packs: lutjanus r23_mouth, caranx r22_mouth, abudefduf r12_mouth, thalassoma r11_mouth, amphiprion r18_mouth (_dec29). Same species records as before.
- Still rough: the snapper's inner upper lip shows as a hard pale edge, its blue stripe stretches; the moon wrasse is only a little better; small folds deep in the gullet. Not timed on the Mac.
## A clean cockpit and new lamps on the small ship (29 Dec, ship's cabin and lamps thread)
- Gary: "Cockpit artifacts and stitching could use cleaning. Ship flashlight can use an upgrade . Now they are flat circles."
- What you will see: the lamps are deep: behind a domed glass seven bright cups pressed in facets, each with its own small light at the bottom, held by a broad dark ring. The light they throw is the one Gary approved, unchanged. The yellow thread runs clean round both displays and along the base and ends where the hides are sewn together; no thread over the displays' backs, no dark creases there. No dotted dark line round the glass ball, no white flake on the roof.
- CAUSES, each mended where it came from: the base's seam was a circle seen from above that climbed whatever looked up (now the builder writes into each point how far it is from the join, `cabin.py root_of`); the displays' seam lay over a round edge and followed a brow bent like an S (`HEM`, `browed`); long thin triangles in the padded hide (`thin.py even`); a leftover scrap of skin (`thin.py crumbs`); the dots were the dark arch, bent outward behind the glass and cut off at its very edge (`look/ship_lens.gdshaderinc`), and a ball of 84 flat sides (now a true ball, `look/ship_ball.gdshader`).
- `look/ship_lamp.gdshader` follows each line of sight into the lamp; no triangles for it. Near model 106,655 triangles, before 107,673. Models: `assets/vessel/r35/`.

## The big cliff, grown as one rock and then broken (29 Dec, rock thread; Gary's card 15:38 Bangkok "Yes, put it in")
- Gary, 28 Dec: "Can we make them at least 75 across the board. Any root fixes?"; "The terrain should be a character of is own. Take your breath away. Visual storytelling".
- What you will see: on her way out of the calm garden the big cliff is one great leaning rock with layers running right through it, a cracked roof, a long back that lies in the sand and an opening she can look through. Fallen blocks lie at its side. The low rock in front of it is gone, so its outline stands free.
- HOW: tools/rock_cast/event_grow.py 0.2.0 grows and breaks it (record cuts/cliff_event.json). ROOT CAUSE found: its cracks were cut inside the stone and sealed under the skin, so big blocks looked like dough; now they open the surface. New record keys splits (deep tall cracks) and lobe.
- Coat "bluff"; sand way_cliff/way_cliff_sand; store rocks_cliff_r1. Supersedes v8_head_isle_p8, v8_head_isle_r3 and way_worn_sand on this way (still in the store).
- Marks on the asset list's scale (unlabelled, among unchanged assets): the version before this one 61 and 59, the old cliff 51 and 41. This one mends the three faults named there and has no marks yet. Not timed on the Mac.

## The ship wakes up when she sits down (29 Dec, ships thread; in the game on Gary's card, 15:37 Bangkok, "Yes, put it in")
- Gary: "Start up sounds. Engines. Displays. Start up animation for displays too."
- What you will see: she sits down, a relay clicks, the left engine lifts and turns, then the right one; each display strikes a thin line of light that opens; the map spreads from the ship's arrow, the small ship on the right draws itself and the sea runs outward round it; the boost fills in three steps, the four signs beside the keys light one after the other. About 3 seconds. When she gets up the displays fall into a line and go dark, half a second later the engines sink.
- She never waits for it: the lever works from the first moment and starts both engines at once. Back within 30 seconds everything is still warm: 1.2 seconds.
- An empty ship's screws now stand still. When it comes to her by itself, both run.
- HOW: one clock without any engine code, core/m09_vessel/ship_start.gd; engines, displays, signs and their sound all read it (wake_t, wake_all, wake_did on vessel_rig.gd). The line of light is look/display_glass.gdshaderinc tube_strike. The sound comes right after, with the sound thread's branch.
- Tests: test_ship_start.gd SW1 to SW7 (faults order, deaf, long, hums, hard), test_sub_play.gd (she sits: it woke in order; fault asleep). Tool: ship_look.gd LEAVE, WARM, view dash.
- Still rough: the band of light as a display opens is a bit pale and flat. Known, not mended: from outside, at a flat angle, the small ship of the right display shows beside its case. Not timed on the Mac, not seen in the coral garden, the 1.2 second version not looked at.

## Stars seen from under water (29 Dec, sky thread; Gary's card 14:32 Bangkok "Yes, put them in")
- Gary: "Can the stars /sky be seen from underwater looking up"; on the first version (white, pointed): "Are the stars too white/bright? Looks like they are underwater".
- What you will see: on both nights, looking up from under water, the stars stand in the round window of sky, tremble with the waves, take the water's blue and go out where a wave turns dark. The deeper she is, the fewer and softer. By day nothing changes.
- HOW: look/star_below.gdshader draws the 2,700 brightest stars where the moving waves bend their light, and MULTIPLIES the light of the waves' underside instead of adding its own: a star then has the water's colour and never floats in front (the first version added white light on top). Shared body: look/star_field.gdshaderinc.
- PHOTOS (Gary: "Any photo references we could use"): no true photo of stars through moving water was found, those that look like it are joined from several. S. Miller's jellyfish under the sun shows what waves do to one bright point: they break it into a loose handful. So the 55 brightest stars get three shards each, which light up as a wave gathers their light.
- A sky mood that names its cover now decides it: before, a rough sea closed the clouds over every mood (WorldRoot.effective_overcast). The grey storm names a full cover and stays as it was.
- Tests: test_star_field.gd SF5 (each star of the whale where still water bends it, none white, none outside the window, none by day). Tools: sky_lab.gd CAMS=up,up_deep; night_look.gd EYE=-3.
- Still rough: in the darkest part of the sky the small stars are very faint. Not timed on the Mac.

## Two nights: one world of haze, stars that twinkle one by one, a Milky Way with one leading half (29 Dec, sky thread; Gary's card 13:53 Bangkok "Yes, put both in")
- Gary: "Also night sky! Stars, constellations. Moons. Milky Way. Colors. Twinkles."; "no lines please. that looks so artificial."; round 2 "bit too bright", "instead of a radial blur we used a pointed star i believe", "the new milky way might be too noisy"; round 3 "looks better", and on the moonlit night "looks like a collage, instead of actual layers in the world", "atmosphere might be the missing piece/glue", stars: "can we add layers/complexity. colors. twinkle sequence. twinkle shapes", "check the cloud reflection on the water near the horizon. looks to perfect. like a mirror."
- What you will see: a second night without moons (`star_night`): a soft Milky Way rises from the sea, its left half leads, dark lanes run through it, and it fades before the corner. Moonlit night (`moon_night`): haze stands between the banks of cloud, thin veils drift past the cool moon, the warm moon is half hidden behind a far bank, the far sea melts into mist.
- Stars: one list of 60,000 (tools/sky/grow_stars.py 0.2.0, assets/sky/stars.bin.gz) in four layers by light, with groups and empty places and a few leaders. Pointed, the Unreal night's star (sun_v184.py M_Stars). Bright ones run a sequence: calm, quick flicker, a flash with points and split colours, calm; pockets of air that travel with the wind set it off, as in life. Three shapes of flash. Seven sea animals are told by their stars alone. A falling star about once a minute.
- Milky Way: grown (tools/sky/grow_milky_way.py 0.4.0). A soft copy in the sky's own map, so sea, clouds and horizon read it.
- CALM SEA, EVERY MOOD: ripples tilt the mirror, so a cloud on the water is drawn out into upright streaks (`sky_clouds_rough`, look/sky_map.gdshaderinc; read by sea_top.gdshader). Before, the far sea showed each cloud as sharp as a mirror. The storm keeps its own way. A mood may have mist over the sea ("air": "mist_m"), the same sum in sea_top.gdshader and in the finish (agx_post.glsl).
- FAULT MENDED, EVERY PLACE: with the eye less than about two metres over the sea all stars were gone. The view under water (underwater_view.gdshader) painted the sky back over the picture where nothing was under water; it now leaves those pixels alone.
- Glowing air: up to three layers a mood ("stars": "glow"). The night's own light is counted into the clock's (SkyMap.night_light), before this a night without moons left the sea black. A mood may stand on its own night and tilt the moons' ways ("day", "tilt").
- Two more faults mended: while the sky passes over her, a night with layers of glowing air ran into a day without them with script errors (SkyPass.blend, test_sky_pass.gd SP4). And a mood's clouds drifted another way than its waves, by twice the wind's angle: both now count it from x toward -z (SkyMap._wind).
- Weight on the M1 stand-in, the sea from above: without a mood 5,604 instructions as before; with one 7,409 (was 6,710), 49 texture reads (40), no spills. Not timed on the Mac.
- Tests: test_star_field.gd (new), test_sky_map.gd SK7, test_horizon_row.gd HR4 (stars with the eye half a metre up). Tools: tools/sky/night_look.gd (a night in half a minute, no sea), sky_lab.gd FIGURE=her|ship, weigh.sh NUMBERS (weigh with a mood on).
- Supersedes the stars drawn inside the sky's program wherever a mood is on; without a mood the sky is as before. The warm moon lays no path on the sea yet.

## The moss on the way to the Canyons lies on its rock and runs out into it (29 Dec, small sea life thread; Gary, 14:18 Bangkok: "Better blending and then move on when stable")
- What you will see: at both big rocks on the way the moss no longer ends in a cut edge. A thin film of it, painted in the stone itself, runs out from under the raised moss and thins out over a hand or two. At the second rock it also lies on the stone again: since that rock was worn down (PR 986) it hung off it by up to half a metre.
- HOW, for every rock with raised moss: `tools/reef/kit/moss.py` 0.2.0 grows the moss and writes one small grey map a rock beside it; the stone's row names it ("film": map, paint, deep) and `look/rock_surface.gdshader` MOSS draws it, the program the cave's moss has. Run it again when a rock or its sand changes. AO_CAVE_MOSS=0 = without the film.
- Also: moss.py read the way's sand with two axes swapped, and always the old piece. It now reads whichever sand the scene lays there. Store moss_v286.tar supersedes moss_v284.tar.
- Still rough: the film is a little greyer than the moss. Not timed on the Mac.

## The nightly runs the quit and coral-blink checks (29 Dec, tests thread)
- tests/nightly.sh adds suites quit_clean (tests/run_quit_clean.sh: closes three times out of three, hangs with the cure off) and reef_blink (tests/test_reef_blink.gd), both from the speed thread's PR 994.

## Old, worn stone on her way out of the calm garden (29 Dec, rock thread; in the game on Gary's card, 12:01 Bangkok, "Yes, put it in")
- What you will see: a new big cliff with deep ledges and a dark hollow under its brow, a new low rock, the two sides of the gate and the large blocks in the same layered stone, round boulders sunk in the sand, and broken stones worn round. The first tall rock stays as it was, in its own colour, as the landmark.
- WHY it looked like melted clay: the layers were only painted on. They are cut into the shape now (`tools/rock_cast/bed_cut.py`), and the colour follows the form (`stone_skin.py`, key `form`).
- Pale scraps at the feet of rocks: sand lying on stone took another place's colour. A part's file may name its own now (`stone_sand`, scene_place.gd).
- One sand for the whole way: `way_worn_sand` takes the place of way_out_sand, way_rubble_sand and way_arch_sand there. `reseat.py` lays small stones onto new sand, `boulder_seat.py` sets big ones apart and a third to a half sunk.
- Still rough: blind judges gave the round before this one 58 and 62 for the cliff and 65 for the gate (the old rocks had 39 to 49), so it is not at 75 yet. Speed on the Mac is not measured.

## The coral trees' roots and their rock, mended from the leaning trees' side (29 Dec, coral trees thread; in the game on Gary's card, 12:59 Bangkok, "Yes, put it in")
- What you will see: the loose pale flakes on the wall under the two leaning trees are gone, and so is the pale ribbon along the big root in front. Everything else looks as before.
- WHY: two faults in the blend of 29 Dec 03:40, seen only from that side. The crust judged by every small bump of the stone, and its coat of fine hairs turned white beside a steep root.
- HOW: `tools/rock_cast/README.md` "What GROWS on a rock"; store coral_trees_crust_r2 supersedes coral_trees_crust_r1. Pictures: look/coral_trees_blend_dec28/ 6 and 7.
- Still rough: at night the crust is a little greyer than its root. Not timed on the Mac.

## Her face and hands get living skin (29 Dec, face paint thread; in the game on Gary's card, 12:54 Bangkok, "Yes, put it in")
- What you will see: rosy cheeks, lips coloured out to their corners, brown brows instead of black ones, round freckles, no white wax streak on her nose, soft pink over her knuckles. Her shape is untouched.
- WHY SHE LOOKED LIKE WAX: forehead, cheeks and chin were nearly one colour; her lip paint was a third narrower than her sculpted lips, so her mouth ended in two dark slits; the artist's freckles were smeared sideways and the same left and right; her brows were drawn black because the mesh called them "shut in".
- HOW: `tools/girl_light/skin_touch.py` lays blood and sun on her before the coat, `suit_fine/shut_in.py` sets her brows and the rim of her lower lip right in girl.glb (README "Her finish"). girl_model.gd: light turns rosier into shade (`turn_k` .35 skin, .4 hands). Store light_r25.
- Two judges who did not know which was new, before the last corrections, today to new: face 59 to 67, hands 62 to 67, from two metres 64 to 70.
- Supersedes the skin and hand coat sheets of light_r14, r15, r19 and girl.glb of light_r23. AO_GIRL_FINISH=0 = without her finish, as before.
- Still rough: very close her brows look like one solid piece. Not looked at in the calm garden itself or on the Mac.

## A stone wave leans over the calm garden: its landmark, with a way through (29 Dec, garden picture thread; in the game on Gary's card, 10:17 Bangkok, "Put the finished stone wave in the calm garden?": "Yes, all of it"; on the draft, 28 Dec: "Yes, finish it and show me"; Gary: "the whole terrain might be too flat with too much open sand. that's why framing is hard.", "The terrain should be a character of is own. Take your breath away. Visual storytelling")
- What you will see: left of her way into the garden a rock of layered stone, 9 m high, rises out of the sand in one long slope and breaks forward like a wave. Under its lip an uneven opening leads through to a small group of red fans in the sun; she sees it on her way in. Its stone is bare, with a little moss low down; corals stand only low at its foot. Two blocks that fell off it lie half in the sand.
- At her start one more fallen block and a dune beside the straight edge, and a branching coral where the ochre plate was. Two teal bushes that stood in the way of the opening are gone. 5 new stones, about 80 corals, no new kind of coral.
- WHY: the garden was mounds among mounds, all of one height. What makes a landmark is a gesture seen from afar as a flat dark outline, with its foot free.
- HOW: `tools/rock_cast/README.md` "The stone wave"; pieces `v8_head_stone_wave`, `v8_head_wave_piece`, store `rocks_wave_r1` (with the garden's sand laid anew round them). `engine/godot/CHANGELOG.md`: only stones that touch get a skin of their own.
- Checked: she swims through the opening slowly and in a rush without a bump; 2,212 corals, all on rock; a step of the garden takes 1.65 ms, 1.63 without the wave, side by side; its fullest picture takes 43.6 of a Mac's 64 KB (limit 48; the wave is .2 of it). Three blind judges prefer it to the garden before, 8.5 to 9 of 10 sure
- Still open: its shaded side is flat and dark, and the line of its foot in the sand is clean. Not looked at or timed on the Mac.

## New eyes for the crabs and shrimps (29 Dec, crabs and shrimps thread; in the game on Gary's card, 12:15 Bangkok, "Yes, put them in")
- What you will see: on the banded, red cleaner and clear shrimp each eye sits in a rim of its own shell that reaches farther over the top and lays its shade on it. The banded shrimp's eyes are larger and golden, the red cleaner's and the clear shrimp's a clear amber. A pupil stands out in each, with a white light in it. On the boxer crab only the light in the eye is new.
- WHY: three blind judges out of three called the eyes before "glued beads", and the light in them a flat blue disc.
- The rim is the edge of the shell, not a lid: it never moves on the eye.

## The ship's lamps have a fat, stubby switch (29 Dec, ships thread; in the game on Gary's card, 12:08 Bangkok, "Yes, put it in"; Gary: "can make the level bigger/stumpier, cartoonish light switch")
- A round club she throws up and down, three times as thick as the slim lever it replaces, with a small light in its end that shows by day and at night.
- The distances between signs and controls stayed as they were.

## The triggerfish has its own mouth (29 Dec, fish maker thread; in the game on Gary's card, 11:09 Bangkok, "Yes, put it in")
- What you will see: its mouth is small and low on the snout, under a tall round upper lip, with ochre lips, as read off living fish. Before, the mouth was borrowed: too high, brown, and hardly a mouth from the front. The blue band over its snout has no crack any more.
- Its gill slit is a fine dark line in front of the side fin. Before, it stood open, with hard flat blue pieces inside, seen from straight aside.
- WHY: the maker lays the lower lip of a gill slit in under the cover, and asked the cover's first faces which way that is. This cover's edge is cut off square: those faces are a hair wide and turned to and fro, and sent the lip the other way. Both sides of the slit are asked now (`cage/near.py _gill_shut`, `tests/test_gill_shut.py`). Of the 17 fish in the game only this one had the fault.
- The face reader (`species_tracer/faces.py`) takes a mouth this small and steep.
- Pack: triggerfish r5 `_dec29`. Its record is in `creatures/maker/records`.
- Still rough: the folds over the lips look a little stepped from a hand's width away. The edge of its cheek plate can't be seen on a living fish, so none is drawn.

## The ship's cabin: controls one cannot mix up, a brow over each display, glass one believes (29 Dec, ships thread; in the game on Gary's card, 11:31 Bangkok, "Yes, put it in"; Gary: "The buttons can be of a different shape no need to be all round", "Need better spacing especially for the right button, or unify the crescent moon and fish into one symbol", "CRT: just some slight yet tasteful screen optics effect. To sell the illusion")
- Four controls with four shapes and four motions: an ivory shield calls Atlas, a paddle throws the lamps on, a square plunger is the sonar, a slider starts the quiet watch.
- Their signs lie beside them, evenly spaced on both sides. Moon and fish are one sign. Amber is on, pale is off.
- A soft padded brow over each display keeps the light from above off the picture. It hides nothing of the picture from her seat.
- The screens look like glass: fine lines up close, a soft sheen, light that runs out softly at the edge. Nothing moves.

## She sleeps and wakes under another sky; the storm has its sea (29 Dec, sky thread; Gary's cards: "Fade, then wake", then "Fade, sky for big moments")
- What you will see: nothing yet by yourself, the story decides when she sleeps. Then the picture closes like eyes do, bright things last, and opens on the new hour. On a night the story makes special the sky passes over her instead: nine seconds of moon, stars, sunrise and clouds, and she wakes under the new sky.
- ONE CALL for both: `SleepFade.begin(game, "trade_day", hour, big)` (adapters/godot/sleep_fade.gd; the sky's way: sky_pass.gd). The clock only goes forward. From or to a place's plain sky, or without `big`, it is the fade.
- The light of a night and a day in nine seconds went in leaps of two to three stops; how far the eye is held back at each height of the sun is a measured table (`SkyPass.LOW`).
- FOR EVERY HOUR THAT CHANGES: the sand and reef mirrored in the sea's underside are drawn anew only every sixth picture; in between the old light stood under the new eye and flickered. They are carried to the light of now, as the mean of the floor already was (`water_floor_now`, `water_floor_soft_now`).
- A mood brings its own sea into the game; over water deeper than 60 m the storm brings the young storm sea of Beaufort 11 (`open_sea` in moods.json). A mood stands on the first game day's moons, whatever day the clock counts.
- Tests: test_sleep_fade, test_sky_pass (three cases). Film tool: tools/sky/sleep_film.gd. Not timed on the Mac: while the sky passes, the whole sky is drawn in every picture.

## Small things float in the waves without a blue gap (29 Dec, light thread; found by the bubbles thread)
- What you will see: a buoy in a trough sits in the water. Before, a blue gap stood under its dry side and a red ring below that. The same for her at the surface.
- WHY: the light was bent at the still level everywhere, also for what stood dry in a trough. Now what floats tells how high and how tilted the water stands round it.
- Not for long ships (over about 6 m in radius): waves bend within their length. They look as before.

## A new body for the clear shrimp that cleans the squirrelfish (29 Dec, crabs and shrimps thread; in the game on Gary's card, 10:14 Bangkok, "Yes, put it in")
- What you will see, calm garden, at the cleaning place: the same clear little shrimp, but it can be read at a step's distance. A fine bright line of light runs round its glass body. Inside glow an orange liver and golden eggs under the belly. Its eyes stand out on stalks, green gold with a dark pupil; its white arms are held out in front, ready to pick; its tail is peaked, with red and white dots; the roots of its long white feelers are banded red. About twice life size.
- It does what it did: waits, dances, climbs over the fish and picks. All cleaning tests pass with it.
- Supersedes the clear shrimp of 28 Dec (`shell/r3`). As heavy as that one (8,458 triangles against 8,348).
- Still rough: from the front one arm gets lost among the legs. Not timed on the Mac, not looked at by night.

## The curved horizon from high up (29 Dec, light thread)
- Gary 02:55Z: "Does the horizon curve slightly like in unreal era. Test from high altitude too". It does, by the same planet (200 km); from the water the bend is under a pixel, from 30 m it begins to show, from 300 m it is plain.
- What you will see: from a kilometre up no band any more where the drawn sea ended at 6 km, and a thin rim of haze along the curved edge. From the water all is as before.
- Picture: plans/look/moon_path_dec29/horizon_curve_by_height.jpg.

## The small ship's displays read at a glance; the left one is a map (29 Dec, ships thread; in the game on Gary's card, 09:59 Bangkok, "Yes, put it in"; Gary: "Hologram / displays : how to improve readability", "Good to have the older world map / minimap too in the left display, as the primary feed. / Switch to atlas feed only when something important catches her eye.", "Minimap tracks positions of other ships and companion.")
- LEFT: a map of the sea round the ship. Ahead is up, the ship stands low in it. Blue = she goes over it, amber = it stands as high as the ship, dark = nobody has been there yet; it fills in as she travels. Atlas has the same sign as on his key, other ships are small ships turned the way they look, the way out is an arch that waits at the edge with its distance. No route line, no words, no fish.
- Atlas's camera takes the map's place only when it matters: a species he does not know, something that happens now, what lies behind while the ship backs up. It opens from the place where he is on the map and goes back there. Its water is deep blue instead of black, the animal he looks at glows with a ring round it, and he looks closer: a small fish at 6 m fills a fifth of the picture.
- RIGHT: the ship among the rocks, a third larger and more than twice as bright; the ground is a full blue ground, no longer thin lines. Warm means one thing there: too near. A shield of light stands between ship and rock, closer, taller and redder the nearer it is. The depth is written large under a drawn wave.
- Supersedes the left display that was dark until Atlas looked at something, and the flat warning line of 28 Dec.

## Ten fish with eyes as lopsided as in life (29 Dec, fish maker thread; in the game on Gary's card, 09:22 Bangkok, "Yes, all ten"; Gary: "Yes other fish can get more lopsided eyes")
- What you will see (Moorish idol, surgeonfish, triggerfish, hawkfish, batfish, butterflyfish, silver sweeper, flashlight fish, foxface, squirrelfish): pupils and eye openings have the full outline measured on living fish. Clearest on the triggerfish, whose pupil is an egg with its point to the snout; gentle on hawkfish, batfish and butterflyfish. Their nostrils are clean round holes.
- From far away their eyes stand the right way up, and the small ones carry a sharper map.
- The Moorish idol's white lines over its eyes are redrawn as on fish seen head-on; the silver sweeper's mouth is cleaner from the front.
- Packs: idol r3, surgeonfish r4, triggerfish r4, hawkfish r3, batfish r2, butterflyfish r2, sweeper r3, flashlight fish r3, foxface r3, squirrelfish r5, all `_dec29`. Their records are in `creatures/maker/records`.
- Still rough: the tip of the idol's brow spike is angular; small spiny front fins are ragged close up.

## No torn white fringe round a fish's nostrils (29 Dec, fish maker thread)
- What you will see, from a hand's width away: a nostril is a round hole with a soft wet rim. Before, a ragged white star lay round it on every close fish. It comes with each fish's next pack; fish in the game look as before until then.
- WHY: the wet film draws a clean bright line where the skin turns tightly, and the game judged that triangle by triangle. Round a nostril the triangles are small and uneven, so one mirrored the light and the next did not. The maker reads it over the skin itself now (`cage/near.py film_tight`, near level COLOR_0 alpha; shader `film_tight`). Test: `tests/test_film_tight.py`.
- `tools/fish_close.gd` has a view `nose`.

## One path of moonlight on the sea, and no fine line at the horizon (29 Dec, light thread)
- What you will see: on a moonlit night one path of light runs from under the moon to you. Before, the glints lay as a wide round patch. Gary's card 29 Dec 02:19Z: "Yes, put it in".
- Gary 02:19Z: "There is a very fine hairline at the horizon do you see it". Gone at night, at dusk and at midday.
- WHY: the light lay round the mirrored ray, not on the slopes that really show the moon. The line: the sea curves away, and dark far water was painted into the gap under the true level; under it a pale row, which the finish took for sea and the sea took for sky.
- Pictures: plans/look/moon_path_dec29/.

## Her brows follow her eyes, a beat behind (29 Dec, girl's look thread; Gary: "Brows: should slightly trail behind where the pupils are going?")
- What you will see, close to her: she looks up and her brows rise 5 mm after her eyes, about a tenth of a second behind, and sink back by a third while she goes on looking up; down they give way a little; aside both lean that way. The brow on the side she looks to leads: it goes first and higher, most of all into a top corner (Gary: "the leading brow should be lifter slightly higher yea?"; on the film: "Yes, but stronger").
- WHY it was not there: her brows knew only her mood and her blinks, and her body had no shape for a brow that rides up as a whole: the two it had are for moods, and along one brow they move it by 2 to 7 mm. Three new shapes, made from her own skin so that it slides over the skull and the hairs go with it: `tools/girl_light/suit_fine/brows.py`, light_r22.tar.
- Her ears stay as they are: the headphones cover them.
- `core/m04_body/brow_trail.gd`, switch AO_BROWS=0, new `tests/test_brow_trail.gd`.

## No black specks beside the eyes of the boxfish and the cowfish (29 Dec, boxfish thread)
- What you will see: at an arm's length the front of their eyes is clean. Before, a broken black line stood on the cheek beside it.
- WHY: the maker paints a dark shade on the clear shell over an eye, where the skin's edge lies under it. Under a brow the orbit's own skin lies over that edge, so the shade was out of sight but for a scrap at the front, and these eyes look 30 to 34 degrees forward: from the side the scrap slid onto the cheek. An eye under a brow has no such shade now (`eye_look/maps.cornea_maps`; check EY5 with a planted fault; test_eye_outline). Every other fish keeps its own.
- Packs: assets/creatures/{ostracion_cubicus_nemo,lactoria_cornuta_nemo}/r2_dec29, in place of r1_dec29: the same bodies point for point.
- Their two records lie in creatures/maker/records now, so anybody can make them again.

## A shell's own words in the fish maker: a belly with plates, a gill cover that hardly swings (29 Dec, boxfish thread)
- What you will see: a thin pale line down the middle of both bellies is gone. The words are the yellow boxfish's and the longhorn cowfish's; they are in the game since #946 (Gary, 29 Dec, on the film: "Yes, both").
- WHY: the cowfish tips on its nose to feed and shows its belly for seconds, and that was one flat orange. Six real bellies: gold, amber down the middle, the same bony plates as the flank's with amber seams, fine pale warts.
- New words in a fish's record, off unless said: `plates.zone.h` (plates between two heights, the flank's own run on), `jaw.linkage.cover` (how far the gill covers swing: 4 degrees on a shell, 23 as before on every other fish). `tools/fish_close.gd` has a view from below, `keel`.
- EVERY SMALL FISH from its next pack on: its map for far away holds as many texels as it is drawn with. WHY: the map was sized by a number for big fish (512 texels a metre), so a 9 cm clownfish had 46 texels for up to 120 pixels, and a 3 cm boxfish would have had 18 (`ao_style.DRAWN_FAR`, tied to `school_node.gd lod_px`). A fish over 23 cm is as before.
- A fish with a brow keeps its eye from far away: the dark lid that closes the eye socket in the far copies hung on the socket's edge, which stands proud under a brow, and lay over half of the flat eye (`far_lod.closed_body`; check FL2 reads `socket_lid` and `eye_upright` now). Without it every boxfish under 120 pixels had a red pupil.
- EVERY FISH from its next pack on: its eye stands the right way up from far away (`export_glb.lathe`). Until now the flat eye of the far copies stood on its head, and on one side back to front; on round eyes nobody saw it, with the lopsided pupils the highlight lay at the bottom.
- A fish that does not say how long it is (`size.SL_mm`) is not built any more. Until now the maker quietly took the outline's own units for millimetres, and both of these stood in the files as 16 cm (`build.py`; asked for by the fish maker thread).
- Tests: test_plates (belly), test_shell_reach, test_maker (the far map).

## Her eyes read what they look at, and her pupils breathe (29 Dec, girl's look thread; Gary: "Add micro movements to eyeballs like real ones do")
- What you will see, close to her: her eyes no longer stand on one spot. They hop between a few spots of what she looks at, two to four quick hops and then a longer look, often back to the middle, about 95 a minute. A long glance lands a touch short and puts itself right. Her pupils breathe a little and open when something new catches her. Hard at work she looks where she goes.
- Looking aside, her eyes' small hops were pressed flat with the glance at the end of the eye's way: they are kept apart from it now (`eye_hop` in `adapters/godot/girl_model.gd`, L6 in `tests/test_girl_lids.gd`), and the last two degrees before the corner are theirs.
- WHY it was not there: she had tiny jumps of a third of a degree, a tenth of a millimetre on her eye: true to life, but nobody can see them. Of the jumps people make in everyday life a third are under 2 degrees and most of the others under 15. Viewers call eyes that jump at random jittery and eyes that jump with a purpose friendly, so hers go by the spots of a thing, not by dice alone (sources in `core/m04_body/eye_life.gd`).
- Switch: AO_EYE_LIFE=0. New `tests/test_eye_life.gd`; J40 in `tests/test_body_stress.gd` allows the reading. Film: `CAM=headeyes` in `tools/girl_film.gd`.

## The yellow boxfish and the longhorn cowfish learn to swim (29 Dec, fish movement thread; Gary on the film: "Yes, both"; a place on the reef for each comes next)
- What you will see: a little yellow box that whirrs, spins on the spot, pecks and backs out; a horned box that hangs over the sand, blows it away in puffs and rocks back with each, then kicks off three times and glides. Nothing of their shells ever bends. Their back and belly fins whirr twice as fast as in the film (Gary: "The dorsals might need to flap faster").
- For every fish: one that eats stays over its food in a current; one that backs up stops before the rock behind it; the skin of a stiff fish moves with its fins again; every bite of a quick eater lifts its puff of sand, small mouths too.
- More: `engine/godot/CHANGELOG.md`, `engine/godot/fish/GAIT.md`.

## No white flash when the hour jumps (29 Dec, film light thread; found by the ships thread)
- What you will see: when the story or her sleep moves the clock from day to dusk while she is under water, the picture goes straight to dusk. Before, five to seven pictures were plain white.
- For everyone who draws pictures: a tool with a camera of its own had two layers of water in the picture, and the outdated one won now and then (the First Cave stood white at blue hour). A world has one layer now. A white cave in an older picture was this, not the game. Details: `engine/godot/CHANGELOG.md`.

## The five close fish have mouths, teeth and see-through fins (29 Dec, close fish thread; in the game on Gary's card, 29 Dec 08:06 Bangkok, "All five"; Gary: "move on to the next big weakest thing: mouth /throat area", "Make sure mouth doesn’t regress. Teeth may need some more love.", "Fish fins. They should be somewhat see through yes, for some species")
- What you will see (bluestripe snapper, bluefin trevally, sergeant major, moon wrasse, clownfish): lips that close softly on each other, with a pad and a crease at the corner; open, the lip's skin runs on inside and goes over into red gum, each fish's own teeth stand in the gum, there is a tongue, and behind it the throat falls dark. The gill cover ends in a soft edge. Where a living one's fins are clear, the reef shows through them.
- TEETH, each fish its own, after fish guides and living photos (sources in each record, `teeth._origin_28dec`): snapper small uneven cones and a small pair of fangs above; trevally strong cones set apart; moon wrasse two stout front fangs in each jaw; sergeant major one closed row of flat teeth, about half of them notched; clownfish one row of small cones. All a little rounder and shorter than life, for a friendly face.
- Each of the five wears its own iris, and its pupil and the opening round the eye are as lopsided as they were measured on living ones (Gary: "The iris can be even more lopsided. Disregard my note about keeping finding Nemo look", "Yes other fish can get more lopsided eyes"; `HAND` 1.0 in `eye_look/outline.py`).
- IN THE GAME: `creature_school.gdshader` lights a mouth from its opening (MOUTH_FORM, MOUTH_WET), the inside of a lip goes over into the mouth's own colour (`lip_rose`, COLOR.r) and the shut lips' shade goes as they part (COLOR.g). A close fish's clear fins lie over the finished picture in two materials more (`fin_through`, `creature_school_mesh.through_material`), so what shows through is what is really behind, coloured by the fin's own pigment; whoever sets a value on a fish's materials asks `Mesher.materials(mesh)`. `sea_fresh` tells the water by its height, no longer by what lies in the picture's depth.
- Checked: blind, the new mouth was picked in 20 of 20 pairs (54 against 32; Nestaeric's, our bar, 76). Still rough: the upper jaw's plate has no free rear end with a fold above it, the tongue has no clear tip, the trevally looks thin from straight ahead. Not timed on the Mac.
- Tests: `tests/test_fins_through.gd` (new, nightly).
- Packs: lutjanus_kasmira_nemo r23_dec29, caranx_melampygus_nemo r22_dec29, abudefduf_vaigiensis_nemo r12_dec29, thalassoma_lunare_nemo r11_dec29, amphiprion_ocellaris_nemo r18_dec29; they supersede r22, r21, r11, r10 and r17 of 28 Dec. Their records lie in `creatures/maker/records`.
- EVERY fish with clear fins: the coat of the flank is no longer painted into the back, belly and tail fins from a few metres away; only a side fin has a flank behind it.

## A banded coral shrimp lives at the leaning trees (29 Dec, crab and shrimp thread; Gary's card, 07:48 Bangkok: "Yes, at the two leaning trees")
- What you will see: on the sunlit rock at the foot of the second leaning tree, 2 m from the harlequin pair, a new shrimp with its arms raised like a boxer's, dark red bands with rows of thorns, a milky body with a white saddle glowing inside, a white blaze between the eyes, blue under the belly, snow white feelers. About twice life size.
- Hairs and feelers of every crab and shrimp are drawn a little firmer far off and no longer break into dots seen edge on.

## Her pupils stay whole when she glances aside or down (29 Dec, girl's look thread; found by the check up close that the girl's body thread asked for)
- What you will see: when she glances far to the side (over her shoulder, at her hand) both pupils stay whole and she looks curious; before, half a pupil went behind the corner of the eye by her nose, or under her lid as she looked down, and the look turned sly for up to a second.
- WHY: the rig lets an eye turn 35 degrees, as a person's does, but her iris is drawn wide, and the corner of her eye stands at 31. It was rare until the new rest gave her eyes real things to look at. Now they follow exactly up to 6 degrees and near 13; her head goes the rest (`adapters/godot/girl_model.gd` EYE_SIDE, like EYE_UP_SHARE for looking up). Looking down, her lids follow half of the way (LID_DOWN; a person's 0.85 laid them over half the pupil). `AO_GIRL_EYE_SIDE=0` = before, both.
- Test: `tests/test_girl_lids.gd` L4, L5. The nightly run now also has her blink, lids, lips and sleeves with their planted faults (`tests/run_all.sh`).

## Atlas scans a new species (29 Dec, calm garden and robots threads; in the game on Gary's yes, 07:51 Bangkok; Atlas's ears on his yes, 07:33)
- What you will see: the first time she films a new species well, Atlas darts over, scans it with amber light in three moves, rolls for joy, and the rays from his eye build a fish of light beside her head. Her view leans in by itself and lets go when you steer. The snapper turns its side and holds still for it. Everywhere else Atlas's ears and body move with the water, never quite still.
- Not timed on the Mac yet. Animals over 1.6 m keep the line of text. More: `engine/godot/CHANGELOG.md`.

## The ship wears the orange of her suit (29 Dec, ships thread; in the game on Gary's yes, 07:23 Bangkok)
- What you will see: the small ship in the same orange as her suit instead of yellow, near and far. At blue hour it turns copper with a little pink.
- More: `engine/godot/CHANGELOG.md`.

## From 11 m on the ship is drawn in few pieces (29 Dec, ships thread; for the Mac, asked by the speed thread)
- What you will see: nothing new. Farther than 11 m off the ship is 17 pieces to draw instead of 43, from 30 m 13 instead of 31, and as many fewer in its shadow. Not timed on the Mac yet.
- More: `engine/godot/CHANGELOG.md`.

## The maker can draw a brow over an eye and a pupil that hangs lopsided (29 Dec, boxfish and fish maker threads; Gary: "the brows are a tiny bit more pronounced and cover the top of the eyes", "The iris can be even more lopsided")
- What you will see: nothing yet. No fish in the game has these; each is shown to Gary first (the boxfish and the cowfish are the first two).
- New words in a fish's record: `eye.brow {over, high, turn}`, a shelf of skin over the eye; eye outline `slant` and `sag`, a pupil's upper edge that rises toward the snout and hangs in at its middle; `plates.strung`, spots strung along a line.
- Every fish from its next pack on: a mark that runs over a crease keeps its edge (`cage/near.py paint_stays`: a point that lost its way on the map finds it again). A horn's broad foot is painted as finely as the skin beside it.

## New foxface and squirrelfish, right from the front (29 Dec, fish maker thread; Gary's card "Put the new foxface and squirrelfish in the game?": "Yes, both")
- What you will see: the squirrelfish has the two silver stripes over its forehead and its eyes as far apart as in life; the foxface has one thin white line with a yellow spot instead of a white field, and clearer side fins. The black line behind the squirrelfish's gill is gone.
- EVERY fish of the close kind: no dark blot or dots on top of a thin snout. WHY: for its own shadow a fish is drawn 2 % slimmer, along the way each face looks, and a chin that looks down rose up through the snout. It goes down the light now (`creature_school.gdshader shade_in`, test S52).
- Records, living readings (word `above`) and packs: siganus_vulpinus_nemo r2_dec29, sargocentron_spiniferum_nemo r4_dec29; they supersede r1_dec28 and r3_dec28.
- A foxface's torn scrap on the cheek and grey sliver at the gill are gone, in the maker, for every fish. WHY: one face of the skin with two sides on the gill slit made the maker leave out the whole soft edge without a word (`cage/near_mouth.py fringe`; it parts such a face now, and `covers_flat` in the build's stats says how many slits went without, NL1 fails on it). A rolled edge stands nowhere out of the head.
- Eyes are drawn as lopsided as they were measured from the next pack on (`eye_look/outline.py HAND` 1; Gary: "Yes other fish can get more lopsided eyes"). No fish in the game has them yet: he sees them first.
- Test S49 no longer asks about skin nobody can see (under the gill cover, in the eye's socket); its limit is the same.
- Not checked: both swimming in the garden.

## No more white balls of light in the First Cave (29 Dec, film light thread; found by the ships thread)
- Soft white balls stood in the First Cave for one picture at a time. Each was one pixel on a coral whose colour could not be worked out; the glare took it for the brightest light there is. Both are mended, so no other material can throw one either. Details: `engine/godot/CHANGELOG.md`.

## The small ship's cockpit: black leather, two displays, the quiet watch, lamps with a job (29 Dec, ships thread; in the game on Gary's yes, 03:19 Bangkok)
- What you will see: sitting in the ship, one black leather dashboard sewn in yellow, with nothing in the middle. Left: what Atlas sees, in his own colours. Right: the sea floor round the ship as height lines, warm where rock is near. Lever, stick and four controls, each with its own form.
- The quiet watch (X or its bar): lamps and displays out, a low orange glow, half speed, fish come closer.
- THE LAMPS: at dusk the sea's own blue shows the way and the lamps give close things their colours back, ending at 20 m; under rock and in the deep they reach 45 m. Gary: "flashlights need a job."
- Mended: a foot of the ship no longer dips into the fallen arch in the garden.
- Not measured yet: its speed on the Mac.
- More: `engine/godot/CHANGELOG.md`.

## Coral and rock run into each other at the coral trees (29 Dec, coral trees thread; Gary: "Can we have better mesh blending?"; in the game on his yes, 03:22 Bangkok)
- What you will see: the roots of the Grandmother and the two leaning trees run out over the stone as a thin crust in their own colour, warts and flowers, no longer in one clean line.
- WHY it never matched: coral stands in the warm sun, stone does not, so even one and the same paint on both sides showed a violet line. A place that is crust is lit as the coral is.
- For every coral on a big rock: `tools/rock_cast/crust_map.py` + one line in the level ("ledges": {"crust": ...}); its README, "What GROWS on a rock". Other rocks cost what they did.
- More: `engine/godot/CHANGELOG.md`.

## A gill cover's soft edge keeps its light; a throat that narrows evenly behind a wide mouth (29 Dec, close fish thread; Gary: "Make sure mouth doesn’t regress")
- Nothing in the game changes until a fish is built again. Then the shut gill cover has one soft edge all along, without a dark chip at its upper end (clownfish), and no dark patch lies open just ahead of its lower edge (squirrelfish).
- WHY the chip: the maker gives each point of that edge the way it faces, and the packed file lost it. Blender read it off the edge's own faces, a hair across and turned back under themselves. `blender/lights.py` now writes the maker's own directions; how far a mesh still misses them stands in the build's stats (`light_off_deg`).
- WHY the patch: the edge turned by the two or three faces at each point, and where the cover's margin is cut in splinters those face anywhere. It turns by the flank round about now (`cage/near.py _flank`). Squirrelfish: 661 dots of lining in sight before, 0 after.
- THROAT: the head just behind a wide, short mouth is narrower than the mouth, so the throat began half as wide as the lips and stood as a dark hole in a flat wall beside the tongue (clownfish wide open). It begins at least 0.7 as wide now (`cage/mouth.py behind_lips`), and light goes in by the opening's size, width by height, not by its width alone (`interior.mouth_light`).
- FASTER: the face's distance to its lines is reckoned column by column (`face.tube`, `edge_side`): the same numbers in half the time.

## Forehead marks as seen from above; paint that stays where it was painted (28 Dec, fish maker and boxfish threads; Gary: "Fish should have front view checks. Like box fish")
- Nothing in the game changes until a fish is built again. Then a squirrelfish's silver stripes and a foxface's white line run straight up the forehead, and close up the coat no longer slides over the skin.
- WHY the stripes swerved: every mark was placed by its height as seen from the side, and across a flat forehead the height hardly changes. New word `prepattern.above`: outlines drawn from above, along the body and out from the midline (`coat/grow_rd.js`); a reader writes `above` for a mark in a living file (`read_coat.py`).
- WHY the coat slid: the close-up level's points move along the skin when they are laid on the form, their places on the map stood still. `cage/near.py paint_stays` leads them back (boxfish thread). Fades out toward the gill slit, the lips and the eye's rim.
- From the boxfish thread, all off unless a record asks: an iris by hand (`flat`, `hand`, `pores`, `grain`), a bare skin (`scales.grain`), plates and horn colours that end softly, a bare gill slit that is not rolled.

## The fish maker makes mouths, teeth, gill edges and see-through fins (28 Dec, close fish thread; Gary: "move on to the next big weakest thing: mouth /throat area", "Teeth may need some more love", "Fish fins. They should be somewhat see through yes, for some species")
- Nothing in the game changes yet. This is the shared maker alone, so that every bony fish can be built again with it. The five close fish and the game's side of it (light inside a mouth, fins one sees through: `creature_school.gdshader`, `creature_school_mesh.gd`, `sea_fresh`) come in a second change after Gary's yes. A fish built with this maker before that has its mouth, drawn with its own map (`tests/test_near_maps.gd`, nightly), but not yet that light: show its open mouth only after the second change.
- MOUTH: lip, gutter, gum and tongue have rows of their own (`cage/near_mouth.py`); a pad and a crease at the corner (`face.RICTUS`); light falls with depth (`blender/interior.py`); the open mouth has a map of its own on the near level (`near_lining`). The gill cover ends in a soft edge that lies on the body.
- THE TWO LIPS GO AS ONE at the corner (`near.mates`): each had gone with its own jaw's skin and they slid past each other, a pale splinter once the mouth opened (trevally, snapper, sergeant major).
- TEETH of the near level grow on its own gum (`cage/near_teeth.py`: cone, fang, incisor, gum cuff) and have their own patch of the map. Record words: `tall` (share of the mouth's length, read off a photo), `rise`, `notch`, a canine's `lean`. Cutting teeth stand in one closed row (`teeth.CLOSED`).
- LOWER LIP: record word `mouth.lower_lip` (0 to 1; unsaid: what the jaw plate is) makes it a cushion with a fold of skin under it.
- FINS: soft rays are drawn on the web, not laid on it as rods (`near_fins`), and a record's clear film goes to the game as clear as it says.
- A pout's slit (boxfish): a point past the front's edge stands on that edge. A hair's change of the outline had turned a face there and taken the pout its lips.
- Tests: `tests/test_near_mouth.py`, `tests/test_near_teeth.py`, and new lines in test_maker, test_near_fins, test_face_motion, test_unusual_mouths.

## A softer sun in the garden, a cleaner blue hour (29 Dec, film light thread; Gary: "Yes, both")
- What you will see: looking up at the sun in the calm garden, the white scrap with a cut edge is gone and the fan of rays stays. At blue hour under water, yellow and white things (the ship, her suit, Atlas) no longer turn pink. Details: engine/godot/CHANGELOG.md.

## Her eye closes toward the sun (28 Dec, film light thread; Gary's film of a real dive; "Yes, put it in")
- What you will see: facing the sun in open water, a bright broken window in deeper blue water, with the rays as a clear fan. Over the reef, turned away from the sun, at night and above the water nothing changes. Details: engine/godot/CHANGELOG.md.

## Cool blue moonlight (28 Dec, film light thread; Gary: "Let's give moonlight a cool calming bluish tone too. Should elevate the mood")
- What you will see: a calm blue night above and below the water, soft blue strokes of moonlight on the waves instead of hard white flakes. The moonlit garden is dark, calm and one blue, and whatever shines in it stands out in its own colour. Details in engine/godot/CHANGELOG.md.

## Rounder eyelids close up, bony plates, and a gentler front check (28 Dec, boxfish and fish maker threads)
- Nothing in the game changes until a fish is built again. Then, from very near: the skin over an eye closes in one round rim. Where a head falls away in front of or behind a big eye the clear eye stood out through its own lid (squirrelfish, cowfish, flashlight fish), `cage/near.py` orbit_skin.
- New words for a record, off unless asked for: `plates` (a boxfish's bony plates, their seams and spots, `coat/plates.py`), `horn` (a horn's own colour), `fins_wedge`; a horn's foot grows on the true distance to the body.
- The front check follows Gary's rule ("doesnt have to match photo 100% as long as front view looks pleasing and can be identified correctly as the species"): the picture decides; the number only stops a head plainly off (25 %, was 12), and bodies as wide as a box are measured whole.
- Reading marks: `as_drawn` keeps a mark's outline as it was drawn. Evened out, a stripe on a flat forehead moved sideways by more than its own width.

## She blinks like a person (28 Dec, girl's look thread; Gary: "Can blinking be improved also. More natural,  more weight, less robotic")
- What you will see: her lids fall quickly, rest a moment and come up slowly with a soft end. Now and then she closes her eyes slowly while she is at ease, blinks twice, or not quite all the way. Her brows sink a little after the lids, her eyes roll a touch down under them, and no two blinks are alike. Their speed goes from a quick flick to a slow, heavy one, quicker when she is alert or out of breath; in about one of four, one lid comes a touch behind the other (Gary: "can one eye lid lag slightly behind sometimes?", "and vary the blink speed?", then on the film "Yes, but less lag": half as far as there).
- WHY it looked like a robot: every blink was the same 50 ms down and 90 ms up, both lids in step, nothing else moving. Filmed eyes take about 80 ms down and 300 ms up (sources in `core/m04_body/blink.gd`, which now holds one blink).
- Blinks come after 1.4 to 9 s (was 2 to 6), about 16 a minute as before, faster when she works hard; still with big turns of her eyes and at the start of a breath out.
- Switch: AO_BLINK=0 (the blink before). New `tests/test_blink.gd`; J42 in `tests/test_body_stress.gd` has the new lengths and asks each lid by itself. Film: `CAM=headnear` in `tools/girl_film.gd`.

## Her lashes, her lids and the seam of her jacket (28 Dec, girl's look thread; Gary: "any more body parts that need clean up/refinement? Check close ups of face again perhaps")
- What you will see: when she blinks, squints or smiles her lashes are one clean dark line and her lids are smooth; before, the lashes tore into black shards and a ridge ran across the lid. The blue band under her jacket stays whole all round while she swims. With her eyes open nothing changes.
- WHY the shards: lash points were tied to the bridge of her nose and her cheek as if those were lid. They now roll round the eyeball with the edge of the lid (`tools/girl_light/suit_fine/lids.py`).
- WHY the ridge: the shapes of her face moved skin but kept the light of the open eye; each shape has its own light now, mouth and brows too.
- WHY the ragged band: it was sewn to the knitted band but 2.5 times as loose, so the jacket's padding slid over it (`suit_fine/seam.py`).
- New `tests/test_girl_lids.gd` keeps all three; new cameras `hipside` and `hipfront` in `tools/girl_film.gd`.

## The fallen arch before the tower (28 Dec, rock thread; Gary: "Terrain like broken formation are getting low scores ... Any root fixes?", "Take your breath away. Visual storytelling"; his card: "Yes, put it in")
- What you will see: on the way out of the calm garden, before the tower, a great layered arch once spanned her way. Its middle broke out; the pieces lie below it, and the same layers run on through all of them. She swims through the gap. Broken layered blocks lie at its feet, in warm rose and violet stone. It takes the place of two brown rocks that said nothing.
- WHY: single rocks laid side by side share no layer and no break, so nobody sees what happened. `tools/rock_cast/event_grow.py` grows one form, breaks it and lets the pieces fall; records in `events.json`. Two blind judges: about 67 of 100 from near, 57 from far (the two rocks before: about 30 and 20).
- WHY the new skin (`stone_skin.py`, maps of kind 5): the older one lays coral cushions over every rock, which read as melted clay on bare stone. `T_Rock_Stone` gives such stone its grain close by, and the canyon's pores stay off it.
- Coats "dawn" and "plum". `scene_place.gd`: a stone's row may name its own colour map ("map"), for places whose layers run level through every rock (`world_bands.py`; used by no place yet). `rubble_pile.py --kinds --tilt` piles slabs that lean and sit a third deep.
- Supersedes: stones "crag left of the way" and "tilted beds right of the way" of `way_out.json`, `way_broken_sand`.
- Tests: test_way_out W1 to W5 passed (rock 1.7 m from her way at the nearest). run_calm_garden passed, G10 over .60 on this machine: .91 ms, main beside it .96. Close by the picture holds about 180,000 triangles more than before. Not timed on the Mac.

## Every fish is checked from the front (28 Dec, fish maker thread; Gary: "Fish should have front view checks. Like box fish")
- Nothing in the game changes. `python -m creature_maker front RECORD...` measures how wide a fish is and how far apart its eyes stand when it comes straight at you, and holds both against a photo of a living one (new record word `front`, with where it was read). A fish without such a photo reads "not looked at", never "passed".
- So far: the triggerfish's width and eyes and the clownfish's eyes match; the squirrelfish FAILS (eyes a third too far apart) and is being redrawn; so does the foxface, by its marks (a broad white blaze with a yellow patch where a living one has a thin pale line up a dark mask); the silver sweeper was measured by hand while it was redrawn; the others have no true head-on photo yet. Colours on the forehead no number can judge: put `tools/fish_close.gd`, view `meet`, beside the photo.

## Clean-up round her face: lips, headphones, chin strap, collar, ear (28 Dec, girl's look thread; Gary: "any more body parts that need clean up/refinement? Check close ups of face again perhaps")
- What you will see: her closed lips meet in one soft, deep red-brown line, without the pale streak; headphones and their petals are round; the chin strap runs in one even curve with its cushion closed against it; the collar's lower edge has no small teeth; no stiff hooks of hair at her temple; the skin below her ear is whole. Seen through her own eyes at dusk, her sleeves are yellow cloth, no longer like glass.
- WHY the streak: light that glances off an edge was laid on every place turned away from the eye, also where lip lies on lip. How shut in each point of her skin is now stands in the body (`tools/girl_light/suit_fine/folds.py`, blue of its colour), and `look/girl_light.gdshader` takes edge light, wet shine and sun away there. When her lips part that shade lets go again, so teeth and tongue look as before (new `tests/test_girl_mouth.gd`).
- WHY the corners: the headphones had about twenty flat sides; `suit_fine/gear.py` makes the way each cut runs even and gives long flat sides more points (15,000 triangles more in the near body only). The collar's ribs ended in the air; now they run out before they meet the cloth.
- WHY the glass sleeves: the same edge light covered everything seen along an arm; it fades nearer than arm's length.
- WHY the hooks: a quick turn pushed a lock between ear cup and head and it stayed caught; it slides round the cup now (`adapters/godot/girl_hair.gd`, ROUND; new test H8 in `tests/test_girl_hair.gd`).
- The artist's shapes stay; nothing of the headgear cuts deeper into her skin than before (1.8 mm at the chin, was 2.1).

## The coral trees' roots end round on the rock (28 Dec, coral trees thread; Gary: "Unify its roots to the rock bed"; found by the First Cave and the crab threads; in the game on his card "Yes, put them in", 28 Dec 21:52 Bangkok)
- What you will see: where the roots of the Grandmother and the two leaning trees end on the rock, they end in a small round lip, as living coral does. Before, their edge was a zigzag, and small polyps stood out of bare stone beside it.
- WHY it was there: a root that lies almost flat on the rock sinks in so slowly that a few millimetres move its line by a hand's width; thinning the skin for the game then cut that line into straight pieces.
- HOW: `tools/reef/kit/giants`: `grow.lip` (the lip and a calm line), `finish.lighter` (that line keeps its points), `finish.polyps` (none under the stone), `check.py` G6 measures it: 25 teeth over both trees, 458 before.
- No coral, crab or shrimp moved. assets/world/giants_r8 supersedes giants_r7 (kept in the store).

## Her hands are a child's hands, no longer mittens (28 Dec, girl's look thread; judges had called them mitten-like)
- What you will see: smooth fingers with short, stubby, round ends like the hand you chose, and nails you can see: pink, with a white tip and a pale half moon at the root; a ball under the thumb and a soft hollow in the palm with its lines; skin a touch deeper, like her face. The little white flecks on the back of her hands are gone.
- WHY they looked like mittens: every finger was a tube, 25 mm wide from root to tip and cut flat (measured beside photographs of children's hands); nails half as wide as real ones. Lengths, joints, the stubby ends and the outline stay the artist's (Gary, 28 Dec: "don't make the tips too pointy. The model we chose were stubby for art direction") (`tools/girl_light/hands.py` grown(), fair(), warmth()).
- WHY the flecks: the shine jumped to full strength where the skin was a hair moister; now it grows (`look/girl_light.gdshader`).
- Holding: a finger is thicker between its joints than at them, and the grips count that in; on eight things nothing cuts deeper than before.

## Blue hour, seen from below; the coral trees' sand by night (28 Dec, film light thread; Gary: "If you're happy with the sky and the accompanying look underwater you can put them in")
- What you will see: just after sunset the water glows deep blue, with a paler, faintly rose side where the sun went down. The sand under the coral trees is no longer green by night.
- Four of four fresh judges chose it over the version before. Details in engine/godot/CHANGELOG.md.

## The fish maker learns box-shaped fish (28 Dec, boxfish thread, taken in by the fish maker thread; Gary: "This is an opportunity to test and push the shared market. Even though the shape is wildly different")
- What you will see: nothing in the game yet. The same maker that builds the wrasse can now draw what a boxfish and a longhorn cowfish need.
- NEW WORDS in a record, each off unless a fish asks: `skeleton.pectoral.open` (side fins held open, degrees), `eye.reach` and `eye.under` (an eye on a turret of skin), `lips.tall` and `mouth.loops` (a small pouting mouth), `skeleton.gills.step` 0 (no gill cover, and the checks do not ask for its edge), broad and low horns, horns beside an eye, a box-shaped body from a few read lines (`species_tracer/box.py`).
- FOR EVERY FISH: a run of cross-sections never swings past the measured ones, and an iris never stands through skin that falls away steeply behind the eye's rim. Whole builds of trevally, squirrelfish and triggerfish gave the same files (boxfish thread); no iris of those three moved.
- NEW TEST `test_head_turn.py`: a fish whose record says how the skin round its eye faces is not turned to the scans' line (the glassy sweeper's front view).
- Known: `form.dense_mesh` takes over 15 minutes on a fish with long horns. Missing: honeycomb plates, a stiff body, an upper jaw that does not slide.

## Her collar stands on her back, and three faults of her suit are gone (28 Dec, girl's look thread)
- What you will see: no dark gap under the collar from behind, the cloth of her back rises to it in one slope. No crooked dark line beside the blue badge on her arm. No white glowing dot on her suit or skin any more.
- WHY the dot: where cloth looked straight at the camera, a number in her light came out at 1.0000001 instead of 1, the bright edge there was no number any more, and the picture's glow made a white ball of it (`look/girl_light.gdshader`, v_nv).
- WHY the line: the sheet with her suit's paint was empty a few dots beyond each piece, and its smaller copies mixed that in (`suit_fine/make.py`).
- The collar: `suit_fine/shoulder.py` sits(); her hair lies on the new slope (`girl_model.gd` _solids). A corner of one boot without a normal has one now.

## The big cliff has a den, and fallen stones lie in piles (28 Dec, rock thread; Gary, 18:02: "verticality and caves and cave like spaces are integral to the game")
- What you will see: on the way to the Canyons the big cliff's square niche is now a small dark den on the sand, a tall crack on the left and a sagging bed over a low slot on the right (Gary, 19:20: "For any opening avoid making it too perfect/ mirrored. Openings need character:personality"); one sees it from the first tall rock on. The cliff's outline is as it was. At the foot of four big rocks the loose stones are calm worn blocks, the largest first, smaller ones piled on and between them; the crumbs are still there.
- WHY: two blind judges called the loose stones "too few, tiny and thin" and the big rocks "melted clay". Measured beside two scanned cliffs (Poly Haven, CC0, the scans are not in the repository): real faces are calm and 3 to 11 % of them is thin crack, ours had 1 %.
- HOW, `tools/rock_cast/`: `wear_den.py` (a broken hole worn into a den), `crack.py` (thin cracks, uneven, each stops at a bed or fades), `fall_grow.py` (a fallen block: a few broken faces, worn edges), `rubble_pile.py` (each stone comes down where it finds the lowest place), `room_grow.py` (feet, roofs, shafts, stalagmites), `split_grow.py` (one crag broken in two). The last two are tools only, nothing of them is in the game yet.
- `v8_head_isle_p6` stands in for `v8_head_isle_p2` at this one cliff; p2 stays at the other places. New stores: `rocks_den_r2` (the cliff), `rocks_den_r1` (the stones).

## The coral trees stand on a bed of layered rock (28 Dec, coral trees thread; Gary: "Can the ground beneath the corral trees be more layered, since corral only grows on rocks", "grandmother sits on the largest rock. Unify its roots to the rock bed"; in the game on his yes, 28 Dec 19:46 Bangkok)
- What you will see: long quiet beds of brown rock where the trees stood on bare sand. The Grandmother sits on the largest; her roots run over the steps and down the edges into the stone. The sand lies lower, a path of it leads to her door. Faint olive moss in the worn joints. Her skin has a touch more texture: soft swellings and finer ribs, no bark.
- WHY there: hard ground to hold, food on the current from the north (the drifting specks now show it, the sea fans stand across it), sand kept away below her.
- HOW: the trees stayed and the sand went down, up to 3.6 m, so that no animal's home on the wood moved. The roots are measured off the carved stone's own mesh. Way back and steps: `engine/godot/sandboxes/coral_trees/README.md`.
- Moved with the ground: the harlequin pair, the crab, the cleaner, the two rocks by the gate, the young tree (it now stands on a low rock).
- assets/world/giants_r7 and coral_trees_bed_r4 supersede giants_r2, giants_r3 and coral_trees_rocks_r7 (kept in the store).
- Rough: the sand is strong green at night, as before. Not checked: speed on the Mac; on arriving there are 11 % more draw calls and 19 % more triangles.

## The calm garden's low rocks lie in the sand (28 Dec, garden picture thread; Gary: "Maintain this manifesto and use it to make improvements starting with the high impact ones"; Gary's card "Put the low rocks that lie in the sand in the game?": "Yes, put them in")
- What you will see: at her start and along the garden's low beds the sand runs up over the rock's edge and into it without a line, high on the side the water goes to, bare on the other. Before, each bed stood on the sand with a bare step and a hard line all round, like a display. Four tall sea fans that stood straight through another coral's plate have a place of their own on rock; the one at the pink table is a low lavender fan now.
- WHY: the sand kept 40 cm away from every coral, and a bed's edge is where the corals stand. The garden never got the file that lets sand run up over a rock's foot. And the sand on its rocks was half as bright as the sand beside them: the ground had been made sunnier three times, that colour never followed.
- HOW: `tools/rock_cast/sand_bank.py` 0.9.0 (a lee and a scoured side, `"lee"`; a hand of rock stays under each coral's foot), `"veil": 0` on the stones of `sandboxes/calm_garden/scene.json`, `"stones": {"sand", "sand_shade"}` in its profile. `tools/blockout/through.py` (new) finds a coral that stands through another one's plate.
- Checked: the step you see from her start went from 24 cm to 14; 2,130 corals, none on sand. Eight blind judges, 24 comparisons: the new ground wins all; "one ground" 5.3 of 10 against 3.0 (my bar of 7 is not reached).
- Still open: the slabs' own straight edges show where no sand lies (rock thread). Not timed on the Mac.

## Her shoulders and upper arms hold their shape; softer light on her hair (28 Dec, girl's look thread; Gary: "Make her do some poses with arms flailing about , elbows bent to see what needs fixing", "the shoulder bicep area seems off"; his cards: "Yes, but without the ring", "Yes, put it in")
- What you will see: a raised, turned or bent arm keeps a round, padded shoulder; nothing is wrung thin or caves in. Her sleeves are widest at the upper arm and a little slimmer towards the wrist. The knitted panel stays under each arm only, and its ribs run calm when she reaches. Her straps lie beside the collar, no longer through it. The two loose belt ends on her pack lie on her jacket. Her hair is the same chunky locks in a softer, a little deeper light.
- WHY the arms looked off: her whole arm turned in one joint. When it turned about itself the sleeve was wrung like a cloth, down to a third of its girth. Five hidden bones in each arm share the turn now (`tools/girl_light/suit_fine/arm_bones.py`, `girl_model.gd` _arms); 86 % or more stays in twelve extreme poses.
- WHY the ribs ran in zigzags: they were drawn on cloth that lies crumpled under a hanging arm. The panel has its own strip on the sheet now (`panel.py`). WHY the belt ends sank in: they lay on a jacket that never bent (`belt_ends.py`, `girl_pack.gd`).
- New stress test: `COURSE=flail` in `tools/girl_clip_dump.gd` takes her arms up, out, behind, across, round like a windmill, elbows bent hard.
- Clipping, millimetres of cut that show in a pose: swimming 1260 to 1209, jumping 1807 to 1702, the stress test 1383 to 1325. Loose belt ends in swimming: up to 12 mm deep before, now one reading in a hundred is deeper than 2 mm, 5 at worst.
- Not in this: in the game `suit_room.gd` still keeps her arms lower and wider than they need to be; the swimming thread has been told.

## The glassy sweeper: pale silver, with a head that is right from the front (28 Dec, fish maker thread; Gary: "Check more photo references", card "Yes, both", "Check front view of silver sweeper")
- What you will see: a small pale silver fish with a breath of rose, a yellow green face, a very big yellow eye and clear fins. Seen head-on its eyes stand upright and its chin has the face's own colour. Until now it was a plain grey stand-in with no face of its own.
- WHY the front was wrong: the maker turns every head to a line read off 79 scanned species ("a low eye looks down"). This fish's eye lies lowest of all, so its head came out a third wider over the eye than under it: eyes that leaned in and ended in points, a shelf at the brow, a scar on the crown where that shelf stopped. Its width had never been measured either, only guessed by a rule.
- CURE, in its record: how the skin round the eye really faces (`skeleton.eye.skin_up`, `aim`), the head's width read off photos taken head-on (`above`), a rounder crown and a broad U below (`round`, `round_low`). All 16 records were checked: no other fish is turned by more than a hair, except the hawkfish a little.
- The mouth's corner lay on the sharp lower edge of the jaw and tore on the first try; it lies on the cheek now.
- `species_tracer/living.py`: the word `width` is a share ADDED, not a factor; the text said otherwise.
- Pack `parapriacanthus_ransonneti_nemo` r2_dec28 supersedes r1_dec22.
- Still rough: its body lets no light through (in life one sees the backbone against the light), and no place has it yet; the First Cave is its home.

## A fish opens its mouth for the cleaner shrimp as a muscle moves it (28 Dec, feeding thread)
- What you will see: a fish that hangs still for its cleaner parts its mouth and gill covers over a good second and a half (Gary: "Open slower", on a first try of half a second), and shuts them a little quicker. Before, they stood wide open from one picture to the next, and snapped shut if it was let go early.
- WHY: the held-open mouth was the one part of a mood that did not go through the springs that move the rest of the face (`fish/acting.gd` face()). It had been so since the moods came; the wider mouth for the cleaner (#873) made the jump large enough for S48 to catch. #871 and #877 do not touch it.
- HOW: `fish/acting.gd` OPENS, OPENS_OUT, for every fish. Both ESTIMATE. The limit in S48 is as it was.
- Test: `tests/test_school.gd` S48 also has a fish called again, let go and frightened half way; the opening may go no quicker than a calm fish breathes. The old code moves .8 in one picture there, the new .030.

## Crabs and shrimps move each in its own way (28 Dec, crab and shrimp movement thread; Gary's card: "Yes, put it in")
- What you will see: at the coral trees the cleaner shrimp rocks and calls, combs its feelers, picks, and claps its tail to flee; the boxer crab dashes sideways, waves and boxes; the harlequin pair lift their great claws like shields and pull at their star with both hands. In the calm garden the clear shrimp's claws truly touch the fish it cleans. None of them is ever completely still.
- "Careful of clipping of body parts especially harlequin": the limbs feel each other and the ground. The harlequin cut into itself in every look before, now in 5 of 320, under 3 mm.
- `engine/godot/fish/SHELL_WAYS.md` has the method, sources and pass numbers. `AO_SHELL_WAYS=0` = as before. Not timed on the Mac.

## Golden hour, moonlit night and both storm skies, seen from below (28 Dec, film light thread; Gary: "If you're happy with the sky and the accompanying look underwater you can put them in")
- What you will see: with the sun low the water turns warm and the rays gold; by moonlight sand and stones show again while most of the picture stays dark; no white patch overhead and no bright outlines round the waves. A sunny day looks as before. Blue hour stays a draft: its water has to glow more.
- WHY: the sun's light went into the water white at every hour, and the eye set for dark sand cannot take in the bright low sky as well.
- HOW: the light carries its colour into the water; each sky says in `"under"` how it is seen from below. Test: `tests/test_mood_under.gd`. Details in engine/godot/CHANGELOG.md.

## The clouds frame the sky: one line in each picture, uneven and wind-pulled, with thin see-through edges (28 Dec, clouds thread)
- What you will see: in every sky mood but the storm the clouds are one family that frames the picture and leaves its middle open, each sky in its own way: fair day from both sides, golden hour with a high sheet and a low bank, blue hour only low and quiet, night with a dark cloud and a lit edge under the moon, rain with a heavy dark foot, after the storm a large one moving off. No round toy clouds: the wind pulls them out of shape and trails a few soft wisps off them. The sunny side is bright, the shade is violet and lets light through, low sun warms the side that looks at it. The storm is as it was. Nothing switches a mood on yet.
- HOW: `tools/sky/grow_clouds.py`: a lead swell with others stepping down, then `stirred()` pulls the whole body out of round before it is baked (no cost in the game). `look/sky_map.glsl`: a thin outer skin (`dens`), wind threads on the lee side and foot only (`wisp`), heads so many metres wide, the glow of a low sun (`Lglow`). `world_dress/sky/moods.json`: each mood's near clouds stand on one line, few field clouds, and those far.
## The squirrelfish's fins let the water through (28 Dec, fish maker thread; Gary: "Fish fins. They should be somewhat see through yes, for some species", card "Yes, both")
- What you will see: the squirrelfish in the calm garden has clear side and belly fins with fine soft rays, as the living ones have. Until now they were solid orange paddles. Its body, face and eyes are as they were.
- WHY its fins needed their own numbers: the maker's cure of this morning made clear fins come out clear, but this fish's rays were as solid as before in a web of glass, so the side fin looked like a contour map. The web is a little denser and the rays much softer now (record `sargocentron_spiniferum`, side fins .45 / .56, belly fins .48 / .58). Check that pair on every fish with clear fins.
- Pack `sargocentron_spiniferum_nemo` r3_dec28 supersedes r2_dec28.
- Still rough: a small zigzag at the belly fin's tip, a purple notch on the gill cover. What shows through a fin is the water's colour, not the coral behind it.

## Her hips join her arms and legs (28 Dec, girl's body thread; Gary on her feet: "Looks better. Also what about the torso and especially hips that connect things together")
- What you will see: her hips swim too. After each big kick they ride up and lean to one side, after the next to the other, and her legs follow. Going sideways and hanging still, her hip line tips one way and her shoulders the other, so one flank gets short and the other long. Going backwards her whole hips roll with her legs. Swimming straight up, her head stays upright.
- HOW FAR: swimming ahead her hips roll by 62 degrees to and fro (15 before, a front crawl swimmer 50 to 60) and her whole body goes along by 9 to each side; the first version bent her waist only and could not be seen from the game's camera. In the game on Gary's card "Yes, put them in" (28 Dec 11:11Z).
- ROOT 1: a leg swung from hips that stood still. Seen from the front, shoulders and hips were two level lines (swimming ahead they tipped against each other by 1 degree and turned by 8; a front crawl swimmer turns about 34).
- ROOT 2: going backwards her two hip joints rolled by 25 degrees INSIDE hips that did not move: each leg slid 3.5 cm up and down in her trousers. The joints sit in the bone now, and the bone rolls.
- ROOT 3: climbing, her head tipped aside by up to 29 degrees: the angle of her look was divided by next to nothing there, so a look one degree aside read as 22 (`body_rig.gd` g_side, g_bank).
- NOW: `core/m04_body/hip_lead.gd`, after `foot_water.gd`: the legs pull at her hips, the arms at her shoulders, the waist lies between, each answers the other, her head keeps its look, every bone its length. Off: `AO_GIRL_HIPS=0`.
- Checks: new `tests/test_girl_hips.gd` (tip, turn, hip with its leg, no two strokes on one side, head upright, no bone stretched, legs seated in the hips), planted fault `AO_GIRL_HIPS=0`. Body test on her body at 60 Hz: only B91d keeps its one old red. Her other tests pass.
- Sources: plans/girl_body/turn_scull_dec27/SOURCES.md, "HER TORSO AND HIPS".

## The canyon wall's sharp edges are worn round (28 Dec, rock thread; Gary: "some parts of the rock including the broken one at the foot are too sharp angular")
- What you will see: at the way through beside the gap the fallen blocks are worn boulders, no wedge any more, and the wall's edges and ledges are soft. The outline, the way through, the porous pillar and the blocks' places are as before. The moss is grown again on the new shape.
- HOW, `tools/blockout/wall_solid.py`: `worn` rolls a ball of 15 cm inside the rock, on the bare side only, so nothing grows and no way narrows; `seams` eats the hollows between the beds up to 20 cm deeper and darkens them, so that the layers still read. At 26 cm the ledges melted together and the wall was dough.
- 19 parts instead of 22 (`solid_19` to `solid_21` are gone). Stores `canyons_r26` and `canyons_turf_r3` supersede `canyons_r24` and `canyons_turf_r2`.
- Tools only, nothing in the game yet: `rock_cast/bed_carve.py`, `bed_skin.py`, `quiet_stone.py`, the layered bed under the coral trees.

## The flashlight fish in its living colours, and fins that are as clear as in life (28 Dec, fish maker thread; Gary: "Check more photo references", card "Only the flashlight fish"; "Fish fins. They should be somewhat see through yes, for some species")
- What you will see: the flashlight fish is dark copper with a black head and black fins, a dark eye with one thin copper ring, and its lamp glows under the eye. Until now it was a flat black shape. No place has it yet; the First Cave is its home.
- WHY it took a second go: its colours had been read off one flash photo. Now they come from many living ones in different light (measured only, none is in the game).
- LAMP: in a low sun the lamp's own mesh threw a shadow far too big and blackened the fish. Mended in `fish/creature_school.gdshader`.
- FINS, in the maker, for every fish built from now on: a fin the record reads as clear comes out clear. Three causes: a floor that held every back, belly and tail fin half solid; rays laid in a clear skin as rods, which flickered through it; side and belly fins painted in stripes, clear beside solid. No fish in the game changes by this until it is built again.
- NEW, off unless a fish asks: horns and spines grown from a fish's own skin (boxfish thread), cross-sections that change along the body.
- Not in: the glassy sweeper; it is being redrawn paler and more silvery.

## Her finer suit, softly painted skin and hazel eyes (28 Dec, girl's look thread; Gary's cards: "Only the suit", "2: Softly painted", "Hazel green"; Gary: "Shoulder armpit neck cheeks need to be cleaner", "Perhaps the suit armor area needs an extra thing like a buffer for deformations", "Armpit area")
- What you will see: a padded suit with sewn lines, gathers, knee pads, gaiters and round soles; under each arm a ribbed knitted panel that opens like a bellows when she reaches. Skin with blush, freckles and soft shade instead of one flat tone. Hazel green eyes with a grown iris.
- No more spikes under her arms. WHY they were there: the cloth went over from trunk to sleeve within two centimetres that lay crumpled. Now it goes over in one even slope round the whole armhole and is laid smooth in ten arm positions at once (`tools/girl_light/suit_fine/shoulder.py`).
- Her neck and cheeks looked smeared in deep blue water: warm and cool clouds in the skin paint. They are a breath now (`skin_coat.py`).
- Her sheets are read with their smaller copies (`girl_model.gd` `_tex`): until now none had any, and stitches glittered from two metres on. The suit's two sheets are 4096 (2048 before).
- Clipping: millimetres of cut that show in a pose went from 1355 to 1255 swimming and from 1945 to 1804 jumping. Tests: weight, pack, suit cloth, suit room, hands, jets, hair, ways, submarine play all pass.
- Switches: `AO_GIRL_FINISH=0` skin, eyes and light as before; `AO_GIRL_MIPS=0` sheets without smaller copies. Her hair is as it was (Gary: "Hair is mainly fine").
- Not checked: speed on the Mac. By count of instructions suit and skin cost 6 % more, eyes 5 %.

## A fish's eye under a roof of rock no longer mirrors open water (28 Dec, faces thread; found on the caves' and the fish maker's pictures)
- What you will see: in a cave, or under a deep ledge, the white glint on a fish's eye is a faint one. On black fish it hung in the dark as a pale smudge. In the open nothing changes.
- HOW: `creature_school.gdshader` EYE_ROOFED (0.25, an estimate): the glint is the bright round of the surface, so it follows how much of the surface stands over the fish (`creature_share` upward and `water_roof`, over the same range as IN_OPEN). No fish needs a new build.

## The First Cave glows again, its sand lies in a calm line and its rock has real holes; the Canyons' water is clear (28 Dec, caves and Canyons thread)
- What you will see in the First Cave: the pool of sun on the sleeping sharks is warm and bright again. The sand meets the flat rock on the right in one soft line instead of a torn paper edge. The pits in the rock are holes you look down into, no longer grey spots.
- What you will see in the Canyons: the water behind the manta is a third of a stop lighter and the sun's rays spread softly; one of them had stood hard and green at the upper right of the key frame.
- WHY: (1) this afternoon's film (PR 866) ends at white where open sunlit sand is. The sun in the cave is weaker, so its brightest sand ended at grey. A place may now say its own ("film_top", First Cave .5), and the eye opens a little more ("ev" .74, "glow_beams" 15). (2) The Canyons' eye was told its stops belong to sand 20 m down; the sand under its key frame lies at 18 m ("ev_sand" 18). (3) Sand and a nearly level slab crossed wherever the stone's small bumps said so. (4) Every pit was one flat dark tone.
- Measured: the cave's pool of sun L* 83 (76 this afternoon, 87 on 26 Dec, Blender 85), nothing burnt white. The sand rises by 26 cm at most, runs out as flat as loose sand lies, and never sinks; the sleeping sharks pass all their tests on it (`tests/run_cave_noon.sh`).
- NOT CHECKED: what the holes cost on the Mac (eight more looks at the stone's map within 5 m of the eye, in the First Cave alone).

## Red sea fans with stem and twig, and a table coral the sun shines through, in the calm garden (28 Dec, big corals thread; Gary's card "Put the new red sea fans and the glowing table coral in the garden?": "Yes, both")
- What you will see: the red sea fans show deep red limbs in a lighter mesh, where they were one flat pink. With the sun behind it the pink table coral on her way in lights up warm along its thin plates, while its trunk stays solid.
- WHY: a coral's glow from behind hung on how far a point lies from the foot, so only the farthest tips had it. Now each coral's file says how thin it is at every point.
- Every coral stands where it stood; shapes and corners are the same.
- Checked: the garden test; speed counted, not timed on the Mac: as many triangles as before, the corals' program .4 % heavier, the place's own work the same as main's beside it. Two blind judges gave the new corals 46 of 60 against 40 and 41.

## Skies with clouds and weather: fair day and rain coming (28 Dec, sky thread; Gary: "Good time for 10/10 skies?", "If you're happy with the sky and the accompanying look underwater you can put them in")
- What you will see: nothing by itself yet. A key frame or a story moment can now ask for a sky: a fair day with small clouds, or a front that brings rain. The sea mirrors it and it shows through the surface from below. The calm garden keeps its sunny look.
- HOW: `WorldRoot.set_sky_mood("trade_day" / "rain_coming")`, `""` = off. One map of the whole sky, drawn a piece a frame (`look/sky_map.glsl`, `adapters/godot/sky_map.gd`), moods in `world_dress/sky/moods.json`. A place without a mood carries none of it in its programs and looks the same pixel for pixel.
- DRAFTS: blue hour, golden hour, moonlit night, storm, after the storm. The game refuses them until they are right under water too ("draft" says why); tools set `SkyMap.DRAFTS`.
- Checks: `tests/test_sky_map.gd` SK1 to SK6, in the nightly run. Not measured: milliseconds on the Mac (`place_time.gd --questions "a sky mood"`).

## Her feet work, and she swims as one motion from top to toe (28 Dec, girl's body thread; Gary: "Feet can use same treatment. See where feet can add little fast kicks/ scully", "One coeherent motion from top to toe", "never completely still")
- What you will see: when her hands come back for the next stroke, her feet go on with small fast kicks, one foot, then the other, about three a second. Hanging still, each foot draws a slow round of its own under her, and now and then she gives a few quick kicks. Her back bends from the chest down, joint after joint, so a stroke runs through her into hips, knees, ankles and toes. In a turn her legs come round after her. An ankle and the toes always move a little.
- Before, her legs knew only the big frog kick, both at once. Between two kicks, sideways, backing away and hanging still they were carried along, and her back was a board.
- NOW: `core/m04_body/foot_water.gd` (last pass on her drawn trunk and legs: the small kicks, the scull, the wave, the water's give at ankle and toes, the weight of a leg). m02 `_stroke_drive`: a tenth of what carries her ahead comes from the small kicks. Off: `AO_GIRL_FEET_WORK=0`. Near the sand and wherever something else has her legs (the ground, a creature she holds on to) it fades out.
- ROOT of a small knock at each big kick, in the game since her stroke came: her knee was held at a hard stop of 88 degrees and let go within one picture (12 mm back and forth at the boot). It closes slower and slower now (`people_swim.gd` KNEE_SOFT).
- Checks: new `tests/test_girl_feet.gd` (no foot carried along, one foot then the other, hands and feet take turns, thigh, shin and sole one after another, the trunk bends, no knock, ankles never cross), planted fault `AO_GIRL_FEET_WORK=0`. Body test on her body at 60 Hz: only B91d keeps its one old red. Boots counted on her drawn skin in six directions: never in each other, never in the trousers.
- Sources: plans/girl_body/turn_scull_dec27/SOURCES.md, "HER FEET".

## No dark band under the horizon (28 Dec, film light thread; Gary: "I see a very dark band in the horizon")
- What you will see: where the ground ends in the distance, the water goes on in one colour, without a dark stripe behind the arch.
- WHY: past the last ground the water took a flat sheet of sand just under her for granted, though the ground there lies metres lower, and lost that sheet's light.
- HOW: the assumed ground now lies as low as the real one has fallen. Every place under water; details in engine/godot/CHANGELOG.md.
- Gary, 28 Dec, on the film: "Looks better. Also what about the torso and especially hips that connect things together", card "Yes, put them in". Next: her torso and hips.

## Every fish breathes in its own way, and one can see it (28 Dec, feeding thread; Gary: "And how about mouth work. Feeding/emoting etc")
- What you will see: a fish at rest breathes: the mouth opens, the throat sinks, the gill covers follow. The snapper slowly and deep with a rest between, the clownfish quick and busy, the hawkfish slowest of the big heads. The trevally holds its mouth ajar as it swims and pumps only when it slows.
- WHY one could not: 14 of 15 fish breathed at one pace with one small movement.
- HOW: a key `breath` for each of the fifteen in `core/m31_school/gaits.json`, played by `fish/head_motion.gd` breathes(). All its numbers are ESTIMATE: no paper found counts breaths of these species. Swimming with the mouth open instead of pumping is measured on striped bass and bluefish. `AO_BREATH=0` = as before.
- Test: `tests/test_eats.gd` B1 (no two alike), B2 (covers stay under the dark gap), B3 (trevally). Film: `tools/fish_eats.gd`, `rest`.

## Moss on the canyon wall (28 Dec, small sea life thread; Gary: "Looks good", "What if they were thicker?", "one or two more algae kind?", and on the new shape: "Looks good")
- What you will see: the first canyon wall at the end of the garden's way out wears green moss in its folds and ledges, thicker toward the way through, with patches of rose crust. Fresh breaks and the porous pillar stay bare.
- HOW: colour on the wall's own points (`tools/reef/kit/wall_moss.py`), no piece and no work per pixel; about 3,000 triangles more in a view. The level reads the grown parts from `"turf"` beside `"dir"` in `ledges`; `AO_WALL_TURF=0` shows the wall bare. When the wall's shape changes the moss must be grown again.
- Also: the seagrass can say where its leaf tips are (`GrassField.grass_top`), for her hands. Tools: `raw_of.gd` reads a baked wall or giant back; `tree_moss.py` tries moss on a giant tree (not placed).
- Still open: up close it looks painted, not fluffy. Gary finds some edges of the rock and the broken block at its foot too sharp: the rock thread softens them.

## One sunlit group in each view of the calm garden (28 Dec, garden picture thread; Gary: "Should we increase the bar of key frames"; Gary's card "Put the sunlit coral groups in the game?": "Yes, put them in")
- What you will see: past the first hill, half way in, before the middle, in the middle and at the exit one group of corals stands in the sun and its neighbour in shade. The sand is as sunny as before, and the view at her start is unchanged.
- WHY: ten fresh looks at the garden found one view of ten that reads at a glance. The groups meant to lead were only a tenth brighter than the sand beside them.
- HOW: only the `"sun"` `"places"` in `sandboxes/calm_garden/profile.json`. A group leads when it lies within 14 m of her, its neighbour is in shade (`"sunny"` below 0) and no wide sunny circle covers the hill behind it.
- Judged blind three times: the new light won 13 of 18 comparisons; how well the views read went from 5.5 to 6.3 of 10. Burnt white stays under .01 % of the picture.
- Still open: half way in is close to a tie; the sand near her is still the brightest thing.

## Each fish eats in its own way (28 Dec, feeding thread; Gary: "And how about mouth work. Feeding/emoting etc", "Fish also suck in water to feed")
- What you will see: the snapper swims down, gulps sand and lets it smoke from its gills. The moon wrasse picks off rock and coral and shakes its head. The surgeonfish grazes in rows, nose down. The sergeant major snaps specks in open water.
- HOW: a third key `eats` in `core/m31_school/gaits.json` (mouth, body, water and dust of one bite), played by `fish/eats.gd`. The journey brings the fish to its food; a bite starts only when a ray from the mouth finds something, and the ground stops the mouth.
- For every fish: one that bumps into rock turns away at its own pace; until now it was turned about in a single step.
- Shadows (every fish, the girl): a small fish low over the sand threw none. The soft shadow looked for what blocks the sun with ten evenly spread looks over a 37 cm wide disc, and passed over anything within 7.5 cm of the ground. It now looks thickest in the middle, same ten looks, and misses nothing near the ground (`look/mover_shade.gdshaderinc`). A fish close to the eye (longer than 160 pixels) is a pixel wide in that soft shadow's map, so its shadow flickered as it leaned: it throws the sun's own sharp shadow now (`school_node.gd` _set_apart, `mover_shade.gd` OWN_CAST).
- Fault mended, in the game since fish suck in water (23 Dec): at a bite the ground around could fall into shade in one step. The grains a mouth draws in are held at a pixel's width at least; in the map of movers' shadows, seen from 40 m up, that made each a disc near two metres wide. They are drawn for the eye alone now (`sea_floor_map.gd` EYE_ONLY, `fish/suction.gd`, `fish/sand_cloud.gd`), and their width is right in a flat camera too.
- A fish that snaps specks from open water goes for one you can see (`fish/suction.gdshader` MORSEL).
- Test: `engine/godot/tests/test_eats.gd` (E1 to E7). Numbers and sources: `engine/godot/fish/EATS.md`. `AO_EATS=0` = as before.

## The canyon wall has a way through (28 Dec, rock thread; Gary: "rubble system and holes might make it even better", "I meant like porous surface too if that fits this rock type", "Make sure it's not too noisy. Tasteful. Strong framing.")
- What you will see: beside the dark gap a second, smaller opening at the foot of the canyon wall, with open sand leading up to it. The thin pillar next to it is eaten into pores; the rest of the wall stays calm and its outline is as it was. The three fallen blocks lie to the right, no longer across the way.
- The way through is 2.3 m wide at its narrowest and about 10 m long. It is darker than the gap, so the gap still leads her.
- HOW: `tools/blockout/wall_solid.py` HOLES, PORES, SHUT, BLOCKS. Pores keep out of fresh breaks and out of the opening's edge. `solid_NN_pore.f32` beside `solid_NN_fresh.f32` tells moss where porous stone is.
- Tried and dropped: a square hole high up (a window in a house), evenly spread round holes (cheese), pores over the long ledge (an eye).
- New tool, not used in the game yet: `tools/rock_cast/erode.py`, one erosion for any finished rock (break, wear, dissolve, scour), outline locked.
- Checks: `tests/test_way_out.py` all pass; no open edges; 307,000 triangles (303,000 before). Not timed on the Mac.

## Her hands and fingers swim, in every direction (28 Dec, girl's body thread; Gary: "Her hands and fingers also need to do something when sculling. Right now they are limp", "More movement first", "Right direction. But also for all 6dof swimming too", "Feeling of graceful fingers, tactile", "almost as of they have a mind of their own")
- What you will see: hanging in the water she lays her palms down on it, sweeps wide and tilts them to their way like a blade. Backing away she pushes the water off with both palms, opens wide and comes back edge on. Going sideways both hands sweep to the other side, one pulling in, one pushing out, and her legs cross like scissors. Up, down, ahead and in a turn her palms face the push. Her speed swells with every push, in all directions. Each finger moves by itself, a little after the others, and now and then one tries the water, the thumb rubs along two fingertips, or a wave runs through them. At jet speed her hands steer like small fins.
- Before, she had one stroke for every way: backing away her arms lay still, going sideways she swam ahead with both arms while she slid to the side, at one flat speed, and both hands hung behind their wrists half closed.
- NOW: `core/m04_body/water_ways.gd` (back and side strokes, a scull that goes round and round; `turn_scull.gd` now lets a child say its own path, palm and press); `hand_water.gd` 0.2 (one rule in every way: the palm faces against her way while it presses, firm at the wrist, thin coming back); `hand_rig.gd` (each finger's own share); `finger_mind.gd` (small gestures of single fingers, and fingers that reach for a surface near her palm); m02 `feel_way` (her speed swells with the push). Off: `AO_GIRL_HANDS_WORK=0`, `AO_GIRL_WAYS=0`, `AO_GIRL_MIND=0`.
- Low over the sand and near rock her sweeps stay small, and a hand laid on something keeps its fingers still.
- Her helmet no longer throws her hand aside as a stroke starts in a hard turn: an arm that gives way to it gathers speed as an arm does (`suit_room.gd` GATHERS). The jump was 22 mm in a tick, now 14.
- Built from how swimmers scull and stroke, no recorded clip that the game may use was found: plans/girl_body/turn_scull_dec27/SOURCES.md.
- Checks: new `tests/test_girl_ways.gd` (back, left, right, up, down: speed swells, wrists go against her way, palms face it, fingers open and close, no jerk, hands never mirrored), planted fault `AO_GIRL_WAYS=0`; `tests/test_girl_weight.gd` G9 (hanging and turning), planted fault `AO_GIRL_HANDS_WORK=0`; G8 now measures the drawn hand. Body test at 60 Hz: B91c, red until now, is green; B91d keeps one red. Clipping counted on her drawn skin in every direction: hands never in suit or head. Every other body draws exactly as before.
- Gary, 28 Dec, on the film of all directions: "Looking much better", card "Yes, put them in". Next: her feet the same way, then touching what she passes.

## The First Cave has its stone again (28 Dec, caves and Canyons thread)
- What you will see: the cave's rock is dark, pitted, blue-violet stone as before. For a short time (since PR 809 went in this afternoon) it was smooth and nearly white, like marble.
- ROOT: joining two versions of `assets.lock.json` for PR 809 dropped two lines, the stone's picture and its relief (`canyons/eaten_c.png`, `eaten_n.png`). The fetcher then had nothing to miss ("0 missing"), and the level drew the rock without them. Nothing else was lost: all other files of the old lock are there, byte for byte or newer.
- Guard: `engine/godot/tests/place_files.py` (nightly, one second, with a planted fault) puts together every wall and stone tile the places' records name and asks the lock for each. The night also turns red now when a picture file fails to open; that line it had not looked for.

## The first canyon wall stands at the end of the garden's way out (28 Dec, map thread with the rock thread, PR 809; Gary: "The old one was cleaner and have less artifacts", "Merge if you think it's good enough. It's in the right direction.")
- What you will see: past the arch a real rose rock face rises, one corner broken off with three clean blocks before it in the sand, and beside it a dark gap that opens on the first ledges and corals of the Canyons. Before, the way ended in open water.
- HOW: the garden borrows the Canyons' own walls, corals and sand at their true map places (`profile.json` "ledges" with "from", "forest" with "of"); nothing of it is drawn from far away. The walls are solid rock (`tools/blockout/wall_solid.py`), 22 parts of 15 m, no open edge. `canyon_foot.json` = the sand at its foot.
- Cost at the canyon's mouth: 2.3 million triangles in the picture and 1.4 million in the sun's shadow. The mirror and the looks from above take the borrowed corals over half a metre only, in their coarsest form. Not timed on the Mac.
- Next: holes, porous stone and rubble (rock thread), moss, then a few corals as accents (project files plans/look/SCATTER_RULES.md).

## Every fish moves in its own way (28 Dec, fish movement thread; Gary: "Fish should be able to be identified by its movement alone, each should carry its own motion fingerprint. Right now all the clips you've shown me carry the same movement.")
- What you will see: fifteen fish, fifteen ways to move. The trevally runs stiff on quick tail beats, then coasts. The moon wrasse flies on its side fins and bobs with each stroke. The clownfish waddles and rows, left and right in turn. The sergeant major hovers and jabs up and down on one spot. The surgeonfish flaps from bite to bite and tips down to graze. The hawkfish sits propped on its fins, looks, hops on. The squirrelfish hangs on slow broad strokes, swivels, kicks and coasts. The triggerfish glides with a still body while a wave runs along its back and lower fins, forward and backward. The flashlight fish zigzags, the sweeper shivers nose up, the batfish sways like a kite, the foxface stops dead with its spines up.
- WHY they were alike: one tail wave for all, one way to start, stop and turn for all, and every film on the same course.
- HOW: one record a species (`core/m31_school/gaits.json`: what it does second by second, which fins drive it, how it turns and leans), read by `core/m31_school/journey.gd` and `fish/gait.gd`. Fins work when the fish needs push and rest when it glides. Numbers from papers on living fish where there are any, the rest is marked ESTIMATE: `engine/godot/fish/GAIT.md`.
- Fish that a story moves keep their path; they get their own fins and tail beat. `AO_GAIT=0` = as before.
- Test: `engine/godot/tests/test_gaits.gd` puts all fifteen on one grey body and must name each from its movement.

## Triggerfish and Moorish idol: new eyes and tails; a maker whose fish say what made them (28 Dec, fish maker thread; Gary's card "Put this triggerfish and Moorish idol in the game?": "Yes, both"; "Let the bony fish maker be stable first before moving to eels and other species")
- What you will see: the triggerfish has a golden cap over a smoky iris, a pupil a little wider than tall in a thin gold ring, a calmer tail with broad pale rays and a soft edge, and hardly any of the pale net that lay over its yellow stripe. The Moorish idol has golden flecks before and behind its pupil, and a tail with a softer edge.
- Tails: a record traced off one living fish must say `skeleton.median.caudal.lobes: false`, or the maker's own uneven lobes come on top (they had blunted the idol's tips). The triggerfish's pleats of the first try ("a scallop shell", blind judge) went with `split` .25, `film` .63, rays at lightness 80 on a web of 66, `rays_show` .4.
- STABLE has a pass list (project files plans/handover/stable_bony_fish.md) and a command: `python -m creature_maker stable ../../engine/godot/assets/creatures` says per fish what is missing. Every pack now carries the maker and the record that made it (`creature_maker/made.py`, extras alien_ocean.swim.made, test_made.py), and the records of all 15 bony fish in the game lie in `creatures/maker/records`. Today 0 of 15: they are all made again once the mouths and gill edges are done.
- A rebuild gives the same fish: the batfish's body, coat and fins, built twice side by side, came out equal to the byte.
- Packs: rhinecanthus_aculeatus_nemo r3_dec28 (was r2_dec27), zanclus_cornutus_nemo r2_dec28 (was r1_dec27).

## Each species its own eye: shape and iris (28 Dec, faces thread; Gary: "Fish in real life do not have perfectly round eyes/iris", "If the eyes are too lopsided they might ruin the finding Nemo look. Find the balance", "the iris can add another level of personality and fingerprint to each species", "As long as they don't look copy pasted")
- What you will see, as each fish is built again: pupils that are soft eggs, not circles, and an iris you can tell the species by. The Picasso triggerfish wears a yellow cap over a smoky eye, the hawkfish a white rim in hot red, the snapper dark wedges in gold, the Moorish idol golden grains before and behind the pupil, the moon wrasse blue with an orange rim.
- HOW: records say what is measured or read on living photos; `eye_look/outline.py` HAND (0.5) is how much of the way off the circle the film's hand keeps, one number for every fish. `eye_look/iris_marks.py` grows the marks (record `paint.eye.look.marks`: rim, halo, edge, ring, cap, wedges, flecks, clouds), seeded by the species' name. `look.lip`: the pale edge where clear skin runs over the eye (over 0.35 it is a washer).
- NO TWO FISH ALIKE: shader EYE_OWN turns, bends and tints the iris's marks for each fish and each of its two eyes; the pupil stays.
- A pupil near the iris's edge no longer bends (`eye_turned` does the narrower iris and the turn in one step). This changes fish already in the game a little: far glances go slightly less far.
- Words for 13 fish: plans/handover/living/eye_outlines.json; no fish wears them until its next build. Test: `tests/test_eye_outline.py`.

## The ship's glass has a wall, bends what lies behind it and shows its years (28 Dec, ships thread; Gary: "also the glass needs some love too. 10/10 glass"; "Yes, but thinner"; "Add slight optic refraction/ very slight imperfections")
- What you will see: a clear edge round the glass ball that bends the sand and the sea behind it, with a fine line of light where it begins and where it ends. Before, it looked as thin as a soap bubble. It is drawn half as thick as it is built: Gary's choice.
- Whatever lies behind the glass is a little bent, more towards the edge, and very slightly wavy, as cast glass is. What the casting left is there too: a wide, almost clear joint where the ball's two halves meet, with a few air bubbles as big as a pinhead (Gary: "Imperfections should come from manufacturing.", "Not too much. Just enough .", "Until it’s barely noticeable").
- From her seat nothing bends. From behind, a thin pale arc over her head is gone.

## Sun rays in the world's own light, and gentler (28 Dec, god rays thread; Gary: "I think the color of the God rays should follow the world light", "Perhaps make the rays softer, less strength. But still sharp, no artifacts")
- What you will see: the rays have the colour of the sunlight round them: pale at midday, warmer as the sun goes down, each place with its own tint. They are gentler in the garden, the Canyons and the First Cave, and their fine streaks stay.
- Root: everything the sun lands on gets the sun's colour of the hour and the place's cream (`water_lit_tint`); the rays got a plain white sun at every hour. New `water_sun_hue` (`world_root.gd`), read in `look/god_rays.gdshaderinc` 1.8.0. GOD_RED 0.5: half of the red the eye gives back to things.
- Strength ("glow_beams", an art gain, nearer to 1 x water's own now): garden 6 to 3.5, Canyons 3 to 2, First Cave 20 to 12. The Coral Trees have none and keep their strength.
- Tried and left out: a fixed gold (Gary: "Artificial").

## Her legs ease down when she lets go, and the picture check no longer depends on chance (28 Dec, girl's body thread; three red tests of the night of 28 Dec)
- What you will see: let go of the stick at speed, or turn back in the middle of a kick, and her feet no longer drop 3 to 8 cm from one picture to the next. Everything else is as it was.
- LEGS (`core/m04_body/body_rig.gd`), every body: the stream pressed a let-go shin into its line within one tick, and followed the speed and the way of that very tick. Water moves a boot no faster than a leg does: the press now goes to what the stream asks at one steady speed (SW_LAY_RATE, 3.5 rad/s) and back as fast. A kick she no longer wants runs out over SW_RUN_OUT (0.03 s), its size no longer falls by a third in one tick. An ease over time instead of a speed was tried and left out: with it her feet still stood over her knees as she let go of a cruise (J71 st_shin_max).
- BREATH AFTER EFFORT in case B120 is judged once she has let go, as in B61 (under a kick's wave the breath bends the trunk little on purpose, J71), and as well behind the jets on the body that has them (`exert_jets`).
- LIGHT RING on her backpack (`look/pack_ring.gdshader`): its empty part is glass in the water's light, so it takes the screen's shade like all else; the lit part is a lamp and does not.
- WATERLINE PICTURES (LC1) came out differently from run to run, up to 6.6 in one block, more than the limit of 3. Three causes: the waves' heights reached her bubbles a frame sooner or later as the machine pleased, so a ring opened beside her head at another moment (now `FftSea.wait` for such pictures); the light was written into a fish school while its step was running on another thread (now handed over between two steps, `school_node.gd` _hand_over; `tests/test_game_root.gd` G11 checks both); and edges are smoothed with 16 sample places in turn, counted by every picture the card draws, so the sand bake of PR 847, one hidden picture more while loading, moved every edge a little (up to 4.1 in a block at her pack). `tools/waterline_shots.gd` _same_turn now starts every run at the same turn; planted with AO_WL_DRAWS=5 the views stay the same. STILL OPEN: the nearest rock a fish feels may be another of two equally near ones from run to run (the physics engine's order), so schools drift apart by centimetres over seconds.
- The six are renewed. Two runs, the second with 5 empty pictures planted before it, are within 1.9 of each other. Against the old ones up to 9 blocks of 480 are over the limit of 3 (5.8 at most), all on or beside her and on edges: her new hands (PR 814, 824, Gary's yes of 27 Dec), other bubbles (PR 844), and the fixed turn of the smoothing, which alone makes up to 4.8. Not the backpack, which was in the old pictures already. Before and after: project files `plans/look_refs/girl_hands_dec28/before_after.png`.
- Checks: `tests/test_body_stress.gd` all 123 cases at 20, 60 and 120 a second on the stand-in, 60 on the measured body; the swim's calibration (J71) at 20 and 120; the odd body fails only its 11 known ones; the girl all but B91c and B91d (a rest on the sand, older). Drawn frames: green except B5s, a sideways step on land, red since 26 Dec.

## Into the ship sooner in shallow water (28 Dec, ships thread)
- What you will see: near the beach, with waves shoving her about, she dives beside the ship and sits about 1.5 s sooner. The ship waits for her while she dives instead of sliding in under her, so she no longer has to swim round it twice.
- The camera stands lower while she climbs in, so you see her dive under the ship and come up into it; before, you looked at an empty ship for up to two seconds.

## Fish have no eyelids: the eye and the skin round it move, as on a living fish (28 Dec, faces thread; Gary: "Maybe we should not have eyelids at all", "Let the tissue and eye move around for emoting, more like in real life. Some fish have turret like eyes")
- What you will see: no fish blinks, squints or frowns any more. Its eye turns in quick small jumps and the soft skin round it goes along; in a turn the eyes hold the view and then jump ahead; when it leans they stay level. A frightened or curious fish's eyes stand out a little, a resting one's lie drawn in, and a hard bite pulls them in.
- Each species its own way (`engine/godot/fish/eye_ways.gd`): most fish turn both eyes together (butterflyfish, Fritsches and Marshall 2002), a triggerfish each by itself, a hawkfish too (keepers' reports only). How often and how far the others look is an estimate, said there.
- How: `head_motion.gd` (look, turned, gaze_step, stand), `acting.gd` (STAND in place of LID and BROW), shader `seat_pose`: one field moves the clear ball and the skin, so no gap can open; `eye_turned`: a pupil turned far stays round. No fish has to be packed again.
- Livelier (Gary's card the same morning, "Yes, but livelier eyes"): glances come more often (0.8 to 2.8 s apart, now and then a second one right after), reach wider, and the skin round the eye follows on a soft spring: a little past the mark, then at rest (`head_motion.gd` SKIN_HZ, `put_gaze` packs both into one number). The eyes stir with each breath. S47 measures it.
- In the maker, on no fish yet (Gary: "Fish in real life do not have perfectly round eyes/iris"): `eye_look/outline.py`, record words `skeleton.eye.outline` (the opening) and `paint.eye.look.hole` (the pupil): long, turn, egg, square; from a triggerfish's egg to a shark's slit or an octopus's bar. `eye_look/repack.py` lays them on a finished pack in seconds. A record that says nothing keeps its circle.
- Gone: lids, brows, blinking (24 Dec) and `tools/fish_lids.gd`. `tools/fish_close.gd` AO_CLOSE_HEAD's eighth number is now how far the eye stands out. Test S47 is new.

## A bigger glass ball on the ship (28 Dec, ships thread; Gary: "Can you make the glass dome a bit bigger so it hugs the frame more closely")
- What you will see: the glass ball fills the yellow arch. It is 11 cm wider, the 6 cm gap round it is closed to about 2 cm, and a thin rubber lip lies on the glass. The cabin is a little roomier, the ship around it is the same. Supersedes the ship models assets/vessel/r13 (now r14).
- By day the ship's lamps only glow: they no longer burn the sand and corals round her to white. Dusk, night, the deep and caves are as before.

## The five close fish: new eyes, and the snapper's fringed tail (28 Dec, close fish thread; Gary: "Yes, all fish" on "Give these new eyes to every fish?"; "Snapper tail needs to be more uneven regardless of photo", "More fringes perhaps"; his card "Eyes and fringed tail"; "OK eyes are looking good")
- What you will see: an eye that sits in the face. Soft skin hangs over the ball from above and runs flat on to it below, in the colour of the skin beside it; the moon wrasse's pink bands and the snapper's yellow run on to the iris instead of stopping at a round glass. The snapper's upper tail lobe is clearly longer than its lower one, and its edge is worn as a living tail is: long calm stretches, a few slim nicks, loose rounded ray ends.
- THE RING ROUND THE IRIS is skin under a clear layer, but it was lit by the dome's own lean: its lower half looked down into the green water, a teal crescent under a snapper's eye. It takes the light as flat skin now (`creature_school.gdshader` ring_skin; EYE_GEL.y 1.05 to 0.62 follows: lightness 57 beside skin at 60).
- NOT A RING (blind judge 37: "a washer", "a lens in steps"): the iris lies lower in it (EYE_LOW 0.6), one soft fold where it ends, and the shade at the ball's foot is deep over the eye and light under it (eye_fold).
- THE IRIS LEANS ONLY UP: it leaned down with the dome, and in the calm garden's light its lower half was green up to a hard edge at the middle (surgeonfish, batfish, and a teal crescent on the foxface). In a living eye the dome bends the light from above on to that half. The six fish packed with these eyes on 28 Dec gain it without a new pack. The noon pool hides this fault: look at eyes in the garden's light.
- EACH FISH ITS OWN IRIS (default 0.86, was 0.80): record `paint.eye.look.share` 0.90 bluefin trevally and moon wrasse, 0.88 snapper and sergeant major, 0.86 clownfish. At 0.80 the trevally lost its big amber eye, and the judge liked the old one better. One dark ring colour (`look.socket`) taken out of snapper and sergeant major: a goggle. Their pupils' point 0.12 to 0.05: it read as a dent.
- JUDGE 37 (blind, before that last pass; new v before): clownfish 76 v 50, snapper 63 v 46, moon wrasse 62 v 50, sergeant major 56 v 50, trevally 53 v 60.
- THE TAIL (`creature_maker/fins.py` tail_fringe): record words `paint.fins.caudal.fringe` (0 .. 1, default 0: every other fish keeps its edge) and `worn` (a whole number: which of all the ways it wore); lobes `long` 1.28, `lean` -7, `fork` -10, `blunt` 1. Drawn after Gill's tail in Finding Nemo (film still fish_4), no photo. Judge 36: breaks of 0.16 to 0.2 of a ray looked injured, a point on every strand is a saw; now no nick is a tenth of a ray deep. An edge thinned under alpha 0.4 is drawn as clear glass: a cyan line round the fin. Test: `tests/test_tail_fringe.py`.
- Packs: lutjanus_kasmira_nemo r22_dec28 (kit snap82), caranx_melampygus_nemo r21_dec28 (trev79), abudefduf_vaigiensis_nemo r11_dec28 (serg66), thalassoma_lunare_nemo r10_dec28 (wr45), amphiprion_ocellaris_nemo r17_dec28 (clown59).
- OPEN: living eyes, irises and pupils are not perfectly round (Gary, 28 Dec): the faces thread builds measured outlines, and will overrule the pupil point 0.05 here. The batfish has a jagged dark line round its eye (its pack; new fish thread). Speed on the Mac not measured.

## Softer sunbeams in the First Cave (28 Dec, god rays thread; Gary: "God rays in caves fixed?")
- What you will see: at noon and in the afternoon the beams under the cave's openings no longer burn white, and rock shows through them; before, the strongest stood like solid tubes. Fine rays at the far door are a little fainter. The rest of the game keeps its rays.
- CAUSE: the eye opens in the dark of a place with its own light grid ("deep"), and a beam was lifted by the darkness round it as if the beam itself were not there, up to three times. NOW it opens for the grid's light and the beam's together (`look/god_rays.gdshaderinc` 1.7.0, `god_light_from`).
- Checked: gate, crack, First Cave from both ends, far door, dark door and Chimney at 12:12 and 14:36. No beam stands where there is no opening. `tests/test_god_rays.gd` green.

## Six fish in the film's hand, with eyes that sit in the face (28 Dec, fish maker thread; Gary: "Careful of straying too far from finding Nemo art style", "I think eyes need an upgrade, not just the look, but their surrounding tissue/base", then "Yes, all six" and, for the eyes, "Yes, all fish")
- What you will see: the squirrelfish under the calm garden's roof are a deeper, cleaner red, with yellow side fins that grow from behind the gill cover. The convict surgeonfish and the freckled hawkfish are redrawn the same way. Three new fish are ready for places to cast: longfin batfish (`batfish`), threadfin butterflyfish (`butterflyfish`), foxface (`foxface`).
- THE COAT: one deep colour owns each area, a scale is a shade of its own ground, the back is darker than the belly, the face is plain skin (`film_coat` in plans/handover/handlib.py, after `wear`).
- THE EYES: the faces thread's method, see its entry. A fish packed before 28 Dec keeps its old eyes until it is packed again: the Moorish idol, the triggerfish and the five close fish follow, each shown first.
- Packs: acanthurus_triostegus_nemo r3, sargocentron_spiniferum_nemo r2, paracirrhites_forsteri_nemo r2, platax_teira_nemo r1, chaetodon_auriga_nemo r1, siganus_vulpinus_nemo r1, all _dec28; the first three supersede r2_dec26, r1_dec26, r1_dec26.
- Still rough: a small notch in the lower edge of the squirrelfish's gill cover; faint pastel clouds in the batfish's back fin; white bellies come out very bright in the garden. Not seen on the Mac.

## The ship keeps its scars, in degrees of damage (28 Dec, ships thread; Gary: "Use them together for varying degrees of damage", "How about other parts of the ship")
- What you will see: where she bumps the ship into rock, it keeps a mark for good. A light touch only scuffs the yellow paint, a hard knock chips it, a crash tears it open down to bare metal; more knocks at one place make it worse. Dragging along a rock leaves scratches, fine when slow, deep when fast. Every part outside can be marked: lamps, engines, arch, tanks, belly, back, tail. The tail fin and rubber only turn pale. The glass stays clear. Fresh marks are pale with the reef's lime, which the sea washes off. After 600 knocks 2 % of the coat has lost much; when all 48 places are taken, a crash takes the place of the faintest scuff.
- How, cost and test: engine/godot/CHANGELOG.md.

## The sun's rays take less work (28 Dec, god rays thread; asked by the speed thread: 2.0 to 2.6 ms a frame on the Mac in the calm garden)
- What you will see: nothing new. The rays in the garden's light are the same picture (0.07 of 255 apart on average, at most 31 at single points).
- HOW (`look/god_rays.gdshaderinc` 1.6.0): of all that a look at the light at the surface worked out, only its place changes from look to look; the rest is now worked out once for a stretch of the ray. And at most five looks a stretch, was eight: their streaks keep 93 % of an exact sum's strength toward the sun and 81 % from the side (82 before).
- Checks: `tests/test_god_rays.gd` all green. Not timed on the Mac yet.

## The garden's sea fans and whips swing with the water (28 Dec, garden picture thread; Gary's card on the first film: "Yes, but calmer"; on the calmer film, 28 Dec: "Yes, put them in")
- What you will see: the sea fans and sea whips of the calm garden nod slowly with the swell, from the foot up. Until now they stood still while grass, soft corals and fish moved. They go about half as far as in the first film.
- How: the bending was built on 26 Dec and stayed off, because a swinging net lost its fine edges; that was mended the same day (`tests/test_sway_clock.gd`). A place now asks for it with a number, "fans_swing" in its scene.json: 0 = still, 1 = as far as the water carries them, .5 = the garden.
- Calmer the right way (`look/water_sway.gdshaderinc`, sway_give): a stiffer fan alone would have lost the long slow swell and kept the quick waves, a tremble. Every part of the movement is halved, so it stays as slow and smooth.
- Rough still: the finest twigs of a moving fan are a little softer than those of a still one. Not checked: Gary's Mac, and how it looks while swimming.

## A pair of Moorish idols lives in the calm garden (28 Dec, ecosystem thread; Gary's card "Yes, put them in")
- What you will see: on the sunny right shoulder of the lilac hill two Moorish idols pick in seven cracks, turn about, and between two of them hang in the open water beside the hill, tall fins against the blue. Come softly and one crosses before you while its mate waits behind it; rush, and both go round behind the hill and come back when you are gone.
- How it is built and measured: `engine/godot/CHANGELOG.md`. Their coat is the one in the game today; the next one is still being painted.

## The First Cave's films show the roof's shade again (28 Dec, god rays thread; Gary on the film of her air under the roof: "God rays. I thought that was fixed?")
- What you will see: nothing new in the game, it always had this right. In films of the cave the roof is dark and clean, thin rays stand only under its openings; films of 25 to 27 Dec had white beams in front of the roof and turquoise light all over.
- CAUSE: to save time the cave's film tool hides what is over 30 m from the bed, and with it hid the surface that `rock_shade.gd` draws its picture with (60 m up the beam). That picture stayed empty, so no rock cut the beams. Now it leaves the helpers' own passes alone (`tests/test_cave_noon.gd` `_only_the_cave`).

## Thin rays fan out from the sun, as in photos (27 Dec, god rays thread; Gary: "Better, but I think rays can be better still, check photo references?")
- What you will see: looking up toward the sun under the coral trees, many thin straight rays spread from it over deeper blue, where one broad white cone stood; they shift as the waves pass. Beside six photos (kelp forests, a reef, a mangrove).
- WHY, 1: in a place with its own light grid a beam has two parts: the lit gap, and the streaks the waves draw in it. The streaks kept water's true strength, the gap took the level's whole glow (7.5) and drowned them. Now both have one strength (`look/god_rays.gdshaderinc` 1.5.0).
- WHY, 2: the light at the surface was read in looks half a metre and more wide, so thin streaks melted. Now a quarter metre apart, at most 8 a step (was 3), each overlapping the next: 93 % of an exact sum's strength toward the sun and 82 % from the side, where it was 48 and 41. Test G2 now holds them to the exact sum (its old limit from the side had been found on the blurred picture). More reads cost time: not measured on the Mac yet.
- No gain was added: twice the strength was tried and smeared white over the trunk again. Everywhere else rays get thinner and clearer too, most of all in the calm garden; the Canyons' gaps take half the light they did ("glow_beams" 3 of 6). Test G11.

## The light shafts keep real water's strength (27 Dec, god rays thread; Gary: "Godrays from the film. Check them. See if you can improve and fix artifact")
- What you will see: under the giant coral tree, looking up toward the sun, soft rays round the sun and a clean trunk; before, white patches burned over the bark and jumped from picture to picture.
- WHY: this place makes its water glow 7.5 x (an art gain), and the shafts took the same gain. Glow makes up for light scattered many times; a shaft is light scattered once. Shafts are now as strong as true water makes them unless a level asks for more ("glow_beams").
- SECOND CAUSE: the shade picture knows only the first thing the sun meets. Close behind the trunk the shade's edge was softened as if a branch metres up in the crown threw it, so light leaked onto the bark. Toward the sun the softening now goes no wider than what the eye sees straight ahead allows (`god_rock_cut` `most`). Checked against sun rays traced through the tree outside the renderer.
- Other places keep their strength: the garden and the Canyons name their own number, the lagoon has no gain. Looking almost into the sun, shade edges close by are a little crisper everywhere. `look/god_rays.gdshaderinc` 1.4.0, test G10.

## Her arms, hands and fingers turn her (27 Dec, girl's body thread; Gary on her turn from rest: "arms elbows hands and fingers need to move too. That's where some of the thrust is from")
- What you will see: she rests, you look to the side, she swims off that way. Her outer arm reaches ahead with a high elbow and sweeps the water wide out and back to her hip, her inner hand sweeps in under her chin, and that is what brings her round. Her fingers open for the water, close a little as they press, and her hands flick through at the end into her first stroke. Low over the sand the inner hand stays out from under her.
- NOW (`core/m04_body/turn_scull.gd`): one sweep, started when she is asked to turn more than 14 degrees from rest; it tells the motor how hard the hands push (`swimmer_locomotion.gd` feel_turn), so without a sweep there is next to no turn. As the hands let the water go her strokes steer her as before. As quick as before: a quarter turn is half done after 0.7 s. `AO_GIRL_SCULL=0` = before.
- No recorded clip of such a turn was found that the game may use; built from measured swimmers' hands: plans/girl_body/turn_scull_dec27/SOURCES.md.
- Older root mended on the way: the view thrown the other way in mid turn, she stopped dead within a tick; now the water stops her (`HEFT_STOP`), and her hands jerk less for it.
- A hand resting on the sand lets go sooner when it is wanted for the sweep (`limb_reflex.gd` sweep).
- Checks: `tests/test_girl_weight.gd` G8, at the sand and in open water, both ways: how far each hand sweeps, elbows, palms, fingers, and how much of the turn happens without her hands (under 1 %). Planted fault `AO_GIRL_SCULL=0`. Clipping counted on her drawn skin in nine turns: hands never in suit or head.

## A pair of harlequin shrimps lives at the leaning trees (27 Dec, ecosystem thread; Gary's card: "Yes, all of them")
- What you will see: on the sand between two violet roots, beside the way through the gate, two small purple shrimps share a sea star. The larger one eats: it lifts an arm of the star and tugs. The smaller one walks to the door, looks out, and comes back to it. Swim up softly and he comes to stand between you and her while she eats on; rush, and both shut their claws and back into the hollow.
- Not in: the other stories tried for these trees (a hawkfish on a stub, a father at his eggs). They have no home on today's wood. Not checked: Gary's Mac.

## Her thumb points up along what she holds, and her palm is smooth (27 Dec, girl's model thread; Gary with a photo of his own hand round a bottle: "Palm looks a bit funky still. What if the thumb point slightly up too")
- What you will see: when she holds a bar her thumb lies up along it with its nail in view, as in the photo. Under the thumb the palm is full and smooth: no hollow, no creases. Until now her thumb was bent like a hook and lay straight across.
- CAUSE of the thumb: the bar lay straight across her palm (4 degrees). A real hand carries a bar on the slant, from under the index finger to the heel of the hand, and that alone turns the thumb up. NOW 20 degrees on bars, 12 on control sticks (the thumb must reach the button on top), 4 on thin rods and pull handles, where the thumb closes over the fingers (`core/m04_body/hand_grip.gd` SLANT).
- Her wrist decides how much of the slant she takes: where an upright bar low before her would tip it 40 degrees sideways she takes less, and it stays under 25 (`arm_hold.gd` LEANS). She comes to the bar square and a little low, then settles up into her place, so nothing brushes the edges of a window (`hand_grip.gd` before).
- CAUSE of the palm: moved by joints alone, skin sinks in under a thumb that closes; a real hand has flesh there. NOW each hand has one shape that fills that hollow as the thumb closes and is gone when the hand opens (`tools/girl_light/hands.py` BALL, `girl_model.gd` _thumbs), and the palm's painted lines go flat while she holds something. The artist's open hand is untouched. A round muscle set on top (4 to 8 mm) was tried in the game's own light and left out: it threw a dark ditch under the thumb.
- Also, only for key pictures: grey strokes on her chin in the laugh were folds; the dropped jaw's corner was bent along with her neck. What is neck is now told by her face at rest (`tools/girl_light/newface.py` posed).
- Checks: `tests/test_girl_hands.gd` N14 to N16 with planted faults level, stiff, hollow; on her own skin in 37 thicknesses and three lengths of bar at most 3.0 mm of soft skin is pressed in, on Atlas's real bar 3.3.
- Still open: she does not hold Atlas in play yet, only the ship's controls; the pictures on Atlas come from the picture tool. For a straight wrist he wants to be about 5 cm nearer to her and 10 to 15 degrees nose down. The dolphin ride keeps its one fixed curl of the fingers until there is a finished dolphin.

## Rocks beside the two leaning trees (27 Dec, giant trees and rock threads; Gary: "Need rock work."; in the game on his card of 27 Dec, 22:37 Bangkok: "Yes, put them in")
- What you would see: the two trees of today, untouched, every root in view. To their right a low shoulder of brown rock comes out of the sand beside the way, and behind it a taller one with its fallen stones, at the toe of the hill: together they lead the eye to the gate. Sand has drifted against both, and lies in one soft swell in the gate.
- HOW: two island rocks (`engine/godot/tools/rock_cast/isle_under.py`: rock where it is asked for, none nearer than a metre to a root), `engine/godot/sandboxes/coral_trees/rocks.json`, sand and light grid in `coral_trees_rocks_r7`. Any level can take rocks "beside" it now, also one without a picture's place. Big rocks can be calmer close up ("stones": "pits", "shade") and wear a coat for violet places ("umber"): the canyon's pits lay on them as black specks, and their feet went black under the crowns. Way back: `engine/godot/sandboxes/coral_trees/README.md`.
- Mended in the shared rock skin on the way (`look/rock_surface.gdshader`): the "wide" stone took a rock's own normal as if it stood unturned, so sun and shade came from the wrong side on a turned rock. In the Canyons, where they stand straight, and in the calm garden nothing changes.
- NOT TAKEN: five rocks, two of them right at the feet of the trees (`coral_trees_rocks_r3` to `r5`): they hid the roots that make the trees stand, and pulled the eye down. And an aged version of the trees with bark, dead wood and plants (giants_r4 to r6). Gary, 27 Dec: "Looks like bark. Coral doesn't have bark.", then "Yea I think in the game now was already good". The trees stay `giants_r3`; that work can be read in pull request 822's history.

## A parked ship costs next to nothing (27 Dec, ships thread; asked by the calm garden's thread)
- What you will see: nothing new, the garden only gets lighter for the Mac. The parked ship took as long to work out as Atlas while she just swam past; now about a sixth of that. It still hears her, wakes, bows and turns to her at the same moments.
- Measured in the cloud (394 to 60 millionths of a second a step), not on the Mac yet. Test: `engine/godot/tests/test_ship_thrift.gd`. How: engine/godot/CHANGELOG.md.

## No mirrored tails: the five close fish with two lobes that differ (27 Dec, close fish thread; Gary: "Looks better. But tails are rarely perfectly mirrored."; "All five" on the card "Put the five close fish with uneven tails in the game?")
- What you will see: no tail is its own mirror image any more. The upper lobe is a little longer and ends in a point, the lower one is blunter, the fan hangs a little and the fork sits off the middle, each kind of fish in its own way; and each fish leans its fan slowly to and fro as it swims. The sergeant major's tail is one clear silver blue with round tips, the snapper's has fewer and broader rays, the clownfish's clear edge is a soft film instead of a row of even ticks. The tiny black dot at the foot of the sergeant major's belly fins is gone.
- CAUSE: an outline read off 6 to 13 photos is their average, and an average is mirrored. Measured on 14 living tails: the longer lobe longer by 4 to 9 %, the fan leaning 1 to 8 degrees off the stalk's way, the fork 1 to 9 degrees off the middle.
- HOW: `creature_maker/fins.py` uneven (record word `skeleton.median.caudal.lobes` = long, lean, fork, blunt; values in `creatures/tracer/living/*.json`; false for a trace of one fish), margin_row `turned` (a tail's rays end closer together where the margin turns: a round tip was cut off in straight pieces), TAIL_ROWS (its rows closer together toward the tips), COMB and RIM_WORN (a clear edge: no two hairs alike, its film worn back unevenly); `coat/skin.py` fin_tone (what mottles a coat lies under scales: a dull fin keeps its one hue); `cage/near_fins.py` root_skin (a foot of flesh is never thinner than its fin's web). Motion: `head_motion.gd` fan_lean, `creature_school.gdshader`.
- Packs: lutjanus_kasmira_nemo r21_dec27 (kit snap76), caranx_melampygus_nemo r20_dec27 (trev78), abudefduf_vaigiensis_nemo r10_dec27 (serg65), thalassoma_lunare_nemo r9_dec27 (wr44), amphiprion_ocellaris_nemo r16_dec27 (clown58); they supersede r20, r19, r9, r8 and r15. The snapper gets one more round (Gary: "Snapper tail needs to be more uneven regardless of photo", "More fringes perhaps").
- Checks: `tests/test_tail_lobes.py`, `test_root_skin.py`, `test_living_skin.py`; blind critic beside the Finding Nemo stills: the uneven tail preferred in 5 of 5 pairs (before the last pass on its notes).
- `tests/test_school.gd` S49 reads four times as many points of a flank: with 200 one point more under the gill cover's edge tipped it.
- Mended on the way: `fins.side_ray` took a tail's swing out of its stalk for the tip of its outer ray, so a closely traced tail lost its outer rays; only a turn in over the fin ends a ray now. None of these five had it.

## Her start stands on one rock, and the lilac hill is calmer (27 Dec, garden picture thread; Gary's card 12:36Z: "Yes, both")
- What you will see: at her start the first corals sit on one long rock that rises out of the sand, in place of five small stones set down on it. The lilac hill on her way out has fewer and larger bushes with one large folded coral in the middle. Every sea fan holds on to its rock with a real foot, and near her way a crust spreads from it over the stone.
- 22 corals moved with the new rock, 44 set a few centimetres deeper into theirs, four sea fans moved off an edge or off the sand. 2,130 corals and crusts, none on sand.
- Mended at the cause: a sand drift beside the fine sand of her way was cut off 24 cm high in a row of teeth (`tools/rock_cast/sand_bank.py` 0.8.4: the fine sand is a strip, not a rectangle; it now counts edges cut off in the open and says so); sharp peaks of sand before low rock (0.8.3).
- Rock: `v8_head_crest_start7` by the rock thread (`tools/rock_cast/crests/start7.json`). Bushes v278, folded coral v267, fans v279 by the big corals thread. Supersedes the five ledges at her start and v8_head_crest_start5 and 6, which no scene names.

## Sea fans hold on to the rock (27 Dec, big corals thread; seen by the garden's picture thread, zoomed in at her start)
- What you will see: nothing yet. Where they are placed: a sea fan's stem widens and runs into the stone, and near her way a crust spreads from it over the rock, in place of a flat pink cone with four sides.
- Cause: from 3 m on the foot was drawn as one more twig with four sides, and one ready foot can't lie on every stone. `tools/reef/kit/fan_foot.py` gives all levels a slim round foot; `tools/reef/fan_crust.py` grows the crust on the real stone of each seat within 5 m of her way and names fans that stand at the edge of a drop.
- Pieces: the garden's 16 sea fans as v279; stem, net, origin and solid blocks unchanged.

## Large finger bushes that grew large (27 Dec, big corals thread; asked by the garden's picture thread)
- What you will see: nothing yet. Where they are placed: large violet, orchid and lilac bushes with many arms, where small ones were laid over 2.2 to 2.9 times their size and had a few thick, six-sided ones.
- Cause: the bush maker stopped at 90 cm, and twenty stems from one point starved each other. `hero_staghorn.grow` has `base` and `lobe`; `hero_upright.py` 0.3.0 has the crowns k (mound), l (hill), m (bank).
- Pieces: kf_thicket_k_orchid, l_lilac, m_bluebell _v278, five levels (36,000 / 12,000 / 3,400 / about 1,000 / about 350 triangles).

## Swimming off to the side from rest, she turns with weight (27 Dec, girl's body thread; Gary: "like a drone flying", "Gravitas and weight and sway")
- What you will see: she rests, you look to the side, she swims off that way. Her body now takes a moment to come round, and it turns about her middle: her head goes into the turn while her legs go out of it. Until now her whole body whipped round her head like a compass needle, her boots 80 cm to the side in half a second.
- CAUSE: the motor's place is her eye. Her pitch already turned about her middle (`ATT_PIVOT`), her heading never did; and at rest her steering came on with any strength (1,000 to 2,100 deg/s2).
- NOW (`core/m02_motor/swimmer_locomotion.gd`, `heft`): from rest she can be set turning with about 260 deg/s2 and at most 150 deg/s, about her middle. It fades out between 0.3 and 1.5 m/s: swimming, her turns are as they were. `AO_GIRL_HEFT=0` = before; other bodies are untouched.
- Two older roots of jerks, mended on the way: her waist's bend ran into a hard limit in the middle of every firm turn (`body_rig.gd` `_give`: she now gives into it), and a hand on its fingertips fell flat for one tick before it let go of the sand (`limb_reflex.gd`).
- Her fingertips in the sand: the room for her suit watched only her middle finger, so a hand tipped to one side put its first finger 11 mm into the sand in her first stroke. Now every finger and the thumb is watched (`suit_room.gd` ENDS): 2 mm at most on her drawn skin, and her hand comes up from the sand more softly (worst twitch 9 mm, was 14).
- Checks: `tests/test_girl_weight.gd` G7, both ways, on her drawn body: hips 65 mm out of line in a tick, now 2; boots 165, now 13. Planted fault `AO_GIRL_HEFT=0`.

## A plate coral throws a shadow as finely cut as itself (27 Dec, water and light thread; seen by the garden's picture thread beside the green plates on the way out)
- What you will see: from a few steps away the shadow of a plate, table or shelf coral on open sand keeps its small frills; it had been cut into teeth of 10 to 20 cm.
- CAUSE: such a coral threw the shadow of a shape one or two levels coarser than the one drawn (1,100 triangles for a plate 3.6 m wide). Now it throws the level that is drawn, close by the second (`world_dress/reef_cell.gd` _light_copy). `tests/test_reef_cast.gd` RC6. Not timed on the Mac.
- NOT CURED HERE: the rim of that shadow is still knife-sharp in some spots. That is a fault of Godot 4.7 and 4.7.1: how soft a sun shadow is depends on where in the world the eye is (`range_begin`, renderer_scene_cull.cpp). Mended in Godot 4.7.2.

## The soft light reaches sand and rock higher than its grid (27 Dec, water and light thread; seen by the ships thread as a hard zigzag on the way out's sand)
- What you will see: the sand of the way out no longer turns brown and dark along a zigzag line, and what stands more than 2.6 m over a place's floor has its share of the light from the water.
- CAUSE: the live grid of light points has eight layers up to 2.6 m over the floor. Where the ground is higher every point of a column lies inside it, so materials took it for a crack no light gets into (.35 of the open water's light).
- Now the top layer's points climb onto such ground (`look/reef_light.glsl` HIGH) and count fully only where no point in the water is near. No new cost. `tests/test_reef_light.gd` has a dune 4.4 m high in 9 m of water: 0 to .17 of open light before, .14 to .18 now, 5 % at most from one quarter metre to the next.

## A ringed star coral like the real one, at the domes (27 Dec, big corals thread; Gary: "Why don't you like the ringed coral. Does it not happen naturally")
- What you will see: nothing yet. Where it is placed: a lumpy boulder covered in ringed cups with spokes and soft green animals in them, no scattered rings.
- Cause of the old "stickers": the rings were cut out of a grid in space, so many places on the skin got none. `tools/reef/kit/hero_star.py` shares the coral's own skin out among 2,900 cups and writes into each vertex where in its cup it lies; `look/coral_macro.gdshaderinc` 0.6.0 draws rim, blades and dish from that (UV.y 7 to 10). No new varyings, slots test passes.
- Piece: kf_star_a_salmon_v274, five levels (45,000 / 15,000 / 1,600 / 420 / 90 triangles). Kind "star" in coral_skin.gd and reef_cell.gd.
- Second piece kf_star_b_peach_v277 for the seat at the domes (1.656, 0.578), swells of uneven size, larger cups with paler rims (Gary 27 Dec, on the smooth dome: "Ringed coral was better").

## The garden's light has a sunny side, its corals a skin with a fine grain (27 Dec, garden picture thread with the light and big corals threads; Gary: chose "Yes, both" on "Put the new coral skin and its softer light in the next garden?", 27 Dec 11:21Z)
- What you will see: in the calm garden corals and rocks are round: bright where the sun falls, darker and deeper in colour on the other side. The pale line along every coral's outline is gone, close corals carry a fine grain. Lumpy domes keep their rings (Gary, on a smooth one: "Ringed coral was better"), and the brain coral sits on the rock. Other places look as before.
- WHY: Gary, 26 Dec: "In these shots the corals look like one of those 3d models of Microscopic cell organisms", "Perhaps the world lighting". Soft light from below was as strong as from above, and the corals' coat glowed along every outline in sun and shade alike.
- LIGHT: `world_dress/light/calm_garden.json`: sun base 2.35, fill .74, "fill_form" .8, "floor_sun" .35, "gap_dark" .5, "sand_seam" .5, "shade_water" 1, "coral_lit" .6, "coral_grain" 1. "coral_lit" and "coral_grain" are a level's numbers (test T25), 0 where a level says nothing.
- MENDED ON THE WAY: black dots (the coat's thickness belongs inside its law), jade spots on pale mints (light through the tips passes the coat), milky shade (the water's light only where little other light is left), jagged dark edges round lumps (bumps go flat where the sun leaves the round), sooty lines under the brain coral's ridges (the wall turned from the sun gets the light of the sunny wall across: `coral_groove` in look/coral_life.gdshaderinc).
- CORALS: a violet pair and a mint dome before the pink leaf coral, eight corals turned, seated anew or out. 2,109 corals, none on sand.
- JUDGED blind twice (`next_round_dec25/round87/README.md`): 9 of 10 votes for it in five places, "cells" 3.7 against 6.3 of 10.
- BALANCE (Gary: "Yes find the right balance"): 2 to 6 % darker than the light before it, measured at the same moment (`round88/README.md`); two more blind judges, 4 of 4 votes for it.
- TOOL: `tools/blockout/level_stills.gd`: "rest" lets the soft light spread before a picture is taken, "live" takes one more list without loading again, a look without a light of its own gets the level's back.

## The ship picks her up, and its cabin has a back (27 Dec, ships thread; Gary: "Are you happy with the current sub")
- What you will see: she asks to get in and the ship glides to her. In deep water she sits 3 to 5 seconds later, from every side (it only waited, and took 6 to 10). The view stays calm behind the ship while she climbs in; it dived at the glass and out again, twice.
- THE BACK OF THE SOFA, which one looks at all the time, was a plain pale slab. Now a dark shell carries the pale cushions from arm rest to arm rest, pressed in softly behind each place.
- THE WATER TANKS, from behind, looked like two eyes: a metal valve stood in the middle of each round white end. The ends are plain now; the water comes in low on the tanks' flanks, as in a real boat.
- CALLED OVER THE DOMES the ship could stop 4.6 m above her, out of reach. Now it feels its waiting place out first and stops 1.6 m above her.
- HER HAND ON THE BUTTONS: it stood on edge with a sharply bent wrist and the fingertip sank 9 mm into the sonar. Now each hand comes in at a slant from its own stick, the fingertip lies on top, the wrist is nearly straight and she still sees the button.
- MODEL: `assets/vessel/r13` supersedes r11. Near 77,114 triangles, middle 30,925, far 10,812 (limit 78,000). Speed on the Mac is still not measured. How it works: engine/godot/CHANGELOG.md.
- Checks: `tests/test_sub_play.gd` with the finished girl (`AO_GIRL_BODY=girl`; faults waits, close), `tests/test_ship_comes_garden.gd`, `tests/test_sub_garden.gd`, `tests/test_sub_model.gd`.

## Her hands rest on the sand, not in it (27 Dec, girl's body thread; Gary: "Ensure no clipping before merging", "careful of thumb clipping")
- What you will see: when she sinks to the sea floor and lays her hands on the sand, they lie on it, palms flat, a little wider apart than her head, and stay where she put them while she looks around. Until now they went up to 31 cm into the sand.
- CAUSE: her reflex laid the palm on the sand rightly, but it knows a slim body. The step after it (`core/m04_body/suit_room.gd`, room for the thick suit and the big head) turned the arm out of the way of her chin, downwards, and knew nothing of the ground.
- NOW that step knows the ground or rock by each hand (`ground`, from `actor_rig.gd` _by_her_hands): an arm near it gives way along it, a palm stays as high and as flat as the reflex laid it, no fingertip goes in, and a palm that rests keeps its place.
- Checks: `tests/test_suit_room.gd` has a new part "at the sand" (S1, S4, S5, S6, S7) and a planted fault `--sink` (282 mm). On her drawn skin, resting, turning and creeping along the sand: 12 mm at most for a moment at two fingertips (3 mm with her new hands), was 312.

## In a narrow place the camera comes close behind her (27 Dec, girl's body thread; Gary: "This camera work is a product of thalassa. Camera is supposed to zoom in in tight spaces especially tight hallways for cinematic effect")
- What you will see: where the walls close in, a hallway, a crack in the reef, between sea fans, the camera eases in close behind her and the view narrows a little; when it opens up again the camera goes back out. It always stays behind her. The sudden jump at her head between sea fans is gone.
- CAUSE: Thalassa's camera had this zoom (`cinematic-camera.js`, "context-aware intimate ease-in for hallways, doors & tight caves"), but the port of 27 Nov had left it out. In a hallway 1.5 m wide the camera stayed 2 m back; between fans the arm was only cut as by a wall, 2 m in a tenth of a second, down to 0.2 m from her eye.
- NOW, `core/m03_camera/nocut_camera.gd` TIGHT PLACES: Thalassa knew its narrow places by name, here she feels them: lines to all sides and up, where she is and where she will be in 0.45 and 0.9 s. One wall alone does not count. The arm eases to 60 %, the view 4 deg narrower (Thalassa's number). What still comes between them draws the arm in early, at 1.8 m/s at most. Nearer than 0.85 m the lens rises over her back and looks down along her instead of going into her hair.
- Swimming and on foot (profile key "close"). Ships, rides and first person as before. AO_CAM_FORESEE=0 = the camera before.
- Checks: `tests/test_camera_reef.gd` (new, 13 ways: hallway swimming and on foot, one wall, slalom and woods of fans; the camera before is the planted fault: 18.9 m/s and no zoom), `tests/test_camera.gd`, golden camera and golden swimmer.
- `tools/girl_film.gd`: pictures that are not saved no longer make the sea work out its waves (0.8 s each on a cloud machine): a film of single pictures takes 40 s, was 4 minutes and more.

## Her hands are an artist's, and they move like a hand (27 Dec, girl's model thread; Gary: "Broken thumb", "Ok you can use it but careful of thumb clipping", "Stress test with hand holding various grips", "And elegant hand and fingers motion")
- What you will see: a soft, rounded child's hand with a straight thumb. She opens it a little wider than the thing before she takes it, closes it finger by finger from the little finger to the index finger, the thumb last, and lets go the other way round. Now and then a finger lifts and lies down again while she holds on. While she swims her fingers trail one after the other.
- THE HAND is "Hand Low-Poly Stylized VR (Rigged)" by OKgamedev (CC BY 4.0, must be named: `assets/girl/light/CREDITS.md`). `tools/girl_light/hands.py` puts it on her with joints found in its own fingers. Supersedes MakeHuman's child hand (`hand_child.py`, `hand_source.npz` are gone).
- CAUSE of the broken thumb: that hand hung on joints whose thumb rests bent, and poses bent it again. A hand and its joints belong together; `girl_bind.json` now says for this hand where the joints rest (`bones`, `hand_rig`) and where the palm's skin is (`palm_skin`).
- HOLDING, `core/m04_body/hand_grip.gd`: a bar lies as deep as her palm's skin lets it, each finger's knuckle bends so that all three bones lie on the thing, neighbours step aside for each other, and the thumb is kept out of fingers, palm and thing in one search, which also finds its way round the thing. New kinds "fist" and "point". It is worked out beside the game while her arm is on its way (`arm_hold.gd`), so no picture waits for it.
- MEASURED on her bent skin (`tools/hand_moves.gd` for the way there and back): twelve grips from an 8 mm rod to a 52 mm pole: fingers press each other by 1.1 mm at most while she holds (1.8 mm for a moment on the way), her palm gives way to the thing by 2 mm at most, and her thumb stands no more than 1.2 mm in it, on the whole way there and back. Bars of 37 thicknesses from 20 to 56 mm: her thumb 2 mm at most. On a bar that is both short (128 mm) and thicker than 43 mm its soft root is pressed by up to 3.3 mm; nothing in the game is like that.
- HER THUMB AND A BAR: before the thing comes into her hand the thumb moves out of its way, and closes round it last. A bar stands on feet: her hand sits a little lower on a short bar and the thumb stays off the foot (`hand_grip.gd` slide, FOOT). The soft skin round the thumb's root is now known at 32 places instead of 4 (`girl_bind.json` hand.thumb.web); too few of them was why the thumb's middle joint went 6 mm into some bars. Guarded by N12 and N13 of `test_girl_hands.gd`.
- LOOK: dirty dark streaks between her fingers from close were the screen's shade in slits a few pixels wide; hands leave most of it out (`girl_light.gdshader` fold_soft).

## Tools: her padded suit, child's hands and backpack on a key picture's film model (27 Dec, girl's model thread)
- Nothing changes in the game. `tools/girl_light/key_suit.py` and `tools/girl_pack/pack_film.py` dress the fine film model of a key picture like the girl who is in the game since PR 793, so the garden's meeting picture can show her as she is today. How: README of both folders.
- `key_look.json`: the wide open eyes that Gary refused on 26 December are gone; brows and smile a little gentler. Supersedes the look of the sixth picture package.

## The Moorish idol joins the fish (27 Dec, fish maker thread; Gary: "Still looks like a toy/plastic", then "Better. Merge only when stable")
- What you will see: nothing in a place yet. The Moorish idol (`moorish_idol`) is ready for places to cast: scales one can see, a body that shades from back to belly, clean black bands and a thin white line under the cheek, a taller, more swept shape than life.
- WHY IT LOOKED LIKE PLASTIC: no visible scales, back and belly equally light, one flat black, no tone of its own. The cure is written down for every fish (`wear` in plans/handover/handlib.py); marks may now say `living: {clean: true}` (edge as drawn, living tones inside, `coat/pigment.py`).
- `zanclus_cornutus_nemo` r1_dec27 (new). Tails: no ridge mesh on a tail's sheet, broad rays that pale from the root up; a tail whose coat draws its own edge says `hem: 0`.
- Its back and lower fins let the sun through where they are yellow and white, black bands stay black (`fins.py` INK_LETS; check S45 failed on the first build).
- Still rough: the black on the fins is plainer than on the body. Not seen on the Mac yet.

## Living tails for the close fish: new snapper, trevally, sergeant major and moon wrasse (27 Dec, close fish thread; Gary: "Tails need to be better too. Not quite happy with some fish tails including snapper", then "All four" on the card "Put the new snapper, trevally, sergeant major and moon wrasse in the game?")
- What you will see: tails that are soft fans of many fine rays with a thin clear edge, no longer flat cards with a comb of dark grooves; they bend as they beat, the upper lobe leading and the middle trailing. A snapper with nearly white stripes between dark violet lines over deep orange, a warm yellow tail and brown and white lines on its belly. A trevally whose tail runs from silver along its front edges into blue, with black specks of many sizes and a clear side fin.
- Packs: lutjanus_kasmira_nemo r20_dec27 (kit snap71), caranx_melampygus_nemo r19_dec27 (trev71), abudefduf_vaigiensis_nemo r9_dec27 (serg60), thalassoma_lunare_nemo r8_dec27 (wr38); they supersede r19, r18, r8 and r7 of the same day. The clownfish keeps r15.
- HOW: `creature_maker/fins.py` tail_open, tail_lines, tail_strands, TAIL_HEM (automatic for every tail and the soft part of back and belly fins), record words `split`, `lead ... to`, `flecks ... vary`; no ridge mesh on a tail's sheet (`cage/near_fins.py` TAIL_RODS, fish maker thread). Motion: `creature_school.gdshader` tail_wave; a ray keeps its length and turns by at most TAIL_BEND (`tests/test_tail_ray.gd`; in a hard start the lobes had rolled over).
- Skin that goes in under a gill cover stays under it (`cage/near.py` _under): it stood out as a grey slot in the snapper's cheek.
- A belly fin's foot of flesh is its fin's colour by its upper edge (`cage/near_fins.py` FOOT_GOES): a sergeant major's belly fins stood on a white stump. A gill cover keeps its place when the skin behind it is drawn in (`cage/near.py` _drawn tells the two sides apart by the way along the skin): half the cover had been pulled in under itself, and the body's skin came out through its lower edge.
- `SunMap.held_time` and AO_CLOSE_SUN hold the garden's gaps of sun still, so that two pictures can be compared.

## Fish eyes: an eye that sits in the face, not a lens laid on it (27 Dec, faces thread; Gary: "eyes need an upgrade, not just the look, but their surrounding tissue/base", "Careful of straying too far from finding Nemo art style")
- What you will see once a fish is packed again: soft skin lies in over the ball, a little brow above and next to nothing below, with a small corner toward the snout; the iris is narrower and sits a little low; round it runs a ring in the skin's own colour, so a dark face bar runs on to the iris instead of stopping at a round glass. Nothing changes in the game before a pack is made and shown.
- THE SKIN (`cage/near.py` orbit_skin, ORBIT_*): the close mesh's skin is raised and drawn in round each eye, more above than below (one height all round was a rubber ring). Record eye.soft: 1 = as on living fish, 0 = none.
- THE RING (`blender/export_glb.py` socket_ring, extras eye.dome.socket_ring; shader eye_ring): the coat's colour at 24 turns round the rim, in the pigment and the warm shade the skin beside it has. The glass's milk and mirror lie quieter over it. Record paint.eye.look.socket still says one colour instead.
- THE IRIS (`ao_style.py` iris_share 0.96 to 0.80, living ones 0.65 to 0.8; record paint.eye.look.share): it ends sooner and lies lower (shader EYE_LOW); the pupil keeps the size read off the living fish.
- LIDS: the upper one goes over the lower one, and a lifted brow no longer stands up as two horns from the front (LID_LIFT, LID_LEAN).
- `tools/fish_close.gd`: AO_CLOSE_HEAD takes how far the lids are shut as its eighth number. Test: `tests/test_orbit_skin.py`. Looked at on six fish: clownfish, snapper, surgeonfish, batfish, butterflyfish, foxface.

## Fish faces: no black cut at the gill, a jack's jaw plate (27 Dec, faces thread)
- What you will see once the close fish are packed again: a clownfish breathes without a black line flashing in its white band; a bluefin trevally's jaw plate reads from the side again.
- Gill (`cage/near.py` UNDER_COVER 0.009 to 0.016, UNDER_FROM 0.032 to 0.045): the body's skin runs further in under the gill cover, so a deep breath uncovers skin, not the dark inside. Dark seen on a full breath, clownfish: from the side 1187 to 17, from a little behind 4561 to 340 (pixels of one measured picture); less on sergeant major and trevally too.
- Jaw plate (`face.py`): record mouth.plate_edge = how deep the fold is where the plate slides under the cheek (1 = as before; trevally 1.7: at 2.5 its front was a dark stroke over the lips, a second mouth).
- `tools/fish_close.gd`: view `gill`, the gill opening from a little behind.

## The small ship is a new ship: the observer, with a fish tail and a clear view ahead (27 Dec, ships thread; Gary: "chassis obstructs the view when driving", "just the front part of the ship, between the flashlights", "maybe a seamoth type kind of chassis", "figure out how the engines should work/steer and how the flashlight would work too with the ball. one unified system", "10/10 glass"; he picked "3: Fish tail", then "Refine the tail to make it less angular, softer shapes", "raise bar as high as you can")
- What you will see: a glass ball held by one leaning yellow arch; at each side one axle carries an engine and a lamp; behind, a short strong body that ends in a sea green fish tail with yellow ribs; two white water tanks as feet. Nothing stands between the lamps: from her seat the ship covers none of the view ahead.
- ONE SYSTEM, `core/m09_vessel/ship_body.gd`: where she looks the lamps go first (nine tenths of the way in 0.2 s), what her hands ask the engines answer (they tip up, down and backwards, the outer one pushes harder in a turn), and the tail lies into the turn like a rudder, moved by two rams one can see. Every part has weight: nothing jumps, the tail runs past a little.
- THE WAY IN is through the floor: a round lid of glass and steel, hinged at its front edge, stands open while she comes, and shuts flush with the ball behind her. The way slants down and back (`door_way` in small_sub.json). Handholds and a clear way of 82 cm, measured with her pack on.
- SHE SWIMS THERE THE SHORT WAY: `core/m09_vessel/round_hull.gd` lays the free water round a hull out once and is asked while she swims. It replaces three fixed legs that sent her out and back twice beside the broader hull (11 s, now 5).
- GLASS: `look/ship_ball.gdshader` (from outside: its rim mirrors the water like the edge of an air bubble) and `ship_ball_within.gdshader` (from inside: nearly nothing, except near the rim). Lamps: seven real lights in a bowl, `look/ship_lamp.gdshader`. At dusk, at night and in the deep a warm light under the arch and a small one on the dash; at night her eyes keep more colour in lamp light (`world_root.gd` lamp_eye). At night and in the deep the lamps light the sand up to about 20 m ahead (`vessel_rig.gd`: a lens that spreads the light evenly, `spot_attenuation` -1; before, they lit only themselves).
- THREE WHEELS in the arch turn the ball (were two in the deck). Depth gauge to 200 m, the ship's depth. Atlas's dock sits on the arch, further back and lower.
- CLIMBING, the sofa's back hid her: the ship's camera goes down behind her only half as far as she looks up (`nocut_camera.gd` climb_follow, 0.94 for all else).
- MODEL: `assets/vessel/r11` supersedes r8 (r9 and r10 were never merged). Near 76,042 triangles, middle 30,414, far 10,610 (r8: 63,495, 25,837, 8,949; Atlas beside it 92,000). SM1's limit is 78,000. Speed on the Mac is not measured yet. Builder `tools/small_sub/` (README there), ship and Atlas now share `tools/atlas/parts.py` and `skin.py`.
- Checks: `tests/test_ship_body.gd` SB1 to SB7 (faults late lamps, stiff engines, wrong rudder), `tests/test_sub_model.gd` SM11 and SM12 (fault sofa), the others with the new hull; `tests/test_sub_garden.gd` at the new waiting place.

## Open sand without shade that nothing throws (27 Dec, water and light thread; Gary: "What's causing the dark shadows on the sand"; Gary's "Yes, put it in" 27 Dec 13:45 Bangkok; the garden's light asks for it with "cloud_sand": 0)
- What you will see: on open sand no more soft dark patches with nothing above them; the drifting shade stays among the corals and rocks, and sand is dark only where something stands in the sun.
- CAUSE: the sun map's broad gaps ("clouds" .84), put in on 25 Dec so that one coral group stands in the sun and the next in shade, went over bare sand as well. With them off every patch goes; without cast shadows or "shade_deep" all stay.
- New level number "cloud_sand" (`adapters/godot/sun_map.gd`, 1 = as before, 0 = none on open sand). Where the rock stands comes from the places' own stones above the sand (`SunMap.stand`), so a new layout needs nothing. Test T23.
- The two tall red fans at her start stand in the sun at every moment (a "place" of the garden's sun): the drifting shade lay on them 45 % of the time and made them wine red. Test T24.

## No more zigzag of dark squares under a fast ship (27 Dec, water and light thread; seen by the ships thread, cause read by the rock thread)
- What you will see: from the moving ship the shade on the sand stays soft; no squares 0.7 m wide, brown on one side and blue on the other.
- CAUSE: the bounced light's grid (`adapters/godot/reef_light.gd`) moves on with the eye, and began its round anew at each step. A round takes 16 pictures, so at a ship's speed none was ever finished, and the rows that came in empty were read as cracks no light gets into.
- Now a round is finished before the grid moves, and materials let go of the grid before its empty rows (global `reef_light_rim`): the open water's light stands there until they are filled. At rest nothing is different. New test `tests/test_reef_light_moving.gd`.

## A real dock for Atlas, a ball that stays level whatever the ship does, and the ship comes when she calls (27 Dec, ships and companions threads; Gary: "Need a proper functional docking mechanism for atlas body", "Where is the parts/mechanism that allows for it to act as gyroscope. Also add some lag/imperfections so it feels more grounded:diegetic", "Maybe atlas can also attached like a gimbal system that allows almost for 360 motion"; then, on the film: "do we need a gyroscope at the back? Risk of too much noise", "Docking should feel more responsive and snappier", "Stress test the glass dome with 6dof footage", "how would first person look like in the glass dome")
- What you will see: on the ship's lid a dark turning ring; two arms swing up when Atlas is called, he lands on two sprung rails, they close on hubs in his flanks, a pin locks, his wings fold and he is lifted free: about 2 seconds from his first touch. From then on he turns all the way round and tilts (60 degrees down, 30 up). Through the gap in the driver's seat one sees her backpack.
- THE LAG HAS A CAUSE: one shared piece, `core/m38_mechanism/drive.gd` (a motor that sticks and starts late, teeth with play, a load that runs past and settles), moves the dock's ring, tilt, lift and arms and the glass ball. `core/m09_vessel/cradle.gd` holds the ball level with it: in a dive the ball leans about 3 degrees with the hull, swings 2 past level and rests, seldom quite; its low weight swings when the ship speeds up, brakes, turns or hits something.
- THE BALL TAKES ANY TURN: the hull's turning is added up tick by tick (`hull`), no longer read as an angle that jumps when the nose goes over the top; the wheels roll by what the glass really did (`rolled`). Turned right over in all three ways at once it stays within 2 degrees of level. `tools/tumbling_sub.gd` + `STRESS=`, `PLAN=` in `tools/ship_look.gd` film it; the game itself still dives 43 degrees and leans 26 at most.
- FROM HER EYES: the seat stays level, so in a steep dive her own lap and dashboard filled the picture. `vessel_rig.gd` OVER, LOOKS, BENDS: as she steers down she bends forward and looks over the dashboard, and her gaze goes half as far down as the nose. Her pack has room in the backrest (`cabin.py` PACK), as in a fire engine.
- THE CHANGE TO HER EYES: her head was gone from the first moment, while the camera still stood 4.8 m behind the ship. Now it goes only when the lens is within 0.45 m of it (`camera_rig.gd` HEAD_FAR, `game_root.gd`), and comes back the same way. `test_sub_play.gd` "hands" checks it (fault early).
- `vessel_rig.gd` `cabin()` is now the swinging ball (was: exactly level at once). Everything that rides in it asks `cabin()`: her seat, hands, dials, the camera from her eyes, the air round her hair. The water in the way in now belongs to the hull's ring.
- The dock: `tools/atlas_dock/`, `adapters/godot/atlas_dock_rig.gd`, `core/m39_companion/atlas_dock.gd`, models `assets/atlas/dock1`.
- SHE CALLS IT FROM OUTSIDE: hold the companion button (D-pad left, Q) in the water and the nearest ship comes: two flashes, then it looks for its way over a map of heights it feels out (`core/m09_vessel/ship_comes.gd`), keeps to it, slows beside her, stops within her reach with room to get in, and bows. When it cannot reach her it comes as near as it can and shakes its head. Atlas, if he is with her, passes the call on.
- Checks: `tests/test_cradle.gd` L1 to L9 (faults stiff, weightless, slips, flips), `tests/test_drive.gd`, `tests/test_ship_comes.gd` C1 to C7 (faults straight, blind, coarse), `tests/test_ship_comes_garden.gd` G1 to G8, `tests/test_sub_play.gd` "drive all ways" (faults rigid, loose), `tests/test_sub_model.gd` SM9 to SM11 (faults off, dash).

## The garden starts without a stutter; the crossing surgeonfish come nearer to a slow swimmer (27 Dec, animal thread; found by the garden's thread)
- What you will see: no hitch in the first moment of the calm garden (the surgeonfish school took 64 ms of the first tick, now 0.02: it is made ready while the garden loads, `blockout_graze.gd` plug_ready).
- Swim in slowly and the school crosses closer before you, so that its stripes read again: her new, higher camera had made them smaller. Before a faster swimmer it crosses a good second earlier, so no timid fish takes fright and scatters the rest (`core/m35_lives/graze.gd` EASE, BERTH; the garden's `graze.cross.ahead` 3.2). Tried against eight different schools.
- `tests/run_grey_graze.sh` and `run_grey_dwell.sh` run two gardens at a time and say so when one is broken off for lack of memory.
- Not checked: the Mac.

## The two leaning trees grow anew (27 Dec, giant trees thread; Gary: "Yes, put them in")
- What you will see in the Coral Trees: the gate beside the hollow giant is now two different trees. The tall one is a wrung rope of indigo strands with gold ones climbing it, a windblown crown in tiers, and long roots behind her that hold her like stays. The low one bows over: plum wood, a round coral red crown, thin strands hanging in locks, two braided roots let down from her limb. They touch once, at the crossing. By night their tips, young strands and small patches on the trunks glow blue-green. The gate, the window above the crossing and the way behind the hanging strands are free to swim.
- HOW: `tools/reef/kit/giants/sisters.py` (the kit of the hollow giant, two records, a palette for each). `giants_r3` = both trees with the forest's new light grid. Way back: `engine/godot/sandboxes/coral_trees/README.md`.
- ALL FOUR GIANTS: the pale velvet on their skin stays an outline now (`velvet_max` in `look/giant_coral.gdshaderinc`). It had covered whole limbs seen along their length, pale and smooth, without skin or polyps.
- Small corals sit on the two trees' wood only, none on the sand round them, so there are fewer at their feet than before.

## The jets on her backpack belong to her swimming (27 Dec, girl's body thread; Gary: "you can move on to how thrusters fit into swimming. Good seamless transitions")
- What you will see: press the button and her last pull runs straight on into the jets: the petals open, one good kick, then her legs rest, her body is long and her hands, a little out, steer the turns. Two frothy streams stand behind the pack. Let go and she rides on for a moment and takes the next stroke out of that ride. Half pressed she keeps stroking and the jets help. She breathes harder on the jets and calms down after them.
- BEFORE: the boost was a dolphin kick nobody saw a reason for; the jets on her back turned, but pushed nothing. Now they are the thrust: `swimmer_locomotion.gd` JET_*, _jet_step(); top speed 5.0 m/s and the time to reach it as before, but the push swells and eases (at most 6.9 m/s2, was 19.9), and strokes never stop for a gap: at the change she is never slower than her ride.
- BODY: `body_rig.gd` AS_JET, AS_EASE (a stroke's pace changes gradually, a pull that has begun is finished, hands on their way forward turn back), JET_RUDDER (hands steer), JET_BREATH, JET_PANT (while she gets her breath back her hands scull faster too).
- WATER: `adapters/godot/jet_wash.gd`, `look/jet_wash.gdshader`: one tube of froth for each jet, laid along the way its water took, so it bends in a turn. Made for any ducted jet (Atlas and the ships can use it). `bubbles.gd` _jets: a puff as they light and a fine thread of bubbles from each. `girl_pack.gd`: petals and fans follow the motor (`jet`), nozzles().
- Only the finished girl. AO_GIRL_JETS=0 = the way before. Bodies without a pack still kick.
- SLEEVES IN A HARD TURN: `suit_room.gd` MOST: the turn that keeps a sleeve clear of her head is never faster than 8.5 rad/s (an elbow moved 47 mm in a tick when a turn caught a stroke at the wrong moment, now 35; nothing presses deeper).
- WATERLINE PICTURES (LC1) renewed once, for her new swimming, slimmer suit and backpack, all already approved: only the blocks at her changed (20 to 33 of 480), the water did not. Before and after: project files `plans/look_refs/girl_jets_803/before_after.png`.
- Checks: `tests/test_girl_jets.gd` J1 to J8 (planted fault caught). `tests/test_body_stress.gd`: new case B120 swims with the jets under every tick rule; B20, B70 and B101 judge the sprint KICK, which her jets replace, so they now run with the jets off, their limits unchanged. Film: `tools/girl_garden_film.gd` TOUR=3.

## A coral skin that no longer looks like cells, switched off (27 Dec, big corals thread; Gary: "In these shots the corals look like one of those 3d models of Microscopic cell organisms", "Perhaps the world lighting")
- What you will see: nothing yet. With the switch on, close corals carry fine even bumps, the lumpy domes lose their ringed cups, and no pale edge runs round a coral within 2 m. From swimming distance hardly anything changes.
- `look/coral_life.gdshaderinc`: a level's "coral_grain" (0 = today's skin, 1 = new) and `life_grain_m`; "coral_lit" from the light thread's d282997a (use .6 with its soft light with a side). No new varyings. Blind judge, new skin and light against today: cell look 4 to 9, real coral 6.5 to 3; its notes (bumps too steep in the shade) are worked in since.
- Joined with the light here: the coat's share rides in `v_skin.y`.

## Light with a sun side (27 Dec, water and light thread; Gary: "for the microscopic look I don't think it's the model. Perhaps the world lighting"; in the calm garden since Gary's yes of 27 Dec 11:21Z, no other place asks for it)
- What you will see: corals and rocks with a clear sun side and shade side; deep hollows keep a little of their own colour (bare rock: blue green), not black.
- ROOT: the soft light from the sand (all bare and in full sun, to the horizon) was as strong as the light from above, so shade had no side. And the corals' coat of fuzz made a dark middle and a pale edge in sun and shade alike.
- New level numbers "floor_sun", "fill_form", "shade_water" (left out = as before, tests T21, T22), and "coral_lit" for the corals' coat (left out = as before, T25).
- Tried for the garden: floor_sun .2, fill_form .8, shade_water .6, fill .35, shade_white .6, sun base 2.4, life_lit .6. Two blind judges preferred it in three views of three (before shade_water).
- `tests/test_net_cells.gd` knows the net's newer numbers again. The corals' "gap_dark" uses no slot of its own (31 on a Mac).

## Corals and stones sit in the sand, and the gaps between them go dark (26 Dec, water and light thread; in the game with the garden's new light)
- What you will see: a soft warm dark seam round the foot of every coral, stone and animal on the garden's sand, in full sun too; between and under corals the shade sinks into each coral's own deep colour.
- ROOT: the screen's shade (CORTAO) dimmed the soft light alone, and the sun is most of what lies on this reef, so a gap stayed as light as its rim and sand met a foot in a knife line. Under water a good part of the sun comes scattered from all round it: a closed-in spot gets less of that, too. `look/reef_light.gdshaderinc` sun_in, read by the sand, corals and rock from the shade that is there already. No map, nothing baked.
- New level numbers "sand_seam" (garden .75) and "gap_dark" (garden .92), everywhere else 0 = as before. Test T19. Pictures under .2 bright: pink ledge 1.8 % to 4.4 %.
- BUILT, NOT USED: soft distance (`look/agx_post.glsl` far_soften, level numbers "far_soft" in degrees and "far_soft_from" in metres; 0 = off, everywhere). Four blind judges in two rounds, from 9 m and from 16 m on: far reefs lost branches and colour, "mush". The garden keeps its far reefs crisp, and the Mac is spared 12 looks a pixel.
- The wide bright patch overhead half way in was one flat white with a torn edge: now softer, with ripples inside ("under_top" 2.8, "under_inside" .7, built on 25 Dec, switched on now).

## Every coral of the calm garden grows on rock again (27 Dec, garden picture thread with the big corals and rock threads; Gary: "Corals are growing on the sand bed again n they aren't supposed to do? Early work had slabs to fix this. Work with new rock thread to figure out a truly elegant solution")
- What you will see: low, half-buried brown ledges run out of the big stones' feet; the red fans, the rose and orange corals, the sea whips, the pink tiered coral and the large sea anemones stand on them. Corals beside a stone have moved up onto it. A ledge wears the colour of the stone it runs out of, and low creeping corals (`kf_kit_creeper_*_v270`, small sea life thread) grow over its broken front. They are grown on the rock of their own seat (`tools/reef/creep_on.py`). They and the two tube sponges at the domes (`kf_kit_tubes_violet_a`, `_c_v269`) are ragged shelves and a rough hide now, no longer even round lobes (Gary, 26 Dec: "In these shots the corals look like one of those 3d models of Microscopic cell organisms").
- WHY it came back: a layout step could seat a coral on sand (`garden_step.py` put, drift, group) and no garden test asked. About 390 of 2,220 stood on sand, 190 more lay on sand beside their stone.
- `tools/blockout/rooted.py`: what stands on sand (`--list`), what only looks so (`--seen`: rock must stand 5 cm over the sand within a hand's width of where a body meets it), large anemones too. `root_on.py`: lays a ledge under corals where they stand (fit), slides the rest onto rock (root), clears what still lies on sand beside its stone (clear), anemones too (animals). Pillars stay upright, broad plates lie as they lay. Garden test G12 refuses a layout with corals on sand.
- Rock: `v8_head_ledge_a2`, `_b2`, `v8_head_ridge_a2` in the coats "earth" (the boulder's brown), "olive", "mauve" and the new "sage" (`dress_cell.gd` COATS). The giant clam sits on a low `v8_head_cast_two` of its own, half sunk in the slope.
- Real sand has drifted against every one of them: `assets/world/calm_garden/ground_bank.glb`, third in the ground's "drawn" (`tools/rock_cast/sand_bank.py --corals`, run it again after every change of a ledge or a coral on one). It stays low where corals stand, else 54 corals looked as if they grew out of sand again; `garden_step.py` Sand and so `rooted.py` read it. Sand only painted on the rock's foot (`rock_surface.gdshader` dust) was a pale skirt with a hard edge like cut paper, whatever its colour: beside real sand there is none (`dust_k`).
- NO MORE HARD TRIANGLES CLOSE UP (Gary, 26 Dec, on a zoomed picture: "Lots of artifacts going on"). Cause: every coral got 12,000 to 30,000 triangles whatever its size, so large ones showed facets of 20 to 35 dots from 2 m. A coral may now have a near shape beside it, `<piece>_fine.glb`, four times as fine, which `scene_place.gd` draws up to 1.6 times the reach of the first level (NEAR, NEAR_FAR); 34 pieces have one (`tools/reef/kit/near_level.py`, store pack near_shapes_dec27). Leaf and plate corals are grown anew by the big corals thread, because a smoothed saw tooth stays a tooth.
- Two checks to run after every layout step: `tools/blockout/coarse_seen.py` (which coral shows how large a facet, in dots, from her way) and `tools/blockout/loose_bits.py` (does any PART of a coral stand on sand or float, does a rock come up through a leaf, does one tip come out of a rock far from its coral; since 0.3.1 also: does a neighbour's arm, up to half a metre of it, come up through a leaf, does a shell or twig lie in a leaf, does a coral show with no rock near it, because a foot two metres under the sand passed `rooted.py`). About 40 pieces left the garden for it: loose tubes, buried corals with only a tip out, slices without a body; 14 leaf corals and 43 others turned a little.
- WHAT SHOWS OF A CORAL HANGS TOGETHER: a coral pressed into a rock came out again on its other side, a few arms here, a tip there; from 3 m that read as litter (a third of all an independent critic found). `tools/blockout/hang_together.py` finds loose groups and turns or lifts the coral until it is one body: 350 corals, 60 bare feet sunk (`feet_check.py`). Of these, 140 cushions of fingers were sunk so deep that only their tips stuck out of the rock like chips (0.2.0 measures that too). The green plates' old grey patch read as a brown stain or a hole on the large one by her way out: `deep_plates.py` 0.5.0 "healed" grows the plate's own green over it (`kf_plate_b1..b3_mint_v264`, `b3_v265`, replace v260 and v262; `b1_mint_v272` replaces v263 and wears its own green over the patch as v273: `heal_patch.py`).
- The leaf corals of the entry above (v272) are in, the pink one 11 cm higher so that no leaf dips into the sand.
- THE STONES had the same fault, sides of 10 to 25 cm: `tools/reef_rock/near_stones.py` cuts every side that looks longer than 40 dots from her way (or 1.5 m beside it), on the curve of the stone's own normals. 19 stones have such a file (`assets/world/calm_garden/stones/`, key "near" in the stone's row, drawn by `scene_place.gd`), 372,000 triangles more in the whole garden. Run it again when a stone moves.
- The coarse shell sand (`look/lag_grain.png`, `tools/floor/lag_grain.py`, `look/ground_surface.gdshader`) lay flat and edge to edge, white beside black, and read as cut paper from a metre. Each piece is round now, lit on the side to the sun, with sand between two; the drift against the rocks is lit like the ground where it ends (`sand_bank.py` 0.2.2), so its outline is gone. Since 0.2.3 the sand also closes over every part of a ledge that stands less than 20 cm over it, but for forty centimetres round a coral: the low lobes read as something spilt on the sand. Since 0.2.4 no front of a drift is steeper than sand can lie (one of 40 degrees threw a zigzag shadow on itself), and a flake of rock smaller than a hand is covered (28 to 11).
- Every bunch of smooth loose tubes (`kf_calm_tubes*_v125`) is out of the garden; five places have the rough tube sponges on one common foot (`kf_kit_tubes_*_v269`) instead.

## Big rocks lead her from the calm garden to the Canyons (27 Dec, rock system thread; Gary: "Helps to ground the scene as well as guide the player from point to point", "almost like an island. Big. Reliefs. Buried.", then "Yes, put them in")
- What you will see: where the way out of the garden was empty sand, a layered tower of rock stands in the sun. Past it a cliff splits the way: low round its foot, or high over its shoulder. Both meet before an arch you swim through, with a long wall behind it. 260 fallen stones lie in seven heaps under the faces they broke off, and sand has drifted against all of it.
- LATER THE SAME DAY, with the Canyons' first walls behind them: an eighth heap of fallen stone, its block 3 m high, closes the torn corner of the canyon wall just before the gate; no stone lies inside a canyon wall any more (12 did). 292 stones. Sand: store calm_garden_way_r2 (r1 stays). `rock_fall.py` 0.4.0 `--walls`, `--ask`, `level_walls.gd`.
- Close to her, the big rocks wear the pitted stone of the canyon's walls (`scene_place.gd` ISLAND_NEAR): their own skin has a texel every 1.8 cm and smeared into streaks from 8 m on (two blind critics of the map thread: "stretched and blurry").
- Mended in the shared rock skin (`look/rock_surface.gdshader`): the "wide" stone took a rock's own normal as if it stood unturned, so sun and shade came from the wrong side on every turned rock, also on the canyon walls borrowed for the garden (turned 61 degrees). In the Canyons, where they stand straight, nothing changes. And sand on a rock takes the rock's own broad shade: between two knobs it lay as a pale rag.
- They are three rocks, each as big as an island and mostly buried, turned and sunk differently: `v8_head_isle_s2`, `_r2`, `_p2`, broken along their own joints (`isle_grow.py` cleave).
- WHERE: `sandboxes/calm_garden/way_out.json`, written by `tools/rock_cast/way_part.py`, named by one line in profile.json (`"beside"`, blockout_level.gd). The garden lead's scene.json is not touched and its stones keep their look.
- The small sub waits at (28, 37), left of the way out: the tower stands where it was. It drives to the Canyons door over the cliff and the arch (`tests/test_sub_garden.gd`).
- The sand beside big rocks: it stands no steeper than 33 degrees (at 55 the ground's surface painted it as bare hard ground, a grey smudge), thins out until nothing is left (its cut edge drew a jagged line), and the stones fall onto it (`rock_fall.py --drift`; 215 of 303 lay hidden under it before). Where rock runs into sand each place is sand or rock, by the rock's own pits; half of each looked like a ghost of the rock. `tests/test_way_out.py` (3 s) keeps rocks, sand, stones, ways and the sub fitting together.
- Measured: the way from the garden to the door has 29 s of empty water (52 before); the rocks add 3 KB to what a Mac's Metal driver gets in one picture (about 32 of 64 KB with them, tools/perf_runner/handover_count).

## A small cast of rocks that may lie on any side, and ledges for the corals to stand on (27 Dec, rock system thread; Gary: "We need some rock assets too. Helps to ground the scene as well as guide the player from point to point", "Elden ring and maybe Skyrim uses the same rock over and over again")
- What you will see: nothing yet; the pieces are in the store and wait for the garden's scene. Six rocks: `v8_head_cast_one` and `v8_head_cast_two` (loose, any side up), `v8_head_cast_fin2` (a tall leaning mark), `v8_head_ledge_a2`, `_b2` (broken beds that crop out of the sand, for coral groups) and `v8_head_ridge_a2` (a long low back for afar).
- EXPERIMENT: one rock goes unseen about 12 times in one view when it lies on any side; turned only on the spot, as the garden did, it is found at once. Numbers and method: `engine/godot/tools/rock_cast/README.md`.
- New `tools/rock_cast/`: `cast_grow.py`, `ledge_grow.py`, `cast.py` with `cast.json`, `rock_way.py` (lays the cast along a way so that it leads, builds landmarks of two or three rocks so that no two have one outline, lays beds along the slope so that nothing hangs free, and measures what she sees), `sand_bank.py` (sand drifted against the rocks), `way_clay.py` (its landmarks in clay on the real ground, in seconds), `way_film.gd` (films her swim), `yard.py`, `alike.py`.
- `look/rock_surface.gdshader` `use_rc`: a cast rock's map holds no colour; the place gives it (`dress_cell.gd` COATS), growth and light follow the world's up, and the foot wears a thin line of the sand's own colour where the level's own ground meets it (`sand_map`). Rocks without an RC map are drawn as before (same stone, before and after: 2 of 255, the moving sun net).
- `reef_rock/finish_head.py` keys `rc`, `any`, `bury`; `install.py` rows with `"cast": true`.

- ISLAND ROCKS (Gary: "almost like an island. Big. Reliefs. Buried."), tools only, nothing in a level: `isle_grow.py`, `isle_jobs.py`, `isle_build.py` (builds a stretch from words and counts what she sees of the next goal), `rock_fall.py` (rubble that broke off its rock; scene keys `rubble`, `scars`), `rock_field.py`.
- MESH BLEND, our own: rock runs into sand and into another rock (`rock_surface.gdshader` `blend_h`, `mate_map`; `scene_place.gd`). Works where a level has a `bank.sand` beside its bank.
- After two blind critics' notes (feet like loaves on a table, grey stones beside brown rock, white breaks, a surface dented evenly): undersides darken where they come down to the sand, a fresh break is half as light and warm, big rocks have calm places, more sand under island rocks, crumbs at the rock's foot (`rock_surface.gdshader` `under_k`, `calm_k`; `rock_fall.py`; `sand_bank.py`). `crest_grow.py` key `show`: rock comes up to a coral that is sunk in the sand, or the two meet where nobody sees it.

## Five squirrelfish in the calm garden, and fish that stand in the shade (27 Dec, animal thread; asked for by the garden's thread; Gary's card: "Yes, put them in")
- What you will see: under the pink table corals at the domes five red squirrelfish hang in the dark and turn their large eyes to her when she comes close. (A digging triggerfish for the sand by the pillar corals is built and tried in `sandboxes/grey_dwell/garden_digger.json`, not in the garden yet.)
- FIXED at the root, for every fish: a fish under a coral or a ledge is as dark as the rock beside it. Until now three quarters of the sun reached it through any stone, and in the garden and the lagoon it kept the open water's light under a roof (`look/creature_light.gdshaderinc` creature_rock, live_sides in `look/reef_light.gdshaderinc`; the picture of the rock seen along the sun now follows her with the light shafts off too, `world_root.gd` _rock_feed). Animals with parts and comb jellies count as movers. Check: `tests/test_fish_shade.gd`.
- `core/m35_lives/shade.gd`, `digger.gd` 0.2.0, `blockout/blockout_dwell.gd` (record key "dwell"); `pigment_full` in a species' look: its colour cells spread. Pass numbers: `engine/godot/sandboxes/grey_dwell/PASS.md`.
- The surgeonfish school does the same for less: `graze.gd` keeps the four corners of a square of ground together and feels the sand of its crossing once, while the place is made ready.
- Her new camera hangs higher and the plate hid three of the five: `tools/blockout/shade_place.gd` now takes the lens's place from the camera's own numbers; the fish hang a little lower and further forward. The triggerfish that digs is not in the game.

## The nightly installs what the new handover check needs (27 Dec, tests thread)
- tests/nightly.sh installs libvulkan-dev when vk_layer.h is missing, so the handover suite (Mac first-picture buffer count) can build its counting layer in a fresh cloud box instead of failing HC0.

## The Grandmother tree spreads wider (27 Dec, giant trees thread; Gary: "grandma tree canopy and roots can spread wider. perhaps trunk a little higher too")
- What you will see: a crown that reaches about 18 m from her middle (15 before), roots that wind 12 m out into the sand (7 before) with small corals along them, a trunk 1.8 m higher.
- HOW: her long roots are ropes of strands that leave one by one, with sand on their ends; nine crown clouds in tiers; the gap where the way climbs over the crowns stays open. `giants_r2` supersedes `giants_r1`.
- Still rough: her trunk stands in deeper shade, so the gold strands look more orange. Not seen on the Mac yet.

## The Picasso triggerfish wears a new coat (27 Dec, fish maker thread; Gary: "Coat fit these two does not look grown", "Better, but not there yet", then yes to putting it in)
- What you will see: a tan snout that melts into a warm cheek, thin blue lines on lime, soft full black, whole white stripes, a clean belly and clear fins with fine rays.
- HOW: its coat is read off one sharp photo of a living one in about 40 soft layers with crisp stripes on top (`creatures/tracer/living/triggerfish.json`), laid by `creature_maker/coat/pigment.py` (PR 770). `rhinecanthus_aculeatus_nemo` r2_dec27 supersedes r1_dec26; its place and behaviour are unchanged.
- Still rough: a small dark nib on its back, an eye a little too orange, a plain tail (the shared work on all tails is next). Not seen on the Mac yet.

## Her swimming has weight (27 Dec, girl's body thread; Gary: "Location updates make her look unnatural and like a drone flying. Almost as if she's moving in zero gravity", "Gravitas and weight and sway")
- What you will see: each pull and each kick pushes her ahead in the picture, the ride between them slows her and lets her sink a little, she rolls a little from stroke to stroke, drifts out of a turn, works harder up a climb and gains speed down a dive. Slower than she wants to be, she takes quicker strokes.
- CAUSE 1: the strokes were drawn over a motor that knew nothing of them. An unseen dolphin kick and a catch-up servo carried her, so her speed was the same in the pull and in the ride (within 6 %). Now the drawn stroke is what drives her: `swimmer_locomotion.gd` feel_stroke(), stroke_push(), STROKE_*; after a push she is 1.5 times as fast as at the ride's end, the mean speed stays what the stick asks for.
- CAUSE 2: the lens was fixed to her within 2 to 4 cm, so nothing she did could show. `camera_rig.gd` FOLLOW: over her back it goes with her pace and she moves 22 to 40 cm in the picture; the lens itself moves more calmly than before. Not beside a wall, not on land, not in the first person.
- `body_rig.gd` AS_SWAY, AS_HURRY; leaping out of the water she no longer strokes in the air. Only the finished girl; grey swimmers, sprint, hover and land are as they were. AO_GIRL_WEIGHT=0 gives the swimming of 26 Dec.
- CAMERA OVER HER BACK: 0.4 m higher and 0.26 m further back, because her hands left the picture's lower edge in a fifth of all moments (now never). It stays at least 36 deg over the line of her body (`nocut_camera.gd` _over_line, `over_pack`): in a steep climb it had sunk to 16 deg, behind her boots. Under a low roof it comes down AND nearer (`roof_near`), so it stays over her pack.
- Checks: `tests/test_girl_weight.gd` G1 to G6 (planted fault caught), measure: `tools/girl_swim_speed.gd`. `tests/test_camera.gd` has a new row check, OVER_LEAST 30 deg while she lies flat (the old camera fails it with -3 and -48 deg); for that, "under a low roof" now lets the lens come as near as 0.7 m to her eye (was 1.2 m, which is behind her there).

## A real backpack, slimmer sleeves, folds where she bends (27 Dec, girl's model thread; Gary: "Maybe arms are bit too fat. Backpack could use some upgrade too. Match the quality of atlas and ship, while adding subtle physics and diegetic feel")
- What you will see: a cream sand dollar of a pack on a dark teal frame, buckled to her straps and belt. Its ring of light fills with her breath, five red petals open over a fan when she swims hard, it swings on its straps when she stops or turns, the loose belt ends trail. Slimmer sleeves that hang closer to her; folds that rise in the crook of an elbow, behind a knee and at her waist.
- PACK: `tools/girl_pack/` (README), `adapters/godot/girl_pack.gd`, `look/pack_ring.gdshader`; breath and push come from `actor_rig.gd`; 34,720 / 7,759 / 1,273 triangles; about 0.16 ms a tick in the cloud. AO_GIRL_PACK=0 = without. The pieces of the old pack are gone from girl.glb. Test: `tests/test_girl_pack.gd` (planted fault --fault).
- FOLDS: `suit_cloth.gd` `pleat`: every knot knows how far its neighbours above and below have come together, the shader lays folds there. No joint is named. Loose cloth swings slower and longer (HOLD, DAMP, SLACK by looseness). On land a jolt swings it 1.5 times as far as before (WEIGHT .38): 24 to 31 mm there and back at a run, 30 to 48 in the water.
- ROOT FIX, light: the fine relief of suit, face and hands was lit upside down along one axis since the first light model (`rig.py`, `hands.py`: sign of the tangents). It showed as hard-edged patches on her back and sleeves wherever two pieces of the paint sheet met.
- SLEEVES: `baggy.py` ARM, `flank`: 5 mm of padding where there were 21 (forearm 128 mm across, was 162), and flat padding on her sides, which had held her arms 35 degrees away from her.
- THE JACKET'S HEM STAYS LEVEL in a long stride: its front hung on her thighs both ways, so a leg that swung back pulled it down like a tongue. Two joints more, `hipf_l` and `hipf_r` (`rig.py` HIPF, `girl_model.gd` _hips_front): forward they go with the thigh, backward they let go.
- BELT AND STRAPS HOLD THE CLOTH: in a landing crouch her chest folded down over the belt and swallowed it; now a hand's width of cloth over the belt goes with it (`weights.py` held) and cloth lies tight along belt and straps (`baggy.py`). The jacket's hem has a sewn blue tape in which the piping ends (`hem_tape`).
- AFTER ONE OUTSIDE LOOK (beside Atlas and the ship: "clear step up, not yet equal"): ring of light 30 % wider in Atlas's cyan, no red middle; petals darker; jets a quarter bigger and grown into the frame; solid shoulders for the straps; belt and straps sink into the padding (`tighten`, strap .22); the badge is laid round the sleeve (`wrap`); the old pack's painted shade is out of the jacket; the moving net of light reaches farther round the cloth (`net_cloth`).
- ROOT FIX, paint: bits of cloth so small that no pixel of the paint sheet has its middle in them took the colour of whatever lay beside them on the sheet (a dark blue speck in a yellow armpit). `bake.py` now gives each a pixel of its own, on suit and skin alike.
- TOOLS: `girl_clip_dump.gd` keeps the pack and where she is; `girl_pose_film.gd` PLAY= makes a film from it.

## Her suit is a baggy, padded space suit, and its cloth moves by itself (27 Dec, girl's model thread; Gary: "Maybe keep the suit baggy, but make it absolutely robust and add cloth physics. Lore wise it's a comfortable insulation material", "Like an space suit", "Gotta be somewhat aerodynamically functional too. Trousers area might be too bulky")
- What you will see: full sleeves and a full jacket in rows of padding, trousers that taper to the boots; the cloth trails, swells and settles as she moves and lies flat against her when she swims fast. Light in her eyes again, gentler brows and a smile that reads from 3 m.
- SHAPE: `tools/girl_light/baggy.py` (pads between stitched lines, on top of the mended suit of 26 Dec), `low.py` picks the light mesh on that shape (suit 30,000 triangles, jacket 6,000). Assets light_r11.tar supersede light_r10.tar.
- CLOTH: `core/m04_body/suit_cloth.gd` (240 knots, about 0.5 ms a tick in the cloud; AO_SUIT_CLOTH=0 = stiff) and `look/girl_light.gdshader`. It is the last pass on her pose and never moves her arms. A knot can't leave its slack or sink deeper than the padding; two legs, or a folded elbow or knee, press pads flat.
- ARMS: `suit_room.gd` lets go of her head once a sleeve has passed it and keeps 6 mm spare beside the trunk; the measured field round her is wider (`room.py`). Deepest press while swimming 28 mm with the thick suit and the old rules, now 0 to 4.
- FACE AT REST: the catchlight sat under the new head's upper lid (`girl_light_eye.gdshader` glint_up); SMILE_REST 1.35, BROW_REST -0.55 (`girl_model.gd`). The artist's shapes are unchanged.
- IN A SHIP: `suit_cloth.gd` `ride(room)` takes the cabin's own motion out of the cloth, as her hair does it (C8), so her suit does not stream while the ship drives.
- Checks: `tests/test_suit_cloth.gd` (planted fault --fault), `test_suit_room.gd` green with its limits unchanged. Cloth through cloth that shows: swim 1,468 mm a pose (was 1,581).

## Fish faces: no black cut at the gill, a jack's jaw plate (27 Dec, faces thread)
- What you will see once the close fish are packed again: a clownfish breathes without a black line flashing in its white band; a bluefin trevally's jaw plate reads from the side again.
- Gill (`cage/near.py` UNDER_COVER 0.009 to 0.016, UNDER_FROM 0.032 to 0.045): the body's skin runs further in under the gill cover, so a deep breath uncovers skin, not the dark inside. Dark seen on a full breath, clownfish: from the side 1187 to 17, from a little behind 4561 to 340 (pixels of one measured picture); less on sergeant major and trevally too.
- Jaw plate (`face.py`): record mouth.plate_edge = how deep the fold is where the plate slides under the cheek (1 = as before; trevally 1.7: at 2.5 its front was a dark stroke over the lips, a second mouth).
- `tools/fish_close.gd`: view `gill`, the gill opening from a little behind.

## A new Grandmother stands in the Coral Trees (27 Dec, giant coral tree thread; Gary: "Much better", then yes to putting her in)
- What you will see: the hollow giant by the gate is a new tree. Her old wood is violet, young gold and apricot strands climb it, her crown stands in separate clouds of small heads, and small blue-green polyps line the tall hollow and light it. You swim in at one door and out at the other, or up her chimney into the crown. By night her tips glow, with a few specks on the wood. The water of the place is clearer.
- HOW SHE GROWS: `tools/reef/kit/giants/` (living cords, one skin, measured by `check.py`), used for one tree so far, made for more. Steps and the way back: `sandboxes/coral_trees/README.md`.
- `CoralForest._drawn` takes a tree that comes in blocks (16 here, each with its own coarser levels); `giant_polyps.gd` opens polyps near the eye; `look/giant_coral.gdshaderinc` is her skin.
- She takes the old Grandmother's place in the level and the forest has a new light grid; both old files stay in the store. The other three giants are as they were.
- Checks: `tests/run_coral_trees.sh` 11 of 11, `tests/run_grey_giants.sh` 6 of 6, `tests/run_grey_bloom.sh` 17 of 17. Not checked: speed on a real GPU.

## Leaf corals without hard triangles or loose shards (27 Dec, big corals thread; Gary, on a zoom of the pink one: "Lots of artifacts going on")
- What you will see: when you zoom in on the pink leaf coral, whole thin rims and clear ribs where hard triangles and saw teeth were, and no pink scraps sticking out of the rock under it. The two green-blue ones the same; four plate corals keep their shape and show finer ribs. In the calm garden with the rooted corals (below).
- Cause 1: every big coral got about 24,000 triangles whatever its size, thinned by volume, which lays long slivers along a sheet. New `tools/reef/kit/thin_sheet.py`: even-sided triangles, most of them where she looks, and normals averaged over each point's own patch. `hero_shelf.py` 0.3.0 (120,000 near), `hero_export.py` 0.5.0 and `hero_far.py` (garden plates 64,000 near; the lagoon's keep their count).
- Cause 2: a shelf's lower leaves were grown for a round boulder and came out through the side of a ledge. `hero_shelf.py --ground scene file seat` grows them on the rock of that very seat and leaves its neighbours room, so each shelf now fits one seat: `kf_shelf_a_rose_v272` (-22.01, -31.19), `kf_shelf_a_teal1_v272` (-2.96, 1.46), `kf_shelf_a_teal2_v272` (-0.34, -24.41). They replace v248 there.
- `kf_plate_a1_violet`, `a2_violet`, `a1_pink`, `b1_mint` _v272 replace v225 and v263, same shapes, seats and level distances.
- `level_stills.gd`: "wide" zooms into a place. Blind judge, new against old: free of artifacts 5.5 to 2.5 (pink) and 6 to 3.5 (green-blue); then one more pass on its notes (softer, thicker rims).

## One good coral shape per kind is enough for a crowd (27 Dec, big corals thread; Gary: "Also wondering if we can use the same approach for corals too")
- What you will see: nothing yet, an experiment. The calm garden drawn with 12 crowd shapes instead of 52 looked at least as good to two blind judges; the coral files behind it shrink from 125 to 25 MB. It goes into the garden only after Gary has seen it.
- New `tools/reef/kit/coral_cast.py`: the rock cast's copy test for seven coral kinds laid in seven ways. It sorts, it does not decide.

## A big folded coral, ready for the lilac hill (27 Dec, big corals thread; Gary: "Feel free to create more species, using the same rule of arrangement and pleasant aesthetics")
- What you will see: nothing yet; the piece is in the store and waits for the garden's scene and Gary's yes. One broad coral of overlapping violet folds with growth ridges, on the side of the lilac hill she passes on her way out, in place of four small corals.
- New `tools/reef/kit/hero_folds.py` grows the folds on the hill's own measured surface (`kit/grounds/lilac_hill_out.json`), so the piece fits that seat only: `kf_folds_a_mauve_v267`, five levels, at (-4.34, 18.57, -7.2), not turned, not scaled.

## Five close fish with grown coats (27 Dec, close fish thread; Gary: "Raise the bar for fishes, use the latest approved fish as the floor", card 27 Dec 06:45 Bangkok: "All five")
- What you will see: a clownfish that melts from red orange to yellow, with clean white bands and fins that end in fine hairs; a sergeant major whose bars run from black into blue and whose yellow breaks up scale by scale; a calmer, deeper moon wrasse; a snapper with narrow pale blue stripes over orange and a red lined belly; a trevally with a deep green back, fine specks and bright blue fins. Side fins grow out of the body.
- Packs: `amphiprion_ocellaris_nemo` r15, `abudefduf_vaigiensis_nemo` r8, `thalassoma_lunare_nemo` r7, `lutjanus_kasmira_nemo` r19, `caranx_melampygus_nemo` r18 (all _dec27; they supersede r14, r7, r6, r18, r17). Blind judge in the real garden, moon wrasse r6 = 80: 80, 80, 84, 77, 75 against 73, 70, 80, 73, 66; the new one picked in 15 of 15 pairs. Snapper and trevally are still under the floor and get another round.
- CAUSE of two days of wrong colours: `tools/fish_close.gd` hung the fish over deep sea, where the picture went through the engine's own film and not the level's. It stands in the level's film now (its log says so) and can hang a fish in the real garden (AO_CLOSE_LEVEL, AO_CLOSE_AT). Colours are written as they are to be SEEN (record paint.as_seen), `creature_maker/garden_light.py` finds the paint.
- Side fin's base (`cage/near_fins.py` root_skin): the fin's rays run down over its own foot, and its colour comes in along each ray from the flank out. It stood on the flank as a piece. Clear fin edges (`fins.py` RIM_FILM, RIM_FRAY) keep over the game's cut of 0.25 and end in hairs; they were a striped ribbon.
- A pale line down the nose from the front was the wet gleam on bare skin, narrower than a texel (`creature_school.gdshader` GLEAM_LEAST; no test holds this one yet).
- Checks: `tests/test_garden_light.py`, `test_root_skin.py`, `test_own_marks.py`, `test_fin_light.py`. Speed on the Mac is not measured.

## Close fish: causes behind four faults of the coat (26 Dec, close fish thread; Gary: "Raise the bar for fishes, use the latest approved fish as the floor")
- What you will see once the close fish are packed again: a snapper's blue stripes with one thin dark line instead of a row of bristles; a trevally's blue specks in ragged groups instead of confetti; no zigzag of muscle on the backs that do not show it; and in the game at once, no grid of dots on a trevally's nose.
- Bristles (`coat/skin.py` own_paint, lace): the shade round a mark was counted twice where every scale takes its own paint, 60 % of ink came out at 36; and the line stopped short of the mark's soft edge, so the coat shone through between the two.
- Specks: record layer `clump: [size, share]` gathers a grown pattern in ragged groups (`skin.clumps`). Muscle: record style `flesh`, how much of the muscle sheets shows through.
- Dots (`creature_school.gdshader` mouth_roof): the shadow copy draws every point in along its normal, and the roof of the mouth, whose normals look down, was drawn OUT through the snout. It stays now.
- Trevally's side fin read again off a close photo (`tracer/living/trevally.json`).
- Checks: `tests/test_living_skin.py` (clumps, flesh, shade), `tests/test_school.gd` S52 roof points.

## Fish faces, second round on three mouths (26 Dec, faces thread; Gary: "Raise the bar for fishes, use the latest approved fish as the floor")
- What you will see once the close fish are packed again: no dark speck under a snapper's gill cover as it breathes, no white sliver behind its jaw, a silver-rose iris in a dark ring instead of a brown goggle; a bluefin trevally whose snout is a rounded wedge from the front, not a box.
- Speck (`cage/near.py`): a gill cover's lining is laid as deep as it is far from an OPEN edge. The body's lip, tucked in under the cover since the same day, was counted as one, so the lining lay a hair under the cover and came through as the throat dropped.
- Sliver (`face.py` BLADE_UNDER): the jaw plate's upper hind corner slides under the cheek; its step faced up into the light.
- Eye (`export_glb.py`): record paint.eye.look.socket names the ring an iris sits in; unsaid it is the coat's own colour, as before.
- Snapper: a more level mouth line, fuller lips; sergeant major: lips fuller and further forward, corners nearer the middle. Values in `creatures/tracer/living/` (`hand`, `mouth.corner`), so every rebuild keeps them.
- A jaw plate can run out into the cheek (`face.py` stands, record mouth.maxilla_show, snapper 0.2): its round end hung under the mouth's corner as a pale lobe. Its lip colour fades with it.
- Lips can grow out of the snout (record mouth.grown; sergeant major, trevally): the skin sweeps onto the roll without a crease and a small beak thins out slowly to the corner. They were two grey pads and a ledge.
- Trevally's half width (record): measured on a living one from straight above; the first photo was 15 degrees off.
- Check: `tests/test_head_form.py` jaw plate (planted fault: the corner left in the open).

## The trevally's mouth, and gills that stay shut on a breath (26 Dec, fish faces thread)

- Read off seven living bluefin trevallies: the throat under the eye a quarter deeper, the upper lip fuller, its hind end lower, so the mouth falls to its corner (`tracer/living/trevally.json`). Shows once the fish is built again.
- All fish: the body's skin runs on twice as far in under the gill cover, drawn from a strip behind the slit, not from the first row alone, and wears less of the fold's shade there (`cage/near.py` `UNDER_COVER`, `_drawn`, `UNDER_SHADE`). Before, every breath opened a thin black line along the cover's rear edge.
- New: record.mouth.dark (0 .. 1) = a dark line where the shut lips touch. The line drawn so far lies along the seam, deep between them, out of sight from the front. Unsaid: as before.
- New: record.mouth.pout (x the lips' radius) = lips that stand off the snout in the middle, a sergeant major's little beak. And no fish wears scales on its lips any more (`face.py` `bare_lips`, `maps.py`).
- A jack's upper jaw ends without a shiny knob at its upper hind corner (`face.py`).

## Fins keep a colour of their own (26 Dec, close fish thread; maker only, seen once a species is packed again)
- `record.paint.fins.<fin>.own_hue`: a fin that is a pigment of its own is painted as measured. Two rules of the style ate that colour: every fin within 25 degrees of the back's hue was drawn to it, so a bluestripe snapper's lemon fins came out in the mustard gold of its flank (on three photos of living ones they stand 4 to 40 a* greener and up to twice as strong); and a silver fish's fins were held to a chroma of 54, so a bluefin trevally's cobalt tail, 75 to 90 on living ones, came out a pale sky blue.
- `record.paint.marks[].own_hue`: the same for a bright mark on a silver fish (a bluefin trevally's electric blue specks and hem).
- `record.paint.ground.scales.share` may be [back, belly]: how plainly each scale's free edge wears its own colour. A living bluestripe snapper's flank is a net of thin olive rims round pale yellow middles, its white belly hardly (iNaturalist, one sharp close-up, measured only); ours were pale discs without a rim.
- Fins under the body hold their own pigment whole (`own_hue` fins only): the maker thinned a belly fin's colour as it thins the belly's, and the snapper's lemon belly fins came out cream.
- Where a scale's free edge is the dark part (`paint.ground.scales` darker than the ground), the shade of its pocket steps back (`maps.RIM_OVER_POCKET`): dark in front and light behind, it cancelled the dark rim.
- `tracer/living/trevally.json`: side fin and belly fins read again off a grown one. Their roots had stayed where the deeper young body carried them (the belly fins 0.045 of the length under the belly), and the side fin was as wide as a leaf; it is a long slender sickle.
- Inside a mark the pale part is the scale's whole plate up to its free edge (`coat/skin.plate`), not a spot in its middle: a sergeant major's bars were polka dots.
- A mark that fades out with `step` ends in whole scales; the ground's back and belly meet in whole scales too where the record draws the scales' rims, and the back's depth of tone follows the body, not each scale (dark eyes in a yellow back).
- A tinted grey turns into a pigment by degrees (`ao_style.GREY_TO`): at chroma 12 its strength jumped from 0.4 to 1.6 times, so a silver blue face came out teal and a pearl belly yellow.
- A soft ring (`ring_soft`) is read off the mark's own blur; off the nearest texel it came out dashed.
- The skin runs out on to a paired fin no further than 0.45 of its root's width (`maps.SKIN_OUT_LOBE`).
- `tracer/living/snapper.json`: side fin half closed and pointed, as three swimming ones hold it.
- No hard line down the middle of a forehead any more, on every close fish: the slopes of the skin's relief ran to 0 at the edge of its map, and both flanks meet at that edge, so the last texel leaned 10 degrees each way where the skin turns under 2 (`maps.slopes`, blind judge, 26 Dec).
- The same line had a second cause, in the light: the wet skin's shine took a gently rounded forehead for a lip by a tenth of its strength (`fish/creature_school.gdshader` `FILM_TURN`, now by the 4th power). In the game with the next pull request; every close fish.
- The dark line round a stripe is one line at two texels wide: its distance is read off the mark's own blur (`coat/skin.lace`), and it thins by at most two fifths along its way (`waver`). It came out as dashes of ink.
- A bare silver head shimmers scale by scale (`coat/skin.face_plates`); it had been a few waves crossing, a woven cloth over cheek and brow.
- Scales on the midline lie across it: their two halves no longer lean outward like a roof (`maps.py`).
- A side fin's pad turns into the colour of its fin sooner (`cage/near_fins.py` `LOBE_OWN`): a clear fin ended in a grey stub.
- `tracer/living/damsel.json`: soft back fin and anal fin pointed, as grown sergeant majors wear them; `snapper.json`: anal fin small and angular; `trevally.json`: side fin rooted right behind the gill cover (it stood 0.02 of the length too far back).

## The small sub, rebuilt to Atlas's quality, and its ball rolls (26 Dec, ships thread; Gary: "Ship should match atlas in quality. Chassis needs upgrading. Parts too. Might be good to have a yellow coat too.", "Headlight area should be beefier and maybe better to hug the glass dome.", "Also animate the new gyroscopic stable dome.")
- What you will see: a new body, yellow over a dark frame, with two heavy lamps that hug the glass, Atlas's own jets as rotors, battery tubes to stand on, service hatches, screws, light wear on the edges and silt in the seams. When the ship dives, climbs or leans, the hull turns round the clear ball and she stays level inside with her seat, screens and console.
- THE BALL ROLLS: `vessel_rig.gd` `cabin()`, `_level()` turn the glass and everything in it against the hull, by the record (`bank_scale`, `ots_roll_scale` in `core/m09_vessel/small_sub.json`). Everything that belongs inside hangs under the cabin, also the faces of the dials. `test_sub_play.gd` checks it (planted fault `dials`).
- HER HAIR stands in the cabin's air: `girl_hair.gd` `ride(room)` takes the room's own motion out before the air blows, so it no longer streams when the ship drives. `test_girl_hair.gd` H7 (fault caught at 27 cm).
- THE MODEL is made anew: fine forms from distance fields (`tools/small_sub/chassis.py`), machine parts with exact round sides (`kit.py`, `gear.py`), a painted skin drawn from the same exact forms (`paint.py`), thinned by meshoptimizer (`thin.py`; Blender's clean-up tears thin plates). `look/painted_shell.gdshader` has `halves`: the ship is the same left and right, so one half's picture serves both, 2.7 mm a dot.
- Near 63,495 triangles, middle 25,837, far 8,949 (`assets/vessel/r8`, supersedes r7). SM1's limit for the near one went from 50,000 to 65,000: it stands within arm's reach and fills the picture while she drives. Speed on the Mac is not measured yet.
- SHE BOARDS QUICKER from the front and from behind: `aboard.gd` lets her dive before the hull and glide in between the tubes, up to 3 s sooner; before, she always went round the side.
- Checks: all of `test_sub_play.gd`, `test_sub_model.gd`, `test_girl_hair.gd`.

## Atlas lands on the ship and shows her what he sees (26 Dec, ships and companions threads; Gary: "Atlas is its eyes if you read thalassa")
- What you will see: in the small sub's seat, a short press of D-pad left (Q on a keyboard) and her left hand presses a pale key with Atlas on it. The light on the ship's roof beats twice and twice again, he comes, raises his wings and sinks into the ring on the roof. There he turns like a lookout, rides along in every bend, and when he looks at something, the map on her left screen opens like an iris and shows it through his lens for a few seconds. Press again, or climb out, and he goes up and swims.
- While his picture was up, everything solid she saw was lit by a second sun (18 % brighter). Cause: his lens has a sun of its own on its own layer, and `SeaFloorMap.mark_mover` moved it to the layer of all that moves, which her camera sees. Lights with a layer of their own now keep it, the mirror's, floor map's and rock shade's cameras leave it out, and `tests/test_sub_play.gd` checks it (planted fault `twosuns`).
- `core/m39_companion/atlas_perch.gd` (the landing in the ship's own frame), `atlas_mind.gd` (from a ship he sees 14 m far; from the roof he looks only at what the roof does not hide: `dish_free` in `core/m09_vessel/small_sub.json`), `adapters/godot/atlas_lens.gd` (his picture, 352 x 204, ten a second, only while it is shown, 6 s at most), `cockpit.gd` and `look/sub_screen.gdshader` (the iris), `vessel_rig.gd` (key "call", pad(), pad_drawn()), `ship_mind.gd` (the roof light calls), `field_kit.gd` (the short press; holding the button stays free).
- Model of the sub: his key and its ring of light on the console, 48,674 triangles near (`assets/vessel/r7`, since then r8, see above).
- Checks: `tests/test_atlas_perch.gd` L1 to L11; `tests/test_sub_play.gd` "Atlas on the lid" (planted faults deaf, astray, roof); `tests/test_sub_model.gd` SM8 (what the roof hides, fault roof).

## A small cast of rocks that may lie on any side, and ledges for the corals to stand on (27 Dec, rock system thread; Gary: "We need some rock assets too. Helps to ground the scene as well as guide the player from point to point", "Elden ring and maybe Skyrim uses the same rock over and over again")
- What you will see: nothing yet; the pieces are in the store and wait for the garden's scene. Six rocks: `v8_head_cast_one` and `v8_head_cast_two` (loose, any side up), `v8_head_cast_fin2` (a tall leaning mark), `v8_head_ledge_a2`, `_b2` (broken beds that crop out of the sand, for coral groups) and `v8_head_ridge_a2` (a long low back for afar).
- EXPERIMENT: one rock goes unseen about 12 times in one view when it lies on any side; turned only on the spot, as the garden did, it is found at once. Numbers and method: `engine/godot/tools/rock_cast/README.md`.
- New `tools/rock_cast/`: `cast_grow.py`, `ledge_grow.py`, `cast.py` with `cast.json`, `rock_way.py` (lays the cast along a way so that it leads, builds landmarks of two or three rocks so that no two have one outline, lays beds along the slope so that nothing hangs free, and measures what she sees), `sand_bank.py` (sand drifted against the rocks), `way_clay.py` (its landmarks in clay on the real ground, in seconds), `way_film.gd` (films her swim), `yard.py`, `alike.py`.
- `look/rock_surface.gdshader` `use_rc`: a cast rock's map holds no colour; the place gives it (`dress_cell.gd` COATS), growth and light follow the world's up, and the foot wears a thin line of the sand's own colour where the level's own ground meets it (`sand_map`). Rocks without an RC map are drawn as before (same stone, before and after: 2 of 255, the moving sun net).
- `reef_rock/finish_head.py` keys `rc`, `any`, `bury`; `install.py` rows with `"cast": true`.

## She swims with a human-made stroke, and her hands no longer jitter (26 Dec, girl's body thread; Gary: "Do you see the girl jittering around when swimming", "Use human made animations first, fill in gaps with procedural", "Poses in all conditions too must be robust")
- What you will see: a calm breaststroke made by an animator, reaching ahead and folding her legs; in every place her hands, feet and hips move without small jerks, and her thick sleeves stay out of her head and suit.
- STROKE: Quaternius, Universal Animation Library (CC0), laid on her own body by `tools/mocap/people_swim.py` -> `assets/girl/walk/swim.json`, played by `core/m04_body/people_swim.gd`. Glide, sprint, hover, banking and looking stay the rules' work; low over sand or between rocks she glides. AO_GIRL_SWIM=own gives the old stroke.
- JITTER, fixed at the root: `suit_room.gd` clear() decided anew in every tick how far a sleeve must keep off, so her hands jumped by up to 54 mm. Each turn now keeps its own speed and looks a little ahead: at most 15 mm, and sleeves cut in 3 mm at most (was 65). `calm_limbs.gd` takes over a whole limb after any sudden jump in the water (AO_CALM_LIMBS=0 turns it off).
- ON LAND: her hips hopped by up to 15 mm where one recorded step takes over from another (`people_walk.gd` _go, both measured at the same moment now) and landings no longer snap the knees.
- Checks: `test_body_stress.gd` J164 (planted fault stiffswim), `test_suit_room.gd` S5 (planted fault --shake). Measure: `tools/girl_joint_dump.gd`, `tools/girl_light/joints.py`.

## The sunlit plate, right from its shaded side too (26 Dec, hero corals thread; asked by the garden's lead)

- kf_plate_b1_mint_v263 (`kit/deep_plates.py` 0.4.0, way "half"), for the plate at (-1.53, 4.02, -8.89) in place of v261, which two blind judges called "mud" from its shaded side. Same two views: sunlit part .56 (v261 .47, v260 .64) with 1 % over .93 (v260 9 %), its shaded lower tier .145 (v261 .108, v260 .177). Placed in no scene.

## Lighter green plates for walls in the shade (26 Dec, hero corals thread; asked by the garden's lead)

- kf_plate_b1, b2, b3_mint _v262 (`kit/deep_plates.py` 0.3.0, way "shade"): two blind judges found the wall on the way out "sinks into black" with v260. Two shaded plates there measure 36 % lighter than v260 in the same view, grooves still dark. For seats no pool of sun reaches; v260 stays for the others, v261 for full sun. Placed in no scene.

## A plate for the full pool of sun (26 Dec, hero corals thread; asked by the garden's lead)

- kf_plate_b1_mint_v261 (`kit/deep_plates.py` 0.2.0, way "sun"): half as light in the file and greyer than v260, for the plate at (-1.53, 4.02, -8.89), which still glowed neon mint beside the girl. Its sunlit side measures .47 for .64 in the same view (none of it over .93, before 9 %). v260 stays for the plates in shade. Placed in no scene.

## Atlas swims beside her in the calm garden (26 Dec, companions thread; Gary's yes)
- What you will see: Atlas, in his newest body, keeps the girl company in the calm garden. When she climbs into the small sub he swims round its hull and flies ahead of it, where she sees him through the dome; when she climbs out he comes back to her side.
- `sandboxes/calm_garden/profile.json` `"companion": "atlas"`; `companion_flight.gd` 0.3.0: `her.hull` (she sits in a ship), `her.others` (ships that wait), his seat turns with the ship's nose; `atlas_plug.gd` gives every node of group "vessels" its `atlas`.
- He makes room sooner when she turns on the spot, and goes round her, never through. In the slow visit he had come to 0.59 m from her middle, now 0.93 m.
- His place is further forward and higher (1.0 m to the side, 0.55 up, 1.1 ahead): at the old one he hung half out of the player's picture. `tools/atlas_film.gd` counts it now (`seen`).
- His cost in the slow visit went from about 0.7 to 0.33 ms a tick: he asks for the nearest rock 3 times a tick, was 16, and with a ball no wider than the answer matters (a wide one costs 1 ms in thick coral).
- Checks: `test_companion_flight` P5 (planted fault `ship`) and P6 (her real quick turns, recorded), `test_sub_garden` S7, and G11 of the calm garden: his own cost, under 0.5 ms a tick, apart from the place's own work (G10, still under 0.6). Together they are more than before. Not timed on a Mac.

## Films of the ship no longer shake the girl (26 Dec, ships thread; Gary: "Do you see the girl jittering around when swimming")
- What you will see: in films of the ship and her, she swims steadily. Nothing in the game changes: seen through the game's own camera she was steady already (one swim on sand measured: hips 0.2 px off an even path at 24 pictures a second, 0.03 px at 60; in the film 15 px, at most 20).
- FIXED at the root: a film tool's SceneTree._process runs before all nodes, so its camera stood on the last whole step while `view_smoother.gd` drew her between steps. `tools/film_eye.gd` places a film's camera right after the smoother and says where she and the sub are drawn; `tools/ship_look.gd` and `tools/sub_film.gd` use it. Films go at 30 pictures a second, so that every picture holds the same number of steps.
- Check: `tests/test_view_smooth.gd` V7 (planted fault --early), in `tests/run_game_root.sh`.

## Two corals that shone too much (26 Dec, hero corals thread; asked by the garden's lead)

- Mint plates kf_plate_b1, b2, b3_mint _v260 (`kit/deep_plates.py`, repaints finished plates): deep sea green, dark in the grooves and toward the stem, a narrow pale rim. v225 burnt out to a flat lime sheet in the sun. Same shapes and seats, only the names change.
- Red tiered table kf_tiers_a_rose_v259 (`kit/hero_tiers.py` 0.2.0, "calmrose"): its rim behind the girl looked like a string of lamps. Turning the skin's edge off, its fuzz down and the paint darker hardly changed it: the sun reaches only the front row of fingers there. The calmer paint AND a seat 40 cm further back, (4.55, 6.47, -7.22) for (4.35, 6.12, -7.22), cure it together.
- Placed in no scene.

## The flat gold stone at the garden's quiet stretch (26 Dec, rock thread; not in the scene yet, the garden lead joins it)
- What you will see: in front of the pink cushion and the orange brain coral there is clean sand, no longer a ragged gold patch like spilt paint. The stone behind keeps its form and colour.
- Cause: the far reef's stone stands there at half size, and a low part of it came through the sand as a sheet 5 cm high (14 cm at most, 1.4 m2), which the ripples cut into rags. `stone_own.py` now measures what shows over the sand in the place and puts thin outliers under it (`sink`), and repeats the source's growth at the place's size (`source`). New piece `v8_head_garden12_own_quiet`, list `stones_garden12.json`; replaces garden11_te in that one place only.
- Checks: check_head ALL PASS; run_calm_garden G1 to G8, G10 pass on main's scene with the new stone. Mac speed not measured.

## The small sub becomes a character, and Atlas is its eyes (26 Dec, ships thread; Gary: "The ship is also a main character", "Ship doesn't need an eye", "Atlas is its eyes if you read thalassa")
- What you will see: the sub in the calm garden sleeps low over the sand, its lamps nearly out and a slow light on its crown. When she comes near it hears her: the ring of the rotor on her side goes up, then the other, the lamps brighten and swing to her, and the heavy body comes round until its nose points at her. It bows once, lifts or lowers its nose to her, and dips its lamps once when she swims off. It has no eye and no face and never speaks: Atlas sees for it, and it turns to whatever he looks at. The lid on its crown is his place to land, a shallow dish with a ring of light. The two lamps have a dark collar, glass that is clearly on or off, and a soft beam in the water. In the cabin a round depth gauge with two needles (her depth, and the ground under her) stands where the right screen was; the dashboard has double ochre stitching, the seats have seams, and what hands touch is worn smooth. Getting in takes one clear way, down beside the hull and up through the ring: 7 to 11 s from 36 places all round.
- `core/m09_vessel/ship_mind.gd` 0.2.0 (engine-free: what it knows goes in, what it shows comes out), `vessel_rig.gd` _feel(), _shine(), `atlas` (his node or null, read: mind.sees), `look/ship_lamp.gdshader`, `look/ship_beam.gdshader`, `look/sub_dial.gdshader`, `look/cabin_finish.gdshaderinc`; `cockpit.gd` turn_of(); `aboard.gd` reach 5.5 m and three legs to the door. Models have their own folder in the project files, assets/vessel/r6/. Who it is, with sources: project files plans/ships/SHIP_CHARACTER.md. Prior work: Thalassa v20.19 vessel-descriptors.js companionSockets, kora-feed.js. Replaces the right screen and its water-all-round picture, and the camera eye the sub had on its crown.
- Checks: `tests/test_ship_mind.gd` C1 to C11 with planted faults deaf, stiff, restless, numb; `tests/test_sub_play.gd` (gauge needles, boarding from the edge of its reach); `tests/test_sub_garden.gd` S3 (she sits within 14 s; caught the old way round the hull at 17 s). Look at it: `tools/ship_look.gd` (HOUR for night, ATLAS to stand his body on the lid).

## Sea whips on flat rubble, bent by one current (26 Dec, hero corals thread; the wishes of the judges of rounds 73 and 74)

- kf_whip_a and b _v258, lavender and cream (`kit/hero_species.py` 0.4.0): the round stone with its cushion and tuft read as a flowerpot. Now a flat patch of old broken coral runs out into the sand, another shape for a and b. The stems leave it over about 25 cm, not from one point, and all bend one way, more toward the tips.
- The foot is flatter and wider, so a seat of v257 has to be set anew. Tried upright at scale 1: a at (-27.5, -40.5, -11.74), b at (-26.6, -40.5, -11.74) show the rubble with its rim in the sand; at -11.95 the sand hid it. Placed in no scene.

## A foot for the bare boulder on her way in (26 Dec, garden picture thread; not in the game yet)
- What you will see: the boulder with the sea whips no longer stands on the sand like an egg. Low corals of three sizes lie at its foot, a rose cushion with a pink leaf over it, orchid and gold beside it, a violet round coral at the end, and an orange round coral at the shaded end; behind the whips the rock stays dark and bare. At the domes one violet leaf coral stands on its stem in place of two that stood on their edges.
- Also: on her way out the left wall's bare step has one group with a gold tiered coral as its star (`garden_steps/left_wall_out.json`) in place of two round corals like stuck-on ovals. In the first view a small bush (the violet tube sponge beside it is gone again: it leant so far off the steep rock that its mouths gaped at her) joins the orange round coral and the rose shelf to the left wall's foot (`garden_steps/left_wall_foot.json`). And 343 corals on the rocks go 1 to 6 cm deeper into them (`feet_check.py` 0.2.0 `--rock --most .06`; with 15 cm the domes lost height, round 80): on steep rock the lower half of a coral's own stone foot stood out in the open like a brown disc.
- The loose tubes at the domes are now two tube sponges, each with one knobbly foot (kf_kit_tubes_violet_c and a, reef thread), set by the new `tools/blockout/crust_seats.py` 0.1.0: the foot's ring lies in the rock all round, no neighbour in a mouth. `tube_seats.py` 0.1.0 stays for the older loose tubes. Supersedes the seats of kf_calm_tubes_1 there.
- Four leaf corals in the shaded wall on her way out wear the lighter paint (kf_plate_b3_mint_v262); the big one near the sand keeps v260, because its right end stands in the sun.
- Why: two judges looked at the whole garden in eight views (round 79) and both called this view the weakest. Plan `garden_steps/boulder_foot.json`; 2,221 corals in all.

## A gold feather star at the domes and a giant clam half way in (26 Dec, garden picture thread; not in the game yet)
- What you will see: one gold feather star holds on to the big violet round coral at the domes, right beside her way, and leans in the current; half way in one old giant clam with a violet lip lies at a stone's foot beside the violet round corals. At the domes the coral before the violet round one is pink, and a tube sponge no longer lies on the rock like a broken cup. The ragged gold patch on the sand at the quiet stretch is gone, the leaf corals that burnt out to lime are deep sea green (one in full sun at the domes in a darker paint, v261), and the red table coral at the domes has a calmer paint (40 cm further back it lost its form, round 80).
- `tools/blockout/feet_check.py` 0.1.0: which corals stand neither in the sand nor on a rock, and seats them (6 of 566, all far from her way).
- Learnt: a small animal belongs where she swims past within 2 m, before a large smooth coral of the opposite colour (on a flat golden stone the same star read as a scribble). A clam sunk too deep: the sand cuts its lip in two. A coral's "light" number does nothing below .6 (`ReefCell.own_light`).

## Sea whips on her way into the calm garden (26 Dec, garden picture thread)
- What you will see: a tall bunch of violet sea whips with pale tips and a small one apart bend in the current a hand's breadth from the big bare boulder on her way in, their rubble feet nearly under the sand, one small rose coral between them. One small animal in a view, never a sprinkle.
- Plan `tools/blockout/garden_steps/small_animals.json` on the scene of the quiet stretch; 2,209 corals (2,206 before). `garden_step.py` 0.5.2: a group may be "soft" (nothing to bump into) and is refused where somebody lives (the clownfish family .85 m, a "dwell" place its radius + .6 m); a kind may keep its near shapes farther off ("fine", read by `scene_place.gd`), for one whose paint is finer than its coarse triangles.
- Learnt: bent stems seen along their bend read as straight sticks: turn the bend square to her look, and look at a stem's whole length: against the rock two ran into it and their tips floated. A thin upright needs a dark, even thing behind it to be seen from 9 m. A crusted foot stone reads as a flowerpot, a flat rubble patch as grown. Not in the garden yet: the giant clam (upright on a bare face it reads as a brooch, tipped under a ledge as torn foil) and the feather star.

## Softer shadows between the corals of the calm garden (26 Dec, water and light thread; Gary's yes 26 Dec 7:08 PM Bangkok)
- What you will see: under and between sunlit corals the shade is soft and keeps the coral's own colour; the hard, nearly black patches are gone. The sand's shadows are warm brown, not navy.
- FIXED at the root: a still thing's cast shadow took the whole sun away and left only dim blue light. Water throws part of the sun's beam a few degrees aside on its way down, and that part comes round a branch or a stone; animals' shadows have had it since 14 Dec, corals' and stones' had not. New level number "shade_open" (garden .2, everywhere else 0 = as before) on the sun itself (`WorldRoot.light.shadow_opacity`), so every material takes it. Costs nothing: no new reads. Test T18.

## Sea whips with a deep foot and pale ends (26 Dec, hero corals thread; asked by the garden's lead)

- kf_whip_a and b _v257, lavender and cream (`kit/hero_species.py`): each rod starts deep in its own colour and its last tenth is pale. Shapes, stone and seats are those of v255, so only the name changes. Seen in the garden from 3 m, placed in no scene.

## Plants that sway keep their fine edges (26 Dec, hero corals thread; found by the garden's lead)

- Swinging sea fans went ragged and pale at the tips. 1c9e70b1 gave them the look back that TAA needs, but it never spoke: WaterSway reads the renderer's TIME once, and begun in the first drawn frame the rounding gave -0.0001, which means "not known". Now it never goes below 0 (`adapters/godot/water_sway.gd`).
- The same rounding could set the clock up to 0.12 ms ahead. Then the drawn frame counted as the look back too and nothing seemed to move. The look back now begins a millisecond ago (`look/water_sway.gdshaderinc` sway_ago). Grass and soft corals use the same line.
- `tests/test_sway_clock.gd` (nightly) fails if either comes back. Filmed in the garden before and after, 30 pictures a second, 960 x 540.
- What stays: TAA itself still softens a thin net that moves about a pixel a frame.

## A cabin she works with her hands (26 Dec, ships thread; Gary: "One of the core design principles that dictated thalassa design is a diegetic design. Like in firewatch or other games. Tactile.")
- What you will see: a small console between the sticks with a lamp lever, an orange plunger for the sonar and a charge dial with a needle. Press the key and her hand leaves the stick, presses the plunger or throws the lever, and it happens at her touch; the plunger comes up again as the sonar gathers itself. The sticks lean as she steers. The aiming ring on the glass, the charge bar and the line of key names are gone: the line of light along the dashboard glows orange on the side where rock is close, and the sub shows its controls on its own screen as she sits down. The pad lets her fingers feel the plunger, the lever and a knock.
- `vessel_rig.gd` reach(), `core/m09_vessel/small_sub.json` controls, `look/sub_line.gdshader`, `tools/small_sub` console(), lever(), push(), dial(); `arm_hold.gd` takes `quick` in a grip record. Prior work: Thalassa core/ik-rig.js (her hand reached for the light switch) and its switch strip.
- Check: `tests/test_sub_play.gd` case hands (reach, touch, delay under 0.9 s, hands back on the sticks), run with AO_GIRL_BODY=girl.

## The small sub's cabin front, built as one piece (26 Dec, ships thread; Gary: "Make it 10/10. Perhaps you want to do more research")
- What you will see: from her eyes one dark dashboard runs along the glass and carries both screens, a quarter larger, under hoods. Between them a white compass ball floats level and keeps to the north; a scallop on a thread swings when the sub starts, stops or turns; a thin line of light runs under the edge. The white arms outside have dark matt paint where they faced her, so the reef is the brightest thing in view. A knock shakes the cabin and her hands, not her eyes. Her new hands close round the sticks.
- `tools/small_sub/cabin.py` dash(), `sub_b.py` compass(), charm(); `vessel_rig.gd` _loose(), _jolt; `look/sub_glass_within.gdshader`, `collar` and `dry_r` in `look/painted_shell.gdshader`. Research with sources: project files plans/ships/COCKPIT_RESEARCH.md.
- Checks: `tests/test_sub_play.gd` also measures the swing, the compass and the knock (planted fault stiff); near model 49,723 triangles.

## The driver's view of the small sub, and a sub that waits in the calm garden (26 Dec, ships thread; Gary: "Check thalassa and improve upon that")
- What you will see: from her own eyes in the sub both screens stand whole in the picture, with her arms at the sticks. Left, the sea floor from above, the way she came, the way she is turning, the door to the next place with its distance, and what the sonar (R1, R) finds. Right, how deep, how much water below, how fast, and the free water all round. A fine ring on the glass shows where the nose points and lights up toward what is close. In the calm garden the sub waits by the way out; it stops 10 m before the Canyons door and she swims through.
- `adapters/godot/cockpit.gd` 0.2.0, `look/sub_sea_map.gdshader`, `look/sub_sight.gdshader`; places name their subs in profile.json `vessels`; `place_door.gd` stays shut for a vessel; the lamps have a switch (D-pad up, L). Seen from her own eyes in a vessel the girl is drawn without her head (`girl_model.gd` headless). Once her new hands are in main (PR 755) they close round the sticks by themselves (`grips` in small_sub.json).
- Checks: `tests/test_sub_play.gd` 23 cases, `tests/test_sub_garden.gd` S1 to S6, each with planted faults. The waiting sub costs nothing while she is more than 20 m away.

## Ripples of light like a film's (26 Dec, water and light thread; Gary: "Caustics. Can we make it Perrier? Like in subnautica 2", "Prettier", "Tastefully"); his yes to the clip 26 Dec, 6:25 PM Bangkok
- What you will see: on the garden's sand a connected, slowly drifting web of soft, warm light: faint lines, bright knots where they meet, a thin rainbow at their edges, calm ground between. Before, all lines were thin, white and equally strong, and nearly turned off ("net" -.7).
- Five new numbers of a level's water, each off by default, so no other place changes (test T17): "net_long" only waves longer than this draw the net (the garden .95 m: whole lines round calm cells that the eye can follow; with every wave a line lived a tenth of a second), "net_soft" x the width of a line's soft edge, "net_knots" weak lines step back and knots roll off softly instead of burning out, "net_dark" x how dark the ground between goes, "net_hue" how far red and blue part at an edge (1 = as water bends them under this sun).
- `look/sun_screen.glsl` 0.5.0: the hue shares the b channel with the movers' shade (the digits hold the shade, the power of two and the sign the hue), so the picture is no wider and nothing is read twice (`look/sun_screen.gdshaderinc` sun_seen_shade, sun_seen_hue; test N8). Two more reads of the net's map a pixel, only where a level asks.
- LEARNT, from the game's own trailer: its lines are not sharp and not many. Beauty came from the difference between faint lines and bright knots, and from colour at the edge, not from strength. On sand near white a line has nowhere to go: the ground between must give up what the line gains.

## The open antler coral, rougher close by (26 Dec, hero corals thread; asked by the garden's lead)

- kf_thicket_g_teal_v256 and kf_thicket_g_lilac_v256 (`kit/hero_upright.py` 0.2.0): small cups along every arm, denser toward the ends, uneven ends and three short side knobs. Outline and seat are those of v249, so only the name changes. The teal is deeper, since the old one went white in the sun. 24,000 triangles near, 9,000 at the first step.
- Seen in the garden at its own seat from about 4 m. Placed in no scene by this entry.

## Sea whips on a stone of their own (26 Dec, hero corals thread; asked by the garden's lead)
- What you will see: the two taller bunches grow out of a low crusted stone, about 45 cm wide, with a salmon cushion and a tuft of mint fingers on it. Alone on bare sand they looked planted (both blind judges).
- `kf_whip_<a|b>_<lavender|cream>_v255` (pack `kf_whip_v255`) for v253; the smallest bunch keeps v253. The seat is the sand's height: the stone reaches 15 cm up and 10 cm down. `hero_species.py` 0.3.0: `stone`.

## Four fish Gary said yes to: a new convict surgeonfish, a squirrelfish, a freckled hawkfish, a Picasso triggerfish (26 Dec, fish maker thread)
- What you will see: the convict surgeonfish that grazes the lagoon and the calm garden has thin sharp bars, lemon back, white belly and a clear pale eye; its small copy, drawn beyond arm's length, holds the same sharp bars (128 texels long before, 450 now). The other three are ready for places to cast; no place holds them yet.
- Each was read by hand off one sharp flat photo of a living fish (measured only) and finished by hand words that every rebuild keeps (`creatures/tracer/living/`). Records: project files, `plans/species_system/draft/records_from_photos/*_26dec.json`.
- Packs: `acanthurus_triostegus_nemo` r2_dec26 (replaces r1), `sargocentron_spiniferum_nemo`, `paracirrhites_forsteri_nemo`, `rhinecanthus_aculeatus_nemo` r1_dec26 (new). School species `surgeonfish`, `squirrelfish`, `hawkfish`, `triggerfish`.
- Not in: moorish idol and threadfin butterflyfish ("Not yet, keep working on it"). New floor, Gary 26 Dec: "Raise the bar for fishes, use the latest approved fish as the floor".

## Elkhorn coral, rough and uneven (26 Dec, hero corals thread; asked by the garden's lead)
- What you will see: palms with small knobs, notches and broken ends, no two of one width or length, pale tips that fade into a darker body. From 7 m the first ones looked like even blades of a toy.
- `kf_elkhorn_<a|b|c>_honey_v254` (pack `kf_elkhorn_v254`), same seats and size as v251, which it replaces once the scene names it. `hero_species.py` 0.2.0: `rough`, `vane`.
- LEARNT: stumps on the trunk came out as bulbs; the unevenness belongs at the growing edge.

## The sea fans can move (off, AO_REEF_SWAY=1), and sea whips, a second new kind (26 Dec, hero corals thread; whips placed in no scene yet)
- Off in the game until a swinging fan stays sharp (it turned soft while it moved). Once on: the calm garden's sea fans nod slowly with the swell. All 149 stood still until now: only fans placed by `DressCell` had joined the water's current, those of the reef cell had not.
- `world_dress/reef_cell.gd`: fans and whips have a material of their own stiffness (`BEND_FAN` 0.4 s, `BEND_WHIP` 0.5 s) that joins `WaterSway`; the height of a colony goes with its draw (`_rise`). Their shadows bend with them. `AO_REEF_SWAY=1` = they move. Only where the reef wears its living skin (the garden), so the lagoon is as it was.
- Sea whips: a loose bunch of 6 to 9 thin rods, 1.0, 1.4 and 1.9 m tall, lilac or cream; `kf_whip_<a|b|c>_<lavender|cream>_v253`, pack `kf_whip_v253`, no solid blocks (swim through). `kf_elkhorn_b_honey_v251`: a third elkhorn.
- LEARNT: a thin bunch must not take the reef's dark heart (`_life`), or it turns to dark blades of grass. A blade coral was tried in five outlines and dropped: closed it is a cake, open it is the elkhorn again.

## Elkhorn coral, a new large kind for the garden (26 Dec, hero corals thread; placed in no scene yet)
- Gary, 26 Dec: "Feel free to create more species, using the same rule of arrangement and pleasant aesthetics". Few arms that leave a short trunk and widen to broad palms with a notched edge, honey yellow. Nothing else in the garden has that outline.
- `tools/reef/kit/hero_species.py` 0.1.0; pack `kf_elkhorn_v251` (`kf_elkhorn_a_honey_v251` 1.5 m wide, 12,000 triangles near; `kf_elkhorn_c_honey_v251` 0.8 m, 6,000), five levels each.

## Three new small species for the calm garden: feather stars, giant clams, mushroom corals (26 Dec, reef thread; Gary: "Feel free to create more species")
- Not placed yet: nothing in the game changes until the garden's lead sets them in a reef and Gary has seen it.
- Feather star (`creatures/soft/feather_star.py`, six kinds in `SoftLife`: gold and wine red, about 40 to 60 cm across, three builds of 15 to 21 long arms whose ends curl): soft life, so its arms move with the water and fold when touched. `look/soft_life.gdshader` 0.6.0: a side branch of an arm says which way it faces (UV.y over 5).
- Giant clam (`tools/reef/kit/giant_clam.py`, three old ones of about 60 cm, pale fluted shells that carry the outline from afar, between them a narrow mantle in blue violet or turquoise; closed all round, because a colony's shadow is thrown by its far side) and mushroom coral (`tools/reef/kit/mushroom_coral.py`, ridged discs of 14 to 34 cm, a brown body with jade or plum ridges): true shapes at five levels, each laid anew, so no fold and no rib is lost to a simplifier.
- Places: `tools/reef/perch.py` finds the highest free tips for the stars, `tools/reef/nest.py` a free pocket in the rock for a clam and the sand along a stone's foot for families of five to eight discs round one large old one.
- Broad bush (`kf_kit_bush_<teal|rose>_b1..b3_v254`, after Pocillopora): low and wide, few thick blades with a notched crest; `tools/reef/mix_in.py` gives a share of a hill's bushes this form. One bush was counted thirty times on the first hill. Round thick arms were tried first and read as fingers.
- Second round, after two blind judges: bright blue clams read as ornaments, smooth jade discs as sweets, a 30 cm star as hovering, dark stems made a bush fall into loose blades at 5 m. Judge a small species at 3 m and 5 m before it is handed on.
- New tube sponge (kf_kit_tubes_<violet|gold>_<a|b|c>_v259, tools/reef/kit/tube_sponge.py): five to seven tubes of clearly different height, one tall leader, out of one knobbly crust that flares over the stone and may be sunk up to 15 cm. In no scene yet.
- Giant clam v258: its collar wears bare stone. The coral shader gave it the velvet of a living coral, which made it look like meat; bare stone inside a coral's or shell's file now says so (UV.x -1, seabed_surface). Broken pieces of 2 to 5 cm worn round, a ragged edge that runs out flat and on below the sand, a paler rim on the mantle.
- A feather star is seated: a dark foot, arms deep rust at the root and bright only toward the tip, and real shade under the middle of its crown at every distance (soft_life.gd `foot_shade`), where its single arms are finer than the shadow map.
- Giant clam v257: the coarser levels lay their points on the shell's own folds and yearly bands, so the ribs hold at every distance; a quieter mantle with few spots; a collar of crust and rubble grown round its lower third closes the join to any stone.
- Fourth round: from 3 m on a feather star turns into fewer, thicker arms (12, then 8 of 20) instead of a smudge, and its shadow, finer than the shadow map, thins out by 3.5 m; other soft animals are unchanged.
- Third round: a clam whose mantle hides its shell reads as a hose from 4 m on; the shell must be seen first.
- Learnt: spots painted on a surface need four points of the mesh across, else they come out square; a thin hem on a soft lip reads as cloth, a hem that tucks in under itself as flesh.

## The girl's hands: new, and they hold things (26 Dec, girl in the game thread; Gary: "Girl hands need an upgrade, look good and must function well too with other controls/handles/grips", "See if you can use ready made motion too")
- What you will see: plump soft fingers of a child, no tendons or wrinkles, small rosy nails, in place of thin pointed ones and a crumpled thumb. She reaches for a rail, a control stick, a small handle or a button, opens her hand on the way, closes finger by finger until each one touches, stays on it while it moves, and lets go.
- `tools/girl_light/hands.py`: a real child's hand (MakeHuman's child with 42 % of its baby, CC0; `hand_child.py`) on her own finger joints, which are MakeHuman's joints already, parts of their own with a sheet of 1024. As many triangles as the old hands. Second round after Gary's "Her hands look too old": a smoothed grown-up's hand still looked grown up. Third round ("Any open source hand models? Also shading seems to hard"): the child's hand, and `skin_soft` in look/girl_light.gdshader (face and hands alike: light creeps round the form, the shade stays warm). Pack assets/girl/light_r6c.tar (girl.glb and the two sheets; the rest stays in light_r5).
- `core/m04_body/hand_grip.gd`: where a thing lies in her palm and how far each joint bends until the skin meets it; worked out once for each thing (about 20 ms), then kept. `core/m04_body/arm_hold.gd`: her arm's way there and back, last pass on the drawn pose. `girl_model.gd`: `hold(side, record, part)`, `let_go(side)`. Records: project files plans/companions/GRIPS.md.
- Ready-made motion: recorded hands of 22 people (KIN-MUS UJI, CC BY 4.0), `tools/mocap/people_hands.py`, assets/girl/walk/hands.json.
- Cause of the old look: her hands came from the base body, blown up by a quarter; and every grip was one fixed curl whatever she held.
- A record may say `through` (metres): a grip in a window, the open hand goes straight in before it closes (Atlas thread). She may change her mind on the way without a jump.
- Guarded by `tests/test_girl_hands.gd` (two planted faults). Not yet: the dolphin ride still uses the fixed curl; nothing in the game's places calls `hold` yet, the submarine and Atlas will.

## A new moon wrasse and bluestripe snapper, and quieter faces (26 Dec, close fish thread; Gary's yes, "Both")
- What you will see: a moon wrasse whose green bands run into its eye, with a clean cheek and scales that begin sharply behind the head; a bluestripe snapper with a slate brow that turns blue green, then yellow; and faces whose scales are felt more than seen. On both sides of each the gill cover lies closed: no black dash along the throat.
- Gary, 26 Dec, on the snapper's face: "Not entirely sure if the scaly face is better. Maybe need to tone the scales a little bit. More tasteful." Each small scale of a head wore its own paint and lean as strongly as a scale of the flank, and small things of one contrast read louder. Style `near_skin.face` 0.45 (`coat/skin.face_scales`): under half of the flank's paint and lean, two thirds of its relief, on every species once it is built again; `record.style.face` sets it for one, 1 = as on the flank.
- `engine/godot/tools/keyframe_fish.py`: each fish of a posed group also has its own turn, left or right (`TURN`), and a tail fin goes along with its root instead of hooking at its tips. Seven posed snappers and the small school for the garden's key picture: `snapper_posed_3.tar`.
- Packs: `thalassoma_lunare_nemo` r6_dec26 (replaces r5_dec26), `lutjanus_kasmira_nemo` r18_dec26 (r17_dec26), `abudefduf_vaigiensis_nemo` r7_dec26 (r6_dec26: the same fish with a quieter face).

## Specks no longer stand along a gill cover, and scales begin one by one (26 Dec, close fish thread; maker and living data, first used by the two fish above)
- What you will see once a species is packed again: no row of long black dashes along a bluefin trevally's gill cover, like the teeth of a comb; behind a bare head the scales begin sharply, each one there or not, where they faded in like airbrush over four rows.
- Two causes of the comb. A gill slit is open in the mesh, and a grown pattern lines its marks up along an open edge; the strip of cover along it had also been drawn back to the body's lip for the flattening and got about a third of the texels. `uv.slits_shut`: the body's lip, hidden under the cover, comes to the cover's edge instead. And the cover's fold turns into view as it lifts, wearing the edge's own colour drawn out: a speck that reaches the free edge (`coat/skin.free_rim`) is now left out whole (`maps.whole_off`).
- `coat/skin.whole_scales`: up close (near skin only) the soft share of scaled skin is decided scale by scale. Named by a blind judge on the moon wrasse: "the nape dissolves in an airbrushed blur between the smooth head and the scales".
- `record.style.clouds` (1 when unsaid): how far a coat's broad patches stray from its own hue. A silver fish's skin strays most, and on a trevally's bare brow that was muddy green and lilac clouds (blind judge 15); at 0.35 it wears one smooth head from olive to silver.
- `record.paint.ground.regions`: a head's colour can reach over the brow (`above`) and end in a silver throat (`silver_below`), as a jack's brassy face does. The bluefin trevally's measured face colour was so faint that the style took it for grey and dropped it whole (chroma 8 under a limit of 10): a chalky cheek, named by a blind judge. Test `test_a_brassy_face_reaches_the_brow_and_ends_in_a_silver_throat`.
- `creatures/tracer/living/snapper.json`: this morning's blunter snout and lower mouth are taken back. Built and judged blind beside the game's snapper they lost all four views (66 against 74 of 100). The moon wrasse's new face won all four (75 against 64).

## Sunny cream sand on her way into the calm garden (26 Dec, garden picture thread, with the water and light thread's sand)
- What you will see: from behind her the lane into the garden is bright cream sand in the sun, where it was brown grey with large dark patches.
- Taken from the entry below: the two wide sunny places along the lane, the paint of its own for deep sand ("sand_deep"), and the pools of sun that fall where they are aimed. The rest of that entry is in the code but NOT switched on in the garden: the darker sand (.56) stood brown half way in, less sunny than the garden Gary chose; the garden keeps "sand" .98, "net" -.7 and its open surface.

## The calm garden's light, next step (26 Dec, water and light thread): switches; the garden uses only the sand's part, see above
- What you will see: each view has one coral in the sun and the rest a step back: the violet tower at her start, the large lilac brain coral half way in and at the domes, the teal shelf at the pink ledge. Above the star the water has a few sharp glints, everywhere else it stays one moving skin; wide patches overhead are pale turquoise with small ripples inside, never a white sheet. The open sand is a fifth darker with a quieter net of light, still cream, so the corals are the brightest thing in the picture.
- FIXED at the root: a level's pools of sun ("places") were worked out 2.4 m too deep, because the level's light was given without the sea's own height, and fell 1.6 m from what they were aimed at, in the game (`blockout/blockout_level.gd`) and in its key frames (`tools/blockout/place_keyframe.gd`). Now `BlockoutLevel.light_frame`, test T15. The Coral Trees' five pools and the garden's older ones are moved by just as much, so they fall where they fell before.
- New level water numbers "under_patch" (0 = not; the garden .85: pale patches get a firm, uneven edge) and "under_inside" (0; the garden .6: ripples inside wide patches), `look/sea_under.gdshader`: one more texture read a pixel of surface seen from below, only where a level asks. Not timed on the Mac.
- New level water number "under_top" (0 = as it falls; the garden 3.5): how bright such a patch may get, x over the level water. The hue goes by the light that is left: turquoise first, pale only in the brightest; the pale tone at half its light is beige.
- Sand (round 65, both critics: "no star can lead"): "sand" .98 to .56, "sand_pale" .42 to .4, "net" -.7 to -.89. Half way in the near sand goes from 223 to 185 of 255 and keeps its yellow (Lab b 20). Tried: "sand_pale" .52 goes grey where the shade drifts over, .3 caramel; "sand" .43 brown.
- Her way in, seen from behind her: the sand is sunny cream, where it was brown grey with large dark patches. Two wide places along the lane keep the drifting shade off (none falls under her as she comes past the first hill); the pink table coral at its end stays the brightest thing there.
- New level water numbers for the floor: "sand_deep" (0 = "sand" everywhere; the garden 1.05), "sand_deep_pale", "sand_deep_red", "sand_deep_m": a paint of its own for sand that lies deep. The lane is 12 m down, the middle 9 to 10, and the paint darkened for the bright middle read as mud there. More sun alone washed out hill and water. "sand_deep_shade" (1 = true; the garden 1.4): x the soft light there, so shade on the lane is no dark hole (a cooler "sand_cool" 1.2 turned the ledge grey green). `look/ground_surface.gdshader`.
- `tools/blockout/level_stills.gd`: a look may change the level's light, "light": {"sun": {...}, "water": {...}}.
- New "glints" of a level's sun ([[x, y, r]], at most two, `adapters/godot/sun_map.gd`): where on the surface "under_patch" acts. None named = everywhere, which two blind critics read as torn paper (round 61).
- "sunny" of a place may go below 0: it then holds the drifting shade on itself, so a neighbour of the star steps back.
- Tried and left out: a hard, finely laced rim (it flickers, seen on film at 30 pictures a second); a pool of sun on the whole violet mound (burns its column and the sand beside it at the domes); a least light for the darkest hollows (5 of 255 at most).
- Two spots half way in are no longer named in the profile's "sun_on": they lie in shade on purpose.

## The gill cover lies over the body on both sides (26 Dec, fish faces thread)

- On one side of every close fish the gill cover's lower edge was tucked IN under the flank: a hard black dash along the throat (named by judges on the moon wrasse and the trevally). The near level told the cover from the body by which edge lies further forward on the whole, a coin toss along the throat. It now goes by where each edge's own skin leads (`cage/near.py` `_is_cover`). Right on both sides of all 57 builds at hand; test in `test_maker.py`, the two edges swapped as planted fault. Fish show it once built again.
- With the cover on the right side a second fault showed on the moon wrasse: a small open slot with straight corners. Each point of the body's lip asked only the skin beside it which way "under the cover" is, and three points went out instead of in. The whole edge now gives one answer (`_gill_shut`). Seen on the wrasse shut, on two breaths and wide open.

## A breath opens a fish's mouth in its middle (26 Dec, fish faces thread)

- What you will see: when a fish breathes, its lips part as a short soft lens in the middle, as living clownfish hold them, and their sides stay together. Until now a broad flat snout opened from side to side as one straight slit.
- `creature_school.gdshader` `lip_turn` counts how far to the side a point lies (`LIP_SIDE`, `lip_wide`), not only how far back. Test S57, with the old rule as planted fault. Holds for every fish with a jaw; a wide gape opens as before.
- For the clownfish's next pack: teeth less than half as long, and the iris in the face's own orange (`work_dec25_faces/clownfish_round10_block.json`).

## The clownfish's new face, and a sergeant major with a scaled one (26 Dec, close fish thread; Gary's yes, "Both")
- What you will see: a clownfish with a lower forehead, a brow that sits between two raised eye sockets, eyes that look at you, fuller lips, and a face as deep orange as its body; a sergeant major whose face wears real scales. On all five close fish: smooth chins and lips, no white streak on the forehead.
- Packs: `amphiprion_ocellaris_nemo` r14_dec26 (replaces r13_dec25), `abudefduf_vaigiensis_nemo` r6_dec26 (r5_dec26).
- They use the rules of "The clownfish's head, measured again" (clownfish) and "Every scale wears one colour" (both).
- Judged blind: the clownfish picked in 4 of 4 views beside the one Gary had seen (66 against 50 of 100), the sergeant major in 2 of 2 beside the game's (66 against 54). Named on the clownfish: eyes still larger than a living one's, a mouth that is one straight slit.

## Clean chins, no white patch on bare brows (26 Dec, close fish thread; the fish shader, shows on every close fish)
- What you will see: the outline of a close fish's chin and lips is one smooth line, where it had small saw teeth; an orange brow in full sun stays orange.
- Cause of the saw teeth: a point's share in each bone of the head is stored as a byte, and rounded bytes can add up to 256 of 255. `creature_school.gdshader` `head_pose` and `fan_pose` held what is left of the skin at 0 there, so such a point was drawn 1/255 too far from the fish's middle, 0.002 of its length beside its neighbours. What is left may now be less than nothing, and the sum comes out right.
- Cause of the white patch: the sun's own spot and its broad shine on bare skin. A clownfish's brow painted black still stood at 0.15 of white. `HEAD_ROUGH` 0.65 (was 0.45), `HEAD_DULL` 0.93 (was 0.8).

## Three more faces, measured again (26 Dec, close fish thread; maker and living data, no pack uses it yet)
- The four other close fish laid over living ones from the side, outline, eye and mouth. The sergeant major fits. The moon wrasse's eye stood at 0.46 of its head's height (living 0.58 to 0.65); the snapper's eye 0.011 of the length too low; the mouth's line of snapper and trevally began at the snout's very tip, a duck's bill; the trevally's had never been read.
- Living files may say where the mouth's line starts (`mouth.front`), how tall the lower lip is (`mouth.lip_low`) and where the gill openings end under the throat (`cover.apex`; the wrasse's ran on under its cheek as a black slit). `living.marks_with_eye`: a face's painted marks go with its eye.

## The clownfish's head, measured again (26 Dec, close fish thread; maker and living data)
- Gary, on the newest clownfish: "the face could use reworking before merging", "The overall shape". Beside ten living ones its forehead stood 0.016 to 0.02 of the length too high, its chin too weak, and its upper lip spanned 0.65 of the pupils' spacing (living 0.8 to 1.15).
- `creatures/tracer/living/clownfish.json`: the head's outline from four living fish on one grid; a broad muzzle; a snout that is narrower above than at the mouth, so both eyes look past it.
- Records may say how high the soft ring of skin stands round the eye: `skeleton.eye.rim`, `rim_low` (`form._orbit`); not stated, every fish keeps what it had.
- Its eyes face forward as living ones do: the record asked for 36 degrees and the maker gave 18, for want of room for the ball. Living data may now give that room (`eye.bulge`, `eye.groove`). Lips fuller and rolled out.
- After a first blind judging (better from the side and three quarters, a frog's mouth head on): the mouth's line is 0.62 of the white ring wide in the game's picture (it was 0.70; living ones 0.53 to 0.59), the eyes stand inside the ring's outline, the cheeks under them are fuller.
- Bare skin is one smooth hide again: the small fields it is laid in stray a third as far in lightness as scales do, and none of them glints (`coat/skin.own_tone` bare). Judges saw salt on a trevally's lips, mould on a snapper's snout, flakes on a clownfish's chin. Scaled faces (sergeant major) keep all of it.
- The brow wears the back's own deep orange (`paint.ground.face` 0.95, was 0.2): a lighter orange came out peach in the garden's sun.

## The surgeonfish cross her way into the garden (26 Dec, ecosystem thread; asked for by the garden's thread)
- What you will see: as she swims into the calm garden for the first time, fourteen striped fish stream over the open sand in front of her, from the stones on her right to the foot of the hill on her left, and come down there to graze. Rush in, and they turn back.
- `core/m35_lives/graze.gd` 0.4.0, record key "graze" `cross`: a level names one place on her way; her first calm coming sets the moment, her pace theirs. Numbers and why 2 m/s sees less than 1 m/s: `sandboxes/grey_graze/PASS.md` G11, `tests/test_graze_cross.gd`.
- Fish with a pigment coat keep their stripes and spots at a distance (`_PIGMENT` `mark_bias` 0, was 1): the softer drawing was made against glittering specks on silver fish and wiped out a surgeonfish's thin bars.
- `tests/test_lagoon_graze.gd --from` looked from 2.4 m too low (levels count from the water's surface).

## The girl sprints and jumps like a person (26 Dec, girl in the game thread; Gary: "Sprinting and jumping would be good too")
- What you will see: with the run button all the way down she works up from a jog to a real sprint, 3.8 m/s instead of 2.45 (half way down is still the jog). Before a jump from a stand she crouches and springs, and gives in her knees when she lands; out of a run she leaps off one foot and runs on. Before, every jump was one stiff pose with the arms held out.
- Real people's recordings (CMU mocap, free for games; assets/girl/walk/CREDITS.md): three faster runs in people.walk, three jumps in the new jumps.walk, played by core/m04_body/people_jump.gd to the motor's own clock and height. How high and far she jumps is as before. She eases back to a jog before the water, and jogs on stairs and up to ledges, where the recordings do not carry her.
- Cured in her recorded walk: a knee that snapped for a tick at a change of recording, a boot that jumped back 10 cm after passing the other, a boot swinging into a wall beside her, a boot let go just after it landed.
- Only her: the grey swimmer moves as before. AO_GIRL_JUMP=own and AO_GIRL_SPRINT=0 bring the old ways back for comparing. New check J163, planted faults stiffjump and jogonly.

## Four new close fish: bluefin trevally, sergeant major, moon wrasse, bluestripe snapper (26 Dec, close fish thread; Gary's yes, "All but the clownfish")
- What you will see: the trevally has a grown fish's slim body, black specks and see-through blue fins; the sergeant major's bars run straight and are toothed by its own scales, over white that is white; the moon wrasse wears its red lines over its whole side; the snapper's scales run on over its belly. The plastic streak on their foreheads is gone, and silver sides flash scale by scale. Today's clownfish keeps its shape and paint; the new light on its skin is the shader's and reaches it too.
- Packs: `caranx_melampygus_nemo` r17_dec26 (replaces r16), `abudefduf_vaigiensis_nemo` r5_dec26 (r4), `thalassoma_lunare_nemo` r5_dec26 (r4), `lutjanus_kasmira_nemo` r17_dec26 (r16); their records beside them in the store. The older packs stay in the store.
- They use the rules of the entries below down to "White skin reads as white in the shade", but not yet the newest ("Every scale wears one colour").
- Judged blind beside today's (garden light, side and front, 26 Dec 07:12 Bangkok): the new one picked in 8 of these 8 pairs.

## Every scale wears one colour (26 Dec, close fish thread; maker code, no pack uses it yet)
- What you will see once a species is packed again: heads that are living skin instead of a smooth, airbrushed ball. Silver faces glint scale by scale, and where two colours meet they meet scale by scale in a ragged line (a sergeant major's yellow runs out over single scales, as on living ones).
- Cause of "clay", "plastic", "heads smoother than bodies" (nine blind judges, 23 to 26 Dec): a coat's colours ran into one another texel by texel, and nothing on a head was as small as the scales it is made of. Now each scale takes its paint from a point a step off its own place (`coat/skin.own_paint`), strays a little in lightness, and one in ten faces the light (`own_tone`, by how much silver the coat holds and how much room there is above it; long scales stray less). Bare skin is a mosaic too, of small fields between its pores (`bare_cells`). Marks with an edge of their own (specks, bands) stay as they were drawn.
- Only the close fish has it (`body_base_own.png`, `near_skin.npy`); on a school's fish a scale is under a pixel.
- A head's scales sit in their own places (`coat/skin.head_places`, `head_scales`), strewn close over its skin, each over the one behind it. The body's rows were read on over the head, and where a head grows deeper every row ran steeply across it: tall thin shingles.
- Record: `style.own`, a share (a wrasse's bare head is smooth, a clownfish's slime velvet); `scales.head`, how plainly the head's scales stand (`show`) and how far forward they begin (`front`, in eye diameters: a sergeant major is scaled to between its nostrils), how long they are (`size`, in scales of the flank) and how wide the bare ring round the eye is (`rim`, in eye radii).

## Heads that are skin, fins that glow (26 Dec, close fish thread; maker code and shader)
- What you will see: no bright white streak down a close fish's forehead any more, an orange or yellow fish that keeps its colour right down to its chin and belly, and (once a species is packed again) fins that are one even glow with hair-fine rays in it.
- Cause of "glazed plastic heads" (eight blind judges): the wet film draws a clean bright line where a form turns tightly, meant for lips and the gill cover's edge, and every rounded forehead turned tightly enough for it (`creature_school.gdshader` `FILM_TURN` 80, was 20). None of 14 photographed living clownfish and trevallies carries such a line: skin in water is all but index matched. `HEAD_GLEAM` 0.03 (was 0.42), the film's broad veil round that line is a third as strong (`FILM_WIDE`; it washed an orange head out to peach), and the sun's own spot on a bare head is never sharper than `HEAD_ROUGH` 0.45. These show on the fish already in the game.
- Cause of "muddy brown undersides": what little light a pigment's shade side gave back drowned in the water's blue veil, and dark orange with blue in it is brown. A pigment's shade side takes 0.6 more of the water's light (`PIGMENT_GLOW`; pale skin has its own, `pale_fill`).
- Cause of "fins like pleated card": the hairlines between the rays were painted as maroon furrows (style `fin.band` line 0.15, was 0.42; deep 0.25, was 0.8), and the sheet itself still hung in folds (`cage/near_fins.py` `SOFT_FLAT` 0.12, was 0.4). Beside two living clownfish both were three times too strong.
- Cause of "pinkish white skin": the garden's film adds about 6 to the red of every pale skin. White is painted that much greener (`ao_style` own `pale_a` -6) and the light given back to pale skin in the shade is a cooler white (`PALE_HUE`); where a yellow back fades into silver it no longer turns peach (`PALE_FROM`), and two pigments that meet on a belly have no black outline between them (`PALE_GREY`).
- Cause of "saw edge on a side fin": the notches between the ray tips were straight cuts; the edge is one curve over the tips now (`cage/near_fins.py`). The brown pad at some fins' roots was a median of web and rays; it wears the commonest colour instead.
- Cause of the thin pale line along the back under low fins: a foot of flesh keeps the skin's own shading until it stands clear of it, and a low foot never did, so all of it was lit as the ridge of the back, flat to the sky. It turns by its share of the way up now (`cage/fin_foot.py` `TUCK_LIT_UP` 0.4).
- `PIGMENT_GLOW` is given only where the picture is dim (`GLOW_LIT` 1.8): over open white sand the bounce lights the lower half already, and the same extra light took the roundness off an orange head.
- Bars toothed by the fish's own scales: a mark with `step` takes a scale whole or not at all (`coat/skin.scale_mean`, `lace` step), and the tracer keeps only the bar's course (`coats.trend`, spec `step`). Before, the teeth of the traced fish's scales were painted across our fish's own.
- `scales.net`: how plainly the pigment draws the scales, apart from how far they stand out (`scales.show`).
- Living shapes laid over photographs of grown fish: the bluefin trevally's outline had been averaged with young ones, which are a quarter deeper (`tracer/living/trevally.json`, depth 0.33 from four adults, tail and side fin to match); the sergeant major's eye stood too low (`tracer/living/damsel.json`). Snapper, clownfish and moon wrasse fit.
- Weighed on the M1: the body's program 10,389 of 12,000 instructions a pixel, the fins' 11,981.

## Scales that flash (26 Dec, close fish thread; maker code and shader, no pack uses it yet)
- What you will see once a species is packed again: a silver side that glitters scale by scale as the fish turns, scales all the way down to the belly, and belly fins that no longer shine like scraps of paper.
- Cause of "no scales on the belly" (every species): scales shrink toward the belly and the back's ridge, and the count of scales from the snout was the distance divided by the size at the point itself, so a hundred scales back each row slid far past the next. The belly's scales were drawn out into long slanted streaks, too thin for the picture to hold. Both counts are now sums of the sizes on the way there (`maps.scale_rows`).
- Cause of the "one even grey sheet" (every blind judge on the silver fish): the mirror stood on the body's smooth form. Each scale now leans a little its own way and neighbours a little together (`coat/skin.lean`, style `near_skin.lean` = 4 and 3 degrees), and up close the mirror lies in the scales (`creature_school.gdshader` `scale_mirror`). Weighed: the body's program 10,353 of 12,000 (was 10,332), the fins' unchanged.
- The muscle under the skin no longer shows through a mirror: faint slanted lines on a silver belly.
- The fish throws its shade over its own fins (`cage/near_fins.shade_map`): a belly fin hangs under the belly, a side fin before the flank.
- Only silver flashes: how far a scale's lean shows follows how much mirror the coat holds there (`coat/skin.lean_share`), a quarter on a skin without any. Leaning as far as a trevally's, a clownfish's scales glittered like sequins.
- The scales run on over the root of the tail (`cage/fin_foot.py` `AGAIN`): that skin was the stalk's own read back the way it came, and as soon as scales showed there two rows stood back to back and closed into dark holes. A fin's foot of flesh is lit as the skin it comes out of (`near_fins.shade_map` feet), no dark corner at a tail's root.
- A mark's middle colour may give way along the fish (`marks[].heart.run`): a moon wrasse's face bands are violet pink round the eye and coral where they end.

## Fins you can see light through (25 Dec, close fish thread; maker code, no pack uses it yet)
- What you will see once a species is packed again: soft fins of broad bright rays with hair-thin darker lines between them, in place of thin dark rays on a pale card; belly fins that fan straight from the belly; a sergeant major's back fin in one piece.
- Cause of "solid cards" (every blind judge): the rays were painted inside out. Past its root a soft ray is a flat band that forks until rays fill the fin, and only hairlines of skin are left between them. `fins.hairlines`, style `fin.band` (lift, line, deep); clear, glassy and spiny fins as before.
- Second cause: the web between soft rays hung, and the rays stood out, as far as a spiny fin's, so the light drew every gap as a deep fold. `cage/near_fins.py` `SOFT_FLAT` 0.4; spines keep their ridges.
- Belly fins on a peg: rays drawn onto a short root were back on their traced places a third of the way up, so the last one shot out sideways. Each now leans evenly from root to tip (`fins.insertion`).
- A step in a long back fin (moon wrasse: twice as high from one ray to the next): as a fish cruises its spines lie down further than its soft rays, and the one went over to the other across a single web. It now takes `SEAM` 0.65 of the spiny base (`cage/fin_fold.py`).
- The white streak down every bare forehead is softer (`creature_school.gdshader` `HEAD_GLEAM` 0.42, was 0.6): this one shows on the fish already in the game.
- A small step in front of the soft part of every spiny back fin: the last web was cut like the others, down to the foot of the next spine, but there a soft ray stands. It now hangs only a little and runs on (`fins.spiny_edge` `onto`).
- A clear rim (`fins.COMB`): the ray tips in it stand at 0.55, not 0.8. From a body length off, tips and film together drew as solid white, and a clownfish in open water had a white ribbon round its tail.
- A clear rim round a fin is a comb of fine white ray ends (`COMB`), not a pane of blue glass.
- A hard pale line along the back under a trevally's fins: the back's own paint ran two thirds of the way up the fins' foot, which stands like a small wall in the sun. The fin's colour takes over sooner (`cage/fin_foot.py` `SKIN_UP` 0.6). And the foot takes the light as the wall it is, not as a saddle facing the sky (`WALL` 0.8).
- A moon wrasse's red lines are strings of beads, one on each scale's free edge: tracer `coats.rows` `bead` [scale row, swell, lean].
- Slit in a back fin of two parts: a fixed dip was cut in where the traces already met (`TRACED_ON`), and each part was stretched by its own push right up to the seam (`shape.py` `FINS_MEET`).

## A silver fish's specks are black and small (25 Dec, close fish thread; maker code, no pack uses it yet)
- What you will see on the bluefin trevally once packed again: fine black specks between electric blue flecks, where it wore grey blots.
- Cause: the style drew every dark mark on a silver fish as a filter that still let 30 % of the light through (chosen on 22 Dec for a fish at three metres). Now 10 %, with a sharper edge; a mark that is not black says so (`paint.marks[].dense`).

## A record says how much grain and how much mirror its fish wears (25 Dec, close fish thread)
- `style.grain` (default 1): the share of the bare skin's fine grain. On a clownfish's slimy head all of it read as dirt; it wears 0.3.
- `paint.ground.mirror` (silver fish, default 1): the share of its mirror the flank holds. Found in film, no still showed it: as a trevally swung round, its belly went from sand white to the dark blue of open water while its duller cheek stayed white, with a hard edge at the gill cover. At 0.5 flank and cheek answer the water alike.
- `tools/fish_close.gd`: the grey whale stand-in stays out of the pictures (it stood behind one of a pair and not the other).

## White skin reads as white in the shade (25 Dec, close fish thread)
- What you will see: the belly and cheek of a fish seen close stand as warm pearl white. Until now they were blue grey plaster, the first fault every blind judge of 25 Dec named on the snapper. All close fish, without a new pack.
- Cause: the paint was already as light as paint can be. Under and beside a fish the light is the water's blue and half the sand's. `creature_school.gdshader` `pale_fill` gives pale skin that light in the sand's warm white and about twice as strong (`PALE_HUE`, `PALE_LIFT`), a pigment 0.75 of it and only on the underside (less, and a clownfish's lower half stood muddy brown).
- Balanced on two fish: at one strength all round the all white sergeant major lost its roundness, and the bluish edges of its scales stood out as cyan specks.
- Only paint that is light as well as colourless counts as white (`PALE_WHITE`): at first grey counted too, and a snapper's grey mauve snout stood pink as a person's skin (blind judge).
- Shader weight on the M1: body 10,332 and fins 11,961 of 12,000 instructions a pixel.

## The waterline check knows the girl (26 Dec, girl in the game thread)
- Nothing to see in play. Look check LC1: the six approved waterline frames showed the grey swimmer; since PR 733 the finished girl treads water there, so the check stood at 74 to 79 (limit 3). Renewed from main 59a8622b: only the blocks at her changed. Now and before: plans/look_refs/girl_live_740/.

## The girl turns and walks the way you push (26 Dec, girl in the game thread)
- What you will see: pushed to the side or back, on her feet, she turns there and walks with the recorded person's steps; before, she kept facing the view and shuffled by the old rule-made steps. The camera and the stick keep the view, her head stays partly with it. Standing, she keeps her place while you look round, and comes round once the view has gone half a radian
- `swimmer_locomotion.gd` `land_turn`, `land_off`, `_land_face`; `people_walk.gd` `way_turning`; `body_rig.gd` `turn_to_way`. Only with the recorded walk: the plain figures move as before to the bit (M02, M03, M04 golden).
- 100STYLE's own side steps go .43 m/s, hers 1.38: played at her pace they would rush, and they cross her thick boots. So she turns.
- Tests: new case B5s, new check J162, planted fault `sideways`. The girl at 60: 119 of 122 (B91b, c, d as before). B5s with her body at 20, 30 and 120 pictures a second has one short miss each (a boot turning on its ball slides 49 mm and 31 mm, limit 30; a sole 20 mm under the floor for two ticks).
- Tools: `girl_walk_film.gd` `GO="0.5:-90,2:90,4:-"`, `girl_clip_dump.gd` `COURSE=ways`.
- Supersedes: her sideways and backwards steps by the old rules.

## Lighter shelf and cushion corals (25 Dec evening, hero corals thread)
- `kf_shelf_a_<teal|rose>_v248` and `kf_cushion_<a_rose|b_salmon>_v248`: the finest level has 24,000 triangles instead of 46,000 (the pink ledge stands at its drawing limit), all other levels as in v247. They replace those four of v247; shelf b stays v247. `hero_shelf.py` and `hero_cushion.py` 0.2.1.

## Finger corals that are no round balls, and roots under the shelf and cushion corals (25 Dec evening, hero corals thread)
- What you will see once they are placed: the gold reef at her start is no longer a row of equal round balls, and the teal shelf grows down over the edge of its rock instead of standing over a black hole.
- `tools/reef/kit/hero_fingers.py` 0.1.0 grows `kf_kit_fingers_<gold|violet>_<d|e|f>_v246`: d a flat mat with bays (1.6 x 1.0 m), e high at one end (1.5 x 0.9 m), f with one side broken off, bare stubs and young fingers (1.1 x 1.1 m). Far levels from 3, 6, 11 and 17 m.
- `hero_shelf.py` 0.2.0 (`kf_shelf_*_v247`): shape a sends its crust over the rock with 24 small overlapping shelves; shape b has a low living crust. `hero_cushion.py` 0.2.0 (`kf_cushion_*_v247`): the lobes run down to the stone. Same seats as v244 and v245, which they replace.

## The calm garden's light, next step: a star at her start, calmer water (25 Dec late, water and light thread), in the game since 26 Dec with Gary's yes
- What you will see: at her start the violet tower and the cream sand before it stand in one warm pool of sun (the sand there was grey brown); the water right behind the reefs is calm and deep, only the upper part of the picture ripples.
- New "sunny" of a level's warm place ("sun": "places", 0 = as before): how far it keeps the drifting shade between the gaps of sun off itself. For the star of a view that no placing of the gaps can serve without losing another. Test T14.
- The garden's two older warm places are gone: at 1.7 and 1.5 x plain sun they had done nothing since its sun ("base") went to 2.1. Same picture without them; T14 now fails such a place.
- "under_band" .6 (was 1) and it ends sooner toward the horizon.

## The calm garden's corals stand in broad fields of one colour (25 Dec night, garden picture thread), in the game since 26 Dec with Gary's yes
- What you will see: where dozens of small corals of many colours stood dotted over a rock, they now stand close together in wide cushions, one colour a field: golden at her start, violet at the domes, rose, teal and gold at the ledge. Shelves of plate coral lie over the golden reef and over the ledge. Small corals on the sand lie in beds at the reefs' feet, no longer one by one.
- `tools/blockout/garden_step.py` 0.3.0: "gather" (a mound's crowd becomes a few large forms and touching cushions), "put" (one large coral, with small ones close under its rim: "skirt"), "sizes" (three clearly different ones side by side), "drift" (a bed on the sand), "swap", "drop", "at_most", "hidden" (corals no view can see go as the very last thing, so nothing else moves), "new" (a piece the place has none of yet), "newer" (the same coral in a newer make, in its old seats); the plans are `tools/blockout/garden_steps/cushions.json` and, on its result, `fingers.json`. The clownfish's home is always left open.
- Red fans on the crown of the domes became lavender: at 12 m the water leaves red only brown, however light its paint.
- Two new corals from the hero corals thread stand in it: a teal shelf (`kf_shelf_a_teal_v248`) over the ledge and a broad low rose one (`kf_cushion_a_rose_v248`) on its near slope. The golden reef at her start wears finger corals that are no round balls (`kf_kit_fingers_gold_d`, `_e`, `_f_v246`).
- 32 stones, 2,330 living corals (2,348 before), 7,195 with shells.
- `tests/test_calm_garden.gd`: the slow visitor, her camera up, stays on the side of the clownfish where she is. She was drawn back to one fixed place, swam round and round over them when she had come a little higher, and never had one still in the picture. Checked on the garden before too: passes on both.

## The calm garden's light, next step: a living surface at the meeting, her golden reef in the sun (25 Dec night, water and light thread), in the game since 26 Dec with Gary's yes
- What you will see: above the meeting the water shows a soft, pale, broken band of ripples where it was one flat teal; at her start the golden reef's top plates stand in the sun.
- New level water number "under_band" (0 = not; the garden 1): looking level, no wave opens a window to the sky, so far waves that tip toward the eye catch some of its pale light. An art lever; places that do not ask for it keep their surface.
- New placing of the garden's gaps of sun ("cloud_m" 8.78, "cloud_at", "cloud_t"), found with `tools/light_truth/gap_search.py`; the two ochre plates are named in "sun_on".
- Tried and left out: letting a gap of sun darken the shafts in a place with a light grid. The garden has no grid and has that dark already (difference 0.18 of 255).

## The calm garden gets a far part: reefs in the haze, shafts of sun, a table coral (25 Dec evening, garden picture thread), in the game since 26 Dec with Gary's yes
- What you will see: at her start and half way in, paler blue and turquoise reefs stand behind the near ones where the water was empty; soft shafts of sun come down; the pink slab at the domes is a grown table coral; the corner behind her head in the meeting picture is quiet and dusky.
- New `tools/blockout/garden_step.py` 0.1.0: one more reef into a place that stands already, from a plan in words (`tools/blockout/garden_steps/far_reefs.json`): a stone turned, scaled and sunk to a height, whole fields of one kind grown on its faces, and as many corals taken out elsewhere (first those nobody can see), so the number stays 2,348. It also sets how light named corals stand in a box. Run it on the scene before the step, never on its own result.
- `tools/blockout/place_keyframe.gd`: a try may set the light on the --cast's girl and fish ("her", "lamp", "fish").
- `world_dress/light/calm_garden.json`: "glow_beams" 8.
- The far school half way in is 110 golden snappers of 29 cm (180 small striped fish read as pebbles). The key picture's right edge and lower left corner are quieter.
- `tools/coherence_shots.gd`: the planted fault for the coral paint knows the shader's new line again (proof: healthy lagoon 1.52, fault 63.3, limit 3.0).
- Joined: finer stones (garden10, and garden11 with a grown foot, rock thread), softer edges and a brighter middle (light thread 14:10, cloud_edge, tint_from), table coral and velvet only on the sunny side (hero corals thread), ripples half way in (floor thread).
- 32 stones (25 before), 7,213 corals and shells (7,213).

## Great smooth boulder corals, ready to place (25 Dec, hero corals thread)
- What you will see once they are placed: broad calm masses about 2.5 m wide between the crowds of small finger corals (two blind judges: "too many small equal finger corals").
- `tools/reef/kit/hero_boulder.py` 0.1.0 grows `kf_boulder_a_violet_v243`, `kf_boulder_b_mint_v243`, `kf_boulder_c_ochre_v243` (massive Porites: lobes of many sizes, two or three hills, star cups 15 mm wide; 40,000 triangles near, four far levels from 6, 12, 20 and 32 m). They replace domes of 0.55 m stood at 2 to 4 times their size, whose cups grow into rings as wide as a hand. No scene names them yet.

## A true table coral, and velvet that lights up only in the sun (25 Dec, hero corals thread)
- What you will see: the pink slab at the domes is now a table coral in three thin tiers on a forked stalk, leaning out so its tops show from below; near corals no longer wear one pale outline all round; the near salmon corals are deeper, with darker gaps.
- The slab was a small soft coral (leather_toadstool) stood at 5.5 times its size. `tools/reef/kit/hero_tiers.py` 0.1.0 grows `kf_tiers_a_rose_v242` (2.5 m, 56,000 triangles near, four far levels); it stands on the shelf in front of the pillar, one piece for one piece.
- Coral life 0.5.0 (`look/coral_life.gdshaderinc`, `look/seabed_surface.gdshader`): the fuzz takes the sun only on the side that faces it, takes a third less of the water's own light, and thins out within 4.4 m of the eye. A hard coral weighs 11,133 on the M1 (was 11,088; limit 12,000).

## The calm garden's next picture: one star in every view (25 Dec, garden picture thread)
- What you will see: a great orange sea fan is the goal at her start, with a teal reef far behind it; half way in a great pale anemone lies in the sun beside the lane; the violet reefs change from blue violet at the foot to orchid pink at the top; bare rock is deep moss, wine and mauve instead of pale plaster; the yellow school swims in open water; no reef seems to float.
- Layout: 25 stones (one new ridge left of the way), 7,212 corals and shells as before (7,233). Made by the picture's own scripts (project files, big_shapes_dec24/next_round_dec25), baked by `tools/blockout/calm_garden_level.py`.
- A level may now say how its bare stones are painted: `"stones": {"paint", "deep", "floor"}` in profile.json (`look/rock_surface.gdshader` paint_k, paint_deep, paint_floor); a coral's stony foot wears the same (`foot_paint`). Film stills: bare rock has a sixteenth of the light of the corals on it, ours had more than the corals. Every other place is as before (1, 1, 0).
- A place says itself how much deeper than over the lagoon the deep water's blue begins near the eye ("tint_from" in its light, m; the garden 14, everywhere else 0 = as before). Counted from "neutral" it would have taken that blue out of the Canyons, the First Cave and the Coral Trees unseen (test_level_light T13).
- `tools/blockout/level_stills.gd` puts every number back before the next look; until now a look could leak into the views after it.

## The garden's light: sunny near her half way in, shafts without a wall, a surface that sparkles (25 Dec, water and light thread)
- What you will see: half way in the sand before her is warm and sunny, the green corals and the great anemone stand in the light (that spot lay in full shade); no shaft ends like a curtain at the domes; the bright patches overhead have lighter and darker waves in them.
- "glow_beams" 6 (8 in round 56): looking into the sun, at 8 each shaft began as a glowing blob.
- The gaps of sun lie anew (10 m apart, found with `gap_search.py`; T12 names the near sand and the green corals). "edges" .25, "net" -.7.
- New "beam_soft" of a level's "sun" (m, 0 = off; the garden 2.5): over how much of the sun map a shaft is spread, so the ground keeps its crisp rim (`look/god_beams.glsl`). Other places are unchanged.
- `look/sea_under.gdshader`: the tones inside a wide window ("under_crisp") are laid on after its brightness is rounded off, before that they were pressed flat again.

## The garden's next light: one group in the sun in every view, gold that stays gold (25 Dec, water and light thread)
- What you will see: at the meeting the girl, the snapper, the pink ledge, the brain corals stand in the sun together, with the teal and lilac corals and the pink crown behind her in shade; half way in the great anemone is the bright spot; at her start the sand, the red fans, the golden reef and the pink fan she swims to are sunny, the violet reef is in shade. Golden corals 12 m away are gold, no longer olive. Reefs more than 14 m away step back into blue haze, far dunes melt into the turquoise water. The ripples overhead have a clear form each, no blurred streaks, and tones inside the wide bright patches. The middle of the picture is its brightest part, the edges are quieter, as through a film lens.
- In play the open ocean's deep blue lay over everything once the eye was past 4 m, near sand and corals too (.58 of it at her start); our stills, drawn for an eye 3.4 m down whatever the place, had almost none. A place may now say "tint_from": how many metres deeper than over the lagoon that blue begins (`world_root.gd _grade_floor`, test T13). The calm garden says 14; a place that does not ask (lagoon, canyons, coral trees) looks as before.
- A level's "water" may now say "far_blue" (how much of that blue far water takes on; near things keep their colour) "sand_red" (the red of the floor's own paint), "sand_far" (how fast the floor loses it with distance), "red_to" (how far off things keep the red the eye gives back) "edges" (the light lost at the picture's corners) and "under_crisp" (the blurred rim of each bright ripple overhead drawn together).
- `world_dress/light/calm_garden.json`: gaps of sun 11 m apart, deeper (clouds .84) and with a crisper rim (new "cloud_edge" [-.3, .2]; a place that does not ask keeps the soft one), shade no longer lifted, "red" 1 up to "red_to" 14 m (gold keeps its red over the way to her eye), "sand_red" .78, "sand_pale" .42 and "sand_far" .07 (sand stays cream near her), "under_crisp" .45, "edges" .4, "far_blue" 0. Supersedes this morning's.
- New `tools/light_truth/gap_search.py`: finds where the gaps must lie so that all of a profile's "sun_on" and "sun_off" fit; test T12 then checks it.

## Corals wear velvet (25 Dec, hero corals thread)
- What you will see in the calm garden: corals with a dark, rich body and a soft pale coat along every outline, instead of bright, even paint. Pinks are deep coral, violets and teals glow on their shaded side.
- Why: nine critics beside film stills: "painted plaster, no light passing through thin tips, no velvety edge". Measured: a film coral's edge is 2 to 4 times as light as its middle, ours was 0.3 to 0.8.
- `look/coral_life.gdshaderinc` 0.4.0: life_fuzz (a coat of fine hairs, thicker the more you look along it; it takes the sun far round a lobe and the water's light in the shade), life_body (how light the skin under it is), and from 0.3.0 life_glow (thin arm ends glow in their own colour, only where the sun does not hit). life_fuzz 0 leaves the bare painted skin, without a rim.
- Polyps on near branches are less pale (`world_dress/polyp_field.gd`).
- Lit pinks stay a soft pink, a violet turns lilac in the sun and stays blue violet in the shade (coral_sunny), domes and plates are calmer than bushes. Warm paints give up a seventh of their red, so that gold stays gold in water that gives red back (coral_warm).
- Weight on the M1: a hard coral 11,088 instructions (11,081 before the velvet), a slimy one 11,413: hard corals have a program of their own without the slime's highlight (skin_slime, `ReefCell.mat_of`), and the old rim is gone. Not timed on the Mac.

## The garden's last three bare stone faces (25 Dec, rock thread), in the game since 26 Dec with Gary's yes
- What they show: the pale ledge half way in has blocks and steps instead of one smooth slope; the rock between the pink corals is a quiet brown rose, not raw red; the big far reef stands on the sand, its narrow end no longer leans over in a straight cut.
- `finish_head.py` record key `foot` (`cover.py footed`): under a stone's belly the shape goes down to the sand. `stone_seats.py` slides what lay under the belly out to the new face (give it the level's folder).
- The far reef's first foot was a box where the sand lies low. Now it is grown: ledges, buttresses and gullies that widen down to the sand (`cover.py footed`, `foot` = [height, base]): `v8_head_garden11_te`, list `stones_garden11.json`, replaces garden10_te.
- New: `v8_head_garden10_{te,own_pale,m1,m2}`, list `stones_garden10.json`, in place of garden7_te, garden8_own_pale, garden4_m1, garden5_m2.

## Stones of their own for the garden's weakest faces (25 Dec, rock thread)
- What they show: the green ledge and the pale stone half way in and the two reefs at the start have crisp grain and ledges. They were great hills sunk into the sand, so only a part of their texture ever showed (green: 26 of 366 square metres).
- `tools/reef_rock/stone_own.py`: gives one place its own stone, same place and outline, cut just under the sand. `old_reef.py` (`steps`): ledges grow on low domes too.
- New: `v8_head_garden8_{own_green,own_gold,own_pale,own_gate,ta,tb}`, list `stones_garden8.json`. The shared stones garden7_te and garden7_tf stay everywhere else.
- The rock under the violet reefs is a warm grey mauve at the same brightness, so coral, rock and shadow no longer share one violet: `v8_head_garden9_{own_gate,tb}` (`stones_garden9.json`, record key `shades`) replace those two of garden8, same shapes.

## The gill cover's edge is painted where it really is (26 Dec, fish faces thread)

- A flat grey ribbon stood behind the trevally's gill cover. The mesh carries the cover's skin 0.2 to 1.2 % of the body past the end of the form's bone, and the coat drew its shade from the bone's end: the cover's own edge wore the shade meant for the flank, and showed as the cover swung out. The coat now takes the edge from the mesh (`coat/skin.py` `real_edges`): pale skin to the edge, the shade behind it, the flank's scales right up to it. Test in `test_cheek_bones.py`. Fish show it once packed again.

## A foot rolls off the way it landed; no more lower leg snaps (26 Dec, girl in the game thread)
- Hardly to see in play. A planted foot rolls by its own step's level (`foot_placer.gd` `own_level`), not by the level taken at the other foot's lift-off; a foot in the air is held for the ankle that is drawn (`body_rig.gd` `air_pivot`); a leg folded behind her keeps its room as she runs off an edge (`air_fold`); a boot set down across a slope's crease settles in 0.04 s (`land_settle`); toes keep their bend while the way back is deeper in the ground. Finishes the cure put aside on 22 Dec.
- Drawn frames clean on the measured (B15) and odd body (B37, B39), red every night since 22 Dec. Grey figure 121 of 121 at 20, 30, 60 and 120, measured figure 121 of 121 at 60; the odd body's and the girl's open lists as before.
- Tests: 13 planted faults no longer met a case that shows them; they are planted beside `lvlglobal` now (`--fault x+lvlglobal`), which alone passes there. New faults lvlglobal, airpivot, airfold, landflat.
- Still open: the girl at 30 pictures a second on the stairs and ramps (B37 68 mm for two ticks, B14); random walk seed 2002, legs 24 mm into each other for a tick, limit 20 (on main before this too).

## The school out of the floor map: new reference picture (26 Dec, fish faces thread)

- Nightly aaa5bee9, LC1 `school_above_f0060`: the picture is right, the reference was not. From 23 to 25 Dec the sea floor map's cameras saw the school's coarse copy (it stands on the soft shadows' layer) and stamped every fish into the bare floor, which stained the sand round them. The speed work of 25 Dec (264673d, 041fc28) took that layer from them. Reference renewed from main 0375ca3; test C8 in `test_school_maps.gd` keeps the fish out.

## The plain figures breathe as before; two planted faults are caught again (26 Dec, girl in the game thread)
- Nothing to see in play. The breath rule made for the girl's recorded walk (#728, `character_brain.gd` `_cadence_lock` ahead) also ran on the grey and measured figures, moved their steps, and the moments the planted faults liftfar (B18, 120 Hz) and carrykick (B40, odd body) were caught at were gone. It is on now only where recorded people walk (`cadenceAhead`).
- Grey and measured figures 121 of 121 at 60; the odd body's open list as before.

## Mouths that rest a crack open, quieter gill lines (26 Dec, fish faces thread)

- In the game, no packing needed: a calm fish's lips stand a crack apart in front between breaths, each fish its own crack, and its mouth corners rest a little higher; before, every mouth was a sealed, drooping fold. The teeth stay dark until the mouth is really open. A calm breath swings the gill covers 0.45 of the way instead of 0.7. (`head_motion.gd` JAW_REST, CORNER_REST, BREATH_COVER; test S56)
- Maker: the record's `skeleton.gills.show` [cover, cheek bone] now also quiets the gill cover's own drawn line, not only the cheek bone's. Values for the five close fish: project files, work_dec25_faces/covers_round9_block.json.

## A clownfish's soft mouth, quieter gill covers, darker pupils (26 Dec, fish faces thread)
- What you will see at once: from the front, the light in a fish's eye is half as large, so its pupils are dark.
- Once a species is packed again: a clownfish with full soft lips that fade into its cheeks, where a line ran across the whole face with a dark crease down both sides; a sergeant major with a softer mouth; gill covers whose rim is thinner and half as bright (a blind judge: "a pasted disc", "embossed metal"), the wide soft shade behind it stays.
- Read off living clownfish head-on (iNaturalist, measured only).
- Maker: record `mouth.soft` (`face.py` `SOFT`, `Face.quiet`), 0 = as before; `coat/skin.py` `RIM`, `face.py` `COVER`, `RIM`. Game: `creature_school.gdshader` `EYE_WINDOW_ON`. Values: plans/species_system/work_dec25_faces/mouths_round8_block.json.

## The girl on land: stairs, beach, and the places where one can walk (26 Dec, girl in the game thread)
- What you will see: the finished girl also in the aquarium hall, the test beach and lagoon, the open island and the grey Coral Garden; before, the grey swimmer stood in for her there. Other grey places keep it for now.
- On a small landing between stairs she no longer half sits for a moment. Cause: she went over to the recorded steps for half a stride and had to leave them again; `body_rig.gd` `_pw_ground` now asks for clear ground further ahead and behind before she begins them.
- Coming out of the sea no boot goes into the sand any more (it was 27 mm). Cause: where no bend of the toes clears the ground the largest one tried was kept, and with a thick sole that is the deepest; the shallowest is kept now (`_skeleton`, toes).
- While she is on her feet the camera looks over her pack to what lies ahead (`camera_rig.gd` `OVER_PACK`, `actor_rig.gd` `stand_share`); it stood at her own eye height close behind her and hid the place. The grey swimmer keeps the old one. Three new camera cases, 13 of 13 at 30, 60 and 120.
- Who swims where: `BodyLengths.choose` in `game_main.gd`, `test_level_main.gd`, `aquarium_main.gd`; `"swimmer"` in a place's record. `AO_GIRL_BODY=standin` brings the grey one back. The Mac speed check now runs with her: her numbers are not to be put beside older ones.
- Film tool: `tools/girl_land_film.gd`, any place with a floor through the player's camera.
- Body tests at 60 ticks: the girl 118 of 121 (B17, B18 cured; open B91b to d, how her hands rest close over the sand, each by a hair).

## The girl's springy walk beside the calm one, and hands that hang from their wrists (26 Dec, girl in the game thread)
- What you will see where she walks on land: calm steps, and after some seconds of walking freely over level open ground a springy stretch with big swinging arms, then calm again. Setting off, stopping, sharp turns, slopes, walls and steps are always the calm walk's. Her hands no longer fold back or roll over in a turn.
- Wrist, cause: the hands are the loosest thing in the recordings, up to 63 deg bent and 79 rolled in a turn. `tools/mocap/people_walk.py` `wrist()` lets each angle follow the person up to 14 deg.
- One table for both moods (`assets/girl/walk/people.*`, replaces `calm.*`); the calm walk's choices are the same to the bit. `body_rig.gd` `_pw_mood` says when; `AO_GIRL_WALK=calm|springy|own` for films and tests.
- A boot that steps home after a stop keeps off the other by the thickness of her trousers.
- Body tests at 60 ticks: the girl 116 of 121 as before; with springy forced wherever there is room 112 (also B12 30 cm, B40, B62, B81, each by a hair or by its own nature: springy arms swing wider than the calm posture asked there).

## Fish that look where they swim (26 Dec, fish faces thread)
- What you will see: a calm fish holds its eyes a little ahead and down and glances about from there; before, its pupils stood in the middle and stared at nothing (two blind judges). The light in each eye is a ragged piece of the water's surface, another shape on every fish and species.
- Game: `head_motion.gd` `GAZE_REST` (test S55), `creature_school.gdshader` `eye_window`. Close pictures from the side (`fish_close.gd`) show it too: they had the fish look at the viewer. Moods and targets move the eyes as before.

## Five fish, five eyes; gill covers that stand off (25 Dec, fish faces thread)
- What you will see at once: every close fish's iris lies in the brow's shade at its upper edge instead of being one even disc, and the pale hard ring round the eye is softer.
- Once a species is packed again: the sergeant major's eye is dark with a hair of pale gold at the pupil (it was a large beige disc), the bluestripe snapper's is silver broken by copper patches (it was brown), and glints are no longer one size on all. A gill cover has a pale soft rim with a wide shade behind it, and the cheek bone's line steps back; before, both were the same hard line and read as engraved.
- Read off living fish (iNaturalist, measured only) after two blind judges asked for it.
- Cured on the way: at a snapper's cheek notch the coat took the bone's inside for its outside and drew two crossed hair-thin strokes (`coat/skin.py` `_edges`).
- Maker: `coat/skin.py` `CAST`, `RIM`, `GAP_OF`, `RIM_OF`; `face.py` `COVER, PREOP`, `EDGE`, `RIM`; record `look.catch` (the glint's radius and softness). Game: `creature_school.gdshader` `EYE_BROW`, the silver sheet's patches, `eye_slime`. Values: plans/species_system/work_dec25_faces/eyes_round6_block.json.

## The girl walks in the steps of real people (25 Dec, girl in the game thread)
- What you will see where she stands on land: she walks, turns, stops and runs the way recorded people do, with quiet arms and long easy steps ("Calm", Gary's pick). Boots and trouser legs no longer go through each other. Places with land still show the grey swimmer until her slopes and stairs are filmed.
- `core/m04_body/people_walk.gd` plays tables cut from recordings (`tools/mocap/people_walk.py`; 100STYLE and CMU, credits in `assets/girl/walk/CREDITS.md`, they must stand on the credits page). Steps up and down, side steps, wading and seats stay with the rules in `body_rig.gd`, which hand over with both boots known. `AO_GIRL_WALK=own` = the old walk.
- Cause of the clipping: recorded people are slim, her boots are thick; the boots now keep 18 cm between their middles (`_apart`, `foot_placer.gd` `leg_half`).
- Body tests at 60 ticks: grey and slim figures 121 of 121, the girl 116 (before 113). Open: B17, B18 (boots in the sand as she comes out of the water), B91b to d (hands near the sand). At 30 ticks a few more miss by a hair.
- Supersedes her walk made of rules, for her body only.

## First Cave: clearer blue water, corals rooted in the stone, three sharks to see (25 Dec, caves and coral trees thread)
- What you will see: the cave's back walls show their beds and violet stone through clear blue water, where they lay under one flat teal veil. Soft corals leave the stone straight and have young ones round their feet; before, they stood like pegs stuck in at a slant and a loose chip hung under the right ledge. Sand lies up smoothly against the stones instead of ending in a sawtooth. The small shark now shows its head and side (sharks thread, PR 724).
- Water: `world_dress/light/canyons.json`, the cave's room ("clear" 4.6 to 6.2, "cdom", "neutral", "deep", "bounce", "glow_beams"), chosen blind out of five.
- Corals: `picture_corals.py` `rooted()`; 636 more colonies in the cave. Sand: `first_cave_light.py` `BANK`.
- Blind judges: 6.5 against 6.0 for the last round, Blender 7.9. Pack canyons_r15 (what changed; the rest stays in r14 and r12). Not measured on the Mac.

## Lips and jaw plate of a trevally, irises that match (25 Dec, fish faces thread)
- What you will see once a species is packed again: a bluefin trevally with thick pale lips over a jaw plate that widens to a straight cut end, no dark teeth in its open mouth, and an iris in rings (a hair of light at the pupil, gold, a brown band, a duller gold); a clownfish whose iris is as orange as its face; a moon wrasse whose iris is as deep as its stripes. At once, for all close fish: a quieter pale rim round the eye.
- All read off living ones (iNaturalist, measured only): eight trevallies, one sharp clownfish, eight wrasses. Asked for by a blind judge.
- Maker: record `mouth.plate_end` (`face.py` `SPATULA`, `Face.bar`), `look.band`, `look.line` (`eye_look/maps.py`); a species that says nothing stays as it was. Values: plans/species_system/work_dec25_faces/ (trevally, clownfish, wrasse blocks).

## First Cave: noon sun on the corals, corals with real gaps, softer stone (25 Dec, caves and coral trees thread)
- What you will see: a second, small opening in the cave's roof lets the sun lie across the sleeping sharks and up onto the teal corals behind them. In the First Cave and the Canyons, soft corals are heaps of single round balls, sea fans show their ribs, branching corals have deep roots and pale tips; before, they looked like melted wax and flat sheets. The cave's stone is matte and finely pitted, with broad soft drifts of colour.
- Corals, cause: the game knew light and shade for whole colonies only; Blender traces every gap. Cure: `tools/blockout/coral_depth.gd` traces it once and lays it into each coral's paint; every bake of these places does it.
- Opening: `first_cave_light.py` `HOLES`, two short ones; one long opening woke all three sharks at once. The sharks' shady beds moved to free sand by the left wall, their round swings closer to it and they glide in from further back (`heap.json`), so none lies down bent.
- Stone: tile "carved" (`ledge_pores.py`), worn by the cave's parts with their own relief (`"bump"` in a level's "other" ledges). `first_cave_light.py` starts from the untouched ground, so running it again no longer digs the sand deeper.
- Pack: canyons_r14 (what changed; the rest stays in canyons_r12). `place_keyframe.gd` tries can swap a place's corals, their skin and its stone ("life", "skin", "stone").
- Not measured on the Mac.

## A mouth that parts in the middle, and an eye that sits in skin (25 Dec, fish faces thread)
- What you will see: when a close fish breathes, its lips part in front while their sides stay together, where the whole mouth used to drop open as one flat slot. Skin that meets the eyeball lies in a soft warm shade, the pale ring round the eye is quieter, and two small dark ticks at the eye's front and back are gone. All close fish, without a new pack.
- Once a species is packed again: the skin under the eye lies flush on the cheek. It rose to the eye like a mound, whose underside read as a dirty smudge.
- Engine: `creature_school.gdshader` `lip_turn` with `lip_line` read off the lining by `creature_school_mesh.gd` `mouth_front` (test S54); `EYE_FOOT`; the lids' thickness runs from the upper to the lower round their corner. Maker: `form.py` `UNDER_EYE`.

## A silver flank gives way to a coloured side fin (25 Dec, close fish thread)
- What you will see once a species is packed again: a bluefin trevally's yellow side fin grows out of its flank, its yellow coming in over the fleshy root. Until now it began behind that root at one straight cut.
- Two causes. `maps.fin_exit` read where the fin leaves the skin off the flat card, which lay in the flank for its first third: the skin's silver was painted that far up the fin. It is now read off the close fin, which lies on the flank from its root on. And `maps.pale_beside` asked whether the skin is lighter than the fin; a silver flank and a yellow fin are equally light, so silver counted as pigment and the root wore it to the last. Now skin with next to no colour of its own gives way too, unless it is dark (`GREY_SKIN`).
- Test: `test_near_fins` `test_pale_skin_lends_a_coloured_fin_no_paleness` (silver, a dark bar, a yellow flank).

## Bare skin catches the light in many small glints (25 Dec, close fish thread)
- What you will see once a species is built again: a forehead and snout with fine low bumps, so the light breaks on them. Until now it stood there in one clean spot, and every blind judge read wax or vinyl.
- Cause: the skin's grain was there but only 1.3 degrees high. `coat/skin.py` `GRAIN` is now finer and two thirds stronger; what is too fine for a species' picture is left out one size at a time (`grain(shown=)`), where before the whole grain went with its finest part.
- Tried on the snapper at three and six times the old strength, and on the clownfish at two and a half, where it was orange peel in the sun. Test: `test_root_skin` `test_bare_skin_has_a_surface_of_its_own`.

## A side fin lies on the flank, never in it (25 Dec, close fish thread)
- What you will see once a species is packed again: a side fin whole down to its last ray, leaving the body in one clean oval of flesh. Until now the lower rays ran inside the belly's round side and the skin cut the fin off there; beside the cut the flesh of its root stood up as a small spur.
- Cause: a side fin's card is flat and the flank is round. `cage/near_fins.py` `off_flank` lays the fine sheet on the flank before its root is built, and once more after its web is slack (`LIES_OFF`, `LIES_FROM`).
- Test: `test_near_fins` (planted: the card as it comes).

## Gills and teeth are lit as far as mouth and cover stand open (25 Dec, fish faces thread)
- What you will see: when a fish breathes, its gill cover lifts over a thin dark crack instead of a hard bright red line; teeth in a mouth hardly open lie in the lips' shade instead of standing out like false teeth. All close fish, without a new pack.
- Cause: the lining's shade is baked with mouth and cover wide open. `creature_school.gdshader` (`enclosed`: `GILL_LIT`, `TOOTH_SHUT`) now follows the jaw and the cover (`head_motion.gd` row 0).

## The bluestripe snapper read off living ones (25 Dec, close fish thread)
- What you will see: the snapper is mustard yellow with a grey mauve snout, an amber eye, four pale blue stripes that fray from scale to scale, five fine white and gold lines low on its side, a white cheek and a side fin that is clear but for its yellow front edge. Until today it was orange all over with flat stripes.
- Gary's card, 25 Dec 17:19 Bangkok: "Yes, put it in". Judged blind before: better in 5 of 5 pairs, 65 of 100 against 44.
- Pack: snapper r16_dec25 (takes the place of r15_dec25, which stays in the store). Record: plans/species_system/draft/records/snapper.json, its paints already turned for the game's light.
- Known and next: teeth with dark gaps in the half open mouth and a gill slit too red (faces thread); belly and cheek blue grey in deep shade; two small spurs at the side fin's root; the clear web shows water where another fin of its own stands behind it.

## Fins quiet as skin, and no dots on them (25 Dec, close fish thread)
- What you will see: on today's fish, back, belly and side fins no longer turn dark or coarsely dotted when the sun stands on their other side or runs along them, and the clear part of a side fin no longer turns mint green over blue water or pale sand. Once a species is packed again: fins whose rays are fine lines in even skin where they read as corrugated card.
- Fins in their own shade: the light copy is one sheet with one normal, drawn in along it by `SHADE_IN`; seen from the other side that put it in front of the drawn fin. It now goes to the side away from the sun, and where the sun runs along the sheet it slides down the light by `FIN_DOWN`, about its own length (test S52).
- Clear webs: what is seen through them keeps none of the yellow (`fin_hue`); their light eases to the flank's behind them; whether a flank lies behind is asked along the view through the near half of the body.
- Rays: `cage/near_fins.py` `RAY_HIGH` 0.6 to 0.3, nemo fin `relief` 0.08 to 0.036, set beside four living snappers.
- Left: a fine grain for a few pictures at a time where the soft edge of the body's own shadow falls on a belly fin.

## Her hair in the garden's key picture (25 Dec, girl's hair and neck thread)
- Nothing changes in the game. For the key picture, where the camera looks up at her from close by, the same locks get a shape of their own: a curl half as thick again and a little higher above the band, with a broad foot, a rounder bob, a finer fringe (`tools/girl_light/key_hair.py`). Before, two critics called the curl thin and small there.
- `girl_hair_build.gd` and `girl_hair_pose.gd` can work in a folder of their own, so a picture's hair never lands in the game's assets. `locks.py` takes the curl's strands, foot and point as settings; what it writes for the game is the same to the byte.

## The snapper's eye and mouth, third round (25 Dec, fish faces thread)
- What you will see once the snapper is packed: a smaller, blacker pupil with a small point toward the snout, an iris of broken gold where it was pale cream in the garden's light, a thin dark edge round the eye instead of a pale ring; the upper lip's blade slides under the cheek with a soft crease and the lower lip sinks under it; a crisper gill cover; both nostrils on each side.
- Eye: record `look.point` (share, degrees over the snout; `eye_look/maps.py` `pointed`, engine `eye_point`); the silver sheet's tint is squared (the light passes the stain twice) and laid in streaks.
- Mouth, gills: `face.py` `UNDER_EYE`, `CHIN_GROOVE`, `COVER`, `PREOP`, `EDGE`. Nostrils: a cell of skin with no room for a round pit takes a slit (`cage/small.py` `NOSTRIL_SLIT`); the hind one was left out before.
- Checks: `test_head_form.py` (point, slit, blade).

## Nothing goes through her any more (25 Dec, girl's hair and neck thread)
- What you will see: her arms hang outside the thick suit as on a child in a snowsuit, hands keep off jacket, pack and thighs, her legs no longer run into each other when she swims, the jacket's band rides up with a raised thigh, and on land her hair falls instead of floating. Knitted cuffs that lie closed on her wrists, a smooth armpit, clean side stripes (`tools/girl_light/sew.py`).
- One root behind most of it: the motion was made for a slim bare body. `core/m04_body/suit_room.gd` 1.0.0 now has the last word on the pose, with sizes measured from her mesh (`tools/girl_light/room.py`); weights of cloth under belt, pack, collar and jacket in `rig.py`; `girl_hair.gd` minds back and sleeves and knows air from water.
- New measure: `tools/girl_clip_dump.gd` + `tools/girl_light/clip.py` (depth and length of every cut that shows); `tests/test_suit_room.gd` (in `tests/run_all.sh`): 0 of 1,440 moments of the swimming course and of the hard turns over 6 mm.

## The girl from behind: new hair that moves, new neck, jacket, smaller pack (25 Dec, girl's hair and neck thread)
- What you will see: from the player's camera real locks of hair that stay behind on a turn, stream back as she swims and glide back into shape; hair in the full shape Gary picked on 23 December (floaty bob, broad curl); under water a thin clear film of air before her face; a slim neck with a folded collar; a pack that no longer hides her; a jacket with a knitted band instead of the open skirt, which cut through her legs. Clip: plans/girl_body/hair_dec25/108.
- How: 71 closed locks with four joints each (`adapters/godot/girl_hair.gd`, `tools/girl_light/locks.py`), her own neck joints in `girl_bind.json`, the film look's law of light (`look/girl_light.gdshader`, `look/girl_hair.gdshader`). Replaces the 2,720 strips of the light girl of last night. Details: engine/godot/CHANGELOG.md.

## Close fish skin read off living ones: silver scale by scale, fraying stripes, fins with their corners (25 Dec, close fish thread)
- What you will see: nothing yet, no packed fish changes here. Once a species is packed again: skin pictures twice as fine, a grain on bare heads; on the bluestripe snapper every scale with its own share of silver, stripes that fray along the scales, the five fine white and gold lines on its lower side, sharp belly fins, pointed tail tips.
- Cause of the "clay" and "stickers" of both blind judges, found by laying our close-up beside sharp photos of living ones: the close skin picture held 780 dots a body length (`export_glb.py` `NEAR_PX_SKIN` 2048), the skin had no silver (`coat/skin.py` `shine`, record `paint.ground.shine`), a stripe's dark edge was one even ink line (`waver`, `ring_soft`), and fin outlines averaged over nine photos had lost every corner (`tracer/living/snapper.json`).
- Every species at its next packing: the grain on bare skin (`ao_style.py` near_skin `grain`), marks that run out unevenly from scale to scale (`maps.py` `SCALE_UNEVEN`), a fading mark that thins out on bare skin, a little less tint in pale skin (`coat/skin.py`), soft rays whose branches stand evenly over the web (`fins.py` `parting`, `RAY_BRANCH3`), a pointed belly fin that keeps its inner corner (`ray_grid`: the last ray ran past it and bent the others; ten records checked, five move, by at most 7 % of the fin), back and belly fins whose corners, read on living ones, stay corners (`fins.py` `between`, record `skeleton.median.<fin>.corners`, written by `species_tracer/living.py`; faired with the rest, an anal fin became a rounded paddle), a side fin whose base leaves the flank in the flank's own scales, thinning into its smooth pad (`cage/near_fins.py` `LOBE_SCALES`; before, the scales ended on one line round the root), and about 49 MB more picture memory for a close fish.
- Words a record can use: `paint.ground.wet` (0 a velvet skin, 1 a wet one), `paint.ground.net`, `paint.ground.shine`, `style.flush` (how far blood reddens bare skin: a snapper's snout is mauve grey, ours was salmon pink), `paint.fins.<fin>.ray_film` (how much the fine rays of a clear web hide: a living bluestripe snapper's side fin is yellow on its first five rays and clear as glass behind them), a mark's `waver`, `ring_soft`, `ring_lab`, `heart.streak`, `shine`, `lines_strength`.
- `tools/fish_close.gd`: with `AO_CAUS_T` the sun's net on a fish stands still, so two fish are lit alike (one and the same fish differed by a third).
- Tests: `test_living_skin.py`, `test_fin_light.py`, `test_near_fins.py`, `test_root_skin.py`.

## A perch-like fish has the mouth of one (25 Dec, fish faces thread)
- What you will see once the snapper is packed: its upper lip widens into a blunt blade that hangs over the corner of the mouth, a thick lower lip is tucked under it, the line runs nearly level in front; its iris is molten gold in a thin ring. A blind judge had read the two thin lips as tusks and the mouth as sullen.
- `face.py` `plate` (record `mouth.plate`): the maxilla as a blade, measured on two living snappers close up; the lower lip no longer thins to a point; the lower jaw's skin carries none of the blade, so it stays with the upper jaw when the mouth opens. `tracer/species_tracer/living.py`: `mouth.fall`, `mouth.plate`; numbers in `living/snapper.json`. Fish whose record says nothing keep their mouths.
- Eye: `eye_foil` calmer and purer (`FOIL_WAVE` 0.08), `maps.py` `foil` keeps more of the metal's own colour, `ao_style.py` `iris_share` 0.96 (0.92).
- Checks: `test_head_form.py`, `test_the_upper_jaw_ends_in_a_blunt_blade_over_a_thick_lower_lip`.

## Snappers and clownfish take turns too (25 Dec, animal stories thread)
- What you will see: nothing new. The snapper that meets her thinks at every step while she is within 9 m, the clownfish whenever she is within 8 m of their anemone; the others think a few times a second and glide on a curve between.
- `core/m35_lives/turns.gd` 0.1.0, shared by `graze.gd`, `meeting.gd` 0.3.0 and `family.gd` 0.4.0. The grazers' fish are now made while the level loads, no longer in the first moment of play (a hitch of up to 0.8 s on a cloud machine).
- Slow visit to the calm garden, cloud machine, mean of three side by side: the place's work 0.62 to 0.55 ms a tick. Not on the Mac.

## The grazing school at under half its cost (25 Dec, animal stories thread)
- What you will see: nothing new up close; the surgeonfish touch rock and corals far less often.
- `core/m35_lives/graze.gd` 0.2.0: they think and steer in turns, 15 times a second when she is within 3 m, 5 times when she is beyond 6 m; a fright at once. Between turns each follows a curve, so nothing jerks. A fish at its bite is not steered. Its net of heights takes the highest thing round each corner, so thin corals are not missed.
- Cloud machine, a tick: garden check 0.29 to 0.13 ms (14 fish), lagoon 0.46 to 0.21 ms (18 fish). Not on the Mac. Not in the calm garden yet: its next layout comes first.

## Eyes that look alive, mouths where living fish have them (25 Dec, fish faces thread)
- What you will see: the light in a fish's eye has the shape of the bright water surface, bends along the wet eye and wavers; once a species is packed again, an uneven iris (dark over the top, brightest under the pupil), a snapper whose long mouth slopes down under a deep cheek, a clownfish that no longer sulks.
- Eye (`creature_school.gdshader` `eye_window`): one hard white dot, the same on every fish, read as a button. `eye_look/maps.py`, `ao_style.py` eye `uneven`, `near`, `saddle`, `ring_top`: read on four living snappers; an iris the record draws whole (clownfish) stays even.
- Silver under the iris (`creature_school.gdshader` `eye_foil`, `maps.py` `foil`, `ao_style.py` eye `foil`): a living iris is a mirror under a thin stain. It is bright where it leans to the surface, under the pupil, dark above it, and shimmers as the eye turns. How much and what tint: the record's `look.silver`, `look.silverC`; a clownfish has none. Fish packed before today keep the painted iris.
- Snapper: its record's `style.smile` 0.65 had lifted the mouth's corner from -0.054 (living: -0.046 to -0.067 of the length) to -0.019, right under the eye. Records with a smile lose it.
- Mouth line (`tracer/species_tracer/living.py` `FALL`): it falls evenly to its corner; it ran level, then plunged. New `mouth.maxilla_show`: how much of the upper jaw bone's edge shows through the skin (clownfish 0.3).
- A catch is chewed (`head_motion.gd` `CHEW`): after a bite the jaw works three times more, each less than the last, the throat pumping after it; the mouth used to shut and be still at once. Test S53.
- Close pictures (`tools/fish_close.gd`): the fish is drawn alive, breathing and looking at you; `AO_CLOSE_HEAD=still` gives the fish as built, which was all they showed before.
- Checks: `test_head_form.py`, `test_living.py`.

## Close fish turn on a real spine (25 Dec, close fish thread)
- What you will see: a fish that turns bends along its back and keeps its length and its tail's size; its head stays stiff, the bend runs back along the body and the tail comes last. Its tail beats hard when it starts and trails when it slows. A yawning or biting fish's nape swells. The snapper's body will swing as filmed on a living grey snapper once its next pack is in.
- Cause: every slice of the body was slid sideways along a parabola, so at the tightest turn a fish grew 17 % longer and its skull bent. `fish/creature_school.gdshader` (`spine_line`, `flesh`, `nape_swell`), `fish/head_motion.gd` (`trail`, `push`), `adapters/godot/school_node.gd` (`look_rear`, `look_push`), `fish/creature_school_mesh.gd` (`wave_points`). Supersedes the envelope tables `env_s/a/lag/n`.
- The maker takes a species' swing from `creatures/tracer/swim/swings.json` (44 fishes filmed from above, Di Santo and others 2021, open data) where its `tracer/living` file names one: `swim.like`.
- Tools: `tools/fish_spine_check.gd` (length and skull at the tightest bend, the old slide planted), `tools/fish_swim.gd` (movement in 15 to 40 seconds), `tools/fish_course.gd` (set courses), `tools/fish_bite.gd` order key `course`. Not on the Mac.

## A small school that grazes the rock (25 Dec, animal stories thread)
- What you will see: in the lagoon, 18 convict surgeonfish (striped, a hand long) tip their heads down on sunlit stones and pick at them, look round, and move on together to the next stone. Be calm and they graze on around you; you can swim along. Rush in and they are off to another stone. At night they rest close to the stone.
- `core/m35_lives/graze.gd` (each decides for itself: where something is left to pick, when enough others have gone, how near you may come), `blockout/blockout_graze.gd`, record key "graze"; the lagoon's record `world_dress/lagoon_v8_graze.json` (bake again with `tools/blockout/graze_spots.gd` when rocks or corals move; AO_GRAZE=0 = none). Sandbox grey_graze = the calm garden with them, `tests/run_grey_graze.sh` (G1 to G10). The garden's own profile is not changed.
- `swimmer_body.gd` "arrive" (how briskly a small fish closes the last centimetres; the old value stays the default). Not on the Mac.

## Mouths that suit the unusual heads (25 Dec, fish faces thread)
- What you will see once a species is packed again: lips that fan evenly round the mouth's corner, also on a flashlight fish and a glassy sweeper; a fine pale strip along the gum where they had needle teeth; no dark slit up the glassy sweeper's gill cover; a light patch under the flashlight fish's eye with a clean, rounded edge.
- Mouth (`cage/mouth.py`, `cage/__init__.py`, `cage/near.py`, `pose_head.py`): the lips' rows are the slit's outline moved out over the skin; the head ring is held back only where a column passes the lips; fewer loops and leaning columns where the skin would cross; the upper jaw lets go of a long throat. `record.py`: a jaw joint drawn in front of the mouth's corner is set behind it.
- Teeth (`cage/teeth.py`, `blender/interior.py`): record rows with crown `villiform` are painted on the lining, not built.
- Gill cover (`cage/gill.py`): under a big eye the eye's own patch of skin reaches the gill slit; it hung on the body's lip under the cover, now on the cover's edge (glassy sweeper, porcupinefish, rabbitfish, surgeonfish).
- Light organ (`light_organ.py`): the hand's trace is drawn as a smooth curve, with a rim of its own over the scales.
- Eye (`eye_look/maps.py`): an iris measured dark stays dark.
- Checks: `tests/test_unusual_mouths.py`.

## Stones made of old coral (25 Dec, rock thread), kept in the store: the garden wears the older stones until the carved ones win a blind round
- What they show: the violet stone, the left olive stone, the ledges and both gate reefs have carved form: old coral heads shoulder to shoulder, steps with shade under them, hollows where the frame stayed open, calm parts between. Two critics had called them "blurry, cloudy stone with no carved form".
- `tools/reef_rock/old_reef.py` (record key `old`) grows that frame in the stone's own field, a palm to an arm wide; light and dark follow it (`cover.py shaped`), no longer cushions of their own.
- `tools/reef_rock/stone_seats.py`: what lives on a stone moves with its new face, on every place of a scene. `finish_head.py` cuts the skin smaller where a chart would stretch and blur.
- New: `v8_head_garden6_{tb,ta,te,tf}`, list `stones_garden6.json`. The pink stones keep their skin.

## 0.6.0-dev (28 Dec 2026, calm garden): moss on two big rocks of the way out
- What you will see: on the way from the garden to the Canyons, low grey green moss grows at the foot of the first tall rock and beside the opening of the arch, thicker toward the opening. The rest of both rocks stays bare. Gary's card, 28 Dec 2026: "Yes, put it in".
- A part beside a place (`way_out.json`) may now bring corals of its own ("reef"); AO_BESIDE_REEF=0 leaves them out, to time them.
- New tool `tools/reef/kit/moss.py` grows it on the rock's own drawn surface, one mesh a rock with four coarser levels. If either rock moves or changes shape, run it again.
- Cost: 5 to 10 draws and 33,000 to 39,000 triangles more in a view; .01 ms a tick (.81 against .80). Not timed on the Mac.
- Still rough: from far away the patch on the first rock is faint and can look painted on.

## 0.6.0-dev (26 Dec 2026, companions thread): Atlas, the Lop: how he is built, and his folding arms
- Nothing changes in the game yet: his body waits for the project owner's yes. `tools/atlas/` builds him, `adapters/godot/atlas_rig.gd` moves his blades and arms, `tools/companion_look.gd` shows him in the garden (`blades=`, `arms=`).
- The arms lie in two slots in his belly, their outside is his skin (as an aircraft's wheel leg carries its door): they swing down, the forearms unfold, the hands open. The first way, a sinking plate, was dropped (Gary: it looked like a lift). No two parts cross in 26 steps. `tests/test_atlas_rig.gd`: the game's joints stand where the design has them.
- LEARNT: an arm that folds away must be checked at every step of its way, not only at both ends.

## 0.6.0-dev (25 Dec 2026, playable garden thread): soft corals cost less than half
- SoftLife 0.5.1 asked all 59 anemones and soft corals of the garden 30 times a second whether she touches them. Now it keeps a list of those within a metre of her body, made again when she leaves that room, and those still folded.
  20,000 random ticks beside the old code: every fold the same number. Slow visit to the garden: 89 to 40 microseconds a tick, 22 of them the girl's own limbs being listed.

## 0.6.0-dev (25 Dec 2026, water and light thread): the sky overhead fades softly, and two places stand in the sun
- What you will see in the calm garden: the sky over her shows lively, pale turquoise glints with soft edges, not flat cyan patches; pools of sun 9 m apart: one on the meeting and the pink ledge, one on her whole start (sand, near fans, the pink fan she swims to), the outer reefs there in soft shade.
- Why the patches were flat cyan: a clear sky's blue is so strong that the film clipped it to one colour, and the open sea's foam drew ragged strands over a place where no wave breaks. A level's "water" may now say
  "under_pale" (how far the window turns to pale daylight) and "under_foam" (how much foam shows from below; 1 = all, as before). Every other place is unchanged.
  "under_soft" takes out a share of the surface's contrast, more the lower she looks; "under_long" leaves out waves shorter than so many m. The garden needs little of the first and none of the second: calmer read as a blurred smear.
- Sand near her is cream, a little darker than she and the corals, no longer nearly white; its light net and ripple stripes are calmer. In shade it leans to blue-grey (new "sand_cool"); cream without its sun read as mud.
- A place names what must stand in the sun or in the shade and when, in its profile's "sun_on" and "sun_off"; tests/test_level_light.gd T12 checks it. T1 knows "clouds" and "cloud_m" (it had failed since they came in).

## One group in the sun, the next in soft shade (25 Dec, water and light thread)
- What you will see in the calm garden: broad gaps of sun wander slowly over the reef, so there is always one sunlit group with coloured shade round it. Before, every coral got the same light (first wish of two critics who set the garden beside film stills).
- `look/sun_map.gdshader`, `adapters/godot/sun_map.gd`: a level's "sun" may say `clouds`, `cloud_m`, `cloud_at`, `cloud_t`. An art gain, said so there. No spot is laid on a thing; the gaps go on for ever. All that the sun lights and the shafts read them; off (0) everywhere else.
- The sea's surface from below: `under_hue`, `under_edge`, `under_reef` (a level's "water"): no more green blots, softer windows of sky.
- Specks in the water: `motes_n`, `motes_mm`: few, large and soft near her, none far off. Sun net and ripples on the sand calmer (net -.7, sand_slope 2.2).
- Test: `test_level_light` T11.

## Corals from a cool dark root to a light tip (25 Dec, hero corals thread)
- What you will see in the calm garden: branching corals start dark where they leave the stone (gold and pink in plum, green and blue in their own deep hue) and end in lighter, warmer tips; the sun comes through those tips and the rims of plates; domes, brains and columns have a dark line at their foot; pale tips keep their colour in full sun.
- Why: four critics beside film stills named "one matt colour from root to tip" first.
- `look/coral_life.gdshaderinc` 0.2.1: life_root, life_thin, a cap that keeps the hue. The bushes take part of this coat now too. The lagoon does not have it (life off there).
- `look/coral_macro.gdshaderinc` 0.5.1: star cups stay visible to about 5 m, was 3.
- Weight on the M1: 11,081 instructions, was 10,870. Not timed on the Mac.

## Far corals keep their stone foot in the lagoon (25 Dec, hero corals thread)
- What you will see: from 3 m on, the lagoon's slanting staghorns and wall sea fans no longer lose the wide stone foot they stand on, and the fan's foot is stone, not pink.
- Cause: `hero_far.py` builds a far coral from its lines, and the foot is no line. `tools/reef/kit/far_feet.py` puts the near foot's own outline under every far level (21 to 120 triangles); `tools/reef/mesh_arrays.gd` hands a library's meshes over and back.
- 40 far meshes of `lib_garden9` (pack `lib_garden9_feet.tar`), same names, no cell rebuilt. Run both again after the library is rebuilt from its .glb files.
- made_vs_drawn on these ten corals: outline, colour and variety pass. Two "lean" rows stay red: the row reads an angle of 0 where it has too few pixels to measure one.

## Star cups on the domes, combs on the brain corals (25 Dec, hero corals thread)
- What you will see in the calm garden: close up, a dome coral is covered in low round cups with small rays, a brain coral's walls carry fine blades and its valleys are a deeper, warmer violet. Both had the same smooth skin before. Their smooth base now turns under the crown and wears a duller crust.
- `look/coral_macro.gdshaderinc` 0.5.0: UV.y 3 to 4 = star cups, 5 to 6 = comb. Every other piece is drawn as before.
- `tools/reef/kit/close_skin.py` writes these numbers into finished pieces, no regrowing: eleven domes and brains v226, in the garden in place of v218, v220 and v223.
- Weight on the M1: 10,388 instructions, was 9,945. Not timed on the Mac.

## Plate corals with ribs (25 Dec, hero corals thread)
- What you will see in the calm garden: the plates are thin folded sheets that open out of their foot like a trumpet, with ribs that fork toward an uneven, pale rim. Before, each was a smooth thick disc on a post ("cut sheets", two critics beside the film stills).
- `tools/reef/kit/hero_plate.py` 0.3.0: nine plates v225 (violet, mint, pink), same footprint and up to 9 % lower than v218 and v220, which they replace in the garden. 24,000 triangles near, as before.
- `hero_far.py` `under`: a plate's coarse levels lie under its fine skin. The coarse one throws the near one's shadow, and where it stood above the ribs it drew black dots.

## Each ledge of the garden in the colour of its own corals (25 Dec, rock thread)
- What you will see: the low ledges on the way in no longer wear ochre, pink and brown at once. A ledge under violet corals is violet, one under teal corals teal and lighter, and so on.
- Cause: two stones stand in fifteen places and wore one skin, a mix of what grows on all of them. Now `v8_head_garden5_te` and `_tf` carry one skin of shape and four coats (rose, violet, green, gold; `finish_head.py` record key `coats`). `tools/blockout/garden_coats.py` gives every place the coat of the corals that stand on it; it runs with the level's own tool, so a moved ledge gets the right one.
- The left stone (`v8_head_garden5_ta`): teal ends near the teal corals, its free face is olive. The right pink ledge (`_m2`) ends in a thick rolled edge, no thin sheet on the sand.
- Lighter: their maps are 2048, was 4096 (speed thread).

## A cushion of upright fingers, and pillars in lilac (25 Dec, reef thread; placed in no scene yet)
- `tools/reef/kit/finger_cushion.py`: a low broad colony of 91 to 168 upright fingers with round pale tips over dark gaps, three shapes (0.8 to 1.1 m wide) in violet, rose, gold and teal, so the garden has a second small shape beside its forked bushes. Pack `fingers_v240.tar`.
- `tools/reef/kit/dye.py` 0.3.0 takes three colours (deep, body, pale); with it the lagoon's pillar corals exist in lilac, and the middle one in gold. Pack `pillars_v240.tar`.

## Brain corals and soft trees keep their ridges in the lagoon (25 Dec, reef thread)
- Small brain corals and soft trees lost their fine ridges a few metres away, because their coarser copies began too early (`tools/reef/build_cells.gd` `RIDGED`: these two kinds step down 1.5 to 2.3 times later). The four worn ones the nightly check named pass; same 6,010 corals, 631,198 triangles in the key view (limit 700,000). Store folder `cells_lagoon_v8_v124e`, replaces `v124d`.

## Small living bodies on the corals, and a soft rim of light (25 Dec, hero corals thread)
- What you will see in the calm garden (Gary 24 Dec: "the scene/assets look unfinished. Compared to a movie still"): swim close to a branching coral and its arms are covered in small polyps, pale at the tip and deep at the foot, where there was one smooth skin with pits. Every coral but the sea fans has a soft pale outline. Up close tubes and domes are clean again, big brain corals keep their ridges, and a pink in the shade goes deeper instead of brown.
- `world_dress/polyp_field.gd`: one field round the eye, every polyp 1 to 1.5 cm on any size of coral, sown on the arms of bushes, thickets and staghorns within 2.8 m (at most 30,000 of 12 triangles), found on a worker. `AO_POLYPS=0` = off.
- `look/coral_life.gdshaderinc`: its strengths have a near and a far value (blind judges found the near skin bruised); a colony's own tone sits with its group's light in `INSTANCE_CUSTOM.zw` (`ReefCell.own_light`), so all darkening has one floor. `velvet_rim` in `look/coral_skin.gdshaderinc`, on with `velvet_k`.
- Weight on the M1: 9,988 instructions, was 9,182 (speed thread); a polyp 7,459, on the eye's own layer (no map, no mirror draws it). Not timed on the Mac.

## Garden stones closed over by life (25 Dec, rock thread)
- What you will see once the garden's scene takes the new stones: no bare pale rock. Every stone is covered by soft living cushions, packed small round bodies and turf, in the colour of the corals that stand there, one colour running into the next, and low mounds break its outline. Gary: "the scene/assets look unfinished. Compared to a movie still"; in the film stills no rock is bare.
- `tools/reef_rock/cover.py`, `stones_garden4.json`: ten stones v8_head_garden4_* in the place of today's ten; shapes at most 5 cm out or in, same place and frame.
- `world_dress/dress_cell.gd` `skin_of`: a piece that has a living skin (maps ending in 4) wears it, with a turf tile (`T_Rock_Living`) at arm's length; all other rocks stay as they are. Same shader, same reads.
- Check: `test_dress_cell` D10.
- `adapters/godot/scene_place.gd`: a visitor touches a stone's own light touch skin (`<piece>_TRI` in its file, within 1.7 cm of what is drawn), no longer every drawn triangle.

## The garden's sand keeps its form, and shade goes deep (25 Dec, water and light thread)
- What you will see in the calm garden (Gary 24 Dec: "the scene/assets look unfinished. Compared to a movie still"): the sand keeps its cream and no longer burns out in the sun; the light net on it is finer and softer; gaps between corals and the foot of a stone sink into a deep colour.
- `shade_deep` (a level's "water", `ao_own` in `look/reef_light.gdshaderinc`): where a spot is closed in, the water's light falls off faster than its openness says. On sand and stone toward blue-violet, on corals and fishes into the paint's own colour, so pinks stay pink. Sunlit sides keep their light. 0 = true (all other places).
- `sand_pale`: the share of the floor paint's own colour taken out, as the approved picture's sand is paler than ours.
- `net_size`: how large the deep light net's cells are, 1 = as the sea folds them. In the garden .5: the true ones, 1 to 2 m wide, hid the sand.
- `world_dress/light/calm_garden.json`: sand 1.15 (1.1), sand_pale .28, sand_slope 3 (1), net -.55 (.11), net_size .5, shade_deep 1.6, red .77 (.62), silt 1.05 (1.3: far reef a little clearer).
- Weight on the M1: corals 10,132 instructions, was 10,108. Test: `test_level_light` T10.

## Bushes of small soft polyps, and a low cover for the garden's stones (25 Dec, reef thread)
- What you will see (Gary: "the scene/assets look unfinished. Compared to a movie still"): from an arm's length a pink or green bush is many small round bodies side by side instead of one smooth skin with pits; its heart is a warmer pink and its tips stay pink in the sun (they went white).
- `look/coral_macro.gdshaderinc` 0.4.0: UV.y above 1 = soft polyps. Only the bush files v230 ask for it (`"polyps"` in `tools/reef/kit/kit_export.py`); every other coral is drawn as before. v230 replaces v227.
- 0.4.1, bush files v238 (replace v230): from 2 m on, where the small bodies get too fine for the picture, bodies 2.6 times as wide take over and fade out by 6 m, so a bush no longer goes smooth where the camera mostly is.
- `tools/blockout/place_keyframe.gd` `--tries`: a try may have its own "camera" and "coral" numbers, so several views come out of one load.
- `tools/reef/carpet.py`: groups of small cushions and knobs (2 to 6 cm) round the corals' feet, grown on the stone's own surface, each group in the colour of the skin under it. Tool only: the garden leaves them out (on the covered stones they read as balls).

## Garden bushes of three ages, a coat with a dark heart and pale tips, and a bend of its own for every coral (25 Dec, reef thread)
- Gary: "Looking too copy pasted and chaotic", "lighter values at the tip or something?" Nothing changes in the game yet: the pieces wait for the garden's joint before and after.
- Ages: a small bush was the same shape shrunk and a large one the same blown up, so arms side by side differed five to seven times in thickness. Now young (3 to 6 stems, 0.33 m wide) and old ones (17 to 24 stems, a round crown 0.9 m wide) with arms of one thickness, 4 and 8 shapes, pink and green, five levels, solid blocks. `tools/reef/ages.py` gives each seat of a garden the age its width asks for.
- Coat: light follows the whole coral, not each twig: deep heart and foot, full colour, pale only on ends along the crown's outer edge. Also on the eight worn bushes.
- `look/coral_own.gdshaderinc` (`own_k` in `world_dress/scene_place_coral.tres`, 0 = off): every coral bends, leans and stretches a little by its place; the foot stays. `tools/reef/own_shape.py` measures it against the solid blocks, which do not bend.
- `adapters/godot/scene_place.gd` `SKIN`: a coral of many fine arms keeps its nearer levels longer, by its skin and not its width (its arms turned to shards 2 m away).
- `tools/blockout/level_stills.gd`: a look may set numbers of the corals' material (`"coral": {"own_k": 1}`).

## Corals with a life of their own (25 Dec, hero corals thread)
- What you will see in the calm garden (Gary 24 Dec: "Looking too copy pasted and chaotic ... Breaking the values", "lighter values at the tip"): no two corals of a kind share one paint. Each is a little lighter or darker, warmer or cooler; dark in its heart, pale only along its outer edge; calmer from afar; low swellings and a fine grain up close.
- Causes: every colony of a kind wore one exact paint (1,145 lilac thickets), and each small arm ran from dark to pale, so a field was one even speckle.
- `look/coral_life.gdshaderinc`, called in `look/seabed_surface.gdshader`; `ReefCell.life` reads each kind's mean paint once from its coarsest mesh. On in scene places (`scene_place.gd`), `AO_CORAL_LIFE=0` = off. The lagoon's corals are drawn as before, the part is out of their program (`test_program_fit` PF6).
- Bushes keep the coat their files are painted with; sea fans take the tone but no relief (it made their twigs lumpy). Light per clump (`INSTANCE_CUSTOM.w`) multiplies on top.
- Weight on the M1 (speed thread): 9,717 instructions, was 9,182; skipped in the shadow passes. Not timed on the Mac.
- `tools/blockout/level_stills.gd`: a look may set the coral skin's numbers ("coral": {"life_relief": 0.6}).

## The girl looks into her turns (25 Dec, girl in the game thread)
- What you will see: when she turns, her head goes first. Before, it trailed her body by about 11 degrees; now it is 5 to 10 ahead (swims at 0.6 and full stick, 0.8 and 1.2 rad/s).
- Cause: swimming, her face hangs under the body's line, toward the belly, and in a bank the belly points out of the turn. The neck gives back what the bank takes (`body_rig.gd` `turn_look`, `g_bank`; only a body with `girl_bind.json`).
- Tests: the girl's 121 rows at 60 Hz fail on the same seven as before.

## The girl's thick boots stand on land (25 Dec, girl in the game thread)
- What you will see: nothing yet; places with land keep the grey swimmer. Her land tests at 60 Hz: 46 rows failing before, 4 now.
- Cause: a planted foot rolled over the sole's underside. Her boot bends at a toe joint 52 mm above the ground, so each heel rise pushed the toes 14 to 26 mm into it. It rolls over the joint now (`body_rig.gd` `fd_sole`, `foot_placer.gd` `rocker_ball`), the toes flat across their whole width.
- Stairs: walls and treads counted 37 cm for a 26 cm boot, so no tread was long enough. The boot's own ends count (`foot_fw`, `foot_bk`).
- Across a slope the contact that takes over, heel or ball, is held where it stands (`plant_pt`). In a bunk the heel lies on the mattress (`pose_rest.gd`).
- Other bodies: every part acts only on a sole thicker than 1 cm; the measured body and the stand-in pass 121 of 121 each.
- Test: J7's slide follows the toes' sole under the joint for a thick boot (it followed a point that swings in the air). Limit unchanged.
- Open at 60 Hz: B37 (foot let go one tick late going down the stairs), B18, B36, B92 by a hair; at 30 Hz B94, B14 15 deg. Hands near the sand: B91b, B91c, B91d.

## Silver fish under the First Cave's roof; clownfish eggs that read as eggs (25 Dec, animal stories thread)
- What you will see: the 110 sweepers in the First Cave's sunbeams are silver fish with eyes, fins and beating tails, no longer plain brown ovals. The clownfish's eggs are grains of their own tone in small clumps with a ragged edge, darker than the fish; before, one flat orange patch.
- Record key "bodies" ({species: file}): the real body a level's colonies of that species wear. `blockout_animal.gdshader` "beat": a tail beat for them. `tools/blockout/sweeper_bake.gd` makes the sweeper from the key picture's (which had no fins): 488 triangles.
- `blockout/young_egg.gdshader` 0.2.0, `blockout_hatch.gd`. Checked: run_canyons, run_grey_hatch. Not on the Mac.

## The girl pulls with her arms, and the camera looks down over her back (25 Dec, girl in the game thread)
- What you will see: swimming gently she pulls with both arms and rides each stroke; with the boost, or when you let go, she finishes the stroke and glides with her arms along her body (Gary's card: "Both: strokes slow, glide fast"). The camera no longer hangs behind her soles: it stands over her back, so you see her head, hair, arms and the way ahead. The grey swimmer and life on land keep today's camera.
- Strokes (`body_rig.gd` `AS_*`, `arm_stroke`): a real breaststroke's path (Quaternius Universal Animation Library, CC0) from her own shoulders, in her own timing; it starts and ends at the pull's end, where the held trail is. Within 0.62 m of the sand she glides, and a pulling hand stays 21 cm over it. Only the girl's body.
- Camera (`camera_rig.gd` `OVER_BACK`, `actor_rig.gd` `lie_share`): cause of the boots in the picture: the lens hung 1.4 m behind her eye along her line, and lying flat her boots are there. Pack and body hid 29 % of her hair in a swim, now 1 % (turning 59 to 15, climbing and diving 61 to 10, sprint 40 to 1).
- Under a low roof the raised lens comes down before it comes nearer (`roof_duck`); looking steeply down it never tips over the vertical (it spun round in one tick). New cases C3 and a random run in `test_camera.gd`.
- Neck: the rig reads a body's own neck joints from `girl_bind.json` "neck" (two bones of two lengths, a base behind the chest); without the block nothing changes.
- `tools/girl_garden_film.gd` TOUR=2 SIDE=game: the pass film through the player's camera (hang, start, swim, sharp right, sharp left, garden, stop, start, boost). `tools/girl_film.gd` CAM=game.
- Open: three hand checks close to the sand (B91b, B91c, B91d) fail with the girl's body, with or without strokes; thick boots on land.

## The three sharks of the First Cave are alive (25 Dec, animal stories thread)
- What you will see: toward noon the sun comes down the Chimney and crawls over three sleeping nurse sharks. The old one wakes, yawns and moves to the shade; the small one follows; the last one wakes because it lies alone, and comes to look at her if she hangs still. She who rushes in finds an empty bed for two minutes. By night they hunt as before (grey heap).
- `core/m35_lives/heap.gd` 0.2.0: a day ("loop", "shade", what the sun and the others' touch do to a sleeper), the rock felt by ray and by contact, and her: a shark turns round on the side away from her. `swimmer_body.gd`: a long body swims its turns ("bend") instead of folding up on the spot.
- A living body for them: `blockout/blockout_shark.gd`, `blockout_shark_skin.gd`, `tools/blockout/nurse_shark.py` (lids, breath, yawn; brown grey back, pale belly, soft clouds). `sandboxes/canyons/heap.json` replaces the resting "nurse_shark" colony in the Canyons; `first_cave_light.py` reads it.
- Level `sandboxes/cave_noon` (`run_cave_noon.command`), checks N1 to N11 in `tests/run_cave_noon.sh`. 0.81 ms of brains a tick in the cloud. Not run on the Mac.
- The clownfish's eggs and young wear the shade between things (screen AO gate G1, G2 were red in the night of 24 Dec).

## God rays 1.3.0: the same rays, less work every frame (25 Dec, god rays thread)
- What you see: nothing different (the test pictures differ by at most 1 of 255).
- Why: Mac run six timed 1.2.0 at 1.7 to 2.0 ms a frame, 1.0.0 at about 1.0; the extra was there in empty sea too.
- `look/god_shade_cells.glsl`: the rock picture's cells are made only with a new rock picture, the movers' with gathers and one direction after the other: about .65 million looks a frame instead of 3.3 million.
- `look/god_beams.glsl`: a traced ray makes two atomic adds instead of four (two texels share a word); the net's patch shares are kept and drawn again only when the eye has gone 32 texels, instead of 12 hashes a texel each frame.
- With AO_GPU_MARKS each step has its own row in the time table ("AO god rays: ..."). Not timed on the Mac yet.
- Test: test_god_rays G9 (what is kept equals what is drawn anew; no counter runs over).

## First Cave round 4, bark of the Coral Trees, a way back to the garden (24 Dec, open world thread)
- What you see in the First Cave: stone with fine pits as real relief and broad slate, violet and sage patches; a back wall with layers instead of blue haze; tan sharks in the sunbeam.
- What you see in the Coral Trees: an even cobble of small polyps and many small dots, without dark smears and orange patches; whiter sun on the bark.
- The Canyons have a door back: she comes out at the calm garden's eastern door ("doors" with "arrive").
- A place's light and each room's may now say "deep": how far the eye opens in the dark where a place wears its own light grid ("shade_lift" does nothing there). The high branches of the Coral Trees were black because of that.
- The First Cave's sharks lie in a shallow bed worn into the sand (it stood 11 cm over the front one's belly and hid its jaw), and haze and sunbeam stand in the room ("clear" 3 m there; the Canyons' 11 m was longer than the cave).
- A cave that states its own haze keeps it: the roof rule (sky_share.gd, "clear") thinned the First Cave's from 4 to 0.55, so no sunbeam stood in it. Caves that say nothing stay as they were.
- Test C10: open water leads from her start in the Canyons to every door.
- Causes: the cave's water had four times less contrast on the back wall than the picture (too much silt) and no red left; the bark's paint had a broad dark tone, gold drifts and strong own light over its relief.
- `ledge_pores.py` makes a second skin, "fine", for rooms she swims close to. Bark 15,366 instructions on the M1 (was 15,417). Not timed on the Mac.

## A side fin whose root stays in its flesh, and lines that run over the back in one piece (25 Dec, fish shapes thread)
- What you will see: a fish that hangs still and rows with its side fins keeps a smooth fin root. Before, a pale piece with a cut edge stood out in front of the root whenever a fin opened wide (snapper and trevally most). A clownfish's black lines cross its back without a step; so do the bars of every banded fish.
- Fin root (`cage/fin_foot.py` `begin`, `blender/export_glb.py`): a side fin's rays have their heads deep in the body and turn whole about them, and the flesh over them follows only by and by. So the hidden start of the web swung out through the skin. The near fin now begins just under the flesh's upper edge (`BEGINS`). All species, fewer triangles.
- Lines over the back (`fish/creature_school.gdshader`): each fish's marks lie a little differently on its two sides, and took a new side at once at the middle line. The field that bends them now runs through the fish as it runs along it (`WHO_RUN`): one piece over the back, the flanks still apart.
- `tools/fish_close.gd`: views `top` and `nape`, from above.
- Checks: `test_fin_bases` (a side fin held 26 degrees off; planted: the rays whole), `test_individual` ID5 (planted: a side of its own from the middle on, and sides that part too fast).
- Packs: clownfish r13, snapper r15, trevally r16, sergeant major r4, moon wrasse r4 (all _dec25), 150 to 190 KB lighter each.

## Fins like a living fish's, and a clownfish that stays orange from the front (25 Dec, fish shapes thread)
- What you will see: thin, soft fins with fine rays that fork and a rim of their own on snapper, trevally, clownfish, sergeant major and moon wrasse, where they looked like cut card. The clownfish (Gary 24 Dec: "Clown fish still looks off.") has a broad blunt face with its white ring all round, a round tail, full black fin edges, and no grey veil or white blobs on its face.
- Fins, in the shared maker (`fins.py`, `cage/near_fins.py`, `maps.py`, tracer `living.py`). Causes: the near fin map of a small fish was 300 to 500 pixels (now 1,024 at least); rays forked at half their length (now a third, then once more); no sag, no streaks, the same cut on every ray's rim; a clear rim drawn solid; pale belly skin climbing on to coloured fins; and a round fin's front edge read as one long first ray, so all ray tips bunched at the rear. The tracer measures where the first and last ray end (`fins.<fin>.first / last`) and the tips spread between them.
- Clownfish record: body behind the gills 1.13 x as wide as the face, belly outline, tail, anal and belly fins measured on seven living ones; the faces thread's eye, mouth and snout.
- `fish/creature_school.gdshader`: what a wet skin mirrors edge on takes the skin's own hue (`EDGE_OWN`); a bare head carries one gleam in its own hue (`GLEAM_OWN`, `HEAD_DULL`), the sun's broad shine keeps to the scaled body; a fin's clear rim lets the water behind it through (`fin_clear`).
- The eye takes the water's light as the skin does (`cl_own_fill` for eye and cornea). Through the engine's ambient light its ring stood brighter than white skin in the calm garden's sun, on every fish with a clear dome.
- `tools/fish_close.gd`: `AO_CLOSE_LIGHT=calm_garden_keyframe` draws a fish in that level's own light, `AO_CLOSE_TURN` turns the place under the sun, `eye:name=value` in `AO_CLOSE_SET`.
- Checks: `test_near_fins` (tips all round a round fin, pale skin, tail's outer rays), `test_fin_light` (clear rims), tracer `test_living` (first and last ray).

## The clownfish's own eye and mouth (24 Dec, fish faces thread)
- What you will see once it is packed: a big black pupil with a thin gold line in the face's own orange, no dark ring round the eye; a mouth that is one flat line with its ends turned down, as on living ones. It had a doll's bright glass eye and lips that curled up when seen from a little above.
- `eye_look/maps.py`: a record's `paint.eye.look` may say `edge` (light left at the iris's outer edge, 1 = no dark ring) and `strands` (x the style's).
- `tracer/living/clownfish.json` mouth.corner 0.052, -0.031, and `mouth.roll`: lips that barely roll out, a line in the face instead of a rubber rim. Head-on photos look down on the fish (26 degrees on the one measured); read as level they had put the corner 0.02 too high.
- `record.style.vessels`: a share of the vein lines under the skin (default 1); on the clownfish they read as cracks in the cheek.
- Check: `test_how_bright_an_iris_is_belongs_to_the_species` (the style's dark edge planted).

## The calm garden's way out opens into blue water (24 Dec, thread "Make the calm garden playable")
- What you see: the garden lead's newest arrangement in the level. Past the pink fans the sand lane opens into open water, and the last stone has its own coral field.
- A door between places may say where she comes out ("arrive"), so coming back from the Canyons can end at the garden's far side. A door she comes out in stays shut until she has left it (`tests/test_place_door.gd`).
- The nightly run now swims through the garden (`tests/run_calm_garden.sh`).

## A place's key picture, shot in the place itself with its cast (24 Dec, key frame thread)
- What you see: the calm garden's key picture (the girl meets the snapper) taken inside the level she swims in, no longer only on a stage built for it. From the same camera the colours stay within a few points of the stage's picture.
- `tools/blockout/place_keyframe.gd`: `--cast PACK` puts the picture's own girl and posed fish into the level, dressed by `tools/keyframe_stage.gd` (`guests`), so nothing is dressed twice; a shot may name the film camera's lens (`lens`, `focus`) and the sea's moment (`clock`: which line of light lies where).
- `world_dress/keyframes/calm_garden.json`: lens 3.6 sharp at 0.74 m (between the snapper at 0.5 m and her face at 1.4 m; sharp on the fish alone it looked cut out), clock 35.5 s, five groups of guests. What lives in the level itself stays alive beside them.
- Shots without these keys (the Canyons, the forest gate) are drawn as before.

## The First Cave from its key frame, Coral Trees round 8 (24 Dec, open world thread)
- What you see in the First Cave: the key frame's own room, with its stone beds, golden soft trees and plum fans. Around noon a real beam of sun falls through a chimney in the roof onto three sleeping nurse sharks, which have real bodies now. She can swim up the chimney.
- What you see in the Coral Trees: clean bark (the closed polyps left gaps that drew brown scribbles), crisp branch shade, deeper contrast, rays in the open water. Blind judge, Blender / game: 7.8 / 7.4 (was 7.7 / 6.9 at best).
- New for every level's light: "rooms" (`WorldRoot.set_rooms`): a cave or hall with its own "water" settings, taken in 32 steps as she swims through its door. Left out, nothing changes. Test T9 in `test_level_light.gd`.
- `blockout_colony.gd` "rest": "body" (a mesh with its own paint) and "beds" (heading and length of each sleeper). Without the file the plain shape stands.
- The First Cave's roof opening is really open: coarse shadow and collision faces lay over it like a lid, so no sun fell on the sharks and she could not have swum up. `first_cave_light.py` quarters wide faces before it cuts; new check C9 (`tests/test_chimney.gd`).
- Stone: rock with modelled beds and joints wears its own tile, pits and bare chalk without painted cracks (`tools/blockout/ledge_pores.py`); a level's "ledges" take "other": [{"begins", "stone", "tile", "hue"}], so parts whose names begin so wear another tile. The Canyons' rose is calmer ("hue" 1.3 to 0.8) and the manta's belly warmer (`GiantSwimmer.PAINT`, its blue measured against the picture).
- Tools: `first_cave.py`, `first_cave_light.py` (chimney, shark). Supersedes the grey cave room (room2_*) in the Canyons level.
- Bark 15,417 instructions on the M1 (was 15,527). Not timed on the Mac.

## The calm garden is a place to swim in (24 Dec, thread "Make the calm garden playable")
- What you see: Gary's approved garden picture as a level (`sandboxes/calm_garden`, `run_calm_garden.command`). She swims in over bare sand, a snapper comes to look at her, a clownfish family guards its anemone, and a way out leads down to the Canyons, which open when she gets there.
- The arrangement is the garden lead's scene, never set by hand: `tools/blockout/calm_garden_level.py` takes it over after each of the lead's rounds, with the picture's sand joined to the map's ground (`calm_garden_ground.py`). `adapters/godot/scene_place.gd` builds any picture's scene as a place: one batch of corals, solids, soft corals that give way. `adapters/godot/place_door.gd` opens the next place.
- Pass numbers in PASS.md, measured by `tests/run_calm_garden.sh`: a slow and a rushed visitor swim through and out, 4,354 of 4,354 stones and corals are solid, the slow visit takes 3.8 minutes. Not measured on the Mac yet; the key picture shot in the level is not judged yet.
- Root fixes found on the way, for every level:
  - Water: whether a line of sight has a floor under it is a share, no longer yes or no. A mound of sand stood in a hard-edged box of darker water before.
  - Currents take the level's own depth; at 9 m she was pushed about as in the lagoon's 2.4 m. "lee" = how much of the sea's motion a sheltered place feels.
  - `ReefCell`: from level 2 on a coral throws the shadow of the level under its own, and a cell may set its levels for one lens and follow the camera's. Soft corals and anemones throw their middle level's shadow. The middle of the garden fell from 17 to 8 million triangles with twice the corals.
- `tools/blockout/level_stills.gd` counts triangles by picture and shadow, and can leave nodes out.
- Store: `assets/world/calm_garden_r1/calm_garden.tar`.

## The garden's bushes keep their branches from far away (24 Dec, reef thread)
- What you see: from 12 m on, the teal and rose bushes are bushes with branches. They were smooth lumps: their skin had been cut down to 588 and 80 triangles, and that closes every gap.
- Levels 3 and 4 of `kf_kit_bush_teal_w1..w8_v224` and `kf_kit_bush_rose_w1..w8_v220` are built again from the bush's own stems. Same file names, so no level or list changes; the start distances stay as they are.
- Level 3 has 582 to 588 triangles as before. Level 4 has 195 instead of about 80: with 80 it came out as a star or a lump.
- Mean colour fitted to the full bush at 14 m, within 3 %; the far bush covers 82 to 91 % of the full one's pixels.
- Store: `bush_far_v126.tar`.

## The deep web of sunlight: thin single lines that soften with depth (24 Dec, water and light thread)
- What you see: on open sand 9 to 16 m down the web of light is fine and single, and fades down the slope. It was thick, doubled and as sharp at 14 m as at 6 m. The garden key view, the Coral Trees and the Canyons keep their look; the lagoon does not use this net.
- Causes: the blur looked at nine spots on one ring, so thin lines came out two or three times side by side (now a bell curve in two passes); and light that the water scatters on the way down still drew lines (now .6 is left at 8 m, .4 at 14 m). "net" in the four deep light files goes from -.25 to the traced strength, .11.
- Film lens, only in key pictures: what stands in focus is sharp again. The pixel itself had been counted once beside 64 looks at its neighbours (found by the girl thread). New check L4 in test_lens.

## Pale coral tips no longer burn out to white (24 Dec, hero corals thread)
- What you see: in the garden the pale tips of the lilac and violet thickets and of the teal bushes keep their colour in the sun. The blind judges had named white, burnt-out tips three rounds running.
- Cause: their brightest paint gave back .96 to 1.0 of the light in one channel; a living pale tip gives back about .6. `calm_tips.py` (new, first tried by the garden's lead) is their last paint step: over .5 only .45 of the rest stays, now .72 at most, with the same hue at every distance.
- 19 corals v224, 95 files (`calm_tips_v224.tar`): colour only, every shape is the same as before. The garden's list takes them up. The lagoon does not change.

## The look check sees the reef (24 Dec, reef thread)
- What you see: nothing new. The stored pictures of the look check showed water, grass, the swimmer and the fish, but no coral: the lagoon got new corals and every check stayed green.
- New approved picture `lagoon_key.png`: the lagoon's key view at noon, without the girl and the fish. Limit as for the others: no 32 px block may move by more than 3 delta E. A single small coral far away can still slip through.
- Planted fault in the same run: the corals' colour ramp switched off must fail (150 of 480 blocks). A second run of one build moves no block (worst 1.0).
- `tools/coherence_shots.gd` 0.11.0: `AO_COH_FAULT=coralpaint`, `AO_COH_BARE=1`; a run ends after the last view asked for.
- `tests/run_look_check.sh` empties its own output folder first: a frame left by an earlier run was judged in place of the new one.
- A new reef, rock, sand or lagoon light that is meant to look different renews this picture too (`LOOK_REFS_UPDATE=1`).

## The garden's bushes and its moon coral are solid (24 Dec, reef thread)
- What you see: nothing new. What you feel: she swims round the teal and rose bushes and the moon coral, not through them.
- 17 files (`kf_kit_bush_teal_w1..w8_v219`, `kf_kit_bush_rose_w1..w8_v220`, `kf_kit_moon_sage_1_v123`) carry two closed blocks each, 40 to 51 corners together. File names, drawn meshes and far versions are as they were, so no level or list changes.
- `tools/reef/kit/solid.py`: adds blocks to any finished coral file; one cut where it leaves the least empty water inside. At full size a tip stands out by up to 7 cm and the emptiest corner is 12 cm from the coral.
- Store: `garden_solid_v126.tar`.

## The calm garden's own second of the sea, a snapper that looks at her (24 Dec, key frame lead)
- What you will see in the garden's key picture: a line of sunlight runs over the snapper's head and the girl's cheek, sleeve and jacket, and the snapper looks at her with its mouth a little open.
- Nothing in the light is moved for a picture. `tools/light_truth/net_moment.gd` writes ten minutes of the deep web of light, `net_moment.py` follows it over the things a picture is about and lists the seconds when a line runs over them and none over what must not burn. Forecast against drawn: snapper .92 alike, face .85, sleeve .85, sand .65, and only at the right second. The garden's moment is now clock 35.5 (55 before).
- Key frame stage: a posed fish's eyes take "gaze" (to the snout, up) from the scene's list, drawn by the game's own turned eye. Its flank shows through the clear web of its side fins and its wet shine ends before the tail, as in a school since the moon wrasse's change (`flank_seen`, `cl_sheen_end`).
- `keyframe_fish.py` turns the fish's own jaw, gill cover and mouth bones before the pose is laid on, and lays a picture's poses on the new sergeant major too (`sergeant`, the school's middle level). A pack that holds `sergeant_with_textures.glb` wears its coat; older packs draw as before.

## The lagoon's corals worn, no two alike (24 Dec, reef thread)
- What you see: broken arms, bitten rims and old dead patches, stone-coloured feet instead of coral-coloured ones, and many more shapes: 200 new corals to pick from (162 before). The big branching corals, tables and sea fans are the 24 worn ones of PR 618. Gary: "They look copy. Need an imperfection / erosion pass".
- The left boulder has one large old bush with thin branches, some middle ones and a few small, with pink corals and orange shelves in the shade below. The wide views keep what was judged better as it stood: the bare lower stones, the tall mint crown, the green mass at the right foot and the far mound wear the very shapes they had (`kit/keep_shapes.py`, a 17th value of 1 in a grown row).
- An old, wide bush is a class of its own (from 0.78 m): more and longer branches of the same thickness. A middle one drawn larger got clubbed ends like bones. Finger corals taper, and their pale ends blend softly.
- `tools/reef/kit/worn.py`: grows another colony of a kind with its own proportions, wears it (`coral_wear.py`) and paints the holdfast as old skeleton. A library with `stone_feet` gives its corals tone numbers from 50 up (`look/coral_tones.gdshaderinc`): there the lowest part of the paint ramp shows the file's own stone. Older libraries draw as before.
- Near the camera on the left boulder: one leading bush opens like a cup from one foot with bare rock below it, the middle bushes and the pink branching corals are the big worn kind grown for close up, and one small pink tree and one stack of salmon shelves stand apart. A grown row may name its shape: a 17th value of 10 or more = shape number plus 10 of the largest class.
- Feet: the big branching corals and tables lose their own colour where the stem leaves the foot, the flat rim on the rock is old stone (`hero_library.py` `foot_stone`). It read as a green smear on the rock.
- `tools/reef/stand.py`: looks on the coral's real mesh for feet that hang over an edge or curl off the rock, and for arms that go through the rock and come out as loose drops, and sets the coral deeper (an 18th value in its row: how far the build raises it), moves, turns or shrinks it a little until it stands (`kit/mesh_pick.py` = the build's choice of mesh and pose in Python). 1,795 of the lagoon's 6,152 corals failed; 81 still miss it by a little.
- Grower: `redo=1` keeps a grown reef as it is and regrows only the areas marked "redo"; an area can say how wide its family is (`kid`). Ochre grows only where the sky reaches: yellow in a thicket's shade goes black with gold flecks.
- `tools/reef/lib_meshes.gd` writes a library's meshes in seconds, before the cells are built side by side.
- Store: `cells_lagoon_v8_v124d`, `lib_garden9.tar`. Rows and recipe: project files `plans/reef_life/worn_v124/`. `lib_garden8` stays for the Canyons and Coral Trees.

## Fish mouths: a full row of teeth, no blue floor, and a mouth that starts at the snout's tip (24 Dec, fish faces thread)
- What you see when a fish opens its mouth close by: teeth side by side in lighter ivory, where stout pegs stood in clusters with holes between them, and a mouth whose floor is the colour of a mouth. It had been clear blue. The sergeant major's mouth sits at the tip of its snout with soft lips, no longer a square lip on the snout's underside.
- Teeth (`cage/teeth.py`): a row holds the record's number, or as many as stand `PITCH` of their widths apart; `STAGGER` is a share of the room beside a tooth; a villiform band is not drawn as teeth (`BAND`). The style (`ao_style.py` teeth) sets their size and colour, no longer their number. Shows when a species is packed again. TH1 counts them as the style draws them.
- A row has one tooth size, tallest in front (a lower jaw, thin at its tip, had stubs there and its tallest teeth at the cheeks). A record's row may say `crown: "incisor"`: small flat teeth with square ends in one even edge. The sergeant major has them (`tracer/living/damsel.json` teeth): as cones its open mouth looked like a shark's.
- Mouth lining: `creature_school.gdshader` `enclosed`: a wall also gets what falls on the one across from it. In the game at once, for every species, and no heavier (`tools/m1_weight`).
- `species_tracer/living.py`: a mouth's front is the living frame's own origin. The new outline carried the dead fish's down to the snout's underside.
- Throat (`cage/mouth.py` `throat_room`): it runs below the eyes or between them, whichever leaves it more room. A sergeant major's eyes sit so low that it had been pressed to 0.6 % of the body's length and passed through itself at 15 degrees of gape. `test_the_throat_passes_between_big_low_eyes`.
- Checks: `test_a_row_is_filled_by_its_teeth_whatever_their_size`, `test_the_mouth_ends_where_the_living_ones_do` (hanging lips planted), `test_an_incisor_is_square_ended_and_flat`, `test_a_rows_tallest_teeth_stand_in_front`, `test_school.gd` S50.

## The moon wrasse in its living shape and coat (24 Dec, fish shape thread)
- What you see: the wrasse over the lagoon's corals is a moon wrasse now: green, with rose bands over its face, a turquoise strip down its forehead, two fine red lines on every row of scales, blue-edged fins and a yellow moon in a long-tipped tail. Before, it was a plain grey-brown fish.
- `thalassoma_lunare_nemo` r2_dec24, found by the style's own rule (`CreatureMesh.styled_id`). `thalassoma_lunare` stays as the plain species. It has a near level.
- Shape read off living fish (`creatures/tracer/living/wrasse.json`), then pushed inside the maker's limit. Coat (`creatures/tracer/coats/wrasse.json`, replaces the old one) read off three photos, each for the part it shows best; measured only.
- Species tracer `coats.py`: a coat in `parts`, one photo each; fine lines whose spacing, breadth and reach are measured and which are grown along the scale rows (`rows`; traced piece by piece off a soft photo they came out like drips of paint); a mark seen only from the front by its `course`; marks that run out softly (`fade_SL`); fine marks go on under a side fin (`hide.from`). A layer's colour is a rival only where the layer may lie.
- Fish maker: a fin's front bands follow its first ray (`paint.fins lead`); `paint.ground.snout`: a pale snout under a dark brow (the sergeant major had a dark wedge in its lip). The coat grower sways a settled band's edge by a share of its own breadth (`coat/grow_rd.js`): by the broad bands' measure it broke fine lines into dots.
- A strong green, cyan or blue goes toward the purest colour a real surface has (Pointer 1980), not the screen's own lamp: a green flank came out neon lime.

## The sergeant major in its living shape and coat (24 Dec, fish shape thread)
- What you see: the striped school in the garden and the lagoon has five whole blue-black stripes that run up its back fin, a lemon yellow back, silver white between the stripes, a clear forked tail and fins with real rays. Before, its stripes broke into dots at the belly, its back was a dull brown and its fins were stiff cards.
- `abudefduf_vaigiensis_nemo` r2_dec24, found by the style's own rule (`CreatureMesh.styled_id`): schools, far groups and grey levels draw it by themselves. `abudefduf_vaigiensis` stays as the plain species.
- Shape: body, snout, mouth, fins and width measured on 7 living fish (`creatures/tracer/living/damsel.json`), then pushed a little inside the maker's limit.
- Coat: stripes, yellow and side fin spot read off a living fish (`creatures/tracer/coats/damsel.json`, photo 203408212, Don Loarie, CC BY, measured only). Bars that a reaction grew inside a window each broke up where the window ended.
- It has a near level (blinks, feeds, fins that rise and fold), as the snapper, trevally and clownfish do. Tests S37, S40, S43 to S46 and S49 and `tools/fish_lids.gd` hold it and the moon wrasse too.

## Close fish: shine, lids and belly mended (24 Dec, fish shape thread)
- What you see: the wet shine on a close fish's back fades out before the tail (it ended there in an upright line), its lower belly takes a little more of the water's blue, and a sergeant major closes its eye fully.
- The shine: `cl_sheen` lies on the body and not on the fins, and the body's skin ends on the tail fin's foot. It now runs out over the tail's stem (`cl_sheen_end`, read off the near body by `fish/creature_school_mesh.gd`). 16 more instructions of 10,430 on the near body, none on the fins. Test S46.
- The burnt patch: in the garden's full sun the shine lay on top of the coat's own light and the two together went past white, with the stripes gone in it. What a wet film throws back never reaches the skin, so the shine now takes the coat's light away by its own share, and part of it carries the coat's hue (white alone laid a grey band along a green back) (`look/creature_light.gdshaderinc`); `cl_sheen` 0.3, was 0.75: measured in the garden, whose sun is 1.4 times the lagoon's.
- The side fins: the flank shows through the web between their rays, stripes and all, as on a living fish. Up close the web was the fin's own pale colour, opaque (garden judges: "a pale card"). The eye's line through the fin is carried on to the flank and the body's coat read there (`fish/creature_school.gdshader` `fin_shows`, `fish/creature_school_mesh.gd` `flank_uniforms`); no light from behind where a flank lies behind. Every near fish. The root stays flesh and the fin clears toward its tip; what lies behind takes the web's own hue twice (mixed with its pale tone a snapper's blue stripe came out grey: judges, round 22). For a posed fish in a still, `flank_seen` gives each fin point its place on the body's map (UV2, `under_seen`). Test S49.
- **No glass bar on a flat flank.** The wet film mirrored the light overhead as cleanly as a pane: on a moon wrasse's long side one hard white bar, on the trevally's nape a white blotch. A film over scales that lean apart (`FILM_LEAN` 0.22) spreads it wide and faint through the coat's hue; only where the form turns tightly (`FILM_TURN`: lips, lids, gill edge) it stays a sharp line, and the head's smooth skin keeps a soft wet gleam. Every near fish. Near body 10,213 instructions a pixel, near fins 11,852 (budget 12,000).
- No creature's map is repeated any more: a fin's foot lies at the lower edge of its map, and seen at a slant its pixels took in the map's other edge, the coloured tips of other fins (blue slivers along a moon wrasse's green back fin, a dark one on the clownfish's belly). Near body 10,161 instructions a pixel, near fins 11,673 (budget 12,000).
- Tool `tools/fish_close.gd`: view `back`, where the back fin stands on the back.
- The lids: they took the eye's aim for the way out of its rim's plane. On a head that swells fast behind the eye the rim stands 5 % of the eye's radius off that plane, and the eye came through the shut lid. They now lie on the rim as built and rest on its highest point (`_across`). `tools/fish_lids.gd`: 0 of the shut eye shows on all four near fish (0.068 before on the sergeant major).
- The belly: of the light from below 36 % stays and the level water's blue fills in at 0.64 (60 % and 0.4), from the key frame lead's trial in the garden, seen in the lagoon too. An orange pigment keeps its share.
- Species tracer (`species_tracer/living.py` 0.3.0): a mouth moved to where living fish have it carries its lips and jaws along at the specimen's own distance. Moving them by share of the head's height made waves on a flatter living snout (lumpy lips). `species_tracer/coats.py`: a layer can run on under another, and a photo can bring its own frame.
- Fish maker: `record.style.cream`, how much of the warm white a species' pale skin takes (default 1). A silver-white species keeps its cool white.
- Tool `tools/fish_close.gd`: view `all`, the whole fish with the tips of its tail.

## The sun's net of light in deep water (24 Dec, water and light thread): built, switched OFF
- Waits for Gary's yes; `AO_NET_DEEP=1` shows it.
- What you will see: in the calm garden, the Canyons and the Coral Trees the sunlight on sand, rock and corals is a web of fine bright lines round cells of half a metre to a metre, and it travels as the waves overhead do. Before it was soft wide smudges.

## The sun's net of light in deep water (24 Dec, water and light thread; Gary's yes 15:07Z)
- What you see: in the calm garden, the Canyons and the Coral Trees the sunlight on sand, rock and corals is a web of fine bright lines round cells of half a metre to a metre, and it travels as the waves overhead do. Before it was soft wide smudges.
- Root: the net was made for the lagoon, 2.4 m deep. It read only waves under 2.56 m, in 8 cm steps, and followed one ray back, so lines could not cross. Eight metres down nine tenths of the gathering is done by longer waves: a third of the true swing was left.
- `look/caustics_deep.gdshader` folds the sea's own surface onto the floor at 5, 8 and 13 m (307,000 small triangles, one 1024 px map a frame), `caustics_deep_blur` lays the sun's width and the finest ripples over it, `caustics.gdshaderinc` reads it below 3.5 m. Only levels deeper than that draw it: the lagoon pays nothing and looks as it did. Only the screen's sun pass reads it, so no material grows. Off: `AO_NET_DEEP=0`.
- The four garden and place lights ask for "net" -.25 (two thirds of the true net); the old numbers stretched the weak one.
- Test `test_deep_net.gd` traces the sunlight ray by ray through the same sea; `--fault` (the long waves left out) must fail it, both nightly.

## The sun's shadows are as soft as the sun is wide (24 Dec, water and light thread)
- What you see: the shadow of a branch on the sand is a clean shape with a crisper edge, and far fewer lit dots stand in the shade under and on branching corals. Holds in every place, under water and above.
- Root: Godot takes a light's angle as the sun's radius, the game gave it the full width. Every still shadow was twice too soft, and the filter looked for its caster over four times the area, so thin branches were missed on some pixels. `WorldRoot.set_sun_width` is now the one place that says it; the movers' shadows already used the right half and stay as they were.
- Some dots are left where a branch shades another one: they go with the filter's next quality step, which costs time on the Mac and is not taken. Tried and left: a nearer first shadow slice (Godot then widens the edges again), other biases, a longer run-up.
- Test `test_sun_width.gd` measures a straight edge; `--fault` (the full width) must fail it, both nightly.

## The garden's last nine coral pieces (24 Dec, reef thread)
- What you see: nothing new yet, no level uses them. With them every coral the calm garden's picture draws is in the game's files.
- Four tube sponges with true hollows and soft lips (`kf_calm_tubes_1`, `_2`, `_1_001`, `kf_calm_tubesy_1`, v125). The old ones had a flat lid over every mouth and read as candles. A low mauve crust that fits the stone between them (`kf_calm_crust_rose_1_v125`, made for the picture's `stone_TB` only).
- Four older pieces that only the picture had: `kf_kit_moon_sage_1_v123`, `kf_kit_softo_2_v120_salmon`, `kf_kit_tiers_ochre_0_v124`, `kf_kit_tiers_ochre_1_v124`.
- The sponges carry a collision block for each tube; the crust, the moon coral and the soft coral carry none.
- Each with four far versions, 45 files in `garden_last_v125.tar`.

## Canyons round 6, Coral Trees round 7: worn corals, warm bark, crisp branch shade (24 Dec, open world thread)
- What you see in the Coral Trees: the giants' wood is warm coral red with gold drifts, soft polyp cells and loose families of pale open polyps (it was plum under an even white speckle). Branches throw crisp shade on pale sand. The distance is clearer. In the key frame the girl leans toward the fish and looks at them.
- What you see in the Canyons: no strip of light across the ray's wing (God rays 1.2.0, "glow_beams" 1.75), warmer rock in the shade, open water behind the girl's shoes.
- Both: rose and violet fans are plum now, no longer neon (`picture_corals.py` TINT takes the blue out of their paint, baked by `coral_trees_bake.gd`). The giant ray's belly is cooler, its marks fainter, its wing tips blue instead of black (giant_v6_dec24). New for a level's rock: "ledges": "hue", how far its own colours stand apart (1 = as painted, the Canyons 1.3).
- Both: the picture's most repeated corals (staghorn, thickets; some 1,200 of them) take turns among three worn colonies each (`tools/blockout/picture_corals.py` WORN), so no two neighbours are alike.
- New level water key "slope": the slope of the waves overhead that widens the sun's disc, so how soft a branch's shade has grown when it lies on the sand (left out = the lagoon's .09, as before; the sheltered forest .05).
- `coral_trees_bake.gd` takes `life_only`: packs only the small corals.
- Bark weight on the M1 (compiler count): 15,527 instructions (was 15,483), rock 10,891. Not timed on the Mac.

## God rays 1.2.0: a shade's edge in the rays softens with distance (24 Dec, god rays thread)
- What you see: between high rock walls the sun's beams no longer look like strips pasted on. The lagoon and the gardens look as before.
- A rock's or an animal's shade in the rays was one texel sharp at any distance. It now widens by the two things that spread the sun under water: the drawn sea's own slopes, and the few degrees by which the water scatters light (the same spread as the shade on the sand, MoverShade). `look/god_rays.gdshaderinc` god_rock_cut, global `god_soft`.
- New level water key "glow_beams": how much of the level's "glow" its beams take, on the scale of "glow" (left out = all of it, as before). The Canyons' glow of 6 also made beams six times as strong beside dark rock. The Canyons' own value is the map thread's to set.
- Speed: `look/god_shade_cells.glsl`, 64 x 64 cells for each shade picture, tells most of the water that it is lit or dark in one read: 2 reads a step in open water instead of 4, the same picture. Not timed on the Mac yet.
- Tests: test_god_rays G7 (the edge widens as the sea spreads the sun), G8 (a soft edge glides past the eye without jumps).
- Before and after: `plans/look/god_rays_dec24/canyons_strip.jpg`.

## Canyons round 5, Coral Trees round 6: key frames, the light and the rock (24 Dec, open world thread)
- What you see in the Coral Trees: no more smooth sand cliffs (one stood behind the gate as a "blue glass spire"). All 36 steep steps of the ground are layered rock now, with the sand lying at its foot as loose sand can. The wood is a deeper crimson, its small polyps closed in some families and open and pale in others. The sun stands to the gate's right, where rays through all 85 trees say that it reaches her and still draws shadows on the sand.
- What you see in the Canyons: the sun stands where it reaches the girl and the left wall, the water overhead is softer, the giant ray's belly darkens to its wing tips.
- `tools/blockout/forest_cliffs.py` (new): finds the cliffs of a level's ground, lays `ledge_rock` pieces on them, cuts the sand back to its rest slope, and moves the corals that stood there to the rock. `blockout_level.gd`: ledges may take their stone from another level ("stone").
- `sky_share.gd`: under a big coral tree or between canyon walls the open water lost its haze and went dark after a second, as in a cave. In a place with its own light grid only a real roof counts now.
- `place_light.py`: very bright cells ran over what the light file's half numbers hold and turned the whole picture black; held at 65,000.
- `place_keyframe.gd`: the stand-in girl and fish no longer lie in their own shade. They had never stood in the sun.
- `giants.py`: ray belly without streaks, gills with a lit edge.
- Supersedes: canyons_r4, coral_trees_r3 of the store (kept).

## The garden's brain coral in lilac (24 Dec, hero corals thread)
- What you see: the brain coral beside the girl is lilac. In salmon it melted into her orange suit; lilac sets the yellow off.
- `hero_brain.py`: the colour "lilac", with ridges deeper than the lead's trial, because the garden's sun pales them. Three colonies `kf_brain_a*_lilac_v223` with four far shapes each (`lilac_brains_v223.tar`). The garden's list takes one up; nothing in the lagoon names them.

## Pink corals with a trunk beside the girl (24 Dec, hero corals thread)
- What you see: the pink corals at the girl's side have a trunk that forks, round fingers and warm pale tips, in place of lumpy bushes that the blind judges called "melted angular lumps". The salmon brain coral is half a step more orange and its grooves darker, so it stands apart from its pink neighbours.
- `hero_staghorn.py`: a colour named "blush" for pink corals in blue shade (its pale tips hold half as much blue as red, so they stay pink there). Five thickets `kf_thicket_f0..f4_rose_v222`, three brain corals `kf_brain_a*_salmon_v222`, each with four far shapes (`rose_thickets_v222.tar`). The garden's list takes them up; nothing in the lagoon names them.

## Stored waterline pictures follow the picked smoothing (24 Dec, clean picture thread)
- What you see: nothing in the game. The nightly check compared FSR 2 frames with pictures stored under FSR 1 and TAA, so it was red.
- The six waterline references (LC1) are now drawn with FSR 2 and SMAA (`plans/look_refs/fsr2_628/`). Supersedes `view_from_air/` and `calm_reef_586/` for these views. The school from above is not renewed: it differs too, but by the fish, not the smoothing.

## A worn brain coral for the garden (24 Dec, hero corals thread)
- What you see: at the girl's lower right, where a dome of round heads looked like a pile of balls, stands one clear round brain coral in warm salmon, with broad winding ridges and soft rose grooves. It is scraped here and there, and has a dead patch low on its side.
- `hero_brain.py` (new): the ridges grow by the recipe of the lagoon's green dome (`coral_kit.meander`), on a body that grew more on its light side. With few wide ridges over a bare smooth skirt it read as folded flesh through the garden's lens: now about seven ridges cross it and they run down to its foot. Red grooves read as a real brain: they are only a step darker than the ridges.
- `hero_export.py` and `hero_far.py` know the kind (`brain_a.1_salmon`); its simpler shapes take over later than a dome's, because its ridges are thinner.
- Three colonies v221 with four far shapes each (`brain_corals_v221.tar`). The garden's list takes one up; nothing in the lagoon names them.

## The key frame's fish: fins lit from the right side (24 Dec, garden lead)
- What you see: in the garden picture the snapper's tail grows out of its body without a line across the joint, and its fins take the sun as thin, rounded things.
- Cause: `keyframe_fish.py` bends the game's fish into the picture's poses. It gave a fin's thickness the square of the fin's stretch, so every fin's surface directions stood about 30 degrees off its faces (2 to 4 now), while the body's were right. Only the key frame had it, never the fish in the game.
- The tool now measures this for every fin and stops when one is off.

## Crisper ripples and a few shells on the calm garden's sand (24 Dec, floor thread)
- What you see: close to the camera the sand carries small, crisp ripples that the low sun draws, and a few pale shells and worn coral stubs lie at its rims. The middle stays calm.
- `garden_sand.py --small` (a third train of ripples before the eye), `ripples.py` `crisp` (how narrow the crests are), new tool `garden_shells.py` (the Debris Maker's own pieces, where water would leave them).

## Pink bushes stay pink in the shade; dead patches lie low (24 Dec, hero corals thread)
- What you see: the pale tips of the garden's pink bushes, plates and branching corals no longer turn violet in the girl's shade. A dead patch on a big dome lies low on one side with a clear edge, never across its crown.
- Cause: light in the shade comes from the blue water overhead, and the palest pink held two thirds as much blue as red, so it answered in violet. `close_far.py` has a third number, `warm`: how much blue the pale ends lose (0.33 for the pink bushes; at 0.40 they turned salmon in the sun).
- 21 worn corals v220 (13 big, 8 bushes; `worn_corals_v220.tar`). The garden's list takes them up; nothing in the lagoon names them.

## Settings that stand still are numbers in the programs (24 Dec, 60 fps thread)
- What you see: nothing new, the pictures are the same dot for dot. The haze's program is 29 % lighter, that of the water overhead 54 %, the sea from above 50 %, rock 9 %, corals 6 % (`tools/m1_weight`). These fill most of the picture under water; on the Mac we expect 2 to 3 ms of the key view's 37, still to be timed.
- Cause: 38 settings of the look that are set once, at the start or by a level (the style, the depth of the lagoon, how soft the ripples are, whether the wind breaks waves), were read as uniforms by every program. The graphics chip's compiler could not know that a setting is off, so all that it switches off was in the program too.
- Now they stand together in `look/shader_numbers.gdshaderinc`, and `adapters/godot/shader_numbers.gd` writes them in as numbers before the programs are built. WorldRoot sets them with `ShaderNumbers.put`; a level with other settings builds its programs with those. A setting that moves in frame after frame goes back to being a uniform by itself. The whitecaps stand in `look/shader_numbers_sea.gdshaderinc`: when the wind passes 4.23 m/s only the sea's two programs are built anew. Tools and tests keep uniforms, so that they can turn them; `tools/perf_runner` times the game as it is played. `AO_SHADER_NUMBERS=0` = as before.
- New setting? If a level sets it once, declare it in that file and set it with `ShaderNumbers.put`. If it follows the eye, the hour or the weather, it stays a uniform.
- Tests: `test_shader_numbers.gd` (new, in the nightly run, planted fault), `test_true_mirror.gd`, `test_sea_shafts.gd`, `test_god_rays.gd`, `test_reef_light_world.gd`, `test_ground_split.gd`, `test_foam_life.gd`, `test_clear_sky_surface.gd`, the approved waterline pictures. `tools/m1_weight/weigh.sh` weighs with the numbers in.
- `tools/perf_runner/program_bench.gd` 0.2.0 has the questions of the next Mac run: "numbers as uniforms", "fsr1 and taa" (the enlarger until 24 Dec), "old light"; `fixed_values` and its file are gone, the game does that itself now.

## Bright sky through the waves pales toward white (24 Dec, water and light thread)
- What you see: looking up in the garden, the patches of sky between the waves were one flat neon turquoise with a hard edge. Now they pale from turquoise at the edge to a light aqua in the middle, and the place under the sun is the brightest. Yellow fish and suits keep their colour.
- Root: the garden's film (`look/agx_post.glsl` `look_film`) puts its contrast after its shoulder, so light over about .67 went past full and was cut off layer by layer. Now each layer fills softly from .9 on, and what two full layers can't hold goes into the third.
- Holds for every level with the garden's film (garden, canyons, coral trees). The lagoon uses Godot's film and does not change.
- Test `test_look_film.gd` F5; `--fault-cut` (the old cut) must fail it, both nightly.

## The key frame's fish: every fin rooted and lit as in the game (24 Dec, key frame lead)
- What you see: in the garden picture the new snapper lifts its head to her and opens its breast fin, and no pale step shows where its fins meet the body.
- Cause: `tools/keyframe_fish.py` dropped the fins' vertex colour (where a fin is flesh), and `tools/keyframe_stage.gd` never paired fins and body, so a fin's foot was lit as a thin web beside a shaded belly. The game's schools were right all along.
- `keyframe_fish.py`: a midline fin keeps its root on the new body; a paired fin rides on the body's bend and turns about its own root, so a longer fin of a new shape no longer flies off (the belly fins stood 20 % of the body's length away). New: `OPEN,DOWN` = how far the breast fins are held out and paddle.

## Snapper, trevally and clownfish in their living shapes (24 Dec, fish shape thread)
- What you see: the three fish have the body, head, eyes and fins of living adults instead of one museum fish each. The snapper is deeper with a proper belly fin, the trevally has its steep forehead and high shoulder, the clownfish its round face and a straight, slightly frowning mouth. All three were held beside living fish from the side and head-on. Gary, 24 Dec: "Yes, all three".
- Measured on 18 living fish (`creatures/tracer/living/*.json`), then each fish's own character pushed a little, never past the maker's limit (body 6 %, width 8 %, eye 10 %, fins 15 %; `creature_maker/shape.py`).
- Snapper r13_dec24, trevally r14_dec24, clownfish r11_dec24. The clownfish also has the faces thread's living mouth, the snapper its sharper front teeth.

## A close fish is round: shade below, a wet shine above (24 Dec, fish shape thread)
- What you see: up close a fish is round. A broad soft shine lies on its shoulder, its pale belly turns into a light shade, the breast fin throws its own shadow on the side, and the colour deepens a little toward the outline. Fish in a school look as before.
- Cause: the garden's judges said three rounds running that the snapper looks "cut out, because it is lit evenly". The light from below on a fish was the whole light of the open sunlit sand, and it fell on the palest skin a fish has: the belly stood as bright as the sunlit side. Wrapping the sun round the fish as on the girl's suit was tried first and made it flatter: in the garden the sun stands behind the viewer.
- `under_shade` (`fish/creature_school.gdshader`): 60 % of the sand's light stays under a body and the sea's own blue from the side fills in at 0.4. Pale skin takes that whole, a pigment 30 % of it: an orange clownfish's chin went brown. The lining of the mouth and the skin on a fin's foot have it too. A first round at 30 % read as dirt on the jaw.
- `cl_sheen` (`look/creature_light.gdshaderinc`): the wet film's soft light of the sun, on the skin's smooth form, not on its scales and not on the fins (each ray's own muscle in a fin's foot took it as a bright bead). The near skin's glints were narrow only, so the shoulder had no shine. A first round, half as wide again, washed an orange back pale under the lagoon's high sun. `cl_shadow` is 1 on a near fish: a fin's shadow falls whole.
- `skin_deep`: the colour deepens where the skin turns away from the eye, because the pigment lies over pale flesh. On 11 photos of living snappers the edge of the back is 8 to 21 L* darker than the skin a little further in.
- All of it is for the nearest fish and fades out on a small one (`cl_small`). On the M1 Pro the near body and near fins weigh 9,054 and 10,435 instructions a pixel, 8,842 and 10,257 before (limit 12,000).
- Fish maker (`creatures/maker/creature_maker/fins.py`): a clear rim on a fin is as clear as measured. The web's film thinned it a second time, under the level where the game cuts a fin away: small blue holes along the clownfish's white rim. Seen once a fish is packed again. Test: `test_fin_light.py`.
- Fish maker (`creatures/maker/creature_maker/maps.py` `skin_climb`): the body's skin runs up a fin's rays in streaks and the fin's colour comes down between them, as on a living bluefin trevally. Before, the turn stood at one height all along the root and a yellow side fin began in one drawn arc. Test: `test_fin_bases.py`.
- Repaired: the key frame stage (`tools/keyframe_stage.gd`) drew a fish's eye without its clear dome since the eye's new shape (it read a key new exports no longer carry). It now uses the game's own `dome_uniforms`. `FISH_LOOK=<file>` lays values over its fish between two pictures.
- Tests: `test_school.gd` S37, S43, S45, S46 (S46 holds a fin's foot to the body's light).

## Big corals after blind round 18: round heads, closed far bushes, softer tips (24 Dec, hero corals thread)
- What you see: the big domes are round swellings with soft valleys, no longer cut like a stone; a dead patch has a rim and depth; pores stay soft when small. Far off, worn bushes read as one soft shape instead of loose crumbs, and pale tips stand out less. The garden's list takes them up; nothing in the lagoon names them yet.
- `hero_dome.py` 0.2.0: a head's height comes from its own middle, not from the way to its neighbour's border. `close_far.py` (new): from about 12 m on the gaps in a worn bush close (v219; closed from 5 m on, small bushes near the eye melted into one sheet). `hero_far.py`: a worn plate keeps its near shape to 6 m. `hero_staghorn.py`: tips a third closer to the living colour.
- `hero_table.py` can live too (`a.1`): broken and nipped before anything grows on it. `coral_wear.for_grower`: worn pieces for the reef grower, with a holdfast of old stone below alpha .09.
- `look/coral_macro.gdshaderinc` 0.3.0: a pore's lip and hollow never get narrower than a pixel, only shallower; seen aslant it counts as narrower (10,028 instructions, 10,014 before).

## The lagoon's corals in big calm areas of colour (24 Dec, reef thread)
- Before, every small family had its own colour, so the reef read as a bouquet. Now the rock is first parted into areas of 2 to 3 m, and each is owned by one colour, one carpet kind for its tops and one for its walls. Inside an area nearly all corals wear one shade. A few guests and rare accents stay (Gary's yes of 23 Dec to the redrawn garden; STYLE.md, BIG CALM SHAPES).
- Grower (`tools/reef/garden_reef.py`): options `area`, `marks`, `accent`. A big hand-placed coral founds the area it stands in, in its own colour; 16 more are drawn by hand on the main head, the wall left of it and the arch, each as wide as it says, with its own carpet (`r`, `top`, `wall`, `size`, `close`, `plant`, `rest`). The teal thicket on top and the pink soft corals under the ledge are the old reef's own (`lagoon_stay.json`) (`tools/reef/lagoon_areas.json`). Shade tables wear their area's colour. A coral that leans on a slope is measured to its real top, so none reaches the surface.
- The stone a swimmer sees first closes up first, and a coral stands in a group of at least 0.35 m2 or not at all: small single ones on bare stone read as litter. Colour within 1 m of a coral that is its own: 0.73, was 0.38 (aim: about 0.75). New check `tools/reef/area_check.py`. 6,000 corals (were 10,408), near ones larger; triangles handed over in the key view 964,125 (were 852,234), drawn 368,220 (were 347,889).
- Pink tones `rose` and `wine` have softer dark ends (rose #c27a88, was #b04478): the crimson undersides of the pink tables were the loudest colour in the picture (key frame lead).
- Kit: slim tube sponges that spread apart (`pipes` in `coral_kit.py`), for the garden.
- Rock, sand and big corals are unchanged, but for the softer rose table (`kf_table_b_softrose_v215`, PR 589). Store: `cells_lagoon_v8_v122`, `lib_garden8_more.tar` (meshes the old reef did not use).
- Look references: the three low waterline views renewed; only the reefs on the horizon changed in them. The other four views still pass against the old ones.

## Canyons and Coral Trees, nearer to their key frames (24 Dec, open world thread)
- What you see: the canyon has the locked picture's own rock and corals, blue-violet shade, clear bright water and a pale ray with light moving through its wings. The giant coral trees have deep ridges and living skin.
- The new coral forest replaces the old pink trees (Gary's yes of 24 Dec); the old trees' files stay in the store. Neither place is finished: blind judges still prefer the Blender canyon (7.7 to 6.4).

## A fish's mood shows at the corners of its mouth (24 Dec, fish faces thread)
- What you see, close by: a content or curious fish lifts the corners of its mouth a little, a warning or giving in draws them down, a calm fish keeps its own mouth. A wide open mouth hardly shows it. Every fish with a jaw that moves has it, with no new models.
- `fish/acting.gd` channel CORNER; `creature_school_mesh.mouth_weights` bakes each point's share by where it lies, so both lips, gum and teeth go as one (on the corner bone's own weights a mouth drawn down gaped at its ends). `MOUTH_MOOD` 0.18 of the mouth's length. The skin round the eye stays with the eye (`EYE_KEEPS`). The number rides on the lamp row's fish number.
- Canine teeth narrow from the gum on (`cage/teeth.py` FANG): a snapper's front pairs were four flat pegs. Shows once a species is packed again.
- Checks: `test_school.gd` S48 (planted: the corner bone's weights part the lips by 0.8 of the way), `test_a_fang_tapers_from_the_gum`. Weight on an M1 Pro (`tools/m1_weight`): a near fish's points 5,360 instructions, 5,300 before; its pixels unchanged.

## Corals answer light by what they are made of (24 Dec, hero corals thread)
- What you see: soft corals let light creep through and wear a shining film, the sun glows through sea fans, stony corals keep a crisp edge. Gary, on the before and after: "Yes, use it".
- `look/coral_skin.gdshaderinc` has the four kinds (stone, flesh, fan, sponge); `world_dress/coral_skin.gd` gives a piece its kind by name. `AO_CORAL_SKIN=0` = as before.
- `seabed_surface.gdshader` reads the screen's shade once a pixel, not four times. Weight on an M1 Pro (`tools/m1_weight`): 9,788 instructions, 9,435 before.
- New tools for corals that lived, `tools/reef/kit/`: `coral_wear.py` (storm, bites, dead patches, healing), `split_lives.py` (no coral beside its twin), `hero_dome.py`. A shape word with a number, `f.2`, is another colony of kind f with its own life.

## The calm garden stands on a mound (24 Dec, floor thread)
- What you see: swimming round the reef, the sand slides away into the blue on every side. Before, a flat shelf on the left ended in a straight pale line at eye level. The main view is unchanged.
- `tools/floor/garden_ledge.py` `sides`: sand is level under the reef and just round it, then falls. `garden_sand.py` `rings`: cells widen outwards from the lane, 172,604 triangles instead of 324,696.

## The sea floor's map: its heaviest frame parted in two (24 Dec, 60 fps thread)
- What you see: nothing. When the swimmer has gone 12 m the map of the floor's light is drawn anew over some twenty frames. One of them drew two full pictures of the reef at once, one of its light and one of its heights: 2.8 million triangles, more than the whole view the swimmer sees. They are now drawn in two frames, one after the other, so the map shows one frame later (`adapters/godot/sea_floor_map.gd`, step `tops`).
- Not measured on the Mac: in the third run's swim these frames did not stand out of the noise.
- Tests: `test_reef_light_world`, `test_true_mirror`, `test_place_light`.
- The speed bench (`tools/perf_runner/program_bench.gd`) can also time FSR 2 with edge smoothing in the standing game, with and without its pass for moving light (PR 606).

## Lighter painting: the sand round the reef, the sun, the mirror's cut, the seagrass, the corals, the water (24 Dec, 60 fps thread)
- What you see: nothing; the pictures are the same. It is for speed. What it saves on the Mac is not measured yet.
- Sand. Found in the fourth Mac run: 51 of the lagoon's 144 pieces of sand, all of them round the reef where the swimmer is, were drawn with the whole ground program (rock, turf, crust, rubble) because of a few steep spots, one corner in 500. Such a piece is now parted: the steep triangles are a surface of their own and keep the whole program, the rest is drawn as plain sand (`adapters/godot/ground_split.gd`). The corners are the very same at every level of detail, so nothing opens between the two. All 144 pieces are plain sand now; 576 triangles of 1.47 million need the whole program.
- Sun. Every lit material carried the full maths of the light net and of the movers' shade beside the picture that is read once a pixel, for the rare pixel that finds no match there. That copy is out (`look/sun_own.gdshaderinc`, text put in only while the once-a-pixel pass is off): such a pixel now gets the plain net without the lens of the waves, and no mover's shade.
- The mirror's cut. The camera that draws what the water's underside mirrors must not draw what stands above the water. Every pixel of every material asked for that and was thrown away (`discard`), which keeps a tile GPU from skipping hidden pixels: 1 to 2 ms on the Mac. Now `PORT_VIEW` (`look/port_view.gdshaderinc`) lays what rises out of the water flat on the level, for that camera alone.
- Seagrass, soft corals and sea fans. How far the current has carried a plant is a sum of 28 waves, and every corner of every leaf added them up for itself, three times a frame. The sum is now worked out once a frame, for places a metre apart (`look/water_sway_table.gdshader`, `adapters/godot/water_sway_table.gd`), and read from there: a leaf is at most 1 mm from where it was. A leaf that is left out at its distance costs nothing more.
- Corals. A coral carried the parts of a sea fan's skin (its glow, its see-through sheet, its cut edge). Each now gets the smallest program that does its work, as the fish do (`adapters/godot/program_fit.gd`; the switches are named in the `//! fit:` line of `look/seabed_surface.gdshader`: change one later with `ProgramFit.set_value`).
- The water's veil and the sea from below. The switches that take a part out to see what it costs were asked at every pixel, so each part and its other way stayed in the game's program. They are now written into the program before it is built (`look/water_checks.gdshaderinc`, `adapters/godot/water_checks.gd`; `AO_SEA_PROF`, `AO_GOD_HALF=0` and the bench's sea switches work as before). The bench's switch `water_small` asked if that helps; it is gone.
- Pictures that are read for their depths alone (the shade map of what moves, each frame; the light shafts' and the floor map's looks, when the swimmer has gone some way) were painted in full, every fish with its whole material, and the paint was thrown away. They are not painted any more (`adapters/godot/depth_only_effect.gd`, one line for a camera; the depths are the same to the last bit, `tests/test_depth_only.gd`).
- Weight on an M1 Pro (`tools/m1_weight`), instructions a pixel: rock 10,700 to 8,300, coral 11,800 to 9,200, near sand 20,100 to 17,100, far sand 13,700 to 10,300, the sea from below 22,700 to 19,900, the water's veil 10,300 to 9,000. A corner of a leaf: about 2,650 to 1,800; a corner of a coral 1,980 to 1,220.
- Tests: `test_ground_split.gd` GS6 and GS3 (planted fault `mound`), `test_sun_screen.gd` N1 to N7, `test_sway_table.gd` (new, planted fault `late`), `test_plant_sway.gd` W6 and W7, `test_program_fit.gd` PF6, `test_sea_shafts.gd`, `test_depth_only.gd` (new, planted fault).

## The living fish's shape, then pushed (24 Dec, fish shape thread)
- Cause of the stiff look: every record's outline, eyes and fins were read off ONE dead museum fish. Eighteen living snappers, trevallies and clownfish, measured on photos, agree with each other and not with those: our snapper's back lay 2 to 5 % of its length too low, its belly fins were half as long as real, the trevally's tail spanned three quarters of a real one, all three had eyes a quarter to a third too small and in the wrong place.
- Tracer (`species_tracer/living.py`, `tracer/living/<species>.json`): the shape of several living adults goes over the specimen's; everything else in the head rides along. Supersedes the outline, eye and fin edges write.py reads for these species.
- Maker (`shape.py`, `record.style.shape`): one push for every species, long smooth gains along the body and longer fins, no species names in code. Gary picked "B: living, then pushed" from three black shapes a fish.
- A push has a limit (`shape.LIMIT`): bodies 6 % (8 % across), eyes 10 %, fins 15 %, about what living adults of one species differ among themselves. Further is refused, for every species. Gary, on the first pushed clownfish: "pushed too far, and it has lost its iconic clownfish face and look. Fish should not be pushed to a point that they look like an entirely different species".
- The style's own bigger eye counts toward that limit (`ao_style.record_style`: `push`). It came on top, so the trevally's eye stood 21 % over a living one's. Gary, on the bulging eyes: "looks to bulging ? Have you checked against real fish, also from the front view".
- A coat's bands are traced on the living too (`living.py`: `bands`). The clownfish's came off the museum fish: the one behind its face was half as wide as on living ones and sat on the eye.
- Heads are measured from above and head-on too (`living.py`: `above`, `round`; Gary: "Make sure fish also look good from front view"). The clownfish's narrow dead snout under a roofed brow made a ridge down the middle of its face; a living one's nose and brow are broad and flat. The snapper's head was a tenth too wide: its photo from above had been scaled by the museum fish's eye.
- Where the eyes face is read off living fish too (`living.py`: `eye.fwd`, into `skeleton.eye.aim`): a clownfish's look 26 degrees toward its nose, ours looked out sideways and vanished at the edge of a face seen from the front.
- Nostrils and pupils are read off living fish too (`living.py`: `nostrils`, `eye.pupil`): a trevally met you with four holes high on its forehead; on a living one they lie beside the eye, a little below its middle.
- A face need not wear the back's dark tone (`maps.face_height`, `paint.ground.face`, 1 = as before): the clownfish met you with a dark red nose; a living one's brow is the bright orange of its flank.
- The close-up camera's lens (`engine/godot/tools/fish_close.gd`): the game's camera rig set its 74 degrees again every tick, so every close-up until now was a wide-angle one and faces swelled. New views meet, greet, turn, whole: head-on, head-on from a little above (as most photographs of a living face), three-quarters and side, 2.4 lengths off.
- Scales are counted from the gill cover to the tail (`scales.grow.lateral_series`), not by the pores of a lateral line that stops half way: the clownfish wore scales up to twice too large. `scales.show` says how plainly a species' scales read (a clownfish's hardly do).
- What stands on a fish goes with its new shape, each found on these three: the notch in a snapper's cheek bone (`reseat`: `at`), fins nobody measured alive (`shape.ride`), a clownfish's white band up a taller back fin (`shape.carry_marks`), and a snout stays as round from above as it is tall in front (`living.body`: an edge starts at the lips' height, a point there became a beak).
- The mouth's loops go round a big eye on a curve (`cage/mouth.py`: `RING_TURN`). Only the columns that graze the eye were pulled forward; with its living eye the snapper's next column stood 3.5 % of its length behind, and the skin over the nose was creased. A small crease was in the game's snapper too.
- A row where the skin bows (`cage/spans.py`): the snapper's bigger eye took the columns over its gill's lower leg, one cell spanned the whole lower cheek a hundredth of the fish's length under the skin, and the shade bake painted a grey patch there. A cell's edge now cuts at most half a hundredth under the skin; the row also lands on the napes of deep fish (sergeant major, moorish idol), trevally, clownfish and grouper need none.
- A round fin lobe keeps what leans over its last ray (`fins.margin`: `LOBE_BACK`, `LOBE_HIGH`), and only a fin held by spines gets the saw's edge between them (`fins.spiny`). A clownfish's anal fin had ended in a straight cut with a slit at its tip, in the game too; a snapper's had a nick there.
- Living shapes too for the sergeant major (belly a twentieth of its length too deep) and the peacock grouper (eye too far forward).
- Builds are faster: `OPENBLAS_NUM_THREADS=1` (`creature_maker/__init__.py`). Split over threads, the thousands of tiny solves of the skin's chart fought each other: a minute and more instead of 0.2 s beside another build.
- `reseat.py` moved from the tracer to the maker (both use it) and learned that a bigger or moved eye pushes the cheek bones and nostrils along.
- Made against drawn (`engine/godot/tools/made_vs_drawn/booth.gd`): a fish is photographed at rest and with its own channels. The booth's copy lost the format of a fin's hinges and wore the pose of the school's first fish, so the trevally with its folding fins was reported as leaning.
- SIL1 and SIL2 hold such a record against its own living, pushed shape, no longer against the specimen's (`shape.reference`).
- Tests: `maker/tests/test_shape_push.py` (a planted swelling is caught, a push out of the species is refused), `tracer/tests/test_living.py`.

## The reef reads the water's soft light from the same small table as the fish (24 Dec, 60 fps thread)
- What you see: nothing; the pictures are the same. It is for speed. What it saves on the Mac is not measured yet.
- Sand, rock, coral, grass, soft life, the girl and the sea seen from below each worked out the water's light at their own depth for every pixel, from the same few numbers of the day. Now they read it from the table that is drawn once a frame (`adapters/godot/water_light_table.gd`, five blocks since today: down, up, bounce from the sand, the share of the sun, the fill's ratio).
- A material asks `look/water_fill_read.gdshaderinc` (`w_fill_at`, `w_ratio_at`, `w_sun_at`, `w_bounce_at`), not `w_fill` and `w_fill_ratio` of `look/water_physics.gdshaderinc`: those stay the maths the table is drawn from, and what the tests hold it against.
- Weight on an M1 Pro (`tools/m1_weight`), instructions a pixel: rock 11,900 to 10,700, soft life 10,900 to 9,200, a coral's body 8,500 to 7,500, ribbon grass 8,700 to 7,600, the girl's suit 9,900 to 8,000.
- The water's mirror gets its sun once a pixel as well (`SeaMirror.share_sun`, `SunScreenEffect` 0.3.0): its picture is drawn first and borrows a corner of the eye's texture. Until now everything in the mirror worked the light net and the movers' shade out by itself. `AO_MIRROR_SUN_ONCE=0` = as before. Test: `test_sun_screen.gd` N7.
- The table is drawn before everything else in the same frame (it hangs under the root's viewport): a light that changes is never read a frame late.
- Test: `test_water_light_table.gd` W6 to W10, against the full maths by day, at a low sun and by night (0.1 L* apart at most on average).

## Sun ripples in the calm garden (24 Dec, floor thread)
- After the first blind round ("nearly featureless"): a finer train of built ripples over the long waves (`garden_sand.py --fine`), slanted so that the sun lights one side.
- The garden's ground runs on for 120 m each way and ends at the lane's level, so a swimmer past the ledge sees no straight edge; the key frame stage leaves its flat sheet out under a ground that wide.

## Seen from above the water, the sand has its own light again (24 Dec, 60 fps thread)
- What you see: from the surface, the light ribbons on the sand are the right ones, and the deep blue patches between the seagrass beds are gone. Found by the water and light thread against the approved waterline picture.
- Root: from the air, things under water are drawn where the bent light shows them (`sea_seen`, 22 Dec). The pass that works the sun out once a pixel (`look/sun_screen.glsl`, 23 Dec) took them to lie where they are drawn, and gave the sand the light of another place. It now finds the true place again (`sea_true` in `look/port_view.gdshaderinc`), so the view from the surface also saves the work, which it hardly did before.
- The pass is off while a tank has a window (`WaterVolume.ports`): there the pane bends things its own way.
- The approved-look check draws the waterline views on the game's own step again (`ViewSmoother` off under `AO_LC`): the smoother camera (PR 538) shows them a step later, and every edge stood a pixel aside. Low view against the approved picture now: 0.6 of 255.
- Test: `test_sun_screen.gd` N6, from 5 cm to 3 m over the water, planted fault `straight`.

## Key frame stage: her lamp and paint can be tried live (24 Dec, key frame lead)
- Two blind judges found her face flat in the calm garden. The lamp in her visor (set for an older, darker garden) lit the shade under her fringe, and the stage could not turn it down: `lamp.txt` was read again only for a girl dressed by her maker's own hook. Now for every girl.
- New: `look.txt` beside `girl.bin`, a line = one setting of one kind of her materials ("hair skin_shine 1.0", "skin tone 0.91 0.82 0.80"), read for every picture.

## Key frame stage: far levels go by the camera that looks (24 Dec, key frame lead)
- What was wrong: corals chose their far form once, from the picture's own place. A swimmer's picture taken 14 m away showed the corals right before it in the form meant for 14 m, with flat facets and pointed ends. The key view was never touched, but every swimming view made with this stage looked worse than the game.
- Now each camera gets the levels the game would give it (`_look_from` in `tools/keyframe_stage.gd`), shadows and soft corals included.
- Checked in the calm garden: key view the same (0.004 of 255 apart on average, no pixel over 30), 7.6 M triangles. The view back from 14 m: 1,472 of 2,511 things at another level, round branch ends, 7.1 M triangles where the wrong levels gave 3.6 M.

## A fish's eye bulges and is wet, and its face moves as one (24 Dec, faces thread)
- Gary: "Eyes. Can they be a lot better, with a bulbous mucus layer that I often see in fish"; on the brows "over the top. Make the entire face coherent and tasteful"; "have animation in mind also".
- Maker (`cage/eye.py` `cap`, `dome_mesh`; style knobs `eye.dome`, `iris_share`): the close eye is a piece of a ball standing 0.52 eye radii out of its socket (0.24 before, a low lens), and the iris ends a little inside the rim. Past it only the clear layer stands. Every species with style A's eye gets it at its next export; check EY9 holds the height to 0.40 to 0.75.
- Game (`creature_school.gdshader`): through the clear edge one sees the socket's skin, and at the bulge's side the water behind; a bright line where the slime meets the skin. The highlight slides down under a lowered lid instead of vanishing.
- A record says how bright its own iris is (`paint.eye.look.bright`, `ring`): every fish had the same pale ring at the pupil, and a clownfish with it stopped reading as one.
- Brows at most 0.6 of what they could do, thinner lids with a matt skin, laid on the rim's own oval (`lid_oval`).
- Face timing (`acting.gd` `FACE`): the eye leads, then lid, brow, jaw, throat and gill cover, each with its own wait and pace; a feeling fades instead of being switched off. A lid rides on its eye, a gaping mouth draws it back, a big glance may bring a blink.
- Checks: EY9 with planted low and lifted domes, S47 (order and time of the face's parts, limits of the brow; planted: all at once), `tools/fish_lids.gd` passes on the taller eye.
- The three packed fish keep the low dome until the fish shapes thread packs them with their new shapes.

## The world's materials carry only what they use (24 Dec, 60 fps thread)
- What you see: nothing; the pictures are the same (key view: 0.2 of 255 apart on average). It is for speed. What it saves on the Mac is not measured yet.
- New tool `engine/godot/tools/m1_weight` (README there): what a material weighs on Gary's M1 Pro, asked in the cloud in about 15 seconds. It is Mesa's free driver for Apple's chip without the chip.
- It showed three wastes. (1) Every coral, rock, sheet of sand and fish carried the light net's checking tool, about 35,000 instructions the game never runs: out of the programs, back only when a check asks (`CausticsMap.per_pixel`, `AO_CAUS=pixel`). Coral 48,500 to 12,400 instructions, sand 117,000 to 40,500.
- (2) A near fish worked out the water's light seven times a pixel, 40,000 instructions: now once a frame into a small table all creatures read (`adapters/godot/water_light_table.gd`, `look/water_light_*`). Same maths, checked against each other by day, at a low sun and by night.
- (3) Every fish carried the parts of all fish (silver, slime, glow, eye, membranes): each material now gets a program with its own parts (`look/program_fit.gd`; the shader names its switches in lines that begin with `//! fit:`). A near fish went from 54,800 to about 10,000 instructions. A new switch in `creature_school.gdshader` must be named there. A named switch is changed later with `ProgramFit.set_value`, not with `set_shader_parameter`. `AO_FIT=0` = whole programs.
- In a place with its own light (the First Cave) a creature asks the light grid once at its corners (`place_sides` in `look/reef_light.gdshaderinc`, `CREATURE_PLACE` in `look/creature_light.gdshaderinc`), not nine times a pixel: that had doubled a near fish's program again.
- `tools/perf_runner/program_bench.gd` and the Mac session's step `programs`: with the game standing still, where each material's time goes. `tools/clean_film.sh` films its swim again (it read the Mac session's list of steps as its number of steps).
- Tests: `test_water_light_table.gd` (rendered) and `test_program_fit.gd`, both in the nightly run, each with a planted fault.

## The calm garden's light (24 Dec, key frame lead)
- For the approved garden picture (garden_big_shapes.jpg, 9 m deep): `engine/godot/world_dress/light/calm_garden.json`, a light any level can wear with `"light": "calm_garden"`. Warmer, stronger sun, warm light back from cream sand, far pinks and violets keep their red, and a breeze of 8 m/s: the surface overhead shows true flashes of sky where it was a blank blue wall. `sunny_garden` is unchanged.
- The key frame's place now lies at turn 244 (hour 15.1), the approved picture's own sun; 212 was made for the garden before it.
- Key frame stage: the girl's breath bubbles wear a rim wide enough to be drawn (it broke into dashes). `tests/test_level_light.gd` T1 lets a set hold `turn`, as canyons.json does.
- Blind judging, round 15 (before this light's last step): both judges prefer the game to the approved picture, 7 to 6 and 6.5 to 6.

## The First Cave has its own light (24 Dec, water and light thread)
- What you see: its walls have a light side and a dark side, the water between the beams is clear and dark instead of grey, no black holes in the rock, and corals, fish and specks no longer glow in the dark.
- Root: the game had one light grid, the lagoon's live one. It knows columns of reef, not roofs and halls. A place now has its light worked out once with rays through its own rock (`engine/godot/tools/blockout/place_light.py`); a level names the result as `light_grid` and every material reads it (`adapters/godot/place_light.gd`, `AO_PLACE_LIGHT=0` = off).
- `deep` (cave setting) = how far the eye opens in the dark. The hand-laid roof beams are a third as bright, a stand-in until the god ray thread's own.
- The light must be worked out again whenever the cave's rock changes. Test: `engine/godot/tests/test_place_light.gd`, planted faults `pigment`, `glow`.

## The lagoon's meadows stand from the start (24 Dec, water and light thread)
- What you see: the wide seagrass meadows of the lagoon came up only after about ten seconds of play, so a first look over the water showed bare sand where they grow.
- Root: each square of a meadow is laid out by a small background job, and those jobs waited in the same line as the engine's shader building. `engine/godot/adapters/godot/meadow_beds.gd` now sends the first round ahead of it; the later fitting round stays behind.
- Test: B9 in `engine/godot/tests/test_meadow_beds.gd`, planted fault `behind` (0 of 64 squares after 6 s; now all 64 after 0.2 s).

## Life everywhere, in groups (24 Dec, animals' stories thread)
- What you see: in the Coral Garden's grey test level, groups of damselfish, snappers and trevally are always somewhere in the distance. Swim at one and it leaves along its round. By night the day's fish are in the reef.
- `engine/godot/adapters/godot/far_life.gd` (record key `far_life`), `engine/godot/sandboxes/grey_far` (PASS.md), `run_grey_far.command`. `engine/godot/fish/far_fish.gdshader` moves the fish on the graphics chip; their bodies of about 31 triangles are made from the game's own fish. No shadow, not in the water's mirror.
- Measured on the cloud machine: under 0.05 ms of script a frame, at most 1,784 fish and 55,304 triangles in view on the lane; 534 instructions a pixel on the M1 (a plain grey thing in Godot's own light: 5,458; weighed by the 60 fps thread). Switch `far_life` in `shadow_levers.gd`. Not measured on the Mac. Only in this grey level so far.
- Test: `engine/godot/tests/run_grey_far.sh`.

## The calm garden's sand (24 Dec, floor thread)
- For the approved garden picture: a lane that tips over its ledge into the blue, with long, low, uneven waves across it, in a warm cream. The lagoon's sand is unchanged.
- `tools/floor/garden_sand.py --ledge` builds it and writes what it asks of the sand shader beside the mesh; `LayeredFloor.ground_of` takes `own_ripples` (the drawn ripples stay off on a ground that has built ones) and `sand_paint`.
- Key frame stage: the endless sand sheet lies under the lowest point of the picture's ground.

## Soft corals show their own colour in the sun (24 Dec, key frame lead)
- What you see: anemones and leather corals no longer wear a white shine, and a dyed cap is dyed all over. In the calm garden the pink dishes had come out pale green.
- Roots, both in `engine/godot/look/soft_life.gdshader`: the sun's glint took `SPECULAR_AMOUNT` (a lamp's own setting, 1 for the sun) for the skin's gloss and was divided by the water's fill, which only diffuse light carries: about ten times too bright. And `dye` left out the polyps, which cover almost all of a cap.
- `engine/godot/world_dress/calm_garden_keyframe.json`: the calm garden's light and place (9 m deep) for the key frame stage, `LIGHT=calm_garden_keyframe`. With the old garden's 6 m its sand turned green.
- Test: `engine/godot/tests/test_soft_dye.gd` (rendered, in the nightly run), planted faults `polyps` and `glint`.

## Fish have soft brows and eyelids (24 Dec, faces thread)
- Gary's pick, "small and soft", as in Finding Nemo (real fish have neither). From a body length away a fish's face said nothing: the blind judge gave 3 to 5 of 10 three times over, fins and body carried every mood.
- The skin round the eye slides over its clear dome (`creature_school.gdshader` `lid_pose`): the brow comes down at the nose for a warning, hangs outward when the weaker one gives in, lifts in a fright, half shuts the eye at rest; the lid throws a soft shade on the eye. No new model: the skin's own rows do it, on every species whose eye has a dome (the flashlight fish, the glassy sweeper and the wrasse have none yet).
- A calm fish blinks about nine times a minute; a frightened one stares.
- Moods carry two more numbers, LID and BROW (`acting.gd`); a reason can set them for itself (`face`). They reach the shader in the lamp row's free fourth number.
- Checks: engine S47, and `tools/fish_lids.gd`, which looks at the drawn lids and counts how much eye still shows as they come down (both eyes, three species, about a minute).

## One coral, any colour (24 Dec, reef thread)
- For the garden's big fields of one colour (Gary's yes of 23 Dec to `garden_big_shapes.jpg`): a finished coral can be had in another colour without growing it again. Its light and dark stay as painted.
- Files: `tools/reef/kit/dye.py` repaints a kit piece and its far levels. Soft animals: `SoftLife.add(kind, at, tone, colour)`, shader setting `dye`; so far the leather toadstool (dish). The key frame stage reads `"dye"` from a swap list.
- Pieces: domes and plates in pink, green, violet, gold, fat tubes in pink (`big_shapes_v122.json`). Nothing in the game wears a new colour yet.
- Tests: two in `test_soft_life.gd` (the colour is made linear once, not twice; no colour = own paint).

## A fin's foot comes out of the skin once (24 Dec, fish thread)
- Over a fifth to a quarter of every fin's foot the flesh and the drawn body lay in one another, a tenth of a millimetre apart, and showed in patches: a light line along the back fin, a crumpled bright bit at the front of the trevally's side fin.
- Maker (`fin_foot.tuck`): what stands less than a hair over the drawn skin goes under it, so the foot comes out of the skin at an angle, along one line, and faces as the skin does there. Every foot, every species. Now about a hundredth of a foot lies in the skin.
- Maker (`fin_foot.sheathe`): the rays of the back and belly fins thin toward their root inside the flesh, like the bone in its sheath. At full thickness each one poked out as a dark speck on the line where the foot leaves the back.
- Game (`creature_school.gdshader` `flesh_body`, `creature_school_mesh.flesh_like`): the skin on a fin's foot takes the light as the body's skin does, whatever the fins are. A trevally's fins are pigment and its side is silver, and the foot was lit as the fins: the sand's bounce came up warm on it, and it stood mauve beside a blue flank painted the very same.
- Tests: `tests/test_tail_foot.py`, planted with the old foot and the old rays; `test_school.gd` S46, planted with the fins' own light and with a light value nobody has named.
- In the game: snapper r12_dec24, trevally r13_dec24, clownfish r10_dec24.

## The Mac speed session runs on battery too (24 Dec, 60 fps thread)
- `run_mac_session.command` no longer waits for the charger (Gary's ask); it says how full the battery is. Low Power Mode must still be off, because it slows the graphics. machine.txt keeps saying which it was.

## Two reef tests no longer hang the nightly (24 Dec, 60 fps thread)
- `test_reef_fine_pick.gd` and `test_reef_mirror_copy.gd` asked for the coral library of 23 Dec morning, which is no longer kept: every cell failed on every frame and the test never ended. Both now take the reef the game itself uses (`TestLevel.DEFAULT_REEF_DIR`, `DEFAULT_REEF_LIB`), so they follow the next library by themselves; without one they say FAIL and stop.

## The tail grows out of its stalk (24 Dec, fish thread)
- Seen in the last pictures: the snapper's stalk rounded off like a chin and stopped with an edge over the tail; under the back fin the flesh ended in a row of small straight shelves over dark slits.
- Maker (`cage/fin_foot.py`): the tail has a foot of flesh too (`build_tail`). The stalk's skin runs on over the first part of the rays, over the small muscles that spread the fan, and thins away along each ray. It wears the stalk's own scales, read back from its end, in the tone the skin has there (`near_fins.root_skin`: `tone`).
- Causes fixed under the back and belly fins: the flesh was laid on the fish's ideal round back while the drawn back runs in straight pieces up to a thousandth of the fish lower (`seat` lets it into the drawn skin), and between two rays it stood off the web by a ray's thickness (it now runs out onto the web).
- The flesh thins out into the web it ends on, and each ray breaks through it as a point that widens (`fin_foot.FLESH`, `RAY_OUT`, `near_fins.root_skin`: `rise`). It stopped being solid all at once at its edge, and the rays came out thick in one row: a faint straight line across every tail. Side fins too.
- The line a back or belly fin stands on no longer rounds off with the stalk's end (`form.lobe`): on the emperor angelfish the foot ran down round that end.
- A long low back fin no longer sinks into the back (`fins.fringe`): the trevally's was traced a hair under its own back for a tenth of the fish.
- Up close the stalk wears its own coat (`maps.OWN_COAT`). The tail's colour used to run forward into it to hide the old join; with a foot of real skin there, it stood as a blue corner on the trevally.
- Tests: `tests/test_tail_foot.py` (8, each with its fault planted), two more in `test_root_skin.py`.
- In the game from snapper r11_dec24, trevally r12_dec24, clownfish r9_dec24. Other species get it when they are packed again.

## Light through the fins (24 Dec, fish thread)
- Found by the garden's judges: the snapper's fins read as solid orange card. The skin between the rays was painted as deep as the rays and stored 91 % solid, and the light behind came through the thick root as strongly as through the skin, so the root of a belly fin burnt out white.
- Maker (`fins.py`): the skin between the rays holds less pigment than a ray (record `paint.fins.<fin>.web`, read ray against web in the species' photo: snapper 0.55, clownfish 0.88, 0.75 where nobody read it) and thins toward the free edge (`web_thins`). It lets up to 30 % of the light through. A black edge or mark stays solid. Fins the record calls see-through keep their measured film.
- Game (`creature_school.gdshader`): the sun behind a fin comes through by how thin it is (`fin_solid`, `membrane`), the water's soft light on the far side too, up close (`fin_fill`), and the water seen through takes the pigment's colour (`fin_hue`). Only for exports whose map says how thin (`alien_ocean.backlight.web`); an older export looks as before.
- Tests: `tests/test_fin_light.py`, engine S45; both catch the old card.
- In the game: snapper r10_dec24, trevally r11_dec24, clownfish r8_dec24.

## A warning is no longer a smile (24 Dec, faces thread)
- A fish that warns a rival makes short charges, opens its jaws, lifts its head and slams them shut, as clownfish do (Parmentier 2007). Before, its head hung down, so the open mouth was seen from above and looked like a grin, and it shook its head, which is how a real clownfish gives in (Colleye & Parmentier 2012).
- New reason `yield`: the weaker fish gives in, a shiver from the head back, fins down, belly turned to the other.

## Louder faces, close up (24 Dec, faces thread)
- An eye turns about 18 degrees instead of 11 (`EYE_GAZE` 0.15) and its iris narrows on that side, as a ball in a socket; the warp never folds. A mood takes the eyes along within a third of a second, and a fish at rest no longer stares at what is near.
- Breath: throat 0.35 and gill covers 0.7 of their reach (were 0.25 and 0.55); slow breaths are deep, quick ones shallow. A hanging fish rocks more.
- A warned-off rival sees a steadier body: the jerks go one way instead of whipping the tail from side to side.

## A reflection no longer wears the shade of what stands before the eye (23 Dec, "Perfect the lagoon water and light")
- Found in the code by the thread "Make the moving picture clean". The contact shade (CORTAO) is worked out from the eye's picture, but every lit material asked for it at its own place on the screen, also when the water's mirror
  or the floor map drew it. There it got the shade of whatever stood at that place in the eye's view: dark patches in the reflection that slide as she turns, and sand that throws back too little light where a rock stood in view.
  Full shade over the whole picture took 21 % off the mirror's light and 14 % off the floor map's; now nothing. In a plain view the difference is small (.2 % of the pixels by more than 3 of 255).
- look/screen_ao.gdshaderinc 0.2.0: `eye_picture`, one place for every material: a camera whose picture has another size than the shade gets none. Test tests/test_eye_shade.gd (nightly; --fault = the mirror taken for the eye).
- tests/test_sun_map.gd U2 was red on main at the edge of its limit: it read the one brightest column of a shaft with a flat top. It takes the middle of the shaft's brighter half now, against where the sun's ray passes: 5 cm apart.

## Corals no longer pop in while shaders are built (24 Dec, "Make the moving picture clean")
- Found in the film for the smoothing test: a table coral a metre wide stood missing for two seconds of swimming, then popped in. The choice of which corals to draw (ReefCell) waited behind Godot's own shader jobs in the low-priority queue, which only gets part of the helper threads.
- The coral pick and the fish school's step now have priority. tests/test_reef_fine_pick.gd FP3: helper threads busy, she turns 60 degrees: 0 corals missing, 535 before.
- tools/clean_film.gd: any ripple value (`soft0.02`), 24 frames of running world.
- clean_film: `smaa` = FSR 2 with Godot's own edge smoothing after it; in a plain test scene it takes away the small steps FSR 2 leaves on what moves fast (24 Dec).

## Enlargers photographed at the same moment (24 Dec, 60 fps thread)
- `perf_runner.gd --modes` stops the game's steps while it goes through the enlargers, so every picture has the same eye, fish and light and lies dot for dot on the next (before, she drifted 2 to 14 cm between two pictures). `<station>_today.png` is today's setting at that same moment. How they look in motion stays with `tools/clean_film.sh`.
- Bench switch `tex_packed` also asks about the fish's and the reef's imported pictures, and says how many MB they were.
- `--modes fsr2:0.42:smaa` times and photographs an enlarger with Godot's edge smoothing after it; the Mac session asks it at 42, 50 and 59 % (the film's best picture so far, `tools/clean_film.gd`).

## The key frame stage throws its shadows from lighter forms (24 Dec, key frame lead)
- A coral in the stage threw its sun shadow from its full mesh. Now a level coarser does it, two under 160 pixels wide; the stones by the game's own `ShadowCopy`; anemones by their next level, none from their far one. Worked out by "Research how engines render huge forests" (plans/look/keyframe_in_game/lighter_dec23).
- The garden: 11.9 -> 8.9 M triangles in all passes, 1,623 -> 1,467 draws; 1.5 ms a frame less on Gary's M1 Pro. Picture beside the one before: seven areas within 1 of 255, the lower right reef 2 to 6 of 255 darker. Switch `CAST=0` = as before.

## The ground's textures lie packed on the graphics card (24 Dec, 60 fps thread)
- `WorldTextures` handed its 20 pictures to the card as they are, four bytes a dot: 486 MB of the game's 2 GB, and the sand reads up to 22 of them a pixel. Now block compressed as the rock's and the corals' maps always were (S3TC, normals in two channels): about 120 MB, for half a second of loading. The sand's fine marks (`gM`) and the field the ripples turn by (`fC`) stay plain. Found by the Unreal to Godot audit.
- `AO_TEX_RAW=1` = all plain, as before (the same switch as for the rock and coral maps). `tests/test_ground_split.gd` GS5 holds it.

## No bench switch disturbs another (24 Dec, 60 fps thread)
- Flipping `sand_bake` off and on left `ground_split` off, so every timing after it was of another game (found in the rehearsal of the third Mac session). Fixed; L4 of `tests/test_test_level.gd` now fails when a switch flipped and flipped back changes any other.
- `perf_runner.gd --mode-frames` (60): the picture of an enlarger is taken when FSR 2's edges are whole.

## Painted once: the sand's ripples from their bake again, the sun once a picture, smaller sand programs, simple far fish (23 Dec, 60 fps thread)
- Why the frame did not get faster on the Mac today: the sand's noise fields are baked into textures at the start (`SandBake`, 28 Nov: about 90 of 136 hashed corners a fragment fewer), but since PR 501 the built floor lies in a COPY of the ground's material, and the bake was handed to the original only. The whole lagoon's sand hashed everything again; the sand's paint took 12 ms of the key view and 18 of the close garden. (garden_time.gd bakes the garden's sand too, as a level would.) Every material of the ground's shader in the lagoon gets it now. tests/test_sand_bake.gd (planted `--fault`), lever `sand_bake`.
- Sand in smaller programs (`GroundSplit`): `ground_surface.gdshader` is one program for sand, rock, turf, crust, rubble, bits and grains. A piece that is plain sand all over is drawn with the same text without the rest (WS_SAND_ONLY, WS_IN_BAKE), and without bits and grains too (WS_FAR) while each of its pixels is wider than they are. The very same picture: tests/test_ground_split.gd compares dot for dot. Lever `ground_split`, AO_GROUND_SPLIT=0.
- The sun under water once a picture (`SunScreenEffect`, look/sun_screen.glsl): the light net, the bright places and the movers' shade are worked out from the depth, once a pixel, before the solid things are drawn; each lit material did it itself, 22 to 54 texture reads a fragment and several fragments a pixel where triangles are small. A material asks the pass only where the point is its own; the mirror, maps, see-through things and a camera without the pass work it out as before. tests/run_sun_screen.sh (planted: a frame late, a pixel aside). Lever `sun_once`, AO_SUN_ONCE=0.
- CORTAO takes the shape's normals from the depth, so Godot's depth pre-pass draws depth alone; asking Godot for normals ran every material's fragment() a second time. Lever `ao_own_normal`, AO_CORTAO_NORMALS=1 = before. tests/run_cortao.sh as before; tools/cortao_check.gd C7 leaves out sky dots, which hold no number.
- A school's fish keeps its place in its level's MultiMesh while it stays in that level (`FishSchool.Slots`). Godot remembers last frame's transform by place, so with the list packed anew each frame TAA looked for a fish where its neighbour had been: the blue smudges between fish (found by "Make the moving picture clean" and by the audit of the Unreal move). tests/test_school_maps.gd C5 (planted `--pack`).
- Fish shorter than 45 and 24 rendered pixels are simple ones of about 250 and 109 triangles instead of 694 (`fish/far_mesh.gd`), with their own build and tint: in the key view all 236. Lever `fish_far`, AO_FISH_FAR=0. C6, C7.
- For the bench: perf_runner.gd `--modes` (other enlargers and picture sizes beside today's, with a picture of each), `--part-coarser`; levers `light_only`, `overdraw`, `sand_coarse`, `water_small` (the veil and the sea from below in smaller programs), `tex_packed` (the big pictures the ground, reef and grass read, block compressed), `aniso_off` (pictures read once where they are seen slantwise, not up to four times), and the parts of the empty frame (`eye_veil`, `eye_effects`, `shade_map`, `sea_steps`); station `key_empty`; mac_session.sh steps `cuts`, `modes`, `empty`, `grain`.
- Untimed: the gain in milliseconds waits for the next Mac session.

## The sand in the water's mirror in its far look, and the fixed price of a frame (23 Dec, 60 fps thread)
- The mirror under the surface painted the sand with every ripple, shell bit and grain, for a picture a quarter of the screen wide that the waves then break up. It takes the ground's own far look now (`SeaMirror.SAND_FP`, shader global `water_mirror_fp`: the ground is painted as if a pixel covered at least 9 cm of it). The light net on it stays. Lever `mirror_sand`; AO_MIRROR_LIGHT=0 turns it off too.
- Bench: switch `world_seen` leaves the eye nothing of the world, so what is left is the fixed price of a frame (sky, mirror, shade map, the water's veil, what is done to the finished picture). It says how low a frame can get at all. In mac_session.sh step `mirror`.
- garden_time.gd counts a part's triangles over two frames: the mirror is drawn in every second one, and a single frame gave parts up to .8 M triangles too many or too few.
- Untimed: the gain in milliseconds waits for the next Mac session.

## FSR 2 may trust the frames before (24 Dec, "Make the moving picture clean")
- Gary: "Idk if it could be the settings related to anti aliasing that we decided early on". The comparison behind that choice was made with a broken FSR 2: Godot hands it the picture's alpha as its reactive mask, and our colour pass (look/agx_post.glsl) wrote 1 there, "every pixel is new", so FSR 2 smoothed nothing and edges had steps as soon as the lens moved.
- AgxEffect.react: alpha 0 when the upscaler is FSR 2, 1 otherwise. No colour changes; the game's setting (FSR 1 + TAA) is untouched. AO_FSR2_REACT=1 = as before.
- tests/test_fsr2_history.gd (nightly): thin bars, moving lens: error 2.1 of 255 with our pass, 2.3 without it; 3.0 as before (planted fault).
- tools/clean_film.gd 0.2.0: 60 steps before each picture. FSR 2 at 0.42 needs some 45 frames before its edges are whole; 16 made it look stepped. New setting `soft` (the water overhead as a soft mirror).

## Faces with a reason (23 Dec, faces thread)
- `engine/godot/fish/acting.gd` 0.1.0: what a fish feels and why, on the whole animal. Six moods (calm, curious, wary, threat, content, sleepy) and short acts (one eye brought to bear, look back, notice, cough, flick, bolt, shake), ported from the acting layer of 9 Nov 2026 (`plans/handover/fish_acting_v10.tar.gz`, v10); its flick and notice wait for a caller, its style dial is set at 0.6.
- `head.show(i, reason, strength, toward)` with nine reasons: food, strike, her, rival, fright, rest, effort, ask, clean; `head.calm(i)` lets go. A second reason is refused while the first is felt, a fright never is. Moods come over a fish by a spring, nothing jumps.
- A mood moves mouth, gill covers, breath, eyes (where they tend, how far they roam, how often they jump), side fins, the back, belly and tail fins (`unpaired`) and turns the body (`mood.body`). At most 12 fish of a school feel something at a time, only those at the near level.
- The body acts too: it curves into a turn and out of it, coils away and kicks in a fright, jerks as the jaws clack at a rival, breathes out long as it settles; a fish hanging still rocks to and fro as its side fins row. The eye goes first. A pupil slides a third further (`EYE_GAZE` 0.095).
- In a school: a fish within 1.2 m turns an eye on her now and then, each on its own clock; a startled one stays on guard for some seconds. A calm fish no longer pulls curious faces at nothing.
- Test S44. Film tool: `fish_bite.gd` takes `feel.her=1` and the other reasons.

## Slow gradients no longer come out in steps (23 Dec, "Perfect the lagoon water and light")
- Found by the audit of the Unreal to Godot move: Unreal spreads the rounding to 8 bits over neighbouring pixels by default, Godot does not, and it had never been switched on. Measured on the game's own water (tools/look_box.gd): at
  night 23 to 33 % of the picture lay in flat plates of one single level (13 pixels and more) with hard edges between them, now none, at full size and enlarged from .67 (FSR 1). By day the steps are 2 to 3 pixels and one level high:
  no difference to see. project.godot `rendering/anti_aliasing/quality/use_debanding`. Test tests/test_smooth_steps.gd (--fault = without).
- tools/look_box.gd: SCALE=.67 draws smaller and enlarges, CAMS=lens puts the eye 1 cm over the still level, in and out of the waves. Lever `deband` (tools/water_levers.gd).
  CAMS=row measures what the water leaves of a thing's contrast from 2 to 32 m away (KEPT): 53 % at 9 m, 39 at 13, 25 at 18 in the garden's light; so far forms sink into the blue by standing at 13 m and more, not by a setting.

## Lagoon: grown pillar corals left of the arch (23 Dec, reef thread, v121)
- kf_cathedral_spire_1, 2, 3_v73 (bare domed columns that read as toes) make room for kf_pillar_a_gold, b_ochre and c_gold_v212 (hero corals thread): the tall one on the old knoll, the two smaller ones in front of it, each on the flattest ground for its foot. New floor pack with stone under the two (floor thread), layout version unchanged.
- Reef cells v121: the v120 rows settled onto the new sand (tools/reef/settle_rows.gd): three small corals rose with it, one went. Supersedes store reef/cells_lagoon_v8_v120.
- coral_kit.py: tone "iris", the paler violet of the garden's tube sponges (kf_kit_tubes_1, 2_v121; .225 bright over the surface instead of .155).

## Lagoon floor: a stone of its own under each pillar coral (23 Dec, floor thread)
- The three new pillar corals left of the arch stand on three grown stones instead of the spires' single knoll. Wide corals share no stone, and a stone's top follows its coral's foot, and sand banks up against it (tools/floor/coral_base.py 0.4.0, low_heads.py 0.3.0).
- Supersedes: store lagoon_floor/v098_l051_lowered.

## Pillar corals that read as a coral castle (23 Dec, hero corals thread)
- hero_pillar.py 0.2.0: three pillars grown from one crust each (1.3, 0.95 and 0.6 m above the sand): columns joined low down, each ending at its own height, each a bundle of short round lobes with staggered ends. Bare columns read as fingers or toes, whether capped, fluted or lobed at the end.
- hero_export.py 0.2.0 and hero_far.py 0.4.0 take `pillar_`: checks for lobes, stance and stepped tops, and four far levels cut from the solid.
- tools/fetch_assets.py: a .tar may hold pieces of a shared folder (named like the .tar inside it).
- 15 files in the lock (kf_pillar_a_gold, b_ochre, c_gold, v212, with _l1 to _l4), stored as pillars_v212.tar. No level names them yet; meant to replace kf_cathedral_spire_1, 2, 3_v73 in the lagoon (reef thread places them).

## Corals keep their smoothing while she swims (23 Dec, "Make the moving picture clean")
- Gary: "I still see lots of artifacts in game". One root: the smoothing (TAA) asks where each thing was a frame ago, and Godot keeps that by an instance's place in its MultiMesh. A reef pick packs the corals in view to the front, so places change hands though no coral moves, and every packed coral seemed to jump: while swimming, at every fine pick (each 6 cm), the reef lost its smoothing and smeared.
- world_dress/reef_cell.gd `_send`: a pick is sent as a fresh buffer, which has no past, so still corals stand still. Same picks, same picture. AO_REEF_STILL=0 = as before. The fish had the same fault (60 fps thread, school_node.gd).
- tests/test_still_corals.gd (nightly): 600 bars packed anew every frame differ from the still picture by 0.6 of 255, by 4.6 when sent as before (planted fault).
- tools/clean_film.gd, clean_film.sh, clean_measure.py: one swim filmed with many smoothing and enlarging settings at the real window size, beside the true picture; runs in the cloud and on the Mac.

## The coral forest gets life at its feet and calmer skin (23 Dec, "Finish the open world caves and map")
- sandboxes/coral_trees: about 4,800 small corals on the trees' feet (assets/world/coral_trees/life.res, 27 corals out of the reef library; far ones rest); a young tree by the stump, `CoralForest.sapling(m)`.
- All trees grown again: slimmer branch ends, fingers one after another along the branch (from one point they read as hands). Old wood dusky rose instead of flesh red. Night tips greener, held back close to the eye.
- Fault found: the hall's bounce lamp (sky_share) lit the trees 2.6 times by day through the night's own light term in look/coral_tree.gdshader; now that term counts only at night.
- Finer branch ends, broad lilac and gold patches on old wood, truer shade ("fill" 1.2 with "film_ev" 2.3 instead of "fill" 3: advice of the water thread). Trees of this round: store folder coral_trees_r2.
- New level water keys: "night_glow" (a deep blue night behind the trees instead of black) and "ev_top" (world_root.gd view_adapt): stops the eye gives up as it rises into bright water. look/seabed_surface.gdshader: `fluor_k`, 0 everywhere but here.
- tools/blockout/level_stills.gd: "settle" frames and "tree" skin values per look.

## Fins stand in flesh, and rise and fold (23 Dec, fish thread; Gary: "Fins need their bases too. Has the muscle layer been implanted", "Proper deformation")
- The foot of a back or belly fin (`cage/fin_foot.py`): the skin climbs on both sides of the rays, a sixth of the soft rays high and lower on the spines, a low rib to each ray, each ray coming up out of it little by little. It wears the scales and stripes of the back it was lifted from (`near_fins.root_skin`) and rolls along when a ray leans. Two back fins on one line share one foot. Advisor's fin base answer of 21 Nov, never built until now.
- A side fin or a pelvic grows out of a small muscle (`fin_foot.build_pairs`): one closed collar of flesh round its rays' roots, thick at the skin and thin as the rays at its upper edge, joined to the flank with a round. The fish's skin, scales and stripes run up it onto the rays, and it lies round both faces, so the fin has a root from behind too when it opens. It stands on the skin the fish wears, the fleshy shoulder included (`form.sd_flank`; laid on the bare loft its lower half sank out of sight on the snapper and the trevally: seen in the game's own pictures, not in the maker's), its front edge runs even, and past the first ray its inner side is painted as the skin beside it.
- That muscle takes the light as the skin beside it does. The game lit a whole fin as a thin sheet: sun came through the flesh, without the skin's wet film and scale relief, a pale pad with a drawn edge. The export says now where a fin is flesh (`fin_foot.flesh`, COLOR_0 R: 1 flesh, 0.9 and under rays and web) and `creature_school.gdshader fin_flesh` lights that share as skin (test S43). Over a fin that lies along the flank the muscle climbs with the rays it covers (`fin_foot.CLIMB`): 12 degrees off the skin on the snapper instead of 21.
- Round the roots of a pair of fins the fish's two sides wear one coat (`maps.both_alike`). Both fins of a pair read one map, painted from the left side's skin, and the right side's own freckles, veins and shades met it at the right fin's root as another skin: 9 to 23 levels of colour off on every fish.
- The inner side of a side fin's muscle wears what is painted as high up the flank as it stands itself (`fin_foot.INNER`). It read the outer side's paint ray by ray, and there the same ray starts lower: the trevally's pale belly stood over its side fin. (The shiny knob there was its shape, not its paint: see the next line.)
- That muscle is a lens (`fin_foot.PAIR_LENS`), its ends lie down on the flank and the first ray comes out of it low; it had climbed the first ray as high as the middle ones, and a shelf stood over the trevally's side fin that faced the sky and shone. Its inner side starts under the fin, along the rays (`SWEPT`; the trevally's run 40 degrees off the square of their row, so it had started above the fin and climbed over its rim), and only climbs from there. Skin turned inside out on the muscle: trevally down to a thirteenth of what it was, snapper a sixth, clownfish under a half (`test_no_shelf_stands_over_a_swept_fin`).
- The close level's shade lies in the folds (`cage/near.shade`): how high the skin round a point stands over it (sine squared, the share of light it takes), read off the skin itself. It was read off how slowly the form's field rises over the skin, which is no true distance: every snout had a dark ridge and the clownfish's bare throat dark drips (seen by the faces thread), while the grooves round the lips, the eyes and the gill covers had almost none. It darkens colour and occlusion as before (`NEAR_FOLD`).
- The tip of a snout keeps its traced width (`form.SNOUT_FROM` had taken it to nothing, and beryx's lips lost their rows). NL1 counts a point as off the skin only where no skin lies within 0.3 % of its length along its facing, and evening out no longer drops a point through a jump of the field beside a very large eye.
- What a fish's own number does to its stripes and bars runs on over the fins' roots (`who_laid`): a fin's map is laid out ray by ray, so its run is read off the surface at each pixel. The snapper's stripe was narrower on the fin than on the cheek.
- Every ray folds on its own hinge, a little under the skin (`cage/fin_fold.py`): spines all the way down, soft rays three quarters, the tail closing where its rays leave the stalk, and folded rays lie one on the other in their order. How far each ray may go is measured on the fish. In the game (`head_motion.gd` a fifth set of rows, `creature_school.gdshader fold_pose`, all levels): half down at a cruise, up when the fish hangs or turns, flat in a fright. `head.unpaired(i, spiny, soft, belly, tail, for_s)` lets a mood hold them. Extras `swim.fin_fold`, hinge in TEXCOORD_1, turn in COLOR_0's alpha.
- A back or belly fin no longer roots on the tail's stalk (`fins.BARE_STALK`): the angelfish's last five rays stood in its tail and hung loose behind it.
- The near level's skin lies on the form everywhere (`cage/near.py`): a thin fish's sharp nape was rounded off by the splitting more than one step could bring back, and then left there (angelfish, 2 % of its length under the back fin). NL1 counts single points now, not only the 95th percentile.
- The loop round the eye keeps clear of the patch border (`cage/eye.untangled`): the trevally's skin crossed itself in front of the eye in 3 places, now none.
- A snout is no sharper than a parabola seen from above (`form.SNOUT_FROM`): the trace gives the tip one or two knots, and the clownfish's head came out a wedge with a waist, its mouth a triangle with a crease down the chin. It opens as a round bowl now (found by the faces thread).
- Shipped: snapper r9_dec24, trevally r10_dec24, clownfish r7_dec24, with the faces thread's mouth, cheek muscle and suction in them. The close level is 95 to 107 thousand triangles now (the snapper's was 82), not yet measured on the Mac.
- tools/fish_close.gd: `fold` in an order (spiny/soft/belly/tail); a new order cuts the one before it short.
- Tests: `test_fin_bases.py`, `test_head_form.py` (roundness of a snout, shade in the folds), `test_root_skin.py`; engine checks S41, S43.

## The garden lies towards the sun, and corals light themselves (23 Dec, "Perfect the lagoon water and light")
- Blind round 13 (both judges for Godot) asked for the left reef's shade to come up to clean pastels, with the sun still felt. Two roots:
  the picture it is measured against has a painted map of soft sun patches laid over it (dream_dec22/src/k3.py `big`), 1.35 to 1.6 on just that reef, which no real sun gives, so it is not copied; and two
  thirds of what the camera sees of that reef lay in its own shade, because the sun stood too far to the side (single corals followed ray by ray: .16 to .23 of the sun straight on; Blender's hidden patches made up for it).
- A level can say how it lies: "sun": {"turn": degrees under the sun's path} (sun_map.gd, WorldRoot). The garden key frame turned by 30 degrees, at 15:48 instead of 15:06, at second 213.82 of the sea's clock: its left corals catch 1.4 to 1.8 x
  the sun, L* 39 -> 55 (dome), 49 -> 56 (green), 52 -> 60 (tubes), 47 -> 55 (teal), Blender 56, 65, 63, 59. Nothing was painted and no light added.
- "own" (LEVEL_WATER, look/reef_light.gdshaderinc `ao_own`): light that has gone in between a coral's branches falls from one to the next before it comes out, so its hollows are lighter than their openness says and deeper in
  its own colour. Left out until now: hollows read too dark and too grey. The formula is within .011 of light followed ray by ray on six corals. In all six surfaces that take the reef's shade. Off unless a level asks
  (sunny_garden does; the lagoon looks as before).
- "moment": {"hour", "clock"} in a key frame's manifest: when its picture is taken (tools/keyframe_stage.gd). Turning the sun had left both faces between two waves' light.
- tools/light_truth/coral_light.py (+ trace.c): `turn` = how much sun the seen side of single corals catches for any way a place may lie, `hollow` = the truth beside the formula, `moment` = the seconds at which the
  long waves' light stands on chosen spots. Seconds each, no renderer. Levers yaw, hour, aown, level.<any setting of a level> (tools/water_levers.gd); LIGHT=<light set> in tools/look_box.gd. Tests T7, T8 in
  tests/test_level_light.gd.
- A stage picture is of its moment to the frame now: it could be a fifteenth of a second off, which moves the light net on the sand by a hand's breadth and took the sun off the snapper.

## The garden stage dresses the girl as her own maker does (23 Dec, "Build garden key frame in Godot")
- tools/keyframe_stage.gd: a girl who comes with girl_eye.gdshader (her version of 23 Dec and later) is dressed by film.gd, the same script her maker's server runs: eyes as one clear ball, single hairs, light through skin, the lamp in her visor. A new version drops in with its own numbers; the stage keeps none of its own. Older versions are drawn as before.
- lamp.txt beside her file is read again for every picture, so her visor's lamp can be tried in a stage that is up.

## The water's mirror costs a fraction, and each fish is drawn once (23 Dec, 60 fps thread)
- Found on the Mac (second session, key view 94 and 60 ms in turn): since 22 Dec the mirror under the surface (adapters/godot/sea_mirror.gd) drew the reef a second time every second frame, 1.1 to 1.5 M triangles into 0.3 M pixels, nearly as many as the eye's own view. The turns are stutter that a mean hides.
- Lever `mirror_light` (AO_MIRROR_LIGHT=0 = as on 22 Dec): the mirror sees each coral two levels coarser, at the same place and in the same colours (`ReefCell.MIRROR_DOWN`); a mesh may be off by 3 of its pixels; nothing beyond 40 m, where the water hides it; not the leaves that only the soft shadows' map needs; the seagrass thinned as if twice as far off (`GrassField.MIRROR_FAR`); no small shells. Key view: 1.06 to 0.35 M triangles; a metre from a school: 1.19 to 0.29 M. The corals' shadows, the sand's brightness and what swims stay in it. `tools/perf_runner/mirror_census.gd` counts it part by part.
- A simple fish (`fish/far_mesh.gd`, about 100 triangles from the last level's 690, same coat, same swim) for the mirror and for the map of the soft shadows (MoverShade), which both drew every fish as fine as the eye's camera does. That map: 0.45 to 0.29 M triangles in key, 0.91 to 0.27 M a metre from a school.
- An old fault: from 14 Dec each school fish within 25 m was drawn twice, its coarsest body over its fine one. MoverShade told the school's shadow-only copy to cast no shadow, and Godot then draws it. Such copies are hidden now: no black scratches at mouth and gill any more, and the marks of the coat are whole. Lever `fish_once`. tests/test_school_maps.gd: the eye, the mirror and the shade map each see every fish once (the fault planted: C2, C3 fail).
- perf_runner.gd tells the slow and the fast frames apart (`slow_ms`, `fast_ms`). mac_session.sh: step `mirror`; the garden step draws it with its own light, with the lens off (as in play) and on, and `garden_time.gd` 0.2.0 (PARTS=1) hides the girl, the fish, the reef life, the sand and stones, the plants, the sea, the mirror, the specks and all sun shadows in turn, each between two untouched readings. coherence_shots.gd 0.9.0: view `fish`, one of a school from a metre away.
- The drifting specks near the eye (`Motes`): each is a small quad of its own now (`look/marine_snow_quads.gdshader`, one instance a cell) where every pixel of the screen searched up to 17 cells of water for them. The same specks from the same hashes, shapes and light (`look/marine_snow_mote.gdshaderinc`, split out of the old shader). Lever `motes_quads`, AO_MOTES_QUADS=0 = the search.
- More questions for the bench, never for play: `eye_reef_coarse`, `eye_fish_coarse` (what do many small triangles cost?), `motes`, `snow_far`, and the water thread's `sea_...` (one part of the sea seen from below left out at a time). mac_session.sh: steps `shade` and `sea`.
- Found by the pictures, held by tests/test_reef_mirror_copy.gd: a second copy of a ReefCell entry must get the entry's distance window again when `_set_fpx` remakes the windows for the screen's pixels. Without it the corals nearest to the eye were missing from the mirror (9 tiles in 100 beside a reef head; planted as RM2).
- Untimed: the gain in milliseconds waits for the next Mac session.

## The garden's water is a purer, deeper blue under a warmer sun (23 Dec, "Perfect the lagoon water and light")
- Blind round 12 (both judges for Godot) asked for "clear blue" in place of green teal and "a warmer key". Measured beside the locked picture: our open water had the right hue but was 4 to 8 L* too light. Root: "glow" 2.0 let the water glow twice as strongly as it does.
- world_dress/light/sunny_garden.json: "glow" 2.0 -> 1.4 (open water L* 56 -> 53, the fish stand out more), "cdom" .0265 -> .018 (clearer water, so purer blue), and because of that "film_blue" 1.09 -> 1.03: sand and sun turn warmer in the same move. "fill" .6 -> .7: a little more sky in the shade of the left reef.
- Found as before by mixing the light of four drawn pictures offline; the finished picture came out at the numbers of the mix.

## The sea's underside reads the light shafts the water already has (23 Dec, "Perfect the lagoon water and light")
- On the Mac the shafts cost 7.0 ms of the garden's key view, their half size picture only 1 of them. Root: look/sea_under.gdshader still walked its own twenty steps for every pixel of the surface, though the water beside it has read them from the half size picture since 28 Nov. Now both read the same one (`god_rays_auto`). AO_SEA_PROF 16384 = as before, for timing.
- Seen with it: the reef's shade now lies in the shafts before the surface too, and a darker seam between surface and water on the horizon is gone (the two had worked out different shafts).
- The half size picture's rays end at the still level, so none of its steps is spent in the air. Its readers weigh their neighbours by how alike the paths are (a few per cent count fully, as the note always said; until now only the nearest row did), so far water no longer shows the march's own pattern as fine level lines (tools/look_box.gd, under the arch: .72 of 255 without this, .45 per pixel, .04 now).
- Test tests/test_sea_shafts.gd (S1 the same shafts as per pixel, S2 no level lines).

## The look check's pictures follow the true view from the air (23 Dec, "Perfect the lagoon water and light")
- Seven new reference pictures (LC1) after PR 518: turquoise sand instead of grey green, each rock and tuft of grass drawn once, the fish school whole instead of in pieces, the girl's body seen through the water. Before and after: project files plans/look_refs/view_from_air/.
- LC2 (fish stand out from the water): its marker fish were still drawn at their straight place, beside the fish they stand for. tools/school_film.gd now bends them as the fish are. Seen truly the school is flatter and stands over turquoise: 21.8, 60 % dissolved 9.0, so the limit goes from 22.5 to 15.4, midway as each time before.

## No upright stripes along the picture's bottom with the lens just over the water (23 Dec, "Perfect the lagoon water and light")
- The look check's own waterline view (lens 28 cm over the lagoon) showed them: the lowest 30 rows were the picture's last row, drawn out. Root: near the edge a ripple bends the ray to a spot outside the picture, which no picture holds, and the look-up was cut off there. Now the bend eases off toward the edge (at most .6 of the room left up to it), so the strip shows its own water's floor (look/sea_top.gdshader 0.12.1). Away from the edges nothing changes.
- Test tests/test_sea_view.gd V7: columns of 240 that end in a stripe, mean of 14 moments: 47 before, 5 now, limit 15.

## Reef v120: settled on the new sand and the lowered rocks, newer hero corals (23 Dec, reef thread)
- One change with the floor thread's sand (pack v098_l051_lowered) and the rock thread's lowered rocks (outer H2, S24d). New tool engine/godot/tools/reef/settle_rows.gd: a grown reef follows sand or rocks that moved up or down without being grown again. 518 corals rode a rock, 146 rose with the sand, 65 of 10,705 went. 10,410 corals in the game (10,528 before).
- world_dress/lagoon_v8.json: kf_fan_c_coral_v211 for the two orange fans (the red fan of PR 496 in a new coral-red way: its deep red is made for the garden's 6 m of water and went flat and neon in the lagoon's 1 to 2 m), kf_staghorn_b_iris_v209 and kf_table_b_lilac_v209 for their older versions (hero corals thread, PR 496). Same places and sizes.
- coral_kit.py soft(): the holdfast wears the tone's deepest shade and pales over one foot radius. It was pale right down to the rock, so under a ledge its rim read as a sawn-off stump. Library lib_garden8 supersedes lib_garden7, cells store cells_lagoon_v8_v120 supersedes _v119.

## Lagoon floor: sand settles over the rocks' flat toes (23 Dec, floor thread)
- Glassy slivers and pale flat patches in the sand at rock feet (reported by the girl's thread) were the rocks' own toes, nearly level and just under the sand. tools/floor/game_floor.py 0.6.3 lays sand over such rock, for every rock, and measures what is left (1.06 to 0.27 m2 in the whole lagoon). Test LF9. Built for the two rocks lowered in this change (outer H2, S24d).
- Supersedes: store lagoon_floor/v096_l051_ripples.

## A mouth that opens like a real one, and a bite that sucks (23 Dec, faces thread)
- A bite draws water in (`engine/godot/fish/suction.gd`, `suction.gdshader`): what floats before the mouth runs into it, fastest close by, and leaves under the gill covers a moment later. The flow is a sink at the mouth (r3 = r0^3 - V), fastest at 95 % of the widest gape (Day et al. 2005); the covers open after it. For the animals' stories: `offer(id, where, size)`, `take(head, i, id)`, signal `swallowed(fish, id, time)`. One small draw a feeding fish, four at most. AO_SUCTION=0 turns it off.
- The jaw muscle in the cheek swells as the mouth shuts and is drawn thin while it hangs open (`head_clip.cheek_move`, `head_motion.pull`, `creature_school.gdshader cheek_pose`). A breath can be seen at arm's length.
- The stripe under the eye no longer kinks in a bite (`pose_head.sheath_line, elastic`): that skin lies on the preorbital, which is skull; it had been dragged along by the maxilla. The strip below unfolds as an elastic sheet. Only the eye's own roll is held still (`pose.eye_held`); the skin round it had been pinned and tore open to 5.6 times its length beside it.
- The upper lip slides as far as measured where the record says so (`mouth.open.protrude`), and the lips ease into the corner they share (`FOLD_RUN`): 12 crossings at a snapper's widest gape, now none.
- The throat drops in one line from chin to belly (`pose.FLOOR_*`). GP3 is read along the skin's edges and in a strike too: read at the corners alone it had missed a wall behind the snapper's chin.
- Teeth (`cage/teeth.py`): rounded ends, each with its own socket (a snapper's fangs had grown through each other), none too small to be told from its neighbour.
- Tests: `tests/test_face_motion.py` (5, each with its fault planted), engine S42. Film tool: `engine/godot/tools/fish_bite.gd`. The packed fish carry this once they are built again (fish thread, with its fin bases); until then a fish without the new extras moves as before.

## A cheek with bones, fins grown out of the scales, a friendlier clownfish (23 Dec, fish thread)
- The cheek (`coat/skin.py _edges, bare_rim, margins`; `form.PREOP_STEP` 0.55 to 0.75): the preopercle's edge is a thin pale line with its shade behind it, as on a bluestripe snapper in the hand; the skin along both free edges has no scales (the gill cover's soft membrane, the preopercle's flange). Before, scales ran straight over the preopercle and it could not be seen in the game.
- A species' own notch in the preopercle: `record.skeleton.gills.preopercle_notch` (at, depth, width; `form.notched`). The bluestripe snapper has one (Iwatsuki, Fishes of Andaman Sea).
- Fin roots (`cage/near_fins.root_skin`): the skin's own scales, stripes, gloss and relief run out onto the roots of the side fins, the belly fins and the tail over a fifth of their length, read off the skin's near maps point for point. Where the sheet leaves the skin both pictures are the same, so there is no line. Both blind judges disliked this most. The scales reach the end of the tail's stalk now.
- The smile (`record.stylize`): the maxilla turns about its knob as one bone and keeps its shape. Lifted point by point it stayed bent down behind the corner: a frown over a clownfish's smile. Clownfish smile 0.95.
- An orange keeps at least half its way to the line toward red (`skin.RED_KEEP`): the clownfish's nose and back fin were still red in the game. The shade behind a gill cover on a dense pigment is the same colour darker, no red line.
- A band that runs on over a fin (`fins._run_on`): past the tail's root row its height is read in the stalk's own half height, not in the closing sections behind it; a clownfish's tail band had been drawn a fifth as high as it is and ended in a W. The skin is worn on a fin's root only up to a band's border (`near_fins._place_in`), so its dark line stays whole across the tail.
- The game draws the near level's fins with their own map at last (`creature_school_mesh.gd`, material `fins@near`; check S40). Both files call the material "fins", so the near fish wore level 0's 200 to 400 px atlas since the near map was made: smeared rays, and nothing of the skin on the fins' roots. Costs their maps' memory: 2 MB clownfish, 17 MB snapper, 67 MB trevally, uncompressed.
- Shipped: snapper r6_dec23, trevally r7_dec23, clownfish r4_dec23 (same triangle counts).
- Known, older than this: the trevally's skin crosses itself in a sliver in front of the eye (3 pairs at rest, since 22 Dec at least); next pull request.
- Tests: `test_cheek_bones.py`, `test_root_skin.py`, and in `test_head_form.py` and `test_living_skin.py`.

## Every fish's own marks move whole (23 Dec, fish thread)
- `creature_school.gdshader`: a mark is made wider or thinner by drawing the map along, toward the mark or away from it (`WHO_DRAW`), so its dark outline, its scales and its gloss go with the edge. Before, the pixels between the old edge and the new one were recoloured, and a dark outline there turned teal inside the clownfish's black lines, blue along the snapper's stripes, orange inside a white band.
- `creatures/maker/tests/test_own_marks.py`: the step on a small coat with the shader's own number: only the species' own colours, no fold, the outline still there; planted: the recolouring, and three times the draw.

## The lens stops at the picture's edge; clownfish in the key frame's poses (23 Dec, key frame lead)
- look/underwater_view.gdshader `lens_light`: a look past the edge of the picture came round from the other side (a screen texture repeats by default), which drew a strip of her orange suit down the left edge of the garden. Such looks no longer count. Only key frames and photos use the lens; it stays off in play.
- tests/test_lens.gd L1, with the old fault planted; in the nightly.
- tools/keyframe_fish.py takes the clownfish too (`snapper|clownfish`) and reads the eye's direction from the fish's own file; tools/keyframe_stage.gd gives the clownfish the clear eye dome.
- Garden, blind round 12: both judges prefer the game's picture to the Blender one, 7.5 to 6 and 7.2 to 6.5.

## Head, eye and fin roots after two blind judges (23 Dec, fish thread)
Scores against Nestaeric (flow/ceiling_scores/2026-12-23.md, one judge on both sets): snapper 44 (11 Dec) to 55, trevally 45 to 59. This entry is what they disliked most.
- The neck: the round head was held whole to the gill cover and gone 0.1 of the body behind it, a helmet from above. `form.CROWN_EYE`: it hands back from the eye's rear edge, where the skull's crest rises.
- Over the eye: `form.BROW_FROM`, one convex sheet from the swelling round the eye to the roof (the trevally had a crease of 68 deg there: ragged highlights).
- The eye's outline: `near.round_rims` and `eye.dome_mesh` lay the skin's edge and the clear dome on one even oval instead of the cage ring's 20 uneven corners.
- Side fins and the tail come out of the flesh: `near_fins.leave` finds where each ray really leaves the body (a snapper's long upper ray at a tenth of its length, a short low one at a third to a half); from there the web lies flat and the rays rise (`fins.RAY_FOOT`). One fixed depth for all had left a comb of spikes at the root. A ray is a ridge in the fin's skin on each face of the web (`fins.tube_mesh skin`), not a rod through it: no black slits.
- The iris: `eye_look.maps.strands`, fine strands from the pupil's ring outward in loose bundles, pale crests and dark valleys, the platelets a fine grain over them; a grey iris leans further to its silver's own gold (`ao_style` eye `lean`, `strand`, `grain`).
- A smile (`record.style.smile`) lifts the upper jaw bone whole: its rear end had stayed behind and the bone broke at the corner like a knee.
- Coat: `skin.margins`, the gill cover's pale rim and the dark gap behind it; marks stand over blood and bruise (no purple on a blue stripe); `skin.UNDYED`: what lies under the skin mottles an olive back and does not turn it to rust. The snapper's side fin is see-through again, as its photos say. `skin.HUE_HOLD`: blood under a dense pigment deepens it and no longer turns its hue (the clownfish's nose and back were crimson, the snapper's gold orange). `skin.orange`: drift, countershade and blood together never carry an orange over the line to red. The clownfish has its own published scale count (34 to 48; it wore a cousin's 21). `skin.seat`: the thin line round a white band moves by a quarter of its own width at most, so it stays one line over the long scales of the back (it broke into splinters there). The garden's judges: snapper `smile` 0.65 and pigment turned 4 deg to gold instead of 8 (it read as orange), clownfish 14 deg from red to orange (its coat's middle at hue 55, as the living fish; at 6 deg the game's water and light still drew it red).
- Seen in the game's own light: the pit at the mouth's corner darkened its whole faces, a hard-edged dark triangle (`maps.sunk_shade`: the shade runs out with the pit's depth). And two faults of "Every fish its own" in `creature_school.gdshader`: a white chin lies half way from yellow to blue by its colour alone and was read as half a stripe (a blue smear with one hard edge); the shade along the gill cover turned orange. A pixel now counts as a mark only where a mark lies round it, and skin paler than both ground and mark never does (`WHO_PALE`).
- Open mouths: `pose_head.CORNER_HOLD` 0.6 and `LINING_OWN`: sweetlips 86 places where skin cut skin, grouper 44, now none at their widest.
- In the game: snapper r5_dec23, trevally r6_dec23, clownfish r3_dec23. tools/fish_close.gd: the lens's near limit follows the fish's size (at 2 cm it cut an 8 cm fish's cheek open).
- Tests: `test_head_form.py` (neck, brow, eye outline, smile, iris), new ones in `test_near_fins.py` and `test_living_skin.py`, each with its old fault planted.

## A moon no longer shows through the water or a wall as a grey disc (23 Dec, "Perfect the lagoon water and light")
- Found by the ecosystem thread: under water at night a faint brown-grey disc hung where the second moon stood, even below the horizon. Root: the picture's finish (look/agx_post.glsl) graded every pixel in a moon's direction as the moon's own face, whatever stood there. It now asks first whether that pixel is sky. Test tests/test_look_film.gd F4: 51 of 255 off before, 0 now.

## The surface overhead is a soft mirror, over a calmer sea (23 Dec, "Perfect the lagoon water and light")
- Blind round 11 (both judges for Godot) named one thing first: the garden's surface overhead, "smeared, marbled, oily green swirls". It is the reef's own true image, but as sharp as in glass. Root: a level's "slick" calms every wave under about 2 m, and the finest ripples went with them, though those are what makes a real sea's mirror soft (a slick keeps a slope of about .05 to .08: Cox and Munk).
- New level setting "ripple" (AO_RIPPLE, lever ripple; 0 = as before, so the lagoon does not change): the slope of ripples too fine to be drawn. An image is drawn out up and down by twice that, and to the sides by that times the sine of the view, as on every lake. The mirror's picture gets blurred copies for it (look/sea_mirror_mip.glsl), made only when a level asks; each thing's light keeps its own way through the water, so nothing goes dark and no outline is left.
- Test tests/test_true_mirror.gd R3: a ball's image is drawn out by 5.5 degrees (should be 5.3), 2.2 to the sides (2.3), its light kept.
- The garden: "wind" 5 -> 2.5 with "slick" 3 -> 8, so waves of about 80 cm stand again while the swell under them is calm, and "ripple" .02 over them (.05 took the surface's own detail away: too much). Those waves are also what gathers the sun into soft bands on the sand; at "slick" 3 there were none left to do it, whatever "net" said ("net" .35 -> .9).
- "silt" .8 -> 1.3 with "clear" 2 -> 4: far things paler, near things untouched. The sand was burnt out (L* 95): "ev" .52 -> .32 with a sun a tenth stronger ("base" 1.1), so the shade goes deeper and the sand keeps its bands.

## The garden's shade is open and its sand cream, under broad calm ripples (23 Dec, "Perfect the lagoon water and light")
- Blind round 10 put the garden in Godot over Blender's, but both judges still named dark olive pockets in the left reef, grey-green sand and fine, busy ripples overhead. All cured with the level's own settings (world_dress/light/sunny_garden.json), no new code.
- "fill" .2 -> .6: the sky's light in the shade had been held at a fifth to fight the grey veil. The veil is gone (PR 510), so the shade gets its blue sky back: the left reef's darkest go from L* 30-33 to 33-36, Blender's 41-43. "ev" .62 -> .52 keeps the bright things where they were.
- "red" .5 -> .6, "cdom" .03 -> .0265: far sand no longer turns green before Blender's does. "film_blue" 1.16 -> 1.09: with more blue sky in the light the film needs less.
- "wind" 5, "fetch" 150, "slick" 3: a breeze from 150 km of open sea, its finest ripples calmed: broad, simple shapes overhead. "net" .1 -> .35 gives the sand back some of the sun's pattern.
- Found by drawing the light before the film three times (one setting changed each time) and mixing them offline; the game's own picture came out within 1 L* of the mix in 19 of 20 boxes.

## The reef seen from above the water stands once, in true turquoise (23 Dec, "Perfect the lagoon water and light")
- Corals near the lens showed twice, with a line between, and lit sand read grey-green. Two causes. The sea's top looked for the bed with a bent ray in a picture drawn with straight ones. And light under water was drawn as a diver's eye sees it, neutral, also for an eye in the air.
- Now each thing under water is drawn where its light really reaches an eye in the air (look/port_view.gdshaderinc 0.2.0, as in the aquarium), so the sea's top looks it up directly. Worst error of place 0.026 degrees, of a limit of 0.12. Reef cells and schools use it too.
- Seen from the air, the colour the water takes on the way down is counted again (WorldRoot.AIR_TRUE, AO_AIR_TRUE=0 = as before), with a photographer's part white balance (AIR_WHITE .8). 2.4 m of clear water over white sand turns turquoise by itself, no paint. By day only: dusk is a little bluer, night unchanged. It comes in over the eye's first half metre above the water: at the waterline she still sees as a diver, on both sides of the line.
- The far sand rode over the sea's horizon as a thin orange line, because the drawn sea is flat and the bed's lifted picture is not: it now sinks behind it (sea_seen_sink), 2 px at worst.
- With the lens at the water the bend grows from none to water's own over the first hand's breadth (12 cm), as one number for the surface and for all that lies under it (port_view sea_n). The first real picture at the waterline had shown why: the two disagreed there, and the sand was drawn as streaks up to the horizon.
- One lens, one white, whole: at the water the view from above also takes the diver's eye for red, the thin silt near the eye and the style's own cool tint, and leaves out the light the water sends up, which the haze already holds there. All of it goes over into the view from the air within half a metre. Before, the sand jumped from cream to turquoise across the line.
- The line where the water meets the lens: the drawn sea, the water under the lens and the film along the line each worked out the wave's height there for themselves, up to 3 mm apart. At 5 cm from the eye that is 75 pixels: the film ran beside its edge, and a thin orange line of dry sand showed between. One height for all three now (sea_waves sea_lens_over, waterline_post 0.3.0).
- With the eye a finger over the water a whole reef top some metres off is bent into one line right under the horizon, and in a wave's trough that line stood over the drawn sea in bright coral colours. It now goes down by as much as the lagoon's troughs do (6 cm, less near by, none from 25 cm up; sea_seen_sink).
- Test: tests/test_sea_view.gd V1 to V6, in the nightly set. Under water nothing changes: an eye under water never takes this path.
- Supersedes the bent march in look/sea_top.gdshader 0.11 (AO_SEA_VIEW=0 brings it back).
- A straight blue bar on the swimmer's horizon (thread "Make the reef look good from anywhere"): the sea bends down with distance as on a round planet, and did so for an eye under water too, so its far side, past 550 m, came down below the horizon. Now it runs level for an eye under it (look/sea_waves.gdshaderinc sea_bends). Largest step at the horizon 42 to 2 of 255. Test: tests/test_far_sea.gd.

## Reef test: no coral reaches the water surface (23 Dec, reef thread)
- tests/test_lagoon_reef.gd R1i: the highest drawn point of every reef colony and hand-placed coral stays 10 cm under the still water. Cause it guards against: in reef v113 (main until 22 Dec) 8 corals, one a sea fan, stood through the 2.4 m surface, which sliced their tops flat in the girl's pictures. Today's reef: highest 12 cm under, hand-placed fans 79 cm under. v113 fails the check, v119 passes.

## Reef: soft corals with pale stems and round florets (23 Dec, reef thread)
- tools/reef/kit/coral_kit.py: a soft coral's trunk is pale and glassy and the colour sits in its florets, as in the locked garden picture (vertex colours read from it: stems .82 bright, clouds .49; they were painted the other way round). 34 small round florets a cloud, was 24 lumps, at the same 12,000 triangles up close. Their second level keeps up to 7,800 (was 4,000), a young one starts with 64 % of a grown one's triangles, was half (kit_library.py SPARE).
- Tones: petal, mauve, salmon (now terracotta) and grape retuned, oldrose and orchid new (look/coral_tones.gdshaderinc). In the lagoon only soft corals and tubes wear these.
- Tube sponges have paler, wider rims.
- The same places in the level (rows soft_v119/grow_r2.json); library lib_garden7, cells v119.
- Supersedes: store reef/cells_lagoon_v8_v117, reef/lib_garden6.tar.

## The leather coral keeps its fur and its folds from afar (23 Dec, key frame thread)
- Both judges of the Godot garden: the leather toadstools read as "smooth, blank plastic dishes". Causes: past 2 m the middle level had no polyps at all; the fur on its skin faded to one flat cream; the skin kept the wet sheen of an anemone; and the edge was as thin as a plate's.
- creatures/soft/soft_life.py 0.5.0: a fleshy edge 10 mm thick that closes round, folds along it, 1,976 fine polyps near (936 before) and 481 in the middle level (none before). A polyp ends in one point now, which pays for them. Triangles 27,856 / 5,841 / 480.
- look/soft_life.gdshader 0.5.0: the skin between the polyps is darker and warmer, the fur's tufts stay visible out to about 8 m also along the skin, and fur has no gloss. adapters/godot/soft_life.gd: near level to 3.6 m, middle to 8 m (2 and 7 before). The other soft bodies are unchanged.
- The cap's colour in the test water moved by -1, +3, +10 (Lab), which puts it on the Blender garden's in the garden light by reckoning; the garden thread draws the proof.
- test_soft_life 0.4.0 measures the round edge, the folds and the number of polyps: 116 pass. Supersedes the leather files soft_v3_dec23 (kept; new ones in soft_v5_dec23).

## The garden key frame: 6 m of water, the snapper's own eye (23 Dec, key frame thread)
- Blind judges missed the water's surface overhead: at 9 m it is seen through 20 m of water. At 6 m the game's own rippled surface shows; the reef's crest stays half a metre under it. world_dress/garden_keyframe.json depth 9 -> 6.
- tools/keyframe_fish.py: the maker's newest snapper in the picture's poses (36 pieces), each eye with the frame its dome is drawn from; tools/keyframe_stage.gd gives those eyes the dome and its mirrored light, as in a school.

## The grey veil is off the garden, and large calm ripples stand over it (23 Dec, "Perfect the lagoon water and light")
- Blind round 9 was a draw. Both judges named the same two faults on ours: "a grey-teal veil over the whole picture" and no visible surface overhead.
- The veil: a table of brightness by distance beside Blender's picture showed our darkest shade 6 to 7 L* too light within 3 m of the eye, just what the haze of those first metres adds. "clear" (AO_CLEAR_M), metres: a level may ask that all its haze comes in with distance from the eye, as the lagoon's silt already did. An art choice, labelled so: water does not know where the eye is. Test: tests/test_clear_near.gd (a black board 2 m away goes from L* 29 to 11, the open water stays within 5).
- The surface: at 9 m it lies behind 20 m of water, so the garden thread moved the garden up to 6 m. Its ripples were fine because the lagoon's breeze has crossed only 1 km of water. "wind", "fetch" and "slick" give a level its own sea; 4 m/s over 20 km with the finest ripples calmed makes large calm patches. The drawn waves, their light and the currents under them all take it (test_level_light.gd T5). Nothing is painted.
- "film_blue" (AO_LOOK_FILM_BLUE) and "film_contrast" (AO_LOOK_FILM_CON): the film's white balance and contrast as a level's settings. 6 m of water leaves the sun yellower than 9 m; 1.16 makes white sand white again.
- Rays past the reef's edge now thin their silt near the eye as rays over the sand do (they skipped it).
- The lagoon asks for none of this.

## Reef: shade givers, no corals under the sand, rounder tube sponges (23 Dec, reef thread)
- tools/reef/garden_reef.py `shade` (0 = none and the reef exactly as before, 1 = every good place at the spacing tables keep in nature): table corals along the edges of paths and clearings, where their noon shade falls on the reef's front and not on open sand. `sun` = the level's own sun; crowns level, clear of hand-placed corals, 2.2 m of open water kept. `onto=<rows>` adds them to a grown reef and moves nothing else.
- `want` = places the level's author marks to lie in shade (point and radius): the grower looks up-sun from each for a natural seat, on a small stone head where the ground is too low (`stands` in the rows file), and says so when there is none. `view` = framed views that no crown or stem may enter. Sea fans, anemones and every other single coral over 0.6 m are never taken out to make room.
- The same grower reads a picture's ground: kit/garden_skin.py (scene pack to ground), kit/garden_rows.py (its corals as rows; what was added, as places for the stage).
- 2,217 of the lagoon's corals sat under the sand, on undersides of rocks it has buried: the check looked straight up and met only the rock. The grower asks the sand's own surface now; test_lagoon_reef R1h finds buried corals on the game's ground (game_ground.gd buried).
- Tube sponges: a slim foot, a full shoulder, fine ribs, mouths that lean outward (six to eight strong ribs had made square posts). Soft corals and tubes keep their second level 1.5 times further out or more (kit_library.py HOLD).
- Supersedes: store reef/cells_lagoon_v8_v116, reef/lib_garden5.tar.

## Shade gets the sand's light in full, and the garden's water is clearer (23 Dec, "Perfect the lagoon water and light")
- Two blind judges on the garden key frame: shade "reads grey-green", the water overhead is plain blue, yellows are acid. Three causes, found by drawing sun, sky, bounced light and the water's own light one at a time.
- Grey shade: a level's stronger sun ("sun": {"base"}) lit the sand but not the light the sand throws back up. Now all bounced light knows that sun (SunMap.base(), read by WorldRoot: sand, reef light, floor map, the water's lit floor). Test: tests/test_level_light.gd T4. A level at 1 (the lagoon) draws as before.
- Plain blue overhead: haze stood between the eye and the ripples. The sunny garden's water has less silt and less glow in it, so the ripples the sea really has come through. Nothing is painted into the surface.
- The garden is sunnier and its water turquoise: a little more of the sea's own yellow in the water ("cdom" .05) takes blue out of the light on its way down, so the sand warms and the open water turns from blue to turquoise by one cause. Less sky in the light ("fill" .2), a sun of 1 instead of 2.65, brighter sand ("sand" 1.3).
- Acid yellow: "film_strength" (AO_LOOK_FILM_SAT), the film's colour strength, as a level's setting. 1.13 is the locked picture's own, made for a paler light than the game's; the garden takes 1.0.
- The garden's gentle glow ("veil") is off again: beside the same picture without it, it only washed out the darks (garden thread).
- tools/stage.gd: every version of the light now draws the sand's own light again before it is seen (all but the first kept the first one's); the first version's levers are no longer laid over by the level; HDR=1 leaves the level's film out.

## Every fish its own (23 Dec, fish thread)
Gary: "the universal maker should also have a pass that gives each fish a unique slightly different look/personality. to avoid copy paste, and also to enhance emotion connection and storytelling", "coat work should also be included", "is there a way to compute this on the fly? like procedural".
- `core/m36_individual/individual.gd`: one whole number a fish gives its build (depth, belly, fins, tail), its coat (warmth, how strong its marks are, blush and bruise, where they lie) and its temperament (bold, lively, curious, each 0 to 1). No state, the same after a reload; a record can say any of it by hand (`school_node.by_hand`). Shared with the animals of the ecosystem levels.
- Drawn live from the species' one map, no texture memory: `creature_school.gdshader` `who_*` bends the marks, moves their edges (stripes thin, widen and break), and shifts warmth. The maker says what a mark is (`coat/skin.py own_range`: ground, mark, half its width, the map's run over a body length).
- Temperament drives the school: how near she may come and how curious it is (`school_sim` `nerve`, `keen`), pace, blinks, glances, how often it rows (`head_motion`).
- Side fins of a fish without a skeleton move from their hinge: a flick at a cruise, rowing in turn when it hangs, clapped shut in a fright (`head_motion.fins`, shader `fan_pose`, maker `swim_clip.fan_strokes`). `rig.ray_hold`: a ray turns as one rod from its own bone, so the root no longer creases.
- Snout: `form._jaw_plan` drew the lips out to a round arc wider than the photo from above (snapper: twice as wide 2 % behind the tip, a duck's bill). The arc's exponent now gives way until it lies inside (`JP_OVER`, `JP_P_SLIM`).
- `tools/fish_close.gd`: drawn with the game's own smoothing (TAA); `AO_CLOSE_WHO`, `AO_CLOSE_ROW`, `AO_CLOSE_FINS`.
- Tests: `tests/test_individual.gd` ID1 to ID4, school S38 and S39, `test_living_skin.py` (own_range), planted faults each.

## Skin in layers, fins built from rays (23 Dec, fish thread)
Gary: "Real fish skin has layers ... multitude of colors, reeling vein work and something like bruising", "Mucus", "Are you happy with the fish anatomy including fins" (no), "Check out older muscle layer work that was parked".
- `coat/skin.py`: what lies under the coat shows where the skin is thin (`thin`): blood at lips, eye rim and fin feet; `vessels`, one tree grown from the gill, the eye and the fins' feet, each as wide as what it feeds; `flesh`, the muscle map (from the parked muscle layer of 21 Nov: the jaw muscle's fan on the cheek, one W-folded block a vertebra); bruise tones and scale-to-scale hues that keep the coat's mean. Knobs: `ao_style` PROFILES `skin` blood, bruise, vein, flesh, plate.
- `cage/near_fins.py`: the near level has fins of its own. Rays are rods with a flared head that fork twice, the web hangs slack between them, spines are needles that stand clear of a saw-edged web. Weights and colours follow the card (`S`). The far fish's rays fork in the atlas too, with joints and a vessel beside each.
- `fins.margin`: rays end on one fair curve (over spines: the curve resting on their tips). Traced point by point, the outline dropped into some webs and climbed some spines: the snapper's jag, the angelfish's fin off its back.
- `form.CROWN_RUN` 0.06 -> 0.10 (the step across the nape), `record.full_snout` (an unread plan drew the snout in to a bill), `record.COVER_SHORT` (a drafted gill cover that stops short of the head's measured end is carried back: angelfish 3 % SL).
- Engine: `creature_school.gdshader` `relief_fill` (the scales' relief turns the water's light, not the lamps' alone) and `mucus` (a clear wet film: deeper colour, wet glints, a milky rim), near level only.
- Tests: `test_living_skin.py`, `test_near_fins.py`, planted faults each.

## Living skin and clear eyes for the bony fish (23 Dec, fish thread)
- Every coat now ends with one step, `coat/skin.py`: a pigment is deeper on the back and lighter below and its hue drifts slowly along the body, stripes are purest along their middle with deeper skin beside them, borders are crisp and lean round the scales. Flat patches of one paint are gone. The numbers are style A's (`ao_style.py` PROFILES skin). Test tests/test_living_skin.py.
- Up close, cheek, gill cover and nape carry small scales that end round the eye and on the bare snout; scales have darker pockets and each its own tone (`near_skin` cheek, pocket, tone).
- Fins: a ray is more of the fin's own pigment, not grey; marks on a fin lie in its rays; atlas 2048 px (was 1024); a yellow fish's fins stay yellow where the photo had green water behind them; a silver fish's blue fins take the hue of its spangles.
- Eyes: a clear dome with a moving highlight and a soft socket at arm's length, size and expression kept (check EY9, engine test S37).
- creatures/tracer/species_tracer/coats.py reads a species' marks off its own photo into grown layers; 21 specs in creatures/tracer/coats/.
- Warm cream belly, stripes with a fine edge, no grey plate on the cheek, no pale patch above the side fin, no violet thread under the gill cover. A small fish in the distance keeps its spots, stripes and eyes (`mark_bias`; the nightly made-vs-drawn check failed on it).
- The coat solver grows layers side by side and keeps its answers, so a repaint takes seconds.

## A school's step takes 40 % less time, and every fish swims as before (23 Dec, 60 fps thread)
- core/m31_school/school_sim.gd: fish of one grid cell share their list of fish round them, fish that can change nothing are turned away on one comparison, the startle test runs only in steps where somebody startles, and a step's random numbers are drawn as whole arrays (school_rng.gd). 300 fish: 14.4 to 8.5 ms on the cloud processor; 120 fish: 5.1 to 3.5.
- Same numbers to the last bit: positions, headings, speeds, startles and neighbours of three schools over 300 steps, with a girl, a predator, an observer and a rider passing, hash to the same value before and after.
- Why: below 30 frames a second the frame waits for the school's step. On the Mac the picture itself is still the slower part, so frames do not get faster from this alone.

## A level names its light: the sunny garden, its film and its true shade (23 Dec, "Perfect the lagoon water and light")
- Gary on the garden key frame in Godot: "Now godot looks reddish", "Color grading. Ensure the best version, balanced, and visible." Three causes. The sun's warm tint was laid on a sun already yellower than the locked picture's. Godot's AgX curve with colour strength 1.45 after it makes lit colours loud. And the light in shade took its colour from the sky straight up, deep blue, for the whole sky.
- A level's manifest may now say "light": "sunny_garden". That wears a ready set, world_dress/light/sunny_garden.json: where and how strongly the sun lands ("sun") and the water's depth, colour and finish ("water"). What the level says itself wins (WorldRoot.set_light, read by DressCell). The garden key frame draws its light only from world_dress/garden_keyframe.json (stage LIGHT=garden_keyframe).
- New water settings, each also a switch: "film" (AO_LOOK_FILM), the locked picture's own film in place of Godot's, by day under water: lit colours stay soft, shade keeps its colour (look/agx_post.glsl look_film, plans/look/dream_dec22/src/post.py); "film_ev"; "whole_sky" (AO_SKY_HUE_IRR), shade lit by the whole sky's colour, the true one; "fill" (AO_SKY_FILL), "silt", "red", "ev", "net", "net_to", "sand", "sand_slope".
- Drifting specks take their light from the sun map, so a sunbeam shows by the specks in it (look/sun_speck.gdshaderinc); "motes" and "motes_far" in a level's water set the near and the far layer.
- The garden names no bright "places" in its sun: they stand still and nothing in the sea makes them. Only the long waves gather the light there, up to 1.45 x, and the picture waits for the moment one passes over her and the snapper.
- "veil" (AO_VEIL), a gentle glow: water and lens spread a share of every point's light softly round it. No threshold, so it makes no light and nothing pops in or out (look/agx_post.glsl, on the bloom passes that were there). Off unless a level asks.
- Nothing changes in a level that doesn't ask: all of these are off or at today's value, except the specks' light where a level has a sun map (the lagoon).
- Tools: the stage's lever clock=<s> draws every version at the same moment of the sea; HDR=1 writes the light before the film, half floats, so films and mixes are tried in seconds. The stage draws at the size it is asked for (W, HH); it had always fallen back to 960 x 540. Tests: tests/test_level_light.gd, and tests/test_look_film.gd (the film on the screen against its own formula: 0.11 of 255 off at worst, no step where it fades in, the veil keeps all light), both in the nightly set.

## The film camera has a real lens; the key frame stage draws its depth (23 Dec, key frame lead)
- Gary, on the garden in Godot: "something feels off still". The depth pass showed it: detail behind the snapper was sharper (2.0 to 3.0, L* at one pixel) than on it, Blender's falls to 0.6 to 1.4 at every distance. With the lens ours is 0.5 to 1.3.
- look/underwater_view.gdshader: a lens by its opening and its focus (WorldRoot.LENS_MM, LENS_FOCUS_M; levers `lens`, `lensf`), before the anti-aliasing. Each look into its disc carries the water it has crossed, so far outlines get no bright rim; a sharp thing in front does not bleed. The sea's underside is drawn after it and keeps every ripple.
- Off in play (LENS_MM = 0): the same picture as before, no cost. For key frames and photos: 3 mm, focus .6 m = the locked garden picture's lens.
- tools/keyframe_stage.gd PASSES=1: depth in metres and the surface's direction, from the game itself (EXR).
- Supersedes AO_WATER_SOFT, AO_SOFT_FROM, AO_SOFT_OVER and the levers soft, softf, softo: Godot's own blur ran after the anti-aliasing and dotted thin outlines.

## Every open speed question in one Mac session (23 Dec, 60 fps thread)
- run_mac_session.command (double-click) and tools/perf_runner/mac_session.sh: speed, swim, parts, passes, garden key frame, picture, Performance swim, causes; the most important first, each kept as it ends, a stopped session goes on where it was. About 40 minutes. Supersedes mac_look_and_speed.sh, which was never run on a Mac.
- perf_runner `--scales`: each view again at other render sizes with mesh detail held, so Metal, which gives no GPU times, still shows whether a frame's time is in the pixels or in the processor and triangles.
- tools/perf_runner/garden_time.gd times the locked garden key frame at Quality's render size.
- perf_runner `--part-times N` hides the N heaviest drawn parts in turn, and all corals and all of the dress as a whole, each between two untouched runs; `--details 2,4` draws coarser mesh levels. Lever `game_steps` off = the game's own steps pause. Session step `cause` uses all three. Needed because the switch `lagoon_reef` never hid the corals (ReefCells), so no earlier Mac run had timed them.
- First session on the M1 Pro at this build (Quality, full screen): swim mean 42.4 ms, p99 94; Performance swim 31.5 ms; garden key frame about 61 ms.

## Ripples and shell sand on the lagoon's floor (23 Dec, lagoon floor thread)
- The lagoon's open sand gets low wave ripples across its swell, with fine pale shell in the hollows (tools/floor/lagoon_ripples.py, game_floor.py --ripples). None near rock, coral or grass. Pack lagoon_floor/v096_l051_ripples, supersedes v095_l051_p84.
- A floor pack can bring its own sun slope gain (floor.json sand_slope, ground_surface slope_k) and the width of its shell tile; floor_lab.gd now draws each pack in its own sand.

## Reef: tube sponges with lips, soft corals of florets (23 Dec, reef thread)
- tools/reef/kit/coral_kit.py: a tube's wall swells, narrows and carries soft ribs, its mouth has a rolled lip a little askew; a soft coral is solid clouds of small round florets on slimmer stems (after the locked garden picture); every small coral's tone wanders in soft patches along its paint ramp (`MOTTLE`).
- Polyp relief on branches, fingers and plates is full to 1.4 m, was 0.9 (kit_export.py CUPS). Far levels of soft trees may lie further off their fine skin, because the florets live in the normals (kit_library.py ROUGH).
- A soft coral's far levels come from simpler skins of its own (coral_kit.py soft_far, kit_library.py finish.far): clouds of eight big heads from 2 m, round balls from 5 m. Thinned from the florets they became sharp shards at 5 m.
- The same 12,787 places in the level (rows garden_v115/grow_n5.json); library lib_garden5, cells v116.
- Supersedes: store reef/cells_lagoon_v8_v115, reef/lib_garden4.tar.

## A red sea fan of thin branches, a deep blue-violet staghorn (23 Dec, hero corals thread)
- hero_fan.py 0.5.0: shape c, a whip-like fan whose thin branches end free; about a fifth of the cross ties close (`closed`, `ease`), and a side twig under 3 cm is left out. Its twigs hardly thin toward the rim (`fine`): thinner ones broke up in motion at 2 m. Deep red. For the fan close to the eye in the garden, where the net read as thick wire.
- hero_staghorn.py: way "iris", deep blue-violet, for the big violet staghorn. hero_table.py: lilac is bluer. Both now within 3 (Lab) of the key frame's mean paint.
- kf_fan_c_red_v210, kf_staghorn_b_iris_v209, kf_table_b_lilac_v209 with their near and far levels in the lock file. No level names them yet.

## The anemone's foot is a body: folds, plum, and the shade of its own crown (23 Dec, key frame thread)
- The garden lead: every judge named the big anemone's foot, "a flat crimson blob, like cut plastic". Three causes, all in the builder: the wall was a plain smooth drum; its shade was a painted ramp that knew nothing of the arms; and the shader lit every part of it to at least a third.
- creatures/soft/soft_life.py 0.4.0: the wall lies in soft folds (13 round the disc, no two alike), the light on each place of it is worked out by 40 rays through the crown of arms above, the arms at the margin hang out over the edge, and the paint is plum, not crimson. Same for the long-armed anemone.
- The darkest quarter of the foot in the game's water, Lab: 25, 45, 1 before, 11, 17, -11 now. In the Blender garden 15, 11, -10. The arms, and the other soft bodies, are as they were (SoftLife KINDS `wall`, only on the two anemones).
- Triangles: 39,964 / 5,664 / 906, right before the lens 87,360. test_soft_life 0.3.0 now also measures the foot's shade, the folds and the margin's arms: 108 pass. tools/soft_shot.gd has a camera `foot`.
- Supersedes the anemone files soft_v2_dec22 (kept; new ones in soft_v4_dec23).

## The garden stage draws her single hairs, and what swims stays out of the reef light's map (23 Dec, key frame lead)
- tools/keyframe_stage.gd: pieces named strands* wear girl_hair.gdshader and throw their own shadow; the clear dome over her iris (cornea).
- The picture's fish are marked as movers (SeaFloorMap.mark_mover), as in the game. Frozen into the sea floor map each was a roof over the reef's light and left a stale print on the floor.

## Real ripples for the garden picture's sand (23 Dec, lagoon floor thread)
- tools/floor/ripples.py grows low, rounded wave ripples as height: crests that fork, bend and wash out. A normal map can't do it here: the sun stands high under water, so painted relief changes the light by 2 to 3 % and fades out within 3 m.
- tools/floor/garden_sand.py lays them on the garden key frame's ground, whose own relief was lost when the pack was thinned to 60,000 triangles. The file is in project files plans/look/keyframe_in_game/sand_dec23/. Tools only: no level changes.
- Coarse shell sand gathers in the ripple hollows (garden_sand.py --lag, stage SAND=lag): the ground shader draws single pieces from one small tile (look/lag_grain.png, tools/floor/lag_grain.py) up close and the same share as an even tone past about 5 m. Off unless a mesh carries it: the game's own floor doesn't yet.

## Rocks hold up close: skin 3 (23 Dec, rock thread; Gary 02:57Z: "rocks look unfinished, textures does not seem polished")
- Cause in the garden picture: its seven Blender stones carried one colour every 3 to 13 cm and no maps, on the plain seabed shader. Cause in the lagoon: the coat was painted by one pattern and the relief came from another, and half of a rock's skin had no relief at all (tilt of the relief map, median: 0.0 degrees on the key rock, now 7.2).
- tools/reef_rock/skin.py 0.1.0: what settles on a rock gives it both its colour and its relief. Rose and violet crusts are plates a few millimetres thick with a lobed, pale, raised edge that grow until they meet; turf is a felt of puffs; rust sponge sits under ledges, ribbed young corals on bare lit stone; the bare stone has cups and pores in runs, most where it is shaded. More of each rock is bare, calm stone than before.
- tools/reef_rock/stone_in.py 0.1.0: a closed stone from Blender becomes a field and gets the same finish (stones_garden.json): same shape, same place (95 % of the old skin within 2 to 14 mm, finest where the camera is near), collision, half the triangles.
- Maps T_<rock>_{BC,N,ORM}3.png (dress_cell.gd SKIN). The big lagoon heads go from 1024 to 2048, the arch to 4096, so a texel is 5 mm or finer. Shapes, charts, collision and the corals on them are unchanged, but for the arch.
- tools/keyframe_stage.gd: a swap whose piece is a grown rock comes with its maps and the rock shader. Swap list: plans/rock/skin3_dec23/garden_stones_swap.json.
- The arch is v8_head_arch_g9 (same place in the layout, so the built floor stays valid): from the open sand its left foot read as a man's face, a level crease under two hollows (found by the floor thread). They have grown shut, by at most 13 cm; nothing else moved, seven of its 970 corals now sit up to 2 cm deeper. New record key `mend`, grow_head.py 0.3.0.
- Supersedes: v8_head_arch_g8; T_<rock>_{BC2,N,ORM}.png of the 23 lagoon rocks; finish_head.py closeup() and coat().

## Deep water stays steady as waves pass, and tanks have clear water again (23 Dec, "Perfect the lagoon water and light")
- The lead, on the garden: the open water behind the fish went from 46 to 58 L* within seconds. The broad sunbeams (look/god_rays.gdshaderinc 0.7.0) counted only the light a wave gathers, never the light then missing beside it, so every passing wave lit the whole water. Now beams and gaps both count: waves move the light about and add none.
- What a level's water had of that light is now a setting of its own that stands still: "haze" in its "sun" (adapters/godot/sun_map.gd 0.1.1; left out = 0.32 x waves, the share the beams used to add). The lagoon's open water keeps its colour: L* 50.6, a* -11.0, b* -34.6 for 50.3, -10.7, -34.8 before. With no haze it would be 42 and navy. An art gain.
- sun_map.gd also says how much waves of a given height, length and depth gather by physics: 0.2 for a 9 cm swell in 3.5 m waves over 9 m. The garden was tried with 0.4. The lagoon's 0.4 stays, an art gain (its true value is 0.1).
- Garden in the test box, 9 m deep, ten places in the open water over 10 s, the worst swing of one: 16 L* before (waves 0.4), 9.6 at waves 0.2 without haze, 11.3 with it, 2.7 with no waves at all. What is left is the beams passing, drawn three times stronger than true (AO_GOD_WIDE), an art gain.
- Aquarium: the lagoon's redone light (22 Dec) had put its silt into the tanks, a grey haze over everything, though its notes said tanks stay as they were. Indoors (WorldRoot.interior_lux) the water is clear again (scat_k 0.8, lagoon_share 0, the old light net). The display tank is the picture of before the redone light again (mean difference 0.1 of 255; it was 10). Check: tests/test_eye_water.gd E5, with its planted fault.
- tests/test_sun_map.gd U5: over 6 s of water the waves' beams add 0.005 m of light path (limit 0.1); before 0.72. Planted fault, all water lit 1.3 times: caught.
- tests/test_reef_light_world.gd: its sand now lies in the warm sun when the floor map looks at it, as the game's sand does, and it knows AO_BOUNCE_WARM. With the garden's warm bounce three of 15 spots read too blue only because the test's own sand was white; all 15 pass now, with and without.
- tools/stage.gd REEF=1 loads the kit its cells were grown from.

## Reef: larger families from afar, rounder soft corals, lighter near shadows (23 Dec, reef thread)
- Rock seen from more than 5 m (the arch, the far wall): gaps are closed from the edge of the family beside them and a colony there has a least width, so no lone specks that read as dirt (tools/reef/garden_reef.py 0.2.0: `speck`, `speck_from`, `touch`, `near_g`). 12,789 corals, was 17,191.
- Kit lib_garden4: soft corals have round heads, pale tips and deep stems; ochre tiers have a warmer foot; four new colours (petal, mauve, salmon, grape) and tools/reef/kit/drift.py, which sorts a soft coral bed into drifts of neighbouring tones. A far level never has more than 3/4 of the triangles of the level before it.
- A small colony at levels 0 to 2 throws the shadow of level 3 (reef_cell.gd _light_copy).
- tools/reef/build_cells.py: build_cells.gd with one process a cell.
- Fixed: kf_brain_2_v113 (the near left coral head) was in the layout and not in assets.lock.json, so a clean checkout drew nothing there. test_lagoon_reef R0b now checks every placed piece.
- Fixed: the bare slice's five test corals (brain, table, staghorn, finger, boulder) stood loose on open sand inside the garden. A layout's new "clears" names the pieces of the bare slice it replaces (game_root.gd _load_pieces; test_v8_default D5).
- A coral library is one file in the store: tools/fetch_assets.py unpacks a .tar named by "store" (one lock line and md5 a file, as before). lib_garden4 = 1 file instead of 603.
- Fixed: test_lagoon_reef could wait for ever at quit. A DressCell never freed the loaded pieces it copies its items from (234 meshes outlived the level), and the test quit with the reef alive. Nothing is left at exit now.
- Supersedes: store reef/cells_lagoon_v8_v114, reef/lib_garden3.

## Comb jelly and nautilus for the caves (23 Dec, key frame thread)
- Comb jelly, the glass animal at her hand in the dark hallway key frame: 4,794 / 1,206 / 304 triangles, see-through. Its rainbow is worked out from the angle of the light on combs that beat 5 times a second, so without light there is none. A hand makes it glow blue-green for a moment and it moves off. fish/comb_jelly.gd, fish/comb_jelly.gdshader.
- Nautilus, the second living fossil: 16,192 / 2,980 / 752 triangles, 18 moving hulls. Swims by jets, shell first, bumps into walls, shuts its arms, floats off. creatures/cave/nautilus.py, fish/nautilus.gd.
- fish/parted_animal.gd: what coelacanth and nautilus share (detail levels, joints, hulls on the skin). fish/coelacanth.gd now builds on it, unchanged in look and motion.
- Lantern sponge: clear glass that throws less light back, and a deeper amber, so it is gold on the screen and not wheat. Its lamp gives 2.8 (was 0.7), so it lights the sand a step away as in the key frame. Files v2 supersede v1_dec23.
- tools/cave_shot.gd ROOF=0.05: a picture under a roof of rock by day, the light SkyShare gives in a cave.
- In no level yet: the caves are built when Gary says so.

## A swim camera for clips (23 Dec, "Make the reef look good from anywhere")
- engine/godot/tools/swim_film.gd (new, tool only): the lens swims a line through the running lagoon and saves the frames, so moving things are judged moving. First clip: 12 m from the garden's far side to an outer island, no jump in the picture where detail changes (project files plans/look/roam/joined_051/swim_outward.mp4).

## The sea's surface mirrors what is really under it (22 Dec, "Perfect the lagoon water and light")
Gary 22:34Z: "What about the reflections are they physically correct too do they reflect what's underneath". They were not: fish and the girl were missing, and the reef was read from a height map seen from above.
- A camera at the eye mirrored in the sea's level draws the water world, what swims in it too, and each ripple's own ray is followed into that picture (adapters/godot/sea_mirror.gd 0.2.0, sea_mirror_effect.gd, look/sea_mirror_post.glsl, look/sea_under.gdshader). On by default; AO_MIRROR_PLANAR=0 = the height map's mirror.
- It is the parked mirror of 14 Dec, which lost for streaks and dark steps: it shifted the picture by the ripple's tilt instead of following the ray, and left out what moves.
- Cost: one picture at a quarter of the screen's width and height (it was two), every second frame (AO_MIRROR_EVERY), with a sun of its own whose shadow is one picture instead of four (AO_MIRROR_SUN=0 = the world's). None from the air, none when the picture meets no surface (looking down), none below 20 m.
- Supersedes look/sea_mirror_path.gdshader (deleted). Cameras other than the mirror's leave out render layer 20; the world's sun stands on layer 18.
- tests/test_true_mirror.gd: a moving ball's image stands within 1 degree of its true place, and goes with it; planted fault: the mirror camera off.
- tools/stage.gd: FISH=1 the layout's schools, GIRL=x,y,z,yaw her too.

## Lighter sun shadows far away, and from the big corals (23 Dec, 60 fps thread)
- ShadowCopy 0.2.0: a rock's shadow copy gets coarser with distance (it stayed at its near level however far off). Off by at most 3 pixels on a 1440 pixel wide screen, never by more than 25 cm.
- The big corals of the dress (staghorn, tables, pillars) cast from such a copy too, at most 12 mm off. Fans still cast themselves: they sway.
- Lever `shadow_copy_light`; checks SC5 and SC6 in test_shadow_copy.gd. Not timed on the Mac yet.

## No false shadow round the lagoon's edge, no ledge where its floor ends (23 Dec, lagoon floor thread)
- The seabed past the level (adapters/godot/reef_terrain.gd 0.2.0) cast its sun shadow from a coarser copy of itself. The copy hung over every dip and laid a flat grey shadow there: 5.7 % of the ground within 80 m of the centre, about 1,470 m2, on the lagoon's sand too. Every vertex of the copy now takes the lowest height round it, so it stands nowhere above the ground.
- That seabed met the level at a ledge of up to 43 cm. It now starts at the floor tiles' own rim (ReefTerrain.join), at their height (1 cm at most), and eases into the reef's shape over 8 m. Nothing of it lies under the lagoon's sand any more.
- tests/test_reef_rim.gd (RR1 to RR3), in run_all. The old code fails all three. Found by the swimmer-view thread, view 139.

## Living colour on the reef rock (23 Dec, rock thread)
- All 22 grown rocks and the arch wear a new coat: rose-cream stone in the sun, plum in the shade, with rose crust, violet crust and olive turf growing against each other in broad patches. At arm's length the stone between the corals was one flat grey-violet. Shape, collision, names and every coral on them are unchanged.
- The coat map is now `T_<rock>_BC2.png` (supersedes `T_<rock>_BC.png`; dress_cell.gd `COAT`) and holds the final colour, so the level's own tint on grown rock (GROWN_WARM, `coat_gain`) is gone. The arm's-length skin reads a third stronger.
- tools/reef_rock: a finished rock can be painted again without growing it (`batch.py --stage coat`, `install.py --coat`). The made-against-drawn check judges a grown rock by its coat map.

## The whole locked cave in grey, and a hall inside the Cathedral (23 Dec, open world caves thread)
- New test level sandboxes/grey_east_caves: the seven rooms of the 12 November cave that no grey level had (East Hall, Lobster Gallery, Heads Skylight, Sleeping Chamber, Curtain Hall, Lower Loop, Drowned Pillars). Test tests/run_grey_east_caves.sh.
- New sandboxes/grey_whole_cave: all thirteen rooms joined, no copy of the rock; tools/blockout/level_flyby.gd flies a camera through any grey level.
- New sandboxes/grey_hollow_cathedral: Gary's sculpt with a hall inside; the outside keeps its own triangles, cut only at two doors and five small light holes nobody beside it can see. Test tests/run_grey_hollow_cathedral.sh.
- Sunbeams through a cave's openings (adapters/godot/opening_shafts.gd `setup_holes`, "shafts" in a cave record); the lagoon's own shafts are unchanged.
- Both tests also measure transitions (light at most halves or doubles within 3 s) and rests (tests/rest_rule.py). A visitor's `scale` in a record is now used.

## Lantern sponge, and soft corals lit from the sand (23 Dec, key frame thread)
- Lantern sponge, the gold lamp of the dark hallway key frame (our own species): three grown shapes of woven glass, 9,956 / 1,456 / 264 triangles, solid. adapters/godot/lantern_sponges.gd: add(), grove() = one lamp a group, daylight. It fills by day, glows on after dusk and keeps a fifth through the night. In no level yet.
- soft_life 0.3.0, from two blind judges of the garden: the near-black foot of the anemone and under side of the leather coral came from one even light the shader gave them whichever way they faced; they now take the reef's own bounce, as sand, stone and fish do. The leather coral's glitter came from one polyp in three drawn three times as fat from 2 m on; its cap now carries all its polyps on the skin.
- Files: leather_toadstool v3 supersedes v2 (dec22).

## The coelacanth, a living fossil for the cave (23 Dec, key frame thread)
- creatures/cave/cave_life.py writes the star of the sunlit cave hall at three detail levels (13,672 / 3,064 / 682 triangles, 1.9 m), one material, 12 moving hulls. It is the animal of the cave key frame, built again for the game the way the giants are.
- fish/coelacanth.gd and fish/parted.gdshader: seven fins on their own joints, stroked as filmed on living ones (1.9 to 5.8 s a stroke, left and right opposite, chest fin with the belly fin across). It holds its place, looks at `watch`, turns its side to it, and stands on its head when asked.
- In no level yet: the caves are built when Gary says so. The picture version (project files plans/look/dream_dec22/src/exotic.py) stays for the key frame only.

## Anemones for a close eye (22 Dec, key frame thread)
- Two blind judges of the garden in Godot saw flat, five-sided tips and a hard purple shade on the big anemone. soft_life.py 0.2.0: an arm's end now closes over its own thickness, a round bead at every level, and the two anemones have a level for close by (10 and 9 sides at the end, 6 at the foot; 83,520 and 24,025 triangles) that SoftLife draws within 2.2 and 1 m. Further off the counts are as before.
- Arms let light through to each other: in the shadow map an arm is 55 % of its thickness (look/soft_life.gdshader shade_k). Rock still shades them fully.
- Files v2 of all five kinds in the lock file; they supersede soft_v1_dec22.

## Finer sea fans, a clear orchid one (23 Dec, hero corals thread)
- hero_fan.py: the net between the ribs is finer and thins toward the rim; two blind judges had called v206 "coarse wire netting" beside the key frame's. The rose fan is orchid: its red died in 5 m of water and left it grey-brown.
- hero_far.py: from 7 m a fan's twigs are flat bands in the sheet, not tubes: the same net for half the triangles (1,790 on the rose fan).
- Ten fans v208 with their far levels in the lock file, made to replace v206. The lagoon still names v206, so its picture does not change yet.

## Fins and tail that grow out of the body (23 Dec, fish thread)
- Fin bases had slipped back since 12 Dec: the style dropped the skin sheath, and a join fix of 22 Dec cancelled the soft foot of 5 Dec. A fin's foot now wears the skin's colour, stripes, silver and gloss, its rays rise out of it (maps.py RAY_RISE), and a side fin's facing starts as the skin's own (export_glb.py foot_normals).
- The tail stalk keeps its height and closes by thinning (form.py TAIL_END_H, TAIL_W_SOFT); it was pinched to a pointed stump lying on the fin.
- New checks JN1 (rays do not start at a cut line) and JN2 (stalk height), each with its planted fault, so neither can slip back unseen.
- Gills: arches and filaments behind the cover, lit as they are with the cover lifted (interior.py gills); they were a brown hole.
- Shipped again with all of this: snapper (lutjanus_kasmira_nemo r2_dec22), bluefin trevally (caranx_melampygus_nemo r4_dec22, supersedes r3_dec22), clownfish (amphiprion_ocellaris_nemo r2_dec22, supersedes r1_dec22).
- Teeth: fewer, less even. A black fish stays black all over. Under a roof of rock no noon light bounces off the sand onto the fish (water_roof).

## The first cave fish, and a golder snapper (22 Dec, fish thread)
- Light organs: a record's `light_organ` puts a glowing pocket on the skin (maker light_organ.py, export material `glow`), at every distance level. The game lights it (creature_school.gdshader organ_*), blinks it and puts a hushed school out one by one (fish/head_motion.gd light(), hush). Test S36.
- Flashlight fish (anomalops_katoptron_nemo r1_dec22) and glassy sweeper (parapriacanthus_ransonneti_nemo r1_dec22): traced from their own photos.
- Snapper warmed from lemon to gold, lighter fin tips (lutjanus_kasmira_nemo r2_dec22, supersedes r1_dec22): record.style `hue_deg` turns a species' own pigment, pale skin stays. A black fish is no longer developed to a white belly.
- tools/fish_close.gd: AO_CLOSE_DEPTH (the dark), AO_CLOSE_CROWD (the school behind it).

## White space in the grey levels (23 Dec, open world map thread)
- tests/rest_rule.py measures where a visit is busy and where it rests; every grey level's calm run now writes the data for it ("rest", once a second). It replaces the edge level's rule that something alive must be on screen every 14 s.
- Grey edge, round 2: bare slide of sand, empty blue before the whale, nothing along the wall but the falling sand; soft banks and no crack where the rock begins.
- A level with its own ground tells the water how deep it is round it (world_root.gd `set_level_depth`). Before, an eye above the lagoon's sand level (2.4 m down) saw an endless pale plain over deep water.
- Kit kind `fall` 0.2.0: solid grains with gaps. The see-through film of 0.1.0 was never seen, because the underwater view is drawn over everything see-through.
- tools/blockout/cave_thin.py cuts and thins a piece of the locked cave rock with every point on the cut pinned, so neighbouring pieces meet point for point. Grey home caves: the torn seam in the passage to the great hall is gone (0 of 145 edges met before, 145 now).

## The edge of the world in grey, and a better way to the Chimney (22 Dec, open world map thread)
- New test level sandboxes/grey_edge (tools/blockout/edge_level.py): a slide of sand past five stones to the Arch, over the drop, and into a hollow right under the spot where she stood; a leaning shaft brings her back up. Test tests/run_grey_edge.sh, 12 of 12.
- Grey low way, round 3: the plain ditch between the First Cave and the Chimney is now a sunny hollow with one lone rock, then a short dark door under two reef heads that grew together. L13 and L14 are new, L9 is measured anew.
- New kit kind `fall` (sand that pours over an edge; blockout/blockout_fall.gdshader). Visitors can wait until she is near (`call_m`, core/m08_wary/visitor.gd; off unless a level sets it).
- `bed` and `stone` moved from low_way_level.py to grey_rock.py, so both levels use one copy.

## Light in the grey caves (22 Dec, open world map thread)
- Under a roof the sun no longer shines through the rock: the shadow camera backs off 30 m there instead of the open reef's 1 m (adapters/godot/sky_share.gd; roofed test levels only, the lagoon is unchanged).
- Each opening of a cave lights its own room and fades with the way in (`fill`, `fill_m` of a pool in a level's cave record). Stand-in until each cave room has its light bake.
- Grey home caves: the mound under the skylight moved so that the sun's spot falls on the slope she sees first.

## The lagoon's final set: rocks, arch, outer islands, sand, and a dense coloured reef (22 Dec, reef thread; layout 0.5.1)
- The picture changes everywhere in the lagoon, toward the garden picture Gary locked as the style on 22 Dec. Layout 0.5.1 brings the grown rocks and arch (reef rock thread), 133 rocks in 30 outer islands (swimmer views thread), 16 hero corals (hero corals thread, fans v206) and the floor pack v095_l051 (floor thread). The four only work together.
- Reef v114: 17,191 corals (was 497) of 10 kinds in 10 tones, grown by tools/reef/garden_reef.py: families that touch, unlike neighbours, then the widest gap filled first by what fits it. Every outer island has one big leader. The arch's opening and its rim stay free, and no tip is nearer than 20 cm to the surface.
- Kit: tube sponges and soft coral trees are new; every coral has a fifth level (80 triangles); one shape wears any tone (paint ramp in the vertex alpha, look/coral_tones.gdshaderinc). Staghorns, tables and wall fans over half a metre are the hero corals' shapes (kit/hero_library.py).
- Reef cells: corals that rock hides from the eye are skipped, less is given outside the view, and young corals beyond about 3 m throw no sun shadow of their own.
- Corals nearer than a few metres throw the sun shadow of their simpler level 2, not of the full shape (reef_cell.gd _light_copy; AO_REEF_SHADOW_COPY=0 = as before): close to the reef the shadows took more triangles than the picture.
- Bars raised in test_lagoon_reef with the key frame lead's word quoted there: 700k triangles drawn (was 400k), 450 draw calls (was 350). Neither has been timed on the Mac.
- Supersedes reef v113 (cells_lagoon_v8_v113, lib_kit), floor pack v093_l0427, the bommies of 0.4.27, and layouts 0.4.28 and 0.5.0.

## A clear sky no longer looks cloudy in the water's surface (22 Dec, "Perfect the lagoon water and light")
Gary 22:08Z: "Water surface should be physically correct if there are no clouds then it should not look like there are clouds."
- The bright patches in the surface seen from below were invented: PR 455 tilted it with long waves of slope 0.3 that are not in the sea (AO_UNDER_GLIM, _SKY, _ROUND), to echo the locked garden picture's bright spots. Deleted, not turned down. Sky shows only where a real ripple turns inside the critical angle: none of it looking up less than 25 degrees, all of it from about 45.
- By day the ripples keep their full slope in the mirror (AO_UNDER_NEAR 1, was 0.7) and the round window of sky its own rippled edge (AO_UNDER_EDGE 0, was softened).
- tests/test_clear_sky_surface.gd holds it, with a steep swell as its planted fault. tools/look_box.gd: camera "window" (from below, up into the sky).
- The surface sends back the lit sand and the reef in their own light: turquoise over the lagoon's 2.4 m, blue where the water is deep. PR 455 had tinted it blue and dimmed it (AO_UNDER_HUE 0.7, AO_UNDER_SAND 0.8, AO_MIRROR_K 0.8, AO_UNDER_NET 0.8; all at their true value now). Gary, shown both, 22:36Z: "Turquoise for this scene would look good".
- Still short of a true mirror: fish and the girl are missing in it, and the reef in it is read from a map seen from above (flanks guessed, small corals lost). Next.

## Softer sea fans (22 Dec, hero corals thread)
- hero_fan.py 0.3.0 grows a fan as clear ribs from the foot with a net between them: openings longer than wide (108 on the rose fan, 139 before), twigs 1.4 times thicker (6.2 mm half width; 8 mm on the 2 m fan), corners rounded by the skin. Two blind judges had called the old ones "thin wire meshes, noisy against the soft reef"; a first try with even openings and no clear ribs read as trellis. Violet is lighter.
- hero_far.py 0.2.0: from 14 m and 24 m a fan is the same crown grown again as a coarser net of thicker twigs, not single lines.
- Ten fans v206 with their far levels in the lock file; they supersede kf_fan_*_v202, hero_fan_*_v202 and hero_fan_*_t90_v203. No level names them yet.

## The lagoon in the light of the locked garden picture (22 Dec, "Perfect the lagoon water and light")
On by default with the lagoon's light and air (AO_LAGOON_LIGHT=0 = all before). Each part names its own switch. By day, under water, in the shallows; dusk, night, the deep and tanks keep their look.
- One picture of the sun for everything (adapters/godot/sun_map.gd, look/sun_map.gdshader; AO_SUN_MAP=0): how much sun comes through the surface at each spot, drawn once a frame. Things, sand, the reef's image overhead, the light shafts and the windows of sky read the same picture, so a shaft ends in a bright patch on something. A level says where the sun lands in its manifest ("sun": base, waves, wave_m, places). tests/test_sun_map.gd.
- Light shafts are in: broad, soft, cut by rock and by what swims (AO_ROCK_SHADE). The dark hatching and the bright bar under the surface are gone (an ordered jitter the filter averages exactly; a shaft's contrast no longer fades in the top 80 cm).
- The surface from below: blue instead of green, its ripples crisp, the reef's image in it soft with the light net of the sand moving in it (AO_UNDER_NET; AO_UNDER_NEAR = how much of each ripple's tilt the mirror follows), and large bright windows of sky the long waves open where you look up at more than 6 to 19 degrees (flatter, any patch on a level surface is squeezed into a streak) (WorldRoot.UNDER; AO_UNDER_FACETS / SAND / HUE / SKY / GLIM, AO_MIRROR_FLOOR_E, AO_MIRROR_K). At sunset, under cloud, at night and in the deep the surface is as before.
- Shade is blue-violet and light, no longer teal: the water's own light a shaded wall looks out at was not counted (AO_REEF_WATER), and bounced light now loses each colour at its own rate (AO_REEF_RED gives back most of red's extra loss).
- The light net is clear on sand and stone near you and gone by 10 m, where the broad patches carry the light (CausticsMap.FAR).
- A lens's soft background for photo and key frame cameras (AO_WATER_SOFT=.04, AO_SOFT_FROM, AO_SOFT_OVER). Off in play: it took the ripples off the surface.
- Seen from above by day: the sun was still drawn about twice as orange as the clock says (its colour was converted twice, cured under water on 22 Dec), and the lagoon had neither the fuller colour nor enough light. Now the true sun colour (AO_SUN_AIR), the same finish as below (AO_FILM_AIR), 0.7 stops more light (AO_AIR_EV) and a blue instead of a grey sky (AO_SKY_BLUE 2.2, an art gain where the sky is pale, none where the air is deep blue by itself: the tone curve greys what it brightens). Limestone is pale, the shallows are turquoise. Sunset, grey days and night are as before.
- A level's manifest can name its own "water": depth, cdom, contrast, strength, warmth, eye, glow (WorldRoot.LEVEL_WATER; all optional, the lagoon names none). With its depth it gets the lagoon's light on its own sand down to 12 m: warm sand (the depth where the eye keeps red follows the floor), an eye used to the light on that sand (AO_FLOOR_EYE), ripples whole as far as the height of the surface allows. cdom is its water: .015 the lagoon, .05 the turquoise of the garden under 9 m.
- Sky windows open where the long waves crest, in rounder patches (AO_UNDER_ROUND=0: along their slopes, in strips).
- Fixed on the way: since the hero corals (#451) every mesh with plain UVs below 0 was taken for a coral's near bodies and its corners flew out as shards (the old lagoon table rocks in the school view). The near bodies now say so themselves (seabed_surface near_k, set by dress_cell).
- ART GAINS, not physics, each with its switch: sun patches 2.7 m wide (manifest "waves" .4; AO_SUN_WAVES=0; in 2.4 m of water they would need waves 25 cm high, the lagoon has 9), the shafts' strength (AO_GOD_WIDE 3; 0 = the true, all but unseen ones), the water's own light x .7 so that open water stays deep blue beside bright sand (AO_SUNNY_GLOW; 1).
- Look check: all 7 LC1 frames re-approved in the new light (project files plans/look_refs/locked_look/, before and after side by side; supersedes lagoon_light_A). LC3 green. LC2 31.3 (was 24.7): its planted fault, a fish 60 % dissolved, still had 13.8 and slipped over the limit of 13.5, so the limit is 22.5 now, midway as before.
- tools/stage.gd: a round piece of the lagoon, or single pieces, in the game's own light in about 5 minutes (trial rule T7). LIVE=file keeps it up and draws more orders at about a minute a picture.

## Fish that look at you, three stars rebuilt (22 Dec, fish thread)
- Eyes: near fish follow a swimmer within 2.5 m for a few seconds at a time and glance about otherwise (fish/head_motion.gd 0.2.0 look(), school node `watch` for a scene's target, shader eye_gaze). Test S35.
- Shipped with a close-up level each: bluestripe snapper (lutjanus_kasmira_nemo r1_dec22), clownfish (amphiprion_ocellaris_nemo r1_dec22, own record), bluefin trevally in its real colours (caranx_melampygus_nemo r3_dec22, supersedes r2_dec22).

## A fish mouth that opens like a real one (22 Dec, fish thread)
- The open mouth looked like a duck's bill: the upper jaw was tied to one point of the lower lip and hardly turned. Now the mouth's corner slides forward along the lower jaw, the upper jaw swings upright and out, a skin closes the side, and the throat drops as one bag from a hinge further back (maker pose_head.py, pose.py; tests test_the_corner_slides_along_the_lower_jaw, test_the_throat_bar_drops...).
- Heads move in the game without a skeleton: strike, yawn, startle, threat, curious look (maker head_clip.py, game fish/head_motion.gd), nearest fish levels only. tools/fish_close.gd AO_CLOSE_HEAD="feed@0.12" shows a moment.
- Shut lips lie round the snout; they stood on it as a flat shelf (face.py LIP_PROUD, FOLD). Teeth are stagger-grown, fewer and stouter in style A, and are drawn in their own ivory (they read a blurred copy of the dark throat).
- A species can carry its own art direction (record.style; the snapper's friendlier resting mouth, smile 0.4).
- Stripes thinner than the growth pattern's own scale broke into dots: a coat can now hold its lines on their measured course from end to end, with pointed ends and a dark margin (grow_rd.js prepattern lines_hold, lines_taper, lines_edge).
- A spiny fin starts with a short spine and the next ones grow (fins.py SPINE_FIRST): the first spine was the longest and the fin's front edge looked torn. Two joined back fins share one ray.
- The tail's skin runs out over the fin as a rounded tongue (form.py TAIL_LOBE); the body ended in an upright edge.
- The throat hangs from the jaw: it drops with it, goes a few degrees further as the mouth fills, and tucks back as it shuts (head_clip.py THROAT_LOOSE); before it hung down like a pouch after the mouth had closed.
- Fins can wear rims along their free edge and carry the coat's own bands (record paint.fins.<fin>.rims, run_on), and turn colour toward the edge (tip_lab). Coat stripes can be held to traced outlines. The clownfish (own ocellaris record) is the first to use them; the school has a "clownfish" record.
- Painted fish are as bright as pale skin, not as white paper (ao_style.py own card 0.8): a yellow back burned out in noon sun. A fin's edge colour keeps its own hue.
- A school has a mood (a dress manifest's `mood`, core/m31_school/school_species.gd): the fish in the lagoon's arch swam like a drill on the open sea habit; idling they are looser, slower and each a little their own way (test S34).
- Small reef fish (wrasse, sergeant major) go about their day close to level (pitch_max_deg 28, was 50): a lone wrasse stood on its nose in open water. New school species "snapper".
- The sun's shine on fish skin takes water's small step, not air's (cl_f0 0.012 on fish, 0.04 elsewhere as before): no hard white blobs.

## Big corals grown from scratch: staghorn, table, sea fan (22 Dec, hero corals thread)
- New makers in engine/godot/tools/reef/kit/: hero_staghorn.py, hero_table.py, hero_fan.py, hero_export.py (checks + game pieces), hero_far.py (four far levels built from the coral's own lines); hero_pillar.py is a draft.
- 2 m from the eye a staghorn's polyps are real shapes that rise out of the arm (<piece>_near.glb; look/coral_near.gdshaderinc, dress_cell.gd). Pieces without such a file draw as before.
- Pieces are locked but no level uses them yet; the reef thread's build places them. They supersede the kf_staghorn_*_v93/v109, kf_table_c4_v112 and kf_fan_*_v80/v81 pieces there.

## The final lagoon floor's builder (22 Dec, lagoon floor thread)
- Builder only: the picture does not change yet. The floor it made for layout 0.5.1 (final rocks and arch, 30 outer islands, hero corals) is in the store as lagoon_floor/v095_l051 and goes in together with that layout, its rocks and its corals. It replaces all 16 level tiles, 601,575 triangles more than they had, and supersedes v093.
- No loose broken pieces (game_floor --shed none): the locked garden picture has clean sand.
- Every face of a rock is sampled finer than the sand's grid. Coarse bottom caps were missed before, so the inside of a rock read as a roof and hollows opened in the wrong places. The sand now stops at the mouth of a hollow measured from the rock's real underside.
- The sand's noise is tied to the garden's place, so a bigger map keeps the garden's sand; the rim eases into the level's edge (from the swimmer-view thread). The domes of old coral have the rocks' grey-mauve tone.
- test_layered_floor LF2: a floor that replaces every level tile is held to the level's own rim, because no tile is left beside it.

## Reef rock grown from scratch: the tool and its pieces, not in the level yet (22 Dec, rock thread)
- engine/godot/tools/reef_rock/ grows every standing rock of the lagoon and its arch from one record each: masses that meet, joints that break blocks off, a coat laid by zones of light, its own collision, watertight. Replaces tools/lagoon_dress/rock_head.py, rock_form.py and rock_band.py for new rocks.
- In the store and the lock file: 22 rocks (*_g6, v8_bommie_T3_g22), the arch v8_head_arch_g8 whose left shoulder is a small island (g8 is g7 with paler, neutral stone and two alcoves closed above the water; under water the same shape), and the arm's-length skin T_Rock_Grown*. The layout names none of them yet, so the picture does not change; it follows in one step with the sand and the corals built on them (layout 0.5.x).
- A rock that brings a coat map (T_<name>_BC.png) is drawn with it: DressCell._baked_material, rock_surface.gdshader grain_shade_k (0 = as before), and one warmth for all of them (coat_gain, DressCell.GROWN_WARM). Rocks without such a map are drawn as before.

## Soft life: anemones, leather coral, pulsing coral (22 Dec, dream key frame thread)
- creatures/soft/soft_life.py writes five soft animals at three detail levels from one record each: magnificent anemone (39,040 / 5,664 / 906 triangles), long-armed anemone, toadstool leather coral, pulsing coral, and sun coral, which needs no sun and is for caves (Gary, 23 Dec). The key frame pictures use the same builder, finer.
- An arm is a curve that keeps its length, so it bends and never stretches. look/soft_life.gdshader turns each arm with the water's own current (WaterSway), makes way for what swims by (LeafMovers, when the seagrass thread's part is in), folds in when touched and opens again slowly. The far levels hold the same arms, so nothing pops.
- adapters/godot/soft_life.gd sets them (add, tick) with a firm foot to bump into. tests/test_soft_life.gd with two planted faults; tools/soft_shot.gd takes their picture in the game's water. In no level yet.

## A light whale and manta for the game (22 Dec, dream key frame thread)
- creatures/giants/giants.py writes the humpback (14 m) and the manta (6.6 m wide) at three detail levels: 18,672 / 4,228 / 920 and 12,920 / 3,330 / 918 triangles, one material each. The picture versions have 134,736 and 176,572.
- The skin was wound inside out, so the game drew the back where the belly should be when seen from below. Fixed in the builder; test_giant.gd now checks that every skin faces out (a planted fault is caught).
- After a fresh critic: the whale's tail runs smoothly into its flukes, the manta has a real open mouth, clouded skin, rough-edged shoulder patches, horns and a tail that grow out of the body.
- GiantSwimmer (fish/giant_swimmer.gd) puts that skin on the blockout rider: same path, speed, swim law and grab slots, now with hulls that move with the body in place of one capsule. fish/giant.gdshader bends and lights it.
- tests/test_giant.gd; tools/giant_shot.gd takes its picture in the game's water. Not placed in any level yet. The grey stand-ins stay for riding tests.

## Sand round the swimmer keeps its light (22 Dec, lagoon floor thread)
- The close-up sand grain was divided by its stored mean instead of the mean the shader uses, so sand nearer than about 1.5 m lost 27 to 37 % of its light and turned brown, with a faint straight edge where the grain fades in. world_textures.gd mean_grain; test_sand_grain (G1, planted fault).
- The lagoon's sand is Gary's #f0e1c0 again. Style A had drawn a cooler sand (f1e8d6) since 12 Dec, tuned while the grain fault browned the near sand.
- Floor generator 0.9.4: hollows under ledges 10 to 90 cm high stay open, the bank of sand stops at their mouth. The pack in the game is still v093; the next one, for the final rocks, uses it.

## Tools for outer islands, meadows and swimmer views (22 Dec, "Make the reef look good from anywhere")
- Tools only: nothing in the game changes. The layout they made (0.5.1: the final rocks, 133 outer heads in 30 islands, ground for 15 meadows) is in project files plans/look/roam/layout_051/; the floor thread builds the sand on it, then the reef thread the corals.
- tools/worldmaker/grow_islands.js: a tower never stands alone (it reads as a stacked cairn) and an island has at most one; it uses every head of the final rock set; where a rock stands in the layout more than once, the largest copy counts; the new heads are written behind the manifest's last item.
- tools/worldmaker/grow_meadows.js (new): the ground seagrass covers between the islands. rules.js --roam ... --meadows judges a layout with stand-in grass.
- roam_views 0.3.0 and rules.js --roam: "garden" is now the garden alone and "islands" its own zone. Before, the garden grew with the islands, so shares before and after could not be compared.
- tools/worldmaker/roam_level.js (new): empty views of a grey level, in 8 directions from every place.
- roam_shots.sh SAME=<earlier run> / AO_COH_ROAM="@<views.json>": the places of an earlier run once more, for the "after" of a layout change.
- tests/roam_check.py refuses masks with over 10 % of pixels in no class, and prints the colours of the locked look (project files plans/look/STYLE.md) as information.

## A sunnier lagoon with its full colour (22 Dec, key frame lead)
- Gary locked the look of a sunny, many-coloured garden picture (project files plans/look/STYLE.md). Against it the lagoon was half a stop to three quarters too dark and had half the colour.
- The dimming the noon lagoon got when the sun's colour was cured is gone (WorldRoot.SUN_EV 0.55 -> 0).
- AgX, the curve that turns light into screen colours, greys what it brightens and needs a "look" after it. The lagoon now has one: FILM_CON 1.4 (was 1.25), FILM_SAT 1.45 (was 1.02). In full sun, under water, in the lagoon only; the air, dusk, grey days, night and the deep are unchanged (tests/test_lagoon_finish.gd).
- AO_SUN_EV=0.55 AO_FILM_CON=1.25 AO_FILM_SAT=1.02 = the look before.

## The lagoon floor next to rock and under corals (22 Dec, lagoon floor thread)
- Broken coral: twos and threes in the lee of rock, each piece still a forked branch or a broken edge, a quarter buried (shed_rubble.py 0.5.0).
- A coral on open sand stands on a low dome of old reef grown by the rock maker, widest under the sand, knobs on its flanks (low_heads.py 0.2.0, coral_base.py 0.3.0).
- The sand answers every rock: a wide bank in the lee, a shallow scour on the current's side, a foot line that laps unevenly (generator 0.9.3). Why: tools/floor/FLOOR.md.
- The built floor adds 222 thousand triangles over the plain sand tiles (523 thousand before). Pack v093_l0427 supersedes v090_l0427.

## Fish at arm's length (22 Dec, fish thread)
- Every near fish was drawn as a far speck. creature_school.gdshader read the projection's y scale without its sign (it is negative in Godot 4), so from about 14 Dec (round A3) a fish at 25 cm got the far fish's blurred coat, flat mirror and broad highlight. Read with abs() now, as the other shaders do; school test S32 looks for a bare read in every shader. A fish under 80 px on screen is drawn as before.
- Maker: the head is one form (face.py: lips, gum fold, cheek, gill cover) and an export carries a near level (cage/near.py, fish_near.glb, 57 to 70 thousand triangles) that a school draws only for fish longer than 450 px on screen (school_node near_px, test S31). An export without the file draws as before.
- Maker: a fish that is no mirror keeps its record's own colours in style A (ao_style.own_colours); dark coats stay dark. The skin runs out on to a fin's foot with its silver. Folds are shaded by the form's own slope, in the skin's own colour.
- Maker: trace corners in the back and belly are smoothed (record.fair_outline), and a fish photographed with its mouth open gets it shut (record.close_jaw: damsel, angelfish, batfish, goby).
- Every species its own face: lips, jaw plate, cheek and gill line are read from the species' own photo (tracer faces.py) and written into its record; until now 28 of 29 records shared one jaw, scaled. A jaw may reach back past the eye (grouper), and a face sewn to a missing vertex stops the build.
- Nostrils are read from the photo where it shows them; a copied one that lay off the skin or on the lip is moved to where the read species wear theirs and says ESTIMATE. A stretch of back that a trace ran off the fish can be read again (cardinalfish).
- Style A draws a silver fish in its record's measured colours (back, spots, fins), not in one palette for all. Its coloured fins go out as pigment, so they keep their colour at a distance.
- A distant school keeps its pale bellies: the far share of the rough mirror was skipped whenever the near share was 0.
- tools/fish_close.gd: one fish at arm's length in the game's water; AO_CLOSE_SET turns single light terms off, one picture each.

## One Mac run, ready to start (22 Dec, 60 fps thread; rule trial T7)
- tools/perf_runner/mac_look_and_speed.sh: about 15 minutes on the Mac: the key view at 1440 x 810 to lay beside the cloud's, Quality's frame time in four views, the GPU time of each pass, and a 3 minute swim. Not run on a Mac yet.

## Mesh detail for the pixels really drawn (22 Dec, 60 fps thread)
- Godot picks a mesh's level of detail for the window's width, also when the 3D is drawn smaller: at Quality's 0.42 every rock, coral and shadow was 2.4 times finer than one drawn pixel. TestLevel.mesh_detail sets the threshold to one drawn pixel. At 2704 x 1696: key view camera 2.37 -> 2.18 M triangles, shadow 2.19 -> 2.02 M; garden view 1.53 -> 1.40 and 0.76 -> 0.71 M; no visible change. Full-size rendering (scale 1, most cloud pictures) is untouched. AO_LOD_RENDER=0 = as before; bench lever lod_by_render.

## What a new piece costs, from its own pictures (22 Dec, 60 fps thread)
- tools/coherence_shots.gd 0.10.0: AO_COH_PARTS=1 ranks what every part of a view takes to draw, after its picture, into the cost.json the run already writes.
- tools/perf_runner/cost_row.py adds a picture run's key view and garden view (seed 137, view 003) to plans/look/corner/COST.md and says whether it is dearer than the row above.

## The lagoon floor without stone sheets (22 Dec, lagoon floor thread)
- The limestone sheets and convex stones are gone. The floor is bare sand, the reef's own broken coral in the lee of every rock (tools/floor/shed_rubble.py 0.3.0), and a low heap of fused old coral under the 10 corals that stand out on open sand (coral_base.py). No outline is drawn: stone ends where it goes under the sand. Why: tools/floor/FLOOR.md "No more stone sheets".
- Rock feet belong to the rock pieces; the floor lays no stone against them.
- Hard pieces are drawn per 6 m square, so far ones coarsen and cull; the sand casts no shadow; hard pieces say so to Substrate; sand no longer stands steeper than its angle of repose.
- tools/floor_lab.gd: several floor packs from several cameras in one load of the game. Pack v090_l0427 supersedes v0811_l0427_r5 and v08_l0427_r4.
- All seven look references renewed, for this floor and for the cloud renderer's bounce light (below) at once: project files plans/look_refs/floor_bare_bounce/.

## The lagoon's light and air, redone (22 Dec, "Perfect the lagoon water and light")
On by default in style A as one set. AO_LAGOON_LIGHT=0 = the look before; each part also has its own switch. The surface seen from below and the light shafts are as before; a shaft now fades out within 6 m of the eye, so none stands in front of near things.
- Distance: the navy band is gone and sand stays warm to the far end. Roots: a fixed blue laid over far water on 12 Dec (AO_FAR_PAINT, now 0 in the lagoon, all of it kept in deep water), the open sea's grade by distance reaching into the lagoon (a camera balance x (.97, .87, 1.25) from 10 to 40 m and a stop of lift on far darks: a strong blue strip by day, violet at dusk, glowing at night; AO_FAR_TINT, now 0 in the lagoon, whole in the deep), water as clear as open ocean (AO_SCAT 0.8 to 1.6 = a clear reef lagoon; what is more than clear water is silt: it scatters every colour alike, so far water turns paler and not bluer, and it comes in over the first metres from the eye, AO_SILT_M 4, so near things keep their dark), two missing steps in the haze (AO_GLOW_EXACT; tools/lagoon_light_check.py), and half of the red a diver's eye gives back to things (AO_VIEW_RED 0.5; never to the water itself).
- Bounced light: the reef's own grid of light points (adapters/godot/reef_light.gd, look/reef_light.glsl) in place of Godot's SDFGI and SSIL, whose points stand 1.6 m apart in a reef 2.4 m deep. It knows every shelf and hollow of the reef: adapters/godot/reef_shape.gd takes one small look a frame, up and down from each layer of light points, when the eye has moved to a new map (12 m). With one top and one underside a column a hollow between two shelves got 3.5 times its light, and near rock looked grey. The screen AO and the grid count the same rock, so the darker of the two stands (AO_REEF_AO_SHARE). Seagrass is no solid to the grid: its leaves work out their own shade. Checked at 15 spots against path tracing (tests/test_reef_light.gd, test_reef_light_world.gd; the exact numbers: tools/lagoon_shade_exact.py). Scenes without a sea keep SDFGI. AO_REEF_LIGHT=0 = SDFGI.
- Deep water: the same water, and things in it keep the light they had (SDFGI added a glow of lagoon sand even over the open ocean; the fill now carries it, water_physics w_fill_ref).
- Sun colour: Godot takes a light's colour as a display colour and it was handed over linear, so the drawn sun at noon lacked 30 % of its green and 45 % of its blue, and paints read yellow. Fixed for daytime under water (AO_SUN_LINEAR), with 0.55 stops less exposure so lit sand keeps its brightness. In air, at dusk and at night the approved look stands until it has its own before and after.
- Built, off, each its own next step: the calm ceiling with the reef mirrored in it (AO_UNDER_LP, AO_UNDER_FAR / NEAR / EDGE / FOLD, AO_MIRROR_FLOOR_E=2; two blind critics preferred today's surface) and broad light shafts that rock can cut (AO_GOD_WIDE, AO_ROCK_SHADE).
- Tools: tools/look_box.gd (a lever on a stand-in reef in about two minutes), tools/water_lab.gd (many settings in one run of the game), one list of levers in tools/water_levers.gd.
- Found on the way: a stopped clock (pause, two pictures of one moment) took every fish out of the picture for good, 0 / 0 in the drawn turn rate (adapters/godot/school_node.gd; check S30 in tests/test_school.gd).
- Not measured yet: the cost on the Mac. SDFGI (about 5.5 ms) and SSIL go off; the grid comes on while the eye moves or the light changes.

## The sea is not drawn when it is out of view (22 Dec, 60 fps thread)
- The sea's mesh follows the camera and was drawn in every frame, up to twice, even when looking down at the sand (94 thousand camera triangles each time). SeaSurface now skips it when no ray of the picture can reach the waves (out_of_view: the frame's corners against a slab of 2 Hs + 25 cm round the still level). AO_SEA_CULL=0 = always drawn; bench lever sea_cull. tests/test_sea_cull.gd (SO1-SO3 + planted fault) in run_all.

## Test pictures in fewer drawn frames (22 Dec, key frame lead)
- tools/coherence_shots.gd 0.9.0: run it with --fixed-fps 5. The swim before the shots then takes 30 drawn frames, not 90; the simulation still steps at 60 Hz, and the views settle at 1/15 s a frame as before. Views that AO_COH_VIEWS leaves out are waited out but not drawn. In the cloud that is 4 minutes less a run and about 3 less for each view left out. Fixed views come out the same (median change 0 to 2 of 255 on rock and coral that did not change). Supersedes 0.8.0's --fixed-fps 15, which still works. No game change.

## Cloud renders: the bounce light is back (22 Dec, "Make the reef look good from anywhere")
- On cloud machines with the newer software renderer (line 2 of the Godot log: Vulkan 1.4.354) shade under ledges came out near black, and rock and sand lacked blue. The game was not at fault. The renderer filters 8-bit textures in 8-bit whole numbers by default, and Godot's bounce light (SDFGI) loses most of its light that way.
- Cure: export GALLIVM_PERF=no_aos_sampling. In an empty scene under an even sky, open sand goes from 0.032 to 0.751 and a wall from 0.007 to 0.245. The older renderer (1.4.335) also gains low on walls, 0.028 to 0.085.
- The render scripts in tests/ and tools/ set it, and WorldRoot prints an error when a cloud render starts without it. A real graphics card is not affected by the setting.
- In the reef (key view): the shaded rock wall goes from 35, 49, 51 to 55, 85, 94 (red, green, blue); the older renderer gives 45, 71, 81, so pictures judged so far were also somewhat too dark in the shade.
- Compare two pictures only when both come from the same renderer version and the same setting.

## Random swimmer views: wait test, cost per view, optional islands (22 Dec, "Make the reef look good from anywhere")
- coherence_shots.gd: AO_COH_LADDER="12,24,48" also saves each view after so many frames (has its light settled?); AO_COH_ROAM_ONLY="0,9" films only some of the drawn places; every run writes cost.json (triangles and draw calls per view, for the eye and for the sun's shadows). Tested: rock and sand are settled at 48 frames, not at 24. Use 48.
- roam_check.py no longer stops when a zone has no rock in any view.
- grow_islands.js --opt <name>: the new heads go in an optional group (AO_DRESS_OPT), for a trial on the same layout version.
- tools/roam_shots.sh: one command for lit pictures from places nobody has tuned on; it picks a fresh seed and logs it.

## The frame's cost, part by part (22 Dec, 60 fps thread)
- perf_runner --census by_part (tools/perf_runner/part_groups.gd): finds every part the level draws from the scene itself (rock heads, shadow copies, each kind of coral and reef colony, the built floor, seagrass), hides one at a time and counts its triangles and draws in the camera and the sun shadow. The old census needed a switch per part and could not see the reef colonies.

## The lagoon's swell is 9 cm, and the plants move in the water's own current (22 Dec, Gary's pick)
- SeaSpectrum.LAGOON.swell_hs 0.03 -> 0.09 m: one height for the drawn surface, the current under it, the girl, the fish, the particles and the plants. The swell keeps its 12 s rhythm. motes.gd reads the same setting instead of its own copy.
- AO_GRASS_FLOW is on (0 = the way back): seagrass answers the current slowly (it comes to rest over 3 s), sea fans nod and spring back sooner (0.7 s), hard corals stay still. New adapters/godot/water_sway.gd: one node hands the current to every plant material that joins it. tests/test_plant_sway.gd W6.
- The seven look references are renewed: waterline from above within 2.8 dE of the old ones, low views 3.5-5.9 dE in 2-3 of 480 blocks (a coral moved onto its rock, PR 425), school from above 3.5 dE (the surface moves).

## Corals keep their own colours at the foot (22 Dec, lagoon surfaces thread)
- The sand film meant for rock feet was laid over the lowest 12-24 cm of every coral, up to half of a small one: a brain coral read as a pale stone and the teal finger corals vanished. Sand now settles only where a piece stands on sand (DressCell.seat asks Substrate.is_soft at the seat). In the lagoon that is the loose coral rubble; all the living corals stand on rock. Rocks are unchanged. Rule agreed with the floor thread. tests/test_dress_cell.gd D8.

## The big rocks read their relief the right way round again (22 Dec, lagoon surfaces thread)
- Patches with straight, stepped edges on every big rock since the grey repaint of 19 Dec: the repaint wrote the files without tangents (the frame a normal map is read in), and Godot's run-time loader does not rebuild them unless asked. It made up a frame per vertex, on average 113 degrees off on head S14, so each map piece's relief pointed its own way. GlbLoader.load_scene(path, tangents) now asks for real ones (0.03 degrees off) for every piece drawn with a bake, and repaint_pieces.py keeps them in the file. All 12 v8 heads, the arch and the other baked rocks.
- tests/test_dress_cell.gd D9 (planted fault: the same load without asking, 90 degrees off).

## Rock heads cast their shadow from a light copy (22 Dec, 60 fps thread)
- New world_dress/shadow_copy.gd: each rock head DressCell places gets a shadow-only copy from the mesh's own LOD (worst error 35 mm), pulled in 0.2 of that error so it does not shade its own rock. The drawn rock is unchanged and casts nothing. 30 heads: 608,501 -> 148,099 triangles per shadow pass.
- Shadow triangles in the frame (cloud, main 11cbabb): key 1.82 -> 1.50 M, gate 1.69 -> 1.43, wide 1.62 -> 1.32, looking down 3.00 -> 2.57. The rest is corals, the built floor and the reef. No Mac timing yet.
- Same pictures: in five views 0.04-0.22 % of pixels move by more than 20/255, mostly on the sea surface and grass.
- AO_ROCK_SHADOW_COPY=0 = as before; bench lever rock_shadow_copy. tests/test_shadow_copy.gd (SC1-SC4 + planted fault) in run_all.
- tools/coherence_shots.gd 0.8.0: AO_COH_AB=<lever> shoots each view with and without a switch in one run; AO_DRESS_CAMS adds check cameras.

## Drifting particles on the game clock (22 Dec, look thread)
- The marine snow counted its own seconds from the moment it was made, while the girl and the fish read the water's current at the game clock (SimClock). The same wave passed them at different moments. motes.gd now reads clock.t, smoothed between ticks as the bubbles do, and stands still when the game is paused. Found by the surfaces thread.
- tests/test_marine_snow.gd MS6: a cloud made 10 s into the game shows the water at the game's time (off by 0.0 m; the planted fault is 0.22 m off).

## The reef measured from random swimmer places, and outer islands grown by rule (22 Dec, "Make the reef look good from anywhere")
- We judged the lagoon through a few fixed cameras, which see 39-66 % rock and reef. From random places in the garden the median is 18 %, and one view in six is empty (80 views, main c26a288).
- tools/roam_views.gd + coherence_shots 0.7.0: AO_COH_ROAM="<seed>:<garden|flats>:<n>" films places drawn from a seed instead of the fixed cameras (AO_COH_ROAM_KEEP=1: both). AO_COH_SCAN=1 draws class mask and depth only, about 1 s a view after loading. tests/roam_check.py names the faults per view: EMPTY, BARREN, FLAT, BLOCKED.
- Layout alone, about 20 s, no game: node tools/worldmaker/rules.js <manifest> <pieces> --roam <seed>:<zone>:<n>.
- Root cause found: the place stops at its last rock. Looking in, no view is empty; looking out, 42 % are.
- tools/worldmaker/grow_islands.js: patch-reef islands (a founder, then smaller heads down-current of it) that thin out with distance, keep the 3 m lanes, and stand in the approved pictures only behind what they could hide. On unseen places (seed 83, 80 views, two growths) empty views fall from 24 % to 6-8 %, flat ones from 41 % to 14-20 %. It writes a new manifest; the game's layout is unchanged until that wins its look and cost check.
- Judge each round on a new seed; a seed used for tuning is spent.

## Seagrass can sway in the water's own current (22 Dec, lagoon surfaces thread, off by default)
- AO_GRASS_FLOW=1: the blades answer the same current that carries the girl, the fish and the particles (LagoonCurrent), on the game clock, instead of two fixed sines. New core/world/plant_sway.gd + look/water_sway.gdshaderinc: the exact answer of a damped spring to each of the swell's 16 strongest waves, so nothing is stepped and nothing can jitter; a blade comes back to rest over about 3 s. Any rooted soft thing can use it. tests/test_plant_sway.gd (planted fault: no lag).
- The lagoon's swell height is one setting, WorldRoot.swell_hs (0.03 m; AO_SWELL_HS for a trial), for the drawn sea and the current alike.
- Trial style nemo_tile2: the blades narrow into the sand (they stood on feet as wide as themselves, seen from inside the meadow).

## The lagoon stops compiling the aquarium's enclosed-water code (22 Dec, 60 fps thread)
- look/water_box.gdshaderinc is empty by default; the first tank to register turns it into #define AO_WATER_BOX and Godot recompiles the shaders that include it. The tank tests, tank lamps and reflections, the net under tank lamps and the port view sit behind it. The game code calls the same names either way.
- Cloud waterline render (lavapipe, one run each): peak memory 15.2 -> 12.9 GB, time 34 -> 17 min. Same pictures: 'above' within 4/255, 'low' within 6/255 on 149 pixels where one school had drifted. No Mac timing yet.
- tests/test_water_box.gd (no tank / a tank enters / it leaves), run by tests/run_aquarium.sh. Closes HARD_PROBLEMS box-path-cost.

## The lagoon's swell keeps its period (22 Dec, lagoon surfaces thread)
- The 12 s swell swung over 35 to 46 s inside the lagoon, for the girl, the fish, the drifting particles and the drawn sea: the spectrum took the swell's wavelength from deep water (224 m) and its speed from the 2.4 m lagoon. A real swell keeps its period and shortens to 57 m. Fixed in SeaSpectrum.spectrum and its GPU copy look/sea_spectrum.glsl; the open sea is unchanged. LagoonCurrent also reads each spectrum cell at 5 points, since the swell's peak is narrower than a cell.
- Water at swimmer depth: 0.89 -> 1.52 cm/s rms, a wave every 10 s instead of 20. The drawn sea keeps its height (0.049 m) and slope (0.091). New check C10 in tests/test_lagoon_current.gd.

## Seagrass grows only on sand (22 Dec, lagoon surfaces thread)
- About one blade in nine of the lagoon's meadow stood on rock or in the air over it: a tile carries its blades' roots, and nothing asked what was under each one once the level had put rock there. Now each root looks down from 4 m above itself when the tile is planted; the first thing it meets must be sand, no steeper than 37 degrees, or that shoot does not grow (GrassField, stats.not_sand). In the lagoon: 1,470 of 12,847 blades removed, 205,552 -> 182,032 triangles. Any level, any meadow.
- One rule for "is this sand": new adapters/godot/substrate.gd (metadata from the world's own substrate record, else the collider's name). The shell beds now ask the same rule. A hard floor piece whose name holds "floor" must set meta substrate = "hard".
- tests/test_grass_planting.gd (rock head, slope, live terrain, no floor; planted fault: any ground).
- Trial switch AO_GRASS_STYLE=nemo_tile2: a younger, shorter leaf beside each blade (a fuller, darker base). Off until it wins a blind pair.

## Seagrass from the tiles' own blades (22 Dec, lagoon surfaces thread)
- Style A's meadow now draws each blade the dressing tile was built with (root, comb, length, bend, width, colour), as the Blender key frame does. GrassField had kept only the roots and planted 30 mm straps. New: tools/lagoon_dress/grass_blades.py (writes world_dress/grass_blades.json), the bend in look/seagrass.gdshader, tests/test_grass_blades.gd.
- Won blind against the straps in key, wide and gate, both runs (plans/look/v8/critic/critic_dec22_grass_floor_parity.md). 479,424 -> 205,552 triangles in the lagoon.
- Known: near blades flicker slightly more than the straps did, so watch it on a clip. tests/test_grass_jitter.gd now covers the tile blades' bend (it had started its stand-in girl 40 cm too low, fixed). Old grass: AO_GRASS_STYLE=nemo. Supersedes the straps (nemo G2) as the default.

## Style colour table off (22 Dec, look thread)
- Style A's screen colour table (style_a_v7c_warm.png, A29) is off by default. It was drawn to pull the picture toward v7c's palette when the light under it was wrong; on today's water it took the red out of the darks and turned shaded rock green. AO_STYLE_LUT=1 = the table back.
- Key at noon + TAA, median Lab a*, Blender r7ap / with / without: boulder shade -8.2 / -12.7 / -6.4, riser shade -8.5 / -13.2 / -8.1, shelf lip shade -9.5 / -13.9 / -9.7. Lit sand stays warm (b* 7.7 -> 7.1). L* moves under 1. Far water between the reefs turns bluer (rows 120-180 b* -21.7 -> -25.4, Blender -15.5): the table was hiding it; its cause is the missing horizon reflection, next.
- Blind pair against Blender: closer in key, wide and gate in both runs, preferred in five of six (gate tied once).
- Cost: one colour-table read per pixel less.
- Also seen above water: the sky turns from teal to blue (the table had pulled it too).
- Look check on main 11cbabb: all 7 LC1 refs re-approved (waterline above up to 3.4 dE, low view up to 6.9 dE, school 6.4 dE; lightness the same), LC3 green. LC2 18.1 (min 13.5), measured on main 3163eb7 with the mask film cut at 58 of 120 frames. Store: project files plans/look_refs/style_table_off/ (supersedes floor08_default/ and swell_period/).

## Fish maker: style A fins keep their rays (22 Dec, fish thread)
- The game trevally's fins were flat blue shapes: the maker paints every ray and its relief, then the style export shrank the fin atlas to 32 px, 10 texels across a 20-ray fin. The density was read by area, where a falcate fin's narrow lobe counts as dense. Now it is read on the fin the atlas serves worst, and each ray's spacing keeps 4 texels (ao_style.fin_size): 304 px for the trevally, about 100 kB more in the near model. Mip maps still melt the rays away with distance, so nothing thin shimmers. No new geometry.

## Fish maker: one skin where a fin leaves the body; wide coats build (22 Dec, fish thread)
- The body's coat and the fins were painted apart and met at a line: the tail stalk ended in a square cut of another colour (dE 20 to 47) and a side fin lay on the flank like a sticker. Now the skin takes the fin's own ground colour where the fin comes out of it (measured on the built body, not at the root line, which lies under the skin), dull as a fin, and runs back to the coat over a short way. Only the ground between the marks turns: spots, stripes and bars run on to the fin; the fin's foot is solid, not a film (maps.join_coat). Every species, every fin. Check JC1 (dE at most 5 at the line, planted fault: no join).
- Coats with a few wide bars or lines never finished (damsel, snapper, goatfish, butterflyfish: over 30 minutes each): a pattern 0.9 body lengths apart on points 0.0035 apart took 324 explicit sub-steps a step. Past 8 sub-steps the solver now takes Runge-Kutta-Legendre stages (coat/grow_rd.js SUPER_MIN), whose number grows with the square root of that; same marks as before (correlation 1.000 on spots), coats under 8 are unchanged to the bit. Damsel and snapper coats grow in under 10 minutes.

## Fish maker: back and belly fins have ray bones (22 Dec, fish thread)
- EXP-FIN-1: a back or belly fin only followed the spine, a stiff board in the swim clip (rubric 11 Dec, motion M-c 3/20). Now one ray bone per spine bone its soft rays are rooted on (rig.median_bones), hinged on the fin's base line. In swim_loop the soft rays lean out over the body by about 0.7 of the sway at their own root, an eighth of a beat later (between trout, Drucker & Lauder 2005, and bluegill, Standen & Lauder 2005); spines ride the trunk, and a ray two fins share stays shut. Check RG4 (planted fault: fins that only follow the spine). Bone budget P7 30 -> 44 (trevally 41).
- Schools swim without bones: the share and each vertex's distance behind its ray's root ride in COLOR_0 G and B of the fins, and creature_school.gdshader adds the same lean. Exports without the channel (all shipped today) draw as before; the trevally re-ships with the next maker lever.
- A pectoral whose insertion would not widen when asked was rebuilt for ever: the needlefish never finished building (fins.paired_sheet). Fixed; the board now also survives a stuck species.
- Open: the moorish idol fails RG4 (lean 0.24 under 0.35): its record files the streamer, a spine in life, as a soft ray.

## Lagoon reef v100: middle-size corals (22 Dec, reef life)
- cells_lagoon_v8 = v100: v098b + 16 colonies about 30 to 70 cm in mint, sage, teal, lilac and cream on the focal stack (5), the far-left rock (6) and the gate's left wall (5). Won the blind in-game pair on key, wide and gate in both runs. Six wall_whip meshes added to the lock. Supersedes v098b (store cells_lagoon_v8_v098b/).

## Reef kit: tapered pillar and tiered table (22 Dec, reef life)
- bake_kinds.js grows two more kinds from colony_v99.js: `pillar` (the maker's tapered cathedral_spire, flat seats only) and `tiered_table` (one large size on flat seats, two sizes on slopes). 12 meshes, added beside the 401 in lib_v8e; the v098b reef rebuilt with the larger kit gives a byte-identical GLB. Nothing uses them in game yet. Pack: plans/reef_life/lagoon_v8/lib_v8e_add_pillar_tiered.tgz.

## Reef tools: which colony covers which pixel (22 Dec, reef life)
- build_cells.gd --glb_rows <json> lists the colony behind every triangle of the reef GLB; tools/reef/cam_share.py casts one ray per pixel of a manifest camera against that GLB and the rock and gives each colony's true share of the frame. No game change. First use: Blender reef v077 vs game lock v098b in the key view, 7.2 % vs 5.4 % of the frame (project files plans/look/keyframe_parity_dec22/reef_diff_v077_v098b.md). It replaces the ellipsoid estimate of 20 Dec, which had the order the wrong way round.

## Open-ocean water on the lagoon's haze terms (22 Dec, look thread)
- The deep water (w_deep_o: no floor under the ray; w_unified: the eye below the neutral layer) and the schools' own fog kept the old scatter lobe after the lagoon's haze went delta-Eddington. At depth the sun's lobe widens to nearly even, so the old terms scattered the whole b sideways while their loss still assumed 90 % stayed forward: a double count that grows with depth. Now one set of terms everywhere (w_c_obj, w_b_glow). AO_GLOW_DE=0 = old.
- Level seen at noon (stations_look_deep, top 200 rows, mean rgb): 100 m 0/34/82 -> 0/29/75, back on the level approved before the lagoon change (0/29/74); 250 m 0/16/52 -> 0/12/40, darker by Gary's pick on 21 Dec ("Ship the fix (250 m darker)"), which replaces his 28 Nov level there; 400 m unchanged (black). One open-sea gain cannot hold both depths (2.6: 100 m +17 %, 250 m still -13 %), so sea_open_gain stays 2.
- Cost: none added (the same arithmetic).
- Look check: LC1 moves 0.00-0.06 dE against the current refs (nothing re-approved), LC3 green, LC2 16.7 as before (min 13.5) once the test film below was fixed.
- LC2 first read 12.6. Not the water: school_film.gd took the camera's aim from sim.metrics() while the school's step was still running on its worker; in the mask run that read hit a half-written array, the script errored and the camera drifted off the fish. Fixed at the source: SchoolNode.metrics() waits for the step in flight (nothing drawn changes) and the film uses it.

## Coherence shots at the mean sea level (22 Dec, key frame lead)
- tools/coherence_shots.gd 0.6.1: the sea is pinned at its mean (2.400 m), as lagoon_shots, surface_shots and the offline key frame do. At noon on the start day the tide had it at 2.558 m, which put twice as much of the arch's upper wall under water in the key view. AO_TIDE=1 follows the moons again. Frames before this change are not comparable at the surface. No game change.

## Floor mirror at its true energy (21 Dec, look thread)
- The surface's underside mirrors the lit floor by total reflection (the Blender ceiling's turquoise band at zero scatter). Style A dimmed that image x0.4 and pulled its hue 60 % toward the water's glow, and where a mirrored object met the ray it multiplied the object's own light by 0.4 while its glow was already cut to the short path in front of it: a dark slab. Now the open mirror (glow over the open path + the far floor at its true radiance) and, where the floor map's floor met the ray, that object's true reflection. Style A default (WorldRoot.MIRROR_FLOOR_E); AO_MIRROR_FLOOR_E=0 = old.
- Key at noon + TAA vs main 70f295d: display luma p2/p50/p98 .203/.452/.827 -> .203/.480/.827, darks 2-8 m unchanged (.272), top water .394 -> .473, water mean rgb .109/.413/.491 -> .158/.462/.519 (turquoise). Linear top water band G/B over lit sand .218/.331 -> .339/.411 (Blender r7ap_inf .330/.411). Blind pair gfe399 (key, gate, wide, player) won player and wide in both label-swapped runs, gate 1-1, key tie (record plans/look/v8/critic/critic_gfe399_floor_mirror_energy.md).
- Cost: arithmetic only (one extra w_glow call on the underside, no texture, pass or loop).
- LC1 look refs re-approved in this change (all 7 frames, ALL GREEN): school_above 0.00 dE, waterline 0.02-0.30 dE against the last refs. Store: project files plans/look_refs/mirror_floor_e/ (supersedes glow_de_b04/).

## Water haze: delta-Eddington lobe, clearer water for style A (21 Dec, look thread)
- The water's glow credited the sun's whole forward-scatter peak (Henyey-Greenstein g 0.9: g^2 = 81 % of the scattered light within a few degrees of the beam) with the lit sand across a half-space. Against an exact single-scatter integral (tools/glow_exact_check.py) that ran 1.7x on a level open ray and 3-4x next to dark rock: a veil over near shade and rock. Now delta-Eddington, the standard split for strongly forward water: the peak (f = g^2) stays on the ray (objects and glow lose light at a + b(1 - f), not a + b), and only the broad rest scatters, with g' = g/(1 + g) = 0.47 for the sun's phase and the up/down weight. The same terms in every water path (geometry fog, lagoon water rays, sky window, sea from below and above, bubbles, snow, creatures, lamp). AO_GLOW_DE=0 = old lobe.
- With the veil per unit scatter about 1/6 of the old lobe's, style A's water goes to b(550) 0.04 (scat_k 0.20 -> 0.80): the clearest Case-1 open ocean (0.044, Morel & Maritorena 2001, Chl 0.05), still clearer than the reef range 0.09-0.27. AO_SCAT=0.2 with AO_GLOW_DE=0 = old.
- Key at noon + TAA vs main 68aea45: display luma p2/p50/p98 .198/.450/.828 -> .204/.453/.827, top water .378 -> .394; linear water bands greener (G +18-35 %, G/B .66/.62/.59/.64); shade under shelf / bommie over lit sand .099/.118 -> .099/.110. Blind pair gde (key, gate, wide, girl) won 4 of 4 views in both label-swapped runs (record critic_gde_delta_eddington.md).
- Cost: arithmetic only, a few multiply-adds per water call on uniform values (no texture, no pass, no loop); per-frame cost unchanged within measurement.
- LC1 look refs re-approved in this change (all 7 frames, LOOK_REFS_UPDATE=1 tests/run_look_check.sh, ALL GREEN): against the 68aea45 refs school_above 3.48 dE (1 of 480 blocks), waterline 0.96-1.41 dE. Store and before/after: project files plans/look_refs/glow_de_b04/ (supersedes 68aea45_haze_drawn_floor/).
- Open ocean (w_deep_o, w_unified: floor deeper than 20 m or eye below the neutral layer) keeps the old lobe for now; the lagoon frames don't use it. Next lever there.

## LC1 look refs re-approved on main 68aea45 (21 Dec, look thread)
- All 7 LC1 frames (waterline above/low_behind x3 + school from above) re-approved with LOOK_REFS_UPDATE=1 tests/run_look_check.sh after PR 397 (water haze lit by the drawn floor). Against the old refs: school_above 5.62 dE, 8 of 480 blocks (over the 3.0 limit); waterline 1.4-2.5 dE, 0 blocks (under it, re-approved with the rest so the refs share one build). LC2/LC3 and the planted faults green. Store and before/after: project files plans/look_refs/68aea45_haze_drawn_floor/.

## Water haze lit by the drawn floor (21 Dec, look thread)
- The water's sand bounce (w_glow's upwelling, w_fill's floor light, w_floor_nits, the GI sky's lower half) used the 13 Nov model sand (WaterOptics.SAND 0.55/0.52/0.45), ~30 % darker and greyer than the lagoon's painted sand. Now the drawn sand, wet as drawn (WorldRoot.bounce_sand: FAR_SAND wet). AO_SAND_TRUE=0 = old.
- The glow's sand bounce (about 3/4 of a level ray's in-scatter) took the model's flat floor light, a white sun on a flat plane. The drawn lit sand gets R/G/B 1.0/0.68/0.51 of it (diagnostic stripes on the key: the drawn sun carries the sun's colour, the light tint, the relief and its shadows), so the haze ran 1.44x (green) too bright against the floor. Now the floor map's mean drawn radiance (SeaFloorMap water_floor_mean, as sea_bathy_sand already uses), carried to depth: haze and floor are lit by one light. AO_GLOW_FLOOR=0 = old.
- Key at noon + TAA vs main b59e780: display luma p2/p50/p98 .212/.458/.828 -> .198/.450/.828; water bands greener, G/B .55 -> .71 at the top (Blender r7ap ceiling .80); shade under the shelf / bommie G over lit sand .109/.129 -> .099/.118 (ceiling .118/.129).
- tools/glow_exact_check.py: the glow's in-scatter against an exact single-scatter integral. The glow's half-space lobe is 1.7x exact on a level open ray and 3-4x next to dark rock (its forward peak credited with lit sand); delta-Eddington is the next lever (plans/look/engine_gap_dec19/STUDY.md).

## coherence_shots 0.6.0: fixed views lit from their own camera (21 Dec, look thread)
- The shot tool held the world with SceneTree.paused, which the game never uses. That stopped every node's _process and _physics_process, so each fixed view (key, gate, wide, school) was drawn with the camera-following state left at the girl's eye: WorldRoot's eye (sky_eye, eye floor depth -> the eye's water optics, eye wave, deep eye, exposure adaptation, the half-res god rays' start), SeaSurface's floor-map window, MoverShade's map, GodRayCards, motes. The lit frame now runs under the game's own pause (SimClock.paused, as the Options menu, plus FftSea.hold); mask and depth frames still freeze the tree. Key at noon with TAA (as pairs run): 0.3-2.8 % px change (the first figure here, 71 % px and bluer shade, came from renders at the default hour 10.5 without TAA: wrong, corrected 21 Dec). Every fixed-view baseline before this carries the girl's-eye state: re-baseline.

## LC1: re-approve the school-from-above look ref on main f1857bd (21 Dec, key frame lead)
- Nightly LC1 school_above_f0060 moved 6.07 dE (179 of 480 blocks) against its 18 Dec ref (268d9fc; the 20 Dec re-approval, PR 386, renewed the waterline refs only). Rendered 7 commits against the old ref: 268d9fc 0.01 (reproducible), 376 0.06, 381 clearer water 2.65, 382 sky hue 5.72, 393 full shallow haze 6.07. All three changes won blind pairs and are intended: the water reads clearer and the far sand bluer-hazy. Store plans/look_refs/f1857bd_school_sky_haze/ (frame + before/after, new on the left). Supersedes plans/look_refs/268d9fc_style_a_default/school_above_f0060.png.

## Lagoon reef crown v098b (20 Dec, reef life)
- cells_lagoon_v8 relocked v095b -> v098b (store assets/world/reef/cells_lagoon_v8_v098b/). The upper shelf round the key focal loses 9 small pieces whose cast shadows blotched the lit shelf top (staghorns 975/978, leathers 972-974, sponge 977, two crust chips). The vases beside the orange plate go darker blue at base size, the staghorns left of it teal, and the ledge table blue (was sage, which reads yellow in sun). The tall pale whip, the crown's vertical, stays. Blind pair gc098b won key and wide in both label-swapped runs (plans/look/v8/critic/critic_gc098b_crown.md). v098 (vases enlarged, whip removed) lost. test_lagoon_reef PASS (R0 0 unlocked, drawn 279k, 312 calls).
- build_cells: the --reseat option (off) only moves upright colonies onto ledge tops; --dropped_out lists the colonies the rooted-foot check drops.

## Style A shallow haze at full strength (20 Dec, look thread)
- WorldRoot: the lagoon (shallow) end of the water_fog_k lerp is 1.0 for style A too (was 0.75, set in style A rounds A1/A3). The 0.75 was an art dial with no physical meaning; it dimmed the far water band, key horizon 0.075 of lit sand vs the r7ap ceiling's 0.28. Engine-gap study measure: the rest of that gap is half the rig's scattering (SCAT 0.2, kept) and the missing total-reflection mirror term (next lever). Blind pair gfogk won key, wide, gate in both label-swapped runs, girl tie (plans/look/v8/critic/critic_gfogk_fog_k_shallow.md). Key L* p2/p50/p98 22/49/85 -> 25/50.5/85 (ceiling 23/50/81). The deep end (AO_FOG_K 0.5) is unchanged.

## lagoon_v8 0.4.26: key foreground staghorn size (20 Dec, key frame lead)
- Item 33 (N1 staghorn, brief KEY fg) s 1.6 -> 2.1. Its intent is a ~1 m silhouette (v0.4.9); the v105-v109 coral chain swapped in a 0.5 m wide piece, so it drew 0.8 m (the ceiling's stand-in draws 1.3 m). In-game blind pair gfg21 won key+wide in both label-swapped runs (plans/look/v8/critic/critic_gfg21_fg_staghorn.md). Generator plans/look/v8/layout_v8.py updated.

## LC1 waterline refs re-approved (20 Dec, key frame lead)
- assets/look_refs wl_above_0-2 + wl_low_behind_0-2 re-approved on main b77b31e (nightly 8412cd4 RED: 34-37 delta E). Intended changes: lagoon_v8 default dress (near rock in wl_low_behind), girl teal suit, coral swaps, clearer water (381), sky hue (382). Store plans/look_refs/b77b31e_v8_default/; before/after look/v8_status/lc1_waterline_reapprove_dec20.jpg. School ref unchanged (nightly passed it). LOOK CHECK ALL GREEN incl. planted faults.

## Dress seat order (20 Dec, key frame lead)
- DressCell.seat(): items with seat "hard" are seated after every other item. In manifest order a colony listed before its rock or knoll seated on the rock's unseated spawn, then the rock moved (lagoon_v8: the colonies on the two small N1 knolls, the orange plate, the ledge table, the tan dome). Blind pair gseat won 3/3 views both runs (plans/look/v8/critic/critic_gseat_seat_order.md). Test D6b (test_dress_cell) fails before, passes after.

## Unreleased: level design R22, sediment settles on the Outer Wall (18 Dec)
- World Maker writes rock-mesh/3: per vertex, 0 under rock or 128 + 127 x pond (mean field in a 1.5 m cube: flat tops ~0.5 keep their film, convex crowns shed it, ledge backs and hollows gather it). TerrainPaint 0.6.0 rock_paint/rock_cover take pond; RockPieces 0.3.0 reads /2 (caves, old rule) and /3. Fixes the "sliced caps" (a sand disc on every round crown, Fable r22 review). Blind vs R21: 5 of 8 (won crest_down and from_blue both runs, lost along_north both runs). Geometry unchanged.
- Outer Wall plate lips lever (rock.wall.grow.framework.lip) added, off: lost blind. Wall camera r09 crest_down for the look thread's depth ramp.
- Store assets/world/island_r22 (island.json, rock_wall.bin). Supersedes island_r21 for those two files. Notes plans/level_design/r22/notes.md.

## Unreleased: aquarium sandbox round 2 (11 Dec)
- Aquarium (S1): a great window hall dressed with lagoon rock, coral, seagrass and the shared sand; a second space, a close-up reef display behind float glass with its own shoal; named shots (AO_AQ_VIEW).
- Light inside enclosed water (shared shaders): lamps over a WaterVolume reach in dimmed by Kd with the light net; the water's scattered light is the ambient inside the box; the surface seen from below is total internal reflection of the tank with moving ripples (replaces the flat-band stand-in).
- DressCell reads anchor height and seat ray span from the manifest; schools take per-school param overrides from GameRoot.
- Rounds 3-5: show-tank water light; tank schools keep a home sized to their tank (open species had parked on one wall); great tank rockwork as one dominant mass. Space 3: a walk-through tunnel (WaterVolume tube: air inside, water seen through the curved acrylic; tube collider; AQ1b also checks no fish in the tube). Third enclosed-water light slot. AO_AQ_TANKS builds one space for fast renders.
- Independent critique: great window 3/10, reef display 3.5/10; next levers water volume light, life and scale, rockwork (sandboxes/aquarium/PASS.md).

## [Unreleased]
- Tone curve: Godot's built-in AgX with a tight, subtle soft glow is the game default (Gary's "Medium" pick, Style choices
  page, 28 Nov 14:40Z): glow levels 2-3 only, screen blend, threshold 2.0, intensity 0.12, exposure 0.76, contrast 1.07.
  Darks no longer lifted (key frame L* p2 35.6 vs 42.4), detail matches v7c. The ported Unreal AgX + key frame glare stays
  as a setting (AO_TONEMAP=unreal, test level "agx"). Check IQ5 in tests/test_image_quality.gd.
- Fish schools in Godot (engine/godot/core/m31_school, adapters/godot/school_node.gd): the Nov 1 paper's numpy rules
  ("Fish Schools at Sixty", school.py "ao") ported step for step and golden-checked; per-species behaviour records
  keyed by the maker's species id; FishSchool node thinks at 30 Hz on a worker thread and draws with MultiMesh LODs;
  rock guard, calm reaction to the girl, startle wave on a rush. Pass checks S1-S10 in PASS.md, stress harness with
  random monkey runs and a planted fault (tests/run_school.sh). Stand-in fish mesh and swim law until the maker's
  trevally lands. Supersedes the parked Unreal school lab (schools/, schoollab v1-v87) as the live school system.
  Thalassa v20.19's social behaviours ported on top (calm-diver circling, silent-observation ring, ride escort,
  roll law); checks S11-S12.
  Schools draw the maker's export (trevally caranx_melampygus: LOD meshes, materials, swim wave from glTF extras,
  check S14). Export r2 adopted: three swim envelopes (1.45, 2.175, 2.9 BL/s) blended by each fish's speed in the
  shader, beat from the envelopes' measured rates, and burst-and-coast (2 beats then a glide) below steady.U_min.
  Fix (28 Nov): school fish were drawn upside down since the first build (the drawn up axis pointed down);
  FishSchool.fish_basis now builds the frame, check S15 guards it.
  Fix (28 Nov): trevally school twitched: the body bend followed the sim's raw 30 Hz turn noise (flipping side most
  frames) and fish at the beat/glide threshold flipped mode. Thalassa's zero-twitch drawing ported (smoothed, slew-capped
  heading; eased turn rate, bank, bend and swim speed), beat/glide hysteresis; check S16 measures drawn jitter.
  No clones (Fable critique 28 Nov): each fish its own drawn size, beat rate, swing and a slowly wandering curl and
  roll; phrases start at each fish's own point in the beat; per-frame constants and cached swim numbers; check S17.
  From the parked Unreal school lab (proven, Gary-approved there, missing here): graded alarm (v31, D9: only the
  first wave hop bursts, further out agitation; check S18), silver flash roll and slow sway (v32), far fish cast no
  shadow past 25 m (v47).
- Creature maker moves into the repo as stage modules (creatures/maker/, tool version 0.3.0-dev): record, form, chart,
  cage features (template, eye, mouth, gill, finish), UV, maps, fins, Blender export, checks, board. Output is
  byte-identical to the last fish-restart proof script. Real openings: mouth, throat and both gill passages are topology
  (check OP1), stay inside the body (OP2), and folds outside designed creases are counted (OP3).
- Workspace cleanup (Gary tapped "Proceed in stages" 27 Nov 14:26Z): VERSION, VERSIONING.md, MILESTONES.md, this
  changelog and a one-page README added; old runner README moved to archive/root_2026-11-27/. Old Unreal-era folders
  move to Firebase bundles next (list: storage/move_out_2026-11-27.md).
- Friday reset decisions in progress: engine move (Godot evaluation), fresh-start fish modeling, gameplay modules.

## 0.5.0 - 2026-11-21 - Universal head milestone and whole-creature audit (Unreal era, last)
- Universal head milestone in the shared fish builder (trevally first test fish); eye orbit tissue work.
- Whole-creature audit (plans/creature_audit/whole_creature_nov21/), builder audit and lever-off merge plan.
- FUNDAMENTALS.md, STATE.md (generated), flow checks FL1-FL4, Tools review and storage offload (7.9 GiB).
- All threads parked 21 Nov ~16:10Z for the weekly usage reset; handovers in plans/handover/.

## 0.4.0 - 2026-11-16 - Eyes in the shared builder; text-to-species set as the end goal
- Eye merge into the shared builder; grown-not-placed and body-area rules; pattern recipe (reaction-diffusion).
- Long goal written: a universal creature maker that makes new species from text.

## 0.3.0 - 2026-11-13 - Foundation systems: storage, art bible, shared creature builder, snapper slice
- Firebase offload for assets (9 Nov), standing storage rule; Art bible v1.3 locked (11 Nov); environment palette locked.
- Shared cage creature builder; first slice narrowed to the hero snapper in L_CalmLagoon (12 to 13 Nov); hands-free plan.

## 0.2.0 - 2026-11-01 - Calm lagoon is the only level
- Old lagoons and the tuskfish retired (plans/tidy_2026-11-01.md); two-slice plan (lagoon + open-water tank) set 23 Oct.

## 0.1.0 - 2026-10-18 - Unreal foundation
- Ocean, sun and seabed scripts in UE 5.8 with one versioned file per step (renamed 17 Oct), one-click runner menu
  (run_next), Gary's to-do list system.
