## Star field 0.1.0 (sky thread, 29 Dec 2026): the stars of a sky mood, each a small light of its own (look/star_field.gdshader): 60,000 in one list
## (tools/sky/grow_stars.py), few bright and very many faint as in nature, more along the Milky Way, some in clusters; the sea animals (world_dress/sky/figures.json) are told by their stars alone. Gary, 29 Dec: "Also night sky! Stars, constellations. Moons. Milky Way. Colors. Twinkles."
## A mood asks for it with "stars": {"gain", "size", "colour", "twinkle", "faint", "milky", "falling"}. WorldRoot keeps it: push() with every new light, step() every picture.
class_name StarField
extends MeshInstance3D
const FIGURES := "res://world_dress/sky/figures.json"
const WAYS := {"gain": 3.0, "size": 1.0, "colour": 1.0, "twinkle": 1.0, "faint": 0.8, "falling": 60.0,      # falling = s between two falling stars, about; 0 = none
	"milky": 0.02, "low": [0.0, 0.0, 0.0], "high": [0.0, 0.0, 0.0], "glow": [], "photo": 0.5}      # nits: the Milky Way, the night's own glow over the sea and overhead (they light the sea: SkyMap.night_light); glow = layers of glowing air, up to three, each [r, g, b, height, wide, toward (degrees from the key light), how much to that side, waves]; photo = how much of its colour the night's sky keeps in the finish
const FACE := {"cap": 1.0, "sat": 1.0, "craters": 0.45, "maria": 0.32, "halo": 0.10, "wide": 1.6, "shine": 0.4, "melt": 0.0, "A": [1.26, 1.07, 0.42], "B": [0.78, 0.98, 1.30]}      # the moons of a mood ("moons"); melt = how much they sit in the air (look/sky.gdshader, moon_in_air)
static func asked(m: Dictionary) -> Dictionary: return WAYS.merged(m.get("stars", {}), true) if not m.is_empty() else WAYS.merged({"milky": 0.0}, true)
const POLE := Vector3(0.46, -0.30, 0.83); const CORE := Vector3(1.0, 0.4, 0.0)      # the band's pole and its heart, in the sky's own axes (as look/sky_stars.gdshaderinc)
static var _mesh: ArrayMesh; static var _mesh_low: ArrayMesh
var mat := ShaderMaterial.new(); var way := WAYS; var _next := -1.0; var _rng := RandomNumberGenerator.new()

## below = the same stars as seen from under water, the bright ones alone (look/star_below.gdshader), drawn after the sea's underside, whose light they multiply
func _init(below := false) -> void:
	name = "StarsBelow" if below else "StarField"; if below and _mesh_low == null: _mesh_low = _grow(_bright())
	if not below and _mesh == null: _mesh = _grow(list())
	mesh = _mesh_low if below else _mesh; mat.shader = load("res://look/star_below.gdshader" if below else "res://look/star_field.gdshader"); mat.set_shader_parameter("list", _bright() if below else list()); mat.render_priority = 4 if below else -120
	material_override = mat; cast_shadow = SHADOW_CASTING_SETTING_OFF; gi_mode = GI_MODE_DISABLED
	custom_aabb = AABB(Vector3.ONE * -1e6, Vector3.ONE * 2e6); extra_cull_margin = 16384.0; mat.set_shader_parameter("fall", Vector4(-9, 0, 0, 0))

## The sky's own axes as Godot sees them now (north and the turn as WorldRoot hands them to the sky's program)
static func axes(north: Vector3, turn: float) -> Basis:
	var n := north.normalized(); return Basis(WorldRoot.to_godot(Vector3.RIGHT.rotated(n, turn)), WorldRoot.to_godot(Vector3.UP.rotated(n, turn)), WorldRoot.to_godot(Vector3.BACK.rotated(n, turn)))

func push(way_: Dictionary, sky: Basis, lift: float, a: Vector4, b: Vector4, lux := 0.0) -> void:
	way = way_
	mat.set_shader_parameter("drowned", 1.3 * maxf(lux - 0.2, 0.0))      # (a night with full moons has 0.19 lux; at dusk, 1 lux, only the brightest are out)
	mat.set_shader_parameter("turn", sky); mat.set_shader_parameter("lift", lift); mat.set_shader_parameter("moon_a", a); mat.set_shader_parameter("moon_b", b)
	mat.set_shader_parameter("below", 0.8 * pow(0.0074 / maxf(lux, 0.0074), 0.2))      # (under water they are counted against the sky's own light, and a moonlit sky is brighter)
	for k in ["gain", "size", "colour", "twinkle", "faint"]: mat.set_shader_parameter(k, float(way[k]))

## the next falling star at a time the story (or a film) picks, and where it falls: a direction in the world, or nothing = anywhere
func falls_at(t: float, toward := Vector3.ZERO) -> void: _next = t; _toward = toward
var _toward := Vector3.ZERO
func step(t: float) -> void:
	if float(way.falling) <= 0.0: return
	if _next < 0.0: _next = t + _rng.randf_range(0.3, 1.0) * float(way.falling)
	if t >= _next: var az := _rng.randf() if _toward == Vector3.ZERO else fposmod(atan2(_toward.z, _toward.x) / TAU, 1.0); var h := _rng.randf() if _toward == Vector3.ZERO else (_toward.y / maxf(Vector2(_toward.x, _toward.z).length(), .01) - .35) / .4; _toward = Vector3.ZERO; mat.set_shader_parameter("fall", Vector4(t, az, h, _rng.randf())); _next = t + _rng.randf_range(0.5, 1.5) * float(way.falling)

# ---- the list of all stars, grown by tools/sky/grow_stars.py; six corners a star, everything else the program reads from the list
static func frame_of(f: Dictionary) -> Array:      # where a figure lies: middle, right, up
	var at := Vector3(f.at[0], f.at[1], f.at[2]).normalized(); var r := (Vector3.BACK if absf(at.z) < 0.95 else Vector3.RIGHT).cross(at).normalized(); var u := at.cross(r);      # (to_godot turns the sky's axes over, so right is the other way round here)
	var t := deg_to_rad(float(f.turn))
	return [at, r * cos(t) + u * sin(t), u * cos(t) - r * sin(t)]
static func star_of(f: Dictionary, fr: Array, s: Array) -> Vector3:
	var k := tan(deg_to_rad(float(f.wide) * 0.5)); return (fr[0] + fr[1] * float(s[0]) * k + fr[2] * float(s[1]) * k).normalized()
static func figures() -> Dictionary: return JSON.parse_string(FileAccess.get_file_as_string(FIGURES)).figures

const STARS := "res://assets/sky/stars.bin.gz"; const STARS_W := 256
static var _list: ImageTexture
static func list() -> ImageTexture:
	if _list == null:
		var raw := FileAccess.get_file_as_bytes(STARS).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP); _list = ImageTexture.create_from_image(Image.create_from_data(STARS_W, raw.size() / (16 * STARS_W), false, Image.FORMAT_RGBAF, raw))
	return _list
const LOW := 0.5; static var _few: ImageTexture      # a star's light, from which on it is seen through the water: 2,700 of the 60,000
const SHARDS_FROM := 3.0
static func _bright() -> ImageTexture:
	if _few == null:
		var raw := list().get_image().get_data().to_float32_array(); var out := PackedFloat32Array()
		for i in range(0, raw.size(), 4): if raw[i + 2] > LOW: out.append_array(raw.slice(i, i + 4))
		for i in range(0, raw.size(), 4): if raw[i + 2] > SHARDS_FROM: var one := raw.slice(i, i + 4); one[2] = -one[2]; for k in 3: out.append_array(one)      # (less than nothing = a shard of that star: waves break a bright point into a loose handful, as in S. Miller's photo of a jellyfish under the sun)
		out.resize(ceili(out.size() / 4.0 / STARS_W) * STARS_W * 4); _few = ImageTexture.create_from_image(Image.create_from_data(STARS_W, out.size() / (4 * STARS_W), false, Image.FORMAT_RGBAF, out.to_byte_array()))
	return _few
static func _grow(of: ImageTexture) -> ArrayMesh:
	var V := PackedVector3Array(); V.resize(6 * (of.get_width() * of.get_height() + 1))      # (the last one is the falling star)
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = V; var out := ArrayMesh.new(); out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return out

const MILKY := "res://assets/sky/milky_way.webp.bin"; const MILKY_B := 0.7330382858376184      # (tools/sky/grow_milky_way.py B_MAX)
static var _milky: Image
static func milky_image() -> Image:
	if _milky == null and FileAccess.file_exists(MILKY): _milky = Image.new(); _milky.load_webp_from_buffer(FileAccess.get_file_as_bytes(MILKY))
	return _milky
## its soft copy, sixteen times smaller: what the sky's own map lays under the fine one
static func soft_image() -> Image:
	var im := milky_image(); if im == null: return null
	im = im.duplicate(); im.convert(Image.FORMAT_RGBA8); im.generate_mipmaps(); var w := im.get_width() >> 4; var h := im.get_height() >> 4; var at := im.get_mipmap_offset(4); return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, im.get_data().slice(at, at + w * h * 4))
static func milky_texture() -> Texture2D:
	var im := milky_image(); if im == null: return null
	im = im.duplicate(); im.generate_mipmaps(); return ImageTexture.create_from_image(im)
## The Milky Way small, for sums on the processor, and its light toward d (the stars' axes), as look/sky_map.glsl night() has it
static var _small: Image
static func small_image() -> Image:
	if _small == null and milky_image() != null: _small = milky_image().duplicate(); _small.resize(128, 30, Image.INTERPOLATE_LANCZOS)
	return _small
static func milky_at(im: Image, d: Vector3) -> Vector3:
	var p := POLE.normalized(); var b := asin(clampf(d.dot(p), -1.0, 1.0)); if absf(b) > MILKY_B: return Vector3.ZERO
	var c := (CORE - p * CORE.dot(p)).normalized(); var l := atan2(d.dot(p.cross(c)), d.dot(c)); var q := im.get_pixel(int((0.5 - l / TAU) * 128.0) % 128, clampi(int((0.5 - b / (2.0 * MILKY_B)) * 30.0), 0, 29))
	var v := Vector3(q.r * q.r, q.g * q.g, q.b * q.b) * 2.2; var y := .2126 * v.x + .7152 * v.y + .0722 * v.z; return (Vector3.ONE * y).lerp(v, 1.5).max(Vector3.ZERO) * (0.55 + 0.8 * y) * (1.0 - smoothstep(0.56, 0.72, absf(b)))
