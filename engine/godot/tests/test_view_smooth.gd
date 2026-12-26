## The view between steps (adapters/godot/view_smoother.gd, 23 Dec 2026): the game steps 60 times a second, the picture is drawn at its own rate.
## A swim straight ahead, frames of 27 ms (what the Mac drew that day) and of 42 ms:
##   V1 the camera's movement per frame is even: neighbouring frames differ by less than 8 % of it
##   V2 so is her body's
##   V3 after every step camera and body stand exactly where the step put them (the game never reads a drawn place)
##   V4 a camera placed by somebody else (stills) stays where he put it
##   V5 a teleport is drawn as a jump: no frame shows a place in between
##   V7 a film's own camera (tools/film_eye.gd) sees her as evenly as the game's: her hips stay within 3 px of the middle of the pictures before and after (1280x720)
##   V6 same swim with and without the smoother: the game ends in the same place
## --early: that camera copied in SceneTree._process, as the ship films did until 26 Dec (Gary: "Do you see the girl jittering around when swimming"): V7 must fail.
## --fault: the smoother off, as before 23 Dec: V1 and V2 must fail.
##   godot --headless --fixed-fps 37 --path . --script res://tests/test_view_smooth.gd [-- --fault]      (and --fixed-fps 24)
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
var g: GameRoot; var n := 0; var fails := 0; var cams := []; var hips := []; var fault := false; var late := 0; var step_cam := Transform3D(); var ends := []; var run := 0; var steps := 0; var early := false; var film := Transform3D(); var seen := []
const END := 200      # steps after which the two swims are compared

func check(id: String, ok: bool, what: String) -> void:
	print("%s %s %s" % ["PASS" if ok else "FAIL", id, what]); fails += int(not ok)

func _swim(_t: float):
	var p = Packet.new(); p.move = Vector2(0, 1); return p

func _start() -> void:
	ViewSmoother.on = not fault and run == 0
	g = GameRoot.new(); g.use_sea = false; g.schools = []; g.spawn_swim = true; g.spawn_feet = Vector3(0, 0.6, 0); g.bubbles_on = false; g.input_source = _swim
	root.add_child(g); g.ticked.connect(_ticked); n = 0; steps = 0
	if not early: var e := preload("res://tools/film_eye.gd").new(g, func() -> void: film = g.cam.global_transform); g.add_child(e)

func _process(_d: float) -> bool:
	if early and g != null and g.cam != null: film = g.cam.global_transform
	return false

## how far a point is off the middle of its places in the picture before and after, the worst of all, px
func _shake(a: Array) -> float:
	var u := 0.0
	for i in range(1, a.size() - 1): u = maxf(u, (a[i] as Vector2).distance_to(((a[i - 1] as Vector2) + a[i + 1]) * 0.5))
	return u

func _initialize() -> void:
	fault = "--fault" in OS.get_cmdline_user_args(); early = "--early" in OS.get_cmdline_user_args(); var e := Eye.new(); e.look = _look; root.add_child(e); _start.call_deferred()

func _ticked(_k: int) -> void:
	step_cam = g.cam.global_transform; steps += 1
	if steps == END: ends.append(g.girl.body.global_position)

func _hip() -> Vector3:
	for k in g.girl.mq.find_children("*", "Skeleton3D", true, false):
		if k.is_visible_in_tree(): return k.global_transform * k.get_bone_global_pose(maxi(k.find_bone("pelvis"), 0)).origin
	return (g.girl.mq.parts.pelvis as Node3D).global_position

## How much one frame's movement differs from the frame's before it, as a share of the mean movement (her own speeding up is far below it).
func _uneven(a: Array) -> float:
	var d := []; var m := 0.0; var u := 0.0
	for i in a.size() - 1: d.append((a[i + 1] as Vector3).distance_to(a[i])); m += d[-1] / (a.size() - 1)
	for i in d.size() - 1: u += absf(d[i + 1] - d[i]) / (d.size() - 1)
	return u / maxf(m, 1e-6)

## Looks after every other node has drawn this frame (SceneTree._process comes before them).
class Eye extends Node:
	var look: Callable
	func _init() -> void: process_priority = 1000
	func _process(_d: float) -> void: look.call()

func _look() -> void:
	if g == null or not g.ready_done or steps < 1: return
	n += 1; var k := n
	if run == 1:
		if steps > END: _done.call_deferred()
		return
	if k > 110 and k <= 150: cams.append(g.cam.global_position); hips.append(_hip()); var q: Vector3 = film.affine_inverse() * _hip(); seen.append(Vector2(q.x, q.y) / -q.z * 360.0 / tan(deg_to_rad(g.cam.fov) * 0.5))
	if k > 150 and steps > END: _again.call_deferred()
	if k == 150:
		var a := _uneven(cams); var b := _uneven(hips)
		check("V1", a < 0.08, "camera, neighbouring frames differ by %.1f %% of its movement" % (100.0 * a))
		check("V2", b < 0.08, "her body, %.1f %%" % (100.0 * b))
		var c := _shake(seen); check("V7", c < 3.0, "in a film's camera her hips shake by %.1f px at most" % c)
		g.view.put_back(); check("V3", g.cam.global_transform.is_equal_approx(step_cam), "put back where the step left it")


func _again() -> void:
	if g == null or run != 0: return
	g.free(); g = null; run = 1; _start()

func _done() -> void:
	if g == null: return
	check("V6", (ends[0] as Vector3).distance_to(ends[1]) < 1e-5, "same swim with and without: %.6f m apart" % (ends[0] as Vector3).distance_to(ends[1]))
	g.free(); g = null
	_unit(); quit(0 if fails == 0 else 1)

## V4 and V5 on a bare camera, step by step
func _unit() -> void:
	ViewSmoother.on = not fault
	var c := Camera3D.new(); root.add_child(c); var v := ViewSmoother.new(); v.cam = c; root.add_child(v)
	for i in 3: v.put_back(); c.position = Vector3(i * 0.1, 0, 0); v.keep()
	v.draw(0.5); check("V0", is_equal_approx(c.position.x, 0.15) or fault, "half way between two steps: %.3f" % c.position.x)
	c.position = Vector3(7, 7, 7); v.draw(0.7); v.put_back(); check("V4", c.position == Vector3(7, 7, 7), "a camera placed by hand stays")
	for i in 3: v.put_back(); c.position = Vector3(i * 0.1, 0, 0); v.keep()
	v.put_back(); c.position = Vector3(50, 0, 0); v.keep(); v.draw(0.5); check("V5", c.position.x == 50.0, "a jump is drawn as a jump: %.1f" % c.position.x)
	v.free(); c.free()
