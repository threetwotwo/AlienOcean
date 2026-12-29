## M39 The way Atlas's scan goes over an animal 0.2.0 (28 Dec 2026, companions + garden thread): his head (atlas_find.gd) and his light (adapters/godot/atlas_light.gd) both read it, so they can't part.
## Gary, 28 Dec 15:34Z: "instead of one continuous horizontal motion, perhaps also add a bit more life into how the fish is scanned?"
## u = 0 .. 1 in time.   path(u) -> (along: 0 nose .. 1 tail, up: -1 belly .. 1 back = 0.26 of its length, tilt of his head's roll in rad)
## line(u) -> how the line of light lies, by where it goes: 0 upright and going to the tail, PI/2 lying and climbing, PI upright and going to the nose
## A quick first look along all of it; then the line lies down and climbs from belly to back; then upright again, back from its tail to its face, where it rests at the eye and ends at the nose.
extends RefCounted
const FLICK := 0.20               # the first look takes this share
const EYE := 0.17                 # where the eye of a fish lies along it
const KEYS := [[0.00, 0.00, 0.0, 0.0, 0.0], [FLICK, 1.00, 0.0, 0.0, 0.0], [0.30, 0.50, -1.0, 0.45, PI / 2], [0.54, 0.50, 1.0, 0.95, PI / 2], [0.62, 1.00, 0.0, 0.15, PI], [0.82, EYE, 0.0, -0.20, PI], [0.94, EYE, 0.0, -0.10, PI], [1.00, 0.00, 0.0, 0.0, PI]]

static func _at(u: float) -> Array:
	var x := clampf(u, 0.0, 1.0); var i := 0
	while i < KEYS.size() - 2 and x > KEYS[i + 1][0]: i += 1
	var a: Array = KEYS[i]; var b: Array = KEYS[i + 1]; return [a, b, smoothstep(0.0, 1.0, (x - float(a[0])) / (float(b[0]) - float(a[0])))]
static func path(u: float) -> Vector3: var k := _at(u); return Vector3(k[0][1], k[0][2], k[0][3]).lerp(Vector3(k[1][1], k[1][2], k[1][3]), k[2])
static func line(u: float) -> float: var k := _at(u); return lerpf(k[0][4], k[1][4], k[2])
