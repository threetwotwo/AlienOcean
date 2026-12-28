## The air and the stirred water behind made things with ducted propellers 0.1.0 (bubble thread, 27 Dec 2026): Atlas, the ship, whatever comes next. The same three layers as the girl's jets (Bubbles._jets):
## clear water that bends the picture behind it (JetWash), loose beads that hang and rise, single bubbles; and a cough of the air that sat in the ducts when they spin up from rest.
## What is real about it: a propeller deep under water makes no bubbles. They come from air that was caught in a duct, from hard work, and most of all near the surface, where it sucks air down. So cruising
## shows clear water and little else, a hard push shows air, and the nearer the top the more. A ship lets the air out of its tanks when it goes down.
## Anything in the group "jets" answers  jets_now() -> {who: a word for the count, jets: [[where, which way the water goes], ..], wide: m a nozzle's radius, throw: m/s at full push, vel: m/s, push: 0..1, air: 0..1 how much of it shows as air}
## and, if it has tanks,                 vents_now() -> {open: bool, at: [where, ..]}
## Bubbles ticks it once a tick. AO_CRAFT_AIR=0: off (to look at before and after).
class_name CraftAir
extends Node3D
static var ON := OS.get_environment("AO_CRAFT_AIR") != "0"
const FAR := 30.0        # m from the lens: beyond it nothing is born
const REST := 0.12       # push under which the ducts fill with air again, slowly
const NOD := 6            # ticks between two looks at one that lies still or far off
const FILL_S := 6.0      # s until they are full
const VENT_S := 1.1      # s the tanks' valves stand open
const VENT_FILL_S := 9.0 # s until there is air in the tanks again
var bub: Bubbles
var seen := {}           # instance id -> {wash, puff, one, full, tank, venting, side}

func _init(b: Bubbles) -> void: bub = b; top_level = true; name = "CraftAir"

var used_us := 0; var ticks := 0      # what it has cost so far (tests/test_craft_air.gd)
func tick(dt: float, t: float) -> void:
	if not ON or not is_inside_tree(): return
	var u := Time.get_ticks_usec(); _all(dt, t); used_us += Time.get_ticks_usec() - u; ticks += 1

func _all(dt: float, t: float) -> void:
	var cam := get_viewport().get_camera_3d()
	for n: Node in get_tree().get_nodes_in_group("jets"):
		var id := n.get_instance_id(); var was: Variant = seen.get(id)
		if was != null and was.idle and (ticks + id) % NOD != 0: was.slept += dt; continue
		var j: Dictionary = n.jets_now()
		if j.is_empty():
			if was != null: was.idle = true
			continue
		if not seen.has(id): seen[id] = {"wash": _wash(j), "puff": 0.0, "one": 0.0, "full": 1.0, "tank": 1.0, "venting": 0.0, "side": 0, "idle": false, "slept": 0.0}; n.tree_exiting.connect(_gone.bind(id), CONNECT_ONE_SHOT)
		var q: Dictionary = seen[id]; var at: Vector3 = j.jets[0][0]; var wy := bub._water_y(at); var under := at.y < wy - 0.1
		var far := cam != null and cam.global_position.distance_to(at) > FAR; var quiet: bool = j.push < REST or (q.full < 0.02 and j.air * j.push < 0.01)      # it has nothing to give, or its ducts are empty and it hardly works
		q.wash.step(j.jets, j.vel, (smoothstep(0.35, 0.65, j.push) if j.wide < 0.1 else smoothstep(0.08, 0.30, j.push)) * j.push if under and not far else 0.0, dt)      # a gentle push stirs nothing that is seen, a small duct's least of all
		q.idle = far or not under or (quiet and q.venting <= 0.0 and not q.wash._seen); var since: float = dt + q.slept; q.slept = 0.0
		if not under or far: continue
		_air(q, j, wy, dt, since, t); bub._stir(j.jets, j.vel, j.push, dt, t, 1.4 * sqrt(j.wide / 0.019))
		if n.has_method("vents_now"): _tanks(q, n.vents_now(), j.vel, dt, since, t)

## the glass ball of the nearest ship: the water parts round it, and the bubbles with it (Atlas flies before the ship, and it runs into his air)
func ball() -> Vector4:
	var cam := get_viewport().get_camera_3d(); var best := Vector4.ZERO; var least := FAR
	if not ON or cam == null: return best
	for n: Node in get_tree().get_nodes_in_group("vessels"):
		if not n.has_method("ball_now"): continue
		var b: Vector4 = n.ball_now(); var d := cam.global_position.distance_to(Vector3(b.x, b.y, b.z))
		if d < least: least = d; best = b
	return best

func _gone(id: int) -> void:
	if seen.has(id): seen[id].wash.queue_free(); seen.erase(id)

func _wash(j: Dictionary) -> JetWash:
	var w := JetWash.new(); w.wide = j.wide * 0.9; w.throw = j.throw; w.far = 22.0; add_child(w); return w

func _air(q: Dictionary, j: Dictionary, wy: float, dt: float, since: float, t: float) -> void:
	var r: RandomNumberGenerator = bub.rng; var jets: Array = j.jets; var wide: float = j.wide; var push: float = j.push; var vel: Vector3 = j.vel
	var size := sqrt(wide / 0.019)                                                     # against the girl's nozzle: a duct ten times as wide throws puffs three times as wide, not ten
	var top := lerpf(1.6, 0.7, smoothstep(0.5, 4.0, wy - (jets[0][0] as Vector3).y))      # near the surface it sucks air down
	if push < REST: q.full = minf(1.0, q.full + since / FILL_S)
	elif q.full > 0.0:      # the caught air is blown out, most of it in the first half second and the last of it thinly after
		var gone: float = q.full * (1.0 - exp(-dt * push / 0.30)); q.full -= gone; q.puff += gone * 26.0; q.one += gone * 44.0 * size
	var milky := 2.4 if wide > 0.1 else 2.15      # (kind of froth: how white it is churned)
	# surges, never an even stream
	var beat := 1.0 + minf(0.1 + wide * 1.6, 0.42) * (sin(t * 17.0 + wide * 40.0) + 0.9 * sin(t * 7.3)) * 0.9      # (a small propeller turns fast: its thread hardly beats)
	var run := 1.0 + minf(vel.length() / 7.0, 2.0)      # a trail is so much air to the metre: the faster it goes, the more to the second
	q.puff += dt * (140.0 if wide > 0.1 else 190.0) * run * float(j.air) * push * beat * minf(top, 1.2); q.one += dt * 62.0 * size * run * float(j.air) * push * beat * top
	while q.puff >= 1.0:
		q.puff -= 1.0; q.side = (q.side + 1) % jets.size(); var g := r.randf(); var way: Vector3 = jets[q.side][1]; var off := _rim(way, r) * wide * sqrt(r.randf())
		# only where it leaves the fan is the air too fine to part, a milky fizz; an arm's length on it has run together into bubbles (until 28 Dec this fizz was the whole trail and hung about for two seconds: white smoke)
		var out: Vector3 = vel * 0.45 + way * j.throw * (0.35 + 0.65 * push) * r.randf_range(0.55, 1.0) + bub._ball(0.12 * size)
		# three in five go on as mist: the finest air, too small to rise, thin and wide behind the fan for a second and a half (Gary, 28 Dec: "Find balance", between the white smoke of before and none at all)
		if r.randf() < 0.60: bub.froth(jets[q.side][0] - vel * dt * g + off, vel * 0.20 + way * j.throw * (0.35 + 0.65 * push) * r.randf_range(0.5, 1.0) + bub._ball(0.14 * size), r.randf_range(0.036, 0.086) * size, r.randf_range(1.05, 1.65) * minf(top, 1.0), r.randf_range(0.9, 2.0), t - dt * g, j.who + "_mist", 0.30, milky, r.randf_range(0.30, 0.65), 0.10)
		else: bub.froth(jets[q.side][0] - vel * dt * g + off * 0.8, out, r.randf_range(0.024, 0.050) * size, r.randf_range(0.9, 1.7) * minf(top, 1.0), r.randf_range(0.18, 0.50), t - dt * g, j.who + "_froth", 0.24, milky, r.randf_range(0.45, 0.90), 0.28)
	var cp: Dictionary = bub.find_cap(jets[0][0]) if q.one >= 1.0 else {}
	while q.one >= 1.0:
		q.one -= 1.0; q.side = (q.side + 1) % jets.size(); var g := r.randf(); var way: Vector3 = jets[q.side][1]; var off := _rim(way, r)
		var k := 3.4 if wide > 0.1 else 1.5; var mm := bub.trail_mm(k)
		bub.emit(jets[q.side][0] - vel * dt * g + off * wide * 0.9, vel * 0.2 + way * j.throw * (0.35 + 0.65 * push) * r.randf_range(0.5, 1.0) + off * 0.25 + bub._ball(0.16), mm, t - dt * g, cp.y, cp.kind, j.who + "_bubbles", bub.trail_life(mm, k) * lerpf(1.0, 0.65, (run - 1.0) * 0.5), r.randf_range(0.25, 0.70) if wide > 0.1 else r.randf_range(0.10, 0.30), Bubbles.SHINE)      # (the faster it goes, the sooner they are out of sight behind it)

static func _rim(way: Vector3, r: RandomNumberGenerator) -> Vector3:
	var a := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized(); var k := TAU * r.randf(); return a * cos(k) + way.cross(a) * sin(k)

## The valves on top of the tanks open as it starts down: the air leaves in fat gulps that climb past the hull
func _tanks(q: Dictionary, v: Dictionary, vel: Vector3, dt: float, since: float, t: float) -> void:
	if v.is_empty(): return
	if v.open and q.tank >= 1.0 and q.venting <= 0.0: q.venting = VENT_S; q.tank = 0.0; q.next = 0.0
	if q.venting <= 0.0: q.tank = minf(1.0, q.tank + (0.0 if v.open else since / VENT_FILL_S)); return
	q.venting -= dt; q.next -= dt
	while q.next <= 0.0:
		var k: float = clampf(q.venting / VENT_S, 0.0, 1.0); q.next += lerpf(0.16, 0.05, k)      # quick at first, then the last of it
		var p: Vector3 = v.at[bub.rng.randi() % v.at.size()]
		bub.gulp(p, Vector3(0, 0.9 * k + 0.2, 0) + vel * 0.5 + bub._ball(0.10), 0.6 + 0.9 * k, t - dt * bub.rng.randf(), "tank")
