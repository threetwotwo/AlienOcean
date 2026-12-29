## M09 the small ship's two lamps as lamps 0.1.0 (thread "Design and build the ships", 28 Dec 2026; Gary: "Can the flashlight be better? Maybe slightly warmer? Any more ideas? Optics stuff"). Engine-free; adapters/godot/vessel_rig.gd lights
## the sea by what stands here, look/ship_lamp.gdshader shows it on the glass, look/ship_beam.gdshader in the water.
## Before: one even white disc of light a lamp, on and off like a switch. Now what a real one does:
##   heat     a wire that glows: it starts orange and comes to full, it goes out through orange (0 cold .. 1 full); how much light and which colour both follow from it
##   focus    the lens slides in its housing: what the light meets far away gets a narrower core, what lies close a wide soft one (0 wide .. 1 long). The same light in a smaller disc is brighter
##   toe      the two beams meet where the light falls: each lamp turns in a little, rad
## THEIR JOB (Gary, 28 Dec, on a third light that lit everything: "now this is too bright, too artificial. flashlights need a job"): water takes the red out of daylight, so a reef at dusk is all blue. The sea's own light shows her the
## way; the lamps give what is close its real colours back, wide and soft, and end where the water ends them. Where the sea has no light left to give, under rock and in the deep, they find the way: far, a little narrower, and as strong as the water asks (carry).
## Prior work: Thalassa v20.19 has one cone of even light from the nose; nothing to port. ship_body.gd says where they point.
## step(dt, on, ahead, blind): on = 0 .. 1 what is asked for, ahead = m from the lamps to what they shine at (30 = nothing there), blind = 0 the sea shows the way .. 1 only the lamps do
extends RefCounted
const WARMS := 0.55; const COOLS := 0.80      # s from cold to full, and back
const FULL_K := 3500.0; const COLD_K := 1500.0      # kelvin: a halogen lamp; a wire that only just glows
const RIM_K := 2900.0      # what falls round the core comes from the rim of the lens and is warmer
const NEAR := 3.5; const FAR := 20.0; const SLIDES := 0.30      # m: from here on wide, from there on long; s for half the way
const WIDE := 27.0; const LONG := 20.0      # degrees from the core's middle to its edge. (LONG was 13 for a day: from where she sees, so narrow a beam lies hidden behind her own ship, and the sea fans on both sides of the way stayed black)
const SPILL := 2.8      # how much wider all its light goes than its core (as a tangent), wide or long
const APART := 1.8; const TOE := 0.20      # m from the ship's middle to a lamp; rad a lamp turns in at most
var heat := 0.0; var focus := 0.4; var toe := 0.0; var fault := ""
## where only they show the way they also carry: turned up by what the water takes on the way there and back, so that a wall 18 m off stands as bright as one at 6, and turned down again as something comes near (a diver's lamp has the same ring).
## Seen in the First Cave at dusk, 29 Dec 2026: with one strength for all, a wall 14 m ahead got a hundredth of white from them, and she sat in a lit ship in a black cave
const CARRY_FROM := 6.0; const CARRY := 0.10; const CARRY_MOST := 7.0      # m; per m (three quarters of what the water takes, both ways together: with all of it pale rock 18 m off stood at 80 % of white, and that no longer looks like a lamp); times
var carry := 1.0; var alone := 0.0      # how far they are turned up now; 0 the sea shows the way .. 1 only they do

func step(dt: float, on: float, ahead: float, blind := 1.0) -> void:
	heat = move_toward(heat, on, dt / (WARMS if on > heat else COOLS)); if fault == "switch": heat = on
	var goal := smoothstep(0.0, 1.0, clampf((ahead - NEAR) / (FAR - NEAR), 0.0, 1.0)) * clampf(blind, 0.0, 1.0); if fault == "stuck lens": goal = 0.4
	alone += (clampf(blind, 0.0, 1.0) - alone) * (1.0 - exp(-0.6931 * dt / SLIDES)); var up := lerpf(1.0, clampf(exp(CARRY * (ahead - CARRY_FROM)), 1.0, CARRY_MOST), alone) if fault != "one strength" else 1.0
	carry += (up - carry) * (1.0 - exp(-0.6931 * dt / (SLIDES if up > carry or fault == "slow hand" else 0.03)))      # up as the lens slides, down at once: a rock that comes into a full beam must not flash white
	focus += (goal - focus) * (1.0 - exp(-0.6931 * dt / SLIDES)); var t := minf(atan(APART / maxf(ahead, 1.0)), TOE) if fault != "wall eyed" else 0.0
	toe += (t - toe) * (1.0 - exp(-0.6931 * dt / SLIDES))

## 0 .. 1: the light it gives. A wire at half its heat gives a tenth of the light
func light() -> float: return pow(heat, 3.0)
func core_deg() -> float: return lerpf(WIDE, LONG, focus)
## how bright the core's middle is against a wide one. In truth it is the square of the angles' ratio (2 times); an eye that gets used to it sees less than that
func core_k() -> float: return lerpf(1.0, 1.6, focus) * carry
## where all its light ends, degrees from the middle: what it throws is one picture (disc), and the lens makes it larger or smaller
func all_deg() -> float: return rad_to_deg(atan(SPILL * tan(deg_to_rad(core_deg()))))
## the picture a lamp throws, linear light, red green blue; r = how far from its middle, 1 = where it ends. A core, soft at its edge, in a wide soft round. Two things of a real lens: the round is warmer than the core, and thick glass bends
## blue more than red, so the core ends a little earlier in blue than in red: a warm seam. It comes to nothing smoothly: a light that ends at a slope draws a hard line on pale sand, however weak it is there
static func disc(r: float) -> Vector3:
	var o := Vector3.ZERO; var warm := kelvin(RIM_K).srgb_to_linear(); var full := kelvin(FULL_K).srgb_to_linear()
	for i in 3: var q: float = r * SPILL / [1.05, 1.0, 0.94][i]; o[i] = (0.72 * exp(-pow(q / 0.90, 2.4)) + 0.28 * exp(-pow(q / 1.65, 2.0)) * warm[i] / full[i]) * (1.0 - smoothstep(0.70, 1.0, r))
	return o
## how far it goes, m: wide, to give colours back, or long, to find the way. fall(d) = how much of it is left on something d m away that faces the lamp (Godot's own curve for a light with attenuation 0, which is what the lamps are given)
const REACH := 20.0; const REACH_LONG := 45.0
func reach() -> float: return lerpf(REACH, REACH_LONG, alone)
func fall(d: float) -> float: var q := pow(d / reach(), 4.0); return d / reach() if fault == "floodlight" else pow(maxf(1.0 - q, 0.0), 2.0)
func core_colour() -> Color: return kelvin(lerpf(COLD_K, FULL_K, heat))

## the colour of a glowing body, brightest part = 1 (Tanner Helland's fit to the black body's colours, good from 1,000 to 6,600 K)
static func kelvin(k: float) -> Color:
	var t := k / 100.0; var g := (99.4708 * log(t) - 161.1196) / 255.0; var b := 0.0 if t <= 19.0 else (138.5177 * log(t - 10.0) - 305.0448) / 255.0
	return Color(1.0, clampf(g, 0.0, 1.0), clampf(b, 0.0, 1.0))
