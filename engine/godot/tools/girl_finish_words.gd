## The words her finish is tried with (tools/girl_finish_bench.gd, tools/girl_finish_lab.gd; 28 Dec 2026): a file of lines, read when it appears (DO) and taken away; pictures go to OUT.
##   size W H | settle N | still 1 or 0 | cam ... (the host's) | set PARTS KEY JSON (PARTS: suit,skin,hands,hair,eye,pack or all) | tex PARTS KEY FILE.png | mesh FILE.glb | code NAME FILE (look/NAME.gdshader from FILE)
##   back (every value as the game sets it) | shot NAME | hide NAME | show NAME | end, and the host's own
extends RefCounted
var tree: SceneTree; var mats: Callable; var cam: Callable; var own: Callable
var lines: Array = []; var wait := 0; var settle := 12; var was := {}; var out := OS.get_environment("OUT"); var file := OS.get_environment("DO"); var save_ := ""
func _of(parts: String) -> Array:
	var M: Dictionary = mats.call(); var l := []
	for k in M: for p in parts.split(","): if p == "all" or String(k).begins_with(p): l.append(M[k]); break
	return l
func _put(x: ShaderMaterial, k: String, v: Variant) -> void:
	if not was.has([x, k]): was[[x, k]] = x.get_shader_parameter(k)
	x.set_shader_parameter(k, v)
func step() -> bool:
	if wait > 0: wait -= 1; return false
	if save_ != "": tree.root.get_texture().get_image().save_png("%s/%s.png" % [out, save_]); print("LAB ", save_, " ", Time.get_ticks_msec() / 1000, " s"); save_ = ""
	while lines.is_empty():
		if FileAccess.file_exists(file): OS.delay_msec(120); lines = Array(FileAccess.get_file_as_string(file).split("\n", false)); DirAccess.remove_absolute(file)
		else: OS.delay_msec(150)
	var q: PackedStringArray = String(lines.pop_front()).strip_edges().split(" ", false)
	if q.is_empty() or q[0].begins_with("#"): return false
	match q[0]:
		"end": return true
		"size": var z := Vector2i(int(q[1]), int(q[2])); DisplayServer.window_set_size(z); tree.root.content_scale_size = z; tree.root.size = z
		"settle": settle = int(q[1])
		"cam": cam.call(q)
		"still": Engine.time_scale = 0.0 if q[1] == "1" else 1.0      # the sun's net stands, so two pictures differ only by what was set
		"set":
			var v: Variant = JSON.parse_string(" ".join(q.slice(3))); if v is Array: v = Vector2(v[0], v[1]) if v.size() == 2 else (Vector3(v[0], v[1], v[2]) if v.size() == 3 else Vector4(v[0], v[1], v[2], v[3]))
			for x: ShaderMaterial in _of(q[1]): _put(x, q[2], v)
		"tex": var im := Image.load_from_file(q[3]); im.generate_mipmaps(); var tx := ImageTexture.create_from_image(im); for x: ShaderMaterial in _of(q[1]): _put(x, q[2], tx)
		"mesh":      # her suit from another body file (res://...glb), so that two of them stand in the same moment
			var root: Node = (load(q[1]) as PackedScene).instantiate()
			for n in root.find_children("girl_suit_LOD*", "MeshInstance3D", true, false):
				for m in tree.root.find_children(n.name, "MeshInstance3D", true, false): (m as MeshInstance3D).mesh = n.mesh
			root.free()
		"back": for k in was: (k[0] as ShaderMaterial).set_shader_parameter(k[1], was[k])
		"code": (load("res://look/%s.gdshader" % q[1]) as Shader).code = FileAccess.get_file_as_string(q[2])
		"hide", "show": for n in tree.root.find_children(q[1], "", true, false): if n.get("visible") != null: n.visible = q[0] == "show"
		"shot": save_ = q[1]; wait = settle
		_: own.call(q)
	if q[0] == "back": was.clear()
	return false
