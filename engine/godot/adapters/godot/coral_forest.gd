## Coral forest 0.1.0 (23 Dec 2026): the giant coral trees of a level, from its record's "forest" (blockout/blockout_level.gd):
##   "life": [[mesh, [x, y, z], normal, size, tone, light], ...]: small corals of the reef library on the feet of the trees
##   {"dir": folder of baked trees (tools/blockout/coral_trees_bake.gd), "trees": [[shape, [x, y, z], size, turn in degrees, hue, name or ""], ...], "crowns": [[x, y, z], ...]}; a level's "forest_glow" (1): how strong this night's glow is, for a night darker than the forest's own
## Every tree is drawn in look/coral_tree.gdshader with its own levels of detail, casts its shadow from a lighter copy and is solid. By night the growing tips and a few
## single polyps on the wood glow blue-green (Gary, 23 Dec), and the crowns near her throw a faint light on what stands under them. `mood(name, k)`: how much a named
## tree glows, 0 to 1, 0.3 at rest (blockout/blockout_bloom.gd feeds it). A tree without a name goes by its number in "trees".
class_name CoralForest
extends Node3D

const HUES := [Color(1, 1, 1), Color(1.0, 0.98, 1.0), Color(1.0, 1.0, 0.86), Color(0.90, 0.92, 1.0), Color(1.0, 1.0, 0.76), Color(0.97, 0.88, 0.98)]      # rose, rose, apricot, violet, amber, orchid
const GLOW_NITS := 0.17        # a tip at rest, in the full dark
const LAMP_LM := 0.014          # and the light of a whole crown
const LAMPS := 6               # crowns that light the ground at once: the nearest

var game: Node = null
var mat: ShaderMaterial
var named := {}
var each: Array[MeshInstance3D] = []      # every tree, in the record's order
var crowns := PackedVector3Array()
var _life: ShaderMaterial
var _fine := LIFE_FINE
var _shade_m := INF             # m: levels first shown past this throw no shadow ("shade_m"): on a wall full of corals each one is drawn once more for every step of the sun's shadow, and those that hang on it would streak it black from top to foot
var _young: MeshInstance3D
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
	_fine = float(rec.get("fine", LIFE_FINE)); _shade_m = float(rec.get("shade_m", INF)); _plant(rec.get("life", []), dir.path_join("life.res"), surface_y)
	if rec.has("sapling"):
		var q: Array = rec.sapling; _young = MeshInstance3D.new(); _young.mesh = load(dir.path_join(q[0] + ".res")); _young.material_override = mat; _young.position = Vector3(float(q[1][0]), float(q[1][2]) + surface_y, -float(q[1][1])); _young.visible = false; add_child(_young)
	for c: Array in rec.get("crowns", []): crowns.append(Vector3(float(c[0]), float(c[2]) + surface_y, -float(c[1])))
	for k in mini(LAMPS, crowns.size()):
		var l := OmniLight3D.new(); l.light_color = Color(0.1, 1.0, 0.8); l.omni_range = 26.0; l.omni_attenuation = 0.8; l.shadow_enabled = false; l.light_specular = 0.0; l.visible = false; add_child(l); _lamps.append(l)

const LIFE_END := 45.0         # m: no small coral is drawn past this
const LIFE_FINE := 1.6         # x the library's own switch distances: near corals here are looked at closely (a level's own: "fine")
const LIFE_FLUOR := 6.0        # their pigments' share, as the trees' own (look/coral_tree.gdshader fluor_k)
const CHUNK := 20.0
## The small corals (life.res, out of the reef library): one batch for each mesh, level and block of water, in the reef's own material; every coral picks its level by its size and distance (look/reef_window.gdshaderinc).
func _plant(rows: Array, file: String, surface_y: float) -> void:
	if rows.is_empty() or not ResourceLoader.exists(file): return
	var box: Resource = load(file); var kit: Dictionary = box.get_meta("kit"); var group := {}
	_life = box.get_meta("material").duplicate()
	for q: Array in [["reef_tier", 0], ["reef_end_m", LIFE_END], ["morph_band", Vector2.ZERO], ["fluor_k", LIFE_FLUOR]]: _life.set_shader_parameter(q[0], q[1])
	for q: Array in rows:                        # a batch is one mesh, one level, one block of water; near levels are heavy and seen for a few metres only, so their blocks are small
		if not kit.has(q[0]): continue
		var e: Dictionary = kit[q[0]]
		for c: int in e.mesh.size():
			var s := CHUNK if c == e.mesh.size() - 1 else clampf(e.from[c + 1] * _fine, 3.0, CHUNK)
			group.get_or_add("%s|%d|%d|%d|%d" % [q[0], c, floori(float(q[1][0]) / s), floori(float(q[1][1]) / s), floori(float(q[1][2]) / s)], [s]).append(q)
	for k: String in group:
		var e: Dictionary = kit[k.get_slice("|", 0)]; var c := int(k.get_slice("|", 1)); var tilt := deg_to_rad(e.tilt); var r0: float = e.D * 0.5; var L: Array = group[k]; L.pop_front(); var big := 0.0; var small := 1.0e9
		for q: Array in L: big = maxf(big, float(q[3])); small = minf(small, float(q[3]))
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = e.mesh[c]; mm.instance_count = L.size()
		for j in L.size(): mm.set_instance_transform(j, _seat(L[j], tilt, surface_y)); mm.set_instance_custom_data(j, Color(r0 * float(L[j][3]), 0.0, 10.0 + float(L[j][4]), float(L[j][5])))
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = _life; add_child(mi)
		var last: bool = c == e.mesh.size() - 1; var e0: float = e.from[c] * _fine / r0; var e1: float = 1.0e4 if last else e.from[c + 1] * _fine / r0
		if e0 * r0 * small > _shade_m or (e.tilt > 60.0 and _shade_m < INF): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_instance_shader_parameter("reef_win", Vector3(e0, e1, 1.0 if last else 0.0)); var wide := mm.get_aabb().size.length() * 0.5
		mi.visibility_range_begin = maxf(e0 * r0 * small - wide, 0.0); mi.visibility_range_end = minf(e1 * r0 * big, LIFE_END) + wide      # a whole batch rests where none of its corals would show this level

## Where one small coral stands. The library grew it on a slope whose normal tips to +x: turned to this slope, then set on it.
func _seat(q: Array, tilt: float, surface_y: float) -> Transform3D:
	var n := Vector3(float(q[2][0]), float(q[2][2]), -float(q[2][1])).normalized()
	var b := Basis(Vector3.UP, atan2(-n.z, n.x) if tilt > 0.0 else fposmod(float(q[1][0]) * 7.7 + float(q[1][1]) * 3.1, TAU)); b = Basis(Quaternion((b * Vector3(sin(tilt), cos(tilt), 0.0)).normalized(), n)) * b
	return Transform3D(b.scaled(Vector3.ONE * float(q[3])), Vector3(float(q[1][0]), float(q[1][2]) + surface_y, -float(q[1][1])))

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

## The young tree in the lit sand by the stump: how tall it stands, m (0.15 after the night of the eggs, then 0.5, 1.2); 0 = not there yet.
func sapling(tall: float) -> void:
	if _young == null: return
	_young.visible = tall > 0.0; _young.scale = Vector3.ONE * maxf(tall, 0.01) / _young.mesh.get_aabb().end.y

func _process(d: float) -> void:      # four times a second: night comes slowly, and so does she
	if _life != null and get_viewport().get_camera_3d() != null: _life.set_shader_parameter("morph_eye", get_viewport().get_camera_3d().global_position)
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
	if _life != null and n != _life.get_shader_parameter("fluor_night"): _life.set_shader_parameter("fluor_night", n)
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
