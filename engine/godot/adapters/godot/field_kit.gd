## FieldKit 0.1.0 (adapters/godot, 22 Dec 2026, open world map thread): what she does with an animal, on one GameRoot: raise the
## camera and film it (M06 core/m06_observe), take what it leaves behind, hold on to one that knows her (M02 riding). The rules are
## in core/; this reads the buttons, asks the scene what can be filmed, taken or held, and tells the camera, the prompts and the log.
## Ported from Thalassa v20.19 style/runtime.js (togglePhotoCamera, the obsCamera.update call each frame, startCreatureRide's call).
## A GameRoot plug. Scene contract (groups): "observe_subjects" .observe_subject(eye, fwd) -> {} or a subject (observe_camera.gd);
## "sample_items" .sample_target() -> a picker target, with species / label / what; "holdable" .holdable() + the rider contract
## (core/m02_motor/body_act.gd), .carrying.
## Controls (core/m01_input/action_table.gd): observe (Circle) raises and lowers the camera; R2 zooms while it is up; interact
## (Square) takes / holds on / lets go.
class_name FieldKit
extends Node

const Observe := preload("res://core/m06_observe/observe_camera.gd")
const BioLog := preload("res://core/m06_observe/bio_log.gd")
const FILM_SWIM := 0.30          # with the camera up she drifts: this share of the stick
const Flake := preload("res://blockout/blockout_flake.gd")

signal logged(text: String, fresh: bool)

var game                          # GameRoot
var ui = null                     # PlayerUI (prompts, toast); null in headless runs
var cam_core = Observe.new()
var log_ = BioLog.new()
var want_up := false
var zoom_in := 0.0
var taking := false               # a sample is being taken: the view is her own eyes
var holding = null                # the animal she holds
var events: Array = []            # [t, kind, detail]: tests and films read it

func setup(g, player_ui = null) -> void:
	game = g; ui = player_ui
	game.packet_filters.append(filter)
	game.register_plug(self)
	for n in game.get_tree().get_nodes_in_group("observe_subjects"):
		if n.has_signal("shed"): n.shed.connect(_on_shed.bind(n))
	if ui != null:
		ui.targets_fn = targets
		ui.interacted.connect(act)

const Actions := preload("res://core/m01_input/action_table.gd")
var _asked := -9.0
## Out in the water she holds the companion button and Atlas passes her call on to the ship: it comes by itself (core/m09_vessel/ship_comes.gd). It happens as soon as she has held it long enough; letting go does nothing more. A tap out here is his own.
var _since := INF; var _sent := false
func _call_ship() -> void:
	if game.girl.body.motor.act.kind == "aboard" or not Input.is_action_pressed("companion"): _since = INF; _sent = false; return
	if _since == INF: _since = game.clock.t
	if _sent or game.clock.t - _since < Actions.HOLD_SEC: return
	_sent = true; var best = null
	for n in get_tree().get_nodes_in_group("vessels"): if best == null or n.frame().origin.distance_to(game.girl.eye_point()) < best.frame().origin.distance_to(game.girl.eye_point()): best = n
	if best != null and best.come(): events.append([game.clock.t, "ship", String(best.name)])
## Before anyone reads the packet: with the camera up the stick aims slowly, R2 zooms instead of sprinting, and she only drifts.
func filter(_dt: float, inp) -> void:
	if Input.is_action_just_pressed("observe"): want_up = not want_up; events.append([game.clock.t, "camera", want_up])
	if holding != null: want_up = false
	_call_ship()
	for n in get_tree().get_nodes_in_group("vessels"):
		if not n.girl_aboard(): continue
		if Input.is_action_just_pressed("sonar") and n.reach("sonar"): events.append([game.clock.t, "sonar", String(n.name)])
		if Input.is_action_just_pressed("lights") and n.reach("lamps"): events.append([game.clock.t, "lamps", not n.lamps_on])
		if Input.is_action_just_pressed("silent_mode") and n.reach("watch"): events.append([game.clock.t, "watch", not n.sub.silent])
		if Input.is_action_just_pressed("companion"): _asked = game.clock.t
		if Input.is_action_just_released("companion") and game.clock.t - _asked < Actions.HOLD_SEC and n.reach("call"): events.append([game.clock.t, "call", not n.calls])      # a tap; holding it is kept for his orders
		for q in n.felt: if ui != null and ui.reader != null: ui.reader.rumble(q[0], q[1])
		n.felt.clear()
	var b: float = cam_core.blend
	zoom_in = inp.thrust if want_up else 0.0
	if b > 0.001:
		inp.look *= cam_core.look_scale()
		if want_up: inp.thrust = 0.0; inp.move *= FILM_SWIM

var _met := {}
func plug_tick(dt: float, services) -> void:
	var cam = game.cam
	var eye: Vector3 = game.girl.eye_point()
	var fwd: Vector3 = NoCut.forward(cam.yaw, cam.pitch) if cam != null else Vector3.FORWARD
	var subs: Array = []
	if want_up:
		for n in get_tree().get_nodes_in_group("observe_subjects"):
			var s: Dictionary = n.observe_subject(eye, fwd)
			if not s.is_empty() and _clear(services, eye, s): subs.append(s)
	cam_core.step(dt, want_up, zoom_in, eye, fwd, subs, log_.has_clip)
	var on: Dictionary = cam_core.subject      # a species Atlas does not know: enough good film of it counts, also when it did three things meanwhile (a clip in the log is of one)
	if not on.is_empty() and not _met.has(on.species) and cam_core.seconds_of(on.species) >= cam_core.NEED: _met[on.species] = true; get_tree().call_group("companions", "met", on)
	if not cam_core.finished.is_empty():
		var f: Dictionary = cam_core.finished
		var depth: float = services.water_y(eye.x, eye.z) - eye.y
		var fresh: bool = log_.add_clip(f.species, f.name, f.doing, f.seconds, f.dist, depth, services.clock.t)
		if not get_tree().get_nodes_in_group("companions").any(func(n): return n.met(f)): _say("%s, %s" % [f.name, f.doing], fresh)      # a species Atlas does not know: he scans it, that says it all
		events.append([services.clock.t, "clip", "%s/%s" % [f.species, f.doing]])
	# her hands: a sample being taken is seen through her own eyes, never a cut (DESIGN.md)
	taking = ui != null and ui.picker.progress > 0.02 and String(ui.picker.current.get("id", "")).begins_with("sample:") or get_tree().get_nodes_in_group("hand_tools").any(func(n): return n.watch > 0.0)
	if ui != null:
		for n in get_tree().get_nodes_in_group("sample_items"): if n.has_method("held"): n.held(ui.picker.progress if String(ui.picker.current.get("id", "")) == String(n.sample_target().id) else 0.0)      # a tool that works for as long as she holds the button
	if cam != null:
		cam.lens_fov = cam_core.fov(); cam.lens_blend = cam_core.blend; cam.carried_by = holding.half_size() if holding != null else 0.0
		if cam_core.blend != _faded and game.bubbles != null and game.bubbles.material_override != null:      # her own breath rises past the lens: it fades sooner while she films
			_faded = cam_core.blend; game.bubbles.material_override.set_shader_parameter("near_fade_m", lerpf(0.12, 1.1, cam_core.blend))
		cam.lean_next = _small_moment(dt)
		if want_up: cam.shot = "observe"
		elif taking: cam.shot = "first_person"; _own_eyes = true
		elif cam.shot == "observe" or _own_eyes: cam.shot = "swim"; _own_eyes = false
	if holding != null and game.girl.body.motor.act.kind != "ride":
		holding.carrying = false; holding = null; events.append([services.clock.t, "let_go", ""])

const NoCut := preload("res://core/m03_camera/nocut_camera.gd")
var _own_eyes := false; var _faded := -1.0

func _clear(services, eye: Vector3, s: Dictionary) -> bool:
	var to: Vector3 = s.pos
	var d := to - eye
	var l := d.length()
	if l < 1.0: return true
	return services.world.ray(eye + d / l * 0.4, to - d / l * minf(float(s.radius) + 0.3, l * 0.5)).is_empty()

## What the prompt may offer now.
func targets() -> Array:
	if want_up or cam_core.blend > 0.3: return []
	if holding != null: return [{"id": "let_go", "pos": game.girl.eye_point() + NoCut.forward(game.cam.yaw, game.cam.pitch) * 1.0, "verb": "Let go", "range": 9.0, "hold": 0.0}] if _ride_t() > 4.0 else []
	var out := []
	for n in get_tree().get_nodes_in_group("sample_items"): out.append(n.sample_target())
	for n in get_tree().get_nodes_in_group("holdable"):
		if n.holdable(): out.append({"id": "hold:" + String(n.name), "pos": n.global_position, "verb": "Hold on", "range": 2.6, "hold": 0.0})
	if game.girl.body.motor.act.kind == "":
		for n in get_tree().get_nodes_in_group("vessels"): out.append(n.board_target())
	return out

## What the view may lean to while she hangs still (camera_rig.gd lean_next; the stick takes it back): what an animal has just let fall, for SEE_S once it is there to be seen, or what a tool of hers names (see_at()).
const SEE_S := 6.0
var _fell: Node3D = null; var _fell_s := 0.0
func _small_moment(dt: float) -> Vector3:
	if want_up or taking or game.girl.velocity().length() > 0.6: return Vector3.INF
	if is_instance_valid(_fell) and _fell.is_inside_tree() and _fell_s > 0.0: _fell_s -= dt; return _fell.global_position
	for n in get_tree().get_nodes_in_group("sees"): var p: Vector3 = n.see_at(); if p.is_finite(): return p      # (it names only what stands in her view already: a swing right round with a long lens is a wall rushing by)
	return Vector3.INF

func _ride_t() -> float: return game.clock.t - _held_at
var _held_at := 0.0

func act(id: String) -> void:
	if id == "let_go":
		game.girl.body.motor.act.release()
	elif id.begins_with("board:"):
		for n in get_tree().get_nodes_in_group("vessels"):
			if n.board_target().id == id and game.girl.body.motor.request_board(n) and ui != null: n.cockpit.card = [[ui.key_of("sonar"), "sonar"], [ui.key_of("lights"), "lamps"], [ui.key_of("silent_mode"), "quiet watch"]] + ([[ui.key_of("companion"), "Atlas"]] if is_instance_valid(n.atlas) else []) + [[ui.key_of("camera_view"), "her eyes"], [ui.key_of("board"), "climb out"]]      # the sub says it itself, on its right screen
	elif id.begins_with("hold:"):
		for n in get_tree().get_nodes_in_group("holdable"):
			if "hold:" + String(n.name) == id and game.girl.body.motor.request_ride(n):
				holding = n; n.carrying = true; _held_at = game.clock.t; events.append([game.clock.t, "hold", String(n.name)])
	elif id.begins_with("sample:"):
		for n in get_tree().get_nodes_in_group("sample_items"):
			if n.sample_target().id == id:
				var fresh: bool = log_.add_sample(n.species, n.label, n.what, game.clock.t)
				_say("%s, %s" % [n.label, n.what], fresh); events.append([game.clock.t, "sample", "%s/%s" % [n.species, n.what]])
				if n.has_method("take"): n.take(game.girl.eye_point()); continue      # a tool, not a thing that lies there
				game.unregister_plug(n); n.queue_free()

func _on_shed(at: Vector3, from) -> void:
	var f = Flake.new(); f.species = from.species; f.label = from.label; if from.get("what") is String and from.what != "": f.what = from.what
	f.position = at + Vector3(0, -0.08 if f.what.begins_with("crumb") else -0.25, 0)
	from.get_parent().add_child(f); game.register_plug(f); _fell = f; _fell_s = SEE_S; events.append([game.clock.t, "shed", String(from.name)])

func _say(text: String, fresh: bool) -> void:
	logged.emit(text, fresh)
	if ui != null: ui.toast(("In the log: " if fresh else "Again: ") + text)
