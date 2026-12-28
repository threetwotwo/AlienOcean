## A grey rock piece in the world's own light, before anyone gives it a skin: does the sun come in through its opening, where does it land, does the beam stand? No lamp, no beam placed by hand
## (Gary, 28 Dec 2026: "Shaft: No patch work. Must come from World lighting"). Pale sand, the light of a place, the piece turned until its lean points at the sun.
##   PIECE=/path/rock.glb LEAN=x,z (m sideways for each metre up, the piece's own axes) DEPTH=18 HOUR=14.6 LIGHT=canyons SINK=.3 EV=-2.6 FILL=.12 OUT=/tmp/x \
##   xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tools/blockout/piece_light.gd
## Prints the sun's lean, how many m2 of the floor inside are lit, and a plan (# rock, . lit, o shade under the piece); pictures: inside, up, mouth, whole. The soft light round the beam is the
## test sea's, turned down by hand (EV, FILL) because it does not know the rock's own shade. A place works that out once (its "light_grid"), so judge here the beam and where it lands, not the walls.
extends SceneTree
var wr: WorldRoot; var cam: Camera3D; var n := 0; var k := -1; var rock: Node3D; var tri: TriangleMesh; var lit := Vector3.ZERO; var views := []
func _env(a: String, b: String) -> String: return OS.get_environment(a) if OS.get_environment(a) != "" else b

func _initialize() -> void:
	var deep := float(_env("DEPTH", "18")); root.size = Vector2i(1280, 720)
	wr = WorldRoot.new(); wr.floor_y = LagoonWaterField.SURFACE_Y - deep; root.add_child(wr); wr.tide_on = false; wr.hours = 24.0 * SkyClock.START_DAY + float(_env("HOUR", "14.6"))
	cam = Camera3D.new(); root.add_child(cam); wr.attach_camera(cam); root.add_child(wr.make_surface())
	WorldRoot.set_light({"light": _env("LIGHT", "canyons"), "water": {"depth": deep, "ev": float(_env("EV", "-2.6")), "fill": float(_env("FILL", "0.12"))}}, Transform3D(Basis.IDENTITY, Vector3(0, wr.floor_y, 0)), self)
	var g := GLTFDocument.new(); var st := GLTFState.new(); g.append_from_file(_env("PIECE", ""), st); rock = g.generate_scene(st); root.add_child(rock)
	var pm := PlaneMesh.new(); pm.size = Vector2(400, 400); var sand := MeshInstance3D.new(); sand.mesh = pm; sand.position.y = wr.floor_y; sand.material_override = _mat(Vector3(0.62, 0.55, 0.43)); root.add_child(sand)
	for m: MeshInstance3D in rock.find_children("*", "MeshInstance3D", true, false): m.material_override = _mat(Vector3(0.42, 0.36, 0.34))
	cam.position = Vector3(0, wr.floor_y + 2, 30)

func _mat(c: Vector3) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://look/body_surface.gdshader"); m.set_shader_parameter("masks_in_color", false); m.set_shader_parameter("tint", c); return m

func _hit(p: Vector3, d: Vector3) -> bool: return not tri.intersect_ray(p, d).is_empty()

func _measure() -> void:
	var s := wr._sun_w.normalized(); var flat := Vector3(s.x, 0, s.z); var l := _env("LEAN", "0,0").split(","); var lean := Vector3(float(l[0]), 0, float(l[1]))
	if lean.length() > 0.01: rock.rotation.y = lean.signed_angle_to(flat, Vector3.UP)
	rock.position.y = wr.floor_y - float(_env("SINK", "0.3"))
	var f := PackedVector3Array(); var box := AABB(); var first := true
	for m: MeshInstance3D in rock.find_children("*", "MeshInstance3D", true, false): for v in m.mesh.get_faces():
		var w := m.global_transform * v; f.append(w); box = AABB(w, Vector3.ZERO) if first else box.expand(w); first = false
	tri = TriangleMesh.new(); tri.create_from_faces(f)
	print("SUN under water leans %.2f m for each metre up (%.0f degrees from upright), piece turned %.0f degrees" % [flat.length() / s.y, rad_to_deg(acos(s.y)), rad_to_deg(rock.rotation.y)])
	const G := 0.5; var area := 0.0; var mid := Vector3.ZERO; var z := box.position.z
	while z < box.end.z:
		var x := box.position.x; var row := ""
		while x < box.end.x:
			var p := Vector3(x, wr.floor_y + 0.05, z); var open := 0
			for i in 12: open += int(not _hit(p + Vector3.UP * 1.0, Vector3(cos(i * TAU / 12), 0.15, sin(i * TAU / 12))))
			var sun := not _hit(p, s); var in_rock := not sun and _backs(p)
			var inside := open <= 4 and not in_rock
			row += "#" if in_rock else ("." if sun and inside else ("o" if inside else (" " if sun else "-")))
			if sun and inside: area += G * G; mid += p
			x += G
		print("PLAN |", row, "|"); z += G
	lit = mid / maxf(area / (G * G), 1.0) if area > 0.0 else box.get_center() * Vector3(1, 0, 1) + Vector3(0, wr.floor_y, 0)
	print("LIT FLOOR INSIDE %.1f m2, middle %s, piece %s" % [area, lit, box.size])
	var far := 0.0; var out := Vector3.FORWARD
	for i in 48:
		var d := Vector3(cos(i * TAU / 48), 0, sin(i * TAU / 48)); var free := 0
		for h: float in [1.0, 2.0, 3.0]: for side: float in [-1.0, 0.0, 1.0]: free += int(not _hit(lit + Vector3.UP * h + d.cross(Vector3.UP) * side, d))
		if free > far: far = free; out = d
	var across := flat.normalized().cross(Vector3.UP)
	views = [["inside", lit + out * 5.0 + Vector3.UP * 1.6, lit - out * 2.0 + Vector3.UP * 3.2, 75.0], ["up", lit + out * 1.5 + Vector3.UP * 1.0, lit + s * 14.0, 85.0], ["mouth", lit + out * 15.0 + Vector3.UP * 2.5, lit + Vector3.UP * 3.0, 55.0], ["whole", lit + (out * 1.0 + across * 0.8).normalized() * 34.0 + Vector3.UP * 6.0, lit + Vector3.UP * 6.0, 50.0]]
	print("MOUTH open %d of 9 looks toward %s" % [far, out])

func _backs(p: Vector3) -> bool:      # in the rock: the way up meets the inside of a face first
	var h := tri.intersect_ray(p, Vector3.UP); return not h.is_empty() and (h.normal as Vector3).y > 0.0

func _process(_d: float) -> bool:
	n += 1
	if n == 3: wr.apply(cam.position.y); _measure()
	if n < 4 or (k >= 0 and n % 70 != 4): return false
	if k >= 0: root.get_texture().get_image().save_jpg("%s/%s.jpg" % [_env("OUT", "/tmp"), views[k][0]], 0.9); print("PICTURE ", views[k][0])
	k += 1
	if k >= views.size(): quit(); return true
	cam.look_at_from_position(views[k][1], views[k][2]); wr.set_fov(views[k][3]); wr.apply(cam.position.y)
	return false
