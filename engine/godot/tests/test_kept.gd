## A kept answer is the made one (27 Dec 2026): read back it equals the one made from the picture, byte for byte; it is made anew when the picture changes, and a broken file is not believed. Headless, seconds.
extends SceneTree
var bad := 0
func _say(ok: bool, name: String, what: String) -> void: print("PASS  " if ok else "FAIL  ", name, "  (", what, ")"); bad += 0 if ok else 1
func _initialize() -> void:
	Kept.on = true
	var p := "user://kept_check.png"; var im := Image.create(256, 128, false, Image.FORMAT_RGB8); var r := RandomNumberGenerator.new(); r.seed = 3
	for y in 128: for x in 256: im.set_pixel(x, y, Color(x / 255.0, y / 127.0, r.randf()))
	im.save_png(p)
	for normal in [false, true]:
		var at := Kept.file_of("%s|%s%s%s%s" % [ProjectSettings.globalize_path(p), normal, true, true, true]) + ".map"; DirAccess.remove_absolute(at)
		var m0 := Kept.made; var a := Kept.map(p, normal); var k0 := Kept.kept; var b := Kept.map(p, normal)
		_say(Kept.made == m0 + 1 and Kept.kept == k0 + 1 and a.get_data() == b.get_data() and a.get_format() == b.get_format() and a.get_size() == b.get_size() and b.has_mipmaps(), "KM1 the kept one is the made one", "slopes %s, %d bytes" % [normal, b.get_data_size()])
		var f := FileAccess.open(at, FileAccess.READ_WRITE); var whole := f.get_length(); f.close(); var cut := FileAccess.get_file_as_bytes(at).slice(0, whole - 100); f = FileAccess.open(at, FileAccess.WRITE); f.store_buffer(cut); f.close()
		m0 = Kept.made; var c := Kept.map(p, normal); _say(Kept.made == m0 + 1 and c.get_data() == a.get_data(), "KM2 a cut file is made anew", "")
		var im2 := im.duplicate(); im2.fill_rect(Rect2i(0, 0, 200, 100), Color.RED); im2.save_png(p); m0 = Kept.made; var d := Kept.map(p, normal)
		_say(Kept.made == m0 + 1 and d.get_data() != a.get_data(), "KM3 another picture, another map", ""); im.save_png(p); DirAccess.remove_absolute(at)
	# a mesh with coarser levels, and what else a stone's answers hold
	var sm := SphereMesh.new(); sm.radial_segments = 96; sm.rings = 48; var im3 := ImporterMesh.new(); im3.add_surface(Mesh.PRIMITIVE_TRIANGLES, sm.get_mesh_arrays()); im3.generate_lods(25.0, 60.0, []); var src := im3.get_mesh(); src.resource_name = "kf_fan_check"; var asked := [0]
	var make := func() -> Dictionary: asked[0] += 1; return {"mesh": src, "err": 0.0123, "none": null, "pts": PackedVector3Array([Vector3(1, 2, 3)]), "drawn": [[src, Transform3D(Basis(Vector3.UP, 0.3), Vector3.ONE)]]}
	DirAccess.remove_absolute(Kept.file_of("kept check") + ".res"); im.save_png(p); var a := {}; var b := {}
	a = Kept.thing("kept check", [p], make); b = Kept.thing("kept check", [p], make)
	var sa := RenderingServer.mesh_get_surface(a.mesh.get_rid(), 0); var sb := RenderingServer.mesh_get_surface(b.mesh.get_rid(), 0)
	_say(asked[0] == 1 and (sa.is_empty() or sa == sb) and a.mesh.surface_get_arrays(0) == b.mesh.surface_get_arrays(0) and b.pts == a.pts and b.err == a.err and b.none == null and b.drawn[0][1] == a.drawn[0][1], "KT1 a kept mesh is the made one, its coarser levels too", "%d levels" % sa.get("lods", []).size())
	_say(b.mesh.resource_path == a.mesh.resource_path and b.drawn[0][0].resource_path == "" and b.mesh.resource_name == a.mesh.resource_name, "KT4 a kept mesh has the made one's path and name", "path '%s', name '%s'" % [b.mesh.resource_path, b.mesh.resource_name])
	im.resize(64, 64); im.save_png(p); Kept.thing("kept check", [p], make); _say(asked[0] == 2, "KT2 another file, asked anew", "")
	Kept.on = false; Kept.thing("kept check", [p], make); _say(asked[0] == 3, "KT3 switched off, asked each time", ""); DirAccess.remove_absolute(Kept.file_of("kept check") + ".res")
	# a new file that Godot had not read in yet: the answer made from the old reading goes when the new one is there (2 Jan 2027, the cowfish)
	Kept.on = true; var z := "res://icon_kept_reading.png"; im.save_png(z); var note := "res://.godot/imported/%s-%s.md5" % [z.get_file(), z.md5_text()]; var w := FileAccess.open(note, FileAccess.WRITE); w.store_string("old"); w.close(); asked[0] = 0
	Kept.thing("kept check", [z], make); Kept.thing("kept check", [z], make); var before: int = asked[0]; w = FileAccess.open(note, FileAccess.WRITE); w.store_string("new"); w.close(); Kept.thing("kept check", [z], make)
	var real := "res://assets/sea/T_OO_Spume.png"; var there := FileAccess.file_exists("res://.godot/imported/%s-%s.md5" % [real.get_file(), real.md5_text()])
	_say(before == 1 and asked[0] == 2 and there, "KT5 read in anew, asked anew", "asked %d then %d, Godot's note is where we look: %s" % [before, asked[0], there])
	for o in [note, z, Kept.file_of("kept check") + ".res"]: DirAccess.remove_absolute(o)
	# a close fish's picture packed: a quarter of the memory, the same to the eye; left alone where nobody asked for it
	Kept.on = true; var q := "res://icon_kept_check.png"; im.resize(256, 256); im.generate_mipmaps(); var t := ImageTexture.create_from_image(im); im.save_png(q); var at := Kept.file_of("%s|bc7" % q) + ".map"; DirAccess.remove_absolute(at)
	_say(Kept.PACK == "" and Kept.packed(t, q) == t, "KP1 tools and tests draw the picture as it is", ""); Kept.PACK = "1"; var u := Kept.packed(t, q); var c := u.get_image(); var small := c.get_data_size(); c.decompress(); c.clear_mipmaps(); var plain := im.duplicate(); plain.clear_mipmaps(); plain.convert(Image.FORMAT_RGBA8); c.convert(Image.FORMAT_RGBA8)
	var off: Dictionary = plain.compute_image_metrics(c, false); _say(u != t and small * 2.9 <= im.get_data_size() and off.peak_snr > 40.0, "KP2 packed for the card", "%d of %d bytes, %.1f dB" % [small, im.get_data_size(), off.peak_snr])
	Kept.PACK = "later"; _say(Kept.packed(t, q) != t and Kept._todo.is_empty(), "KP3 the next start takes the packed one", ""); DirAccess.remove_absolute(at); DirAccess.remove_absolute(q)
	DirAccess.remove_absolute(p); print("KEPT ", "GREEN" if bad == 0 else "RED"); quit(bad)
