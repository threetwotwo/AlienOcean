## Coral forest 0.1.0 (23 Dec 2026): the giant coral trees of a level, from its record's "forest" (blockout/blockout_level.gd):
##   {"dir": folder of baked trees (tools/blockout/coral_trees_bake.gd), "trees": [[shape, [x, y, z], size, turn in degrees, hue, name or ""], ...], "crowns": [[x, y, z], ...]}; a level's "forest_glow" (1): how strong this night's glow is, for a night darker than the forest's own
## Every tree is drawn in look/coral_tree.gdshader with its own levels of detail, casts its shadow from a lighter copy and is solid. By night the growing tips and a few
## single polyps on the wood glow blue-green (Gary, 23 Dec), and the crowns near her throw a faint light on what stands under them. `mood(name, k)`: how much a named
## tree glows, 0 to 1, 0.3 at rest (blockout/blockout_bloom.gd feeds it). A tree without a name goes by its number in "trees".
class_name CoralForest
extends Node3D

const HUES := [Color(1, 1, 1), Color(1.0, 0.98, 1.0), Color(1.0, 1.0, 0.86), Color(0.90, 0.92, 1.0), Color(1.0, 1.0, 0.76), Color(0.97, 0.88, 0.98)]      # rose, rose, apricot, violet, amber, orchid
const GLOW_NITS := 0.36        # a tip at rest, in the full dark
const LAMP_LM := 0.030          # and the light of a whole crown
const LAMPS := 6               # crowns that light the ground at once: the nearest

var game: Node = null
var mat: ShaderMaterial
var named := {}
var each: Array[MeshInstance3D] = []      # every tree, in the record's order
var crowns := PackedVector3Array()
var _lamps: Array[OmniLight3D] = []
var _t := 0.0
var _night := -1.0
var glow_k := 1.0

func setup(rec: Dictionary, surface_y: float) -> void:
	name = "CoralForest"; mat = ShaderMaterial.new(); mat.shader = load("res://look/coral_tree.gdshader")
	var dir := String(rec.dir)
	for t: Array in rec.trees:
		var at := Vector3(float(t[1][0]), float(t[1][2]) + surface_y, -float(t[1][1])); var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(t[3]))).scaled(Vector3.ONE * float(t[2])), at)
		var mi := MeshInstance3D.new(); mi.mesh = load(dir.path_join(t[0] + ".res")); mi.material_override = mat; mi.transform = xf; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_instance_shader_parameter("tree_hue", HUES[int(t[4]) % HUES.size()]); add_child(mi)
		var sh := MeshInstance3D.new(); sh.mesh = load(dir.path_join(t[0] + "_shade.res")); sh.transform = xf; sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; add_child(sh)
		var sb := StaticBody3D.new(); sb.name = "Rock"; sb.collision_layer = 1; sb.transform = xf.orthonormalized(); var cs := CollisionShape3D.new(); cs.shape = _solid(dir.path_join(t[0] + "_col.res"), float(t[2])); sb.add_child(cs); add_child(sb)
		each.append(mi)
		if t.size() > 5 and String(t[5]) != "": named[t[5]] = mi
	for c: Array in rec.get("crowns", []): crowns.append(Vector3(float(c[0]), float(c[2]) + surface_y, -float(c[1])))
	for k in mini(LAMPS, crowns.size()):
		var l := OmniLight3D.new(); l.light_color = Color(0.1, 1.0, 0.8); l.omni_range = 26.0; l.omni_attenuation = 0.8; l.shadow_enabled = false; l.light_specular = 0.0; l.visible = false; add_child(l); _lamps.append(l)

var _shapes := {}
func _solid(path: String, k: float) -> ConcavePolygonShape3D:      # the physics wants its shapes unscaled
	var key := "%s %.3f" % [path, k]
	if not _shapes.has(key):
		var s: ConcavePolygonShape3D = load(path)
		if k != 1.0: var f := s.get_faces(); f = Transform3D(Basis().scaled(Vector3.ONE * k)) * f; s = ConcavePolygonShape3D.new(); s.backface_collision = true; s.set_faces(f)
		_shapes[key] = s
	return _shapes[key]

func mood(who: Variant, k: float) -> void:
	var mi: MeshInstance3D = each[int(who)] if not who is String else named.get(who)
	if mi != null: mi.set_instance_shader_parameter("glow_mood", clampf(k, 0.0, 1.0))

func _process(d: float) -> void:      # four times a second: night comes slowly, and so does she
	_t -= d
	if _t > 0.0: return
	_t = 0.25
	if game == null:
		game = get_parent()
		while game != null and not game is GameRoot: game = game.get_parent()
		if game == null: set_process(false); return
	if game.world_root == null or game.world_root.state.is_empty(): return
	var n := smoothstep(0.35, 0.95, WorldRoot.night_weight(float(game.world_root.state.total)))
	if n != _night: _night = n; mat.set_shader_parameter("glow_nits", GLOW_NITS * glow_k * n)
	var eye := get_viewport().get_camera_3d(); var near := []
	if n > 0.0 and eye != null:
		for k in crowns.size(): near.append([crowns[k].distance_squared_to(eye.global_position), k])
		near.sort()
	for k in _lamps.size():
		var l := _lamps[k]; l.visible = k < near.size()
		if not l.visible: continue
		var at := crowns[near[k][1]];
		var edge := sqrt(near[mini(LAMPS, near.size() - 1)][0]) if near.size() > LAMPS else 1e9      # the next one out: a lamp fades before it changes place
		l.global_position = at; l.light_energy = LAMP_LM * glow_k * n * clampf((edge - sqrt(near[k][0])) / 6.0, 0.0, 1.0)
