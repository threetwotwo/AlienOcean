## Place light 0.1.0 (water and light thread, 24 Dec 2026): the light of a place with real rock, roofs and halls, worked out once by tools/blockout/place_light.py and kept beside its rock
## ("light_grid" in the level's record). It stands where the lagoon's live grid stands (adapters/godot/reef_light.gd: that one sees columns, not halls, and follows the eye), in the same
## form, so rock, sand, corals, fish and the girl read it as they are (look/reef_light.gdshaderinc w_fill_here). It holds the hour it was worked out for; at another hour it goes up and
## down with the light on open sand.
class_name PlaceLight
extends RefCounted

var grid: Resource
var tex: ImageTexture3D
var glow: ImageTexture3D
var ref := Vector3.ONE      # open sand's light when it was worked out, nits
## "deep": how far the eye opens in the dark. Light that is a hundredth of the open water's would be black in a picture; it is lifted to its own power 1 - deep (0 = as it is).
## A level's light may say it too ("water": {"deep"}), and each room its own.
var deep := 0.0

static var on := false      # a place's own grid is what the shaders read now (WorldRoot.place_light)
static func from(path: String) -> PlaceLight:
	if not ResourceLoader.exists(path): push_warning("no light for this place: " + path + " (tools/fetch_assets.py)"); return null
	var p := PlaceLight.new(); p.grid = load(path); return p

func setup(rs := RenderingServer) -> void:
	var g := grid; var n: Array = g.get_meta("n"); var o: Array = g.get_meta("org"); ref = Vector3(g.get_meta("sand_nits")[0], g.get_meta("sand_nits")[1], g.get_meta("sand_nits")[2])
	tex = _volume(g.get_meta("facings"), n[0], n[2], n[1] * 6); glow = _volume(g.get_meta("glow"), n[0], n[2], n[1])
	var s: float = g.get_meta("across")
	rs.global_shader_parameter_set("reef_light_tex", tex); rs.global_shader_parameter_set("place_glow_tex", glow)
	rs.global_shader_parameter_set("reef_light_rim", Vector4.ZERO); rs.global_shader_parameter_set("reef_light_org", Vector4(o[0] + 0.5 * s * (n[0] - 1), o[2] + 0.5 * s * (n[2] - 1), s, 1.0)); rs.global_shader_parameter_set("reef_light_lay", Vector4(o[1], g.get_meta("up"), n[1], n[0]))

static func _volume(b: PackedByteArray, w: int, h: int, d: int) -> ImageTexture3D:
	var im: Array[Image] = []; var one := w * h * 8
	for k in d: im.append(Image.create_from_data(w, h, false, Image.FORMAT_RGBAH, b.slice(k * one, (k + 1) * one)))
	var t := ImageTexture3D.new(); t.create(Image.FORMAT_RGBAH, w, h, d, false, im); return t

func step(sand: Vector3, rs := RenderingServer) -> void:
	var k := sand / ref.max(Vector3.ONE * 1e-6); rs.global_shader_parameter_set("reef_light_k", Vector4(k.x, k.y, k.z, WorldRoot.of_level("deep", deep)))

static func off(rs := RenderingServer) -> void: on = false; rs.global_shader_parameter_set("reef_light_k", Vector4(1, 1, 1, -1)); rs.global_shader_parameter_set("reef_light_org", Vector4.ZERO)
