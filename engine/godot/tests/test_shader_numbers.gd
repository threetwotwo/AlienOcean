## Shader numbers (adapters/godot/shader_numbers.gd): the settings that stand still are numbers in the programs, and no picture knows it.
##   N1 every setting in look/shader_numbers.gdshaderinc, look/shader_numbers_sea.gdshaderinc, look/shader_numbers_under.gdshaderinc and look/sky_mood_number.gdshaderinc has a value from the start and is written in, and no other file of the game declares one
##   N2 no code of the game sets one past ShaderNumbers.put (the picture would keep the old number)
##   N3 a world gives its programs their numbers once, not once for its start and again for its level
##   N4 the sea from below, its haze and a rock: the same picture with numbers as with uniforms, dot for dot as near as two pictures of the paused game are
##   N5 a level's new setting is in the picture, and that is again the uniforms' picture
##   N6 a setting that moves in every frame is a uniform after its third step, and the programs are left alone from then on
##   N7 a wind that breaks waves: the whitecaps come into the sea's own two programs, and no other program is built anew
##   N8 nightfall (a sky mood, and no sun for the shapes overhead): only the underside and what shows the sky is built anew, no other program under water
##   N9 a swim through every room of a level (the garden's way out, the First Cave and its doors): no program is built anew. 2 Jan 2027: each step built all of them, minutes each on a Mac
## --fault sets N5's value past put: must fail
##   xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_shader_numbers.gd
extends SceneTree
const SEA := "res://look/shader_numbers_sea.gdshaderinc"
const UNDER := ShaderNumbers.UNDER      # the underside alone: these change at nightfall
const MOOD := SkyMap.NUMBER      # whether a sky mood is on: a file of its own, so that turning one on builds only what shows the sky
const GAME := ["adapters", "blockout", "core", "fish", "scenes", "world_dress"]
var wr: WorldRoot; var n := 0; var bad := 0; var pic := {}; var b0 := {}
func _say(id: String, yes: bool, what: String) -> void:
	print("PASS " if yes else "FAIL ", id, " ", what); if not yes: bad += 1

func _files(d: String, ends: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(d): if ends.has(f.get_extension()): out.append(d.path_join(f))
	for s in DirAccess.get_directories_at(d): out.append_array(_files(d.path_join(s), ends))
	return out

func _initialize() -> void:
	ShaderNumbers.ON = true; root.size = Vector2i(320, 180); var own := _text()
	var names := Array(RegEx.create_from_string("(?m)^global uniform \\w+ (\\w+);").search_all(own)).map(func(m): return m.get_string(1)); var any := "|".join(names)
	wr = WorldRoot.new(); b0 = ShaderNumbers.builds.duplicate(); root.add_child(wr); wr.tide_on = false; wr.hours = 12.0
	var cam := Camera3D.new(); cam.fov = 75.0; root.add_child(cam); cam.position = Vector3(0, 1.0, 0); cam.rotation_degrees = Vector3(12, 0, 0); wr.attach_camera(cam); root.add_child(wr.make_surface())
	for k in 3:
		var ball := MeshInstance3D.new(); ball.mesh = SphereMesh.new(); ball.position = Vector3(k * 2.2 - 2.2, 0.9, -3.0 - 4.0 * k); var m := ShaderMaterial.new(); m.shader = load("res://look/rock_surface.gdshader"); ball.material_override = m; root.add_child(ball)
	var twice := PackedStringArray(); var past := PackedStringArray()
	var dec := RegEx.create_from_string("(?m)^\\s*global uniform \\w+ (%s)\\b" % any); var put := RegEx.create_from_string("global_shader_parameter_set\\(\"(%s)\"" % any)
	for d in ["look"] + GAME:
		for f in _files("res://" + d, ["gdshader", "gdshaderinc"]): if f != ShaderNumbers.FILE and f != SEA and f != UNDER and f != MOOD and dec.search(FileAccess.get_file_as_string(f)): twice.append(f)
		for f in _files("res://" + d, ["gd"]): for hit in put.search_all(FileAccess.get_file_as_string(f)): past.append("%s: %s" % [f, hit.get_string(1)])
	_say("N1", names.size() > 30 and ShaderNumbers._type.size() == names.size() and not RegEx.create_from_string("(?m)^global uniform").search(_text()) and twice.is_empty(), "%d settings, %d of them numbers, declared elsewhere too: %s" % [names.size(), ShaderNumbers._type.size(), twice])
	_say("N2", past.is_empty(), "set past ShaderNumbers.put: %s" % [past])

func _process(_d: float) -> bool:
	n += 1
	if n < 40: wr.apply(1.0)
	if n == 40:
		_say("N3", b0 == {SEA: 1, MOOD: 1, UNDER: 1, ShaderNumbers.FILE: 1} and ShaderNumbers.builds == b0, "numbers written %s times by the start of the world, %s after 40 frames" % [b0.values(), ShaderNumbers.builds.values()])
		Engine.time_scale = 0.0; root.use_taa = false      # every picture sees the same water
	if n in [60, 80, 100, 120, 140]: pic[n] = root.get_texture().get_image()
	if n == 60: ShaderNumbers.uniforms(true)                      # as uniforms
	if n == 80: ShaderNumbers.uniforms(false)                             # as numbers again
	if n == 100:
		var c: Color = pic[60].get_pixel(pic[60].get_width() / 2, pic[60].get_height() / 5)
		_say("N4", c.b > 0.2 and _off(pic[60], pic[80]) <= _off(pic[60], pic[100]) + 0.05 and _off(pic[60], pic[80]) < 0.5, "numbers beside uniforms %.3f of 255 a dot, numbers twice %.3f (a dot of the water: %s)" % [_off(pic[60], pic[80]), _off(pic[60], pic[100]), c])
		if "--fault" in OS.get_cmdline_user_args(): RenderingServer.global_shader_parameter_set("water_style", 0.0)
		else: ShaderNumbers.put("water_style", 0.0)
	if n == 120: ShaderNumbers.uniforms(true)
	if n == 140:
		_say("N5", _off(pic[100], pic[120]) > 0.1 and _off(pic[120], pic[140]) < 0.1, "the new setting moves the picture by %.2f a dot; beside uniforms %.3f" % [_off(pic[100], pic[120]), _off(pic[120], pic[140])]); b0 = ShaderNumbers.builds.duplicate()
	if n > 140: ShaderNumbers.put("water_under_far", 1.0 - 0.01 * (n - 140))
	if n < 156: return false
	var made: int = ShaderNumbers.builds[UNDER] - b0[UNDER]
	_say("N6", ShaderNumbers._free.has("water_under_far") and "global uniform float water_under_far" in _text() and made <= 3, "a setting that moves: numbers written %d times in 16 frames" % made)
	b0 = ShaderNumbers.builds.duplicate(); wr._surface.fft.set_params(SeaSpectrum.beaufort(7)); ShaderNumbers.settle()
	_say("N7", "const float sea_foam_on = 1.0" in _text() and ShaderNumbers.builds[SEA] == b0[SEA] + 1 and ShaderNumbers.builds[ShaderNumbers.FILE] == b0[ShaderNumbers.FILE], "wind force 7: the sea's programs written %d time, the others %d" % [ShaderNumbers.builds[SEA] - b0[SEA], ShaderNumbers.builds[ShaderNumbers.FILE] - b0[ShaderNumbers.FILE]])
	b0 = ShaderNumbers.builds.duplicate(); wr.tide_on = false; wr.set_sky_mood("star_night"); wr.hours = 0.0; for k in 4: wr.apply(1.0)
	ShaderNumbers.settle(); _say("N8", ShaderNumbers.builds[MOOD] > b0[MOOD] and ShaderNumbers.builds[ShaderNumbers.FILE] == b0[ShaderNumbers.FILE], "nightfall: the sky's programs written %d time, the underside's %d, all others %d" % [ShaderNumbers.builds[MOOD] - b0[MOOD], ShaderNumbers.builds[UNDER] - b0[UNDER], ShaderNumbers.builds[ShaderNumbers.FILE] - b0[ShaderNumbers.FILE]])
	var steps := 0; var anew := {}; var cam := root.get_camera_3d(); wr.set_sky_mood(""); wr.hours = 12.0
	for what: String in ["calm_garden", "canyons"]:
		WorldRoot.set_light({"light": what}, Transform3D.IDENTITY, wr); wr.apply(1.0); ShaderNumbers.settle(); b0 = ShaderNumbers.builds.duplicate(); var id: int = WorldRoot.level_water.id
		for r: Array in WorldRoot._rooms: for i in 24:
			var eye: Vector3 = r[0] + Vector3(0.0, 0.0, (r[1] + r[2]) * (1.0 - i / 12.0)); cam.global_position = eye; WorldRoot.room_step(eye); wr.apply(1.0); ShaderNumbers.settle()
			if WorldRoot.level_water.id != id: steps += 1; id = WorldRoot.level_water.id
		for f: String in b0: if ShaderNumbers.builds[f] != b0[f]: anew[what + " " + f.get_file()] = ShaderNumbers.builds[f] - b0[f]
	_say("N9", steps > 30 and anew.is_empty(), "%d steps of light through the rooms of two levels, programs built anew: %s" % [steps, anew])
	if OS.get_environment("OUT") != "": for k: int in pic: pic[k].save_png(OS.get_environment("OUT").path_join("sn%d.png" % k))
	print("== SHADER NUMBERS: ", "ALL GREEN" if bad == 0 else "%d FAILURES" % bad); quit(mini(bad, 1)); return true

func _text() -> String: return (load(ShaderNumbers.FILE) as ShaderInclude).code + (load(SEA) as ShaderInclude).code + (load(UNDER) as ShaderInclude).code + (load(MOOD) as ShaderInclude).code

func _off(a: Image, b: Image) -> float:
	a = a.duplicate(); b = b.duplicate(); a.convert(Image.FORMAT_RGB8); b.convert(Image.FORMAT_RGB8); var x := a.get_data(); var y := b.get_data(); var s := 0
	for i in x.size(): s += absi(x[i] - y[i])
	return float(s) / x.size()
