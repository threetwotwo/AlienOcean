## Fish close-ups 0.1.0 (fish thread, 22 Dec 2026): one fish at arm's length in the game's own water (blockout pool, noon), the way the school
## draws it (fish/creature_school_mesh.gd meshes and materials), so eye, mouth and head are judged where a swimmer sees them.
## Run: AO_STYLE=nemo xvfb-run -a godot --path . --rendering-driver vulkan --script res://tools/fish_close.gd -- OUT_DIR ID[,ID...] [W H] [VIEWS]
##   ID = a folder of assets/creatures, with "@0" to draw the plain level where the export has a near one (default: the nearest there is)
##   VIEWS (default side,q,front,half,far): side / q / front fill the frame with the head (about 0.5 m for a 52 cm fish);
##   half = the whole fish at about 0.8 m; far = the whole fish at 3 m.
##   AO_CLOSE_SET="name=value,name=value": shader values laid over the body's (one lever off or changed, for finding what draws a fault)
## Out: OUT_DIR/<id>_<view>.png
extends SceneTree

const CreatureMesh := preload("res://fish/creature_school_mesh.gd")
const VIEWS := {        # direction from the fish to the eye (x = ahead of it), distance in body lengths, aim along the body (0 = snout)
	"side": [Vector3(0.05, 0.02, 1), 0.42, 0.15], "q": [Vector3(0.75, 0.1, 0.72), 0.42, 0.12], "front": [Vector3(1, 0.04, 0.16), 0.42, 0.1],
	"half": [Vector3(0.45, 0.12, 0.9), 1.55, 0.48], "far": [Vector3(0.3, 0.1, 1), 6.0, 0.48], "below": [Vector3(0.5, -0.5, 0.7), 0.7, 0.15]}
const SETTLE := 48

var out := ""
var ids: PackedStringArray
var g: GameRoot
var cam: Camera3D
var jobs := []
var ji := -1
var hold := 0
var shown: MultiMeshInstance3D
var assets := {}

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]; ids = a[1].split(","); DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(int(a[2]) if a.size() > 2 else 1280, int(a[3]) if a.size() > 3 else 720)
	for id in ids:
		for v in (a[4].split(",") if a.size() > 4 else PackedStringArray(["side", "q", "front", "half", "far"])): jobs.append([id, v])
	g = GameRoot.new(); g.blockout = true; g.use_sea = true; g.blockout_station = "lagoon pool 2.4 m"
	root.add_child.call_deferred(g)
	g.ready.connect(func():
		cam = Camera3D.new(); cam.far = 400.0; cam.near = 0.02; g.add_child(cam); g.world_root.attach_camera(cam); cam.current = true; g.cam.current = false)

func _next() -> bool:
	ji += 1
	if ji >= jobs.size(): return false
	var id: String = jobs[ji][0]; var plain := id.ends_with("@0"); var key := id.trim_suffix("@0")
	if not assets.has(key): assets[key] = CreatureMesh.load_species(key)
	var s: Dictionary = assets[key]
	if s.is_empty(): push_error("no such fish: " + key); quit(2); return false
	if shown != null: shown.queue_free()
	var at: Vector3 = g.girl.body.global_position; at = Vector3(at.x + 3.0, g.world_root.water.level - 1.1, at.z + 3.0); var bl: float = s.bl_m
	shown = MultiMeshInstance3D.new(); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true
	mm.mesh = s.meshes[0 if plain or s.meshes.size() < 4 else 3]; mm.instance_count = 1; mm.set_instance_transform(0, Transform3D(Basis().scaled(Vector3.ONE * bl), at)); mm.set_instance_custom_data(0, Color(0, 0, 0, 0))
	for kv in OS.get_environment("AO_CLOSE_SET").split(",", false):
		for i in mm.mesh.get_surface_count():
			var sm = mm.mesh.surface_get_material(i)
			if sm is ShaderMaterial and sm.get_shader_parameter("silver") != null and float(sm.get_shader_parameter("silver")) > 0.0: sm.set_shader_parameter(kv.get_slice("=", 0), float(kv.get_slice("=", 1)))
	shown.multimesh = mm; shown.custom_aabb = AABB(at - Vector3.ONE, Vector3.ONE * 2.0); g.add_child(shown)
	var v: Array = VIEWS[jobs[ji][1]]; var aim := at + Vector3((0.5 - v[2]) * bl, 0, 0)
	g.world_root.set_fov(50.0); cam.look_at_from_position(aim + (v[0] as Vector3).normalized() * float(v[1]) * bl, aim, Vector3.UP); g.world_root.apply(cam.global_position.y)
	hold = SETTLE
	return true

func _process(_d: float) -> bool:
	if g == null or not g.ready_done or cam == null: return false
	if hold == 0:
		if ji >= 0: root.get_texture().get_image().save_png(out.path_join("%s_%s.png" % [String(jobs[ji][0]).replace("@", "_L"), jobs[ji][1]])); print("CLOSE ", jobs[ji])
		if not _next(): print("CLOSE DONE"); quit(0)
		return false
	hold -= 1
	return false
