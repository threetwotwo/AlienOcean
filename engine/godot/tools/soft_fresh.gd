## Soft fresh 0.1.1 (crustacean thread, 1 Jan 2027): a soft animal's bodies and skin read anew while a stage or a whole place stays open (soft_shot.gd, place_look.gd), so a round of work on them takes seconds, not a loading.
## into(life, kind, dir): dir/<kind>/soft*.glb as creatures/soft/soft_life.py writes them, look/soft_life.gdshader as it is on disk now   SKIN=name:number[,number…];…: the skin's own settings, tried out
extends RefCounted

static var _old := {}      # every body a kind has had in this run: a place can hold several SoftLife, and the second asks after the first has changed the list

static func mesh_of(path: String) -> Mesh:
	var d := GLTFDocument.new(); var s := GLTFState.new()
	if d.append_from_file(path, s) != OK: return null
	var n := d.generate_scene(s); var m: Variant = (n.find_children("*", "ImporterMeshInstance3D", true, false) + n.find_children("*", "MeshInstance3D", true, false))[0].mesh; n.free()
	return m.get_mesh() if m is ImporterMesh else m

static func read(kind: String, dir: String) -> void:
	SoftLife._mats.erase(kind); SoftLife._meshes.erase(kind); SoftLife._crowns.clear()
	(load("res://look/soft_life.gdshader") as Shader).code = FileAccess.get_file_as_string("res://look/soft_life.gdshader")
	SoftLife._load(kind); var fs := SoftLife.files_of(kind)
	for i in fs.size():
		var m := mesh_of("%s/%s/%s" % [dir, kind, fs[i]])
		if m != null: SoftLife._meshes[kind][i] = m
	for m in SoftLife._mats[kind]: _try(m)

static func _try(m: ShaderMaterial) -> void:
	for q in OS.get_environment("SKIN").split(";", false):
		var v := q.get_slice(":", 1).split_floats(","); m.set_shader_parameter(q.get_slice(":", 0), v[0] if v.size() == 1 else Vector3(v[0], v[1], v[2]) if v.size() == 3 else Vector4(v[0], v[1], v[2], v[3]))

## The animals of this kind that already stand in a place change into it where they are.
static func into(life: SoftLife, kind: String, dir: String) -> int:
	if not SoftLife._mats.has(kind): return 0
	var k: int = SoftLife._meshes[kind].size(); var old: Array = _old.get_or_add(kind, [[], []]); old[0].append_array(SoftLife._meshes[kind]); old[1].append_array(SoftLife._mats[kind]); read(kind, dir); var n := 0
	for c in life.get_children():
		if c is MeshInstance3D and old[0].has(c.mesh):
			var i: int = old[0].find(c.mesh) % k; c.mesh = SoftLife._meshes[kind][i]
			if c.material_override in old[1]: c.material_override = SoftLife._mats[kind][i]
		if c is MeshInstance3D and SoftLife._meshes[kind].has(c.mesh): n += 1
	for q in life.sitters:      # (the one somebody lives on has skins of its own)
		if life.animals[q.i].kind != kind: continue
		for j in q.mats.size(): q.mats[j].shader = SoftLife.program(SoftLife.KINDS[kind].has("pulse"), true, SoftLife.KINDS[kind].has("crown"), SoftLife.KINDS[kind].has("carpet")); _try(q.mats[j])
	return n
