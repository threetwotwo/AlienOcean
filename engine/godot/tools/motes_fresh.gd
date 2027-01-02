## The motes' shaders read from the disk again while a game runs (tools/motes_lab.gd, tools/blockout/level_stills.gd "fresh"), 2 Jan 2027
extends RefCounted
## from: another tree's look folder, to see an older version in the same place ("motes_old": {"from": dir, "near": {its numbers}, "far": {its numbers; none = not drawn}})
static func fresh(wr: Node, from := "res://look/") -> void:      # (the three included files are written into the program: an include changed in place breaks the programs that still hold its old half)
	for p in [["Motes", "marine_snow_quads"], ["SnowFar", "snow_far"]]:
		var o := wr.get_node_or_null(p[0]) as GeometryInstance3D
		if o == null: continue
		var t := FileAccess.get_file_as_string(from + p[1] + ".gdshader")
		for f in ["sun_speck.gdshaderinc", "marine_snow_mote.gdshaderinc", "mote_light.gdshaderinc"]: t = t.replace('#include "res://look/%s"' % f, FileAccess.get_file_as_string(from + f))
		var s := Shader.new(); s.code = t; (o.material_override as ShaderMaterial).shader = s
static func old(wr: Node, o: Dictionary) -> void:
	fresh(wr, str(o.get("from", "res://look/")))
	for k in o.get("near", {}): (wr.get_node("Motes").material_override as ShaderMaterial).set_shader_parameter(k, o.near[k])
	var far := wr.get_node_or_null("SnowFar") as GeometryInstance3D
	if far and o.has("from"): far.visible = o.has("far")
	for k in o.get("far", {}): if far: (far.material_override as ShaderMaterial).set_shader_parameter(k, o.far[k])
