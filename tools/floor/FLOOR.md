# Layered floor: pass numbers and how to run (tools/floor, 0.2.0, 13 Dec 2026)

Owner: thread "Build the lagoon floor in layers". Spec: plans/look/v8/V8_BRIEF.md "FLOOR in layers" + WORLD_RULES R16 (project files).
Intent: a lagoon floor read as a carbonate platform under a sand veneer, each layer grown by its cause (the near-bed current), calm
and readable (Japanese garden, R10). Built like the real thing: where the current is fast the veneer is stripped to pavement, where it
is slow sand piles up (lee tails), loose talus settles along the same current and slope. Not a painted mask.

## Run
    python3 tools/floor/layered_floor.py <manifest.json> <style_nemo piece dir> --out DIR [--set key=value ...]
    # rig (v8 key frames): apply scene_v8_layers.patch to plans/look/v8/scene_v8.py, then add
    #   layers=DIR hidekinds=skirt   (the floor makes its own foot; the old per-head skirts would bury it)
Deterministic per seed, ~3 min on 4 cloud cores (rubble settle is most of it). Needs numpy, scipy, trimesh, pillow.
Manifest fields read: items (p, at, rot, s, seat, role), flow, cams/cams_v8, optional rock_kinds. Items whose role contains
"dead-coral outcrop" (stand-in knolls) are left out of the rock (`--knolls drop`): the floor's old hard highs replace them.

## Pass numbers (measured in report.json -> checks)
| Check | Bar | r4 (v8 v0.4.18, knolls dropped) |
|---|---|---|
| R16: every seat-hard colony roots on rock or hard floor (hard >= 0.5) | 100 % | 26/26 |
| Per-view shares (ray per pixel to the floor, rock footprints out): pavement | 10-20 % | key 8.6, gate 6.8, wide 18.5, player 13.8, school 5.8 |
| rubble | 8-15 % | key 9.8, gate 6.6, wide 7.2, player 9.0, school 2.3 |
| shell hash | 10-15 % | key 16.1, gate 12.8, wide 12.1, player 14.3, school 5.3 |
| fine sand | 40-60 % (open views may run over) | key 66, gate 74, wide 63, player 64, school 87 |
| Relief std in 5 m windows (open floor) | 0.1-0.3 m | p10/p50/p90 0.04/0.08/0.14 (LOW: the brief's swales vs rock seats, see below) |
| Transition width hard <-> sand (median) | 0.2-0.6 m | 0.28 m |
| No hole under any rock or arch roof (floor is continuous; roof cells run under) | yes | yes (2,444 roof cells under the arch) |
| Rock never floats: floor >= rock base + 3 cm at every foot | yes | by construction (floor_min) |

Open: pavement in key/gate under 10 %: with the manifest flow (0.7, -0.7) the cameras look at the LEE side of the rocks (sand tails,
rubble), and the scoured upstream moats face away. Physics says so; levers if the critic wants more pavement in view: plat_swale
(more platform crests break the veneer), or the record's flow. Relief: the platform swells are faded to 0 within 2 m of rock so rock
feet keep their seats; std 0.1+ needs the swells near rock too (rock bases reach only 0.19-0.33 m under z = 0).

## Outputs
fields.npz (z, zp pavement, t veneer, tau, speed, wake, pav/rub/hash/fine weights, ripple, grass_ok, hard, flow), floor_soft.glb +
floor_hard.glb (COLOR_0 = linear albedo, alpha 1; hard = pavement + rubble apron cells + under-rock cells), rubble.glb (pieces, COLOR_0
linear reef_rock_rgb), map_*.png previews, report.json. Game: the same fields feed GroundBlend (share = fine + hash, hard = pavement,
G.rub from rubble) - see the Godot section when it lands.

## Prior work (R1)
Ported: seabed/tools/rubble_rule.py v11 (copied unchanged: fracture, shade_age, settle constants; settle law generalised from a round
head to any rock raster + flow field), seat_field.py (horseshoe scour / lee tail / gate trough, now from the flow solve), floor_v4.py
(mounds + pits), burrow_rule.py shapes, sand ripples crossing the flow (sand_lab / seabed_sand), the v7 rig sand material (kept as
the fine-sand layer). Not ported: seabed_sand v58 shell field (Unreal material), gate_fall blocks (arch-specific; can be added as
rubble sources).

## Round 2 (0.2.0, after the blind pair r7i vs r7h, plans/look/v8/critic/fable_v8_floor_r1_pair.md)
Critic asks -> root change in the builder:
- (a) rubble as aprons only: each break drops one CLUSTER of 5-9 pieces (head 18-28 cm against the rock, 2 fist, rest knuckle), settled
  as one, kept within apron_max 1.5 m of rock; breaks weighted to down-current feet; colour = the nearest rock vertex's own colour.
- (b) readable hard ground: colonies on the open floor stand on a platform SLAB (1-1.4 m across, rounded 0.3 m edge, 3 cm proud, sand
  drifted over its lee side); limestone material cooler and ~18 % darker than sand; gate lane scour from the arch roof (current funnels
  through the opening).
- (c) value zones: coarse shell sand as a band 0.15-2.8 m round reef masses and in the gate lane, darker and warmer; broad soft ripples
  (~0.75 m) across the current; organic sediment bed under seagrass ~0.5 m past it.
- (d) the school plinth was r1's steep old-high (0.26 m step); gone with the slab law.
- (e) sand skirt at side/lee feet (blurred: nearest-rock field jumps made creases), scoured up-current foot kept; final floor smoothed 8 cm.
r5 per view pav/rub/hash/fine: key 10/7/37/47, gate 12/6/42/40, wide 18/7/33/45, player 12/6/31/53. R16 26/26. Hash runs over its band
on purpose (the critic asked for a broad band); lever band outer edge.

## Round 3 (0.3.0, critic r2 asks: fable_v8_floor_r2_pair.md)
- Rubble colour root: rock COLOR_0 is linear; r2 raised it to 2.2 again (near-black chips). Now rock family, half-way to the rock median, 25 % less chroma, never below the rock median value.
- Aprons: no colony clusters; edge clusters only within one rock radius (apron_rock_r, capped 1.5 m), graded (smaller outward), knuckles tight.
- Pavement = broad slabs only: metaball over free colonies (slab_sigma .95) + hero rock (hero_sigma 1.3, roles 'focal bommie') + gate lane; 11 cm proud, sand laps the edges; stripped hollows elsewhere keep a 3 cm coarse lag (hash), warped (scour_warp) so they aren't discs.
- Rock bases buried 7 % of height in a sand skirt (bury, bury_r).
- Seagrass: piece lookup now falls back from the style dir to the store (the bed never loaded in r1-r2); darker pocket, ragged edge, 250 stray shoots (shoots.glb, rig material 'grass').
- rig_floor 0.3.0: neutral limestone grey a value step under the sand; hash a value step darker, not warmer; lighter rubble gaps.
- r6 view pav/rub/hash/fine: key 43/4/26/27, gate 23/4/38/36, wide 52/2/22/23, player 35/2/24/39, school 0/1/34/64. R16 26/26.

## Round 4 (0.4.0, critic r3 + r7m review + reef life footprint gap)
- Slabs: broken outline, up-current edge a scoured step (lip; slab keeps 2.5 cm smoothing, not 8 cm), sand feathered over the lee in streaks, Voronoi cracks + pothole basins holding pale sand; rig 0.4.0 warm grey with rock grain bump. Measured in frame (tools: /tmp/floor/vcheck.py idea = per-class median luminance by camera ray): slab 7-18 % darker than fine sand (the render compresses albedo steps ~2x: a 13 % albedo drop gave 7 %).
- Pavement ring round the focal bommie AND the player-centre pinnacle (hero_roles); no platform swell within 3.5 m of them (kept the hero's shadow pool).
- Rubble only in 3 massed aprons (camera-visible lee feet, >= 3 m apart), warm reef-rock colour, half-buried, warm coarse band round them (floorB.a).
- Ripples only in open channels (>= 1.5-3 m from rock). Seagrass pocket ~25 % darker over ~1 m, detritus rim, bigger brighter shoots.
- floor_far.glb: the floor runs 120 m on into the fog (r3: hard dark far band).
- R16 now tests every seat-hard item's FOOTPRINT (lowest 12 cm) against standing rock or hard >= 0.5; the build lays slab under each footprint + 0.25 m, bare. r6 (0.3.0) fails it on 3 items; r7 26/26.
- r7 view pav/rub/hash/fine: key 39/1/26/35, gate 26/0/37/36, wide 50/0/22/28, player 33/0/24/42, school 0/0/32/68.

## Round 5 (0.5.0, critic r4: fable_v8_floor_r4_pair.md)
- Built aprons (apron_roles: focal bommie, key fg frame, player fg anchor, school head): 5-9 fragments per foot, 0.40 m falling 5:1, largest against the rock at the edge facing the nearest camera, none beyond 1 m, half-buried, 80 % own rock hue. Replaces r4's massed/settled aprons (git history 0.4.0).
- Focal plate runs on 1.5-2.3 m toward the key camera (hero_front); free-colony slabs tighter (sigma .6) so pavement isn't the whole foreground; softer up-current step; slab 8 cm; broader cracks.
- Warm coarse band 0.2-0.7 m round slabs and aprons (hash class + floorB.a warm). Ripples 20-30 cm (rig wave x1.3) in open channels only.
- Seagrass fringe = 2-3 tufts per meadow 0.3-1.5 m out, 20-35 blades each.
- rig 0.5.0: slab cooler neutral; in frame player slab .58 vs fine .69 (17 % darker).
- r8 view pav/rub/hash/fine: key 36/3/35/27, gate 12/0/48/40, wide 31/1/36/32, player 22/2/37/40, school 0/2/33/65. R16 26/26 footprints.

## Round 6 (0.6.0, critic r5: fable_v8_floor_r5_pair.md)
- Rubble = soft_block(): lumpy rounded ellipsoids (icosphere x low-freq lumps, L x .76L x .48L), smooth shaded, buried 30-50 %, each in a small sand drift (z mound, the block seats at the pre-drift height), tint 62 % rock / 38 % sand. A down-current wedge from the lee foot: 2-3 x .26-.34 m, 4-5 x .13-.18, 5-8 x .06-.09, reach <= min(1 m, rock radius) (r5 faceted fracture blocks read as another game's rock kit).
- Slab EDGE: rim field (clean pale sand lapping the slab, x1.12) + crev field (the first rock band inside the lip, x0.72), rig attribute floorC; slab .52/.43 cooler.
- Relief between r3 and r5: plat_swale .16, swale .09, hero_calm 2.5 m. Warm band also on the meadow fringe. Tufts = 2-4 sub-clumps of 6-18 blades, 20 % less saturated.
- r9 view pav/rub/hash/fine: key 36/3/34/27, gate 12/0/46/42, wide 31/1/35/33, player 21/2/36/41, school 0/2/33/65; relief p50 .061.

## Round 7 (0.7.0 + plates.py 0.1.0; Fable method answer after r4-r6 failed on "pavement doesn't read")
- ROOT: the pavement was a tint on one smoothed sand heightfield (8 cm filter turned a slab into a 20 cm ramp that casts nothing). The eye separates rock from sand by a normal break with an occluded line under it, then texture frequency, then hue; value last.
- plates.py: hard-thresholded plan (slab metaball + every seat-hard footprint), outline bitten 4-8 cm at 0.3 m, 8 cm open, wavy Voronoi joints 5-9 cm (none through footprints), plates 1.4-2.2 m. Section: buried foot, 1.8 cm undercut at the sand line, riser, 2-step bevel, Delaunay top at 2.5 cm with 0-2 deg tilt, 1.2 cm bioerosion pits, 3 cm dishes (sand pools). COLOR_0 = rock median, ~16 % hard-edged coralline patches, turf in lows, sides x.92. Rig: rock vc material + Voronoi 50 pit bump; seat ray includes plates.
- Sand: under plates at flat top -1.5 cm, joints -3.5 cm; sand tongues onto the lee/far ~30-40 % of rims, 2.5 cm up-current moat; pav colour class off (lag under/round plates).
- Colony plates run down-current of the colony (never concentric). Coverage 16-22 % of view.
- Rubble: flat soft-min polyhedra (plates.poly_block), imbricated 8-20 deg up-current, 1 in 5 large leaning on the foot, 40-60 % buried, no drift; 1-2 x .26-.32, 4-6 x .10-.14, 10-14 x .035-.05 only within 4 m of a camera; half-saturated rock hue at plate value, sand-dusted tops, sides darker.
- Ripples 10-15 cm; foot bank edge in 0.5 m lobes (bury_r .5).
- r10 view pav/rub/hash/fine: key 16/4/44/35, gate 13/0/47/40, wide 22/1/38/38, player 18/1/38/42, school 0/1/34/65. R16 26/26 footprints.

## Round 8 (0.8.0, critic r7: fable_v8_floor_r7_pair.md)
- Round 3's dune back as sand: its slab metaball (colonies sigma .95, hero 1.3, gate lane) at 60 % height (dune_h .066), lobed edge (0.5 m), softened 0.3 m; ripples only on its crests; warmer shell sand in its troughs.
- Plates: proud 3-8 cm; multi-scale broken outline (0.9 m + 0.17 m + edge chips; r7's single 0.3 m wave repeated as a scallop); undercut only down-current; sand feathered 15-40 cm over ~30-50 % of the rim; no dishes; colour rock x1.1 warmer. Sizes vary: colonies within 2.5 m share one plate; one sheet from the focal stack's foot to the nearest colony group.
- Aprons dense at the contact: 2-3 x .24-.32, 6-9 x .09-.14, 14-20 x .03-.05 (near cameras), along the foot +-0.9 m, gone by ~0.5 m; never darker than the rock.
- r11 view pav/rub/hash/fine: key 27/3/42/30, gate 25/0/42/35, wide 35/1/34/30, player 30/4/35/33, school 0/2/33/65. R16 26/26.

## 0.9.0 (round 9, vs r7x; critic fable_v8_floor_r8_pair.md)
- Pavement: rock median x1.4, blue x0.92 (in frame +5 % over r8, warmer); pink crust -> faint cream (10 %); plate lip = quarter round
  r 2-3.6 cm (varies along the rim), undercut only down-current; plates have no holes (run on under rock feet); sand feathered over
  ~40 % of the UP-current rim (patchy, so the lip still shows toward cameras down-current), no moat. Proud 3-6 cm.
  Lesson: a third of the way to sand hue made the plates vanish (f12a); keep the rock hue, lift value only.
- Aprons: graded cobbles (soft-min p 5-6, thick .45-.6, 2.5 % weathering), 3-4 large at the contact, 6-9 mid, 8-12 small out to .7 m,
  each later piece touching the cluster; no leaning wedges. Rock bury .12 (cap .22).
- Relief: dune_h .11 (round 3 height). Knuckles: limestone boss under every colony on the open floor (footprint + .3 m, 6-8 cm proud,
  plate colour); colonies seat on them via the rubble hard_obj. Tufts: per-pocket scale 0.4-1.5.
- Local check frames f12b_* (manifest 0.4.18, no reef). R16 26/26.

## 0.10.0 (round 10, vs r7x; critic fable_v8_floor_r9_pair.md, 0.9.0 split 3-3)
- R4 method change for rubble (five generated-primitive failures): rubble = BROKEN REEF. frag_piece = angular broken limestone plate
  fragment (4-7 fracture edges + jag, thickness .18-.3 L, 6 mm bevel, paler fracture sides, sand-dusted top), placed by a packed
  tessellation of the apron band (cells .38 m at the contact fining to .08 m at .7 m), dense at the foot and thinning, never alone,
  imbricated 8-22 deg up-current (1 in 8 leaning on the rock), 25-45 % buried + sand bank; branch_piece = a few dead staghorn bits.
- Plates: value rock x1.6 (+15 %), lip mostly crisp (rl .6-3 cm, eroded in patches), cracks 3-6 cm filled to 1.2 cm under the top,
  plates join the reef feet (mask adds d_rock < .35 m where slab > .15).
- Open sand: open_swell .09 at 2.8 m (fades within 2.5 m of rock and on the dune), ripples .55 everywhere open + crests.
- Check frames f13b_key/school, f13a_player (manifest 0.4.18). R16 26/26.

## 0.11.0 (round 11, vs r7x; critic fable_v8_floor_r10_pair.md: 0.10.0 lost, lighter plates = one sand sheet)
- Plates: 0.8.0 value step (rock x1.1, warm 1.05/1/.90), no pink crust, one continuous plate per outline (no Voronoi crack lines),
  3-4.5 cm bevelled lip, run under every stack/boulder within 7 m of a camera (d_rock < .5). Knuckles off (pads).
- Aprons at EVERY rock foot within 12 m of a camera: 3 large (.24-.34) at the contact + 8-12 medium (.10-.18) within .5 m, thick
  fragments (.32-.45 L, no tiles), 40-55 % buried; warm coarse shell band .3-1 m; sand fillet >= 6 cm up every rock.
- Relief MEASURED: open-sand long-wave relief was already 33-40 cm p5-p95 (std ~.11 m) but slopes ~2 deg (~3 % shading under the
  high sun) -> relief reads by SLOPE, not height. Added megaripples (2.2 m, 9 cm, 12 % lee slip face): open-sand slope p50 4.9,
  p95 15.9 deg, 16 % of cells over 10 deg (r8: slope std 1.7 deg). Long swells 6 m, .075.
- Check frames f14a key/player/wide, f14b wide/school. R16 26/26.

## 0.11.1 (robustness; lead layout v0.4.20 pair: 0.5 m colony move split one plate into 4-6)
- Colony groups by union-find (link 3.0 m; the old first-match loop never merged groups a later colony bridged); plate outlines within 0.5 m close into one (buffer .25/-.25). Plus 0.11.0 has no Voronoi split. Test: fg staghorn moved 0.5 m -> 4 plates both ways (0.11.0: 4 -> 5).

## 0.12.0 (round 12, vs r7x; critic fable_v8_floor_r11_pair.md, 0.11.0 split)
- Plates only in scour zones (tau > p65 closed, gate chan, colony needs): 0.7 % of grid (0.11: 2.8 %), proud 2/3/4.5/6 cm with lip scaled to it, three-scale per-plate outline rhythm, no edge chips, ~2/3 of each rim under sand drift and the up-current third bare with the undercut, colour rock x0.95 cooler (0.8.0 lilac-grey family), 1-3 solution pits 10-18 cm / 2.5 cm on plates > 1 m2.
- Aprons: 3-4 large + 8-12 medium + 10-16 small within 1.5 rock radii (.5-1.4 m), cobbles p4-5 sunk 30-50 % at x0.82 rock value, 40 % of the smaller pieces dead coral branch fragments (L/7 thick), darker.
- Coarse shell band ~0.5 m round every apron (hash + warm); ripple strength in 1.5 m bands over open sand. Sand colour untouched.
- Check frames f15a key/player/school. R16 26/26.

## 0.12.1
- ROOT of the critics' "pale sand oval + scalloped pit" on plates (player bottom centre, wide left): ghost-shrimp mounds (and their burrow pit) were added to the sand field AFTER the plates, so a mound poked up through a plate as a pale oval. Mounds now keep 1 m off any plate outline and never lift sand within 0.6 m of one.

## 0.13.0 (round 13; Fable method answer plans/look/v8/critic/fable_floor_method_r13.md after three splits)
- NEW METHOD (veneer.py 0.1.0, P v13=True; v13=False = the 0.12 plate path): bedrock B (foot ramps 4 cm/m, flow-stretched benches with
  1.5-6 cm risers, swells under colony groups, talus R at the feet with a graded Worley clast bed 30/14/9 cm, lee-biased) + sand level
  S = smooth(B, 1.2 m) - .06 tau + .06 W, veneer t = S - B moved by 70 supply-limited transport steps (q ~ tau^1.5 min(1, t/3 cm)) +
  repose diffusion; sand budget L0 bisected to 10 % exposed within 6 m of cameras. No plates.glb; floor_hard is the bedrock where
  t < ~1 cm; colonies get the film swept off over .3 m (scour round the root). Separate rubble = 3-5 of the scene's own smallest rock
  meshes per foot, 0.2-0.35 m, sunk 40 %. Rig: with no plates.glb the pavement is warm grey limestone in the material (lime .64/.55, pits .46).
- First build buried the reef (sand level from B percentiles -> 14-31 cm): sand must FOLLOW smoothed bedrock. Now t p50 7.5 cm, p90 15 cm.
- Measured: pav/fine luminance in frame .85 (wide), .85 (player); albedo (.76,.72,.65) had landed at sand value (.92-.98).
- Grid checks: exposed near cams 7.5 m2, 67 % touching feet (bar 90), 2 big components aspect 3.4/2.3 along flow, edge feathered 21 %
  (bar 50-60), crisp 15 % (bar 20-35), crisp up-current 41 % (bar 80). R16 26/26. Frames f16b key, f16c wide/player.

## 0.14.0 (round 14; critic fable_v8_floor_r13_pair.md: 0.13 split, both runs ask 0.13 relief + 0.8 layers)
- 0.13 veneer kept; its exposure (t < 1.2 cm, within 9 m of cameras, closed .25 m / opened .12 m, lobes >= .5 m2) + every footprint
  becomes raised limestone PLATES (plates.py, one per outline): 3-8 cm proud, undercut down-current, sand feathered 20-40 cm over the
  up-current edge, grey-green (rock x1.05, .95/1.03/.94). Colony swell .14 m sigma 1 m so free colonies sit on lobes, not in bowls.
- Up-current scour moat (-5 cm face_up, .3 m) in the sand level; lee drift capped at 4 cm + 18 % of rock height.
- Aprons: 3-5 soft cobbles (p 3.5-4.5, .18-.30 m, 40-55 % buried) in the up-current moat; rock-mesh clasts removed (pawn/stub).
- Mounds only on flat sand (slope < 3 deg). Footprints forced bare after plates; v13 hard includes footprints (R16 26/26).
- Measured: plate/fine-sand luminance in frame .89 wide, .88 player (target .85-.90). View pav key .25 wide .32 player .19.
- Frames f17a key/player/wide.

## 0.15.0 (round 15; critic fable_v8_floor_r14_pair.md: 0.14 split, faceted drift crests = worst item)
- ROOT of the faceted crests: 0.14's lee-drift cap t = min(t, cap) made the sand surface B + cap, a copy of the bedrock bench risers
  (zigzag steps) with a seam at the cap line. Cap removed; drift shaped in the sand LEVEL (up-current bowl -12 cm over .4 m, lee tail
  +12 cm over 2 rock radii, -6 cm elsewhere near rocks so drifts no longer ring evenly), sand surface smoothed 8 cm where t > 2 cm.
  Sand curvature p99 (0.3-3 m from rock): 0.8.0 4.8, 0.14 16.0, 0.15 1.7. Bedrock ramp halved (6 cm, 2.4 cm/m).
- GOTCHA: veneer.transport explicit diffusion was unstable (coefficient diff*(1+4 at repose) = 1.25 > 0.25): with the steeper moat it
  spiked one cell to 171 m (a giant streaked pillar in player). diff .04 (max .2), t clipped .8 m. 0.13/0.14 builds were clean (z max .52/.54).
- Plates SUNK: top = median sand level round the plate minus 0-2.5 cm, lip .6 (thin), sand laps 5-12 cm over ~65 % of the rim and
  banks to the lip outside (20-45 cm), cracks (plates 1.8-2.6 m, 3-5 cm) filled with sand; colour rock x1.12 cooler.
- Ripples back on open flats (t > 2.5-5 cm, > .25-.4 m from stone); cobble apron at the DOWN-current feet. R16 26/26. Frames f18b.

## 0.16.0 (r16 ask: 0.15 relief + 0.8 pavement body), veneer 0.2.0
- Plates: 3-6 cm stepped lip with one inner terrace and a hard top edge; sand laps the LEE side only; no halo round pavement; plate colour 12-15 % darker and cooler (frame: plate/fine 0.88 player and wide). Scoured lane from the gate past the free colonies (v13_exposed 0.15); pav share key .28, player .27, wide .36.
- One rubble family: soft broken chunks in the rock's own colour, tiered 0.24-0.32 / 0.12-0.18 / 0.06-0.10 m over 0.5-1 m at down-current feet, every piece touching the cluster. Low outcrops (1.3 x 0.6 m along the flow) under free colonies instead of round pads.
- One current: up-current scour bowl, lee drift tail, ripples only on open sand away from stone; shrimp mounds only on flat deep sand.
- ROOT of the wide "zigzag cut-sand walls" (r16 critic): Worley clast domes written into the 5 cm floor heightfield (veneer talus R) made 15-40 cm vertical rims the mesh stretched into pale cliffs. A heightfield cannot hold clasts: the bed keeps a smooth talus apron (2-4 cm lumps) and the clasts are rubble geometry. Open-floor cells steeper than 0.8: 2,827 -> 578 (the rest are plate lips).

## 0.17.0 (in progress; r16 critic: saw-tooth boulder feet)
- ROOT 1 of the facets: `rock` is the plan silhouette, so under bulging boulders the floor stayed bedrock (t 0, hard) while sand outside drifted 5-15 cm higher -> a 5 cm-cell staircase wall in hard colour. Now z and every layer run on under the rock from the nearest open cell (smoothed inside); the soft/hard mesh split follows the layers, not the rock mask.
- ROOT 2: late hard masks (footprints swept to bedrock, plate rims) cut sand after smoothing -> 10-20 cm vertical sand walls (key left, N1). Final angle-of-repose slump (tan 32 deg, never below bedrock, rock cells not anchors); pieces seated earlier sink with it. Steep open cells 584 -> 229, steep sand 6.
- Method review (Fable r17, plans/look/v8/critic/fable_floor_method_r17.md): even lobes = isotropic blur + morphology + arc-length outline noise; next = one flow frame (phi, streamline noise) driving cuesta pavement, ordered bands, phase ripples; pass checks on a 6 x 6 m tile before any pair.

## floor17 0.2.0-0.3.0 (18 Dec, fresh thread; Fable r17 + r17b)
- 0.2.0 roots (implementation, 04637ff): detail tile read coarse arrays with the DETAIL grid's index map (showed a 4x-shrunk wrong
  patch, s grew 3.7 m/m); N normalised over rock cells too (std ~0.1 on water); 1.5*N raw at 0.25 m = a riser per streak; sand
  surface Sc = Bc + tc copied the 5 cm bed where thin (now level by normalised convolution over sand cells, 0.12 m); facing sign of
  the edge check inverted. Cuesta offsets = soft staircase of a 1-D noise of the stream function psi (least squares from phi), so
  walls are exactly flow-parallel (an upstream-trace coordinate jumped in rock wakes). Crag-and-tail colony outcrops.
- 0.3.0 (Fable r17b, plans/look/v8/critic/fable_floor_method_r17b.md): L0 bisected on the PAVEMENT ZONE (> 1.2 m from rock, off
  crags; a surface-class mask), tau term 0.03 x clip(tau, .6, 1.4), ramp 5 cm over 1.2 m, ONE cuesta set (8 cm / 5.5 m), psi noise
  2.0 m, rock cells take the nearest water bed in the level average, SAND RIBBONS: S0 -= 0.10 sstep(0, 2, -Nr) (Nr = N widened
  0.35 m). Revised checks (r17b table): lanes on the coarse whole floor, edges on the open tile 6.7,-5.7,12.7,0.3.
- Result (t34): 11 of 12 pass: lanes aspect 4.4 (79 % of area >= 3), axis 9.9 deg, curvature CV 1.04, crisp in up-current 40 % 1.00,
  walls 0, front crisp .56, non-crisp .90, sand slope p95 6.4 deg, streak 1.2 deg, tile exposure 18 %. FAILS g: front lip 2-6 cm .27
  (bar .40; lane cores 5-8 cm, head corners < 2). Lower risers (6.5 cm) pass g (.40) but drop f to .36; riser width/rib profile sweeps
  are non-monotonic: stopped tuning. Open (Fable): feather .27 (lane flanks soft 4-6 deg) -> judge in lever 2's coarse band.
- Rock + colony tile (-3,-5,3,1) stays for levers 2 and 4. bedforms.py (sand thread, 0.1.0) copied in, not wired (lever 3).
- Tile view: plans/look/v8/floor_r9/floor17_t34_tile.png (top-down + key angle, matplotlib, class albedo; not a rig render).
- 0.3.1: --rig output stage (fields.npz pav/fine/ripple/t/bed + floor_soft/hard.glb, whole lagoon at 5 cm; rig_floor loads it
  unchanged). R16 crags: each free colony's crag height is raised from 10 cm until the process bares its 0.3 m footprint (9/10;
  heights 0.10-0.24 m), tails 0.8 m (1.6 m made 3 m crag zones). Use man_v0421_floor.json (the ceiling's layout) for rig builds.
  In frame (plans/look/v8/floor_r9/f17_inframe/): smooth sand into rock feet clean; crag under the key fg staghorn now a bare hump;
  pavement lanes do not read at key/player (cameras look at foot bands + crag zones; lanes lie mostly outside; value step = lever 2).
- 0.4.0 lever 2 BANDS: sigma = max of flow-distance bands (flow_distance: 8-neighbour relaxation, along-flow cost /1.6 down, /0.8 up)
  from rock feet (w = 1.2 r_eq in 1.4-1.8 m), exposure edges (0.8 m, capped under the rubble cut = coarse lag only) and crag rims
  (0.6 m), + 0.08 N. Rubble (> .6) lies ON any bed (wins over pavement), coarse .25-.6 (no ripples), fine below. Transect check
  (checks_bands, tile -3,-5,3,1): 64 % of 11 rock-foot rays read rubble, coarse, fine in order (each >= .4 m); rubble p50 .69 m,
  coarse .70 m; fails = rays running into colony crag bands. IN FRAME (key, view_value): pav .586, coarse .697, rubble .678 lum p50 ->
  pavement/coarse = .84 (bar .80-.86) but rubble = coarse: the band's value needs its stones (lever 4); key view is ~75 % rubble class
  (bommie cluster = feet + crags). fields.npz now carries rock_top for view_value.
- 0.4.1 lever 4 RUBBLE (behind --set lever=4, OFF by default): Fable r17 sec 4 as written (packed superellipsoids e 2.3-2.8, D 8-28 cm
  graded by sigma, sep 0.42 (Di+Dj), matrix lift .5, sink .45). Checks: cover first 0.4 m .63 (bar .55), 166-397 per foot, D84/D16 2.26
  (bar 3; dropping < 8 cm caps the range: conflict with no-camera-gating). IN FRAME (floor17d_rubble_vs08.jpg, f17d over f08): FAILS
  hard: river-pebble cobble FIELDS over every foot + crag band, too big, too even, smooth eggs = the r9 "river-pebble ovals" fault
  again (0.10 lesson: rubble = broken reef, fractured fragments + dead branches). Value: rubble .505 vs coarse .622 lum (.81) reads,
  but the form is wrong. R4: the superellipsoid METHOD is the root (same fault twice) -> reuse 0.10's frag_piece/branch_piece forms,
  band from rock feet only (not crags), D max ~15 cm, cover only in the first 0.4 m. Ask Fable before another rubble round.

## No more stone sheets (game_floor.py 0.5.0, generator 0.9.0, coral_base.py 0.1.0, shed_rubble.py 0.3.0; 22 Dec 2026)
Nine rounds laid limestone sheets on the sand. Critics named them, in turn: tinted sand, rug, decal, puddle, swollen pillow, slug. The last (0.8.1 at every rock,
PR 426) lost 6 of 8 (project files plans/look/v8/critic/critic_gfl26_floor.md). ROOT: the form itself. A sheet's outline is drawn at one height, so however it is
painted or bevelled it lies ON the sand; a calm lagoon floor shows no such thing. What it shows is sand, the reef's own broken coral where the current drops it, and
rock only where rock comes up through the sand. So:
- The floor is sand (generator, sheets=False). Its scour, lee drift and swells are 0.8.0's.
- Standing rock down to 40 cm under the sand belongs to the rock maker, foot included. The floor lays no stone against a rock.
- A coral that stands out on open sand (10 of 26 hard-seated ones, 6 bases) stands on a low heap of its own old pieces, fused (coral_base.py): pieces of the same
  coral dropped over its footprint, the gaps filled, highest under the colony. The base ends where it passes under the sand; no outline is drawn. The rock maker will
  grow these six later from the same stone as the heads (project files plans/rock/small_heads.json).
- Broken coral (shed_rubble.py) lies in the lee of every rock over 0.45 m and round every coral that sheds, no longer only near the cameras; pieces far from the
  cameras have 30 % of the triangles. A piece falls until it touches.
- Build: v08/layered_floor.py as below, then game_floor.py with --shed <coral_rubble_kit_v3> (both under half a minute).
- First game frame: the heap read as sand, because the game wets the sand's paint and not the rock's: WET .65.
## Next to rock and under corals (generator 0.9.3, low_heads.py 0.2.0, coral_base.py 0.3.0, shed_rubble.py 0.5.0; 22 Dec 2026)
The two critics who gave the bare floor its win (6.5 and 6.5 against 6 and 5, project files plans/look/corner/critics/floor_426.md) asked for three things:
- Rubble looked strewn, and one twig cluster repeated in the open. First one pile of 7 chunky pieces per rock, only in its lee (0.4.0): critics saw putty
  lozenges dropped at random, because the choice of the fullest pieces kept exactly those without a fork or an edge. Now (0.5.0) a piece must still show what it broke
  from (FORK: its volume against its hull's), lies tilted with one end in the sand, and comes in twos and threes. Sunk half, a fork looks like a row of pebbles, so a piece lies a quarter sunk (BURY). 43 pieces, 22k triangles (376k on the old floor).
- Corals on open sand stood on a heap of pieces, then (0.2.0) on a rounded lump: a height field with noise. Two critics of the first round
  (project files plans/look/corner/critics/floor_437.md) called those grey buns. A height over the ground cannot hold a step that juts out or a broken face, so no
  setting would have cured it. Grown with the rock maker's low beds (low_heads.py 0.1.0) they had ledges, and critics read the undercut rims as slabs laid on the
  sand. Now (0.2.0) each is two or three dead massive corals grown into one another: domes widest under the sand (SUNK, base), worn tops, the colony's knobs on the
  flanks (KNOB) and one patch of borers' pits. Without knobs and pits the domes looked like mud: calm big shape AND detail where something causes it.
  What lies more than BURIED under the sand is not drawn, so the triangles go to the part that shows. PICK = the seed per site.
- Hard lines at rock feet. The generator (0.9.2) lets the sand answer the rock: a wide bank in the lee whose height follows the whole head and not the low
  shelf beside it (bank_l, bank_h), a shallow scour where the current meets the rock (scour_h), and a foot line that laps unevenly (lap_h, lap_m; it only ever rises, else it bares the pavement slab under the ledge, and never covers the rock under a living coral).
- Build: the heads need the rock maker (engine/godot/tools/reef_rock, 0.5.0 or later) and a Python with numba and xatlas, about 5 minutes:
      python3 tools/floor/low_heads.py --help        # --try 1,2 = a clay sheet of forms and seeds to choose PICK from
      python3 tools/floor/game_floor.py ... --shed <kit> --heads <folder low_heads.py wrote>
- Woven pattern in a coral's shadow: not the floor. The sun's soft shadow looks for a caster with 12 samples over a disc far wider than a branch and misses it
  (light_angular_distance 0 removes the pattern, contact shade off does not). Owner: the water and light thread.
## The floor in the game (game_floor.py 0.4.0, generator 0.8.1: superseded above, except for the frame, the heights and the sand mesh, 22 Dec 2026)
Key frame parity (project files plans/look/keyframe_parity_dec22/PLAN.md): the ceiling stands on floor 0.8.0, the game drew its smooth sand tiles.
- Build (generator = tools/floor/v08, 0.8.1; 0.8.0 is commit 320203a; tools/floor/layered_floor.py is the later 0.16 line, which did not win):
      python3 tools/floor/v08/layered_floor.py engine/godot/world_dress/lagoon_v8.json <style_nemo pieces> --out /tmp/floor08 --knolls drop --bounds=-19,-8,24,40
      godot --headless --path engine/godot --script "$PWD/tools/floor/print_yaw.gd" -- res://world_dress/lagoon_v8.json      # -> --yaw
      python3 tools/floor/game_floor.py --floor /tmp/floor08 --manifest engine/godot/world_dress/lagoon_v8.json \
          --level engine/godot/assets/world/lagoon_base --pieces <style_nemo pieces> --yaw 53.1744092 --out engine/godot/assets/world/lagoon_floor
- A map bigger than -19,-8,24,40 (outer islands: --bounds=-43,-33,50,62) adds sand round the garden and keeps the garden's own dunes: the noise is anchored to that rectangle (HOME in v08/layered_floor.py).
- Game: on for lagoon_v8 (world_dress/layered_floor.gd); AO_FLOOR_LAYERS=0 = the level's plain sand, a folder = that pack. Rebuild the pack whenever lagoon_v8.json changes version: the game refuses a stale one.
- Heights: level ground + built height + rock fit (a rock is rigid and seated at its origin, so its foot keeps the level height of its origin; max 4.4 cm).
- floor_hard is NOT drawn as rock: with plates.glb present the rig draws it as coarse sand (rig_floor.py pavc = hashc), so the pavement seen in the ceiling is
  the plates. Its heights are in the sand. The rig's coarse-sand tint (key view 42 % of the floor) has no counterpart in the game's sand paint yet.
- Pack for layout 0.4.26: key view pavement .271, rubble .029 (ceiling .317, .026; bar 20 %); sand within 3 mm near the cameras; no stone or plate rim over
  the sand; colonies on hard ground 26 of 26; 250k triangles more than the nine tiles it replaces. Checked by engine/godot/tests/test_layered_floor.gd.
- 0.2.0, from the first key frame: (1) kf_coral_rubble (laid on the old sand banks) hung in the air under the key ledge: its 56 pieces are laid again one by
  one on this floor (coral_rubble.glb) and the dress item is not built; the float check covers them; (2) the rocks' painted sand film (seat_y, a level band)
  hung over the lower sand as a pale wall: off with this floor; (3) faceted sand on steep banks near the camera: normals of the drawn mesh instead of the
  5 cm field's, and the near error bar 4 -> 1 mm.
- 0.3.2, from the blind pair it won: (1) bone-like bits on the gate's plate: 37 of the 56 loose coral pieces lie UNDER the built floor in the layout, so the
  Blender frame never showed them; left out; (2) grey-teal staghorns, orange lump: the rocks' sand film had been switched off for the corals too; only rocks
  lose it now. Open: the plate's edge reads as a decal (lip + drifted sand).
- 0.4.0, the floor from anywhere (Gary 22 Dec: root fixes, not only matching Blender). 0.8.0 laid plates and stones for named items near the four
  cameras: plate share of the ground within 3 m of a rock .139 inside 4 m of a camera, .034 at 4-8 m, 0 beyond. Now by cause, at every rock:
  * generator 0.8.1: a bare plate where the current runs fastest along each foot, an apron of stones in each lee (every_rock); corners tighter than the bevel
    are rounded first (they tore the plate tops: 74 pinholes, now 0); a stone block whose sides all fell on one half is closed; the plate's foot follows falling sand.
  * rim_sand: the current scours the sand 4 cm at a plate's foot and drifts it over the up-current rim in patches, so the plate has an edge to read.
  * slump: sand steeper than its angle of repose slides (14-25 cm teeth stood at plate rims).
  * sand within 3 mm of the built surface near all hard ground, not only near the cameras.
  * plate_form: a plate's top is worn into low rises (3 cm) that carry the rocks' own turf. Flat and pale it read as a rug from 1.5 m. Sand painted in the
    hollows was tried and dropped in the preview: pale discs, the worst item of an earlier critique.
  * open sand coarser away from rock (2.5 cm error from 8 m on), small heads shed fewer, smaller stones: the whole 91 x 96 m square costs +573k triangles, 2 min.
  * engine/godot/tools/floor_lab.gd: several packs from several cameras in one load of the game (first picture in 6 min instead of 32).
  * plates and stones in 6 m squares: one mesh round the whole lagoon always counted as near, so it never coarsened or culled. The sand casts no shadow.
- Two levers on top, each its own pack folder (AO_FLOOR_LAYERS=<folder>), neither in the shipped pack:
  --shed <coral rubble kit folder>: the rubble is broken coral under the colony that shed it (shed_rubble.py), in place of the dress's loose coral bits; the
      built floor's stones stay (the Blender frame has them). 182 pieces in 5 piles, 337k triangles added in all. Shape checks 5 of 6: creases over 60 / 30 deg
      .028 / .16 miss their bars .01 / .12. The first pack (0.1.0) lost on sight: no pile stood in the key view, because the choice of piles did not ask
      whether a rock stands in front and kept them 2.5 m apart. Look at a pack with pack_view.py (20 s) before a game render (20 min).
  --lag: the sand carries the Blender floor's coarse-lag paint (COLOR_0 = the lag's dry paint, alpha = share of plain sand; ground_surface lag_vertex), under
      the wet law. Its shell flecks and the meadow's dark bed are left out. 300k triangles added in all (the paint's bends need 7k more).
      NOT ADOPTED on its own numbers (key view, 22 Dec): sand minus plate is L* +6.0 near / +4.2 mid in the Blender frame, +6.0 / +4.9 in the game with the shipped
      pack, and +1.8 / -0.3 with the lag paint: the plates vanish into the sand (r10's lesson again). The game's floor as a whole is 3 L* lighter and 3-4 b* warmer
      than the Blender frame; the warmth is Gary's pick for the sand.
- Final floor (22 Dec, 0.9.5): no loose pieces (`game_floor.py --shed none`), clean sand as in the locked garden picture. `raster_rock` samples every face finer than a cell; sampling corners and centres misses coarse bottom caps, and then a rock's inside reads as a roof. `G.ceil` = lowest underside above the bed; the bank of sand stops where it is 10 to 90 cm.
- Ripples (23 Dec): `ripples.py` = grown wave ripples as height, for ground seen from 1 to 8 m; `garden_sand.py` puts them on the garden key frame's ground. Turn the swell so that the sun rakes across faces the camera sees: with crests square to the view the shaded sides hide behind the crests. Needs `water_sand_slope` 2 to read through the light net. Not in the lagoon's floor yet.
- Coarse shell sand (23 Dec): `garden_sand.py --lag .75` sorts broken shell into the ripple hollows (mesh colour = its paint, alpha = the share of plain sand); `lag_grain.py` = the tile of single pieces the ground shader draws up close (`LayeredFloor.with_lag`), an even tone past about 5 m. Keep the pieces near the sand's own colour and spread evenly: orange and clumped read as rust stains.
- The calm garden's ground (24 Dec): `garden_sand.py <pack> <out> --ledge --height .055 --wave .48 --swell .1,1 --bend .7 --calm .6 --aniso .05`. Its shape is `garden_ledge.py`, the picture's own formula with everything past the lip filled to 32 degrees, because the formula falls at up to 74 and loose sand cannot stand so. Needs numba. Without `--ledge` the old garden's sand comes out as before.
  It writes `<out>.json` beside the mesh, what this ground asks of the sand shader (`LayeredFloor.ground_of`; the stage reads `mesh/sand.json`): `own_ripples` 1 (built ripples: the shader's drawn ones, which run another way, stay off), `sand_slope` 2, `sand_paint` (this place's cream; the lagoon keeps #f0e1c0).
- What made the garden's sand look lumpy (24 Dec), in order of weight: 1. the light net: round blue pillows 60 cm wide are the waves' light, not form. At 9 m the level's `net` .9 gives the lane L* sd 9, the approved picture has 3.1; -.2 gives 3. 2. the shader's drawn ripples across the built ones. 3. ripples that ran along the view (swell .82,.57) and stood 45 mm. Check form with the net low first, then light.
- A ground that falls away needs nothing flat under it: the stage laid its endless sheet 60 cm under the lane and hid the whole fall (a pale floor past the lip). It now lies under the lowest point of the ground.
- Lagoon ripples (23 Dec): `game_floor.py --ripples` (lagoon_ripples.py) lays the same ripples and shell on the lagoon's open sand, across its swell; none within half a metre of rock or coral, none under grass. The pack brings its own sun slope gain (floor.json `sand_slope` 2, the shader's `slope_k`), because in 2.4 m of water the light net hides ripples at 1. Tried first: single shell pieces everywhere (share .16, tile .8 m). Up close, a metre from the eye, they read as litter; now shell lies only in the hollows, paler and finer. Ripples of 42 cm took 2.2 million triangles, 56 cm take 1.46.
- Sand settles on flat rock (0.6.3, 23 Dec): a rock's foot ends in a narrow, nearly level toe 1 to 5 cm under the sand, and wherever the sand dipped the toe came through as slivers and pale flat patches (1.06 m2 in the lagoon, ripples or not). `drape()` lays 3.5 cm of sand over rock flatter than 30 degrees that lies between 3.5 cm under and 8 cm over the sand; what stands higher is a ledge and shows. The faces are picked by their own height (`flat_rock`): the toe runs out right under the wall, so a map of the rock's top never sees it. Left: 0.23 m2 (`rock_in_surface_m2`, test LF9). It raises sand by up to 11.5 cm at rock feet, so corals growing there must be seated again on a new pack.
- A wide coral has its own stone (coral_base 0.4.0, low_heads 0.3.0, 23 Dec): corals on open sand with a foot 45 cm or wider share no stone (three pillars stood on one long slab). The stone is 3.5 cm high under a young one and 9 cm under one over 1.35 m, and its top follows the foot's own outline, 2.5 cm wider: a round dome left the foot hanging up to 10 cm at its edge, which LF5 does not see (it asks what lies under the middle). Sand has run up against such a stone to 7 cm under its top and falls away at 1 in 3 (coral_base RIM, FALL): on the bank by the arch the tall pillar's stone stood 34 cm bare on its low side and read as a cut plinth; now 10 at most. `low_heads.py --only <k>` keeps the other stones; sites are numbered by the order of the layout, so a site more or less moves the numbers in PICK and the head_<k> files.
- Second round of the calm garden's sand (24 Dec): `--cell .025 --seed 17 --height .02 --fine .032,.19,.55,.83` adds a finer train of ripples on top (3 cm high, 19 cm apart) and lowers the long waves. Look where the sun stands before choosing a swell, and film again when the sun is moved: the first try (`--height .055 --fine .03,.26,.6,.8`, made at turn 212) showed one wide grey hollow at turn 244. It sat in the same place whatever the seed: a dark spot of the light net over a dip of the lane, made deep by the slope gain. Lower long waves, closer crests, `sand_slope` 3.5 and the net at -.1 cured it. Crests square to the view get no shaded side when the sun stands to the left, so they stand slanted. Triangles: 128,000 of the 325,000 lie past 10 m, because the lane's narrow columns run on to the rim; not cut yet.
- Where the drawn ground ends, the water draws a floor at the level's own depth (`water_floor_y`): a rim that lies deeper shows as a straight edge with plain blue under it. `garden_ledge.bottom` climbs back to the lane's level past 60 m.
- Third round (24 Dec): the reef stands on a mound. `picture()` knows only the lip in front, so the ground ran on level to the left, right and behind, and a swimmer saw it end in a straight pale line at eye level. `garden_ledge.sides` lets it slide off all round: level under the stones, corals and lane (`standing()`, `lane()`) and about 1.2 m round them, then loose sand down to the fall's bottom. `rings()` replaces the plain grid with `--ledge`: 172,604 triangles, 18,620 of them past 10 m (was 324,696 and 127,902). Lane within 4 mm of the one before; the ground under each coral within 5 cm. A new reef pack needs a new build, because the mound follows what stands on it.
- Fourth round (24 Dec, after the judges' "no ripples, pebbles or shells"): `--small .04,.16,.72,.69,1.6` = a third train right before the eye, crisp, its crests square to the sun. Think of the lens first: at the picture's aperture a dot at 3 m is about 7 of 1,440 pixels wide, so 10 cm ripples vanish and 16 cm ones show; over 5 cm high they throw dotted shadow lines. `garden_shells.py` lays the Debris Maker's shells and coral stubs in the hollows against stones and corals, a few together. `--picture` tells it which sand shows, because corals reach further than their feet.

## The calm garden's sand follows its scene (25 Dec 2026)
`calm_garden_level.py --debris <sketch_bake.json>` lays the sand again on every run (`garden_ground.lay`, `garden_feet.Feet`): banks of 5 to 15 cm at every stone's foot, higher on
the side the swell comes from, a seam of broken coral and shell within half a metre, crisp ripples by the reef, longer ones farther off, nearly none beside the pink ledge (REST), broad dunes past 26 m.
- A stone's foot is where its belly comes within 10 cm of the ground, not where it touches: a bank laid at the contact line hides under a round stone.
- A level draws a small thing as far as its SCALE beside its file says: a file of 1 m scaled to 5 cm is gone at 70 cm. Make the file as large as its largest piece.
- What stands on open sand rises and sinks with it. The meeting place (2 m round the middle) keeps its height within 1.5 cm.
- Shell grain on open sand reads as noise (two critics, 25 Dec): it lies only in the seams, and sun-bleached (GRIT).
- A stone's nearly level toe goes under the sand (TOE); left out it looks like a cut-out sheet.

**Ripples must stand across the sun and her view.** Half way in, round (0, -8), the ground had ripples 8 cm high and looked smooth and grey: they ran along her view and along the sun. `HALF` lays its own there, 40 cm apart with fine ones of 19 cm between them, out to 4.6 m. Fine ones 34 mm high threw ragged shadows, 17 mm do not.

**Past 32 m from the reef, at her start too, the ripples are drawn, not built** (`ground_far.glb`, look/ground_surface.gdshader). One even field of them read as stripes, so there `ripple_rest` 1 lets them stand in patches of 2 to 3 m that turn, fork where they meet and fade into calm sand. scene_place.gd sets it for every ground but the first; 0, the default, is the lagoon's sand as before.
