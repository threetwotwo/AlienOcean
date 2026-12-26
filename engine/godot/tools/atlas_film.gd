## Atlas in the calm garden 0.1.0 (26 Dec 2026, companions thread): the girl's own swim through the game's input, Atlas beside her with his flight and his mind, filmed or only measured.
## Without --film nothing is drawn: it writes what he did to OUT (json) and prints PASS or FAIL: never into her, never into coral or sand, his hands free, he keeps up.
##   CAM="0:25/0.3/3.0/0.4,9:-60/0.2/2.4/0.6"   from which second: degrees round her from straight ahead / height / metres / how far from her to him it looks (0..1); "game" = the player's own camera. CYCLE=1: each in turn, with --every 15
## Run (measured, a few minutes): AO_GIRL_BODY=girl godot --headless --path . --fixed-fps 60 --script res://tools/atlas_film.gd -- --who calm
## Run (film): as tools/girl_garden_film.gd
extends "res://tools/girl_garden_film.gd"
const Atlas := preload("res://adapters/godot/atlas.gd")
const Flight := preload("res://core/m39_companion/companion_flight.gd")
const Mind := preload("res://core/m39_companion/atlas_mind.gd")
var a_: Atlas = null
var log_: Array = []
var least := {"her": INF, "rock": INF, "hand": INF, "far": 0.0, "out": 0.0}
var where := {}
var cams_: Array = []
var see := Vector3.INF; var view_: Array = []; var ran := 0.0; var cut_ := false

func _initialize() -> void:
	tour_ = "1"
	for s in OS.get_environment("CAM").split(",", false): cams_.append([float(s.get_slice(":", 0)), s.get_slice(":", 1)])
	super._initialize()

func _calm() -> Array:
	return [["mark", "start"], ["go", w(0.1, -4.0, -8.0), 0.8, 0.9], ["mark", "clownfish"], ["go2", 1.25, 0.4, 0.8], ["wait", func(): return step_t > 14.0, 15.0, _look_at], ["mark", "out"],
		["go", w(0.4, 3.1, -7.5), 0.8, 0.8], ["go", w(1.6, 9.0, -7.2), 1.0, 1.2], ["go", w(5, 17, -6.0), 1.0, 1.5], ["mark", "end"], ["end"]]

func _her() -> Dictionary:
	var v: Vector3 = g.girl.velocity(); var l: Vector3 = -g.cam.global_basis.z if cams_.is_empty() else v
	if g.last_inp != null and g.last_inp.get("look_dir") is Vector3: l = g.last_inp.look_dir
	if Vector2(v.x, v.z).length() > 0.3: head_ = lerp_angle(head_, atan2(-v.x, -v.z), 0.05)
	return {"pos": g.girl.centre(), "vel": v, "yaw": head_, "look": Basis(Vector3.UP, head_) * Vector3.FORWARD, "cam": g.girl.centre() + Basis(Vector3.UP, head_) * Vector3(0, 0.8, 2.6), "busy": false}

func _finds() -> Array:
	var o := []; var f = _p().family
	if f == null: return o
	o.append({"id": "anemone", "pos": f.mid + Vector3.UP * 0.05, "study": true, "r": f.r_crown})
	for q in f.fish: o.append({"id": "clownfish %d" % q.i, "pos": q.pos, "study": false})
	return o

func _physics_process(dt: float) -> bool:
	var r := super._physics_process(dt)
	if g == null or not g.ready_done or m.kit == null or not placed or done: return r
	var her := _her()
	if a_ == null: head_ = g.girl.body.global_rotation.y; her = _her(); a_ = Atlas.new(); g.add_child(a_); a_.start(her)
	a_.tick(dt, her, g.services.world, INF, Vector3.ZERO, _finds()); ran += dt
	if ran < 1.5: return r
	var p: Vector3 = a_.flight.pos; var b: Basis = a_.flight.basis()
	for q in [["her", p.distance_to(her.pos)], ["rock", _free(p, 0.9)], ["hand", _free(p + b * Vector3(0, -0.12, -0.40), 0.6) if a_.mind.arms > 0.5 else INF]]:
		if q[1] < least[q[0]]: least[q[0]] = q[1]; where[q[0]] = [snappedf(g.clock.t, 0.1), p, a_.mind.state]
	least.far = maxf(least.far, p.distance_to(her.pos)); least.out = maxf(least.out, a_.mind.arms)
	if g.clock.tick % 6 == 0: log_.append([snappedf(g.clock.t, 0.1), a_.mind.state, a_.mind.gaze, snappedf(p.distance_to(her.pos), 0.01), snappedf(her.vel.length(), 0.01), snappedf(a_.mind.arms, 0.01), snapped(p, Vector3.ONE * 0.01), snapped(her.pos, Vector3.ONE * 0.01), a_.mind.find.get("id", ""), snappedf(_free(p, 0.9), 0.01)])
	return r

func _free(p: Vector3, r: float) -> float:
	var h: Dictionary = g.services.world.nearest_surface(p, r); return minf(h.dist if not h.is_empty() else r, p.y - g.services.world.floor_height(p.x, p.z))

func _finish() -> void:
	var ok: bool = least.her > 0.6 and least.rock > 0.36 and least.hand > 0.08 and least.far < 4.5 and least.out == 1.0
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
