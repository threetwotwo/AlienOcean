## Roof air in a real cave 0.1.0 (27 Dec 2026, bubble thread): she hangs still in the First Cave and breathes; what her air does under its roof (adapters/godot/roof_air.gd), through the player's own camera.
##   UP=6              from this second on she looks up at the roof over her (99: never)
##   LOOK=pool         a second camera close under the fullest pool instead of the player's
##   AT="27.9 -18.9 -17.5"   where she hangs, level coordinates
## Run: GALLIVM_PERF=no_aos_sampling AO_GIRL_BODY=girl xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 -s res://tools/roof_cave_film.gd -- --who calm --near --film DIR --every 1 --size 960 540 --cut 20 26
## Headless, without --film: only the numbers.
extends "res://tests/test_cave_noon.gd"

static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d
var _told := 0.0; var up_ := float(_env("UP", "6")); var pool_ := _env("LOOK", "") == "pool"
func _jump(_gap: float) -> void: pass      # her breath is what is filmed: every second is played
var hop := int(_env("HOP", "0")); var stop := 0      # HOP=1: AT is a list (;) and she stands one second at each, to choose a place
func _here() -> Vector3: var l := _env("AT", "27.9 -18.9 -17.5").split(";"); var a := l[mini(stop, l.size() - 1)].split_floats(" "); return w(a[0], a[1], a[2])
func _bub(): return g.get("bubbles")

var placed := false
func _pad(t: float):
	if m.kit != null and g.ready_done and not done:
		if hop > 0 and g.clock.t >= stop + 1.0: stop += 1; placed = false
		if not placed: placed = true; var b = g.girl.body; b.global_position += _here() - g.girl.centre(); b.velocity = Vector3.ZERO; b.motor.swimmer.vel = Vector3.ZERO
		var inp = Packet.new(); step_t += 1.0 / 60.0
		var c: Vector3 = g.girl.centre(); _aim(inp, c + (w(26.0, -20.5, -17.5) - w(27.9, -18.9, -17.5)).normalized() * 2.0 + Vector3.UP * (float(_env("LIFT", "2.6")) if g.clock.t > up_ else 0.3), 0.8)
		if g.clock.t > _told: _told = g.clock.t + 3.0; _tell()
		return inp
	return super._pad(t)

func _tell() -> void:
	var c: Vector3 = g.girl.centre(); var h: Dictionary = g.services.world.ray(c, c + Vector3.UP * 30.0); var b = _bub()
	printerr("ROOF %.1f s: rock %s over her; births %s; pools %s" % [g.clock.t, "%.2f m" % c.distance_to(h.position) if not h.is_empty() else "none", b.births, b.roof.pools.map(func(q): return "%s deep %.3f area %.2f lip %d" % [(q.top - c).snappedf(0.01), q.deep, q.area, q.lip])])

func _process(d: float) -> bool:
	var r: bool = super._process(d)
	if pool_ and g != null and g.ready_done and m.kit != null:
		var best = null
		for q in _bub().roof.pools: if best == null or q.area * q.deep > best.area * best.deep: best = q
		if best != null: var o: Vector3 = best.top + (g.girl.centre() - best.top).normalized() * 1.3; g.cam.look_at_from_position(o + Vector3(0.6, 0, 0.3), best.top, Vector3.UP); g.world_root.set_fov(60.0); g.cam.fov = 60.0
	return r
