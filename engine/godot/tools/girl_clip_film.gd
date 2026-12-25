## Girl clip film 0.1.0 (25 Dec 2026): a ready-made motion on the finished girl, to put beside her own. ONLY=own: her own swim (the player's stick); ONLY=clip: the same girl on the same way,
## moved by the clips of a library file; without ONLY both side by side (the clip's on her right). She swims, then lets go and hangs still. The clip's joints turn hers (each bone by the turn it makes from the library's rest pose, after her rest
## pose is lined up with it), so any humanoid library works: MAP names its bones.
##   LIB=file.glb (outside the repo)   FWD=Swim_Fwd_Loop IDLE=Swim_Idle_Loop   STOP=7 (s: she lets go)   the rest as tools/girl_film.gd (OUT W HH FROM TO EVERY CAM)
## Run: GALLIVM_PERF=no_aos_sampling AO_GIRL_BODY=girl LIB=/tmp/lib.glb OUT=/tmp/g xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 -s res://tools/girl_clip_film.gd
extends "res://tools/girl_film.gd"

const SIDE_M := 1.15
const MAP := {"pelvis": "hips", "spine_01": "spine001", "spine_02": "spine002", "spine_03": "spine003", "neck_lower": "neck", "neck_upper": "neck", "head": "head", "clavicle": "shoulder", "upperarm": "upper_arm", "lowerarm": "forearm",
	"hand": "hand", "thigh": "thigh", "calf": "shin", "foot": "foot", "ball": "toe"}
const UP := {"spine_01": "pelvis", "spine_02": "spine_01", "spine_03": "spine_02", "neck_lower": "spine_03", "neck_upper": "neck_lower", "head": "neck_upper", "clavicle": "spine_03", "upperarm": "clavicle", "lowerarm": "upperarm", "hand": "lowerarm",
	"thigh": "pelvis", "calf": "thigh", "foot": "calf", "ball": "foot"}
const AIM := {"pelvis": "spine_01", "spine_01": "spine_02", "spine_02": "spine_03", "spine_03": "neck_lower", "neck_lower": "head", "neck_upper": "head", "clavicle": "upperarm", "upperarm": "lowerarm", "lowerarm": "hand", "hand": "middle_01", "thigh": "calf", "calf": "foot", "foot": "ball"}
var doll: Node3D; var lib: Node; var sk: Skeleton3D; var player: AnimationPlayer
var chain: Array = []      # [bone, parent, library bone index, its rest turn (inverse), line-up]
var turn_ := Basis(Vector3.UP, PI); var root_rest := Vector3.ZERO; var tall := 1.0

func _split(b: String) -> Array: return [b.left(-2), b.right(2)] if b.ends_with("_l") or b.ends_with("_r") else [b, ""]
func _plain(s: String) -> String: return s.to_lower().replace("def-", "").replace("def_", "").replace(".", "").replace("_", "")
func _lib_bone(b: String) -> int:
	var q := _split(b); var n: String = q[0]
	var want := str(MAP.get(n, n if not n[-1].is_valid_int() else ("" if n.begins_with("thumb") else "f_") + n)) + (q[1] as String).replace("_", "")
	for i in sk.get_bone_count(): if _plain(sk.get_bone_name(i)) == _plain(want): return i
	return -1
func _global(i: int) -> Transform3D: return Transform3D(turn_, Vector3.ZERO) * sk.global_transform * sk.get_bone_global_pose(i)

func _initialize() -> void:
	super._initialize()
	doll = load("res://adapters/godot/girl_model.gd").new(); root.add_child(doll)
	var d := GLTFDocument.new(); var st := GLTFState.new(); d.append_from_file(OS.get_environment("LIB"), st); lib = d.generate_scene(st); root.add_child(lib); lib.visible = false
	sk = lib.find_children("*", "Skeleton3D", true, false)[0]; player = lib.find_children("*", "AnimationPlayer", true, false)[0]; player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL

func _bind() -> void:
	sk.reset_bone_poses(); var rest: Dictionary = doll.rest; var at := {}
	for b: String in doll.BONES: at[b] = _lib_bone(b)
	for b: String in doll.BONES:
		var i: int = at[b]; if i < 0: continue
		var q := _split(b); var n: String = q[0]; var up: String = UP.get(n, ""); var to: String = AIM.get(n, "")
		if n[-1].is_valid_int() and not UP.has(n) and n != "pelvis":      # a finger joint
			var k := int(n.right(1)); up = "hand" if k == 1 else n.left(-1) + str(k - 1); to = n.left(-1) + str(k + 1)
		var parent: String = up + q[1] if up != "" and rest.has(up + q[1]) else up; var next: String = to + q[1] if to != "" and rest.has(to + q[1]) else to
		var line := Quaternion.IDENTITY
		if next != "" and rest.has(next) and at.get(next, -1) >= 0:
			line = Quaternion(((rest[next] as Transform3D).origin - (rest[b] as Transform3D).origin).normalized(), (_global(at[next]).origin - _global(i).origin).normalized())
		else:
			for c in chain: if c[0] == parent: line = c[4]
		chain.append([b, parent, i, _global(i).basis.orthonormalized().inverse(), line])
	var deep := {}
	for c in chain: deep[c[0]] = _deep(c[0])
	chain.sort_custom(func(a, b): return deep[a[0]] < deep[b[0]])      # parents first
	root_rest = _global(at["pelvis"]).origin; tall = (rest["pelvis"] as Transform3D).origin.distance_to((rest["foot_l"] as Transform3D).origin) / root_rest.distance_to(_global(at["foot_l"]).origin)
	print("CLIP bones ", chain.size(), " of ", doll.BONES.size(), " left at ", _global(at["hand_l"]).origin.x, " hers ", (rest["hand_l"] as Transform3D).origin.x, " size ", tall, " unmatched ", doll.BONES.filter(func(b): return at[b] < 0))
func _deep(b: String) -> int:
	var k := 0; var p := b
	while p != "" and k < 20:
		var f := ""
		for c in chain: if c[0] == p: f = c[1]
		p = f; k += 1
	return k

func _clip(name_: String, s: float) -> Dictionary:
	player.play(name_); player.seek(fmod(s, player.get_animation(name_).length), true); player.advance(0.0)
	var out := {}
	for c in chain: out[c[0]] = (_global(c[2]).basis.orthonormalized() * c[3] * Basis(c[4])).get_rotation_quaternion()
	out["_at"] = (_global(chain[0][2]).origin - root_rest) * tall
	return out

func _physics_process(dt: float) -> bool:
	var r := super._physics_process(dt)
	if wait > 0 or rig.pose.is_empty(): return r
	if chain.is_empty(): _bind()
	var a := _clip(_env("FWD", "Swim_Fwd_Loop"), t); var b := _clip(_env("IDLE", "Swim_Idle_Loop"), t); var stop := float(_env("STOP", "7"))
	var k := (1.0 - smoothstep(0.8, 1.8, t)) + smoothstep(stop, stop + 1.0, t); var yaw_b := Basis(Vector3.UP, rig.body.motor.facing_yaw)
	var hips: Vector3 = rig.pose.pelvisMat.origin + yaw_b * Vector3(SIDE_M, 0, 0); var g := {}; var rest: Dictionary = doll.rest
	for c in chain:
		var q := yaw_b.get_rotation_quaternion() * (a[c[0]] as Quaternion).slerp(b[c[0]], k); var rb: Transform3D = rest[c[0]]
		var o: Vector3 = hips if c[1] == "" else (g[c[1]] as Transform3D) * ((rest[c[1]] as Transform3D).affine_inverse() * rb.origin)
		g[c[0]] = Transform3D(Basis(q) * rb.basis, o)
	for e in ["eye_l", "eye_r", "lid_l", "lid_r", "jaw"]:
		g[e] = (g["head"] as Transform3D) * (rest["head"] as Transform3D).affine_inverse() * (rest[e] as Transform3D)
		if e.begins_with("lid"): g[e] = g[e] * Transform3D(Basis(Vector3.RIGHT, doll.RIG.LID_OPEN))
	doll.apply(g); doll.visible = _env("ONLY", "") != "own"; rig.visible = _env("ONLY", "") != "clip"
	return r

func _input_at(s: float):
	var k = Packet.new(); k.cam_yaw = yaw
	if s > 0.8 and s < float(_env("STOP", "7")): k.move = Vector2(0, 0.8)
	return k

func _aim(_v: String, at: Vector3, turn: float) -> void:      # from ahead and beside: both of them, or one large
	var one := _env("ONLY", ""); var b := Basis(Vector3.UP, turn); var a := deg_to_rad(float(_env("ANGLE", "38" if one == "" else "62"))); var far := 3.6 if one == "" else 2.95
	var c := at + Vector3(0, 0.90, 0) + b * Vector3(SIDE_M * {"": 0.5, "own": 0.0, "clip": 1.0}[one], 0, 0)
	cam.look_at_from_position(c + b * Vector3(-sin(a), 0.12, -cos(a)) * far, c, Vector3.UP); wr.set_fov(40.0); wr.apply(cam.global_position.y)
