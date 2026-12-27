## The calm garden's surgeonfish cross the water in front of her as she comes in (sandboxes/grey_graze/PASS.md G11): from her own camera, by the game's own input, how many read as striped fish and for how long.
## godot --headless --fixed-fps 10 --path . --script res://tests/test_graze_cross.gd -- --who calm|slow|rushed
## calm = the slow visitor of the garden's own check (2 m/s), slow = half as fast, rushed = with the thruster.
## All but two or three swim over her way before her; rushed, none does. Asked for: eight of them read as striped for 3 s. slow holds that. At 2 m/s she covers the 5 m in which a 20 cm fish is wide enough in little over 2 s, so calm holds another number: all plainly fish for 3 s, eight at once striped for 0.5 s (looked up in a film of 27 Dec: PASS.md; it gives 0.8 to 1.0).
## A film from behind her: --who slow --film DIR --cut 19 27 --size 1280 720 with --fixed-fps 30 and a renderer (tests/test_grey_garden.gd).
extends "res://tests/test_calm_garden.gd"
const WIDE := 28.0      # px on a screen 1920 wide: from here its six bars are told apart (about 4 px from bar to bar)
func _record() -> String: return _arg("--record", "res://sandboxes/calm_garden/profile.json")
const FISH := 16.0      # px: from here it is plainly a fish, side on
var seen := {}; var plain := {}; var across := {}; var side_ := {}; var was_ := Vector3.ZERO; var most := 0; var many := 0.0; var last := -1.0; var near := 1e9; var near_at := ""; var pick := []; var said := []; var graze_ = null; var high := []
func _initialize() -> void: super._initialize(); plan = [["mark", "start"]] + _way("in", {"slow": 0.3, "rushed": 2.0}.get(_arg("--who", "calm"), 0.6), 1, 4) + [["end"]]
func _g():
	if graze_ == null: graze_ = g.level.plugs.filter(func(n): return is_instance_valid(n) and n.get("graze") != null)[0]
	return graze_
func _row() -> Array:
	var r := super._row(); var G = _g().graze; var cam: Camera3D = g.cam; var t: float = g.clock.t; var d := t - last if last >= 0.0 else 0.0; last = t; var n := 0; var sum := 0.0; var gone := 0
	var size := root.get_visible_rect().size
	var way: Vector3 = g.girl.centre() - was_; was_ = g.girl.centre(); way.y = 0.0
	for f in G.fish:      # who swims over her way before her, from one side to the other
		var o: Vector3 = f.pos - was_; var s := signf(way.x * o.z - way.z * o.x)
		if f.state == 0 and f.long_way and o.dot(way) > 0.0 and side_.get(f.i, s) != s: across[f.i] = true
		side_[f.i] = s
	for f in G.fish:
		var to_eye: float = f.pos.distance_to(g.girl.eye_point())
		if to_eye < near: near = to_eye; near_at = "%.1f s, fish %d %s" % [t, f.i, G.DOING[f.state]]
		var h: Vector3 = f.face * f.len * 0.5; gone += int(f.state == 0)
		if cam.is_position_behind(f.pos): continue
		var px := cam.unproject_position(f.pos + h).distance_to(cam.unproject_position(f.pos - h)) * 1920.0 / size.x; var at := cam.unproject_position(f.pos)
		if px >= FISH and f.state == 0 and Rect2(Vector2.ZERO, size).has_point(at) and g.services.world.ray(cam.global_position, f.pos).is_empty(): plain[f.i] = plain.get(f.i, 0.0) + d
		if f.state != 0 or px < WIDE or not Rect2(Vector2.ZERO, size).has_point(at) or not g.services.world.ray(cam.global_position, f.pos).is_empty(): continue
		n += 1; sum += px; seen[f.i] = seen.get(f.i, 0.0) + d; high.append(f.pos.y - cam.global_position.y)
	most = maxi(most, n); if n >= 8: many += d
	var mid := Vector3.ZERO; var wide := 0.0; var fast := 0.0
	for f in G.fish: mid += f.pos / G.fish.size()
	for f in G.fish: wide = maxf(wide, f.pos.distance_to(mid)); fast += f.vel.length() / G.fish.size()
	if gone > 0: pick.append("%.1f: %d on the move, %d read, %.0f px, she at %.1f %.1f, they %.1f %.1f %.1f, spread %.1f, speed %.2f" % [t, gone, n, sum / maxf(n, 1), g.girl.centre().x, -g.girl.centre().z, mid.x, -mid.z, mid.y, wide, fast])
	return r
func _finish() -> void:
	if _over: return
	var G = _g().graze; super._finish(); for q in pick: print("  ", q)
	var long := seen.values().filter(func(s): return s >= 3.0).size(); var crossed: Array = G.events.filter(func(e): return String(e[2]).begins_with("cross")); var fled: int = G.events.filter(func(e): return e[2] == "fright").size(); high.sort()
	var who := _arg("--who", "calm"); var fishy: int = plain.values().filter(func(s): return s >= 3.0).size(); var ok: bool = across.is_empty() and near > 3.0 if who == "rushed" else crossed.size() == 1 and across.size() >= 12 and (long >= 8 and fled == 0 and near > 1.0 if who == "slow" else fishy >= 12 and many >= 0.5 and fled <= 2 and near > 1.5)
	print("%s G11 %s: %d of %d cross before her, %d read as striped fish for 3 s or more (each %s s), plainly fish for 3 s: %d, eight at once for %.1f s, most at once %d; set off %s, frights %d, nearest to her eye %.1f m (%s), %.1f m from her camera's height" % ["PASS" if ok else "FAIL", who, across.size(), G.fish.size(), long, seen.values().map(func(s): return snappedf(s, 0.1)), fishy, many, most, crossed, fled, near, near_at, high[high.size() / 2] if not high.is_empty() else 0.0])
