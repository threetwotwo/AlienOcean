## School wall 0.1.0 (thread "Fill the sea with huge fish schools", 2 Jan 2027): a school of thousands round a swimmer in open water, no place to load: a deep floor, the sea's own light and haze, one camera.
## --like: whose light and water; --ring: the school's way is a ring of so many metres round her; --high: how far over and under her it swims
## --her 0.6: she is there, swimming so hard (0 = she hangs), the camera --cam x y z from her, looking at --aim x y z from her; --film N: N s as DIR/NAME_f0000.jpg.. at the pictures' rate (run with --fixed-fps 30)
## Run: xvfb-run -a godot --path . --rendering-driver vulkan --script res://tools/school_wall.gd -- --out DIR [--n 3000] [--at 20,24 (seconds swum when a picture is taken)] [--film SECONDS] [--size W H] [--eye x y z] [--to x y z] [--r home radius m] [--old (today's FishSchool)] [--girl] [--set '{"rule": value}'] [--look '{..}']
extends SceneTree

const Packet := preload("res://core/m01_input/input_packet.gd")
const Crowd := preload("res://adapters/godot/school_crowd.gd")
var a := {"--out": "/tmp/wall", "--n": "3000", "--at": "20", "--film": "0", "--r": "6", "--species": "trevally", "--set": "{}", "--down": "10", "--floor": "32", "--fov": "58", "--seed": "1", "--hour": "12", "--body": "-1", "--keep": "0.9", "--path": "", "--like": "res://sandboxes/calm_garden/profile.json", "--ring": "0", "--high": "2.5", "--look": "{}", "--skin": "{}", "--card": "0", "--mood": "", "--light": "open_sea", "--live": "0", "--sun": "{}", "--sunny": "1", "--aa": "msaa", "--turn": "", "--name": "at", "--past": "0", "--hold": "0", "--place": "", "--draw": "0", "--her": "", "--water": "{}", "--quality": "0.9"}
var v3 := {"--off": Vector3.ZERO, "--stops": Vector3(0.9, 0.5, 0), "--eye": Vector3.ZERO, "--stand": Vector3.ZERO, "--to": Vector3(0, 0, -1), "--cam": Vector3(0.9, 0.9, 3.0), "--aim": Vector3(0, 0.2, -3.0)}; var rig: ActorRig = null; var card: MeshInstance3D = null; var clock := 0.0; var was := Vector3.ZERO; var vel := Vector3.ZERO; var frame := 0; var go := false; var sea := Sea.new(); var size_ := Vector2i(1600, 594); var old := false; var wr: WorldRoot; var cam: Camera3D; var s: Node3D; var at := []; var t := 0.0; var n := 0; var held := -1; var c := Vector3.ZERO; var shots := 0

func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	for k in u.size():
		if a.has(u[k]): a[u[k]] = u[k + 1]
		if v3.has(u[k]): v3[u[k]] = Vector3(float(u[k + 1]), float(u[k + 2]), float(u[k + 3]))
		if u[k] == "--size": size_ = Vector2i(int(u[k + 1]), int(u[k + 2]))
		if u[k] == "--old": old = true
	DisplayServer.window_set_size(size_); root.content_scale_size = size_; root.size = size_; DirAccess.make_dir_recursive_absolute(a["--out"]); at = Array(a["--at"].split(",")).map(func(q): return float(q))
	_light()
	if a["--aa"] == "msaa": root.msaa_3d = Viewport.MSAA_4X
	root.debug_draw = int(a["--draw"]) as Viewport.DebugDraw      # (25: how each pixel says it moved, which the smoothing lives from)
	if a["--aa"] == "fsr": root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2; root.scaling_3d_scale = 0.77; root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA      # (the game's own way, which lives from true motion)
	wr = WorldRoot.new(); wr.floor_y = -float(a["--floor"]); root.add_child(wr); wr.hours = float(a["--hour"]); wr.tide_on = false; c = Vector3(0, wr.water.level - float(a["--down"]), 0)
	cam = Camera3D.new(); root.add_child(cam); cam.fov = float(a["--fov"]); cam.position = c + v3["--eye"]; cam.look_at_from_position(cam.position, cam.position + v3["--to"]); wr.attach_camera(cam); root.add_child(wr.make_surface()); wr.apply(cam.position.y)
	var stone := ShaderMaterial.new(); stone.shader = load("res://look/body_surface.gdshader"); stone.set_shader_parameter("masks_in_color", false); stone.set_shader_parameter("tint", Vector3(0.5, 0.44, 0.33))
	var sand := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(600, 600); sand.mesh = pm; sand.position.y = wr.floor_y; sand.material_override = stone; root.add_child(sand)
	if a["--place"] != "":      # the rocks of a grey level round her, in the game's own stone: --place NAME --stand EAST 0 NORTH (where in it she is, m from its middle); its own ground is left out
		var q: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sandboxes/%s/profile.json" % a["--place"]))
		for sh: Array in q.shapes:
			if sh[0] != "rock" or sh[1].get("pale", false): continue
			var n := Node3D.new(); root.add_child(n); n.position = Vector3(float(sh[2][0]) - v3["--stand"].x, wr.water.level + float(sh[2][2] if sh[2][2] != null else 0.0), -float(sh[2][1]) + v3["--stand"].z); load("res://blockout/blockout_kit.gd")._rock(n, {"file": "res://sandboxes/%s/%s" % [a["--place"], sh[1].file], "skin": "rock"})

func _light() -> void:
	if a["--like"] != "":      # a place's own light and water, without the place and its clouds
		var p: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a["--like"])); var sun: Dictionary = p.get("sun", {}).duplicate(); for k in ["places", "cloud_at", "cloud_t"]: sun.erase(k)
		if a["--turn"] != "": sun["turn"] = float(a["--turn"])
		sun.merge(JSON.parse_string(a["--sun"]), true)
		if a["--sunny"] == "1": sun["places"] = [{"at": [0, 0, -float(a["--down"])], "r": 60, "k": 1.5, "sunny": 1.0}]
		var w: Dictionary = p.get("water", {}).duplicate(); w["depth"] = float(a["--floor"]) + LagoonWaterField.SURFACE_Y; w.merge(JSON.parse_string(a["--water"]), true)      # (its own floor, not the place's)
		WorldRoot.set_light({"light": a["--light"] if a["--light"] != "" else p.get("light", ""), "sun": sun, "water": w}, Transform3D(Basis.IDENTITY, Vector3(0.0, LagoonWaterField.SURFACE_Y, 0.0)), root); a["--hour"] = p.get("hour", 12.0)

class Sea:
	var level := 0.0
	func water_y(_x: float, _z: float, _t: float) -> float: return level
	func current(_p: Vector3, _t: float) -> Vector3: return Vector3.ZERO

func _her() -> void:
	sea.level = wr.water.level; rig = ActorRig.new(); root.add_child(rig); rig.spawn(c, true); was = c; Engine.physics_ticks_per_second = 60; Engine.max_physics_steps_per_frame = 8

func _physics_process(dt: float) -> bool:
	if rig == null or (not go and clock > 1.0): return false      # (a second to lie down in the water, then she waits until the school is there)
	var k = Packet.new(); k.cam_yaw = _yaw(); k.move = Vector2(0, float(a["--her"])) if go else Vector2.ZERO; rig.tick(dt, k, sea, clock); clock += dt
	if rig.pose.is_empty(): return false
	var x := rig.centre(); vel = vel.lerp((x - was) / dt, 0.2); was = x
	if go and s != null: s.actors = [{"pos": x, "vel": vel, "radius": 0.3, "half_len": 0.4, "axis": rig.pose.headMat.basis.y, "kind": "player"}]
	return false
func _yaw() -> float: return atan2(-v3["--to"].x, -v3["--to"].z)
func _eye() -> void:
	if rig == null or rig.pose.is_empty(): return
	rig.draw(1.0); var b := Basis(Vector3.UP, _yaw()); var x := rig.centre(); cam.look_at_from_position(x + b * v3["--cam"], x + b * v3["--aim"])

## --light NAME: the light and water of world_dress/light/NAME.json ("" = that of --like)
## --card 1: a ball of neutral paint (albedo 0.8) before the camera, 2.5 m off and to the left: what this water and its light do to white
func _card() -> void:
	if card != null: card.queue_free()
	var sh := Shader.new(); sh.code = """shader_type spatial;
#include "res://look/plain_body_light.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
void vertex() { bl_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; PORT_VIEW(bl_pos); }
void fragment() { ALBEDO = vec3(0.8); ROUGHNESS = 1.0; SPECULAR = 0.0; bl_fr = body_fill(bl_pos, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz)); ALBEDO *= bl_fr; }"""
	var m := ShaderMaterial.new(); m.shader = sh; var b := SphereMesh.new(); b.radius = 0.25; b.height = 0.5; b.material = m; card = MeshInstance3D.new(); card.mesh = b; root.add_child(card)
	var lad := Shader.new(); lad.code = "shader_type spatial;\nrender_mode unshaded, fog_disabled;\n#include \"res://look/water_physics.gdshaderinc\"\nuniform float k;\nvoid fragment() { ALBEDO = vec3(k); }"
	for i in 12: var q := MeshInstance3D.new(); var lm := ShaderMaterial.new(); lm.shader = lad; lm.set_shader_parameter("k", pow(2.0, 2.0 - float(i))); var qm := QuadMesh.new(); qm.size = Vector2(0.11, 0.2); qm.material = lm; q.mesh = qm; card.add_child(q); q.position = Vector3(-1.5 + 0.12 * i, 1.9, 0.0)
	card.global_transform = cam.global_transform * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.4), Vector3(-0.88, -0.24, -1.2))

func _school() -> void:
	s = FishSchool.new() if old else Crowd.new(); s.species_id = a["--species"]; s.count = int(a["--n"]); s.seed_ = int(a["--seed"]); s.body_m = float(a["--body"]); s.home_radius_m = float(a["--r"]); s.position = c + v3["--off"]; load("res://adapters/godot/school_shade.gd").stops = Vector2(v3["--stops"].x, v3["--stops"].y)
	var bl: float = s.body_m if s.body_m > 0.0 else float(load("res://fish/creature_school_mesh.gd").load_species(load("res://fish/creature_school_mesh.gd").styled_id(Crowd.Species.params(s.species_id).asset), {}).bl_m); var mid := c.y - wr.floor_y
	var set_ := {"depth_lo": (mid - float(a["--high"])) / bl, "depth_hi": (mid + float(a["--high"])) / bl}; set_.merge(JSON.parse_string(a["--set"]), true); s.overrides = set_
	if float(a["--ring"]) > 0.0: var way := PackedVector3Array(); for k in 16: way.append(c + (Vector3(-float(a["--ring"]), 0, 0) if a["--past"] == "1" else Vector3.ZERO) + Vector3(cos(TAU * k / 16.0), 0.25 * sin(TAU * k / 8.0), sin(TAU * k / 16.0)) * float(a["--ring"])); s.path = way
	if old: s.threaded = false; s.home = c; s.position = Vector3.ZERO
	else: s.floor_y = -float(a["--floor"]); s.surf_y = wr.water.level
	s.actors = [{"pos": cam.position, "vel": Vector3.ZERO, "radius": 0.3, "kind": "player"}]; root.add_child(s)
	if a["--card"] == "1": _card()
	elif card != null: card.queue_free(); card = null
	if not old:      # (numbers of the fish's coat for this picture alone, every level alike: what a fault in the skin comes from)
		_coat()

func _coat() -> void:
	var k: Dictionary = JSON.parse_string(a["--skin"]); var body := load("res://fish/creature_school_mesh.gd")
	for m in s.asset.meshes: for q in body.materials(m): for w in k: q.set_shader_parameter(w, k[w] if not k[w] is Array else Vector4(k[w][0], k[w][1], k[w][2], k[w][3]))

## --water '{"silt": 3}': numbers of the water for this picture alone
## --off x y z: the school's home so far from her (0 = all round her); --sun '{"turn": 90}': numbers of the sun; --stops a b 0: how much of the sun and of the soft light a fish takes (adapters/godot/school_shade.gd)
## --skin '{"irid": 0}': numbers of the fish's coat for this picture alone
## --past 1: the ring goes through her place (toward +z there), so the school streams past her on both sides
## --live words may hold "--same": 1 = nothing moves, only the coat (--skin) changes: before and after on the very same fish
## --live N: after the pictures it waits N s for DIR/next.json, {"--n": "5000", ...}: the same words again, other values, without starting anew (the first picture takes a minute of building programs, the next seconds)
func _more() -> bool:
	var f: String = a["--out"] + "/next.json"; var t0 := Time.get_ticks_msec()
	while not FileAccess.file_exists(f):
		if Time.get_ticks_msec() - t0 >= 1000 * int(a["--live"]): return false
		OS.delay_msec(100)
	OS.delay_msec(100); var got: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(f)); DirAccess.remove_absolute(f)
	for k in got:
		if v3.has(k): v3[k] = Vector3(got[k][0], got[k][1], got[k][2])
		elif k == "--old": old = got[k]
		else: a[k] = JSON.stringify(got[k]) if got[k] is Dictionary else str(got[k])
	if got.has("--same"): _coat(); at = [t]; shots = 0; held = 1; return true      # (the same fish in the same pose in another coat: needs --hold 1)
	c = Vector3(0, wr.water.level - float(a["--down"]), 0); _sky(); if rig != null and got.has("--down"): rig.free(); rig = null; clock = 0.0; _her()
	_light(); s.free(); cam.fov = float(a["--fov"]); cam.look_at_from_position(c + v3["--eye"], c + v3["--eye"] + v3["--to"]); at = Array(a["--at"].split(",")).map(func(q): return float(q)); held = -1; shots = 0; go = false; t = 0.0; _school(); return true

## --mood NAME: a sky of world_dress/sky/moods.json with its own hour (grey day, late sun); "" = the plain sky at --hour
func _sky() -> void:
	wr.set_sky_mood(a["--mood"]); if a["--mood"] == "": wr.hours = float(a["--hour"])

func _process(d: float) -> bool:
	n += 1; if n == 2: _sky(); _school()
	if n == 2 and a["--her"] != "": _her()
	if n < 3: return false
	_eye()
	wr.apply(cam.position.y)
	if not old and not s._on: return false
	if held < 0: _swim(at[0]); held = 0; return false      # (the chip's steps are 30 a second of theirs, whatever the picture's)
	held += 1; go = held > 1
	if a["--hold"] == "1" and not old: s.paused = held > 1      # (nobody moves while the picture is gathered: what is still dotted then is not the motion's fault)
	if float(a["--film"]) > 0.0 and held > 8:
		root.get_texture().get_image().save_jpg("%s/%s_f%04d.jpg" % [a["--out"], a["--name"], frame], float(a["--quality"])); frame += 1
		if frame % 30 == 1: print("WALL film ", frame, " ", Time.get_ticks_msec() / 1000, " s  levels ", s.levels if not old else "", " her ", was, " ", vel.length())
		return frame >= 30.0 * float(a["--film"])
	if held < 16: return false      # (FSR gathers its picture over some of them)
	root.get_texture().get_image().save_png("%s/%s_%03d.png" % [a["--out"], a["--name"], int(t)]); shots += 1; held = 0
	if not old and shots == 1: print("WALL set sun ", ReefCell.sun_way, " ", s.sim.p.depth_lo, " ", s.sim.p.depth_hi, " bl ", s.body_m, " origin ", s.sim.origin, " floor ", s.sim.floor_y, " surf ", s.sim.surf_y)
	if not old: print("WALL ", a["--name"], " ", int(t), " s  ", s.numbers, "  levels ", s.levels, "  script %.2f ms" % s.ms); _plan()
	if shots >= at.size(): return not _more()
	_swim(at[shots]); return false

func _swim(to: float) -> void:
	var t0 := Time.get_ticks_usec(); var steps := roundi((to - t) * 30.0)
	if old:
		for k in steps: s.advance(1.0 / 30.0, false)
		print("WALL today's school: %.2f ms of the processor a step" % ((Time.get_ticks_usec() - t0) / 1000.0 / maxi(steps, 1)))
	else: s.settle(to - t)
	t = to

## the school from above and from the side, a dot a fish, 1 m = 20 px, her in the middle; and how full each eighth of the circle round her is
func _plan() -> void:
	if old: print("WALL round her: today's"); return
	var f: PackedFloat32Array = s.rd.buffer_get_data(s.sim.newest()).to_float32_array(); var im := Image.create(800, 400, false, Image.FORMAT_RGB8); im.fill(Color(0, 0, 0.1)); var round_ := PackedInt32Array(); round_.resize(8); var near := 1e9
	for i in s.count:
		var x: Vector3 = Vector3(f[28 * i], f[28 * i + 1], f[28 * i + 2]) * s.body_m; near = minf(near, x.length()); round_[int(fposmod(atan2(x.z, x.x), TAU) / TAU * 7.999)] += 1
		for q: Vector2i in [Vector2i(200 + int(x.x * 20), 200 + int(x.z * 20)), Vector2i(600 + int(x.x * 20), 200 - int(x.y * 20))]: if Rect2i(0 if q.x < 400 else 400, 0, 400, 400).has_point(q): im.set_pixelv(q, Color.WHITE)
	for q in [200, 600]: im.fill_rect(Rect2i(q - 2, 198, 5, 5), Color.RED)
	var po: PackedFloat32Array = s.rd.buffer_get_data(s._buf[4]).to_float32_array(); var steep := PackedInt32Array(); steep.resize(6); var roll := steep.duplicate(); var bent := steep.duplicate()      # every fish's nose over or under level, its roll and its bend, in steps of 15 degrees (bend: .1)
	for i in s.count: steep[mini(int(rad_to_deg(absf(asin(clampf(po[16 * i + 1], -1, 1)))) / 15.0), 5)] += 1; roll[mini(int(rad_to_deg(absf(po[16 * i + 3])) / 15.0), 5)] += 1; bent[mini(int(absf(po[16 * i + 6]) / 0.1), 5)] += 1
	print("WALL steep ", steep, "  roll ", roll, "  bend ", bent)
	im.save_png("%s/%s_%03d_plan.png" % [a["--out"], a["--name"], int(t)]); print("WALL round her ", round_, "  nearest %.2f m" % near)
