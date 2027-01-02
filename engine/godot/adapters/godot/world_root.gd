## World root 0.1.0 (engine thread): the one Node that puts the shared world state on Godot.
## Owns the key light, the environment, the sky, the camera exposure and the water uniforms, all driven by the world
## clock (core/world/sky_clock.gd, the Unreal sky clock's maths, sun_v184) and the lagoon water
## (core/world/water_optics.gd, core/world/lagoon_water.gd). Merges the old sky_clock_driver.gd, look/sky_driver.gd
## and WaterOptics.push_globals (27 Nov architecture cleanup).
## Shared instances for gameplay: .clock (SkyClock), .state (the clock's last sky_state), .water (LagoonWaterField,
## the WaterQuery contract), .optics (WaterOptics), .exposure (buffer units per nit), .streamer (later).
## Use: add_child(world_root); world_root.attach_camera(cam); world_root.apply(cam.global_position.y) when the clock
## or the eye's side of the surface changes.
## Ports the Unreal clock's write_light() / exposure steps: the key light carries the brightest body (pick_key +
## key_fade), EV100 slides with the light (noon cap 15.5), under water the steady eye sits 0.75 stop below the cap,
## each place has its compensation (calm lagoon +1.2). Under water the key light points along the refracted sun and
## is pre-attenuated to z_ref; water-aware shaders correct for their own depth.
## God rays (look/god_rays.gdshaderinc, lagoonwater v98's, drawn by the underwater view): .god_rays false = off.
## Godot axes: SkyClock works in Unreal's world axes (z up, left-handed); Godot is y up, right-handed. Unreal (x, y, z)
## is Godot (x, z, y): a swap, so a mirror, as Unreal's own glTF import does. The world pieces fix it: the lagoon GLBs
## (island/tools/slice_common.py write_glb) sit in Unreal at (g.x, g.z, g.y) x 100 cm (lagoon slice check P4, bounding
## boxes). The island frame (x east, y north, z up, right-handed) is a different one: island (x, y, z) = Godot (x, z, -y).
class_name WorldRoot
extends Node3D

@export var hours := 12.0
@export var tide_on := true          # the sea level follows the tide (false pins it at the mean, for reference shots)
@export var interior_lux := 0.0:        # > 0: the eye is indoors and meters this light level (lux), not the sky's
	set(v):
		interior_lux = v
		if v > 0.0 and OS.get_environment("AO_SCAT") == "": scat_k = scat_clear()   # a tank's filtered water has no lagoon silt in it (23 Dec: the lagoon's redone light had made it grey); lagoon_share is 0 there too
		if caustics: caustics.lagoon = v <= 0.0
@export var place := "calm_lagoon"
@export var noon_yaw := 0.0
@export var floor_y := 0.0:            # the level's sand (floor tiles sit at y -0.3..0.1; the lagoon's is 2.4 m under the surface). A garden sets its own
	set(v):
		floor_y = v; light_neutral_z = neutral_for(LagoonWaterField.SURFACE_Y - v)
@export var z_ref := 2.0              # depth the key light is pre-attenuated to (eye / fish depth)
const SUN_PANCAKE_M := 1.0   # the sun shadow camera's run-up, m (see KeyLight in _init)
const UNDER_WHITE := {"calm_lagoon": Vector3(0.969, 0.874, 1.249)}   # the key frame diver's white balance (gain measured from the
## Blender rig, Gary card 28 Nov 01:52Z; was v183 daylight 1.0713/0.9914/0.8748). Stand-in for an auto white balance on the water's cast.
const UNDER_WHITE_FADE_M := 0.20      # v183: faded in over the camera's first 0.2 m of depth
## v168 depth colour (art bible 8.8): the camera gives back a share of the colour the water took at its depth.
## Off by default, as in the Unreal lagoon since v176 (Style 16:58Z); depth_colour = true turns it on.
@export var depth_colour := false
## Art direction (27 Nov, Gary: 'art direction trumps'): how much of its colour sunlight and skylight keep on the way
## down to the floor. 0 = the physics (red lost over 4 m); 1 = the light arrives as white as it entered, with the same
## overall loss. The haze along the view (absorption + scattering between eye and object) is untouched.
## Art direction: stops added under water on top of the place's compensation, and the water haze's strength
## (Unreal GlowK, Gary's clarity pick 2.5). Under water only, so the sky above the sea keeps its exposure.
@export var under_exposure_art := 1.0     # Gary picked "Brighter" 27 Nov 17:06Z
@export var fill_occluded := true          # the water's fill light goes through Godot's ambient, so SSAO / SSIL occlude it (false = as before, unoccluded)
@export var cdom := 0.015                  # art lever (a real condition): yellow substance in the water. 0.015 = clear lagoon water: blue outlasts green,
                                           # so distance fades to blue (Gary card 28 Nov 03:03Z; was 0.05, the old key frame; Unreal 0.03)
static func scat_clear() -> float: return (0.80 if GLOW_DE else 0.20) if STYLE == "nemo" else 0.40   # without the lagoon's silt
@export var scat_k := float(OS.get_environment("AO_SCAT")) if OS.get_environment("AO_SCAT") != "" else (1.6 if REDONE else scat_clear())   # style A: b(550) 0.04 with the delta-Eddington haze (blind pair gde won 4/4 both runs, 21 Dec; the clearest Case-1 open ocean, 0.044); 0.20 with the old lobe (gscat 19 Dec); AO_SCAT=0.4 = Unreal LOOK_SET;   # art lever (a real condition): particles in the water; less = clearer
@export var sky_fill_k := _envf("AO_SKY_FILL", 0.8)              # art lever: share of the sky's light that enters the water (1 = physical: 11 % of the light on the
                                           # 4 m sand at noon). The key frame (Blender, 28 Nov passes) has 7 %: 0.6 here. Feeds the fill, the GI's
                                           # water light field and the haze alike. Gary picked 0.8, between the two (card, 28 Nov 02:02Z).
## the sea's RMS slope for the sun's spread under water: 0.09 = the approved key frame v7c's waves (lmin 0.15 m, wind 2.5 m/s; its 8
## sun lenses spread p50 1.1 deg, a disc of 3.1 deg diameter has that median; this gives 3.0). Was 0.06 (old key frame A).
@export var sea_rms_slope := 0.09
const SUN_DISC_DEG := 0.53
const SDFGI_RESET_STOPS := 3.0
@export var under_white := Vector3.ZERO      # look check: the under-water camera balance (zero = the place's UNDER_WHITE)
## The lagoon's seabed out over the reef and down the drop-off (core/world/bathymetry.gd; the water reads it in
## look/sea_bathy.gdshaderinc, the drop-off's seabed is adapters/godot/reef_terrain.gd): the reef flat starts
## lagoon_radius m from lagoon_centre (Godot x z). Radius 0 = no reef (the lagoon goes on for ever).
@export var lagoon_centre := Vector2.ZERO
@export var lagoon_radius := 150.0
@export var ocean_depth := 1000.0
## the angle (deg, atan2(z, x)) of the reef's first stress-test sector (the vertical wall; Bathymetry.SECTOR_NAMES)
@export var reef_sector_deg := 0.0
func bathymetry() -> Bathymetry:
	var b := Bathymetry.new()
	b.centre = lagoon_centre; b.radius = lagoon_radius; b.ocean_depth = ocean_depth; b.lagoon_d = LagoonWaterField.SURFACE_Y - floor_y   # the mean level: the seabed does not follow the tide
	b.sector_deg = reef_sector_deg
	return b
## Under a roof of rock (a cave), the share of the open water's sky light and haze that is left where the eye is: 1 = open water, as
## everywhere until now. Written by adapters/godot/sky_share.gd, which measures how much open sky stands over the eye. STAND-IN: one
## number for the whole view, by the eye's place (as _eye_floor_d); a hall seen from outside its mouth is not darkened. The sun itself is
## right already: the rock casts its shadow. Real answer (each place its own share) = the water and light thread's.
var roof_light := 1.0
@export var water_type := 0.0              # 0 = the lagoon's water, 1 = the open ocean's (WaterOptics.optics); between = a blend (shelf)
## The water the eye is in (deep water thread, 11 Dec: 250 m out over the abyss went pure black): the water's a / b / bb
## followed water_type alone, which nothing set, so 250 m down over the open ocean the light fell through the LAGOON's water
## (blue loss 0.054 /m: 2^-19 of the daylight at 250 m) where the open ocean's (0.023 /m) leaves 2^-8, the real twilight zone.
## Now it follows the seabed under the eye (WaterOptics.eye_optics); over the lagoon exactly as before. AO_EYE_WATER=0 = old.
static var EYE_WATER := OS.get_environment("AO_EYE_WATER") != "0"
var _eye_floor_d := 0.0
func _water_optics() -> Dictionary:
	if not EYE_WATER: return WaterOptics.optics(cdom, scat_k, water_type)
	return WaterOptics.eye_optics(cdom, scat_k, water_type, _eye_floor_d)
# weather (28 Nov, look thread; promised to the water surface thread, which wires foam and haze to it): cloud cover 0 clear ..
# 1 overcast. SkyClock.overcast splits the light (Kasten-Czeplak): the sun's beam fades (shadows, caustics, glitter, the disc and
# the moons go with it), the sky's share grows, and the dome blends to the CIE overcast deck (look/sky_overcast.gdshaderinc).
# Pushed as the global sky_overcast. AO_OVERCAST in the shot tool.
@export_range(0.0, 1.0) var sky_overcast := 0.0
@export var motes := true                 # marine snow under water (blind critique r1 row 6); AO_MOTES=0 in the shot tool
@export var gi_k := 1.0                    # art lever: GI strength (SDFGI energy). 1 = physical (the water's fill + the sand's real bounce)
## Bloom (bloom thread, 28 Nov): the key frame's camera veiling glare, done in the AgX pass (look/bloom.glsl).
## bloom 1 = the key frame's glare (develop_v7.py bloom 1), 0 = off; bloom_thr in exposed units (0.18 = middle grey).
@export var bloom := 1.0
@export var bloom_thr := 4.5
## "glare" = the key frame's camera glare (energy kept, only true highlights: sun, glints); "glow" = the art bible round 6 soft
## glow (added on top of bright areas from ~L* 78, mostly wide halo). set_bloom_style() sets threshold, strength and PSF.
var bloom_style := "glare"
## Tone curve (Gary 14:40Z, 28 Nov, Style choices page "Medium"): "godot" = Godot's built-in AgX with a tight, subtle soft glow
## (SOFT_GLOW: halo only on true highlights, no veil, clarity kept), the game default. "unreal" = the ported Unreal AgX pass
## (look/agx_post.glsl) with the key frame glare above, the default until then; kept as a setting (AO_TONEMAP=unreal, test level "agx").
## the ported grade ahead of Godot's curve (set_agx): AO_PRE_GRADE=1 everywhere, =2 deep and night only (near sand keeps its warmth)
## Gary picked C (28 Nov 17:20Z, Style choices "Grade under the tone curve"): deep and night only is the default; AO_PRE_GRADE=0 off
static var _pg := OS.get_environment("AO_PRE_GRADE") if OS.get_environment("AO_PRE_GRADE") != "" else "2"
static var pre_grade := _pg in ["1", "2"]
static var grade_deep_only := _pg == "2"
## teal trim under Godot's curve (Gary 28 Nov 15:47Z, "reduce the teal slightly"); runs in the AgX pass's mode 3
## deep darks lift under Godot's curve (stops; 0 = off until tuned on the Mac set): far water's darks only (look/agx_post.glsl)
## 2.0 with the stretch (agx_effect.deep_stretch) matches the picked lifted-blue abyss looking down, top to bottom:
## rows 5/82/146, 0/41/88, 0/36/80 vs the pick's 13/80/150, 1/42/98, 0/25/70 (cloud check 28 Nov)
static var deep_lift := float(OS.get_environment("AO_DEEP_LIFT")) if OS.get_environment("AO_DEEP_LIFT") != "" else 1.0   # Gary 11 Dec pick C (was 2.0 with stretch 3)
## art levers for the mood options (28 Nov, look thread; Gary picks on the Style choices page): stops of extra night eye under
## water (moonlight under water sits ~6 stops below the ported night eye's floor, so it reads black), and stops of dimming
## above water through twilight (the eye opens so far at dusk that sun 4 deg down reads as day)
static var night_under_lift := float(OS.get_environment("AO_NIGHT_UNDER")) if OS.get_environment("AO_NIGHT_UNDER") != "" else 2.0   # Gary picked +2 (29 Nov 02:37Z): night stays dark, lit by its sources
## moonlit nights (Gary 4 Dec: the moonlit first night "looks off"; critique: day-for-night, too saturated): the under-water
## night lift with a moon up (AO_NIGHT_UNDER_MOON; unset = night_under_lift), blended in by the moons' light at the surface
## (0.02 .. 0.1 lux), and the scotopic colour loss at night (AO_NIGHT_DESAT: saturation x (1 - k x night weight))
static var night_under_moon := float(OS.get_environment("AO_NIGHT_UNDER_MOON")) if OS.get_environment("AO_NIGHT_UNDER_MOON") != "" else 1.0   # moon up: +1 (4 Dec cloud options; +2 read as day-for-night)
const MOON_GLINT := 0.65      # share of the moonlight on the sea that lies as one calm path, not as flakes on each wave (look/sea_top sea_glint_soft)
static var night_desat := float(OS.get_environment("AO_NIGHT_DESAT")) if OS.get_environment("AO_NIGHT_DESAT") != "" else 0.5   # half the colour at night (scotopic; 4 Dec options)
var lamp_eye := 0.0      # 0 .. 1: she sits in lamp light by night (a ship's lit cabin, vessel_rig.gd): an eye that is used to lamps sees in colour
static var twilight_dim := float(OS.get_environment("AO_TWILIGHT_DIM")) if OS.get_environment("AO_TWILIGHT_DIM") != "" else 1.5   # Gary picked dusk dimmed 1.5 stops (29 Nov 00:45Z)
## stops of dimming under a heavy deck (overcast squared, so a light cloud barely moves): the eye adapts to a storm's light as to
## noon's, so a storm read bright and airy (mood test 28 Nov); the mood wants heavy
static var storm_dim := float(OS.get_environment("AO_STORM_DIM")) if OS.get_environment("AO_STORM_DIM") != "" else 2.5   # Gary picked storm D (29 Nov 00:54Z)
## share of colour taken out under a full deck (x overcast^2): a storm's lagoon goes grey-green instead of holiday cyan
static var storm_desat := float(OS.get_environment("AO_STORM_DESAT")) if OS.get_environment("AO_STORM_DESAT") != "" else 0.45
## Style candidates (Gary 12 Dec, two-style comparison, plans/look/STYLE_AB.md): AO_STYLE=nemo = style A (Gary picked A 12 Dec 20:12Z; abzu dropped), unset = today's look.
## Water's share (look thread): nemo = today's physical water (shallow haze full, the deep dial below the knee) + w_nemo grade. Env levers win.
static var STYLE := AoStyle.current()
## the haze's phase (look/water_physics AO_GLOW_DE): delta-Eddington for style A (blind pair gde won 4/4 both runs, 21 Dec); AO_GLOW_DE=0 = the old lobe, =1 forces it on
static var GLOW_DE := OS.get_environment("AO_GLOW_DE") == "1" or (STYLE == "nemo" and OS.get_environment("AO_GLOW_DE") != "0")
## THE LAGOON'S WATER AND LIGHT, REDONE (water and light thread, 22 Dec 2026; Gary: "root fixes, instead of just trying to match keyframe in
## blender"). One set, on together in style A, each with its own switch below; AO_LAGOON_LIGHT=0 = all of it off (the look of 97b6c1f).
##   distance: AO_FAR_PAINT, AO_FAR_TINT, AO_SCAT and AO_SILT_M (silt, thinner near the eye), AO_VIEW_RED, AO_GLOW_EXACT
##   light on things: AO_REEF_LIGHT (in place of SDFGI and SSIL), AO_REEF_AO_SHARE, AO_SUN_LINEAR
##   second half: AO_REEF_WATER, AO_REEF_RED (shade blue-violet), AO_MIRROR_FLOOR_E=3, AO_MIRROR_K, AO_UNDER_CALM, AO_UNDER_FACETS (the surface overhead:
##   far waves calm, the reef in it in big soft shapes), AO_SUN_MAP, AO_ROCK_SHADE (one sun map for the rock and the shafts)
static var REDONE := STYLE == "nemo" and OS.get_environment("AO_LAGOON_LIGHT") != "0"
static func _pick(k: String, redone: float, old: float) -> float: return _envf(k, redone if REDONE else old)
static var MIRROR_FLOOR_E := OS.get_environment("AO_MIRROR_FLOOR_E") == "1" or (STYLE == "nemo" and OS.get_environment("AO_MIRROR_FLOOR_E") != "0")   # the floor mirror at its true energy (sea_under; blind gfe399, 21 Dec)
static var teal_trim := float(OS.get_environment("AO_TEAL")) if OS.get_environment("AO_TEAL") != "" else (0.0 if STYLE == "nemo" else 0.2)   # water hue 189 -> 194 deg at the key frame, sand unchanged
const VIEW_FAR_M := 6000.0      # the camera's far plane, m: past it the sky draws the far sea (look/sky.gdshader)
const GRADE_FAR_M := 40.0       # deep-only grade: whole by 40 m away (open water), none nearer than 10 m
const GRADE_DEEP_M := Vector2(4.0, 15.0)   # deep-only grade: the eye's depth where it starts and where it is whole
const GRADE_SAND_M := Vector2(8.0, 20.0)   # deep-only grade: the floor's depth below where it starts and where it is whole
static var tonemap := OS.get_environment("AO_TONEMAP") if OS.get_environment("AO_TONEMAP") != "" else "godot"
## the picked Medium values (look thread renders 28 Nov, key frame shot 09: L* p2/p50/p98 35.6/60.7/87.7, detail 4.46 vs v7c 4.41).
## Glow levels 2-3 only (level 5, Godot's default wide level, veiled the whole frame), screen blend, about half the old 0.3.
const SOFT_GLOW := {"glow_levels/1": 0.0, "glow_levels/2": 1.0, "glow_levels/3": 0.6, "glow_levels/4": 0.0, "glow_levels/5": 0.0,
	"glow_levels/6": 0.0, "glow_levels/7": 0.0, "glow_blend_mode": Environment.GLOW_BLEND_MODE_SCREEN, "glow_hdr_threshold": 2.0,
	"glow_intensity": 0.12, "tonemap_exposure": 0.76, "adjustment_enabled": true, "adjustment_contrast": 1.07, "adjustment_saturation": 1.02}
## The sunny lagoon's finish (22 Dec). AgX greys colours as they get brighter and is made to be followed by a "look" that gives the strength
## back; SOFT_GLOW gives 2 %, so the lagoon had half the colour of the picture Gary locked as the style (project files plans/look/STYLE.md).
## FILM_CON = the curve's own contrast (Godot's 1.25), FILM_SAT = the strength after it. In full sun, under water, in the lagoon only (as SUN_EV), and in the air over it (FILM_AIR below):
## dusk, grey days, night and the deep were picked by eye on the old finish and wait for their own before and after. AO_FILM_CON=1.25 AO_FILM_SAT=1.02 = before.
const AGX_CON := 1.25
## A level's own water, from its manifest's "water" (world_dress/dress_cell.gd hands it over and takes it back). Every key may be left out; the
## lagoon's value stands then, as it does where the switch on the right is set:
##   "water": {"depth": 9.0, "cdom": 0.05, "contrast": 1.3, "strength": 1.45, "warmth": 3.0, "eye": 1.0, "glow": 0.85}
## "ev_sand" how many metres down the sand lies for which those stops were set (left out = everywhere the same): over shallower ground, where the sun has lost less on its way, the eye closes by just as much (rise_stops)
## "silt" scattering past clear water, "clear" how many metres in front of the eye the haze takes to come in (0 = only the silt does, over SILT_M), "red" the share of red a diver's eye gives back, "ev" stops of exposure under water, "ev_top" the stops an eye gives up as it rises to the bright water by day: whole at the surface, none from .6 of "neutral" down, "sand" x the ground's paint, "sand_pale" the share of its colour taken out (0 = as painted, cream; 1 = grey), "sand_slope" how much its ripples turn
## toward and from the sun (1 = as they lie), "motes" how bright the drifting specks are (1 = as bright again as the water behind them),
## "motes_n" how many to a cubic metre (20), "motes_far" the share of them farther than 2.5 m (1; 0 = none), "motes_mm" how large (6), "motes_near" how near the lens they come (.3 m), "motes_churn" how wildly they roll (1), "motes_tint" their own colour (see _set_motes), "net" and "net_to" the ripples' light net on
## the ground: its strength (0 = as it falls) and how many metres from the eye it is seen, "net_size" how large its cells are in water deeper than 3.5 m (1 = as this sea folds them; .5 = half as wide), "film", "film_ev", "film_strength", "film_contrast" and "film_blue" see LOOK_FILM, "film_top" how bright a light ends at white (left out = AgxEffect.FILM_TOP, open sunlit sand; a cave whose sun is weaker says its own, or its brightest sand ends at grey),
## "far_soft" how wide a far point spreads in the water before the eye, degrees (0 = all sharp), "far_soft_from" up to how many metres nothing does (look/agx_post far_soften).
## "veil" the share of every point's light that spreads softly round it (0 = none, 0.1 = a gentle glow; look/agx_post.glsl),
## "whole_sky" the colour of the light in shade: 1 = the whole sky's over the sea (true), 0 = the deep blue straight up, "shade_white" how far the eye takes that blue back out of it (0 = none; 1 = shade shows a thing's own paint, as the locked pictures have it), "shade_lift" how far the eye reads into deep shade (0 = none; .5 = a ninth of the light is seen as a third), "fill" the share of the sky's light that enters the water (1 = true)
## "own" the light that falls from one branch, fold or finger of a thing to the next before it comes out, in the thing's own colour (1 = true, 0 = left out: hollows read too dark and too
## grey; look/reef_light.gdshaderinc ao_own)
## "shade_deep" how much faster than true the water's light falls off where a spot is closed in, between twigs and at a stone's foot, toward blue-violet (0 = true, 1 = a gap half open keeps about half of it; look/reef_light.gdshaderinc ao_own)
## "under_hue" how far the water's surface seen from below takes the water's own blue in what it mirrors (0 = true: a mirrored cream floor shows as green blots), "under_pale" how far each window of
## sky in it turns from blue to pale daylight (0 = true), "under_soft" how much of its contrast is taken out (0 = true, more the lower the look), "under_crisp" how far each bright ripple's blurred rim is drawn together to an edge (0 = true; works with "under_pale"), "under_band" how plainly the waves far off that tip toward the eye catch pale light, 15 to 28 degrees up, where there are no windows (0 = not), "under_patch" how far each pale patch gets a firm, uneven edge (0 = not; for a sea whose small waves "slick" took; only at the sun's "glints", if it names any), "under_inside" the small ripples inside wide pale patches (0 = none), "under_top" how bright such a patch may get, x over the level water (0 = as it falls), "under_long" the shortest wave it is drawn with, m, "under_foam" how much of the sea's foam shows in it (1 = all; a sheltered place has little), "under_edge" how
## soft the edge of each window of sky in it is (0 = true, 1 = as at sunset), "under_reef" how strongly it mirrors the reef (1 = true)
## "night_desat" the share of colour the eye loses in the full dark (0.5 = half; a place that glows by night keeps more)
## "glow_beams" the share of that light the sun's beams take, on the scale of "glow" (left out = none of it: beams of water's true strength; more is an art gain; more than "glow" = silty water, whose beam sends out more than the water round it)
## "beam_deep" how many metres down the waves still gather the beams (left out = to the floor under the eye). Over a floor 30 m down every ripple is magnified until the beams jump from picture to picture; silty water has blurred them long before (kelp, 2 Jan 2027)
## "beam_edge" x how wide the rim of a rock's shade spreads in the beams (1 = the sea's own waves and one scattering; silty water scatters the light many times on its way down: 2 to 4). The air of the place only, the ground keeps its own rim
## "floor_sun" the share of the floor round a thing that lies in the sun and sends its light back up (1 = all of it, bare sand to the horizon; a place with reefs and gaps of sun has far less, and its shade is lit from above again)
## "fill_form" how far the water's soft light comes from the sun's side rather than from straight up (0 = straight up, .8 = nearly along the sun's own way): the far side of a thing turns to shade
## "shade_water" how much of the water's own blue-green light a cast shadow still gets however closed in it is (0 = none on top: the deepest hollows go black; look/reef_light.gdshaderinc)
## "coral_lit" how far the corals take light as any round thing does, a sunny side and a shade side (0 = their pale coat glows along every outline), "coral_grain" 1 = their skin up close as fine bumps (0 = soft dents and ringed cups; look/coral_life.gdshaderinc)
## "slope" the slope of the waves overhead (rms) that widens the sun's disc: how soft a branch's shade has grown when it reaches the sand (left out = the lagoon's .09; a sheltered place .03: crisp)
## "ev_dim" stops brighter by night, at dusk and in a storm under a sky that has its own numbers for below (dark corals close by need more than open water: at one setting the garden was black and the open sea a grey day); "ev_storm" the same for a storm alone, where a place needs more then than at night (left out = "ev_dim"; the coral trees, 16 m down: black in a storm, and by night they have lamps of their own); "murk" x how brightly a storm's haze shines there (deep down little light is left to light it: 2.3 keeps the far trees in grey-green murk, not in black)
## "night_glow" x the light the open water itself sends the eye in the full dark (1 = true; more = a deep blue night behind things, not black)
## "white_green" the green in the diver's white balance (left out = the lagoon's, UNDER_WHITE; more = less pink)
## "neutral_true" 1 = above "neutral" the light fades as the eye sees it fade in such water, not by the plain mean of its three colours (open water deeper than about 10 m needs it)
## "neutral" how many metres down the eye still gives the light its red back (left out = neutral_for: the level's own sand down to 12 m, 3 m in the open sea). A deep place whose
## own colour must hold, the coral trees at 20 m, says its depth here; the water between things and the far blue stay as they are
const LEVEL_WATER := {"depth": "", "white_green": "", "neutral_true": "", "neutral": "AO_NEUTRAL_Z", "cdom": "AO_CDOM", "contrast": "AO_FILM_CON", "strength": "AO_FILM_SAT", "warmth": "AO_SUNNY_WARM", "bounce": "AO_BOUNCE_WARM", "eye": "AO_FLOOR_EYE", "glow": "AO_SUNNY_GLOW", "whole_sky": "AO_SKY_HUE_IRR", "shade_white": "AO_SHADE_WHITE", "shade_lift": "AO_SHADE_LIFT", "shade_deep": "AO_SHADE_DEEP", "motes_n": "", "motes_mm": "", "under_hue": "", "under_pale": "", "under_foam": "", "under_soft": "", "under_crisp": "", "under_band": "", "under_patch": "", "under_inside": "", "under_top": "", "under_long": "", "under_edge": "", "under_reef": "", "fill": "AO_SKY_FILL", "film": "AO_LOOK_FILM", "film_ev": "AO_LOOK_FILM_EV", "film_strength": "AO_LOOK_FILM_SAT", "film_contrast": "AO_LOOK_FILM_CON", "film_top": "", "film_blue": "AO_LOOK_FILM_BLUE", "clear": "AO_CLEAR_M",
	"silt": "AO_SCAT", "red": "AO_VIEW_RED", "ev": "", "ev_top": "", "ev_sand": "", "net": "AO_CAUS_GAIN", "net_to": "", "net_size": "", "net_soft": "", "net_long": "", "net_knots": "", "net_dark": "", "net_hue": "", "sand": "AO_SAND_K", "sand_pale": "AO_SAND_PALE", "sand_cool": "", "sand_seam": "", "gap_dark": "", "sand_deep_shade": "", "sand_deep": "", "sand_deep_pale": "", "sand_deep_red": "", "sand_deep_m": "", "sand_red": "", "sand_far": "", "tint_from": "", "edges": "", "red_to": "", "paint_deep": "", "one_water": "", "mood_sky": "", "sand_slope": "AO_SAND_SLOPE", "far_blue": "AO_FAR_TINT",
	"far_soft": "", "far_soft_from": "", "motes": "", "motes_far": "", "motes_near": "", "motes_churn": "", "motes_tint": "", "veil": "AO_VEIL", "wind": "", "fetch": "", "slick": "", "ripple": "AO_RIPPLE", "sun_ripple": "AO_SUN_RIPPLE", "night_desat": "AO_NIGHT_DESAT", "night_glow": "", "glow_beams": "", "beam_edge": "", "beam_deep": "", "slope": "", "deep": "", "shade_open": "", "floor_sun": "", "fill_form": "", "shade_water": "", "coral_lit": "", "coral_grain": "", "beam": "AO_BEAM", "own": "AO_REEF_AO_OWN", "ev_dim": "", "ev_storm": "", "murk": "", "lee": "", "stream": "", "stream_from": ""}
## "stream" a steady current past this place, m/s, and "stream_from" where it comes from, degrees from north towards east (0 = from the north): the drifting specks show it (Motes.stream). What it does to her
## and to the fish is not in it: they still feel the lagoon's own water alone
## "beam" the share of the sun that still comes as one straight beam (1 = all of it, clear water). Still, silty water scatters much of it on the way down: that part is the glow and the soft light round the beam
## (the place's own light grid holds it), so what lies in the sun is lit less hard against its shade
## The net of light in deep water, after films and games that draw it prettily (26 Dec 2026): "net_long" the shortest wave overhead that takes part, m (0 = all; 1 = long whole lines round calm cells that change slowly), "net_soft" x the width of its lines' soft edge (1 = true), "net_knots" how far weak lines step back behind the bright knots
## where lines meet (0 = as the waves gather it; .3 to 1), "net_dark" x how dark the ground between them goes (1 = true), "net_hue" how far red and blue part at a line's edges (0 = white, 1 = true)
## "shade_open" the share of the sun that still reaches a spot in a thing's cast shadow (0 = none, as in air). Water throws part of the beam a few degrees aside on its way down, and that part comes round a branch or a stone: movers'
## shadows have had it since 14 Dec (MoverShade.SCATTER .4, seen whole only close under a small thing), still things' had none, so they lay as hard navy patches between sunlit corals (Gary, 26 Dec). One place, the light itself, for every material
## "sand_seam" how dark the sand goes round the foot of whatever stands on it (look/ground_surface.gdshader), "gap_dark" the same in the gaps between and under corals and in the rock's cracks (look/reef_light sun_in).
## "sand_cool" how far the floor's shade leans to blue-green. "sand_deep" the floor's paint where it lies deep, in place of "sand" (0 = "sand" everywhere), with its own
## "sand_deep_pale", "sand_deep_red" (x its red) and "sand_deep_shade" (x its soft light, sun left as it is; 1 = true); it begins "sand_deep_m" metres down and is whole 2 m further: a paint darkened for bright shallow sand turns brown deeper down
## "sand_red" x the red of the floor's own paint (1 = as painted): where "red" gives things nearly all their red back over a distance, so that gold stays gold, cream sand would go orange
## "sand_far" how fast the floor loses its own paint, red and yellow, with the way to the eye, /m past 10 m (0 = no faster than the corals): far dunes then melt into the water's blue
## "mood_sky" how much of a mood's own sky colour ("under": "sky") reaches this water (left out = 1, all of it: made for the garden; in deep open water the red of a low sun's sky is gone long before her)
## "one_water" 0 to 1 = the open ocean's share of the water, the same wherever the floor lies (without it: by the floor's depth, 20 to 120 m, lagoon green to ocean blue)
## "paint_deep" 1 = below "neutral" warm paint (her orange suit) goes brown as the red goes, not green
## "red_to" how many metres off things still have all of that red; past it half goes again, so that a far reef steps back into blue haze (0 = no such step)
## "edges" the share of the light lost at the corners of the picture under water, as in a film lens (0 = none): the middle, where she looks, is the brightest
## "tint_from" how many metres deeper than over the lagoon the deep water's blue begins on what is near the eye (0 = from 4 m of water over the eye and 8 m over the floor)
## "far_blue" how much of the open ocean's blue the water takes on with distance, from 10 m on, whole at 40 m (0 = the lagoon's turquoise all the way); what is near keeps its own colour
## "ripple" the slope of the ripples too fine to be drawn (rms; a slick .05 to .08, a breeze .1 and more; 0 = none, only the drawn waves a pixel can't show): they make the mirror overhead soft. Below 0 = the old mirror, read point by point (tests)
static var RIPPLE := _envf("AO_RIPPLE", 0.02)
## "sun_ripple" the slope (rms, one way) of the ripples a level's "slick" left out of the drawing, as they widen the sun's beams on their way
## down (look/god_rays.gdshaderinc end_on). Without them a beam seen end-on in the garden stood before the sun as a white scrap with a cut edge, "like torn paper" (two blind judges, 28 Dec). Left out: SUN_RIPPLE where the level names a "slick", else 0 (all its waves are drawn)
static var SUN_RIPPLE := _envf("AO_SUN_RIPPLE", 0.08)
static func sun_ripple() -> float: return of_level("sun_ripple", SUN_RIPPLE if of_level("slick", 0.0) > 0.0 else 0.0)
## A level's own sea, among the same settings: "wind" m/s, "fetch" km of open water it has blown over (more = longer, larger waves), "slick" the finest ripples a
## calm surface still carries, rad/m (less = smoother). The drawn surface, the light through it and the currents under it all take it. Left out = the lagoon's. "lee" = the share of all that motion that reaches this place (a bowl behind the reef: .35), felt by her and what swims; the surface stays as drawn
const LEVEL_SEA := {"wind": "U10", "fetch": "fetch_km", "slick": "calm_k"}
var _lw_sea := 0            # the sea this world runs on now
static var level_water := {}
var _lw := 0                # which level's water this world runs on now, 0 = its own
var _lw_own := []           # ... and what it had before: [floor_y, cdom]
static func set_level_water(w: Dictionary, by: Object) -> void:
	level_water = {"by": by.get_instance_id(), "id": hash([by.get_instance_id(), w])}; _rooms = []; _eye_ev = NAN; room_k = 0.0; _room_in = PackedFloat32Array(); _room_share = PackedFloat32Array()
	for k in w:
		if not LEVEL_WATER.has(k): push_error("level water: no such setting: %s" % k)
		elif LEVEL_WATER[k] == "" or OS.get_environment(LEVEL_WATER[k]) == "": level_water[k] = w[k] if w[k] is Array else float(w[k])      # (a colour comes as three numbers: "motes_tint"; taken for one, the setting stopped there and all after it were lost, 2 Jan 2027)
## A level's light, from its manifest: "sun" (adapters/godot/sun_map.gd) and "water" (LEVEL_WATER). "light": "sunny_garden" wears a ready set, world_dress/light/sunny_garden.json,
## which holds the same two; what the manifest says itself wins over the set. So one light can stand over many places
static func set_light(manifest: Dictionary, frame: Transform3D, by: Object) -> void:
	var got := {}
	if manifest.has("light"):
		var f := "res://world_dress/light/%s.json" % manifest.light; var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(f))
		if j is Dictionary: got = j
		else: push_error("level light: can't read " + f)
	var both := {}
	for k: String in ["sun", "water"]:
		both[k] = (got.get(k, {}) as Dictionary).duplicate(); both[k].merge(manifest.get(k, {}), true)
	if not both.sun.is_empty(): SunMap.set_level(both.sun, frame, by)
	if not both.water.is_empty(): set_level_water(both.water, by)
	set_rooms(manifest.get("rooms", got.get("rooms", [])), frame)
static func drop_level_water(by: Object) -> void:
	if level_water.get("by", 0) == by.get_instance_id(): level_water = {}
## A cave or a hall inside a level has its own light: "rooms": [{"what", "at": [x, y, metres above the sea's level (below: under 0)], "r": m, "edge": m, "water": {any of LEVEL_WATER but the sea and the depth}, "sun": {"waves", "wave_m", "haze"}: its own waves over it (SunMap.room)}].
## Whole within r of at, the level's own from r + edge outward; between them it changes with her as she swims, as an eye that grows used to the dark. Rooms that overlap turn into each other.
## "by_day": true = a room of the day's light only: as the night falls it gives way to the level's own (a stronger sun in a room would be a stronger moon too).
static var _rooms := []           # [middle, r, edge, {key: [the level's, the room's]}, its own sun, by day only]
static var room_day := 1.0        # 1 = day, 0 = night, in 32 steps (apply)
static var room_k := 0.0          # how far she is in one now, 0 to 1
static func set_rooms(rooms: Array, frame: Transform3D) -> void:
	for q: Dictionary in rooms:
		var own := {}
		if float(q.get("sun", {}).get("waves", 0.0)) > 0.0 and not SunMap.level.is_empty(): SunMap.level.on = true      # one sun for the level and its rooms
		for k: String in q.water:
			if not level_water.has(k) or LEVEL_SEA.has(k) or k == "depth": push_error("level room: %s must stand in the level's own water, and the sea is one for all" % k); continue
			if LEVEL_WATER[k] == "" or OS.get_environment(LEVEL_WATER[k]) == "": own[k] = [level_water[k], float(q.water[k])]; ShaderNumbers.moves(k, own[k][0], own[k][1])
		var m := frame * Vector3(float(q.at[0]), 0.0, -float(q.at[1])); _rooms.append([Vector3(m.x, LagoonWaterField.SURFACE_Y + float(q.at[2]), m.z), float(q.r), maxf(float(q.get("edge", 4.0)), 0.1), own, q.get("sun", {}), bool(q.get("by_day", false))])
## True when the light has changed: apply() then takes it. In 32 steps a room, so that a swim through a door sets the light 32 times, not every frame.
## Where rooms overlap they share her: each counts by how far she is in it, so one room's light turns into the next one's. (Until 29 Dec 2026 only the strongest counted: the light jumped in one frame where a hall gave way to its door.)
static func room_step(eye: Vector3) -> bool:
	if _eye_at.distance_to(eye) > ROOM_LEAP: _eye_ev = NAN      # put somewhere else (a new start, a cut): an eye that has long been there
	_eye_at = eye
	if _rooms.is_empty() or level_water.is_empty(): return false
	var ks := PackedFloat32Array(); var most := 0.0; var sum := 0.0
	for r: Array in _rooms:
		var k := roundf((1.0 - smoothstep(0.0, 1.0, (eye.distance_to(r[0]) - r[1]) / r[2])) * (room_day if r[5] else 1.0) * 32.0) / 32.0; ks.append(k); most = maxf(most, k); sum += k
	if ks == _room_in: return false
	_room_in = ks; room_k = most; _room_share = PackedFloat32Array()
	for k in ks: _room_share.append(k * most / sum if sum > 0.0 else 0.0)      # together as much as she is in the one she is deepest in
	var now := {}; var suns := {}
	for i in _rooms.size():
		for k: String in _rooms[i][3]: var w: Array = _rooms[i][3][k]; now[k] = now.get(k, w[0]) + (w[1] - w[0]) * _room_share[i]
		suns[_rooms[i][4]] = suns.get(_rooms[i][4], 0.0) + _room_share[i]
	level_water.merge(now, true)
	var sun: Dictionary = _rooms[0][4]
	for q: Dictionary in suns: if suns[q] > suns[sun]: sun = q
	SunMap.room(maxf(2.0 * suns[sun] - most, 0.0), sun)      # waves of two lengths cannot be mixed: between two rooms with different ones they lie down to the level's
	level_water.id = hash([level_water.by, level_water.id, ks]); return true
static var _room_in := PackedFloat32Array()         # how far she is in each room, 0 to 1
static var _room_share := PackedFloat32Array()      # and how much of the light each one says
## how far the rooms' own word on a setting counts where she is now: 0 outside, or in rooms that say nothing about it
static func room_says(k: String) -> float:
	var s := 0.0
	for i in _room_share.size(): if (_rooms[i][3] as Dictionary).has(k): s += _room_share[i]
	return s
## the diver's white balance here. The lagoon's takes green out (0.874), for water that is greener than the open sea's: there white paint and silver fish came out pink, so such a place says its own "white_green"
func _white_under() -> Vector3:
	if under_white != Vector3.ZERO: return under_white
	var w: Vector3 = UNDER_WHITE.get(place, Vector3.ONE); w.y = of_level("white_green", w.y)
	# (what it gives back more than true is meant for the depth whose red the eye still gives back too. Below that the light has no red left, and more green on top made her suit and white paint bottle green)
	var z := water.level - get_viewport().get_camera_3d().global_position.y if is_inside_tree() and get_viewport().get_camera_3d() else 0.0
	w.y = lerpf(w.y, minf(w.y, 1.0), smoothstep(light_neutral_z, 1.25 * light_neutral_z, z)); return w
static func of_level(k: String, own: float) -> float: return level_water.get(k, own)
## HER EYE TAKES TIME (29 Dec 2026, Gary's card "The way out only"): a room's "ev" is where her eye ends up, not where it is at once. From the dark into the bright it needs a moment to close, so the way out of a cave glares and then settles.
## Into the dark it opens at once, by place, as before: slower (ROOM_DARK 3 x as long, as real eyes, or 1.5 x) left the First Cave too dark while she crossed it; four blind judges and Gary kept the old way in.
## OFF since 1 Jan 2027 (AO_ROOM_EYE=2 = on): Gary picked the eye that goes by what she sees instead (METER)
## Only between a level's rooms, never past the level's own stops or the room's. ROOM_EYE: seconds to do 63 % of the way toward the bright (0 = at once, as before), ROOM_DARK x as long toward the dark (0 = at once)
static var ROOM_EYE := float(OS.get_environment("AO_ROOM_EYE")) if OS.get_environment("AO_ROOM_EYE") != "" else 0.0
static var ROOM_DARK := float(OS.get_environment("AO_ROOM_DARK")) if OS.get_environment("AO_ROOM_DARK") != "" else 0.0
const ROOM_LEAP := 4.0            # m in one step: no swimmer does that
static var _eye_ev := NAN         # the stops her eye is at now; NAN = settled
static var _eye_at := Vector3.ZERO
static func room_lag(dt: float) -> float:      # stops her eye still is from where the room wants it: above 0 = still too open
	if ROOM_EYE <= 0.0 or _rooms.is_empty() or not level_water.has("ev"): _eye_ev = NAN; return 0.0
	var to: float = level_water.ev; var pace := ROOM_EYE * (ROOM_DARK if to > _eye_ev else 1.0)
	_eye_ev = to if is_nan(_eye_ev) or pace <= 0.0 else _eye_ev + (to - _eye_ev) * (1.0 - exp(-dt / pace))
	return _eye_ev - to
## and it dazzles: while it is still too open, the bright way out spills over all she sees, a soft glow that fades as the eye closes. ROOM_DAZZLE = the share of every point's light that spreads so (on top of the level's "veil"),
## whole from DAZZLE_AT stops too open on. A brighter picture alone only looked paler, not glaring
static var ROOM_DAZZLE := float(OS.get_environment("AO_ROOM_DAZZLE")) if OS.get_environment("AO_ROOM_DAZZLE") != "" else 0.15      # (.3: she went pale)
const DAZZLE_AT := 0.4
static func room_dazzle() -> float: return ROOM_DAZZLE * clampf((_eye_ev - float(level_water.get("ev", 0.0))) / DAZZLE_AT, 0.0, 1.0) if not is_nan(_eye_ev) else 0.0
## How the sky mood of the hour is seen from below ("under" in world_dress/sky/moods.json), `own` where it says nothing
func _under(k: String, own: float) -> float: return float(sky_mood.get("under", {}).get(k, own))
## What drifts in the water: the place says how much there is of it ("motes..." in its light file), the mood of the sky what the weather and the light make of it ("motes" in moods.json).
## n: how many, k: how bright, mm: how large, far: how many farther out, churn: how wildly they roll, sink: how fast they come down, glint: how much a passing beam does to them, tint: what they are made of
func _set_motes() -> void:
	var near := get_node_or_null("Motes") as Motes; var far := get_node_or_null("SnowFar") as SnowFar
	if near == null: return
	var w: Dictionary = sky_mood.get("motes", {}); var m := near.material_override as ShaderMaterial; var k := of_level("motes", 1.0) * float(w.get("k", 1.0)); var n := of_level("motes_n", near.density) * float(w.get("n", 1.0)); var mm := float(w.get("mm", 1.0))
	near.churn = of_level("motes_churn", 1.0) * float(w.get("churn", 1.0)); near.sink = float(w.get("sink", 1.0))
	var t: Array = w.get("tint", [1.0, 1.0, 1.0]); var own: Array = level_water.get("motes_tint", [1.0, 1.0, 1.0])
	for p: Array in [["snow_k", k], ["density", n], ["size_mm", of_level("motes_mm", 6.0) * mm], ["small_mm", 1.5 * mm], ["near_m", of_level("motes_near", 0.3)], ["churn", near.churn], ["glint", float(w.get("glint", 1.0))], ["tint", Vector3(t[0] * own[0], t[1] * own[1], t[2] * own[2])]]: m.set_shader_parameter(p[0], p[1])
	var from := deg_to_rad(of_level("stream_from", 0.0)); near.stream = Vector3(-sin(from), 0.0, cos(from)) * of_level("stream", 0.0)
	var part := of_level("motes_far", 1.0) * float(w.get("far", 1.0)) * n / 20.0
	if part > 0.0 and far == null: far = SnowFar.new(); far.motes = near; add_child(far)
	if far: far.visible = part > 0.0; var f := far.material_override as ShaderMaterial; f.set_shader_parameter("share", part); f.set_shader_parameter("snow_k", k); f.set_shader_parameter("size_k", mm)
## How far one sees in the water: the place says how clear it is, the mood of the sky what the weather and the light make of that ("haze" in moods.json; a mood that says nothing leaves the place as it is).
## silt: + the fine stuff that whitens the distance (a storm stirs up as much in clear water as in milky), clear: x the metres in front of her eye before it comes in, cdom: + the yellow substance (greener, darker; what a storm washes off the land), glow: x how brightly the haze shines (thick haze under a bright sky dims itself: most of the light is spent before it reaches her)
const HAZE_OWN := {"silt": 0.0, "clear": 1.0, "cdom": 0.0, "glow": 1.0}
func of_water_x(k: String) -> float: return lerpf(float(sky_mood.get("haze", {}).get(k, HAZE_OWN[k])), HAZE_OWN[k], room_says(k))      # (a cave whose own water the place describes keeps it: the weather stays outside)
func of_water(k: String, own: float) -> float:
	var h := of_water_x(k)
	return maxf(of_level(k, own) + h, 0.0) if k == "silt" or k == "cdom" else of_level(k, own) * h
func _set_haze() -> void:
	if _lw_own.is_empty(): _lw_own = [floor_y, cdom, scat_k, sky_fill_k]
	var c := of_water("cdom", _lw_own[1]); var s := of_water("silt", _lw_own[2]) * silt_left
	if c == cdom and s == scat_k: return
	cdom = c; scat_k = s
	if caustics: caustics._push()
var _net_hue := 0.0      # "net_hue" as the materials have it: the screen pass packs it only while they unpack it
var silt_left := 1.0      # the share of the silt that hangs under the roof over her (SkyShare). Every step of a room took the whole silt back for a picture or more: the water in a cave's door went pale and dark again (1 Jan 2027)
func _take_level_water() -> void:
	if _lw == level_water.get("id", 0): return
	if (_lw == 0 and not sky_mood.has("haze")) or _lw_own.is_empty(): _lw_own = [floor_y, cdom, scat_k, sky_fill_k]
	_lw = level_water.get("id", 0)
	floor_y = LagoonWaterField.SURFACE_Y - level_water.depth if level_water.has("depth") else _lw_own[0]
	light_neutral_z = of_level("neutral", light_neutral_z)      # (floor_y has just put its own back)
	_set_haze(); sky_fill_k = of_level("fill", _lw_own[3])
	if caustics: caustics._push()
	_set_motes()
	_take_sea()
	SeaMirrorEffect.soft = of_level("ripple", RIPPLE) >= 0.0; ShaderNumbers.put("water_ripple", of_level("ripple", RIPPLE))
	for k: String in ["sand", "sand_slope"]:
		ShaderNumbers.put({"sand": "water_sand_k"}.get(k, "water_" + k), of_level(k, _envf(LEVEL_WATER[k], 1.0)))
	ShaderNumbers.put("water_paint_deep", of_level("paint_deep", 0.0))
	ShaderNumbers.put("water_one_water", of_level("one_water", -1.0))
	ShaderNumbers.put("water_sand_pale", of_level("sand_pale", _envf("AO_SAND_PALE", 0.0))); ShaderNumbers.put("water_net_knots", of_level("net_knots", 0.0)); ShaderNumbers.put("water_net_dark", of_level("net_dark", 1.0)); _net_hue = of_level("net_hue", 0.0); ShaderNumbers.put("water_net_hue", _net_hue); ShaderNumbers.put("water_sand_cool", of_level("sand_cool", 0.0)); ShaderNumbers.put("water_sand_seam", of_level("sand_seam", 0.0)); ShaderNumbers.put("water_floor_sun", of_level("floor_sun", 1.0)); ShaderNumbers.put("reef_fill_form", of_level("fill_form", 0.0)); ShaderNumbers.put("reef_coral_lit", of_level("coral_lit", 0.0)); ShaderNumbers.put("reef_coral_grain", of_level("coral_grain", 0.0)); ShaderNumbers.put("reef_shade_water", of_level("shade_water", 0.0)); ShaderNumbers.put("reef_gap_dark", of_level("gap_dark", 0.0)); ShaderNumbers.put("water_sand_deep_shade", of_level("sand_deep_shade", 1.0)); ShaderNumbers.put("water_sand_deep", of_level("sand_deep", 0.0)); ShaderNumbers.put("water_sand_deep_pale", of_level("sand_deep_pale", 0.0)); ShaderNumbers.put("water_sand_deep_red", of_level("sand_deep_red", 1.0)); ShaderNumbers.put("water_sand_deep_m", of_level("sand_deep_m", 10.0)); ShaderNumbers.put("water_sand_red", of_level("sand_red", 1.0)); ShaderNumbers.put("water_sand_far", of_level("sand_far", 0.0)); ShaderNumbers.put("water_red_to", of_level("red_to", 0.0))
	ShaderNumbers.put("reef_ao_own", of_level("own", _envf("AO_REEF_AO_OWN", 0.0)))
	ShaderNumbers.put("reef_shade_white", of_level("shade_white", _envf("AO_SHADE_WHITE", 0.0)))
	ShaderNumbers.put("reef_shade_lift", of_level("shade_lift", _envf("AO_SHADE_LIFT", 0.0)))
	ShaderNumbers.put("reef_shade_deep", of_level("shade_deep", _envf("AO_SHADE_DEEP", 0.0)))
	ShaderNumbers.put("reef_shade_open", clampf(of_level("shade_open", 0.0), 0.0, 1.0))
static var FILM_CON := _envf("AO_FILM_CON", 1.4)
static var FILM_SAT := _envf("AO_FILM_SAT", 1.45)
## THE LOOK'S FILM (look/agx_post.glsl look_film): the locked garden picture's own film in place of Godot's AgX, by day under water. A level's "water": {"film": 1,
## "film_ev": stops}. With it "contrast" and "strength" (Godot's film) no longer count: the film has its own
static var LOOK_FILM := _envf("AO_LOOK_FILM", 0.0)
static var LOOK_FILM_EV := _envf("AO_LOOK_FILM_EV", 0.0)
static var LOOK_FILM_SAT := _envf("AO_LOOK_FILM_SAT", 1.13)   # "film_strength": its colour strength; 1.13 = the locked picture's own, made for a paler light than the game's
static var LOOK_FILM_CON := _envf("AO_LOOK_FILM_CON", 1.3)     # "film_contrast": 1.3 = the locked picture's own
static var LOOK_FILM_BLUE := _envf("AO_LOOK_FILM_BLUE", 1.0)   # "film_blue": x its white balance's blue. 1 = the locked picture's own, set for 9 m of water; nearer the surface the sun is yellower and white sand asks for more
static var VEIL := _envf("AO_VEIL", 0.0)
## The same finish above the water in full sun (22 Dec): the lagoon from above was grey and most of a stop too dark, its sky grey to the horizon (Gary 28 Nov:
## "horizon seems off, very grey"). FILM_AIR = its share there, AIR_EV = stops more light on the picture. SKY_BLUE = an art gain: each colour's share of the
## clear sky's light to this power, because the curve greys what it brightens (1 = the air model's own). All go by the direct sun and its height, so the
## gold of a low sun, sunset, grey days and night keep their looks. AO_FILM_AIR=0 AO_AIR_EV=0 AO_SKY_BLUE=1 AO_SUN_AIR=0 = before
static var FILM_AIR := _pick("AO_FILM_AIR", 1.0, 0.0)
static var AIR_EV := _pick("AO_AIR_EV", 0.7, 0.0)
## 1 = from the air, what lies under the sea is drawn where the light bent at the surface shows it (look/port_view.gdshaderinc, sea_seen); 0 = drawn straight
## (only to see what the bend does: the surface looks things up where they are drawn either way)
static var SEA_VIEW := _envf("AO_SEA_VIEW", 1.0)
## An art gain: from the air, what comes up out of the water by day is seen in the diver's own white balance (UNDER_WHITE), so the sand that is cream-white from
## below does not turn yellow-green as her head comes out; the shallows read turquoise. 0 = the light as it is
static var AIR_WHITE := _envf("AO_AIR_WHITE", 0.8)
## Under water the sunlight is drawn neutral, white as the diver's eye takes it (light_neutral, Gary 27 Nov). An eye in the air is not used to the water's colour:
## from there each thing is seen in the light that truly reached it, less red the deeper it stands, so white sand turns turquoise with depth. 0 = neutral as before
static var AIR_TRUE := _envf("AO_AIR_TRUE", 1.0)
static var sea_air := 0.0     # m further than its true place a thing under the sea may show (_sea_reach), 0 = the eye is under water
static var SKY_BLUE := _pick("AO_SKY_BLUE", 2.2, 1.0)
## vignette: light lost at the frame corners (0.15 = corners keep 85 %), natural falloff in scene light; 0 = off
@export var vignette := 0.0
@export var glow_k := 1.0                  # Gary picked "Brighter" (haze 1.0; Unreal GlowK was 2.5)
## the haze keeps its forward-scattered light (similarity relation, 28 Nov): 1 = on, 0 = as ported (AO_GLOW_MS=0)
## the drawn sand's colour (world_textures BIBLE sand f0e1c0 and sand_d e3cca2, linear, their mean): the floor beyond
const FAR_SAND := Vector3(0.82, 0.68, 0.44)
## AO_SAND_TRUE=1 (look thread 21 Dec, lever): the water's sand bounce (w_glow's upwelling, w_fill's floor light, w_floor_nits, the GI sky's
## lower hemisphere) from the DRAWN sand (FAR_SAND, wet as drawn) instead of the 13 Nov model's SAND (0.55, 0.52, 0.45), which is
## ~30 % darker and greyer than the lagoon's painted sand: the bounce is the largest part of a level ray's glow at noon
static var SAND_TRUE := OS.get_environment("AO_SAND_TRUE") != "0"
static func bounce_sand() -> Color:
	if not SAND_TRUE: return WaterOptics.SAND
	var w := WorldTextures.wet_albedo(FAR_SAND, WorldTextures.wet_k)
	return Color(w.x, w.y, w.z)
static var glow_ms := float(OS.get_environment("AO_GLOW_MS")) if OS.get_environment("AO_GLOW_MS") != "" else 1.0
@export var light_neutral := 1.0          # Gary picked "Full" 27 Nov 16:53Z
## (fog thread 29 Nov, Gary picked "blue-green below the key frame depth, plus a faint night floor") the neutral light holds
## down to this depth (m: the key frame's lagoon is 2.4 m, so it is unchanged); below it the water's own colour takes over
## (look/water_physics w_Td / w_Tu), so a body at 10 m is lit blue-green like the water round it, not white as on dry land
static var light_neutral_z := neutral_for(LagoonWaterField.SURFACE_Y)
## the depth down to which the eye (a camera's white balance) keeps the light's red whole: the level's own sand and 60 cm more, so its floor lies in
## warm light (the lagoon 3 m, a garden under 9 m of water 9.6). Past 12 m a floor is deep water, which keeps its own dimmer blue light
static func neutral_for(depth_m: float) -> float:
	if OS.get_environment("AO_NEUTRAL_Z") != "": return float(OS.get_environment("AO_NEUTRAL_Z"))
	return maxf(depth_m + 0.6, 3.0) if depth_m <= 12.0 else 3.0
## the faint floor of sky light entering the water at night (lux, art): moonless starlight alone (SkyClock 0.001) read pure
## black under water; this keeps the floor near her just visible (night stays dark; biolights and ship lights light it)
static var night_floor_lux := float(OS.get_environment("AO_NIGHT_FLOOR")) if OS.get_environment("AO_NIGHT_FLOOR") != "" else 0.02
## The god rays under the water (Unreal GodK): the light net's map summed along each view ray. false = off (checks).
## AO_GOD_K=2: the view shows the shafts' sum itself (0.5 + 0.25 x metres; look/underwater_view god_k), for checks
## UNIFIED WATER TEST (Gary 5 Dec: "a test on the lasting fix"): below the neutral layer every view ray gets ONE water function
## (look/water_physics w_unified), with only per-eye inputs, so rays at different angles can't land in different pieces (the
## seams: lagoon glow vs abyss vs floor stand-in vs ocean probe). Blends in per eye over water_neutral_z..+12 m; lagoon exact.
## AO_WATER_UNIFIED=1 on; AO_FOG_K = the water's own brightness dial (1 = matched to today's horizontal at depth)
static var WATER_UNIFIED := float(OS.get_environment("AO_WATER_UNIFIED")) if OS.get_environment("AO_WATER_UNIFIED") != "" else 1.0
static var WATER_FOG_K := float(OS.get_environment("AO_FOG_K")) if OS.get_environment("AO_FOG_K") != "" else 0.5
## v8 lever (brief 13 Dec: "coloured blue-violet shadows, sand cream in light and lilac in shade"): AO_SHADE_TINT = strength
## (0 = today, 1 = brief). The shade tint multiplies what the eye sees in shade before the water path (underwater_view), the lit
## tint the sun under water (sun_under); both keep luminance.
static func shade_tint(shade: bool, warm := SAND_WARM) -> Vector3:
	var k := float(OS.get_environment("AO_SHADE_TINT")) if OS.get_environment("AO_SHADE_TINT") != "" else 0.0
	var t := Vector3(1.25, 0.9, 1.3) if shade else Vector3(1.05, 1.0, 0.88)
	t /= t.x * 0.2126 + t.y * 0.7152 + t.z * 0.0722
	var r := Vector3.ONE.lerp(t, k)
	# lever AO_SAND_WARM=k (Gary 14 Dec 06:10Z "The sand can be warmer in color. So it reads as sand that is inviting, alive and
	# soft"): the sun under water lands cream-gold (same luminance), so sunlit sand warms and the water (its own glow) does not
	if not shade and warm > 0.0:
		var w := Vector3(1.10, 1.0, 0.78); w /= w.x * 0.2126 + w.y * 0.7152 + w.z * 0.0722
		r *= Vector3.ONE.lerp(w, warm)
	return r
var sun_hue := Vector3.ONE      # the sun's colour at this hour, unit luminance (water_sun_hue)
## the same by day in the sunny shallows (the locked garden picture's sun is (1, .93, .80), its near sand b* 13): SUNNY_WARM x that cream-gold. 1 = no more: since the sand near the eye keeps its light (PR 448) it has that warmth in the lagoon by itself (b* 17)
## The colour the sun's light has inside the water (water_sun_in). It went in white at every hour: at 17:40 the shafts were gold and the open water, its haze and
## the sand's bounce stood in midday blue (Gary 28 Dec: sky "and the accompanying look underwater"). The day's look was picked with the sun SUN_IN_REF degrees up, whose light
## the eye takes for white, so it is seen from there: nothing changes above that height, and it turns to gold as the sun goes down.
const SUN_IN_REF := 40.0
const GOLD_M := 14.0      # m down at which a low sun's gold in the haze ("gold") keeps twice as close to the sun
func sun_in(hue: Vector3) -> Vector3:
	var c := _light_col(SkyClock.kelvin_rgb(SkyClock.STAR.kelvin) * air_tint(SUN_IN_REF)).srgb_to_linear(); var o := Vector3(minf(hue.x * c.g / maxf(hue.y * c.r, 1e-6), 1e3), 1.0, hue.z * c.g / maxf(hue.y * c.b, 1e-6))
	o.x = maxf(o.x, 1.0); o.z = minf(o.z, 1.0); return o / (0.2126 * o.x + 0.7152 + 0.0722 * o.z)
func lit_tint() -> Vector3:
	return shade_tint(false, SAND_WARM * lerpf(1.0, of_level("warmth", SUNNY_WARM), _sunny))
## The light warm sand throws back up is warm too: its share of lit_tint (1 = the sunlight that lands on things and the light they pass on are one colour).
## 0 = before: every sunlit thing cream, every shade lit by white sun off that same sand, so skin and white cloth read cold and pale 9 m down (23 Dec)
static var BOUNCE_WARM := _envf("AO_BOUNCE_WARM", 0.0)
func bounce_tint() -> Vector3: return Vector3.ONE.lerp(lit_tint(), of_level("bounce", BOUNCE_WARM))
static var SUNNY_WARM := _pick("AO_SUNNY_WARM", 1.0, 1.0)
## The water's own light there: the locked picture's open water is L* 45 beside sand of 95; ours is lit by 2.4 m bright sand and drew 57. An art choice:
## the exposure's half stop more (SUN_EV) goes to things, not to the water between them. Shade keeps the true light (reef_light). AO_SUNNY_GLOW=1 = before
static var SUNNY_GLOW := _pick("AO_SUNNY_GLOW", 0.7, 1.0)
## The surface from below: [in the sunny lagoon (_sunny), at sunset and under cloud, at night and in the deep, whose surfaces Gary picked]
static var UNDER := {"water_mirror_k": [_pick("AO_MIRROR_K", 1.0, 1.0), 0.0 if REDONE else 1.0],
	# by day the ripples keep their own slope and the window of sky its own edge (Gary 22 Dec: "Water surface should be physically correct"). A clear sky shows
	# only where a facet turns inside the critical angle: under this sea all of it from 45 degrees up, under 1 % at 30, none below 25
	"water_under_near": [_pick("AO_UNDER_NEAR", 1.0, 0.45), 0.45],
	"water_under_edge": [_pick("AO_UNDER_EDGE", 0.0, 1.0), 1.0],
	"water_under_net": [_pick("AO_UNDER_NET", 1.0, 0.0), 0.0],
	"water_under_calm": [_pick("AO_UNDER_CALM", 0.0, 0.0), 0.0],
	"water_under_facets": [_pick("AO_UNDER_FACETS", 0.0, 0.0), 0.0],
	# the mirror sends back the lit sand and the reef as they are: turquoise over 2.4 m of water, blue over 9 (Gary 22 Dec 22:36Z: "Turquoise for this scene would look good")
	"water_under_sand": [_pick("AO_UNDER_SAND", 1.0, 1.0), 1.0],
	"water_under_hue": [_pick("AO_UNDER_HUE", 0.0, 0.0), 0.0]}
## How much of the sunny lagoon's finish applies (SUNNY_*, UNDER, FILM_*, SUN_EV): eye under water, in the shallows, not in a tank, and by the share of
## direct sun in the light: .87 at noon, .67 an hour before sunset, 0 at sunset and under a closed deck, whose looks Gary picked on the old finish
var _sunny := 0.0
var _sunny_air := 0.0       # the same for an eye above the water
static var SAND_WARM := float(OS.get_environment("AO_SAND_WARM")) if OS.get_environment("AO_SAND_WARM") != "" else 1.0   # won blind 14 Dec (A27): on by default

## style-choice levers (sky size study, Gary 4 Dec 14:27Z): the DRAWN sun and moon discs x these; the light (shadows,
## caustics) keeps the real size. Gary's pick 4 Dec 22:40Z: sun x2 + follow, moons x2 + follow (the sea's glitter and the
## Snell window disc follow the drawn size of the key body; AO_SKY_FOLLOW=0 for the old real-size glitter)
static var SUN_DRAWN_K := float(OS.get_environment("AO_SUN_DRAWN_K")) if OS.get_environment("AO_SUN_DRAWN_K") != "" else 2.0
static var MOON_DRAWN_K := float(OS.get_environment("AO_MOON_DRAWN_K")) if OS.get_environment("AO_MOON_DRAWN_K") != "" else 2.0
static var SKY_FOLLOW := OS.get_environment("AO_SKY_FOLLOW") != "0"
## the moon face upgrade with the x2 moons (look/sky.gdshader 0.3.0): craters + ray craters, and the night halo; AO_MOON_FACE=0
## = the old plain face, no halo (before/after)
static var MOON_FACE := float(OS.get_environment("AO_MOON_FACE")) if OS.get_environment("AO_MOON_FACE") != "" else 1.0
static var MOON_SOFT := float(OS.get_environment("AO_MOON_SOFT")) if OS.get_environment("AO_MOON_SOFT") != "" else 1.0
static var GOD_K_DEBUG := float(OS.get_environment("AO_GOD_K")) if OS.get_environment("AO_GOD_K") != "" else 1.0
@export var god_rays := true:
	set(v):
		god_rays = v
		if under_mat: under_mat.set_shader_parameter("god_k", GOD_K_DEBUG if v else 0.0)
		_sea_god()
@export var depth_colour_share := DEPTH_WB   # art direction lever (27 Nov: Gary 'art direction trumps'); Unreal 0.25
const DEPTH_WB := 0.25                # the share given back
const DEPTH_WB_PATH := 1.2            # m of water per m of depth (sky light)
const WATER_SUBBANDS := [             # clear_lagoon (contracts/water_optics_v6.json): per channel (weight, absorption /m)
	[[0.45, 0.12], [0.4, 0.26], [0.15, 0.4]], [[0.45, 0.038], [0.55, 0.073]], [[1.0, 0.025]]]

static func depth_gain(depth_m: float, share := DEPTH_WB, path := DEPTH_WB_PATH) -> Vector3:
	## sun_v184 depth_gain(): (1 / T)^share per channel, T = the sky light left at depth, scaled so a white card keeps
	## its luminance. 1, 1, 1 at the surface and above, and with share 0.
	var z := maxf(depth_m, 0.0) * path
	var t := Vector3.ZERO
	for i in 3:
		for wa in WATER_SUBBANDS[i]: t[i] += wa[0] * exp(-wa[1] * z)
	var g := Vector3(pow(1.0 / maxf(t.x, 1e-9), share), pow(1.0 / maxf(t.y, 1e-9), share), pow(1.0 / maxf(t.z, 1e-9), share))
	var L := Vector3(0.2126, 0.7152, 0.0722)
	var n := L.dot(t) / maxf(L.dot(g * t), 1e-12)
	return g * n

var clock: GDScript = SkyClock
var optics: GDScript = WaterOptics
var water := LagoonWaterField.new()
## The lagoon's swell (m, Hs): one setting for the drawn sea and the water that carries the girl, the fish, the particles and the grass.
var swell_hs := float(OS.get_environment("AO_SWELL_HS")) if OS.get_environment("AO_SWELL_HS") != "" else float(SeaSpectrum.LAGOON.swell_hs):
	set(v):
		swell_hs = v
		water.flow.configure(sea_params())
		if is_instance_valid(_surface): _surface.take(sea_params())
## The drawn sea and the water that carries her, from the level's and the mood's settings; nothing is built when they stand as they stood
func _take_sea() -> void:
	var sea := sea_params(); if _lw_sea == 0: _lw_sea = SeaSpectrum.LAGOON.hash()
	var bed: float = floor_y if level_water.has("depth") else 0.0; var deeper := bed != water.bed_y; water.bed_y = bed; water.flow.lee = of_level("lee", 1.0)
	if sea.hash() != _lw_sea or deeper:      # the water moves as deep as the place is: the lagoon's 2.4 m under a garden 9 m down made a surge of 1 m/s at its bed, and carried her off (24 Dec 2026)
		water.flow.configure(sea.merged({"depth": water.level - bed}, true))
	if sea.hash() != _lw_sea:
		_lw_sea = sea.hash()
		if is_instance_valid(_surface): _surface.take(sea)
func sea_params() -> Dictionary:
	var p := SeaSpectrum.LAGOON.duplicate(); p.swell_hs = swell_hs
	for k in LEVEL_SEA: if level_water.has(k): p[LEVEL_SEA[k]] = float(level_water[k])
	# a mood brings its own sea: the calm before rain, a storm's. "open_sea": [force, degrees] = the full storm (SeaSpectrum.tank_storm), over deep water alone: waves of 11 m can't stand over a reef 9 m down
	var open: Array = sky_mood.get("open_sea", [])
	if not open.is_empty() and water.level - floor_y > OPEN_M: return SeaSpectrum.tank_storm(int(open[0]), float(open[1]))
	return p.merged(sky_mood.get("sea", {}), true)
const OPEN_M := 60.0      # m of water: from here the storm's own sea is worn
var streamer = null                   # M12 open-world streamer, later
var state := {}
var exposure := 1.0
static var live_glow := 1.0       # the last water_glow_k set: how many times its own light the water gives
static var live_exposure := 1.0   # the last exposure applied (buffer units per nit), for nodes that set Godot light in nits (WaterVolume ambient)
var light: DirectionalLight3D
var env: Environment
var _comp: Compositor
func compositor() -> Compositor: return _comp      # the player's eye's own list of passes
var cam_attr: CameraAttributesPhysical
var sky_mat: ShaderMaterial
var sky_map: SkyMap              # the sky's clouds and true air (adapters/godot/sky_map.gd); null = no mood asked for: the plain dome, as before
var sky_mood := {}
## The light has jumped (she slept): whoever keeps a light of its own looks again. GameRoot lights the world anew at its next tick.
signal lit_anew
## The hour the sky is drawn at. A mood is one composition, sun and moons where they were set: it stands on the first game day's sky, whatever day the clock counts.
var run_day := NAN      # the sky's own clock while the hours run by (adapters/godot/sky_pass.gd)
func sky_hours() -> float: return run_day if not is_nan(run_day) else hours if sky_mood.is_empty() else 24.0 * float(sky_mood.get("day", SkyClock.START_DAY)) + fposmod(hours, 24.0)
var held_ev := 0.0      # stops the eye is held back, or helped, while they do: the light of a night and a day in nine seconds goes in leaps, an eye does not
## The sky's mood by name (world_dress/sky/moods.json), "" = none. It brings its sea and cloud cover, and its hour unless told not to.
func set_sky_mood(n: String, its_hour := true) -> void:
	_wear_mood(n, its_hour); _take_sea(); _rains()
func _wear_mood(n: String, its_hour: bool) -> void:
	if n == "":
		if sky_map: sky_map.off(); sky_map.free_rd_later(); sky_map = null; sky_overcast = 0.0
		sky_mood = {}; _set_motes(); _set_haze(); return
	var mood := SkyMap.named(n); if mood.has("draft") and not SkyMap.DRAFTS: push_error("sky mood %s is a draft: %s" % [n, mood.draft]); return
	sky_mood = mood
	if sky_mood.is_empty(): push_error("no sky mood " + n); return
	_set_motes(); _set_haze()
	if sky_map == null: sky_map = SkyMap.new(); sky_map.setup()
	sky_overcast = float(sky_mood.get("cover", 0.0))
	if its_hour: hours = 24.0 * floorf(hours / 24.0) + float(sky_mood.hour)
var key := ""
var last := {}
var _gi_reset := 0   # frames left with SDFGI off to drop its cache after a jump in the light (apply)
var _dome_sun := Vector3.INF
var sim_clock: SimClock = null     # the game's clock (GameRoot sets it before add_child); null in a tool's bare world
var agx_fx: AgxEffect
var lens_fx: FilmLensEffect           # the film camera's lens (look/film_lens_post.glsl), only while LENS_MM is open
var waterline_fx: WaterlineEffect     # the per-pixel waterline at the lens (look/waterline_post.glsl), before AgX
var cortao_fx: CortaoEffect      # CORTAO screen AO (adapters/godot/cortao_effect.gd); set_ao picks it or Godot's SSAO
var ao_mode := "cortao"   # Gary picked CORTAO (Style choices, 28 Nov 08:42Z); "ssao" = Godot's, the look before
var _surface: SeaSurface          # make_surface's: its floor map is captured again when the light changes (apply)
var under_mat: ShaderMaterial       # the underwater view quad's material (attach_camera)
var mover_shade: MoverShade
var kept_shade: KeptShade      # the sun shadows of what stands still, drawn once (AO_KEPT_SHADE)
var sun_map: SunMap                 # where the sun lands: the level's places and what the long waves gather (adapters/godot/sun_map.gd)
var caustics: CausticsMap           # the light net's map, drawn once a frame (adapters/godot/caustics_map.gd)
var _dome_g := 0.0

const NIGHT_FLOOR_EV := 0.0           # MPC_Sky NightFloorEV (saved 0)
const NIGHT_OPEN := -4.75             # v72: at night the eye opens to EV100 floor + this
const NIGHT_SHUT := -3.25             # v72: the dark end stops at EV100 floor + this
const BRIGHTEN_STOPS := 1.5           # how far the eye may brighten from the dark end
const NIGHT_LIFT := 0.5               # v34: floats and water +0.5 stop at night
const NIGHT_EYE_UNDER := 1.0          # v73: stops darker under the water at night

static func night_weight(total: float) -> float:
	## v26: 0 at 1000 lux and above, 1 at 1 lux and below (log in between)
	return clampf((3.0 - log(maxf(total, 1e-6)) / log(10.0)) / 3.0, 0.0, 1.0)

static func _key(lux: float) -> float:
	return 1.03 - 2.0 / (2.0 + log(0.18 * maxf(lux, 1e-6) / PI + 1.0) / log(10.0))

static func night_key_stops(total: float) -> float:
	## v26: compensation of a dark-adapted eye (Krawczyk, Myszkowski & Seidel 2005), never brighter than a camera
	return minf(log(maxf(_key(total), 1e-3) / 0.18) / log(2.0), 0.0)

static func _dawn_dim(total: float, noon_total: float, nw: float) -> float:
	## v93: twilight reads dimmer than noon by the night eye's key, never darker than the night eye at 1 lux
	if nw <= 0.0: return 0.0
	var t := minf(nw / 0.1, 1.0)
	var K := minf(log(maxf(_key(total), 1e-3) / _key(noon_total)) / log(2.0), 0.0) * t * t * (3.0 - 2.0 * t)
	var O := nw * (night_key_stops(total) + NIGHT_LIFT)
	var fl := night_key_stops(1.0) + NIGHT_LIFT
	return minf(minf(O, maxf(K, fl)) - O, 0.0)

static func to_godot(v: Vector3) -> Vector3:
	## an Unreal world direction (the clock's) in Godot's axes. Not (x, z, -y): that is the island frame's map, and it
	## showed the sky mirrored along Unreal's Y against the reefs (at noon_yaw 0 the sun set on the rising side).
	return Vector3(v.x, v.z, v.y)

static func ev100(lux: float) -> float:
	return log(maxf(0.18 * lux / PI * 100.0 / 12.5, 1e-12)) / log(2.0)

static func air_tint(elev: float) -> Color:
	## beam colour after the air, per band, normalised to green: the Unreal sun disc's extinction (SUN_HLSL,
	## float3(0.0862, 0.1665, 0.2961) x air mass), which the old SkyAtmosphere also applied to the light.
	if elev <= 0.0: return Color(1, 1, 1)
	var m := SkyClock.airmass(elev)
	var g := exp(-SkyClock.AIR_EXT.y * m)
	return Color(exp(-SkyClock.AIR_EXT.x * m) / g, 1.0, exp(-SkyClock.AIR_EXT.z * m) / g)

## The sun's width across, degrees. Godot's soft shadow takes light_angular_distance as the RADIUS of the sun, not its width (measured 24 Dec: a straight edge
## 1 m up with 5 degrees = 0.157 m of soft edge, a sun 5 degrees wide gives 0.079). Set with the full width, every still shadow was twice too soft, and the
## filter looked for its caster over four times the area: thin branches were missed on some pixels, a weave of lit dots. Test: test_sun_width.gd
static func set_sun_width(l: DirectionalLight3D, deg: float) -> void: l.light_angular_distance = deg * 0.5
static func sun_width(l: DirectionalLight3D) -> float: return l.light_angular_distance * 2.0

func _init() -> void:
	sea_air = 0.0
	name = "WorldRoot"
	swell_hs = swell_hs            # gives the water its sea
	declare_globals(); _level_numbers()
	light = DirectionalLight3D.new(); light.name = "KeyLight"
	light.shadow_enabled = true; light.directional_shadow_max_distance = 60.0
	# 22 Dec: how far the shadow's camera backs off towards the sun, m (Godot: 20). The soft filter looks for a caster in a circle as wide
	# as the sun's cone over that whole depth, over a metre at 20 m, with a dozen samples: thin branches were missed on most pixels and
	# drawn as full sun, a weave of bright dots in the shade under corals. At 1 m the circle fits the branches. Casters further up
	# still shade (they are pressed flat onto the near plane), with a penumbra as if they stood there.
	light.directional_shadow_pancake_size = float(OS.get_environment("AO_SHADOW_PANCAKE")) if OS.get_environment("AO_SHADOW_PANCAKE") != "" else SUN_PANCAKE_M
	# shadow levers for benches (project.godot holds 4096 map and sun filter medium for both presets, Gary 6 Dec): AO_SHADOW_SIZE, AO_SHADOW_Q 0-5
	if OS.get_environment("AO_SHADOW_SIZE") != "": RenderingServer.directional_shadow_atlas_set_size(int(OS.get_environment("AO_SHADOW_SIZE")), true)
	if OS.get_environment("AO_SHADOW_Q") != "": RenderingServer.directional_soft_shadow_filter_set_quality(int(OS.get_environment("AO_SHADOW_Q")))
	# shadow bias test levers (look thread 13 Dec: light leaking in stripes through the thin table coral's shadow)
	if OS.get_environment("AO_SHADOW_BIAS") != "": light.shadow_bias = float(OS.get_environment("AO_SHADOW_BIAS"))
	if OS.get_environment("AO_SHADOW_NBIAS") != "": light.shadow_normal_bias = float(OS.get_environment("AO_SHADOW_NBIAS"))
	if OS.get_environment("AO_SHADOW_SPLITS") == "2": light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS   # bench lever (perf thread)
	add_child(light)
	if MoverShade.ON: mover_shade = MoverShade.new(light); add_child(mover_shade)   # lever AO_MOVER_SHADE=1: movers' shadows by caster height
	kept_shade = KeptShade.new(light); add_child(kept_shade)
	caustics = CausticsMap.new(); add_child(caustics)
	sun_map = SunMap.new(); add_child(sun_map)
	env = Environment.new()
	var sky := Sky.new(); sky_mat = ShaderMaterial.new(); sky_mat.shader = load("res://look/sky.gdshader"); sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY; env.sky = sky; env.background_intensity = 1.0   # sky shader outputs nits
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = false; env.ssao_radius = 1.2; env.ssao_intensity = 1.6   # SSAO settings kept for set_ao("ssao")
	env.ssil_enabled = true; env.ssil_radius = 4.0
	# GI (28 Nov, look thread): SDFGI on by default. Its escaping rays read the water's light field under water (look/sky.gdshader
	# under_*), so the fill is occluded by the real shapes (arch, table coral) and the sun's bounce off the sand comes for free.
	env.sdfgi_enabled = true
	if RenderingServer.get_video_adapter_name().contains("llvmpipe") and not OS.get_environment("GALLIVM_PERF").contains("no_aos_sampling"):
		push_error("WorldRoot: this cloud renderer loses most of the bounce light (black shade): export GALLIVM_PERF=no_aos_sampling first")   # it filters 8-bit textures in 8 bits, too coarse for SDFGI (22 Dec: open sand under an even sky 0.03 instead of 0.75)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	agx_fx = AgxEffect.new(); cortao_fx = CortaoEffect.new(); cortao_fx.enabled = true
	var comp := Compositor.new(); waterline_fx = WaterlineEffect.new(); lens_fx = FilmLensEffect.new()
	god_fx = GodRaysEffect.new()
	RenderingServer.global_shader_parameter_set("god_tex", god_fx.tex); RenderingServer.global_shader_parameter_set("god_beam_tex", god_fx.beam_tex)
	rock_shade = RockShade.new(); add_child(rock_shade); _name_rock()      # (now, not with the first picture: that one is the fullest as it is, tools/perf_runner/handover_count)
	sun_fx = SunScreenEffect.new(); RenderingServer.global_shader_parameter_set("sun_screen_tex", sun_fx.tex)
	comp.compositor_effects = [cortao_fx, sun_fx, god_fx, waterline_fx, lens_fx, agx_fx, LightFreshEffect.new(sun_fx), SeaFreshEffect.new()]; we.compositor = comp; _comp = comp
	set_ao(ao_mode)
	set_agx(tonemap == "unreal")
	# bloom / vignette levers for benches and shots (any runner): AO_BLOOM (1 key frame, 0 off), AO_BLOOM_THR, AO_VIG
	if OS.get_environment("AO_BLOOM_STYLE") != "": set_bloom_style(OS.get_environment("AO_BLOOM_STYLE"))
	if OS.get_environment("AO_BLOOM") != "": bloom = float(OS.get_environment("AO_BLOOM"))
	if OS.get_environment("AO_BLOOM_THR") != "": bloom_thr = float(OS.get_environment("AO_BLOOM_THR"))
	if OS.get_environment("AO_VIG") != "": vignette = float(OS.get_environment("AO_VIG"))
	cam_attr = CameraAttributesPhysical.new(); cam_attr.auto_exposure_enabled = false
	# 4 Dec (water thread, the streamed 4 x 4 km island from above and from the skyline): the far plane reaches across the whole
	# world. At 400 m (the 27 Nov lagoon slice) everything past it was the sky's stand-in sea: from 400 m up no waves and no
	# glint, from 600 m out on the water the atoll gone, and the streamer's far ground clipped. Reversed-z depth keeps the
	# precision; at the eye's height on the water the band past 400 m is a few pixels under the horizon, so play pays ~nothing
	cam_attr.frustum_near = 0.02; cam_attr.frustum_far = VIEW_FAR_M
	no_dof(cam_attr)

func set_bloom_style(style: String) -> void:
	bloom_style = style
	if style == "glow":
		bloom = 0.35; bloom_thr = 1.2; agx_fx.bloom_keep = 0.0
		agx_fx.bloom_w = PackedFloat32Array([0.05, 0.35, 0.3, 0.2, 0.1])
	else:
		bloom = 1.0; bloom_thr = 4.5; agx_fx.bloom_keep = 1.0
		agx_fx.bloom_w = PackedFloat32Array([0.45, 0.25, 0.17, 0.09, 0.04])

func set_ao(mode: String) -> void:
	## "ssao" = Godot's SSAO (the look until now), "cortao" = CORTAO (third_party/cortao) through look/screen_ao.gdshaderinc, "off" = none.
	## Both occlude only the ambient / GI fill (ao = min(ao, x)), never the sun. SSIL is separate and stays as it is.
	## "gtao" (XeGTAO) / "vbao" (visibility bitmask): the head to head's other screen AO methods, run in CORTAO's place on the same
	## inputs, filter and material path (adapters/godot/cortao_effect.gd algo).
	ao_mode = mode
	var screen := mode in ["cortao", "gtao", "vbao"]
	env.ssao_enabled = mode == "ssao"
	cortao_fx.enabled = screen
	if screen: cortao_fx.algo = mode
	RenderingServer.global_shader_parameter_set("cortao_on", 1.0 if screen else 0.0)

var _film_share := 0.0
func _film_now() -> void:
	## While the water glows Godot's film runs in our own pass (the same picture): only there can the plankton keep its blue (look/agx_post living()).
	## Every frame: the glow begins and ends between two looks at the sky's light, and until the next one the blue went pale
	_look_film(maxf(_film_share, 1e-4) if tonemap == "godot" and Plankton.lit >= Engine.get_frames_drawn() - 3 else _film_share)
func _look_film(share: float) -> void:
	if share <= 0.0 and agx_fx.film <= 0.0: return
	if share > 0.0:   # both films run in the effect, so the way between them has no step
		agx_fx.enabled = true; agx_fx.film_ev = of_level("film_ev", LOOK_FILM_EV); agx_fx.film_sat = of_level("film_strength", LOOK_FILM_SAT); agx_fx.film_con = of_level("film_contrast", LOOK_FILM_CON); agx_fx.film_top = of_level("film_top", AgxEffect.FILM_TOP); agx_fx.film_white.z = AgxEffect.FILM_WHITE.z * of_level("film_blue", LOOK_FILM_BLUE)
		agx_fx.godot_film = Vector4(SOFT_GLOW.tonemap_exposure, env.tonemap_agx_contrast, SOFT_GLOW.adjustment_contrast, env.adjustment_saturation)
	if (share > 0.0) != (agx_fx.film > 0.0):
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR if share > 0.0 else Environment.TONE_MAPPER_AGX
		env.tonemap_exposure = 1.0 if share > 0.0 else float(SOFT_GLOW.tonemap_exposure); env.adjustment_enabled = share <= 0.0
	agx_fx.film = share

func set_agx(on: bool) -> void:
	## on: the Unreal AgX tonemapper (look/agx_post.glsl) replaces Godot's; LINEAR leaves only the sRGB encoding and
	## Godot's glow is off (its glow would land after our tone curve); our bloom (WorldRoot.bloom) runs inside the AgX pass.
	## off (the game default since Gary's pick, 28 Nov 14:40Z): Godot's built-in AgX with SOFT_GLOW. With pre_grade the ported
	## pass runs in grade-only mode (3) ahead of it: depth gain (the open water's lifted blue), white balance and the night look
	## (grey-blue night sky) hold. Default: deep and night only (Gary's pick C), so the lagoon's sand keeps its warmth.
	agx_fx.enabled = on or pre_grade or teal_trim > 0.0 or deep_lift > 0.0
	agx_fx.mode = 0 if on else 3
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR if on else Environment.TONE_MAPPER_AGX
	env.glow_enabled = not on
	if on:
		env.tonemap_exposure = 1.0; env.adjustment_enabled = false
	else:
		for k in SOFT_GLOW: env.set(k, SOFT_GLOW[k])
		_apply_style_lut()

## Style A (AO_STYLE=nemo): the palette-discipline LUT (coherence thread, PR 319 tools/palette_lut.py): hue and chroma pulled toward
## v7c's palette by at most 8 dE, L* kept. A 33 x 33 x 33 sRGB cube stored as 33 slices side by side.
## OFF by default since 22 Dec: it took the red out of the darks (shaded rock ~5 a* too green against the Blender key frame), and the
## frames without it won the blind pair (key, wide, gate, both runs). AO_STYLE_LUT=1 = the warm table back; =res://... = another table.
## A29 (won blind 14 Dec, look cec62cb, Gary 06:10Z warmer sand): the warm table, light low-chroma surfaces (lit sand most) a step
## toward cream-gold; style_a_v7c.png = the table before.
const STYLE_A_LUT := "res://look/lut/style_a_v7c_warm.png"
func _apply_style_lut() -> void:
	var want := OS.get_environment("AO_STYLE_LUT")
	if STYLE != "nemo" or want in ["", "0"]: return
	var lut_path := want if want.begins_with("res://") else STYLE_A_LUT
	var tex := load(lut_path) as Texture2D
	var img: Image = tex.get_image() if tex != null else Image.load_from_file(ProjectSettings.globalize_path(lut_path))
	if img == null: push_error("WorldRoot: style LUT %s did not load" % lut_path); return
	if img.is_compressed(): img.decompress()
	img.convert(Image.FORMAT_RGB8)
	var n := img.get_height()
	if img.get_width() != n * n: push_error("WorldRoot: style LUT must be N*N x N, got %dx%d" % [img.get_width(), n]); return
	var slices: Array[Image] = []
	for b in n: slices.append(img.get_region(Rect2i(b * n, 0, n, n)))
	var t := ImageTexture3D.new()
	if t.create(Image.FORMAT_RGB8, n, n, n, false, slices) != OK: push_error("WorldRoot: style LUT texture failed"); return
	env.adjustment_enabled = true
	env.adjustment_color_correction = t

var _grade_bt: Bathymetry
var _world_h = null   # the streamed world's height record (core/world/world_height.gd: y_at, surface_y), once it is loaded
func use_world_height(w) -> void:
	_world_h = w
func floor_depth_at(gx: float, gz: float) -> float:
	## the seabed's depth under the still surface at Godot (gx, gz), m: the streamed world's own record where it is loaded, else the
	## lagoon's analytic bathymetry. (water thread, 5 Dec, the reef Wall shots: the eye's floor for the god rays and the deep grade
	## came from the analytic lagoon, so over the island's fore-reef the shafts and the grade behaved as in a 3 m lagoon)
	if _world_h != null: return maxf(float(_world_h.surface_y) - float(_world_h.y_at(gx, gz, 8.0)), 0.0)
	if _grade_bt == null: _grade_bt = bathymetry()
	return _grade_bt.depth(gx, gz)
func _grade_floor(water_y: float, cam_y: float) -> float:
	## the deep/night-only grade's least weight (Gary 28 Nov 17:14Z "keep open waters deep blue"): whole wherever there is no
	## sand near below the eye (open water, the reef's drop-off: floor deeper than GRADE_SAND_M.y), none over the lagoon's sand;
	## and with the eye's own depth. The distance fade (look/agx_post.glsl) still brings it in toward far water from the lagoon.
	if _grade_bt == null: _grade_bt = bathymetry()
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var fd := floor_depth_at(cam.global_position.x, cam.global_position.z) if cam else 0.0
	## A place may say how much deeper than over the lagoon that begins ("tint_from", m; 0 = as measured in the lagoon). As fixed metres they laid .58 of the
	## deep blue over the calm garden's near sand, 9 m down, in play, while its still pictures, drawn for an eye 3.4 m down, had none (25 Dec)
	var deeper := of_level("tint_from", 0.0)
	return maxf(smoothstep(GRADE_SAND_M.x, GRADE_SAND_M.y, fd - deeper), smoothstep(GRADE_DEEP_M.x, GRADE_DEEP_M.y, water_y - cam_y - deeper))

## The diver's eye in deep water (Gary 5 Dec: "the scene at those depths need to look right"; the torch beside her read pitch
## black at 250 m under the surface eye): below the knee (light_neutral_z, so the lagoon is unchanged) the eye opens
## DEEP_EYE_K of the stops the daylight has lost at its depth (luminance of exp(-Kd (z - knee)) per band), at most (Gary 5 Dec: "the blue water should get darker with depth": 0.3, max 3; max 2 since the unified water: at 3 the upper view clipped flat blue and the fade below it read as a hard seam at 100 m)
## DEEP_EYE_MAX stops. Deep water still reads darker and bluer the deeper you go, never the surface's brightness, and a torch
## reads as a torch. AO_DEEP_EYE_K / AO_DEEP_EYE_MAX levers; 0 = the old steady eye.
static var DEEP_EYE_K := float(OS.get_environment("AO_DEEP_EYE_K")) if OS.get_environment("AO_DEEP_EYE_K") != "" else 0.3
## (deep water thread, 11 Dec) the eye's loss is weighed by the ROD (scotopic, V'(lambda), peak 507 nm) response, not the
## daylight luminance: deep down the eye runs on rods, which see the surviving blue well; photopic luminance is ~70 % green,
## so it read 8 stops lost by 100 m where the blue the eye sees had lost 3, and the cap was hit by 60 m: from 10 to 100 m
## the frame hardly darkened (blue at the display's clip), then fell 5 stops to 250 m. Rod weights per band (V' over the
## sRGB bands): 0.02, 0.45, 0.53. Cap 4 (was 2: at 3 the old luminance basis clipped the 100 m view flat; rods give 1.3 there).
static var DEEP_EYE_MAX := float(OS.get_environment("AO_DEEP_EYE_MAX")) if OS.get_environment("AO_DEEP_EYE_MAX") != "" else 4.0
const ROD_W := Vector3(0.02, 0.45, 0.53)
static var EYE_PHOTOPIC := OS.get_environment("AO_EYE_PHOTOPIC") == "1"   # the old luminance basis (with AO_DEEP_EYE_MAX=2: the old eye)
## The eye adapts to what it faces under water too (look thread 12 Dec, reef round 7 "the sun blows out in the view from below";
## at 10 m looking up 31 % of the frame was over L* 80). The meter under water is the level light (the key frame's rule), so looking
## up at Snell's window the eye stayed set for the sand. Now it closes by up to UP_ADAPT stops as the view turns up (smoothstep of
## the view's up component 0.3..0.95), easing in over ~0.7 s like an eye. Level and downward views (the key frame) are unchanged.
## AO_UP_ADAPT (stops; 0 = the old fixed eye). GameRoot calls view_adapt every tick; apply() keeps it.
static var UP_ADAPT := float(OS.get_environment("AO_UP_ADAPT")) if OS.get_environment("AO_UP_ADAPT") != "" else 1.0
## and toward the sun (28 Dec, Gary's film of a real dive): a diver's eye, like a camera, closes against the sun it faces, so the bright broken window lies in dark water and the shafts stand out of it.
## Set for the reef behind her, the eye left them washed out in pale blue. By up to SUN_ADAPT stops, whole within 16 degrees of the sun in the water, none past 38, where it has left the picture (with a wider reach the garden, seen toward a sun over the frame, lost its sunny sand); by the sun's strength, so not by moonlight; less
## the deeper she is, where the light comes from all sides. And only well over the ground (none up to 3 m over it, whole from 12): sunlit sand close by fills the eye as much as the window does, and closed there it made a sunny reef a late afternoon
## (two blind judges, 28 Dec: open water 8.5 against 6 and 6.5, the garden 6 against 8 and 7.5). ground: m of water over the ground under her, below 0 = none near. AO_SUN_ADAPT (stops; 0 = as before)
static var SUN_ADAPT := float(OS.get_environment("AO_SUN_ADAPT")) if OS.get_environment("AO_SUN_ADAPT") != "" else 1.3
func sun_stops(view: Vector3, deep: float, ground := -1.0) -> float:
	if not _under0 or view == Vector3.ZERO or _sun_w.y <= 0.0: return 0.0
	return -SUN_ADAPT * smoothstep(cos(deg_to_rad(38.0)), cos(deg_to_rad(16.0)), view.dot(_sun_w)) * _day_eye * exp(-maxf(deep, 0.0) / 30.0) * (smoothstep(3.0, 12.0, ground - deep) if ground >= 0.0 else 1.0)
var _bias0 := 0.0
var _exp0 := 1.0
var _under0 := false
var _adapt := 0.0
var _veil0 := 0.0               # the level's own veil
var _lag := 0.0                  # of it: what the way from room to room still owes her eye (room_lag)
var dark_eye := 0.0             # 0 .. 1: how far her eye has got used to the dark (the ship's quiet watch, 28 Dec 2026): it opens until the sea round it is as bright as DARK_AIM, a little in a clear dusk, more over a deep garden, not at all by day
const MOOD_DARK := 0.5      # stops: a sky mood with its own numbers for below is already as bright as an eye in it sees it (blue hour, moonlit night): only so much is left to open
const DARK_AIM := 4.5; const DARK_MOST := 4.0      # (a clear noon at 5 m: 16, dusk there: 1.1) the daylight of the sea at her depth in the camera's units; stops
var dark_most := DARK_MOST      # so many it may open just now: the ship sets it (vessel_rig.gd OPEN_SHALLOW)
var _dark_stops := 0.0; var _sea_top := 0.0; var _sea_kd := 0.1      # lux just under the surface, what a metre of water takes of it
func sea_light(deep: float) -> float: return _sea_top * exp(-_sea_kd * maxf(deep, 0.0)) * _exp0      # as an eye sees it that is not used to the dark
var _day_eye := 1.0           # 1 by day, 0 in the full dark
## An eye that comes up from a deep floor onto shallower sand closes by what the sun gained: the Canyons' stops were set 18 m down, and in their bowl 9 m down all sand burnt (28 Dec). ground: m of water over the ground under the eye
func rise_stops(ground: float) -> float:
	var set_for := of_level("ev_sand", 0.0); if set_for <= 0.0 or ground < 0.0 or ground >= set_for: return 0.0
	var op := _water_optics(); return -(set_for - ground) * _art_k((op.a + op.bb) / 0.9).dot(Vector3(0.2126, 0.7152, 0.0722)) / log(2.0)

func view_adapt(view_up: float, dt: float, deep := -1.0, ground := -1.0, view := Vector3.ZERO) -> void:      # view = where the eye looks (toward the sun it closes, sun_stops); deep = m of water over the eye (for a level's "ev_top"), ground = over the ground under it ("ev_sand")
	var target := minf(-UP_ADAPT * smoothstep(0.3, 0.95, view_up) if _under0 else 0.0, sun_stops(view, deep, ground))      # (the window overhead and the sun in it are one light: the larger counts)
	# (both say the same thing, that she has come up into brighter water: the larger counts, not their sum)
	if deep >= 0.0: target += minf(of_level("ev_top", 0.0) * (1.0 - smoothstep(0.0, 0.6 * light_neutral_z, deep)), rise_stops(ground)) * _day_eye
	if dark_eye > 0.0: _dark_stops = clampf(log(DARK_AIM / maxf(sea_light(maxf(deep, 0.0)), 1e-9)) / log(2.0), 0.0, dark_most)
	if dark_eye > 0.0 and sky_mood.has("under"): _dark_stops = minf(_dark_stops, MOOD_DARK)
	target += dark_eye * _dark_stops
	var lag := (room_lag(dt) if _under0 else 0.0) + meter_lag(dt, target, deep); if agx_fx and not is_nan(_eye_ev): agx_fx.veil = _veil0 + (room_dazzle() if _under0 else 0.0)
	var was := _adapt - _lag      # (the room's part apart: it has its own pace)
	var a := was + (target - was) * clampf(dt / 0.7, 0.0, 1.0)
	if absf(a - was) < 1e-4 and absf(target - was) < 1e-4 and absf(lag - _lag) < 1e-4: return
	_adapt = a + lag; _lag = lag
	if cam_attr: cam_attr.exposure_multiplier = pow(2.0, _bias0 + _adapt)
	var stood := exposure
	exposure = _exp0 * pow(2.0, _adapt); live_exposure = exposure      # (lamps set in the eye's own units read it: while it stayed behind, they grew with every stop her eye opened)
	RenderingServer.global_shader_parameter_set("water_exposure", exposure)
	# Godot's even light is kept as exposed already (apply), so it goes with the eye: left behind, all shade stood still while her eye opened and caught up in one picture at the next apply (the First Cave's rooms, 2 Jan 2027)
	if env and env.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR and stood > 0.0: env.ambient_light_energy *= exposure / stood; OwnLight.tell(light, env)

## Gary's pick, 1 Jan 2027 18:29Z ("Both ways, by what she sees"; 30 Dec: "Maybe both ways (auto exposure) would be better"): her eye sets itself by what she sees (adapters/godot/eye_meter.gd), everywhere, not by where she is. Around the light a place is set for
## nothing happens (METER_CALM stops either way), so an approved view stays as it is; past that her eye follows METER_K of the rest, opening by METER_UP stops at most and closing by METER_DOWN, slower into the dark
## (METER_OPEN s for 63 % of the way) than into the light (METER_SHUT). AO_EYE_METER=0 = off
static var METER := OS.get_environment("AO_EYE_METER") != "0"
static var METER_AIM := _envf("AO_METER_AIM", 0.24)      # the exposed light (.18 = middle grey) of a view it is at rest with
static var METER_CALM := _envf("AO_METER_CALM", 1.1)
static var METER_K := _envf("AO_METER_K", 0.7)
static var METER_UP := _envf("AO_METER_UP", 1.5)
static var METER_DOWN := _envf("AO_METER_DOWN", 0.0)      # (0: it never closes past what a place is set for, so no approved view in the open can change; the closing toward the sun is sun_stops)
static var METER_OPEN := _envf("AO_METER_OPEN", 1.6)
static var METER_SHUT := _envf("AO_METER_SHUT", 0.9)
var meter: EyeMeter = null; var _meter_wait := 0.0; var _meter_new := 1.0; var _meter_at := Vector3.ZERO; var _meter_ev := 0.0; var meter_sees := 0.0      # what she sees in the camera's units, without the meter's own part
## It opens for shade by day, not for a dark that is the place's own: the night's moods and the deep blue are set as dark as they are meant to be (Gary 5 Dec: "the blue water should get darker with depth"), so by night, and from 20 to 50 m down, it opens no further. And only with something over her (sky_seen): an open view stays as it was approved
## A room with an "ev" of its own (the First Cave) says how far an eye opens there: the meter opens up to that, at its own pace and by what she sees, and no further, in place of the room opening it by where she is
var sky_seen := 1.0      # the share of the open sky over what she looks at (SkyShare), also where a light grid knows the dark of each spot and roof_light stays 1
static func room_ev() -> float:      # the stops the rooms add to the level's own where she is now
	var e := 0.0
	for i in _room_share.size(): var w: Variant = (_rooms[i][3] as Dictionary).get("ev"); if w != null: e += (w[1] - w[0]) * _room_share[i]
	return e
static func rooms_say_ev() -> bool: return _rooms.any(func(r: Array) -> bool: return (r[3] as Dictionary).has("ev"))      # (then the level is lit by hand throughout: outside its rooms the eye opens no further either, a bay between high walls is no cave)
func meter_opens(deep: float, room: float) -> float: return room if rooms_say_ev() else METER_UP * _day_eye * (1.0 - smoothstep(20.0, 50.0, deep)) * (1.0 - smoothstep(0.6, 0.95, sky_seen))
## Some levels get their brightness in the finish ("film_ev") and not at the camera: she sees it all the same. Left out, the coral trees (2.3 stops there) read five times darker than they stand in the picture, and her eye washed them out (2 Jan 2027).
## Where the rooms name their stops it stays out: there it only asks whether she is in the dark, and how far to open is the room's word (the First Cave as Gary picked it)
func meter_finish() -> float: return 0.0 if rooms_say_ev() else of_level("film_ev", LOOK_FILM_EV) * _film_share
func meter_lag(dt: float, others: float, deep := 0.0) -> float:
	if not METER: _meter_ev = 0.0; return 0.0
	if meter == null:
		meter = EyeMeter.new(); if _comp: _comp.compositor_effects = [meter] + _comp.compositor_effects
	meter.buf_scale = exposure; var room := maxf(room_ev(), 0.0); var open := maxf(meter_opens(deep, room) - dark_eye * _dark_stops, 0.0)      # (an eye used to the dark is that far open already: the larger counts, not their sum)
	if open + METER_DOWN <= 0.0 and _meter_ev < 1e-3: _meter_ev = 0.0; return -room      # nothing to open for: it does not look
	_meter_wait -= dt; if _meter_wait <= 0.0: _meter_wait = 0.1; meter.want = true
	var nits := meter.now; if nits <= 0.0: _meter_ev = minf(room, open); return _meter_ev - room      # no picture read yet: as the place is set
	meter_sees = nits * _exp0 * pow(2.0, others - room + meter_finish()); var off := log(METER_AIM / maxf(meter_sees, 1e-9)) / log(2.0)
	var to := clampf(METER_K * (signf(off) * maxf(absf(off) - METER_CALM, 0.0)), -METER_DOWN * (1.0 - smoothstep(0.0, 0.3, -others)), open)      # (toward the sun or the window overhead it closes already, as picked: nothing on top)
	_meter_new = maxf(_meter_new - dt, 0.0) if _meter_at.distance_to(_eye_at) < ROOM_LEAP else 1.0; _meter_at = _eye_at; if _meter_new > 0.0: _meter_ev = to      # put somewhere else (a new start, a cut): an eye that has long been there
	_meter_ev += (to - _meter_ev) * (1.0 - exp(-dt / (METER_OPEN if to > _meter_ev else METER_SHUT)))
	return _meter_ev - room

## the eye is used to the light on its level's own sand: a garden under 9 m of water has lost 1.2 stops of the lagoon's sun on the way down, and an
## eye that lives there opens by as much (the lagoon: 0). Down to 12 m of water (neutral_for); a deeper floor is the dark deep
static var FLOOR_EYE := _envf("AO_FLOOR_EYE", 1.0)
func floor_eye_stops() -> float:
	var d := LagoonWaterField.SURFACE_Y - floor_y
	if d > maxf(12.0, of_level("neutral", 0.0)): return 0.0
	var op := _water_optics()
	return of_level("eye", FLOOR_EYE) * maxf(d - LagoonWaterField.SURFACE_Y, 0.0) * _art_k((op.a + op.bb) / 0.9).dot(Vector3(0.2126, 0.7152, 0.0722)) / log(2.0)

func deep_eye_stops(z: float) -> float:
	var dz := z - light_neutral_z
	if dz <= 0.0 or DEEP_EYE_K <= 0.0: return 0.0
	var op := _water_optics()
	var kd: Vector3 = (op.a + op.bb) / 0.9
	var w: Vector3 = Vector3(0.2126, 0.7152, 0.0722) if EYE_PHOTOPIC else ROD_W
	var lum := w.x * exp(-kd.x * dz) + w.y * exp(-kd.y * dz) + w.z * exp(-kd.z * dz)
	return minf(DEEP_EYE_K * -log(maxf(lum, 1e-30)) / log(2.0), DEEP_EYE_MAX)

func night_graded() -> bool:
	## the AgX pass darkens the night (NightSky, NightDeep), which the sky shader compensates: the ported curve, or its grade
	return agx_fx.enabled and (agx_fx.mode == 0 or pre_grade)

func ported_curve() -> bool:
	return agx_fx.enabled and agx_fx.mode == 0

func set_glow(on: bool) -> void:
	## the highlight halo on or off, whichever tone curve runs (test level "bloom")
	if ported_curve():
		if on: set_bloom_style(bloom_style)
		else: bloom = 0.0
	else:
		env.glow_enabled = on

func glow_on() -> bool:
	return bloom > 0.0 if ported_curve() else env.glow_enabled

func attach_camera(cam: Camera3D) -> void:
	## physical exposure on the camera, plus the water between the eye and every pixel (look/underwater_view)
	cam.attributes = cam_attr; SeaFloorMap.hide_from(cam)
	# One water for one world: a second camera (a tool's own, beside the game's) takes the layer over. With a layer each, both covered the whole picture and the last one drawn won, by a
	# hair's breadth of the camera's place; the first was kept up to date by nobody, so the First Cave stood in open water's light now and then (29 Dec 2026)
	if is_instance_valid(under_quad): under_quad.reparent(cam, false); return
	var q := MeshInstance3D.new(); q.name = "UnderwaterView"
	var qm := QuadMesh.new(); qm.size = Vector2(2, 2); q.mesh = qm
	var qmat := ShaderMaterial.new(); qmat.shader = load("res://look/underwater_view.gdshader"); q.material_override = qmat
	haze.start(qmat)
	under_mat = qmat; under_quad = q; qmat.set_shader_parameter("god_k", GOD_K_DEBUG if god_rays else 0.0)
	SeaSurface.globals(); _sea_god()
	q.gi_mode = GeometryInstance3D.GI_MODE_DISABLED   # a screen pass, not a solid: never in SDFGI / VoxelGI
	q.extra_cull_margin = 16384.0; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.layers = 1 << 3   # layer 4: the eye's own quads (the sea floor map's captures skip it)
	cam.add_child(q)
	var pools := OS.get_environment("AO_POOLS")   # v8 lever: authored caustic pools (a json, or 1 = the dress's own), the net at half strength elsewhere
	if pools != "" and pools != "0": CausticsMap.apply_pools(OS.get_environment("AO_DRESS") if pools == "1" else pools)
	if motes and get_node_or_null("Motes") == null:
		var mo := Motes.new(); mo.water = water; mo.clock = sim_clock; add_child(mo)   # marine snow around the eye (adapters/godot/motes.gd)
		_set_motes()

var haze := HazeProgram.new()      # which of the view's programs is drawn
var under_quad: MeshInstance3D      # the underwater view's full-screen quad (attach_camera)
var _eye_wave := 0.0
var _sky_rev := 0
var _sky_time := 0.0
var _cube_eye := Vector3(1e9, 1e9, 1e9)
const CUBE_EYE_REL := 0.3          # the sky cubemap's eye moves after this share of its height over the water (see _process)
func _cube_under() -> bool:
	var u = sky_mat.get_shader_parameter("under_k") if sky_mat else null
	return u != null and float(u) > 0.5
var _sun_w := Vector3.UP
## god rays at half size (adapters/godot/god_rays_effect.gd); AO_GOD_HALF=0 = summed again for every pixel (checks, adapters/godot/water_checks.gd)
var god_fx: GodRaysEffect
## the light net, the bright places and the movers' shade once a pixel (adapters/godot/sun_screen_effect.gd); lever "sun_once", AO_SUN_ONCE=0
var sun_fx: SunScreenEffect
var _water_b := Vector3.ZERO
var _sea_bent := false      # what the shaders know as sea_view
static var MIRROR_SUN := OS.get_environment("AO_MIRROR_SUN_ONCE") != "0"      # the water's mirror asks the pass too; 0 = it reads the net plainly, without movers' shade (A/B)
func _enter_tree() -> void: RenderingServer.frame_pre_draw.connect(_sun_screen_step)      # after every _process: this frame's maps and the places they are read at belong together
func _exit_tree() -> void: RenderingServer.frame_pre_draw.disconnect(_sun_screen_step)
func _sun_screen_step() -> void:
	if under_quad: haze.pick(self, get_viewport().get_camera_3d() if get_viewport() else null)
	if sun_fx == null: return
	var vp := get_viewport(); var c := vp.get_camera_3d() if vp else null
	var on := SunScreenEffect.ON and c != null and c.projection == Camera3D.PROJECTION_PERSPECTIVE and water != null and caustics != null and not caustics.per_pixel \
		and WaterVolume.ports.is_empty()      # (behind a tank's window things are drawn where the pane bends them, and the pass knows only the sea's bend)
	sun_fx.active = on
	if on and c.compositor != null and not sun_fx in c.compositor.compositor_effects: c.compositor.compositor_effects = [sun_fx] + c.compositor.compositor_effects      # (a tool's camera with passes of its own)
	if on:
		var rs := RenderingServer
		sun_fx.water_y = water.level; sun_fx.bent = _sea_bent; sun_fx.sun_w = _sun_w; sun_fx.net_hue = _net_hue; sun_fx.scatter = Vector4(_water_b.x, _water_b.y, _water_b.z, light_neutral_z); sun_fx.style = global_start.get("water_style", 0.0)
		sun_fx.caus_tex = rs.texture_get_rd_texture(caustics.map_vp.get_texture().get_rid())
		caustics.deep_step(maxf(maxf(LagoonWaterField.SURFACE_Y - floor_y, _eye_floor_d), water.level - c.global_position.y), _surface.fft if is_instance_valid(_surface) else null); sun_fx.caus_k = caustics.k_now; sun_fx.deep_tex = rs.texture_get_rd_texture(caustics.deep_vp.get_texture().get_rid()) if caustics.deep_vp else RID()
		sun_fx.time_s = fmod(Time.get_ticks_msec() / 1000.0, 3600.0)
		sun_fx.sun_org = sun_map.org; sun_fx.sun_tex = rs.texture_get_rd_texture(sun_map.vp.get_texture().get_rid()) if sun_map.org.w > 0.0 else RID()
		sun_fx.kept = kept_shade
		if mover_shade: sun_fx.shade_tex = mover_shade.rd_tex(); sun_fx.shade_vp = mover_shade.vp_now; sun_fx.shade_o = mover_shade.o_now; sun_fx.shade_t = mover_shade.t_now; sun_fx.shade_a = mover_shade.a_now
	var s := sun_fx.size_now
	var m := _surface.mirror.share_sun(sun_fx) if is_instance_valid(_surface) and _surface.mirror else Vector2i.ZERO; sun_fx.mirror_size = m; sun_fx.mirror_on = MIRROR_SUN
	RenderingServer.global_shader_parameter_set(&"sun_screen_k", Vector4(s.x, s.y, 1.0 if on and s.x > 0 and Engine.get_frames_drawn() - sun_fx.drawn_at <= 1 else 0.0, m.x * 4096.0 + m.y if MIRROR_SUN else 0.0))

func _process(_dt: float) -> void:
	if waterline_fx: waterline_fx.water_y = water.level
	_sky_time = fmod(_sky_time + _dt, 3600.0)   # the stars' clock (look/sky.gdshader: the built-in time there would rebuild the cubemap every frame)
	RenderingServer.global_shader_parameter_set(&"sky_time", _sky_time)
	if sky_map: sky_map.step(_dt)
	if rain: var rc := get_viewport().get_camera_3d() if get_viewport() else null; rain.tick(_dt, rc, rc != null and rc.global_position.y < water.level + _eye_wave - 0.05, is_instance_valid(_surface) and bool(_surface.fft.params.get("breakers", false)))
	if rain and not WetBody.all.is_empty(): var we := get_viewport().get_camera_3d() if get_viewport() else null; WetBody.tick_all(_dt, _wet_level, we != null and we.global_position.y > water.level + _eye_wave)
	if (Plankton.lit >= Engine.get_frames_drawn() - 3) != (_film_share <= 0.0 and agx_fx.film > 0.0): _film_now()
	var vc := get_viewport().get_camera_3d() if get_viewport() else null
	if vc:
		var e := vc.global_position
		RenderingServer.global_shader_parameter_set(&"sky_eye", e); RenderingServer.global_shader_parameter_set(&"moon_eye_to", -vc.global_basis.z if star_field else Vector3.ZERO)
		if star_field: star_field.step(_sky_time)
		# the cubemap's own eye: moved (and so the cubemap rebuilt) only after 8 m of travel or a change of height; it only shapes the
		# far sea under the horizon, which changes slowly with the eye
		# (60 fps thread, 14 Dec: a free swim rebuilt the cubemap every 2-3 s of play, each time the camera's pitch sweep moved the
		# lens 0.3 m. Yet the cubemap pass draws the water's own light field (under_k, set to 1 by _push_water above water too,
		# tests/test_gi_light_field GI5), which never reads the eye: those rebuilds drew the same cubemap again. The eye now moves
		# only while under_k is off, by a step of 30 % of its height over the water, never under 0.3 m, since the far sea is
		# found where the view meets the water from that height)
		if not _cube_under() and (Vector2(e.x - _cube_eye.x, e.z - _cube_eye.z).length() > 8.0
				or absf(e.y - _cube_eye.y) > maxf(0.3, CUBE_EYE_REL * absf(_cube_eye.y - water.level))):
			_cube_eye = e; sky_mat.set_shader_parameter("cube_eye", e)
	## Skip the underwater view's full-screen pass where no pixel can be under the water (perf thread, 28 Nov, Gary: "cut pixels
	## that do not need to be drawn"). The shader passes every pixel through unchanged when the eye is above the wave AND more
	## than 2 Hs + 1 m over the still level (its per-pixel waterline band, look/underwater_view near_line), so hiding the quad
	## there gives the same picture without one full-screen read and write per frame. The same test as the shader, 5 cm margin.
	if under_quad:
		var c := get_viewport().get_camera_3d() if get_viewport() else null
		if c:
			var cy := c.global_position.y
			under_quad.visible = not (cy - water.level >= 2.0 * WaterlineEffect.hs + 1.05 and cy - _eye_wave >= water.level + 0.05)
			# from high up she sees farther than VIEW_FAR_M: out to the curved sea's edge (look/sea_waves SEA_CURVE_M), which the drawn sea reaches (32 km)
			var see := maxf(VIEW_FAR_M, 1.05 * sqrt(4.0e5 * maxf(cy - water.level, 0.0))) if is_instance_valid(_surface) and cy > water.level + 80.0 else VIEW_FAR_M
			if c.far >= VIEW_FAR_M and absf(c.far - see) > 0.02 * see: c.far = see
			# from the air, things under the sea are drawn where its bent light shows them (look/port_view.gdshaderinc sea_seen)
			_sea_bent = cy > water.level and is_instance_valid(_surface) and SEA_VIEW > 0.0
			RenderingServer.global_shader_parameter_set("sea_view", 1.0 if _sea_bent else 0.0)
			_sea_reach(minf(0.8 * maxf(LagoonWaterField.SURFACE_Y - floor_y, 0.0), 12.0) if SEA_VIEW > 0.0 and is_instance_valid(_surface) and cy > water.level - (1.0 if sea_air > 0.0 else 0.3) else 0.0)
	## the god rays' start point moves on each frame only where TAA averages it (Unreal: StateFrameIndexMod8 under TSR);
	## without TAA it holds still, or the shafts would boil. A temporal upscaler (FSR 2, MetalFX temporal) averages frames as TAA does.
	var vp := get_viewport()
	var f8 := noise_frame(vp)
	if lens_fx: lens_fx.frame8 = f8
	if sun_fx: sun_fx.frame8 = f8
	Plankton.frame8 = f8
	if under_mat == null: return
	under_mat.set_shader_parameter("god_frame", f8)
	_sea_god()
	_reef_light_step()
	if vc: sun_map.step(vc.global_position, water.level, _sun_w, _surface.fft.time_s if is_instance_valid(_surface) and _surface.fft else 0.0)
	# the half-size god rays: the same eye the underwater view uses for an under-water pixel (over the wave below it, and just
	# under the surface where the lens dips under while the eye is over the wave)
	if vc: _rock_feed(vc)
	var half_on := god_rays and under_quad != null and under_quad.visible and vc != null
	god_fx.active = half_on
	RenderingServer.global_shader_parameter_set(&"god_half", 1.0 if half_on else 0.0)
	if half_on:
		var ce := vc.global_position - Vector3(0.0, _eye_wave, 0.0)
		ce.y = minf(ce.y, water.level - 0.01)
		god_fx.cam = ce; god_fx.water_y = water.level; god_fx.sun_w = _sun_w; god_fx.frame = 0.0 if SeaFreshEffect.still(vp) else fmod(f8 * 0.618034, 1.0)      # the shafts before the water overhead: no smoothing over time there
		_god_feed(vc, ce)
		var mp = under_mat.get_shader_parameter("max_path")
		god_fx.max_path = float(mp) if mp != null else 400.0

var rock_shade: RockShade
static var _rock_pic := RID()      # (one for all roots: the global is one)
var _curve := {}               # SeaSpectrum.curve_rms by the span the curvature is read over; emptied with a new sea
var _god_deep := 0.0; var _god_t := 0.0
## what stands still, seen along the sun: for the shafts, and for the creatures' share of the sun (look/creature_light creature_rock), so it follows her with the shafts off too (26 Dec 2026:
## with them off the old picture stood, and still said that it was there)
const ROCK_EYE_UP := 10.0      # m: from higher over the sea no fish is seen well enough; a flight would draw the reef anew every ten metres
## The picture is named once: whoever names a global picture has every material that reads it made ready anew by Godot. From 24 to 28 Dec 2026 that was each fish's skin (75 in the calm garden) in every
## single picture: tools/perf_runner/handover_count HC4
func _name_rock() -> void:
	var pic := rock_shade.texture().get_rid(); if pic != _rock_pic: _rock_pic = pic; RenderingServer.global_shader_parameter_set(&"god_rock_tex", rock_shade.texture())
func _rock_feed(vc: Camera3D) -> void:
	var rs := RenderingServer; var cut := ROCK_SHADE > 0.5 and vc.global_position.y < water.level + ROCK_EYE_UP; var fm: SeaFloorMap = _surface.floor_map if is_instance_valid(_surface) else null
	if cut: rock_shade.step(vc, _sun_w, fm.version if fm else 0, fm != null and fm.drawing())
	_name_rock()
	rs.global_shader_parameter_set(&"god_rock_vp", rock_shade.vp_now)
	rs.global_shader_parameter_set(&"god_rock_o", rock_shade.o_now if cut else Vector4.ZERO); rs.global_shader_parameter_set(&"god_rock_t", rock_shade.t_now)

## what the light shafts are made of (look/god_rays.gdshaderinc), to the half size pass and to the shaders alike
func _god_feed(vc: Camera3D, eye: Vector3) -> void:
	var rs := RenderingServer; var g := god_fx
	var fft: FftSea = _surface.fft if is_instance_valid(_surface) else null
	var cut := ROCK_SHADE > 0.5
	g.rock = [rock_shade.rd_tex(), rock_shade.vp_now, rock_shade.o_now, rock_shade.t_now] if cut else []; g.rock_drawn = rock_shade.drawn
	g.mover = [mover_shade.rd_tex(), mover_shade.vp_now, mover_shade.o_now, mover_shade.t_now] if cut and mover_shade else []
	g.net_tex = rs.texture_get_rd_texture(caustics.map_vp.get_texture().get_rid()) if caustics.enabled and not caustics.per_pixel else RID()
	g.sun_org = sun_map.org; g.sun_soft = float(SunMap.level.get("beam_soft", 0.0)); g.sun_tex = rs.texture_get_rd_texture(sun_map.vp.get_texture().get_rid()) if sun_map.org.w > 0.0 else RID()
	# the long waves' curvature is read over a span that grows with the water: the light of a sharper bend has crossed and melted before it is down there
	var deep := maxf(_eye_floor_d, water.level - eye.y); var bend := 0.0; g.sea_tex = RID()
	var now := Time.get_ticks_msec() * 0.001      # over about a second: the floor under the eye steps from sand to rock, the beams must not
	_god_deep = lerpf(deep, _god_deep, exp(-2.0 * (now - _god_t))) if _god_deep > 0.0 and now - _god_t < 0.5 else deep; _god_t = now; deep = _god_deep; var held := minf(deep, of_level("beam_deep", 1e9))
	if fft:
		var e := clampf(0.04 * held, 0.12, 1.4); var o := 2.0 * log(e / 0.12) / log(2.0)      # half octaves over .12 m, straight lines between them
		if _curve.get("of") != fft.params: _curve = {"of": fft.params.duplicate()}
		for i in [int(o), int(o) + 1]:
			if not _curve.has(i):
				var band: Vector2 = SeaSpectrum.bands([fft.patch.x, fft.patch.y], [fft.ring_hi.x, fft.ring_hi.y])[1]; _curve[i] = SeaSpectrum.curve_rms(SeaSpectrum.derive(fft.params), band.x, band.y, 0.12 * pow(2.0, 0.5 * i))
		var rms := lerpf(_curve[int(o)], _curve[int(o) + 1], o - floorf(o))
		g.sea_tex = fft.deriv_tex.texture_rd_rid; g.sea_patch = Vector2(fft.patch.y, fft.patch.z); g.sea_way = 0.24981 * held; bend = 0.24981 * rms
		g.sea_fine = clampf((held - 2.0) / 4.0, 0.0, 1.0)      # in shallow water the light net holds the small waves (god_rays GOD_NET_M); by 6 m they fray the beams
	var wide := clampf(deep / GodRaysEffect.DEEP_FROM, 1.0, 2.0) * GodRaysEffect.NEAR_M; var tx := wide / GodRaysEffect.PX
	var at := SunMap.entry(eye, water.level, _sun_w)      # round the place where the eye's own sun comes in; whole texels, so nothing crawls
	var s_far := bend * held / sqrt(1.0 + (bend * held) ** 2)
	g.org = Vector4(roundf(at.x / tx) * tx, roundf(at.y / tx) * tx, wide, 1.0 / s_far if s_far > 1e-4 else 1.0)
	var high := maxf(float(get_viewport().get_visible_rect().size.y) * get_viewport().scaling_3d_scale, 1.0)
	g.k = Vector4(bend, tx, clampf(roof_light, 0.0, 1.0), 4.0 * tan(deg_to_rad(vc.fov) * 0.5) / high)      # (a texel of the half size picture)
	var op := _water_optics(); var de := (1.0 - 0.81) if GLOW_DE else 1.0; var clear := of_water("clear", CLEAR_M)
	var silt := WaterOptics.silt(scat_k) * lagoon_share(water.level)
	var kd: float = (_art_k((op.a + op.bb) / _sun_w.y) as Vector3).lerp((op.a + op.bb) / _sun_w.y, smoothstep(light_neutral_z, 2.0 * light_neutral_z, water.level - eye.y)).y
	g.loss = Vector4(op.a.y + op.b.y * de, kd, 1.0 / maxf(clear if clear > 0.0 else SILT_M, 0.01), clampf(1.0 if clear > 0.0 else silt / maxf(op.b.y, 1e-6), 0.0, 1.0) if clear > 0.0 or SILT_M > 0.0 else 0.0)
	var edge := of_level("beam_edge", 1.0); g.soft = Vector4(_shade_soft(fft) * edge, op.b.y * 0.81, tan(deg_to_rad(MoverShade.LOBE_DEG) * 0.5) * edge, minf(of_level("glow_beams", 1e9) / maxf(of_level("glow", SUNNY_GLOW), 1e-3), 12.0) if level_water.has("glow_beams") else 1.0 / maxf(of_level("glow", SUNNY_GLOW), 1.0)); rs.global_shader_parameter_set(&"god_soft", g.soft)      # 0.81: water_physics DE_F
	g.spread = 2.0 * 0.33 * sun_ripple(); rs.global_shader_parameter_set(&"god_spread", g.spread)      # (0.33: how far a slope turns the ray in the water; both ways)
	rs.global_shader_parameter_set(&"god_beam_org", g.org); rs.global_shader_parameter_set(&"god_beam_k", g.k); rs.global_shader_parameter_set(&"god_loss", g.loss)

## how far the edge of a shade reaches to either side a metre behind what throws it: twice the spread (one way, root mean square) that the drawn sea's slopes give the sun's rays under water
var _soft := {}
func _shade_soft(fft: FftSea) -> float:
	if fft == null: return 0.0
	if _soft.get("of") != fft.params:
		var m := SeaSpectrum.moments(SeaSpectrum.derive(fft.params)); var x: Vector4 = m.mom_x; var y: Vector4 = m.mom_y; var r: Vector4 = m.mom_r
		_soft = {"of": fft.params.duplicate(), "w": minf(2.0 * 0.24981 * sqrt(0.5 * (x.x + x.y + x.z + x.w + y.x + y.y + y.z + y.w + r.x + r.y)), 0.4)}
	return _soft.w

func _sea_god() -> void:
	## the same god-ray switch and frame for the sea's underside, which adds the eye's water path itself (look/sea_under 0.4.0)
	if under_mat == null: return
	var vp := get_viewport()
	var tmp := vp != null and temporal(vp)
	var eye := vp.get_camera_3d() if vp else null
	if vp: SeaFreshEffect.settings(vp, eye != null and eye.global_position.y - _eye_wave < water.level)
	RenderingServer.global_shader_parameter_set(&"sea_god", Vector4(1.0 if god_rays else 0.0, noise_frame(vp), 1.0 if tmp else 0.0, 1.0 if WaterlineEffect.sea_on else 0.0))

func set_eye_wave(h: float) -> void:
	## the wave's height over the still level at the eye (m): the under-water view treats the surface as there (GameRoot)
	_eye_wave = h; HazeProgram.wave = h
	if under_mat: under_mat.set_shader_parameter("eye_wave", h)
	if under_mat: RenderingServer.global_shader_parameter_set(&"sea_eye_wave", h)

static func temporal(vp: Viewport) -> bool:
	## frames are averaged on this viewport (TAA, FSR 2 or MetalFX temporal), so per-frame noise may move on each frame
	var m := vp.scaling_3d_mode
	return vp.use_taa or (vp.scaling_3d_scale < 0.999 and (m == Viewport.SCALING_3D_MODE_FSR2 or m == Viewport.SCALING_3D_MODE_METALFX_TEMPORAL))

## The one count every screen noise steps with (2 Jan 2027): the frame, 0 to 7, where frames are averaged, else 0. A noise that stands still stays on the picture as dots, one that moves where nothing averages it boils (test_image_quality IQ6)
static func noise_frame(vp: Viewport) -> float: return float(Engine.get_frames_drawn() % 8) if vp and temporal(vp) else 0.0

static func no_dof(attr: CameraAttributesPhysical) -> void:
	## Deep focus, as f/22 was meant to give (perf thread, 28 Nov): Godot's physical camera turns its depth-of-field blur on by
	## itself whenever the near focus limit lies past the near plane (scene/resources/camera_attributes.cpp _update_frustum).
	## At f/22, focus 10 m and our 2 cm near plane that is always so: a bokeh pass ran every frame to blur only what sits
	## within ~45 cm of the lens. Switched off on the server after every change that recomputes it (focal length, aperture,
	## near/far), so the lens keeps its exposure and field of view and loses only the unwanted blur pass.
	RenderingServer.camera_attributes_set_dof_blur(attr.get_rid(), false, 10.0, -1.0, false, 10.0, -1.0, 0.0)

## The film camera's lens, for photos and key frame pictures: LENS_MM = how wide its opening is (3 = a 30 mm lens at f/10, the locked garden
## picture), LENS_FOCUS_M = how far away it is sharp. 0 = off, as in play: the eye that swims sees everything sharp (Gary, 22 Dec: "The water surface
## details went missing"). Drawn by FilmLensEffect on the finished light, the sea overhead with it, before the anti-aliasing.
## (Until 23 Dec Godot's own blur did this: it works after the anti-aliasing, and dotted every thin outline.)
static var LENS_MM := _envf("AO_LENS_MM", 0.0)
static var LENS_FOCUS_M := _envf("AO_LENS_FOCUS", 0.6)
func _lens() -> void:
	no_dof(cam_attr)
	if lens_fx: lens_fx.open_m = LENS_MM * 0.001; lens_fx.focus_m = LENS_FOCUS_M; lens_fx.enabled = LENS_MM > 0.0

func set_fov(fov_deg: float) -> void:
	## CameraAttributesPhysical owns the field of view: Godot takes the vertical FOV from a 24 mm sensor height (12 mm
	## half), so the focal length for a vertical fov is 12 / tan(fov / 2). (Was 18: every shot was ~1.5x zoomed in.)
	cam_attr.frustum_focal_length = 12.0 / tan(deg_to_rad(fov_deg) * 0.5)
	_lens()

func ground_changed(rect: Rect2) -> void:
	## the streamer drew or freed ground (StreamLoader.ground_changed): the water's floor map captures again if it holds that square
	if is_instance_valid(_surface) and _surface.floor_map: _surface.floor_map.touch(rect)

func make_surface(_size_m := 160.0) -> Node3D:
	## the drawn sea (adapters/godot/sea_surface.gd, water surface thread): the Unreal lagoon's FFT sea on camera-centred
	## rings, seen from above and below. Its level is water_y (the tide); nothing to place or stream.
	SeaFloorMap.UNDER_ON = REEF_LIGHT
	var s := SeaSurface.new()
	if s.mirror: s.mirror.set_sun(light)
	if REEF_LIGHT: set_reef_light(true)   # only a world with a sea and its floor map: the aquarium, turnarounds and bare tests keep SDFGI
	s.take(sea_params())
	water.waves = s.fft            # water.water_y(x, z) follows the drawn crests
	_surface = s; if rain == null: rain = Rain.new(); add_child(rain); _rains()
	return s
## how hard it rains in the mood that is worn now ("rain", mm an hour), and the wind it leans with
var rain: Rain = null      # the rain round the eye (adapters/godot/rain.gd), where there is a sea
func _wet_level(x: float, z: float) -> float: return SeaTouch.now.level_at(x, z) if SeaTouch.now != null and is_instance_valid(SeaTouch.now) else water.level + (_surface.fft.height_at(x, z) if is_instance_valid(_surface) and _surface.fft.has_height() else 0.0)
func _rains() -> void:
	if rain: var w: Dictionary = sky_mood.get("wind", {}); rain.mm_h = float(sky_mood.get("rain", 0.0)); rain.wind = Vector2.from_angle(-deg_to_rad(float(w.get("toward", 40.0)))) * float(w.get("m_s", 0.0))

## The cloud cover drawn: sky_overcast, or the storm's if the drawn sea is rougher (SeaSpectrum.storm_overcast, Gary 28 Nov:
## storms bring overcast from force 7, full by force 10). A mood that says how closed its sky is ("cover") knows it better: its low sun may break through over any sea (29 Dec).
func effective_overcast() -> float:
	var oc := sky_overcast; if sky_mood.has("cover"): return oc
	if is_instance_valid(_surface) and _surface.visible and _surface.fft:
		oc = maxf(oc, SeaSpectrum.storm_overcast(float(_surface.fft.params.get("U10", 0.0))))
	return oc

## Seen from the air, a thing under the sea may stand in the picture while its true place is below the picture's edge: the bend lifts it by up to 0.8 of its
## depth. Godot leaves things out by their true place, so while the eye is in the air (and a little before, and until it is 1 m down again: no work at every
## wave) all that is drawn reaches m metres further. What draws without nodes joins the group sea_view: func sea_view_reach(m).
var _reached := []            # [thing, its own margin]
func _sea_reach(m: float) -> void:
	m = ceilf(m)
	if m == sea_air: return
	if sea_air <= 0.0:
		for gi in get_tree().root.find_children("*", "GeometryInstance3D", true, false): _reached.append([gi, gi.extra_cull_margin])
		get_tree().node_added.connect(_sea_reach_new)
	sea_air = m
	for r in _reached: if is_instance_valid(r[0]): r[0].extra_cull_margin = maxf(r[1], m)
	if m <= 0.0: _reached = []; get_tree().node_added.disconnect(_sea_reach_new)
	get_tree().call_group(&"sea_view", &"sea_view_reach", m)
func _sea_reach_new(n: Node) -> void:
	if n is GeometryInstance3D: _reached.append([n, n.extra_cull_margin]); n.extra_cull_margin = maxf(n.extra_cull_margin, sea_air)

func apply(cam_y: float) -> Dictionary:
	var eye_ := get_viewport().get_camera_3d() if is_inside_tree() else null
	var st := SkyClock.overcast(SkyClock.sky_state(sky_hours(), float(SunMap.level.get("turn", noon_yaw)), 24.0, SkyClock.MONTHS, {}, SkyMap.orbits_of(sky_mood)), effective_overcast())
	if not sky_mood.is_empty():      # the night sky's own light on the world: next to nothing under the moons, all there is without them
		SkyMap.with_night(st, sky_mood)
	room_day = roundf((1.0 - night_weight(st.total)) * 32.0) / 32.0
	if eye_ != null: room_step(eye_.global_position)
	_take_level_water()
	if is_instance_valid(_surface) and _surface.floor_map: _surface.floor_map.refresh()   # its radiance was lit by the old light
	if tide_on: water.set_clock(hours)   # the sea level follows the two moons (core/world/tide.gd)
	var water_y := water.level
	state = st
	key = SkyClock.pick_key(st, key)
	var body: Dictionary = st[key]
	if caustics:   # the moon's net is softened over its drawn disc (caustics_blur 0.2.0); AO_MOON_SOFT scales that (1 = the drawn size)
		var sz := SkyClock.drawn_sizes()
		caustics.source_rad_k = 1.0 if key == "sun" else maxf(1.0, 1.0 + (float(sz[key]) / float(sz["sun"]) - 1.0) * MOON_SOFT)
	if SKY_FOLLOW and _surface:
		var dk: float = SkyClock.SUN_SIZE_NOW * SUN_DRAWN_K if key == "sun" else float(SkyClock.MOONS[0 if key == "A" else 1].drawn_deg) * MOON_DRAWN_K / SkyClock.STAR.disc_deg
		_surface.top_mat.set_shader_parameter("sun_size", dk); _surface.under_mat.set_shader_parameter("sun_size", dk); _surface.under_map_mat.set_shader_parameter("sun_size", dk)
	var fade := SkyClock.key_fade(st, key)
	var under := cam_y < water_y
	var up_air := to_godot(body.dir)
	var beam_h: float = SkyClock.beam_lux(body.elev) * (body.toa / SkyClock.STAR.toa_lux if key != "sun" else 1.0) * fade * float(st.oc_beam_k)
	var tint: Color = (SkyClock.kelvin_rgb(body.kelvin) if key == "sun" else SkyClock.MOON_TINTS[key]) * air_tint(body.elev)
	# exposure: the eye's dark end slid with the light; steady under water; place compensation
	# sun_v184 exposure(): limits slid with the light; at night the eye opens to EV100 NIGHT_OPEN within the night
	# floor (NIGHT_SHUT), with the dark-adapted key (night_key_stops), the night lift and dawn_dim on the compensation.
	# Godot has no auto-exposure meter here, so the eye sits at the dark end clamped into Unreal's limits.
	var noon_total: float = SkyClock.sky_state(12.0)["total"]
	# above water the eye meters what faces it, not only level ground (Unreal had a histogram meter; Godot has none here):
	# a low sun lights upright faces with beam / sin(elev), and that extra joins the meter. At noon it adds nothing;
	# at dawn it holds sunlit rock from blowing out (28 Nov sky check: dawn rock clipped salmon at ~5x middle grey).
	# Under water the beam arrives refracted and steep, so the meter stays the level light (key frame unchanged).
	var meter: float = st.total
	if not under: meter += maxf(beam_h / maxf(sin(deg_to_rad(float(body.elev))), 0.05) - beam_h, 0.0)
	var dark := ev100(meter) - (ev100(noon_total) - SkyClock.EV_MAX)
	var nw := night_weight(st.total); _day_eye = 1.0 - nw
	var hi := maxf(dark, NIGHT_FLOOR_EV + NIGHT_SHUT)
	var lo := minf(maxf(dark - BRIGHTEN_STOPS, NIGHT_FLOOR_EV + NIGHT_SHUT - BRIGHTEN_STOPS), hi)
	lo = minf(lo, lo + (NIGHT_FLOOR_EV + NIGHT_OPEN - lo) * nw)
	var ev := clampf(dark, lo, hi)
	if under: ev -= SkyClock.STEADY_UNDER_AT * (1.0 - nw)       # the steady under-water eye is a daytime rule (st_w)
	var bias: float = SkyClock.EXPOSURE_BIAS.get(place, 0.0)
	bias += nw * (night_key_stops(st.total) + NIGHT_LIFT)
	bias += _dawn_dim(st.total, noon_total, nw)
	# how sunny it is: the direct sun's share of the light on level ground (.87 at noon, .67 at 17:00, .44 at 17:30, 0 at sunset or under a full deck)
	var sunny := smoothstep(0.0, FULL_SUN, beam_h / maxf(st.total, 1e-3)) if key == "sun" else 0.0
	_sunny = sunny * _sun_linear() * lagoon_share(water_y) if under and interior_lux <= 0.0 else 0.0
	var moon_lux: float = float(st.A.horiz) + float(st.B.horiz)
	var nul := night_under_lift if night_under_moon < -50.0 else lerpf(night_under_lift, night_under_moon, smoothstep(0.02, 0.1, moon_lux))
	if under: bias += of_level("ev", under_exposure_art) - NIGHT_EYE_UNDER * nw + nul * nw - lerpf(SUN_EV_DIM, SUN_EV, sunny) * _sun_linear() * lagoon_share(water_y)
	if under: bias += deep_eye_stops(water_y - cam_y) + floor_eye_stops() * (1.0 - nw)
	# the water's haze dial (Gary 5 Dec picked 0.5 on the DEEP views) belongs to the deep: it was global, so the lagoon's haze was
	# halved too and its shaded faces stayed near black past 20 m (coherence round 1, 12 Dec: key camera darks L* 22 vs v7c 32;
	# at full haze 32, mids 58 vs 59). Full haze in the shallows, the picked dial below the knee, by the eye's depth (as the eye).
	# Style A had its own 0.75 at the shallow end (rounds A1/A3), an art dial with no physical meaning that dimmed the far water band
	# (key horizon 0.075 of lit sand vs the r7ap ceiling's 0.28); full haze won blind (look thread 20 Dec, gfogk: key, wide, gate both runs)
	RenderingServer.global_shader_parameter_set("water_fog_k", lerpf(1.0, WATER_FOG_K, smoothstep(light_neutral_z, light_neutral_z + 12.0, water_y - cam_y)) * roof_light)
	# twilight only (night_w 0..1 peaks at 0.5): dusk reads as dusk. Above and under water alike (look thread 11 Dec, Mac bench bug
	# "dusk blown"): under water it was skipped, and the steady under-water eye held the lagoon at day brightness at dusk (white sand)
	bias -= twilight_dim * 4.0 * nw * (1.0 - nw)
	# a storm's dim (overcast squared); under water it fades out over open water and with the eye's depth (the deep/night grade's
	# own weight), so open water keeps its lifted blue above the abyss's "never black" floor (storm D at 20 m went near black)
	var sdim := storm_dim * float(st.overcast) * float(st.overcast)
	if under: sdim *= 1.0 - 0.8 * _grade_floor(water_y, cam_y)
	bias -= sdim
	# above the water the finish goes by the sun's height too: whole from 30 degrees up (8:00 to 16:00), none under 8, so the gold of a low sun stays as picked
	var high := sunny * _sun_linear() * smoothstep(sin(deg_to_rad(8.0)), sin(deg_to_rad(30.0)), up_air.y)
	_sunny_air = high if not under and interior_lux <= 0.0 else 0.0
	var film := maxf(_sunny, FILM_AIR * _sunny_air) if tonemap == "godot" else 0.0
	bias += AIR_EV * _sunny_air
	env.tonemap_agx_contrast = lerpf(AGX_CON, of_level("contrast", FILM_CON), film)
	if env.adjustment_enabled or agx_fx.film > 0.0:
		env.adjustment_saturation = lerpf(SOFT_GLOW.adjustment_saturation, of_level("strength", FILM_SAT), film) * (1.0 - storm_desat * float(st.overcast) * float(st.overcast)) * (1.0 - of_level("night_desat", night_desat) * (_under("dull", 1.0) if under else float(sky_mood.get("dull", 1.0))) * nw * (1.0 - 0.7 * lamp_eye))
	_veil0 = of_level("veil", VEIL) * clampf((water_y - cam_y) / UNDER_WHITE_FADE_M, 0.0, 1.0) if under and interior_lux <= 0.0 else 0.0; agx_fx.veil = _veil0 + (room_dazzle() if under else 0.0); agx_fx.far_soft = Vector2(deg_to_rad(of_level("far_soft", 0.0)), of_level("far_soft_from", 9.0))
	RenderingServer.global_shader_parameter_set("moon_rim", _under("rim", 0.0) * nw if under else 0.0)
	RenderingServer.global_shader_parameter_set("sky_mirror", lerpf(1.0, _under("mirror", 1.0), nw) if under else 1.0)
	agx_fx.rods = _under("rods", 0.0) * nw * (1.0 - 0.7 * lamp_eye); agx_fx.rods_half = _under("rods_half", AgxEffect.ROD_HALF); var rb: Array = sky_mood.get("under", {}).get("rods_blue", [AgxEffect.ROD_BLUE.x, AgxEffect.ROD_BLUE.y, AgxEffect.ROD_BLUE.z]); agx_fx.rods_blue = Vector3(rb[0], rb[1], rb[2])   # what the night eye makes of the look's film
	var share := of_level("film", LOOK_FILM) * _sunny if under and interior_lux <= 0.0 and tonemap == "godot" else 0.0
	_film_share = share; _film_now()
	if interior_lux > 0.0:
		# indoors (a gallery, a room in Haven): the eye meters the room's own light, not the sky outside (sandbox thread,
		# 11 Dec: the aquarium at night opened to the moonlit sky's EV and its 2,000 lux tank went white)
		ev = ev100(interior_lux) - (ev100(noon_total) - SkyClock.EV_MAX)
		bias = SkyClock.EXPOSURE_BIAS.get(place, 0.0)
		# and sees in colour: the scotopic night / storm desaturation is the outdoor eye's (the aquarium at hour 22 lost half
		# its colour, coherence critique 12 Dec: grey-cyan water, C2)
		if env.adjustment_enabled: env.adjustment_saturation = float(SOFT_GLOW.adjustment_saturation)
		env.tonemap_agx_contrast = AGX_CON
	# EV100 = log2(N^2 / t) at ISO 100. f/22 keeps Godot's physical depth of field out of the way (deep focus).
	cam_attr.exposure_sensitivity = 100.0; cam_attr.exposure_aperture = 22.0
	_lens()
	cam_attr.exposure_shutter_speed = pow(2.0, ev) / (22.0 * 22.0)
	if under and not sky_mood.is_empty(): bias += _under("ev", 0.0) + (_under("dim", 1.0) * maxf(of_level("ev_dim", 0.0) * nw, of_level("ev_storm", of_level("ev_dim", 0.0)) * float(st.overcast) * float(st.overcast)) if sky_mood.has("under") else 0.0)   # how bright this mood is seen from below, stops
	elif not under and interior_lux <= 0.0: bias += float(sky_mood.get("ev", 0.0))      # and seen from over the water, stops (1 Jan: a golden hour as bright as noon bleaches its own gold)
	bias += held_ev
	_bias0 = bias; _exp0 = pow(2.0, bias) / (1.2 * pow(2.0, ev)); _under0 = under
	cam_attr.exposure_multiplier = pow(2.0, bias + _adapt)
	exposure = _exp0 * pow(2.0, _adapt)  # buffer units per nit (Godot's normalisation)
	env.sdfgi_energy = gi_k
	_push_water(water_y, up_air, beam_h, st.skylux)
	_push_sky(st)
	if sky_map: sky_map.light(st, sky_mood)
	for k in ["moon_sky", "horizon_fog"]: sky_mat.set_shader_parameter(k, 0.0 if sky_map else null)      # the true air scatters the moon's light itself
	# the sea surface's sky and sun (look/sky_dome.gdshaderinc, look/sea_*.gdshader): the dome the sky draws, the key body
	var rsw := RenderingServer
	rsw.global_shader_parameter_set("water_dome_sun", sky_mat.get_shader_parameter("dome_sun"))
	rsw.global_shader_parameter_set("water_sky_norm", sky_mat.get_shader_parameter("sky_norm"))
	rsw.global_shader_parameter_set("sky_turbidity", turbidity)
	rsw.global_shader_parameter_set("sky_overcast", st.overcast)
	# the deck's zenith nits: its light on level ground (Lz x 7 pi / 9) is the clock's cloudy sky light, as the clear dome's is
	var oc_zenith := (float(st.skylux) - SkyClock.NIGHT_SKY_LUX) * 9.0 / (7.0 * PI)
	rsw.global_shader_parameter_set("sky_oc_zenith", oc_zenith)
	sky_mat.set_shader_parameter("sky_oc_beam", st.oc_beam_k)
	rsw.global_shader_parameter_set("sky_rayleigh", rayleigh)
	rsw.global_shader_parameter_set("sky_horizon_k", horizon_k)
	rsw.global_shader_parameter_set("sky_blue", lerpf(1.0, SKY_BLUE, high))
	rsw.global_shader_parameter_set("sea_air_true", AIR_TRUE)
	rsw.global_shader_parameter_set("sea_air_white", Vector3.ONE.lerp(_white_under(), AIR_WHITE * high))
	rsw.global_shader_parameter_set("water_sun_air", up_air)
	rsw.global_shader_parameter_set("water_sun_lux", beam_h / maxf(up_air.y, 0.02) if up_air.y > 0.0 else 0.0)
	if agx_fx.enabled:
		agx_fx.bloom = bloom; agx_fx.bloom_thr = bloom_thr; agx_fx.vignette = maxf(vignette, of_level("edges", 0.0) * clampf((water_y - cam_y) / UNDER_WHITE_FADE_M, 0.0, 1.0)) if under else vignette
		agx_fx.exposure = exposure; agx_fx.buf_scale = exposure   # Godot's buffer arrives already exposed (measured 27 Nov)
		agx_fx.white_now = SkyClock.white_now(st)
		agx_fx.sun_dir = to_godot(st.sun.dir); agx_fx.under = under
		var open_sea := is_instance_valid(_surface) and _surface.fft != null; agx_fx.sea_y = water.level; agx_fx.sea_melt = FftSea.MELT if open_sea else 0.0; agx_fx.sea_mist = SkyMap.mist(sky_mood) if open_sea else 0.0; agx_fx.sea_waves = 0.004 * pow(float(_surface.fft.foam.U), 2.0) if open_sea else 0.0
		agx_fx.moon_a = _moon_view(st.A.dir, SkyClock.MOONS[0].drawn_deg * MOON_DRAWN_K)
		agx_fx.moon_b = _moon_view(st.B.dir, SkyClock.MOONS[1].drawn_deg * MOON_DRAWN_K)
		var kw := clampf((water_y - cam_y) / UNDER_WHITE_FADE_M, 0.0, 1.0)
		var dg: Vector3 = depth_gain(water_y - cam_y, depth_colour_share) if depth_colour else Vector3.ONE
		var uw: Vector3 = _white_under()
		agx_fx.depth_gain = dg * Vector3.ONE.lerp(uw, kw)
		agx_fx.grade_far = (GRADE_FAR_M if grade_deep_only else 0.0) if pre_grade else -1.0
		agx_fx.teal_trim = teal_trim; agx_fx.deep_lift = deep_lift
		agx_fx.far_share = lerpf(1.0, of_level("far_blue", FAR_TINT), lagoon_share(water_y))
		agx_fx.grade_floor = _grade_floor(water_y, cam_y) if grade_deep_only else 0.0
	# the seabed's depth under the eye (core/world/bathymetry.gd), for the god rays' dark gaps (look/god_rays.gdshaderinc): the
	# lagoon's floor depth everywhere made them end 1 m under the eye in open water, so the gaps were floored away
	if _grade_bt == null: _grade_bt = bathymetry()
	var gcam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if gcam:
		var efd := floor_depth_at(gcam.global_position.x, gcam.global_position.z)
		RenderingServer.global_shader_parameter_set("water_eye_floor", efd)
		_eye_floor_d = efd   # the water the eye is in (_water_optics), from the next push
	var op := _water_optics()
	var a: Vector3 = op.a; var b: Vector3 = op.b; var bbv: Vector3 = op.bb
	# the water's light field at z_ref (sky from above, the sand's bounce from below): the lagoon's GI content is under water
	# whatever the eye, so the GI's sky (look/sky.gdshader under_*, cubemap passes only) is this field above water too
	var tr := WaterOptics.refract_sun(up_air)
	var kd: Vector3 = _art_k((a + bbv) / tr.y)
	var att := Color(exp(-kd.x * z_ref), exp(-kd.y * z_ref), exp(-kd.z * z_ref))
	var ku: Vector3 = _art_k((a + bbv) / 0.75)
	var sky_in := maxf(float(st.skylux), night_floor_lux)   # the night floor (art), as _push_water
	var hue := sky_hue(float(st.overcast))
	if not sky_mood.is_empty() and sky_mood.get("under", {}).has("sky"):      # the colour a mood's sky gives the water, over the computed dome's (rgb, any brightness)
		var m: Array = sky_mood.under.sky; hue *= Vector3.ONE.lerp(Vector3(m[0], m[1], m[2]), of_level("mood_sky", 1.0)); hue /= maxf(hue.dot(Vector3(0.2126, 0.7152, 0.0722)), 1e-6)
	RenderingServer.global_shader_parameter_set("water_sky_hue", hue)
	var side: Array = sky_mood.get("under", {}).get("side", [0.0, 0.0, 0.0]); var to := to_godot(st.sun.dir); to.y = 0.0      # a low sun's side of the sky (look/water_physics w_sky_side)
	RenderingServer.global_shader_parameter_set("water_sky_side", Vector3(side[0], side[1], side[2])); RenderingServer.global_shader_parameter_set("water_sky_to", to.normalized())
	var gold: Array = sky_mood.get("under", {}).get("gold", [1.0, 1.0, 1.0, 0.0, 12.0]); var gl := maxf(0.2126 * gold[0] + 0.7152 * gold[1] + 0.0722 * gold[2], 1e-6) / 1.2      # "gold": the colour the haze keeps on a low sun's side, how much of it, and how close to the sun, a third brighter than the blue it replaces (as dark as that it is mustard); the deeper, the closer to the sun (look/water_physics w_side_gold)
	RenderingServer.global_shader_parameter_set("water_side_gold", Vector4(gold[0] / gl, gold[1] / gl, gold[2] / gl, gold[3])); RenderingServer.global_shader_parameter_set("water_side_near", gold[4] * (1.0 + maxf(water_y - cam_y, 0.0) / GOLD_M))
	# the sun's own colour at this hour, as it lands on things (light_color before the water's loss), unit luminance: the shafts carry it (look/god_rays)
	var sun_c := _light_col(tint).srgb_to_linear()
	sun_hue = Vector3(sun_c.r, sun_c.g, sun_c.b) / maxf(sun_c.get_luminance(), 1e-6)
	RenderingServer.global_shader_parameter_set("water_sun_hue", sun_hue)
	RenderingServer.global_shader_parameter_set("water_sun_in", sun_in(sun_hue) if key == "sun" else sun_hue)
	var ek: Vector3 = Vector3(exp(-ku.x * z_ref), exp(-ku.y * z_ref), exp(-ku.z * z_ref)) * sky_in * WaterOptics.FRESNEL_SKY * sky_fill_k * hue
	# + the sand's bounce from below (Lighting's sand bounce: the lower hemisphere lit by the sand), half the sphere each
	var H := water_y - floor_y
	var bt := bounce_tint() * SunMap.base()   # (a stronger sun on the sand is a stronger light back up: before, a level's "base" lit the sand and left its shade as it was)
	var eh: Vector3 = (Vector3(exp(-kd.x * H), exp(-kd.y * H), exp(-kd.z * H)) * beam_h * WaterOptics.FRESNEL_SUN * bt
		+ Vector3(exp(-ku.x * H), exp(-ku.y * H), exp(-ku.z * H)) * sky_in * WaterOptics.FRESNEL_SKY * sky_fill_k * hue)
	var sand := Vector3(bounce_sand().r, bounce_sand().g, bounce_sand().b)
	var eu: Vector3 = (eh - Vector3(exp(-kd.x * H), exp(-kd.y * H), exp(-kd.z * H)) * beam_h * WaterOptics.FRESNEL_SUN * bt * (1.0 - of_level("floor_sun", 1.0))) * sand * Vector3(exp(-ku.x * (H - z_ref)), exp(-ku.y * (H - z_ref)), exp(-ku.z * (H - z_ref)))
	var lc := _light_col(tint * att).srgb_to_linear()   # the sun as Godot draws it at z_ref, taken back up to the surface: the reef light's sun is the drawn sun
	if reef_light: _rl_s = {"water_y": water_y, "floor_y": floor_y, "sun": tr, "sun_loss": kd,
		"sun_e": Vector3(lc.r * exp(kd.x * z_ref), lc.g * exp(kd.y * z_ref), lc.b * exp(kd.z * z_ref)) * beam_h * WaterOptics.FRESNEL_SUN * bt,
		"sky_e": hue * sky_in * WaterOptics.FRESNEL_SKY * sky_fill_k, "loss": _reef_loss(a, b, water_y), "glow": b * (1.0 - DE_F) * REEF_WATER, "glow_g": DE_G,
		"untint": Vector3.ONE / Vector3.ONE.lerp(lit_tint() * SunMap.base() / bt, clampf(1.0 - (exp(-ku.y * H) * sky_in * WaterOptics.FRESNEL_SKY * sky_fill_k * hue.y) / maxf(eh.y, 1e-9), 0.0, 1.0)),
		"sand_nits": eh * sand / PI}
	sky_mat.set_shader_parameter("under_k", 1.0)
	ek *= roof_light; eu *= roof_light
	sky_mat.set_shader_parameter("under_down", ek / PI)
	sky_mat.set_shader_parameter("under_up", eu / PI)
	# CORTAO light-weighted occlusion: each open ray counts by the field's luminance from its direction (the GI's own two halves)
	var lum := func(v: Vector3) -> float: return v.dot(Vector3(0.2126, 0.7152, 0.0722))
	cortao_fx.light_down = lum.call(ek); cortao_fx.light_up = lum.call(eu)
	var amb_sky := env.sdfgi_enabled or _gi_reset > 0
	RenderingServer.global_shader_parameter_set("water_amb_sky", 1.0 if amb_sky else 0.0)
	var floor_amb := ek / PI      # the ambient the floor's shaders divide their fill by (water_physics w_fill_ratio), floor facing up
	if under:
		light.look_at_from_position(Vector3.ZERO, -tr, Vector3.FORWARD if absf(tr.y) > 0.99 else Vector3.UP)
		light.light_intensity_lux = beam_h * WaterOptics.FRESNEL_SUN / tr.y * of_level("beam", 1.0)
		light.light_color = _light_col(tint * att)
		light.light_indirect_energy = 1.0
		# the sun as seen from under a wavy surface: its disc refracted (0.53 / 1.333 deg) widened by the waves' slope, each
		# facet bending the beam by (1 - 1/1.333) x its slope: so shadows are crisp at contact and soften with height
		var spread := SUN_DISC_DEG / WaterOptics.N_WATER + 2.0 * (1.0 - 1.0 / WaterOptics.N_WATER) * of_level("slope", sea_rms_slope) * 57.2958
		# test lever (look thread, A22 soft-sun round: 6 deg split): a floor on the sun's angular size under water, AO_SUN_SPREAD_DEG
		if OS.get_environment("AO_SUN_SPREAD_DEG") != "":
			spread = maxf(spread, float(OS.get_environment("AO_SUN_SPREAD_DEG")))
		set_sun_width(light, spread); light.shadow_opacity = 1.0 - clampf(of_level("shade_open", 0.0), 0.0, 1.0)
		# Without GI, the ambient stays one colour (the field's mean); Godot's sky-sourced ambient read black in the 28 Nov
		# check (cubemap ambient path, open question), and SDFGI replaces the ambient anyway.
		var amb: Vector3 = (ek + eu) * 0.5 / PI * exposure            # ambient is in buffer units (measured 27 Nov)
		var mx := maxf(amb.x, maxf(amb.y, amb.z))
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = _amb_col(Color(amb.x / mx, amb.y / mx, amb.z / mx)) if mx > 0.0 else Color.BLACK
		env.ambient_light_energy = mx
		RenderingServer.global_shader_parameter_set("water_amb_ref", amb / maxf(exposure, 1e-12))
		if not amb_sky: floor_amb = amb / maxf(exposure, 1e-12)
	else:
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		var dz := dome(Vector3.UP, _dome_sun)
		dz = (dz / maxf(dz.dot(Vector3(0.2126, 0.7152, 0.0722)), 1e-12)).lerp(Vector3.ONE, float(st.overcast))   # the deck is grey
		var dm := maxf(dz.x, maxf(dz.y, dz.z))
		var dc := Color(dz.x / dm, dz.y / dm, dz.z / dm) if dm > 0.0 else Color.WHITE
		env.ambient_light_color = _amb_col(dc)
		env.ambient_light_energy = st.skylux / PI * exposure
		var ac: Color = dc * (st.skylux / PI)
		RenderingServer.global_shader_parameter_set("water_amb_ref", Vector3(ac.r, ac.g, ac.b))
		if not amb_sky: floor_amb = Vector3(ac.r, ac.g, ac.b)
		light.look_at_from_position(Vector3.ZERO, -up_air, Vector3.FORWARD if absf(up_air.y) > 0.99 else Vector3.UP)
		light.light_intensity_lux = beam_h / maxf(up_air.y, 0.02)
		light.light_color = tint.lerp(tint.linear_to_srgb(), SUN_AIR * high)
		set_sun_width(light, SUN_DISC_DEG); light.shadow_opacity = 1.0
		# the GI's sand is under water: its bounce sees the sun as it arrives at z_ref (through the surface, refracted, attenuated),
		# not the air's full beam (Godot's indirect energy is one scalar: the luminance of that loss)
		var lum_att := att.r * 0.2126 + att.g * 0.7152 + att.b * 0.0722
		light.light_indirect_energy = WaterOptics.FRESNEL_SUN * maxf(up_air.y, 0.02) / tr.y * lum_att
	OwnLight.tell(light, env)
	# the sea floor map's capture has no sky and no GI, so its floor lost the water's fill (sky through the surface + sand
	# bounce) and the mirror under the surface read navy (Gary's T1 shot, 28 Nov): give its capture the same ambient
	_floor_amb = floor_amb
	if is_instance_valid(_surface) and _surface.floor_map: _surface.floor_map.set_ambient(floor_amb, eh * sand / PI)
	# SDFGI keeps its probes' light over many frames: after a jump in the light (the hour slider, a teleport across day and night)
	# that cache is the old light, shown at the new exposure (surface thread, 28 Nov: noon-lit sand blown out at 23:00).
	# A jump of more than SDFGI_RESET_STOPS in EV100 drops the cache: GI off until two frames have been drawn without it, then
	# on again, rebuilt from the new light (Godot has no reset call; a toggle inside one frame is never drawn and changes nothing).
	if env.sdfgi_enabled and last.has("ev100") and absf(ev - float(last.ev100)) > SDFGI_RESET_STOPS:
		env.sdfgi_enabled = false; _gi_reset = 2
		if not RenderingServer.frame_post_draw.is_connected(_gi_reset_tick): RenderingServer.frame_post_draw.connect(_gi_reset_tick)
	_sky_rev += 1; sky_mat.set_shader_parameter("sky_rev", float(_sky_rev % 1000))   # the light changed: rebuild the sky's cubemap (look/sky.gdshader sky_time)
	last = {"key": key, "elev": body.elev, "total_lux": st.total, "sky_lux": st.skylux, "beam_h": beam_h,
		"ev100": ev, "bias": bias, "under": under, "night_w": nw, "overcast": st.overcast, "beam_k": st.oc_beam_k, "oc_zenith": oc_zenith}
	return last

const OwnLight := preload("res://look/own_light.gd")      # corals lit by our own lines instead of Godot's lamp program (AO_OWN_LIGHT)
## Light shafts: ROCK_SHADE = rock and what moves cut them (adapters/godot/rock_shade.gd, mover_shade.gd); 0 = the waves alone (checks)
static var ROCK_SHADE := _pick("AO_ROCK_SHADE", 1.0, 0.0)
## Reef light (22 Dec, look/reef_light.gdshaderinc): the water's own bounced light from a grid round the eye, in place of SDFGI (which is off with
## it) and of style A's explicit sand bounce; the screen AO darkens what the grid cannot see (ao_reef). AO_REEF_LIGHT=0 = SDFGI
static var REEF_LIGHT := _pick("AO_REEF_LIGHT", 1.0, 0.0) > 0.5   # (SeaFloorMap.UNDER_ON follows it)
## The water between things in the reef light (22 Dec; two blind critics: "shade is neutral grey, it should be blue from the water above with a warm
## bounce from the sand below"). Two roots: the bounced light lost no more red than green on its way, and the lit water's own light, which is what
## a shaded wall looks out at, was not counted. Now each colour is lost at its own rate (red's extra loss mostly given back, REEF_RED) and the
## water glows as in the haze (w_b_glow, one scattering). Exact numbers: tools/lagoon_shade_exact.py. AO_REEF_WATER=0 = a neutral loss, no glow
static var REEF_WATER := _pick("AO_REEF_WATER", 1.0, 0.0)
static var REEF_RED := _pick("AO_REEF_RED", 0.95, 0.0)   # an art choice: the share of red's extra loss given back between things. True water (0) turns shade teal, .5 (as on the way to the eye) still green-blue, .8 blue-violet
const DE_F := 0.81          # as look/water_physics.gdshaderinc: the share of the scattering in the forward peak, and the rest's HG g
const DE_G := 0.9 / 1.9
func _reef_loss(a: Vector3, b: Vector3, water_y: float) -> Vector3:
	var c := a + b * (1.0 - DE_F); c.x -= REEF_RED * lagoon_share(water_y) * maxf(a.x - a.y, 0.0)
	return (Vector3.ONE * (a.y + 0.019 * b.y)).lerp(c, REEF_WATER)   # 0: green's rate for all, the back-scattered share alone (as WaterOptics bb)
static var REEF_AO_R := _envf("AO_REEF_AO_R", 1.2)   # m: the screen AO's reach beside the reef light (look/reef_light.gdshaderinc ao_reef)
var reef_light: ReefLight = null
var _nemo_bounce0 := _envf("AO_NEMO_BOUNCE", 1.0)
func set_reef_light(v: bool) -> void:
	if v and reef_light == null:
		reef_light = ReefLight.new(); reef_light.setup()
		RenderingServer.global_shader_parameter_set("reef_light_tex", reef_light.tex)
	if reef_light: reef_light.set_on(v)
	sdfgi_wanted = not v; env.sdfgi_enabled = not v; env.ssil_enabled = not v   # its own bounce, so not Godot's on top
	RenderingServer.global_shader_parameter_set("water_nemo_bounce_k", 0.0 if v else _nemo_bounce0)
	if cortao_fx: cortao_fx.radius = REEF_AO_R if v else 1.2

## a place with its own light, worked out once (a level's "light_grid"); null = the lagoon's live grid
var place_light: PlaceLight = null:
	set(v):
		place_light = v; PlaceLight.on = v != null
		if v: v.setup()
		else: PlaceLight.off()

func _reef_light_step() -> void:
	if place_light != null:
		if not _rl_s.is_empty(): place_light.step(_rl_s.sand_nits)
		return
	if reef_light == null or not is_instance_valid(_surface) or _surface.floor_map == null: return
	var c := get_viewport().get_camera_3d() if is_inside_tree() else null
	if c == null or _rl_s.is_empty() or water.level - c.global_position.y > 14.0: return   # the lagoon's grid: not far down the reef wall
	reef_light.step(_surface.floor_map, c.global_position, _rl_s)
var _rl_s := {}
var _floor_amb := Vector3.ZERO

var sdfgi_wanted := true    # the user's SDFGI switch (test level): a GI reset in flight turns it back on only if wanted

func _gi_reset_tick() -> void:
	_gi_reset -= 1
	if _gi_reset <= 0:
		RenderingServer.frame_post_draw.disconnect(_gi_reset_tick); env.sdfgi_enabled = sdfgi_wanted

## Godot reads a light's colour (and the ambient's) as a display colour and turns it to linear itself. The clock's sun colour and the water's loss
## are linear, so handed over as they are they were taken to the power 2.2: the drawn sun fell short of the light model by 30 % in red, 42 % in
## green and 60 % in blue at noon (one flat floor, tests/test_reef_light_world.gd, 22 Dec 2026), while the haze and the glow had all of it.
## SUN_LINEAR 1 hands it over as a display colour, so what Godot uses is what the clock says. The ambient's follows with the reef light.
static var SUN_LINEAR := _pick("AO_SUN_LINEAR", 1.0, 0.0)
static var SUN_AIR := _pick("AO_SUN_AIR", 1.0, 0.0)   # the same above the water: neutral limestone was drawn skin-coloured at noon (rock thread, 22 Dec). 0 = before
## By day only: dusk and night were picked by eye with the old colour (Gary, Nov to Dec) and wait for their own
## before and after. SUN_EV: stops the lagoon's exposure takes away in full sun. It was 0.55 (SUN_EV_DIM), to keep lit sand at the brightness of
## 27 Nov when the sun's colour was cured. On 22 Dec Gary locked the look of a sunnier picture (project files plans/look/STYLE.md), so in full
## sun the lagoon no longer gives light back. Dusk and grey days keep SUN_EV_DIM (the water thread saw 18:00 turn neon blue without that); the
## deep and the night never had it (lagoon_share, _sun_linear). FULL_SUN: the direct sun's share from which a day counts as sunny.
## AO_SUN_EV=0.55 = the look before.
const SUN_EV_DIM := 0.55
const FULL_SUN := 0.67
static var SUN_EV := _envf("AO_SUN_EV", 0.0)
func _sun_linear() -> float: return SUN_LINEAR * (1.0 - night_weight(float(state.get("total", 0.0)))) if not state.is_empty() else SUN_LINEAR
func _light_col(c: Color) -> Color: return c.lerp(c.linear_to_srgb(), _sun_linear())
func _amb_col(c: Color) -> Color: return c.linear_to_srgb() if reef_light and reef_light.on or SUN_LINEAR > 0.5 else c

func _art_k(k: Vector3) -> Vector3:
	## light_neutral: the light's per-band loss pulled toward its luminance-weighted mean (colour only)
	var m := k.dot(Vector3(0.2126, 0.7152, 0.0722))
	# (that mean lets red, which dies in the first metres, darken the water all the way down: at 18 m three times too dark, darker than 30 m. A level with "neutral_true" takes the loss that leaves the light really left at the end of its neutral depth)
	if of_level("neutral_true", 0.0) > 0.0: var n := maxf(light_neutral_z, 1.0); m = lerpf(m, -log(0.2126 * exp(-k.x * n) + 0.7152 * exp(-k.y * n) + 0.0722 * exp(-k.z * n)) / n, of_level("neutral_true", 0.0))
	return k.lerp(Vector3(m, m, m), clampf(light_neutral, 0.0, 1.0))

static func _moon_view(d: Vector3, drawn_deg: float) -> Vector4:
	var g := to_godot(d)
	return Vector4(g.x, g.y, g.z, deg_to_rad(drawn_deg) * 0.5)

# ---- water uniforms (shared by every water-aware shader: look/water_physics.gdshaderinc) ----

## The open world's floor for the water beyond the drawn floor (look/sea_bathy.gdshaderinc): the world height record sampled
## every step m over its extent into a depth map (m under the still surface). Game start work (257 x 257 samples at 16 m).
var depth_map: ImageTexture = null
func set_depth_map(w: WorldHeight, step := 8.0) -> void:
	## 5 Dec (all-angles look): seen from above, the sea's colour comes from this map, so at 16 m and in a 32-bit float format
	## the atoll drew in blocks (R32F is not linearly filterable on every GPU: lavapipe samples it nearest). Now 8 m in half
	## floats (always filterable; 1 m steps only past 1 km deep), 513 x 513 = 0.5 MB.
	var e := WorldHeight.EXTENT
	_depth_map(int(roundf(2.0 * e / step)) + 1, Vector2(-e, -e), step, func(x: float, z: float) -> float: return w.surface_y - w.y_at(x, z))

## The same for a level built from a record with its own ground (blockout/blockout_level.gd): without it the water took the lagoon's flat sand, 2.4 m
## down, to go on for ever round every such level, and an eye above that depth saw a pale plain over deep water (grey edge, top of the Arch, 23 Dec).
## `ground` = the record's height field (h in metres, NaN = a hole: a shaft or a cave mouth, taken as HOLE_M deep). Past its edge: the open ocean
const HOLE_M := 40.0
func set_level_depth(ground: Dictionary) -> void:
	var c: float = ground.get("cell", 1.0); var nx: int = ground.nx; var nz: int = ground.nz; var h: PackedFloat32Array = ground.h
	_depth_map(maxi(nx, nz), Vector2(ground.x0, ground.z0), c, func(x: float, z: float) -> float:
		var i := roundi((x - float(ground.x0)) / c); var j := roundi((z - float(ground.z0)) / c)
		if i >= nx or j >= nz: return HOLE_M
		var y := h[j * nx + i]
		return HOLE_M if is_nan(y) else LagoonWaterField.SURFACE_Y - y)

func _depth_map(n: int, org: Vector2, step: float, depth_at: Callable) -> void:
	var t0 := Time.get_ticks_msec()
	var img := Image.create_empty(n, n, false, Image.FORMAT_RH)
	for j in n:
		for i in n: img.set_pixel(i, j, Color(depth_at.call(org.x + i * step, org.y + j * step), 0, 0))
	depth_map = ImageTexture.create_from_image(img)
	print_verbose("water depth map %d x %d in %d ms" % [n, n, Time.get_ticks_msec() - t0])
	RenderingServer.global_shader_parameter_set("water_depth_map", depth_map.get_rid())
	ShaderNumbers.put("water_depth_rect", Vector4(org.x, org.y, step, n))

static func declare_globals() -> void:
	## global uniforms must exist before shaders compile (headless scripts can't rely on project.godot entries)
	SeaSurface.globals()            # sea_god: the frame count the averaged noises step with (look/seabed_surface: the sea fans' skin)
	FftSea.declare_globals()        # sea_open_gain / sea_open_teal (the abyss, water_physics w_deep)
	SeaFloorMap.declare_globals()   # the underwater view reads the floor map (is there a floor under this ray: lagoon or abyss)
	KeptShade.declare_globals(); OwnLight.declare_globals()
	MoverShade.declare_globals()    # sun_under reads the movers' shade map (AO_MOVER_SHADE)
	SeaMirror.declare_globals()     # the underside reads the planar mirror (AO_MIRROR_PLANAR); the world shaders' clip reads water_mirror_on
	if Engine.has_meta("water_globals"): return
	var F := RenderingServer.GLOBAL_VAR_TYPE_FLOAT; var V := RenderingServer.GLOBAL_VAR_TYPE_VEC3
	var defs := {"water_y": [F, LagoonWaterField.SURFACE_Y], "water_floor_y": [F, 0.0], "water_alive": [F, 0.0],
		"water_a": [V, Vector3.ZERO], "water_b": [V, Vector3.ZERO], "water_kd": [V, Vector3.ZERO], "water_ku": [V, Vector3.ZERO], "water_kd_true": [V, Vector3.ZERO], "water_ku_true": [V, Vector3.ZERO], "water_neutral_z": [F, 3.0],
		"water_sun_w": [V, Vector3.UP], "water_bounce_tint": [V, Vector3.ONE], "water_sky_hue": [V, Vector3.ONE], "water_sun_hue": [V, Vector3.ONE], "water_sun_in": [V, Vector3.ONE], "water_sky_side": [V, Vector3.ZERO], "water_side_gold": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(1, 1, 1, 0)], "water_side_near": [F, 12.0], "water_sky_to": [V, Vector3.RIGHT], "water_nemo_bounce_k": [F, float(OS.get_environment("AO_NEMO_BOUNCE")) if OS.get_environment("AO_NEMO_BOUNCE") != "" else 1.0], "water_es0": [F, 0.0], "water_roof": [F, 1.0], "water_ek0": [F, 0.0], "water_exposure": [F, 1.0],
		"water_glow_k": [F, 1.0], "water_glow_de": [F, 1.0 if GLOW_DE else 0.0], "water_ripple": [F, RIPPLE], "water_mirror_fe": [F, _pick("AO_MIRROR_FLOOR_E", 3.0, 1.0 if MIRROR_FLOOR_E else 0.0)], "water_mirror_k": [F, UNDER.water_mirror_k[0]], "water_under_calm": [F, UNDER.water_under_calm[0]], "water_under_net": [F, UNDER.water_under_net[0]], "water_under_facets": [F, UNDER.water_under_facets[0]], "water_under_sand": [F, UNDER.water_under_sand[0]], "water_under_hue": [F, UNDER.water_under_hue[0]], "reef_ao_share": [F, _envf("AO_REEF_AO_SHARE", 0.75)], "reef_ao_own": [F, _envf("AO_REEF_AO_OWN", 0.0)], "reef_shade_white": [F, _envf("AO_SHADE_WHITE", 0.0)], "reef_shade_lift": [F, _envf("AO_SHADE_LIFT", 0.0)], "reef_shade_deep": [F, _envf("AO_SHADE_DEEP", 0.0)], "reef_shade_open": [F, 0.0], "reef_fish_shade": [F, _envf("AO_FISH_SHADE", 1.0)], "water_silt": [RenderingServer.GLOBAL_VAR_TYPE_VEC2, Vector2.ZERO], "water_clear": [F, 0.0], "water_far_paint": [F, _pick("AO_FAR_PAINT", 0.0, 1.0)], "water_view_red": [F, 0.0], "water_glow_exact": [F, _pick("AO_GLOW_EXACT", 1.0, 0.0)],
		# the surface seen from below (look/sea_under): the waves' slope kept far off / near, the window edge's softening, up-turned mirror rays folded
		"water_under_far": [F, _envf("AO_UNDER_FAR", 0.35)], "water_under_near": [F, UNDER.water_under_near[0]], "water_under_edge": [F, UNDER.water_under_edge[0]], "water_under_fold": [F, _envf("AO_UNDER_FOLD", 0.0)], "water_under_lp": [F, _envf("AO_UNDER_LP", 0.0)],
		 "water_window_top": [F, 0.0], "water_glow_floor": [F, 0.0 if OS.get_environment("AO_GLOW_FLOOR") == "0" else 1.0], "water_floor_sun": [F, 1.0], "reef_fill_form": [F, 0.0], "reef_coral_lit": [F, 0.0], "reef_coral_grain": [F, 0.0], "reef_shade_water": [F, 0.0], "water_under_pale": [F, 0.0], "water_under_foam": [F, 1.0], "water_under_soft": [F, 0.0], "water_under_crisp": [F, 0.0], "water_under_band": [F, 0.0], "water_under_patch": [F, 0.0], "water_under_inside": [F, 0.0], "water_under_top": [F, 0.0], "water_glint0": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO], "water_glint1": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO], "water_under_long": [F, 0.0], "water_sand_pale": [F, _envf("AO_SAND_PALE", 0.0)], "water_net_knots": [F, 0.0], "water_net_dark": [F, 1.0], "water_net_hue": [F, 0.0], "water_sand_cool": [F, 0.0], "water_sand_seam": [F, 0.0], "reef_gap_dark": [F, 0.0], "water_sand_deep_shade": [F, 1.0], "water_sand_deep": [F, 0.0], "water_sand_deep_pale": [F, 0.0], "water_sand_deep_red": [F, 1.0], "water_sand_deep_m": [F, 10.0], "water_sand_red": [F, 1.0], "water_sand_far": [F, 0.0], "water_red_to": [F, 0.0], "water_paint_deep": [F, 0.0], "water_one_water": [F, -1.0], "water_ripple_off": [F, 1.0 if OS.get_environment("AO_RIPPLE_OFF") == "1" else 0.0], "water_unified": [F, WATER_UNIFIED], "water_fog_k": [F, WATER_FOG_K], "water_style": [F, 1.0 if STYLE == "nemo" else 0.0], "water_fog_spectral": [F, float(OS.get_environment("AO_FOG_SPECTRAL")) if OS.get_environment("AO_FOG_SPECTRAL") != "" else 0.0], "water_snell": [RenderingServer.GLOBAL_VAR_TYPE_VEC2, Vector2(float(OS.get_environment("AO_SNELL_K")) if OS.get_environment("AO_SNELL_K") != "" else 1.0, float(OS.get_environment("AO_SUN_DISC_K")) if OS.get_environment("AO_SUN_DISC_K") != "" else 1.0)], "water_shade_tint": [V, shade_tint(true)], "water_lit_tint": [V, shade_tint(false)], "water_sand_k": [F, float(OS.get_environment("AO_SAND_K")) if OS.get_environment("AO_SAND_K") != "" else 1.0], "water_sand_wet": [F, WorldTextures.wet_k], "water_sand_warm": [F, SAND_WARM], "water_caus_pool0": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO], "water_caus_pool1": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO], "water_eye_floor": [F, 0.0], "water_glow_ms": [F, 1.0], "water_bathy": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO], "water_ocean_depth": [F, 1000.0], "water_far_sand": [V, Vector3(0.82, 0.68, 0.44)], "water_zref": [F, 2.0], "water_sky_nits": [F, 0.0], "water_rrs": [V, Vector3.ZERO], "water_rrs_deep": [V, Vector3.ZERO], "water_lamp": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO], "water_box0_min": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO], "water_box0_max": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO], "water_box1_min": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO], "water_box1_max": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO], "water_box2_min": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO], "water_box2_max": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO], "water_box0_light": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO], "water_box1_light": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO], "water_box2_light": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO], "water_box0_port": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO], "water_box1_port": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO], "water_box2_port": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO],
		"water_sand_slope": [F, float(OS.get_environment("AO_SAND_SLOPE")) if OS.get_environment("AO_SAND_SLOPE") != "" else 1.0],
		"water_sand_wet_fill": [F, 0.0 if OS.get_environment("AO_SAND_WET_FILL") == "0" else 1.0],
		"water_sand": [RenderingServer.GLOBAL_VAR_TYPE_COLOR, Color.WHITE],
		# the light net (look/caustics.gdshaderinc): its map, and x 1 = read the map / 0 = none (per pixel with CAUS_PER_PIXEL, checks), y the net's time (-1 = TIME)
		"water_caus_map": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, RID()], "water_sun_map": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, RID()], "water_sun_org": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO],
		"water_depth_map": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, RID()], "water_depth_rect": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO],
		"water_caus_k": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.0, -1.0, 0.0, 0.0)], "water_net_far": [V, Vector3(4.0, 24.0, 0.3)],
		# the sea surface (water surface thread): the sky dome's shape sun and scale, the key body in air and its beam lux
		"water_amb_ref": [V, Vector3.ONE], "water_fill_ao": [F, 1.0], "water_amb_sky": [F, 0.0],
		"rain_k": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO],      # rain: how hard, its clock, its slant (adapters/godot/rain.gd)
		"moon_rim": [F, 0.0], "sky_mirror": [F, 1.0],      # look/girl_light, girl_hair; look/painted_shell
		"water_dome_sun": [V, Vector3.UP], "water_sky_norm": [F, 0.0], "sky_turbidity": [F, turbidity], "sky_overcast": [F, 0.0], "sky_oc_zenith": [F, 0.0], "sky_rayleigh": [V, rayleigh], "sky_horizon_k": [F, horizon_k], "sea_view": [F, 0.0], "moon_eye_to": [V, Vector3.ZERO], "sea_here": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO], "sea_here_tilt": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO], "sea_air_true": [F, 0.0], "sea_air_white": [V, Vector3.ONE], "sky_blue": [F, 1.0], "sky_time": [F, 0.0], "sky_eye": [V, Vector3.ZERO], "water_sun_air": [V, Vector3.UP], "water_sun_lux": [F, 0.0],
		# CORTAO screen AO (look/screen_ao.gdshaderinc): the result texture and 1 = on
		"reef_light_tex": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER3D, RID()], "reef_light_org": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO], "reef_light_rim": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO], "reef_light_lay": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0, 1, 1, 1)], "reef_light_k": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(1, 1, 1, -1)], "place_glow_tex": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER3D, RID()],   # adapters/godot/reef_light.gd
		"cortao_ao": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, RID()], "cortao_on": [F, 0.0],
		"school_tex": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER3D, RID()], "school_side_tex": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER3D, RID()], "school_at": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO], "school_size": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(1, 1, 1, 0)], "school_sun": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0, 1, 0, 0)],   # adapters/godot/school_shade.gd
		"sun_screen_tex": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, RID()], "sun_screen_k": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO],   # the sun under water once a pixel (look/sun_screen.gdshaderinc)
		# god rays at half size (adapters/godot/god_rays_effect.gd): its texture and 1 = read it (look/god_rays.gdshaderinc god_rays_auto)
		"god_tex": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, RID()], "god_half": [F, 0.0], "god_beam_tex": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, RID()], "god_rock_tex": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, RID()], "god_beam_org": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO], "god_beam_k": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0, 1, 1, 0)], "god_loss": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.1, 0.05, 1, 0)],
		"god_rock_vp": [RenderingServer.GLOBAL_VAR_TYPE_MAT4, Projection.IDENTITY], "god_soft": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0, 0, 0, 1)], "god_spread": [F, 0.0], "god_rock_o": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO], "god_rock_t": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO], "god_haze": [F, 0.0],
		"ship_lens": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO], "ship_lens_way": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(1, 0, 0, 0)],      # the ship's glass ball bends what lies behind it (look/ship_lens.gdshaderinc; vessel_rig.gd _lens)
		# stress-shot switch (look/hot_probe.gdshaderinc): paint pixels over this many exposed units (or non-finite) in their shader's tag colour; 0 = off
		"hot_probe": [F, float(OS.get_environment("AO_HOT_PROBE")) if OS.get_environment("AO_HOT_PROBE") != "" else 0.0]}   # set_ao turns it on once the effect runs
	for k in defs:
		RenderingServer.global_shader_parameter_add(k, defs[k][0], defs[k][1]); global_start[k] = defs[k][1]
	ShaderNumbers.start(global_start); ShaderNumbers.start(global_start, ShaderNumbers.UNDER)      # what stands still in play is written into the programs
	SkyMap.declare()
	RenderingServer.global_shader_parameter_add("water_light_map", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, RID())
	RenderingServer.global_shader_parameter_add("water_sway_map", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, RID()); RenderingServer.global_shader_parameter_add("water_sway_at", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)
	WaterSwayTable.make()      # how far the current carries a plant, worked out once a frame for every metre round the eye
	Engine.set_meta("water_globals", true); WaterLightTable.make()      # the water's light for every creature, worked out once a frame
static var global_start := {}   # name -> the value the game starts with, for the lab tools (tools/water_levers.gd): the server can't be asked in a running game

func _sea_deep_rrs() -> Vector3:
	## the open ocean's Rrs with look/sea_top's open-water art levers (FftSea's sea_open_gain / sea_open_teal, same env),
	## so the far sea in the sky dome meets the drawn sea at the far plane
	var gain := float(OS.get_environment("AO_OPEN_GAIN")) if OS.get_environment("AO_OPEN_GAIN") != "" else 2.0
	var teal := float(OS.get_environment("AO_OPEN_TEAL")) if OS.get_environment("AO_OPEN_TEAL") != "" else 0.5
	var r: Vector3 = WaterOptics.OCEAN.rrs
	return r.lerp(r.z * Vector3(0.03, 0.55, 1.0), teal) * gain

## The red a diver's eye gives back to things (look/water_physics w_c_eye; 22 Dec, agreed with the sand thread): VIEW_RED = the share of
## red's extra loss (over green's) given back between a thing and the eye, whole in the shallows and gone VIEW_RED_EASE_M below the neutral
## light's knee, so deep water keeps its own loss. The water's own light keeps its true red loss everywhere.
static var VIEW_RED := _pick("AO_VIEW_RED", 0.5, 0.0)
const VIEW_RED_EASE_M := 12.0
func view_red(water_y: float) -> float: return of_level("red", VIEW_RED) * lagoon_share(water_y)
## how much the eye is in lagoon water: 1 in the shallows, 0 VIEW_RED_EASE_M below the neutral light's knee or over the open ocean's floor, and 0 indoors (a tank)
func lagoon_share(water_y: float) -> float:
	if interior_lux > 0.0: return 0.0
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var z := water_y - cam.global_position.y if cam else 0.0
	return (1.0 - smoothstep(light_neutral_z, light_neutral_z + VIEW_RED_EASE_M, z)) * (1.0 - WaterOptics.eye_ocean(_eye_floor_d))
## Style A's old far repaint (look/water_physics w_nemo): FAR_PAINT = its share left in the lagoon. The deep keeps all of it: Gary's deep blue
## (5 and 21 Dec) was picked with it on, and without it 100 m down reads 60 % bluer
static var FAR_PAINT := _pick("AO_FAR_PAINT", 0.0, 1.0)
## The open sea's grade by distance (look/agx_post.glsl: the camera balance x (.97, .87, 1.25) from 10 to 40 m, the abyss's darks lifted a stop
## from 15 to 60 m): its share in the lagoon. It turned the far lagoon violet at dusk and lit a blue strip on the horizon at night (22 Dec)
static var FAR_TINT := _pick("AO_FAR_TINT", 0.0, 1.0)
## How the silt comes in with distance (look/water_physics w_silt_glow), m; 0 = evenly spread, as before
static var SILT_M := _pick("AO_SILT_M", 4.0, 0.0)
## A level's "clear": all the haze comes in that way, clear water's own too, over this many m; 0 = only the silt does (the lagoon)
static var CLEAR_M := _envf("AO_CLEAR_M", 0.0)
static func _envf(k: String, d: float) -> float: return float(OS.get_environment(k)) if OS.get_environment(k) != "" else d

## What the level sets once (look/shader_numbers.gdshaderinc). Asked for in _init too, before anything is loaded: with the lagoon's own numbers its programs are built only once
func _level_numbers() -> void:
	ShaderNumbers.put("water_floor_y", floor_y); SeaFloorMap.floor_level = floor_y
	ShaderNumbers.put("water_neutral_z", light_neutral_z)
	ShaderNumbers.put("water_glow_ms", glow_ms)
	ShaderNumbers.put("water_bathy", Vector4(lagoon_centre.x, lagoon_centre.y, lagoon_radius, deg_to_rad(reef_sector_deg)))
	ShaderNumbers.put("water_rrs_deep", WaterOptics.OCEAN.rrs)   # the open ocean's own colour past the reef (look/sea_top)
	ShaderNumbers.put("water_ocean_depth", ocean_depth)
	ShaderNumbers.put("water_fill_ao", 1.0 if fill_occluded else 0.0)
	ShaderNumbers.put("water_zref", z_ref)
	ShaderNumbers.put("water_clear", 1.0 if of_water("clear", CLEAR_M) > 0.0 else 0.0)
	ShaderNumbers.settle()

## What draws at the screen's size gets its pictures, before there are materials that read them (GameRoot._take_level)
func screen_pictures(size: Vector2i) -> void:
	for fx in [cortao_fx, sun_fx, god_fx]: if fx != null and fx.enabled: fx.prepare(size)

## A level's settings before its things are built and handed to the graphics card: a place draws while it loads (FirstPicture), and what was drawn with the lagoon's numbers was
## built a second time with the level's own (27 Dec: 1,356 of the calm garden's 2,084 program parts). apply() takes them again when the rest of the world stands
func take_level(ground: Dictionary) -> void:
	if ground.get("h") is PackedFloat32Array and not ground.even: set_level_depth(ground)      # how deep the water round it is
	apply(LagoonWaterField.SURFACE_Y - 1.0); ShaderNumbers.settle(); _lw = -1

## Murk round the eye, 0..1: silt stirred up among leaves hides all but the next metre, and the water there glows less. Cheap: four numbers, no apply() (kelp_wall.gd, 30 Dec)
var murk := 0.0:
	set(k):
		if absf(k - murk) > 1e-4: murk = k; _push_murk()
var _silt := 0.0
func _push_murk() -> void:
	var rs := RenderingServer; var clear := of_water("clear", CLEAR_M); var more := _water_b * MURK * murk
	rs.global_shader_parameter_set("water_b", _water_b + more)
	rs.global_shader_parameter_set("water_silt", Vector2(_silt + more.y, lerpf(clear if clear > 0.0 else SILT_M, 0.7, murk)))
	rs.global_shader_parameter_set("water_glow_k", live_glow * lerpf(1.0, 0.45, murk))
const MURK := 5.0

func _push_water(water_y: float, sun_up_air: Vector3, beam_h_lux: float, sky_lux: float) -> void:
	var op := _water_optics()
	_level_numbers()
	var a: Vector3 = op.a; var b: Vector3 = op.b; var bbv: Vector3 = op.bb
	var tr := WaterOptics.refract_sun(sun_up_air)
	var rs := RenderingServer
	rs.global_shader_parameter_set("water_y", water_y)
	SeaSurface.level = water_y   # the sea draws only the side the eye can see when clear of the waves (SeaSurface 0.3.0)
	rs.global_shader_parameter_set("water_a", a)
	rs.global_shader_parameter_set("water_view_red", view_red(water_y))
	rs.global_shader_parameter_set("water_lit_tint", lit_tint())
	rs.global_shader_parameter_set("water_bounce_tint", bounce_tint() * SunMap.base())
	ShaderNumbers.put("water_under_pale", of_level("under_pale", 0.0) * _sunny); ShaderNumbers.put("water_under_foam", of_level("under_foam", 1.0))
	ShaderNumbers.put("water_window_top", _under("top", 0.0))
	ShaderNumbers.put("water_under_soft", of_level("under_soft", 0.0) * _sunny); ShaderNumbers.put("water_under_crisp", of_level("under_crisp", 0.0) * _sunny); ShaderNumbers.put("water_under_band", of_level("under_band", 0.0) * _sunny); ShaderNumbers.put("water_under_patch", of_level("under_patch", 0.0) * _sunny); ShaderNumbers.put("water_under_inside", of_level("under_inside", 0.0) * _sunny); ShaderNumbers.put("water_under_top", of_level("under_top", 0.0) * _sunny); ShaderNumbers.put("water_under_long", of_level("under_long", 0.0))
	for u: String in UNDER: ShaderNumbers.put(u, lerpf(UNDER[u][1], of_level({"water_under_hue": "under_hue", "water_under_edge": "under_edge", "water_mirror_k": "under_reef"}.get(u, ""), UNDER[u][0]), _sunny))
	rs.global_shader_parameter_set("water_far_paint", lerpf(1.0, FAR_PAINT, lagoon_share(water_y)))
	_water_b = b; _silt = WaterOptics.silt(scat_k) * lagoon_share(water_y)
	rs.global_shader_parameter_set("water_kd", _art_k((a + bbv) / tr.y))
	rs.global_shader_parameter_set("water_ku", _art_k((a + bbv) / 0.75))
	rs.global_shader_parameter_set("water_kd_true", (a + bbv) / tr.y)   # the water's own loss, below light_neutral_z
	rs.global_shader_parameter_set("water_ku_true", (a + bbv) / 0.75)
	rs.global_shader_parameter_set("water_rrs", op.rrs)   # the deep water's own colour (look/sea_top: Rrs x Ed where the floor fades)
	rs.global_shader_parameter_set("water_sun_w", tr)
	_sun_w = tr; ReefCell.sun_way = tr; ReefCell.water_at = water.level
	rs.global_shader_parameter_set("water_es0", beam_h_lux * WaterOptics.FRESNEL_SUN * _under("sun", 1.0))   # horizontal lux of the sun just under
	rs.global_shader_parameter_set("water_ek0", maxf(sky_lux, night_floor_lux) * WaterOptics.FRESNEL_SKY * sky_fill_k * roof_light)      # horizontal lux of the sky just under
	rs.global_shader_parameter_set("water_roof", roof_light)      # what is left of the sand's sunlit bounce (look/creature_light)
	rs.global_shader_parameter_set("water_exposure", exposure)
	live_exposure = exposure
	rs.global_shader_parameter_set("sea_glint_soft", MOON_GLINT * (1.0 - _day_eye))
	live_glow = glow_k * lerpf(1.0, of_level("glow", SUNNY_GLOW), _sunny) * of_water_x("glow") * lerpf(1.0, of_level("murk", 1.0), sky_overcast * sky_overcast) * lerpf(of_level("night_glow", 1.0), 1.0, _day_eye) * _under("glow", 1.0)
	_push_murk()
	_sea_top = beam_h_lux * WaterOptics.FRESNEL_SUN + maxf(sky_lux, night_floor_lux) * WaterOptics.FRESNEL_SKY * sky_fill_k * roof_light; _sea_kd = _art_k((a + bbv) / tr.y).dot(Vector3(0.2126, 0.7152, 0.0722))
	rs.global_shader_parameter_set("water_far_sand", WorldTextures.wet_albedo(FAR_SAND, WorldTextures.wet_k))   # the far stand-in floor is wet too (look/wet_ground.gdshaderinc)
	rs.global_shader_parameter_set("water_sand", bounce_sand())
	rs.global_shader_parameter_set("water_sky_nits", sky_lux / PI)   # clear sky as a uniform dome (stand-in for the surface)

# ---- sky (look/sky.gdshader): dome scaled so its light on level ground equals the clock's sky_lux ----

static func _airmass(y: float) -> float:
	var yy := clampf(y, 0.0, 1.0)
	return 1.0 / (yy + 0.50572 * pow(rad_to_deg(asin(yy)) + 6.07995, -1.6364))

# The dome's air (28 Nov, water surface thread, Gary: "horizon seems off, very grey"): Godot's PhysicalSkyMaterial defaults
# drew a grey sky: turbidity 10 is a hazy inland sky, and its Rayleigh colour (0.3, 0.405, 0.6) is far less blue than
# lambda^-4 scattering (680/550/440 nm: 0.105, 0.246, 0.6). Clean tropical sea air (aerosol depth 0.05-0.1) is about
# turbidity 2.5. Pushed as sky_turbidity / sky_rayleigh. AO_TURB, AO_RAY=0 (Godot's colour) for checks.
static var turbidity := float(OS.get_environment("AO_TURB")) if OS.get_environment("AO_TURB") != "" else 2.5
static var horizon_k := float(OS.get_environment("AO_HORIZON_K")) if OS.get_environment("AO_HORIZON_K") != "" else 1.0   # look/sky_dome sky_horizon_ms
static var rayleigh := Vector3(0.3, 0.405, 0.6) if OS.get_environment("AO_RAY") == "0" else Vector3(0.105, 0.246, 0.6)

## lever AO_SKY_HUE=1 (look thread 19 Dec): the sky's light enters the water with the sky's colour. Under water the sky's
## irradiance (water_ek0, a lux scalar) went in WHITE while the sun keeps its own colour (light_color = tint): the shade, lit by the
## sky alone, took only the water's cyan, where real shade under a blue sky is bluer than sunlit faces (critics 19 Dec: shade masses
## grey-green, want darker and bluer). The colour is the dome's at the zenith with unit luminance, as the ambient above water
## already uses (apply: dz), greyed by the cloud deck. (1, 1, 1) when off.
static var SKY_HUE := OS.get_environment("AO_SKY_HUE") == "1" or (AoStyle.current() == "nemo" and OS.get_environment("AO_SKY_HUE") != "0")   # style A default (blind pair gsky won 19 Dec); AO_SKY_HUE=0 = old
static var SKY_HUE_IRR := _envf("AO_SKY_HUE_IRR", 0.0)
var _dome_rgb := Vector3.ONE
var _dome_rgb_sun := Vector3.INF
func sky_hue(overcast: float) -> Vector3:
	if not SKY_HUE or _dome_sun == Vector3.INF: return Vector3.ONE
	var lum := Vector3(0.2126, 0.7152, 0.0722); var dz := dome(Vector3.UP, _dome_sun)
	# lever AO_SKY_HUE_IRR=1 (look thread 20 Dec; critics gsky: shade too cyan-saturated): the light a surface gets is the whole
	# dome's, cosine-weighted, not the zenith's radiance alone; the paler sky toward the horizon counts. Whole sky at 15:00: 0.50, 1.05, 1.94; straight up: 0.33, 1.03, 2.67
	var share := of_level("whole_sky", SKY_HUE_IRR)
	if share > 0.0:
		if _dome_rgb_sun != _dome_sun: _dome_rgb_sun = _dome_sun; _dome_rgb = ground_rgb_of_dome(_dome_sun)
		dz = (dz / maxf(dz.dot(lum), 1e-12)).lerp(_dome_rgb / maxf(_dome_rgb.dot(lum), 1e-12), share)
	var l := dz.dot(lum)
	if l <= 1e-12: return Vector3.ONE
	return (dz / l).lerp(Vector3.ONE, maxf(overcast, of_level("shade_white", _envf("AO_SHADE_WHITE", 0.0))))
static func dome(v: Vector3, s: Vector3) -> Vector3:
	## mirror of sky.gdshader dome(): Godot's PhysicalSkyMaterial shape at its defaults (turbidity: sky_turbidity)
	var za := clampf(s.y, -1.0, 1.0)
	var sun_energy := maxf(0.0, 1.0 - exp(-((PI * 0.5) - acos(za))))
	var sun_fade := 1.0 - clampf(1.0 - exp(s.y), 0.0, 1.0)
	var rb := (2.0 - (1.0 - sun_fade)) * rayleigh * 0.0001
	var mb := turbidity * 0.005 * Vector3(0.69, 0.729, 0.812) * 0.000434
	var zenith := acos(maxf(0.0, v.y))
	var om := 1.0 / (cos(zenith) + 0.15 * pow(93.885 - rad_to_deg(zenith), -1.253))
	var ct := v.dot(s)
	var rp := (3.0 / (16.0 * PI)) * (1.0 + pow(ct * 0.5 + 0.5, 2.0))
	var g := 0.8
	var mp := (1.0 / (4.0 * PI)) * ((1.0 - g * g) / pow(1.0 - 2.0 * g * ct + g * g, 1.5))
	var out := Vector3.ZERO
	for i in 3:
		var ext := exp(-(rb[i] * 8.4e3 * om + mb[i] * 1.25e3 * om))
		var ratio: float = (rb[i] * rp + mb[i] * mp) / (rb[i] + mb[i])
		var lin := pow(sun_energy * ratio * (1.0 - ext), 1.5)
		lin *= lerpf(1.0, pow(sun_energy * ratio * ext, 0.5), clampf(pow(1.0 - za, 5.0), 0.0, 1.0))
		out[i] = lin
	# sky_horizon_ms (look/sky_dome.gdshaderinc): the horizon pulled to pale blue at its luminance, lifted x2.5 (HZ_LIFT)
	var Y := 0.2126 * out.x + 0.7152 * out.y + 0.0722 * out.z
	var w := clampf(horizon_k * exp(-maxf(v.y, 0.0) / 0.12), 0.0, 1.0)
	return out.lerp(Y * Vector3(0.785, 1.038, 1.269) * 2.5, w)

## the colour of the dome's light that enters a level sea (cosine- and Fresnel-weighted over the whole sky, unscaled; rgb): the horizon's paler light
## counts, so it is less saturated than the zenith's (sky_hue, lever AO_SKY_HUE_IRR)
static func ground_rgb_of_dome(s: Vector3) -> Vector3:
	var tot := Vector3.ZERO
	var nt := 24; var np := 48
	for i in nt:
		var th := (i + 0.5) / nt * PI * 0.5
		for j in np:
			var ph := (j + 0.5) / np * TAU
			tot += dome(Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph)), s) * cos(th) * sin(th) * _fresnel_t(th)
	return tot
## the share of light from zenith angle th (air) that passes a flat sea surface into the water (unpolarised Fresnel, n 1.333)
static func _fresnel_t(th: float) -> float:
	var ci := cos(th); var st := sin(th) / WaterOptics.N_WATER; var ct := sqrt(maxf(1.0 - st * st, 0.0))
	var n := WaterOptics.N_WATER
	var rs := (ci - n * ct) / (ci + n * ct); var rp := (ct - n * ci) / (ct + n * ci)
	return 1.0 - 0.5 * (rs * rs + rp * rp)
static func ground_lux_of_dome(s: Vector3) -> float:
	## luminance-weighted horizontal illuminance of the unscaled dome (midpoint rule, 24 x 48)
	var tot := 0.0
	var nt := 24; var np := 48
	for i in nt:
		var th := (i + 0.5) / nt * PI * 0.5          # from zenith
		for j in np:
			var ph := (j + 0.5) / np * TAU
			var v := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			var L := dome(v, s)
			var Y := 0.2126 * L.x + 0.7152 * L.y + 0.0722 * L.z
			tot += Y * cos(th) * sin(th) * (PI * 0.5 / nt) * (TAU / np)
	return tot

## The stars, the Milky Way and the moons' faces of a mood (adapters/godot/star_field.gd). With no mood asked for the sky's program draws the old ones.
var star_field: StarField; var stars_below: StarField      # (seen through the waves from under water)
const PHOTO_SKY := 0.5      # (agx_effect.gd)
static func sky_turn(days: float) -> float: return -deg_to_rad(fmod(rad_to_deg(TAU * (days - 0.5)), 360.0))
func _push_stars(st: Dictionary) -> void:
	var on := not sky_mood.is_empty(); sky_mat.set_shader_parameter("stars_apart", 1.0 if on else 0.0)
	if not on:
		sky_mat.set_shader_parameter("moon_in_air", 0.0)
		if star_field: star_field.queue_free(); star_field = null; stars_below.queue_free(); stars_below = null
		return
	if star_field == null: star_field = StarField.new(); add_child(star_field); stars_below = StarField.new(true); add_child(stars_below); sky_mat.set_shader_parameter("milky_map", StarField.milky_texture())
	var way := StarField.asked(sky_mood); star_field.visible = not _under0 and float(st.total) < 50.0; stars_below.visible = _under0 and float(st.total) < 50.0; sky_mat.set_shader_parameter("milky_k", float(way.milky) * (1.0 - float(st.overcast)))
	var wn := clampf((1.477 - log(maxf(0.18 / maxf(exposure, 1e-12), 1e-9)) / log(10.0)) / 3.0, 0.0, 1.0) if night_graded() else 0.0; var up := pow(2.0, agx_fx.night_sky * wn); var dark := smoothstep(50.0, 2.0, float(st.total))
	# the moons: bright as pearls with a calm face, each in its own colour (Gary, 29 Dec: "Moons."), lifted for what the night's finish takes
	var m := StarField.FACE.merged(sky_mood.get("moons", {}), true); var old := SkyClock.MOON_LOOK
	var face := {"moon_cap": lerpf(old.moon_cap, float(m.cap) * up, dark), "moon_sat": lerpf(old.moon_sat, m.sat, dark), "moon_blue": lerpf(old.moon_blue, 1.0, dark), "moon_craters": lerpf(MOON_FACE, m.craters, dark), "maria": lerpf(old.maria, m.maria, dark), "moon_halo": lerpf(0.08 * MOON_FACE, m.halo, dark), "moon_halo_w": lerpf(1.6, m.wide, dark), "planetshine": lerpf(old.planetshine, m.shine, dark), "moon_in_air": lerpf(0.0, m.melt, dark), "moon_a_night": Vector3(m.A[0], m.A[1], m.A[2]), "moon_b_night": Vector3(m.B[0], m.B[1], m.B[2])}
	for k in face: sky_mat.set_shader_parameter(k, face[k])
	var rim := func(n: String, i: int) -> Vector4: var d := to_godot(st[n].dir); return Vector4(d.x, d.y, d.z, deg_to_rad(SkyClock.MOONS[i].drawn_deg * MOON_DRAWN_K * 0.5))
	for f: StarField in [star_field, stars_below]: f.mat.set_shader_parameter("melt", face.moon_in_air); f.push(way, st.sky, up * dark, rim.call("A", 0), rim.call("B", 1), float(st.total))
	stars_below.mat.set_shader_parameter("held", pow(2.0, 1.8 * clampf(0.7 - _under("ev", 0.7), 0.0, 1.8)))      # (0.7: the night sea they were set in; half as much again, the film swallows more of a faint light)

func _push_sky(st: Dictionary) -> void:
	var mat := sky_mat; agx_fx.photo_sky = float(StarField.asked(sky_mood).photo) if not sky_mood.is_empty() else PHOTO_SKY
	var s: Vector3 = to_godot(st.sun.dir)
	mat.set_shader_parameter("sun_dir", s)
	mat.set_shader_parameter("sun_toa", st.sun.toa)
	mat.set_shader_parameter("sun_size", SkyClock.SUN_SIZE_NOW * SUN_DRAWN_K); mat.set_shader_parameter("sun_in_air", float(sky_mood.get("sun_in_air", 0.0)))
	mat.set_shader_parameter("corona", SkyClock.CORONA)
	mat.set_shader_parameter("moon_a_dir", to_godot(st.A.dir))
	mat.set_shader_parameter("moon_b_dir", to_godot(st.B.dir))
	mat.set_shader_parameter("moon_craters", MOON_FACE)
	mat.set_shader_parameter("moon_halo", 0.08 * MOON_FACE)
	mat.set_shader_parameter("moon_a_deg", SkyClock.MOONS[0].drawn_deg * MOON_DRAWN_K)
	mat.set_shader_parameter("moon_b_deg", SkyClock.MOONS[1].drawn_deg * MOON_DRAWN_K)
	mat.set_shader_parameter("moon_a_albedo", SkyClock.MOON_LOOK.albedo_A)
	mat.set_shader_parameter("moon_b_albedo", SkyClock.MOON_LOOK.albedo_B)
	mat.set_shader_parameter("moon_a_kelvin", SkyClock.MOONS[0].kelvin)
	mat.set_shader_parameter("moon_b_kelvin", SkyClock.MOONS[1].kelvin)
	for n in ["A", "B"]:   # MI_MoonA/B MoonTint: MOON_TINTS mixed by moon_tint_mix around luminance 1 (v83)
		var mt: Color = SkyClock.MOON_TINTS[n]; var tmix: float = SkyClock.MOON_LOOK.moon_tint_mix
		var ty := 0.2126 * mt.r + 0.7152 * mt.g + 0.0722 * mt.b
		mat.set_shader_parameter("moon_%s_night" % n.to_lower(), Vector3(1.0 + tmix * (mt.r / ty - 1.0),
			1.0 + tmix * (mt.g / ty - 1.0), 1.0 + tmix * (mt.b / ty - 1.0)))
	mat.set_shader_parameter("moon_cap", SkyClock.MOON_LOOK.moon_cap)
	mat.set_shader_parameter("moon_blue", SkyClock.MOON_LOOK.moon_blue)
	mat.set_shader_parameter("moon_sat", SkyClock.MOON_LOOK.moon_sat)
	mat.set_shader_parameter("maria", SkyClock.MOON_LOOK.maria)
	mat.set_shader_parameter("planetshine", SkyClock.MOON_LOOK.planetshine)
	mat.set_shader_parameter("moon_edge", SkyClock.MOON_LOOK.moon_edge)
	# Godot's dome shape is black once the sun is down, while Unreal's SkyAtmosphere kept the twilight glow: until that
	# is ported, the shape uses the sun held at 1 deg up (glow on the sun's side, blue overhead), scaled to the clock's
	# twilight sky_lux (TWILIGHT table), so the brightness stays the clock's.
	var lift := sin(deg_to_rad(1.0))
	var ds := s
	if s.y < lift:
		var hz := Vector3(s.x, 0.0, s.z).normalized() if Vector2(s.x, s.z).length() > 1e-6 else Vector3.FORWARD
		ds = (hz * cos(deg_to_rad(1.0)) + Vector3.UP * lift).normalized()
	mat.set_shader_parameter("dome_sun", ds)
	if not ds.is_equal_approx(_dome_sun):     # the dome integral only changes with the sun
		_dome_sun = ds; _dome_g = ground_lux_of_dome(ds)
	mat.set_shader_parameter("sky_norm", (st.skylux - SkyClock.NIGHT_SKY_LUX) / _dome_g if _dome_g > 1e-12 else 0.0)
	mat.set_shader_parameter("sea_nits", SkyClock.OCEAN_ALBEDO * st.total / PI)
	mat.set_shader_parameter("sea_deep_nits", _sea_deep_rrs() * st.total / 0.98)   # look/sky: the far sea past the far plane
	# night sky (look/sky_stars.gdshaderinc, Unreal M_Stars): what the Unreal clock wrote to MPC_Sky and the Stars actor
	if mat.get_shader_parameter("star_cat") == null:
		mat.set_shader_parameter("star_cat", StarCatalogue.texture())
	var north: Vector3 = st.frame[1]                       # the sky turns about the planet's axis once a day (z-up, as the clock)
	# Gary 27 Nov 17:44Z: the stars turn WITH the sun (Unreal turned the actor by +2 pi (days - 0.5), against the sun,
	# though its comment said "with the sun"); the midnight sky is the same either way, only the motion's sense changes
	var turn: float = sky_turn(st.days)
	mat.set_shader_parameter("star_spin", Vector4(north.x, north.y, north.z, turn))
	var glow: float = st.eclipse.glow
	mat.set_shader_parameter("stars_on", 1.0 if (float(st.total) < 50.0 or glow > 0.0) else 0.0)   # STARS_BELOW_LUX
	var ra: float = SkyClock.MOONS[0].drawn_deg * MOON_DRAWN_K; var rb: float = SkyClock.MOONS[1].drawn_deg * MOON_DRAWN_K
	mat.set_shader_parameter("moon_a_r", deg_to_rad(ra * 0.5) if float(st.A.elev) > -(ra * 0.5 + 0.5) else 0.0)   # MoonAView.w
	mat.set_shader_parameter("moon_b_r", deg_to_rad(rb * 0.5) if float(st.B.elev) > -(rb * 0.5 + 0.5) else 0.0)
	mat.set_shader_parameter("star_expo", exposure)        # Unreal's EyeAdaptation: exposed units per nit
	mat.set_shader_parameter("site_lux", float(st.total))
	mat.set_shader_parameter("eclipse_glow", glow)
	var key_k: float = st[key].kelvin if key != "" else SkyClock.STAR.kelvin
	mat.set_shader_parameter("key_kelvin", key_k)
	# the stars are aimed through AgX's night darkening (NightSky, NightDeep); without that AgX they keep their own light
	mat.set_shader_parameter("night_sky", agx_fx.night_sky if night_graded() else 0.0)
	var wn := clampf((1.477 - log(maxf(0.18 / maxf(exposure, 1e-12), 1e-9)) / log(10.0)) / 3.0, 0.0, 1.0) if night_graded() and not sky_mood.is_empty() else 0.0      # (agx_post's own night, by the eye's opening)
	RenderingServer.global_shader_parameter_set("sea_melt_lift", Vector2(pow(2.0, agx_fx.night_sky * wn), 0.0))
	mat.set_shader_parameter("deep_comp", agx_fx.night_deep if night_graded() else 0.0)
	_push_stars(st)
