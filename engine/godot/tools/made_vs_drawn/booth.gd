## Asset booth 0.1.1 (thread "Catch assets the game degrades", 22 Dec 2026): photographs every asset twice from the same camera, once AS
## MADE (its source GLB on disk, its own colours, no game code) and once AS DRAWN (whatever the running game really has at that spot,
## in the game's own shader), so tests/made_vs_drawn.py can fail when shape, texture or colour is lost between the two.
##
## The drawn side is the live game (TestLevel, the player's own entry): its loaders, swaps, detail levels, instancing and materials all
## ran. Nothing here knows what a loader is meant to do: it asks "what is visible for this asset now?" and photographs that.
## Only two things are changed for a drawn photo: everything else is hidden (render layer), and the shader's LIGHT is taken off, so the
## picture is the paint (ALBEDO) the shader ends with. A copy of the game's shader is used with one line added at the end of
## fragment(): EMISSION = 0 (and `unshaded`); every line that makes the paint still runs.
## Camera: the pixel size of the game's own screen (LINES tall at GAME_FOV), so detail levels, blade thinning and mips are the player's.
##
## Run: xvfb-run -a godot --path . --rendering-driver vulkan --script res://tools/made_vs_drawn/booth.gd -- OUT_DIR [--only TEXT,TEXT] [--light] [--fault]
## Out: OUT_DIR/<asset>__<view>_{made,drawn}.png (RGBA, alpha = the asset's pixels) and OUT_DIR/booth.json.
extends SceneTree

const CreatureMesh := preload("res://fish/creature_school_mesh.gd")
const Species := preload("res://core/m31_school/school_species.gd")
const LINES := 540.0
const GAME_FOV := 50.0
const SIZE := 384
const L_DRAWN := 1 << 10           # two render layers of the booth's own (cleared on everything else in _studio)
const L_MADE := 1 << 11
const NEAR_M := 1.5                 # the close view: this far from the asset's near side
const YAWS := {"a": 0.6, "b": 3.6}

var out := ""
var only := ""
var lvl: TestLevel
var g: GameRoot
var sv: SubViewport
var cam: Camera3D
var rec := {"assets": [], "ledger": {}, "light": []}
var _mode := "paint"                # paint = the surface's own colour; form = distance to the eye (24 bits over FORM_M metres)
var _copy_of := {}                  # mode -> {game material -> its copy}
const FORM_M := 64.0
const FORM := "float fd_ = clamp(-VERTEX.z / 64.0, 0.0, 1.0) * 16777215.0; ALBEDO = vec3(floor(fd_ / 65536.0), mod(floor(fd_ / 256.0), 256.0), mod(floor(fd_), 256.0)) / 255.0;"
var _f := 0.0                       # px per radian of the game's screen

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]; DirAccess.make_dir_recursive_absolute(out)
	if "--only" in a: only = a[a.find("--only") + 1]
	fault = "--fault" in a; _grey.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _grey.albedo_color = Color(0.5, 0.5, 0.5)
	_f = LINES * 0.5 / tan(deg_to_rad(GAME_FOV * 0.5))
	for kv in [["AO_WINDOWED", "1"], ["AO_PRESET", "quality"], ["AO_UNCAPPED", "1"], ["AO_SAND_BAKE", "0"], ["AO_HOUR", "12"]]:
		if OS.get_environment(kv[0]) == "": OS.set_environment(kv[0], kv[1])
	root.size = Vector2i(64, 64)
	root.disable_3d = true          # the game's own frame is never drawn: only the booth's small photos cost anything
	node_added.connect(_quiet)
	lvl = TestLevel.new(); root.add_child.call_deferred(lvl)
	_run.call_deferred()

## The game's own helper cameras (sea floor map, mirror, caustics, mover shade), lamps and probes draw nothing here: they cost minutes of
## pipeline compiles on a CPU renderer and the paint does not read them.
func _quiet(n: Node) -> void:
	if n is SubViewport and n.name != &"Booth": n.disable_3d = true
	elif n is Light3D or n is ReflectionProbe: n.visible = false

func _run() -> void:
	while not lvl.ready_done: await process_frame
	root.disable_3d = true
	g = lvl.game
	for i in 600:                           # shells lay their tiles; the grass waits for the reef's colliders, then seats a bed a tick
		await physics_frame
		if i >= 40 and g.grass.tiles.all(func(t): return t.seated): break
	_read_meadow()                          # asks the ground, so before the ground is put to sleep with the rest
	g.process_mode = Node.PROCESS_MODE_DISABLED      # hold everything where it stands
	g.get_node("WaterSway").free()                   # and the water still: a file holds a plant at rest
	print("BOOTH settled %d ms" % Time.get_ticks_msec())
	RenderingServer.global_shader_parameter_set("water_fill_ao", 0.0)   # the paint without the fill's ratio in it (the shaders' own other path)
	for rc in lvl.reef_cells: rc.seen_from = PackedInt32Array()      # the game leaves out a coral on the sides where rock hides it (3 m off or more); here the rock is hidden, so every side counts. What the bits hide is test_lagoon_reef's business
	_studio()
	var subjects := _subjects()
	print("BOOTH %d subjects" % subjects.size())
	if fault:                          # the first rock gone, two corals spoilt, the first real meadow tile as this run's AO_GRASS_STYLE draws it
		var of := func(kind: String) -> Array: return subjects.filter(func(q): return q.group == kind).map(func(q): return String(q.id))
		var corals: Array = of.call("dress/coral")
		plants = {of.call("dress/rock")[0]: "gone", corals[0]: "shrunk", corals[1]: "one colour", of.call("dress/grass").filter(func(q): return not _meadow.get(q, [1]).is_empty())[0]: "straps"}      # a bed the table leaves as bare sand has nothing to compare
		subjects = subjects.filter(func(q): return plants.has(q.id)); rec["plants"] = plants; only = "the planted"
	for s in subjects:
		if not fault and only != "" and not Array(only.split(",")).any(func(t): return t in String(s.id)): continue
		var t := Time.get_ticks_msec()
		await _shoot(s)
		print("SHOT %s %d ms" % [s.id, Time.get_ticks_msec() - t])
	if "--light" in OS.get_cmdline_user_args(): await _light_check()
	rec.ledger = _ledger()
	rec["only"] = only; rec["px_per_m"] = _f / NEAR_M
	var fh := FileAccess.open(out.path_join("booth.json"), FileAccess.WRITE); fh.store_string(JSON.stringify(rec, " ")); fh.close()
	print("BOOTH DONE %d -> %s" % [rec.assets.size(), out])
	quit(0)

func _studio() -> void:
	sv = SubViewport.new(); sv.name = "Booth"; sv.size = Vector2i(SIZE, SIZE); sv.own_world_3d = false; sv.transparent_bg = true
	sv.render_target_update_mode = SubViewport.UPDATE_DISABLED; sv.positional_shadow_atlas_size = 0
	root.add_child(sv)
	cam = Camera3D.new(); sv.add_child(cam)
	cam.fov = rad_to_deg(2.0 * atan(SIZE * 0.5 / _f)); cam.near = 0.02; cam.far = 300.0
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED; e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	cam.environment = e; cam.compositor = Compositor.new(); cam.current = true
	for gi in root.find_children("*", "GeometryInstance3D", true, false): gi.layers &= ~(L_DRAWN | L_MADE)
	var ca := CameraAttributesPractical.new(); cam.attributes = ca

## ---- what there is to photograph: {id, group, made: path, xf, drawn: [GeometryInstance3D or reef ref]}
func _subjects() -> Array:
	var subs := []
	var dress: DressCell = g._dress
	var seen := {}
	for e in dress.items:
		if seen.has(e.p) or (g.grass != null and g.grass.bare.has(String(e.p))): continue      # a grass tile whose ground is a path now: nothing to draw
		seen[e.p] = true
		subs.append(_or_grown({"id": e.p, "group": "dress/" + String(e.kind), "made": made_path(e.p, dress.pieces_dir), "xf": (e.node as Node3D).global_transform, "drawn": drawn_under(e.node)}))
	for c in g.lagoon.get_children():        # the lagoon base pieces, loaded under their own names
		if c is DressCell or c is ReefTerrain or c is ShellBedView or not c is Node3D: continue
		for mi in c.find_children("*", "MeshInstance3D", true, false):
			var p := g.pieces_dir.path_join(String(mi.name) + ".glb")
			if not FileAccess.file_exists(p) or "floor" in String(mi.name).to_lower() or seen.has(String(mi.name)): continue
			seen[String(mi.name)] = true
			subs.append(_or_grown({"id": String(mi.name), "group": "base", "made": p, "xf": (c as Node3D).global_transform, "drawn": drawn_under(c)}))
	if g._floor != null:                     # the built floor: its pieces, laid in the pack's own order (world_dress/layered_floor.gd)
		var f: LayeredFloor = g._floor
		for pair in [[f, f.stamp.sand], [f._hard, f.stamp.hard]]:
			var laid: Array = pair[0].get_children().filter(func(n): return n != f._level)
			for i in (pair[1] as Array).size():
				subs.append({"id": "floor_" + String(pair[1][i]).get_basename(), "group": "floor", "made": LayeredFloor.wanted().path_join(pair[1][i]), "xf": (laid[i] as Node3D).global_transform if i < laid.size() else Transform3D.IDENTITY,
					"drawn": drawn_under(laid[i]) if i < laid.size() else [], "bare": pair[0] == f})      # the sand's colour is the ground material's, not the file's
	subs.append_array(_reef_subjects())
	subs.append_array(_fish_subjects())
	return subs

## A grown meadow has no GLB: its file is the grower's table (the style the game should draw, GrassField "meadow"), one row of numbers a leaf.
## Read here row by row, without the game's own reader. Where the ground lifts a leaf, and that none grows on rock, is the planting rule
## (Substrate, tests/test_grass_planting.gd), asked again here.
var _meadow := {}                   # tile -> [[foot (m, world), size, the row], ...]
var _table := ""
func _read_meadow() -> void:
	_table = String(GrassField.STYLES.get(GrassField.DEFAULT_OF.get(AoStyle.current(), ""), {}).get("meadow", ""))
	if _table == "" or g.grass == null: return
	var rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_table)).tiles
	for t in g.grass.tiles:
		var xf: Transform3D = t.src.global_transform; var stand := []; var room := GrassField.LeafRoom.new(g.grass.get_world_3d().direct_space_state, g.grass.seat_mask)
		for r in rows.get(String(t.src.name), []):
			var p := xf * Vector3(r[0], r[1], r[2])
			var h: Dictionary = g.grass.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, GrassField.SKY_M, 0), p - Vector3(0, 1, 0), g.grass.seat_mask))
			if not h.is_empty():
				if h.normal.y < Substrate.MIN_UP or not Substrate.is_soft(h.collider, h.position): continue
				p.y = h.position.y
			var q := _posture(xf.basis, r); var f: Array = room.fit(p - Vector3(0, 0.02, 0), q[0], q[1], q[2], g.grass.comb.normalized() * g.grass.drift * GrassField.leaf_give(q[2]))
			if f[2] > 0.0: stand.append([p, xf.basis, r, f])      # beside a rock or a coral a leaf leans less or is shorter: that is how it is grown there
		_meadow[String(t.src.name)] = stand

func _or_grown(s: Dictionary) -> Dictionary:
	if g.grass != null: for t in g.grass.tiles: if t.sets.any(func(q): return q.mmi in s.drawn) and _meadow.has(String(t.src.name)): s.made = "%s#%s" % [_table, t.src.name]; s.xf = Transform3D.IDENTITY
	return s

## What a row of the table says a leaf does on this tile: its lean at the sand, its lean at the tip (rad), its length (m).
func _posture(bs: Basis, r: Array) -> Array:
	var c := g.grass.comb.normalized(); var k := bs.get_scale().y; var foot := bs * Vector3(r[3], 0, r[4]) / k; var own := bs * Vector3(r[5], 0, r[6]) / k
	return [Vector2(foot.x, foot.z), (Vector2(own.x, own.z) + c * float(r[7]) + Vector2(-c.y, c.x) * float(r[8])).normalized() * float(r[9]), float(r[10]) * k]

## The table's leaves as plainly as the numbers say it: a strip along each leaf's curve (its lean at the sand, its lean at the tip, its length),
## a leaf wide and narrower toward its end, and across it a narrow second strip, since a leaf is a channel and seen edge-on it is not gone. How far a leaf turns about
## itself, how it curls near its end and how wide it is beside the next one are the shader's (look/ribbon_leaf.gdshaderinc, "tw", "hw"; its numbers twist and vary are asked for here), drawn from the leaf's own number in the table. dist: seen from there, no leaf is thinner than
## the game's rule allows (min_px), edge-on neither: along the current every leaf points at the eye, and without the rule its hanging half was missing from "made".
func _grown_node(tile: String) -> Node3D:
	var n := Node3D.new(); var m := MeshInstance3D.new(); m.mesh = _grown_mesh(tile, 0.0); n.add_child(m); n.set_meta("tile", tile)
	m.layers = L_MADE; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

func _leaf_par(k: String) -> float:      # the number the game's leaves are drawn with: set on their material, else the shader's own
	var v: Variant = g.grass.material.get_shader_parameter(k)
	if v == null: v = RenderingServer.shader_get_parameter_default(g.grass.material.shader.get_rid(), k)
	return float(v) if v != null else {"twist": 0.45}.get(k, 0.0)      # another style's shader (--fault) has neither

func _grown_mesh(tile: String, dist: float) -> ArrayMesh:
	var least := 0.5 * float(g.grass.material.get_shader_parameter("min_px") if g.grass.material.get_shader_parameter("min_px") != null else 1.5) * dist / _f
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var f32 := GrassField._f32; var twist := _leaf_par("twist"); var vary := _leaf_par("vary")
	var chance := func(n: float) -> float: return fposmod(f32.call(f32.call(sin(f32.call(f32.call(n) * 12.9898))) * 43758.5453), 1.0)
	for q in _meadow[tile]:
		var bs: Basis = q[1]; var r: Array = q[2]; var k := bs.get_scale().y; var ph: float = f32.call(r[15])
		var f: Array = q[3]; var w := _posture(bs, r); var tip: Vector2 = w[1]; var pose := [w[0], tip, Vector2.ZERO, Vector2.ZERO, f[0], float(f[2])]; var thin := minf(float(f[2]) / float(w[2]) * 1.15, 1.0)
		var level := Vector3(-tip.y, 0, tip.x).normalized(); var was := []
		var turn: float = (chance.call(ph * 5.71) - 0.5) * 2.0 * twist; var turn0: float = (chance.call(ph * 3.3) - 0.5) * 0.6; var curl: float = vary * (chance.call(ph * 9.17) - 0.5) * 2.6; var wide := lerpf(1.0, 0.72 + 0.56 * chance.call(ph * 7.13), vary)
		for i in 13:
			var h := i / 12.0
			var p: Vector3 = q[0] - Vector3(0, 0.02, 0) + GrassField.leaf_curve(h, pose)      # planted 2 cm deep
			var along := GrassField.leaf_dir(GrassField.leaf_lean(h, pose))
			var side := (level - along * level.dot(along)).normalized().rotated(along, -turn * (0.35 + 0.65 * h) - turn0 * (1.0 - h) - curl * h * h * h)
			var a := side * float(r[11]) * k * 0.5 * thin * wide * (lerpf(0.45, 1.0, smoothstep(0.0, 0.4, h)) * lerpf(1.0, 0.58, smoothstep(0.5, 1.0, h)) if i < 12 else 0.25); var b := along.cross(a) * maxf(0.35, least / a.length()); a *= maxf(1.0, least / a.length())
			if i > 0: for v in [was[0], was[1], p - a, was[1], p + a, p - a, was[2], was[3], p - b, was[3], p + b, p - b]: st.add_vertex(v)
			was = [p - a, p + a, p - b, p + b]
	return st.commit()

## Each kind of fish that swims here, posed straight: the meshes and materials its school really draws (all three detail levels, picked by
## the school's own size rule), beside the export they came from.
func _fish_subjects() -> Array:
	var subs := []; var seen := {}
	for sn in g.school_nodes:
		if not "asset" in sn or sn.asset.is_empty(): continue
		var id: String = CreatureMesh.styled_id(Species.params(sn.species_id).get("asset", ""))
		if seen.has(id): continue
		seen[id] = true
		var plain := String(Species.params(sn.species_id).get("asset", "")); var want := plain + "_" + AoStyle.current()      # the style's own export when one ships
		if not CreatureMesh.available(want): want = plain
		var bl: float = sn.asset.bl_m
		var at := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * bl), g.lagoon.global_position + Vector3(0, 1.5, 0))
		var mi := MultiMeshInstance3D.new(); mi.multimesh = MultiMesh.new(); mi.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		mi.multimesh.use_custom_data = true; mi.multimesh.mesh = sn.asset.meshes[0]; mi.multimesh.instance_count = 1
		mi.multimesh.set_instance_transform(0, at); mi.multimesh.set_instance_custom_data(0, Color(0, 0, 0, 0))   # no beat, no bend
		mi.custom_aabb = AABB(Vector3(-1e4, -1e4, -1e4), Vector3(2e4, 2e4, 2e4)); mi.layers = 0
		root.add_child(mi)
		# the export's frame -> the school's (fish/creature_school_mesh.gd): snout at 0 facing -x, metres -> centred, facing +x
		var made_xf := at * Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE / bl), Vector3(0.5, 0, 0))
		subs.append({"id": "fish_" + id, "group": "fish", "made": CreatureMesh.dir_of(want) + "fish.glb", "other": "" if want == id else "the game draws %s, the style's own export is %s" % [id, want], "xf": made_xf, "drawn": [mi], "fish": {"node": sn, "mi": mi, "bl": bl}})
	return subs

## The newest made file for a piece: its style A file when there is one, else the plain one. Read from the folders, not from the loader.
static func made_path(p: String, dir: String) -> String:
	for d in ["style_" + AoStyle.current(), ""]:
		var f := dir.path_join(d).path_join(p + ".glb") if d != "" else dir.path_join(p + ".glb")
		if FileAccess.file_exists(f): return f
	return ""

## Everything visible the game draws for a placed node: its own visible meshes, and whatever system took over a hidden one's drawing
## (a system that swaps an asset says so: GrassField.tiles = {src, sets}).
func drawn_under(n: Node) -> Array:
	var d := []
	for gi in n.find_children("*", "GeometryInstance3D", true, false):
		if (gi as GeometryInstance3D).is_visible_in_tree(): d.append(gi)
	if g.grass != null:
		for t in g.grass.tiles:
			if n.is_ancestor_of(t.src): for s in t.sets: d.append(s.mmi)
	return d

## One colony per reef mesh family (kind + tier-0 mesh): the biggest one standing.
func _reef_subjects() -> Array:
	var best := {}
	for rc in lvl.reef_cells:
		for m in rc.draw_mm.size():
			if rc.draw_tier[m] != 0 and rc.draw_win[m].x > 0.0: continue      # the finest level each mesh has here
			var path: String = (rc.draw_mm[m] as MultiMesh).mesh.resource_path
			var ids: PackedInt32Array = rc.draw_ids[m]
			for j in ids.size():
				if not best.has(path) or rc.radius[ids[j]] > best[path].r: best[path] = {"r": rc.radius[ids[j]], "cell": rc, "m": m, "j": j}
	var subs := []
	for path in best:
		var b: Dictionary = best[path]; var rc: ReefCell = b.cell
		var src: PackedFloat32Array = rc.draw_src[b.m]; var st := 20 if (rc.draw_mm[b.m] as MultiMesh).use_colors else 16
		var q: int = b.j * st
		var tint := Color(src[q + 12], src[q + 13], src[q + 14]) if st == 20 else Color.WHITE      # the colony's own colour, given to it when the reef was grown
		var tone := Vector2(src[q + st - 2], src[q + st - 1])      # ... or the tone it wears instead of the paint in its file (look/coral_tones.gdshaderinc: 10 + tone, how light)
		var xf := Transform3D(Basis(Vector3(src[q], src[q + 4], src[q + 8]), Vector3(src[q + 1], src[q + 5], src[q + 9]), Vector3(src[q + 2], src[q + 6], src[q + 10])), Vector3(src[q + 3], src[q + 7], src[q + 11]))
		subs.append({"id": "reef_" + path.get_file().get_basename(), "group": "reef", "made": path, "xf": rc.global_transform * Transform3D(Basis.IDENTITY, rc.centre) * xf, "drawn": [], "tint": tint, "tone": tone, "reef": {"cell": rc, "r": b.r, "xf_local": xf}})
	return subs

## ---- photographing
func _shoot(s: Dictionary) -> void:
	var made := _made_node(s.made)
	if made == null:
		rec.assets.append({"id": s.id, "group": s.group, "made": s.made, "error": "no made file"}); return
	root.add_child(made); made.global_transform = s.xf
	var bb := AABB(); var first := true
	var tris := 0
	for mi in made.find_children("*", "MeshInstance3D", true, false):
		if not mi.visible: continue
		if s.has("tint"): mi.set_meta("tint", s.tint)
		if s.get("tone", Vector2.ZERO).x > 10.5: mi.set_meta("tone", s.tone)
		var b: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		bb = b if first else bb.merge(b); first = false
		tris += (mi as MeshInstance3D).mesh.get_faces().size() / 3
	if first:
		rec.assets.append({"id": s.id, "group": s.group, "made": s.made, "empty": true}); made.free(); return
	var row := {"id": s.id, "group": s.group, "made": s.made, "tris_made": tris, "painted": _painted(made) and not s.get("bare", false), "size": [bb.size.x, bb.size.y, bb.size.z], "n_drawn": s.drawn.size(), "other": s.get("other", ""), "membrane": _membrane(made) and s.get("tone", Vector2.ZERO).x < 10.5, "views": []}
	var r := bb.size.length() * 0.5
	var fit := maxf(NEAR_M, r / sin(deg_to_rad(cam.fov * 0.5)))
	var c := bb.get_center()
	var shots := [["fit", fit], ["near", NEAR_M + 0.5 * minf(bb.size.x, bb.size.z)]]
	if s.group in ["reef", "fish"]: shots.append(["far", 3.5 * fit])      # assets with detail levels: a coarse one too
	for y in YAWS:
		var dir := Vector3(sin(YAWS[y]), 0.35, cos(YAWS[y])).normalized()
		for v in shots:
			if v[0] == "near" and float(v[1]) > 0.8 * fit: continue
			var eye: Vector3 = c + dir * float(v[1])
			cam.look_at_from_position(eye, c, Vector3.UP)
			if made.has_meta("tile"): (made.get_child(0) as MeshInstance3D).mesh = _grown_mesh(made.get_meta("tile"), float(v[1])); made.get_child(0).remove_meta("plain")
			var nm := "%s__%s_%s" % [s.id, v[0], y]
			for pass_ in ["paint", "form"]:
				_mode = pass_
				sv.use_hdr_2d = _mode == "form"     # paint comes out in sRGB bytes; distance needs its bytes untouched
				_dress_made(made)
				cam.cull_mask = L_MADE
				await _snap(nm + "_made_" + pass_)
				_used = []
				var undo := _isolate(s, eye)
				cam.cull_mask = L_DRAWN
				await _snap(nm + "_drawn_" + pass_)
				undo.call()
			row.views.append({"name": nm, "dist": snappedf(float(v[1]), 0.01), "used": _used})
	made.free()
	rec.assets.append(row)

static func _membrane(n: Node3D) -> bool:      # a sea fan's file marks its see-through skin with half alpha in the vertex paint
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if not mi.visible: continue
		for si in mi.mesh.get_surface_count():
			var c = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_COLOR]
			if c != null: for q in c: if q.a < 0.99: return true
	return false

static func _painted(n: Node3D) -> bool:      # has the made file a colour of its own? (sand skirts have none: the ground's material is their paint)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if not mi.visible: continue
		for si in mi.mesh.get_surface_count():
			var m: Material = mi.mesh.surface_get_material(si)
			if (mi.mesh.surface_get_format(si) & Mesh.ARRAY_FORMAT_COLOR) != 0 or (m is BaseMaterial3D and m.albedo_texture != null): return true
	return false

func _snap(nm: String) -> void:
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	await process_frame
	await RenderingServer.frame_post_draw
	var im := sv.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	im.save_png(out.path_join(nm + ".png"))

func _made_node(path: String) -> Node3D:
	var n: Node3D
	if "#" in path: return _grown_node(path.get_slice("#", 1))
	if path.ends_with(".glb"):
		var doc := GLTFDocument.new(); var st := GLTFState.new()     # full detail, no detail levels, no importer
		if doc.append_from_file(ProjectSettings.globalize_path(path), st) != OK: return null
		n = doc.generate_scene(st)
	elif ResourceLoader.exists(path):
		n = Node3D.new(); var m := MeshInstance3D.new(); m.mesh = load(path); n.add_child(m)
	if n == null: return null
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if "_COL_" in String(mi.name) or "colonly" in String(mi.name) or String(mi.name).ends_with("_TRI"): mi.visible = false; continue
		_wear_coat(mi, path)
		mi.layers = L_MADE; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.lod_bias = 1000.0
	return n

## A grown rock's paint is a map beside its file, not in it (DressCell.LIVING or SKIN; a new skin leaves the .glb as it is): the made side wears that map.
static func _wear_coat(mi: MeshInstance3D, path: String) -> void:
	var d := path.get_base_dir().trim_suffix("/baked").path_join("baked"); var f := ""
	for q in [DressCell.LIVING, DressCell.SKIN]:
		if f == "" and FileAccess.file_exists(d.path_join("T_%s_BC%s.png" % [path.get_file().get_basename(), q])): f = d.path_join("T_%s_BC%s.png" % [path.get_file().get_basename(), q])
	if f == "": return
	var m := StandardMaterial3D.new(); var im := Image.load_from_file(f); im.generate_mipmaps(); m.albedo_texture = ImageTexture.create_from_image(im)
	for si in mi.mesh.get_surface_count(): mi.mesh.surface_set_material(si, m)

## The made side's plain materials: its own colours (vertex paint or texture), or its distance.
## --fault: losses made on purpose, so the check itself is checked (tests/run_made_vs_drawn.sh). Taken by kind, not by name: layouts change.
var plants := {}           # asset -> what is done to it
var fault := false
var _grey := StandardMaterial3D.new()
var _used := []             # the detail meshes the game picked for this view
var _form_mat: ShaderMaterial = null
func _dress_made(n: Node3D) -> void:
	if _form_mat == null:
		_form_mat = ShaderMaterial.new(); _form_mat.shader = Shader.new()
		_form_mat.shader.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, fog_disabled;\nvoid fragment() { " + FORM + " }"
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if not mi.visible: continue
		mi.material_override = _form_mat if _mode == "form" else null
		if _mode == "form" or mi.has_meta("plain"): continue
		mi.set_meta("plain", true)
		if mi.has_meta("tone"):      # a kit coral: its file holds a ramp (alpha) and a sample paint, the colony brings the colours. As made = that ramp in those colours
			var tm := ShaderMaterial.new(); tm.shader = _tone_shader(); tm.set_shader_parameter("tone", mi.get_meta("tone"))
			for si in mi.mesh.get_surface_count(): mi.set_surface_override_material(si, tm)
			continue
		for si in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(si)
			var m: StandardMaterial3D = (src.duplicate() if src is StandardMaterial3D else StandardMaterial3D.new())
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.emission_enabled = false
			if (mi.mesh.surface_get_format(si) & Mesh.ARRAY_FORMAT_COLOR) != 0 and m.albedo_texture == null: m.vertex_color_use_as_albedo = true; m.albedo_color = (mi.get_meta("tint", Color.WHITE) as Color).linear_to_srgb()
			mi.set_surface_override_material(si, m)

var _toned: Shader = null
func _tone_shader() -> Shader:
	if _toned == null: _toned = Shader.new(); _toned.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, fog_disabled;\n#include \"res://look/coral_tones.gdshaderinc\"\nuniform vec2 tone;\nvoid fragment() { ALBEDO = coral_tone(COLOR.rgb, COLOR.a, tone.x, tone.y); }"
	return _toned

## The game's own material with its light taken off (see the header).
func paint(m: Material) -> Material:
	if not m is ShaderMaterial: return m
	var store: Dictionary = _copy_of.get_or_add(_mode, {})
	if store.has(m): return store[m]
	var sm := m as ShaderMaterial
	var s := _paint_shader(sm.shader)
	var c := sm.duplicate() as ShaderMaterial; c.shader = s
	for u in sm.shader.get_shader_uniform_list():
		var val = sm.get_shader_parameter(u.name)
		if val != null: c.set_shader_parameter(u.name, val)
	for k in ["sway_amp", "sway_tau"]: c.set_shader_parameter(k, 0.0)      # grass and fans at rest, as their files have them
	if sm.shader.get_shader_uniform_list().any(func(u): return u.name == "life_u"): var still := PackedVector4Array(); still.resize(5); c.set_shader_parameter("life_u", still)      # nor do the meadow's own slow waves run over it (PlantSway.life)
	if c.get_shader_parameter("head_tex") != null:      # a fish at rest, as its file has it: without this it wore the pose of the school's first fish (its fins folded, its own build)
		c.set_shader_parameter("head_tex", null); c.set_shader_parameter("who_on", 0.0)
	if _mode == "form": for k in ["sheet_cov", "sheet_cov_far"]: c.set_shader_parameter(k, 1.0)   # a sea fan's skin is drawn as a sieve to see through: its shape is the whole skin (the paint pass keeps the sieve)
	store[m] = c
	return c

static func _body_end(code: String, at: int) -> int:     # the closing brace of the function that starts at `at`
	var i := code.find("{", at); var depth := 0
	while i < code.length():
		if code[i] == "{": depth += 1
		elif code[i] == "}":
			depth -= 1
			if depth == 0: return i
		i += 1
	return -1

## One copy per shader, not per material (a rock piece has its own material but shares the shader: a compile takes most of a minute here).
func _paint_shader(src: Shader) -> Shader:
	var store: Dictionary = _copy_of.get_or_add("shader_" + _mode, {})
	if store.has(src): return store[src]
	var code := src.code
	var i := _body_end(code, code.find("\nvoid fragment()"))
	# the fish shader splits its coat between diffuse and mirror terms; its coat as sampled (its own mips and bias) is `col`
	var coat := " ALBEDO = col.rgb;" if code.contains("vec4 col = albedo;") else ""
	code = code.substr(0, i) + "\n\tEMISSION = vec3(0.0);" + coat + (" " + FORM if _mode == "form" else "") + "\n" + code.substr(i)
	var li := code.find("\nvoid light()")
	if li >= 0: code = code.substr(0, li) + code.substr(_body_end(code, li) + 1)
	var rm := code.find("\nrender_mode ") + 1
	code = code.substr(0, rm) + "render_mode unshaded, fog_disabled, " + code.substr(rm + 12) if rm > 0 else code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode unshaded, fog_disabled;")
	var s := Shader.new(); s.code = code
	store[src] = s
	return s

func _isolate(s: Dictionary, eye: Vector3) -> Callable:
	if s.has("reef"): return _isolate_reef(s, eye)
	if s.has("fish"):
		var px: float = s.fish.bl * _f / eye.distance_to((s.fish.mi.multimesh as MultiMesh).get_instance_transform(0).origin)
		s.fish.mi.multimesh.mesh = s.fish.node.asset.meshes[0 if px > s.fish.node.lod_px.x else (1 if px > s.fish.node.lod_px.y else 2)]
	var keep := []
	var plant: String = plants.get(s.id, "")
	for gi in s.drawn:
		var k := {"xf": gi.transform, "n": gi, "layers": gi.layers, "ov": gi.material_override, "surf": []}
		if gi.material_override != null: gi.material_override = paint(gi.material_override)
		elif gi is MultiMeshInstance3D:       # a fish: one material per surface, kept on the mesh the school shares (its custom channels keep their own format: without it a fin's hinge was read as bytes)
			var me: ArrayMesh = gi.multimesh.mesh; k["mesh"] = me
			var mine := ArrayMesh.new()
			for si in me.get_surface_count():
				mine.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, me.surface_get_arrays(si), [], {}, me.surface_get_format(si) & ~(Mesh.ARRAY_FORMAT_INDEX | (Mesh.ARRAY_FORMAT_INDEX - 1))); mine.surface_set_material(si, paint(me.surface_get_material(si)))
			gi.multimesh.mesh = mine
		elif gi is MeshInstance3D:
			for si in (gi as MeshInstance3D).mesh.get_surface_count():
				k.surf.append(gi.get_surface_override_material(si))
				gi.set_surface_override_material(si, paint(gi.get_active_material(si)))
		gi.layers = 0 if plant == "gone" else L_DRAWN
		if plant == "shrunk": gi.scale *= 0.8
		if plant == "one colour":
			for si in (gi as MeshInstance3D).mesh.get_surface_count(): gi.set_surface_override_material(si, _form_mat if _mode == "form" else _grey)
		keep.append(k)
	return func():
		for k in keep:
			k.n.layers = k.layers; k.n.transform = k.xf; k.n.material_override = k.ov
			if k.has("mesh"): k.n.multimesh.mesh = k.mesh
			for si in k.surf.size(): k.n.set_surface_override_material(si, k.surf[si])

## A reef colony is one row of a cell's MultiMeshes: the cell picks for this eye exactly as in the game (its own detail windows), then
## only this colony's rows are kept.
func _isolate_reef(s: Dictionary, eye: Vector3) -> Callable:
	var rc: ReefCell = s.reef.cell
	var fake := Camera3D.new(); sv.add_child(fake); fake.fov = GAME_FOV; fake.global_transform = cam.global_transform
	var own: ShaderMaterial = ReefCell._mats[0]
	var pm := paint(own) as ShaderMaterial
	for m in ReefCell._mats + [pm]: m.set_shader_parameter("morph_eye", eye)
	var view := ReefCell.view_of(fake, 60.0); fake.free()
	rc.pick_now(rc.global_transform.affine_inverse() * eye, view)
	var o: Vector3 = (s.reef.xf_local as Transform3D).origin
	var r: float = s.reef.r
	for i in rc._rids.size():
		var mm: MultiMesh = rc.draw_mm[i]; var st := 20 if mm.use_colors else 16
		var buf: PackedFloat32Array = rc._picked[i][0]; var n: int = rc._picked[i][1]
		var row := -1
		for j in n:
			if Vector3(buf[j * st + 3], buf[j * st + 7], buf[j * st + 11]).distance_to(o) < 1e-4 and absf(buf[j * st + st - 4] - r) < 1e-4: row = j; break
		RenderingServer.instance_set_visible(rc._rids[i], row >= 0)
		if row < 0: continue
		_used.append(mm.mesh.resource_path.get_file().get_basename())
		var one := buf.duplicate()
		for q in st: one[q] = buf[row * st + q]
		RenderingServer.multimesh_set_buffer(mm.get_rid(), one); mm.visible_instance_count = 1
		RenderingServer.instance_set_layer_mask(rc._rids[i], L_DRAWN)
		RenderingServer.instance_geometry_set_material_override(rc._rids[i], pm.get_rid())
	return func():
		for i in rc._rids.size():
			RenderingServer.instance_set_layer_mask(rc._rids[i], 1)
		rc.set_override(Callable()); rc._apply()

## ---- one paint for every light. A surface has one colour: the sun and the fill (sky, bounce: all that lights the shade) must fall on the
## same one. Each ground material is lit by the sun alone, then by the fill alone, beside the same shape in white under the same water; what is left
## after dividing the card out is the paint each light saw. (22 Dec: the sand's fill lit dry paint while the sun lit wet paint.)
func _light_check() -> void:
	var card_m := ShaderMaterial.new(); card_m.shader = load("res://look/seabed_surface.gdshader")
	card_m.set_shader_parameter("caustic_strength", 0.0); card_m.set_shader_parameter("sun_tint_k", 0.0)
	var black_m := card_m.duplicate() as ShaderMaterial; black_m.set_shader_parameter("tier_tint", Vector3.ZERO)      # what reaches the eye without the surface (the water between)
	var best := {}      # the largest piece near the anchor for each ground shader
	for gi in g.lagoon.find_children("*", "MeshInstance3D", true, false):
		if not gi.is_visible_in_tree() or gi.mesh == null: continue
		var m: Material = gi.get_active_material(0)
		var box: AABB = gi.global_transform * gi.get_aabb()
		if not m is ShaderMaterial or box.position.distance_to(g._dress.anchor_xform.origin) > 25.0: continue
		var sh := _shader_name((m as ShaderMaterial).shader)      # by the file it was made from: ProgramFit (24 Dec) gives materials their own copies
		if not best.has(sh) or box.size.length() > best[sh][1]: best[sh] = [gi, box.size.length()]
	var picks := best.values().map(func(q): return q[0])
	var sun: DirectionalLight3D = g.world_root.light
	sun.shadow_enabled = false; sun.layers |= L_DRAWN      # a camera sees only the lights on its own layers
	cam.attributes = g.world_root.cam_attr
	sv.use_hdr_2d = true
	for gi in picks:
		var p := _top_face(gi)
		cam.look_at_from_position(p + Vector3(0.3, 3.0, 0.3), p, Vector3.UP); cam.cull_mask = L_DRAWN
		var card := MeshInstance3D.new(); card.mesh = _bare(gi.mesh); card.material_override = card_m      # the same shape in white: the bounce depends on which way a face looks
		card.layers = 0; root.add_child(card); card.global_transform = gi.global_transform
		var row := {"id": String(gi.name), "shader": _shader_name((gi.get_active_material(0) as ShaderMaterial).shader), "depth": LagoonWaterField.SURFACE_Y - p.y}
		var keep: int = gi.layers; var ov: Material = gi.get_surface_override_material(0); var mo: Material = gi.material_override
		var own := (gi.get_active_material(0) as ShaderMaterial).duplicate() as ShaderMaterial
		for k in ["sun_tint_k", "caustic_strength"]: own.set_shader_parameter(k, 0.0)      # style A's warm sun and the light net are light, not paint
		gi.material_override = own
		for who in ["surface", "card", "black"]:
			gi.layers = L_DRAWN if who == "surface" else 0; card.layers = 0 if who == "surface" else L_DRAWN
			card.material_override = black_m if who == "black" else card_m
			sun.visible = false
			var fill := await _mean_grid()
			sun.visible = true; sun.light_cull_mask = 0xFFFFFFFF
			var both := await _mean_grid()
			row[who] = {"fill": fill, "both": both}
		gi.layers = keep; gi.material_override = mo; gi.set_surface_override_material(0, ov); card.free(); sun.visible = false
		rec.light.append(row)
		print("LIGHT ", row.id, " ", row.shader)

static func _shader_name(sh: Shader) -> String:      # a code-only copy (look/program_fit.gd) names the file it was made from
	if sh == null: return ""
	var path := sh.resource_path if sh.resource_path != "" else String(sh.get_meta("made_from", ""))
	return path.get_file()

static func _top_face(gi: MeshInstance3D) -> Vector3:      # the middle of its largest face that looks up
	var a := gi.mesh.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
	var top := gi.get_aabb().get_center(); var most := 0.0
	for t in range(0, ix.size(), 3):
		var i := ix[t]; var j := ix[t + 1]; var k := ix[t + 2]
		if (gi.global_basis * (n[i] + n[j] + n[k])).normalized().y < 0.8: continue
		var area := (v[j] - v[i]).cross(v[k] - v[i]).length()
		if area > most: most = area; top = (v[i] + v[j] + v[k]) / 3.0
	return gi.global_transform * top

static func _bare(m: Mesh) -> ArrayMesh:      # the shape alone, no vertex paint (white)
	var a := m.surface_get_arrays(0); var b := []; b.resize(Mesh.ARRAY_MAX)
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_INDEX]: b[k] = a[k]
	var out_ := ArrayMesh.new(); out_.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b); return out_

func _mean_grid() -> Array:      # linear rgb in 24 x 24 blocks (alpha 0 = nothing there)
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	await process_frame
	await RenderingServer.frame_post_draw
	var im := sv.get_texture().get_image(); im.convert(Image.FORMAT_RGBAF)
	im.resize(24, 24, Image.INTERPOLATE_TRILINEAR if im.has_mipmaps() else Image.INTERPOLATE_LANCZOS)
	var out_ := []
	for y in 24: for x in 24:
		var c := im.get_pixel(x, y); out_.append([c.r, c.g, c.b, c.a])
	return out_

## ---- the ledger: every thing the layout asks for, and what stands there
func _ledger() -> Dictionary:
	var dress: DressCell = g._dress
	var want := 0; var replaced := 0; var missing := []; var opts := OS.get_environment("AO_DRESS_OPT").split(",", false)
	for it in dress.manifest.get("items", []):
		var names := [String(it.p)]
		if it.has("with"): names.append_array(it["with"] if it["with"] is Array else [it["with"]])
		for p in names:
			want += 1
			if it.has("opt") and not (String(it.opt) in opts): missing.append({"p": p, "at": it.at, "why": "opt " + String(it.opt)}); continue
			var lf: Dictionary = dress.layered_floor      # what the built floor says it brings itself: not lost, laid by it
			if not lf.is_empty() and (String(lf.drop_role) in String(it.get("role", "")) or p in lf.drop_pieces or String(it.p) in lf.drop_pieces or dress._kind(p) in lf.drop_kinds): replaced += 1; continue
			if g.grass != null and g.grass.bare.has(p): replaced += 1; continue      # a grass tile whose ground is a path of open sand now
			var got := false
			for e in dress.items:
				if is_same(e.item, it) and e.p == p and not drawn_under(e.node).is_empty(): got = true; break
			if not got: missing.append({"p": p, "at": it.at, "why": "nothing drawn"})
	var reef := {"colonies": 0}
	for rc in lvl.reef_cells: reef.colonies += rc.seat.size()
	# reef colonies the cell builder took out after they were grown (its own report beside the cells)
	var rp := TestLevel.DEFAULT_REEF_DIR.path_join("cells_report.json")
	if not lvl.reef_cells.is_empty() and FileAccess.file_exists(rp):
		var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(rp)); var lost := 0
		for k in j.get("cells", {}): lost += int(j.cells[k].get("dropped_floating", 0)) + int(j.cells[k].get("outline", {}).get("dropped", 0))
		reef["dropped_by_builder"] = lost; reef["grown_from"] = String(j.get("grow", "")).get_file()
	# the parts of the reference scene (tests/made_vs_drawn_parts.json): there when a visible node of that name or script stands in the level
	var parts := []; var pj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/made_vs_drawn_parts.json"))
	var all := lvl.find_children("*", "", true, false)
	for p in pj.parts:
		for n in all:
			var sc: Script = n.get_script()
			if not (String(n.name).match(p.node) or (sc and String(sc.resource_path.get_file()).match(p.node))): continue
			if n is Node3D and not n.is_visible_in_tree(): continue
			parts.append(p.name); break
	return {"parts": parts, "dress_wanted": want, "dress_replaced": replaced, "dress_missing": missing, "reef": reef, "schools": g.school_nodes.size(), "shells": g._shells.count() if g._shells else 0}
