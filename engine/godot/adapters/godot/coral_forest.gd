## Coral forest 0.1.0 (23 Dec 2026): the giant coral trees of a level, from its record's "forest" (blockout/blockout_level.gd):
##   "life": [[mesh, [x, y, z], normal, size, tone, light], ...]: small corals of the reef library on the feet of the trees; tone 0 = the paint in its file; a seventh, [x, y, z] or null, = where its own x
##   points (a fan that must stand as a picture has it), and a kit entry's "end" = how many metres off, for each metre of its size, it is still drawn
##   "seen": m, how far off its small corals are still drawn (all of them; for a few that belong to the next place)
##   "hidden_from": [[x0, y0, x1, y1], ...]: boxes on the level's map from which rock hides all its small corals: while she looks from there none is drawn (the drawing itself does not know what stands behind a wall)
##   {"dir": folder of baked trees (tools/blockout/coral_trees_bake.gd), "trees": [[shape, [x, y, z], size, turn in degrees, hue, name or ""], ...], "crowns": [[x, y, z], ...]}; a level's "forest_glow" (1): how strong this night's glow is, for a night darker than the forest's own
## Every tree is drawn in look/coral_tree.gdshader with its own levels of detail, casts its shadow from a lighter copy and is solid. By night the growing tips and a few
## single polyps on the wood glow blue-green (Gary, 23 Dec), and the crowns near her throw a faint light on what stands under them. `mood(name, k)`: how much a named
## tree glows, 0 to 1, 0.3 at rest (blockout/blockout_bloom.gd feeds it). A tree without a name goes by its number in "trees".
class_name CoralForest
extends Node3D
const BrainSenses := preload("res://adapters/godot/brain_senses.gd")

const HUES := [Color(1, 1, 1), Color(1.0, 0.98, 1.0), Color(1.0, 1.0, 0.86), Color(0.90, 0.92, 1.0), Color(1.0, 1.0, 0.76), Color(0.97, 0.88, 0.98)]      # rose, rose, apricot, violet, amber, orchid
const GLOW_NITS := 0.17        # a tip at rest, in the full dark
const LAMP_LM := 0.014          # and the light of a whole crown. Its colour (in _ready) is bluer than the tips themselves: in their own blue-green the warm sand, which gives back half the blue it gets, stood lawn green under the trees (28 Dec)
const LAMPS := 6               # crowns that light the ground at once: the nearest

var game: Node = null
var mat: ShaderMaterial
var named := {}
var each: Array[MeshInstance3D] = []      # every tree, in the record's order
var crowns := PackedVector3Array()
var _life: ShaderMaterial
var _skin: ShaderMaterial
var _far: ShaderMaterial          # the same, for corals large enough to be drawn past LIFE_END
var _fine := LIFE_FINE
var _close := {}                  # "glow_close": {"corals": [near, full, far m], "trees": full}: what their pigments give back close to her (look/reef_light.gdshaderinc pigment_gives); without the word as much as far off
var _own_glow := 1.0              # the pigments' share on corals that wear a picture's own paint ("own_glow"): six times it, as on the others, turned rose fans neon
var _shade_m := INF             # m: levels first shown past this throw no shadow ("shade_m"): on a wall full of corals each one is drawn once more for every step of the sun's shadow, and those that hang on it would streak it black from top to foot
var _young: MeshInstance3D
var _lamps: Array[RoundLamp] = []
var _t := 0.0
var _night := -1.0
var glow_k := 1.0
var _seen := INF                # m: farther off than this nothing of it is drawn or worked on ("seen")
var _hid: Array[Rect2] = []      # "hidden_from"
var _all: AABB                   # round all its small corals

func setup(rec: Dictionary, surface_y: float) -> void:
	name = "CoralForest"; mat = ShaderMaterial.new(); mat.shader = load("res://look/coral_tree.gdshader")
	var dir := String(rec.dir)
	for t: Array in rec.trees:
		var at := Vector3(float(t[1][0]), float(t[1][2]) + surface_y, -float(t[1][1])); var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(t[3]))).scaled(Vector3.ONE * float(t[2])), at)
		var mi := MeshInstance3D.new(); mi.transform = xf; add_child(mi)
		for one: MeshInstance3D in _drawn(mi, dir.path_join(t[0])): one.material_override = mat if mi.mesh != null else _giant(); one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; one.set_instance_shader_parameter("tree_hue", HUES[int(t[4]) % HUES.size()])
		var sh := MeshInstance3D.new(); sh.mesh = CornerOrder.mesh(load(dir.path_join(t[0] + "_shade.res"))); sh.transform = xf; sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; add_child(sh)
		var sb := StaticBody3D.new(); sb.name = "Rock"; sb.collision_layer = 1; sb.transform = xf.orthonormalized(); var cs := CollisionShape3D.new(); cs.shape = _solid(dir.path_join(t[0] + "_col.res"), float(t[2])); sb.add_child(cs); add_child(sb)
		each.append(mi)
		if t.size() > 5 and String(t[5]) != "": named[t[5]] = mi
	for b: Array in rec.get("hidden_from", []): _hid.append(Rect2(b[0], b[1], b[2] - b[0], b[3] - b[1]))
	_seen = float(rec.get("seen", INF)); _fine = float(rec.get("fine", LIFE_FINE)); _shade_m = float(rec.get("shade_m", INF)); var skin := float(rec.get("skin", 0.0)); _own_glow = float(rec.get("own_glow", 1.0)); _close = rec.get("glow_close", {}); mat.set_shader_parameter("fluor_full", float(_close.get("trees", 0.0))); _plant(rec.get("life", []), dir.path_join("life.res"), surface_y, skin)
	if rec.has("sapling"):
		var q: Array = rec.sapling; _young = MeshInstance3D.new(); _young.mesh = CornerOrder.mesh(load(dir.path_join(q[0] + ".res"))); _young.material_override = mat; _young.position = Vector3(float(q[1][0]), float(q[1][2]) + surface_y, -float(q[1][1])); _young.visible = false; add_child(_young)
	for c: Array in rec.get("crowns", []): crowns.append(Vector3(float(c[0]), float(c[2]) + surface_y, -float(c[1])))
	for k in mini(LAMPS, crowns.size()):
		var l := RoundLamp.new(); l.light_color = Color(0.35, 0.735, 1.0); l.omni_range = 26.0; l.omni_attenuation = 0.8; l.light_specular = 0.0; l.visible = false; add_child(l); _lamps.append(l)

## Its larger corals, and each great tree at the height of her eyes when she is at its foot (adapters/godot/brain_senses.gd).
func _enter_tree() -> void: add_to_group("her_sights")
func sights() -> Array:
	var out := []
	for i in each.size(): var x := each[i].global_transform; out.append({"id": "tree_%d" % i, "kind": "arch", "label": "a great coral tree", "pos": x.origin + x.basis.y.normalized() * 5.0, "r": 2.0, "near": 30.0, "want": 0.8})
	for k in _beds.size(): out.append_array(BrainSenses.of_seats("bed_%d" % k, "coral", global_transform * _beds[k].at, _beds[k].r))
	return out

const LIFE_END := 45.0         # m: no small coral is drawn past this
const FAR_END := 100.0
const LIFE_FINE := 1.6         # x the library's own switch distances: near corals here are looked at closely (a level's own: "fine")
const LIFE_FLUOR := 6.0        # their pigments' share, as the trees' own (look/coral_tree.gdshader fluor_k)
const CHUNK := 24.0
## The small corals (life.res, out of the reef library), in beds (class Bed), in the reef's own material; every coral picks its level by its size and distance (look/reef_window.gdshaderinc).
func _plant(rows: Array, file: String, surface_y: float, skin := 0.0) -> void:
	if rows.is_empty() or not ResourceLoader.exists(file): return
	var box: Resource = load(file); var kit: Dictionary = box.get_meta("kit"); var group := {}
	_life = box.get_meta("material").duplicate()
	for q: Array in [["reef_tier", 0], ["reef_end_m", LIFE_END], ["morph_band", Vector2.ZERO], ["fluor_k", LIFE_FLUOR]]: _life.set_shader_parameter(q[0], q[1])
	_far = _life.duplicate(); _far.set_shader_parameter("reef_end_m", FAR_END); _far.set_shader_parameter("fluor_k", _own_glow)      # (these wear their own paint, which already is the colour seen)
	if skin > 0.0:      # "skin": 1 = the picture's corals wear the calm garden's living skin (look/coral_life.gdshaderinc): each colony its own tone, a dark heart, a pale growing edge, relief up close
		_skin = _far.duplicate(); _skin.set_shader_parameter("life_k", skin); _skin.set_shader_parameter("velvet_k", skin); _skin.set_shader_parameter("life_heart", Vector2(0.10, 0.15)); _skin.set_shader_parameter("life_root", 0.3)      # (their dark hearts are traced, tools/blockout/coral_depth.gd: the skin's own guess on top made the roots black)
		_skin.set_shader_parameter("life_fuzz", 0.0); _skin.set_shader_parameter("life_glow", 0.0)      # no velvet in here: it darkens the skin to under half and gives the light back only where the sun shines on its hairs. In these caves nothing did, and every coral went dark and blue (26 Dec)
	for m: ShaderMaterial in [_life, _far, _skin]: if m != null and not _close.is_empty(): m.set_shader_parameter("fluor_near", float(_close.corals[0])); m.set_shader_parameter("fluor_full", float(_close.corals[1])); m.set_shader_parameter("fluor_far", float(_close.corals[2]))
	for m: ShaderMaterial in [_life, _far, _skin]: ProgramFit.fit(m)      # without the parts these corals never use (tests/test_place_speed.gd PS3)
	for q: Array in rows:
		if kit.has(q[0]): group.get_or_add("%s|%d|%d" % [q[0], floori(float(q[1][0]) / CHUNK), floori(float(q[1][1]) / CHUNK)], []).append(q)
	for k: String in group:      # a bed: one kind of coral in one block of water, with one batch for each of its levels
		var e: Dictionary = kit[k.get_slice("|", 0)]; var tilt := deg_to_rad(e.tilt); var r0: float = e.D * 0.5; var alive := skin > 0.0 and k.begins_with("pic_"); var kind := ReefCell.life_of(e.mesh[-1], k.get_slice("|", 0)) if alive else []; var L: Array = group[k]; var b := Bed.new(); var end := float(e.get("end", 0.0)); var far := false
		b.at.resize(L.size()); b.r.resize(L.size()); b.end.resize(L.size()); b.rows.resize(L.size() * 16)
		for j in L.size():
			var q: Array = L[j]; var x := _seat(q, tilt, surface_y); var size := float(q[3]); b.at[j] = x.origin; b.r[j] = r0 * size; b.end[j] = clampf(end * size, LIFE_END, FAR_END); far = far or b.end[j] > LIFE_END
			var v := [x.basis.x.x, x.basis.y.x, x.basis.z.x, x.origin.x, x.basis.x.y, x.basis.y.y, x.basis.z.y, x.origin.y, x.basis.x.z, x.basis.y.z, x.basis.z.z, x.origin.z, r0 * size, 0.0, 10.0 + float(q[4]), float(q[5])]
			if alive: var own := ReefCell.own_light(x.origin, float(q[5]), true); v[14] = own.x; v[15] = own.y
			for i in 16: b.rows[j * 16 + i] = v[i]
			var t := AABB(x.origin - Vector3.ONE * size * e.D, Vector3.ONE * 2.0 * size * e.D); b.box = t if j == 0 else b.box.merge(t)
		for c: int in e.mesh.size():
			var last: bool = c == e.mesh.size() - 1; b.from.append(e.from[c] * _fine / r0); b.to.append(1.0e4 if last else e.from[c + 1] * _fine / r0)
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = CornerOrder.mesh(e.mesh[c])
			var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = _skin if alive else _far if far or k.begins_with("pic_") else _life; mi.custom_aabb = b.box; mi.visible = false; add_child(mi); b.draw.append(mi)
			if e.from[c] * _fine > _shade_m or (e.tilt > 60.0 and _shade_m < INF): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if alive: mi.set_instance_shader_parameter("life_mean", kind[0]); mi.set_instance_shader_parameter("life_form", kind[1])
			mi.set_instance_shader_parameter("reef_win", Vector3(b.from[c], b.to[c], 1.0 if last else 0.0))
			if _seen < INF: mi.layers = 1 << (SeaFloorMap.FINE_MOVER_LAYER - 1)      # (the eye's alone)
		if _seen < INF: _others(b, e.mesh[-1], k, b.draw[-1])
		_all = b.box if _beds.is_empty() else _all.merge(b.box); _beds.append(b)

## The corals of one kind in one block of water. A level's batch holds only those that are near enough to wear it, and STEP more, so that heavy near levels are not worked through for corals that do not show them
## (look/reef_window.gdshaderinc draws the exact edge between two levels). Filled again when the eye has gone STEP on (StillRows: no coral takes its neighbour's place for its own last one, motion for the smooth edges).
class Bed:
	var at := PackedVector3Array(); var r := PackedFloat32Array(); var end := PackedFloat32Array(); var rows := PackedFloat32Array(); var box: AABB
	var from := []; var to := []; var draw: Array[MultiMeshInstance3D] = []; var seen := Vector3.INF
	var others: MultiMeshInstance3D = null      # what the mirror and the maps get of it (_others)
	var on := []
	func fill(eye: Vector3) -> int:      # how many batches it handed over anew
		seen = eye; var got := []; var who := []; var new := 0
		for c in draw.size(): got.append(PackedFloat32Array()); who.append(PackedInt32Array())
		if on.is_empty(): on = who.duplicate(true)
		if Near.dist(box, eye) < FAR_END + STEP:
			for j in at.size():
				var d := eye.distance_to(at[j]); var one := r[j]
				if d > end[j] + STEP: continue
				for c in draw.size():
					if d > from[c] * one - STEP and d < to[c] * one + STEP: got[c].append_array(rows.slice(j * 16, j * 16 + 16)); who[c].append(j)
		for c in draw.size():
			if who[c] == on[c]: continue
			on[c] = who[c]; draw[c].visible = not who[c].is_empty()
			if draw[c].visible: StillRows.hand(draw[c].multimesh, got[c], who[c].size()); new += 1
		return new
class Near:
	static func dist(b: AABB, p: Vector3) -> float: return p.distance_to(p.clamp(b.position, b.end))
const STEP := 1.5              # m
var _beds: Array[Bed] = []
var _bed := 0
## What the water's mirror and the maps from above get of a borrowed forest ("seen"): its larger corals only, in their coarsest shape. They took every coral as the eye has it: 1.1 million triangles a mirror picture
## at the mouth of the first canyon, 1.4 million a look from above (28 Dec 2026).
const OTHERS_R := 0.5         # m: half as wide as that a coral has to be
func _others(b: Bed, mesh: Mesh, k: String, like: MultiMeshInstance3D) -> void:
	var rows := PackedFloat32Array()
	for j in b.r.size():
		if b.r[j] > OTHERS_R: rows.append_array(b.rows.slice(j * 16, j * 16 + 16))
	if rows.is_empty(): return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = mesh; mm.instance_count = rows.size() / 16; mm.buffer = rows
	var mi := MultiMeshInstance3D.new(); mi.name = "Others_" + k.validate_node_name(); mi.multimesh = mm; mi.material_override = like.material_override; mi.custom_aabb = b.box; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.layers = 1 << (SeaMirror.MIRROR_LAYER - 1) | 1 << (SeaFloorMap.MAP_LAYER - 1); add_child(mi)
	mi.set_instance_shader_parameter("reef_win", Vector3(0.0, 1.0e4, 1.0)); mi.visible = false; b.others = mi      # (shown when its bed is first filled, a few beds a frame: all at once took the Mac's hand-over buffer from 47 to 55 of 64 KB)
	for q: String in ["life_mean", "life_form"]: var v: Variant = like.get_instance_shader_parameter(q); if v != null: mi.set_instance_shader_parameter(q, v)
const WAKE := 48               # batches a frame while a forest of the next place wakes ("seen"): she is far off yet, and all at once they fill the Mac's hand-over buffer (first_picture.gd)
func _tend(eye: Vector3) -> void:      # a few beds a frame; all of them at once when the eye has just come here
	var n := _beds.size(); var new := 0
	for k in n:
		var b := _beds[_bed]; _bed = (_bed + 1) % n
		if b.seen.distance_squared_to(eye) < STEP * STEP * 0.36: continue
		var jump := b.seen.distance_to(eye) > 6.0
		new += b.fill(eye)
		if b.others != null and not b.others.visible: b.others.visible = true; new += 2      # (and its shadowless twin in the maps)
		if (not jump and k > n / 8) or (_seen < INF and new >= WAKE): break

## Where one small coral stands. The library grew it on a slope whose normal tips to +x: turned to this slope, then set on it.
func _seat(q: Array, tilt: float, surface_y: float) -> Transform3D:
	var n := Vector3(float(q[2][0]), float(q[2][2]), -float(q[2][1])).normalized()
	if q.size() > 6 and q[6] is Array: var x := Vector3(float(q[6][0]), float(q[6][2]), -float(q[6][1])); x = (x - n * n.dot(x)).normalized(); return Transform3D(Basis(x, n, x.cross(n)).scaled(Vector3.ONE * float(q[3])), Vector3(float(q[1][0]), float(q[1][2]) + surface_y, -float(q[1][1])))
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

var polyps := {}               # a giant's tree -> its open polyps near the eye
var crusted: Array[ShaderMaterial] = []      # the stone on which a crust of the giants grows (look/crust.gdshaderinc): at night it glows as they do
var giant: ShaderMaterial      # the skin of the giants that come in blocks (look/giant_coral.gdshader)
func _giant() -> ShaderMaterial:
	if giant == null: giant = ShaderMaterial.new(); giant.shader = load("res://look/giant_coral.gdshader")
	return giant
## A tree as it is drawn. The largest come in blocks (<name>_parts.res, meta "parts": [mesh, ...]; tools/reef/kit/giants/finish.py): inside a crown 40 m wide only the blocks near her need their finest level, and those behind her none.
func _drawn(mi: MeshInstance3D, path: String) -> Array[MeshInstance3D]:
	if not ResourceLoader.exists(path + "_parts.res"): mi.mesh = CornerOrder.mesh(load(path + ".res")); return [mi]
	var out: Array[MeshInstance3D] = []
	for m: Mesh in load(path + "_parts.res").get_meta("parts"): var one := MeshInstance3D.new(); one.mesh = CornerOrder.mesh(m); mi.add_child(one); out.append(one)
	if GiantPolyps.on and ResourceLoader.exists(path + "_polyps.res"): var q := GiantPolyps.new(); q.setup(path + "_polyps.res", _giant()); add_child(q); q.transform = mi.transform; polyps[mi] = q
	return out
## The meshes of one tree (its number or name): one, or one for each block.
func meshes(who: Variant) -> Array[Mesh]:
	var mi: MeshInstance3D = named[who] if who is String else each[int(who)]; var out: Array[Mesh] = []
	if mi.mesh != null: out.append(mi.mesh)
	for c in mi.get_children(): out.append((c as MeshInstance3D).mesh)
	return out

func mood(who: Variant, k: float) -> void:
	var mi: MeshInstance3D = each[int(who)] if not who is String else named.get(who)
	if mi == null: return
	for one in ([mi] if mi.mesh != null else mi.get_children()): one.set_instance_shader_parameter("glow_mood", clampf(k, 0.0, 1.0))

## The young tree in the lit sand by the stump: how tall it stands, m (0.15 after the night of the eggs, then 0.5, 1.2); 0 = not there yet.
func sapling(tall: float) -> void:
	if _young == null: return
	_young.visible = tall > 0.0; _young.scale = Vector3.ONE * maxf(tall, 0.01) / _young.mesh.get_aabb().end.y

func _process(d: float) -> void:      # four times a second: night comes slowly, and so does she
	if _seen < INF and get_viewport().get_camera_3d() != null:
		var eye := get_viewport().get_camera_3d().global_position; visible = Near.dist(_all, eye) < _seen and not _hid.any(func(b: Rect2) -> bool: return b.has_point(Vector2(eye.x, -eye.z)))
		if not visible: return
	if _life != null and get_viewport().get_camera_3d() != null: _life.set_shader_parameter("morph_eye", get_viewport().get_camera_3d().global_position); _far.set_shader_parameter("morph_eye", get_viewport().get_camera_3d().global_position); if _skin != null: _skin.set_shader_parameter("morph_eye", get_viewport().get_camera_3d().global_position)
	if _life != null and get_viewport().get_camera_3d() != null: _tend(get_viewport().get_camera_3d().global_position)
	_t -= d
	if _t > 0.0: return
	_t = 0.25
	if game == null:
		game = get_parent()
		while game != null and not game is GameRoot: game = game.get_parent()
		if game == null: set_process(false); return
	if game.world_root == null or game.world_root.state.is_empty(): return
	var n := smoothstep(0.35, 0.95, WorldRoot.night_weight(float(game.world_root.state.total)))
	if n != _night:
		_night = n; var skins: Array[ShaderMaterial] = [mat]; if giant != null: skins.append(giant)
		for t in polyps: skins.append(polyps[t].material_override)
		skins.append_array(crusted)
		for m in skins: m.set_shader_parameter("glow_nits", GLOW_NITS * glow_k * n)
	if _life != null and n != _life.get_shader_parameter("fluor_night"): _life.set_shader_parameter("fluor_night", n); _far.set_shader_parameter("fluor_night", n); if _skin != null: _skin.set_shader_parameter("fluor_night", n)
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
