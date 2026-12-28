## Air under a roof of rock (adapters/godot/roof_air.gd): headless test on roofs known by formula (bubble thread, 27 Dec 2026)
## Run: godot --headless --path . --script res://tests/test_roof_air.gd -- [walls]
##   R1 slope    5 mm bubbles on a slope of 17 degrees go 2 sqrt(g a sin) = 0.24 m/s, within 10 %
##   R2 close    on their way they stay at the rock: never in it, never more than 3 cm under it
##   R3 dome     air let go off to one side gathers in one pool at the dome's top, within 6 cm, and none of it gets out
##   R4 lip      a hollow with a lip 5 cm down fills to the lip and no deeper; what comes after goes over it and up past the rock
##   R5 edge     at the open end of a slope the air goes on toward the surface
##   R6 seep     a pool left alone sinks back into the rock within ten minutes, and nothing is left of it
##   R7 cost     RoofAir.step under 0.25 ms mean with a breath's air going up all the time (cloud CPU, debug)
##   R8 drawn    the sheet stands at the pool's level and is as wide as the pool (three pools at once: each must be drawn)
##   walls: the world tells of a wall on every side, so no lip is ever found: R4 must FAIL
extends SceneTree
const Lab := preload("res://tools/bubble_lab.gd")
var ok := true; var fault := false

## rock everywhere above y = h(x, z), as far as it reaches; the world's own ray, walked
class Roof:
	var h: Callable; var walls := false
	func _slope(p: Vector3, d: Vector3) -> float:      # from the side that is rock
		var u: float = h.call(p.x + d.x, p.z + d.z); var o: float = h.call(p.x, p.z); return (u - o if u < 50.0 else o - float(h.call(p.x - d.x, p.z - d.z))) / 0.01
	func ray(a: Vector3, b: Vector3) -> Dictionary:
		var l := a.distance_to(b); var n := maxi(int(l / 0.01), 1); var p := a
		for i in n + 1:
			p = a.lerp(b, float(i) / n); var y: float = h.call(p.x, p.z)
			if p.y >= y and p.y < y + 3.0:
				if i == 0: return {}
				var g := Vector3(_slope(p, Vector3(0.01, 0, 0)), 0, _slope(p, Vector3(0, 0, 0.01))); if absf(b.x - a.x) + absf(b.z - a.z) < 1e-4: p.y = y
				return {"position": p, "normal": (g - Vector3.UP).normalized()}
		if walls and absf(a.y - b.y) < 1e-4: return {"position": a.lerp(b, 0.3), "normal": (a - b).normalized()}
		return {}

var bub: Bubbles; var sv; var us := 0.0; var n_us := 0; var off := 0.0; var into := 0.0
func _start(h: Callable) -> void:
	if bub != null: bub.free()
	sv = Lab.Services.new(); sv.water = sv; sv.world = Roof.new(); sv.world.h = h; sv.world.walls = fault; bub = Bubbles.new(); root.add_child(bub); bub.services = sv; bub.rng.seed = 7
func _run(s: float, feed: Callable) -> void:
	for i in int(s * 60.0):
		sv.clock.t += 1.0 / 60.0; feed.call(sv.clock.t, i); var u := Time.get_ticks_usec(); bub.roof.step(1.0 / 60.0, sv.clock.t); us += Time.get_ticks_usec() - u; n_us += 1
		if i % 6 != 0: continue
		for d in bub.roof.due:      # each one on its way along the rock
			if d[3] != null: continue
			var xf: Transform3D = bub._xf[d[1]]; var p: Vector3 = xf.origin + xf.basis.x * (sv.clock.t - bub._rec_t0[d[1]]); var gap: float = float(sv.world.h.call(p.x, p.z)) - p.y; if gap > 2.0: continue
			off = maxf(off, gap); into = minf(into, gap)
func _say(k: String, good: bool, what: String) -> void: ok = ok and good; print("%s %s %s" % ["PASS" if good else "FAIL", k, what])

func _initialize() -> void: fault = "walls" in OS.get_cmdline_user_args()
func _process(_d: float) -> bool:
	var tan_ := tan(deg_to_rad(17.0)); var none := func(_t: float, _i: int) -> void: pass
	_start(func(x: float, _z: float) -> float: return -5.0 + x * tan_ if x < 4.0 else 100.0)
	var v := []; var one := func(t: float, i: int) -> void:
		if i % 60 == 0 and i < 300: bub.emit(Vector3(0, -6.0, 0), Vector3.ZERO, 5.0, t, NAN, -1, "t")
		for d in bub.roof.due: if d[3] == null and not d[8]: v.append((bub._xf[d[1]] as Transform3D).basis.x.length() / sqrt(d[6] / 0.005))
	_run(30.0, one); var mean: float = v.reduce(func(a, b): return a + b, 0.0) / maxi(v.size(), 1); var want := 2.0 * sqrt(9.81 * 0.005 * sin(deg_to_rad(17.0)))
	_say("R1", absf(mean / want - 1.0) < 0.1 and v.size() > 100, "slope: %.3f m/s, by the formula %.3f" % [mean, want]); _say("R5", bub.births.get("roof_edge", 0) == 5 and bub.roof.pools.is_empty(), "edge: %d of 5 went on up" % bub.births.get("roof_edge", 0))
	_start(func(x: float, z: float) -> float: var r := sqrt(x * x + z * z); return -5.0 - 0.18 * r * r if r < 6.0 else 100.0)
	var side := func(t: float, i: int) -> void: if i % 8 == 0 and i < 1800: bub.emit(Vector3(1.0, -6.5, 0.4) + bub._ball(0.1), Vector3.ZERO, 6.0, t, NAN, -1, "t")
	for x in [2.5, -2.5]: bub.roof._gather(Vector3(x, float(sv.world.h.call(x, 0.0)), 0.0), 0.008, sv.clock.t)
	_run(45.0, side); var P := bub.roof.pools; var top: float = Vector2(P[0].top.x, P[0].top.z).length() if P.size() > 0 else 9.0
	if P.is_empty(): _say("R3", false, "dome: no pool"); quit(1); return true
	_say("R3", P.size() == 1 and top < 0.06 and bub.births.get("roof_edge", 0) + bub.births.get("roof_spill", 0) == 0, "dome: %d pool, %.3f m from the top, %.3f deep, %d got out" % [P.size(), top, P[0].deep if P.size() > 0 else 0.0, bub.births.get("roof_edge", 0)])
	var node: MeshInstance3D = P[0].node; var wide: float = node.mesh.get_aabb().size.x if node.mesh != null else 0.0
	_say("R8", node.visible and absf(node.global_position.y - (P[0].top.y - P[0].deep)) < 0.005 and wide * wide * 0.5 < P[0].area * 1.5 and wide * wide > P[0].area * 0.7, "drawn: %.2f m across for %.2f m2, at its level" % [wide, P[0].area])
	_say("R2", off < 0.03 and into > -0.004, "close: at most %.3f under the rock, %.3f in it" % [off, -into])
	_run(600.0, none); _say("R6", bub.roof.pools.is_empty() and bub.roof.get_child_count() <= 1, "seep: %d pools left" % bub.roof.pools.size())
	_start(func(x: float, z: float) -> float: var r := sqrt(x * x + z * z); return -5.0 - 0.05 * minf(r / 0.35, 1.0) if r < 0.6 else 100.0)
	var most := [0.0]; var fill := func(t: float, i: int) -> void:
		if i % 6 == 0: bub.emit(Vector3(0.05, -6.0, 0.0), Vector3.ZERO, 7.0, t, NAN, -1, "t")
		for q in bub.roof.pools: most[0] = maxf(most[0], q.deep)
	_run(60.0, fill); var out: int = bub.births.get("roof_spill", 0) + bub.births.get("roof_edge", 0)
	_say("R4", most[0] > 0.035 and most[0] < 0.058 and out > 3, "lip: %.3f deep at most, lip 0.050; %d bubbles went over" % [most[0], out])
	_say("R7", us / n_us < 250.0, "cost: %.0f us a step" % (us / n_us))
	print("ROOF AIR ", "PASS" if ok else "FAIL"); quit(0 if ok else 1); return true
