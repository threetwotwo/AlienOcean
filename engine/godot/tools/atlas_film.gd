## Atlas in the calm garden 0.1.0 (26 Dec 2026, companions thread): the girl's own swim through the game's input, Atlas beside her as the game places him (atlas_plug.gd), filmed or only measured.
## Without --film nothing is drawn: it writes what he did to OUT (json) and prints PASS or FAIL: never into her, never into coral or sand, his hands free, he keeps up.
##   CAM="0:25/0.3/3.0/0.4,9:-60/0.2/2.4/0.6"   from which second: degrees round her from straight ahead / height / metres / how far from her to him it looks (0..1); "game" = the player's own camera. CYCLE=1: each in turn, with --every 15
## Run (measured, a few minutes): AO_GIRL_BODY=girl godot --headless --path . --fixed-fps 60 --script res://tools/atlas_film.gd -- --who calm
##   TOUR=0            the slow visitor's whole visit instead of this short one
## Run (film): as tools/girl_garden_film.gd
extends "res://tools/girl_garden_film.gd"
const Atlas := preload("res://adapters/godot/atlas.gd")
const Plug := preload("res://adapters/godot/atlas_plug.gd")
var a_: Atlas = null
var log_: Array = []
var least := {"her": INF, "rock": INF, "hand": INF, "far": 0.0, "out": 0.0, "seen": 0.0}
var beside_ := 0; var seen_ := 0      # ticks he keeps her company, and of these with all of him in the player's own picture (16 to 10)
var where := {}
var cams_: Array = []
var see := Vector3.INF; var view_: Array = []; var ran := 0.0; var cut_ := false

func _initialize() -> void:
	OS.set_environment("AO_ATLAS", "1"); if tour_ != "0": tour_ = "1"
	for s in OS.get_environment("CAM").split(",", false): cams_.append([float(s.get_slice(":", 0)), s.get_slice(":", 1)])
	super._initialize()

func _calm() -> Array:
	if tour_ == "0": return super._calm()
	return [["mark", "start"], ["go", w(0.1, -4.0, -8.0), 0.8, 0.9], ["mark", "clownfish"], ["go2", 1.25, 0.4, 0.8], ["wait", func(): return step_t > 14.0, 15.0, _look_at], ["mark", "out"],
		["go", w(0.4, 3.1, -7.5), 0.8, 0.8], ["go", w(1.6, 9.0, -7.2), 1.0, 1.2], ["go", w(5, 17, -6.0), 1.0, 1.5], ["mark", "end"], ["end"]]

func _physics_process(dt: float) -> bool:
	var r := super._physics_process(dt)
	if g == null or not g.ready_done or m.kit == null or done or (tour_ == "1" and not placed): return r
	if a_ == null:
		for n in g.level.plugs: if n is Plug: a_ = n.atlas
		if a_ == null: return r
	var her := {"pos": g.girl.centre(), "vel": g.girl.velocity()}; ran += dt; head_ = lerp_angle(head_, atan2(-her.vel.x, -her.vel.z), 0.05) if Vector2(her.vel.x, her.vel.z).length() > 0.3 else head_
	if ran < 1.5: return r
	var p: Vector3 = a_.flight.pos; var b: Basis = a_.flight.basis()
	for q in [["her", p.distance_to(her.pos)], ["rock", _free(p, 0.9)], ["hand", _free(p + b * Vector3(0, -0.12, -0.40), 0.6) if a_.mind.arms > 0.5 else INF]]:
		if q[1] < least[q[0]]: least[q[0]] = q[1]; where[q[0]] = [snappedf(g.clock.t, 0.1), p, a_.mind.state]
	if a_.mind.state == 0 and g.cam != null and m.kit.holding == null and not m.kit.want_up:      # (while she films he belongs behind her)
		var q: Vector3 = g.cam.global_transform.affine_inverse() * p; var tall := tan(deg_to_rad(g.cam.fov * 0.5)); beside_ += 1
		seen_ += int(q.z < -0.3 and absf(q.x) + 0.36 < -q.z * tall * 1.6 and absf(q.y) + 0.25 < -q.z * tall); least.seen = float(seen_) / beside_
	least.far = maxf(least.far, p.distance_to(her.pos)); least.out = maxf(least.out, a_.mind.arms)
	if g.clock.tick % 6 == 0: log_.append([snappedf(g.clock.t, 0.1), a_.mind.state, a_.mind.gaze, snappedf(p.distance_to(her.pos), 0.01), snappedf(her.vel.length(), 0.01), snappedf(a_.mind.arms, 0.01), snapped(p, Vector3.ONE * 0.01), snapped(her.pos, Vector3.ONE * 0.01), a_.mind.find.get("id", ""), snappedf(_free(p, 0.9), 0.01)])
	return r

func _free(p: Vector3, r: float) -> float:
	var h: Dictionary = g.services.world.nearest_surface(p, r); return minf(h.dist if not h.is_empty() else r, p.y - g.services.world.floor_height(p.x, p.z))

func _finish() -> void:
	var ok: bool = least.her > 0.6 and least.rock > 0.355 and least.hand > 0.08 and least.far < 4.5 and least.out == 1.0
	print("ATLAS IN THE GARDEN ", "PASS " if ok else "FAIL ", JSON.stringify(least), " ", where)
	var f := FileAccess.open(OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "/tmp/atlas_garden.json", FileAccess.WRITE)
	for l in log_: f.store_line(JSON.stringify(l))
	super._finish()

func _process(d: float) -> bool:
	if a_ != null and not cams_.is_empty() and g.ready_done:
		var want := ""
		for q in cams_: if g.clock.t >= q[0]: want = q[1]
		if OS.get_environment("CYCLE") == "1": want = cams_[int((frame + 5) / every) % cams_.size()][1]; view_ = []; cut_ = true;      # to choose a camera: every half second the next one
		if want != "game" and want != "":
			var n := Array(want.split_floats("/")); var c: Vector3 = g.girl.centre(); var h: Vector3 = a_.global_position; var aim := c.lerp(h, n[3])
			if view_.is_empty(): view_ = n.duplicate(); view_.append(head_); see = aim
			for i_ in 3: view_[i_] = lerpf(view_[i_], n[i_], 1.0 - exp(-d * 1.1))
			view_[4] = lerp_angle(view_[4], head_, 1.0 - exp(-d * 2.2)); see = see.lerp(aim, 1.0 - exp(-d * 6.0))
			var a: float = view_[4] + deg_to_rad(view_[0]); var o := see + Vector3(-sin(a) * view_[2], view_[1], -cos(a) * view_[2]); var hit: Dictionary = g.services.world.ray(see, o)
			var far := see.distance_to(o); var near := see.distance_to(hit.position) * 0.92 if not hit.is_empty() and hit.has("position") else 99.0
			reach_ = minf(far, near) if cut_ else lerpf(reach_, minf(far, near), 1.0 - exp(-d * (9.0 if near < reach_ else 1.5))); o = see + (o - see).normalized() * reach_
			g.cam.global_position = o; g.cam.look_at(see, Vector3.UP); g.cam.fov = 48.0; g.world_root.set_fov(48.0)
	var r := super._process(d)
	if cut_ and not root.disable_3d: root.disable_3d = frame % every < every - 3 and frame % every > 0
	return r
