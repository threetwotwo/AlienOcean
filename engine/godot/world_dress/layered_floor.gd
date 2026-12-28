## Layered floor 0.3.0 (lagoon floor thread, 22 Dec 2026): the built lagoon floor (tools/floor/layered_floor.py: sand with relief, limestone
## plates, rubble) in place of the level's smooth sand tiles, from a pack written by tools/floor/game_floor.py. The lagoon's floor
## since 22 Dec (won blind against the plain sand, closer to the Blender key frame in 5 of 6 calls). AO_FLOOR_LAYERS=0 = the level's plain sand again;
## a pack folder = that pack.
##   - sand_*.glb   drawn in the level's own ground material; the level tiles it covers are taken out;
##   - plates.glb, rubble.glb, coral_rubble.glb   hard pieces in the dress rocks' material (DressCell.rock_material), vertex paint + near grain;
##   - every piece collides with its own drawn mesh (the pack is exact to 5 cm where it matters; no second set of shapes to drift).
## Rocks and cameras stand on the LEVEL's ground: the pack's relief was built round rocks standing there (game_floor.py "rock fit"). So the
## covered tiles' collision stays, on its own layer (LEVEL_GROUND), until the dress is seated; then release() frees it.
class_name LayeredFloor
extends Node3D

const DEFAULT_DIR := "res://assets/world/lagoon_floor"
const LEVEL_GROUND := 1 << 19
var stamp := {}
var stats := {"tris": 0, "replaced": 0}
var _level: Node3D = null
var _hard: Node3D = null

## The pack folder to lay ("" = off, AO_FLOOR_LAYERS=0).
static func wanted() -> String:
	var e := OS.get_environment("AO_FLOOR_LAYERS")
	return "" if e in ["0", "off"] else (DEFAULT_DIR if e in ["", "1"] else e)

## Is there something for the pack to replace: its own layout's dress, on the level's sand tiles? (another layout, the flat floor: no, and that is no fault)
static func fits(st: Dictionary, lagoon: Node3D, dress: DressCell) -> bool:
	return String(dress.manifest.get("name", "")) == String(st.get("layout", "")) and lagoon.find_child(String(st.replaces[0]), true, false) != null

## Lays the pack in dir under lagoon. null (and the level's floor untouched) when the pack is missing or was built for another layout.
static func lay(dir: String, lagoon: Node3D, dress: DressCell, ground: Material) -> LayeredFloor:
	var st: Dictionary = DressCell.load_manifest(dir.path_join("floor.json"))
	if st.is_empty(): push_error("LayeredFloor: no floor pack in " + dir); return null
	if not fits(st, lagoon, dress): return null
	var o: Array = st.anchor
	var off := dress.anchor_xform.origin.distance_to(Vector3(o[0], o[1], o[2]))
	var turn := absf(wrapf(rad_to_deg(dress.anchor_xform.basis.get_euler().y) - float(st.yaw_deg), -180.0, 180.0))
	if String(st.manifest) != String(dress.manifest.get("version", "")) or off > 0.01 or turn > 0.02:
		push_error("LayeredFloor: %s was built for layout %s at yaw %.3f, the dress is %s at %.3f: rebuild it (tools/floor/game_floor.py)" % [dir, st.manifest,
			st.yaw_deg, dress.manifest.get("version", "?"), rad_to_deg(dress.anchor_xform.basis.get_euler().y)])
		return null
	var f := LayeredFloor.new(); f.name = "LG_floor_layers"; f.stamp = st; lagoon.add_child(f)
	f._take_out_tiles(lagoon)
	f._hard = Node3D.new(); f._hard.name = "RockPavement"; lagoon.add_child(f._hard)   # beside the sand, not under it: whatever asks a collider's path "is this floor sand?" (shell beds, shot masks) must see rock
	dress.stand_on(st)
	ground = ground_of(st, ground)
	for nm in st.sand: f._piece(dir.path_join(nm), f, ground, false)
	for nm in st.hard: f._piece(dir.path_join(nm), f._hard, dress.rock_material(), true)
	print("LAYERED FLOOR ", dir, " ", f.stats)
	return f

## The ground's material for a pack's sand: with the coarse shell sand its mesh carries, and the sun's slope gain its ripples need (under water the sun stands high: at 1 they hardly show).
static func ground_of(st: Dictionary, ground: Material) -> Material:
	if ground == null or not (st.get("lag", false) or st.has("own_ripples")): return ground      # laid bare (a test asks only where the floor lies)
	var m: ShaderMaterial = with_lag(ground, float(st.get("lag_grain_m", 0.8))) if st.get("lag", false) else ground.duplicate(); m.set_shader_parameter("own_ripples", float(st.get("own_ripples", 0.0))); m.set_shader_parameter("ripple_rest", float(st.get("ripple_rest", 0.0)))
	if st.has("sand_paint"):   # the place's own sand, dry: [the sand, its darker patches], instead of the game's #f0e1c0
		for k in 2: var c := Color(String(st.sand_paint[k])).srgb_to_linear(); m.set_shader_parameter(["cSand", "cSandD"][k], Vector3(c.r, c.g, c.b))
	m.set_shader_parameter("slope_k", float(st.get("sand_slope", 1.0))); return m

## The ground's material for a mesh that carries the coarse shell sand (COLOR_0 = its paint, alpha = the share of plain sand), drawn as single pieces up close.
static var _lag: ImageTexture = null
static func with_lag(ground: Material, tile_m := 0.8) -> ShaderMaterial:
	var m := ground.duplicate() as ShaderMaterial; m.set_shader_parameter("lag_vertex", 1.0)
	if _lag == null:
		var img := Image.load_from_file("res://look/lag_grain.png")
		if img != null: img.generate_mipmaps(); _lag = ImageTexture.create_from_image(img)      # (one picture for every sand that wears it: each had its own until 28 Dec 2026)
	if _lag != null: m.set_shader_parameter("lag_grain", _lag); m.set_shader_parameter("lag_grain_m", tile_m)
	return m

func _take_out_tiles(lagoon: Node3D) -> void:
	_level = Node3D.new(); _level.name = "LevelGround"; add_child(_level)
	for mi in lagoon.find_children("LG_floor_*", "MeshInstance3D", true, false):
		if not (String(mi.name) in stamp.replaces): continue
		for b in mi.get_children():
			if b is StaticBody3D:
				b.reparent(_level); b.collision_layer = LEVEL_GROUND
		mi.free(); stats.replaced += 1
	if stats.replaced != stamp.replaces.size(): push_error("LayeredFloor: took out %d of %d level tiles" % [stats.replaced, stamp.replaces.size()])

func _piece(path: String, under: Node3D, mat: Material, hard: bool) -> void:
	var sc := GlbLoader.load_scene(path)   # with levels of detail, the sand too: it comes in pieces of 8.4 m (tools/floor/split_sand.py) whose open edges every level keeps, so they meet (tests/test_sand_pieces.gd)
	if sc == null: push_error("LayeredFloor: missing " + path); return
	under.add_child(sc)
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count(): mi.set_surface_override_material(s, mat)
		if not hard: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # nothing lies under the sand, and its ripples are too low to shade each other
		mi.create_trimesh_collision(); stats.tris += mi.mesh.get_faces().size() / 3
		if hard:
			for b in mi.get_children(): b.set_meta("substrate", "hard")   # corals root here, seagrass does not

## The dress is seated: the level's ground under this floor is done with.
func release() -> void:
	if _level: _level.free(); _level = null   # now, not at the frame's end: the first seagrass tile is seated in this frame
