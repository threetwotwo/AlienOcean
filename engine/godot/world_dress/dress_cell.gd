## Dress cell 0.1.0 (Dress the lagoon thread, 27 Nov 2026): builds an authored place (a dress manifest, world_dress/<name>.json) from
## world pieces (GLB, tools/lagoon_dress/export_pieces.py) into one node: meshes in the water-lit look/ material, collision from the
## pieces' own hulls, every item seated on the drawn ground. One node per place, so the cell streamer can load it as a cell.
## Layout is authored (the manifest); detail inside each piece is grown by its maker (reef kit, colony maker, meadow).
## Collision: <piece>_COL_<k> meshes -> convex shapes on a StaticBody3D; <piece>_TRI -> concave (static only); grass -> soft Area3D
## (swim-through, no blocking: the gameplay thread reads it for drag/sway). Keep-clear volumes are exported as Marker3D/Area3D for the
## school system and checked: no item may intrude (keep_clear_report()).
class_name DressCell
extends Node3D

const SEABED := "res://look/seabed_surface.gdshader"
var manifest: Dictionary = {}
var pieces_dir := ""
var ground_material: Material = null   # the floor's own material for sand skirts (ground_surface), else seabed + sand_lock
var anchor_xform := Transform3D.IDENTITY
var items: Array = []        # [{node, body, item, aabb}]
var cache := {}              # piece -> generated scene (template)
var shadow_max_err := ShadowCopy.MAX_ERR
var _shadow_copies := {}     # piece/mesh/scale -> ShadowCopy.make's answer
var stats := {"items": 0, "tris": 0, "hulls": 0, "concave": 0, "soft": 0, "missing": []}
var _seabed: ShaderMaterial
var _sheet_mat: ShaderMaterial = null
const FAN_TAU := 0.7      # s: a sea fan's horny branches are stiff, so it nods with the swell and springs back sooner than a seagrass blade (3 s)
var _space: PhysicsDirectSpaceState3D = null
var _excl: Array = []
var _cam_ground := {}        # cam name -> [sand y under at, sand y under look] (seat() fills it)
## Baked surfaces (Audit lagoon slice gaps thread, 28 Nov; on by default from 11 Dec): maps from tools/lagoon_dress/bake_surfaces.py in
## res://assets/world/lagoon_baked (AO_SURF_BAKE=0 off, =<dir> another folder). A piece with maps there loads that folder's GLB (it carries
## the bake's UVs) and draws in look/rock_surface.gdshader (its vertex paint + baked form normal and AO + near grain); every other
## piece keeps the seabed material.
const ROCK := "res://look/rock_surface.gdshader"
const SKIN := "3"   # a grown rock's skin (tools/reef_rock): its maps T_<piece>_{BC,N,ORM}3.png; BC is the final colour, nothing is laid on it here. The number is the skin's own: a new skin is a new set of files beside the old, the piece and what grows on it stay
const LIVING := "4"   # the skin of a stone that life has closed over (tools/reef_rock/cover.py); a piece that has one wears it, the bare one stays beside it
const STONE := "5"   # bare layered stone (tools/rock_cast/stone_skin.py): its colour and lines follow its beds, and close by it is grain, not growth
const DETAIL := {   # kf_family_v7: per kind the near detail tiles (a = tops / the coral's own, b = walls), tile m, tile mean, amount
	"rock": ["Rock_Reef_Turf", 0.30, 0.432, "Rock_Reef_Crust", 0.30, 0.462, 0.9],
	"rock_grown": ["Rock_Grown", 0.60, 0.500, "Rock_Grown_Wall", 0.60, 0.500, 1.2],   # tools/reef_rock/skin_tile.py, for rocks that bring their own coat: calm where the sun grazes, soft hollows in the shade
	"rock_stone": ["Rock_Stone", 0.80, 0.500, "Rock_Stone", 0.80, 0.500, 1.0],
	"rock_living": ["Rock_Living", 0.60, 0.500, "Rock_Living", 0.60, 0.500, 1.0],   # turf tufts and small soft bodies, for a stone under its living cover
	"table": ["CoralD_table", 0.15, 0.500, "", 0, 0, 0.6], "staghorn": ["CoralD_staghorn", 0.12, 0.500, "", 0, 0, 0.6],
	"finger": ["CoralD_staghorn", 0.10, 0.500, "", 0, 0, 0.6], "boulder": ["CoralD_boulder_grown", 0.20, 0.501, "", 0, 0, 0.6],
	"brain": ["CoralD_brain", 0.25, 0.500, "", 0, 0, 0.6]}
var baked_dir := ""
## Style candidates (plans/look/STYLE_AB.md; AO_STYLE=nemo = Gary's pick A 12 Dec, abzu dropped; unset = today): pieces built by export_pieces/coral_scene with the
## same AO_STYLE live in <pieces>/style_<name>/ (only the pieces the style changes; the rest load as today). A style piece takes its
## bake only from <pieces>/style_<name>/baked/ (a default bake belongs to the default mesh).
var style := AoStyle.current()
var style_dir := ""
## the style's light law (look/style_light.gdshaderinc) on every dress material
## caustic_strength 1.4 = the ground's (WorldTextures.CAUS_ONE): one caustic net on sand, rock, coral and reef (look thread, blind pair gcaus
## won 19 Dec, was 0.6). AO_CAUS_ONE=0 = the old 0.6 (test).
const STYLE_LIGHT := {"nemo": {"wrap_k": 0.25, "caustic_strength": 1.4, "ao_albedo_k": 0.0}}
func _style_light(m: ShaderMaterial) -> void:
	for k in STYLE_LIGHT.get(style, {}): m.set_shader_parameter(k, STYLE_LIGHT[style][k])
	if style == "nemo" and OS.get_environment("AO_CAUS_ONE") == "0": m.set_shader_parameter("caustic_strength", 0.6)
	if style == "nemo" and OS.get_environment("AO_SUN_WARM_SAND") != "0": m.set_shader_parameter("sun_tint_k", 0.0)   # style A: the warm sun tint stays on the sand (blind pair gsunw won 19 Dec); AO_SUN_WARM_SAND=0 = old (test)
	if seam: m.set_shader_parameter("skirt_crease", 1.0)
var seam := OS.get_environment("AO_SEAM") == "1"   # trial (13 Dec): contact shade where rock meets sand (skirt UV2 + rock crease), until it beats A9 blind
var skirt_k := 1.0 if (style == "nemo" or OS.get_environment("AO_SKIRT") == "1") else 0.0   # sediment skirt (look/sediment_skirt.gdshaderinc)
var seat_span := Vector2(20.0, 20.0)   # seat rays from anchor y + x down to anchor y - y (was a fixed 20 .. -20 m: every place had to sit at y 0)
var tex_dir := ""
var _baked := {}             # piece -> ShaderMaterial (or null: no maps)
var _tex := {}

## The place's fish (v8 life, 13 Dec 2026): the manifest's `schools` -> GameRoot school configs in world metres, one per entry,
## in order (school 0 is the one the school camera and the "Trevally school" teleport use). One field shared with the coherence
## tools' v8 layouts (lagoon_v8.json: home only). Layout frame as every item (x right, y forward, z up), every point through
## to_world (home, path points, anchor). An entry: {home: [x, y, z] (required), species (trevally), count (the record's), size (body
## length m; the export's), seed (index + 1), path: [[x, y, z], ...] closed (school_sim.gd D10), path_phase_m (the head's metres
## along the path at t = 0; default home's nearest point on the path; a path school's home is that point), path_speed_m, lead_frac,
## tether (radius m round home or the travelling point; the record's), curious, mood (a preset name), spawn_len_m, anchor: [x, y, z] (a hero's host),
## host (that item's piece), id, frame ("world": home in world metres, no to_world)}. [] when the manifest has none (the caller keeps its own; adapters/godot/test_level/test_level.gd).
func school_configs() -> Array:
	var out := []
	for sc in manifest.get("schools", []):
		# frame "world": home in world metres (Godot x, y up, z), e.g. a school kept exactly where a level's fixed home put it
		var h0: Array = sc.get("home", [0.0, 0.0, 1.5])
		var home: Vector3 = Vector3(float(h0[0]), float(h0[1]), float(h0[2])) if String(sc.get("frame", "")) == "world" else to_world(h0)
		var cfg := {"species": String(sc.get("species", "trevally")), "seed": int(sc.get("seed", out.size() + 1)), "id": String(sc.get("id", ""))}
		if sc.has("count"): cfg["count"] = int(sc.count)
		if sc.has("size"): cfg["body_m"] = float(sc.size)
		if sc.has("tether"): cfg["home_r"] = float(sc.tether)
		if sc.has("anchor"): cfg["anchor"] = to_world(sc.anchor)
		if sc.has("host"): cfg["host"] = String(sc.host)
		if sc.has("curious"): cfg["curious"] = float(sc.curious)
		if sc.has("mood"): cfg["params"] = {"mood": String(sc.mood)}      # school_species.gd: "lagoon" = idling, each its own way
		if sc.has("spawn_len_m"): cfg["spawn_len"] = float(sc.spawn_len_m)
		var pts := PackedVector3Array()
		for v in sc.get("path", []): pts.append(to_world(v))
		if pts.size() >= 3:
			var ph: float = float(sc.path_phase_m) if sc.has("path_phase_m") else _path_arc(pts, home)
			cfg["path"] = pts; cfg["path_phase"] = ph; home = _path_point(pts, ph)
			if sc.has("path_speed_m"): cfg["path_speed"] = float(sc.path_speed_m)
			if sc.has("lead_frac"): cfg["lead_frac"] = float(sc.lead_frac)
		cfg["home"] = home
		out.append(cfg)
	return out

## Metres along the closed path to the point on it nearest p.
static func _path_arc(pts: PackedVector3Array, p: Vector3) -> float:
	var best := INF; var at := 0.0; var run := 0.0
	for q in pts.size():
		var a := pts[q]; var b := pts[(q + 1) % pts.size()]
		var c := Geometry3D.get_closest_point_to_segment(p, a, b)
		if c.distance_to(p) < best: best = c.distance_to(p); at = run + a.distance_to(c)
		run += a.distance_to(b)
	return at

static func _path_point(pts: PackedVector3Array, s_: float) -> Vector3:
	var L_ := 0.0
	for q in pts.size(): L_ += pts[q].distance_to(pts[(q + 1) % pts.size()])
	var u := fposmod(s_, maxf(L_, 1e-6))
	for q in pts.size():
		var d := pts[q].distance_to(pts[(q + 1) % pts.size()])
		if u <= d: return pts[q].lerp(pts[(q + 1) % pts.size()], u / maxf(d, 1e-9))
		u -= d
	return pts[0]

static func load_manifest(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: push_warning("no dress manifest " + path); return {}
	return JSON.parse_string(f.get_as_text())

## key frame frame (x right, y forward, z up) -> godot local (x, z, -y)
static func kf(v: Array) -> Vector3:
	return Vector3(float(v[0]), float(v[2]) if v.size() > 2 else 0.0, -float(v[1]))

func to_world(v: Array) -> Vector3:
	return anchor_xform * kf(v)

func setup(manifest_path: String, pieces: String) -> void:
	manifest = load_manifest(manifest_path); pieces_dir = pieces
	if OS.get_environment("AO_DRESS_CAMS") != "":   # extra cameras for checks (a JSON of cams in the key frame's frame, as "cams" here)
		var extra := load_manifest(OS.get_environment("AO_DRESS_CAMS"))
		var cams: Dictionary = manifest.get("cams", {})
		for k in extra: cams[k] = extra[k]
		manifest["cams"] = cams
	name = String(manifest.get("name", "dress"))
	var a: Dictionary = manifest.get("anchor", {})
	var yaw := deg_to_rad(float(a.get("yaw_deg", 0.0)))
	if a.has("match_sun_hour"):   # turn the place so the sun stands where it stood in the key frame (relative to the key camera)
		var st := SkyClock.sky_state(float(a.match_sun_hour))
		var s := WorldRoot.to_godot(st.sun.dir)
		var k := kf(a.get("keyframe_sun", [0.0, 1.0, 1.0]))
		if Vector2(s.x, s.z).length() > 0.01 and Vector2(k.x, k.z).length() > 0.01:
			yaw = atan2(-s.z, s.x) - atan2(-k.z, k.x)
	anchor_xform = Transform3D(Basis(Vector3.UP, yaw), Vector3(float(a.get("x", 0.0)), float(a.get("y", 0.0)), float(a.get("z", 0.0))))
	seat_span = Vector2(float(manifest.get("seat_from", 20.0)), float(manifest.get("seat_to", 20.0)))   # m over / under the anchor the seat rays run (a place in a room or tank: under its ceiling)
	_seabed = ShaderMaterial.new(); _seabed.shader = load(SEABED); _seabed.set_shader_parameter("skirt_k", skirt_k); _style_light(_seabed); ProgramFit.fit(_seabed)
	# ON by default since 11 Dec (lagoon surfaces thread): the baked maps (assets.lock.json -> res://assets/world/lagoon_baked) when they are
	# fetched; AO_SURF_BAKE=0 = off (vertex paint only), AO_SURF_BAKE=<dir> = another bake.
	var b := OS.get_environment("AO_SURF_BAKE")
	if b == "" or b == "1": b = "res://assets/world/lagoon_baked" if DirAccess.dir_exists_absolute("res://assets/world/lagoon_baked") else ""
	baked_dir = "" if b == "0" else b
	if style != "":
		style_dir = pieces.path_join("style_" + style)
		if OS.get_environment("AO_STYLE_DIR") != "": style_dir = OS.get_environment("AO_STYLE_DIR")   # a trial piece set (same layout as style_<s>/, with baked/) judged blind before it is installed
		if not DirAccess.dir_exists_absolute(style_dir): style_dir = ""
	tex_dir = OS.get_environment("AO_WORLDTEX") if OS.get_environment("AO_WORLDTEX") != "" else "res://assets/world/worldtex"

func _template(p: String, optional := false) -> Node3D:
	if cache.has(p): return cache[p]
	var path := pieces_dir.path_join(p + ".glb")
	if _style_piece(p): path = style_dir.path_join(p + ".glb")
	var baked := _baked_material(p) != null
	if baked: path = _bake_dir(p).path_join(p + ".glb")   # the baked copy carries the bake's UVs
	if optional and not FileAccess.file_exists(path): cache[p] = null; return null
	var sc := GlbLoader.load_scene(path, baked)    # imported GLBs bring their LODs and shadow meshes
	if sc == null:
		stats.missing.append(p); cache[p] = null; return null
	cache[p] = sc
	return cache[p]

## A map from disk, with mips, VRAM-compressed where the GPU has BC (Mac and desktop: S3TC/RGTC): normal maps as two-channel RGTC,
## the rest as DXT1/5. Uncompressed RGBA8 cost 4-8x the memory (an 2048 map 22 MB with mips; compressed 3-5 MB).
func _image_tex(path: String, normal := false) -> Texture2D:
	if _tex.has(path): return _tex[path]
	var packed := RenderingServer.get_rendering_device() != null and OS.get_environment("AO_TEX_RAW") != "1"
	var img := Kept.map(path, normal) if packed else Image.load_from_file(path)
	if img == null: _tex[path] = null; return null
	if not packed: img.generate_mipmaps(normal)
	var k := "tex_mb_bake" if (baked_dir != "" and path.begins_with(baked_dir)) or path.contains("/baked/") else "tex_mb_tiles"   # texture memory (pass check: baked maps <= 32 MB)
	stats[k] = float(stats.get(k, 0.0)) + img.get_data_size() / 1.0e6
	_tex[path] = ImageTexture.create_from_image(img)
	return _tex[path]

func _style_piece(p: String) -> bool:
	return style_dir != "" and FileAccess.file_exists(style_dir.path_join(p + ".glb"))

## Where the piece's bake lives: its style's own bake for a style piece, else the default bake ("" = none).
func _bake_dir(p: String) -> String:
	if baked_dir == "": return ""
	if _style_piece(p): return style_dir.path_join("baked")
	return baked_dir

## The colours a place gives a rock that may lie on any side (tools/rock_cast): crown, body, seam of the ruling kind, and which quiet kind goes with it. A step darker and quieter than cover.py's: these lie flat in the sun, where the garden's own shades read as bread crust and meat (both garden threads, 27 Dec).
const COATS := {"dawn": ["c8ab94", "a08478", "4c3b46", "plum"], "shore": ["c6b098", "968472", "4c3b46", "moss"], "moss": ["76865a", "46563a", "20291d", "moss"], "plum": ["a4959f", "7a6a78", "3a344a", "plum"], "dune": ["c9b49c", "94806e", "4a3d3a", "plum"], "reef": ["c4b8a6", "7e6d5e", "3b3230", "tide"], "bluff": ["c0b7a4", "776d60", "38322e", "tide"], "tide": ["9c9e90", "696e62", "2f3532", "tide"], "shell": ["dccdb8", "a8937e", "5a4c42", "tide"], "pale": ["d2c9ba", "988f84", "4a4542", "slate"], "door": ["e0dacf", "b0a9a0", "5c5755", "slate"], "slate": ["b4afa5", "848079", "454341", "slate"], "sage": ["908e6d", "63604f", "313529", "olive"], "gold": ["9e8c62", "6c6044", "302c24", "olive"], "earth": ["9c906f", "706a52", "38382e", "olive"], "umber": ["94877a", "6f6366", "564c52", "dusk"], "green": ["809e82", "54705c", "263a36", "olive"], "rose": ["a68a8a", "7a6266", "3c2c34", "mauve"], "violet": ["968ca6", "6c627e", "322e46", "mauve"],
	"olive": ["848c6a", "5c664c", "2a342a", "olive"], "mauve": ["96828e", "705e6e", "382e42", "mauve"], "dusk": ["867b80", "665c66", "504852", "dusk"],
	"loam": ["968b77", "6e6558", "423d3a", "silt"], "silt": ["8d8374", "696056", "463f3c", "silt"]}      # loam: between the garden's earth and the Canyons' umber, both kinds brown (with an olive quiet kind the low rock before the cliff was yellow green beside it)
func _coat_of_place(m: ShaderMaterial, coat: String) -> void:
	var c: Array = COATS.get(coat, COATS["gold"]); var q: Array = COATS[c[3]]
	for k in 3: m.set_shader_parameter(["life_crown", "life_body", "life_seam"][k], Color(c[k])); m.set_shader_parameter(["calm_crown", "calm_body", "calm_seam"][k], Color(q[k]))

## The newest grown skin this piece has maps for ("" = none, its vertex paint is its colour).
func skin_of(p: String) -> String:
	var bd := _bake_dir(p)
	for q in [STONE, LIVING, SKIN]:
		if bd != "" and (FileAccess.file_exists(bd.path_join("T_%s_BC%s.png" % [p, q])) or FileAccess.file_exists(bd.path_join("T_%s_RC%s.png" % [p, q]))): return q
	return ""

## The piece's baked material, or null when baking is off or the piece has no maps.
## coat: the ruling colour this place wears (T_<piece>_BC<skin>_<coat>.png, tools/reef_rock/cover.py), "" or one it does not have = the piece's own map; shape maps are shared.
func _baked_material(p: String, coat := "") -> ShaderMaterial:
	if coat != "":
		var f := _bake_dir(p).path_join("T_%s_BC%s_%s.png" % [p, skin_of(p), coat]); var own := _baked_material(p)
		if own != null and own.get_shader_parameter("use_rc") == 1.0:      # one map for every colour
			if not _baked.has(p + ":" + coat): _baked[p + ":" + coat] = own.duplicate(); _coat_of_place(_baked[p + ":" + coat], coat)
			return _baked[p + ":" + coat]
		if own == null or not FileAccess.file_exists(f): return own
		if not _baked.has(p + ":" + coat): _baked[p + ":" + coat] = own.duplicate(); _baked[p + ":" + coat].set_shader_parameter("bake_bc", _image_tex(f))
		return _baked[p + ":" + coat]
	if _baked.has(p): return _baked[p]
	_baked[p] = null
	var bd := _bake_dir(p)
	# a style bake folder may hold only the re-painted GLB (same UVs as the default bake): its maps then come from the default bake
	var no := skin_of(p); var grown := no != ""
	var md := bd if bd != "" and FileAccess.file_exists(bd.path_join("T_%s_N%s.png" % [p, no])) else baked_dir
	if bd == "" or not FileAccess.file_exists(md.path_join("T_%s_N%s.png" % [p, no])) \
			or not FileAccess.file_exists(md.path_join("T_%s_ORM%s.png" % [p, no])) \
			or not FileAccess.file_exists(bd.path_join(p + ".glb")): return null
	var key := "rock" if _kind(p) == "rock" else ""   # the one kind rule (kit SB_ heads and grown v8 heads; was SB_Bommie only: v8 bakes never drew, 19 Dec)
	for k in DETAIL:
		if not k.begins_with("rock") and k in p: key = k
	if key == "": return null
	var m := _detail_material(("rock_stone" if no == STONE else "rock_living" if no == LIVING else "rock_grown") if grown and key == "rock" else key)
	# albedo = the piece's COLOR_0 (kf_paint, one colour source); the bake adds the form normal and the packed AO/roughness (11 Dec)
	m.set_shader_parameter("bake_n", _image_tex(md.path_join("T_%s_N%s.png" % [p, no]), true))
	m.set_shader_parameter("bake_orm", _image_tex(md.path_join("T_%s_ORM%s.png" % [p, no])))
	if grown:
		var rc := md.path_join("T_%s_RC%s.png" % [p, no])
		if FileAccess.file_exists(rc): m.set_shader_parameter("bake_rc", _image_tex(rc)); m.set_shader_parameter("use_rc", 1.0); _coat_of_place(m, "gold")
		else: m.set_shader_parameter("bake_bc", _image_tex(md.path_join("T_%s_BC%s.png" % [p, no]))); m.set_shader_parameter("use_bake_bc", 1.0)
		if key == "rock": m.set_shader_parameter("bump_k", 1.4); m.set_shader_parameter("grain_shade_k", 1.0); m.set_shader_parameter("grain_px", Vector2(90, 200))   # its features are twice the old tiles' size: they read from about 1.5 m
	_baked[p] = m
	return m

## The rock shader with a kind's near grain and no baked maps yet (its defaults: flat normal, open AO).
func _detail_material(key: String) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load(ROCK); m.set_shader_parameter("skirt_k", skirt_k); _style_light(m)
	var dt: Array = DETAIL[key]
	var b_name: String = dt[3] if dt[3] != "" else dt[0]
	m.set_shader_parameter("det_a_bc", _image_tex(tex_dir.path_join("T_%s_BC.png" % dt[0])))
	m.set_shader_parameter("det_a_orm", _image_tex(tex_dir.path_join("T_%s_ORM.png" % dt[0])))
	m.set_shader_parameter("det_b_bc", _image_tex(tex_dir.path_join("T_%s_BC.png" % b_name)))
	m.set_shader_parameter("det_b_orm", _image_tex(tex_dir.path_join("T_%s_ORM.png" % b_name)))
	m.set_shader_parameter("tile_a", dt[1]); m.set_shader_parameter("mean_a", dt[2])
	m.set_shader_parameter("tile_b", dt[4] if dt[3] != "" else dt[1]); m.set_shader_parameter("mean_b", dt[5] if dt[3] != "" else dt[2])
	m.set_shader_parameter("amount", dt[6]); m.set_shader_parameter("top_mix", 1.0 if key.begins_with("rock") else 0.0)
	return m

## The dress rocks' material for hard ground that has vertex paint only (LayeredFloor's plates and rubble).
func rock_material() -> ShaderMaterial:
	return _detail_material("rock")

func _material_for(kind: String, p := "") -> Material:
	var bm := _baked_material(p) if p != "" else null
	if bm != null: return bm
	if kind == "skirt":
		if ground_material: return ground_material
		var m := _seabed.duplicate(); ProgramFit.set_value(m, "sand_lock", 1.0); ProgramFit.set_value(m, "skirt_k", 0.0); return m
	if p.begins_with("kf_fan"):   # sea fans: membrane vertices (COLOR.a 0.5, kf_paint from colony.js v79 sheet) get back-light transmission
		if _sheet_mat == null: _sheet_mat = _seabed.duplicate(); ProgramFit.set_value(_sheet_mat, "sheet_k", 1.0); WaterSway.join(_sheet_mat, FAN_TAU)
		return _sheet_mat
	return _seabed

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE: SunMap.drop_level(self); WorldRoot.drop_level_water(self)
	if what == NOTIFICATION_PREDELETE:      # the loaded pieces every item is copied from stand outside the tree: nobody else frees them (234 meshes outlived the level, 23 Dec)
		for k in cache:
			if is_instance_valid(cache[k]) and not (cache[k] as Node).is_inside_tree(): (cache[k] as Node).free()

## Builds every item (unseated: y from the manifest). Call seat() once the floor collision is in the physics space.
func build() -> void:
	WorldRoot.set_light(manifest, anchor_xform, self)   # where the sun lands here, the water's depth, colour and finish (its "sun", "water" and "light")
	var opts := OS.get_environment("AO_DRESS_OPT").split(",", false)   # optional item groups ("opt" in the manifest), off unless named: trial levers wait for a blind pairwise win before they draw by default
	for it in manifest.get("items", []):
		if it.has("opt") and not (String(it.opt) in opts): continue
		if not layered_floor.is_empty() and (String(layered_floor.drop_role) in String(it.get("role", "")) or String(it.p) in layered_floor.drop_pieces): continue
		_add(it, String(it.p))
		if it.has("with"):   # companion pieces sharing the item's transform (sand skirt, rubble foot): one name or a list
			var w = it["with"]
			for q in (w if w is Array else [w]):
				if layered_floor.is_empty() or not (_kind(String(q)) in layered_floor.drop_kinds): _add(it, String(q))
	print("DRESS ", name, " ", stats)

func _kind(p: String) -> String:
	# one rule shared with the level tool's rules.js (v8 heads, 13 Dec): skirts first, then rock heads (kit SB_ and grown v8_ heads)
	if p.begins_with("SB_Skirt") or p.ends_with("_skirt") or "_skirt_" in p: return "skirt"
	if p.begins_with("SB_") or p.begins_with("v8_head_") or p.begins_with("v8_bommie_") or p.begins_with("v8_pinnacle_"): return "rock"
	if "seagrass" in p: return "grass"
	return "coral"

## Candidate pieces under versioned names (gap plan rule, Gary 13 Dec 08:33Z: store pieces are never replaced in place while a
## baseline uses them): AO_PIECE_SWAP="kf_table_5=kf_table_5_v64,SB_Skirt_0=SB_Skirt_0_fill" draws the candidate in the baseline's place.
var _swap := _parse_swap(OS.get_environment("AO_PIECE_SWAP"))
static func _parse_swap(s: String) -> Dictionary:
	var d := {}
	for kv in s.split(",", false):
		var ab := kv.split("=")
		if ab.size() == 2: d[ab[0].strip_edges()] = ab[1].strip_edges()
	return d

func _add(it: Dictionary, p: String) -> void:
	p = String(_swap.get(p, p))
	var tpl := _template(p)
	if tpl == null: return
	var kind := _kind(p)
	var inst := tpl.duplicate() as Node3D
	var holder := Node3D.new(); holder.name = "%s_%d" % [p, items.size()]
	var s := float(it.get("s", 1.0))
	var b := Basis(Vector3.UP, float(it.get("rot", 0.0)))
	if it.has("tilt"):   # layout v0.4.8 "tilt": [angle, azimuth] (rad): up leans by angle toward layout azimuth atan2(dy, dx), after rot, about the seat point (same as rig scene_v8.py)
		var az := float(it.tilt[1])
		b = Basis(kf([-sin(az), cos(az), 0.0]).normalized(), float(it.tilt[0])) * b
	holder.transform = Transform3D(anchor_xform.basis * b.scaled(Vector3.ONE * s), to_world(it.at))
	add_child(holder)
	var body: CollisionObject3D = null
	if kind == "grass":
		body = Area3D.new(); body.monitoring = false; body.monitorable = true; body.set_meta("soft", true)
	else:
		body = StaticBody3D.new()
	body.name = "Body"; holder.add_child(body)
	var mat := _material_for(kind, p); var skin := CoralSkin.of(p) if kind == "coral" else 0.0
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name)
		var xf: Transform3D = mi.transform   # pieces are exported flat (one level), mesh at its node transform
		if "_COL_" in n:
			var cs := CollisionShape3D.new(); var sh := ConvexPolygonShape3D.new(); sh.points = mi.mesh.get_faces()
			cs.shape = sh; cs.transform = xf; body.add_child(cs); stats.hulls += 1
		elif n.ends_with("_TRI"):
			var cs := CollisionShape3D.new(); var sh := ConcavePolygonShape3D.new(); sh.set_faces(mi.mesh.get_faces())
			cs.shape = sh; cs.transform = xf; body.add_child(cs); stats.concave += 1
		else:
			var vis := MeshInstance3D.new(); vis.name = n; vis.mesh = mi.mesh; vis.transform = xf
			for si in vis.mesh.get_surface_count(): vis.set_surface_override_material(si, mat)
			if kind == "skirt" and seam and vis.mesh is ArrayMesh and (vis.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_TEX_UV2) != 0:
				vis.set_instance_shader_parameter("contact_k", 1.0)   # the skirt's UV2.x contact shade; a skirt without UV2 (older export) stays unshaded, never black
			if skin > 0.0: vis.set_instance_shader_parameter("skin_kind", skin)
			if mat == _sheet_mat and mat != null:
				var vb := xf * vis.mesh.get_aabb(); vis.set_instance_shader_parameter("sway_h", maxf(vb.end.y * s, 0.05))   # its height over its foot (m)
			holder.add_child(vis); stats.tris += vis.mesh.get_faces().size() / 3
			if ShadowCopy.on and (kind == "rock" or kind == "coral" and mat != _sheet_mat):   # every rock head's and big coral's sun shadow comes from a light copy (world_dress/shadow_copy.gd); a fan sways, which a copy would not
				var ck := "%s/%s/%.2f" % [p, n, s]
				if not _shadow_copies.has(ck): _shadow_copies[ck] = ShadowCopy.make(vis.mesh, s, shadow_max_err if kind == "rock" else minf(shadow_max_err, ShadowCopy.CORAL_ERR))
				if ShadowCopy.give(vis, _shadow_copies[ck]):
					stats["shadow_copies"] = int(stats.get("shadow_copies", 0)) + 1
					stats["shadow_tris_saved"] = int(stats.get("shadow_tris_saved", 0)) + int(_shadow_copies[ck].src_tris) - int(_shadow_copies[ck].tris)
			if kind == "grass":   # soft volume: the tile's own box (swim-through)
				var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); var bb: AABB = vis.mesh.get_aabb()
				bx.size = bb.size; cs.shape = bx; cs.transform = xf * Transform3D(Basis(), bb.get_center()); body.add_child(cs); stats.soft += 1
	inst.free()
	if kind == "coral": _add_near(p, holder, s, mat)
	items.append({"node": holder, "item": it, "kind": kind, "p": p})
	stats.items += 1

const NEAR_END := 2.1   # m: look/coral_near.gdshaderinc CORAL_NEAR_M.y

## A hero coral's near bodies (<piece>_near.glb beside it): drawn only where one of them can stand out of its arm. No collision, no shadow of their own.
func _add_near(p: String, holder: Node3D, s: float, mat: Material) -> void:
	var tpl := _template(p + "_near", true)
	if tpl == null: return
	for mi in tpl.find_children("*", "MeshInstance3D", true, false):
		var vis := MeshInstance3D.new(); vis.name = "Near"; vis.mesh = mi.mesh; vis.material_override = mat
		vis.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; vis.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		vis.set_instance_shader_parameter("near_k", 1.0)
		if CoralSkin.of(p) > 0.0: vis.set_instance_shader_parameter("skin_kind", CoralSkin.of(p))
		vis.visibility_range_end = NEAR_END + vis.mesh.get_aabb().size.length() * 0.5 * s; holder.add_child(vis)
		stats["near_tris"] = int(stats.get("near_tris", 0)) + vis.mesh.get_faces().size() / 3

func _aabb_world(holder: Node3D) -> AABB:
	var out := AABB(); var first := true
	for mi in holder.get_children():
		if mi is MeshInstance3D:
			var bb: AABB = mi.global_transform * mi.get_aabb()
			out = bb if first else out.merge(bb); first = false
	return out

## Seat rays see the static world only (layer 1: sand, rock, terrain). Movers live on layer 2 (the girl, blockout riders,
## creatures): 18 Dec an aquarium table coral was seated 3.37 m up on the manta blockout swimming over it at build time.
const GROUND_MASK := 1
## The stamp of the built floor laid under this dress (LayeredFloor.lay), or empty. That floor brings its own rock feet and hard ground, so its
## drop_kinds (sand skirts), drop_role (stand-in knolls) and drop_pieces (loose rubble, laid again on it) are not built; and since it was built round rocks standing on the level's
## ground, everything but the hard-seated colonies and the grass is seated on that (LayeredFloor.LEVEL_GROUND), as are the cameras.
var layered_floor := {}
## Before build(). The painted sand film at a ROCK's foot goes too (seat() leaves its seat_y unset): it is a level band over the level's ground, and
## this floor has relief (under the key ledge the sand lies 15 cm lower, and the band hung over it as a pale wall).
func stand_on(stamp: Dictionary) -> void:
	layered_floor = stamp

func _seat_mask(e: Dictionary) -> int:
	return GROUND_MASK if layered_floor.is_empty() or e.kind == "grass" or String(e.item.get("seat", "")) == "hard" else LayeredFloor.LEVEL_GROUND
var _moved := {}
var stalk_keep := OS.get_environment("AO_STALK_KEEP") != "0"   # on since baseline A35 (14 Dec, won blind vs A32 both runs, critic_fable_a48_stalk_keep): stalked corals keep their seat when their skirt is laid (see seat()); AO_STALK_KEEP=0 off for pairs
var join := OS.get_environment("AO_JOIN") == "1"   # trial (13 Dec, gap plan lever 1): rock foot blends into the real ground height (join_f)

## Drops every item onto the ground under it. Items whose origin is their base (rocks, corals) are seated at the origin; tiles that
## keep their own offsets (meadow beds) are seated by their footprint's lowest point, 1.5 cm into the sand (habitat.seat_blades).
func seat(space: PhysicsDirectSpaceState3D, sink := 0.015) -> Dictionary:
	var rep := {"seated": 0, "no_ground": 0, "dy": []}
	var moved := _moved   # body RID -> dy this pass: the physics space still holds bodies where they were until the next physics step
	# Hard-seat items go last: they rest on rock and skirts, so those must be seated first. In manifest order a colony listed before
	# its knoll (lagoon_v8 items 56/58 before knolls 63/64) seated on the knoll's unseated spawn, and the knoll moved after (19 Dec).
	var order := []
	for pass_hard in [false, true]:
		for e in items:
			if (String(e.item.get("seat", "")) == "hard") == pass_hard:
				order.append(e)
	for e in order:
		var h: Node3D = e.node
		var keep: bool = int(e.item.get("keep", 0)) == 1
		var probe: Vector3 = h.global_position
		var bb := _aabb_world(h)
		if keep: probe = bb.get_center()
		var ay := anchor_xform.origin.y
		var q := PhysicsRayQueryParameters3D.create(Vector3(probe.x, ay + seat_span.x, probe.z), Vector3(probe.x, ay - seat_span.y, probe.z))
		q.collide_with_areas = false
		q.collision_mask = _seat_mask(e)
		var excl := []
		var hard := String(e.item.get("seat", "")) == "hard"   # rests on whatever hard ground is under it: rock (seated above) or sand (key frame v7)
		for x in items:
			if not hard or x == e or not (x.kind in ["rock", "skirt"]): excl.append(x.node.get_node("Body").get_rid())
		q.exclude = excl
		var hit := space.intersect_ray(q)
		if hit.is_empty(): rep.no_ground += 1; continue
		var gy: float = hit.position.y + float(moved.get(hit.rid, 0.0))   # a rock seated earlier in this pass: its surface under a vertical ray moved by its dy
		var under := hit
		while float(moved.get(under.rid, 0.0)) < 0.0:   # that rock went down: what the ray would meet under its old place may stand higher now (22 Dec: a spire sank 8 cm into a plate, seated on the rock beside it)
			excl.append(under.rid); q.exclude = excl
			under = space.intersect_ray(q)
			if under.is_empty(): break
			var uy: float = under.position.y + float(moved.get(under.rid, 0.0))
			if uy > gy: gy = uy; hit = under
		var dy := (gy - sink - bb.position.y) if keep else (gy + float(e.item.at[2]) - h.global_position.y)
		# the sand it was seated on, for the sediment skirt. A piece that rests on rock has no sand to settle on it (22 Dec: every lagoon
		# coral stands on a rock head, and the lowest 12-24 cm of each, up to half a small colony, was painted sand). The built floor
		# brings its own sand up to the rocks' feet
		e["on_sand"] = Substrate.is_soft(hit.collider, hit.position)
		if e.on_sand and e.kind != "skirt" and e.kind != "grass" and (layered_floor.is_empty() or e.kind != "rock"):
			for mi in h.find_children("*", "MeshInstance3D", false, false): (mi as MeshInstance3D).set_instance_shader_parameter("seat_y", gy)
		h.global_position.y += dy; rep.seated += 1; rep.dy.append(snappedf(dy, 0.001)); moved[h.get_node("Body").get_rid()] = dy
		e["seat_rid"] = hit.rid; e["seat_probe"] = probe
	# cameras stand on the sand like the items: the key frame's heights (cam 1.05 m, look 0.58 m) are over ITS sand (z 0). r7: on the
	# drawn floor (0.17 m under the anchor here) an anchor-relative camera stood 1.22 m up, so the near corals sat ~7 % low in frame.
	var excl2 := []
	for x in items: excl2.append(x.node.get_node("Body").get_rid())
	for cn in manifest.get("cams", {}):
		var g := []
		for key in ["at", "look"]:
			var w := to_world(manifest.cams[cn][key])
			var q2 := PhysicsRayQueryParameters3D.create(Vector3(w.x, anchor_xform.origin.y + seat_span.x, w.z), Vector3(w.x, anchor_xform.origin.y - seat_span.y, w.z))
			q2.exclude = excl2; q2.collide_with_areas = false; q2.collision_mask = GROUND_MASK if layered_floor.is_empty() else LayeredFloor.LEVEL_GROUND
			var hit2 := space.intersect_ray(q2)
			g.append(0.0 if hit2.is_empty() else float(hit2.position.y) - anchor_xform.origin.y)
		_cam_ground[cn] = g
	rep["cam_ground"] = _cam_ground
	var nconf := 0
	var conf_gy := {}   # conformed skirt body RID -> the sand height it was built over (its seat)
	for e in items:
		if e.kind == "skirt" and e.item.get("conform", false):
			nconf += _conform_skirt(e, space, excl2)
			conf_gy[e.node.get_node("Body").get_rid()] = e.node.global_position.y - (float(e.item.at[2]) if e.item.at.size() > 2 else 0.0)
	if nconf:
		rep["conformed_verts"] = nconf
		# foot3 (lead A33: stones and the coral lump re-seated on the ramp looked perched): an item seated on a conformed skirt sat on its
		# un-laid surface; the laid surface there moved by (floor under it - the skirt's seat), the same shift _conform_skirt gave its vertices
		var res := []
		for e in items:
			if e.kind == "skirt" or not e.has("seat_rid") or not conf_gy.has(e.seat_rid): continue
			var pr: Vector3 = e.seat_probe
			var q3 := PhysicsRayQueryParameters3D.create(Vector3(pr.x, anchor_xform.origin.y + seat_span.x, pr.z), Vector3(pr.x, anchor_xform.origin.y - seat_span.y, pr.z)); q3.exclude = excl2; q3.collide_with_areas = false
			var h3 := space.intersect_ray(q3)
			if h3.is_empty(): continue
			var dd := float(h3.position.y) - float(conf_gy[e.seat_rid])
			# A43 (reseat alone tied: stones bedded, but the stalked table lost its flared foot into the sand): a STALKED piece (its foot,
			# the verts within 3 cm of its lowest point, spans < 40 % of its plan) keeps its seat: its flare was grown to meet the bank as
			# seated (the laid surface under its ring is as low as under its origin, so a foot-ring rule gave the same 5 cm drop); wide
			# pieces (stones, rubble, mounds) take the shift and bed in
			var foot := _foot_points(e.node) if stalk_keep else []
			if foot.size() > 0:
				var bb4 := _aabb_world(e.node); var lo := Vector2(1e9, 1e9); var hi := Vector2(-1e9, -1e9)
				for fp in foot: lo = Vector2(minf(lo.x, fp.x), minf(lo.y, fp.z)); hi = Vector2(maxf(hi.x, fp.x), maxf(hi.y, fp.z))
				if maxf(hi.x - lo.x, hi.y - lo.y) < 0.4 * maxf(bb4.size.x, bb4.size.z): dd = 0.0
			e.node.global_position.y += dd; res.append(snappedf(dd, 0.001))
		rep["reseated_on_conform"] = res
	if join: rep["join"] = _bake_join(space)
	_space = space; _excl = excl2
	return rep

## A key-frame point (x, y, z over the sand) in the world, its height over the drawn sand under it (after seat()).
func on_sand(v: Array) -> Vector3:
	var w := to_world(v)
	if _space == null: return w
	var q := PhysicsRayQueryParameters3D.create(Vector3(w.x, anchor_xform.origin.y + seat_span.x, w.z), Vector3(w.x, anchor_xform.origin.y - seat_span.y, w.z))
	q.exclude = _excl; q.collide_with_areas = false
	var hit := _space.intersect_ray(q)
	return w if hit.is_empty() else w + Vector3.UP * (float(hit.position.y) - anchor_xform.origin.y)

## No item may stand in a keep-clear volume (the school's space). Checked against the real collision (hulls), not boxes: an arch's
## box covers its own gate. Returns the intruders.
func keep_clear_report(space: PhysicsDirectSpaceState3D) -> Array:
	var bad := []
	for kc in manifest.get("keep_clear", []):
		if not kc.has("size"): continue
		var bx := BoxShape3D.new(); bx.size = Vector3(float(kc.size[0]), float(kc.size[2]), float(kc.size[1])) * 2.0
		var q := PhysicsShapeQueryParameters3D.new(); q.shape = bx
		q.transform = Transform3D(anchor_xform.basis * Basis(Vector3.UP, float(kc.get("heading", 0.0))), to_world(kc.at))
		q.collide_with_areas = true
		for hit in space.intersect_shape(q, 32):
			var n: Node = hit.collider
			bad.append([kc.what, String(n.get_parent().name)])
	return bad

func cam(name_: String) -> Array:
	var c: Dictionary = manifest.cams[name_]
	var g: Array = _cam_ground.get(name_, [0.0, 0.0])   # heights over the sand once seat() has run
	return [to_world(c.at) + Vector3.UP * g[0], to_world(c.look) + Vector3.UP * g[1], float(c.vfov)]

## JOIN: per seated rock, the drawn ground height under it (floor + sand skirts; rocks, corals and grass skipped) on a 5 cm grid over
## its footprint + 0.3 m, into a per-instance copy of its material (ground_h / ground_rect / join_k). Run after seat(): bodies seated in
## this pass are still at their old place in the physics space, so a hit on a skirt adds that skirt's dy (as seat() does).
## foot2 (14 Dec, lead A29: foot1's bank met the floor in a stair-stepped dark seam = the skirt's 5 cm grid edge lying near-coplanar with the
## drawn floor, whose relief the piece never saw): an item with "conform": true has its sand skirt laid ON the real floor at seat time. Each
## skirt vertex keeps its bank height above the sand it was built on (piece frame z over the item's seat) but over the floor under it (a ray,
## items excluded); where the bank has run out (height <= 0, the skirt's own edge drop) it sinks 3 cm under the floor, so the visible edge
## is the bank's smooth zero contour, not the grid boundary. Normals: the deformed mesh's own, blended to the floor normal as the bank height
## goes to 0 (no crease where it meets the floor). The concave collision takes the same faces.
## up to 16 world points of a piece's foot: its visual vertices within 3 cm of its lowest point
func _foot_points(holder: Node3D) -> Array:
	var pts := []; var lowy := 1e9
	for mi in holder.get_children():
		if mi is MeshInstance3D: lowy = minf(lowy, (mi.global_transform * mi.get_aabb()).position.y)
	for mi in holder.get_children():
		if not (mi is MeshInstance3D): continue
		var xf: Transform3D = mi.global_transform
		for si in mi.mesh.get_surface_count():
			var v: PackedVector3Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			for w in v:
				var p := xf * w
				if p.y < lowy + 0.03: pts.append(p)
	if pts.size() > 16:
		var step := pts.size() / 16.0; var out := []
		for k in 16: out.append(pts[int(k * step)])
		return out
	return pts

func _conform_skirt(e: Dictionary, space: PhysicsDirectSpaceState3D, excl: Array) -> int:
	var h: Node3D = e.node
	var gy0 := h.global_position.y - float(e.item.at[2]) if e.item.at.size() > 2 else h.global_position.y   # the sand under the item origin
	var n := 0
	for mi in h.get_children():
		if not (mi is MeshInstance3D): continue
		var src: Mesh = mi.mesh
		var out := ArrayMesh.new()
		for si in src.get_surface_count():
			var arr := src.surface_get_arrays(si)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var nm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var xf: Transform3D = mi.global_transform; var ix := xf.affine_inverse()
			var hk := PackedFloat32Array(); hk.resize(v.size()); var fnrm := PackedVector3Array(); fnrm.resize(v.size())
			for i in v.size():
				var p := xf * v[i]
				var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, p.y + 4.0, p.z), Vector3(p.x, p.y - 4.0, p.z))
				q.exclude = excl; q.collide_with_areas = false
				var hit := space.intersect_ray(q)
				var fy := gy0; var fn := Vector3.UP
				if not hit.is_empty(): fy = float(hit.position.y); fn = hit.normal
				var hb := p.y - gy0
				var y := fy + (hb if hb > 0.0 else -0.03)
				v[i] = ix * Vector3(p.x, y, p.z); hk[i] = hb; fnrm[i] = (ix.basis * fn).normalized()
			arr[Mesh.ARRAY_VERTEX] = v
			var tmp := ArrayMesh.new(); tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var st := SurfaceTool.new(); st.create_from(tmp, 0); st.generate_normals()
			var arr2 := st.commit_to_arrays()
			# SurfaceTool keeps vertex order for indexed input; guard anyway
			if (arr2[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() == v.size():
				var gn: PackedVector3Array = arr2[Mesh.ARRAY_NORMAL]
				for i in v.size():
					var w := 1.0 - smoothstep(0.0, 0.06, hk[i])
					gn[i] = gn[i].lerp(fnrm[i], w).normalized()
				arr[Mesh.ARRAY_NORMAL] = gn
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			n += v.size()
		var mats := []
		for si in src.get_surface_count(): mats.append(mi.get_surface_override_material(si))
		mi.mesh = out
		for si in out.get_surface_count(): mi.set_surface_override_material(si, mats[si])
		var body := h.get_node_or_null("Body")
		if body:
			for cs in body.get_children():
				if cs is CollisionShape3D and cs.shape is ConcavePolygonShape3D:
					var sh := ConcavePolygonShape3D.new(); var f := out.get_faces()
					var t: Transform3D = cs.transform.affine_inverse() * mi.transform
					for k in f.size(): f[k] = t * f[k]
					sh.set_faces(f); cs.shape = sh
	return n

func _bake_join(space: PhysicsDirectSpaceState3D, cell := 0.05) -> Dictionary:
	var out := {"rocks": 0, "rays": 0, "miss": 0}
	var excl := []
	for x in items:
		if x.kind != "skirt": excl.append(x.node.get_node("Body").get_rid())
	for e in items:
		if e.kind != "rock": continue
		var bb := _aabb_world(e.node).grow(0.3)
		var nx := int(ceil(bb.size.x / cell)) + 1; var nz := int(ceil(bb.size.z / cell)) + 1
		var img := Image.create(nx, nz, false, Image.FORMAT_RF)
		var top := bb.end.y + 1.0; var bot := bb.position.y - 3.0
		for j in nz:
			for i in nx:
				var x := bb.position.x + i * cell; var z := bb.position.z + j * cell
				var q := PhysicsRayQueryParameters3D.create(Vector3(x, top, z), Vector3(x, bot, z)); q.exclude = excl; q.collide_with_areas = false
				var hit := space.intersect_ray(q); out.rays += 1
				var gy := bot
				if hit.is_empty(): out.miss += 1
				else: gy = float(hit.position.y) + float(_moved.get(hit.rid, 0.0))
				img.set_pixel(i, j, Color(gy, 0, 0))
		var tex := ImageTexture.create_from_image(img)
		for mi in e.node.get_children():
			if mi is MeshInstance3D:
				for si in mi.mesh.get_surface_count():
					var m = mi.get_surface_override_material(si)
					if m is ShaderMaterial:
						var m2: ShaderMaterial = m.duplicate()
						m2.set_shader_parameter("ground_h", tex); m2.set_shader_parameter("ground_rect", Vector4(bb.position.x - 0.5 * cell, bb.position.z - 0.5 * cell, nx * cell, nz * cell))
						ProgramFit.set_value(m2, "join_k", 1.0); mi.set_surface_override_material(si, m2)
		out.rocks += 1
	return out
