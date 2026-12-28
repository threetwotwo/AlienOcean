## Girl in the calm garden 1.0.0 (25 Dec 2026): the slow visitor's own swim (tests/test_calm_garden.gd, through the game's input), filmed by a second camera that swims beside
## her, close and large. The game's own camera with SIDE=game.
##   SIDE="26:swim,30:front,33:side"   from which second which camera (degrees round her from straight ahead, height, distance: CAMS below); it glides from one to the next
## Run: GALLIVM_PERF=no_aos_sampling AO_GIRL_BODY=girl xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 --script res://tools/girl_garden_film.gd -- --who calm --film /tmp/g --every 1 --size 1280 720 --cut 26 36
##                     or a camera of your own, degrees/height/metres: SIDE="0:110/0.15/2.4,7:60/0/2.1"
##                     (from behind only high over her pack: height 0.9 or more past 100 degrees)
##   TOUR=1            not the whole visit: she starts before the garden, swims in, hangs a moment by the clownfish, and swims out past the corals (about 30 s)
##   TOUR=2            the pass test for her look and her motion, through the player's own camera (SIDE=game): hang, start, swim, a sharp right and a sharp left over the open sand, the garden, stop, start, boost (about 22 s)
##   TOUR=3            her jets (27 Dec 2026), the player's own camera (SIDE=game): strokes, jets past the corals, strokes, jets, let go (about 15 s); AO_GIRL_JETS=0 films the way before
##   TOUR=4            up from under the surface over the corals, a leap out of the water, and back down (6 s), the player's own camera (SIDE=game)
##   AT=head           the camera goes round her head (face close up), e.g. AT=head SIDE="0:25/-0.05/0.85"
##   SPIN=1            to choose a camera: every saved picture turns 45 degrees round her
extends "res://tests/test_calm_garden.gd"

const CAMS := {"front": [35.0, -0.05, 2.1], "swim": [62.0, 0.25, 2.3], "side": [92.0, 0.15, 2.4], "behind": [150.0, 0.9, 2.6], "right": [-60.0, 0.2, 2.3], "rightfront": [-32.0, 0.0, 2.0], "low": [50.0, -0.5, 2.2]}
var keys: Array = []
var at_ := Vector3.INF
var head_ := 0.0
var own: Camera3D = null
var now_: Array = []
var reach_ := 2.3
func _view(k: String) -> Array: return CAMS[k] if CAMS.has(k) else Array(k.split_floats("/"))

func _initialize() -> void:
	for s in OS.get_environment("SIDE").split(",", false):
		if s != "game": keys.append([float(s.get_slice(":", 0)), s.get_slice(":", 1)])
	super._initialize()

func _calm() -> Array:
	if tour_ == "2": return [["mark", "start"], ["wait", func(): return step_t > 1.5, 3.0, func(): return w(-3.0, -10.0, -7.6)], ["go", w(-3.0, -10.6, -7.6), 0.9, 0.7], ["go", w(2.4, -10.4, -7.6), 0.9, 0.7], ["go", w(2.2, -5.2, -7.8), 0.9, 0.7], ["go", w(0.1, -3.2, -8.0), 0.9, 1.0], ["go", w(0.4, 2.2, -7.5), 0.9, 1.0], ["wait", func(): return step_t > 2.0, 3.0, func(): return w(1.6, 9.0, -7.0)],
		["go", w(1.6, 9.0, -7.0), 0.9, 1.5], ["go", w(5, 19, -5.6), 2.0, 1.5], ["go", w(11, 27, -5.0), 2.0, 1.5], ["mark", "end"], ["end"]]
	if tour_ == "3": return [["mark", "start"], ["wait", func(): return step_t > 0.8, 2.0, func(): return w(-1.5, -7.0, -7.7)], ["go", w(-1.7, -7.6, -7.7), 1.0, 0.9], ["go", w(0.1, -3.2, -7.7), 2.0, 1.0], ["go", w(0.4, 3.1, -7.3), 2.0, 1.2], ["go", w(0.4, 9.0, -6.9), 2.0, 1.5],
		["go", w(4.2, 20.0, -5.8), 1.0, 1.5], ["go", w(12, 28.0, -5.2), 2.0, 1.8], ["wait", func(): return step_t > 2.2, 3.0, func(): return w(21, 40, -5.0)], ["mark", "end"], ["end"]]
	if tour_ == "4": return [["mark", "start"], ["wait", func(): return step_t > 6.0, 7.0, func(): return w(0.1, -3.2, -8.0)], ["mark", "end"], ["end"]]
	if tour_ != "1": return super._calm()
	return [["mark", "start"], ["go", w(0.1, -4.0, -8.0), 0.8, 0.9], ["mark", "clownfish"], ["go2", 1.25, 0.4, 0.8], ["wait", func(): return step_t > 4.0, 5.0, _look_at], ["mark", "out"],
		["go", w(0.4, 3.1, -7.5), 0.8, 0.8], ["go", w(1.6, 9.0, -7.2), 1.0, 1.2], ["go", w(5, 17, -6.0), 1.0, 1.5], ["mark", "end"], ["end"]]

const DOWN := 1.6
var leap_yaw := 0.0
var placed := false
var tour_ := OS.get_environment("TOUR")
func _pad(t: float):
	if tour_ in ["1", "2", "3", "4"] and not placed and m.kit != null and g.ready_done:
		var b = g.girl.body; placed = true; var way := w(0.4, 3.0, -8.0) - w(-0.6, -5.5, -8.0); leap_yaw = atan2(-way.x, -way.z)
		b.global_position = w(-3.4, -13.0, -7.9) if tour_ != "4" else w(-0.6, -5.5, -2.6); b.velocity = Vector3.ZERO; b.motor.swimmer.vel = Vector3.ZERO; b.started = false      # as TestLevel.teleport
	if tour_ == "4" and placed and not done and i < plan.size() and plan[i][0] == "wait":
		step_t += 1.0 / 60.0; if step_t > 6.0: _next(); return Packet.new()
		var k = Packet.new(); var down := step_t > DOWN; k.cam_yaw = leap_yaw; k.ascend = step_t > 0.3 and not down; k.thrust = 0.0 if down else 1.0
		if down: k.cam_pitch = -0.7; k.move = Vector2(0, 1.0); k.descend_amount = 0.6
		return k
	return super._pad(t)

func _process(d: float) -> bool:
	if g != null and g.ready_done and root.size != size_: root.size = size_      # the game's start sets its own window size
	if g != null and g.ready_done and m.kit != null and not keys.is_empty():
		var v: Vector3 = g.girl.velocity(); var c: Vector3 = g.girl.centre(); var yaw := atan2(-v.x, -v.z) if Vector2(v.x, v.z).length() > 0.35 else head_
		if OS.get_environment("AT") == "head" and not g.girl.pose.is_empty():      # close to her face: round her head, not her middle
			c = (g.girl.pose.headMat as Transform3D).origin
		if at_ == Vector3.INF: at_ = c; head_ = yaw
		var k := 1.0 - exp(-d * 2.2); head_ = lerp_angle(head_, yaw, k); at_ = at_.lerp(c, 1.0 - exp(-d * 9.0)) + v * d * 0.0
		var want: Array = _view(keys[0][1])
		for q in keys: if g.clock.t >= q[0]: want = _view(q[1])
		if now_.is_empty(): now_ = want.duplicate()
		for i_ in 3: now_[i_] = lerpf(now_[i_], want[i_], 1.0 - exp(-d * 1.1))
		if OS.get_environment("SPIN") == "1": now_ = [45.0 * floorf(g.clock.t / 0.5), 0.1, 2.6]
		var a := head_ + deg_to_rad(float(now_[0])); var o := c + Vector3(-sin(a) * now_[2], now_[1], -cos(a) * now_[2])
		var hit: Dictionary = g.services.world.ray(c, o)
		var near := c.distance_to(hit.position) * 0.92 if not hit.is_empty() and hit.has("position") else 99.0
		reach_ = lerpf(reach_, minf(c.distance_to(o), near), 1.0 - exp(-d * (9.0 if near < reach_ else 1.5))); o = c + (o - c).normalized() * reach_      # in fast before a rock, out again slowly, never in one step
		g.cam.global_position = o; g.cam.look_at(c + Vector3(0, 0.04, 0), Vector3.UP); g.cam.fov = 48.0; g.world_root.set_fov(48.0)
	return super._process(d)
