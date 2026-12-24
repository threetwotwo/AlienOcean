## Caustics map 0.2.0 (engine thread): the light net drawn once a frame into a small tile, as the Unreal lagoon did
## (lagoonwater v98: RT_LW_CausS1..3 -> RT_LW_CausRaw -> RT_LW_Caus, 512 px over the 2.56 m tile, r g b = 0.8, 2, 5 m).
## Three passes, each a SubViewport with one full-size ColorRect: the waves' slope in the mip each depth reads
## (look/caustics_slope.gdshader, 128 / 64 / 32 px), the focus (look/caustics_focus.gdshader) and the sun's disc
## (look/caustics_blur.gdshader). The result is the global sampler water_caus_map, read by look/caustics.gdshaderinc.
## The slopes are the FFT sea's own while it runs (global sea_on, adapters/godot/fft_sea.gd: cascade 2 is this tile,
## cascade 3 repeats 8 times over it), as in v98; otherwise the 32 waves of look/caustic_waves.gdshaderinc. from_sea =
## false keeps the 32 waves even with the sea (checks); the net then no longer matches the drawn surface.
## Owned by WorldRoot (.caustics). per_pixel = true switches every reader back to the per-pixel maths (checks);
## frozen_time >= 0 holds the net at that second (stills, comparisons), -1 = the engine's TIME.
class_name CausticsMap
extends Node

const PX := 512                       # v98 CAUS_PX
const SLOPE_PX := [128, 64, 32]       # v98 CAUS_MIPS[1..3]: 2, 4 and 8 cm texels over the tile
var slope_vps: Array[SubViewport] = []
var focus_vp: SubViewport
var map_vp: SubViewport
var enabled := true:                   # false: no light net at all (test level switch; the sun lights plain)
	set(v): enabled = v; _push()
var per_pixel := false:
	set(v):
		per_pixel = v; if v: build_per_pixel()
		_push()
## The per-pixel reader is left out of the game's programs (40,000 instructions in every lit material): checks put it back, and all of them are built anew
static func build_per_pixel() -> void:
	var inc := load("res://look/caus_check.gdshaderinc") as ShaderInclude
	if not "CAUS_PER_PIXEL" in inc.code: inc.code = "#define CAUS_PER_PIXEL\n"
	SunScreenEffect.own()
var from_sea := true:
	set(v):
		from_sea = v
		for vp: SubViewport in slope_vps: _mat(vp).set_shader_parameter("from_sea", 1.0 if v else 0.0)
var frozen_time := -1.0:
	set(v):
		frozen_time = v; _push()

static func _pass(px: int, shader_path: String) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(px, px); vp.disable_3d = true; vp.use_hdr_2d = true      # RGBA16F: slopes are signed, a focus reaches 12
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	var mat := ShaderMaterial.new(); mat.shader = load(shader_path)
	var rect := ColorRect.new(); rect.size = Vector2(px, px); rect.material = mat
	vp.add_child(rect)
	return vp

static func _mat(vp: SubViewport) -> ShaderMaterial:
	return (vp.get_child(0) as ColorRect).material as ShaderMaterial

func _init() -> void:
	name = "CausticsMap"
	FftSea.declare_globals()   # the slope pass reads sea_deriv / sea_patch / sea_on; they must exist before it compiles
	# in the order they feed each other, so one frame's waves reach the map in that frame
	for i in SLOPE_PX.size():
		var vp := _pass(SLOPE_PX[i], "res://look/caustics_slope.gdshader")
		vp.name = "Slope%d" % (i + 1); _mat(vp).set_shader_parameter("level", i)
		slope_vps.append(vp); add_child(vp)
	focus_vp = _pass(PX, "res://look/caustics_focus.gdshader"); focus_vp.name = "Focus"; add_child(focus_vp)
	map_vp = _pass(PX, "res://look/caustics_blur.gdshader"); map_vp.name = "Map"; add_child(map_vp)
	for i in SLOPE_PX.size():
		_mat(focus_vp).set_shader_parameter("s%d" % (i + 1), slope_vps[i].get_texture())
	_mat(map_vp).set_shader_parameter("src", focus_vp.get_texture())

## the key body's disc in sun radii (WorldRoot: 1 by day, the drawn moon at night): the map's disc blur (caustics_blur.gdshader)
var source_rad_k := 1.0:
	set(v):
		if absf(v - source_rad_k) < 1e-4: return
		source_rad_k = v
		if map_vp: _mat(map_vp).set_shader_parameter("rad_k", v)

func _enter_tree() -> void:
	RenderingServer.global_shader_parameter_set("water_caus_map", map_vp.get_texture().get_rid())
	_push()

func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("water_caus_k", Vector4(0.0, frozen_time, 0.0, _soft()))   # no map: no net

var k_now := Vector4.ZERO      # water_caus_k as it was last set (the sun's screen pass reads it too)
func _push() -> void:
	if not is_inside_tree(): return
	k_now = Vector4(0.0 if per_pixel else 1.0, frozen_time, 0.0 if enabled else 1.0, _soft()); RenderingServer.global_shader_parameter_set("water_caus_k", k_now)
	RenderingServer.global_shader_parameter_set("water_net_far", Vector3(FAR.x, WorldRoot.of_level("net_to", FAR.y), FAR.z) if WorldRoot.REDONE and lagoon else FAR_OLD)
	var mode := SubViewport.UPDATE_DISABLED if (per_pixel or not enabled) else SubViewport.UPDATE_ALWAYS
	for vp: SubViewport in slope_vps: vp.render_target_update_mode = mode
	focus_vp.render_target_update_mode = mode; map_vp.render_target_update_mode = mode

## how the net goes with distance from the eye in style A: whole to x m, z of it left from y m (look/sun_under caus_far). The locked look (22 Dec):
## clear on the sand and stone at your feet, gone by about 10 m, where the sun map's broad patches carry the light. FAR_OLD = before
const FAR_OLD := Vector3(4.0, 24.0, 0.3)
static var FAR := Vector3(2.5, 10.0, 0.1)
var lagoon := true:            # false in a tank (WorldRoot.interior_lux): its net stays as it was
	set(v): lagoon = v; _push()
## w: the net's strength change, 0 = today; style A (AO_STYLE=nemo): see _soft(). AO_CAUS_GAIN wins.
func _soft() -> float:
	if OS.get_environment("AO_CAUS_GAIN") != "": return float(OS.get_environment("AO_CAUS_GAIN"))
	var st := AoStyle.current()
	if WorldRoot.REDONE and lagoon: return WorldRoot.of_level("net", -0.1)   # the locked look (22 Dec): clear near the eye (FAR), beyond it the broad patches carry the light (adapters/godot/sun_map.gd)
	return -0.25 if st == "nemo" else 0.0   # style A round A1: half nemo r1's contrast (v7c near-sand spread 15.5)

## Caustic pools (v8 lever AO_POOLS=<json>): "pools": [{"at": [x, y], "r": m}] (first two), "pool_outside": the net's
## strength elsewhere (0.5), "pool_inside": its gain inside (1.35; AO_POOL_OUTSIDE / AO_POOL_INSIDE override). Sets the globals water_caus_pool0/1 read by look/sun_under.gdshaderinc caus_pool().
static func apply_pools(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: push_warning("CausticsMap: no pool records at %s" % path); return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY or not d.has("pools"): push_warning("CausticsMap: %s has no \"pools\"" % path); return
	var dc := DressCell.new(); dc.setup(path, "")
	var out := float(d.get("pool_outside", 0.5))
	if OS.get_environment("AO_POOL_OUTSIDE") != "": out = float(OS.get_environment("AO_POOL_OUTSIDE"))
	var gin := float(d.get("pool_inside", 1.35))
	if OS.get_environment("AO_POOL_INSIDE") != "": gin = float(OS.get_environment("AO_POOL_INSIDE"))
	var ps: Array = d["pools"]
	for k in 2:
		var v := Vector4.ZERO
		if k < ps.size():
			var p := dc.to_world(ps[k].get("at", [0.0, 0.0]))
			v = Vector4(p.x, p.z, float(ps[k].get("r", 2.0)), out if k == 0 else gin)
		elif k == 1: v.w = gin
		RenderingServer.global_shader_parameter_set("water_caus_pool%d" % k, v)
	dc.free()
	print("CausticsMap: %d caustic pools from %s (outside %.2f)" % [mini(ps.size(), 2), path, out])
