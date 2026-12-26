## The giant corals' workbench (27 Dec 2026): tools/blockout/place_keyframe.gd, kept open. The forest takes 8 minutes to load on a cloud machine, a new skin or a regrown giant only a few seconds: say them in a try (--live).
## a try's "giant": {"who": name, "shader": true = read look/giant_coral.gdshader again, "parts": folder/name of newly baked blocks (coral_trees_bake.gd), "set": {value of the skin: number or [r, g, b]}, "life": a level's record: its small corals instead}
extends "res://tools/blockout/place_keyframe.gd"

func _coral(t: Dictionary) -> void:
	super(t); var q: Dictionary = t.get("giant", {}); var fs: CoralForest = g.level.get("forest")
	if q.is_empty() or fs == null: return
	var mat := fs._giant(); var tree: MeshInstance3D = fs.named[q.get("who", "grandmother")]
	if q.get("shader", false): mat.shader.code = FileAccess.get_file_as_string("res://look/giant_coral.gdshader")
	for k: String in q.get("set", {}): mat.set_shader_parameter(k, Vector3(q.set[k][0], q.set[k][1], q.set[k][2]) if q.set[k] is Array else q.set[k])
	if q.has("parts"):
		for c in tree.get_children(): c.queue_free()
		for m: Mesh in ResourceLoader.load(q.parts + "_parts.res", "", ResourceLoader.CACHE_MODE_IGNORE).get_meta("parts"): var one := MeshInstance3D.new(); one.mesh = m; one.material_override = mat; one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; tree.add_child(one)
		var i := tree.get_index(); (tree.get_parent().get_child(i + 1) as MeshInstance3D).mesh = ResourceLoader.load(q.parts + "_shade.res", "", ResourceLoader.CACHE_MODE_IGNORE)      # (its shadow is made right after it)
	if q.has("life"):
		for b in fs._beds: for mi in b.draw: mi.queue_free()
		fs._beds.clear(); fs._bed = 0; var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(q.life)).forest; fs._plant(rec.life, String(rec.dir).path_join("life.res"), LagoonWaterField.SURFACE_Y, float(rec.get("skin", 0.0)))
