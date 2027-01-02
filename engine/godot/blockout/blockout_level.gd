## Blockout level 0.1.0 (blockout kit, 22 Dec 2026): builds a whole test level from a plain record: ground, kit shapes, animals that
## stand in for the real ones, and where she starts. GameRoot.kit_level hands it the record (a sandbox's profile.json), so a level
## to test an idea is data, never a script. Record ("kit-level/1"), metres, x east / y north / z up from the level's middle,
## z 0 = the water's surface:
##   ground   {file, nx, ny, x0, y0, cell, trail = [[x, y, half width], ...] pale moving sand}: heights in cm, int16 little endian, base64 in a text file beside the record, south row first
##            "rock": [colour, colour of its cracks]: where the ground is steep and no wall covers it, it shows as rock of this colour (the default grey-brown stood as a strange stone among the Canyons' lilac walls)
##   shapes   [[kind, {params}, [x, y, z or null = on the ground], yaw degrees], ...]     kinds: blockout_kit.gd
##   colonies [{doing, second (what it does once it knows her), kind, species, label, at: [[x, y], ...], size, coral: [x, y, radius, height] (fish), flow_deg, params, seed}]
##   visitors [{doing, second, rolls, scale, species, label, route: [[x, y, z], ...], station: index, start_m, params, sleeps: {seed, lit_by: species of the glow colonies that show it}}]   (sleeps: it lies asleep at the station, blockout_sleeper.gd)
##   schools  [{species, at: [x, y, z], count, seed}]     the fish school sim (GameRoot.schools), a stand-in body where there is no asset
##   lives    {seed, station, hunts, animals}: animals with wants of their own that live with the rest (blockout_lives.gd, core/m35_lives)
##   days     whole days for the animals of `lives`, that go on while she is away (blockout_days.gd, core/m37_days)
##   bodies   {species: file}: the real body the colonies of that species wear here (1 unit long, nose to -Z; without the file the plain shape)
##   base     another record this one adds to; more {shapes: [...], colonies: [...]}: added to the base's own lists; less {colonies: [species, ...], shapes: [[x, y], ...]}: taken out of them
##   family   four clownfish with ranks, and their anemone (blockout_family.gd, core/m35_lives/family.gd)
##   perch    who sits on that anemone: the porcelain crab (blockout_perch.gd)
##   shift    fish that sleep in a cave by day and stream out at dusk (blockout_shift.gd, core/m35_lives/shift.gd)
##   graze    a small school that picks at sunlit stones and moves on together (blockout_graze.gd, core/m35_lives/graze.gd)
##   dwell    a few fish that keep to one place all day: large eyes under a roof, a digger on its sand (blockout_dwell.gd, core/m35_lives/shade.gd, digger.gd)
##   lamps    flashlight fish in a black cave (blockout_lamps.gd, core/m35_lives/lamps.gd)
##   bed_lux  {fish: lux, eel: lux}: the light at which the colonies of that kind go in for the night (a colony's own params win)
##   hours_per_second   how fast the day runs here (0 = it stands still)
##   items    [{species, label, what, at: [x, y, z]}]          things to take without harm that lie there from the start
##   forest   the giant coral trees (adapters/godot/coral_forest.gd)
##            "of": another level's record whose small corals these are, "from": as in ledges, "in": [[x0, y0, x1, y1], ...] the pieces of our ground that show them, "walls": [name, ...] and those that belong to these walls of it, all of them (tools/blockout/one_wall.py), "not": [kinds left out]
##   kelp     a file with a forest of giant kelp (adapters/godot/kelp_forest.gd, grown by tools/kelp/grow_kelp.py)
##   place    a file with a key picture's own stones, corals and soft life (adapters/godot/scene_place.gd); ground "drawn": [meshes that are this ground], "even": its water is lit as one depth (water.depth), as the picture was
##   beside   [files of the same kind]: parts of the place that belong to others than the picture's lead, each with its own stones, rubble, drifted sand ("ground"), "ways" (they win over the record's of that name) and "pools" of sun
##            (e.g. the big rocks on the way out of the calm garden, tools/rock_cast/way_part.py). The picture's own stones and sand stay as they are.
##            Works without a "place" too: a level of a plain grid and a forest (the Coral Trees) gets its rocks this way. With a "base" the paths count from the base's folder
##   swimmer  "girl" = she swims here as the finished girl (without it the grey stand-in; core/m04_body/body_lengths.gd choose)
##   doors    [{at: [x, y, z], r: m, to: a scene, arrive: {at, yaw}}]: swim there and the next place opens; arrive = where she comes out in it (adapters/godot/place_door.gd)
##   vessels  [{kind: "small_sub", at: [x, y, z], yaw: compass degrees}]: a sub that waits there; it stops before the doors (adapters/godot/vessel_rig.gd)
##   ledges   {dir, parts}: layered rock walls, baked by tools/blockout/canyons_level.py + coral_trees_bake.gd
##            "from": [x, y, turn]: they are another level's, whose zero lies at (x, y) here and whose east points turn degrees left of ours; "seen": m, past which they are not drawn; "closed": those of them that are seen from behind here, where they are open: they get a plain back
##   crowds   [{species, at, count, r, seed, params}]     schools of thousands on the graphics chip, open water only (blockout_crowd.gd)
##   light    a ready light the level wears (world_dress/light/<name>.json; its own "sun" and "water" win): WorldRoot.set_light
##   skins    {"ground": "sand", <a shape's file>: "rock" | "tree"}: that piece in the game's own material instead of plain grey
##   spawn    {at: [x, y, z], yaw: compass degrees she faces}
class_name BlockoutLevel
extends RefCounted

const AtlasPlugS := preload("res://adapters/godot/atlas_plug.gd")
const Kit := preload("res://blockout/blockout_kit.gd")
const Colony := preload("res://blockout/blockout_colony.gd")
const Visitor := preload("res://blockout/blockout_visitor.gd")
const Flake := preload("res://blockout/blockout_flake.gd")
const ScenePlaceS := preload("res://adapters/godot/scene_place.gd")
const PlaceDoorS := preload("res://adapters/godot/place_door.gd")
const FarLifeS := preload("res://adapters/godot/far_life.gd")

static func load_record(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: push_error("BlockoutLevel: no record at " + path); return {}
	var rec: Dictionary = JSON.parse_string(f.get_as_text())
	if rec.has("base"):                          # a level that is another one with something added (its own keys win)
		var b := load_record(rec.base); var more: Dictionary = rec.get("more", {}); _leave_out(rec); _leave_out(more); rec.erase("more"); b.merge(rec, true)
		for k in rec.get("less", {}): b[k] = Array(b.get(k, [])).filter(func(q): return not _less(q, rec.less[k]))
		for k in more: b[k] = Array(b.get(k, [])) + Array(more[k])
		for q: String in Array(rec.get("beside", [])) + Array(more.get("beside", [])): _beside(b, String(b["_dir"]).path_join(q))      # (paths count from the base's folder, as all its files do)
		return b
	rec["_dir"] = path.get_base_dir(); _leave_out(rec)
	for q: String in rec.get("beside", []): _beside(rec, String(rec["_dir"]).path_join(q))
	return rec

## AO_PARTS_OFF=way_broken,way_out: these parts ("beside", by their files' names) are left out, so that a speed test can time each (28 Dec 2026); ledges = the Canyons' first walls, forest = their corals.
static func _leave_out(rec: Dictionary) -> void:
	var off := OS.get_environment("AO_PARTS_OFF").split(",", false); for k: String in ["ledges", "forest"]: if k in off: rec.erase(k)
	if off.is_empty() or not rec.has("beside"): return
	rec["beside"] = Array(rec.beside).filter(func(q: String) -> bool: return not q.get_file().get_basename() in off)

## Is this thing of the base's among those the level leaves out ("less": {list: [...]})? A species' name leaves out all of its groups; {"species": s, "near": [x, y], "m": 12} only the one whose first animal is that near (28 Dec 2026).
static func _less(q, out: Array) -> bool:
	if not q is Dictionary: return [q[2][0], q[2][1]] in out
	for o in out:
		if o is String and o == q.get("species"): return true
		if o is Dictionary and o.species == q.get("species") and q.has("at") and Vector2(q.at[0][0], q.at[0][1]).distance_to(Vector2(o.near[0], o.near[1])) < float(o.m): return true
	return false

## A part of the place that is built and changed on its own (its file: "scene-place/1") says itself which ways lead through it and where the sun must stand on it; so the record that names it stays one line longer.
static func _beside(rec: Dictionary, file: String) -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(file)); if not d is Dictionary: push_error("BlockoutLevel: no part at " + file); return
	var ways: Dictionary = rec.get("ways", {}); ways.merge(d.get("ways", {}), true); rec["ways"] = ways
	if d.has("pools"): var sun: Dictionary = rec.get("sun", {}); sun["places"] = Array(sun.get("places", [])) + Array(d.pools); rec["sun"] = sun

## Record coordinates -> world: east = +x, north = -z, up = +y, the surface at surface_y.
static func world(p: Array, surface_y: float) -> Vector3: return Vector3(float(p[0]), float(p[2]) + surface_y, -float(p[1]))
## The frame a level's light is given in: its heights count from the sea's surface, as everywhere in the record. Without the surface's own height a pool of sun ("places") was worked out
## 2.4 m too deep and fell 1.6 m toward the sun of the thing it was aimed at (26 Dec; test T15)
static func light_frame(surface_y: float) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(0.0, surface_y, 0.0))
static func yaw_of(compass_deg: float) -> float: return -deg_to_rad(compass_deg)

## {spawn: feet, yaw, plugs: [nodes for GameRoot], schools, ground: heightfield params, height: Callable(x, z)}
static func build(parent: Node3D, rec: Dictionary, surface_y: float, lit := Callable()) -> Dictionary:
	var g: Dictionary = rec.ground
	var raw := Marshalls.base64_to_raw(FileAccess.get_file_as_string(String(rec.get("_dir", "res://")).path_join(g.file)).strip_edges())
	var nx := int(g.nx); var ny := int(g.ny)
	var h := PackedFloat32Array(); h.resize(nx * ny)
	for j in ny:                                 # the record runs south to north, the field runs north (-z) to south
		for i in nx:
			var cm := raw.decode_s16((j * nx + i) * 2)
			h[(ny - 1 - j) * nx + i] = NAN if cm == -32768 else cm * 0.01 + surface_y        # -32768 = a hole: no ground there (a cave's mouth)
	var fp := {"nx": nx, "nz": ny, "cell": float(g.cell), "x0": float(g.x0), "z0": -(float(g.y0) + (ny - 1) * float(g.cell)), "h": h}
	fp.even = bool(g.get("even", false))
	if g.has("trail"): fp.trail = g.trail.map(func(q): return [q[0], -q[1], q[2]])
	var skins: Dictionary = rec.get("skins", {})
	if skins.has("ground"): fp.skin = skins.ground
	fp.shade = g.get("shade", true)      # "ground": {"shade": false}: this floor throws no shadow of its own
	if not g.has("drawn"): Kit.build(parent, "heightfield", fp)      # "drawn": meshes that are this ground, drawn and solid by the place
	var height := func(x: float, z: float) -> float: return Kit.field_height(fp, x, z)
	for s in rec.get("shapes", []):
		var at: Array = s[2]
		var n := Node3D.new(); parent.add_child(n)
		n.position = Vector3(float(at[0]), (height.call(float(at[0]), -float(at[1])) if at[2] == null else float(at[2]) + surface_y), -float(at[1]))
		n.rotation.y = deg_to_rad(float(s[3]))
		var sp: Dictionary = s[1]
		if sp.has("file"): sp = sp.duplicate(); sp.skin = skins.get(sp.file, ""); sp.file = String(rec.get("_dir", "res://")).path_join(sp.file)
		Kit.build(n, s[0], sp)
	var out := {"plugs": [], "schools": [], "ground": fp, "height": height}
	if rec.has("light") or rec.has("water") or rec.has("sun"):
		WorldRoot.set_light(rec, light_frame(surface_y), parent); parent.tree_exiting.connect(func() -> void: WorldRoot.drop_level_water(parent))
	if lit.is_valid(): lit.call(fp)      # the world takes the light and the ground before anything is drawn
	if rec.has("place"):
		var n := ScenePlaceS.new(); n.field = fp; parent.add_child(n); var sp: Dictionary = rec.get("stones", {}); n.stone_paint = Vector3(float(sp.get("paint", 1.0)), float(sp.get("deep", 1.0)), float(sp.get("floor", 0.0))); n.stone_sand = String(sp.get("sand", "")); n.stone_form = float(sp.get("form", 0.0)); n.stone_sand_shade = float(sp.get("sand_shade", 0.8)); n.setup(String(rec.get("_dir", "res://")).path_join(rec.place), g.get("drawn", []), surface_y); out.plugs.append(n); out.place = n
	out.beside = []; var paint: Dictionary = rec.get("stones", {})
	for q: String in rec.get("beside", []):
		var b := ScenePlaceS.new(); b.part = true; b.at_side_of = out.get("place"); b.field = fp; b.stone_paint = Vector3(float(paint.get("paint", 1.0)), float(paint.get("deep", 1.0)), float(paint.get("floor", 0.0))); b.stone_sand = String(paint.get("sand", "")); b.stone_form = float(paint.get("form", 0.0)); b.stone_sand_shade = float(paint.get("sand_shade", 0.8)); b.stone_pits = float(paint.get("pits", 1.0)); b.stone_near = String(paint.get("near", "")); b.stone_shade = float(paint.get("shade", 1.0))
		parent.add_child(b); b.setup(String(rec.get("_dir", "res://")).path_join(q), [], surface_y); out.beside.append(b)
		if b.soft != null: out.plugs.append(b)      # its anemones live
	var stones: Array[ShaderMaterial] = []; if rec.has("ledges"): stones = _ledges(parent, rec.ledges, surface_y)
	if rec.get("ground", {}).has("rock"):      # its steep sides in the place's own stone
		var r: Array = rec.ground.rock; var law: Shader = load("res://look/ground_surface.gdshader")
		for q in parent.find_children("*", "MeshInstance3D", true, false):
			if q.material_override is ShaderMaterial and q.material_override.shader == law: q.material_override.set_shader_parameter("cRock", WorldTextures.lin(r[0])); q.material_override.set_shader_parameter("cCrev", WorldTextures.lin(r[1]))
	for q: String in g.get("sheets", []): _sheet(parent, q, surface_y, g.get("sheet_paint", []))
	if ScenePlaceS.cheap and parent.is_inside_tree():      # what wears the game's sand here: the fine sheets, then the ground under them (a place of its own has done its own: scene_place.gd)
		var sand: Shader = load("res://look/ground_surface.gdshader"); var lies := parent.find_children("*", "MeshInstance3D", true, false).filter(func(q): return q.material_override is ShaderMaterial and q.material_override.shader == sand)
		lies.sort_custom(func(a, b): return a.name.begins_with("Sand_") and not b.name.begins_with("Sand_"))
		var start = rec.get("spawn", {}).get("at")
		if not lies.is_empty(): GroundSplit.lay(parent, lies, Vector2(start[0], start[1]) if start != null else Vector2.INF)
	if rec.has("forest"): var w := CoralForest.new(); w.glow_k = float(rec.get("forest_glow", 1.0)); w.setup(_borrowed(rec.forest) if rec.forest.has("of") else rec.forest, surface_y); parent.add_child(w); out.forest = w
	if out.get("forest") != null and rec.get("ledges", {}).has("crust"): _crust(out.forest._giant(), rec.ledges.crust, stones[0]); out.forest.crusted = stones      # (the trees take the stone's tone where they stand on it, and their crust on it has their light at night)
	if rec.has("kelp") and KelpForest.on: var kf := KelpForest.new(); kf.setup(JSON.parse_string(FileAccess.get_file_as_string(String(rec.get("_dir", "res://")).path_join(rec.kelp))), surface_y); parent.add_child(kf); out.kelp = kf
	for d in rec.get("doors", []): var n := PlaceDoorS.new(); n.setup(d, surface_y); parent.add_child(n); out.plugs.append(n)
	for q in rec.get("vessels", []):
		var n = load("res://adapters/godot/vessel_rig.gd").new(); n.start = Transform3D(Basis(Vector3.UP, yaw_of(float(q.get("yaw", 0.0)))), world(q.at, surface_y)); n.doors = out.plugs.filter(func(d) -> bool: return d is PlaceDoorS); parent.add_child(n); out.plugs.append(n)
	var young = null
	if rec.has("forest") and rec.forest.has("sapling"): young = load("res://blockout/blockout_young.gd").new(); young.setup(rec, out.forest, surface_y); parent.add_child(young); out.plugs.append(young)
	var bl: Dictionary = rec.get("bed_lux", {})
	for c in rec.get("colonies", []) + (young.colony(rec) if young != null else []):
		var homes := PackedVector3Array(); var covers := PackedVector3Array()
		for a in c.at:
			var x := float(a[0]); var z := -float(a[1]); var y_ := float(a[1])
			if c.kind == "fish":
				var k: Array = c.coral
				var foot: float = height.call(float(k[0]), -float(k[1]))
				homes.append(Vector3(x, foot + float(a[2]), z))
				covers.append(Vector3(lerpf(float(k[0]), x, 0.55), foot + float(k[3]) * 0.55, lerpf(-float(k[1]), z, 0.55)))
			elif c.kind in ["glow", "rest"]:      # at: [x, y, z]; a glow hides where it is, a sleeper swims off along `away`
				var q := world(a, surface_y); homes.append(q); var aw: Array = c.get("away", [0, 0, 0]); covers.append(q + Vector3(float(aw[0]), float(aw[2]), -float(aw[1])))
			elif c.kind == "roof":                # at: [x, y, z], hiding = pressed up into the dark, off to one side, or gone along `away`
				var q := world(a, surface_y); homes.append(q); var hd: Array = c.get("away", []); covers.append(q + (Vector3(float(hd[0]), float(hd[2]), -float(hd[1])) if hd.size() == 3 else Vector3(0.9 * sin(x * 7.0), 0.45, 0.9 * cos(y_ * 7.0))))
			else:
				var p := Vector3(x, float(a[2]) + surface_y if a.size() > 2 else height.call(x, z), z); homes.append(p); covers.append(p)
		var n = Colony.new()
		var fd := deg_to_rad(float(c.get("flow_deg", 90.0)))      # compass: where the water comes from
		n.setup(c.kind, homes, covers, int(c.get("seed", 1)), {"species": c.species, "label": c.label, "fish": c.get("fish", {}), "size": float(c.get("size", 0.7)), "flow": Vector3(sin(fd), 0, -cos(fd)), "tint": c.get("tint", []), "dim": c.get("dim", 0.06), "late": c.get("late", 0.0), "throw": c.get("throw", 0.0), "body": c.get("body", rec.get("bodies", {}).get(c.species, "")), "beds": c.get("beds", []), "doing": c.get("doing", "feeding"), "second": c.get("second", ""), "params": c.get("params", {}).merged({"bed_lux": float(bl[c.kind])}) if bl.has(c.kind) else c.get("params", {})})
		parent.add_child(n); out.plugs.append(n)
	var nth := 0
	for v in rec.get("visitors", []):
		var route := PackedVector3Array(); v.params = v.get("params", {}).duplicate(); nth += 1
		if not v.params.has("who"): v.params.who = preload("res://core/m36_individual/individual.gd").of(String(rec.get("id", "")).hash(), nth)      # which one of its kind (core/m08_wary/nature.gd)
		for p in v.route: route.append(world(p, surface_y))
		var n = load("res://blockout/blockout_sleeper.gd").new() if v.has("sleeps") else Visitor.new(); n.species = v.species; n.label = v.label; n.scale_k = float(v.get("scale", 1.0))
		n.doing = v.get("doing", n.doing); n.second = v.get("second", ""); n.rolls = v.get("rolls", false); n.on_way = v.get("on_way", n.on_way)
		if v.has("sleeps"): n.lie(route, int(v.station), v, out.plugs)
		else: n.brain.setup(route, int(v.station), v.get("params", {}), float(v.get("start_m", 0.0)))
		parent.add_child(n); out.plugs.append(n)
	for q in rec.get("items", []):               # things to take that lie there from the start
		var n = Flake.new(); n.species = q.species; n.label = q.label; n.what = q.what; n.position = world(q.at, surface_y)
		parent.add_child(n); out.plugs.append(n)
	if rec.has("lives"):                         # free animals that live with the ones above (blockout_lives.gd)
		var n = load("res://blockout/blockout_lives.gd").new(); n.setup(rec.lives, rec, out, surface_y); parent.add_child(n); out.plugs.append(n)
		if rec.has("days"):
			var dn = load("res://blockout/blockout_days.gd").new(); dn.setup(rec.days, rec, n, surface_y, height); parent.add_child(dn); out.plugs.append(dn)
			for x in dn.nodes: parent.add_child(x); out.plugs.append(x)
	if rec.has("shift"):
		var n = load("res://blockout/blockout_shift.gd").new(); n.setup(rec.shift, surface_y); parent.add_child(n); out.plugs.append(n)
	if rec.has("heap"):
		var n = load("res://blockout/blockout_heap.gd").new(); n.setup(rec.heap, surface_y, height); parent.add_child(n); out.plugs.append(n)
	if rec.has("bloom"):
		var n = load("res://blockout/blockout_bloom.gd").new(); n.setup(rec.bloom, surface_y, out.forest); parent.add_child(n); out.plugs.append(n)
		if young != null: young.eggs = n.bloom
	if rec.has("round"):                         # a small group on a round of its own (blockout_round.gd)
		var n = load("res://blockout/blockout_round.gd").new(); n.setup(rec.round, surface_y); parent.add_child(n); out.plugs.append(n)
	if rec.has("family"):                        # a clownfish family in its anemone, with the game's own fish and faces (blockout_family.gd)
		var n = load("res://blockout/blockout_family.gd").new(); n.setup(rec.family, surface_y, height); parent.add_child(n); out.plugs.append(n)
		if rec.has("perch"):                     # ... and who sits on that anemone (blockout_perch.gd)
			var q = load("res://blockout/blockout_perch.gd").new(); q.setup(rec.perch, n, OS.get_environment("PERCH_WHO")); parent.add_child(q); out.plugs.append(q)
	for more in rec.get("families", []):         # more such homes, each with its own fish and its own kind of anemone (record as "family")
		var n = load("res://blockout/blockout_family.gd").new(); n.setup(more, surface_y, height); parent.add_child(n); out.plugs.append(n)
	if rec.has("meeting"):                       # a loose group of snappers, and the one that comes to look at her (blockout_meeting.gd)
		var n = load("res://blockout/blockout_meeting.gd").new(); n.setup(rec.meeting, surface_y, height); parent.add_child(n); out.plugs.append(n)
	if rec.has("graze"):                         # a school that grazes the sunlit stones (blockout_graze.gd)
		var n = load("res://blockout/blockout_graze.gd").new(); n.setup(rec.graze, surface_y, String(rec.get("_dir", "res://"))); parent.add_child(n); out.plugs.append(n)
	if rec.has("shells"):                        # single shrimps and crabs, each on its own spot (blockout_shells.gd)
		var n = load("res://blockout/blockout_shells.gd").new(); n.setup(String(rec.shells)); parent.add_child(n); out.plugs.append(n)
	if rec.has("place") and rec.has("dwell") and parent.is_inside_tree(): FirstPicture.rest(parent.get_tree())      # the animals in two goes: in one picture the garden's took 50.7 of 64 KB (tools/perf_runner/handover_count, 1 Jan 2027)
	for q in rec.get("dwell", []):               # a few fish that keep to one place all day (blockout_dwell.gd)
		var n = load("res://blockout/blockout_dwell.gd").new(); n.setup(q, surface_y, String(rec.get("_dir", "res://"))); parent.add_child(n); out.plugs.append(n)
	if rec.has("tempter"):                       # one fish that waits where ways part and goes home down the wrong one (blockout_tempter.gd)
		var n = load("res://blockout/blockout_tempter.gd").new(); n.setup(rec.tempter, surface_y); parent.add_child(n); out.plugs.append(n)
	for q in rec.get("duo", []):                 # two small walkers that share a hollow (blockout_duo.gd)
		var n = load("res://blockout/blockout_duo.gd").new(); n.setup(q, surface_y, String(rec.get("_dir", "res://"))); parent.add_child(n); out.plugs.append(n)
	if AtlasPlugS.wanted(rec): var n := AtlasPlugS.new(); parent.add_child(n); out.plugs.append(n)      # Atlas keeps her company here
	for q in rec.get("hang", []):                # a cloud of small fish in the shade under a roof (blockout_hang.gd)
		var n = load("res://blockout/blockout_hang.gd").new(); n.setup(q, surface_y); parent.add_child(n); out.plugs.append(n)
	if rec.has("lamps"):
		var n = load("res://blockout/blockout_lamps.gd").new(); n.setup(rec.lamps, surface_y); parent.add_child(n); out.plugs.append(n)
	if rec.has("far_life"):                      # groups of fish that are always somewhere in the distance (adapters/godot/far_life.gd)
		var fl: Array = JSON.parse_string(FileAccess.get_file_as_string(rec.far_life)).far_life if rec.far_life is String else rec.far_life
		var n := FarLifeS.new(); n.setup(fl, surface_y, height); parent.add_child(n); out.plugs.append(n)
	for q in rec.get("giants", []):              # one large animal on a quiet round of its own (blockout_giant.gd)
		var n = load("res://blockout/blockout_giant.gd").new(); n.setup(q, surface_y); parent.add_child(n); out.plugs.append(n)
	for q in rec.get("crowds", []):              # a school of thousands in open water, on the graphics chip (blockout_crowd.gd)
		var n = load("res://blockout/blockout_crowd.gd").new(); n.setup(q, surface_y, height); parent.add_child(n); out.plugs.append(n)
	for q in rec.get("schools", []):
		var c: Dictionary = q.duplicate(); c.erase("at"); c.home = world(q.at, surface_y); out.schools.append(c)
	var start: Dictionary = PlaceDoorS.start_of(rec.spawn)      # the start, or where the door she came through lets her out
	out.spawn = world(start.at, surface_y); out.yaw = yaw_of(float(start.yaw))
	return out

## A piece of the ground in finer grain than its 1 m cells, laid over them: real ripples as height ("sheets": [files without .res, beside them _col.res]). The drawn ripples stay off there.
static func _sheet(parent: Node3D, path: String, surface_y: float, paint: Array) -> void:      # paint: the sheet's own dry sand, [the sand, its darker patches]; empty = the game's
	if not ResourceLoader.exists(path + ".res"): push_warning("no sand sheet " + path + ": run tools/fetch_assets.py"); return
	var mi := MeshInstance3D.new(); mi.mesh = load(path + ".res") if SandMarks.FACES else CornerOrder.mesh(load(path + ".res")); mi.position.y = surface_y; mi.lod_bias = 2.0; mi.name = "Sand_" + path.get_file(); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = LayeredFloor.ground_of({"own_ripples": 1.0}.merged({"sand_paint": paint} if paint.size() == 2 else {}), WorldTextures.make_material("res://assets/world/worldtex")); mi.set_meta("substrate", "soft"); parent.add_child(mi)
	var sb := StaticBody3D.new(); sb.name = "Sand"; sb.collision_layer = 1; sb.position.y = surface_y; sb.set_meta("substrate", "soft"); var cs := CollisionShape3D.new(); cs.shape = load(path + "_col.res"); sb.add_child(cs); parent.add_child(sb)

## The same surface seen from its other side.
static func _turned(m: Mesh) -> ArrayMesh:
	var a := m.surface_get_arrays(0); var i: PackedInt32Array = a[Mesh.ARRAY_INDEX]; i.reverse(); a[Mesh.ARRAY_INDEX] = i; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for k in n.size(): n[k] = -n[k]
	a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TANGENT] = null; var o := ArrayMesh.new(); o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return o

## Another level's small corals, where they stand on our ground: one list for both, so what she sees from afar is what she comes to.
static func _borrowed(q: Dictionary) -> Dictionary:
	var f: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(q.of)) as Dictionary).forest.duplicate(); var a := deg_to_rad(float(q.from[2])); var o := Vector2(q.from[0], q.from[1]); var life := []
	var turned := func(v: Array, by: Vector2) -> Array: var h := Vector2(v[0], v[1]).rotated(a) + by; return [h.x, h.y, v[2]]
	for r: Array in f.life:
		if q.get("not", []).any(func(k: String) -> bool: return String(r[0]).begins_with(k)): continue
		var p: Array = turned.call(r[1], o)
		if q.get("gone", []).any(func(g: Array) -> bool: return Vector3(g[0], g[1], g[2]).distance_squared_to(Vector3(p[0], p[1], p[2])) < 0.01): continue      # "gone": those whose rock is not there as it is here (a stone fell, tools/blockout/wall_solid.py): they would hang in the water
		if r.size() > 7 and r[7] in q.get("walls", []): pass
		elif r.size() > 7 or not q["in"].any(func(b: Array) -> bool: return p[0] > b[0] and p[1] > b[1] and p[0] < b[2] and p[1] < b[3]): continue
		var n := r.duplicate(); n[1] = p; n[2] = turned.call(r[2], Vector2.ZERO); if n.size() > 6 and n[6] is Array: n[6] = turned.call(r[6], Vector2.ZERO)
		life.append(n)
	f.trees = []; f.life = life; return f.merged(q, true)      # (its own "fine" and "shade_m" win: from here they are looked at from farther off)

## What grows on these rocks runs out over them: "crust": the line tools/rock_cast/crust_map.py prints ({"map": path without _c.png and _y.png, "at", "size", "y", "reach"}, "k": how far, 1 as it is)
## `beside`: a skin that wears this crust already; its two pictures are shared, not kept twice.
static func _crust(mat: ShaderMaterial, q: Dictionary, beside: ShaderMaterial = null) -> void:
	for k: String in ["c", "y"]: mat.set_shader_parameter("crust_" + k, beside.get_shader_parameter("crust_" + k) if beside != null else ImageTexture.create_from_image(Image.load_from_file("%s_%s.png" % [q.map, k])))
	mat.set_shader_parameter("crust_at", Vector4(q.at[0], -q.at[1], q.size[0], q.size[1])); mat.set_shader_parameter("crust_h", Vector3(q.y[0] + LagoonWaterField.SURFACE_Y, q.y[1] + LagoonWaterField.SURFACE_Y, q.reach)); mat.set_shader_parameter("crust_k", float(q.get("k", 1.0)))

## Walls of real layered rock: each piece with its own levels of detail, in the reef rocks' material, solid from both sides.
static func _ledges(parent: Node3D, q: Dictionary, surface_y: float) -> Array[ShaderMaterial]:
	var mat := Kit._skin("rock"); var c := DressCell.new(); var stone := String(q.get("stone", q.dir)); mat.set_shader_parameter("wide_c", c._image_tex(stone.path_join("stone_c.png"))); mat.set_shader_parameter("wide_n", c._image_tex(stone.path_join("stone_n.png"), true))      # "stone": the folder of another place whose stone it shares
	mat.set_shader_parameter("wide_top", c._image_tex("res://assets/world/worldtex/T_Rock_Grown_BC.png")); mat.set_shader_parameter("wide_k", 1.0); mat.set_shader_parameter("hue_k", float(q.get("hue", 1.0)))
	if q.has("crust"):      # (before the copies for "other" are made; a program of its own, so no other rock carries it)
		mat.shader = ProgramOf.text(mat.shader.code.replace("shader_type spatial;", "shader_type spatial;\n#define CRUST"), mat.shader); _crust(mat, q.crust)
	var other := []      # "other": [{"begins": "cave", "stone": "pores", "tile": 3.0, "hue": 1.0}]: parts whose names begin so wear another tile of the same folder (<stone>_c.png, <stone>_n.png), on their sides and tops
	for o: Dictionary in q.get("other", []):
		var m: ShaderMaterial = mat.duplicate(); var own := c._image_tex(stone.path_join(o.stone + "_c.png")); m.set_shader_parameter("wide_c", own); m.set_shader_parameter("wide_top", own); m.set_shader_parameter("wide_top_own", 1.0); m.set_shader_parameter("wide_n", c._image_tex(stone.path_join(o.stone + "_n.png"), true))
		m.set_shader_parameter("wide_tile", float(o.get("tile", 3.0))); m.set_shader_parameter("wide_top_tile", float(o.get("tile", 3.0))); m.set_shader_parameter("hue_k", float(o.get("hue", 1.0))); m.set_shader_parameter("wide_paint", 2.0 * float(o.get("tone", 1.0))); if o.has("bump"): m.set_shader_parameter("wide_bump", float(o.bump))
		m.set_shader_parameter("paint_floor", float(o.get("floor", 0.0)))      # "floor": as in "stones": in the shade it is never painted darker
		if o.has("one"): m.set_shader_parameter("wide_one", float(o.one))
		if o.has("holes"):      # "holes": metres its pits go down; a program of its own, so no other rock carries it
			m.shader = ProgramOf.text(m.shader.code.replace("shader_type spatial;", "shader_type spatial;\n#define WIDE_HOLES"), m.shader); m.set_shader_parameter("wide_holes", float(o.holes))
		if o.has("top_soft"): m.set_shader_parameter("wide_top_soft", float(o.top_soft))
		other.append([String(o.begins), m])
	c.free()
	var o_: Array = q.get("from", [0, 0, 0]); var stand := Transform3D(Basis(Vector3.UP, deg_to_rad(float(o_[2]))), Vector3(float(o_[0]), surface_y, -float(o_[1]))); var seen := float(q.get("seen", 0.0)); var fine := float(q.get("fine", 3.0))      # "fine": x the engine's own switch distances of the levels of detail
	for f: String in q.parts:
		var path := String(q.dir).path_join(f)
		if not ResourceLoader.exists(path + ".res"): push_warning("no wall " + path + ": run tools/fetch_assets.py"); continue
		var grown := String(q.get("turf", "")).path_join(f + ".res"); if q.has("turf") and OS.get_environment("AO_WALL_TURF") != "0" and ResourceLoader.exists(grown): path = grown.trim_suffix(".res")      # "turf": a folder of the same walls with turf in their colours (tools/reef/kit/wall_moss.py); AO_WALL_TURF=0 shows them bare
		var mi := MeshInstance3D.new(); mi.mesh = CornerOrder.mesh(load(path + ".res")); path = String(q.dir).path_join(f); mi.material_override = mat; mi.transform = stand; mi.visibility_range_end = seen; mi.lod_bias = fine; for o in other: if f.begins_with(o[0]): mi.material_override = o[1]
		mi.name = "Rock_" + f; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; parent.add_child(mi)
		var sh := MeshInstance3D.new(); sh.mesh = CornerOrder.mesh(load(path + "_shade.res")); sh.transform = stand; sh.visibility_range_end = seen; sh.lod_bias = fine; sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; parent.add_child(sh)
		if f in q.get("closed", []): var bk := MeshInstance3D.new(); bk.name = "Rock_back_" + f; bk.mesh = _turned(sh.mesh); bk.material_override = mi.material_override; bk.transform = stand; bk.visibility_range_end = seen; bk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; parent.add_child(bk)
		var sb := StaticBody3D.new(); sb.name = "Rock"; sb.collision_layer = 1; sb.transform = stand; var cs := CollisionShape3D.new(); cs.shape = load(path + "_col.res"); sb.add_child(cs); parent.add_child(sb)
	var skins: Array[ShaderMaterial] = [mat]; for o in other: skins.append(o[1])
	return skins
