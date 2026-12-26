## M39 Atlas's dock 0.1.0 (companions thread, 27 Dec 2026): what its parts do, one after the other. Engine-free. Gary: "Need a proper functional docking mechanism for atlas body", "attached like a gimbal system that allows almost for 360 motion".
## Called: the light blinks, both arms swing up and out, the ring turns to his heading. He touches the rails, they sink and come back. The arms close, one just after the other, the pin locks, his wings fold.
## The pin lets go, the arms lift him clear: now the ring turns him all the way round and the hubs tilt him. Sent away: level, down on the rails, wings up, arms open, he goes, the arms fold inwards again.
## Turn is round the dock's own up (left +), tilt round his hubs (up +), radians. The model: tools/atlas_dock/dock.py, whose numbers these are; drawn by adapters/godot/atlas_dock_rig.gd.
extends RefCounted
const Drive := preload("res://core/m38_mechanism/drive.gd")
const REST := 0.055             # m: his belly on the rails, over the dish point
const HUB := Vector3(0, -0.055, 0.010)      # the hubs' middle from his own
const LIFT := 0.095
const FOLD := -1.588; const OPEN := 0.593      # of an arm: folded inwards, held open; 0 = closed on him
const DOWN := -1.047; const UP := 0.524      # his tilt: 60 degrees down, 30 up, measured on the bodies with his wings tucked (tools/atlas_dock/clear.py)
const SAG := 0.005; const RAIL := 13.0; const RAIL_DAMP := 0.38      # m the rails give under him; rad/s; share
const TEETH := 94.0 / 12.0      # turns of the driving wheel for one of the ring

var ring := Drive.new({"speed": 1.75, "accel": 3.6, "stick": 0.030, "late": 0.12, "play": 0.012, "give": 13.0, "damp": 0.30})
var tilt := Drive.new({"speed": 1.10, "accel": 3.0, "stick": 0.022, "late": 0.09, "play": 0.008, "give": 15.0, "damp": 0.32, "lo": DOWN, "hi": UP})
var lift := Drive.new({"speed": 0.110, "accel": 0.30, "late": 0.10, "play": 0.0006, "give": 17.0, "damp": 0.40, "lo": 0.0, "hi": LIFT + 0.004})
var arms: Array = [_arm(), _arm()]      # left, right
var pin := Drive.new({"speed": 9.0, "accel": 80.0, "give": 40.0, "damp": 0.6, "lo": 0.0, "hi": 1.0})
var sink := 0.0; var sink_v := 0.0      # m his weight has pushed the rails down
var held := false               # both arms are on him and the pin has locked: his wings may fold
var clear := false              # the pin has let go, he is carried by the arms alone
var lamp := 0.0                 # 0 dark .. 1; blinks while he is on his way
var knocks: Array = []          # what struck in this step: "rail", "arm", "pin", for dust, a shiver or a sound one day
var t := 0.0; var on := 0.0; var locked := 0.0

static func _arm() -> RefCounted: return Drive.new({"speed": 2.6, "accel": 9.0, "give": 19.0, "damp": 0.42, "play": 0.012, "lo": FOLD, "hi": OPEN + 0.12, "bounce": 0.3}, FOLD)

## he: "away" (nobody comes), "comes", "on" (he lies on the rails or in the arms), "goes" (he is on it and wants to leave, then flies off). wings: 0 free .. 1 tucked in. turn_to, tilt_to: where he would look.
func step(dt: float, he: String, wings: float, turn_to: float, tilt_to: float, on_it := false) -> void:
	was = pose(); t += dt; knocks.clear(); on = on + dt if he == "on" else 0.0
	var lies: bool = he == "on" or on_it; var stay := he == "on"
	# the rails
	var n := maxi(1, ceili(dt * 240.0 - 1e-6)); var h := dt / n; var under := SAG if lies and lift.x < 0.003 else 0.0
	for i in n: sink_v += ((under - sink) * RAIL * RAIL - 2.0 * RAIL_DAMP * RAIL * sink_v) * h; sink += sink_v * h
	# the arms: closed while they carry him, open when he comes or goes, else folded
	var level: bool = absf(tilt.x) < 0.02 and lift.x < 0.0015; var close := (stay and on > 0.45) or (he == "goes" and lies and (not level or wings > 0.0))
	for i in 2:
		var a: RefCounted = arms[i]; a.lo = FOLD if he == "away" or a.x < -0.01 and not lies else 0.0      # his flank stops it
		a.late = 0.02 + 0.16 * i; a.step(dt, 0.0 if close else FOLD if he == "away" else OPEN)
		if a.knock > 0.15: knocks.append("arm")
	var shut: bool = close and absf(arms[0].x) + absf(arms[1].x) < 0.03 and arms[0].still(0.01) and arms[1].still(0.01)
	# the pin, once: it shows that he is held; then it makes way
	pin.step(dt, 1.0 if shut and stay and not clear else 0.0)
	if pin.knock > 1.0: knocks.append("pin")
	locked = locked + dt if shut and pin.x > 0.97 else 0.0
	if locked > 0.10: held = true
	if held and wings >= 1.0 and locked > 0.45: clear = true
	if not stay: clear = false; if level: held = false
	lift.step(dt, LIFT if clear and pin.x < 0.06 else 0.0 if absf(tilt.x) < 0.05 else maxf(lift.m, 0.0))      # he is level before he comes down
	# the gimbal
	var free: bool = clear and lift.x > LIFT * 0.8
	tilt.step(dt, clampf(tilt_to, DOWN, UP) if free else 0.0)
	ring.step(dt, ring.m + wrapf(turn_to - ring.m, -PI, PI) if free or he == "comes" else ring.m + wrapf(-ring.m, -PI, PI) if he == "away" and arms[0].x < FOLD * 0.5 else ring.m)
	lamp = lerpf(lamp, 1.0 if held or he == "on" and shut else (0.12 + 0.88 * float(fposmod(t, 0.9) < 0.45)) if he == "comes" or he == "on" else 0.45 if he == "goes" else 0.0, 1.0 - exp(-14.0 * dt))

## what is drawn: ring, its driving wheel, tilt, lift, how far the rails are down, how long the arms are beyond their short length, left arm, right arm, pin, light
var was := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, FOLD, FOLD, 0.0, 0.0]
func pose() -> Array: return [ring.x, ring.m * TEETH, tilt.x, lift.x, rails(), reach(), arms[0].x, arms[1].x, pin.x, lamp]

func touch(speed: float) -> void: sink_v = speed; sink = 0.0; knocks.append("rail")
func may_rise() -> bool: return arms[0].x > OPEN * 0.6 and arms[1].x > OPEN * 0.6 and lift.x < 0.002
func ready() -> bool: return arms[0].x > OPEN * 0.8 and arms[1].x > OPEN * 0.8 and pin.x < 0.1
## how far the rails are down as drawn, and how long the arms are: their hubs stay in his flanks while he sinks and comes back
func rails() -> float: return maxf(sink - lift.x, 0.0)
func reach() -> float: return lift.x - sink if held or absf(arms[0].x) + absf(arms[1].x) < 0.3 else 0.0
## his middle from the dish point in the ring's own frame, FOOT = from his middle to the bottom of his belly
func middle(foot: float) -> Vector3: return Vector3(0, foot + REST - sink + lift.x, 0) + HUB - Basis(Vector3.RIGHT, tilt.x) * HUB
