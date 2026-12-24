## Headless test for world_dress/dress_cell.gd (Dress the lagoon thread). Run: godot --headless --path . --script res://tests/test_dress_cell.gd
## Builds tiny synthetic pieces (a 1 m rock with one hull, a soft grass tile) and a floor 0.3 m below y=0, then checks:
## D1 every rock/coral item has blocking collision, grass is soft (Area3D) only; D2 every item is seated on the floor (rock base within
## 1 mm of the ground, grass tile's lowest point 1.5 cm into it); D3 the keep-clear volume is empty; D4 the key frame -> Godot axis map;
## D6 a "seat": "hard" coral rests on the rock under it (key frame v7 seat_z), a plain one on the sand.
## D7 the manifest's `schools` (v8 life): an entry with path/count/size/species/tether/anchor becomes that GameRoot school config
## (every point through to_world, a path school's home on its path); a manifest without `schools` -> TestLevel's fixed homes.
## D8 the sediment skirt's sand height is written to pieces that stand on sand only, never to a coral on a rock.
## D9 a piece drawn with a normal map gets real tangents (along its UVs) when its file has none; the same load without asking must fail.
## Planted fault: a keep-clear volume moved onto the rock must be REPORTED (proves D3 can fail).
extends SceneTree

const DIR := "user://dress_test"
var fails := 0

func check(name: String, ok: bool, info := "") -> void:
	print("%s  %s %s" % ["PASS" if ok else "FAIL", name, info]); if not ok: fails += 1

func _box_mesh(size: Vector3, off := Vector3.ZERO) -> ArrayMesh:
	var bm := BoxMesh.new(); bm.size = size
	var arr := bm.get_mesh_arrays(); var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in v.size(): v[i] += off
	arr[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m

func _write(name: String, parts: Dictionary) -> void:
	var root := Node3D.new(); root.name = name
	for n in parts:
		var mi := MeshInstance3D.new(); mi.name = n; mi.mesh = parts[n]; root.add_child(mi); mi.owner = root
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	doc.append_from_scene(root, st); doc.write_to_filesystem(st, ProjectSettings.globalize_path(DIR).path_join(name + ".glb")); root.free()

func _init():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	_write("SB_t_rock", {"SB_t_rock": _box_mesh(Vector3(1, 1, 1), Vector3(0, 0.5, 0)), "SB_t_rock_COL_00": _box_mesh(Vector3(1, 1, 1), Vector3(0, 0.5, 0))})
	_write("t_coral", {"t_coral": _box_mesh(Vector3(0.2, 0.2, 0.2), Vector3(0, 0.1, 0)), "t_coral_COL_00": _box_mesh(Vector3(0.2, 0.2, 0.2), Vector3(0, 0.1, 0))})
	_write("t_LG_seagrass", {"t_LG_seagrass": _box_mesh(Vector3(2, 0.3, 2), Vector3(5, 2.4, 0))})   # a tile far from its origin, 2.25 m up (as slice v24)
	var man := {"name": "t", "anchor": {"x": 10.0, "z": -4.0, "yaw_deg": 90.0}, "items": [
		{"p": "SB_t_rock", "at": [0.0, 3.0, 0.0], "rot": 0.0}, {"p": "t_LG_seagrass", "at": [0.0, 0.0, 0.0], "keep": 1},
		{"p": "t_coral", "at": [0.0, 3.0, -0.04], "seat": "hard"}, {"p": "t_coral", "at": [0.2, 3.0, 0.0]},
		{"p": "t_coral", "at": [4.0, 3.0, -0.04], "seat": "hard"}, {"p": "SB_t_rock", "at": [4.0, 3.0, 0.0], "rot": 0.0}],   # D6b: colony listed BEFORE its rock (lagoon_v8 knolls)
		"keep_clear": [{"what": "school", "at": [0.0, 3.0, 2.5], "size": [0.5, 0.5, 0.4]}], "cams": {"k": {"at": [0.0, -2.0, 1.05], "look": [0.0, 3.0, 0.58], "vfov": 44}}}
	var f := FileAccess.open(DIR + "/t.json", FileAccess.WRITE); f.store_string(JSON.stringify(man)); f.close()
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _run():
	var floor := StaticBody3D.new(); floor.name = "t_floor"; var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(200, 1, 200)
	cs.shape = bx; cs.position = Vector3(0, -0.8, 0); floor.add_child(cs); root.add_child(floor)   # ground top at y = -0.3
	var d := DressCell.new(); root.add_child(d); d.setup(DIR + "/t.json", ProjectSettings.globalize_path(DIR)); d.build()
	check("D4 axis map", DressCell.kf([1.0, 2.0, 3.0]).is_equal_approx(Vector3(1, 3, -2)))
	check("D1 pieces found", d.stats.missing.is_empty() and d.stats.items == 6, str(d.stats))
	var rock: Node3D = d.items[0].node; var grass: Node3D = d.items[1].node
	check("D1 rock blocks", rock.get_node("Body") is StaticBody3D and rock.get_node("Body").get_child_count() == 1 and d.stats.hulls == 5)
	check("D1 grass soft", grass.get_node("Body") is Area3D and d.stats.soft == 1)
	await physics_frame; await physics_frame
	var space := root.get_world_3d().direct_space_state
	var rep := d.seat(space)
	check("D2 all seated", rep.seated == 6 and rep.no_ground == 0, str(rep))
	check("D2 rock base on ground", absf(rock.global_position.y - (-0.3)) < 0.001, str(rock.global_position.y))
	check("D2 grass roots 1.5 cm in", absf(d._aabb_world(grass).position.y - (-0.315)) < 0.002, str(d._aabb_world(grass).position.y))
	check("D6 hard coral on the rock", absf(d.items[2].node.global_position.y - (-0.3 + 1.0 - 0.04)) < 0.001, str(d.items[2].node.global_position.y))
	var sandy := []
	for it in d.items:
		var mi: MeshInstance3D = it.node.find_children("*", "MeshInstance3D", false, false)[0]
		var y = mi.get_instance_shader_parameter("seat_y"); sandy.append(y != null and float(y) > -9999.0)   # -10000 = the shader's own "no sand"
	check("D8 sand settles on the pieces that stand on sand, not on corals on rock", sandy == [true, false, false, true, false, true], str(sandy))
	check("D6b hard coral listed before its rock rests on the seated rock", absf(d.items[4].node.global_position.y - (-0.3 + 1.0 - 0.04)) < 0.001, str(d.items[4].node.global_position.y))
	check("D6 plain coral on the sand", absf(d.items[3].node.global_position.y - (-0.3)) < 0.001, str(d.items[3].node.global_position.y))
	var kc: Array = d.cam("k")
	check("D5 camera over the sand", absf(kc[0].y - (-0.3 + 1.05)) < 0.001 and absf(kc[1].y - (-0.3 + 0.58)) < 0.001, str(kc))
	await physics_frame
	check("D3 keep-clear empty", d.keep_clear_report(space).is_empty(), str(d.keep_clear_report(space)))
	d.manifest.keep_clear[0].at = [0.0, 3.0, 0.5]   # planted fault: the school volume inside the rock
	check("D3 planted fault caught", not d.keep_clear_report(space).is_empty())
	_tangent_checks()
	_schools_checks()
	print("DRESS CELL ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	quit(1 if fails else 0)

## Mean angle (deg) between a loaded sphere's tangents and its own u direction (round the axis), poles left out.
func _tangent_error(tangents: bool) -> float:
	var r := GlbLoader.load_scene(ProjectSettings.globalize_path(DIR).path_join("ball.glb"), tangents)
	var a: Array = r.find_children("*", "MeshInstance3D", true, false)[0].mesh.surface_get_arrays(0); r.free()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var t = a[Mesh.ARRAY_TANGENT]
	if t == null: return 180.0
	var sum := 0.0; var n := 0
	for i in v.size():
		if absf(v[i].y) > 0.7: continue
		sum += rad_to_deg(Vector3(t[i * 4], t[i * 4 + 1], t[i * 4 + 2]).angle_to(Vector3(v[i].z, 0.0, -v[i].x))); n += 1
	return sum / n

func _tangent_checks() -> void:
	var arr := SphereMesh.new().get_mesh_arrays(); arr[Mesh.ARRAY_TANGENT] = null
	for i in arr[Mesh.ARRAY_VERTEX].size(): arr[Mesh.ARRAY_VERTEX][i] *= 2.0   # radius 1 m
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); _write("ball", {"ball": m})
	var path := ProjectSettings.globalize_path(DIR).path_join("ball.glb"); var b := FileAccess.get_file_as_bytes(path)
	var at := b.slice(20, b.decode_u32(12) + 20).get_string_from_ascii().find("\"TANGENT\"")   # Godot writes the frame it made up: hide it under a private name
	if at >= 0: b[at + 21] = 95; var f := FileAccess.open(path, FileAccess.WRITE); f.store_buffer(b); f.close()
	var on := _tangent_error(true); var off := _tangent_error(false)
	check("D9 a normal-mapped piece reads its relief along its own UVs", on < 3.0, "%.2f deg" % on)
	check("D9 planted fault: without the flag the frame is wrong", off > 10.0, "%.1f deg" % off)
	_coat_map_checks()

## D10: a grown rock (tools/reef_rock) with the maps of today's skin (DressCell.SKIN) draws them; the same rock with only older ones keeps its vertex colour.
func _coat_map_checks() -> void:
	var d := ProjectSettings.globalize_path(DIR + "/coat"); DirAccess.make_dir_recursive_absolute(d)
	var im := Image.create(4, 4, false, Image.FORMAT_RGB8); im.fill(Color(0.2, 0.6, 0.9))
	for p in ["v8_head_map", "v8_head_plain", "v8_head_alive"]:
		var f := FileAccess.open(d.path_join(p + ".glb"), FileAccess.WRITE); f.store_string("x"); f.close()
		for k in ["BC", "N", "ORM"]: im.save_png(d.path_join("T_%s_%s%s.png" % [p, k, DressCell.SKIN if p != "v8_head_plain" else ""]))
	var c := DressCell.new(); c.tex_dir = "res://assets/world/worldtex"; c.baked_dir = d
	var a := c._baked_material("v8_head_map"); var b := c._baked_material("v8_head_plain")
	check("D10 a rock with a coat map draws the map", a != null and a.get_shader_parameter("use_bake_bc") == 1.0 and a.get_shader_parameter("bake_bc") is Texture2D)
	check("D10 and takes the grown rock's own arm's-length skin", a != null and a.get_shader_parameter("tile_a") == 0.60 and a.get_shader_parameter("grain_shade_k") == 1.0 and a.get_shader_parameter("det_a_bc") is Texture2D and a.get_shader_parameter("det_b_bc") != a.get_shader_parameter("det_a_bc"))
	for k in ["BC", "N", "ORM"]: im.save_png(d.path_join("T_v8_head_alive_%s%s.png" % [k, DressCell.LIVING]))
	var e := c._baked_material("v8_head_alive")      # life has closed over it: its bare skin lies beside, the living one is drawn, with turf at arm's length
	check("D10 a stone with a living cover wears it, not its bare skin", c.skin_of("v8_head_alive") == DressCell.LIVING and c.skin_of("v8_head_map") == DressCell.SKIN and e != null and e.get_shader_parameter("use_bake_bc") == 1.0 and e.get_shader_parameter("det_a_bc") is Texture2D and e.get_shader_parameter("det_a_bc") != a.get_shader_parameter("det_a_bc"))
	im.save_png(d.path_join("T_v8_head_alive_BC%s_violet.png" % DressCell.LIVING))
	var v := c._baked_material("v8_head_alive", "violet")
	check("D10 a place may ask for a coat: its own colour, the shape's maps shared; a coat the piece lacks = its own map", v != null and v != e and v.get_shader_parameter("bake_bc") != e.get_shader_parameter("bake_bc") and v.get_shader_parameter("bake_n") == e.get_shader_parameter("bake_n") and c._baked_material("v8_head_alive", "gold") == e and c._baked_material("v8_head_alive", "violet") == v)
	check("D10 a rock without one keeps its vertex colour", b != null and b.get_shader_parameter("use_bake_bc") != 1.0)
	c.free()

func _schools_checks() -> void:
	var man := {"name": "ts", "anchor": {"x": 10.0, "z": -4.0, "yaw_deg": 90.0}, "items": [], "schools": [
		{"id": "loop", "species": "trevally", "count": 120, "size": 0.18, "seed": 7, "home": [0.0, 0.0, 1.0], "tether": 5.0, "lead_frac": 0.1,
			"path": [[0.0, 0.0, 1.0], [10.0, 0.0, 1.0], [10.0, 10.0, 1.0], [0.0, 10.0, 1.0]], "path_phase_m": 15.0, "curious": 0.0},
		{"id": "hero", "species": "wrasse", "count": 1, "home": [1.0, 2.0, 0.5], "tether": 1.2, "anchor": [0.0, 2.0, 0.4]},
		{"home": [3.0, 4.0, 1.5]}]}
	var f := FileAccess.open(DIR + "/ts.json", FileAccess.WRITE); f.store_string(JSON.stringify(man)); f.close()
	var d := DressCell.new(); d.setup(DIR + "/ts.json", ProjectSettings.globalize_path(DIR))
	var c: Array = TestLevel.manifest_schools(DIR + "/ts.json", ProjectSettings.globalize_path(DIR))
	var a: Dictionary = c[0] if c.size() == 3 else {}
	var path_ok: bool = a.has("path") and (a.path as PackedVector3Array).size() == 4 and (a.path[2] as Vector3).is_equal_approx(d.to_world([10.0, 10.0, 1.0]))
	check("D7a schools entry: species, count, size, tether, seed, path in world metres", c.size() == 3 and a.species == "trevally" and a.count == 120
		and is_equal_approx(a.body_m, 0.18) and is_equal_approx(a.home_r, 5.0) and a.seed == 7 and path_ok and is_equal_approx(a.path_phase, 15.0)
		and is_equal_approx(a.curious, 0.0), str(a))
	check("D7b a path school's home is its head on the path (15 m along)", not a.is_empty() and (a.home as Vector3).is_equal_approx(d.to_world([10.0, 5.0, 1.0])), str(a.get("home")))
	var h: Dictionary = c[1] if c.size() == 3 else {}
	check("D7c hero entry: count 1, tether, home and anchor through to_world", not h.is_empty() and h.species == "wrasse" and h.count == 1 and is_equal_approx(h.home_r, 1.2)
		and (h.home as Vector3).is_equal_approx(d.to_world([1.0, 2.0, 0.5])) and (h.anchor as Vector3).is_equal_approx(d.to_world([0.0, 2.0, 0.4])) and not h.has("path"), str(h))
	var b: Dictionary = c[2] if c.size() == 3 else {}
	check("D7d a home-only entry (lagoon_v8.json): trevally, the record's count and tether, seed index + 1", not b.is_empty() and b.species == "trevally" and not b.has("count")
		and not b.has("home_r") and b.seed == 3 and (b.home as Vector3).is_equal_approx(d.to_world([3.0, 4.0, 1.5])), str(b))
	var man2: Dictionary = man.duplicate(); man2.schools[0].erase("path_phase_m"); man2.schools[0].home = [10.0, 4.0, 1.0]
	f = FileAccess.open(DIR + "/ts2.json", FileAccess.WRITE); f.store_string(JSON.stringify(man2)); f.close()
	var c2: Array = TestLevel.manifest_schools(DIR + "/ts2.json", ProjectSettings.globalize_path(DIR))
	check("D7e no path_phase_m: the phase is home's nearest point on the path", c2.size() == 3 and is_equal_approx(c2[0].path_phase, 14.0), str(c2[0].get("path_phase") if c2.size() > 0 else c2))
	var man3 := {"name": "ts3", "anchor": {"x": 10.0, "z": -4.0, "yaw_deg": 90.0}, "items": [], "schools": [{"frame": "world", "home": [21.5, 1.8, 12.5], "seed": 1}]}
	f = FileAccess.open(DIR + "/ts3.json", FileAccess.WRITE); f.store_string(JSON.stringify(man3)); f.close()
	var c3: Array = TestLevel.manifest_schools(DIR + "/ts3.json", ProjectSettings.globalize_path(DIR))
	check("D7f frame world: home kept in world metres exactly (no to_world)", c3.size() == 1 and c3[0].home == Vector3(21.5, 1.8, 12.5) and c3[0].seed == 1, str(c3))
	var fb: Array = TestLevel.manifest_schools(DIR + "/t.json", ProjectSettings.globalize_path(DIR))
	var fb0: Array = TestLevel.manifest_schools("", "")
	var fb_ok := func(x: Array) -> bool: return x.size() == 2 and x[0].species == "trevally" and (x[0].home as Vector3).is_equal_approx(Vector3(21.5, 1.8, 12.5)) and (x[1].home as Vector3).is_equal_approx(Vector3(28, 2.2, 15)) and x[1].seed == 2
	check("D7f no `schools` (or no manifest): the two fixed trevally homes", fb_ok.call(fb) and fb_ok.call(fb0), str(fb))
	d.free()
