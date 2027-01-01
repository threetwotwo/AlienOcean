## World textures 0.1.0 (engine thread): loads the Textures thread's package (world_textures_v1.zip, unzipped; outside git) into a
## ground_surface material: tiles, island sand field maps, linear tile means, and the locked art bible v1.6 colours.
class_name WorldTextures
extends RefCounted
const CAUS_ONE := 1.4   # style A caustic net strength on every surface: ground here, dress rock/coral (DressCell STYLE_LIGHT) and the reef (ReefCell)

const BIBLE := {"sand": "f0e1c0", "sand_d": "e3cca2", "rock": "797265", "rock_crev": "5f5a50", "turf": "7b8164", "crust": "a98a8e",
	"rub_a": "9f9583", "rub_b": "c5bfac"}
const SLOTS := {"rBC": "T_Rock_Reef_Base_BC.png", "rN": "T_Rock_Reef_Base_N.png", "rORM": "T_Rock_Reef_Base_ORM.png",
	"tBC": "T_Rock_Reef_Turf_BC.png", "tN": "T_Rock_Reef_Turf_N.png", "tORM": "T_Rock_Reef_Turf_ORM.png",
	"cBC": "T_Rock_Reef_Crust_BC.png", "cN": "T_Rock_Reef_Crust_N.png", "cORM": "T_Rock_Reef_Crust_ORM.png",
	"gBC": "T_Sand_Fine_BC.jpg", "gN": "T_Sand_Fine_N.png", "gM": "T_Sand_Fine_M.png",
	"dBC": "T_Sand_Debris_BCA.png", "dN": "T_Sand_Debris_N.png", "dM": "T_Sand_Debris_M.png",
	"fA": "T_SandField_A.png", "fB": "T_SandField_B.png", "fC": "T_SandField_C.png", "fD": "T_SandField_D.png",
	"sandFlow": "T_SandFlow.png"}   # Terrain's flow map (M_Seabed's input, maps_v19): near-bed flow, dune trough, crest; was never ported (29 Nov)

## On a graphics card these lie block compressed, as the rock's and the corals' maps do (DressCell._image_tex; 24 Dec 2026, found by the Unreal to Godot audit): plain
## they took 486 MB, four bytes a dot, and the sand reads up to 22 of them a pixel. Now about 120 MB, for half a second of loading. Normals keep two channels (the
## shader rebuilds the third, WS_UNPACKN). KEEP lose too much and stay plain: the sand's fine marks and the field the ripples turn by. AO_TEX_RAW=1 = all plain, as before.
const KEEP := ["gM", "fC"]
static var _live := {}      # file and way -> WeakRef of its texture: a place's second ground wears the first one's (27 Dec: they lay on the card twice)
static func _texture(dir: String, slot: String) -> ImageTexture:
	var file := dir.path_join(SLOTS[slot]); var packed := not slot in KEEP and OS.get_environment("AO_TEX_RAW") != "1" and RenderingServer.get_rendering_device() != null; var key := "%s %s" % [file, packed]
	var had: ImageTexture = _live[key].get_ref() if _live.has(key) else null
	if had != null: return had
	var img := Kept.map(file, packed and slot.ends_with("N"), not slot.begins_with("f"), packed, false); if img == null: return null
	var t := ImageTexture.create_from_image(img); _live[key] = weakref(t); return t

## The means of the pictures that the shader takes a colour's own share from
static func _means(dir: String) -> Dictionary:
	var pic := func(slot: String) -> Image: return Image.load_from_file(dir.path_join(SLOTS[slot])) if FileAccess.file_exists(dir.path_join(SLOTS[slot])) else null
	var out := {}
	for q in [["mRock", "rBC"], ["mTurf", "tBC"], ["mCrust", "cBC"]]: var im: Image = pic.call(q[1]); if im != null: im.generate_mipmaps(); out[q[0]] = mean_lin(im, true)
	var a: Image = pic.call("gBC"); var b: Image = pic.call("gM"); if a != null and b != null: a.generate_mipmaps(); b.generate_mipmaps(); out["mGrain"] = mean_grain(a, b)
	return out

static func lin(hex: String) -> Vector3:
	var c := Color("#" + hex)
	return Vector3(pow(c.r, 2.2), pow(c.g, 2.2), pow(c.b, 2.2))   # the Textures rule: pow 2.2 on the bible's sRGB

static func mean_lin(img: Image, srgb: bool) -> Vector3:
	var im: Image = img.duplicate(); im.resize(64, 64)
	var s := Vector3.ZERO
	for y in 64:
		for x in 64:
			var c: Color = im.get_pixel(x, y)
			s += Vector3(pow(c.r, 2.2), pow(c.g, 2.2), pow(c.b, 2.2)) if srgb else Vector3(c.r, c.g, c.b)
	return s / 4096.0

## The sand grain's mean as GroundBlend uses it (world_surface.gdshaderinc "grains"): the tile decoded with toLin, times its cavity shade,
## so that sand x grain / mean keeps the sand's own colour. Until 22 Dec this was the tile's stored mean (0.79, 0.75, 0.69 instead of
## about 0.57, 0.52, 0.43): sand nearer than about 1.5 m lost 30 % of its light, and because the grain fades in by the pixel's size on
## each flat triangle, the change showed as a faint straight edge across the near sand.
static func mean_grain(bc: Image, mask: Image) -> Vector3:
	var a: Image = bc.duplicate(); var b: Image = mask.duplicate(); a.resize(128, 128); b.resize(128, 128)
	var s := Vector3.ZERO
	for y in 128:
		for x in 128:
			var c: Color = a.get_pixel(x, y); var g: Color = b.get_pixel(x, y)
			var cv := (0.5 + 0.5 * clampf((g.r - 0.25) * 2.0, 0.0, 1.0)) * lerpf(1.0, g.b, 0.5)
			s += Vector3(pow(c.r, 2.2), pow(c.g, 2.2), pow(c.b, 2.2)) * lerpf(1.0, cv, 0.6) / 0.86
	return s / 16384.0

## wet ground (look/wet_ground.gdshaderinc, same law and WET_A): dry albedo -> wet, k 0..1. AO_SAND_WET=0 turns it off (lever pair).
const WET_A := 0.48
static var wet_k := float(OS.get_environment("AO_SAND_WET")) if OS.get_environment("AO_SAND_WET") != "" else 1.0
static func wet_albedo(a: Vector3, k: float) -> Vector3:
	var w := Vector3((1.0 - WET_A) * a.x / (1.0 - WET_A * a.x), (1.0 - WET_A) * a.y / (1.0 - WET_A * a.y), (1.0 - WET_A) * a.z / (1.0 - WET_A * a.z))
	return a.lerp(w, clampf(k, 0.0, 1.0))

## The sand's close relief (look/sand_close.gdshaderinc): one tile for every ground. AO_SAND_CLOSE=0 = none
static var close_k := float(OS.get_environment("AO_SAND_CLOSE")) if OS.get_environment("AO_SAND_CLOSE") != "" else 1.0
static var _close: ImageTexture = null
static func _close_tile() -> ImageTexture:
	if _close == null:
		var img := Image.load_from_file("res://look/sand_close.png")
		if img != null: img.generate_mipmaps(); _close = ImageTexture.create_from_image(img)
	return _close

static func make_material(dir: String) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://look/ground_surface.gdshader")
	for slot in SLOTS:
		var t := _texture(dir, slot)
		if t == null: push_warning("missing " + SLOTS[slot]); continue
		m.set_shader_parameter(slot, t)
	if m.get_shader_parameter("sandFlow") != null: m.set_shader_parameter("flow_on", 1.0)
	for k in [["cSand", "sand"], ["cSandD", "sand_d"], ["cRock", "rock"], ["cCrev", "rock_crev"], ["cTurf", "turf"], ["cCrust", "crust"],
			["cRubA", "rub_a"], ["cRubB", "rub_b"]]:
		m.set_shader_parameter(k[0], lin(BIBLE[k[1]]))
	# cRubMid: the sRGB midpoint of the two rubble colours, linear
	var a := Color("#" + BIBLE.rub_a); var b := Color("#" + BIBLE.rub_b); var mid := a.lerp(b, 0.5)
	m.set_shader_parameter("cRubMid", Vector3(pow(mid.r, 2.2), pow(mid.g, 2.2), pow(mid.b, 2.2)))
	var close := _close_tile(); if close != null and close_k > 0.0: m.set_shader_parameter("sand_close_tile", close); m.set_shader_parameter("sand_close", close_k)
	var means: Dictionary = Kept.thing("ground means " + dir, ["rBC", "tBC", "cBC", "gBC", "gM"].map(func(k): return dir.path_join(SLOTS[k])) + ["res://adapters/godot/world_textures.gd"], _means.bind(dir))
	for k in means: m.set_shader_parameter(k, means[k])
	# style candidates (plans/look/STYLE_AB.md; AO_STYLE=nemo = Gary's pick A, unset = today): the ground under the style's light law
	# (look/style_light.gdshaderinc)
	var st := AoStyle.current()
	if st == "nemo":
		m.set_shader_parameter("wrap_k", 0.25); m.set_shader_parameter("caustic_strength", CAUS_ONE)   # crisp, bright light net
		# the sand is Gary's #f0e1c0 (BIBLE), as everywhere else. Until 22 Dec style A drew it cooler (f1e8d6), tuned on 12 Dec while mean_grain's fault browned the near sand
	return m
