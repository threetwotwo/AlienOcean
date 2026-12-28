## M39 The way Atlas's scan goes over an animal 0.1.0 (28 Dec 2026, with the garden thread): his head (atlas_find.gd) and his light (adapters/godot/atlas_light.gd) both read it, so they can't part.
## Gary, 28 Dec 15:34Z: "instead of one continuous horizontal motion, perhaps also add a bit more life into how the fish is scanned?"
## path(u), u = 0 .. 1 in time -> (along: 0 nose .. 1 tail, up: -1 belly .. 1 back, tilt of the line in rad)
## A quick first look along all of it; then tilted, slowly up from belly to back; then back from its tail to its face, where it rests a moment at the eye.
extends RefCounted
const KEYS := [[0.00, 0.00, 0.0, 0.0], [0.19, 1.00, 0.0, 0.0], [0.31, 0.74, -1.0, 0.55], [0.57, 0.44, 1.0, 0.95], [0.67, 0.90, 0.30, 0.15], [0.88, 0.14, 0.15, -0.20], [1.00, 0.14, 0.15, 0.0]]

static func path(u: float) -> Vector3:
	var x := clampf(u, 0.0, 1.0); var i := 0
	while i < KEYS.size() - 2 and x > KEYS[i + 1][0]: i += 1
	var a: Array = KEYS[i]; var b: Array = KEYS[i + 1]; var k := smoothstep(0.0, 1.0, (x - float(a[0])) / (float(b[0]) - float(a[0])))
	return Vector3(a[1], a[2], a[3]).lerp(Vector3(b[1], b[2], b[3]), k)
