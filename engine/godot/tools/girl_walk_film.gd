## Girl walk film 0.1.0 (25 Dec 2026): recorded or ready-made walks on the finished girl, on dry flat ground, to put beside her own walk.
##   WHO=own | a file made by tools/mocap (path without its ending: PATH.json + PATH.bin)   CAM=q|side|back|front|side_far|back_far (room for a jump)   FOLLOW=1 the camera goes along with her, for a file with turns   FROM TO s   LEAD s she stands before the course begins   EVERY OUT W HH as tools/girl_film.gd
## Run: GALLIVM_PERF=no_aos_sampling AO_GIRL_BODY=girl AO_MOVER_SHADE=0 WHO=own OUT=/tmp/g xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 24 -s res://tools/girl_walk_film.gd
extends "res://tools/girl_film.gd"

const BASE := 4.4
const LAND := {"side_far": [Vector3(-4.3, 1.25, 0), Vector3(0, 0.98, 0), 34.0], "back_far": [Vector3(0.7, 2.3, 3.7), Vector3(0, 0.95, 0), 36.0], "q": [Vector3(-2.3, 1.15, -2.3), Vector3(0, 0.80, 0), 36.0], "side": [Vector3(-3.3, 0.95, 0), Vector3(0, 0.72, 0), 34.0], "back": [Vector3(0.5, 1.85, 3.1), Vector3(0, 0.80, 0), 36.0], "front": [Vector3(0.3, 1.0, -3.2), Vector3(0, 0.72, 0), 34.0], "hip_q": [Vector3(-1.5, 0.85, -1.5), Vector3(0, 0.72, 0), 30.0], "hip_side": [Vector3(-2.1, 0.80, 0), Vector3(0, 0.72, 0), 30.0],
	"hip_right": [Vector3(2.1, 0.80, 0), Vector3(0, 0.72, 0), 30.0], "hip_front": [Vector3(0, 0.80, -2.1), Vector3(0, 0.72, 0), 30.0], "hip_back": [Vector3(0.5, 1.5, 1.8), Vector3(0, 0.75, 0), 30.0]}
var doll: Node3D; var bones: Array = []; var data: PackedFloat32Array; var frames := 0; var fps := 60.0; var turns: Array = []; var sun: DirectionalLight3D; var high := NAN

func _box(at: Vector3, size: Vector3, tint: Vector3, tip := 0.0) -> void:
	var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = size; cs.shape = bx; b.add_child(cs); b.position = at; b.rotation.x = tip; root.add_child(b)
	var mi := MeshInstance3D.new(); var m := BoxMesh.new(); m.size = size; mi.mesh = m; var sm := StandardMaterial3D.new(); sm.albedo_color = Color(tint.x, tint.y, tint.z); sm.roughness = 0.95; mi.material_override = sm; b.add_child(mi)

func _initialize() -> void:
	super._initialize()
	for n in root.get_children(): if n is MeshInstance3D and (n as MeshInstance3D).mesh is PlaneMesh: (n as Node3D).visible = false
	_box(Vector3(0, BASE - 0.5, 0), Vector3(60, 1, 80), Vector3(0.52, 0.47, 0.38))
	for i in 30: _box(Vector3(0, BASE + 0.0, -14.5 + i), Vector3(30, 0.004, 0.03), Vector3(0.40, 0.36, 0.29))      # a line a metre: a sliding foot shows
	if _env("GROUND", "") != "": _hill(_env("GROUND", "") == "slope")
	sun = DirectionalLight3D.new(); sun.rotation = Vector3(-0.7, 0.5 if _env("CAM", "q") .begins_with("back") else 3.6, 0); sun.light_energy = 1.2; sun.shadow_enabled = true; root.add_child(sun)
	rig.queue_free(); rig = ActorRig.new(); root.add_child(rig); rig.spawn(Vector3(0, BASE + 0.05, 8), false)
	var who := _env("WHO", "own")
	if who != "own":
		doll = load("res://adapters/godot/girl_model.gd").new(); root.add_child(doll); rig.visible = false
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(who + ".json")); bones = d.bones; frames = int(d.frames); fps = float(d.fps); turns = d.get("yaw", [])
		data = FileAccess.get_file_as_bytes(who + ".bin").to_float32_array()

## GROUND=stairs: six steps up (17 cm, 30 deep), a landing, a slope of 18 deg down. GROUND=slope: the same hill from the other side.
func _hill(back: bool) -> void:
	var z := 5.6; var n := 6; var h := 0.17; var deep := 0.30; var top := n * h; var run := top / tan(deg_to_rad(18.0)); var land := 1.5; var a := Vector3(0.60, 0.54, 0.44); var b := Vector3(0.50, 0.45, 0.36)
	var zs := z - run - land if back else z      # where the stairs' foot or head is
	for i in n:
		var hh := h * (i + 1); var mid := zs - deep * ((n - 1 - i) if back else i) - deep * 0.5
		_box(Vector3(0, BASE + hh * 0.5, mid), Vector3(3, hh, deep), a if i % 2 == 0 else b)
	var lz := z - run - land * 0.5 if back else z - deep * n - land * 0.5
	_box(Vector3(0, BASE + top * 0.5, lz), Vector3(3, top, land), a)
	var len := Vector2(run, top).length(); var tip := deg_to_rad(18.0) * (1.0 if back else -1.0); var rz := z - run * 0.5 if back else z - deep * n - land - run * 0.5
	var up := Vector3(0, cos(tip), sin(tip))
	_box(Vector3(0, BASE + top * 0.5, rz) - up * 0.2, Vector3(3, 0.4, len), b, tip)

func _input_at(s0: float):      # STICK=1 straight on; COURSE=1 stand, walk, turn, stop, run, stop (10 s): tools/mocap's trial of the recordings goes the same way
	var s := s0 - float(_env("LEAD", "0")); var k = Packet.new()
	if _env("COURSE", "") == "1":
		if s > 3.5 and s < 5.0: yaw += 1.2 / 60.0
		k.move = Vector2(0, 1.0 if (s > 0.5 and s < 5.0) or (s > 6.3 and s < 9.0) else 0.0); k.thrust = 1.0 if s > 6.3 and s < 9.0 else 0.0
	elif _env("GO", "") != "":      # GO="0.5:-90,2:90,4:-"  from second 0.5 the stick to compass -90 (0 = away from the camera, turning left), at 4 let go; "0r" runs. JUMP="2.2,5" jumps then
		var go := "-"
		for e in _env("GO", "").split(",", false): if s >= float(e.get_slice(":", 0)): go = e.get_slice(":", 1)
		if go.ends_with("r"): k.thrust = 1.0; go = go.trim_suffix("r")
		for e in _env("JUMP", "").split(",", false): if s >= float(e) and s < float(e) + 0.05: k.jump_pressed = true
		if go != "-": k.move = Vector2(-sin(deg_to_rad(float(go))), cos(deg_to_rad(float(go))))
	elif s > 0.5: k.move = Vector2(0, float(_env("STICK", "1")))
	k.cam_yaw = yaw
	return k

func _xf(f: int, b: int) -> Transform3D:
	var o := (f * bones.size() + b) * 12
	return Transform3D(Basis(Vector3(data[o + 3], data[o + 4], data[o + 5]), Vector3(data[o + 6], data[o + 7], data[o + 8]), Vector3(data[o + 9], data[o + 10], data[o + 11])), Vector3(data[o], data[o + 1], data[o + 2]))

func _process(d: float) -> bool:
	for m in root.find_children("*film*", "", true, false): if m is Node3D: (m as Node3D).visible = false      # the clear film before her face is the look's own work
	if doll != null and wait <= 0:
		var x := clampf(t * fps, 0, frames - 1.001); var f := int(x); var p := {}; var at := Transform3D(Basis.IDENTITY, Vector3(0, BASE + 0.002, 8))
		for b in bones.size(): p[bones[b]] = at * _xf(f, b).interpolate_with(_xf(f + 1, b), x - f)
		p["lid_l"] = p["lid_l"] * Transform3D(Basis(Vector3.RIGHT, doll.RIG.LID_OPEN)); p["lid_r"] = p["lid_r"] * Transform3D(Basis(Vector3.RIGHT, doll.RIG.LID_OPEN))
		doll.apply(p)
	return super._process(d)

func _aim(_v: String, at: Vector3, _turn: float) -> void:
	var c: Array = LAND[_env("CAM", "q")]; var o := at
	if doll != null and frames > 0:
		var x := clampf(t * fps, 0, frames - 1.001); o = Vector3(0, 0, 8 + data[0 + 2] + (data[((frames - 1) * bones.size()) * 12 + 2] - data[2]) * x / (frames - 1))
	if doll != null and _env("FOLLOW", "") == "1":      # she goes where she likes: the camera keeps beside her hips (its own slow follow)
		var i := mini(int(t * fps), frames - 1) * bones.size() * 12; o = Vector3(data[i], 0, 8 + data[i + 2])
	elif _env("COURSE", "") != "1" and _env("GO", "") == "": o.x = 0.0
	if _env("GROUND", "") != "":      # the camera climbs with her, slowly
		var up := maxf(at.y - BASE, 0.0); high = up if is_nan(high) else lerpf(high, up, 0.12); o.y = BASE + high
	else: o.y = BASE
	var b := Basis(Vector3.UP, (float(turns[mini(int(t * fps), frames - 1)]) if doll != null and not turns.is_empty() else (yaw if _env("COURSE", "") == "1" else 0.0)))
	sun.rotation.y = (0.5 if _env("CAM", "q") .begins_with("back") else 3.6) + b.get_euler().y      # her lit side stays the camera's
	cam.look_at_from_position(o + b * (c[0] as Vector3), o + b * (c[1] as Vector3), Vector3.UP); wr.set_fov(c[2]); wr.apply(cam.global_position.y)
