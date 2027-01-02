# Changelog (Semantic Versioning; Unreal era filed as 0.1-0.5, Godot work starts at 0.6.0, 1.0.0 = first playable slice)

## The titan triggerfish has her own body (2 Jan 2027, fish maker thread; Gary 14:08Z: "Merge when front view is good")
- What you will see: nothing yet on your own way; she is ready for her nest beyond the garden (animal stories thread), where she takes the place of the smaller Picasso triggerfish that stands in for her. Pictures: look/titan_jan2/ in the project files.
- Balistoides viridescens, 72 cm with the tail: net of yellow scales, gold cheek with a ragged edge, dark band over thick grey lips, white eye cones that each look by themselves, golden spots on a brown crown, black teeth along the fins. Her back spine lies shut and locks upright when she warns (gait.raise).
- Pack balistoides_viridescens_nemo r1_jan2; species name titan_triggerfish. Read by eye off photos of living ones, which are not in the game or the repo.
- Head-on, redone on his word: a round crown, a snout round at its tip, one even roll of grey lips, a narrower mouth with a few stout teeth.
- Tracer, for every traced fish: a mark's zone holds its whole outline; cut at height 1.3 it left a hole at the tip of the snout (test_coats.py).
- Maker, for every fish at its next build: thick lips bend evenly over their own thickness, and the fold behind them follows the true distance under the skin too; before, it left a notch under each corner of her lower lip (face.py, test_thick_lips.py). A record's mouth.chin (how plainly the jaw bones show under the skin) is heard now; it had been written down and never read. Six other fish: mouths move by at most .04 % of their length.
- Rough: folded, the spine still stands up a little. Not seen in motion in the game's light, not timed on the Mac.

## 0.6.0-dev (2 Jan 2027, fish schools thread): fish under the coral trees no longer glow cyan
- What you will see: batfish and snappers under the coral trees fade into the blue that stands behind them and keep their stripes. (The Canyons asked the same wrong light; at the open spot measured there it happened to be right.) Since this morning (PR 1111) they turned flat bright cyan from about 4 m on. Found by the life stages and the animal stories threads.
- CAUSE, `look/creature_light` `creature_behind`: in a place with its own light grid (`light_grid`) it took the light that falls ON that spot of the fish, opened for a wall's dark, for the water BEHIND it. The picture draws the open water's own light x what the grid leaves of it along the ray, the eye half opened (`look/place_glow`). Now the fish asks the same: `place_beyond`, worked out at the corners of its body (six looks, in such places alone). Turned to water, a fish at the coral trees was 2.1 to 2.6 times too bright in green; now it stands at most 24 steps of 255 off the water beside it.
- Who asks `creature_behind` writes `#define CL_FADES` before the include (school and far fish do) and `CL_BEYOND_BLUE`, a number it hands from corner to pixel (shade is bluer than open water). Green's rides in `cl_wpos`'s free fourth, a near fish's blue in `UV2.y`: it has no slot left (`tests/test_shader_slots.gd` refused one of their own).
- Cost on the M1's weigher: a near fish's pixel program 18,506 instructions (18,608 before), its corner program 6,217 (5,516).
- `tests/run_fish_in_water.sh`: two more places, `trees` and `canyons` (`PLACES="trees canyons"`), and a planted fault (the coral trees must fail with it). `tools/far_fish_lab.gd`: keys `grid`, `x`.

## 0.6.0-dev (2 Jan 2027, light thread): the sun rays' test no longer counts drifting specks as jumps
- `tests/test_god_rays.gd` G8 went red when the specks in the water took the beams' own light: a bright speck that drifts on was read as a jump of the shade's edge (54 of 255). The specks are hidden for that glide only: 4.5 with the rays, 4.5 without, and the mean fell from .34 to .03, so the test now sees smaller jumps than before. The game is unchanged.
## 0.6.0-dev (2 Jan 2027, calm garden thread): the garden's row G3 measures what it says
- The row asks for 10 s without coral or fish within 8 m on her way out. Since 27 Dec the test counted the big rocks as well, and a limit of 64 things in its query hid that until the rock thread mended it: then it was red (9 s). Those rocks are there to lead her, Gary approved them, and the row never named them. Now: 48 s without coral of the garden's own reef or fish, 7 s of them without rock too (told, not judged). No rock, no way and no limit changed.

## The ship's scrapes run out thin and go deeper; the reef's dust lies in straight streaks (2 Jan 2027, ships thread; in the main game on Gary's card of 21:23 Bangkok, "Yes, put it in")
- Why: the catalogue's judges, 2 Jan, scrapes 64: "torn foil stuck onto the paint". Every gouge was as wide and as bare at its ends as in its middle, and the sheet round it stayed flat. Damage stays rough and uneven (Gary: "They look too perfect." to a thin clean version).
- `look/ship_scars.gdshaderinc`, scar_gouges: how deep a gouge goes along its way (`run`): in over a fifth of it, out over more than half; metal shows only where it is deep, then primer, then paint worn thin; the smaller ones beside the worst one seldom reach the metal; under the worst one the sheet gives way in a broad shallow furrow (bends the light only, moves no points); torn flakes only where it is deep, primer darker, so that it no longer looks like metal.
- FAULT MENDED: the pale reef dust beside a fresh scrape was drawn in swirls like wood grain. Its streaks took one of their directions from the hull's own curve, which turns from point to point. Each patch now carries the side the hull looks to where the rock pressed (`lime_out`; core/m09_vessel/ship_scars.gd `side`), and there is less of it after a scrape.
- Weight of the hull's paint: 20,647 instructions after 20,515 (+0.6 %). Tests: ship_scars 23, sub_model 34, ship_body 13, ship_thrift 8, still_programs 3, shader_slots 2. Seen near and from the side by day, near by moonlight, the whole ship. NOT timed on the Mac.

## Her hand lies round the thrust lever as a resting hand does (2 Jan 2027, ships thread; in the main game on Gary's card of 21:22 Bangkok, "Yes, put it in")
- Through her eyes only the back of her left hand showed on the lever: no thumb, no fingers, hardly the bar. Cause: the bar lay flat across (5 degrees), so the hand lay on it palm down.
- The bar now rises 28 degrees to its inner end and comes 6 degrees nearer to her (`RAKE` in tools/small_sub/sub_b.py), and is 17 mm longer there for her thumb (`UPPER`). Record: grips L in core/m09_vessel/small_sub.json; the solver (core/m04_body/hand_grip.gd) finds the hold by itself. Her hands themselves are untouched.
- The bar's black ends are closed: a hole of 2 mm had shown the yellow under them as a dot.
- Models: assets/vessel/r37 (all three weights; hull and paint as before, same number of triangles).
- THE MAP'S EDGE, same change: where nobody has been the left display's map ended in a hard wavy line with an amber dotted rim, like torn paper; one saw it at the display's corners nearly all the time. Causes: what is known was kept as yes or no, and a place without a height counted as the height of the surface, so the edge was drawn as a cliff with its bright shore line.
  `look/ship_map_keep.gdshader` now keeps how well a place is known (g; r = height times g), lays each new look over the old one softly (11 m), and `look/ship_map.gdshaderinc` (`map_by`) takes unseen ground beside a place as level. The map goes dark as a lamp's light ends. Laid over means read first, so the picture's memory is wiped before the first look and after a jump (`ShipMap._take`, M5): without it a fresh start left broken numbers in there and the map stayed dark. The empty look before the sea floor map is ready is no longer taken.

## 0.6.0-dev (2 Jan 2027, garden picture thread): the first corals before the Canyons' door
- What you will see: the Canyons' corals no longer begin at a line. On the garden's last shelf before the door stand seven small ones, two of them tiny, led by an orange fan like those on the Canyons' own first walls. The new arch and all other rock on the way out stay bare: three corals were tried on the arch's far leg, and two blind judges found them stuck on.
- `sandboxes/calm_garden/way_corals.json`, a third part of the level beside `scene.json` and `way_out.json` (profile "beside"), written by the new `tools/reef/plant_rock.py` 0.1.0 from `way_corals_plan.json`: each coral is asked for by a place near the rock, grows out of the skin found there, and is named if its foot does not hold. After a change of that rock: run it again with the same plan. Kinds the garden has already, no new files.
- `tests/calm_garden_check.py`: the corals and moss of the parts beside a level are counted and looked at for their foot too (G8, G12); a part may be corals alone. `tools/blockout/quick_stills.gd`: AO_STAY=1 keeps the loaded level and waits for the next list of pictures (next.json), "parts" builds a part anew from another file: five tries of a coral group in one loading.

## 0.6.0-dev (2 Jan 2027, speed thread): the hand-over count finds rest by itself
- `handover_count` row HC4 looks at the six pictures just before she is taken to the next view, wherever that falls, so the row need not be moved each time the garden grows (found by the garden picture thread). 80 pictures are recorded, not 75.

## 0.6.0-dev (2 Jan 2027, ecosystem thread): silver fish under the last arch before the Canyons (Gary: "Only the silver fish")
- What you will see: in the shade under the last arch on the long way out a school of silver sweepers hangs, all facing one way, and opens as she swims through. In the Canyons the manta wears its real skin in play; until now it swam there as the grey stand-in blocks (`blockout/blockout_visitor.gd` 0.2.0).
- WHY: the film of the whole way (2 Jan, `plans/whole_way_jan2`) found 20 s with nothing alive there.
- Sweepers read as scattered specks at first: they faced her head on. They hang side on to her way now.
- NOT in the game: a manta on that way too. It was ready and stays out by his choice, so that it is special to the Canyons. Its mind `core/m35_lives/passer.gd` 0.1.0 (any large slow animal that passes, each time on another line, comes and goes unseen, and looks at who hangs still) keeps its trial place `sandboxes/grey_passer`.
- Tests: `tests/test_way_out.gd` (rows W1 to W9 in `sandboxes/calm_garden/PASS.md`). Not seen on the Mac, nor at night. The arch is being grown anew (rock thread): the school's place is fitted again then.
- Two older checks that ran red: the calm garden's surgeonfish wait for a slow swimmer as they cross before her (`graze.gd` CROSS_SLOW), so their stripes read again; the clownfish family's F8 judges its own share of a drawn frame apart from the face and fins that every close fish needs (`school_node.gd`, 0.13 ms a fish on the cloud machine; with the speed thread).

## The ship's glass ball has a clean thick rim all the way round (2 Jan, ships thread; in the main game on Gary's card of 20:09 Bangkok, "Yes, put it in")
- What you will see: from her elbows down the cabin is sharp right up to the glass, and the glass ends in one clear thick ring with a line of light where it begins. Before, low down and at the sides the black desk, the floor and the sofa melted into a pale green haze. The bright rippled sea in the top of the ball stays as it was.
- WHY: both judges of the catalogue, 2 Jan, glass ball 66: "Towards the bottom the glass fades into a blurry dark edge"; "A crisp, thick rim".
- ROOT CAUSE: a ball of air under water mirrors what lies round it, and low down that is pale sand. The mirror came in softly over a tenth of the ball's radius; over white it passed for glass, over the black desk for a blur.
- HOW (`look/ship_ball.gdshader`): `from_low` .86 to .935 (the ring begins at .96), `mirror_low` .60 to .35, `line` .30 to .45, and what counts as low begins higher, at her elbows. No new work for the graphics chip.
- TESTS: test_sub_model 34, test_ship_body 13, test_shader_slots 2, test_rain_wet 7 (it reads this glass; 3 minutes).
- Seen: near, front, three-quarter, side, by day; three-quarter by moonlight, near in the blue hour. NOT checked: time on the Mac (nothing was added).

## 0.6.0-dev (2 Jan 2027, big corals thread): new mint leaf corals in the calm garden
- What you will see: the 46 mint green plates of the calm garden are crowns of smooth, wavy leaves in the teal of the branching corals beside them, instead of one pleated sheet with torn edges.
- `tools/reef/kit/hero_leaf.py` 0.4.0: three new shapes (w4, w5, w6); paint "sea" in `hero_plate.py` is a cooler teal. Pack mint_leaves_v319. Supersedes kf_plate_b1, b2, b3 mint v264, v265 and v273. Gary's card, 2 Jan, 7:06 PM Bangkok: "Yes, put them in". All 2,212 corals stand on rock; one lavender fan that stood through the new leaves moved 17 cm. `fetch_fast.py` with ONLY=<pack> fetches one pack in seconds.

## The butterflyfish, hawkfish and silver sweeper are new (2 Jan 2027, fish maker thread; Gary's card of 12:02Z, "Yes, all three")
- What you will see: the butterflyfish's two sets of stripes meet in one clean chevron; the hawkfish has a rosy tail and clear fins; the silver sweeper's fins are clear glass instead of violet. New above, before below: look/fish_mends_jan2/three_new_and_today.jpg in the project files.
- Cause of the violet fins: a photo's colour of a clear fin is skin and rays averaged. Painted into the skin it is pink glass, which reads violet on blue water. The skin is now near clear and the colour sits in the rays (rule in creatures/maker/README.md, test_clear_web.py).
- Packs: chaetodon_auriga_nemo r4_jan2, paracirrhites_forsteri_nemo r5_jan2, parapriacanthus_ransonneti_nemo r5_jan2.
- Maker, for every fish at its next build: a fin's small marks keep their size (test_small_marks.py). Their outline was evened over the same length as a broad bar's, and a narrow black tooth lost up to nine tenths of itself. These three packs were built before that.
- On the way, not in the game: the titan triggerfish's reading, her gait with a back spine that folds into its groove (gaits.json `spiny`) and eyes that each look by themselves. Her body waits for its own pictures and its own yes.
- Rough: a dark speck at the sweeper's gill. Not seen in motion, not timed on the Mac.

## 0.6.0-dev (2 Jan 2027, speed thread): the game no longer stands still where the light of a place changes
- What you will see: swimming out of the calm garden towards the Canyons, and in and out of the First Cave, goes on without a stop. Same picture.
- Cause, found in the Mac run of 2 Jan (the game hung at the garden's end wall for at least 7 minutes): settings of the water that stand still are numbers in the programs (`ShaderNumbers`). A level's "rooms" turn such settings with her as she swims, and each step built every program anew. The garden got its first room that morning (the way out); the First Cave had its own already.
- `ShaderNumbers.moves`: what a room says otherwise than its level is a uniform from the start (`WorldRoot.set_rooms`). Test N9 swims through the rooms of both levels: no program built anew. A number that changes in play now says so in the log.
- `place_time.gd` no longer waits without end for the corals' pick.

## 0.6.0-dev (2 Jan 2027, speed thread): a test for a shorter first start on the Mac
- `mac_session.sh` garden_first: the calm garden's first start with Godot building only the program kinds it uses (GODOT_MTL_SHADER_LOAD_STRATEGY=lazy, read in Godot 4.7's source) against all of them, each with a HOME of its own. garden_fastcard waits 45 minutes, not 15: it draws through Vulkan and has a first start of its own; on 2 Jan it was cut off while loading.

## 0.6.0-dev (2 Jan 2027, speed thread): the hand-over count looks at rest where rest is now
- `handover_count` row HC4 went red (411 sets a picture) because the kept shade is now gathered while the calm garden loads, so the loading ends at picture 39. The row now looks at pictures 55 to 60: 9 sets, at most 12 allowed. `mac_session.sh` garden_new31 also times a school close by.

## 0.6.0-dev (2 Jan 2027, fish school on the graphics chip): thousands of fish (Gary 1 Jan: "Unreal era fish school work thread, useful? 100,000 fish was the goal?"; "Ok"). In no place of the game yet.
- `core/m31_school/school_step.glsl`, `adapters/godot/school_gpu.gd`: the open water rules of `school_sim.gd` as a compute step, 30 a second. No rocks, seats or food yet: schools at a reef stay with `FishSchool`. A RULE changed in one file is changed in the other, or `tests/test_school_gpu.gd` fails.
- `fish/school_draw.glsl`, `adapters/godot/school_crowd.gd` (`SchoolCrowd`): each fish's pose, level and row are worked out on the chip too and written into Godot's own lists, with last picture's row beside it (true motion for FSR). The fish wear `creature_school.gdshader` unchanged. A limit to each level, biggest first (`most`). `lens_m`: no fish on the lens. `AO_CROWD=0`: none.
- `fish/school_shade.glsl`, `adapters/godot/school_shade.gd`, `look/school_shade.gdshaderinc` (Gary 2 Jan: "Seems like an unlit stage. There's a certain flatness"): a big school takes the sun and the sky from its own fish, from her, the sand and the water between. 1, and nothing read, while there is none in the sea. `AO_SCHOOL_SHADE=0` = off. Each side of a fish has its own share, and what is left in the dark is the water's blue. The fish between her and the sun throw true shadows on her (`AO_CROWD_CAST=0` = off). `tests/test_school_shade.gd`. The open sea has a light of its own (`world_dress/light/open_sea.json`; no place of the game uses it yet): in the calm garden's light white paint stood pink in the sun and black in the shade. `tools/school_wall.gd --card 1` hangs a white test ball in the picture, `--skin` tries numbers of a fish's coat.
- `world_dress/light/open_sea.json` (Gary 2 Jan: "Check values. Newer pic seems flatter", "Check if values at this depth is correct"): dark base, narrow accents. New level words in `world_root.gd`: `white_green` (the lagoon's white balance takes green out and turned silver pink in the open sea) and `neutral_true` (the plain mean of the three colours' loss let red darken the water all the way down: 18 m stood three times too dark, darker than 30 m). All do nothing where a level does not say them. Below `neutral` a `white_green` over 1 fades out.
- Level word `one_water` (0 to 1, `look/sea_bathy.gdshaderinc`): the open ocean's share of the water, the same wherever the floor lies. Without it, as before, by the floor's depth (20 to 120 m), and on the climb the water turned from green to blue in an upright strip where the ground falls away.
- `look/water_physics` `w_paint_deep`, used by `look/girl_light.gdshader`: her orange suit turned bottle green below the depth whose red the eye gives back. Level word `paint_deep` (open sea only; the Canyons and the coral trees look as before until Gary has seen them with it). Orange sends back only the yellow end of green, which the water has taken by then: now it goes dark brown. Nothing changes above that depth. Fish and corals in warm colours do not use it yet.
- `school_step.glsl` follows `fish_senses.gd` of PR 1102 (who has seen her keeps an eye on her); `test_school_gpu.gd` had told them apart.
- Storm and low sun (found by the light thread): `ev_storm` 1.6 (stops brighter under a full deck) in `open_sea.json`, and the level word `mood_sky`, how much of a mood's own sky colour reaches this water (.15 here).
- No shadow of theirs yet, no faces that act, none in the water's mirror.
- `tools/school_wall.gd`: a school round her in open water, pictures and films; `tests/run_school_gpu.sh` (FAULT=1), nightly.
- `blockout/blockout_crowd.gd`, level word `crowds`: a school of thousands in a level. First place: `sandboxes/grey_school_climb` (Gary 2 Jan, card "Put the trevally wall on the climb up to your Cathedral?": "Yes, there"). Open water only. It keeps to the height it was placed at (`band`): by its species' own heights it sank to 21 m over the ground, half a metre a second (`test_school_gpu.gd` SG6).

## A film tool for the calm garden's best moments (2 Jan 2027, film thread; nothing in the game changes)
- `tools/garden_best_film.gd` 0.1.0: one visit through the game's own input, seven shots in one loading: the way in, a camera that swims beside her, the snapper filmed and scanned, the clownfish, a glide before the lilac hill, the Moorish idols, the way on. Only what stands between "roll" and "cut" is drawn; `--every 24` gives one still a second first. Cameras beside the player's own exist only in the film.
- Learnt: the game's start sets its own window size, so the asked size is set again in every picture (the first take came out at 960 x 540 with stepped edges); SMAA on. In the cloud: 7 minutes of loading, then 3 to 4 s a picture at 1280 x 720.

## 0.6.0-dev (28 Dec 2026, big corals thread): new leaf corals (in the calm garden since 2 Jan 2027)
- What you will see once they are placed: the pink and violet leaf corals (114 places in the calm garden) are crowns of overlapping leaves with thick, round, wavy rims and fine growth ridges, instead of one pleated sheet with torn edges.
- Cause: the old plates were a disc on a post whose ribs ran over the rim as points, and the rim was thinner than the middle. `tools/reef/kit/hero_leaf.py` 0.3.0 grows them as the living one is built: scoops of even thickness with a round lip, one after the other. Shapes w1, w2, w3; files kf_plate_w1..3_pink / _violet v287 (64,000 triangles, only within 3.5 m; then 22,000 / 5,000 / 1,200 / 300). They take the place of kf_plate_a1..3 pink / violet.
- `tools/blockout/root_on.py` 0.4.0: `--whole KIND` leans a leaf coral along its stone, so that the stone cuts no leaf into loose pieces (corals with loose pieces: 64 of 114 before, 1 after). All 2,130 corals stay on rock.
- Checked: blind judges 40 and 41 of 60 against 21 and 21 for today's, then 39 against 31 for the ridges (a paint brighter than the coral skin's cap of .64 loses every ridge in the sun: the pink stays below it); rooted.py --seen 0. Not yet: the garden test and the Mac.

## 0.6.0-dev (2 Jan 2027, fish schools thread): the eating test knows two trevallies
- `tests/test_eats.gd` B3 failed since PR 1111: it allowed one fish that lets the water run through its mouth at speed, and asked every one of them to gape as the bluefin does (.34). The bigeye is right: in Gary's photo of their school every mouth is all but shut (`ajar` .06). B3 now holds each such fish to its own record, the bluefin still to over .3. Planted fault `--fault pump` fails it. Words in `gaits.json` and `fish/EATS.md` say the same.

## The triggerfish opens its own mouth, and the batfish's belly spot is no second eye (2 Jan 2027, fish maker thread; Gary's cards of 08:00Z, "Yes, put it in" on both)
- What you will see: the triggerfish's mouth opens to a wide almond, as on living ones, with eight short white teeth side by side in each jaw, where it had a slit full of long grey fangs. The batfish's belly spot is a ragged splash of ink, its yellow belly fins are broad blades, and its back is lighter and runs out into the back fin. New above, before below: look/triggerfish_mouth_jan2/ and look/batfish_jan2/ in the project files.
- Records: triggerfish gape 34 (was 18, a guess for the family), no push of the lip borrowed from the snapper, teeth as close-set chisels; batfish spot traced off iNaturalist photo 333085771 (portioid, CC BY), belly fin measured where it lies open.
- Maker, for every fish at its next export: a close-set row of teeth fills its gum (`fill`), near teeth begin at the midline (each jaw had a gap in its middle), ivory is no longer lilac (`interior.TOOTH_WARM`).
- Packs: rhinecanthus_aculeatus_nemo r7_jan2, platax_teira_nemo r4_jan2. The maker changed, so `creature_maker stable` counts the others as made by an older one until they are built again; their looks do not change.
- Rough: the triggerfish's teeth show more than on living ones, whose lips hide them; a dark smudge stands where the batfish's hind bar meets its back fin. Not seen in motion, not timed on the Mac.

## 0.6.0-dev (2 Jan 2027, light thread): the calm garden's way out takes the Canyons' light; rooms of the day only
- `world_dress/light/calm_garden.json`: one room round the door to the Canyons (whole within 6 m of (108, 62), fading over 30 m): clearer, bluer water, a stronger sun ("beam"), cream sand (the floor's paint numbers go with the light, else the sand turns yellow green). It names no "ev", which would switch her adjusting eye off in the whole garden.
- New for rooms: `"by_day": true` gives way to the level's own light as night falls. Without it this room made the moonlit sand twice as bright. `tests/test_level_light.gd` T34.
- `tools/eye_course.gd`: LIGHT, WATER, ROOM, DEEP try a light record or a room on stand-ins. Mended: MOOD without UNDER drew the mood at 14:00, in full daylight.

## 0.6.0-dev (2 Jan 2027, close fish thread): metal on the silver fish close up, and the bigeye trevally (Gary 1 Jan 23:12Z: "10/10 silver fish. Including trevally"; 2 Jan 03:19Z: "needs to be more silver/metallic. Also fins might be too blue"; 05:52Z: "Check values ... use the previous version and add accents"). In the main game since 2 Jan 08:34Z, PR 1111 (his "All three", 07:55Z)
- What you will see: a trevally's side is a mirror: dark steel in the colour of the water, one narrow bright stripe along its upper side, a flash behind the head, a cheek like foil. The bluefin is no longer pale green. New: the bigeye trevally (`caranx_sexfasciatus_nemo` r1_jan2), the fish of his school photo. The sergeant major's cheek and white bars shine.
- CAUSE of "painted": (1) the silver plates stood upright in the water whatever the body did, so a side was one even tone; they follow the body now and lean further than it does, so the bright window of the surface shows once, as a stripe over the line (`look/silver_plates.gdshaderinc`, `shine_shape`, `shine_wide`); (2) plain paint shone between the plates (`silver_diffuse` .06); (3) belly plates all lean alike (a white line on the keel); (4) the back's pigment lies over the plates and holds their shine back; yellow and red dye them, blue plates stay blue.
- CAUSE of violet fins: what shows through a thin fin took the fin's paint, and grey paint is bluish for the water's light: read as blue glass it took the green out of the water behind. Only inks colour what shows now (`creature_school.gdshader` `ink`, `CLEAR_SKIN`). Today's sergeant major had it too.
- Packs: bigeye r1_jan2, bluefin r27_silver_jan2, sergeant major r16_silver_jan2; records `creatures/maker/records/caranx_sexfasciatus.json` and the two others.
- Seen in the garden's sun and shade, and 8 m down in the open sea's light. Checks on the final text: see the pull request.
- Rough: the bigeye's mouth is short and looks a little sad from the front; folded belly fins are thin slivers; the sergeant major's bars are navy, living ones nearly black, and its scales are a little too plump. NOT checked: time and motion on the Mac.

## 0.6.0-dev (2 Jan 2027, fish schools thread): silver schools (Gary 1 Jan 23:12Z: "10/10 silver fish. Including trevally. Do you still have the trevally school photo I sent"; 2 Jan 03:19Z: "needs to be more silver/metallic. Also fins might be too blue"). In the main game since 2 Jan 08:34Z, PR 1111 (his "Yes, put them in", 08:28Z)
- What you will see: a school of trevally is steel and silver against the blue, no longer mint green or lilac; the photo's own fish, the bigeye trevally, swims in it; far fish melt into the water; eyes are eyes at every size; no white threads, flakes, outlines or slashes; a school round her glides.
- CAUSE of the green and the pasted look: creatures read their water from a table that knew only the lagoon. `look/water_light_direct` `wd_water`, `wd_sand_drawn`, `wd_haze`; table 0.4.0 (two more blocks: the open sea's light, the surface's underside as a mirror); `look/water_physics` `w_behind`; `look/creature_light` `creature_behind`. Checks: `tests/test_water_light_table.gd` W11, W12, `tests/run_fish_in_water.sh` (fish turned to water must vanish; FAULT=1).
- CAUSE of the lilac: the sun's glint on silver lost no red on its way to the eye, the plates' light was a plain grey, which the garden's finish turns to lavender (as `PALE_HUE` allows for on white bellies), and the paint itself was lavender (b -14). CAUSE of "pale paint": one broad sheen over the whole side.
- WEIGHT: the new water had made a near fish's program half heavier (26,900 instructions on the M1 against 17,400); water asked once a pixel (`CL_KEPT`), one text for a ray up and down: 18,975 with the final silver. The table's picture kept no fourth number (a viewport without a transparent background), so since 24 Dec the evening glow lost the sky's share.
- One text for the silver of near, school and far fish: `look/silver_plates.gdshaderinc` 0.1.0 (the plates, the clear stripe of light over the line, the soft belly); `fish/far_fish.gdshader` 0.3.0 had a silver of its own, so a school changed colour as she came near. `test_program_fit.gd` PF7: a fitted program the compiler refuses fails the test.
- `fish/far_mesh.gd` 0.3.0 `_looks`: the corners of a simple body look so that its large faces look the way the real skin does (least squares; a corner is split between side, back and belly). A corner's own way turned the middle of a trevally's side a quarter too far up, and the stripe lay along its middle at 31 px (L10: 11.3, now 5.1; limit 10).
- Small fish: `creature_school_mesh.gd` `far_eye`, `belly_fins`, `belly_sink`, `side_fins_clear` (by alpha and strength of colour, on the level after the near one too); shader FIN_SHADE (the body shades its own fins, a side fin stands in the shade of the belly when the sun is high), `fin_edge`, THIN_SMALL (no white line round a dark fish), the screen's own shade off on a body of a few points; fade by Gary's photo (SMALL_THING 2.4). `tests/test_belly_fins.gd`.
- `core/m31_school/school_sim.gd`: a school that circles her keeps to 1.2 times its cruise (it raced at 3.4). `tests/test_school.gd` S11 "pace".
- Trevallies swim level (`school_species.json` pitch_max_deg 25, as every other species had; 50 was the default). A record's `huge` block says what a school of thousands changes (`school_species.gd` `by_size`): S61. A cowfish's smallest body keeps its tail (`far_mesh.gd` `_reach`, L13).
- At sunset a far fish melts into the gold round the low sun too (`creature_behind` asks `w_side_gold`, 58 instructions); `run_fish_in_water.sh` has a third place, `sunset`, and the lab a key `mood`.
- `silver_shine` .5 for the school: blown out 0.6 % of the fish in the lagoon (2.0 at .7, 3.9 at 1.0); the brightest hundredth stands 31 steps over the water, 33 in his photo.
- Rough: glassy sweepers are still solid pink; thousands come from the huge schools thread; speed and movement not seen on the Mac.

## 0.6.0-dev (1 Jan 2027, small fish thread): a far fish is the same fish as a near one (Gary 30 Dec: "Fish looks pasted/fake, it's an old problem")
- Far groups (`adapters/godot/far_life.gd` 0.6.0) are drawn with the school's own levels and shader; under 14 px with the same fish in 33 triangles, in the same coat. The body of four rings with a light of its own is gone.
- `fish/far_mesh.gd` 0.2.0: the simple bodies under 70, 24 and 14 px are whole (no torn skin, no white line under the belly, fins on the skin, a cowfish's horns kept), for all 17 species.
- `look/creature_light.gdshaderinc` `cl_small_thing`: water takes a small thing's colour as it takes a small thing's, not a wall's; on for every fish (`creature_school_mesh.gd` SMALL_THING). A fish 3 m off keeps about 96 % of its own light, one 5 m off 91 %.
- Tests: `tests/run_far_belong.sh` (FAULT=1: four planted), `tests/test_far_mesh.gd`, `sandboxes/grey_far/PASS.md` L8 to L14; both far suites run nightly. Tools: `tools/far_fish_lab.gd`, `tools/far_fish_measure.py`.

## 0.6.0-dev (2 Jan 2027, calm garden thread): small groups nobody can see think less often; G10 names who takes the time
- Why: the nightly run read 1.07 ms for the garden's own work a tick (G10, aim .60, fails from .90). Nothing broke: since 28 Dec the crab and shrimps on the anemones, the foxfaces, the triggerfish, a second clownfish family and the cleaner shrimp's finer body came in.
- `school_node.gd` `due`: a small group (family, snappers, grazers, those that keep to one place) behind her camera, or farther off than it is drawn, is ticked once a thought, not 60 times a second. Whoever is within 5 m of her is always ticked (`_by_her`). `_tiny`: farther off than a hundred of its lengths it thinks at half the pace and is drawn as smoothly as before. `blockout_perch.gd`: one out of her picture moves as seldom as one far away.
- Measured on one machine, one after the other: 1.37 before, 1.20 after; 3.7 and 3.4 times what Atlas takes in the same run. The rest is honest work of about ten groups of animals.
- G10 measures what its name says now: only what the level brings (`stats.lives_ms`, as the caves' N11). Her bubbles, the sand marks and the sound, which every place has, were in it: about .25 of those 1.20 to 1.37 ms. They are printed beside it. All numbers above are in the old count.
- `tests/run_calm_garden.sh` prints, under G10, what each part takes and how many times Atlas's share the whole is (that number swings less with the machine). `game_root.gd` `plug_us`: counted only for that test.

## The squirrelfish opens its gill covers wide for its cleaner again (2 Jan 2027, fish maker thread)
- What you will see: while the cleaner shrimp works on the squirrelfish its gill covers stand as far open as before its rebuild (.78 of their reach; since this morning only .55).
- Cause: a fish with the linked mouth damps what a breath asks of its covers, and the game counted covers held open on purpose as a breath. `fish/head_motion.gd` now takes those whole (`asks_cover` in `fish/acting.gd`). Found by the crustacean thread.
- Tests: `test_cleaner.gd` all five runs pass, `test_eats`, `test_kept_work`, `test_head_pass` pass. `test_head_turn.py`: the low eye's planted fault is planted again (the redrawn eye had needed no holding, so the test proved nothing).

## 0.6.0-dev (2 Jan 2027, crustacean thread): a clear shrimp with golden eggs (Gary's card "Put this clear shrimp with golden eggs in the calm garden?", 2 Jan 05:49Z: "Yes, put her in")
- What you will see: in the calm garden the clear shrimp that cleans fish carries one warm belly of golden eggs in clear glass; her tail holds together, its fan is wider, her red and white marks go from large to fine. New above, before below: look/clear_shrimp_jan2/new_and_today.jpg in the project files.
- Body `assets/creatures/glass_shrimp/` from store shell/r13 (was r9): 58,696 / 8,634 / 3,852 triangles. `fish/glass_shrimp.gd`: `rim_light` 2.2 (was 1.5), her outline against dark water.
- `creatures/shell/`: record word `forms` (female, male; `shrimp.py` and `crab.py RECORD OUT --form female`), eggs in a body of glass (`cloud`, `taper`), eggs as round balls (`ball`), a mother crab's eggs under her tail (`bowl()` in crab.py). README 2.0 to 2.2. Without these words every animal keeps the shape it had. The pairs themselves are in no place yet.
- `tools/shell_shot.gd`: MATE, FIRST, APART, MATE_SIZE: two bodies of a kind on one slab.
- Tests: `test_shell_animals.gd` 0 failed, `test_shell_ways.gd -- sound glass_shrimp` 0 failed (nothing cuts in 247 looks), `run_grey_cleaner.sh`: her walk to a fish and back passes; its one failing line (K4, the squirrelfish opens its gill covers to .56 of their reach, .6 wanted) fails on main with the old shrimp too, since the nine fish of PR 1098: fish maker thread told.
- Rough: the finest feelers break into dots from half a metre. Not seen at night, not timed on the Mac.

## The dark desk in the ball has edges toward the sea (2 Jan, ships thread; in the main game on Gary's card of 12:46 Bangkok, "Yes, but pure black")
- What you will see: from outside, the black desk before her is no longer one slab. The base and the two display cases come apart, yellow seams run where a case grows out of the base and along the front under its upper edge. The leather keeps its darkest black. From her seat it looks as before. Shape and place of everything are the same.
- WHY: both judges of the catalogue, 2 Jan, on ship and ball in most views: "The dark desk lies across the glass ball as one flat, near-black shape and hides her."
- ROOT CAUSE: every seam was drawn only where the hide faces her. (The hide is also darkened to .42, tools/small_sub/build.py; a version 2.2 times as light on the outer side was shown, and Gary chose the black.)
- HOW (`look/cabin_finish.gdshaderinc`): `sea` = the hide that looks away from the ball's middle and not at her. There it wears the same sewn seams (`cf_sewn`) as her side.
- LEARNT: in the ship's paint everything smoother than .5 takes five times the sun's shine (`step(ROUGHNESS, 0.5)` in light()): at .46 the hide had hard grey stains of sun. Hide stays over .5.
- TESTS: test_sub_model 34, test_ship_body 13, test_ship_scars 23, test_shader_slots 2. Weight of the ship's paint on the M1: 19,424 to 19,611 instructions, 1.0 %.
- Seen: front, both three-quarters, side, close, by moonlight, and through her eyes. NOT checked: time on the Mac; the blue hour.

## Torn patches on the ship have the same layers as its gouges (2 Jan, ships thread; in the main game on Gary's card of 12:45 Bangkok, "Yes, put it in")
- What you will see: where a hard blow tore the paint off, broad flakes of pale primer are left here and none there, dark undercoat shows under the upper edge, and the metal is a lighter, calmer grey: darker on the upper wall of the hollow, lighter on the lower one. Before: one flat plate of blue grey with many fine bright lines in it. Shape, size and place of every patch and dent stay as they were.
- WHY: beside the new gouges the patches looked like another hand's work, flat and grey; Gary asked for "layers and refinement" on the damage, and "Too much noise" is his word of the same day on other surfaces.
- HOW (`look/ship_scars.gdshaderinc ship_scars()`): `wide` runs from next to nothing to a quarter of the patch; `dark` (undercoat) only where the edge looks down; `hollow` = the slope of the dent against the way up, gives metal and primer their light and dark; metal mirrors .42 in place of .95, as in the gouges; the lines of the grinding wheel are twice as broad and half as strong.
- TESTS: test_ship_scars 23, test_sub_model 34, test_shader_slots 2. Weight of the hull on the M1: 19,414 to 19,424 instructions.
- Seen: one hard blow, small blows, the whole set of blows on all sides, the engines' front and back; by day, by moonlight, in the blue hour. NOT checked: time on the Mac.
- CLOUD: when the machine was swapped while a thread waits, the software renderer may stop with "Illegal instruction": its saved programs were made for another processor. Give it a new folder: `MESA_SHADER_CACHE_DIR=/tmp/mesa_new`.

## 0.6.0-dev: the silver sweeper anew, and nine fish from one maker (2 Jan 2027, fish maker thread)
- What you will see: the sweeper has a bigger bright yellow eye with a smaller pupil, a silver side, a pale cheek and a yellow chin that fades out; the batfish's gill edge is one clean curve (it had a kink). Foxface, triggerfish, hawkfish, squirrelfish, butterflyfish, surgeonfish, flashlight fish and Moorish idol keep their look, with cleaner gills, side fin roots and lips.
- ROOTS: the gill slit follows the measured edge of the cover round its lower corner (`cage/gill.py`); the line along the side grows out of the gill (`maps.py`); in a bite the upper lip swings only as far as its skin has room for (`mouth_system.py` `lip_room`; before, a batfish's folded through itself); the gill's lining is no longer pushed out where the cover's edge rolls in (`cage/near.py` `_beneath`: a black speck on the batfish's cheek).
- Marks on a silver fish may hold mirror and their own hue (`shine`, `own_hue` in the living file, `species_tracer/read_coat.py`).
- All ten are built and packed by one frozen maker (d2a00600).
- With the new mouths some fish breathed alike: squirrelfish, Moorish idol and hawkfish have their own rest between breaths (`core/m31_school/gaits.json` `work`; `tests/test_eats.gd` B1).
- Rough: a tiny dark speck under the sweeper's gill from very near; the triggerfish's open mouth is too wide and flat; the flashlight fish's thin skin between eye and lip runs into itself (black there).
- NOT checked: motion and time on the Mac.

## 0.6.0-dev (2 Jan 2027, ecosystem thread): seven batfish live by the two leaning trees (Gary's card "Put the seven batfish in the coral trees?", 2 Jan 04:08Z: "Yes, put them in")
- What you will see: seven longfin batfish go their round together in the coral trees. If she hangs still in open water near them they come and circle before her, three come to her face one after another and look at her, then they lead off through the gate of the two trees, and if she follows they keep a little ahead. A rush sends them off. Film: look/batfish_jan2/batfish_round.mp4 in the project files.
- `core/m35_lives/round.gd` 0.4.0: states RING and guests; free water for the whole ring is felt out first; they give her and the camera's line room; no push carries one out of the free water round their way; they lead where it is narrow. `blockout/blockout_round.gd`: sizes .82 to 1.16 of `long`.
- Record word `round` in `sandboxes/coral_trees/profile.json` (written by `coral_trees_level.py`). Checks: `tests/test_tree_homes.gd -- --batfish --who calm|rushed` (T1 to T4, R1 to R6), `tests/run_grey_giants.sh` (G1 to G6).
- Rough: today's body (the belly spot reads as a second eye, stiff fins; being rebuilt). Not seen or timed on the Mac. Atlas's scan with them not tried.

## 0.6.0-dev (2 Jan 2027, grass thread): made against drawn knows the grass's new leaves (the game draws the same)
- Red in the night of 2 Jan for the seagrass tiles (form .022 to .048, stroke 1.67). Root, in `tools/made_vs_drawn/booth.gd`: its own copy of a leaf had one width and the old twist, and "at rest" stopped the swell but not the meadow's slow waves (`life_u`, since 29 Dec). It now asks the grass's material for `twist` and `vary`, and stills those waves. 19 tiles green; planted faults still caught.
- The far meadows' 342,183 leaves are not what the nightly runs out of memory on: 5.57 GB with them, 5.74 without (cloud, peak of the process).

## 0.6.0-dev (2 Jan 2027, grass thread): a paddle carpet behind the garden's stone wave (OFF until Gary's yes)
- `world_dress/garden_seagrass.json`: 3,319 small leaves in the sand pocket behind the wave, 0.50 m from the nearest rock (longest leaf 0.27 m); the patch at the way out is unchanged.
- `tools/lagoon_dress/patch_ground.gd` measures what lies under a patch; `grow_kinds.py` 0.5.0 `--patch` keeps off rock and corals by it, and grows paddle alone with noodle radius 0.
- Both patches lie in 7 full pieces instead of 35 squares (50 sets for the Mac instead of 245, same leaves). `handover_count` with them in passes whole (128 pictures): 46.6 KB at most, as without; 9 sets at rest. Work a tick: .88 ms with, .88 without (four runs in turn).

## 0.6.0-dev (2 Jan 2027, speed thread): the measuring tool says what the game holds in memory
- `tools/perf_runner/place_time.gd` prints PLACE MEMORY when the place is built, when it is loaded and at each view. The calm garden, built, in the cloud: 3,951 MB on the card (pictures 3,267), 1,421 code and data. The 23 GB at which drawn runs of the whole garden are killed in the cloud are mostly the software renderer's programs. What a Mac takes for programs is not measured yet.

## 0.6.0-dev (2 Jan 2027, speed thread): the kept shade is ready when a place has loaded, on slow machines too
- `adapters/godot/kept_shade.gd` at_once: while a place loads, things are gathered without play's limit of 4 ms a picture. A cloud machine needed more than the 200 pictures it had for the calm garden ("0 tiles drawn while loading"), so its films and stills began on Godot's own shadow map, which leaves out a high roof near the eye (SUN_PANCAKE_M 1 m). The Mac was never slow enough (256 tiles in each run). Stills after a jump still need about 90 pictures.

## The ship's scrapes are a few long gouges, cut through the layers of its coat (2 Jan, ships thread; in the main game on Gary's card of 11:01 Bangkok, "Yes, put it in")
- What you will see: where the ship dragged along rock there are two to four long rough gouges that run one way, wide in one place and narrow in the next. Paint has broken off in flakes along their edges; the flakes show pale primer, the upper wall of the groove dark undercoat, the bottom brushed metal, and the paint round it is worn deeper orange. Before: a field of fine lines that knotted like wood grain wherever two marks met. Blows and dents stay as they were.
- WHY: lowest mark of the ship in the catalogue (54): "a jagged tangle, like a stamped picture". Gary, 2 Jan Bangkok: first version 06:13 "Yes, but fainter" and "Right direction. But may need layers and refinement"; second version, thin and clean, its edge following the depth of the groove, 06:24 "They look too perfect." "Last version was better". So this is the first version's shape, a quarter narrower, with layers in it.
- ROOT CAUSE of the tangle: every scratch took its lines from one grain laid through the whole ship, along a direction read from the coarse box of marks. Between two marks that direction turns a little, and two metres from the middle of the ship a small turn moves the lines by centimetres.
- HOW: `ship_scars.gd gouges()` joins what runs the same way on the same side into ONE scrape with a straight frame of its own, kept where it first caught, so it only grows while she drags on; the worst eight are drawn. `look/ship_scars.gdshaderinc scar_gouges()`: the groove (`wide`) and the flakes beside it (`flake`) each have a broken edge of their own, so the layers lie bare unevenly: flakes show primer, `held` keeps undercoat on the upper wall, `left` keeps primer in the bottom here and there. The box of marks now only says where the lacquer is rubbed matt.
- LEARNT: bare metal that mirrors the sky glows like a lamp at dusk: little mirror in a groove (`metal` .42), and its own light and dark painted by which wall looks up. Layers that follow one depth field run side by side like a drawn outline and look too clean: give each layer its own break.
- TOOLS: tools/ship_studio.gd takes `"scars"` (the knocks of ship_look.gd SCARS) as an order.
- TESTS: test_ship_scars 23 (new S16, planted fault `tangle`), test_sub_model 34, test_shader_slots 2. Weight of the hull on the M1: 18,695 to 19,414 instructions, 3.8 %.
- Seen: knocks set by hand, one scrape made by driving along a wall, by day, at the blue hour, by moonlight. NOT checked: time on the Mac.

## The Grandmother stands on thick main roots, with a finer web between (2 Jan 2027, giant coral thread; Gary's cards: "Mix the two", 02:55Z, and "Put the mix of thick and fine roots in the game?", 03:58Z: "Yes, put it in")
- What you will see: a few thick braided roots come down out of her trunk, get thinner, fork and go into cracks of the rock; finer ones grow out of them and feel their way along the joints. The rock has risen beside each root, so it lies in it instead of on it, and the torn flat edges are gone. Trunk, crown, colour and the Sisters are as before.
- `tools/reef/kit/giants/grow.py` (`main_root`, `bed_of`, `lay`, `strand_on`, `creep`), `grandmother.py` (`MAINS`, `reroot`, `fine`); `tools/rock_cast/root_cracks.py` is new: the rock rises in shoulders beside roots (`shoulder`), closes over their ends and cracks on past them (README "And it RISES beside every root").
- Level: `giants_r9` (Grandmother), `coral_trees_bed_r5` (stone, moss, light), `coral_trees_crust_r3`; they supersede `giants_r8`'s Grandmother, `coral_trees_bed_r4`'s stone and light, `coral_trees_crust_r2`. Way back: `sandboxes/coral_trees/README.md` "Her main roots". Measured and judged: `PASS.md` there.
- Rough: close up, root and rock change colour in one line. Not checked: speed on the Mac.

## 0.6.0-dev (2 Jan 2027, companions thread): Atlas finds the way through rock, and leaves her the view
- Asked for by the caves thread (Atlas into the Canyons) and by the thread that films the whole way.
- `core/m39_companion/companion_flight.gd`: rock between them: takes the way she came (`_her_way`; stood behind a wall until she was 17 m off, now 3.7 m at most). Keeps up in a stream (`LATE`; 7.6 m behind before). While she swims on it keeps out at the edge of her picture (`WIDE`: 1.75 m aside instead of 1.0), all of it still in the picture (`_whole`; measured on the whole garden way: never cut, near the middle only at the start and beside the big fan), where there is water for that, and comes back to her shoulder when she stops: it hung right before what she swims to. Tests P9, P10.
- `core/m39_companion/atlas_meets.gd`: the dart to a new species goes round her (`PAST_HER`; went through her). Test M15.
- A group (a colony over a coral, a hanging cloud, flashlight fish) told Atlas only its middle, which is empty water, and a colony gave the scan's light no body: `atlas_one()`, `atlas_body()` in `blockout/blockout_colony.gd`, `blockout_hang.gd`, `blockout_lamps.gd`; `atlas_light.gd` `begin_body()`. Eels and sleeping sharks keep the line of text. Tests AL8, AL9, T8.
- Cost in the cloud .22 to .25 ms a tick (.26 to .28 before). `tools/atlas_way.gd` follows Atlas on the Canyons' own visits.
- Rough: animals in a shell are still scanned without the light. Not looked at in pictures, not timed on the Mac.

## 0.6.0-dev (2 Jan 2027, crustacean thread): a red cleaner shrimp that carries her eggs (Gary's card "Put this red cleaner shrimp with eggs in the game?", 2 Jan 03:00Z: "Yes, put her in"; "Can the eggs be more prominent. Going in the right direction")
- What you will see: at the two leaning trees a second red cleaner shrimp stands a forearm's length from the first, with a deep yellow green belly of eggs under the red. Beside a living mother: look/shrimp_with_eggs_jan2/red_cleaner_eggs_beside_life.jpg in the project files.
- `creatures/shell/shrimp.py RECORD OUT --eggs`, record word `eggs` (README 1.9): her tail plates hang lower and wider round one soft body of eggs, seen through clear flanks. Without the word every shrimp keeps the shape it had. Replaces the beads under the hems.
- Body `assets/creatures/cleaner_shrimp/eggs/` (store shell/r12); `blockout/blockout_shells.gd`: word `form` in a "shells" file = another body of the same kind; `world_dress/coral_trees_shells.json` has her spot.
- `tests/test_shell_animals.gd` tries her body too (row `cleaner_shrimp/eggs`, 300 triangles more at the middle level). `test_shells_place.gd`: all four there pass, .37 ms a tick beside the boxer crab (limit .40; .34 without her).
- `fish/shell_hair.gdshader` answers the screen-shade gate with `own_shade` (its own shade was there already, the gate had no word of it): same picture, G1 green again.
- Rough: she moves like the other one. She does not fan her eggs yet, and when she brushes herself a small claw goes 3 mm into them for a moment (movement thread next). About twice life size. Not seen at night, not timed on the Mac.

## 0.6.0-dev (2 Jan 2027, speed thread): the first pictures of play hand the finished place over no more
- Found by the rock thread: two pictures of the calm garden took 61 and 69 KB (a Mac's buffer holds 64). They are the first two of PLAY: pictures that every material reads were named only when the loading was over ("deferred"), and for the shade, the sun's edges and the shafts once at the 16 x 16 of our own loading pictures and once at the true size. Each time every material under water went to the graphics card anew.
- Cure: `FirstPicture.hand_out` (named at once: the sea's waves, the reef's light, the shafts' beam, the plankton's water), `FirstPicture.small` (the screen's effects stay out of a loading picture), `prepare(size)` in `cortao_effect`, `sun_screen_effect`, `god_rays_effect`, `sea_mirror_effect`, called by `GameRoot._take_level` before the place is built; `KitPlay` settles how large it draws first (`Graphics.picture`). AO_SCREEN_FIRST=0 = as before.
- RULE: a picture that nearly every material reads is named before the place's materials exist, and with `FirstPicture.hand_out`, not `call_deferred`. `tools/perf_runner/handover_count` only sees it when PICTURES reaches past the first picture of play (the garden's packing of pictures can hold that back to number 135 to 160).
- Counted in the grey place. The whole garden runs out of memory in the cloud just before that picture, so there it is not counted yet.
## 0.6.0-dev (2 Jan 2027, garden picture thread): the calm garden's clock stands at 14:36, like the Canyons and the First Cave behind it (asked by the caves thread, agreed with the light thread)
- What you will see: nothing new in the garden. Going through its door the clock no longer goes back half an hour (15:06 to 14:36); the hour may only go forward.
- Looked at first: six approved views at both hours in one run, then the stone wave and the clownfish home at each hour at two moments 25 s apart. Which coral lies in the drifting shade changes within 25 s at one hour about as much as between the hours; colour, mood and form stay. `sandboxes/calm_garden/profile.json` "hour" 14.6, was 15.1. Nothing is baked by the hour.
- `tools/blockout/quick_stills.gd`: `{"hour": 14.6, "tick": 1200}` in a view's fifth part draws hours of one place in one run, under the same waves.
- Not checked: with the kept shadows drawn, and on the Mac.

## The shade in the First Cave no longer jumps (2 Jan, film light thread; found in the whole-way film)
- What you will see: swimming through the cave, the soft light on shaded rock and sand changes smoothly. Before, it jumped from one picture to the next where a room of the cave begins or ends.
- CAUSE: Godot's even light is kept as exposed already (`env.ambient_light_energy`), and only `WorldRoot.apply` wrote it. While her eye opened (up to 1.4 stops since PR 1050) all shade stood still, then caught up in one picture at the next apply. `view_adapt` carries it along now, and tells the corals' own light (`look/own_light.gd`). `tests/test_level_light.gd` T33.
- Measured at the passage into the hall, mean brightness of 255: 40.0 to 47.3 in one picture before, 49.9 to 47.2 now; settled pictures are the same to a tenth. Toward the sun in the garden's water (grey stand-ins): no difference to the eye.
- Rough: the other three places of the film are not drawn again one by one; the real cave without the corals outside.

## 0.6.0-dev (2 Jan 2027, speed thread): a new asset file never keeps the old one's answer
- `adapters/godot/kept.gd`: a kept answer is stamped also with what Godot says it has read in of the file (the `.md5` note beside the reading). Before, a game started between a new file's coming and its import kept the OLD fish under the NEW file's date for good: the longhorn cowfish then did not come at all ("Invalid access to property or key 'src'"). Once after this change the answers made from imported files are made anew, so one start is longer. Test KT5. Cost about 20 us a file.
- `tools/perf_runner`: views `carpet` (blue carpet anemone) and `shrimp` (three anemone shrimps), both in new31's list; sight checked with rays. Not timed on the Mac.

## 0.6.0-dev (2 Jan 2027, crustacean thread): anemone shrimps in the calm garden (Gary's card "Put these new anemone shrimps in the calm garden?", 2 Jan 00:48Z: "Yes, put them in")
- `fish/anemone_shrimp.gd` 0.1.0, body in `assets/creatures/anemone_shrimp` (store shell/r11, built by `creatures/shell/shrimp.py thor_amboinensis`); BODIES `anemone_shrimp` in `blockout/blockout_shells.gd`; `world_dress/calm_garden_shells.json`, `"shells"` in `sandboxes/calm_garden/profile.json`.
- Cheaper for every kind in a shell: `fish/shell_animal.gd` asks where the hips are once a pose, its mood every third tick, its contact shade every third when it stands, its solids every second; `blockout_shells.gd` asks the ground only after a step (test_shells_place P5: three near her .64 -> .38 ms a tick, limit .40).
- `tests/run_shells.sh` also runs the calm garden's file; P5 takes the least of six rounds.
- `tools/place_look.gd` FRESH_SHELL=kind: a new body in an open place without opening it again.
- Rough: its movement is a stand-in (movement thread next).

## Her adjusting eye no longer washes out the coral trees (2 Jan, film light thread; found by the giant coral thread)
- What you will see: the giant coral trees are as deep and dark in the shade as in the pictures of 29 Dec again. Caves, arches and the garden stay as they are.
- CAUSE: that place gets 2.3 stops of its brightness in the finish ("film_ev"), and the eye's meter read the picture before it. `adapters/godot/world_root.gd` `meter_finish()` counts them now. Not where rooms name their stops (the First Cave): there the room's word decides how far it opens, as Gary picked it. `tests/test_level_light.gd` T32.
- Checked by the giant coral thread in the whole forest: with the eye and without it the arrival is the same picture (middle lightness .401, darkest tenth .318 in both; before .576 and .488).

- Rough: how the trees look with it is not drawn yet; this machine is too small for the whole forest.
## 0.6.0-dev (1 Jan 2027, ecosystem thread): a digging triggerfish in the calm garden (Gary's card "Put the digging triggerfish in the calm garden?", 1 Jan 22:47Z: "Yes, put it in")
- `core/m35_lives/digger.gd` 0.4.0: when she hangs still it swims up beside her, takes its place there and looks her over with one eye, then the other, then digs long close to her, in a pale cloud; a rush (faster than 1.5 m/s, by her pace) sends it into its hole, from which it peeps. Its way home asks for free water. `study()`, `broadside()` for Atlas's scan; `gaze`: where she looks.
- `blockout/blockout_dwell.gd`: each jet digs a dish with a rim into the game's own sand (`adapters/godot/sand_marks.gd` `blow`); the cloud is thicker, with a body; while it digs, `observe_subject()` says `calls`.
- It leans its back away from her while it digs (`leans()`), blows its sand outward, and the cloud has clumps (`blockout_silt.gdshader` `rough`).
- LOADING: the garden's animals are handed to the card in two goes (`blockout_level.gd`): 30 of 64 KB at most, was 51.
- Rough: small in her camera while it digs, smaller when it peeps out. Not looked at or timed on the Mac.
- `world_dress/calm_garden_digger.json` baked again. `tests/test_dwell_garden.gd --stop digger --who slow|rushed`: D11.
## Night from the ship is as dark as night in the water, and the ship stays orange in it (2 Jan, ships thread; in the main game on Gary's card of 05:37 Bangkok, "Yes, put it in")
- What you will see: in shallow water the night round the ship is darker, the lamps draw a clear pool of light on the sand, the two displays are 40 % dimmer, and the hull is orange instead of grey brown. By day nothing changes.
- WHY: Gary, 2 Jan 01:16 Bangkok, on the night picture: "Why is night so bright". Cause: since 28 Dec her eye opened to the dark while she sat in the ship (`dark_eye`): 1.55 stops on open sand under a plain night sky, 2.57 in the garden at 18:30, half a stop under the game's own skies. And from dusk on the light has no red left, so orange paint had nothing to show and the sea's blue shine lay on top as grey.
- EYE: `VesselRig.eye_most()` sets `WorldRoot.dark_most`: none in shallow water, wide (4 stops) in the deep from 30 to 80 m, under a roof of rock and in the quiet watch. Agreed with the light thread, whose meter takes the larger of the two.
- DISPLAYS: `SubCockpit.night`, down to .6 in the dark.
- PAINT: `look/painted_shell.gdshader` `hue_k`, `own_light()`: coloured paint is lit by as much light as there is, in a light that still has its red (the idea of `skin_hue` for her skin). White, black and bare metal stay in the sea's own light; the sky's bright window in the lacquer keeps 40 % of it. `VesselRig.own_hue()` sets it by `gloom()`. Easy to lower: `HUE` (how far), `HUE_W` (how bright). The more red the light still has, the less help the paint takes, down to half (`HUE_HAS`, `HUE_LESS`): share of red to blue over .7 at the blue hour in the garden, .5 to .7 there by moonlight; with all of it the hull stood in the blue hour louder than her suit. The light thread leaves the blue hour as it is.
- LEARNT: judge night and dusk under the game's skies, `set_sky_mood("moon_night")` and `("blue_hour")`: an hour without a mood is one the game never shows. And `tools/ship_studio.gd` "set" of a value that the ship sets itself does not hold where the light keeps changing (the garden): take "today" from a copy of the main version.
- TESTS: test_sub_model 34 (new SM20, SM21, each with a planted fault), test_ship_body 13, test_ship_thrift 8, test_still_programs 3, test_shader_slots 2, the quiet watch played through 12. Weight of the hull on the M1: about 5 % more (18,493 to 18,695 instructions for the last step).
- test_ship_thrift now says at once when it is started without `--fixed-fps 60`: its T2 then failed though nothing was wrong.
- NOT checked: the ship far down, time on the Mac.

## 0.6.0-dev (1 Jan 2027, crustacean thread): the great anemone anew
- Gary 1 Jan 16:24Z on the one before: "Anemone Is Not good enough". Card "Put this new anemone in the calm garden?" = "Yes, put it in" (1 Jan 22:35Z).
- `creatures/soft/soft_life.py` 0.6.0, kind `anemone_magnifica`: a broad folded body that grips the rock; 400 arms, twice as long as before (.205 m, were .092) that rise as one calm crown with a parting and bend in a shared S. New record words `crown`, `purse` (README). 37,408 / 5,904 / 768 triangles, 99,952 within 1.6 m (was 87,360 within 2.2 m).
- `look/soft_life.gdshader`, `#define CROWN` (`SoftLife.program`, KINDS `crown`): the sun sinks into the crown instead of being cut by each arm, arms are paler along their edge and let light through, grains and blotches in the skin within 1.6 m, a velvet wall with small pale knobs; folded in, the body closes like a purse round a tuft of arms (`to_purse`).
- `look/kept_shade.gdshaderinc`: `kept_free(where, radius, frag)`: asks the kept sun shade only for what stands outside a given ball.
- `soft_perch.gd`, `blockout_perch.gd`: a seat on the lip of a crown (`on_lip`): the crab stands on the flesh in front of the arms; seat in the calm garden now round 20, rise 23, turned 20. `blockout_family.gd`: record word `crown_up` (.17 the old body, .29 this one).
- Tools: `tools/place_look.gd` (still pictures of a whole real place, its animals awake, stays open for orders), `tools/soft_fresh.gd` (a soft animal's new body and skin read anew while a stage or place stays open).
- Tests: `test_soft_life.gd` 0.5.0 (third lean, 110,000 triangles for a crown before the lens, its wall lit between two shades), `test_soft_perch.gd` SP6, `test_shader_slots.gd` (the crown's two programs).
- Weighed for an M1: fragment 9,246 instructions, 8,330 before (all cases: 15,129, 13,999), vertex 2,111 (1,781).

## 0.6.0-dev (1 Jan 2027, light thread): her eye adjusts both ways by what she sees, ON (Gary 1 Jan 18:29Z: "Both ways, by what she sees")
- `WorldRoot.METER` is on (`AO_EYE_METER=0` = off). `EyeMeter` reads 32 x 18 points of the unfinished picture ten times a second, and only where an eye could open: under a roof (`sky_seen`, levels with a `SkyShare`), by day, above 20 to 50 m. Where a level's rooms name an "ev", up to that. It opens in 1.6 s, closes in .9 s (63 % of the way), and never closes past what a place is set for, so no open view changes.
- With an eye used to the dark (`dark_eye`, the ship's) the larger of the two counts, not their sum.
- "Way out only" and "both ways by place" (`AO_ROOM_EYE`, `AO_ROOM_DARK`, `room_dazzle`) stay as switches, off.
- Test T31. Films: project files plans/light/eye_course_jan1. Not timed on the Mac.

## 0.6.0-dev (2 Jan 2027, garden picture thread): the calm garden has a real low rock under her start, and the stone wave is broken stone (on Gary's card "Put the new start rock and the new stone wave in the game?": "Yes, both")
- What you will see: at her start the corals stand on a low layered rock that lies in the sand, at different heights, where thin flat slabs lay. The stone wave is broken stone instead of smooth dough, its opening has two large broken faces instead of a rounded edge with something like a face in it, and its shaded side is lighter.
- Sand lies higher against both rocks. Single flat scraps of stone that came through the sand there are covered.
- HOW: `tools/rock_cast/low_beds.py` 0.2.0 (one buried bed that comes out as five rocks; from .3 m over the sand downward the stone only grows wider, so no underside shows), `broad_planes.py`, `coral_seat.py`, `sand_bank.py` 0.9.2 (a low bit of rock that comes through alone goes under). The wave's stone row wears `paint_k` 1.5: not the light was too weak, its own paint was too dark. Stores rocks_start_r1, rocks_wave_r2, garden_sand_jan1; supersedes v8_head_crest_start7 in this garden and rocks_wave_r1's v8_head_stone_wave.
- `tools/blockout/quick_stills.gd`: stills of a place on a machine without a graphics card, before and after from exactly the same spots, several paints in one run.
- Checked: garden test, all corals root on stone, swim past both rocks, light, the three pairs of fish that live there, 45.5 of 64 KB handed over in the fullest picture (limit 48), what the machine has to draw (`test_place_speed.gd`, 20 of 20 lines, on a cut-out: the whole garden no longer fits a cloud machine for it).
- Still rough: the wave reads more like an arch than a wave. About 15 smaller scraps elsewhere. Not looked at or timed on the Mac.

## 0.6.0-dev (1 Jan 2027, light thread): a room's steps keep the clear water the roof made; her eye's meter, OFF
- PALE WATER IN A DOOR: `SkyShare` makes the water under a roof clearer, but each of a room's 32 steps took the level's whole silt back (`_take_level_water`) until the next word from SkyShare: a jump of 10.7 L* in one picture on the grey course, 1.5 now. `WorldRoot.silt_left` keeps the roof's share. Test T30.
- THE METER (`AO_EYE_METER=1`, off): opens only with something over her, by day, above 20 to 50 m; where a level's rooms name an "ev", up to that and no further, in place of the jump by where she is; toward the sun nothing on top of the closing Gary picked. AIM .24, CALM 1.1 stops, K .7.
- `tools/eye_course.gd`: eight grey places; the roof's share and the bounced light get their sixty steps a second at any film speed (at 12 a second the walls stayed lit); `AT`, `FROM`, `TO`, `DUMP`.
- OPEN: once, in the grey cave, its walls brighten by 6 L* in one picture as she turns to the door, in one run of two (so by chance, not by the eye); cause not found (the live light grid; the First Cave has a baked one).

## 0.6.0-dev (1 Jan 2027, ships thread): clear glass, a hull with seams and shade, and three mends (in the game on Gary's card, 2 Jan, 00:37 Bangkok, "Yes, put it in")
- What you will see: the glass ball is clear to its foot, so her shoes and the cabin's floor show; the hull is made of plates with soft seams, darker where engines, arch and feet meet it; the sky stands in the lacquer as a small bright window instead of a pale wash; at dusk there is light on her face.
- GLASS, `look/ship_ball.gdshader`. Two blind judges: "a thick, milky green rim and a foggy fade that cuts off the cabin floor". Cause: low in the ball the mirror shows nothing but sand, which reads as fog, and the rim was bent by the full 1.49 into a pane of blue and green. Now the low mirror begins nearer the edge (`from_low`, `mirror_low`) and the rim bends little (`clear_k`). Same weight for an M1 (4,798 instructions, was 4,770).
- PAINT, `tools/small_sub/paint.py`: seams 10 mm wide (they were 6, finer than a dot of the screen from where one sees the ship, and broke up); a joint each side of the arch's windows and one under the engine's number; `contact`: the shade where two forms meet, asked of the whole ship at four heights over the skin; `tex_mark` b = how deep the coat's own colour stands there. A little more wear on edges. New sheets `assets/vessel/r36`; the models are the same.
- `tools/small_sub/repaint.py` (new): paints a finished model anew in a minute instead of a five minute build.
- LACQUER, `look/painted_shell.gdshader` `lac_k`, `lac_at`, `lac_r`, `lac_w`; only the ship's hull asks for it. 17,177 instructions, was 16,818 (2 percent).
- LIGHT: `vessel_rig.gd` DASH_SEEN 34 to 90 lm: what the displays throw on her face.
- MENDED, orange teeth along the arch at dusk: the cabin's lamp throws no shadow, so it shone through the arch into the handholds and along its lips, wherever a triangle leaned its way. The arch now keeps its light off itself (`v_core`).
- MENDED, a small blue ship beside the dash, seen from outside: the hologram's points were drawn towards the eye even when the eye was not before its glass (`small_sea_lens.gdshaderinc` into_case, `small_sea_toy.gdshader`).
- MENDED, the ship did not go dark after she left it in 5 m of water (8 checks failed): it pushed up for ever to make room under its door while the water's top held it down (`vessel_rig.gd` drive).
- `tools/ship_studio.gd` (new): one start, then five seconds a picture.
- Tests: test_ship_body 13, test_ship_start 10, test_ship_lamps 21, test_ship_scars 22, test_sub_model 32, test_ship_thrift 8, test_still_programs 3, test_shader_slots 2; test_sub_play: boarding from every side and in 5 m of water. Not timed on the Mac.
- Still rough: at blue hour the orange hull turns grey brown.

## 0.6.0-dev (1 Jan 2027, caves thread): the sand at the First Cave's way out has form
- Gary, card 1 Jan 2027 23:38 Bangkok: "Yes, but fewer stones": 30 stones instead of 67, in uneven groups.
- What you will see: where she swims out of the cave the floor is no longer a smooth empty bowl. Low drifts lean on the rocks, soft dunes and real ripples run across her way, and a few flat fallen stones lie half sunk at the walls' feet.
- Root: the ground there is a one-metre grid, sloped as evenly as sand can lie. `tools/rock_cast/sand_waves.py` builds the form itself: drifts from `sand_bank.py`, dunes, and ripples grown by a simulation (Swift-Hohenberg), so that they fork and fade. The paint is the same sand as before, no lighter.
- Four blind judges in two rounds, both orders: 6.5 to 5.8, 5.8 to 5.0, 6.3 to 5.5, 6.0 to 5.0.
- The Canyons' own work a tick, 1.11 ms after the last merges (limit 1.0), is .87: air under a roof of rock remembers where each way up ends and keeps its waiting bubbles in order (`roof_air.gd`); a new bubble finds a free place without a search (`bubbles.gd`); a visitor she cannot see does not stroke (`blockout_visitor.gd`, 90 m); `sky_share.gd` keeps its sum.
- Checks: run_canyons C1 to C10, run_cave_noon 12 of 12, test_level_light, test_roof_air. Mac speed not checked.

## 0.6.0-dev (1 Jan 2027, grass thread): the far meadows wear the long grass's new blades
- `assets/world/meadow/meadow_beds.bin` grown again with `grow_meadow.py` 0.8.0: the same 342,183 leaves in the same places, each with its own reach, lean and roll, as near by. No leaf goes through anything solid (`test_grass_in_level.gd` L3).

## 0.6.0-dev (1 Jan 2027, grass thread): a patch of grass at the garden's way out (OFF until Gary's yes)
- `tools/lagoon_dress/grow_kinds.py` 0.4.0 `--patch`: one meadow of its own on open sand, noodle in the middle, paddle round it, low at its front, loose tufts ahead. `world_dress/garden_seagrass.json` at (26, -27.5), 24,924 leaves.
- `GrassField.plant_file()`; `kit_play.gd` plants the file named by `"grass"` in a level's record, or by `AO_GRASS_GARDEN`. No record names one yet. `tools/lagoon_dress/garden_patch_film.gd` films a thinned corner of a place.

## 0.6.0-dev (1 Jan 2027, grass thread): the long grass up close, no two blades alike
- What you will see: deep shade at the feet and light ends, so the bed has depth; blades that differ in width, reach, lean and curl; a soft pale vein; a few older, yellower ends. Root: every blade was grown at nearly one width and length and bowed the same way (`grow_meadow.py` 0.7.0).
- `tools/lagoon_dress/grow_meadow.py` 0.8.0: a blade's own length, lean across and roll vary two to three times as much; same places, same number. `look/ribbon_leaf.gdshaderinc` `vary`: its own width and curl (corners only). `look/ribbon_grass.gdshader`: new greens, `canopy_k`, `fold`, `through_k`, `rib`, `body_mix`. No texture read and no light more per pixel.
- Paddle and noodle grass keep their look (`GrassField.KINDS`). The outer meadows and the garden's plants take the new light and colours, their blades are not regrown yet.
- Two blind judges picked it over the old one in all three views (1 Jan).
- Gary 1 Jan 16:29Z, card "Put the new look of the long grass into the game?": "Yes, put it in".
## 0.6.0-dev (1 Jan 2027, speed thread): tools for the next Mac run
- Nothing changes in the game. `mac_session.sh`: `garden_now31` and `garden_fast31` (first start, nightfall, Atlas's scan, both settings), `garden_new31` (the porcelain crab from 1 m, the foxface pair), `garden_fastcard` (Performance pass by pass), `garden_fastnet` (the nets of light every second picture, `AO_NET_EVERY=2`).
- `test_net_every.gd`: with that switch every second picture has a new net, never an empty one.

## 0.6.0-dev (1 Jan 2027, speed thread): a lamp that throws no shadow no longer costs every surface a program
- What you will see: the same light, and a place that loads with fewer programs to build: 134 instead of 164 in the small grey place, one in four or five for each solid thing in the garden.
- ROOT: in Godot 4.7 the first `OmniLight3D` made anywhere says "shadows in six pictures may be needed" (`light_storage.cpp`, `light_omni_set_shadow_mode`), and from then on every surface gets a program for them. None of our lamps ever throws such a shadow.
- `RoundLamp` (`adapters/godot/round_lamp.gd`) hands the graphics the same lamp without that wish: the ship's cabin and dash, the pools' bounce, the coral trees, the lantern sponges, the glowing colonies. A lamp that does throw a shadow stays an `OmniLight3D`. `AO_ROUND_LAMP=0` = as before, to time it.
- Tests: `test_round_lamp.gd` (0 of 255 apart in four settings, `--fault` its gleam), `test_place_speed.gd` PS21. Not timed on the Mac yet.

## 0.6.0-dev (1 Jan 2027, speed thread): nightfall no longer builds the whole place anew
- What you will see: no long stop when a night begins, and fewer short ones on the swim after it. In the Mac's night swim of 30 Dec the picture stood for 2.8 s (Performance 2.5) at its start and .87 s (.74) about 73 m along.
- ROOT: settings that stand still are written into the programs as numbers (24 Dec, `ShaderNumbers`), and another number means another program. Nine of those that change at nightfall (how the surface looks from below) stood in the file that nearly every program under water reads: 119 programs were built a second time in the night's second picture, and what was not in view just then was built later, in mid-swim. They are read by the sea's underside alone, so they now stand in a file of their own (`look/shader_numbers_under.gdshaderinc`). In the small grey place 119 programs in one picture became 8 and 4.
- Rule: a number that hangs on the hour, the depth or the mood never goes into the common file. No picture changes: `test_shader_numbers.gd` N4; N8 is the nightfall itself.
- Not timed on the Mac yet. `tools/perf_runner/night_programs.gd` says which picture of a night swim builds programs, and what was worn there for the first time.

## 0.6.0-dev (1 Jan 2027, speed thread): a place loads faster
- Gary, 30 Dec: "Godot game still loading. Fix loading times". What you will see: the same garden, sooner. His Mac needed 548 s for the first start of a new build on 29 Dec and 905 s on 30 Dec, and about 55 s for every later one.
- FIRST START. Cause: on a Mac Godot builds every kind of every `Shader` object before the first picture, and two of our own changes of 29 Dec (the corals' pictures of bumps, our own sunlight) made a new `Shader` for each coral: 245 objects for 96 different texts. Now one text is one program (`look/program_of.gd`, `ProgramOf.text`): 96 for 96. A `Shader` from there is shared: never write its code, ask for another text. `AO_ONE_PROGRAM=0` = as before.
- EVERY LATER START. What is worked out from our own files and never changes is kept on disk (`Kept.small`, one table; `Kept` for the larger ones): the hulls of fallen stones, the corals' skin areas, their cups, the corals' own shape for their pictures. Without a card in the cloud 43.9 to 30.7 s. It is made anew when the file or the code that made it changes.
- Not timed on the Mac yet. Tried and left out: reading the fish's files ahead on other threads (it hung for good as soon as there was a graphics card).
- Test: `test_place_speed.gd` PS20 (fault `AO_ONE_PROGRAM=0`).

## 0.6.0-dev (1 Jan 2027, crustacean thread): a crab at home on an anemone
- In on Gary's card of 29 Dec 08:17Z ("Yes, put it in"): the porcelain crab on the clownfish family's anemone in the calm garden (profile.json "perch": round 8, rise 13, turned 35).
- `adapters/godot/soft_perch.gd`: a seat for any shell animal on any soft one: the arms under it are pressed down, those beside it lie against shell and claws and keep out of its sight, its feet hold arms, it rides with them and sinks when they fold in. `blockout/blockout_perch.gd` puts it in a level from a record.
- `SoftLife.sit(which)`: that one animal wears its own copy of the material with `#define SITS`; every other anemone's program is without those parts. The numbers are sent only when the crab has moved. Weighed for an M1 (`tools/m1_weight`): fragment 13,999 to 14,045 instructions, vertex 1,770 to 2,096, for that one alone.
- The crab thinks and steps every .03 s (.06 beyond 5 m), not at all beyond 9 m: .07 ms a tick close by, .10 ms in the headless visit at 10 ticks a second.
- Mended 1 Jan, before it went in: it lay flat for as long as the anemone stayed shut (and stood frozen in that when she swam off). Now the closing frightens it once (1.5 s and its own 2.5), then it stands up by `PEEK` and looks out.
- `look/soft_life.gdshader`, kinds `rooted`: a shut arm curls in from its tip and keeps its foot wide in the flesh. `soft_perch.gd` bends with the same numbers.
- `ShellMind`, `shell_ways.json`: its own moves (washes shell, tail and gills, claps its tail to flee).
- Tests: `tests/test_soft_perch.gd` (SP1 to SP6, faults low, still; both in `run_all.sh` and the nightly as `run_perch.sh`), `tests/test_perch_garden.gd` (PG1 to PG4 over two whole visits). Stage: `tools/shell_on_soft.gd`.

## 0.6.0-dev (1 Jan 2027, girl model thread): her upper arms are whole again when she is a few metres away
- What you will see: from about 3 m on she no longer swims with a torn hole where her shoulder and upper arm should be.
- Root: Godot makes coarser copies of every mesh by itself when it imports it, and draws them once the mesh is small in the picture. Her suit is made with its sleeves hanging, crumpled in the armpits; the first of those copies lost a third of the cloth of each upper arm, the ones of her middle version up to two thirds. She has coarser copies of her own, made by hand, for 4.5 m and 13 m: her suit now uses only those (`OWN_STEPS` in `girl_model.gd`). Import settings could not carry it, for `.import` files are not in the repository.
- Test: `test_girl_arms.gd` A3 measures how much cloth of her upper arms every copy the game can draw still has (none may lose more than a twentieth).
- Found by the plankton thread, 29 Dec. Not measured: the time it costs on the Mac; up to 4.5 m her suit is now always drawn with all its 102,000 triangles.

## 0.6.0-dev (1 Jan 2027, calm garden thread): the foxfaces are cast in the garden; the scan finds them
- IN THE GAME on Gary's card of 29 Dec, 15:38 Bangkok: "Yes, put them in". Their minds and place: the ecosystem thread's entry of 29 Dec below.
- `field_kit.gd` + `observe_camera.gd` `seconds_of`: Atlas is told of a species after NEED seconds of good film of it in all; a clip in the log is still of one doing. WHY: an animal that changed what it did twice made her film 17 s.
- `camera_rig.gd` `LEAN_NEAR`, `LEAN_LONG`: what the scan's view looks at farther than 2.4 m from the lens gets a longer lens (at most 0.55 of the width), so a fish 4 m off fills 16 % of the picture instead of 9. Nearer than that nothing changes (the snapper).
- `kept_shade.gd` `_enter_tree`: the kept shade's picture is made when the shade enters, before anything reads it. WHY: made later, every thing that reads it got its lists anew in one picture of the loading (picture 36 of tools/perf_runner/handover_count: 47.0 KB, 49.8 with the pair; a Mac's buffer is 64, our limit 48). Now that picture takes 2.1 KB and the fullest of the loading is 45.1 with the pair in.
- `tools/foxface_film.gd`: the find, played, for films. `tests/test_foxfaces_garden.gd` now uses the garden itself.

## 0.6.0-dev (1 Jan 2027, light thread): no dark flash in a cave's door, no strip of sand under the horizon; an eye that adjusts, built and OFF
- STRIP: an eye a hand over the level's floor saw a hard band under the horizon where the ground ahead falls away (rock thread: at the gap in the big cliff, and toward the Canyons). Root: for a ray past all drawn ground the haze (`look/underwater_view.gdshader`) assumed sand at the level's own floor, so a few metres off. Now it asks the map of the drawn ground where the ray would land, and goes on down while the real ground there lies lower. Test: `test_eye_level.gd` E3 (a step of 48 without, 5 with; `--last` = E3 alone). Not looked at in the full garden (needs 26 GB).
- TRIAL, off: `EyeMeter` (`AO_EYE_METER=1`), her eye sets itself by what she sees, both ways. Stand-in test course: `tools/eye_course.gd`, `tools/eye_course_sheet.py`.
- THE WAY OUT GLARES, OFF (`AO_ROOM_EYE=2` = on): Gary picked it on 29 Dec 07:16Z ("The way out only"), then on 30 Dec 03:38Z: "Maybe both ways (auto exposure) would be better"; it waits for that comparison. With it on: swimming out of the First Cave the light outside spills over all she sees and is too bright for a moment; in about four seconds her eye has closed. The way in is as before.
- `WorldRoot.room_lag`: a room's "ev" is where her eye ends up; from the dark into the bright it needs `ROOM_EYE` 2 s for 63 % of the way. `room_dazzle`: while it is still too open, .15 of every point's light spreads softly (the veil of `look/agx_post.glsl`). Every level with "rooms" has it. `AO_ROOM_EYE=0`: as before.
- Tried, not taken: a slower eye into the dark too (`AO_ROOM_DARK`): the cave stood too dark while she crossed it.
- `tools/rock_cast/way_film.gd --path`: films a way of your own. Films for people: 24 real pictures a second; ffmpeg's minterpolate tears arms and near rock.
- Mended with it: a dark flash half way through the First Cave's doors, in and out (dark for good if she stopped right there). The level's waves lie flat in the middle of a door, where they turn into the cave's, and `SunMap._any` read flat waves as "no sun map here", so the sun fell from `base` 7.5 to 1 for that step. Now it is asked of the level ("on"). Found by listing what changed from one picture to the next.
- Tests: `test_level_light.gd` T27, T28, T29. Not timed on the Mac: the veil's pass runs for those few seconds only.

## 0.6.0-dev (1 Jan 2027, grass thread): her push little wider than herself
- Gary asked for "Smaller still" (29 Dec 08:15Z); in on his card of 1 Jan 14:35Z ("Yes, put it in"). `look/leaf_chain.glsl` WEAK: water drags at a blade by its speed squared, so faint water beside her leaves the grass standing; `GrassField` WIDE .14, LEAD_M .25, WASH .4, `WaterSheet.spread` .1.
- Median movement of the tips with them at 2.4 m/s, a band of 30 cm each from her middle outward (cm): was 67 76 69 59 61 59 52 47 42, now about 75 25 18 11 8 6 4 3 3.
- `test_grass_wake.gd` W3: 0.8 m to the side at most a quarter of what it is under her.
## 0.6.0-dev (29 Dec 2026, coral trees thread): the kept sun shade is really there when a place opens
- What you will see: things more than about 30 m away get their sun again. Since the kept shade was switched on (29 Dec) part of them stood in full shade. In play it is small, for most places begin far from their level's middle: at the coral trees .8 % of the first view and 1.5 % of the arrival view were darker by more than 12 of 255. A tool that jumps its camera about the middle of a level saw far more (18 %), with straight edges and a fine hatching.
- Root: the 256 tiles that `KeptShade.at_once` asks for while a place loads were never drawn. Their cameras were children of the window's viewport, `FirstPicture.rest` switches that off, and Godot draws no child of a viewport that is off (`renderer_viewport.cpp`, `_sort_active_viewports`). They counted as ready when asked for, and 0 in the picture reads as "something stands right at the sun".
- Now a tile counts once its camera has drawn it, so whatever keeps a camera from drawing can no longer turn into shade; the tiles' cameras have no parent. `at_once` gets her own eye: the tiles lay round 0, 0, 0 before.
- A second one, found by KS14 on a slow machine: when something new was named while something was unknown, a gathering that took more than one picture never ended, and Godot's own dearer shadows served for good.
- A third: a coral cell or bed that was taken away left its shade behind for good (its corals are batches without a node, and nobody asked). KS8 and KS5 failed after KS16 because of it.
- Tests: `test_kept_shade.gd` KS17 (fault "load"), KS18, KS14 gathers one thing a picture; `test_place_speed.gd` PS18 asks the place as the game loads it. `run_kept_shade.sh` runs each planted fault only as far as the test that has to see it.
- `tools/blockout/giant_look.gd`: a try's `"kept": true/false` draws the same view with the kept or with Godot's own shadows, from one load.
- Checked beside the game without it (the same views in the same order): Canyons' first view, canyon wall, First Cave: only what stands far off in the sun changes. `handover_count` on the calm garden: 43 of 64 KB in the fullest picture (47 before), as many pictures to load as before (on a busy machine a few more, and then HC4 looks at the wrong one).

## 0.6.0-dev (29 Dec 2026, speed thread): domes, plates and thick branches wear a picture of their bumps
- What you will see: the same garden. In on Gary's card of 29 Dec 07:29Z ("Yes, use them"), after his "For the coarse pink coral. Can't you use normals".
- 37 kinds of coral wear, from a few metres on, their own coarser shape (so the outline stays theirs) with a picture of the finest one on it: slope, paint, how open it lies. At the pink ledge a third fewer coral triangles in her view (1,617 to 1,094 thousand by `test_knob_maps.gd`). By run 12 (6 ms a million) that is 2 to 3 ms in Quality: an estimate, not timed on the Mac.
- `ReefCell.knobs_of` finds `<coral>_knobs.res` + `.png` beside the coral; `AO_KNOBS=0` = as before. The pictures go packed to the card (`Kept.packed`, 25 MB instead of 100). A coral made anew keeps its triangles until its picture is baked: a minute each, `tools/coral_knobs/README.md`.
- Not among them: the pink table corals (a picture leaves their spikes flat), the ringed star coral, and two teal finger corals not baked yet.
- Test: `test_knob_maps.gd` (KN1 to KN3, fault: bodies moved aside). `test_place_speed.gd` PS14 found the bodies' triangles jumbled by the unwrapping: `knob_map.gd` now lays them in the graphics chip's order, half the corner work.

## 0.6.0-dev (29 Dec 2026, ship's cabin and lamps thread): a clean cockpit and new lamps on the small ship
- Gary: "Cockpit artifacts and stitching could use cleaning. Ship flashlight can use an upgrade . Now they are flat circles."
- What you will see: the lamps are deep: behind a domed glass seven bright cups pressed in facets, each with its own small light at the bottom, held by a broad dark ring. The light they throw is the one Gary approved, unchanged. The yellow thread runs clean round both displays and along the base and ends where the hides are sewn together; no thread over the displays' backs, no dark creases there. No dotted dark line round the glass ball, no white flake on the roof.
- CAUSES, each mended where it came from: the base's seam was a circle seen from above that climbed whatever looked up (now the builder writes into each point how far it is from the join, `cabin.py root_of`); the displays' seam lay over a round edge and followed a brow bent like an S (`HEM`, `browed`); long thin triangles in the padded hide (`thin.py even`); a leftover scrap of skin (`thin.py crumbs`); the dots were the dark arch, bent outward behind the glass and cut off at its very edge (`look/ship_lens.gdshaderinc`), and a ball of 84 flat sides (now a true ball, `look/ship_ball.gdshader`).
- `look/ship_lamp.gdshader` follows each line of sight into the lamp; no triangles for it. Near model 106,655 triangles, before 107,673. Models: `assets/vessel/r35/`.

## 0.6.0-dev (29 Dec 2026, grass thread): noodle and paddle grass round the lagoon's meadows
- What you will see: the tall grass steps down through thin noodle grass to a low carpet of oval paddle leaves that runs out over the sand. In on Gary's card of 29 Dec 08:07Z ("Yes, put them in"). `AO_GRASS_KINDS=0`: the long grass alone.
- One system: `GrassField.KINDS`, `plant()`: another outline on the ribbons' own curve, so water, touch, rock, shade and mirror are shared. Paddle = Halophila ovalis, noodle = Syringodium isoetifolium, shapes by photographs. `tools/lagoon_dress/grow_kinds.py --edge` grows them round every meadow of the layout -> `world_dress/seagrass_kinds.json`.
- They are in the memory of bent leaves only while something is in them (`_touch_kinds`), as that holds 32,768 at once.
- `look/leaf_chain.glsl` BY_ROCK_L: a leaf under 60 cm beside rock gets less of the water's push, by its length: the same push turns a short leaf further, and paddle leaves went 4 cm into a wall.
- Tests: `test_grass_rocks.gd -- low` (0 of 104 into rock); all the grass tests hold with them. Not timed on the Mac: 32,000 more leaves near the meadows.
## 0.6.0-dev (29 Dec 2026, girl's body thread): she touches what she swims past
- Gary, 28 Dec: "Fingers. Maybe add more bones/motion. Feeling of graceful fingers, tactile. She wants to touch. The water. The grass. The surfaces." and "Yes almost as of they have a mind of their own".
- What you will see: swimming slowly beside a rock, over a meadow or low over sand she looks at a spot ahead of her first, her head turns to it, and then her near hand leaves the stroke, comes over the surface fingertips first, runs along it and goes back to swimming; her chest leans with it. The fingers feel each for itself. Out in the grass the arm goes to the side and ahead, not straight down under her.
- `core/m04_body/feel_along.gd` (new; after her stroke, before her forearms are rolled). NOTICE, how long her eyes are there first; GOES_ON, the surface must still be there when her hand comes; PAUSE, LONELY, how often. At jet speed, walking, holding on or with something to look at she does not. AO_GIRL_TOUCH=0 = before.
- The grass tells her how high it stands: `actor_rig.gd soft_top` (a question to `grass_top`; what has no height bends round her hand as before).
- ROOT MENDED, for every look down she takes: the correction for a body that lies on its side (`g_bank` in body_rig.gd) divided by the sine of her neck's stretch, so near a level neck it changed sides and threw her head away from what she looked at. It now fades in with that stretch.
- The player's picture: while she touches it tilts a little down to her hand (`camera_rig.gd touch_at`, 8 degrees at most, softly, and stays 2.6 s so it does not nod), never past the lower edge of her jacket. Where the lens stands, her way and the stick know nothing of it.
- Gary, 29 Dec, on the first film: "hand should only reach forward when stopping or almost stopping. otherwise it looks more natural for the hand the be behind, trailing, feeling, as she cruises along a surface." and his card "More touching first".
- So her hand TRAILS (`feel_along.gd` BEHIND, CRUISE, MEANS, RIDES): as long as the stick is pushed and she moves it lies behind her shoulder, her fingers led by her wrist, her elbow soft, from the moment she sets off; gliding to a stop it comes round to the front between 0.85 and 0.45 m/s, and coming to a stop is itself a reason to reach out (ARRIVES). Held up by a rock (SETS_OFF, 2.4 s) she is as good as stopped. Her eyes stay on what they are set on through a gap of 0.4 s (LOOKS_ON). It stays 2 to 5 s (was about one), comes again after half a second to a second, and over ground it is the other hand's turn. The search for something to touch ahead (`limb_reflex.gd` brush) waits while she cruises.
- Roots mended on the way, older than the touch or first seen with it:
  - Setting off to one side she slid 24 to 46 cm: now she pushes off only as far as she already faces her way (`swimmer_locomotion.gd` `_comes_round`).
  - Both hands jumped 40 mm as she left the sand: the ground was asked for in a ring smaller than her own fingers reach (`limb_reflex.gd` FEND_R).
  - A finger stood upright on the surface and snapped back at 1800 deg/s: it slants now (`finger_mind.gd` STANDS), and bends back no farther than its joint goes.
  - Her fingers were drawn through the edge of a cave's lip: the surface was looked for under her palm, not under her fingers (`hand_rig.gd _feel`).
  - The elbow swings round the arm's own line (`turn_scull.gd _elbow`); a forearm is not followed past its stop; a hand held off a surface goes on outward instead of folding her elbow up (107 to 88 deg).
  - A hand let go glides on (it stopped dead in one tick). The arm that does not touch is left alone.
  - Coming to rest on the sand: a hand tips no faster than 60 deg/s (TACT_TIPS), and the first one is laid down where she will settle, 1 to 2 cm farther on (TOUCH_SETTLES).
- Tests: `test_girl_touch.gd` T1 to T11 (T10, T11 = his words; `ONLY=`, `TICK=`), seen through the player's own camera, planted fault. 30 and 60 steps a second green, 120 all but one: at a wall she rested on, setting off, a finger catches on it for two steps (the game steps 60). `test_body_stress.gd`: a hand that trails on the sand counts as the touch it asks for (J54) and is not measured as an arm that has not felt it yet (J89, J91). `girl_clip_dump.gd COURSE=touch`: 1447 mm of cuts a pose with the touch, 1592 without.
- Rough: over sand her own body can still hide the hand from the player; well above the grass her hand sinks to the lower edge of his picture.
## 0.6.0-dev (29 Dec 2026, girl's body thread): her height stays when the ground under her changes
- Found by the platforming thread: pressed by a current against a rock that leans over her at the waterline, she stood 9.6 m higher from one step to the next, over the wall (1 of 4 swims of `course_one`).
- ROOT (`swimmer_locomotion.gd` update): in the air her height is counted from the ground under her. It was re-based when she moved on over other ground, but the rock pushes her aside after that; the next step found the ledge where the last had counted from the sea floor 12.7 m lower, and added those to the ledge. Now every step re-bases what it finds; where the ground is higher than her feet she stands up onto it as out of a swim.
- `test_girl_ledge.gd` (new): E1 to E4; without the mend E1, E2 and E4 fail by 10 m a step. Four swims of `course_one skims`: at most 1.3 m out of the water (11 m before).
## 0.6.0-dev (29 Dec 2026, damage thread): the ship takes damage from every side
- Gary: "Combine the best parts of previous version", "The engines need to be able to be dented/ damaged. The front and back", "Glass dome can be scratched. Also its frame".
- One mix (`look/ship_scars.gdshaderinc`): the hollow, the layers and the shaded edge of the second pass; the calm bare patch and the broad brushed scrapes of the first. A blow bares ONE patch, where the hollow is deepest. The haze from 4 m is gone: the far mean by amount is replaced by soft edges as wide as a dot of the screen.
- Lips: within 20 cm of an engine's front or back (`ship_scars.gd` AXLE, LIP) both walls, the rubber and the guard go in together (dent_out.w 10 and more), 42 mm at most. WHY the ring round the duct goes in less (20 mm): the duct's wall is one straight piece past the screw, which has 19 mm of room. The ring that holds the lamp's lens stays. A lip is marked over its edge and its outside alike. Screws wear no marks.
- Glass: `ship_scars.gd` _scratch(), pane() in the same list of marks, kept in the ball's own axes, as the ball turns in the hull; at most eight, none pushes a mark off the hull. `look/ship_pane.gdshaderinc`: hair lines that light up when the sun stands across them. From her seat fainter, none in the middle of her view.
- An engine is turned back to rest for touches up to 1.5 m behind its axle (1.2 before: a hit from behind was kept in the wrong place).
- `test_ship_scars.gd` S4 rewritten (faint lines on the glass, no torn paint), S14 lips (fault deep_lip), S15 glass (fault glass_greedy). For the M1: hull pixel program see the pull request (10,267 before), ball 4,721, ball from inside 1,270. Not timed on the Mac. `tools/ship_look.gd` view pane.

## 0.6.0-dev (29 Dec 2026, ships thread): scars in layers, dents that go in, a hull painted anew
- Gary: "Check values. Add more layers. If not they would still look like stickers. Can de dent system be improved too". WHY it looked stuck on: in grey, bare metal and orange paint were equally light; only the hue told them apart, and every hole had the same outline all round.
- `look/ship_scars.gdshaderinc`: each layer has its own lightness (matt scuffed paint, paint worn thin, pale primer, dark undercoat, metal with gouges), each shows by a grain of its own; a hole's upper edge throws a shadow, its lower edge is lit; a scrape leaves fine lines in the paint.
- Dents are real hollows now (`scar_dent`, called by `look/painted_shell.gdshader` for the points of the model too, so outline and shadow change): five flat folds, a crest, 2 to 6 cm deep, at most eight. Paint breaks at the crest and where the blow fell and holds on the folds. `ship_scars.gd` dents() [places, way + depth, side + how the folds lie]; `vessel_rig.gd` room_at(): never through the wall behind (0.6 of the room), never into a lamp's or wheel's ring.
- `tools/small_sub/paint.py` doubled(), apart(): the hull's paint sheet lay folded on itself in 160 places, and a piece of a gill slot's dark inside stood beside it like a crack. What turns away from the skin round it is a sheet of its own now, laid out again until nothing overlaps. New hull and skins: store `vessel/r32` (supersedes r31, and r20's four pictures).
- `test_ship_scars.gd` 20 (S11 in metres, S13 wall and ring, fault thin_air), `test_sub_model.gd` 32 (SM19 paint sheet, fault sheet). For the M1: pixel program 10,267 instructions (10,103), corner program 1,139 (858). Not timed on the Mac.

## 0.6.0-dev (29 Dec 2026, ships thread): scars that look like damage (first pass; its dents only turned the light)
- Catalogue: "Damage looks like flat grey stickers." `look/ship_scars.gdshaderinc`: a hard blow dents the metal (a smooth hollow with a raised rim, `ship_scars.gd` dents(), the worst six: it turns the hull's direction, not its outline); the torn edge of the paint is a lip 3 to 4 mm wide that catches the light up close; what lies bare is bright brushed aluminium that mirrors the water.
- `ship_scars.gd` sides, `vessel_rig.gd` skin_side: a scar knows which way the hull looks where it was knocked. WHY: scratches were laid on from the hull's three axes and bent in a sharp V where two of them met; now the rock's teeth cut planes that hold the way it went and the way it pressed, straight over every bulge, and a side that the rock never saw keeps its paint. One reading of the grain for a scratch instead of two.
- The painted 03 stayed whole over bare metal: it was as rough as rubber, and the scars tell stuffs by that. `tools/small_sub/recoat.py number` (built models), `build.py` (a new hull).
- `_grain()`: straight cracks between flakes in the lacquer, and beside how fast the paint holds, which way it holds faster.
- `test_ship_scars.gd` 19: S11 dents by the blow (fault soft_metal), S12 the number is paint (fault rubber). `tools/ship_look.gd` SCARS uses the skin's direction.
- Not timed on the Mac. A hull that was never knocked costs nothing more.

## 0.6.0-dev (29 Dec 2026, speed thread): no coral blinks when the lens changes or the camera jumps
- What you will see: corals no longer vanish for a picture or two when she holds up the camera, zooms, puts it away, or the view jumps. Gary, 29 Dec 06:20Z, on the sound film: "Also there were major coral popping ins in the last footage."
- Root: `ReefCell` gave the graphics the new viewing distances of every level at once (`reef_win`), and the corals that fit them only when the worker had picked them, one or two pictures later. In between, a coral whose level had just closed had none. Now both arrive together (`_send_win` in `_apply`). And when the eye jumps farther than the last pick reaches, the pick is made at once (`_serves`, `_at_once`; about 7 ms once, never while she swims). `AO_REEF_JUMPS=0` = without the second part.
- Test: `test_reef_blink.gd` counts, picture by picture, the corals in view that no level draws: none in 144 pictures; with `--fault` two thirds of them have holes, up to 1,218 corals at once.
- Small corals in beds (Canyons, First Cave, coral trees) throw their sun shadow again: since this morning's kept shade they were taken for swaying plants and left out (`kept_shade.gd` `_bed_level`, `_moves`; `test_kept_shade.gd` KS16, fault bed). Found by the coral trees thread.
- The game closes when it is told to: Godot 4.7 can fall asleep for good at quit while drawing programs still wait in line to be translated (nightly of 29 Dec: `test_graphics` "ALL GREEN", then three hours of nothing). An autoload, `adapters/godot/quit_clean.gd`, waits for the end of that line first. `tests/run_quit_clean.sh` (`AO_QUIT_CLEAN=0` = the fault). When a newer Godot has cured it QC2 says so.
- In the tree, not in the picture: `look/own_light.gd` (`AO_OWN_LIGHT=1`), corals lit by our own few lines instead of Godot's whole lamp program: the same picture at three views, mean difference under .001 of 255 (`test_own_light.gd`), about 3,100 of 5,700 steps a pixel fewer by the M1 weights, not timed; joined to the sun in `world_root.gd`, steps aside while a lamp reaches the corals; still to be looked at in the whole garden. `tools/coral_knobs/`: pictures of a coral's bumps in place of its triangles, and a coral searched in a small volume; worn only when a coral has its files, and none is in the store yet.
- `tools/fetch_fast.py`: all of `assets.lock.json` in about a minute and a half, many at a time.

## 0.6.0-dev (29 Dec 2026, grass thread): the long grass goes with the water she moves
- What you will see: wherever she swims low over a meadow the grass parts, lies down and closes slowly behind her, in every direction, also the way the tips point; and with nobody near, slow waves run over the bed and no two blades stir alike. Gary, 29 Dec: "need a bigger force, capsule so the impact of the girl is more prominent", "if they are too stationary like they are now, they read as plastic".
- Root: a leaf answered only what touched it, and she swims with her body a hand or two over the tips. The water between was not there. Now it is: `adapters/godot/water_sheet.gd` + `look/water_sheet.glsl`, a flat square of 10 m of moving water that follows her (128 x 128, the method of the fog video Gary shared, after Stam 1999), pushed by every limb, fish and actor (`GrassField.stir`).
- `look/leaf_chain.glsl` 0.2.0: what of that water goes across a leaf turns it, over its whole length; a sharp bend evens out (EVEN_S); 1.2 s to come back instead of 0.9; 8 rounds instead of 5.
- `PlantSway.life`: the waves of the bed itself and each leaf's own stir, in the shared curve, so the clip tests know them. `LeafRoom.FREE` tells a leaf that stands clear but within reach of a rock, which gets less of the water.
- `look/ribbon_grass.gdshader` `nap`: the top of the bed takes the light by how far it is laid over, as velvet does.
- One system for all long grass: the garden's bed, the outer beds and the garden's plants all use it. `AO_GRASS_STIR=0` = as before; `GrassField.set_stir(false)` in a running game.
- Tests: `test_grass_wake.gd` (fault dry), `test_grass_rocks.gd` (fault norock), both need the renderer (nightly). Cost: 11 % more at the corners of the leaves, nothing at the pixels; the sheet itself is not timed on the Mac.
- `tools/lagoon_dress/meadow_film.gd`: the garden's meadow with the real girl alone on sand, for films in 3 GB instead of 13.

## 0.6.0-dev (29 Dec 2026, sound thread): the game has its first sound
- In on Gary's card of 29 Dec 05:53Z ("Yes, put it in"), as loud as the film he heard. `AO_SOUND=0`: silent; a run without a window is silent too unless `AO_SOUND=1`. Page with a sample of every sound: "Sound manifesto" (project files plans/sound/, data in SOUNDS.json).
- How it works: `adapters/godot/sound_ear.gd` turns the game into numbers and happenings, `core/m41_sound/sound_mind.gd` (no engine in it) reads `recipes.json` and says which small pieces of real recordings are heard, when, how loud and where, `adapters/godot/game_sound.gd` holds 48 voices and the mixing desk.
- Second version (his notes of 04:06Z to 04:40Z: softer crackle and breaths, stylised and calm, room for music, Atlas's language and rotors, "let the picture lead the sounds"): the ear measures the picture (how large she, Atlas and the nearest fish are in it, how much bright surface is seen) and the mix follows; Atlas has a motor, rotors, thrust, a pass with its rise and fall, and twelve words on the music's own scale; her camera is heard; number `music` makes the rest step back.
- Heard: reef by day and night, waves overhead, breath, bubbles, arms and legs, water past her, jets, dive, leap, open air, fish and schools, Atlas, her camera. Not yet: what she touches, ship, caves, storm, animal voices, music.
- 158 recordings under CC0, CC BY or US government (`core/m41_sound/CREDITS.md`), 26 MB, store `assets/sound/sound_r4.tar`.
- Checks: `tests/run_sound.sh` (S1 to S12, seven planted faults, licences), `tools/sound/mix_check.py` (fourteen: loudness, peaks, jumps, sharpness, rests, walls, width, room for music, calm...), `tools/sound/heard_check.py` (is each thing plainly heard through the rest). In others' files: `bubbles.gd` says which bubbles were born (only when asked), `game_root.gd` has the plug.
- Usual cost .5 ms a tick on the cloud, not timed on the Mac. Known: her breath is several people's and is lost under jets and while Atlas shows something (soft on purpose); the mix is darker than the first.
- In the ship's cabin the sea stays outside (number `aboard`); the ship itself is still silent.

## 0.6.0-dev (29 Dec 2026, girl's look thread): rounder locks with soft points; her hair goes under the headphones
- `tools/girl_light/locks.py`: the same 71 locks and the same big shape, built rounder: long thin tips that close softly, one smooth bend along three joints, strands that gather into one point, a baked soft shade where a lock lies on another. No lock ends in an ear cup or in the band any more (347 points did). WHY: two blind judges (28 Dec): hair beside cheek and ear flat and stiff, a boxy step at the headphone. Gary: the chunky locks stay.
- `tools/girl_light/head_gear.py` (new): where headphones, band and strap begin and end, read from girl.glb, and the check that no lock runs into them.
- `look/girl_hair.gdshader`: `shut_k` (that shade), `loose` (the ends have a form of their own; the crown stays one calm round). `adapters/godot/girl_model.gd` FINISH: 0.9 and 0.4.
- Her hair no longer runs through her. CAUSE: a lock is a hand broad, but only the thin line in its middle (its joints) felt her. Now every drawn point does: `tools/girl_light/touch.py` (new) turns head with headphones, jacket with collar and pack, neck and shoulder into four small rooms of numbers (how far to the surface, which way out; 3 MB in all), and `look/girl_hair.gdshader` touched() lays each point back on her, never deeper than it was made. Off: `AO_HAIR_TOUCH=0`. WHY: Gary, 29 Dec: "ensure hair doesnt clip anywhere first before merging". Length of seen cuts a moment, swim, turns, all ways, arms flailing, landing, leaps: 512, 508, 552, 396, 532, 582 mm before (the hair of 25 December: about 1,100), 17, 11, 2, 1, 1, 11 mm now (a fuller build, `HAIR_FULL=1 python locks.py`, not in the game: 16, 16, 2, 1, 1, 10), most of it thin edges at the pack's straps.
- `girl_hair.gd`: GRIP: what an ear cup covers is held there by its pad (two ends slid out over her cheek when she braked); an end whose lock comes from her side of a cup can't come to stand on its outside. `locks.py` behind(): hair from behind stays behind her ear; `FULL` = how broad the locks at the back and beside her ears are.
- Her skin: no red glow at the temples between the locks (`skin_paint.py`, `skin_calm.py`: thin skin is ears, nose and fingers only).
- Assets: `assets/girl/hair/` hair_r5.tar (57,000 triangles near, was 66,120), the temples in `girl_skin_coat.png` (in light_r25.tar). `girl_touch.bin` (new) in the same tar. Tests: `test_girl_hair.gd` H9 to H13 (new). Still open: locks cut into one another where they cross. Not checked: the garden's own light, the Mac.
## 0.6.0-dev (29 Dec 2026, coral trees thread): the crust of the coral trees, seen from the leaning trees' side
- What you will see: no loose pale flakes on the wall under the right one of the two leaning trees, no pale ribbon along the big root in front of the left one; its warts and flowers show more. All else as before. In the game on Gary's card, 29 Dec 12:59 Bangkok, "Yes, put it in".
- Root of the flakes: the shader asked each pixel how steep the stone is, so every bulge of a wall that leaned a little less got crust, and seen from above a wall is only a line. Now `tools/rock_cast/crust_map.py` 0.2.0 (`lies`) works out how the stone lies over a hand or two and leaves walls out of the picture.
- Root of the ribbon: the coat of fine hairs whitens what one looks along, so the flat crust was white and the root's steep side beside it dark. It is worn off towards the line on both sides of it (`crust_worn` in `look/crust.gdshaderinc`), only where the root's side is steep (`flank`: the green channel of `_y.png`; one height is enough since walls are out). Worn off everywhere it drew a dark red band across the broad root ends.
- Pictures made with crust_map.py 0.1.0 must be made anew. Store `coral_trees_crust_r2.tar` supersedes `coral_trees_crust_r1.tar`.
- `tests/test_crust.gd` C4: no crust on a wall (0.8 %, limit 2; a picture with the walls left in has 6.8). Weight on an M1 Pro as before (stone with crust 13,652 instructions, 13,606 before; the wood the same).
- Still rough: at night the crust is a little greyer than its root. Not timed on the Mac.

## 0.6.0-dev (29 Dec 2026, face paint thread): her skin is painted by what blood and sun do
- `tools/girl_light/skin_touch.py` (new, called by `skin_paint.py`), `suit_fine/shut_in.py` (new, once on girl.glb): the blue of COLOR_0 on her brows is 0.3 now, not 1; what looks for her brows by it takes everything over 0.2 (`tests/test_brow_trail.gd`).
- `adapters/godot/girl_model.gd` FINISH: `turn_k` .35 (skin), .4 (hands). Assets: light_r25.

## 0.6.0-dev (29 Dec 2026, ecosystem thread): a pair of foxfaces for behind the stone wave (in the game since 1 Jan)
- `core/m35_lives/shy_pair.gd` 0.1.0, a mind "shy" of `blockout/blockout_dwell.gd`, on `couple.gd`: two that never come to look at her. They hang before the open water, a sign through the arch; when she has come near, one stops, nose down, spines up, side to her, its mate a moment later; faster than .9 m/s they go behind the fans. `study(id)` holds one still, side to her, for Atlas's scan; `broadside(id)` says which way it turns. `spines(i)` raises the back fin.
- `core/m35_lives/couple.gd`: a pair that turned with one fish at each end of a short row asked for a crack beyond the row.
- `tools/blockout/couple_place.gd`: words `len`, `under`, `camera`, `hidden`; room for the mouth in the crack and .52 m round the hiding place (they overshoot by up to 2 cm, in flight by more).
- `world_dress/calm_garden_foxfaces.json`, `sandboxes/grey_foxfaces/` (pass numbers `PASS.md`), `tests/test_shy_pair.gd`, `tests/test_foxfaces_garden.gd`.

## 0.6.0-dev (29 Dec 2026, garden picture thread): the stone wave; only stones that touch are joined
- `adapters/godot/scene_place.gd` `_meet()`: two stones are joined where their skins come within half a metre of each other (`MEET`, read from the other's block of distances), with the stone they touch most; before, all whose boxes met were joined with the biggest box. A joined stone needs a skin of its own (208 bytes of the 64 KB that a Mac takes in one picture): the wave's wide box joined 19 stones, and the calm garden's fullest picture took 49.6 KB. Its light copy for the maps wears the joined skin too, so the shared one is no longer handed over beside it. With the wave: 45.4 KB, without it 45.2.
- A stone's row in `scene.json` may say `"paint": {...}`: numbers for this one stone's skin. `look/rock_surface.gdshader` `life_shade` (1 = as before): how much of its own shade is painted on it. Under a roof that she swims below, the water's own light and the painted shade counted twice, and the roof went black.
- `world_dress/dress_cell.gd` coats "shore" (warm pale stone, moss as its quiet kind) and "moss". `sandboxes/calm_garden/profile.json`: a place of sun on the red fans behind the opening.
- `tools/rock_cast/sand_bank.py` 0.9.1: drifts that stay (`--keep`) keep the light of the open sand beside them. `tools/perf_runner/handover_count/run.sh`: `WAIT` for machines that have to swap.

## 0.6.0-dev (29 Dec 2026, crabs and shrimps thread): eyes that sit in the head
- New bodies for `cleaner_shrimp`, `banded_shrimp`, `glass_shrimp` (store `shell/r9`; supersede r6, r7, r8): `creatures/shell/shrimp.py` `eyecup`, record word `eye.cup`: the stalk's shell runs on round the ball, higher over the top; its edge shades the ball. No new bones. Middle level: 8,772 / 7,220 / 8,458 triangles, as before; near level + 1,092 (within .9 m only).
- `fish/shell.gdshader`: the light in every eye is a window with a soft edge, white in the core, blue at the hem. Where the picture's alpha is 0 on an eye's ball there is no eye but the cup's dull skin: from .9 m on the cup is only that picture. Bodies without a cup have alpha 1 there.
- `tools/shell_shot.gd` LODM=.05: the level for far away, seen close. `tools/blockout/cleaner_shot.gd` draws small while it waits (undrawn frames piled up memory until it hung).
- Maker, not in the game: the next bodies of the harlequin and the porcelain crab (`flap`: a tail folded under the body; `pick`: tiny last legs). `creatures/shell/README.md` 1.4, 1.5.

## 0.6.0-dev (29 Dec 2026, crabs and shrimps movement thread): the clear shrimp calls with its long arms
- `fish/shell_ways.gd` `_do_sway`: `sway.arms` [out, up, back]: the long arms are raised in turn as the body rocks, a little behind it. A kind without it moves as before.
- `fish/shell_ways.json` clear shrimp: arms held wider at rest (`arms`), raised in turn when it calls or dances (`sway.arms`), out of the way of the small hands while it picks (`pick.arms`). WHY: its new body holds the banded arms out in front, and there they hung still while the rest of it danced; from the front one was lost among the legs.

## 0.6.0-dev (29 Dec 2026, ships thread): the lamps' switch, fat and stubby
- Gary: "can make the level bigger/stumpier, cartoonish light switch." `tools/small_sub/sub_b.py` key, collar GATE: a round club on a ball, 38 mm wide and 30 mm thick (26 and 10 before), 39 mm long, thrown 26 degrees up and down; a small light in its end (`on_end`; `look/sub_line.gdshader`: by day it outshines the sunlit paint round it). `cabin.py` KEYS, SIGNS: the left group moved so that every distance stayed (12 mm from sign to control, 32 mm to the next pair). `small_sub.json` controls.lamps, `reach.py`: her fingertip meets its end.
- `build.py`: the painted 03 gets the coat's own roughness when the hull is built anew, so that it can chip with the coat (the scars tell stuffs by how rough they are).
- Near model 107,700 triangles (limit 108,000). `test_sub_model.gd` 30, `test_sub_play.gd` hands 17, called 22, quiet watch 12.

## 0.6.0-dev (29 Dec 2026, ecosystem thread): homes for the yellow boxfish and the longhorn cowfish; a small fish keeps its belly out of the sand
- Two homes in the calm garden (Gary 29 Dec, on their film: "Yes, put them in"): the young boxfish among the rubble before the pale lilac coral [0.72, -4.6, -8.95], roaming 0.3 m, the half-grown cowfish on the sand beside the pink coral [-1.6, -2.0, -8.95], roaming 0.8 m (`sandboxes/calm_garden/profile.json` "schools", seeds 8 and 6). Found by measure: every spot along her way where the sand is flat, shelter stands near and she sees it from 1 to 2.5 m.
- With them the garden's fullest picture took 59 of the 64 KB the Mac's hand-over buffer holds (limit 48; 47.5 without them): the girl and all schools came in one picture. `GameRoot` now draws one between them: 43 KB (tools/perf_runner/handover_count).
- Mended for every fish: one that was done with its food swam off no higher than it had fed, and where the ground climbs its belly hung in the sand for up to ten seconds (a boxfish of 3 cm: 50 looks of 540; now none in two of three runs, and 36 of 540 beside one piece of rubble in the third). `journey.gd` BELLY = how high a fish swims that neither eats nor sits, LOW = and one that eats.
- `tests/test_calm_homes.gd` H1 to H4: out of rock and coral, near its home and moving, near the ground, near her as she swims by. `tools/homes_live.gd`: "alone 0" and "beside" = a camera that swims beside a lone fish.

## 0.6.0-dev (29 Dec 2026, ecosystem thread): animals mind how she comes, not each stroke; every play starts fresh
- What you will see: swim gently and the snapper that comes to look at her does come; it no longer flees at every stroke. A dash frightens as before, at once.
- Root: every mind was given her speed at that instant. Since she swims in strokes, a gentle 1.15 m/s peaks at 1.6, over the 1.5 at which a snapper starts: four flights in 40 s, at her face after 65 s (`run_grey_meeting.sh` M9, limit 50; now 44 s). `core/m32_game/actor_registry.gd` now keeps each actor's `pace` (the mean over about a stroke, or at once what no stroke at that mean would reach) and every plug in `blockout/` passes that on. The water she stirs still follows her true speed. Test: `test_pace.gd` P1 to P4.
- Nothing is remembered from one play to the next while the game is tested (Gary, 29 Dec: "Game still at its testing phase. No persistence"): `blockout/keeps.gd` is the one switch for the clownfish family, the grey days and the young coral tree; `AO_KEEP=1` brings the saving back. Test: `test_keeps.gd` K1, K2.
## The triggerfish has its own mouth (29 Dec, fish maker thread; in the game on Gary's card, 11:09 Bangkok, "Yes, put it in")
- What you will see: its mouth is small and low on the snout, under a tall round upper lip, with ochre lips, as read off living fish. Before, the mouth was borrowed: too high, brown, and hardly a mouth from the front. The blue band over its snout has no crack any more.
- Its gill slit is a fine dark line in front of the side fin. Before, it stood open, with hard flat blue pieces inside, seen from straight aside.
- WHY: the maker lays the lower lip of a gill slit in under the cover, and asked the cover's first faces which way that is. This cover's edge is cut off square: those faces are a hair wide and turned to and fro, and sent the lip the other way. Both sides of the slit are asked now (`cage/near.py _gill_shut`, `tests/test_gill_shut.py`). Of the 17 fish in the game only this one had the fault.
- The face reader (`species_tracer/faces.py`) takes a mouth this small and steep.
- Pack: triggerfish r5 `_dec29`. Its record is in `creatures/maker/records`.
- Still rough: the folds over the lips look a little stepped from a hand's width away. The edge of its cheek plate can't be seen on a living fish, so none is drawn.

## 0.6.0-dev (29 Dec 2026, caves thread): rooms of a level turn into each other
- What you will see: swimming out of the First Cave, the light changes softly from the blue hall to the bright way out. Before, it jumped in one frame.
- `world_root.gd` `room_step`: only the strongest of a level's "rooms" counted, each mixed with the open level alone, so where a hall gave way to its door one light replaced the other. Now overlapping rooms share her by how far she is in each. One room alone is as before. Test: `test_level_light` T26 (fails on the old code: a jump of 1.5; now .045).
- `core/m35_lives/hang.gd`: a hanging cloud thinks in .145 ms a step where it took .237 (420 fish): settings are read once a tick, not once a fish. They swim as before (6,000 steps beside the old code: .007 mm apart). The First Cave had sat on C8's limit.
## 0.6.0-dev (29 Dec 2026, ships thread): four controls with four shapes, a brow over each display, and glass one believes
- Gary: "The buttons can be of a different shape no need to be all round", "Maybe the sign can be separated", "unify the crescent moon and fish into one symbol", "Need better spacing"; on the brow: "Is it a good fit here"; "CRT: just some slight yet tasteful screen optics effect. To sell the illusion".
- `tools/small_sub/sub_b.py` key, collar, sign; `signs.py`; `cabin.py` KEYS, SIGNS: Atlas = an ivory shield, pressed; lamps = a paddle thrown up and down; sonar = a square plunger with a rib; the quiet watch = a slider whose slot fills with warm light (`small_sub.json` controls.watch.slide, was rock). Each sign lies on the leather to the left of its control, 12 mm from it, 32 mm from one pair to the next, on both sides alike. `look/sub_line.gdshader`: a sign is print that daylight lights, with a little light of its own at dusk, and lit while what it says is on: one rule for all four, amber = on, pale = off (`on_call`, `on_lamps`, `on_sonar`, `on_watch`; the rings round the keys and `on_beam` are gone; new `on_end`, `on_slot`).
- `cabin.py` brow, browed: a padded brow grows out of each display's case and bends down along her line of sight. From her eye it hides nothing of the picture and takes next to none of the ocean (the case's outline grows by about 3 %). `look/cabin_finish.gdshaderinc`: its seam. `face()` finds the skin between two steps instead of at one (signs and rims lay up to half a millimetre uneven).
- `look/display_glass.gdshaderinc` tube_lines, tube_round, tube_sheen, used by both displays: fine lines (2.4 mm) that are gone before they could shimmer, a picture a little weaker toward its corners, the bright water overhead as one soft sheen that ends where the brow keeps its light off; the left picture's light runs out softly into the black round it, and Atlas's picture settles as it comes up. Nothing of it moves. `optics` 0 = flat as before. `display_pane.gdshader` is mixed with premultiplied alpha now, so that it can darken as well; the right glass stays when the display is dark (`small_sea.gd`).
- Weight: near model 106,900 triangles (106,400 before), middle 37,500 (39,600), far 13,000. `test_sub_model.gd` 30 (SM15 now looks from her eye all the way to the picture, fault brow; SM18 new: the signs keep their distance, fault crowd), `test_sub_play.gd` hands 17, quiet watch 12, Atlas called 22.
- Not timed on the Mac.

## 0.6.0-dev (29 Dec 2026, speed thread): small fish throw a real shadow, everywhere
- What you will see: a fish shorter than a hand that swims close to her has its own shadow on the sand (a clownfish 90 cm away had none, a cowfish a striped one). Everything else looks as before. Gary's card, 29 Dec: "Yes, give them shadows".
- How: the sun's shadows that are drawn once and kept (`adapters/godot/kept_shade.gd` 0.2.0, PR 883, 947, 950) are now ON in every place, in place of Godot's own. `AO_KEPT_SHADE=0` = as before.
- Root (a shadow missing at the pink ledge): a tile asked for while no picture was drawn (window hidden, still loading) counted as drawn and stayed empty for good. It now steps on only when a picture has been drawn since. Test: `tests/test_kept_shade.gd` KS13 (fault hidden).
- Root (the calm lagoon's corals without shadows, found by the approved picture LC1 before this went in): its reef stands beside the place, so it was never named to the kept shade. Now named (`test_level.gd`), and the kept shade asks once everything is gathered, and for whatever comes later: does anything throw a shadow that I don't know? As long as something does, Godot's own shadows serve (the open world, whose ground comes as she swims). Tests KS14, KS15 (fault stranger), and `run_look_check.sh` says so if the lagoon falls back.
- They are ready before her first picture: 256 tiles are drawn while the place loads (`at_once`), before it took three seconds.
- Every swaying fan and anemone is in the shadow's picture once, in the shape its distance needs: pink ledge 647,000 to 145,000 triangles a picture.
- For the Mac run of 29 Dec: `tools/perf_runner/place_time.gd` (`--questions now29`, the ship near and far, from her seat in the cockpit), `mac_session.sh` steps `garden_now29`, `garden_was29`.
- The ship's two headlights are off by day, when nobody sees what they throw (`vessel_rig.gd` LAMP_COUNTS; `AO_LAMP_COUNTS=0` = as before); their glow in the water stays. Root: a lamp is asked at every pixel within its reach (20 m), however faint, and theirs were never off. Same picture (at most 1 of 255 per 16-pixel block, sand at 11 AM); the ship cost 2.9 ms on the Mac from 6 m and from 14 m, not timed since. Test: `test_place_speed.gd` PS17.
- Mac run 12 (29 Dec, 8:53 AM Bangkok), Quality, ms a picture: pink ledge 36.2 (28 Dec: 45.5), way in 30.4 (33.4), her swim 36.4 (39.5), no stop over 0.06 s (2.9 s). The kept shadows save .1 to .8 ms.
- Not worn by anything: a coral's fine knobs as a picture on a smooth shape (`world_dress/reef_cell.gd` `knobs`, `look/seabed_surface.gdshader` CORAL_KNOBS; tools and how to: `tools/coral_knobs/README.md`). Tried on the pink table coral: its knobs are too deep, it looks flat from 3 to 9 m, so it keeps its real ones. Domes and plates next.
## 0.6.0-dev (29 Dec 2026, light thread): the bend at the water's own height round what floats
- `look/port_view.gdshaderinc` 0.3.0: `sea_level_at(p)`, a tilted plane round the floating body nearest the eye (globals `sea_here`, `sea_here_tilt`); `sea_seen`, `sea_true`, `look/sea_top`'s look-up and `look/sun_screen.glsl` bend there. No body: water_y, all as before.
- `sea_touch.gd _plane()`: from the body's parts and the waves; full up to 3 m radius, none from 6 m (PLANE_R). About 3 us a tick.
- Known: `test_splash` SP10 (time a tick) is over its limit on a slow machine with or without this.

## 0.6.0-dev (29 Dec 2026, caves thread): the First Cave, built anew from the game's reusable rocks
- What you will see: a hall of layered rock with one torn opening, the sun's rays falling on a heap of fallen stone with red tufts, orange cup corals and olive moss, three sharks asleep round it, a cloud of silver fish under the roof, and a far opening that glows. Judged blind beside the old Blender picture by four judges: 7.1 against 6.7.
- `sandboxes/canyons/cave_rocks.json` (71 rocks, 624 small stones, tufts) stands "beside" the level; its ground is `ground_cave.b64`. No shells, no patches: every rock is closed, and the light is the world's own sun of 14:36 through the opening. The old cave's walls (`cave*`) and its sheet of sand are no longer in the record; their files stay in the store.
- `beam_edge` (a level's "water" or one of its rooms): how soft the rim of a ray is, x what the sun's disc makes. A rim never grows wider than the hole (`GOD_RIM_M`), or a pale copy of the hole stands beside each ray.
- A room of a level may have its own waves over it ("rooms": "sun", `SunMap.room`): the cave needs strong ones for its uneven rays, the open canyon keeps its own calm ones and its light of before.
- The walls at the cave's door wear the cave's close-up skin (`ledges.other`: "crust").
- Animals (ecosystem thread): beds, noon walk and way home by night fit the new rock. `blockout_hang.gd` and `blockout_lamps.gd` think at the beat of the school that draws them; they ran twice as often as any picture showed.
- Tests: the visitors of `test_canyons.gd` swim the new way; C7 counts the growth on the cave's own rocks; C9 and C10 of `test_chimney.gd` count rocks that stand beside a level; `test_place_sand.gd --canyons` looks at the cave's floor (there is no extra sheet any more).
- Moss and mood (Gary: "Moss work?", "how can the scene and vibe be improved"): the lit rocks wear a closed olive turf with short tufts and moss hangs at the roof opening (`tools/reef/kit/cave_moss.py` 0.2.0, `cave_fringe.py`), corners are darker, the pool of sun is warmer, a small silver school stands in the light. Four blind judges, both orders: 7.8 against 7.3 before. Not timed on the Mac.
- MENDED, `scene_place.gd`: the solid shapes of loose stones took their place back from the MultiMesh. A run without a screen does not keep those, so in tests they all stood in one point. With true places the sun never reached the old shark's face; the stones in the opening are fitted anew so it does.
- How it was made: project files plans/open_world_map/audit_dec28/ (rock table, rubble, dripstones, tufts, skin, slim.py, pack.py).

## 0.6.0-dev (29 Dec 2026, crabs and shrimps thread): the clear shrimp's new body, glass that keeps its rim
- `assets/creatures/glass_shrimp/`: new body, `shell/r8/glass_shrimp.tar`, built by `creatures/shell/shrimp.py urocaridella_antonbruunii` (README there, "Glass with a heart"). Same bones, the arms rest further forward.
- `fish/shell_hair.gdshader`: a wall of clear glass no longer loses its rim where its picture is squeezed (at the outline it was a row of dots). `rim_pow`: how thin the rim is; `rim_light` (0 = as before): light that runs along inside the wall and leaves it at the outline. WHY: a rim that only mirrors the water beside it is not seen before that same water. `glass_shrimp.gd` sets both, and `marks` 1.0, `mirrors` 0.7.
- `fish/harlequin_shrimp.gd`: moves outer mouth leaves with knees (`jawa..c`) where a body has them; today's body has none and moves as before.
- `core/m35_lives/clean.gd` `longer`, `blockout/blockout_cleaner.gd _longer()`: the cleaner walks as fast round a brow as along a flank. WHY: the mind takes a fish for a tube; where the head bulges the same step was twice as long on the skin, and with this morning's squirrelfish pack it jerked (K3 2.13 mm a picture, limit 2; now 1.40).

## 0.6.0-dev (29 Dec 2026, light thread): the horizon from high up
- `world_root.gd`: over 80 m the camera's far plane goes out to the curved sea's edge (the ring mesh reaches 32 km); below, VIEW_FAR_M as before.
- `look/sea_top`, `look/sky`, `look/agx_post`: the sea melts into the haze at its curved edge, `low` under the level, not at the level line. 0 for an eye up to 2 m.

## 0.6.0-dev (29 Dec 2026, girl's look thread): the panel under her arms is sewn into the jacket
- `tools/girl_light/suit_fine/sunk.py` (new), `top.py` gusset(), seam(), lies(): the knitted panel lies 5 mm lower than the padding, which rolls down to its seam all round and puckers there; seven ribs with the collar's colour and small stitches. WHY: it was only drawn on the cloth, at one level with it, redder than collar and cuffs, and read as a sticker (two blind judges, 28 Dec).
- `panel.py` CALM, `sheet.py` evened(): a sewn line that meets the panel follows evened cloth. WHY: drawn by height it ran in loops over the crumpled cloth and looked like loose thread.
- `assets/girl/light/`: girl.glb (jacket only: 2,380 points more up close), girl_suit_fine_color.png, girl_suit_fine_relief.png, all in light_r23.tar. Face, hands, hair and weights as before.
- Clipping with her arms flailing: 1266 mm of cut a pose before, 1267 now. Not checked: the garden's own light, the Mac.

## 0.6.0-dev (29 Dec 2026, ships thread): the ship's map, and displays that read at a glance
- `adapters/godot/ship_map.gd` (new) + `look/ship_map.gdshaderinc`, `look/ship_map_keep.gdshader`: the map on the left display. It remembers: each new look of the sea floor map (tops of rock and coral) is written into a square of 256 m wrapped round the world, half a metre a dot, one small pass every 12 m of way; the glass reads it as a relief, 46 m from foot to top, 64 m at speed. Signs: Atlas, vessels within 400 m (with their heading), doors, what the sonar met; at the rim they keep apart and carry their distance. Under a roof it shows what the ship felt with rays. Prior work: our own first map (26 Dec, `look/sub_sea_map.gdshader`, removed) and Thalassa v20.19 cockpit-mfd.js, terrain scan.
- `cockpit.gd`: Atlas's camera is drawn only while `feed.big` says that it matters, and 1.5 s after (`stays`); before, for each look of his. So it costs less than before.
- From the robots thread's branch: `feed.big` (`atlas_mind.gd`, `atlas_feed.gd`: once per species, then not for 3 minutes) and a scan cut short comes again (`atlas_meets.gd`). New here: `atlas_feed.gd` LONGEST, FILLS: how close he looks goes by the animal's size and distance; `look/atlas_sight.gdshaderinc`: water deep blue, warm for whatever he looks at (an orange fish got a third of the light a pink one got), a ring round it.
- `small_sea.gd` 0.4.0: DIM .80 (was .35), the small ship is a third larger in open water and the ground reaches 17 m (was 15), words behind the glass with a dark outline, dots for friends out (the map has them). `small_sea_near.gdshader`: the warning is a standing shield (height, place and colour say how near); it goes behind the ship where it is behind it. `small_sea.gdshader`: rock as high as the hull is pale, only what is near is warm.
- Tests: `test_ship_map.gd` (new; faults north, clump, always), `test_sub_play.gd` "Atlas on the lid" (his picture for a species he does not know, the map else; fault known).
- Not timed on the Mac.

## 0.6.0-dev (29 Dec 2026, fish maker thread): ten fish repacked with the full living eye outline
- `assets/creatures/`: idol, surgeonfish, triggerfish, hawkfish, batfish, butterflyfish, silver sweeper, flashlight fish, foxface, squirrelfish, all new packs `_dec29` (root CHANGELOG.md). They are the first to carry `film_tight`.
- `fish/creature_school_mesh.gd corner_held`: the mouth's corner is found on a short stiff mouth too. WHY: it asked for skin held nine tenths by the corner's bone; the triggerfish has 0.89 at most, so its mood no longer reached its mouth (S48).
- `tests/test_school.gd`: S45 counts clear fin skin too (it left out everything clearer than half, and called a fish with clearer side fins denser); S46 knows `film_tight`.

## 0.6.0-dev (29 Dec 2026, fish maker thread): the wet film's clean line is read off the maker's own channel
- `fish/creature_school.gdshader`: with `film_tight` 1 the turn of the skin comes from UV2.x (`creature_school_mesh.gd` fills it from COLOR_0 alpha of a near level that says so); older packs keep the reading by triangle. One derivative less per pixel for new packs.

## 0.6.0-dev (29 Dec 2026, light thread): the moon's path; a clean horizon
- `look/sea_top.gdshader` 0.16.0: by night the mean glint comes from the slope half way between eye and moon and the share of facets that have it, with more steep ones than a bell curve. By day (sea_glint_soft 0) pixel for pixel as before.
- `look/sky.gdshader`: down to the curved sea's edge, sqrt(2 h / R) under the level, there is sky; far sea was painted there.
- `look/agx_post.glsl`, `agx_effect.gd` (sea_y, sea_melt, sea_waves in the camera matrix' last column): the sea's last half degree is graded as sky as far as it melts into it. `sea_melt_lift.y` is not used any more.
- `tests/test_horizon_row.gd` HR1 to HR3: no row gets brighter from the sky down over the edge. Old game: 17 (night), 38 (blue hour) of 255; now under 1.

## 0.6.0-dev (29 Dec 2026, boxfish thread): no pale stripe down the middle of a flat belly
- What you will see: the yellow boxfish and the longhorn cowfish lose a thin pale line down the middle of the belly, seen from right below; only a belly as flat as theirs shows it. No other fish changes by more than the one row of faces along its middle.
- WHY: the skin's mirror faces the fish's own side, and which side that is was read off the sign of the normal. On the midline that is zero, so the right half's midline had the left half's mirror and the row of faces beside it turned through every direction between. `fish/creature_school.gdshader` `own_side` reads it there from the way the half's own map turns.
- `tools/fish_close.gd` has the view `keel`, from below.

## 0.6.0-dev (29 Dec 2026, fish movement thread): the yellow boxfish and the longhorn cowfish swim their own way; a body that is a hard box
- What you will see, once they are placed (nobody is yet): the boxfish whirrs along on its small fins, spins on the spot with its shut tail as a rudder, pecks in quick taps and backs out; the cowfish hangs over the sand, trims with its tail, tips on to its nose and blows the sand away with jets that rock it back, now and then three kicks of its tail and a long glide.
- NEW for any species, by a word in its record (`core/m31_school/gaits.json`, words in `fish/GAIT.md`): `body.box` = nothing before the tail's stalk bends, whatever the fish does (`creature_school.gdshader boxed()`, `school_node.gd _box_uniforms`); turns that come in surges, a shell that swings against its tail (`turns`, `recoil`); `drift` = a fish that hangs is never still; `tail.burst`; `goes.snap`, `goes.keeps`; `eats.blows` = it blows its food free.
- `tools/fish_box_check.gd`: 0 pixels of the shell move while the tail beats and steers as hard as it can; the same fish without its box is caught.
- Mended for every fish: (1) `stiff` in a record reached its fins alone, not its skin and eyes: the fins' feet slid on the flank by up to a hundredth of its length; (2) a fish that backs up stops before rock behind its tail (`journey.behind`): one backed into a coral and stayed there; (3) at its food it stays over it, whatever the current, and rises when it is too low: 5 cm a second carried a fish of 3 cm off by two lengths a second, up the slope behind it, and it never got to bite (`school_sim.gd stays`). (4) Every bite is drawn now (`fish/suction.gd`): one held its place for 2.4 s after it was done, so of quick bites only some were seen to draw water and lift sand (surgeonfish 23 of 100, wrasse and damsel half; `test_eats.gd` E8). (5) The dust a small mouth lifts shows (`fish/sand_cloud.gd`): it faded out over 12 mm before the ground, which is more than the whole puff of a fish of 8 cm; both lengths follow the mouth now, those of mouths wider than 12 mm are as they were. A jet widens on its way and lifts what it strikes.
- `tools/fish_goes.gd`: one fish filmed in the game's own light at its real size, a camera swimming beside it.
- Mended too: a fish that eats off rock stirred up dark bits of turf when it pecked at plain sand (`fish/eats.gd sandy()` asks what the ground it hit is made of).
- Tests: `test_gaits.gd` names 169 of 170 clips of 17 species on one grey body; two blind judges each named 8 of 8 of the species that move most alike.
- Gary, 29 Dec, on the film: "Yes, both", and "The dorsals might need to flap faster": their back and belly fins beat twice as fast now, and the back fin keeps half its swing when the fish hangs still.
- In the lock: ostracion_cubicus_nemo and lactoria_cornuta_nemo, r1_dec29 (boxfish_p16, cowfish_p21 of the boxfish thread).

## 0.6.0-dev (29 Dec 2026, film light thread): no white flash when the hour jumps; one layer of water for one world
- Root 1, the flash: the water is lit from below by the sea floor's mean light (`water_floor_mean`), measured in the floor map and read back some pictures later. After a jump of the hour the water kept noon's sand under an eye open for the dusk. `SeaFloorMap._tell_mean` now hands it over times what the light has become since it was measured.
- Root 2, the floor map takes its next step only when a picture was really drawn: tools that draw only what they save had steps counted for maps nobody drew.
- Root 3, picture tools: `WorldRoot.attach_camera` gave each camera its own full-screen water. A tool's camera beside the game's made two; the last one drawn won, by a hair's breadth of the camera's place, and the first was kept up to date by nobody (in the First Cave: open water's light, all white). The layer moves to the camera attached last. The game attaches one, so a player never saw this.
- Test: `test_hour_jump.gd` HJ1, HJ2 (mean light after the jump within .12 of the settled one; `-- --fault` holds noon's number: 1.0 against .33, both fail), HJ3 (one layer after a second camera). No cost.

## 0.6.0-dev (29 Dec 2026, crab and shrimp movement thread): the banded shrimp's arms keep the bend of its new body
- Its moves were made for the old low arms and lifted the new, raised ones a second time: they stood at .98 of their full length in every act. Now calm = folded (.81), threat = opened a third wider (.95) (`arms`, `defy`, `paddle` in `shell_ways.json`).
- `_do_pick`: `pick.arms` holds great arms up and away while the small hands pick under them; the arm no longer brushes the second leg (W7: 2 of 367 looks, before 6).

## 0.6.0-dev (29 Dec 2026, robots thread): a scan cut short comes again
- `atlas_meets.gd _end`: broken off before the fish of light stands = not known, it waits for her again. test_atlas_meets M12.
- Nothing is kept between games (Gary, 29 Dec: "Game still at its testing phase. No persistence").

## 0.6.0-dev (29 Dec 2026, crab and shrimp thread): a banded coral shrimp at the leaning trees
- What you will see: a new animal on the rock at the foot of the second leaning tree (30.3, 5.6), 2 m from the harlequin pair: arms raised like a boxer's with a hard bend at elbow and wrist, bands from plum to orange, rows of thorns, a milky body with a white saddle inside it, a white blaze between the eyes, blue belly and leg roots, snow white feelers that fan away from the face.
- Body: whole new, store `shell/r7/banded_shrimp.tar`, by `creatures/shell/shrimp.py stenopus_hispidus`. New in the maker: the word `arms` (arm, wrist, palm, two fingers in one skin with their joints; README "Arms that end in hands"), rows of thorns, fans of hairs that keep clear of what the eyes look at (`nets.sight`, `nets.swing`, for the porcelain crab). The one before was never in a place.
- `blockout/blockout_shells.gd` knows `banded_shrimp`; `world_dress/coral_trees_shells.json` has its spot (tools/blockout/shells_place.gd). From 5 m off an animal there lives every other tick, each in its turn: three cost no more than two did (.28 to .36 ms a tick beside the first, limit .4).
- `fish/shell_hair.gdshader`: a hair's ribbon turns to the eye (one seen edge on broke into dots) and is at least 1.6 dots wide, 1.1 before.
- The maker's records of the harlequin shrimp and the porcelain crab already hold their next bodies. The game keeps today's until Gary has answered on them.

## 0.6.0-dev (29 Dec 2026, calm garden + robots threads): Atlas scans a new species; his ears live
- IN THE GAME on Gary's cards of 29 Dec, 07:51 Bangkok ("Yes, put it in", the scan as played) and 07:33 ("Yes, put it in", the bigger ear motion).
- When and where: `core/m39_companion/atlas_meets.gd` (first calm film of a species, `field_kit.gd`); how he moves: `atlas_find.gd`, the way of the light over the animal: `atlas_scan_path.gd`; the light: `adapters/godot/atlas_light.gd` (lines on the animal's own mesh, 24,000 points of that mesh as the fish of light; no new model, no lamp with a picture); ears: `atlas_ears.gd`.
- Her view: `camera_rig.gd` `lean_at` (INF = as before); any stick takes it back at once, and it stays off while her camera is raised. The snapper holds still side-on: `core/m35_lives/meeting.gd` `study`, `broadside`; fright still wins.
- Tests: test_atlas_find, _meets, _light, _drawn, _alive. Not done: full sun, Mac cost, animals over 1.6 m (they keep the line of text), `known` is not saved between games.

## 0.6.0-dev (29 Dec 2026, crab and shrimp movement thread): the red cleaner shrimp's call fits its new body
- When it calls, its white pair now does the calling: on this body the white limbs are the long mouth limbs, and they hung still while the orange arms rose. They are held out by turns, up past the eyes, and shake (`rock.jaws` 1.4 in `_do_rock`; `rock.arms` 1.0 to .3).
- It stands a little lower and sways a little less (`stand`, `rock.side`), so its legs stay bent: nearly straight in 6.5 of 100, before 18.5.

## 0.6.0-dev (29 Dec 2026, ships thread): the ship wears the orange of her suit
- Gary, 29 Dec: "How about painting the ship closer to the girl orange suit instead of yellow"; in the game on his card "Yes, her suit's orange". Hull, engines, lamps, tail and lid are #ee9f12, the dye of her suit, instead of #fbd020. Tried beside it: #e8850f, too deep.
- Only the paint: `tools/small_sub/recoat.py` changes the colour that stands in the points of a built model, every form and every other colour stays byte for byte (assets/vessel r25; the skins stay r20). `sub_b.py` builds in the same colour from now on. Test: `test_sub_model.gd` SM17 (fault yellow).
- Known: at blue hour the hull turns copper with a little pink, where the yellow turned dull gold.

## 0.6.0-dev (28 Dec 2026, girl's body thread): her breath, her senses, small life at rest
- IN THE GAME 29 Dec 2026 on Gary's card, 07:28 Bangkok: "Yes, put it in".
- What you will see: (`AO_GIRL_BREATH=0 AO_GIRL_MOMENTS=0 AO_GIRL_SINKS=0` = as before.) She breathes: jacket, belly, shoulders and pack rise and fall, once with every stroke in every direction, slow and shallow when she hangs still (12 a minute), quick and deep after a sprint (33 a minute, 1.8 times as deep), calm again some twelve seconds later. At rest she watches her hand in the water, stretches, looks behind her, at the light, at her shoes, lets a leg swing, sighs: one small thing every few seconds, never the same twice running, gone in half a second when the stick moves. Her head and eyes go to what lives round her.
- You can SEE her breathe (Gary: "I am not seeing the torso/chest/belly/shoulder? Move with breath"): the breath sat in her jacket, not in her outline. `core/m04_body/breath_body.gd` 0.1.0 takes it through her whole trunk, one after another: hips, belly, ribs, shoulders (4 cm at rest, 8 mm before), elbows, head; her hands stay on the water and her elbows give. The jacket fills at her ribs, over the belt, and nowhere under it (Gary, on the second film: "Breath too big now", "also expanding at the wrong spot": the rows of `suit_cloth.gd` LUNG taken for her belly hang under the belt). Test L9.
- Her HANDS scull at rest (Gary: "the hands must not remain at the same level always. Alternating between the side and slightly in front of her, a proper scully", "the fingers can be as lively as before"; the film before: "scully less, a bit calmer. also maybe lower the arms a bit"): each hand sweeps round its elbow between her side and a little before her, one out while the other is in, once with every breath, rising and dipping by 11 cm, half as often as in the game before and three times as wide to and fro (`body_rig.gd` `scull_at`, SCULL_*); her fingers play on the water one after the other (`hand_water.gd` PLAY). Near the sand the old float stays, ready to feel for it. `AO_GIRL_CALM=0` = before.
- Root (a palm that turned up now and then): the side her elbow hangs to lay where the hand sweeps through, so the elbow swung round by 20 cm and the forearm could not turn far enough; now it hangs down beside her (SCULL_ELBOW). A whole minute: both palms never less than 0.67 down on the water.
- Turning from rest at any moment of the sweep (`turn_scull.gd`): the hand takes its time to where it takes the water (REACH_V 2.4 to 1.1 m/s, it was thrown 42 mm in a tick from beside her) and its elbow stays below her shoulder (it flew up past her ear).
- At a LIGHT STICK her arms swim too (Gary: "Why is the girl gliding"): under 0.35 of the stick she went on at up to 1.2 m/s with her arms laid back; now slow strokes from 0.12 on, up to 0.9 s longer (`body_rig.gd` AS_ASKS, AS_SLOW; m02 `asked` = the stick itself). `AO_GIRL_GENTLE=0` = before. Test: `tests/test_girl_gentle.gd`.
- She SINKS (Gary: "When idling, the girl should slowly sink and then that's when the little kicks fire. Now the kicks have no job."): at rest she is half a percent heavier than the water (m02 `_rest_step`), sinks some 20 cm in four seconds, slower while her lungs are full; then a handful of small kicks (foot_water.gd) brings her up again. Their clock is gone. `AO_GIRL_SINKS=0` = before. Test L10.
- Her BUBBLES are her breath's (Gary: "You should include bubble work to see the breath work"): as much air leaves by her ears as her chest gives back, four gulps at rest, twice the air after hard work in fewer, bigger gulps, a sigh begins with one great one (`adapters/godot/bubbles.gd` EXH_WORK, SIGH_AIR).
- With it: her palms follow their way better as she turns from rest (57 degrees off it, 59 before), and her boots no longer knock by 4 mm as she sets off (body_rig.gd TIP_LETS).
- Root (senses): in every place read from a record she saw NOTHING; `adapters/godot/brain_senses.gd` 0.2.0 asks two groups, `observe_subjects` (every animal) and `her_sights` (corals, great trees, Atlas); `her_ears` is what she hears. Brain (`core/m04_body/character_brain.gd`): what moves close by is noticed from the corner of the eye; a look that ends is over (`ended`: the best sight had been picked while she still looked at it, so she stared at one coral as long as the camera pointed that way); an animal keeps her look for 3.4 s before a still thing may take it.
- Root (head): hanging still her head played a look-about of its own and only her eyes followed the brain; now `lookDir`, `lookW` lead it.
- Root (breath): the clock was tied to an old arm clock nobody sees; now the strokes she is seen to swim lead it (`_beat_goal`, `body_rig.gd` `_breath_beat`), and effort sets pace and depth. The suit breathes with her (`suit_cloth.gd` LUNG, BELLY; `girl_model.gd` PACK_LUNG).
- `core/m04_body/small_moments.gd` 0.1.0: the seven moments. `foot_water.gd`, `hip_lead.gd`: `more`, for what is laid on top.
- Setting off from rest her hands stopped dead for two ticks (thrown back 11 mm in a tick) before the stroke: the pull began where the arm is and did not know how it moves. `body_rig.gd` PO_GOES (`AO_GIRL_TAKE=0` = before).
- Test: `tests/test_girl_life.gd` L1 to L11.

## 0.6.0-dev (29 Dec 2026, ships thread): from 11 m on the ship is drawn in few pieces
- Nothing to see: the picture is the same (62 of 518,400 dots differ, by the seams). To5G's Mac run of 28 Dec: the view with the ship was the one that got slower, and what costs there is triangles and pieces.
- Its small moving parts (rams, sticks, wheels, the lid in the ball, buttons) were a piece of their own each in every weight of the model, and once more for the shadow. In the two lighter weights they are one with what they sit on (`adapters/godot/vessel_rig.gd` _join): 17 pieces instead of 43 from 11 m, 13 instead of 31 from 30 m. Engines, propellers and tail still move there, the lamps up to 30 m.
- The small sea on the right display builds its ground itself, and its triangles came in rows: now in the graphics chip's order (`CornerOrder.of`), as `test_place_speed.gd` PS14 asks of every mesh.
- AO_SHIP_JOIN=0 = as before, for timing. Tests: `test_ship_thrift.gd` T5 (every part is where it was; fault apart), `test_place_speed.gd` PS15.

## 0.6.0-dev (29 Dec 2026, speed thread): large corals close to her in their coarser shape
- What you will see: close up, the largest corals are a little smoother; from where she swims the picture is the same (Gary: "Yes, use them"). The pink table corals keep their fine shape: their knobs are triangles alone, and Gary asked for a normal map there first.
- `ReefCell.big_near` is .5 now (`BIG_NEAR`; AO_CORAL_BIG=1 = as before): a coral wider than 260 of 540 lines takes its next level at half the distance. Performance, whose corals all change sooner, has the same shapes at the same distance (`Graphics.canvas`). Pink ledge: corals within 15 m 3.87 to 2.84 million triangles, nearly 3 of 45 ms (estimate, not timed).
- Test: tests/test_reef_big_near.gd BN1 to BN4 (no gap between two levels in 18,547 joints; planted fault caught), in the nightly run.

## 0.6.0-dev (29 Dec 2026, boxfish and fish maker threads): a pupil's upper edge may rise toward the snout and hang in
- `fish/creature_school.gdshader` `eye_flat` carries four numbers (was two), `creature_school_mesh.gd` reads them; packs with the older two look as before.

## 0.6.0-dev (29 Dec 2026, speed thread): small fish close by throw a round shadow (in the kept sun shadows, which are still switched off)
- What you will see: nothing yet. With `AO_KEPT_SHADE=1` a small fish near the eye throws a shadow with a smooth edge; before it had steps like a staircase, and in the game as it is today it is stripy or missing (found by the fish movement thread). Waits for Gary's yes.
- `adapters/godot/kept_shade.gd` draws the picture of what moves close to the eye once more at a quarter of its width (3.5 m, 1.7 mm a texel), only while a fish is close; `look/kept_shade.gdshaderinc` reads the finer of the two, one look as before, and keeps every other look for what throws near. 8 MB. AO_KEPT_CLOSE=0 = without.
- `adapters/godot/school_node.gd`: a fish under 30 cm goes into that picture as far off as thirty times its length (`KeptShade.holds`). Until now what was shorter than 160 pixels went into the soft picture of what moves, 3 cm a texel, where a clownfish is a texel or two: no shadow at .9 m. Only while the kept shadows serve.
- Test: test_kept_shade.gd KS11 (balls of 8 and 3 cm, 12 cm over the sand): the edge .3 mm off the true ellipse (1.3 and 1.0 without), the size within a seventh; planted fault `coarse`. KS12: three clownfish are in it at .9 m and not at 3 m. `--small` runs both alone in a minute.

## 0.6.0-dev (29 Dec 2026, fish maker thread): new foxface and squirrelfish; no dark blot on a thin snout
- What you will see: both fish read as their kind from the front (Gary: "Yes, both"). Packs siganus_vulpinus_nemo r2_dec29, sargocentron_spiniferum_nemo r4_dec29.
- Every fish: `fish/creature_school.gdshader` `shade_in` replaces `mouth_roof`. A face that looks away from the sun, drawn in along its normal for the shadow pass, rose toward the sun through the snout and shaded its top; it goes down the light now. Same cost. Test: test_school.gd S52 (124 faces would rise on the old way, 0 now).

## 0.6.0-dev (29 Dec 2026, speed thread): the garden loads in half the time and half the memory where the picture has no motion (cloud)
- Since 28 Dec evening the pictures drawn while a place loads (`FirstPicture.rest`) asked for every program's kind with motion too. The game needs them: it is drawn small and enlarged by FSR 2, and without them they were built in mid-swim. A plain picture (the cloud's test and film tools at full size) never does, and there each program takes about 40 MB. `FirstPicture.moves()` now asks how the eye will draw: on a fine screen, with AO_SCALE or with TAA on they are built as before, otherwise not.
- Calm garden in the cloud, plain picture, up to the second picture: 803 to 635 programs, 406 to 230 seconds, 32 to 17.5 GB. On the Mac nothing changes (803 programs, FSR 2). Found by the ships thread.
- A tool that turns TAA on only after loading sets `FirstPicture.want = 1` first (as `tests/test_haze_programs.gd` does), or AO_FIRST_MOTION=1.
- Counted on the way: 85 shaders, 3 of them twice with the same text; 96 pairs of a program and a kind of corner data. The short programs for far corals and for the haze add 2 of the 580 there are when the place stands.

## 0.6.0-dev (29 Dec 2026, film light thread): no white balls in the First Cave
- What you will see: the soft white balls that stood in the First Cave for one picture at a time (blue hour, ships thread) are gone.
- Root 1, the paint: a coral's vertex paint is nought in some channel at two points beside each other, and between them the card hands over a value a hair below nought. The living skin (`coral_life_paint`) takes a power of it: no number. `seabed_surface.gdshader` reads the paint from nought up now. No other material takes a power of its raw paint.
- Root 2, the glare: `bloom.glsl` and `agx_post.glsl` did throw broken pixels away, but asked with isnan(), which a driver may answer with "never"; the clamp after it made the brightest light there is of the pixel. They read the number's bits now (also `sky_map.glsl`), and a broken pixel takes the colour round it. So no material can throw such a ball again.
- Test: `test_look_film.gd` F7, one broken pixel moves nothing in the picture (35 of 255 with the old glare). No cost.

## 0.6.0-dev (29 Dec 2026, speed thread): a way to draw the large corals near her coarser (off), and the haze test counts right again
- `ReefCell.big_near` (AO_CORAL_BIG, 1 = off, as in the game today): a coral that stands wider than 260 of 540 lines in the picture takes its coarser shape at this share of its distance, one narrower than 150 keeps today's. Close by the levels go from 48,000 triangles straight to 12,000 or 4,000, two or three pixels a triangle. At .5 the pink ledge has 1.55 instead of 2.13 million coral triangles in the real drawing, the way in .585 instead of .60. Visible up close on the pink table coral, so it waits for Gary's look (plans/perf/coral_detail_dec29).
- `tests/test_haze_programs.gd` HP4 failed since the light rays soften when seen end-on: it asked that the ship's ball changes 500 values by more than 8 of 255, and with less contrast only 288 did. The two programs draw the same picture as before. Time stands still in this test, so it counts from a change of 2 on now: 811 and 1,846 values with the ball, 0 without. `--fault ball` still fails.

## 0.6.0-dev (28 Dec 2026, bubbles thread): a storm sea, force 11, and sea foam from real photographs
- What you will see: near black water with foam on it in threads, lace and long loose chains, small steep waves riding on walls of 12 m, crests that fall over in white heaps and smoke level downwind over the trough, and a big ship (a grey stand-in) that buries its bow and takes the sea over its deck. No place wears a storm yet: it comes with the storm weather. In every sea with whitecaps (from 4 m/s of wind) the foam is lace now, behind a ship lie three lanes, round whatever floats in waves lies a thread of foam.
- Made from the US Weather Service's photographs of force 9 to 12 and NOAA's of a ship in a gale (plans/bubbles_dec27/storm/REAL_STORM.md: what each shows, and the check it became).
- `look/sea_foam_lace.gdshaderinc` (new): holes within holes: big open cells, and what is left between them full of small ones, down to hand size before the lens; gathered in chains by the wind; what has just broken lies in rolls with a ragged edge. `look/sea_foam_shade.gdshaderinc` 0.6.0 (`sea_foam_heap`: a fallen crest stands up to a metre high) and `look/sea_touch_white.gdshaderinc` 0.2.0 (wakes) draw with it.
- Root of the last storm's flat white: the bars above which a wave breaks were measured on the grown sea of the table; a steeper sea broke twice as often as any real one (foam on 81 % of it, measured seas .45). `SeaSpectrum._steeper` lifts them by how much steeper the sea is.
- `SeaSpectrum.young_storm(force, deg)`: a storm that has just risen, as high as the table says and as steep as storms are ever measured (1 in 15; the grown sea read as a plain with hills far off). `heap`: how much energy lies in the waves of 5 to 60 m (2.6 times the table's; without them the walls were smooth cloth). A sea without `heap` is as it was.
- `look/sea_spray.gdshader` 0.6.0: from 19 m/s of wind on a breaking lip gives off a veil that flies level out over the trough and wears into strands (its card is the outline of a flat cloud from where the eye is, not a strip along the wind); it kept its height over the water under it before, a carpet. `look/sea_spray_haze.gdshader` marches along the real waves.
- `look/sea_top.gdshader` 0.14.0: a crest that stands higher than the eye was painted over with sky and haze as if it were the horizon, and the ship behind it hung in the air. Breaking seas beat air into their top metres: a crest full of it is a wall, pale green where light comes through, not a window. An eye down in a trough is under the still level, and the last half degree under it was taken for the horizon: the waves right before it were painted grey (now the wind says how high waves stand; `look/sea_spray_haze.gdshader` starts from the eye's own height too).
- A ship throws twice as much as before (`SeaTouch.WILD`), in lumps with holes between them that thin as they spread (`spray_burst` in `look/spray_shreds.gdshaderinc`, `look/splash_mist.gdshader` 0.3.0). `SeaTouch._lanes`: the curl at a ship's stem and the two arms of her bow wave, laid while she pitches too; `_laps`: foam where the waves wash a thing that does not go with them. A ship makes more patches of foam than the water takes in a step (`TouchPool.FOAM`): they take turns now, the last ones had been dropped.
- `look/sea_waves.gdshaderinc` `sea_grid()`: what is laid on the waves' height goes over from ring to ring of the sea's mesh as they do; otherwise the rings gape, a black blade through the picture.
- `look/sea_spray.gdshader`: a veil is torn strands (`spray_veil`), more of them where a crest breaks, none seen from its end (a pale smudge in the air).
- `look/jet_wash.gdshader` 0.4.0: seen from the side, her far leg had a black rim for a quarter of a second in each sprint. Beside her leg the wash took the raw light of the open water off a screen where haze had already swallowed it. The farther of the two places it mixes now says how much of it is seen.
- It does not wobble (Gary on the first film of it: "the foam/crests seem to be wobbly/jiggly"). A fixed pattern painted on the same waves only stretched gently, so the water was not the cause; six things drawn on it were. The white of a breaking crest was rolls, long smooth curves that stretched like jelly: now lumps in lumps down to a hand's width, and every edge of the foam is frayed by the same lumps (`look/sea_foam_lace` 0.3.0). A steep face mirrored the horizon's light where there is only the next wave to mirror, and one with its back to the eye was stood up level: pale spots and bright rings swam about (`look/sea_top` 0.15.0, from 4 m/s of wind up; the calm lagoon is drawn as before). The foam map was read at one spot of a pixel that is metres long far off: rows of dots that jumped (`look/sea_foam_shade` 0.7.0, four reads along it). Edges and heaps stood still while the wind carried the foam through them: all of it now rides on one number, `sea_foam_run`, from `FftSea`. New foam round a floating thing pulled the pattern back to its start (`look/sea_touch_press.glsl`). And spray flashed: the clocks of the breaking sea ride with the foam, but spray was thrown from places fixed on the ground, so every half second a flight read its neighbour's clock and stopped, jumped or showed for a single picture; it is thrown from places that ride with the foam now, one flight a slot, flown to its end, at the height of the big wave that threw it (`look/sea_spray` 0.7.0).
- A whitecap is no longer cut out of paper: its bright heart runs out into thin grey foam, pits and crumbs. A fresh breeze throws no white pads of spray over the blue sea any more (bursts start at force 6), and a veil of spray is thick at the lip it left and runs out in torn tails, no comb of lines and no pad flying by itself (`spray_tails` in `look/spray_shreds`).
- Spray against a ship's side ended on straight upright lines, like cut paper: every puff is a flat picture and the wall cut it. A puff has a thickness now, and only what hangs before the wall is seen (`look/splash_mist.gdshader` 0.4.0, from the depth the sea reads already).
- Stage: `tools/storm_lab.gd` (SEA, WIND, SPEED, CAM; YOUNG=0 = the table's sea; THING=buoy). `LIVE=folder`: the sea held still while its shaders are being written, a new picture in ten seconds instead of five minutes.
- Pass checks: ST1 to ST13 in `core/m40_splash/PASS.md`, numbers in `tests/test_splash.gd` (ST1, ST4, ST6, ST9, ST13). Not measured: the speed on the Mac (ST5).

## 0.6.0-dev (28 Dec 2026, crab and shrimp thread): the red cleaner shrimp, rebuilt as a whole
- What you will see: a slimmer red cleaner shrimp that carries its head high on longer legs with low knees, a closed face with a mouth where a hollow was, deep gold flesh with the organs in it, crimson with one broad white line, a wide tail fan.
- `assets/creatures/shell/r6` (`creatures/shell/shrimp.py lysmata_amboinensis`, the same bytes twice). Maker: `mass()` = the soft body as one skin that fills the shell; `stalk()` = a feeler's root as one skin; the README's "The whole animal at a glance".
- `fish/shell_hair.gdshader`: a clear body's flesh stays whole up to its rim (COLOR.b .90). `fish/shell_animal.gd`: a clear body's shade is lighter (`dense` in the body's file).
- The maker's record of the harlequin shrimp already holds its next front; the game keeps today's body until Gary has seen it.
- Tests: `test_shell_animals` counts both faces of a see-through body for the cleaner too.

## 0.6.0-dev (28 Dec 2026, ships thread): the small ship's cockpit: one black piece, the middle free for the sea, a display at each side, the quiet watch
- Gary, 28 Dec: "Upgrade the cockpit. Diegetic switches, real life handles/sticks that carry weight and are responsive", "Lever and stick"; on the first form, in wood: "Displays are too small. Can hardly see hologram", "I prefer the black from the previous cockpit. Now it's too noisy with too many material", "unify everything a bit more so less moving parts", "I prefer the thicker base", "Clear the middle part", "Player should spend time looking at the ocean not the displays", "Also an observation mode with low, warm orange light"; on the black one in the game: "Cockpit silhouette is right. But far from 10/10". What you will see: plans/ships/r17 in the project files.
- One soft black dashboard that rises into a case at each side; three materials in the whole cabin: black for what is built, pale cloth where a body rests, yellow where a hand goes. Compass, gauge, console, glass ball and the big switches are gone. Four keys, two under each display: lamps, Atlas, sonar, quiet watch.
- Left display: Atlas's camera (`atlas.feed`, companions thread), with metres to what he looks at. Right display: `adapters/godot/small_sea.gd`, `look/small_sea*`: the ground round the ship as a copy in light behind a pane of glass, lines of height every half and every two metres, from the height map the sea already keeps (sea_floor_map.gd) and, under roofs, from what the cockpit feels; the ship in small, its way behind and ahead, what the sonar found, doors, friends, where Atlas looks; depth small in a corner, the boost only while some of it is gone. It is a window (`look/small_sea_lens.gdshaderinc`): every point is drawn nearer along the line to her eye, so that a case 12 cm deep shows the ground 8 to 15 m ahead (3.5 to 6 before). It looks closer as something comes near (10 to 18 m) and stays dim until then.
- THE CRAFT PASS. Soft black padding alone read as rubber: what was missing were true edges beside it. Each display has a straight frame of satin black metal let into the padding (`sub_b.py` bezel, every face a mesh of its own, so its edges stay sharp), a pane with a ground edge that catches the bright water overhead (`look/display_glass.gdshaderinc`), and black between frame and picture. The line of light runs in a slim rail and throws a soft band of its colour on the black (`look/sub_halo.gdshader`), orange on the side where rock is near. Lettering: Barlow Semi Condensed (`look/fonts`, SIL Open Font License).
- THE HIDE, THE CONTROLS, THE BANDS. Gary, 28 Dec, on the craft pass: "Buttons are way too similar. Need better design. In real life one would keep pressing the wrong one", "Add back the nice leather with stitching for a more tactile feel", "Instead of showing a big number 2.0 m try to indicate it visually via the hologram. Do it how smart cars do", "The model in the hologram doesn't need to be yellow too", "How are the flashlight doing. Are they being useful".
  - The dashboard wears black leather sewn in yellow: one double seam along the base, one seam round each display and its controls. Grain, seams and stitches are drawn from where a point lies (`look/cabin_finish.gdshaderinc` cf_hide, cf_sewn; the material is known by its roughness .62): no pictures, no triangles, and all of it fades before it gets finer than the screen's dots. The padding really leans in toward a seam (the shader tilts the surface), which is what makes it look sewn and not printed. On an M1 Pro's chip it is 7 to 11 % more instructions in the ship's paint (tools/m1_weight: 15,389 and 9,429, before 14,326 and 8,489); not yet timed on the Mac.
  - Four controls in place of four equal buttons (`sub_b.py` key, collar): lamps = a lever thrown up and down with a small lamp at its end; Atlas = a large pale dish with his face; sonar = a yellow dome with a deep push; quiet watch = a flat black bar with the sun going under, it rocks. Form, colour and motion all differ, as an aircraft's wheel lever ends in a wheel and its flap lever in a flap (14 CFR 25.781). `controls` in small_sub.json takes `throw`, `reach`, `end`, `hold` (a lever) and `rock` (a bar). They sit closer under the displays, clear of her sleeve.
  - Nearness is told by curved warm bands round the small ship, true to scale, 0.8 m apart, gold to red, over it as rings where a roof hangs (`look/small_sea_near.gdshader`); the ground wears them only when it is really close. No number but the depth. The small ship is pale light, so that warm means one thing.
  - The lamps' light on the ground grew with the ship's height over it and burned pale sand to white from 3 m up: `VesselRig.ease_lamps`. At rest they point almost level instead of down.
  - `tools/ship_fit.gd` had lost her presses (an edit took the call out), so four of its eleven movements measured a hand at rest; it says so now when a hand never went.
- LAMPS, SIGNS, TWO DISPLAYS THAT DO NOT FIGHT THE SEA. Gary, 28 Dec, on the round before: "Can the flashlight be better? Maybe slightly warmer? Any more ideas? Optics stuff", "For the camera feed, check thalassa code to make it look different and highlighted. The footage should not look too similar to what's on the other side of the glass, if not they will fight", "make the ship into a bluish hologram. More minimal", "make them more descriptive visually for the function".
  - The lamps behave as halogen lamps with a sliding lens (`core/m09_vessel/ship_lamps.gd`, engine free; `tests/test_ship_lamps.gd`, six planted faults). A wire warms up: it glows orange first and is full after half a second, and goes out the same way. At full it is a little warm (3,500 K; 3,000 was "a little too warm"), its outer ring warmer still. The lens is wide and soft (27 degrees); where the sea has no light left to show the way (under a roof of rock, below 30 to 80 m: `vessel_rig.gd` blind) it follows what lies ahead and becomes narrow and long when that is far (13 degrees, 2.4 times as bright in its middle). Both lamps turn in until their beams lie on one another. No extra button.
  - Each lamp throws one picture (`ship_lamps.gd` disc, `vessel_rig.gd` _lamp_picture): a bright core, a soft warmer round, a warm seam between them because thick glass bends blue more than red. It ends smoothly; a plain cone of light drew two discs with hard edges on pale sand. Two things of the engine, measured: a light throws its picture only if it keeps a map of shadows (these keep an empty one: no layer casts in it, it darkens nothing), so a viewport with `positional_shadow_atlas_size` 0 shows no light of these lamps at all (Atlas's camera has 256 now; the sea's mirror goes without); and `spot_angle_attenuation` near 0 is even light up to the edge, a high value gathers it in the middle.
  - THE LAMPS' JOB. Gary, the same evening, on two narrow beams: "The light needs to travel more, especially to the sides. This is not a horror game"; on a third light all round that answered it: "now this is too bright, too artificial. flashlights need a job." What was wrong was asking the lamps to show the whole view. The sea does that: while she sits in the ship her eye is used to the dark round it, lamps lit or not (`world_root.gd` dark_eye; a sky mood that has its own numbers for below, like the blue hour, is left as it is but for half a stop, MOOD_DARK). Water takes the red out of daylight, so a reef at dusk is all blue; the lamps give what is close its real colours back. They light it whole up to 8 m, half at 15 m, not at all at 20 m (`ship_lamps.gd` REACH, fall). The light all round and the one for the sand's glow on the hull are gone: two lights less. What the lamps do not reach keeps the evening's quiet colours (LIT_COLOUR).
  - UNDER ROCK AND IN THE DEEP (29 Dec, seen in the First Cave at dusk): with one strength for everything a wall 14 m ahead got a hundredth of white, a lit ship in a black cave; and the narrow lens (13 degrees) hid its beam behind her own hull. Now, where the sea shows no way (vessel_rig.gd blind), the lamps stay wide (20 degrees at the least), reach 45 m and turn themselves up by what the water takes on the way there and back (`ship_lamps.gd` carry: a wall 18 m off looks as bright as one at 8, three quarters of what stands right before them), down again within a tenth of a second as rock comes near. In the open sea nothing of it is left. `tests/test_ship_lamps.gd`, faults "one strength", "slow hand".
  - Judge the lamps in a sky mood (`set_sky_mood("blue_hour")`, "moon_night"), not at the plain hour 18.4: that one is almost five stops darker and nobody has picked it.
  - Root of lamps that grew brighter whenever her eye opened: `WorldRoot.live_exposure` stayed behind while `view_adapt` moved the exposure; whoever sets a light in the eye's own units (ship lamps, lantern sponges) read an old value.
  - The painted cone is gone: `look/ship_beam.gdshader` sums the light the water throws to the eye along the piece of each line of sight that lies inside the beam, up to what stands there, so it is right from every side. `look/lamp_specks.gdshader`: 420 fine specks that flash as they cross a beam (one draw).
  - Atlas's picture wears `look/atlas_sight.gdshaderinc` (companions thread): dark water, pale green shapes, warm only on the living thing he looks at.
  - The hologram: the ship is blue light, brightest where it turns away; one height line every two metres and no others; one warm line, half a metre wide, that lies along the rock where it is near, instead of a stack of bands; its colours are made stronger where the picture as a whole loses colour (dusk); the way behind her, the circle and Atlas's look are gone (`small_sea_gaze.gdshader` removed).
  - The four controls say what they do (`tools/small_sub/signs.py`): a car's headlamp, Atlas himself, a sonar's round picture, a moon with a fish. A sign of a hollow form was filled when it was cut into triangles: bmesh needs the face's normal first.
- Drifting specks of the sea hung inside the dry cabin (one stood as a blue dot before the keys): `look/marine_snow_quads.gdshader` leaves out a ball given as `dry`, `cockpit.gd` gives it the cabin's.
- THE FEELERS TILT WITH THE HULL (`core/m09_vessel/submersible.gd` _collide). The ship knows rock by 18 balls of its own; they were hung upright under a tilted hull, so in a climb a foot was felt up to 25 cm beside where it is. Seen when the fallen arch came to stand on the garden's way: 156 mm in rock, now 63 (`tests/test_sub_garden.gd` S4). `tests/test_sub_model.gd` SM16, fault upright. Thalassa's own two feelers, on the ship's axis, stay as they were (`test_golden_sub.gd`).
- THE QUIET WATCH (key X, or its own key): lamps and both displays go out, one low orange lamp stays under the dashboard and the line of light turns to embers, her eye gets used to the dark in five seconds (`world_root.gd` dark_eye: until the sea at her depth is as bright to her as DARK_AIM, so a clear dusk opens it a little, a deep garden more, day not at all; a fixed number of stops was too bright over open sand and too dark in the garden), the ship glides at half its speed, fish gather round it and do not flee; a boost, the lamp key or leaving her seat ends it and the lamps come back as they were. Ported from Thalassa v20.19 core/silent-observation.js; its motion was in `submersible.gd` and its fish in `school_sim.gd` already, nobody could switch it on. New: `ActorRegistry.Actor.guise`: what animals take somebody for.
- `core/m09_vessel/ship_handles.gd` (engine free): lever and stick are masses on springs. The ship answers in the same tick as before; they start in it too, run 5 to 7 % past and settle; a notch in the middle, a gate before full power. `tests/test_ship_handles.gd`, five planted faults.
- THE CHAIR. Root of a fault nobody had seen: a seat's place in the record is its SURFACE (pose_rest.gd PELV_UP), and the ship gave her hips' place: she sat 8 cm over her cushion, and her knees stood in the holders of lever and stick. Now `tools/ship_fit.gd` writes her body down in eleven movements and `tools/small_sub/fit.py --check` measures it against the forms the cabin is built from (planted fault `--lift .035`): 14 mm into the cushion, nothing hard nearer than 11 mm.
- Her way in goes a little higher over the chair and down into it (`seats[0].via`): before, she and her pack brushed through its back for half a second. Measured with `BOARD=1 tools/ship_fit.gd`.
- A display lies turned to the point its case was built to look at (record `screens.eye`; SM15, fault tilt). The play test "the screens tell" also measures that no display comes nearer to the middle of her view than 22 % of its half, or over the horizon.
- Armrests ride on a soft spring and follow her forearms (`vessel_rig.gd` _ride_arms). `hang(mesh, skin, hole, grams)`: another shell on the thread, up to 70 x 75 x 50 mm; a heavy one swings longer.
- The dashboard's line is no longer mirrored in the glass: it drew a bright bow across the middle of her view.
- Near model 106,000 triangles (78,000 before the rework), the next ones 38,000 and 13,000.

## 0.6.0-dev (28 Dec 2026, coral trees thread): coral and rock run into each other
- What you will see: the roots of the Grandmother and the two leaning trees no longer end in one clean line on the rock; they run out over it as a thin crust in their own colour, warts and flowers. In the game on Gary's yes, 29 Dec 03:22 Bangkok.
- `look/crust.gdshaderinc` + `tools/rock_cast/crust_map.py`: the stone's own shader draws the crust from a picture seen from above. A level says it in one line, "ledges": {"crust": ...}. Any coral on any big rock can use it.
- WHY it never matched before: the same paint on both sides still showed a line, for coral stands in the warm sun (`water_lit_tint`) and stone does not (`sun_tint_k` 0). A place that is crust is now lit as the coral is.
- Cost (`tools/m1_weight`): every other rock 10,166 instructions, as before; the stone of this one place 13,605 (its own program, `#define CRUST`), coral 13,431 (13,275).
- Still rough: at night the crust is a little darker than its root. Not checked: how fast the Mac draws it.
- Tests: `tests/test_crust.gd` (new); `test_shader_slots.gd` also looks at the two programs made by a define.

## 0.6.0-dev (28 Dec 2026, speed thread): far corals lit at their corners, sorted triangles, no more long stops on the way in, 1.5 GB less at the Coral Trees
- What you will see: the same picture. On the way in through the garden the game no longer stands still for 1.5 to 2.9 seconds some 60 m along (Mac, Quality, 28 Dec).
- The stop: the shade under the cleaner shrimp was a mesh made as she came near, and its programs were built there and then. `ShellAnimal` now makes it with the animal, while the place loads. Test: test_shell_start.gd (nightly).
- A shorter one (80 ms) at 73 m: the haze over the picture changes to its whole program there, which nobody had held on to, so it was read and built anew in mid-swim. `HazeProgram` holds it now, and while the place loads the first pictures (`FirstPicture`) go through every program of the haze and of the sea from below, drawn with motion as the game draws them. Test: test_haze_programs.gd HP3.
- Each time the corals in view change (every second picture while she swims), their lists are handed over anew. The cure of 23 Dec for smeared corals made two new stores in the graphics chip's memory for each such list, and Godot took it for something that moved: in the next picture every corner of it was worked out twice. `adapters/godot/still_rows.gd` (StillRows) writes the rows into the list's own store, where Godot does not count it as a move: the reef, the small corals of the caves, the polyps, the shell beds. In the cloud a list handed over in every picture cost 7 % more than one left alone, now nothing; not timed on the Mac. AO_STILL_ROWS=0 = as before. Test: test_still_corals.gd.
- RULE: a list (MultiMesh) of things that stand still goes through `StillRows.hand`, never `buffer =` or `multimesh_set_buffer`, if it changes while she plays.
- `tools/perf_runner/place_time.gd`: on its ride she swims now, steered by tools/swim_along.gd (Gary: "Why is the girl gliding. I see that in Mac runs too"); until now the test carried her along, set down anew before each picture, so she glided and rides jittered by their own doing. And it takes the time between pictures where Godot does: read after the steps, as before, pictures of 20 and of 40 ms seemed to come by turns, by what a step of the game takes (about 7 ms on the Mac); by all signs they come evenly (with the game stopped 95 of 100 lie within 2 ms), the next Mac run shows it. Every "95 of 100" of a running game before this is too high by that; the means were right. It writes down the steps in each picture.
- `adapters/godot/corner_order.gd` (CornerOrder): the graphics chip remembers the last few corners it has worked out, so triangles that share corners should come one after the other. The corals' finest forms, every rock, their shadow copies, the sand and the canyon walls lay jumbled: 1.4 to 2.8 corners worked out a triangle, now .67 to .84. Same triangles, same corners (test_corner_order.gd compares both, byte for byte). It is done where a file is read (GlbLoader), for ready meshes (`CornerOrder.mesh`) and for pieces a script cuts (`CornerOrder.of`). AO_CORNER_ORDER=0 = as they came. The gain on the Mac is not timed yet.
- test_place_speed.gd PS14 asks every place for it.
- The polyps on the close corals stand in other spots than before (as many, as even): their places are drawn from the list of triangles.
- Corals farther off than their fine detail shows (3.5 m and more: nine tenths of them) get their paint, their living glow and the water's soft light once per corner of their triangles, not for every pixel. At the pink ledge their triangles are two or three pixels wide, and a graphics chip works on pixels four at a time, so each triangle asked for the whole program a dozen times; corals take 18 of the 45 ms there (Mac, Quality). Their own part of the program is half as long now (3,170 to 1,550 instructions on the M1, over Godot's own 5,458). In the real garden the two pictures cannot be told apart, also six times enlarged: mean difference .9 of 255 at the ledge, .1 on the way in. The gain is not timed on the Mac. test_coral_far.gd had compared white with white (its sun was a hundred thousand times too bright); it is lit like the garden now and asks for that itself (CF0).
- The Coral Trees took 1.5 GB of graphics memory for the stored pattern of their sand, on a Mac that has 16 GB for everything: the store covered the whole ground of 822 x 730 m (found by the thread that audits the caves and Canyons). A place of one great ground now gets it over the 100 m round her start, 64 MB; farther off the sand works its pattern out as it did before. What earlier builds left on disk is kept under 500 MB (`SandBake.tidy`). Test: test_ground_split.gd GS8.
- With the ship's glass ball in the picture the haze over the whole screen fell back to its longest program; it has a short one with the ball now (`HazeProgram.BALL`: 3,393 instructions on the M1, before 4,841). Test: test_haze_programs.gd HP4.
- `tools/perf_runner/script_cost/run.sh`: what every function of the scripts costs, in a place with the game running (Godot's own script profiler, read out). Four fifths of a game step is the girl.

## 0.6.0-dev (29 Dec 2026, film light thread): no white scrap at the garden's sun, a cleaner blue hour
- Seen end-on (within 13 degrees of the sun) a ray widens on its way down by the ripples a calm level leaves out of its drawn sea ("slick"): `"sun_ripple"`, `god_spread`. Root: a ray seen so was read as fine as the picture is, so in the calm garden it stood before the sun as a white scrap with a cut edge ("torn paper", two blind judges). Levels that draw all their waves are unchanged. No cost per pixel: a wider read of the same picture.
- Blue hour under water: the sky's light has more green (1.5, .85, 1.9 for 1.9, .6, 1.9), so her suit stays orange and the yellow ship reads as dull gold where it turned salmon pink, and white things are less lilac. The purple corals and the blue water stay.

## 0.6.0-dev (28 Dec 2026, girl's motion and Atlas threads): no snapping below 60 pictures a second
- What you will see: on the Mac her limbs, hair, jacket and pack no longer snap or tremble, and Atlas's ears, eye and hands no longer shake against his body (Gary: "during mac runs i still see snapping jittering", "the girl.", "sometimes atlas too").
- Why no test saw it: every test draws one step of the game to a picture. The Mac draws about 30 pictures a second, so a picture brings one step or two; that is enough, however even they come (the same at an even 30, 33 and 36 ms).
- Root (she): `girl_model.gd` is posed in every step but counted by the picture's time. The part that takes a limb's jumps (`calm_limbs.gd`; its limit grows with the square of the time) let jumps through in the first step of every picture; suit room, cloth, pack and hair were pushed by a time she had not moved in. The same swim ended up to 11 cm apart at 30 pictures a second and at 60; now 0.0 mm.
- Root (what a shader is told): her jacket's cloth and her eyes went by whole steps over a body drawn between steps, 3 to 6 mm. `view_smoother.gd` 0.2.0 asks every part with `keep_step()` and `draw_between(f)`.
- Root (Atlas): only his place was drawn between steps; now ears, eye, lids and hands too (`atlas.gd`).
- Tests: `tests/test_mac_frames.gd` U1 to U4 and `tests/test_atlas_drawn.gd` run in real time at uneven pictures of 16 to 38 ms (`tests/mac_frame_times.json`), a harder case than the Mac: its ride was timed at the wrong moment and showed more unevenness than the game has.

## 0.6.0-dev (28 Dec 2026, film light thread): the eye closes toward the sun under water
- What you will see: when she turns to the sun in open water, the broken bright window lies in darker, deeper blue water and the sun's rays stand out as a fan. Over a reef or sand close by nothing changes, nor turned away from the sun, at night or above the water.
- Root: the eye closed when she looked up (`UP_ADAPT`), but not when she faced the sun, so rays that are as strong and as wide as in a film of a real dive were washed out in pale blue. `WorldRoot.sun_stops`, up to `SUN_ADAPT` 1.3 stops, whole within 16 degrees of the sun as it stands in the water, none past 38 (it has left the picture, and the reef keeps its sunny sand), less the deeper she is, none up to 3 m over the ground and whole from 12 (sunlit sand close by keeps the eye open; two blind judges: open water 8.5 against 6.25, the reef better as it was); the larger of the two counts. AO_SUN_ADAPT=0 = as before.
- Measured beside the dive: rays 3 to 5 degrees wide in both; ours swing 1.8 to 2.9 %, the dive's 2.5 to 4.6 %; both slide 5 to 25 degrees a second. The ray code is unchanged.
- `tools/sky_lab.gd` view "shaft" (under water, up to the sun) with her eye as it is there; `tools/blockout/level_stills.gd`: a number for the point looked at = toward the sun, up by so many degrees, and a look's "sun_adapt". `tests/test_lagoon_finish.gd` LF11.

## 0.6.0-dev (28 Dec 2026, film light thread): cool blue moonlight
- What you will see: moonlight is a calm blue, in the sky, on the sea and under water. The moon's path on the waves is made of soft blue strokes where hard white flakes were, and from below the dotted white lines round the patches of sky are gone but for a faint pale edge.
- Root (colour): half of a warm and half of a cool tint, over the moon's own kelvin, less the air's yellow, left a neutral grey. `SkyClock.MOON_TINTS` is now the whole colour of each moon's light, and the key light, the clouds and the sea all read it. A mood's `"dull"` (moon_night .4 above, `"under"` .5 below) says how much of the night eye's lost colour stays lost.
- The moonlit reef is dark, calm and one blue, and what shines by itself keeps its colour (Gary: "too bright and too colorful in the moonlight", "push the blue hue"). Root: neither film under water had a night eye, they only lost a little of all colour toward grey. `look/agx_post.glsl` `night_eye`: dark light is seen as one blue, bright light in its own colour; a mood's `"under"` `"rods"` is its share (moon_night .8, 0 elsewhere). Matched to moonlit film frames.
- `"rim"` (moon_night 8): by moonlight the edge of light on the girl is that much stronger, so she stands clear of the dark reef (`moon_rim`, look/girl_light, look/girl_hair).
- No black line on the horizon by night: the strip where the sea melts into the sky takes the drawn sky's night lift and grey (`sea_melt_lift`).
- `tools/blockout/level_stills.gd` `"lamps"`: a stand-in for a thing that shines, to see how a look treats it. `tests/test_look_film.gd` F6 is new; F1 asked for the film from before the wider shoulder and failed since that went in, mended.
- Root (flakes): every wave mirrored the whole sharp disc in one warm white, far over the film's white at the night eye's exposure. `look/sea_top.gdshader`: the glint takes `water_sun_in` (gold from a low sun, blue from the moon), and by night (`sea_glint_soft`, `WorldRoot.MOON_GLINT`) most of it lies as one calm path held under `GLINT_TOP`. By day with the sun over 40 degrees nothing changes.
- Root (dotted lines): `look/sea_under.gdshader` widened the disc to a pixel's reach and then took the "top" of it, so an edge crossed in a pixel shone like the disc itself. The "top" is taken first, then the pixel's share. Without a "top" the sum is the same as before.

## 0.6.0-dev (28 Dec 2026, speed thread): a short Mac session for the calm garden
- Nothing in the game changes. `tools/perf_runner/mac_session.sh` steps garden_today (19 questions at three views: the big parts, each cut of the day, splash, a sky mood, what lives there) and garden_shade (the same garden with the sun's shadows kept, AO_KEPT_SHADE=1); with garden_fast about 15 minutes. `place_time.gd --questions today`.
- `place_time.gd`: "sand" hides all of it. It had stopped at the node that splits the ground, so part of the sand stayed: earlier "sand" numbers are too small.

## 0.6.0-dev (28 Dec 2026, coral trees thread): the giants' roots end round on the rock
- What you will see: no zigzag edge and no polyps out of bare stone where the roots of the Grandmother and the two leaning trees end on the rock bed.
- `tools/reef/kit/giants`: `grow.lip`, `finish.lighter`, `finish.polyps`; `check.py --stand=` G6 (teeth on the line: 458 before, 25 now). `assets/world/giants_r8`. Crab and cleaner stand 2 cm and 1 cm higher, on the new skin.
- Tests: run_coral_trees and run_tree_shrimps all passed; test_shells_place P1 to P4 passed, P5 .423 ms (limit .4; main's own places take .414).
## 0.6.0-dev (28 Dec 2026, crab and shrimp movement thread): the boxer crab's moves fit its new body
- `shell_ways.json` boxer: `guard` (one anemone up and out, the other lower, they change places), `run_arms` (carried higher as it dashes, the face stays free), `straight` .78 (the higher it stands, the closer it draws its feet).
- `shell_animal.gd`, every kind: a leg's last piece turns no faster in the air than its knee may fold; it whipped round when a stretched leg lifted off (W3: 38 degrees a picture, now 29).

## 0.6.0-dev (28 Dec 2026, speed thread): the far sea's test notices its planted fault again
- `tests/test_far_sea.gd`: the old fault (the sea bent down for an eye under it) no longer shows, not even a hundred times as strong, since today's haze hides the surface long before; the test passed with it. Its fault is now a faint bar laid over the picture, and is caught (11.3 of 255, limit 4; without it 1.4). `nightly.sh` runs it (far_sea_fault).

## 0.6.0-dev (28 Dec 2026, film light thread): blue hour from below, and the coral trees' sand by night
- What you will see: just after sunset the water itself glows deep blue, paler and a little rose toward where the sun went down, indigo on the other side; corals and her suit keep their colours. Under the coral trees the sand is no longer lawn green by night.
- Root (blue hour): the night eye's lost colour (`night_desat`, half of it) was taken at dusk as in the full dark, so the glow came out grey however strong. A mood's `"under"` now may name `dull` (the share of that loss it keeps), `glow` (x the water's own light), `dim` (x the level's `ev_dim`) and `side` (rgb: how much more of the sky's light comes from the sun's side of the sky; `w_sky_side` in look/water_physics.gdshaderinc, mean 1 over all directions, so what lights the ground stays; 0 = as before). `WorldRoot._under(k, own)` reads them all.
- Root (sand): the crowns' lamps shone in the tips' own blue-green, and warm sand gives back twice as much green as blue. The lamps are bluer (coral_forest.gd); what they wake in corals and wood (.4 green + .6 blue) is the same strength.
- Tests: `tests/test_mood_under.gd` U5; `tests/test_sky_map.gd` SK6 makes its own draft, as no mood is one now.
## 0.6.0-dev (28 Dec 2026, speed thread): the calm garden's own work a tick is back under its limit
- Nothing to see. G10 (tests/calm_garden_check.py), main and this one after the other on the same machine: 1.10 to 0.82 ms a tick; joined with the crabs' and shrimps' new movement 0.83 (limit .90). The game of 27 Dec reads .64 there. Not timed on the Mac.
- What had grown, by a clock on each part, 27 Dec beside today: bubbles most (new trails), then the cleaner shrimp, the marks in the sand, the idol pair, the touched surface.
- Bubbles: her jets ask for the roof over them only when a bubble is born, and for nothing while the fans rest; her entry into the water is not looked for once she is 2.5 m down and has shed its air; what rises is kept in its order, so nobody goes through hundreds each time one opens; a pool of air under rock is drawn anew only when its outline changes.
- `jet_wash.gd` shapes a stream once a picture (`shape()`), not at every tick.
- `sea_touch.gd`: a sleeping surface does not follow her while she is over 4.2 m down. `sand_touch.gd`: a limb well over the sand looks again a few ticks later.
- `fish/shell_animal.gd` `rests()`: the cleaner's place on its guest is not worked out on a tick at which its body keeps its pose anyway; an animal outside the picture is posed every 8th tick, and at once when it comes in.
- `school_node.gd`: a small group with a mind of its own thinks half as often, in steps twice as long, while the camera looks away from all of it (`also` = other places that count). `meeting.gd`: over 14 m off the snappers take turns every .4 s. `far_life.gd`: a far group looks round 15 times a second.
- `actor_rig.gd` `parts()`: her limbs are worked out once a tick for all who ask. `field_kit.gd`: her camera costs nothing while it is put away.
- `world_root.gd`: a level's own water failed to be taken over in a world that had just been warmed up (an error line at the start of some visits); mended.

## 0.6.0-dev (28 Dec 2026, crab and shrimp maker thread): the boxer crab with a stronger outline and finer legs
- What you will see (Gary's card, 28 Dec: "Yes, put it in"): the boxer crab at the two leaning trees carries its whole shell above its legs, anemones held forward and clear of its face; legs a third thinner that fan out from under the chin and go quiet toward the feet; arms cream like the face.
- `fish/shell_animal.gd`: a broad body's shade is five rods side by side, a claw's shade runs out to a point, and the net under an animal lies 0.2 mm over the ground, so that each toe stands in its own shade.
- Maker: `creatures/shell/` words `form`, `ground`, `rim`, `waist`; `look_first.py` (does the eye go to the face first?). Method: its README, "The outline first" and "Legs that lead to the face".
- Store: assets/creatures/shell/r5/boxer_crab.tar. Checks: tests/run_shells.sh with its planted faults, run_tree_shrimps.sh, run_coral_trees.sh.

## 0.6.0-dev (28 Dec 2026, animal stories thread): the far fish get their colours back; the first school she sees reads as fish
- `adapters/godot/far_life.gd` 0.4.0: the simple far fish took the dark lining of the mouth and the gill slit (in the exports since 26 Dec) into its paint, so every far school was brown. Its paint now comes from the visible skin alone, felt over every face, and keeps its strength of colour. Fish of a group keep a length apart; a group keeps its distance from her by its outside, not its middle; a record may say how near she may come (`shy`).
- `world_dress/calm_garden_far_life.json`: at her start 22 snappers of 0.4 m in the gap (90 small ones before), nearer, on a longer round: they swim ahead of her into the garden and turn off over the open sand.
- `sandboxes/grey_far/PASS.md` L9: a far fish as bright and as strongly coloured as the game's own.
- For the new First Cave's trial, used by no place of the game yet: `core/m35_lives/hang.gd` + `blockout/blockout_hang.gd` (record "hang": sweepers that open round her and close behind her), `blockout/told_sim.gd` (the game's own fish moved by any mind that keeps plain arrays), `blockout/blockout_lamps.gd` 0.2.0 ("body": real flashlight fish, their lights worked by the mind), checks `tests/test_told_alone.gd`; `core/m35_lives/heap.gd`: a shark that comes in high no longer lies down folded.

## 0.6.0-dev (28 Dec 2026, garden picture thread): the calm garden's low rocks lie in the sand
- What you will see and why: the project's CHANGELOG.md. Assets: `assets/world/calm_garden/ground_bank.glb` and, new, `ground_bank.sand` (store calm_garden_r17; `adapters/godot/scene_place.gd` reads it by itself, and rock then wears a band of sand unless its stone says `"veil": 0`, as the garden's do: rock level with the sand fades into it, with the band it wore a plaster cap).
- A level's `"stones"` may say `"sand_shade"` (0.8 when left out): how much of a rock's baked shade the sand on it takes (`scene_place.gd` stone_sand_shade, `blockout_level.gd`). The calm garden says its own `"sand"` colour now, measured in linear light beside the ground.
- `tools/rock_cast/sand_bank.py` 0.9.0: `"lee"` in the `--also` plan, `feet()` (rock left under each coral's foot, and how steeply sand may rise from there), `crevice()` (the dark seam by how high the rock stands out), `thick()`, `laid()`.
- `tools/blockout/through.py` 0.1.0 (55 s): which coral stands through another's plate. `rooted.py`: each stone rolls its own dice, so one more stone does not move the corals of the next. `level_stills.gd`: a third person picture after an "eye" picture shows her again.

## 0.6.0-dev (28 Dec 2026, fish maker thread): the glassy sweeper in pale silver
- What you will see: school species `glassysweeper` is a pale silver fish with a yellow green face, very big yellow eyes and clear fins, instead of the grey stand-in. Pack `parapriacanthus_ransonneti_nemo` r2_dec28. No code changed.

## 0.6.0-dev (28 Dec 2026, crab and shrimp movement thread): crabs and shrimps move each in its own way
- What you will see: (Gary's card, 28 Dec: "Yes, put it in"; `AO_SHELL_WAYS=0` = as before.) A cleaner shrimp rocks and calls, combs its feelers, picks, and claps its tail to flee; a boxer crab dashes sideways, waves, jerks and boxes; the harlequin pair lift their claws like shields and pull at their star with both hands; the clear shrimp's claws truly touch the fish it cleans.
- `fish/shell_ways.json` a record a kind, `shell_mind.gd` what it does second by second, `shell_ways.gd` how limbs do it, `shell_limb.gd` a limb that reaches for a place. Method, sources, pass numbers: `fish/SHELL_WAYS.md`. Supersedes the `_act` scripts of the six bodies.
- No part cuts into another (Gary, 28 Dec: "Careful of clipping of body parts especially harlequin"): the limbs feel each other. Harlequin 320 of 320 looks before, 5 now. Test W7.
- `fish/shell_animal.gd`: signals `foot_landed`, `foot_left` for sand and puffs.
- Tests: `tests/test_shell_ways.gd` in `run_shells.sh`; K12 in `test_cleaner.gd`; `run_grey_cleaner.sh` now fails on a script error (it had said ALL PASS over one).
## 0.6.0-dev (28 Dec 2026, film light thread): the sky moods from below
- `water_sun_in` (world_root.gd `sun_in`): the colour of the sun's light in the water, seen from the picked afternoon (white from 40 degrees up, gold as it sinks; the moon's own by night). It goes with every `water_es0`: open water, haze, the sand's bounce, the surface's mirror, far fish, bubbles.
- `world_dress/sky/moods.json` `"under"`: `ev` stops brighter or darker from below, `sun` how many times the sun's own share of the light in the water (an art gain: a sun 5 degrees up gives the water a tenth of what the sky does, and gold got lost in it), `sky` the colour its sky gives the water (rgb over the computed dome's), `top` the brightest the light seen through the surface may get on the picture, soft and keeping its colour (`w_window_top` in look/sea_under.gdshader; the sun or moon three times as high). Left out = as before.
- A level's `"ev_dim"` (calm_garden 2.0): stops brighter by night, at dusk and in a storm under such a sky; dark corals close by need more than open water.
- `tools/blockout/level_stills.gd`: a look may name a sky, `"mood": "golden_hour"`, and `"under": {}` for the same sky without its numbers.
- `tools/blockout/piece_light.gd`: a grey rock piece in the world's own light: how much floor the sun reaches through its opening, and four pictures. No lamp, no beam by hand.
- Test: `tests/test_mood_under.gd` U1 to U4.

## 0.6.0-dev (28 Dec 2026, bubbles thread): the splash follows her force, and what is thrown is clear water
- What you will see: the harder she comes up, the higher she leaps and the bigger the water she throws: from a plain swim her head tops out .75 m over the water, with half jets 1.1 m, with her jets full 1.4 m. A slow rise still hardly breaks the water. Coming out, water runs off her and stands as a white collar round her legs; falling back in she throws it about as high as she fell, torn into sheets, clumps, drops and a breath of fine spray; it stays water until it is down again, falls as strings and drops, and leaves white on the sea for about seven seconds.
- Root (her leap): `core/m02_motor/swimmer_locomotion.gd` aimed every breach at 5.8 m/s whatever she brought, and gave no push at all to one who came faster than 3.5 m/s, so the surface's spring caught her: with her jets on she leapt a third LOWER. Now her last kick (`BREACH_KICK`) adds to what she brings. From her plain swim nothing changes; Thalassa's own numbers (`thalassa_exact`) are untouched.
- What is thrown is clear water now: strings that neck and break into round beads (`look/splash_drops.gdshader`, `glass()`: a bit of water shows the world upside down, with a mirror for a rim and the sun as a spark). White is only what is beaten full of air, low down; the fine spray goes by the width of the body. White water comes apart into strings and drops after a fifth of a second, water runs off her in a few uneven strings, and the foam opens into lace.
- The laws of the splash are a clean laboratory's; `SeaTouch.wild(U, R)` is the one number of art on them: nothing under 1 m/s, 1.1 times as fast at 4 m/s for her and for animals, 1.65 for a ship. Fine spray is a third thing thrown (`look/splash_mist.gdshader`), it stops in the air at once and wears thin; a clump breaks into more and finer drops as it draws apart (`v_c.w` in `look/splash_drops.gdshader`) and is gone only when it is down. The wind takes all of it along (`SplashFlight.wind`). Up to 384 rows at once; her hardest leap uses 285.
- The sea's height comes once a picture, not once a tick: its speed is taken over .08 s (`b.wy`). Taken from tick to tick, a step of the waves was a blow of tens of metres a second.
- Pass checks: SP5, SP10, SP12, SP16 in `core/m40_splash/PASS.md` (`tests/test_splash.gd`).
## 0.6.0-dev (28 Dec 2026, bubbles thread): splash and surface wake, one for all that breaks the water
- What you will see: when she leaps out and dives in, the water answers in layers: a dent and a rim that go with her, a thin clear skin of water thrown up and torn into fingers, white water in clumps, drops that fall back and each leave their own small ring, a lace of foam that thins and is gone in about four seconds, rings that run out, the long ones first. Swimming along the top she draws a V behind her. A ship has a white bow and a lace of foam behind it; a leaping animal throws a crown its own size (grey stand-ins for both, `tools/splash_lab.gd`).
- How: `adapters/godot/sea_touch.gd` takes a body as a few beads, each with a radius and a volume, and nothing else: `SeaTouch.now.move("her name", places, radii, volumes, dt, t, water_y)` each tick. What it does to the water follows from that: the volume under water lifts the surface over it (Havelock's source), so dents, rings and wake come from one law. The water itself is three nested squares of 256 (`touch_pool.gd`, `look/sea_touch*.glsl`) where every wave length runs at its own true speed. Plain wave steps would have let all waves run alike: no trains of rings, no V.
- What is thrown is a list of rows, "the surface was broken here, so wide, so fast" (`look/splash_events.gdshaderinc`); skin and drops work their whole flight out from their row (`look/splash_sheet.gdshader`, `splash_drops.gdshader`), the same in the game's thinking (`core/m40_splash/splash_flight.gd`) for where they land. Rows are laid at fixed depths of each part, so a dive throws the same at 30, 60 or 120 ticks.
- A bow is one unbroken skin (rows closer than .055 s, joined), its foam lands in a strip along each side; the water dips along the hull and stands up white behind it, all from the same law. White never appears, it spreads (`SeaTouch._foam`, .45 s). Whatever goes in drags air down where it broke the water (`SeaTouch.went_in` to `Bubbles.drag_in`), and air seen from above is dimmer and bluer the deeper it hangs.
- `look/sea_top.gdshader` 0.12.2: a wave that has climbed up a hull or her chest shows what it covers. The view through the surface knew only things under the level sea and drew the empty sea there: a flat blue band across the ship behind its own bow wave.
- Asleep when nothing has touched the water for a few seconds: no step, nothing drawn, and the sea wears programs without it (they are a sixth lighter than before, because the eight ring sums a pixel of `look/pop_rings` are gone; a pop makes its ring here now). Awake a fifth (from below) to a third (from above) heavier than before. `AO_SEA_TOUCH=0`: never.
- Pass checks: `core/m40_splash/PASS.md`; tests `tests/test_touch_pool.gd`, `tests/test_splash.gd`, SP5 in `tests/test_sea_programs.gd`.
## 0.6.0-dev (28 Dec 2026, bubbles thread): bubbles seen from over the water
- What you will see: with the camera in the air, the bubbles under the surface are there (they vanished as soon as it left the water): the jets' trail, her breath, the air on her hair, Atlas and the ship.
- Root: `look/bubble.gdshader` drew nothing for a lens in the air, and the sea's surface would have covered it. 0.4.0 works each bubble out for an eye in the water on its bent ray (`sea_seen`, as all things under water) and lays it over the surface; what stands before it is looked up in the depth picture. From the air bubbles are silver and froth is white.
- She goes in part by part (`Bubbles._goes_in`): each part of her that comes down out of the air whitens the water where it breaks it and tears air down along its own way for half a second. Until now one burst came when her eyes went under.
- `tools/bubble_girl.gd`: its drawn sea stood 2.4 m over the one she swims in; both lie at 0 now.
- `tests/test_bubbles_air.gd` (A1 to A3, two planted faults) in `tests/run_bubbles.sh`; `CAM=air` in `tools/bubble_girl.gd`; `TOUR=4` (a leap and a dive) in `tools/girl_garden_film.gd`.
## 0.6.0-dev (28 Dec 2026, fish maker thread): the squirrelfish with see-through fins
- What you will see: clear side and belly fins with fine soft rays on the squirrelfish in the calm garden, instead of solid orange ones. Pack `sargocentron_spiniferum_nemo` r3_dec28. No code changed.
## 0.6.0-dev (28 Dec 2026, speed thread): the sea seen from below wears a shorter program where nothing of the deep is needed
- What you will see: the same picture, not one dot different (compared at noon, golden hour and in the moon's light, looking level and up).
- `SeaSurface.under_program(from, open)`: each of the two undersides (the mirror camera's and the floor map's) also without the deep's unified water and without a place's light grid. `HazeProgram.open_water` says when: every eye that looks is over the depth where the unified water begins, and the place has no grid of its own (garden, lagoon). Counted for the M1: 8,350 to 7,739 instructions and 81 to 73 picture reads (mirror), 9,286 to 8,535 and 111 to 103 (map). Not timed on the Mac yet. AO_HAZE_PROGRAMS=0 = before.
- All are built while the place loads, now over six pictures: one picture each was too few, the very first one's light is not yet the later ones' and one program was asked for again in the middle of the swim.
- Tests: `test_sea_programs.gd` SP2 and SP4, `test_haze_programs.gd` HP2 (looks up at the sea too).
## 0.6.0-dev (28 Dec 2026, speed thread): the haze's program is up to 38 % shorter wherever she swims well under the waves
- What you will see: the same picture, not one dot different (compared at noon, golden hour and in the moon's light, at five depths).
- Why: the haze covers the whole screen, and since the ship's glass came in more than a quarter of its program was for what is seldom there: the waterline on the lens, the glass ball that bends what lies behind it, the unified water of the deep, the light grid of a place with roofs. What a program holds costs on the Mac even where it never runs.
- `look/underwater_view.gdshader` is one text for four programs, `adapters/godot/haze_program.gd` picks one before each picture. Counted for the M1 (instructions / picture reads / pixels at once): whole 4,768 / 59 / 512, well under the waves 3,853 / 27 / 512, over the deep's water 3,462 / 27 / 576, and in a place without a light grid of its own (garden, lagoon) 2,971 / 19 / 576. Near the surface, or with the ship's ball in view from outside, the whole one serves. All are drawn once while the place loads. AO_HAZE_PROGRAMS=0 = before. Not timed on the Mac yet.
- RULE: something new in the haze that is only there at times goes behind HAZE_BELOW or a define of its own, and `HazeProgram` learns when it is needed.
- Tests: `tests/test_haze_programs.gd` (HP1 to HP4, three planted faults), `test_place_speed.gd` PS13, both in the nightly run. Mac row: place_time.gd question "short_haze".
## 0.6.0-dev (28 Dec 2026, rock thread): fallen rock, a turned rock and three broken formations on the way to the Canyons (Gary's card: "All of it")
- What you will see: at the first big rock one large fallen block leans on its foot with smaller ones and the crumbs beside it; the rock at the big cliff's foot is turned and no longer looks like a starfish; three broken crags frame the way back and the bare hill across from the cliff, which were open sand.
- Why: Gary, 28 Dec: "If anything you should put more formations like that", "It's rubble system that is needed but might to improve".
- `tools/rock_cast/rubble_gather.py`: one block a heap, sunk by half, followers of two smaller sizes close beside it; no crumb taken away. Data: `sandboxes/calm_garden/way_out.json`; stores calm_garden_way_r6, calm_garden_way_broken_r2.
- Checks: test_way_out W1 to W5, run_calm_garden G1 to G8 and G11. G10 (the place's own work a tick) is over its limit on the cloud machine, as main was the same afternoon.
- Rough: the big cliff's straight-cut niche shows more now; it is next. Not checked: night, speed on the Mac.
## 0.6.0-dev (28 Dec 2026, crabs and shrimps thread): the boxer crab rebuilt part by part (Gary's card: "Yes, put it in")
- What you will see at the two leaning trees: a boxer crab that shows its face as the living one does: a tall shield of a shell with orange windows under its eyes, a cream brow with a crest of bristles, gold barred eyes lying in the shell's corners, a pincer that holds each anemone up beside its face, legs of clear rose with maroon rings and white dots.
- Why: Gary, 28 Dec, with three photographs: "Can be better. Check every party. Already seeing inaccuracies in the eyes. And legs/ silhouette". Each part was measured against his photographs (front outline within .02 of the shell's width down to four fifths of the face). Three fresh judges: 54, the crab before it 45, our best fish 65.
- `creatures/shell/` (README): `rear`, `hull.slant`, `sit`, `round`, `brow`, `lobes`, `margin`, `breast`, `eye.egg`, `mouth[].plate`, a claw's `gape`; `fit_outline.py` fits a shell's curves to a photograph; `coats.even` gives lanes one width; `kit.cut` cuts squares along the truer diagonal.
- `fish/shell.gdshader`: words for an eye whose pupil is painted (lash, glint, glint_up, glint_on, eye_rough, eye_rim), pits that mirror nothing, no dot where a piece closes; `fish/shell_hair.gdshader`: petals of jelly. The other five animals look the same before and after (compared in pictures).
- Store: assets/creatures/shell/r4/boxer_crab.tar. Checks: tests/run_shells.sh with both planted faults, run_tree_shrimps.sh, run_coral_trees.sh.
- Rough: from the side the shell is deep, a next version is in work.
## 0.6.0-dev (28 Dec 2026, fish maker thread): the flashlight fish redrawn (Gary's card: "Only the flashlight fish")
- `assets/creatures/anomalops_katoptron_nemo` r2_dec28 (replaces r1_dec22): dark copper, black head and fins, new eye, lamp. School species `flashlightfish`; no place casts it yet.
- `fish/creature_school.gdshader`: a light organ keeps its true size in the sun's shadow pass (it was drawn as wide as its glow there, and its shadow blackened the whole fish).

## 0.6.0-dev (28 Dec 2026, bubbles thread): the trails are mist and bubbles, not smoke
- What you will see: behind her jets, the sub and Atlas a soft, thin mist stays in the water and fades, and clear silver bubbles of all sizes rise out of it (Gary, 28 Dec: "Only the trails").
- How: the white fizz lives only at the fans (a fifth to half a second), behind it a thin mist of the finest air stays in the water for a second and a half, and in it are clear, silver bubbles of mixed sizes (`Bubbles.trail_mm`), each with five smaller ones that part from it as they fly (`crowd_mesh`, drawn, not counted), tumbling, rising through the water they lift. The sub's tanks blow off in gulps, without the column of fine air that hung there as smoke.
- A bubble that brushes past the lens melts away instead of standing there as a white pebble (`look/bubble.gdshader` 0.5.0).
- Pass checks: T1 to T3 in `core/m34_bubbles/PASS.md` (`tests/test_craft_air.gd`, the mist counted too). The splash and the wake wait on their own branch.
## 0.6.0-dev (28 Dec 2026, speed thread): the sun's shadows of what stands still can be drawn once and kept (switched OFF)
- What you will see: nothing yet. With AO_KEPT_SHADE=1 the shadows are practically the same (calm garden, mean difference 2 to 3 of 255); it is turned on after the Mac has timed it and Gary has seen both.
- Why: the hour now stands still while she plays (Gary, 28 Dec), and rock and coral do not move, yet Godot draws up to 2.9 million triangles of shadow every frame (2.2 to 3.8 ms on the Mac in the garden).
- `adapters/godot/kept_shade.gd`: four pictures round the eye along the beam, 10 to 160 m wide, each cut into tiles; a tile is drawn when it comes into view, at most 3 a frame, and stays. A stone that moves, comes or goes: only its own tiles. Another sun: Godot's map serves until all is drawn anew. Swaying fans and fish close to the eye are drawn each frame in a small one of their own.
- `look/kept_shade.gdshaderinc`: read softly once a pixel in the sun screen's pass; every lit material asks `SUN_ATT(world position)` in light() in place of ATTENUATION. A shader without a light() of its own takes `look/plain_light.gdshaderinc` (the clownfish eggs do). With Godot's map off a rock's program is 20 % shorter, a coral's 22 %, the sand's 8 % (tools/m1_weight, SHADOW=0).
- Tests: `tests/run_kept_shade.sh` (KS1 to KS10, three planted faults), `test_place_speed.gd` PS11 (nothing that throws is unknown to it) and PS12 (nothing the sun lights forgets to ask), both in the nightly run. Mac row: place_time.gd question "kept_shade".
## 0.6.0-dev (28 Dec 2026, caves and Canyons thread): the First Cave glows again, its sand lies in a calm line
- What you will see and why: the project's CHANGELOG.md.
- "film_top" in a light file (level or room; `adapters/godot/agx_effect.gd` film_top, `world_root.gd` LEVEL_WATER): how bright a light ends at white. Left out = FILM_TOP 5, open sunlit sand. `tests/test_film_room.gd` reads each place's own.
- `tools/blockout/sand_shore.py` (new): bends a cave's sand by a hand's breadth where it meets nearly level stone. `tools/blockout/mesh_to_raw.gd` (new): baked meshes back to the raw files the Python tools read. Store canyons_r25.
- `look/rock_surface.gdshader` WIDE_HOLES (a level's "ledges": "other": "holes", metres): the line of sight goes down into the tile's pits; a program of its own, only the First Cave's rock carries it. `tools/blockout/stone_eaten.py` makes pitted_c.png (alpha = how high the stone stands) and pitted_n.png.
- `AO_PARTS_OFF=ledges,forest`: the view without all that the canyon wall brought, its corals too (for the Mac run).
## 0.6.0-dev (28 Dec 2026, big corals thread): sunlight through thin coral, red sea fans with stem and twig, in the calm garden (Gary's card: "Yes, both")
- What you will see: with the sun behind it, a table coral's thin plates light up warm while its trunk stays solid; the garden's 37 red sea fans show deep red limbs in a lighter mesh, where they were one flat pink.
- Cause, light: the corals' glow from behind was tied to the distance from the foot, so only the farthest tips had it. Now a coral's file says how thin it is at each point (alpha of its paint, 1 = thick, as in every file until today), measured by rays with the new `tools/reef/kit/thin_paint.py` 0.1.0, and `coral_through` in look/coral_life.gdshaderinc lets the sun through there (life_through .70). Corals whose files say nothing look the same.
- Cause, fans: their paint lay above what the coral skin can show in the sun (.64), limb and twig alike. `thin_paint.py --deep` paints limbs deep and twigs below the cap, from the same measure. Shape and corners are unchanged.
- Checked: two blind judges, order swapped: 46.5 against 41 and 46 against 40 of 60; one more pass on their notes after that, not judged again. test_shader_slots PASS. Cost: a few multiplications a pixel, no new value from corner to pixel. Garden test: all pass but G10, which today's main fails the same (2.61 ms a tick against 2.60, both run at once on a busy machine). As many triangles and corners as before at every level; the coral's pixel program 12,652 instructions on the M1 against 12,597 (tools/m1_weight), no more texture reads. Not timed on the Mac.
- Placed by the garden picture thread: in `sandboxes/calm_garden/scene.json` eight fans' names (v279 to v297) and the first pink table's (kf_tiers_a_softrose_v249 to kf_tiers_t_softrose_v294) changed, nothing moved.
- Tried and left out: a new pink table coral, five forms, none clearly better than today's for blind judges.

## 0.6.0-dev (28 Dec 2026, ecosystem thread): the three sleeping sharks live on while the hour stands still
- What you will see in the First Cave: they start when you have come near, not before; a sleeper twitches or yawns, about every two minutes one rises, swims a round, short or long, and lies down again, and now and then the whole heap moves to its other beds. It goes on for as long as you stay.
- `core/m35_lives/heap.gd` 0.3.0: `fidget_s`, `moves`, `more_laps`, `waits_m`; the night is as it was. `sandboxes/cave_noon`: the hour is held at 12:36. Why: Gary's rule that the world's clock moves only with the story or her sleep. Checks: tests/run_cave_noon.sh, now thirteen (an hour of play in N13).
## 0.6.0-dev (28 Dec 2026, ecosystem thread): a shrimp that cleans fish
- What you will see in the calm garden, under the pink table (Gary, 28 Dec 08:06Z: "Yes, put it in"): a small clear shrimp on a coral under the pink table calls; a squirrelfish comes, hangs still and opens mouth and gill covers; the shrimp leaps over, walks about its face and picks; the fish leans in and its eye follows; then the shrimp leaps home and the next one comes. 42 guests an hour, no two visits alike.
- `core/m35_lives/clean.gd` the act, engine free; `blockout/blockout_cleaner.gd` stands it in a level (record key "cleaner"); `tools/blockout/cleaner_place.gd` finds the ledge, `cleaner_shot.gd` takes a quick picture. Pass numbers: `sandboxes/grey_cleaner/PASS.md`.
- `fish/fish_skin.gd`: where the skin of a swimming fish is at any moment, for what stands on it. `school_node.gd` `drawn(i)` says how a fish was last drawn, `held` keeps one still for something. `fish/shell_animal.gd` `carry()`: any crab or shrimp can ride and walk on another animal.
- `fish/shell_hair.gdshader`: glass is lit by the place it stands in (in shade it glowed like milk), and `marks`, `mirrors` say how plain it is.
- `fish/acting.gd`: a fish that is being tended leans in and offers its chin.
- Tests: tests/run_grey_cleaner.sh (three minutes). It works only while she is near (from 9 m, until 11); then the fish and it take about .3 ms a tick in the cloud, over our .25; not timed on the Mac. `AO_CLEANER=0` leaves the shrimp out, for a speed test.
## 0.6.0-dev (28 Dec 2026, crustacean thread): an animal of glass, the clear cleaner shrimp
- What you will see: nothing yet, it has no place in the game until Gary says yes. A shrimp one sees the reef through, with its gut, liver and milky muscle inside, wine-red spots, thin legs banded in rust and white; it stands high, sways, and reaches out with one claw at a time.
- `creatures/shell/`: `"glass": true` in a record makes any shrimp see-through (README, GLASS): true bodies for its organs, a near and a far wall, clear limbs stored before and after the body so that the near ones always lie in front. First record: Urocaridella antonbruunii, kind `glass_shrimp` (`fish/glass_shrimp.gd`).
- `fish/shell_hair.gdshader`: glass is drawn by what it mirrors, a rim with the water beside it and a wet line along the back. This surface is drawn after the underwater view, so it now dims and tints itself by the water in between; before, hairs and anemones kept their full colour from farther off. Seen beside the older pictures: the boxer crab, the porcelain crab and the cleaner shrimp look the same or fuller.
- Body: store round r3 of assets/creatures/shell. Tests: tests/run_shells.sh, now six animals (.16 to .2 ms a tick in the cloud, feet within 1.4 mm of the ground).
- Open: three blind judges gave it 57, the blue-lined snapper 69; its spots and organs were mended after that and not judged again. Not timed on the Mac, not tried on a moving fish.
## 0.6.0-dev (28 Dec 2026, film light thread): no dark band under the horizon
- Gary, 28 Dec, on a picture of the arch: "I see a very dark band in the horizon". What you will see: where the ground ends in the distance, the water goes on in one colour.
- Root (`look/underwater_view.gdshader`): where nothing is drawn under eye level the water assumes ground. It took a flat sheet at the level's own floor, .8 m under her there, though the ground lay metres lower, and thinned that sheet by the share the ground had fallen: the sheet's light went, the short haze before it stayed.
- Now that ground lies as low as the ground this way has really fallen (`w_fell`, from SeaFloorMap's water_open) and is lit and veiled as drawn ground is; `w_sea_share` is one rule for both. No new texture, no new pass.
- `tests/test_eye_level.gd` E2 (nightly): drawn and assumed ground at the same depth differ by at most 2 of 255; with the old sheet by up to 25, and it fails.

## 0.6.0-dev (28 Dec 2026, sand thread): sand that keeps marks (Gary's card: "Yes, put it in")
- What you will see: her hand, her feet and a crab's toes press into the sand, with a rim and a puff; the marks settle and heal slowly. `AO_SAND_MARKS=0` = as before: no node, no program, no line runs.
- `adapters/godot/sand_marks.gd` + `look/sand_marks_step.gdshader`: tiles of 0.6 m, cells of 2.5 mm, worked out on the graphics card only in the box that moves; sand goes in whole grains of 1/64 mm, or 16 bit pictures round thin flows away (3.7 % lost, now about 1 %). `look/ground_surface.gdshader` has the drawing between `#ifdef SAND_MARKS`, in no other program.
- `adapters/godot/sand_touch.gd` (who touches), `sand_plug.gd` (joins every place's sand by itself), `sand_back.gd` + `sand_fall.gd` + `look/sand_load*` (sand that lies on an animal, slides off, falls as grains and lies on the ground again), `blockout/blockout_ray.gd` (a grey ray that buries itself and bursts out; a stand-in, in no place yet).
- `look/bubble.gdshader` kind 3.5: a puff from a touch, brighter on top and darker under than the sand it hangs over. Kind 3 is as it was.
- Test `tests/test_sand_marks.gd` (12 checks, `--fault`), tools `sand_lab.gd`, `sand_film.gd`, `sand_in_game.gd`. Weighed, not timed on the Mac: the sand's own program 3 % heavier where there are marks.
## 0.6.0-dev (28 Dec 2026, garden picture thread): one sunlit group in each view of the calm garden
- What you will see and why: the project's CHANGELOG.md. Only `sandboxes/calm_garden/profile.json` "sun" "places" changed (16 before, 16 after); each now says in "what" what it is there for. A group of corals leads its view when it lies within 14 m of her, its neighbour is in shade ("sunny" below 0) and no wide sunny circle covers the hill behind it.

## 0.6.0-dev (28 Dec 2026, feeding thread): each fish eats in its own way
- What you will see and why: the project's CHANGELOG.md. Pass numbers and sources: `fish/EATS.md`.
- `fish/eats.gd`, `fish/sand_cloud.gd`, `gaits.json` (`eats`, acts with `ground`), `journey.gd` (to_ground, to_wall), `school_sim.gd` (what lies under the mouth; `guard` turns a calm fish no faster than it ever turns), `tests/test_eats.gd`, `tools/fish_eats.gd` (films; `DRY=1` says it all without a picture in 15 s).
## 0.6.0-dev (28 Dec 2026, water and light thread): bright light keeps its steps and its colour
- Gary, 28 Dec: "In some scenes/conditions the light is blown out". What you will see: sunlit sand in the Canyons and at the Coral Trees shows its ripples and its cream again, rock in the sun its form, her suit its yellow. Shade and middle tones are as they were.
- Measured: up to 23 % of the picture burnt to white on the way into the Canyons, 12 % in the crack at noon (7 % at 14:36), under .5 % in the garden. On his own picture the parked small ship's lamps had done it (mended in PR 849).
- Root: the look's film (`look/agx_post.glsl` look_film) had a shoulder half a stop wide. With the stops and contrast the deep places ask of it (2.3 and 1.6) all that is brighter than middle grey ended at one white.
- Now every stop from half white up to FILM_TOP (4.8 stops over middle grey) takes an equal step, worked out from each place's own stops and contrast (`adapters/godot/agx_effect.gd` film_softness), partly by the brightest layer alone, so cream stays cream. One place for all lights that wear the film; `AO_FILM_ROOM=0` = before.
- Second root: the eye stayed set for the deep floor when she came up onto shallow, brighter sand (the Canyons' bowl, 9 m down, burnt 27 %). A level's light may now say how deep the sand lies its stops were set for (`"ev_sand"`, metres; Canyons 20, Coral Trees 21); over shallower ground the eye closes by what the sun gained (`world_root.gd` rise_stops). Left out = as before (lagoon, garden). Check LF10 in `tests/test_lagoon_finish.gd`.
- `tests/test_film_room.gd` (new, 5 s, in the nightly run) puts the film itself to every light in `world_dress/light`, rooms included; the old shoulder fails it. `tools/blockout/level_stills.gd`: a look may name its "hour", and "as": "png".
## 0.6.0-dev (28 Dec 2026, speed thread): what Atlas sees has no light shafts, so his eye may stay open
- What you will see: his small picture has no sun rays in it. Hers is unchanged, and never dearer while his eye is open (it was: her haze took 1.75 times the work for as long as he looked).
- For his own display in the cockpit (Gary, 28 Dec: "Also one more display for Atlas camera feed"). `OwnShafts` and its second programs are gone; `god_sum_view` gives a small picture from another eye no shafts. Test: test_sea_programs.gd SP3.
- `tests/test_place_speed.gd` PS10 asks only cells whose corals are in view: the moss on the way out is hidden from the garden's start.

## 0.6.0-dev (28 Dec 2026, fish movement thread): every fish moves in its own way
- What you will see and why: the project's CHANGELOG.md. Pass numbers, sources, what is an estimate: `fish/GAIT.md`.
- `core/m31_school/gaits.json`: one record a species. `core/m31_school/journey.gd`: what it does second by second (acts with their own length, speed, turn, pitch, lean), in the school's step, engine free. `fish/gait.gd`: which fins carry it; the work comes from the push that drag and the gain of speed ask for, shared between tail, side fins (oars or wings) and the wave along back and belly fins.
- `fish/creature_school.gdshader`: side fins that beat as wings, a wave along the soft back and belly fins, and the body bends behind the ribs in a turn for those that do. `fish/head_motion.gd`, `adapters/godot/school_node.gd`: ask the gait.
- `core/m31_school/school_sim.gd`: a school closes ranks after a fright before each goes its own pace again; a fish past its home range turns home, round a rock along its face.
- `tests/test_gaits.gd` (in run_school.sh): F1 to F5, planted fault. `tools/fish_gaits.gd`: one fish in a bare tank, in its coat or all on one grey body. `tools/stage.gd`: SCHOOLS= puts any fish into the lagoon's middle, the lagoon itself unchanged (test level).

## 0.6.0-dev (28 Dec 2026, feeding thread and light thread): no white squares in the shade under her hand, small fish throw a shadow
- Gary, 28 Dec: "I'm seeing squares artifacts in the film where the hand is". What you will see: a hand, a small fish or a shrimp a few centimetres over the sand has one soft, dark shade under it; before, a hand's was full of white squares and a small fish had none.
- Root (`look/mover_shade.gdshaderinc`, found by the feeding thread): the search for what stands in the sun turned its ten looks once per centimetre of ground, so whole centimetres missed the hand together; it spread them evenly over 37 cm, and a margin of 7.5 cm skipped all that is close to the ground. Now a turn per millimetre, looks thickest in the middle, margin 1.2 cm. Still ten looks: no more work a pixel.
## 0.6.0-dev (28 Dec 2026, fish maker thread): triggerfish and Moorish idol with new eyes and tails
- What you will see: see the root CHANGELOG.md. Packs rhinecanthus_aculeatus_nemo r3_dec28, zanclus_cornutus_nemo r2_dec28; no fish code in the engine changed. `look/ship_ball.gdshader` reads the projection's height with abs() (check S32 was red in main): four soft samples of the glass lie the other way up, nothing else.

## 0.6.0-dev (28 Dec 2026, ships thread): the ship's glass has a wall, bends what lies behind it and shows its years
- What you will see: a clear ring of glass round the ball's edge that shows the far side bent and turned over (light sand over the top, blue under the belly), a line of light where it begins and where it ends. Through the middle, and from her seat, nothing changed.
- Root: the picture was right, and that was the trouble. Under water, acrylic (1.49) blows the air in it up by 1.49 / 1.333; with a wall under 10.5 % of the radius the air then fills the ball to its edge and the wall cannot be seen from any side. `look/ship_ball.gdshader` now draws the air at its true width (`inner`) and past it the glass as a solid ball of 1.49 bends it. A choice for the eye, said there.
- The ring looks at the sea with the mirror's own words (around()) and at the ship through the finished picture and its depth, which the underwater view has asked for already. Only half of the ship's part is shown (ship_k): with all of it the dark arch made a rubber ring of the glass.
- One look round for each pixel, whichever part it lies in: two looks weighed twice as much (`tools/m1_weight`).
- `look/ship_ball_within.gdshader`: her dashboard's line, mirrored in the glass, is seen from inside only; from behind the ship it drew an arc in the air over her head.
- `vessel_rig.gd` WALL is the one number for the thickness; test_sub_model SM14 holds it to the builder's (fault bubble). SHOWN 0.5: half of it is drawn (Gary: "Yes, but thinner").
- THE BALL BENDS THE PICTURE BEHIND IT (Gary: "Add slight optic refraction"): `look/ship_lens.gdshaderinc`, called by `look/underwater_view.gdshader`, the one place that lays the water over the finished scene, so she, her cabin and the sea bend together and the water between stays right. BEND -0.10: at the edge things are drawn a tenth further out than they are. The real ball (air under water) draws them further IN, but then the arch hides what one ought to see beside it, and things stood twice along its edge; this way round every pixel finds what it needs. What stands before the glass is not touched, and from inside nothing bends.
- VERY SLIGHT IMPERFECTIONS, all from the making (Gary: "Imperfections should come from manufacturing.", "Not too much. Just enough ."): such balls are cast as two halves and joined with the same acrylic. `look/ship_cast.gdshaderinc`: the joint, a finger wide, not quite even and almost clear (on a finer, brighter one Gary said "You can make it thicker but clearer", "Until it’s barely noticeable"), round the ball's middle, 14 bubbles of 3 to 5 mm in it; seen from both sides of the glass (`made`). In the lens step the picture is uneven by up to 3 mm (WAVE) and lifts a little at the joint. The wiping marks of the first version are gone.
- Over eye level nothing bends: the sea from below is drawn later and straight, and what stood before it was cut in two where the bent sand ends. `tools/ship_look.gd` view joint = an arm from the glass.
- Cost on the M1: the water view 4,656 instructions a pixel (4,336), most of the new ones run only inside the ball; the glass 4,619 (3,948). None of it with no ship within 40 m.

## 0.6.0-dev (28 Dec 2026, speed thread): the fish's skins are not handed over anew in every picture
- What you will see: nothing new. Less work for the processor in every picture where there are fish; not timed on the Mac.
- Cause: since 24 Dec `world_root.gd` named the picture of the rocks' shade (`god_rock_tex`) again in every frame, though it is always the same one. Whoever names a global picture has Godot make every material that reads it ready anew: 75 fish skins a picture in the calm garden. Now it is named when it changes.
- The fullest picture hands over 42 of the 64 KB a Mac holds, it was 53.
- `tools/perf_runner/handover_count`: counts 44 pictures (it stopped at 26 and missed the fullest, number 29; found by the canyon wall's thread), says how many sets of each size a picture had, and HC4 = at rest hardly anything is handed over.
- `place_time.gd` 0.5.1: rows for the haze without Atlas's shafts and for the anemones that stand still.

## 0.6.0-dev (28 Dec 2026, crustacean thread): shrimps and crabs closer to the best fish, and two new kinds
- What you will see: the harlequin shrimps, the cleaner shrimp and the boxer crab at the leaning trees get living eyes (dark, wet, one bright window), flesh one looks into, soft darker joints, whole fine hairs, veins and freckles that follow the shell. The boxer crab has a mouth. New and ready for a place to cast: banded coral shrimp (`banded_shrimp`), porcelain crab (`porcelain_crab`, its two fans sweep the water in turn).
- `creatures/shell/` 0.3: three kinds of surface (dense and glazed by point, clear, soft), see its README. `fish/shell_hair.gdshader` 0.3.0: hairs, fans and an anemone's fingers are truly see-through; the underwater view repaints the screen from a copy without such things, so they are drawn after it. Before, they broke into dots.
- `fish/shell_contact.gdshader` 0.4.0: the shade under an animal takes the colour of a coral's shade beside it (it was a blue patch on warm stone) and asks the sun's own shadow first, so ground that is already in shade is not darkened twice.
- Bodies: store round r2 of assets/creatures/shell. New tool `tools/shell_in_lagoon.gd`: the animals on the calm lagoon's ground in a minute and a half, for trials.
- Tests: `tests/run_shells.sh`, now five animals; `tests/test_shells_place.gd` reads the places from world_dress (they lay in a sandbox, which the nightly check SB1 forbids).
- Open: blue-lined snapper still clearly ahead (75 against 69 at most, twelve blind judges); the harlequin is still a little like china; not timed on the Mac. In the game: the three renewed ones (Gary's card, 28 Dec 2026); the two new kinds have no place yet.

## 0.6.0-dev (28 Dec 2026, speed thread): haze, corals far off and anemones carry only the work they show
- What you will see: nothing new, the picture is the same. The garden should run faster; not timed on the Mac yet.
- THE HAZE covers the whole screen. Since 26 Dec its program, and the sea's seen from below, also held the light shafts as Atlas's small picture sums them from his own place, though his picture is seldom open. Now there are two programs, and the long one is worn only while he looks (adapters/godot/own_shafts.gd). On an M1: haze 7,616 to 4,299 instructions, sea from below 10,219 to 8,267 (tools/m1_weight). Test: test_sea_programs.gd SP3.
- CORALS: cups, grain and swellings are gone from the picture past about 3.5 m on Quality, but every coral carried them. A batch whose nearest coral stands farther off wears a program without them: 14,388 to 9,314 instructions, five values fewer handed over at each corner (ReefCell.far_program). At the pink ledge 281 of 361 batches wear it. Not one pixel differs in three views (test_coral_far.gd). AO_REEF_FAR_PROGRAM=0 = as before; the Mac test asks it as "corals' short program far off".
- ANEMONES AND FEATHER STARS were drawn twice in every picture, as the corals had been until this morning: the pulse of the one kind that pulses names TIME. Only that kind's program has it now (SoftLife.program, `#ifdef PULSES`). The garden has 58 such animals. Test: test_still_programs.gd ST3.
- Still rough: a coral that Atlas looks at from close by while she is far away shows without its fine grain in his small picture. The first start after this builds a few programs more.
- test_place_speed.gd asks every place for both (PS10). test_still_programs.gd reads #ifdef as the program does.
- Budget for new work in the garden (an estimate until the Mac test): plans/perf/BUDGET_GARDEN.md.

## 0.6.0-dev (28 Dec 2026, ships thread): into the ship sooner where the water is shallow
- What you will see: in 5 m of water she dives beside the ship and is in her seat about 1.5 s sooner; she no longer slides over the ship's back and swims round it a second time. From key to seat, mean of 24 starts and swells: 6.9 to 5.4 s, the slowest 8.8 to 6.6; calm shallow water 7.0 to 5.3; deep water 5.4 to 4.7.
- Root 1: the ship comes to meet her along the straight line between her and the next free place on her way (`core/m09_vessel/aboard.gd` _meet). Under the water's top it cannot rise, but it came sideways all the same, so it slid in under her. go_meet() now gives its speed from hers: it goes along with what a swell does to her, and sideways only as fast as she gets down.
- Root 2: she took the hull for the sea floor. A swimmer levels out over the ground she sees (`swimmer_locomotion.gd` _floor_line), and her ray down met the tanks and engines. While she climbs in, the hull is left out of that ray (`vessel_rig.gd` hull_no_floor); she still cannot swim through it.
- Root 3: from an upright hover her kick alone gets her down 0.5 m in 2 s. Where the way down is hers alone she dives as with the dive key, with an arms' pull: 1.3 m.
- The curve through the ring takes her from 0.7 m (0.55): a swell had carried her past it.
- One sees her climb in: from its place over the stern the lens lost her below the picture for up to 2 s and showed an empty ship. While she goes in or out through the floor it stands 1.75 m lower (`vessel_rig.gd` UNDER_Y), looks under the hull, and comes up again as she sits.
- tests/test_sub_play.gd: two more starts in 5 m of water, the swell cases must be done within 8 s (12), she must stay in the picture, planted faults "slides" and "above". `tools/sub_film.gd` DEEP, START, SWELL, WAY for a before and after.

## 0.6.0-dev (28 Dec 2026, bubbles thread): air that sticks to her when she comes back into the water
- What you will see: whatever of her was out of the water takes small silver beads down with it. They creep up her hair and suit and join; one grown too big in her hair swells and bursts, its skin in rags and droplets flying off, one at a time; others let go and rise, the last small ones soak away. All gone in about two seconds.
- New `adapters/godot/held_air.gd` 0.3.0 (Bubbles ticks it; `AO_HELD_AIR=0` = off): no bead has a time of its own, only a hold that fades against its lift and the stream past it. Kind 1.4 in `look/bubble.gdshader`, `tests/test_held_air.gd` (H1 to H6, three planted faults) in `tests/run_bubbles.sh`, `DIVE=1 LEAP=1` in `tools/bubble_girl.gd`.
## 0.6.0-dev (28 Dec 2026, ships thread): a bigger glass ball that hugs its frame
- What you will see: the ball is 2.52 m across (it was 2.41) and fills the yellow arch; the dark gap round it is gone, a thin rubber lip lies on the glass along both rims. More room in it, the same ship around it.
- Root: ball and frame are drawn from the same few numbers in `tools/small_sub/chassis.py`: R (ball), AIR (to the lips it turns in), NEAR (so much further the covers); 30 and 56 mm became 14 and 22. What had to follow: the ball's three wheels 68 mm (80), Atlas's dock 2 cm up and 2.5 back (`dish`), water tanks 2 cm out, gills 4 cm back (the shoulder had become too thin there), sofa and sill 4.5 % wider (`cabin.py` WIDE), glass 10 cm, so still 200 m.
- What rides on the ball (door ring, hinge, bolts) is sunk flush now, it stood 15 mm out and would have caught in the closer frame; test_sub_model SM11 holds it to 10 mm.
- The deeper sill hid the way ahead in the steepest dive (SM10): before her it now falls away towards the glass.
- The lip is looked for on the ball (`chassis.py` lip()): from the middle of each opening outward to the covers' edge, so it follows whatever the forms do. The dark lining of the arch keeps inside the same edge.
- The painter hung for ever on a splinter of a triangle that lies flat as a line (Blender packs such a sheet without end): splinters under a hundredth of a square millimetre are dropped before (`paint.py` bake()).
- `vessel_rig.gd` WINDOW is the one number the game keeps for the ball. `tools/ship_look.gd` view rim = where the glass meets the arch. Models assets/vessel/r14.

## 0.6.0-dev (28 Dec 2026, ships thread): by day the ship's lamps only glow
- What you will see: when the parked ship turns its lamps to her by day, the sand and the corals round her keep their colours and the net of light. (Found by the garden's picture thread; they went flat white.)
- Root: the lamps' strength was divided by the picture's exposure, so they shone as strong against the noon sun as against the night. A lamp has one strength; `vessel_rig.gd` gloom() says how dark it is round the ship (hour, depth, a roof of rock) and LAMP_DAY leaves a fiftieth in the sunlit shallows: 9 % of the sun on the sand at most. At dusk, by night, from 45 m down and in caves nothing changed. Guarded by test_sub_model SM13 (fault noon).
## 0.6.0-dev (28 Dec 2026, crustacean thread): shrimps and crabs closer to the best fish, and two new kinds
- What you will see: the harlequin shrimps, the cleaner shrimp and the boxer crab at the leaning trees get living eyes (dark, wet, one bright window), flesh one looks into, soft darker joints, whole fine hairs, veins and freckles that follow the shell. The boxer crab has a mouth. New and ready for a place to cast: banded coral shrimp (`banded_shrimp`), porcelain crab (`porcelain_crab`, its two fans sweep the water in turn).
- `creatures/shell/` 0.3: three kinds of surface (dense and glazed by point, clear, soft), see its README. `fish/shell_hair.gdshader` 0.3.0: hairs, fans and an anemone's fingers are truly see-through; the underwater view repaints the screen from a copy without such things, so they are drawn after it. Before, they broke into dots.
- `fish/shell_contact.gdshader` 0.4.0: the shade under an animal takes the colour of a coral's shade beside it (it was a blue patch on warm stone) and asks the sun's own shadow first, so ground that is already in shade is not darkened twice.
- Bodies: store round r2 of assets/creatures/shell. New tool `tools/shell_in_lagoon.gd`: the animals on the calm lagoon's ground in a minute and a half, for trials.
- Tests: `tests/run_shells.sh`, now five animals; `tests/test_shells_place.gd` reads the places from world_dress (they lay in a sandbox, which the nightly check SB1 forbids).
- Open: blue-lined snapper still clearly ahead (75 against 69 at most, twelve blind judges); the harlequin is still a little like china; not timed on the Mac.

## 0.6.0-dev (28 Dec 2026, speed thread): what stands still is drawn as standing still
- What you will see: the same picture, faster wherever there are corals. Not timed on the Mac yet: its clock had 13 to 25 ms a picture in the very pass this empties (arrival, pink ledge).
- Cause: Godot takes a material whose vertex() names TIME for a moving thing, whether that line ever runs or not. It works out each corner twice, now and a picture ago, in the depth pass and in a colour pass of its own ("Render Motion Pass"). The corals' and lagoon stones' program carried a sea fan's swaying behind a switch that was off. In a small check in the cloud (a grey ball, one line with TIME in it) both passes took 1.5 to 1.8 times as long.
- Now the swaying is in the program only where a material joins the water's sway (`WaterSway.join`, `#ifdef SWAYS` in `look/seabed_surface.gdshader`). The garden's swinging fans keep it: they do move.
- `tests/test_still_programs.gd` (nightly, planted fault): every drawing program with TIME in vertex() must be named there with what it moves. `tests/test_place_speed.gd` PS9 asks the garden itself.
- The Canyons' sand has the bake and the small programs too (`GroundSplit.lay`, one call for every place). Same picture: `tests/test_place_sand.gd -- --canyons`.
- The coarse shell sand's grain is on the card once, not once for each sand that wears it (`layered_floor.gd`).

## 0.6.0-dev (28 Dec 2026, speed thread): the garden's sand gets the lagoon's speed-ups
- What you will see: the same sand, faster. The Mac run of 28 Dec put the calm garden's sand at 5 to 8 of 37 to 40 ms.
- Cause: the sand's noise baked into a picture (SandBake, 28 Nov) and the smaller programs for plain sand (GroundSplit, 23 Dec) were handed to the lagoon's floor alone. A place built from a picture (ScenePlace: the calm garden and what stands beside it) lays its own sand, and drew it with the one program of the whole ground: 42,700 instructions a pixel on the M1, 22,600 now close by and less further off (`tools/m1_weight`).
- Now `ScenePlace._cheap_sand` gives both to every sand it lays, and builds all their programs while the place loads. `SandBake.bake_now` bakes without waiting for a picture; `GroundSplit.take(..., outside)` also takes sand beyond the bake. AO_PLACE_SAND=0 = as before.
- So that it does not happen a fourth time (the lagoon's floor pack lost the bake from PR 501 to 23 Dec, places lost the graphics presets until 25 Dec): `tests/test_place_speed.gd` (nightly, with a planted fault) asks the garden as it stands whether each speed-up is there. `tests/test_place_sand.gd` lays the pictures with and without on each other.
- A coral past its bumps no longer asks the noise how many it would have (`look/coral_life.gdshaderinc`, found by the garden's coral thread).
- Before and after are the same picture: .02 to .04 of 255 apart on average, no dot by more than 8, from four places in the garden (`tests/test_place_sand.gd`).
- The lagoon's small sand programs were built when she first swam up to a piece: 12 at once that the picture waits for, a likely part of the 2 to 3 s freezes of the Mac run (the next run's notes will tell). Now `GameRoot._bake_sand` has them built at the start, one for all pieces of a material (`GroundSplit.all_kinds`; test GS7).
- `tools/perf_runner/place_time.gd` 0.5.0: `--questions programs` (what the corals' and the sand's own programs cost, piece by piece), "the sand's cut"; `slow_notes.gd` says of each frame over 80 ms what was built in it. mac_session.sh step `garden_programs`.

## 0.6.0-dev (28 Dec 2026, big corals thread): the maps from above draw whole corals again
- What you will see: nothing by eye. The rock under the lagoon's ledge has its bluer shade back (look check LC1 lagoon_key was 3.7 dE there, limit 3).
- Cause: since 26 Dec (e57f2683) the maps of the sea floor and of the rock's shade draw lighter copies. The simplifier's error is a mean one: at the 4.7 cm meant for stones, corals were up to 40 cm off and lost a third of their skin, so the light worked out from those maps was wrong.
- Now: a coral's copy is made at `ShadowCopy.CORAL_ERR` (1.2 cm) and must keep nine tenths of its skin, or the coral is drawn as it is. Stones as before (2.18 to .20 million triangles in the calm garden).
- Test: SC9 in tests/test_shadow_copy.gd (the old tolerance fails 160 of 168 kinds).

## 0.6.0-dev (28 Dec 2026, fish maker thread): six fish in the film's hand, new eyes
- What you will see and why: the project's CHANGELOG.md. New here: `core/m31_school/school_species.json` `batfish`, `butterflyfish`, `foxface`; six packs in assets/creatures; tests/test_school.gd holds them to what the other close fish are held to.

## 0.6.0-dev (27 Dec 2026, ships thread): the ship keeps its scars
- What you will see: where the hull hits rock, the yellow paint breaks off in chips, a pale rim of primer and bare metal under it; where it drags along, long straight scratches stay. Fresh places carry the reef's pale lime, which the sea washes off in some minutes. The glass never gets a mark. In the next place the ship still has them.
- `core/m09_vessel/ship_scars.gd` keeps only where paint was taken, how much and which way the rock went: a box of points 7 cm apart round the hull, 48 places at most, and the more is gone the less a new knock takes. `look/ship_scars.gdshaderinc` (in painted_shell.gdshader, only where `scar_k` is set) lets the lacquer break along its own grain. How much is gone (alpha of the box) is the degree: `LIGHT` to `CRASH` by the speed of the blow, a scrape's most by its speed, blows at one place add up; the shader goes from soft and fine to torn (`deep`). `kind`, the stuff's own roughness, tells lacquer (primer, then metal) from the dark frame (metal at once) and from rubber and fin (only pale).
- `vessel_rig.gd` on_skin(): the balls the hull is felt with are rounder than the hull, so the mark goes to what stands out farthest towards the rock there. `VesselRig._lived` carries the scars from place to place; the game has no saved game yet, `told()` / `retold()` are ready for one. AO_SHIP_SCARS=0 turns it off.
- Cost: a knock .8 ms, handing the box to the picture .5 ms, a tick without a knock 2 us (cloud). Test: test_ship_scars.gd (faults beside, forgets). To look at it: tools/ship_look.gd SCARS=...

## 0.6.0-dev (28 Dec 2026, bubbles thread): the pools under cave roofs in the cave's true light
- What you will see: under a cave roof the pools of her breath mirror the dark cave and its bright mouth; they were flat grey plates.
- look/roof_air.gdshader 0.2.0: root = its brightness had been set on a film in which the rock threw no shade (PR 835). Now the picture's own soft colours that way, the water's glow and the sunbeams in it, no gain of 2.2; broad ripples, small pools almost still, a rim that shines on one side only.
- In a dark place a bubble is lit by place_lit to the power .65: it mirrors the bright mouth as well as the wall beside it.
## 0.6.0-dev (28 Dec 2026, giant trees thread): the shade gate reads shared skins
- `tests/test_screen_ao_gate.gd` 0.2.1: the nightly called `giant_coral.gdshader` and `giant_polyps.gdshader` shaders without the shared shade (G1). They have it: both are two lines round `look/giant_coral.gdshaderinc`, which holds their fragment() and calls screen_ao(, and the gate read only the outer file. It now reads the included file that holds the fragment() too, and no other, because the mere definition in `screen_ao.gdshaderinc` would pass for a call. New planted fault "shared", also in `tests/run_cortao.sh`. No shader touched, the trees look as before.
- Still red in G1, rightly: `look/pack_ring.gdshader` (the girl's thread).

## 0.6.0-dev (28 Dec 2026, ecosystem thread): three tests filed under the levels they test (SB1)
- `sandboxes/registry.json`: grey_dwell is registered (it had its scene and test, but no line and no `run_grey_dwell.command`), with test_dwell_garden.gd; test_tree_homes.gd and test_shells_place.gd stand under coral_trees. No test and nothing in the game changed. Known: run_grey_dwell.sh still has one red, "D10 calm digger" (the triggerfish, not in the game).

## 0.6.0-dev (28 Dec 2026, ecosystem thread): a pair of Moorish idols in the calm garden
- `core/m35_lives/couple.gd` 0.1.0: two fish that take turns along a rock face, hang out before the open water, let a calm visitor watch and hide from a rush. A mind of `blockout/blockout_dwell.gd` ("couple"), one more record under "dwell" in `sandboxes/calm_garden/profile.json`.
- Places: `world_dress/calm_garden_idols.json`, found by `tools/blockout/couple_place.gd` on the drawn skin and from the player's own camera. Run it again when corals or stones on that shoulder move (its head says how).
- About .07 ms a tick. Tests: `tests/run_grey_idols.sh` (in run_all), numbers in `sandboxes/grey_idols/PASS.md`.

## 0.6.0-dev (27 Dec 2026, bubbles thread): her air under cave roofs
- What you will see: under a roof her bubbles no longer stick where they hit and wink out. They slip along the rock, up the slope, and gather in the high places as level silver pools with a liquid edge, rings running over them as more comes in; full pools spill over their lip and go on; at the open end of a roof the air climbs on to the surface. In a cave her breath is silver in the sunbeams; it was black specks.
- How: RoofAir (adapters/godot/roof_air.gd 0.1.0) looks at the rock every 22 cm of a bubble's way (one or two rays) and lets the shader glide it between (Bubbles.slide, kind 1.25); speeds by Dubois 2016. A pool is one flat sheet at its own level, its outline felt with 32 rays and rounded as the water's skin rounds it; two that meet become one (look/roof_air.gdshader). At most 10 pools, gone within minutes.
- look/place_lit.gdshaderinc: air is lit by the place's own light and by the sun where a beam comes through the rock (rock_shade.gd's picture). In open water nothing changes.
- AO_ROOF_AIR=0 = as before. Test: tests/test_roof_air.gd. See it: tools/roof_cave_film.gd, tools/bubble_girl.gd ROOF=1.2.
## 0.6.0-dev (27 Dec 2026, ecosystem thread): a harlequin shrimp pair lives at the leaning trees
- `core/m35_lives/duo.gd` 0.1.0 (two walkers that share a table: she eats, he keeps the door, they meet face to face; a calm visitor is met by him, a rush shuts both claws and they back into the hollow) and its plug `blockout/blockout_duo.gd`, record key "duo". Place: `world_dress/coral_trees_shrimps.json`, found by `tools/blockout/home_place.gd` on the drawn skin (again when roots or sand there move).
- Cost .30 to .37 ms a tick while she is within 9 m, nothing beyond. Tests: `tests/run_tree_shrimps.sh` (in run_all), numbers in `sandboxes/grey_tree_homes/PASS.md`.

## 0.6.0-dev (27 Dec 2026, crustacean thread): a boxer crab and a cleaner shrimp at the feet of the two leaning trees
- `creatures/shell/` (repo root): one maker for shrimps, crabs and a sea star, driven by a record per species; `fish/shell_animal.gd` walks them (feet that stand stay, eyes, claws, moods), `fish/shell.gdshader` is their coat. About twice life size. Bodies in the store: assets/creatures/shell/r1 (harlequin shrimp and sea star too, not placed yet).
- `blockout/blockout_shells.gd`, record key "shells": single animals on their own spot of the drawn skin; they stroll, look at her, draw back when she rushes. Places: `world_dress/coral_trees_shells.json`, baked by `tools/blockout/shells_place.gd` (again when wood or sand there moves).
- Tests: `tests/run_shells.sh` (in run_all). Mended beside it: `tools/perf_runner/place_time.gd` gave a lambda to a GPU callback (the quit check was red).

## 0.6.0-dev (27 Dec 2026, girl's model thread): thumb up along the bar, a full palm
- `core/m04_body/hand_grip.gd`: a bar lies on the slant in her hand (SLANT 4 to 20 degrees by thickness, SLANT_STICK 12), the thumb points up along it (UP) and bends sharply in no joint; before(): square to the bar, a little low, then up into her place. `arm_hold.gd`: takes less of the slant where her wrist would tip sideways (LEANS).
- `tools/girl_light/hands.py` BALL: one shape per hand that fills the hollow under a closed thumb (blend shapes ball_l, ball_r on girl_hands_LOD0 and 1); `adapters/godot/girl_model.gd` _thumbs drives it, `look/girl_light.gdshader` shut flattens the palm's painted lines. Store: light_r13.tar.

## 0.6.0-dev (27 Dec 2026, rock thread): rocks for the gate of the leaning trees; any level can take rocks beside it
- In the game on Gary's card of 27 Dec, "Yes, put them in" (before, on the leaning trees: "Need rock work."). What it brings: a low shoulder of rock beside the way, clear of every root, and behind it a taller one with 33 fallen stones, sand drifted against both: `sandboxes/coral_trees/rocks.json`, sand and light grid in assets/world/coral_trees_rocks_r7.
- Cause that this place had none before: `blockout/blockout_level.gd` built a "beside" part only in a level with a picture's own "place", and never read one from a level with a "base". Now it does both. `adapters/godot/scene_place.gd`: `part` says so, `at_side_of` may be empty.
- tools/rock_cast: isle_under.py 0.1.0 (new); sand_bank.py 0.8.1 (a plain grid for ground, "clear", "dunes"); rock_fall.py 0.5.0 ("clear"); way_part.py 0.2.0 (`--way none`).

## 0.6.0-dev (27 Dec 2026, bubbles thread): air and stirred water behind Atlas and the ship
- What you will see: when the ship starts down, its tanks let their air go in two plumes that climb past the ball; on the boost its two engines leave loose silver air behind, wherever they are tipped; on its way it stirs clear water only. Atlas coughs a little air when he hurries, and flies clear otherwise. Near the bottom both lift sand.
- How: one node, CraftAir (adapters/godot/craft_air.gd 0.1.0), asks everything in the group "jets" where its ducts are and how hard they push (jets_now), and uses the girl's own three layers: clear water, loose beads, single bubbles. A new vessel needs only that one function. vents_now = tanks.
- The water parts round the ship's glass ball and takes the bubbles along (look/bubble.gdshader `ball`): Atlas flies ahead, and his air ran through the cabin.
- JetWash.step does its sums without small arrays: a quarter less time.
- tools/ship_look.gd: DRIVE takes straight up or down, boost, and backwards. AO_CRAFT_AIR=0 = as before. Test: tests/test_craft_air.gd.
## 0.6.0-dev (27 Dec 2026, ships thread): a parked ship costs next to nothing
- What you will see: nothing new. It still hears her, wakes, bows, turns to her and dips its lamps, at the same moments.
- In the garden's rushed visit, where she only swims past it, the ship took 394 us a tick, as much as Atlas; now 60, and 36 while it sleeps (same slow cloud machine). `adapters/godot/vessel_rig.gd` _alone(): with nobody in it or at it, it works in every 2nd to 12th tick, the further she is the seldomer, in every one while it makes a gesture; _process() glides from one step to the next. Its place is worked out only while it turns or drifts.
- For every ship, driven ones too: _roomy() feels once with a drum round the whole hull, and only if something is in it do the 18 balls feel for themselves. The hull's 189 balls in the physics are shapes of one body now, not 189 nodes that hear of every move, and it is moved only when it stands somewhere else.
- `core/m09_vessel/ship_body.gd` divides a long step, its soft tail swung up in steps over 0.1 s. AO_SHIP_THRIFT=0 works out everything every tick, to compare with. Test: test_ship_thrift.gd (the same swim past it twice; fault deaf).

## No mirrored tails: the five close fish with two lobes that differ (27 Dec, close fish thread; Gary: "Looks better. But tails are rarely perfectly mirrored."; "All five" on the card "Put the five close fish with uneven tails in the game?")
- What you will see: no tail is its own mirror image any more. The upper lobe is a little longer and ends in a point, the lower one is blunter, the fan hangs a little and the fork sits off the middle, each kind of fish in its own way; and each fish leans its fan slowly to and fro as it swims. The sergeant major's tail is one clear silver blue with round tips, the snapper's has fewer and broader rays, the clownfish's clear edge is a soft film instead of a row of even ticks. The tiny black dot at the foot of the sergeant major's belly fins is gone.
- CAUSE: an outline read off 6 to 13 photos is their average, and an average is mirrored. Measured on 14 living tails: the longer lobe longer by 4 to 9 %, the fan leaning 1 to 8 degrees off the stalk's way, the fork 1 to 9 degrees off the middle.
- HOW: `creature_maker/fins.py` uneven (record word `skeleton.median.caudal.lobes` = long, lean, fork, blunt; values in `creatures/tracer/living/*.json`; false for a trace of one fish), margin_row `turned` (a tail's rays end closer together where the margin turns: a round tip was cut off in straight pieces), TAIL_ROWS (its rows closer together toward the tips), COMB and RIM_WORN (a clear edge: no two hairs alike, its film worn back unevenly); `coat/skin.py` fin_tone (what mottles a coat lies under scales: a dull fin keeps its one hue); `cage/near_fins.py` root_skin (a foot of flesh is never thinner than its fin's web). Motion: `head_motion.gd` fan_lean, `creature_school.gdshader`.
- Packs: lutjanus_kasmira_nemo r21_dec27 (kit snap76), caranx_melampygus_nemo r20_dec27 (trev78), abudefduf_vaigiensis_nemo r10_dec27 (serg65), thalassoma_lunare_nemo r9_dec27 (wr44), amphiprion_ocellaris_nemo r16_dec27 (clown58); they supersede r20, r19, r9, r8 and r15. The snapper gets one more round (Gary: "Snapper tail needs to be more uneven regardless of photo", "More fringes perhaps").
- Checks: `tests/test_tail_lobes.py`, `test_root_skin.py`, `test_living_skin.py`; blind critic beside the Finding Nemo stills: the uneven tail preferred in 5 of 5 pairs (before the last pass on its notes).
- `tests/test_school.gd` S49 reads four times as many points of a flank: with 200 one point more under the gill cover's edge tipped it.

## 0.6.0-dev (27 Dec 2026, ships thread): the ship picks her up, and its cabin has a back
- What you will see: she asks to get in and the ship glides to her; she sits 3 to 5 s later in deep water, from every side (it only waited, and took 6 to 10). The view stays calm behind the ship while she climbs in. The back of the sofa, which one always looks at, is a dark shell that carries pale cushions.
- How: `core/m09_vessel/aboard.gd` _meet() drives the ship so that her next point round the hull comes to her; her place is kept in the ball's frame, not the hull's (her eye jumped 170 to 600 mm when the ship moved).
- Root of a lens that dived at the glass (4.9 m to 1.8 m behind the ship, up to .78 m in a step): `adapters/godot/camera_rig.gd` laid her own place for the lens over the ship's. The frame says now how much of the view is hers ("hers"). Seen only with the finished girl's body, the test ran with the grey one: run it with AO_GIRL_BODY=girl.
- Called over the domes the ship could stop 4.6 m above her, out of her reach (in the main game too, seen with the finished girl): the place was chosen by thin rays and only later felt out with a ball, which found the branches. `core/m09_vessel/ship_comes.gd` now feels a place out before it settles on it, takes the one nearest to her height where none is right, and goes round her with room to spare. 1.6 m above her now. Feeling costs up to 2.4 ms over a reef: at most two in a tick (was five).
- Her hand on the console: the grips of sonar, lamps and Atlas's button in `core/m09_vessel/small_sub.json` had `axis` written as the button's own direction; it means from her little finger to her index finger. So the hand stood on edge, 9 mm of finger in the button, wrist bent by 58 to 74 degrees. Now it comes in at a slant from its own stick (palm down hides the button from her eyes): 2 mm, 18 to 22 degrees. The finger goes with the lever's `knob` and does not turn with the lever (`vessel_rig.gd`). Look at it: `tools/ship_look.gd` REACH=sonar:1.0. Test: test_sub_play "hands", fault edgeways.
- Checked: test_sub_play, 15 ways of getting in (faults waits, close). Models: near 77 thousand triangles (`tools/small_sub/cabin.py` sofa_shell; two forms that hide each other's inner side lose those triangles).

## 0.6.0-dev (27 Dec 2026, girl's model thread): an artist's hand, and fingers that move one after the other
- What you will see and why: `CHANGELOG.md` of the repository. The hand is OKgamedev's (CC BY 4.0, `assets/girl/light/CREDITS.md`).
- `core/m04_body/hand_grip.gd` closes on the palm's measured skin, finds where the thumb waits while the thing comes in and its way round it, and keeps the hand between a bar's feet (`slide`); `core/m04_body/arm_hold.gd` works it out beside the game and plays it finger by finger; `core/m04_body/hand_rig.gd` free fingers trail; `core/m04_body/body_lengths.gd` takes the hand's joints from `girl_bind.json` where the hand brought its own.
- `look/girl_light.gdshader` fold_soft, set for her hands in `adapters/godot/girl_model.gd`.
- Tools: `tools/hand_moves.gd` (every step of a way without a picture), `tools/girl_hold_film.gd` CAM=at_l (a still camera at the thing), `tools/girl_film.gd` CAM=hand_l (swims along with her hand; BONE=foot her foot).

## 0.6.0-dev (27 Dec 2026, bubbles thread): all bubbles, shape, breath, froth, rings and the jets' trail
- What you will see: her breath leaves in soft gulps by the flower grilles on her ears, a few big silver bubbles that wobble and small ones trailing after, not a thread of dots through the glass. A dive drags a white cloud down with her that breaks up and rises. Where a bubble opens at the surface it leaves a ring.
- Cause of the old look: every bubble was a clean egg, so big ones read as marbles; bubbles of 1 to 3 mm cannot be seen from the player's camera; a dive let go of ten bubbles, where real water takes down more air than can be counted.
- Shape (look/bubble.gdshader 0.2.0): one field for the skin (slow swells, ripples, a torn underside) that outline, mirror and lens all follow. Froth = air too fine to draw one by one, a third kind in the same ring of 2048 places.
- Sources (adapters/godot/bubbles.gd 0.2.0): gulp(), froth(), breath from VENT by turns left and right along her breath's own curve; a gulp drags water up with it (draft, core/m34_bubbles/bubble_motion.gd). Her kick, her surfacing and the whale's rise carry froth.
- The jets' trail, built after photos of a diver behind an electric thruster (Ifremer), where no white trail is seen at all: clear water that bends the picture behind it (look/jet_wash.gdshader 0.3.0, the same at any picture rate), loose beads with clear water between them (froth(.., clear)), single bubbles that slip out and rise, a cough of air as the fans spin up, sand of the bottom's own colour where a jet blows near it. The jets blow outward past her legs (girl_pack.gd CANT, from PR 810). The two white stripes are gone. Test J9 in tests/test_girl_jets.gd.
- Her breath, after the same photos: a big bubble first, small ones after it, and a loose column of beads that rises two metres.
- Second pass after an independent critique: outlines darker and crowns with a small sun glint, so a bubble shows over bright sand as well; the breath leaves clear of her hair; 26 bigger bubbles come out of a dive's froth; no two rings alike, and beads ride a moment where a big one opened.
- Third pass after a fresh critique: a dive goes down as a ragged plume in 4 to 6 fingers of uneven length; the jets surge and widen, start right at the nozzle and shed outward, off her legs; her breath has more silver caps and fewer crumbs. Root of the trail's "cotton balls": froth thicker than 1.2 was cut away as if it lay above the water (a mix() over 1). A bubble on its way up is never written over any more (`_free`).
- The sun's glint on a bubble gets smaller as the bubble gets nearer; seen from above over pale sand it was a white yolk in an egg (tools/bubble_lab.gd SCENE=sizes OVER=60 shows it).
- Rings (look/pop_rings.gdshaderinc): up to 8 at once, added to the slope of the waves in sea_top and sea_under.
- Checks: core/m34_bubbles/PASS.md, tests/run_bubbles.sh (breath at the ears, both sides, rings; planted fault nose). Quick stages: tools/bubble_lab.gd, tools/bubble_girl.gd.

## 0.6.0-dev (27 Dec 2026, fish maker thread): the Moorish idol
- What you will see: nothing yet; no place casts it.
- `core/m31_school/school_species.json` `moorish_idol` (a few together, ranging over the reef); assets/creatures/zanclus_cornutus_nemo r1_dec27 (new). tests/test_school.gd holds it to what the other close fish are held to.

## Living tails for the close fish: new snapper, trevally, sergeant major and moon wrasse (27 Dec, close fish thread; Gary: "Tails need to be better too. Not quite happy with some fish tails including snapper", then "All four" on the card "Put the new snapper, trevally, sergeant major and moon wrasse in the game?")
- What you will see: tails that are soft fans of many fine rays with a thin clear edge, no longer flat cards with a comb of dark grooves; they bend as they beat, the upper lobe leading and the middle trailing. A snapper with nearly white stripes between dark violet lines over deep orange, a warm yellow tail and brown and white lines on its belly. A trevally whose tail runs from silver along its front edges into blue, with black specks of many sizes and a clear side fin.
- Packs: lutjanus_kasmira_nemo r20_dec27 (kit snap71), caranx_melampygus_nemo r19_dec27 (trev71), abudefduf_vaigiensis_nemo r9_dec27 (serg60), thalassoma_lunare_nemo r8_dec27 (wr38); they supersede r19, r18, r8 and r7 of the same day. The clownfish keeps r15.
- HOW: `creature_maker/fins.py` tail_open, tail_lines, tail_strands, TAIL_HEM (automatic for every tail and the soft part of back and belly fins), record words `split`, `lead ... to`, `flecks ... vary`; no ridge mesh on a tail's sheet (`cage/near_fins.py` TAIL_RODS, fish maker thread). Motion: `creature_school.gdshader` tail_wave; a ray keeps its length and turns by at most TAIL_BEND (`tests/test_tail_ray.gd`; in a hard start the lobes had rolled over).
- Skin that goes in under a gill cover stays under it (`cage/near.py` _under): it stood out as a grey slot in the snapper's cheek.
- A belly fin's foot of flesh is its fin's colour by its upper edge (`cage/near_fins.py` FOOT_GOES): a sergeant major's belly fins stood on a white stump. A gill cover keeps its place when the skin behind it is drawn in (`cage/near.py` _drawn tells the two sides apart by the way along the skin): half the cover had been pulled in under itself, and the body's skin came out through its lower edge.
- `SunMap.held_time` and AO_CLOSE_SUN hold the garden's gaps of sun still, so that two pictures can be compared.

## 0.6.0-dev (27 Dec 2026, speed thread): close fish take less memory
- What you will see: nothing. A close fish's relief, gloss and shade pictures are packed for the graphics card (Kept.packed, BC7), about 60 MB less for each kind of fish, 300 MB in the calm garden; its colours stay as they are. Squirrelfish at arm's length, before and after: .06 % of the dots differ by more than 2 of 255, none by more than 31.
- Nobody waits for it: a worker packs them one by one while she plays, the next start takes the packed ones. Only in the game and only on a real graphics card (the cloud unpacks each dot by hand and gets much slower). AO_PACK=0 = as before, 1 = packed at once anywhere.
- Checks: tests/test_kept.gd KP1 to KP3. Not timed on the Mac.

## 0.6.0-dev (27 Dec 2026, ships thread): the observer, a new small ship
- What you will see and why: the project's CHANGELOG.md. New here: `core/m09_vessel/ship_body.gd`, `core/m09_vessel/round_hull.gd`, `look/ship_ball.gdshader`, `look/ship_ball_within.gdshader`, `tests/test_ship_body.gd`; `core/m03_camera/nocut_camera.gd` climb_follow; `adapters/godot/world_root.gd` lamp_eye.

## 0.6.0-dev (27 Dec 2026, companions thread): Atlas docks in two seconds
- What you will see (Gary: "Docking should feel more responsive and snappier too for gameplay"; from the moment he is on the ship "About 2 max 3 ok"; on a first version of 0.9 s "That might be too fast?"): called, he comes straight in and brakes late, down 1.9 s after the call beside the ship, 2.6 s from 10 m away. The arms close at once, he is held .4 s after he touched, then his wings fold while he is lifted and turned: ready after 1.9 s, whichever way he has to turn. Sent away, the arms open where he hangs and he is off in .8 s. It took about ten seconds before.
- How: each step no longer waits for the one before (core/m39_companion/atlas_dock.gd); his flight to a lid has its own jets and brakes (companion_flight.gd, CALL_*). Weight stays: he lands at .4 m/s, the rails give 14 mm, arms and ring run past a little.
- A hull that rolls and dives right over: what stands near the ring's own axis gives it no heading, so it holds instead of whipping round.
- Checked: L2, L13, L19 to L22 in test_atlas_perch (fault slow), hubs and flanks within 2.5 mm, nothing touches but the pin over a whole landing (tools/atlas_dock/clear.py).

## 0.6.0-dev (27 Dec 2026, companions thread): a real dock for Atlas
- What you will see (Gary: "surface should not be just flat. Need a proper functional docking mechanism for atlas body"; "attached like a gimbal system that allows almost for 360 motion"): when he is called two arms swing up out of the lid and a toothed ring turns to meet him. He sets down on two sprung rails, they give; the arms close on his flanks one just after the other, a pin locks, his wings fold, and the arms lift him clear. Then the ring turns him all the way round and the arms' hubs tilt him, 60 degrees down to 30 up. To let him go it all runs backwards.
- Weight: every motor starts late, the part it moves comes after it, runs past a little and settles (core/m38_mechanism/drive.gd, the glass ball's gyroscope uses the same). While the ship leans he keeps his eye on what he looks at.
- Order of steps: core/m39_companion/atlas_dock.gd; where he is: atlas_perch.gd; model in three weights (13,260, 5,438 and 1,090 triangles) and the sockets in his flanks: tools/atlas_dock; drawn by adapters/godot/atlas_dock_rig.gd. The ship hangs that on its hull (ships thread).
- Checked: L4 and L13 to L18 in test_atlas_perch (faults hasty, slack, deaf), test_drive; over a whole landing no part of him touches the dock but the pin (tools/atlas_dock/clear.py).

## 0.6.0-dev (27 Dec 2026, companions thread): Atlas can pass her call on to the ship
- Nothing to see yet: when the ships thread's call of the ship is in, he turns to where the ship is, wings up, and winks twice at it, slowly; the ship wakes at the second wink (atlas.pass_on(point), 1.4 s).
- A ship that comes to her by itself at 4 m/s: he makes room for it and stays with her (P5 in test_companion_flight). Test M9 in test_atlas_mind (fault mute).

## 0.6.0-dev (27 Dec 2026, speed thread): a place's drawing programs are built once again
- What you will see: nothing in the picture (the garden at her start: the same to the pixel). Loading asks for half the programs, and none is built anew behind the first moments of play.
- Cause: since PR 797 a place draws a few small pictures while it loads (FirstPicture.rest), but the level's own settings (shader_numbers.gdshaderinc) were put in only afterwards. All that reads them was built with the lagoon's numbers, then again with the garden's: 3,972 program parts, now 2,028; 24 GB in the cloud, now 17.
- Mend: BlockoutLevel.build gives the level's light and ground to WorldRoot.take_level before the place's first thing is there; FirstPicture.rest writes what is due first. `tests/test_place_numbers.gd` (nightly) fails if a number changes after that.
- tools/perf_runner/mac_session.sh: step garden_bare (without loose suit, backpack and shade-seeking fish); garden_old also takes back the mirror's cut.

## 0.6.0-dev (27 Dec 2026, giant trees thread): the two leaning trees grow anew
- What you will see: `CHANGELOG.md` of the repository. assets/world/giants_r3 supersedes assets/world/coral_trees/sisters (kept in the store). Way back: sandboxes/coral_trees/README.md.
- tools/reef/kit/giants: sisters.py; settle.py climbers() with "berth" (how far young strands keep apart), "forks", "heads"; finish.py two palettes for one giant (KIN), clean edges between young strands and old wood; check.py measures ways a giant names itself.
- look/giant_coral.gdshaderinc: velvet_max.
- tools/blockout/giant_in_place.py: --beside keeps the neighbour's small corals; no coral on a strand thinner than itself.

## 0.6.0-dev (27 Dec 2026, garden picture thread): corals keep their own skin when a place loads from what was kept
- What you will see: sea fans glow in their own colour again, soft corals shine, shadows of thin corals are thin. From the second start after the shorter loading (PR 804) all of that was gone: the rose fans at her start had turned to wine.
- Cause: a mesh read back from a kept file has that file for its path ("user://kept/ab12.res::ArrayMesh_x"). The reef knows a coral's skin, shade and sway by its mesh's path, or by its name where it has none, so it found no kind for any of them.
- Mend: `adapters/godot/kept.gd` hands a kept answer out as it was made, without a path. `tests/test_kept.gd` KT4 asks for path and name.

## 0.6.0-dev (27 Dec 2026, speed thread): the sea's mirror is given only the corals it shows
- What you will see: nothing. The mirror overhead was given every coral round her, though from 8 m down, looking level, it shows only what lies about 20 m off: where she arrives in the calm garden 540,000 of its 717,000 triangles, in every second picture.
- Now each coral whose box lies outside the mirror's own picture, or past its far end (40 m), is left out of its batch (ReefCell._no_glass). Thousand coral triangles there: ledge 564 to 127, arrival 484 to 320, start 621 to 209, through the glass beside the domes 891 to 7. AO_REEF_GLASS_TIGHT=0 = as before.
- Check: tests/test_reef_aside.gd AS3 (the mirror's own wider picture now, also after a turn: the same to the pixel) and AS5. Not timed on the Mac: by run six's price about .3 ms in the mean, twice that in the pictures that draw it.

## 0.6.0-dev (27 Dec 2026, speed thread): places load in a third of the time, from their second start on
- What you will see: a shorter wait, nothing else. Calm garden in the cloud, until it is built: 81 s before; 26 s now, 75 s at the first start after a change. A Mac is faster at all of it, not timed there yet.
- Cause: two thirds of the wait was work done anew at each start on files that never change: pictures of 4096 shrunk and packed (2 s each), stones simplified for shadows and maps, fish bodies put together point by point. And each fish file waited a second for programs of materials it never wears.
- Mend: adapters/godot/kept.gd keeps such answers on disk (user://kept, about 740 MB for the garden), made anew when a file or a script they came from is another. Used by dress_cell.gd (maps), world_textures.gd, scene_place.gd (stones, corals, their copies), fish/creature_school_mesh.gd. The sand's pictures lie on the card once, not twice. AO_KEPT=0 = always made.
- Same answers: tests/test_kept.gd (nightly "kept"); all 36 values of the sand alike; 11 fish against the old way, 760,000 points, at most .0000002 of a body length off.

## 0.6.0-dev (27 Dec 2026, garden level thread): The calm garden's time check asks for a comparison instead of failing on a slow machine
- Nothing to see. G10 (tests/calm_garden_check.py) is an aim of .60 ms and fails from .90; between them it says OVER .60, and whoever adds something times main beside it.
- Why: one and the same game read .53, .60 and .66 ms within three hours on one cloud machine, without a change in the garden. The squirrelfish cost about .05.

## 0.6.0-dev (27 Dec 2026, rock thread): Rocks that lead her count with the real water; sand thins out over their feet
- Nothing in the game yet: tools and one shader, used in a test copy of the calm garden's way out.
- `isle_build.py` counts no goal farther off than 42 m: beyond that the game's water hides a rock. The plan drawn with it: first rock, fork of two rocks, arch half seen past the fork, lost for 6 m, then open in front of her; the high way looks down on it.
- Mesh blend: sand on rock is a thinning veil on slopes and stops in a clean line at walls (look/rock_surface.gdshader `dust`); the old broken band looked torn.
- Fresh breaks have the sand's own colour, a little darker, instead of the overgrown rock's palest one (which came out dark in shade); old rubble is a third as bare.
- New `crest_grow.py`: one buried rock grown for the feet of corals that already stand on bare sand. `level_stills.gd`: a look can name the places it is for.

## 0.6.0-dev (26 Dec 2026, animal thread): five squirrelfish in the calm garden, and fish that stand in the shade
- Told in the project's CHANGELOG.md. New: `core/m35_lives/shade.gd`, `digger.gd`, `blockout/blockout_dwell.gd` (record key "dwell"), `tools/blockout/shade_place.gd`, `digger_place.gd`; checks `tests/run_grey_dwell.sh`, `tests/test_fish_shade.gd`.

## 0.6.0-dev (27 Dec 2026, speed thread): the calm garden no longer breaks off as its first picture is drawn (Mac)
- What you will see: nothing new. On a Mac the garden loaded and then the game was gone, each time; it loads now in a few goes, which takes a moment longer.
- Cause: a counting mistake in Godot 4.7's Mac renderer (drivers/metal, _copy_queue_copy_to_buffer). New hand-over lists wait in a buffer of 64 KB; the free room is asked before the place is rounded up to 16 bytes, so filled to its last byte it reads as endless and the next list goes past the end. Only long runs of lists of 8 bytes do that for certain, one for each batch of corals, and the garden's first picture had 4,344 of them (265 KB in all).
- Mend (adapters/godot/first_picture.gd): FirstPicture.rest() ends a picture of a few pixels now and then while a place loads (scene_place.gd, reef_cell.gd make_draws, game_root.gd, kit_play.gd), which empties the buffer. The first pick of corals is taken then too. Fullest picture 31 of 64 KB. AO_FIRST_PICTURE=0 = as before.
- Check: tools/perf_runner/handover_count/run.sh counts in the cloud what each picture hands over, as the Mac does it, and says where a Mac would die. In the nightly. The crash was found by reading the Mac's crash reports against the engine's machine code, then replayed with it. Not started on a Mac yet when this was written.

## 0.6.0-dev (27 Dec 2026, speed thread): the shade under a dome coral touches its foot
- What you will see: no pale rim any more between a thick round coral (domes, brains, cushions, leathers) and its own shadow, in the garden and in the lagoon.
- Cause: every coral threw its shadow from its far side alone, so that it would not shade itself; a thick one's far side is its foot, which stands in the rock.
- Mend: thick ones throw it from both sides, the lit one drawn in by 3 cm (look/reef_cast_solid.gdshader, ReefCell.solid). AO_REEF_SOLID_CAST=0 = as before. Check RC5 in tests/test_reef_cast.gd.
## 0.6.0-dev (27 Dec 2026, giant trees thread): the Grandmother spreads wider
- What you will see (Gary: "grandma tree canopy and roots can spread wider. perhaps trunk a little higher too"): her crown reaches about 18 m from her middle (15 before), her roots 12 m (7 before), her trunk is 1.8 m higher. By night the sand on her roots stays dark and the glow on her wood has no square patches.
- assets/world/giants_r2 supersedes giants_r1 (kept in the store). Way back: sandboxes/coral_trees/README.md.
- tools/reef/kit/giants: great roots are ropes of strands that leave one by one (grow.py root(far=True)); first growing of the Sisters (sisters.py), not in the game.
- sandboxes/grey_bloom: "fish_see" 13.5, the soldierfish feed nearer home; all are back when she rushes in.
- Tests: run_coral_trees 11, run_grey_giants 6, run_grey_bloom 17, all pass. Not timed on the Mac.

## 0.6.0-dev (27 Dec 2026, fish maker thread): the Picasso triggerfish's new coat
- What you will see: a warm cheek that melts into a tan snout, thin blue lines on lime, soft full black, whole white stripes, clear fins with fine rays.
- assets/creatures/rhinecanthus_aculeatus_nemo r2_dec27 supersedes r1_dec26. Place and behaviour unchanged.
## 0.6.0-dev (27 Dec 2026, speed thread): the garden runs on a Mac again
- What you will see: nothing new in the cloud's pictures. On the Mac the calm garden broke off within a minute of its start with the game of 26 and 27 Dec; this was one of two causes.
- Cause: the corals' surface program (look/seabed_surface.gdshader) handed over 32 values from corner to pixel, 16 of them Godot's own. The cloud's renderer allows 32, an Apple chip 31, so every cloud test was green. Three single values now travel as one: 30.
- Check: tests/test_shader_slots.gd (in the nightly) compiles every lit program with one value more, which is the Mac's own limit; of 61 this was the only one over.
- Second cause, on the Mac alone: Godot 4.7's headless import crashes when a compute shader (.glsl) has changed, and leaves all models and pictures after it out. tools/perf_runner/godot_open.sh ao_import goes on until it ends well; the speed session says "NOT every step worked" where it said "Finished".
## 0.6.0-dev (27 Dec 2026, companions thread): Atlas thinks three times faster close to thick coral
- Nothing to see: he keeps the same distances. Where she rests deep among the corals by the grazers' stone his thinking cost up to .65 ms a tick in the cloud, seven times as much as in open water.
- Cause: pinned between corals he can't reach his place beside her, so he asked for rock 1.3 m round himself in every tick, and up to six more times for a way out. Such a question costs by the coral its ball touches.
- Repair (core/m39_companion/companion_flight.gd): the rock that was nearest a moment ago is still there, so a ball that just holds it finds the nearest one now; a place asked for a centimetre away is not asked again.
- Measured (tools/atlas_cost.gd, 54 places there): worst .65 to .22 ms, mean .21 to .11. Test P7 in test_companion_flight (fault forgets).
- His body is made while the garden loads. It was made in his first tick, a stop of about a fifth of a second as she starts (found by the speed thread; adapters/godot/atlas_plug.gd).

## 0.6.0-dev (27 Dec 2026, companions thread): Atlas tucks his wings in on the ship
- What you will see (Gary: "Atlas wings should be tucked in when docked"): he lands with his wings raised, and about a second after he sits they fold down along his flanks like a resting bird's. Before he leaves they come up first. While he sits only his eye and eyelids speak.
- Room he needs, from the middle of the dish: 30.5 cm to each side, 37 cm behind (that is also his circle when he turns), 15 cm up; the wings end 7.8 cm above his belly.
- Checked with the fine body over the whole way there and back, on a standing, a cruising and a diving ship: no part touches another (tools/atlas/lop_tuck.py). Tests: L12 in test_atlas_perch (fault loose), the tucked pose in test_atlas_rig (fault tuck).

## 0.6.0-dev (27 Dec 2026, speed thread): Atlas's shadow for nearly nothing; what the seventh Mac session asks
- What you will see: Atlas's shadow on the sand is clearer and as soft as the girl's and the ship's (it was a paler smear). He looks the same.
- Cause: he was never told to the maps as a thing that moves. So his finest body, 92,000 triangles, was drawn again into the sun's shadow map (136,000 a frame beside the ship), and the maps of the sea floor and of the rock's shade could catch him standing.
- Repair: adapters/godot/atlas.gd: his lightest body, seen by the movers' shade map and the mirror alone, throws his shadow; the finer ones are for eyes. AO_ATLAS_MOVER=0 = his drawn body throws it into the movers' map.
- tools/perf_runner: garden_now, garden_fast, garden_parts, garden_old, garden_net, garden_card, garden_next, garden_sway, swim_lagoon; place_time.gd 0.4.0 takes out what lives in the garden one by one, says what each thinks a tick, and looks through her glass.
- Checked: counts beside the ship 136,000 to 0 shadow triangles; his close picture before and after; test_atlas_rig, test_atlas_mind, test_companion_flight pass. Not timed on the Mac.

## 0.6.0-dev (27 Dec 2026, speed thread): only the sand in view, and no sea spray for an eye under water
- What you will see: nothing different. Beside the garden's domes .1 million triangles a frame less from the sand, .37 through the glass at full zoom, and .11 less everywhere under water from the spray. Not timed on the Mac.
- Cause: the garden's near sand is one mesh of 381,000 triangles, given whole wherever she looks; the spray's sprites were folded away by their shader only after all their corners had been worked through.
- Repair: adapters/godot/sand_tiles.gd cuts the sand into 72 pieces with as many triangles each, for the eye alone (the mirror, the maps and a far eye keep the whole mesh with its far levels; AO_SAND_TILES=0 = the whole one for all); adapters/godot/sea_spray.gd hides the spray once the eye is deeper than any trough.
- Checked (tests/test_sand_tiles.gd, new): shape, normals and coordinates of the sand from 16 eyes, in its box and up to 2.5 m over it: at most one level of 255 apart; the fault is caught.

## 0.6.0-dev (26 Dec 2026, speed thread): the glass she films through no longer draws what lies beside the picture
- What you will see: nothing different. Filming at full zoom beside the domes' tiered coral, where people stop for the squirrelfish, takes 5.9 million triangles a frame instead of 7.8 (mark: 6), at half zoom 5.5 instead of 6.1, without the glass .2 less. Not timed on the Mac.
- Cause: through the glass the picture narrows to 32 degrees and the corals in it are drawn finer, as they should. But the eye was still given every coral within 12 degrees round the picture, judged by a ball far larger than the coral, and all of them threw their shadow, also where nobody looks.
- Repair (world_dress/reef_cell.gd `_set_aside`): the eye's own batches get the corals whose box can show, with a margin that narrows with the lens (she turns slower by as much); the sun's get those whose shadow can fall into the picture or into what the water mirrors. The mirror keeps every coral. AO_REEF_EYE_TIGHT=0 = as before.
- Checked (tests/test_reef_aside.gd, new): 138 pictures from 14 places in the garden, straight on, turned as far as she may before the next pick, and in the mirror: not one pixel differs; the fault is caught. The job takes about 1.3 ms more on a helper thread, in the cloud.
- Still over the mark at full zoom: 6.7 at the ledge and at the domes seen from her way, 6.1 at the arrival. Next: the whole sand floor (381,000 triangles) is drawn wherever she looks, and the sea's spray while she is under water.

## 0.6.0-dev (26 Dec 2026, speed thread): wide thin corals throw a clean shadow close by (two garden threads)
- What you will see: under the green leaf corals on the way out the shadow on the sand has the leaf's own wavy rim instead of steps of about 5 cm; under the pink tiered coral at the domes the spots of sun that fall through its blades are smaller and no longer torn.
- Cause: every coral close by threw the shadow of its level 2, which keeps 1,100 of a plate's 24,000 triangles. In a bush that is hidden; a plate throws its outline alone. The tiered coral has real gaps between its blades, and the coarse copy tore them wider.
- Repair (world_dress/reef_cell.gd `wide`): plates, tables, shelves and tiers drawn at their full shape throw level 1, drawn in by .1 % of their reach instead of .5. AO_REEF_WIDE_CAST=0 = as before.
- Measured (tests/test_reef_cast.gd, new RC4): shade missing beside the coral's own shadow, worst tiered coral 11.7 to 5.7 % of the pixels, worst plate 3.9 to .5; no false dark. Price: .15 of 9.27 million triangles in the picture close to the domes' tiered coral, .08 of 3.05 on the way out; nothing where these corals are drawn at a coarser level (from about 5 to 6 m on). Not timed on the Mac. The spots of sun that stay under the tiered coral are its real gaps.

## 0.6.0-dev (26 Dec 2026, companions thread): Atlas's new body: eyelids, wings that speak, finer joints
- What you will see where Atlas is turned on (record "companion": "atlas", or AO_ATLAS=1; no place has him by default yet): the body Gary saw on 26 Dec ("Looks great"): eyelids on hinges, wings with a second joint, ball shoulders with angle marks, a painted skin with his name.
- He shows what he feels by himself: wide awake and wings up at a find, a smile when he shows her what he learnt, a blink now and then. The rig has six moods: at ease, curious, happy, sad, alarmed, sleepy.
- `atlas.mind.sees`: the point in the world he looks at, or null. He is the ship's eyes (Gary: "Atlas is its eyes if you read thalassa").
- Three weights: 92,559 / 14,553 / 5,444 triangles (before 26,570 / 8,126 / 3,497). Not timed on the Mac yet.
- Files: assets/atlas/v6/ (glb and skin pictures); the older body stays in assets/atlas/.
- LEARNT: a picture whose fourth channel falls below 20 is painted over by Godot's import, so the skin's openness stays at 21 or more.

## 0.6.0-dev (26 Dec 2026, garden picture thread): the quiet stretch before half way in, without copies
- What you will see: between the pink table coral and the reef half way in, three stones that differ: a red fan over golden shelves, a tall gold tower beside a pink plate with a teal leaf coral at its foot, an open lilac antler on the violet stone. The row of nine equal salmon balls on the sand is gone; the sand between stays open.
- Copies in what she sees there: up to 49 % before, under 10 now (new tool `tools/blockout/copies_seen.py`: counts them every 3 m along her way, so the next reef is chosen by number). 2,206 corals in the garden (2,228), 14.0 % with their double within a metre (16.9).
- Two blind judges, order swapped, took it in both views (12.5 v 10.5 and 13 v 10 of 20). Mended after it by their shared wishes: no pillars that echo the tan ones, no third fan on a third stone, nothing loose on the sand, the tower on the stone instead of beside it.
- Plan: tools/blockout/garden_steps/quiet_stretch.json, after lilac_hill_mend.json. The teal antler half way in wears its rough make (v256) at its own paint.
- LEARNT: the same tall form in two colours still reads as a copy; a small coral alone on the sand beside a stone reads as dropped, close against the stone and part sunk it reads as grown.

## 0.6.0-dev (26 Dec 2026, speed thread): no more dark slits on the corals (Gary, on a pink thicket: "Seeing a lot of artifacts? Shadow")
- What you will see: large branching corals in the sun are clean and round; the ragged dark patches and slits along their arms are gone. Their shadows on the rock stay, a few millimetres slimmer.
- Cause: since 22 Dec a coral's sun shadow is thrown by a coarser level of it. That level's flat faces stand out of the drawn arm, by a share of the coral's size: on corals scaled two to three times more than 1 cm, and the shadow map saw it.
- Repair: the light copies wear a material of their own (look/reef_cast.gdshader): only their far side throws, which lies behind the lit skin whatever the faces do, drawn in by .5 % of the coral's reach. The same triangles as before, and no pixel program in the shadow maps. AO_REEF_FAR_SIDE=0 = as before.
- Measured on 94 of the garden's corals at the largest size they stand there, against each coral throwing its own shadow (tests/test_reef_cast.gd): falsely shaded skin 1.19 to .01 % close by, 4.46 to .08 % at middle distance; the worst coral 10.8 to .13 % close by.
- Stones and the lagoon's big corals (ShadowCopy) measured the same way, 42 pieces: about .1 %, left as they are: their copies have been drawn in from the start.
- LEARNT: judge a copy at the size it stands in the level. At its own size the worst coral looked nearly clean.

## 0.6.0-dev (26 Dec 2026, fish maker thread): the new convict surgeonfish, and three new fish to cast
- What you will see: the grazing surgeonfish of the lagoon and the calm garden wear their new, sharper coat, near and far. Pack r2_dec26, replaces r1.
- `core/m31_school/school_species.json`: `squirrelfish` (small group near shade and overhangs), `hawkfish` (alone, hovers low among corals; it cannot sit on them yet), `triggerfish` (alone, wider home). No place casts them yet.
- `tests/test_school.gd` measures all three with the others.

## 0.6.0-dev (26 Dec 2026, garden picture thread): half way in and the lilac hill on her way out without copies
- What you will see: on her way out a hill with a peak off its middle, two lower steps beside it and dark rock between its groups, where one lilac bush stood more than a hundred times; half way in an open teal antler against the water; at the ledge the elkhorn coral with rough, uneven palms and low neighbours at its foot.
- Two blind judges, order swapped, took the new in both places (lilac hill 13 v 8.5 of 20, half way in 14 v 12.5); the peak off the middle, no loose pieces at the foot and a deeper teal are their wishes, done after it. Corals with their double within a metre in the whole garden: 34 % this morning, 18.7 before this step, 16.9 now. 2,228 corals (2,260 before).
- Plans, run in this order after start_apart.json: tools/blockout/garden_steps/mid_apart.json, elkhorn_neighbours.json, lilac_hill_apart.json, teal_high_point.json, lilac_hill_mend.json.
- In the repo, in no scene yet: giant clams, feather stars, mushroom corals, sea whips, the broad teal bush. LEARNT: small bright animals lying on top read as ornaments, a single ball or disc on the sand as placed; a new coral's coarse levels must be looked at from 5 and 10 m before many are set.

## 0.6.0-dev (26 Dec 2026, garden picture thread): the ledge and her first view without copies
- What you will see: on the golden hill a tall gold tower over pale shelves, clear groups with golden rock between them, and one broad elkhorn coral on its shoulder over the drop; the rose hill in several shapes with dark rests; from where she wakes the golden hill rises and falls where it was one even carpet.
- Corals with their double within a metre: about half before, 3 % at the ledge, 1 % in her first view. 2,260 corals in the garden (2,307 before this step).
- Two blind judges, order swapped, took the new in both views; their shared wishes (elkhorn on the shoulder, a clean outline there) are in.
- Plans, run in this order after way_groups.json: tools/blockout/garden_steps/ledge_apart.json, start_apart.json. `garden_step.py` 0.5.1: "soft" for a new coral she may swim through; "hidden" takes corals out as the very last step; "tidy" drops files no coral uses any more, so the game does not load them.
- New in the garden: the elkhorn coral (big corals thread, kf_elkhorn_a_v251), rose thickets dyed gold (v249).
- LEARNT: young forms scaled up three times become pale stubs, so a pool of small corals must not hold them.

## 0.6.0-dev (26 Dec 2026, garden picture thread): her way into the garden, no longer bare
- What you will see from behind her: small groups of clearly different corals at the first hill's foot, on its face and at its end, with open sand between them; far ahead on the sand a great pink table coral in its own pool of sun, as a goal to swim to; a teal antler against open water on the hill's shoulder. The teal top of the hill has five kinds of coral, before two.
- Two blind judges, order swapped, took the new way in on all four questions (less copied, grouping, verticality, white space) in both views; their shared wishes (goal clear of the bush behind it, larger and in the sun; one violet dome instead of two; single pieces off the wall) are in.
- On that stretch no coral has its double within a metre. 2,307 corals in the garden (2,330 is the limit).
- Plan: tools/blockout/garden_steps/way_groups.json, run on the scene after domes_apart.json. Dyed for it: a table coral in soft rose, teal staghorns, thickets, fingers and one teal antler (v249, `dye.py` 0.3.1).
- LEARNT: she swims the garden at her own height, from behind her: a goal must stand clear of what is behind it in that picture, and pale, for red is brown from 12 m on.

## 0.6.0-dev (26 Dec 2026, speed thread): the calm garden a tenth lighter, its slowest frame a third
Million triangles at the pink ledge, no mirror: 5.84 to 5.50 (6.04 this morning); the slowest frame, when the maps from above are drawn again, 9.4 to 6.5. Same picture. Not timed on the Mac.
- Stirred light (blockout/blockout_stir.gd): all 2,400 flash slots, 288,000 triangles, went through every picture of a place with it (eye, mirror, maps), at noon too. Now only the slots with a living flash. tests/test_stirred_light.gd, in run_all with a planted fault. Its clock starts again in stillness: the slots keep the moment in half precision, so flashes came half a second off after a quarter of an hour.
- Stones' sun shadows (world_dress/shadow_copy.gd): the engine's coarser levels also keep the normals right, so the garden's big stones, 4 to 27 m long, cast 18,000 to 60,000 triangles. By the shape alone a third fewer at the same true error, measured against the drawn stones on white ground at four views and two suns (1.6 % of the pixels off by a fifth, before and now). Levels far off likewise. AO_ROCK_SHADOW_SHAPE=0 = as before. Test SC8.
- Maps from above (SeaFloorMap, RockShade): stones, corals and soft corals have light copies for them, true to a quarter of a texel (AO_MAP_COPIES=0 = as before). The looks close over the ground had drawn the soft corals' finest arms. And a map is never drawn in a frame that also draws the sea's mirror, except after a jump.
- Hidden corals: a new look after .35 m of her way, not .2.

## 0.6.0-dev (26 Dec 2026, garden picture thread): the garden's hill with the domes without copies side by side (Gary: "Yes, use it and go on")
- What you will see: the hill keeps its groups, places and colours, but no coral has its double beside it any more; bare dark rock rests between the groups; one tall fan is its high point, with an open antler and a leaning tower against the water.
- Counted on the hill: 45 of 100 corals had the same mesh within a metre, now 3 (254 corals, now 211). Two blind judges, order swapped, took the new hill in both views on all four questions (less copied, grouping, verticality, white space).
- No more to draw than before: 2,285 corals (2,330), at the domes 5.5 million triangles (5.9).
- `tools/blockout/garden_step.py` 0.5.0: "apart" (another real shape of the same colour for every small coral, small groups with a leader, rest between them, open forms stand up toward the light) and "group" (one large, some middle, some small, by hand of the plan). Plan: garden_steps/domes_apart.json, run on the scene of PR 714.
- New `tools/blockout/garden_look.py` 0.1.0: any view of a garden in ten seconds without the game, to try an arrangement before it is drawn; `--who` tells which corals stand at a place of a picture.
- `tools/reef/kit/dye.py` 0.3.1 takes the bodies seen from close by along. Six staghorns in bluebell and orchid (v249), dyed from the gold and rose ones.
- LEARNT: half of all copies came from kinds with three shapes standing four to a metre: let every form of a colour stand in for another, and count again.

## 0.6.0-dev (26 Dec 2026, hero corals thread): four tall corals of clearly different build, against the copied look
- `kf_thicket_<g|h|i|j>_<lilac|bluebell>_v249`: an open antler (1.3 m), a leaning tower with two heads (1.4 m), level shelves on a stem (.9 m high, 1.4 m wide), an old crown half broken off with its fallen arm (1.1 m). tools/reef/kit/hero_upright.py 0.1.0. First place: the calm garden's hill with the domes (entry above). Three round lilac thickets of one build stood 345 times in the garden.
- The same four in violet and gold: `_v250` (pack kf_upright_v250.tar).
- 12,000, 6,000 and 2,000 triangles, then 354 to 848 and 126 to 435 (a thicket: 540 and 243). Pictures: plans/calm_garden_level/corals_dec26/upright_*.
- Placing: .8 to 1.2 times their size; standing up, at most about 15 degrees off, never square to a slope as a round thicket; the worn one on nearly level rock.

## 0.6.0-dev (26 Dec 2026, hero corals thread): soft polyps instead of grey spikes
- What you will see: close to a branching coral its polyps are small soft cups in the coral's own colour, some open, some closed, closer together toward the tips. Before, they stood on it as even grey pegs. Now and before: plans/calm_garden_level/corals_dec26/polyps_new_above_old_below.jpg
- world_dress/polyp_field.gd 0.2.0. Causes: the body was a square peg with a pointed end; it wore the file's raw paint while the arm under it has its deeper living colour; all were alike and evenly sown. 12 triangles each as before, about 25,000 at once in the fullest place (30,000 before).
- They could come many seconds late after a start: their job was a low-priority one and waited behind the place's building. Now it goes first. A pick takes 68 ms on the worker (36 before, cloud machine), nothing on the main thread.
- Supersedes: polyps 0.1.0. AO_POLYPS=0 is still none at all.
## 0.6.0-dev (26 Dec 2026, speed thread): corals behind stones are left out in the calm garden
- The eye was given every coral in its view, also those a stone hides: a tenth of the coral triangles at the pink ledge, a third at her start. world_dress/reef_cell.gd now looks on a worker thread from the eye to a box round each coral, against the stones (adapters/godot/scene_place.gd hands over a light copy of them that lies inside the drawn ones). Hidden = not given to the eye; its sun shadow, the mirror and the maps keep it. While she swims only the costly corals are asked, once she is still all of them. AO_REEF_BEHIND=0 = as before.
- Million triangles, all passes, without the mirror: her start 2.92 to 2.66, pink ledge 6.04 to 5.84. Same picture: tests/test_reef_behind.gd (nightly, with a planted fault), 19 places without one pixel changed; with the eye .7 m on from where the job looked, at most 2 of 578,000 pixels in 133 pictures. Loading takes about a second longer on the cloud machine. Not timed on the Mac: place_time.gd asks "behind_stones" there.

## 0.6.0-dev (26 Dec 2026, speed thread): the garden's speed run counts from the same spot and asks two more questions
- tools/perf_runner/place_time.gd 0.3.0: she is held at each view (her drift moved the pink ledge by .1 million triangles between runs), and the corals' pick is taken again standing still: after a jump it kept the slack of a very fast eye, up to .6 million triangles too many (ReefCell._process).
- "suit_room": what her suit's say in her pose (core/m04_body/suit_room.gd) takes, a call on the processor and the frame with and without. "redraw": the single slow frame when the maps of the sea floor and the rock's shade are drawn again, each frame's time and triangles. Both in the Quality run of the calm garden.
- views_calm_garden.json: her real start as a fifth view, "brief" = speed only, no questions. Triangles are counted in one frame; every second frame draws the sea's mirror too (+.6 to .9 million).

## 0.6.0-dev (25 Dec 2026, caves and coral trees thread): the deep places look in play as in their pictures
- Root: tools/blockout/place_keyframe.gd lit every key picture as for an eye 3.4 m down (a fixed -1 m), so the deep water's blue near the eye never showed in a judged picture, but lay whole over the Canyons, the First Cave and the Coral Trees in play. The tool now takes the eye's own height (found by the calm garden's thread, PR 703, same lines).
- "tint_from" (a level's "water", from PR 703, same lines): how many metres deeper than over the lagoon that blue begins. Canyons with the First Cave 16, Coral Trees 17; every other place 0, as before.
- Two blind judges, both orders, now against play before: Canyons 7.9 / 6.9, forest gate 7.1 / 6.5, First Cave 6.55 / 6.1. In the cave a thinner veil with stronger beams was tried and lost.

## 0.6.0-dev (25 Dec 2026, caves and coral trees thread): the sun breaks through at the forest gate
- world_dress/light/coral_trees.json "sun" has five "places" where the waves let more sun through: three on the gate's right limb, two in the clearing behind it. They draw rays through the water, light on the limb and glints on the far sand. Two blind judges, both orders: 7.2, before 6.75, the Blender picture 8.4. A stronger set (7.3) was dropped: from behind the arch it burnt the clearing's sand white. Always look from the other side of a pool of sun.
- Tried and left out, all judged worse than before: the sun turned 30, 60, 68, 82 degrees, dunes at the gate, calmer or rougher bark, clearer water, the girl nearer with a ring of batfish.
- tools/blockout/place_keyframe.gd `--live S`: the game stays open S seconds after its last try and takes more from OUT/next.json, so a new light costs about two minutes and not eight. world_dress/keyframes/forest_gate.json names its "clock" (20 s).

## 0.6.0-dev (25 Dec 2026, girl's hair and neck thread): the girl from behind: new hair that moves, new neck, jacket, smaller pack
- Gary: "Still does not look in game, especially looking at the back of the head, in which we will do most of the time. Physics not present in hair also. Neck also needs work." Her hair is built new, from behind first: 71 closed locks (31,000 points near, two lighter sizes far) combed from a whorl on her crown to the base of her neck, instead of 2,720 strips over a closed bowl.
- adapters/godot/girl_hair.gd: every lock has four joints that move in the water: they stay behind on a turn, stream back in a swim, drift when she hangs still and glide back into shape; never through head, ear cups, neck, collar, shoulders or pack. 0.5 to 0.7 ms a tick on the cloud machine. tests/test_girl_hair.gd (H1 to H6, with a planted fault) is in run_all.
- Body: a slim neck with a nape and joints of its own (girl_bind.json "neck", read by body_lengths.gd), a folded collar that stands off it, a pack of 240 x 250 x 95 mm instead of 319 x 332 x 175, a jacket with a knitted band instead of the open skirt (its twelve hinges are gone), brows and lashes as strokes instead of dots.
- look/girl_light.gdshader has the film look's law of light for cloth and skin, look/girl_hair.gdshader replaces girl_light_hair.gdshader. Measured from behind: hair lightness 31, hue 50 (film model 33 and 51, before 27 and 38).
- See her: tools/girl_player_view.gd (the game's own water through the player's camera), tools/girl_hair_lab.gd (plain light, 20 seconds). Builders: tools/girl_light/{neck,locks}.py, tools/girl_hair_build.gd. Not run on the Mac.
## 0.6.0-dev (25 Dec 2026, 60 fps thread): the garden run asks more
- tools/perf_runner/place_time.gd 0.2.0: a view through her own eyes (the polyps are gone 2.8 m from the lens, so from behind her none is drawn), `--ride` = carried along the way in with the game running, the time of each drawing pass on Vulkan, and what the
  smaller finished picture of Quality brings. "polyps" now really leaves them out. mac_session.sh garden_level: Quality, Performance, the passes, and the corals without their own life.
- Weighed: coral skin in a place 10,656 instructions (lagoon 9,828), a polyp 9,880. New calm garden, all passes: arrival 3.55 M triangles, ledge 5.93, way in 3.21; close to the polyps 4.17, .35 of them polyps.

## 0.6.0-dev (25 Dec 2026, water and light thread): sand stays sand along the calm garden's ways
- Swimming in, all sand but the corals' own mound was pond green (in front of the reef a* -35, now -5; the approved picture's sand has -4). Two causes, both in the garden's light: the light kept its colour only down to
  9.6 m, the key picture's sand, but her ways lead over ground 10 to 19 m down; and between sand and eye too much red was lost. Cream without red is green. Now "neutral" 17 (was 9.6, by itself) and "red" .8 (was .62). The
  water's own blue is unchanged; corals more than some 5 m away keep more of their pink and still sink into the blue.
## 0.6.0-dev (25 Dec 2026, close fish thread): what two blind judges named first on the five close fish
Two judges who knew nothing of the work scored the packs of 24 Dec (of 100): clownfish 59, sergeant major 52, trevally 48, moon wrasse 48, snapper 45. Both named the same three faults first.
- FINS LOOK PUT ON. The tail's fan was as wide as its traced edge from its first ray on, wider than the stalk it grows from: a step in the outline. It now leaves the stalk at the stalk's own width and opens in a
  curve (maker: fins.off_stalk, TAIL_FILLET; cage/fin_foot.py). Pigments at a fin's root are mixed as pigments, not as light, and never run a coat's band twice (cage/near_fins.py). A foot takes its fin's
  colour along the skin, not by its height alone (FOOT_RUN): a trevally's yellow side fin began in one hard line.
- COLOUR LIES LIKE PAINT. A mark ends scale by scale, and the middle of a scale holds less pigment than its edges (coat/skin.py lace, net). Every step of the coat may deepen a pigment, none may turn its hue (keep_hue):
  a dozen small steps had turned yellow to orange and olive to rust. A head is scaled where the record says (scales.grow.regions): a wrasse's is bare skin. Thin lines on bare skin stay open. A jack's row of keeled plates
  (skeleton.scutes) is drawn. A stripe runs out over its own length at each end (lines_taper per line).
- ONLY THE TAIL MOVES. The school asked for the side fins at the speed the body's wave is drawn at, never below 1.45 body lengths a second, so no fish in the game had ever rowed. They get the fish's own speed now. A species that
  rows its way along (record body.motion.row_U_BLps: wrasse, sergeant major, clownfish) strokes with both side fins, the tips trailing, and holds its body nearly still until it hurries (fish/head_motion.gd rowing). Test S51.
- The pale underside over bright sand is less light, not blue light (creature_school.gdshader UNDER_LIGHT): it had turned a snapper's belly grey-green.
- Picture of the garden: tools/keyframe_fish.py OWN: every fish of a group stands at its own moment of the swim (seven snappers shared three poses, eighteen sergeant majors five).
- Stripes came out darker than the coat under them: the ground is brought up from the photo's dim light, its pale marks were not. A mark paler than the back now shares the ground's light (ao_style PALER), and a colour the
  screen cannot show loses chroma, not one channel (a blue had turned cyan). The hue lock also holds over a broad patch (at most 2 degrees) and on the fins.
- A FIN'S TWO FACES FAR FROM THE ORIGIN: corners rounded in world space (600 m out) let the back face through on sheets thinner than a millimetre. The bend is now added to the place in the eye's space
  (look/port_view.gdshaderinc PORT_VIEW_THIN). Test TF1 (tests/test_thin_far.gd). RULE: a sheet thinner than a millimetre never goes through a world position.
- tools/fish_close.gd: the fish's shadow is thrown by the school's light copy, as in the game (thrown by itself, a thin belly fin stood in its own shadow in small bricks no player ever saw); AO_CAUS_T or "net" holds
  the sun's net still, so two pictures are lit alike; AO_CLOSE_SETTLE.
- A tail's foot comes into its fin's colour along the rays in fingers (near_fins.root_skin steep): a snapper's had a ladder of yellow bits.
- Maker: the broad average over the skin (coat/grown.py lowpass) works in parts: the same numbers to 1e-15 in half the time, without the peak in memory.
- SECOND ROUND, two fresh judges on the new packs: the same totals (about 51), other first faults, so three more causes: a published scale count runs from the gill opening to the tail, the maker spread it from the snout and
  every fish wore scales 1.4 times too large (maps.scale_step; the sergeant major's count was that of its short lateral line, now 28). A side fin's root wore the flank's scales a second time beside the true ones: it is a
  smooth pad in the ground's colour with a fold round it, and the rays start in a clean arc (near_fins lobe, ground, folds), as on living fish. A school's shadow copy stood out of the drawn skin with a fifth of its faces:
  a ruled shadow line along the flank, dark blocks on a lit brow. It throws its shadow from 2 % of the length inside its skin now (creature_school.gdshader SHADE_IN, test S52).
  The tail's flesh ends unevenly, ray by ray, and its light runs onto the fin (fin_foot TAIL_RAGGED, facing): both judges had seen an upright seam there.
- New for records and styles, no pack uses them yet: a mark with a heart of another colour than its edge (paint.marks[].heart: a moon wrasse's face), and a grain for bare skin (near_skin grain, off until its first fish has been seen).
- Close pictures (tools/fish_close.gd) hold a fish's back, belly and tail fins as it does cruising in the game, half laid down; they had shown them fully spread. AO_CLOSE_FOLD="0/0/0/0" shows that.
- NO PACK CHANGES HERE: the fish in the game are those of 24 Dec until the new ones have been seen and wanted. What changes at once: side fins that row, each at the fish's own speed, bellies over bright sand, and the shadow lines.
- Shader weight on the M1 unchanged: body 10,277 and fins 11,936 of 12,000 instructions a pixel.
## 0.6.0-dev (25 Dec 2026, fish maker thread): the convict surgeonfish, and a fish read off photos of living ones
- New species "surgeonfish" (school_species.json, asset acanthurus_triostegus_nemo): body, bars, skin and fin colours read off 15 photographed living fish instead of one museum fish. Ready for places to use in small schools; no place has it yet.
- creatures/tracer: ready.py says what each species' record still lacks (8 steps); read_living.py reads the living outline off photos (snapper, wrasse, sergeant major: 1.27 % of the length from the hand reading, the museum fish 2.37 %);
  read_coat.py lays many side views on each other and reads ground, marks and fin colours. By eye still: the eye's place, small tail dots, the iris. Thin stripes and face curls are not read well yet.
- creatures/maker: faster at the same output (the dense form is made beside the maps, map edges, head clips' links), --eye-res, and record.style.pure for pale fish that the style turned lemon.
- tests/test_school.gd: the near fish checks now hold for it too (S40, S43, S45 to S49); creatures/tracer/tests/test_read_living.py, test_read_coat.py, creatures/maker/tests/test_speed.py.

## 0.6.0-dev (25 Dec 2026, 60 fps thread): Quality is enlarged to 1440 lines, not to every line of the screen (Gary's pick)
- Quality draws the same pixels as before (0.42 of each side of a Retina screen: 712 lines on Gary's Mac), but FSR 2, SMAA and the passes over the whole picture now work at 2296 x 1440 instead of 2704 x 1696, 72 % of the pixels; the window stretches it over
  the screen, as Performance does. Menu text is a touch softer. Graphics.QUALITY_LINES, picture_lines; a small window or a screen that is not Retina is as before. AO_QUALITY_LINES=0, or an AO_SCALE (which stays a share of the window's own pixels) = the old way;
  AO_FINE_SCREEN=1 lets the cloud stand for a Retina screen. tests/test_graphics.gd G6, G7; tools/clean_film.gd has `lines1440`. The lagoon filmed at both sizes against the true picture: difference while swimming 5.0 before, 4.7 now; fine detail .65 and .62; flicker .54 and .48. About 2 ms a frame by estimate, not timed on the Mac. In the game: the three renewed ones (Gary's card, 28 Dec 2026); the two new kinds have no place yet.

## 0.6.0-dev (25 Dec 2026, ships thread): calmer view while boarding, one paint for made things
- The first look of the small sub is dropped (Gary: ships are the corporation's mission equipment and do not follow the girl's design). The grey stand-in stays in the game; vessel_rig.gd can already draw a built model (assets/vessel/small_sub_0..2.glb), turn its propellers by the throttle and light two lamps.
- look/painted_shell.gdshader: one paint for everything made (subs, robots, gear); colour, gloss, glow and shade stand in the points, no picture files. The grey stand-in uses it too: its plain Godot material got no screen shade (CORTAO G2 was red on main).
- The view goes to the sub as she sets out for the door and comes round behind it at a calm pace (before, it got caught between her and the hull; biggest step while boarding 265 to 95 mm).
- girl_model.gd: the near, middle and far version of a part share one box, so there is no distance left where none is drawn (her suit blinked away for a moment 4.5 m from the eye, which is where the sub's view stands).
- tests/test_sub_play.gd: four more cases, boarding in a heavy swell. tests/test_sub_model.gd: a drawn sub agrees with small_sub.json (grips at her hands, cushions under her, the way in free, the solid balls round the hull), two planted faults.
- tools/sub_film.gd CAM=turn: eight views. The cloud needs mesa-vulkan-drivers; without them Godot falls back to OpenGL and everything is far too bright.
## 0.6.0-dev (25 Dec 2026, tests audit thread): the First Cave's noon checks run every night
- tests/nightly.sh: new suite cave_noon (tests/run_cave_noon.sh with GAME=1, 12 checks, ~8 min).

## 0.6.0-dev (25 Dec 2026, 60 fps thread): in Performance corals are as fine as its picture can show
- Performance draws 540 lines, Quality 712 (on the Mac), but both drew the same triangles of a place's corals. Now they change to a coarser level .76 as far off in Performance (Graphics.CORAL_DETAIL, ReefCell.detail). Calm garden, all passes: ledge 8.65 to
  7.22 M triangles, arrival 3.64 to 3.27 M. Sea fans keep Quality's levels: coarser, their fingers grew thick and they shaded themselves. Only places whose levels follow the lens (ScenePlace); the lagoon is as before. AO_CORAL_DETAIL=0 = off. tests/test_graphics.gd G5. Not timed on the Mac.

## 0.6.0-dev (25 Dec 2026, ships thread): the small sub can be boarded and driven (a grey stand-in; the look is Gary's to pick)
- core/m09_vessel/submersible.gd: Thalassa's sub steering, held to its own trace (0.15 mm over 15 s). Our small sub's numbers: 5.3 m/s cruise, 8.8 at full thrust, calmer turns.
- She gets in from below through an open ring (the cabin holds air like a diving bell), sits, takes the sticks, and leaves the same way: core/m09_vessel/aboard.gd, one act of her motor, no cut and no fade. Triangle / F.
- adapters/godot/vessel_rig.gd: solid hull, swept against rock, the camera eases from her to the sub and back; with nobody in it, it lifts itself until she fits under the door.
- It needs about 4.5 m of water; the home lagoon (2.4 m) is too shallow for it.
- tests/test_sub_play.gd: 18 cases with two planted faults (four sides, drifting, 5 m of water, walls up to 25 m/s, scraping, surface, beach, low over sand). Not yet: a sleeping or resting sub, docking, a passenger, lamps, sound. Not run on the Mac.
## 0.6.0-dev (25 Dec 2026, 60 fps thread): every big stone's sun shadow gets coarser far off
- world_dress/shadow_copy.gd: a stone whose first coarser level missed the near error (3.5 cm), often by a millimetre, got no shadow copy at all, so it cast its full mesh however far off (14 of the new calm garden's 24 stones). Now it keeps its full shape
  near by and the coarser levels far off. New calm garden, all passes: arrival 4.19 to 3.85 M triangles, ledge 6.32 to 6.10 M, way in 3.80 to 3.51 M; the shadows look the same (arrival and ledge compared with the water held still). The lagoon's rocks had their copies already. tests/test_shadow_copy.gd SC7. Not timed on the Mac.

## 0.6.0-dev (25 Dec 2026, tests audit thread): made against drawn judges a lean only when both sides have one
- tests/made_vs_drawn.py A4: skipped when the game's view was too thin to measure (it read as 0 degrees: a coral fan's far view showed 89.5 off) or when both have no clear direction (file only just above 0.25, game below). On the 25 Dec photos only those two rows change; the planted losses are still caught.

## 0.6.0-dev (25 Dec 2026, girl in the game thread): the finished girl, light enough to play (behind a switch)
- New body AO_GIRL_BODY=girl: the film model's suit, skirt, face, headphones and pack on the game's own skeleton (77,000 triangles near, two lighter versions far, hair in locks on top). Her skirt hangs on 12 hinges, the curl and the bob
  swing in the water, she blinks and looks. adapters/godot/girl_model.gd, look/girl_light*.gdshader (6,350 to 6,520 instructions on the M1), builder and README in tools/girl_light. She is the swimmer in the calm garden (Gary's Yes, 25 Dec; record key "swimmer": "girl"); every other place keeps the grey stand-in.
- Swimming, this body lifts her face 29 degrees more at an easy pace and 13 at full speed (body_rig.gd head_lift): she looks where she goes, not at the sand.
- ActorRig.parts() knows her suit, pack and headphones, so grass and anemones make room for them.
- tools/girl_film.gd (her over plain sand, in a minute or two) and tools/girl_garden_film.gd (her in the calm garden, TOUR=1 for a short swim, SPIN=1 to choose a camera).
- Open: on land her thick boots go 14 to 26 mm into the ground as they swing. Not run on the Mac.
## 0.6.0-dev (25 Dec 2026, 60 fps thread): what the calm garden's parts weigh; a small place for shared tests
- tools/perf_runner/place_time.gd: "without corals" left the corals in (an `else` after a one-line `if a: if b:` belongs to the inner one), so that row of a garden run would have said they cost nothing. It also asks for stones, sand
  and polyps, prints the eye's own triangles, and `--count` counts triangles without timing, for a slow machine.
- tests/data/plain_place.json: a sea floor and three grey shapes, for tests that need a place built from a record and no matter which. test_graphics.gd uses it instead of a sandbox's record (rule SB1); test_chimney.gd is registered with the Canyons it tests.

## 0.6.0-dev (25 Dec 2026, tests audit thread): made against drawn measures the corals' light again
- tools/made_vs_drawn/booth.gd: the light check (S4 one paint) groups and names surfaces by the shader file they were made from. look/program_fit.gd gives materials code-only copies since 24 Dec, so the check lost the names, picked a coral fan whose top face is too sparse to measure and went red ("could not be measured"). Now: sand 1.01, rock 1.008, seabed (table coral) 1.011.

## 0.6.0-dev (25 Dec 2026, 60 fps thread): the maps draw the reef once, coarse and unlit; coral shadows go by distance
- The pictures of the reef from above and below that the water's light is read from (SeaFloorMap, 13 to 15 looks each 12 m swum) drew every coral at the eye's own levels, and with the sun in sight Godot drew its shadow maps for each look too.
  Now ReefCell keeps one copy of all its corals at their last level on a layer of its own (MAP_LAYER 14), seen by these cameras and RockShade's alone, and the height looks do not see the sun. Calm garden, a look: 4.4 to 8.1 M triangles before, 1.5 to 2.2 M now.
  RockShade now holds the corals near the eye too (1.41 to 1.58 M). Heights differ from the full reef's by 0.5 cm in the mean, the light on the floor by 2 % a texel. A new camera for the eye must call SeaFloorMap.hide_from.
- Sun shadows of near corals come in three batches by distance (6 m, 12 m), so a coral is drawn only in the shadow pictures it can reach: from the garden's ledge 4.48 to 3.13 M shadow triangles, 1,486 to 980 draws; the picture is the same.
- tools/perf_runner/place_time.gd put the corals back on the wrong layers after timing without them. tests/test_reef_mirror_copy.gd: RM3, RM4. Not timed on the Mac.

## 0.6.0-dev (25 Dec 2026, water and light thread): level stills take a look's light
- tools/blockout/level_stills.gd: a look's "water" never reached the picture (the world takes a new light only when the hour or her depth changes), so all looks came out the same. Now it is taken at once.

## 0.6.0-dev (25 Dec 2026, 60 fps thread): every place is drawn by the player's graphics preset
- The presets (Quality, Performance) stood in the test level alone. A place built from a record (KitPlay: calm garden, Canyons, coral trees, the grey levels) was drawn at every pixel of a Retina screen, 5.7 times
  as many as Quality's 0.42 of each side, with no smoothing of edges and no frame cap. Now adapters/godot/graphics.gd holds them for every level, and the pause menu offers the pick in the places too. The lagoon is unchanged;
  a screen that is not Retina (the cloud) still draws every pixel. TestLevel.upscaler, upscaler_of, needs_taa, needs_smaa are Graphics' now. tests/test_graphics.gd
- tools/perf_runner/place_time.gd times such a place (mac_session.sh step garden_level): three views of the calm garden and what its parts cost.

## 0.6.0-dev (24 Dec 2026, ecosystem thread): the snapper knows its neighbours
- Record "meeting" takes `keep_off`: places the snapper stays out of (a clownfish family drives others from its anemone). While she is in there it waits outside. It swims faster while it is far from her. Tried in the calm garden's level: sees her at 32 s, at her face 57 to 73 s, looks on from outside while the clownfish greet her, swims along as she leaves; never in a stone.

## 0.6.0-dev (24 Dec 2026, ecosystem thread): the snapper that comes to look at her, and the clownfish family ready for the calm garden
- New: seven snappers hang together; the boldest and most curious sees her, crosses before her, keeps her company, and comes to her face once she hangs still and it knows her. A rush sends it home, and it takes its time to come again. The game's own snappers and faces. core/m35_lives/meeting.gd,
  blockout/blockout_meeting.gd, record key "meeting", level sandboxes/grey_meeting, tests/run_grey_meeting.sh. That one comes to her face is our idea, not known of snappers. Not run on the Mac.
- Record "family" takes `z` (the anemone's stone over the sea's level, for stones that are not part of the ground) and `eggs_out`, `eggs_down`, `eggs_up` (where the eggs lie, and how flat their stone is). Without them all is as before.

## 0.6.0-dev (24 Dec 2026, 60 fps thread): the water's haze and the sea from below carry less
- The haze fills the whole picture and the chip could only work on 384 of its pixels at a time. Half of what the water's light needs hangs on the eye alone (the light left at its depth, the width of the sun's lobe, the open sea's
  own light), and each pixel worked it out anew. look/water_physics.gdshaderinc parts the two now (WEye, w_glow_from, w_deep_from, w_unified_from): underwater_view and sea_under do the eye's half once, in vertex(). w_glow, w_deep_o and
  w_unified do both halves as before, for everybody else.
- underwater_view asked for the same light in four branches; the branches now say how far and how deep, and the light is worked out once below them.
- The sea from below has two programs: one mirrors the mirror camera's picture, one the floor map alone (from 20 m down, at the waterline, AO_MIRROR_PLANAR=0). SeaSurface picks by SeaMirror.shown; both are built while the level loads.
- Same picture. Instructions a pixel, registers, pixels at once (tools/m1_weight): haze 6,870 / 239 / 384, now 4,280 / 191 / 512. Sea from below 9,399 / 255 / 384 with 35 trips to memory, now 7,216 / 215 / 448 with none (its
  mirror camera's program) and 8,130 / 247 / 384 (the map's). Not timed on the Mac yet. tests/test_sea_programs.gd; 17 eyes from 3 m over to 200 m under, old against new: at most 1 of 255 apart
- tools/m1_weight: REPL works on the haze (a macro that stands under its use), and a missing system library is named instead of a silent fall to OpenGL.

## 0.6.0-dev (24 Dec 2026, god rays thread): the light shafts' reads are plain ones (god_rays 1.1.1)
- 1.1.0 read the light at the surface with 16 x anisotropic filtering ("a mean along the ray only"). Found while asking whether 4 or 8 x would do: the cloud's renderer (lavapipe) leaves anisotropy out in this pass, so
  1, 4, 8 and 16 x gave the same picture to the last bit. The approved pictures were plain reads; a Mac would have drawn something nobody had seen, at up to six times the samples.
- Now the plain read is written out: the approved picture on every machine, 1 to 3 samples a step. What made 1.1.0 stronger is the sun traced through the waves and beams that keep true water near the eye.

## 0.6.0-dev (24 Dec 2026, god rays thread): stronger light shafts, by truer light (god_rays 1.1.0)
- Gary, on the new shafts: "Yes, but stronger rays". No gain was added; three things kept real light out of them:
  the waves' beams were estimated from the surface's curvature, which cannot cross (half the contrast of traced sunlight at 9 m): now one ray a texel goes through the drawn waves to the floor (look/god_beams.glsl step 3);
  each look along the eye's ray took a round mean, so beams side by side melted: now a mean along the ray only (textureGrad, 16 x anisotropic, god_gather);
  a level's "clear" near water thinned the beams too: they add no veil, so they keep true water.
- In a place with its own light grid a gap between beams no longer goes under the grid's light (black bands beside the First Cave's beams).
- Beside the shafts of this morning, in open water at 9 m: 2.5 x the swing toward the sun, 1.5 x from the side. tests/test_god_rays.gd G6: the traced light has mean 1 and the contrast of sunlight traced outside the game.
- G4 finds the beam by its two edges now: it took a window round the single brightest column, which a change of the third decimal elsewhere had moved .8 m (red on main since 29ddadb9, the beam itself stood right).
- Not measured: the time on the Mac. Added: 512 x 512 rays a frame, and each look may take up to 16 samples along its way.
## 0.6.0-dev (24 Dec 2026, clean picture thread): the picture is enlarged by FSR 2 with SMAA (Gary's pick, 24 Dec)
- On Retina screens the game still draws 0.42 of each side; AMD FSR 2 now enlarges it and smooths over time, SMAA takes the small steps left on fast near edges. Before: FSR 1 + Godot's TAA.
  Corals, rock and fish clearer, about half the flicker, no woven pattern on slanted edges; ripples overhead a little softer. About +4 ms a frame on his Mac. AO_UPSCALER=fsr is the old picture.
- adapters/godot/test_level/test_level.gd upscaler(), needs_smaa(). Films and numbers: plans/look/clean_picture_dec24/RANKED.md.
## 0.6.0-dev (24 Dec 2026, open world thread): the Canyons and the Coral Trees, key frame round
- Both places have their own light grid (tools/blockout/place_light*.gd/.py; now also for a level on another one's ground, and never deeper than 1 m under the lowest rock). A level's record: "deep" = how far the eye opens
  in its shade, "own_glow" = the pigments' share on corals that wear a picture's paint, "fine" = how much earlier corals step down.
- Animals in such a place mirrored the open sea's flat floor and counted the sand's light twice: a ray over a canyon burnt white. They take the place's own light and mirror it now (look/creature_light.gdshaderinc).
- "shade_white", "shade_lift" in a level's light: how far the eye takes the blue out of shade and reads into it (look/reef_light.gdshaderinc, 0 = as before).
- Canyons: the locked giant ray picture's walls (picture_walls.py) and corals (picture_corals.py); sea fans in families, one large with its young. Manta giant_v4: mouth with a lip and depth, paler belly, softer gills.
- Coral trees: ridges in the old wood of the four giants (tree_grain.py), closed polyps on it (skin_k; the pixel program 11,733 instructions on an M1 Pro, 10,920 before). tools/blockout/place_keyframe.gd shoots a place's key frame, many lights in one run (--tries).

## 0.6.0-dev (24 Dec 2026, water and light thread): no blue holes in the light net, more sun on the calm garden
- Open sand and rock in the calm garden showed dark round blue spots. Root: a level's "net" over full strength stretched the light net's dark cells as much as its bright lines, down to a tenth of the sun. Over full
  strength only the lines grow now (caustic_at in look/caustics.gdshaderinc); the cells keep what the waves leave there. At full strength or less (the lagoon) nothing changes. tests/test_net_cells.gd (nightly net_cells, --fault).
- calm_garden: sun base 1.4 (was 1.32), glow 1.75 (was 2.0), sand 1.1 (was 1.35), net .15 (was .4), ev .3 (was .38): what stands near her gets more sun and the open water is calmer, both as in the approved picture.

## 0.6.0-dev (24 Dec 2026, water and light thread): a fresher breeze over the calm garden
- calm_garden: wind 12 m/s (was 8). The mirror overhead opens only where a wave tilts more than 20 degrees toward the eye; at 8 m/s that was a few thin streaks, at 12 broad pale flashes, as in the approved picture.
  Glow 2.0 (was 2.52): the new god rays bring their own light (measured by the garden's lead). The mean colours of the picture stay (19 spots). Looked at three moments of the waves.

## 0.6.0-dev (24 Dec 2026, water and light thread): no band in the water at eye height
- In open water beside a reef whose ground falls away, the water overhead ended greener and darker than the water just under eye level began. Root: the light of the water along a line of sight was worked out
  from how deep the line ENDS (kd in look/underwater_view.gdshader and sea_under, H in w_glow_by), so a line just under level, landing far down the slope, took the deep's blue. Now from how deep the water lies
  within the stretch that lights it (w_glow_reach). Lines that land on the reef's own floor do not change.
- Second half of the root: where no ground was drawn, sand was assumed at the level's own depth, though the garden's ground falls from 9 to about 21 m: a pale green strip under eye level. SeaFloorMap now reads its
  heights back once a capture and says by direction how far the ground round the eye has fallen (`water_open`); past a drop the water goes over into the deep's. One texture read a pixel less. tests/test_eye_level.gd (nightly). tools/look_box.gd: FALLS, CAMS=rim.

## 0.6.0-dev (24 Dec 2026, clean picture thread): moving sunlight stays whole under FSR 2 (a cure for the enlarger Gary may pick; nothing changes with today's FSR 1)
- Seen on his Mac's film: with FSR 2 the sun's net on the sand broke into hard, ragged patches. Root: the sand stands still, so the motion vectors say nothing moved, and FSR 2 lays this frame's
  ribbons over where they had been. adapters/godot/light_fresh_effect.gd + look/light_fresh.glsl compare the light each drawn pixel gets (the sun once a pixel) with the light the same place got a
  frame ago; where it changed by more than the lens's own small shifts explain, FSR 2 is told to take the newest frame (its reactive mask). Where the light stands still it smooths as before. AO_LIGHT_FRESH=0 = off.
- FSR 2 also darkens the outermost two drawn pixels when things move (Godot 4.7 mixes in black from outside the picture): there too it takes the newest frame.
- tests/test_light_fresh.gd (nightly suite light_fresh): 2.5 to 1.2 of 255 off the full picture while the waves run, the rim 6 to 0.5; planted fault --fault.
- tools/clean_film.gd 0.3.0: the world runs through the same moments with every setting and once in full, so moving light is compared too.

## 0.6.0-dev (24 Dec 2026, god rays thread): light shafts that are only real sun (god_rays 1.0.0)
- Gary: "they look like artificially put spotlights with a lot of artifacts. Ensure physically correct and performant god rays that don't try too hard to match key frames". Three roots, all gone:
  three gains on the beams (god_wide 3, god_back 1.5 = about 35 x what water sends sideways, god_deep), cones placed by hand in caves (opening_shafts, "shafts" in a level's record: no longer read) and a march
  that asked a net finer than its steps at random places (grain, combs).
- Now a shaft is the difference between the even sun the water's glow assumes and the real one: gathered by the drawn sea's own waves (look/god_beams.glsl, one picture a frame, its mips are the true averages),
  cut by rock and by what moves, each seen along the beam (adapters/godot/rock_shade.gd, mover_shade.gd). It has no brightness of its own: strong toward the sun, faint from the side. A hole in a roof makes its beam by itself.
- "haze" of a level stays an ART GAIN of its own (GOD_HAZE_SR), the same light as before. "places" and "waves" of a level's sun still move the beams too.
- tests/test_god_rays.gd G1 to G5 (nightly suite god_rays; the old shafts fail four of them); test_sun_map U2 is green again. Lever "god" 0/1 in water_levers, camera "rays" in look_box. tools/god_rays_check is gone with the march it checked.
- Not measured: the time on the Mac. Counted, a ray takes 24 x (4 gathers + 1 to 3 looks) where it took 20 to 24 x (8 to 12 looks). RockShade draws the still world once more, 1024 px, when the eye has gone 10 m.

## 0.6.0-dev (24 Dec 2026, water and light thread): the film camera's lens comes last, the sea overhead with it
- Two judges found the key picture's background cut out with a knife. Root: the lens sat in look/underwater_view.gdshader, before the sea overhead is drawn, so every outline against the far sea stayed hard
  and the ripples stayed sharp. Now one pass over the finished light (adapters/godot/film_lens_effect.gd, look/film_lens_post.glsl), before the film and the anti-aliasing. The underwater view is lighter by the old lens.
- Off in play (LENS_MM 0): the pass does not run and swimming stays sharp. tests/test_lens.gd: picture's edge, outline against the sea, closed lens. The girl thread found the fault.

## 0.6.0-dev (24 Dec 2026, animals' stories thread): far groups of fish in two real places
- sandboxes/coral_trees: 160 snappers round the gate of the Sisters, seen from where she comes in, and 270 more in two bands that cross before her on the way to the Long Wall (written by tools/blockout/coral_trees_level.py). The hole of light with the stump and the glide out stay empty, for rest.
- world_dress/calm_garden_far_life.json: three groups for the calm garden, drawn by tools/keyframe_stage.gd with FAR_LIFE=file (CAMS=...+nofar = without them). The key picture stays as it was.
- adapters/godot/far_life.gd 0.3.0: a round can be written by hand ("way"), for a place where the ground is not a height map. tests/test_far_place.gd: clear of rock and trees, out of the waters left empty, seen from her way.
## 0.6.0-dev (24 Dec 2026, clean picture thread): the screen noise check knows every frame count
- Nightly 24 Dec: test_image_quality IQ6 red on look/underwater_view.gdshader. A false alarm: its noise does step on each frame, through `god_frame`, a name the check did not know.
  IQ6 now finds noise by its own factor (52.98) in every shader, .glsl too, and asks that the frame count it reads is one WorldRoot feeds, so a renamed one is caught.
- look/sea_march.gdshaderinc: sea_ign, noise that nothing used any more, is gone. The picture does not change.
## 0.6.0-dev (24 Dec 2026, tests audit thread): the made-vs-drawn booth no longer sits at quit
- tests/run_made_vs_drawn.sh: once the booth has printed BOOTH DONE (booth.json written) its Godot gets AO_BOOTH_QUIT_S s (default 60) to quit, then is stopped. The 24 Dec night sat 1.5 h in shutdown at 0 % CPU.

## 0.6.0-dev (24 Dec 2026, water and light thread): dappled sun in the calm garden
- Two judges missed sun patches on corals and sleeve. Root: "slick" 8 took out every wave under .8 m, and those are the ones that gather the sun into a pattern at 6 to 9 m. calm_garden: slick 12, net .4, sun 1.32
  (from 8, .35, 1.25). Only levels that wear this set change. Trials and numbers: project files plans/look/keyframe_in_game/light_dec24/README.md.

## 0.6.0-dev (24 Dec 2026, water and light thread): a place with real rock has its own light, first the First Cave
- Seen in the Canyons' cave: walls flat grey, black holes in the rock, corals and fish that shone in the dark, water between the walls as bright as the open sea. Root: the only light grid was the lagoon's, which
  knows columns of reef, not roofs and halls, so everything in a cave took the open water's light.
- tools/blockout/place_light.py (+ .cpp, _in.gd, _out.gd): the light of a place worked out once with rays through its own rock and ground: sun through the holes in its roof, sky, the water's glow, light thrown
  from wall to wall. About four minutes in all; run it again when the rock changes. A level names the result as "light_grid"; adapters/godot/place_light.gd puts it where the live grid stands. AO_PLACE_LIGHT=0 = off.
- look/place_glow.gdshaderinc: the water, the far haze and the drifting specks glow as much as the light at that spot; pigments that give light back (corals), rims, fish flanks and eyes take the spot's light too.
- cave "deep" (0 to 1): how far the eye opens in the dark. It lifts a spot by its mean light, so the lit side stays lit and the dark side dark. The First Cave: 0.5. Its beams through the roof, still laid by hand, are a third as bright: in the darker cave they stood there like spotlights. A stand-in until the god ray thread's real ones.
- look/plain_body_light.gdshaderinc: the stand-in fish and animals are lit by the water like everything else, in every level (they carried a light of their own).
- tests/test_place_light.gd (nightly suite place_light): board, coral, fish, animal and water in a lit and a dark half; faults "pigment" and "glow".

## 0.6.0-dev (24 Dec 2026, water and light thread): the water overhead stays crisp when the picture is drawn small and enlarged
- Seen from below at the Mac's setting (drawn at 0.42 of the screen, FSR 1 + TAA) the surface was pale, grainy and melted. Three roots:
  Godot's mip bias mixed the wrong blurred levels of the mirror (they are textures of their own now, look/mip_bias.gdshaderinc); TAA and FSR 2 average about ten frames, and ripples move
  on their own, so they melted (SeaFreshEffect: the water under the surface takes the newest frame and stands still against the lens jitter, look/still_lens.gdshaderinc); waves finer than a
  drawn pixel broke into dashes (they are averaged in the shader now, over `sea_px` = 1.5 drawn pixels: broad calm ripples; 0.7 gave busy thin lines, 0.42 hard little steps; seen from the air one pixel, as before). From the air the surface looks as it did: all of this works with the eye under water only.
- The soft mirror is the default everywhere, with "ripple" 0.02 (Gary's pick for the lagoon, 24 Dec; the garden had it already). 0 = only the waves a pixel can't show, below 0 = the old mirror, point by point.
- The mirror's pictures leave the materials before they are freed: with three of them the game's end gave two errors (seen by the garden thread).
- tests/test_water_fresh.gd (nightly suite water_fresh): big shapes, ripples and stillness against a picture drawn in full; faults "smooth" and "jitter".
## 0.6.0-dev (24 Dec 2026, ecosystem thread): the clownfish family's night, and the morning its mother is gone
- sandboxes/grey_hatch (new, E1 to E8): sunset, bed time in the order of their size, both parents at the eggs, and the eighth night when 420 young go up. blockout/blockout_hatch.gd, young_rise.gdshader, young_spark.gdshader.
- sandboxes/grey_heir (new, M1 to M7): days 1, 4, 12, 30 and 75 after the mother is gone; another grows into her place (core/m35_lives/family.gd 0.3.0). core/m37_days/heir.gd counts her visits, kept in user://clown_family.json; it begins once she has seen the eggs hatch.
- blockout_stir.gd 0.2.0: what is narrower than 14 cm stirs up smaller, fainter flashes; the bigger ones are as before.

## 0.6.0-dev (24 Dec 2026, tests audit thread): one stuck test costs minutes, and a test may not name an asset the cloud lacks
- tests/run_all.sh: every Godot run gets AO_TEST_TIMEOUT s (default 1500, 0 = off), then "FAIL <script> TIMED OUT" and a list of hung tests at the end. On the 23 Dec night test_reef_fine_pick (no reef library) held run_all for 3 h.
- tests/nightly.sh: new line test_assets. Red when a test that some tests/*.sh runs names a res://assets path that is not on disk after fetch_assets (caught lib_garden3 on 0a66b91; green after PR 567).

## 0.6.0-dev (23 Dec 2026, open world thread): the Canyons and the First Cave, the second open world place that is no longer grey
- sandboxes/canyons (new, 8 of 8): the grey low way with real layered rock, sand, light and about 13,700 corals, after the locked giant ray picture. The grey level stays as it was.
- tools/blockout/ledge_rock.py: beds of stone over any wall whose distance field is known (ledges, overhangs, joints, fallen slabs), and how much of the sky reaches each stone. canyons_level.py builds the place, plants it and keeps her way free.
- A kit level may now have "ledges" (baked walls with levels of detail, a slimmer shadow copy and their solids). look/rock_surface.gdshader: "wide" skin of thin beds, joints and crusts (tools/blockout/ledge_stone.py) for walls too big for their own maps, off everywhere else.
- CoralForest: small corals are batched by level and small blocks of water: the canyon's picture went from 67 to about 6 million triangles; the coral trees gain too. New: "fine", "shade_m".
- Round 3 of the Canyons: corals at the feet of the walls and in groups on them, a garden of shade kinds under the cave's opening, sand dust on the foot of the rock.
- level_stills.gd prints draw calls and triangles with every picture.

## 0.6.0-dev (23 Dec 2026, open world thread): the forest of giant coral trees, the first open world place that is no longer grey
- sandboxes/coral_trees (new, 7 of 7): four giants with a story each (Grandmother, Sisters, Fallen One, One on Tiptoe) and 81 trees of mixed ages, their crowns closing over the wood, on the way and round the hole of light of grey_trees, which stays as it was.
- The trees are grown (tools/reef/kit/coral_tree.py, coral_giants.py; all of it: grow_forest.sh), planted by tools/blockout/coral_trees_level.py, which keeps her way free of every low branch, and baked with levels of detail (coral_trees_bake.gd).
- look/coral_tree.gdshader: calm coral skin that shows its age, pink that holds in the shade 20 m down, blue-green tips and sparse specks by night (Gary's pick). adapters/godot/coral_forest.gd draws them; mood(name, k) = how much a giant glows.
- A kit level may now wear a ready light ("light"), the game's own materials ("skins") and a "forest". New level water settings: "neutral" (how deep the light keeps its red), "night_desat".

## 0.6.0-dev (23 Dec 2026, open world thread): the coral trees stand in plain grey
- grey_trees (new, 13 of 13): a hall under the crowns of Gary's own pink coral trees, one hole of light, an old stump to rest on beside it, the Long Wall and a low cave with two doors at its foot. Seven of the eleven places now have a grey level; Home Water, Long Meadow, Boneyard and Kelp do not.
- Built by tools/blockout/trees_level.py; the record's "perch" is kept free for the ecosystem thread's night cast.

## 0.6.0-dev (23 Dec 2026, open world thread): the way to the edge of the world draws together before it opens
- grey_edge: on the last 25 m before the Arch two banks of sand, 7 m high, close the slide to a gap of about 16 m, so the open blue is hidden on both sides until the gate (critic round 6: "flat and evenly wide").

## 0.6.0-dev (23 Dec 2026, open world thread): the hollow Cathedral has a ledge to rest on (critic round 6: 6 of 10, was 3.7)
- grey_hollow_cathedral: a broad ledge along the east wall, 4 m over the floor, faces the pale place, the light and the turtle's round. The side door glows from inside and the way out is the brightest hole up in the pillar.
- grey_home_caves: the great hall's west door keeps its green lights on the arch only, not on the block of rock before it.

## 0.6.0-dev (23 Dec 2026, open world thread): the light under a roof follows as an eye does; the Sleeping Chamber is near black
- sky_share.gd: the light left under a roof at most doubles or halves in 3 s. The whole picture carries that one light, so a turn from a black corner to a bright door had lit the corner too, at once (3 times in 3 s). A "fill" below 0 marks a room
  round a corner that its neighbours' bounced light does not reach.
- grey_east_caves: the Sleeping Chamber's bed and back wall go from about 0.2 to 0.04 of open water's light, for the ecosystem thread's turtle; the faint pool on its floor is gone.
- grey_hollow_cathedral: five 1 m gaps in the sand beside the doorway let the sun through into the hall; closed (the fine sheet missed the diagonal neighbours of the cells it replaces).

## 0.6.0-dev (23 Dec 2026, open world thread): the grey caves after the critic's round 5 (6.5, 5.8, 6.5; the hollow Cathedral 3.7)
- grey_hollow_cathedral rebuilt inside: one wide dark room under the sand, the western pillar hollow over it, one hole of light instead of five, falling on one pale place to rest. 0.7 % of Gary's sculpt is cut, nothing moved.
  Its doorway follows the rock's own lip (sill.b64); the metre grid of the ground had left saw teeth there.
- grey_east_caves: the way in comes up the canyon, round one bend, and the gap in the cliff is straight ahead. Cause of the hidden door: the rule that leans reef against the rock ran after the trench was cut and filled it 4 m high.
  Sleeping Chamber: a free flat bed (record key "sleeper") for the ecosystem thread's turtle, three ledges behind it, a faint pool of light, a few lights on the way out.
- grey_home_caves: in the Sand Fall a thin stream falls free from the joint in the roof; the great hall's west door has a ring of green lights, the east gate blue ones.
- blockout_colony.gd: a "glow" colony takes an optional "tint" [r, g, b]. grey_rock.py: points_on() (living lights on the rock itself). grey_whole_cave rebuilt from these.

## 0.6.0-dev (23 Dec 2026, seagrass): the shade check knows a material that works out its own shade
- The nightly shade check (test_screen_ao_gate.gd G1) was red on the grass, which does not take the screen's shade: a leaf counts the leaves over each point, and with the screen's shade on top the inside of a bed was shaded twice and
  went black. Such a material now says so in its code, AO = own_shade(<what it worked out>) (look/screen_ao.gdshaderinc), and the check takes that for an answer. Nothing changes in the picture.
- The check no longer counts what stands in a comment, and a fixed number in own_shade is no answer (new planted faults: comment, fixed). run_cortao.sh asks whether the planted shader is named; before, a check that was red anyway passed as "caught".
- Made against drawn, all 19 seagrass pieces with light on this main: green. The three losses of the night (forms and lean of LG_seagrass_m2_1_0_L0 and m2_2_2_L0, nothing drawn for kf_LG_seagrass_m2_0_1) went with #465 and #468.

## 0.6.0-dev (23 Dec 2026, test thread): nightly suites time out as failures; judges' Python modules installed
- tests/nightly.sh: every suite runs under AO_SUITE_TIMEOUT s (default 3 h); a hang is its own "FAIL <suite> TIMED OUT" line
  and any Godot left behind is stopped, so one hung suite can't pass as green or eat the night (23 Dec: lagoon_reef printed all
  PASS, then its Godot slept at quit for 80 min). Self-test: a 3 s limit on sleep 30 -> FAIL; true -> PASS.
- Installs numpy / pillow / scipy when missing (made_vs_drawn.py imports scipy; a fresh cloud container lacks it).

## 0.6.0-dev (22 Dec 2026, key frame lead): the locked garden picture, built from the game's own corals, fish, grass, sand and girl
- Gary 17:47Z "Ok" to the garden key frame in Godot, side by side with Blender. tools/keyframe_stage.gd (on tools/stage.gd): the picture's pack (camera, sun, 3,633 places)
  in the game's water and light, with game assets in the place of the picture's pieces (SWAP, GIRL, SAND, PLANTS). In no level; nothing in the lagoon changes by it.
- tools/keyframe_levels.py: far levels for pack pieces that have no game asset yet. Needs meshoptimizer.
- look/soft_life.gdshader: anemones, leathers and soft corals now stand in the same warm sun as sand, stone and coral (`water_lit_tint`). They stood in white sun, one reason
  why two blind judges called the garden's light cool. RULE: every shader with its own light() multiplies the sun by water_lit_tint.
- Gary 23 Dec: "Godot looks a bit washed out compared to blender". Half was exposure (the garden's own level). The other half: the sunlight on things is cream (water_lit_tint), but the
  sand sent it back up as white light, so every shade, belly and chin was lit cold; the garden's warmer sun made it plain. New: AO_BOUNCE_WARM, a level's "water": {"bounce": k}, lever bwarm: the bounce takes that
  share of the sun's own tint, in the open water's fill, the reef light and the ambient alike. In the garden the cream of the girl's suit went from Lab 78 3 -3 to 84 2 21 (Blender 82 1 21). 0 in the lagoon for now (= before), to be judged there.
  Fish take the sand's light from a formula of their own (creature_light creature_seen_floor): the same tint there, or their bellies stay grey beside a warm girl.
  tests/test_reef_light_world.gd holds with it off; its own sand is untinted, so it can't judge it on.

## 0.6.0-dev (23 Dec 2026, 60 fps): the graphics chip is given only the corals that show
- A coral's detail levels were handed over half a metre early and late, so with 17,000 corals up to half of the reef's triangles were worked through and then folded away, in the picture and again in the sun's shadow. A second, fine pass now goes over the near corals every 6 cm of swimming (more slack for a faster eye) and only changed batches are sent. The shader's own windows still decide, so the picture is the same (world_dress/reef_cell.gd; AO_REEF_FINE=0 or lever reef_fine_pick = before).
- New check tests/test_reef_fine_pick.gd: no coral missing at any manifest camera, nor in a swim at 1.2 and 3 m/s at the real clock; an eye 30 cm off is caught.
- The lagoon's sand is cut into 8.4 m pieces (same triangles, none moved: tools/floor/split_sand.py) and far pieces are drawn coarser. It had been the largest single item of the key view, 558,000 of 2.7 million triangles, all in full however far off. Levels differ from the full sand by about a pixel at most where they switch, and every open edge is kept, so no cracks (tests/test_sand_pieces.gd). Lever sand_levels.
- The sea's map of the floor takes finer levels than the picture does, so its heights stay right.
- cost_row.py finds its own table when others stand below it; AO_COH_AB takes several levers.

## 0.6.0-dev (22 Dec 2026, seagrass): a fresher green, and outer meadows that are fuller and cost less
- The leaves' green was mixed under the dimmer light the lagoon had before #467, so in today's sun a bed seen with the sun behind the eye was pale and flat. A deeper green in the same three steps (root, middle, tip):
  #b5d087 becomes #9ec773 inside a bed, #629b5b becomes #529252 at its front, between the locked key frame's two greens (#5d926f, #478268).
- The meadows between the outer islands are grown again by grower 0.7.0, with the full, arching front of the lagoon's own bed: 342,183 leaves (315,465), 5.5 MB.
- They cost about 163 draws in a middling view and up to 540: one for each 2 m square, though a square 20 m off shows a dozen leaves. From 17 m on, sixteen squares are now drawn as one patch, with the very same leaves, so nothing
  changes on screen when a patch takes over. By a count over 3,000 random views: 47 draws and up to 139. A patch falls apart again while something swims in it. From 16 m on a leaf is two straight pieces (4 triangles for 6), within 3 pixels of its curve.
- After each load the game asked for every outer leaf whether a rock or a coral is in its reach: 17 s of work in slices of 1.5 ms, minutes on end, and the answer was no each time. The bed file now says so ("clear", grow_meadow.py --clear)
  and test_grass_in_level.gd L3 holds it to that: every outer leaf, every way the swell turns it, against every solid in the lagoon (planted fault: a post in the thick of a meadow). 0.4 s of work is left.
- Grass and grown reef together want 4,415 places in the engine's buffer for values that belong to one drawn piece (a square's place in the leaves' memory, a colony's detail window); it holds 4,096 unless told otherwise, so since layout 0.5.1
  the last ones made read theirs from nowhere. project.godot now sets aside 16,384 (4 MB), and test_grass_in_level.gd L4 counts them (planted fault: small).
- On a slow machine a bed that does ask could go on without an end: when a tick's time was up before the first question, nothing was asked. Each tick now gets at least one step further (test_meadow_beds.gd B6 with no time at all).

## 0.6.0-dev (22 Dec 2026, seagrass): the bed keeps its full body right up to the front
- The meadow in front of the arch thinned out into short leaves and ticks of two or three on the sand. Now the full, arching bed comes right up to its own front, which rises and falls with the mounds inside it (a fifth to two fifths of full height), and nothing stands alone above the skyline (tools/lagoon_dress/grow_meadow.py 0.7.0, world_dress/seagrass_meadow.json grown again; same tiles, same paths of open sand).
- Light comes into the bed from its open side over 80 cm, so the leaves at the front are not as dark as those deep inside.
- From about 6 m off a leaf is five rows of points; they now lie where a leaf bends, so its sharpest corner is 28 degrees instead of 47, with as many triangles.
- tools/made_vs_drawn/booth.gd: the leaves it draws from the table keep the game's rule that no leaf is thinner than 1.5 pixels, edge-on neither. Seen along the current every leaf points at the eye, and its hanging half was missing from the "made" side: the main direction differed by up to 30 degrees where nothing was wrong, now by 4 at most in every view that has a direction. Its planted fault for grass (straps) looked at a bed the table leaves as bare sand and was missed since; it takes the first bed with leaves.
- Cost: 21,911 leaves in the lagoon for 18,805. Seen from 2 m at the front 157,000 triangles for 128,000, from 4 m 161,000 for 133,000, as many draws as before.

## 0.6.0-dev (22 Dec 2026, seagrass): the grass waits for the reef
- 445 of the lagoon's 19,000 blades still passed through a coral, in three beds beside the grown reef. A blade is fitted once to what is solid round it, and the reef puts its colliders in over its first frames: the first beds were fitted before the corals beside them were there. The reef now says while it is still filling (group "solid_filling", reef_cell.gd) and grass_field.gd and meadow_beds.gd wait for it, about half a second at load. None passes through one now (0 of 18,805).
- New check tests/test_grass_in_level.gd (10 s, in run_all.sh): the lagoon as the game loads it, every blade against every solid; planted fault "early". The clip test before it had a bed and rocks of its own, all there from the start, so it could not see this.
- tools/made_vs_drawn/booth.gd: fits the blades it is given the way the game does, waits until the beds are seated, and counts a bed with nothing left to draw as replaced. It was this check's three open seagrass losses that led here.

## 0.6.0-dev (22 Dec 2026, seagrass): a leaf that is touched is a bending blade that remembers its side
- Gary: "Make sure the grass never clips and reacts to things swimming/moving through it." In the clip with the girl a few leaves on her arms still turned a sharp corner and one stuck out of her hip. Why: where a
  leaf lies was worked out afresh every frame, place by place, so it had to guess on which side of an arm it lay, and one place could be pushed off without the rest. Softening that twice did not cure it.
- look/leaf_chain.glsl + adapters/godot/leaf_chain.gd (new): each leaf keeps how far its ten stretches are turned. It leaves a body on the side it lies on; a touch turns the whole length below it a little, as a blade
  held at its foot gives, so it cannot turn a corner; let go it comes back slowly (REST 0.9 s) and never past its rest. A body moves the water ahead of it, 10 cm. One compute pass a frame, every leaf that nothing is near skipped.
- Under a swimming child, of the leaves that lie on it, the sharpest turn between two rows is 18 degrees in the middle leaf and 25 at most (31 and 67 before), under a big fish 15 and 22 (35 and 91). None is inside a body
  and none jumps from side to side: 999 of 1000 places move less than 32 mm in a frame at 30 a second, while what passes moves 27.
- look/ribbon_leaf.gdshaderinc 0.6.0 no longer goes through every body for every corner of every leaf: it reads the bend from a small picture. Its curve is handed to the compute pass as it stands, so what is bent is what is drawn.
  The look back that TAA uses reads the picture of the frame before.
- adapters/godot/leaf_movers.gd 0.2.0: rows() = the bodies alone, now and a frame ago. The wakes stay for plants without a memory (look/soft_life.gdshader). Outer beds (meadow_beds.gd 0.2.0): a square something swims
  through gets a place in the memory and gives it back six seconds later.
- Cost: 6 ms a frame on this cloud machine's four processor cores with 20,480 leaves, the girl and 14 fish, 0.14 ms with nobody near; not yet timed on a graphics chip.
- Tests: test_leaf_chain (the pass on the graphics chip and the checks' own sum agree; fault "late"), test_grass_clip C3 to C9 on the new sum (C9 no jumps, C6 nothing trembles), test_grass_jitter J1, J3.

## 0.6.0-dev (22 Dec 2026, open world map): the grey home caves, five rooms in the locked cave rock
- Gary 15:41Z "Cave systems are another main pillar of the game". sandboxes/grey_home_caves (S4), a separate level; the lagoon, the atoll and the rock's shape do not change.
  run_grey_home_caves.command; tests/run_grey_home_caves.sh plays it twice by script against PASS.md H1 to H12.
- tools/blockout/home_caves_level.py puts in what the old chamber plan promised: a great slab over a sleeping shark, ten columns, the fallen roof under its skylight, a slope of sand,
  living lights that come on only when she keeps still, a squeeze, and a ledge over the great hall. tools/blockout/grey_rock.py now holds the grown grey rock for all level makers.
- sky_share.gd: several pools of sun (`pools`), and the look ahead is measured every tick. Measured once a round, a quick turn put it behind the wall, where the sky seems open.
- core/m08_wary: while she is in sight but too far to be feared, a colony that is all out only counts trust, four ticks at a time (the same amount). Grey garden 1.0 -> 0.77 ms a tick.
- Fault found by playing: the map's ground hung inside the openings as a floor in mid water. The level maker now ends the ground inside the rock's lip.

## 0.6.0-dev (22 Dec 2026, open world map): the grey low way, from the canyon through the First Cave to the Chimney
- Gary 15:30Z "Yes, test it in grey", 15:41Z "Cave systems are another main pillar". sandboxes/grey_low_way (S4), a separate level; the lagoon and the atoll do not change.
  run_grey_low_way.command; tests/run_grey_low_way.sh plays it twice by script (2 min) against PASS.md L1 to L12.
- tools/blockout/low_way_level.py grows the rooms on the open world map's own ground (map 3.10): a cave with a roof, low doors, a crack of light and a shelf;
  narrows with upright walls and rocks jammed overhead; standing stones; a pillar with a shaft. One solid minus one void each, walked over by marching cubes.
- Blockout kit: a heightfield can carry a `trail`, pale moving sand along a line (blockout_grey.gdshader `sand`, off everywhere else). It is the map's river of sand, the thread she follows.
- After a fresh outside critic: the way to the cave was an open ditch, so the cave brought no release, and the way in was hard to spot. Now: tongue of sand, gate, crossing, narrows, cave.

## 0.6.0-dev (22 Dec 2026, open world map): one garden, not two: the locked garden picture's ground is the way into the grey garden
- Gary 18:03Z "Make sure threads aren't overlapping work". The key frame lead builds the garden picture in Godot; it becomes the Coral Garden of the map. This level keeps
  its place, size, path and heights, in plain markers. Ground from map 3.7 (plans/open_world_map/src/world.py), cut from the picture's own stones.
- New order: eels on open sand, a low door in the reef wall, the lane with clownfish, the turtle in the wide bowl, the ray at the rim, damselfish on top. PASS.md round 3.

## 0.6.0-dev (22 Dec 2026, open world map): the grey cathedral, the drop through the Blue Hole into the great cave hall
- Gary 15:30Z "Yes, test it in grey", 15:41Z "Cave systems are another main pillar". sandboxes/grey_cathedral (S4): the Blue Hole and the Cathedral of
  Light in Gary's locked cave rock (thinned to 60,000 triangles, both sides solid), grey, a separate level. run_grey_cathedral.command.
- Blockout kit: kind `rock` (a mesh file with its own collision), holes in a heightfield; blockout_colony kinds `rest` (sleeping sharks) and `glow`
  (living lights that go dark when she rushes); level parameters can point at a file beside the record; `items`, `rolls`.
- visitor.gd: `wait_m` (on its way it slows for someone it knows; without it she can never catch a cruising ray) and `calm_s` (it forgives a fright).
- camera_rig `carried_by`: while an animal carries her the lens stands back by its size, so the animal is seen and not only her legs.
- adapters/godot/kit_play.gd (KitPlay): one entry for every grey level, was grey_garden_main.gd. tools/blockout/cave_level.py writes the level.
- STAND-IN: adapters/godot/sky_share.gd dims the one ambient light by how much sky she can see (32 rays, one a tick), only where a level says `roofed`.
  The real answer is light that knows each place's own share of sky; it belongs to the water and light work. world_root.roof_light is 1 everywhere else.
- The hall was one flat blue: GameRoot only re-applied the light when her depth or the hour changed, so the dark under the roof never followed her.
  Fixed there. sky_share.gd now measures at the eye and 9 and 22 m ahead, clears the lagoon's silt under a roof, and lights the hall from the sun's pool.
- Blockout kit: a heightfield's sea floor goes on 300 m past the level's edge, to look at only; its end was a bright slit on the horizon.
- tools/blockout/level_stills.gd: pictures of a level from fixed places with its light numbers changed, in one start of the game.
- Grey garden: cleaner fish at the turtle's station, chromis at the gap's mouth, her breath no longer fills the lens while she films.

## 0.6.0-dev (22 Dec 2026, open world map): the grey garden, a test level to find out if the Coral Garden is worth staying in
- Gary 15:30Z "Yes, test it in grey". sandboxes/grey_garden (S4): the open world map's Coral Garden cut from the map's own ground, plain grey shapes,
  a separate level. Nothing in the lagoon or the atoll changes. run_grey_garden.command; tests/run_grey_garden.sh plays it twice by script (75 s).
- New core parts, engine-free: m06_observe (bio_log: what she has filmed and taken; observe_camera: raise it, frame, hold still, filmed) and m08_wary
  (wariness: how near an animal lets her come, from her speed and how long she has kept it calm company; wary_colony: animals that hide in a hole or a
  coral; visitor: a large animal that comes, stays, leaves slowly for someone it knows). All distances and times are our guesses, to be tuned by play.
- adapters/godot/field_kit.gd (buttons to filming, sampling, holding on) and ui/viewfinder.gd. game_root: a level can be a kit record (kit_level);
  packet_filters let a tool change her input before she moves. camera_rig: lens_fov / lens_blend for the raised camera. All off unless a level asks.
- blockout kit: kinds `heightfield` and `coral`; blockout_level, _colony, _visitor, _flake. tools/blockout/garden_level.py writes the level.
- Measured (PASS.md, 12 numbers): 11 pass. The slow visitor films 8 things, takes a shell flake and rides the turtle; the one in a hurry films nothing.
  Not passed: the scripted visit is 3.9 min against our guess of 4 (the script knows the way).
- sandbox_check SB1: a test may name the sandbox whose id is in its file name (was: only the aquarium's).

## 0.6.0-dev (22 Dec 2026, seagrass): meadows between the outer islands, and grass for any level
- Asked by "Make the reef look good from anywhere": beds of the same seagrass among the outer islands, from its ground map (layout 0.5.1, 15 beds, 1,520 m2). tools/lagoon_dress/grow_meadow.py 0.6.0
  grows them (`--ground map.json out.bin`): 315,465 leaves, 16 bytes each, 5.1 MB, in squares of 2 m.
- adapters/godot/meadow_beds.gd (new) draws them. Within 4.2 m every leaf; beyond that ever fewer and wider ones, always the same number on the same piece of screen, each growing narrow before it
  goes, so none blinks out. A lens that looks closer brings them nearer. Off the beds 11,500 triangles in the middle of 1,500 views, 57,500 in 99 of 100 (limit 60,000); inside a bed up to 300,000, accepted for now.
- They stand on the level's own sand, keep clear of rock and coral and give way to swimmers like the garden's bed (LeafRoom, LeafMovers), and come up in 1 to 3 seconds without holding the game (5 ms a tick, the rest in threads).
- The file names the layout it was grown for and stays shut on any other, so nothing changes in the lagoon until layout 0.5.1 is in.
- GrassField.lie_with, open_beds: any level can have grass without meadow tiles. First use: the 30 ribbon plants of the locked garden picture, grown at the picture's own places (`--clumps`, world_dress/garden_plants.bin).
- The garden's own table (world_dress/seagrass_meadow.json) is still the one grower 0.4.0 wrote: grower 0.6.0 also holds rules for a next look that is not agreed yet.
- tests/test_meadow_beds.gd B1 to B6, planted faults "blind" and "late".

## 0.6.0-dev (22 Dec 2026, seagrass): a leaf bends more softly round a swimmer
- Up close, leaves lying over the girl broke at a sharp corner. Why: every place of a leaf was lifted off her by itself, so one place could be moved a hand's
  width while the next stayed. look/ribbon_leaf.gdshaderinc 0.5.0 lifts what lies within 8 cm up and down the leaf together, then once more close to the skin so
  nothing stays inside, and the leaf's faces turn with it, so it is lit as it lies.
- The bodies near a leaf are now found once (at most 16) instead of all of them twice. Test C8 is stricter: of the leaves that lie on a body, the middle one may turn at most
  40 degrees between two rows and 80 of 100 at most 60 (now 31 and 46 under the child, before 47 and 70). J1 (no jitter) and C1-C7 pass as before.
- Not solved: a few leaves on her arms still turn a visible corner, because a leaf has no memory of the side it lies on. That comes next.

## 0.6.0-dev (22 Dec 2026, seagrass): leaves never clip, and give way to whatever swims through
- Gary: "Make sure the grass never clips and reacts to things swimming/moving through it." Counted in the loaded lagoon, 239 of 18,567 leaves passed
  through a rock or a coral (the head behind the bed 76, the fan 64, the bommie 52); now none, and none through the sand.
- adapters/godot/leaf_room.gd 0.1.0 (new): a leaf grows with the room it has. When the bed is planted each leaf is held against the solids round it in every
  pose the swell and a passing body can put it in. A leaf that would touch learns how far it may lean that way (its wall) and stands up beside the rock
  instead; one with too little water over it grows shorter; where none could stand, none grows (41 leaves on tonight's reef and sand floor, #437; 18,805 stand). Sand is told from rock by Substrate, as before.
- look/ribbon_leaf.gdshaderinc 0.4.0: one Pose for a leaf (lean, wall, push, slope of its sand); everything that moves is a round cone. A leaf gives way
  32 cm before it is touched, is lifted from 8 cm off, and leaves a body at right angles to its axis, so it drapes over it in a curve and nothing of it stays inside. adapters/godot/grass_field.gd has the same curve for the tests.
- adapters/godot/leaf_movers.gd 0.1.0 (new): what swims or walks there, each at its true size: the girl by her head, trunk, arms and legs (ActorRig.parts), any other
  animal by its place in the actor registry, the 14 nearest fish from nose to tail. The camera's lens counts as well (12 cm), so no leaf is cut by the picture's edge. Behind each lies its wake, the way it really came: the leaves swing back
  along it in 2.6 s (1.8 s behind a fish), slowly and past upright once. Nothing is stored or stepped per leaf, so it is the same at every frame rate.
- Before, three balls along her body stood for the girl and one ball for each fish, a leaf stood up again as soon as they had passed, and rock and coral were not known at all.
- Cost on the cloud's processor: 0.45 ms a frame with the girl, the lens and 420 fish about.
- Tests: test_grass_clip C1 to C8 (new, three planted faults), test_grass_jitter J1 and J3 through the new movers; J1 also
  has a limit of its own now (50 mm a frame), since a leaf that flips from one side of a body to the other is true to the continuous motion and still a jump.

## 0.6.0-dev (22 Dec 2026, swimmer views + lead): the sea stays out of the mask pictures
- `tools/coherence_shots.gd` hides what a mask or depth picture must not show by render layer, not by `visible`. Since PR 435 the sea decides each frame whether it is drawn, so it switched itself back on and
  stood in every mask: a bare view counted as full of life. `tests/roam_check.py` now refuses a mask in which more than 10 % of the pixels have no class colour (planted case in `test_roam_check.py`).

## 0.6.0-dev (22 Dec 2026, seagrass): one combed bed, and a clear sand path to the gate
- A leaf now has one rule for every length (look/ribbon_leaf.gdshaderinc 0.3.0): it rises for half its length, rolls over once in the direction of the current and lets its end
  trail (lean = h3 (4 - 3h)). It used to bend most at its very tip, so from 4 m the top of a bed broke into short dashes. It narrows to a round end.
- How far the water turns a leaf now follows its length the way it does in the sea: a short leaf is stiff and hardly turns, long ones all turn alike. Before, the shortest turned
  furthest, so the front of a bed was a row of strips folded to the ground. The swimmer's push follows the same rule.
- tools/lagoon_dress/grow_meadow.py 0.4.0 grows the bed where the layout puts it, all tiles together: overlapping tiles grew two meadows through each other before. Full height
  only in the core, half height a hand from the rim, a few low shoots at the front; the front wanders into bays and tongues; height, lean, tone and green drift over about 2 m.
- Lanes: the grower keeps a path of open sand from the camera to the arch's gate, 1.5 m wide. A tile whose ground is all path has no leaves and is hidden (kf_LG_seagrass_m2_0_1).
- look/ribbon_grass.gdshader 0.3.0 lights the bed as one body: a leaf is dark by how deep it stands under the bed's top, pale only in the top fifth, and its light follows the
  slope of that top (the grower writes it, GrassField hands it over in the instance's unused third axis), so a swell has a sunny side.
## 0.6.0-dev (22 Dec 2026, reef life v113): the lagoon's small corals redone from scratch, and rooted
- The grown reef is now made of the coral kit (tools/reef/kit 0.4.0: nine corals, each one skin grown from a distance field; 135 colonies) in place of
  lib_v8e. 497 larger colonies in families (one leader, two or three middle, a few young) instead of 1,128 scattered ones, clean stone between them,
  neighbouring families of different kinds. v112 of it won the blind pair in all six views (5.5 v 4.0, 6.0 v 4.5).
- Roots: every kind stands on a flared holdfast that goes into the stone along the rock's own slope. Two causes of the hanging look: build_cells
  --lift_skirt raised every sloped colony off its seat, and the feet were flat-cut stumps. The grower, the build (_foot_gap) and test_lagoon_reef (R1f,
  with a planted fault) now ask for rock under 25 points of the whole foot, not under a handful of rays. The build also raises a colony that sits deep in
  the stone until the flare of its foot shows (a tenth of them stood half a foot under, and stems came out of bare rock like pegs).
- Far levels are each colony's own (build_cells.gd): from a few metres off every seed used to be drawn as its class's first seed, another coral.
- reef_cell.gd: a cell that was re-picked while its thread still ran could read past its own list (_fresh is swapped in when applied).
- Asset lock: cells from cells_lagoon_v8_v113/, lib_kit meshes in, lib_v8e out (its files stay in the store: the fallback is the lock of 91b9176).

## 0.6.0-dev (22 Dec 2026, lead): shade without dots
- Critics named it in every set: "dot screen", "woven pattern", "speckled shade". Two causes, both fixed where they start.
- The sun's soft shadow (adapters/godot/world_root.gd SUN_PANCAKE_M). Godot backs the shadow's camera off 20 m towards the sun, and its soft filter looks
  for a caster in a circle as wide as the sun's cone over that whole depth: over a metre under our waves, with a dozen samples. Thin branches were missed on
  most pixels, and a pixel that finds no caster is drawn in full sun. At 1 m the circle fits. Key view, stones under the front staghorn: the darkest tenth
  goes from 41 to 31 L*, the pixel weave from 4.6 to 2.2. The heavier filter does less (34, 3.3) and costs more. AO_SHADOW_PANCAKE=20 is the old picture.
  Limit: a caster more than about 10 m up still shades, with a soft edge narrower than true.
- The sea fans' skin (look/seabed_surface.gdshader) is thinned with screen noise that stood still, so TAA had nothing to average and each fan was a sieve.
  The noise now steps on each frame where frames are averaged (sea_god.y, as the god rays do), and holds still where they are not.
- Tests: test_image_quality IQ6 (no screen noise stands still) and IQ7 (the run-up), each with a planted fault. Pictures: plans/look/dots_dec22/.

## 0.6.0-dev (22 Dec 2026, seagrass): the meadow rebuilt from scratch, now the default (AO_GRASS_STYLE=nemo_tile = the way back)
- Two blind critics, letters swapped, on 1 m, 4 m and 15 m views: 6.5 and 6.5 against 4.0 and 4.5 for the old grass, better in all three.
- Why every earlier meadow read as combed wire: one leaf stood on each point of an even field. Tape seagrass grows as a runner with a small sheaf of
  leaves every hand's breadth. tools/lagoon_dress/grow_meadow.py grows it that way on the ground the tiles cover (world_dress/seagrass_meadow.json):
  11,460 leaves, 3 to 5 a sheaf, 25 mm wide and 0.86 m long at the median. One slow field (about 1.5 m from swell to swell) sets height, spacing and
  droop together, so the top rolls; the front starts thin and low, with bays, tongues and its feet spread over the sand.
- look/ribbon_grass.gdshader draws each leaf as a curve: it stands, arches and rolls over, all of a bed the way the lagoon's current runs. The young ones
  inside a sheaf stand, the oldest hang. The foot answers the water at once, the tip late. A leaf is a shallow channel: seen edge-on it still shows a third
  of its width. From 6 m on there are fewer and wider leaves, and the lit top of the bed reads as one band.
- Three meshes by distance: 15 steps along a leaf within 2 m of a tile, 10 to 6 m, 5 beyond.
- Light: what stands over a leaf decides how dark it is, so the leaves take no screen-space shade on top. With both, the inside was shaded twice and
  went near black. Green leaves pass on half the green light they catch, which canopy_k allows for.
- The meadow stands in its own soft shade: look/ribbon_shade.gdshader draws it, coarse and at 60 %, into the shade map fish and swimmer use.
- Moving plants shimmered because they told the engine they stood still: the sway's phase came from uniforms, and the engine's look back (for TAA) only
  turns TIME back. adapters/godot/water_sway.gd 0.2.0 now tells the shaders where TIME stands (sway_ago in look/water_sway.gdshaderinc). Measured on
  the ribbons, same two seconds: 22 % less edge shimmer inside the meadow, 9 % at its edge. The other plants can use it by passing their TIME.
- made_vs_drawn reads a grown meadow's file as what it is, the grower's table: every row is drawn as a plain strip and compared with the leaf in the game,
  in still water. 19 of the 20 meadow tiles leave the known list: the game draws each leaf where the table has it, 1 to 4 mm off at the median. (The 20th is an empty file.)
- Tests: test_grass_blades G2 (leaves), test_grass_planting P5 and P6 (planting, shade), test_grass_jitter J1 and J3 (no jitter), test_plant_sway W7 (TIME).

## 0.6.0-dev (22 Dec 2026, made against drawn): the plain trevally's rows leave the known list
- Since PR 414 the game draws the style A trevally; the old fish and its 5 losses are gone. Up close (1.5 m) the new one matches its file.
- Red on a new, unlisted loss: at 5 m its paint keeps 0.55 of its variety and 0.32 of its detail, so back and belly run together and the eye and spots
  go. Cause: px_small_bias 2 (fish/creature_school_mesh.gd, round A3, against speckle). With it at 0 the fish passes (0.91, 0.77). Fish thread decides.

## 0.6.0-dev (22 Dec 2026, fish thread): a plain run draws the style A fish
- fish/creature_school_mesh.gd style() read the AO_STYLE variable itself, so since style A became the default (PR 353, variable unset)
  every plain run loaded the pre-flip trevally export and its light model; only renders that set AO_STYLE=nemo showed the style A
  fish. It now takes the switch from AoStyle.current() like every other system. test_ao_style_default.gd compares the two on every
  value of the variable. Found by the made-vs-drawn check. AO_STYLE=off still draws the old look.
- The style A trevally is exported again (assets.lock.json, store folder r2_dec22/; the old six files stay where they were): fin rays, the
  inside of the mouth, a smooth crown and lips, body and fin maps at 512 px per metre, and far maps filled past every edge (black mixed into
  the mips had taken 8 % of the light off the back line and 7-12 % off the ring round the pupil). A tie with the old one at 8-12 m.

## 0.6.0-dev (22 Dec 2026, made against drawn): sea fans judged fairly, planted losses follow the level
- After PR 419 every hand-placed coral and rock in the level is drawn with its file's own paint and shape. 12 losses leave the known list: kf_finger_4_v77,
  kf_staghorn_3_v109 and kf_table_c4_v112 are fixed; kf_brain_c4 and kf_staghorn_c3_v109 left the level with layout 0.4.27; three are reef rows.
- The lattice fans of 0.4.27 failed falsely: their see-through skin is drawn as a fine sieve, and each hole was counted as the edge of a piece. The
  shape is now photographed with the skin closed; the paint photo keeps the sieve and fails if the skin is missing (tried: coverage 0 fails both fans tested).
- Fans are photographed at rest, like the grass. The grass too: since PR 415 it leaned with the current in the photo, which read as 12 lost tiles.
- The planted losses named two fans by version, and the new layout had neither. They are now taken by kind from the level that is loaded.
- --learn only takes losses off the list; before, it could also take new ones in.
- Still red on one real loss: reef_cup_coral_t90_c0_v3_l0 (reef thread; a small colony is drawn as another one at 1.5 m).

## 0.6.0-dev (22 Dec 2026, reef life): the reef stands on the rocks the game draws
- Why corals floated: the reef was grown on the rocks where the layout file puts them. The game then seats each rock on the drawn floor, up to 20 cm
  lower, and the reef cells stayed behind: 216 of 1,133 colonies stood more than 3 cm over the ground, the worst far off it. Now 2 of 1,128.
- cells_lagoon_v8 = the same colonies (v100), each moved with its own rock (tools/reef/ride.py). Same meshes, sizes and colours; cost unchanged.
- The ground the reef grows on now comes from the game's own seating (tools/reef/game_ground.gd, reef_skin_dress.gd --game 1): sand, plates, rubble and
  rocks as drawn. The old one also lost rock undersides: a ray that tells inside from outside counted open sheets and coral hulls as rock. The builder
  threw away 214 of 1,354 colonies grown for v100; on this ground it would throw away 35. Those colonies are still left out here, so this
  change moves corals and adds none; that is why "reef cells" leaves made_vs_drawn_known.json.
- tests/test_lagoon_reef.gd R1g seats the layout as the game does and fails when over 1 % of colonies stand 3 cm off the ground (planted fault: the reef
  lifted 10 cm). In the nightly (run_lagoon_reef.sh). A layout or floor change that moves rocks turns it red until ride.py has run again.
- Fallback: cells_lagoon_v8_v100.

## 0.6.0-dev (22 Dec 2026, key frame thread): lagoon_v8 0.4.27, the key frame's own corals
- 14 hand-placed corals now use the pieces the Blender key frame was built with: bushy cream staghorn thickets (v93) instead of thick green fingers (v109), the striped
  brain coral (v84) instead of plain orange domes, and lattice fans v80/v81 with the orange one at the gate. The game had drifted to other versions round by round.
  Two staghorns take their size and place from that frame (s 2.1 -> 1.6; 0.5 m along). kf_staghorn_3 stays v109: its v75 reads as thin poles from the gate.
- Won blind on key, wide and gate in both runs (plans/look/v8/critic/critic_gceil_corals.md). No new assets.
- The floor pack is restamped for 0.4.27; its geometry is unchanged, since only corals moved (test_layered_floor LF1-LF7 pass, 26 of 26 corals on hard ground).

## 0.6.0-dev (22 Dec 2026, "Catch assets the game degrades"): made against drawn, a nightly check for lost work
- tools/made_vs_drawn/booth.gd photographs 338 assets as their files have them and as the live game draws them (its own loaders, detail
  levels, instancing and shaders, light off); tests/made_vs_drawn.py fails on lost shape, stroke width, colour, detail or texture size,
  on layout items and scene parts that are not drawn, and on a ground material whose sun and fill light fall on different paint.
  tests/run_made_vs_drawn.sh is in nightly.sh; it also makes four losses on purpose and must catch each. No change to the game.
- First run: 150 of 338 assets with a loss (tests/made_vs_drawn_known.json, by owner): plain trevally drawn instead of style A, sand colour over
  whole corals, stale far meadow files (2-3x shorter than the blades drawn), small reef colonies turning into another colony or a lump at a few metres, dry sand in the shade.

## 0.6.0-dev (22 Dec 2026, lagoon floor thread): the built lagoon floor as geometry (on for lagoon_v8; AO_FLOOR_LAYERS=0 = the plain sand)
- Won blind against the plain sand floor: closer to the Blender key frame in 5 of 6 calls, preferred in 5 of 6 (plans/look/v8/critic/critic_dec22_grass_floor_parity.md).
- world_dress/layered_floor.gd: the ceiling frame's floor 0.8.0 (sand with relief, limestone plates, rubble) in place of the nine level sand tiles
  it covers, from a pack built by tools/floor/game_floor.py for lagoon_v8 0.4.26. Plates and rubble use the dress rocks' material; everything collides
  with its own mesh. The sand skirts and the six stand-in knolls are not built with it (the floor brings its own rock feet and plates). A pack built for
  another layout is refused. The dress's loose coral rubble is laid again piece by piece on this floor, less the 37 pieces that lie under it in
  the Blender frame. Corals keep their sand film (without it they went grey-teal); rocks lose it. +250k triangles, frame time not measured (no Mac runs). Check: tests/test_layered_floor.gd (LF1-LF7 + planted fault).
- LC1 look refs: the 6 waterline frames re-approved (up to 18.6 dE, 81-148 of 480 blocks: the light net on a floor with relief); school_above unchanged at
  0.05 dE and kept. Store and before/after: project files plans/look_refs/floor08_default/.
- DressCell.seat(): a colony over a rock that moved down in the same pass also looks at what stands under that rock's old place (a spire had sunk
  8 cm into a plate). With the switch off all 93 lagoon_v8 seats are unchanged.

## 0.6.0-dev (20 Dec 2026, test thread): the nightly fails on any silent asset fallback
- tests/nightly.sh adds the line "assets_used": RED when fetch_assets can't supply every locked file, or when any suite log shows
  "Failed loading resource: res://assets/..." or the game's own missing-asset warnings (TestLevel folder, body_model, SeaSpray,
  creature_school_mesh, world_textures). It follows the girl thread's PR 388 (the drawn run silently judged the stand-in body).
  Checked on the 20 Dec logs: it catches the 3 unlocked reef meshes (fetch_assets had said 0 missing); an empty log dir passes.

## 0.6.0-dev (19 Dec 2026, key frame lead): salmon hero table plate (lagoon_v8 0.4.25)
- Blind pair gt112 vs main (two Fable critics, labels swapped; key/wide): plate v112 preferred on both views in both runs
  (plans/look/v8/critic/critic_gt112_table_v112.md). With the warm sun now on sand only, the old amber plate read as a flat
  poster slab and drifted to mustard far away; v112 (kf_paint TABLE_HOLD v112) lands at hue ~30 like the ceiling's plate.
  lagoon_v8.json: kf_table_c4 -> kf_table_c4_v112; 1 GLB locked (coral thread 85jie2 4705c8f). FALLBACK: main 2399072.

## 0.6.0-dev (19 Dec 2026, key frame lead): teal finger coral at the crown (lagoon_v8 0.4.24)
- Blind pair gf111 vs main (two Fable critics, labels swapped; key/wide): the teal finger v111 preferred on both views in both runs
  (plans/look/v8/critic/critic_gf111_finger_v111.md). The old kinds_v27 finger in front of the orange table was yellow-olive on a
  cantilevered slab; v111 takes the finger record's teal on the colony v109 skeleton, so the plate is the single warm accent.
  lagoon_v8.json: kf_finger_4 -> kf_finger_4_v111; 1 GLB locked (coral thread 85jie2 098e810). FALLBACK: main b250cb8.

## 0.6.0-dev (19 Dec 2026, key frame lead): coral v109 staghorns (lagoon_v8 0.4.23)
- Blind pair gc109 vs v107 (two Fable critics, labels swapped; key/gate/wide): v109 preferred on all 3 views in both runs
  (plans/look/v8/critic/critic_gc109_coral_v109.md). Staghorn keeps v107's forks with ~30 % thicker trunks, 6-10 stems per
  colony and cool limbs to cream tips; reads as one mass in the reef's form language. lagoon_v8.json: 7 names _v107 -> _v109;
  3 GLBs locked (coral thread 85jie2 774b096). v108 (thicker still) was split. FALLBACK: main d47017f.

## 0.6.0-dev (19 Dec 2026, key frame lead): coral v107 staghorns + fans (lagoon_v8 0.4.21)
- Blind pair gc107 vs v106 (two Fable critics, labels swapped; key/gate/wide): v107 preferred on all 3 views in both runs
  (plans/look/v8/critic/critic_gc107_coral_v107.md). Forked, round-tipped staghorn colonies replace the flat-cut tubes.
  lagoon_v8.json: 11 names _v106 -> _v107; 7 GLBs locked.

## 0.6.0-dev (19 Dec 2026, key frame lead): coral v106 fans + staghorns (lagoon_v8 0.4.20)
- Blind pair gc106 vs v105 (two Fable critics, labels swapped; player/key/gate/wide): v106 preferred on all 4 views in both runs
  (plans/look/v8/critic/critic_gc106_coral_v106.md). Dusty violet / rose fans separate from the olive rock; tapered cream-tip
  staghorn replaces the flat-cut olive tubes. lagoon_v8.json: 11 names _v105 -> _v106; 7 GLBs locked. FALLBACK: main a2d3a31.

## 0.6.0-dev (19 Dec 2026, key frame lead): coral v105 fans + staghorns in the game lagoon (lagoon_v8 0.4.19)
- Blind pair gc105 (two Fable critics, labels swapped, 5 views, v8 default): the coral thread's v105 fans (solid membranes) and
  thick mint staghorns beat the v65/v75/v81 pieces on player/key/gate/wide in both runs, school tie
  (plans/look/v8/critic/critic_gc105_coral_v105.md). Old pieces read as wire-frame fans and an egg-yolk second warm accent.
- lagoon_v8.json: 11 item names swapped to _v105 (same seats, scales, turns); generator plans/look/v8/layout_v8.py v0.4.19 block.
  The 7 GLBs added to assets.lock.json (store project files assets/world/lagoon_keyframe/style_nemo/). FALLBACK: main before this PR.

## 0.6.0-dev (19 Dec 2026, test thread): nightly adds swap so the cloud waterline render finishes
- tests/nightly.sh turns on an 8 GB swap file (root only, only when no swap is on, removed at exit; AO_NIGHTLY_SWAP_GB=0 off).
  The waterline render (LC1/LC3) peaks at ~13.6 GB RSS on the 15 GB cloud box: lavapipe compiles every lagoon pipeline with
  LLVM on the CPU; Godot's own counters stay ~2.4 GB. Bisect: 9.8 GB on 12 Dec ead20e4, creeping with each merge, over 13 GB
  from #314 (box light + lamp caustics inlined into creature/body/seagrass light()). With swap, main c69d34e: 6 frames, 14 min.
  Not a game memory problem (a GPU compiles these elsewhere); fewer malloc arenas and jemalloc did not help.

## 0.6.0-dev (18 Dec 2026, key frame lead): the game lagoon is lagoon_v8 + its grown reef by default
- Blind pair gv8 (two Fable critics, labels swapped, 5 views, style A, TAA): lagoon_v8 dress + reef cells_v080 beat
  lagoon_keyframe on all five views in both runs (plans/look/v8/critic/critic_gv8_game_v8_reef.md; gap 6 "70 % bare sand").
- TestLevel.DEFAULT_DRESS = res://world_dress/lagoon_v8.json; reef cells load by default from res://assets/world/reef/cells_lagoon_v8
  with the lib res://assets/world/reef/lib_v8e (only with that manifest). Old look: AO_DRESS=res://world_dress/lagoon_keyframe.json
  AO_REEF_DIR=off. coherence_shots follows AO_DRESS, else lagoon_v8.
- tests/test_v8_default.gd (D1-D4: default dress, cells present, every cell reference resolves, lib material; --fault plants a
  missing mesh) in run_all.sh. FALLBACK: main 0995612 (before this change).

## 0.6.0-dev (18 Dec 2026, aquarium sandbox round 6): tanks seen through real window optics; the gallery lit by its tanks
- Root of the glass artifacts (doubled edges, offset sheets, mirror blobs): the water volume looked up what lay behind the glass
  in the finished frame (screen-space refraction and mirror), wrong for anything off screen or hidden. Port view
  (look/port_view.gdshaderinc): in a windowed tank seen from air every lit vertex moves onto its air ray (exact flat-port solve,
  tools/probes/port_view_check.py) at its true water path; the water skips its lookups (AO_PORT_GEOM=0 = old path). Outside
  tanks POSITION is the plain transform, so the lagoon draws as before. POSITION is written on every path (a partial write
  collapsed every object outside a tank in the first build).
- WaterVolume window light (window_light_k): diffuse spots outside the pane on room layer 2 from the window's luminance x area.
- DressCell seat rays mask to layer 1 (static ground): a coral was seated on the manta blockout swimming over it.
- Aquarium profile round 6: great tank 26 x 6 x 20 m, gallery lit only by its tanks, great lamps x0.65 (near sand 86.8 -> 82.0 L*),
  display reef wall habitat with damsels and a wrasse, waterline behind the fascia, near-black walls; schools keep their record's
  home radius. Checks in sandboxes/aquarium/PASS.md round 6.

## 0.6.0-dev (18 Dec 2026, scene integrator): style A is the game default (Gary 18 Dec 17:08Z "Style A should be the default now")
- New adapters/godot/ao_style.gd (AoStyle.current()): the one place the game reads AO_STYLE. Unset = "nemo" (style A, baseline A35);
  AO_STYLE=off|none|legacy|today = the pre-flip look (what unset drew before); any other name passes through. The 12 game readers
  (world_root, mannequin, body_skin, mover_shade, grass_field, caustics_map, world_textures, fft_sea, creature_school_mesh,
  dress_cell, coherence_shots, aquarium_main) call it instead of OS.get_environment("AO_STYLE"). tests/test_ao_style_default.gd (+ planted fault) in run_all.
- FALLBACK: pre-flip main = a7ef8ed (AO_STYLE unset drew the old look there; on this tree use AO_STYLE=off).
- Offline asset builders (creatures/maker ao_style.py, tools/lagoon_dress kf_paint.py) are unchanged: unset still builds the base assets,
  AO_STYLE=nemo builds the style A set the game loads.

## 0.6.0-dev (14 Dec 2026, sand thread): shells lie on the finished ground (ShellBedView 0.2.0)
- Style A chain (A35 gate): two bright specks on the gate sill. Root: ShellBedView laid its tiles on the first physics frame,
  before GameRoot.seat_dress() seated the dressing and laid the sand skirts and banks (foot3 sill), so shells sat on the bare
  floor under them and poked through. Fix: GameRoot holds the shell beds until seat_dress() is done (ShellBedView.hold/release);
  AO_SHELL_HOLD=0 = as before, for pairs. A first idea (a settling rule rolling shells off convex highs) moved none and was dropped.

## 0.6.0-dev (14 Dec 2026, style A lever A8, WON blind A52 7.1 v 6.7 / 7.0 v 6.4): schools stack in depth in shallow water instead of lying in one flat sheet
- Root: the depth band (depth_lo off the floor, surface_clear under the surface, 2 BL soft edges) needs ~8-10 BL of water; the
  2.4 m lagoon is 4.7 trevally BL, so zlo > zhi and both edges became one stiff spring pressing every fish to a single height
  (flat floor: fish y p10-p90 0.02 m). The lead's G3 critics (both runs) named "one flat sheet at one height" the next fish hold.
- Fix (school_sim, every species): where the clearances take more than 45 % of the column, both shrink in proportion and the soft
  edges become a quarter of the band (band_fit, default on; golden traces keep abs_depth). New S29: 2.4 m water, 160 trevally:
  thickness 0.02 -> 0.44 m, nobody within 0.3 m of surface or floor; planted old band fails. The test sets band_fit through school_node.overrides.
## 0.6.0-dev (14 Dec 2026, style A round A7b, WON blind): a pale pectoral instead of a dark tick on every fish
- Lead's A31 hold: the pectoral was an identical dark tick on every fish ("a row of stamped commas"). fin_flank 0.5 (nemo fins):
  fins over the flank, ahead of the anal fin (fin_flank_x), take the flank's light in its tint. Blind A51 (clean shots 0.5.2):
  WON both label runs, 7.1 v 6.7 and 6.7 v 6.3; 0.26 % of the frame moved (fish only). School view vs A6b: C5px 2.10 -> 2.10 x.
- The shader also carries tone_spread (per-fish value, default 0 = off): A7a (diffuse only) measured a tie and is not on.

## 0.6.0-dev (14 Dec 2026, scene integrator): coherence_shots 0.5.2; movers' shadow scatter stays 0.4
- tools/coherence_shots.gd 0.5.2: AO_COH_VIEWS saves a subset but runs every view, so each view is shot at the full run's frame.
  Shader TIME (grass sway, caustics, swim waves) and the TAA jitter phase run on the frame count even while the game is paused; a
  gate,wide-only run differed from the full run on 24 % of the gate frame with no change. Pairs rendered from view subsets before
  this (school-only fish levers, scatter, tiny shells) compared frames shot at different moments.
- Scatter 0.4 -> 0.25 (look lever AO_SHADE_SCATTER) first won a subset-run pair, which the clock fault confounded; on full runs it
  moves 0.16 % of the school view (max 16 levels): tie by measurement, cost unchanged, so not adopted (default stays 0.4).

## 0.6.0-dev (14 Dec 2026, scene integrator): A35 stalked corals keep their grown seat
- world_dress/dress_cell.gd (surfaces thread 9c91a23): when a conformed skirt is laid and seated items follow it (A32 reseat), a
  STALKED piece (its foot, the verts within 3 cm of its lowest point, spans under 40 % of its plan) keeps its seat; wide pieces
  (stones, rubble, mounds) still bed in. On by default; AO_STALK_KEEP=0 turns it off for pairs.
- Blind: won player/key/gate/wide in both label runs vs A32 (school tie): the table coral keeps its flared foot meeting the
  bank instead of a pale peg sunk 5 cm into the sand. Record papers/process/coherence/style_a1/a48/critic_fable_a48_stalk_keep.md.
- A34 = girl suit A23 (main #344, critic_fable_a46_suit).

## 0.6.0-dev (14 Dec 2026, scene integrator): A33 movers' shadows by caster height on by default under style A
- adapters/godot/mover_shade.gd (look thread 9c65b50): MoverShade.ON is now on whenever AO_STYLE=nemo (AO_MOVER_SHADE=0 turns
  it off for pairs, =1 forces it on in any style). Movers (fish, the girl) stop casting into Godot's sun map; their shade is
  a soft pool whose darkness falls with caster height (look/mover_shade.gdshaderinc in sun_under, every receiver).
- Blind: mover shade vs M31 won player/key/wide/school in both label runs (gate tie): the stamped dash field and hard ring
  shadows under schools become a soft pool and tint; grounding kept by static contacts. Record
  papers/process/coherence/style_a1/a45/critic_fable_a45_mover_shade.md. Speed check skipped (Gary 14 Dec 14:36Z).
- Girl suit A23 (teal-slate, matte) reaches this branch from main (#344, won blind vs A32, critic_fable_a46_suit).

## 0.6.0-dev (14 Dec 2026, scene integrator): A32 foot3 sand bank (won blind vs foot2, both runs)
- world_dress/lagoon_keyframe.json 1.2.0: foot3 banks (surfaces b7e67e4): higher arch bank (h 0.34, w 1.7, reach 1.9 m) and
  Bommie_3 (h 0.30), the bank lowered under any roof (bank_soft 3); pieces SB_Skirt_0_v18c_bank_foot3 / SB_Skirt_3_bank_foot3
  in assets.lock. dress_cell: items seated on a conformed skirt follow its laid surface (reseat). export_pieces = the surfaces
  builder of fill3 / foot2 / foot3 (skirt_fill, bank_w / bank_reach / bank_soft per item).
- Blind: foot3 vs foot2+reseat won player/key/gate/wide in both label runs (school tie): foot2's arch stood on squared pillar
  feet over a dark undercut slot; foot3 buries them with a soft drift seam. Reseat alone vs A31 was a tie. Holds: dark lumpy
  gate sill, plain shaded bank face, the table coral's stalk foot buried by the reseat. Record
  papers/process/coherence/style_a1/a43/critic_fable_a43_foot3.md.

## 0.6.0-dev (14 Dec 2026, scene integrator): style A game baseline A31 lands in main (AO_STYLE=nemo)
- The style A blind chain (plans/look/STYLE_AB.md, A1..A31; each round won a label-swapped blind pair, records in
  papers/process/coherence/style_a1/) ran on the integrator's tree. Main already had most of it through the look, fish and
  sand PRs; this brings the rest, so AO_STYLE=nemo alone draws A31 (plus main's wet sand and glint fix, PR 340):
  - A29 warm palette table: STYLE_A_LUT = look/lut/style_a_v7c_warm.png (style_a_v7c.png = the table before).
  - A30 sand bank at the arch and Bommie_3 feet (foot2): world_dress/lagoon_keyframe.json 1.1.0 carries the foot2 banks,
    dress_cell lays conform skirts on the real floor at seat time; A21 fill3 skirts and A20 table v68 pieces now in assets.lock.
  - Style light law (look/style_light: nemo wrap 0.25) on ground and far seabed, sand skirts' contact shade (contact_k) and
    sediment skirt (look/sediment_skirt), coarse hard ground (G.rub), filtered patch edges, seagrass root dust, rock grain only
    where its features read, rock/coral bake tools (bake_surfaces, kf_paint, export_pieces skirts, coral_scene, rock_bommie).
  - GameRoot owns the seagrass field (adopt_grass), so shot tools draw the game's blades.
  - coherence_shots 0.5.1: AO_TAA=1 (TAA as on the Mac; every blind pair since A22), AO_AO.
  - v8 lagoon layout data v0.4.18 (corals on hard ground only, R16).
- Lost levers stay out (mirror soft/bare/contact, G3 grass, seam trial off by default). Default style (AO_STYLE unset) unchanged.

## 0.6.0-dev (14 Dec 2026, sand thread round 1): the sea floor is wet sand, not dry paint
- Gary 14 Dec 06:10Z "warmer ... inviting, alive and soft". The ground paint (BIBLE sand f0e1c0) is dry sand; under water the
  floor now takes the wet law (look/wet_ground.gdshaderinc, Lekner & Dorf 1988, a 0.48): ground_surface, the far sand tiers
  (seabed_surface sand_lock) and the far stand-in floor (water_far_sand), one switch AO_SAND_WET (global water_sand_wet, 1 on).
  Player view on A29: lit sand L* p50 80.2 -> 77.5, b* 13.0 -> 15.2, a* unchanged. Blind Fable pair vs A29: won both views.

## 0.6.0-dev (14 Dec 2026, sand thread): glint bug - far sand glints keep their grain's light
- Gary 14 Dec: big white dots over the far sand ("glint bugs"). Root: WorldSurface Glitter drew each glint as a 1-3 px dot
  lit the same at any distance (hot ones 100x the sand), so 10-25 m dots stayed white through the water haze and bloomed.
  Fix in the source (WorldSurface.ush master in the project files, regenerated): the grain's mirror light is fixed and spread
  over the dot's real ground area (GL_AREF = one dot at the 1.5 m hand-over), N grains per cell send N; ground_surface reads
  the energy (S.glint, S.ghot) instead of decoding it from the roughness pull. Player view: 25 dots gone (18 beyond 8 m),
  0 new. Picture plans/sand/glint_dots_fix_14dec.jpg; plan plans/sand/SAND_10.md.
## 0.6.0-dev (14 Dec 2026, fish thread): fixed school clock for cost lines
- FishSchool.restart(t, dt): the school starts again from its seed, as at _ready, and is stepped t s at a fixed dt (drawn each step).
- perf_runner --school-t S: at each station (after its teleport) every school restarts and steps S s, so the fish in view are the
  same in every run of a tree. Before, the schools ran on frame time from game start: A25 run twice moved keyframe_view's main
  triangles 878,387 -> 967,355 (+10 %) and crossed two cost-line bars on an unchanged tree. With --school-t 20, two runs of
  keyframe_view: 1,468,224 vs 1,466,709 triangles (0.1 %; the fish still swim during settle and measure).
- cost_line.sh 0.2.0 passes --school-t 20 by default (COSTLINE_SCHOOL_T=off = the old clock, to compare with a pre-0.2.0 base).
- S27 check (tests/test_school.gd): restart vs restart 0.0, restart vs a fresh school 0.0, planted step-on caught.
## 0.6.0-dev (13 Dec 2026, style A lever a2): fish under a table coral or the arch's lintel keep their depth
- Before: a fish's floor was the first face hit from 40 m ABOVE its home, so under a table plate or the arch's lintel that top face
  was its floor and the depth band lifted it into the underside (S25: 90 % of fish-steps under a plate pressed within 0.15 m of
  it; the swept guard kept them out of the rock, so they lay against it). After: the floor is the first face below the fish
  (env floor_below; school_node._floor_below tries the old ray first and casts from the fish only when that face is above it, so
  open-water fish are bit-identical). S25: 0 %.
- Moves the baseline's school 0 slightly (a few of its fish swim under kf_table_5): life_probe school view box 200-774 -> 198-776 px.

## 0.6.0-dev (14 Dec 2026, cost lever for a + b): fish too small on screen cast no shadow
- Cost line A24+A25 (lead, c900449): keyframe_view shadow tris 531k -> 653k (+23 %). school_node shadow_px 16: a fish under 16
  rendered px long (the lod_px measure) leaves the shadow proxy. Cloud perf runner, same checkout, 480x270: keyframe_view shadow
  tris 673,455 -> 421,169 (-37 %, below A23); main draws/tris unchanged (162 / 980,840); floor_look_down unchanged.
- Main draws (+17 / +22) are not touched: they are the wrasse's LOD0 surfaces in each pass plus the arch school's LOD2.

## 0.6.0-dev (13 Dec 2026, v8 second species): sergeant major (Abudefduf vaigiensis) shipped for the schools
- New export assets/creatures/abudefduf_vaigiensis (maker record damsel.json, body 0.11 m, LOD0 13.4k tris, 5 collision hulls,
  rig checks RG1-RG3 pass) and school record 'damsel' (20 fish, home 0.8 m, coat = record's yellow back + five bars under style A
  light terms: STAND-IN coat). S24 checks a group hangs over its coral. Not placed in lagoon_keyframe.json (the coherence lead
  places it in the v8 layout). Known maker gate gaps shared with the other finished fish: OP3, GP1, GP3, UJ1, MX1, SR1, P8; coat:
  the lower bar ends break into dots.

## 0.6.0-dev (13 Dec 2026, style A lever b): the hero wrasse drawn with its coat (no more white fish)
- Before: in PR 327's renders the hero wrasse was a flat pure-white silhouette (critics: "a missing material", odd one out, key and
  wide capped at 6). After: it draws its warm coat, lit like the trevally (key view crop, before/after in the PR).
- ROOT (two faults, one effect): (1) the project files store adds a C2PA provenance chunk (caBX, +5770 bytes, same pixels) to every
  PNG uploaded to it, so the far LOD atlas's lock md5 (taken from the maker's file) never matched and tools/fetch_assets.py refused
  it; (2) Godot's glTF importer links the far atlas (named in the material's extras, "beside the GLB") only if the PNG exists when
  the GLB is FIRST imported, and keeps that result. A ~50 px wrasse is drawn at LOD1, so it took the glTF default white albedo.
  Fixed where each starts: fetch_assets accepts a store PNG whose bytes minus caBX equal the lock md5 and writes the maker's bytes
  back (checked on all six caranx_melampygus_nemo and thalassoma_lunare atlases); fish/creature_school_mesh.gd loads the atlas the
  export names (alien_ocean.textures) whenever the import did not link one, and reports a named file that is missing.
- Same fault on any machine that imported caranx_melampygus_nemo before its atlas was fetched: its far fish drew untextured too.
  Where the import did link it, nothing changes (an imported texture is kept as it is).
- S23 (no white fish): every LOD surface of every shipped school asset and style candidate has a coat texture; fails on the old
  code (caranx_melampygus_nemo + thalassoma_lunare LOD1/LOD2), planted fault caught.
- lagoon_keyframe.json: school 3 = hero wrasse (count 1, home [0.15, 2.3, 0.4], tether 0.45 m, host kf_table_5; v8 fields round 2).
  Its coat is the record's warm round-6 coat under style A light terms: STAND-IN until a style A wrasse coat is grown.

## 0.6.0-dev (13 Dec 2026, style A lever a): a juvenile trevally school through the open arch (split from PR 327)
- Before (baseline A22): the key, wide and gate coherence views show no fish; the school view shows the two fixed trevally schools.
  After: 120 juvenile trevally (0.2 m) on a ~42 m loop through the gate and round BEHIND the arch, seen through the opening in key,
  wide and gate at the shot (life_probe t 6 s: key 58 of 120 seen at 13.6 m, wide 47 at 13.1 m, gate 63 at 10.7 m; school view: 46
  far fish at 18.7 m behind school 0). Schools 0 and 1 are the baseline's, bit for bit (life_probe numbers identical to A4 / PR 329:
  school camera pose, boxes, depths), so the school camera does not move. The lead's split of PR 327 (life round 2 lost key/wide/school
  on the white wrasse and school 0; the arch school won the gate): plans/look/v8_life/v8_schools_fields.md.
- M31 D11 lead path (core/m31_school/school_sim.gd): a few informed fish (Couzin et al. 2005) pursue a point travelling a closed path
  and ease their speed to keep with it; the rest only school; the home tether follows the travelling point. The school strings out
  behind its leaders and bends where the path turns (the comma). No path = no change (golden trace unchanged). S21 checks it.
- FishSchool: path, path_speed_m, path_phase_m, lead_frac, home_radius_m, curious, spawn_len_m, a per-species look (school_species.json
  'look', 'look_in_style'.<style> for a species without that style's export).
- Fish placement is ONE manifest field shared with the coherence tools' v8 layouts: the dress manifest's `schools` (TestLevel
  manifest_schools -> DressCell.school_configs). Each entry: home (required), frame ("world" = home in world metres; default the
  layout frame through DressCell.to_world), species, count, size (body m), seed, path (+ path_phase_m, path_speed_m, lead_frac), tether,
  curious, spawn_len_m, anchor + host (a hero's coral). No `schools` (or no manifest): the two trevally schools at the fixed homes.
- world_dress/lagoon_keyframe.json `schools`: 0 and 1 = the fixed homes (frame world, seeds 1 and 2, record count and tether); 2 = the
  arch school (seed 3). The hero wrasse is NOT in this lever (lever b: it renders flat white under AO_STYLE=nemo); its species record
  and export lock entries ride along unused.
- Not in this lever: the fish floor under overhangs (a school 0 fish under a table plate takes the plate's top for its floor) =
  its own lever (it moves school 0 slightly).
- tools/life_probe.gd: headless: fish per coherence camera (in frustum / seen past rock) at the shot's moment, a ray-cast depth
  picture per view with the fish on it, a layout-frame plan with rock at fish height and the school paths.
## 0.6.0-dev (12 Dec 2026, M31 D11 round 3): rock blocks the fish's sight of her
- school_sim world_queries (main thread): occ_rays (4) line-of-sight rays per actor per step from her to the next fish in
  turn, through the school's own segment_hit; a hit hides her from that fish's vision (lateral line and hearing still go
  round rock). Skipped for actors beyond any fish's sight. A 120-fish school is re-tested every second.
- Checks F14 (test ray hook: walled 0 % aware, open 100 %, 4 rays a step) and S28 (Jolt: the wall hides the school, no
  wall hides none; main thread +0.00 ms a frame, measured -0.004). S1-S19, monkeys, game root 4/4 at 30/60/120 pass.
- Cost review against main (coordinator ask): root tick no change (noise +-0.5 ms, both over 5 ms on the cloud CPU);
  schools' main thread S10 0.82 vs 0.87 ms; senses +0.24 ms per 120-fish step on the worker. A staggered sense update
  was tried and dropped (awareness jumped 0.33 a step, failing F7).

## 0.6.0-dev (12 Dec 2026, M31 D11 round 2): the fish see by the sky's light and hear her breath and splashes
- fish_senses.light_level: the sky clock's light on the sea (lux) down to the school (Beer-Lambert, Kd = a + bb at green,
  0.06 /m here) mapped over fish vision's 5 decades (starlight 0 .. 100 lux 1; full moon 0.25). game_root sets every
  school's sim.light each tick from the sky the last tick left (before: never set, so schools always saw as at noon,
  and the school's own night behaviour, dimmer neighbour vision and more wander, never ran).
- core/m31_school/girl_noise.gd: her noise from the game's own events: finning by speed, 125 dB while an exhale begun
  under water runs out (the breath clock's count, as bubbles.gd reads it), 150 dB held 0.3 s at each surface crossing
  (the swimmer's splash cooldown). game_root feeds it each tick (girl_noise_db).
- Checks F12, F13 (test_fish_senses.gd) and G11 (test_game_root.gd: all 4 cases pass at 30/60/120 fps, rates agree 0 cm).
- No lamp yet in the game (only the test level's AO_TEST_LAMP light): actor field "lamp" is ready for it.

## 0.6.0-dev (11 Dec 2026, M31 D11): fish notice the girl only through real senses
- New core/m31_school/fish_senses.gd: vision (sighting range 4.8 / c from the water's beam attenuation, her size, her
  motion, ambient light, her lamp, the 60 deg blind cone behind), lateral line (her moving water, 1.5 source lengths x
  cube root of speed, all round, dark too, nothing when she is still), hearing (20 log r spreading against a 95 dB
  threshold; hearing alone = alert 0.55, no flight; a +15 dB loud onset = Mauthner startle). Awareness per fish per actor
  rises to the strongest sense and fades over 4 s, same curve at any step size.
- school_sim.gd D10: every reaction to an actor (make way, curious circling, observer ring, ride escort, startles) is
  scaled by the fish's awareness (smoothstep 0.2-0.6); a startle needs awareness >= 0.5. Fish that have not sensed her
  learn of her only through the startle cascade. senses = false is the old omniscient school (S1 golden runs with it).
- game_root fauna phase: the player's view carries noise_db from her speed; schools get the lagoon's beam attenuation
  (0.086 /m, 56 m sighting range). Not yet wired: sky-clock light into sim.light, her lamp, exhale/splash events.
- Checks F1-F11 (SENSES_PASS.md, tests/test_fish_senses.gd, tests/run_fish_senses.sh); S9 rush wave reach median drops
  0.68 -> 0.50 (fish that have not sensed her no longer flee on their own; still passes).
## 0.6.0-dev (11 Dec 2026, sandboxes S1 round 1): the aquarium sandbox and the shared water volume + glass
- Gary 11 Dec (Proceed): small sandbox modules on the one game core, aquarium first. Plan + audit: project files
  plans/sandboxes/PLAN.md. sandboxes/README.md (rules), registry.json, sandbox_check.py (SB1 one-way references, SB2 no
  copied core code, SB3 each sandbox's test; warn until 18 Dec, self-test with planted faults). Nightly runs both.
- S1 aquarium (sandboxes/aquarium/: profile.json + tank.gd composition only): public-aquarium gallery, 12 x 6 x 5 m tank,
  15 cm acrylic window, trevally + lagoon baitfish schools in the tank. tests/run_aquarium.sh AQ1a-d at 30/60/120 fps;
  planted fault (tank walls without collision) caught. run_aquarium.command for the Mac.
- New shared pieces: WaterVolume (adapters/godot/water_volume.gd + look/water_volume.gdshader: enclosed water, WaterQuery
  shape, the lagoon's water model drawn between eye and scene, flat-port refraction, Fresnel, glass tint) and GlassPane
  (adapters/godot/glass_pane.gd + look/glass_pane.gdshader: acrylic / float glass reflection, edge colour by path length,
  collider).
- Roots fixed on the way: (1) a school's floor rays started 40 m above its home, so any roof over the water (the tank's
  room; a cave ceiling over a pool) read as the floor: they now start at most 0.5 m over the school's water
  (school_node.gd; run_school.sh still all green). (2) GameRoot schools take their own water_y (enclosed water).
  (3) The eye metered the sky even indoors (a night gallery opened to moonlight EV and the lit tank went white):
  WorldRoot/GameRoot interior_lux makes the eye meter the room. test_game_root 4/4 still pass.

## 0.6.0-dev (4 Dec 2026, M04 motion hybrid lever 4): the swim measured against people's underwater kick
- J71 swim calibration (tests/check_swim_calib.py + tools/mocap/swim.py): B101's cruise and sprint measured the way the
  swimming papers measure the dolphin kick (sources and bands: plans/girl_body/motion_hybrid/lever4/swim.md). Before: 14
  checks failed at every rate. After: all pass at 20 / 30 / 60 / 120 Hz. Planted fault swimcalib in run_all.
- body_rig "swim calib" block (off for thalassa_exact, goldens unchanged): people's beat (0.68 / 1.01 -> 1.34 / 2.02 Hz),
  the knee a pulse peaking 56-60 deg (was a 46 deg sine), a free body's recoil (the wave no longer hangs from a fixed
  neck: centre of mass heave 0.077 -> 0.023 body heights, the lag grows from the head), the ankle spring fed forward
  (SWIM_WAVE_DIRECT deleted), the fin by the beat, arms held back along the body while she travels (hands were under the
  chest all the time), a speed surge per kick (stand-in: it belongs in the motor).
- Fixed on the way: the breath lock never changed n from 3 kicks a stroke up; the body rode the motor's view bob, which
  runs on its own clock (new SwimmerLocomotion.get_kick_bob); the plank fault was caught by 0.2 mm (J20 trunk bend added).
- B110 off the KNOWN list. Open (swim.md 4): Strouhal and glide are the motor's (3.4 / 5.0 m/s, linear drag); knee range
  46-50 deg against people's 71-76 (no hyperextension); no film watched yet.

## 0.6.0-dev (4 Dec 2026, M04 motion hybrid lever 1): arms on time, measured against real people (CMU mocap)
- Gary 4 Dec: keep the procedural girl, add game-licensed mocap (approved hybrid); swimming must match land; judge the
  Overgrowth key-pose method. Plan + Fable critique: /mnt/project-files/plans/girl_body/motion_hybrid/PLAN.md.
- tools/mocap (new, portable): BVH reader, gait metrics (heel/toe contact, Froude-scaled speed and cadence, first-harmonic
  arm phase), compare table, CMU fetch, bands builder, self-test with planted faults. CMU data is free for commercial use.
- J70 gait calibration (tests/check_gait_calib.py + tests/data/gait_bands.json from 11 CMU walks and runs): B81's walk and
  run measured the same way as the mocap. Gated now: arm phase and arm swing size; the rest prints as INFO (next levers).
  Planted fault armlag in run_all.
- Before: the arm swung a third of a cycle late (walk lag 0.35, run 0.36; people ~0) and the walk swing was 3 deg (people
  5-10). Three roots, all fixed where they start: (1) the placer's arm swing spring chased a moving target as if it stood
  still: new BM.CritSpring3D.track (exact moving-goal spring, same result at 20 and 120 Hz) with the target's velocity fed
  forward; (2) _soft_arms pulled to the animated arm with no feed-forward (~65 deg late): the animated arm's velocity and
  acceleration now feed forward, the spring carries only jolts; (3) the swing was driven by the feet, and a swinging foot
  trails its thigh by 0.07 of a cycle (rig and CMU alike): the arm now swings against the solved thighs. Run arm
  amplitudes 0.65/0.85 rad were compensation for the lag: now 0.36/0.46 (CMU first harmonic 9-29 deg).
- After: walk lag -0.004, swing 7.7 deg; run lag 0.02, swing 20 deg; at 20/30/60/120 Hz. Body stress 112/113 at every
  rate (B110 known). Goldens unchanged (all of it off for thalassa_exact). Feed-forward only on a travelling gait (B15
  pushing on a steep ramp jittered the hands otherwise).
- Still out of the people bands (INFO): walk cadence/stride (short quick steps), foot pitch (no heel strike/push-off),
  pelvis bob and list, run elbows too open. Next lever: the foot rocker and real double support.
## 0.12.0-dev (5 Dec 2026, reef life 0.1.0 pilot): grown reef life on the Wall, streamed with its cell
- Port, not new rules: World Sketch's SurfGrow (settlement, stands, growth, crowding, death, cover caps; seat on the skin; L25
  standoff 1.24) now grows on the ground the game DRAWS (tools/reef/reef_skin.gd writes the live 2 m triangles), so no colony
  stands clear of it. The World Sketch wall sets were grown on rock meshes the game does not load (6 % of the Wall set within
  1 m of the game's ground), so they are regrown, not copied. Substrate record keeps sand bare (loose cover > 0.12 m).
- Meshes from the colony maker as it is (v28, Gary's 12 Nov regrown set), kind x tilt band (0/45/90) x 2 variants x its three
  detail levels (2.5k / 300 / 80-500 tris), grown on a tilted seat (tools/reef/bake_kinds.js).
- world_dress/reef_cell.gd: MultiMeshes per tier and mesh; a worker picks the instances each tier can show at the eye (size x
  distance: 6 r / 25 r / 70 r, at most 80 m) so the GPU is given only those; the shader draws each one exactly in its window
  and rides the ground's CDLOD morph (dy to the coarse ground per instance; TerrainCells.add_morph_material). Collision as data:
  hard colonies' own hulls, soft ones (fans, whips, black coral) as swim-through spheres, one 8 m chunk a frame.
- stream_loader 0.2.1: a cell's file part is instanced on a worker; .scn cells. GameRoot cells_dir = assets/world/reef/cells.
- Pilot cell 2,-2 (crest, face and foot of the Wall): 8,084 colonies, 15 kinds. tests/test_reef_cell.gd R1 seated (0 floating
  > 2 cm), R2 nothing drawn crosses, R6 worst view 84k drawn / 343k given / 58 calls, R7 0.4 ms to add, 1.7 MB, R8 collision
  (worst chunk 0.55 ms). Planted faults seat_up, no_standoff, no_pick all caught.

## 0.12.0-dev (4 Dec 2026, M12 streaming 0.2.0): the 4 x 4 km island world, streamed with no loading
- AO_WORLD=island: the eroded atoll (World Sketch erosion grids, island 600 m at 1 m + flank 3.2 km at 8 m, falling to the
  abyss past the flank) is one height record, core/world/world_height.gd; IslandTerrain now reads the same record.
- TerrainCells: three CDLOD tiers (live 64 m at 2 m with height-map collision, far 256 m at 8 m, horizon 1 km at 32 m over the
  whole world), each vertex carrying the coarser tier's height/normal/colour; the seabed shader morphs over a band so tiers
  meet on identical geometry (no skirts, no cracks). Holes by in-place index writes. Builds on WorkerThreadPool; the main
  thread adds cells within 0.8 ms. CellStreamer replans only after 2 m of travel (was every frame: 22-30 ms spikes).
- ROOT (core): a cell could sit in both the live and far sets (801 pops in the old route test). ROOT (seams): live reach +
  cell diagonal must stay inside the far morph band; far nodes are 256 m and setup refuses numbers that break it.
- Water reads the world record through a 16 m depth map (water_depth_map global, sea_bathy).
- Checks (tests/run_streaming.sh): S1 extent, S2 main-thread cost, S3 pop vs fog, S4 seams, S6 precision (no floating origin
  needed), S7 budget, island world in GameRoot, planted faults; S5 10-minute memory soak.

## 0.6.0-dev (28 Nov 2026, M04 limb reflexes 0.1): hands and feet that feel the world, under the one brain
- Gary 28 Nov: "add additional brains to hands and feet so everything moves more coherently and is context aware of the
  environment". Not more brains: reflexes under the one brain. core/m04_body/limb_reflex.gd: each hand and foot senses
  near it and answers quickly; character_brain.gd reflex_gate decides which may act, which hand leads, and holds them
  back. All of it is off when thalassa_exact is set (the rig never builds one): tests/test_golden_body.gd and
  test_golden_brain.gd output byte-identical to main.
- Hands: swim_touch (port of Thalassa character-brain.js 5., the tactile hand / glide-brush: probe out, ahead and down,
  notice -> reach -> rest -> withdraw -> cooldown, one hand with 5 cm hysteresis, none while spinning; the JS stopped
  8 % short of the surface, here the palm rests on it 5 mm off and stays where it touched); wall_touch at a stop or turn
  beside a wall; ceiling_brace under a ceiling within a forearm of her head (a guard while walking, the palm on it once
  she stops); balance (arms out as a drop from higher than a jump speeds up) and catch (arms forward-down on a landing
  over 4.2 m/s) on a fall; all invented but swim_touch (the JS 'ceiling_touch' brace mode gave the palm frame). Feet:
  fin_clear is body_rig swim_fold, published, not duplicated; toe_clear lifts a swing foot over a lip found anywhere on
  its remaining track (shore_leg); stumble when a swinging toe is caught in rock that rises above her stance floor, or
  she walks off an edge: both arms flick out. Always: the fend, a soft floor 4 mm off any surface beside the palm and
  fingers, smooth in the clearance.
- Arbitration: nothing while riding, seated, lying, an interact focus or the light button is held ("act", "interact",
  "button"), nor through the stroke's pull (hysteresis 0.28 / 0.40) or a spin; one hand leads (the one holding, else the
  nearer, 5 cm hysteresis), both only to break a fall; a hand at the far end of its reach hands over to the other when
  that one has the surface 10 cm nearer. Weights are critically damped springs capped at 5 /s and at the rate that keeps
  the hand under 1.6 m/s, sub-stepped at 120 Hz; a phase that starts between frames keeps its leftover time. The brain
  publishes reflex_glance_pos / w: the eyes go to what the hand is going for before it moves (eyes, then hand).
- ROOT (stress J3 at 20 Hz, B90): blending the hand in a straight line from a wall beside her to the stroke ahead ran it
  past the shoulder and the elbow swung 24 cm in a frame. The hand turns about the shoulder (direction slerped, reach
  eased) and the elbow is solved from where the reflex last had it, giving way to the animation's with the weight.
- ROOT (stress J5 at 120 Hz, B44): the first fend pushed at once and kicked the elbow 14 m/s; it is now the soft floor.
- FIX (B94, walking off a 1.3-1.6 m ledge): ground_follow snapped to a floor more than 1 m away while in the air (meant
  for a teleport): the pelvis fell 1.5 m in a tick. foot_placer's height chased the jump offset at 24/s, so a long fall
  hung 20 cm above the arc and the landing pulled it down 12 cm in a tick; on a drop (once 85 cm above the ground) 55 %
  of the arc's own step is carried (more kicked the knees at 120 Hz; jumps and step-offs are as before: B7, B38, B39).
- Stress (tests/test_body_stress.gd, header): J50 a touching palm within 2 cm of its surface, nothing of the hand, wrist
  or elbow inside rock; J51 weights in 0..1, rate-capped, no shake; J52 nothing while suppressed; J53 J11 on the
  reflexing hand; J54 expected reflexes by their time; J55 no toe or sole 5 mm into a lip; J56 (tests/compare_reflex.py)
  20 vs 120 Hz: the same reflexes, onsets within 0.15 s, landing within 3 cm. Blockout kit kinds swim_wall and lip. Cases
  B90 swim along a rock wall and hover by it, B91 seabed close, B92 walk to a wall, stop, turn along it (hand over L -> R),
  B93 low ceiling, B94 1.3 m ledge drop, B95 6 cm lip, B96 riding, B97 seated and lying under a bunk, B98 a toe catch put
  in mid-step on the lip. Planted faults --fault reflexpop (weights skip their spring), palm (palm 3 cm into the wall
  after the fend), leak (suppression ignored) caught; run_all runs B90-B98 at 20 and 120 Hz, J56 and the faults.
- Results: 110/110 at 30, 60 and 120 Hz; 108/110 at 20 Hz (B15 and B29, as on main); no case that passes on main fails.
  Palm off its surface while touching at most 6.6-8.4 mm (B90-B93, all rates); J56 worst onset 83 ms, worst landing
  2.6 cm. Films (close camera): wall-swim touch, wall stop, ceiling brace, hard landing.
- Open: a real toe catch is rare by design (the clearance lifts over 4-6 cm lips), so B98 puts the catch in; 7 cm and
  taller kerbs fail J5 / J7 at 30 and 120 Hz without reflexes too (foothold limits; RF_LIPS=1 runs them as B99);
  underwater the fogged wall gives no cue that the palm is on it; wall_touch reads a little stiff, she stops half a metre
  off and the arm is nearly straight; landing from 1.3 m the legs take up little; a balance-to-catch change shows the far
  hand passing the hip for about 0.1 s; J56 takes the nearer of the world and shoulder-relative landing because the walk
  itself stops up to 3 cm apart between rates.
## 0.6.0-dev (28 Nov 2026, M04 swim mix 0.1): flutter and dolphin kick mixed, drifting; ankles, feet and toes work
- Gary 28 Nov on the swim wave: "swimming: there needs to be a mixture of scissoring knees/ and undulating. need variance
  to sell the look. ankles, feet, toes, need movement too." Before (stress B20, main): whenever she travelled forward the
  legs kicked together (the right 0.30 rad behind), the same kick every time (scissor 154..193 mm peak to peak per kick);
  the ankle worked 23..42 deg off square to the shin (range 19-22, 1.1-1.3 rad after the knee's bend, on a fixed lag) and
  the toe bones never moved in the water (0 deg). All of the below is off when thalassa_exact is set:
  tests/test_golden_body.gd MATCH unchanged (worst 0.000051 m).
- body_rig.gd "swim mix" block. Mixer: swim_flut (0 dolphin: legs together, the whole body one wave .. 1 flutter:
  alternating, scissoring knees, 55 % of the body wave, the pelvis' roll, twist and sway back) wanders on three
  incommensurate sines (periods ~6-16 s) and leans with the context: sprint -0.46 (dolphin), slow (under 3 m/s) +0.30,
  turning +0.40, near the sand +0.30, gliding -0.30 (legs together), the breath +-0.06; soft ends (tanh) and a critically
  damped spring (half-life 0.8 s) carry it, so neither it nor its rate steps. The right leg's phase runs from 0.30 rad
  behind the left (each end wandering +-0.12 / +-0.22) to opposite it, eased so the dolphin's end stays nearly together.
  Flutter legs: thigh 0.30 rad (dolphin 0.36), knee give 0.66 (0.60), 3 cm wider apart. Variance on top: amplitude
  +-12 %, left / right balance +-7 %, knee give +-18 % per leg, the down-kick quicker than the recovery by 8..32 % of the
  phase, the kick's beat drifting +-0.30 rad within the breath lock's slack (the lock itself and rig.kick_phase are
  untouched, so the tempo still follows the stroke and the breath; a true tempo change would break the lock: open).
- Feet: the ankle is driven by the shin's swing rate (analytic, from the leg's wave): water on the foot points it past
  its glide angle in the down-kick and eases it on the way up, through the fin spring (softer in the stream, 30 / 7 against
  42 / 9.2), so the foot trails the shin like a fin. Pointed 0.20 further streaming (+0.26 gliding); the point limit opens
  from 0.96 to 1.20 rad of plantarflexion. Hovering, the ankles circle slowly (0.20 rad, ~0.26 Hz, each foot its own
  pace). Toes (skeleton ball bones): bent by the ankle's whip rate (0.16 s per rad/s: pointing fast the water bends them
  up, easing back they curl), a little curled in the stream, slow curls while she hovers; a critically damped spring
  (half-life 0.06 s), still within 6 cm of the sand. The B42 slab-edge rays also cover the toe corners of the sole plate
  (the further-pointed foot put one 12 mm into the slab for a tick at 30 Hz).
- After (same at 20 / 30 / 60 / 120 Hz to the degree): B100 48 s cruise: flutter share 0.39 +- 0.19 (0.07..0.78), rate at
  most 0.34 /s; scissor per kick 136..768 mm peak to peak; ankle 18..60 deg (range 39-42), pointing 1.68 rad of kick phase
  after the knee's bend; toes -23..+10 deg; pelvis wave 69 mm (was 83: the flutter's share), knee 14..49 deg, shin at
  most 42 deg off her trail. B101: hover ankle 14..40 deg, toes -22..-1; cruise flutter 0.27, sprint 0.12 (ankle 17..60,
  lags 2.05 rad, toes -25..+16), turn 0.61 (scissor 641..774 mm).
- Stress J20 reworked: each leg's joints are fitted against that leg's own kick phase (rig.swim_leg_ph); the right leg's
  hip-to-knee step is not judged (it drifts off the trunk's wave in a flutter); the "legs within 0.8 rad (not scissoring)"
  rule is gone. New J60 style blend varies (std >= 0.08, range >= 0.25 over a "mix" window) and never steps (rate <= 0.6 /s,
  its change <= 3 /s2); J61 measured scissor per kick drifts (widest >= 200 mm, narrowest <= 45 % of it); J62 ankle works
  >= 28 deg and lags the knee 0.3..2.8 rad; J63 toes >= 15 deg; J64 hovering ankle >= 6 and toes >= 5 deg; toe and foot tips
  pass J11 while swimming. New cases B100 long cruise (48 s), B101 hover > cruise > sprint > turn. Planted fault --fault
  stiffoot (ankles and toes frozen) caught by J62 J63 J64; run_all.sh runs it and B101 at 20 Hz. --legs films the close
  camera tight on the legs and feet at 720p. Results: 103/103 at 30, 60 and 120 Hz; 101/103 at 20 Hz, B15 (J6 knee in the
  60 deg ramp) and B29 (J11 sternum, J6 hand in the 0.8 m cave mouth) failing exactly as on main at 20 Hz.
- Open: the toe is one bone per foot on the stand-in, so no splay; tempo variance is held to a beat drift by the breath
  lock; the flutter's leg speeds up no further than the dolphin's (real flutters beat faster); B15 / B29 at 20 Hz (main's).

## 0.6.0-dev (28 Nov 2026, M04 elbows): no more noodle arms at low frame rates
- Gary 28 Nov on the Mac: "elbows are noodles now". FIX: a long frame is caught up in several rig steps, but the
  skeleton pass (follow-through, soft arms) ran once with the last step's dt, so at ~20 fps its springs saw a third of
  the time and read the shoulder's acceleration ~9x too hard: the forearms whipped, the elbow up to 79 deg off the
  120 Hz run. The skeleton pass gets the whole frame (its springs sub-step inside); B81 elbows at 20 vs 120 Hz now
  agree to 2.3 deg mean (were 14). The soft forearm is damped (spring 6.5 -> 9 rad/s, damping 0.45 -> 0.80): it trails
  the swing and settles without swinging back.
- Stress J36 (posture windows): walking elbow at most 60 deg, running at most 100, the running forearm swings at least
  30 deg fore-aft (a starved spring lags it to 16). run_all runs B81 at 20 Hz and the planted fault --fault noodle (the
  old dt) is caught. J35 bars eased for the damped arm: walking elbow closes to 22 deg (was 24), running past 70 (75),
  hand 2 cm above the hip (3).

## 0.6.0-dev (28 Nov 2026, M04 posture 0.1): one neutral standing pose; relaxed arms, head over the shoulders, a gentle S spine
- Gary 28 Nov: "elbow resting angles still awkward/unnatural", "can you improve the posture of the girl?". Measured first, on
  the skeleton that is drawn (tests/test_body_stress.gd _posture_measure), standing idle on main: elbow 40 deg, forearm 36 deg
  forward, palm centre 12.7 cm in front of the thigh's axis, palms turned 16 deg forward of the thigh (stand-in thumbs
  backwards), head pitched 22 deg up with the ear 4.7 cm behind the shoulder line, spine a plumb rod (chest 0, pelvis 0),
  knees 20 deg; after a walk she stood on in her last stride (feet 24 cm fore and aft, one knee 30 deg, pelvis 6 cm off the
  ankles). All of the below is off when thalassa_exact is set: tests/test_golden_body.gd MATCH unchanged (worst 0.000051 m),
  tests/test_golden_brain.gd MATCH (worst 3.89e-6).
- ROOT (head): the swim pose is solved every step, on land too, and shared the neck's yaw / pitch springs with the land pose;
  the two targets (prone: look up; standing: level) met half way, so on land the head sat tipped back 22 deg. The land pose
  has its own neck springs (solve_head lim.land), started from their targets when the land pose comes in.
- ROOT (elbow): shore_arm's angles (17-29 deg walking) went through a two-bone solve whose reach stops softly at 96 %, which
  no elbow under ~38 deg can pass; the girdle's re-solve stopped at 98.5 % and the soft arms' straight stop began at 26 deg.
  On land the arm is forward kinematics all the way (reach 99.95 %, girdle 99.9 %, soft stop at 2 deg easing in over 11);
  the limits are on the angles. Swimming and wading keep theirs.
- body_rig.gd posture block, NEUTRAL: the one neutral pose every land pose rests in. Arm: upper arm 1 deg behind plumb and
  8 deg out, elbow 17 deg, the forearm's bend a little across the body, palm to the thigh turned 17 deg behind. Standing
  still the arm hangs plumb whatever the trunk's lean (gravity) and takes the neutral's angles; the walk / run swing comes
  in on top with her speed (0.05-0.6 m/s) about the trunk's axis as before. The soft arms' 15 % pull goes to the same
  neutral on land (in the water it stays the floating one). Spine: pelvis to waist 4.6 deg forward (pelvis tipped, low back
  hollow), waist to chest 2.9 deg back, chest to neck root 4 deg back (chest carried open 3.5 deg), the neck set forward on
  it so the head balances; shoulders 6 mm back and 5 mm down. Knees: standing still the legs may stretch to 99.2 % of their
  length (was 98.5 %: the pelvis yield held every standing knee at 20 deg), hips 4 mm higher, eased out with speed, crouch
  and jumps. foot_placer.gd settle_idle: idle for 0.3-0.8 s, a foot more than 3.5 cm from its standing spot steps home (was
  22 cm). body_skin.gd: the stand-in's thumb was on the mirrored side of the hand.
- After (B80 idle stand, same at 30/60/120 Hz): elbow 17.1 deg (16.9-17.2), forearm 16 deg forward, palm centre 5.2 cm in
  front of the thigh's axis (3.7-6.6 with the hip shift) and 9.1 cm outside it, palm 15 deg behind the thigh's normal, thumb
  forward; ear 1.3 cm ahead of the shoulder line, head pitch 1 deg; shoulders 0.7 cm behind the upper spine, 8.0 cm under
  the neck's root; chest -3.5 deg, pelvis +4.6 deg; knees 15.6 deg (13.9-17.7 with the breath); feet 17.7 cm apart. After
  walk > stop the feet are home within 2 s (2-3 cm fore and aft, pelvis over the ankles). Walking: elbow 15-28 deg (was 32-46,
  the reach stop), hands by the thighs; running: elbow 27-96 deg (was 33-98), hand from 12 cm under the hip to 6 cm above it.
- Body stress J30..J35 (cases with "posture" windows; header): J30 resting elbow 10..22 deg, J31 hands by the thigh (0..9 cm
  ahead, 6..13 cm outside, palm -5..35 deg, thumb forward), J32 ear -1.5..3.5 cm from the shoulder line and head pitch within
  6 deg of the look, J33 no hunch (shoulders not ahead of the spine nor held up, chest open -9..-2 deg and never forward of
  plumb at rest, pelvis 2..9 deg), J34 knees 6..18 deg, feet 12..25 cm apart, pelvis within 3 cm of the ankles, J35 the swing
  keeps its character (walking elbow 10..50 deg closing past 24, running elbow past 75, hand above the hip and under the
  chest). New cases B80 idle stand, B81 walk > stop > run > stop; B1 and B60 carry rest windows too. Planted fault --fault
  slouch (posture off = main, bit for bit on B2) caught by J30 J31 J32 J33 J34; in run_all.sh. --front films the close
  camera from three-quarter front. Results (with main's rest and ride cases merged in): 94/94 at 30, 60 and 120 Hz; J11 worst 6 (B47 at 120 Hz, as on main), slide
  worst 6 / 11 / 17 mm (as on main).
- Open: the stand-in torso is a smooth loft, so the S curve reads faintly; walking the trunk stays near plumb (the gait's lean
  is 1.3 deg); J35 has no planted fault of its own; sit / sleep / ride poses do not use NEUTRAL yet (neutral_arm is there
  for them); a real hand mesh will need its roll checked against palm = -z, thumb = -side x.
## 0.6.0-dev (28 Nov 2026, M04 swim wave 0.1): swimming is one travelling wave, kicked from the hip
- Gary 28 Nov, after watching the swim: "swimming might have regressed. check. whole body should undulate, legs, hips
  should work more." Target: Abzu's diver and free-diver footage. All of it is off when thalassa_exact is set:
  tests/test_golden_body.gd MATCH unchanged (worst 0.000051 m).
- Regression check (stress B20, pre-breath 018278c against main, same at 30/60/120 Hz): the breath lock changed the kick's
  pace only (cruise 0.58 -> 0.66 Hz, sprint 1.05 -> 0.88 Hz: two kicks per stroke, the stroke one per breath); every
  amplitude, the hip range (51 deg) and the knee range (26..72 deg) were the same to the millimetre. The stiffness was
  already there: the torso swung +-9 cm at the pelvis but nearly as one piece about the neck, the legs scissored in
  antiphase with a 72 deg knee (one shin hanging), and the 3.4 m/s cruise sat 26 deg nose-up, because the body levelled
  in proportion to speed up to 4.7 m/s (B20 commands a level cruise: forward only, pitch 0).
- Swim wave (body_rig.gd, "swim wave" blocks): each segment's angle off the body axis is a sine of the kick phase, later
  and larger down the chain: chest 0.08 rad, waist 0.22 (0.85 rad later), pelvis 0.40 (1.70), thigh 0.36 (2.20), the knee
  giving 0.22..0.82 rad 1.30 rad after the thigh (so the shin lags and swings wider, and the leg straightens through the
  down-kick), the foot pointing hardest 1.70 rad after the thigh. Angles of fixed-length segments: a bend, never a
  stretch (J2 unchanged). Amplitude x 0.60..1.0 with the stroke, x 1.18 in the sprint (the knee's give does not grow),
  x 0.30 gliding, x 0.22 hovering, x 0.65..0.75 near the sand with the legs held 0.16 rad higher.
- Kick: legs together (a dolphin kick, the right leg 0.30 rad behind the left so it reads as two legs) whenever she
  travels forward (swim_dol, in from 0.5 to 1.1 m/s); hovering, treading, backing up and wading keep Thalassa's
  alternating scull. Chosen over a flutter because a flutter's body answer is a roll and a twist, not a wave along the
  spine: only with the legs together does the pelvis' tilt run on into the thighs, shins and feet as one wave, which is
  what Abzu's diver and a free-diver read as. The pelvis hardly rolls or twists in it (x 0.25). The wave's ankle path
  goes 85 % past the leg spring (per-axis, it lagged reach and swing differently at the kick's pace and locked the knee);
  the spring's soft limits and the leg solver's reach and hip-extension limits open with swim_dol (straight leg, a real
  up-kick, both legs trailing to the outside of a turn together).
- Cruise pitch: the body levels as soon as she travels forward (full by 1.6 m/s), not in proportion to speed; not while
  wading nor in water she can nearly stand in (the walk blend is tuned on Thalassa's pose).
- Measured (B20 at 60 Hz, before -> after; 30 and 120 Hz agree within 1 %): cruise pitch over her travel 26 -> 5 deg;
  amplitude toward her back, cruise: chest 13 -> 8 mm, waist 48 -> 41, pelvis 90 -> 83, ankles 192/286 -> 241/259, toes
  261/352 -> 277/300; sprint: pelvis 126 -> 111, toes 221/463 -> 346/370. Lag from the chest (rad of kick phase), cruise,
  waist / pelvis / knee / ankle / toe: left 0.51 1.02 2.08 2.93 2.97, right 0.51 1.02 0.23 0.03 -0.06 (the legs
  opposite, no wave) -> left 0.66 1.26 1.80 2.30 2.47, right 0.66 1.26 2.09 2.61 2.78. Hip against the body axis 1..52 ->
  -7..30 deg cruise, -11..39 sprint (it extends now); knee 26..72 -> 14..44 cruise, 14..49 sprint; worst shin off her
  trail 46 -> 39 deg. World jerk p95: B20 601 -> 290 m/s3, B28 (tube) 4917 -> 719, B30 (along the sand) 2999 -> 220.
- FIX (stress B30): the seabed ankle lift shortened the leg's reach in one tick as the lift passed 2 mm (2-3 cm of
  ankle with a straighter leg, twice a kick); eased in over 4 cm of lift.
- Stress: J20 swim wave (fit of every joint's offset against the kick phase; lag must grow at every step chest to toe
  on both legs, pelvis >= 2 x chest, toes >= 2.5 x pelvis, head <= 15 mm, hip range >= 30 deg, knee <= 60 deg, no shin
  over 60 deg off her trail for 0.1 s, body within 14 deg of her travel, legs within 0.8 rad of each other; hover and
  rest <= 0.5 x the cruise), on B20 and new B70 (hover, cruise, sprint, rest, cruise in a turn) and B71 (slow paddle,
  dive and climb); reported on B21, B28, B30. Planted fault --fault plank (torso wave off) is caught (run_all.sh).
- Open: the sprint kick is 0.88 Hz (1.05 before the breath lock; the lock offers 0.88 or 1.32); the arms still scull under
  the chest in the cruise and sprint (Abzu's diver holds them back); the mannequin draws the waist as one straight piece,
  so the films understate the torso's bend (the skinned body's spine spline shows it); in 2.2 rad/s turns the knee
  reaches 57 deg and a shin 64 deg off her trail (reported, not gated).
## 0.6.0-dev (28 Nov 2026, M04 head 0.1): eyes that lead, blinks, a jaw and a two-bone neck
- Gary 28 Nov: "Head also needs an upgrade." Skeleton 22 -> 28 bones (body_rig.gd _head_upgrade, skeleton only, built
  after the breath, follow-through and soft arms from the final chest, skull base and head): the neck is neck_lower
  (carries the tilt: 50 % of the head's swing, 20 % of its turn) and neck_upper (nod and turn: 85 % / 75 %), two 40 mm
  segments from 45 mm above spine_03 to the skull base, which stays where it was (head position, feet and contacts
  unchanged); eye_l / eye_r, lid_l / lid_r (upper lids) and jaw. Thalassa has no eye, blink or jaw code to port; this is
  new. All of it is off when thalassa_exact is set: tests/test_golden_body.gd MATCH unchanged (worst 0.000051 m),
  tests/test_golden_brain.gd MATCH (worst 3.89e-6).
- Gaze chain (eyes, then head, then chest): the brain now reports the eyes' goal (character_brain.gd gazeGoalWorld /
  gazeGoalPos: where she means to look, before its gaze spring and glance blend, held in the neck's reach + 0.55 rad, and
  on one side for a thing right behind her). The eyes take it at once with a saccade (min-jerk, 20-55 ms by amplitude,
  18 ms + 1.1 ms/deg, at least 160 ms apart, triggered 2 deg off), pursue a goal that moves smoothly (its low-passed turn
  rate up to 2.2 rad/s carried, the rest closed with a 60 ms spring) and hold the fixation in the world against every
  head bob; soft limits +-35 deg yaw / +-25 deg pitch (linear to 80 %, then saturating); near goals converge the eyes
  (vergence eased in dioptres, 0.10 s). The head follows the brain's gaze spring (neck half-life 0.1-0.24 s), the chest
  last (curiosity torso yaw, 0.68 s). Micro-saccades while fixating: every 0.8-2.0 s, 0.26-0.46 deg, 22 ms, each back
  toward the centre of the last.
- Blinks: every 2-6 s at rest (x0.5 at full exertion), early on the start of an exhale when one is due within 0.9 s, and
  with 70 % of the gaze shifts over 17 deg; 50 ms close (eases in), 10 ms shut, 90 ms open (eases out), at least 0.6 s
  apart. The upper lid's edge rides 85 % of its eye's pitch (follows the eye down) with a 22 ms lag.
- Jaw: closed under water; above it opens with exertion (mouth breathing from ~30 %, smoothstep to 85 %), wider on the
  inhale, up to 0.13 rad, through a critically damped spring (0.16 s), never popping.
- Soft neck limits (solve_head, off exact): the head's yaw / pitch goal saturates smoothly past 75 % of its range
  (tanh knee) instead of the clamp and the elliptical cut, so the head slows into its limits.
- FIX (found writing the gaze checks): on land the swim pose is solved every tick before the walk pose and both stepped
  the same neck springs (as the JS does), so the swim solve's prone look-ahead pulled the walk's: standing still she
  looked 23 deg up (neck pitch 0.40 with a level gaze). Off exact the walk solve has its own springs; standing she now
  looks where her gaze is. J9 head rate max: B45 2.58 -> 1.89 rad/s, B46 3.30 -> 2.08.
- Stand-in (body_skin.gd): two neck bones in the neck loft; eye spheres with the pole at the pupil (sclera, blue-grey
  iris, dark pupil as clean circles), upper lids as shells round each eye with a lash line, fixed lower lids, the brow band
  moved above the eyes, a mouth whose lower half rides the jaw and a chin on the jaw. Body stress --head films: the
  camera is 0.8 m from her face at 720p (was 2.3 m), a fill light from the camera's side, cyan rays where each eye looks
  beside the yellow brain gaze, eye angles / blink / jaw on the label.
- Body stress J40 eyes (limits +0.6 deg, socket 0.5 mm, each eye's world direction through J11 while it is free of its
  limit; pinned it rides the head, whose facing J11 checks), J41 lead (on every saccade over 8.6 deg the eyes make 80 % of
  their move before the head makes half of its own), J42 blinks and lids (duration 80-220 ms, starts 0.55-6.3 s apart,
  lid concentric and between its stops, never under -0.40 rad open, at the closed edge when shut), J43 jaw (0..0.13 rad,
  <= 1.2 rad/s, closed after 1 s under water), J44 neck (28 bones, both segments 40 mm +-0.5, neck_upper ending <= 2 cm
  from the head). New cases B63 fast look-around with targets at +-150 deg (8/8 shifts led by the eyes, 6 blinks with
  them), B64 near object (vergence 0.34 rad at 0.32 m, 0.018 far), B65 rest > sprint > rest (blinks 15 -> 20 /min, jaw
  0.094 rad after the sprint, 0 at rest), B66 swim prone looking up and down (jaw shut under water), B67 30 s stare
  (20 micro-saccades, no saccade, eyes within 0.007 rad of the target). Planted fault --fault eyelimit (eyes without
  limits) caught by J40; in run_all.sh. Results (merged with rest and ride): 97/97 at 30, 60 and 120 Hz; J11 worst 5.
- Open (found, not changed here): _skeleton runs once per update_swim with the last sub-step's dt, so at 30 Hz (two 1/60
  sub-steps) the follow-through, girdle and soft-arm springs see half the frame's time (and the follow-through twice the
  pelvis speed); the head's clocks take the whole frame. No lower-lid motion, brows or speech; the eyes are pinned at
  their limit (riding the head) for targets behind her until the head turns, by design.

## 0.6.0-dev (28 Nov 2026, water surface: the waterline per pixel at the lens, from the Unreal tank)
- Gary 28 Nov: "under water to over water transitions ... not great/responsive", "cant you check ue5 open water code?".
  The tank's eye test matched ours (the live wave at the camera); its per-pixel waterline (M_PP_OO_Waterline,
  WATERLINE_HLSL) was missing. look/underwater_view 0.5.0: each pixel's point on the lens is under or over the wave there
  (FFT height, sideways push undone), so the water's haze splits along the real wave line (main drew the floor dry under
  a crest while the eye counted as over). NEW look/waterline_post.glsl + adapters/godot/waterline_effect.gd (compositor,
  after the transparent pass, before AgX): the film along the line (drag, blur across, wobble, dark foot, pale rim), only
  within 2 Hs + 1 m of the still level. Stress shots: surface_shots AO_SEA=Bn o6/o7 (the lens half in the waves).

## 0.6.0-dev (28 Nov 2026, water surface: refraction as one bent-ray march; bodies above the water seen from below)
- Gary 28 Nov: "water surface refraction wobble. it should be a root fix, physically correct for all object underwater.
  not just a patch fix for player model." look/sea_top 0.9.0: the refracted ray is marched through the screen's depth
  (NEW look/sea_march.gdshaderinc: affine clip-space ray, jittered steps scaled by screen span, crossing halved, a hit
  only where the gap closes) to whatever it meets, every object alike. Replaces 0.7.0's straight-depth shift, 0.8.1's
  nearer-sample refusal and 0.8.2's movers-only wiggle. Misses: the floor map marched as a heightfield (the damped fixed
  point collapsed at walls), or the hidden side of a static rock. sea_body_veil default 1 (the true path).
- Gary 28 Nov playtest 3: "from underwater, body turns invisible when breached." look/sea_under 0.4.0 reads the scene
  behind it: inside Snell's window the same march finds what stands above the water. Now in the transparent pass after
  the underwater view (render_priority 1), adding the eye's water path + god rays itself (globals sea_eye_wave, sea_god
  from WorldRoot; keep in step with underwater_view's ray-on-geometry branch). sea_under_ghost art lever, 0 = physical.
- Stress shots: tools/surface_shots.gd AO_BREACH (b1-b4, bodies breaking the surface from below), AO_SHADE (k1-k5,
  fish and hull shadows on swimmers under water: they cast).

## 0.6.0-dev (28 Nov 2026, M34 bubbles 0.1): air bubbles under water, Thalassa's sources with the Unreal bubbles v4 look
- Gary 28 Nov: "bubbles: port thalassa's bubbles code, improve as you see fit. for the look, use pre-godot ue5 existing
  work." Sources PORTED from Thalassa v20.19 (style/particles.js, style/runtime.js spawnBubble sites) as a GameRoot plug
  (adapters/godot/bubbles.gd, GameRoot.bubbles_on): exhale on the breath master clock (PR #153 hook underwater_exhales;
  the air follows the fall of breathSignal, ~23 bubbles an exhale at rest, more and bigger with exertion, nose 65 % with a
  down-forward jet, mouth, an onset blurp); kick burst + sprint trail at her feet (35 % when deep); plunge (25-70 dragged
  down, swimmer on_splash hook) and surfacing; blockout dolphin blowhole streams and humpback bubble blasts;
  emit()/emit_burst() for later sources (vents, pearling, the sub). Fish and turtles blow none (real).
- Motion (core/m34_bubbles/bubble_motion.gd, mirrored in the shader): closed-form in age, so it cannot jitter at any
  frame or tick rate: coated-seawater rise table, exhaled-jet settling (STAND-IN for a missing water-jet flow, logged),
  riding the shared water drift (motes) + 4 Kolmogorov eddies integrated along the path, wake zigzag/spiral above Re 275,
  growth with ascent, soft landing under its cap (surface, or a ceiling found by a ray) then a dwell and a pop. Births are
  spread over their tick (no banding at 30 Hz).
- Look (look/bubble.gdshader, from bubbles v4 M_SL_Bubble / look_v4 optics.py): per-pixel exact ray through the bubble,
  Fresnel + total internal reflection (silver rim), two refractions, lit by the water's own light field (w_glow, Snell's
  window, the sand, the refracted sun); Moore / Wellek flattening, let-go ring, wobble over 2 mm averaged over 1/60 s;
  NEW: big bubbles are spherical caps (dome over a flatter base); sub-pixel bubbles keep their energy (no twinkle).
- tests/test_bubbles.gd (tests/run_bubbles.sh): B1-B9 pass at 30/60/120 fps and 30/120 Hz tick; planted hop caught.

## 0.6.0-dev (28 Nov 2026, M04 breath 0.1): breath as the master clock: the body breathes, strokes and glances keep its time
- Gary 28 Nov: "Breath is also important. make sure everything syncs to the breath." The brain's breath phase
  (character_brain.gd) is now the one clock the body's secondary motion locks to. All of it is off when thalassa_exact is
  set: tests/test_golden_body.gd MATCH unchanged (worst 0.000051 m), tests/test_golden_brain.gd MATCH (worst 3.89e-6).
- Breathing body (body_rig.gd _breath_body, skeleton only like the follow-through; body_skin.gd applies the chest bone
  scale): on the inhale the thoracic spine extends 0.57 deg (prone 0.34) about spine_02 and the chest lifts 2 mm (prone
  1 mm), the chest opens 1.2 % across / 2.8 % front to back (ribs 0.6 x that), the belly fills 2 %, the clavicles lift the
  shoulders 3 mm (prone 1.8) with the arms carried, the head counters the chest's tilt and nods 0.23 deg more. Depth
  follows the brain's breath amplitude (1 at rest to ~2.1 x at full exertion). Sternum: 2.9 mm at rest standing and
  hovering, 5.0 mm standing after a run, 5.5 mm hovering after a sprint. Swimming, the buoyant body pitch bob (was
  sin(0.55 t)) rides the breath: the chest rises on the inhale; the chest matrix's breath scale uses the brain's breath
  (was the rig's own 0.21 Hz clock).
- Sync: the stroke's pull falls as the exhale begins and the kick's beat on the stroke (_breath_lock): the stroke's rate
  goes to N x the breath's frequency (N whole, or 1/2 while she pants at rest after a sprint) less 0.35 turn/s per turn
  of phase error, held within +-60 % idle .. +-20 % at full stroke and eased in at 2/s, so the phase never steps; the
  kick locks to the stroke the same way (N ~2 at every pace). The time-based tempo wobbles (sin 0.48 t, 0.41 t) give way to
  it. The brain draws the breath's frequency to a whole fraction of the cadence (stroke frequency swimming, steps on land
  from the foot placer's step count above 0.35 m/s), within -15 % / +18 % of what effort asks, N picked from where effort is
  taking the breath with hysteresis; frequency only, through the breath's own spring. The idle swim roll sways one way per
  breath (two-breath period, four for the drift). A free look (not the camera's intent, not a sound) starts as the breath
  turns (top of the inhale or its start) and waits at most half a breath (2.5 s cap); intent and sound turns are not held.
  Land idle weight shift and glances were already on breath inflections (Thalassa).
- Hooks: brain_out.exhaleStart / inhaleStart (true on the step the phase crosses), exhaleCount (only grows), focusStartKind,
  breathLockN / breathLockW; body_rig.underwater_exhales and exhale_underwater (head 5 cm under the surface; counts every
  sub-step) and brain_out.exhaleUnderwater for bubbles.
- FIX (stress J2, B18 at 60/120 Hz once the stroke followed the breath): blend_swim_walk lerped two rigid spines and
  shortened pelvis-waist up to 22 %; the waist is re-placed so both segments keep their length (no side flip near straight).
- FIX (stress B42 at 30 Hz, found once the kick followed the breath): rising past a slab edge at 4 m/s a trailing ankle sat
  inside the slab, where the toe/heel rays start in rock; rays from the hip to the ankle and sole plate bring it back out.
- Body stress J13 (every case): breath clock (cycles + phase) never backwards nor over 0.6 Hz, stroke / kick phase rates in
  0..14 rad/s, the skeleton's sternum, shoulders and head facing pass J11. New cases: B60 long idle stand among still
  things (rest depth, free looks on the breath 5/5), B61 swim hover > cruise > sprint > rest (depth rest / exertion, stroke
  within 0.10 turn of its beat on the breath and kick 0.065 of the stroke in the cruise, sprint and rest windows), B62
  walk > run > stop (steps per breath 10.0 / 8.0 against N 10 / 8, depth after the run). Planted fault --fault breathjump
  (phase skips 0.35 cycle) caught by J9 and J13; in run_all.sh. Results: 52/52 at 30, 60 and 120 Hz; J11 worst 6 (B15 at
  120 Hz, as on main), else <= 5.
- Open: no land gait phase lock (the breath matches the step frequency, not the footfall); bubbles themselves; the brain's
  ping-pong rule fails a long idle stand in the "senses" world where the camera sweeps (circler > ahead > sound > circler by
  camera intent), with or without the breath gate (found writing B60, which now uses still things instead).

## 0.6.0-dev (28 Nov 2026, M04 brain port step 1): the character brain and her senses, breath outputs ready
- Gary 28 Nov: port brain and sense organs from Thalassa, everything synced to the breath. Step 1: the brain and its sense
  input. core/m04_body/character_brain.gd is a port of Thalassa v20.19 core/character-brain.js: point-of-interest scoring
  and focus (dwell, cooldowns, glances), sound events with their head turns, intent focus from the camera, curiosity torso
  yaw, idle hip shift, anticipation lean, swim hand touch (queryNearestSurface) and the breath oscillator (phase, signal,
  centred, rate, amp, cycle, inflection). Golden trace tests/golden/brain_v20_19.json (brain_trace.mjs, 5 scenes x 25 s):
  tests/test_golden_brain.gd MATCH, worst 3.9e-6; planted fault caught. Left out (we have none): ship and hull line of sight,
  deck touch, vessel POIs, KORA's locked target.
- Upgrades, off when body_rig.thalassa_exact is set (the golden body test keeps the quiet brain there, unchanged):
  breath follows effort (stroke and sprint while swimming, speed and airborne on land), exertion rising over 2.5 s and
  settling over 9 s, so breath rate and depth climb with work and ease back; a glance or sound turn only targets what is
  inside the head's reach (yaw 0.92 rad, pitch by swim or walk frame), so a sound behind her no longer drags the gaze 2.8 rad
  off and resets the gaze spring; an intent switch cannot cut a sound turn younger than 0.85 s.
- core/m04_body/sense_context.gd (from style/runtime-senses.js getCharacterSenseContext): registry actors (grid query every
  12 ticks, nearest 10, live positions each tick), each fish school as its centre plus its closest fish, the place's rock and
  coral heads as landmarks, nearest 16 kept; line of sight is one ray per POI stopping short of its radius, cached 6 ticks,
  at most 4 new rays a tick. adapters/godot/brain_senses.gd gathers these in the game (Jolt rays with her body excluded);
  game_root.gd hands it to the girl. Game root tick means at 60 Hz: R1 3.40, R2 4.16, R3 3.75, R4 3.94 ms (main 3.52 /
  4.24 / 3.64 / 4.07).
- body_rig.gd: the brain is stepped once per tick (the swim step reuses the walk step's result while walking), and the rig
  passes its own line of sight and effort. FIX: the swim-to-walk handover slerps the chest and pelvis bases (was a 0.1 rad
  chest jump the live brain's gaze exposed). FIX: a stepping foot eases into its reach clamp over the first quarter of the
  step (B14 at 120 Hz popped 14.6 m/s once the breath hip bob moved the pelvis).
- Body stress: B45 (pool swim with POIs, a hidden vent, an orbiting fish, sounds, effort bursts) and B46 (blockout "senses"
  kind, POIs from BlockoutKit.pois) check J9: gaze within 0.10 rad of reach (swim: 1.0 rad off the look), head rate under
  4 rad/s against the chest, no ping-pong within 4 s, focus gap under 0.5 s and sound gap under 4.6 s, no flicker under
  0.3 s, breath at most 0.6 Hz with signal under 2.5/s, amp under 1/s, rate under 1 rad/s^2, effort raising breath by 1.3x
  and settling. New J11 for every case: more than 6 reversals of 1 mm to 15 mm (0.2 deg for the gaze, 2 mm for breath) in
  0.5 s fails; on main at 30/60/120 Hz no case fails once steps over 15 mm are left to J5. With the brain the worst is B15 at
  120 Hz, 6 (at the limit: kneeR while she steps in place against the 60 deg ramp; the breath's 4.5 mm hip bob, which the
  quiet brain never moved, drives it; 2 with BS_QUIET=1), then B4 5. Planted fault --fault jitter (+-2 mm alternating)
  fails B24; in run_all.sh with the golden brain test and its fault. J9 head rate is now the angle the head sweeps in the
  chest frame (yaw / pitch deltas blew up swimming prone, where the head's forward nears the chest's up).
- Interact focus (for the player UI): brain.engage_objective_focus(label, target_pos = null, target_dir = null,
  hold_sec = 0.55), also ActorRig.engage_objective_focus; quiet brain has a no-op stub. Safe to call every tick: a repeat
  call for the same label refreshes the target and hold (the JS re-ran the whole engage and snapped the gaze springs to 0
  each call). Not exact: no spring snap on the first call, the target is held in the neck's reach, and the turn runs at
  0.30 s half-life with the normal neck (the 0.09 s / fast-neck turn stays for the jump arc and water transition: on a
  per-tick target 1.5 rad off it swung the head 8-10 rad/s). B45 and B46 engage a target every tick (B45 the circling
  fish, B46 the object behind her, then the one ahead).
- Open: no in-game sound sources yet (ActorRig.hear is the entry); the brain reads the registry and camera one tick old
  (player phase runs before the actors commit, as in Thalassa); breath drives no body motion beyond what Thalassa's rig did
  (next steps).

## 0.6.0-dev (28 Nov 2026, player UI): gamepad-playable test level: pause menu, interact, rumble, remap
- Gary 28 Nov 07:27Z: plan the player UI and controls port, gamepad first, test gamepad gameplay soon. Swim and camera on the
  pad were already ported (M01 input 0.1.0, Thalassa v20.19 input.js); this adds what the slice lacked.
- Pause menu (adapters/godot/ui/player_ui.gd PlayerUI 0.1.0): Options / Esc pauses the game clock; Resume, Options (look speed,
  invert Y, vibration on/off + strength), Controls (remap pad buttons; Create/PS refused, duplicates refused, reset), Test tools
  (opens the debug panel, which no longer sits on Options), Save issue report, Quit. Focus navigation on every pad: D-pad /
  left stick move, Cross-A confirms, Circle-B backs out (InputReader now adds the pad buttons to ui_accept / ui_cancel, which
  Godot ships with keys only). Resume waits for the confirm button's release so it never reaches the game as a jump.
- Interact (core/m33_interact/interact_picker.gd 0.1.0, port of Thalassa getInteractionPrompt + hud-overlay prompt timing):
  the camera picks the target (distance + view centre), hysteresis so a prompt never flickers (no jitter rule), tap or hold
  with a fill ring. Test level: hold Square / X / E 0.8 s beside a trevally school to take a DNA sample (toast).
- Prompt drawn beside the target in the world (Thalassa's bottom banner kept as prompt_style "banner"; a style choice), with
  Thalassa's button badges (adapters/godot/ui/glyph_badge.gd) for PlayStation, Xbox, Nintendo and keyboard, swapped by the
  last used device. Anchor follows through a critically damped spring at frame rate.
- Rumble (core/m01_input/haptics.gd 0.1.0): Thalassa playHaptic events and rules (pad only, 42 ms gap, 20-420 ms) for
  interact, hold ticks, sample done, flipper-kick burst, breach, splash, controller connected, menu moves; through
  Input.start_joy_vibration on the last used pad. R3 toggles first / third person.
- Controller loss pauses with "Controller disconnected. Reconnect it, then choose Resume."
- Checks: tests/test_player_ui.gd U0-U8 23/23 (in run_all.sh via tests/run_player_ui.sh); planted faults flicker and nolatch
  caught; test_input 16/16; test level checks unchanged.

## 0.6.0-dev (28 Nov 2026, blockout kit 0.2.0): rideable creature stand-ins that swim like their animal
- Gary 28 Nov 07:20Z: vary creature sizes and swimming motion for riding stress tests ("a dolphin swims differently from a
  whale"). blockout/blockout_species.gd: dolphin 2.6 m (up-down body wave, ~1 Hz), humpback 14 m (up-down, 0.24 Hz),
  whale shark 10 m (side-to-side, 0.24 Hz), manta 6 m span (wing flap, wave out along the span), turtle 1.1 m (flipper
  strokes), all scalable. Swim waves and grab slots from Thalassa v20.19 (wildlife-ecosystem.js getCreatureGripWorld,
  GPU modes 1 and 5): dolphin dorsal fin both flanks (palms 1.3 cm off the skin at any size), whale shark dorsal /
  pectorals / tail lobe, manta dorsal chevron, turtle front shell rim; humpback pectorals and hump. Each slot has
  hand_l, hand_r and body frames riding the swim wave. Rider 0.2.0 takes species + scale; the gym has a station each.
- tests/test_blockout.gd Y1: each species at 0.6-1.3x swims in its own plane, beats at its own frequency, holds its speed,
  every slot within a 1.38 m girl's reach; 81/81 at 30/60/120 Hz, rates agree 0.0 cm.

## 0.6.0-dev (28 Nov 2026, blockout kit): one grey test kit, grey mode in any level, the blockout gym
- Gary 28 Nov 06:50Z: blockouts are the standard for testing and fast iteration. blockout/blockout_kit.gd 0.1.0 is the one kit
  (24 kinds in metres: steps, stairs, ramps, slope across, ledge, drop, gaps, beams, grown rough field, walls, corner, low
  ceiling, mantle, ceiling slab, tubes, pools incl. 2.4 m lagoon depth, shore, stool, bench, bunk, ride, senses). Each kind
  returns its water env, named marker frames (-Z = facing), points of interest and the rider. tests/harness/test_worlds.gd is
  now a shim over it (same kinds and params), so the motor, camera and body stress tests run in the kit unchanged.
- blockout/blockout_rider.gd: a 2.5 m creature stand-in on a scripted loop (straight + dive, banked turn, straight + climb),
  pose a pure function of time; saddle, hand and foot frames, velocity. blockout/blockout_poi.gd: fixed, circling, behind, sound.
- Grey mode (blockout/grey_mode.gd, F7 in the game via GameRoot, AO_GREY=1): flat grey with a metre grid on every level mesh,
  collision untouched (checked shape by shape), particles hidden, originals restored.
- Blockout gym (blockout/blockout_gym.gd, AO_BLOCKOUT=1 or run_blockout.command; F6 next station): every station in one world,
  the blockout stress scene. tests/test_blockout.gd measures every kind with physics rays, checks the rider, senses and grey
  mode, and runs motor cases inside the gym: 72/72 at 30/60/120 fps and at a 30/120 Hz tick, rates agree to 0.0 cm, planted
  faults (seats 5 cm low, grey mode dropping collision) caught (tests/run_blockout.sh, in run_all.sh).

## 0.6.0-dev (28 Nov 2026, lagoon dressing): rock pieces re-exported with the warm sand film
- kf_paint's rock-foot sand film now uses the key frame warm sand #f0e1c0 (art bible audit, #213). The six rock pieces
  (SB_Bommie_0-4, SB_Bommie_0_v18c) re-exported and published; no other piece changed (byte-compared).

## 0.6.0-dev (28 Nov 2026, lagoon dressing): bank skirt edges under the sand
- AO thread: CORTAO (default since #149) drew a stair-step line on the sand left of the table coral: the outer edge of the patch
  rock's bank skirt (5 cm grid, 5 mm under a sand that undulates). Past the bank (0 beyond 0.45 m) the bank skirts now ramp down
  4 cm to their 0.6 m edge (SKIRT_EDGE_DROP), so the drawn sand covers the edge. SB_Skirt_4_bank and SB_Skirt_0_v18c re-exported;
  the AO/normal buffer at the key camera shows no line.

## 0.6.0-dev (28 Nov 2026, lagoon dressing): lighter coral rubble
- Test level thread: kf_coral_rubble was 462k tris, 94 MB (flat-shaded, unshared verts) with a full-detail concave copy as its
  collider (the second mesh seen on the Mac). Now one drawn mesh decimated to 80k tris (RUBBLE_TRIS), smooth by angle 40 deg so
  verts are shared, and a 6k-tri concave collider (RUBBLE_COL_TRIS): 2.5 MB. Key frame view unchanged by eye. Lagoon 1.82 -> 1.30 M tris.

## 0.6.0-dev (28 Nov 2026, lagoon dressing): the lagoon dressed like key frame v7c
- Target: key frame v7c (Gary approved 28 Nov 04:35Z, "Approve, keep A brightness"; papers/process/art_bible/style_level/keyframe/
  key_frame_v7.png, layout_v7.json). world_dress/lagoon_keyframe.json 1.0.0 is its layout: the v18c arch at (-2.9, 10.6) rot 5.18,
  the kit heads at their v7 places, a patch rock (SB_Bommie_4 s 0.9, sunk 0.5) under the table and boulder corals, five corals on
  their v7 spots, the meadow tiles, the v7 school volume (40 trevally) and the two swim lanes kept clear.
- Corals with "seat": "hard" rest on the rock under them, not the sand (v7 seat_z). Fix in DressCell.seat: the physics space still
  holds a body where it stood until the next physics step, so a coral seated on a rock moved in the same pass landed on the rock's
  old place (r10: table and boulder 0.18 m high). The move is added back for a vertical ray; test D6 covers it (13/13 pass).
- Sunk rocks get the v7 rig's sand bank (habitat.bank, h 0.12) as their own skirt piece (SB_Skirt_4_bank, "bank" in the manifest):
  without it the patch rock's wide foot stood over the sand as a pancake. Habitat outlines now come from each rock as placed
  (scale, sink), so the meadow cull and rubble see where it meets the sand.
- Coral rubble aprons: Debris Maker coral_apron.py v2 on coral_rubble_kit_v3, each piece resting on rock, bank or sand
  (kf_coral_rubble, one concave collision mesh).
- Lone seagrass tiles are placed, not kept: recentred on their spot as the rig's add_glb did (kf_<tile>_r), culled for their own
  place. Before, a lone tile stood at its meadow offset from its spot.
- Gate camera turned 10 deg left to frame the hole. Fable silhouette read on r12: narrow pass, placement within 5 px of v7 for the
  arch, far rocks, boulder, staghorn and brain coral; r13 then fixed the table foot (cap height, grey dome under it).
- Open (not in this change): the meadow reads thinner and stiffer than v7 (the rig bends every blade with kf_grass add_sway; the
  game meadow's sway and shoots belong to grass_field.gd), rubble scatter tighter than v7, the arch's flat plinth base and clean
  doorway (arch reshape deferred until the lighting work lands, Gary 28 Nov 01:58Z). Pieces: 29, 1.68 M tris, 437 hulls.

## 0.6.0-dev (28 Nov 2026, look thread): the GI forgets the old light after a jump in the hour
- Surface thread report: after the hour slider jumped noon -> 23:00 the lagoon stayed noon-lit (sand, fish blown-out cyan at
  night exposure). Reproduced (shot 09, AO_HOUR 12 then 23 six frames before the shot): frame mean 135/205/210; GI off 6/15/21.
  Cause: SDFGI keeps its probes' light over ~30 frames (light updates every 8). WorldRoot.apply now drops the cache when EV100
  jumps more than 3 stops: SDFGI off until two frames are drawn without it, then rebuilt from the new light (a toggle inside one
  frame is never drawn: tried, no effect). After: 6/15/21.

## 0.6.0-dev (28 Nov 2026, look thread): the sun under water is as wide as the waves make it
- Blind critique item 6 ("shadows razor-hard regardless of height"): the sun light had no angular size. Under water it is now
  the refracted disc (0.53 / 1.333 deg) widened by the waves' slope, each facet bending the beam by (1 - 1/1.333) x slope:
  WorldRoot.sea_rms_slope 0.06 (calm lagoon, the key frame rig's) -> 2.1 deg, so a shadow 3 m above the sand gets a ~11 cm
  penumbra while contact shadows stay crisp (table coral, 0.4 m: ~1.5 cm, no visible change). Above water: 0.53 deg.

## 0.6.0-dev (28 Nov 2026, look thread): clearer water, distance fades to blue
- Blind critique (Gemini + Fable, item 8): "fog is one teal colour". Checked with grey cards (tools/lagoon_shots.gd AO_FOG_CARDS=1,
  flat and standing at 3-15 m): the view path already loses each band at its own rate (scene x exp(-c L) + glow), but at
  Cdom 0.05 c = 0.37 / 0.090 / 0.087 per m: blue went as fast as green, so after red the distance settled on teal. Gary
  picked clearer water (card 28 Nov 03:03Z): cdom 0.015, clear-lagoon CDOM, far water and rock fade to blue, near sand unchanged.
  Standing faces read darker than sunlit sand by physics (no noon sun on them, sky + sand bounce only), so rock fades sooner.

## 0.6.0-dev (28 Nov 2026, look thread): the sky's share of the light matched to the key frame
- Measured: the Blender key frame rig rendered as sun-only and sky-only passes (keyframe/src/scene.py sky=0 / sun=0), Godot the
  same (AO_SDFGI_SKY=0 / AO_SUN=0), key frame camera. Sun pass (incl. bounce): shadow L* Blender 39.3, Godot 38.2 (match).
  Sky pass: 7 % of the light on the sand in the key frame, 11 % in Godot (WorldRoot numbers at 4 m, noon).
- Art lever WorldRoot.sky_fill_k (AO_SKY_FILL): share of the sky's light entering the water, scaling water_ek0, the ambient,
  the GI's water light field and the haze alike. Default 0.8: Gary picked between the key frame's 7 % (0.6) and physical (1.0) on 28 Nov 02:02Z. Shadow / rock / sand:
  51 / 49 / 74 -> 47 / 47 / 73 (key frame 44 / 41-43 / 78). Gary picks (card); 1.0 restores the physical share.
- Fix (surface thread report): above water SDFGI drew milky 3-6 m blotches on the sand seen through the surface. The GI's
  sky is now the water light field at any eye height, and above water the sun's light_indirect_energy is the share entering
  the water (Fresnel x refraction x attenuation at z_ref, 0.74 at noon). Test GI5/GI6.
- Key frame colour (Gary picked on the card, 28 Nov 01:52Z): sand #e3cca2..#f0e1c0 (BIBLE and the seabed sand lock; was
  #c8c4bb..#cdcac4), under-water camera balance UNDER_WHITE calm_lagoon = the key frame rig's diver gain 0.969/0.874/1.249
  (stand-in for an auto white balance on the water's cast), cdom 0.05. Key frame camera at sky 0.6: sand chroma 12 -> 5
  (key frame 6), sand L* 73 -> 75 (79).

## 0.6.0-dev (28 Nov 2026): lagoon dressing round 9, the layers linked
- World: Gary kept the arch's form (28 Nov 01:30Z), so the empty sand band under it is closed by composition. The key frame's
  massif was two kit heads stacked in depth (layout.json b0 at 4.7 m in front of b3 at 12.5 m), its foot overlapping the corals.
  Same relation here with the kit's own heads: SB_Bommie_0 at 7.6 m before the arch's left foot (x1.3, stem sunk 0.4 m, turned
  70 deg) and SB_Bommie_4 as a low boulder right of the gate (x0.6, sunk 0.15 m): mass heavy left, open right, gate clear.
  Fable r9 then r9b (equal mushrooms bracketing the gate read as kit stamping; fixed by unequal scale, sink and turn). Manifest 0.7.0.

## 0.6.0-dev (28 Nov 2026): the shared game root (M32)
- Game root thread: GameRoot (`adapters/godot/game_root.gd`, scene `scenes/game.tscn`) builds the world and its services and
  runs one tick order: clock, input, player, actors, fauna, plugs, camera, world. Ported from Thalassa v20.19
  style/runtime.js updateSimulation (fauna synced before anything reads them) and core/feature-mounts.js (FeatureMounts).
  New: SimClock (`core/world/sim_clock.gd`, the only game time, t = tick x dt), ActorRegistry
  (`core/m32_game/actor_registry.gd`, double-buffered, uniform grid, snapshot records for the fish schools, Thalassa POI
  records), ActorRig (`adapters/godot/actor_rig.gd`, motor + body rig + mannequin as motion_film wires them), GameServices.
  The tide now moves at the start of each tick, before the girl reads the water (was after, one tick late).
  Deviation D1: fauna read the player after she moves this tick (Thalassa: the pre-move position).
- M03 camera adapter 0.2.1: FIX against Thalassa's same-tick swimmer.applyLook: `integrate_look(dt, look)` lets the game
  root apply the look before the motor reads cam_yaw (was one tick late); tick() keeps integrating for callers that don't.
- Test: `tests/test_game_root.gd` + `tests/run_game_root.sh` (G1-G10 every tick, 30/60/120 fps, monkey runs, planted faults
  late_write / clock / grid). Film: `tools/game_film.gd`.
## 0.6.0-dev (28 Nov 2026, look thread): GI on by default, lit by the water's own light
- Root cause of the black fish under SDFGI: Godot's SDFGI ignores the environment's ambient colour; its escaping rays read the
  sky's radiance cubemap, which was the air above the water. Fix: under water, the sky shader's cubemap passes
  (look/sky.gdshader under_*, AT_CUBEMAP_PASS) draw the water's light field at z_ref: upper hemisphere Ek/pi (the sky's light
  through the water), lower hemisphere Eu/pi (the sand's bounce). Its irradiance on any normal is exactly w_fill(z_ref, up).
  Check (sun off, key frame camera): open sand L* 49.6 with SDFGI against 48.2 from the analytic fill. The fish is lit and shaded.
- SDFGI on by default (WorldRoot); AO_SDFGI=0 turns it off. The sea mesh, the underwater screen quad and the floor height pass
  are kept out of the GI (gi_mode disabled): they are light boundaries and screen passes, not solids.
- With SDFGI on, the seabed's albedo ratio is only the depth's own change (w_fill(z)/w_fill(z_ref), near 1): Godot's sky light
  is one field for the scene, with no water between it and a point off z_ref (stand-in for per-probe water depth; owner look thread).
- Art lever WorldRoot.gi_k (SDFGI energy, AO_GI_K): 1 = physical. Key frame camera, coral shadow / rock face / sunlit sand L*:
  GI off 50.2 / 48.5 / 74.8; gi_k 1.0 54.1 / 51.2 / 75.7 (the sand's real bounce lifts the shadows); 0.5 47.1 / 47.2 / 74.0;
  0.35 44.3 / 45.8 / 73.4 (key frame 43.8 / 41-43 / 78). Gary picks.
- Godot's sky-sourced ambient (no GI) read black in the same check, so without GI the ambient stays one colour as before.
- Test: tests/test_gi_light_field.gd (in run_all.sh) with a planted fault. Shot tool checks: AO_SDFGI_SKY, AO_SDFGI_OCC,
  AO_SDFGI_CELL, AO_SDFGI_BOUNCE, AO_SUN=0, AO_SKY_MODE, AO_GI_DEBUG. Occlusion and 0.1 m cells changed the shadow by <3 L*.
- Mac M1 cost of SDFGI not measured yet (Mac runs paused).

## 0.6.0-dev (28 Nov 2026): dressed-place cameras stand on the sand
- World: DressCell.seat() now also finds the sand under each manifest camera (at and look) and cam() returns their heights over it;
  `on_sand(v)` does the same for any key-frame point (the shot tool's hero fish). The key frame's heights (camera 1.05 m, look
  0.58 m) were over ITS sand (z 0); on the drawn floor, 0.17 m under the place's anchor, the camera stood 1.22 m up and the near
  corals sat ~7 % low in frame (Fable silhouette review r7c). Now table/brain tops within 2-3 % of the key frame. Test D5.

## 0.6.0-dev (28 Nov 2026): lagoon dressing round 7, silhouettes first
- Gary 27 Nov 18:42Z: silhouettes of all assets before detail. Measured against the key frame at its camera: the arch massif ran
  18-86 % of the frame width with its top cut off (key frame 5-63 %, top 11 % down) and the second head merged into it. The arch
  head is now turned 13 deg left about the camera and set back to 16 m, its yaw turned with it so the gate still faces the camera
  (gate camera, key_arch look and the lanes moved with it); the second head is 14 m out at x1.3. Now massif 1-58 %, second head
  72-87 % (key frame 73-88 %) with a clear gap. Manifest 0.6.0; dress_cell `with` takes a list.
- The v18c head gets a sand skirt (`SB_Skirt_0_v18c`): the key frame rig's habitat.bank (0.12 m against the foot, arch_set.sh),
  concave collision. Table coral saturation x1.2 (kf_family x1.7 read orange under the Godot light).
- Fable silhouette review r7c: second head and finger coral MATCH; massif extents fit but it reads as one flat slab (form);
  foreground corals sit ~7 % lower in frame than the key frame; hero fish form is the creature thread's.

## 0.6.0-dev (28 Nov 2026): the water's fill light can be occluded
- Engine: seabed_surface and ground_surface no longer add the water's fill (sky from above, sand bounce from below, through
  the depth) as unoccluded emission. It now goes through Godot's ambient path, so SSAO, SSIL, the material AO and any GI
  occlude and bounce it. Godot's ambient is one colour, so each pixel's fill colour and depth ride in ALBEDO as a ratio
  (`w_fill_ratio`, water_physics.gdshaderinc) and light() divides it back out. The sun and the light net are unchanged.
  Calibrated with SSAO and SSIL off: the same picture as before (mean 0.65 of 255). Key frame camera, SSAO + SSIL: coral
  shadow L* 52.9 -> 50.2, rock face 50.4 -> 48.5 (key frame 43.8 / 42.9). Switch: WorldRoot.fill_occluded (AO_FILL_AO=0).
- Art levers (real water conditions, defaults unchanged): WorldRoot.cdom (yellow substance, 0.03) and scat_k (particles,
  0.40); shot tool AO_CDOM / AO_SCAT. Far water hue at Cdom 0.03 / 0.01 / 0: -141 / -125 / -117 (key frame -132).
- Shot tool checks: AO_SSAO=0, AO_SSIL=0, AO_SSAO_R + AO_SSAO_I, AO_SDFGI=1. SDFGI on (not default yet) gives coral
  shadow 45.4 and rock face 42.7 (key frame 43.8 / 42.9), but the hero fish goes black and the coral's shadow stripes;
  both to fix before it becomes the default.

## 0.6.0-dev (28 Nov 2026, later): the light net from the FFT sea's own slopes
- Engine: caustics map 0.2.0 (`look/caustics_slope.gdshader`, `adapters/godot/caustics_map.gd`). While the FFT sea
  runs (global sea_on) the map's slope pass reads the sea's slope atlas (sea_deriv.rg), as v98's CAUS_SLOPE_HLSL read
  RT_LW_Deriv, so the net on the sand is drawn from the waves drawn overhead. Cascade 2 (sea_patch.z 2.56 m) is the
  map's tile one to one (same island xy / patch); cascade 3 (sea_patch.w 0.32 m) repeats 8 times over it (v98 Fine 1).
  Each depth takes the wrap-averaged mip whose texel is its own (2 / 4 / 8 cm: cascade 2 mips 1 / 2 / 3, cascade 3
  mips 4 / 5 / 6), read at texel centres: v98's 16-tap mean and halvings, exactly. Focus, sun's disc, reader and tile
  break unchanged. Without the sea, or with `WorldRoot.caustics.from_sea = false` (shot tool AO_CAUS=waves), the 32
  waves as before. The per-pixel check path stays on the 32 waves, so it no longer matches the map while the sea runs.
- Measured on the engine's map (two sea times), std at 0.8 / 2 / 5 m: 0.15 / 0.31 / 0.35-0.37 (v98 emulated
  0.14-0.15 / 0.29-0.31 / 0.34; the 32 waves 0.14 / 0.30 / 0.30); cell 12-14 / 13-14 / 16 cm (v98 12 / 12-14 / 15-16).
  Frame (llvmpipe, 960 x 540, shots 01 / 04): 761 / 1019 ms from the sea, 807 / 1002 ms from the 32 waves: no
  difference beyond the noise. Shot tool: AO_CAUS_T now holds the sea at that second too. test_world_clock 42 / 42.

## 0.6.0-dev (28 Nov 2026): the arch's foot and round 6 of the lagoon dressing
- World: the focal arch head (heads_v18c) now stands on its own fallen rock: `SB_Bommie_0_v18c_apron` = Terrain's gate fall
  (`seabed/tools/gate_fall.py` v3, grown from the head's own `handoff_terrain.json` fall record: 14 slab blocks 0.2-0.75 m at both
  mouths, roof and wear chips; flat seat, local wave bearing 40 as the key frame rig's arch_seat_v18c_r5_w40) plus the
  `rubble_rule.py` v11 apron round its real outline. Blocks carry one convex hull each, chips one concave mesh. Painted with the
  kit's own age ramp (reef_rock_rgb): the rig's KF_Rock put the sand film over whole low blocks.
- World: meadow tiles culled at export by the key frame rig's `habitat.cull_meadow` for this layout (grazing halo round heads and
  corals, upstream scour, open lanes; whole blades). Second head to (9.5, 18) (water gap), staghorn to (0.45, 5.6). Paint: rock
  walls x0.90 value and x0.80 chroma, table rim #f2a99c. Manifest 0.5.0.
- Fable critique r6: FAIL overall, foreground group now matches; next: rounded buttress boulders at the camera-facing foot,
  second head nearer and larger in frame, school + hero fish material (other threads), uniform salmon table.

## 0.6.0-dev (28 Nov 2026): one sky dome
- Engine: look/sky.gdshader takes its dome from look/sky_dome.gdshaderinc (the water surface's copy), so the sky overhead
  and the sky in the water can't drift apart. The old look/water_surface.gdshader is removed (SeaSurface replaced it,
  PR #37). Shot tool: the sea is pinned at its mean level by default (WorldRoot.tide_on false); AO_TIDE=1 follows the moons.

## 0.6.0-dev (28 Nov 2026): the Unreal god rays
- Engine: god rays 0.1.0 (`look/god_rays.gdshaderinc`, drawn by underwater view 0.2.0): the lagoon's light shafts as
  they ran at lagoonwater v98 (GodPhys 1, GodUnits 1, GodPick 1). Source: the god-ray node as built
  (lw/lagoonwater/logs/god_code_v53.txt) plus v98's GOD_FFT (3328-3353), tb_weights_cached (2592-2612), GOD_NEW_ADD
  (3374), GOD_RET_NEW (2013) and PHYS_CODE's shaft lines (2539-2547). Along each view ray: 20 jittered steps over
  min(path, 25 m) (a = 3 / Visibility 15 m); each step reads `water_caus_map` where its sunlight came through the
  surface, in one of the three tile-break copies picked by its weight, mixes the map's three depths by the step's
  depth and adds exp(-a s) x step x (c - 1). The shafts are the sun's in-scatter per metre (b x the sun at the eye's
  depth x the g 0.9 phase) x that sum, gaps never below -0.9 of the sun's haze. Same map, same entry point and same
  copy weights as the sand's net, so a shaft ends on its line on the sand. GlowK does not scale them (as Unreal).
  Switch: `WorldRoot.god_rays`, shot tool AO_GOD=0. Off with the net's per-pixel check path (no map).
- Not ported (dead at v98): the old painted path (GodPhys 0: WaterColour, ShaftStrength, shadow mask), GodLod, the
  three-read path, sub-bands. Not known for sure: ShaftSteps (v98's note says a 20-step ray, v30's says 12; 20 used)
  and Visibility (15 m in the 6 Nov colour check).
- Check (`tools/god_rays_check.gd` + `.py`, a numpy emulation of the Unreal node on the engine's map): the shader's
  sum against it, hour 12 and 17: rms 0.0016 m on a sum of std 0.51 / 0.62 m, correlation 1.0000.
- Open: Unreal moved the jitter each frame and let TSR average it. This project has no TAA, so the start point is
  held (WorldRoot sets `god_frame` only when the viewport uses TAA) and one frame keeps the dither: the sum's noise
  is std 0.47-0.57 m against 0.19-0.23 m for an 8-frame mean. The shot tool's AO_TAA=1 turns Godot's TAA on, which
  averages it (checked on shot 03, hour 17); whether the game runs TAA is still open. On screen the shafts are faint, as the maths gives:
  noon shots 02 / 03 / 04 change by at most 4-5 of 255 (the sun is outside the frame); shot 03 at hour 17, with the
  sun in view, p1-p99 -4..+4 and up to 16 of 255, a fan of shafts round the sun.
- Measured (llvmpipe, 960 x 540, ms a frame, without / with): shot 02 543 / 638, 03 254 / 377, 04 739 / 846, 03 at
  hour 17 287 / 317.

## 0.6.0-dev (28 Nov 2026): the stars turn with the sun
- Engine: the star sphere now turns about north by -2 pi (days - 0.5), so the stars rise and set on the same side as
  the sun and the moons. Unreal's Stars actor turned the other way (sun_v184 apply_fast, though its comment said "with
  the sun"); Gary picked "Turn with the sun (fix)" 27 Nov 17:44Z. The midnight sky is unchanged; only the sense of the
  motion changes.
## 0.6.0-dev (28 Nov 2026): the lagoon dressed like the key frame (world_dress)
- World: an authored place, `world_dress/lagoon_keyframe.json`, built by `world_dress/dress_cell.gd` (DressCell): the approved
  key frame's content ported, not rebuilt. Rock's heads_v18c arch (Gary's pick) as the focal head at 13 m with its gate facing the
  key camera, reef kit v18 heads b2 and b4 with their sand skirts, the five colony corals (table, brain, boulder, staghorn, finger),
  and the colony maker's grown meadow bed. Every piece carries collision from its maker (kit UCX hulls, CoACD hulls for v18c and
  the corals, concave sand skirts, grass as soft Area3D); every item is ray-seated on the floor; a keep-clear volume holds the fish
  school's space and is checked against the real hulls. Pieces: `tools/lagoon_dress/export_pieces.py` with the key frame's
  material family baked per vertex (`kf_paint.py`; rock top chroma x0.5 and walls x0.82 for the Godot water, art direction).
- Tools: `tools/lagoon_shots.gd` takes AO_DRESS / AO_DRESS_PIECES (the place's cameras become shots 09+). Test:
  `tests/test_dress_cell.gd` (collision, seating, school space, axis map; planted fault caught).

## 0.6.0-dev (28 Nov 2026): the camera's field of view
- Engine: WorldRoot.set_fov used an 18 mm half sensor, but Godot's CameraAttributesPhysical takes the vertical FOV from
  a 24 mm sensor height (12 mm half), so asking for 44 deg gave 30.15 deg: every shot was about 1.5x zoomed in. Now
  12 / tan(fov / 2); checked headless, cam.fov reads 44.0 for 44 and 60.0 for 60. Brightness is unchanged (f/22, the
  same shutter); only the framing widens. Found by the lagoon dressing thread.

## 0.6.0-dev (28 Nov 2026): the sky's handedness
- Engine: WorldRoot.to_godot is now Unreal (x, y, z) -> Godot (x, z, y) (was (x, z, -y), the island frame's map), and
  sky_stars s_zup is its inverse. Evidence: the lagoon GLBs are written (x, z, -y) from island metres, and Unreal
  holds them at X = x, Y = -y (slice_common.py write_glb, manifest `axes`, check P4 in Unreal), so Unreal = (g.x, g.z,
  g.y). Before, the sun's path, the moons and the star figures were mirrored along Unreal's Y (Godot z) against the
  reefs: at noon_yaw 0 that is the rise-set line, so the sun now sets toward Godot -z (was +z) and rises at +z; its
  lean toward the noon side (Godot -x) is as before.
  Unchanged on purpose: the stars turn about north by +2 pi (days - 0.5) as Unreal's Stars actor did, which is against
  the sun (in Unreal too; sun_v184 apply_fast). Still Godot's own, not Unreal's: the moon faces' and the corona
  streaks' roll (built on Godot axes in sky.gdshader).

## 0.6.0-dev (28 Nov 2026): the light net from a map, once a frame
- Engine: caustics map 0.1.0 (`adapters/godot/caustics_map.gd`, WorldRoot.caustics; `look/caustics_slope`, `_focus`,
  `_blur.gdshader`): lagoonwater v98's route. Each frame the net is drawn once into a 512 px tile of 2.56 m
  (r g b = 0.8 / 2 / 5 m) in v98's three passes: the slopes in each depth's mip (128 / 64 / 32 px), CAUS_HLSL, the
  sun's disc (8 ring taps and the centre). seabed_surface and ground_surface read it through the global sampler
  `water_caus_map` as v98's light function did: at the sunlight's entry point, three turned copies of the tile (tile
  break, 7 m patches), four taps over the pixel past 1 cm. caustics 0.2.0 (`look/caustics.gdshaderinc`) keeps the
  per-pixel maths as the check path (`WorldRoot.caustics.per_pixel`, shot tool AO_CAUS=pixel; also what a scene
  without the map node gets); `frozen_time` / AO_CAUS_T holds the net still for comparisons.
- The 32 waves now sit on the tile (each moved to the nearest whole wave, its slope kept; 8.8 to 23.3 rad/m) and
  live in `look/caustic_waves.gdshaderinc` (generated; CAUS_K and the new CAUS_A height amplitudes are there for
  the surface). Offline, map / per pixel / v98: std at 0.8, 2, 5 m 0.15 / 0.32 / 0.31, 0.15 / 0.32 / 0.30,
  0.14-0.15 / 0.29-0.31 / 0.34. The engine's map against the tool's numpy map: rms 0.0008.
- Measured (llvmpipe, 960 x 540, ms a frame, shots 01 / 04): no net 443 / 616, map 498 / 741, per pixel as merged
  (one copy) 965 / 1119, per pixel with the tile break 1110 / 1352. Map against per pixel on the sand: mean
  difference under 0.3 of 255.

## 0.6.0-dev (28 Nov 2026): the moons' night face
- Engine: Sky 0.2.1. The rest of MOON_HLSL is ported: at night the face is scaled so that its highlands sit at
  MoonCap 3 (in exposed units, so the maria keep their contrast), it takes the night tint (MoonBlue 0.2, MoonTint
  mixed 0.5), and it keeps MoonSat 0.5 of its colour. NightCut 0 is wired. The moon's day colour is now Unreal's
  (planck(moon) / planck(sun) at luminance 1), replacing a 6500 K-white blackbody fit. Before this, the full Moon B
  clipped to a white disc under the night eye. Now it reads as a pale blue-white face with its maria. Day is unchanged
  (the cap only lowers).

## 0.6.0-dev (28 Nov 2026): the Unreal night eye
- Engine: WorldRoot.apply now has sun_v184's night eye (exposure()): night_weight (0 at 1000 lux, 1 at 1 lux), the
  exposure limits (NIGHT_SHUT -3.25, NIGHT_OPEN -4.75, BRIGHTEN_STOPS 1.5), night_key_stops (Krawczyk key) plus
  NIGHT_LIFT 0.5 on the compensation, dawn_dim, the steady under-water step fading out at night and NIGHT_EYE_UNDER 1.
  Before, a moonless night was exposed about 8.7 stops over Unreal's. Now EV100 -4.75 moonless (hour 22), -3.48 under
  two moons (hour 94), -3.69 at dusk (18.6), noon unchanged (15.5 air / 14.75 under water). Not ported: sunset_shut.
  Moon face cap and the mirrored sky: fixed, see the entries above.

## 0.6.0-dev (28 Nov 2026): Gary's brightness pick
- Engine: under water +1 stop (WorldRoot.under_exposure_art 1.0) and haze GlowK 1.0 (was 2.5) by default: Gary picked
  "Brighter" 17:06Z. Noon near sand L* 72, far water 48, shadow 50 (key frame 79 / 50-52 / 44).

## 0.6.0-dev (27 Nov 2026, late night): the Unreal light net on the sand
- Engine: caustics 0.1.0 (`look/caustics.gdshaderinc`, generated by `tools/make_caustic_waves.py`; read by
  seabed_surface 0.4.0 and ground_surface 0.2.0 in place of the placeholder cell blobs). lagoonwater v98's net maths
  per pixel: the ray bent by 0.24981 x depth x the slope, three steps back to its entry point, light = 1 / the bundle's
  area (CAUS_EPS 0.03, CAUS_CAP 12), the three depths 0.8 / 2 / 5 m with their slope mips and curvature spans, the
  sun's disc, the entry point slid along the refracted sun, the fade-in over 0.8 m, strength S 0.90 and headroom 2.0
  on the sun's beam only. Godot has no FFT sea yet, so the waves are 32 drawn from v98's spectrum (wind 2 m/s over
  3 km, slick 16 rad/m, cascade 2's band), moving with TIME. Offline against v98's map emulated in numpy, std of the
  net at 0.8 / 2 / 5 m: 0.15 / 0.32 / 0.29 (v98 0.14-0.15 / 0.29-0.31 / 0.34), cell 13 / 13 / 17 cm (12 / 12-14 /
  15-16). Not ported: the colour fringe, god rays, the tile break (not needed: the waves never repeat). Wind heading
  on the island is not known (0 = toward +x). Cost: about 1000 sin/cos a lit pixel; the map route (one 512 px
  target a frame, as Unreal) is the next step when the FFT sea comes. `caustic_strength` is now Unreal's NetK.

## 0.6.0-dev (27 Nov 2026, midnight): first art-direction levers
- Gary 16:45Z/16:50Z: art direction trumps realism; physics stays the base. WorldRoot.light_neutral (0..1): sunlight and
  skylight keep their colour on the way down to the floor (the per-band loss pulled to its luminance mean; the haze along
  the view is untouched). Noon near sand saturation 0.65 -> 0.53 (0.5) -> 0.32 (1.0), key frame 0.06; corals regain their
  warm colour. WorldRoot.depth_colour / depth_colour_share: Unreal v168 depth colour give-back (sun_v184 depth_gain,
  matches the Python to 4 decimals); weak at the camera's depth (0.65 -> 0.58 at 4x share). light_neutral defaults to 1.0 (Gary
  picked "Full" 16:53Z); depth colour stays off. Shot tool: AO_LIGHT_NEUTRAL, AO_DEPTH_COLOUR, AO_DEPTH_SHARE.

## 0.6.0-dev (27 Nov 2026, late night): the Unreal night sky
- Engine: Sky 0.2.0. `look/sky_stars.gdshaderinc` is sun_v184 M_Stars (STARS_HLSL, lines 6744-7877) ported line for
  line in the clock's z-up axes: the star field (two random stars per cube cell plus the catalogue of 1914 bright stars
  with the five figures and the clusters), glints, the planet, the Milky Way (dust, star clouds, nebulae), faint-star
  haze and speckle, airglow, zodiacal light, the moons' sky glow (Krisciunas & Schaefer), the eclipse glow and the night
  haze on the horizon. Above water only (Gary's rule, Unreal v32); not drawn in the sky's radiance cubemap.
  `look/star_catalogue.gd` holds the catalogue (CAT[2319], CATS[385], copied value for value) and builds its float
  texture at run time. WorldRoot._push_sky feeds what the Unreal clock wrote: the sky's turn (StarSpin), the moons'
  view radii, exposure, site lux, eclipse glow, the key light's temperature, and AgX's NightSky / NightDeep.
  Left out, no such system here: clouds in front, scene-depth occlusion and the haze over far geometry, the tank's
  wave refraction; dead in Unreal too: the old aureole, airglow ripples.
  The sky now uses TIME and POSITION, so Godot runs it as a realtime sky.

## 0.6.0-dev (27 Nov 2026, night): the Unreal AgX tonemapper
- Engine: AgX post 0.1.0 (`look/agx_post.glsl`, `adapters/godot/agx_effect.gd`): sun_v184 M_PP_AgX ported line for
  line as a CompositorEffect after the transparent pass (Wrensch AgX fit, Punch 0.4, white balance following the light
  (SkyClock.white_now), SkyBlue on the sky, the under-water daylight white point 1.0713/0.9914/0.8748 faded over 0.2 m,
  night look, NightDeep, night sky, StarKeep, EmitKeep, HueKeep). Godot's tonemapper goes LINEAR (sRGB encoding only)
  and its glow is off; Unreal bloom is not ported yet. Measured: Godot's buffer at that point is already exposed
  (1000 nits -> 0.2035 at EV 12) and nothing multiplies after the effect. WorldRoot.set_agx(false) / AO_AGX=0 = before.
  Noon: the sky is blue instead of grey; under water reef far water L* 57.0 -> 54.8, near sand 75.5 -> 70.6 (Unreal's
  numbers were taken under this curve: 58-59 / 74-76, so the scene is about a third of a stop dark; to trace).
  Night and twilight need the stars and the twilight sky dome first (the dome is black with the sun below the horizon).

## 0.6.0-dev (27 Nov 2026, late): one world root
- Engine: architecture cleanup agreed with gameplay. core/world/ holds the engine-free world state: SkyClock (was
  core/m30_world_clock), WaterOptics and LagoonWaterField (were in look/). adapters/godot/world_root.gd (WorldRoot) is
  the one node that owns the key light, environment, sky, camera exposure and the water_* shader globals; it replaces
  sky_clock_driver.gd, look/sky_driver.gd and WaterOptics.push_globals, and caches the sky dome integral. look/ now
  holds shaders only; the shot tool moved to tools/lagoon_shots.gd and builds its world through WorldRoot. Clock test
  42/42, render unchanged (far water L* 57.0 vs 57.2 before).
- Engine: shared ground material (`look/ground_surface.gdshader`): the Unreal WorldSurface.ush GroundBlend (sand
  ripples, grains, rock, turf, crust; art bible v1.6 colours) converted by tools/ws_to_godot.py into
  look/world_surface.gdshaderinc, so one HLSL source keeps feeding both engines. adapters/godot/world_textures.gd
  loads the 19 world textures (AO_WORLDTEX for the shot tool).

## 0.6.0-dev (27 Nov 2026, evening): gameplay now built on Gary's Thalassa v20.19
- M04 body 0.2.0: stress test tests/test_body_stress.gd (Gary 27 Nov: "every case, every limb, every body part
  interaction, constraints, IK"). 45 cases (walk, turn, jump, crouch, walls, low ceiling, steps, ramps, ledges, stairs,
  beach, waves, swimming, caves, sea floor, current, ceilings, hits, frame hitches, teleport) plus random monkey runs,
  checked every tick: bone lengths, elbow/knee direction and limits, joint pops, limbs in rock, soles on and not sunk
  into the ground, planted-foot slide <= 3 cm, legs/arms not through each other or the body. Planted faults (bone
  length, no-clip off, flipped elbow) must fail. --film renders the clips on the proof page. Result: 60 Hz 40/45 + 5
  known open (step down, 30 deg slope walked across x2, stairs), gating in run_all; 30 Hz 40/45, 120 Hz 38/45 and
  monkeys 1/4 reported, not yet gating. FIX lines (all off under thalassa_exact, both goldens still MATCH):
  rig sub-steps dt > 1/55 s; feet keep a 7-point sole plate on the ground (toe/heel pivot, slope-aware tread
  centring, lateral reach limits); a planted foot past the leg's reach or clamp steps at once (foot_placer forced,
  FORCED_HARD 7 cm overrides waiting for the other foot); the pelvis yields to a planted foot it would lift; walls
  push the foot with a lip rule; swim legs stay on the hip's side of rock (hip-to-ankle ray), buried points are pushed
  out, the clearance push grows at up to 9 m/s; non-finite floor fallbacks (chest went NaN off the world edge).
  M02 motor FIXes (config thalassa_exact): walking off a drop > 0.36 m falls under gravity; the mid-air jump offset is
  re-based when the floor under her changes (eye dropped 32 cm in one tick off a step); no 60% crouch cut and no loss
  of the eye's trail at take-off (18 cm camera pop jumping from a crouch). WorldQuery rays ignore back faces.
  Round 2: a planted foot turned past the hip's rotation range asks for a step (the leg solver twisted it about the
  ankle, sliding heel and ball in fast turns); a foot 3 cm out of reach steps even with the other foot in the air
  (FORCED_HARD/HARD_MISS 0.03, was 7 cm); the air floor clamp no longer pops a crouched take-off up 14 cm. Now 60 Hz
  42/45 + 3 known (slope across x2, stairs), 30 Hz 41/45, 120 Hz 38/45, monkeys 2/4 (3.1 and 3.8 cm slides left).
- M04 body 0.1.0 = Thalassa core/ik-rig.js DiverBodyRig (swim pose, shore walk/wade pose, swim-walk blend, head
  look, no-clip arms and legs) + ik-solvers.js (two-bone IK, leg with fin), procedural-locomotion.js
  (BalanceFootPlacer incl. jumps), physics-control.js (PhysicsControlRig profiles, hit reactions), crit springs and
  inertializer. Golden test against the JS: worst 0.051 mm over two 20 s runs (10 joints). Brain is a quiet stand-in
  (gaze = look direction) until character-brain.js is ported; hair bob and the UE5 skeleton export are left out.
  adapters/godot/mannequin.gd builds Thalassa's style/ue5-mannequin.js girl (ceramic segments, slate joints) and is
  posed by the rig; it replaces the capsule in tools/motion_film.gd ("capsule" arg keeps the old stand-in).
  Fix: player_body assigned an untyped array to WorldQuery.exclude (Array[RID]); now appends.
- M02 player motor 0.2.0 = Thalassa core/swimmer-physics.js ported line for line (SwimmerLocomotion: carve turns,
  flipper-kick burst, glide-out braking, dive-to-pullout momentum, slipstream, surface treading with swell, dolphin
  breach, plunge dip, shoreline walk/wade/jog/crouch, anticipation jump, running dive) + mover.js layered moves
  (ocean current, impulses). Golden test against the JS: worst 0.05 mm over two 20 s runs.
  Godot adapter adds what Thalassa's height field never needed: Jolt collisions, 0.35 m step limit (T1), swim sphere
  0.42 m so a child fits a 1.0 m cave (T5), no standing up under low ceilings, steep dry slopes are walls, plus two
  robustness guards found by monkey runs (no floor at a world edge; air-branch speed cap under ledges) and contact
  velocity projection (Jolt's slide redirected a push against an edge sideways and snowballed to 13 m/s).
  19/19 at 30/60/120 fps incl. 4 x 300 s monkey runs; T1 50 deg ramp test moved to 60 deg (Thalassa walks to 56 deg).
- M01 input 0.2.0 = Thalassa core/input.js DualSense map and curves: move deadzone 0.11 / exponent 1.45, look 2.4 rad/s
  with exponent 1.72, outer-zone boost 1.45, asymmetric accel/stop filter 22/34 Hz, L2 analog dive, L1 or Cross ascend,
  R2 boost / L3 sprint latch, Circle observe, Triangle board, R1 sonar, R3 view, D-pad lights / silent / Atlas / TARS.
  Changed from Thalassa for platform rules: TARS leaves the Create button (system capture) for D-pad right; radio off
  Square and the touch pad. Golden test: worst 7.5e-8. 16/16 device tests.
- M03 camera 0.2.0 = Thalassa core/cinematic-camera.js updateForActor (anchor-relative crit springs, rigid 1P lock,
  Living Observer breath / lead room / landing settle, binary-refined spring arm). Golden: worst 0.004 mm over 15 s.
  Adapter: Jolt floor ray and sphere overlap answer the arm's probes; water-line rule kept from 0.1.0 for third person
  (sprung, 3-tick crossings). 11/11 incl. 4 x 300 s camera monkeys; probe-off fault caught. Replaces the 0.1.0 director.

## 0.6.0-dev (27 Nov 2026), slice setup, not yet in a git repo
- Engine: sand step 1: Better sand colour lock (SD2: #cdcac4 bare, #c8c4bb sorted) on the floor pieces, and the sand's
  bounce light in the fish's ambient (Lighting's sand bounce). Near sand L* 70.8 -> 72.4 (Unreal key 74-76), far water
  unchanged at 59. Still to port: the ripple rule, grains and glints (WorldSurface.ush: needs a Godot converter, since
  Godot shaders have no mutable globals) and our AgX extras.
- Engine: sky port 0.1.0 (`look/sky.gdshader`, `look/sky_driver.gd`): the Unreal sun disc and corona (SUN_HLSL) and both
  moons (MOON_HLSL: Lommel-Seeliger face, maria, planetshine, soft edge, phases from the clock) drawn as is, sun x5.29;
  air extinction per band (0.0862, 0.1665, 0.2961) now also colours the key light. Dome: Godot's PhysicalSkyMaterial shape
  (stand-in for Unreal's SkyAtmosphere, an engine feature), scaled so its ground light equals the clock's sky_lux.
  Checked at day 2, 5:30 pm: Moon B 76% lit, Moon A a 9% crescent beside the low sun. Stars (STARS_HLSL) still to port.
- Engine: ported Unreal systems, round 1 (Gary 27 Nov 15:13Z "port working Unreal systems to Godot").
  M30 world clock 0.1.0 (`core/m30_world_clock/sky_clock.gd`): the Unreal sky clock's maths (sun_v184) as is: G2V sun twin,
  128 klx above the air, 78 deg noon, moons A and B (size, albedo, colour, phases, orbits), eclipses, twilight table, key-light
  pick and hand-over fade. `tests/test_world_clock.gd` matches the old Python at 42 points (light 1e-5, angles 1e-4 deg). PASS.
  Clock adapter 0.1.0 (`adapters/godot/sky_clock_driver.gd`): key light lux and colour, EV100 exposure (steady under-water eye
  14.75 at noon, as Unreal's 14.6-14.9), calm lagoon +1.2 compensation. Physical light units on project-wide.
  Lagoon water optics 0.1.0 (`look/water_optics.gd`, `look/water_physics.gdshaderinc`): the Unreal lagoon's water physics
  (under_model / PHYS_CODE / UNDER_PHYS) with Gary's look set Cdom 0.03, ScatK 0.40, GlowK 2.50, as global shader uniforms.
  Seabed 0.2.0 lit through the water; underwater view 0.1.0 (path glow + absorption per band); surface 0.2.0 (window + mirror).
  Lagoon look 0.2.0: surface at 4 m (Unreal's SurfaceZ 400 cm). Measured: far water L* 59 (Unreal model 58-59), near sand
  L* 68-70 (Unreal key 74-76: sand albedo and sand bounce not ported yet).
- Gameplay: M01 input 0.1.0 (16/16): bindings as data, Create and PS buttons never bound, glyph names per platform and live
  swap, remap refused onto system or taken buttons, remap survives save/reload, controller loss pauses with neutral input.
  Root fix found by the test: InputMap's per-action deadzone stacked with the core's radial deadzone (half-speed small stick);
  sticks now reach the core raw.
- Gameplay: M29 water physics 0.1.0 (8/8 at 30/60/120 fps, identical): drafts 0.499 / 0.877 m for 0.5 / 0.878 density,
  drop from 3 m settles, flat box rights from 30 deg, dense box sinks, tall pole lies down, follows Beaufort 4 waves,
  drifts at 0.95 m/s in a 1 m/s current. Root fixes: engine world damping (0.1/s) fought currents (now off for water bodies);
  drag area counted once per layer. Stand-in: heave damping for wave radiation (logged in HARD_PROBLEMS.md).
- Gameplay: M02 player motor 0.1.0 + M23 harness 0.1.0 on Jolt (Godot 4.7). 23/23 cases pass at 30, 60 and 120 fps with
  identical end states (fixed 60 Hz tick): walk, 15/30 deg slopes climb, 50 deg refuses, 10/30 cm steps climb, 50 cm refuses,
  shore walk-wade-swim-wade-walk (still and Beaufort 4 waves), cruise 3.4 / sprint 5.0 m/s, dive and rise to tread, tread holds
  in waves, 1.0 m cave passes, 0.8 m refuses, makes way against 1.5 and 3 m/s currents, 8 x 300 s monkey runs.
  Root fixes found by the monkey runs: airborne-in-water counted as wading (now floating past the chest band); wading
  turned to swimming while bobbing at 1.03 m (now needs 0.5 s afloat); slope/wave floor loss flicker (coyote 0.15 s).
  Planted fault (swim sphere 0.30 m) lets the 0.8 m cave through and is caught.
- Godot 4.5.1 project skeleton (Forward+), proven to render in the cloud on CPU Vulkan.
- M12 world streaming core 0.1.0 (`core/m12_streaming/cell_streamer.gd`): ring of live cells + far stand-ins, travel lookahead,
  hysteresis. Test `tests/test_cell_streamer.gd`: swim 2 m/s and fast sub 25 m/s across 4 x 4 km, zero cells missing inside 32 m,
  live <= 26, far <= 75, <= 2 new cells per update after the start fill; planted fault (no lookahead, 20 m ring) caught. PASS.
- Godot adapter 0.1.0 (`adapters/godot/stream_loader.gd`): threaded ResourceLoader loads, instancing spread across frames. Not yet run on a world.
- Turnaround tool 0.1.0 (`tools/turnaround.gd`): any GLB at runtime, 7 views + sheet + import report. First run: LIVE snapper LOD1
  arrived with 65,458 triangles, 86 joints, COLOR_0 present. Finding: Godot uses COLOR_0 as albedo by default, but ours is data
  (R = fin thickness), so the importer must switch that off (done in the tool; the game importer needs the same rule).
