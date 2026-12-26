## Who sees a school's fish (adapters/godot/school_node.gd), headless: the eye's camera, the water's mirror (SeaMirror) and the map of the soft shadows
## (MoverShade) must each see every fish once. From 14 to 23 Dec 2026 the eye saw each near fish twice: the shadow-only copy, told to cast no shadow, was drawn.
##   C1 both maps there: each camera sees every fish once, the maps see the simple fish (fish/far_mesh.gd)
##   C2 SeaMirror.LIGHT off (AO_MIRROR_LIGHT=0): every fish once as well, by its own levels
##   C3 no mirror in the scene: as C2 (the eye's camera would see the maps' copies, so there may be none)
##   C4 the simple fish of every export: under 200 triangles, as long, as high and as wide as the level it is made from, within 12 %
##   C5 a fish keeps its place in the list while it stays in view, whoever leaves: Godot tells TAA where each PLACE was a frame ago (--pack fills the list
##      anew every frame, as until 23 Dec 2026: must fail), and the empty places left stay under Slots.SPARE triangles
##   C6 far off every fish is one of the two simple ones, each seen once, none left behind in the finer levels
##   C7 which of the simple ones, held 10 % either way; AO_FISH_FAR=0 = never
##   C8 the sea floor map's cameras see no fish of a school, in any of its copies: from 23 to 25 Dec 2026 they saw the maps' copy, and the school was stamped into the bare floor as dark specks that
##      stained the sand round it (planted: a camera that sees the soft shadows' layer finds them all)
##   godot --headless --path . --script res://tests/test_school_maps.gd [-- --fault | --pack] (with a screen it also reads that empty places have no size)     --fault draws the shadow copy as before: C2 and C3 must fail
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
		var k: int = c.multimesh.visible_instance_count; var p: int = (s._mm + s._far).find(c) if s._mm.size() > 3 else [s._mm[0], s._mm[1], s._mm[2], null, s._far[0], s._far[1]].find(c)
		if DisplayServer.get_name() != "headless":      # (without a screen Godot keeps no transforms to read back)
			for q in k: fish += int(c.multimesh.get_instance_transform(q).basis.x.length() > 1e-3)      # an empty place is a fish of no size
		else: fish += s._place[p].fish if p >= 0 else k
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

func _places() -> void:
	SeaMirror.LIGHT = true
	var a: Array = await _scene(true); var s: FishSchool = a[1]; var cam: Camera3D = root.get_camera_3d()
	var pack := "--pack" in OS.get_cmdline_user_args(); var moved := 0; var kept := 0; var spare := 0; var few := N; var far := 0; var once := true
	for f in 90:
		var was := []; for i in N: was.append([s._shown[i], s._place[s._shown[i]].of[i] if s._shown[i] >= 0 else -1])
		if pack: for p in s._place: p.of.fill(-1); p.who.fill(-1); p.top = 0
		cam.position = Vector3(0, -2, 5.0 if f < 60 else 60.0); cam.rotation.y = 0.9 * sin(f * 0.21) if f < 60 else 0.0
		await process_frame
		var seen := 0; for i in N: seen += int(s._shown[i] >= 0)
		if f < 60: few = mini(few, seen)
		once = once and _seen(s, a[2])[0] == seen
		for i in N: if s._shown[i] >= 0 and s._shown[i] == was[i][0]: kept += 1; moved += int(s._place[s._shown[i]].of[i] != was[i][1])
		for q in 6: spare = maxi(spare, (s._place[q].top - s._place[q].fish) - s._place[q].most)
	for i in N: far += int(s._shown[i] >= 4)
	_say("C5", moved == 0 and kept > 100 and few < N and spare <= 1, "%d of %d fish that stayed changed places while the view swung (fewest in view %d); most empty places over the allowance %d" % [moved, kept, few, spare])
	var at := Vector2(45.0, 24.0); var got := [[60, -1], [44, -1], [44, 2], [40, 2], [44, 4], [46, 4], [23, 4], [21, 4], [23, 5], [25, 5], [10, -1], [10, 2]].map(func(q): return FishSchool.pick_far(q[0], q[1], at))
	_say("C7", got == [2, 4, 2, 4, 4, 2, 4, 5, 5, 4, 5, 5] and FishSchool.pick_far(5.0, -1, Vector2.ZERO) == 2, "a fish of 45 or 24 pixels does not flicker between two of them: %s" % [got])
	_say("C6", far == N and once, "%d of %d simple fish from 60 m; every fish in view drawn once: %s" % [far, N, once])
	a[0].free()

func _floor() -> void:
	SeaMirror.LIGHT = true; SeaFloorMap.UNDER_ON = true
	var a: Array = await _scene(true); var fm := SeaFloorMap.new(); var seen := fm._cams.map(func(c): return _seen(a[1], c.cull_mask)[0]); var planted: int = _seen(a[1], fm._cams[0].cull_mask | 1 << (MoverShade.SHADE_LAYER - 1))[0]
	_say("C8", seen == [0, 0, 0] and planted == N, "the floor map's three cameras see %s fish of a school; planted, one that sees the soft shadows' layer: %d" % [seen, planted])
	fm.free(); a[0].free()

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
	await _floor(); await _places()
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
