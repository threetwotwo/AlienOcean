## Who sees a school's fish (adapters/godot/school_node.gd), headless: the eye's camera, the water's mirror (SeaMirror) and the map of the soft shadows
## (MoverShade) must each see every fish once. From 14 to 23 Dec 2026 the eye saw each near fish twice: the shadow-only copy, told to cast no shadow, was drawn.
##   C1 both maps there: each camera sees every fish once, the maps see the simple fish (fish/far_mesh.gd)
##   C2 SeaMirror.LIGHT off (AO_MIRROR_LIGHT=0): every fish once as well, by its own levels
##   C3 no mirror in the scene: as C2 (the eye's camera would see the maps' copies, so there may be none)
##   C4 the simple fish of every export: under 200 triangles, as long, as high and as wide as the level it is made from, within 12 %
##   godot --headless --path . --script res://tests/test_school_maps.gd [-- --fault]     --fault draws the shadow copy as before: C2 and C3 must fail
extends SceneTree

const CreatureMesh := preload("res://fish/creature_school_mesh.gd")
const FarFish := preload("res://fish/far_mesh.gd")
const N := 12
var bad := 0

func _say(id: String, ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", id, " ", what); if not ok: bad += 1

func _initialize() -> void: _go.call_deferred()

## how many fish a camera with this mask sees, and with how many triangles
func _seen(s: FishSchool, mask: int) -> Array:
	var fish := 0; var tris := 0
	for c in s.get_children():
		if not c is MultiMeshInstance3D or not c.visible or c.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or c.layers & mask == 0: continue
		var k: int = c.multimesh.visible_instance_count; fish += k
		for q in c.multimesh.mesh.get_surface_count(): tris += k * c.multimesh.mesh.surface_get_array_index_len(q) / 3
	return [fish, tris]

func _scene(mirror: bool) -> Array:
	var g := Node3D.new(); root.add_child(g)
	var l := DirectionalLight3D.new(); g.add_child(l)
	var cam := Camera3D.new(); g.add_child(cam); cam.position = Vector3(0, -2, 5); cam.fov = 90.0
	var s := FishSchool.new(); s.species_id = "trevally"; s.count = N; s.home = Vector3(0, -2, 0); s.position = s.home; g.add_child(s)
	var sh := MoverShade.new(l); g.add_child(sh)
	var mi: SeaMirror = null
	if mirror: mi = SeaMirror.new(); g.add_child(mi)
	for k in 6:
		if k % 4 == 0: SeaFloorMap._to_mover_layer(s)      # as a floor map does when it comes into the tree, before or after the levels went apart
		await process_frame
	if "--fault" in OS.get_cmdline_user_args(): s._shadow.visible = true
	return [g, s, cam.cull_mask, sh._cam.cull_mask, mi._cam.cull_mask if mi else 0]

func _go() -> void:
	root.size = Vector2i(1280, 720)
	for c in [["C1", true, true], ["C2", true, false], ["C3", false, true]]:
		SeaMirror.LIGHT = c[2]
		var a: Array = await _scene(c[1]); var s: FishSchool = a[1]
		var eye := _seen(s, a[2]); var shade := _seen(s, a[3]); var mir := _seen(s, a[4]) if c[1] else [eye[0], 0]
		var plain: bool = shade[1] < eye[1] / 3 and mir[1] < eye[1] / 3
		_say(c[0], eye[0] > N / 2 and shade[0] == eye[0] and mir[0] == eye[0] and eye[0] <= N and plain == (c[0] == "C1"),
			"fish seen by the eye %s, by the shade map %s, by the mirror %s (fish, triangles)" % [eye, shade, mir if c[1] else "none there"])
		a[0].free()
	var worst := 0.0; var most := 0; var names := 0; var who := ""
	for d in DirAccess.get_directories_at("res://assets/creatures"):
		if not CreatureMesh.available(d): continue
		var m: ArrayMesh = CreatureMesh.load_species(d).meshes[2]; var f := FarFish.of(m); var t := 0; names += 1
		for q in f.get_surface_count(): t += f.surface_get_array_index_len(q) / 3
		var x := m.get_aabb().size; var y := f.get_aabb().size; var off := maxf(absf(y.x / x.x - 1.0), maxf(absf(y.y / x.y - 1.0), absf(y.z / x.z - 1.0)))
		if off > worst: worst = off; who = d
		most = maxi(most, t)
	_say("C4", names > 0 and most < 200 and worst <= 0.12, "%d exports, at most %d triangles, size off by at most %.0f %% (%s)" % [names, most, worst * 100.0, who])
	print("SCHOOL MAPS ", "ALL GREEN" if bad == 0 else "%d FAILED" % bad); quit(1 if bad else 0)
