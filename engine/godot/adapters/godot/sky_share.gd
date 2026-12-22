## Sky share 0.1.0 (adapters/godot, 22 Dec 2026, open world map thread): how much open sky stands over the eye, measured by rays against
## what is solid, for levels with a roof of rock (caves). It dims the water's own light there (WorldRoot.roof_light). A GameRoot plug.
## Share = the part of the sky's light on level ground that is not blocked: RAYS directions spread evenly over the cosine-weighted
## half sphere, a few each tick, so it costs one ray a tick and settles in half a second.
class_name SkyShare
extends Node

const RAYS := 32
const FULL := 0.35                 # at this share the water is as bright as in the open (a wide mouth lights the water under it well)
var dark := 0.10                   # what is left where no sky is seen: light that has bounced in. GUESS, tuned by eye in grey
var share := 1.0
var _open := PackedByteArray()
var _k := 0

func _init() -> void:
	name = "SkyShare"; _open.resize(RAYS); _open.fill(1)

static func dir(k: int) -> Vector3:              # sunflower points on the disc, lifted onto the half sphere: even in cosine
	var r := sqrt((k + 0.5) / RAYS); var a := k * 2.3999632
	return Vector3(r * cos(a), sqrt(maxf(1.0 - r * r, 0.0)), r * sin(a))

func plug_tick(dt: float, services) -> void:
	var g = get_parent()
	var eye: Vector3 = g.cam.global_position
	var up: float = services.water_y(eye.x, eye.z) - eye.y
	if up <= 0.0: _open.fill(1)
	else:
		var d := dir(_k)
		_open[_k] = 1 if d.y < 0.08 or services.world.ray(eye, eye + d * minf(up / maxf(d.y, 0.08), 160.0)).is_empty() else 0
		_k = (_k * 5 + 7) % RAYS                  # every direction once in 32 ticks, neighbours far apart
	var n := 0
	for o in _open: n += o
	share = lerpf(share, float(n) / RAYS, 1.0 - exp(-3.0 * dt))
	g.world_root.roof_light = lerpf(dark, 1.0, smoothstep(0.0, FULL, share))
