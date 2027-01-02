## Scene place 0.1.0 (thread "Make the calm garden playable", 24 Dec 2026): a key picture's own arrangement as a place to swim in.
## The key frame stage (tools/keyframe_stage.gd) stands a picture up as thousands of single things for one camera. This builds the same list for play:
## corals and shells in one ReefCell (batches, each at the level its distance asks for, light shadows, solid), stones in the reef rocks' baked skin and solid,
## soft corals and anemones alive (SoftLife), and the ground as the picture has it.
## File ("scene-place/1", written by a tool from the picture's scene, e.g. tools/blockout/calm_garden_level.py). Record frame: x right/east, y away/north, z over the sea.
##   stones [{piece, at, coat: the ruling colour of its corals, if the piece has one}]   reef [{file, start: metres where each level begins at scale 1 for the picture's own lens (here only how many levels there are: see FINE), fine: this one kind keeps each level so many times as far (default 1; a clam's painted ribs are finer than its coarse triangles and vanish), solid, to: metres where the last one ends (0 = the water's end), at: [...]}]
##   a stone's "veil" (m): how high sand may lie on its foot, where it stands only a hand out of the sand (else by its size). rubble [{piece, coat, fresh: 1 = fell lately, at: [...]}] = what fell off the stones (tools/rock_cast/rock_fall.py); a stone's "scars" [[x, y, z, size]] = where
##   ground [meshes of its own, over those the level names]: the sand drifted against a part's rocks. A part beside a picture's place (at_side_of) has no corals to run, wears that place's sand and changes nothing of it
##   soft [{kind, dye, at: [...]}]   sand = what this ground asks of the sand (LayeredFloor.ground_of)        at = 3 x 4, row major        fans_swing: how far the sea fans and whips bend with the water, 0 = still .. 1 (ReefCell.swing; AO_REEF_SWAY=<number> wins, for tests)
class_name ScenePlace
extends Node3D

const MAT := "res://world_dress/scene_place_coral.tres"
const LAYOUT := "res://world_dress/lagoon_v8.json"
const PIECES := "res://assets/world/lagoon_keyframe"
const AXES := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))      # z up -> y up
const CHUNK := 8.0          # m: solids go in by squares this wide (ReefCell.fill)
const LENS := 0.7536        # tan of half the height of the game's own view (74 degrees): the levels' distances are worked out for it and follow a zoom (ReefCell.lens)
const FINE := 1.4           # a coral shows its next level where it is FINE x sqrt(that level's triangles) pixels wide on a picture 540 high. The picture's own distances were made for a lens half as wide:
                            # used here they drew 4.4 M triangles of coral from the middle of the calm garden, this 2.2 M; at 2.0 the bushes showed their facets (24 Dec 2026)
const SKIN := 2.4           # square metres of skin on a branching coral 1 m wide: one with more (an old bush, all fine arms) keeps its nearer levels longer, by its skin and not by its width, or its arms turn to shards
const NEAR := "_fine.glb"    # a file beside a coral that carries a finer shape for close by (tools/reef/kit/near_level.py): its level -1, so what counts levels (shadows, the mirror) goes on as without it
const NEAR_FAR := 1.6        # ... and so many times as far as the rule for the other levels asks: at 2.5 m a finger coral's ends were still hexagons, 15 pixels a side (27 Dec 2026)
const SMALL := 0.12         # m: what stands lower than this is no obstacle

var part := false                        # a part of a level (blockout/blockout_level.gd "beside"), not a picture's own place
var at_side_of: ScenePlace = null         # the picture's place such a part stands beside; null in a level that has none (the Coral Trees: a grid for ground and a forest)
var stamp := {}                          # what its ground asks of the sand (LayeredFloor.ground_of)
var cell: ReefCell; var soft: SoftLife; var bodies: PolypField = null; var game: Node = null
var stats := {"stones": 0, "corals": 0, "kinds": 0, "soft": 0, "solids": 0, "ms": 0}
var lift := 0.0
var sand_slope := 1.0                    # what this ground's sand asks of the sun (LayeredFloor.ground_of), for the dust at a stone's foot
const ISLAND := 16.0                      # m: from here on a rock is as big as an island. Its baked skin has a texel every 1.8 cm, blurred from 8 m on (two blind critics: "stretched and blurry"), so close to she sees the pitted stone of the canyon's walls on it: one rock from here to there
const ISLAND_NEAR := {"wide_c": "res://assets/world/canyons/pores_c.png", "wide_n": "res://assets/world/canyons/pores_n.png", "wide_top": "res://assets/world/canyons/pores_c.png", "wide_k": 1.0, "wide_tile": 3.0, "wide_top_tile": 3.0, "wide_top_own": 1.0}
const JOIN := 0.16                       # m: the band in which a rock of the cast runs into the sand (look/rock_surface.gdshader blend_h); a quarter wider on one as big as an island (twice as wide drew a smear)
var rise := ""                           # beside a drifted sand mesh: how much higher the drawn sand lies than the ground's grid there
var drifted := false                     # real sand is drifted against its rocks (tools/rock_cast/sand_bank.py)
var field := {}                          # the ground's grid (BlockoutKit.field_height), for the same dust: it lies where the two meet
var stone_sand := ""                     # the level's "stones": {"sand": "cbb38a"}: the colour of the sand that lies on its rocks and in their fresh breaks, "" = the calm garden's (rock_surface.gdshader dust_c). Rock and ground take their light by different laws, so each place says its own: the ground's paint (BIBLE sand and sand_d, their mean), wet, x the light's "sand", then looked at beside the sand by day AND by night (picked in the sun alone it was a fifth too light and stood round the rock at night as a pale rim): with the garden's, sand on rock lay in the Coral Trees like a sheet of mint (27 Dec 2026)
var stone_near := ""                     # the level's "stones": {"near": "res://.../crust"}: another close-up skin for its big rocks (…_c.png, …_n.png, 4 m wide), layered ones too; "" = the pores
var stone_sand_shade := 0.8              # the level's "stones": {"sand_shade": 0.3}: how much of the rock's own broad shade that sand takes (dust_shade). 0.8 between the knobs of big rocks; less where beds lie low and level in the sand (calm garden, 28 Dec): their paint was baked before the sand lay on them, and the sand over their ends came out a third too dark, a grey slab
var stone_form := 0.0                    # the level's "stones": {"form": 1}: the soft light falls on every bump of its rocks, as the sun does (rock_surface.gdshader shade_form): for caves, where most rock lies out of the sun
var stone_pits := 1.0                    # the level's "stones": {"pits": 0.5}: how dark and deep the pits of its big rocks are close by (rock_surface.gdshader wide_pits, wide_bump): in the Coral Trees the rock is the quiet part of the picture (Gary, 27 Dec: "Tasteful.")
var stone_shade := 1.0                   # the level's "stones": {"shade": 0.55}: how much darker the foot of its big rocks is painted where it comes down to the sand (rock_surface.gdshader under_k). Under crowns little light comes there anyway, and both together made black patches
var stone_paint := Vector3(1, 1, 0)      # the level's "stones": {"paint": 0.85, "deep": 1.7, "floor": 0.06}: its bare stones wear paint x (their own colour to the power deep), nowhere darker than floor; 1, 1, 0 = as painted (look/rock_surface.gdshader)

static func _xf(m: Array, up: float) -> Transform3D:
	var b := Basis(Vector3(m[0], m[4], m[8]), Vector3(m[1], m[5], m[9]), Vector3(m[2], m[6], m[10]))
	return Transform3D(AXES * b * AXES.inverse(), Vector3(m[3], float(m[11]) + up, -float(m[7])))

func setup(path: String, ground: Array, surface_y: float) -> void:
	name = "ScenePlace"; lift = surface_y; var t0 := Time.get_ticks_msec()
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var own_sand: Dictionary = d.get("stone_sand", {}); stone_sand = String(own_sand.get("sand", stone_sand)); stone_sand_shade = float(own_sand.get("sand_shade", stone_sand_shade))      # a part's own "stone_sand" {"sand", "sand_shade"}: the garden's cream lay round the feet along the way out like scraps of paper (29 Dec 2026)
	stamp = d.get("sand", at_side_of.stamp if at_side_of != null else {}); FirstPicture.rest(get_tree()); _ground(ground + d.get("ground", []), stamp); _cheap_sand(); FirstPicture.rest(get_tree()); sand_slope = float(stamp.get("sand_slope", 1.0)); _stones(d.stones, d.get("rubble", [])); FirstPicture.rest(get_tree())
	if part and d.has("reef") and OS.get_environment("AO_BESIDE_REEF") != "0": var own_ := GlbLoader.lods; GlbLoader.lods = false; _reef(d.reef); GlbLoader.lods = own_      # what grows on this part's own rocks (kit/moss.py); AO_BESIDE_REEF=0 leaves it out, to time it
	if part and d.has("soft"): _soft(d.soft)
	if CaveTufts.ON:
		for f: String in d.get("tufts", []): var t := CaveTufts.stand(path.get_base_dir().path_join(f)); if t != null: add_child(t)      # soft growth in the gaps of its heaps (tools/reef/kit/cave_tufts.py)
	KeptShade.take.call_deferred(self)
	if part: name = "Beside_" + path.get_file().get_basename(); stats.ms = Time.get_ticks_msec() - t0; print("SCENE PLACE ", name, " ", stats); return
	var own := GlbLoader.lods; GlbLoader.lods = false; ReefCell.swing = ReefCell.swing_of(float(d.get("fans_swing", 0.0))); _reef(d.reef); GlbLoader.lods = own; FirstPicture.rest(get_tree())      # (corals bring their own far levels)
	_soft(d.soft); stats.ms = Time.get_ticks_msec() - t0; print("SCENE PLACE ", stats)

## [mesh, its place in the file] of what is drawn, and the bodies' blocks (points in the file's frame).
static func _read(file: String, tangents := false) -> Dictionary:
	return Kept.thing("read %s %s %s%s" % [file, tangents, GlbLoader.lods, "" if CornerOrder.on else " as it came"], [file] + BY, _read_now.bind(file, tangents)) if FileAccess.file_exists(file) else _read_now(file, tangents)
## What is worked out from a stone's file is kept on disk (adapters/godot/kept.gd), until the file or one of these is another. what: with its scale, and all that is asked
const BY := ["res://adapters/godot/scene_place.gd", "res://world_dress/shadow_copy.gd", "res://adapters/godot/glb_loader.gd", "res://adapters/godot/corner_order.gd"]
static func _of_stone(mi: MeshInstance3D, what: String, make: Callable) -> Variant:
	var from: Array = mi.get_meta("from"); return Kept.thing("%s %s %d %s %.6f" % [what, from[0], from[1], GlbLoader.lods, mi.transform.basis.x.length()], [from[0]] + BY, make)
static func _read_now(file: String, tangents: bool) -> Dictionary:
	var out := {"drawn": [], "blocks": []}; var sc := GlbLoader.load_scene(file, tangents)
	if sc == null: push_error("ScenePlace: no file %s: run tools/fetch_assets.py" % file); return out
	for mi: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false):
		var x := mi.transform; var q := mi.get_parent()
		while q != null and q is Node3D and q != sc: x = q.transform * x; q = q.get_parent()
		if "_COL" in String(mi.name) or String(mi.name).ends_with("_TRI"): out.blocks.append(x * mi.mesh.get_faces())
		else: out.drawn.append([mi.mesh, x])
	sc.free(); return out

func _ground(files: Array, stamp_: Dictionary) -> void:
	var plain := WorldTextures.make_material("res://assets/world/worldtex"); var i := 0
	for f in files:      # the first is the picture's own sand, with its ripples built in; the others wear the drawn ones
		var own := stamp_.duplicate(); if i > 0 or part: own["own_ripples"] = 0.0; own["ripple_rest"] = 1.0
		for q in _read(f).drawn:
			var mi := MeshInstance3D.new(); mi.mesh = q[0]; mi.transform = q[1]; mi.position.y += lift; mi.material_override = LayeredFloor.ground_of(own, plain) if not stamp_.is_empty() else plain
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.name = "Sand%d" % i; add_child(mi)
			if q[0].surface_get_format(0) & Mesh.ARRAY_FORMAT_TEX_UV2: drifted = true; rise = f.get_basename() + ".sand"; mi.set_instance_shader_parameter("contact_k", 1.0)      # sand drifted against rock (tools/rock_cast/sand_bank.py) knows how much of the sky the rock takes
			_solid(mi, q[0].create_trimesh_shape()); SandTiles.give(mi); sands.append(mi)
		i += 1

## What the lagoon's floor has had since November, and no place built from a record had until 28 Dec 2026: the sand's fixed noise read from a picture baked once (SandBake), and plain sand drawn without the
## rock, turf and rubble its one program can also draw (GroundSplit). The garden's sand cost 5 to 8 of 40 ms on the Mac without them. The picture is the same. The bake lies over the sand she swims
## close to (GroundSplit.lay). AO_PLACE_SAND=0 = as before.
static var cheap := OS.get_environment("AO_PLACE_SAND") != "0"
var sands: Array[MeshInstance3D] = []; var sand_split: GroundSplit = null; var sand_bake: SandBake = null
func _cheap_sand() -> void:
	if not cheap or sands.is_empty() or not is_inside_tree(): return
	sand_split = GroundSplit.lay(self, sands); sand_bake = sand_split.bake

func _solid(mi: MeshInstance3D, sh: Shape3D) -> void:
	var b := StaticBody3D.new(); b.name = String(mi.name) + "_solid"; b.collision_layer = 1; var cs := CollisionShape3D.new(); cs.shape = sh; b.add_child(cs)
	mi.set_meta("substrate", "soft"); b.set_meta("substrate", "soft"); mi.add_child(b); stats.solids += 1      # some plants of the picture stand in the stones' sand pockets

## What a visitor touches of a stone: the light skin its file carries for it, a few thousand triangles a finger's width from the drawn ones; the drawn mesh where a file has none.
static func _touch(got: Dictionary) -> Shape3D:
	if got.blocks.is_empty() or got.drawn.size() != 1: return got.drawn[0][0].create_trimesh_shape() if not got.drawn.is_empty() else null
	var f := PackedVector3Array(); var back: Transform3D = got.drawn[0][1].affine_inverse()
	for b: PackedVector3Array in got.blocks: f.append_array(back * b)
	var sh := ConcavePolygonShape3D.new(); sh.set_faces(f); return sh

## [texture, (corner x, corner z, cell, 1), it knows its shade] of the drawn sand over the ground's grid, from the little file beside a drifted sand mesh (tools/rock_cast/sand_bank.py rise()); [] where there is none.
func _bank() -> Array:
	if rise == "" or not FileAccess.file_exists(rise): return []
	var b := FileAccess.get_file_as_bytes(rise); var h := b.slice(0, 20).to_float32_array()
	var lit := b.size() - 20 >= int(h[3]) * int(h[4]) * 4      # (a file from before 27 Dec holds the rise alone)
	return [ImageTexture.create_from_image(Image.create_from_data(int(h[3]), int(h[4]), false, Image.FORMAT_RGH if lit else Image.FORMAT_RH, b.slice(20))), Vector4(h[0], h[1], h[2], 1.0), lit]

func _sand_at(x: float, z: float) -> float: return BlockoutKit.field_height(field, x, z)

static var CAVE_MOSS := OS.get_environment("AO_CAVE_MOSS") != "0"      # =0 : every rock bare, as before (tools/reef/kit/cave_moss.py)
static var STONE_FORM := OS.get_environment("AO_STONE_FORM") != "0"      # =0 : the soft light falls on the rocks' broad form alone, as before
static var _moss: Shader
static func _mossy(m: ShaderMaterial, k: float) -> void:      # the stone's program with what grows on it (look/rock_surface.gdshader MOSS); one for all such stones
	if not m.shader.resource_path.ends_with("rock_surface.gdshader") and m.shader != _moss: return
	if _moss == null: _moss = Shader.new(); _moss.code = m.shader.code.replace("shader_type spatial;", "shader_type spatial;\n#define MOSS"); _moss.set_meta("made_from", m.shader.resource_path)
	var had := {}
	for u in m.shader.get_shader_uniform_list(): had[u.name] = m.get_shader_parameter(u.name)
	m.shader = _moss; m.set_shader_parameter("moss_k", k)
	for n in had: if had[n] != null: m.set_shader_parameter(n, had[n])

func _stones(list: Array, rubble: Array) -> void:
	var rocks := DressCell.new(); rocks.setup(LAYOUT, PIECES); var seen := {}      # asked only for a rock's skin and files
	var bank := _bank(); var sand: ImageTexture = null if field.is_empty() else ImageTexture.create_from_image(Image.create_from_data(field.nx, field.nz, false, Image.FORMAT_RF, field.h.to_byte_array()))
	for s in list:
		if not seen.has(s.piece): seen[s.piece] = _read(rocks._bake_dir(s.piece).path_join(s.piece + ".glb"), true); seen[s.piece].shape = _touch(seen[s.piece])
		var near := String(s.get("near", ""))      # the same stone, finer where she swims past it here (tools/reef_rock/near_stones.py)
		for q in (_read(near, true).drawn if near != "" and FileAccess.file_exists(near) else seen[s.piece].drawn):
			var mi := MeshInstance3D.new(); mi.mesh = q[0]; mi.transform = _xf(s.at, lift) * q[1]; mi.material_override = _skin_of(rocks, s.piece, s.get("coat", ""), mi.mesh.get_aabb().size.length() * mi.transform.basis.x.length(), sand, bank)
			if s.has("map") and mi.material_override is ShaderMaterial: var own_map := rocks._bake_dir(s.piece).path_join("T_%s_RC5_%s.png" % [s.piece, s.map]); if ResourceLoader.exists(own_map): mi.material_override = mi.material_override.duplicate(); mi.material_override.set_shader_parameter("bake_rc", rocks._image_tex(own_map))      # (this very place's bands, level with its neighbours': tools/rock_cast/world_bands.py)
			if s.has("veil") and mi.material_override is ShaderMaterial and (mi.material_override as ShaderMaterial).get_shader_parameter("blend_h") != null: mi.material_override.set_shader_parameter("blend_h", float(s.veil))      # (m: rock that stands only a hand's length out of the sand would vanish under the veil of a high one)
			if s.has("paint") and mi.material_override is ShaderMaterial: for k in s.paint: mi.material_override.set_shader_parameter(k, s.paint[k])      # (a stone that is a place of its own is painted by itself: {"paint_k": 1.0, "paint_deep": 1.0, "life_shade": 0.2}, look/rock_surface.gdshader)
			if s.get("scars", []).size() > 0 and mi.material_override is ShaderMaterial: var cut := PackedVector4Array(); for c in s.scars.slice(0, 6): cut.append(Vector4(c[0], c[2] + lift, -c[1], c[3])); mi.material_override.set_shader_parameter("scar_n", cut.size()); cut.resize(6); mi.material_override.set_shader_parameter("scar", cut)      # (what broke off lies below: "rubble")
			if s.has("moss") and s.has("map") and CAVE_MOSS and mi.material_override is ShaderMaterial: _mossy(mi.material_override, float(s.moss))      # what grows on this very stone lies in its map's fourth channel (tools/reef/kit/cave_moss.py)
			if s.has("film") and CAVE_MOSS and mi.material_override is ShaderMaterial and ResourceLoader.exists("res://" + String(s.film.map)):      # raised moss does not end on bare stone: a thin film of it runs out over the rock ("film": {map, paint, deep}, tools/reef/kit/moss.py)
				mi.material_override = mi.material_override.duplicate(); _mossy(mi.material_override, 1.0); mi.material_override.set_shader_parameter("moss_map", rocks._image_tex("res://" + String(s.film.map))); mi.material_override.set_shader_parameter("moss_own", 1.0)
				for k in [["paint", "moss_turf"], ["deep", "moss_turf_deep"]]: var c: Array = s.film[k[0]]; mi.material_override.set_shader_parameter(k[1], Vector3(c[0], c[1], c[2]))
			mi.name = String(s.piece); mi.set_meta("rock", rocks._bake_dir(s.piece).path_join(s.piece + ".sdf")); mi.set_meta("form", seen[s.piece].shape); mi.set_meta("from", [rocks._bake_dir(s.piece).path_join(s.piece + ".glb"), seen[s.piece].drawn.find(q)]); add_child(mi, true)
			ShadowCopy.give(mi, _of_stone(mi, "shadow %s" % ShadowCopy.shape_only, ShadowCopy.make.bind(mi.mesh, mi.transform.basis.x.length()))); _solid(mi, seen[s.piece].shape); _map_copy(mi); if seen[s.piece].shape is ConcavePolygonShape3D and not field.is_empty(): SunMap.stand(mi.transform * (seen[s.piece].shape as ConcavePolygonShape3D).get_faces(), _sand_at)
			stats.stones += 1; if ReefCell.behind and not part: _to_screen(mi)
			if stats.stones % 10 == 0: FirstPicture.rest(get_tree())
	_meet()
	for r in rubble:
		var got := _read(rocks._bake_dir(r.piece).path_join(r.piece + ".glb"), true); var skin := _skin_of(rocks, r.piece, r.get("coat", ""), 1.0, sand, bank)
		if skin != null and not got.drawn.is_empty(): skin.set_shader_parameter("dust_dark", -1.0 if not bank.is_empty() and bank[2] else 1.0); skin.set_shader_parameter("blend_own", (got.drawn[0][0] as Mesh).get_aabb().get_longest_axis_size()); skin.set_shader_parameter("fresh_k", float(r.get("fresh", 0.0)))
		if skin != null and r.has("moss") and CAVE_MOSS: skin = skin.duplicate(); _mossy(skin, 1.0); skin.set_shader_parameter("moss_up", float(r.moss))      # small stones lie any side up: it grows on what faces up
		_fallen(r, got, skin, rocks._bake_dir(r.piece).path_join(r.piece + ".glb"))
	rocks.free()

## A rock's baked skin for this place: its coat, how the level paints stone, and where the drawn sand lies against it.
func _skin_of(rocks: DressCell, piece: String, coat: String, wide: float, sand: ImageTexture, bank: Array) -> ShaderMaterial:
	var skin := rocks._baked_material(piece, coat) as ShaderMaterial; if skin == null: return null
	if stone_sand != "": skin.set_shader_parameter("dust_c", Color(stone_sand)); skin.set_shader_parameter("dust_shade", stone_sand_shade)
	if stone_form > 0.0 and STONE_FORM: skin.set_shader_parameter("shade_form", stone_form)
	skin.set_shader_parameter("paint_k", stone_paint.x); skin.set_shader_parameter("paint_deep", stone_paint.y); skin.set_shader_parameter("paint_floor", stone_paint.z)
	if sand == null or skin.get_shader_parameter("use_rc") != 1.0: return skin
	skin.set_shader_parameter("calm_k", 0.65 if wide > ISLAND else 0.0)
	if wide > ISLAND or stone_near != "":
		for k: String in ISLAND_NEAR: var v: Variant = ISLAND_NEAR[k]; skin.set_shader_parameter(k, rocks._image_tex(v, k == "wide_n") if v is String else v)
		var pits := stone_pits if stone_near != "" or rocks.skin_of(piece) != DressCell.STONE else 0.0
		if stone_near != "":
			for k: String in ["c", "n"]: skin.set_shader_parameter("wide_" + k, rocks._image_tex(stone_near + "_" + k + ".png", k == "n"))
		if stone_near != "": var near_m := 4.0 if wide > ISLAND else 2.2; skin.set_shader_parameter("wide_tile", near_m); skin.set_shader_parameter("wide_top_tile", near_m)      # a fallen stone is as old, its crust younger: smaller lumps
		skin.set_shader_parameter("wide_pits", pits); skin.set_shader_parameter("wide_bump", lerpf(0.5, 1.0, pits) if pits > 0.0 else 0.0)      # layered stone has its own grain: over it the canyon's pores read as printed spots (caves thread, 28 Dec 2026)
	skin.set_shader_parameter("dust_slope", sand_slope); skin.set_shader_parameter("sand_map", sand); skin.set_shader_parameter("dust_k", 0.92 if not drifted else 0.35 if not bank.is_empty() else 0.0); skin.set_shader_parameter("sand_at", Vector4(field.x0, field.z0, field.cell, 1.0))
	if not bank.is_empty(): skin.set_shader_parameter("bank_map", bank[0]); skin.set_shader_parameter("bank_at", bank[1]); skin.set_shader_parameter("blend_h", JOIN * clampf(wide / 8.0, 1.0, 1.25)); skin.set_shader_parameter("under_k", 0.55 * stone_shade); skin.set_shader_parameter("dust_dark", -1.0 if bank[2] else 0.58)
	return skin

## The rubble of a place (tools/rock_cast/rock_fall.py "rubble": {piece, coat, at: [3 x 4, ...]}): one draw a piece, a size and a square of RUBBLE_SQUARE. Stones over KNEE carry the piece's own levels and are solid;
## smaller ones are drawn from one light form, true to RUBBLE_ERR in the world, and only near by.
const KNEE := 0.4; const RUBBLE_SQUARE := 16.0; const RUBBLE_ERR := 0.006; const RUBBLE_FAR := 38.0      # m
func _fallen(r: Dictionary, got: Dictionary, skin: ShaderMaterial, file: String) -> void:
	if got.drawn.is_empty(): return
	var mesh: Mesh = got.drawn[0][0]; var own: Transform3D = got.drawn[0][1]; var wide := mesh.get_aabb().get_longest_axis_size(); var light: Mesh = null; var hull := PackedVector3Array(); var groups := {}
	for m in r.at:
		var t := _xf(m, lift) * own; var big := wide * t.basis.x.length() > KNEE; var key := Vector3i(floori(t.origin.x / RUBBLE_SQUARE), floori(t.origin.z / RUBBLE_SQUARE), int(big))
		if not groups.has(key): groups[key] = []
		groups[key].append(t)
	for key: Vector3i in groups:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
		if key.z == 0 and light == null: light = _light_form(mesh, RUBBLE_ERR / (KNEE / wide) / wide)
		mm.mesh = mesh if key.z else light; mm.instance_count = groups[key].size(); var mi := MultiMeshInstance3D.new(); mi.name = "Rubble_" + String(r.piece); mi.multimesh = mm; mi.material_override = skin; add_child(mi, true); stats["rubble"] = int(stats.get("rubble", 0)) + groups[key].size()
		var mid := Vector3((key.x + 0.5) * RUBBLE_SQUARE, groups[key][0].origin.y, (key.y + 0.5) * RUBBLE_SQUARE); mi.position = mid      # (the engine measures how far a draw is from its own middle)
		for k in groups[key].size(): var t: Transform3D = groups[key][k]; t.origin -= mid; mm.set_instance_transform(k, t)
		if key.z == 0: mi.visibility_range_end = RUBBLE_FAR; mi.visibility_range_end_margin = 4.0; mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF; continue
		var b := StaticBody3D.new(); b.name = "Rubble_solid"; b.collision_layer = 1; b.set_meta("substrate", "soft"); mi.add_child(b)
		if hull.is_empty(): hull = Kept.small("hull %s %s" % [file, GlbLoader.lods], [file] + BY, func() -> PackedVector3Array: return (mesh.create_convex_shape(true, true) as ConvexPolygonShape3D).points)      # (a tenth of a second each: 40 of them were the longest single wait of the garden's start, 30 Dec)
		for k in groups[key].size(): var c := ConvexPolygonShape3D.new(); c.points = Transform3D(groups[key][k].basis, groups[key][k].origin - mid) * hull; var cs := CollisionShape3D.new(); cs.shape = c; b.add_child(cs); stats.solids += 1

## The same form with fewer triangles and only the corners it still uses.
static func _light_form(mesh: Mesh, err: float) -> ArrayMesh:
	var out := ArrayMesh.new()
	for si in mesh.get_surface_count():
		var tool := SurfaceTool.new(); tool.create_from(mesh, si); var a := mesh.surface_get_arrays(si); var ix := tool.generate_lod(err, 0); if ix.size() > 0: a[Mesh.ARRAY_INDEX] = ix
		var used := {}; var pack := []; pack.resize(Mesh.ARRAY_MAX); var full: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var order := PackedInt32Array(); var back := PackedInt32Array()
		for i in full:
			if not used.has(i): used[i] = order.size(); order.append(i)
			back.append(used[i])
		for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV]:
			var src = a[k]; if src == null: continue
			var d = src.duplicate(); d.resize(order.size()); for n in order.size(): d[n] = src[order[n]]
			pack[k] = d
		if a[Mesh.ARRAY_TANGENT] != null: var g: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]; var d := PackedFloat32Array(); for n in order: d.append_array(g.slice(4 * n, 4 * n + 4)); pack[Mesh.ARRAY_TANGENT] = d
		pack[Mesh.ARRAY_INDEX] = back; out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pack)
	return out

## Stones that are pushed into each other become one rock: each learns from the other's block of distances (tools/rock_cast/rock_field.py) where its skin runs. The one that most of its own skin comes close to counts. Only stones that touch:
## each such stone needs a skin of its own (208 bytes of the 64 KB a Mac takes in one picture), and a big arch's room held 19 stones of which 9 touched it (29 Dec: 49.6 KB, our limit is 48).
const MEET := 0.5      # m: how close the skins come at their closest, or no line shows between them (mate_h of look/rock_surface.gdshader is where the blend begins, faint)
func _meet() -> void:
	var on: Array[MeshInstance3D] = []; for c in get_children(): if c is MeshInstance3D and (c as MeshInstance3D).has_meta("rock"): on.append(c)
	var blocks := {}; var forms := {}
	for a in on:
		var most := 0; var b: MeshInstance3D = null; var box := a.transform * a.mesh.get_aabb()
		for q in on:
			var f := String(q.get_meta("rock")); if q == a or not box.intersects(q.transform * q.mesh.get_aabb()) or not FileAccess.file_exists(f): continue
			if not blocks.has(f): blocks[f] = _block(f)
			var n := _touching(_points(a.get_meta("form"), forms), q.transform.affine_inverse() * a.transform, blocks[f], q.transform.basis.x.length()); if n > most: most = n; b = q
		if b == null: continue
		var m := a.material_override.duplicate() as ShaderMaterial; var k: Array = blocks[String(b.get_meta("rock"))]; a.material_override = m
		for c in a.get_children(): if c is MeshInstance3D and c.name == "Copy_map": c.material_override = m      # (else the skin they shared is handed over as well, for the maps alone)
		m.set_shader_parameter("mate_map", k[0]); m.set_shader_parameter("mate_reach", k[2] * b.transform.basis.x.length()); m.set_shader_parameter("mate_xf", Projection(Transform3D(Basis.from_scale(Vector3.ONE / k[1].size), -k[1].position / k[1].size) * (global_transform * b.transform).affine_inverse())); stats["meet"] = int(stats.get("meet", 0)) + 1

## Points spread over a stone's skin, at most some thousands: one corner of each triangle a visitor can touch.
static func _points(shape: Shape3D, forms: Dictionary) -> PackedVector3Array:
	if forms.has(shape): return forms[shape]
	var all := (shape as ConcavePolygonShape3D).get_faces() if shape is ConcavePolygonShape3D else PackedVector3Array(); var out := PackedVector3Array(); var step := 3 * maxi(1, all.size() / 3 / 8000)
	for i in range(0, all.size(), step): out.append(all[i])
	forms[shape] = out; return out

## How many of them lie within MEET of the other stone's skin, or in it. to: from their stone into the other's own metres; grown: how large that one stands here.
static func _touching(points: PackedVector3Array, to: Transform3D, k: Array, grown: float) -> int:
	var n := 0; var g: Vector3i = k[4]; var cell: Vector3 = (k[1] as AABB).size / Vector3(g); var most := 127.5 + 127.5 * MEET / (float(k[2]) * grown); var d: PackedByteArray = k[3]
	for p in to * points:
		var c := Vector3i(((p - (k[1] as AABB).position) / cell).floor())
		if c.x >= 0 and c.y >= 0 and c.z >= 0 and c.x < g.x and c.y < g.y and c.z < g.z and d[c.x + g.x * (c.y + g.y * c.z)] <= most: n += 1
	return n

## [texture, its room in the piece's own metres, reach, the distances, how many each way]
static func _block(f: String) -> Array:
	var b := FileAccess.get_file_as_bytes(f); var h := b.slice(0, 32).to_float32_array(); var nx := int(h[4]); var ny := int(h[5]); var nz := int(h[6]); var im: Array[Image] = []
	for z in nz: im.append(Image.create_from_data(nx, ny, false, Image.FORMAT_R8, b.slice(32 + z * nx * ny, 32 + (z + 1) * nx * ny)))
	var t := ImageTexture3D.new(); t.create(Image.FORMAT_R8, nx, ny, nz, false, im); return [t, AABB(Vector3(h[0], h[1], h[2]) - Vector3.ONE * 0.5 * h[3], Vector3(nx, ny, nz) * h[3]), h[7], b.slice(32), Vector3i(nx, ny, nz)]

## The maps from above draw a light copy of the stone, everyone else the stone (layers as the reef's: ReefCell._layers)
func _map_copy(mi: MeshInstance3D) -> void:
	var m: ArrayMesh = _of_stone(mi, "maps", ShadowCopy.for_maps.bind(mi.mesh, mi.transform.basis.x.length())) if MAP_COPIES else null; if m == null: return
	var q := MeshInstance3D.new(); q.name = "Copy_map"; q.mesh = m; q.material_override = mi.material_override; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	q.layers = 1 << (SeaFloorMap.MAP_LAYER - 1); mi.layers = 1 << (SeaFloorMap.FINE_MOVER_LAYER - 1) | 1 << (SeaMirror.MIRROR_LAYER - 1); mi.add_child(q)

## The stones as one light shape that looks are taken against (ReefCell.screen): each true to half of SCREEN_ERR and drawn in by all of it, so it never hides what the drawn stone shows
static var MAP_COPIES := OS.get_environment("AO_MAP_COPIES") != "0"
const SCREEN_ERR := 0.18
const BENDS := 0.15            # each colony is bent on its own, no point by more than this share of its size (look/coral_own.gdshaderinc)
var _screen := PackedVector3Array()
func _to_screen(mi: MeshInstance3D) -> void:
	var it: PackedVector3Array = _of_stone(mi, "screen %s" % SCREEN_ERR, ShadowCopy.inner.bind(mi.mesh, mi.transform.basis.x.length(), SCREEN_ERR)); _screen.append_array(mi.transform * it)

## Soft corals and anemones, alive.
func _soft(list: Array) -> void:
	soft = SoftLife.new(); soft.name = "Soft"; add_child(soft); var n := 0
	for s in list:
		for m in s.at: soft.add(s.kind, _xf(m, lift), fposmod(n * 0.618, 1.0) - 0.5, Color(String(s.dye)) if s.dye != "" else Color(0, 0, 0, 0)); n += 1
	stats.soft = n

func _reef(list: Array) -> void:
	cell = ReefCell.new(); cell.name = "Reef"; cell.lens = LENS; ReefCell.wear(MAT); ReefCell.life = "" if OS.get_environment("AO_CORAL_LIFE") == "0" else "1"; tree_exiting.connect(func() -> void: ReefCell.life = ""; ReefCell.swing = 0.0); tree_exiting.connect(ReefCell.wear.bind(ReefCell.LIB)); var rows := {}; var polyps := []; var hard := {}; var shapes: Array[Shape3D] = []; var no := 0
	for r: Dictionary in list:
		var levels := []; var file := "res://" + String(r.file); var blocks := []
		for l in (r.start as Array).size():
			var own_file := file if l == 0 else file.trim_suffix(".glb") + "_l%d.glb" % l; var got := _read(own_file)
			if got.drawn.is_empty(): break
			got.drawn[0][0].set_meta("from_file", own_file)      # (what is worked out from it is kept by this name: ReefCell.kept_of)
			levels.append(got.drawn[0]); if l == 0: blocks = got.blocks
		if levels.is_empty(): continue
		var near := _read(file.trim_suffix(".glb") + NEAR) if FileAccess.file_exists(file.trim_suffix(".glb") + NEAR) else {}; var low := 0
		var base: Mesh = levels[0][0]; if not near.is_empty(): levels.push_front(near.drawn[0]); near.drawn[0][0].set_meta("from_file", file.trim_suffix(".glb") + NEAR); low = -1
		var tiers := range(low, low + levels.size()); var knob := ReefCell.knobs_of(file)      # (a coral with its knobs as a picture: its finest shape close by, then the body that wears the picture, as level 1, in place of all up to "to_level")
		if not knob.is_empty(): var on: int = knob[3] + 1 - low; levels = [levels[0], [knob[0], levels[-low][1]]] + levels.slice(on); tiers = [low, mini(knob[3], 1)] + tiers.slice(on)
		var box: AABB = levels[0][1] * base.get_aabb(); var r1 := 0.0      # its reach from the foot, at scale 1
		for k in 8: r1 = maxf(r1, box.get_endpoint(k).length())
		var wide_box := box.grow(box.get_longest_axis_size() * BENDS)
		var first := no; var ids := PackedInt32Array()
		for m in r.at: var t := _xf(m, lift); cell.seat.append(t.origin); cell.radius.append(r1 * t.basis.x.length()); ids.append(no); no += 1; for e in 8: cell.corners.append(t * wide_box.get_endpoint(e) if r.solid else Vector3.ZERO)
		var start := PackedFloat32Array([0.0]); var wide: float = maxf(base.get_aabb().get_longest_axis_size(), sqrt(float(ReefCell.kept_of(base, "skin", ShadowCopy.skin.bind(base))) / SKIN)) * levels[0][1].basis.x.length()
		for l in range(1, levels.size()): start.append(maxf(start[-1] + 0.01, wide * ReefCell.SHADE_REF_H * 0.5 / LENS * float(r.get("fine", 1.0)) / (FINE * sqrt(_corners(levels[l][0]) / 3.0)) * (NEAR_FAR if l == 1 and low < 0 else 1.0)))
		if not knob.is_empty(): start[1] = knob[2]
		var ladder := {}; for l in levels.size(): levels[l][0].resource_name = file.get_file(); ladder[tiers[l]] = levels[l][0]
		var tones: Array[Vector2] = []; var stand: Array[Transform3D] = []; var tint: Array[Color] = []
		for k in ids: var t := _xf(r.at[k - first], lift); stand.append(t); tones.append(ReefCell.own_light(t.origin, float(r.light[k - first])) if r.has("light") else Vector2.ZERO); tint.append(ReefCell.tint_of(tones[-1]) if r.has("light") else Color.WHITE)
		if PolypField.bears(file.get_file()): polyps.append([levels[0][0], levels[0][1], stand, tint])
		for l in levels.size():
			var src := PackedFloat32Array()
			for k in ids:
				var own := tones[k - first]      # its share of the place's big light and dark (tools/blockout/garden_light.py)
				var t: Transform3D = _xf(r.at[k - first], lift) * levels[l][1]; var b := t.basis; var o := t.origin
				src.append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z, cell.radius[k], 0.0, own[0], own[1]])
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = levels[l][0]; var last := l == levels.size() - 1
			var to: float = float(r.to) if float(r.to) > 0.0 else 1e4
			cell.draw_mm.append(mm); cell.draw_ids.append(ids); cell.draw_src.append(src); cell.draw_tier.append(tiers[l]); cell.draw_tsq.append(Vector2(1e6, 0.0 if last else 1e6)); cell.ladder.append(ladder)      # (the picture's own distances hold: no floor on top)
			cell.draw_win.append(Vector3(start[l] / r1, to / r1 if last else start[l + 1] / r1, 1.0 if last else 0.0))
		stats.corals += ids.size(); stats.kinds += 1
		if stats.kinds % 40 == 0: FirstPicture.rest(get_tree())
		if not r.solid: continue
		if blocks.is_empty(): blocks = [levels[-1][1] * (levels[-1][0] as Mesh).get_faces()]      # no blocks of its own: the hull of its coarsest form
		var at := []
		for f: PackedVector3Array in blocks: var c := ConvexPolygonShape3D.new(); c.points = _hull(f); at.append(shapes.size()); shapes.append(c)
		for m in r.at:
			var t := _xf(m, lift); if box.size.y * t.basis.x.length() < SMALL: continue
			var key := Vector2i(floori(t.origin.x / CHUNK), floori(t.origin.z / CHUNK)); if not hard.has(key): hard[key] = PackedFloat32Array()
			for s: int in at: var b := t.basis; hard[key].append_array([b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z, t.origin.x, t.origin.y, t.origin.z, s]); stats.solids += 1
	cell.shapes = shapes
	for key: Vector2i in hard: cell.hard_xf.append_array(hard[key]); cell.fill_chunks.append_array([(key.x + 0.5) * CHUNK, (key.y + 0.5) * CHUNK, cell.hard_xf.size() / 13, 0])
	if not _screen.is_empty(): cell.screen = TriangleMesh.new(); cell.screen.create_from_faces(_screen); _screen = PackedVector3Array()
	add_child(cell)
	for m in ReefCell._mats: ProgramFit.set_value(m, "foot_paint", Vector2(stone_paint.x, stone_paint.y))      # the corals' stony feet are stone too
	FirstPicture.rest(get_tree()); cell.make_draws(-1.0); cell.fill(-1.0)      # all of it while the level loads: in play it comes in a few a frame
	if polyps.is_empty() or ReefCell.life == "": return
	bodies = PolypField.new(cell._mats[-1]); add_child(bodies)
	for q in polyps: bodies.sow(q[0], q[1], q[2], q[3])

## How many corners its triangles have, all surfaces: as many as get_faces() would list
static func _corners(m: ArrayMesh) -> int:
	var n := 0; for s in m.get_surface_count(): n += m.surface_get_array_index_len(s) if m.surface_get_format(s) & Mesh.ARRAY_FORMAT_INDEX else m.surface_get_array_len(s)
	return n

## The corners of a block's hull, each once.
static func _hull(f: PackedVector3Array) -> PackedVector3Array:
	var seen := {}; for v in f: seen[Vector3i((v * 1e4).round())] = v
	return PackedVector3Array(seen.values())

## Its stones of one to six metres (adapters/godot/brain_senses.gd): a larger one is a wall, and what grows on it is looked at instead.
func _enter_tree() -> void: add_to_group("her_sights")
func sights() -> Array:
	var out := []
	for mi in get_children():
		if not (mi is MeshInstance3D and mi.has_meta("rock")): continue
		var b: AABB = mi.global_transform * (mi as MeshInstance3D).get_aabb(); var l := b.get_longest_axis_size()
		if l > 1.0 and l < 6.0: out.append({"id": "stone_%s" % mi.name, "kind": "rock", "label": "a stone", "pos": b.get_center() + Vector3.UP * b.size.y * 0.2, "r": l * 0.4, "want": 0.45})
	return out
func plug_ready(services) -> void: game = services.get("game") if services is Dictionary else null
func plug_tick(dt: float, _services) -> void:
	if game == null:
		var n := get_parent()
		while n != null and n.get("girl") == null: n = n.get_parent()
		game = n
		if game == null or game.girl == null: game = null; return
		soft.touch_fn = func() -> Array: return game.girl.parts()
		soft.time_fn = func() -> float: return game.clock.t - (1.0 - Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second
	if soft.movers == null and game.grass != null: soft.movers = game.grass.movers
	soft.tick(dt)
