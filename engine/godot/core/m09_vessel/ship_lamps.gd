## M09 the small ship's two lamps as lamps 0.1.0 (thread "Design and build the ships", 28 Dec 2026; Gary: "Can the flashlight be better? Maybe slightly warmer? Any more ideas? Optics stuff"). Engine-free; adapters/godot/vessel_rig.gd lights
## the sea by what stands here, look/ship_lamp.gdshader shows it on the glass, look/ship_beam.gdshader in the water.
## Before: one even white disc of light a lamp, on and off like a switch. Now what a real one does:
##   heat     a wire that glows: it starts orange and comes to full, it goes out through orange (0 cold .. 1 full); how much light and which colour both follow from it
##   focus    the lens slides in its housing: what the light meets far away gets a long narrow core, what lies close a wide soft one (0 wide .. 1 long). The same light in a smaller disc is brighter
##   toe      the two beams meet where the light falls: each lamp turns in a little, rad
## Prior work: Thalassa v20.19 has one cone of even light from the nose; nothing to port. ship_body.gd says where they point.
## step(dt, on, ahead): on = 0 .. 1 what is asked for, ahead = m from the lamps to what they shine at (30 = nothing there)
extends RefCounted
const WARMS := 0.55; const COOLS := 0.80      # s from cold to full, and back
const FULL_K := 3250.0; const COLD_K := 1500.0      # kelvin: a halogen lamp; a wire that only just glows
const RIM_K := 2500.0      # what falls round the core comes from the rim of the lens and is warmer: thick glass parts the colours
const NEAR := 3.5; const FAR := 20.0; const SLIDES := 0.30      # m: from here on wide, from there on long; s for half the way
const WIDE := 25.0; const LONG := 11.0      # degrees from the core's middle to its edge
const SPILL := 40.0      # the same for the soft light round it
const APART := 1.8; const TOE := 0.20      # m from the ship's middle to a lamp; rad a lamp turns in at most
var heat := 0.0; var focus := 0.4; var toe := 0.0; var fault := ""

func step(dt: float, on: float, ahead: float) -> void:
	heat = move_toward(heat, on, dt / (WARMS if on > heat else COOLS)); if fault == "switch": heat = on
	var goal := smoothstep(0.0, 1.0, clampf((ahead - NEAR) / (FAR - NEAR), 0.0, 1.0)); if fault == "stuck lens": goal = 0.4
	focus += (goal - focus) * (1.0 - exp(-0.6931 * dt / SLIDES)); var t := minf(atan(APART / maxf(ahead, 1.0)), TOE) if fault != "wall eyed" else 0.0
	toe += (t - toe) * (1.0 - exp(-0.6931 * dt / SLIDES))

## 0 .. 1: the light it gives. A wire at half its heat gives a tenth of the light
func light() -> float: return pow(heat, 3.0)
func core_deg() -> float: return lerpf(WIDE, LONG, focus)
## how bright the core's middle is against a wide one. In truth it is the square of the angles' ratio (5 times); so much would burn pale sand, and an eye that gets used to it sees less than that
func core_k() -> float: return lerpf(1.0, 2.4, focus)
func core_colour() -> Color: return kelvin(lerpf(COLD_K, FULL_K, heat))
func rim_colour() -> Color: return kelvin(lerpf(COLD_K, RIM_K, heat))

## the colour of a glowing body, brightest part = 1 (Tanner Helland's fit to the black body's colours, good from 1,000 to 6,600 K)
static func kelvin(k: float) -> Color:
	var t := k / 100.0; var g := (99.4708 * log(t) - 161.1196) / 255.0; var b := 0.0 if t <= 19.0 else (138.5177 * log(t - 10.0) - 305.0448) / 255.0
	return Color(1.0, clampf(g, 0.0, 1.0), clampf(b, 0.0, 1.0))
