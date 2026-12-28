## What Atlas and the ship leave behind (adapters/godot/craft_air.gd): headless test (bubble thread, 27 Dec 2026)
## Run: AO_GIRL_BODY=girl godot --headless --fixed-fps 60 --path . --script res://tests/test_craft_air.gd -- [always]
##   A1 cruise   the ship under way, no boost, once its ducts are empty: clear water, 3 to 110 births a second
##   A2 boost    at least twice as much air as on the cruise, under 800 births a second (the ring holds 2048, under 1500 of them in use)
##   A3 tanks    going down lets the tanks' air go once (over 60 bubbles), and not again until they had time to fill
##   A4 rest     standing still, neither of them makes a bubble after 3 s (always: his ducts always blow; must FAIL)
##   A5 place    every bubble is born within half a metre of a duct or a valve
##   A6 cost     CraftAir.tick under 0.40 ms mean (cloud CPU, debug; 0.23 when it was made, half of it the clear water)
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
var g: GameRoot; var v: VesselRig; var ok := true; var began := false; var t := 0.0; var last := {}; var sum := {}; var far := 0.0; var seen := 0; var live := 0; var fault := false
const PARTS := {"rest": [3.0, 5.0], "cruise": [8.0, 11.0], "boost": [11.8, 13.8], "dive": [17.0, 19.5], "again": [20.0, 22.0]}

func _initialize() -> void:
	fault = "always" in OS.get_cmdline_user_args(); g = GameRoot.new(); g.input_source = _inp; g.spawn_feet = Vector3(2, -4.0, 29.0); g.spawn_swim = true; g.schools = []; g.tide_on = false; root.add_child(g)

# s: 0 to 5 rest, 5 to 11 cruise, 11 to 14 boost, 17 to 18 down, 20 to 21 down again
func _inp(_t: float):
	var k = Packet.new()
	if t > 5.0 and t < 14.0: k.move = Vector2(0, 1); k.look = Vector2(0.5, 0); k.thrust = 1.0 if t > 11.0 else 0.0
	if (t > 17.0 and t < 18.0) or (t > 20.0 and t < 21.0): k.descend = true; k.descend_amount = 1.0
	return k

func _physics_process(dt: float) -> bool:
	if not g.ready_done: return false
	if not began:
		began = true; g.lagoon.find_child("StandInFloor", true, false).position.y = -30.0; g.world_root.floor_y = -30.0
		v = VesselRig.new(); v.game = g; v.start = Transform3D(Basis(), Vector3(0, -6, 0)); g.add_child(v); g.register_plug(v)
		var mate = preload("res://adapters/godot/atlas_plug.gd").new(); g.add_child(mate); g.register_plug(mate)
		var ab = preload("res://core/m09_vessel/aboard.gd").new(); ab.vessel = v; ab.seat = 0; ab._go("seated"); var a = g.girl.body.motor.act; a.aboard = ab; a.kind = "aboard"; a._go("seated"); g.girl.body.motor.swimmer.target_yaw = v.sub.yaw; g.bubbles.log_on = true
	t += dt; var b: Bubbles = g.bubbles; var part := ""
	for p in PARTS: if t > PARTS[p][0] and t < PARTS[p][1]: part = p
	for k in ["atlas_froth", "atlas_mist", "atlas_bubbles", "ship_froth", "ship_mist", "ship_bubbles", "tank"]:
		var n: int = b.births.get(k, 0) - last.get(k, 0); last[k] = b.births.get(k, 0); var w: String = part + " " + k.get_slice("_", 0)
		if part != "": sum[w] = sum.get(w, 0) + n
	var mate_ = get_nodes_in_group("jets").filter(func(n: Node) -> bool: return n != v)[0]
	for q in b.log:
		if q.source not in ["atlas_bubbles", "ship_bubbles"]: continue
		var j: Dictionary = (v if q.source == "ship_bubbles" else mate_).jets_now()
		if j.is_empty(): continue
		seen += 1; var near := INF
		for z in j.jets: near = minf(near, Geometry3D.get_closest_point_to_segment(q.p0, z[0], z[0] - j.vel * dt * 3.0).distance_to(q.p0))
		far = maxf(far, near)
	b.log.clear()
	if part == "boost": live = maxi(live, _alive(b))
	if fault: for z in v.jets_now().jets: b.froth(z[0], z[1], 0.05, 1.0, 1.0, services_t(), "ship_froth")
	return t > 24.5 and _judge()

func services_t() -> float: return g.services.clock.t
func _alive(b: Bubbles) -> int:
	var n := 0; var now := services_t()
	for i in b._rec_t0.size(): if b._rec_t0[i] <= now and b._rec_end[i] > now: n += 1
	return n

func _say(good: bool, what: String) -> void: ok = ok and good; print("PASS " if good else "FAIL ", what)

func _judge() -> bool:
	var per := func(p: String, who: String) -> float: return sum.get(p + " " + who, 0) / (PARTS[p][1] - PARTS[p][0])
	var c: float = per.call("cruise", "ship"); var h: float = per.call("boost", "ship")
	_say(c > 3.0 and c < 110.0, "A1 on the cruise mostly clear water: %.0f births a second" % c)
	_say(h > 2.0 * c and h < 800.0 and live < 1500, "A2 on the boost %.0f births a second; %d of 2048 at once" % [h, live])
	_say(sum.get("dive tank", 0) > 60 and sum.get("again tank", 0) == 0, "A3 going down empties the tanks once: %d, and %d two seconds later" % [sum.get("dive tank", 0), sum.get("again tank", 0)])
	_say(per.call("rest", "ship") + per.call("rest", "atlas") < 0.5, "A4 at rest no air: ship %.1f, Atlas %.1f a second" % [per.call("rest", "ship"), per.call("rest", "atlas")])
	_say(seen > 50 and far < 0.5, "A5 %d bubbles born at a duct, the farthest %.2f m from it" % [seen, far])
	var us: float = g.bubbles.craft.used_us / maxf(1.0, g.bubbles.craft.ticks); _say(us < 400.0, "A6 %.0f us a tick" % us)
	quit(0 if ok else 1); return true
